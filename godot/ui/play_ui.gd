class_name PlayUi
extends Control
# Everything on screen while playing: HUD, dialogue + fighter menu, Dragon Radar, tutorial panel. Also the play
# keys the JS game handled outside the rules (menu, radar, base form) and dialogue input.

var play: PlaySession
var input: GameInput
var hud: Hud
var rpg: RpgMenu
var forms: FormPicker
var styles: StylePicker
var rift: RiftBoard
var events: EventMap
var transfer: TransferPicker
var notice: EventNotice
var summon: SummonNotice
var map: WorldMap
var radar: DragonRadar
var tutorial: TutorialPanel
var cutscene: CutscenePlayer

func _init(p: PlaySession, gi: GameInput) -> void:
	play = p
	input = gi
	name = "PlayUi"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud = Hud.new(p)
	add_child(hud)
	radar = DragonRadar.new()
	add_child(radar)
	tutorial = TutorialPanel.new()
	tutorial.tut = p.tutorial
	tutorial.on_skip = p.save_now
	add_child(tutorial)
	rpg = RpgMenu.new(p)
	rpg.save = p.save_now
	add_child(rpg)
	forms = FormPicker.new(p)
	add_child(forms)
	forms.opened.connect(func() -> void:
		play.freeze("forms", true)
		input.capture = false)
	forms.closed.connect(func() -> void:
		play.freeze("forms", false)
		input.capture = not play.paused)
	styles = StylePicker.new(p)
	add_child(styles)
	styles.opened.connect(func() -> void:
		play.freeze("styles", true)
		input.capture = false)
	styles.closed.connect(func() -> void:
		play.freeze("styles", false)
		input.capture = not play.paused)
	rift = RiftBoard.new(p)
	add_child(rift)
	rift.opened.connect(func() -> void:
		play.freeze("rift", true)
		input.capture = false)
	rift.closed.connect(func() -> void:
		play.freeze("rift", false)
		input.capture = not play.paused)
	Events.rift_mission_complete.connect(_rift_result.bind(true))
	Events.rift_mission_failed.connect(_rift_result.bind(false))
	events = EventMap.new(p)
	add_child(events)
	events.opened.connect(func() -> void:
		play.freeze("events", true)
		input.capture = false)
	events.closed.connect(func() -> void:
		play.freeze("events", false)
		input.capture = not play.paused)
	transfer = TransferPicker.new(p)
	add_child(transfer)
	transfer.opened.connect(func() -> void:
		play.freeze("transfer", true)
		input.capture = false)
	transfer.closed.connect(func() -> void:
		play.freeze("transfer", false)
		input.capture = not play.paused)
	notice = EventNotice.new(p)
	add_child(notice)
	notice.opened.connect(func() -> void:
		play.freeze("notice", true)
		input.capture = false)
	notice.closed.connect(func() -> void:
		play.freeze("notice", false)
		input.capture = not play.paused)
	summon = SummonNotice.new(p)
	add_child(summon)
	map = WorldMap.new(p)
	add_child(map)
	map.open_events = func() -> void:
		map.close()
		events.open()
	map.opened.connect(func() -> void:
		play.freeze("map", true)
		input.capture = false)
	map.closed.connect(func() -> void:
		play.freeze("map", false)
		input.capture = not play.paused)
	cutscene = CutscenePlayer.new()
	add_child(cutscene)
	p.cutscene_requested.connect(play_scene)
	hud.open_menu = func(tab: String) -> void: rpg.open_tab(tab)
	rpg.opened.connect(func() -> void:
		play.freeze("dialogue", true)
		input.capture = false)
	rpg.closed.connect(func() -> void:
		play.freeze("dialogue", false)
		input.capture = not play.paused)
	p.tutorial_step_done.connect(tutorial.flash)
	Events.attack.connect(_transfer_flash)

