extends "res://tests/rules/game_case.gd"
func test_diagonal_speed_and_no_runtime_state_in_saves() -> void:
	var a := fresh()
	var b := fresh()
	tick(a,{"move_z":1},120)
	tick(b,{"move_x":1,"move_z":1},120)
	near(Vector2(b.player.vel.x,b.player.vel.z).length(),a.player.runSpeed,0.00001)
	var saved: Dictionary = a.to_save()
	ok(saved.position is Dictionary)
	ok(not saved.has("vel"))
	ok(not saved.has("dashRemaining"))
func test_dash_cost_direction_cooldown_and_stun_cancel() -> void:
	var g := fresh()
	var start: Vector3 = g.player.pos
	var cost: float = g.movement.tuning.dashCost*RuleGame.KI_COST_EASE
	tick(g,{"dash":true,"move_x":1})
	near(g.player.ki,g.player.maxKi-cost)
	ok(g.player.dashing)
	tick(g,{"dash":true,"move_x":1},9)
	near(g.player.ki,g.player.maxKi-cost)
	ok(g.player.pos.x-start.x>4)
	tick(g,{},3)
	eq(g.player.dashing,false)
	g.player.stun = 1.0
	tick(g,{"dash":true,"charge":true,"melee":true})
	eq(g.player.dashing,false)
	eq(g.player.charging,false)
func test_flight_pitch_hover_descent_and_no_ki_drain() -> void:
	var g := fresh()
	g.player.ki = 100
	tick(g,{"flight":true,"ascend":true})
	ok(g.player.flying)
	tick(g,{"fly_pitch":1,"move_z":1},45)
	var high: float = g.player.pos.y
	ok(high>8)
	tick(g,{},30)
	near(g.player.pos.y,high,0.0001)
	tick(g,{"fly_pitch":-1},20)
	ok(g.player.pos.y<high)
	g.player.ki = 0.0
	tick(g,{"charge":true})
	eq(g.player.flying,true,"empty ki doesn't end flight")
	eq(g.player.charging,true,"you can charge in the air too (user request 2026-11-03)")
	tick(g,{"flight":true})
	eq(g.player.flying,false)
	tick(g,{},10)
	ok(g.player.vel.y<0)
func test_charge_caps_pool_and_suppresses_movement_and_attack() -> void:
	var g := fresh()
	g.player.ki = 1
	tick(g,{"charge":true,"move_x":1,"melee":true},600)
	near(g.player.ki,g.player.maxKi)
	ok(g.player.charging)
	near(g.player.vel.length(),0)
	eq(g.player.attackSerial,0)
	tick(g)
	eq(g.player.charging,false)
func test_jump_gravity_bounds_and_restored_airborne_slot() -> void:
	var g := fresh()
	var ground: float = g.player.pos.y
	tick(g,{"jump":true})
	ok(g.player.pos.y>ground)
	ok(not g.player.onGround)
	tick(g,{},120)
	near(g.player.pos.y,g.zone.height_at(g.player.pos.x,g.player.pos.z),0.00001)
	g.player.pos = Vector3(0,30,0)
	var resumed := RuleGame.new(0,g.to_save())
	ok(not resumed.player.onGround)
	resumed.player.ki = 1
	tick(resumed,{"charge":true,"jump":true})
	ok(resumed.player.vel.y<0)
	ok(not resumed.player.charging)
	resumed.player.pos.x = resumed.zone.size
	tick(resumed)
	ok(resumed.player.pos.x<=resumed.zone.size/2-1)

## Player report 2026-12-31: downhill he was stuck in the jump animation (gravity starts from rest each step, so any slope outran it).
class Hill extends RefCounted:
	var size: float = 1000
	var gravity: float = 1
	var profile: Callable
	func _init(p: Callable) -> void: profile = p
	func height_at(x: float,_z: float) -> float: return profile.call(x)
	func normal_at(x: float,_z: float) -> Vector3: return Vector3(height_at(x-0.6,0)-height_at(x+0.6,0),1.2,0).normalized()
func _walker(zone: RefCounted,at: Vector2,speed: float) -> Dictionary:
	return {"pos":Vector3(at.x,zone.height_at(at.x,at.y),at.y),"vel":Vector3.ZERO,"yaw":0.0,"onGround":true,"health":100,"ki":1000.0,"maxKi":1000,"kiCostScale":1,"runSpeed":speed,"flying":false,"stun":0}
