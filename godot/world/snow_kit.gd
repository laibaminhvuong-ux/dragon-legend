class_name WorldSnowKit
extends RefCounted
# The Blender-made snow village (tools/blender/world_snow_*.py -> assets/models/snow): cabins, street props, firs, the
# road and its materials. Every caller asks has() first and keeps its code-built mesh when the assets are missing.
# Models never go through MeshMerge (meta "spin" keeps them out: it drops UVs) and never collide: the rules own
# collision (RuleTown.walls), and festival pieces record their old solid shapes (LandmarksXmas).

const DIR := "res://assets/models/snow/"
const FILES := ["snow_cabins.glb", "snow_props.glb", "snow_atlas_albedo.png", "snow_atlas_normal.png", "snow_atlas_mask.png",
	"snow_boughs.png", "snow_cobble_albedo.png", "snow_cobble_normal.png"]
## Model sizes: half width, half depth, wall height (cabin() calls in world_snow_models.py).
const CABINS := {"a": Vector3(3.9, 3.2, 3.7), "b": Vector3(3.85, 3.05, 4.15), "c": Vector3(5.1, 4.35, 4.25)}
const FAR := 1400.0

static var force_missing := false   # tests: behave as if the assets were not there
static var _found := -1
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}
static var _lock := Mutex.new()     # towns build on a worker thread

static func has() -> bool:
	if _found < 0:
		_found = 1 if FILES.all(func(f: String) -> bool: return ResourceLoader.exists(DIR + f)) else 0
	return _found == 1 and not force_missing

static func material(kind: String) -> ShaderMaterial:
	_lock.lock()
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		match kind:
			"atlas":
				m.shader = load("res://world/shaders/snow_kit.gdshader")
				for t in ["albedo", "normal", "mask"]:
					m.set_shader_parameter(t + "_tex", load(DIR + "snow_atlas_%s.png" % t))
			"bough":
				WorldWind.ensure_globals()
				m.shader = load("res://world/shaders/fir.gdshader")
				m.set_shader_parameter("albedo_tex", load(DIR + "snow_boughs.png"))
			"lights":
				m.shader = load("res://world/shaders/twinkle_v.gdshader")
			_:   # road, path
				m.shader = load("res://world/shaders/snow_road.gdshader")
				m.set_shader_parameter("cobble_tex", load(DIR + "snow_cobble_albedo.png"))
				m.set_shader_parameter("cobble_normal", load(DIR + "snow_cobble_normal.png"))
				m.set_shader_parameter("path", 1.0 if kind == "path" else 0.0)
		_mats[kind] = m
	var out: ShaderMaterial = _mats[kind]
	_lock.unlock()
	return out

## A model's mesh by name, its materials assigned (shared by every instance, so the renderer batches them).
static func mesh(id: String) -> Mesh:
	_lock.lock()
	var loaded := not _meshes.is_empty()
	_lock.unlock()
	if not loaded:
		var found := {}
		for f in ["snow_cabins.glb", "snow_props.glb"]:
			var scene := (load(DIR + f) as PackedScene).instantiate()
			for n in scene.find_children("*", "MeshInstance3D", true, false):
				var m: Mesh = (n as MeshInstance3D).mesh
				for s in m.get_surface_count():
					var src := m.surface_get_material(s)
					var bough := src != null and src.resource_name == "bough"
					m.surface_set_material(s, material("lights" if n.name == "xtree_lights" else ("bough" if bough else "atlas")))
				found[str(n.name)] = m
			scene.free()
		_lock.lock()
		_meshes = found
		_lock.unlock()
	return _meshes.get(id)

static func prop(parent: Node3D, id: String, pos: Vector3, rot_y := 0.0, size := 1.0, far := 260.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh(id)
	mi.transform = Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * size), pos)
	mi.set_meta("spin", true)
	mi.set_meta("no_collision", true)
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi

