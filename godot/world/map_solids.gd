extends RefCounted
## Physics for scenery drawn in batches or streamed later. Run once per PropSet
## on both the host and the view, independently of camera range and LOD.
static var _town_cache := {}
static var _lock := Mutex.new()
var _shapes: Array = []
var _decks: Array = []
var props: RefCounted
var zone: RuleZone

func install(world: RuleZone) -> void:
	zone = world
	props = world.props()
	_nature()
	# Identical planet recipes recur when switching rooms. Keep the computed
	# transforms and elevations without retaining any zone, mesh or scene.
	if world.landmarks.any(func(l: Dictionary) -> bool: return l.type == "town"):
		var key := [world.id, hash(str(world.landmarks)), WorldTownKit.has(), WorldSnowKit.has()]
		_lock.lock()
		var cached: Variant = _town_cache.get(key)
		_lock.unlock()
		if cached == null:
			var towns := world.landmarks.filter(func(l: Dictionary) -> bool: return l.type == "town")
			var firs := _forests(towns)
			for i in towns.size():
				_town(towns[i],firs.get(i,[]))
			cached = [_shapes,_decks]
			_lock.lock()
			_town_cache[key] = cached
			_lock.unlock()
		for c: Dictionary in cached[0]:
			props._add(c)
		for deck: Dictionary in cached[1]:
			zone.add_surface(deck)
	props.index_motion()

func _nature() -> void:
	# The baked files contain positions and seeds, never final mesh dimensions.
	var kind := str(zone.biome.get("trees","broadleaf"))
	if WorldNatureKit.has(kind):
		var heights := []
		for i in 3:
			heights.append(WorldNatureKit.mesh(kind + str(i)).get_aabb().end.y)
		for i in props.trees.size():
			var t: Dictionary = props.trees[i]
			props.trunks[i].top = t.y + heights[int(t.get("variant",i)) % 3] * t.scale
	var meshes := WorldProps._rock_meshes()
	if meshes.is_empty():
		return
	for i in props.rocks.size():
		var r: Dictionary = props.rocks[i]
		var m: Dictionary = meshes[int(r.get("variant",0)) % meshes.size()]
		var h: float = (m.mesh.get_aabb().end.y - m.bottom * 0.85) * 2.0 * r.scale / m.size
		var c: Dictionary = props.boulders[i]
		c.top = r.y + h
		if r.scale < 0.6 and h > 0.8:
			props._add(c)

func _base(l: Dictionary) -> float:
	return float(l.base) if l.get("flatten") != null and l.has("base") else zone.height_at(l.x,l.z)

## Each village tests hundreds of candidate trees against the terrain. These
## read-only jobs have independent seeds and fixed slots. Install in map order.
func _forests(towns: Array) -> Dictionary:
	var result := {}
	if not WorldSnowKit.has():
		return result
	var indices: Array[int] = []
	for i in towns.size():
		if towns[i].get("style") == "snowvillage":
			indices.append(i)
	var slots := []
	slots.resize(indices.size())
	var sample := func(j: int) -> void:
		var l: Dictionary = towns[indices[j]]
		slots[j] = WorldSnowKit.fir_placements(zone,l,_base(l))
	if indices.size() > 1 and Thread.is_main_thread():
		var job := WorkerThreadPool.add_group_task(sample,indices.size(),-1,false,"Town fir placement")
		WorkerThreadPool.wait_for_group_task_completion(job)
	else:
		for j in indices.size():
			sample.call(j)
	for j in indices.size():
		result[indices[j]] = slots[j]
	return result

