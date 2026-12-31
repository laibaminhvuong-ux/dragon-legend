extends TestCase
func director() -> SkillDirector:
	var node := SkillDirector.new()
	Engine.get_main_loop().root.add_child(node)
	node.bind(null,Callable(),"low")
	return node
func packet(sequence: int = 1) -> Dictionary:
	return {"move_id":"Kamehameha","actor_id":"friend","action_sequence":sequence,"phase":"prepare","seed":15,"origin":Vector3(2,3,4),"color":0x12ab34}

func test_six_sample_layers_quick_tap_gather_and_finisher_emphasis() -> void:
	var node := director()
	for id: String in ["KiBlast","EnergyWave","DestructoDisc","WolfFangFist","InstantTransmission","SpiritBomb"]:
		var profile := SkillCatalog.get_skill(id)
		ok(profile.layers.size()>=4,id)
		var event := packet(1); event.move_id = id; event.phase = "prepare"
		node.handle_event("attack",event)
		var gather: SkillEffect = node.charging.friend
		event.phase = "release"; event.hold_elapsed = 0.0
		node.handle_event("attack",event)
		ok(not node.charging.has("friend"),id)
		ok(node.effects.has(gather),"quick gather remains visible: "+id)
		ok(not gather.sustained); near(gather.duration,float(profile.hold_min))
		var effect := node.spawn_effect(profile,event.merged({"finisher":true}),"impact",Vector3.ZERO)
		ok(effect.power_scale>1); ok(effect.parts.size()<=12)
		node.clear()
	node.free()
func test_projectile_trail_and_direction_follow_host_without_repositioning_hits() -> void:
	var node := director()
	for id: String in ["KiBlast","DestructoDisc"]:
		var row := {"id":"shot","move_id":id,"pos":Vector3(4,5,6),"dir":Vector3.RIGHT,"presentation":packet()}
		node.sync_projectiles([row])
		var effect: SkillEffect = node.shots.shot
		eq(effect.position,row.pos); ok(effect.moving_parts.any(func(p: MeshInstance3D) -> bool: return p.get_meta("role","")=="trail"),"comet tail")
		ok((effect.quaternion*Vector3.BACK).dot(Vector3.RIGHT)>.999)
		effect.advance(.1)
		ok((effect.quaternion*Vector3.BACK).dot(Vector3.RIGHT)>.999,"trail direction survives disc spin")
		node.sync_projectiles([])
	node.clear(); node.free()

func test_transfer_arrival_columns_stay_above_the_destination_floor() -> void:
	var node := director()
	var event := packet(); event.move_id = "InstantTransmission"; event.phase = "impact"; event.pos = Vector3(8,0,4)
	node.handle_event("attack",event)
	ok(not node.effects.is_empty()); near(node.effects[0].position.y,1.1)
	node.clear(); node.free()

func test_transfer_departure_spiral_and_bright_arrival() -> void:
	var node := director()
	var event := packet(); event.move_id = "InstantTransmission"; event.phase = "release"
	node.handle_event("attack",event)
	ok(node.effects.any(func(e: SkillEffect) -> bool: return e.moving_parts.any(func(p: MeshInstance3D) -> bool: return p.get_meta("role","")=="transfer_spiral")),"departure spiral")
	node.clear()
	var arrive := packet(2); arrive.move_id = "InstantTransmission"; arrive.phase = "impact"; arrive.pos = Vector3(8,0,4)
	node.handle_event("attack",arrive)
	var e: SkillEffect = node.effects[0]
	ok(e.glow>1.0,"brighter landing")
	ok(e.moving_parts.any(func(p: MeshInstance3D) -> bool: return p.get_meta("role","")=="burst_ring"),"ground ring")
	ok(e.get_node_or_null("ArrivalLight")==null,"low quality: no light")
	ok(e.parts.size()<=12,"cheap: %d parts" % e.parts.size())
	node.quality = "high"
	var lit := node.spawn_effect(SkillCatalog.get_skill("InstantTransmission"),arrive,"release",Vector3.ZERO)
	ok(lit.get_node_or_null("ArrivalLight") is OmniLight3D,"one short light")
	for i in 30: lit.advance(1.0/60)
	near((lit.get_node("ArrivalLight") as OmniLight3D).light_energy,0.0,.01,"gone by 0.35 s")
	node.clear(); node.free()
