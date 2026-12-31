extends TestCase
# Needs a running tree (real players and buses): run by audio_smoke.tscn, which test_combat_audio.gd starts.
func audio() -> CombatAudio:
	var node := CombatAudio.new()
	Engine.get_main_loop().root.add_child(node)
	return node
func families(node: CombatAudio) -> Array:
	return node.voices.map(func(v: AudioStreamPlayer3D) -> String: return v.stream.resource_path.get_file().rsplit("_",true,1)[0])
func player(extra: Dictionary = {}) -> Dictionary:
	return {"health":100,"onGround":true,"vel":Vector3.ZERO,"form":""}.merged(extra,true)

func test_unknown_cue_is_silent() -> void:
	var node := audio()
	node.play_cue("no_such_family",Vector3.ZERO); node.start_loop("x","no_such_family",Vector3.ZERO)
	eq(node.voices.size(),0); eq(node.loops.size(),0); node.free()
func test_force_adds_layers_and_level_and_never_repeats_a_take() -> void:
	var node := audio()
	node.play_cue("impact_impact",Vector3.ZERO,.7,5)
	eq(families(node),["impact_impact","hit_crack"])
	var soft: float = node.voices[0].get_meta("level"); var first := node.voices[0].stream
	node.stop_all()
	node.play_cue("impact_impact",Vector3.ZERO,1.4,5)
	eq(families(node),["impact_impact","hit_crack","hit_tail"])
	ok(float(node.voices[0].get_meta("level"))>soft,"harder is louder")
	ok(node.voices[0].stream!=first,"same seed twice in a row still changes the take")
	node.stop_all(); node.play_cue("impact_heavy",Vector3.ZERO,1.4)
	eq(families(node)[0],"finisher_boom"); node.free()
func test_hits_are_never_stolen_by_whooshes() -> void:
	var node := audio()
	for i in 40: node.play_cue("impact_heavy",Vector3.ZERO,1.0)
	eq(node.voices.size(),CombatAudio.MAX_VOICES)
	var before := node.voices.map(func(v: AudioStreamPlayer3D) -> int: return int(v.get_meta("started")))
	node.play_cue("whoosh",Vector3.ZERO)
	eq(node.voices.map(func(v: AudioStreamPlayer3D) -> int: return int(v.get_meta("started"))),before,"full of hits: the whoosh is dropped")
	node.stop_all()
	for i in 40: node.play_cue("whoosh",Vector3.ZERO)
	node.play_cue("guard",Vector3.ZERO)
	ok("guard" in families(node),"a hit takes a whoosh's voice"); node.free()
func test_heavy_hits_duck_music_and_loops_then_recover() -> void:
	near(CombatAudio.duck_db(0),-4.0); near(CombatAudio.duck_db(80),-4.0); near(CombatAudio.duck_db(200),0.0)
	var node := audio()
	node.play_cue("impact_light",Vector3.ZERO)
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("CombatLoops")),0.0,1e-6,"light hits do not duck")
	node.play_cue("impact_heavy",Vector3.ZERO,1.4)
	for bus: String in ["CombatLoops","MusicDuck"]: near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)),-4.0,.1,bus)
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("CombatSFX")),0.0,1e-6,"the hit itself is not ducked")
	eq(AudioServer.get_bus_send(AudioServer.get_bus_index("CombatLoops")),&"CombatSFX")
	node.free()
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("MusicDuck")),0.0,1e-6,"never left ducked")
func test_volume_follows_settings_without_flattening_layers() -> void:
	var node := audio(); var old: Variant = Settings.get_value("sfxVolume")
	node.play_cue("impact_impact",Vector3.ZERO,1.4)
	var gap := node.voices[0].volume_db-node.voices[2].volume_db; var loud := node.voices[0].volume_db
	Settings.set_value("sfxVolume",float(old)*.5); node.set_paused(false)
	near(node.voices[0].volume_db,loud-6.0206,.01); near(node.voices[0].volume_db-node.voices[2].volume_db,gap,.01)
	Settings.set_value("sfxVolume",old); node.free()
func test_player_states_drive_loops_and_cues() -> void:
	var node := audio()
	node.update_player(player({"charging":true}),Vector3.ZERO,.1)
	var low := node.loops.base_charge.voice.pitch_scale as float
	node.update_player(player({"charging":true}),Vector3.ZERO,1.0)
	ok(node.loops.base_charge.voice.pitch_scale>low,"charge climbs"); ok(node.loops.has("base_charge_high"))
	node.update_player(player(),Vector3.ZERO,0); eq(node.loops.size(),0,"cut at release")
	node.update_player(player({"form":"SSJ"}),Vector3.ZERO,0); eq(node.loops.keys(),["aura_strong"])
	node.update_player(player({"form":"UIPerfected"}),Vector3.ZERO,0); eq(node.loops.keys(),["aura_calm"])
	node.update_player(player({"form":"SSJ","health":0}),Vector3.ZERO,0); eq(node.loops.size(),0,"silent when down")
	node.update_player(player({"flying":true,"onGround":false,"vel":Vector3(17,0,0)}),Vector3.ZERO,0); eq(node.loops.keys(),["wind"])
	ok("flight" in families(node),"take-off"); node.stop_all()
	for row: Array in [[-1.0,[]],[-9.0,["landing"]],[-26.0,["ground_slam"]]]:
		for v in node.voices: v.free()
		node.voices.clear()
		node.update_player(player({"onGround":false,"vel":Vector3(0,row[0],0)}),Vector3.ZERO,0)
		node.update_player(player(),Vector3.ZERO,0); eq(families(node),row[1],"fall %s" % row[0])
	node.update_player(player({"blocking":true}),Vector3.ZERO,0)
	node.update_player(player({"stun":.12}),Vector3.ZERO,0); ok(not "guard_break" in families(node),"a normal block")
	node.update_player(player({"blocking":true}),Vector3.ZERO,0)
	node.update_player(player({"stun":.45}),Vector3.ZERO,0); ok("guard_break" in families(node)); node.free()