func _town(l: Dictionary, firs: Array) -> void:
	var base := _base(l)
	var origin := Transform3D(Basis(Vector3.UP,l.get("rot",0.0)),Vector3(l.x,base,l.z))
	var lay := RuleTown.layout(l)
	var snow: bool = l.get("style") == "snowvillage"
	var kit := WorldSnowKit.has() if snow else WorldTownKit.has()
	if snow and kit:
		_batch(origin, WorldTown.snow_placements(zone,l,base,lay), "snow_")
		for sector: Array in firs:
			for i in 3:
				for xf: Transform3D in sector[i]:
					_disc(origin * xf, 0.26, [9.0,7.0,12.0][i])
	elif kit:
		_batch(origin, WorldTown.street_placements(zone,l,base,lay,WorldTownKit.culture(zone,l)))
	if l.get("style") == "city":
		var spans := WorldTown.rail_spans(zone,l,base,lay)
		var rail := WorldTown.rail_placements(zone,l,base,spans)
		if not kit:
			rail.erase("train")
		_batch(origin,rail)
	for b: Dictionary in lay.buildings:
		if b.kind in RuleTown.WALK_IN:
			var floor_y := RuleTown.ground(zone,l,b.x,b.z)
			var xf := Transform3D(Basis(Vector3.UP,b.rot),Vector3(b.x,floor_y-base,b.z))
			_room(origin * xf, b, kit)
	for e: Dictionary in lay.extras:
		if e.kind not in ["boat","pier","bonfire","fountain"]:
			continue
		var y := RuleTown.ground(zone,l,e.x,e.z)
		var xf := origin * Transform3D(Basis(Vector3.UP,e.get("rot",0.0)),Vector3(e.x,y-base,e.z))
		match e.kind:
			"fountain":
				_disc(xf,6.5,1.15)
				_disc(xf,0.7,4.9)
				if kit:
					_disc(xf,2.6,3.45,2.9)
			"bonfire": _disc(xf,1.1,1.15)
			"boat":
				xf.origin.y = 0.45
				_box(xf,1.38,3.4,0.6,-0.75)
				_box(xf.translated_local(Vector3(0,0,-1.3)),1.0,1.1,2.2,0.6)
			"pier":
				xf.origin.y = 1.05
				var mid := xf.translated_local(Vector3(0,0,-e.len*0.5))
				var deck := _rect(mid,2.0,e.len*0.5)
				deck.top = 1.05
				_decks.append(deck)

func _batch(origin: Transform3D, placements: Dictionary, prefix := "") -> void:
	for id: String in placements:
		for local: Transform3D in placements[id]:
			var xf := origin * local
			# Local solid cores only. Keep foliage, posts and the air beneath
			# awnings clear. Dimensions are in unscaled model metres.
			match prefix + id:
				"stall":
					_box(xf.translated_local(Vector3(0,0,0.5)),1.5,0.55,1.1)
					_box(xf,1.6,1.25,3.0,2.4)
				"well":
					_disc(xf,1.2,1.0)
					_box(xf,1.38,1.1,3.3,2.45)
				"tree_round":
					_disc(xf,1.04,0.42)
					_disc(xf,0.18,2.9)
				"planter": _disc(xf,1.23,0.65)
				"bench": _box(xf,1,0.35,1.0)
				"hay": _box(xf,0.65,0.76,1.5)
				"barrel": _disc(xf,0.42,0.95)
				"crate": _box(xf,0.47,0.47,0.96)
				"stone_lamp": _disc(xf,0.48,2.3)
				"fence","snow_fence": _box(xf,1.2,0.08,1.08)
				"rubble0","rubble1": _disc(xf,0.58,0.85)
				"snow_rock0","snow_rock1","snow_rock2":
					var r: float = [1.0,1.5,0.7][int(id.right(1))]
					_disc(xf,r,1.28*r)
				"snow_woodpile": _box(xf.translated_local(Vector3(0,0,0.32)),1.15,0.34,1.25)
				"snow_sled": _box(xf,0.8,0.32,0.68)
				"pylon": _disc(xf,0.57,0.1,-10.0)
				"rail","train":
					# Short sections follow the beam's pitch over uneven terrain.
					var beam := id == "rail"
					var length := 10.0 if beam else 21.0
					var n := maxi(1,ceili(absf(xf.basis.z.y)*length/0.3))
					for i in n:
						var part := xf.translated_local(Vector3(0,0,length*((i+0.5)/n-0.5)))
						_box(part,0.92 if beam else 1.32,length*0.5/n,0.58 if beam else 3.0,0.03 if beam else 0.5)

