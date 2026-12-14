extends Node
# Entry scene (port of web/src/main.js): switches between the menu and play, owns the input and the UI layer,
# and runs the fixed-step loop. User args:
#   -- --smoke            run a few frames, print autoload status, quit (automated launch check)
#   -- --play=N           skip the menu and play save slot N (creates a default Saiyan if it's empty), like ?dev
#      --zone=<id>        (with --play) start that slot at the world's arrival point (GPU checks of a world)
#      --forms=1          (with --play) a level-2000 dev fighter with every race form unlocked
#      --noui=1 --walk=<s>  hide the play UI / move forward for s seconds (GPU screenshots); --sprint=1 holds
#                         Shift, --fly=1 takes off first
#   -- --shot=<png> --frames=<n>   save a screenshot after n frames and quit (GPU checks)
#      --ui=<1|2|3>       dev: show this UI style for the run (not saved to Settings)

var input: GameInput
var ui: CanvasLayer
var play: PlaySession
var play_ui: PlayUi
var menu: Node3D
var _frames := 0
var _args := {}
var _menu_t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var eq := a.find("=")
			_args[a.substr(2, eq - 2) if eq > 0 else a.substr(2)] = a.substr(eq + 1) if eq > 0 else "1"
	if _args.has("ui"):
		UiKit.apply_style(int(_args.ui))
	input = GameInput.new()
	input.name = "Input"
	add_child(input)
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	if _args.has("shot"):
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if _args.has("smoke"):
		return
	if _args.has("play"):
		var i := int(_args.play)
		if not (SaveStore.load_slot(i) is Dictionary):
			SaveStore.create_slot(i, RuleSchema.new().default_look("Saiyan"))
		if _args.has("rift"):   # dev: --rift=<mission id> unlocks Rift Patrol, starts in the Nexus and launches the mission (--riftwin=1 then clears it)
			var dr: Dictionary = SaveStore.load_slot(i)
			dr.zone = "time_nexus"; dr.position = null; dr.level = 2000
			dr.quests["m34_super_hero"] = {"status": "done", "step": 0, "completions": 1}
			for m: Dictionary in RuleTables.table("rift_missions").missions:   # the story chapters before it count as cleared
				if m.id == str(_args.rift):
					break
				if not dr.rift.get("results", {}).has(m.id):
					dr.rift.results[m.id] = {"stars": 1, "clears": 1}
			SaveStore.save_slot(i, dr)
		if _args.has("zone") or _args.has("forms") or _args.has("quest"):
			var dev: Dictionary = SaveStore.load_slot(i)
			if _args.has("zone"):
				dev.zone = str(_args.zone)
				dev.position = null
			if _args.has("quest"):   # dev: --quest=<id>:<step> makes that quest active at that step (in-game checks)
				var qs: PackedStringArray = str(_args.quest).split(":")
				dev.quests[qs[0]] = {"status": "active", "step": int(qs[1]) if qs.size() > 1 else 0, "t": 0.0, "count": 0, "collected": [], "completions": 0}
			if _args.has("forms"):
				dev.level = 2000
				dev.forms = (Data.races.get(str(dev.race), {}).get("forms", []) as Array).duplicate()
				dev.loadout.testAllPaths = true
			SaveStore.save_slot(i, dev)
		start_game(i)
	else:
		go_menu()
	if _args.has("noui") or _args.has("walk") or _args.has("at"):
		_dev_shot_setup()
	if _args.has("rift"):
		_dev_rift()
	if _args.has("scene"):
		_dev_scene()
	if _args.has("door"):
		_dev_door()
	if _args.has("tour"):
		_dev_tour()
	match str(_args.get("screen", "")):   # GPU checks of each screen
		"creator": open_creator(2)
		"server":   # dev: the co-op Server screen over the title menu
			await get_tree().create_timer(1.0).timeout
			if menu != null:
				var sel := ui.find_children("*", "SlotSelect", true, false)
				if not sel.is_empty(): sel[0].add_child(ServerMenu.new(self))
		"settings":   # dev: the Settings screen over the title menu
			await get_tree().create_timer(1.0).timeout
			if menu != null:
				var sel := ui.find_children("*", "SlotSelect", true, false)
				if not sel.is_empty(): sel[0].add_child(PauseMenu.new(self, true))
		"forms":
			await get_tree().create_timer(2.0).timeout
			if play != null: play_ui.forms.open()
		"map":   # --pins=1: two Ki Marks on this map, the first one's "Transfer here?" asked
			await get_tree().create_timer(2.0).timeout
			if play != null:
				if _args.has("pins"):
					if "InstantTransmission" not in play.game.slot.moves: play.game.slot.moves.append("InstantTransmission")
					play.game.slot.loadout.erase("kiMarks")
					var home: Vector3 = play.game.player.pos
					play.story.place_ki_mark()
					play.story.rename_ki_mark(0, "Training rock")
					play.game.player.pos = home + Vector3(160.0, 0.0, -120.0)
					play.story.place_ki_mark()
					play.game.player.pos = home
				play_ui.map.open()
				if _args.has("pins"):
					play_ui.map.ask_mark(0)
		"summon":   # dev: a teammate's "is calling you" card (solo-staged)
			await get_tree().create_timer(2.0).timeout
			if play != null:
				play.story.dismiss_event_notice("rift")   # co-op never shows the solo event card; keep it out of the shot
				play_ui.notice.close()
			Events.emit_named("summon", {"from": "friend:a", "name": "Mira", "seconds": 20})
		"events":   # dev: the guild's Event Map screen
			await get_tree().create_timer(2.0).timeout
			if play != null: play_ui.events.open()
		"slotevents":   # dev: the title screen's Events panel
			await get_tree().create_timer(1.0).timeout
			var sel := ui.find_children("*", "SlotSelect", true, false)
			if not sel.is_empty(): sel[0].open_events()
		"transfer":   # dev: Instant Transfer picker; --tshots=<png base> also jumps to --to=<row name> and snaps _fx / _land
			await get_tree().create_timer(2.5).timeout
			if play != null:
				if "InstantTransmission" not in play.game.slot.moves: play.game.slot.moves.append("InstantTransmission")
				if _args.has("stage"):   # dev: two Ki Marks and two (pretend) co-op teammates in the picker
					play.story.dismiss_event_notice("rift")   # no Time Nexus card over the picker in the shot
					play_ui.notice.close()
					play.game.slot.loadout.erase("kiMarks")
					play.story.place_ki_mark()
					play.story.rename_ki_mark(0, "Training rock")
					var home: Vector3 = play.game.player.pos
					play.game.player.pos = home + Vector3(0.0, 0.0, -60.0)   # the second mark a short glide away
					play.story.place_ki_mark()
					play.story.rename_ki_mark(1, "Ridge path")
					play.game.player.pos = home
					_dev_room.rows = [{"id": "friend:a", "name": "Mira", "map": str(play.game.zone.id), "zone": play.story.here(), "level": 42,
						"x": play.game.player.pos.x + 40.0, "z": play.game.player.pos.z + 20.0},
						{"id": "friend:b", "name": "Tobi", "map": "interior_home", "zone": "interior_home", "level": 18, "x": 0.0, "z": 0.0, "indoors": true}]
					play.game.combat.party = weakref(_dev_room)
				play_ui.transfer.open()
				if _args.has("tshots"):
					await get_tree().create_timer(0.6).timeout
					await _dev_snap(str(_args.tshots) + "_picker.png")
					play.game.combat.party = null   # the pretend room only feeds the picker
					var key := "objective"
					for r: Dictionary in play_ui.transfer.rows():
						if str(r.name) == str(_args.get("to", "")): key = str(r.key)
					play_ui.transfer.pick(key)
					await get_tree().create_timer(0.15).timeout
					await _dev_snap(str(_args.tshots) + "_fx.png")
					await get_tree().create_timer(0.45).timeout
					await _dev_snap(str(_args.tshots) + "_arrive.png")
					await get_tree().create_timer(1.6).timeout
					await _dev_snap(str(_args.tshots) + "_land.png")
					get_tree().quit(0)
		"notice":   # dev: the event-start notice (events forced on, a fresh notice)
			await get_tree().create_timer(2.5).timeout
			if play != null:
				RuleSeason.force = not _args.has("nexus")   # --nexus=1: the Time Nexus card instead (main story finished)
				play.story.state.flags.erase("eventNotices")
				if _args.has("nexus"):
					play.game.slot.quests[RuleTables.table("rift_missions").unlock_quest] = {"status": "done", "step": 0, "completions": 1}
					play.story.state.flags.erase("riftPatrol")
				play_ui._notice_wait = 0.0
		"pause", "menu", "dialogue":
			await get_tree().create_timer(2.0).timeout
			if play != null:
				if _args.screen == "pause":
					set_paused(true)
					for pm: PauseMenu in ui.find_children("*", "PauseMenu", true, false):   # --tab=settings etc.
						pm.tab = str(_args.get("tab", pm.tab)); pm.draw()
				elif _args.screen == "menu": play_ui.rpg.open_tab(str(_args.get("tab", "Stats")))
				elif _args.screen == "dialogue": Events.emit_named("dialogue", {"speaker": "Gokan", "text": "You came! Let's see how strong you've got.", "kind": "line"})
		"bossbreak":   # dev: the nearest enemy becomes a 3-phase boss and drops into its second phase (boss bar break)
			await get_tree().create_timer(1.5).timeout
			if play != null and not play.game.combat.enemies.is_empty():
				var e: Dictionary = play.game.combat.enemies[0]
				var ep: Vector3 = e.pos
				play.game.player.pos = Vector3(ep.x + 9.0, play.game.zone.height_at(ep.x + 9.0, ep.z), ep.z)
				play.prev_pos = play.game.player.pos
				e.boss = true; e.name = "Gyran"
				e.phases = [{"at": 1, "name": "Breach"}, {"at": 0.66, "name": "Fracture"}, {"at": 0.33, "name": "Collapse"}]
				play.game.player.lockTarget = e.id
				await get_tree().create_timer(0.6).timeout
				play.game.player.lockTarget = e.id
				e.health = e.maxHealth * 0.58
				play.game.player.health = float(play.game.player.maxHealth) * 0.18   # low-HP look too
				play.game.combat.boss_phase(e)
				await get_tree().create_timer(float(_args.get("hold", 0.14))).timeout
				if _args.has("bshot"):
					await _dev_snap(str(_args.bshot))
					get_tree().quit(0)
		"fight":
			await get_tree().create_timer(1.5).timeout
			if play != null and not play.game.combat.enemies.is_empty():
				var e: Dictionary = play.game.combat.enemies[0]
				var ep: Vector3 = e.pos
				play.game.player.pos = Vector3(ep.x + 9.0, play.game.zone.height_at(ep.x + 9.0, ep.z), ep.z)
				play.prev_pos = play.game.player.pos
				play.game.slot.level = 50
				play.forced = {"lock_on": true}
				await get_tree().create_timer(0.1).timeout
				play.forced = {"ki_blast": true}
				await get_tree().create_timer(0.6).timeout
				play.forced = {"beam": true}
				await get_tree().create_timer(float(_args.get("hold", 1.2))).timeout
				play.forced = {"beam": false}
		"house":   # dev: stand in front of a walk-in house's doorway and walk in (cutaway / collision checks)
			await get_tree().create_timer(1.2).timeout
			if play != null:
				var g: RuleGame = play.game
				var px: Vector3 = g.player.pos
				var best: Dictionary = {}
				var bd := INF
				for l: Dictionary in g.zone.landmarks:
					if str(l.get("type", "")) != "town": continue
					for b: Dictionary in RuleTown.layout(l).buildings:
						if str(b.kind) not in RuleTown.WALK_IN: continue
						var f := RuleTown._frame(l, b)
						var dd := Vector2(float(f.x) - px.x, float(f.z) - px.z).length()
						if dd < bd: bd = dd; best = f
				if not best.is_empty():
					var r := float(best.rot)
					var front := float(best.hd) * (0.78 if best.round else 1.0) + 5.0
					var sx := float(best.x) + sin(r) * front
					var sz := float(best.z) + cos(r) * front
					g.player.pos = Vector3(sx, g.zone.height_at(sx, sz) + 0.1, sz)
					play.prev_pos = g.player.pos
					g.player.yaw = r + PI
					play.follow.set_yaw(r + PI)
					await get_tree().create_timer(0.4).timeout
					play.forced = {"move_x": sin(r + PI), "move_z": cos(r + PI)}
					await get_tree().create_timer(float(_args.get("walkfor", 2.4))).timeout
					play.forced = {}
					if _args.has("turn"):   # look around inside (the camera must stay in the room)
						play.follow.set_yaw(play.follow.yaw + float(_args.turn))
		"avatar":   # dev: Ultra Intuition form with its Energy Avatar out, near the first enemy (recordings)
			await get_tree().create_timer(1.2).timeout
			if play != null:
				var g: RuleGame = play.game
				g.slot.loadout.formPath = "instinct"   # dev only: meet the avatar's rules (path, form, move)
				if "UIPerfected" not in g.slot.forms: g.slot.forms.append("UIPerfected")
				if "UltraInstinctAvatar" not in g.slot.moves: g.slot.moves.append("UltraInstinctAvatar")
				g.slot.level = int(Data.stats.MAX_LEVEL)
				g.player.form = "UIPerfected"
				g.combat.avatar.remaining = 30.0
				if not g.combat.enemies.is_empty():
					var e: Dictionary = g.combat.enemies[0]
					var to: Vector3 = e.pos - g.player.pos
					g.player.pos = e.pos - to.normalized() * 6.0
					g.player.yaw = atan2(to.x, to.z)
					play.follow.set_yaw(g.player.yaw + float(_args.get("turn", PI * 0.8)))
		"boost":   # dev: rocket boost from the ground, then steer (recordings)
			await get_tree().create_timer(1.5).timeout
			if play != null:
				play.game.player.flying = true
				play.forced = {"boost": true}
				await get_tree().process_frame
				await get_tree().create_timer(0.5).timeout
				play.forced = {"move_x": sin(play.follow.yaw), "move_z": cos(play.follow.yaw)}
				await get_tree().create_timer(6.0).timeout
				play.forced = {}
		"brawl":   # dev: walk up to the first enemy, lock on and throw a few full combos (style recordings)
			await get_tree().create_timer(1.5).timeout
			if play != null and not play.game.combat.enemies.is_empty():
				var e: Dictionary = play.game.combat.enemies[0]
				var ep: Vector3 = e.pos
				play.game.player.pos = Vector3(ep.x + 2.2, play.game.zone.height_at(ep.x + 2.2, ep.z), ep.z)
				play.prev_pos = play.game.player.pos
				play.game.slot.level = 50
				play.forced = {"lock_on": true}
				await get_tree().create_timer(0.1).timeout
				play.forced = {}
				for rep in 3:
					for hit in 5:
						play.forced = {"melee": true}
						await get_tree().create_timer(0.12).timeout
						play.forced = {"melee": false}
						await get_tree().create_timer(0.3 if str(_args.get("style", "turtle")) != "speedster" else 0.16).timeout
					await get_tree().create_timer(0.9).timeout
		"fx":
			await get_tree().create_timer(1.5).timeout
			for rep in 20:
				if play == null: break
				var pp: Vector3 = play.game.player.pos
				var fwd := Vector3(sin(play.follow.yaw), 0, cos(play.follow.yaw))
				var side := Vector3(fwd.z, 0, -fwd.x)
				Events.emit_named("beam", {"from": pp + Vector3.UP * 1.2 + fwd, "to": pp + Vector3.UP * 1.5 + fwd * 30.0 + side * 6.0, "color": 0x63cfff})
				if rep == 0:
					for k in 3:
						play.game.combat.projectiles.append({"id": 900 + k, "pos": pp + Vector3.UP * 1.3 + fwd * (4.0 + k * 3.0) - side * (2.0 + k),
							"dir": Vector3.ZERO, "life": 99.0, "damage": 0.0, "owner": {"id": "fx"}, "color": [0xffd24a, 0x63cfff, 0xff5a8a][k]})
				Events.emit_named("damage", {"id": "e1", "amount": 128 + rep, "pos": pp + fwd * 6.0 + Vector3.UP * 2.0})
				Events.emit_named("damage", {"id": "player", "amount": 12, "blocked": true, "pos": pp + Vector3.UP * 2.2})
				await get_tree().create_timer(0.25).timeout
		"cutscene":
			await get_tree().create_timer(2.0).timeout
			if play != null:
				var foes: Array = play.game.combat.enemies.filter(func(x: Dictionary) -> bool: return x.get("boss", false))   # a boss first
				for e: Dictionary in foes + play.game.combat.enemies:
					var ep: Vector3 = e.pos
					play.game.player.pos = Vector3(ep.x + 15.0, play.game.zone.height_at(ep.x + 15.0, ep.z), ep.z)   # room for the walk-up
					play.prev_pos = play.game.player.pos
					play.scenes.seen["before:" + str(e.key)] = true
					await get_tree().create_timer(0.6).timeout   # let the player settle on the ground first
					play_ui.play_scene({"kind": "before", "stage": "fight", "enemy": e.key, "lines": play.scenes.scene_lines(str(e.key), "before", e.get("name"))})
					break
			if _args.has("sceneshots"): _dev_scene_shots(str(_args.sceneshots))