## Steps in the air over `frames` steps.
func _airborne(e: Dictionary,zone: RefCounted,it: Dictionary,frames: int) -> int:
	var movement := RuleMovement.new()
	var air := 0
	for i in frames:
		movement.step(e,it,1.0/60,zone)
		if not e.onGround: air += 1
	return air
## [name, run speed, intents]: walk, base run, fastest run, dash
const ON_FOOT := [["walk",7.0,{"sprint":false}],["run",7.0,{}],["sprint",14.0,{}],["dash",14.0,{"dash":true}]]
func test_downhill_stairs_and_small_ledges_keep_you_on_the_ground() -> void:
	var stairs := func(x: float) -> float: return -0.4*floorf(x/1.2)
	var hills := {"10 degrees":Hill.new(func(x: float) -> float: return -0.176*x),"30 degrees":Hill.new(func(x: float) -> float: return -0.577*x),
		"50 degrees":Hill.new(func(x: float) -> float: return -1.19*x),"stairs":Hill.new(stairs),"ledge":Hill.new(func(x: float) -> float: return -0.5 if x>1.0 else 0.0)}
	for hill: String in hills:
		for m: Array in ON_FOOT:
			var e := _walker(hills[hill],Vector2.ZERO,m[1])
			eq(_airborne(e,hills[hill],{"move_x":1}.merged(m[2]),90),0,"%s, %s: steps in the air" % [hill,m[0]])
			ok(e.pos.x>2.5 and e.pos.y<-0.4,"%s, %s: went down" % [hill,m[0]])
func test_real_terrain_downhill_is_never_airborne() -> void:
	var zone := RuleZone.new("planet_cereal")
	var slopes := 0
	for i in 400:
		var at := Vector2(zone.spawn.x+(i%20-10)*24,zone.spawn.z+(floori(i/20.0)-10)*24)
		var n: Vector3 = zone.normal_at(at.x,at.y)
		if n.y>0.97 or n.y<0.7: continue
		slopes += 1
		var down := Vector2(n.x,n.z).normalized()
		for m: Array in ON_FOOT:
			eq(_airborne(_walker(zone,at,m[1]),zone,{"move_x":down.x,"move_z":down.y}.merged(m[2]),45),0,"%s down from %s" % [m[0],at])
	ok(slopes>=10,"found slopes (%d)" % slopes)
func test_jump_cliff_flight_and_knockback_still_leave_the_ground() -> void:
	var slope := Hill.new(func(x: float) -> float: return -0.577*x)
	var e := _walker(slope,Vector2.ZERO,7.0)
	eq(_airborne(e,slope,{"move_x":1,"jump":true},1),1,"a jump downhill leaves the ground")
	ok(e.vel.y>8,"with its full speed")
	ok(_airborne(e,slope,{"move_x":1},30)==30,"and flies its arc")
	for edge: Array in [["1.6 m roof",func(x: float) -> float: return -1.6 if x>1.0 else 0.0],["60 degree cliff",func(x: float) -> float: return -1.73*maxf(0,x-1.0)]]:
		var cliff := Hill.new(edge[1])
		for m: Array in ON_FOOT:
			ok(_airborne(_walker(cliff,Vector2.ZERO,m[1]),cliff,{"move_x":1}.merged(m[2]),90)>=8,"%s off a %s falls" % [m[0],edge[0]])
	e = _walker(slope,Vector2.ZERO,7.0)
	eq(_airborne(e,slope,{"flight":true,"move_x":1},1)+_airborne(e,slope,{"move_x":1},20),21,"flying low over a slope stays flying")
	e = _walker(slope,Vector2.ZERO,7.0)
	e.stun = 1.0; e.vel.x = 7.0
	ok(_airborne(e,slope,{},10)>0,"a knocked-back fighter is thrown, not glued to the slope")
func test_the_run_animation_returns_on_the_step_he_lands() -> void:
	var slope := Hill.new(func(x: float) -> float: return -0.577*x)
	var e := _walker(slope,Vector2.ZERO,7.0)
	var f := Fighter.create({"race":"Human"})
	var seen: Array = []
	for i in 120:
		_airborne(e,slope,{"move_x":1,"jump":i==10},1)
		f.update(1.0/60,{"speed":absf(e.vel.x),"vy":e.vel.y,"onGround":e.onGround})
		eq(f.anim.state,"ground" if e.onGround else "air","step %d" % i)
		if seen.is_empty() or seen.back()!=f.anim.state: seen.append(f.anim.state)
	eq(seen,["ground","air","ground"],"run, one jump, run")
	f.dispose()
