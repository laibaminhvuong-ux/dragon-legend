extends Node3D
const DRAW_RANGE := 200.0   # metres; enemies further away are hidden and not animated
# Combat presentation (port of web/src/combat/view.js, with better effects). Reads RuleCombat's entities and
# events only; it never awards damage or rewards. Enemies are Fighters with name tags and health bars. Techniques and
# hits are drawn by SkillDirector / FxPool; this view adds what belongs to the whole picture: swing strokes, dash,
# take-off, landing and slam effects, camera shake and punch-in, the impact frame and speed lines (FxScreen).

const ENERGY := preload("res://fx/shaders/energy.gdshader")
const BAR := preload("res://fx/shaders/bar.gdshader")

var combat: RuleCombat
var camera: Camera3D
var views: Dictionary = {}      # enemy id -> {fighter, tag, bar}
var effects: Array = []         # {node, life, kind}
var avatar: Node3D
var _energy_mat: ShaderMaterial
var _bar_mat: ShaderMaterial
var flourish_root: Node3D
var audio: CombatAudio
var skill_fx: SkillDirector   # Codex's per-skill effects and sound bank (presentation rebuild 2026-11-04)
var _attack_poses: Dictionary = {}
var _reactions: Dictionary = {}
var _charge_age := 0.0
var _last_form := ""
var _reaction_serial := 0
var _hitstops: Dictionary = {}   # fighter id -> {serial, value}: impact freeze for attacker and victim (visual only)
var _bar_mesh: QuadMesh
var screen: FxScreen
var _moves: Dictionary = {}      # fighter id -> {ground, flying, fall}: last frame, for take-offs, landings and slams
var _slams: Array = []           # [{at, id, power}] finishers whose victim hits the ground a moment later
var _dust_clock := 0.0
var _clock := 0.0
const DUST := {"grass": 0xc9b892, "dirt": 0xc7a47c, "sand": 0xe9d3a0, "snow": 0xf3f7ff, "rock": 0xb9b0a6, "stone": 0xbdb8b4, "white": 0xf2efe8, "water": 0xd6efff}
const STROKES := {"jab": [0.0, 0.0], "cross": [0.1, 0.0], "hook": [0.15, 0.25], "palm_strike": [0.0, 0.0], "leg kick": [0.0, -0.75], "knee": [1.35, -0.2],
	"spin_kick": [0.1, 0.15], "uppercut": [1.45, 0.1], "axe_kick": [1.5, 0.2]}   # tilt of the swing (rad), height off the chest (m)

func _init(c: RuleCombat, cam: Camera3D) -> void:
	name = "Combat"
	combat = c
	camera = cam
	_energy_mat = ShaderMaterial.new(); _energy_mat.shader = ENERGY
	_avatar_mat = ShaderMaterial.new(); _avatar_mat.shader = AVATAR_SHADER
	_bar_mat = ShaderMaterial.new(); _bar_mat.shader = BAR
	_bar_mesh = QuadMesh.new(); _bar_mesh.size = Vector2(1.35, 0.12)
	flourish_root = Node3D.new(); flourish_root.name = "Flourishes"; add_child(flourish_root)
	audio = CombatAudio.new(); audio.name = "CombatAudio"; add_child(audio)
	Events.attack.connect(_on_attack)
	Events.damage.connect(_on_damage)
	Events.avatar_strike.connect(_on_avatar_strike)
	# Skill casts, beams, projectiles and hit impacts/sounds are all drawn by the director (no duplicate generic FX here).
	skill_fx = SkillDirector.new(); skill_fx.name = "SkillFX"; add_child(skill_fx)
	skill_fx.bind(Events, _resolve_fighter, str(Settings.get_value("quality")) if Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root.has_node("Settings") else "medium")
	skill_fx.ghost_factory = _ghost
	skill_fx.ground = _ground_y
	skill_fx.weight_of = _weight
	screen = FxScreen.new(); screen.camera = cam; add_child(screen)

func _enter_tree() -> void:
	var pool := FxPool.of(self)
	pool.ground = _ground_y
	pool.setup(skill_fx.quality)

