extends "res://tests/rules/game_case.gd"
# TASK L: Tab locks the enemy nearest the camera's aim (a cone in front), never one behind you; a lock on a
# trainee you are not fighting lets go by itself, and so does leaving the area.

func _place(g: RuleGame, e: Dictionary, x: float, z: float) -> void:
	e.pos = g.player.pos + Vector3(x, 0, z)
	e.home = e.pos

func test_lock_picks_the_enemy_in_front_not_the_nearest_behind() -> void:
	var g := fresh()
	_place(g, g.combat.enemies[0], 0, -5)   # nearer, behind
	_place(g, g.combat.enemies[1], 3, 20)   # further, in front (yaw 0 faces +z)
	tick(g, {"lock_on": true})
	eq(g.player.lockTarget, g.combat.enemies[1].id, "the one in front")
	tick(g, {"lock_on": true})
	eq(g.player.lockTarget, null, "Tab again lets go")

func test_lock_follows_the_camera_and_refuses_when_nothing_is_in_front() -> void:
	var g := fresh()
	_place(g, g.combat.enemies[0], 0, -8)
	tick(g, {"lock_on": true, "cam_yaw": PI})   # the camera looks back at it
	eq(g.player.lockTarget, g.combat.enemies[0].id, "camera aim decides")
	tick(g, {"lock_on": true})
	var g2 := fresh()
	_place(g2, g2.combat.enemies[0], 0, -8)
	_place(g2, g2.combat.enemies[1], 20, 0)   # 90 degrees off: outside the cone
	tick(g2, {"lock_on": true, "cam_yaw": 0.0})
	eq(g2.player.lockTarget, null, "nothing in front: no lock")
	ok((g2.events as Recorder).log.any(func(x: Dictionary) -> bool: return str(x.value.get("text", "")) == "No target in front"), "told why")

func test_an_idle_lock_on_a_peaceful_trainee_lets_go_after_six_seconds() -> void:
	var g := fresh()
	var e: Dictionary = g.combat.enemies[0]
	e.key = "patrol_test"
	_place(g, e, 0, 12)
	tick(g, {"lock_on": true})
	eq(g.player.lockTarget, e.id)
	tick(g, {}, 300)
	eq(g.player.lockTarget, e.id, "still locked at 5 s")
	tick(g, {}, 70)
	eq(g.player.lockTarget, null, "released after 6 s without a fight")
	tick(g, {"lock_on": true})
	tick(g, {}, 240)
	g.combat.hit(e, 1, g.player)   # a hit keeps it
	tick(g, {}, 240)
	eq(g.player.lockTarget, e.id, "fighting keeps the lock")

func test_a_region_change_lets_go() -> void:
	var g := fresh()
	_place(g, g.combat.enemies[0], 0, 9)
	tick(g, {"lock_on": true})
	eq(g.player.lockTarget, g.combat.enemies[0].id)
	g.combat.lock_region = "elsewhere"   # as if the player crossed into another area
	tick(g)
	eq(g.player.lockTarget, null)

func test_town_trainees_camp_outside_the_town_not_in_the_square() -> void:
	var earth := RulePlanet.new("earth")
	var centre: Dictionary = earth.place_in("snowpeak_village", 0, 0)
	var camp: Dictionary = RuleCombat.camp_in(earth, "snowpeak_village")
	ok(Vector2(float(camp.x) - float(centre.x), float(camp.z) - float(centre.z)).length() > 110.0 + 8.0, "past the village edge (radius 110)")
