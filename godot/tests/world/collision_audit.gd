extends SceneTree
## Standalone census. Sample solids in rendered world space on every seamless map.
## Isolate RuleCollision's prop response so a hill or step cannot mask a missing wall.
class Lane extends RefCounted:
	var grid: RefCounted
	var floor_y: float
	func height_at(_x: float, _z: float) -> float:
		return floor_y
	func props() -> RefCounted:
		return grid

var lane := Lane.new()
var counts := {}
var mode_misses := [0,0,0,0]
var doors := 0
var blocked_doors := 0
var examples := {}
var map: String

func _initialize() -> void:
	RuleSeason.force = true
	_run.call_deferred()

func _run() -> void:
	var seen := {}
	var zones := 0
	var blocked_points := 0
	var points := 0
	for id: String in RuleTables.table("zones"):
		zones += 1
		map = RulePlanet.planet_of(id)
		if map == "":
			map = id
		if seen.has(map):
			continue
		seen[map] = true
		var zone := RulePlanet.open(id)
		zone.ensure_landmark_collision()
		lane.grid = zone.props()
		print("MAP ", map, " ", zone.region_ids())
		for l: Dictionary in zone.landmarks:
			if l.type == "town":
				_town(zone, l)
			elif WorldLandmarks.has_builder(l.type):
				_landmark(zone, l)
		_nature(zone)
		for pt: Dictionary in LandmarkCollision.protected_points(zone):
			points += 1
			var p: Vector3 = pt.p
			if is_nan(p.y):
				p.y = zone.ground_at(p.x, p.z)
			for c: Dictionary in lane.grid.near(p.x, p.z, 0.35,p.y):
				if p.y <= c.top and p.y + 1.7 > c.get("bottom",-INF) and LandmarkCollision.depth(c,p.x,p.z) + 0.35 > pt.slack:
					blocked_points += 1
					print("POINT ", map, " ", pt.kind, " ", p, " ", c)
					break
	var keys := counts.keys()
	keys.sort()
	var gaps := 0
	var checked := 0
	for key: String in keys:
		var v: Vector2i = counts[key]
		gaps += v.x
		checked += v.y
		print("GAPS %s %d/%d %s" % [key, v.x, v.y, examples.get(key,"")])
	print("TOTAL maps=%d zones=%d gaps=%d/%d blocked=%d/%d" % [seen.size(), zones, gaps, checked, blocked_points, points])
	print("DOORS %d/%d blocked. Misses at walk, run, dash, boost speeds %s" % [blocked_doors,doors,mode_misses])
	quit(int(gaps != 0 or blocked_points != 0 or blocked_doors != 0 or mode_misses.max() > 0))

func _probe(key: String, p: Vector3) -> bool:
	p.x += 0.023
	# Same target at four step lengths. A point high in the air is
	# reachable in flight only, regardless of the horizontal speed.
	lane.floor_y = p.y
	var missed := 0
	for i in 4:
		var speed: float = [2.3,14.0,30.0,44.2][i]
		var e := {"pos":p, "vel":Vector3.RIGHT*speed, "flying":i==3, "onGround":i!=3}
		RuleCollision.resolve(e,lane,p - Vector3.RIGHT * (speed/60.0))
		if (e.pos as Vector3).distance_to(p) < 0.001:
			mode_misses[i] += 1
			if i == 0:
				missed = 1
	counts[key] = counts.get(key, Vector2i.ZERO) + Vector2i(missed,1)
	if missed and not examples.has(key):
		examples[key] = map + " " + str(p)
	return missed != 0

func _nature(zone: RuleZone) -> void:
	var kind := str(zone.biome.get("trees", "broadleaf"))
	for t: Dictionary in lane.grid.trees:
		_probe("tree/" + kind, Vector3(t.x, t.y + 0.2, t.z))
		if kind == "giant":
			_probe("giant/upper", Vector3(t.x, t.y + 17.0 * t.scale, t.z))
	var meshes := WorldProps._rock_meshes()
	for r: Dictionary in lane.grid.rocks:
		var m: Dictionary = meshes[int(r.variant) % meshes.size()]
		var h: float = (m.mesh.get_aabb().end.y - m.bottom * 0.85) * 2.0 * r.scale / m.size
		if h > 0.8:
			_probe("rock/base", Vector3(r.x,r.y + 0.2,r.z))
			_probe("rock/upper", Vector3(r.x,r.y + h * 0.8,r.z))

