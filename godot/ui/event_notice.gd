class_name EventNotice
extends Control
# The one-time "an event has started" card (RuleStory.event_notice): its name, where it starts, and two buttons.
# Go now: Instant Transfer to the start once learned and allowed, else the Event Map's waypoint
# (RuleStory.event_go_now). Later: just closes. Either way this run of the event is not announced again. The same card
# says when the Time Nexus opens (Go now: through its gate, like the Event Map).

signal opened
signal closed

var play: PlaySession
var is_open := false
var notice: Dictionary = {}
var _panel: PanelContainer
var _title: Label
var _line: Label
var _go: Button

func _init(p: PlaySession) -> void:
	play = p
	name = "EventNotice"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	UiKit.style_panel(_panel, "menu")
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5; _panel.anchor_top = 0.27   # below the tutorial card
	_panel.offset_left = -250; _panel.offset_right = 250
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	_title = UiKit.label("", "HeaderLarge", true)
	v.add_child(_title)
	_line = UiKit.label("", "", true)
	v.add_child(_line)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 10)
	_go = UiKit.button("Go now", go_now, true)
	h.add_child(_go)
	h.add_child(UiKit.button("Later", later))
	v.add_child(h)
	_panel.visible = false

func show_notice(n: Dictionary) -> void:
	notice = n
	_title.text = str(n.get("title", "%s has started" % n.name))
	_line.text = str(n.start)
	_panel.visible = true
	if not is_open:
		is_open = true
		opened.emit()
	if is_inside_tree():
		_go.grab_focus.call_deferred()

func go_now() -> void:
	var id := str(notice.get("id", ""))
	_seen()
	var msg: Variant = play.story.event_go_now(id)
	if msg is String:
		Events.emit_named("notify", {"text": msg})

func later() -> void:
	_seen()

func _seen() -> void:
	if notice.has("key"):
		play.story.dismiss_event_notice(str(notice.key))
		play.save_now()
	close()

func close() -> void:
	if not is_open:
		return
	is_open = false
	_panel.visible = false
	closed.emit()
