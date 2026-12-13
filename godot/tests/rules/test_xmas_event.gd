extends "res://tests/rules/story_case.gd"
# Winter Festival (0.0.9 Christmas event, tools/xmas_event.mjs): the event window (RuleSeason), event-only NPCs, quests
# and decorations, the 25-gift hunt and its counter, the quest chain's unlock flags and the Frost King's phases.

const CHAIN := ["xmas_1_deliveries", "xmas_2_tree", "xmas_3_fawn", "xmas_4_gifts", "xmas_5_frost_king"]

func _snowpeak(on: bool) -> Session:
	RuleSeason.force = on
	var s := Session.new("Human")
	go(s, "snowpeak_village")
	return s

func test_window_dates_and_override() -> void:
	var ev: Dictionary = RuleTables.table("events").xmas
	eq([int(ev.from[0]), int(ev.from[1])], [12, 15], "starts Dec 15"); eq([int(ev.to[0]), int(ev.to[1])], [1, 6], "ends Jan 6")
	for d: Array in [[12, 15], [12, 24], [12, 31], [1, 1], [1, 6]]:
		ok(RuleSeason.in_window(d[0], d[1], ev.from, ev.to), "%d/%d is in the festival" % d)
	for d: Array in [[12, 14], [1, 7], [6, 1], [11, 30]]:
		ok(not RuleSeason.in_window(d[0], d[1], ev.from, ev.to), "%d/%d is not" % d)
	ok(RuleSeason.in_window(3, 5, [3, 1], [3, 9]) and not RuleSeason.in_window(3, 10, [3, 1], [3, 9]), "a window inside one year")
	RuleSeason.force = null
	ok(RuleSeason.active("xmas", {"month": 12, "day": 25}), "the date decides when nothing forces it")
	ok(not RuleSeason.active("xmas", {"month": 7, "day": 4}))
	ok(not RuleSeason.active("no_such_event", {"month": 12, "day": 25}), "unknown events are off")
	RuleSeason.force = true
	ok(RuleSeason.active("xmas", {"month": 7, "day": 4}), "forced on")
	RuleSeason.force = false
	ok(not RuleSeason.active("xmas", {"month": 12, "day": 25}), "forced off")
	eq(RuleSeason.landmarks("snowpeak_village"), [], "no decorations while off")

func test_event_content_only_while_active() -> void:
	var s := _snowpeak(false)
	var ids: Array = s.story.npcs().map(func(n: Dictionary) -> String: return str(n.id))
	ok("grandpa_frost" not in ids, "Grandpa Frost is away out of season")
	ok(not s.story.can_accept(s.story.quest.xmas_1_deliveries), "no festival quests out of season")
	ok(s.game.zone.landmarks.filter(func(l: Dictionary) -> bool: return str(l.type).begins_with("xmas")).is_empty(), "no decorations on Earth")
	s = _snowpeak(true)
	ids = s.story.npcs().map(func(n: Dictionary) -> String: return str(n.id))
	for id: String in ["grandpa_frost", "xmas_tamsin", "xmas_bram", "xmas_pell"]:
		ok(id in ids, id + " is in Snowpeak during the festival")
	ok("frost_king" not in ids and "xmas_frostfawn_lost" not in ids, "boss and lost fawn wait for their quests")
	ok(s.story.can_accept(s.story.quest.xmas_1_deliveries), "the first festival quest is offered")
	var types := {}
	for l: Dictionary in s.game.zone.landmarks:
		if str(l.get("type", "")) in LandmarksXmas.TYPES:
			types[str(l.region) + ":" + str(l.type)] = true
	for k: String in ["snowpeak_village:xmastree", "snowpeak_village:xmasgifts", "snowpeak_village:snowman", "snowpeak_village:xmaslamp",
			"amber_city:xmastree", "west_city:xmastree", "harbor_town:xmastree"]:
		ok(types.has(k), k + " decorates Earth")
	RuleSeason.force = false

