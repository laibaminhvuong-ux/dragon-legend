extends Node3D
# Dev only (0.0.9 Christmas preview): renders the planned winter event with the game's own world, fighters and
# builder primitives so the look can be judged before anything is built for real. Changes no game data: every
# preview look lives in this file (the two Frost King form looks are added to the in-memory form_looks table only).
#   godot --path godot res://tools_xmas_preview.tscn -- --scene=plaza|outfits|grandpa|king|gift [--angle=0] --shot=C:/x.png
# shortcut: Santa hat, ice crown, ice shards, gift sack, ribbon bow, snowflake emblem, tree, gifts, snowman and wreaths
# are primitives built here; the real update needs proper parts and models for them.

const ZONE := "snowpeak_village"   # real snow town (ground "snow", biome weather snow)
const TREE := Vector2(-9.0, -9.0)   # town-local: off both crossroads (main road x 0 w6, cross road z ~1 here)

var args := {"scene": "plaza", "angle": "0", "shot": ""}
var fighters: Array[Fighter] = []
var zone: RuleZone
var town := Vector2.ZERO   # the village centre in map coordinates (the area sits somewhere on the Earth planet)

# ------------------------------------------------------------------------------------------------ looks
## The five original Christmas outfits (player-style: existing races, builds, outfits and look fields). "_pose" holds
## one frame of an existing clip (friendly poses instead of the fight stance); "_hold" = a gift held in both hands.
static func outfits() -> Array:
	return [
		["Santa gi", {"race": "Human", "build": "Muscular", "face": "Smirk", "hair": "Short", "hairRgb": 0x4a2c1a, "skin": 1,
			"outfit": "TurtleGi", "outfitRgb": 0xc41e2a, "outfitRgb2": 0xf6f4ee,
			"outfitParts": {"shoes": 0x1a1a1e, "boot_trim": 0xf6f4ee, "laces": 0x1a1a1e},
			"hat": "skullcap", "hatRgb": 0xc41e2a, "neckwear": "fur_collar", "neckRgb": 0xf6f4ee, "_santa_hat": true,
			"_pose": ["pro/Celebration", 1.0]}],
		["Cozy sweater", {"race": "Saiyan", "female": true, "build": "Slim", "face": "Calm", "hair": "SidePonytail", "hairRgb": 0x7a3a1e,
			"outfit": "CapsuleCorp", "outfitRgb": 0x2a7a3c, "outfitParts": {"pants": 0x3a2a22, "shoes": 0x5a3a26, "boot_trim": 0xf2efe6, "cloth": 0.6},
			"neckwear": "scarf", "neckRgb": 0xc8262e, "hat": "ribbon", "hatRgb": 0xc8262e, "_pose": ["Interact", 0.6], "_hold": true}],
		["Winter cloak", {"race": "HalfSaiyan", "female": true, "build": "Tall", "face": "Calm", "skin": 1, "hair": "ShoulderStraight", "hairRgb": 0xdfe6ee,
			"outfit": "NamekRobe", "outfitRgb": 0xe9eef4, "outfitParts": {"cape": 0xf8fbff, "pants": 0x9fb4cc, "sash": 0x7ab4dc, "wrist": 0x7ab4dc, "shoes": 0x8a96a8, "boot_trim": 0xf8fbff},
			"neckwear": "fur_collar", "neckRgb": 0xffffff, "_pose": ["pro/Idle_LookAround_Loop", 1.0]}],
		["Gift-ribbon vest", {"race": "Human", "build": "Average", "face": "Smirk", "hair": "Topknot", "hairRgb": 0xa8521e, "skin": 2,
			"outfit": "CraneGi", "outfitRgb": 0xb81a26, "outfitParts": {"vest": true, "pants": 0x6a1018, "sash": 0xe4b23a, "wrist": 0xe4b23a, "shoes": 0x2a1a12, "boot_trim": 0xe4b23a},
			"jewellery": ["bracelets"], "_ribbon": true, "_pose": ["pro/Idle_LookAround_Loop", 0.4]}],
		["Snowflake mage", {"race": "FrostDemon", "female": true, "build": "Slim", "face": "Calm", "shells": false, "domeRgb": 0x6fa8e8,
			"outfit": "AngelRobe", "outfitRgb": 0x2450a8, "outfitParts": {"collar": 0xeaf4ff, "sash": 0xeaf4ff, "cape": 0x9cc8f0, "shoes": 0x1a2a50, "boot_trim": 0xeaf4ff},
			"kiColorHex": "#9fe8ff", "_snowflake": true, "_pose": ["Spell_Simple_Idle", 0.5]}],
	]

## Grandpa Frost: round and elderly (the body sculpt's own belly), a straight knee-length red coat with white fur
## front edge and hem, black belt with a gold buckle, round glasses, crystal-topped staff held upright in front
## (placed at his hand after the pose), gift sack on his back.
static func grandpa() -> Dictionary:
	return {"race": "Human", "build": "Average", "face": "Calm", "hair": "Short", "hairRgb": 0xf2f2f0, "skin": 0, "faceSeed": "grandpa_frost",
		"moustache": "bushy", "beard": "long", "facialHairRgb": 0xf6f6f4, "faceMarks": ["cheek_circles"], "markRgb": 0xe8908a,
		"glasses": "round", "glassesRgb": 0xc8a040,
		"sculpt": {"neck": 0.95, "shoulders": 0.98, "belly": 0.12, "waist": 1.5, "chest": 1.0, "back": 1.06, "hips": 1.14, "height": 0.95, "upper_arm": 0.88, "forearm": 0.9, "thigh": 1.0, "calf": 0.92, "cheek": 1.08},
		"outfit": "GiantsRobe", "outfitRgb": 0xb4161e,
		"outfitParts": {"top": 0xb4161e, "pants": 0x5a1016, "cape": false, "collar": 0xf6f4ee, "sash": 0x1a1414, "wrist": 0xf6f4ee, "shoes": 0x161212, "boot_trim": 0xf6f4ee,
			"skirt": 0xb4161e, "skirtLen": 0.52, "cloth": 1.0},
		"neckwear": "fur_collar", "neckRgb": 0xf6f4ee, "hat": "skullcap", "hatRgb": 0xb4161e,
		"_santa_hat": true, "_sack": true, "_elder": true, "_buckle": true, "_coat": true, "_staff": true, "_pose": ["Idle_Talking", 1.0]}

