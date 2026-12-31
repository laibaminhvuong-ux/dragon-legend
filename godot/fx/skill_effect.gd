class_name SkillEffect
extends Node3D
## One bounded effect of a technique: its beam, orb, blade or stroke meshes plus what it throws off through FxPool.
## Looks follow the recipe (geometry, width, accent) so each technique keeps its own silhouette. No gameplay state,
## collision or damage is owned here.
const BEAM := preload("res://fx/shaders/fx_beam.gdshader")
const ORB := preload("res://fx/shaders/fx_orb.gdshader")
const BEAMS := ["wave","double_wave","wide_wave","needle","lance","triad","spiral","demon_wave","ribbon"]
const THROWN := ["spirit","eclipse","heavy_orb","destruction"]   # orbs that fly to the target when released as a ray
const BEAM_STYLE := {"needle":1.0,"double_wave":2.0,"wide_wave":3.0,"lance":4.0,"ribbon":5.0,"demon_wave":6.0,"spiral":1.0}
const ORB_STYLE := {"eclipse":1.0,"spirit":2.0,"shield":3.0,"sunburst":4.0,"destruction":5.0}
const HEAD_TIME := .13   # s for a beam's head to reach its end
const FLY_TIME := .24    # s for a thrown orb to reach its target
static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
var profile: Dictionary
var packet: Dictionary
var age := 0.0
var sustained := false
var duration := .7
var parts: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var strength := .3
var geometry := "orb"
var segment_count := 24
var phase_name := "release"
var layers: Array[String] = []
var moving_parts: Array[MeshInstance3D] = []
var power_scale := 1.0
var glow := 1.0
var width := .3
var tint := Color.WHITE
var accent := Color.WHITE
var orb: MeshInstance3D          # the main ball (charge, shot, thrown orb)
var muzzle: MeshInstance3D
var beam_length := 0.0
var orb_radius := .3
var fly_from := Vector3.ZERO
var fly_to := Vector3.ZERO
var flying := false
var _tick := 0.0
var _arrived := false
var _hold := 0.0

func setup(recipe: Dictionary,event: Dictionary,phase: String,segments: int = 24) -> void:
	phase_name = phase
	layers.assign(recipe.get("layers",[]))
	power_scale = 1.3 if event.get("finisher",false) else 1.0
	profile = recipe; packet = event.duplicate(true); segment_count = segments
	geometry = str(recipe.get("geometry","orb"))
	sustained = phase=="prepare" or phase=="projectile"
	duration = float(recipe.get("release_window",recipe.get("lifetime",.7))) if phase=="release" else float(recipe.get("lifetime",.7))
	tint = FxPool.vivid(SkillCatalog.color(event,recipe))
	accent = FxPool.vivid(Color.hex((int(recipe.get("accent",0xffffff))<<8)|0xff))
	width = float(recipe.get("width",.3))
	_hold = float(event.get("hitstop",0.0))
	match phase:
		"prepare": _build_charge()
		"projectile": _build_shot()
		"recoil": duration = float(recipe.get("recovery",.2)); geometry = "recoil"; _build_recoil()
		"impact": duration = .38; _build_impact()
		_: _build_release()
	advance(0.0)

# ------------------------------------------------------------------------------------------------------- meshes
static func _material(shader: Shader) -> ShaderMaterial:
	if not _mats.has(shader):
		_mats[shader] = ShaderMaterial.new(); _mats[shader].shader = shader
	return _mats[shader]
static func card() -> QuadMesh:
	if not _meshes.has("card"):
		_meshes.card = QuadMesh.new(); _meshes.card.size = Vector2(2,2)
	return _meshes.card
## Unit tube along +Y (0..1, radius 1), closed enough by the shader's round nose.
static func tube(segments: int) -> ArrayMesh:
	var sides := clampi(segments/2,8,16); var rings := clampi(segments,12,40)
	var key := "tube%d_%d" % [sides,rings]
	if not _meshes.has(key):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in rings+1:
			var y := pow(float(j)/rings,1.25)
			for i in sides+1:
				var a := float(i)/sides*TAU
				st.set_normal(Vector3(cos(a),0,sin(a))); st.set_uv(Vector2(float(i)/sides,y)); st.add_vertex(Vector3(cos(a),y,sin(a)))
		for j in rings:
			for i in sides:
				var a := j*(sides+1)+i; var b := a+sides+1
				for v: int in [a,a+1,b,a+1,b+1,b]: st.add_index(v)
		_meshes[key] = st.commit()
	return _meshes[key]
