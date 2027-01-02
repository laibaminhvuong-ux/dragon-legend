# Dev (task GC, 2026-12-30): renders and measures the Wayfarer hero under the game's own light (ACES, sky ambient, bright sun).
#   godot --path godot -s res://tools_gc.gd -- --mode=turn|face|poses|hair|builds|crowd --out=C:/x.png [--race=Human --hair=Long --tint=7 --female --light=snow|dusk]
extends SceneTree

var args := {}
var vp: SubViewport
var cam: Camera3D
var stage: Node3D
var env: Environment
var sun: DirectionalLight3D

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var eq := a.find("=")
		args[a.substr(2, eq - 2) if eq > 0 else a.substr(2)] = a.substr(eq + 1) if eq > 0 else "1"
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	env = Environment.new()   # the same settings as WorldAtmosphere.build (medium)
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.22, 0.45, 0.82); pm.sky_horizon_color = Color(0.68, 0.8, 0.92)
	pm.ground_horizon_color = pm.sky_horizon_color; pm.ground_bottom_color = Color(0.3, 0.33, 0.3); pm.sky_curve = 0.09
	sky.sky_material = pm
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.04
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	sun = DirectionalLight3D.new(); sun.light_color = Color(1.0, 0.96, 0.9); sun.light_energy = 1.6
	sun.shadow_enabled = true; sun.shadow_blur = 1.5; sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-38, float(args.get("sun", "35")), 0); vp.add_child(sun)
	if args.get("light", "") == "dusk":
		sun.light_energy = 0.5; sun.light_color = Color(1.0, 0.62, 0.4); env.ambient_light_energy = 0.35
	cam = Camera3D.new(); vp.add_child(cam)
	stage = Node3D.new(); vp.add_child(stage)
	var floor := MeshInstance3D.new(); var fm := PlaneMesh.new(); fm.size = Vector2(60, 60); floor.mesh = fm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.62, 0.64, 0.7); mat.roughness = 1.0; floor.material_override = mat
	vp.add_child(floor)
	call_deferred("_run")

func look(extra := {}) -> Dictionary:
	var l: Dictionary = RuleSchema.new().default_look(str(args.get("race", "HalfSaiyan")))
	l.faceSeed = str(args.get("seed", "hero")); l.face = str(args.get("face", "Determined"))
	if args.has("hair"): l.hair = args.hair
	if args.has("haircolor"): l.hairColor = int(args.haircolor)
	if args.has("tint"): l.outfitTint = int(args.tint)
	if args.has("build"): l.build = args.build
	if args.has("outfit"): l.outfit = args.outfit
	if args.has("female"): l.female = true
	l.merge(extra, true)
	return l

func put(l: Dictionary, x: float, yaw: float, a := {}, frames := 40) -> Fighter:
	var f := Fighter.create(l)
	f.position.x = x; f.rotation.y = yaw
	stage.add_child(f)
	for i in frames:
		f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true, "relaxed": true} if a.is_empty() else a)
	return f

## For "poses": --form=<id> --yaw=<rad>.
func _formed(l: Dictionary, x: float, a: Dictionary, frames: int) -> Fighter:
	var f := put(l, x, float(args.get("yaw", "0.8")), {}, 1)
	if args.has("form"): f.set_form(str(args.form)); f.set_aura_shown(false)
	for i in frames: f.update(1.0 / 30.0, a)
	return f

func shot(size: Vector2i, pos: Vector3, at: Vector3, fov: float) -> void:
	vp.size = size; cam.fov = fov; cam.position = pos; cam.look_at(at)
	for i in 8: await process_frame
	vp.get_texture().get_image().save_png(str(args.out))
	print("saved ", args.out)

func sheet(fs: Array, faces: Array, yaws: Array) -> void:
	var c := int(args.get("cell", "400"))
	var out := Image.create(c * fs.size(), c * yaws.size(), false, Image.FORMAT_RGBA8)
	vp.size = Vector2i(c, c); cam.fov = float(args.get("fov", "7.2"))
	for i in fs.size():
		for f: Fighter in fs: f.visible = f == fs[i]
		var f: Fighter = fs[i]
		for j in yaws.size():
			f.rotation.y = yaws[j]
			f.update(0.001, {"speed": 0.0, "onGround": true, "relaxed": true})
			if faces[i] >= 0:
				f.material.set_shader_parameter("face", faces[i])
				if faces[i] == 7: f._set_eyes(0xc83cff)
			f.material.set_shader_parameter("blink", 0.0)
			var h := (f.skeleton.global_transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone("DEF-head"))).origin
			cam.position = h + Vector3(0, 0.09, 3.6); cam.look_at(h + Vector3(0, 0.09, 0))
			for k in 4: await process_frame
			var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
			out.blit_rect(img, Rect2i(0, 0, c, c), Vector2i(i * c, j * c))
	out.save_png(str(args.out)); print("saved ", args.out)

