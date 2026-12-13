extends Node
# Dev: screenshot the character creator for one race. godot --path godot res://tools_creator_shot.tscn -- --race=Human --shot=C:/x.png
func _ready() -> void:
	var args := {"race": "Human", "shot": ""}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="): args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var ui := CanvasLayer.new(); add_child(ui)
	var c := Creator.new(self, 9)   # slot 9 is never written: the shot quits before Create
	ui.add_child(c)
	c.look = c._fix(RuleSchema.new().default_look(str(args.race)))
	c._draw()
	for i in 10: await get_tree().process_frame
	if args.has("scroll"):
		for sc in c.find_children("*", "ScrollContainer", true, false): (sc as ScrollContainer).scroll_vertical = 100000
	for i in 20: await get_tree().process_frame
	if args.shot != "":
		get_viewport().get_texture().get_image().save_png(args.shot)
	get_tree().quit()
func go_menu() -> void: pass
