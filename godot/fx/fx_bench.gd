# Dev tool (GPU): stages the combat effects inside a real world, for review and for before/after fps.
#   godot --path godot [--fixed-fps 60] -s res://fx/fx_bench.gd -- --play=8 --zone=earth_plains --noui=1 --mode=<m> --out=<path base>
#   --mode=skills [--ids=A,B]  one row per skill: charge, release, travel, impact, settle -> <out>_<n>.png (use --fixed-fps 60)
#   --mode=forms --ids=A,B     one row per form aura: flare, 0.35 s, settled, settled from the front
#   --mode=moves               guard, light hit, finisher, slam, dash, take-off, landing, vanish
#   --mode=fight [--every=3]   a real scripted fight, every n-th frame saved as <out>_0001.jpg ... (use --fixed-fps 60)
#   --mode=bench               a heavy fight in real time: prints average fps, 1% low and GPU ms
extends SceneTree

const W := 640
const H := 360
var main: Node
var play: Node
var args := {}
var cam: Camera3D
var rows: Array = []
var row: Array = []
var _seq := 5000
var _times: PackedFloat32Array = []
var _gpu: PackedFloat32Array = []
var _measuring := false
var _save_every := 0
var _saved := 0
var _frame := 0
var _hold: Array = []     # enemies kept alive

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var eq := a.find("=")
		if a.begins_with("--") and eq > 0: args[a.substr(2, eq - 2)] = a.substr(eq + 1)
	if args.has("quality"): _quality.call_deferred()   # in memory only: the player's own settings file stays as it is
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child.call_deferred(main)
	_run()

func _quality() -> void:
	root.get_node("Settings")._values.quality = str(args.quality)

func _process(dt: float) -> bool:
	for e: Dictionary in _hold:
		e.health = e.maxHealth
	if play != null and is_instance_valid(play) and play.game != null and not _hold.is_empty():
		play.game.player.health = play.game.player.maxHealth
		play.game.player.ki = play.game.player.maxKi
	_frame += 1
	if _measuring:
		_times.append(dt); _gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	if _save_every > 0 and _frame % _save_every == 0:
		_saved += 1
		var img := root.get_texture().get_image(); img.resize(960, 540)
		img.save_jpg("%s_%04d.jpg" % [args.out, _saved], 0.85)
	return false

func wait(s: float) -> void:
	await create_timer(s).timeout

func snap() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image(); img.convert(Image.FORMAT_RGB8); img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	row.append(img)

func end_row(last := false) -> void:
	if not row.is_empty(): rows.append(row); row = []
	if rows.is_empty() or (rows.size() < 5 and not last): return
	var cols := 0
	for r: Array in rows: cols = maxi(cols, r.size())
	var sheet := Image.create(cols * W, rows.size() * H, false, Image.FORMAT_RGB8)
	for y in rows.size():
		for x in rows[y].size(): sheet.blit_rect(rows[y][x], Rect2i(0, 0, W, H), Vector2i(x * W, y * H))
	_saved += 1
	sheet.save_jpg("%s_%d.jpg" % [args.out, _saved], 0.88); print("SHEET %s_%d.jpg" % [args.out, _saved])
	rows.clear()

func _run() -> void:
	while main.get("play") == null or main.get("play_ui") == null: await process_frame
	play = main.play
	for l: Node in root.find_children("*", "Label3D", true, false): (l as Label3D).layers = 1 << 20   # a layer no camera draws (0 trips an engine bug; combat_view resets `visible`)
	await wait(2.5)
	match str(args.get("mode", "skills")):
		"skills": await _skills()
		"forms": await _forms()
		"moves": await _moves()
		"fight": await _fight()
		"clash": await _clash()
		"bench": await _bench()
	quit(0)

## The player on open ground, facing +dir, with a foe `gap` metres in front; own camera; rules frozen.
func _stage(gap := 9.0) -> Dictionary:
	play.freeze("cutscene", true)
	var p: Dictionary = play.game.player
	var e: Dictionary = play.game.combat.enemies[0]
	var yaw: float = p.yaw
	var d := Vector3(sin(yaw), 0, cos(yaw))
	var at: Vector3 = p.pos + d * gap
	e.pos = Vector3(at.x, play.game.zone.height_at(at.x, at.z), at.z); e.vel = Vector3.ZERO; e.yaw = yaw + PI
	cam = Camera3D.new(); cam.fov = 60; cam.far = 4000; root.add_child(cam); cam.make_current()
	return {"p": p, "e": e, "d": d, "side": Vector3(-d.z, 0, d.x)}

