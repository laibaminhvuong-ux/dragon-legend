extends TestCase
# look.majinBody (0.1.2): the figure a Majin player picks. Old looks, new looks, bad values, save codes and co-op.

func _look(extra := {}) -> Dictionary:
	return RuleSchema.new().default_look("Majin").merged(extra, true)

func test_validation() -> void:
	var schema := RuleSchema.new()
	eq(schema.validate_look(_look()), null, "an old look without the field stays valid")
	for v: String in RuleSchema.MAJIN_BODIES:
		eq(schema.validate_look(_look({"majinBody": v})), null, v)
	for bad: Variant in ["Huge", "", "slim", 3, true, [], {}]:
		eq(schema.validate_look(_look({"majinBody": bad})), "Bad figure", str(bad))
	eq(schema.validate_look(schema.default_look("Human").merged({"majinBody": "Slim"})), "Bad figure", "no other race has one")

func test_loading_a_save() -> void:
	var schema := RuleSchema.new()
	var old := schema.new_slot(_look(), 1000)
	old.merge({"level": 2000, "forms": ["SuperMajin", "KidForm", "PureMajin"], "formMastery": {"PureMajin": 900}}, true)
	var copy := old.duplicate(true)
	var n := schema.normalize(old)
	eq(old, copy, "loading leaves the input slot untouched")
	eq(n.appearance.majinBody, "Slim", "a fighter from before the choice uses Slim")
	var rest: Dictionary = n.appearance.duplicate(); rest.erase("majinBody")
	for k: String in old.appearance:
		eq(rest.get(k), old.appearance[k], k + " unchanged")
	eq([n.level, n.forms, n.formMastery.PureMajin], [2000, old.forms, 900], "level, forms and mastery kept")
	eq(schema.normalize(n).appearance, n.appearance, "loading again changes nothing")
	for bad: Variant in ["Huge", 7, null, []]:
		eq(schema.normalize(schema.new_slot(_look({"majinBody": bad}), 1000)).appearance.majinBody, "Slim", "unknown value: " + str(bad))
	eq(schema.normalize(schema.new_slot(_look({"majinBody": "Fat"}), 1000)).appearance.majinBody, "Fat")
	var human := schema.new_slot(schema.default_look("Human").merged({"majinBody": "Fat"}), 1000)
	ok(not schema.normalize(human).appearance.has("majinBody"), "dropped on another race")

func test_save_code_round_trip() -> void:
	var schema := RuleSchema.new()
	var profile := schema.new_profile()
	profile.slots[0] = schema.new_slot(_look({"majinBody": "Slim"}), 1000)
	profile.slots[1] = schema.new_slot(_look(), 1000)
	var back := schema.import_code(schema.export_code(profile))
	ok(back.ok)
	eq(back.profile.slots[0].appearance.majinBody, "Slim")
	eq(back.profile.slots[1].appearance.majinBody, "Slim")

func test_coop_partner_sees_the_figure() -> void:
	var schema := RuleSchema.new()
	var service := CoopService.new()
	var code := service.create_room()
	var figures := {"one": "Fat", "two": null}   # "two" comes with an old save
	for id: String in figures:
		var slot := schema.new_slot(_look({"majinBody": figures[id]} if figures[id] != null else {}), 1000)
		ok(CoopCodec.import_valid(slot), id)
		eq(service.authenticate(id, id, {"type": "join", "version": CoopCodec.VERSION, "token": CoopCodec.secret(), "code": code, "slot_index": 0, "slot": slot, "name": id}, 0).type, "welcome")
		service.receive(id, {"type": "command", "name": "enter", "args": []}, 0)
	var seen: Dictionary = JSON.parse_string(JSON.stringify(service.snapshot("two")))
	eq(seen.friends[0].look.majinBody, "Fat", "the partner's figure arrives")
	eq(seen.slot.appearance.majinBody, "Slim")
	eq(service.snapshot("one").friends[0].look.majinBody, "Slim")
	var bad := schema.new_slot(_look({"majinBody": "Huge"}), 1000)
	ok(not CoopCodec.import_valid(bad), "a made-up figure is refused at the door")
	service.shutdown()