func _ground_y(x: float, z: float) -> float:
	return combat.zone.height_at(x, z)

## How heavy a hit looks: 1 = a fifth of the victim's health or more.
func _weight(d: Dictionary) -> float:
	return clampf(float(d.get("amount",0))/maxf(1,float(_entity(str(d.get("id",""))).get("maxHealth",100)))*5,0.2,1.0)

func _follow() -> FollowCamera:
	return get_parent().get("follow") as FollowCamera if get_parent() != null else null

## Shakes the camera for something at `pos`: full strength within 8 m of the player, nothing past 45 m.
func jolt(pos: Vector3, amount: float, punch := 0.0) -> void:
	var f := _follow()
	if f == null: return
	var near := 1.0 - smoothstep(8.0, 45.0, pos.distance_to(combat.p.pos))
	if near > 0.0: f.shake(amount * near, punch * near)

func _exit_tree() -> void:
	if is_instance_valid(FxPool.current) and FxPool.current.ground.get_object() == self: FxPool.current.ground = Callable()
	for sig: Signal in [Events.attack, Events.damage, Events.avatar_strike]:
		for c in sig.get_connections():
			if c.callable.get_object() == self:
				sig.disconnect(c.callable)

static func _label(text: String, color: Color, size := 34) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0.06, 0.08, 0.15)
	l.outline_size = 10
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.fixed_size = false
	return l

static func _hex(v: Variant, fallback := 0x63cfff) -> Color:
	return Color.hex(((int(v) if v != null else fallback) << 8) | 0xff)

func _on_damage(d: Dictionary) -> void:
	var pos: Vector3 = RuleRuntime.vector(d.get("pos", Vector3.ZERO))
	var player_hit := str(d.get("id", "")) == "player"
	var entity := _entity(str(d.get("id","")))
	var weight := _weight(d)
	var incoming: Vector3 = pos-combat.p.pos if not player_hit else combat.p.pos-_nearest_enemy_position()
	var yaw := float(entity.get("yaw",0))
	_reaction_serial += 1
	# style reactions (Codex's damage fields): launch, a knockback shove, or a stagger
	var reaction := "launch" if d.get("launch", false) else ("knockback" if float(d.get("knockback", 0.0)) >= 0.45 else ("stagger" if d.has("stagger") else ""))
	_reactions[str(d.get("id",""))] = {"serial":_reaction_serial,"left":maxf(0.35, float(d.get("stagger", 0.0))),"hitWeight":weight,
		"hitSide":clampf(incoming.x*cos(yaw)-incoming.z*sin(yaw),-1,1),"reaction":reaction}
	var hs := float(d.get("hitstop", 0.0))
	if hs > 0.0:
		for who: String in [str(d.get("id","")), str(d.get("source_id",""))]:
			if who != "":
				_hitstops[who] = {"serial": _reaction_serial, "value": hs}
	if d.get("guard_breaker", false) and not player_hit and _moves.get(str(d.get("id", "")), {}).get("block", false):
		audio.play_cue("guard_break", pos, 1.2)   # the player's own is heard through CombatAudio.update_player
	_impact_feel(d, pos, weight, player_hit)
	_push_player_presentation()
	var l := _label(("GUARD " if d.get("blocked", false) else "") + str(roundi(float(d.get("amount", 0)))), Color("#ff8279") if player_hit else Color("#ffe294"), 42)
	l.position = pos + Vector3(randf_range(-0.3, 0.3), 0.2, 0)
	add_child(l)
	effects.append({"node": l, "life": 1.0, "kind": "text"})
	while effects.size() > 32:
		_remove(effects.pop_front())

## Camera and screen answer to a hit the player deals or takes; a finisher also gets the impact frame and a slam.
func _impact_feel(d: Dictionary, pos: Vector3, weight: float, player_hit: bool) -> void:
	var mine := player_hit or str(d.get("source_id", "")) == "player"
	var finisher: bool = d.get("finisher", false) and not d.get("blocked", false)
	if mine:
		jolt(pos, 0.62 if finisher else 0.16 + 0.2 * weight, 1.0 if finisher else 0.0)
	if not finisher: return
	if mine:
		screen.impact(pos, _hex(d.get("color"), 0xffdca0))
		screen.speed(pos, 1.0)
	if float(d.get("knockback", 0.0)) >= 0.45 or d.get("launch", false):
		_slams.append({"at": _clock + 0.34 + float(d.get("hitstop", 0.0)), "id": str(d.get("id", "")), "power": 1.0 if d.get("launch", false) else 0.75})
		if _slams.size() > 4: _slams.pop_front()