func add_part(mesh: Mesh,shader: Shader,color: Color,role := "") -> MeshInstance3D:
	var node := MeshInstance3D.new(); node.mesh = mesh
	node.material_override = _material(shader); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("tint",color)
	add_child(node); parts.append(node)
	if role!="": moving_parts.append(node); node.set_meta("role",role)
	return node
func add_orb(radius: float,style := 0.0,color := tint,role := "") -> MeshInstance3D:
	var node := add_part(card(),ORB,color,role)
	node.set_instance_shader_parameter("style",style)
	node.set_instance_shader_parameter("accent",accent)
	node.set_instance_shader_parameter("seed",float(int(packet.get("seed",0))%97))
	node.extra_cull_margin = 1.0; node.sorting_offset = .5
	node.scale = Vector3.ONE*maxf(.01,radius)
	return node
func add_beam(length: float,radius: float,style: float,color: Color) -> MeshInstance3D:
	var node: MeshInstance3D
	for shell in 1 if segment_count<=12 or style==1.0 else 2:   # the loose licks are a second layer (not on Low)
		node = add_part(tube(segment_count),BEAM,color)
		node.set_instance_shader_parameter("accent",accent)
		node.set_instance_shader_parameter("dims",Vector4(length,radius,style,float(int(packet.get("seed",0))%89)+beams.size()*3.1))
		node.set_instance_shader_parameter("shell",float(shell))
		var r := radius*4.0+.7
		node.custom_aabb = AABB(Vector3(-r,-.5,-r),Vector3(r*2,length+1.0,r*2))
		node.sorting_offset = -.2*shell
		beams.append(node)
	return node
## A brush stroke swept round an arc; `loop` keeps it flowing instead of ending.
func add_arc(radius: float,angle: float,thickness: float,color: Color,role := "",loop := false) -> MeshInstance3D:
	var node := add_part(CombatFlourish.arc_mesh(angle,thickness,segment_count),CombatFlourish.SHADER,color,role)
	node.scale = Vector3.ONE*radius
	node.set_instance_shader_parameter("loop",1.0 if loop else 0.0)
	return node
func add_helix(length: float,radius: float,color: Color,turns := 7.0,band := .07,role := "") -> MeshInstance3D:
	var mesh := ImmediateMesh.new(); mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := segment_count*4
	for i in steps+1:
		var t := float(i)/steps; var angle := t*TAU*turns
		for side: float in [0.0,1.0]:
			mesh.surface_set_uv(Vector2(t*turns*.5,side)); mesh.surface_set_normal(Vector3(cos(angle),0,sin(angle)))
			mesh.surface_add_vertex(Vector3(cos(angle)*radius,length*t+(side-.5)*band*4.0,sin(angle)*radius))
	mesh.surface_end()
	var node := add_part(mesh,CombatFlourish.SHADER,color,role)
	node.set_instance_shader_parameter("loop",1.0)
	return node
func _pool() -> FxPool:
	return FxPool.of(self)
func _at() -> Vector3:
	return global_position if is_inside_tree() else position
func _dir() -> Vector3:
	var d: Vector3 = RuleRuntime.vector(packet.get("direction",packet.get("dir",Vector3.FORWARD)))
	return d.normalized() if d.length_squared()>.0001 else Vector3.FORWARD

# -------------------------------------------------------------------------------------------------------- phases
func _build_charge() -> void:
	orb_radius = clampf(width*1.15,.16,.42)
	if geometry in ["spirit","eclipse"]: orb_radius = width
	if geometry in ["heavy_orb","destruction"]: orb_radius = .5
	if geometry in ["claw","transfer","afterimage","surge","heal","focus","avatar","formation","shield","sunburst"]: orb_radius = .2
	if geometry=="disc":
		_blade(width,"disc"); return
	orb = add_orb(orb_radius,float(ORB_STYLE.get(geometry,0.0)) if geometry in THROWN else 0.0)
	if geometry=="spiral": add_helix(.5,.13,accent,3.0,.02,"coil").position.y = -.25
