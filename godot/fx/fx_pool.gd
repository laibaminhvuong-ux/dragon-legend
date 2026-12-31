class_name FxPool
extends Node3D
# Shared pool for every short combat effect: one ring-buffer MultiMesh of hand-drawn sprites (one draw call, flown by its
# vertex shader: the CPU only writes a sprite when it is born), a few ground-crack decals and a few lights. The oldest
# is overwritten when a pool is full, so nothing is created or freed during a fight. Presentation only.
# Get it with FxPool.of(node) (null outside the tree); it lives under the tree root and survives world changes.

const SHADER := preload("res://fx/shaders/fx_sprite.gdshader")
const SHEET := preload("res://assets/fx/fx_sprites.png")
const CRACK := preload("res://assets/fx/fx_crack.png")
# first cell of each drawing in the sheet (8 per row)
const PUFF := 0
const PUFF_B := 8
const STAR := 16
const STAR_B := 20
const WISP := 24
const ROCK := 32
const STREAK := 40
const BOLT := 44
const RING := 48
const ROLL := 56
enum Mode { FACE, STRETCH, PLANE }

const SPRITES := {"low": 192, "medium": 512, "high": 768}
const DENSITY := {"low": 0.4, "medium": 0.8, "high": 1.0}   # share of the optional sprites that are drawn
const CRACKS := 6
const CRACK_HOLD := 3.0
const CRACK_FADE := 2.0
const LIGHTS := 3
static var current: FxPool

var now := 0.0
var paused := false
var quality := "medium"
var density := 0.8
var dust := Color(0.80, 0.72, 0.58)      # colour of the ground kicked up here (CombatView sets it per world)
var ground := Callable()                 # (x, z) -> height of the ground, set by CombatView
var born := 0                            # sprites ever written (tests, bench)
var _mm: MultiMesh
var _mat: ShaderMaterial
var _node: MultiMeshInstance3D
var _next := 0
var _until := 0.0
var _cracks: Array[Decal] = []
var _crack_age: PackedFloat32Array = []
var _crack_next := 0
var _lights: Array[OmniLight3D] = []
var _light_state: Array[Vector3] = []    # age, life, energy
var _light_next := 0

static func of(n: Node) -> FxPool:
	if n == null or not n.is_inside_tree():
		return null
	if not is_instance_valid(current):
		current = FxPool.new()
		current.name = "FxPool"
		current.setup(str(Settings.get_value("quality")) if n.get_tree().root.has_node("Settings") else "medium")
		n.get_tree().root.add_child.call_deferred(current)
	return current

func setup(tier: String) -> void:
	quality = tier if SPRITES.has(tier) else "medium"
	density = DENSITY[quality]
	if _mm == null:
		_mat = ShaderMaterial.new(); _mat.shader = SHADER
		_mat.set_shader_parameter("sheet", SHEET)
		_mat.render_priority = 2
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.use_colors = true; _mm.use_custom_data = true
		_mm.mesh = q
		_node = MultiMeshInstance3D.new()
		_node.name = "Sprites"
		_node.multimesh = _mm; _node.material_override = _mat
		_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_node.custom_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)   # the shader moves them: never culled by launch spot
		_node.visible = false
		add_child(_node)
	if _mm.instance_count != int(SPRITES[quality]):
		_mm.instance_count = int(SPRITES[quality])
		_next = 0; _until = 0.0
		for i in _mm.instance_count: _mm.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3(0, 0, -1000), Vector3(0.001, 0, 0), Vector3.ZERO))

func _exit_tree() -> void:
	if current == self: current = null

func _process(dt: float) -> void:
	if paused: return
	now += dt
	_node.visible = now < _until
	if _node.visible: _mat.set_shader_parameter("now", now)
	for i in _cracks.size():
		if not _cracks[i].visible: continue
		_crack_age[i] += dt
		_cracks[i].modulate.a = clampf(1.0 - (_crack_age[i] - CRACK_HOLD) / CRACK_FADE, 0.0, 1.0)
		_cracks[i].visible = _crack_age[i] < CRACK_HOLD + CRACK_FADE
	for i in _lights.size():
		if not _lights[i].visible: continue
		_light_state[i].x += dt
		var k := _light_state[i].x / _light_state[i].y
		_lights[i].visible = k < 1.0
		_lights[i].light_energy = _light_state[i].z * (1.0 - k) * (1.0 - k)

