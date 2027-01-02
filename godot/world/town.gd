class_name WorldTown
extends RefCounted
# Draws an open-world town from its rules layout (RuleTown.layout): roads, buildings and street furniture, in the
# style of the world (round domed houses and towers in the city, gabled farm houses, log cabins, a harbour).
# Buildings of one kind share meshes and materials.

static var _mats: Dictionary = {}

const CUTAWAY := preload("res://world/shaders/cutaway.gdshader")
static var _cut_mats: Dictionary = {}

## The shader global the cutaway material reads (registered once; play sets it every frame).
static var _globals_ready := false
static func ensure_globals() -> void:
	if _globals_ready:
		return
	_globals_ready = true
	RenderingServer.global_shader_parameter_add(&"inside_building", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

## Walls/roofs of walk-in buildings: solid, ordinary materials (user request 2026-11-04: walls stay visible inside;
## the camera stops at walls instead, FollowCamera).
static func _cut(color: int, rough := 0.75) -> Material:
	return _mat(color, {"rough": rough})

## Four walls with a doorway in the front (+z) wall, a floor and simple furniture (RuleTown.WALL / DOOR match).
static func _hollow(n: Node3D, w: float, d: float, h: float, wall: Material, floor_color: int, furnish := true) -> void:
	var t := RuleTown.WALL
	var dw := RuleTown.DOOR
	var dh := 2.3
	_box(n, Vector3(w, h, t), wall, Vector3(0, h * 0.5, -d * 0.5 + t * 0.5))
	_box(n, Vector3(t, h, d), wall, Vector3(-w * 0.5 + t * 0.5, h * 0.5, 0))
	_box(n, Vector3(t, h, d), wall, Vector3(w * 0.5 - t * 0.5, h * 0.5, 0))
	var side := (w - dw) * 0.5
	_box(n, Vector3(side, h, t), wall, Vector3(-dw * 0.5 - side * 0.5, h * 0.5, d * 0.5 - t * 0.5))
	_box(n, Vector3(side, h, t), wall, Vector3(dw * 0.5 + side * 0.5, h * 0.5, d * 0.5 - t * 0.5))
	if h > dh:
		_box(n, Vector3(dw, h - dh, t), wall, Vector3(0, dh + (h - dh) * 0.5, d * 0.5 - t * 0.5))
	_box(n, Vector3(w - t * 2.0, 0.1, d - t * 2.0), _mat(floor_color, {"rough": 0.8}), Vector3(0, 0.05, 0))
	_box(n, Vector3(w - t * 2.0, 0.12, d - t * 2.0), _mat(0xeae4d6, {"rough": 0.9}), Vector3(0, h - 0.06, 0))   # ceiling
	var lamp := OmniLight3D.new()   # a warm light inside so rooms aren't pitch dark under the ceiling
	lamp.light_color = Color(1.0, 0.88, 0.7); lamp.light_energy = 0.9; lamp.omni_range = maxf(w, d) * 0.8
	lamp.distance_fade_enabled = true   # only lit when you're near (hundreds of houses otherwise light every frame)
	lamp.distance_fade_begin = 22.0; lamp.distance_fade_length = 6.0
	lamp.position = Vector3(0, h - 0.6, 0)
	n.add_child(lamp)
	if furnish and w > 4.0 and d > 4.0:
		var wood := _mat(0x7a5232, {"rough": 0.8})
		_box(n, Vector3(1.4, 0.08, 0.9), wood, Vector3(-w * 0.18, 0.75, -d * 0.12))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(n, Vector3(0.08, 0.72, 0.08), wood, Vector3(-w * 0.18 + sx * 0.6, 0.36, -d * 0.12 + sz * 0.35))
		_box(n, Vector3(1.2, 0.45, 2.0), wood, Vector3(w * 0.5 - t - 0.75, 0.22, -d * 0.5 + t + 1.1))
		_box(n, Vector3(1.1, 0.15, 1.9), _mat(0xf0eee6), Vector3(w * 0.5 - t - 0.75, 0.52, -d * 0.5 + t + 1.1))
		_box(n, Vector3(0.6, 1.8, 1.4), wood, Vector3(-w * 0.5 + t + 0.35, 0.9, d * 0.18))

static var _mat_lock := Mutex.new()   # towns build on a worker thread (TownStream)
static func _mat(color: int, o := {}) -> StandardMaterial3D:
	var key := "%x:%s" % [color, str(o)]
	_mat_lock.lock()
	if _mats.has(key):
		var hit: StandardMaterial3D = _mats[key]
		_mat_lock.unlock()
		return hit
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.hex((color << 8) | 0xff)
	m.roughness = float(o.get("rough", 0.65))
	m.metallic = float(o.get("metal", 0.0))
	if o.has("emissive"):
		m.emission_enabled = true
		m.emission = Color.hex((int(o.emissive) << 8) | 0xff)
		m.emission_energy_multiplier = float(o.get("glow", 1.0))
	_mats[key] = m
	_mat_lock.unlock()
	return m

static func build(g: Node3D, zone: RefCounted, l: Dictionary) -> void:
	var lay: Dictionary = RuleTown.layout(l)
	var style := str(l.get("style", "village"))
	var base_y: float = g.position.y
	var road_mat := _mat(0x3a3c42 if style == "city" else 0x8a7354, {"rough": 0.9})
	var kit := style == "snowvillage" and WorldSnowKit.has()   # the modelled snow village; else the code-built one
	var town := style != "snowvillage" and WorldTownKit.has()   # every other town's models and painted streets
	var cult := WorldTownKit.culture(zone, l)
	var city: Material = WorldTownKit.city_streets(lay.roads, 0x6a6c7c) if town and cult == "city" else null
	for i in lay.roads.size():
		if kit:
			_snow_road(g, zone, l, base_y, lay.roads[i], i * 0.012)   # a hair apart where streets cross
		elif town:
			_kit_road(g, zone, l, base_y, lay.roads[i], i, cult, city)
		else:
			_road(g, zone, l, base_y, lay.roads[i], road_mat)
	for e: Dictionary in lay.extras:
		if not (town and _kit_extra(g, zone, l, base_y, e, cult)):
			_extra(g, zone, l, base_y, e, style)
	for b: Dictionary in lay.buildings:
		var n := Node3D.new()
		n.position = Vector3(b.x, _ground(zone, l, b.x, b.z) - base_y, b.z)
		n.rotation.y = float(b.rot)
		g.add_child(n)
		_foundation(n, zone, l, b)
		if town and WorldTownKit.building(n, b, cult):
			if str(b.kind) in RuleTown.WALK_IN:
				_room_light(n, float(b.w), 3.4 if str(b.kind) == "dome" else float(b.h))
			continue
		match str(b.kind):
			"tower": _tower(n, b)
			"office": _office(n, b)
			"dome": _dome_house(n, b)
			"cabin":
				if kit:
					_kit_cabin(n, zone, l, b)
				else:
					_cabin(n, b)
			"windmill": _windmill(n, b)
			"lighthouse": _lighthouse(n, b)
			"ruin": _ruin(n, b)
			"shrine": _shrine(n, b)
			_: _house(n, b)
		if RuleTown.INTERIOR.has(str(b.kind)):
			_entry_door(n, b)
	if kit:
		_snow_dressing(g, zone, l, base_y, lay)
	if town:
		_kit_dressing(g, zone, l, base_y, lay, cult)
	if style == "city":
		_monorail(g, zone, l, base_y, lay, town)
	# one mesh per material for the whole town (thousands of pieces -> a few draw calls), faded out far away
	var holder := Node3D.new()
	holder.name = "TownMeshes"
	for c in g.get_children():
		if not (c is Light3D):
			g.remove_child(c)
			holder.add_child(c)
	g.add_child(holder)
	MeshMerge.merge(holder, 2600.0)

## A stone footing from the building's floor down to the lowest ground under its footprint, so buildings on a
## slope stand on the ground instead of floating (user report, 2026-11-04).
static func _foundation(n: Node3D, zone: RefCounted, l: Dictionary, b: Dictionary) -> void:
	if str(b.kind) in ["field", "plaza", "pier", "boat", "bonfire", "fountain", "lamp"]:
		return
	var w := float(b.w); var d := float(b.d)
	if str(b.kind) == "lighthouse": w = 4.8; d = 4.8
	if str(b.kind) == "windmill": w = 6.0; d = 6.0
	var r := float(b.rot)
	# round buildings get a round footing: the square one stuck its corners out past a dome house's wall on a slope
	# (New Nameck, task C 2026-11-13)
	var round := str(b.kind) in ["dome", "tower", "lighthouse"]
	var low := INF
	if round:
		for i in 12:   # the ground round the wall (and the centre)
			var a := TAU * i / 12.0
			low = minf(low, _ground(zone, l, float(b.x) + sin(a) * (w * 0.52 + 0.15), float(b.z) + cos(a) * (w * 0.52 + 0.15)))
		low = minf(low, _ground(zone, l, float(b.x), float(b.z)))
	else:
		for cx in [-0.5, 0.0, 0.5]:
			for cz in [-0.5, 0.0, 0.5]:
				var lx: float = float(b.x) + float(cx) * w * cos(r) + float(cz) * d * sin(r)
				var lz: float = float(b.z) - float(cx) * w * sin(r) + float(cz) * d * cos(r)
				low = minf(low, _ground(zone, l, lx, lz))
	var drop := _ground(zone, l, float(b.x), float(b.z)) - low + 0.6
	var hh := drop + 0.2   # top at +0.02: a low step round the building (RuleTown.surface_at matches)
	var footing: Material = WorldTownKit.paint(0xa39c9e, "courses" if round else "stone") if WorldTownKit.has() else _mat(0x8f8a80, {"rough": 0.95})
	if round:
		_cyl(n, w * 0.52 + 0.15, w * 0.52 + 0.15, hh, footing, Vector3(0, 0.02 - hh * 0.5, 0), 24)
	else:
		_box(n, Vector3(w + 0.3, hh, d + 0.3), footing, Vector3(0, 0.02 - hh * 0.5, 0))

## Ground height under a town-local point (towns are flattened, but the edges follow the land).
static func _ground(zone: RefCounted, l: Dictionary, x: float, z: float) -> float:
	return RuleTown.ground(zone, l, x, z)

static func _put(p: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	p.add_child(mi)
	return mi

static func _box(p: Node3D, size: Vector3, m: Material, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _put(p, b, m, pos, rot_y)

static func _cyl(p: Node3D, rt: float, rb: float, h: float, m: Material, pos: Vector3, seg := 20) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg
	return _put(p, c, m, pos)

static func _dome(p: Node3D, r: float, m: Material, pos: Vector3, flat := 1.0) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = r; s.is_hemisphere = true; s.radial_segments = 24; s.rings = 8
	var mi := _put(p, s, m, pos)
	mi.scale = Vector3(1, flat, 1)
	return mi

static func _windows(p: Node3D, r: float, y0: float, rows: int, per: int, gap: float) -> void:
	var glass := _mat(0x9fd4ff, {"rough": 0.15, "metal": 0.3, "emissive": 0x2a4a66, "glow": 0.6})
	var win := BoxMesh.new(); win.size = Vector3(1.2, 1.4, 0.15)
	for row in rows:
		for i in per:
			var a := float(i) / per * TAU + row * 0.3
			var mi := _put(p, win, glass, Vector3(sin(a) * r, y0 + row * gap, cos(a) * r))
			mi.rotation.y = a

# --- city ---------------------------------------------------------------------------------------------
static func _tower(n: Node3D, b: Dictionary) -> void:
	var r := float(b.w) * 0.5
	var h := float(b.h)
	var wall := _mat(int(b.color), {"rough": 0.4})
	# West Capital look (map batch B2): white drum with horizontal window bands and a coloured dome cap; some
	# carry a wide saucer top. Cap colour / variant are picked from the position (same every build).
	var pick := absi(int(float(b.x) * 7.0 + float(b.z) * 13.0))
	var cap := _mat([0x6a5ac8, 0x9a4aa8, 0xa83a46, 0x3a9a9a, 0x4a6ad0][pick % 5], {"rough": 0.3, "metal": 0.15})
	_cyl(n, r, r * 1.04, h, wall, Vector3(0, h * 0.5, 0), 24)
	var band := _mat(0x6a9ac8, {"rough": 0.15, "metal": 0.3, "emissive": 0x1a3450, "glow": 0.5})
	for row in int((h - 4.0) / 3.2):
		var y := 2.6 + row * 3.2
		_cyl(n, r * 1.025 + 0.04, r * 1.025 + 0.04, 1.1, band, Vector3(0, y, 0), 24)
	if pick % 4 == 0 and h > 40.0:   # saucer-topped tower
		var saucer := SphereMesh.new(); saucer.radius = r * 1.9; saucer.height = r * 3.8; saucer.radial_segments = 28; saucer.rings = 10
		_put(n, saucer, wall, Vector3(0, h + r * 0.35, 0)).scale = Vector3(1, 0.22, 1)
		_cyl(n, r * 1.9 * 0.97, r * 1.9 * 0.97, 0.7, band, Vector3(0, h + r * 0.35, 0), 28)
		_dome(n, r * 1.1, cap, Vector3(0, h + r * 0.6, 0), 0.55)
	else:
		_cyl(n, r * 1.06, r * 1.06, 0.5, cap, Vector3(0, h, 0), 24)
		_dome(n, r * 1.05, cap, Vector3(0, h + 0.25, 0), 0.8)
		_cyl(n, 0.15, 0.15, 4, _mat(0xcccccc, {"metal": 0.8}), Vector3(0, h + r * 0.84 + 2.0, 0), 6)

static func _office(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w); var h := float(b.h)
	var wall := _mat(int(b.color), {"rough": 0.5})
	_box(n, Vector3(w, h, w * 0.8), wall, Vector3(0, h * 0.5, 0))
	_cyl(n, w * 0.42, w * 0.42, w * 0.8, wall, Vector3(0, h, 0), 20).rotation.x = PI / 2   # rounded top
	var glass := _mat(0x9fd4ff, {"rough": 0.15, "metal": 0.3, "emissive": 0x2a4a66, "glow": 0.5})
	for row in int(h / 4.0):
		_box(n, Vector3(w * 0.86, 1.4, 0.2), glass, Vector3(0, 2.5 + row * 4.0, w * 0.4 + 0.05))
		_box(n, Vector3(w * 0.86, 1.4, 0.2), glass, Vector3(0, 2.5 + row * 4.0, -w * 0.4 - 0.05))

static func _dome_house(n: Node3D, b: Dictionary) -> void:
	var r := float(b.w) * 0.5
	var wall := _cut(int(b.color), 0.45)
	var panels := 20
	for i in panels:
		var a := (float(i) + 0.5) / panels * TAU
		if absf(wrapf(a, -PI, PI)) < 0.2:   # the doorway faces +z
			continue
		var pw := TAU * r / panels + 0.05
		var p := _box(n, Vector3(pw, 3.4, 0.3), wall, Vector3(sin(a) * r, 1.7, cos(a) * r))
		p.rotation.y = a
	_box(n, Vector3(RuleTown.DOOR + 0.2, 1.0, 0.3), wall, Vector3(0, 2.9, r))
	_dome(n, r, wall, Vector3(0, 3.4, 0), 0.85)
	_cyl(n, r, r, 0.12, _mat(0xeae4d6, {"rough": 0.9}), Vector3(0, 3.35, 0), 24)   # ceiling under the dome
	_box(n, Vector3(r * 1.5, 0.1, r * 1.5), _mat(0xc8b890, {"rough": 0.8}), Vector3(0, 0.05, 0))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.88, 0.7); lamp.light_energy = 0.9; lamp.omni_range = r * 1.8
	lamp.distance_fade_enabled = true   # only lit when you're near (hundreds of houses otherwise light every frame)
	lamp.distance_fade_begin = 22.0; lamp.distance_fade_length = 6.0
	lamp.position = Vector3(0, 2.8, 0)
	n.add_child(lamp)
	var wood := _mat(0x7a5232, {"rough": 0.8})
	_cyl(n, 0.7, 0.7, 0.08, wood, Vector3(0, 0.75, -r * 0.2), 16)
	_cyl(n, 0.08, 0.08, 0.72, wood, Vector3(0, 0.36, -r * 0.2), 6)
	var glass := _mat(0x8cc8f0, {"rough": 0.1, "metal": 0.3})
	for a in [0.9, -0.9, PI]:
		_cyl(n, 0.6, 0.6, 0.25, glass, Vector3(sin(a) * r, 2.2, cos(a) * r), 12).rotation = Vector3(PI / 2, a, 0)
	_cyl(n, r * 0.18, r * 0.18, 0.4, _mat(0xd84a3a), Vector3(0, 3.4 + r * 0.85, 0), 12)

# --- villages -----------------------------------------------------------------------------------------
## The four-sided hip roof (same shape as a 4-segment CylinderMesh cone: corners on the axes, height 1, centred),
## with one flat normal per face. The cone's smooth normals bent each face's shading towards the corners, and the
## shadow normal bias followed them: acne stripes across the roofs (Harbor Town, task C 2026-11-13). Shared by
## every house; carries its arrays as meta "unit_shape" so MeshMerge does not read it back from the renderer.
static var _hip: ArrayMesh
static var _hip_lock := Mutex.new()
static func hip_roof() -> ArrayMesh:
	_hip_lock.lock()
	if _hip == null:
		var apex := Vector3(0, 0.5, 0)
		var c := [Vector3(1, -0.5, 0), Vector3(0, -0.5, 1), Vector3(-1, -0.5, 0), Vector3(0, -0.5, -1)]
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array()
		var tris: Array = []
		for i in 4:
			tris.append([apex, c[(i + 1) % 4], c[i]])
		tris.append([c[0], c[2], c[1]]); tris.append([c[0], c[3], c[2]])   # the underside
		for t: Array in tris:
			var a: Vector3 = t[0]; var b2: Vector3 = t[1]; var d: Vector3 = t[2]
			var face := (b2 - a).cross(d - a)
			var mid := (a + b2 + d) / 3.0
			if face.dot(mid) > 0.0:   # Godot front faces are clockwise: that cross product points inwards
				var tmp := b2; b2 = d; d = tmp
				face = -face
			for p: Vector3 in [a, b2, d]:
				ix.append(v.size()); v.append(p); nn.append(-face.normalized())
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.set_meta("unit_shape", [v, nn, ix])
		_hip = m
	_hip_lock.unlock()
	return _hip

static func _house(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w); var d := float(b.d); var h := float(b.h)
	_hollow(n, w, d, h, _cut(int(b.color), 0.8), 0x9a7a58)
	var mi := _put(n, hip_roof(), _cut(0xb0462e, 0.7), Vector3(0, h + d * 0.28, 0))
	mi.rotation.y = PI / 4
	mi.scale = Vector3(w * 0.78, d * 0.56, d * 0.78)
	_box(n, Vector3(1.1, 1.0, 0.15), _cut(0x9fd0f0, 0.1), Vector3(w * 0.32, h * 0.6, d * 0.5 + 0.05))

static func _cabin(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w); var d := float(b.d); var h := float(b.h)
	var logs := _mat(int(b.color), {"rough": 0.9})
	var cut_logs := _cut(int(b.color), 0.9)
	for i in int(h / 0.45):
		var y := 0.25 + i * 0.45
		if y < 2.4:   # the front row of logs leaves the doorway open
			var seg := (w + 0.6 - RuleTown.DOOR) * 0.5
			for sx in [-1.0, 1.0]:
				var lf := _cyl(n, 0.24, 0.24, seg, cut_logs, Vector3(sx * (RuleTown.DOOR * 0.5 + seg * 0.5), y, d * 0.5), 8); lf.rotation.z = PI / 2
		else:
			var lg := _cyl(n, 0.24, 0.24, w + 0.6, cut_logs, Vector3(0, y, d * 0.5), 8); lg.rotation.z = PI / 2
		var lg2 := _cyl(n, 0.24, 0.24, w + 0.6, cut_logs, Vector3(0, y, -d * 0.5), 8); lg2.rotation.z = PI / 2
	_hollow(n, w, d, h, cut_logs, 0x8a6a48)
	var mi := _put(n, hip_roof(), _cut(0xf4f7fb, 0.6), Vector3(0, h + d * 0.3, 0))
	mi.rotation.y = PI / 4
	mi.scale = Vector3(w * 0.8, d * 0.6, d * 0.8)
	_box(n, Vector3(0.8, 2.0, 0.8), _cut(0x6a6a6a, 0.9), Vector3(w * 0.3, h + d * 0.4, 0))
	_box(n, Vector3(0.9, 0.8, 0.15), _mat(0xffc870, {"emissive": 0xffa040, "glow": 0.8}), Vector3(-w * 0.28, h * 0.55, d * 0.5 + 0.25))

## The modelled cabin (WorldSnowKit) on the same footprint and doorway, with the room light _hollow gives every house.
static func _kit_cabin(n: Node3D, zone: RefCounted, l: Dictionary, b: Dictionary) -> void:
	var r := float(b.rot); var x := float(b.x); var z := float(b.z); var e := 4.0
	var along := Vector2(_ground(zone, l, x + cos(r) * e, z - sin(r) * e) - _ground(zone, l, x - cos(r) * e, z + sin(r) * e),
		_ground(zone, l, x + sin(r) * e, z + cos(r) * e) - _ground(zone, l, x - sin(r) * e, z - cos(r) * e)) / (e * 2.0)
	WorldSnowKit.cabin(n, b, along)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5); lamp.light_energy = 1.1; lamp.omni_range = maxf(float(b.w), float(b.d)) * 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 22.0; lamp.distance_fade_length = 6.0
	lamp.position = Vector3(0, float(b.h) - 1.1, 0)
	n.add_child(lamp)

## A road's centre line on the rules' road planes: [[centre, side (unit, sloped)], ...] in the town's frame. The snow village's and
## the town kit's streets are both laid on it.
static func road_line(zone: RefCounted, l: Dictionary, base_y: float, rd: Dictionary, lift: float) -> Array:
	var steps := maxi(1, int(Vector2(rd.x1, rd.z1).distance_to(Vector2(rd.x2, rd.z2)) / 8.0))
	var line: Array = []
	for i in steps + 1:   # corners shared by the two 8 m planes the rules stand you on
		var c := Vector3.ZERO; var side := Vector3.ZERO; var n := 0
		for k: int in [i - 1, i]:
			if k < 0 or k >= steps:
				continue
			var pl := RuleTown.road_piece(zone, l, rd, k)
			var half := Vector2(rd.x1, rd.z1).distance_to(Vector2(rd.x2, rd.z2)) / steps * 0.5 * (1.0 if k == i - 1 else -1.0)
			var at: Vector2 = (pl.mid as Vector2) + (pl.dir as Vector2) * half
			c += Vector3(at.x, float(pl.y) - base_y + RuleTown.ROAD_TOP + float(pl.along) * half, at.y)
			side += Vector3(pl.side.x, float(pl.across), pl.side.y); n += 1
		line.append([c / n + Vector3(0, lift, 0), side / n])
	return line

static func _snow_road(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, rd: Dictionary, lift: float) -> void:
	WorldSnowKit.strip(g, road_line(zone, l, base_y, rd, lift), float(rd.w), "road")

## Painted street (WorldTownKit.street): asphalt with footways in the city, earth in the villages, flagstones in the gardens.
static func _kit_road(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, rd: Dictionary, i: int, cult: String, city: Material) -> void:
	var line := road_line(zone, l, base_y, rd, 0.012 * i if i < 2 else 0.024 + 0.008 * (i % 2))   # a hair apart where streets cross
	if cult == "city" and i >= 2:   # the ring's straight pieces meet at an angle: run each one on into the corner
		for e: int in [0, line.size() - 1]:
			var c: Vector3 = line[e][0]; var to: Vector3 = line[1 if e == 0 else e - 1][0]
			line[e] = [c + (c - to).normalized() * 0.9, line[e][1]]
	if city != null:
		WorldTownKit.street(g, line, float(rd.w), city)
		return
	var look: Array = {"ruins": [0x6c6a74, WorldTownKit.BROKEN], "pod": [0xe4dcc4, WorldTownKit.FLAGS], "temple": [0xd8c8a8, WorldTownKit.FLAGS],
		"kae": [0xd4d0cc, WorldTownKit.FLAGS], "crystal": [0xc4b4d8, WorldTownKit.FLAGS], "clay": [0xc89a64, WorldTownKit.DIRT], "harbor": [0xc8bca8, WorldTownKit.FLAGS]}.get(cult, [0xa8845a, WorldTownKit.DIRT])
	WorldTownKit.street(g, line, float(rd.w), WorldTownKit.material("road", look[0], look[1]))

## A street extra from the kit; false = this one is drawn by _extra.
static func _kit_extra(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, e: Dictionary, cult: String) -> bool:
	var pos := Vector3(e.x, _ground(zone, l, float(e.x), float(e.z)) - base_y, e.z)
	match str(e.kind):
		"plaza":
			WorldTownKit.plaza(g, pos, float(e.r), {"clay": 0xdcb888, "crystal": 0xd2c6e4, "pod": 0xe4dcc8}.get(cult, 0xd8d0c4))
		"fountain":
			var f := WorldTownKit._instance(g, "fountain", pos + Vector3(0, 0.2, 0))
			WorldTownKit._tint(f, 0xf2eadc, 0x2a8f98, 0xe0573f)
		"field":
			_extra(g, zone, l, base_y, e, cult)
			WorldTownKit.crops(g, zone, l, base_y, e)
		"bonfire":
			WorldTownKit._instance(g, "bonfire", pos, 0.0, 1.0, 160.0)
			var light := OmniLight3D.new()
			light.light_color = Color("#ffb060"); light.light_energy = 1.5; light.omni_range = 18.0
			light.distance_fade_enabled = true; light.distance_fade_begin = 25.0; light.distance_fade_length = 8.0
			light.position = pos + Vector3(0, 2.5, 0); g.add_child(light)
		"boat":
			var b := WorldTownKit._instance(g, "boat", Vector3(e.x, 0.45 - base_y, e.z), float(e.rot))
			WorldTownKit._tint(b, 0xf4f0e6, [0xd8483a, 0x2f7f9f, 0xe3a030][absi(int(e.x) / 50) % 3], 0xf0b63c)
		"pier":
			var n := maxi(1, roundi(float(e.len) / 6.2)); var step := float(e.len) / n; var xfs: Array = []
			for i in n:
				xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, step / 6.2)), Vector3(e.x, 0.88 - base_y, float(e.z) - (i + 0.5) * step)))
			WorldTownKit.scatter(g, "pier", xfs, WorldTownKit.FAR)
		_:
			return str(e.kind) in ["lamp", "rubble"]   # drawn together in _kit_dressing
	return true

