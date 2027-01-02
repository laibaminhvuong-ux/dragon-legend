extends TestCase
# Super Saiyar 2, 3 and 4 as players wear them (Fighter.PLAYER_FORMS): running lightning, the mane on its own chain and the
# modelled fur. The story cast and every other NPC keep the shared looks.

const POSES := [{"speed": 0.0, "onGround": true}, {"speed": 4.0, "onGround": true}, {"speed": 12.0, "onGround": true}, {"flying": true, "speed": 18.0, "onGround": false},
	{"dashing": true, "speed": 24.0, "onGround": true}, {"charging": true, "speed": 0.0, "onGround": true}, {"speed": 0.0, "onGround": true, "inCombat": true}]

func _look(extra := {}) -> Dictionary:
	return {"race": "Saiyan", "hair": "Spiky", "outfit": "RidgeGi", "outfitTint": 7, "faceSeed": "player:Test"}.merged(extra, true)

func test_only_players_get_them() -> void:
	for id: String in ["SSJ2", "SSJ3", "SSJ4"]:
		var p := Fighter.create(_look()); p.set_form(id)
		var n := Fighter.create(_look({"faceSeed": "patrol_7", "outfit": "TurtleGi"})); n.set_form(id)
		eq(p.form_look(id), Fighter.Tables().form_looks[id + "Player"], id + ": the player's own look")
		eq(n.form_look(id), Fighter.Tables().form_looks[id], id + ": an NPC keeps the shared one")
		ok(n.mane == null and n.pelt.is_empty() and n.form_aura.running == null and n.form_aura.bolts != null, id + ": nothing new on an NPC")
		p.free(); n.free()

func test_who_is_a_player() -> void:
	for s: String in ["", "player:Ann", "face:12", "maxed:Saiyan"]: ok(Fighter.is_player_seed(s), s + " is a player")
	for s: String in ["goku", "player", "enemy:trainee:3", "rift:m1:2:0"]: ok(not Fighter.is_player_seed(s), s + " is not")

func test_lightning_runs_round_the_body() -> void:
	var f := Fighter.create(_look()); f.set_form("SSJ2")
	var b: AuraBolts = f.form_aura.running
	ok(b != null and b.bolts.size() >= 6, "several bolts at once")
	for i in 60:
		f.update(1.0 / 30.0, POSES[2])
		ok(b.mesh.get_surface_count() == 1, "there is lightning in every drawing")
	var box := (b.mesh as ImmediateMesh).get_aabb()
	ok(box.size.y > 0.8 and box.size.length() < 4.0, "over the whole body, and on it (%s)" % box)
	ok((b.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() < 1500, "cheap")
	Settings.set_value("reduceFlashes", true)
	for i in 30: f.update(1.0 / 30.0, POSES[2])
	ok(b.calm and (b.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() < 400, "calmer with fewer flashes, still there")
	Settings.set_value("reduceFlashes", false)
	f.set_form("")
	ok(f.form_aura == null, "gone with the form")
	f.free()

func test_every_base_hair_grows_the_mane_and_comes_back() -> void:
	for h: String in ["Spiky", "Ridge", "Comet", "Long", "Bun", "None"]:
		var f := Fighter.create(_look({"race": "HalfSaiyan", "hair": h}))
		var own := f.hair
		for id: String in ["SSJ3", "SSJ4", "SSJ", "SSJ3"]:
			f.set_form(id); f.update(0.1, POSES[1])
			eq(f.mane != null, id != "SSJ", "%s %s: mane" % [h, id])
			ok(f.hair.visible and (own == null or own == f.hair or not own.visible), "one head of hair at a time")
		f.set_form("")
		eq(f.hair, own, h + ": own hair back")
		ok(f.mane == null and (own == null or own.visible), "no mane left")
		f.free()

## The mane's vertices skinned on the CPU against the trunk and arms, in every kind of movement and for every build.
func test_the_mane_stays_out_of_the_body() -> void:
	for extra: Dictionary in [{}, {"female": true}, {"build": "Muscular"}, {"build": "Short", "female": true}]:
		for id: String in ["SSJ3", "SSJ4"]:
			var f := Fighter.create(_look(extra)); f.set_form(id)
			for p: Dictionary in POSES:
				var worst := 0.0
				for i in 45:
					f.update(1.0 / 30.0, p)
					if i % 9 == 8: worst = maxf(worst, _inside(f))
				ok(worst < 0.03, "%s %s %s: %.1f%% of the hair is inside the body" % [id, extra, p, worst * 100.0])
			f.free()

func _inside(f: Fighter) -> float:
	f.mane._pose()
	var sk := f.skeleton
	var at := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone("DEF-" + b)).origin
	var limbs := []
	for s: String in ["L", "R"]: limbs.append_array([[at.call("upper_arm." + s), at.call("forearm." + s), 0.045], [at.call("forearm." + s), at.call("hand." + s), 0.038]])
	var i := sk.find_bone("DEF-spine.003"); var back := (sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse()).affine_inverse()
	var arr: Array = f.hair.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var skin := f.hair.skin
	var m: Array = []
	for b in 4: m.append(f.mane.get_bone_global_pose(b) * skin.get_bind_pose(b))
	var bad := 0; var all := 0
	for k in range(0, v.size(), 3):
		var q := Vector3.ZERO
		for b in 4: q += (m[b] as Transform3D) * v[k] * w[k * 4 + b]
		if v[k].y > -0.08: continue   # what hangs free of the head
		all += 1
		var r := back * q
		var hit := r.y > 1.05 and r.y < 1.42 and absf(r.x) < 0.12 and r.z > -0.10 and r.z < 0.12
		for l: Array in limbs: hit = hit or q.distance_to(Geometry3D.get_closest_point_to_segment(q, l[0], l[1])) < l[2]
		bad += int(hit)
	return float(bad) / maxi(1, all)

func test_fur_grows_from_the_body_and_the_clothes_make_room() -> void:
	for outfit: String in ["RidgeGi", "Wayfarer", "VanguardSuit", "TurtleGi", "SaiyanArmor"]:
		for female: bool in [false, true]:
			var f := Fighter.create(_look({"outfit": outfit, "female": female}))
			var body := f.body_mesh.mesh; var colours: Variant = f.material.get_shader_parameter("colors")
			var coat: Mesh = f.garments[0].mesh if not f.garments.is_empty() else null
			f.set_form("SSJ4")
			ok(not f.pelt.is_empty() and f.pelt.node.skin != null, outfit + ": skinned fur")
			ok(f.pelt.node.mesh.surface_get_array_index_len(0) / 3 < 12000, "no heavier than an outfit")
			if coat != null: ok(f.garments[0].mesh.surface_get_array_index_len(0) < coat.surface_get_array_index_len(0), "the jacket's top is gone")
			f.update(0.1, POSES[1])
			f.set_form("")
			ok(f.body_mesh.mesh == body and f.material.get_shader_parameter("colors") == colours and (coat == null or f.garments[0].mesh == coat), outfit + ": dressed as before")
			ok(f.skeleton.get_node_or_null("Pelt") == null, "no fur left")
			f.free()
