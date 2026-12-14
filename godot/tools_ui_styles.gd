extends Control
# Dev (TASK U phase 1): one full mock frame of the play UI in a candidate UiStyle, over a real game screenshot.
# godot --path godot res://tools_ui_styles.tscn -- --style=1|2|3 [--bg=C:/Users/Public/ui_styles/bg.jpg] [--shot=C:/x.png]
# Background: a --noui main.tscn shot (Amber City); without one a flat sky colour is used.

var s: UiStyle

func _ready() -> void:
	var args := {"style": "1", "bg": "C:/Users/Public/ui_styles/bg.jpg", "shot": ""}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	s = UiStyle.make(int(args.style) - 1)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = s.theme()
	_background(str(args.bg))
	_player_hud()
	_boss_bar()
	_toast("Level up! You reached level 2001")
	_quest_card()
	_transfer_menu()
	_key_strip()
	var tag := _label("Style %s: %s" % [args.style, s.title], "Muted")
	tag.position = Vector2(24, 862)
	tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	tag.add_theme_constant_override("outline_size", 4)
	if args.shot != "":
		for i in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(str(args.shot))
		get_tree().quit()

func _background(path: String) -> void:
	var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if img == null:
		var sky := ColorRect.new(); sky.color = Color(0.55, 0.7, 0.9); sky.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(sky)
	else:
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(tr)
	# low-HP state: the screen edge warms to the danger colour
	var g := Gradient.new()
	g.set_color(0, Color(s.c.hp_low, 0.0)); g.set_color(1, Color(s.c.hp_low, 0.32))
	g.set_offset(0, 0.62)
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256; gt.height = 144
	var v := TextureRect.new(); v.texture = gt; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

func _label(text: String, variation := "", parent: Node = self) -> Label:
	var l := Label.new(); l.text = text
	if variation != "": l.theme_type_variation = variation
	parent.add_child(l)
	return l

func _panel(kind: String, pos: Vector2, min_size := Vector2.ZERO, parent: Node = self) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s.panel(kind))
	p.material = s.panel_material(kind)
	p.position = pos
	p.custom_minimum_size = min_size
	parent.add_child(p)
	return p

## A Control that draws with the style (bars, portrait, arrow).
func _paint(size: Vector2, fn: Callable, parent: Node) -> Control:
	var ctl := Control.new()
	ctl.custom_minimum_size = size
	ctl.draw.connect(func() -> void: fn.call(ctl, Rect2(Vector2.ZERO, ctl.size)))
	parent.add_child(ctl)
	return ctl

func _vbox(parent: Node, sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); parent.add_child(v); return v

func _hbox(parent: Node, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); parent.add_child(h); return h

