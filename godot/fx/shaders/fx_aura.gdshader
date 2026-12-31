// Anime flame aura: a hand-timed flipbook (assets/fx/fx_aura*.png, 12 drawings a second) on a card that turns with the
// camera and stands behind the fighter; a second card in front shows only the feet licks and a few thin streaks, so the
// body stays readable. Hard bands: saturated rim, light flame, hot inner line. Per-instance parameters, shared material.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 4.0);
instance uniform vec4 color : source_color = vec4(1.0, 0.85, 0.3, 1.0);
instance uniform vec4 core : source_color = vec4(1.0, 1.0, 0.9, 1.0);
instance uniform float time = 0.0;
instance uniform float burst = 0.0;
instance uniform float front = 0.0;
instance uniform float strength = 1.0;
instance uniform float flicker = 0.8;

void vertex() {   // the card stands upright and faces the camera round its vertical axis
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 up = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float s = length(up);
	up /= s;
	vec3 mid = o + up * s;
	vec3 side = normalize(cross(up, -mid));
	float grow = 1.0 + burst * 0.22;
	vec3 p = o + side * VERTEX.x * s * grow * 1.06 + up * VERTEX.y * s * (1.0 + burst * 0.45);
	p += normalize(mid) * s * (front > 0.5 ? -0.42 : 0.42);   // behind / in front of the body
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float n = cells.x * cells.y;
	float f = mod(floor(time * (9.0 + 5.0 * flicker)) + front * 5.0, n);
	vec2 uv = UV;
	if (front > 0.5) uv.x = 1.0 - uv.x;
	vec3 t = texture(sheet, (vec2(mod(f, cells.x), floor(f / cells.x)) + clamp(uv, 0.003, 0.997)) / cells).rgb;
	float w = clamp(fwidth(t.r) * 0.8, 0.004, 0.2);
	float shape = smoothstep(0.5 - w, 0.5 + w, t.r);
	float y = 4.2 - UV.y * 4.4;                               // metres above the feet
	float x = (UV.x - 0.5) * 2.2;
	float inner = smoothstep(0.5 - w, 0.5 + w, t.g);
	float deep = smoothstep(0.66 - w, 0.66 + w, t.g);         // inside the hot line: nearly clear
	float streak = smoothstep(0.45, 0.6, t.b);
	vec3 vivid = max(mix(vec3(dot(color.rgb, vec3(0.3, 0.59, 0.11))), color.rgb, 1.35), vec3(0.0));
	vec3 rim = vivid * 0.85;
	vec3 flame = mix(vivid, core.rgb, 0.22) * 1.05;
	vec3 hot = core.rgb * 1.2;
	vec3 col = mix(rim, flame, smoothstep(0.62 - w, 0.62 + w, t.r));
	col = mix(col, hot, inner);
	float a = mix(0.78, 0.92, inner);
	col = mix(col, mix(color.rgb, core.rgb, 0.3), deep);
	a = mix(a, 0.20 + burst * 0.3, deep);
	col = mix(col, hot, streak * deep);
	a = max(a, streak * deep * 0.6);
	a *= shape * strength;
	if (front > 0.5) {
		float low = smoothstep(0.75, 0.15, y + 0.25 * sin(x * 9.0 + floor(time * 12.0)));   // feet licks only
		a *= max(low * (1.0 - deep * 0.6) * 0.8, streak * 0.45);
	}
	ALBEDO = col * a;
	ALPHA = a * 0.85;
}
