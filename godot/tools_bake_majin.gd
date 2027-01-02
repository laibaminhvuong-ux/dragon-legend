# Dev: Blender's majin.json (tools/blender/char_majin.py) -> assets/characters/majin/<piece>.res, with LODs. Run headless:
#   godot --headless --path godot -s res://tools_bake_majin.gd -- --in=<work>
extends SceneTree

func _initialize() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].trim_prefix("--in=") + "/majin.json"))
	DirAccess.make_dir_recursive_absolute("res://assets/characters/majin")
	for id: String in d:
		for side: int in ([1, -1] if id.begins_with("arm_") else [1]):   # the right arm's piece is the left one mirrored
			var p: Dictionary = d[id]
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in (p.v as Array).size() / 3:
				st.set_normal(Vector3(p.n[v * 3] * side, p.n[v * 3 + 1], p.n[v * 3 + 2]))
				st.set_color(Color(p.c[v * 4], p.c[v * 4 + 1], p.c[v * 4 + 2]))
				st.add_vertex(Vector3(p.v[v * 3] * side, p.v[v * 3 + 1], p.v[v * 3 + 2]))
			for t in range(0, (p.tri as Array).size(), 3):
				for k: int in ([0, 1, 2] if side > 0 else [0, 2, 1]): st.add_index(int(p.tri[t + k]))
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); im.generate_lods(60.0, 60.0, [])
			var file := "res://assets/characters/majin/%s%s.res" % [id, "" if side > 0 else "_r"]
			print(file, " ", (p.tri as Array).size() / 3, " tris, ", im.get_surface_lod_count(0), " LODs, ", error_string(ResourceSaver.save(im.get_mesh(), file, ResourceSaver.FLAG_COMPRESS)))
	quit()
