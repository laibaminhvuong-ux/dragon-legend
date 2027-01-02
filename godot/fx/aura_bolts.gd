class_name AuraBolts
extends MeshInstance3D
# Lightning that runs round a transformed fighter all the time (form_looks aura.bolts = how many at once). Each bolt is a
# short jagged ribbon that winds along a chain of bones (hand to hand over the shoulders, foot to head), so it stays on the
# body in every pose: running, flying, fighting. Drawn on "twos" like cel animation, a new drawing STEPS times a second,
# with a white core, a coloured band and a dark edge (shaders/bolt_ink.gdshader), so it reads against a bright sky too.
# "Reduce flashes and camera shake": half as many, drawn slowly, pale and without forks.

const INK := preload("res://fx/shaders/bolt_ink.gdshader")
const STEPS := 14.0
const CALM_STEPS := 4.0
const SPACING := 0.14    # m between two kinks
const RANGE := 70.0       # m from the camera
## [bone, distance of the bolt from the bone]
const ARMS := [["hand.L", 0.13], ["forearm.L", 0.16], ["upper_arm.L", 0.20], ["spine.003", 0.30], ["upper_arm.R", 0.20], ["forearm.R", 0.16], ["hand.R", 0.13]]
const SIDE := [["foot.%s", 0.17], ["shin.%s", 0.18], ["thigh.%s", 0.22], ["hips", 0.28], ["spine.002", 0.30], ["spine.003", 0.30], ["neck", 0.24], ["head", 0.24]]

static var _mats: Dictionary = {}   # colour -> material
var count := 6
var calm := false
var bolts: Array = []    # [chain, position of its head along the chain (m), length, winding phase, direction]
var _skeleton: Skeleton3D
var _chains: Array = []  # per chain: [[bone index, radius], ...]
var _clock := 0.0
var _rng := RandomNumberGenerator.new()

static func create(f: Fighter, n: int, colour: Color) -> AuraBolts:
	var b := AuraBolts.new()
	b.name = "Bolts"
	b.count = n
	b._skeleton = f.skeleton
	for c: Array in [ARMS, SIDE.map(func(p: Array) -> Array: return [p[0].replace("%s", "L"), p[1]]), SIDE.map(func(p: Array) -> Array: return [p[0].replace("%s", "R"), p[1]])]:
		b._chains.append(c.map(func(p: Array) -> Array: return [f.skeleton.find_bone("DEF-" + str(p[0])), p[1]]))
	b.mesh = ImmediateMesh.new()
	if not _mats.has(colour):
		var m := ShaderMaterial.new(); m.shader = INK
		m.set_shader_parameter("tint", colour)
		_mats[colour] = m
	b.material_override = _mats[colour]
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.extra_cull_margin = 2.0
	b.sorting_offset = 2.0   # over the flame in front of the body
	b.visibility_range_end = RANGE
	for i in n: b.bolts.append(b._new_bolt(true))
	return b

func _new_bolt(anywhere := false) -> Array:
	return [_rng.randi() % _chains.size(), _rng.randf_range(0.3, 1.6) if anywhere else 0.1, _rng.randf_range(0.8, 1.3), _rng.randf() * TAU, 1.0 if _rng.randf() < 0.5 else -1.0]

func update(dt: float) -> void:
	_clock -= dt
	if _clock > 0.0: return
	calm = FxScreen.reduced()
	_clock = maxf(_clock, -0.05) + 1.0 / (CALM_STEPS if calm else STEPS)
	set_instance_shader_parameter("strength", 0.55 if calm else 1.0)
	_draw()