func _player_hud() -> void:
	var p := _panel("hud", Vector2(22, 20), Vector2(450, 0))
	var row := _hbox(p, 16)
	_paint(Vector2(92, 100), func(ci: Control, r: Rect2) -> void: s.draw_portrait(ci, r, s.c.accent2 if s.id != "sky_scroll" else s.c.ki, "Lv 2000"), row)
	var v := _vbox(row, 5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := _hbox(v, 10)
	_label("Kairo", "HeaderMedium", head)
	var form := _label("Base form", "Muted", head)
	form.size_flags_vertical = Control.SIZE_SHRINK_END
	var hp := _paint(Vector2(310, 24), func(ci: Control, r: Rect2) -> void: s.draw_bar(ci, r, 0.27, 0.41, "hp", true), v)
	var hpt := _label("2,725 / 10,095", "", hp)
	hpt.set_anchors_preset(Control.PRESET_FULL_RECT); hpt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hpt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; hpt.offset_right = -14
	hpt.add_theme_font_size_override("font_size", s.size_small)
	hpt.add_theme_color_override("font_color", s.c.text)
	_paint(Vector2(310, 14), func(ci: Control, r: Rect2) -> void: s.draw_cells(ci, r, 3.6, s.ki_cells), v)
	var meta := _hbox(v, 14)
	_label("Ki 3.6 / 5", "Muted", meta)
	_label("Power 110,137", "Muted", meta)

func _boss_bar() -> void:
	var p := _panel("boss", Vector2(500, 18), Vector2(600, 0))
	var v := _vbox(p, 4)
	var h := _hbox(v)
	var n := _label("Gyran", "HeaderMedium", h)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label("Phase 2 of 3", "Muted", h)
	_paint(Vector2(560, 18), func(ci: Control, r: Rect2) -> void: s.draw_bar(ci, r, 0.58, 0.64, "boss", false, [0.333, 0.667]), v)

func _toast(text: String) -> void:
	var p := _panel("toast", Vector2.ZERO)
	_label(text, "", p)
	await get_tree().process_frame
	p.position = Vector2(800 - p.size.x * 0.5, 122)

func _quest_card() -> void:
	var p := _panel("card", Vector2(1196, 20), Vector2(382, 0))
	var v := _vbox(p, 4)
	_label("Origins II", "Muted", v)
	_label("The 21st World Tournament", "HeaderMedium", v)
	var step := _label("Win the quarterfinal against Gyran", "", v)
	step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h := _hbox(v, 10)
	_paint(Vector2(26, 28), func(ci: Control, r: Rect2) -> void: s.draw_arrow(ci, r.get_center(), 0.7, 11.0), h)
	var where := _label("Tournament Island, 812 m", "Muted", h)
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _transfer_menu() -> void:
	var p := _panel("menu", Vector2(560, 232), Vector2(480, 0))
	var v := _vbox(p, 7)
	_label("Instant Transfer", "HeaderLarge", v)
	_label("I or Enter to go, star to pin, Esc to close", "Muted", v)
	_label("Next objective", "Muted", v).add_theme_color_override("font_color", s.c.accent)
	_row(v, "Tournament Island: the quarterfinal", "primary")
	_label("Favourites", "Muted", v).add_theme_color_override("font_color", s.c.accent)
	_row(v, "Adventurers' Guild", "", true)
	_label("Places", "Muted", v).add_theme_color_override("font_color", s.c.accent)
	_row(v, "Amber City plaza")
	_row(v, "West Capital", "hover")
	_row(v, "Harbor Town")
	_row(v, "Snowpeak Village, needs Lv. 30", "disabled")

func _row(parent: Node, text: String, state := "", fav := false) -> void:
	var h := _hbox(parent, 6)
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match state:
		"primary": b.theme_type_variation = "PrimaryButton"
		"hover": b.add_theme_stylebox_override("normal", s.panel("row_hover"))   # the mouse is over this one
		"disabled": b.disabled = true
	h.add_child(b)
	var star := Button.new()
	star.text = "★" if fav else "☆"
	star.add_theme_color_override("font_color", s.c.accent if fav else s.c.muted)
	star.custom_minimum_size = Vector2(44, 0)
	h.add_child(star)

func _key_strip() -> void:
	var p := _panel("strip", Vector2.ZERO)
	var h := _hbox(p, 18)
	for pair: Array in [["LMB", "Melee"], ["E", "Ki blast"], ["R", "Energy Wave"], ["Tab", "Lock on"], ["F", "Flight"], ["I", "Transfer"], ["M", "Menu"]]:
		var g := _hbox(h, 7)
		var cap := PanelContainer.new()
		cap.add_theme_stylebox_override("panel", s.panel("key"))
		g.add_child(cap)
		var k := _label(pair[0], "", cap)
		k.add_theme_font_override("font", s.font_title)
		k.add_theme_font_size_override("font_size", s.size_small)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.custom_minimum_size = Vector2(30, 0)
		var a := _label(pair[1], "", g)
		a.add_theme_font_size_override("font_size", s.size_small)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	await get_tree().process_frame
	p.position = Vector2(800 - p.size.x * 0.5, 838)
