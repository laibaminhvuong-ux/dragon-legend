class_name TransferPicker
extends Control
# Instant Transfer (the I key once learned): the next objective first and preselected (I again or Enter goes there),
# then pinned favourites, unlocked areas (the pilot's list and level gates, RuleStory.travel_options) and named spots
# in this area. The star pins an entry (saved per fighter). The game pauses while it is open; the jump, its checks
# and cooldown are in the rules (RuleStory.instant_transfer), errors become toasts. Ki Marks (up to 3 spots you mark,
# rename and delete here) and Teammates (co-op: land beside a friend, or call them all to you) sit right under the
# objective.

signal opened
signal closed

const HEADS := {"objective": "Next objective", "mark": "Ki Marks", "mate": "Teammates", "fav": "Favourites", "place": "Places", "spot": "In this area"}

var play: PlaySession
var is_open := false
var _panel: PanelContainer
var _list: VBoxContainer
var _rows: Array = []
var _first: Button

func _init(p: PlaySession) -> void:
	play = p
	name = "TransferPicker"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	UiKit.style_panel(_panel, "menu")
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5; _panel.anchor_top = 0.12; _panel.anchor_bottom = 0.88
	_panel.offset_left = -270; _panel.offset_right = 270
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	v.add_child(UiKit.label("Instant Transfer", "HeaderLarge"))
	v.add_child(UiKit.label("%s or Enter: go · ☆ pins a favourite · ✎ renames a mark · Esc: close" % UiKit.key_name("instant_transfer"), "Muted"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	_panel.visible = false

## The rows shown, in order (RuleStory.transfer_options).
func rows() -> Array:
	return _rows.duplicate()

func open() -> void:
	var why: Variant = play.story.transfer_blocked()
	if why is String:
		Events.emit_named("notify", {"text": why})
		return
	if not is_open:
		is_open = true
		opened.emit()
	_panel.visible = true
	_build()

func close() -> void:
	if not is_open:
		return
	is_open = false
	_panel.visible = false
	closed.emit()

func pick(key: String) -> void:
	var err: Variant = play.story.instant_transfer(key)
	if err is String:
		Events.emit_named("notify", {"text": err})
		return
	close()

## I pressed again / gamepad confirm: the focused row, else the first (the objective).
func activate() -> void:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f is Button and _list.is_ancestor_of(f):
		(f as Button).pressed.emit()
	elif not _rows.is_empty():
		pick(str(_rows[0].key))

func toggle_favorite(key: String) -> void:
	play.story.toggle_transfer_favorite(key)
	_build()

func place_mark() -> void:
	var err: Variant = play.story.place_ki_mark()
	if err is String:
		Events.emit_named("notify", {"text": err})
	_build()

## Co-op: every teammate gets an invite to jump to you (RuleStory.call_teammates).
func call_mates() -> void:
	var err: Variant = play.story.call_teammates()
	if err is String:
		Events.emit_named("notify", {"text": err})
		return
	close()

func delete_mark(i: int) -> void:
	play.story.delete_ki_mark(i)
	_build()

## Swaps a Ki Mark's row for a name field (Enter or Save keeps it, Esc closes the picker).
func edit_mark(i: int, row: HBoxContainer) -> void:
	for c in row.get_children():
		row.remove_child(c); c.queue_free()
	var field := LineEdit.new()
	field.name = "MarkName"
	field.text = str(play.story.ki_marks()[i].name)
	field.max_length = 32
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text_submitted.connect(func(t: String) -> void: rename_mark(i, t))
	row.add_child(field)
	row.add_child(UiKit.button("Save", func() -> void: rename_mark(i, field.text), true))
	if is_inside_tree():
		field.grab_focus.call_deferred()
		field.select_all.call_deferred()

func rename_mark(i: int, text: String) -> void:
	var err: Variant = play.story.rename_ki_mark(i, text)
	if err is String:
		Events.emit_named("notify", {"text": err})
	_build()

## True while a Ki Mark's name is being typed (the picker's keys stay out of the way).
func typing() -> bool:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return f is LineEdit and _list.is_ancestor_of(f)

func _build() -> void:
	for c in _list.get_children():
		_list.remove_child(c); c.queue_free()
	_rows = play.story.transfer_options()
	_first = null
	var head := ""
	if _rows.is_empty():
		_list.add_child(UiKit.label("Nowhere to go yet. Explore to sense more places.", "Muted", true))
	var marks_shown := false
	for r: Dictionary in _rows:
		var group: String = "fav" if r.get("fav", false) and r.group not in ["objective", "mark", "mate"] else str(r.group)
		if group != "objective" and not marks_shown:
			marks_shown = true
			_marks_head()
			if group == "mark":
				head = group
		if group != head:
			head = group
			_list.add_child(UiKit.tint(UiKit.label(HEADS[group], "Muted"), "font_color", "accent"))
			if group == "mate":
				var call := UiKit.button("Call teammates to you", call_mates)
				call.name = "CallMates"
				call.tooltip_text = "Each teammate gets a 20 s invite to jump to you"
				_list.add_child(call)
		var row := HBoxContainer.new()
		var text := str(r.name) + ("  · " + str(r.sub) if str(r.get("sub", "")) != "" else "")
		if r.locked:
			text += "  · needs Lv. %d" % int(r.level)
		var b := UiKit.button(text, pick.bind(str(r.key)), r.group == "objective")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = text
		if r.locked:
			b.modulate = Color(1, 1, 1, 0.5)
		row.add_child(b)
		if r.group == "mark":
			var edit := UiKit.button("✎", edit_mark.bind(int(r.mark), row))
			edit.tooltip_text = "Rename"
			edit.custom_minimum_size.x = 44
			row.add_child(edit)
			var del := UiKit.button("✕", delete_mark.bind(int(r.mark)))
			del.tooltip_text = "Delete this mark"
			del.custom_minimum_size.x = 44
			row.add_child(del)
		elif r.group not in ["objective", "mate"]:
			var star := UiKit.button("★" if r.fav else "☆", toggle_favorite.bind(str(r.key)))
			star.tooltip_text = "Unpin" if r.fav else "Pin to the top"
			star.custom_minimum_size.x = 44
			row.add_child(star)
		_list.add_child(row)
		if _first == null:
			_first = b
	if _first != null and is_inside_tree():
		_first.grab_focus.call_deferred()
	if not marks_shown:
		_marks_head()

## The "Ki Marks" heading with the button that marks where you stand (count out of 3).
func _marks_head() -> void:
	var h := HBoxContainer.new()
	var t := UiKit.label("%s  %d/%d" % [HEADS.mark, play.story.ki_marks().size(), RuleStory.KI_MARKS_MAX], "Muted")
	UiKit.tint(t, "font_color", "accent")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var b := UiKit.button("Place Ki Mark here", place_mark)
	b.name = "PlaceMark"
	b.disabled = play.story.ki_marks().size() >= RuleStory.KI_MARKS_MAX
	h.add_child(b)
	_list.add_child(h)
