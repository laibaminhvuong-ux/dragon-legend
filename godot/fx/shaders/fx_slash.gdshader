// Brush-stroke swing (arc strip: UV.x along the swing, UV.y across), helix bands and blade rims. The stroke races along
// its path, then breaks into dry-brush lines from the tail. Per-instance parameters, one shared material.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float k = 0.0;        // 0..1 life
instance uniform float loop = 0.0;     // 1: a closed / endless band (helix, blade rim) that flows instead of ending
instance uniform float time = 0.0;
instance uniform float strength = 1.0;
float h1(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void fragment() {
	float x = UV.x; float y = UV.y;
	float bristle = h1(floor(y * 9.0)); float bristle2 = h1(floor(y * 17.0) + 3.0);
	float a; float hot;
	if (loop > 0.5) {
		float f = fract(x * 6.0 - time * 3.0 + bristle * 0.3);
		a = smoothstep(0.0, 0.08, y) * smoothstep(1.0, 0.92, y) * mix(0.75, 1.0, step(0.35, f)) * strength;
		hot = step(0.28, y) * step(y, 0.72);
	} else {
		float lead = min(1.0, k * 3.2);
		float tail = smoothstep(0.25, 1.0, k) * 1.15 + bristle * 0.25 * smoothstep(0.2, 0.7, k);
		float thick = sin(clamp(x / max(lead, 0.01), 0.0, 1.0) * PI * 0.62 + 0.5) * (1.0 - k * 0.45);   // tapered at both ends
		float e = abs(y - 0.62) / max(thick * 0.6, 0.001);
		a = step(x, lead) * step(tail, x + 0.02) * (1.0 - smoothstep(0.9, 1.0, e));
		a *= 1.0 - step(0.72, bristle2) * smoothstep(0.1, 0.5, k) * step(e, 2.0);
		hot = 1.0 - smoothstep(0.42, 0.48, e);
		a *= strength;
	}
	vec3 col = mix(tint.rgb * 1.05, mix(tint.rgb, vec3(1.0), 0.75) * 1.6, hot);
	ALBEDO = col * a;
	ALPHA = a * 0.8;
}
