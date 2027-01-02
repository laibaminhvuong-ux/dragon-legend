class_name RuleSchema
extends RefCounted
# Saved dictionaries retain JS camelCase keys. Only rule method names use snake_case.
const Tables = preload("res://rules/tables.gd")
const SCHEMA_VERSION := 9
## Character slots per profile (user request 2026-11-03: 10; the classic game and old codes have 3).
const SLOT_COUNT := 10
const CODE_PREFIX := "DL1:"
var stats: Dictionary
var races: Dictionary
var outfits: Dictionary
var appearance: Dictionary
var quests: Array
var start_zones: Array

func _init(data: Object = null) -> void:
	stats = Tables.table("stats", data)
	races = Tables.table("races", data)
	outfits = Tables.table("outfits", data)
	appearance = Tables.table("appearance", data)
	quests = Tables.table("quests", data)
	start_zones = Tables.table("start_zones", data)

func new_profile() -> Dictionary:
	var slots: Array = []
	slots.resize(SLOT_COUNT)
	return {"version":SCHEMA_VERSION,"slots":slots,"lastSlot":-1}

## look.majinBody, Majin players only: the creator's Slim or Fat, or Classic (a fighter from before there was a choice).
const MAJIN_BODIES := ["Slim", "Fat", "Classic"]
## look.eyeShape and look.browShape, optional: a picked shape (drawn by FaceShape); without one the face seed decides.
const FACE_SHAPES := {"eyeShape": ["Big", "Small", "Sharp", "Gentle", "Wide"], "browShape": ["Thin", "Thick", "Arched", "Straight", "Short"]}

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func normalize_ki_hex(value: Variant) -> Variant:
	if not value is String:
		return null
	var text: String = value.strip_edges().trim_prefix("#")
	if text.length() not in [3,6]:
		return null
	for c: String in text.to_lower():
		if c not in "0123456789abcdef":
			return null
	if text.length() == 3:
		text = text[0] + text[0] + text[1] + text[1] + text[2] + text[2]
	return "#" + text.to_lower()

## Creator defaults per race: the original Ridge School gi (graphics spec 2026-12-30; Wayfarer is now an extra), not
## spiky black hair, and each race its own colours. Only new fighters use these: saves keep their stored look.
## outfitTint 7 teal, 8 maroon, 9 olive, 10 slate, 3 black, 4 white; hairColor 0 black, 1 brown, 4 red.
const STARTER_OUTFIT := "RidgeGi"
const STARTER := {"Saiyan": {"hair": "Ponytail", "hairColor": 4, "outfitTint": 7, "kiColor": 2}, "HalfSaiyan": {"hair": "Short", "hairColor": 0, "outfitTint": 10, "kiColor": 1},
	"Human": {"hair": "Short", "hairColor": 1, "outfitTint": 8, "kiColor": 0}, "Namekian": {"outfitTint": 4, "kiColor": 6},
	"FrostDemon": {"outfitTint": 3, "kiColor": 4}, "Majin": {"outfitTint": 9, "kiColor": 7}}

func default_look(race_id: String = "Saiyan") -> Dictionary:
	var race: Dictionary = races.get(race_id, races.Saiyan)
	var outfit: String = STARTER_OUTFIT if outfits.get(STARTER_OUTFIT, {}).get("starter", false) and outfit_allowed(STARTER_OUTFIT, race.id) else "TurtleGi"
	if outfit == "TurtleGi":
		for id: String in outfits:
			if outfits[id].starter and outfit_allowed(id, race.id):
				outfit = id
				break
	var st: Dictionary = STARTER.get(race.id, {})
	var hair: String = st.get("hair", "") if st.get("hair", "") in race.hairStyles else race.hairStyles[0]
	var pick := func(key: String, list: Array) -> int: return int(st.get(key, 0)) if int(st.get(key, 0)) < list.size() else 0
	return {"race":race.id,"skin":0,"face":appearance.FACES[0].id,"hair":hair,"hairColor":pick.call("hairColor", appearance.HAIR_COLORS),
		"kiColor":pick.call("kiColor", appearance.KI_COLORS),"build":"Average","outfit":outfit,"outfitTint":pick.call("outfitTint", appearance.TINTS)}

func outfit_allowed(id: String, race_id: String) -> bool:
	return outfits.has(id) and (outfits[id].races == null or race_id in outfits[id].races)

static func _index(value: Variant, list: Array) -> bool:
	return _number(value) and float(value) == floor(float(value)) and value >= 0 and value < list.size()

static func _has_id(list: Array, id: Variant) -> bool:
	return list.any(func(row: Dictionary) -> bool: return row.id == id)

