extends UiStyle
# Style 2 "Sky Scroll": parchment cards with ink-wash grain, brush-stroke bars, a red seal for the level, a
# brush-script title face over a calm book serif. Adventure-RPG calm.

const PAPER := Color("#ecdcb8")
const INK := Color("#2a221c")
var _paper_mat: ShaderMaterial

func _init() -> void:
	id = "sky_scroll"
	title = "Sky Scroll"
	c = {"accent": Color("#a62b22"), "accent2": Color("#3d5a80"), "rim": Color("#5b4630"), "text": INK,
		"muted": Color("#6e5a45"), "on_accent": Color("#fbf1dc"), "hp": Color("#b3352a"), "hp_low": Color("#e2311d"),
		"ghost": Color("#e7a98c"), "ki": Color("#34558f"), "xp": Color("#c08a2a"), "boss": Color("#7a1f1a"),
		"track": Color(0.17, 0.13, 0.1, 0.14), "danger": Color("#e2311d")}
	font_title = UiStyle.font("KaushanScript-Regular.ttf")
	font_body = UiStyle.font("Alegreya-Variable.ttf", 600)
	size_title = 32; size_head = 24; size_body = 19; size_small = 16
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = load("res://ui/theme/paper.gdshader")

func panel(kind: String) -> StyleBox:
	var b := StyleBoxFlat.new()
	b.bg_color = PAPER
	b.border_color = Color(c.rim, 0.45)
	b.set_border_width_all(1)
	b.border_width_bottom = 2
	b.set_corner_radius_all(3)
	b.content_margin_left = 16; b.content_margin_right = 16; b.content_margin_top = 10; b.content_margin_bottom = 10
	b.shadow_color = Color(0.2, 0.12, 0.05, 0.32); b.shadow_size = 7; b.shadow_offset = Vector2(0, 3)
	match kind:
		"menu":
			b.content_margin_left = 24; b.content_margin_right = 24; b.content_margin_top = 16; b.content_margin_bottom = 18
			b.border_width_top = 6; b.border_color = Color(c.rim, 0.55)   # a scroll rod along the top
		"toast":
			b.border_width_left = 6; b.border_color = c.accent
		"strip":
			b.bg_color = Color(PAPER, 0.9); b.content_margin_top = 5; b.content_margin_bottom = 5
		"boss":
			b.bg_color = Color(PAPER, 0.94); b.content_margin_top = 6; b.content_margin_bottom = 8
		"row":
			b.bg_color = Color(0, 0, 0, 0); b.shadow_size = 0; b.set_border_width_all(0)
			b.border_width_bottom = 1; b.border_color = Color(c.rim, 0.25)
			b.content_margin_top = 6; b.content_margin_bottom = 6
		"row_hover":
			b.bg_color = Color("#dcc596"); b.shadow_size = 0; b.set_border_width_all(0)
			b.border_width_left = 5; b.border_color = c.accent
			b.content_margin_top = 6; b.content_margin_bottom = 6
		"row_primary":
			b.bg_color = c.accent; b.shadow_size = 2; b.set_border_width_all(0)
			b.content_margin_top = 6; b.content_margin_bottom = 6
		"key":
			b.bg_color = Color("#f7ecd2"); b.border_color = INK; b.set_border_width_all(1); b.border_width_bottom = 3
			b.set_corner_radius_all(5); b.shadow_size = 0
			b.content_margin_left = 9; b.content_margin_right = 9; b.content_margin_top = 0; b.content_margin_bottom = 1
	return b

func panel_material(kind: String) -> Material:
	return _paper_mat if kind in ["hud", "card", "menu", "toast", "strip", "boss"] else null

## A brush stroke over [x0, x1]: ragged top/bottom, a pressed start and a dry, uneven tail.
func _stroke(r: Rect2, x0: float, x1: float, seed: float) -> PackedVector2Array:
	var top := PackedVector2Array(); var bot := PackedVector2Array()
	var n := maxi(4, int((x1 - x0) / 6.0))
	var h := r.size.y
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(x0, x1, t)
		var u := (x - r.position.x) / maxf(r.size.x, 1.0)
		var press := clampf(u * 14.0, 0.0, 1.0) * 0.35 + 0.65   # thin where the brush lands
		var j1 := sin(x * 0.37 + seed) * 0.9 + sin(x * 0.11 + seed * 2.0) * 1.1
		var j2 := sin(x * 0.29 + seed * 3.0) * 1.0 + sin(x * 0.07 + seed) * 1.2
		var half := h * 0.5 * press
		var cy := r.position.y + h * 0.5
		var dry := 0.0
		if i == n:
			dry = h * 0.18
		top.append(Vector2(x, cy - half + j1 + dry))
		bot.append(Vector2(x + (3.0 if i == n else 0.0), cy + half + j2 - dry))
	bot.reverse()
	top.append_array(bot)
	return top