func _look(s: Dictionary, back: float, side: float, up: float, ahead: float, h := 1.1) -> void:
	var pos: Vector3 = s.p.pos
	var c: Vector3 = pos - s.d * back + s.side * side
	c.y = maxf(pos.y + up, play.game.zone.height_at(c.x, c.z) + 0.5)
	cam.look_at_from_position(c, pos + s.d * ahead + Vector3.UP * h)

func _packet(s: Dictionary, id: String, phase: String, extra := {}) -> Dictionary:
	var r := SkillCatalog.get_skill(id)
	var o: Vector3 = s.p.pos + Vector3.UP * 1.25 + s.d * 0.5
	return {"id": "player", "actor_id": "player", "move_id": id, "phase": phase, "action_sequence": _seq, "seed": _seq, "origin": o, "from": o,
		"pos": s.p.pos, "direction": s.d, "socket": r.phases.prepare.socket if phase == "prepare" else r.socket, "pose": r.pose, "kind": r.kind,
		"color": r.accent, "event_id": "b%d%s%d" % [_seq, phase, Time.get_ticks_usec()], "charge": 1.0}.merged(extra, true)

func _emit(name: String, d: Dictionary) -> void:
	root.get_node("Events").emit_named(name, d)

func _skills() -> void:
	var s := _stage()
	var ids: Array = Array(str(args.ids).split(",")) if args.has("ids") else SkillCatalog.all().keys()
	for id: String in ids:
		var r := SkillCatalog.get_skill(id)
		_seq += 1; s.p.skillState = {}
		_look(s, 2.6, 4.6, 2.1, 3.4)
		if id == "InstantTransmission" or r.delivery == "contact": _look(s, 1.0, 4.0, 1.6, 0.6)
		s.p.skillState = _packet(s, id, "prepare", {"charge": 0.05})
		for i in 54:
			s.p.skillState.charge = float(i) / 54.0; await process_frame
		await snap()
		s.p.skillState = {}; s.p.attackSerial += 1
		_emit("attack", _packet(s, id, "release"))
		var hitpos: Vector3 = s.e.pos + Vector3.UP * 1.6
		var shot := {}
		if r.delivery == "instant_ray":
			_emit("beam", _packet(s, id, "release", {"to": s.p.pos + Vector3.UP * 1.2 + s.d * 42.0}))
			_emit("damage", _packet(s, id, "impact", {"id": s.e.id, "amount": 40, "pos": hitpos, "finisher": true, "hitstop": 0.07}))
		elif r.delivery == "projectile":
			shot = {"id": 90000 + _seq, "move_id": id, "pos": s.p.pos + Vector3.UP * 1.25 + s.d * 0.6, "dir": s.d, "life": 9.0, "damage": 0, "owner": s.p,
				"presentation": _packet(s, id, "release"), "color": r.accent}
			play.game.combat.projectiles.append(shot)
		elif id == "InstantTransmission":
			await wait(0.2); await snap()
			_emit("attack", _packet(s, id, "impact", {"pos": s.p.pos}))
		elif r.delivery == "contact": _emit("damage", _packet(s, id, "impact", {"id": s.e.id, "amount": 40, "pos": s.p.pos + s.d * 1.2 + Vector3.UP * 1.3, "hitstop": 0.05}))
		for i in 30:
			if i in [5, 14, 21]: await snap()
			else: await process_frame
			if not shot.is_empty():
				shot.pos += s.d * 27.0 / 60.0
				if shot.pos.distance_to(hitpos) < 1.0 or i == 18:
					play.game.combat.projectiles.erase(shot); shot = {}
					_emit("damage", _packet(s, id, "impact", {"id": s.e.id, "amount": 40, "pos": hitpos, "finisher": id == "BigBangAttack", "hitstop": 0.05}))
		await wait(0.2); await snap()
		_emit("attack", _packet(s, id, "recovery"))
		print("SKILL ", id); end_row(); await wait(1.0)
	end_row(true)

