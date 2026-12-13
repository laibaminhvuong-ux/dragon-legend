extends TestCase
# Hair caps / locks face outwards (Godot's front face is clockwise; Geo.cap used to show its inside) and a
# transformation lights the body rim in the aura colour, restored when the form ends.

## Share of triangles wound clockwise seen from outside (judged from `centre`) whose normals also point outwards.
func _outward(m: Mesh, centre: Vector3) -> float:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var good := 0; var total := 0
	for i in range(0, ix.size(), 3):
		var g := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]])
		if g.length() < 1e-10:
			continue
		total += 1
		var mid := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0 - centre
		if g.dot(mid) < 0.0 and n[ix[i]].dot(mid) > 0.0:
			good += 1
	return float(good) / maxf(1.0, total)

func test_cap_and_strand_face_outwards() -> void:
	var g := Geo.new()
	g.cap(Transform3D.IDENTITY, 0.12, PI * 0.4, PI * 0.6, 12, 28, 0.1)
	ok(_outward(g.mesh(), Vector3.ZERO) > 0.97, "cap faces outwards")
	var s := Geo.new()
	s.strand(Vector3.ZERO, 0.2, 0.04, Vector3.UP, 0.0, 0.0, 0)
	ok(_outward(s.mesh(), Vector3(0, 0.07, 0)) > 0.9, "strand faces outwards")
	for style: String in ["goku", "bun", "ssj1"]:
		ok(Hair.mesh(style).get_aabb().size.y > 0.1, "%s builds" % style)

func test_flare_lights_and_restores_body_rim() -> void:
	var f := Fighter.create({"race": "Saiyan", "hair": "Spiky"})
	f.set_form("SSJ")
	var rim: Variant = f.material.get_shader_parameter("rim_color")
	ok(rim is Color and (rim as Color).r > 1.0, "rim glows in the aura colour while transformed")
	f.set_form("")
	eq(f.material.get_shader_parameter("rim_color"), null, "rim back to the shader default")
	f.free()
