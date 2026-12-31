class_name LandmarkKit
extends RefCounted
# Task GB2: turns a landmark's code-built pieces (boxes, cylinders, domes) into finished-looking architecture.
# WorldLandmarks.build_one calls finish(g) after the builder. Collision never changes: every piece is recorded for
# LandmarkCollision first, exactly as before, and only then rebuilt for the eye:
#   - rounded edges, more segments, painted shade at the foot and under the eaves, sagging tiled roofs, framed windows,
#     clumped foliage; one painted material for everything (landmark_kit.gdshader), so a landmark is one or two draw calls
#   - a plain far mesh takes over with distance
#   - pieces a builder put between core() and extras() are replaced by its Blender model (tools/blender/lm_*.py)
# Materials say what they are with mat(..., {"kind": "stone"}); without it guess() reads it off the colour and gloss.
# Assets missing (or DL_LMKIT=0): nothing here runs and the old look stays.

const DIR := "res://assets/models/landmarks/"
const KINDS := ["plaster", "stone", "brick", "plank", "timber", "tile", "thatch", "panel", "enamel", "gold", "rock", "leaf",
	"paving", "crystal", "shell", "concrete", "glass", "dark", "light", "water", "cloth"]
## Names that share a surface but are built differently: a framed round window, a boarded door, a clipped lawn.
const ALIAS := {"port": "glass", "door": "plank", "lawn": "leaf"}
const TILE := 3.0          # metres per painted tile
const FAR_TRIS := 1200     # below this a landmark needs no far mesh

static var force_missing := false   # tests: behave as if the assets were not there
static var _found := -1
static var _mat: ShaderMaterial
static var _models: Dictionary = {}
static var _shapes: Dictionary = {}
static var _lock := Mutex.new()     # worlds build on worker threads

static func on() -> bool:
	if _found < 0:
		_found = 1 if ResourceLoader.exists(DIR + "lm_paint.png") and ResourceLoader.exists(DIR + "lm_relief.png") \
			and OS.get_environment("DL_LMKIT") != "0" else 0
	return _found == 1 and not force_missing

static func material() -> ShaderMaterial:
	_lock.lock()
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://world/shaders/landmark_kit.gdshader")
		_mat.set_shader_parameter("paint_tex", load(DIR + "lm_paint.png"))
		_mat.set_shader_parameter("relief_tex", load(DIR + "lm_relief.png"))
	_lock.unlock()
	return _mat

static func has_model(id: String) -> bool:
	return on() and ResourceLoader.exists(DIR + id + ".glb")

static func model(id: String) -> Mesh:
	_lock.lock()
	var m: Mesh = _models.get(id)
	if m == null:
		var scene := (load(DIR + id + ".glb") as PackedScene).instantiate()
		m = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
		_models[id] = m
	_lock.unlock()
	return m

## A Blender model at a place in the landmark; never solid and never merged.
static func place(parent: Node3D, id: String, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Model_" + id
	mi.mesh = model(id)
	mi.material_override = material()
	mi.transform = xf
	mi.set_meta("spin", true); mi.set_meta("no_collision", true); mi.set_meta("lm_model", true)
	parent.add_child(mi)
	return mi

## What g holds so far stays for the collision but is not drawn: the model stands in for it. Turning parts stay,
## and without the kit or the model everything does.
static func replace(g: Node3D, id: String, xf := Transform3D.IDENTITY, accent := Color.WHITE) -> void:
	if not g.has_meta("kit") or not has_model(id):
		return
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("lm_model") and not MeshMerge._moving(mi, g):
			mi.set_meta("model", true)
	place(g, id, xf).set_instance_shader_parameter("accent", accent)

# --- finishing a landmark ------------------------------------------------------------------------------------------
class Acc extends RefCounted:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray()
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var i := PackedInt32Array()

	func add(sh: Array, xf: Transform3D, col: Color, uvx: Transform2D) -> void:
		var verts: PackedVector3Array = sh[0]
		if verts.is_empty():
			return
		var base := v.size()
		v.append_array(xf * verts)
		var s := xf.basis.get_scale()
		if s.is_equal_approx(Vector3.ONE * s.x):
			n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (sh[1] as PackedVector3Array))
		else:
			var nn := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (sh[1] as PackedVector3Array)
			for k in nn.size():
				nn[k] = nn[k].normalized()
			n.append_array(nn)
		uv.append_array(uvx * (sh[2] as PackedVector2Array))
		uv2.append_array(sh[3])
		var cc := PackedColorArray(); cc.resize(verts.size()); cc.fill(col)
		c.append_array(cc)
		var idx: PackedInt32Array = sh[4]
		var at := i.size()
		i.resize(at + idx.size())
		for k in idx.size():
			i[at + k] = base + idx[k]

	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