func _build_shot() -> void:
	var trail := float(profile.get("trail_length",1.0))
	if geometry=="disc":
		_blade(width,"disc")
		for i in 2:
			var cut := add_arc(width*(1.15+i*.25),1.5,.12,accent,"trail",true); cut.rotation = Vector3(.3,PI+(i-.5)*.5,0)
		return
	orb_radius = maxf(.2,width*1.5) if geometry!="heavy_orb" else .75
	if geometry=="needle": orb_radius = .1; trail = 3.2
	if trail<=0: trail = 1.0
	# a comet tail: a beam that is thick at the point, lying behind the ball (+Z is the way it flies)
	var tail := add_beam(trail,orb_radius*.55,1.0 if geometry=="needle" else 4.0,tint)
	for part in beams:
		part.rotation.x = PI/2; part.position.z = -trail; moving_parts.append(part); part.set_meta("role","trail")
	tail.position.z = -trail
	orb = add_orb(orb_radius,0.0,tint,"ball")
	duration = 1.0
func _build_recoil() -> void:
	var pool := _pool()
	add_arc(.45,TAU*.98,.3,tint,"kick").basis = _facing(_dir())*Basis.from_scale(Vector3.ONE*.45)
	if pool==null: return
	pool.ring(_at(),_dir(),.35,1.7+width,.24,tint)
	pool.streaks(_at(),5,7.0,.5,.18,tint,_dir(),.5)
	pool.light(_at(),tint,2.5,5.0,.18)
	if profile.get("delivery")=="instant_ray" and pool.near_ground(_at(),2.4):   # the shot pushes dust off the ground behind it
		var feet := Vector3(_at().x,pool.ground_y(_at())+.05,_at().z)-_dir()*.4
		pool.dust_ring(feet,1.1,.8,7)
func _build_impact() -> void:
	var pool := _pool()
	if pool==null: return
	var pos := _at(); var dir := _dir(); var weight := clampf(float(packet.get("weight",.4)),0,1)
	if packet.get("blocked",false): pool.guard(pos,dir,_hold); return
	if packet.get("crowded",false): pool.star(pos,1.5,.16+_hold,tint); pool.streaks(pos,4,10.0,.8,.2,tint,dir,.8); return
	match geometry:
		"disc":
			for i in 2:
				var cut := add_arc(1.3,1.9,.2,tint if i==0 else accent,"cut"); cut.rotation = Vector3(.5-i,atan2(dir.x,dir.z),.5-i*.9)
			pool.streaks(pos,12,13.0,1.2,.22,accent,dir,.5); pool.hit(pos,dir,accent,.5,false,_hold)
		"claw":
			if profile.id=="Melee": pool.hit(pos,dir,tint,weight,packet.get("finisher",false),_hold)
			else:
				for i in 3:
					var claw := add_arc(1.0,2.2,.16,tint.lightened(.2*i),"cut")
					claw.rotation = Vector3(PI*.5-.5,atan2(dir.x,dir.z),0); claw.position = Vector3((i-1)*.28,(i-1)*.12,0)
				pool.hit(pos,dir,tint,.6,packet.get("finisher",false),_hold)
		"heavy_orb": pool.explosion(pos,1.5,tint)
		"spirit": pool.explosion(pos,1.7,tint)
		"eclipse": pool.explosion(pos,1.6,tint)
		"destruction":
			orb = add_orb(1.5,5.0,tint); duration = .55; orb_radius = 1.5
			pool.gather(pos,2.6,14,tint,.3)
			for i in pool.some(12): pool.sprite(FxPool.ROCK+i%8,1,pos+FxPool.around()*.5,FxPool.around()*1.2+Vector3.UP*1.6,.16,.03,1.0,tint.darkened(.45),0.0,FxPool.Mode.FACE,i,.0,.8,.15+randf()*.2,true)
		"wide_wave","demon_wave","triad": pool.explosion(pos,1.05,tint); pool.hit(pos,dir,tint,1.0,false,_hold)
		"needle","spiral","lance":
			pool.star(pos,1.3,.16+_hold,tint); pool.ring(pos-dir*.2,dir,.3,2.2,.28,accent); pool.ring(pos+dir*.4,dir,.2,1.5,.3,tint,.05)
			pool.streaks(pos,10,14.0,1.1,.22,tint,dir,.35)
		"ribbon","heal","focus": pool.star(pos,1.4,.2,tint); pool.streaks(pos,9,6.0,.5,.35,accent)
		_: pool.hit(pos,dir,tint,maxf(.5,weight),packet.get("finisher",false),_hold); pool.explosion(pos,.55,tint)
