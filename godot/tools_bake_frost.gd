# Dev: Blender's frost.json (tools/blender/char_frost.py) -> assets/characters/frost/<stage>_<body>_<part>[.L|.R].res, with
# LODs and the rest positions BodySculpt needs. Run headless:
#   godot --headless --path godot -s res://tools_bake_frost.gd -- --bake=<work>
extends "res://tools_bake_outfits.gd"

func _initialize() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].trim_prefix("--bake=") + "/frost.json"))
	DirAccess.make_dir_recursive_absolute("res://assets/characters/frost")
	for id: String in d:
		var p: Dictionary = d[id]
		for b in (p.names as Array).size():   # one file per bone: rigid pieces
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			var map := {}
			var idx := PackedInt32Array()
			for v: float in p.tri:
				var i := int(v)
				if int(p.bone[i]) != b: continue
				if not map.has(i):
					map[i] = map.size()
					st.set_normal(Vector3(p.n[i * 3], p.n[i * 3 + 1], p.n[i * 3 + 2])); st.set_uv(Vector2(p.uv[i * 2], p.uv[i * 2 + 1])); st.set_uv2(Vector2(p.uv2[i * 2], p.uv2[i * 2 + 1]))
					st.set_color(Color(p.occ[i], 0, 0)); st.set_custom(0, Color(p.rest[i * 3], p.rest[i * 3 + 1], p.rest[i * 3 + 2], 1.0))
					st.add_vertex(Vector3(p.v[i * 3], p.v[i * 3 + 1], p.v[i * 3 + 2]))
				idx.append(map[i])
			for i in idx: st.add_index(i)
			var bone: String = p.names[b]
			var m := _mesh_with_lods(st.commit_to_arrays(), true)
			m.set_meta("bone", bone)
			var file := "res://assets/characters/frost/%s%s.res" % [id, bone.right(2) if bone.right(2) in [".L", ".R"] else ""]
			print(file, " ", idx.size() / 3, " tris, lods ", m.get_meta("lods").values().map(func(l: PackedInt32Array) -> int: return l.size() / 3), " ", error_string(ResourceSaver.save(m, file, ResourceSaver.FLAG_COMPRESS)))
	quit()
