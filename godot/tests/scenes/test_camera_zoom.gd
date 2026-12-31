extends TestCase
# Mouse-wheel zoom (user request, 2026-11-04): the follow camera moves in and out, eases, stays in range.

class Flat extends RefCounted:
	func height_at(_x: float, _z: float) -> float:
		return 0.0

func _cam() -> FollowCamera:
	var c := Camera3D.new()
	return FollowCamera.new(c, Flat.new(), Fighter.Tables().camera if not Fighter.Tables().camera.is_empty() else {"pitch": 0.25, "minPitch": -0.6,
		"maxPitch": 1.2, "distance": 6, "height": 1.6, "followRate": 18, "clearance": 0.4, "lockHeight": 1.1, "lockTurnRate": 8,
		"lockDistanceScale": 0.55, "maxLockDistance": 12})

func _dist(f: FollowCamera) -> float:
	for i in 120:
		f.update(Vector3.ZERO, 1.0 / 60.0)
	return f.cam.position.distance_to(Vector3(0, float(f.C.height), 0))

func test_wheel_zooms_in_and_out() -> void:
	var f := _cam()
	var base := _dist(f)
	f.add_zoom(-3)
	var closer := _dist(f)
	ok(closer < base * 0.85, "wheel up moves closer (%.2f -> %.2f)" % [base, closer])
	f.add_zoom(6)
	ok(_dist(f) > base * 1.15, "wheel down moves away")
	f.cam.free()

func test_zoom_is_clamped() -> void:
	var f := _cam()
	f.add_zoom(-100)
	near(f.zoom_target, FollowCamera.ZOOM_MIN, 1e-6, "can't zoom into the head")
	f.add_zoom(200)
	near(f.zoom_target, FollowCamera.ZOOM_MAX, 1e-6, "can't zoom out forever")
	f.cam.free()

func test_zoom_eases() -> void:
	var f := _cam()
	f.update(Vector3.ZERO, 1.0 / 60.0)
	f.add_zoom(-4)
	f.update(Vector3.ZERO, 1.0 / 60.0)
	ok(f.zoom > f.zoom_target + 0.05, "eases toward the target instead of jumping")
	f.cam.free()

## A flat field with a 20 m block (a roof) between x = 60 and x = 140.
class Roof extends RefCounted:
	func height_at(_x: float, _z: float) -> float:
		return 0.0
	func ground_at(x: float, _z: float) -> float:
		return 20.0 if x > 60.0 and x < 140.0 else 0.0

func test_transfer_glide_eases_over_the_ground_and_lands_on_the_framing() -> void:
	var tmp := _cam()
	var c := Camera3D.new()
	var f := FollowCamera.new(c, Roof.new(), tmp.C)
	tmp.cam.free()
	f.glide()
	ok(not f.gliding(), "before the first frame (a new map): no glide, the cut stays")
	for i in 30:
		f.update(Vector3.ZERO, 1.0 / 60.0)
	var start := c.position
	var goal := Vector3(200, 0, 0)
	f.glide()
	ok(f.gliding())
	var xs: Array = []
	for i in 9:   # 0.15 s: half way
		f.update(goal, 1.0 / 60.0)
		xs.append(c.position.x)
	ok(c.position.x > start.x + 40.0 and c.position.x < goal.x - 40.0, "mid-glide between the two spots (x %.1f)" % c.position.x)
	ok(c.position.y >= 21.4, "above the roof under it (y %.1f)" % c.position.y)
	ok(xs[1] - xs[0] < xs[8] - xs[7], "eases in")
	for i in 12:
		f.update(goal, 1.0 / 60.0)
	ok(not f.gliding(), "0.3 s")
	var settled := FollowCamera.new(Camera3D.new(), Roof.new(), f.C)
	settled.set_yaw(f.yaw)
	settled.update(goal, 1.0 / 60.0)
	ok(c.position.distance_to(settled.cam.position) < 0.6, "ends on the normal framing")
	settled.cam.free()
	c.free()

## Where a point lands on screen, -1 .. 1 from bottom to top (60 degree lens, as in play).
func _screen_y(f: FollowCamera, at: Vector3) -> float:
	var v := f.cam.transform.affine_inverse() * at
	return v.y / -v.z / tan(deg_to_rad(30.0))

