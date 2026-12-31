// The Great Ape (Blender-made, tools/blender/char_ape.py), cel lit like the fighters: flat fur, mane, skin and face-paint
// colours with a torn ink edge between fur and skin. UV + UV2.x = rest position, UV2.y = kind; COLOR: R skin field,
// G mane, B occlusion, A paint field.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://characters/shaders/cel_light.gdshaderinc"

uniform vec4 fur : source_color;
uniform vec4 mane : source_color;
uniform vec4 bare : source_color;
uniform vec4 marks : source_color;
uniform vec4 eye : source_color;
uniform float eye_glow = 0.5;
uniform float glow = 0.0;

void fragment() {
	vec3 at = vec3(UV, UV2.x);
	int kind = int(UV2.y + 0.5);
	float w = fwidth(COLOR.r) + 0.004;
	float saw = abs(fract(at.x * 13.0 + at.z * 9.0) - 0.5) * 2.0;       // fur points over the skin's edge
	float s = COLOR.r - 0.5 - 0.10 * saw;
	vec3 c = mix(fur.rgb, mane.rgb, step(0.5, COLOR.g + (kind == 0 ? 0.35 * (saw - 0.5) : 0.0))) * (0.90 + 0.20 * fract(COLOR.g * 2.0));
	float is_skin = kind == 0 ? smoothstep(-w, w, s) : 0.0;
	c = mix(c, bare.rgb, is_skin);
	float p = COLOR.a - 0.5;
	float pw = fwidth(COLOR.a) + 0.004;
	c = mix(c, marks.rgb, smoothstep(-pw, pw, p) * is_skin);
	if (kind == 0) c *= 1.0 - 0.75 * smoothstep(0.030 + w, 0.030, abs(s)) * step(at.y, 1.55);
	if (at.y < 1.5 && at.z > 0.05) {   // drawn chest: breastbone, under the pectorals, three rows of belly
		float x = abs(at.x);
		float line = step(x, 0.0035) * step(0.93, at.y) * step(at.y, 1.36);
		line = max(line, step(abs(at.y - 1.248 - 1.6 * (x - 0.13) * (x - 0.13)), 0.0045) * step(x, 0.23) * step(0.015, x));
		line = max(line, max(step(abs(at.y - 1.108 - 0.05 * x), 0.0035), step(abs(at.y - 0.990 - 0.05 * x), 0.0035)) * step(x, 0.125) * step(0.022, x));
		c *= 1.0 - 0.68 * line * is_skin;
	}
	cel_paint = smoothstep(0.30, 0.42, COLOR.b);
	if (kind == 2) {
		vec2 q = vec2(abs(at.x), at.y) - vec2(0.080, 1.791);
		float open = step(q.y, 0.004 + 0.32 * q.x) * step(-0.017 + 0.10 * q.x, q.y);   // heavy, slanted lids
		c = mix(vec3(0.03, 0.01, 0.02), eye.rgb, step(0.0070, length(q)) * open);
		EMISSION = c * eye_glow;
		cel_paint = 1.0;
	} else if (kind == 3) {
		c = vec3(0.93, 0.87, 0.72);
	} else if (kind == 4) {
		c = vec3(0.20, 0.03, 0.05);
	}
	if (kind != 2) EMISSION = c * glow;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.10;   // no shadow-map speckle on the shape itself
	cel_head = 0.0;
	cel_skin = is_skin;
}
