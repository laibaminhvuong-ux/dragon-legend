class_name FrostBody
extends RefCounted
# The bodies of a Frost player (task J8): the base look, Second Form, Third Form and the last forms each have their own
# proportions, head shell, horns, plates and tail (Blender: tools/blender/char_frost.py, baked by tools_bake_frost.gd).
#
# Who gets them (`stage`): only a fighter made in the creator. Its look has every field the creator sets and none that only
# the cast's looks have, and its face seed is missing, "player:<name>" or "face:<n>", while every play scene gives NPCs
# their id as seed. All of it must hold, so a new NPC cannot get these bodies by accident.
#
# A form is another body, so Fighter.set_form swaps it, like a Majin player's (MajinBody.take).

const DIR := "res://assets/characters/frost/"
const STAGES := {"SecondForm": "second", "ThirdForm": "third", "FinalForm": "final", "FullPower": "final", "Golden": "final", "Black": "final"}
const CREATOR_FIELDS := ["skin", "face", "hair", "build", "outfit"]
const CAST_FIELDS := ["physique", "skinHex", "raceParts", "costume", "shellRgb", "domeRgb", "form", "age"]

## BodySculpt profiles, in place of the race's.
const PROFILES := {
	"first": {"height": 0.95, "head_w": 0.94, "head_d": 1.05, "cranium": 1.04, "jaw": 0.8, "neck": 0.82, "shoulders": 0.84, "chest": 0.88, "back": 0.92, "waist": 0.76,
		"hips": 0.96, "upper_arm": 0.82, "forearm": 0.94, "thigh": 0.98, "calf": 0.84, "hands": 0.98, "feet": 1.2},
	"second": {"height": 1.0, "head_w": 0.96, "jaw": 1.06, "brow": 0.012, "neck": 1.6, "neck_len": -0.03, "shoulders": 1.3, "chest": 1.36, "back": 1.34, "waist": 1.0,
		"hips": 1.06, "upper_arm": 1.5, "forearm": 1.6, "hands": 1.36, "thigh": 1.3, "calf": 1.26, "feet": 1.3, "arm_out": 0.03, "leg_out": 0.02, "leg_len": -0.05},
	"third": {"height": 1.04, "head_w": 0.9, "head_d": 1.06, "jaw": 0.72, "cheek": 0.92, "brow": 0.01, "neck": 0.84, "neck_len": 0.04, "shoulders": 1.1, "chest": 0.96, "back": 1.04,
		"waist": 0.62, "hips": 0.84, "upper_arm": 0.84, "forearm": 1.04, "hands": 1.24, "thigh": 0.86, "calf": 0.9, "feet": 1.2, "arm_len": 0.09, "leg_len": 0.08},
}
## Per creator skin: plates and their rim.
const SHELLS := [[0x2c8692, 0xa6ead9], [0x93406a, 0xf2bcc4], [0x335fae, 0xa8d6f6], [0xc05c30, 0xf8c878]]
## Forms with a colour of their own: plates, rim.
const FORM_SHELLS := {"Golden": [0xe9e2cf, 0xb8741c], "Black": [0x7c1c48, 0xff6a8c]}
static var _mats: Dictionary = {}
static var _loaded: Dictionary = {}   # file -> mesh, kept so BodySculpt's cache (keyed by instance) stays valid

## Which body a look wears: "first", "second", "third", "final"; "" = none (NPCs, other races, the classic mannequin or shading).
## `frostForm` is the form being shown; only `swap` and `warm` set it.
static func creator_look(look: Dictionary) -> bool:
	return str(look.get("body", "")) != "classic" and Fighter.is_player_seed(str(look.get("faceSeed", ""))) \
		and look.has_all(CREATOR_FIELDS) and not look.keys().any(func(k: String) -> bool: return k in CAST_FIELDS) and Fighter.cel_for(look)

static func stage(look: Dictionary) -> String:
	if str(look.get("race", "")) != "FrostDemon" or not creator_look(look):
		return ""
	return STAGES.get(str(look.get("frostForm", "")), "first")

## The race profile, or this stage's own.
static func profile(look: Dictionary, race: Dictionary) -> Dictionary:
	return PROFILES.get(stage(look), race)

static func palette(f: Fighter) -> PackedColorArray:
	var form := str(f.look.get("frostForm", ""))
	var shell: Array = FORM_SHELLS.get(form, SHELLS[clampi(int(f.look.get("skin", 0)), 0, SHELLS.size() - 1)])
	var plate := Parts.hx(shell[0])
	return PackedColorArray([plate, Parts.hx(shell[1]), Color.hex(0xe6d8b8ff), Color.hex(0x5a4448ff), tone(f), plate.darkened(0.45)])

## The skin: the colour picked in the creator up to the Third Form, then the form's own.
static func tone(f: Fighter) -> Color:
	var form := str(f.look.get("frostForm", ""))
	var own: Variant = f.form_look(form).get("skin") if stage(f.look) == "final" else null
	return Parts.hx(own) if own != null else f.skin

static func _material(pal: PackedColorArray) -> ShaderMaterial:
	if not _mats.has(pal):
		var m := ShaderMaterial.new()
		m.shader = preload("res://characters/shaders/frost_shell.gdshader")
		m.set_shader_parameter("palette", pal)
		m.next_pass = Fighter.outline_material()
		_mats[pal] = m
	return _mats[pal]

## Hangs the head shell, horns and tail on the fighter, and the plates on bare arms (they would stand out through sleeves).
static func dress(f: Fighter, parts: Dictionary) -> void:
	var s := stage(f.look)
	if s == "":
		return
	var files := ["head", "tail"]
	var clothed := not f.garments.is_empty()
	var bare: bool = str(f.look.outfit) == "RidgeGi" if clothed else not (parts.get("sleeves", false) or parts.has("armor") or parts.has("cape"))
	if bare:
		files.append_array(["forearm.L", "forearm.R"])
		if clothed or parts.get("vest", false): files.append_array(["shoulder.L", "shoulder.R"])
	var mat := _material(palette(f))
	for part: String in files:
		var file := "%s%s_%s_%s.res" % [DIR, s, f.hero_body_kind(), part]
		var base: ArrayMesh = _loaded.get_or_add(file, load(file))
		var bone: String = base.get_meta("bone")
		var mi := MeshInstance3D.new()
		mi.mesh = BodySculpt.sculpted(base, f.sculpt)
		mi.material_override = mat
		mi.lod_bias = OutfitMesh.LOD_BIAS
		mi.transform = f.skeleton.get_bone_global_rest(f.skeleton.find_bone(bone)).affine_inverse()
		f._attachment(bone).add_child(mi)

## Shows the body of a form ("" = the base body). Called by Fighter.set_form before the form's own look.
static func swap(f: Fighter, form: String) -> void:
	if stage(f.look) == "" or str(f.look.get("frostForm", "")) == form:
		return
	var l := f.look.duplicate()
	l["frostForm"] = form
	var d := Fighter.create(l)
	MajinBody.take(f, d)
	d.free()

## Builds the bodies of these forms ahead of time, so the first transformation does not stutter.
static func warm(look: Dictionary, forms: Array) -> void:
	for id: String in STAGES:
		var l := look.duplicate()
		l["frostForm"] = id
		if id in forms and stage(l) != "":
			Fighter.create(l).free()
