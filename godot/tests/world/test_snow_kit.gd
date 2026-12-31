extends TestCase
# The Blender-made snow village (WorldSnowKit): used when its assets are there, the code-built town when they are not,
# models that fit every building's rules footprint and doorway, and festival pieces that stay as solid as before.

const FLOOR_LINE := 0.35   # above the drifts and the doorstep's edge

func _village() -> Array:
	var zone := RuleZone.new("snowpeak_village")
	return [zone, zone.landmarks.filter(func(l: Dictionary) -> bool: return l.type == "town")[0]]

func _build(missing: bool) -> Node3D:
	WorldSnowKit.force_missing = missing
	var v := _village()
	var g := Node3D.new()
	WorldTown.build(g, v[0], v[1])
	WorldSnowKit.force_missing = false
	return g

func test_kit_used_when_present_else_code_built() -> void:
	ok(WorldSnowKit.has(), "the snow assets ship with the game")
	var cabins: int = RuleTown.layout(_village()[1]).buildings.size()
	var g := _build(false)
	var models := g.find_children("cabin_*", "MeshInstance3D", true, false)
	eq(models.size(), cabins, "every cabin is a model")
	ok(not g.find_children("road*", "MeshInstance3D", true, false).is_empty(), "modelled streets")
	ok(not g.find_children("Firs_*", "MultiMeshInstance3D", true, false).is_empty(), "firs round the village")
	g.free()
	g = _build(true)
	eq(g.find_children("cabin_*", "MeshInstance3D", true, false).size(), 0, "no models without the assets")
	var verts := 0
	for m in g.find_children("*", "MeshInstance3D", true, false):
		verts += (m as MeshInstance3D).mesh.get_faces().size()
	ok(verts > 3000, "the code-built village stands in (%d corners)" % verts)
	g.free()

## snow_kit.gdshader's vertex fit, for walls: one axis.
func _fit(v: float, from: float, to: float, keep_in: float) -> float:
	var a := absf(v); var hi := from - 1.0
	if a <= keep_in: return v
	if a >= hi: return signf(v) * (a + to - from)
	return signf(v) * (keep_in + (a - keep_in) * (to - 1.0 - keep_in) / (hi - keep_in))

func test_models_match_footprint_and_door() -> void:
	var half_door := RuleTown.DOOR * 0.5
	for id: String in WorldSnowKit.CABINS:
		var s: Vector3 = WorldSnowKit.CABINS[id]
		var arr := WorldSnowKit.mesh("cabin_" + id).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var kind: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		eq(kind.size(), v.size(), id + " carries its fitting data")
		for size: Vector3 in [Vector3(7.2, 5.5, 3.3), Vector3(7.9, 6.7, 4.3), Vector3(10.8, 9.5, 4.4)]:   # the layout's range
			var hw := size.x * 0.5; var hd := size.y * 0.5
			var wide := 0.0; var deep := 0.0; var blocked := 0
			for i in v.size():
				if kind[i].x < 50.0 or kind[i].x > 150.0:   # walls only
					continue
				var x := _fit(v[i].x, s.x, hw, 1.3); var z := _fit(v[i].z, s.y, hd, 0.0)
				if v[i].y > FLOOR_LINE and v[i].y < 2.2:
					if absf(z) < hd - 0.6: wide = maxf(wide, absf(x))
					if absf(x) < hw - 0.6 and z < 0.0: deep = maxf(deep, -z)
					if absf(x) < half_door - 0.06 and z > hd - 0.45 and z < hd + 0.1: blocked += 1
			ok(absf(wide - hw) < 0.2, "%s at %s: side walls on the rules' walls (%.2f)" % [id, size, wide - hw])
			ok(absf(deep - hd) < 0.2, "%s at %s: back wall on the rules' wall (%.2f)" % [id, size, deep - hd])
			eq(blocked, 0, "%s at %s: the doorway is open" % [id, size])

func test_festival_pieces_stay_solid() -> void:
	for type: String in LandmarksXmas.TYPES:
		var got: Array = []
		for missing in [true, false]:
			WorldSnowKit.force_missing = missing
			var root := Node3D.new()
			root.set_meta("collect_pieces", true)
			LandmarksXmas.build(type, root, null, {"type": type, "x": 0.0, "z": 0.0})
			got.append(LandmarkCollision.build(root)[0])
			root.free()
		WorldSnowKit.force_missing = false
		eq((got[0] as Array).size(), (got[1] as Array).size(), type + ": as many solids as the code-built one")
		for i in mini(got[0].size(), got[1].size()):
			ok(absf(float(got[0][i].get("radius", 0.0)) - float(got[1][i].get("radius", 0.0))) < 0.01, type + ": same size")

func test_painted_noise_cells_agree() -> void:   # `i + 1` in the hash rounds differently per side: hard seams in the snow far from the origin (GPU only)
	var code := FileAccess.get_file_as_string("res://world/shaders/snow_paint.gdshaderinc")
	ok(code.contains("j = floor(i + 1.5)") and not code.contains("sp_hash(i"), "sp_noise takes both corners from floor()")