## How many of `n` optional sprites this quality draws (at least one).
func some(n: int) -> int:
	return maxi(1, roundi(n * density))

## One sprite. frames > 1 plays that many cells over its life. heat 0 = matter (smoke, rock), > 0 = energy.
func sprite(cell: int, frames: int, pos: Vector3, vel: Vector3, size0: float, size1: float, life: float, color: Color,
		heat := 1.0, mode := Mode.FACE, rot := 0.0, gravity := 0.0, drag := 0.0, delay := 0.0, spin := false) -> void:
	if _mm == null or not pos.is_finite() or not vel.is_finite(): return
	var i := _next
	_next = (_next + 1) % _mm.instance_count
	born += 1
	_until = maxf(_until, now + delay + life)
	_mm.set_instance_transform(i, Transform3D(vel, Vector3(size0, size1, now + delay), Vector3(life, gravity, drag), pos))
	_mm.set_instance_color(i, color.srgb_to_linear())
	_mm.set_instance_custom_data(i, Color(float(cell + (64 * frames if frames > 1 else 0)), rot, float(mode) + (4.0 if spin else 0.0), heat))

## The game's Ki colours are pale; painted energy needs a saturated rim next to its white core.
static func vivid(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.5), c.v, c.a) if c.s > 0.06 else c

static func around(spread := 1.0) -> Vector3:   # a random direction
	var v := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.UP

## Height of the ground under `pos`, or NAN when no world told us.
func ground_y(pos: Vector3) -> float:
	return float(ground.call(pos.x, pos.z)) if ground.is_valid() else NAN

func near_ground(pos: Vector3, reach := 1.0) -> bool:
	var y := ground_y(pos)
	return is_finite(y) and pos.y - y < reach

func light(pos: Vector3, color: Color, energy: float, reach: float, secs: float) -> void:
	if quality == "low": return
	if _lights.is_empty():
		for i in LIGHTS:
			var l := OmniLight3D.new(); l.shadow_enabled = false; l.visible = false; l.light_specular = 0.2
			add_child(l); _lights.append(l); _light_state.append(Vector3.ZERO)
	var l := _lights[_light_next]
	l.position = pos; l.light_color = color; l.omni_range = reach; l.light_energy = energy; l.visible = true
	_light_state[_light_next] = Vector3(0, maxf(0.05, secs), energy * (0.45 if FxScreen.reduced() else 1.0))
	_light_next = (_light_next + 1) % LIGHTS

## A cracked patch of ground that fades out; at most CRACKS at a time. No-op away from the ground and on Low.
func crack(pos: Vector3, size: float) -> void:
	if quality == "low" or not near_ground(pos, 2.5): return
	if _cracks.size() < CRACKS:
		var d := Decal.new()
		d.texture_albedo = CRACK
		d.upper_fade = 0.05; d.lower_fade = 0.2; d.normal_fade = 0.35
		d.distance_fade_enabled = true; d.distance_fade_begin = 50.0; d.distance_fade_length = 15.0
		add_child(d); _cracks.append(d); _crack_age.append(0.0)
		_crack_next = _cracks.size() - 1
	var c := _cracks[_crack_next]
	c.size = Vector3(size, 1.0, size)
	# laid on the slope and mostly below the surface, so it marks the ground and not the grass or the fighters' legs
	var up := Vector3(ground_y(pos - Vector3.RIGHT) - ground_y(pos + Vector3.RIGHT), 2.0, ground_y(pos - Vector3.BACK) - ground_y(pos + Vector3.BACK)).normalized()
	c.basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, randf() * TAU)
	c.position = Vector3(pos.x, ground_y(pos), pos.z) - up * 0.4
	c.modulate = Color.WHITE; c.visible = true
	_crack_age[_crack_next] = 0.0
	_crack_next = (_crack_next + 1) % (CRACKS if _cracks.size() == CRACKS else _cracks.size() + 1)
	if _crack_next >= _cracks.size(): _crack_next = 0

