extends TestCase
# Instant Transfer picker (the I key) in a real session, and the title screen's Events button + panel (no save).

var _old := ""

func _setup() -> PlayUi:
	_old = SaveStore.path
	SaveStore.path = "user://test_transfer_profile.json"
	SaveStore.delete_slot(0)
	SaveStore.create_slot(0, RuleSchema.new().default_look("Human"))
	var gi := GameInput.new()
	var p := PlaySession.new()
	p.add_child(gi)
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	ok(p.start(0, gi, "low"), "session")
	var u := PlayUi.new(p, gi)
	p.add_child(u)
	return u

func _done(u: PlayUi) -> void:
	var p := u.play
	p.shutdown()
	p.get_parent().remove_child(p)
	p.free()
	SaveStore.delete_slot(0)
	SaveStore.path = _old

func test_the_picker_waits_for_the_story_then_lists_the_objective_first() -> void:
	var u := _setup()
	u.input.press("instant_transfer")
	ok(u.handle_input(), "I is a UI key")
	ok(not u.transfer.is_open and not u.play.is_frozen(), "not learned yet: no picker")
	u.input.end_tick()
	u.play.game.slot.moves.append("InstantTransmission")
	u.input.press("instant_transfer")
	u.handle_input()
	ok(u.transfer.is_open and u.play.is_frozen(), "learned: open, game paused")
	var rows: Array = u.transfer.rows()
	ok(not rows.is_empty() and str(rows[0].key) == "objective", "the objective first")
	var texts := u.transfer._list.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	ok(texts.has("Next objective") and texts.has("Places"), "grouped")
	var stars: Array = u.transfer._list.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "☆")
	ok(not stars.is_empty(), "stars on the other rows")
	stars[stars.size() - 1].pressed.emit()
	ok(u.transfer._list.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Favourites"), "a pinned row gets its own group")
	u.input.end_tick()
	u.input.press("pause")
	u.handle_input()
	ok(not u.transfer.is_open and not u.play.is_frozen(), "Esc closes it")
	u.input.end_tick()
	u.transfer.open()
	u.transfer.activate()   # I again / Enter with nothing focused (headless): the objective
	ok(not u.transfer.is_open, "goes and closes")
	ok(not u.play.story.transfer_pending.is_empty(), "the jump is on its way")
	_done(u)

func test_events_button_on_the_title_screen_works_without_a_save() -> void:
	var host := Node.new()
	var s := SlotSelect.new(host)
	ok(s.find_child("EventsButton", true, false) is Button, "Events button")
	s.open_events()
	var labels: Array = s.events_panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	for id: String in RuleTables.table("events"):
		var ev: Dictionary = RuleTables.table("events")[id]
		ok(labels.has(str(ev.name)), "%s listed" % ev.name)
		ok(labels.any(func(t: String) -> bool: return t.contains(str(ev.guide.route))), "%s: how to get there" % ev.name)
		for line: String in ev.guide.get("news", []):
			ok(labels.has("• " + line), "%s news: %s" % [ev.name, line])
	ok(labels.has("What's new"))
	ok(labels.any(func(t: String) -> bool: return t.begins_with("Where: Earth · Snowpeak Village")), "planet · area · NPC")
	ok(not s.events_panel.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text in ["Go", "Travel there"]), "info only")
	ok(EventMap.any_soon({"year": 2026, "month": 12, "day": 10}), "badge: starts within 7 days")
	ok(not EventMap.any_soon({"year": 2026, "month": 7, "day": 1}), "no badge in summer")
	s.free(); host.free()

func test_ki_marks_section_place_rename_delete() -> void:
	var u := _setup()
	u.play.game.slot.moves.append("InstantTransmission")
	u.transfer.open()
	var place: Button = u.transfer._list.find_child("PlaceMark", true, false)
	ok(place != null and not place.disabled, "Place Ki Mark here")
	place.pressed.emit()
	eq(u.play.story.ki_marks().size(), 1)
	var labels: Array = u.transfer._list.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	ok(labels.has("Ki Marks  1/3"), "its own section")
	eq(str(u.transfer.rows()[1].group), "mark", "right under the objective")
	var edit: Button = u.transfer._list.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "✎")[0]
	edit.pressed.emit()
	var field: LineEdit = u.transfer._list.find_child("MarkName", true, false)
	ok(field != null, "a name field")
	field.text_submitted.emit("Training rock")
	eq(str(u.play.story.ki_marks()[0].name), "Training rock")
	u.transfer._list.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "✕")[0].pressed.emit()
	eq(u.play.story.ki_marks().size(), 0, "deleted")
	u.transfer.close()
	_done(u)

