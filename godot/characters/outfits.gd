class_name Outfits
extends RefCounted
# ------------------------------------------------------------------------------------------------ look fields
# Optional per-character look fields (cast batch B1, 2026-11-10). All are optional: a look without them (every
# player save) draws exactly as before. NPC looks set them in tools/godot_additions.mjs. Colours are 0xRRGGBB ints
# (or "#rrggbb" strings).
#   Race parts (Parts.features): each race has defaults, these override one at a time.
#     raceParts: false          start from no race parts at all (then add some back with the keys below)
#     tail:    false | "saiyan" | "frost" | "cat"     (Saiyan default "saiyan", FrostDemon "frost")
#     dome:    false | true     Frost Demon head dome (FrostDemon default true; form_looks dome colour still applies)
#     shells:  false | true     Frost Demon shoulder domes + chest plate (FrostDemon default true)
#     antenna: false | "namek" | "long" | "buu"      (Namekian "namek", Majin "buu"; "long" = two long feelers)
#     ears:    false | "pointed" Namek/Kai pointed ears (Namekian default "pointed")
#     patches: false | true     Namekian pink arm patches (Namekian default true)
#   Hair (Hair.base_style):
#     hairAnyRace: true         draw look.hair even on a hairless race (Namekian/FrostDemon/Majin). Races with hair
#                               (Saiyan/HalfSaiyan/Human) draw every style, also ones the creator does not offer them.
#     hair adds the NPC-only styles "Mohawk", "AngelCrest", "Dreadlocks".
#     hairRgb: 0xRRGGBB         base hair colour instead of the 6-colour hairColor palette (form_looks hair colours
#                               still replace it during a form and it comes back after).
#   Eyes:   eyeRgb: 0xRRGGBB    base eye colour (instead of the race default); form_looks eyes still win in a form.
#   Outfit (Outfits.for_look):
#     outfitRgb:  0xRRGGBB      the outfit's main colour instead of the outfitTint palette entry
#     outfitRgb2: 0xRRGGBB      accent colour: sash, wristbands, undershirt and armour trim (where the outfit has them)
#     outfitParts: {part: colour | false}   per-part override, applied last. Parts: top, pants, shoes, sash, wrist,
#                               undershirt, gloves, collar, cape, boot_trim, laces (colour = add/recolour, false =
#                               remove), plate / trim (armour colours; plate on an outfit without armour adds a
#                               cuirass), pads (bool, armour shoulder pads), sleeves / vest (bool), cloth (0..1 looseness).
#   Costume: look.costume may be one id or an array of ids (Parts.costume), e.g. ["halo", "potara"].
# Cast batch B3 (Frieza Force, Frost Demons, Z-era Saiyans):
#   outfit "FriezaForce": battle armour with big flared shoulder flaps, hip flaps and a ribbed belly panel; outfitRgb =
#                               the body suit, plate = white chest plate, trim (outfitRgb2) = flaps/belly/belt colour.
#                               outfitParts flaps / belly (bool) switch those pieces (also on any armoured outfit).
#   outfit "FrostBody":         no clothes at all (a Frost Demon's natural body): every region shows the skin, so
#                               forms recolour the whole body. outfitParts can still paint chitin: {top: 0xe8f0ec}.
#   outfitParts value "skin":   that region shows the skin (e.g. {pants: "skin"}).
#   domeRgb / shellRgb:         Frost dome colour and shoulder/chest shell colour (default purple dome, bone-white
#                               shells); form_looks dome / shells still win during a form.
#   skinMetal: 0..1             metallic skin outside forms (Mecha Frigor).
#   form_looks extras (Parts.form_extras): shells (colour), chitin (colour of the torso, forearm guards and shins: two-tone
#                               Frost forms), gear (array of Parts.gear ids worn only in that form, e.g. horns).
#   New gear ids: scouter, scouter_red, scouter_purple, scouter_blue, frost_horns, frost_horns_big, cold_horns,
#                 third_crest, head_spikes, mustache, tiara, red_bands, cap, four_eyes.
#   Forms (cast batch B2, Fighter.set_form / form_look):
#     form: "SSJ2"              drawn in this form from the start (NPCs only; Majinn Vegara)
#     formLooks: {form: lookId}  show a form with this character's own form_looks entry, e.g. {"SSJ": "SSJBroly"}
#     form_looks entries may set fur: 0xRRGGBB (red Super Saiyan 4 fur on arms and chest).
# Cast batch B4 (Boo saga, Cyborgs, Cel, Red Ribbon; characters/cast_b4.gd):
#   outfit "RRUniform":         Red Ribbon uniform: jacket = outfitRgb/tint, darker trousers, black belt + boots, red
#                               chest badge (NPCs only, not in ALL).
#   outfitParts badge / epaulettes / cape_collar: colour | false   chest badge disc, gold shoulder boards, a tall
#                               stand-up wizard collar behind the head (Babido). Bare torso: {top: "skin", sleeves: false}.
#   skinPattern: "spots" | "plates" | "majin"   on the bare skin: Cel spots, cyborg panel seams, Boo's soft glossy tone
#                               with a lighter belly; patternRgb = spot / seam colour.
#   faceRgb:  the front of the face in its own colour (Cel's white face).
#   mark: "majin" (+ majinMarkRgb)   the Majin "M" on the forehead (painted; B5's faceMarks/markRgb are separate).
#   wingRgb:  colour of the cell_wings gear.
#   New gear ids: cell_crest, cell_wings, cell_tail, cell_beak, m_belt, android_dome, rr_cap, gamma_helmet,
#                 gamma_helmet2, pui_helmet, dabura_horns, scarf_orange, scarf_red, eyepatch, gero_beard, hoops.
#   Look-only Cel stages in form_looks: CellImperfect, CellSemiPerfect, CellPerfect, CellSuperPerfect (gear tail/beak).
# Cast batch B6 (Namekians, demons, animals, creatures; characters/creature_bodies.gd, all look.costume ids):
#   namek_turban, pilaf_hat, ninja_hood, pig_head, cat_head, dog_head, monkey_head, big_mustache, plant_head, bat_wings,
#   demon_crest, oni_horns, prop_cane, prop_staff, prop_katana, prop_turtle_shell, suspenders; creature bodies
#   battle_walker / oracle_fish hide the humanoid and draw a mech / a fish in a bowl instead.
# Cast batch B5 (Earth humans; Parts.facial_hair + characters/face_gear.gd, called from Parts.dress):
#   hair adds "CenterPart", "Bob", "TwinTails", "Afro", "BigCurly", "Topknot", "SidePonytail", "ShoulderStraight", "Slick".
#   moustache: "thick" (B3's bar moustache) | "bushy" | "long" | "thin";  beard: "long" | "full" | "short" | "goatee";
#     facialHairRgb (default: the hair colour, so hairColor 5 gives white).
#   glasses: "round" | "sunglasses" | "square" (+ glassesRgb frame colour).
#   hat: "skullcap" | "pompom" | "beanie" | "bandana" | "headband" | "turban" | "ribbon" (+ hatRgb, hatRgb2 = ball/jewel).
#   thirdEye: true.   faceMarks: ["dots", "cheek_circles", "scar_cheek", "scar_eye"] (+ markRgb).
#   jewellery: ["champion_belt", "earrings", "bracelets", "necklace"] (+ jewelRgb, default gold).
#   neckwear: "scarf" | "fur_collar" (+ neckRgb).
# Cast fixes (2026-11-13; characters/skirt.gd, NPC-only outfits, not in ALL):
#   outfit "Dress":             a sleeveless knee-length dress (Bulna): outfitRgb = the dress, bare legs, outfitRgb2 =
#                               the shoes. outfitParts sleeves: true gives it sleeves (young Bulna).
#   outfit "LongDress":         a long side-slit dress over trousers (Chi-Mei): outfitRgb = the dress, outfitRgb2 = the
#                               sash; outfitParts pants = the trousers ("skin" = bare legs).
#   outfitParts skirt: colour | false   a skirt on any outfit (two halves worn on the thighs, so the hem follows the
#                               legs); skirtLen: metres below the hip joint (0.42 knee, 0.66 mid-shin, 0.84 ankle).
#   form_looks robeOff: true    the cape and look.costume pieces are hidden during that form (Orange Piccor).
# Original starter (2026-12-13): outfit "Wayfarer" (creator default for every race, rules/schema.gd STARTER).
#   outfitParts inner: colour   the torso below the chest (PLATE_Y) on a cloth top: a cropped jacket over a shirt.
#   outfitParts belt:  colour   a plain belt (belt region only, no sash piece).
#   outfitParts emblem: colour  the four-point compass emblem on the left chest (CastB4.dress).
# Winter Festival (0.0.9, characters/xmas_parts.gd): outfits FestiveGi / CozySweater / WinterCloak / RibbonVest /
#   SnowflakeRobe (parts "gear": ids worn with the outfit). outfitParts coat: colour  a straight coat from the waist
#   with a split front and fur trim (Skirt, length skirtLen; coatTrim = the fur colour, default white). Costume / gear
#   ids: santa_hat, fur_ruff, knit_scarf, knit_flake, winter_cloak, ribbon_bow, snowflake_emblem, coat_belt, gift_sack,
#   frost_staff, held_gift, ice_crown, royal_cape, ice_sceptre, icicle_horns, shoulder_crystals, ice_wings, ice_shards,
#   crystal_crown, crystal_plates, crystal_halo. form_looks aura style "ice" (fx/aura.gd): crystals + frost ring.
# ------------------------------------------------------------------------------------------------
# What each outfit is made of (ported from web/src/character/cage_model.js outfitParts): colours for the
# body regions plus extra pieces (armour plate/pads, cape, collar, gloves). `tint` is the player's outfit colour.
# rough: the cloth roughness (shader cloth_rough, default 0.88 = matte gi; suits/silk/leather lower; look.clothRough wins).
# cloth: how loose the clothes are (Cloth: 0 skin-tight suit/armour .. 1 very baggy gi); boot_trim / laces: the boots'
# cuff trim line and wrap laces (defaults in BodyRegions.colours; laces the boot colour = plain boots).

