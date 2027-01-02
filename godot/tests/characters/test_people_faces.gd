extends TestCase

const RACES := ["Human", "HalfSaiyan", "Saiyan"]

func _look(race: String, female: bool) -> Dictionary:
	return RuleSchema.new().default_look(race).merged({"faceSeed":"face:12", "female":female}, true)

func test_only_the_three_player_races_get_the_new_pass() -> void:
	for actor: Dictionary in Fighter.Tables().characters.values():
		if actor.get("look") is Dictionary:
			eq(FaceShape.people_for(actor.look), FaceShape.People.NONE, str(actor.get("id")))
	for race: String in RACES:
		var look := _look(race, false)
		for s: String in ["player:Kai", "maxed:Kai", "face:24", ""]:
			ok(FaceShape.people_for(look.merged({"faceSeed":s},true)) != FaceShape.People.NONE, race)
		for s: String in ["npc", "rift:12", "enemy:22"]:
			var npc := Fighter.create(look.merged({"faceSeed":s},true))
			ok(npc.body_mesh.material_overlay == null, race + " " + s)
			npc.free()
	for race: String in ["Namekian","FrostDemon","Majin"]:
		var f := Fighter.create(_look(race, true))
		eq(f.body_mesh.material_overlay.shader, preload("res://assets/characters/alien_face.gdshader"))
		f.free()

func test_seed_and_sex_are_independent_and_the_head_keeps_its_shape() -> void:
	for female: bool in [false,true]:
		for race: String in RACES:
			var look := _look(race, female)
			var f := Fighter.create(look)
			var paint := f.body_mesh.material_overlay as ShaderMaterial
			eq(paint.shader, FaceShape.PEOPLE_SHADER)
			eq(paint.get_shader_parameter("lineage"), FaceShape.people_for(look))
			eq(paint.get_shader_parameter("feminine"), float(female))
			var plain := BodySculpt.profile_for(look.merged({"race": "Human"}, true))
			var own: Dictionary = BodySculpt.RACES.get(race, {})
			for k: String in ["head_w", "head_h", "jaw", "chin", "cheek"]:   # the user: new features, the old head
				if not own.has(k): eq(BodySculpt.profile_for(look).get(k), plain.get(k))
			var reroll := Fighter.create(look.merged({"faceSeed":"face:572"}, true))
			ok(reroll.body_mesh.material_overlay.get_shader_parameter("face_eyes") != paint.get_shader_parameter("face_eyes"))
			f.free()
			reroll.free()

func test_expressions_and_form_changes_restore_the_creator_face() -> void:
	var schema := RuleSchema.new()
	for race: String in RACES:
		for female: bool in [false,true]:
			var original := schema.new_slot(_look(race, female))
			var slot := original.duplicate(true)
			var f := Fighter.create(slot.appearance.merged({"race":race}))
			var paint := f.body_mesh.material_overlay as ShaderMaterial
			var eyes: Vector4 = paint.get_shader_parameter("face_eyes")
			var seen := {}
			for id: String in Fighter.Tables().forms:
				var form: Dictionary = Fighter.Tables().forms[id]
				if race not in form.get("races", [form.race]): continue
				f.set_form(id)
				var stare: int = paint.get_shader_parameter("stare")
				eq(stare, FaceShape.stare(id), race + " " + id)
				seen[stare] = true
				eq(paint.get_shader_parameter("face_eyes"), eyes)
				if id in ["Oozaru","GoldenOozaru"]: ok(f.ape != null and not f.skeleton.visible)
			if race != "Human": ok(seen.size() >= 6)
			f.set_form("")
			eq(paint.get_shader_parameter("stare"), FaceShape.Stare.BASE)
			f._blink_in = 99.0
			for a: Dictionary in [{"face":3}, {"hurt":true}, {"talking":true}, {"face":6}, {}]:
				f._blink_left = 0.1 if a.is_empty() else 0.0
				f._t = 0.12
				f.update(0.001, a)
				f.skeleton.skeleton_updated.emit()
				eq(paint.get_shader_parameter("face"), f._face_now)
				eq(paint.get_shader_parameter("blink"), f._blink_now)
				near(float(paint.get_shader_parameter("mouth_open")), f._mouth, 0.001)
			eq(slot, original)
			f.free()

