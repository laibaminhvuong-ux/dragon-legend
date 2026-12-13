class_name SceneStage
extends Node3D
# Staged cutscenes: runs a scene's steps (RuleCutsceneRules.steps_for) with the game's own models. Actors are
# "you", a boss / ally (combat key or character id) or a story NPC id; "boss" means the scene's enemy. While a scene
# plays the rules are frozen and nothing in the game state changes: actors move and pose through Fighter.scene_pose.
# finish(true) (the scene played out) writes the player's and enemies' staged spots back for the hand-off into the
# fight; finish(false) (skipped) just clears the poses, so every model snaps back to where the game left it.
# Ops: shot {kind wide|ots|two|low|close, on, from} · line {who, name, text, face, gesture, shot} · face {who, to}
# · move {who, to+stop | away+dist, secs} · dash {who, to, secs} · expr {who, face} · gesture {who, clip}
# · aura {who, on} · clash {a, b, big, strike} · beam {who, to, secs} · shake {amount} · wait {secs} · fight {with}.
# Timed ops block the script unless "async": true.

const FACES := {"fierce": 1, "determined": 3, "hurt": 5}
var host: Object              # PlaySession (fighters, entities, terrain) or null: positions only, from actor_fn
var actor_fn: Callable        # speaker -> {pos, scale} or {}
var enemy := ""
var steps: Array = []
var k := 0
var hold := 0.0               # seconds the current blocking step still runs
var line: Dictionary = {}     # the line on screen (waits for the player), {} between lines
var shot: Dictionary = {}
var shot_cut := true
var shake := 0.0
var flash := 0.0
var cast: Dictionary = {}     # actor id -> {pos, scale, yaw, fighter, entity, home, kind, mv, pose}
var done := false
var handed_off := ""          # the enemy the scene handed the fight to ("" none)
var _t := 0.0
var _serial := 700000
var _fx: Array = []           # [{node, life, kind, ...}]
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _noise := FastNoiseLite.new()

func setup(sc: Dictionary, fn: Callable, play_host: Object) -> void:
	actor_fn = fn; host = play_host
	enemy = str(sc.get("enemy", ""))
	steps = RuleCutsceneRules.steps_for(sc)
	k = 0; hold = 0.0; line = {}; done = false; handed_off = ""
	shot = {}; shot_cut = true

func _id(who: String) -> String:
	return enemy if who == "boss" else who

## The staged actor for `who` (resolved once, on first use), or {} when nobody by that id is on this map.
func actor(who: String) -> Dictionary:
	var id := _id(who)
	if id == "": return {}
	if cast.has(id): return cast[id]
	var info: Dictionary = actor_fn.call(id) if actor_fn.is_valid() else {}
	if info.is_empty(): return {}
	var f: Fighter = host.call("fighter_for", id) if host != null and host.has_method("fighter_for") else null
	var ent: Dictionary = host.call("entity_for", id) if host != null and host.has_method("entity_for") else {}
	var a := {"id": id, "pos": info.pos, "scale": float(info.get("scale", 1.0)), "yaw": f.rotation.y if f != null else 0.0,
		"fighter": f, "entity": ent, "home": info.pos, "kind": "player" if id == "you" else ("entity" if not ent.is_empty() else "npc"),
		"mv": {}, "pose": {}}
	var pos: Vector3 = a.pos
	a.air = pos.y - _ground(pos, pos.y + 0.6) > 0.8   # flying / jumping: keep the height
	if not a.air and _zone() != null:
		pos.y = _ground(pos, pos.y + 0.6)
		if blocked(pos.x, pos.z, pos.y): pos = (_zone().free_position(pos) as Vector3)   # a staged mark is never inside a collider
		a.pos = pos
		if a.kind != "npc" and pos.distance_to(a.home) > 0.01: a.pose.pos = pos
	cast[id] = a
	return a