const ALL := ["Wayfarer", "RidgeGi", "VanguardSuit", "TurtleGi", "WeightedGi", "CraneGi", "SaiyanArmor", "EliteArmor", "SaiyanSuit", "FrostArmor",
	"PrideTrooper", "NamekRobe", "GiantsRobe", "AngelRobe", "CapsuleCorp", "MajinVest", "FriezaForce",
	"FestiveGi", "CozySweater", "WinterCloak", "RibbonVest", "SnowflakeRobe"]
## A region colour that shows the skin instead of cloth (BodyRegions.colours).
const SKIN := -1

static func parts(outfit: String, tint: int) -> Dictionary:
	match outfit:
		"FriezaForce":   # cast batch B3: Frieza Force battle armour (suit = tint, white plate, yellow-brown flaps)
			return {"top": tint, "pants": tint, "shoes": 0xf2f2f2, "wrist": tint, "armor": {"plate": 0xf4f2ea, "trim": 0xc8963a, "pads": false, "flaps": true, "belly": true}, "cloth": 0.0, "boot_trim": 0xc8963a, "laces": 0xf2f2f2, "rough": 0.55}
		"FrostBody":   # cast batch B3: no clothes, the natural Frost Demon body (not offered to players)
			return {"top": SKIN, "pants": SKIN, "shoes": SKIN, "cloth": 0.0, "boot_trim": SKIN, "laces": SKIN}
		"RRUniform":   # cast batch B4: Red Ribbon uniform (jacket = tint, darker trousers, black belt and boots, badge; NPCs only)
			return {"top": tint, "pants": _shade(tint, 0.78), "shoes": 0x1a1a1e, "sash": 0x1a1a1e, "sleeves": true, "cloth": 0.4, "boot_trim": 0x1a1a1e, "laces": 0x1a1a1e, "badge": 0xc8202a, "rough": 0.8}
		"SaiyanArmor", "EliteArmor":
			return {"top": 0x1c2a5c, "pants": 0x1c2a5c, "shoes": 0xf2f2f2, "sleeves": true, "armor": {"plate": 0xf4f2ea, "trim": 0xd8b04a if outfit == "EliteArmor" else tint, "pads": true}, "cloth": 0.0, "boot_trim": 0xd8b04a if outfit == "EliteArmor" else 0x1c2a5c, "laces": 0xf2f2f2, "rough": 0.6}
		"FrostArmor":
			return {"top": 0x2a1c3c, "pants": 0x2a1c3c, "shoes": 0xe8e8e8, "sleeves": true, "armor": {"plate": 0xf0eef6, "trim": tint, "pads": true}, "cloth": 0.0, "boot_trim": 0x6a3a9a, "laces": 0xe8e8e8, "rough": 0.6}
		"SaiyanSuit":
			return {"top": _shade(tint, 0.55), "pants": _shade(tint, 0.55), "shoes": 0xf2f2f2, "gloves": 0xf2f2f2, "sleeves": true, "cloth": 0.0, "boot_trim": _shade(tint, 0.55), "laces": 0xf2f2f2, "rough": 0.55}
		"PrideTrooper":
			return {"top": 0xb8202a, "pants": 0x161616, "shoes": 0x161616, "gloves": 0x161616, "sash": 0x161616, "sleeves": true, "cloth": 0.15, "boot_trim": 0xb8202a, "laces": 0x161616, "rough": 0.7}
		"NamekRobe":
			return {"top": tint, "pants": tint, "shoes": 0x6a3a22, "sash": 0x3a8acf, "cape": 0xf4f2ea, "wrist": 0x3a8acf, "cloth": 0.85, "boot_trim": 0xc89a5a}
		"GiantsRobe":
			return {"top": 0x3a2a4a, "pants": 0x3a2a4a, "shoes": 0x2a1a12, "cape": 0x8a1a2a, "sleeves": true, "cloth": 0.75, "boot_trim": 0x8a1a2a}
		"AngelRobe":
			return {"top": tint, "pants": tint, "shoes": 0x1a1a1a, "sash": 0x1a1a1a, "collar": 0xd8b04a, "sleeves": true, "cloth": 0.7, "boot_trim": 0xd8b04a, "rough": 0.62}
		"CapsuleCorp":
			return {"top": tint, "pants": 0x2a3a5a, "shoes": 0x2a2a2a, "sleeves": true, "cloth": 0.35, "boot_trim": 0xf2f2f2, "laces": 0x2a2a2a, "rough": 0.7}
		"Wayfarer":   # 2026-12-13 original starter: cropped travel jacket (tint) over a shirt, slate trousers, leather belt + boots, compass emblem
			var inner := 0xd9cfb8 if Color.hex((tint << 8) | 0xff).get_luminance() < 0.15 else 0x46403a   # dark shirt (light one under a black jacket)
			return {"top": tint, "inner": inner, "undershirt": inner, "pants": 0x4a4f62, "shoes": 0x5a3a26, "belt": 0x4a3020, "sleeves": true, "cloth": 0.35, "boot_trim": 0xd8b26a, "laces": 0x5a3a26, "emblem": 0xd8b26a, "rough": 0.72}
		"RidgeGi":   # 2026-12-30 Ridge School training gi (Blender mesh: OutfitMesh): sleeveless wrap (tint), bone border, charcoal high-neck undershirt and trousers
			return {"top": tint, "inner": 0x34323c, "undershirt": 0x34323c, "pants": 0x3b3947, "shoes": _shade(tint, 0.62), "sash": 0xe6dabf, "wrist": 0xe9e0cb, "belt": 0x34323c, "cloth": 0.6, "boot_trim": 0xf0e6cf, "laces": 0xe9e0cb, "rough": 0.8}
		"VanguardSuit":   # 2026-12-31 Orbit Vanguard armour (Blender mesh: OutfitMesh): slanted plate (tint), gunmetal lames, ink-blue suit, mint edges, one shoulder guard
			return {"top": tint, "inner": 0x2c3145, "undershirt": 0x2c3145, "pants": 0x2c3145, "shoes": 0x474e63, "sash": _shade(tint, 0.62), "wrist": 0x5d6880, "belt": 0x5d6880, "sleeves": true, "cloth": 0.0, "boot_trim": 0x9fe0cf, "laces": 0x474e63, "rough": 0.5}
		# Winter Festival outfits (0.0.9; unlocked by the festival quests, tools/xmas_looks.mjs). Fixed colours (no tint);
		# "gear" = XmasParts / Parts.gear ids worn with the outfit (Parts.dress).
		"FestiveGi":   # red gi, white fur trim, floppy festive hat
			return {"top": 0xc41e2a, "pants": 0xc41e2a, "shoes": 0x1a1a1e, "sash": 0xf6f4ee, "wrist": 0xf6f4ee, "undershirt": 0xf6f4ee, "cloth": 0.9, "boot_trim": 0xf6f4ee, "laces": 0x1a1a1e, "gear": ["santa_hat", "fur_ruff"]}
		"CozySweater":   # green knit sweater with a white snowflake, brown trousers, red scarf
			return {"top": 0x2a7a3c, "pants": 0x3a2a22, "shoes": 0x5a3a26, "sleeves": true, "cloth": 0.6, "boot_trim": 0xf2efe6, "laces": 0x5a3a26, "rough": 0.95, "gear": ["knit_scarf", "knit_flake"]}
		"WinterCloak":   # pale robe, ice-blue sash, a long white cloak with a fur mantle
			return {"top": 0xe9eef4, "pants": 0x9fb4cc, "shoes": 0x8a96a8, "sash": 0x7ab4dc, "wrist": 0x7ab4dc, "sleeves": true, "cloth": 0.85, "boot_trim": 0xf8fbff, "gear": ["winter_cloak"]}
		"RibbonVest":   # red vest wrapped like a present: gold sash, wristbands and a ribbon bow on the chest
			return {"top": 0xb81a26, "pants": 0x6a1018, "shoes": 0x2a1a12, "sash": 0xe4b23a, "wrist": 0xe4b23a, "vest": true, "cloth": 0.9, "boot_trim": 0xe4b23a, "gear": ["ribbon_bow"]}
		"SnowflakeRobe":   # deep blue mage robe to mid-shin, white collar and sash, pale cape, glowing snowflake
			return {"top": 0x2450a8, "pants": 0x1c3c80, "shoes": 0x1a2a50, "sash": 0xeaf4ff, "collar": 0xeaf4ff, "cape": 0x9cc8f0, "skirt": 0x2450a8, "skirtLen": 0.66, "sleeves": true, "cloth": 0.6, "boot_trim": 0xeaf4ff, "rough": 0.62, "gear": ["snowflake_emblem"]}
		"MajinVest":
			return {"top": 0x241a2e, "pants": 0xf2f0ea, "shoes": 0x1a1a1a, "sash": 0x111111, "wrist": 0xd8b04a, "vest": true, "cloth": 0.9, "rough": 0.8}
		"Dress":   # 2026-11-13: sleeveless knee-length dress, bare legs (NPC only)
			return {"top": tint, "pants": SKIN, "shoes": 0xc8323a, "skirt": tint, "skirtLen": 0.42, "vest": true, "cloth": 0.0, "boot_trim": 0x3a4a8a, "laces": 0xf2f2f2, "rough": 0.75}
		"LongDress":   # 2026-11-13: long side-slit dress over trousers, sash at the waist (NPC only)
			return {"top": tint, "pants": _shade(tint, 0.6), "shoes": 0xc8323a, "sash": _shade(tint, 0.45), "skirt": tint, "skirtLen": 0.7, "vest": true, "cloth": 0.0, "boot_trim": 0xf2f2f2, "rough": 0.66}
		"CraneGi":
			return {"top": tint, "pants": _shade(tint, 0.75), "shoes": 0x1a1a1a, "sash": 0x1a1a1a, "cloth": 0.9}
		"WeightedGi":
			return {"top": tint, "pants": tint, "shoes": 0x1d3a8a, "sash": 0x1d3a8a, "wrist": 0x1d3a8a, "undershirt": 0x1d3a8a, "cloth": 1.0}
		_:  # TurtleGi
			return {"top": tint, "pants": tint, "shoes": 0x1d3a8a, "sash": 0x1d3a8a, "wrist": 0x1d3a8a, "undershirt": 0x1d3a8a, "cloth": 1.0}