static func finish(g: Node3D) -> void:
	var quiet: Array = g.get_meta("no_shadow_mats", [])
	var pieces: Array = g.get_meta("pieces", [])
	var near := {true: Acc.new(), false: Acc.new()}   # keyed by "casts a shadow"
	var far := {true: Acc.new(), false: Acc.new()}
	var gs := maxf(absf(g.scale.x), 0.01)
	var done: Array[MeshInstance3D] = []
	var loose: Array[MeshInstance3D] = []
	var turning := {}   # turning node -> the pieces that ride on it, as one mesh
	for node in g.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.has_meta("lm_model"):
			continue
		var m: Material = mi.material_override
		if m == null:
			m = MeshMerge._surface_material(mi.mesh, 0)
		var look: Variant = look_of(m)
		if MeshMerge._moving(mi, g):   # a turning part keeps its node and gets its own small mesh (only our materials)
			if look != null and m.has_meta("kind"):
				var hub: Node = mi
				while not hub.has_meta("spin"): hub = hub.get_parent()
				if hub != mi and mi.get_child_count() == 0:
					if not turning.has(hub): turning[hub] = Acc.new()
					_piece(turning[hub], null, mi, MeshMerge._relative(mi, hub), look, gs)
					mi.free()
					continue
				var own := Acc.new()
				_piece(own, null, mi, Transform3D(Basis.from_scale(mi.basis.get_scale()), Vector3.ZERO), look, gs)
				if not own.v.is_empty():
					mi.mesh = own.mesh()
					mi.basis = mi.basis.orthonormalized()
					mi.material_override = material()
			continue
		pieces.append(LandmarkCollision.piece(mi, g))
		if mi.has_meta("model"):
			done.append(mi)
			continue
		if look == null:
			loose.append(mi)
			continue
		var casts: bool = m not in quiet and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_piece(near[casts], far[casts], mi, MeshMerge._relative(mi, g), look, gs)
		done.append(mi)
	for hub: Node3D in turning:
		if not (turning[hub] as Acc).v.is_empty():
			_show(hub, turning[hub], true, "Turning")
	g.set_meta("pieces", pieces)
	g.remove_meta("collect_pieces")   # the leftovers below are recorded already
	# what stays loose (glass you see through, flames, scales) is merged per material as before
	done.reverse()                    # children come after their parents
	loose.reverse()
	for mi in loose:                  # no piece may go down with the parent it hangs on
		var xf := MeshMerge._relative(mi, g)
		mi.get_parent().remove_child(mi)
		g.add_child(mi)
		mi.transform = xf
	for mi in done:
		mi.free()
	MeshMerge.merge(g)
	for c in g.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override in quiet:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for casts: bool in near:
		var a: Acc = near[casts]
		if a.v.is_empty():
			continue
		var mi := _show(g, a, casts, "Kit")
		if a.i.size() < FAR_TRIS * 3:
			continue
		var d := (110.0 + mi.mesh.get_aabb().size.length()) * gs
		mi.visibility_range_end = d; mi.visibility_range_end_margin = 8.0
		var fm := _show(g, far[casts], casts, "KitFar")
		fm.visibility_range_begin = d; fm.visibility_range_begin_margin = 8.0