## The Frost King, three clearly different silhouettes: 1 regal (crown, long royal robe and cape, ice sceptre),
## 2 armoured storm form (dark armour, icicle horns, shoulder crystals, ice wings, orbiting shards, cyan eyes and aura),
## 3 giant crystal form through the game's Giant form path (x3: jagged ice plates, white-blue, a calm low aura).
static func frost_king(phase: int) -> Dictionary:
	var l := {"race": "Human", "build": "Tall", "face": "Cold", "hair": "ShoulderStraight", "hairRgb": 0xe6f6ff, "skinHex": 0xa9cfe4, "eyeRgb": 0x6fe6ff,
		"faceSeed": "frost_king", "sculpt": {"height": 1.08, "shoulders": 1.1, "chest": 1.06},
		"formLooks": {"SSJBlue": "XmasFrostKing2", "Giant": "XmasFrostKing3"}}
	match phase:
		1:
			l.merge({"outfit": "GiantsRobe", "outfitParts": {"top": 0x2c4f8e, "pants": 0x1c3364, "cape": false, "collar": 0x9fdcff, "sash": 0xbfe8ff,
				"shoes": 0xcfe9f6, "boot_trim": 0x9fdcff, "skirt": 0x1c3364, "skirtLen": 0.84},
				"_crown": true, "_long_cape": true, "_sceptre": true, "_pose": ["pro/Idle_LookAround_Loop", 1.0]})
		2:
			l.merge({"outfit": "GiantsRobe", "outfitParts": {"top": 0x0e1a3a, "pants": 0x0a1430, "cape": false, "collar": false, "shoes": 0x9fdcff, "boot_trim": 0x4fd2ff,
				"plate": 0x2a4a80, "trim": 0x7fe8ff, "pads": true, "gloves": 0x0e1a3a},
				"_crown": true, "_storm": true, "_pose": ["moves/turtle_stance", 0.5]})
		3:
			l.merge({"outfit": "GiantsRobe", "outfitParts": {"top": 0xe8f6ff, "pants": 0x8fcaf0, "cape": false, "collar": false, "shoes": 0xf4fbff, "boot_trim": 0x5ac8f0,
				"plate": 0xf4fbff, "trim": 0x5ac8f0, "pads": true},
				"_crystal": true, "_pose": ["Idle", 0.5]})
	return l

func _form_looks() -> void:
	var fl: Dictionary = Fighter.Tables().form_looks   # in-memory only: the preview's two phase looks
	fl["XmasFrostKing2"] = {"hair": {"style": "same", "color": 0xbff8ff, "glow": 0.5}, "eyes": 0x7ff6ff, "skin": 0x86b4d4,
		"aura": {"color": 0x2ac8ff, "core": 0xd8faff, "size": 0.9, "flicker": 0.9, "sparks": 2, "sparkColor": 0xc8f6ff, "motes": 0xe8fcff}}
	fl["XmasFrostKing3"] = {"scale": 3, "hair": {"style": "same", "color": 0xf4fdff, "glow": 0.4}, "eyes": 0xe8ffff, "skin": 0xd4eefc,
		"aura": {"color": 0x8adcff, "core": 0xf0fcff, "size": 0.62, "flicker": 0.25, "sparks": 0, "motes": 0xffffff, "style": "calm"}}

# ------------------------------------------------------------------------------------------------ fighters
func _fighter(look: Dictionary, pos: Vector3, yaw := 0.0, form := "") -> Fighter:
	var f := Fighter.create(look)
	f.position = pos
	f.rotation.y = yaw
	add_child(f)
	if form != "": f.set_form(form)
	_extras(f, look, form)
	if look.get("_crystal", false) and f.form_aura != null:   # keep only the aura's rising motes
		f.form_aura.outer.visible = false; f.form_aura.inner.visible = false
	fighters.append(f)
	if look.get("_pose") is Array: _pose(f, str(look._pose[0]), float(look._pose[1]))
	return f

## Holds one frame of an existing clip (the game's relaxed / friendly animations instead of the fight stance).
func _pose(f: Fighter, clip: String, t: float) -> void:
	f.set_meta("posed", true)
	f.update(0.2, {"speed": 0.0, "onGround": true})   # one update so feet, pieces and auras are placed
	f.anim.tree.active = false
	f.anim_player.play(clip)
	f.anim_player.seek(t, true)
	f.anim_player.pause()

