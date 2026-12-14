# Dev (website hero reel): runs the game's main scene with its own dev args, hides every 3D text label and the quest
# beam (render layer 20, culled by the camera), and plays a staged close-up scene with the nearest foe, then quits.
# With main's own --scene=<id> it only hides the labels (end the run with Godot's --quit-after <frames>).
#   godot --path godot --write-movie C:/x.avi --fixed-fps 30 -s res://tools_hero_capture.gd -- --play=8 --zone=<id> --noui=1 [--forms=1 --form=SSJ]
extends SceneTree

const HIDDEN := 1 << 19
var _main: Node
var _started := false

func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child.call_deferred(_main)

func _process(_dt: float) -> bool:
	if _main == null or not _main.is_inside_tree(): return false
	for l: Node in root.find_children("*", "Label3D", true, false): (l as Label3D).layers = HIDDEN
	for s: Node in root.find_children("Story", "", true, false):
		if "beacon" in s: for b: Node in (s.beacon as Node).find_children("*", "VisualInstance3D", true, false): (b as VisualInstance3D).layers = HIDDEN
	var cam := root.get_viewport().get_camera_3d()
	if cam != null: cam.cull_mask &= ~HIDDEN
	if not _started and not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--scene=")) and _main.get("play") != null and _main.get("play_ui") != null:
		_started = true
		_stage()
	return false

func _stage() -> void:
	await create_timer(2.5).timeout
	var play: Node = _main.play
	var foes: Array = play.game.combat.enemies.filter(func(x: Dictionary) -> bool: return x.get("boss", false))
	if foes.is_empty(): foes = play.game.combat.enemies
	if foes.is_empty():
		push_error("no foe in this zone"); quit(1); return
	var e: Dictionary = foes[0]
	var ep: Vector3 = e.pos
	play.game.player.pos = Vector3(ep.x + 6.0, play.game.zone.height_at(ep.x + 6.0, ep.z), ep.z)
	play.prev_pos = play.game.player.pos
	await create_timer(0.6).timeout
	var b := str(e.key)
	var steps := [
		{"op": "face", "who": b, "to": "you"}, {"op": "face", "who": "you", "to": b},
		{"op": "shot", "kind": "two", "on": b, "from": "you"}, {"op": "wait", "secs": 1.2},
		{"op": "shot", "kind": "close", "on": "you"}, {"op": "expr", "who": "you", "face": "determined"}, {"op": "wait", "secs": 1.6},
		{"op": "shot", "kind": "close", "on": b}, {"op": "expr", "who": b, "face": "fierce"}, {"op": "gesture", "who": b, "clip": "point"}, {"op": "wait", "secs": 1.6},
		{"op": "shot", "kind": "ots", "on": b, "from": "you"}, {"op": "wait", "secs": 1.2},
		{"op": "shot", "kind": "low", "on": b, "from": "you"}, {"op": "wait", "secs": 1.0},
		{"op": "shot", "kind": "close", "on": "you"}, {"op": "aura", "who": "you", "on": true}, {"op": "gesture", "who": "you", "clip": "power"}, {"op": "shake", "amount": 0.3}, {"op": "wait", "secs": 1.8},
		{"op": "shot", "kind": "two", "on": "you", "from": b}, {"op": "aura", "who": b, "on": true}, {"op": "wait", "secs": 0.8},
		{"op": "dash", "who": "you", "to": b, "secs": 0.3, "async": true}, {"op": "dash", "who": b, "to": "you", "secs": 0.3},
		{"op": "clash", "a": "you", "b": b}, {"op": "wait", "secs": 0.6},
		{"op": "move", "who": "you", "away": b, "dist": 4.0, "secs": 0.3, "async": true}, {"op": "move", "who": b, "away": "you", "dist": 4.0, "secs": 0.3},
		{"op": "shot", "kind": "two", "on": b, "from": "you"},
		{"op": "beam", "who": "you", "to": b, "secs": 1.3, "async": true}, {"op": "beam", "who": b, "to": "you", "secs": 1.3},
		{"op": "clash", "a": "you", "b": b, "big": true, "strike": false}, {"op": "wait", "secs": 0.8},
	]
	_main.play_ui.play_scene({"kind": "before", "stage": "fight", "enemy": b, "steps": steps})
	var c: Node = _main.play_ui.cutscene
	while not c.active: await process_frame
	while c.active: await process_frame
	await create_timer(0.3).timeout
	quit(0)