func _room(xf: Transform3D, b: Dictionary, kit: bool) -> void:
	var w := float(b.w)*0.5
	var d := float(b.d)*0.5
	# The ceiling slab belongs to RuleTown. Above the eaves the roof
	# narrows towards the ridge, leaving room to fly past the sides.
	if b.kind == "dome":
		var rise := w * 0.74
		_disc(xf,w*0.72,3.4+rise*0.62,3.8)
		_disc(xf,w*0.4,3.4+rise*0.92,3.4+rise*0.62)
	else:
		var rise := minf(w,d) * 0.75
		_box(xf,w*0.7,d*0.7,b.h+rise*0.53,b.h+0.4)
		_box(xf,w*0.34,d*0.34,b.h+rise*0.88,b.h+rise*0.53)
	# Room anchors follow the fitted walls, while furniture keeps its size.
	if not kit:
		_box(xf.translated_local(Vector3(-w*0.36,0,-d*0.24)),0.7,0.45,0.8)
		_box(xf.translated_local(Vector3(w-1.1,0,1.45-d)),0.6,1,0.6)
		_box(xf.translated_local(Vector3(0.7-w,0,d*0.36)),0.3,0.7,1.8)
	elif b.kind == "cabin":
		_box(xf.translated_local(Vector3(1.6-w,0,1.75-d)),0.7,0.45,0.88)
		_box(xf.translated_local(Vector3(w-1.03,0,1.45-d)),0.65,1.1,0.73)
		_box(xf.translated_local(Vector3(0.55-w,0,d*0.3-0.6)),0.19,0.61,2.0)
		_box(xf.translated_local(Vector3(0,0,0.65-d)),0.93,0.31,2.2)
	elif b.kind == "dome":
		var k := w / 5.5
		_disc(xf.translated_local(Vector3(0,0,-k)),0.82,0.76)
		_box(xf.translated_local(Vector3(-2.6,0,-1.6)*k).rotated_local(Vector3.UP,0.95),0.95,0.55,0.62)
		_box(xf.translated_local(Vector3(2.7,0,-1.5)*k).rotated_local(Vector3.UP,-1.05),0.55,0.25,1.2)
	else:
		var k := (d-0.9)/2.8
		_disc(xf.translated_local(Vector3(-1.5,0,-0.9*k)),0.82,0.76)
		_box(xf.translated_local(Vector3(1.5+0.85*(w-2.4),0,-2.3*k)),0.65,1.05,0.67)
		_box(xf.translated_local(Vector3(0.8-w,0,0.9*k)),0.23,0.75,1.9)

func _disc(xf: Transform3D, r: float, top: float, bottom := -INF) -> void:
	_add({"x":xf.origin.x,"z":xf.origin.z,"radius":r*xf.basis.x.length()},xf,top,bottom)

func _rect(xf: Transform3D, hw: float, hd: float) -> Dictionary:
	hw *= xf.basis.x.length()
	hd *= Vector2(xf.basis.z.x,xf.basis.z.z).length()
	return {"x":xf.origin.x,"z":xf.origin.z,"hw":hw,"hd":hd,"rot":atan2(-xf.basis.x.z,xf.basis.x.x),"radius":Vector2(hw,hd).length()}

func _box(xf: Transform3D, hw: float, hd: float, top: float, bottom := -INF) -> void:
	_add(_rect(xf,hw,hd),xf,top,bottom)

func _add(c: Dictionary, xf: Transform3D, top: float, bottom: float) -> void:
	c.top = xf.origin.y + xf.basis.y.y * top
	if is_finite(bottom):
		c.bottom = xf.origin.y + xf.basis.y.y * bottom
	_shapes.append(c)
