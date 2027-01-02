# Dev: the Frost player's bodies under the game's own light: front, back and head of every form, or one look over --builds / --outfits.
#   godot --path godot -s res://tools_frostsheet.gd -- --race=FrostDemon --out=C:/x [--ids=,SecondForm] [--builds] [--skin=1]
#     [--outfit=RidgeGi --build=Muscular --female --tint=3]
extends "res://tools_gc.gd"

func _run() -> void:
	await process_frame
	(load("res://fx/fx_pool.gd") as GDScript).reload()   # with -s it was read before the autoloads it names existed
	var ids := Array(str(args.get("ids", ",SecondForm,ThirdForm,FinalForm,FullPower,Golden,Black")).split(","))
	var cells: Array = ids.map(func(id: String) -> Array: return [id, {}])
	if args.has("builds"):
		cells = []
		for female: bool in [false, true]:
			for b: String in ["Slim", "Average", "Muscular", "Tall", "Short"]:
				for id: String in ids: cells.append([id, {"build": b, "female": female}])
	if args.has("outfits"):
		cells = []
		for o: String in ["Wayfarer", "VanguardSuit", "TurtleGi", "SaiyanArmor", "FrostArmor", "WeightedGi", "AngelRobe", "FestiveGi", "WinterCloak", "RibbonVest", "SnowflakeRobe"]:
			for id: String in ids: cells.append([id, {"outfit": o}])
	var views := [[0.45, 0], [PI - 0.5, 0], [0.35, 1], [2.3, 1]] if not args.has("builds") else [[0.45, 0]]
	var per := int(args.get("per", str(cells.size())))
	var w := int(args.get("w", "360")); var h := int(w * 1.5)
	var block := 0
	for v: Array in views: block += w if v[1] else h
	var out := Image.create(w * per, block * ceili(cells.size() / float(per)), false, Image.FORMAT_RGBA8)
	var layer := CanvasLayer.new(); vp.add_child(layer)
	var label := Label.new(); label.position = Vector2(8, 4)
	label.add_theme_font_size_override("font_size", 20); label.add_theme_constant_override("outline_size", 8); label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)
	var poses := {"run": {"speed": 7.0, "onGround": true}, "fight": {"speed": 0.0, "onGround": true, "inCombat": true}, "fly": {"flying": true, "speed": 14.0, "onGround": false}, "charge": {"charging": true, "onGround": true, "speed": 0.0}}
	var pose: Dictionary = poses.get(str(args.get("pose", "")), {"speed": 0.0, "onGround": true})
	for i in cells.size():
		var l := look(cells[i][1]); l.erase("faceSeed"); l.skin = int(args.get("skin", "1"))
		var f := Fighter.create(l); stage.add_child(f)
		f.set_aura_shown(args.has("aura"))
		if cells[i][0] != "": f.set_form(cells[i][0])
		for k in 45: f.update(1.0 / 30.0, pose)
		var y := block * (i / per)
		for v: Array in views:
			f.rotation.y = v[0]
			label.text = (str(root.get_node("Data").forms[cells[i][0]].name) if cells[i][0] != "" else "Base") + (" %s %s" % [l.build, "F" if l.get("female", false) else "M"] if args.has("builds") else (" " + str(l.outfit) if args.has("outfits") else ""))
			label.visible = v[1] == 0 and v == views[0]
			var at := f.socket("head").origin
			vp.size = Vector2i(w, w if v[1] else h); cam.fov = 13.0 if v[1] else 30.0
			cam.position = Vector3(at.x, at.y + 0.3, at.z + 4.2) if v[1] else Vector3(0, 1.6, 6.4); cam.look_at(at + Vector3(0, 0.05, 0) if v[1] else Vector3(0, 1.3, 0))
			for k in 5:
				f.update(0.001, pose); await process_frame
			var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
			out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % per * w, y)); y += img.get_height()
		f.free()
	out.save_png(str(args.out) + ".png"); print("saved ", args.out)
	quit()
