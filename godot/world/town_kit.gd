class_name WorldTownKit
extends RefCounted
# The Blender-made town buildings and street furniture (tools/blender/town_*.py -> assets/models/town) and the shared painted
# materials. Callers ask has() first and keep the code-built mesh when the assets are missing. Models never go through
# MeshMerge (meta "spin" keeps them out: it drops UVs) and use the same placements as the rule colliders.

const DIR := "res://assets/models/town/"
const GLBS := ["town_houses.glb", "town_city.glb", "town_alien.glb", "town_sites.glb", "town_props.glb"]
const MAPS := ["town_albedo.png", "town_normal.png", "town_mask.png"]
const FAR := 2600.0   # the imported LODs carry the buildings that far
## Model sizes (town_models.py): half width, half depth, wall height, and the height where walls start to stretch
## (negative: the model scales evenly, see build_kit.gdshader).
const BASE := {"house_farm_a": [4.4, 3.7, 3.7, 2.6], "house_farm_b": [4.2, 3.7, 3.8, 2.6], "house_farm_c": [4.5, 3.8, 3.6, 2.6],
	"house_harbor_a": [4.1, 3.3, 4.1, 2.6], "house_harbor_b": [4.2, 3.4, 4.1, 2.6], "dome": [5.5, 5.5, 3.4, -2.5], "office": [7.5, 6.0, 0.0, -4.4],
	"tower": [6.5, 6.5, 0.0, -5.0], "ruin": [6.0, 5.0, 0.0, -1.0], "room": [4.4, 3.7, 3.7, 2.6]}
## Per culture: the building models for each rules kind, roof colours, accent colours.
const CULTURES := {
	"city": {"dome": ["dome_city_a", "dome_city_b", "dome_city_c"], "office": ["office_a", "office_b"], "tower": ["tower_a", "tower_b", "tower_c"],
		"roof": [0x2a8f98, 0xe0573f, 0xeaa22e, 0x6f58b8, 0x3565b0, 0x4a9c62], "accent": [0xe0573f, 0xf0b030, 0x2f7fc0, 0x2a9a86]},
	"farm": {"house": ["house_farm_a", "house_farm_b", "house_farm_c"], "roof": [0xc4502f, 0xd07c2c, 0x47719a, 0x6e8f3e, 0xb03a36], "accent": [0x2c7f94, 0x3f8f55, 0xc03c34, 0xe3a030]},
	"harbor": {"house": ["house_harbor_a", "house_harbor_b"], "roof": [0xd9573c, 0x23868f, 0x2f569c, 0xe2962c], "accent": [0x2f62ac, 0xd8483a, 0xf0b63c, 0x2a8f86]},
	"pod": {"dome": ["dome_pod_a", "dome_pod_b"], "roof": [0x1f9a86, 0x3d83c4, 0x63a83c, 0x2f7f9f], "accent": [0xe8a838, 0xd86a48]},
	"clay": {"dome": ["dome_clay_a", "dome_clay_b"], "house": ["house_farm_a", "house_farm_b", "house_farm_c"], "wall": [0xeccb98, 0xf0d8b0, 0xe2b98a], "roof": [0xc8602f, 0x2e74a8, 0xd9902f, 0x2f8f84], "accent": [0xd84a34, 0x2f7fb0, 0xeab038]},
	"crystal": {"dome": ["dome_crystal_a", "dome_crystal_b"], "house": ["house_farm_a", "house_farm_c"], "wall": [0xf0e6f6, 0xe4e8f8, 0xf6e8ee], "roof": [0x8a56dc, 0x3fb4d6, 0xd65fa8, 0x5a6ae0], "accent": [0x46c4c0, 0xf09ac0, 0xf0c050]},
	"temple": {"shrine": ["shrine"], "wall": [0xf2e2bc], "roof": [0x62449c], "accent": [0xd8962c]},
	"kae": {"shrine": ["shrine"], "wall": [0xf4ecdc], "roof": [0x2f8f8c], "accent": [0xc8506a]},
	"ruins": {"ruin": ["ruin"], "house": ["house_farm_a", "house_farm_b"], "roof": [0x8a5a48, 0x5a6470], "accent": [0x6f6256]}}