func _landmark(zone: RuleZone, l: Dictionary) -> void:
	var g := WorldLandmarks.build_one(zone, l)
	for piece: Dictionary in LandmarkCollision.pieces_of(g):
		if piece.skip or piece.aabb == null or LandmarkCollision._decor(piece.mat, g.get_meta("no_collision_mats",[])):
			continue
		var xf: Transform3D = g.transform * piece.xf
		var a: AABB = piece.aabb
		var size := a.size * xf.basis.get_scale().abs()
		if size.y < 1.5 or minf(size.x,size.z) < 0.45 or absf(xf.basis.y.normalized().y) < 0.985:
			continue
		var p := xf * a.get_center()
		if zone.surface_top(p.x,p.z) >= p.y or p.y < zone.height_at(p.x,p.z):
			continue
		if _probe("landmark/" + str(l.type), p):
			print("MISS ",l.type," local=",g.transform.affine_inverse()*p," size=",size," round=",piece.round," base=",g.position.y)
	g.free()

func _town(zone: RuleZone, l: Dictionary) -> void:
	var g := Node3D.new()
	var y := float(l.base) if l.get("flatten") != null and l.has("base") else zone.height_at(l.x,l.z)
	g.position = Vector3(l.x,y,l.z)
	g.rotation.y = float(l.get("rot",0))
	g.set_meta("audit",[])
	WorldTown.build(g,zone,l)
	for row: Array in g.get_meta("audit"):
		var id: String = row[0]
		if id in ["lamp","post_lamp","pod_lamp","snow_lamp","snow_sign","cabbage","wheat","furrow","scarecrow"] or id.begins_with("snow_mound") or id.begins_with("crop"):
			continue
		var offset := Vector3(0,0.23,0)
		match id:
			"pylon": offset.y = -7.0
			"train": offset.y = 1.2
			"pier": offset.y = 0.0
			"stall": offset.z = 0.65
		for xf: Transform3D in row[1]:
			var p: Vector3 = g.transform * xf * offset
			if id == "pier":
				var deck := zone.surface_top(p.x,p.z)
				counts["kit/pier"] = counts.get("kit/pier",Vector2i.ZERO) + Vector2i(int(absf(deck - 1.05) > 0.01),1)
			elif zone.surface_top(p.x,p.z) < p.y:
				_probe("kit/" + id,p)
	var lay := RuleTown.layout(l)
	for e: Dictionary in lay.extras:
		if e.kind in ["boat","bonfire","fountain"]:
			var h := 0.55 if e.kind == "boat" else RuleTown.ground(zone,l,e.x,e.z) + 0.4
			_probe("town/" + str(e.kind),g.transform * Vector3(e.x,h-y,e.z))
	for b: Dictionary in lay.buildings:
		var h := RuleTown.ground(zone,l,b.x,b.z)
		var xf := g.transform * Transform3D(Basis(Vector3.UP,b.rot),Vector3(b.x,h-y,b.z))
		var depth := float(b.w if b.kind == "dome" else b.d) * 0.5
		var walk_in: bool = b.kind in RuleTown.WALK_IN
		_probe("building/" + str(b.kind),xf * Vector3(0,0.4,-depth + 0.15 if walk_in else 0))
		if walk_in:
			doors += 1
			for dist: float in [-0.6,0,0.6]:
				var p := xf * Vector3(0,0.12,depth+dist)
				if _obstructed(p):
					print("DOOR ",map," ",b.kind," ",p)
					blocked_doors += 1
					break
			_probe("roof/" + str(b.kind),xf * Vector3(0,3.6 if b.kind=="dome" else b.h + 0.2,0))
			var w := float(b.w)*0.5
			var spots: Array
			if b.kind == "cabin":
				spots = [Vector2(-w+1.6,-depth+1.75), Vector2(w-1.03,-depth+1.45),Vector2(-w+0.55,depth*0.3-0.6),Vector2(0,-depth+0.7)]
			elif b.kind == "house":
				spots = [Vector2(-1.5,-0.9), Vector2(w-1.2,1.4-depth),Vector2(0.8-w,0.9)]
			else:
				spots = [Vector2(0,-1),Vector2(-2.6,-1.6)*w/5.5,Vector2(2.7,-1.5)*w/5.5]
			for i in spots.size():
				_probe("room/" + ["table","bed","shelf","hearth"][i],xf * Vector3(spots[i].x,0.4,spots[i].y))
	g.free()


func _obstructed(p: Vector3) -> bool:
	for c: Dictionary in lane.grid.near(p.x,p.z,0.35,p.y):
		if p.y <= c.top and p.y+RuleCollision.HEIGHT > c.get("bottom",-INF) and RuleZone._overlaps(c,p.x,p.z,0.35):
			return true
	return false
