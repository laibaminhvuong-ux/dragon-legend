class_name EventMap
extends Control
# The Event Map (the Adventurers' Guild map table in Amber City, the pause menu and the world map): every special
# event in data events.json with its dates or unlock state, where it starts, what it is about and its rewards.
# Go points the waypoint at the event's start (RuleStory.guide_event: HUD arrow, world map pin) until you get there;
# Travel uses the existing travel (RuleStory.event_travel: same-planet flight or a map load, only to areas you have
# unlocked; Rift Patrol opens the Time Nexus gate). On a planet map the left side shows it with a pin per event here.

signal opened
signal closed

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const PIN_LIVE := Color(1.0, 0.35, 0.3)
const PIN_STORY := Color(0.72, 0.48, 1.0)
const PIN_OFF := Color(0.6, 0.62, 0.68)

var play: PlaySession
var is_open := false
var _panel: PanelContainer
var _list: VBoxContainer
var _map: TextureRect
var _overlay: Control
var _tex_for := ""

func _init(p: PlaySession) -> void:
	play = p
	name = "EventMap"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_box(Color(0.07, 0.06, 0.05, 0.96), 14))
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5; _panel.anchor_top = 0.5; _panel.anchor_bottom = 0.5
	_panel.offset_left = -560; _panel.offset_right = 560; _panel.offset_top = -330; _panel.offset_bottom = 330
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var top := HBoxContainer.new()
	var title := UiKit.label("Adventurers' Guild · Event Map", "HeaderLarge")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UiKit.button("Close", close))
	v.add_child(top)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	var left := VBoxContainer.new()
	h.add_child(left)
	var box := Control.new()
	box.custom_minimum_size = Vector2(340, 340)
	left.add_child(box)
	_map = TextureRect.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	box.add_child(_map)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_pins)
	box.add_child(_overlay)
	left.add_child(UiKit.label("Red pin: live event · purple: story event · grey: not open yet", "Muted", true))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_panel.visible = false

func open() -> void:
	if not is_open:
		is_open = true
		opened.emit()
	_panel.visible = true
	_picture()
	_build()

func close() -> void:
	if not is_open:
		return
	is_open = false
	_panel.visible = false
	closed.emit()

## One row per event (data order): id, name, live, locked, when (dates / unlock text), where (planet · area · NPC),
## start, description, rewards, route (how to get there), news, guiding (the waypoint points at it now). story may be
## null (the title screen's Events panel, no save loaded): the Rift Patrol then shows its unlock text.
static func rows(story: RuleStory, date: Dictionary = {}) -> Array:
	var today: Dictionary = date if not date.is_empty() else Time.get_date_dict_from_system()
	var events: Variant = RuleTables.table("events")
	var npcs := {}
	for n: Dictionary in RuleTables.table("npcs"):
		npcs[str(n.id)] = n
	var characters: Dictionary = RuleTables.table("characters")
	var zones: Dictionary = RuleTables.table("zones")
	var out: Array = []
	for id: String in (events as Dictionary if events is Dictionary else {}):
		var ev: Dictionary = events[id]
		var gd: Dictionary = ev.get("guide", {})
		if gd.is_empty():
			continue
		var live := false
		var locked := false
		var when := ""
		if str(ev.get("unlock", "")) == "rift":
			var rift: RuleRiftPatrol = story.game().rift if story != null else null
			live = rift != null and rift.available()
			locked = not live
			when = "Open any time · story event" if live else str(gd.get("locked", "Not open yet."))
		elif ev.has("from"):
			live = RuleSeason.active(id) if date.is_empty() else RuleSeason.active(id, date)
			when = ("Live now · until %s" % day_text(ev.to)) if live else "Starts %s · %s" % [day_text(ev.from), _in_days(days_until(ev.from, today))]
		else:
			live = true
			when = "Open now"
		var zone_id := str(gd.get("zone", ""))
		var who := ""
		var n: Variant = npcs.get(str(gd.get("npc", "")))
		if n is Dictionary:
			who = str(characters.get(str(n.who), {}).get("name", ""))
		elif str(gd.get("npc", "")) == "rift_recruiter":
			who = str(characters.get("archivist_tem", {}).get("name", ""))
		var z: Dictionary = zones.get(zone_id, {})
		var area := str(z.get("name", zone_id))
		var where := (str(z.planet) + " · " if str(z.get("planet", "")) not in ["", area] else "") + area
		out.append({"id": id, "name": str(ev.get("name", id)), "story": str(ev.get("kind", "")) == "story", "live": live, "locked": locked,
			"when": when, "where": where + (" · " + who if who != "" else ""), "zone": zone_id, "start": str(gd.get("start", "")),
			"description": str(gd.get("description", "")), "rewards": gd.get("rewards", []), "route": str(gd.get("route", "")),
			"news": gd.get("news", []), "soon": not live and ev.has("from") and days_until(ev.from, today) <= 7,
			"guiding": story != null and str(story.state.flags.get("eventGuide", "")) == id})
	return out

## Live or starting within 7 days (the title screen's Events badge).
static func any_soon(date: Dictionary = {}) -> bool:
	return rows(null, date).any(func(r: Dictionary) -> bool: return (r.live and not r.story) or r.soon)

