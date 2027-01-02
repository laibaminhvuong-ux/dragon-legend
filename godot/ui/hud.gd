class_name Hud
extends Control
# The play HUD (port of web/src/ui/hud.js + the rpg overlay's tracker/prompt/actions): health, ki and XP bars,
# level, power level, zeni, zone and form, toasts, the lock-on target, the interact prompt, quest tracker, action
# hints, cooldown/charge progress, the respawn notice and the aim reticle. Reads rules state only.

const TOAST_SECONDS := 3.4
const MAX_TOASTS := 4
var play: PlaySession
var _name: Label
var _form: Label
var _hp: StyleBar
var _ki: StyleBar
var _xp: StyleBar
var _hp_text: Label
var _ki_text: Label
var _meta: Label
var _portrait: Control
var _points: Button
var _toasts: VBoxContainer
var _target: Label
var _target_phase: Label
var _target_panel: PanelContainer
var boss_bar: StyleBar
var _target_id := ""
var _phase_pop: Label
var _vignette: TextureRect
var _prompt: Label
var _tracker: VBoxContainer
var _next: Label
var _keys: PanelContainer
var _keys_row: HBoxContainer
var _keys_stamp := ""
var _progress: Label
var _death: Label
var _fps: Label
var direction: QuestDirection
var _reticle: Control
var _stamp := ""
var _quest_stamp := ""
var _timer := 0.0
var _filled := false
var _level := 1
var _ki_tint := Color.WHITE
var _zeni_seen := -1          # last zeni total shown; a rise plays the coin sound
var _sting_ms := -100000      # last level/quest sting, so its zeni reward does not stack a coin sound on top
var open_menu: Callable   # set by main: opens the fighter menu on a tab

