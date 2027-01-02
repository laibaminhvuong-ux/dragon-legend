# Dev: every transformation of a race as a numbered sheet, under the game's own light (whole body with aura, and the head).
#   godot --path godot -s res://tools_formsheet.gd -- --race=Saiyan --code=S --out=C:/x [--ids=SSJ2,SSJ3] [--per=6]
#   --back=1 adds a row seen from behind; --heads=0.4,1.57 one row of heads per angle; --noaura=1; --names=A|B own labels; --nums=8,10 own numbers
extends "res://tools_gc.gd"

const W := 400
const BODY := 600
const HEAD := 320

func _run() -> void:
	await process_frame
	(load("res://fx/fx_pool.gd") as GDScript).reload()   # with -s it was read before the autoloads it names existed
	var race: String = args.get("race", "Saiyan")
	var forms: Dictionary = root.get_node("Data").forms
	var ids: Array = [""]
	var keys := forms.keys().filter(func(k: String) -> bool:
		return not forms[k].get("legacy", false) and race in forms[k].get("races", [forms[k].race]))
	keys.sort_custom(func(a: String, b: String) -> bool: return int(forms[a].unlockLevel) < int(forms[b].unlockLevel))
	ids.append_array(Array(str(args.ids).split(",")) if args.has("ids") else keys)
	if args.has("nobase"): ids.remove_at(0)
	var per := int(args.get("per", "6"))
	var layer := CanvasLayer.new(); vp.add_child(layer)
	var label := Label.new(); label.position = Vector2(8, 4); label.size = Vector2(W - 16, 60); label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.add_theme_font_size_override("font_size", 22); label.add_theme_constant_override("outline_size", 8); label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)
	var heads: Array = Array(str(args.get("heads", "0.45")).split(",")).map(func(v: String) -> float: return float(v))
	var bodies: Array = [0.45] + ([PI - 0.45] if args.has("back") else [])
	var tall := BODY * bodies.size() + HEAD * heads.size()
	var rows := ceili(ids.size() / float(per))
	var out := Image.create(W * per, tall * rows, false, Image.FORMAT_RGBA8)
	var from := int(args.get("from", "0"))
	for i in ids.size():
		var id: String = ids[i]
		var l := look()
		var f := Fighter.create(l); f.rotation.y = 0.45; stage.add_child(f)
		if id != "": f.set_form(id)
		f.set_aura_shown(not args.has("noaura"))
		for k in 45: f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true})
		var big := 1.0
		big = {"Oozaru": 5.2, "GoldenOozaru": 5.2, "Giant": 3.1, "Orange": 1.25}.get(id, 1.0)
		label.text = "%s%s  %s" % [args.get("code", "S"), str(args.nums).split(",")[i] if args.has("nums") else str(i + from), str(args.names).split("|")[i] if args.has("names") else (str(forms[id].name) if id != "" else "Base")]
		label.visible = true
		vp.size = Vector2i(W, BODY); cam.fov = 24.0
		cam.position = Vector3(0, 1.25 * big, 6.4 * big); cam.look_at(Vector3(0, 1.08 * big, 0))
		for b in bodies.size():
			f.rotation.y = bodies[b]
			for k in 6:
				f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true}); await process_frame
			_put(out, Vector2i(i % per * W, i / per * tall + b * BODY))
			label.visible = false
		label.visible = false
		vp.size = Vector2i(W, HEAD); cam.fov = 14.0
		var head := f.socket("head").origin if f.ape == null else Vector3(0, 1.75 * big, 0)
		cam.position = Vector3(0, head.y + 0.15 * big, 4.2 * big); cam.look_at(Vector3(0, head.y + 0.02, 0))
		for b in heads.size():
			f.rotation.y = heads[b]
			for k in 5: f.update(0.001, {"speed": 0.0, "onGround": true}); await process_frame
			_put(out, Vector2i(i % per * W, i / per * tall + bodies.size() * BODY + b * HEAD))
		f.free()
	out.save_png(str(args.out) + ".png"); print("saved ", ids)
	quit()

func _put(out: Image, at: Vector2i) -> void:
	var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
