class_name FxScreen
extends CanvasLayer
# Full-screen accents under the UI: the impact frame of a finisher and radial speed lines. The rect is hidden (free)
# unless one plays. Every full-screen flash in the game asks allow_flash() first: never more than MAX_FLASHES in any
# second, and none at all with the "Reduce flashes" setting.

const SHADER := preload("res://fx/shaders/fx_screen.gdshader")
const MAX_FLASHES := 2         # per second; the photosensitivity limit is 3
const IMPACT_GAP := 900        # ms between two impact frames, so they stay special
const IMPACT_TIME := 0.075
static var _flashes: Array[int] = []
static var _last_impact := -100000

var rect: ColorRect
var mat: ShaderMaterial
var camera: Camera3D
var _impact := 0.0
var _lines := 0.0
var _step := 0.0

static func reduced() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root.has_node("Settings") and bool(tree.root.get_node("Settings").get_value("reduceFlashes"))

## Whether a full-screen flash may play now (and counts it). `ms` is a parameter for the tests.
static func allow_flash(ms := -1) -> bool:
	if ms < 0: ms = Time.get_ticks_msec()
	while not _flashes.is_empty() and (ms - _flashes[0] > 1000 or _flashes[0] > ms): _flashes.pop_front()
	if reduced() or _flashes.size() >= MAX_FLASHES: return false
	_flashes.append(ms)
	return true

func _init() -> void:
	name = "FxScreen"
	layer = 0
	mat = ShaderMaterial.new(); mat.shader = SHADER
	rect = ColorRect.new()
	rect.material = mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	add_child(rect)

func _aim(world: Vector3) -> bool:
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not is_inside_tree(): return false
	if camera.is_position_behind(world): return false
	var size := get_viewport().get_visible_rect().size
	mat.set_shader_parameter("centre", camera.unproject_position(world) / size)
	mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	mat.set_shader_parameter("seed", randf() * 10.0)
	return true

## One high-contrast drawing of the hit. Returns whether it played.
func impact(world: Vector3, tint: Color) -> bool:
	var ms := Time.get_ticks_msec()
	if ms - _last_impact < IMPACT_GAP or not _aim(world) or not allow_flash(ms): return false
	_last_impact = ms
	mat.set_shader_parameter("tint", tint)
	_impact = IMPACT_TIME
	return true

## Radial speed lines round a point for a moment (no flash: they only touch the edges of the picture).
func speed(world: Vector3, amount: float) -> void:
	if reduced(): amount *= 0.5
	if amount > _lines and _aim(world): _lines = amount

func update(dt: float) -> void:
	_impact -= dt
	_lines = maxf(0.0, _lines - dt * 2.6)
	_step -= dt
	rect.visible = dt > 0.0 and (_impact > 0.0 or _lines > 0.02)   # never frozen on screen by the pause menu
	if not rect.visible: return
	if _step <= 0.0 and _impact <= 0.0:   # redrawn 12 times a second
		_step = 1.0 / 12.0
		mat.set_shader_parameter("seed", randf() * 10.0)
	mat.set_shader_parameter("impact", 1.0 if _impact > 0.0 else 0.0)
	mat.set_shader_parameter("lines", _lines)
