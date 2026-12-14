class_name SlotSelect
extends Control
# The title menu (port of web/src/ui/slotSelect.js): three fighter slots (play, delete with confirm, create),
# save codes, the version and a controls hint, over the flyover of the plains.

var main: Node
var _confirming := -1
var _codes := false
var _root: VBoxContainer
var _upd_text: Label
var _restart: Button
var _upd_msg := ""
var _upd_ready := false
var _offered := ""

func _init(m: Node) -> void:
	main = m
	name = "SlotSelect"
	UiKit.ensure_data()
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 18)
	center.add_child(_root)
	draw()
	_events_button()
	Updater.status.connect(_on_update)
	Updater.offer.connect(_on_offer)
	Updater.check()

func _exit_tree() -> void:
	if Updater.status.is_connected(_on_update):
		Updater.status.disconnect(_on_update)
	if Updater.offer.is_connected(_on_offer):
		Updater.offer.disconnect(_on_offer)

func _on_offer(version: String) -> void:
	_offered = version
	_upd_msg = "Update v%s is available." % version
	draw()

func _on_update(t: String, ready: bool) -> void:
	_upd_msg = t
	_upd_ready = ready
	if is_instance_valid(_upd_text):
		_upd_text.text = t
		_restart.visible = ready

func draw() -> void:
	for c in _root.get_children():
		_root.remove_child(c); c.queue_free()
	var title := UiKit.label("The Dragon Legend", "HeaderLarge")
	title.add_theme_font_size_override("font_size", 64)
	UiKit.tint(title, "font_color", "accent")
	title.add_theme_constant_override("outline_size", 10)
	UiKit.tint(title, "font_outline_color", "on_accent")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)
	var tag := UiKit.label("Create a fighter, then take on the story.")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_constant_override("outline_size", 5)
	UiKit.tint(tag, "font_outline_color", "on_accent")
	_root.add_child(tag)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var center := CenterContainer.new()
	center.add_child(grid)
	_root.add_child(center)
	var slots: Array = SaveStore.list_slots()
	for i in SaveStore.SLOTS:
		grid.add_child(_card(slots[i] if i < slots.size() else null, i))
	var bottom := PanelContainer.new()   # the footer rows on a strip, readable over the title world in every style
	UiKit.style_panel(bottom, "strip")
	bottom.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_root.add_child(bottom)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	bottom.add_child(rows)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(UiKit.button("Server",func() -> void: add_child(ServerMenu.new(main)),true))
	foot.add_child(UiKit.button("Save codes", func() -> void: _codes = not _codes; draw()))
	foot.add_child(UiKit.button("Settings", func() -> void:
		var pm := PauseMenu.new(main, true)
		pm.name = "Settings"
		add_child(pm)))
	foot.add_child(UiKit.button("Quit", func() -> void:
		main.call("_exit_watchdog")
		main.get_tree().quit()))
	var ver := UiKit.label("   v" + GameVersion.current(), "Muted")
	foot.add_child(ver)
	rows.add_child(foot)
	var upd := HBoxContainer.new()
	upd.alignment = BoxContainer.ALIGNMENT_CENTER
	_upd_text = UiKit.label(_upd_msg, "Muted")
	upd.add_child(_upd_text)
	_restart = UiKit.button("Restart now", func() -> void: Updater.restart(), true)
	_restart.visible = _upd_ready
	upd.add_child(_restart)
	if Updater.choice() == "":   # first run: ask before the game contacts anyone
		_upd_text.text = "Updates: the game can ask GitHub whether a newer version exists (GitHub sees your IP address; no player data is sent)."
		upd.add_child(UiKit.button("Check for updates", func() -> void: Updater.set_choice("on"); _upd_msg = ""; Updater.check(); draw(), true))
		upd.add_child(UiKit.button("Not now", func() -> void: Updater.set_choice("off"); _upd_msg = ""; draw()))
	elif Updater.choice() == "off":
		upd.add_child(UiKit.button("Check for updates", func() -> void: Updater.set_choice("on"); Updater.check(); draw()))
	elif _offered != "" and not _upd_ready:
		upd.add_child(UiKit.button("Download v%s" % _offered, func() -> void: _offered = ""; Updater.download(), true))
	rows.add_child(upd)
	var hint := UiKit.label("WASD walk · tap Shift to run · mouse look · Space jump · Esc pause", "Muted")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(hint)
	if _codes:
		_root.add_child(SaveCodePanel.new(func() -> void: _codes = false; draw()))