func _check_collar(fitted: ArrayMesh, outfit: String, min_drop: float) -> void:
	var key: Array = OutfitMesh._bare.find_key(fitted)
	var source := OutfitMesh.bare(key[0], key[1])
	var a := source.surface_get_arrays(0)
	var b := fitted.surface_get_arrays(0)
	for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_INDEX]:
		ok(a[k] == b[k])
	eq(BodySculpt.lods(source), BodySculpt.lods(fitted))
	var rest: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var before: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var after: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
	var drop := 0.0
	var rim := 0.0
	for i in before.size():
		if before[i] == after[i]: continue
		var y := rest[i*4+1]
		if y >= 1.57:
			ok(outfit == "RidgeGi" and y < 1.598 and rest[i*4+2] < 0.04 and absf(rest[i*4]) < 0.118)
			eq(before[i].y, after[i].y)
			rim = maxf(rim, absf(before[i].x) - absf(after[i].x))
		else:
			ok(y > 1.34 and absf(rest[i*4]) < 0.165)
			drop = maxf(drop, before[i].y - after[i].y)
	ok(drop > min_drop, outfit + " clears the shoulders")
	if outfit == "RidgeGi" and min_drop > 0.0: ok(rim > 0.005, "wide neck fits inside the high rim")

func test_fat_collar_only_moves_covered_skin() -> void:
	var schema := RuleSchema.new()
	for female: bool in [false,true]:
		for outfit: String in Fighter.Tables().outfits:
			if not schema.outfit_allowed(outfit, "Majin"): continue
			var f := Fighter.create(_look("Majin", female).merged({"majinBody":"Fat", "outfit":outfit},true))
			for id: String in ["","SuperMajin","KidForm","PureMajin"]:
				f.set_form(id)
				var fitted := f.body_mesh.mesh
				if not OutfitMesh.IDS.has(outfit):
					ok(not OutfitMesh._bare.values().has(fitted), outfit)
					continue
				_check_collar(fitted, outfit, 0.03)
			f.free()

func test_modelled_collars_clear_the_neck_only_for_players() -> void:
	for race: String in RACES + ["Namekian", "FrostDemon", "Majin"]:
		for female: bool in [false, true]:
			for outfit: String in OutfitMesh.IDS:
				var look := _look(race, female)
				look.outfit = outfit
				if race == "Majin": look.majinBody = "Slim"
				var f := Fighter.create(look)
				_check_collar(f.body_mesh.mesh, outfit, 0.02 if race == "Saiyan" and not female else 0.0)
				f.free()
				look.erase("majinBody")
				look.faceSeed = "npc"
				var npc := Fighter.create(look)
				var cast: Array = OutfitMesh._bare.find_key(npc.body_mesh.mesh)
				eq(npc.body_mesh.mesh, OutfitMesh.bare(cast[0], cast[1]))
				npc.free()

func test_picked_eyes_and_brows_replace_only_themselves() -> void:
	for keys: Array in [["eyeShape", "eyes", FaceShape.EYES], ["browShape", "brows", FaceShape.BROWS]]:
		eq(keys[2].keys(), RuleSchema.FACE_SHAPES[keys[0]])
		for seed: String in ["", "face:7"]:
			var look := _look("Human", false)
			look.erase("faceSeed")
			if seed != "": look.faceSeed = seed
			var plain := FaceShape.params_for(look)
			for id: String in keys[2]:
				var picked := FaceShape.params_for(look.merged({keys[0]: id}))
				eq(picked[keys[1]], keys[2][id])
				picked[keys[1]] = plain[keys[1]]
				eq(picked, plain)
