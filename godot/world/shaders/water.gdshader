// Painted water: clean bands of colour from shore to deep, long lighter brush streaks drifting on the swell, the sky
// picked up at a low angle, bright sun flecks, and two foam lines that breathe against the shore (depth texture).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, specular_disabled;

uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.38, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.25, 0.62, 0.66, 1.0);
uniform float clarity = 4.0;     // metres until the water is fully deep-coloured
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 sky_color : source_color = vec4(0.62, 0.80, 0.95, 1.0);

varying vec3 wpos;
varying float view_dist;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float t = TIME;
	vec3 na = texture(wave_a, wpos.xz * 0.030 + vec2(t * 0.010, t * 0.007)).rgb;
	vec3 nb = texture(wave_b, wpos.xz * 0.075 - vec2(t * 0.014, -t * 0.010)).rgb;
	vec2 w = (na.xy + nb.xy - 1.0);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 bed = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	bed.xyz /= bed.w;
	vec3 to = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float depth = clamp((VERTEX.z - bed.z) * max(abs(to.y), 0.08) * 1.3, 0.0, 100.0);   // roughly straight down
	float dist = -VERTEX.z;
	view_dist = dist;
	// three flat tones with soft, wavering borders
	float k = clamp(depth / clarity + w.x * 0.25, 0.0, 1.0);
	vec3 mid = mix(shallow_color.rgb, deep_color.rgb, 0.55);
	vec3 col = mix(shallow_color.rgb, mid, smoothstep(0.22, 0.36, k));
	col = mix(col, deep_color.rgb, smoothstep(0.62, 0.86, k));
	// brush streaks, long across the swell
	float s = texture(foam_noise, vec2(wpos.x * 0.006 + w.x * 0.03, wpos.z * 0.045 + w.y * 0.05) + t * vec2(0.004, 0.006)).r;
	float s2 = texture(foam_noise, vec2(wpos.x * 0.0027, wpos.z * 0.011) + 0.3 + w * 0.02).r;
	float far = smoothstep(60.0, 500.0, dist);
	col = mix(col, mix(col, sky_color.rgb, 0.15), smoothstep(0.55, 0.66, mix(s, s2, far)) * 0.6);
	col = mix(col, col * vec3(0.70, 0.78, 0.92), smoothstep(0.44, 0.34, mix(s, s2, far)) * 0.5);
	float fres = pow(1.0 - clamp(abs(to.y) + w.y * 0.25, 0.0, 1.0), 4.0);
	col = mix(col, sky_color.rgb, fres * 0.40);
	// shore foam: a line at the edge and one that rolls in
	float n = texture(foam_noise, wpos.xz * 0.09 + vec2(t * 0.012, 0.0)).r;
	float edge = depth + (n - 0.5) * 0.7;
	float roll = fract(depth * 0.75 + t * 0.10 + n * 0.5);
	float foam = smoothstep(0.30, 0.18, edge) + smoothstep(0.80, 0.86, roll) * smoothstep(1.0, 0.94, roll) * smoothstep(1.5, 0.5, depth) * 0.8;
	foam = clamp(foam, 0.0, 1.0) * smoothstep(400.0, 120.0, dist);
	// The depth difference also sees bodies just under the surface. A shore stays shallow half a metre away on every
	// side; round a body the bed drops off, so only a thin line is left there.
	if (foam > 0.0) {
		float deepest = depth;
		for (int i = 0; i < 4; i++) {
			vec2 off = vec2[](vec2(0.55, 0.0), vec2(-0.55, 0.0), vec2(0.0, 0.55), vec2(0.0, -0.55))[i];
			vec4 c = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wpos + vec3(off.x, 0.0, off.y), 1.0));
			vec2 uv = c.xy / c.w * 0.5 + 0.5;
			if (c.w > 0.0 && uv == clamp(uv, 0.0, 1.0)) {
				vec4 n_bed = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
				deepest = max(deepest, (wpos.y - (INV_VIEW_MATRIX * vec4(n_bed.xyz / n_bed.w, 1.0)).y) * 1.3);
			}
		}
		foam = mix(foam, smoothstep(0.10, 0.05, depth) * smoothstep(400.0, 120.0, dist), smoothstep(0.7, 1.0, deepest - depth));
	}
	col = mix(col, vec3(0.93, 0.97, 0.98), foam);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x * 0.5, 1.0, w.y * 0.5)), 0.0)).xyz);
	ROUGHNESS = 1.0;
	ALPHA = clamp(0.62 + k * 0.40 + foam + fres * 0.3, 0.0, 0.99);
}

void light() {
	DIFFUSE_LIGHT += (0.36 + 0.12 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	// Sun glitter: drifting flecks only, fewer towards the edge of the lobe (a solid lobe, or a flat sheen under them,
	// reads as a patch). Near the camera thin glints lie along the swell; further out coarser ones survive the mipmaps.
	float lobe = smoothstep(0.985, 0.997, dot(NORMAL, h));
	float cut = mix(0.30, 0.10, lobe);
	vec2 near_uv = wpos.xz * vec2(0.22, 0.80);
	float near_spark = texture(foam_noise, near_uv + TIME * vec2(0.015, -0.035)).r - texture(foam_noise, near_uv * vec2(0.8, 0.7) - TIME * vec2(0.012, 0.025) + 0.37).r;
	float far_spark = texture(foam_noise, wpos.xz * 0.13 + TIME * vec2(0.03, -0.02)).r - texture(foam_noise, wpos.xz * 0.09 - TIME * vec2(0.025, 0.01)).r;
	float fleck = mix(smoothstep(cut, cut + 0.08, near_spark), smoothstep(cut, cut + 0.08, far_spark), smoothstep(20.0, 70.0, view_dist));
	SPECULAR_LIGHT += smoothstep(0.0, 0.4, lobe) * fleck * 0.75 * ATTENUATION * LIGHT_COLOR / PI;
}