# ------------------------------------------------------------------------------------------------ building blocks
func streaks(pos: Vector3, n: int, speed: float, size: float, life: float, color: Color, dir := Vector3.ZERO, spread := 1.0, delay := 0.0) -> void:
	for i in some(n):
		var v := (dir + around() * spread).normalized() * speed * randf_range(0.55, 1.2)
		sprite(STREAK + randi() % 4, 1, pos + v.normalized() * size * 0.35, v, size * randf_range(0.7, 1.2), size * 0.35, life * randf_range(0.7, 1.15), color, 1.0, Mode.STRETCH, 0.0, 0.0, 5.0, delay)

func rocks(pos: Vector3, n: int, speed: float, size: float, color: Color, delay := 0.0) -> void:
	for i in some(n):
		var a := randf() * TAU
		var v := Vector3(cos(a) * 0.7, randf_range(0.7, 1.7), sin(a) * 0.7) * speed * randf_range(0.6, 1.1)
		var s := size * randf_range(0.35, 1.0)
		sprite(ROCK + randi() % 8, 1, pos, v, s, s * 0.8, randf_range(0.6, 0.95), color, 0.0, Mode.FACE, randf() * TAU, -15.0, 0.3, delay, true)

func smoke(pos: Vector3, n: int, spread: float, size: float, life: float, color: Color, delay := 0.0, rise := 0.5) -> void:
	for i in some(n):
		var d := around()
		sprite((PUFF if i % 2 == 0 else PUFF_B), 8, pos + d * spread * 0.35, d * spread * 1.6 + Vector3.UP * rise, size * randf_range(0.45, 0.65),
			size * randf_range(0.85, 1.25), life * randf_range(0.8, 1.2), color, 0.0, Mode.FACE, randf_range(-0.4, 0.4), 0.0, 3.0, delay + randf() * 0.06)

func ring(pos: Vector3, normal: Vector3, size0: float, size1: float, life: float, color: Color, delay := 0.0, heat := 1.0) -> void:
	sprite(RING, 8, pos, normal if normal.length_squared() > 0.0001 else Vector3.UP, size0, size1, life, color, heat, Mode.PLANE, randf() * TAU, 0.0, 0.0, delay)

## Dust rolling outward over the ground in a ring.
func dust_ring(pos: Vector3, radius: float, size: float, n := 9, delay := 0.0) -> void:
	var c := some(n)
	for i in c:
		var a := (float(i) + randf_range(-0.3, 0.3)) / c * TAU
		var d := Vector3(cos(a), 0, sin(a))
		sprite(ROLL if i % 3 != 0 else PUFF, 8, pos + d * radius * 0.35 + Vector3.UP * size * 0.32, d * radius * 2.6 + Vector3.UP * 0.25, size * 0.6, size * randf_range(1.0, 1.4),
			randf_range(0.55, 0.8), dust, 0.0, Mode.FACE, 0.0, 0.0, 3.2, delay + randf() * 0.04)

func star(pos: Vector3, size: float, life: float, color: Color, delay := 0.0) -> void:
	var open := 1 if size > 2.0 else 0   # the big ones start open: a drawn burst, not a white blob
	if open == 1 and FxScreen.reduced(): size *= 0.55
	sprite((STAR if randf() < 0.5 else STAR_B) + open, 4 - open, pos, Vector3.ZERO, size * 0.75, size, life, color, 1.0, Mode.FACE, randf() * TAU, 0.0, 0.0, delay)

# ---------------------------------------------------------------------------------------------------- compositions
## A blow landing. weight 0..1 from the damage; `hold` = hitstop: the star hangs for it, matter flies when it ends.
func hit(pos: Vector3, dir: Vector3, color: Color, weight: float, finisher := false, hold := 0.0) -> void:
	var w := clampf(weight, 0.0, 1.0)
	var warm := color.lerp(Color(1.0, 0.78, 0.25), 0.35)
	var s := 0.9 + w * 0.6
	if finisher: s = 2.5
	star(pos, s, 0.15 + hold + (0.05 if finisher else 0.0), warm)
	streaks(pos, 5 if not finisher else 12, 9.0 + 7.0 * w, 0.7 + 0.5 * w + (0.7 if finisher else 0.0), 0.2, warm, dir, 0.9, hold * 0.5)
	smoke(pos - dir * 0.1, 2 if not finisher else 5, 0.5 if not finisher else 1.2, 0.45 if not finisher else 0.95, 0.42, Color(0.96, 0.94, 0.9), hold)
	if finisher:
		ring(pos, dir, 0.7, 4.4, 0.32, warm, hold)
		ring(pos + dir * 0.5, dir, 0.4, 2.6, 0.28, Color(1, 1, 1), hold + 0.05)
		light(pos, warm, 4.0, 7.0, 0.25)

