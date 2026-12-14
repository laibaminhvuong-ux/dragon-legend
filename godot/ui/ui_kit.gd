class_name UiKit
extends RefCounted
# Shared UI look and small builders (panels, buttons, bars, keycaps, UI sounds) and the player's own key names
# for prompts.

# The look comes from the player's UiStyle (Settings "uiStyle": Arena Edge, Sky Scroll or Neon Ki). Every screen holds
# the one shared Theme below; apply_style() refills it and re-applies the style to panels/colours tagged with
# style_panel()/tint(), so open UI restyles at once.

static var _style: UiStyle
static var _theme: Theme
## The active look (built from Settings on first use).
static var style: UiStyle:
	get:
		if _style == null:
			_style = UiStyle.make(int(Settings.get_value("uiStyle")) - 1)
		return _style
static var ACCENT: Color:
	get: return style.c.accent
static var TEXT: Color:
	get: return style.c.text
static var MUTED: Color:
	get: return style.c.muted

## Loads the data tables if the Data autoload hasn't yet (headless tools/tests start before it).
static func ensure_data() -> void:
	if Data.races.is_empty():
		Data.load_dir("res://data")

static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_fill_theme()
	return _theme

static func _fill_theme() -> void:
	var src := style.theme()
	_theme.clear()
	_theme.merge_with(src)
	_theme.default_font = src.default_font
	_theme.default_font_size = src.default_font_size

## Switches the look (1-based Settings value) and restyles everything already on screen.
static func apply_style(n: int) -> void:
	var next := UiStyle.make(clampi(n, 1, UiStyle.count()) - 1)
	if _style != null and _style.id == next.id:
		return
	_style = next
	if _theme != null:
		_fill_theme()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		restyle(tree.root)

## Re-applies the current style below `n`: tagged panels and colours, and a redraw for custom-drawn controls.
static func restyle(n: Node) -> void:
	if n.has_meta("ui_panel"):
		style_panel(n as Control, str(n.get_meta("ui_panel")))
	if n.has_meta("ui_tint"):
		for prop: String in (n.get_meta("ui_tint") as Dictionary):
			tint(n as Control, prop, str(n.get_meta("ui_tint")[prop]))
	if n.has_method("_on_ui_style"):
		n.call("_on_ui_style")
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for ch in n.get_children():
		restyle(ch)

## Gives a PanelContainer/Panel the style's look for `kind` (UiStyle.PANELS) and keeps it on a style switch.
## A "menu" panel plays the style's open sound when it appears.
static func style_panel(p: Control, kind := "menu") -> Control:
	var first := not p.has_meta("ui_panel")
	p.set_meta("ui_panel", kind)
	p.add_theme_stylebox_override("panel", style.panel(kind))
	p.material = style.panel_material(kind)
	if first and kind == "menu":
		p.visibility_changed.connect(func() -> void: if p.is_visible_in_tree(): sfx(p, "open"))
		p.tree_entered.connect(func() -> void: if p.is_visible_in_tree(): sfx(p, "open"))
	return p

## A theme colour override from a style token (UiStyle.COLORS) that follows style switches.
static func tint(c: Control, prop: String, token: String) -> Control:
	var m: Dictionary = c.get_meta("ui_tint", {})
	m[prop] = token
	c.set_meta("ui_tint", m)
	c.add_theme_color_override(prop, style.c.get(token, style.c.text))
	return c

## An error's toast stays quiet: the error sound already played (one sound, not two on top of each other).
static var _error_ms := -100000
static func skip_sound(event: String) -> bool:
	var now := Time.get_ticks_msec()
	if event == "error":
		_error_ms = now
	return event == "toast" and now - _error_ms < 250
## Style sound for a UI event: hover, click, confirm, back, open, toast, error, crack (assets/audio/ui/<style>/).
static func sfx(owner: Node, event: String) -> bool:
	if skip_sound(event):
		return false
	return GameSfx.play(owner, "ui/%s/%s" % [style.id, event], -6.0 if event == "hover" else 0.0)

## A keycap with the player's key for `action` and what it does (key-hint strips).
static func keycap(action_key: String, what: String) -> HBoxContainer:
	var g := HBoxContainer.new(); g.add_theme_constant_override("separation", 7)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := PanelContainer.new()
	style_panel(cap, "key")
	cap.custom_minimum_size = Vector2(30, 0)
	g.add_child(cap)
	var k := label(action_key)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_theme_font_size_override("font_size", style.size_small)
	cap.add_child(k)
	var a := label(what)
	a.add_theme_font_size_override("font_size", style.size_small)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(a)
	return g

static func label(text: String, variation := "", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "": l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
	return l

const BACK_LABELS := ["Back", "Close", "Cancel", "Not now", "Resume", "Later"]

static func button(text: String, on_press: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	if primary: b.theme_type_variation = "PrimaryButton"
	# Click sound first: on_press may free the button (GameSfx voices live on the scene root, so it still plays).
	var sound := "back" if text in BACK_LABELS else "confirm" if primary else "click"
	b.pressed.connect(func() -> void: sfx(b, sound))
	b.mouse_entered.connect(func() -> void: if not b.disabled: sfx(b, "hover"))
	b.pressed.connect(on_press)
	b.focus_mode = Control.FOCUS_ALL
	return b

static func bar(kind := "hp", height := 18.0) -> StyleBar:
	var p := StyleBar.new()
	p.kind = kind
	p.custom_minimum_size = Vector2(300, height)
	return p

## The player's key for an action ("G", "Left click", "Space"): the first keyboard/mouse binding.
static func key_name(action: String) -> String:
	if not InputMap.has_action(action):
		return action
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: int = (e as InputEventKey).physical_keycode
			var code := DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" else k
			return OS.get_keycode_string(code if code != 0 else k)
		if e is InputEventMouseButton:
			return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}.get((e as InputEventMouseButton).button_index, "Mouse")
	return action

## Key names by the JS camelCase binding ids (for the rules' tutorial text placeholders).
static func key_labels() -> Dictionary:
	var out := {}
	for pair: Array in [["jump", "jump"], ["melee", "melee"], ["block", "block"], ["dash", "dash"], ["flight", "flight"], ["ascend", "ascend"],
			["descend", "descend"], ["charge", "charge"], ["kiBlast", "ki_blast"], ["beam", "beam"], ["transform", "transform"], ["kaioken", "kaioken"],
			["lockOn", "lock_on"], ["interact", "interact"], ["menu", "menu"], ["radar", "radar"], ["base", "base"], ["pause", "pause"], ["instantTransfer", "instant_transfer"]]:
		out[pair[0]] = key_name(pair[1])
	out["move"] = "%s%s%s%s" % [key_name("move_forward"), key_name("move_left"), key_name("move_back"), key_name("move_right")]
	return out