func _m(hex: int, rough := 0.6, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := Parts.material(Color.hex((hex << 8) | 0xff), rough)
	if glow > 0.0:
		m.emission_enabled = true; m.emission = m.albedo_color; m.emission_energy_multiplier = glow
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = alpha
	return m

func _ice(glow := 0.8) -> StandardMaterial3D:
	var m := _m(0xbfefff, 0.05, glow, 0.82)
	m.metallic = 0.3
	return m

## Preview-only pieces for parts the game does not have yet. Head space: centre (0, 0.06, 0), r 0.105, +Z face, eyes
## at y 0.04; body pieces use the rest-pose (T-pose) metres of the bone they ride on (arms along x at y 1.44).
func _extras(f: Fighter, look: Dictionary, _form: String) -> void:
	if look.get("_santa_hat", false):
		var base := Vector3(0, 0.118, -0.012)
		var dir := Vector3(-0.55, 0.62, -0.55).normalized()   # the cone flops back and to one side
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_hat", func(g: Geo) -> void:
			g.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, dir)), base + dir * 0.13), 0.012, 0.11, 0.26, 20)), _m(0xc41e2a, 0.8))
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_hat_fur", func(g: Geo) -> void:
			g.torus(Transform3D(Basis.from_euler(Vector3(-0.22, 0, 0)) * Basis.from_scale(Vector3(1.0, 1.0, 1.1)), Vector3(0, 0.1, -0.008)), 0.118, 0.024, 32, 8)
			g.sphere(Transform3D(Basis.IDENTITY, base + dir * 0.27), 0.03, 8, 10)), _m(0xf8f6f0, 0.95))
	if look.get("_elder", false):   # bushy white brows, a round nose, forehead and eye-corner lines
		f.material.set_shader_parameter("brow_color", Color(0.92, 0.92, 0.9))
		f.material.set_shader_parameter("face_brows", Vector4(2.4, 1.2, 0.6, 0.002))
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_brows", func(g: Geo) -> void:
			for s in [1.0, -1.0]:
				for k in 3:
					g.sphere(Transform3D(Basis.from_euler(Vector3(0, 0, s * (0.3 - k * 0.18))) * Basis.from_scale(Vector3(1.7, 0.85, 0.9)), Vector3(s * (0.024 + k * 0.018), 0.078 + k * 0.004 - (0.006 if k == 2 else 0.0), 0.1 - k * 0.008)), 0.015, 6, 8)), _m(0xf4f4f0, 0.95))
		var keep: Array = [f.look.get("moustache"), f.look.get("beard")]   # a full beard round the jaw under the long one
		f.look["moustache"] = ""; f.look["beard"] = "full"
		Parts.facial_hair(f)
		f.look["moustache"] = keep[0]; f.look["beard"] = keep[1]
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_nose", func(g: Geo) -> void:
			g.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.022, 0.112)), 0.016, 8, 10)), Parts.material(f.skin.lerp(Color(0.95, 0.55, 0.5), 0.35), 0.6))
		var line := Parts.material(f.skin.darkened(0.22), 0.8)
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_lines", func(g: Geo) -> void:
			for k in 2:   # forehead lines curving round the front of the head
				var y := 0.096 + k * 0.012
				var pts := PackedVector3Array()
				for i in 7:
					var ang := -0.5 + i / 6.0
					pts.append(Vector3(sin(ang) * 0.1, y, cos(ang) * 0.1 - 0.004))
				g.tube(pts, 0.0016, 0.0016, 12, 4)
			for s in [1.0, -1.0]:   # crow's feet
				for k in 2:
					g.tube(PackedVector3Array([Vector3(s * 0.07, 0.042 + k * 0.008 - 0.004, 0.083), Vector3(s * 0.082, 0.04 + k * 0.012 - 0.006, 0.074)]), 0.0013, 0.0011, 3, 4)), line)
	if look.get("_buckle", false):   # the belt is the outfit's sash (it follows the sculpted belly); a gold buckle on its front
		var fz := _front_z(f, 0.99)
		f.add_piece("DEF-spine.001", Transform3D.IDENTITY, Parts._mesh("xmas_buckle", func(g: Geo) -> void:
			g.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.0, fz + 0.03)), Vector3(0.08, 0.065, 0.03))), _m(0xe0b040, 0.3))
	if look.get("_coat", false): _straight_coat(f)
	if look.get("_sack", false):   # a brown gift sack on the back, tied at the top
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_sack", func(g: Geo) -> void:
			g.sphere(Transform3D(Basis.from_scale(Vector3(1.0, 1.15, 0.9)), Vector3(0.12, 1.32, -0.32)), 0.2, 12, 16)
			g.cylinder(Transform3D(Basis.IDENTITY, Vector3(0.12, 1.57, -0.32)), 0.03, 0.06, 0.1, 10)), _m(0x8a5a32, 0.95))
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_sack_tie", func(g: Geo) -> void:
			g.torus(Transform3D(Basis.IDENTITY, Vector3(0.12, 1.545, -0.32)), 0.045, 0.012, 16, 6)), _m(0xd8b040, 0.4))
	if look.get("_ribbon", false):   # gold gift ribbon: a bow on the chest with two tails
		f.add_piece("DEF-spine.002", Transform3D.IDENTITY, Parts._mesh("xmas_bow", func(g: Geo) -> void:
			for s in [1.0, -1.0]:
				g.sphere(Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.5)) * Basis.from_scale(Vector3(1.5, 0.8, 0.5)), Vector3(s * 0.07, 1.34, 0.15)), 0.05, 8, 10)
				g.box(Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.35)), Vector3(s * 0.04, 1.26, 0.15)), Vector3(0.03, 0.12, 0.01))
			g.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 1.34, 0.16)), 0.025, 8, 10)), _m(0xe8b830, 0.35))
	if look.get("_snowflake", false):   # a glowing snowflake emblem on the chest
		f.add_piece("DEF-spine.002", Transform3D.IDENTITY, Parts._mesh("xmas_flake", func(g: Geo) -> void:
			for k in 3:
				g.box(Transform3D(Basis.from_euler(Vector3(0, 0, k * PI / 3.0)), Vector3(0, 1.3, 0.14)), Vector3(0.012, 0.13, 0.008))
				for e in [-1.0, 1.0]:
					var rot := Basis.from_euler(Vector3(0, 0, k * PI / 3.0))
					g.box(Transform3D(rot * Basis.from_euler(Vector3(0, 0, 0.7)), Vector3(0, 1.3, 0.14) + rot * Vector3(0, e * 0.045, 0)), Vector3(0.008, 0.04, 0.008))), _m(0xe8f8ff, 0.3, 2.0))
	if look.get("_crown", false):   # ice crown: a pale band with tall clear-blue spikes
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_crown", func(g: Geo) -> void:
			g.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.14, -0.005)), 0.118, 0.112, 0.035, 24)
			for i in 9:
				var ang := -1.4 + float(i) / 8.0 * 2.8
				g.spike(Vector3(sin(ang) * 0.115, 0.155, cos(ang) * 0.115 - 0.005), 0.06 + 0.06 * float(i == 4) + 0.02 * float(i % 2 == 0), 0.016, Vector3(sin(ang) * 0.12, 1, cos(ang) * 0.12))), _m(0xbfeeff, 0.1, 0.6))
	if look.get("_long_cape", false):   # a long royal cape to the ground, ice-blue lining showing at the edges
		f.cape = f.add_piece("DEF-spine.003", Transform3D(Basis.from_euler(Vector3(0.05, 0, 0)), Vector3(0, 1.47, -0.16)), Parts._mesh("xmas_cape", func(g: Geo) -> void:
			g.sheet(Transform3D.IDENTITY, 0.78, 1.42, 8, 12)), Parts.material(Color.hex(0x101e48ff), 0.7, 0.0, true))
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_mantle", func(g: Geo) -> void:
			for i in 16:   # white fur mantle round the shoulders
				var ang := -1.9 + i / 15.0 * 3.8
				g.sphere(Transform3D(Basis.IDENTITY, Vector3(sin(ang) * 0.2, 1.46, cos(ang) * 0.13 - 0.03)), 0.05, 6, 8)), _m(0xf4f8fc, 0.95))
	if look.get("_storm", false):
		var ice := _ice(1.4)
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_horns", func(g: Geo) -> void:
			for s in [1.0, -1.0]:
				g.spike(Vector3(s * 0.07, 0.15, -0.01), 0.2, 0.022, Vector3(s * 0.45, 1.0, -0.55))
				g.spike(Vector3(s * 0.09, 0.11, -0.03), 0.13, 0.016, Vector3(s * 0.9, 0.6, -0.5))), ice)
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_storm", func(g: Geo) -> void:
			for s in [1.0, -1.0]:
				for k in 4:   # shoulder crystal clusters
					g.spike(Vector3(s * (0.17 + k * 0.03), 1.47, -0.02 + (k % 2) * 0.03), 0.16 + 0.06 * float(k == 1), 0.03, Vector3(s * (0.4 + k * 0.2), 1.0, -0.2 + k * 0.1))
				for k in 4:   # ice wings: long flat blades fanning up and out from the shoulder blades
					g.spike(Vector3(s * 0.08, 1.36 - k * 0.04, -0.16), 0.95 + 0.3 * float(k < 2) - k * 0.1, 0.06, Vector3(s * (0.55 + k * 0.4), 1.0 - k * 0.35, -0.35))
			for i in 9:   # orbiting shards
				var ang := float(i) / 9.0 * TAU
				var c := Vector3(sin(ang) * 0.55, 1.05 + 0.35 * sin(ang * 2.0), cos(ang) * 0.42)
				g.spike(c, 0.12 + 0.05 * float(i % 3), 0.028, Vector3(sin(ang + 1.2), 0.6, cos(ang + 1.2)))), ice)
	if look.get("_crystal", false):
		var ice := _ice(0.9)
		var white := _m(0xf2fbff, 0.15, 0.4, 0.9)
		f.add_piece("DEF-head", Hair.HEAD_SPACE, Parts._mesh("xmas_crown3", func(g: Geo) -> void:
			for i in 11:
				var ang := -1.6 + float(i) / 10.0 * 3.2
				g.spike(Vector3(sin(ang) * 0.1, 0.13, cos(ang) * 0.1 - 0.01), 0.1 + 0.08 * float(i == 5) + 0.04 * float(i % 2), 0.02, Vector3(sin(ang) * 0.3, 1, cos(ang) * 0.3 - 0.2))), ice)
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_plates", func(g: Geo) -> void:
			var r := RandomNumberGenerator.new(); r.seed = 7
			for s in [1.0, -1.0]:
				for k in 6:   # jagged shoulder and collar crystals
					g.spike(Vector3(s * (0.12 + k * 0.035), 1.45 + r.randf() * 0.03, -0.05 + r.randf() * 0.08), 0.14 + r.randf() * 0.14, 0.035, Vector3(s * (0.3 + r.randf() * 0.6), 1.0, r.randf_range(-0.4, 0.3)))
			for k in 12:   # a ridge of plates down the back
				var y := 1.45 - k * 0.05
				g.spike(Vector3(r.randf_range(-0.08, 0.08), y, -0.13), 0.12 + r.randf() * 0.1, 0.03, Vector3(r.randf_range(-0.4, 0.4), 0.5, -1.0))), ice)
		f.add_piece("DEF-spine.002", Transform3D.IDENTITY, Parts._mesh("xmas_chest", func(g: Geo) -> void:
			var r := RandomNumberGenerator.new(); r.seed = 11
			for k in 10:   # angular ice plates over the chest
				var x := r.randf_range(-0.12, 0.12); var y := r.randf_range(1.12, 1.36)
				g.box(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.4, 0.4), r.randf_range(-0.8, 0.8))), Vector3(x, y, 0.15 - absf(x) * 0.3)), Vector3(0.06 + r.randf() * 0.05, 0.08 + r.randf() * 0.06, 0.018))), white)
		for s in [1, -1]:
			var side := "L" if s > 0 else "R"
			f.add_piece("DEF-forearm." + side, Transform3D.IDENTITY, Parts._mesh("xmas_fore%d" % s, func(g: Geo) -> void:
				for k in 4:   # crystal fins along the forearm
					g.spike(Vector3(s * (0.5 + k * 0.045), 1.47, -0.03), 0.09 + 0.03 * float(k % 2), 0.022, Vector3(s * 0.3, 1.0, -0.4))), ice)
			f.add_piece("DEF-thigh." + side, Transform3D.IDENTITY, Parts._mesh("xmas_thigh%d" % s, func(g: Geo) -> void:
				var r := RandomNumberGenerator.new(); r.seed = 20 + s
				for k in 5:   # jagged plates down the outer thigh
					g.spike(Vector3(s * 0.15, 0.86 - k * 0.07, 0.02 + r.randf_range(-0.04, 0.04)), 0.08 + r.randf() * 0.07, 0.026, Vector3(s * 0.9, 0.35, r.randf_range(-0.3, 0.5)))
				for k in 3:   # angular plates over the front of the thigh
					g.box(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), 0.0, r.randf_range(-0.5, 0.5))), Vector3(s * 0.1, 0.82 - k * 0.1, 0.085)), Vector3(0.06, 0.08, 0.016))), white)
			f.add_piece("DEF-shin." + side, Transform3D.IDENTITY, Parts._mesh("xmas_shin%d" % s, func(g: Geo) -> void:
				for k in 4:   # a crystal ridge down the shin and spikes at the knee
					g.spike(Vector3(s * 0.1, 0.42 - k * 0.08, 0.075), 0.07 + 0.03 * float(k == 0), 0.022, Vector3(s * 0.25, 0.4, 1.0))
				g.spike(Vector3(s * 0.12, 0.5, 0.06), 0.13, 0.03, Vector3(s * 0.6, 0.6, 0.8))), ice)
		# custom ice aura instead of the standard flame shell: a jagged crystal halo behind the shoulders
		f.add_piece("DEF-spine.003", Transform3D.IDENTITY, Parts._mesh("xmas_halo", func(g: Geo) -> void:
			for i in 16:
				var ang := float(i) / 16.0 * TAU
				var d := Vector3(cos(ang), sin(ang), -0.15)
				g.spike(Vector3(0, 1.48, -0.24) + d * 0.2, 0.16 + 0.12 * float(i % 2) + 0.06 * float(i % 4 == 0), 0.03, d)), _ice(2.2))
