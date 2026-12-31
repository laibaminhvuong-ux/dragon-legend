# Dev (website hero reel): runs the game's main scene with its own dev args, hides every 3D text label and the quest
# beam (render layer 20, culled by the camera), and plays a staged close-up scene with the nearest foe, then quits.
# With main's own --scene=<id> it only hides the labels (end the run with Godot's --quit-after <frames>).
#   godot --path godot --write-movie C:/x.avi --fixed-fps 30 -s res://tools_hero_capture.gd -- --play=8 --zone=<id> --noui=1 [--forms=1 --form=SSJ]
# Promo (0.0.9 video): --done=<quest,...> marks quests done in the slot first; --screen=<main dev screen> only hides labels;
# --promo=pan (slow camera turn) | king (boss phase breaks, Rime King) | transfer (Instant Transfer pick, --to=<row name>).
extends SceneTree

const HIDDEN := 1 << 19
var _main: Node
var _started := false

func _initialize() -> void:
	var done := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--done="): done = a.substr(7)
	if done != "":
		var store: Node = root.get_node("SaveStore")
		if not (store.load_slot(8) is Dictionary): store.create_slot(8, RuleSchema.new().default_look("Saiyan"))
		var slot: Variant = store.load_slot(8)
		if slot is Dictionary:
			for q: String in done.split(","): slot.quests[q] = {"status": "done", "step": 0, "completions": 1}
			store.save_slot(8, slot)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child.call_deferred(_main)

func _process(dt: float) -> bool:
	if _main == null or not _main.is_inside_tree(): return false
	for l: Node in root.find_children("*", "Label3D", true, false): (l as Label3D).layers = HIDDEN
	for s: Node in root.find_children("Story", "", true, false):
		if "beacon" in s: for b: Node in (s.beacon as Node).find_children("*", "VisualInstance3D", true, false): (b as VisualInstance3D).layers = HIDDEN
	var cam := root.get_viewport().get_camera_3d()
	if cam != null: cam.cull_mask &= ~HIDDEN
	if not _started and _main.get("play") != null and _main.get("play_ui") != null:
		var args := Array(OS.get_cmdline_user_args())
		var promo: String = (args.filter(func(a: String) -> bool: return a.begins_with("--promo=")) + ["--promo="])[0].substr(8)
		_started = true
		if promo != "": _promo(promo)
		elif not args.any(func(a: String) -> bool: return a.begins_with("--scene=") or a.begins_with("--screen=")): _stage()
	if _keep != null:   # promo: HUD hidden except these (boss bar); radar / tutorial / notices hidden
		var pu: Node = _main.play_ui
		pu.visible = true
		for ch: Node in pu.hud.get_children():
			if ch is CanvasItem: (ch as CanvasItem).modulate.a = 1.0 if (_keep as Array).any(func(k: Node) -> bool: return ch == k or ch.is_ancestor_of(k)) else 0.0
		for n: Node in [pu.radar, pu.tutorial, pu.notice, pu.hud._reticle]: if n is CanvasItem: (n as CanvasItem).modulate.a = 0.0
		if not _pin.is_empty(): _pin.e.pos = _pin.at
	if _pan != 0.0: _main.play.follow.set_yaw(_main.play.follow.yaw + _pan * dt)
	return false

var _pan := 0.0
var _keep: Variant = null
var _pin := {}

func _promo(kind: String) -> void:
	var play: Node = _main.play
	await create_timer(1.5).timeout
	match kind:
		"pan": _pan = -0.04
		"king":
			var e := _king(play)
			if e.is_empty(): return
			play.scenes.seen["before:" + str(e.key)] = true
			_keep = [_main.play_ui.hud._target_panel, _main.play_ui.hud._phase_pop]
			var ep: Vector3 = e.pos
			_pin = {"e": e, "at": ep}
			play.game.player.pos = Vector3(ep.x + 7.0, play.game.zone.height_at(ep.x + 7.0, ep.z), ep.z)
			play.prev_pos = play.game.player.pos
			play.forced = {"lock_on": true}
			await create_timer(0.1).timeout
			play.forced = {"ki_blast": true}
			await create_timer(0.8).timeout
			play.forced = {"beam": true}
			await create_timer(1.2).timeout
			play.forced = {}
			for at: float in [0.6, 0.3]:
				play.game.player.lockTarget = e.id
				e.health = e.maxHealth * at
				play.game.combat.boss_phase(e)
				await create_timer(1.4).timeout
				play.forced = {"ki_blast": true}
				await create_timer(1.6).timeout
				play.forced = {}
		"scene":   # the Rime King's own "before" fight scene (main.gd --screen=cutscene picks the first boss on the planet)
			var e := _king(play)
			if e.is_empty(): return
			var ep: Vector3 = e.pos
			play.game.player.pos = Vector3(ep.x + 15.0, play.game.zone.height_at(ep.x + 15.0, ep.z), ep.z)
			play.prev_pos = play.game.player.pos
			play.scenes.seen["before:" + str(e.key)] = true
			await create_timer(0.6).timeout
			_main.play_ui.play_scene({"kind": "before", "stage": "fight", "enemy": e.key, "lines": play.scenes.scene_lines(str(e.key), "before", e.get("name"))})
			_main._dev_scene_shots("C:/Users/Public/promo/raw/scene")
		"transfer":
			if "InstantTransmission" not in play.game.slot.moves: play.game.slot.moves.append("InstantTransmission")
			_keep = []
			_main.play_ui.transfer.open()
			await create_timer(1.6).timeout
			var key := "objective"
			var to: String = (Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("--to=")) + ["--to="])[0].substr(5)
			for r: Dictionary in _main.play_ui.transfer.rows():
				print("ROW ", r.name, " ", r.key)
				if str(r.name) == to: key = str(r.key)
			_main.play_ui.transfer.pick(key)

func _king(play: Node) -> Dictionary:
	for x: Dictionary in play.game.combat.enemies:
		if str(x.key).contains("frost_king"):
			if Array(OS.get_cmdline_user_args()).has("--flat=1"):   # the King comes down off the ridge slope (camera room)
				var fp: Dictionary = play.game.zone.place_in("snowpeak_village", 0.0, 75.0)
				x.pos = Vector3(fp.x, play.game.zone.height_at(fp.x, fp.z), fp.z)
			return x
	push_error("no Rime King: %s" % str(play.game.combat.enemies.map(func(x: Dictionary) -> String: return str(x.key))))
	quit(1)
	return {}

func _stage() -> void:
	await create_timer(2.5).timeout
	var play: Node = _main.play
	var foes: Array = play.game.combat.enemies.filter(func(x: Dictionary) -> bool: return str(x.key).contains("frost_king"))
	if not foes.is_empty() and Array(OS.get_cmdline_user_args()).has("--flat=1"):   # promo: the King comes down off the ridge slope
		var fp: Dictionary = play.game.zone.place_in("snowpeak_village", 0.0, 75.0)
		foes[0].pos = Vector3(fp.x, play.game.zone.height_at(fp.x, fp.z), fp.z)
	if foes.is_empty(): foes = play.game.combat.enemies.filter(func(x: Dictionary) -> bool: return x.get("boss", false))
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
