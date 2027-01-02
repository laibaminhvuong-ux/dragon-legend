extends TestCase
# J10: one key (H) shows or hides the aura of the current form. Looks only, remembered, sent to co-op partners.

var _old_save := ""
var _old_settings := ""

func _use_temp() -> void:
	_old_save = SaveStore.path
	_old_settings = Settings.path
	SaveStore.path = "user://test_aura_profile.json"
	Settings.path = "user://test_aura_settings.json"
	DirAccess.remove_absolute(Settings.path)
	Settings.load_file()
	Controls.register()
	SaveStore.delete_slot(0)

func _restore() -> void:
	SaveStore.delete_slot(0)
	DirAccess.remove_absolute(Settings.path)
	SaveStore.path = _old_save
	Settings.path = _old_settings
	Settings.load_file()
	Controls.register()

func _session() -> PlaySession:
	SaveStore.create_slot(0, RuleSchema.new().default_look("Saiyan"))
	var gi := GameInput.new()
	var p := PlaySession.new()
	p.add_child(gi)
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	ok(p.start(0, gi, "low"), "session")
	return p

func _done(p: PlaySession) -> void:
	p.shutdown()
	p.get_parent().remove_child(p)
	p.free()

func _press(gi: GameInput, key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key; e.keycode = key; e.pressed = true
	gi._input(e)

func test_key_rebinding_and_old_saved_bindings() -> void:
	_use_temp()
	eq(UiKit.key_name("aura"), "H", "default")
	for a: String in Controls.KEYS:
		ok(a == "aura" or KEY_H not in Controls.KEYS[a], "H is free (%s)" % a)
	ok(PauseMenu.ACTIONS.any(func(r: Array) -> bool: return r[0] == "aura"), "listed in Controls")
	Controls.apply_overrides({"aura": ["key:%d" % KEY_X]})
	eq(UiKit.key_name("aura"), "X", "rebound")
	Controls.register()
	Controls.apply_overrides({"charge": ["key:%d" % KEY_H]})   # an older settings file that uses H for something else
	eq(UiKit.key_name("charge"), "H", "the old binding still works")
	eq(UiKit.key_name("aura"), "J", "the new action moves out of its way")
	Controls.register()
	Controls.apply_overrides({"jump": ["key:%d" % KEY_X]})
	eq(UiKit.key_name("aura"), "H", "unrelated old bindings leave H")
	_restore()

func test_key_toggles_is_remembered_and_follows_the_form() -> void:
	_use_temp()
	var f := FileAccess.open(Settings.path, FileAccess.WRITE)
	f.store_string('{"quality":"low"}')   # a settings file from before the key existed
	f.close()
	Settings.load_file()
	eq(Settings.get_value("auraShown"), true, "old settings file: shown")
	var p := _session()
	p.game.player.form = "SSJ"
	p.render(0.016, 1.0)
	ok(p.player.form_aura != null and p.player.form_aura.visible, "aura shown")
	var before := [p.game.player.ki, p.game.hud().powerLevel, p.game.player.form]
	_press(p.input, KEY_H)
	p.intents()
	p.input.end_tick()
	p.render(0.016, 1.0)
	eq(Settings.get_value("auraShown"), false, "hidden")
	ok(not p.player.form_aura.visible, "form aura hidden")
	eq([p.game.player.ki, p.game.hud().powerLevel, p.game.player.form], before, "rules unchanged")
	p.game.player.form = "SSJ2"
	p.render(0.016, 1.0)
	ok(p.player.form_aura != null and not p.player.form_aura.visible, "still hidden after a form change")
	p.player.update(0.016, {"charging": true, "onGround": true})
	ok(p.player.charge_aura.visible, "charging still shows its aura")
	p.player.update(0.016, {"kaioken": true, "onGround": true})
	ok(not p.player.kaioken_aura.visible, "Kaiyoken's aura hidden too")
	p._build_player()   # respawn / look change
	p.render(0.016, 1.0)
	ok(not p.player.form_aura.visible, "still hidden on a rebuilt fighter")
	_done(p)
	Settings.load_file()   # next start of the game
	eq(Settings.get_value("auraShown"), false, "remembered")
	var q := _session()
	q.game.player.form = "SSJ"
	q.render(0.016, 1.0)
	ok(not q.player.form_aura.visible, "applied after loading")
	_press(q.input, KEY_H)
	q.intents()
	q.render(0.016, 1.0)
	ok(q.player.form_aura.visible, "shown again")
	_done(q)
	_restore()

func test_coop_partner_sees_the_choice_and_bad_values_are_ignored() -> void:
	_use_temp()
	var service := CoopService.new()
	var code := service.create_room()
	var slot := RuleSchema.new().new_slot(RuleSchema.new().default_look("Saiyan"), 1000)
	for id: String in ["one", "two"]:
		service.authenticate(id, id, {"type": "join", "version": CoopCodec.VERSION, "token": CoopCodec.secret(), "code": code, "slot_index": 0, "slot": slot, "name": id}, 0)
		service.receive(id, {"type": "command", "name": "enter", "args": []}, 0)
	var seen := func() -> Variant: return service.snapshot("one").friends[0].aura
	eq(seen.call(), true, "default")
	var sequence := 0
	for row: Array in [[false, false], ["no", true], [false, false], [0, true], [false, false], [{"a": 1}, true], [false, false], [null, true]]:
		sequence += 1
		service.receive("two", {"type": "input", "sequence": sequence, "intents": {}, "aura": row[0]}, 0)
		eq(seen.call(), row[1], "sent %s" % [row[0]])
	service.receive("two", {"type": "input", "sequence": sequence + 1, "intents": {}}, 0)
	eq(seen.call(), true, "a message without it")
	var mirror := CoopPlaySession.new()
	var friend: Dictionary = service.snapshot("one").friends[0]
	for row: Array in [[false, false], ["false", true], [true, true]]:
		friend.aura = row[0]
		mirror._update_friends([friend])
		eq(mirror.friends[friend.id].aura, row[1], "received %s" % [row[0]])
	mirror._update_friends([])
	mirror.free()
	service.shutdown()
	_restore()
