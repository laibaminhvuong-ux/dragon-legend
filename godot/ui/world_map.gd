class_name WorldMap
extends Control
# The world map (N): the loaded map drawn from its terrain grid (sea, grass, sand, rock, snow, shaded by height),
# its areas and towns by name (undiscovered ones as "???"), the quest waypoint and you. The game pauses while it is
# open. Works for planets and single areas alike. Once Instant Transfer is learned, your Ki Marks on this map show as
# pins (name on hover); clicking one asks "Transfer here?" and jumps through the same rules as the picker.

signal opened
signal closed

const SIZE := 256            # pixels per side of the map picture
var play: PlaySession
var is_open := false
var _panel: PanelContainer
var _image: TextureRect
var _overlay: Control
var _title: Label
var _tex_for := ""
var _pins: Control
var _confirm: PanelContainer
var _confirm_text: Label
var _confirm_mark := -1
var open_events: Callable   # PlayUi: close the map, open the guild's Event Map

func _init(p: PlaySession) -> void:
	play = p
	name = "WorldMap"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	UiKit.style_panel(_panel, "menu")
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(760, 820)
	_panel.position = Vector2(-380, -410)
	_panel.anchor_left = 0.5; _panel.anchor_top = 0.5; _panel.anchor_right = 0.5; _panel.anchor_bottom = 0.5
	_panel.offset_left = -380; _panel.offset_right = 380; _panel.offset_top = -410; _panel.offset_bottom = 410
	add_child(_panel)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	_title = UiKit.label("Map", "HeaderLarge")
	v.add_child(_title)
	var box := Control.new()
	box.custom_minimum_size = Vector2(720, 720)
	v.add_child(box)
	_image = TextureRect.new()
	_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.add_child(_image)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	box.add_child(_overlay)
	_pins = Control.new()
	_pins.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_pins)
	_confirm = PanelContainer.new()
	UiKit.style_panel(_confirm, "card")
	_confirm.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_confirm.grow_horizontal = Control.GROW_DIRECTION_BOTH; _confirm.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_confirm.offset_bottom = -16
	var cv := HBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	_confirm.add_child(cv)
	_confirm_text = UiKit.label("")
	_confirm_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cv.add_child(_confirm_text)
	var go := UiKit.button("Go", func() -> void: transfer_to_mark(_confirm_mark), true)
	go.name = "ConfirmGo"
	cv.add_child(go)
	cv.add_child(UiKit.button("Cancel", func() -> void: _confirm.visible = false))
	_confirm.visible = false
	box.add_child(_confirm)
	var foot := HBoxContainer.new()
	var hint := UiKit.label("N or Esc to close", "Muted")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(hint)
	foot.add_child(UiKit.button("Event Map", func() -> void: if open_events.is_valid(): open_events.call()))
	v.add_child(foot)
	_panel.visible = false

func toggle() -> void:
	if is_open: close()
	else: open()

func open() -> void:
	if not is_open:
		is_open = true
		opened.emit()
	_panel.visible = true
	_title.text = str(play.game.zone.name)
	if _tex_for != str(play.game.zone.id):
		_image.texture = ImageTexture.create_from_image(picture(play.world.get_node("Terrain").get_meta("grid"), play.game.zone))
		_tex_for = str(play.game.zone.id)
	_overlay.queue_redraw()
	_build_pins()

func close() -> void:
	if not is_open:
		return
	is_open = false
	_panel.visible = false
	closed.emit()

## Ki Mark pins for marks on this map (other maps' marks show when you are on that map). Pins sit on anchors
## (fractions of the map), so they need no layout pass.
func _build_pins() -> void:
	for c in _pins.get_children():
		_pins.remove_child(c); c.queue_free()
	_confirm.visible = false
	if not play.story.transfer_learned():
		return
	var marks: Array = play.story.ki_marks()
	var zone: RuleZone = play.game.zone
	var half: float = float(zone.size) / 2.0
	for i: int in marks.size():
		var m: Dictionary = marks[i]
		if str(m.get("map", "")) != str(zone.id):
			continue
		var pin := Pin.new(str(m.name))
		pin.name = "MarkPin%d" % i
		pin.anchor_left = (float(m.x) + half) / (half * 2.0); pin.anchor_right = pin.anchor_left
		pin.anchor_top = (half - float(m.z)) / (half * 2.0); pin.anchor_bottom = pin.anchor_top
		pin.offset_left = -11; pin.offset_right = 11; pin.offset_top = -30; pin.offset_bottom = 0   # the tip on the spot
		pin.pressed.connect(ask_mark.bind(i))
		_pins.add_child(pin)

## A pin was clicked: "Transfer here?" with Go / Cancel.
func ask_mark(i: int) -> void:
	_confirm_mark = i
	_confirm_text.text = "Transfer to %s?" % str(play.story.ki_marks()[i].name)
	_confirm.visible = true
	if is_inside_tree():
		(_confirm.find_child("ConfirmGo", true, false) as Button).grab_focus.call_deferred()