## One event's card: dates, where, description, rewards, how to start; full adds the route and the news (title screen).
static func card(r: Dictionary, full := false) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UiKit.panel_box(Color(0.13, 0.11, 0.09, 0.95) if r.live else Color(0.1, 0.1, 0.11, 0.9), 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	c.add_child(v)
	var head := HBoxContainer.new()
	var t := UiKit.label(str(r.name), "HeaderMedium")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var w := UiKit.label(str(r.when))
	w.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if r.live else Color(0.8, 0.82, 0.88))
	head.add_child(w)
	v.add_child(head)
	v.add_child(UiKit.label("Where: " + str(r.where), "Muted"))
	v.add_child(UiKit.label(str(r.description), "", true))
	if not (r.rewards as Array).is_empty():
		v.add_child(UiKit.label("Rewards: " + " · ".join(PackedStringArray(r.rewards)), "Muted", true))
	if str(r.start) != "":
		v.add_child(UiKit.label("Start: " + str(r.start), "Muted", true))
	if full and str(r.route) != "":
		v.add_child(UiKit.label("How to get there: " + str(r.route), "Muted", true))
	if full and not (r.news as Array).is_empty():
		v.add_child(UiKit.label("What's new", "HeaderSmall"))
		for line: Variant in r.news:
			v.add_child(UiKit.label("• " + str(line), "", true))
	return c

static func day_text(md: Array) -> String:
	return "%s %d" % [MONTHS[clampi(int(md[0]) - 1, 0, 11)], int(md[1])]

## Whole days from `today` ({year, month, day}) to the next [month, day] (0 = today).
static func days_until(md: Array, today: Dictionary) -> int:
	var now := Time.get_unix_time_from_datetime_dict({"year": int(today.get("year", 2000)), "month": int(today.month), "day": int(today.day)})
	var year := int(today.get("year", 2000))
	var t := Time.get_unix_time_from_datetime_dict({"year": year, "month": int(md[0]), "day": int(md[1])})
	if t < now:
		t = Time.get_unix_time_from_datetime_dict({"year": year + 1, "month": int(md[0]), "day": int(md[1])})
	return int(round((t - now) / 86400.0))

static func _in_days(n: int) -> String:
	return "today" if n <= 0 else "tomorrow" if n == 1 else "in %d days" % n

func go(id: String) -> void:
	if play.story.guide_event(id):
		Events.emit_named("notify", {"text": "Waypoint set. Follow the marker."})
		close()
	else:
		Events.emit_named("notify", {"text": "No route to that event from here."})

func stop() -> void:
	play.story.stop_event_guide()
	_build()

func travel(id: String) -> void:
	var err: Variant = play.story.event_travel(id)
	if err is String:
		Events.emit_named("notify", {"text": err})
		return
	close()

func _build() -> void:
	for c in _list.get_children():
		_list.remove_child(c); c.queue_free()
	var rs := rows(play.story)
	if rs.is_empty():
		_list.add_child(UiKit.label("No events on the map right now. Check back soon.", "Muted", true))
	for r: Dictionary in rs:
		var c := card(r)
		var v: VBoxContainer = c.get_child(0)
		var actions := HBoxContainer.new()
		if r.guiding:
			actions.add_child(UiKit.label("Waypoint set ✓  "))
			actions.add_child(UiKit.button("Stop guiding", stop))
		else:
			var g := UiKit.button("Go", go.bind(str(r.id)), r.live)
			g.disabled = not r.live
			actions.add_child(g)
		var tr := UiKit.button("Enter the Time Nexus" if r.story else "Travel there", travel.bind(str(r.id)))
		tr.disabled = not r.live
		actions.add_child(tr)
		v.add_child(actions)
		_list.add_child(c)
	_overlay.queue_redraw()

## The loaded map's picture (planet maps only: single areas show the list alone).
func _picture() -> void:
	var zone: RuleZone = play.game.zone
	var planet := zone is RulePlanet and play.world != null and play.world.has_node("Terrain")
	_map.get_parent().visible = planet
	if not planet or _tex_for == str(zone.id):
		return
	_map.texture = ImageTexture.create_from_image(WorldMap.picture(play.world.get_node("Terrain").get_meta("grid"), zone))
	_tex_for = str(zone.id)

func _to_map(x: float, z: float) -> Vector2:
	var half: float = float(play.game.zone.size) / 2.0
	var s := _overlay.size
	return Vector2((x + half) / (half * 2.0) * s.x, (half - z) / (half * 2.0) * s.y)

func _draw_pins() -> void:
	if not is_open or play.game == null:
		return
	var zone: RuleZone = play.game.zone
	var font := get_theme_default_font()
	for r: Dictionary in rows(play.story):
		if not zone.has_region(str(r.zone)):
			continue
		var gd: Dictionary = RuleTables.table("events")[r.id].guide
		var p: Dictionary = zone.place_in(str(r.zone), float(gd.x), float(gd.z))
		var m := _to_map(float(p.x), float(p.z))
		var c: Color = (PIN_STORY if r.story else PIN_LIVE) if r.live else PIN_OFF
		_overlay.draw_circle(m, 8, c)
		_overlay.draw_arc(m, 12, 0, TAU, 24, Color(1, 1, 1, 0.9), 2)
		_overlay.draw_string_outline(font, m + Vector2(14, 5), str(r.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.85))
		_overlay.draw_string(font, m + Vector2(14, 5), str(r.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	var me := _to_map(play.game.player.pos.x, play.game.player.pos.z)
	_overlay.draw_circle(me, 6, Color(0.3, 0.8, 1.0))
	_overlay.draw_arc(me, 9, 0, TAU, 20, Color.WHITE, 2)

## Gamepad / keyboard confirm on the focused button.
func activate() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f is Button and _list.is_ancestor_of(f):
		(f as Button).pressed.emit()
