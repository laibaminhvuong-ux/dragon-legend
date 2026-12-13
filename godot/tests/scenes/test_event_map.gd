extends TestCase
# The guild's Event Map screen builds headless against a real session: lists every event with its state and
# buttons, Go sets the waypoint and closes, the map table in Amber City opens it with interact, the world map links it.

var _old := ""

func _setup() -> PlayUi:
	_old = SaveStore.path
	SaveStore.path = "user://test_event_map_profile.json"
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
	RuleSeason.force = false

func test_event_map_lists_events_and_go_sets_the_waypoint() -> void:
	RuleSeason.force = true
	var u := _setup()
	u.events.open()
	ok(u.events.is_open and u.play.is_frozen(), "open, game paused")
	var texts := u.events._list.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	for name: String in ["Winter Festival", "Rift Patrol"]:
		ok(texts.has(name), name + " listed")
	ok(texts.any(func(t: String) -> bool: return t.contains("Live now")), "the festival is live")
	ok(texts.any(func(t: String) -> bool: return t.contains("main story")), "Rift Patrol says when it opens")
	var buttons := u.events._list.find_children("*", "Button", true, false)
	var go: Array = buttons.filter(func(b: Button) -> bool: return b.text == "Go")
	eq(go.size(), 2, "a Go button per event")
	ok(not go[0].disabled and go[1].disabled, "live event can be guided to, the locked one cannot")
	ok(u.events._map.get_parent().visible and u.events._map.texture != null, "Earth drawn with the pins")
	go[0].pressed.emit()
	ok(not u.events.is_open and not u.play.is_frozen(), "Go closes the map")
	eq(str(u.play.story.navigation().kind), "event", "the waypoint leads to the event")
	u.events.open()
	buttons = u.events._list.find_children("*", "Button", true, false)
	var stop: Array = buttons.filter(func(b: Button) -> bool: return b.text == "Stop guiding")
	eq(stop.size(), 1, "the guided event shows Stop")
	stop[0].pressed.emit()
	ok(not u.play.story.state.flags.has("eventGuide"), "stopped")
	u.events.close()
	_done(u)

func test_the_map_table_and_the_world_map_open_it() -> void:
	var u := _setup()
	var g: Dictionary = RuleTables.table("guild")
	var at: Dictionary = u.play.game.zone.place_in(str(g.zone), float(g.map.x) + 1.5, float(g.map.z))
	ok(not u.near_guild_map(), "no prompt away from the hall")
	u.play.game.player.pos = Vector3(float(at.x), u.play.game.zone.height_at(float(at.x), float(at.z)), float(at.z))
	ok(u.near_guild_map(), "at the map table")
	u.input.press("interact")
	ok(u.handle_input(), "interact")
	ok(u.events.is_open, "the table opens the Event Map")
	u.input.end_tick()
	u.input.press("pause")
	u.handle_input()
	ok(not u.events.is_open and not u.play.is_frozen(), "Esc closes it")
	u.input.end_tick()
	u.map.open()
	u.map.open_events.call()
	ok(not u.map.is_open and u.events.is_open, "the world map's Event Map button switches over")
	u.events.close()
	_done(u)
