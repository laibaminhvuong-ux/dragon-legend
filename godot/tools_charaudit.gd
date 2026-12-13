# Dev only (character visual audit 2026-12-12). Nothing in the game uses this file.
#   godot --path godot -s res://tools_charaudit.gd -- --shrink=C:/a.png,C:/b.png      (shrink PNGs to <= 1600 px wide)
#   godot --path godot -s res://tools_charaudit.gd -- --proto=npc|hair|creator --out=C:/prefix
# --proto renders rows (before / prototype variants) stacked into one <= 1600 px PNG. Prototypes are applied at
# runtime on the built Fighter only: cel look (look.anime), a relaxed held idle clip, re-wound hair.
extends SceneTree

const NPCS := ["farmer", "chichi", "roshi", "dr_brief", "baba", "gero", "cheelai", "announcer"]
const RELAX := [["pro/Idle_LookAround_Loop", 0.4], ["Idle_Talking", 0.8], ["pro/Idle_LookAround_Loop", 2.0], ["Idle_Talking", 2.2]]

var vp: SubViewport
var cam: Camera3D

func _initialize() -> void:
	var out := "C:/Users/Public/charaudit/proto"
	var proto := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shrink="):
			for p: String in a.substr(9).split(","):
				var img := Image.load_from_file(p)
				if img.get_width() > 1600:
					img.resize(1600, roundi(img.get_height() * 1600.0 / img.get_width()), Image.INTERPOLATE_LANCZOS)
				img.save_png(p)
			quit()
			return
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--proto="): proto = a.substr(8)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.33, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.56, 0.6)
	vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.5, 0); sun.shadow_enabled = true; vp.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation = Vector3(-0.3, -2.4, 0); fill.light_energy = 0.4; vp.add_child(fill)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam)
	_run(proto, out)

func _run(proto: String, out: String) -> void:
	await process_frame
	var chars: Dictionary = root.get_node("Data").characters
	var rows: Array[Image] = []
	match proto:
		"npc":   # now / cel+outline / cel + relaxed idle + fixed hair
			for v in 3:
				var looks: Array = []
				for id: String in NPCS:
					var l: Dictionary = (chars[id].look as Dictionary).duplicate()
					l.faceSeed = id
					if v > 0: l.anime = true
					looks.append(l)
				rows.append(await _row(looks, 1.0, 0.5, v == 2, v == 2, 2.4, 1.0))
		"hair":   # heads: now vs re-wound hair, lit and cel
			var hl := [{"race": "Saiyan", "hair": "Spiky"}, {"race": "Human", "hair": "Wild", "hairColor": 3}, {"race": "Human", "hair": "Swept", "hairColor": 2},
				{"race": "Human", "hair": "LongSpiky", "hairColor": 1}, {"race": "Human", "hair": "Short", "hairColor": 4}, {"race": "Human", "hair": "Bun", "female": true, "hairColor": 2}]
			for v in 4:
				var looks: Array = []
				for h: Dictionary in hl:
					var l := h.duplicate(); l.outfit = "TurtleGi"; l.faceSeed = "hair"; l.face = "Determined"
					if v >= 2: l.anime = true
					looks.append(l)
				rows.append(await _row(looks, 0.62, 0.55, false, v % 2 == 1, 0.62, 1.66))
		"face":   # front head close-ups: the five face presets, a woman, a child, an elder
			var ids := ["farmer", "vegeta", "zarbon", "yamcha", "android_17", "chichi", "goku_kid", "grandpa_gohan"]
			for half in 2:
				var looks: Array = []
				for id: String in ids.slice(half * 4, half * 4 + 4):
					var l: Dictionary = (chars[id].look as Dictionary).duplicate(); l.faceSeed = id
					looks.append(l)
				rows.append(await _row(looks, 0.5, 0.25, false, false, 0.45, 1.58 - half * 0.12))
		"perf":   # 60 NPC looks updating every frame, lit vs cel (--anime); prints fps, no image
			var anime := "--anime" in OS.get_cmdline_user_args()
			var ids: Array = chars.keys().slice(0, 60)
			var fs: Array = []
			var stage := Node3D.new(); vp.add_child(stage)
			vp.size = Vector2i(1280, 720)
			for i in ids.size():
				var l: Dictionary = (chars[ids[i]].look as Dictionary).duplicate(); l.faceSeed = ids[i]; l.anime = anime
				var f := Fighter.create(l); f.position = Vector3((i % 10 - 4.5) * 1.0, 0, -int(i / 10) * 1.5); stage.add_child(f); fs.append(f)
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.position = Vector3(0, 2.5, 9); cam.look_at(Vector3(0, 1, -3))
			for k in 30: await process_frame
			var t0 := Time.get_ticks_msec(); var frames := 0
			while Time.get_ticks_msec() - t0 < 5000:
				for f: Fighter in fs: f.update(1.0 / 60.0, {"speed": 0.0, "onGround": true})
				await process_frame; frames += 1
			print("perf anime=%s fighters=%d fps=%.1f" % [anime, fs.size(), frames / 5.0])
			quit(); return
		"creator":   # creator defaults per race: now vs cel
			var schema := RuleSchema.new()
			for v in 2:
				var looks: Array = []
				for r: String in ["Saiyan", "HalfSaiyan", "Human", "Namekian", "FrostDemon", "Majin"]:
					var l := schema.default_look(r); l.faceSeed = "creator_" + r
					if v == 1: l.shading = "cel"   # cel + outline + baggy cloth + chunky boots
					looks.append(l)
				rows.append(await _row(looks, 1.0, 0.5, false, false, 2.4, 1.0))
	var w := 0; var h := 0
	for r in rows: w = maxi(w, r.get_width()); h += r.get_height()
	var sheet := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var y := 0
	for r in rows:
		r.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(r, Rect2i(Vector2i.ZERO, r.get_size()), Vector2i(0, y)); y += r.get_height()
	if w > 1600: sheet.resize(1600, roundi(h * 1600.0 / w), Image.INTERPOLATE_LANCZOS)
	sheet.save_png("%s_%s.png" % [out, proto])
	print("saved %s_%s.png" % [out, proto])
	quit()

