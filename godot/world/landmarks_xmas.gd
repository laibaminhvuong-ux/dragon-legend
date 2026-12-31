class_name LandmarksXmas
extends RefCounted
# Winter Festival decorations (0.0.9, from the approved previews in tools_xmas_preview.gd). Only on the map while
# RuleSeason.active("xmas"): RuleZone appends the rows from data events.json. Built like the other landmark groups
# (LandmarksOrigins.B: cached materials, one merged mesh per material). Solid: the tree's trunk and dark core and the
# snowman's body (LandmarkCollision from the pieces); branches, snow, lights, gifts and lamp posts are decoration.
# Lights fade out with distance (Light3D distance fade), meshes stop drawing past FAR.
#   xmastree  decorated fir: branch whorls, snow on branches, twinkling string lights, baubles, star (scale 0.5 in towns)
#   xmasgifts a pile of wrapped boxes round the landmark's point (the tree's foot)
#   snowman   three snowballs, coal, carrot, stick arms, scarf, top hat
#   xmaslamp  street lamp with a wreath and bow, facing local +z

const TYPES: Array[String] = ["xmastree", "xmasgifts", "snowman", "xmaslamp"]
const FAR := 700.0           # m: decorations are small; past this they are not drawn
const LIGHT_FADE := 70.0     # m: lights start fading here (fully off LIGHT_FADE + 20)
const TWINKLE := preload("res://world/shaders/twinkle.gdshader")

static func build(type: String, g: Node3D, zone: RefCounted, l: Dictionary) -> void:
	var b := X.new(g, zone, l)
	match type:
		"xmastree": b.tree()
		"xmasgifts": b.gifts()
		"snowman": b.snowman()
		"xmaslamp": b.lamp()
		_:
			return
	b.finish()
	for c in g.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = FAR