## The body's front surface (rest pose, model space) at height y on the centre line: where a belt buckle sits.
func _front_z(f: Fighter, y: float) -> float:
	var v: PackedVector3Array = f.body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var z := 0.12
	for p in v:
		if absf(p.x) < 0.035 and absf(p.y - y) < 0.03: z = maxf(z, p.z)
	return z

## Grandpa's coat from the outfit skirt: straight instead of an A-line flare, plus white fur trim tubes along the
## hem and the front edge, skinned with the skirt's own bones and weights so they follow the thighs.
## shortcut: reshapes Skirt's 9 x 33 grid in place; a real coat part should be its own mesh with a split front.
func _straight_coat(f: Fighter) -> void:
	if f.skirt.is_empty(): return
	var mi: MeshInstance3D = f.skirt[0]
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var C := Skirt.COLS + 1
	for i in v.size():
		var t := float(i / C) / Skirt.ROWS
		var a := TAU * float(i % C) / Skirt.COLS
		if t >= 0.2:   # below the hips: keep the hip girth all the way down (no flare), a touch fuller at the front
			var rx := 0.25 + 0.012 * t; var rz := 0.165 + 0.02 * t * maxf(0.0, cos(a))
			v[i] = Vector3(sin(a) * rx, v[i].y, -0.035 + cos(a) * rz)
			n[i] = Vector3(sin(a) * rz, 0.0, cos(a) * rx).normalized()
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	mi.material_override = Parts.material(Color.hex(0xb4161eff), 0.85, 0.0, true)
	var hem: Array = []; var front: Array = []
	for c in C: hem.append(Skirt.ROWS * C + c)
	for r in range(1, Skirt.ROWS + 1): front.append(r * C)
	for line: Array in [hem, front]:
		var trim := MeshInstance3D.new()
		trim.mesh = _skinned_tube(arr, line, 0.028 if line == hem else 0.022, line == front)
		trim.skin = mi.skin
		trim.material_override = _m(0xf6f4ee, 0.95)
		mi.add_sibling(trim)
		trim.skeleton = trim.get_path_to(f.skeleton)
		trim.transform = mi.transform

## A round tube through the given vertices of a skinned grid, each ring carrying its vertex's bones and weights.
func _skinned_tube(arr: Array, ids: Array, rad: float, push_out: bool) -> ArrayMesh:
	var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var sw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var verts := PackedVector3Array(); var norms := PackedVector3Array(); var idx := PackedInt32Array()
	var bones := PackedInt32Array(); var wts := PackedFloat32Array()
	var SIDES := 6
	for k in ids.size():
		var i: int = ids[k]
		var p := sv[i]
		var out := Vector3(p.x, 0, p.z + 0.035).normalized()
		if push_out: p += out * rad * 0.6
		var nxt: Vector3 = sv[ids[mini(k + 1, ids.size() - 1)]]; var prv: Vector3 = sv[ids[maxi(k - 1, 0)]]
		var tan := (nxt - prv).normalized()
		var side := tan.cross(Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(tan).normalized()
		for s in SIDES:
			var a := TAU * s / SIDES
			var d := side * cos(a) + up * sin(a)
			verts.append(p + d * rad); norms.append(d)
			bones.append_array([sb[i * 4], sb[i * 4 + 1], sb[i * 4 + 2], sb[i * 4 + 3]])
			wts.append_array([sw[i * 4], sw[i * 4 + 1], sw[i * 4 + 2], sw[i * 4 + 3]])
	for k in ids.size() - 1:
		for s in SIDES:
			var a0 := k * SIDES + s; var a1 := k * SIDES + (s + 1) % SIDES
			idx.append_array([a0, a1, a0 + SIDES, a1, a1 + SIDES, a0 + SIDES])
	var out_arr := []
	out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = verts; out_arr[Mesh.ARRAY_NORMAL] = norms; out_arr[Mesh.ARRAY_INDEX] = idx
	out_arr[Mesh.ARRAY_BONES] = bones; out_arr[Mesh.ARRAY_WEIGHTS] = wts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
	return m

func _process(dt: float) -> void:
	for f in fighters:
		if f.has_meta("posed"):   # update() advances the AnimationTree by hand even when inactive: keep the held frame
			if f.form_aura != null: f.form_aura.update(dt)
		else:
			f.update(dt, {"speed": 0.0, "onGround": true})

## A bone's world position in the held pose.
func _bone(f: Fighter, bone: String) -> Vector3:
	return f.skeleton.global_transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone(bone)).origin

