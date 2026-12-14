extends TestCase
# TASK L: Tab always lets go of a lock, even while a card or panel eats the other keys; a dialogue, a cutscene or an
# Instant Transfer lets go too; while locked the key strip says "Release" and the reticle names the target.

var _old := ""

func _setup() -> PlayUi:
	_old = SaveStore.path
	SaveStore.path = "user://test_lock_on_profile.json"
	SaveStore.delete_slot(0)
	SaveStore.create_slot(0, RuleSchema.new().default_look("Human"))
	var gi := GameInput.new()
	var p := PlaySession.new()
	p.add_child(gi)
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	ok(p.start(0, gi, "low"), "session")
	var u := PlayUi.new(p, gi)
	p.add_child(u)
	return u

func _done(u: PlayUi) -> void:
	var p := u.play
	p.shutdown()
	p.get_parent().remove_child(p)
	p.free()
	SaveStore.delete_slot(0)
	SaveStore.path = _old

func _lock(u: PlayUi) -> Dictionary:
	var e: Dictionary = u.play.game.combat.enemies[0]
	u.play.game.player.lockTarget = e.id
	return e

func test_tab_releases_even_when_a_card_has_the_keys() -> void:
	var u := _setup()
	_lock(u)
	u.notice.show_notice({"id": "x", "name": "Test", "start": "A test card."})
	u.input.press("lock_on")
	u.handle_input()
	eq(u.play.game.player.lockTarget, null, "released under the card")
	ok(not u.input.pressed("lock_on"), "the press is used up (no re-lock this step)")
	_done(u)

func test_dialogue_cutscene_and_transfer_let_go() -> void:
	var u := _setup()
	_lock(u)
	u.play.story.say("Someone", "Hello.", "ambient")
	eq(u.play.game.player.lockTarget, null, "dialogue")
	_lock(u)
	u.play.face_for_scene({})
	eq(u.play.game.player.lockTarget, null, "cutscene")
	_lock(u)
	var at: Vector3 = u.play.game.player.pos
	u.play.story._transfer_place({"x": at.x + 3.0, "z": at.z, "name": "Here"})
	eq(u.play.game.player.lockTarget, null, "instant transfer")
	_done(u)

func test_hud_shows_release_and_the_target_name_while_locked() -> void:
	var u := _setup()
	var e := _lock(u)
	u.play.game.player.pos = (e.pos as Vector3) + Vector3(0, 0, -6)
	u.hud._slow_update()
	var texts: Array = u.hud._keys_row.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	ok(texts.has("Release") and not texts.has("Lock on"), "key strip: Tab Release")
	eq(Hud.lock_hint(str(e.name), "Tab"), "%s\nTab · release" % e.name, "reticle hint text")
	_done(u)
