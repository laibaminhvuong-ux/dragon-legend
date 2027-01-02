class_name RuleTown
extends RefCounted
# The layout of an open-world town (landmark type "town"), the same every time from its seed: roads and buildings
# in town-local metres (centre 0,0, +z north). The rules use it for collision, the view draws it (world/town.gd).
# Styles: city (domes and towers round a plaza), village (farm houses, fields, a windmill), snowvillage (log
# cabins), harbor (houses on the island, piers and a lighthouse).

const NoiseRules = preload("res://rules/noise.gd")
static var _cache: Dictionary = {}

## {"roads": [{"x1","z1","x2","z2","w"}], "buildings": [{"kind","x","z","w","d","h","rot","color"}], "extras": [...]}
static func layout(l: Dictionary) -> Dictionary:
	var key := "%s:%s:%s" % [l.get("style", "village"), l.get("seed", 1), l.get("radius", 120)]
	if _cache.has(key):
		return _cache[key]
	var r := NoiseRules.Random32.new(int(l.get("seed", 1)) * 7919 + 13)
	var radius := float(l.get("radius", 120))
	var out := {"roads": [], "buildings": [], "extras": []}
	match str(l.get("style", "village")):
		"city": _city(out, r, radius)
		"harbor": _harbor(out, r, radius)
		"domevillage": _domes(out, r, radius)
		"ruins": _ruins(out, r, radius)
		"garden": _garden(out, r, radius)
		_: _village(out, r, radius, str(l.get("style", "village")))
	_cache[key] = out
	return out

## Circles the rules use for collision: one per building (the smaller side), tall as the building.
static func colliders(l: Dictionary) -> Array:
	var out: Array = []
	var s := float(l.get("scale", 1.0))
	for b: Dictionary in layout(l).buildings:
		var c := cos(float(l.get("rot", 0.0))); var sn := sin(float(l.get("rot", 0.0)))
		var bx := float(b.x) * s; var bz := float(b.z) * s
		out.append({"x": float(l.x) + bx * c + bz * sn, "z": float(l.z) - bx * sn + bz * c,
			"radius": minf(float(b.w), float(b.d)) * 0.5 * s, "height": float(b.h) * s})
	return out

static func _on_road(out: Dictionary, x: float, z: float, margin: float) -> bool:
	for rd: Dictionary in out.roads:
		var a := Vector2(rd.x1, rd.z1); var b := Vector2(rd.x2, rd.z2)
		var p := Vector2(x, z)
		var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
		if p.distance_to(a.lerp(b, t)) < float(rd.w) * 0.5 + margin:
			return true
	return false

## Adds a crop field unless it would lie across a street (left out, not moved: the random draws and all else stay the same).
static func _add_field(out: Dictionary, f: Dictionary) -> void:
	for rd: Dictionary in out.roads:   # in the field's own frame: does the street's centre line cross the field, grown by half the street?
		var m := float(rd.w) * 0.5 + 0.5
		var a := Vector2(float(rd.x1) - float(f.x), float(rd.z1) - float(f.z)).rotated(float(f.rot))
		var b := Vector2(float(rd.x2) - float(f.x), float(rd.z2) - float(f.z)).rotated(float(f.rot))
		var box := AABB(Vector3(-float(f.w) * 0.5 - m, -1.0, -float(f.d) * 0.5 - m), Vector3(float(f.w) + m * 2.0, 2.0, float(f.d) + m * 2.0))
		if box.intersects_segment(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y)) != null:
			return
	out.extras.append(f)

static func _free(out: Dictionary, x: float, z: float, size: float, spacing: float) -> bool:
	for b: Dictionary in out.buildings:
		if Vector2(x - float(b.x), z - float(b.z)).length() < (maxf(float(b.w), float(b.d)) + size) * 0.5 + spacing:
			return false
	return true

