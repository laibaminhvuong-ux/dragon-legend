class_name OutfitMesh
extends RefCounted
# Outfits as real Blender-made geometry (task GC, 2026-12-30; tools/blender/char_outfits.py, baked by
# tools_bake_outfits.gd): every piece of clothing in one mesh skinned to the fighter's own skeleton. It follows
# BodySculpt like the body does, takes its colours from the outfit parts (creator tint, look.outfitParts), and carries
# LODs. Without the files (or on bodies that have none: teens, the classic mannequin, classic shading) the painted
# outfit is used as before.

const DIR := "res://assets/characters/outfits/"
const IDS := {"Wayfarer": "wayfarer", "RidgeGi": "ridge", "VanguardSuit": "vanguard"}   # outfit id -> file prefix
# Older baked outfits predate show_arm metadata; keep their original sleeve cutoffs (char_outfits.py).
const LEGACY_ARM := {"wayfarer": 0.34, "ridge": 0.15, "vanguard": 0.655}
enum { JACKET, SHIRT, PANTS, BOOTS, SASH, WRAP, LEATHER, TRIM, LINING, SOLE }
const SASH_COLOUR := 0xd8982c
const WRAP_COLOUR := 0xe8dcc0
const LOD_BIAS := 0.4   # clothes switch to their lighter LODs sooner: a crowd costs no more than the painted outfits did
static var dir := DIR   # tests point it elsewhere to check the fallback
static var _mats: Dictionary = {}    # [outfit, palette] -> [near material, far material]
static var _outline: ShaderMaterial
static var _loaded: Dictionary = {}   # file prefix -> outfit mesh, kept so BodySculpt's cache (keyed by instance) stays valid
static var _bare: Dictionary = {}    # body mesh -> the same without the triangles the clothes cover

static func available(f: Fighter) -> bool:
	var id := str(f.look.get("outfit", ""))
	return IDS.has(id) and f.is_anime() and ResourceLoader.exists("%s%s_%s_outfit.res" % [dir, IDS[id], f.hero_body_kind()])

## The palette for the outfit's parts (Outfits.for_look), in slot order.
static func palette(parts: Dictionary) -> PackedColorArray:
	var c := PackedColorArray()
	var top := Parts.hx(parts.top)
	for v: Variant in [parts.top, parts.get("inner", parts.top), parts.pants, parts.shoes, parts.get("sash", SASH_COLOUR), parts.get("wrist", WRAP_COLOUR), parts.get("belt", parts.shoes), parts.get("boot_trim", 0xd8b26a)]:
		c.append(Parts.hx(v) if int(v) >= 0 else top)
	c.append(top.darkened(0.6))
	c.append(Color.hex(0x2a1d18ff))
	return c

static func materials(id: String, pal: PackedColorArray) -> Array:
	var key := [id, pal]
	if not _mats.has(key):
		var near := ShaderMaterial.new()
		near.shader = preload("res://characters/shaders/garment.gdshader")
		near.set_shader_parameter("palette", pal)
		near.set_shader_parameter("detail_map", load(DIR + id + "_detail.png"))
		near.set_shader_parameter("normal_map", load(DIR + id + "_normal.png"))
		var far: ShaderMaterial = near.duplicate()
		if _outline == null:
			_outline = Fighter.outline_material().duplicate()
			_outline.set_shader_parameter("back", 0.006)   # lines between the layers too
		near.next_pass = _outline
		_mats[key] = [near, far]
	return _mats[key]

## Dresses the fighter: hides the covered body, adds the outfit and the sash tails (Fighter sways them).
static func wear(f: Fighter, parts: Dictionary) -> void:
	var id: String = IDS[str(f.look.outfit)]
	var file := "%s%s_%s_" % [dir, id, f.hero_body_kind()]
	var base: ArrayMesh = _loaded.get_or_add(file, load(file + "outfit.res"))
	var tuck := 0.0
	if FrostBody.creator_look(f.look):
		# The wider the neck, the further the trapezius reaches through the shirt.
		tuck = 0.2 + 0.8 * smoothstep(0.94, 1.15, float(f.sculpt.get("neck", 1.0)))
		if MajinBody.variant(f.look).begins_with("fat_"): tuck = 1.0
	f.body_mesh.mesh = bare(f.body_mesh.mesh, float(base.get_meta("show_arm", LEGACY_ARM[id])), tuck, tuck > 0.0 and id == "ridge")
	var skin := Skin.new()
	for b: String in base.get_meta("binds"):
		skin.add_named_bind(b, f.skeleton.get_bone_global_rest(f.skeleton.find_bone(b)).affine_inverse())
	var mats := materials(id, palette(parts))
	var mi := MeshInstance3D.new()
	mi.name = "Outfit"
	mi.mesh = BodySculpt.sculpted(base, below_neck(f.sculpt))
	mi.skin = skin
	mi.lod_bias = LOD_BIAS
	f.body_mesh.lod_bias = LOD_BIAS
	mi.skeleton = NodePath("..")
	f.skeleton.add_child(mi)
	var knot: Vector3 = base.get_meta("knot")
	var at := knot + BodySculpt.shape(knot, Vector3.BACK, f.sculpt) - knot
	var tails := MeshInstance3D.new()
	tails.mesh = load(file + "tails.res")
	tails.transform = f.skeleton.get_bone_global_rest(f.skeleton.find_bone("DEF-hips")).affine_inverse() * Transform3D(Basis.IDENTITY, at)
	f._attachment("DEF-hips").add_child(tails)
	f.sash_tails = tails
	f.garments = [mi, tails]
	f.garment_mats = mats
	for g: MeshInstance3D in f.garments:
		g.material_override = mats[0]