func guard(pos: Vector3, dir: Vector3, hold := 0.0) -> void:
	var c := Color(0.55, 0.85, 1.0)
	ring(pos - dir * 0.25, dir, 0.5, 1.7, 0.24, c)
	streaks(pos - dir * 0.25, 6, 8.0, 0.55, 0.18, Color(1.0, 0.9, 0.6), -dir, 1.1, hold)

## A body driven into the ground, or a heavy landing.
func slam(pos: Vector3, power := 1.0, delay := 0.0) -> void:
	if not near_ground(pos, 2.5): return
	var g := Vector3(pos.x, ground_y(pos) + 0.06, pos.z)
	dust_ring(g, 1.6 * power, 0.95 * power, 11, delay)
	rocks(g, 8, 5.5 * sqrt(power), 0.24 * power, dust.darkened(0.25), delay)
	ring(g, Vector3.UP, 0.8 * power, 5.0 * power, 0.35, dust.lightened(0.5), delay)
	if delay <= 0.0: crack(g, 3.4 * power)

## Energy going off: hot billows, a drawn star, shock rings, smoke, rubble when it is near the ground.
func explosion(pos: Vector3, r: float, color: Color, delay := 0.0) -> void:
	star(pos, r * 3.6, 0.2, color, delay)
	for i in some(6):
		var d := around()
		sprite(PUFF if i % 2 == 0 else PUFF_B, 8, pos + d * r * 0.25, d * r * 2.6, r * 0.9, r * randf_range(1.3, 1.9), randf_range(0.34, 0.5), color, 1.0, Mode.FACE, randf() * TAU, 0.0, 3.5, delay)
	ring(pos, Vector3.UP, r * 0.8, r * 5.6, 0.42, color, delay)
	ring(pos, around(), r * 0.6, r * 4.2, 0.34, color.lightened(0.5), delay + 0.04)
	streaks(pos, 12, 9.0 + r * 5.0, 0.8 + r * 0.7, 0.3, color, Vector3.ZERO, 1.0, delay)
	smoke(pos, 7, r * 1.1, r * 1.5, 0.95, dust.lerp(Color(0.55, 0.52, 0.56), 0.45), delay + 0.12, 1.4)
	if near_ground(pos, r + 1.0):
		var g := Vector3(pos.x, ground_y(pos) + 0.06, pos.z)
		dust_ring(g, 1.6 * r, 1.2 * r, 9, delay + 0.05)
		rocks(g, 9, 6.0 + r * 1.5, 0.22 + 0.1 * r, dust.darkened(0.3), delay)
		if delay <= 0.0: crack(g, 4.2 * r)
	if delay <= 0.0: light(pos, color, 5.0, 5.0 + r * 4.0, 0.4)

func dash(pos: Vector3, dir: Vector3, color: Color) -> void:   # pos: the feet
	var mid := pos + Vector3.UP * 0.95
	ring(mid - dir * 0.3, dir, 0.5, 2.5, 0.28, color.lightened(0.3))
	for i in some(9):
		var off := Vector3(randf_range(-0.55, 0.55), randf_range(-0.8, 0.9), randf_range(-0.55, 0.55))
		sprite(STREAK + i % 4, 1, mid + off - dir * 0.4, dir * randf_range(5.0, 11.0), 1.9, 0.8, randf_range(0.18, 0.3), Color(0.92, 0.97, 1.0) if i % 3 else color, 1.0, Mode.STRETCH, 0.0, 0.0, 3.0, randf() * 0.08)
	if near_ground(pos, 0.6):
		for i in some(5):
			sprite(ROLL, 8, pos + Vector3.UP * 0.25, -dir * randf_range(1.5, 4.0) + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), 0.4, randf_range(0.7, 1.0), randf_range(0.4, 0.6), dust, 0.0, Mode.FACE, 0.0, 0.0, 3.0, i * 0.02)