## The model whose proportions are closest to a building (the shader stretches it the rest of the way).
static func cabin_variant(w: float, d: float, h: float) -> String:
	var best := "a"; var least := INF
	for id: String in CABINS:
		var s: Vector3 = CABINS[id]
		var cost := absf(log(w * 0.5 / s.x)) + absf(log(d * 0.5 / s.y)) + 1.2 * absf(log((h - 2.55) / (s.z - 2.55)))
		if cost < least:
			least = cost; best = id
	return best

## A cabin on its rules footprint: outer walls at w x d, eaves at h, the doorway RuleTown.DOOR wide in the +z wall.
static func cabin(n: Node3D, b: Dictionary, slope: Vector2) -> MeshInstance3D:
	var w := float(b.w); var d := float(b.d); var h := float(b.h)
	var id := cabin_variant(w, d, h)
	var s: Vector3 = CABINS[id]
	var mi := prop(n, "cabin_" + id, Vector3.ZERO, 0.0, 1.0, FAR)
	mi.custom_aabb = AABB(Vector3(-w * 0.5 - 2.2, -2.0, -d * 0.5 - 2.2), Vector3(w + 4.4, h + 8.0, d + 5.0))
	mi.set_instance_shader_parameter("fit", Vector4(w * 0.5, d * 0.5, h, 0.0))
	mi.set_instance_shader_parameter("base", Vector4(s.x, s.y, s.z, 0.0))
	mi.set_instance_shader_parameter("slope", slope)
	var c := Color.hex((int(b.color) << 8) | 0xff)   # the layout's three browns as a light tint on the painted logs
	mi.set_instance_shader_parameter("wood_tint", Color(c.r / 0.565, c.g / 0.384, c.b / 0.243).lerp(Color.WHITE, 0.35))
	return mi

