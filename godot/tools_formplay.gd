# Dev: a player form in the running game, through the real play camera in daylight: standing, running, flying, fighting.
#   godot --path godot -s res://tools_formplay.gd -- --play=8 --zone=earth_plains --noui=1 --forms=1 --forms_shown=SSJ2,SSJ3
#     --race=Saiyan [--female=1 --hair=Long --outfit=RidgeGi --build=Muscular --tint=7] [--w=960 --h=540] --out=C:/path
# One picture per form: <out>_<form>.png. Uses save slot 8 of the dev profile only (set APPDATA to a folder of your own).
extends "res://fx/fx_bench.gd"

var shots: Array[Image] = []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var eq := a.find("=")
		if a.begins_with("--") and eq > 0: args[a.substr(2, eq - 2)] = a.substr(eq + 1)
	var store: Node = root.get_node("SaveStore")
	var l: Dictionary = RuleSchema.new().default_look(str(args.get("race", "Saiyan")))
	for k: String in ["hair", "outfit", "build"]:
		if args.has(k): l[k] = args[k]
	if args.has("tint"): l.outfitTint = int(args.tint)
	if args.has("female"): l.female = true
	if store.load_slot(8) is Dictionary: store.delete_slot(8)
	store.create_slot(8, l)
	super()

func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	if args.has("crop"):   # the middle of the screen, where the fighter is
		var k := float(args.crop)
		var s := Vector2i(img.get_size() * k)
		img = img.get_region(Rect2i(Vector2i((img.get_width() - s.x) / 2, int((img.get_height() - s.y) * 0.55)), s))
	img.resize(int(args.get("w", 960)), int(args.get("h", 540)), Image.INTERPOLATE_LANCZOS)
	shots.append(img)

func _run() -> void:
	while main.get("play") == null or main.get("play_ui") == null: await process_frame
	play = main.play
	for l: Node in root.find_children("*", "Label3D", true, false): (l as Label3D).layers = 1 << 20
	await wait(2.5)
	root.get_node("Settings")._values.cameraZoom = float(args.get("zoom", 1.0))
	var p: Dictionary = play.game.player
	var home: Vector3 = p.pos
	for id: String in str(args.forms_shown).split(","):
		shots.clear()
		_hold.clear()
		play.frozen_by.clear()   # an event notice that --noui=1 hides would hold the rules
		p.pos = home; play.prev_pos = home; p.flying = false
		p.ki = p.maxKi; p.form = id
		await wait(1.2)
		await _shot()
		var yaw: float = play.follow.yaw
		play.forced = {"move_x": sin(yaw), "move_z": cos(yaw)}
		await wait(1.1); await _shot(); await wait(0.23); await _shot()
		play.forced = {"move_x": sin(yaw + 1.1), "move_z": cos(yaw + 1.1)}
		await wait(0.5); await _shot()
		play.forced = {}
		p.flying = true; p.onGround = false; p.pos.y += 5.0; play.prev_pos = p.pos; await wait(0.4)
		play.forced = {"move_x": sin(yaw + 0.5), "move_z": cos(yaw + 0.5)}
		await wait(1.0); await _shot()
		play.forced = {"move_x": sin(yaw - 1.2), "move_z": cos(yaw - 1.2)}
		await wait(0.7); await _shot()
		play.forced = {}
		p.flying = false; await wait(1.6)
		_crowd(2); p.form = id
		await _tap("lock_on"); await wait(0.5)
		for i in 9:
			p.ki = p.maxKi
			await _tap("melee"); await wait(0.13)
			if i % 3 == 1: await _shot()
		play.forced = {"charge": true}; await wait(0.8); play.forced = {}
		await wait(0.3); await _shot()
		await _tap("lock_on")
		var w: int = shots[0].get_width(); var h: int = shots[0].get_height()
		var cols := 3
		var out := Image.create(w * cols, h * ceili(shots.size() / float(cols)), false, Image.FORMAT_RGB8)
		for i in shots.size(): out.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
		out.save_png("%s_%s.png" % [args.out, id]); print("saved ", id, " form now ", p.form, " shots ", shots.size())
	quit(0)
