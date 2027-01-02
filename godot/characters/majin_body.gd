class_name MajinBody
extends RefCounted
# The bodies of the player's Majin fighter (task J9): a slim and a fat line, each with its own shape, limb lengths, head
# growth (Blender: tools/blender/char_majin.py) and markings in the base form and every transformation.
#
# RuleSchema supplies Slim for old player slots. Classic is the legacy marker for
# no choice. NPCs omit the field and retain their original meshes.
#
# A form is another body, so Fighter.set_form swaps it (`swap`): skeleton rests, meshes, clothes and pieces come from a
# second fighter built for that form; animation, pose and material stay.

const FORMS := ["SuperMajin", "KidForm", "PureMajin"]   # the transformations with a body of their own
const DIR := "res://assets/characters/majin/"

## BodySculpt profiles, in place of the race's.
const PROFILES := {
	"slim_base": {"height": 1.0, "head_w": 1.02, "head_h": 1.06, "head_d": 1.02, "jaw": 0.88, "neck": 0.84, "neck_len": 0.02, "shoulders": 0.98, "chest": 0.96,
		"waist": 0.8, "hips": 0.96, "upper_arm": 0.9, "forearm": 1.08, "hands": 1.14, "thigh": 0.92, "calf": 1.0, "feet": 1.08, "arm_len": 0.03, "leg_len": 0.05},
	"slim_super": {"height": 1.02, "head_w": 0.98, "head_h": 1.02, "jaw": 1.0, "brow": 0.008, "neck": 1.3, "neck_len": 0.01, "shoulders": 1.1, "chest": 1.26, "back": 1.18,
		"waist": 0.8, "hips": 0.96, "upper_arm": 1.44, "forearm": 1.36, "hands": 1.2, "thigh": 1.2, "calf": 1.14, "arm_out": 0.07, "arm_len": 0.02, "leg_len": 0.08, "leg_out": 0.015},
	"slim_kid": {"height": 1.0, "head_w": 1.42, "head_h": 1.36, "head_d": 1.36, "jaw": 0.9, "chin": -0.005, "cheek": 1.06, "neck": 0.7, "neck_len": 0.01, "shoulders": 0.84, "chest": 0.9,
		"waist": 0.92, "hips": 0.98, "upper_arm": 0.86, "forearm": 1.16, "hands": 1.4, "thigh": 0.96, "calf": 1.14, "feet": 1.3, "leg_len": -0.15, "arm_len": -0.03},
	"slim_pure": {"height": 1.14, "head_w": 0.94, "head_h": 1.06, "jaw": 0.76, "cheek": 0.94, "brow": 0.012, "neck": 0.74, "neck_len": 0.07, "shoulders": 1.04, "chest": 0.9, "back": 1.04,
		"waist": 0.6, "hips": 0.84, "upper_arm": 0.78, "forearm": 1.02, "hands": 1.4, "thigh": 0.78, "calf": 0.86, "feet": 1.14, "arm_len": 0.16, "leg_len": 0.12, "arm_out": 0.03},
	"fat_base": {"height": 0.98, "head_w": 1.2, "head_d": 1.12, "head_h": 0.96, "jaw": 1.24, "cheek": 1.04, "neck": 1.5, "neck_len": -0.015, "shoulders": 1.0, "chest": 1.2, "back": 1.14,
		"waist": 1.14, "belly": 0.05, "round": 0.5, "hips": 1.1, "upper_arm": 1.3, "forearm": 1.18, "hands": 1.14, "thigh": 1.2, "calf": 1.14, "feet": 1.1, "soft": 0.02, "leg_len": -0.08, "arm_out": 0.085, "leg_out": 0.035},
	"fat_super": {"height": 1.04, "head_w": 1.02, "head_h": 0.96, "jaw": 1.2, "brow": 0.012, "neck": 1.7, "neck_len": -0.045, "shoulders": 1.14, "chest": 1.5, "back": 1.46,
		"waist": 1.2, "belly": 0.02, "round": 0.16, "hips": 1.04, "upper_arm": 1.8, "forearm": 1.72, "hands": 1.45, "thigh": 1.34, "calf": 1.26, "feet": 1.16, "soft": 0.014, "leg_len": -0.05, "arm_out": 0.175, "leg_out": 0.05},
	"fat_kid": {"height": 1.0, "head_w": 1.4, "head_h": 1.22, "head_d": 1.34, "jaw": 1.16, "cheek": 1.06, "neck": 1.2, "neck_len": -0.04, "shoulders": 0.96, "chest": 1.3, "back": 1.3,
		"waist": 1.14, "belly": 0.03, "round": 0.95, "hips": 1.08, "upper_arm": 1.16, "forearm": 1.16, "hands": 1.2, "thigh": 1.1, "calf": 1.2, "feet": 1.24, "soft": 0.022, "leg_len": -0.27, "arm_len": -0.06, "arm_out": 0.15, "leg_out": 0.045},
	"fat_pure": {"height": 1.24, "head_w": 1.26, "head_h": 1.08, "head_d": 1.22, "jaw": 1.24, "brow": 0.016, "neck": 1.6, "neck_len": -0.06, "shoulders": 1.1, "chest": 1.3, "back": 1.7,
		"waist": 1.1, "belly": 0.03, "round": 0.28, "hips": 1.04, "upper_arm": 1.46, "forearm": 1.95, "hands": 1.5, "thigh": 1.24, "calf": 1.3, "feet": 1.34, "soft": 0.014, "arm_len": 0.15, "leg_len": -0.17, "arm_out": 0.2, "leg_out": 0.05},
}
## A round belly has no wasp waist: the female one pinched it into a saucer over the hips.
const FAT_FEMALE := {"waist": 1.2, "hips": 0.88, "shoulders": 1.06}
## [how far the skin leans to a tone, the tone, where the dark dip begins on the growths, the growth on each forearm]
const PAINT := {
	"slim_base": [0.0, 0xffffff, 0.66, ""], "slim_super": [0.2, 0xc8306a, 0.42, "blade"], "slim_kid": [0.3, 0xffe6ee, 0.80, ""], "slim_pure": [0.34, 0x5a4a8a, 0.45, "thorn"],
	"fat_base": [0.0, 0xffffff, 0.55, ""], "fat_super": [0.24, 0xa8284a, 0.6, "knob"], "fat_kid": [0.3, 0xfff0d8, 0.5, ""], "fat_pure": [0.34, 0x3c5a78, 0.5, "thorn"],
}
static var _mats: Dictionary = {}

