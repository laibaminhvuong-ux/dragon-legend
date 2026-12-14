class_name StyleBar
extends Control
# A bar drawn by the active UiStyle (HP, ki cells, XP, boss). Damage leaves a pale trail that holds TRAIL_HOLD s
# and then runs down to the value; an HP bar under LOW pulses. A boss bar shows phase ticks, and break_phase()
# plays the phase break: a short shake, an accent flash and the lost chunk shattering into falling shards.

const TRAIL_HOLD := 0.35
const TRAIL_SPEED := 0.8     # trail run-down, bar fractions per second
const LOW := 0.25
const SHAKE_TIME := 0.3
const SHARD_LIFE := 0.9
var kind := "hp"
var cells := 0               # > 0: drawn as that many ki cells
var ticks: Array = []        # phase marks, fractions 0..1
var value := 1.0: set = set_value
var ghost := 1.0             # trail end (>= value while the trail shows)
var breaks := 0              # phase breaks played (tests)
var _hold := 0.0
var _t := 0.0
var _shake := 0.0
var _flash := 0.0
var _shards: Array = []      # {pts (local), pos, vel, rot, spin, life}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v < value:
		ghost = maxf(ghost, value)
		_hold = TRAIL_HOLD
	ghost = maxf(ghost, v)
	if v != value:
		queue_redraw()
	value = v

## Jumps to v with no trail (first fill, respawn).
func snap(v: float) -> void:
	value = v
	ghost = value
	queue_redraw()

func is_low() -> bool:
	return kind == "hp" and value > 0.0 and value < LOW

func animating() -> bool:
	return ghost > value or _shake > 0.0 or _flash > 0.0 or not _shards.is_empty() or is_low()

## Advances the trail and effects by dt (called from _process; tests call it directly).
func step(dt: float) -> void:
	_t += dt
	if ghost > value:
		var run := maxf(0.0, dt - _hold)   # the part of dt after the hold ends
		_hold = maxf(0.0, _hold - dt)
		ghost = move_toward(ghost, value, TRAIL_SPEED * run)
	_shake = maxf(0.0, _shake - dt)
	_flash = maxf(0.0, _flash - dt * 2.5)
	for s: Dictionary in _shards:
		s.life -= dt
		s.vel += Vector2(0, 700) * dt
		s.pos += s.vel * dt
		s.rot += s.spin * dt
	_shards = _shards.filter(func(s: Dictionary) -> bool: return s.life > 0.0)

func _process(dt: float) -> void:
	if animating():
		step(dt)
		self_modulate = Color(1, 1, 1).lerp(Color(1.4, 1.25, 1.25), 0.5 + 0.5 * sin(_t * 7.0)) if is_low() else Color.WHITE
		queue_redraw()
	elif self_modulate != Color.WHITE:
		self_modulate = Color.WHITE

## Boss phase break: the bar between the new phase mark `at` and the previous mark `from` cracks off.
func break_phase(at: float, from := 1.0) -> void:
	breaks += 1
	_shake = SHAKE_TIME
	_flash = 0.7
	var r := Rect2(Vector2.ZERO, size)
	var x0 := r.size.x * clampf(at, 0.0, 1.0)
	var x1 := r.size.x * clampf(maxf(from, at + 0.05), 0.0, 1.0)
	var n := 6
	var rng := RandomNumberGenerator.new()
	rng.seed = breaks
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var b := lerpf(x0, x1, float(i + 1) / n)
		var mid := Vector2((a + b) * 0.5, r.size.y * 0.5)
		var cut := rng.randf_range(-0.3, 0.3) * (b - a)
		var pts := PackedVector2Array([Vector2(a, 0), Vector2(b + cut, 0), Vector2(b - cut, r.size.y), Vector2(a, r.size.y)])
		for k in pts.size():
			pts[k] -= mid
		_shards.append({"pts": pts, "pos": mid, "vel": Vector2(rng.randf_range(-90, 90), rng.randf_range(-220, -80)),
			"rot": 0.0, "spin": rng.randf_range(-7, 7), "life": SHARD_LIFE})
	queue_redraw()

func _draw() -> void:
	var s := UiKit.style
	var r := Rect2(Vector2.ZERO, size)
	if _shake > 0.0:
		draw_set_transform(Vector2(sin(_t * 95.0) * 5.0 * _shake / SHAKE_TIME, 0))
	if cells > 0:
		s.draw_cells(self, r, value * cells, cells)
	else:
		s.draw_bar(self, r, value, ghost, kind, is_low(), ticks)
	if _flash > 0.0:
		draw_rect(r.grow(3), Color(s.c.accent, _flash * 0.6))
	draw_set_transform(Vector2.ZERO)
	for sh: Dictionary in _shards:
		var col := Color(s.c.boss if kind == "boss" else s.c.accent, clampf(sh.life / SHARD_LIFE, 0.0, 1.0))
		var tr := Transform2D(float(sh.rot), sh.pos as Vector2)
		draw_colored_polygon(tr * (sh.pts as PackedVector2Array), col)
		var o: PackedVector2Array = tr * (sh.pts as PackedVector2Array); o.append(o[0])
		draw_polyline(o, Color(s.c.rim, col.a), 1.0)