## The sculpt without the head's proportions (every face has its own): fighters of one build share an outfit mesh.
static func below_neck(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for k: String in ["head_w", "head_h", "head_d", "cranium", "jaw", "chin", "brow", "cheek"]:
		out.erase(k)
	return out

## Body parts that stay visible: head, neck and the open collar; the arms from `arm` (rest |x|) out to the hands.
static func shows(r: Vector3, arm: float) -> bool:
	return r.y > 1.47 and absf(r.x) < 0.13 or r.y > 1.36 and r.z > 0.0 and absf(r.x) < 0.1 or r.y > 1.2 and absf(r.x) > arm

# Work on the cropped mesh's arrays before upload so the full body, binds and
# LODs stay intact. Use mannequin coordinates to fade out below the jaw.
static func _under_collar(arr: Array, rest: PackedFloat32Array, tuck: float, high: bool) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var y := rest[i * 4 + 1]
		if y <= 1.34 or y >= 1.598: continue
		var x := absf(rest[i * 4])
		var weight := (1.0 - smoothstep(0.118, 0.165, x)) * smoothstep(1.34, 1.42, y) * (1.0 - smoothstep(1.528, 1.57, y))
		# RidgeGi's turtleneck reaches above the neck into the jaw's sculpt.
		# Narrow the sides and back inside its rim, leaving the chin in place.
		var rim := 0.0
		if high and y > 1.53:
			rim = smoothstep(1.53, 1.56, y) * (1.0 - smoothstep(1.578, 1.598, y))
			rim *= (1.0 - smoothstep(0.016, 0.04, rest[i * 4 + 2])) * (1.0 - smoothstep(0.09, 0.118, x))
		if weight <= 0.0 and rim <= 0.0: continue
		var v := verts[i]
		var inset := Vector3(v.x * 0.33, 0.045, (v.z + 0.025) * 0.32)
		verts[i] = v - inset * (weight * tuck) - Vector3(v.x, 0.0, v.z + 0.025) * (0.24 * rim * tuck)
	arr[Mesh.ARRAY_VERTEX] = verts

static var _kept: Dictionary = {}   # [rest hash, arm] -> [indices, lods]: every face of one body kind drops the same triangles
static func bare(mesh: ArrayMesh, arm: float, tuck := 0.0, high := false) -> ArrayMesh:
	var key := [mesh, arm, tuck, high]
	if not _bare.has(key):
		var arr := mesh.surface_get_arrays(0)
		var rest: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var kind := [hash(rest), arm]
		if not _kept.has(kind):
			var vis := PackedByteArray(); vis.resize(rest.size() / 4)
			for i in vis.size():
				vis[i] = 1 if shows(Vector3(rest[i * 4], rest[i * 4 + 1], rest[i * 4 + 2]), arm) else 0
			var lods := {}
			for e: float in BodySculpt.lods(mesh):
				lods[e] = _visible(BodySculpt.lods(mesh)[e], vis)
			_kept[kind] = [_visible(arr[Mesh.ARRAY_INDEX], vis), lods]
		arr[Mesh.ARRAY_INDEX] = _kept[kind][0]
		if tuck > 0.0: _under_collar(arr, rest, tuck, high)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], _kept[kind][1], mesh.surface_get_format(0) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.set_meta("lods", _kept[kind][1])
		_bare[key] = out
	return _bare[key]

static func _visible(idx: PackedInt32Array, vis: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if vis[idx[t]] + vis[idx[t + 1]] + vis[idx[t + 2]] > 0:
			out.append_array([idx[t], idx[t + 1], idx[t + 2]])
	return out
