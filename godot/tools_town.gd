extends SceneTree
# Dev tool: one town from several fixed cameras in one run (before/after pairs, fps, draws, triangles).
#   godot --path godot -s res://tools_town.gd -- --zone=amber_city --kit=0|1 --out=C:/Users/Public/gfx/gb1/x [--quality=high] [--cams=x,y,z,tx,ty,tz;...] [--b=<kind>:<nth>]
# y values are heights above the ground there. --b adds a close-up of the nth building of a kind, seen from its front. --shots=0: only numbers.
var args := {"zone": "amber_city", "kit": "1", "out": "", "quality": "high", "cams": "", "b": "", "shots": "1", "webp": "0"}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	if args.kit == "0" and ResourceLoader.exists("res://world/town_kit.gd"):
		load("res://world/town_kit.gd").set("force_missing", true)
	_run()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var world: Node3D = load("res://world/world_view.gd").build(args.zone, args.quality)
	root.add_child(world)
	var zone: RefCounted = world.get_meta("zone")
	var l: Dictionary = {}
	var home := Vector2.ZERO   # on a planet: the town of the --zone area
	if "regions" in zone:
		home = Vector2(float(zone.regions[args.zone].x), float(zone.regions[args.zone].z))
	for x: Dictionary in zone.landmarks:
		if str(x.type) == "town" and (l.is_empty() or Vector2(x.x, x.z).distance_to(home) < Vector2(l.x, l.z).distance_to(home)):
			l = x
	var c0 := Vector3(float(l.x), 0, float(l.z))
	var at := func(x: float, y: float, z: float) -> Vector3: return c0 + Vector3(x, zone.height_at(c0.x + x, c0.z + z) + y, z)
	var cams: Array = []
	for s in String(args.cams).split(";", false):
		var n := s.split_floats(",")
		cams.append([at.call(n[0], n[1], n[2]), at.call(n[3], n[4], n[5])])
	for s in String(args.b).split(";", false):   # kind:nth[:side angle[:distance]]
		var q := s.split(":"); var k := 0
		for b: Dictionary in RuleTown.layout(l).buildings:
			if str(b.kind) == q[0]:
				if k == int(q[1]):
					var a := float(b.rot) + (deg_to_rad(float(q[2])) if q.size() > 2 else 0.45)
					var far := float(b.w) * 0.5 + (float(q[3]) if q.size() > 3 else maxf(9.0, float(b.h) * 0.9))
					var p := Vector3(float(b.x), 0, float(b.z)) + Vector3(sin(a), 0, cos(a)) * far
					cams.append([at.call(p.x, 2.6, p.z), at.call(float(b.x), minf(float(b.h) * 0.55, 14.0), float(b.z))])
				k += 1
	var cam := Camera3D.new()
	cam.fov = 70; cam.far = 4000
	root.add_child(cam); cam.make_current()
	var grass: Node = world.get_meta("grass") if world.has_meta("grass") else null
	for i in cams.size():
		cam.global_position = cams[i][0]; cam.look_at(cams[i][1])
		if world.has_meta("stream"):
			(world.get_meta("stream") as TerrainStream).target = cam
		if grass != null:
			grass.target = cam; grass.update_around(cam.global_position)
		if world.has_meta("towns"):
			(world.get_meta("towns") as TownStream).update_around(cam.global_position)
		await create_timer(3.0 if i == 0 else 1.0).timeout
		var f0 := Engine.get_frames_drawn(); var t0 := Time.get_ticks_usec()
		var gpu := INF; var cpu := INF   # the best frame's render times: steadier than fps while the PC does other work
		while Time.get_ticks_usec() - t0 < 2000000:
			await process_frame
			gpu = minf(gpu, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			cpu = minf(cpu, RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		var fps := (Engine.get_frames_drawn() - f0) / ((Time.get_ticks_usec() - t0) / 1e6)
		print("TOWN %s kit=%s %s cam %d: %.1f fps (best frame gpu %.1f ms, cpu %.1f ms), %d draws, %dk tris" % [args.zone, args.kit, args.quality, i, fps, gpu, cpu,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		if args.shots == "1" and args.out != "":
			root.get_texture().get_image().save_png("%s_%d.png" % [args.out, i])
	quit()