func take_off(pos: Vector3, color: Color) -> void:
	dust_ring(pos, 1.4, 0.8, 10)
	ring(pos + Vector3.UP * 0.1, Vector3.UP, 0.6, 4.0, 0.36, color.lightened(0.4))
	for i in some(8):
		var a := randf() * TAU
		sprite(STREAK + i % 4, 1, pos + Vector3(cos(a) * 0.5, randf() * 0.8, sin(a) * 0.5), Vector3.UP * randf_range(6.0, 11.0), 1.7, 0.6, 0.28, Color.WHITE if i % 2 else color, 1.0, Mode.STRETCH, 0.0, 0.0, 2.0, randf() * 0.08)

func land(pos: Vector3, power: float) -> void:
	dust_ring(pos, 0.7 + power * 0.7, 0.6 + power * 0.5, 7)
	if power > 0.8: rocks(pos, 4, 3.0, 0.14, dust.darkened(0.25))

## Vanishing (or appearing): the body leaves as thin drawn slices.
func vanish(pos: Vector3, color: Color) -> void:
	for i in some(10):
		var h := float(i) / 10.0 * 1.9
		var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		sprite(STREAK + i % 4, 1, pos + Vector3.UP * h, side * randf_range(1.5, 4.0), 1.1, 0.2, randf_range(0.16, 0.28), Color.WHITE if i % 2 else color, 1.0, Mode.STRETCH, 0.0, 0.0, 6.0, h * 0.03)
	ring(pos + Vector3.UP, Vector3.UP, 1.4, 0.3, 0.22, color)

## Transforming: light is sucked in, then it breaks out in a flash, two shockwaves, lightning and lifted rock.
func transform_burst(pos: Vector3, color: Color, size := 1.0) -> void:
	size = minf(size, 1.7)   # a giant form's burst would otherwise fill the screen
	var mid := pos + Vector3.UP * 1.0 * size
	gather(mid, 1.9 * size, 14, color, 0.16)
	var t := 0.14
	star(mid, 4.0 * size, 0.2, color, t)
	ring(pos + Vector3.UP * 0.12, Vector3.UP, 0.8 * size, 8.5 * size, 0.5, color, t)
	ring(mid, Vector3.UP, 0.8 * size, 5.0 * size, 0.36, Color.WHITE, t + 0.05)
	streaks(mid, 16, 15.0, 1.6 * size, 0.32, color, Vector3.UP * 0.4, 1.0, t)
	for i in some(4): sprite(BOLT + i, 1, mid + around() * 0.6 * size, Vector3.ZERO, 1.6 * size, 2.0 * size, 0.12, color.lightened(0.4), 1.0, Mode.FACE, randf() * TAU, 0.0, 0.0, t + i * 0.05)
	if near_ground(pos, 1.2):
		dust_ring(pos, 2.1 * size, 0.75 * size, 12, t)
		pebbles(pos, 10, 1.3 * size, t)
		crack(pos, 3.6 * size)
	light(mid, color, 5.0, 9.0 * size, 0.6)

## Lines of light drawn into a point (charging).
func gather(pos: Vector3, reach: float, n: int, color: Color, secs := 0.3) -> void:
	for i in some(n):
		var d := around()
		var life := secs * randf_range(0.7, 1.1)
		sprite(STREAK + i % 4, 1, pos + d * reach, -d * reach / life * 0.92, 0.55 * reach * 0.7, 0.12, life, color if i % 3 else Color.WHITE, 1.0, Mode.STRETCH, 0.0, 0.0, 0.0, randf() * 0.08)

func pebbles(pos: Vector3, n: int, reach: float, delay := 0.0) -> void:   # small stones lifting off the ground
	for i in some(n):
		var a := randf() * TAU; var q := sqrt(randf()) * reach
		var s := randf_range(0.05, 0.13)
		sprite(ROCK + randi() % 8, 1, pos + Vector3(cos(a) * q, 0.04, sin(a) * q), Vector3.UP * randf_range(0.5, 1.5), s, s, randf_range(0.7, 1.3), dust.darkened(0.3), 0.0, Mode.FACE, randf() * TAU, 0.7, 0.0, delay + randf() * 0.3, true)

func wisp(pos: Vector3, size: float, color: Color, rise := 2.2) -> void:   # a lick of flame leaving the aura
	sprite(WISP, 8, pos, Vector3.UP * rise * randf_range(0.8, 1.3), size, size * 1.25, randf_range(0.45, 0.65), color, 0.8, Mode.FACE, randf_range(-0.12, 0.12), 0.0, 0.4)
