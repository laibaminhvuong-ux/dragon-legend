class_name RuleCollision
extends RefCounted
const RADIUS := 0.35
const HEIGHT := 1.7

static func resolve(entity: Dictionary,zone: RefCounted,previous: Vector3) -> void:
	if not entity.flying and entity.onGround:
		var rise: float = zone.height_at(entity.pos.x,entity.pos.z)-previous.y
		if rise>0.05 and zone.normal_at(entity.pos.x,entity.pos.z).y<0.62:
			entity.pos.x = previous.x
			entity.pos.z = previous.z
			entity.pos.y = maxf(previous.y,zone.height_at(previous.x,previous.z))
			entity.vel.x = 0.0
			entity.vel.z = 0.0
	# structures (footings, floors, platforms) step up at most a stair's height; a taller ledge blocks like a wall,
	# unless you are above it (jumping, flying)
	if zone.has_method("ground_at"):
		var top: float = zone.ground_at(entity.pos.x,entity.pos.z)
		if top-previous.y>0.6 and top-zone.height_at(entity.pos.x,entity.pos.z)>0.3 and not (zone.has_method("surface_top") and zone.surface_top(entity.pos.x,entity.pos.z,previous.y)>=top-0.001):
			entity.pos.x = previous.x
			entity.pos.z = previous.z
			entity.vel.x = 0.0
			entity.vel.z = 0.0
	if zone.has_method("ceiling") and entity.pos.y>zone.ceiling():   # interiors: no flying through the roof
		entity.pos.y = zone.ceiling()
		entity.vel.y = minf(0.0,entity.vel.y)
	# A boost can cross the mid-plane of a thin wall in one tick. Take short steps
	# and keep the push from each, including sliding along rotated faces.
	var target: Vector3 = entity.pos
	var delta := target - previous
	var props: RefCounted = zone.props()
	if delta.length_squared() <= RADIUS * RADIUS:
		_push(entity, props, previous)
		return
	var steps := ceili(delta.length() / RADIUS)
	var correction := Vector3.ZERO
	var last := previous
	for i in range(1, steps + 1):
		var at := target if i == steps else previous.lerp(target, float(i) / steps)
		entity.pos = at + correction
		_push(entity, props, last)
		last = entity.pos
		correction = last - at

static func _push(entity: Dictionary, props: RefCounted, previous: Vector3) -> void:
	for c: Dictionary in props.near(entity.pos.x,entity.pos.z,RADIUS,entity.pos.y):
		if entity.pos.y > c.top:
			continue
		# A roof/beam only occupies its own height interval. Catch vertical
		# crossings on its underside or top instead of shoving a flyer sideways.
		if c.has("bottom"):
			var ceiling: float = c.bottom - HEIGHT
			if entity.pos.y <= ceiling:
				continue
			if previous.y <= ceiling or previous.y > c.top:
				if not RuleZone._overlaps(c,entity.pos.x,entity.pos.z,RADIUS):
					continue
				entity.pos.y = ceiling if previous.y <= ceiling else c.top + 0.001
				entity.vel.y = 0.0
				continue
		if c.has("hw"):
			_box(entity,c)
			continue
		var dx: float = entity.pos.x-c.x
		var dz: float = entity.pos.z-c.z
		var distance := sqrt(dx*dx+dz*dz)
		var minimum: float = c.radius+RADIUS
		if distance>=minimum:
			continue
		var nx := dx/distance if distance > 0 else 1.0
		var nz := dz/distance if distance > 0 else 0.0
		entity.pos.x = c.x+nx*minimum
		entity.pos.z = c.z+nz*minimum
		var inward: float = entity.vel.x*nx+entity.vel.z*nz
		if inward<0:
			entity.vel.x -= inward*nx
			entity.vel.z -= inward*nz

## Pushes an entity (radius 0.35) out of an oriented box {x, z, rot, hw, hd} along the shallowest side.
static func _box(entity: Dictionary,c: Dictionary) -> void:
	var r: float = c.rot
	var cs := cos(r); var sn := sin(r)
	var dx: float = entity.pos.x-c.x
	var dz: float = entity.pos.z-c.z
	var lx := dx*cs-dz*sn
	var lz := dx*sn+dz*cs
	var ex: float = float(c.hw)+RADIUS
	var ez: float = float(c.hd)+RADIUS
	if absf(lx)>=ex or absf(lz)>=ez:
		return
	var px := ex-absf(lx)
	var pz := ez-absf(lz)
	var nl := Vector2(signf(lx) if lx!=0.0 else 1.0,0.0) if px<pz else Vector2(0.0,signf(lz) if lz!=0.0 else 1.0)
	if px<pz: lx = nl.x*ex
	else: lz = nl.y*ez
	# back to world: (lx, lz) -> world offset (inverse of the rotation above)
	entity.pos.x = c.x+lx*cs+lz*sn
	entity.pos.z = c.z-lx*sn+lz*cs
	var n := Vector2(nl.x*cs+nl.y*sn,-nl.x*sn+nl.y*cs)
	var inward: float = entity.vel.x*n.x+entity.vel.z*n.y
	if inward<0:
		entity.vel.x -= inward*n.x
		entity.vel.z -= inward*n.y
