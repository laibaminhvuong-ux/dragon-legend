extends TestCase
# Character audit task 3 (2026-12-13) + graphics spec 2026-12-30: the creator starts in the original Ridge School gi, with
# per-race hair and colours; saves keep their stored look; NPC palette / material / silhouette pass.

func test_default_look_is_original_per_race() -> void:
	var schema := RuleSchema.new()
	var seen := {}
	for race: String in RuleTables.table("race_order"):
		var look := schema.default_look(race)
		eq(schema.validate_look(look), null, race)
		eq(look.outfit, "RidgeGi", race + " starts in the Ridge School gi")
		ok(look.hair != "Spiky", race + ": not the spiky default")
		ok(look.outfitTint != 0, race + ": not the orange tint")
		seen[look.outfitTint] = true
	eq(seen.size(), RuleTables.table("race_order").size(), "every race has its own outfit colour")
	eq(schema.default_look("Saiyan").hair, "Ponytail")
	ok("Spiky" in RuleTables.table("races").Saiyan.hairStyles, "Spiky stays selectable")
	ok("TurtleGi" in RuleTables.table("outfit_order") and RuleTables.table("outfits").TurtleGi.starter, "the gi stays selectable for old saves")

func test_saves_keep_their_look() -> void:
	var schema := RuleSchema.new()
	var old := {"race": "Saiyan", "skin": 0, "face": "Calm", "hair": "Spiky", "hairColor": 0, "kiColor": 0, "build": "Average", "outfit": "TurtleGi", "outfitTint": 0}
	var slot := schema.new_slot(old, 1000)
	var n := schema.normalize(slot)
	eq([n.appearance.outfit, n.appearance.hair, n.appearance.outfitTint], ["TurtleGi", "Spiky", 0], "normalize keeps a stored gi look")

func test_new_looks_are_creator_choices() -> void:
	UiKit.ensure_data()
	var schema := RuleSchema.new()
	for race: String in ["Saiyan", "HalfSaiyan", "Human"]:
		var look := schema.default_look(race)
		look.merge({"outfit": "VanguardSuit", "hair": "Comet"}, true)
		eq(schema.validate_look(look), null, race)
	for race: String in RuleTables.table("race_order"):
		ok("VanguardSuit" in Creator._starters(race), race + ": Vanguard offered")

func test_wayfarer_parts() -> void:
	var p := Outfits.parts("Wayfarer", 0x1e7f7a)
	var c := BodyRegions.colours(p)
	ok(c[BodyRegions.TOP] != c[BodyRegions.PLATE], "cropped jacket: shirt below the chest")
	eq(c[BodyRegions.BELT], Color.hex(0x4a3020ff), "plain leather belt")
	ok(not p.has("sash") and not p.has("wrist"), "no gi sash or wristbands")
	ok(Outfits.parts("Wayfarer", 0x1e1e23).inner != p.inner, "light shirt under a black jacket")
	var f := Fighter.create(RuleSchema.new().default_look("Human").merged({"outfit": "Wayfarer"}, true))
	ok(not f.garments.is_empty(), "wears the Blender-made jacket (emblem painted on it)")
	f.free()

func test_npc_palette_pass() -> void:
	var chars: Dictionary = RuleTables.table("characters")
	ok(chars.farmer.look.get("outfitRgb") != chars.training_guide.look.get("outfitRgb"), "farmer and guide differ")
	ok(chars.training_guide.look.outfit != "TurtleGi", "guide no longer in the hero's gi")
	ok(chars.archivist_tem.look.outfitRgb != chars.vael.look.outfitRgb, "Tem and Vael differ")
	ok(chars.announcer.look.outfitRgb != chars.magenta.look.outfitRgb, "announcer and Majenta differ")
	for id: String in ["vael", "nyxara", "zero_origin", "archivist_tem", "farmer"]:
		ok(chars[id].look.has("outfitRgb2"), id + ": own belt colour, not black")
	ok(float(chars.morrigath.look.plateRough) > 0.42, "Morrigath's plate is dull")
	for id: String in ["farmer", "training_guide", "announcer", "archivist_tem"]:
		ok(chars[id].look.get("sculpt") is Dictionary, id + ": own build")

## User request 2026-12-13: outside Saiyan, the creator never offers the orange gi or the orange outfit colour.
func test_no_orange_outside_saiyan() -> void:
	UiKit.ensure_data()
	for race: String in RuleTables.table("race_order"):
		var gi_offered: bool = "TurtleGi" in Creator._starters(race)
		var orange_hidden: bool = 0 in Creator._hidden_tints(race)
		if race == "Saiyan":
			ok(gi_offered and not orange_hidden, "Saiyan keeps the gi and the orange colour as options")
		else:
			ok(not gi_offered, race + ": no orange gi in the creator")
			ok(orange_hidden, race + ": no orange outfit colour in the creator")