func validate_look(look: Variant) -> Variant:
	if not look is Dictionary:
		return "Missing appearance"
	var race: Dictionary = races.get(look.get("race", ""), {})
	if race.is_empty():
		return "Pick a race"
	if not _index(look.get("skin"), race.skins):
		return "Bad skin colour"
	if not _has_id(appearance.FACES, look.get("face")):
		return "Bad face"
	if not _has_id(appearance.HAIR_STYLES, look.get("hair")) or look.hair not in race.hairStyles:
		return "That hair isn't available for this race"
	if not _index(look.get("hairColor"), appearance.HAIR_COLORS):
		return "Bad hair colour"
	if look.has("kiColor") and not _index(look.kiColor, appearance.KI_COLORS):
		return "Bad Ki colour"
	if look.get("kiColorHex") != null and normalize_ki_hex(look.kiColorHex) == null:
		return "Enter a valid Ki hex colour, such as #63CFFF."
	if not _has_id(appearance.BUILDS, look.get("build")):
		return "Bad build"
	if look.get("majinBody") != null and (race.id != "Majin" or look.majinBody not in MAJIN_BODIES):
		return "Bad figure"
	for k: String in FACE_SHAPES:
		if look.get(k) != null and look[k] not in FACE_SHAPES[k]:
			return "Bad face shape"
	if not outfits.get(look.get("outfit", ""), {}).get("starter", false) or not outfit_allowed(str(look.get("outfit", "")), race.id):
		return "That outfit isn't available for this race"
	if not _index(look.get("outfitTint"), appearance.TINTS):
		return "Bad outfit colour"
	return null

func new_slot(look: Dictionary, now: int = -1) -> Dictionary:
	if now < 0:
		now = int(Time.get_unix_time_from_system() * 1000.0)
	var style: Dictionary = look.duplicate(true)
	var race: String = style.get("race", "Saiyan")
	style.erase("race")
	style["kiColor"] = style.get("kiColor", 0)
	style["kiColorHex"] = normalize_ki_hex(style.get("kiColorHex"))
	style["accessory"] = style.get("accessory") if style.get("accessory") else "None"
	var allocation: Dictionary = {}
	for stat: String in stats.STAT_NAMES:
		allocation[stat] = 0
	var slot: Dictionary = {"race":race,"style":RuleStyles.DEFAULT,"appearance":style,"level":1,"xp":0,"statPoints":0,"stats":allocation,"zeni":stats.STARTING_ZENI,
		"outfits":[style.get("outfit", "TurtleGi")],"forms":[],"moves":[],"loadout":{"technique":"EnergyWave","formPath":null,"accessory":"None","kaiokenRank":2},
		"formMastery":{},"quests":{},"story":{},"zone":"mt_paozu","position":null,"createdAt":now,"playedAt":now,"playTime":0}
	RuleHeroCards.normalize(slot)
	_ensure_story(slot)
	slot.story.flags.originsRequired = true
	if slot.zone not in slot.story.unlocked:
		slot.story.unlocked.append(slot.zone)
	return slot

func _ensure_story(slot: Dictionary) -> void:
	if not slot.get("quests") is Dictionary:
		slot.quests = {}
	if not slot.get("story") is Dictionary:
		slot.story = {}
	var s: Dictionary = slot.story
	if not s.get("unlocked") is Array:
		s.unlocked = start_zones.duplicate()
	for zone_id: String in start_zones:
		if zone_id not in s.unlocked:
			s.unlocked.append(zone_id)
	if not s.get("visited") is Array:
		s.visited = []
	if not s.get("items") is Dictionary:
		s.items = {}
	if not s.get("flags") is Dictionary:
		s.flags = {}
	# Missing marker means an existing fighter: Origins stays optional without moving or resetting them.
	if not s.flags.get("originsRequired") is bool:
		s.flags.originsRequired = false
	for q: Dictionary in quests:
		var saved: Variant = slot.quests.get(q.id)
		if saved is Dictionary and (saved.get("status") == "done" or float(saved.get("completions", 0)) > 0):
			for id: String in q.get("rewards", {}).get("unlock", []):
				if id not in s.unlocked:
					s.unlocked.append(id)

