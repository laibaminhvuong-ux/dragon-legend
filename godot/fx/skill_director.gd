class_name SkillDirector
extends Node3D
## Scene integration supplies actor/socket resolution. Events never produce gameplay hits.
var resolve_actor: Callable
var audio: CombatAudio
var effects: Array[SkillEffect] = []
var charging: Dictionary = {}
var shots: Dictionary = {}
var seen: Dictionary = {}
var latest: Dictionary = {}
var closed: Dictionary = {}
var quality := "medium"
var paused := false
var local_actor := "player"
var _bus: Object
var _connections: Dictionary = {}
var ghost_factory: Callable
## Optional presentation hooks from the scene: ground height under (x, z) and how heavy a damage packet is (0..1).
var ground: Callable
var weight_of: Callable
const CROWD := 3          # full impacts drawn per CROWD_WINDOW; a beam through a whole crowd draws light ones after that
const CROWD_WINDOW := 80  # ms
var _impact_times: Array[int] = []
func bind(bus: Object,resolver: Callable,tier: String = "medium") -> void:
	unbind()
	resolve_actor = resolver; quality = tier
	if audio==null: audio = CombatAudio.new(); add_child(audio)
	_bus = bus
	for event: String in ["attack","beam","damage","avatarStrike"]:
		var signal_name: String = "avatar_strike" if event=="avatarStrike" else event
		if bus!=null and bus.has_signal(signal_name):
			var callback := func(packet: Dictionary) -> void: handle_event(event,packet)
			bus.connect(signal_name,callback); _connections[signal_name] = callback
func actor_key(packet: Dictionary) -> String:
	return str(packet.get("actor_id",packet.get("id","player")))
func socket_position(packet: Dictionary) -> Vector3:
	var offset := Vector3.ZERO
	if packet.get("phase")=="prepare":
		var values: Array = SkillCatalog.get_skill(str(packet.get("move_id",""))).get("gather_offset",[0,0,0])
		offset = Vector3(float(values[0]),float(values[1]),float(values[2]))
	var actor: Variant = resolve_actor.call(actor_key(packet)) if resolve_actor.is_valid() else null
	if is_instance_valid(actor) and actor.has_method("socket"):
		var pose: Transform3D = actor.socket(str(packet.get("socket","cast_origin")))
		return pose.origin+offset
	return RuleRuntime.vector(packet.get("origin",packet.get("pos",Vector3.ZERO)))+offset
## Where a ray really ends for the eye: a thrown orb bursts on its target, a beam that meets the ground stops there.
func aim_ray(profile: Dictionary,packet: Dictionary,from: Vector3) -> Dictionary:
	var out := packet.duplicate()
	var end: Vector3 = RuleRuntime.vector(packet.get("to",from))
	if str(profile.get("geometry","")) in SkillEffect.THROWN and packet.get("target_id")!=null and resolve_actor.is_valid():
		var target: Variant = resolve_actor.call(str(packet.target_id))
		if target is Node3D and is_instance_valid(target) and str(packet.target_id)!=actor_key(packet): end = (target as Node3D).position+Vector3.UP
	if ground.is_valid():
		var before := from
		for i in range(1,25):
			var p := from.lerp(end,i/24.0)
			if p.y<float(ground.call(p.x,p.z)):
				end = Vector3(p.x,maxf(p.y,minf(before.y,float(ground.call(p.x,p.z)))),p.z); out.ground_hit = true
				break
			before = p
	out.to = end
	return out
