class_name Burst
extends RefCounted
# One-shot accents used all over the game (transformations, cutscenes, the rocket boost, giants' footfalls), drawn by
# FxPool: nothing is created here. A colour with alpha < 1 means dust. `flat`: a shockwave running out over the ground.

static func spawn(parent: Node, pos: Vector3, color: Color, size := 1.0, flat_ring := false) -> void:
	var pool := FxPool.of(parent)
	if pool == null: return
	if parent is Node3D:
		pos = (parent as Node3D).global_transform * pos
		size *= (parent as Node3D).global_transform.basis.get_scale().y
	if color.a < 1.0:
		pool.dust_ring(pos, size * 0.7, size * 0.55, 8)
	elif flat_ring:
		pool.ring(pos + Vector3.UP * 0.06, Vector3.UP, size * 0.8, size * 4.4, 0.45, color)
		pool.dust_ring(pos, size * 0.9, size * 0.7, 8, 0.03)
	elif size < 1.0:   # a puff of light left behind (boost trail)
		pool.sprite(FxPool.WISP, 8, pos, FxPool.around() * 0.6, size * 1.1, size * 0.5, 0.4, color, 1.0, FxPool.Mode.FACE, randf() * TAU)
		pool.sprite(FxPool.RING, 8, pos, FxPool.around(), size * 0.6, size * 1.6, 0.3, color, 1.0, FxPool.Mode.PLANE)
	else:
		pool.star(pos, size * 1.3, 0.2, color)
		pool.ring(pos, FxPool.around(), size * 0.5, size * 2.6, 0.38, color)
		pool.streaks(pos, 10, 5.0 + size * 2.5, 0.5 + size * 0.3, 0.3, color)
		pool.light(pos, color, 2.5, 3.0 + size * 2.0, 0.3)
