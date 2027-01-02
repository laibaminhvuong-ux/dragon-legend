# Dev: the two Godot ends of the Blender-made character parts (task GC). Run headless:
#   godot --headless --path godot -s res://tools_bake_outfits.gd -- --dump=<dir>   bodies -> JSON for tools/blender/char_*.py
#   ... --bake=<dir>   Blender's JSON + PNG -> assets/characters/outfits (--outfit=ridge)      ... --lods   LODs for the base bodies
extends SceneTree

func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	if args.has("dump"):
		for kind: String in ["hero_male", "hero_female"]:
			_dump(kind, "%s/%s.json" % [args.dump, kind])
	if args.has("bake"):
		_bake(args.bake, args.get("outfit", "wayfarer"))
	if args.has("hair"):
		_hair(args.hair)
	if args.has("fur"):
		_fur(args.fur)
	if args.has("ape"):
		_ape(args.ape)
	if args.has("lods"):
		_body_lods()
	quit()

## Blender's hair.json -> assets/characters/hair/<style>.res
func _hair(work: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/hair.json"))
	DirAccess.make_dir_recursive_absolute(Hair.SCULPTED_DIR)
	for style: String in d:
		var h: Dictionary = d[style]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in (h.v as Array).size() / 3:
			st.set_normal(Vector3(h.n[v * 3], h.n[v * 3 + 1], h.n[v * 3 + 2])); st.set_uv(Vector2(h.uv[v * 2], h.uv[v * 2 + 1]))
			st.set_color(Color(h.c[v * 4], h.c[v * 4 + 1], h.c[v * 4 + 2], h.c[v * 4 + 3]))
			var at := Vector3(h.v[v * 3], h.v[v * 3 + 1], h.v[v * 3 + 2])
			if style in Hair.MANES:   # skinned (Mane): the shine's coordinates of hair_toon.gdshader are baked, colour a marks it
				var dir := (at - Vector3(0, 0.045, -0.01)).normalized()
				st.set_uv2(Vector2(atan2(dir.x, dir.z) / TAU, acos(clampf(dir.dot(Vector3(0.0, 0.94, 0.34)), -1.0, 1.0))))
				st.set_color(Color(h.c[v * 4], h.c[v * 4 + 1], h.c[v * 4 + 2], 0.6))
				st.set_bones(PackedInt32Array([0, 1, 2, 3])); st.set_weights(Mane.weights(at))
			st.add_vertex(at)
		for i in h.tri: st.add_index(i)
		var m := _mesh_with_lods(st.commit_to_arrays(), true)
		ResourceSaver.save(m, Hair.SCULPTED_DIR + style + ".res", ResourceSaver.FLAG_COMPRESS)
		print("hair %s: %d tris, lods %s" % [style, h.tri.size() / 3, m.get_meta("lods").values().map(func(i: PackedInt32Array) -> int: return i.size() / 3)])

## Blender's fur.json -> the coat of a player's Super Saiyar 4, one skinned mesh per body
func _fur(work: String) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/fur.json"))
	DirAccess.make_dir_recursive_absolute(Pelt.DIR)
	for kind: String in all:
		var d: Dictionary = all[kind]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		for v in (d.v as Array).size() / 3:
			st.set_normal(Vector3(d.n[v * 3], d.n[v * 3 + 1], d.n[v * 3 + 2])); st.set_uv(Vector2(v % 2, 0))
			st.set_color(Color(d.c[v * 3], d.c[v * 3 + 1], d.c[v * 3 + 2])); st.set_custom(0, Color(d.rest[v * 3], d.rest[v * 3 + 1], d.rest[v * 3 + 2], 1.0))
			st.set_bones(PackedInt32Array(d.bones.slice(v * 4, v * 4 + 4))); st.set_weights(PackedFloat32Array(d.weights.slice(v * 4, v * 4 + 4)))
			st.add_vertex(Vector3(d.v[v * 3], d.v[v * 3 + 1], d.v[v * 3 + 2]))
		for i in d.tri: st.add_index(i)
		var m := _mesh_with_lods(st.commit_to_arrays(), true)
		m.set_meta("binds", PackedStringArray(d.names))
		print("fur %s: %d tris, lods %s, saved %s" % [kind, d.tri.size() / 3, m.get_meta("lods").values().map(func(i: PackedInt32Array) -> int: return i.size() / 3), error_string(ResourceSaver.save(m, Pelt.DIR + kind + ".res", ResourceSaver.FLAG_COMPRESS))])

## Blender's ape.json -> the Great Ape's skinned mesh
func _ape(work: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/ape.json"))
	DirAccess.make_dir_recursive_absolute(ApeBody.MESH.get_base_dir())
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in (d.v as Array).size() / 3:
		st.set_normal(Vector3(d.n[v * 3], d.n[v * 3 + 1], d.n[v * 3 + 2])); st.set_uv(Vector2(d.uv[v * 2], d.uv[v * 2 + 1])); st.set_uv2(Vector2(d.uv2[v * 2], d.uv2[v * 2 + 1]))
		st.set_color(Color(d.c[v * 4], d.c[v * 4 + 1], d.c[v * 4 + 2], d.c[v * 4 + 3]))
		st.set_bones(PackedInt32Array(d.bones.slice(v * 4, v * 4 + 4))); st.set_weights(PackedFloat32Array(d.weights.slice(v * 4, v * 4 + 4)))
		st.add_vertex(Vector3(d.v[v * 3], d.v[v * 3 + 1], d.v[v * 3 + 2]))
	for i in d.tri: st.add_index(i)
	var m := _mesh_with_lods(st.commit_to_arrays(), true)
	print("ape: %d tris, lods %s, saved %s" % [d.tri.size() / 3, m.get_meta("lods").values().map(func(i: PackedInt32Array) -> int: return i.size() / 3), error_string(ResourceSaver.save(m, ApeBody.MESH, ResourceSaver.FLAG_COMPRESS))])

const OUT := OutfitMesh.DIR

## Blender's <outfit>.json -> one skinned mesh per body (outfit) and one for the sash tails, with LOD index lists in meta.
func _bake(work: String, id: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/%s.json" % id))
	DirAccess.make_dir_recursive_absolute(OUT)
	var tails := float((d.pieces as Array).find("tails"))
	for kind: String in d.bodies:
		var b: Dictionary = d.bodies[kind]
		var knot := Vector3(b.knot[0], b.knot[1], b.knot[2])
		for part: String in ["outfit", "tails"]:
			var arr := _pick(d, b, func(piece: float) -> bool: return (piece == tails) == (part == "tails"), knot if part == "tails" else Vector3.ZERO)
			var m := _mesh_with_lods(arr, part == "outfit")
			m.set_meta("binds", PackedStringArray(d.names))
			m.set_meta("knot", knot)
			m.set_meta("show_arm", float(d.show_arm))
			ResourceSaver.save(m, "%s%s_%s_%s.res" % [OUT, id, kind, part], ResourceSaver.FLAG_COMPRESS)
			print("%s %s: %d verts, tris %s" % [kind, part, arr[Mesh.ARRAY_VERTEX].size(), [arr[Mesh.ARRAY_INDEX].size() / 3] + m.get_meta("lods").values().map(func(i: PackedInt32Array) -> int: return i.size() / 3)])
	for t: String in [id + "_detail", id + "_normal"]:
		DirAccess.copy_absolute("%s/%s.png" % [work, t], ProjectSettings.globalize_path(OUT + t + ".png"))

func _pick(d: Dictionary, b: Dictionary, keep: Callable, origin: Vector3) -> Array:
	var map := {}
	var idx := PackedInt32Array()
	for i in (d.tri as Array).size():
		var v := int(d.tri[i])
		if keep.call(float(d.piece[v])):
			if not map.has(v): map[v] = map.size()
			idx.append(map[v])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for v: int in map:
		st.set_normal(Vector3(b.n[v * 3], b.n[v * 3 + 1], b.n[v * 3 + 2])); st.set_uv(Vector2(d.uv[v * 2], d.uv[v * 2 + 1])); st.set_uv2(Vector2(d.slot[v], 0))
		st.set_custom(0, Color(b.rest[v * 3], b.rest[v * 3 + 1], b.rest[v * 3 + 2], 1.0))
		st.set_bones(PackedInt32Array(d.bones.slice(v * 4, v * 4 + 4))); st.set_weights(PackedFloat32Array(d.weights.slice(v * 4, v * 4 + 4)))
		st.add_vertex(Vector3(b.v[v * 3], b.v[v * 3 + 1], b.v[v * 3 + 2]) - origin)
	for i in idx: st.add_index(i)
	st.generate_tangents()
	return st.commit_to_arrays()

## LODs by the engine's own simplifier (editor binary only, so they are baked here): meta "lods" = {edge length: indices}.
static func _lods(arr: Array) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 60.0, [])
	var out := {}
	for l in im.get_surface_lod_count(0):
		var i := im.get_surface_lod_indices(0, l)
		if i.size() >= 600 and (out.is_empty() or i.size() < (out.values()[-1] as PackedInt32Array).size() * 0.75):
			out[im.get_surface_lod_size(0, l)] = i
	return out

static func _mesh_with_lods(arr: Array, lods: bool) -> ArrayMesh:
	var m := ArrayMesh.new()
	var l := _lods(arr) if lods else {}
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], l, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.set_meta("lods", l)
	return m

## Index-only LODs for the Universal Base Characters bodies: every fighter gets cheaper with distance.
func _body_lods() -> void:
	for kind: String in HeroBody.KINDS:
		var m: ArrayMesh = load(HeroBody.DIR + kind + ".res")
		var l := _lods(m.surface_get_arrays(0))
		var holder := Resource.new(); holder.set_meta("lods", l)
		ResourceSaver.save(holder, HeroBody.DIR + kind + "_lods.res", ResourceSaver.FLAG_COMPRESS)
		print(kind, " ", m.surface_get_array_index_len(0) / 3, " -> ", l.keys().map(func(k: float) -> String: return "%.3f:%d" % [k, l[k].size() / 3]))

## The body as the game wears it: vertices, normals, mannequin-space rest positions, triangles, skin.
func _dump(kind: String, path: String) -> void:
	var body: Node3D = Fighter.BASE.instantiate()
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	HeroBody.wear(kind, sk, mi)
	var arr := mi.mesh.surface_get_arrays(0)
	var flat := func(v: PackedVector3Array) -> Array:
		var o := []
		for p in v: o.append_array([p.x, p.y, p.z])
		return o
	var joints := {}
	for k: String in HeroBody.source(kind).joints:
		var j: Vector3 = HeroBody.source(kind).joints[k]
		joints[k] = [j.x, j.y, j.z]
	var out := {"v": flat.call(arr[Mesh.ARRAY_VERTEX]), "n": flat.call(arr[Mesh.ARRAY_NORMAL]), "rest": Array(arr[Mesh.ARRAY_CUSTOM0]),
		"tri": Array(arr[Mesh.ARRAY_INDEX]), "bones": Array(arr[Mesh.ARRAY_BONES]), "weights": Array(arr[Mesh.ARRAY_WEIGHTS]),
		"binds": Array(HeroBody.source(kind).binds), "joints": joints}
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(out))
	print("dumped ", path)
	body.free()
