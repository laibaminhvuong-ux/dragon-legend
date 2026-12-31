extends TestCase
# The Blender-made towns (WorldTownKit): used when the assets are there, the code-built town when they are not, and models that
# fit every building's rules footprint, wall height and doorway; the rules (collision, floors, doors) stay as they were.
var TOWNS: Array:
	get:
		return (RuleTables.table("zones") as Dictionary).keys().filter(func(id: String) -> bool:
			return (RuleTables.table("zones")[id].get("landmarks", []) as Array).any(func(l: Dictionary) -> bool: return l.get("type") == "town" and l.get("style") != "snowvillage"))

func _town(id: String) -> Array:
	var zone := RuleZone.new(id)
	return [zone, zone.landmarks.filter(func(l: Dictionary) -> bool: return l.type == "town")[0]]

func _build(t: Array, missing := false) -> Node3D:
	WorldTownKit.force_missing = missing
	var g := Node3D.new()
	WorldTown.build(g, t[0], t[1])
	WorldTownKit.force_missing = false
	return g

func test_every_building_is_a_model() -> void:
	ok(WorldTownKit.has(), "the town assets ship with the game")
	for id: String in TOWNS:
		var t := _town(id); var g := _build(t)
		var want: Array = RuleTown.layout(t[1]).buildings
		var got := g.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.has_meta("kit_building"))
		eq(got.size(), want.size(), id + ": every building is a model")
		for m: MeshInstance3D in got:
			ok(m.mesh != null, id + ": " + str(m.name) + " exists")
		ok(not g.find_children("road*", "MeshInstance3D", true, false).is_empty(), id + ": painted streets")
		g.free()

func test_code_built_town_stands_in() -> void:
	for id: String in ["amber_city", "harbor_town", "beeros_gardens", "future_ruins"]:
		var g := _build(_town(id), true)
		eq(g.find_children("*", "MultiMeshInstance3D", true, false).size(), 0, id + ": no kit pieces without the assets")
		var corners := 0
		for m in g.find_children("*", "MeshInstance3D", true, false):
			ok(not m.has_meta("kit_building"), id + ": no models without the assets")
			corners += (m as MeshInstance3D).mesh.get_faces().size()
		ok(corners > 3000, "%s: the code-built town (%d corners)" % [id, corners])
		g.free()

## build_kit.gdshader's vertex fit.
func _axis(v: float, from: float, to: float, keep_in: float, keep_out: float) -> float:
	var a := absf(v); var hi := from - keep_out
	if a <= keep_in: return v
	if a >= hi: return signf(v) * (a + to - from)
	return signf(v) * (keep_in + (a - keep_in) * (to - keep_out - keep_in) / (hi - keep_in))
func _fit(v: Vector3, u: Vector2, b: Array, f: Vector4) -> Vector3:
	var kx := f.x / float(b[0]); var kz := f.y / float(b[1]); var even := float(b[3]) < 0.0; var low := absf(b[3])
	if u.x > 65.0:
		return Vector3(v.x * kx, f.z + (v.y - float(b[2])) * minf(kx, kz), v.z * kz)
	if u.x > 50.0:
		var y := v.y if v.y <= low else low + (v.y - low) * (f.z - low) / (float(b[2]) - low)
		return Vector3(v.x * kx, y, v.z * kz) if even else Vector3(_axis(v.x, b[0], f.x, 1.5, 0.9), y, _axis(v.z, b[1], f.y, 0.0, 0.9))
	if even:
		return v + Vector3(u.x * (kx - 1.0), 0, u.y * (kz - 1.0))
	return v + Vector3(_axis(u.x, b[0], f.x, 1.5, 0.9) - u.x, 0, _axis(u.y, b[1], f.y, 0.0, 0.9) - u.y)