static func _show(g: Node3D, a: Acc, casts: bool, label: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label if casts else label + "Quiet"
	mi.mesh = a.mesh()
	mi.material_override = material()
	if not casts:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collision", true)
	g.add_child(mi)
	return mi

# --- what a material is --------------------------------------------------------------------------------------------
## [kind name, colour with the kind and glow in its alpha], or null for a material that keeps its own look.
static func look_of(m: Material) -> Variant:
	var b := m as StandardMaterial3D
	if b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return null
	var kind: String = b.get_meta("kind") if b.has_meta("kind") else guess(b)
	var glow := 0
	var c := b.albedo_color
	if b.albedo_texture != null:
		c = c.darkened(0.12)         # the old "stone" option had lightened it for the dark rock scan
	if b.emission_enabled:
		glow = clampi(roundi(b.emission_energy_multiplier), 1, 7)
		if kind == "light":
			c = c.lerp(b.emission, 0.35)
	return [kind, tint(kind, c, glow)]

static func tint(kind: String, c: Color, glow := 0) -> Color:
	return Color(c.r, c.g, c.b, float(KINDS.find(ALIAS.get(kind, kind)) * 8 + glow) / 255.0)

static func guess(b: StandardMaterial3D) -> String:
	var c := b.albedo_color
	if b.emission_enabled and b.emission_energy_multiplier >= 1.0 and b.emission.v > 0.4:   # a dim one is a tinted pane
		return "light"
	if b.albedo_texture != null:
		return "stone"
	if b.roughness <= 0.2 and (c.b > c.r or b.emission_enabled):
		return "glass"
	if b.metallic >= 0.4:
		return "gold" if c.s > 0.4 and c.h > 0.07 and c.h < 0.17 else "panel"
	if c.v < 0.24:
		return "dark"
	if c.h > 0.2 and c.h < 0.45 and c.s > 0.35:
		return "leaf"
	if b.roughness >= 0.95:
		return "cloth" if c.s > 0.6 else "rock"
	if c.h < 0.12 and c.s > 0.35 and c.v < 0.62:
		return "door"
	return "plaster" if b.roughness >= 0.5 else "enamel"

# --- pieces --------------------------------------------------------------------------------------------------------
static func _piece(a: Acc, far: Acc, mi: MeshInstance3D, xf: Transform3D, look: Array, gs: float) -> void:
	var kind: String = look[0]; var col: Color = look[1]
	var mesh := mi.mesh
	var s := Vector3(xf.basis.x.length(), xf.basis.y.length(), xf.basis.z.length()) * gs   # metres per local unit
	var h := hash(Vector3i((xf.origin * 8.0).round()))
	var uvx := Transform2D(0.0, Vector2(float(h & 255) / 255.0, 0.0 if kind in ["tile", "brick", "stone"] else float((h >> 8) & 255) / 255.0))
	var up := xf.basis.y.normalized().y if xf.basis.y.length() > 0.0 else 1.0
	if far != null:
		var unit := MeshMerge._shape(mesh, 0)
		var arr: Array = unit[0]
		var size := _local_size(mesh) * s
		if (arr[0] as PackedVector3Array).size() > 0 and maxf(size.x, maxf(size.y, size.z)) > 0.5:
			var fill := PackedVector2Array(); fill.resize(arr[0].size()); fill.fill(Vector2(0.92, 1.0))
			var idx: PackedInt32Array = arr[2]
			if idx.is_empty():
				idx = PackedInt32Array(range(arr[0].size()))
			far.add([arr[0], arr[1], fill, fill, idx], xf * Transform3D(Basis.from_scale(unit[1]), Vector3.ZERO), col, Transform2D.IDENTITY)
	if mesh is BoxMesh:
		var size := (mesh as BoxMesh).size
		var m := size * s
		var thin_z := m.z <= 0.42 and minf(m.x, m.y) >= 0.45 and maxf(m.x, m.y) <= 8.0
		var thin_x := m.x <= 0.42 and minf(m.z, m.y) >= 0.45 and maxf(m.z, m.y) <= 8.0
		if kind in ["glass", "dark", "door"] and (thin_z or thin_x) and up > 0.6:
			if not thin_z:   # turn it so the pane faces local z
				xf = xf * Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO); size = Vector3(size.z, size.y, size.x); s = Vector3(s.z, s.y, s.x)
			_window(a, size, s, xf, kind, col, uvx)
			return
		if kind == "leaf" and m.y < 0.4 and maxf(m.x, m.z) < 7.0:
			a.add(_frond(size), xf, col, uvx)
			return
		a.add(_box(size, s, up > 0.9, _downhill(xf.basis), kind), xf, col, uvx)
	elif mesh is CylinderMesh:
		var c := mesh as CylinderMesh
		if maxf(c.top_radius, c.bottom_radius) <= 0.0 or c.height <= 0.0:
			return
		a.add(_cyl(c.top_radius, c.bottom_radius, c.height, c.radial_segments, s, up > 0.9, kind, mi.has_meta("limb")), xf, col, uvx)
		if kind == "port" and c.height * s.y < 0.8:
			var r := maxf(c.top_radius, c.bottom_radius)
			a.add(_torus(r * 1.04, r * 0.14 + 0.02, s), xf, tint("enamel", Color(0.90, 0.88, 0.82)), uvx)
	elif mesh is SphereMesh:
		var sp := mesh as SphereMesh
		if sp.radius > 0.0:
			a.add(_sphere(sp.radius, sp.height, sp.is_hemisphere, s, up, kind, h & 3), xf, col, uvx)
	elif mesh is TorusMesh:
		var t := mesh as TorusMesh
		a.add(_torus((t.inner_radius + t.outer_radius) * 0.5, (t.outer_radius - t.inner_radius) * 0.5, s), xf, col, uvx)
	else:
		a.add(_raw(mesh, s), xf, col, uvx)
	var bm := (mi.material_override as BaseMaterial3D)
	if bm != null and bm.cull_mode == BaseMaterial3D.CULL_DISABLED:   # seen from both sides
		a.add(_flip(_raw(mesh, s)), xf, col, uvx)