func _build_release() -> void:
	if geometry in BEAMS and packet.has("to"): _build_beam(); return
	var pool := _pool(); var pos := _at()
	match geometry:
		"disc": add_arc(width*2.2,3.4,.2,tint,"cut")
		"claw":
			if profile.id=="Melee": duration = .2; add_arc(.01,1.0,.1,tint); return   # the swing itself is CombatView's stroke
			for i in 3:
				var claw := add_arc(.95+i*.12,2.0,.13,tint.lightened(.15*i),"cut")
				claw.rotation = Vector3(.5 if packet.get("strike","") in ["uppercut","axe_kick"] else .15,atan2(_dir().x,_dir().z),.45-i*.12); claw.position.y = (i-1)*.22
			if pool!=null: pool.streaks(pos-_dir()*.6,8,11.0,1.3,.24,tint,_dir(),.2)
		"sunburst":
			orb_radius = 1.4 if FxScreen.reduced() else 3.2   # fills the screen up close
			orb = add_orb(orb_radius,4.0,tint.lightened(.3)); duration = .7
			if pool!=null: pool.light(pos,tint,6.0,14.0,.6); pool.ring(pos-Vector3.UP*.9,Vector3.UP,1.0,6.5,.5,tint)
		"spirit","eclipse","heavy_orb","destruction":
			orb_radius = {"spirit":1.7,"eclipse":1.45,"heavy_orb":.75,"destruction":.9}[geometry]
			orb = add_orb(orb_radius,float(ORB_STYLE.get(geometry,0.0)))
			if packet.has("to"):
				flying = true; fly_from = position+Vector3.UP*(orb_radius if geometry in ["eclipse","spirit"] else 0.0); fly_to = RuleRuntime.vector(packet.to); duration = FLY_TIME+.06
			else: duration = .2
		"shield":
			orb = add_orb(1.45,3.0); orb_radius = 1.45; duration = 1.1
			if pool!=null: pool.ring(pos,Vector3.UP,1.0,4.0,.4,tint)
		"transfer","afterimage": _build_transfer()
		"heal":
			duration = 1.1
			for i in 2: add_helix(2.1,.55,tint if i==0 else accent,1.5,.03,"rise").rotation.y = i*PI
			if pool!=null:
				for i in pool.some(14): pool.wisp(pos+Vector3(randf_range(-.5,.5),randf_range(-1.0,.4),randf_range(-.5,.5)),.3,tint,1.6)
				pool.ring(pos-Vector3.UP,Vector3.UP,.6,3.2,.6,tint)
		"surge":
			duration = .5; add_arc(1.2,TAU*.9,.35,tint,"sweep").position.y = .3
			if pool!=null: pool.transform_burst(pos,tint,1.15)
		"orb","needle","wave","lance":   # a shot leaving the hand: just the muzzle flash
			orb_radius = maxf(.3,width*2.0); orb = add_orb(orb_radius,4.0); duration = .14
		_:   # focus, avatar, formation: a pulse of light round the body
			duration = .6
			if pool!=null and pool.near_ground(pos,.6): position.y += 1.0; pos.y += 1.0   # a cast from the feet still circles the chest
			for i in 2: add_arc(.8+i*.3,TAU*.8,.22,tint if i==0 else accent,"sweep").position.y = -.7+i*.7
			if pool!=null:
				pool.gather(pos,1.8,10,tint,.3); pool.ring(pos-Vector3.UP*.9,Vector3.UP,.8,2.4+width*1.4,.5,tint,.12); pool.star(pos,1.4+width*.4,.2,tint,.15)
	if geometry in BEAMS and parts.is_empty(): orb = add_orb(.4,0.0)
	if parts.is_empty(): add_arc(.8,3.0,.2,tint,"cut")