## Dash, take-off, landing and slam effects for one fighter, from how its rule entity moved since the last frame.
func _movement_fx(e: Dictionary, color: Color) -> void:
	var id := str(e.id); var pos: Vector3 = e.pos; var vel: Vector3 = e.vel
	var now := {"ground": bool(e.get("onGround", true)), "flying": bool(e.get("flying", false)), "fall": minf(0.0, vel.y), "dash": bool(e.get("dashing", false)), "block": bool(e.get("blocking", false))}
	var was: Dictionary = _moves.get(id, now)
	_moves[id] = now
	var pool := FxPool.of(self)
	if pool == null: return
	if now.dash and not was.dash:
		var dir := Vector3(vel.x, 0, vel.z)
		dir = dir.normalized() if dir.length_squared() > 0.1 else Vector3(sin(float(e.yaw)), 0, cos(float(e.yaw)))
		pool.dash(pos, dir, color)
		var ghost := _ghost(id, color) if pool.quality != "low" else null
		if ghost != null and ghost.get_child_count() > 0:
			skill_fx.add_child(ghost); skill_fx.fade_ghost(ghost, 0.32)
		if id == "player": screen.speed(pos + Vector3.UP + dir * 3.0, 0.8)
	if now.flying and not was.flying and pool.near_ground(pos, 1.5):
		pool.take_off(Vector3(pos.x, _ground_y(pos.x, pos.z) + 0.05, pos.z), color)
		if id == "player": jolt(pos, 0.25)
	if now.ground and not was.ground and float(was.fall) < -5.0:
		var power := clampf(-float(was.fall) / 14.0, 0.4, 1.6)
		pool.land(pos + Vector3.UP * 0.05, power)
		if power > 1.1: pool.slam(pos, power * 0.6)
		if id == "player": jolt(pos, 0.15 * power)

func _update_slams() -> void:
	while not _slams.is_empty() and float(_slams[0].at) <= _clock:
		var s: Dictionary = _slams.pop_front()
		var e := _entity(str(s.id)); var pool := FxPool.of(self)
		if e.is_empty() or pool == null or not pool.near_ground(e.pos, 1.5): continue
		pool.slam(e.pos, float(s.power)); jolt(e.pos, 0.3 * float(s.power))

func _on_avatar_strike(d: Dictionary) -> void:
	var pos: Vector3 = RuleRuntime.vector(d.get("pos", Vector3.ZERO))
	Burst.spawn(self, pos + Vector3.UP, Color(0.75, 0.85, 1.0), 2.5)

func _remove(e: Dictionary) -> void:
	var n: Node = e.node
	if is_instance_valid(n):
		n.queue_free()

## The live Fighter for an event's actor id: "player" (and our own co-op id), enemies, co-op friends.
func _resolve_fighter(id: String) -> Node3D:
	if id == "player" or id == "":
		return get_parent().get_node_or_null("Player") as Node3D if get_parent() != null else null
	if views.has(id):
		return views[id].fighter
	var friends: Variant = get_parent().get("friends") if get_parent() != null else null
	if friends is Dictionary and (friends as Dictionary).has(id):
		return friends[id].fighter
	return null

func _skill_actors() -> Array:
	var out: Array = [combat.p]
	var friends: Variant = get_parent().get("friends") if get_parent() != null else null
	if friends is Dictionary:
		for id: String in friends:
			var st: Variant = friends[id].get("state")
			if st is Dictionary:
				var row: Dictionary = (st as Dictionary).duplicate()
				if row.get("skillState") is Dictionary and not (row.skillState as Dictionary).is_empty():
					row.skillState = (row.skillState as Dictionary).duplicate(); row.skillState.actor_id = id
				out.append(row)
	return out