## One row of fighters; `relax` holds a calm clip instead of the combat idle, `fix_hair` re-winds the hair mesh.
func _row(looks: Array, spacing: float, yaw: float, relax: bool, fix_hair: bool, view: float, look_y: float) -> Image:
	var stage := Node3D.new(); vp.add_child(stage)
	for i in looks.size():
		var f := Fighter.create(looks[i])
		f.position = Vector3((i - (looks.size() - 1) / 2.0) * spacing, 0, 0)
		f.rotation.y = yaw
		stage.add_child(f)
		for k in 20: f.update(1.0 / 30.0, {"speed": 0.0, "onGround": true})
		if fix_hair and f.hair != null:
			f.hair.mesh = rewound(f.hair.mesh)
		if relax:
			f.anim.tree.active = false
			f.anim_player.play(RELAX[i % RELAX.size()][0]); f.anim_player.seek(RELAX[i % RELAX.size()][1], true); f.anim_player.pause()
	cam.size = view
	vp.size = Vector2i(roundi(560.0 * (looks.size() * spacing + 0.2) / view), 560)
	cam.position = Vector3(0, look_y if look_y > 1.0 else view * 0.5 - 0.25, 8)
	for i in 8: await process_frame
	var img := vp.get_texture().get_image()
	stage.free()
	return img

## Prototype of the hair fix: every triangle wound clockwise seen from outside (Godot's front face) and its normal
## pointing outwards, "outside" judged from the centre of the piece it belongs to (one spike, the cap, a shell).
static func rewound(src: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); continue
		# pieces = connected triangles (union-find on indices, plus equal positions so UV seams join)
		var parent := []; parent.resize(v.size())
		for k in v.size(): parent[k] = k
		var by_pos := {}
		for k in v.size():
			var key := Vector3i((v[k] * 100000.0).round())
			if by_pos.has(key): _union(parent, k, by_pos[key])
			else: by_pos[key] = k
		for t in range(0, idx.size(), 3):
			_union(parent, idx[t], idx[t + 1]); _union(parent, idx[t], idx[t + 2])
		var sum := {}; var cnt := {}
		for k in v.size():
			var r := _find(parent, k)
			sum[r] = sum.get(r, Vector3.ZERO) + v[k]; cnt[r] = cnt.get(r, 0) + 1
		var n := PackedVector3Array(); n.resize(v.size())
		var flipped := 0
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]; var b := v[idx[t + 1]]; var c := v[idx[t + 2]]
			var r := _find(parent, idx[t])
			var centre: Vector3 = sum[r] / float(cnt[r])
			var g := (b - a).cross(c - a)   # counter-clockwise normal; Godot's front face is clockwise
			if g.dot((a + b + c) / 3.0 - centre) > 0.0:
				var tmp := idx[t + 1]; idx[t + 1] = idx[t + 2]; idx[t + 2] = tmp; g = -g; flipped += 1
			for k in 3: n[idx[t + k]] += -g
		for k in n.size(): n[k] = n[k].normalized() if n[k].length() > 1e-9 else Vector3.UP
		print("hair surface %d: %d of %d triangles re-wound" % [s, flipped, idx.size() / 3])
		arr[Mesh.ARRAY_INDEX] = idx; arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

static func _find(p: Array, k: int) -> int:
	while p[k] != k:
		p[k] = p[p[k]]; k = p[k]
	return k

static func _union(p: Array, a: int, b: int) -> void:
	p[_find(p, a)] = _find(p, b)