func _build_beam() -> void:
	var end: Vector3 = RuleRuntime.vector(packet.to)
	var delta := end-position
	beam_length = maxf(.05,delta.length())
	if beam_length>.06: quaternion = Quaternion(Vector3.UP,delta.normalized())
	duration += .14   # the thread it thins to
	var style := float(BEAM_STYLE.get(geometry,0.0))
	var radius: float = width*{"wave":1.35,"double_wave":1.35,"wide_wave":1.3,"triad":.55,"needle":1.2,"lance":1.3,"spiral":.7,"demon_wave":1.2,"ribbon":.8}[geometry]*power_scale
	var count := 3 if geometry=="triad" else 1
	for i in count:
		var from := beams.size()
		add_beam(beam_length,radius,style,tint)
		if count>1:
			for part in beams.slice(from): part.position = Vector3(cos(i*TAU/count+.5),0,sin(i*TAU/count+.5))*width*.95
	if geometry=="spiral": add_helix(beam_length,width*1.9,accent,beam_length*.75,.035,"drill")
	orb_radius = radius
	if geometry!="needle": orb = add_orb(radius*2.6,0.0,tint,"head")
	muzzle = add_orb(radius*2.4,4.0 if geometry in ["wide_wave","demon_wave","triad"] else 0.0,tint,"muzzle")
	var pool := _pool()
	if pool!=null:
		var dir := delta.normalized()
		pool.ring(_at()+dir*.3,dir,radius*1.5,radius*8.0+1.0,.32,tint)
		pool.star(_at()+dir*.2,radius*5.0+.8,.14,tint)
		if geometry=="triad":
			for i in 3: pool.sprite(FxPool.STREAK,1,_at()+dir*.4,Basis(quaternion)*Vector3(cos(i*TAU/3+.5),0,sin(i*TAU/3+.5))*6.0,1.6,2.4,.25,accent,1.0,FxPool.Mode.STRETCH,0.0,0.0,2.0)
func _build_transfer() -> void:
	# Slices mark departure / arrival, not a false trail along the teleport distance.
	var pool := _pool(); var arriving := str(packet.get("phase",""))=="impact"
	if phase_name=="release": duration = maxf(duration,.45)   # visible for the whole 0.45 s wind-up, and as long on arrival
	if pool!=null: pool.vanish(_at()-Vector3.UP*1.0,accent)
	for i in 3: add_arc(.62,TAU*.7,.12,accent,"slice",true).position.y = -.7+i*.7
	if arriving:   # arrival: a bright ground ring that spreads, a white core flash and one short-lived light
		glow = 1.8
		add_arc(.7,TAU,.3,Color.WHITE,"burst_ring",true).position.y = -1.05
		add_orb(1.5,4.0,accent.lightened(.4),"pillar")
		if segment_count>12:
			var light := OmniLight3D.new(); light.light_color = accent; light.light_energy = 2.5; light.omni_range = 7.0; light.shadow_enabled = false
			light.name = "ArrivalLight"; add_child(light)
	elif phase_name=="release":   # departure: a streak of light spiralling up the body while you fade out
		add_helix(2.4,.5,accent.lightened(.35),4.0,.04,"transfer_spiral").position.y = -1.1
## A flat spinning blade with hooked teeth.
func _blade(radius: float,role: String) -> void:
	if not _meshes.has("blade"):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var teeth := 12
		for i in teeth*2:
			var a := float(i)/(teeth*2)*TAU; var b := float(i+1)/(teeth*2)*TAU
			var ra := 1.0 if i%2==0 else .8; var rb := .8 if i%2==0 else 1.0
			for q: Array in [[a,.3,0.0],[a+.12,ra,1.0],[b+.12,rb,1.0],[a,.3,0.0],[b+.12,rb,1.0],[b,.3,0.0]]:
				st.set_uv(Vector2(float(i)/(teeth*2),q[2])); st.set_normal(Vector3.UP); st.add_vertex(Vector3(sin(q[0])*q[1],0,cos(q[0])*q[1]))
		_meshes.blade = st.commit()
	var tilt := Node3D.new(); tilt.rotation = Vector3(.18,0,.32); add_child(tilt)
	var node := add_part(_meshes.blade,CombatFlourish.SHADER,tint,role)
	remove_child(node); tilt.add_child(node)
	node.scale = Vector3.ONE*radius*1.35; node.set_instance_shader_parameter("loop",1.0)
	orb = add_orb(radius*.62,0.0,tint)
	orb_radius = radius*.62