func test_models_match_footprint_door_and_height() -> void:
	var seen := {}
	for id: String in TOWNS:
		var t := _town(id); var cult := WorldTownKit.culture(t[0], t[1])
		for b: Dictionary in RuleTown.layout(t[1]).buildings:
			var mid := WorldTownKit.model_id(b, cult)
			ok(WorldTownKit.mesh(mid) != null, "%s: model %s exists" % [id, mid])
			if str(b.kind) not in ["house", "dome", "office", "tower", "ruin"]:
				continue
			var row: Array = seen.get_or_add(mid, [])   # smallest and largest of each model
			row.append(b); row.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p.w) < float(q.w))
			if row.size() > 2: row.remove_at(1)
	for mid: String in seen:
		var arr := WorldTownKit.mesh(mid).surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		eq(uv2.size(), vs.size(), mid + " carries its fitting data")
		for b: Dictionary in seen[mid]:
			var kind := str(b.kind); var walk := kind in RuleTown.WALK_IN
			var f: Vector4 = WorldTownKit.fit_of(b)
			var top := -INF; var pts := PackedVector3Array()
			for i in vs.size():
				var p := _fit(vs[i], uv2[i], WorldTownKit.base_of(mid), f)
				pts.append(p)
				if uv2[i].x > 50.0 and uv2[i].x < 65.0:
					top = maxf(top, p.y)
			# Walls can span the whole ground floor without a vertex at chest height. Intersect the
			# actual triangles instead; a closest wall hit excludes detached rubble and decorative trim.
			var side_error := INF; var back_error := INF
			for i in range(0, ix.size(), 3):
				if not [ix[i], ix[i + 1], ix[i + 2]].all(func(j: int) -> bool: return uv2[j].x > 50.0 and uv2[j].x < 65.0):
					continue
				var p0 := pts[ix[i]]; var p1 := pts[ix[i + 1]]; var p2 := pts[ix[i + 2]]
				if minf(p0.y, minf(p1.y, p2.y)) > 1.6 or maxf(p0.y, maxf(p1.y, p2.y)) < 1.6:
					continue
				for offset: float in [-0.24, 0.0, 0.24]: # include wall panels beside recessed windows
					var side: Variant = Geometry3D.segment_intersects_triangle(Vector3(f.x + 2.0, 1.6, f.y * offset), Vector3(f.x - 2.0, 1.6, f.y * offset), p0, p1, p2)
					var back: Variant = Geometry3D.segment_intersects_triangle(Vector3(f.x * offset, 1.6, -f.y - 2.0), Vector3(f.x * offset, 1.6, -f.y + 2.0), p0, p1, p2)
					if side != null: side_error = minf(side_error, absf(side.x - f.x))
					if back != null: back_error = minf(back_error, absf(back.z + f.y))
			var tag := "%s at %.1f x %.1f x %.1f" % [mid, f.x * 2.0, f.y * 2.0, f.z]
			var slack := 0.45 if kind in ["dome", "ruin"] else (0.75 if kind == "office" else 0.2)   # bulging shells, rubble, awnings
			ok(side_error < slack, "%s: side wall intersects the rules' wall (%.2f)" % [tag, side_error])
			ok(back_error < slack, "%s: back wall intersects the rules' wall (%.2f)" % [tag, back_error])
			ok(absf(top - f.z) < (0.6 if kind != "ruin" else 2.0), "%s: walls end at the rules' height (%.2f)" % [tag, top - f.z])
			if walk:   # nothing crosses the doorway, from the step to head height
				var hit := 0
				for i in range(0, ix.size(), 3):
					for x: float in [-0.8, 0.0, 0.8]:
						for y: float in [0.5, 1.2, 1.9]:
							var from := Vector3(x, y, f.y - 1.0)
							if Geometry3D.segment_intersects_triangle(from, from + Vector3(0, 0, 3.0), pts[ix[i]], pts[ix[i + 1]], pts[ix[i + 2]]) != null:
								hit += 1
				eq(hit, 0, tag + ": the doorway is open")

func test_streets_lie_on_the_rules_surface() -> void:
	for id: String in ["amber_city", "pepper_village", "nameck_east"]:
		var t := _town(id); var g := _build(t)
		var worst := 0.0; var n := 0
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if m.mesh is ArrayMesh and m.material_override is ShaderMaterial and (m.material_override as ShaderMaterial).shader.resource_path.ends_with("build_road.gdshader"):
				var arr := m.mesh.surface_get_arrays(0); var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
				for i in uv.size():
					if absf(uv[i].x) < u2[i].x * 0.6:
						var p: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
						var s := RuleTown.surface_at(t[0], t[1], p.x + float(t[1].x), p.z + float(t[1].z))
						if is_finite(s):
							worst = maxf(worst, p.y - s); n += 1
		ok(n > 20 and worst < 0.1, "%s: feet stand on the street (worst %.2f m over it, %d points)" % [id, worst, n])
		g.free()