func head(a: Dictionary) -> Vector3:
	return (a.pos as Vector3) + Vector3(0, 1.55 * float(a.scale), 0)

func _zone() -> Variant:
	var g: Variant = host.get("game") if host != null else null
	return g.zone if g != null and g.get("zone") != null else null

## The floor under p as the game sees it: terrain, or a ring / stage / town floor no more than a step above p.y.
func _ground(p: Vector3, reach := INF) -> float:
	var z: Variant = _zone()
	if z == null: return p.y
	return float(z.ground_at(p.x, p.z, reach)) if z.has_method("ground_at") else float(z.height_at(p.x, p.z))

## Is a fighter (radius 0.35) at feet height y inside a collider, or facing a ledge taller than a stair?
func blocked(x: float, zz: float, y: float) -> bool:
	var z: Variant = _zone()
	if z == null: return false
	for c: Dictionary in z.props().near(x, zz, 0.5):
		if y + 0.3 <= float(c.top) and RuleZone._overlaps(c, x, zz, 0.35):
			return true
	if not z.has_method("ground_at"): return false
	var top: float = z.ground_at(x, zz)   # same ledge rule as RuleCollision.resolve
	return top - y > 0.6 and top - float(z.height_at(x, zz)) > 0.3 and not (z.has_method("surface_top") and float(z.surface_top(x, zz, y)) >= top - 0.001)

## The straight path from `from` toward `to`, walked in 0.25 m steps on the game's floors: it stops before the first
## collider or wall-high ledge. Returns the feet position where it ends.
func clamp_path(from: Vector3, to: Vector3, airborne: bool) -> Vector3:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var n := int(ceil(flat.length() / 0.25))
	var last := from
	for i in range(1, n + 1):
		var p := from + flat * (float(i) / float(n))
		var y: float = last.y if airborne else _ground(Vector3(p.x, last.y, p.z), last.y + 0.6)
		if not airborne and y - last.y > 0.6: break
		if blocked(p.x, p.z, y): break
		last = Vector3(p.x, y, p.z)
	return last

## Feet height for a staged spot: on the floor (a step up or any drop), unless the actor is in the air.
func _feet(p: Vector3, prev_y: float, airborne: bool) -> float:
	return prev_y if airborne else _ground(p, prev_y + 0.6)

## Advances the script by dt (real time). Lines stop it until advance_line(); returns false once it has finished.
func tick(dt: float) -> bool:
	_t += dt
	_update_actors(dt)
	_update_fx(dt)
	shake = maxf(0.0, shake - dt * 1.1)   # trauma, 0..1
	flash = maxf(0.0, flash - dt * 2.6)
	if done: return false
	if not line.is_empty(): return true
	hold -= dt
	while hold <= 0.0 and line.is_empty() and not done:
		if k >= steps.size():
			done = true
			return false
		_run(steps[k])
		k += 1
	return not done

func advance_line() -> void:
	if line.is_empty(): return
	var a := actor(str(line.get("who", "")))
	if not a.is_empty():
		a.pose.erase("talking")
	line = {}

