class_name Aura
extends Node3D
# Transformation auras (port of the JS aura): two shells of rising, flickering flame hugging the body (drawn only
# at their silhouette, so the fighter stays clear), optional lightning that crackles around the body (sparks 1 or 2)
# and rising glitter (motes). Looks come from form_looks / kaioken / KI_CHARGE_LOOK. Sits at a model's feet; call
# update(dt) every frame. A transformation (flare) also throws a ground ring and lights the fighter's rim.
# style "ice" (Winter Festival crystal giant): no flame shells; a slow ring of standing ice crystals round the body
# and a frost ring on the ground (fx/shaders/ice_crystal.gdshader: spin and breath on the GPU, no per-frame script),
# both hidden beyond ICE_RANGE.

const SHELL := preload("res://fx/shaders/aura.gdshader")
const GLOW := preload("res://fx/shaders/glow_point.gdshader")
const BOLT := preload("res://fx/shaders/bolt.gdshader")
const SEG := 5
const BOLT_WIDTH := 0.012   # m, half width of a lightning ribbon
const RIM_GLOW := 30.0     # body rim light in the aura colour while transformed (outfit_body rim_color)
const ICE_RANGE := 120.0   # m: the ice aura's crystals and frost ring are not drawn further away
static var _sphere: SphereMesh
static var _shell_mat: ShaderMaterial

var look: Dictionary
var t := 0.0
var burst := 1.0
var outer: MeshInstance3D
var inner: MeshInstance3D
var bolts: MeshInstance3D
var motes: CPUParticles3D
var ice_crystals: MeshInstance3D   # style "ice" only
var frost_ring: MeshInstance3D
var _bolt_clock := 0.0
var _rng := RandomNumberGenerator.new()
var _rim_mat: ShaderMaterial   # the fighter body material whose rim this aura lights (flare), restored on removal
var _rim_prev: Variant

static func create(l: Dictionary) -> Aura:
	var a := Aura.new()
	a.name = "Aura"
	a.look = l
	a._build()
	return a

static func hx(v: Variant) -> Color:
	return Color.hex((int(v) << 8) | 0xff)

func _build() -> void:
	if _sphere == null:
		_sphere = SphereMesh.new(); _sphere.radius = 1.0; _sphere.height = 2.0; _sphere.radial_segments = 40; _sphere.rings = 32
		_shell_mat = ShaderMaterial.new(); _shell_mat.shader = SHELL
	t = _rng.randf() * 10.0
	if look.get("style", "") == "ice":
		_build_ice()
	else:
		outer = _shell(1.0, 1.0, false)
		inner = _shell(0.84, 0.45, true)
	if int(look.get("sparks", 0)) > 0:
		bolts = MeshInstance3D.new()
		bolts.mesh = ImmediateMesh.new()
		var m := ShaderMaterial.new(); m.shader = BOLT
		m.set_shader_parameter("tint", hx(look.get("sparkColor", 0xcfe8ff)))
		m.set_shader_parameter("width", BOLT_WIDTH)
		bolts.material_override = m
		bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolts.extra_cull_margin = 2.0
		add_child(bolts)
	if look.get("motes") != null:
		motes = CPUParticles3D.new()
		motes.amount = 36
		motes.lifetime = 2.4
		motes.preprocess = 2.4
		motes.local_coords = true
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		motes.emission_ring_axis = Vector3.UP
		motes.emission_ring_radius = 0.65
		motes.emission_ring_inner_radius = 0.3
		motes.emission_ring_height = 0.2
		motes.direction = Vector3.UP
		motes.spread = 8.0
		motes.gravity = Vector3.ZERO
		motes.initial_velocity_min = 0.4
		motes.initial_velocity_max = 1.2
		var q := QuadMesh.new(); q.size = Vector2(0.06, 0.06)
		var m := ShaderMaterial.new(); m.shader = GLOW
		m.set_shader_parameter("tint", hx(look.motes))
		q.material = m
		motes.mesh = q
		motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(motes)
	update(0.0)

## Ice aura: crystals standing round the body that turn slowly, and a breathing frost ring on the ground.
func _build_ice() -> void:
	var s := float(look.get("size", 1.0))
	var c := hx(look.get("color", 0x8adcff))
	ice_crystals = MeshInstance3D.new()
	ice_crystals.name = "IceCrystals"
	ice_crystals.mesh = Parts._mesh("aura_ice_crystals", func(g: Geo) -> void:
		for i in 14:
			var a := float(i) / 14.0 * TAU
			var r := 0.62 + 0.08 * float(i % 3)
			var lean := Vector3(cos(a) * 0.25, 1.0, sin(a) * 0.25)
			g.spike(Vector3(cos(a) * r, 0.0, sin(a) * r), 0.22 + 0.2 * float(i % 2) + 0.12 * float(i % 5 == 0), 0.045, lean)
			if i % 2 == 0:   # floating shards higher up
				g.spike(Vector3(cos(a + 0.2) * 0.55, 0.7 + 0.5 * float(i % 4 == 0), sin(a + 0.2) * 0.5), 0.14, 0.025, Vector3(cos(a), 2.0, sin(a))))
	ice_crystals.scale = Vector3.ONE * s / 0.62
	_ice_piece(ice_crystals, c, 0.25, 0.8)
	frost_ring = MeshInstance3D.new()
	frost_ring.name = "FrostRing"
	var disc := PlaneMesh.new(); disc.size = Vector2(2.0, 2.0)
	frost_ring.mesh = disc
	frost_ring.position.y = 0.02
	frost_ring.scale = Vector3.ONE * 1.25 * s / 0.62
	_ice_piece(frost_ring, c, 0.0, 0.85)
	frost_ring.set_instance_shader_parameter("ring", 1.0)

