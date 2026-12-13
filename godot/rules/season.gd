class_name RuleSeason
extends RefCounted
# Seasonal events (0.0.9: the Winter Festival). The single source of truth for "is event X on": its window in data
# events.json ({from: [month, day], to: [month, day]}, local date, inclusive, may wrap the new year). Everything
# event-only asks active(): NPC/quest rows with `event`, the event landmarks RuleZone adds, the gift hunt.
# Dev/test override: launch with `-- --xmas=on|off` (any event id works: --<id>=on|off), or set RuleSeason.force.

static var force: Variant = null   # null: the date decides; true/false: every event on/off (tests, screenshots)
static var _args: Variant = null

static func active(id: String = "xmas", date: Dictionary = {}) -> bool:
	if force != null:
		return bool(force)
	var arg := _arg(id)
	if arg != "":
		return arg in ["on", "1", "true"]
	if date.is_empty():   # today's answer, cached for a minute: rules ask this per NPC/quest row every frame
		var now := Time.get_ticks_msec()
		var hit: Variant = _today.get(id)
		if hit == null or now - int(hit[0]) > 60000:
			_today[id] = [now, active(id, Time.get_date_dict_from_system())]
		return bool(_today[id][1])
	var ev: Variant = _events().get(id)
	if not ev is Dictionary:
		return false
	if not (ev as Dictionary).has("from"):   # no window: always on (story events such as Rift Patrol)
		return true
	return in_window(int(date.month), int(date.day), ev.from, ev.to)
static var _today: Dictionary = {}   # event id -> [ticks msec, on]

## True when month/day lies in [from, to] (inclusive); a window whose end is before its start wraps the new year.
static func in_window(month: int, day: int, from: Array, to: Array) -> bool:
	var k := month * 100 + day
	var a := int(from[0]) * 100 + int(from[1])
	var b := int(to[0]) * 100 + int(to[1])
	return (k >= a and k <= b) if a <= b else (k >= a or k <= b)

## The event's decorations for one area (area-local landmark rows), [] when the event is off.
static func landmarks(zone_id: String, id: String = "xmas") -> Array:
	if not active(id):
		return []
	return (_events().get(id, {}) as Dictionary).get("landmarks", {}).get(zone_id, [])

## Whether a data row (npc, quest) with an optional `event` field is in season.
static func row_on(row: Dictionary) -> bool:
	return not row.has("event") or active(str(row.event))

static func _events() -> Dictionary:
	var t: Variant = RuleTables.table("events")
	return t if t is Dictionary else {}

static func _arg(id: String) -> String:
	if _args == null:
		_args = {}
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--") and a.contains("="):
				_args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return str((_args as Dictionary).get(id, ""))
