extends UiStyle
# Style 1 "Arena Edge": deep navy panels with angled corners and a thin gold rim, slanted amber bars with a red
# damage trail, condensed italic type. Fighting-game energy.

const SLANT := 0.55   # bar slant as a fraction of its height

func _init() -> void:
	id = "arena_edge"
	title = "Arena Edge"
	c = {"accent": Color("#ffb020"), "accent2": Color("#ff6a1a"), "rim": Color("#e8c36a"), "text": Color("#f6f0e2"),
		"muted": Color("#a9b6d3"), "on_accent": Color("#1a0f02"), "hp": Color("#ffc229"), "hp_low": Color("#ff4430"),
		"ghost": Color("#fff0c4"), "ki": Color("#38c8ff"), "xp": Color("#ffe08a"), "boss": Color("#ff6a1a"),
		"track": Color("#060c1e"), "danger": Color("#ff4430")}
	font_title = UiStyle.font("BarlowCondensed-BoldItalic.ttf")
	font_body = UiStyle.font("BarlowCondensed-SemiBold.ttf")
	size_title = 32; size_head = 24; size_body = 20; size_small = 17

func _box(bg: Color, rim: Color, cut := 14, skew := 0.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = rim
	b.set_border_width_all(1)
	b.corner_detail = 1   # one segment per corner = a straight chamfer
	b.corner_radius_top_left = cut
	b.corner_radius_bottom_right = cut
	b.skew = Vector2(skew, 0)
	b.content_margin_left = 16 + absf(skew) * 20; b.content_margin_right = 16 + absf(skew) * 20
	b.content_margin_top = 10; b.content_margin_bottom = 10
	return b

func panel(kind: String) -> StyleBox:
	var navy := Color(0.035, 0.07, 0.16, 0.9)
	match kind:
		"hud", "card", "menu", "boss":
			var b := _box(navy, Color(c.rim, 0.75), 18 if kind == "menu" else 14)
			b.border_width_top = 2
			b.shadow_color = Color(c.accent2, 0.16); b.shadow_size = 10
			if kind == "menu": b.bg_color.a = 0.97; b.content_margin_left = 22; b.content_margin_right = 22; b.content_margin_top = 16; b.content_margin_bottom = 16
			return b
		"toast":
			var b := _box(Color(c.accent2.darkened(0.35), 0.92), c.accent, 10, -0.25)
			b.border_width_left = 4; b.border_width_right = 4
			return b
		"strip":
			var b := _box(Color(navy, 0.72), Color(c.rim, 0.35), 8)
			b.content_margin_top = 6; b.content_margin_bottom = 6
			return b
		"row":
			var b := _box(Color(0.09, 0.14, 0.28, 0.85), Color(1, 1, 1, 0.06), 8, -0.2)
			b.content_margin_top = 7; b.content_margin_bottom = 7
			return b
		"row_hover":
			var b := _box(Color(0.16, 0.22, 0.42, 0.95), c.accent, 8, -0.2)
			b.border_width_left = 5
			b.content_margin_top = 7; b.content_margin_bottom = 7
			b.shadow_color = Color(c.accent, 0.3); b.shadow_size = 6
			return b
		"row_primary":
			var b := _box(c.accent, c.xp, 8, -0.2)
			b.content_margin_top = 7; b.content_margin_bottom = 7
			return b
		"key":
			var b := _box(Color(0.1, 0.16, 0.32, 0.95), c.rim, 5, -0.2)
			b.border_width_bottom = 3
			b.content_margin_left = 10; b.content_margin_right = 10; b.content_margin_top = 1; b.content_margin_bottom = 2
			return b
	return StyleBoxEmpty.new()

## A slanted slice of the bar between fractions a and b.
func _para(r: Rect2, a: float, b: float) -> PackedVector2Array:
	var s := r.size.y * SLANT
	var w := r.size.x - s
	var x := r.position.x
	return PackedVector2Array([Vector2(x + s + w * a, r.position.y), Vector2(x + s + w * b, r.position.y),
		Vector2(x + w * b, r.end.y), Vector2(x + w * a, r.end.y)])

func _grad(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var hi := col.lightened(0.3); var lo := col.darkened(0.25)
	ci.draw_polygon(pts, PackedColorArray([hi, hi, lo, lo]))

func draw_bar(ci: CanvasItem, r: Rect2, value: float, ghost: float, kind: String, low := false, ticks: Array = []) -> void:
	var col: Color = c.hp_low if low else c.get(kind, c.hp)
	ci.draw_colored_polygon(_para(r, 0, 1), c.track)
	if low:   # outer glow so a near-empty bar still reads as danger
		var g := _para(r.grow(3), 0, 1)
		g.append(g[0])
		ci.draw_polyline(g, Color(c.hp_low, 0.45), 4.0)
	if ghost > value:
		ci.draw_colored_polygon(_para(r, value, ghost), c.ghost)
	if value > 0.0:
		_grad(ci, _para(r, 0, value), col)
		var top := _para(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.28)), 0, value)
		ci.draw_colored_polygon(top, Color(1, 1, 1, 0.28))
	for t: float in ticks:
		var p := _para(r, t, t)
		ci.draw_line(p[0], p[3], c.rim, 2.0)
	var rim := _para(r, 0, 1)
	rim.append(rim[0])
	ci.draw_polyline(rim, Color(c.rim, 0.85), 1.0)

