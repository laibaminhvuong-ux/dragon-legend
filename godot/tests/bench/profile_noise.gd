extends SceneTree
## Diagnostic only: instrument immutable generators without editing runtime rules.
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
class TimedNoise extends RuleNoise:
	var micros := 0
	var calls := 0
	func fbm(x: float, y: float, octaves := 5, lacunarity := 2.0, gain := 0.5) -> float:
		var start := Time.get_ticks_usec()
		var value := super.fbm(x, y, octaves, lacunarity, gain)
		micros += Time.get_ticks_usec() - start; calls += 1
		return value
	func ridged(x: float, y: float, octaves := 5) -> float:
		var start := Time.get_ticks_usec()
		var value := super.ridged(x, y, octaves)
		micros += Time.get_ticks_usec() - start; calls += 1
		return value
class TimedPlanet extends RulePlanet:
	var height_us := 0
	var height_calls := 0
	var ground_us := 0
	var ground_calls := 0
	func height_at(x: float, z: float) -> float:
		var start := Time.get_ticks_usec()
		var value := super.height_at(x, z)
		height_us += Time.get_ticks_usec() - start; height_calls += 1
		return value
	func ground_at(x: float, z: float, reach_y := INF) -> float:
		var start := Time.get_ticks_usec()
		var value := super.ground_at(x, z, reach_y)
		ground_us += Time.get_ticks_usec() - start; ground_calls += 1
		return value
class TimedMovement extends RuleMovement:
	var micros := 0
	func step(entity: Dictionary, it: Dictionary, dt: float, zone: RefCounted) -> void:
		var start := Time.get_ticks_usec()
		super.step(entity, it, dt, zone)
		micros += Time.get_ticks_usec() - start
var generators: Array[TimedNoise] = []

func _initialize() -> void:
	_run.call_deferred()

func instrument(zone: RuleZone) -> void:
	for i in zone._noise.size():
		var old: RuleNoise = zone._noise[i]
		var n := TimedNoise.new()
		n._perm = old._perm; n._gx = old._gx; n._gy = old._gy; n._period = old._period
		zone._noise[i] = n; generators.append(n)

func _run() -> void:
	RuleSeason.force = false
	var world := TimedPlanet.new("earth")
	Fixture.worlds["planet:earth"] = world
	var g: RuleGame = Fixture.make_game()
	var player_movement := TimedMovement.new()
	var enemy_movement := TimedMovement.new()
	g.movement = player_movement; g.combat.movement = enemy_movement
	world.height_us = 0; world.height_calls = 0; world.ground_us = 0; world.ground_calls = 0
	instrument(g.zone)
	for r: Dictionary in g.zone.regions.values(): instrument(r.zone)
	var total := 0
	for frame in 360:
		Fixture.sustain(g); g.events.log.clear()
		var start := Time.get_ticks_usec()
		g.update(Fixture.DT, Fixture.intents(frame))
		total += Time.get_ticks_usec() - start
	var micros := 0
	var calls := 0
	for n in generators:
		micros += n.micros; calls += n.calls
	print("NOISE_PROFILE frames=360 rules_ms=%.3f noise_ms=%.3f noise_share=%.1f%% calls_per_frame=%.1f (instrumented CPU, includes timer overhead)" % [total / 360000.0, micros / 360000.0, micros * 100.0 / total, calls / 360.0])
	print("GROUND_PROFILE height_ms=%.3f height_calls=%.1f ground_ms=%.3f ground_calls=%.1f movement_ms=%.3f (inclusive overlapping timers)" % [world.height_us / 360000.0, world.height_calls / 360.0, world.ground_us / 360000.0, world.ground_calls / 360.0, (player_movement.micros + enemy_movement.micros) / 360000.0])
	quit(0)