## Which of the bodies above a look wears; "" = none of them (every NPC, other races).
## `majinForm` is the form being shown; only `swap` and `warm` set it.
static func variant(look: Dictionary) -> String:
	if str(look.get("race", "")) != "Majin":
		return ""
	var form := str({"SuperMajin": "super", "KidForm": "kid", "PureMajin": "pure"}.get(str(look.get("majinForm", "")), "base"))
	match str(look.get("majinBody", "")):
		"Slim", "Classic": return "slim_" + form
		"Fat": return "fat_" + form
	return ""

## Moves the joints with the limbs (BodySculpt.stretch) and binds the skin to them again. Before anything is hung on them.
static func joints(f: Fighter) -> void:
	if f.hero.is_empty() or not ["neck_len", "arm_len", "leg_len", "arm_out", "leg_out"].any(func(k: String) -> bool: return f.sculpt.get(k, 0.0) != 0.0):
		return
	var full := BodySculpt.NEUTRAL.merged(f.sculpt, true)
	var sk := f.skeleton
	var globals: Array[Transform3D] = []
	var limbs := {}
	for i in sk.get_bone_count():
		var g := sk.get_bone_global_rest(i)
		var bone := sk.get_bone_name(i)
		var was: Vector3 = f._joint_shift.get(bone, Vector3.ZERO)
		var off := BodySculpt.stretch(g.origin - was, full) if sk.get_bone_parent(i) >= 0 else Vector3.ZERO
		f._joint_shift[bone] = was + off
		var p := g.origin - was
		if absf(p.x) > 0.745 and p.y > 1.2:   # bigger hands: the finger joints move with them
			off += (p - Vector3(signf(p.x) * 0.74, BodySculpt.ARM_Y, BodySculpt.ARM_Z)) * (float(full.hands) - 1.0)
			f._joint_shift[bone] = was + off
		limbs[bone] = off
		if bone == "DEF-head": f.hero.head = Transform3D(Basis.IDENTITY, off) * (f.hero.head as Transform3D)
		globals.append(Transform3D(g.basis, g.origin + off))
	f.hero.limbs = limbs   # Fighter.socket: its points are measured on the mannequin
	var hips := sk.find_bone("DEF-hips")
	f.hero.hips -= sk.get_bone_rest(hips).origin
	for i in sk.get_bone_count():
		var parent := sk.get_bone_parent(i)
		var local := globals[i] if parent < 0 else globals[parent].affine_inverse() * globals[i]
		sk.set_bone_rest(i, local)
		sk.set_bone_pose(i, local)
	f.hero.hips += sk.get_bone_rest(hips).origin   # (in the bone's own frame, like the animations)
	var skin := Skin.new()
	for i in f.body_mesh.skin.get_bind_count():
		var bone := f.body_mesh.skin.get_bind_name(i)
		skin.add_named_bind(bone, sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse())
	f.body_mesh.skin = skin

