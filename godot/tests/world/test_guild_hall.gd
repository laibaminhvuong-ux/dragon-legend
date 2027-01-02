extends TestCase
# The Adventurers' Guild hall (world/landmarks_guild.gd): builds in Amber City, solid walls, an open front you can
# walk through to the map table, the guild master's spot clear, and one wall-map tag per event.

func _hall() -> Array:
	var zone := RuleZone.new("amber_city")
	for l: Dictionary in zone.landmarks:
		if str(l.type) == "guildhall":
			var g := WorldLandmarks.build_one(zone, l)
			return [zone, l, g, LandmarkCollision.build(g)[0]]
	return []

## Hall-local (front +z) to area metres.
func _at(l: Dictionary, lx: float, lz: float) -> Vector2:
	var r := float(l.rot)
	return Vector2(float(l.x) + lx * cos(r) + lz * sin(r), float(l.z) - lx * sin(r) + lz * cos(r))

func _hits(cs: Array, a: Vector2, b: Vector2, floor_y: float) -> bool:
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		for c: Dictionary in cs:
			if floor_y + RuleCollision.HEIGHT > c.get("bottom",-INF) and LandmarkCollision.inside(c, p.x, p.y, 0.35):
				return true
	return false

func test_the_hall_is_solid_with_an_open_front() -> void:
	var r := _hall()
	ok(not r.is_empty(), "the hall is in Amber City")
	if r.is_empty():
		return
	var l: Dictionary = r[1]
	var g: Node3D = r[2]
	var cs: Array = r[3]
	ok(cs.size() >= 6, "walls are solid (%d colliders)" % cs.size())
	ok(_hits(cs, _at(l, 0, -12), _at(l, 0, -3), g.position.y), "the back wall stops you")
	ok(_hits(cs, _at(l, 12, 0), _at(l, 3, 0), g.position.y), "a side wall stops you")
	ok(not _hits(cs, _at(l, 0, 12), _at(l, 0, 2.0), g.position.y), "the arch lets you walk in to the map table")
	var gm: Dictionary = RuleTables.table("guild")
	var spot := Vector2(float(gm.map.x), float(gm.map.z))
	ok(spot.distance_to(_at(l, 0, 2.0)) < float(gm.map.r), "the map prompt reaches the front of the table")
	var tags := g.find_children("*", "Label3D", true, false).map(func(n: Label3D) -> String: return n.text)
	for id: String in RuleTables.table("events"):
		ok(str(RuleTables.table("events")[id].name) in tags, "the wall map tags " + id)
	g.free()

func test_the_guild_master_stands_free() -> void:
	var zone := RuleZone.new("amber_city")
	zone.ensure_landmark_collision()
	var n: Dictionary = {}
	for row: Dictionary in RuleTables.table("npcs"):
		if row.id == "guild_master": n = row
	var p := zone.free_position(zone.place_in("amber_city", float(n.x), float(n.z)))
	ok(Vector2(p.x - float(n.x), p.z - float(n.z)).length() < 1.0, "not pushed out of the hall (%s)" % p)