static var force_missing := false   # tests: behave as if the assets were not there
static var _found := -1
static var _paints: Dictionary = {}
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}
static var _lock := Mutex.new()     # towns build on a worker thread
static var _load_lock := Mutex.new()

static func has() -> bool:
	if _found < 0:
		_found = 1 if (GLBS + MAPS).all(func(f: String) -> bool: return ResourceLoader.exists(DIR + f)) else 0
	return _found == 1 and not force_missing

## Painted material for code-built pieces without UVs (build_piece.gdshader), one per look so MeshMerge can group them.
## kind: plain, plaster, stone, boards, tiles, metal, glass, courses, paving. o: size, rough, metal, glow.
const KINDS := ["plain", "plaster", "stone", "boards", "tiles", "metal", "glass", "courses", "paving"]
static func paint(color: int, kind := "plaster", o := {}) -> ShaderMaterial:
	var key := "%x:%s:%s" % [color, kind, o]
	_lock.lock()
	var m: ShaderMaterial = _paints.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load("res://world/shaders/build_piece.gdshader")
		m.set_shader_parameter("color", hex(color))
		m.set_shader_parameter("kind", KINDS.find(kind))
		for k: String in o:
			m.set_shader_parameter(k, float(o[k]))
		_paints[key] = m
	_lock.unlock()
	return m

static func hex(c: int) -> Color:
	return Color.hex((c << 8) | 0xff)

## The atlas material of every model ("kit"), or a street material (kind of build_road.gdshader + its colour).
static func material(id := "kit", color := 0, kind := 0) -> ShaderMaterial:
	var key := "%s:%x:%d" % [id, color, kind]
	_lock.lock()
	var m: ShaderMaterial = _mats.get(key)
	if m == null:
		m = ShaderMaterial.new()
		if id == "kit":
			m.shader = load("res://world/shaders/build_kit.gdshader")
			for i in 3:
				m.set_shader_parameter(["albedo_tex", "normal_tex", "mask_tex"][i], load(DIR + MAPS[i]))
		else:
			m.shader = load("res://world/shaders/build_road.gdshader")
			m.set_shader_parameter("color", hex(color)); m.set_shader_parameter("kind", kind)
		_mats[key] = m
	_lock.unlock()
	return m

## A model's mesh by name (shared by every instance, so the renderer batches them).
static func mesh(id: String) -> Mesh:
	_load_lock.lock()
	var loaded := not _meshes.is_empty()
	if not loaded:
		var found := {}
		for f: String in GLBS:
			var packed := load(DIR + f) as PackedScene
			if packed == null:
				continue
			var scene := packed.instantiate()
			for n in scene.find_children("*", "MeshInstance3D", true, false):
				var m: Mesh = (n as MeshInstance3D).mesh
				for s in m.get_surface_count():
					m.surface_set_material(s, material())
				found[str(n.name)] = m
			scene.free()
		_meshes = found
	var result: Mesh = _meshes.get(id)
	_load_lock.unlock()
	return result

## Everything a town build would otherwise load on its worker thread (TownStream.create).
static func warm() -> void:
	mesh("")
	paint(0xffffff, "plain")
	material("road")

static func culture(zone: RefCounted, l: Dictionary) -> String:
	var style := str(l.get("style", "village"))
	var world := str(zone.id)
	match style:
		"city", "harbor", "ruins": return style
		"garden": return "kae" if world.begins_with("kae") else "temple"
	for k: Array in [["nameck", "pod"], ["yard", "crystal"], ["grain", "clay"], ["future", "ruins"]]:
		if world.contains(k[0]):
			return "farm" if k[1] == "pod" and style == "village" else k[1]
	return "farm" if style == "village" else "pod"

static func _pick(b: Dictionary, salt: float) -> int:
	return absi(int(float(b.x) * 7.0 * salt + float(b.z) * 13.0))

static func _instance(parent: Node3D, id: String, pos := Vector3.ZERO, rot_y := 0.0, size := 1.0, far := FAR) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh(id)
	mi.transform = Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * size), pos)
	mi.set_meta("spin", true); mi.set_meta("no_collision", true)
	mi.visibility_range_end = far; mi.lod_bias = 0.7
	parent.add_child(mi)
	return mi

