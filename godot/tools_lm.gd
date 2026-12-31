# Dev (task GB2): contact sheet of landmarks under the game's own sky and light, on flat ground, with a 1.8 m post for scale.
#   godot --path godot -s res://tools_lm.gd -- --types=kamecottage,firekeep|all --out=C:/x.png [--old=1] [--yaw=0.7] [--pitch=0.3] [--zoom=1] [--w=640 --h=400 --cols=3] [--zone=earth_plains] [--y=0.0]
extends SceneTree

class Flat extends RefCounted:
	var def: Variant = null
	func height_at(_x: float, _z: float) -> float: return 0.0
	func normal_at(_x: float, _z: float) -> Vector3: return Vector3.UP

var args := {"types": "all", "out": "user://lm.png", "yaw": "0.7", "pitch": "0.28", "zoom": "1.7", "sun": "35", "w": "640", "h": "400", "cols": "3", "zone": "earth_plains", "y": "0", "q": "medium"}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="): args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	LandmarkKit.force_missing = args.has("old")
	call_deferred("_run")

func _run() -> void:
	var types: Array = Array(str(args.types).split(","))
	if args.types == "all":
		types = WorldLandmarks.BUILDERS.duplicate()
		for gr: Variant in WorldLandmarks._groups():
			if gr != LandmarksXmas: types.append_array(gr.TYPES)
		types.erase("town")
	var w := int(args.w); var h := int(args.h); var cols := mini(int(args.cols), types.size())
	var vp := SubViewport.new(); vp.size = Vector2i(w, h); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(WorldAtmosphere.build(RuleZone.new(str(args.zone)), str(args.q)))
	(vp.find_child("Sun", true, false) as Node3D).rotation_degrees = Vector3(-38, float(args.sun), 0)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.36, 0.50, 0.24); gm.roughness = 1.0; ground.material_override = gm; ground.position.y = -0.02
	vp.add_child(ground)
	var post := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.3; cm.height = 1.8; post.mesh = cm
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.9, 0.2, 0.1); post.material_override = rm; vp.add_child(post)
	var cam := Camera3D.new(); cam.far = 5000; cam.fov = 50; vp.add_child(cam); cam.make_current()
	var sheet := Image.create(w * cols, h * ceili(float(types.size()) / cols), false, Image.FORMAT_RGB8)
	for i in types.size():
		var t := str(types[i])
		var l := {"type": t, "x": 0.0, "z": 0.0, "base": 0.0, "flatten": 1, "alt": 40.0, "radius": 34.0, "top": "dome", "style": "home"}
		if t not in ["kaiorb", "kaiplanet"]: l.erase("radius")
		var g := WorldLandmarks.build_one(Flat.new(), l)
		vp.add_child(g)
		var bb := AABB(); var tris := 0; var draws := 0
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if m.visibility_range_begin > 0.0: continue
			var b := MeshMerge._relative(m, g) * m.get_aabb()
			bb = b if draws == 0 else bb.merge(b); draws += 1
			tris += m.mesh.get_faces().size() / 3
		bb.position += g.position
		if bb.size.y > 150.0: bb = AABB(Vector3(-40, 0 if args.y == "0" else bb.end.y - 50, -40), Vector3(80, 55, 80))   # a tall shaft: its foot or (--y=1) its top
		var c := bb.get_center(); var r := bb.size.length() * 0.5
		var dir := Vector3(sin(float(args.yaw)) * cos(float(args.pitch)), sin(float(args.pitch)), cos(float(args.yaw)) * cos(float(args.pitch)))
		var pos := c + dir * r * 2.1 / float(args.zoom)
		pos.y = maxf(pos.y, 1.6)
		cam.look_at_from_position(pos, c)
		post.position = Vector3(minf(bb.end.x, 60.0) * 0.6 + 1.0, 0.9, bb.end.z + 1.5)
		for f in 12: await process_frame
		RenderingServer.force_draw()
		var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
		print("%d %s draws %d tris %d size %s" % [i, t, draws, tris, bb.size])
		g.free()
	sheet.save_png(str(args.out))
	quit()