func go_menu() -> void:
	_end_play()
	_clear_ui()
	input.capture = false
	if menu == null:
		menu = Node3D.new()
		menu.name = "Menu"
		var w := WorldView.build("earth_plains", str(Settings.get_value("quality")))
		menu.add_child(w)
		var cam := Camera3D.new(); cam.name = "Camera"; cam.far = 4000.0
		menu.add_child(cam)
		add_child(menu)
		cam.make_current()
	Music.play("menu")
	var ss: GDScript = load("res://ui/slot_select.gd") if ResourceLoader.exists("res://ui/slot_select.gd") else null
	if ss != null:
		var screen: Control = ss.new(self)
		ui.add_child(screen)

func open_creator(i: int) -> void:
	for c in ui.get_children():
		c.queue_free()
	ui.add_child(Creator.new(self, i))

func _clear_ui() -> void:
	for c in ui.get_children():
		ui.remove_child(c)
		c.queue_free()

## A full-screen card while a world builds (port of the JS travel card).
func loading_card(zone_id: String) -> void:
	var z: Dictionary = Data.zones.get(zone_id, {})
	var card := Panel.new()   # full-screen card in the player's UI style
	card.name = "Loading"
	card.theme = UiKit.theme()
	UiKit.style_panel(card, "card")
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := UiKit.label(str(z.get("name", zone_id)), "HeaderLarge"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.theme = UiKit.theme()
	var s := UiKit.label("%s · %s" % [z.get("planet", ""), z.get("saga", "")], "Muted"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.theme = UiKit.theme()
	v.add_child(t); v.add_child(s)
	card.add_child(v)
	ui.add_child(card)

var _start_gen := 0
func start_game(i: int) -> void:
	# a second start while this one waits for its loading card (e.g. two travel requests in one frame) wins; this one
	# stops, or both would build a play session and the first would stay in the scene forever (in-game check 2026-11-13)
	_start_gen += 1
	var gen := _start_gen
	_end_play()
	if menu != null:
		menu.queue_free()
		menu = null
	_clear_ui()
	var slot: Variant = SaveStore.load_slot(i)
	if slot is Dictionary:
		loading_card(str(slot.get("zone", "earth_plains")))
		await get_tree().process_frame
		await get_tree().process_frame
	if gen != _start_gen:
		return
	_clear_ui()
	play = PlaySession.new()
	play.name = "Play"
	add_child(play)
	if not play.start(i, input, str(Settings.get_value("quality"))):
		play.queue_free()
		play = null
		go_menu()
		return
	play.travel_requested.connect(func(_z: String) -> void: start_game.call_deferred(i))
	play.quit_requested.connect(go_menu)
	play_ui = PlayUi.new(play, input)
	ui.add_child(play_ui)
	input.capture = true

func set_paused(p: bool) -> void:
	if play == null or play.paused == p:
		return
	play.paused = p
	input.capture = not p
	if p:
		play.save_now()
	var pm: GDScript = load("res://ui/pause_menu.gd") if ResourceLoader.exists("res://ui/pause_menu.gd") else null
	if pm != null:
		if p:
			var m: Control = pm.new(self)
			m.name = "Pause"
			ui.add_child(m)
		elif ui.has_node("Pause"):
			ui.get_node("Pause").queue_free()

func _end_play() -> void:
	if play_ui != null:
		play_ui.queue_free()
		play_ui = null
	if play != null:
		play.save_now()
		play.shutdown()
		remove_child(play)
		play.queue_free()
		play = null

## Dev: launch a Rift mission from the Nexus (recordings of the corrupted arena, allies and bosses).
func _dev_rift() -> void:
	while play == null or play_ui == null:
		await get_tree().process_frame
	if str(play.game.zone.id) != "time_nexus":
		return
	await get_tree().create_timer(1.0).timeout
	print("RIFT launch: ", play.game.start_rift_mission(str(_args.rift)))
	if _args.has("riftwin"):   # dev: --riftwin=1 clears the launched mission (GPU check of the results / Continue story screen)
		while play == null or play.game == null or not play.game.rift.active():
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		for guard in 8:
			if play_ui.cutscene.active:
				play_ui.cutscene.end()   # story scenes skipped: the shot is of the results view
			if not play.game.rift.active():
				break
			play.game.combat.sync()
			for e: Dictionary in play.game.combat.enemies.duplicate():
				if e.health > 0:
					play.game.combat.hit(e, e.maxHealth + 100, play.game.player, true)
		for guard in 120:
			if play_ui.cutscene.active:
				play_ui.cutscene.end()
			await get_tree().process_frame

## Dev (in-game door checks): --door=<name or interior text> [--doorshot=<png path base>]: stands 2 m in front of the
## nearest matching building door, screenshots it, presses interact, screenshots the interior, leaves by its exit,
## screenshots outside again and quits. Prints DOOR lines (prompt, zone, distance back to the door).
func _dev_door() -> void:
	var base := str(_args.get("doorshot", "C:/Users/Public/dl_door"))
	while play == null or play_ui == null:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var g: RuleGame = play.game
	var want := str(_args.door).to_lower()
	var door: Dictionary = {}
	var bd := INF
	for d: Dictionary in g.zone.doors():
		if want not in str(d.name).to_lower() and want not in str(d.interior):
			continue
		var dd := Vector2(float(d.x) - g.player.pos.x, float(d.z) - g.player.pos.z).length()
		if dd < bd:
			bd = dd; door = d
	if door.is_empty():
		print("DOOR none matches '%s'" % want)
		get_tree().quit(1)
		return
	var yaw := float(door.yaw)
	var sx := float(door.x) + sin(yaw) * 2.0
	var sz := float(door.z) + cos(yaw) * 2.0
	g.player.pos = Vector3(sx, g.zone.ground_at(sx, sz, g.zone.height_at(sx, sz) + 1.4) + 0.1, sz)
	play.prev_pos = g.player.pos
	g.player.yaw = yaw + PI
	play.follow.set_yaw(yaw + PI)
	await get_tree().create_timer(2.0).timeout
	print("DOOR at %s (%.1f, %.1f) zone %s · player %s · prompt %s" % [door.name, door.x, door.z, g.zone.id, g.player.pos, play.story.interaction()])
	await _dev_snap(base + "_1door.png")
	play.forced = {"interact": true}
	await get_tree().create_timer(0.2).timeout
	if play != null: play.forced = {}
	var t := 0.0
	while t < 60.0 and (play == null or play_ui == null or not str(play.game.zone.id).begins_with("interior_")):
		await get_tree().process_frame
		t += get_process_delta_time()
	if play == null or not str(play.game.zone.id).begins_with("interior_"):
		print("DOOR FAIL: no interior after interact (zone %s)" % (play.game.zone.id if play != null else "none"))
		get_tree().quit(1)
		return
	await get_tree().create_timer(2.5).timeout
	g = play.game
	print("DOOR inside %s · player %s · prompt %s" % [g.zone.id, g.player.pos, play.story.interaction()])
	print("DOOR people inside: %s · enemies %s" % [play.story.npcs().map(func(n: Dictionary) -> String: return "%s@(%.0f,%.0f)" % [n.id, n.x, n.z]),
		g.combat.enemies.map(func(e: Dictionary) -> String: return "%s@%s" % [e.id, e.pos])])
	for f: Node in get_tree().root.find_children("*", "Fighter", true, false):
		print("DOOR fighter node %s · %s · visible %s" % [f.get_path(), (f as Node3D).global_position, (f as Node3D).is_visible_in_tree()])
	await _dev_snap(base + "_2in.png")
	for d: Dictionary in g.zone.doors():
		if d.get("exit", false):
			g.player.pos = Vector3(float(d.x), g.zone.height_at(float(d.x), float(d.z)) + 0.1, float(d.z) - 0.8)
			play.prev_pos = g.player.pos
	await get_tree().create_timer(0.5).timeout
	print("DOOR at exit · prompt %s" % [play.story.interaction()])
	play.forced = {"interact": true}
	await get_tree().create_timer(0.2).timeout
	if play != null: play.forced = {}
	t = 0.0
	while t < 60.0 and (play == null or play_ui == null or str(play.game.zone.id).begins_with("interior_")):
		await get_tree().process_frame
		t += get_process_delta_time()
	if play == null or str(play.game.zone.id).begins_with("interior_"):
		print("DOOR FAIL: still inside after the exit")
		get_tree().quit(1)
		return
	await get_tree().create_timer(2.5).timeout
	g = play.game
	print("DOOR back outside in %s · player %s · %.1f m from the door" % [g.current_region(), g.player.pos, Vector2(g.player.pos.x - float(door.x), g.player.pos.z - float(door.z)).length()])
	await _dev_snap(base + "_3out.png")
	print("DOOR PASS")
	get_tree().quit(0)

## Dev: --scene=<story scene id> plays that story cutscene (even if seen); with --sceneshots=<png base> it saves
## <base>_talk.png (first line typed out) and quits. --screen=cutscene --sceneshots=<base>: a boss fight scene, adding
## <base>_clash.png (the clash flash) and <base>_handoff.png (1 s into the real fight). Lines advance every 1.6 s.
func _dev_scene() -> void:
	while play == null or play_ui == null:
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	var id := str(_args.scene)
	play.scenes.seen.erase("story:" + id)
	var enemy := ""
	if _args.has("with"):   # --with=<enemy key or character id> stands in for "boss"
		enemy = str(_args.with)
	for sc: Dictionary in play.scenes.story_chain([id], enemy):
		play_ui.play_scene(sc)
	if _args.has("sceneshots"): _dev_scene_shots(str(_args.sceneshots))

func _dev_scene_shots(base: String) -> void:
	var c := play_ui.cutscene
	while not c.active:
		await get_tree().process_frame
	var talk := false
	var clash := false
	var since := 0.0
	while c.active:
		await get_tree().process_frame
		var st := c.stage
		if st == null: continue
		if not st.line.is_empty():
			since += get_process_delta_time()
			if not talk and since > 1.2 and str(st.line.get("who", "")) != "":
				talk = true
				await _dev_snap(base + "_talk.png")
			if since > 1.6:
				since = 0.0
				c.next(); c.next()
		elif not clash and st.flash > 0.5:
			clash = true
			await _dev_snap(base + "_clash.png")
	await get_tree().create_timer(1.0).timeout
	await _dev_snap(base + "_handoff.png")
	get_tree().quit(0)

class DevRoom extends RefCounted:
	var rows: Array = []
	func teammates(_id: String) -> Array: return rows
var _dev_room := DevRoom.new()

func _dev_snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SNAP %s · fps %d" % [path, Engine.get_frames_per_second()])

## Dev (session smoke): --tour=<zone,zone,...> [--doorshot=<png base>]: travels through those worlds in play (a
## screenshot in each), fights the nearest enemy, pauses (which saves) and resumes, reloads the slot and checks it
## comes back in the same world at the same spot. Prints TOUR lines and quits (exit 1 on a failure).
func _dev_tour() -> void:
	var base := str(_args.get("doorshot", "C:/Users/Public/dl_tour"))
	for zid: String in str(_args.tour).split(","):
		var t0 := Time.get_ticks_msec()
		while play == null or play_ui == null:
			await get_tree().process_frame
		if play.game.current_region() != zid and play.game.zone.id != zid:
			play.travel(zid)
		while Time.get_ticks_msec() - t0 < 120000 and (play == null or play_ui == null or (play.game.current_region() != zid and play.game.zone.id != zid)):
			await get_tree().process_frame
		if play == null or (play.game.current_region() != zid and play.game.zone.id != zid):
			print("TOUR FAIL: never arrived in %s" % zid)
			get_tree().quit(1)
			return
		print("TOUR arrived in %s (%s) after %d ms" % [zid, play.game.zone.id, Time.get_ticks_msec() - t0])
		await get_tree().create_timer(3.0).timeout
		await _dev_snap("%s_%s.png" % [base, zid])
	var g: RuleGame = play.game
	if g.combat.enemies.is_empty():
		print("TOUR no enemy in %s to fight" % g.zone.id)
	else:
		var e: Dictionary = g.combat.enemies[0]
		for c: Dictionary in g.combat.enemies:
			if (c.pos as Vector3).distance_to(g.player.pos) < (e.pos as Vector3).distance_to(g.player.pos): e = c
		var hp0 := float(e.health)
		var ep: Vector3 = e.pos
		g.player.pos = Vector3(ep.x + 2.2, g.zone.height_at(ep.x + 2.2, ep.z) + 0.1, ep.z)
		play.prev_pos = g.player.pos
		play.forced = {"lock_on": true}
		await get_tree().create_timer(0.2).timeout
		for k in 8:
			play.forced = {"melee": true}
			await get_tree().create_timer(0.15).timeout
			play.forced = {"melee": false}
			await get_tree().create_timer(0.25).timeout
		await _dev_snap(base + "_fight.png")
		play.forced = {}
		print("TOUR fight %s: health %.0f -> %.0f (player health %.0f)" % [e.get("name", e.id), hp0, float(e.health), float(g.player.health)])
	set_paused(true)
	await get_tree().create_timer(1.0).timeout
	await _dev_snap(base + "_pause.png")
	set_paused(false)
	await get_tree().create_timer(0.5).timeout
	var where: String = play.game.current_region()
	var at: Vector3 = play.game.player.pos
	var idx: int = play.slot_index
	play.save_now()
	start_game(idx)   # load the slot again, as from the title screen
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 120000 and (play == null or play_ui == null or play.game.player.pos == Vector3.ZERO):
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var back: String = play.game.current_region()
	var moved: float = (play.game.player.pos as Vector3).distance_to(at)
	print("TOUR reloaded slot %d: %s -> %s, %.1f m from the saved spot" % [idx, where, back, moved])
	await _dev_snap(base + "_reload.png")
	print("TOUR PASS" if back == where and moved < 3.0 else "TOUR FAIL: the reload is not where the game was saved")
	get_tree().quit(0 if back == where and moved < 3.0 else 1)

func _dev_shot_setup() -> void:
	while play == null or play_ui == null:
		await get_tree().process_frame

	if _args.has("noui"):
		play_ui.visible = false
	if _args.has("style"):   # dev: --style=<id> picks the fighting style (GPU recordings of the combos)
		play.game.set_style(str(_args.style))
	if _args.has("form"):   # dev: --form=<id> transforms the dev fighter (with --forms=1) for screenshots
		await get_tree().create_timer(0.8).timeout
		play.game.player.ki = play.game.player.maxKi
		play.game.select_form(str(_args.form))
	if _args.has("at"):   # dev: --at=<road z> on a road world, or x,z[,yawDeg]: stand there (and --pitch=<rad> to look up);
		var c: PackedStringArray = str(_args.at).split(",")   # --local=1: x,z in the --zone area's own frame on a planet
		var ax := float(c[0]) if c.size() > 1 else 0.0
		var az := float(c[1]) if c.size() > 1 else float(c[0])
		var p: Dictionary = play.game.zone.place(ax, az)
		if _args.has("local") and _args.has("zone"):
			p = play.game.zone.place_in(str(_args.zone), ax, az)
		play.game.player.pos = Vector3(p.x, play.game.zone.height_at(p.x, p.z) + 0.1, p.z)
		play.prev_pos = play.game.player.pos
		if c.size() > 2:
			play.follow.set_yaw(deg_to_rad(float(c[2])))
			play.game.player.yaw = play.follow.yaw
	if _args.has("face"):   # dev: --face=x,z turns the camera toward a point
		var fc: PackedStringArray = str(_args.face).split(",")
		var pp: Vector3 = play.game.player.pos
		play.follow.set_yaw(atan2(float(fc[0]) - pp.x, float(fc[1]) - pp.z))
		play.game.player.yaw = play.follow.yaw
	if _args.has("pitch"):
		await get_tree().create_timer(0.5).timeout
		play.follow.pitch = float(_args.pitch)
	if _args.has("press"):   # dev: --press=<action>[@secs][,...] taps keys after loading (e.g. pause@3,lock_on@4)
		for k: String in str(_args.press).split(","):
			var a := k.split("@")
			get_tree().create_timer(float(a[1]) if a.size() > 1 else 1.0).timeout.connect(func() -> void: input.press(a[0]))
	if _args.has("dusk"):   # dev: --dusk=1 dims the sun and sky so lights read (Winter Festival screenshots)
		for sun: DirectionalLight3D in play.find_children("*", "DirectionalLight3D", true, false): sun.light_energy *= 0.25
		for we: WorldEnvironment in play.find_children("*", "WorldEnvironment", true, false):
			we.environment.ambient_light_energy *= 0.4; we.environment.background_energy_multiplier *= 0.35
	if _args.has("walk"):
		_dev_walk(float(_args.walk))

func _dev_walk(secs: float) -> void:
	await get_tree().create_timer(1.0).timeout
	if play == null: return
	var yaw: float = play.follow.yaw
	if _args.has("fly"):   # take off first (dev: --fly=1), then climb a little (set directly: a forced press
		play.game.player.flying = true   # would toggle twice when a frame runs two steps, e.g. while recording)
		play.game.player.onGround = false
		play.forced = {"ascend": true}
		await get_tree().create_timer(1.2).timeout
	play.forced = {"charge": true} if _args.has("charge") else {"move_x": sin(yaw), "move_z": cos(yaw), "sprint": _args.has("sprint")}
	await get_tree().create_timer(secs).timeout
	if play != null: play.forced = {}

var _worst := 0.0   # dev: longest frame after loading (printed with --shot)
var _hitches := 0
func _process(delta: float) -> void:
	_frames += 1
	if _frames > 120:
		_worst = maxf(_worst, delta)
		if delta > 0.05:
			_hitches += 1
			if _args.has("shot"): print("hitch at frame %d: %.0f ms" % [_frames, delta * 1000.0])
	var steps := Clock.advance(delta)
	if play != null:
		var used := play_ui.handle_input() if play_ui != null else false
		if not used and input.pressed("pause"):
			set_paused(not play.paused)
		if used: input.end_tick()
		for k in steps:
			play.step(Clock.STEP)
			input.end_tick()
			if play == null: break
		if play != null:
			play.render(delta, Clock.alpha)
			if play_ui != null: play_ui.refresh(delta)
	elif menu != null:
		_menu_t += delta
		var cam: Camera3D = menu.get_node("Camera")
		var zone: RefCounted = menu.get_child(0).get_meta("zone")
		var a := _menu_t * 0.025 + 0.8
		var x := sin(a) * 120.0; var z := cos(a) * 120.0
		var wl: float = zone.water.level if zone.water != null and zone.water is Dictionary and zone.water.has("level") else -1e9
		cam.global_position = Vector3(x, maxf(zone.height_at(x, z), wl) + 14.0, z)
		cam.look_at(Vector3(sin(a + 0.9) * 60.0, 10.0, cos(a + 0.9) * 60.0))
		input.end_tick()
	if _args.has("smoke") and _frames >= 30:
		print("smoke ok: Data errors=%d, slots=%d, actions=%s" % [Data.errors.size(), SaveStore.list_slots().size(), InputMap.has_action("flight")])
		get_tree().quit(0)
	if _args.has("shot") and _frames >= int(_args.get("frames", "120")):
		var img := get_viewport().get_texture().get_image()
		var out := str(_args.shot)
		if out.ends_with(".webp"): img.save_webp(out, true, 0.86)   # website images
		elif out.ends_with(".jpg"): img.save_jpg(out, 0.88)
		else: img.save_png(out)
		var vrid := get_viewport().get_viewport_rid()
		print("WORST frame %.1f ms · hitches over 50 ms: %d" % [_worst * 1000.0, _hitches])
		if play != null:
			var gp: Vector3 = play.game.player.pos
			print("PLAYER at %s · ground %.2f · zone %s/%s" % [gp, play.game.zone.height_at(gp.x, gp.z), play.game.zone.id, play.game.current_region()])
		print("RENDER gpu %.2f ms · cpu %.2f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(vrid), RenderingServer.viewport_get_measured_render_time_cpu(vrid)])
		if play != null and play.prof_frames > 0:
			var parts: PackedStringArray = []
			for k: String in play.prof:
				parts.append("%s %.2f" % [k, float(play.prof[k]) / play.prof_frames / 1000.0])
			print("PROF ms/frame: ", " · ".join(parts), " (enemies %d)" % play.game.combat.enemies.size())
		print("shot fps %d · draws %d · objects %d · tris %dk · nodes %d · lights %d · frame %.1f ms" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			get_tree().root.find_children("*", "Light3D", true, false).size(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		get_tree().quit(0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if play != null:
			play.save_now()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_exit_watchdog()

## Safety net (user report 2026-11-03: the window hung "Not Responding" after closing): once the game has saved,
## if shutting down takes longer than a few seconds, the process ends itself.
var _watchdog: Thread
func _exit_watchdog() -> void:
	if _watchdog != null or OS.has_feature("editor"):
		return
	_watchdog = Thread.new()
	_watchdog.start(func() -> void:
		OS.delay_msec(6000)
		OS.kill(OS.get_process_id()))
