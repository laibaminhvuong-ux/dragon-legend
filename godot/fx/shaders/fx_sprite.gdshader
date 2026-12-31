// Every small combat sprite (smoke, stars, wisps, rocks, streaks, lightning, rings, dust) in one MultiMesh and one draw
// call (fx/fx_pool.gd). An instance holds its launch state; the vertex shader flies it, so nothing runs per frame on the CPU.
//   instance basis: x = velocity (or the plane normal in mode 2) · y = size at birth, size at death, birth time · z = life, gravity, drag
//   INSTANCE_CUSTOM: x = first cell + 64 * number of frames · y = rotation · z = mode (0 billboard, 1 stretched along its motion, 2 flat
//   on the plane) + 4 * spin sign · w = heat (0 = cel-shaded matter, >0 = glowing energy)
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
varying vec4 tint;
varying flat vec2 cell;
varying flat float heat;
varying flat float k;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 s = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	float age = now - s.z;
	k = age / max(l.x, 0.001);
	heat = INSTANCE_CUSTOM.w;
	tint = COLOR;
	tint.a *= smoothstep(1.2, 3.0, length((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz));   // never a wall in front of the lens
	if (k < 0.0 || k >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 1.0);   // asleep: no area, nothing drawn
	} else {
		float mode = mod(INSTANCE_CUSTOM.z, 4.0);
		float frames = floor(INSTANCE_CUSTOM.x / 64.0);
		float f = mod(INSTANCE_CUSTOM.x, 64.0) + min(floor(k * frames), max(frames - 1.0, 0.0));
		cell = vec2(mod(f, 8.0), floor(f / 8.0));
		float grow = 1.0 - (1.0 - k) * (1.0 - k);
		float size = mix(s.x, s.y, grow);
		vec3 p = MODEL_MATRIX[3].xyz;
		float travel = l.z > 0.01 ? (1.0 - exp(-l.z * age)) / l.z : age;
		float rot = INSTANCE_CUSTOM.y + (INSTANCE_CUSTOM.z >= 4.0 ? age * 5.0 : 0.0);
		vec2 q = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * (VERTEX.xy * size);
		if (mode > 1.5) {
			vec3 n = normalize(vel);
			vec3 a = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			VERTEX = (VIEW_MATRIX * vec4(p + a * q.x + cross(n, a) * q.y, 1.0)).xyz;
		} else {
			p += vel * travel + vec3(0.0, 0.5 * l.y * age * age, 0.0);
			vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
			if (mode > 0.5) {
				vec3 dir = mat3(VIEW_MATRIX) * vel;
				vec3 along = normalize(dir + vec3(1e-5, 0.0, 0.0));
				vec3 side = normalize(cross(along, c) + vec3(0.0, 1e-5, 0.0));
				VERTEX = c + along * VERTEX.x * size + side * VERTEX.y * size * 0.16;
			} else {
				VERTEX = c + vec3(q, 0.0) - normalize(c) * size * 0.3;   // nearer the eye: the ground cuts less of it
			}
		}
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec3 t = texture(sheet, (cell + clamp(UV, 0.004, 0.996)) / 8.0).rgb;
	float w = clamp(fwidth(t.r), 0.004, 0.2);
	float cut = 0.5 + 0.35 * smoothstep(0.65, 1.0, k) * step(0.001, heat);
	float a = smoothstep(cut - w, cut + w, t.r) * tint.a;
	vec3 col;
	if (heat > 0.0) {
		float d = t.r - cut;   // hard bands: rim colour, light colour, white heat
		col = mix(tint.rgb * 0.9, mix(tint.rgb, vec3(1.0), 0.42) * 1.12, smoothstep(0.05 - w, 0.05 + w, d));
		col = mix(col, vec3(1.6), smoothstep(0.17 - w, 0.17 + w, d) * step(k, 0.8) * step(0.9, heat));
	} else {
		float g = max(fwidth(t.g), 0.01);
		col = mix(tint.rgb * vec3(0.52, 0.5, 0.6), tint.rgb * 0.82, smoothstep(0.42 - g, 0.42 + g, t.g));
		col = mix(col, min(tint.rgb * 1.18 + 0.05, vec3(1.0)), smoothstep(0.72 - g, 0.72 + g, t.g));
		float ink = max(smoothstep(0.35, 0.65, t.b) * 0.4, 1.0 - smoothstep(0.5 + w, 0.5 + w * 2.0 + 0.03, t.r));
		col = mix(col, tint.rgb * vec3(0.2, 0.18, 0.24), ink * 0.75);
	}
	ALBEDO = col * a;
	ALPHA = a * (1.0 - min(heat, 1.0) * 0.35);
}