## Things held in the hands, placed where the posed hands actually are (after the pose is on the skeleton).
func _hand_props() -> void:
	for f in fighters:
		var l := f.look
		var k := f.body.scale.y
		if l.get("_staff", false):   # Grandpa's staff: upright from the ground through his right hand, ice-crystal top
			var h := _bone(f, "DEF-hand.R") + f.global_basis.z * 0.04
			var b := _builder(Vector3(h.x, f.global_position.y, h.z))
			var top := h.y - f.global_position.y + 0.35
			b.cyl(0.018, 0.024, top, b.mat(0x8a5a2e, {"rough": 0.8}), 0, top * 0.5, 0, null, 10)
			b.sphere(0.05, b.mat(0xbfefff, {"emissive": 0x7fd8ff, "glow": 1.2, "rough": 0.1}), 0, top + 0.04, 0, null, 12)
		if l.get("_sceptre", false):   # ice sceptre held upright in the right hand
			var h := _bone(f, "DEF-hand.R") + f.global_basis.z * 0.04
			var b := _builder(h)
			b.cyl(0.016 * k, 0.016 * k, 1.3 * k, b.mat(0xd8f4ff, {"emissive": 0x6fd8ff, "glow": 0.6, "rough": 0.1, "metal": 0.4}), 0, 0.1 * k, 0, null, 10)
			for i in 6:   # crystal head
				var ang := i * TAU / 6.0
				var sp := b.cone(0.035 * k, 0.26 * k, b.mat(0xbfefff, {"emissive": 0x7fe0ff, "glow": 1.4, "rough": 0.05, "opacity": 0.85}), cos(ang) * 0.03 * k, 0.86 * k, sin(ang) * 0.03 * k, null, 6)
				sp.basis = Basis(Vector3(-sin(ang), 0, cos(ang)), 0.35)
			b.cone(0.05 * k, 0.4 * k, b.mat(0xe8fbff, {"emissive": 0x9fe8ff, "glow": 1.8, "rough": 0.05}), 0, 0.95 * k, 0, null, 6)
		if l.get("_hold", false):   # a wrapped gift held in both hands
			var hy := (_bone(f, "DEF-hand.L").y + _bone(f, "DEF-hand.R").y) * 0.5
			var c := Vector3(f.global_position.x, hy - 0.14, f.global_position.z) + f.global_basis.z * 0.3   # centred in front of the body
			_gift(c, Vector3(0.28, 0.24, 0.28), 0xf2f2f2, 0xc8202a, f.rotation.y)

# ------------------------------------------------------------------------------------------------ props (builder primitives)
func _builder(at: Vector3) -> WorldLandmarks.Builder:
	var g := Node3D.new()
	g.position = at
	add_child(g)
	return WorldLandmarks.Builder.new(g, zone, {"x": at.x, "z": at.z})

## A fir from branch clusters: whorls of drooping branch cones round a dark core, wrap-lit so the undersides stay
## green, lights at the branch tips, baubles hanging under them, a star on top.
func _tree(at: Vector3) -> void:
	var b := _builder(at)
	b.cyl(0.45, 0.6, 2.0, b.mat(0x5a3a22, {"rough": 0.9}), 0, 1.0, 0)
	var greens := [b.mat(0x2f7440, {"rough": 0.85, "wrap": true}), b.mat(0x27663a, {"rough": 0.85, "wrap": true}), b.mat(0x357c48, {"rough": 0.85, "wrap": true})]
	var snow := b.mat(0xf4f8fc, {"rough": 0.9, "wrap": true})
	b.cone(1.9, 10.2, b.mat(0x1f5530, {"rough": 0.9, "wrap": true}), 0, 1.4 + 5.1, 0, null, 16)   # dark core
	var cols := [0xff3030, 0xffd040, 0x40a0ff, 0x40ff70, 0xffffff]
	var lm: Array = cols.map(func(c: int) -> StandardMaterial3D: return b.mat(c, {"emissive": c, "glow": 2.5}))
	var bm := [b.mat(0xc8202a, {"metal": 0.7, "rough": 0.2}), b.mat(0xe0b040, {"metal": 0.8, "rough": 0.2}), b.mat(0x2a60c8, {"metal": 0.7, "rough": 0.2})]
	var whorls := 10
	var n := 0
	for w in whorls:
		var k := float(w) / (whorls - 1)
		var y := 1.6 + k * 8.8
		var reach := lerpf(4.1, 0.7, k)
		var count := int(lerpf(11, 5, k))
		for i in count:
			var ang := (i + 0.5 * (w % 2)) * TAU / count
			var droop := lerpf(0.42, 0.2, k)
			var d := Vector3(cos(ang) * cos(droop), -sin(droop), sin(ang) * cos(droop))
			var br := b.cone(lerpf(0.75, 0.32, k), reach, greens[(i + w) % 3], 0, 0, 0, null, 7)
			br.basis = Basis(Quaternion(Vector3.UP, d))
			br.position = Vector3(0, y, 0) + d * reach * 0.5
			var tip := Vector3(0, y, 0) + d * reach * 0.92
			if w % 2 == 0 and i % 2 == 0:   # snow resting on the upper side of some branches
				var sp := Vector3(0, y, 0) + d * reach * 0.5 + Vector3(0, lerpf(0.75, 0.32, k) * 0.5 + 0.02, 0)
				var sn := b.sphere(0.22, snow, sp.x, sp.y, sp.z, null, 8)
				sn.scale = Vector3(1.8, 0.4, 1.8)
			b.sphere(0.1, lm[n % lm.size()], tip.x, tip.y + 0.08, tip.z, null, 8)
			var mid := Vector3(0, y, 0) + d * reach * 0.6
			b.sphere(0.09, lm[(n + 2) % lm.size()], mid.x, mid.y + 0.16, mid.z, null, 8)
			if (i + w) % 3 == 0:
				b.sphere(0.22, bm[n % 3], tip.x * 0.85, tip.y - 0.32, tip.z * 0.85, null, 12)
			n += 1
	# star: two crossed five-point stars (box rays) and a bright core
	var gold := b.mat(0xffd84a, {"emissive": 0xffc830, "glow": 3.0, "metal": 0.5})
	for plane in 2:
		for i in 5:
			var ray := b.box(0.28, 1.1, 0.12, gold, 0, 11.75, 0)
			ray.basis = Basis(Vector3.UP, plane * PI / 2.0) * Basis(Vector3(0, 0, 1), i * TAU / 5.0)
			ray.position += ray.basis.y * 0.45
	b.sphere(0.3, gold, 0, 11.75, 0)
	var glow := OmniLight3D.new(); glow.light_color = Color(1.0, 0.85, 0.5); glow.light_energy = 3.0; glow.omni_range = 14.0
	glow.position = Vector3(0, 5.0, 0); b.g.add_child(glow)
	var top := OmniLight3D.new(); top.light_color = Color(1.0, 0.85, 0.4); top.light_energy = 2.0; top.omni_range = 6.0
	top.position = Vector3(0, 11.7, 0); b.g.add_child(top)