func _init(p: PlaySession) -> void:
	play = p
	name = "Hud"
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# low health: the screen edge warms to the style's danger colour (behind everything)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 1)); g.set_offset(0, 0.6)
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 128; gt.height = 72
	_vignette = TextureRect.new(); _vignette.texture = gt
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT); _vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE; _vignette.visible = false
	add_child(_vignette)
	# top-left: the fighter (portrait with the level badge, HP with damage trail, ki cells, XP)
	var left := PanelContainer.new()
	UiKit.style_panel(left, "hud")
	var column := VBoxContainer.new()   # the fighter card with the toast feed under it
	column.position = Vector2(18, 16)
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(left)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14)
	left.add_child(row)
	_portrait = Control.new(); _portrait.custom_minimum_size = Vector2(84, 94)
	_portrait.draw.connect(func() -> void: UiKit.style.draw_portrait(_portrait, Rect2(Vector2.ZERO, _portrait.size), _ki_tint, "Lv %d" % _level))
	row.add_child(_portrait)
	var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 5)
	row.add_child(lv)
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 10)
	lv.add_child(head)
	_name = UiKit.label("", "HeaderMedium")
	head.add_child(_name)
	_form = UiKit.label("", "Muted")
	_form.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_form)
	_hp = UiKit.bar("hp", 24.0)
	_hp.custom_minimum_size.x = 290
	_hp_text = UiKit.label("")
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT); _hp_text.offset_right = -16
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.add_theme_constant_override("outline_size", 6)
	_hp.add_child(_hp_text)
	lv.add_child(_hp)
	_ki = UiKit.bar("ki", 14.0)
	_ki.custom_minimum_size.x = 290
	lv.add_child(_ki)
	_xp = UiKit.bar("xp", 5.0)
	_xp.custom_minimum_size.x = 290
	lv.add_child(_xp)
	var meta := HBoxContainer.new(); meta.add_theme_constant_override("separation", 14)
	lv.add_child(meta)
	_ki_text = UiKit.label("", "Muted")
	meta.add_child(_ki_text)
	_meta = UiKit.label("", "Muted")
	meta.add_child(_meta)
	_points = UiKit.button("", func() -> void: if open_menu.is_valid(): open_menu.call("Stats"), true)
	_points.visible = false
	lv.add_child(_points)
	# top-right: quests
	var right := PanelContainer.new()
	UiKit.style_panel(right, "card")
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-380, 16)
	right.custom_minimum_size = Vector2(360, 0)
	right.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(right)
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	rv.add_child(UiKit.label("Quests · hold Alt to click", "HeaderMedium"))
	_tracker = VBoxContainer.new()
	rv.add_child(_tracker)
	_next = UiKit.label("", "Muted", true)
	rv.add_child(_next)
	# top centre: the target / boss bar with phase marks
	_target_panel = PanelContainer.new()
	UiKit.style_panel(_target_panel, "boss")
	_target_panel.anchor_left = 0.5; _target_panel.anchor_right = 0.5
	_target_panel.offset_left = -290; _target_panel.offset_right = 290; _target_panel.offset_top = 14
	_target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_panel.visible = false
	add_child(_target_panel)
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 4)
	_target_panel.add_child(tv)
	var th := HBoxContainer.new()
	tv.add_child(th)
	_target = UiKit.label("", "HeaderMedium")
	_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target.clip_text = true
	th.add_child(_target)
	_target_phase = UiKit.label("", "Muted")
	th.add_child(_target_phase)
	boss_bar = UiKit.bar("boss", 18.0)
	boss_bar.custom_minimum_size.x = 540
	tv.add_child(boss_bar)
	_phase_pop = UiKit.label("", "HeaderLarge")
	_phase_pop.anchor_left = 0.5; _phase_pop.anchor_right = 0.5
	_phase_pop.anchor_top = 0.3; _phase_pop.anchor_bottom = 0.3
	_phase_pop.offset_left = -300; _phase_pop.offset_right = 300
	_phase_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_pop.add_theme_font_size_override("font_size", 46)
	_phase_pop.add_theme_constant_override("outline_size", 10)
	UiKit.tint(_phase_pop, "font_color", "accent")
	UiKit.tint(_phase_pop, "font_outline_color", "on_accent")
	_phase_pop.pivot_offset = Vector2(300, 28)
	_phase_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_pop.visible = false
	add_child(_phase_pop)
	# toasts (a feed under the fighter card: the top centre belongs to the boss bar and the tutorial), prompt, hints
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_toasts)
	_prompt = _centered_label(Vector2(0, 0.66), 24, Color.WHITE)
	_death = _centered_label(Vector2(0, 0.42), 40, Color("#ff7a6a"))
	_progress = _centered_label(Vector2(0, 0.86), 17, Color.WHITE)
	UiKit.tint(_progress, "font_color", "ghost" if UiKit.style.id == "sky_scroll" else "accent")
	_keys = PanelContainer.new()
	UiKit.style_panel(_keys, "strip")
	_keys.anchor_left = 0.5; _keys.anchor_right = 0.5; _keys.anchor_top = 1.0; _keys.anchor_bottom = 1.0
	_keys.grow_horizontal = Control.GROW_DIRECTION_BOTH; _keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_bottom = -14
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keys)
	_keys_row = HBoxContainer.new(); _keys_row.add_theme_constant_override("separation", 16)
	_keys.add_child(_keys_row)
	_fps = UiKit.label("", "Muted")
	_fps.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); _fps.position = Vector2(18, -32)
	_fps.add_theme_constant_override("outline_size", 4)
	add_child(_fps)
	direction = QuestDirection.new(p)
	add_child(direction)
	_reticle = Reticle.new()
	add_child(_reticle)
	Events.notify.connect(toast)
	Events.levelup.connect(_on_levelup)
	Events.quest_accepted.connect(_on_quest_accepted)
	Events.quest_completed.connect(_on_quest_completed)
	Events.rift_boss_phase.connect(on_boss_phase)
	_on_ui_style()