## Adds the direction, weight and crowding of a hit, for the eye only.
func _dress_hit(packet: Dictionary,pos: Vector3) -> Dictionary:
	var out := packet.duplicate()
	var source: Variant = resolve_actor.call(str(packet.get("source_id",actor_key(packet)))) if resolve_actor.is_valid() else null
	if source is Node3D and is_instance_valid(source):
		var away: Vector3 = pos-(source as Node3D).position-Vector3.UP*1.2
		if away.length_squared()>.01: out.direction = away.normalized()
	if weight_of.is_valid(): out.weight = float(weight_of.call(packet))
	var ms := Time.get_ticks_msec()
	while not _impact_times.is_empty() and ms-_impact_times[0]>CROWD_WINDOW: _impact_times.pop_front()
	out.crowded = _impact_times.size()>=CROWD
	_impact_times.append(ms)
	return out
## Force of a hit for the sound bank: about 0.7 a jab, 1 normal, 1.4 a finisher; a technique is never softer than 1.
static func hit_force(packet: Dictionary) -> float:
	if packet.get("finisher",false): return 1.4
	var force := lerpf(.65,1.15,float(packet.get("weight",.7)))
	return force if str(packet.get("move_id","Melee"))=="Melee" else maxf(1.0,force)
## Which cue a plain hand-to-hand hit plays: kicks and light touches have their own; "" = the skill table's.
static func melee_cue(packet: Dictionary) -> String:
	if str(packet.get("move_id","Melee"))!="Melee" or packet.get("finisher",false): return ""
	if str(packet.get("strike","")) in ["spin_kick","axe_kick","knee","leg kick","kick"]: return "kick"
	return "impact_light" if float(packet.get("weight",.7))<.4 else ""
func _start_beam_sound(effect: SkillEffect,packet: Dictionary,pos: Vector3) -> void:
	if audio==null or audio.loops.size()>=CombatAudio.MAX_LOOPS-1: return   # never push out the player's own loops
	var key := "beam:"+actor_key(packet)
	audio.start_loop(key,"beam_loop",pos,int(packet.get("seed",0))); audio.update_loop(key,pos,.8)
	effect.set_meta("beam_loop",key)
func spawn_effect(profile: Dictionary,packet: Dictionary,phase: String,pos: Vector3) -> SkillEffect:
	var budget := SkillCatalog.budget(quality)
	if effects.size()>=int(budget.effects): remove_effect(effects[0])
	var effect := SkillEffect.new(); add_child(effect)
	effect.position = to_local(pos) if is_inside_tree() else pos
	effect.setup(profile,packet,phase,int(budget.segments)); effects.append(effect)
	return effect
func remove_effect(effect: SkillEffect) -> void:
	if not is_instance_valid(effect): return
	for key: Variant in charging.keys():
		if charging[key]==effect:
			charging.erase(key)
			if audio!=null: audio.stop_loop(str(key))
	for key: Variant in shots.keys():
		if shots[key]==effect: shots.erase(key)
	if effect.has_meta("beam_loop") and audio!=null:
		var loop: String = effect.get_meta("beam_loop")
		var shared := effects.any(func(o: SkillEffect) -> bool: return o!=effect and o.get_meta("beam_loop","")==loop)
		if not shared and audio.loops.has(loop):
			audio.stop_loop(loop)
			if effect.is_inside_tree(): audio.play_cue("beam_end",effect.global_position)
	effects.erase(effect); effect.queue_free()
