class_name CombatAudio
extends Node3D
# Authored offline WAV bank (tools/elevenlabs_sfx.py + tools/sfx_layers.py). A cue is one or more families played together
# (LAYERS), scaled by its weight = force: about 0.7 jab, 1 normal, 1.3+ finisher. Unknown families stay silent.
# Cues for effects code: impact_light, impact_heavy, finisher, guard, guard_break, ground_slam, landing, dash, vanish, clash,
# transform_build (1.8 s, ends dead: follow it with "surge"), surge, beam_end; loops for start_loop: beam_loop, clash_loop.
const MAX_VOICES := 32
const MAX_LOOPS := 8
const HITS := 2
const SKILLS := 1
const MOTION := 0
## cue -> [[family, dB, least force that adds this layer]]
const LAYERS := {
	"impact_impact":[["impact_impact",0.0,0.0],["hit_crack",-3.0,0.0],["hit_tail",-15.0,1.2]],
	"impact_light":[["impact_light",0.0,0.0],["hit_crack",-4.0,0.0]],
	"kick":[["kick",0.0,0.0],["hit_crack",-6.0,0.0]],
	"rush_impact":[["rush_impact",0.0,0.0],["impact_impact",-3.0,0.0],["hit_crack",-5.0,0.0]],
	"impact_heavy":[["impact_heavy",0.0,0.0],["hit_crack",-2.0,0.0],["hit_tail",-10.0,0.0]],
	"finisher":[["finisher_boom",1.0,0.0],["hit_crack",0.0,0.0],["hit_tail",-9.0,0.0]],
	"blast_impact":[["blast_impact",-3.0,0.0]],
	"guard_break":[["guard_break",0.0,0.0],["hit_tail",-12.0,0.0]],
	"ground_slam":[["ground_slam",0.0,0.0],["hit_tail",-12.0,1.2]],
	"clash":[["clash",0.0,0.0]],
	"swing":[["swing",-9.0,0.0]],
	"swing_heavy":[["swing_heavy",-9.0,0.0]],
	"dash":[["dash",-7.0,0.0]],
	"vanish":[["vanish",-7.0,0.0]],
	"evade_release":[["vanish",-7.0,0.0],["evade_release",0.0,0.0]],
	"landing":[["landing",-3.0,0.0]],
	"beam_end":[["beam_end",-8.0,0.0]],
	"transform_build":[["transform_build",-4.0,0.0]],
	"transform_release":[["transform_release",7.0,0.0],["impact_heavy",0.0,0.0],["hit_tail",-7.0,0.0]],
	"spirit_impact":[["spirit_impact",6.0,0.0],["impact_heavy",0.0,0.0],["hit_tail",-7.0,0.0]],
	"flash_impact":[["flash_impact",6.0,0.0],["impact_heavy",-1.0,0.0],["hit_tail",-8.0,0.0]],
	"heavy_impact":[["heavy_impact",6.0,0.0],["impact_heavy",-1.0,0.0],["hit_tail",-8.0,0.0]],
	"eclipse_impact":[["eclipse_impact",6.0,0.0],["impact_heavy",0.0,0.0],["hit_tail",-7.0,0.0]],
	"destroy_impact":[["destroy_impact",6.0,0.0],["impact_heavy",0.0,0.0],["hit_tail",-7.0,0.0]],
	"avatar_impact":[["avatar_impact",6.0,0.0],["impact_heavy",0.0,0.0],["hit_tail",-7.0,0.0]],
}
const HIT_CUES := ["impact_light","impact_heavy","kick","finisher","guard","guard_break","ground_slam","clash","transform_release"]
const MOTION_CUES := ["swing","swing_heavy","dash","landing","flight","vanish"]
const DUCKING := ["impact_heavy","finisher","guard_break","ground_slam","clash","transform_release",
	"spirit_impact","flash_impact","heavy_impact","eclipse_impact","destroy_impact","avatar_impact"]
const DUCK_DB := -4.0
const DUCK_HOLD_MS := 80    # full duck, then a smooth return: 200 ms in all
const DUCK_MS := 200
const DIR := "res://assets/audio/combat/"
const ALIASES := {"hit":"impact_light","whoosh":"swing","beam":"wave_release","surge":"transform_release","charge":"charge_loop"}
static var _bank: Dictionary = {}
static var _clips: Dictionary = {}
static var _last: Dictionary = {}       # family -> last variant played, shared by every CombatAudio in the scene
static var _duck_start := -100000
var voices: Array[AudioStreamPlayer3D] = []
var loops: Dictionary = {}
var charge: AudioStreamPlayer3D
var _paused := false
var _dash := false
var _ground := true
var _flying := false
var _fall := 0.0
var _guarding := false
static func bank() -> Dictionary:
	if _bank.is_empty():
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR+"manifest.json"))
		_bank = value if value is Dictionary else {}
	return _bank.get("families",{})