static func _local_size(mesh: Mesh) -> Vector3:
	if mesh is TorusMesh:
		return Vector3.ONE * (mesh as TorusMesh).outer_radius * 2.0
	var bb: Variant = LandmarkCollision.local_aabb(mesh)
	return (bb as AABB).size if bb != null else Vector3.ONE

## Which way a slab's top runs downhill: 0 level, 1 +x, 2 -x, 3 +z, 4 -z (roof tiles lie that way).
static func _downhill(b: Basis) -> int:
	var x := b.x.normalized().y; var z := b.z.normalized().y
	if maxf(absf(x), absf(z)) < 0.08:
		return 0
	return (2 if x > 0.0 else 1) if absf(x) > absf(z) else (4 if z > 0.0 else 3)

static func _cached(key: String, make: Callable) -> Array:
	_lock.lock()
	var hit: Variant = _shapes.get(key)
	_lock.unlock()
	if hit != null:
		return hit
	var out: Array = make.call()
	_lock.lock()
	_shapes[key] = out
	_lock.unlock()
	return out

static func _k(v: Vector3) -> String:
	return "%.2f,%.2f,%.2f" % [v.x, v.y, v.z]

## Collects one shape; tri() fixes the winding from the normals (Godot fronts are clockwise).
class Shape extends RefCounted:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ao := PackedVector2Array(); var i := PackedInt32Array()
	func p(pos: Vector3, nrm: Vector3, u: Vector2, shade: float) -> int:
		v.append(pos); n.append(nrm.normalized()); uv.append(u); ao.append(Vector2(shade, 0.0))
		return v.size() - 1
	func tri(a: int, b: int, c: int) -> void:
		var f := (v[b] - v[a]).cross(v[c] - v[a])
		if f.length_squared() < 1e-14:
			return
		i.append(a)
		if f.dot(n[a] + n[b] + n[c]) > 0.0:
			i.append(c); i.append(b)
		else:
			i.append(b); i.append(c)
	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c); tri(a, c, d)
	func done() -> Array:
		return [v, n, uv, ao, i]

## Shade up a wall `y` metres above its foot, `h` tall: dark at the foot, clear by 1.1 m, a little eave shade on top.
static func _wall_ao(y: float, h: float) -> float:
	if h < 0.7:
		return 0.93
	return minf(lerpf(0.45, 1.0, clampf(y / 1.1, 0.0, 1.0)), lerpf(0.74, 1.0, clampf((h - y) / 0.8, 0.0, 1.0)))

