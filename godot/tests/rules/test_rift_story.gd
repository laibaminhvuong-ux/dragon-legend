extends "res://tests/rules/game_case.gd"
# TASK R: Rift Patrol as one story chain (chapter order, Continue story from anywhere, hooks, old saves).
func postgame(zone_id: String) -> RuleGame:
	var schema:=RuleSchema.new()
	var slot:=schema.new_slot(schema.default_look("Saiyan"),1000)
	slot.zone=zone_id;slot.level=2000;slot.story.flags.originsRequired=false
	for q: Dictionary in RuleTables.table("quests"):
		if q.get("main",false):slot.quests[q.id]={"status":"done","completions":1}
	return RuleGame.new(0,slot,Recorder.new())
func clear(g: RuleGame) -> void:
	for guard: int in 8:
		if not g.rift.active():return
		g.combat.sync()
		for e: Dictionary in g.combat.enemies.duplicate():
			if e.health>0:g.combat.hit(e,e.maxHealth+100,g.player,true)
## Continue story; when the chapter is on another map, rebuild the game there (what PlayScene does on travel).
func go_on(g: RuleGame) -> RuleGame:
	eq(g.continue_rift_story(),null,"continue story")
	if not g.rift.active():
		eq(g.leaving_to,g.rift.find(g.rift.story_next()).zone,"travels straight to the chapter's map")
		g=RuleGame.new(0,g.to_save(),g.events)
	ok(g.rift.active(),"chapter running")
	return g
func hooks(g: RuleGame) -> Array:
	return g.events.log.filter(func(e: Dictionary)->bool:return e.event=="riftStory").map(func(e: Dictionary)->String:return str(e.value.hook))

func test_chain_order_arcs_and_original_text() -> void:
	var t: Dictionary=RuleTables.table("rift_missions")
	var names: Dictionary=RuleTables.table("names")
	var canon: Array=["Saiyan","Majin"]
	for pair: Array in names.NAMES+names.TERMS:canon.append(str(pair[0]))
	var texts: Array=[t.story.title]+t.story.intro+t.story.ending
	for i: int in t.missions.size():
		var m: Dictionary=t.missions[i]
		eq(int(m.chapter),i+1,m.id)
		eq(m.after,[] if i==0 else [t.missions[i-1].id])
		texts.append_array(m.brief+m.outro)
	eq(t.missions[0].id,"rp01_dark_crystal");eq(t.missions[14].id,"rp15_zero_origin")
	eq(t.arcs.map(func(a: Dictionary)->String:return a.last),["rp05_vael","rp09_morrigath","rp13_nyxara","rp15_zero_origin"])
	for text: String in texts:
		for word: String in canon:
			var re:=RegEx.create_from_string("\\b%s\\b" % word)
			ok(re.search(text)==null,"no canon word %s in: %s" % [word,text])

func test_continue_story_runs_the_chain_without_the_nexus() -> void:
	var g:=postgame("earth_plains")
	eq(g.rift_story().chapter,1)
	eq(g.start_rift_mission("rp02_shattered_landing"),"That Rift mission is locked.")
	g=go_on(g)
	eq(g.active_rift_mission().id,"rp01_dark_crystal")
	eq(g.active_rift_mission().chapter,1)
	eq(hooks(g),["rift_story_intro","rift_arc_start:1","rift_mission_start:rp01_dark_crystal"])
	clear(g)
	eq(hooks(g).slice(3),["rift_mission_end:rp01_dark_crystal"])
	var order: Array=g.events.log.map(func(e: Dictionary)->String:return e.event)
	ok(order.rfind("riftStory")<order.find("riftMissionComplete"),"end hooks fire before the completion (cutscene before results)")
	eq(g.rift_story().id,"rp02_shattered_landing")
	ok(g.start_rift_mission("rp01_dark_crystal") is String,"replays still go through the Mission Board")
	g=go_on(g)   # Earth -> Gizzard Wastes, no Nexus
	eq(g.active_rift_mission().id,"rp02_shattered_landing")
	eq(g.current_region(),"gizard_wasteland")
	ok(g.continue_rift_story() is String,"one chapter at a time")
	g.abandon_rift_mission()
	eq(g.rift_story().id,"rp02_shattered_landing","a failed chapter is retried")
	g=go_on(g);clear(g)
	eq(int(g.slot.rift.results.rp02_shattered_landing.stars),3)

func test_story_end_hooks_and_completion() -> void:
	var g:=postgame("time_nexus")
	var t: Dictionary=RuleTables.table("rift_missions")
	for m: Dictionary in t.missions.slice(0,13):g.slot.rift.results[m.id]={"stars":1,"clears":1}
	eq(g.rift_story().arcName,"The End of Time")
	g=go_on(g)
	ok("rift_arc_start:4" in hooks(g))
	clear(g)
	ok("rift_arc_end:4" not in hooks(g))
	g=go_on(g)   # rp15 in the Nexus itself
	clear(g)
	var h:=hooks(g)
	eq(h.slice(h.size()-3),["rift_mission_end:rp15_zero_origin","rift_arc_end:4","rift_story_end"])
	ok(g.rift_story().done)
	ok(g.continue_rift_story() is String,"finished story: replays only")
	eq(g.events.log.filter(func(e: Dictionary)->bool:return e.event=="riftStory" and e.value.hook=="rift_story_end")[0].value.first,true)

func test_old_save_keeps_progress_and_resumes_at_its_chapter() -> void:
	var g:=postgame("west_city" if RuleTables.table("zones").has("west_city") else "earth_plains")
	var old: Dictionary=g.to_save().duplicate(true)
	# a save from before the story chain: results/cards/equipped only
	old.rift={"results":{"rp01_dark_crystal":{"stars":3,"clears":2},"rp02_shattered_landing":{"stars":1,"clears":1},"rp03_nameck_storm":{"stars":2,"clears":1},"rp04_shard_emperor":{"stars":1,"clears":1}},
		"cards":["rp01_dark_crystal_hero","rp01_dark_crystal_prismatic"],"equipped":["rp01_dark_crystal_hero","",""]}
	g=RuleGame.new(0,JSON.parse_string(JSON.stringify(old)),Recorder.new())
	eq(g.rift_story().chapter,5)
	eq(g.rift_story().id,"rp05_vael")
	eq(g.slot.rift.cards.size(),2)
	eq(g.slot.rift.equipped[0],"rp01_dark_crystal_hero")
	eq(int(g.to_save().rift.results.rp01_dark_crystal.stars),3)
	g=go_on(g)
	eq(g.active_rift_mission().id,"rp05_vael")
	ok("rift_arc_start:1" not in hooks(g),"mid-arc chapter: no arc start")