## Both the renderer and the host consume these seeded transforms in town space.
static func street_placements(zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary, cult: String) -> Dictionary:
	var put := {}   # model id -> Array[Transform3D]
	var others: Array = []   # other landmarks and people in the town's frame: [x, z, room]
	var rot := float(l.get("rot", 0.0))
	for o: Dictionary in zone.landmarks:
		if o != l and str(o.get("type", "")) != "town" and o.has("x"):
			var dx := float(o.x) - float(l.x); var dz := float(o.z) - float(l.z)
			others.append(Vector3(dx * cos(rot) - dz * sin(rot), dx * sin(rot) + dz * cos(rot), 9.0 * maxf(1.0, float(o.get("scale", 1.0)))))
	var add := func(id: String, x: float, z: float, yaw: float, size := 1.0) -> void:
		var up := 0.0
		for e: Dictionary in lay.extras:
			if str(e.kind) == "plaza" and Vector2(x - float(e.x), z - float(e.z)).length() < float(e.r):
				up = 0.2
		(put.get_or_add(id, []) as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, _ground(zone, l, x, z) - base_y + up, z)))
	var free := func(x: float, z: float, room: float) -> bool:
		if RuleTown._on_road(lay, x, z, 0.5) or not RuleTown._free(lay, x, z, 0.0, room):
			return false
		for o: Vector3 in others:
			if Vector2(x - o.x, z - o.y).length() < o.z:
				return false
		for k: String in ["tree_round", "planter", "lamp", "stall"]:
			for x2: Transform3D in put.get(k, []):
				if Vector2(x - x2.origin.x, z - x2.origin.z).length() < 3.2:
					return false
		for e: Dictionary in lay.extras:
			if str(e.kind) == "field" and Vector2(x - float(e.x), z - float(e.z)).length() < maxf(float(e.w), float(e.d)) * 0.5:
				return false
		return true
	var rng := RandomNumberGenerator.new(); rng.seed = int(l.get("seed", 1)) + 77
	var lamp: String = {"city": "lamp", "pod": "pod_lamp", "crystal": "pod_lamp", "temple": "stone_lamp", "kae": "stone_lamp"}.get(cult, "post_lamp")
	for e: Dictionary in lay.extras:
		match str(e.kind):
			"lamp": add.call("lamp", float(e.x), float(e.z), PI / 2.0 if absf(float(e.x)) == 8.0 else 0.0, 1.05)
			"rubble": add.call("rubble%d" % (absi(int(float(e.x) * 3.0)) % 2), float(e.x), float(e.z), float(e.z), float(e.s) * 0.9)
			"plaza":
				var r := float(e.r)
				var n := 8 if r > 20.0 else 6
				for i in n:   # planting round the square, open where the streets come in
					var a := TAU * (i + 0.5) / n
					var x := float(e.x) + sin(a) * (r - 2.6); var z := float(e.z) + cos(a) * (r - 2.6)
					if free.call(x, z, 1.5):
						add.call({"clay": "stall", "pod": "pod_lamp", "crystal": "pod_lamp"}.get(cult, "planter") if i % 2 == 0 or cult == "city" else "planter", x, z, a + PI)
					if cult == "city":
						for s: float in [-1.0, 1.0]:
							var a2 := a + s * 0.14
							if free.call(sin(a2) * (r - 2.6), cos(a2) * (r - 2.6), 1.0):
								add.call("bench", sin(a2) * (r - 2.6), cos(a2) * (r - 2.6), a2 + PI)
	for k: int in lay.roads.size():   # along the streets
		var rd: Dictionary = lay.roads[k]
		var a := Vector2(rd.x1, rd.z1); var e := Vector2(rd.x2, rd.z2); var dir := (e - a).normalized(); var out := Vector2(dir.y, -dir.x)
		var ring := cult == "city" and k >= 2
		var t := 9.0; var s := 1.0 if k % 2 == 0 else -1.0
		while t < a.distance_to(e) - 5.0:
			var p := a + dir * t + out * s * (float(rd.w) * 0.5 + 1.5)
			if free.call(p.x, p.y, 1.4):
				var yaw := atan2(-out.x * s, -out.y * s)
				match cult:
					"city": add.call("tree_round", p.x, p.y, rng.randf() * TAU, rng.randf_range(0.9, 1.2))
					"ruins": pass
					_: add.call(lamp, p.x, p.y, yaw - (PI / 2.0 if lamp in ["post_lamp", "pod_lamp"] else 0.0))
			t += 16.0 if ring else (13.0 if cult == "city" else 19.0); s = -s
	for i: int in lay.buildings.size():   # yards
		var b: Dictionary = lay.buildings[i]
		var r := float(b.rot); var w := float(b.w); var d := float(b.d)
		var at := func(lx: float, lz: float) -> Vector2: return Vector2(float(b.x) + lx * cos(r) + lz * sin(r), float(b.z) - lx * sin(r) + lz * cos(r))
		var side := 1.0 if i % 2 == 0 else -1.0
		if str(b.kind) == "house" and cult != "ruins":
			for j in 2:
				var q: Vector2 = at.call(side * (w * 0.5 + 0.7), -d * 0.12 - j * 0.95)
				add.call(["barrel", "crate"][(i + j) % 2], q.x, q.y, r + j)
			for j in 3:
				var f: Vector2 = at.call(-side * (w * 0.5 + 1.8), d * 0.5 - 1.0 + j * 2.4)
				if free.call(f.x, f.y, -1.2):
					add.call("fence", f.x, f.y, r + PI / 2.0)
			var y: Vector2 = at.call(side * (w * 0.5 + 2.6), -d * 0.5 - 1.6)
			if cult != "harbor" and i % 2 == 0 and free.call(y.x, y.y, 0.0):
				add.call("hay", y.x, y.y, r + i)
		elif str(b.kind) == "dome" and i % (3 if cult == "city" else 2) == 0:
			for j: float in [-1.0, 1.0]:
				var q: Vector2 = at.call(j * 2.7, w * 0.5 + 0.9)
				if free.call(q.x, q.y, -w):
					add.call("planter", q.x, q.y, r, 0.62)
	if cult in ["farm", "clay", "crystal", "harbor"]:   # a well and a small market by the crossing
		var spots := 0
		for i in 40:
			var a := rng.randf() * TAU; var q := Vector2(cos(a), sin(a)) * rng.randf_range(9.0, 22.0)
			if free.call(q.x, q.y, 1.8) and (put.get("stall", []) + put.get("well", [])).all(func(x: Transform3D) -> bool: return Vector2(x.origin.x, x.origin.z).distance_to(q) > 5.0):
				add.call("well" if spots == 0 else "stall", q.x, q.y, atan2(-q.x, -q.y))
				spots += 1
				if spots == 4:
					break
	return put