static func _box(size: Vector3, s: Vector3, upright: bool, down: int, kind: String) -> Array:
	return _cached("b|%s|%s|%s|%d|%s" % [_k(size), _k(s), upright, down, kind in ["leaf", "lawn"]], func() -> Array:
		var o := Shape.new()
		var hf := size * 0.5
		var m := size * s
		var least := minf(m.x, minf(m.y, m.z))
		var bev := 0.0 if least < 0.09 or kind in ["leaf", "lawn"] else clampf(least * 0.14, 0.012, 0.20)
		var b := Vector3(bev, bev, bev) / s
		var rows: Array[float] = [-hf.y + b.y, hf.y - b.y]
		if upright and m.y > 2.4:
			rows = [-hf.y + b.y, -hf.y + 1.1 / s.y, hf.y - 0.8 / s.y, hf.y - b.y]
		var side: Array = []
		for k in 4:
			var ang := k * PI * 0.5
			var nr := Vector3(roundf(sin(ang)), 0, roundf(cos(ang))); var r := Vector3(roundf(cos(ang)), 0, -roundf(sin(ang)))
			var along := hf.x if k % 2 == 0 else hf.z
			var out_d := hf.z if k % 2 == 0 else hf.x
			var br := b.x if k % 2 == 0 else b.z
			var sr := s.x if k % 2 == 0 else s.z
			var cols: Array = []
			for col in 2:
				var line: Array = []
				var u := (along - br) * (1.0 if col == 1 else -1.0)
				for y: float in rows:
					var shade := _wall_ao((y + hf.y) * s.y, m.y) if upright else 0.95
					line.append(o.p(nr * out_d + r * u + Vector3(0, y, 0), nr, Vector2(u * sr, -(y + hf.y) * s.y) / TILE, shade))
				cols.append(line)
			side.append(cols)
		var cap := {}
		for t: float in [-1.0, 1.0]:
			for k in 4:   # the cap corner between side k and side k + 1
				var ang := k * PI * 0.5
				var c := Vector3(roundf(sin(ang)) + roundf(cos(ang)), 0, roundf(cos(ang)) - roundf(sin(ang)))
				var pos := Vector3(c.x * (hf.x - b.x), t * hf.y, c.z * (hf.z - b.z))
				var u := Vector2(pos.x * s.x, pos.z * s.z)
				match down:
					1: u = Vector2(pos.z * s.z, pos.x * s.x)
					2: u = Vector2(pos.z * s.z, -pos.x * s.x)
					4: u = Vector2(pos.x * s.x, -pos.z * s.z)
				cap[[t, k]] = o.p(pos, Vector3(0, t, 0), u / TILE, 1.0 if t > 0.0 else 0.35)
			o.quad(cap[[t, 0]], cap[[t, 1]], cap[[t, 2]], cap[[t, 3]])
		var last := rows.size() - 1
		for k in 4:
			var a: Array = side[k]; var nx: Array = side[(k + 1) % 4]
			for y in last:
				o.quad(a[0][y], a[1][y], a[1][y + 1], a[0][y + 1])
				if bev > 0.0:
					o.quad(a[1][y], nx[0][y], nx[0][y + 1], a[1][y + 1])
			if bev > 0.0:
				var kp := (k + 3) % 4
				o.quad(a[0][last], a[1][last], cap[[1.0, k]], cap[[1.0, kp]])
				o.quad(a[0][0], a[1][0], cap[[-1.0, k]], cap[[-1.0, kp]])
				o.tri(a[1][last], nx[0][last], cap[[1.0, k]])
				o.tri(a[1][0], nx[0][0], cap[[-1.0, k]])
		return o.done())

## A framed, mullioned window, a stone-framed dark opening or a boarded door; the pane faces local z.
static func _window(a: Acc, size: Vector3, s: Vector3, xf: Transform3D, kind: String, col: Color, uvx: Transform2D) -> void:
	var w := size.x * s.x; var h := size.y * s.y; var d := size.z * s.z
	var bar := clampf(minf(w, h) * 0.10, 0.05, 0.24)
	var frame := tint("enamel", Color(0.93, 0.89, 0.80)) if kind == "glass" else (tint("timber", Color(0.36, 0.22, 0.14)) if kind == "door" else tint("plaster", Color(0.70, 0.65, 0.57)))
	var part := func(x: float, y: float, z: float, bw: float, bh: float, bd: float, k: String, c: Color) -> void:   # metres
		var sz := Vector3(bw, bh, bd) / s
		a.add(_box(sz, s, false, 0, k), xf * Transform3D(Basis(), Vector3(x, y, z) / s), c, uvx)
	part.call(0.0, 0.0, 0.0, w - bar, h - bar, maxf(d * 0.6, 0.03), kind if kind != "door" else "plank", col)
	var fd := d + bar * 0.9
	for x: float in [-1.0, 1.0]:
		part.call(x * (w - bar) * 0.5, 0.0, 0.0, bar, h, fd, "enamel", frame)
	part.call(0.0, (h - bar) * 0.5, 0.0, w + bar * 1.2, bar * 1.3, fd + bar * 0.5, "enamel", frame)
	if kind == "glass":
		part.call(0.0, -(h - bar * 0.6) * 0.5, 0.0, w + bar * 1.6, bar * 0.9, fd + bar * 1.3, "enamel", frame)
		var n := int(w / 1.25)
		for k in n:
			part.call(-w * 0.5 + w * (k + 1) / (n + 1), 0.0, 0.0, bar * 0.5, h - bar, d * 0.6 + bar * 0.5, "enamel", frame)
		if h > 1.7:
			part.call(0.0, h * 0.14, 0.0, w - bar, bar * 0.5, d * 0.6 + bar * 0.5, "enamel", frame)
	elif kind == "door":
		for y: float in [-0.28, 0.28]:
			part.call(0.0, h * y, 0.0, w - bar * 1.4, bar * 0.8, d * 0.6 + bar * 0.4, "panel", tint("panel", Color(0.20, 0.19, 0.22)))
		part.call(w * 0.30, -h * 0.04, 0.0, bar * 0.8, bar * 1.5, d * 0.6 + bar * 0.9, "gold", tint("gold", Color(0.86, 0.66, 0.28)))

