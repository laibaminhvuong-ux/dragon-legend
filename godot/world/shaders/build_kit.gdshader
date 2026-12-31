// Town models (tools/blender/town_models.py): one trim atlas, baked occlusion in the vertex colour, three tints per building.
// Buildings are fitted to their rules footprint here: `fit` = half width, half depth, wall height, seed; `base` = the
// model's own, w = the height where walls start to stretch, negative for models that scale evenly (round ones, blocks).
// base.x = 0: an ordinary prop; base.x < 0: turns round its z axis at that speed (windmill sails). UV2.x: 60 wall, 70 roof, else a rigid part's anchor (UV2 = x, z), so doors never stretch.
// COLOR: r occlusion, g flutter in the wind, b tone, a which tint (0 none, 1/3 wall, 2/3 roof, 1 accent).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/build_paint.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;   // r glow, g roughness, b metal, a 1 tintable .. 0.5 glass
uniform float glow = 0.55;
instance uniform vec4 fit = vec4(0.0);
instance uniform vec4 base = vec4(0.0);
instance uniform vec4 tint_wall : source_color = vec4(1.0);
instance uniform vec4 tint_roof : source_color = vec4(0.69, 0.27, 0.18, 1.0);
instance uniform vec4 tint_accent : source_color = vec4(0.18, 0.42, 0.62, 1.0);
varying vec3 wpos;
varying flat vec3 tint;
varying flat float seed;
varying float foot;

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
		vec2 k = fit.xy / base.xy;
		bool even = base.w < 0.0;
		float low = abs(base.w);
		if (UV2.x > 65.0) {                                // roof: grows with the footprint, sits on the wall
			s = vec3(k.x, min(k.x, k.y), k.y);
			VERTEX.xz *= k;
			VERTEX.y = fit.z + (VERTEX.y - base.z) * s.y;
		} else if (UV2.x > 50.0) {                         // walls
			if (even) { s.xz = k; VERTEX.xz *= k; }
			else {
				vec2 x = fit1(VERTEX.x, base.x, fit.x, 1.5, 0.9), z = fit1(VERTEX.z, base.y, fit.y, 0.0, 0.9);
				VERTEX.x = x.x; VERTEX.z = z.x; s.x = x.y; s.z = z.y;
			}
			if (VERTEX.y > low) { s.y = (fit.z - low) / (base.z - low); VERTEX.y = low + (VERTEX.y - low) * s.y; }
		} else if (even) VERTEX.xz += UV2 * (k - 1.0);     // rigid part on its anchor
		else {
			VERTEX.x += fit1(UV2.x, base.x, fit.x, 1.5, 0.9).x - UV2.x;
			VERTEX.z += fit1(UV2.y, base.y, fit.y, 0.0, 0.9).x - UV2.y;
		}
		NORMAL = normalize(NORMAL / s);
	}
	else if (base.x < 0.0) {
		float a = TIME * base.x;
		mat2 m = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xy = m * VERTEX.xy; NORMAL.xy = m * NORMAL.xy;
	}
	foot = base.x < 0.0 ? 9.0 : VERTEX.y;
	if (COLOR.g > 0.01) {
		vec3 o = MODEL_MATRIX[3].xyz;
		VERTEX += NORMAL * sin(TIME * 2.3 + VERTEX.x * 1.7 + VERTEX.y * 1.1 + o.x) * 0.10 * COLOR.g;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = fit.w;
	tint = COLOR.a < 0.17 ? vec3(1.0) : (COLOR.a < 0.5 ? tint_wall.rgb : (COLOR.a < 0.84 ? tint_roof.rgb : tint_accent.rgb));
}

void fragment() {
	vec4 mask = texture(mask_tex, UV);
	vec3 tex = texture(albedo_tex, UV).rgb;
	float glass = 2.0 - 2.0 * mask.a;
	vec3 col = tex * mix(tint, vec3(1.0), glass);
	col *= mix(vec3(0.84, 0.82, 0.90), vec3(1.12, 1.09, 1.02), COLOR.b);
	col = bp_foot(bp_gouache(col, wpos, 0.75 * (1.0 - glass)), foot, wpos);
	ALBEDO = bp_ao(col, COLOR.r);
	AO = mix(0.55, 1.0, COLOR.r);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mask.g;
	METALLIC = mask.b * 0.5;
	SPECULAR = 0.3;
	EMISSION = mix(tex, tex * vec3(1.5, 1.05, 0.55), glass) * mask.r * glow;
}

void light() { DIFFUSE_LIGHT += bp_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR); }