static func _kit_dressing(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary, cult: String) -> void:
	var put := street_placements(zone, l, base_y, lay, cult)
	var tints: Array = {"pod": [0xf2ead8, 0x1f9a86, 0xe8a838], "crystal": [0xece4f4, 0x8a56dc, 0x46c4c0], "clay": [0xe2b98a, 0xc8602f, 0x2e74a8], "city": [0xf0e8da, 0x2a8f98, 0xe0573f],
		"harbor": [0xf2ead8, 0x2f569c, 0xd8483a]}.get(cult, [0xf2ead8, 0xc4502f, 0x2c7f94])
	for id: String in put:
		WorldTownKit.scatter(g, id, put[id], 700.0 if id in ["lamp", "tree_round", "post_lamp", "pod_lamp"] else 320.0, tints)

## The warm light inside a walk-in building: near only (hundreds of houses otherwise light every frame).
static func _room_light(n: Node3D, w: float, h: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.66); lamp.light_energy = 1.0; lamp.omni_range = w * 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 22.0; lamp.distance_fade_length = 6.0
	lamp.position = Vector3(0, h - 0.7, 0)
	n.add_child(lamp)

## What makes the snow village lived in: footpaths from every door, lamps along the streets, woodpiles, fences, a sign,
## drifts and firs round it. Looks only: nothing here is solid, and it keeps clear of the festival's own lamps and tree.
static func snow_placements(zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary, g: Node3D = null) -> Dictionary:
	var put := {}   # model id -> Array[Transform3D]
	var add := func(id: String, x: float, z: float, rot: float, size := 1.0) -> void:
		var xf := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * size), Vector3(x, _ground(zone, l, x, z) - base_y, z))
		(put.get_or_add(id, []) as Array).append(xf)
	var free := func(x: float, z: float, room: float) -> bool:
		return RuleTown._free(lay, x, z, 0.0, room) and not RuleTown._on_road(lay, x, z, 0.6)
	for i in lay.buildings.size():
		var b: Dictionary = lay.buildings[i]
		var r := float(b.rot); var w := float(b.w); var d := float(b.d)
		var at := func(lx: float, lz: float) -> Vector2: return Vector2(float(b.x) + lx * cos(r) + lz * sin(r), float(b.z) - lx * sin(r) + lz * cos(r))
		var side := 1.0 if i % 2 == 0 else -1.0
		var pile: Vector2 = at.call(side * (w * 0.5 + 0.12), -d * 0.2)
		add.call("woodpile", pile.x, pile.y, r + side * PI / 2.0, 0.95)
		var yard: Vector2 = at.call(-side * (w * 0.5 - 0.5), d * 0.5 + 2.3)
		if i % 3 == 0 and free.call(yard.x, yard.y, 0.5):
			add.call("sled", yard.x, yard.y, r + 0.5)
		for k in 3:   # a fence beside the front yard
			var f: Vector2 = at.call(side * (w * 0.5 + 1.6), d * 0.5 - 1.0 + k * 2.4)
			if free.call(f.x, f.y, 0.4):
				add.call("fence", f.x, f.y, r + PI / 2.0)
		var heap: Vector2 = at.call(side * (w * 0.5 + 1.3), -d * 0.5 - 1.0)
		if free.call(heap.x, heap.y, 0.2):
			add.call("mound%d" % (i % 2), heap.x, heap.y, r + i)
		if g != null:
			_footpath(g, zone, l, base_y, lay, at.call(0.0, d * 0.5 + 0.7), at.call(0.0, d * 0.5 + 3.4))
	var radius := float(l.get("radius", 110.0))
	for rd: Dictionary in lay.roads:
		var a := Vector2(rd.x1, rd.z1); var e := Vector2(rd.x2, rd.z2); var dir := (e - a).normalized(); var out := Vector2(dir.y, -dir.x)
		var t := 14.0; var s := 1.0
		while t < a.distance_to(e) - 6.0:
			var p := a + dir * t + out * s * (float(rd.w) * 0.5 + 1.0)
			var busy := absf(p.x) < 14.0 and p.y > -58.0 and p.y < 14.0   # the plaza has the festival's lamps in season
			if not busy and free.call(p.x, p.y, 0.6):
				var yaw := atan2(-out.x * s, -out.y * s)
				add.call("lamp", p.x, p.y, yaw)
				if g != null:
					WorldSnowKit.lamp_light(g, Vector3(p.x, _ground(zone, l, p.x, p.y) - base_y + 3.9, p.y) + Vector3(sin(yaw), 0, cos(yaw)) * 0.62)
			var m := a + dir * (t + 7.0) - out * s * (float(rd.w) * 0.5 + 1.9)
			if free.call(m.x, m.y, 1.2):
				add.call("mound%d" % (int(t) % 3), m.x, m.y, atan2(dir.x, dir.y) + PI / 2.0, 0.8)
			t += 17.0; s = -s
	var gate := Vector2(lay.roads[0].x1 + 5.2, lay.roads[0].z1 + 12.0)
	if free.call(gate.x, gate.y, 0.5):
		add.call("sign", gate.x, gate.y, PI + 0.35)
	var rng := RandomNumberGenerator.new(); rng.seed = int(l.get("seed", 1)) + 77
	for i in 16:
		var a2 := rng.randf() * TAU; var dd := radius * rng.randf_range(0.5, 1.1); var q := Vector2(cos(a2), sin(a2)) * dd
		if free.call(q.x, q.y, 3.0):
			add.call("mound2" if i % 2 == 0 else "rock%d" % (i % 3), q.x, q.y, rng.randf() * TAU, rng.randf_range(0.7, 1.1))
	return put