func draw_cells(ci: CanvasItem, r: Rect2, value: float, cells: int) -> void:
	var gap := 6.0
	var w := (r.size.x - gap * (cells - 1)) / cells
	for i in cells:
		var cr := Rect2(r.position.x + i * (w + gap), r.position.y, w, r.size.y)
		ci.draw_colored_polygon(_para(cr, 0, 1), c.track)
		var f := clampf(value - i, 0.0, 1.0)
		if f > 0.0:
			_grad(ci, _para(cr, 0, f), c.ki if f >= 1.0 else c.ki.darkened(0.3))
		var rim := _para(cr, 0, 1); rim.append(rim[0])
		ci.draw_polyline(rim, Color(c.ki, 0.6), 1.0)

func draw_portrait(ci: CanvasItem, r: Rect2, tint: Color, badge: String) -> void:
	var k := 18.0   # chamfer
	var p := r.position; var e := r.end
	var frame := PackedVector2Array([p + Vector2(k, 0), Vector2(e.x, p.y), e - Vector2(0, k), e - Vector2(k, 0), Vector2(p.x, e.y), p + Vector2(0, k)])
	ci.draw_polygon(frame, PackedColorArray([Color("#1b2c5c"), Color("#1b2c5c"), Color("#0a1430"), Color("#0a1430"), Color("#0a1430"), Color("#1b2c5c")]))
	var star := UiStyle.emblem_points(r.get_center() - Vector2(0, 6), r.size.x * 0.32)
	ci.draw_colored_polygon(star, tint)
	frame.append(frame[0])
	ci.draw_polyline(frame, c.rim, 2.0)
	var tag := Rect2(r.position.x + 6, r.end.y - 18, r.size.x - 12, 22)
	ci.draw_colored_polygon(_para(tag, 0, 1), c.accent)
	ci.draw_string(font_title, Vector2(tag.position.x + 4, tag.end.y - 4), badge, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 19, c.on_accent)

func draw_arrow(ci: CanvasItem, at: Vector2, angle: float, size: float) -> void:
	var pts := PackedVector2Array([Vector2(0, -size), Vector2(size * 0.75, size * 0.7), Vector2(0, size * 0.25), Vector2(-size * 0.75, size * 0.7)])
	var tr := Transform2D(angle, at)
	ci.draw_colored_polygon(tr * pts, c.accent)
	var o := tr * pts; o.append(o[0])
	ci.draw_polyline(o, c.on_accent, 1.5)