## Looking up under a pod roof's eaves you see an underside, never the sky through the back of the tier.
func test_pod_roof_tiers_are_closed_from_below() -> void:
	var arr := WorldTownKit.mesh("dome_pod_a").surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]; var open := 0
	for k in 44:
		var a := TAU * k / 44.0
		for r: float in [2.75, 4.4]:   # under the top and the middle tier
			var from := Vector3(sin(a) * r, 4.5, cos(a) * r); var closed := false   # above the room's ceiling
			for i in range(0, ix.size(), 3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(from, from + Vector3(0, 20, 0), vs[ix[i]], vs[ix[i + 1]], vs[ix[i + 2]])
				if hit != null and (vs[ix[i + 2]] - vs[ix[i]]).cross(vs[ix[i + 1]] - vs[ix[i]]).y < 0.0:   # faces down (fronts are clockwise)
					closed = true
			if not closed: open += 1
	eq(open, 0, "undersides under every upper roof tier")

func test_rules_do_not_depend_on_the_kit() -> void:
	for id: String in ["amber_city", "harbor_town", "beeros_gardens"]:
		var t := _town(id)
		var walls := RuleTown.walls(t[1]).duplicate(true); var doors := RuleTown.doors(t[1]).duplicate(true); var solids: int = (t[0] as RuleZone).props().near(0.0, 0.0, 60.0).size()
		_build(t).free()
		eq(RuleTown.walls(t[1]), walls, id + ": walls unchanged"); eq(RuleTown.doors(t[1]), doors, id + ": doors unchanged")
		eq((t[0] as RuleZone).props().near(0.0, 0.0, 60.0).size(), solids, id + ": no colliders added")

func test_payload_and_distance_contract() -> void:
	var bytes := 0
	for filename: String in WorldTownKit.GLBS + WorldTownKit.MAPS:
		var file := FileAccess.open(WorldTownKit.DIR + filename, FileAccess.READ)
		ok(file != null, filename + " ships")
		if file != null: bytes += file.get_length()
	ok(bytes <= 15000000, "town payload <= 15 MB (%d bytes)" % bytes)
	var g := _build(_town("amber_city"))
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("kit_building"):
			eq(m.visibility_range_end, WorldTownKit.FAR, "buildings stay in sight")
			ok(not (RenderingServer.mesh_get_surface(m.mesh.get_rid(), 0).get("lods", []) as Array).is_empty(), str(m.name) + " has cheaper LODs")
	for far: MultiMeshInstance3D in g.find_children("Far_*", "MultiMeshInstance3D", true, false):
		var near := far.get_parent().get_node("Kit_" + str(far.name).trim_prefix("Far_")) as MultiMeshInstance3D
		eq(far.visibility_range_begin, near.visibility_range_end, str(far.name) + " takes over where the detail ends")
		ok(near.visibility_range_end >= WorldTownKit.DETAIL_END, str(far.name) + " never shows close by")
		ok(far.multimesh.mesh.get_faces().size() < near.multimesh.mesh.get_faces().size(), str(far.name) + " is cheaper")
	for light: Light3D in g.find_children("*", "Light3D", true, false):
		ok(light.distance_fade_enabled and light.distance_fade_begin <= 30.0, "town lights only near")
	g.free()

func test_public_paint_contract() -> void:
	for kind: String in WorldTownKit.KINDS:
		var material := WorldTownKit.paint(0xabcdea, kind, {"size": 2.0, "rough": 0.6, "metal": 0.1, "glow": 0.2})
		ok(material is ShaderMaterial, kind + " remains callable by landmarks")
		eq(material.get_shader_parameter("kind"), WorldTownKit.KINDS.find(kind), kind + " material index")