static func _tint(mi: GeometryInstance3D, wall: int, roof: int, accent: int) -> void:
	mi.set_instance_shader_parameter("tint_wall", hex(wall))
	mi.set_instance_shader_parameter("tint_roof", hex(roof))
	mi.set_instance_shader_parameter("tint_accent", hex(accent))

static func _fit(mi: MeshInstance3D, base: Array, fit: Vector4) -> void:
	mi.set_instance_shader_parameter("base", Vector4(base[0], base[1], base[2], base[3]))
	mi.set_instance_shader_parameter("fit", fit)
	var kx := fit.x / float(base[0]); var kz := fit.y / float(base[1])
	var a := mi.mesh.get_aabb()   # the shader moves vertices: tell the culling
	var up := maxf(maxf(kx, kz), fit.z / float(base[2]))
	mi.custom_aabb = AABB(Vector3(a.position.x * kx - 1.0, a.position.y - 0.5, a.position.z * kz - 1.0), Vector3(a.size.x * kx + 2.0, a.end.y * up + 1.5 - a.position.y, a.size.z * kz + 2.0))

## The model for a building, or "" when this culture has none for its kind (the code-built one stays).
static func model_id(b: Dictionary, cult: String) -> String:
	var kind := str(b.kind)
	if kind in ["windmill", "lighthouse"]:
		return kind
	var ids: Array = CULTURES[cult].get(kind, [])
	if ids.is_empty():
		return ""
	var h := float(b.h)
	match kind:
		"shrine": return "shrine_big" if float(b.w) > 10.0 else "shrine_small"
		"ruin": return "ruin_a9" if h < 12.0 else ("ruin_b16" if h < 20.0 else "ruin_c24")
		"office": return ids[_pick(b, 1.0) % ids.size()] + ("15" if h < 18.5 else "23")
		"tower": return ids[_pick(b, 1.0) % ids.size()] + ("37" if h < 45.0 else "54")
	return ids[_pick(b, 1.0) % ids.size()]

## Half width, half depth, wall height, stretch height of a model id.
static func base_of(id: String) -> Array:
	if BASE.has(id):
		return BASE[id]
	var out: Array = (BASE[id.get_slice("_", 0)] as Array).duplicate()
	if out[2] == 0.0:
		out[2] = float(id.right(2)) if id.right(2).is_valid_int() else float(id.right(1))
	return out

## The rules' half width, half depth and wall height of a building, as the old code-built ones used them.
static func fit_of(b: Dictionary) -> Vector4:
	var hw := float(b.w) * 0.5
	match str(b.kind):
		"dome": return Vector4(hw, hw, 3.4, 0.0)
		"office": return Vector4(hw, float(b.w) * 0.4, b.h, 0.0)
		"tower": return Vector4(hw, hw, b.h, 0.0)
	return Vector4(hw, float(b.d) * 0.5, b.h, 0.0)

