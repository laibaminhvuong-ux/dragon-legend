// Afterimage: the fighter's pose as a flat colour cut with speed lines, with a bright contour.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float fade = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float cut = step(fract(wp.y * 9.0 + sin(wp.y * 3.0) * 0.4), 0.15 + fade * 0.95);
	float a = mix(0.55, 0.95, smoothstep(0.52, 0.58, rim)) * cut * smoothstep(0.0, 0.35, fade);
	ALBEDO = mix(tint.rgb * 0.8, mix(tint.rgb, vec3(1.0), 0.5) * 1.3, smoothstep(0.52, 0.58, rim)) * a;
	ALPHA = a;
}