## The HP numbers shrink until they fit inside 36 % of the bar and its height (5-digit values in Neon Ki's wide font).
var _hp_fit := -1
func fit_hp_text() -> void:
	_hp_fit = _hp_text.text.length()
	var font := _hp_text.get_theme_font("font")
	var room := Vector2(_hp.custom_minimum_size.x * 0.36, _hp.custom_minimum_size.y)
	var size := UiKit.style.size_body
	while size > 10 and (font.get_string_size(_hp_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room.x or font.get_height(size) > room.y + 2.0):
		size -= 1
	_hp_text.add_theme_font_size_override("font_size", size)

## Style switch (UiKit.restyle): cell count and the key strip follow the new look.
func _on_ui_style() -> void:
	_hp_fit = -1
	_ki.cells = UiKit.style.ki_cells
	_keys_stamp = ""
	UiKit.tint(_progress, "font_color", "ghost" if UiKit.style.id == "sky_scroll" else "accent")

## A boss entered a new phase: the bar shakes, the lost chunk shatters, the phase name pops (once per event).
func on_boss_phase(d: Dictionary) -> void:
	var phase := int(d.get("phase", 0))
	if phase <= 0:
		return
	var ticks: Array = boss_bar.ticks
	var at: float = ticks[phase - 1] if phase - 1 < ticks.size() else boss_bar.value
	var from: float = ticks[phase - 2] if phase >= 2 and phase - 2 < ticks.size() else 1.0
	boss_bar.break_phase(at, from)
	UiKit.sfx(self, "crack")
	_phase_pop.text = str(d.get("name", "")).capitalize()
	_phase_pop.visible = _phase_pop.text != ""
	_phase_pop.scale = Vector2(1.6, 1.6); _phase_pop.modulate.a = 1.0
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_phase_pop, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.1)
		tw.tween_property(_phase_pop, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func() -> void: _phase_pop.visible = false)

func _exit_tree() -> void:
	for pair: Array in [[Events.notify, toast], [Events.levelup, _on_levelup], [Events.quest_accepted, _on_quest_accepted], [Events.quest_completed, _on_quest_completed], [Events.rift_boss_phase, on_boss_phase]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])

func _on_levelup(level: int, _gained: int) -> void:
	toast("Level up! Level %d" % level)
	_sting("level_up")

func _on_quest_accepted(_id: String, _title: String) -> void:
	_sting("quest_accept")

func _on_quest_completed(_id: String, _title: String) -> void:
	_sting("quest_complete")

func _sting(id: String) -> void:
	if GameSfx.play(self, id): _sting_ms = Time.get_ticks_msec()

func _centered_label(anchor: Vector2, size: int, color: Color) -> Label:
	var l := UiKit.label("")
	l.anchor_left = 0.0; l.anchor_right = 1.0; l.anchor_top = anchor.y; l.anchor_bottom = anchor.y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func toast(text: String) -> void:
	if text == "":
		return
	var p := PanelContainer.new()
	UiKit.style_panel(p, "toast")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label(RuleRuntime.rename_text(text), "", true)
	p.add_child(l)
	p.set_meta("life", TOAST_SECONDS)
	_toasts.add_child(p)
	UiKit.sfx(self, "toast")
	while _toasts.get_child_count() > MAX_TOASTS:
		var first := _toasts.get_child(0)
		_toasts.remove_child(first); first.queue_free()

func update_hud(dt: float) -> void:
	for t in _toasts.get_children():
		var life := float(t.get_meta("life")) - dt
		t.set_meta("life", life)
		t.modulate.a = clampf(life / 0.4, 0.0, 1.0)
		if life <= 0.0:
			_toasts.remove_child(t); t.queue_free()
	var g := play.game
	if g == null:
		return
	var s := g.hud()
	_name.text = "%s · Lv %d" % [s.raceName, int(s.level)]
	_form.text = ("" if str(s.formName) == "Base" else str(s.formName) + " · ") + str(s.zoneName)
	if int(s.level) != _level or not _filled:
		_level = int(s.level)
		var hex := RuleRuntime.ki_color(g.slot.get("appearance", {}))
		_ki_tint = Color.hex((hex << 8) | 0xff)   # the fighter's own ki colour as the portrait emblem
		_portrait.queue_redraw()
	var hp := clampf(float(s.health) / maxf(1.0, float(s.maxHealth)), 0.0, 1.0)
	var ki := clampf(float(s.ki) / maxf(1.0, float(s.maxKi)), 0.0, 1.0)
	var xp := clampf(float(s.xp) / maxf(1.0, float(s.xpNext)), 0.0, 1.0)
	if not _filled or hp >= 1.0 and _hp.value <= 0.0:   # first frame / respawn: no damage trail
		_filled = true
		_hp.snap(hp); _ki.snap(ki); _xp.snap(xp)
	_hp.value = hp; _ki.value = ki; _xp.value = xp
	_hp_text.text = "%d / %d" % [ceili(float(s.health)), int(s.maxHealth)]
	if _hp_text.text.length() != _hp_fit:
		fit_hp_text()
	_ki_text.text = "Ki %d / %d" % [int(s.ki), int(s.maxKi)]
	_vignette.visible = _hp.is_low()
	if _vignette.visible:
		_vignette.self_modulate = Color(UiKit.style.c.hp_low, 0.38 + 0.14 * sin(Time.get_ticks_msec() * 0.007))
	_meta.text = "PL %s · %s zeni" % [_grouped(int(s.powerLevel)), _grouped(int(s.zeni))]
	_hp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85) if UiKit.style.id != "sky_scroll" else Color(UiKit.style.c.on_accent, 0.9))
	if _zeni_seen >= 0 and int(s.zeni) > _zeni_seen and Time.get_ticks_msec() - _sting_ms > 1500:
		GameSfx.play(self, "zeni")
	_zeni_seen = int(s.zeni)
	_points.visible = int(s.statPoints) > 0
	_points.text = "%d stat point%s · %s" % [int(s.statPoints), "" if int(s.statPoints) == 1 else "s", UiKit.key_name("menu")]
	_fps.visible = bool(Settings.get_value("showFps"))
	if _fps.visible: _fps.text = "%d fps" % Engine.get_frames_per_second()
	(_reticle as Reticle).refresh(play)
	direction.refresh()
	_timer += dt
	if _timer < 0.1:
		return
	_timer = 0.0
	_slow_update()