static func _city(out: Dictionary, r: NoiseRules.Random32, radius: float) -> void:
	var ring := radius * 0.55
	out.roads.append({"x1": 0.0, "z1": -radius, "x2": 0.0, "z2": radius, "w": 12.0})
	out.roads.append({"x1": -radius, "z1": 0.0, "x2": radius, "z2": 0.0, "w": 12.0})
	for i in 16:   # the ring road as straight pieces
		var a0 := float(i) / 16.0 * TAU; var a1 := float(i + 1) / 16.0 * TAU
		out.roads.append({"x1": cos(a0) * ring, "z1": sin(a0) * ring, "x2": cos(a1) * ring, "z2": sin(a1) * ring, "w": 9.0})
	out.extras.append({"kind": "plaza", "x": 0.0, "z": 0.0, "r": 26.0})
	out.extras.append({"kind": "fountain", "x": 0.0, "z": 0.0})
	var palette := [0xf4efe4, 0xf2e3b8, 0xe8f0f4, 0xf6d9c8, 0xdce8d4, 0xf0f0f0]
	var cell := 24.0
	var n := int(radius / cell)
	for gz in range(-n, n + 1):
		for gx in range(-n, n + 1):
			var x := gx * cell + (r.next_float() - 0.5) * 6.0
			var z := gz * cell + (r.next_float() - 0.5) * 6.0
			var d := Vector2(x, z).length()
			if d > radius * 0.93 or d < 34.0:
				continue
			var near := 1.0 - d / radius
			var kind := "tower" if near > 0.62 and r.next_float() < 0.7 else ("office" if near > 0.35 and r.next_float() < 0.6 else "dome")
			var w := 0.0; var h := 0.0
			match kind:
				"tower": w = 10.0 + r.next_float() * 6.0; h = 32.0 + r.next_float() * 34.0
				"office": w = 12.0 + r.next_float() * 6.0; h = 12.0 + r.next_float() * 14.0
				_: w = 9.0 + r.next_float() * 5.0; h = 6.0 + r.next_float() * 3.0
			if _on_road(out, x, z, w * 0.5 + 2.0) or not _free(out, x, z, w, 4.0):
				continue
			out.buildings.append({"kind": kind, "x": x, "z": z, "w": w, "d": w, "h": h, "rot": r.next_float() * TAU,
				"color": palette[floori(r.next_float() * palette.size())]})
	for i in 40:   # street lamps along the main roads
		var t := (float(i % 20) / 20.0) * 2.0 - 1.0
		var along := t * radius * 0.9
		if absf(along) < 30.0:
			continue
		out.extras.append({"kind": "lamp", "x": along if i < 20 else 8.0, "z": 8.0 if i < 20 else along})

static func _village(out: Dictionary, r: NoiseRules.Random32, radius: float, style: String) -> void:
	out.roads.append({"x1": 0.0, "z1": -radius, "x2": 0.0, "z2": radius * 0.8, "w": 6.0})
	out.roads.append({"x1": -radius * 0.8, "z1": 10.0, "x2": radius * 0.8, "z2": -10.0, "w": 5.0})
	var snow := style == "snowvillage"
	var palette := [0x9a6a44, 0x8a5a3a, 0x7a4e30] if snow else [0xf2e6c8, 0xe9d3a6, 0xf6f0e0, 0xdcc9a0]
	for attempt in 400:
		if out.buildings.size() >= (14 if snow else 18):
			break
		var a := r.next_float() * TAU
		var d := 16.0 + r.next_float() * radius * 0.78
		var x := cos(a) * d; var z := sin(a) * d
		var w := 7.0 + r.next_float() * 4.0
		if _on_road(out, x, z, w * 0.5 + 2.0) or not _free(out, x, z, w, 6.0):
			continue
		out.buildings.append({"kind": "cabin" if snow else "house", "x": x, "z": z, "w": w, "d": w * (0.7 + r.next_float() * 0.3),
			"h": 3.2 + r.next_float() * 1.2, "rot": r.next_float() * TAU, "color": palette[floori(r.next_float() * palette.size())]})
	if not snow:
		for i in 5:
			var a := r.next_float() * TAU
			var d := radius * (0.55 + r.next_float() * 0.35)
			_add_field(out, {"kind": "field", "x": cos(a) * d, "z": sin(a) * d, "w": 18.0 + r.next_float() * 14.0, "d": 12.0 + r.next_float() * 10.0, "rot": r.next_float() * PI})
		for attempt in 50:
			var a := r.next_float() * TAU
			var x := cos(a) * radius * 0.6; var z := sin(a) * radius * 0.6
			if not _on_road(out, x, z, 8.0) and _free(out, x, z, 8.0, 6.0):
				out.buildings.append({"kind": "windmill", "x": x, "z": z, "w": 6.0, "d": 6.0, "h": 14.0, "rot": 0.0, "color": 0xf2ead8})
				break
	else:
		out.extras.append({"kind": "bonfire", "x": 10.0, "z": 14.0})

