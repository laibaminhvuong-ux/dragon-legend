class_name SummonNotice
extends Control
# Co-op: "<name> is calling you" after a teammate picks Call teammates (CoopRoom.summon). Go is the usual Instant
# Transfer to that teammate (the picker's "mate:<id>" row, same refusals); Not now, or 20 s, closes it. The game keeps
# running (co-op never pauses). Keys: I goes, Esc says not now; hold Alt to click the buttons.

var play: PlaySession
var invite: Dictionary = {}
var left := 0.0
var _panel: PanelContainer
var _line: Label
var _hint: Label

func _init(p: PlaySession) -> void:
	play = p
	name = "SummonNotice"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	UiKit.style_panel(_panel, "card")
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5; _panel.anchor_top = 0.27   # below the tutorial card
	_panel.offset_left = -230; _panel.offset_right = 230
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	_line = UiKit.label("", "HeaderMedium", true)
	v.add_child(_line)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_hint = UiKit.label("", "Muted")
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_hint)
	h.add_child(UiKit.button("Go", go, true))
	h.add_child(UiKit.button("Not now", not_now))
	v.add_child(h)
	_panel.visible = false
	Events.summon.connect(show_invite)

func is_open() -> bool:
	return _panel.visible

## A teammate's call: {from: their player id, name, seconds}. A newer call replaces an older one.
func show_invite(d: Dictionary) -> void:
	if str(d.get("from", "")) == "":
		return
	invite = d
	left = float(d.get("seconds", 20.0))
	_line.text = "%s is calling you" % str(d.get("name", "A teammate"))
	_panel.visible = true
	UiKit.sfx(self, "toast")
	refresh(0.0)

## Counts down while shown; closes itself when the invite runs out.
func refresh(dt: float) -> void:
	if not is_open():
		return
	left -= dt
	if left <= 0.0:
		not_now()
		return
	_hint.text = "%s: go · Esc: not now · %d s" % [UiKit.key_name("instant_transfer"), ceili(left)]

func go() -> void:
	var err: Variant = play.story.instant_transfer("mate:" + str(invite.get("from", "")))
	not_now()
	if err is String:
		Events.emit_named("notify", {"text": err})

func not_now() -> void:
	_panel.visible = false
	invite = {}