static func clip(kind: String,variation: int = 0) -> AudioStreamWAV:
	var key: String = ALIASES.get(kind,kind)
	var entries: Array = bank().get(key,[])
	if entries.is_empty():
		return AudioStreamWAV.new()
	var entry: Dictionary = entries[posmod(variation,entries.size())]
	var path: String = DIR+entry.file
	if not _clips.has(path):
		var stream: AudioStreamWAV = load(path)
		if entry.loop:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0; stream.loop_end = int(entry.frames)
		_clips[path] = stream
	return _clips[path]
static func _bus() -> String:
	if AudioServer.get_bus_index("CombatSFX")<0:
		var index := _add_bus("CombatSFX","Master")
		var limiter := AudioEffectLimiter.new(); limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(index,limiter)
		_add_bus("CombatLoops","CombatSFX")   # ducked under heavy hits; still through the limiter
		_add_bus("MusicDuck","Master")
	return "CombatSFX"
static func _add_bus(title: String,send: String) -> int:
	AudioServer.add_bus()
	var index := AudioServer.bus_count-1
	AudioServer.set_bus_name(index,title); AudioServer.set_bus_send(index,send)
	return index
## Music and loops step back for a heavy hit; Settings volumes live on the players, so bus volume is free for this.
func duck() -> void:
	_bus()
	var music := get_node_or_null("/root/Music") if is_inside_tree() else null
	if music!=null:
		for player in music.get_children():
			if player is AudioStreamPlayer: (player as AudioStreamPlayer).bus = "MusicDuck"
	_duck_start = Time.get_ticks_msec(); _apply_duck()
static func duck_db(age_ms: float) -> float:
	return DUCK_DB*(1.0-smoothstep(DUCK_HOLD_MS,DUCK_MS,age_ms)) if age_ms>=0 else 0.0
static func _apply_duck() -> void:
	for title: String in ["CombatLoops","MusicDuck"]:
		var index := AudioServer.get_bus_index(title)
		if index>=0: AudioServer.set_bus_volume_db(index,duck_db(Time.get_ticks_msec()-_duck_start))
func gain() -> float:
	return float(Settings.get_value("masterVolume"))*float(Settings.get_value("sfxVolume"))
func _voice(bus: String = "CombatSFX") -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.max_distance = 90; voice.unit_size = 6; _bus(); voice.bus = bus
	voice.attenuation_filter_cutoff_hz = 20500   # off: the default 5 kHz low-pass eats the crack at camera distance
	add_child(voice)
	return voice
func play_cue(kind: String,pos: Vector3,weight := 1.0,seed: int = -1) -> void:
	if gain()<=0.001 or not is_inside_tree(): return
	var cue: String = ALIASES.get(kind,kind)
	if cue=="impact_heavy" and weight>=1.3: cue = "finisher"
	elif cue=="swing" and weight>=1.3: cue = "swing_heavy"
	var impact := cue.ends_with("_impact")
	var priority := HITS if impact or cue in HIT_CUES else MOTION if cue in MOTION_CUES else SKILLS
	var played := false
	for layer: Array in LAYERS.get(cue,[[cue,3.0 if impact else 0.0,0.0]]):
		if weight>=float(layer[2]) and _play_layer(str(layer[0]),pos,float(layer[1]),weight,seed,priority): played = true
	if played and cue in DUCKING: duck()
func _play_layer(family: String,pos: Vector3,db: float,weight: float,seed: int,priority: int) -> bool:
	var count: int = bank().get(family,[]).size()
	if count==0: return false
	var voice := _claim(priority)
	if voice==null: return false
	var last := int(_last.get(family,-1))
	var selected := posmod(seed if seed>=0 else last+1,count)
	if selected==last and count>1: selected = (selected+1)%count   # never the same take twice running
	_last[family] = selected
	voice.position = to_local(pos); voice.stream = clip(family,selected)
	voice.pitch_scale = clampf((1.06-weight*0.06)*randf_range(.96,1.04),0.8,1.15)
	voice.set_meta("priority",priority); voice.set_meta("started",Time.get_ticks_usec())
	voice.set_meta("level",db_to_linear(db+clampf(weight-1.0,-.6,.6)*7.0+randf_range(-1.0,1.0))*0.6/sqrt(maxf(1.0,_playing()/6.0)))
	voice.set_meta("busy_until",Time.get_ticks_msec()+ceili(voice.stream.get_length()/voice.pitch_scale*1000))
	voice.volume_db = _voice_db(voice)
	voice.play()
	return true
func _voice_db(voice: AudioStreamPlayer3D) -> float:
	return linear_to_db(maxf(.0001,gain()*float(voice.get_meta("level",.6))))
static func _busy(voice: AudioStreamPlayer3D) -> bool:
	return voice.playing or int(voice.get_meta("busy_until",0))>Time.get_ticks_msec()
## A free voice, else the oldest of the least important ones; null when everything playing matters more than this.
func _claim(priority: int) -> AudioStreamPlayer3D:
	for v in voices:
		if not _busy(v): return v
	if voices.size()<MAX_VOICES:
		var fresh := _voice(); voices.append(fresh)
		return fresh
	var rank := func(v: AudioStreamPlayer3D) -> Array: return [int(v.get_meta("priority",0)),int(v.get_meta("started",0))]
	var victim: AudioStreamPlayer3D = voices[0]
	for v in voices:
		if rank.call(v)<rank.call(victim): victim = v
	if int(victim.get_meta("priority",0))>priority: return null
	victim.stop()
	return victim