static func _harbor(out: Dictionary, r: NoiseRules.Random32, radius: float) -> void:
	var cz := 30.0   # the island's centre (see the harbour's terrain recipe)
	out.roads.append({"x1": 0.0, "z1": -40.0, "x2": 0.0, "z2": cz + 70.0, "w": 6.0})
	var palette := [0xf4f0e6, 0xd8e8f2, 0xf2d6c4, 0xe6f0d8, 0xf6e6b0]
	for attempt in 400:
		if out.buildings.size() >= 16:
			break
		var a := r.next_float() * TAU
		var d := 14.0 + r.next_float() * 78.0
		var x := cos(a) * d; var z := cz + sin(a) * d
		var w := 7.0 + r.next_float() * 4.0
		if _on_road(out, x, z, w * 0.5 + 2.0) or not _free(out, x, z, w, 5.0):
			continue
		out.buildings.append({"kind": "house", "x": x, "z": z, "w": w, "d": w * 0.8, "h": 3.4 + r.next_float() * 1.6,
			"rot": r.next_float() * TAU, "color": palette[floori(r.next_float() * palette.size())]})
	out.buildings.append({"kind": "lighthouse", "x": 92.0, "z": cz + 60.0, "w": 6.0, "d": 6.0, "h": 22.0, "rot": 0.0, "color": 0xf4f4f4})
	for i in 3:   # piers into the sea on the south side, with a boat at each
		var x := -50.0 + i * 50.0
		out.extras.append({"kind": "pier", "x": x, "z": cz - 118.0, "len": 34.0})
		out.extras.append({"kind": "boat", "x": x + 6.0, "z": cz - 140.0, "rot": r.next_float() * 0.6})

## Round white houses round a green, with paths (Nameck, Yardran, Grain markets).
static func _domes(out: Dictionary, r: NoiseRules.Random32, radius: float) -> void:
	out.roads.append({"x1": 0.0, "z1": -radius, "x2": 0.0, "z2": radius * 0.7, "w": 5.0})
	out.extras.append({"kind": "plaza", "x": 0.0, "z": 0.0, "r": 14.0})
	var palette := [0xf4f1e6, 0xeef4ea, 0xf2ecdc]
	for attempt in 400:
		if out.buildings.size() >= 14:
			break
		var a: float = r.next_float() * TAU
		var d: float = 22.0 + r.next_float() * radius * 0.7
		var x: float = cos(a) * d
		var z: float = sin(a) * d
		var w: float = 8.0 + r.next_float() * 5.0
		if _on_road(out, x, z, w * 0.5 + 2.0) or not _free(out, x, z, w, 6.0):
			continue
		out.buildings.append({"kind": "dome", "x": x, "z": z, "w": w, "d": w, "h": 6.0 + r.next_float() * 2.0, "rot": r.next_float() * TAU,
			"color": palette[floori(r.next_float() * palette.size())]})

## A wrecked city district: broken towers and blocks, rubble, no roads left.
static func _ruins(out: Dictionary, r: NoiseRules.Random32, radius: float) -> void:
	out.roads.append({"x1": 0.0, "z1": -radius, "x2": 0.0, "z2": radius, "w": 10.0})
	for attempt in 600:
		if out.buildings.size() >= 26:
			break
		var a: float = r.next_float() * TAU
		var d: float = 18.0 + r.next_float() * radius * 0.85
		var x: float = cos(a) * d
		var z: float = sin(a) * d
		var w: float = 9.0 + r.next_float() * 8.0
		if _on_road(out, x, z, w * 0.5 + 2.0) or not _free(out, x, z, w, 5.0):
			continue
		out.buildings.append({"kind": "ruin", "x": x, "z": z, "w": w, "d": w * (0.7 + r.next_float() * 0.3), "h": 6.0 + r.next_float() * 22.0,
			"rot": r.next_float() * TAU, "color": [0x8a8680, 0x9a948a, 0x76726c][floori(r.next_float() * 3)]})
	for i in 30:
		out.extras.append({"kind": "rubble", "x": (r.next_float() * 2.0 - 1.0) * radius * 0.8, "z": (r.next_float() * 2.0 - 1.0) * radius * 0.8, "s": 0.6 + r.next_float() * 1.6})

