class_name Pelt
extends RefCounted
# The fur of a player's Super Saiyar 4 (form_looks "pelt": [root colour, tip colour]): locks modelled on the body itself
# (tools/blender/char_fur.py), skinned to the fighter's skeleton and following BodySculpt, so it bends and bulges with the
# arms and chest. The clothes make room for it: whatever the outfit, its top ends in a high waist under the fur's hem.
# Trousers, sash, boots, gloves and wrist wraps stay. take_off() puts everything back.

const DIR := "res://assets/characters/pelt/"
const HEM := 1.155       # rest height where the top of the clothes ends, hidden under the fur
const WRIST := 0.60      # rest |x| beyond which wrist wraps and gloves stay

static var _mats: Dictionary = {}      # [root, tip] -> [near, far]
static var _meshes: Dictionary = {}    # kind -> mesh (kept: BodySculpt's cache is keyed by instance)
static var _cut: Dictionary = {}       # mesh -> the same without the part under the fur

static func available(f: Fighter) -> bool:
	return f.is_anime() and ResourceLoader.exists(DIR + f.hero_body_kind() + ".res")

static func materials(root: Color, tip: Color) -> Array:
	var key := [root, tip]
	if not _mats.has(key):
		var near := ShaderMaterial.new()
		near.shader = preload("res://characters/shaders/pelt.gdshader")
		near.set_shader_parameter("root", root)
		near.set_shader_parameter("tip", tip)
		var far: ShaderMaterial = near.duplicate()
		var line: ShaderMaterial = Fighter.outline_material().duplicate()
		line.set_shader_parameter("back", 0.012)
		near.next_pass = line
		_mats[key] = [near, far]
	return _mats[key]

## Dresses the fighter in fur; returns what take_off() needs.
static func put_on(f: Fighter, colours: Array) -> Dictionary:
	var kind := f.hero_body_kind()
	var base: ArrayMesh = _meshes.get_or_add(kind, load(DIR + kind + ".res"))
	var skin := Skin.new()
	for b: String in base.get_meta("binds"):
		skin.add_named_bind(b, f.skeleton.get_bone_global_rest(f.skeleton.find_bone(b)).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.name = "Pelt"
	mi.mesh = BodySculpt.sculpted(base, OutfitMesh.below_neck(f.sculpt))
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.lod_bias = OutfitMesh.LOD_BIAS
	var mats := materials(Parts.hx(colours[0]), Parts.hx(colours[1]))
	mi.material_override = mats[0]
	f.skeleton.add_child(mi)
	var was := {"node": mi, "mats": mats, "body": f.body_mesh.mesh, "colors": f.material.get_shader_parameter("colors"), "hidden": []}
	f.body_mesh.mesh = _bare_chest(f)
	if f.garments.is_empty():   # painted clothes: skin from the hem up, and on the arms down to the wrists
		var c: PackedColorArray = (was.colors as PackedColorArray).duplicate()
		for r: int in [BodyRegions.PLATE, BodyRegions.UNDERSHIRT, BodyRegions.SLEEVE, BodyRegions.UPPER_ARM, BodyRegions.FOREARM]:
			c[r] = Color(0, 0, 0, 0)
		f.material.set_shader_parameter("colors", c)
	else:
		was.garment = f.garments[0].mesh
		f.garments[0].mesh = _without(was.garment, func(r: Vector3) -> bool: return r.y > HEM and absf(r.x) < WRIST)
	# pads, collars, capes and emblems worn on the chest and shoulders have nothing left to sit on
	for bone: String in ["DEF-spine.002", "DEF-spine.003", "DEF-upper_arm.L", "DEF-upper_arm.R"]:
		if f._attachments.has(bone):
			for p: Node in f._attachments[bone].get_children():
				if p is MeshInstance3D and (p as MeshInstance3D).visible:
					(p as MeshInstance3D).visible = false
					was.hidden.append(p)
	return was

static func take_off(f: Fighter, was: Dictionary) -> void:
	f.body_mesh.mesh = was.body
	f.material.set_shader_parameter("colors", was.colors)
	if was.has("garment"): f.garments[0].mesh = was.garment
	for p: MeshInstance3D in was.hidden: p.visible = true
	Fighter._drop(was.node)

## The body as dressed below the hem and as it really is above it (loose painted clothes puff the whole torso out).
static func _bare_chest(f: Fighter) -> ArrayMesh:
	var key := [f.body_mesh.mesh, f.undressed]
	if not _cut.has(key):
		var arr := f.body_mesh.mesh.surface_get_arrays(0)
		var plain := f.undressed.surface_get_arrays(0)
		var rest: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in v.size():
			var k := smoothstep(HEM - 0.05, HEM, rest[i * 4 + 1]) * (1.0 - smoothstep(0.60, 0.64, absf(rest[i * 4])))
			if k > 0.0:
				v[i] = v[i].lerp(plain[Mesh.ARRAY_VERTEX][i], k)
				n[i] = n[i].lerp(plain[Mesh.ARRAY_NORMAL][i], k).normalized()
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		var lods := BodySculpt.lods(f.body_mesh.mesh)
		if not f.garments.is_empty():   # OutfitMesh.bare dropped what the jacket covered: bring the chest and arms back
			var worn: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var up := func(r: Vector3) -> bool: return r.y > HEM - 0.03
			arr[Mesh.ARRAY_INDEX] = worn + _pick(plain[Mesh.ARRAY_INDEX], rest, up, worn)
			var all := {}
			var full := BodySculpt.lods(f.undressed)
			for e: float in lods: all[e] = lods[e] + _pick(full.get(e, PackedInt32Array()), rest, up, lods[e])
			lods = all
		_cut[key] = _rebuilt(f.body_mesh.mesh, arr, lods)
	return _cut[key]

## A skinned mesh without the triangles whose corners all lie where `gone` says (rest position).
static func _without(mesh: ArrayMesh, gone: Callable) -> ArrayMesh:
	if not _cut.has(mesh):
		var arr := mesh.surface_get_arrays(0)
		var rest: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var stays := func(r: Vector3) -> bool: return not gone.call(r)
		arr[Mesh.ARRAY_INDEX] = _pick(arr[Mesh.ARRAY_INDEX], rest, stays)
		var lods := {}
		for e: float in BodySculpt.lods(mesh): lods[e] = _pick(BodySculpt.lods(mesh)[e], rest, stays)
		_cut[mesh] = _rebuilt(mesh, arr, lods)
	return _cut[mesh]

## Triangles with a corner that `keep` accepts, leaving out the ones already in `have`.
static func _pick(idx: PackedInt32Array, rest: PackedFloat32Array, keep: Callable, have := PackedInt32Array()) -> PackedInt32Array:
	var seen := {}
	for t in range(0, have.size(), 3): seen[Vector3i(have[t], have[t + 1], have[t + 2])] = true
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if seen.has(Vector3i(idx[t], idx[t + 1], idx[t + 2])): continue
		for k in 3:
			var i := idx[t + k] * 4
			if keep.call(Vector3(rest[i], rest[i + 1], rest[i + 2])):
				out.append_array([idx[t], idx[t + 1], idx[t + 2]])
				break
	return out

static func _rebuilt(from: ArrayMesh, arr: Array, lods: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, from.surface_get_format(0) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	for k: StringName in from.get_meta_list(): out.set_meta(k, from.get_meta(k))
	out.set_meta("lods", lods)
	return out
