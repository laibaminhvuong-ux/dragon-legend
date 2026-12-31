// Painted rock shared by cliffs and boulders: rock_paint.png (tools/blender/world_snow_atlas.py) laid on from three sides.
uniform sampler2D rock_paint : filter_linear_mipmap_anisotropic, repeat_enable;   // r value, g cool..warm, b height
vec3 rock_tones(float v) {   // four gouache values, violet shade to warm light (linear)
	vec3 c = mix(vec3(0.18, 0.13, 0.15), vec3(0.33, 0.25, 0.22), smoothstep(0.26, 0.38, v));
	c = mix(c, vec3(0.50, 0.39, 0.30), smoothstep(0.43, 0.55, v));
	return mix(c, vec3(0.67, 0.55, 0.41), smoothstep(0.64, 0.74, v));
}
// Big planes and strata at two sizes; .rgb colour, .a height (ledges). `size` metres per repeat of the small one.
vec4 painted_rock(vec3 p, vec3 n, float size, out float value) {
	vec3 b = pow(abs(n), vec3(6.0)); b /= (b.x + b.y + b.z);
	vec3 near = vec3(0.0), far = vec3(0.0);
	vec3 q = vec3(p.x, -p.y, p.z);   // texture v runs down: strata shadows sit under their ledges
	if (b.x > 0.05) { near += texture(rock_paint, q.zy / size).rgb * b.x; far += texture(rock_paint, q.zy / (size * 3.3) + 0.37).rgb * b.x; }
	if (b.y > 0.05) { near += texture(rock_paint, q.xz / size).rgb * b.y; far += texture(rock_paint, q.xz / (size * 3.3) + 0.37).rgb * b.y; }
	if (b.z > 0.05) { near += texture(rock_paint, q.xy / size).rgb * b.z; far += texture(rock_paint, q.xy / (size * 3.3) + 0.37).rgb * b.z; }
	value = near.r * 0.30 + far.r * 0.70;
	return vec4(rock_tones(value) * mix(vec3(0.90, 0.96, 1.10), vec3(1.10, 1.00, 0.88), far.g), mix(near.b, far.b, 0.65));
}
