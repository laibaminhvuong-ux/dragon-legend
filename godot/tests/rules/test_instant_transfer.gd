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
