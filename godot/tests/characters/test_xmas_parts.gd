extends "res://tests/rules/story_case.gd"
# Winter Festival character pass (0.0.9, task X2; tools/xmas_looks.mjs, characters/xmas_parts.gd, skirt.gd coat,
# fx/aura.gd "ice"): the five winter outfits unlock through the festival quests' flags, every look builds, the winter
# king's two phase looks exist, the giant wears the ice aura, and no display name is a canon name.

const OUTFITS := {"xmas_outfit_santa_gi": "FestiveGi", "xmas_outfit_cozy_sweater": "CozySweater", "xmas_outfit_winter_cloak": "WinterCloak",
	"xmas_outfit_ribbon_vest": "RibbonVest", "xmas_outfit_snowflake_robe": "SnowflakeRobe"}
const CHAIN := ["xmas_1_deliveries", "xmas_2_tree", "xmas_3_fawn", "xmas_4_gifts", "xmas_5_frost_king"]

func _pieces(f: Fighter) -> Array:
	return f.skeleton.find_children("*", "MeshInstance3D", true, false)

func _has_mesh(f: Fighter, key: String) -> bool:
	if not Parts._meshes.has(key): return false
	return _pieces(f).any(func(mi: MeshInstance3D) -> bool: return mi.visible and mi.mesh == Parts._meshes[key])

func test_outfits_hidden_until_their_flag() -> void:
	var outfits: Dictionary = RuleTables.table("outfits")
	var flags: Dictionary = RuleTables.table("events").xmas.flags
	for flag: String in OUTFITS:
		var id: String = OUTFITS[flag]
		ok(flag in flags.values(), flag + " is a festival unlock flag")
		var o: Dictionary = outfits[id]
		eq(str(o.flag), flag, id + " unlock flag")
		ok(not o.starter and o.unlock != "shop", id + " is not a starter or shop outfit")
		ok(id in RuleTables.table("outfit_order") and id in Outfits.ALL, id + " is a player outfit")
		var givers: Array = RuleTables.table("quests").filter(func(q: Dictionary) -> bool: return flag in q.get("rewards", {}).get("flags", []))
		eq(givers.size(), 1, flag + " is set by one festival quest")
		ok(not givers.is_empty() and id in givers[0].rewards.get("outfits", []), id + " is given with its flag")
	var s := Session.new("Human")
	ok(not s.story.shop().any(func(r: Dictionary) -> bool: return str(r.id) in OUTFITS.values()), "not sold")
	for id: String in OUTFITS.values():
		ok(id not in s.slot.outfits, id + " is not owned at the start")
		eq(s.game.customize_appearance({"outfit": id}), "You do not own that outfit.", id + " cannot be worn before")

func test_quest_chain_unlocks_the_outfits() -> void:
	RuleSeason.force = true
	var s := Session.new("Human")
	go(s, "snowpeak_village")
	for id: String in CHAIN:
		var q: Dictionary = s.story.quest[id]
		if id == "xmas_4_gifts":
			s.at(s.story.npc_pos(s.story.npc.grandpa_frost))
			ok(s.story.accept_quest(id), "accept the gift hunt")
			run_steps(s, q)
		else:
			play(s, q)
	for flag: String in OUTFITS:
		ok(s.slot.story.flags.get(flag, false), flag + " set")
		ok(OUTFITS[flag] in s.slot.outfits, OUTFITS[flag] + " owned with its flag")
	eq(s.game.customize_appearance({"outfit": "SnowflakeRobe"}), null, "a festival outfit can be worn")
	ok(s.game.equip_outfit("FestiveGi"), "and equipped from the journal")
	RuleSeason.force = null

func test_outfit_looks_build() -> void:
	var expect := {"FestiveGi": "xmas_santa_hat", "CozySweater": "xmas_flake", "WinterCloak": "xmas_cloak", "RibbonVest": "xmas_bow", "SnowflakeRobe": "xmas_flake"}
	for race: String in ["Human", "Saiyan", "FrostDemon", "Namekian"]:
		for id: String in expect:
			var f := Fighter.create({"race": race, "outfit": id})
			ok(_has_mesh(f, expect[id]), "%s/%s wears its piece" % [race, id])
			f.free()
	var robe := Fighter.create({"race": "Human", "outfit": "SnowflakeRobe"})
	ok(not robe.skirt.is_empty() and robe.cape != null, "snowflake robe: skirt and cape")
	robe.free()

