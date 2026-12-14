extends "res://tests/rules/story_case.gd"
# Instant Transfer (the I key, RuleStory.transfer_*): locked until learned from the Yardrat Elder, objective first,
# places with the pilot's gates, landing on free ground, blocked states, cooldown, favourites through normalize.

func _learned(area: String = "amber_city") -> Session:
	var s := Session.new("Human")
	go(s, area)
	s.slot.moves.append("InstantTransmission")
	return s

## Runs the rules until the pending jump lands.
func _land(s: Session) -> void:
	for i: int in 60:
		s.game.time += 1.0 / 60.0
		s.story.update(1.0 / 60.0)
		if s.story.transfer_pending.is_empty():
			return

func test_locked_until_learned() -> void:
	var s := Session.new("Human")
	ok(not s.story.transfer_learned())
	ok(str(s.story.transfer_blocked()).contains("haven't learned"), "a toast that says so, no spoiler")
	ok(str(s.story.instant_transfer("objective")).contains("haven't learned"), "no jump before")
	s.slot.story.items.instantTransmission = 1
	ok(s.story.transfer_learned(), "older saves with the Elder's reward item count")
	s.slot.story.items.erase("instantTransmission")
	s.slot.moves.append("InstantTransmission")
	eq(s.story.transfer_blocked(), null, "learned: usable")

func test_objective_first_and_lands_near_it() -> void:
	var s := _learned("earth_plains")
	var rows: Array = s.story.transfer_options()
	ok(not rows.is_empty() and str(rows[0].key) == "objective", "the next objective is the first row")
	var nav: Variant = s.story.navigation()
	if nav is Dictionary and nav.has("x") and s.game.zone.has_region(str(nav.zone)):
		near(float(rows[0].x), float(nav.x), 0.01, "same target as the HUD arrow")
	var start: Vector3 = s.game.player.pos
	eq(s.story.instant_transfer("objective"), null, "on the way")
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "attack" and str(e.value.get("move_id", "")) == "InstantTransmission" and str(e.value.phase) == "release"), "departure fx + pose")
	_land(s)
	ok(s.game.player.pos != start or rows[0].get("x") == null, "moved")
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "attack" and str(e.value.get("phase", "")) == "impact"), "arrival fx")
	ok(str(s.story.transfer_blocked()).contains("recharging"), "short cooldown")

func test_places_use_the_pilot_gates() -> void:
	var s := _learned()
	var places: Array = s.story.transfer_options().filter(func(r: Dictionary) -> bool: return r.group == "place")
	var pilot: Array = s.story.travel_options(true).filter(func(o: Dictionary) -> bool: return str(RuleTables.table("zones")[o.zone].get("kind", "")) != "interior")
	eq(places.map(func(r: Dictionary) -> String: return str(r.zone)), pilot.map(func(o: Dictionary) -> String: return str(o.zone)), "same areas as the pilot")
	for i: int in places.size():
		eq(bool(places[i].locked), bool(pilot[i].locked), str(places[i].zone) + " same level gate")
	var locked: Array = places.filter(func(r: Dictionary) -> bool: return r.locked)
	if not locked.is_empty():
		ok(str(s.story.instant_transfer(str(locked[0].key))).contains("Reach Lv."), "a locked area refuses")
	ok(str(s.story.instant_transfer("zone:nowhere")) != "", "unknown keys refuse")

func test_spots_land_on_free_ground() -> void:
	for area: String in ["amber_city", "snowpeak_village", "west_city"]:
		var s := _learned(area)
		var spots: Array = s.story.transfer_options().filter(func(r: Dictionary) -> bool: return r.group == "spot")
		ok(not spots.is_empty(), area + " has named spots")
		if area == "amber_city":
			ok(spots.any(func(r: Dictionary) -> bool: return str(r.name) == "Adventurers' Guild"), "the guild is a spot")
		var z: RuleZone = s.game.zone
		for r: Dictionary in spots:
			var p: Vector3 = s.story.transfer_spot(float(r.x), float(r.z))
			ok(z.surface_at(p.x, p.z) != "water", "%s: not in water" % r.name)
			ok(z.inside_building(p.x, p.z).is_empty(), "%s: not inside a building" % r.name)
			ok(p.y >= z.height_at(p.x, p.z) - 0.01, "%s: not under the ground" % r.name)
			ok(p.y >= z.ground_at(p.x, p.z, p.y) - 0.01, "%s: on the floor, not under it" % r.name)
			for c: Dictionary in z.props().near(p.x, p.z, 0.5):
				ok(not (p.y <= float(c.top) and RuleZone._overlaps(c, p.x, p.z, 0.4)), "%s: not in a collider" % r.name)
	var s2 := _learned()
	var guild: Dictionary = s2.story.transfer_options().filter(func(r: Dictionary) -> bool: return str(r.name) == "Adventurers' Guild")[0]
	eq(s2.story.instant_transfer(str(guild.key)), null)
	_land(s2)
	ok(Vector2(s2.game.player.pos.x - float(guild.x), s2.game.player.pos.z - float(guild.z)).length() < 30.0, "landed at the guild")