## The head growth, worn like hair (so it sways, and keeps its ink line), the arm growths and the markings.
static func dress(f: Fighter, parts: Dictionary) -> void:
	var v := variant(f.look)
	if v == "":
		return
	var paint: Array = PAINT[v]
	f.hair = f.add_piece("DEF-head", Hair.HEAD_SPACE, load(DIR + v + ".res"), _material(f, v))
	f.hair.lod_bias = OutfitMesh.LOD_BIAS
	if v == "fat_kid": f.hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the brim kept the face in the dark
	if paint[3] != "" and not _sleeved(f, parts):
		var k := float(f.sculpt.get("forearm", 1.0))
		var c := Vector3(0, BodySculpt.ARM_Y, BodySculpt.ARM_Z)
		var b := Basis.from_scale(Vector3(1.0, k, k))
		for side: String in ["L", "R"]:
			var mi := f.add_piece("DEF-forearm." + side, Transform3D(b, c - b * c), load("%sarm_%s%s.res" % [DIR, paint[3], "" if side == "L" else "_r"]), _material(f, v))
			mi.set_meta("majin_arm", true)
	colour(f)

## Long sleeves, gloves to the elbow or armour: what grows from the forearm would stand out through them.
static func _sleeved(f: Fighter, parts: Dictionary) -> bool:
	if not f.garments.is_empty():
		return str(f.look.outfit) == "VanguardSuit"
	return bool(parts.get("sleeves", false))

static func _material(f: Fighter, v: String) -> ShaderMaterial:
	if not f.is_anime():
		return Fighter.hair_material()
	var key := [v, f.skin]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://characters/shaders/majin_skin.gdshader")
		m.set_shader_parameter("tip_color", dark(tone(f.skin, v)))
		m.set_shader_parameter("tip_from", PAINT[v][2])
		m.next_pass = Fighter.outline_material()
		_mats[key] = m
	return _mats[key]

## The skin in a form: the colour picked in the creator, leaning to the form's tone.
static func tone(skin: Color, v: String) -> Color:
	return skin.lerp(Parts.hx(PAINT[v][1]), PAINT[v][0])

## The dipped hands and tips: the same skin, deep and richer.
static func dark(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.25 + 0.16, 0.0, 0.85), c.v * 0.52)

static func colour(f: Fighter) -> void:
	var v := variant(f.look)
	var c := tone(f.skin, v) if v != "" else f.skin
	f._set_skin(c, 0.0)
	f.material.set_shader_parameter("skin_pattern", 4 if v != "" else int(CastB4.PATTERNS.get(str(f.look.get("skinPattern", "")), 0)))
	f.material.set_shader_parameter("head_bare", 1.0 if v != "" else 0.0)
	f.material.set_shader_parameter("brow_color", c.darkened(0.45))
	if v == "":
		return
	f.material.set_shader_parameter("pattern_color", dark(c))
	f.hair_color = c
	f._set_hair(c, 0.0)
	for side: String in ["L", "R"]:
		for mi: Node in f._attachment("DEF-forearm." + side).get_children():
			if mi.has_meta("majin_arm"): (mi as MeshInstance3D).set_instance_shader_parameter("hair_color", c)

## Shows the body of a form ("" or any other form = the base body). Called by Fighter.set_form before the form's own look.
static func swap(f: Fighter, form: String) -> void:
	var l := f.look.duplicate()
	l["majinForm"] = form if form in FORMS else ""
	if variant(l) == variant(f.look):
		if variant(l) != "": colour(f)   # _clear_form painted the plain skin
		return
	var d := Fighter.create(l)
	take(f, d)
	colour(f)
	d.free()

## Gives `f` the body, clothes and pieces of `d`, a second fighter built for a form (FrostBody uses it too).
static func take(f: Fighter, d: Fighter) -> void:
	for n in f.skeleton.get_children():
		if n is BoneAttachment3D or (n is MeshInstance3D and n != f.body_mesh):
			Fighter._drop(n)
	for n in d.skeleton.get_children():
		if n is BoneAttachment3D or (n is MeshInstance3D and n != d.body_mesh):
			d.skeleton.remove_child(n)
			f.skeleton.add_child(n)
	for i in f.skeleton.get_bone_count():
		f.skeleton.set_bone_rest(i, d.skeleton.get_bone_rest(i))
		f.skeleton.set_bone_pose_position(i, d.skeleton.get_bone_rest(i).origin)
	f.body_mesh.mesh = d.body_mesh.mesh
	f.body_mesh.skin = d.body_mesh.skin
	if f.sculpt.has("alien"):
		f.body_mesh.material_overlay = d.body_mesh.material_overlay
		FaceShape.sync(f)
	for k: String in ["look", "hero", "sculpt", "base_scale", "hair", "hair_color", "cape", "cape_base", "dome", "sash_tails", "sash_base", "garments", "garment_mats", "skirt",
			"_attachments", "_skin_pieces", "_joint_shift", "_head_xform"]:
		f.set(k, d.get(k))
	f.anim.mod.hips_shift = f.hero.get("hips", Vector3.ZERO)
	f.body.scale = f.base_scale
	f._toonify()

## Builds the bodies of these forms ahead of time, so the first transformation does not stutter.
static func warm(look: Dictionary, forms: Array) -> void:
	for id: String in FORMS:
		var l := look.duplicate()
		l["majinForm"] = id
		if id in forms and variant(l) != "":
			Fighter.create(l).free()
