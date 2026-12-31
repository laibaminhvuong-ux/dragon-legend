class_name LandmarksGuild
extends RefCounted
# The Adventurers' Guild hall (original design; data guild.json, placed at runtime by RuleZone.guild_landmarks so the
# baked terrain keys stay the same). A walk-in timber-and-plaster hall with a slate-blue gable roof, a lantern cupola
# with a compass-star vane, and an open arched front (local +z). Inside: the map table (the interact spot that opens
# the Event Map, ui/event_map.gd) and a big wall map whose pins and tags come from data events.json.
# Solid from its pieces (LandmarkCollision): walls, front wall stubs, table. Floor, steps, benches and the map
# details are walked over or decoration.
#   guildhall  ~14.6 x 11.6 m footprint, ~11 m to the vane

const TYPES: Array[String] = ["guildhall"]
const FAR := 900.0            # m: past this the hall is not drawn
const LIGHT_FADE := 60.0
const W := 14.0               # outer width (local x)
const D := 11.2               # outer depth (local z)
const H := 5.2                # wall height

static func build(type: String, g: Node3D, zone: RefCounted, l: Dictionary) -> void:
	if type != "guildhall":
		return
	var b := G.new(g, zone, l)
	b.hall()
	b.finish()
	for c in g.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = FAR