## Go: the map closes and the jump starts (RuleStory.instant_transfer, same blocks and cooldown as the picker).
func transfer_to_mark(i: int) -> void:
	close()
	var err: Variant = play.story.instant_transfer("mark:%d" % i)
	if err is String:
		Events.emit_named("notify", {"text": err})

## A Ki Mark pin: a small teardrop in the style's accent, its name shown while hovered or focused.
class Pin extends Button:
	var _tag: Label
	func _init(mark_name: String) -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		tooltip_text = mark_name
		_tag = UiKit.label(mark_name)
		_tag.add_theme_constant_override("outline_size", 5)
		_tag.custom_minimum_size.x = 240
		_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tag.position = Vector2(11 - 120, -28)
		_tag.visible = false
		_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tag)
		mouse_entered.connect(func() -> void: _tag.visible = true; UiKit.sfx(self, "hover"))
		mouse_exited.connect(func() -> void: _tag.visible = has_focus())
		focus_entered.connect(func() -> void: _tag.visible = true)
		focus_exited.connect(func() -> void: _tag.visible = is_hovered())
	func _draw() -> void:
		var c := UiKit.ACCENT
		draw_colored_polygon(PackedVector2Array([Vector2(4, 13), Vector2(18, 13), Vector2(11, 30)]), c)
		draw_circle(Vector2(11, 10), 9.0, c)
		draw_circle(Vector2(11, 10), 9.0, Color(0, 0, 0, 0.8), false, 2.0)
		draw_circle(Vector2(11, 10), 3.5, Color(0.05, 0.05, 0.08))

## The map picture from a terrain grid: colour by ground type, light from the north-west by slope.
static func picture(grid: Dictionary, zone: RefCounted) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var half: float = grid.half
	var sea: float = float(zone.water.level) if zone.water != null else -1e9
	for py in SIZE:
		for px in SIZE:
			var x := -half + (px + 0.5) / SIZE * half * 2.0
			var z := half - (py + 0.5) / SIZE * half * 2.0   # north is up
			var s: Dictionary = WorldTerrain.sample(grid, x, z)
			var y: float = s.y
			var c: Color
			if y <= -100.0:
				c = Color(0.08, 0.06, 0.1)
			elif y < sea - 0.02:
				c = Color(0.16, 0.36, 0.62).lerp(Color(0.08, 0.2, 0.42), clampf((sea - y) / 14.0, 0.0, 1.0))
			else:
				c = Color(0.36, 0.6, 0.28) * s.grass + Color(0.55, 0.45, 0.3) * s.dirt + Color(0.5, 0.48, 0.46) * s.rock \
					+ Color(0.86, 0.8, 0.6) * s.sand + Color(0.95, 0.97, 1.0) * s.snow
				var e: float = WorldTerrain.sample(grid, x - 6.0, z + 6.0).y - y
				c = c * clampf(1.0 - e * 0.04, 0.6, 1.25)
			img.set_pixel(px, py, c)
	return img

func _to_map(x: float, z: float) -> Vector2:
	var half: float = float(play.game.zone.size) / 2.0
	var s := _overlay.size
	return Vector2((x + half) / (half * 2.0) * s.x, (half - z) / (half * 2.0) * s.y)

func _draw_overlay() -> void:
	var zone: RuleZone = play.game.zone
	var font := get_theme_default_font()
	var visited: Array = play.game.slot.story.get("visited", [])
	for rid: String in zone.region_ids():
		var at := Vector2.ZERO
		if zone is RulePlanet:
			var r: Dictionary = (zone as RulePlanet).regions[rid]
			at = _to_map(float(r.x), float(r.z))
			_overlay.draw_arc(at, float(r.radius) / float(zone.size) * _overlay.size.x, 0, TAU, 40, Color(1, 1, 1, 0.25), 1.5)
		else:
			at = _to_map(0, 0)
		var known: bool = rid in visited
		var label: String = str(RuleTables.table("zones").get(rid, {}).get("name", rid)) if known else "???"
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_overlay.draw_string_outline(font, at - Vector2(w * 0.5, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
		_overlay.draw_string(font, at - Vector2(w * 0.5, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE if known else Color(0.75, 0.78, 0.85))
	var wp: Variant = play.story.waypoint()
	if wp is Dictionary and wp.has("x"):
		var m := _to_map(float(wp.x), float(wp.z))
		_overlay.draw_circle(m, 7, Color(1, 0.75, 0.2))
		_overlay.draw_arc(m, 11, 0, TAU, 24, Color(1, 0.75, 0.2), 2)
	var pp: Vector3 = play.game.player.pos
	var me := _to_map(pp.x, pp.z)
	var yaw: float = play.follow.yaw
	var fwd := Vector2(sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	_overlay.draw_colored_polygon(PackedVector2Array([me + fwd * 12, me - fwd * 7 + side * 7, me - fwd * 7 - side * 7]), Color(1, 0.3, 0.25))