func test_blocked_states() -> void:
	var s := _learned()
	s.game.player.stun = 1.0
	ok(str(s.story.transfer_blocked()).contains("feet"), "knocked down")
	s.game.player.stun = 0.0
	s.game.combat.enemies.append({"key": "test_boss", "boss": true, "health": 10.0, "aggro": true, "pos": Vector3.ZERO})
	ok(str(s.story.transfer_blocked()).contains("boss"), "boss fight")
	s.game.combat.enemies.pop_back()
	eq(s.story.transfer_blocked(), null)
	var i := Session.new("Human")
	i.enter("interior_home")
	i.slot.moves.append("InstantTransmission")
	ok(str(i.story.transfer_blocked()).contains("outside"), "not inside a building's room")

func test_favourites_pin_and_survive_normalize() -> void:
	var s := _learned()
	var places: Array = s.story.transfer_options().filter(func(r: Dictionary) -> bool: return r.group != "objective")
	var last: Dictionary = places[places.size() - 1]
	s.story.toggle_transfer_favorite(str(last.key))
	var rows: Array = s.story.transfer_options()
	var first_other: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.group != "objective")[0]
	eq(str(first_other.key), str(last.key), "pinned to the top")
	ok(first_other.fav)
	var n: Dictionary = RuleSchema.new().normalize(s.slot)
	eq(n.loadout.transferFavs, [str(last.key)], "kept by normalize")
	var bad: Dictionary = s.slot.duplicate(true)
	bad.loadout.transferFavs = [3, "a", "a", null]
	eq(RuleSchema.new().normalize(bad).loadout.transferFavs, ["a"], "junk dropped")
	var old: Dictionary = s.slot.duplicate(true)
	old.loadout.erase("transferFavs")
	ok(not RuleSchema.new().normalize(old).loadout.has("transferFavs"), "old saves stay as they were")
	s.story.toggle_transfer_favorite(str(last.key))
	ok(not s.slot.loadout.has("transferFavs"), "unpinned")

func test_ki_marks_place_name_rename_delete_and_cap() -> void:
	var s := _learned()
	s.slot.moves.erase("InstantTransmission")
	ok(str(s.story.place_ki_mark()).contains("haven't learned"), "gated by learning Instant Transfer")
	s.slot.moves.append("InstantTransmission")
	eq(s.story.place_ki_mark(), null)
	var m: Dictionary = s.story.ki_marks()[0]
	ok(str(m.name).begins_with("Amber City"), "named after the area: " + str(m.name))
	ok(str(m.name).contains(" · "), "and a landmark near it: " + str(m.name))
	var rows: Array = s.story.transfer_options()
	eq(str(rows[0].key), "objective", "objective stays first")
	eq(str(rows[1].group), "mark", "Ki Marks right after it")
	eq(s.story.rename_ki_mark(0, "  Home base  "), null)
	eq(str(s.story.ki_marks()[0].name), "Home base")
	ok(s.story.rename_ki_mark(0, "   ") is String, "blank names refused")
	ok(s.story.rename_ki_mark(5, "x") is String, "unknown mark refused")
	eq(s.story.place_ki_mark(), null)
	eq(s.story.place_ki_mark(), null)
	ok(str(s.story.place_ki_mark()).contains("Delete one"), "three at most")
	var n: Dictionary = RuleSchema.new().normalize(s.slot)
	eq(n.loadout.kiMarks.size(), 3, "kept by normalize")
	var bad: Dictionary = s.slot.duplicate(true)
	bad.loadout.kiMarks = [{"name": "ok", "map": "earth", "zone": "amber_city", "x": 1, "z": 2}, {"name": 3}, "junk", {"name": "nan", "map": "a", "zone": "b", "x": NAN, "z": 0}]
	eq(RuleSchema.new().normalize(bad).loadout.kiMarks.size(), 1, "junk dropped")
	var old: Dictionary = s.slot.duplicate(true)
	old.loadout.erase("kiMarks")
	ok(not RuleSchema.new().normalize(old).loadout.has("kiMarks"), "old saves stay as they were")
	for i: int in 3:
		s.story.delete_ki_mark(0)
	ok(not s.slot.loadout.has("kiMarks"), "all deleted")
	var i := Session.new("Human")
	i.enter("interior_home")
	i.slot.moves.append("InstantTransmission")
	ok(str(i.story.place_ki_mark()).contains("indoors"), "not inside a room")

