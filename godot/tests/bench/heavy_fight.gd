extends SceneTree
## CPU benchmark; runs independently of the test runner. See README.md for scope and commands.
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
var options := {"frames": 360, "warmup": 120, "trials": 3, "active": 10, "quality": "medium", "area": "earth_plains"}
var rules_only := false
var presentation: Node3D

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--rules-only": rules_only = true
		elif arg.begins_with("--") and arg.contains("="):
			var pair := arg.substr(2).split("=", true, 1)
			if options.has(pair[0]): options[pair[0]] = int(pair[1]) if options[pair[0]] is int else pair[1]
	_run.call_deferred()

func _run() -> void:
	if int(options.frames) <= 0 or int(options.warmup) < 0 or int(options.trials) <= 0 or int(options.active) <= 0:
		push_error("frames/trials/active must be positive; warmup must be nonnegative")
		quit(2); return
	print("HEAVY_FIGHT v1 engine=%s os=%s cpu=%s renderer=%s options=%s rules_only=%s" % [Engine.get_version_info().string, OS.get_name(), OS.get_processor_name(), RenderingServer.get_current_rendering_method(), options, rules_only])
	for trial in int(options.trials):
		var g: RuleGame = Fixture.make_game(int(options.active), str(options.area))
		if not rules_only:
			presentation = load("res://tests/bench/heavy_fight_presentation.gd").new()
			root.add_child(presentation)
			presentation.setup(g, options)
		var samples := {"rules": [], "fighters": [], "effects": []}
		for frame in int(options.warmup) + int(options.frames):
			Fixture.sustain(g, int(options.active))
			g.events.log.clear()
			var it: Dictionary = Fixture.intents(frame)
			var t := Time.get_ticks_usec()
			g.update(Fixture.DT, it)
			var rules_us := Time.get_ticks_usec() - t
			t = Time.get_ticks_usec()
			if not rules_only: presentation.update_fighters(g)
			var fighters_us := Time.get_ticks_usec() - t
			t = Time.get_ticks_usec()
			if not rules_only: presentation.update_effects(g, frame)
			var effects_us := Time.get_ticks_usec() - t
			if frame >= int(options.warmup):
				samples.rules.append(rules_us)
				samples.fighters.append(fighters_us)
				samples.effects.append(effects_us)
			# Service deferred frees; all measured calls use fixed DT and run once per frame.
			if not rules_only: await process_frame
		for section: String in samples:
			if rules_only and section != "rules": continue
			var values: Array = samples[section]
			var total := 0.0
			for value: int in values: total += value
			values.sort()
			print("TIMING trial=%d section=%s mean_ms=%.3f p50_ms=%.3f p95_ms=%.3f frames=%d enemies=%d" % [trial + 1, section, total / values.size() / 1000.0, values[values.size() / 2] / 1000.0, values[mini(values.size() - 1, int(values.size() * 0.95))] / 1000.0, values.size(), g.combat.enemies.size()])
		print("STATE trial=%d digest=%s" % [trial + 1, Fixture.digest(g)])
		if not rules_only:
			presentation.dispose(); presentation.free()
			await process_frame
	quit(0)