# ------------------------------------------------------------------------------------------------------- animation
static func _facing(dir: Vector3) -> Basis:   # turns a flat XZ arc so that its normal points along dir
	return Basis(Quaternion(Vector3.UP,dir)) if dir.dot(Vector3.UP)>-.999 else Basis(Vector3.RIGHT,PI)
func advance(dt: float) -> bool:
	age += dt
	var progress := clampf(age/maxf(.01,duration),0,1)
	_tick -= dt
	var beat := _tick<=0.0 and dt>0.0
	if beat: _tick = .05
	if not beams.is_empty() and phase_name!="projectile": _advance_beam(progress,beat)
	elif phase_name=="prepare": _advance_charge(beat)
	elif phase_name=="projectile": _advance_shot(beat)
	elif flying: _advance_flight()
	elif orb!=null:
		var grow := 1.0-pow(1.0-minf(1.0,progress*3.0),2.0)
		orb.scale = Vector3.ONE*orb_radius*(.35+.65*grow)*power_scale
		orb.set_instance_shader_parameter("power",1.0-smoothstep(.55,1.0,progress))
	for i in moving_parts.size():
		var part := moving_parts[i]
		match str(part.get_meta("role","")):
			"cut": part.set_instance_shader_parameter("k",minf(1.0,maxf(0.0,age-_hold*.5)/minf(duration,.3))); part.scale *= 1.0+dt*.8
			"kick","sweep": part.set_instance_shader_parameter("k",progress); part.scale *= 1.0+dt*3.0
			"disc": part.rotate_y(dt*26.0)
			"coil","drill": part.rotate_y(-dt*24.0)
			"rise": part.rotate_y(dt*5.0); part.position.y = -1.0+progress*.8
			"slice": part.rotate_y(dt*(16.0+i*3.0)); part.scale = Vector3.ONE*.62*(1.0-progress*.75)
			"transfer_spiral": part.rotate_y(dt*14); part.scale = Vector3(1-progress*.6,.6+progress*.8,1-progress*.6)
			"burst_ring": part.scale = Vector3.ONE*(.7+progress*3.0)
			"pillar": part.scale = Vector3.ONE*(.8+progress); part.set_instance_shader_parameter("power",1.0-smoothstep(.1,.7,progress))
	var fade := 1.0 if sustained else clampf((1.0-progress)*glow*1.6,0.0,1.0)
	for part in parts:
		part.set_instance_shader_parameter("time",age)
		if (part.material_override as ShaderMaterial).shader==CombatFlourish.SHADER: part.set_instance_shader_parameter("strength",fade)
	var light := get_node_or_null("ArrivalLight") as OmniLight3D
	if light!=null: light.light_energy = 2.5*maxf(0,1-age/.35)
	return sustained or age<duration
