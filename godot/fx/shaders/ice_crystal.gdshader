// Winter Festival ice crystals (characters/xmas_parts.gd orbiting shards, fx/aura.gd "ice" aura): clear blue crystal
// with a bright fresnel edge. `spin` (rad/s) turns the whole mesh round the model's vertical axis on the GPU (no
// per-frame script); `pulse` lets the frost ground ring breathe. Per-instance parameters: one shared material.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(0.62, 0.9, 1.0, 1.0);
instance uniform float spin = 0.0;
instance uniform float alpha = 0.78;
instance uniform float ring = 0.0;   // 1: a flat frost ring (radial frost from UV-less local position)

varying vec3 lp;

void vertex() {
	float a = TIME * spin;
	float c = cos(a), s = sin(a);
	VERTEX.xz = mat2(vec2(c, -s), vec2(s, c)) * VERTEX.xz;
	NORMAL.xz = mat2(vec2(c, -s), vec2(s, c)) * NORMAL.xz;
	lp = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 col = mix(tint.rgb, vec3(1.0), 0.25 + 0.6 * fres);
	float a = alpha * (0.55 + 0.45 * fres);
	if (ring > 0.5) {   // frost ring: bright at its rim, spiky frost streaks fading inwards, a slow breath
		float r = length(lp.xz);
		float ang = atan(lp.z, lp.x);
		float streak = 0.5 + 0.5 * sin(ang * 23.0) * sin(ang * 7.0 + 1.3);
		float rim = smoothstep(0.55, 0.98, r) * (1.0 - smoothstep(0.98, 1.0, r));
		float breath = 0.8 + 0.2 * sin(TIME * 1.3);
		a = alpha * breath * clamp(rim * (0.35 + 0.65 * streak) + 0.12 * (1.0 - r), 0.0, 1.0);
		col = mix(tint.rgb, vec3(1.0), 0.5 * rim);
	}
	ALBEDO = col;
	ALPHA = a;
}
