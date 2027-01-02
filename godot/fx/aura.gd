class_name Aura
extends Node3D
# Transformation / charge auras, drawn like cel animation: a flame flipbook (12 drawings a second, hard colour bands) on a
# card behind the fighter and a second one in front that shows only the feet licks, so the body stays readable; wisps
# that tear off and rise, lifted pebbles and a dust ring while charging, optional lightning (sparks 1 or 2) and rising
# glitter (motes), and a soft light on the ground. Looks come from form_looks / kaioken / KI_CHARGE_LOOK. Sits at a
# model's feet; call update(dt) every frame. "calm" styles use their own smooth, slow sheet. flare(): transforming.
# style "ice" (Winter Festival crystal giant): no flame; a slow ring of standing ice crystals round the body
# and a frost ring on the ground (fx/shaders/ice_crystal.gdshader: spin and breath on the GPU, no per-frame script),
# both hidden beyond ICE_RANGE.

const SHELL := preload("res://fx/shaders/fx_aura.gdshader")
const FLAME := preload("res://assets/fx/fx_aura.png")
const FLAME_CALM := preload("res://assets/fx/fx_aura_calm.png")
const GLOW := preload("res://fx/shaders/glow_point.gdshader")
const BOLT := preload("res://fx/shaders/bolt.gdshader")
const SEG := 5
const BOLT_WIDTH := 0.014   # m, half width of a lightning ribbon
const RIM_GLOW := 30.0     # body rim light in the aura colour while transformed (outfit_body rim_color)
const ICE_RANGE := 120.0   # m: the ice aura's crystals and frost ring are not drawn further away
const LOOSE_RANGE := 30.0  # m from the camera: wisps, pebbles, dust
static var _card: QuadMesh
static var _shell_mat: ShaderMaterial
static var _calm_mat: ShaderMaterial

var look: Dictionary
var t := 0.0
var burst := 1.0
var outer: MeshInstance3D   # the flame behind the body
var inner: MeshInstance3D   # licks in front of it
var glow_light: OmniLight3D
var _loose_clock := 0.0
var _dust_clock := 0.0
var bolts: MeshInstance3D
var running: AuraBolts      # look.bolts: lightning that runs round the whole body (fx/aura_bolts.gd)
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
	if _card == null:
		_card = QuadMesh.new(); _card.size = Vector2(2.2, 4.4); _card.center_offset = Vector3(0, 2.0, 0)
		_shell_mat = ShaderMaterial.new(); _shell_mat.shader = SHELL; _shell_mat.set_shader_parameter("sheet", FLAME)
		_calm_mat = ShaderMaterial.new(); _calm_mat.shader = SHELL; _calm_mat.set_shader_parameter("sheet", FLAME_CALM)
		_calm_mat.set_shader_parameter("cells", Vector2(4, 2))
	t = _rng.randf() * 10.0
	if look.get("style", "") == "ice":
		_build_ice()
	else:
		outer = _shell(false)
		inner = _shell(true)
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