func _slow_update() -> void:
	var story := play.story
	var c: Dictionary = play.game.combat.snapshot()
	var inter: Variant = story.interaction()
	var rows: Array = story.tracker()
	var w: Variant = story.waypoint()
	var p: Dictionary = play.game.player
	var frozen := play.is_frozen()
	_prompt.visible = inter is Dictionary and not frozen
	_prompt.text = "[%s] %s · %s" % [UiKit.key_name("interact"), inter.action, inter.name] if inter is Dictionary else ""
	var ui_node: Node = get_parent()
	if not inter is Dictionary and not frozen and ui_node != null and ui_node.has_method("near_board") and ui_node.near_board():
		_prompt.visible = true
		_prompt.text = "[%s] Mission Board · Rift Patrol" % UiKit.key_name("interact")
	if not frozen and ui_node != null and ui_node.has_method("near_guild_map") and ui_node.near_guild_map():   # the map wins the key (PlayUi)
		_prompt.visible = true
		_prompt.text = "[%s] Event Map · Adventurers' Guild" % UiKit.key_name("interact")
	_rift_panel(frozen)
	_key_strip(c.get("target") is Dictionary, str(c.get("techniqueName", "Energy Wave")), bool(p.get("flying", false)))
	var tgt: Variant = c.get("target")
	_target_panel.visible = tgt is Dictionary
	if tgt is Dictionary:
		_target.text = "%s · Lv. %d" % [tgt.name, int(tgt.level)]
		var ticks: Array = tgt.get("phases", [])
		var phase := 0
		var ratio := float(tgt.health) / maxf(1.0, float(tgt.maxHealth))
		for t: float in ticks:
			if ratio <= t: phase += 1
		_target_phase.text = ("Phase %d of %d · " % [phase + 1, ticks.size() + 1] if not ticks.is_empty() else "") + "%d / %d" % [ceili(float(tgt.health)), ceili(float(tgt.maxHealth))]
		if str(tgt.id) != _target_id:
			_target_id = str(tgt.id)
			boss_bar.snap(ratio)
		boss_bar.ticks = ticks
		boss_bar.value = ratio
	else:
		_target_id = ""
	var bits: Array[String] = []
	if float(c.get("beamCharge", 0.0)) > 0.0: bits.append("charging %d%%" % roundi(float(c.beamCharge) * 100.0))
	if p.get("boosting", false): bits.append("Rocket boost %ds" % ceili(float(p.get("boostRemaining", 0.0))))
	elif float(p.get("boostCooldown", 0.0)) > 0.0: bits.append("Boost ready in %.0fs" % ceilf(float(p.boostCooldown)))
	if float(c.get("beamCd", 0.0)) > 0.0: bits.append("%s cooldown %.1fs" % [c.get("techniqueName", ""), float(c.beamCd)])
	if float(c.get("instinctFocus", 0.0)) > 0.0: bits.append("UI focus %.1fs" % float(c.instinctFocus))
	if str(play.game.player.form).begins_with("UI"):
		bits.append("Instinct rest %ds" % ceili(float(c.get("instinctRecharge", 0.0))) if int(c.get("instinctDodges", 1)) <= 0 else "Dodges %d" % int(c.get("instinctDodges", 20)))
	var av: Dictionary = c.get("avatar", {})
	if av.get("active", false): bits.append("Avatar %.1fs" % float(av.get("remaining", 0.0)))
	elif float(av.get("cooldown", 0.0)) > 0.0: bits.append("Avatar cooldown %.1fs" % float(av.cooldown))
	var kai: Dictionary = c.get("kaioken", {})
	if kai.get("active", false): bits.append("Kaiyoken x%d: %.1fs" % [int(kai.get("rank", 2)), float(kai.get("remaining", 0.0))])
	elif float(kai.get("cooldown", 0.0)) > 0.0: bits.append("Kaiyoken cooldown %.1fs" % float(kai.cooldown))
	_progress.text = " · ".join(bits)
	var respawn := float(c.get("respawn", 0.0))
	_death.visible = respawn > 0.0
	_death.text = "Defeated · respawning in %ds" % ceili(respawn)
	var rows_key := JSON.stringify(rows)
	if rows_key != _quest_stamp:
		_quest_stamp = rows_key
		for ch in _tracker.get_children():
			_tracker.remove_child(ch)
			ch.queue_free()
		for row: Dictionary in rows:
			var box := VBoxContainer.new()
			var id: String = row.id
			var select := UiKit.button(("◆ " if row.get("tracked",false) else "")+str(row.title),func() -> void: select_quest(id))
			select.tooltip_text = "Track this quest and show the next direction"
			box.add_child(select)
			var obj := UiKit.label("%s%s" % [row.get("objective", ""), (" · " + str(row.progress)) if str(row.get("progress", "")) != "" else ""], "Muted", true)
			obj.custom_minimum_size.x = 320
			box.add_child(obj)
			if str(row.get("where", "")) != "":
				box.add_child(UiKit.label(str(row.where), "Muted"))
			_tracker.add_child(box)
	var n: Variant = story.next_main()
	if w is Dictionary:
		_next.text = "%s · %d m" % [w.get("text", ""), roundi(Vector2(float(w.x) - p.pos.x, float(w.z) - p.pos.z).length())]
	elif story.navigation()!=null:
		_next.text = story.navigation().text
	elif n is Dictionary and n.get("locked", false):
		_next.text = "Next story: %s · requires Lv. %d. Take a Training Guide patrol to level up." % [n.title, int(n.level)]
	elif n is Dictionary and n.get("giver") != null:
		_next.text = "Next story: %s · %s · %s" % [n.title, n.giver, n.get("zone", "")]
	else:
		var rs: Dictionary = play.game.rift_story() if play.game.has_method("rift_story") else {}
		if not rs.is_empty() and not rs.get("done", false):
			_next.text = "Rift story · Chapter %d/%d: %s · %s > Quests > Continue story" % [int(rs.chapter), int(rs.total), str(rs.name), UiKit.key_name("menu")]
		else:
			_next.text = "Speak to a Training Guide for repeatable combat quests."