func _ice_piece(mi: MeshInstance3D, c: Color, spin: float, alpha: float) -> void:
	mi.material_override = XmasParts.crystal_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = ICE_RANGE
	add_child(mi)
	mi.set_instance_shader_parameter("tint", c)
	mi.set_instance_shader_parameter("spin", spin)
	mi.set_instance_shader_parameter("alpha", alpha)

func _shell(scale_k: float, intensity: float, is_core: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	mi.material_override = _shell_mat
	var s := float(look.get("size", 1.0))
	mi.scale = Vector3(0.47 * s * scale_k, 0.98 * s * scale_k, 0.38 * s * scale_k)   # close round the body: less overdraw
	mi.position.y = 0.9
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.5   # the vertex shader stretches it past its bounds
	mi.sorting_offset = 1.0
	add_child(mi)
	var c: Color = hx(look.get("core", 0xffffff)) if is_core else hx(look.get("color", 0xffd24a))
	mi.set_instance_shader_parameter("color", c)
	mi.set_instance_shader_parameter("core", hx(look.get("core", 0xffffff)))
	mi.set_instance_shader_parameter("intensity", intensity)
	mi.set_instance_shader_parameter("flicker", float(look.get("flicker", 0.8)))
	mi.set_instance_shader_parameter("calm", 1.0 if look.get("style", "") == "calm" else 0.0)
	return mi

func set_color(hex: int) -> void:
	look["color"] = hex
	if outer != null:
		outer.set_instance_shader_parameter("color", hx(hex))

## A flare, as at the moment of transforming: the shells swell, a ring runs out over the ground (in the tree only,
## a one-shot Burst that frees itself) and the fighter's body gets a rim light in the aura colour until this aura goes.
func flare() -> void:
	burst = 1.0
	var c := hx(look.get("color", 0xffd24a))
	if is_inside_tree():
		Burst.spawn(self, Vector3(0, 0.05, 0), c, float(look.get("size", 1.0)), true)
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	if n != null and _rim_mat == null and (n as Fighter).material != null:
		_rim_mat = (n as Fighter).material
		_rim_prev = _rim_mat.get_shader_parameter("rim_color")
		var hdr := (c.srgb_to_linear() * RIM_GLOW).linear_to_srgb()   # HDR: the shader draws rim_color * rim * 0.06
		hdr.a = 1.0
		_rim_mat.set_shader_parameter("rim_color", hdr)

func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPARENTED and _rim_mat != null:
		_rim_mat.set_shader_parameter("rim_color", _rim_prev)
		_rim_mat = null

func update(dt: float) -> void:
	t += dt
	burst = maxf(0.0, burst - dt * 1.8)
	for mi in [outer, inner]:
		if mi == null: continue
		mi.set_instance_shader_parameter("time", t)
		mi.set_instance_shader_parameter("burst", burst * burst)
	if bolts != null and bolts.is_visible_in_tree():
		_bolt_clock -= dt
		if _bolt_clock <= 0.0:
			_bolt_clock = 0.05 + _rng.randf() * 0.05
			_redraw_bolts()

func _redraw_bolts() -> void:
	var im: ImmediateMesh = bolts.mesh
	im.clear_surfaces()
	var n := (2 + (1 if _rng.randf() < 0.5 else 0)) if int(look.get("sparks", 0)) >= 2 else (1 if _rng.randf() < 0.45 else 0)
	if n == 0:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)   # short, thick crackles: camera-facing ribbons (bolt.gdshader)
	for b in n:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * 0.24, 0.3 + _rng.randf() * 1.4, sin(a) * 0.19)
		var d := Vector3(cos(a) * 0.02, (_rng.randf() - 0.5) * 0.1, sin(a) * 0.02)
		for s in SEG:
			var q := p + d + Vector3((_rng.randf() - 0.5) * 0.06, (_rng.randf() - 0.5) * 0.08, (_rng.randf() - 0.5) * 0.06)
			var w := 1.0 - float(s) / SEG * 0.6   # thinner towards the end
			for k: Array in [[p, -1.0], [p, 1.0], [q, 1.0], [p, -1.0], [q, 1.0], [q, -1.0]]:
				im.surface_set_normal(q - p); im.surface_set_uv(Vector2(k[1], w)); im.surface_add_vertex(k[0])
			p = q
	im.surface_end()

func dispose() -> void:
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()
