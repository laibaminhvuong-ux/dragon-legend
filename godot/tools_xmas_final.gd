# Dev (0.0.9 Winter Festival, task X2): renders the real character parts from the game data (no preview-only looks).
#   godot --path godot -s res://tools_xmas_final.gd -- --out=C:/Users/Public/xmas_final
# Writes outfits.png (the five winter outfits), grandpa.png (front + 3/4), king.png (three phases + a player for scale).
extends SceneTree

const W := 1600
const H := 900
var vp: SubViewport
var stage: Node3D
var cam: Camera3D

func _initialize() -> void:
	var out := "user://xmas_final"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.85, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.64, 0.7)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.glow_enabled = true
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.3, -2.4, 0)
	fill.light_energy = 0.35
	vp.add_child(fill)
	cam = Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	_run(out)

func _stage() -> void:
	if stage != null: stage.free()
	stage = Node3D.new()
	vp.add_child(stage)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60)
	floor.mesh = pm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.97, 1.0); m.roughness = 0.9
	floor.material_override = m
	stage.add_child(floor)

func _put(look: Dictionary, x: float, yaw: float, label: String, form := "") -> Fighter:
	var f := Fighter.create(look)
	f.position = Vector3(x, 0, 0)
	f.rotation.y = yaw
	stage.add_child(f)
	if form != "": f.set_form(form)
	if label != "":
		var l := Label3D.new()
		l.text = label; l.font_size = 48; l.pixel_size = 0.004; l.modulate = Color(0.1, 0.12, 0.2); l.outline_size = 0
		l.position = Vector3(x, 0.05, 0.9)
		l.rotation.x = -0.35
		stage.add_child(l)
	return f

func _shot(path: String) -> void:
	for f: Fighter in stage.find_children("*", "Fighter", true, false):
		for i in 30:
			f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true})
	for i in 8:
		await process_frame
	vp.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _run(out: String) -> void:
	var chars: Dictionary = RuleTables.table("characters")
	# 1. outfits (built twice: the very first fighters of a run render in the rest pose)
	for warm in 2:
		await _outfits(out)
	# 2. grandpa
	_stage()
	var g: Dictionary = chars.grandpa_frost.look.duplicate(true)
	_put(g, -0.75, 0.0, "")
	_put(g, 0.75, -0.75, chars.grandpa_frost.name)
	cam.position = Vector3(0, 1.0, 5.2); cam.rotation = Vector3(-0.04, 0, 0)
	await _shot(out + "/grandpa.png")
	# 3. king phases
	_stage()
	var k: Dictionary = chars.frost_king.look
	_put(RuleSchema.new().default_look("Human"), -3.2, 0.3, "Player")
	_put(k, -2.0, 0.3, "Phase 1")
	_put(k, -0.6, 0.3, "Phase 2", "FrostKingStorm")
	_put(k, 2.4, 0.2, chars.frost_king.name + ": phase 3", "Giant")
	cam.position = Vector3(0, 3.6, 21.0); cam.rotation = Vector3(-0.04, 0, 0)
	await _shot(out + "/king.png")
	quit()

func _outfits(out: String) -> void:
	_stage()
	var players := [["FestiveGi", "Human", "Short", false, 1], ["CozySweater", "Saiyan", "Ponytail", true, 0], ["WinterCloak", "HalfSaiyan", "Short", true, 1],
		["RibbonVest", "Human", "Short", false, 2], ["SnowflakeRobe", "FrostDemon", "None", true, 0]]
	for i in players.size():
		var p: Array = players[i]
		var look := RuleSchema.new().default_look(p[1])
		look.merge({"outfit": p[0], "hair": p[2], "female": p[3], "skin": p[4]}, true)
		_put(look, (i - 2) * 1.6, 0.35, RuleTables.table("outfits")[p[0]].name)
	cam.position = Vector3(0, 1.2, 9.6); cam.rotation = Vector3(-0.05, 0, 0)
	await _shot(out + "/outfits.png")