## Bottom keycaps: only the keys that matter now (fighting vs exploring).
func _key_strip(fighting: bool, technique: String, flying: bool) -> void:
	var keys: Array = [["melee", "Melee"], ["ki_blast", "Ki blast"], ["beam", technique], ["block", "Guard"], ["lock_on", "Release"], ["charge", "Charge"]] if fighting \
		else [["flight", "Land" if flying else "Fly"], ["sprint", "Run" if not play.fast_mode else "Run (on)"], ["dash", "Dash"], ["interact", "Talk"], ["menu", "Menu"], ["map", "Map"]]
	if play.story.has_method("transfer_learned") and play.story.transfer_learned():
		keys.append(["instant_transfer", "Transfer"])
	if play.game != null and str(play.game.player.form) != "":
		keys.append(["aura", "Aura"])
	var stamp := JSON.stringify(keys) + UiKit.key_name("melee") + UiKit.key_name("menu")
	if stamp == _keys_stamp:
		return
	_keys_stamp = stamp
	for ch in _keys_row.get_children():
		_keys_row.remove_child(ch); ch.queue_free()
	for k: Array in keys:
		_keys_row.add_child(UiKit.keycap(UiKit.key_name(k[0]), k[1]))

func select_quest(id: String) -> void:
	if play.story.track_quest(id):
		play.save_now()
		_quest_stamp = ""
		_slow_update()
		direction.refresh()
		toast("Quest tracked. Follow the gold objective marker.")