func _run(s: Dictionary) -> void:
	var op := str(s.get("op", ""))
	var secs := float(s.get("secs", 0.0))
	var blocking := not bool(s.get("async", false))
	match op:
		"shot":
			shot = s; shot_cut = bool(s.get("cut", true))
		"line":
			line = s
			var a := actor(str(s.get("who", "")))
			if not a.is_empty():
				a.pose.talking = true
				var other := actor(_listener(str(s.who)))
				if not other.is_empty():
					_turn(a, other.pos); _turn(other, a.pos)
				if str(s.get("face", "")) != "": _expr(a, str(s.face))
				if str(s.get("gesture", "")) != "": _gesture(a, str(s.gesture))
			if str(s.get("shot", "")) != "":
				shot = {"kind": s.shot, "on": s.who, "from": _listener(str(s.who))}; shot_cut = true
			elif str(s.get("who", "")) == "" or a.is_empty():
				if str(shot.get("kind", "")) in ["", "ots"]: shot = {"kind": "wide", "on": "you", "from": enemy}; shot_cut = true
			elif str(shot.get("kind", "")) != "ots" or str(shot.get("on", "")) != str(s.who):
				shot = {"kind": "ots", "on": s.who, "from": _listener(str(s.who))}; shot_cut = true
		"face":
			var a := actor(str(s.get("who", ""))); var b := actor(str(s.get("to", "")))
			if not a.is_empty() and not b.is_empty(): _turn(a, b.pos)
		"expr":
			var a := actor(str(s.get("who", "")))
			if not a.is_empty(): _expr(a, str(s.get("face", "")))
		"gesture":
			var a := actor(str(s.get("who", "")))
			if not a.is_empty(): _gesture(a, str(s.get("clip", "")))
		"move", "dash":
			var a := actor(str(s.get("who", "")))
			var b := actor(str(s.get("to", s.get("away", ""))))
			if a.is_empty() or b.is_empty(): return
			var from: Vector3 = a.pos
			var d := Vector3(b.pos.x - from.x, 0, b.pos.z - from.z)
			var dist := d.length()
			if dist < 0.01: return
			d /= dist
			var to: Vector3
			if s.has("away"): to = from - d * float(s.get("dist", 3.0))
			elif op == "dash": to = from + d * maxf(0.0, dist * 0.5 - 0.7 * maxf(1.0, float(a.scale)))   # meet in the middle
			else: to = from + d * maxf(0.0, dist - float(s.get("stop", 2.0)))
			to = clamp_path(from, to, bool(a.air))   # never through a wall, a ring's edge or a building
			if from.distance_to(to) < 0.05: return
			a.mv = {"from": from, "to": to, "t": 0.0, "secs": maxf(0.05, secs), "dash": op == "dash", "back": s.has("away")}
			if not s.has("away"): _turn(a, to)
			if blocking: hold = secs
		"aura":
			var a := actor(str(s.get("who", "")))
			if a.is_empty(): return
			a.pose.charging = bool(s.get("on", true))
			if a.pose.charging:
				var c := _ki(a)
				Burst.spawn(self, Vector3(a.pos.x, a.pos.y + 0.05, a.pos.z), c, 1.6 * float(a.scale), true)   # ground ring
				Burst.spawn(self, head(a) - Vector3(0, 0.5, 0), c.lightened(0.3), 1.3 * float(a.scale))
				_cue("charge", a.pos)
			else:
				a.pose.erase("charging")
		"clash":
			var a := actor(str(s.get("a", ""))); var b := actor(str(s.get("b", "")))
			if a.is_empty() or b.is_empty(): return
			var big := bool(s.get("big", false))
			for x: Dictionary in [a, b]:
				if bool(s.get("strike", true)):
					_serial += 1
					x.pose.attackSerial = _serial; x.pose.attackKind = "cross" if x == a else "hook"
				_serial += 1
				x.pose.hitstop = 0.16 if big else 0.12; x.pose.hitstopSerial = _serial
			var mid: Vector3 = (head(a) + head(b)) * 0.5 - Vector3(0, 0.25, 0)
			Burst.spawn(self, mid, Color(1.0, 0.95, 0.75), 3.2 if big else 2.0)
			Burst.spawn(self, Vector3(mid.x, (a.pos.y + b.pos.y) * 0.5 + 0.05, mid.z), Color(1.0, 0.9, 0.6), 2.6 if big else 1.6, true)
			flash = 0.9 if big else 0.65
			shake = 0.9 if big else 0.6
			_cue("hit", mid, 1.6 if big else 1.2)
		"beam":
			var a := actor(str(s.get("who", ""))); var b := actor(str(s.get("to", "")))
			if a.is_empty() or b.is_empty(): return
			a.pose.beamCharge = 1.0
			_beam(a, b, maxf(0.2, secs))
			_cue("beam", a.pos)
			if blocking: hold = secs
		"shake":
			shake = maxf(shake, float(s.get("amount", 0.4)))
		"wait":
			hold = secs
		"fight":
			handed_off = _id(str(s.get("with", enemy)))
			finish(true)
	if op == "line" and not line.is_empty():
		Voices.say(str(s.get("name", "")), str(s.get("text", "")))