## Instant Transfer's short white flash as you vanish and reappear (the columns + sound come from the SkillDirector).
func _transfer_flash(d: Dictionary) -> void:
	if not d.get("transfer", false) or str(d.get("id", "")) != "player" or not is_inside_tree():
		return
	var f := ColorRect.new()
	f.color = Color(0.85, 0.95, 1.0, 0.0)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var impact := str(d.get("phase", "")) == "impact"
	# its own voice over the skill's cue: the travel whoosh pitched into a rising zip out, a falling settle in
	if impact:
		GameSfx.play(self, "travel_whoosh", -5.0, 2.1, 1.1)
	else:
		GameSfx.play(self, "travel_whoosh", -4.0, 0.9, 2.4)
	var t := create_tween()
	var k := 1.0 if FxScreen.allow_flash() else 0.2   # the flash limit and "Reduce flashes"
	t.tween_property(f, "color:a", 0.0 if impact else 0.5 * k, 0.0 if impact else 0.4)   # light enough to see the spiral
	if impact:
		f.color.a = 0.8 * k
		play.follow.set_yaw(float(play.game.player.yaw))   # the camera turns with you to face the destination
		if d.get("glide", false) and not cutscene.active:
			play.follow.glide()   # same map: a short glide from where you left, so the afterimage and landing show
	t.tween_property(f, "color:a", 0.0, 0.35)
	t.tween_callback(f.queue_free)

## Results after a Rift mission (with "Continue story"), shown once any story cutscene for the clear has finished.
func _rift_result(d: Dictionary, cleared: bool) -> void:
	while cutscene.active and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		rift.results(d, cleared)

## Queues a cutscene; scenes play back to back (a story chain), each after any open dialogue closes. Settings
## "storyScenes" off: none play (they still count as seen). Pause skips one scene, Menu skips the rest of the chain.
var scene_queue: Array = []
func play_scene(sc: Dictionary) -> void:
	if not bool(Settings.get_value("storyScenes")):
		return
	scene_queue.append(sc)
	_next_scene()
	cutscene.more = scene_queue.size()

func _next_scene() -> void:
	if cutscene.active or scene_queue.is_empty() or rpg.is_open or play.paused or play.game == null:
		return
	var sc: Dictionary = scene_queue.pop_front()
	forms.close()
	map.close()
	events.close()
	transfer.close()
	notice.close()
	play.face_for_scene(sc)
	play.freeze("cutscene", true)
	hud.visible = false
	cutscene.host = play
	cutscene.more = scene_queue.size()
	cutscene.play(sc, play.actor, func() -> void:
		play.freeze("cutscene", false)
		hud.visible = true
		if cutscene.skipped_all: scene_queue.clear()
		play.save_now()
		_next_scene())