func _forms() -> void:
	var s := _stage(30.0)
	for id: String in str(args.get("ids", "SSJ,SSJ2,SSJBlue,UIOmen,Beast")).split(","):
		_look(s, -3.2, 1.6, 1.1, 0.0, 1.15)
		if id == "charge": play.game.player.charging = true
		elif id == "kaioken": play.game.player.kaioken = 3
		else: play.player.set_form(id)
		for t: float in [0.06, 0.12, 0.2, 0.9]:
			await wait(t); await snap()
		_look(s, 5.6, 0.8, 2.6, 2.0, 1.2); await wait(0.2); await snap()
		play.game.player.charging = false; play.game.player.kaioken = 0; play.player.set_form("")
		end_row(); await wait(0.6)
	end_row(true)

## Two staged beams meeting, as in the story scenes.
func _clash() -> void:
	var s := _stage(9.0)
	_look(s, -4.5, 7.5, 1.8, 4.5)
	var a: Vector3 = s.p.pos + Vector3.UP * 1.3 + s.d * 0.6
	var b: Vector3 = s.e.pos + Vector3.UP * 1.3 - s.d * 0.6
	var beam: GDScript = load("res://fx/fx_stage_beam.gd")   # by path: a -s script compiles before the autoloads exist
	var one: Node3D = beam.new(); var two: Node3D = beam.new()
	root.add_child(one); root.add_child(two)
	one.begin(Color(0.35, 0.75, 1.0)); two.begin(Color(1.0, 0.5, 0.25))
	for i in 120:
		var t := i / 60.0
		var grow := minf(1.0, t / 0.35)
		one.hold(a, a.lerp((a + b) * 0.5, grow), t, 2.0 - t, grow >= 1.0, 1.0 / 60.0)
		two.hold(b, b.lerp((a + b) * 0.5, grow), t, 2.0 - t, grow >= 1.0, 1.0 / 60.0)
		if i in [10, 30, 55, 80, 114]: await snap()
		else: await process_frame
	one.queue_free(); two.queue_free()
	end_row(true)

func _moves() -> void:
	var s := _stage(1.5)
	var hit := func(extra: Dictionary) -> void:
		_seq += 1
		_emit("attack", _packet(s, "Melee", "release", {"strike": extra.get("strike", "cross")}))
		_emit("damage", _packet(s, "Melee", "impact", {"id": s.e.id, "source_id": "player", "amount": 20, "pos": s.e.pos + Vector3.UP * 1.5}.merged(extra, true)))
	for m: Dictionary in [{"blocked": true, "hitstop": 0.03}, {"hitstop": 0.045}, {"finisher": true, "launch": true, "knockback": 0.7, "hitstop": 0.08, "strike": "uppercut"}]:
		_look(s, 0.6, 3.8, 1.7, 0.8); hit.call(m)
		for t: float in [0.03, 0.07, 0.12, 0.25, 0.4]: await wait(t); await snap()
		end_row(); await wait(1.0)
	s.e.pos += s.d * 30.0
	_look(s, 3.5, 4.0, 2.2, 1.0)
	for k: String in ["dash", "fly", "land"]:
		var p: Dictionary = s.p
		if k == "dash": p.dashing = true; p.vel = s.d * 22.0
		if k == "fly": p.flying = true; p.onGround = false; p.vel = Vector3.UP * 6.0
		if k == "land": p.flying = false; p.vel = Vector3.DOWN * 12.0; p.onGround = false; await process_frame; await process_frame; p.onGround = true; p.vel = Vector3.ZERO
		for i in 5:
			for j in 4:
				if k == "dash": p.pos += s.d * 22.0 / 60.0; play.prev_pos = p.pos
				if k == "fly": p.pos.y += 5.0 / 60.0; play.prev_pos = p.pos
				await process_frame
			await snap()
		if k == "dash": p.dashing = false; p.vel = Vector3.ZERO; p.pos -= s.d * 22.0 / 3.0
		if k == "fly": p.pos.y = play.game.zone.height_at(p.pos.x, p.pos.z)
		play.prev_pos = p.pos
		end_row(); await wait(0.8)
	end_row(true)

