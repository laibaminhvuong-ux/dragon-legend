extends TestCase

const FROST := ["", "SecondForm", "ThirdForm", "FinalForm", "FullPower", "Golden", "Black"]
const MAJIN := ["", "SuperMajin", "KidForm", "PureMajin"]

func test_only_player_aliens_change() -> void:
	var schema := RuleSchema.new()
	for race: String in ["Human", "Saiyan", "HalfSaiyan"]:
		var f := Fighter.create(schema.default_look(race))
		ok(not f.sculpt.has("alien") and FaceShape.kind_for(f.look) == FaceShape.Kind.NONE, race)
		f.free()
	for npc: Dictionary in Fighter.Tables().characters.values():
		if npc.get("look") is Dictionary:
			eq(FaceShape.kind_for(npc.look), FaceShape.Kind.NONE, str(npc.get("id")))
	for race: String in ["Namekian", "FrostDemon", "Majin"]:
		var l := schema.default_look(race)
		for s: String in ["enemy:1", "rift:2", "patrol_ally_1"]:
			eq(FaceShape.kind_for(l.merged({"faceSeed": s})), FaceShape.Kind.NONE)
		for s: String in ["", "player:Test", "face:87", "maxed:Test"]:
			ok(FaceShape.kind_for(l.merged({"faceSeed": s})) != FaceShape.Kind.NONE, race + " " + s)

func test_choice_survives_swaps_and_expressions() -> void:
	for group: String in ["Namekian", "FrostDemon", "Slim", "Fat", "Classic"]:
		var race := group if group in ["Namekian", "FrostDemon"] else "Majin"
		var forms := FROST if race == "FrostDemon" else (MAJIN if race == "Majin" else ["", "Orange"])
		var l := RuleSchema.new().default_look(race)
		if race == "Majin": l.majinBody = group
		l.faceSeed = "face:17"
		var f := Fighter.create(l)
		var original := f.body_mesh.mesh
		var kinds := {}
		var eyes: Vector4 = f.material.get_shader_parameter("face_eyes")
		for form: String in forms:
			f.set_form(form)
			var paint := f.body_mesh.material_overlay as ShaderMaterial
			eq(paint.get_shader_parameter("face_eyes"), eyes, group + " " + form)
			eq(paint.get_shader_parameter("kind"), FaceShape.kind_for(f.look))
			kinds[paint.get_shader_parameter("kind")] = true
			f._blink_in = 5.0
			for anim: Dictionary in [{"face": 3}, {"hurt": true}, {"talking": true}, {}]:
				f._t = 0.12
				f._blink_left = 0.1 if anim.is_empty() else 0.0
				f.update(0.001, anim)
				f.skeleton.skeleton_updated.emit()
				eq(paint.get_shader_parameter("face"), f._face_now)
				eq(paint.get_shader_parameter("blink"), f._blink_now)
				near(float(paint.get_shader_parameter("mouth_open")), f._mouth, 0.001)
				if anim.has("talking"): ok(f._mouth > 0.0)
		eq(kinds.size(), 1 if race == "Namekian" else forms.size(), group)
		f.set_form("")
		ok(f.body_mesh.mesh == original, "base restored")
		f.free()
		l.faceSeed = "face:901"
		var other := Fighter.create(l)
		ok(other.body_mesh.material_overlay.get_shader_parameter("face_eyes") != eyes, group + " reroll")
		other.free()

func test_builds_and_motion_keep_the_face_on_the_rig() -> void:
	for race: String in ["Namekian", "FrostDemon", "Majin"]:
		for b: Dictionary in Fighter.Tables().appearance.BUILDS:
			for female: bool in [false, true]:
				var l := RuleSchema.new().default_look(race)
				l.build = b.id
				l.female = female
				if race == "Majin": l.majinBody = "Fat" if female else "Slim"
				var f := Fighter.create(l)
				var form := str({"Majin": "KidForm", "FrostDemon": "ThirdForm", "Namekian": "Orange"}[race])
				f.set_form(form)
				for i in 12: f.update(0.03, {"speed": 8.0, "onGround": true})
				f.update(0.03, {"attackKind": "jab", "attackSerial": 1, "onGround": true})
				eq(f.anim.one_shot, "Punch_Jab")
				ok(f.body_mesh.material_overlay != null and f.body_mesh.mesh.get_aabb().is_finite(), race + " " + b.id)
				f.free()

func test_sculpt_moves_the_face_and_keeps_the_bindings() -> void:
	var l := RuleSchema.new().default_look("Namekian")
	var f := Fighter.create(l)
	var body := f.body_mesh.mesh.surface_get_arrays(0)
	l.faceSeed = "npc"
	var npc := Fighter.create(l)
	var cast := npc.body_mesh.mesh.surface_get_arrays(0)
	for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0]:
		ok(body[k] == cast[k], "unchanged skin and paint coordinates")
	ok(body[Mesh.ARRAY_VERTEX] != cast[Mesh.ARRAY_VERTEX])
	var jaw := Vector3(0.01, 1.6, 0.088)
	ok(FaceShape.relief(jaw, FaceShape.Kind.THIRD, false).y < -0.025)
	f.free()
	npc.free()

func test_loaded_slots_keep_their_appearance_and_progress() -> void:
	var schema := RuleSchema.new()
	var slots := []
	for race: String in ["Majin", "Namekian", "FrostDemon"]:
		var slot := schema.new_slot(schema.default_look(race))
		slot.level = 2000
		slots.append(slot)
	# Optional local verification against a copy. Never write to the profile.
	var path := OS.get_environment("DL_U4_PROFILE_COPY")
	if path != "":
		var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		slots.append_array(profile.slots)
	for slot: Variant in slots:
		if slot == null: continue
		var loaded := schema.normalize(slot.duplicate(true))
		var original := loaded.duplicate(true)
		var look: Dictionary = loaded.appearance.merged({"race": loaded.race})
		var f := Fighter.create(look)
		for id: String in loaded.forms:
			f.set_form(id)
		f.set_form("")
		eq(loaded, original, "rendering leaves the slot alone")
		eq(loaded.level, slot.level)
		f.free()
