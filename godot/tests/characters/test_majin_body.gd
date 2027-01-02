extends TestCase
# The Majin player's bodies (MajinBody): who gets them, one body per form, and the creator's choice.

const ALL := ["", "SuperMajin", "KidForm", "PureMajin"]

func _look(body := "", extra := {}) -> Dictionary:
	var l := RuleSchema.new().default_look("Majin")
	if body != "": l.majinBody = body
	return l.merged(extra, true)

func test_only_looks_with_the_field_change() -> void:
	var chars: Dictionary = Fighter.Tables().characters
	for id: String in chars:
		var l: Variant = chars[id].get("look")
		if l is Dictionary:
			ok(not l.has("majinBody") and MajinBody.variant(l) == "", "%s is drawn as before" % id)
	eq(MajinBody.variant(_look("Huge")), "", "unknown value: the old body")
	eq(MajinBody.variant({"race": "Human", "majinBody": "Fat"}), "")
	var npc := Fighter.create(_look())
	var mesh := npc.body_mesh.mesh
	for id: String in ALL:
		npc.set_form(id)
		ok(npc.body_mesh.mesh == mesh and npc.hair == null, "no field: one body in every form")
	npc.free()

func test_copied_profile_keeps_its_bytes_and_uses_the_right_body_in_every_form() -> void:
	var schema := RuleSchema.new()
	var profile := schema.new_profile()
	var index := 0
	var source := OS.get_environment("DL_U6_PROFILE_COPY")
	if source.is_empty():
		profile.slots[0] = schema.new_slot(_look(), 1000)
		profile.slots[0].merge({"level": 2000, "forms": MajinBody.FORMS, "formMastery": {"PureMajin": 900}}, true)
	else:
		profile = JSON.parse_string(FileAccess.get_file_as_string(source))
		index = profile.slots.find_custom(func(slot: Variant) -> bool: return slot is Dictionary and slot.race == "Majin")
		ok(index >= 0, "copied profile has a Majin")
		if index < 0: return
	var slim_meshes := {}
	for choice: String in ["Slim", "", "Fat", "Classic"]:
		var copy := profile.duplicate(true)
		var slot: Dictionary = copy.slots[index]
		if choice.is_empty(): slot.appearance.erase("majinBody")
		else: slot.appearance.majinBody = choice
		# Only the test fixture is ever opened for writing.
		var path := "user://majin-copy-%d.json" % Time.get_ticks_usec()
		var bytes := JSON.stringify(copy, "", true, true)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(bytes)
		file.close()
		var store := preload("res://core/save_store.gd").new()
		store.path = path
		var loaded: Dictionary = store.load_slot(index)
		var line := "fat" if choice == "Fat" else "slim"
		eq(loaded.appearance.majinBody, choice if choice != "" else "Slim")
		# Compare with the on-disk representation. JSON reads all numbers as floats.
		var saved: Dictionary = JSON.parse_string(bytes).slots[index]
		for key: String in ["level", "forms", "formMastery"]:
			eq(loaded[key], saved[key], key)
		var f := Fighter.create(loaded.appearance.merged({"race":"Majin"}))
		for id: String in ALL + [""]:
			f.set_form(id)
			var suffix: String = {"":"base", "SuperMajin":"super", "KidForm":"kid", "PureMajin":"pure"}[id]
			eq(MajinBody.variant(f.look), line + "_" + suffix)
			eq(f.body_mesh.material_overlay.get_shader_parameter("slim"), line == "slim")
			if choice == "Slim": slim_meshes[id] = f.body_mesh.mesh
			else: eq(f.body_mesh.mesh == slim_meshes[id], line == "slim", choice + " " + id)
		f.free()
		eq(store.load_slot(index), loaded)
		store.free()
		eq(FileAccess.get_file_as_string(path), bytes, "loading never rewrites any slot")
		eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK)

func test_every_form_is_another_body() -> void:
	for female: bool in [false, true]:
		for outfit: String in Creator._starters("Majin"):
			var bodies := {}; var growths := {}
			for body: String in ["Slim", "Fat"]:
				var f := Fighter.create(_look(body, {"female": female, "outfit": outfit}))
				for id: String in ALL:
					f.set_form(id)
					var what := "%s %s %s %s" % [body, id, outfit, "female" if female else "male"]
					bodies[f.body_mesh.mesh] = true; growths[f.hair.mesh] = true
					f.update(0.05, {"speed": 7.0, "onGround": true})
					eq(f.garments.is_empty(), not OutfitMesh.IDS.has(outfit), what + ": dressed")
					for g: MeshInstance3D in f.garments:
						ok(f.is_ancestor_of(g), what + ": the clothes came along")
					for i in f.body_mesh.skin.get_bind_count():   # skin and joints agree: the rest pose is undeformed
						var bone := f.skeleton.find_bone(f.body_mesh.skin.get_bind_name(i))
						if not (f.skeleton.get_bone_global_rest(bone) * f.body_mesh.skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY):
							ok(false, what + ": bind " + f.skeleton.get_bone_name(bone))
				f.set_form("")
				eq(MajinBody.variant(f.look), body.to_lower() + "_base")
				f.free()
			eq([bodies.size(), growths.size()], [8, 8], outfit + ": eight bodies, eight heads")

func test_kid_is_short_and_sockets_follow() -> void:
	var f := Fighter.create(_look("Fat"))
	var tall := f.socket("head").origin.y
	f.set_form("KidForm")
	f.update(0.05, {"speed": 0.0, "onGround": true})
	var head := (f.skeleton.transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone("DEF-head"))).origin.y * f.body.scale.y
	ok(f.socket("head").origin.y < tall * 0.8, "a small form")
	ok(absf(f.socket("head").origin.y - head) < 0.25, "effects meet the head where it is")
	f.free()

func test_creator_choice() -> void:
	UiKit.ensure_data()
	var c := Creator.new(Node.new(), 0)
	ok(not c.look.has("majinBody") and not _buttons(c).has("Fat"), "not asked for other races")
	c.look = c._fix(RuleSchema.new().default_look("Majin").merged({"build": "Slim"}, true)); c._draw()
	eq([c.look.majinBody, c.look.build], ["Slim", "Average"], "starts slim; the build Slim is not asked twice")
	eq(_buttons(c).count("Slim"), 1)
	eq(MajinBody.variant(c._fighter.look), "slim_base")
	_press(c, "Fat")
	eq(c.look.majinBody, "Fat")
	eq(MajinBody.variant(c._fighter.look), "fat_base", "the preview shows it at once")
	eq(RuleSchema.new().validate_look(c.look), null)
	c.look = c._fix(c.look.merged({"race": "Human"}, true)); c._draw()
	ok(not c.look.has("majinBody"), "gone with the race")
	for i in 30:
		c._randomize()
		eq(RuleSchema.new().validate_look(c.look), null, "random looks are valid")
		eq(c.look.has("majinBody"), c.look.race == "Majin")
	c.main.free(); c.free()

func _buttons(c: Creator) -> Array:
	return c._form.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)

func _press(c: Creator, text: String) -> void:
	for b: Button in c._form.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit(); return
	ok(false, "no button " + text)
