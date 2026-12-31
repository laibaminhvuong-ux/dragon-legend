class_name FollowCamera
extends RefCounted
# Third-person orbit camera (port of web/src/render/camera.js): follows the player's interpolated feet, turns
# towards a lock-on target, pulls back for big forms, and never dips under the terrain.

var cam: Camera3D
var zone: RefCounted
var yaw := PI
var pitch := 0.25        # + = above, looking down
var C: Dictionary
var _pos := Vector3.ZERO
var _first := true
var _last_scale := 1.0
# mouse-wheel zoom (multiplies the follow distance), eased toward the target
const ZOOM_MIN := 0.35
const ZOOM_MAX := 2.6
const ZOOM_STEP := 0.88
var zoom := 1.0
## Interiors and walk-in buildings keep the camera close (metres); INF elsewhere.
var max_distance := INF
## Interiors: the camera stays inside this world-space rectangle (x, z, width, depth); empty = no limit.
var bounds := Rect2()
## Inside a walk-in building: its frame {x, z, rot, hw, hd} (RuleTown); the camera stays inside its walls.
var room: Dictionary = {}
var zoom_target := 1.0
## Instant Transfer on the same map: the camera glides from where you left to the new spot (glide()).
const GLIDE := 0.3
const GLIDE_MARGIN := 1.5   # metres above the tallest ground (roofs, rocks) under the glide path
var _glide_left := 0.0
var _glide_from := Vector3.ZERO
var _glide_look := Vector3.ZERO
var _look := Vector3.ZERO

## Impact feel: trauma 0..1 shakes (squared, smooth noise, a little roll) and dies out; a punch pulls the camera in for
## a blink. "Reduce flashes" halves both. Neither moves _pos, so the follow itself stays steady.
const TRAUMA_DECAY := 1.9
const SHAKE_REACH := 0.42   # m at full trauma
const PUNCH_REACH := 0.2    # share of the way to the fighter
var trauma := 0.0
var _punch := 0.0
var _shake_t := 0.0
static var _shake_noise: FastNoiseLite

func shake(amount: float, punch := 0.0) -> void:
	var k := 0.5 if FxScreen.reduced() else 1.0
	trauma = clampf(trauma + maxf(0.0, amount) * k, 0.0, 1.0)
	_punch = maxf(_punch, clampf(punch, 0.0, 1.0) * k)

func _apply_shake(dt: float) -> void:
	if trauma <= 0.0 and _punch <= 0.0: return
	if _shake_noise == null:
		_shake_noise = FastNoiseLite.new(); _shake_noise.frequency = 1.0
	_shake_t += dt
	var tr := trauma * trauma; var n := _shake_t * 26.0
	var at := cam.position.lerp(_look, PUNCH_REACH * _punch)
	at += cam.basis * Vector3(_shake_noise.get_noise_2d(1.0, n), _shake_noise.get_noise_2d(37.0, n), 0.0) * tr * SHAKE_REACH
	at.y = maxf(at.y, _ground(at.x, at.z) + 0.25)
	cam.position = at
	cam.rotate_object_local(Vector3.FORWARD, _shake_noise.get_noise_2d(151.0, n) * tr * 0.07)
	trauma = maxf(0.0, trauma - dt * TRAUMA_DECAY)
	_punch = maxf(0.0, _punch - dt * 5.5)

func _init(camera: Camera3D, z: RefCounted, cfg: Dictionary) -> void:
	cam = camera
	zone = z
	C = cfg
	pitch = float(C.get("pitch", 0.25))
	if Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root.has_node("Settings"):
		zoom = clampf(float(Settings.get_value("cameraZoom")), ZOOM_MIN, ZOOM_MAX)
		zoom_target = zoom

## Wheel steps: negative = closer, positive = further.
func add_zoom(steps: float) -> void:
	if is_finite(steps):
		zoom_target = clampf(zoom_target * pow(ZOOM_STEP, -steps), ZOOM_MIN, ZOOM_MAX)

func add_look(d: Vector2) -> void:
	yaw -= d.x if is_finite(d.x) else 0.0
	pitch = clampf(pitch + (d.y if is_finite(d.y) else 0.0), float(C.minPitch), float(C.maxPitch))

## Starts a GLIDE-second ease from the camera's current spot and aim to wherever update() wants next. No-op before
## the first update (a freshly loaded map keeps its cut) and inside walk-in buildings / interiors (locked framing).
func glide() -> void:
	if _first or not room.is_empty() or bounds.has_area():
		return
	_glide_left = GLIDE
	_glide_from = _pos
	_glide_look = _look

