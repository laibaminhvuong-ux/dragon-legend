extends TestCase
func test_every_layer_exists_and_hits_have_four_variants() -> void:
	for cue: String in CombatAudio.LAYERS:
		for layer: Array in CombatAudio.LAYERS[cue]: ok(CombatAudio.bank().has(layer[0]),"%s needs %s" % [cue,layer[0]])
	for family: String in ["hit_crack","impact_light","impact_impact","impact_heavy","finisher_boom","guard","guard_break","ground_slam","landing"]:
		ok(CombatAudio.bank()[family].size()>=4,family)
	for family: String in ["aura_calm","aura_strong","charge_loop","charge_high","beam_loop","clash_loop","wind_loop"]:
		eq(CombatAudio.clip(family).loop_mode,AudioStreamWAV.LOOP_FORWARD,family)
func test_runtime_scene_passes() -> void:
	var output := []
	var code := OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"res://tests/fx/audio_smoke.tscn"],output,true)
	ok(code==0 and "Audio runtime smoke passed" in str(output[0]),str(output[0]).right(1500))
