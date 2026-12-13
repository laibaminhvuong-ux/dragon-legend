extends "res://tests/rules/game_case.gd"
# Task C: story cutscenes (story_scenes.json, RuleCutsceneRules.story_chain / steps_for): every scene points at a real
# quest / Rift mission / arc and real speakers, lines are short and use renamed names only, each fires once.
const Scenes = preload("res://rules/cutscene_rules.gd")
const OPS := ["shot", "line", "face", "move", "dash", "expr", "gesture", "aura", "clash", "beam", "shake", "wait", "fight"]

func _canon() -> Array:
	var names: Dictionary = RuleTables.table("names")
	var out: Array = ["Saiyan", "Majin"]
	for pair: Array in names.NAMES + names.TERMS:
		out.append(str(pair[0]))
	return out

func test_every_scene_points_at_real_story_and_speakers() -> void:
	var table := Scenes.story_table()
	ok(table.size() >= 60, "%d story scenes" % table.size())
	var quests := {}
	for q: Dictionary in RuleTables.table("quests"): quests[q.id] = q
	var missions := {}
	var arcs := {}
	for m: Dictionary in RuleTables.table("rift_missions").missions:
		missions[m.id] = true; arcs[str(int(m.arc))] = true
	var npcs := {}
	for n: Dictionary in RuleTables.table("npcs"): npcs[n.id] = true
	var chars: Dictionary = RuleTables.table("characters")
	var canon := _canon()
	for id: String in table:
		var kind := id.get_slice(":", 0)
		var ref := id.get_slice(":", 1)
		match kind:
			"start", "done": ok(quests.has(ref), id + ": quest exists")
			"rift_start", "rift_end", "rift_boss": ok(missions.has(ref), id + ": mission exists")
			"rift_arc_start", "rift_arc_end": ok(arcs.has(ref), id + ": arc exists")
			_: ok(id in ["rift_intro", "rift_ending"], id + ": known id")
		ok(str(table[id].get("stage", "talk")) in ["talk", "fight"], id + ": stage")
		for line: Array in table[id].lines:
			var who := str(line[0])
			ok(who in ["", "you", "boss"] or npcs.has(who) or chars.has(who), "%s: speaker %s" % [id, who])
			var text := str(line[1])
			ok(text.length() <= 120 and text.length() > 0, "%s: line length %d" % [id, text.length()])
			ok(not text.contains("—") and not text.contains("–"), id + ": no dashes")
			for w: String in canon:
				var r := RegEx.create_from_string("\\b" + w.replace(".", "\\.") + "\\b")
				ok(r.search(text) == null, "%s: no canon word %s in: %s" % [id, w, text])
	# every Rift mission has a briefing; every arc opens and closes; chapter openings for the main sagas; the ending
	for m: String in missions: ok(table.has("rift_start:" + m), m + " briefing")
	for a: String in arcs: ok(table.has("rift_arc_start:" + a) and (table.has("rift_arc_end:" + a) or a == str(arcs.size())), "arc " + a)   # the last arc closes with rift_ending
	for id: String in ["rift_intro", "rift_ending", "start:m01_arrival", "start:m08_namek", "start:m14_future_boy", "start:m21_tournament",
			"done:m34_super_hero", "start:xmas_1_deliveries", "done:xmas_5_frost_king"]:
		ok(table.has(id), id)
	var fk: Dictionary = RuleTables.table("cutscenes").get("frost_king", {})
	ok(not (fk.get("before", []) as Array).is_empty() and not (fk.get("after", []) as Array).is_empty(), "Rime King scenes")

func test_story_chain_fires_once_and_is_saved() -> void:
	var g := fresh()
	var d := Scenes.new(g.slot)
	var chain := d.story_chain(["start:m01_arrival", "nope", "done:m34_super_hero"])
	eq(chain.size(), 2, "existing scenes only")
	eq(chain[0].id, "start:m01_arrival")
	eq(chain[0].enemy, "goku_plains", "camera partner: the first speaker")
	eq(chain[0].lines[0].name, "", "narrator line")
	eq(d.story_chain(["start:m01_arrival"]).size(), 0, "once")
	eq(Scenes.new(g.slot).story_chain(["done:m34_super_hero"]).size(), 0, "seen flags live in the save")
	var boss := d.story_chain(["rift_boss:rp05_vael"], "rift:rp05_vael:1:0", "Vael the Unwound")
	eq(boss[0].lines[0].speaker, "rift:rp05_vael:1:0", "boss alias")
	eq(boss[0].lines[0].name, "Vael the Unwound")
	eq(boss[0].stage, "fight")

func test_rift_chain_order() -> void:
	eq(Scenes.rift_start_ids("rp01_dark_crystal"), ["rift_intro", "rift_arc_start:1", "rift_start:rp01_dark_crystal"])
	eq(Scenes.rift_start_ids("rp02_shattered_landing"), ["rift_start:rp02_shattered_landing"])
	eq(Scenes.rift_start_ids("rp06_echo_breakout"), ["rift_arc_start:2", "rift_start:rp06_echo_breakout"])
	eq(Scenes.rift_end_ids("rp05_vael"), ["rift_end:rp05_vael", "rift_arc_end:1"])
	eq(Scenes.rift_end_ids("rp15_zero_origin"), ["rift_end:rp15_zero_origin", "rift_arc_end:4", "rift_ending"])
	eq(Scenes.rift_end_ids("unknown"), [])

func test_staging_templates() -> void:
	var lines := [{"speaker": "you", "name": "You", "text": "Hi."}, {"speaker": "b", "name": "B", "text": "Hm.", "face": "fierce"}]
	var fight := Scenes.steps_for({"stage": "fight", "enemy": "b", "lines": lines})
	var ops := fight.map(func(s: Dictionary) -> String: return str(s.op))
	for s: Dictionary in fight: ok(str(s.op) in OPS, "known op " + str(s.op))
	for need: String in ["shot", "move", "aura", "dash", "clash", "beam", "fight"]: ok(need in ops, "fight has " + need)
	eq(ops[-1], "fight", "ends by handing over the fight")
	eq(ops.count("line"), 2)
	var plain := Scenes.steps_for({"lines": lines})
	eq(plain.size(), 2, "plain: just the lines")
	eq(plain[1].face, "fierce", "line staging carried")
	var own := [{"op": "wait", "secs": 1.0}]
	eq(Scenes.steps_for({"steps": own, "lines": lines}), own, "a scene's own steps win")
	ok(Scenes.steps_for({"stage": "talk", "enemy": "b", "lines": lines})[0].kind == "wide", "talk opens wide")