## Palm frond / big leaf: a tapered blade that droops, creased along the middle (local x is its length).
static func _frond(size: Vector3) -> Array:
	return _cached("f|" + _k(size), func() -> Array:
		var o := Shape.new()
		var n := 7
		for face: float in [1.0, -1.0]:
			var rows: Array = []
			for k in n + 1:
				var t := float(k) / n
				var x := (t - 0.5) * size.x
				var w := size.z * 0.62 * sin(PI * clampf(t * 0.86 + 0.10, 0.0, 1.0)) * (1.0 if k % 2 == 0 else 0.80)
				var y := size.y - size.x * 0.10 * pow(t * 2.0 - 0.7, 2.0)
				var line: Array = []
				for z: float in [-1.0, 0.0, 1.0]:
					line.append(o.p(Vector3(x, y - absf(z) * w * 0.45, z * w), Vector3(0.0, face, z * 0.5 * face), Vector2(x, z * w) / TILE, 0.95 if face > 0.0 else 0.5))
				rows.append(line)
			for k in n:
				for z in 2:
					o.quad(rows[k][z], rows[k + 1][z], rows[k + 1][z + 1], rows[k][z + 1])
		return o.done())

static func _segments(r: float) -> int:
	return 6 if r < 0.10 else (10 if r < 0.35 else (16 if r < 1.0 else (28 if r < 3.0 else (44 if r < 9.0 else (60 if r < 22.0 else 84)))))

