extends TestCase
# Every landmark type in the game has a builder, and each landmark sits where the rules put it.

func test_every_type_has_a_builder() -> void:
	var L: GDScript = load("res://world/landmarks.gd")
	var zones: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones.json"))
	var types := {}
	for z: Dictionary in zones.values():
		for l: Dictionary in z.get("landmarks", []):
			types[l.type] = true
	var missing: Array = []
	for t: String in types:
		if not L.has_builder(t):
			missing.append(t)
	eq(missing, [], "types without a builder")
	ok(types.size() >= 33, "%d landmark types" % types.size())

func test_placed_at_rule_positions() -> void:
	for id in ["earth_plains", "namek", "west_city", "cell_games"]:
		var zone: RefCounted = load("res://rules/zone.gd").new(id)
		var root: Node3D = load("res://world/landmarks.gd").build(zone)
		var groups: Array = root.get_children().filter(func(c: Node) -> bool: return c.has_meta("landmark"))
		var built: Array = zone.landmarks.filter(func(l: Dictionary) -> bool: return str(l.type) != "town")   # towns stream in (TownStream)
		eq(groups.size(), built.size(), "%s: one node per landmark" % id)
		for g: Node3D in groups:
			var l: Dictionary = g.get_meta("landmark")
			near(g.position.x, float(l.x), 1e-4, "%s %s x" % [id, l.type])
			near(g.position.z, float(l.z), 1e-4, "%s %s z" % [id, l.type])
			ok(g.get_child_count() > 0, "%s %s has geometry" % [id, l.type])
		root.free()

## Every Blender model is used by a builder, and what ships of the landmark art stays inside its 20 MB budget.
func test_models_are_used_and_within_budget() -> void:
	var source := ""
	for f in DirAccess.get_files_at("res://world"):
		if f.begins_with("landmarks") and f.ends_with(".gd"):
			source += FileAccess.get_file_as_string("res://world/" + f)
	var bytes := 0
	for f in DirAccess.get_files_at(LandmarkKit.DIR):
		if not f.ends_with(".import"):
			continue
		var id := f.trim_suffix(".import")
		if id.ends_with(".glb"):
			ok(source.contains('"%s"' % id.trim_suffix(".glb")), id + " is placed by a builder")
		var cfg := ConfigFile.new()
		eq(cfg.load(LandmarkKit.DIR + f), OK, f)
		var made: String = cfg.get_value("remap", "path", cfg.get_value("remap", "path.s3tc", ""))
		bytes += FileAccess.get_file_as_bytes(made).size()
	ok(bytes > 0 and bytes < 20 * 1024 * 1024, "landmark art ships in %.1f MB" % (bytes / 1048576.0))
