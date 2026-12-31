extends TestCase
# Co-op task F (2026-11-15), user report from a private server: "I can't dash while flying, and some buildings can
# still be walked through". Everything here runs the real CoopRoom / RuleGame headless, with NO world view built.

const DT := 1.0 / 60.0

func _slot(zone: String, x: float, z: float) -> Dictionary:
	var schema := RuleSchema.new()
	var slot := schema.new_slot(schema.default_look("Saiyan"), 1000)
	slot.level = 120
	slot.zone = zone
	var y := RuleGame.get_zone(zone).height_at(x, z)
	slot.position = {"x": x, "y": y, "z": z}
	return slot

func _room() -> CoopRoom:
	return CoopRoom.new({"version": CoopCodec.VERSION, "code": "123456", "members": {}, "worlds": {}})

func _member(room: CoopRoom, id: String, slot: Dictionary) -> Dictionary:
	ok(room.add(id, id, slot).has("ok"), "%s joined" % id)
	room.command(id, "enter", [])
	var m: Dictionary = room.members[id]
	room.worlds[m.game.zone.id].enemies.clear()   # nobody to fight: only movement and collision matter here
	return m

## What one 30 Hz packet of a 60 Hz client carries (CoopPlaySession.step): two frames folded by CoopRoom.latch.
func _packet(frames: Array) -> Dictionary:
	var pending := {}
	for f: Dictionary in frames:
		var it := RuleGame.empty_intents()
		it.merge(f, true)
		CoopRoom.latch(pending, it)
	return pending

var _seq := {}
## One packet per member, then the host's two 60 Hz steps (CoopHost._process).
func _tick(room: CoopRoom, packets: Dictionary) -> void:
	for id: String in packets:
		_seq[id] = int(_seq.get(id, 0)) + 1
		room.input_for(id, packets[id], _seq[id])
	room.step(DT)
	room.step(DT)

# ------------------------------------------------------------------------------------------------ 1. presses

func test_boost_while_flying_works_through_the_room() -> void:
	var room := _room()
	var m := _member(room, "a", _slot("west_city", 1100.0, 100.0))
	var p: Dictionary = m.game.player
	_tick(room, {"a": _packet([{"flight": true}, {}])})
	ok(p.flying, "flight press toggled flight on once")
	for i in 5:
		_tick(room, {"a": _packet([{"ascend": true}, {"ascend": true}])})
	var serial := int(p.get("boostSerial", 0))
	# Q while flying is intents.boost (play.gd intents); pressed on the second frame of a packet
	_tick(room, {"a": _packet([{}, {"boost": true}])})
	ok(p.boosting, "boost started on the server")
	eq(int(p.get("boostSerial", 0)), serial + 1, "exactly one boost per press")
	for i in 20:
		_tick(room, {"a": _packet([{"move_z": 1.0}, {"move_z": 1.0}])})
	ok(p.boosting, "still boosting a third of a second later (the second server step no longer toggles it off)")
	ok(Vector2(p.vel.x, p.vel.z).length() > float(m.game.movement.tuning.flightSpeed) * 1.2, "boost speed (%.1f)" % Vector2(p.vel.x, p.vel.z).length())
	# Q again stops it
	_tick(room, {"a": _packet([{"boost": true}, {}])})
	ok(not p.boosting, "a second press ends the boost")
	ok(p.flying, "and keeps flying")

func test_every_press_survives_the_30hz_send_and_is_used_once() -> void:
	for key: String in CoopRoom.EDGE:
		var pending := _packet([{key: true}, {}])   # pressed on the first frame, released on the second
		ok(pending[key], "%s: the press is still in the packet after a released frame" % key)
		var room := _room()
		var m := _member(room, "a", _slot("west_city", 1100.0, 100.0))
		room.input_for("a", pending, 1)
		ok(m.input[key], "%s reaches the room" % key)
		room.input_for("a", _packet([{}, {}]), 2)   # a newer empty packet before the host stepped: still latched
		ok(m.input[key], "%s stays latched over a newer packet until a step used it" % key)
		room.step(DT)
		ok(not m.input[key], "%s is cleared after one server step (no repeat on the second step)" % key)
	# holds and axes take the latest frame
	var hold := _packet([{"ascend": true, "block": true, "fly_pitch": 0.5}, {"ascend": false, "block": true, "fly_pitch": -0.25}])
	ok(not hold.ascend and hold.block, "holds are the latest frame")
	near(float(hold.fly_pitch), -0.25)