## Cylinder, cone or prism. Eight sides or fewer on a big piece stay flat-faced (spires, hip roofs, octagons).
static func _cyl(rt: float, rb: float, h: float, seg: int, s: Vector3, upright: bool, kind: String, limb := false) -> Array:
	return _cached("c|%.2f|%.2f|%.2f|%d|%s|%s|%s|%s" % [rt, rb, h, seg, _k(s), upright, kind, limb], func() -> Array:
		var o := Shape.new()
		var rm := maxf(rt, rb)
		var rw := rm * (s.x + s.z) * 0.5
		var hw := h * s.y
		var flat := seg <= 8 and rw >= 0.9 or seg <= 5
		var n := seg if flat else clampi(_segments(rw), seg if seg > 12 else 6, maxi(seg * 2, 10))
		var hy := h * 0.5
		var bev := clampf(minf(rw, hw) * 0.12, 0.0, 0.18) if minf(rw, hw) > 0.12 and not limb else 0.0   # limbs run on into each other: no ring at the joint
		var roof := upright and rt < rb * 0.4 and kind in ["tile", "thatch", "enamel", "panel"] and hw < rw * 5.0 and rw > 0.8
		var prof: Array = []   # [radius, y, shade]
		if roof:               # a sagging roof with a thick rounded eave
			var steps := 7
			var lip := minf(0.05 * rw + 0.08, 0.45)
			prof.append([rb - lip / s.x, -hy, 0.40]); prof.append([rb, -hy + lip * 0.35 / s.y, 0.80])
			prof.append([rb - lip * 0.25 / s.x, -hy + lip * 0.9 / s.y, 1.0])
			for k in range(1, steps + 1):
				var t := float(k) / steps
				var r := lerpf(rb - lip * 0.25 / s.x, rt, t) - rb * 0.085 * sin(PI * t) * (1.25 - t * 0.5)
				prof.append([maxf(r, rt * t), lerpf(-hy + lip * 0.9 / s.y, hy, t), 1.0])
		else:
			var at := func(y: float) -> float: return lerpf(rb, rt, (y + hy) / h)
			var bx := bev / s.x; var by := bev / s.y
			if rb > bx: prof.append([rb - bx, -hy, _wall_ao(0.0, hw) if upright else 0.9])
			prof.append([at.call(-hy + by), -hy + by, _wall_ao(0.0, hw) if upright else 0.95])
			if upright and hw > 2.4:
				prof.append([at.call(-hy + 1.1 / s.y), -hy + 1.1 / s.y, 1.0])
				if hw > 30.0:   # a tall shaft: broad light and shade bands instead of one flat strip
					for k in range(1, 8): prof.append([at.call(-hy + h * k / 8.0), -hy + h * k / 8.0, 1.0])
				prof.append([at.call(hy - 0.8 / s.y), hy - 0.8 / s.y, 1.0])
			prof.append([at.call(hy - by), hy - by, _wall_ao(hw, hw) if upright else 0.95])
			if rt > bx: prof.append([rt - bx, hy, 0.98])
		if bev == 0.0 and not roof:
			prof = [[rb, -hy, 1.0 if limb else (0.8 if upright else 0.95)], [rt, hy, 1.0]]
		var around := maxf(1.0, roundf(TAU * rw / TILE))
		var rows: Array = []
		var v := 0.0
		for k in prof.size():
			if k > 0:
				v -= Vector2((prof[k][0] - prof[k - 1][0]) * s.x, (prof[k][1] - prof[k - 1][1]) * s.y).length() / TILE
			var d0: Array = prof[maxi(k - 1, 0)]; var d1: Array = prof[mini(k + 1, prof.size() - 1)]
			var slope := Vector2((d1[1] - d0[1]) * s.y, (d0[0] - d1[0]) * s.x)      # outward, up
			var line: Array = []
			for q in (n * 2 if flat else n + 1):
				var e := (q + 1) / 2 if flat else q          # flat faces: every corner twice
				var ang := float(e) / n * TAU
				var na := (float(q / 2) + 0.5) / n * TAU if flat else ang
				var nr := Vector3(sin(na) * slope.x / s.x, slope.y / s.y, cos(na) * slope.x / s.x)
				line.append(o.p(Vector3(sin(ang) * prof[k][0], prof[k][1], cos(ang) * prof[k][0]), nr, Vector2(float(e) / n * around, v), prof[k][2]))
			rows.append(line)
		for k in rows.size() - 1:
			for q in range(0, n * 2 if flat else n, 2 if flat else 1):
				o.quad(rows[k][q], rows[k][q + 1], rows[k + 1][q + 1], rows[k + 1][q])
		for top: bool in [false, true]:
			var ring: Array = prof[-1] if top else prof[0]
			if float(ring[0]) * s.x < 0.02:
				continue
			var ny := Vector3(0, 1.0 if top else -1.0, 0)
			var mid := o.p(Vector3(0, ring[1], 0), ny, Vector2.ZERO, 1.0 if top else 0.3)
			var prev := -1
			for q in n + 1:
				var ang := float(q) / n * TAU
				var pos := Vector3(sin(ang) * ring[0], ring[1], cos(ang) * ring[0])
				var now := o.p(pos, ny, Vector2(pos.x * s.x, pos.z * s.z) / TILE, 1.0 if top else 0.4)
				if prev >= 0: o.tri(mid, prev, now)
				prev = now
		return o.done())