## Afterimage: a frozen copy of the caster's actual model in its current pose (visual only, no scripts or physics).
func _ghost(id: String, color: Variant) -> Node3D:
	var f := _resolve_fighter(id) as Fighter
	if f == null or not is_instance_valid(f):
		return null
	var ghost := Node3D.new()
	var mat := ShaderMaterial.new(); mat.shader = preload("res://fx/shaders/fx_ghost.gdshader")
	mat.set_shader_parameter("tint", color if color is Color else _hex(color))
	for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.get_parent() is Aura:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mi.mesh if mi.skin == null else _baked_pose(mi)
		copy.material_override = mat
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.transform = f.global_transform.affine_inverse() * mi.global_transform
		ghost.add_child(copy)
	# the effect is placed at the cast socket; put the copy back where the fighter stands
	ghost.ready.connect(func() -> void: ghost.global_transform = f.global_transform if is_instance_valid(f) else ghost.global_transform, CONNECT_ONE_SHOT)
	return ghost

## The skinned body in its current pose as a static mesh (for afterimages).
static func _baked_pose(mi: MeshInstance3D) -> Mesh:
	var baked: Variant = mi.call("bake_mesh_from_current_skeleton_pose") if mi.has_method("bake_mesh_from_current_skeleton_pose") else null
	return baked if baked is Mesh else mi.mesh

## How big an enemy is drawn: 1 = a person. The Great Ape's body stands taller than its form size says.
static func body_size(e: Dictionary) -> float:
	var form := str(e.get("form", ""))
	var size := float(e.get("scale", 1.0)) * maxf(1.0, float(Data.forms.get(form, {}).get("size", 1.0)))
	return size * GreatApe.VISUAL_SCALE if form in ["Oozaru", "GoldenOozaru"] else size