func _listener(who: String) -> String:
	return enemy if _id(who) == "you" else "you"

func _turn(a: Dictionary, p: Vector3) -> void:
	var ap: Vector3 = a.pos
	if Vector2(p.x - ap.x, p.z - ap.z).length() > 0.05:
		a.yaw = atan2(p.x - ap.x, p.z - ap.z)
		a.pose.yaw = a.yaw

func _expr(a: Dictionary, face: String) -> void:
	if FACES.has(face): a.pose.face = FACES[face]
	else: a.pose.erase("face")   # "calm"/"": the character's own face (talking still moves the mouth)

func _gesture(a: Dictionary, clip: String) -> void:
	_serial += 1
	a.pose.gesture = clip; a.pose.gestureSerial = _serial

func _ki(a: Dictionary) -> Color:
	var f: Fighter = a.fighter
	return Color.hex((f.ki_color() << 8) | 0xff) if f != null else Color(0.45, 0.8, 1.0)

func _cue(kind: String, pos: Vector3, weight := 1.0) -> void:
	var cv: Variant = host.get("combat_view") if host != null else null
	if cv != null and cv.get("audio") != null: cv.audio.play_cue(kind, pos, weight)

func _update_actors(dt: float) -> void:
	for a: Dictionary in cast.values():
		var mv: Dictionary = a.mv
		if not mv.is_empty():
			mv.t = float(mv.t) + dt
			var u := clampf(float(mv.t) / float(mv.secs), 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			var p := (mv.from as Vector3).lerp(mv.to, e)
			p.y = _feet(p, float((a.pos as Vector3).y), bool(a.air))   # feet on the floor every frame
			a.pos = p
			a.pose.pos = a.pos
			var speed := (mv.from as Vector3).distance_to(mv.to) / float(mv.secs)
			a.pose.speed = 0.0 if mv.dash else speed
			a.pose.dashing = bool(mv.dash)
			if mv.back: a.pose.dashBack = -1.0
			if u >= 1.0:
				a.mv = {}
				a.pose.erase("speed"); a.pose.erase("dashing"); a.pose.erase("dashBack")
		if a.pose.has("beamCharge") and not _fx.any(func(x: Dictionary) -> bool: return x.get("owner") == a.id):
			a.pose.erase("beamCharge")
		if a.kind == "entity" and host != null and host.get("combat_view") != null:   # no floating name tags in a cinematic
			var v: Dictionary = (host.combat_view.get("views") as Dictionary).get(str(a.entity.get("id", "")), {})
			for k: String in ["tag", "bar"]:
				if v.get(k) is Node3D: (v[k] as Node3D).visible = false
		var f: Fighter = a.fighter
		if f != null and is_instance_valid(f):
			var p: Dictionary = a.pose.duplicate()
			f.scene_pose = p if not p.is_empty() else {"staged": true}

## A beam from a's hands toward b that meets the other's in the middle, with a flare where they push.
func _beam(a: Dictionary, b: Dictionary, secs: float) -> void:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.22; cyl.bottom_radius = 0.22; cyl.height = 1.0; cyl.radial_segments = 12
	m.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = _ki(a).lightened(0.25)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var core := MeshInstance3D.new()
	var cc := CylinderMesh.new(); cc.top_radius = 0.09; cc.bottom_radius = 0.09; cc.height = 1.0; cc.radial_segments = 8
	core.mesh = cc
	var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.albedo_color = Color(1, 1, 1)
	core.material_override = cm
	m.add_child(core)
	_fx.append({"node": m, "life": secs, "max": secs, "kind": "beam", "owner": a.id, "a": a.id, "b": b.id})

func _update_fx(dt: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var x: Dictionary = _fx[i]
		x.life = float(x.life) - dt
		var n: Node3D = x.node
		if x.life <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n): n.queue_free()
			_fx.remove_at(i)
			continue
		if x.kind == "beam" and cast.has(x.a) and cast.has(x.b):
			var a: Dictionary = cast[x.a]; var b: Dictionary = cast[x.b]
			var from := head(a) - Vector3(0, 0.35, 0)
			var mid := (head(a) + head(b)) * 0.5 - Vector3(0, 0.35, 0)
			var grow := clampf((float(x.max) - float(x.life)) / 0.25, 0.0, 1.0)
			var to := from.lerp(mid, grow)
			var len := maxf(0.05, from.distance_to(to))
			n.position = (from + to) * 0.5
			var up := (to - from).normalized() if len > 0.06 else Vector3.UP
			n.basis = Basis(_perp(up), up, _perp(up).cross(up)).orthonormalized()
			var pulse := 1.0 + sin(_t * 40.0) * 0.12
			n.scale = Vector3(pulse, len, pulse)
			if grow >= 1.0 and fmod(_t, 0.18) < dt:
				Burst.spawn(self, mid, (n.material_override as StandardMaterial3D).albedo_color, 0.9)
				shake = maxf(shake, 0.2)

static func _perp(v: Vector3) -> Vector3:
	return v.cross(Vector3.UP if absf(v.y) < 0.9 else Vector3.RIGHT).normalized()

## Clears every pose and effect. commit: write the staged spots back to the player / enemies (the scene played out).
func finish(commit: bool) -> void:
	done = true
	line = {}
	for a: Dictionary in cast.values():
		var f: Fighter = a.fighter
		if f != null and is_instance_valid(f):
			f.scene_pose = {}
			if a.kind == "npc": f.position = a.home
		var ent: Dictionary = a.entity
		if commit and a.kind != "npc" and not ent.is_empty() and (a.pos as Vector3).distance_to(a.home) > 0.01:
			ent.pos = a.pos
			ent.vel = Vector3.ZERO
			if a.kind == "player" and host != null: host.set("prev_pos", a.pos)
		if commit and not ent.is_empty():
			ent.yaw = a.yaw
	if commit and handed_off != "" and host != null and host.get("game") != null:
		var e: Dictionary = host.call("entity_for", handed_off)
		if not e.is_empty() and e.has("id"): host.game.player.lockTarget = e.id   # the fight starts locked on
	for x: Dictionary in _fx:
		if is_instance_valid(x.node): (x.node as Node).queue_free()
	_fx.clear()
	cast.clear()

## Where the camera wants to be for the current shot: [position, look-at], or [] when nobody is on this map.
func camera_target() -> Array:
	var kind := str(shot.get("kind", "ots"))
	var on := actor(str(shot.get("on", "you")))
	if on.is_empty(): on = actor("you")
	if on.is_empty(): return []
	var other := actor(str(shot.get("from", "")))
	if not other.is_empty() and other.id == on.id: other = {}
	var s := head(on)
	var big := maxf(float(on.scale), 1.0)
	var d := Vector3(sin(float(on.yaw)), 0, cos(float(on.yaw)))   # on's facing when alone
	var o := s + d * 4.0
	if not other.is_empty():
		o = head(other)
		d = Vector3(o.x - s.x, 0, o.z - s.z)
		if d.length_squared() < 0.01: d = Vector3(0, 0, 1)
		d = d.normalized()
	var side := Vector3(-d.z, 0, d.x)
	var dist := Vector2(s.x - o.x, s.z - o.z).length()
	match kind:
		"wide", "two":
			var mid := (s + o) * 0.5 if not other.is_empty() else s
			var drift := _t * 0.05
			var sd := side.rotated(Vector3.UP, drift)
			var back := (3.2 + dist * 0.55 + big) if kind == "two" else (8.0 + dist * 0.8 + big * 2.0)
			var up := (1.2 + big * 0.2) if kind == "two" else (3.2 + dist * 0.12)
			return [mid + sd * back - d * (0.0 if kind == "two" else back * 0.35) + Vector3(0, up, 0), mid + Vector3(0, -0.2 if kind == "two" else 0.2, 0)]
		"low":   # a villain seen from below, from the hero's side
			return [s + d * (3.0 + big * 0.8) + side * 1.1 + Vector3(0, -1.05 * big, 0), s + Vector3(0, 0.25 * big, 0)]
		"close":
			var fd := Vector3(sin(float(on.yaw)), 0, cos(float(on.yaw)))
			return [s + fd * (1.9 + big * 0.4) + side * 0.45 + Vector3(0, 0.08, 0), s]
	# "ots": over the listener's shoulder, framing the speaker (port of the original boss-scene camera)
	if other.is_empty():
		var fd := Vector3(sin(float(on.yaw)), 0, cos(float(on.yaw)))
		return [s + fd * (2.6 + big) + Vector3(0, 0.3, 0) + Vector3(-fd.z, 0, fd.x) * 0.6, s]
	var dd := -d   # from the listener toward the speaker
	var sd := Vector3(-dd.z, 0, dd.x)
	var lb := maxf(float(other.scale), 1.0)
	# behind the listener's shoulder, the speaker on the far third of the frame
	var want := o - dd * (2.8 + lb * 0.5) + sd * (1.0 + lb * 0.3) + Vector3(0, 0.55 + lb * 0.15, 0)
	return [want, s + Vector3(0, -0.55 * big, 0) + sd * 0.35]   # look a little low: the text box covers the bottom quarter

## Pulls the camera in from `want` toward `look` until nothing stands between: never inside a collider, a wall or a floor.
func unblocked_camera(look: Vector3, want: Vector3) -> Vector3:
	var z: Variant = _zone()
	if z == null: return want
	var best := look
	for i in range(1, 17):
		var p := look.lerp(want, float(i) / 16.0)
		if camera_inside(p): break
		best = p
	return best

func camera_inside(p: Vector3) -> bool:
	var z: Variant = _zone()
	if z == null: return false
	if p.y < _ground(p, p.y) + 0.25: return true
	for c: Dictionary in z.props().near(p.x, p.z, 0.4):
		if p.y <= float(c.top) and RuleZone._overlaps(c, p.x, p.z, 0.2): return true
	return false

## Puts the camera on the current shot (cut or ease), with shake.
func drive(cam: Camera3D, dt: float) -> void:
	var t := camera_target()
	if t.is_empty(): return
	var want: Vector3 = t[0]
	var look: Vector3 = t[1]
	want = unblocked_camera(look, want)
	if shot_cut:
		_cam_pos = want; _cam_look = look; shot_cut = false
	else:
		var e := 1.0 - exp(-dt * 2.5)
		_cam_pos = _cam_pos.lerp(want, e); _cam_look = _cam_look.lerp(look, e)
	# trauma shake: smooth noise scaled by trauma squared, with a little roll (no per-frame random jumps)
	var tr := shake * shake
	var n := _t * 28.0
	var jitter := Vector3(_noise.get_noise_2d(1.0, n), _noise.get_noise_2d(37.0, n), _noise.get_noise_2d(73.0, n)) * tr * 0.45
	cam.position = _cam_pos + jitter
	var dir := _cam_look - cam.position
	if dir.length_squared() > 0.0001:
		var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.FORWARD   # no flip when looking straight up/down
		cam.transform = cam.transform.looking_at(_cam_look, up)
		cam.rotate_object_local(Vector3.FORWARD, _noise.get_noise_2d(151.0, n) * tr * 0.06)