static func _sphere(r: float, height: float, hemi: bool, s: Vector3, up: float, kind: String, variant: int) -> Array:
	var bumpy := kind in ["leaf", "rock"]
	return _cached("s|%.2f|%.2f|%s|%s|%.1f|%s|%d" % [r, height, hemi, _k(s), up, kind if bumpy else "", variant if bumpy else 0], func() -> Array:
		var o := Shape.new()
		var rw := r * maxf(s.x, maxf(s.y, s.z))
		var n := _segments(rw) if not bumpy else (8 if rw < 0.8 else (10 if rw < 2.5 else 20))
		var ry := height if hemi else height * 0.5
		var rings := maxi(int(n * (0.25 if hemi else 0.5)), 4)
		var around := maxf(1.0, roundf(TAU * rw / TILE))
		var fn := FastNoiseLite.new(); fn.seed = 11 + variant; fn.frequency = 1.0; fn.fractal_type = FastNoiseLite.FRACTAL_NONE
		var rows: Array = []
		for j in rings + 1:
			var lat := lerpf(PI * 0.5, 0.0 if hemi else -PI * 0.5, float(j) / rings)
			var line: Array = []
			for q in n + 1:
				var a := float(q % n) / n * TAU
				var d := Vector3(sin(a) * cos(lat), sin(lat), cos(a) * cos(lat))
				var k := 1.0
				if bumpy:   # clumps of leaves / weathered rock
					k = 1.0 + (absf(fn.get_noise_3dv(d * 2.3)) * 0.42 - 0.08 if kind == "leaf" else fn.get_noise_3dv(d * 1.7) * 0.22)
				var y := d.y * (1.0 if up >= 0.0 else -1.0)
				var shade := clampf(0.55 + (y if hemi else y * 0.5 + 0.35) * 1.4, 0.45, 1.0)
				if bumpy: shade = clampf(0.55 + y * 0.45 + (k - 1.0) * 2.0, 0.25, 1.0)
				line.append(o.p(Vector3(d.x * r, d.y * ry, d.z * r) * k, Vector3(d.x / r, d.y / ry, d.z / r), Vector2(float(q) / n * around, -lat * rw / TILE), shade))
			rows.append(line)
		for j in rings:
			for q in n:
				o.quad(rows[j][q], rows[j][q + 1], rows[j + 1][q + 1], rows[j + 1][q])
		if bumpy:   # normals follow the clumps
			var acc := PackedVector3Array(); acc.resize(o.v.size())
			for t in range(0, o.i.size(), 3):
				var f := (o.v[o.i[t + 2]] - o.v[o.i[t]]).cross(o.v[o.i[t + 1]] - o.v[o.i[t]])
				for e in 3: acc[o.i[t + e]] += f
			for j in rings + 1:
				acc[rows[j][0]] += acc[rows[j][n]]; acc[rows[j][n]] = acc[rows[j][0]]
			for q in o.v.size():
				if acc[q].length_squared() > 1e-12: o.n[q] = acc[q].normalized()
		if hemi:
			var mid := o.p(Vector3.ZERO, Vector3.DOWN, Vector2.ZERO, 0.3)
			for q in n:
				var a := o.p(o.v[rows[rings][q]], Vector3.DOWN, Vector2.ZERO, 0.4); var b := o.p(o.v[rows[rings][q + 1]], Vector3.DOWN, Vector2.ZERO, 0.4)
				o.tri(mid, a, b)
		return o.done())

static func _torus(rr: float, t: float, s: Vector3) -> Array:
	return _cached("t|%.2f|%.3f|%s" % [rr, t, _k(s)], func() -> Array:
		var o := Shape.new()
		var rw := rr * maxf(s.x, s.z)
		var n := _segments(rw); var m := 6 if t * s.x < 0.12 else 10
		var around := maxf(1.0, roundf(TAU * rw / TILE))
		var rows: Array = []
		for q in n + 1:
			var a := float(q) / n * TAU
			var line: Array = []
			for k in m + 1:
				var b := float(k) / m * TAU
				var nr := Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b))
				line.append(o.p(Vector3(sin(a) * rr, 0, cos(a) * rr) + nr * t, nr, Vector2(float(q) / n * around, b * t * s.x / TILE), 0.80 + 0.2 * sin(b)))
			rows.append(line)
		for q in n:
			for k in m:
				o.quad(rows[q][k], rows[q + 1][k], rows[q + 1][k + 1], rows[q][k + 1])
		return o.done())

## Any other mesh (gable ends, dome panes, ribbons): its own triangles, textured from the side each vertex faces.
static func _raw(mesh: Mesh, s: Vector3) -> Array:
	var unit := MeshMerge._shape(mesh, 0)
	var arr: Array = unit[0]
	var v: PackedVector3Array = Transform3D(Basis.from_scale(unit[1]), Vector3.ZERO) * (arr[0] as PackedVector3Array)
	var n: PackedVector3Array = arr[1]
	var uv := PackedVector2Array(); var ao := PackedVector2Array()
	for k in v.size():
		var p := v[k] * s; var d := n[k].abs()
		uv.append((Vector2(p.x, p.z) if d.y > d.x and d.y > d.z else (Vector2(p.z, -p.y) if d.x > d.z else Vector2(p.x, -p.y))) / TILE)
		ao.append(Vector2(0.97 if n[k].y > -0.5 else 0.5, 0.0))
	var idx: PackedInt32Array = arr[2]
	return [v, n, uv, ao, idx if not idx.is_empty() else PackedInt32Array(range(v.size()))]

static func _flip(sh: Array) -> Array:
	var idx: PackedInt32Array = (sh[4] as PackedInt32Array).duplicate()
	idx.reverse()
	var nn := PackedVector3Array()
	for q: Vector3 in sh[1]: nn.append(-q)
	return [sh[0], nn, sh[2], sh[3], idx]
