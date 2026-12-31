extends TestCase
# Travel on the same planet jumps the camera across the map: the ground there gets its detail before the far chunks.

func test_the_ground_under_you_is_rebuilt_first() -> void:
	var zone := RuleZone.new("htc")
	var s := TerrainStream.create(zone, WorldTerrain.grid_for(zone, "low"))
	s.update_around(Vector3.ZERO, true)
	var corner := Vector3(s.grid.half - 20.0, 0, s.grid.half - 20.0)   # last in map order
	s.update_around(corner)
	ok(s._jobs.has(s.chunk_of(corner)), "the chunk under the viewer is among the first jobs")
	ok(s._jobs.size() <= TerrainStream.MAX_JOBS, "no more jobs than allowed at once")
	s._exit_tree()   # waits for the workers
	s.free()
