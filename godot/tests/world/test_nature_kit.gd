extends TestCase
# Painted nature (WorldNatureKit, WorldTerrain.ramp): every tree kind the zones use has a model, props use it when the
# assets are there and the old meshes when they are not, nothing is lost on the way, and colours follow the world.

func _count(root: Node, skip_far := true) -> int:
	var n := 0
	for m: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		if not (skip_far and str(m.name).ends_with("_far")):
			n += m.multimesh.instance_count
	return n

func test_every_zone_tree_has_a_model() -> void:
	var zones: Dictionary = RuleTables.table("zones")
	for id: String in zones:
		var kind := str(zones[id].biome.get("trees", "broadleaf"))
		if kind == "none":
			continue
		ok(WorldNatureKit.has(kind), "%s: %s" % [id, kind])
		for v in 3:
			for tail in ["", "_far"]:
				ok(WorldNatureKit.mesh(kind + str(v) + tail) != null, "%s%d%s" % [kind, v, tail])

func test_same_props_with_and_without_the_kit() -> void:
	var zone := RuleZone.new("mt_paozu")
	var kit := WorldProps.build(zone, "medium")
	WorldNatureKit.force_missing = true
	var plain := WorldProps.build(zone, "medium")
	WorldNatureKit.force_missing = false
	eq(_count(kit), _count(plain), "every tree, rock, bush and stone is still placed")
	ok(kit.find_child("broadleaf_*", true, false) != null, "models used")
	ok(plain.find_child("Trees_*", true, false) != null, "code-built trees without the assets")
	kit.free(); plain.free()

func test_trunks_stay_on_their_colliders() -> void:   # the rules' trunk is 0.35 m (RuleZone props)
	for kind in ["broadleaf", "pine", "palm", "ajisa", "ajisa_tall"]:
		var arr := WorldNatureKit.mesh(kind + "0").surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var wide := 0.0; var top := 5.0 if kind in ["pine", "ajisa_tall"] else 2.2   # below the crown; straight trunks have few rings
		for i in v.size():
			if c[i].a < 0.2 and v[i].y > 0.7 and v[i].y < top:
				wide = maxf(wide, Vector2(v[i].x, v[i].z).length())
		ok(wide > 0.05 and wide < 0.6, "%s trunk %.2f m" % [kind, wide])

func test_ground_paint_follows_the_world() -> void:
	var earth := WorldTerrain.ramp(RuleZone.new("earth_plains"), "grass")
	var nameck := WorldTerrain.ramp(RuleZone.new("namek"), "grass")
	ok(earth[1].g > earth[1].b * 2.0, "green on Earth")
	ok(nameck[1].b > nameck[1].r * 2.0, "blue on Nameck")
	ok(earth[0].get_luminance() < earth[1].get_luminance() and earth[1].get_luminance() < earth[2].get_luminance(), "dark, middle, light")
	ok(WorldTerrain.has_snow(WorldTerrain.snow_regions(RuleZone.new("snowpeak_village"))), "snow lies on Snowpeak's ledges")
	ok(not WorldTerrain.has_snow(WorldTerrain.snow_regions(RuleZone.new("earth_plains"))), "none on the plains")

func test_snow_reaches_the_hills_round_snowpeak() -> void:   # its valley walls stand far outside the village's own radius
	var earth: RulePlanet = RulePlanet.open("snowpeak_village")
	var home := Vector2(float(earth.regions.snowpeak_village.x), float(earth.regions.snowpeak_village.z))
	var reach := 0.0
	for v: Vector4 in WorldTerrain.snow_regions(earth):
		if Vector2(v.x, v.y).distance_to(home) < 1.0:
			reach = maxf(reach, v.z)
	ok(reach > 400.0, "snow lies %d m out" % reach)

func test_steep_ground_is_marked_for_the_grass() -> void:
	var flat := {"n": 1, "cell": 2.0, "half": 1.0, "h": PackedFloat32Array([0, 0, 0, 0]), "col": PackedColorArray([Color.RED, Color.RED, Color.RED, Color.RED]), "extra": PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])}
	var cliff := flat.duplicate()
	cliff.h = PackedFloat32Array([0, 4, 0, 4])
	ok(WorldTerrain.sample(flat, 0.0, 0.0).up > 0.99, "level")
	ok(WorldTerrain.sample(cliff, 0.0, 0.0).up < 0.5, "a wall")

func test_crystals_stand_in_the_ground() -> void:   # on slopes, and on the coarser terrain drawn from 260 m on
	var foot := INF
	for v in 3:
		for tail in ["", "_far"]:
			foot = minf(foot, -WorldNatureKit.mesh("crystal" + str(v) + tail).get_aabb().position.y)
	var zone := RulePlanet.open("yardran_east"); var g := WorldTerrain.grid_for(zone, "medium")
	var near: Array = zone.props().trees.filter(func(t: Dictionary) -> bool: return Vector2(t.x - 560.0, t.z - 320.0).length() < 400.0)
	ok(near.size() > 20, "crystals round the town (%d)" % near.size())
	for step: int in [1, 2]:
		var worst := -INF
		for t: Dictionary in near:
			for q in 8:
				var x := float(t.x) + cos(q * TAU / 8.0) * float(t.scale); var z := float(t.z) + sin(q * TAU / 8.0) * float(t.scale)
				worst = maxf(worst, float(t.y) - foot * float(t.scale) - _ground(g, x, z, step))
		ok(worst < 0.0, "terrain step %d: no shard ends above the ground (%.2f m)" % [step, worst])

## Height of the terrain mesh drawn every `step` grid cells (TerrainStream._arrays).
func _ground(g: Dictionary, x: float, z: float, step: int) -> float:
	var n: int = g.n; var h: PackedFloat32Array = g.h
	var u: float = (x + g.half) / (g.cell * step); var v: float = (z + g.half) / (g.cell * step); var i := int(u); var j := int(v); u -= i; v -= j
	var at := func(a: int, b: int) -> float: return h[mini(b * step, n) * (n + 1) + mini(a * step, n)]
	var p: float = at.call(i, j); var q: float = at.call(i + 1, j + 1)
	return lerpf(p, at.call(i + 1, j), u - v) + v * (q - p) if u > v else lerpf(p, at.call(i, j + 1), v - u) + u * (q - p)