func test_ki_mark_same_map_jump_and_other_map_trip() -> void:
	var s := _learned()
	var mark_pos: Vector3 = s.game.player.pos
	eq(s.story.place_ki_mark(), null)
	s.at({"x": mark_pos.x + 120.0, "z": mark_pos.z + 40.0})
	eq(s.story.instant_transfer("mark:0"), null)
	_land(s)
	ok(Vector2(s.game.player.pos.x - mark_pos.x, s.game.player.pos.z - mark_pos.z).length() < 30.0, "same map: back at the mark")
	var map: String = str(s.game.zone.id)
	s.enter("namek")
	s.game.time = 100.0
	var row: Dictionary = s.story.transfer_options().filter(func(r: Dictionary) -> bool: return str(r.key) == "mark:0")[0]
	ok(not row.has("x") and row.arrive.map == map, "other map: a trip %s" % row)
	eq(s.story.instant_transfer("mark:0"), null)
	_land(s)
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "travel" and str(e.value.zone) == "amber_city"), "travels to the mark's area")
	ok(s.slot.has("transferArrive"), "landing saved")
	s.slot.zone = "amber_city"   # the play scene loads the new map from the saved slot
	s.game = RuleGame.new(0, s.slot, s.bus)
	s.story = StoryRules.new(s.game, s.bus)
	s.story.update(1.0 / 60.0)
	ok(not s.slot.has("transferArrive"), "used once")
	ok(Vector2(s.game.player.pos.x - mark_pos.x, s.game.player.pos.z - mark_pos.z).length() < 30.0, "lands at the mark, not the area's spawn")

func test_event_notice_once_per_run_with_go_now() -> void:
	RuleSeason.force = null   # the runner switches events off; these checks pass their own dates
	var s := _learned()
	eq(s.story.event_notice({"year": 2026, "month": 7, "day": 1}), null, "nothing in summer")
	var n: Variant = s.story.event_notice({"year": 2026, "month": 12, "day": 20})
	ok(n is Dictionary and n.id == "xmas", "the festival opened")
	eq(str(n.key), "xmas:2026")
	ok(str(n.start) != "", "one line saying where it starts")
	eq(str(s.story.event_notice({"year": 2027, "month": 1, "day": 2}).key), "xmas:2026", "January belongs to the run that opened in December")
	s.story.dismiss_event_notice(str(n.key))
	eq(s.story.event_notice({"year": 2026, "month": 12, "day": 21}), null, "shown once")
	ok(s.story.event_notice({"year": 2027, "month": 12, "day": 16}) is Dictionary, "next year's festival is new")
	eq(RuleSchema.new().normalize(s.slot).story.flags.eventNotices, ["xmas:2026"], "kept in the save")
	RuleSeason.force = true
	eq(s.story.event_go_now("xmas"), null, "learned: Instant Transfer goes")
	ok(not s.story.transfer_pending.is_empty())
	eq(str(s.story.state.flags.get("eventGuide", "")), "xmas", "the waypoint is set too")
	var fresh := Session.new("Human")
	go(fresh, "amber_city")
	ok(str(fresh.story.event_go_now("xmas")).contains("Waypoint"), "not learned: the waypoint only")
	ok(fresh.story.transfer_pending.is_empty())
	RuleSeason.force = false

func test_time_nexus_notice_once_when_rift_patrol_opens() -> void:
	var s := _learned()
	eq(s.story.event_notice(), null, "main story not finished: nothing")
	s.slot.quests[RuleTables.table("rift_missions").unlock_quest] = {"status": "done", "step": 0, "completions": 1}
	var n: Variant = s.story.event_notice()
	ok(n is Dictionary and n.key == "rift", "Rift Patrol just opened: %s" % n)
	eq(str(n.title), "The Time Nexus is open")
	s.story.dismiss_event_notice("rift")
	eq(s.story.event_notice(), null, "once")
	s.slot.story.flags.eventNotices = []
	s.slot.story.flags.riftPatrol = true
	eq(s.story.event_notice(), null, "not for fighters who already joined")
	s.slot.story.flags.erase("riftPatrol")
	eq(s.story.event_go_now("rift"), null, "Go now: through the Nexus gate")
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "travel" and str(e.value.zone) == "time_nexus"), "travels to the Time Nexus")

class FakeRoom extends RefCounted:
	var rows: Array = []
	func teammates(_id: String) -> Array: return rows

func test_teammate_rows_refuse_rooms_rift_missions_and_unknown_areas() -> void:
	var s := _learned()
	var room := FakeRoom.new()
	s.game.combat.party = weakref(room)
	var map: String = str(s.game.zone.id)
	room.rows = [{"id": "friend:a", "name": "Ana", "map": map, "zone": "amber_city", "level": 5, "x": 10.0, "z": 10.0},
		{"id": "friend:b", "name": "Bo", "map": "interior_home", "zone": "interior_home", "level": 5, "x": 0.0, "z": 0.0, "indoors": true},
		{"id": "friend:c", "name": "Cy", "map": "echo_prison", "zone": "echo_prison", "level": 5, "x": 0.0, "z": 0.0, "rift": true},
		{"id": "friend:d", "name": "Di", "map": "namek", "zone": "nameck_east", "level": 5, "x": 0.0, "z": 0.0}]
	var rows: Array = s.story.transfer_options().filter(func(r: Dictionary) -> bool: return r.group == "mate")
	eq(rows.size(), 4, "a row per teammate")
	ok(rows[0].has("x") and str(rows[0].sub).contains("Amber City"), "same map: a jump beside them")
	ok(str(s.story.instant_transfer("mate:friend:b")).contains("indoors"))
	ok(str(s.story.instant_transfer("mate:friend:c")).contains("Rift"))
	ok(str(s.story.instant_transfer("mate:friend:d")).contains("haven't been"), "the pilot's unlock rule")
	eq(s.story.instant_transfer("mate:friend:a"), null)