func update_view(dt: float) -> void:
	_clock += dt
	var pool := FxPool.of(self)
	if pool != null:
		pool.paused = dt <= 0.0
		_dust_clock -= dt
		if _dust_clock <= 0.0:
			_dust_clock = 0.5
			pool.dust = _hex(DUST.get(combat.zone.surface_at(combat.p.pos.x, combat.p.pos.z), 0xc9b892))
	screen.update(dt)
	if dt > 0.0: _update_slams()
	audio.set_paused(dt<=0)
	_update_avatar(dt)
	_update_player_presentation(dt)
	for id: String in _reactions.keys():
		_reactions[id].left -= dt
		if _reactions[id].left<=0: _reactions.erase(id)
	var seen := {}
	for e: Dictionary in _fighters():
		var id := str(e.id)
		seen[id] = true
		var v: Dictionary = views.get(id, {})
		if v.is_empty():
			var elook: Dictionary = (e.look as Dictionary).duplicate() if e.get("look") is Dictionary else {"race": "Human"}
			if not elook.has("faceSeed"):
				elook.faceSeed = str(e.id)   # every enemy its own face, even identical trainees
			# generic fighters (trainees, patrols, soldiers) are a mix of men and women
			var generic: bool = str(e.get("key", "")).begins_with("patrol_") or str(e.get("name", "")).contains("Trainee") or str(e.get("name", "")).contains("soldier")
			if generic and not elook.has("female") and str(elook.get("race", "Human")) in ["Human", "Saiyan", "HalfSaiyan"] and absi(hash(str(e.id))) % 5 < 2:
				elook.female = true
				if str(elook.get("hair", "")) not in ["None", "Ponytail"]:
					elook.hair = ["Long", "Ponytail", "Bun"][absi(hash(str(e.id) + "h")) % 3]
			var f := Fighter.create(elook)
			f.scale = Vector3.ONE * float(e.get("scale", 1.0))
			add_child(f)
			var ally: bool = str(e.get("kind", "")) == "ally"
			var tag := _label(("Ally · %s" % e.name) if ally else "%s · Lv. %d" % [e.name, int(e.get("level", 1))],
				Color("#8cff9c") if ally else (Color("#ffd17c") if e.get("boss", false) else Color("#f3d9d9")))
			add_child(tag)
			var bar := MeshInstance3D.new(); bar.mesh = _bar_mesh; bar.material_override = _bar_mat
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bar)
			v = {"fighter": f, "tag": tag, "bar": bar}
			views[id] = v
		var alive := float(e.health) > 0.0
		# far-away enemies (open-world maps have trainees in every area) are neither drawn nor animated
		var near: bool = (e.pos as Vector3).distance_squared_to(combat.p.pos) < DRAW_RANGE * DRAW_RANGE
		var f: Fighter = v.fighter
		f.visible = alive and near; v.tag.visible = alive and near; v.bar.visible = alive and near
		if not alive or not near:
			continue
		var pos: Vector3 = e.pos
		var vel: Vector3 = e.vel
		f.position = pos
		f.rotation.y = float(e.yaw)
		f.set_terrain(combat.zone)
		f.presentation = _presentation(e)
		if e.has("form"):   # a boss phase transformation (rules/rift_patrol.gd); set_form is a no-op when unchanged
			if v.get("form", str(e.form)) != str(e.form) and str(e.form) != "": audio.play_cue("surge", pos, 1.2)
			v.form = str(e.form)
			f.set_form(str(e.form))
		f.update(dt, {"yaw":e.yaw,"speed": Vector2(vel.x, vel.z).length(), "onGround": e.get("onGround", true), "attackSerial": e.attackSerial,
			"attackKind": e.attackKind, "hurt": float(e.get("hurtUntil", 0.0)) > combat.clock})
		if dt > 0.0: _movement_fx(e, Color(0.85, 0.93, 1.0))
		var size := body_size(e)
		var height := 2.2 * size   # name tag and bar above a giant boss (Giant / Great Ape phase)
		var big := sqrt(size) if size >= FollowCamera.GIANT else 1.0   # readable from the camera's distance to a giant
		(v.tag as Label3D).position = pos + Vector3(0, height + 0.3 * big, 0)
		(v.tag as Label3D).scale = Vector3.ONE * big
		(v.tag as Label3D).modulate = Color("#8cff9c") if str(e.get("kind", "")) == "ally" else (Color("#ff6655") if float(e.get("windup", 0.0)) > 0.0 else (Color("#ffd17c") if e.get("boss", false) else Color("#f3d9d9")))
		var bar: MeshInstance3D = v.bar
		bar.position = pos + Vector3(0, height, 0)
		bar.scale = Vector3.ONE * big
		bar.set_instance_shader_parameter("fill", clampf(float(e.health) / maxf(1.0, float(e.maxHealth)), 0.0, 1.0))
		bar.set_instance_shader_parameter("flash", 1.0 if float(e.get("windup", 0.0)) > 0.0 else 0.0)
	for id: String in views.keys():
		if not seen.has(id):
			_moves.erase(id)
			var v: Dictionary = views[id]
			(v.fighter as Fighter).dispose(); (v.tag as Node).queue_free(); (v.bar as Node).queue_free()
			views.erase(id)
	skill_fx.set_paused(dt <= 0)
	skill_fx.sync_projectiles(combat.projectiles)
	skill_fx.update_actor_states(_skill_actors())
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		e.life -= dt
		var n: Node3D = e.node
		if e.life <= 0.0 or not is_instance_valid(n):
			_remove(e)
			effects.remove_at(i)
		elif e.kind == "text":
			n.position.y += dt * 0.9
			(n as Label3D).modulate.a = clampf(e.life * 2.0, 0.0, 1.0)
		elif e.kind == "beam":
			for mi: MeshInstance3D in n.get_children():
				mi.set_instance_shader_parameter("strength", clampf(e.life / 0.45, 0.0, 1.0) * 1.4)

var _av_time := 0.0
var _av_pulse := 0
var _av_strike := 1.0
var _av_arms: Array[Node3D] = []
var _av_impact: MeshInstance3D
var _av_fighter: Fighter
var _avatar_mat: ShaderMaterial
const AVATAR_SHADER := preload("res://fx/shaders/instinct_avatar.gdshader")

