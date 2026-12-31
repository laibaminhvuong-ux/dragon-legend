extends TestCase
# FxPool / FxScreen / camera shake: bounded pools, no nodes created per effect, the flash limit and the setting.

func after_all_reset() -> void:
	FxScreen._flashes.clear(); Settings.set_value("reduceFlashes", false)

func pool() -> FxPool:
	var p := FxPool.new(); p.setup("medium")
	Engine.get_main_loop().root.add_child(p)
	return p

func test_sprites_reuse_one_ring_buffer() -> void:
	var p := pool()
	var nodes := p.get_child_count()
	p.ground = func(_x: float, _z: float) -> float: return 0.0
	for i in 60:
		p.hit(Vector3(0, 1, 0), Vector3.FORWARD, Color.WHITE, 1.0, true)
		p.explosion(Vector3(i, 1, 0), 1.5, Color.CYAN)
		p.slam(Vector3(i, 0.5, 0))
	ok(p.born > FxPool.SPRITES.medium, "more drawn than the pool holds")
	eq(p._mm.instance_count, FxPool.SPRITES.medium, "the buffer never grows")
	ok(p._cracks.size() <= FxPool.CRACKS, "cracks capped")
	ok(p.get_child_count() <= nodes + FxPool.CRACKS + FxPool.LIGHTS, "no node per effect")
	p.free()

func test_cracks_and_lights_fade_and_low_draws_none() -> void:
	var p := pool()
	p.crack(Vector3(0, 0.5, 0), 3.0)
	eq(p._cracks.size(), 0, "no crack where the ground is unknown")
	p.ground = func(_x: float, _z: float) -> float: return 0.0
	p.crack(Vector3(0, 9.0, 0), 3.0)
	eq(p._cracks.size(), 0, "none under a fighter high in the air")
	p.crack(Vector3(0, 0.5, 0), 3.0); p.light(Vector3.ZERO, Color.WHITE, 3.0, 5.0, 0.3)
	ok(p._cracks[0].visible and p._lights[0].visible)
	p.paused = true; p._process(20.0)
	ok(p._cracks[0].visible, "pausing holds it")
	p.paused = false; p._process(FxPool.CRACK_HOLD + FxPool.CRACK_FADE + 0.1)
	ok(not p._cracks[0].visible and not p._lights[0].visible, "both gone")
	p.free()
	var low := FxPool.new(); low.setup("low"); low.ground = func(_x: float, _z: float) -> float: return 0.0
	low.crack(Vector3.ZERO, 3.0); low.light(Vector3.ZERO, Color.WHITE, 3.0, 5.0, 0.3)
	eq(low._cracks.size() + low._lights.size(), 0, "Low: no decals or lights")
	low.free()

func test_a_crack_lies_on_the_slope_and_a_giants_burst_stays_on_screen() -> void:
	var p := pool()
	p.ground = func(x: float, _z: float) -> float: return x * 0.5
	p.crack(Vector3(4, 2.2, 0), 3.0)
	ok(p._cracks[0].basis.y.dot(Vector3(-0.5, 1, 0).normalized()) > 0.999, "square to the hill")
	ok(p._cracks[0].position.y < 2.0, "mostly under the surface")
	p.transform_burst(Vector3(0, 0.1, 0), Color.WHITE, 3.2)
	ok(p._cracks[1].size.x < 6.5, "a giant form's burst is capped")
	p.free()

func test_never_more_than_three_flashes_a_second_and_none_when_reduced() -> void:
	FxScreen._flashes.clear()
	var times: Array[int] = []
	for ms in range(0, 5000, 16):
		if FxScreen.allow_flash(ms): times.append(ms)
	ok(times.size() > 4, "flashes do play")
	for i in times.size():
		var n := 0
		for t in times: n += 1 if t >= times[i] and t < times[i] + 1000 else 0
		ok(n <= 3, "%d in one second" % n)
	FxScreen._flashes.clear()
	Settings.set_value("reduceFlashes", true)
	ok(not FxScreen.allow_flash(9000), "the setting turns them off")
	after_all_reset()
	ok(FxScreen.allow_flash(20000))
	after_all_reset()