func _gift(at: Vector3, size: Vector3, box_col: int, ribbon_col: int, rot := 0.0) -> void:
	var b := _builder(at)
	b.g.rotation.y = rot
	var bm := b.mat(box_col, {"rough": 0.5}); var rm := b.mat(ribbon_col, {"rough": 0.3, "metal": 0.3})
	b.box(size.x, size.y, size.z, bm, 0, size.y * 0.5, 0)
	b.box(size.x + 0.02, size.y + 0.02, size.z * 0.18, rm, 0, size.y * 0.5, 0)
	b.box(size.x * 0.18, size.y + 0.02, size.z + 0.02, rm, 0, size.y * 0.5, 0)
	for s in [1.0, -1.0]:
		var loop := b.torus(size.x * 0.14, size.x * 0.035, rm, s * size.x * 0.12, size.y + size.x * 0.1, 0)
		loop.basis = Basis(Vector3(0, 0, 1), PI / 2.0 - s * 0.5) * Basis(Vector3(1, 0, 0), PI / 2.0)

func _snowman(at: Vector3, yaw: float) -> void:
	var b := _builder(at)
	b.g.rotation.y = yaw
	var snow := b.mat(0xf6f9fc, {"rough": 0.95, "wrap": true})
	b.sphere(0.85, snow, 0, 0.75, 0)
	b.sphere(0.62, snow, 0, 1.95, 0)
	b.sphere(0.44, snow, 0, 2.85, 0)
	var coal := b.mat(0x18181a, {"rough": 0.8})
	for s in [1.0, -1.0]:
		b.sphere(0.055, coal, s * 0.15, 2.95, 0.39, null, 8)
		var arm := b.cyl(0.035, 0.05, 1.1, b.mat(0x4a3020, {"rough": 0.9}), s * 0.95, 2.2, 0, null, 6)
		arm.basis = Basis(Vector3(0, 0, 1), s * 1.0)
	for i in 3:
		b.sphere(0.06, coal, 0, 1.7 + i * 0.25, 0.6 - absf(i - 1.0) * 0.03, null, 8)
	var nose := b.cone(0.07, 0.4, b.mat(0xf07a1a), 0, 2.85, 0.6, null, 10)
	nose.basis = Basis(Vector3(1, 0, 0), PI / 2.0)
	var scarf := b.mat(0xc8202a, {"rough": 0.9})
	b.torus(0.42, 0.09, scarf, 0, 2.45, 0)
	b.box(0.18, 0.55, 0.07, scarf, 0.25, 2.2, 0.38)
	var hat := b.mat(0x1a1a1e, {"rough": 0.5})
	b.cyl(0.42, 0.42, 0.05, hat, 0, 3.2, 0)
	b.cyl(0.28, 0.28, 0.5, hat, 0, 3.45, 0)
	b.cyl(0.285, 0.285, 0.09, scarf, 0, 3.27, 0)

func _lamp(at: Vector3, face_yaw: float) -> void:
	var b := _builder(at)
	b.g.rotation.y = face_yaw
	b.cyl(0.12, 0.16, 5.0, b.mat(0x40444c, {"metal": 0.6, "rough": 0.4}), 0, 2.5, 0, null, 8)
	b.sphere(0.45, b.mat(0xfff0c8, {"emissive": 0xffd890, "glow": 1.5}), 0, 5.2, 0)
	var wreath := b.torus(0.48, 0.14, b.mat(0x1f5a2e, {"rough": 0.9}), 0, 3.6, 0.22)
	wreath.basis = Basis(Vector3(1, 0, 0), PI / 2.0)
	for i in 8:
		var ang := i * TAU / 8.0
		b.sphere(0.07, b.mat(0xd8202a, {"emissive": 0xa01010, "glow": 0.6}), cos(ang) * 0.48, 3.6 + sin(ang) * 0.48, 0.36, null, 8)
	var red := b.mat(0xc8202a, {"rough": 0.4})
	for s in [1.0, -1.0]:
		var bow := b.sphere(0.12, red, s * 0.12, 3.12, 0.36, null, 8)
		bow.scale = Vector3(1.4, 0.8, 0.5)
	var lp := OmniLight3D.new(); lp.light_color = Color(1.0, 0.85, 0.6); lp.light_energy = 1.2; lp.omni_range = 7.0
	lp.position = Vector3(0, 5.0, 0); b.g.add_child(lp)

## The gift-hunt pickup: the story view's quest crate recoloured as a wrapped present, with its glow, light and
## a beam of light (story_view's objective beam, red-gold).
func _gift_pickup(at: Vector3) -> Node3D:
	var g := Node3D.new()
	g.position = at + Vector3(0, 0.55, 0)
	add_child(g)
	var crate := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.9, 0.7, 0.9)
	crate.mesh = bm; crate.material_override = _m(0xd02030, 0.5, 0.35); crate.position.y = -0.25
	crate.rotation.y = 0.5
	g.add_child(crate)
	var rm := _m(0xffd040, 0.3, 1.6)
	for k in 2:
		var strip := MeshInstance3D.new(); var sm := BoxMesh.new()
		sm.size = Vector3(0.92, 0.72, 0.16) if k == 0 else Vector3(0.16, 0.72, 0.92)
		strip.mesh = sm; strip.material_override = rm
		crate.add_child(strip)
	for s in [1.0, -1.0]:
		var loop := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.08; tm.outer_radius = 0.14
		loop.mesh = tm; loop.material_override = rm; loop.position = Vector3(s * 0.1, 0.42, 0)
		loop.basis = Basis(Vector3(0, 0, 1), PI / 2.0 - s * 0.5) * Basis(Vector3(1, 0, 0), PI / 2.0)
		crate.add_child(loop)
	var glow := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(2.6, 2.6)
	var gm := ShaderMaterial.new(); gm.shader = preload("res://fx/shaders/glow_point.gdshader"); gm.set_shader_parameter("tint", Color(1.0, 0.4, 0.35))
	q.material = gm; glow.mesh = q; glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(glow)
	var light := OmniLight3D.new(); light.light_color = Color(1.0, 0.55, 0.45); light.light_energy = 1.6; light.omni_range = 5.0
	g.add_child(light)
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.35; cyl.bottom_radius = 0.35; cyl.height = 120.0; cyl.radial_segments = 24; cyl.cap_top = false; cyl.cap_bottom = false
	var beam := MeshInstance3D.new(); beam.mesh = cyl; beam.position.y = 60.0
	var em := ShaderMaterial.new(); em.shader = preload("res://fx/shaders/energy.gdshader"); beam.material_override = em
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.set_instance_shader_parameter("energy_color", Color("#ff5a4a"))
	beam.set_instance_shader_parameter("strength", 0.3)
	g.add_child(beam)
	var tag := Label3D.new(); tag.text = "Lost gift"; tag.modulate = Color("#ffe08a"); tag.font_size = 34; tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.no_depth_test = true; tag.pixel_size = 0.014; tag.position.y = 2.4
	g.add_child(tag)
	return g