## Draws a building on its rules footprint (doorway or door in the +z side). False: no model, use the code-built one.
static func building(n: Node3D, b: Dictionary, cult: String) -> bool:
	var id := model_id(b, cult)
	if id == "" or mesh(id) == null:
		return false
	var c: Dictionary = CULTURES[cult]
	var kind := str(b.kind)
	var wall := int(b.color)
	if c.has("wall"):
		wall = c.wall[_pick(b, 3.0) % c.wall.size()]
	var roof: int = c.roof[_pick(b, 2.0) % c.roof.size()]
	var accent: int = c.accent[_pick(b, 5.0) % c.accent.size()]
	if kind == "lighthouse":
		roof = 0xd8382c; accent = 0x2f62ac
	var mi := _instance(n, id)
	mi.set_meta("kit_building", true)
	_tint(mi, wall, roof, accent)
	match kind:
		"house", "dome", "office", "tower", "ruin": _fit(mi, base_of(id), fit_of(b))
		"windmill":
			var s := _instance(n, "sails", Vector3(0, float(b.h) - 1.0, 3.1))
			s.set_instance_shader_parameter("base", Vector4(-0.6, 0, 0, 0))   # turns
			s.custom_aabb = AABB(Vector3(-9, -9, -1), Vector3(18, 18, 2))   # its swept circle
			_tint(s, wall, roof, accent)
	if kind in RuleTown.WALK_IN:
		var r := _instance(n, "room" if kind == "house" else "room_round", Vector3.ZERO, 0.0, 1.0, 45.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tint(r, wall, roof, accent)
		_fit(r, BASE.room if kind == "house" else BASE.dome, fit_of(b))
	return true

## Many copies of one prop: one draw call.
static func scatter(g: Node3D, id: String, xfs: Array, far := 420.0, tints := [0xf2ead8, 0x2f7f8f, 0xd8483a], shadow := true) -> void:
	if xfs.is_empty():
		return
	if g.has_meta("audit"):
		g.get_meta("audit").append([id, xfs])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(id)
	mm.instance_count = xfs.size()
	var bounds := AABB((xfs[0] as Transform3D).origin, Vector3.ZERO)
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		bounds = bounds.expand((xfs[i] as Transform3D).origin)
	var reach := bounds.size.length() * 0.5   # visibility ranges measure from the middle of all copies: count from the outermost one
	var mi := MultiMeshInstance3D.new()
	mi.name = "Kit_" + id
	mi.multimesh = mm
	mi.visibility_range_end = minf(far, DETAIL_END) + reach
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint(mi, tints[0], tints[1], tints[2])
	g.add_child(mi)
	# One multimesh has one LOD for all its copies: beyond the detail range a reduced model takes over.
	if far > DETAIL_END and id not in ["wheat", "cabbage", "furrow"]:
		var fm := MultiMesh.new(); fm.transform_format = MultiMesh.TRANSFORM_3D; fm.mesh = _far_mesh(mm.mesh); fm.instance_count = xfs.size()
		for i in xfs.size(): fm.set_instance_transform(i, xfs[i])
		var distant := MultiMeshInstance3D.new(); distant.name = "Far_" + id; distant.multimesh = fm
		distant.visibility_range_begin = DETAIL_END + reach; distant.visibility_range_end = far + reach
		distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tint(distant, tints[0], tints[1], tints[2])
		g.add_child(distant)

# --- streets ------------------------------------------------------------------------------------------------
const CITY := 0
const DIRT := 1
const FLAGS := 2     # stone path
const BROKEN := 3
const PLAZA := 4

## A street on the rules' road planes. line: [[centre, side (unit, sloped)], ...] in parent space (WorldTown.road_line).
static func street(parent: Node3D, line: Array, width: float, mat: Material) -> void:
	var hw := width * 0.5; var over := 0.7
	var rowsx: Array = [-hw - over, -hw, -hw * 0.5, 0.0, hw * 0.5, hw, hw + over]
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array()
	var along := 0.0; var length := 0.0
	for i in range(1, line.size()):
		length += (line[i][0] as Vector3).distance_to(line[i - 1][0])
	for i in line.size():
		var c: Vector3 = line[i][0]; var side: Vector3 = line[i][1]
		if i > 0:
			along += c.distance_to(line[i - 1][0])
		var dir: Vector3 = (line[mini(i + 1, line.size() - 1)][0] - line[maxi(i - 1, 0)][0]).normalized()
		var up := dir.cross(side).normalized()
		if up.y < 0.0:
			up = -up
		for x: float in rowsx:
			v.append(c + side * x - Vector3(0, 0.22 if absf(x) > hw + 0.01 else 0.0, 0)); uv.append(Vector2(x, along)); uv2.append(Vector2(hw, length)); nn.append(up)
	var k := rowsx.size()
	for i in line.size() - 1:
		for j in k - 1:
			var a := i * k + j
			ix.append_array(PackedInt32Array([a, a + 1, a + k, a + 1, a + k + 1, a + k]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_street_node(parent, m, mat, "road")

static func _street_node(parent: Node3D, m: Mesh, mat: Material, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = FAR
	mi.set_meta("spin", true); mi.set_meta("no_collision", true)
	parent.add_child(mi)
	return mi

## The city's carriageway: one material per town that knows every road, so crossings are painted as crossings.
static func city_streets(roads: Array, color: int) -> ShaderMaterial:
	var m: ShaderMaterial = material("road", color, CITY).duplicate()
	var seg := PackedVector4Array(); var w := PackedFloat32Array()
	for rd: Dictionary in roads.slice(0, 24):
		seg.append(Vector4(rd.x1, rd.z1, rd.x2, rd.z2)); w.append(float(rd.w) * 0.5)
	m.set_shader_parameter("segs", seg.size()); m.set_shader_parameter("seg", seg); m.set_shader_parameter("seg_w", w)
	return m

static func plaza(g: Node3D, pos: Vector3, r: float, color: int) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r + 0.12; c.height = 0.5; c.radial_segments = 64
	_street_node(g, c, material("road", color, PLAZA), "plaza").position = pos + Vector3(0, -0.05, 0)

## Rows of crops on a field's tiles (each tile sits on the ground under it, RuleTown.surface_at).
static func crops(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float, e: Dictionary) -> void:
	var fr := float(e.rot); var w := float(e.w); var d := float(e.d)
	var wheat := int(e.w) % 2 == 1
	var nx := maxi(1, int(w / 6.0)); var nz := maxi(1, int(d / 6.0))
	var step := 0.95 if wheat else 1.25
	var xfs: Array = []; var rows: Array = []
	var turn := Basis(Vector3.UP, fr)
	var n_rows := int((d - 0.8) / step); var n_len := int((w - 0.6) / 2.0)
	for i in n_rows:
		for k in n_len:
			var lx := (k + 0.5) / n_len * (w - 0.6) - (w - 0.6) * 0.5; var lz := (i + 0.5) / n_rows * (d - 0.8) - (d - 0.8) * 0.5
			var tx := (floorf((lx + w * 0.5) / w * nx) + 0.5) / nx * w - w * 0.5; var tz := (floorf((lz + d * 0.5) / d * nz) + 0.5) / nz * d - d * 0.5
			var at := func(a: float, b: float) -> Vector2: return Vector2(float(e.x) + a * cos(fr) + b * sin(fr), float(e.z) - a * sin(fr) + b * cos(fr))
			var t: Vector2 = at.call(tx, tz); var p: Vector2 = at.call(lx, lz)
			var pos := Vector3(p.x, RuleTown.ground(zone, l, t.x, t.y) - base_y + RuleTown.FIELD_TOP, p.y)
			xfs.append(Transform3D(turn * Basis(Vector3.UP, PI if (i + k) % 2 == 0 else 0.0), pos))
			rows.append(Transform3D(turn * Basis(Vector3.UP, PI / 2.0), pos))
	scatter(g, "wheat" if wheat else "cabbage", xfs, 140.0, [0xf2ead8, 0x2f7f8f, 0xd8483a], false)
	scatter(g, "furrow", rows, 220.0, [0xf2ead8, 0x2f7f8f, 0xd8483a], false)
	if wheat:
		scatter(g, "scarecrow", [Transform3D(turn, xfs[xfs.size() / 2].origin)], 220.0)

# --- seen from afar --------------------------------------------------------------------------------------------
const DETAIL_END := 240.0
static var _array_lock := Mutex.new()

## A model's coarsest LOD that still has its shape, with only the vertices it needs: props seen from afar.
const FAR_TRIS := 60
const FAR_ERROR := 8.0   # generate_lods' error; above it shapes fall apart
static var _far_meshes: Dictionary = {}
static func _far_mesh(m: Mesh) -> Mesh:
	_array_lock.lock()
	var out: ArrayMesh = _far_meshes.get(m)
	if out == null:
		var a := m.surface_get_arrays(0)
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		importer.generate_lods(60.0, 15.0, [])
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in importer.get_surface_lod_count(0):
			var lod := importer.get_surface_lod_indices(0, i)
			if lod.size() >= FAR_TRIS * 3 and importer.get_surface_lod_size(0, i) <= FAR_ERROR:
				ix = lod
		var remap := {}; var keep := PackedInt32Array(); var packed := PackedInt32Array()
		for i in ix:
			if not remap.has(i):
				remap[i] = keep.size(); keep.append(i)
			packed.append(remap[i])
		var small := []; small.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if a[k] == null:
				continue
			var from: Variant = a[k]; var to: Variant = from.duplicate(); var per := 4 if k == Mesh.ARRAY_TANGENT else 1
			to.resize(keep.size() * per)
			for i in keep.size():
				for j in per:
					to[i * per + j] = from[keep[i] * per + j]
			small[k] = to
		small[Mesh.ARRAY_INDEX] = packed
		out = ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, small)
		out.surface_set_material(0, material())
		_far_meshes[m] = out
	_array_lock.unlock()
	return out
