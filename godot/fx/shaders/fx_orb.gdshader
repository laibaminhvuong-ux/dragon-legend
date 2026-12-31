// Energy ball drawn on a camera-facing card (quad -1..1): white heart, hard colour bands, flame licks round the edge at a
// stepped frame rate. style: 0 blast · 1 dark star (black heart, glowing rim) · 2 gathered light (swirling veins, soft veil)
// 3 dome (clear inside, bright rim, travelling hex cells) · 4 rays (a burst of light spokes) · 5 destruction (spinning shards)
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
instance uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
instance uniform vec4 accent : source_color = vec4(1.0);
instance uniform float style = 0.0;
instance uniform float power = 1.0;    // opacity / dissolve 0..1
instance uniform float time = 0.0;
instance uniform float seed = 0.0;
varying float size;

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float ring_noise(float ang, float q, float freq) {   // noise round the circle without a seam
	return n2(vec2(cos(ang), sin(ang)) * freq + vec2(q, seed));
}

void vertex() {
	size = length(MODEL_MATRIX[0].xyz);
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX = c + vec3(VERTEX.xy * size, 0.0) - normalize(c) * min(size * 0.35, 0.8);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y;
	float d = length(p); float ang = atan(p.y, p.x);
	float t = floor(time * 14.0);
	float w = clamp(fwidth(d) * 1.2, 0.004, 0.1);
	vec3 light = mix(tint.rgb, vec3(1.0), 0.42) * 1.15;
	vec3 col = tint.rgb; float a = 0.0;
	if (style < 2.5) {
		float lick = ring_noise(ang + time * 1.5, t * 0.37, 3.2) * 0.6 + ring_noise(ang - time, t * 0.61 + 9.0, 7.0) * 0.4;
		float edge = 0.56 + 0.40 * smoothstep(0.45, 0.85, lick);
		if (style > 1.5) edge = 0.70 + 0.22 * smoothstep(0.4, 0.9, lick);
		a = 1.0 - smoothstep(edge - w, edge + w, d);
		float swirl = n2(vec2(ang * 1.9 + d * 5.0 - time * 3.0, d * 5.0 - time * 1.5));
		col = mix(tint.rgb * 0.95, light, 1.0 - smoothstep(0.47 - w, 0.47 + w, d));
		if (style < 0.5) {
			float heart = 0.31 + (lick - 0.5) * 0.18;
			col = mix(col, vec3(1.7), 1.0 - smoothstep(heart - w, heart + w, d));
		} else if (style < 1.5) {   // dark star
			float heart = 0.47 + (lick - 0.5) * 0.05;
			vec3 dark = mix(vec3(0.02, 0.0, 0.05), tint.rgb * 0.45, smoothstep(0.62, 0.66, swirl));
			col = mix(col * 1.2, dark, 1.0 - smoothstep(heart - w, heart + w, d));
			col = mix(col, vec3(1.8), smoothstep(0.03, 0.02, abs(d - heart - 0.03)));
		} else {                    // gathered light
			col = mix(tint.rgb, light, smoothstep(0.42, 0.46, swirl));
			col = mix(col, vec3(1.9), smoothstep(0.66, 0.70, swirl + (0.5 - d) * 0.5));
			a *= mix(0.95, 0.72, smoothstep(0.3, 0.75, d));
			col = mix(col, vec3(1.9), smoothstep(edge - 0.07, edge - 0.05, d));
		}
	} else if (style < 3.5) {     // dome
		float z = sqrt(max(0.0, 1.0 - d * d / 0.86));
		vec2 q = p / (0.45 + z) * 5.0 + vec2(0.0, time * 0.4);
		vec2 r = vec2(1.0, 1.732); vec2 ga = mod(q, r) - r * 0.5; vec2 gb = mod(q - r * 0.5, r) - r * 0.5;
		vec2 g = dot(ga, ga) < dot(gb, gb) ? ga : gb; g = abs(g);
		float hex = max(g.x, dot(g, vec2(0.5, 0.866)));
		float inside = 1.0 - smoothstep(0.92 - w, 0.92 + w, d);
		float rim = smoothstep(0.80 - w, 0.80 + w, d);
		float cell = smoothstep(0.43, 0.46, hex) * (0.25 + 0.75 * smoothstep(0.5, 0.6, fract(d * 0.8 - time * 0.7)));
		a = inside * max(max(rim * 0.9, cell * 0.65), 0.12);
		col = mix(mix(tint.rgb, light, cell), vec3(1.7), smoothstep(0.87 - w, 0.87 + w, d));
	} else if (style < 4.5) {     // rays
		float s1 = ring_noise(ang, floor(time * 12.0) * 0.7, 9.0); float s2 = ring_noise(ang + 1.7, 3.0, 4.0);
		float reach = 0.35 + 0.65 * smoothstep(0.45, 0.75, s1 * 0.7 + s2 * 0.4);
		a = 1.0 - smoothstep(reach - 0.05, reach, d);
		col = mix(tint.rgb * 1.1, light, 1.0 - smoothstep(0.55, 0.57, d / reach));
		col = mix(col, vec3(1.7), 1.0 - smoothstep(0.30, 0.32, d / reach));
		a *= mix(1.0, 0.65, d);
	} else {                      // destruction: a hollow whirl of shards
		float spin = ang + time * 5.0 + d * 4.0;
		float sh = abs(fract(spin / TAU * 7.0) - 0.5) * 2.0;
		float band = smoothstep(0.25, 0.30, d) * (1.0 - smoothstep(0.90, 0.95, d));
		a = band * smoothstep(d * 0.9, d * 0.9 + 0.06, sh);
		col = mix(tint.rgb * 0.8, light, smoothstep(0.86, 0.9, sh));
		float heart = 1.0 - smoothstep(0.24 - w, 0.24 + w, d);
		a = max(a, heart); col = mix(col, vec3(0.04, 0.0, 0.05), heart);
		col = mix(col, vec3(1.8), smoothstep(0.03, 0.02, abs(d - 0.25)));
	}
	float gone = n2(p * 6.0 + seed);   // dissolves in ragged holes, never a plain fade
	a *= smoothstep(gone * 0.9, gone * 0.9 + 0.08, power);
	ALBEDO = col * a;
	ALPHA = a * (style > 2.5 && style < 3.5 ? 0.7 : 0.92);
}