## Foes round the player, all provoked; nobody dies.
func _crowd(n: int) -> void:
	play.frozen_by.clear()   # an event notice that --noui=1 hides would hold the rules
	var p: Dictionary = play.game.player
	var all: Array = play.game.combat.enemies.duplicate()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_squared_to(p.pos) < b.pos.distance_squared_to(p.pos))
	for i in mini(n, all.size()):
		var e: Dictionary = all[i]
		var a: float = p.yaw + (float(i) - n * 0.5) * 0.45
		var at: Vector3 = p.pos + Vector3(sin(a), 0, cos(a)) * (3.0 + float(i % 3) * 1.6)
		e.pos = Vector3(at.x, play.game.zone.height_at(at.x, at.z), at.z); e.home = e.pos; e.provoked = true; e.aggro = true
		_hold.append(e)

func _tap(k: String, secs := 0.06) -> void:
	play.forced = {k: true}; await wait(secs); play.forced = {}

func _fight() -> void:
	_crowd(3)
	play.game.combat.set_technique("EnergyWave")
	await _tap("lock_on"); await wait(0.3)
	_save_every = int(args.get("every", 3))
	play.forced = {"charge": true}; await wait(1.2); play.forced = {}
	await _tap("transform", 0.001); await wait(0.9)
	await _tap("dash"); await wait(0.35)
	for i in 5: await _tap("melee"); await wait(0.32)
	for i in 3: await _tap("ki_blast"); await wait(0.55)
	play.forced = {"beam": true}; await wait(1.5); play.forced = {}; await wait(1.4)
	await _tap("flight"); play.forced = {"ascend": true}; await wait(0.7); play.forced = {}; await wait(0.3)
	_save_every = 0
	print("FRAMES ", _saved)

func _bench() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_crowd(10)
	Engine.max_fps = 0
	play.player.set_form("SSJ2")
	await _tap("lock_on"); await wait(4.0)
	var p: Dictionary = play.game.player
	var view: Node = play.combat_view
	var draws := 0; var worst_draws := 0; var n := 0
	_measuring = true
	var t0 := Time.get_ticks_msec()
	var casts := ["Kamehameha", "FinalFlash", "GalickGun", "SpecialBeamCannon", "SpiritBomb", "TriBeam", "DeathBall", "ExplodingDemonWave"]
	while Time.get_ticks_msec() - t0 < 24000:
		n += 1
		if n % 2 == 0: await _tap("melee")
		else: await _tap("ki_blast")
		if n % 3 == 0:   # three other fighters casting round the player, as in co-op
			for b in 3:
				_seq += 1
				var a: float = p.yaw + 1.2 * float(b - 1) + n
				var o: Vector3 = p.pos + Vector3(sin(a), 0, cos(a)) * 5.0 + Vector3.UP * 1.2
				var d: Vector3 = (p.pos + Vector3.UP * 1.2 - o).normalized()
				var id: String = casts[(n / 3 + b) % casts.size()]
				var st := {"p": {"pos": o - Vector3.UP * 1.25}, "d": d}
				_emit("attack", _packet(st, id, "release", {"id": "bot%d" % b, "actor_id": "bot%d" % b, "origin": o}))
				_emit("beam", _packet(st, id, "release", {"id": "bot%d" % b, "actor_id": "bot%d" % b, "origin": o, "from": o, "to": o + d * 42.0}))
				_emit("damage", _packet(st, id, "impact", {"id": _hold[b].id, "source_id": "bot%d" % b, "amount": 30, "pos": _hold[b].pos + Vector3.UP * 1.4, "finisher": b == 0, "hitstop": 0.05}))
		draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); worst_draws = maxi(worst_draws, draws)
		await wait(0.2)
	_measuring = false
	var ts := Array(_times); ts.sort()
	var sum := 0.0
	for t: float in ts: sum += t
	var g := 0.0
	for t in _gpu: g += t
	var low: float = ts[int(ts.size() * 0.99)]
	print("BENCH %s quality %s · avg fps %.1f · 1%% low %.1f · worst %.0f ms · gpu %.2f ms · draws max %d · combat_view %.2f ms" % [args.get("zone"), play.quality, ts.size() / sum, 1.0 / low,
		ts[-1] * 1000.0, g / _gpu.size(), worst_draws, float(play.prof.get("combat_view", 0)) / play.prof_frames / 1000.0])
