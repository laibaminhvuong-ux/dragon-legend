// Village street: cobbles under packed snow, bare in the wheel ruts, melting into the painted ground snow at its edges.
// UV: x metres from the centre line, y metres along. COLOR.r: 1 on the road .. 0 at the outer edge. `path`: a trodden footpath.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/snow_paint.gdshaderinc"
uniform sampler2D cobble_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // a = height
uniform sampler2D cobble_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float path = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n1 = sp_noise(wpos.xz * 0.55), n2 = sp_noise(wpos.xz * 1.9 + 11.0);
	float wob = (sp_noise(vec2(UV.y * 0.22, 3.0)) - 0.5) * 0.7;
	float edge = COLOR.r + (n1 - 0.5) * 0.5 + (n2 - 0.5) * 0.35;
	vec3 snow = snow_paint(wpos);
	vec3 packed = mix(vec3(0.46, 0.53, 0.70), vec3(0.62, 0.68, 0.80), smoothstep(0.38, 0.46, n1 * 0.6 + n2 * 0.4));
	packed = mix(packed, vec3(0.50, 0.44, 0.42), 0.30 * smoothstep(0.55, 0.62, n2));   // a little earth walked in
	float rut = exp(-pow((abs(UV.x + wob) - 1.15) / 0.52, 2.0));
	vec2 cuv = wpos.xz / 2.6;
	vec4 cob = texture(cobble_tex, cuv);
	// the snow line rises and falls: cobble tops show first
	float level = mix(0.86, 0.02, clamp(rut * 1.1 + (n1 - 0.45) * 1.1, 0.0, 1.0)) + (1.0 - smoothstep(0.35, 0.95, edge)) + path * 2.0;
	float fill = smoothstep(cob.a - 0.10, cob.a + 0.06, level);
	float on = smoothstep(0.30, 0.44, edge);
	vec3 col = mix(cob.rgb * vec3(0.92, 0.94, 1.02), packed, fill);
	float lip = smoothstep(0.24, 0.32, edge) * smoothstep(0.50, 0.40, edge);   // the shoulder's painted shadow line
	col = mix(snow, col, on);
	ALBEDO = mix(col, col * vec3(0.72, 0.80, 0.94), lip * 0.7);
	NORMAL_MAP = mix(texture(cobble_normal, cuv).rgb, vec3(0.5, 0.5, 1.0), max(fill, 1.0 - on));
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.62, 0.85, fill);
	SPECULAR = 0.3;
	EMISSION = vec3(1.0, 0.97, 0.9) * (1.0 - on) * snow_glint(wpos, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, -VERTEX.z) * 0.8;
}
void light() { DIFFUSE_LIGHT += paint_light(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI; }
