extends TestCase
# The Frost player's own bodies (characters/frost_body.gd): every form its own shape and pieces, for the player only.

const ORDER := {"": "first", "SecondForm": "second", "ThirdForm": "third", "FinalForm": "final", "FullPower": "final", "Golden": "final", "Black": "final"}

func _player(extra := {}) -> Dictionary:
	return RuleSchema.new().default_look("FrostDemon").merged({"faceSeed": "player:Test"}).merged(extra, true)

## The files of the Frost pieces a fighter wears.
func _pieces(f: Fighter) -> Array:
	var out := []
	for file: String in FrostBody._loaded:
		for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == BodySculpt.sculpted(FrostBody._loaded[file], f.sculpt): out.append(file.get_file().get_basename())
	out.sort()
	return out

func test_every_form_is_its_own_body_and_base_comes_back() -> void:
	for female: bool in [false, true]:
		var f := Fighter.create(_player({"female": female, "outfit": "RidgeGi"}))
		var base := [_pieces(f), f.body_mesh.mesh, f.body.scale, f.material.get_shader_parameter("skin_color"), f.skeleton.get_child_count()]
		for id: String in ORDER:
			f.set_form(id)
			eq(f.form_id, id)
			var got := _pieces(f)
			eq(got.size(), 6, "%s: head, tail, two shoulders, two forearms" % id)
			ok(got.all(func(p: String) -> bool: return p.begins_with(ORDER[id] + "_" + f.hero_body_kind())), "%s wears the %s body only: %s" % [id, ORDER[id], got])
			ok(f.dome == null and (f.get_meta("shells") as Array).is_empty() if f.has_meta("shells") else f.dome == null, "%s: no old dome or shells" % id)
			eq(float(f.material.get_shader_parameter("skin_metal")), 0.0, "%s: matte" % id)
			for k in 3: f.update(0.03, {"speed": 6.0, "onGround": true})
		f.set_form("SecondForm"); f.set_form("")
		eq([_pieces(f), f.body_mesh.mesh, f.body.scale, f.material.get_shader_parameter("skin_color"), f.skeleton.get_child_count()], base, "base restored")
		f.free()

func test_all_outfits_and_builds_build_and_sleeves_cover_the_arms() -> void:
	for outfit: String in Fighter.Tables().outfits:
		for build: String in ["Slim", "Muscular", "Short"] if outfit == "RidgeGi" else ["Average"]:
			var f := Fighter.create(_player({"outfit": outfit, "build": build}))
			f.set_form("SecondForm")
			var got := _pieces(f)
			ok(got.size() in [2, 4, 6], "%s %s: %s" % [outfit, build, got])
			if outfit in ["Wayfarer", "VanguardSuit", "SaiyanArmor", "FrostArmor"]: eq(got.size(), 2, "%s: nothing through its sleeves" % outfit)
			f.free()

func test_only_the_players_looks_get_them() -> void:
	var play := _player()
	var co_op := play.duplicate(); co_op.erase("faceSeed")   # network/room.gd sends the slot's look as it is
	for l: Dictionary in [play, co_op, play.merged({"faceSeed": "face:12"}, true)]:
		eq(FrostBody.stage(l), "first", "a creator's fighter")
	var f := Fighter.create(play); f.set_form("ThirdForm")
	eq(FrostBody.stage(f.look.duplicate(true)), "third", "the avatar double copies the look it has now"); f.free()
	# NPCs: the play scenes give them their id as face seed
	for l: Dictionary in [play.merged({"faceSeed": "patrol_ally_3"}, true), play.merged({"faceSeed": "e12"}, true), co_op.merged({"physique": "frigor"}), co_op.merged({"raceParts": true}), {"race": "FrostDemon"}]:
		eq(FrostBody.stage(l), "", "an NPC: %s" % l)
	for race: String in ["Human", "Saiyan", "Namekian", "Majin"]:
		eq(FrostBody.stage(RuleSchema.new().default_look(race)), "")
	var n := 0
	var chars: Dictionary = Fighter.Tables().characters
	for id: String in chars:
		if not chars[id].get("look") is Dictionary or chars[id].look.get("race") != "FrostDemon": continue
		n += 1
		eq(FrostBody.stage(chars[id].look), "", id)
		var bare: Dictionary = chars[id].look.duplicate(); bare.erase("faceSeed")
		eq(FrostBody.stage(bare), "", id + " even without its face seed")
		var npc := Fighter.create(chars[id].look)
		for form: String in ["SecondForm", "FinalForm", ""]:
			npc.set_form(form)
			eq(_pieces(npc), [], "%s %s keeps the old pieces" % [id, form])
		npc.free()
	ok(n >= 20, "%d Frost NPCs checked" % n)
