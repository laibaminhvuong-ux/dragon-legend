class_name CombatFlourish
extends Node3D
# A melee swing drawn as one brush stroke that races along the arm's path and breaks up. A view-owned container caps
# concurrent instances. "surge": a pair of strokes sweeping round the body.
const SHADER := preload("res://fx/shaders/fx_slash.gdshader")
static var _mat: ShaderMaterial
static var _arcs: Dictionary = {}
var age := 0.0
var duration := 0.2
var kind := "arc"
var strength := 1.0
var meshes: Array[MeshInstance3D] = []

static func material() -> ShaderMaterial:
	if _mat == null: _mat = ShaderMaterial.new(); _mat.shader = SHADER
	return _mat

## A flat arc strip in the XZ plane, middle at +Z, radius 1; UV.x runs along it, UV.y from the inner to the outer edge.
static func arc_mesh(angle: float, width: float, segments := 24) -> ArrayMesh:
	var key := Vector3(angle, width, segments)
	if _arcs.has(key): return _arcs[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in segments + 1:
		var t := float(i) / segments; var a := (t - 0.5) * angle
		for s: float in [0.0, 1.0]:
			st.set_normal(Vector3.UP); st.set_uv(Vector2(t, s))
			st.add_vertex(Vector3(sin(a), 0, cos(a)) * (1.0 - width + s * width))
	_arcs[key] = st.commit()
	return _arcs[key]

static func create(type: String, color: Color, _direction := Vector3.FORWARD) -> CombatFlourish:
	var f := CombatFlourish.new()
	f.kind = type
	f.duration = 0.2 if type == "arc" else 0.36
	for i in 1 if type == "arc" else 2:
		var m := MeshInstance3D.new()
		m.mesh = arc_mesh(2.7 if type == "arc" else 4.4, 0.36)
		m.material_override = material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation = Vector3(0.12, PI * i, 0)
		m.set_instance_shader_parameter("tint", color)
		f.add_child(m); f.meshes.append(m)
	f.tick(0.0)
	return f

func _process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	age += dt
	var p := clampf(age / duration, 0, 1)
	strength = 1.0 - p * p
	for i in meshes.size():
		meshes[i].scale = Vector3.ONE * (lerpf(1.0, 1.2, p) if kind == "arc" else lerpf(0.7, 1.5, p))
		if kind != "arc": meshes[i].position.y = p * 1.3 + i * 0.35
		meshes[i].set_instance_shader_parameter("k", p)
	if age >= duration: queue_free()