## Keys handled by the UI; returns true when the step's input was used by a menu.
func handle_input() -> bool:
	if play.game != null and play.game.player.lockTarget != null and input.take("lock_on"):   # Tab lets go even under a card or menu
		play.game.player.lockTarget = null
	if cutscene.active:
		cutscene.handle_input(input)
		return true
	if rpg.is_open:
		if input.pressed("pause") or input.pressed("menu") or (input.last_device == "gamepad" and input.pressed("dash")):
			rpg.close()
		elif input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			rpg.activate()
		return true
	if map.is_open:
		if input.pressed("pause") or input.pressed("map") or input.pressed("menu") or (input.last_device == "gamepad" and input.pressed("dash")):
			map.close()
		return true
	if forms.is_open:
		if input.pressed("pause") or input.pressed("menu") or input.pressed("transform") or (input.last_device == "gamepad" and input.pressed("dash")):
			forms.close()
		elif input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			forms.activate()
		return true
	if notice.is_open:
		if input.pressed("pause") or input.pressed("menu"):
			notice.later()
		elif input.pressed("interact") or input.pressed("instant_transfer"):
			notice.go_now()
		return true
	if transfer.is_open:
		if transfer.typing() and not input.pressed("pause"):
			return true   # naming a Ki Mark: letters (I, E...) go to the text field
		if input.pressed("pause") or input.pressed("menu") or (input.last_device == "gamepad" and input.pressed("dash")):
			transfer.close()
		elif input.pressed("instant_transfer") or input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			transfer.activate()
		return true
	if events.is_open:
		if input.pressed("pause") or input.pressed("menu") or (input.last_device == "gamepad" and input.pressed("dash")):
			events.close()
		elif input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			events.activate()
		return true
	if rift.is_open:
		if input.pressed("pause") or input.pressed("menu") or (input.last_device == "gamepad" and input.pressed("dash")):
			rift.close()
		elif input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			rift.activate()
		return true
	if styles.is_open:
		if input.pressed("pause") or input.pressed("menu") or input.pressed("style") or (input.last_device == "gamepad" and input.pressed("dash")):
			styles.close()
		elif input.pressed("interact") or (input.last_device == "gamepad" and input.pressed("jump")):
			styles.activate()
		return true
	if play.paused:
		return false
	if summon.is_open():   # a teammate's call: I goes, Esc declines
		if input.pressed("instant_transfer"):
			summon.go()
			return true
		if input.pressed("pause"):
			summon.not_now()
			return true
	# A visible cursor lets players select HUD quests without firing or moving.
	var selecting := Input.is_key_pressed(KEY_ALT)
	input.capture = not selecting and not play.is_frozen()
	if selecting: return true
	if input.pressed("transform"):
		forms.open()
		return true
	if input.pressed("map"):
		map.open()
		return true
	if input.pressed("instant_transfer"):
		transfer.open()
		return true
	if input.pressed("interact") and near_board():
		rift.open()
		return true
	if input.pressed("interact") and near_guild_map():
		events.open()
		return true
	if input.pressed("style"):
		styles.open()
		return true
	if input.pressed("menu"):
		rpg.open_tab("Stats")
		return true
	if input.pressed("radar"):
		radar.toggle()
	if input.pressed("base") and str(play.game.player.form) != "":
		var err: Variant = play.game.select_form("")
		Events.emit_named("notify", {"text": err if err is String else "Back to base form."})
	return false

func refresh(dt: float) -> void:
	_next_scene()
	cutscene.drive_camera(play.camera, dt)
	hud.update_hud(dt)
	radar.refresh(play.story, play.game.player.pos, play.follow.yaw, dt, play.is_frozen())
	tutorial.refresh(dt, rpg.is_open or play.paused or cutscene.active)
	_check_event_notice(dt)
	summon.refresh(dt)

## A live event this fighter has not been told about yet: the Go now / Later card, checked a moment after loading
## and every few seconds while playing, never over a menu, cutscene or fight. Solo only (co-op saves live on the host).
var _notice_wait := 2.0
func _check_event_notice(dt: float) -> void:
	_notice_wait -= dt
	if _notice_wait > 0.0:
		return
	_notice_wait = 5.0
	if notice.is_open or play.story is CoopStoryMirror or play.paused or play.is_frozen() or cutscene.active or play.game.player.health <= 0:
		return
	if play.game.combat.enemies.any(func(e: Dictionary) -> bool: return e.get("boss", false) and e.health > 0 and e.get("aggro", false)):
		return
	var n: Variant = play.story.event_notice()
	if n is Dictionary:
		notice.show_notice(n)

## The Time Nexus Mission Board terminal (world (0, 30) on the hub map) is within reach.
const BOARD := Vector2(0.0, 30.0)
func near_board() -> bool:
	if play.game == null or str(play.game.zone.id) != "time_nexus":
		return false
	var p: Vector3 = play.game.player.pos
	return Vector2(p.x, p.z).distance_to(BOARD) < 9.0

## The Adventurers' Guild map table (data guild.json, area-local spot) is within reach: interact opens the Event Map.
func near_guild_map() -> bool:
	var g: Variant = RuleTables.table("guild")
	if play.game == null or not g is Dictionary or not play.game.zone.has_region(str(g.zone)):
		return false
	var at: Dictionary = play.game.zone.place_in(str(g.zone), float(g.map.x), float(g.map.z))
	var p: Vector3 = play.game.player.pos
	return Vector2(p.x, p.z).distance_to(Vector2(float(at.x), float(at.z))) < float(g.map.r) and absf(p.y - play.game.zone.height_at(float(at.x), float(at.z))) < 4.0