## 0.1.2: the Frost race's First Form is its base look now, so its save entries count for the Second Form, which took over
## its level and quest. Nothing is removed or lowered; running it again changes nothing.
static func _frost_first_form(s: Dictionary) -> void:
	var q: Dictionary = s.quests if s.get("quests") is Dictionary else {}
	var was: Variant = q.get("Form_FirstForm")
	var now: Variant = q.get("Form_SecondForm")
	if was is Dictionary and (not now is Dictionary or (was.get("status") == "done" and now.get("status") != "done")):
		q.Form_SecondForm = was.duplicate(true)
		if was.get("status") == "active":
			q.erase("Form_FirstForm")   # carried on under the new id: cancelled or finished there
	if "SecondForm" not in s.forms and ("FirstForm" in s.forms or (was is Dictionary and was.get("status") == "done")):
		s.forms.append("SecondForm")
	var points: Variant = s.formMastery.get("FirstForm") if s.get("formMastery") is Dictionary else null
	if _number(points) and points > 0:
		var second: Variant = s.formMastery.get("SecondForm")
		s.formMastery.SecondForm = maxf(float(points), float(second) if _number(second) else 0.0)
	var pins: Variant = s.loadout.get("favoriteForms")
	if pins is Array and "FirstForm" in pins:
		pins[pins.find("FirstForm")] = "SecondForm"   # (a pin that is there twice is dropped below)
	var story: Variant = s.get("story")
	if story is Dictionary and story.get("flags") is Dictionary and str(story.flags.get("trackedQuest", "")) == "Form_FirstForm":
		story.flags.trackedQuest = "Form_SecondForm"

# Per-slot normalization is intentionally CURRENT-version: only migrate(profile) scales v1-v3 levels.
func normalize(input: Dictionary) -> Dictionary:
	var s: Dictionary = input.duplicate(true)
	s.style = RuleStyles.normalize(s.get("style"))
	if not s.get("appearance") is Dictionary:
		s.appearance = default_look(str(s.get("race", "Saiyan")))
		s.appearance.erase("race")
	var a: Dictionary = s.appearance
	a.kiColorHex = normalize_ki_hex(a.get("kiColorHex"))
	if not _index(a.get("kiColor"), appearance.KI_COLORS):
		a.kiColor = 0
	if s.get("race") != "Majin":
		a.erase("majinBody")
	elif a.get("majinBody") not in MAJIN_BODIES:
		a.majinBody = "Slim"
	for k: String in FACE_SHAPES:
		if a.get(k) not in FACE_SHAPES[k]:
			a.erase(k)
	if not s.get("stats") is Dictionary:
		s.stats = {}
	for name: String in stats.STAT_NAMES:
		if s.stats.get(name) == null:
			s.stats[name] = 0
	for key: String in ["outfits","forms","moves"]:
		if not s.get(key) is Array:
			s[key] = [a.get("outfit", "TurtleGi")] if key == "outfits" else []
	if not s.get("loadout") is Dictionary:
		s.loadout = {}
	var loadout: Dictionary = s.loadout
	if not loadout.get("technique") is String:
		loadout.technique = "EnergyWave"
	if loadout.get("kaiokenRank") not in [2,10]:
		loadout.kaiokenRank = 2
	if loadout.get("accessory") == null:
		loadout.accessory = a.get("accessory") if a.get("accessory") else "None"
	if a.get("accessory") == null:
		a.accessory = loadout.accessory
	if loadout.get("formPath") not in ["beast","instinct","ego"]:
		loadout.formPath = null
	if s.get("race") == "FrostDemon":
		_frost_first_form(s)
	var favs: Array = []
	var form_table: Dictionary = RuleTables.table("forms")
	for id: Variant in (loadout.get("favoriteForms") if loadout.get("favoriteForms") is Array else []):
		if id is String and form_table.has(id) and id not in favs:
			favs.append(id)
	if favs.is_empty():
		loadout.erase("favoriteForms")
	else:
		loadout.favoriteForms = favs
	var pins: Array = []   # Instant Transfer favourites (RuleStory.transfer_options keys)
	for key: Variant in (loadout.get("transferFavs") if loadout.get("transferFavs") is Array else []):
		if key is String and key.length() <= 80 and key not in pins and pins.size() < 24:
			pins.append(key)
	if pins.is_empty():
		loadout.erase("transferFavs")
	else:
		loadout.transferFavs = pins
	var marks: Array = []   # Ki Marks (RuleStory.place_ki_mark): {name, map, zone, x, z}, at most 3
	for m: Variant in (loadout.get("kiMarks") if loadout.get("kiMarks") is Array else []):
		if m is Dictionary and m.get("name") is String and m.get("map") is String and m.get("zone") is String and _number(m.get("x")) and _number(m.get("z")) and marks.size() < 3:
			marks.append({"name": str(m.name).left(32), "map": str(m.map), "zone": str(m.zone), "x": float(m.x), "z": float(m.z)})
	if marks.is_empty():
		loadout.erase("kiMarks")
	else:
		loadout.kiMarks = marks
	if not s.get("formMastery") is Dictionary:
		s.formMastery = {}
	for key: String in s.formMastery:
		if not _number(s.formMastery[key]) or s.formMastery[key] < 0:
			s.formMastery[key] = 0
	RuleHeroCards.normalize(s)
	_ensure_story(s)
	if s.get("race") in ["Saiyan","HalfSaiyan"]:
		for ids: Array in [["HSSJ","SSJ"],["HSSJ2","SSJ2"]]:
			if ids[0] in s.forms and ids[1] not in s.forms:
				s.forms.append(ids[1])
			var old: String = "Form_" + ids[0]
			var current: String = "Form_" + ids[1]
			if s.quests.get(old) and not s.quests.get(current):
				s.quests[current] = s.quests[old].duplicate(true)
	for key: String in ["zeni","statPoints","xp","level","createdAt","playedAt","playTime","position"]:
		if s.get(key) != null:
			continue
		match key:
			"zeni": s[key] = stats.STARTING_ZENI
			"level": s[key] = 1
			"createdAt": s[key] = int(Time.get_unix_time_from_system() * 1000.0)
			"playedAt": s[key] = s.createdAt
			"position": s[key] = null
			_: s[key] = 0
	if not s.get("zone") or s.zone == "test":
		s.zone = "earth_plains"
	return s

