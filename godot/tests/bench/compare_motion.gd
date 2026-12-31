extends SceneTree
## Alternating same-process control: bypass just the height cache to limit machine-load bias.
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
class ComparisonPlanet extends RulePlanet:
	var bypass := false
	var computed := 0
	var queries := 0
	func height_at(x: float, z: float) -> float:
		queries += 1
		return _height_uncached(x, z) if bypass else super.height_at(x, z)
	func _height_uncached(x: float, z: float) -> float:
		computed += 1
		return super._height_uncached(x, z)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	RuleSeason.force = false
	var world := ComparisonPlanet.new("earth")
	Fixture.worlds["planet:earth"] = world
	for trial in 3:
		var games := [Fixture.make_game(), Fixture.make_game()]
		var micros := [0, 0]
		var computed := [0, 0]
		var queries := [0, 0]
		for frame in 480:
			# Alternate which version goes first; both consume the same seeded randomness.
			for j in 2:
				var mode := (frame + j) % 2
				var g: RuleGame = games[mode]
				Fixture.sustain(g); g.events.log.clear(); seed(Fixture.SEED + frame)
				world.bypass = mode == 0; world.computed = 0; world.queries = 0
				var it: Dictionary = Fixture.intents(frame)
				var start := Time.get_ticks_usec()
				g.update(Fixture.DT, it)
				var elapsed := Time.get_ticks_usec() - start
				if frame >= 120:
					micros[mode] += elapsed; computed[mode] += world.computed; queries[mode] += world.queries
			if frame % 60 == 0 or frame == 479:
				if Fixture.digest(games[0]) != Fixture.digest(games[1]):
					push_error("Paired states diverged at frame %d" % frame); quit(1); return
		var before: float = micros[0] / 360000.0
		var after: float = micros[1] / 360000.0
		print("PAIRED trial=%d uncached_ms=%.3f cached_ms=%.3f reduction=%.1f%% height_queries=%.1f uncached_evaluations=%.1f cached_evaluations=%.1f states=equal" % [trial + 1, before, after, (before - after) * 100.0 / before, queries[1] / 360.0, computed[0] / 360.0, computed[1] / 360.0])
	quit(0)