## Village street or footpath: a strip on the rules' road planes (RuleTown.road_piece), ruts pressed in, its edges
## sinking under the snow. `line` = [[centre: Vector3, side: Vector3 (unit, sloped)], ...] in parent space.
static func strip(parent: Node3D, line: Array, width: float, kind: String) -> void:
	var over := 0.9 if kind == "road" else 0.45
	var hw := width * 0.5
	var rows: Array = [-hw - over, -hw - over * 0.35, -hw + 0.35, -1.6, -1.15, -0.7, 0.0, 0.7, 1.15, 1.6, hw - 0.35, hw + over * 0.35, hw + over] if kind == "road" \
		else [-hw - over, -hw * 0.6, 0.0, hw * 0.6, hw + over]
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
	var along := 0.0
	for i in line.size():
		var c: Vector3 = line[i][0]; var side: Vector3 = line[i][1]
		if i > 0:
			along += c.distance_to(line[i - 1][0])
		for x: float in rows:
			var out := clampf((hw + over - absf(x)) / (over + 0.6), 0.0, 1.0)   # 0 at the rim
			var y := -0.16 * (1.0 - smoothstep(0.0, 0.75, out)) if kind == "road" else -0.05 * (1.0 - out)
			if kind == "road" and absf(absf(x) - 1.15) < 0.01:
				y -= 0.035
			v.append(c + side * x + Vector3(0, y, 0)); uv.append(Vector2(x, along)); col.append(Color(out, 0, 0))
	var k := rows.size()
	for i in line.size() - 1:
		for j in k - 1:
			var a := i * k + j
			ix.append_array(PackedInt32Array([a, a + 1, a + k, a + 1, a + k + 1, a + k]))
	var st := SurfaceTool.new()
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix
	st.create_from_arrays(arr)
	st.generate_normals(); st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = kind
	mi.mesh = st.commit()
	mi.material_override = material(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = FAR
	mi.set_meta("spin", true); mi.set_meta("no_collision", true)
	parent.add_child(mi)

## Reject low countryside outside snow fields before surface_at samples
## the four neighbouring heights for the normal. Regions supply their own
## biome. Keep this broad check conservative relative to RulePlanet.surface_at.
static func _possible_snow(planet: RulePlanet, x: float, z: float) -> bool:
	for f: Dictionary in planet._base.get("snow",[]):
		if RuleZone._distance(x-f.x,z-f.z) <= f.r + absf(f.edge):
			return true
	if not planet._main_region(x,z).is_empty():
		return true
	# The altitude snow line is 120 m with a 20 m noise displacement.
	# The normalized gradient noise is bounded by 2 in magnitude.
	return planet.height_at(x,z) >= 80.0

## Firs round the village (decoration, on snow outside the town's edge): sectors of instances, boughs near, light cards far.
static func fir_placements(zone: RefCounted, l: Dictionary, base_y: float) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = int(l.get("seed", 1)) * 31 + 5
	var radius := float(l.get("radius", 110.0))
	var roads: Array = RuleTown.layout(l).roads
	var sectors: Array = []
	for i in 10:
		sectors.append([[], [], []])
	var put: Array[Vector2] = []
	for i in 420:
		var a := rng.randf() * TAU
		var d := radius * (1.0 + 0.62 * pow(rng.randf(), 1.5))
		var p := Vector2(sin(a) * d, cos(a) * d)
		var size := rng.randf_range(0.7, 1.25); var spin := rng.randf() * TAU; var kind := rng.randi() % 3
		var clear := put.all(func(q: Vector2) -> bool: return q.distance_to(p) > 4.2)
		for rd: Dictionary in roads:   # leave the ways in open
			var u := Vector2(rd.x1, rd.z1); var e := Vector2(rd.x2, rd.z2); var dir := (e - u).normalized()
			if absf((p - u).cross(dir)) < float(rd.w) * 0.5 + 7.0:
				clear = false
		if not clear:
			continue
		var rot := float(l.get("rot", 0.0))
		var wx := float(l.x) + p.x * cos(rot) + p.y * sin(rot); var wz := float(l.z) - p.x * sin(rot) + p.y * cos(rot)
		if zone is RulePlanet and l.get("hamlet",false) and not _possible_snow(zone,wx,wz):
			continue
		if zone.surface_at(wx, wz) != "snow" or zone.normal_at(wx, wz).y < 0.5:
			continue
		put.append(p)
		var y := RuleTown.ground(zone, l, p.x, p.y) - base_y
		(sectors[int(a / TAU * 10.0) % 10][kind] as Array).append(Transform3D(Basis(Vector3.UP, spin).scaled(Vector3(size, size * rng.randf_range(0.9, 1.15), size)), Vector3(p.x, y - 0.1, p.y)))
	return sectors

static func firs(g: Node3D, zone: RefCounted, l: Dictionary, base_y: float) -> void:
	var sectors := fir_placements(zone,l,base_y)
	for s in 10:
		for kind in 3:
			var xfs: Array = sectors[s][kind]
			if xfs.is_empty():
				continue
			if g.has_meta("audit"):
				g.get_meta("audit").append(["fir%d" % kind, xfs])
			var mid := Vector3.ZERO
			for x: Transform3D in xfs:
				mid += x.origin / xfs.size()
			for far in [false, true]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh("fir%d%s" % [kind, "_far" if far else ""])
				mm.instance_count = xfs.size()
				for i in xfs.size():
					mm.set_instance_transform(i, Transform3D((xfs[i] as Transform3D).basis, (xfs[i] as Transform3D).origin - mid))
				var mi := MultiMeshInstance3D.new()
				mi.name = "Firs_%d_%d%s" % [s, kind, "_far" if far else ""]
				mi.multimesh = mm; mi.position = mid
				if far:
					mi.visibility_range_begin = 75.0; mi.visibility_range_end = 900.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					mi.visibility_range_end = 75.0
				g.add_child(mi)

## A street lamp's light: warm, short, off by day distance.
static func lamp_light(parent: Node3D, pos: Vector3, energy := 0.7, reach := 8.0) -> void:
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.72, 0.38); o.light_energy = energy; o.omni_range = reach; o.omni_attenuation = 1.4
	o.position = pos
	o.distance_fade_enabled = true; o.distance_fade_begin = 55.0; o.distance_fade_length = 20.0
	parent.add_child(o)
