extends TestCase
# Race and outfit pieces fit the bodies they are worn on: they were made for the first mannequin.

func test_dome_fits_the_skull() -> void:
	for look: Dictionary in [{}, {"female": true}, {"age": "child"}, {"body": "classic"}]:
		var f := Fighter.create({"race": "FrostDemon", "outfit": "RidgeGi"}.merged(look))
		var box: AABB = f.skeleton.get_bone_global_rest(f.skeleton.find_bone("DEF-head")) * f.dome.transform * f.dome.mesh.get_aabb()
		var skull := Hair.skull(f.body_mesh.mesh)
		ok(box.end.x > skull.w and box.end.x < skull.w * 1.3, "%s: dome half width %.3f on a skull of %.3f" % [look, box.end.x, skull.w])
		ok(box.end.y > skull.top and box.end.y < skull.top + 0.02, "%s: dome closes over the crown" % look)
		f.free()

func test_race_pieces_stay_under_sleeves() -> void:
	for t: Array in [["RidgeGi", 2], ["Wayfarer", 0], ["VanguardSuit", 0], ["FrostBody", 3]]:
		var f := Fighter.create({"race": "FrostDemon", "outfit": t[0]})
		eq((f.get_meta("shells") as Array).size(), t[1], "%s: Frost shells left showing" % t[0])
		f.free()

func test_capes_hang_clear_of_the_back() -> void:
	for look: Dictionary in [{}, {"build": "Muscular"}, {"female": true}]:
		var f := Fighter.create({"race": "Namekian", "outfit": "NamekRobe"}.merged(look))
		ok(f._back_through_cape() < 0.001, "%s: the back stays under the cape" % look)
		f.free()

func test_ape_aura_is_the_size_of_the_ape() -> void:
	var f := Fighter.create({"race": "Saiyan"})
	f.set_form("Oozaru")
	eq(f.form_aura.scale, Vector3.ONE * GreatApe.VISUAL_SCALE, "aura drawn as large as the ape")
	f.free()