static func _snow_dressing(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary) -> void:
	var put := snow_placements(zone, l, base_y, lay, g)
	for id: String in put:
		if g.has_meta("audit"):
			g.get_meta("audit").append(["snow_" + id, put[id]])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = WorldSnowKit.mesh(id)
		mm.instance_count = put[id].size()
		for i in put[id].size():
			mm.set_instance_transform(i, put[id][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Snow_" + id
		mi.multimesh = mm
		mi.visibility_range_end = 700.0
		g.add_child(mi)
	WorldSnowKit.firs(g, zone, l, base_y)

## A trodden path from a door to the nearest street, if nothing stands in the way.
static func _footpath(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary, door: Vector2, out: Vector2) -> void:
	var goal := out; var least := INF
	for rd: Dictionary in lay.roads:
		var q := Geometry2D.get_closest_point_to_segment(out, Vector2(rd.x1, rd.z1), Vector2(rd.x2, rd.z2))
		if q.distance_to(out) < least:
			least = q.distance_to(out); goal = q
	var pts := PackedVector2Array()
	for i in 25:   # a bend that leaves the door straight
		var t := i / 24.0
		pts.append(door.bezier_interpolate(out + (out - door) * 0.8, out.lerp(goal, 0.6), goal, t))
	for p in pts.slice(4):
		if not RuleTown._free(lay, p.x, p.y, 0.0, -0.4):
			pts = PackedVector2Array([door, door.lerp(out, 0.5), out])   # blocked: only the doorstep
			break
	var line: Array = []
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		line.append([Vector3(pts[i].x, _ground(zone, l, pts[i].x, pts[i].y) - base_y + 0.035, pts[i].y), Vector3(dir.y, 0, -dir.x)])
	WorldSnowKit.strip(g, line, 1.5, "path")

static func _windmill(n: Node3D, b: Dictionary) -> void:
	var h := float(b.h)
	_cyl(n, 1.8, 3.0, h, _mat(int(b.color), {"rough": 0.8}), Vector3(0, h * 0.5, 0), 12)
	var cap := CylinderMesh.new(); cap.top_radius = 0.0; cap.bottom_radius = 2.4; cap.height = 2.6; cap.radial_segments = 12
	_put(n, cap, _mat(0xb0462e), Vector3(0, h + 1.3, 0))
	var hub := Node3D.new(); hub.position = Vector3(0, h - 1.0, 2.2); n.add_child(hub)
	hub.set_meta("spin", 0.6)
	for i in 4:
		var blade := _box(hub, Vector3(1.2, 9.0, 0.15), _mat(0xe6dcc6, {"rough": 0.9}), Vector3(0, 0, 0))
		blade.rotation.z = i * PI / 2
		blade.position = Vector3(sin(i * PI / 2) * -4.5, cos(i * PI / 2) * 4.5, 0)

## The door of a building with an interior map (RuleTown.doors puts its Enter point in front of the +z side):
## building audit, the lighthouse / towers / windmills / shrines had none drawn, only an invisible spot to press.
static func _entry_door(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w)
	var front: float = {"tower": w * 0.5 * 1.04 - 0.02, "office": w * 0.4 + 0.1, "lighthouse": 2.37, "windmill": 2.9,
		"shrine": w * 0.5}.get(str(b.kind), w * 0.5)
	_box(n, Vector3(2.0, 2.8, 0.2), _mat(0xd8d0c0, {"rough": 0.7}), Vector3(0, 1.4, front))
	_box(n, Vector3(1.5, 2.4, 0.2), _mat(0x3a2c22, {"rough": 0.6}), Vector3(0, 1.2, front + 0.06))

static func _lighthouse(n: Node3D, b: Dictionary) -> void:
	var h := float(b.h)
	for i in 4:
		_cyl(n, 2.2 - i * 0.25, 2.4 - i * 0.25, h / 4.0, _mat(0xf4f4f4 if i % 2 == 0 else 0xd8322a, {"rough": 0.5}), Vector3(0, h / 8.0 + i * h / 4.0, 0), 16)
	_cyl(n, 1.5, 1.5, 2.2, _mat(0xfff2b0, {"emissive": 0xffd060, "glow": 2.0}), Vector3(0, h + 1.1, 0), 12)
	var cap := CylinderMesh.new(); cap.top_radius = 0.0; cap.bottom_radius = 1.9; cap.height = 1.6; cap.radial_segments = 12
	_put(n, cap, _mat(0x2a2a2a), Vector3(0, h + 3.0, 0))

static func _ruin(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w); var d := float(b.d); var h := float(b.h)
	var wall := _mat(int(b.color), {"rough": 0.95})
	_box(n, Vector3(w, h * 0.55, d), wall, Vector3(0, h * 0.275, 0))
	_box(n, Vector3(w * 0.55, h * 0.45, d * 0.6), wall, Vector3(-w * 0.2, h * 0.55 + h * 0.2, d * 0.15))   # broken upper floors
	var dark := _mat(0x2a2826, {"rough": 1.0})
	for row in int(h * 0.55 / 3.5):
		_box(n, Vector3(w * 0.8, 1.2, 0.2), dark, Vector3(0, 1.8 + row * 3.5, d * 0.5 + 0.05))

static func _shrine(n: Node3D, b: Dictionary) -> void:
	var w := float(b.w); var h := float(b.h)
	var stone := _mat(int(b.color), {"rough": 0.8})
	_box(n, Vector3(w, h * 0.25, w), stone, Vector3(0, h * 0.125, 0))
	var mi := _put(n, hip_roof(), stone, Vector3(0, h * 0.25 + h * 0.375, 0)); mi.rotation.y = PI / 4
	mi.scale = Vector3(w * 0.62, h * 0.75, w * 0.62)
	_cyl(n, w * 0.08, w * 0.08, 1.0, _mat(0x8f5ad8, {"emissive": 0x6a30c0, "glow": 1.4}), Vector3(0, h + 0.5, 0), 8)

## West Capital monorail (map batch B2): a glassy tube on pylons above the ring road (15 m) and one crossing the
## city along the east-west avenue (22 m). Visual only: pylons stand on the road centre line, the tube is overhead.
static func rail_spans(zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary) -> Array:
	var spans: Array = []   # [Vector3 a, Vector3 b] town-local, y above the town base
	var radius := float(l.get("radius", 120))
	for rd: Dictionary in lay.roads:
		if absf(float(rd.w) - 9.0) > 0.01:   # the ring road pieces
			continue
		spans.append([Vector3(rd.x1, _ground(zone, l, rd.x1, rd.z1) - base_y + 15.0, rd.z1), Vector3(rd.x2, _ground(zone, l, rd.x2, rd.z2) - base_y + 15.0, rd.z2)])
	var steps := maxi(2, int(radius * 1.8 / 40.0))
	for i in steps:   # the east-west line
		var x0 := lerpf(-radius * 0.9, radius * 0.9, float(i) / steps); var x1 := lerpf(-radius * 0.9, radius * 0.9, float(i + 1) / steps)
		spans.append([Vector3(x0, _ground(zone, l, x0, 0.0) - base_y + 22.0, 0.0), Vector3(x1, _ground(zone, l, x1, 0.0) - base_y + 22.0, 0.0)])
	var last: Vector3 = spans[-1][1]   # the east-west line's far end had no pylon: its tube ended in mid-air
	spans.append([last, last])
	return spans

static func _monorail(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, lay: Dictionary, kit := false) -> void:
	var tube := _mat(0xc8dde8, {"rough": 0.2, "metal": 0.35})
	var pylon := _mat(0xe8ecf0, {"rough": 0.5})
	var line := _mat(0x6a9ac8, {"rough": 0.15, "metal": 0.3, "emissive": 0x1a3450, "glow": 0.5})
	var spans := rail_spans(zone, l, base_y, lay)
	if kit:
		_kit_rail(g, zone, l, base_y, spans)
		return
	for s: Array in spans:
		var a: Vector3 = s[0]; var b: Vector3 = s[1]
		var dir := b - a
		if dir.length() < 0.01:   # the end post only
			var ge := _ground(zone, l, a.x, a.z) - base_y
			_cyl(g, 0.45, 0.6, a.y - ge, pylon, Vector3(a.x, ge + (a.y - ge) * 0.5 - 1.2, a.z), 10)
			_box(g, Vector3(3.2, 0.8, 3.2), pylon, Vector3(a.x, a.y - 1.4, a.z))
			continue
		var piece := _cyl(g, 1.3, 1.3, dir.length() + 0.6, tube, (a + b) * 0.5, 14)
		piece.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
		var stripe := _cyl(g, 1.34, 1.34, dir.length() + 0.6, line, (a + b) * 0.5 + Vector3(0, 0.0, 0), 14)
		stripe.basis = Basis(Quaternion(Vector3.UP, dir.normalized())) * Basis.from_scale(Vector3(1, 1, 0.25))
		var gy := _ground(zone, l, a.x, a.z) - base_y
		# no ring pylon in the middle of the north-south avenue (building audit: it stood in the street at both
		# crossings; the east-west line's pylons run along its avenue's centre by design)
		if Vector2(a.x, a.z).length() > 30.0 and absf(a.x) > 7.0:
			_cyl(g, 0.45, 0.6, a.y - gy, pylon, Vector3(a.x, gy + (a.y - gy) * 0.5 - 1.2, a.z), 10)
			_box(g, Vector3(3.2, 0.8, 3.2), pylon, Vector3(a.x, a.y - 1.4, a.z))

## The same line from the kit: a beam on pylons, with two trams standing on it.
static func rail_placements(zone: RefCounted, l: Dictionary, base_y: float, spans: Array) -> Dictionary:
	var rails: Array = []; var posts: Array = []; var trams: Array = []
	for i in spans.size():
		var a: Vector3 = spans[i][0]; var b: Vector3 = spans[i][1]
		var dir := b - a
		if dir.length() > 0.01:
			var turn := Basis.looking_at(-dir.normalized())
			rails.append(Transform3D(turn * Basis.from_scale(Vector3(1, 1, (dir.length() + 0.5) / 10.0)), (a + b) * 0.5))
			if i == 5 or i == spans.size() - 4:
				trams.append(Transform3D(turn, (a + b) * 0.5))
		var gy := _ground(zone, l, a.x, a.z) - base_y
		if dir.length() < 0.01 or (Vector2(a.x, a.z).length() > 30.0 and absf(a.x) > 7.0):   # as _monorail: none in the avenue
			posts.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)).scaled(Vector3(1.15, (a.y - gy) / 9.6, 1.15)), Vector3(a.x, a.y - 0.12, a.z)))
	return {"rail":rails, "pylon":posts, "train":trams}

