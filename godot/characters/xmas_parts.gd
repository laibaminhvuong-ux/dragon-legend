class_name XmasParts
extends RefCounted
# Winter Festival character parts (0.0.9, task X2). Gear ids for look.costume, form_looks gear and the winter outfits'
# own "gear" list (Parts.gear passes every id here; field list at the top of outfits.gd). All original designs.
# Cheap static meshes cached in Parts._meshes; the only animated piece (ice_shards) spins in its shader (no script)
# and is hidden beyond SHARD_RANGE. Head pieces in Hair.HEAD_SPACE (head centre about (0, 0.06, 0), radius about
# 0.105, +Z is the face); body pieces in model rest space (T-pose, arms along ±X, hands at x ±0.8, y 1.44; +X = left).

const ICE_SHADER := preload("res://fx/shaders/ice_crystal.gdshader")
const SHARD_RANGE := 90.0   # m: orbiting shards are not drawn further away
const WHITE := 0xf6f4ee
const GOLD := 0xe0b040
static var _mats: Dictionary = {}

static func _m(key: String, build: Callable) -> ArrayMesh:
	return Parts._mesh("xmas_" + key, build)

static func _mat(hex: int, rough := 0.7, metal := 0.0, two := false) -> StandardMaterial3D:
	return Parts.material(Parts.hx(hex), rough, metal, two)

## Clear glowing ice (translucent: the cel pass leaves it as it is).
static func ice(hex := 0xbfefff, glow := 0.8, alpha := 0.82) -> StandardMaterial3D:
	var key := "%06x_%.2f_%.2f" % [hex, glow, alpha]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(Parts.hx(hex), alpha)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05; m.metallic = 0.3
		m.emission_enabled = true; m.emission = Parts.hx(hex); m.emission_energy_multiplier = glow
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

## The shared spinning-crystal material (fx/shaders/ice_crystal.gdshader, per-instance tint / spin).
static func crystal_material() -> ShaderMaterial:
	if not _mats.has("crystal_shader"):
		var m := ShaderMaterial.new()
		m.shader = ICE_SHADER
		_mats["crystal_shader"] = m
	return _mats["crystal_shader"]

static func _ink(mi: MeshInstance3D) -> MeshInstance3D:
	mi.set_meta("ink", true)
	return mi

static func _head(f: Fighter, key: String, mat: Material, build: Callable) -> MeshInstance3D:
	return f.add_piece("DEF-head", Hair.HEAD_SPACE, _m(key, build), mat)