func _locked(foe: Vector3, size: float, scale := 1.0) -> FollowCamera:
	var f := _cam()
	f.zoom = 1.0; f.zoom_target = 1.0
	for i in 240:
		f.update(Vector3.ZERO, 1.0 / 60.0, foe, scale, size)
	return f

func test_lock_on_frames_a_giant_from_head_to_the_players_feet() -> void:
	var size := 3.2 * GreatApe.VISUAL_SCALE
	for gap: float in [3.0, 9.0]:
		for scale: float in [1.0, 3.2]:   # as a fighter, and as an ape too
			var f := _locked(Vector3(0, 0, gap), size, scale)
			ok(_screen_y(f, Vector3(0, 2.2 * size + 0.4, gap)) < 1.0, "the giant's health bar is in view (%.2f, gap %d, scale %.1f)" % [_screen_y(f, Vector3(0, 2.2 * size + 0.4, gap)), gap, scale])
			ok(_screen_y(f, Vector3.ZERO) > -0.9, "so are the player's feet (%.2f)" % _screen_y(f, Vector3.ZERO))
			f.cam.free()

func test_normal_fights_keep_their_framing() -> void:
	var a := _locked(Vector3(0, 0, 4), 1.0)
	var b := _locked(Vector3(0, 0, 4), 1.5)   # a big fighter is no giant
	ok(a.cam.transform.is_equal_approx(b.cam.transform), "same camera below giant size")
	for i in 240:
		b.update(Vector3.ZERO, 1.0 / 60.0, Vector3(0, 0, 4), 1.0, 4.8)
	ok(not a.cam.transform.is_equal_approx(b.cam.transform), "a transformation into a giant moves it")
	for i in 600:
		b.update(Vector3.ZERO, 1.0 / 60.0, Vector3(0, 0, 4), 1.0, 1.0)
	ok(a.cam.transform.is_equal_approx(b.cam.transform), "and it comes back afterwards")
	a.cam.free(); b.cam.free()

## No lock-on: `foe` is only near; the camera must not turn to it.
func _free(foe: Variant, size := 1.0) -> FollowCamera:
	var f := _cam()
	f.zoom = 1.0; f.zoom_target = 1.0
	f.set_yaw(0.0)   # looking towards +z
	for i in 240:
		f.update(Vector3.ZERO, 1.0 / 60.0, null, 1.0, size, foe)
	return f

func test_free_camera_frames_a_giant_from_head_to_feet() -> void:
	var size := 3.2 * GreatApe.VISUAL_SCALE
	for foe: Vector3 in [Vector3(0, 0, 3), Vector3(0, 0, 9), Vector3(0, 0, 18), Vector3(4, 0, 6)]:
		var f := _free(foe, size)
		var head := _screen_y(f, foe + Vector3(0, 2.2 * size + 0.4, 0))
		ok(head < 1.0, "head in view (%.2f at %s)" % [head, foe])
		ok(_screen_y(f, foe) > -1.0 and _screen_y(f, Vector3.ZERO) > -1.0, "both pairs of feet too (%.2f / %.2f at %s)" % [_screen_y(f, foe), _screen_y(f, Vector3.ZERO), foe])
		near(f.yaw, 0.0, 1e-6, "the view is not turned")
		f.cam.free()

func test_free_camera_ignores_what_it_should_not_frame() -> void:
	var size := 3.2 * GreatApe.VISUAL_SCALE
	var plain := _free(null)
	for row: Array in [[Vector3(0, 0, 4), 1.0, "a person"], [Vector3(0, 0, -6), size, "a giant behind"], [Vector3(20, 0, 4), size, "a giant off to the side"], [Vector3(0, 0, 80), size, "a far giant"]]:
		var f := _free(row[0], row[1])
		ok(f.cam.transform.is_equal_approx(plain.cam.transform), "%s leaves the camera alone" % row[2])
		f.cam.free()
	var g := _free(Vector3(0, 0, 6), size)
	for i in 600:
		g.update(Vector3.ZERO, 1.0 / 60.0)
	ok(g.cam.transform.is_equal_approx(plain.cam.transform), "and it comes back once the giant is gone")
	g.cam.free(); plain.cam.free()