class X extends LandmarksOrigins.B:
	## Twinkling bulb: emission pulses with a phase from the world position (merged mesh: neighbours differ).
	func bulb(color: int) -> Material:
		var key := "twinkle|%06x" % color
		_lock.lock()
		var hit: Variant = _mats.get(key)
		_lock.unlock()
		if hit != null:
			return hit
		var m := ShaderMaterial.new()
		m.shader = TWINKLE
		m.set_shader_parameter("color", Color.hex((color << 8) | 0xff))
		_lock.lock()
		_mats[key] = m
		_lock.unlock()
		return m

	func lamp_light(pos: Vector3, color: Color, energy: float, range_m: float) -> void:
		var o := OmniLight3D.new()
		o.light_color = color; o.light_energy = energy
		o.omni_range = range_m * float(l.get("scale", 1.0))
		o.position = pos
		o.distance_fade_enabled = true; o.distance_fade_begin = LIGHT_FADE; o.distance_fade_length = 20.0
		o.shadow_enabled = false
		g.add_child(o)

	## A fir from branch clusters: whorls of drooping branch cones round a dark core, wrap-lit so the undersides stay
	## green, lights at the branch tips, baubles under them, snow on some branches, a star on top (about 12.4 m).
	func tree() -> void:
		if WorldSnowKit.has():
			solid(func() -> void:
				cyl(0.45, 0.6, 2.0, mat(0x5a3a22), 0, 1.0, 0, 10)
				cone(1.9, 10.2, mat(0x1f5530), 0, 1.4 + 5.1, 0, 16))
			WorldSnowKit.prop(g, "xtree", Vector3.ZERO, 0.0, 1.0, FAR)
			WorldSnowKit.prop(g, "xtree_lights", Vector3.ZERO, 0.0, 1.0, 350.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp_light(Vector3(0, 3.0, 0), Color(1.0, 0.78, 0.45), 1.6, 12.0)
			lamp_light(Vector3(0, 11.9, 0.8), Color(1.0, 0.85, 0.4), 1.2, 5.0)
			return
		cyl(0.45, 0.6, 2.0, mat(0x5a3a22, {"rough": 0.9}), 0, 1.0, 0, 10)
		var greens := [mat(0x2f7440, {"rough": 0.85, "wrap": true}), mat(0x27663a, {"rough": 0.85, "wrap": true}), mat(0x357c48, {"rough": 0.85, "wrap": true})]
		var snow := mat(0xf4f8fc, {"rough": 0.9, "wrap": true})
		no_collision.append_array(greens); no_collision.append(snow)
		cone(1.9, 10.2, mat(0x1f5530, {"rough": 0.9, "wrap": true}), 0, 1.4 + 5.1, 0, 16)   # dark core (solid)
		var lm: Array = [0xff3030, 0xffd040, 0x40a0ff, 0x40ff70, 0xffffff].map(func(c: int) -> Material: return bulb(c))
		for m: Material in lm: no_shadow.append(m)
		var bm := [mat(0xc8202a, {"metal": 0.7, "rough": 0.2}), mat(0xe0b040, {"metal": 0.8, "rough": 0.2}), mat(0x2a60c8, {"metal": 0.7, "rough": 0.2})]
		var whorls := 10
		var n := 0
		for w in whorls:
			var k := float(w) / (whorls - 1)
			var y := 1.6 + k * 8.8
			var reach := lerpf(4.1, 0.7, k)
			var count := int(lerpf(11, 5, k))
			var rad := lerpf(0.75, 0.32, k)
			for i in count:
				var ang := (i + 0.5 * (w % 2)) * TAU / count
				var droop := lerpf(0.42, 0.2, k)
				var d := Vector3(cos(ang) * cos(droop), -sin(droop), sin(ang) * cos(droop))
				var br := cone(rad, reach, greens[(i + w) % 3], 0, 0, 0, 7)
				br.basis = Basis(Quaternion(Vector3.UP, d))
				br.position = Vector3(0, y, 0) + d * reach * 0.5
				var tip := Vector3(0, y, 0) + d * reach * 0.92
				if w % 2 == 0 and i % 2 == 0:   # snow resting on the upper side of some branches
					var sp := Vector3(0, y, 0) + d * reach * 0.5 + Vector3(0, rad * 0.5 + 0.02, 0)
					var sn := sphere(0.22, snow, sp.x, sp.y, sp.z, 8)
					sn.scale = Vector3(1.8, 0.4, 1.8)
				sphere(0.1, lm[n % lm.size()], tip.x, tip.y + 0.08, tip.z, 6)
				var mid := Vector3(0, y, 0) + d * reach * 0.6
				sphere(0.09, lm[(n + 2) % lm.size()], mid.x, mid.y + 0.16, mid.z, 6)
				if (i + w) % 3 == 0:
					sphere(0.22, bm[n % 3], tip.x * 0.85, tip.y - 0.32, tip.z * 0.85, 10)
				n += 1
		# star: two crossed five-point stars (box rays) and a bright core
		var gold := mat(0xffd84a, {"emissive": 0xffc830, "glow": 3.0, "metal": 0.5})
		no_shadow.append(gold)
		for plane in 2:
			for i in 5:
				var ray := box(0.28, 1.1, 0.12, gold, 0, 11.75, 0)
				ray.basis = Basis(Vector3.UP, plane * PI / 2.0) * Basis(Vector3(0, 0, 1), i * TAU / 5.0)
				ray.position += ray.basis.y * 0.45
		sphere(0.3, gold, 0, 11.75, 0, 12)
		lamp_light(Vector3(0, 5.0, 0), Color(1.0, 0.85, 0.5), 3.0, 14.0)
		lamp_light(Vector3(0, 11.7, 0), Color(1.0, 0.85, 0.4), 2.0, 6.0)

	## Wrapped presents round the point (the preview's six, positions relative to the tree's foot).
	func gifts() -> void:
		var list := [[3.0, -1.5, Vector3(1.1, 0.8, 1.1), 0xc8202a, 0xffd040], [2.4, 1.8, Vector3(0.8, 0.6, 0.8), 0x2a7a3c, 0xf2f2f2],
			[-2.8, -2.4, Vector3(1.3, 0.9, 0.9), 0x2a60c8, 0xf2f2f2], [1.6, -3.0, Vector3(0.7, 1.0, 0.7), 0xf2f2f2, 0xc8202a],
			[3.4, 0.1, Vector3(0.6, 0.45, 0.6), 0xe0b040, 0xc8202a], [-3.4, 2.0, Vector3(0.9, 0.7, 0.9), 0x8a2ac8, 0xffd040]]
		var sc := float(l.get("scale", 1.0)); var rot := float(l.get("rot", 0.0))
		for i in list.size():
			var e: Array = list[i]
			var wx: float = float(l.x) + (float(e[0]) * cos(rot) + float(e[1]) * sin(rot)) * sc
			var wz: float = float(l.z) + (-float(e[0]) * sin(rot) + float(e[1]) * cos(rot)) * sc
			var y: float = 0.0 if zone == null else (float(zone.height_at(wx, wz)) - g.position.y) / sc   # each box on its own ground
			if WorldSnowKit.has():
				WorldSnowKit.prop(g, "gift%d" % i, Vector3(e[0], y, e[1]), i * 0.7, 1.0, 200.0)
				solid(func() -> void: gift(pivot(e[0], y, e[1], i * 0.7), e[2], e[3], e[4]))
			else:
				gift(pivot(e[0], y, e[1], i * 0.7), e[2], e[3], e[4])

	## Runs a code-built shape only for its collision: LandmarkCollision gets the same solids as before, nothing is drawn.
	func solid(make: Callable) -> void:
		make.call()
		var pieces: Array = g.get_meta("pieces", [])
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta("spin"):   # not the models
				pieces.append(LandmarkCollision.piece(mi, g))
				mi.free()
		g.set_meta("pieces", pieces)

	func gift(p: Node3D, size: Vector3, box_col: int, ribbon_col: int) -> void:
		var bm := mat(box_col, {"rough": 0.5}); var rm := mat(ribbon_col, {"rough": 0.3, "metal": 0.3})
		box(size.x, size.y, size.z, bm, 0, size.y * 0.5, 0, 0.0, p)
		box(size.x + 0.02, size.y + 0.02, size.z * 0.18, rm, 0, size.y * 0.5, 0, 0.0, p)
		box(size.x * 0.18, size.y + 0.02, size.z + 0.02, rm, 0, size.y * 0.5, 0, 0.0, p)
		for s in [1.0, -1.0]:
			var loop := torus(size.x * 0.14, size.x * 0.035, rm, s * size.x * 0.12, size.y + size.x * 0.1, 0, p)
			loop.basis = Basis(Vector3(0, 0, 1), PI / 2.0 - s * 0.5) * Basis(Vector3(1, 0, 0), PI / 2.0)

	func snowman() -> void:
		if WorldSnowKit.has():
			solid(func() -> void:
				var body := mat(0xf6f9fc)
				sphere(0.85, body, 0, 0.75, 0, 20); sphere(0.62, body, 0, 1.95, 0, 18); sphere(0.44, body, 0, 2.85, 0, 16))
			WorldSnowKit.prop(g, "snowman", Vector3.ZERO, 0.0, 1.0, 300.0)
			return
		var snow := mat(0xf6f9fc, {"rough": 0.95, "wrap": true})
		sphere(0.85, snow, 0, 0.75, 0, 20)
		sphere(0.62, snow, 0, 1.95, 0, 18)
		sphere(0.44, snow, 0, 2.85, 0, 16)
		var coal := mat(0x18181a, {"rough": 0.8})
		for s in [1.0, -1.0]:
			sphere(0.055, coal, s * 0.15, 2.95, 0.39, 8)
			var arm := cyl(0.035, 0.05, 1.1, mat(0x4a3020, {"rough": 0.9}), s * 0.95, 2.2, 0, 6)
			arm.basis = Basis(Vector3(0, 0, 1), s * 1.0)
		for i in 3:
			sphere(0.06, coal, 0, 1.7 + i * 0.25, 0.6 - absf(i - 1.0) * 0.03, 8)
		var nose := cone(0.07, 0.4, mat(0xf07a1a), 0, 2.85, 0.6, 10)
		nose.basis = Basis(Vector3(1, 0, 0), PI / 2.0)
		var scarf := mat(0xc8202a, {"rough": 0.9})
		torus(0.42, 0.09, scarf, 0, 2.45, 0)
		box(0.18, 0.55, 0.07, scarf, 0.25, 2.2, 0.38)
		var hat := mat(0x1a1a1e, {"rough": 0.5})
		cyl(0.42, 0.42, 0.05, hat, 0, 3.2, 0)
		cyl(0.28, 0.28, 0.5, hat, 0, 3.45, 0)
		cyl(0.285, 0.285, 0.09, scarf, 0, 3.27, 0)

	func lamp() -> void:
		if WorldSnowKit.has():
			solid(func() -> void: cyl(0.12, 0.16, 5.0, mat(0x40444c), 0, 2.5, 0, 8))
			WorldSnowKit.prop(g, "lamp", Vector3.ZERO)
			WorldSnowKit.prop(g, "wreath", Vector3(0, 2.6, 0.12))
			lamp_light(Vector3(0, 3.9, 0.62), Color(1.0, 0.72, 0.38), 0.7, 8.0)
			return
		cyl(0.12, 0.16, 5.0, mat(0x40444c, {"metal": 0.6, "rough": 0.4}), 0, 2.5, 0, 8)
		var globe := mat(0xfff0c8, {"emissive": 0xffd890, "glow": 1.5})
		no_shadow.append(globe)
		sphere(0.45, globe, 0, 5.2, 0, 16)
		var wreath := torus(0.48, 0.14, mat(0x1f5a2e, {"rough": 0.9}), 0, 3.6, 0.22)
		wreath.basis = Basis(Vector3(1, 0, 0), PI / 2.0)
		var berry := mat(0xd8202a, {"emissive": 0xa01010, "glow": 0.6})
		for i in 8:
			var ang := i * TAU / 8.0
			sphere(0.07, berry, cos(ang) * 0.48, 3.6 + sin(ang) * 0.48, 0.36, 8)
		var red := mat(0xc8202a, {"rough": 0.4})
		for s in [1.0, -1.0]:
			var bow := sphere(0.12, red, s * 0.12, 3.12, 0.36, 8)
			bow.scale = Vector3(1.4, 0.8, 0.5)
		lamp_light(Vector3(0, 5.0, 0), Color(1.0, 0.85, 0.6), 1.2, 7.0)
