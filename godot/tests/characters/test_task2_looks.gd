extends TestCase
# Task 2 (2026-12-13): anime look by default (with opt-outs), outline LOD, cloth + toe-less boots for everyone,
# runtime faces, elders, relaxed NPC idles.

func test_cel_is_the_default_with_opt_outs() -> void:
	ok(Fighter.cel_for({"race": "Human"}), "anime look by default")
	ok(not Fighter.cel_for({"race": "Human", "shading": "classic"}), "look.shading classic opts out")
	ok(Settings.SCHEMA.has("animeShading") and Settings.SCHEMA.animeShading.default == true, "Settings toggle, on by default")
	var f := Fighter.create({"race": "Human", "faceSeed": "t2", "outfit": "TurtleGi"})
	ok(f.is_anime() and f.material.shader == Fighter.OUTFIT_TOON and f.material.next_pass != null, "cel body with its ink pass")
	ok(float(f.cloth.amount) > 0.5 and float(f.cloth.boots) > 0.0, "a gi gets loose cloth and boots")
	f.free()

func test_barefoot_outfits_keep_their_feet() -> void:
	eq(float(Cloth.params(Outfits.parts("FrostBody", 0xffffff), {}).boots), 0.0, "shoes = skin: no boots")
	eq(float(Cloth.params(Outfits.parts("TurtleGi", 0xffffff), {}).boots), 1.0, "a gi: boots")
	eq(float(Cloth.params(Outfits.parts("TurtleGi", 0xffffff), {"shading": "classic"}).amount), 0.0, "classic: no cloth")

func test_outline_drops_beyond_its_range() -> void:
	var f := Fighter.create({"race": "Human", "faceSeed": "t2", "outfit": "TurtleGi", "hair": "Short"})
	var hair_mat: Material = f.hair.material_override
	f._cam_d2 = 40.0 * 40.0
	f._outline_lod()
	ok(f.material.next_pass == null and f.hair.material_override.next_pass == null, "far: no ink pass on body or hair")
	f._cam_d2 = 29.0 * 29.0
	f._outline_lod()
	ok(f.material.next_pass == null, "hysteresis: just inside the range stays off")
	f._cam_d2 = 10.0 * 10.0
	f._outline_lod()
	ok(f.material.next_pass != null and f.hair.material_override == hair_mat, "near again: outline back")
	f.free()

func test_faces_react() -> void:
	var f := Fighter.create({"race": "Human", "faceSeed": "t2", "face": "Calm"})
	f.update(1.0 / 30.0, {"inCombat": true})
	eq(f.material.get_shader_parameter("face"), 1, "fierce in combat")
	f.update(1.0 / 30.0, {"hurt": true})
	eq(f.material.get_shader_parameter("face"), 5, "hurt when hit")
	ok(_param(f, "mouth_open") > 0.3, "hurt opens the mouth")
	f.update(1.0 / 30.0, {"charging": true})
	eq(f.material.get_shader_parameter("face"), 3, "determined while powering up")
	for i in 60:   # the hit reaction's clip ends first
		f.update(1.0 / 30.0, {})
	eq(f.material.get_shader_parameter("face"), 0, "back to the look's own face")
	var shut := false
	var talking := false
	for i in 240:
		f.update(1.0 / 30.0, {"talking": true})
		shut = shut or _param(f, "blink") > 0.5
		talking = talking or _param(f, "mouth_open") > 0.2
	ok(shut and talking, "blinks within 8 s; the mouth moves while talking")
	f.free()

func test_elders() -> void:
	var e := Fighter.create({"race": "Human", "faceSeed": "t2e", "age": "elder"})
	var a := Fighter.create({"race": "Human", "faceSeed": "t2e"})
	eq(e.material.get_shader_parameter("elder"), 1.0, "age lines on")
	ok(float(e.sculpt.upper_arm) < float(a.sculpt.upper_arm) and float(e.sculpt.get("height", 1.0)) < float(a.sculpt.get("height", 1.0)), "thinner, shorter")
	ok(float(e.anim.style.stance) > float(a.anim.style.stance) + 0.15, "hunched")
	var ex: float = (e.material.get_shader_parameter("face_eyes") as Vector4).x
	var ax: float = (a.material.get_shader_parameter("face_eyes") as Vector4).x
	ok(ax > ex * 1.05, "adult eyes slightly larger than an elder's")
	ok(float(BodySculpt.AGES.child.head_h) > float(BodySculpt.AGES.teen.head_h) and float(BodySculpt.AGES.teen.head_h) > 1.0
		and float(BodySculpt.AGES.elder.head_h) < 1.0, "head size by age: child > teen > adult > elder")
	var chars: Dictionary = Fighter.Tables().characters
	for id in ["roshi", "grandpa_gohan", "baba", "guru"]:
		eq(str(chars[id].look.get("age", "")), "elder", "%s is an elder" % id)
	e.free(); a.free()

func test_relaxed_idles() -> void:
	eq(AnimController.idle_clip({"faceSeed": "x"}, false), "Idle", "fighters keep the guard")
	eq(AnimController.idle_clip({"idle": "combat"}, true), "Idle", "look.idle combat keeps the guard")
	eq(AnimController.idle_clip({"idle": "pro/GroundSit_Idle_Loop"}, true), "pro/GroundSit_Idle_Loop", "look.idle wins")
	var seen := {}
	for i in 40:
		var c := AnimController.idle_clip({"faceSeed": "npc%d" % i}, true)
		ok(c != "pro/Idle_Tired_Loop" and c != "Idle", "relaxed, never tired")
		seen[c] = true
	ok(seen.size() >= 2, "a crowd mixes idles")
	ok(AnimController.idle_clip({"idle": "pro/Idle_Tired_Loop"}, true) != "pro/Idle_Tired_Loop", "never the tired loop")
	var f := Fighter.create({"race": "Human", "faceSeed": "npc1"})
	f.update(1.0 / 30.0, {"relaxed": true})
	var loco: AnimationNodeBlendSpace1D = f.anim._bt.get_node("loco")
	ok((loco.get_blend_point_node(0) as AnimationNodeAnimation).animation != &"Idle", "an NPC stands at ease")
	f.free()

func _param(f: Fighter, n: String) -> float:
	var v: Variant = f.material.get_shader_parameter(n)
	return 0.0 if v == null else float(v)