func test_grandpa_look() -> void:
	var c: Dictionary = RuleTables.table("characters").grandpa_frost
	eq(str(c.look.age), "elder", "elder face and body")
	var f := Fighter.create(c.look)
	for key: String in ["xmas_santa_hat", "xmas_belt", "xmas_buckle", "xmas_sack", "xmas_staff", "fg_fur"]:
		ok(_has_mesh(f, key), "grandpa wears " + key)
	eq(f.skirt.size(), 2, "coat + fur trim")
	var v: PackedVector3Array = f.skirt[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var hem_front := INF
	for p in v:
		if p.y < 0.6 and p.z > 0.0: hem_front = minf(hem_front, absf(p.x))
	ok(hem_front > 0.02, "split front: no coat at the front centre below the waist (%.3f)" % hem_front)
	f.free()

func test_frost_king_phases_look() -> void:
	var c: Dictionary = RuleTables.table("characters").frost_king
	var looks: Dictionary = RuleTables.table("form_looks")
	ok(looks.has("FrostKingStorm") and looks.has("FrostKingCrystal"), "both phase looks exist")
	eq(str(c.look.formLooks.Giant), "FrostKingCrystal")
	var f := Fighter.create(c.look)
	for key: String in ["xmas_ice_crown", "xmas_royal_cape", "xmas_sceptre"]:
		ok(_has_mesh(f, key), "phase 1 " + key)
	f.set_form("FrostKingStorm")
	ok(not _has_mesh(f, "xmas_royal_cape"), "storm: cape off")
	for key: String in ["xmas_icicle_horns", "xmas_shoulder_crystals", "xmas_ice_wings", "xmas_ice_shards"]:
		ok(_has_mesh(f, key), "phase 2 " + key)
	var shards: Array = _pieces(f).filter(func(mi: MeshInstance3D) -> bool: return mi.mesh == Parts._meshes.get("xmas_ice_shards"))
	ok(not shards.is_empty() and shards[0].visibility_range_end > 0.0, "orbiting shards have a distance limit")
	f.set_form("Giant")
	near(f.body.scale.y / f.base_scale.y, 3.0, 1e-5, "giant x3")
	for key: String in ["xmas_crystal_crown", "xmas_plates_back", "xmas_plates_chest", "xmas_plates_thigh1", "xmas_crystal_halo"]:
		ok(_has_mesh(f, key), "phase 3 " + key)
	ok(not _has_mesh(f, "xmas_icicle_horns"), "storm gear gone")
	ok(f.form_aura != null and f.form_aura.look.get("style") == "ice", "the giant wears the ice aura")
	ok(f.form_aura.outer == null and f.form_aura.inner == null, "no flame shells")
	ok(f.form_aura.ice_crystals != null and f.form_aura.frost_ring != null, "ice crystals and frost ring")
	ok(f.form_aura.frost_ring.visibility_range_end > 0.0 and f.form_aura.ice_crystals.visibility_range_end > 0.0, "distance limited")
	f.form_aura.update(0.1)   # no shells to update
	f.set_form("")
	ok(_has_mesh(f, "xmas_royal_cape") and not _has_mesh(f, "xmas_crystal_halo"), "back to the regal look")
	f.free()

func test_no_canon_display_names() -> void:
	var names: Dictionary = RuleTables.table("names")
	var words: Array = ["Saiyan", "Majin"]
	for pair: Array in names.NAMES + names.TERMS:
		words.append(str(pair[0]))
	var texts: Array = []
	for id: String in ["grandpa_frost", "frost_king"]:
		texts.append(str(RuleTables.table("characters")[id].name))
	for id: String in OUTFITS.values():
		texts.append(str(RuleTables.table("outfits")[id].name))
	for q: Dictionary in RuleTables.table("quests"):
		if q.get("event", "") == "xmas":
			texts.append_array([str(q.title), str(q.offer), str(q.done)])
			for st: Dictionary in q.steps:
				texts.append_array([str(st.get("text", "")), str(st.get("reply", ""))])
	for n: Dictionary in RuleTables.table("npcs"):
		for ph: Dictionary in n.get("phases", []) if n.get("event", "") == "xmas" else []:
			texts.append_array([str(ph.get("name", "")), str(ph.get("text", ""))])
	for t: String in texts:
		for w: String in words:
			ok(RegEx.create_from_string("\\b" + w.replace(".", "\\.") + "\\b").search(t) == null, "no canon name %s in: %s" % [w, t])
		eq(RuleRuntime.rename_text(t), t, "shown as written: " + t)