## Stone shrines among neat fields and trees (Beeros's temple gardens, the Kae's shrine).
static func _garden(out: Dictionary, r: NoiseRules.Random32, radius: float) -> void:
	out.roads.append({"x1": 0.0, "z1": -radius, "x2": 0.0, "z2": radius * 0.35 - 12.0, "w": 5.0})   # the path ends at the main shrine
	out.buildings.append({"kind": "shrine", "x": 0.0, "z": radius * 0.35, "w": 14.0, "d": 14.0, "h": 12.0, "rot": 0.0, "color": 0xd8c9a0})
	for attempt in 300:
		if out.buildings.size() >= 7:
			break
		var a: float = r.next_float() * TAU
		var d: float = 24.0 + r.next_float() * radius * 0.6
		var x: float = cos(a) * d
		var z: float = sin(a) * d
		if _on_road(out, x, z, 6.0) or not _free(out, x, z, 7.0, 8.0):
			continue
		out.buildings.append({"kind": "shrine", "x": x, "z": z, "w": 7.0, "d": 7.0, "h": 6.0, "rot": r.next_float() * TAU, "color": 0xcfc0a0})
	for i in 4:
		var a: float = r.next_float() * TAU
		_add_field(out, {"kind": "field", "x": cos(a) * radius * 0.6, "z": sin(a) * radius * 0.6, "w": 16.0, "d": 10.0, "rot": r.next_float() * PI})

# ---------------------------------------------------------------------------------------- solid and enterable
## Houses, cabins and dome houses are hollow: four walls with a doorway on the front (+z) side, so you walk in.
const WALK_IN := ["house", "cabin", "dome"]
## Big buildings are solid, with a door that loads their interior map (RuleInterior style id).
const INTERIOR := {"tower": "interior_tower", "office": "interior_tower", "lighthouse": "interior_tower", "shrine": "interior_temple",
	"windmill": "interior_home"}
const WALL := 0.35
const DOOR := 1.9

## A building's world frame: centre, rotation, half sizes (metres).
static func _frame(l: Dictionary, b: Dictionary) -> Dictionary:
	var s := float(l.get("scale", 1.0))
	var lr := float(l.get("rot", 0.0))
	var c := cos(lr); var sn := sin(lr)
	var bx := float(b.x) * s; var bz := float(b.z) * s
	var round_kind := str(b.kind) in ["tower", "lighthouse", "windmill", "dome"]
	var hw := float(b.w) * 0.5 * s; var hd := float(b.d) * 0.5 * s
	if str(b.kind) == "office": hd = hw * 0.8
	if str(b.kind) == "lighthouse": hw = 2.4 * s; hd = 2.4 * s
	if str(b.kind) == "windmill": hw = 2.6 * s; hd = 2.6 * s
	return {"x": float(l.x) + bx * c + bz * sn, "z": float(l.z) - bx * sn + bz * c, "rot": lr + float(b.rot), "hw": hw, "hd": hd,
		"h": float(b.h) * s, "round": round_kind}

static func _box(f: Dictionary, lx: float, lz: float, hw: float, hd: float, h: float) -> Dictionary:
	var r := float(f.rot)
	return {"x": float(f.x) + lx * cos(r) + lz * sin(r), "z": float(f.z) - lx * sin(r) + lz * cos(r), "rot": r, "hw": hw, "hd": hd,
		"height": h, "radius": sqrt(hw * hw + hd * hd)}

## All pieces share the building's floor elevation, even on a sloping site.
static func walls(l: Dictionary, zone: RefCounted = null) -> Array:
	var out: Array = []
	for b: Dictionary in layout(l).buildings:
		if b.kind in NO_STRUCTURE:
			continue
		var f := _frame(l, b)
		var hw: float = f.hw
		var hd: float = f.hd
		var h := 3.4 if b.kind == "dome" else float(f.h)
		var first := out.size()
		if b.kind in WALK_IN:
			if f.round:
				# Chords follow the drum right up to the two sides of the door.
				var r := hw - WALL * 0.5
				var gap := asin(DOOR * 0.5 / r)
				var span := (TAU - 2.0 * gap) / 20.0
				for i in 20:
					var angle := gap + (i + 0.5) * span
					var wall := _box(f, r*sin(angle), r*cos(angle), r*tan(span*0.5), WALL*0.5, h)
					wall.rot += angle
					out.append(wall)
			else:
				var t := WALL * 0.5
				out.append(_box(f, 0, -hd+t, hw, t, h))
				var side := (hw - DOOR * 0.5) * 0.5
				for sign_x in [-1, 1]:
					out.append(_box(f, sign_x*(hw-t), 0, t, hd, h))
					out.append(_box(f, sign_x*(hw-side), hd-t, side, t, h))
			var lintel := _box(f, 0, hd-WALL*0.5, DOOR*0.5, WALL*0.5, h)
			lintel.bottom = 2.5
			out.append(lintel)
			var roof := {"x":f.x,"z":f.z,"radius":hw,"height":h+0.4} if f.round else _box(f,0,0,hw,hd,h+0.4)
			roof.bottom = h - 0.05
			out.append(roof)
		elif f.round:
			out.append({"x":f.x,"z":f.z,"radius":hw,"height":h})
		else:
			out.append(_box(f, 0, 0, hw, hd, h))
		if zone != null:
			var base := ground(zone, l, b.x, b.z)
			for i in range(first, out.size()):
				var c: Dictionary = out[i]
				c.top = base + c.height
				if c.has("bottom"):
					c.bottom += base
	return out

