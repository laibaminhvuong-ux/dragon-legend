class_name ApeBody
extends RefCounted
# The Great Ape's body: its own Skeleton3D and one skinned mesh sculpted in Blender (tools/blender/char_ape.py, baked by
# tools_bake_outfits.gd --ape), our own design: a thick-necked mountain ape with a swept mane and crest, jutting tusks,
# amber eyes and painted ridges beside the nose. Cel shaded and ink outlined like the fighters; both forms share the
# mesh and differ in colour. Built at human size (feet at the origin, facing +Z); the fighter scales it up with the form.
# Bone rests have identity rotations, so clips rotate bones about the model axes (x pitches a limb, z swings it out).

# name, parent, model-space position
const BONES := [
	["hips", "", Vector3(0, 0.80, 0)], ["spine1", "hips", Vector3(0, 0.98, -0.02)], ["spine2", "spine1", Vector3(0, 1.16, -0.06)],
	["chest", "spine2", Vector3(0, 1.36, -0.05)], ["neck", "chest", Vector3(0, 1.58, 0.06)], ["head", "neck", Vector3(0, 1.72, 0.18)],
	["jaw", "head", Vector3(0, 1.62, 0.30)],
	["shoulder.L", "chest", Vector3(0.20, 1.50, -0.02)], ["arm.L", "shoulder.L", Vector3(0.46, 1.47, -0.02)],
	["forearm.L", "arm.L", Vector3(0.55, 1.06, 0.03)], ["hand.L", "forearm.L", Vector3(0.58, 0.66, 0.08)],
	["shoulder.R", "chest", Vector3(-0.20, 1.50, -0.02)], ["arm.R", "shoulder.R", Vector3(-0.46, 1.47, -0.02)],
	["forearm.R", "arm.R", Vector3(-0.55, 1.06, 0.03)], ["hand.R", "forearm.R", Vector3(-0.58, 0.66, 0.08)],
	["thigh.L", "hips", Vector3(0.21, 0.76, 0.0)], ["shin.L", "thigh.L", Vector3(0.23, 0.42, 0.07)], ["foot.L", "shin.L", Vector3(0.23, 0.09, 0.0)],
	["thigh.R", "hips", Vector3(-0.21, 0.76, 0.0)], ["shin.R", "thigh.R", Vector3(-0.23, 0.42, 0.07)], ["foot.R", "shin.R", Vector3(-0.23, 0.09, 0.0)],
	["tail1", "hips", Vector3(0, 0.82, -0.24)], ["tail2", "tail1", Vector3(0.05, 0.70, -0.52)], ["tail3", "tail2", Vector3(0.22, 0.78, -0.80)],
	["tail4", "tail3", Vector3(0.35, 1.05, -0.86)], ["tail_end", "tail4", Vector3(0.34, 1.30, -0.78)],
]

const MESH := "res://assets/characters/ape/great_ape.res"
const SHADER := preload("res://characters/shaders/ape.gdshader")
const LOOKS := {
	false: {"fur": Color(0.40, 0.25, 0.18), "mane": Color(0.24, 0.17, 0.20), "bare": Color(0.60, 0.43, 0.33), "marks": Color(0.10, 0.42, 0.46),
		"eye": Color(1.0, 0.62, 0.08), "eye_glow": 0.7, "glow": 0.0},
	true: {"fur": Color(0.80, 0.50, 0.10), "mane": Color(0.97, 0.78, 0.30), "bare": Color(0.62, 0.40, 0.24), "marks": Color(0.62, 0.12, 0.10),
		"eye": Color(1.0, 0.20, 0.10), "eye_glow": 1.2, "glow": 0.10},
}

static var _mats: Dictionary = {}   # golden -> ShaderMaterial, kept so transforming again is instant
static var _mesh: ArrayMesh

static func pos(name: String) -> Vector3:
	for b: Array in BONES:
		if b[0] == name:
			return b[2]
	return Vector3.ZERO

## {"root": Node3D, "skeleton": Skeleton3D, "mesh": MeshInstance3D, "fur": Color}
static func build(golden: bool) -> Dictionary:
	var root := Node3D.new()
	root.name = "ApeRig"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	root.add_child(sk)
	for b: Array in BONES:
		sk.add_bone(b[0])
	for b: Array in BONES:
		var i := sk.find_bone(b[0])
		var parent := sk.find_bone(b[1]) if b[1] != "" else -1
		sk.set_bone_parent(i, parent)
		var local: Vector3 = b[2] - (pos(b[1]) if b[1] != "" else Vector3.ZERO)
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, local))
		sk.set_bone_pose_position(i, local)
	if _mesh == null:
		_mesh = load(MESH)
	var mi := MeshInstance3D.new()
	mi.name = "ApeBody"
	mi.mesh = _mesh
	mi.material_override = _material(golden)
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	return {"root": root, "skeleton": sk, "mesh": mi, "fur": LOOKS[golden].fur}

static func _material(golden: bool) -> ShaderMaterial:
	if not _mats.has(golden):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for k: String in LOOKS[golden]:
			m.set_shader_parameter(k, LOOKS[golden][k])
		var line: ShaderMaterial = Fighter.outline_material().duplicate()   # a giant's ink line may grow thicker
		line.set_shader_parameter("max_width", 0.08)
		line.set_shader_parameter("back", 0.06)
		m.next_pass = line
		_mats[golden] = m
	return _mats[golden]