func handle_event(name: String,packet: Dictionary) -> void:
	if name not in ["attack","beam","damage","avatarStrike"]: return
	var event_id := str(packet.get("event_id",""))
	if event_id!="":
		if seen.has(event_id): return
		seen[event_id] = true
		if seen.size()>512: seen.erase(seen.keys()[0])
	var id := str(packet.get("move_id","Melee" if name=="damage" else "EnergyWave"))
	var profile := SkillCatalog.get_skill(id)
	if profile.is_empty(): return
	var phase := str(packet.get("phase","impact" if name=="damage" else "release"))
	# Kaioken is a simultaneous overlay; it cannot close an independently held technique.
	if id=="Kaioken":
		if phase=="release":
			var overlay_pos := socket_position(packet)
			spawn_effect(profile,packet,"release",overlay_pos)
			if audio!=null: audio.play_skill(id,"release",overlay_pos,int(packet.get("seed",0)))
		return
	var key := actor_key(packet)
	var sequence := int(packet.get("action_sequence",0))
	if phase=="prepare" and sequence<=int(closed.get(key,-1)): return
	if phase in ["prepare","release","cancel","recovery"]:
		if sequence<int(latest.get(key,-1)): return
		latest[key] = sequence
	if phase in ["release","cancel","recovery"]: closed[key] = maxi(sequence,int(closed.get(key,-1)))
	if phase in ["cancel","recovery"]:
		if charging.has(key) and int(charging[key].packet.get("action_sequence",0))<=sequence: remove_effect(charging[key])
		return
	if phase=="prepare":
		if charging.has(key):
			if int(charging[key].packet.get("action_sequence",0))>=sequence: return
			remove_effect(charging[key])
		charging[key] = spawn_effect(profile,packet,"prepare",socket_position(packet))
		if audio!=null: audio.start_loop(key,profile.phases.prepare.audio,socket_position(packet),int(packet.get("seed",0)))
		return
	if phase=="release" and charging.has(key) and int(charging[key].packet.get("action_sequence",0))<=sequence:
		var gather: SkillEffect = charging[key]
		var remaining := maxf(0,float(profile.get("hold_min",0))-gather.age)
		if remaining>0:
			charging.erase(key)
			if audio!=null: audio.stop_loop(key)
			gather.sustained = false; gather.duration = gather.age+remaining
		else: remove_effect(gather)
	var pos := socket_position(packet)
	if phase=="release" and name=="attack" and profile.has("layers"):
		spawn_effect(profile,packet,"recoil",pos)
		if profile.delivery=="projectile": spawn_effect(profile,packet,"release",pos)
	if name in ["damage","avatarStrike"] or phase=="impact": pos = RuleRuntime.vector(packet.get("pos",pos))
	if id=="InstantTransmission" and phase=="impact": pos += Vector3.UP*1.1
	# Instant rays draw once on the beam event; their attack event provides pose/audio only. A thrown orb bursts by itself.
	if name=="beam": packet = aim_ray(profile,packet,pos)
	if name=="damage": packet = _dress_hit(packet,pos)
	if name=="damage" and str(profile.geometry) in ["spirit","eclipse"]: packet.crowded = true   # the orb's own burst is on its way
	if name=="attack" and id=="Melee": pass   # the swing is CombatView's brush stroke
	elif name=="beam" or name in ["damage","avatarStrike"] or profile.delivery=="utility" or profile.delivery=="contact":
		var effect := spawn_effect(profile,packet,"impact" if name=="damage" else "release",pos)
		if name=="beam" and str(profile.geometry) in SkillEffect.BEAMS: _start_beam_sound(effect,packet,pos)
	if profile.geometry=="afterimage" and name=="attack" and ghost_factory.is_valid():
		var ghost: Variant = ghost_factory.call(key,SkillCatalog.color(packet,profile))
		if ghost is Node3D and (ghost as Node3D).get_child_count()>0 and is_inside_tree():
			add_child(ghost); fade_ghost(ghost,.5)
		elif ghost is Node: (ghost as Node).free()
	if id=="InstantTransmission" and phase=="impact" and name=="attack" and ghost_factory.is_valid():
		_transfer_ghost(key,SkillCatalog.color(packet,profile))
	if audio!=null and name!="beam":
		var force := hit_force(packet) if name=="damage" else 1.0
		var cue := melee_cue(packet) if name=="damage" else ""
		if name=="damage" and packet.get("blocked",false): audio.play_cue("guard",pos,force,int(packet.get("seed",0)))
		elif cue!="": audio.play_cue(cue,pos,force,int(packet.get("seed",0)))
		else:
			audio.play_skill(id,"impact" if name in ["damage","avatarStrike"] or phase=="impact" else "release",pos,int(packet.get("seed",0)),force)
			if name=="damage" and packet.get("finisher",false): audio.play_cue("impact_heavy",pos,1.4,int(packet.get("seed",0)))
