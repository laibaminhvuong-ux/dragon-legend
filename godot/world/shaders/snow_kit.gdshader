// Snow village models (tools/blender/world_snow_models.py): one trim sheet, baked AO in the vertex colour, snow that
// settles on up-facing surfaces open to the sky. Cabins are fitted to their rules footprint here: `fit`/`base` hold the
// building's and the model's half width, half depth and wall height (base.x = 0: an ordinary prop); see UV2 in the tool.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/snow_paint.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;   // r emission, g roughness, b snow
uniform float glow = 1.5;
instance uniform vec4 fit = vec4(0.0);
instance uniform vec4 base = vec4(0.0);
instance uniform vec2 slope = vec2(0.0);    // the ground's rise per metre along local x / z (drifts follow it)
instance uniform vec4 wood_tint : source_color = vec4(1.0);
varying vec3 wpos;
varying vec3 wn;
varying vec3 room;    // > 0 on all axes: inside a cabin, where no snow settles

vec2 fit1(float v, float from, float to, float keep_in, float keep_out) {   // moved value, scale
	float a = abs(v), lo = keep_in, hi = from - keep_out;
	if (a <= lo) return vec2(v, 1.0);
	if (a >= hi) return vec2(sign(v) * (a + to - from), 1.0);
	float s = (to - keep_out - lo) / (hi - lo);
	return vec2(sign(v) * (lo + (a - lo) * s), s);
}

void vertex() {
	if (base.x > 0.0) {
		vec3 s = vec3(1.0);
		if (UV2.x > 150.0 && UV2.x < 250.0) {           // roof
			s.xz = fit.xy / base.xy;
			VERTEX.xz *= s.xz;
			VERTEX.y += fit.z - base.z;
		} else if (UV2.x > 50.0) {                       // walls, drift
			vec2 x = fit1(VERTEX.x, base.x, fit.x, 1.3, 1.0), z = fit1(VERTEX.z, base.y, fit.y, 0.0, 1.0);
			VERTEX.x = x.x; VERTEX.z = z.x; s.x = x.y; s.z = z.y;
			if (VERTEX.y > base.z - 0.01) VERTEX.y += fit.z - base.z;
			else if (VERTEX.y > 2.55) { s.y = (fit.z - 2.55) / (base.z - 2.55); VERTEX.y = 2.55 + (VERTEX.y - 2.55) * s.y; }
			if (UV2.x > 250.0) VERTEX.y += clamp(dot(slope, VERTEX.xz), -1.5, 1.5);
		} else {                                         // rigid part on its anchor
			VERTEX.x += fit1(UV2.x, base.x, fit.x, 1.3, 1.0).x - UV2.x;
			VERTEX.z += fit1(UV2.y, base.y, fit.y, 0.0, 1.0).x - UV2.y;
		}
		NORMAL = normalize(NORMAL / s);
	}
	room = base.x > 0.0 ? vec3(fit.xy - 0.2 - abs(VERTEX.xz), fit.z - VERTEX.y) : vec3(-1.0);   // 0.2: half a wall
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 mask = texture(mask_tex, UV);
	vec3 col = texture(albedo_tex, UV).rgb;
	col *= mix(vec3(1.0), wood_tint.rgb * 1.3, COLOR.a);
	col *= mix(vec3(0.80, 0.78, 0.86), vec3(1.14, 1.10, 1.02), COLOR.b);
	float settle = COLOR.g * smoothstep(0.62, 0.74, wn.y + (sp_noise(wpos.xz * 3.1 + wpos.y) - 0.5) * 0.45) * smoothstep(0.35, 0.6, COLOR.r);
	float snow = max(mask.b, settle) * (1.0 - step(0.0, min(room.x, min(room.y, room.z))));
	col = mix(col, snow_paint(wpos), snow);
	vec3 ao = mix(vec3(0.42, 0.32, 0.40), vec3(1.0), smoothstep(0.0, 0.85, COLOR.r));   // painted occlusion: violet-brown, blue on snow
	ao = mix(ao, mix(vec3(0.42, 0.52, 0.78), vec3(1.0), smoothstep(0.1, 0.9, COLOR.r)), snow);
	ALBEDO = col * ao;
	AO = mix(0.5, 1.0, COLOR.r);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - 0.8 * snow;
	ROUGHNESS = mix(mask.g, 0.8, snow);
	SPECULAR = 0.25;
	float dist = -VERTEX.z;
	EMISSION = texture(albedo_tex, UV).rgb * mask.r * glow
		+ vec3(1.0, 0.97, 0.9) * snow * COLOR.g * snow_glint(wpos, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, dist) * 0.8;
}

void light() {
	DIFFUSE_LIGHT += paint_light(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;
}
