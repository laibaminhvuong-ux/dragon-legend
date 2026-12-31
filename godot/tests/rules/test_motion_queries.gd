extends TestCase

class CountingZone extends RuleZone:
	var samples := 0
	var offset := 0.0
	func _init() -> void:
		super("earth_plains")
		samples = 0
	func _height_uncached(x: float, z: float) -> float:
		samples += 1
		return x + z + offset

func test_queries_are_fresh_outside_motion_and_after_each_actor() -> void:
	var z := CountingZone.new()
	eq(z.height_at(1, 2), 3.0)
	z.offset = 4
	eq(z.height_at(1, 2), 7.0)
	eq(z.samples, 2)
	z.begin_motion_queries()
	eq(z.height_at(1, 2), 7.0)
	eq(z.height_at(1, 2), 7.0)
	eq(z.samples, 3, "same exact coordinate evaluated once per block")
	z.end_motion_queries()
	z.offset = 8
	z.begin_motion_queries()
	eq(z.height_at(1, 2), 11.0, "next actor sees fresh terrain")
	z.end_motion_queries()
	eq(z._motion_query_depth, 0)
	ok(z._motion_heights.is_empty(), "no retained world data after the actor")

func test_double_coordinates_and_normals_are_never_quantized() -> void:
	var z := CountingZone.new()
	var x := 0.1234567890123
	z.begin_motion_queries()
	eq(z.height_at(x, 0), x)
	eq(z.height_at(x + 1e-10, 0), x + 1e-10)
	eq(z.samples, 2, "sub-Float32 coordinates are distinct keys")
	var expected := z.normal_data(2, 3)
	var calls := z.samples
	eq(z.normal_data(2, 3), expected)
	eq(z.samples, calls, "normal reuses only its four exact sample coordinates")
	z.end_motion_queries()
	eq(z.normal_data(2, 3), expected)

func test_nested_blocks_and_capacity_keep_exact_results() -> void:
	var z := CountingZone.new()
	z.begin_motion_queries()
	eq(z.height_at(1, 2), 3.0)
	z.begin_motion_queries()
	eq(z.height_at(1, 2), 3.0)
	z.end_motion_queries()
	eq(z.height_at(1, 2), 3.0)
	eq(z.samples, 1, "nested reader does not invalidate outer reader")
	for i in 200:
		var x := i * 0.123456789
		eq(z.height_at(x, -2), x - 2)
		ok(z._motion_heights.size() <= RuleZone.MOTION_HEIGHT_LIMIT)
	eq(z.height_at(1, 2), 3.0, "evicted coordinate recalculates exactly")
	z.end_motion_queries()
	ok(z._motion_heights.is_empty())

func test_planet_and_local_heights_match_uncached_with_mutable_geometry() -> void:
	var original_season: Variant = RuleSeason.force
	RuleSeason.force = false
	var world := RulePlanet.new("earth")
	for z: RuleZone in [world, RuleZone.new("earth_plains")]:
		z.begin_motion_queries()
		for i in 80:
			var x := (i - 40) * 11.123456789
			var y := sin(i * 0.17) * 250
			var expected := z._height_uncached(x, y)
			eq(z.height_at(x, y), expected)
			eq(z.height_at(x, y), expected)
		z.end_motion_queries()
	var local := RuleZone.new("earth_plains")
	local.begin_motion_queries()
	var before := local.height_at(40, 40)
	local.end_motion_queries()
	local.landmarks.append({"x": 40.0, "z": 40.0, "flatten": 10.0, "base": before + 3.0})
	local.begin_motion_queries()
	eq(local.height_at(40, 40), before + 3.0, "edited landmark is observed by next block")
	local.end_motion_queries()
	RuleSeason.force = original_season

func test_game_update_closes_all_scopes_including_defeated_player() -> void:
	var original_season: Variant = RuleSeason.force
	var fixture: GDScript = load("res://tests/bench/heavy_fight_fixture.gd")
	var g: RuleGame = fixture.make_game()
	for health: float in [g.player.maxHealth, 0.0]:
		g.player.health = health
		g.update(1.0 / 60.0, {})
		eq(g.zone._motion_query_depth, 0)
		ok(g.zone._motion_heights.is_empty())
	RuleSeason.force = original_season

func test_worker_queries_bypass_main_thread_cache_and_cannot_close_its_scope() -> void:
	var z := CountingZone.new()
	z.begin_motion_queries()
	eq(z.height_at(1, 2), 3.0)
	var worker := Thread.new()
	var error := worker.start(func() -> Array:
		z.begin_motion_queries()
		var results := [z.height_at(1, 2), z.height_at(1, 2)]
		z.end_motion_queries()
		return results)
	eq(error, OK)
	if error != OK:
		z.end_motion_queries()
		return
	eq(worker.wait_to_finish(), [3.0, 3.0])
	eq(z.samples, 3, "both worker queries evaluate terrain without accessing main cache")
	eq(z._motion_query_depth, 1, "worker scope calls cannot alter main scope")
	eq(z.height_at(1, 2), 3.0)
	eq(z.samples, 3, "main cached result remains available")
	z.end_motion_queries()
	ok(z._motion_heights.is_empty())
