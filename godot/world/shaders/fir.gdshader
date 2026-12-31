// Fir boughs (painted sprite on bent cards): soft wrapped light from the baked up-and-out normals, a dark heart, tips
// that stir in the world wind. COLOR: r depth (dark near the trunk), b tone, a how far out the vertex is.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://world/shaders/snow_paint.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
global uniform vec4 wind_field;
global uniform float wind_time;
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = dot(w.xz, vec2(0.7, 0.45));
	float k = COLOR.a * COLOR.a * wind_field.z;
	VERTEX.y += sin(wind_time * 2.1 + ph) * 0.06 * k;
	VERTEX.x += sin(wind_time * 1.3 + ph * 0.6) * 0.05 * k;
	wpos = w;
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float deep = smoothstep(0.35, 1.0, COLOR.r);
	ALBEDO = c.rgb * mix(vec3(0.36, 0.42, 0.62), vec3(1.0), deep) * mix(0.88, 1.12, COLOR.b);
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= vec3(0.55, 0.62, 0.8); }
	ROUGHNESS = 1.0;
	AO = deep;
}
void light() { DIFFUSE_LIGHT += paint_light(dot(NORMAL, LIGHT) * 0.75 + 0.2) * ATTENUATION * LIGHT_COLOR / PI; }