# ------------------------------------------------------------------------------------------------ scenes
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	_form_looks()
	var cam := Camera3D.new()
	cam.far = 4000
	add_child(cam)
	cam.make_current()
	match str(args.scene):
		"plaza": _plaza(cam, int(args.angle))
		"gift": _gift_hunt(cam)
		"outfits": _outfits(cam, int(args.angle))
		"grandpa": _grandpa(cam)
		"king": _king(cam)
	for i in 3:
		await get_tree().process_frame
	_hand_props()
	if args.shot != "":
		await get_tree().create_timer(5.0 if args.scene in ["plaza", "gift"] else 2.5).timeout
		get_viewport().get_texture().get_image().save_png(args.shot)
		print("saved ", args.shot)
		get_tree().quit()

func _world(cam: Camera3D) -> Node3D:
	var world: Node3D = load("res://world/world_view.gd").build(ZONE, "high")
	add_child(world)
	zone = world.get_meta("zone")
	for l: Dictionary in zone.landmarks:
		if str(l.get("name", "")) == "Snowpeak Village":
			town = Vector2(float(l.x), float(l.z))
	if world.has_meta("stream"): (world.get_meta("stream") as TerrainStream).target = cam
	if world.has_meta("towns"): (world.get_meta("towns") as TownStream).update_around(cam.global_position)
	_snow_cover(world)
	return world

## Preview only: the Earth hills round Snowpeak are drawn as grass (the planet's baked surface puts snow only above
## snowLine 135 m). Paint grass, dirt and forest ground with the snow scan and frost the trees' leaves.
## shortcut: whole-planet override in this view; the real build needs the area's snowLine/ground applied to the hills.
func _snow_cover(world: Node3D) -> void:
	var mats := {}
	if world.has_meta("stream"): mats[(world.get_meta("stream") as TerrainStream)._mat] = true
	for mi: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm is ShaderMaterial and (sm as ShaderMaterial).shader == WorldTerrain.SHADER: mats[sm] = true
		if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == WorldTerrain.SHADER: mats[mi.material_override] = true
	var sh := Shader.new()   # in-memory copy: one roughness for every layer (the snow layer's 0.55 drew a seam), relief on slopes
	sh.code = WorldTerrain.SHADER.code.replace("rough = (0.95 * w.r + 0.92 * w.g + 0.85 * w.b + 0.9 * w.a + 0.55 * snow) / sum;", "rough = 0.72;") \
		.replace("albedo *= mix(0.86, 1.12, macro);", "albedo *= mix(0.9, 1.06, macro) * mix(vec3(1.0), vec3(0.8, 0.86, 0.96), steep);")
	for m: ShaderMaterial in mats:
		m.shader = sh
		for kind in ["grass", "dirt", "forest"]:
			m.set_shader_parameter(kind + "_albedo", m.get_shader_parameter("snow_albedo"))
			m.set_shader_parameter(kind + "_normal", m.get_shader_parameter("snow_normal"))
			m.set_shader_parameter(kind + "_color", m.get_shader_parameter("snow_color"))
		for kind in ["grass", "dirt"]:
			m.set_shader_parameter(kind + "_tint", Color(1, 1, 1))
		# the hills are steep enough that the shader draws them as rock: snow over the rock too, a little bluer
		m.set_shader_parameter("rock_albedo", m.get_shader_parameter("snow_albedo"))
		m.set_shader_parameter("rock_normal", m.get_shader_parameter("snow_normal"))
		m.set_shader_parameter("rock_tint", Color(1, 1, 1))
	for mm: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := mm.multimesh.mesh if mm.multimesh != null else null
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			if sm is ShaderMaterial and (sm as ShaderMaterial).get_shader_parameter("leaf_color") != null:
				(sm as ShaderMaterial).set_shader_parameter("leaf_color", Color(0.78, 0.86, 0.88))

## Town-local (x, z) -> map position on the ground.
func _ground(x: float, z: float) -> Vector3:
	return Vector3(x + town.x, zone.height_at(x + town.x, z + town.y), z + town.y)

func _plaza(cam: Camera3D, angle: int) -> void:
	var views := [   # camera, look-at (town-local, heights above the plaza)
		[Vector3(4.0, 2.0, -27.0), Vector3(-7.0, 5.0, -8.0)],
		[Vector3(-1.5, 1.5, -17.5), Vector3(-7.5, 2.2, -8.0)],
		[Vector3(-20.0, 3.0, -29.5), Vector3(-10.0, 4.5, -5.0)],
	]
	var v: Array = views[clampi(angle, 0, 2)]
	var world := _world(cam)
	var y := _ground(TREE.x, TREE.y).y
	var o := Vector3(town.x, y, town.y)
	cam.position = o + v[0]
	if world.has_meta("towns"): (world.get_meta("towns") as TownStream).update_around(cam.global_position)
	cam.look_at(o + v[1])
	cam.fov = 52 if angle == 2 else 62   # dusk view: tighter, no cabin wall at the frame edge
	_tree(_ground(TREE.x, TREE.y))
	var gifts := [[-6.0, -10.5, Vector3(1.1, 0.8, 1.1), 0xc8202a, 0xffd040], [-6.6, -7.2, Vector3(0.8, 0.6, 0.8), 0x2a7a3c, 0xf2f2f2],
		[-11.8, -11.4, Vector3(1.3, 0.9, 0.9), 0x2a60c8, 0xf2f2f2], [-7.4, -12.0, Vector3(0.7, 1.0, 0.7), 0xf2f2f2, 0xc8202a],
		[-5.6, -8.9, Vector3(0.6, 0.45, 0.6), 0xe0b040, 0xc8202a], [-12.4, -7.0, Vector3(0.9, 0.7, 0.9), 0x8a2ac8, 0xffd040]]
	for i in gifts.size():
		var gf: Array = gifts[i]
		_gift(_ground(gf[0], gf[1]), gf[2], gf[3], gf[4], i * 0.7)
	_snowman(_ground(5.5, -12.0), -0.5)
	for zz in [-18.0, -34.0, -50.0]:
		_lamp(_ground(-4.0, zz), PI / 2.0)
		_lamp(_ground(4.0, zz), -PI / 2.0)
	var looks := outfits()
	_fighter(grandpa(), _ground(-6.0, -11.6), 2.5)
	_fighter(looks[1][1], _ground(-8.2, -14.2), 2.7)
	_fighter(looks[0][1], _ground(-3.2, -12.8), 2.4)
	_fighter(looks[2][1], _ground(-12.6, -12.4), 1.2)
	_fighter(looks[3][1], _ground(-10.6, -14.6), 2.8)
	for f in fighters: f.set_terrain(zone)
	if angle == 2: _dusk(world)

