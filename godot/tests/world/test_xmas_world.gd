extends TestCase
# Winter Festival world (0.0.9): the decoration builders (LandmarksXmas) build merged meshes with near-only lights and
# the right solids, and the 25 lost gifts lie on dry, walkable land you can walk up to (not in buildings or colliders).

func _earth(on: bool) -> RulePlanet:
	RuleSeason.force = on
	var z := RulePlanet.new("earth")
	RuleSeason.force = false
	return z

func test_builders_build_merged_and_light_near_only() -> void:
	for type: String in LandmarksXmas.TYPES:
		var root := Node3D.new()
		root.set_meta("collect_pieces", true)
		LandmarksXmas.build(type, root, null, {"type": type, "x": 0.0, "z": 0.0})
		var meshes := root.find_children("*", "MeshInstance3D", true, false)
		ok(meshes.size() >= 2 and meshes.size() <= 16, "%s: %d merged meshes" % [type, meshes.size()])
		ok(not (root.get_meta("pieces", []) as Array).is_empty(), type + " records its pieces for collision")
		for mi: MeshInstance3D in meshes:
			ok(mi.visibility_range_end > 0.0, type + " stops drawing far away")
		for o: OmniLight3D in root.find_children("*", "OmniLight3D", true, false):
			ok(o.distance_fade_enabled and not o.shadow_enabled, type + " light fades with distance, no shadow")
		root.free()

func test_decorations_collide_where_solid() -> void:
	var zone := _earth(true)
	zone.ensure_landmark_collision()
	var tree: Dictionary = {}
	var snowman: Dictionary = {}
	var lamp: Dictionary = {}
	for l: Dictionary in zone.landmarks:
		if str(l.get("region", "")) != "snowpeak_village": continue
		match str(l.type):
			"xmastree": tree = l
			"snowman": snowman = l
			"xmaslamp": lamp = l
	ok(not tree.is_empty() and not snowman.is_empty() and not lamp.is_empty(), "plaza decorations on the map")
	if tree.is_empty() or snowman.is_empty() or lamp.is_empty(): return
	var at_tree: Array = zone.props().near(float(tree.x), float(tree.z), 0.5)
	ok(not at_tree.is_empty(), "the tree's trunk and core are solid")
	var e := {"pos": Vector3(float(tree.x) + 0.5, zone.height_at(float(tree.x), float(tree.z)), float(tree.z)), "vel": Vector3.ZERO, "flying": false, "onGround": true}
	RuleCollision.resolve(e, zone, e.pos)
	ok(Vector2(e.pos.x - float(tree.x), e.pos.z - float(tree.z)).length() > 1.5, "a fighter is pushed out of the tree")
	ok(not zone.props().near(float(snowman.x), float(snowman.z), 0.3).is_empty(), "the snowman is solid")
	ok(zone.props().near(float(lamp.x), float(lamp.z), 0.1).is_empty(), "lamp posts are walked past (posts are never solid)")
	var off := _earth(false)
	ok(off.landmarks.filter(func(l: Dictionary) -> bool: return str(l.type) in LandmarksXmas.TYPES).is_empty(), "nothing when the event is off")

func _walk_to(zone: RuleZone, from: Vector2, to: Vector2) -> float:
	var e := {"pos": Vector3(from.x, zone.ground_at(from.x, from.y, zone.height_at(from.x, from.y)), from.y), "vel": Vector3.ZERO, "flying": false, "onGround": true}
	var best := INF
	for i in 120:
		var prev: Vector3 = e.pos
		var d := (to - Vector2(prev.x, prev.z))
		if d.length() < 0.1: return 0.0
		var p: Vector3 = prev + Vector3(d.x, 0, d.y).normalized() * 0.15
		p.y = zone.ground_at(p.x, p.z, prev.y)
		e.pos = p
		RuleCollision.resolve(e, zone, prev)
		best = minf(best, Vector2(e.pos.x - to.x, e.pos.z - to.y).length())
	return best

func test_lost_gifts_lie_on_walkable_dry_land() -> void:
	var zone := _earth(true)
	zone.ensure_landmark_collision()
	var q: Dictionary = {}
	for row: Dictionary in RuleTables.table("quests"):
		if row.id == "xmas_4_gifts": q = row
	var spots: Array = q.steps[0].spots
	eq(spots.size(), 25, "25 gifts")
	var seen: Array[Vector2] = []
	for sp: Dictionary in spots:
		var at: Dictionary = zone.place_in(str(sp.zone), float(sp.x), float(sp.z))
		var x := float(at.x); var z := float(at.z)
		var where := "%s (%d, %d)" % [sp.zone, int(sp.x), int(sp.z)]
		ok(zone.surface_at(x, z) not in ["water", "sand", "void"], where + " is on dry land (" + zone.surface_at(x, z) + ")")
		ok(zone.height_at(x, z) > 2.0, where + " above the sea")
		ok(zone.normal_at(x, z).y > 0.85, where + " on gentle ground")
		ok(zone.inside_building(x, z).is_empty(), where + " not inside a building")
		ok(zone.props().near(x, z, 1.0).is_empty(), where + " not inside a collider")
		ok(zone.ground_at(x, z) < zone.height_at(x, z) + 0.3, where + " not under a roof or on a ledge")
		var best := INF
		for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			best = minf(best, _walk_to(zone, Vector2(x, z) + dir * 10.0, Vector2(x, z)))
			if best < RuleStory.PICKUP_RANGE: break
		ok(best < RuleStory.PICKUP_RANGE, "%s: walked up to it (best %.1f m)" % [where, best])
		for o: Vector2 in seen:
			ok(o.distance_to(Vector2(x, z)) > 150.0, where + " is far from the other gifts")
		seen.append(Vector2(x, z))