class G extends LandmarksOrigins.B:
	func hall() -> void:
		var stone := mat(0x8c8478, {"stone": true, "rough": 0.9, "kind": "stone"})
		var plaster := mat(0xe6dcc4, {"rough": 0.85, "wrap": true, "kind": "plaster"})
		var timber := mat(0x6a4a2e, {"rough": 0.8, "kind": "timber"})
		var dark := mat(0x4a3220, {"rough": 0.8, "kind": "timber"})
		var roof := mat(0x3c5a7a, {"rough": 0.7, "kind": "tile"})
		var gold := mat(0xd8a640, {"metal": 0.8, "rough": 0.3, "kind": "gold"})
		var cloth := roof                                  # banners in the roof's slate blue (fewer merged meshes)
		var trim := timber                                 # framing, benches, table top: decoration (never solid)
		var glow := mat(0xffd89a, {"emissive": 0xffc870, "glow": 1.2, "kind": "light"})
		no_collision.append_array([timber, gold])
		no_shadow.append(glow)
		var hw := W * 0.5
		var hd := D * 0.5
		# floor and front step (tops at 0.1 m: walked over)
		box(W + 0.6, 0.2, D + 0.4, timber, 0, 0.0, 0)
		box(9.0, 0.2, 1.4, stone, 0, 0.0, hd + 0.9)
		# walls on a stone footing: back, two sides, and the front either side of the 8.4 m arch
		box(W, H, 0.6, plaster, 0, H * 0.5, -hd)
		for s in [-1.0, 1.0]:
			box(0.6, H, D, plaster, s * hd, H * 0.5, 0)
			box(2.8, H, 0.6, plaster, s * (hw - 1.4), H * 0.5, hd)
			box(0.75, 1.0, D + 0.15, stone, s * hd, 0.5, 0)
			box(2.95, 1.0, 0.75, stone, s * (hw - 1.4), 0.5, hd)
		box(W + 0.15, 1.0, 0.75, stone, 0, 0.5, -hd)
		box(W + 0.2, 1.0, 0.8, dark, 0, H - 0.5, hd)            # lintel over the arch
		# timber framing (posts and a rail band) on the outside
		for x in [-hw, -hw + 2.8, hw - 2.8, hw]:
			box(0.35, H, 0.12, trim, x, H * 0.5, hd + 0.36)
		for x in [-4.6, 0.0, 4.6]:
			box(0.35, H, 0.12, trim, x, H * 0.5, -hd - 0.36)
		for z in [-3.0, 0.0, 3.0]:
			for s in [-1.0, 1.0]:
				box(0.12, H, 0.35, trim, s * (hw + 0.36), H * 0.5, z)
		# gable roof (ridge along local z: the front gable faces the street), a ridge beam, a lantern cupola + vane
		gable(W + 0.2, D + 0.2, 3.6, roof, plaster, 0, H, 0)
		box(0.4, 0.4, D + 1.4, dark, 0, H + 3.75, 0)
		box(2.0, 1.6, 2.0, plaster, 0, H + 4.4, -1.0)
		box(2.1, 0.8, 2.1, glow, 0, H + 4.5, -1.0)
		hip(2.8, 2.8, 1.4, roof, 0, H + 5.2, -1.0)
		cyl(0.05, 0.05, 1.4, gold, 0, H + 7.1, -1.0, 6)
		_star(gold, Vector3(0, H + 7.6, -1.0), 0.55, true)
		# front gable: the guild's compass-star emblem in a gold ring, the sign over the arch, two green banners
		torus(1.05, 0.09, gold, 0, 0, 0).transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, H + 1.6, hd + 0.2))
		_star(gold, Vector3(0, H + 1.6, hd + 0.22), 0.9, false)
		box(6.4, 0.9, 0.16, dark, 0, H - 0.5, hd + 0.48)
		box(6.6, 0.08, 0.18, gold, 0, H - 0.04, hd + 0.5)
		box(6.6, 0.08, 0.18, gold, 0, H - 0.96, hd + 0.5)
		label("ADVENTURERS' GUILD", Vector3(0, H - 0.5, hd + 0.6), 0.0042, Color(1.0, 0.86, 0.5), Color(0.15, 0.08, 0.02))
		for s in [-1.0, 1.0]:
			box(1.5, 3.0, 0.08, cloth, s * (hw - 1.4), 2.9, hd + 0.36)
			box(1.5, 0.12, 0.1, gold, s * (hw - 1.4), 1.45, hd + 0.37)
			_star(gold, Vector3(s * (hw - 1.4), 3.2, hd + 0.42), 0.4, false)
			box(0.35, 0.5, 0.35, glow, s * 4.5, 3.2, hd + 0.75)      # lanterns either side of the arch
			box(0.12, 0.12, 0.5, dark, s * 4.5, 3.6, hd + 0.5)
		model("guildhall")
		lamp(Vector3(0, 3.8, 0.5), 1.6, 13.0)
		lamp(Vector3(0, 3.2, -3.6), 0.9, 7.0)
		_table(timber, dark, gold)
		_wall_map(dark, gold)
		# benches along the side walls (0.5 m: sat on, walked over)
		for s in [-1.0, 1.0]:
			box(0.7, 0.5, 4.0, timber, s * (hw - 0.75), 0.25, 1.4)

	## An eight-point compass star: two crossed squares (rotated 45 degrees), flat on the wall or upright on the vane.
	func _star(m: Material, at: Vector3, r: float, upright: bool) -> void:
		for k in 2:
			var piece := box(r * 1.1, r * 1.1, 0.06, m, at.x, at.y, at.z)
			piece.rotation = Vector3(0, 0, PI / 4 + k * PI / 4) if not upright else Vector3(0, k * PI / 2, PI / 4)
		if not upright:   # the four long compass points
			box(0.12, r * 2.2, 0.08, m, at.x, at.y, at.z)
			box(r * 2.2, 0.12, 0.08, m, at.x, at.y, at.z)

	func lamp(pos: Vector3, energy: float, range_m: float) -> void:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.86, 0.62); o.light_energy = energy; o.omni_range = range_m
		o.position = pos
		o.distance_fade_enabled = true; o.distance_fade_begin = LIGHT_FADE; o.distance_fade_length = 20.0
		o.shadow_enabled = false
		g.add_child(o)

	func parchment() -> Material: return mat(0xe6dcc4, {"rough": 0.85, "wrap": true})   # = plaster: one merged mesh
	func sea() -> Material: return mat(0x7aa4c0, {"rough": 0.6})
	func land() -> Material: return mat(0x9ab070, {"rough": 0.9})
	## Event pin heads: red, story events in the lantern glow (two materials: Amber City stays under its mesh budget).
	func pin(story: bool) -> Material:
		if story:
			return mat(0xffd89a, {"emissive": 0xffc870, "glow": 1.2})
		var m := mat(0xff4040, {"emissive": 0xff4040, "glow": 0.9})
		if m not in no_shadow: no_shadow.append(m)
		return m

	## The map table: a solid cabinet with a parchment world map on top, small land masses, peaks and event pins.
	func _table(timber: Material, dark: Material, gold: Material) -> void:
		var z0 := -0.5
		box(3.6, 0.85, 2.3, dark, 0, 0.425, z0)
		box(4.2, 0.12, 2.9, timber, 0, 0.91, z0)
		box(3.9, 0.02, 2.6, parchment(), 0, 0.98, z0)
		box(3.6, 0.01, 2.3, sea(), 0, 0.995, z0)
		for p: Array in [[-1.0, -0.3, 0.7], [0.7, 0.2, 0.85], [-0.2, 0.75, 0.45], [1.3, -0.65, 0.35]]:
			var c := cyl(p[2], p[2], 0.03, land(), p[0], 1.01, z0 + p[1], 14)
			c.scale = Vector3(1.0, 1.0, 0.7)
		for p: Array in [[-1.1, -0.35], [-0.85, -0.15], [0.6, 0.1], [1.3, -0.65]]:
			cone(0.14, 0.22, mat(0x8c8478, {"stone": true, "rough": 0.9}), p[0], 1.13, z0 + p[1], 6)
		for p: Array in [[1.3, -0.6, false], [-1.4, 0.7, true]]:
			cyl(0.02, 0.02, 0.4, gold, p[0], 1.2, z0 + p[1], 5)
			sphere(0.07, pin(p[2]), p[0], 1.42, z0 + p[1], 8)
		# a brass compass and a rolled chart at the corners
		cyl(0.22, 0.22, 0.05, gold, -1.7, 1.0, z0 + 1.15, 14)
		var roll := cyl(0.07, 0.07, 1.0, parchment(), 1.6, 1.05, z0 + 1.2, 8)
		roll.rotation.z = PI / 2

	## The wall map on the back wall: Earth from its planet layout (data planets.json) with one pin + tag per event
	## (data events.json); events off Earth sit in a column on the right edge.
	func _wall_map(dark: Material, gold: Material) -> void:
		var zb := -D * 0.5 + 0.3          # inner face of the back wall
		var cx := 0.0; var cy := 2.9
		var mw := 7.0; var mh := 3.6
		box(mw + 0.4, mh + 0.4, 0.12, dark, cx, cy, zb + 0.06)
		box(mw, mh, 0.04, parchment(), cx, cy, zb + 0.14)
		box(mw - 0.5, mh - 0.4, 0.02, sea(), cx - 0.2, cy, zb + 0.17)
		var earth: Dictionary = RuleTables.table("planets").get("earth", {}) if RuleTables.table("planets") is Dictionary else {}
		var half: float = float(earth.get("size", 3200)) * 0.5
		var to_map := func(x: float, z: float) -> Vector2:   # planet x, z -> wall map (x right, north up)
			return Vector2(cx - 0.2 + x / half * (mw - 0.5) * 0.5, cy + z / half * (mh - 0.4) * 0.5)
		var ground := land()
		var places: Dictionary = {}
		for r: Dictionary in earth.get("regions", []):
			var p: Vector2 = to_map.call(float(r.x), float(r.z))
			places[str(r.zone)] = p
			var rad: float = clampf(float(r.radius) / half * (mw - 0.5) * 0.5, 0.18, 0.5)
			var c := cyl(rad, rad, 0.02, ground, p.x, p.y, zb + 0.19, 12)
			c.rotation.x = PI / 2
		var events: Variant = RuleTables.table("events")
		var off := 0
		for id: String in (events as Dictionary if events is Dictionary else {}):
			var ev: Dictionary = events[id]
			var gd: Dictionary = ev.get("guide", {})
			var p: Vector2
			if places.has(str(gd.get("zone", ""))):
				p = places[str(gd.zone)]
			else:
				p = Vector2(cx + mw * 0.5 - 0.35, cy + mh * 0.5 - 0.6 - off * 0.7)
				off += 1
			sphere(0.11, pin(str(ev.get("kind", "")) == "story"), p.x, p.y, zb + 0.3, 8)
			cyl(0.02, 0.02, 0.14, gold, p.x, p.y, zb + 0.22, 5).rotation.x = PI / 2
			label(str(ev.get("name", id)), Vector3(p.x, p.y - 0.26, zb + 0.22), 0.0016, Color(0.18, 0.1, 0.04), Color(0.95, 0.9, 0.78))
		label("EVENT MAP", Vector3(cx, cy + mh * 0.5 + 0.45, zb + 0.2), 0.003, Color(1.0, 0.86, 0.5), Color(0.15, 0.08, 0.02))
