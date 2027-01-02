extends TestCase
## Compare the submitted transforms (headless MultiMesh readback loses them)
## with the host's grid before any town streams into view.
func _blocked(zone: RuleZone, p: Vector3) -> bool:
	var e := {"pos":p, "vel":Vector3.RIGHT, "flying":true, "onGround":false}
	RuleCollision.resolve(e,zone,p)
	return p.distance_to(e.pos)>0.001

func test_streamed_scenery_has_collision_before_first_draw() -> void:
	var checked := {}
	for id: String in ["amber_city","pepper_village","snowpeak_village","harbor_town"]:
		var zone := RuleZone.new(id)
		zone.ensure_landmark_collision()
		for l: Dictionary in zone.landmarks:
			if l.type != "town":
				continue
			var g := Node3D.new()
			g.position = Vector3(l.x, l.get("base",zone.height_at(l.x,l.z)), l.z)
			g.rotation.y = l.get("rot",0)
			g.set_meta("audit",[])
			WorldTown.build(g,zone,l)
			for row: Array in g.get_meta("audit"):
				var model: String = row[0]
				if model in ["post_lamp","lamp","pod_lamp","snow_lamp","snow_sign","cabbage","wheat","furrow","scarecrow"] or model.begins_with("snow_mound"):
					continue
				var offset := Vector3(0,0.25,0)
				match model:
					"pylon": offset.y = -6.0
					"train": offset.y = 1.5
					"stall": offset.z = 0.6
					"snow_woodpile": offset.z = 0.52
				for xf: Transform3D in row[1]:
					var p: Vector3 = g.transform * xf * offset
					if model == "pier":
						near(zone.surface_top(p.x,p.z),1.05,0.01,"pier deck")
					else:
						ok(_blocked(zone,p),"%s missing %s at %s" % [id,model,p])
					checked[model] = true
			g.free()
	for model: String in ["well","stall","planter","bench","rail","pylon","train","pier","snow_fence","fir0"]:
		ok(checked.has(model),"sampled drawn " + model)

func test_round_house_blocks_at_the_shell_and_stays_open_at_the_door() -> void:
	var z := RuleZone.new("amber_city")
	z.ensure_landmark_collision()
	for l: Dictionary in z.landmarks:
		if l.type != "town":
			continue
		for b: Dictionary in RuleTown.layout(l).buildings:
			if b.kind != "dome":
				continue
			var f := RuleTown._frame(l,b)
			var centre := Vector3(f.x,RuleTown.ground(z,l,b.x,b.z)+0.12,f.z)
			var front := Vector3(sin(f.rot),0,cos(f.rot))
			ok(_blocked(z,centre-front*(f.hw-0.1)),"back wall")
			ok(_blocked(z,centre+Vector3.UP*3.4),"ceiling")
			for offset: float in [-0.7,0,0.7]:
				ok(not _blocked(z,centre+front*(f.hw+offset)),"clear doorway")
			return
	ok(false,"expected a walk-in dome")