func test_event_notice_shows_once_and_go_now_sets_off() -> void:
	var u := _setup()
	RuleSeason.force = true
	u.play.game.slot.moves.append("InstantTransmission")
	u._notice_wait = 0.0
	u._check_event_notice(0.1)
	ok(u.notice.is_open and u.play.is_frozen(), "the notice, game paused")
	ok(u.notice._title.text.contains("has started"))
	u.notice.go_now()
	ok(not u.notice.is_open and not u.play.is_frozen(), "closed")
	ok(not u.play.story.transfer_pending.is_empty(), "Instant Transfer on its way")
	u._notice_wait = 0.0
	u._check_event_notice(0.1)
	ok(not u.notice.is_open, "never twice for the same run")
	RuleSeason.force = false
	_done(u)

func test_world_map_ki_mark_pins_ask_then_transfer() -> void:
	var u := _setup()
	u.play.game.slot.moves.append("InstantTransmission")
	eq(u.play.story.place_ki_mark(), null)
	u.play.story.place_ki_mark()
	u.play.game.slot.loadout.kiMarks[1].map = "namek"   # a mark on another map: shown on that map's view only
	var p: Vector3 = u.play.game.player.pos
	u.play.game.player.pos = Vector3(p.x + 90.0, p.y, p.z + 30.0)
	u.map.open()
	var pin: Button = u.map._pins.find_child("MarkPin0", true, false)
	ok(pin != null, "a pin for the mark on this map")
	ok(u.map._pins.find_child("MarkPin1", true, false) == null, "none for the other map's mark")
	eq(pin.tooltip_text, str(u.play.story.ki_marks()[0].name), "its name on hover")
	pin.pressed.emit()
	ok(u.map._confirm.visible and u.map._confirm_text.text.begins_with("Transfer to"), "asks first")
	(u.map._confirm.find_child("ConfirmGo", true, false) as Button).pressed.emit()
	ok(not u.map.is_open and not u.play.is_frozen(), "the map closes")
	ok(not u.play.story.transfer_pending.is_empty(), "the jump is on its way")
	u.play.game.slot.moves.erase("InstantTransmission")
	u.map.open()
	eq(u.map._pins.get_child_count(), 0, "no pins before Instant Transfer is learned")
	u.map.close()
	_done(u)

class FakeRoom extends RefCounted:
	var rows: Array = []
	func teammates(_id: String) -> Array: return rows

func test_call_teammates_row_and_the_summon_card() -> void:
	var u := _setup()
	u.play.game.slot.moves.append("InstantTransmission")
	u.transfer.open()
	ok(u.transfer._list.find_child("CallMates", true, false) == null, "alone: no Call teammates")
	u.transfer.close()
	var r := FakeRoom.new()
	r.rows = [{"id": "friend:a", "name": "Mira", "map": str(u.play.game.zone.id), "zone": u.play.story.here(), "level": 9, "x": 0.0, "z": 0.0}]
	u.play.game.combat.party = weakref(r)
	u.transfer.open()
	var call: Button = u.transfer._list.find_child("CallMates", true, false)
	ok(call != null, "co-op: Call teammates under the Teammates heading")
	u.play.game.combat.party = null
	u.transfer.close()
	Events.emit_named("summon", {"from": "friend:a", "name": "Mira", "seconds": 20})
	ok(u.summon.is_open() and u.summon._line.text == "Mira is calling you", "the card")
	u.summon.refresh(5.0)
	ok(u.summon.is_open() and u.summon._hint.text.contains("15 s"), "counts down")
	u.summon.refresh(16.0)
	ok(not u.summon.is_open(), "expires after 20 s")
	Events.emit_named("summon", {"from": "friend:a", "name": "Mira", "seconds": 20})
	u.input.press("pause")
	ok(u.handle_input(), "Esc is used by the card")
	ok(not u.summon.is_open() and not u.play.paused, "Not now, and no pause menu")
	u.input.end_tick()
	_done(u)

func test_one_sound_for_an_error_toast_and_hp_text_fits() -> void:
	var u := _setup()
	UiKit._error_ms = -100000
	ok(not UiKit.skip_sound("toast"), "a plain toast sounds")
	UiKit.sfx(u, "error")
	ok(UiKit.skip_sound("toast"), "the error's own toast stays quiet")
	UiKit._error_ms = -100000
	UiKit.apply_style(3)
	u.play.game.player.health = 10095.0
	u.play.game.player.maxHealth = 10095.0
	u.hud.update_hud(0.016)
	var font := u.hud._hp_text.get_theme_font("font")
	var size := u.hud._hp_text.get_theme_font_size("font_size")
	var w := font.get_string_size(u.hud._hp_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ok(w <= u.hud._hp.custom_minimum_size.x * 0.36, "5-digit HP fits (%d px at %d)" % [w, size])
	UiKit.apply_style(1)
	_done(u)
