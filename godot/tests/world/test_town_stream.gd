extends TestCase
# Joining a town worker must keep renderer requests alive, including when leaving a map mid-build.
# A tiny mesh builder isolates the streaming lifecycle from the full town/landmark asset set.

class MeshStream extends TownStream:
	var started := Semaphore.new()
	var proceed := Semaphore.new()
	var mesh_read := false
	var result_ref: WeakRef

	func _make(_i: int) -> Node3D:
		started.post()
		proceed.wait()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
		var arrays := mesh.surface_get_arrays(0)
		mesh_read = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0
		var town := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		town.add_child(mi)
		result_ref = weakref(town)
		return town

func _start() -> MeshStream:
	var stream := MeshStream.new()
	stream.towns = [{"x": 0.0, "z": 0.0, "radius": 120.0}]
	# Prime away from town, then approach through the asynchronous loading band.
	stream.update_around(Vector3(3000, 0, 3000))
	stream.update_around(Vector3(450, 0, 0))
	stream._process(0.0)
	stream.started.wait()
	return stream

func test_flush_collects_a_mesh_build_and_reuses_the_stream() -> void:
	var stream := _start()
	ok(stream._job >= 0, "worker is running before flush")
	stream.proceed.post()
	stream.flush()
	ok(stream.mesh_read, "worker read its mesh arrays")
	eq(stream.built_count(), 1, "flush attaches the town")
	eq(stream._job, -1, "completed task collected")
	eq(stream._job_index, -1, "completed town index cleared")
	eq(stream._job_result, null, "worker result transferred to the tree")
	stream.flush()
	eq(stream.built_count(), 1, "flushing again does not attach twice")
	stream.free()

func test_walking_away_discards_an_in_flight_town() -> void:
	var stream := _start()
	stream.update_around(Vector3(3000, 0, 3000))
	stream.proceed.post()
	stream.flush()
	ok(stream.mesh_read, "out-of-range worker still finishes safely")
	eq(stream.built_count(), 0, "finished town is not attached after moving away")
	eq(stream.result_ref.get_ref(), null, "unwanted town is freed")
	eq(stream._job, -1, "discarded task collected")
	stream.free()

func test_teardown_finishes_and_frees_a_mesh_build() -> void:
	var stream := _start()
	stream.proceed.post()
	# run_all initializes before the live tree: invoke the same exit callback map removal uses.
	stream._exit_tree()
	ok(stream.mesh_read, "teardown allows the renderer-dependent worker to finish")
	eq(stream.result_ref.get_ref(), null, "teardown frees the detached result")
	eq(stream._job_result, null, "teardown clears the result")
	eq(stream._job, -1, "teardown collects its task")
	eq(stream._job_index, -1, "teardown clears the in-flight town index")
	stream._exit_tree()
	stream.free()

func test_process_does_not_wait_on_an_unfinished_build() -> void:
	var stream := _start()
	stream._process(0.0)
	eq(stream.built_count(), 0, "normal frames leave the worker running")
	ok(stream._job >= 0, "normal frames do not join an unfinished task")
	stream.proceed.post()
	stream.flush()
	eq(stream.built_count(), 1, "worker remains collectable after polling")
	stream.free()

## A worker's first load() hangs while the main thread waits for it (flush, leaving a map): the stream loads everything up front.
func test_models_and_shaders_load_before_the_worker_needs_them() -> void:
	WorldTownKit._meshes = {}; WorldTownKit._mats = {}
	TownStream.create(null, []).free()
	ok(not WorldTownKit._meshes.is_empty(), "models are loaded with the stream")
	ok(WorldTownKit._mats.keys().any(func(k: String) -> bool: return k.begins_with("road")), "street shader is loaded with the stream")
