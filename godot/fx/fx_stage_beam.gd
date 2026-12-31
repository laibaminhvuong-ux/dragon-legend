class_name FxStageBeam
extends SkillEffect
# A held beam for staged scenes: from a fighter's hands to a point. Where two of them meet, the contact ball strains to
# and fro between the fighters and throws sparks (both beams work out the same point from the clock).

func begin(color: Color, radius := 0.26) -> void:
	tint = FxPool.vivid(color); accent = Color.WHITE; orb_radius = radius; segment_count = 24
	add_beam(1.0, radius, 0.0, tint)
	muzzle = add_orb(radius * 2.4, 0.0, tint)
	orb = add_orb(radius * 3.0, 0.0, tint)

## Call every frame. contact: the head has met the other beam (or the target) and pushes against it.
func hold(from: Vector3, to: Vector3, clock: float, left: float, contact: bool, dt: float) -> void:
	age += dt
	var axis := (to - from).normalized() if from.distance_to(to) > 0.06 else Vector3.UP
	var push := axis if axis.x + axis.z * 0.1 > 0.0 else -axis   # the same way for both beams
	if contact: to += push * (sin(clock * 5.1) * 0.22 + sin(clock * 13.0) * 0.1)
	position = from
	quaternion = Quaternion(Vector3.UP, axis) if axis.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	beam_length = maxf(0.05, from.distance_to(to))
	var body := smoothstep(0.0, 0.08, age) * smoothstep(0.0, 0.18, left)
	for i in beams.size():
		beams[i].set_instance_shader_parameter("dims", Vector4(beam_length, orb_radius, 0.0, 3.0))
		beams[i].custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, beam_length + 1.0, 4))
		beams[i].set_instance_shader_parameter("body", body)
	muzzle.scale = Vector3.ONE * orb_radius * 2.5 * maxf(0.02, body)
	orb.position.y = beam_length
	orb.scale = Vector3.ONE * maxf(0.02, body) * orb_radius * (3.0 if not contact else 5.2 + 0.7 * sin(floor(clock * 14.0) * 2.3))
	for part in parts: part.set_instance_shader_parameter("time", age)
	_tick -= dt
	if not contact or _tick > 0.0: return
	_tick = 0.06
	var pool := FxPool.of(self)
	if pool == null: return
	var at := global_transform * orb.position
	pool.streaks(at, 5, 11.0, 0.9, 0.25, tint)
	pool.sprite(FxPool.BOLT + randi() % 4, 1, at, Vector3.ZERO, 1.7, 2.3, 0.09, tint.lightened(0.5), 1.0, FxPool.Mode.FACE, randf() * TAU)
	pool.light(at, tint, 3.0, 9.0, 0.16)
	if randf() < 0.3: pool.ring(at, axis, 0.6, 3.6, 0.3, tint.lightened(0.4))