func _run() -> void:
	await process_frame
	if args.has("batch"):   # one Godot run, many pictures: a file with one argument list per line
		for line in FileAccess.get_file_as_string(str(args.batch)).strip_edges().split("\n"):
			args = {}
			for a in line.split(" ", false):
				var eq := a.find("=")
				args[a.substr(2, eq - 2) if eq > 0 else a.substr(2)] = a.substr(eq + 1) if eq > 0 else "1"
			sun.rotation_degrees.y = float(args.get("sun", "35"))
			for c in stage.get_children(): c.free()
			await _shoot()
	else:
		await _shoot()
	quit()

func _shoot() -> void:
	match str(args.get("mode", "turn")):
		"turn":
			for i in 5: put(look(), (i - 2) * 1.0, [0.0, 0.7, PI / 2, PI - 0.6, PI][i])
			await shot(Vector2i(2000, 860), Vector3(0, 1.15, 10.5), Vector3(0, 1.0, 0), 12.6)
		"solo":
			put(look(), 0, float(args.get("yaw", "0.5")))
			var y := float(args.get("y", "1.0")); var d := float(args.get("d", "5"))
			await shot(Vector2i(900, 1000), Vector3(0, y + 0.1, d), Vector3(0, y, 0), float(args.get("fov", "25")))
		"face":
			var k := 0
			for face: String in ["Calm", "Determined", "Fierce", "Smirk"]:
				put(look({"face": face, "female": k == 3 or args.has("female")}), (k - 1.5) * 0.46, [0.0, 0.45, -0.3, 0.2][k]); k += 1
			await shot(Vector2i(2000, 560), Vector3(0, 1.66, 5.0), Vector3(0, 1.66, 0), 6.2)
		"hair":
			var i := 0
			for h: String in ["Short", "Ponytail", "Long"]:
				for yw: float in [0.45, PI - 0.5]:
					put(look({"hair": h, "hairColor": [1, 4, 3][i / 2]}), (i - 2.5) * 0.62, yw); i += 1
			await shot(Vector2i(2000, 620), Vector3(0, 1.62, 6.0), Vector3(0, 1.62, 0), 11.0)
		"poses":
			var ps := [{"speed": 7.0, "onGround": true}, {"speed": 0.0, "onGround": true, "inCombat": true}, {"flying": true, "speed": 14.0, "onGround": false},
				{"charging": true, "onGround": true, "speed": 0.0}, {"speed": 3.0, "onGround": true}]
			var i := 0
			for p: Dictionary in ps:
				var f := _formed(look(), (i - 3) * 1.45, p, 47)
				i += 1
			for kind: String in ["cross", "spin_kick"]:
				var f := _formed(look(), (i - 3) * 1.45, {"speed": 0.0, "onGround": true, "inCombat": true}, 20)
				for n in (5 if kind == "cross" else 7):
					f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true, "inCombat": true, "attackSerial": 9, "attackKind": kind, "finisher": true})
				i += 1
			await shot(Vector2i(2200, 620), Vector3(0, 1.3, 12.0), Vector3(0, 1.05, 0), 13.5)
		"back":   # the gameplay view: from behind and above, plus running
			var f := put(look(), 0, PI, {"speed": float(args.get("speed", "0")), "onGround": true}, 47)
			await shot(Vector2i(1200, 900), Vector3(0, 2.1, 3.4), Vector3(0, 1.25, 0), 50)
		"form":
			var i := 0
			for id: String in ["", str(args.get("form", "SSJ")), "", str(args.get("form", "SSJ"))]:
				var f := put(look({"hair": "Short" if i < 2 else "Long"}), (i - 1.5) * 1.2, 0.4)
				if id != "": f.set_form(id)
				for n in 10: f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true})
				i += 1
			await shot(Vector2i(1800, 860), Vector3(0, 1.2, 9.0), Vector3(0, 1.0, 0), 14.5)
		"builds":
			var i := 0
			for l: Dictionary in [{"build": "Slim"}, {"build": "Average", "race": "Human"}, {"build": "Muscular"}, {"build": "Tall"}, {"build": "Short"}, {"race": "Majin"}, {"race": "FrostDemon"}, {"race": "Namekian"}, {"female": true}, {"female": true, "build": "Muscular"}]:
				var d := RuleSchema.new().default_look(str(l.get("race", "HalfSaiyan"))); d.merge(l, true)
				put(look(d), (i - 4.5) * 1.05, 0.5 if not args.has("yaw") else float(args.yaw)); i += 1
			await shot(Vector2i(2400, 620), Vector3(0, 1.15, 16.0), Vector3(0, 0.98, 0), 9.6)
		"power":   # powered up, shouting, low camera
			var f := put(look(), 0, float(args.get("yaw", "0.35")), {"charging": true, "speed": 0.0, "onGround": true}, int(args.get("frames", "50")))
			if args.has("form"): f.set_form(str(args.form))
			for n in 24: f.update(1.0 / 30.0, {"charging": true, "speed": 0.0, "onGround": true}); await process_frame
			await shot(Vector2i(1200, 1200), Vector3(0, float(args.get("y", "0.55")), 5.4), Vector3(0, 1.22, 0), 28.0)
		"sheet":   # 6 expressions x front / three-quarter / side
			var f := put(look(), 0, 0)
			await sheet([f, f, f, f, f, f], [0, 3, 6, 5, 2, 7], [0.0, 0.6, PI / 2])
		"npcs":
			var fs: Array = []; var no: Array = []
			for id: String in str(args.ids).split(","):
				fs.append(put(Fighter.Tables().characters[id].look.merged({"faceSeed": id}), 0, 0)); no.append(-1)
			await sheet(fs, no, [0.0, 0.6])
		"ape":   # the Great Ape: turn, or --clips=walk:0.3,swipe:0.42 at a yaw; --golden, --y/--d/--fov frame it
			var cs := str(args.get("clips", "idle:0,idle:0,idle:0,idle:0")).split(",")
			for i in cs.size():
				var g := GreatApe.create(args.has("golden")); stage.add_child(g); g.position.x = (i - (cs.size() - 1) * 0.5) * float(args.get("gap", "3.2"))
				g.rotation.y = float(args.yaw) if args.has("yaw") else [0.0, 0.7, PI / 2, PI - 0.5][i % 4]
				g.play(cs[i].get_slice(":", 0), 0.0); g.player.seek(float(cs[i].get_slice(":", 1)), true)
			var y := float(args.get("y", "1.6"))
			await shot(Vector2i(500 * cs.size(), 620) if cs.size() > 1 else Vector2i(1000, 1000), Vector3(0, y + 0.2, 16.0), Vector3(0, y, 0), float(args.get("fov", "14.5")))
		"crowd":   # 20 Wayfarers updating every frame: fps, GPU ms, triangles, video memory
			vp.size = Vector2i(1600, 900)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
			RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
			var fs: Array[Fighter] = []
			var races := ["Saiyan", "HalfSaiyan", "Human"]
			var t := Time.get_ticks_msec()
			var n := int(args.get("n", "20"))
			for i in n:
				var l: Dictionary = RuleSchema.new().default_look(races[i % 3]); l.faceSeed = "c%d" % i; l.outfitTint = 1 + i % 10
				l.hair = ["Short", "Ponytail", "Long"][i % 3] if races[i % 3] != "Saiyan" else "Ponytail"
				var f := Fighter.create(l); f.position = Vector3((i % 5 - 2) * 1.3, 0, -int(i / 5) * 2.2); f.rotation.y = i * 0.7
				stage.add_child(f); fs.append(f)
			print("built %d fighters in %d ms" % [n, Time.get_ticks_msec() - t])
			cam.fov = 55; cam.position = Vector3(0, 2.6, 6.0); cam.look_at(Vector3(0, 0.8, -2.5))
			for k in 60:
				for f in fs: f.update(1.0 / 60.0, {"speed": 0.0, "onGround": true})
				await process_frame
			var t0 := Time.get_ticks_usec(); var frames := 0; var gpu := 0.0; var cpu := 0.0
			while Time.get_ticks_usec() - t0 < 6000000:
				for f in fs: f.update(1.0 / 60.0, {"speed": 0.0, "onGround": true})
				await process_frame; frames += 1
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid())
			var ri := func(k: int) -> int: return vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, k)
			var rs := func(k: int) -> int: return vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, k)
			print("CROWD n=%d fps=%.1f gpu=%.2fms cpu=%.2fms tris=%dk+%dk shadow draws=%d+%d vram=%.1fMB tex=%.1fMB buf=%.1fMB" % [n, frames / 6.0, gpu / frames, cpu / frames,
				ri.call(Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, rs.call(Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, ri.call(Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), rs.call(Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6])
			vp.get_texture().get_image().save_png(str(args.out))