## Doors of the big buildings: [{x, z, yaw (facing out), interior, name}].
static func doors(l: Dictionary) -> Array:
	var out: Array = []
	for b: Dictionary in layout(l).buildings:
		if not INTERIOR.has(str(b.kind)):
			continue
		var f := _frame(l, b)
		var d := _box(f, 0.0, float(f.hd) + 1.3, 0.1, 0.1, 1.0)
		out.append({"x": d.x, "z": d.z, "yaw": float(f.rot), "interior": INTERIOR[str(b.kind)],
			"name": str(l.get("name", "Building")) + " " + str(b.kind).capitalize()})
	return out

## The walk-in building around a point, or {} (the view hides that roof; the camera stays inside).
static func inside(l: Dictionary, x: float, z: float) -> Dictionary:
	for b: Dictionary in layout(l).buildings:
		if not str(b.kind) in WALK_IN:
			continue
		var f := _frame(l, b)
		var r := float(f.rot)
		var dx := x - float(f.x); var dz := z - float(f.z)
		var lx := dx * cos(r) - dz * sin(r); var lz := dx * sin(r) + dz * cos(r)
		if f.round and Vector2(lx,lz).length() >= f.hw:
			continue
		if absf(lx) < f.hw and absf(lz) < f.hd:
			return f
	return {}

# ------------------------------------------------------------------------------------------ walkable surfaces
## Ground under a town-local point (towns may be rotated: l.rot, like the view's town node).
static func ground(zone: RefCounted, l: Dictionary, x: float, z: float) -> float:
	var r := float(l.get("rot", 0.0))
	return zone.height_at(float(l.x) + x * cos(r) + z * sin(r), float(l.z) - x * sin(r) + z * cos(r))

const ROAD_TOP := 0.11
const ROAD_SLOPE := 0.35   # road pieces tilt with the ground up to this slope (task 4: flat 8 m pieces stood 0.3-0.5 m
                           # proud of the downhill side of hamlet roads on hills, a floating slab with a visible side)

## Road piece i of road rd (8 m pieces, as world/town.gd draws them): its centre `mid`, ground height `y` there, unit
## direction `dir` and side `side` (town frame) and the slopes of its top along / across it.
static func road_piece(zone: RefCounted, l: Dictionary, rd: Dictionary, i: int) -> Dictionary:
	var a := Vector2(rd.x1, rd.z1); var e := Vector2(rd.x2, rd.z2)
	var length := a.distance_to(e)
	var steps := maxi(1, int(length / 8.0))
	var p0 := a.lerp(e, float(i) / steps); var p1 := a.lerp(e, float(i + 1) / steps)
	var mid := (p0 + p1) * 0.5
	var dir := (e - a) / maxf(length, 0.001)
	var side := Vector2(dir.y, -dir.x)
	var hw := float(rd.w) * 0.5
	var along := (ground(zone, l, p1.x, p1.y) - ground(zone, l, p0.x, p0.y)) / maxf(p0.distance_to(p1), 0.001)
	var across := (ground(zone, l, mid.x + side.x * hw, mid.y + side.y * hw) - ground(zone, l, mid.x - side.x * hw, mid.y - side.y * hw)) / maxf(hw * 2.0, 0.001)
	return {"mid": mid, "y": ground(zone, l, mid.x, mid.y), "dir": dir, "side": side,
		"along": clampf(along, -ROAD_SLOPE, ROAD_SLOPE), "across": clampf(across, -ROAD_SLOPE, ROAD_SLOPE)}
