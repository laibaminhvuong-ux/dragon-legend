extends Node3D
# Listening reel through the game's real players, buses, ducking and limiter (dev tool, about 85 s in real time):
#   godot --headless --path godot res://tests/fx/audio_demo.tscn -- --out=/abs/demo.wav [--before=/abs/old_bank/combat]
# Prints the cue list. --before plays old WAVs first for comparison.
var audio: CombatAudio
var record := AudioEffectRecord.new()
var started := 0
var peak := -100.0
func arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key): return a.trim_prefix("--%s=" % key)
	return ""
func cue(text: String) -> void:
	var s := (Time.get_ticks_msec()-started)/1000.0
	print("CUE %d:%04.1f  %s" % [int(s)/60,fmod(s,60),text])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func hits(kind: String,force: float,count: int,gap: float,whoosh := true) -> void:
	for i in count:
		if whoosh: audio.play_cue("whoosh",Vector3.ZERO,force); await wait(.12)
		audio.play_cue(kind,Vector3.ZERO,force); await wait(gap)
func state(seconds: float,build: Callable) -> void:
	var t := 0.0
	while t<seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		var p := {"health":100,"onGround":true,"vel":Vector3.ZERO,"form":""}
		p.merge(build.call(t),true)
		audio.update_player(p,Vector3.ZERO,float(p.get("level",0)))
	audio.update_player({"health":100,"onGround":true},Vector3.ZERO,0)
func old(folder: String,file: String) -> void:
	var player := AudioStreamPlayer3D.new(); player.bus = "CombatSFX"; player.unit_size = 6; player.max_distance = 90; add_child(player)
	player.stream = AudioStreamWAV.load_from_file(folder.path_join(file)); player.volume_db = linear_to_db(audio.gain()*.6); player.play()
func _process(_dt: float) -> void: peak = maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
func _ready() -> void:
	Engine.max_fps = 60
	var camera := Camera3D.new(); camera.position = Vector3(0,2,5); add_child(camera); camera.make_current()
	audio = CombatAudio.new(); add_child(audio); CombatAudio._bus()
	AudioServer.add_bus_effect(0,record); await wait(.5)
	record.set_recording_active(true); started = Time.get_ticks_msec()
	await run()
	record.set_recording_active(false)
	record.get_recording().save_to_wav(arg("out"))
	print("Master peak %.2f dBFS; saved %s" % [peak,arg("out")]); get_tree().quit()
func run() -> void:
	var before := arg("before")
	if before!="":
		cue("BEFORE: old punch x3, old heavy, old guard")
		for file: String in ["impact_impact_1.wav","impact_impact_2.wav","impact_impact_3.wav","impact_heavy_1.wav","guard_1.wav"]:
			old(before,file); await wait(.6)
	cue("light hits x6 (whoosh, crack, body)"); await hits("impact_light",.7,6,.33)
	cue("normal hits x5"); await hits("impact_impact",1.0,5,.4)
	cue("heavy hits x4 (adds boom and tail)"); await hits("impact_heavy",1.1,4,.75)
	cue("finisher x2 (crack, 45 ms hole, boom)"); await hits("impact_heavy",1.4,2,1.7)
	cue("guard x4"); await hits("guard",1.0,4,.4)
	cue("guard break x2"); await hits("guard_break",1.2,2,1.2)
	cue("landing: soft, normal, hard"); for f: float in [.4,.8,1.3]: audio.play_cue("landing",Vector3.ZERO,f); await wait(.7)
	cue("ground slam x2"); await hits("ground_slam",1.3,2,1.5,false)
	cue("dash x3"); await hits("dash",1.0,3,.55,false)
	cue("vanish x3"); await hits("vanish",1.0,3,.45,false)
	cue("charge, level rising, cut at release"); await state(4.5,func(t: float) -> Dictionary: return {"charging":true,"level":t/4.3})
	await wait(.6)
	cue("transformation: build-up, then burst"); audio.play_cue("transform_build",Vector3.ZERO); await wait(1.8)
	audio.play_cue("surge",Vector3.ZERO,1.0); await wait(1.8)
	cue("aura, strong form"); await state(4.0,func(_t: float) -> Dictionary: return {"form":"SSJ"})
	cue("aura, calm form"); await state(4.0,func(_t: float) -> Dictionary: return {"form":"UIPerfected"})
	cue("take-off, flight wind rising and falling with speed, dive into a ground slam")
	await state(6.0,func(t: float) -> Dictionary: return {"flying":t<5.5,"onGround":t>5.9,"vel":Vector3(sin(minf(t/5.5,1)*PI)*35,0,0) if t<5.5 else Vector3(0,-28,0)})
	await wait(1.2)
	cue("beam: charge, start, sustain, end")
	audio.start_loop("beam","wave_charge",Vector3.ZERO); await wait(1.2); audio.stop_loop("beam")
	audio.play_cue("wave_release",Vector3.ZERO); audio.start_loop("beam","beam_loop",Vector3.ZERO); await wait(2.0)
	audio.stop_loop("beam"); audio.play_cue("beam_end",Vector3.ZERO); audio.play_cue("wave_impact",Vector3.ZERO); await wait(1.5)
	cue("beam clash: contact, struggle, break")
	audio.play_cue("clash",Vector3.ZERO); audio.start_loop("clash","clash_loop",Vector3.ZERO); await wait(2.5)
	audio.stop_loop("clash"); audio.play_cue("clash",Vector3.ZERO,1.4); await wait(1.5)
	cue("ki blasts x4, then a spirit sphere impact")
	for i in 4: audio.play_cue("blast_release",Vector3.ZERO); await wait(.18); audio.play_cue("blast_impact",Vector3.ZERO); await wait(.25)
	await wait(.4); audio.play_cue("spirit_impact",Vector3.ZERO); await wait(2.0)
	cue("fight over battle music (listen for the music stepping back on heavy hits)")
	Music.play("battle"); await wait(1.8)
	for round in 2:
		await hits("impact_impact",1.0,4,.2); await hits("guard",1.0,1,.3); await hits("impact_impact",1.0,2,.2); await hits("impact_heavy",1.4,1,1.3)
	await wait(.6); Music.stop(); await wait(1.2); cue("end")