func gliding() -> bool:
	return _glide_left > 0.0

func set_yaw(y: float) -> void:
	if is_finite(y):
		yaw = y

static func _blend(dt: float, rate: float) -> float:
	return 1.0 - exp(-maxf(0.0, dt) * rate)

func _ground(x: float, z: float) -> float:
	var h: float = zone.height_at(x, z)
	return h if is_finite(h) else -1e9

## A giant (body size GIANT or more, 1 = a person) locked on to, or near and ahead: the camera eases back and aims
## higher, so both the player and the giant's head stay in view. Only a lock-on turns the view.
const GIANT := 2.0
const GIANT_BACK := 0.12    # share of the distance added per body size
const GIANT_LIFT := 1.15    # m the aim rises at the giant, per body size
const WATCH_RANGE := 25.0   # an unlocked giant further away fits the normal framing well enough
var _giant := 0.0           # body sizes above a person, eased; 0 in every other fight
var _watch := 0.0           # 0..1, how much an unlocked giant is framed
var _watch_ahead := 0.0     # where it was last seen: metres ahead of the player and above their feet
var _watch_rise := 0.0

## target = interpolated feet; lock_target = an enemy's feet or null; scale = form size; lock_size = the size of the
## enemy locked on to, or of near_foe (the feet of a giant nearby, used only without a lock).
func update(target: Vector3, frame_dt: float, lock_target: Variant = null, scale := 1.0, lock_size := 1.0, near_foe: Variant = null) -> void:
	scale = maxf(1.0, scale) if is_finite(scale) else 1.0
	if scale != _last_scale:
		_first = true
		_last_scale = scale
	zoom = lerpf(zoom, zoom_target, _blend(frame_dt, 12.0))
	var look := Vector3(target.x, target.y + float(C.height) * scale, target.z)
	var distance := float(C.distance) * scale * zoom
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var seen := false
	if not lock_target is Vector3 and near_foe is Vector3 and lock_size >= GIANT:
		var to: Vector3 = (near_foe as Vector3) - target
		var ahead := to.dot(forward)
		var side := absf(to.x * forward.z - to.z * forward.x)
		seen = ahead > 0.0 and side <= ahead + lock_size and Vector2(to.x, to.z).length() <= WATCH_RANGE
		if seen:
			_watch_ahead = ahead
			_watch_rise = to.y
	_giant = lerpf(_giant, lock_size - 1.0 if (lock_target is Vector3 or seen) and lock_size >= GIANT else 0.0, _blend(frame_dt, 4.0))
	if _giant < 0.001: _giant = 0.0
	if lock_target is Vector3:
		var lt: Vector3 = lock_target
		var dx := lt.x - target.x
		var dz := lt.z - target.z
		if Vector2(dx, dz).length() > 0.001:
			var angle := atan2(dx, dz)
			var delta := atan2(sin(angle - yaw), cos(angle - yaw))
			yaw += delta * _blend(frame_dt, float(C.lockTurnRate))
		distance = _foe_distance(Vector2(dx, dz).length(), scale)
		look = _foe_look(look, lt)
		_watch = 1.0 if lock_size >= GIANT else 0.0   # letting go of a giant keeps it framed
	else:
		_watch = lerpf(_watch, 1.0 if seen else 0.0, _blend(frame_dt, 4.0))
		if _watch < 0.001: _watch = 0.0
		if _watch > 0.0:   # framed as if straight ahead, so the view never turns by itself
			var at := target + forward * _watch_ahead + Vector3.UP * _watch_rise
			distance = lerpf(distance, _foe_distance(_watch_ahead, scale), _watch)
			look = look.lerp(_foe_look(look, at), _watch)
	distance = minf(distance, max_distance)
	var cp := cos(pitch)
	var want := Vector3(target.x - sin(yaw) * cp * distance, target.y + float(C.height) * scale + sin(pitch) * distance, target.z - cos(yaw) * cp * distance)
	want.y = maxf(want.y, _ground(want.x, want.z) + float(C.clearance))
	if zone.has_method("ceiling") and is_finite(float(zone.ceiling())):   # interiors: stay under the ceiling
		want.y = minf(want.y, float(zone.ceiling()) + 1.6)
	want = _blocked(look, want)
	if not room.is_empty():
		var r := float(room.rot); var cs := cos(r); var sn := sin(r)
		var dx := want.x - float(room.x); var dz := want.z - float(room.z)
		var lx := clampf(dx * cs - dz * sn, -float(room.hw) + 0.6, float(room.hw) - 0.6)
		var lz := clampf(dx * sn + dz * cs, -float(room.hd) + 0.6, float(room.hd) - 0.6)
		want.x = float(room.x) + lx * cs + lz * sn
		want.z = float(room.z) - lx * sn + lz * cs
		want.y = minf(want.y, float(room.get("ceil", want.y)))
	if bounds.has_area():
		want.x = clampf(want.x, bounds.position.x, bounds.end.x)
		want.z = clampf(want.z, bounds.position.y, bounds.end.y)
	if _glide_left > 0.0:
		_glide_left = maxf(0.0, _glide_left - frame_dt)
		var u := 1.0 - _glide_left / GLIDE
		u = u * u * (3.0 - 2.0 * u)   # ease in / out
		_pos = _glide_from.lerp(want, u)
		look = _glide_look.lerp(look, u)
		var top: float = zone.ground_at(_pos.x, _pos.z) if zone.has_method("ground_at") else _ground(_pos.x, _pos.z)
		# over roofs and rocks on the way; the clamp fades out at both ends, where the normal framing already holds
		_pos.y = maxf(_pos.y, lerpf(_pos.y, top + GLIDE_MARGIN, minf(1.0, sin(u * PI) * 3.0)))
	elif _first:
		_pos = want
		_first = false
	else:
		_pos = _pos.lerp(want, _blend(frame_dt, float(C.followRate)))
	_pos.y = maxf(_pos.y, _ground(_pos.x, _pos.z) + float(C.clearance))
	# the camera's parent sits at the world origin, so local = world (and this works outside the tree)
	cam.position = _pos
	_look = look
	if not _pos.is_equal_approx(look):
		cam.transform = cam.transform.looking_at(look, Vector3.UP)
	_apply_shake(frame_dt)

