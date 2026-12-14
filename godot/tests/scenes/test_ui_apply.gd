extends TestCase
# TASK U2: the UI style setting persists and restyles open UI, every style loads with its own sound set, the bar's
# damage trail holds then runs down, and a boss phase event breaks the boss bar once.

func _with_temp_settings(body: Callable) -> void:
	var old: String = Settings.path
	var before := int(Settings.get_value("uiStyle"))
	Settings.path = "user://test_ui_apply_settings.json"
	body.call()
	Settings.set_value("uiStyle", before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.path = old
	Settings.load_file()

func test_style_setting_persists_sanitizes_and_restyles_open_ui() -> void:
	_with_temp_settings(func() -> void:
		eq(Settings.sanitize("uiStyle", 2.0), 2, "JSON float loads as the style number")
		eq(Settings.sanitize("uiStyle", 7), 1, "unknown style falls back to Arena Edge")
		eq(Settings.sanitize("uiStyle", "x"), 1, "junk falls back to Arena Edge")
		Settings.set_value("uiStyle", 1)
		var root := (Engine.get_main_loop() as SceneTree).root
		var host := Control.new()
		host.theme = UiKit.theme()
		var p := PanelContainer.new()
		UiKit.style_panel(p, "card")
		var l := UiKit.tint(Label.new(), "font_color", "accent")
		host.add_child(p); host.add_child(l)
		root.add_child(host)
		Settings.set_value("uiStyle", 3)
		eq(UiKit.style.id, "neon_ki", "switched")
		var neon := UiStyle.make(2)
		eq((p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, (neon.panel("card") as StyleBoxFlat).bg_color, "open panel restyled")
		eq(l.get_theme_color("font_color"), neon.c.accent, "tinted label restyled")
		eq(host.theme, UiKit.theme(), "screens keep the one shared theme")
		eq(UiKit.theme().default_font, neon.font_body, "shared theme now uses the new font")
		Settings.set_value("uiStyle", 2)
		ok(p.material != null, "Sky Scroll paper shader on the panel")
		Settings.load_file()
		eq(Settings.get_value("uiStyle"), 2, "saved and loaded back")
		root.remove_child(host)
		host.free())

func test_every_style_loads_with_its_sound_set() -> void:
	for i in range(1, UiStyle.count() + 1):
		UiKit.apply_style(i)
		var s := UiKit.style
		eq(s.id, UiStyle.make(i - 1).id, "style %d active" % i)
		ok(UiKit.theme().has_stylebox("normal", "PrimaryButton"), "%s theme" % s.id)
		var seen := {}
		for ev: String in ["hover", "click", "confirm", "back", "open", "toast", "error", "crack"]:
			var clip := GameSfx.clip("ui/%s/%s" % [s.id, ev])
			ok(clip is AudioStream, "%s %s sound" % [s.id, ev])
			if clip != null:
				ok(not seen.has(clip.resource_path), "%s %s is its own file" % [s.id, ev])
				seen[clip.resource_path] = true
	UiKit.apply_style(int(Settings.get_value("uiStyle")))

func test_bar_trail_holds_then_runs_down() -> void:
	var b := StyleBar.new()
	b.snap(1.0)
	b.value = 0.6
	near(b.ghost, 1.0, 1e-6, "trail starts at the old value")
	b.step(StyleBar.TRAIL_HOLD - 0.05)
	near(b.ghost, 1.0, 1e-6, "trail holds")
	b.step(0.1)
	ok(b.ghost < 1.0 and b.ghost > 0.6, "then runs down: %f" % b.ghost)
	for i in 60: b.step(0.05)
	near(b.ghost, 0.6, 1e-6, "trail reaches the value")
	b.value = 0.9
	near(b.ghost, 0.9, 1e-6, "healing has no trail")
	b.value = 0.2
	ok(b.is_low(), "low HP")
	b.kind = "boss"
	ok(not b.is_low(), "only the player's HP bar pulses")
	b.free()

func test_boss_phase_event_breaks_the_bar_once() -> void:
	if Data.races.is_empty(): Data.load_dir("res://data")
	var g := RuleGame.new(0, RuleSchema.new().new_slot(RuleSchema.new().default_look("Saiyan")), Events)
	var p := PlaySession.new()
	p.game = g
	p.story = RuleStory.new(g, Events)
	var hud := Hud.new(p)
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	# rules: a phase step emits one event, a second check at the same health none
	var e := {"id": "b1", "key": "boss_x", "name": "Boss X", "health": 60.0, "maxHealth": 100.0, "pos": Vector3.ZERO, "phases": [{"at": 1, "name": "Breach"}, {"at": 0.66, "name": "Fracture"}, {"at": 0.33, "name": "Collapse"}]}
	eq(g.combat.phase_marks(e), [0.66, 0.33], "phase marks for the bar ticks")
	var fired := []
	var count := func(d: Dictionary) -> void: fired.append(d)
	Events.rift_boss_phase.connect(count)
	hud.boss_bar.ticks = g.combat.phase_marks(e)
	g.combat.boss_phase(e)
	g.combat.boss_phase(e)
	Events.rift_boss_phase.disconnect(count)
	eq(fired.size(), 1, "phase event fires once")
	eq(hud.boss_bar.breaks, 1, "the bar broke once")
	eq(hud._phase_pop.text, "Fracture", "phase name pops")
	ok(hud.boss_bar.animating(), "shards and shake running")
	for i in 40: hud.boss_bar.step(0.05)
	ok(not hud.boss_bar.animating(), "the effect ends")
	hud.get_parent().remove_child(hud)
	hud.free()
	p.free()
