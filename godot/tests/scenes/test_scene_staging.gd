extends "res://tests/rules/game_case.gd"
# Task C: staged cutscenes never walk anyone through the map. Every story scene and every boss fight scene is played
# headless on Tournament Island (ring, hall, stands) from several spots: each frame, every grounded actor stands on
# the game's own floor (ground_at, within 5 cm), never inside a collider or a wall-high ledge, and the camera is never
# inside a collider or below a floor.
const Scenes = preload("res://rules/cutscene_rules.gd")
const DT := 1.0 / 20.0

class Host extends RefCounted:
	var game: RuleGame
	var spots: Dictionary = {}
	func fighter_for(_id: String) -> Fighter: return null
	func entity_for(id: String) -> Dictionary: return game.player if id == "you" else {}
	func actor(id: String) -> Dictionary:
		if id == "you": return {"pos": game.player.pos, "scale": 1.0}
		if spots.has(id): return {"pos": spots[id], "scale": 1.0}
		return {}

func _game() -> RuleGame:
	var schema := RuleSchema.new()
	var slot: Dictionary = schema.new_slot(schema.default_look("Human"), 1000)
	slot.zone = "tournament_island"
	var g := RuleGame.new(0, slot, Recorder.new())
	g.zone.ensure_landmark_collision()
	return g

func _feet(z: RuleZone, x: float, zz: float, y := INF) -> Vector3:
	return Vector3(x, z.ground_at(x, zz, y), zz)

## Plays one scene to the end (lines advance on their own); returns the number of bad frames (and reports the first).
func _play(host: Host, sc: Dictionary, label: String) -> int:
	var stage := SceneStage.new()
	stage.setup(sc, host.actor, host)
	var cam := Camera3D.new()
	var bad := 0
	var z: RuleZone = host.game.zone
	for i in 600:
		if not stage.line.is_empty() and i % 10 == 0: stage.advance_line()
		var running := stage.tick(DT)
		if not running and stage.line.is_empty(): break
		stage.drive(cam, DT)
		for a: Dictionary in stage.cast.values():
			var p: Vector3 = a.pos
			var floor_y: float = z.ground_at(p.x, p.z, p.y + 0.6)
			var wrong: bool = (not a.air and absf(p.y - floor_y) > 0.05) or stage.blocked(p.x, p.z, p.y)
			if wrong:
				if bad == 0: ok(false, "%s: %s at %s (floor %.2f) inside geometry or off the floor" % [label, a.id, p, floor_y])
				bad += 1
		if stage.camera_inside(stage._cam_pos):
			if bad == 0: ok(false, "%s: camera inside geometry at %s" % [label, stage._cam_pos])
			bad += 1
	stage.finish(true)
	stage.free()
	cam.free()
	return bad

func test_every_scene_keeps_actors_and_camera_out_of_geometry() -> void:
	var g := _game()
	var z: RuleZone = g.zone
	var host := Host.new(); host.game = g
	var director := Scenes.new(g.slot)
	# spots in the island's own frame: on the ring, off the ring, past the hall, across the ring's edge
	var layouts: Array = [[Vector2(0, 8), Vector2(0, 30)], [Vector2(0, -14), Vector2(0, 14)], [Vector2(-30, 20), Vector2(30, 20)], [Vector2(0, 55), Vector2(0, 5)]]
	var scenes: Array = []
	for id: String in Scenes.story_table(): scenes.append_array(director.story_chain([id], "boss_x", "Boss"))
	for enemy: String in director.story_bosses:
		scenes.append({"kind": "before", "stage": "fight", "enemy": "boss_x", "lines": director.scene_lines(enemy, "before", "Boss")})
		scenes.append({"kind": "after", "stage": "after", "enemy": "boss_x", "lines": director.scene_lines(enemy, "after", "Boss")})
	var total_bad := 0
	var played := 0
	for k in scenes.size():
		var layout: Array = layouts[k % layouts.size()]
		var a: Dictionary = z.place_in("tournament_island", layout[0].x, layout[0].y)
		var b: Dictionary = z.place_in("tournament_island", layout[1].x, layout[1].y)
		g.player.pos = z.free_position(_feet(z, float(a.x), float(a.z)))
		host.spots = {"boss_x": z.free_position(_feet(z, float(b.x), float(b.z)))}
		for l: Dictionary in scenes[k].lines:   # NPC speakers stand 4 m to the side of the player
			if l.speaker not in ["you", "boss_x", ""]:
				host.spots[l.speaker] = z.free_position(_feet(z, g.player.pos.x + 4.0, g.player.pos.z + 1.0))
		total_bad += _play(host, scenes[k], "%s #%d" % [str(scenes[k].get("id", scenes[k].kind)), k])
		played += 1
	ok(played > 100, "%d scenes played" % played)
	eq(total_bad, 0, "frames with an actor or the camera inside geometry")

func test_paths_stop_at_walls_and_ledges_and_keep_feet_on_floors() -> void:
	var g := _game()
	var z: RuleZone = g.zone
	var host := Host.new(); host.game = g
	var stage := SceneStage.new()
	stage.setup({"lines": []}, host.actor, host)
	var c: Dictionary = z.place_in("tournament_island", 0, 20)
	var centre := Vector3(float(c.x), z.ground_at(float(c.x), float(c.z)), float(c.z))
	var stopped := 0
	for k in 16:   # from 40 m out, at the ring and the hall behind it, and back out again
		var a := TAU * k / 16.0
		var out := Vector3(centre.x + sin(a) * 40.0, 0, centre.z + cos(a) * 40.0)
		out.y = z.ground_at(out.x, out.z, z.height_at(out.x, out.z) + 0.6)
		var start := z.free_position(out)
		for leg: Array in [[start, centre], [centre, start]]:
			var from: Vector3 = leg[0]
			var to: Vector3 = leg[1]
			var end := stage.clamp_path(from, to, false)
			ok(absf(end.y - z.ground_at(end.x, end.z, end.y + 0.6)) < 0.05, "feet on the floor at %s" % end)
			ok(not stage.blocked(end.x, end.z, end.y), "never ends inside geometry: %s" % end)
			var rest := Vector3(to.x - end.x, 0, to.z - end.z)
			if rest.length() > 0.3:   # stopped early: the next step is a wall or a ledge taller than a stair
				stopped += 1
				var nx := end + rest.normalized() * 0.25
				var ny: float = z.ground_at(nx.x, nx.z, end.y + 0.6)
				ok(stage.blocked(nx.x, nx.z, ny) or ny - end.y > 0.6, "stopped for a reason at %s" % end)
	ok(stopped > 0, "some paths are cut short by the hall or the ring (%d)" % stopped)
	stage.free()
