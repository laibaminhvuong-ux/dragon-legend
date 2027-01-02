extends "res://tests/rules/game_case.gd"
# Player forms made from look-only form_looks (tools/godot_additions.mjs playerFormLines, 2026-11-13): the Saiyar
# god / wrathful line and the Frost Fiend suppressed shapes. Data parity, tiers, unlock paths, apply + restore.
const ADDED := {"SSJRose": ["Saiyan","HalfSaiyan"], "Wrathful": ["Saiyan","HalfSaiyan"], "SSJBroly": ["Saiyan","HalfSaiyan"],
	"SSJBlueEvolved": ["Saiyan","HalfSaiyan"], "SecondForm": ["FrostDemon"], "ThirdForm": ["FrostDemon"]}
const CANON := ["Saiyan", "Goku", "Vegeta", "Broly", "Frieza", "Black", "Trunks", "Zamasu"]

func test_data_parity_for_every_added_form() -> void:
	var forms: Dictionary = RuleTables.table("forms")
	var looks: Dictionary = RuleTables.table("form_looks")
	var races: Dictionary = RuleTables.table("races")
	var quests: Dictionary = {}
	for q: Dictionary in RuleTables.table("quests"):
		quests[q.id] = q
	var npcs: Dictionary = {}
	for n: Dictionary in RuleTables.table("npcs"):
		npcs[n.id] = n
	var zones: Dictionary = RuleTables.table("zones")
	var listed: Array = RuleTables.table("godot_additions").get("forms", [])
	eq(listed.size(), ADDED.size(), "godot_additions.forms lists every added form")
	var prog := RuleProgression.new()
	for id: String in ADDED:
		ok(id in listed, "%s listed as Godot-only" % id)
		ok(forms.has(id), "%s is a form" % id)
		if not forms.has(id):
			continue
		var f: Dictionary = forms[id]
		ok(looks.has(id), "%s has a form look" % id)
		for word: String in CANON:
			ok(not str(f.name).contains(word), "%s display name '%s' is renamed" % [id, f.name])
		ok(float(f.multiplier) > 1.0 and float(f.kiDrain) > 0, "%s has a multiplier and a ki cost" % id)
		eq(str(f.unlockQuest), "Form_" + id)
		ok(quests.has(f.unlockQuest), "%s unlock quest exists" % id)
		var q: Dictionary = quests.get(f.unlockQuest, {})
		eq(int(q.get("level", -1)), int(f.unlockLevel), "%s quest level = unlock level" % id)
		eq(q.get("rewards", {}).get("forms", []), [id], "%s quest gives the form" % id)
		ok(npcs.has(q.get("giver", "")), "%s giver exists" % id)
		for s: Dictionary in q.get("steps", []):
			ok(not s.has("zone") or zones.has(s.zone), "%s step zone %s" % [id, s.get("zone")])
		for after: String in q.get("after", []):
			ok(quests.has(after), "%s prerequisite %s exists" % [id, after])
		for race: String in ADDED[id]:
			ok(id in races[race].forms, "%s in the %s form list" % [id, race])
			ok(prog.form_for_race(id, race), "%s usable by %s" % [id, race])
		for race: String in races:
			if race not in ADDED[id]:
				ok(not prog.form_for_race(id, race), "%s not for %s" % [id, race])
		if f.has("mastery"):
			ok(q.get("automatic", false), "%s mastery quest is automatic" % id)
			ok(RuleTables.table("mastery_evolutions").any(func(e: Dictionary) -> bool: return e.to == id), "%s mastery edge" % id)

func test_tiers_sit_between_existing_forms_and_below_the_race_top() -> void:
	var forms: Dictionary = RuleTables.table("forms")
	var m := func(id: String) -> float: return float(forms[id].multiplier)
	ok(m.call("SSJGod") < m.call("Wrathful") and m.call("Wrathful") < m.call("SSJBlue"), "Wrathful between God and Blue")
	eq(m.call("SSJRose"), m.call("SSJBlue"), "Rosé is Blue's equal")
	eq(int(forms.SSJRose.unlockLevel), int(forms.SSJBlue.unlockLevel))
	ok(m.call("SSJBlue") < m.call("SSJBroly") and m.call("SSJBroly") < m.call("SSJBlueEvolved"), "Wrathful SSJ, then Blue Evolved")
	ok(m.call("SSJBlueEvolved") < m.call("LegendarySSJ"), "Blue Evolved stays below Legendary")
	ok(1.0 < m.call("SecondForm") and m.call("SecondForm") < m.call("ThirdForm") and m.call("ThirdForm") < m.call("FinalForm"),
		"suppressed shapes below the Final Form")
	ok(int(forms.ThirdForm.unlockLevel) < int(forms.FinalForm.unlockLevel), "and reached before it")
	var added: Array = RuleTables.table("godot_additions").forms
	for race: String in ["Saiyan", "FrostDemon"]:
		var top := 0.0
		for id: String in RuleTables.table("races")[race].forms:
			if id not in added:
				top = maxf(top, m.call(id))
		for id: String in RuleTables.table("races")[race].forms:
			if id in added:
				ok(m.call(id) < top, "%s below the %s top tier" % [id, race])

