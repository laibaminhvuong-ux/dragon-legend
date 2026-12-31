// Trees, bushes and alien plants (tools/blender/world_nature_models.py), painted: three leaf colours per world, clear
// light and shade masses, a little colour shift per plant. COLOR: r depth (dark under the crown), g how freely it moves
// in the world wind, b tone, a what it is: 0 bark, 0.5 leaf-spray card, 1 solid leaf mass.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://world/shaders/snow_paint.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 leaf_dark : source_color = vec4(0.16, 0.36, 0.22, 1.0);
uniform vec4 leaf_mid : source_color = vec4(0.32, 0.56, 0.24, 1.0);
uniform vec4 leaf_light : source_color = vec4(0.60, 0.77, 0.34, 1.0);
uniform vec4 bark_dark : source_color = vec4(0.30, 0.20, 0.19, 1.0);
uniform vec4 bark_light : source_color = vec4(0.62, 0.47, 0.34, 1.0);
uniform float glow = 0.0;
uniform float dabs = 2.4;            // size of the brush marks on solid leaf masses (per metre)
uniform vec4 foot : source_color = vec4(0.0);   // crystals: the ground's shade climbs the lowest two metres (a = how much), so they stand in it from afar
global uniform vec4 wind_field;      // xy direction (world x, z), z strength, w gustiness
global uniform float wind_time;
varying vec3 local;
varying float own;

void vertex() {
	local = VERTEX;
	vec3 at = MODEL_MATRIX[3].xyz;
	own = sp_hash(floor(at.xz * 3.0));
	float ph = dot(at.xz, vec2(0.37, 0.61)), k = COLOR.g * wind_field.z;
	float lean = 0.5 + wind_field.w * (sin(dot(at.xz, wind_field.xy) * 0.035 - wind_time * 0.9) * 0.5 + 0.5) * 0.6 + sin(wind_time * 1.25 + ph) * 0.4;
	vec3 push = vec3(wind_field.x, 0.0, wind_field.y) * lean * 0.22
		+ vec3(sin(wind_time * 2.9 + dot(VERTEX, vec3(0.9, 1.3, 0.7))), sin(wind_time * 2.3 + dot(VERTEX, vec3(1.1, 0.4, 1.3)) + ph), cos(wind_time * 2.6 + dot(VERTEX, vec3(1.2, 0.8, 0.5)))) * 0.05;
	VERTEX += (vec4(push * k, 0.0) * MODEL_MATRIX).xyz / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 0.01);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;   // the baked normals already face out of the crown
	vec3 col;
	if (COLOR.a < 0.2) {
		float n = sp_noise(vec2(UV.x * 9.0, UV.y * 0.9 + own * 7.0)) * 0.6 + sp_noise(vec2(UV.x * 21.0, UV.y * 2.6)) * 0.4 + (COLOR.b - 0.5) * 0.3;
		if (UV.x > 0.9) n = mix(n, sp_noise(vec2(0.0, UV.y * 0.9 + own * 7.0)) * 0.6 + 0.2, (UV.x - 0.9) * 10.0);
		col = mix(bark_dark.rgb, mix(bark_dark.rgb, bark_light.rgb, 0.55), smoothstep(0.34, 0.42, n));
		col = mix(col, bark_light.rgb, smoothstep(0.56, 0.64, n)) * mix(0.55, 1.0, COLOR.r);
	} else {
		float v;
		if (COLOR.a < 0.75) {
			vec4 t = texture(leaves, UV);
			ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.45;
			v = t.r * 0.62 + t.g * 0.10 + 0.02;
		} else {
			vec3 p = local * dabs;
			v = (sp_noise(p.xz + p.y * vec2(0.7, 1.3)) * 0.65 + sp_noise((p.xy + p.z * vec2(1.1, 0.6)) * 2.1) * 0.35) * 0.55 + 0.12;
		}
		v += (COLOR.r - 0.60) * 0.52 + (COLOR.b - 0.5) * 0.16;
		col = mix(leaf_dark.rgb, leaf_mid.rgb, smoothstep(0.26, 0.38, v));
		col = mix(col, leaf_light.rgb, smoothstep(0.55, 0.68, v));
		col *= mix(vec3(0.88, 0.95, 1.08), vec3(1.14, 1.04, 0.84), own);
	}
	col = mix(col, foot.rgb, foot.a * smoothstep(2.4, 0.3, local.y));
	ALBEDO = col;
	AO = mix(0.8, 1.0, COLOR.r);
	EMISSION = col * glow * COLOR.a;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (paint_light(nl * 0.85 + 0.12) + 0.10 * max(dot(-LIGHT, VIEW), 0.0)) * ATTENUATION * LIGHT_COLOR / PI;
}
