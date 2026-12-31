extends TestCase
## Exact frame-by-frame reference captured before the U1 rules change.
const Fixture = preload("res://tests/bench/heavy_fight_fixture.gd")
const REFERENCE := "res://tests/rules/heavy_fight_reference.json"

func _replay(name: String) -> void:
	var original_season: Variant = RuleSeason.force
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE))
	eq(int(reference.version), 1)
	eq(int(reference.seed), Fixture.SEED)
	for entry: Dictionary in reference.cases:
		var definition: Dictionary = entry.definition
		if definition.name != name: continue
		var g: RuleGame = Fixture.make_game(int(definition.active), str(definition.area), int(definition.get("level", 80)))
		var damage_events := 0
		var defeats := 0
		var down_frames := 0
		var recoveries := 0
		for frame in int(definition.frames):
			g.events.log.clear()
			if definition.sustain: Fixture.sustain(g, int(definition.active))
			g.update(Fixture.DT, Fixture.intents(frame))
			if g.player.health <= 0: down_frames += 1
			for event: Dictionary in g.events.log:
				if event.event == "damage": damage_events += 1
				if event.event == "enemyDefeated": defeats += 1
				if event.event == "notify" and str(event.value.get("text", "")).begins_with("Recovered."): recoveries += 1
			var actual: String = Fixture.digest(g)
			if actual != entry.digests[frame]:
				eq(actual, entry.digests[frame], "%s first divergent frame %d" % [name, frame])
				RuleSeason.force = original_season
				return
		print("REPLAY %s frames=%d damage_events=%d defeats=%d down_frames=%d recoveries=%d" % [name, int(definition.frames), damage_events, defeats, down_frames, recoveries])
		RuleSeason.force = original_season
		return
	ok(false, "Missing replay case " + name)
	RuleSeason.force = original_season

func test_sustained_crowd_matches_every_reference_frame() -> void:
	_replay("crowd")

func test_all_66_active_match_every_reference_frame() -> void:
	_replay("all_active")

func test_town_floors_roads_and_collision_match_every_reference_frame() -> void:
	_replay("town")

func test_natural_fight_damage_death_and_respawn_match_reference() -> void:
	_replay("natural")
