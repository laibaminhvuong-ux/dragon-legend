extends TestCase
# Task GC (2026-12-30): Blender-made outfits (OutfitMesh) and hair: used when present, painted outfit when missing,
# valid skinning, creator tint, level of detail, and the drawn head light.

func _look(outfit: String, extra := {}) -> Dictionary:
	var l: Dictionary = RuleSchema.new().default_look("Human")
	l.merge({"outfit": outfit, "outfitTint": 8, "faceSeed": "face:1"}, true)
	l.merge(extra, true)
	return l

func test_outfits_are_worn_and_skinned() -> void:
	for outfit: String in OutfitMesh.IDS:
		for female: bool in [false, true]:
			var f := Fighter.create(_look(outfit, {"female": female}))
			eq(f.garments.size(), 2, "%s: clothes and sash tails" % outfit)
			var arr: Array = (f.garments[0] as MeshInstance3D).mesh.surface_get_arrays(0)
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var binds := (f.garments[0] as MeshInstance3D).skin.get_bind_count()
			var bad := 0
			for v in w.size() / 4:
				var sum := w[v * 4] + w[v * 4 + 1] + w[v * 4 + 2] + w[v * 4 + 3]
				if absf(sum - 1.0) > 0.01: bad += 1
			for i in b: if i < 0 or i >= binds: bad += 1
			eq(bad, 0, "%s: every vertex has full, valid weights" % outfit)
			ok((f.garments[0].mesh as ArrayMesh).get_meta("lods", {}).size() >= 2, "%s has levels of detail" % outfit)
			f.free()

func test_tint_colours_the_cloth() -> void:
	var a := OutfitMesh.palette(Outfits.parts("RidgeGi", 0x7a2335))
	var b := OutfitMesh.palette(Outfits.parts("RidgeGi", 0x1e7f7a))
	eq(a[OutfitMesh.JACKET], Parts.hx(0x7a2335)); eq(b[OutfitMesh.JACKET], Parts.hx(0x1e7f7a))
	eq(a[OutfitMesh.TRIM], b[OutfitMesh.TRIM], "the border stays bone white")

func test_legacy_outfits_without_arm_metadata_keep_their_sleeves() -> void:
	var fixture := OS.get_cache_dir().path_join("dragon-legend-outfit-legacy-%d" % Time.get_ticks_usec()) + "/"
	eq(DirAccess.make_dir_recursive_absolute(fixture), OK, "create temporary legacy outfit fixture")
	for outfit: String in OutfitMesh.IDS:
		var id: String = OutfitMesh.IDS[outfit]
		var filename := "%s_hero_male_" % id
		var baseline := Fighter.create(_look(outfit))
		var expected := baseline.body_mesh.mesh
		baseline.free()
		var legacy: ArrayMesh = (load(OutfitMesh.DIR + filename + "outfit.res") as ArrayMesh).duplicate()
		if legacy.has_meta("show_arm"): legacy.remove_meta("show_arm")
		eq(ResourceSaver.save(legacy, fixture + filename + "outfit.res"), OK)
		eq(ResourceSaver.save(load(OutfitMesh.DIR + filename + "tails.res"), fixture + filename + "tails.res"), OK)
		OutfitMesh.dir = fixture
		var f := Fighter.create(_look(outfit))
		OutfitMesh.dir = OutfitMesh.DIR
		eq(f.garments.size(), 2, outfit + ": legacy outfit and tails still load")
		eq(f.body_mesh.mesh, expected, outfit + ": legacy sleeve cutoff matches the current asset")
		f.free()
		for part: String in ["outfit", "tails"]:
			eq(DirAccess.remove_absolute(fixture + filename + part + ".res"), OK)
	eq(DirAccess.remove_absolute(fixture), OK)

func test_missing_files_fall_back() -> void:
	OutfitMesh.dir = "res://nowhere/"
	var f := Fighter.create(_look("RidgeGi"))
	eq(f.garments.size(), 0, "painted outfit")
	ok(f.body_mesh.mesh.get_surface_count() > 0)
	f.free()
	OutfitMesh.dir = OutfitMesh.DIR
	var story := {"faceSeed": "farmer", "outfit": "CraneGi"}
	eq(Hair.mesh_for(story, "short"), Hair.mesh("short"), "the story cast keeps its own hair")
	ok(Hair.mesh_for(_look("RidgeGi"), "short") != Hair.mesh("short"), "players get the sculpted one")

func test_new_hair_keeps_its_shape_in_forms() -> void:
	for style: String in ["ridge", "comet"]:
		for form_hair: String in ["same", "ssj1", "ssj3", "ego"]:
			eq(Hair.form_style(form_hair, style), style + "_up")
		ok(Hair.mesh_for(_look("RidgeGi"), style) != Hair.mesh_for(_look("RidgeGi"), style + "_up"))

func test_one_build_shares_its_clothes() -> void:
	var meshes: Array = []
	for seed: String in ["face:1", "face:2"]:   # dressed one after the other, as crowds are
		var f := Fighter.create(_look("Wayfarer", {"faceSeed": seed}))
		meshes.append(f.garments[0].mesh)
		f.free()
	eq(meshes[0], meshes[1], "a second face does not sculpt the clothes again")

func test_ink_is_drawn_once_and_not_into_the_shadow_maps() -> void:
	var f := Fighter.create({"race": "Human", "outfit": "RidgeGi"})
	for g in f.garments:
		var ink := (g.material_override as ShaderMaterial).next_pass as ShaderMaterial
		ok(ink.shader.code.contains("ALPHA ="), "see-through pass: skips the depth and shadow passes")
		eq(ink.render_priority, Material.RENDER_PRIORITY_MIN, "but still under auras and effects")
	f.free()