func _update_avatar(dt: float) -> void:
	var st := combat.avatar_state()
	var active: bool = st.get("active", false)
	if not active:
		if avatar != null:
			avatar.queue_free(); avatar = null; _av_arms.clear(); _av_fighter = null; _av_time = 0.0
		return
	var A: Dictionary = Data.avatar
	if avatar == null:
		avatar = _build_avatar(A)
		add_child(avatar)
	_av_time += dt; _av_strike += dt
	var pos: Vector3 = st.pos
	var yaw := float(st.yaw)
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * 0.9
	avatar.position = Vector3(pos.x - sin(yaw) * 2.0, pos.y + 1.1 + sin(_av_time * 1.3) * 0.12, pos.z - cos(yaw) * 2.0) + side   # looming behind and above one shoulder
	avatar.rotation.y = yaw
	var pulse := int(st.get("pulse", 0))
	if pulse != _av_pulse:
		_av_pulse = pulse; _av_strike = 0.0
	# the avatar fights: stance between strikes, alternating straight punches on each pulse
	if _av_fighter != null:
		_av_fighter.update(dt, {"speed": 0.0, "onGround": true, "inCombat": true, "attackSerial": _av_pulse,
			"attackKind": "cross" if _av_pulse % 2 else "jab"})
	_av_impact.visible = _av_strike < 0.45
	_av_impact.scale = Vector3.ONE * (0.4 + minf(1.0, _av_strike / 0.45) * float(A.get("halfWidth", 4.0)))
	var glow := (float(A.get("opacity", 0.35)) + sin(_av_time * 5.0) * 0.025) * 2.2 * minf(1.0, _av_time * 2.0)   # fades in
	for mi: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("strength", glow * (2.5 if mi == _av_impact else 1.0))

func _build_avatar(A: Dictionary) -> Node3D:
	var look: Dictionary = {}
	var pv: Node = get_parent().get_node_or_null("Player") if get_parent() != null else null
	if pv is Fighter:
		look = (pv as Fighter).look.duplicate(true)
	look.erase("anime")
	var f := Fighter.create(look if not look.is_empty() else {"race": "Saiyan", "hair": "Spiky"})
	f.name = "InstinctAvatar"
	f.scale = Vector3.ONE * minf(float(A.get("scale", 5.0)), 2.3)   # head to toe in frame at the play camera; still towers over you
	var col := _hex(A.get("color", 0x9fd8ff)); var core_col := _hex(A.get("coreColor", 0xffffff))
	# glowing eyes: two small bright slits on the face, following the head
	var eye := BoxMesh.new(); eye.size = Vector3(0.03, 0.009, 0.01)
	for s: float in [-1.0, 1.0]:
		f.add_piece("DEF-head", Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.18)), Vector3(s * 0.042, 1.697, 0.112)), eye, _avatar_mat)
	for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		var up := mi.get_parent()
		while up != null and not (up is BoneAttachment3D) and up != f:
			up = up.get_parent()
		if up is BoneAttachment3D and (up as BoneAttachment3D).bone_name in ["DEF-hips", "DEF-spine.001"]:
			mi.visible = false   # no tail or belt pieces (however deep they hang): a clean energy silhouette
			continue
		mi.material_override = _avatar_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("energy_color", col)
		mi.set_instance_shader_parameter("core_color", core_col)
	for n: Node in f.find_children("*", "", true, false):   # no auras or form effects on the avatar itself
		if n is Aura: n.queue_free()
	var root := Node3D.new(); root.name = "InstinctAvatarRoot"
	root.add_child(f)
	_av_fighter = f
	var ring := TorusMesh.new(); ring.inner_radius = 0.975; ring.outer_radius = 1.025; ring.rings = 32; ring.ring_segments = 5
	_av_impact = MeshInstance3D.new(); _av_impact.mesh = ring; _av_impact.material_override = _energy_mat
	_av_impact.set_instance_shader_parameter("energy_color", core_col)
	_av_impact.position = Vector3(0, 0.1, float(A.get("range", 6.0)) * 0.55)
	root.add_child(_av_impact)
	return root

