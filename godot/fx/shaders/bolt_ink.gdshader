// Lightning round a transformed fighter (fx/aura_bolts.gd): flat cel bands on a camera-facing ribbon, white core, coloured
// band, dark edge. Blended, not added, so it shows in front of a bright sky or snow; never thinner than a few pixels.
// NORMAL = direction of the line, UV.x = side (-1..1), UV.y = width scale.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec4 tint : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float width = 0.034;    // m, half a ribbon with its edge
instance uniform float strength = 1.0;
void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 side = cross(d, p);
	side = length(side) > 1e-6 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float px = 2.0 * -p.z / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;   // one pixel in metres here
	VERTEX = p + side * UV.x * max(width, px * 6.5) * UV.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float x = abs(UV.x);
	float w = fwidth(UV.x);
	vec3 ink = tint.rgb * vec3(0.05, 0.10, 0.30);
	vec3 c = mix(vec3(1.35), tint.rgb * 1.05, smoothstep(0.30 - w, 0.30 + w, x));
	ALBEDO = mix(c, ink, smoothstep(0.66 - w, 0.66 + w, x));
	ALPHA = (1.0 - smoothstep(1.0 - 2.0 * w, 1.0, x)) * strength;
}
