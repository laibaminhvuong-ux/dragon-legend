extends TestCase

class Lane extends RefCounted:
	var grid: RefCounted
	var landmarks := []
	func _init(shape: Dictionary) -> void:
		grid = RuleZone.PropSet.new(self, {"trees":[],"rocks":[],"bushes":[],"stones":[]})
		grid._add(shape)
		grid.index_motion()
	func props() -> RefCounted:
		return grid
	func height_at(_x: float, _z: float) -> float:
		return 0.0

func _move(zone: RefCounted, start: Vector3, step: Vector3, ticks: int, fly := true) -> Vector3:
	var e := {"pos":start,"vel":step*60,"onGround":not fly,"flying":fly}
	for i in ticks:
		var prev: Vector3 = e.pos
		e.pos += step
		RuleCollision.resolve(e,zone,prev)
	return e.pos

func test_walk_run_dash_and_boost_stop_on_the_near_side_of_a_rotated_fence() -> void:
	var wall := Lane.new({"x":0,"z":0,"radius":1.21,"rot":0.67,"hw":1.2,"hd":0.08,"top":1.08})
	var axis := Vector3(sin(0.67),0,cos(0.67))
	for speed: float in [2.3,14.0,30.0,44.2,180.0]:
		var hit := _move(wall,axis*0.45,-axis*speed/60,30,speed>30)
		near(hit.dot(axis),0.43,0.001,"stopped before fence at %.1f m/s" % speed)
	var over := _move(wall,axis*0.45+Vector3.UP*1.1,-axis,2)
	ok(over.dot(axis)<-1.5,"can fly over the fence")

func test_flight_hits_the_top_bottom_and_side_but_ground_passes_under() -> void:
	var beam := Lane.new({"x":0,"z":0,"radius":2,"bottom":5.0,"top":5.5})
	var start := Vector3(-4,0,0)
	near(_move(beam,start,Vector3.RIGHT,8,false).x,4.0,0.001,"underpass")
	near(_move(beam,start+Vector3.UP*5,Vector3.RIGHT,8).x,-2.35,0.001,"beam")
	near(_move(beam,Vector3.ZERO,Vector3.UP*8,1).y,3.3,0.001,"underside")
	near(_move(beam,Vector3.UP*9,Vector3.DOWN*8,1).y,5.501,0.001,"top")

func test_circle_centre_has_a_valid_push_direction() -> void:
	var post := Lane.new({"x":0,"z":0,"radius":0.5,"top":2})
	near(_move(post,Vector3.ZERO,Vector3.ZERO,1).length(),0.85,0.001,"escaped exact centre")