static func gear(f: Fighter, id: String) -> void:
	match id:
		# ---------------------------------------------------------------- festival clothes and props
		"santa_hat":   # floppy cone flopping back to one side, white fur brim, pompom
			var pts := PackedVector3Array([Vector3(0, 0.1, -0.012), Vector3(0, 0.2, -0.03), Vector3(-0.03, 0.28, -0.07), Vector3(-0.1, 0.3, -0.12), Vector3(-0.15, 0.24, -0.14)])
			_ink(_head(f, "santa_hat", _mat(0xc41e2a, 0.85), func(g: Geo) -> void:
				g.tube(pts, 0.114, 0.014, 20, 18)))
			_ink(_head(f, "santa_hat_fur", _mat(WHITE, 0.95), func(g: Geo) -> void:
				g.torus(Transform3D(Basis.from_euler(Vector3(-0.2, 0, 0)) * Basis.from_scale(Vector3(1.0, 1.0, 1.1)), Vector3(0, 0.1, -0.01)), 0.116, 0.026, 32, 8)
				g.sphere(Transform3D(Basis.IDENTITY, pts[pts.size() - 1] + Vector3(-0.01, -0.02, 0)), 0.032, 8, 10)))
		"fur_ruff":   # thick white fur collar
			FaceGear.neckwear(f, "fur_collar", WHITE)
		"knit_scarf":
			FaceGear.neckwear(f, "scarf", 0xc8262e)
		"knit_flake", "snowflake_emblem":   # a snowflake on the chest: knitted white (sweater) or glowing ice (robe)
			var glow := id == "snowflake_emblem"
			var chest := Parts._fit(f, Vector3(0, 1.3, 0.0), Parts._sc(f, "shoulders"), Parts._sc(f, "chest"))
			f.add_piece("DEF-spine.003", chest, _m("flake", func(g: Geo) -> void:
				for k in 3:
					var rot := Basis.from_euler(Vector3(-0.2, 0, k * PI / 3.0))
					g.box(Transform3D(rot, Vector3(0, 1.3, 0.135)), Vector3(0.012, 0.13, 0.008))
					for e in [-1.0, 1.0]:
						for tip in [-1.0, 1.0]:
							g.box(Transform3D(rot * Basis.from_euler(Vector3(0, 0, tip * 0.7)), Vector3(0, 1.3, 0.136) + rot * Vector3(0, e * 0.045, 0)), Vector3(0.008, 0.04, 0.008))),
				ice(0xe8f8ff, 2.0, 0.95) if glow else _mat(0xf2f2ee, 0.95))
		"winter_cloak":   # a long white cloak with a fur mantle round the shoulders
			f.cape = f.add_piece("DEF-spine.003", Transform3D(Basis.from_euler(Vector3(0.05, 0, 0)), Vector3(0, 1.47, -0.16)), _m("cloak", func(g: Geo) -> void:
				g.sheet(Transform3D.IDENTITY, 0.62, 1.28, 8, 12)), _mat(0xf8fbff, 0.85, 0.0, true))
			_mantle(f, 0xffffff)
		"ribbon_bow":   # a gold gift ribbon bow on the chest with two tails
			var chest := Parts._fit(f, Vector3(0, 1.3, 0.0), Parts._sc(f, "shoulders"), Parts._sc(f, "chest"))
			_ink(f.add_piece("DEF-spine.003", chest, _m("bow", func(g: Geo) -> void:
				for s in [1.0, -1.0]:
					g.sphere(Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.5)) * Basis.from_scale(Vector3(1.5, 0.8, 0.5)), Vector3(s * 0.065, 1.34, 0.14)), 0.048, 8, 10)
					g.box(Transform3D(Basis.from_euler(Vector3(-0.15, 0, s * 0.35)), Vector3(s * 0.035, 1.26, 0.142)), Vector3(0.03, 0.12, 0.01))
				g.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 1.34, 0.15)), 0.025, 8, 10)), _mat(0xe8b830, 0.35, 0.2)))
		"coat_belt":   # a black belt over the coat with a gold buckle (follows the sculpted waist and belly)
			var waist := lerpf(Parts._sc(f, "waist"), Parts._sc(f, "hips"), 0.4)
			var loose := float(f.cloth.get("amount", 0.0))
			var fit := Parts._fit(f, Vector3(0, 0.965, -0.008), waist * 1.02 * (1.0 + 0.11 * loose), (waist + float(f.sculpt.get("belly", 0.0)) * 4.0) * (1.0 + 0.13 * loose))
			_ink(f.add_piece("DEF-hips", fit, _m("belt", func(g: Geo) -> void:
				g.cylinder(Transform3D(Basis.from_scale(Vector3(1, 1, 0.78)), Vector3(0, 0.965, -0.008)), 0.17, 0.17, 0.05, 32)), _mat(0x1a1414, 0.6)))
			_ink(f.add_piece("DEF-hips", fit, _m("buckle", func(g: Geo) -> void:
				g.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.965, 0.128)), Vector3(0.075, 0.062, 0.016))), _mat(GOLD, 0.3, 0.8)))
		"gift_sack":   # a brown sack on the back, tied at the top with gold cord
			_ink(f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("sack", func(g: Geo) -> void:
				g.sphere(Transform3D(Basis.from_scale(Vector3(1.0, 1.15, 0.9)), Vector3(0.1, 1.3, -0.33)), 0.2, 12, 16)
				g.cylinder(Transform3D(Basis.from_euler(Vector3(0, 0, -0.2)), Vector3(0.11, 1.56, -0.33)), 0.03, 0.06, 0.1, 10)), _mat(0x8a5a32, 0.95)))
			f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("sack_tie", func(g: Geo) -> void:
				g.torus(Transform3D(Basis.IDENTITY, Vector3(0.105, 1.53, -0.33)), 0.042, 0.011, 16, 6)), _mat(GOLD, 0.4, 0.5))
		"frost_staff":   # a tall wooden staff in the right hand with a glowing ice crystal on top (along the arm: it
			# hangs vertical when the arm is down, like prop_staff)
			_ink(f.add_piece("DEF-hand.R", Transform3D.IDENTITY, _m("staff", func(g: Geo) -> void:
				var a := Vector3(-0.3, 1.44, -0.02); var b := Vector3(-1.72, 1.44, -0.02)
				g.cylinder(Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), (a + b) * 0.5), 0.02, 0.016, absf(b.x - a.x), 10)
				g.torus(Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), a + Vector3(-0.02, 0, 0)), 0.026, 0.01, 12, 6)), _mat(0x8a5a2e, 0.8)))
			f.add_piece("DEF-hand.R", Transform3D.IDENTITY, _m("staff_gem", func(g: Geo) -> void:
				for i in 5:   # a crystal cluster: one tall point and four leaning ones
					var ang := i * TAU / 5.0
					g.spike(Vector3(-0.29, 1.44 + cos(ang) * 0.02, -0.02 + sin(ang) * 0.02), 0.1, 0.022, Vector3(1.0, cos(ang) * 0.5, sin(ang) * 0.5))
				g.spike(Vector3(-0.29, 1.44, -0.02), 0.17, 0.03, Vector3(1, 0, 0))), ice(0xbfefff, 1.4, 0.9))
		"held_gift":   # a wrapped present held in the left hand (white box, red ribbon and bow)
			var c := Vector3(0.86, 1.36, 0.02)
			_ink(f.add_piece("DEF-hand.L", Transform3D.IDENTITY, _m("gift_box", func(g: Geo) -> void:
				g.box(Transform3D(Basis.IDENTITY, c), Vector3(0.17, 0.15, 0.17))), _mat(0xf2f2f2, 0.7)))
			f.add_piece("DEF-hand.L", Transform3D.IDENTITY, _m("gift_ribbon", func(g: Geo) -> void:
				g.box(Transform3D(Basis.IDENTITY, c), Vector3(0.03, 0.155, 0.175))
				g.box(Transform3D(Basis.IDENTITY, c), Vector3(0.175, 0.155, 0.03))
				for s in [1.0, -1.0]:
					g.torus(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, s * 0.6)), c + Vector3(s * 0.025, 0.09, 0)), 0.025, 0.008, 12, 6)), _mat(0xc8202a, 0.5))
		# ---------------------------------------------------------------- the winter king, phase 1 (regal)
		"ice_crown":   # a pale band with tall clear-blue spikes, the middle one tallest
			_head(f, "ice_crown", ice(0xbfeeff, 0.6, 0.9), func(g: Geo) -> void:
				g.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.14, -0.005)), 0.118, 0.112, 0.035, 24)
				for i in 9:
					var ang := -1.4 + float(i) / 8.0 * 2.8
					g.spike(Vector3(sin(ang) * 0.115, 0.155, cos(ang) * 0.115 - 0.005), 0.06 + 0.06 * float(i == 4) + 0.02 * float(i % 2 == 0), 0.016, Vector3(sin(ang) * 0.12, 1, cos(ang) * 0.12)))
		"royal_cape":   # a long cape to the ground with a white fur mantle
			f.cape = f.add_piece("DEF-spine.003", Transform3D(Basis.from_euler(Vector3(0.05, 0, 0)), Vector3(0, 1.47, -0.16)), _m("royal_cape", func(g: Geo) -> void:
				g.sheet(Transform3D.IDENTITY, 0.78, 1.42, 8, 12)), _mat(0x101e48, 0.7, 0.0, true))
			_mantle(f, 0xf4f8fc)
		"ice_sceptre":   # an ice sceptre in the right hand: a clear shaft and a crystal head
			f.add_piece("DEF-hand.R", Transform3D.IDENTITY, _m("sceptre", func(g: Geo) -> void:
				var a := Vector3(-0.42, 1.44, -0.02); var b := Vector3(-1.3, 1.44, -0.02)
				g.cylinder(Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), (a + b) * 0.5), 0.016, 0.016, absf(b.x - a.x), 10)
				for i in 6:
					var ang := i * TAU / 6.0
					g.spike(a + Vector3(0, cos(ang) * 0.03, sin(ang) * 0.03), 0.22, 0.03, Vector3(1.0, cos(ang) * 0.35, sin(ang) * 0.35))
				g.spike(a, 0.36, 0.045, Vector3(1, 0, 0))), ice(0xbfefff, 1.4, 0.88))
		# ---------------------------------------------------------------- phase 2 (storm armour)
		"icicle_horns":
			_head(f, "icicle_horns", ice(0xbfefff, 1.4), func(g: Geo) -> void:
				for s in [1.0, -1.0]:
					g.spike(Vector3(s * 0.07, 0.15, -0.01), 0.2, 0.022, Vector3(s * 0.45, 1.0, -0.55))
					g.spike(Vector3(s * 0.09, 0.11, -0.03), 0.13, 0.016, Vector3(s * 0.9, 0.6, -0.5)))
		"shoulder_crystals":
			f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("shoulder_crystals", func(g: Geo) -> void:
				for s in [1.0, -1.0]:
					for k in 4:
						g.spike(Vector3(s * (0.17 + k * 0.03), 1.47, -0.02 + (k % 2) * 0.03), 0.16 + 0.06 * float(k == 1), 0.03, Vector3(s * (0.4 + k * 0.2), 1.0, -0.2 + k * 0.1))), ice(0xbfefff, 1.4))
		"ice_wings":   # long flat ice blades fanning up and out from the shoulder blades
			f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("ice_wings", func(g: Geo) -> void:
				for s in [1.0, -1.0]:
					for k in 4:
						g.spike(Vector3(s * 0.08, 1.36 - k * 0.04, -0.16), 0.95 + 0.3 * float(k < 2) - k * 0.1, 0.06, Vector3(s * (0.55 + k * 0.4), 1.0 - k * 0.35, -0.35))), ice(0xbfefff, 1.2, 0.75))
		"ice_shards":   # nine shards orbiting the body (spun by the shader round the hips' vertical axis)
			var mi := f.add_piece("DEF-hips", Transform3D.IDENTITY, _m("ice_shards", func(g: Geo) -> void:
				for i in 9:
					var ang := float(i) / 9.0 * TAU
					var c := Vector3(sin(ang) * 0.55, 1.05 + 0.3 * sin(ang * 2.0), cos(ang) * 0.5)
					g.spike(c, 0.12 + 0.05 * float(i % 3), 0.028, Vector3(sin(ang + 1.2), 0.6, cos(ang + 1.2)))), crystal_material())
			mi.set_instance_shader_parameter("spin", 0.9)
			mi.visibility_range_end = SHARD_RANGE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# ---------------------------------------------------------------- phase 3 (crystal giant)
		"crystal_crown":
			_head(f, "crystal_crown", ice(0xbfefff, 0.9), func(g: Geo) -> void:
				for i in 11:
					var ang := -1.6 + float(i) / 10.0 * 3.2
					g.spike(Vector3(sin(ang) * 0.1, 0.13, cos(ang) * 0.1 - 0.01), 0.1 + 0.08 * float(i == 5) + 0.04 * float(i % 2), 0.02, Vector3(sin(ang) * 0.3, 1, cos(ang) * 0.3 - 0.2)))
		"crystal_plates":   # jagged crystals on shoulders and back, angular plates on chest, forearms, thighs and shins
			var ic := ice(0xbfefff, 0.9)
			var white := ice(0xf2fbff, 0.4, 0.9)
			f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("plates_back", func(g: Geo) -> void:
				var r := RandomNumberGenerator.new(); r.seed = 7
				for s in [1.0, -1.0]:
					for k in 6:
						g.spike(Vector3(s * (0.12 + k * 0.035), 1.45 + r.randf() * 0.03, -0.05 + r.randf() * 0.08), 0.14 + r.randf() * 0.14, 0.035, Vector3(s * (0.3 + r.randf() * 0.6), 1.0, r.randf_range(-0.4, 0.3)))
				for k in 12:
					g.spike(Vector3(r.randf_range(-0.08, 0.08), 1.45 - k * 0.05, -0.13), 0.12 + r.randf() * 0.1, 0.03, Vector3(r.randf_range(-0.4, 0.4), 0.5, -1.0))), ic)
			f.add_piece("DEF-spine.002", Transform3D.IDENTITY, _m("plates_chest", func(g: Geo) -> void:
				var r := RandomNumberGenerator.new(); r.seed = 11
				for k in 10:
					var x := r.randf_range(-0.12, 0.12); var y := r.randf_range(1.12, 1.36)
					g.box(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.4, 0.4), r.randf_range(-0.8, 0.8))), Vector3(x, y, 0.15 - absf(x) * 0.3)), Vector3(0.06 + r.randf() * 0.05, 0.08 + r.randf() * 0.06, 0.018))), white)
			for s in [1, -1]:
				var side := "L" if s > 0 else "R"
				f.add_piece("DEF-forearm." + side, Transform3D.IDENTITY, _m("plates_fore%d" % s, func(g: Geo) -> void:
					for k in 4:
						g.spike(Vector3(s * (0.5 + k * 0.045), 1.47, -0.03), 0.09 + 0.03 * float(k % 2), 0.022, Vector3(s * 0.3, 1.0, -0.4))), ic)
				f.add_piece("DEF-thigh." + side, Transform3D.IDENTITY, _m("plates_thigh%d" % s, func(g: Geo) -> void:
					var r := RandomNumberGenerator.new(); r.seed = 20 + s
					for k in 5:
						g.spike(Vector3(s * 0.15, 0.86 - k * 0.07, 0.02 + r.randf_range(-0.04, 0.04)), 0.08 + r.randf() * 0.07, 0.026, Vector3(s * 0.9, 0.35, r.randf_range(-0.3, 0.5)))
					for k in 3:
						g.box(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), 0.0, r.randf_range(-0.5, 0.5))), Vector3(s * 0.1, 0.82 - k * 0.1, 0.085)), Vector3(0.06, 0.08, 0.016))), white)
				f.add_piece("DEF-shin." + side, Transform3D.IDENTITY, _m("plates_shin%d" % s, func(g: Geo) -> void:
					for k in 4:
						g.spike(Vector3(s * 0.1, 0.42 - k * 0.08, 0.075), 0.07 + 0.03 * float(k == 0), 0.022, Vector3(s * 0.25, 0.4, 1.0))
					g.spike(Vector3(s * 0.12, 0.5, 0.06), 0.13, 0.03, Vector3(s * 0.6, 0.6, 0.8))), ic)
		"crystal_halo":   # a jagged crystal halo standing behind the shoulders
			f.add_piece("DEF-spine.003", Transform3D.IDENTITY, _m("crystal_halo", func(g: Geo) -> void:
				for i in 16:
					var ang := float(i) / 16.0 * TAU
					var d := Vector3(cos(ang), sin(ang), -0.15)
					g.spike(Vector3(0, 1.48, -0.24) + d * 0.2, 0.16 + 0.12 * float(i % 2) + 0.06 * float(i % 4 == 0), 0.03, d)), ice(0xd8f6ff, 2.2))

## A ring of fur tufts round the shoulders (cape and cloak mantles).
static func _mantle(f: Fighter, hex: int) -> void:
	f.add_piece("DEF-spine.003", Parts._fit(f, Vector3(0, 1.46, -0.03), Parts._sc(f, "shoulders"), Parts._sc(f, "chest")), _m("mantle", func(g: Geo) -> void:
		for i in 16:
			var ang := -1.9 + i / 15.0 * 3.8
			g.sphere(Transform3D(Basis.IDENTITY, Vector3(sin(ang) * 0.2, 1.46, cos(ang) * 0.13 - 0.03)), 0.05, 6, 8)), _mat(hex, 0.95))