func _card(slot: Variant, i: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(236, 168)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UiKit.label("Slot %d" % (i + 1), "Muted"))
	if not (slot is Dictionary):
		v.add_child(UiKit.label("Empty slot", "HeaderMedium"))
		v.add_child(UiKit.label("—", "Muted"))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
		v.add_child(UiKit.button("Create fighter", func() -> void: main.call("open_creator", i), true))
		return p
	var race: Dictionary = Data.races.get(str(slot.get("race", "")), {})
	v.add_child(UiKit.label(str(race.get("name", slot.get("race", "?"))), "HeaderMedium"))
	v.add_child(UiKit.label("Level %d" % int(slot.get("level", 1))))
	v.add_child(UiKit.label("Played %s" % _duration(float(slot.get("playTime", 0.0))), "Muted"))
	var sp2 := Control.new(); sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp2)
	var actions := HBoxContainer.new()
	v.add_child(actions)
	if _confirming == i:
		v.add_child(UiKit.label("Delete this fighter for good?", "", true))
		actions.add_child(UiKit.button("Delete", func() -> void:
			_confirming = -1; SaveStore.delete_slot(i); draw()))
		actions.add_child(UiKit.button("Cancel", func() -> void: _confirming = -1; draw()))
	else:
		actions.add_child(UiKit.button("Play", func() -> void: main.call("start_game", i), true))
		actions.add_child(UiKit.button("Delete", func() -> void: _confirming = i; draw()))
	return p

## Top-right "Events" button (a dot when an event is live or starts within 7 days): every event, its dates, how to
## get there and what's new (EventMap rows/cards; works with no save loaded, so no Go/Travel here).
var events_panel: Control
func _events_button() -> void:
	var b := UiKit.button("Events", open_events, true)
	b.name = "EventsButton"
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -150; b.offset_right = -24; b.offset_top = 20; b.offset_bottom = 64
	add_child(b)
	if EventMap.any_soon():
		var dot := UiKit.label("●")
		dot.name = "Badge"
		dot.add_theme_color_override("font_color", EventMap.PIN_LIVE)
		dot.add_theme_font_size_override("font_size", 26)
		dot.add_theme_constant_override("outline_size", 6)
		dot.add_theme_color_override("font_outline_color", Color.WHITE)
		dot.position = Vector2(104, -20)
		b.add_child(dot)
		b.tooltip_text = "An event is on now or starting soon"

func open_events() -> void:
	if is_instance_valid(events_panel):
		events_panel.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.03, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	events_panel = shade
	add_child(shade)
	var panel := PanelContainer.new()
	UiKit.style_panel(panel, "menu")
	panel.anchor_left = 0.5; panel.anchor_right = 0.5; panel.anchor_top = 0.06; panel.anchor_bottom = 0.94
	panel.offset_left = -440; panel.offset_right = 440
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	var title := UiKit.label("Events", "HeaderLarge")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := UiKit.button("Close", func() -> void: shade.queue_free())
	top.add_child(close)
	v.add_child(top)
	v.add_child(UiKit.label("Every event in the game: when it runs, where it starts and what's new. Load a fighter to set a waypoint from the Adventurers' Guild map.", "Muted", true))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var rs := EventMap.rows(null)
	if rs.is_empty():
		list.add_child(UiKit.label("No events right now. Check back soon.", "Muted", true))
	for r: Dictionary in rs:
		list.add_child(EventMap.card(r, true))
	if is_inside_tree():
		close.grab_focus.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if is_instance_valid(events_panel) and e.is_action_pressed("ui_cancel"):
		events_panel.queue_free()
		get_viewport().set_input_as_handled()

static func _duration(seconds: float) -> String:
	var m := int(seconds / 60.0)
	return "%dh %02dm" % [m / 60, m % 60] if m >= 60 else "%d min" % m

class SaveCodePanel extends PanelContainer:
	var _edit: TextEdit
	var _msg: Label
	var _confirm := false
	var _done: Callable
	func _init(done: Callable) -> void:
		_done = done
		var v := VBoxContainer.new(); add_child(v)
		v.add_child(UiKit.label("Save codes", "HeaderMedium"))
		v.add_child(UiKit.label("A save code carries all ten fighters. Copy it somewhere safe, or paste one in to restore. Codes from the web version work too.", "Muted", true))
		_edit = TextEdit.new(); _edit.custom_minimum_size = Vector2(760, 90); _edit.placeholder_text = "Paste a save code here…"
		_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		v.add_child(_edit)
		var row := HBoxContainer.new(); v.add_child(row)
		row.add_child(UiKit.button("Show my code", func() -> void:
			_edit.text = SaveStore.export_code(); _edit.select_all(); _msg.text = "Code ready. Copy it somewhere safe."))
		row.add_child(UiKit.button("Copy", func() -> void:
			DisplayServer.clipboard_set(_edit.text); _msg.text = "Copied to the clipboard."))
		var imp := UiKit.button("Import", func() -> void: pass)
		imp.pressed.connect(func() -> void:
			if not _confirm:
				_confirm = true; imp.text = "Import anyway"; _msg.text = "Importing replaces all ten slots. Click again to confirm."
				return
			var r := SaveStore.import_code(_edit.text)
			_msg.text = "Save restored." if r.get("ok", false) else str(r.get("error", "That code didn't work."))
			if r.get("ok", false) and _done.is_valid(): _done.call())
		row.add_child(imp)
		_msg = UiKit.label("", "Muted"); v.add_child(_msg)
