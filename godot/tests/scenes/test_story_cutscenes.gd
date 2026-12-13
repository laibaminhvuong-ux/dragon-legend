extends TestCase
# Task C: the cutscene queue (chains, Skip / Skip all, the "Play story cutscenes" setting) and the staged fight
# (SceneStage): it poses the real fighters, hands over locked on, and a skip puts everything back.

const DT := 1.0 / 60.0
var _old := ""

func _setup() -> PlayUi:
	_old = SaveStore.path
	SaveStore.path = "user://test_story_cutscenes_profile.json"
	SaveStore.delete_slot(0)
	SaveStore.create_slot(0, RuleSchema.new().default_look("Saiyan"))
	var gi := GameInput.new()
	var p := PlaySession.new()
	p.add_child(gi)
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	ok(p.start(0, gi, "low"), "session")
	var u := PlayUi.new(p, gi)
	p.add_child(u)
	u.play.render(DT, 1.0)
	return u

func _done(u: PlayUi) -> void:
	Settings.set_value("storyScenes", true)
	var p := u.play
	p.shutdown()
	p.get_parent().remove_child(p)
	p.free()
	SaveStore.delete_slot(0)
	SaveStore.path = _old

func _line(t: String) -> Dictionary:
	return {"speaker": "you", "name": "You", "text": t}

func test_chain_skip_and_skip_all() -> void:
	var u := _setup()
	for t: String in ["one", "two", "three"]:
		u.play_scene({"kind": "story", "lines": [_line(t)]})
	ok(u.cutscene.active and u.scene_queue.size() == 2, "first plays, two queued")
	ok(u.cutscene._hint.text.contains("skip all"), "hint offers skip all: " + u.cutscene._hint.text)
	u.input.press("pause"); u.handle_input(); u.input.end_tick()
	ok(u.cutscene.active and u.scene_queue.size() == 1, "pause skips one scene; the next starts")
	eq(u.cutscene.stage.line.text, "two")
	u.input.press("menu"); u.handle_input(); u.input.end_tick()
	ok(not u.cutscene.active and u.scene_queue.is_empty() and not u.play.is_frozen(), "menu skips the whole chain")
	Settings.set_value("storyScenes", false)
	u.play_scene({"kind": "story", "lines": [_line("x")]})
	ok(not u.cutscene.active and u.scene_queue.is_empty(), "setting off: nothing plays")
	Settings.set_value("storyScenes", true)
	u.rpg.open_tab("Stats")
	u.play_scene({"kind": "story", "lines": [_line("y")]})
	ok(not u.cutscene.active, "waits while a dialogue/menu is open")
	u.rpg.close()
	u.refresh(DT)
	ok(u.cutscene.active, "then plays")
	u.cutscene.end()
	_done(u)

func test_quest_accept_queues_the_chapter_opening_once() -> void:
	var u := _setup()
	Events.emit_named("questAccepted", {"id": "m01_arrival", "title": "x"})
	ok(u.cutscene.active, "chapter opening plays")
	u.cutscene.end()
	Events.emit_named("questAccepted", {"id": "m01_arrival", "title": "x"})
	ok(not u.cutscene.active, "only once")
	_done(u)

func _boss(u: PlayUi) -> Dictionary:
	var g := u.play.game
	var e: Dictionary = g.combat.enemies[0]
	e.key = "stage_test_boss"
	var p: Vector3 = g.player.pos
	e.pos = Vector3(p.x + 16.0, g.zone.height_at(p.x + 16.0, p.z), p.z)
	u.play.render(DT, 1.0)
	return e

func test_staged_fight_hands_over_or_restores() -> void:
	var u := _setup()
	var e := _boss(u)
	var start: Vector3 = u.play.game.player.pos
	var boss_start: Vector3 = e.pos
	var sc := {"kind": "before", "stage": "fight", "enemy": "stage_test_boss", "lines": [_line("Ready."), {"speaker": "stage_test_boss", "name": "Rival", "text": "Come on."}]}
	# skipped mid-scene: every model goes back, nothing in the game moved
	u.play_scene(sc)
	for i in 120: u.refresh(DT)
	ok(u.cutscene.active, "still staging")
	ok(not u.play.player.scene_pose.is_empty(), "the player's model is posed by the stage")
	u.input.press("pause"); u.handle_input(); u.input.end_tick()
	ok(u.play.game.player.pos.is_equal_approx(start) and (e.pos as Vector3).is_equal_approx(boss_start), "skip: game state untouched")
	ok(u.play.player.scene_pose.is_empty(), "skip: poses cleared")
	# played out: walk-up, lines, power-up, clash, beams, then the fight starts locked on
	var clashed := false
	u.play_scene(sc)
	for i in 1500:
		if not u.cutscene.active: break
		if u.cutscene.stage != null and not u.cutscene.stage.line.is_empty(): u.cutscene.next(); u.cutscene.next()
		u.refresh(DT)
		if u.cutscene.active and u.cutscene.stage.flash > 0.4: clashed = true
	ok(not u.cutscene.active and not u.play.is_frozen(), "scene ends, game resumes")
	ok(clashed, "the clash flashed")
	ok(u.play.game.player.pos.distance_to(start) > 1.0, "hand-off: the player stays where the scene left them")
	eq(u.play.game.player.lockTarget, e.id, "hand-off: locked on to the boss")
	ok(u.play.player.scene_pose.is_empty(), "poses cleared")
	_done(u)