static func _shade(hex: int, k: float) -> int:
	var c := Color.hex((hex << 8) | 0xff) * k
	return (int(c.r8) << 16) | (int(c.g8) << 8) | int(c.b8)

## Accent parts that look.outfitRgb2 recolours.
const ACCENT := ["sash", "wrist", "undershirt"]
## Outfits whose accent colour (outfitRgb2) is the shoes instead (they have no sash/wristbands).
const ACCENT_SHOES := ["Dress"]

## The outfit parts for a look: its palette tint or own colours (look.outfitRgb / outfitRgb2 / outfitParts, see the top).
static func for_look(look: Dictionary, palette_tint: int) -> Dictionary:
	var main := rgb(look.get("outfitRgb"))
	var p := parts(str(look.get("outfit", "TurtleGi")), main if main >= 0 else palette_tint)
	var accent := rgb(look.get("outfitRgb2"))
	if accent >= 0:
		for k: String in ACCENT:
			if p.has(k): p[k] = accent
		if str(look.get("outfit", "")) in ACCENT_SHOES: p.shoes = accent
		if p.has("armor"): p.armor.trim = accent
	var over: Variant = look.get("outfitParts")
	if over is Dictionary:
		for k: String in over:
			var v: Variant = over[k]
			match k:
				"plate", "trim":
					if rgb(v) < 0: continue
					if not p.has("armor"): p.armor = {"plate": rgb(v), "trim": rgb(v), "pads": false}
					p.armor[k] = rgb(v)
				"pads", "flaps", "belly":
					if p.has("armor"): p.armor[k] = v is bool and v
				"sleeves", "vest":
					p[k] = v is bool and v
				"cloth":
					if v is int or v is float: p[k] = clampf(float(v), 0.0, 1.0)
				"skirtLen":
					if v is int or v is float: p[k] = clampf(float(v), 0.15, 0.9)
				_:
					if v is bool and not v: p.erase(k)
					elif v is String and v == "skin": p[k] = SKIN
					elif rgb(v) >= 0: p[k] = rgb(v)
	return p

## A colour field as 0xRRGGBB: an int/float or a "#rrggbb" / "0xrrggbb" string; -1 when unset or invalid.
static func rgb(v: Variant) -> int:
	if v is int or v is float:
		return clampi(int(v), 0, 0xffffff) if float(v) >= 0.0 else -1
	if v is String:
		var t := (v as String).strip_edges().trim_prefix("#").trim_prefix("0x")
		if t.length() == 6 and t.is_valid_hex_number():
			return t.hex_to_int()
	return -1
