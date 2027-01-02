extends SceneTree
# Time only RuleCollision.resolve. Precompute the same inputs for all runs.
func _initialize() -> void:
	RuleSeason.force = false
	_run.call_deferred()

func _run() -> void:
	var zone := RulePlanet.new("earth")
	var t0 := Time.get_ticks_msec()
	zone.ensure_landmark_collision()
	print("Earth collision setup ms=",Time.get_ticks_msec()-t0)
	for area: String in ["earth_plains", "amber_city"]:
		var points: Array[Vector3] = []
		for i in 90:
			var xy := zone.place_in(area, sin(i * 0.13) * 23.0, cos(i * 0.13) * 23.0)
			points.append(Vector3(xy.x, zone.ground_at(xy.x, xy.z), xy.z))
		for trial in 4:
			var total := 0
			for frame in 180:
				for j in 11:
					var p := points[(frame + j * 8) % points.size()]
					var e := {"pos":p, "vel":Vector3.RIGHT * 7, "onGround":true, "flying":false}
					zone.begin_motion_queries()
					zone.ground_at(p.x, p.z, p.y)
					var start := Time.get_ticks_usec()
					RuleCollision.resolve(e, zone, p - Vector3.RIGHT * (7.0 / 60))
					total += Time.get_ticks_usec() - start
					zone.end_motion_queries()
			if trial > 0:
				print("COLLISION %s trial=%d ms/frame=%.4f (11 actors, 180 frames)" % [area, trial, total / 180000.0])
	quit()