# Presentation signals carry no gameplay commands and never mutate entities.
## Enemies plus Rift Patrol allies (heroes fighting beside you): both are drawn and animated the same way.
func _fighters() -> Array:
	var out: Array = combat.enemies.duplicate()
	var allies: Variant = combat.get("allies")
	if allies is Array:
		out.append_array(allies)
	return out

func _entity(id: String) -> Dictionary:
	if id=="player": return combat.p
	var allies: Variant = combat.get("allies")
	if allies is Array:
		for a: Dictionary in allies:
			if str(a.id)==id: return a
	for e: Dictionary in combat.enemies:
		if e.id==id: return e
	return {}
func _nearest_enemy_position() -> Vector3:
	var nearest: Vector3 = combat.p.pos-Vector3(sin(combat.p.yaw),0,cos(combat.p.yaw))
	var best := INF
	for e: Dictionary in combat.enemies:
		var d: float = e.pos.distance_squared_to(combat.p.pos)
		if e.health>0 and d<best:
			best = d; nearest = e.pos
	return nearest
func _on_attack(d: Dictionary) -> void:
	if str(d.get("phase", "release")) not in ["release", ""]:
		return   # prepare / cancel / recovery / dodge are presentation-only (SkillDirector)
	var e := _entity(str(d.get("id","")))
	if e.is_empty(): return
	var kind := str(d.get("kind","jab"))
	if kind=="melee": kind = str(e.attackKind)
	if str(d.get("strike","")) != "": kind = str(d.strike)   # host-chosen combo strike (jab/cross/hook/uppercut/knee/...)
	if kind=="projectile": kind = "ki"
	var recipe := SkillCatalog.get_skill(str(d.get("move_id","")))
	_attack_poses[str(e.id)] = {"serial":e.attackSerial,"kind":kind,"pose":str(d.get("pose","")),"finisher":bool(d.get("finisher",false)),
		"style":str(d.get("style","")),"move":str(d.get("finisher_move",d.get("dash_move",d.get("move","")))),"comboStep":int(d.get("combo_step",1)),
		"hold_min":float(recipe.get("hold_min",0.0)),"release_window":float(recipe.get("release_window",0.45)),"recovery":float(recipe.get("recovery",0.45))}
	_push_player_presentation()
	var pos: Vector3 = e.pos+Vector3.UP*1.1
	if STROKES.has(kind):
		var stroke: Array = STROKES[kind]
		var forward := Vector3(sin(float(e.yaw)),0,cos(float(e.yaw)))
		var finisher := bool(d.get("finisher",false))
		if float(stroke[0])==0.0 and kind!="leg kick":   # a straight: a thrust of drawn lines, no arc
			var pool := FxPool.of(self)
			if pool!=null: pool.streaks(pos+Vector3.UP*0.25,4,13.0,0.9,0.14,Color("d9efff"),forward,0.12)
		else:
			var fx := _flourish("arc",pos+Vector3.UP*(0.2+float(stroke[1])),Color("ffe9b0") if finisher else Color("d9efff"))
			var side := -1.0 if int(e.attackSerial)%2 else 1.0
			fx.basis = Basis(Vector3.UP,float(e.yaw))*Basis(Vector3.FORWARD,float(stroke[0])*side)
			fx.scale = Vector3.ONE*(1.45 if finisher else 1.15)*float(e.get("scale",1.0))
		audio.play_cue("whoosh",pos,1.4 if finisher else 0.7 if kind=="jab" else 1.0)
