// Boulders and pebbles: the cliffs' painted planes on chunky shapes, a grassy or snowy cap where the world has one.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;
#include "res://world/shaders/snow_paint.gdshaderinc"
#include "res://world/shaders/rock_paint.gdshaderinc"
uniform vec4 rock_tint = vec4(1.0);
uniform mat3 cap_ramp = mat3(0.2);    // the ground's grass paints (linear)
uniform float cap = 0.0;
uniform vec4 snow_regions[4];
uniform int snow_region_count = 0;
varying vec3 wpos;
varying vec3 wn;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn); float v;
	vec4 r = painted_rock(wpos + MODEL_MATRIX[3].zxy * 0.7, n, 5.5, v);
	vec3 col = rock_tones(v * 0.75 + 0.20 + n.y * 0.16 + (COLOR.b - 0.5) * 0.25) * mix(vec3(0.94, 0.97, 1.06), vec3(1.08, 1.0, 0.9), r.a) * rock_tint.rgb;
	float brush = (sp_noise(wpos.xz * 3.3 + wpos.y) - 0.5) * 0.4;
	col = mix(col, mix(cap_ramp[0], cap_ramp[1], smoothstep(0.4, 0.6, v + brush)), cap * smoothstep(0.80, 0.86, n.y + brush));
	for (int i = 0; i < snow_region_count; i++)
		col = mix(col, snow_paint(wpos), step(distance(wpos.xz, snow_regions[i].xy), snow_regions[i].z * 1.2) * smoothstep(0.52, 0.62, n.y + brush));
	ALBEDO = col * mix(vec3(0.52, 0.47, 0.56), vec3(1.0), smoothstep(0.0, 0.8, COLOR.r));
	ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += paint_light(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI; }
