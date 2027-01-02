// Modelled fur (Pelt, tools/blender/char_fur.py), cel lit like the rest of the fighter: a dark root running into a bright
// tip with a hard, jagged step, every lock in its own tone. COLOR: R along the lock, G tone, B occlusion.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://characters/shaders/cel_light.gdshaderinc"

uniform vec4 root : source_color;
uniform vec4 tip : source_color;

void fragment() {
	float saw = (1.0 - UV.x) * 0.10;
	float t = COLOR.r + saw + (COLOR.g - 0.5) * 0.30;
	float w = fwidth(t) + 0.01;
	vec3 c = mix(root.rgb, mix(root.rgb, tip.rgb, 0.45), smoothstep(0.42 - w, 0.42 + w, t));
	c = mix(c, tip.rgb, smoothstep(0.86 - w, 0.86 + w, t));
	ALBEDO = c * (0.94 + 0.12 * COLOR.g);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.045;   // no shadow-map speckle on the shape itself
	cel_paint = smoothstep(0.22, 0.36, COLOR.b);
	cel_head = 0.0;
	cel_skin = 0.0;
}
