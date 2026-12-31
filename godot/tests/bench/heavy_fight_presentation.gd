extends Node3D
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
var options: Dictionary
var fighters: Array[Fighter] = []
var director: SkillDirector
var pool: FxPool
var stage: Node3D

func setup(g: RuleGame, settings: Dictionary) -> void:
	options = settings
	seed(Fixture.SEED)
	stage = Node3D.new(); add_child(stage)
	var camera := Camera3D.new(); stage.add_child(camera)
	camera.position = g.player.pos + Vector3(0, 4, -9)
	camera.look_at(g.player.pos + Vector3.UP); camera.make_current()
	pool = FxPool.new(); pool.setup(str(options.quality)); add_child(pool); FxPool.current = pool
	pool.set_process(false); pool.ground = g.zone.height_at
	for i in mini(int(options.active) + 1, g.entities.size()):
		var f := Fighter.create(g.slot.appearance if i == 0 else g.entities[i].look)
		stage.add_child(f); f.set_terrain(g.zone); fighters.append(f)
	director = SkillDirector.new(); stage.add_child(director)
	director.bind(null, func(id: String) -> Fighter:
		for i in fighters.size():
			if str(g.entities[i].id) == id: return fighters[i]
		return null, str(options.quality))
	director.ground = g.zone.height_at; director.set_process(false)
	# No audio samples are played by this CPU harness.
	director.audio.free(); director.audio = null

func update_fighters(g: RuleGame) -> void:
	for i in fighters.size():
		var e: Dictionary = g.entities[i]
		var f := fighters[i]
		f.position = e.pos; f.rotation.y = e.yaw
		f.update(Fixture.DT, {"speed": Vector2(e.vel.x, e.vel.z).length(), "vy": e.vel.y,
			"onGround": e.onGround, "flying": e.flying, "charging": e.charging,
			"blocking": e.blocking, "dashing": e.dashing, "hurt": e.stun > 0,
			"attackSerial": e.attackSerial, "attackKind": e.attackKind, "dead": e.health <= 0})

func update_effects(g: RuleGame, frame: int) -> void:
	for entry: Dictionary in g.events.log: director.handle_event(entry.event, entry.value)
	# Three additional casters: fixed cadence, independent of CPU speed.
	if frame % 30 == 0:
		for i in 3:
			var origin: Vector3 = g.player.pos + Vector3((i - 1) * 4, 1.3, -5)
			var packet := {"actor_id": "bench%d" % i, "id": "bench%d" % i, "move_id": "EnergyWave", "phase": "release", "action_sequence": frame + 1,
				"seed": frame + i, "origin": origin, "from": origin, "to": origin + Vector3(0, 0, 40), "direction": Vector3.BACK, "color": 0x63cfff, "charge": 1.0}
			director.handle_event("beam", packet)
	director.sync_projectiles(g.combat.projectiles)
	director.update_actor_states(g.entities.slice(0, fighters.size()))
	director._process(Fixture.DT); pool._process(Fixture.DT)

func dispose() -> void:
	director.clear()