func draw_bar(ci: CanvasItem, r: Rect2, value: float, ghost: float, kind: String, low := false, ticks: Array = []) -> void:
	var col: Color = c.hp_low if low else c.get(kind, c.hp)
	var w := r.size.x
	ci.draw_colored_polygon(_stroke(r, r.position.x, r.end.x, 1.3), c.track)
	if ghost > value:
		ci.draw_colored_polygon(_stroke(r, r.position.x + w * value - 2, r.position.x + w * ghost, 4.1), Color(c.ghost, 0.85))
	if value > 0.01:
		ci.draw_colored_polygon(_stroke(r, r.position.x, r.position.x + w * value, 2.7), col)
		# a second, thinner pass of darker ink gives the stroke body
		var inner := Rect2(r.position + Vector2(0, r.size.y * 0.32), Vector2(r.size.x, r.size.y * 0.36))
		ci.draw_colored_polygon(_stroke(inner, r.position.x + 4, r.position.x + w * value - 6, 5.5), Color(col.darkened(0.25), 0.55))
	for t: float in ticks:
		var x := r.position.x + w * t
		ci.draw_line(Vector2(x, r.position.y - 3), Vector2(x - 2, r.end.y + 3), INK, 2.0)

func _dab(center: Vector2, rx: float, ry: float, seed: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		var k := 1.0 + sin(a * 3.0 + seed) * 0.09
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry) * k)
	return pts

func draw_cells(ci: CanvasItem, r: Rect2, value: float, cells: int) -> void:
	var step := r.size.x / cells
	for i in cells:
		var ctr := Vector2(r.position.x + step * (i + 0.5), r.get_center().y)
		ci.draw_colored_polygon(_dab(ctr, step * 0.42, r.size.y * 0.5, i * 1.7), c.track)
		var f := clampf(value - i, 0.0, 1.0)
		if f > 0.0:
			ci.draw_colored_polygon(_dab(ctr, step * 0.42 * (0.45 + 0.55 * f), r.size.y * 0.5 * (0.6 + 0.4 * f), i * 2.3), Color(c.ki, 0.5 + 0.5 * f))

func draw_portrait(ci: CanvasItem, r: Rect2, tint: Color, badge: String) -> void:
	var ctr := r.get_center()
	var rad := r.size.x * 0.46
	ci.draw_circle(ctr, rad, Color("#f5e8c8"))
	ci.draw_colored_polygon(UiStyle.emblem_points(ctr, rad * 0.62), tint.darkened(0.15))
	ci.draw_arc(ctr, rad, -2.6, 3.2, 40, INK, 4.0, true)          # brush ring with an open gap
	ci.draw_arc(ctr + Vector2(1, 1), rad - 3, -1.2, 2.4, 30, Color(INK, 0.35), 2.0, true)
	var seal := Vector2(r.end.x - 26, r.end.y - 12)
	ci.draw_set_transform(seal, -0.12)
	ci.draw_rect(Rect2(-28, -13, 56, 26), c.accent)
	ci.draw_rect(Rect2(-25, -10, 50, 20), Color(c.on_accent, 0.7), false, 1.5)
	ci.draw_string(font_body, Vector2(-28, 5), badge, HORIZONTAL_ALIGNMENT_CENTER, 56, 14, c.on_accent)
	ci.draw_set_transform(Vector2.ZERO)

func draw_arrow(ci: CanvasItem, at: Vector2, angle: float, size: float) -> void:
	var tr := Transform2D(angle, at)
	var pts := PackedVector2Array([Vector2(0, -size), Vector2(size * 0.7, size * 0.75), Vector2(0, size * 0.35), Vector2(-size * 0.7, size * 0.75)])
	ci.draw_colored_polygon(tr * pts, INK)
	ci.draw_circle(tr * Vector2(0, -size * 0.1), size * 0.2, c.accent)
