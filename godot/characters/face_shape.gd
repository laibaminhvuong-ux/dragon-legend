class_name FaceShape
extends RefCounted
# Different faces for everyone (user request, 2026-11-04): a face is derived from a seed (an NPC's id, the player's
# name, or look.faceSeed) and sets the painted face's proportions in the outfit shader plus a little 3D structure:
#   eyes   Vector4(size, extra gap, outer-corner tilt, height offset)
#   brows  Vector4(thickness, length, arch, height offset)
#   mouth  Vector4(width, height offset, iris size, mark: 0 none, 1 scar, 2 freckles)
#   nose   3D nose size;  sculpt  small jaw/chin/cheek/brow-ridge differences for BodySculpt (quantised so many
#          characters still share a sculpted mesh)

static func _rng(seed: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("face:" + seed)
	return r

static func params(seed: String) -> Dictionary:
	var r := _rng(seed)
	var q := func(v: float, step := 0.02) -> float: return snappedf(v, step)
	var mark := 0
	var roll := r.randf()
	if roll < 0.08: mark = 1
	elif roll < 0.16: mark = 2
	return {
		"eyes": Vector4(r.randf_range(0.8, 1.2), r.randf_range(-0.004, 0.005), r.randf_range(-0.25, 0.3), r.randf_range(-0.004, 0.004)),
		"brows": Vector4(r.randf_range(0.6, 1.6), r.randf_range(0.75, 1.15), r.randf_range(-1.0, 1.0), r.randf_range(-0.003, 0.004)),
		"mouth": Vector4(r.randf_range(0.75, 1.3), r.randf_range(-0.004, 0.004), r.randf_range(0.8, 1.15), float(mark)),
		"nose": r.randf_range(0.8, 1.3),
		"sculpt": {"jaw": q.call(r.randf_range(0.94, 1.08)), "chin": q.call(r.randf_range(-0.004, 0.006), 0.002),
			"cheek": q.call(r.randf_range(0.95, 1.05)), "brow": q.call(r.randf_range(0.0, 0.006), 0.002)},
	}

## Eye and brow shapes a player can pick (look.eyeShape, look.browShape) in place of the seeded ones; same fields as above.
const EYES := {"Big": Vector4(1.5, 0.008, -0.2, 0.0), "Small": Vector4(0.5, -0.002, 0.0, 0.0), "Sharp": Vector4(1.05, 0.0, 1.0, 0.0),
	"Gentle": Vector4(1.1, 0.001, -1.2, 0.0), "Wide": Vector4(1.1, 0.009, 0.0, 0.0)}
const BROWS := {"Thin": Vector4(-0.1, 0.8, 0.2, 0.001), "Thick": Vector4(2.5, 0.72, 0.0, 0.001), "Arched": Vector4(0.9, 0.78, 2.6, 0.002),
	"Straight": Vector4(1.1, 0.8, -1.7, 0.0), "Short": Vector4(1.5, 0.35, 0.0, 0.001)}

static func params_for(look: Dictionary) -> Dictionary:
	var out := params(seed_for(look))
	out.eyes = EYES.get(look.get("eyeShape"), out.eyes)
	out.brows = BROWS.get(look.get("browShape"), out.brows)
	return out

## The seed for a look: an explicit faceSeed, else the whole look (characters built from the same look match).
static func seed_for(look: Dictionary) -> String:
	if look.get("faceSeed") != null and str(look.faceSeed) != "":
		return str(look.faceSeed)
	if look.has("frostForm") and kind_for(look) != Kind.NONE:
		look = look.duplicate()
		look.erase("frostForm")
	if look.has("majinBody"):   # the figure and the form on show (MajinBody) are not the face
		look = look.duplicate()
		look.erase("majinBody"); look.erase("majinForm")
	if look.has("eyeShape") or look.has("browShape"):   # picking one leaves the rest of the face alone
		look = look.duplicate()
		look.erase("eyeShape"); look.erase("browShape")
	return JSON.stringify(look)

# A player's head. Keep the indices in step with alien_face.gdshader.
enum Kind { NONE, NAMEK, FIRST, SECOND, THIRD, FINAL, FULL, GOLD, BLACK, SOFT, SUPER, KID, PURE }
const FROST := {"SecondForm": Kind.SECOND, "ThirdForm": Kind.THIRD, "FinalForm": Kind.FINAL,
	"FullPower": Kind.FULL, "Golden": Kind.GOLD, "Black": Kind.BLACK}
const MAJIN := {"SuperMajin": Kind.SUPER, "KidForm": Kind.KID, "PureMajin": Kind.PURE}

static func kind_for(look: Dictionary) -> Kind:
	if look.get("race") not in ["Namekian", "FrostDemon", "Majin"] or not FrostBody.creator_look(look):
		return Kind.NONE
	match look.race:
		"Namekian": return Kind.NAMEK
		"FrostDemon": return FROST.get(look.get("frostForm", ""), Kind.FIRST)
		_: return MAJIN.get(look.get("majinForm", ""), Kind.SOFT)

# The same creator gate also protects the story cast and generated opponents.
enum People { NONE, HUMAN, HALF, SAIYAN }
enum Stare { BASE, HARD, TENSE, BARE, BEAST, FOCUS, FURY }

static func people_for(look: Dictionary) -> People:
	if look.get("race") not in ["Human", "HalfSaiyan", "Saiyan"] or not FrostBody.creator_look(look):
		return People.NONE
	match look.race:
		"Human": return People.HUMAN
		"HalfSaiyan": return People.HALF
		_: return People.SAIYAN

static func stare(form: String) -> Stare:
	match form:
		"SSJ", "HSSJ", "SSJFullPower", "FalseSSJ", "Kaioken": return Stare.HARD
		"SSJ2", "HSSJ2", "SSJGrade2", "SSJGrade3", "SSJBlueEvolved", "Kaioken10": return Stare.TENSE
		"SSJ3", "UltraEgo": return Stare.BARE
		"SSJ4": return Stare.BEAST
		"Beast", "LegendarySSJ", "SSJRage", "Wrathful", "SSJBroly": return Stare.FURY
		"SSJGod", "SSJBlue", "SSJRose", "UIOmen", "UIPerfected", "UITrue", "Ultimate", "PotentialUnleashed": return Stare.FOCUS
	return Stare.BASE

const PEOPLE_SHADER := preload("res://assets/characters/people_face.gdshader")

static func set_stare(f: Fighter, form: String) -> void:
	var paint := f.body_mesh.material_overlay as ShaderMaterial
	if paint != null and paint.shader == PEOPLE_SHADER:
		paint.set_shader_parameter("stare", stare(form))

# A second ink pass on the same skinned vertices. The body material belongs to Fighter
# and survives a transformation. Read the live expression after each skeleton pose.
static func dress(f: Fighter) -> void:
	var person := people_for(f.look)
	if person == People.NONE and not f.sculpt.has("alien"): return
	var paint := ShaderMaterial.new()
	if person != People.NONE:
		paint.shader = PEOPLE_SHADER
		paint.set_shader_parameter("lineage", person)
		paint.set_shader_parameter("cel_jaw", 1.0)
	else:
		paint.shader = preload("res://assets/characters/alien_face.gdshader")
		paint.set_shader_parameter("kind", f.sculpt.alien)
		paint.set_shader_parameter("slim", f.sculpt.slim)
	paint.set_shader_parameter("blink", 0.0)
	for key: String in ["face_eyes", "face_brows", "face_mouth", "feminine"]:
		paint.set_shader_parameter(key, f.material.get_shader_parameter(key))
	f.body_mesh.material_overlay = paint
	f.skeleton.skeleton_updated.connect(sync.bind(f))
	sync(f)

static func sync(f: Fighter) -> void:
	var paint := f.body_mesh.material_overlay as ShaderMaterial
	if paint.shader == PEOPLE_SHADER:
		_copy_uniforms(f, paint, ["scalp", "brow_color", "brows"])
	_copy_uniforms(f, paint, ["face", "blink", "mouth_open", "skin_color", "eye_color", "head_basis", "head_point", "head_lit", "cel_soft_face"])

static func _copy_uniforms(f: Fighter, paint: ShaderMaterial, keys: Array) -> void:
	for key: String in keys:
		var value: Variant = f.material.get_shader_parameter(key)
		if value != null and paint.get_shader_parameter(key) != value:
			paint.set_shader_parameter(key, value)

# Additional local displacement in the mannequin's rest coordinates. Weight it out
# before the neck, helmet and ear roots. Rig, painted coordinates and binds stay put.
static func relief(p: Vector3, kind: Kind, slim: bool) -> Vector3:
	var ax := absf(p.x)
	var front := smoothstep(0.008, 0.068, p.z)
	var jaw := smoothstep(1.545, 1.57, p.y) * (1.0 - smoothstep(1.60, 1.68, p.y))
	var cheek := 1.0 - smoothstep(0.008, 0.053, absf(p.y - 1.658))
	var socket := 1.0 - smoothstep(0.006, 0.027, absf(p.y - 1.69))
	var ridge := 1.0 - smoothstep(0.004, 0.025, absf(p.y - 1.708 - 0.25 * ax))
	var mask := (1.0 - smoothstep(0.058, 0.084, ax)) * front
	var nose := (1.0 - smoothstep(0.008, 0.026, ax)) * (1.0 - smoothstep(0.005, 0.035, absf(p.y - 1.664)))
	var d := Vector3.ZERO
	# Press the remaining human bridge back onto the curved cheek plane.
	d.z = -maxf(0.0, p.z - (0.094 - 5.0 * ax * ax)) * nose
	if kind == Kind.NAMEK:
		d.x = p.x * (0.19 * jaw + 0.06 * cheek)
		d.z += ridge * 0.011 - socket * 0.007 + nose * 0.006 + jaw * 0.012
	elif kind <= Kind.BLACK:
		var brutal := kind in [Kind.SECOND, Kind.THIRD]
		d.x = p.x * (0.12 * cheek + (0.14 if kind == Kind.SECOND else -0.08) * jaw)
		d.z += ridge * (0.012 if brutal else 0.003) - socket * (0.011 if brutal else 0.003)
		d.z += cheek * smoothstep(0.025, 0.06, ax) * 0.009
		if kind == Kind.THIRD:
			d.y = -0.033 * jaw
			d.z += 0.038 * jaw
		elif kind == Kind.SECOND:
			d.z += 0.018 * jaw
	else:
		var soft := kind in [Kind.SOFT, Kind.KID]
		d.x = p.x * (cheek * (0.05 if slim else 0.08) + jaw * (0.12 if soft else 0.02))
		d.y = jaw * (0.009 if soft else 0.006)
		if soft:
			d.y += 0.015 * jaw * (1.0 - smoothstep(1.585, 1.625, p.y))
		d.z += cheek * 0.008 + jaw * 0.007
		if not soft: d.z += 0.008 * ridge - 0.007 * socket
	d.z *= mask
	d.x *= smoothstep(-0.04, 0.042, p.z)
	d.y *= front
	return d
