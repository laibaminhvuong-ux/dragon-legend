extends UiStyle
# Style 3 "Neon Ki": dark glass panels with cyan edges and a violet accent stripe, glowing segmented bars, a
# squared techno face. Sci-fi sleek. The glow is StyleBox shadows and a wide translucent rect: no shader.

func _init() -> void:
	id = "neon_ki"
	title = "Neon Ki"
	c = {"accent": Color("#46f0ff"), "accent2": Color("#a65cff"), "rim": Color("#46f0ff"), "text": Color("#eaf7ff"),
		"muted": Color("#8fa6c6"), "on_accent": Color("#041018"), "hp": Color("#3df5b0"), "hp_low": Color("#ff3d72"),
		"ghost": Color(1, 1, 1, 0.75), "ki": Color("#46c8ff"), "xp": Color("#c89bff"), "boss": Color("#b35cff"),
		"track": Color(0.55, 0.75, 1.0, 0.1), "danger": Color("#ff3d72")}
	font_title = UiStyle.font("ChakraPetch-SemiBold.ttf")
	font_body = UiStyle.font("ChakraPetch-Medium.ttf")
	size_title = 28; size_head = 21; size_body = 18; size_small = 15

func _glass(alpha := 0.8, edge := 0.5) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.03, 0.06, 0.13, alpha)
	b.border_color = Color(c.accent, edge)
	b.set_border_width_all(1)
	b.set_corner_radius_all(6)
	b.content_margin_left = 16; b.content_margin_right = 16; b.content_margin_top = 10; b.content_margin_bottom = 10
	b.shadow_color = Color(c.accent, 0.16); b.shadow_size = 12
	return b

func panel(kind: String) -> StyleBox:
	var b := _glass()
	match kind:
		"hud", "card":
			b.border_width_left = 3; b.border_color = Color(c.accent, 0.55)
		"menu":
			b.bg_color.a = 0.95; b.border_width_top = 2; b.border_color = Color(c.accent2, 0.8)
			b.shadow_color = Color(c.accent2, 0.25); b.shadow_size = 18
			b.content_margin_left = 22; b.content_margin_right = 22; b.content_margin_top = 16; b.content_margin_bottom = 16
		"boss":
			b.border_color = Color(c.boss, 0.7); b.shadow_color = Color(c.boss, 0.22)
			b.content_margin_top = 6; b.content_margin_bottom = 8
		"toast":
			b.border_color = Color(c.accent2, 0.9); b.border_width_left = 3; b.shadow_color = Color(c.accent2, 0.3)
		"strip":
			b.bg_color.a = 0.7; b.shadow_size = 0; b.border_color = Color(c.accent, 0.2)
			b.content_margin_top = 5; b.content_margin_bottom = 5
		"row":
			b.bg_color = Color(1, 1, 1, 0.04); b.border_color = Color(c.accent, 0.12); b.shadow_size = 0
			b.content_margin_top = 7; b.content_margin_bottom = 7
		"row_hover":
			b.bg_color = Color(c.accent, 0.14); b.border_color = c.accent; b.shadow_size = 8; b.shadow_color = Color(c.accent, 0.35)
			b.content_margin_top = 7; b.content_margin_bottom = 7
		"row_primary":
			b.bg_color = Color(c.accent2, 0.85); b.border_color = Color(c.xp, 0.9); b.shadow_color = Color(c.accent2, 0.35); b.shadow_size = 8
			b.content_margin_top = 7; b.content_margin_bottom = 7
		"key":
			b.bg_color = Color(0.03, 0.06, 0.13, 0.85); b.border_color = c.accent; b.shadow_size = 5; b.shadow_color = Color(c.accent, 0.3)
			b.set_corner_radius_all(3)
			b.content_margin_left = 9; b.content_margin_right = 9; b.content_margin_top = 1; b.content_margin_bottom = 2
	return b

func _glow(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r.grow(6), Color(col, 0.08))
	ci.draw_rect(r.grow(3), Color(col, 0.16))

func _segments(ci: CanvasItem, r: Rect2, n: int, gap: float, fill: Callable) -> void:
	var w := (r.size.x - gap * (n - 1)) / n
	for i in n:
		fill.call(i, Rect2(r.position.x + i * (w + gap), r.position.y, w, r.size.y), float(i) / n, float(i + 1) / n)

func draw_bar(ci: CanvasItem, r: Rect2, value: float, ghost: float, kind: String, low := false, ticks: Array = []) -> void:
	var col: Color = c.hp_low if low else c.get(kind, c.hp)
	var n := 40 if kind == "boss" else 24
	if value > 0.0:
		_glow(ci, Rect2(r.position, Vector2(r.size.x * value, r.size.y)), col)
	_segments(ci, r, n, 2.0, func(_i: int, cr: Rect2, a: float, b: float) -> void:
		var mid := (a + b) * 0.5
		if mid <= value:
			ci.draw_rect(cr, col)
			ci.draw_rect(Rect2(cr.position, Vector2(cr.size.x, cr.size.y * 0.3)), Color(1, 1, 1, 0.35))
		elif mid <= ghost:
			ci.draw_rect(cr, c.ghost)
		else:
			ci.draw_rect(cr, c.track))
	for t: float in ticks:
		var x := r.position.x + r.size.x * t
		ci.draw_line(Vector2(x, r.position.y - 5), Vector2(x, r.end.y + 5), c.text, 2.0)

func draw_cells(ci: CanvasItem, r: Rect2, value: float, cells: int) -> void:
	_segments(ci, r, cells, 5.0, func(i: int, cr: Rect2, _a: float, _b: float) -> void:
		var f := clampf(value - i, 0.0, 1.0)
		ci.draw_rect(cr, c.track)
		if f > 0.0:
			var fr := Rect2(cr.position, Vector2(cr.size.x * f, cr.size.y))
			if f >= 1.0: _glow(ci, fr, c.ki)
			ci.draw_rect(fr, c.ki if f >= 1.0 else Color(c.ki, 0.55))
		ci.draw_rect(cr, Color(c.ki, 0.5), false, 1.0))

func draw_portrait(ci: CanvasItem, r: Rect2, tint: Color, badge: String) -> void:
	var ctr := r.get_center() - Vector2(0, 4)
	var rad := r.size.x * 0.5
	var hex := PackedVector2Array()
	for i in 7:
		var a := TAU * i / 6.0 + PI / 6.0
		hex.append(ctr + Vector2(cos(a), sin(a)) * rad)
	ci.draw_colored_polygon(hex.slice(0, 6), Color(0.03, 0.06, 0.13, 0.8))
	ci.draw_colored_polygon(UiStyle.emblem_points(ctr, rad * 0.55), tint)
	ci.draw_polyline(hex, Color(c.accent, 0.25), 7.0)
	ci.draw_polyline(hex, c.accent, 2.0)
	var chip := Rect2(ctr.x - 34, r.end.y - 14, 68, 20)
	ci.draw_rect(chip, Color(0.03, 0.06, 0.13, 0.95))
	ci.draw_rect(chip, c.accent2, false, 1.5)
	ci.draw_string(font_title, Vector2(chip.position.x, chip.end.y - 4), badge, HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 15, c.text)

func draw_arrow(ci: CanvasItem, at: Vector2, angle: float, size: float) -> void:
	var tr := Transform2D(angle, at)
	var pts := PackedVector2Array([Vector2(-size * 0.75, size * 0.55), Vector2(0, -size * 0.6), Vector2(size * 0.75, size * 0.55)])
	ci.draw_polyline(tr * pts, Color(c.accent, 0.25), 9.0)
	ci.draw_polyline(tr * pts, c.accent, 3.0)