func _advance_beam(progress: float,beat: bool) -> void:
	var head := clampf(age/HEAD_TIME,0.0,1.0)
	var body := smoothstep(0.0,.05,age)*(1.0+.25*exp(-age*14.0))*(1.0-smoothstep(.68,1.0,progress)*.97)
	for part in beams:
		part.set_instance_shader_parameter("head",head); part.set_instance_shader_parameter("body",body)
	if orb!=null:
		orb.position.y = maxf(0.0,beam_length*head-orb_radius*.8)
		orb.scale = Vector3.ONE*orb_radius*2.7*maxf(.02,body)
	muzzle.scale = Vector3.ONE*orb_radius*2.5*maxf(.02,body)*(1.0+.12*sin(floor(age*18.0)*2.1))
	muzzle.position.y = orb_radius*.4
	for part in moving_parts:
		if part.get_meta("role","")=="drill": part.scale = Vector3(body,maxf(.01,head),body)
	var pool := _pool() if beat or (head>=1.0 and not _arrived) else null
	if pool==null: return
	var dir := (global_basis.y if is_inside_tree() else Vector3.UP)
	var end := _at()+dir*beam_length
	if head>=1.0 and not _arrived:
		_arrived = true
		if packet.get("ground_hit",false): pool.explosion(end,clampf(orb_radius*3.6,.8,2.4),tint)
	if beat and progress<.7:
		var near := minf(beam_length*head,16.0)
		for i in pool.some(2):   # drawn lines and torn-off licks travelling with it
			var q := _at()+dir*randf()*near+FxPool.around()*orb_radius*1.3
			pool.sprite(FxPool.STREAK+randi()%4,1,q,dir*randf_range(16.0,26.0),1.5,.7,.2,tint if randf()<.7 else accent,1.0,FxPool.Mode.STRETCH)
		if geometry in ["wide_wave","demon_wave","double_wave"]:
			pool.sprite(FxPool.BOLT+randi()%4,1,_at()+dir*randf()*near,Vector3.ZERO,1.2+orb_radius*2.0,1.6+orb_radius*2.0,.09,accent.lightened(.4),1.0,FxPool.Mode.FACE,randf()*TAU)
		pool.light(_at()+dir*1.2,tint,2.6,6.0+orb_radius*4.0,.14)
		if packet.get("ground_hit",false): pool.smoke(end,1,1.6,1.3,.7,pool.dust,0.0,1.8)
func _advance_charge(beat: bool) -> void:
	var overhead := geometry in ["spirit","eclipse"]
	var size := (.25+.75*strength)
	var throb := 1.0+.07*sin(floor(age*14.0)*2.4)
	if orb!=null:
		orb.scale = Vector3.ONE*orb_radius*(1.5 if not overhead else 1.1)*size*throb
		if overhead: orb.position.y = orb_radius*size*1.05 if geometry=="eclipse" else 0.0
	if not beat: return
	var pool := _pool()
	if pool==null: return
	_tick = .085
	var at := _at()+(orb.position if orb!=null else Vector3.ZERO)
	pool.gather(at,(.7+orb_radius*1.6)*(.8+strength*.6),3 if strength<.5 else 5,tint,.24)
	pool.light(at,tint,1.2+strength*2.2,3.5+strength*3.0,.16)
	if strength>.35 and pool.near_ground(_at(),2.6):
		var feet := Vector3(_at().x,pool.ground_y(_at())+.04,_at().z)
		pool.pebbles(feet,1 if strength<.8 else 2,1.5)
		if randf()<.14: pool.dust_ring(feet,1.0,.6,5)
	if strength>.8 and randf()<.5: pool.sprite(FxPool.BOLT+randi()%4,1,at+FxPool.around()*orb_radius*.6,Vector3.ZERO,.7+orb_radius,.9+orb_radius,.09,tint.lightened(.5),1.0,FxPool.Mode.FACE,randf()*TAU)
func _advance_shot(beat: bool) -> void:
	for part in beams: part.set_instance_shader_parameter("body",.9+.1*sin(age*50.0))
	if orb!=null: orb.scale = Vector3.ONE*orb_radius*(1.45 if geometry!="disc" else 1.0)*minf(1.0,.5+age*8.0)
	if not beat: return
	var pool := _pool()
	if pool==null: return
	var back := -(global_basis.z if is_inside_tree() else Vector3.BACK)
	pool.sprite(FxPool.WISP,8,_at()+back*.3+FxPool.around()*orb_radius*.4,back*2.0+FxPool.around()*.5,orb_radius*1.5+.1,.1,.3,tint,1.0,FxPool.Mode.FACE,randf()*TAU)
func _advance_flight() -> void:
	var k := clampf(age/FLY_TIME,0.0,1.0)
	position = fly_from.lerp(fly_to,k*k)
	orb.scale = Vector3.ONE*orb_radius*1.15
	orb.set_instance_shader_parameter("power",1.0 if k<1.0 else 0.0)
	var pool := _pool()
	if pool==null: return
	if k<1.0: pool.sprite(FxPool.PUFF+randi()%2*8,8,_at(),Vector3.ZERO,orb_radius*1.6,orb_radius*.6,.26,tint,1.0,FxPool.Mode.FACE,randf()*TAU)
	elif not _arrived: _arrived = true; pool.explosion(_at(),clampf(orb_radius*1.5,1.2,2.6),tint)
