// Energy beam on a unit tube (y 0..1, radius 1): a white-hot core, a coloured sheath with hard bands and ragged edges,
// drawn lines racing along it. The head shoots out, the body swells, then thins to a thread and is gone.
//   style: 0 wave · 1 needle · 2 twin twist · 3 broad · 4 lance · 5 ribbon wave · 6 ragged
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled;
instance uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
instance uniform vec4 accent : source_color = vec4(1.0);
instance uniform vec4 dims = vec4(10.0, 0.3, 0.0, 0.0);   // length m, radius m, style, seed
instance uniform float head = 1.0;                      // how far the head has travelled, 0..1
instance uniform float body = 1.0;                      // thickness 0..1
instance uniform float shell = 0.0;                     // 1: the outer layer of loose licks
instance uniform float time = 0.0;
varying float along;
varying float around;
varying vec3 axis_v;

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float len = dims.x; float rad = dims.y; float style = dims.z;
	float t = VERTEX.y * head;
	float m = t * len;                                                     // metres from the hands
	float step_t = floor(time * 18.0) / 18.0;
	float r = mix(0.45, 1.0, smoothstep(0.0, 1.0 + rad * 2.0, m));                   // opens out of the hands
	r *= 1.0 + 0.7 * exp(-pow((head * len - m - rad * 1.4) / (rad * 1.7), 2.0)) * step(style, 5.5) * (style == 1.0 ? 0.0 : 1.0);   // head bulge
	if (style == 4.0) r = mix(0.3, 1.25, smoothstep(0.0, 1.0, VERTEX.y));                   // lance: thick at the point
	r *= smoothstep(-0.02, 0.9, (head * len - m) / max(rad * 1.3, 0.01));                    // round nose
	r *= 1.0 + (n2(vec2(m * 0.9 - step_t * 14.0, dims.w)) - 0.5) * (style == 6.0 ? 1.1 : (style == 1.0 ? 0.1 : 0.32));   // swelling lumps race along
	r *= body * mix(1.0, 1.55, shell);
	vec3 p = vec3(VERTEX.x * rad * r, t * len, VERTEX.z * rad * r);
	if (style == 5.0) {
		p.x += sin(m * 1.5 - time * 16.0) * 0.32 * smoothstep(0.0, 3.0, m);
		p.z += cos(m * 1.5 - time * 16.0) * 0.32 * smoothstep(0.0, 3.0, m);
	}
	axis_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	along = m;
	around = atan(VERTEX.z, VERTEX.x);
	VERTEX = p;
}

void fragment() {
	vec3 v = VIEW - axis_v * dot(VIEW, axis_v);   // looked at across the tube, even from behind the fighter
	float face = clamp(dot(normalize(NORMAL), normalize(v)), 0.0, 1.0);
	float across = sqrt(1.0 - face * face);                                          // 0 middle, 1 silhouette
	float rad = dims.y; float style = dims.z;
	float t = floor(time * 18.0) / 18.0;
	float fine = n2(vec2(along * 1.6 / (0.4 + rad) - t * 30.0, around * 2.0 + dims.w));
	float lines = n2(vec2(along * 0.45 - t * 22.0, around * 5.5 + dims.w * 3.0));
	float twist = style == 2.0 ? 0.5 + 0.5 * sin(around * 2.0 + along * 2.2 - time * 26.0) : 0.0;
	float w = clamp(fwidth(across), 0.01, 0.2);
	vec3 col; float a;
	if (shell > 0.5) {   // loose licks torn off the sheath
		float lick = n2(vec2(along * 0.7 / (0.4 + rad) - t * 17.0, around * 2.5 + 7.0)) * (0.5 + 0.7 * smoothstep(0.2, 0.9, across));
		a = smoothstep(0.56, 0.60, lick) * smoothstep(0.3, 1.2, along);
		col = mix(tint.rgb * 1.1, mix(tint.rgb, vec3(1.0), 0.6) * 1.3, smoothstep(0.68, 0.71, lick));
		a *= 0.85;
	} else {
		float core_w = (style == 1.0 ? 0.55 : 0.40) + (fine - 0.5) * 0.34 + twist * 0.12;
		float mid_w = 0.66 + (fine - 0.5) * 0.18;
		vec3 light = mix(tint.rgb, vec3(1.0), 0.38) * 1.15;
		col = mix(vec3(1.7), light, smoothstep(core_w - w, core_w + w, across));
		col = mix(col, tint.rgb * 0.95, smoothstep(mid_w - w, mid_w + w, across));
		col = mix(col, mix(tint.rgb * 0.55, accent.rgb, 0.15), smoothstep(0.945, 0.965, across));   // dark contour, as an ink line
		col = mix(col, light, smoothstep(0.66, 0.69, lines) * step(core_w, across) * 0.9);
		if (style == 2.0) col = mix(col, accent.rgb * 0.75, smoothstep(0.80, 0.84, twist) * step(core_w * 0.75, across));
		a = 1.0;
	}
	ALBEDO = col * a;
	ALPHA = a * (shell > 0.5 ? 0.55 : 0.96);
}
