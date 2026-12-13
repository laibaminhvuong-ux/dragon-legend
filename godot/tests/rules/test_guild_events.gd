extends "res://tests/rules/story_case.gd"
# Adventurers' Guild + Event Map (tools/guild_hall.mjs, events.json guides): data, the Go waypoint, fast travel,
# dates / locked state shown by the Event Map, and the guild master.

func _amber(on: Variant) -> Session:
	RuleSeason.force = on
	var s := Session.new("Human")
	go(s, "amber_city")
	return s

func test_guild_and_event_data() -> void:
	var g: Dictionary = RuleTables.table("guild")
	eq(str(g.zone), "amber_city", "the guild is in Amber City")
	eq(str(g.landmark.type), "guildhall")
	ok(LandmarksGuild.TYPES.has("guildhall") and WorldLandmarks.has_builder("guildhall"), "the hall has a builder")
	var s := _amber(false)
	ok(s.game.zone.landmarks.any(func(l: Dictionary) -> bool: return str(l.type) == "guildhall" and str(l.get("region", "")) == "amber_city"),
		"the hall stands in Amber City on the Earth map, all year")
	ok(RuleTables.table("zones").amber_city.landmarks.all(func(l: Dictionary) -> bool: return str(l.type) != "guildhall"),
		"not in the zone data (Earth's baked terrain keys stay the same)")
	var master: Dictionary = RuleTables.table("characters").guild_master
	eq(RuleRuntime.rename_text(str(master.name)), str(master.name), "the guild master's name is shown as written")
	eq(RuleRuntime.rename_text(str(RuleTables.table("narrative").ambient.guild_master)), str(RuleTables.table("narrative").ambient.guild_master))
	var events: Dictionary = RuleTables.table("events")
	ok(events.has("xmas") and events.has("rift"), "the festival and the Rift Patrol story are on the map")
	for id: String in events:
		var gd: Dictionary = events[id].get("guide", {})
		ok(RuleTables.table("zones").has(str(gd.get("zone", ""))), id + " starts in a real area")
		for k: String in ["start", "description"]:
			ok(str(gd.get(k, "")) != "" and RuleRuntime.rename_text(str(gd[k])) == str(gd[k]), "%s %s shown as written" % [id, k])
		ok(not (gd.get("rewards", []) as Array).is_empty(), id + " lists its rewards")
		ok(gd.npc == "rift_recruiter" or s.story.npc.has(str(gd.npc)), id + " start NPC exists")
	RuleSeason.force = false

func test_go_points_the_waypoint_at_the_event_until_you_arrive() -> void:
	var s := _amber(true)
	ok(s.story.guide_event("xmas"), "Go")
	var r: Dictionary = s.story.navigation()
	eq(str(r.kind), "event"); eq(str(r.eventId), "xmas")
	var npc_at: Dictionary = s.story.npc_pos(s.story.npc.grandpa_frost)
	near(float(r.x), float(npc_at.x), 0.01, "waypoint on Grandpa")
	near(float(r.z), float(npc_at.z), 0.01)
	ok(s.story.waypoint() != null, "the world map and beacon get it")
	s.at(npc_at)
	var after: Variant = s.story.navigation()
	ok(after == null or str(after.get("kind", "")) != "event", "arriving clears the event waypoint")
	ok(not s.slot.story.flags.has("eventGuide"))
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "notify" and str(e.value.text).contains("starts here")), "told on arrival")
	s.story.guide_event("xmas")
	s.story.stop_event_guide()
	ok(not s.slot.story.flags.has("eventGuide"), "Stop guiding")
	ok(not s.story.guide_event("no_such_event"))
	RuleSeason.force = false

func test_travel_needs_the_area_unlocked_then_flies_there() -> void:
	var s := _amber(true)
	s.slot.story.unlocked.erase("snowpeak_village")
	ok(s.story.event_travel("xmas") is String, "no fast travel to an area you have never reached")
	s.slot.story.unlocked.append("snowpeak_village")
	eq(s.story.event_travel("xmas"), null, "fast travel once unlocked")
	eq(s.story.here(), "snowpeak_village", "flew across Earth")
	eq(str(s.slot.story.flags.get("eventGuide", "")), "xmas", "and the waypoint leads to Grandpa")
	RuleSeason.force = false
	ok(str(s.story.event_travel("xmas")).contains("not started"), "no travel to an event that is off")
	RuleSeason.force = false

func test_event_map_rows_show_dates_and_locks() -> void:
	var s := _amber(null)
	var rows: Array = EventMap.rows(s.story, {"year": 2026, "month": 12, "day": 13})
	var x: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "xmas")[0]
	ok(not x.live and str(x.when).contains("Starts Dec 15") and str(x.when).contains("in 2 days"), str(x.when))
	ok(str(x.where).contains("Snowpeak Village"), str(x.where))
	x = EventMap.rows(s.story, {"year": 2026, "month": 12, "day": 24}).filter(func(r: Dictionary) -> bool: return r.id == "xmas")[0]
	ok(x.live and str(x.when).contains("until Jan 6"), str(x.when))
	eq(EventMap.days_until([1, 2], {"year": 2026, "month": 12, "day": 31}), 2, "across the new year")
	var rift: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "rift")[0]
	ok(rift.locked and not rift.live, "Rift Patrol waits for the main story")
	ok(s.story.event_travel("rift") is String, "no gate before then")
	s.slot.quests[RuleTables.table("rift_missions").unlock_quest] = {"status": "done"}
	rift = EventMap.rows(s.story).filter(func(r: Dictionary) -> bool: return r.id == "rift")[0]
	ok(rift.live and not rift.locked, "open after the main story")
	ok(s.story.guide_event("rift"), "Go leads to Archivist Tem")
	var tem: Variant = s.story.rift_recruiter()
	near(float(s.story.navigation().x), float(tem.x), 0.01)
	eq(s.story.event_travel("rift"), null, "Enter the Time Nexus")
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "travel" and e.value.zone == "time_nexus"))
	RuleSeason.force = false

func test_guild_master_greets_in_the_hall() -> void:
	var s := _amber(false)
	var m: Dictionary = s.story.npc_pos(s.story.npc.guild_master)
	var g: Dictionary = RuleTables.table("guild")
	var hall: Dictionary = s.game.zone.place_in("amber_city", float(g.landmark.x), float(g.landmark.z))
	ok(Vector2(float(m.x) - float(hall.x), float(m.z) - float(hall.z)).length() < 7.0, "she stands inside the hall")
	s.at(m)
	eq(s.story.interact(), "ambient", "talks")
	ok(s.bus.log.any(func(e: Dictionary) -> bool: return e.event == "dialogue" and str(e.value.text).contains("map table")))
	RuleSeason.force = false