## Framing of a foe `gap` metres away whose feet are at `foe`: how far back, and where to aim.
func _foe_distance(gap: float, scale: float) -> float:
	var d := minf(float(C.maxLockDistance) * scale, float(C.distance) * scale + gap * float(C.lockDistanceScale)) * zoom
	return maxf(d, d / scale * (1.0 + GIANT_BACK * _giant))   # a giant player already stands far back

func _foe_look(look: Vector3, foe: Vector3) -> Vector3:
	return look.lerp(Vector3(foe.x, foe.y + float(C.lockHeight) + GIANT_LIFT * _giant, foe.z), 0.5)

## Walls between the player and the camera (oriented-box colliders): the camera stops just in front of them, so
## you see your fighter inside a building instead of the outside of its wall.
func _blocked(look: Vector3, want: Vector3) -> Vector3:
	if not zone.has_method("props"):
		return want
	var a := Vector2(look.x, look.z); var b := Vector2(want.x, want.z)
	var seg := b - a
	var length := seg.length()
	if length < 0.01:
		return want
	var mid := (a + b) * 0.5
	var best := 1.0
	for c: Dictionary in zone.props().near(mid.x, mid.y, length * 0.5 + 1.0):
		if not c.has("hw") or float(c.top) < minf(look.y, want.y):
			continue
		var r := float(c.rot); var cs := cos(r); var sn := sin(r)
		var o := a - Vector2(float(c.x), float(c.z))
		var lo := Vector2(o.x * cs - o.y * sn, o.x * sn + o.y * cs)
		var ld := Vector2(seg.x * cs - seg.y * sn, seg.x * sn + seg.y * cs)
		var ex := float(c.hw) + 0.2; var ez := float(c.hd) + 0.2
		var t0 := 0.0; var t1 := 1.0
		var hit := true
		for axis in 2:
			var p := lo.x if axis == 0 else lo.y
			var dd := ld.x if axis == 0 else ld.y
			var e := ex if axis == 0 else ez
			if absf(dd) < 1e-6:
				if absf(p) > e:
					hit = false
					break
				continue
			var ta := (-e - p) / dd; var tb := (e - p) / dd
			t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
			if t0 > t1:
				hit = false
				break
		if hit and t0 > 0.0 and t0 < best:
			best = t0
	if best >= 1.0:
		return want
	var t := maxf(0.08, best - 0.3 / length)
	return look.lerp(want, t)