func test_quest_chain_completes_with_flags_and_gift_counter() -> void:
	var s := _snowpeak(true)
	var zeni_before: float = float(s.slot.zeni)
	for id: String in CHAIN:
		var q: Dictionary = s.story.quest[id]
		eq(str(q.get("event", "")), "xmas", id + " is a festival quest")
		if id == "xmas_4_gifts":   # the counter while hunting
			s.at(s.story.npc_pos(s.story.npc.grandpa_frost))
			ok(s.story.accept_quest(id), "accept the gift hunt")
			eq(s.story.progress_text(q), "Gifts 0/25", "HUD / quest log counter")
			var step: Dictionary = q.steps[0]
			eq(step.spots.size(), 25, "25 gifts")
			eq(s.story.pickups().size(), 25, "all 25 are on the Earth map")
			eq(str(s.story.pickups()[0].item), "gift")
			var first: Dictionary = step.spots[0]
			go(s, str(first.zone)); s.at(spot_at(s, first, step)); s.story.update(1.0 / 60)
			eq(s.story.progress_text(q), "Gifts 1/25", "one found")
			eq(s.story.pickups().size(), 24, "a found gift leaves the map")
			RuleSeason.force = false   # season over with the hunt still active: it sleeps (no 24 beams on Earth all year)
			ok(s.story.pickups().is_empty() and q not in s.story.active_quests(), "an out-of-season event quest sleeps")
			RuleSeason.force = true
			eq(s.story.pickups().size(), 24, "and wakes with the event, progress kept")
			run_steps(s, q)
		else:
			play(s, q)
		ok(s.story.is_done(id), id + " done")
	var flags: Dictionary = s.slot.story.flags
	for f: String in RuleTables.table("events").xmas.flags.values():
		ok(flags.get(f, false), "unlock flag " + f)
	ok(float(s.slot.zeni) - zeni_before >= 98000.0, "zeni rewards paid (%d)" % int(float(s.slot.zeni) - zeni_before))
	var ids: Array = s.story.npcs().map(func(n: Dictionary) -> String: return str(n.id))
	ok("xmas_frostfawn" in ids and "frost_king" not in ids, "Pip is home, the King is gone")
	RuleSeason.force = false

func test_frost_king_phases() -> void:
	var s := _snowpeak(true)
	for id: String in CHAIN.slice(0, 4):
		s.slot.quests[id] = {"status": "done", "step": 0, "completions": 1}
	s.slot.level = 340
	var q: Dictionary = s.story.quest.xmas_5_frost_king
	s.at(s.story.npc_pos(s.story.npc.grandpa_frost))
	ok(s.story.accept_quest(q.id), "accept the boss quest")
	var rows: Array = s.story.encounters().filter(func(r: Dictionary) -> bool: return r.key == "frost_king")
	eq(rows.size(), 1, "the Frost King's boss row")
	if rows.is_empty():
		RuleSeason.force = false
		return
	eq(int(rows[0].level), 340, "fights at the player's level")
	s.game.combat.sync()
	var found: Array = s.game.combat.enemies.filter(func(e: Dictionary) -> bool: return e.key == "frost_king")
	eq(found.size(), 1, "spawned")
	if found.is_empty():
		RuleSeason.force = false
		return
	var e: Dictionary = found[0]
	eq(str(e.name), "The Rime King")
	ok(not e.has("form") or str(e.form) == "", "opens in his base look")
	e.health = e.maxHealth * 0.6
	s.game.combat.update(0, {})
	eq(str(e.form), "FrostKingStorm", "storm phase")
	e.health = e.maxHealth * 0.2
	s.game.combat.update(0, {})
	eq(str(e.form), "Giant", "last phase through the Giant size path")
	near(float(s.game.combat.body_size(e)), 3.0, 1e-6, "giant size")
	ok(float(e.damageMultiplier) <= 1.25 + 1e-6, "damage x%.2f at most x1.25" % float(e.damageMultiplier))
	var own: Dictionary = RuleTables.table("characters").frost_king.look.formLooks
	eq(str(own.Giant), "FrostKingCrystal", "the giant shows his crystal look")
	RuleSeason.force = false