## Dusk: dim the sun and sky so the lights read.
func _dusk(world: Node3D) -> void:
	for sun: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
		sun.light_energy *= 0.25
	for we: WorldEnvironment in world.find_children("*", "WorldEnvironment", true, false):
		we.environment.ambient_light_energy *= 0.4
		we.environment.background_energy_multiplier *= 0.35

func _gift_hunt(cam: Camera3D) -> void:
	cam.position = Vector3(0, 0, 0)
	var world := _world(cam)
	# a real hill outside the village: the 23 m knoll 225 m out to the north-west (town-local bearing 330 deg)
	var dir := Vector2(cos(deg_to_rad(330.0)), sin(deg_to_rad(330.0)))
	var best := 0.0
	var spot := Vector2.ZERO
	for d in range(190, 250, 2):
		var p := dir * float(d)
		if _ground(p.x, p.y).y > best: best = _ground(p.x, p.y).y; spot = p
	var gp := _ground(spot.x, spot.y)
	_gift_pickup(gp)
	var side := Vector2(-dir.y, dir.x)
	var me := spot - dir * 5.0 - side * 2.4   # the player a few steps below the top, walking up to it
	var pp := _ground(me.x, me.y)
	var p := _fighter(outfits()[0][1].merged({"_pose": ["Walk", 0.3]}, true), pp, atan2(dir.x, dir.y) + 0.35)
	p.set_terrain(zone)
	var c := spot - dir * 9.0 + side * 1.0
	cam.position = _ground(c.x, c.y) + Vector3(0, 2.2, 0)
	cam.look_at(gp + Vector3(0, 1.6, 0))
	cam.fov = 58
	# daylight on the slope: the sun from behind the camera's shoulder (the area's sun sat behind the hill)
	var view := (gp - cam.position).normalized()
	for sun: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
		sun.global_basis = Basis.looking_at(Vector3(view.x + 0.4 * side.x, -0.75, view.z + 0.4 * side.y).normalized())
	if world.has_meta("towns"): (world.get_meta("towns") as TownStream).update_around(cam.global_position)
	print("gift at ", gp, " player ", pp)

## White-and-ice studio: snow floor, pale sky colour and falling snow (the game's WorldWeather).
func _studio(cam: Camera3D, dark := false) -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.1, 0.14, 0.24) if dark else Color(0.62, 0.72, 0.84)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.55, 0.64)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 28, 0); sun.shadow_enabled = true; sun.light_energy = 1.1; add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-20, -150, 0); fill.light_energy = 0.35; add_child(fill)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200)
	floor.mesh = pm; floor.material_override = _m(0x5a6a84 if dark else 0xc8d2de, 0.95)
	env.environment.glow_enabled = dark; add_child(floor)
	var w := WorldWeather.create({"type": "snow", "density": 0.6})
	add_child(w)

func _label(text: String, pos: Vector3, size := 0.003) -> void:
	var l := Label3D.new(); l.text = text; l.font_size = 40; l.pixel_size = size; l.modulate = Color(0.12, 0.16, 0.24)
	l.outline_size = 0; l.position = pos + Vector3(0, 0.12, 0); l.rotation.x = -0.25
	add_child(l)

func _outfits(cam: Camera3D, angle: int) -> void:
	_studio(cam)
	var looks := outfits()
	for i in looks.size():
		var x := (i - 2) * 1.35
		_fighter(looks[i][1], Vector3(x, 0, 0), 0.0 if angle == 0 else 0.6)
		_label(looks[i][0], Vector3(x, 0.02, 1.4))
	cam.fov = 26
	cam.position = Vector3(0, 1.3, 9.8)
	cam.look_at(Vector3(0, 0.8, 0))

func _grandpa(cam: Camera3D) -> void:
	_studio(cam)
	_fighter(grandpa(), Vector3(-0.75, 0, 0), 0.0)
	_fighter(grandpa(), Vector3(0.75, 0, 0), 1.0)
	_label("Grandpa Frost", Vector3(0, 0.02, 1.0))
	cam.fov = 25
	cam.position = Vector3(0, 1.25, 5.6)
	cam.look_at(Vector3(0, 1.0, 0))
	# gifts at his feet
	zone = null
	_gift(Vector3(-1.35, 0, 0.3), Vector3(0.4, 0.3, 0.4), 0xc8202a, 0xffd040, 0.4)
	_gift(Vector3(1.4, 0, 0.2), Vector3(0.35, 0.45, 0.35), 0x2a7a3c, 0xf2f2f2, -0.3)

## Phase 3's ice field: a glassy frozen disc, crystals breaking out of the ground round it and a low frost mist.
func _frost_field(at: Vector3, r: float) -> void:
	var b := _builder(at)
	b.cyl(r, r, 0.03, b.mat(0xcfefff, {"emissive": 0x5ac8f0, "glow": 0.25, "rough": 0.05, "metal": 0.3, "opacity": 0.6}), 0, 0.015, 0, null, 40)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var ice := b.mat(0xbfefff, {"emissive": 0x7fe0ff, "glow": 0.6, "rough": 0.05, "opacity": 0.85})
	for i in 22:
		var ang := float(i) / 22.0 * TAU + rng.randf() * 0.2
		var d := r * rng.randf_range(0.85, 1.1)
		var h := rng.randf_range(0.3, 0.9)
		var sp := b.cone(h * 0.18, h, ice, cos(ang) * d, h * 0.45, sin(ang) * d, null, 5)
		sp.basis = Basis(Vector3(-sin(ang), 0, cos(ang)), rng.randf_range(-0.5, -0.1))
	var gm := ShaderMaterial.new(); gm.shader = preload("res://fx/shaders/glow_point.gdshader"); gm.set_shader_parameter("tint", Color(0.55, 0.85, 1.0))
	for i in 7:   # frost mist: soft glow puffs low over the field
		var mist := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(2.6, 1.6); q.material = gm
		mist.mesh = q; mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := float(i) / 7.0 * TAU
		mist.position = Vector3(cos(ang) * r * 0.6, 0.5, sin(ang) * r * 0.6)
		b.g.add_child(mist)

func _king(cam: Camera3D) -> void:
	_studio(cam, true)
	_fighter(outfits()[0][1], Vector3(-4.6, 0, 0), 0.25)
	_label("Player (scale)", Vector3(-4.6, 0.02, 1.2), 0.004)
	_fighter(frost_king(1), Vector3(-2.9, 0, 0), 0.25)
	_label("Phase 1: the King", Vector3(-2.9, 0.02, 1.2), 0.004)
	_fighter(frost_king(2), Vector3(-0.6, 0, 0), 0.35, "SSJBlue")
	_label("Phase 2: storm armour", Vector3(-0.6, 0.02, 1.2), 0.004)
	_fighter(frost_king(3), Vector3(3.4, 0, -1.0), -0.2, "Giant")
	_frost_field(Vector3(3.4, 0, -1.0), 2.0)
	_label("Phase 3: crystal giant (x3)", Vector3(3.4, 0.02, 1.75), 0.004)
	cam.fov = 34
	cam.position = Vector3(0, 3.4, 14.5)
	cam.look_at(Vector3(0, 3.0, 0))