func _presentation(e: Dictionary) -> Dictionary:
	var a := {}
	var vel: Vector3 = e.get("vel",Vector3.ZERO)
	var yaw := float(e.get("yaw",0))
	a.dashSide = clampf((vel.x*cos(yaw)-vel.z*sin(yaw))/maxf(1,Vector2(vel.x,vel.z).length()),-1,1)
	a.dashBack = minf(0,(vel.x*sin(yaw)+vel.z*cos(yaw))/maxf(1,Vector2(vel.x,vel.z).length()))
	var id := str(e.id)
	if _attack_poses.has(id):
		if _attack_poses[id].serial==e.attackSerial:
			a.attackKind = _attack_poses[id].kind
			a.skillReleasePose = _attack_poses[id].get("pose","")
			a.finisher = _attack_poses[id].get("finisher",false)
			if str(_attack_poses[id].get("style","")) != "":
				a.style = _attack_poses[id].style
				a.move = _attack_poses[id].move
				a.comboStep = _attack_poses[id].comboStep
			a.skillHoldMin = _attack_poses[id].get("hold_min",0.0)
			a.skillReleaseWindow = _attack_poses[id].get("release_window",0.45)
			a.skillRecovery = _attack_poses[id].get("recovery",0.45)
		else: _attack_poses.erase(id)
	var st: Variant = e.get("skillState")
	if st is Dictionary and str((st as Dictionary).get("phase","")) == "prepare":
		a.skillHoldPose = str(st.get("pose",""))
		a.skillHold = 0.55 + 0.45 * clampf(float(st.get("charge",0)),0,1)
	if not a.has("style"):
		a.style = str(e.get("style", "turtle"))
	a.inCombat = _in_combat(e)
	if _hitstops.has(id):
		a.hitstop = _hitstops[id].value
		a.hitstopSerial = _hitstops[id].serial
	if _reactions.has(id):
		a.reaction = _reactions[id].get("reaction", "")
		a.reactionSerial = _reactions[id].serial
		a.hitWeight = _reactions[id].hitWeight
		a.hitSide = _reactions[id].hitSide
	if id=="player":
		var ray := combat.aim_state()
		var dir: Vector3 = ray.dir
		a.aimPitch = asin(clampf(dir.y,-1,1))
		a.beamCharge = combat.snapshot().beamCharge
		a.dead = e.health<=0
	return a
## Whether a fighter should stand in its fighting guard: the player near a hostile enemy (or locked on), an enemy
## that is hostile and near the player.
func _in_combat(e: Dictionary) -> bool:
	if float(e.get("health", 1.0)) <= 0.0:
		return false
	if str(e.get("id", "")) == "player":
		if combat.snapshot().get("target") is Dictionary:
			return true
		for o: Dictionary in combat.enemies:
			if float(o.health) > 0.0 and _hostile(o) and (o.pos as Vector3).distance_squared_to(combat.p.pos) < 144.0:
				return true
		return false
	return _hostile(e) and (e.pos as Vector3).distance_squared_to(combat.p.pos) < 225.0

static func _hostile(e: Dictionary) -> bool:
	return not str(e.get("key", "")).begins_with("patrol_") or bool(e.get("provoked", false))

func _flourish(kind: String,pos: Vector3,color: Color,direction := Vector3.FORWARD) -> CombatFlourish:
	while flourish_root.get_child_count()>=24:
		var old := flourish_root.get_child(0)
		flourish_root.remove_child(old); old.queue_free()
	var f := CombatFlourish.create(kind,color,direction)
	flourish_root.add_child(f)
	f.position = pos
	return f
func _update_player_presentation(dt: float) -> void:
	if get_parent()==null: return
	var fighter := get_parent().get_node_or_null("Player") as Fighter
	if fighter==null: return
	fighter.set_terrain(combat.zone)
	fighter.presentation = _presentation(combat.p)
	var charging: bool = combat.p.charging and combat.p.health>0
	_charge_age = minf(2,_charge_age+dt) if charging else 0.0
	audio.update_player(combat.p,combat.p.pos,_charge_age/2)
	var color := _hex(RuleRuntime.ki_color(combat.game.slot.appearance))
	if str(combat.p.form)!=_last_form:
		_last_form = str(combat.p.form)
		if _last_form!="":
			_flourish("surge",combat.p.pos+Vector3.UP*0.1,color)
			jolt(combat.p.pos,0.55,0.8)
			screen.speed(combat.p.pos+Vector3.UP,0.9)
			audio.play_cue("surge",combat.p.pos,MotionStyle.for_form(_last_form).weight)
	if dt>0: _movement_fx(combat.p,color.lerp(Color.WHITE,0.35))

func _push_player_presentation() -> void:
	if get_parent()==null: return
	var fighter := get_parent().get_node_or_null("Player") as Fighter
	if fighter!=null: fighter.presentation = _presentation(combat.p)