func test_each_form_applies_and_restores() -> void:
	for id: String in ADDED:
		for race: String in ADDED[id]:
			var g := fresh(race, 2000)
			g.slot.forms = [id]
			var base_hp: float = g.player.maxHealth
			var base_str: float = g.player.strength
			g.player.ki = g.player.maxKi
			ok(id in g.form_order(), "%s %s in the picker" % [race, id])
			eq(g.select_form(id), null, "%s %s transforms" % [race, id])
			eq(g.player.form, id)
			near(g.player.strength, base_str * float(g.forms.forms[id].multiplier), 1e-6, "%s strength x multiplier" % id)
			ok(g.player.maxHealth > base_hp, "%s raises max health" % id)
			ok(g.player.ki < g.player.maxKi, "%s costs ki to enter" % id)
			eq(g.select_form(""), null, "%s back to base" % id)
			eq(g.player.form, "")
			near(g.player.maxHealth, base_hp, 1e-6, "%s max health restored" % id)
			near(g.player.strength, base_str, 1e-6, "%s strength restored" % id)

func test_locked_until_level_and_race() -> void:
	var g := fresh("Saiyan", 1100)
	g.slot.forms = ["Wrathful", "SSJRose"]
	ok(g.select_form("Wrathful") != null, "Wrathful needs level 1150")
	g.slot.level = 1150
	eq(g.select_form("Wrathful"), null)
	ok(g.select_form("SSJRose") != null, "Rosé needs level 1250")
	var h := fresh("Human", 2000)
	h.slot.forms = ["SSJRose", "SecondForm"]
	ok(h.select_form("SSJRose") != null and h.select_form("SecondForm") != null, "other races cannot use them")

func test_mastery_evolutions() -> void:
	var g := fresh("Saiyan", 2000)
	g.slot.forms = ["Wrathful", "SSJBlue"]
	g.player.ki = g.player.maxKi
	eq(g.select_form("Wrathful"), null)
	g.add_form_mastery(1000)
	ok("SSJBroly" in g.slot.forms, "Wrathful mastery -> Wrathful Super Saiyar")
	eq(g.player.form, "SSJBroly")
	eq(g.slot.quests.Form_SSJBroly.status, "done")
	g.player.ki = g.player.maxKi
	eq(g.select_form("SSJBlue"), null)
	g.add_form_mastery(1600)
	ok("SSJBlueEvolved" not in g.slot.forms, "Blue Evolved waits for the Granolah chapter")
	g.slot.quests.m38_granolah = {"status": "done"}
	g.add_form_mastery(1)
	ok("SSJBlueEvolved" in g.slot.forms, "then evolves")
	var p: Dictionary = g.mastery.mastery_progress(g.slot, "SSJBlue")
	eq(p.next, null, "nothing left after Blue Evolved")
	var f := fresh("FrostDemon", 199)
	f.slot.forms = ["SecondForm"]
	f.player.ki = f.player.maxKi
	eq(f.select_form("SecondForm"), null)
	eq(f.mastery.mastery_progress(f.slot, "SecondForm").next, "ThirdForm")
	f.add_form_mastery(1000)
	ok("ThirdForm" not in f.slot.forms, "Third Form needs level 200")
	f.slot.level = 200
	f.add_form_mastery(1)
	eq(f.player.form, "ThirdForm")

# ---- the First Form became the Frost race's base look (0.1.2): RuleSchema._frost_first_form
func _old_frost(level: int, extra: Dictionary) -> Dictionary:
	var sc := RuleSchema.new()
	var s: Dictionary = sc.new_slot(sc.default_look("FrostDemon"), 1000)
	s.level = level
	s.merge(extra.duplicate(true), true)
	return s

func _game(slot: Dictionary) -> RuleGame:
	return RuleGame.new(0, RuleSchema.new().normalize(slot))

func test_frost_form_order_starts_at_the_second_form() -> void:
	eq(RuleTables.table("races").FrostDemon.forms, ["SecondForm", "ThirdForm", "FinalForm", "FullPower", "Golden", "Black"])
	ok(not RuleTables.table("forms").has("FirstForm"), "no transformation of its own any more")
	var g := _game(_old_frost(2000, {"forms": ["Black", "FirstForm", "ThirdForm", "FinalForm", "SecondForm"]}))
	eq(g.form_order(), ["SecondForm", "ThirdForm", "FinalForm", "Black"], "the picker")
	ok(g.select_form("FirstForm") != null, "cannot be entered")
	eq(g.player.form, "")