func test_codec_carries_every_solo_intent() -> void:
	var solo := RuleGame.empty_intents()
	var sent := CoopCodec.intents(JSON.parse_string(JSON.stringify(solo)))
	eq(sent.keys().size(), solo.keys().size())
	for key: String in solo:
		ok(sent.has(key), key)
		eq(float(sent[key]) if key in ["move_x", "move_z", "fly_pitch"] else sent[key], float(solo[key]) if key in ["move_x", "move_z", "fly_pitch"] else solo[key], key)
	ok(CoopCodec.intents({}).sprint, "a missing sprint is the solo default (on), not walking")
	var all_on := {}
	for key: String in solo: all_on[key] = 1.0 if key in ["move_x", "move_z", "fly_pitch"] else true
	var back := CoopCodec.intents(all_on)
	for key: String in solo:
		ok(back[key] is bool and back[key] or not back[key] is bool and float(back[key]) == 1.0, "%s goes through the codec" % key)

func test_presses_act_like_solo_through_the_room() -> void:
	var room := _room()
	var m := _member(room, "a", _slot("west_city", 1100.0, 100.0))
	var p: Dictionary = m.game.player
	_tick(room, {"a": _packet([{}, {"jump": true}])})
	ok(p.vel.y > 0 or p.pos.y > m.game.zone.height_at(p.pos.x, p.pos.z) + 0.05, "jump")
	for i in 40: _tick(room, {"a": _packet([{}, {}])})
	_tick(room, {"a": _packet([{"dash": true}, {}])})
	ok(p.dashing or float(p.get("dashCooldown", 0)) > 0, "ground dash")
	for i in 40: _tick(room, {"a": _packet([{}, {}])})
	_tick(room, {"a": _packet([{"flight": true}, {}])})
	_tick(room, {"a": _packet([{}, {}])})
	ok(p.flying, "flight toggles exactly once per press")
	_tick(room, {"a": _packet([{"charge": true}, {"charge": true}])})
	ok(p.charging, "charge hold")
	_tick(room, {"a": _packet([{"charge": false}, {"charge": false}])})
	ok(not p.charging, "charge released")

# ------------------------------------------------------------------------------------------------ 2. buildings

func _fresh_earth() -> RuleZone:
	# Seasonal maps have a separate cache key too; neither may retain an earlier test's built landmarks.
	for key: String in RuleGame._zones.keys():
		if key == "planet:earth" or key.begins_with("planet:earth:"):
			RuleGame._zones.erase(key)
	var zone := RuleGame.get_zone("west_city")
	ok(not zone.props().has_meta("landmark_collision"), "fresh Earth has no landmark collision before the room")
	return zone

func test_fresh_earth_fixture_clears_seasonal_and_regular_maps() -> void:
	var restore: Variant = RuleSeason.force
	for active: bool in [false, true]:
		RuleSeason.force = active
		var previous := RuleGame.get_zone("west_city")
		previous.ensure_landmark_collision()
		var fresh := _fresh_earth()
		ok(fresh != previous, "season active=%s: fixture replaces the cached Earth" % active)
		ok(not fresh.props().has_meta("landmark_collision"), "season active=%s: fixture has no world-view collision" % active)
	RuleSeason.force = restore

func _landmark(zone: RuleZone, type: String) -> Dictionary:
	for l: Dictionary in zone.landmarks:
		if str(l.type) == type:
			return l
	return {}

func _inside(zone: RuleZone, p: Vector3) -> String:
	for c: Dictionary in zone.props().near(p.x, p.z, 0.1):
		if p.y < float(c.top) - 0.05 and LandmarkCollision.depth(c, p.x, p.z) > 0.25:
			return "inside a solid (top %.1f) at %.2f, %.2f" % [float(c.top), p.x, p.z]
	return ""

