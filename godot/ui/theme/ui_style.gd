class_name UiStyle
extends RefCounted
# One look for the whole game UI (TASK U phase 1: three candidates, previewed by tools_ui_styles.gd). A style is
# colour tokens, two fonts, a StyleBox per panel kind and draw helpers for shapes a StyleBox can't make (slanted,
# brushed or segmented bars, the portrait frame, the quest arrow). Every style fills the same keys (tested), so
# phase 2 can swap UiKit's look for one of them without touching the screens' layout code.

const COLORS := ["accent", "accent2", "rim", "text", "muted", "on_accent", "hp", "hp_low", "ghost", "ki", "xp", "boss", "track", "danger"]
const PANELS := ["hud", "card", "menu", "toast", "strip", "boss", "row", "row_hover", "row_primary", "key"]
const STYLES := ["res://ui/theme/style_arena_edge.gd", "res://ui/theme/style_sky_scroll.gd", "res://ui/theme/style_neon_ki.gd"]

var id := ""
var title := ""
var c := {}                 # COLORS -> Color
var font_title: Font
var font_body: Font
var size_title := 28
var size_head := 22
var size_body := 18
var size_small := 15
var label_outline := 0      # px of dark outline on labels drawn straight over the world
var ki_cells := 5
var _theme: Theme

static func count() -> int:
	return STYLES.size()

static func make(i: int) -> UiStyle:
	return (load(STYLES[clampi(i, 0, STYLES.size() - 1)]) as GDScript).new()

## A font file from assets/fonts, optionally at a weight of a variable font (Alegreya).
static func font(file: String, weight := 0) -> Font:
	var f: Font = load("res://assets/fonts/" + file)
	if weight <= 0:
		return f
	var v := FontVariation.new()
	v.base_font = f
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v

# ---- overridden by each style ----

func panel(_kind: String) -> StyleBox:
	return StyleBoxEmpty.new()

## Optional shader for a panel kind (paper grain); null = plain StyleBox.
func panel_material(_kind: String) -> Material:
	return null

## kind: "hp" / "ki" / "xp" / "boss". ghost >= value is the recent-damage trail; ticks are phase marks (0..1).
func draw_bar(_ci: CanvasItem, _r: Rect2, _value: float, _ghost: float, _kind: String, _low := false, _ticks: Array = []) -> void:
	pass

## Ki as separate cells; value in cells (3.6 = three full, one 60 %).
func draw_cells(_ci: CanvasItem, _r: Rect2, _value: float, _cells: int) -> void:
	pass

## Portrait frame with the form emblem in tint and a small badge (the level).
func draw_portrait(_ci: CanvasItem, _r: Rect2, _tint: Color, _badge: String) -> void:
	pass

## Direction arrow towards the objective; angle 0 = straight ahead (up on screen).
func draw_arrow(_ci: CanvasItem, _at: Vector2, _angle: float, _size: float) -> void:
	pass

# ---- shared ----

## Four-point star used as the form emblem inside every portrait.
static func emblem_points(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2.0
		pts.append(center + Vector2(cos(a), sin(a)) * (radius if i % 2 == 0 else radius * 0.34))
	return pts

func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font_body
	t.default_font_size = size_body
	t.set_color("font_color", "Label", c.text)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.7))
	t.set_constant("outline_size", "Label", 0)
	t.set_stylebox("panel", "PanelContainer", panel("card"))
	t.set_stylebox("panel", "Panel", panel("card"))
	t.set_stylebox("normal", "Button", panel("row"))
	t.set_stylebox("hover", "Button", panel("row_hover"))
	t.set_stylebox("pressed", "Button", panel("row_hover"))
	t.set_stylebox("disabled", "Button", panel("row"))
	var focus := StyleBoxFlat.new()   # keyboard focus stays visible in every style
	focus.draw_center = false; focus.set_border_width_all(2); focus.border_color = Color(c.accent, 0.9); focus.set_corner_radius_all(4)
	focus.expand_margin_left = 2; focus.expand_margin_right = 2; focus.expand_margin_top = 2; focus.expand_margin_bottom = 2
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_focus_color", "Button", c.text)
	t.set_color("font_hover_pressed_color", "Button", c.text)
	t.set_color("font_color", "Button", c.text)
	t.set_color("font_hover_color", "Button", c.text)
	t.set_color("font_pressed_color", "Button", c.text)
	t.set_color("font_disabled_color", "Button", c.muted)
	t.set_type_variation("PrimaryButton", "Button")
	for s: String in ["normal", "hover", "pressed"]:
		t.set_stylebox(s, "PrimaryButton", panel("row_primary"))
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(s, "PrimaryButton", c.on_accent)
	for v: Array in [["HeaderLarge", size_title, font_title, c.accent], ["HeaderMedium", size_head, font_title, c.accent],
			["Muted", size_small, font_body, c.muted]]:
		t.set_type_variation(v[0], "Label")
		t.set_font_size("font_size", v[0], v[1])
		t.set_font("font", v[0], v[2])
		t.set_color("font_color", v[0], v[3])
	_theme = t
	return t