func test_a_save_with_the_first_form_gets_the_second_and_is_never_weaker() -> void:
	for level: int in [100, 149, 2000]:
		var g := _game(_old_frost(level, {"forms": ["FirstForm"], "formMastery": {"FirstForm": 320.0},
			"quests": {"Form_FirstForm": {"status": "done", "completions": 1}}, "loadout": {"favoriteForms": ["FirstForm"]}}))
		eq(g.form_order(), ["SecondForm"])
		near(float(g.slot.formMastery.SecondForm), 320.0, 1e-6, "mastery goes on towards the Third Form")
		near(float(g.slot.formMastery.FirstForm), 320.0, 1e-6, "the old entry is kept")
		eq(g.slot.loadout.favoriteForms, ["SecondForm"])
		eq(g.slot.quests.Form_SecondForm.status, "done", "no second reward for the same quest")
		var base: float = g.player.strength
		g.player.ki = g.player.maxKi
		eq(g.select_form("SecondForm"), null)
		ok(g.player.strength >= base * 1.15, "at least as strong as in the old First Form")

func test_first_form_migration_never_lowers_and_repeats_safely() -> void:
	var sc := RuleSchema.new()
	var old := _old_frost(300, {"forms": ["FirstForm", "SecondForm", "ThirdForm", "FinalForm"], "formMastery": {"FirstForm": 600.0, "SecondForm": 950.0, "ThirdForm": 5.0},
		"quests": {"Form_FirstForm": {"status": "done", "completions": 1}, "Form_SecondForm": {"status": "done", "completions": 1, "mastery": true}},
		"loadout": {"favoriteForms": ["SecondForm", "FirstForm"]}})
	var back: Dictionary = sc.import_code(sc.export_code({"version": 9, "slots": [old, null, null]}))
	ok(back.ok, "an older save code")
	var s: Dictionary = back.profile.slots[0]
	eq(s.forms, ["FirstForm", "SecondForm", "ThirdForm", "FinalForm"])
	near(float(s.formMastery.SecondForm), 950.0, 1e-6)
	near(float(s.formMastery.ThirdForm), 5.0, 1e-6)
	eq(s.loadout.favoriteForms, ["SecondForm"])
	ok(s.quests.Form_SecondForm.mastery, "its own record stays")
	eq(sc.normalize(s), s, "a second pass changes nothing")
	var human: Dictionary = sc.new_slot(sc.default_look("Human"), 1000)
	human.forms = ["FirstForm"]
	eq(sc.normalize(human).forms, ["FirstForm"], "other races are left alone")

func test_first_form_quest_in_progress_carries_on() -> void:
	var sc := RuleSchema.new()
	var s := _old_frost(120, {"quests": {"m04_kaioken": {"status": "done"}, "Form_FirstForm": {"status": "active", "step": 0, "t": 31.0, "count": 0, "collected": [], "completions": 0}}})
	s.story.flags.trackedQuest = "Form_FirstForm"
	var n: Dictionary = sc.normalize(s)
	eq(n.quests.Form_SecondForm.status, "active")
	near(float(n.quests.Form_SecondForm.t), 31.0, 1e-6, "training time kept")
	eq(n.story.flags.trackedQuest, "Form_SecondForm")
	ok(n.forms.is_empty(), "not given before it is earned")
	var g := RuleGame.new(0, n)
	var story := RuleStory.new(g, null)
	eq(story.active_quests().map(func(q: Dictionary) -> String: return q.id), ["Form_SecondForm"])
	story.advance(story.quest.Form_SecondForm)
	ok("SecondForm" in g.slot.forms, "finishing it gives the Second Form")
	# given up under the old name, taken again under the new one: the old entry must not undo it
	var a: Dictionary = sc.normalize(_old_frost(120, {"quests": {"Form_FirstForm": {"status": "abandoned", "step": 0}}}))
	a.quests.Form_SecondForm = {"status": "active", "step": 0, "t": 9.0}
	eq(sc.normalize(a).quests.Form_SecondForm, {"status": "active", "step": 0, "t": 9.0})

func test_damaged_first_form_entries_do_no_harm() -> void:
	var sc := RuleSchema.new()
	for bad: Variant in [null, "x", -5, []]:
		var n: Dictionary = sc.normalize(_old_frost(300, {"formMastery": {"FirstForm": bad, "SecondForm": 40.0}, "quests": {"Form_FirstForm": bad}, "story": bad}))
		near(float(n.formMastery.SecondForm), 40.0, 1e-6)
		ok(n.forms.is_empty())
