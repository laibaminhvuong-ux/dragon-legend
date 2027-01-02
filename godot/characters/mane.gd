class_name Mane
extends Skeleton3D
# The rig of long form hair (Hair.MANES: Super Saiyar 3 and 4 of players). Hair is one rigid piece on the head, which would
# push a long mane through the back whenever the head turns or the body leans. A mane is skinned to a short chain instead:
# its root follows the head, its length follows the chest and the lower back, always outside them (and outside a cape), and
# swings up and sideways on springs when the fighter moves. Posed once a frame, after the animation.

const ROOT := Vector3(0, -0.05, -0.15)                       # head space: where the hair leaves the head
const LENGTHS := [0.0, 0.17, 0.34, 0.50]                     # m below ROOT: the joints
const FOLLOW := ["DEF-spine.003", "DEF-spine.003", "DEF-spine.002", "DEF-spine.001"]   # the part of the back each joint lies on
const HEAD_SHARE := [1.0, 0.30, 0.06, 0.0]                   # how much of it still goes with the head
const LIFT := [0.0, 0.5, 0.85, 1.0]
const CAPE_GAP := 0.07

var f: Fighter
var mesh: MeshInstance3D
var _rest: Array[Vector3] = []       # the joints in model space (straight back)
var _bones := PackedInt32Array()
var _push := 0.0                     # how far this body's back (and cape) stands out past the plain one
var _lift := Vector2.ZERO            # springs: backwards, sideways (angle, speed)
var _side := Vector2.ZERO
var _yaw := 0.0
var _has_yaw := false
var _to_model := Transform3D.IDENTITY   # head space -> model space

static var _mats: Array = []
## The cel hair with an ink line between the locks too, not only round them; [near, far].
static func material(near: bool) -> ShaderMaterial:
	if _mats.is_empty():
		var line: ShaderMaterial = Fighter.outline_material().duplicate()
		line.set_shader_parameter("back", 0.010)
		for next: Variant in [line, null]:
			var m := ShaderMaterial.new(); m.shader = Fighter.HAIR_TOON; m.next_pass = next
			_mats.append(m)
	return _mats[0 if near else 1]

## Skin for a mane mesh in head space: joint 0 above ROOT, then along the chain.
static func weights(p: Vector3) -> PackedFloat32Array:
	var d := (ROOT.y - p.y) * smoothstep(-0.07, -0.13, p.z)   # the front locks belong to the head
	var w := PackedFloat32Array([0, 0, 0, 0])
	var i := 0
	while i < 2 and d > LENGTHS[i + 1]: i += 1
	var t := smoothstep(LENGTHS[i], LENGTHS[i + 1], d)
	w[i] = 1.0 - t
	w[i + 1] = t
	return w

## Hangs the mane `mi` (already placed on the head) on its own chain.
static func rig(fighter: Fighter, mi: MeshInstance3D) -> Mane:
	var m := Mane.new()
	m.name = "Mane"
	m.f = fighter
	m.mesh = mi
	var sk := fighter.skeleton
	var head := sk.get_bone_global_rest(sk.find_bone("DEF-head"))
	m._to_model = head * mi.transform
	var skin := Skin.new()
	for i in LENGTHS.size():
		m.add_bone("m%d" % i)
		var at: Vector3 = ROOT + Vector3.DOWN * LENGTHS[i]
		m._rest.append(m._to_model * at)
		m._bones.append(sk.find_bone(FOLLOW[i]))
		skin.add_bind(i, m._to_model)   # the poses below are the movement from there on
	mi.get_parent().remove_child(mi)
	sk.add_child(m)
	m.add_child(mi)
	mi.transform = Transform3D.IDENTITY
	mi.custom_aabb = AABB(Vector3(-1.2, 0.0, -1.4), Vector3(2.4, 2.6, 2.8))
	mi.skeleton = NodePath("..")
	mi.skin = skin
	m._push = m._back()
	sk.skeleton_updated.connect(m._pose)
	m._pose()
	return m

## How far the dressed back stands out behind the line the mane was made for.
func _back() -> float:
	var out := 0.0
	var arrays: Array = [f.body_mesh.mesh]
	for g: MeshInstance3D in f.garments.slice(0, 1): arrays.append(g.mesh)
	for m: Mesh in arrays:
		for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y > 1.05 and v.y < 1.45 and absf(v.x) < 0.16: out = maxf(out, -v.z - 0.155)
	return out + (CAPE_GAP if f.cape != null and f.cape.visible else 0.0)

## Once per Fighter.update: the springs (`speed` m/s over the ground).
func swing(dt: float, speed: float, flying: bool) -> void:
	var t: float = f._t
	var want := minf(0.42, speed * 0.045) + sin(t * (9.0 if speed > 2.0 else 1.7)) * (0.05 if speed > 2.0 else 0.018)
	if flying: want = minf(0.30, want)   # the body already lies in the wind
	if f._charge_time > 0.0: want += 0.34 + 0.06 * sin(t * 17.0)   # a charge blows it up from below
	want += f._wind_lift(0.03, 3.1)
	if f.cape != null and f.cape.visible: want = maxf(want, f._cape_spring.x * 0.9)   # over the cape, which swings up too
	_lift = MotionStyle.spring(_lift.x, _lift.y, maxf(0.0, want), dt, 9.0)
	var turn := 0.0
	if _has_yaw and dt > 0.0: turn = clampf(angle_difference(_yaw, f.rotation.y) / dt, -8.0, 8.0)
	_yaw = f.rotation.y; _has_yaw = true
	_side = MotionStyle.spring(_side.x, _side.y, clampf(turn * 0.05, -0.35, 0.35) + sin(t * 1.3) * 0.015, dt, 7.0)

func _pose() -> void:
	if not is_instance_valid(f) or f.skeleton == null: return
	var sk := f.skeleton
	var h := sk.find_bone("DEF-head")
	var head := sk.get_bone_global_pose(h) * sk.get_bone_global_rest(h).affine_inverse()
	var chest := sk.find_bone("DEF-spine.003")
	var trunk := sk.get_bone_global_pose(chest) * sk.get_bone_global_rest(chest).affine_inverse()
	set_bone_pose(0, head)
	var nape := head * _rest[0]
	var before := nape
	for i in range(1, _rest.size()):
		var back := sk.get_bone_global_pose(_bones[i]) * sk.get_bone_global_rest(_bones[i]).affine_inverse()
		var out := back.basis * Vector3.FORWARD
		var at := (back * _rest[i]).lerp(head * _rest[i], HEAD_SHARE[i]) + out * _push * minf(1.0, i * 0.7)
		var deep := (at - back * _rest[i]).dot(out)   # never closer to the back than it was made
		if deep < 0.0: at -= out * deep
		# swing round the nape: up and away from the back, and to the side
		var ax := trunk.basis.x.normalized()
		at = nape + Basis(ax, maxf(0.0, _lift.x) * LIFT[i]) * (at - nape)
		at += trunk.basis.x * _side.x * LIFT[i] * LENGTHS[i]
		# keep its length
		at = before + (at - before).normalized() * (_rest[i] - _rest[i - 1]).length()
		var along := (at - before).normalized()
		var turn := Quaternion((trunk.basis * (_rest[i] - _rest[i - 1])).normalized(), along)
		set_bone_pose(i, Transform3D(Basis(turn) * trunk.basis.orthonormalized(), at) * Transform3D(Basis.IDENTITY, -_rest[i]))
		before = at