static func _kit_rail(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, spans: Array) -> void:
	var put := rail_placements(zone,l,base_y,spans)
	WorldTownKit.scatter(g, "rail", put.rail, 2600.0, [0xeef0f2, 0x2a8f98, 0xe0573f])
	WorldTownKit.scatter(g, "pylon", put.pylon, 2600.0, [0xeef0f2, 0x2a8f98, 0xe0573f])
	WorldTownKit.scatter(g, "train", put.train, 2600.0, [0xf4eee2, 0x2a8f98, 0xe0573f])

# --- roads and extras -----------------------------------------------------------------------------------
static func _road(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, rd: Dictionary, m: Material) -> void:
	var a := Vector2(rd.x1, rd.z1); var b := Vector2(rd.x2, rd.z2)
	var length := a.distance_to(b)
	var steps := maxi(1, int(length / 8.0))
	for i in steps:   # short pieces tilted with the ground (RuleTown.road_piece: the rules stand you on the same plane)
		var p0 := a.lerp(b, float(i) / steps); var p1 := a.lerp(b, float(i + 1) / steps)
		var pl := RuleTown.road_piece(zone, l, rd, i)
		var mid: Vector2 = pl.mid
		var y := float(pl.y) - base_y + 0.06
		var piece := _box(g, Vector3(float(rd.w), 0.6, p0.distance_to(p1) + 0.4), m, Vector3(mid.x, y - 0.25, mid.y))
		# sheared basis: local x along the side, z along the road, each rising with its slope; y stays vertical
		var sd: Vector2 = pl.side; var dr: Vector2 = pl.dir
		piece.basis = Basis(Vector3(sd.x, float(pl.across), sd.y), Vector3.UP, Vector3(dr.x, float(pl.along), dr.y))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _extra(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, e: Dictionary, style: String) -> void:
	var y := _ground(zone, l, float(e.x), float(e.z)) - base_y
	match str(e.kind):
		"plaza":
			_cyl(g, float(e.r), float(e.r), 0.2, _mat(0xd8d2c4, {"rough": 0.6}), Vector3(e.x, y + 0.1, e.z), 40)
		"fountain":
			_cyl(g, 6.0, 6.4, 1.0, _mat(0xcfc8b8), Vector3(e.x, y + 0.5, e.z), 28)
			_cyl(g, 5.5, 5.5, 0.2, _mat(0x5aa8e0, {"rough": 0.05, "metal": 0.2}), Vector3(e.x, y + 0.95, e.z), 28)
			_cyl(g, 0.6, 0.9, 3.5, _mat(0xcfc8b8), Vector3(e.x, y + 1.75, e.z), 12)
			_dome(g, 1.6, _mat(0x8fd0ff, {"rough": 0.05, "emissive": 0x2a6aa0, "glow": 0.5}), Vector3(e.x, y + 3.4, e.z), 0.6)
		"lamp":
			var pole := _mat(0x40444c, {"metal": 0.6, "rough": 0.4})
			_cyl(g, 0.12, 0.16, 5.0, pole, Vector3(e.x, y + 2.5, e.z), 8)
			var bulb := SphereMesh.new(); bulb.radius = 0.45; bulb.height = 0.9
			_put(g, bulb, _mat(0xfff0c8, {"emissive": 0xffd890, "glow": 1.5}), Vector3(e.x, y + 5.2, e.z))
		"field":
			var fm: Material = WorldTownKit.paint(0x7d5a3c, "plain") if WorldTownKit.has() else _mat(0x8aa63a if int(e.w) % 2 == 0 else 0xc8b04a, {"rough": 1.0})
			var fr := float(e.rot)
			var nx := maxi(1, int(float(e.w) / 6.0)); var nz := maxi(1, int(float(e.d) / 6.0))
			for i in nx:
				for k in nz:   # tiles that each sit on the ground under them
					var lx := (float(i) + 0.5) / nx * float(e.w) - float(e.w) * 0.5
					var lz := (float(k) + 0.5) / nz * float(e.d) - float(e.d) * 0.5
					var tx := float(e.x) + lx * cos(fr) + lz * sin(fr)
					var tz := float(e.z) - lx * sin(fr) + lz * cos(fr)
					var ty := _ground(zone, l, tx, tz) - base_y
					var f := _box(g, Vector3(float(e.w) / nx + 0.05, 0.5, float(e.d) / nz + 0.05), fm, Vector3(tx, ty - 0.17, tz))
					f.rotation.y = fr
					f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"bonfire":
			if style == "snowvillage" and WorldSnowKit.has():
				WorldSnowKit.prop(g, "campfire", Vector3(e.x, y, e.z))
				var flame: Material = LandmarksOrigins.B.new(g, zone, l).flame_mat(y + 0.2, y + 2.4)
				for f: Array in [[0.0, 0.0, 2.1, 0.5], [0.35, 0.2, 1.4, 0.36], [-0.3, 0.25, 1.5, 0.38], [0.05, -0.36, 1.3, 0.34]]:
					var tongue := CylinderMesh.new(); tongue.top_radius = 0.0; tongue.bottom_radius = f[3]; tongue.height = f[2]; tongue.rings = 5; tongue.radial_segments = 9
					_put(g, tongue, flame, Vector3(float(e.x) + float(f[0]), y + 0.25 + float(f[2]) * 0.5, float(e.z) + float(f[1])))
			else:
				_cyl(g, 1.2, 1.4, 0.5, _mat(0x4a3a2a), Vector3(e.x, y + 0.25, e.z), 10)
				var fire := CylinderMesh.new(); fire.top_radius = 0.0; fire.bottom_radius = 0.9; fire.height = 1.8
				_put(g, fire, _mat(0xffa030, {"emissive": 0xff7010, "glow": 2.5}), Vector3(e.x, y + 1.3, e.z))
			var light := OmniLight3D.new(); light.light_color = Color("#ffb060"); light.light_energy = 1.5; light.omni_range = 18
			light.distance_fade_enabled = true; light.distance_fade_begin = 25.0; light.distance_fade_length = 8.0
			light.position = Vector3(e.x, y + 2.5, e.z)
			g.add_child(light)
		"rubble":
			var rb := _box(g, Vector3.ONE * float(e.s), _mat(0x7a766e, {"rough": 1.0}), Vector3(e.x, y + float(e.s) * 0.3, e.z))
			rb.rotation = Vector3(float(e.s), float(e.x), float(e.z) * 0.1)
		"pier":
			var wood := _mat(0x8a6a44, {"rough": 0.9})
			var len := float(e.len)
			_box(g, Vector3(4.0, 0.3, len), wood, Vector3(e.x, 0.9 - base_y, float(e.z) - len * 0.5))
			for i in int(len / 6.0) + 1:
				for sx in [-1.8, 1.8]:
					_cyl(g, 0.22, 0.22, 4.0, wood, Vector3(float(e.x) + sx, -1.0 - base_y, float(e.z) - i * 6.0), 6)
		"boat":
			var hull := _box(g, Vector3(3.0, 1.2, 8.0), _mat(0xf4f4f4, {"rough": 0.4}), Vector3(e.x, 0.4 - base_y, e.z))
			hull.rotation.y = float(e.rot)
			var cabin := _box(g, Vector3(2.2, 1.4, 2.6), _mat(0x2a5aa8), Vector3(e.x, 1.6 - base_y, e.z))
			cabin.rotation.y = float(e.rot)
