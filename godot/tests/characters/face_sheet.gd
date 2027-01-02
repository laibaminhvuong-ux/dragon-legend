# Run with a renderer, -s res://tests/characters/face_sheet.gd -- --out=C:/Users/Public/forms/new/faces_ --phase=after
# Options include --play for run/jab, --expressions for expressions and rerolls, --group=Fat and --sex=female.
extends "res://tools_gc.gd"

const GROUPS := {
	"control": ["Human", "Saiyan", "HalfSaiyan"],
	"Namekian": ["", "NamekFusion", "Giant", "Orange"],
	"FrostDemon": ["", "SecondForm", "ThirdForm", "FinalForm", "FullPower", "Golden", "Black"],
	"Slim": ["", "SuperMajin", "KidForm", "PureMajin"],
	"Fat": ["", "SuperMajin", "KidForm", "PureMajin"],
}
const CELL := 384
var title: Label

func _run() -> void:
	await process_frame
	(load("res://fx/fx_pool.gd") as GDScript).reload()
	var layer := CanvasLayer.new()
	vp.add_child(layer)
	title = Label.new()
	title.position = Vector2(10, 4)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color("212333"))
	layer.add_child(title)
	vp.size = Vector2i(CELL, CELL)
	await _pages()
	quit()

func _pages() -> void:
	for sex: String in ["male", "female"]:
		if args.has("sex") and args.sex != sex: continue
		for group: String in GROUPS:
			if args.has("group") and args.group != group: continue
			await _page(group, sex)

func _page(group: String, sex: String) -> void:
	var ids: Array = GROUPS[group]
	var poses := ["Front", "Turn"] if not args.has("expressions") else ["Determined", "Hurt", "Blink", "Talk", "Reroll"]
	if args.has("play"): poses = ["Run", "Jab"]
	var out := Image.create(CELL * ids.size(), CELL * poses.size(), false, Image.FORMAT_RGBA8)
	for i in ids.size():
		var race: String = ids[i] if group == "control" else ("Majin" if group in ["Slim", "Fat"] else group)
		var id: String = "" if group == "control" else ids[i]
		var l := RuleSchema.new().default_look(race)
		l.merge({"faceSeed": "face:1234", "female": sex == "female", "face": "Calm"}, true)
		if race == "Majin": l.majinBody = group
		for j in poses.size():
			var pose: String = poses[j]
			if pose == "Reroll": l.faceSeed = "face:72"
			seed(42)
			var f := Fighter.create(l)
			stage.add_child(f)
			if id != "": f.set_form(id)
			f.set_aura_shown(false)
			f.rotation.y = 0.86 if pose == "Turn" else 0.0
			for k in 40: f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true, "relaxed": true})
			f._blink_in = 99.0
			f._blink_left = 0.1 if pose == "Blink" else 0.0
			f._t = 0.12
			var a := {"onGround": true, "relaxed": true, "hurt": pose == "Hurt", "talking": pose == "Talk"}
			if pose == "Determined": a.face = 3
			if args.has("play"):
				a = {"onGround": true, "speed": 7.0} if pose == "Run" else {"onGround": true, "attackKind": "jab", "attackSerial": 1}
				for k in 8: f.update(1.0 / 60.0, a)
			f.update(0.001, a)
			for k in 3: await process_frame
			var bone := f.skeleton.find_bone("DEF-head")
			var h := f.skeleton.global_transform * f.skeleton.get_bone_global_pose(bone) * f.skeleton.get_bone_global_rest(bone).affine_inverse()
			var size := h.basis.get_scale().length() / sqrt(3.0) * float(f.sculpt.get("head_h", 1.0))
			var at: Vector3 = h * (f.hero.head * Vector3(0, 1.694, 0.04) + Vector3.UP * float(f.sculpt.get("leg_len", 0.0)))
			if args.has("play"): at -= Vector3.UP * 0.49 * size
			cam.position = at + Vector3.BACK * (3.6 * size)
			cam.look_at(at)
			cam.fov = float(args.get("fov", "32.0" if args.has("play") else "7.2"))
			title.text = "%s   /   %s" % [ids[i] if ids[i] != "" else group + " base", pose]
			for k in 5: await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			out.blit_rect(img, Rect2i(Vector2i.ZERO, vp.size), Vector2i(i, j) * CELL)
			f.free()
	var path := "%s%s_%s_%s.png" % [args.out, args.phase, sex, group]
	if out.save_png(path) != OK: quit(1)
	print("saved ", path)
