// Aura lightning: additive, unshaded ribbons. Each segment is a quad whose NORMAL carries the segment direction and
// UV.x the side (-1..1), UV.y a width scale; the vertex shader turns it to face the camera, `width` m either side.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec4 tint : source_color = vec4(0.8, 0.9, 1.0, 1.0);
uniform float width = 0.012;
void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 side = cross(d, p);
	side = length(side) > 1e-6 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	VERTEX = p + side * UV.x * width * UV.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float core = 1.0 - abs(UV.x);   // white-hot middle, soft edges
	ALBEDO = mix(tint.rgb * 2.0, vec3(2.2), smoothstep(0.55, 0.95, core)) * smoothstep(0.0, 0.5, core);
}