func test_two_members_are_stopped_by_capsule_hq_with_no_view() -> void:
	var zone := _fresh_earth()
	var hq := _landmark(zone, "capsulehq")
	ok(not hq.is_empty())
	var room := _room()
	var cx := float(hq.x); var cz := float(hq.z)
	var a := _member(room, "a", _slot("west_city", cx + 34.0, cz + 2.0))
	var b := _member(room, "b", _slot("west_city", cx + 34.0, cz + 6.0))
	b.game.player.pos = Vector3(cx + 34.0, zone.height_at(cx + 34.0, cz + 6.0), cz + 6.0)
	ok(a.game.zone == b.game.zone and a.game.zone == zone, "both members simulate on the same rule zone")
	ok(zone.props().has_meta("landmark_collision"), "the room gave the zone its landmark colliders")
	# the same walk on a zone whose world view built the landmarks (solo): the stop points must match
	var view_zone := RulePlanet.new("earth")
	var root := WorldLandmarks.build(view_zone)
	var solo := {"a": a.game.player.duplicate(true), "b": b.game.player.duplicate(true)}
	var mv := RuleMovement.new()
	for i in 200:
		var it := RuleGame.empty_intents(); it.move_x = -1.0
		_tick(room, {"a": _packet([it, it]), "b": _packet([it, it])})
		for id: String in solo:
			for k in 2:
				var prev: Vector3 = solo[id].pos
				mv.step(solo[id], it, DT, view_zone)
				RuleCollision.resolve(solo[id], view_zone, prev)
		for m: Dictionary in [a, b]:
			var why := _inside(zone, m.game.player.pos)
			if why != "":
				ok(false, "step %d: %s" % [i, why])
				root.free()
				return
	for pair: Array in [[a, "a"], [b, "b"]]:
		var pos: Vector3 = pair[0].game.player.pos
		ok(pos.x > cx + 5.0, "%s stopped at the HQ wall (x %.1f, centre %.1f)" % [pair[1], pos.x, cx])
		ok(pos.distance_to(solo[pair[1]].pos) < 0.05, "%s stops where a solo player with a built world stops (%s vs %s)" % [pair[1], pos, solo[pair[1]].pos])
	root.free()

func test_tournament_ring_is_climbed_and_its_flank_stops_with_no_view() -> void:
	var zone := _fresh_earth()
	var hall := _landmark(zone, "budokaihall")
	ok(not hall.is_empty())
	var cx := float(hall.x); var cz := float(hall.z)
	ok(zone.surface_top(cx, cz) == -INF, "no ring surface before the room")
	var room := _room()
	var a := _member(room, "a", _slot("tournament_island", cx + 30.0, cz))   # east stairs
	var b := _member(room, "b", _slot("tournament_island", cx + 14.0, cz + 30.0))   # south flank, away from the stairs
	b.game.player.pos = Vector3(cx + 14.0, zone.height_at(cx + 14.0, cz + 30.0), cz + 30.0)
	a.game.player.pos = Vector3(cx + 30.0, zone.height_at(cx + 30.0, cz), cz)
	ok(zone.surface_top(cx, cz) > zone.height_at(cx, cz) + 1.0, "the ring top is a stand-on surface on the server")
	var walk_a := RuleGame.empty_intents(); walk_a.move_x = -1.0; walk_a.sprint = false
	var walk_b := RuleGame.empty_intents(); walk_b.move_z = -1.0; walk_b.sprint = false
	for i in 330:
		_tick(room, {"a": _packet([walk_a, walk_a]), "b": _packet([walk_b, walk_b])})
		if a.game.player.pos.x < cx + 6.0:
			walk_a.move_x = 0.0
	var pa: Vector3 = a.game.player.pos
	var pb: Vector3 = b.game.player.pos
	ok(pa.y > zone.height_at(pa.x, pa.z) + 1.4, "a climbed the stairs onto the ring (%.2f m up at x-cx %.1f)" % [pa.y - zone.height_at(pa.x, pa.z), pa.x - cx])
	ok(pb.y < zone.height_at(pb.x, pb.z) + 0.7 and pb.z > cz + 15.0, "b is stopped by the ring's side wall (z-cz %.1f, %.2f m up)" % [pb.z - cz, pb.y - zone.height_at(pb.x, pb.z)])

