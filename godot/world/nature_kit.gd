class_name WorldNatureKit
extends RefCounted
# Blender-made plants and rocks for every world (tools/blender/world_nature_*.py -> assets/models/nature), painted in the
# world's own colours by one plant shader and one rock shader. WorldProps asks has(kind) first and keeps its code-built
# meshes and scans when the assets are missing.

const DIR := "res://assets/models/nature/"
## Leaf dark, middle, light, then bark dark, light (sRGB).
const PAINT := {
	"broadleaf": [0x31684a, 0x4f8c40, 0x94bc52, 0x4d3431, 0x9d7755],
	"pine": [0x1f4a42, 0x33704c, 0x6ea35c, 0x4a322e, 0x8f6a4c],
	"palm": [0x2c6440, 0x58993c, 0xa8cc52, 0x6d5243, 0xbd9c74],
	"ajisa": [0x1f6a78, 0x3fa3a0, 0x93dcc4, 0x8a8268, 0xd6cda6],
	"ajisa_tall": [0x1d3f94, 0x3472d0, 0x7fbcf0, 0x8a8268, 0xd6cda6],
	"purple_spire": [0x3f2566, 0x7340a0, 0xb77fd2, 0x3d2a3c, 0x7a5a72],
	"dead": [0, 0, 0, 0x57413c, 0xb29a80],
	"crystal": [0x4a63b4, 0x86b4ea, 0xe2f6ff, 0, 0],
	"giant": [0x2c5a44, 0x4d8c46, 0x9cc65c, 0x54413a, 0xa88c68],
	"bush": [0x2f6238, 0x57963a, 0xa6cb56, 0, 0]}
const FAR_FROM := {"giant": 170.0}

static var force_missing := false   # tests: behave as if the assets were not there
static var _meshes: Dictionary = {}

static func has(kind: String) -> bool:
	return not force_missing and (kind == "rock" or PAINT.has(kind)) and ResourceLoader.exists(DIR + "nature.glb") and ResourceLoader.exists(DIR + "leaves.png") and ResourceLoader.exists(WorldTerrain.ROCK_PAINT)

static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		var scene := (load(DIR + "nature.glb") as PackedScene).instantiate()
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[str(n.name)] = (n as MeshInstance3D).mesh
		scene.free()
	return _meshes.get(id)

## A plant's colours in this world: the biome's grass tint shifts green leaves; Nameck keeps its own blues.
static func plant_material(zone: RefCounted, kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/shaders/nature.gdshader")
	m.set_shader_parameter("leaves", load(DIR + "leaves.png"))
	var tint := Color.WHITE
	var t: Variant = (zone.biome.get("tints", {}) as Dictionary).get("grass")
	if t is Array and t.size() >= 3 and kind in ["broadleaf", "bush", "pine", "palm", "giant"]:
		tint = Color(pow(float(t[0]), 1.6), pow(float(t[1]), 1.6), pow(float(t[2]), 1.6))
	var c: Array = PAINT[kind]
	var names := ["leaf_dark", "leaf_mid", "leaf_light", "bark_dark", "bark_light"]
	for i in 5:
		var col := Color.hex((int(c[i]) << 8) | 0xff)
		m.set_shader_parameter(names[i], col * tint if i < 3 else col)
	var r := WorldTerrain.ramp(zone, "grass")
	if kind == "bush" and r[1].g < maxf(r[1].r, r[1].b):   # bushes belong to the blue and violet fields
		for i in 3:
			m.set_shader_parameter(names[i], (r[i] as Color).linear_to_srgb())
	if kind == "crystal":
		m.set_shader_parameter("foot", Color((r[0] as Color).linear_to_srgb(), 0.9))
	m.set_shader_parameter("glow", 0.35 if kind == "crystal" else 0.0)
	m.set_shader_parameter("dabs", 0.7 if kind == "giant" else (1.1 if kind == "crystal" else 2.4))
	return m

static func rock_material(zone: RefCounted) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/shaders/rock.gdshader")
	m.set_shader_parameter("rock_paint", load(WorldTerrain.ROCK_PAINT))
	var t: Variant = (zone.biome.get("tints", {}) as Dictionary).get("rock")
	m.set_shader_parameter("rock_tint", Vector4(float(t[0]), float(t[1]), float(t[2]), 1.0) if t is Array and t.size() >= 3 else Vector4.ONE)
	var c := WorldTerrain.ramp(zone, "grass").map(func(q: Color) -> Vector3: return Vector3(q.r, q.g, q.b))
	m.set_shader_parameter("cap_ramp", Basis(c[0], c[1], c[2]))
	m.set_shader_parameter("cap", 0.85 if float(zone.biome.get("grass", 1.0)) > 0.3 else 0.0)
	var snowy := WorldTerrain.snow_regions(zone)
	m.set_shader_parameter("snow_regions", snowy)
	m.set_shader_parameter("snow_region_count", 4 if WorldTerrain.has_snow(snowy) else 0)
	return m

## Plants in small tiles: the full model near, a light one of the same outline beyond.
static func plants(root: Node3D, zone: RefCounted, items: Array, kind: String, far: float) -> void:
	var mat := plant_material(zone, kind)
	var swap: float = FAR_FROM.get(kind, 95.0 if kind != "bush" else 60.0)
	var by: Array = [[], [], []]
	for i in items.size():
		by[int(items[i].get("variant", i)) % 3].append(items[i])
	for v in 3:
		var tiles := WorldProps._tiles(by[v], 64.0)
		for key: Vector2i in tiles:
			var mid := Vector3((key.x + 0.5) * 64.0, float(tiles[key][0].y), (key.y + 0.5) * 64.0)
			var xfs: Array[Transform3D] = []
			for t: Dictionary in tiles[key]:
				var b := Basis(Vector3.UP, float(t.get("rot", 0.0))).scaled(Vector3.ONE * float(t.get("scale", 1.0)))
				xfs.append(Transform3D(b, Vector3(t.x, t.y, t.z) - mid))
			for light in [false, true]:
				var mmi := WorldProps._multi("%s_%d_%d_%d%s" % [kind, v, key.x, key.y, "_far" if light else ""], mesh(kind + str(v) + ("_far" if light else "")), xfs, far if light else swap, not light)
				mmi.position = mid
				mmi.material_override = mat
				mmi.visibility_range_end_margin = 0.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				if light:
					mmi.visibility_range_begin = swap
				root.add_child(mmi)
