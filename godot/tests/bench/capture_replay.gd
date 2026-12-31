extends SceneTree
## Captures per-frame exact state/event digests. Re-record only against the unoptimized reference rules.
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
const CASES := [
	{"name": "crowd", "area": "earth_plains", "active": 10, "sustain": true, "frames": 480},
	{"name": "all_active", "area": "earth_plains", "active": 66, "sustain": true, "frames": 240},
	{"name": "town", "area": "amber_city", "active": 10, "sustain": true, "frames": 360},
	{"name": "natural", "area": "earth_plains", "active": 10, "sustain": false, "level": 1, "frames": 720}]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--write="): out = arg.substr(8)
	if out == "":
		push_error("Explicit --write=<path> required; this replaces the reference oracle")
		quit(2); return
	var cases: Array = []
	for definition: Dictionary in CASES:
		var g: RuleGame = Fixture.make_game(definition.active, definition.area, int(definition.get("level", 80)))
		var digests: Array[String] = []
		for frame in int(definition.frames):
			g.events.log.clear()
			if definition.sustain: Fixture.sustain(g, definition.active)
			g.update(Fixture.DT, Fixture.intents(frame))
			digests.append(Fixture.digest(g))
		cases.append({"definition": definition, "digests": digests})
		print("CAPTURED %s frames=%d final=%s" % [definition.name, definition.frames, digests.back()])
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write reference oracle: " + out); quit(2); return
	f.store_string(JSON.stringify({"version": 1, "seed": Fixture.SEED, "cases": cases}, "\t") + "\n")
	f.close()
	quit(0)
