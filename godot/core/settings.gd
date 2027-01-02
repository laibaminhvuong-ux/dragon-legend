extends Node
# Autoload "Settings": player settings saved apart from characters (port of web/src/core/settings.js).
# UI writes with set_value(); systems read with get_value() and listen to `changed`.

signal changed(key: String, value: Variant)

const PATH := "user://settings.json"
const SCHEMA := {
	"quality": {"default": "medium", "options": ["low", "medium", "high"]},
	"masterVolume": {"default": 0.8, "min": 0.0, "max": 1.0},
	"musicVolume": {"default": 0.6, "min": 0.0, "max": 1.0},
	"sfxVolume": {"default": 0.8, "min": 0.0, "max": 1.0},
	"voiceVolume": {"default": 0.9, "min": 0.0, "max": 1.0},
	"mouseSensitivity": {"default": 1.0, "min": 0.1, "max": 3.0},
	"invertY": {"default": false, "type": "bool"},
	"cameraZoom": {"default": 1.0, "min": 0.35, "max": 2.6},
	"showFps": {"default": false, "type": "bool"},
	"voices": {"default": true, "type": "bool"},
	"fullscreen": {"default": false, "type": "bool"},
	# off by default (perf, 2026-11-05): VSync locks the game to the display's refresh, and the user's display runs at 30 Hz
	"vsync": {"default": false, "type": "bool"},
	# the anime look for every character: cel shading, ink outline, loose cloth (Fighter.cel_for); off = the earlier lit look
	"animeShading": {"default": true, "type": "bool"},
	# story and boss cutscenes (PlayUi.play_scene); off = none play, they still count as seen
	"storyScenes": {"default": true, "type": "bool"},
	# photosensitivity: no impact frames or full-screen flashes, half the camera shake (FxScreen.reduced)
	"reduceFlashes": {"default": false, "type": "bool"},
	# game-wide UI look (UiStyle.STYLES): 1 Arena Edge, 2 Sky Scroll, 3 Neon Ki; anything else falls back to 1
	"uiStyle": {"default": 1, "options": [1, 2, 3]},
	# the aura (and lightning) of your current form is drawn (key H); looks only, co-op partners see your choice
	"auraShown": {"default": true, "type": "bool"},
	# overrides on top of Controls' defaults: { action: [ "key:<physical keycode>" | "mouse:<button>" ] }
	"bindings": {"default": {}, "type": "dict"},
	# co-op servers the player ticked "don't ask again" for: { server key: true } (CoopConsent). Nothing else is remembered.
	"coopTrusted": {"default": {}, "type": "dict"},
	# "" = never asked, "on" = the title screen may ask GitHub for the latest release, "off" = never (Updater.choice)
	"updateCheck": {"default": "", "type": "enum", "options": ["", "on", "off"]},
}
var path := PATH
var _values: Dictionary = {}

func _ready() -> void:
	load_file()
	apply_display()

## VSync on: lock to the display. Off: up to 120 fps (keeps laptops cool) — smoother input on a slow display.
func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var on := bool(get_value("vsync"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if on else 120

func load_file() -> void:
	var saved: Variant = null
	if FileAccess.file_exists(path):
		saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	var d: Dictionary = saved if saved is Dictionary else {}
	for k: String in SCHEMA:
		_values[k] = sanitize(k, d[k]) if d.has(k) else SCHEMA[k].default

static func sanitize(key: String, value: Variant) -> Variant:
	var s: Dictionary = SCHEMA.get(key, {})
	if s.is_empty():
		return null
	if s.has("options"):
		if value is float and s.default is int and value == floorf(value):
			value = int(value)   # JSON numbers load as floats
		return value if (s.options as Array).has(value) else s.default
	if s.get("type", "") == "bool":
		return value if value is bool else s.default
	if s.get("type", "") == "dict":
		return (value as Dictionary).duplicate(true) if value is Dictionary else {}
	if value is float or value is int:
		return clampf(float(value), float(s.min), float(s.max))
	return s.default

func get_value(key: String) -> Variant:
	if _values.is_empty():
		load_file()   # read before _ready (headless tools/tests)
	return _values.get(key)

func set_value(key: String, value: Variant) -> Variant:
	if not SCHEMA.has(key):
		push_error("Settings: unknown setting '%s'" % key)
		return null
	_values[key] = sanitize(key, value)
	_save()
	changed.emit(key, _values[key])
	if key == "vsync":
		apply_display()
	if key == "uiStyle":
		UiKit.apply_style(int(_values[key]))
	return _values[key]

func reset() -> void:
	for k: String in SCHEMA:
		_values[k] = SCHEMA[k].default.duplicate(true) if SCHEMA[k].default is Dictionary else SCHEMA[k].default
		changed.emit(k, _values[k])
	_save()
	apply_display()
	UiKit.apply_style(int(_values.uiStyle))

func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_values, "\t"))
