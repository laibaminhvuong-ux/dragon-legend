# -s res://tests/characters/people_sheet.gd -- --phase=after --out=C:/Users/Public/forms/new/faces2_
# Optional --only=collar|forms|compare|expressions and --sex=male|female
extends "res://tests/characters/face_sheet.gd"

const PEOPLE := ["Human", "HalfSaiyan", "Saiyan"]
const POSES := ["Calm", "Turn", "Reroll"]
const MOODS := ["Determined", "Hurt", "Blink", "Talking", "Shout"]

func _pages() -> void:
	title.add_theme_font_size_override("font_size", 16)
	for sex: String in ["male", "female"]:
		if args.has("sex") and args.sex != sex: continue
		var only: String = args.get("only", "")
		if only in ["", "compare"]: await _compare(sex, POSES, "compare")
		if only == "expressions": await _compare(sex, MOODS, "expressions")
		if only in ["", "collar"]: await _collars(sex)
		if only in ["", "forms"]:
			for race: String in PEOPLE: await _forms(race, sex)

func _save(img: Image, suffix: String) -> void:
	var path := "%s%s_%s.png" % [args.out, args.phase, suffix]
	if img.save_png(path) != OK: quit(1)
	print("saved ", path)

func _fighter(race: String, sex: String, outfit := "", reroll := false) -> Fighter:
	var l := RuleSchema.new().default_look(race)
	l.merge({"faceSeed": "face:72" if reroll else "face:1234", "female": sex == "female", "face": "Calm"}, true)
	if outfit != "": l.outfit = outfit
	if race == "Majin": l.majinBody = "Fat"
	seed(42)
	var f := Fighter.create(l)
	stage.add_child(f)
	f.set_aura_shown(false)
	return f

func _compare(sex: String, poses: Array, suffix: String) -> void:
	var img := Image.create(CELL*3, CELL*poses.size(), false, Image.FORMAT_RGBA8)
	for i in PEOPLE.size():
		for j in poses.size():
			var f := _fighter(PEOPLE[i], sex, "RidgeGi", poses[j] == "Reroll")
			if f.hair: f.hair.visible = false
			f.material.set_shader_parameter("scalp", Color.TRANSPARENT)
			f.material.set_shader_parameter("brow_color", Color("22191f"))
			f._set_skin(Color("e9ae82"), 0.0)
			f._set_eyes(0x422730)
			await _cell(f, img, Vector2i(i,j), PEOPLE[i] + "   /   " + poses[j], poses[j])
			f.free()
	_save(img, sex + "_" + suffix)

func _forms(race: String, sex: String) -> void:
	var forms: Dictionary = Fighter.Tables().forms
	var ids: Array = [""]
	for id: String in forms:
		if race in forms[id].get("races", [forms[id].race]): ids.append(id)
	var columns := mini(6, ids.size())
	var img := Image.create(CELL*columns, CELL*ceili(float(ids.size())/columns), false, Image.FORMAT_RGBA8)
	img.fill(Color("273243"))
	for i in ids.size():
		var f := _fighter(race, sex)
		if i > 0: f.set_form(ids[i])
		await _cell(f, img, Vector2i(i%columns,i/columns), str(forms[ids[i]].name) if i else race + " base")
		f.free()
	_save(img, sex + "_" + race)

func _collars(sex: String) -> void:
	var schema := RuleSchema.new()
	var ids: Array = []
	for id: String in Fighter.Tables().outfits:
		if schema.outfit_allowed(id, "Majin"): ids.append(id)
	for start in range(0, ids.size(), 5):
		var batch := ids.slice(start, start+5)
		var img := Image.create(CELL*batch.size(), CELL*4, false, Image.FORMAT_RGBA8)
		for i in batch.size():
			var f := _fighter("Majin", sex, batch[i])
			for j in 4:
				if j: f.set_form(MajinBody.FORMS[j-1])
				await _cell(f, img, Vector2i(i,j), batch[i] + "  /  " + ["Base","Super","Kid","Pure"][j], "Collar")
			f.free()
		_save(img, sex + "_collar%d" % (start/5+1))

func _cell(f: Fighter, img: Image, cell: Vector2i, label: String, pose := "") -> void:
	f.rotation.y = 0.88 if pose == "Turn" else 0.0
	f._blink_in = 99.0
	var anim := {"onGround":true, "relaxed":true}
	if pose in Fighter.FACES: anim.face = Fighter.FACES[pose]
	for k in 40: f.update(1.0/30.0, anim)
	f._blink_left = 0.1 if pose == "Blink" else 0.0
	f._t = 0.12
	anim.talking = pose == "Talking"
	f.update(0.001, anim)
	for k in 2: await process_frame
	var sk := f.skeleton
	var bone := sk.find_bone("DEF-head")
	var h := sk.global_transform * sk.get_bone_global_pose(bone) * sk.get_bone_global_rest(bone).affine_inverse()
	var size := h.basis.get_scale().length() / sqrt(3.0) * float(f.sculpt.get("head_h", 1.0))
	var at: Vector3 = h * (f.hero.head * Vector3(0, 1.69, 0.04) + Vector3.UP * float(f.sculpt.get("leg_len",0.0)))
	if pose == "Collar": at.y -= 0.135 * size
	if f.ape != null:
		var ape: Skeleton3D = f.ape.skeleton
		at = (ape.global_transform * ape.get_bone_global_pose(ape.find_bone("head"))).origin
		size *= 2.2
	cam.position = at + Vector3.BACK * (3.6 * size)
	cam.look_at(at)
	cam.fov = 9.4 if pose == "Collar" else (6.6 if pose != "" else 7.6)
	title.text = label
	for k in 4: await process_frame
	var shot_img := vp.get_texture().get_image()
	shot_img.convert(Image.FORMAT_RGBA8)
	img.blit_rect(shot_img, Rect2i(Vector2i.ZERO, vp.size), cell*CELL)
