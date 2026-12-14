extends TestCase
# Instant Transfer to a teammate (co-op): the room lists who is where, the jump runs host-side like `transfer`.

func fighter() -> Dictionary:
	var schema := RuleSchema.new()
	var slot := schema.new_slot(schema.default_look("Human"), 1000)
	slot.zone = "amber_city"
	slot.level = 200
	slot.moves.append("InstantTransmission")
	return slot

func room() -> CoopRoom:
	var r := CoopRoom.new({"code": "123456", "members": {}})
	for id: String in ["owner", "guest"]:
		ok(r.add(id, id, fighter()).get("ok", false))
		eq(r.command(id, "enter", []), null)
	return r

func steps(r: CoopRoom, n: int) -> void:
	for i: int in n:
		r.step(1.0 / 60.0)

func test_jump_to_a_teammate_on_the_same_map() -> void:
	var r := room()
	steps(r, 2)
	var owner: RuleGame = r.members.owner.game
	var guest: RuleGame = r.members.guest.game
	guest.player.pos = Vector3(owner.player.pos.x + 90.0, owner.player.pos.y, owner.player.pos.z + 30.0)
	var mates: Array = r.teammates(str(owner.player.id))
	eq(mates.size(), 1, "the other player")
	eq(str(mates[0].name), "guest")
	eq(int(mates[0].level), 200)
	var rows: Array = r.members.owner.story.transfer_options().filter(func(x: Dictionary) -> bool: return x.group == "mate")
	eq(rows.size(), 1, "a Teammates row")
	eq(str(rows[0].key), "mate:" + str(guest.player.id))
	eq(r.command("owner", "transfer", [str(rows[0].key)]), null, "on the way")
	steps(r, 40)
	var d := Vector2(owner.player.pos.x - guest.player.pos.x, owner.player.pos.z - guest.player.pos.z).length()
	ok(d > 1.0 and d < 12.0, "landed beside them (%.1f m)" % d)

func test_refused_when_the_teammate_is_indoors_or_on_a_rift_mission() -> void:
	var r := room()
	r.travel_member("guest", "interior_home")
	eq(r.command("guest", "enter", []), null)
	var row: Dictionary = r.members.owner.story.transfer_options().filter(func(x: Dictionary) -> bool: return x.group == "mate")[0]
	var start: Vector3 = r.members.owner.game.player.pos
	ok(str(r.command("owner", "transfer", [str(row.key)])).contains("indoors"), "indoors: refused with why")
	steps(r, 40)
	near(Vector2(r.members.owner.game.player.pos.x - start.x, r.members.owner.game.player.pos.z - start.z).length(), 0.0, 0.5, "did not move")
	ok(str(r.command("owner", "transfer", ["mate:nobody"])).contains("sense"), "someone not in the room")

func test_client_mirror_lists_teammates_from_the_snapshot() -> void:
	var mirror := CoopStoryMirror.new(RuleGame.new(0, fighter(), null), null)
	var fake := {"latest": {"self": "friend:a", "players": [
		{"id": "friend:a", "name": "Me", "active": true, "map": "earth", "zone": "amber_city", "level": 9, "x": 0, "z": 0},
		{"id": "friend:b", "name": "Bình", "active": true, "map": "earth", "zone": "amber_city", "level": 12, "x": 5, "z": 5},
		{"id": "friend:c", "name": "Chi", "active": false, "map": "earth", "zone": "amber_city", "level": 3, "x": 0, "z": 0}]}}
	var holder := Holder.new(fake.latest)
	mirror.connection = weakref(holder)
	var mates: Array = mirror.teammates()
	eq(mates.map(func(p: Dictionary) -> String: return str(p.name)), ["Bình"], "others in play only")

class Holder extends RefCounted:
	var latest: Dictionary
	func _init(l: Dictionary) -> void: latest = l