func update_actor_states(states: Array) -> void:
	var live := {}
	for actor: Dictionary in states:
		var state: Dictionary = actor.get("skillState",{})
		if state.get("phase")!="prepare": continue
		var key := actor_key(state); live[key] = true
		if not charging.has(key) or int(charging[key].packet.get("action_sequence",0))!=int(state.get("action_sequence",0)) or charging[key].packet.get("move_id")!=state.get("move_id"): handle_event("attack",state)
		if charging.has(key):
			charging[key].packet = state.duplicate(true)
			charging[key].strength = float(state.get("charge",0))
	for key: String in charging.keys():
		if not live.has(key): remove_effect(charging[key])
func sync_projectiles(rows: Array) -> void:
	var live := {}
	for row: Dictionary in rows:
		var key := str(row.id); live[key] = true
		if not shots.has(key):
			var packet: Dictionary = row.get("presentation",{}).duplicate(true)
			packet.color = row.get("color",0x66ccff)
			shots[key] = spawn_effect(SkillCatalog.get_skill(str(row.get("move_id","KiBlast"))),packet,"projectile",RuleRuntime.vector(row.pos))
		shots[key].position = to_local(RuleRuntime.vector(row.pos)) if is_inside_tree() else RuleRuntime.vector(row.pos)
		var direction: Vector3 = RuleRuntime.vector(row.get("dir",row.get("presentation",{}).get("direction",Vector3.FORWARD)))
		if direction.length_squared()>.0001: shots[key].quaternion = Quaternion(Vector3.BACK,direction.normalized())
	for key: String in shots.keys():
		if not live.has(key): remove_effect(shots[key])
func cancel_actor(id: String) -> void:
	for effect in effects.duplicate():
		if actor_key(effect.packet)==id: remove_effect(effect)
func set_paused(value: bool) -> void:
	paused = value
	if audio!=null: audio.set_paused(value)
func clear() -> void:
	for effect in effects.duplicate(): remove_effect(effect)
	if audio!=null: audio.stop_all()
	seen.clear(); latest.clear(); closed.clear()
func _process(dt: float) -> void:
	if paused: return
	for effect in effects.duplicate():
		if not effect.advance(dt): remove_effect(effect)
	for key: String in charging:
		var effect: SkillEffect = charging[key]
		var pos := socket_position(effect.packet)
		effect.position = to_local(pos)
		if audio!=null: audio.update_loop(key,pos,.3+effect.strength*.7)
func unbind() -> void:
	if is_instance_valid(_bus):
		for key: String in _connections:
			if _bus.is_connected(key,_connections[key]): _bus.disconnect(key,_connections[key])
	_connections.clear(); _bus = null
func _exit_tree() -> void:
	unbind()
## Instant Transfer leaves a glowing silhouette where you stood (the fighter has not moved yet when the arrival
## packet comes in); it fades out over 0.4 s. One shared material, freed with the ghost.
func _transfer_ghost(key: String,color: Color) -> void:
	if not is_inside_tree(): return
	var ghost: Variant = ghost_factory.call(key,color)
	if not ghost is Node3D or (ghost as Node3D).get_child_count()==0:
		if ghost is Node: (ghost as Node).queue_free()
		return
	add_child(ghost)
	fade_ghost(ghost,.4)
## Fades and frees an afterimage (its pieces share one fx_ghost material).
func fade_ghost(ghost: Node3D,secs: float) -> void:
	var mat: ShaderMaterial = (ghost.get_child(0) as MeshInstance3D).material_override
	var t := create_tween()
	t.tween_method(func(k: float) -> void: mat.set_shader_parameter("fade",k),1.0,0.0,secs)
	t.tween_callback(ghost.queue_free)
