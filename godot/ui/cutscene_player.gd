class_name CutscenePlayer
extends Control
# Cutscenes: letterbox bars, the speaker's name and line typed out with their voice, staged by SceneStage (the
# game's own models walk, face, gesture, power up and clash; camera shots). The game is frozen while it plays (idle
# animation keeps going). Jump / Interact / click = next line (or finish typing), Pause = skip this scene, Menu = skip
# every queued scene (PlayUi.scene_queue). A fight scene hands over to the real fight with a short camera blend.

const CPS := 55.0
var scene: Dictionary = {}
var typed := 0.0
var cut := true
var actor: Callable          # speaker -> {pos: Vector3, scale: float} or {}
var on_end: Callable
var _who: Label
var _line: Label
var _hint: Label
var _top: ColorRect
var _bottom: ColorRect
var host: Object                 # PlaySession: the stage poses its fighters (null: camera and text only)
var stage: SceneStage
var more := 0:                   # scenes queued after this one (the hint offers "skip all")
	set(v):
		more = v
		if active: _hint.text = _hint_text()
var skipped_all := false
var lines_shown := 0
var _flash: ColorRect
var _blend_from := Transform3D.IDENTITY
var _blend_left := 0.0
const BLEND := 0.7

func _init() -> void:
	name = "Cutscene"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = ColorRect.new(); _top.color = Color.BLACK
	_top.anchor_right = 1.0; _top.anchor_bottom = 0.12
	add_child(_top)
	_flash = ColorRect.new(); _flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT); _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_bottom = ColorRect.new(); _bottom.color = Color(0, 0, 0, 0.92)
	_bottom.anchor_top = 0.74; _bottom.anchor_right = 1.0; _bottom.anchor_bottom = 1.0
	add_child(_bottom)
	var box := PanelContainer.new()   # the subtitle card in the player's UI style
	UiKit.style_panel(box, "card")
	box.anchor_left = 0.1; box.anchor_right = 0.9; box.anchor_top = 0.08; box.anchor_bottom = 0.92
	_bottom.add_child(box)
	var v := VBoxContainer.new()
	box.add_child(v)
	_who = UiKit.label("", "HeaderMedium")
	_who.add_theme_font_size_override("font_size", 28)
	v.add_child(_who)
	_line = UiKit.label("", "", true)
	_line.add_theme_font_size_override("font_size", 24)
	_line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_line)
	_hint = UiKit.label("", "Muted")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hint)
	visible = false

var active: bool:
	get: return not scene.is_empty()

## The index of the line on screen (counting from 0).
var i: int:
	get: return maxi(0, lines_shown - 1)

func play(s: Dictionary, actor_fn: Callable, finished: Callable = Callable()) -> void:
	if (s.get("lines", []) as Array).is_empty() and not (s.get("steps") is Array):
		if finished.is_valid(): finished.call()
		return
	scene = s; actor = actor_fn; on_end = finished; lines_shown = 0; skipped_all = false
	if stage != null and is_instance_valid(stage): stage.queue_free()
	stage = SceneStage.new()
	stage.name = "SceneStage"
	if host is Node3D: (host as Node3D).add_child(stage)
	else: add_child(stage)
	stage.setup(s, actor_fn, host)
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_line.text = ""; _who.text = ""
	_step(0.0)

## Runs the script; shows a new line when one comes up, ends the scene when it has played out.
func _step(dt: float) -> void:
	if not active: return
	var before := stage.line
	var running := stage.tick(dt)
	if not running and stage.line.is_empty():
		end(true)
		return
	if not stage.line.is_empty() and stage.line != before:
		_show()
	_bottom.visible = true
	_line.visible = not stage.line.is_empty()
	_who.visible = _line.visible

func _show() -> void:
	var l: Dictionary = stage.line
	lines_shown += 1
	_who.text = str(l.get("name", ""))
	UiKit.tint(_who, "font_color", "accent2" if str(l.get("who", "")) == "you" else "accent")
	typed = 0.0
	_line.text = ""
	_hint.text = _hint_text()
	cut = true

func _hint_text() -> String:
	var hint := "%s / click: next · %s: skip" % [UiKit.key_name("jump"), UiKit.key_name("pause")]
	if more > 0: hint += " · %s: skip all (%d more)" % [UiKit.key_name("menu"), more]
	return hint

func next() -> void:
	if not active: return
	if stage.line.is_empty(): return   # action beats play out on their own (Pause skips them)
	var text := str(stage.line.get("text", ""))
	if typed < text.length():
		typed = text.length()
		_line.text = text
		return
	stage.advance_line()
	_step(0.0)

## Ends the scene. played: it ran to the end (staged spots are kept for the hand-off); otherwise it was skipped and
## every model goes back to where the game left it.
func end(played := false) -> void:
	var done := on_end
	if stage != null and is_instance_valid(stage):
		if not stage.done or not played: stage.finish(played and stage.handed_off != "")
		stage.queue_free()
	stage = null
	scene = {}
	visible = false
	_flash.color.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Voices.stop()
	_blend_left = BLEND if _blend_from != Transform3D.IDENTITY else 0.0
	if done.is_valid(): done.call()

func handle_input(gi: GameInput) -> void:
	if not active:
		return
	if gi.pressed("menu"):
		skipped_all = true
		end()
	elif gi.pressed("pause"):
		end()
	elif gi.pressed("jump") or gi.pressed("interact"):
		next()

func _gui_input(e: InputEvent) -> void:
	if active and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		next()
		accept_event()

## Overrides the camera for this frame (call after the follow camera); after a scene, eases back to it.
func drive_camera(cam: Camera3D, dt: float) -> void:
	if not active:
		if _blend_left > 0.0:
			_blend_left = maxf(0.0, _blend_left - dt)
			var u := 1.0 - _blend_left / BLEND
			cam.transform = _blend_from.interpolate_with(cam.transform, u * u * (3.0 - 2.0 * u))
			if _blend_left <= 0.0: _blend_from = Transform3D.IDENTITY
		return
	_step(dt)
	if not active: return
	if not stage.line.is_empty():
		var text := str(stage.line.get("text", ""))
		if typed < text.length():
			typed = minf(text.length(), typed + dt * CPS)
			_line.text = text.substr(0, int(typed))
	stage.drive(cam, dt)
	_flash.color.a = clampf(stage.flash, 0.0, 0.85)
	_blend_from = cam.transform