func _playing() -> int:
	var n := 0
	for v in voices:
		if _busy(v): n += 1
	return n
func play_skill(id: String,phase: String,pos: Vector3,seed: int = 0,weight := 1.0) -> void:
	var profile := SkillCatalog.get_skill(id)
	var cue: String = profile.get("phases",{}).get(phase,{}).get("audio","")
	if cue!="": play_cue(cue,pos,weight,seed)
func start_loop(key: String,family: String,pos: Vector3,seed: int = 0) -> void:
	if loops.has(key) or not is_inside_tree() or not bank().has(family): return
	if loops.size()>=MAX_LOOPS: stop_loop(str(loops.keys()[0]))
	var voice := _voice("CombatLoops"); voice.position = to_local(pos); voice.stream = clip(family,seed)
	voice.volume_db = -70; voice.play()
	loops[key] = {"voice":voice,"level":0.0,"target":1.0}
## Louder and higher with intensity; `rise` = how much of an octave-ish climb 0..1 gives.
func update_loop(key: String,pos: Vector3,intensity: float,rise: float = .18) -> void:
	if not loops.has(key): return
	loops[key].voice.position = to_local(pos)
	loops[key].target = clampf(intensity,0,1)
	loops[key].voice.pitch_scale = .9+clampf(intensity,0,1)*rise
func stop_loop(key: String) -> void:
	if not loops.has(key): return
	var voice: AudioStreamPlayer3D = loops[key].voice
	voice.stop(); voice.stream = null; voice.queue_free(); loops.erase(key)
## Runs a loop while `level` > 0 and cuts it dead at 0.
func _drive_loop(key: String,family: String,pos: Vector3,level: float,rise: float = .18) -> void:
	if level<=0.0: stop_loop(key); return
	start_loop(key,family,pos); update_loop(key,pos,level,rise)
func update_player(p: Dictionary,pos: Vector3,level: float) -> void:
	var alive: bool = p.get("health",1)>0
	var charging: bool = p.get("charging",false) and alive
	var flying: bool = p.get("flying",false)
	var velocity: Vector3 = p.get("vel",Vector3.ZERO)
	level = clampf(level,0,1)
	_drive_loop("base_charge","charge_loop",pos,.4+level*.6 if charging else 0.0,.5)
	_drive_loop("base_charge_high","charge_high",pos,maxf(.01,level*.8) if charging else 0.0,.7)
	charge = loops.base_charge.voice if loops.has("base_charge") else null
	var form := str(p.get("form","")) if alive else ""
	var calm := form!="" and float(MotionStyle.for_form(form).calm)>=.5
	_drive_loop("aura_calm","aura_calm",pos,.3 if calm and not charging else 0.0)
	_drive_loop("aura_strong","aura_strong",pos,.65 if form!="" and not calm and not charging else 0.0)
	var wind := clampf((velocity.length()-5.0)/30.0,0,1) if flying and alive else 0.0
	_drive_loop("wind","wind_loop",pos,wind,.6)
	if p.get("dashing",false) and not _dash: play_cue("dash",pos)
	if flying and not _flying and not p.get("boosting",false): play_cue("flight",pos)   # the boost has its own ignition
	if p.get("onGround",true) and not _ground and not flying and _fall>3.0:   # not every bump while running downhill
		# a plain jump comes down at about 9 m/s; 22+ is a dive
		if _fall>=22.0: play_cue("ground_slam",pos,clampf(_fall/26.0,.8,1.5))
		else: play_cue("landing",pos,clampf(_fall/12.0,.4,1.4))
	# an ordinary blocked hit stuns for 0.12 s, a broken guard for the full 0.45
	if _guarding and not p.get("blocking",false) and float(p.get("stun",0))>.3: play_cue("guard_break",pos,1.2)
	_dash = p.get("dashing",false); _ground = p.get("onGround",true); _flying = flying
	_guarding = p.get("blocking",false); _fall = maxf(0,-velocity.y)
func _process(dt: float) -> void:
	_apply_duck()
	for voice in voices: voice.stream_paused = _paused
	for record: Dictionary in loops.values():
		record.voice.stream_paused = _paused
		record.level = lerpf(record.level,record.target,1-exp(-dt*12))
		record.voice.volume_db = linear_to_db(maxf(.0001,gain()*.5*record.level))
func set_paused(paused: bool) -> void:
	_paused = paused
	for voice in voices:
		voice.stream_paused = paused
		voice.volume_db = _voice_db(voice)   # follows Settings, keeps each layer's own level
	for record: Dictionary in loops.values(): record.voice.stream_paused = paused
func stop_all() -> void:
	for voice in voices:
		voice.stop(); voice.stream = null; voice.set_meta("busy_until",0)
	for key: String in loops.keys(): stop_loop(key)
	charge = null; _dash = false
	_duck_start = -100000; _apply_duck()
func _exit_tree() -> void:
	stop_all()