func migrate(input: Variant) -> Dictionary:
	if not input is Dictionary or not input.get("slots") is Array:
		return new_profile()
	var result: Dictionary = input.duplicate(true)
	var slots: Array = []
	slots.resize(SLOT_COUNT)
	var version: int = int(input.version) if _number(input.get("version")) else 1
	for i in mini(SLOT_COUNT, input.slots.size()):
		var value: Variant = input.slots[i]
		if not value is Dictionary or not value.get("race") or not value.get("appearance") is Dictionary:
			continue
		var s: Dictionary = value.duplicate(true)
		if version < 4 and _number(s.get("level")) and s.level > 1:
			var old: float = s.level
			var fraction: float = float(s.get("xp", 0)) / (floor(100.0 * pow(old, 1.5)) if old < 150 else 1.0)
			s.level = minf(2000.0, old * 10.0)
			s.statPoints = float(s.get("statPoints", 0)) + (s.level - old) * 3.0
			s.xp = floor( clampf(fraction, 0.0, 0.999) * 100.0 * pow(s.level, 1.5)) if s.level < 2000 else 0
		slots[i] = normalize(s)
	result.slots = slots
	var last: Variant = result.get("lastSlot")
	result.lastSlot = int(last) if _number(last) and float(last) == floor(float(last)) else -1
	result.version = SCHEMA_VERSION
	return result

static func _valid_utf8(bytes: PackedByteArray) -> bool:
	var i: int = 0
	while i < bytes.size():
		var lead: int = bytes[i]
		if lead < 128:
			i += 1
			continue
		var count: int = 1 if lead >= 0xc2 and lead <= 0xdf else 2 if lead >= 0xe0 and lead <= 0xef else 3 if lead >= 0xf0 and lead <= 0xf4 else -1
		if count < 0 or i + count >= bytes.size():
			return false
		var code: int = lead & (0x1f if count == 1 else 0x0f if count == 2 else 0x07)
		for j in range(1, count + 1):
			var part: int = bytes[i+j]
			if part < 0x80 or part > 0xbf:
				return false
			code = (code << 6) | (part & 0x3f)
		if code < (0x80 if count == 1 else 0x800 if count == 2 else 0x10000) or code > 0x10ffff or (code >= 0xd800 and code <= 0xdfff):
			return false
		i += count + 1
	return true

func import_code(code: String) -> Dictionary:
	var text: String = code.strip_edges()
	if not text.begins_with(CODE_PREFIX):
		return {"ok":false,"error":"That isn't a save code for The Dragon Legend"}
	var payload: String = text.substr(CODE_PREFIX.length())
	var regex := RegEx.new()
	regex.compile("^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$")
	if payload.is_empty() or regex.search(payload) == null:
		return {"ok":false,"error":"The save code is damaged"}
	var bytes: PackedByteArray = Marshalls.base64_to_raw(payload)
	if not _valid_utf8(bytes):
		return {"ok":false,"error":"The save code is damaged"}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary or not json.data.get("slots") is Array:
		return {"ok":false,"error":"The save code is damaged"}
	if not _number(json.data.get("version", 1)):
		return {"ok":false,"error":"The save code is damaged"}
	if json.data.get("version", 1) > SCHEMA_VERSION:
		return {"ok":false,"error":"That save is from a newer version. Update the game first."}
	return {"ok":true,"profile":migrate(json.data)}

func export_code(profile: Dictionary) -> String:
	return CODE_PREFIX + Marshalls.raw_to_base64(JSON.stringify(profile).to_utf8_buffer())