const FIELD_TOP := 0.08
const PLINTH_TOP := 0.02
const FLOOR_TOP := 0.1
const NO_STRUCTURE := ["field", "plaza", "pier", "boat", "bonfire", "fountain", "lamp"]

## The top of whatever you stand on at a world point in this town (road, field, plaza, a building's footing or
## floor), or -INF where there is only terrain. Matches what world/town.gd draws, so feet stay on top of it.
static func surface_at(zone: RefCounted, l: Dictionary, wx: float, wz: float) -> float:
	var lr := float(l.get("rot", 0.0))
	var dx := wx - float(l.x); var dz := wz - float(l.z)
	var x := dx * cos(lr) - dz * sin(lr)
	var z := dx * sin(lr) + dz * cos(lr)
	if Vector2(x, z).length() > float(l.get("radius", 120.0)) * 1.3 + 30.0:
		return -INF
	var lay := layout(l)
	var best := -INF
	for b: Dictionary in lay.buildings:
		if str(b.kind) in NO_STRUCTURE:
			continue
		var w := float(b.w); var d := float(b.d)
		if str(b.kind) == "lighthouse": w = 4.8; d = 4.8
		if str(b.kind) == "windmill": w = 6.0; d = 6.0
		var r := float(b.rot)
		var bx := x - float(b.x); var bz := z - float(b.z)
		var u := bx * cos(r) - bz * sin(r); var v := bx * sin(r) + bz * cos(r)
		if b.kind in ["dome","tower","lighthouse"]:
			var dist := Vector2(u,v).length()
			if dist < w*0.52+0.15:
				var inner: bool = b.kind == "dome" and dist < w*0.5-WALL
				best = maxf(best, ground(zone,l,b.x,b.z) + (FLOOR_TOP if inner else PLINTH_TOP))
		elif absf(u) < w * 0.5 + 0.15 and absf(v) < d * 0.5 + 0.15:
			var g0 := ground(zone, l, float(b.x), float(b.z))
			var inner := str(b.kind) in WALK_IN and absf(u) < w * 0.5 - WALL and absf(v) < d * 0.5 - WALL
			best = maxf(best, g0 + (FLOOR_TOP if inner else PLINTH_TOP))
	for rd: Dictionary in lay.roads:
		var a := Vector2(rd.x1, rd.z1); var e := Vector2(rd.x2, rd.z2)
		var length := a.distance_to(e)
		if length < 0.01:
			continue
		var t := (Vector2(x, z) - a).dot(e - a) / (length * length)
		var tol := 0.2 / length
		if t < -tol or t > 1.0 + tol:
			continue
		var tc := clampf(t, 0.0, 1.0)
		if Vector2(x, z).distance_to(a.lerp(e, tc)) > float(rd.w) * 0.5:
			continue
		var steps := maxi(1, int(length / 8.0))
		var i := clampi(int(floor(tc * steps)), 0, steps - 1)
		var pl := road_piece(zone, l, rd, i)
		var rel := Vector2(x, z) - (pl.mid as Vector2)
		best = maxf(best, float(pl.y) + ROAD_TOP + float(pl.along) * rel.dot(pl.dir) + float(pl.across) * rel.dot(pl.side))
	for ex: Dictionary in lay.extras:
		match str(ex.kind):
			"plaza":
				if Vector2(x - float(ex.x), z - float(ex.z)).length() < float(ex.r):
					best = maxf(best, ground(zone, l, float(ex.x), float(ex.z)) + 0.2)
			"field":
				var fr := float(ex.rot)
				var fx := x - float(ex.x); var fz := z - float(ex.z)
				var fu := fx * cos(fr) - fz * sin(fr); var fv := fx * sin(fr) + fz * cos(fr)
				var fw := float(ex.w); var fd := float(ex.d)
				if absf(fu) < fw * 0.5 and absf(fv) < fd * 0.5:
					var nx := maxi(1, int(fw / 6.0)); var nz := maxi(1, int(fd / 6.0))
					var i := clampi(int(floor((fu + fw * 0.5) / fw * nx)), 0, nx - 1)
					var k := clampi(int(floor((fv + fd * 0.5) / fd * nz)), 0, nz - 1)
					var lx := (float(i) + 0.5) / nx * fw - fw * 0.5
					var lz := (float(k) + 0.5) / nz * fd - fd * 0.5
					best = maxf(best, ground(zone, l, float(ex.x) + lx * cos(fr) + lz * sin(fr), float(ex.z) - lx * sin(fr) + lz * cos(fr)) + FIELD_TOP)
	return best