static func _grouped(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## The locked target's name and how to let go, under the reticle.
static func lock_hint(target_name: String, key: String) -> String:
	return "%s\n%s · release" % [target_name, key]

class Reticle extends Control:
	var on := false
	var locked := false
	var hint: Label
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(28, 28)
		hint = UiKit.label("")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", UiKit.style.size_small)
		hint.add_theme_constant_override("outline_size", 5)
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		add_child(hint)
	func refresh(p: PlaySession) -> void:
		on = false
		if p.game == null or float(p.game.player.health) <= 0.0 or p.is_frozen() or p.camera == null or not p.camera.is_inside_tree():
			visible = false
			return
		var aim: Dictionary = p.game.combat.aim_state()
		var pt: Vector3 = RuleRuntime.vector(aim.get("point", Vector3.ZERO))
		if p.camera.is_position_behind(pt):
			visible = false
			return
		var sp := p.camera.unproject_position(pt)
		visible = true
		locked = aim.get("locked", false)
		hint.visible = locked
		if locked:
			hint.text = Hud.lock_hint(str(p.game.combat.locked().get("name", "")), UiKit.key_name("lock_on"))
			hint.size = Vector2.ZERO
			hint.position = Vector2(size.x * 0.5 - hint.get_combined_minimum_size().x * 0.5, size.y + 4)
		position = sp - size * 0.5
		queue_redraw()
	func _draw() -> void:
		var c := Color("#ff6a4a") if locked else Color(1, 1, 1, 0.85)
		var m := size * 0.5
		draw_arc(m, 7.0 if locked else 4.0, 0, TAU, 24, c, 2.0, true)
		if locked:
			for a in 4:
				var d := Vector2.from_angle(a * PI / 2.0 + PI / 4.0)
				draw_line(m + d * 10.0, m + d * 14.0, c, 2.0, true)

# ----------------------------------------------------------------------------------------- Rift Patrol tracker
var _rift_label: Label
## The active Rift mission: name, timer, objectives with progress, allies' health (top centre).
func _rift_panel(frozen: bool) -> void:
	var g: Variant = play.game
	var m: Dictionary = g.active_rift_mission() if g != null and g.has_method("active_rift_mission") else {}
	var show: bool = not m.is_empty() and str(m.get("status", "")) == "active" and not frozen
	if _rift_label == null:
		_rift_label = UiKit.label("", "HeaderMedium")
		_rift_label.anchor_left = 0.5; _rift_label.anchor_right = 0.5
		_rift_label.offset_left = -260; _rift_label.offset_right = 260; _rift_label.offset_top = 132
		_rift_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rift_label.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
		_rift_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1))
		_rift_label.add_theme_constant_override("outline_size", 8)
		add_child(_rift_label)
	_rift_label.visible = show
	if not show:
		return
	var t := float(m.get("timer", 0.0))
	var lines: PackedStringArray = ["Chapter %d · %s" % [int(m.get("chapter", 0)), str(m.get("arcName", ""))],
		"RIFT · %s · %d:%02d%s" % [str(m.name), int(t) / 60, int(t) % 60, "  (★ under 4:00)" if t <= 240.0 else ""]]
	for o: Dictionary in m.get("objectives", []):
		if o.has("count"):
			lines.append("%s  %d / %d" % [str(o.text), int(o.get("progress", 0)), int(o.count)])
		else:
			lines.append(str(o.text))
	var allies: Variant = g.combat.get("allies")
	if allies is Array:
		for a: Dictionary in allies:
			lines.append("Ally %s  %d%%" % [str(a.name), roundi(100.0 * float(a.health) / maxf(1.0, float(a.maxHealth)))])
	_rift_label.text = "\n".join(lines)