func _draw() -> void:
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	var to_me := transform.affine_inverse()   # skeleton space -> here
	var n: Node = get_parent()
	while n != null and not n is Fighter: to_me = to_me * (n as Node3D).transform.affine_inverse(); n = n.get_parent()
	var up := Transform3D.IDENTITY
	n = _skeleton
	while n != null and not n is Fighter: up = (n as Node3D).transform * up; n = n.get_parent()
	to_me = to_me * up
	var lines: Array = []
	for c: Array in _chains: lines.append(_line(c, to_me))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (ceili(count * 0.5) if calm else count):
		var b: Array = bolts[i]
		var line: Array = lines[b[0]]
		b[1] += _rng.randf_range(0.10, 0.16) if calm else _rng.randf_range(0.16, 0.30)
		if b[1] - b[2] > float(line[-1][3]):
			b = _new_bolt(); bolts[i] = b
			line = lines[b[0]]
		_bolt(im, line, b)
	im.surface_end()

## The chain as points [position, radius, side axis, distance from the start]; the side axis is carried along without twisting.
func _line(chain: Array, to_me: Transform3D) -> Array:
	var out: Array = []
	var side := Vector3.ZERO
	var s := 0.0
	for i in chain.size():
		var p: Vector3 = to_me * _skeleton.get_bone_global_pose(chain[i][0]).origin
		if i > 0:
			var d: Vector3 = p - out[-1][0]
			s += d.length()
			d = d.normalized()
			side = (Vector3.BACK if side == Vector3.ZERO else side)
			side = (side - d * side.dot(d)).normalized()
			if side == Vector3.ZERO: side = d.cross(Vector3.UP).normalized()
			if i == 1: out[0][2] = side
		out.append([p, chain[i][1], side, s])
	return out

func _at(line: Array, s: float, angle: float, push: float) -> Vector3:
	var k := 1
	while k < line.size() - 1 and float(line[k][3]) < s: k += 1
	var a: Array = line[k - 1]
	var b: Array = line[k]
	var t := clampf((s - float(a[3])) / maxf(0.001, float(b[3]) - float(a[3])), 0.0, 1.0)
	var d: Vector3 = ((b[0] as Vector3) - (a[0] as Vector3)).normalized()
	var u: Vector3 = (a[2] as Vector3).lerp(b[2], t)
	u = (u - d * u.dot(d)).normalized()
	return (a[0] as Vector3).lerp(b[0], t) + (u * cos(angle) + d.cross(u) * sin(angle)) * (lerpf(a[1], b[1], t) + push)

func _bolt(im: ImmediateMesh, line: Array, b: Array) -> void:
	var from := maxf(0.0, b[1] - b[2])
	var to := minf(b[1], float(line[-1][3]) + 0.12)
	var n := maxi(2, int((to - from) / SPACING))
	var pts := PackedVector3Array()
	for i in n + 1:
		var s := lerpf(from, to, float(i) / n)
		var kink := (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(0.25, 1.0)   # left, right, left: a zigzag, never a curve
		pts.append(_at(line, s + kink * 0.02, b[3] + b[4] * s * 7.5 + kink * 0.42, _rng.randf_range(-0.03, 0.13)))
	_ribbon(im, pts, 1.0)
	if calm or n < 4: return
	var at := _rng.randi_range(1, n - 2)   # a fork, jumping off the body
	var s := lerpf(from, to, float(at) / n)
	var away := (pts[at] - _at(line, s, b[3] + b[4] * s * 7.5, -0.2)).normalized()
	var run := (pts[at + 1] - pts[at]).normalized()
	_ribbon(im, PackedVector3Array([pts[at], pts[at] + away * 0.15 + run * 0.08, pts[at] + away * 0.17 + run * 0.24, pts[at] + away * 0.38 + run * 0.30]), 0.75)

## A camera-facing ribbon with joined corners, pointed at both ends (NORMAL = the line's direction, UV = side, width).
func _ribbon(im: ImmediateMesh, pts: PackedVector3Array, width: float) -> void:
	var n := pts.size() - 1
	var dirs := PackedVector3Array()
	for i in n + 1:
		dirs.append((pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized())
	for i in n:
		for k: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i, -1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			var t := float(k[0]) / n
			im.surface_set_normal(dirs[k[0]])
			im.surface_set_uv(Vector2(k[1], width * (0.12 + 0.88 * pow(sin(PI * clampf(t, 0.0, 1.0)), 0.6))))
			im.surface_add_vertex(pts[k[0]])