func test_landmark_collision_is_built_once_per_zone_and_reused() -> void:
	var zone := _fresh_earth()
	LandmarkCollision._ensured.clear()   # measure a real first build
	var t0 := Time.get_ticks_msec()
	zone.ensure_landmark_collision()
	var first := Time.get_ticks_msec() - t0
	var count := 0
	for cell: Vector2i in zone.props()._grid: count += zone.props()._grid[cell].size()
	zone.ensure_landmark_collision()   # again: nothing added
	var again := 0
	for cell: Vector2i in zone.props()._grid: again += zone.props()._grid[cell].size()
	eq(again, count, "a second ensure adds nothing")
	# a view building the same zone afterwards adds no second set of rule colliders
	var root := WorldLandmarks.build(zone)
	var after := 0
	for cell: Vector2i in zone.props()._grid: after += zone.props()._grid[cell].size()
	eq(after, count, "the world view does not double the colliders")
	root.free()
	# a new zone object with the same id reuses the cached result (no rebuild) and gets the same colliders
	var other := RulePlanet.new("earth")
	other.props()
	t0 = Time.get_ticks_msec()
	other.ensure_landmark_collision()
	var cached := Time.get_ticks_msec() - t0
	var other_count := 0
	for cell: Vector2i in other.props()._grid: other_count += other.props()._grid[cell].size()
	eq(other_count, count, "same colliders on another Earth object")
	print("  ensure_landmark_collision earth: first %d ms, cached %d ms, %d rule colliders" % [first, cached, count])
	ok(first < 3000, "first build is quick enough for a join (%d ms)" % first)

# ------------------------------------------------------------------------------------------------ 3. travel / doors

func test_leaving_a_building_through_the_room_puts_you_outside_its_door() -> void:
	var zone := RuleGame.get_zone("west_city")
	var door: Dictionary = {}
	for d: Dictionary in zone.doors():
		if str(d.get("interior", "")) == "interior_lab" and absf(float(d.x) - 1100.0) < 5.0:
			door = d
	ok(not door.is_empty(), "Kapsule Corporation door")
	var room := _room()
	var m := _member(room, "a", _slot("west_city", float(door.x), float(door.z)))
	var to: Variant = m.game.enter_building(door)
	eq(to, "interior_lab")
	room.travel_member("a", str(to))
	eq(m.game.zone.id, "interior_lab", "inside the lab")
	ok(m.game.zone.props().has_meta("landmark_collision"), "the interior got its landmark collision too")
	var back: Variant = m.game.leave_building()
	room.travel_member("a", str(back))
	var g: RuleGame = room.members["a"].game
	ok(g.zone is RulePlanet, "back on Earth")
	var dist := Vector2(g.player.pos.x - float(door.x), g.player.pos.z - float(door.z)).length()
	ok(dist < 4.0, "outside the door it was entered by, like solo (%.1f m away; the room used to drop you at the area spawn)" % dist)
	near(float(g.player.yaw), float(door.yaw), 0.01, "facing away from the door")

func test_same_planet_travel_flies_to_the_area_like_solo() -> void:
	var room := _room()
	var m := _member(room, "a", _slot("west_city", 1100.0, 100.0))
	var before: RuleGame = m.game
	room.travel_member("a", "kame_island")
	ok(room.members["a"].game == before, "same planet map: no new map is loaded")
	var sp: Dictionary = before.zone.region_spawn("kame_island")
	ok(Vector2(before.player.pos.x - float(sp.x), before.player.pos.z - float(sp.z)).length() < 0.01, "at the area's spawn")
	eq(before.current_region(), "kame_island")
