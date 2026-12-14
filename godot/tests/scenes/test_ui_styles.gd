extends TestCase
# TASK U: every candidate UiStyle loads, fills the same colour keys and panel kinds, has both fonts and builds a
# theme; the custom bar outlines are valid polygons.

func test_every_style_defines_the_same_keys() -> void:
	ok(UiStyle.count() == 3, "three styles")
	var ids := {}
	for i in UiStyle.count():
		var s := UiStyle.make(i)
		ok(s.id != "" and not ids.has(s.id), "unique id %d" % i)
		ids[s.id] = true
		eq(s.c.keys().size(), UiStyle.COLORS.size(), "%s colour count" % s.id)
		for k: String in UiStyle.COLORS:
			ok(s.c.get(k) is Color, "%s colour %s" % [s.id, k])
		for kind: String in UiStyle.PANELS:
			ok(s.panel(kind) is StyleBox and not (s.panel(kind) is StyleBoxEmpty), "%s panel %s" % [s.id, kind])
		ok(s.font_title != null and s.font_body != null, "%s fonts" % s.id)
		var t := s.theme()
		ok(t != null and t.has_stylebox("normal", "PrimaryButton"), "%s theme" % s.id)

func test_bar_shapes_are_drawable_polygons() -> void:
	# draw_colored_polygon fails on self-crossing outlines; the brush and slant shapes must triangulate at any fill.
	var scroll := UiStyle.make(1)
	var arena := UiStyle.make(0)
	var r := Rect2(10, 5, 310, 24)
	for f: float in [0.02, 0.27, 0.5, 1.0]:
		var stroke: PackedVector2Array = scroll.call("_stroke", r, r.position.x, r.position.x + r.size.x * f, 2.7)
		ok(not Geometry2D.triangulate_polygon(stroke).is_empty(), "brush stroke at %.2f" % f)
		var para: PackedVector2Array = arena.call("_para", r, 0.0, f)
		ok(not Geometry2D.triangulate_polygon(para).is_empty(), "slanted bar at %.2f" % f)