func test_shake_settles_and_respects_the_setting() -> void:
	var cam := Camera3D.new()
	var zone := RuleZone.new("earth_plains")
	var f := FollowCamera.new(cam, zone, RuleTables.table("camera"))
	var at := Vector3(0, zone.height_at(0, 0), 0)
	for i in 60: f.update(at, 1.0 / 60)
	var calm := cam.position
	f.shake(1.0, 1.0); f.update(at, 1.0 / 60)
	ok(cam.position.distance_to(calm) > 0.05, "a hit moves the camera")
	for i in 90: f.update(at, 1.0 / 60)
	ok(cam.position.distance_to(calm) < 0.01, "and it settles where it was")
	Settings.set_value("reduceFlashes", true)
	f.shake(1.0); near(f.trauma, 0.5, 0.001, "half the shake with Reduce flashes")
	after_all_reset(); cam.free()

func test_rays_stop_at_the_ground_and_thrown_orbs_at_their_target() -> void:
	var node := SkillDirector.new()
	node.ground = func(_x: float, _z: float) -> float: return 0.0
	var ray := node.aim_ray(SkillCatalog.get_skill("EnergyWave"), {"to": Vector3(0, -10, 40)}, Vector3(0, 2, 0))
	ok(ray.ground_hit, "it meets the ground"); near((ray.to as Vector3).y, 0.0, 0.5)
	var sky := node.aim_ray(SkillCatalog.get_skill("EnergyWave"), {"to": Vector3(0, 10, 40)}, Vector3(0, 2, 0))
	ok(not sky.has("ground_hit")); eq(sky.to, Vector3(0, 10, 40))
	var foe := Node3D.new(); Engine.get_main_loop().root.add_child(foe); foe.position = Vector3(0, 0, 8)
	node.resolve_actor = func(_id: String) -> Node3D: return foe
	var orb := node.aim_ray(SkillCatalog.get_skill("SpiritBomb"), {"actor_id": "player", "target_id": "foe", "to": Vector3(0, 2, 42)}, Vector3(0, 2, 0))
	near((orb.to as Vector3).z, 8.0, 0.5, "bursts on the target")
	foe.free(); node.free()

func test_a_beam_through_a_crowd_draws_few_full_impacts() -> void:
	var node := SkillDirector.new()
	Engine.get_main_loop().root.add_child(node); node.bind(null, Callable(), "medium")
	for i in 10:
		node.handle_event("damage", {"move_id": "Kamehameha", "id": "e%d" % i, "amount": 5, "pos": Vector3(i, 1, 0), "event_id": "crowd%d" % i})
	eq(node.effects.filter(func(e: SkillEffect) -> bool: return not e.packet.get("crowded", false)).size(), SkillDirector.CROWD)
	node.clear(); node.free()

func test_hit_force_and_cues_for_the_sound_bank() -> void:
	near(SkillDirector.hit_force({"move_id":"Melee","weight":0.2}),0.75)
	near(SkillDirector.hit_force({"move_id":"KiBlast","weight":0.2}),1.0)
	near(SkillDirector.hit_force({"move_id":"Melee","finisher":true}),1.4)
	eq(SkillDirector.melee_cue({"strike":"axe_kick","weight":1.0}),"kick")
	eq(SkillDirector.melee_cue({"strike":"jab","weight":0.2}),"impact_light")
	eq(SkillDirector.melee_cue({"strike":"jab","weight":0.2,"finisher":true}),"")
	eq(SkillDirector.melee_cue({"move_id":"Kamehameha","weight":0.2}),"")
	for cue: String in ["kick","impact_light","guard_break","clash","beam_end","transform_build","beam_loop","clash_loop"]:
		ok(CombatAudio.LAYERS.has(cue) or CombatAudio.bank().has(cue),cue)