func _shell(front: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _card
	mi.material_override = _calm_mat if look.get("style", "") == "calm" else _shell_mat
	mi.scale = Vector3.ONE * float(look.get("size", 1.0)) * 0.94
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0   # the vertex shader turns it to the camera
	mi.sorting_offset = 1.0 if front else -1.0
	add_child(mi)
	mi.set_instance_shader_parameter("color", hx(look.get("color", 0xffd24a)))
	mi.set_instance_shader_parameter("core", hx(look.get("core", 0xffffff)))
	mi.set_instance_shader_parameter("front", 1.0 if front else 0.0)
	mi.set_instance_shader_parameter("flicker", float(look.get("flicker", 0.8)))
	return mi

func set_color(hex: int) -> void:
	look["color"] = hex
	for mi in [outer, inner]:
		if mi != null: mi.set_instance_shader_parameter("color", hx(hex))

## A flare, as at the moment of transforming: the flame swells, light gathers and breaks out in a flash and shockwaves
## (in the tree only, drawn by FxPool) and the fighter's body gets a rim light in the aura colour until this aura goes.
func flare() -> void:
	burst = 1.0
	var c := hx(look.get("color", 0xffd24a))
	var pool := FxPool.of(self)
	if pool != null and is_visible_in_tree():
		pool.transform_burst(global_position, c, float(look.get("size", 1.0)) * global_basis.get_scale().y)
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	if n != null and running == null and int(look.get("bolts", 0)) > 0:
		running = AuraBolts.create(n as Fighter, int(look.bolts), hx(look.get("sparkColor", 0xcfe8ff)))
		add_child(running)
	if n != null and _rim_mat == null and (n as Fighter).material != null:
		_rim_mat = (n as Fighter).material
		_rim_prev = _rim_mat.get_shader_parameter("rim_color")
		_light_rim()

## The player hides or shows the aura of a form: everything in it and its light on the body.
func set_shown(on: bool) -> void:
	visible = on
	if _rim_mat != null: _light_rim()

func _light_rim() -> void:
	var hdr := (hx(look.get("color", 0xffd24a)).srgb_to_linear() * RIM_GLOW).linear_to_srgb()   # HDR: the shader draws rim_color * rim * 0.06
	hdr.a = 1.0
	_rim_mat.set_shader_parameter("rim_color", hdr if visible else _rim_prev)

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
	if outer != null and dt > 0.0 and is_inside_tree() and is_visible_in_tree():
		_loose(dt)
	if bolts != null and bolts.is_visible_in_tree():
		_bolt_clock -= dt
		if _bolt_clock <= 0.0:
			_bolt_clock = 0.05 + _rng.randf() * 0.05
			_redraw_bolts()
	if running != null and visible:
		running.update(dt)

## What leaves the aura: wisps, and while charging (or just after a flare) pebbles and dust. Near the camera only.
func _loose(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var pool := FxPool.of(self)
	if pool == null or cam == null: return
	var at := global_position
	if cam.global_position.distance_squared_to(at) > LOOSE_RANGE * LOOSE_RANGE: return
	var c := hx(look.get("color", 0xffd24a))
	var charging := name == &"ChargeAura"
	if glow_light == null and pool.quality != "low":
		glow_light = OmniLight3D.new()
		glow_light.shadow_enabled = false; glow_light.light_specular = 0.0; glow_light.light_color = c
		glow_light.omni_range = 4.5; glow_light.position = Vector3(0, 0.7, 0)
		glow_light.distance_fade_enabled = true; glow_light.distance_fade_begin = 20.0; glow_light.distance_fade_length = 10.0
		add_child(glow_light)
	if glow_light != null:
		glow_light.light_energy = (1.0 if charging else 0.6) * (0.85 + 0.15 * sin(floor(t * 12.0) * 2.4)) + burst * 1.5
	_loose_clock -= dt
	if _loose_clock <= 0.0:
		var calm: bool = look.get("style", "") == "calm"
		_loose_clock = (0.07 if charging or burst > 0.2 else (0.4 if calm else 0.17)) / pool.density
		var s := global_basis.get_scale().y * float(look.get("size", 1.0))
		var a := _rng.randf() * TAU
		pool.wisp(at + Vector3(cos(a) * 0.5, _rng.randf_range(0.2, 1.7), sin(a) * 0.5) * s, _rng.randf_range(0.28, 0.5) * s, c, 2.4 * s)
		if (charging or burst > 0.2) and pool.near_ground(at, 0.8): pool.pebbles(at, 1, 1.2 * s)
	_dust_clock -= dt
	if charging and _dust_clock <= 0.0 and pool.near_ground(at, 0.8):
		_dust_clock = 0.42
		pool.dust_ring(at, 1.1, 0.7, 6)
		pool.ring(at + Vector3.UP * 0.05, Vector3.UP, 0.9, 3.6, 0.5, c.lightened(0.2))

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
