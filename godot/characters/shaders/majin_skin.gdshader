// What grows from a Majin player's head and arms (MajinBody; tools/blender/char_majin.py): bare skin in the same cel light
// as the body, darker towards the tips, drawn grooves. Shares the hair's instance uniforms, so Fighter moves and tints it
// like hair. Vertex colour: R root .. tip, G groove, B occlusion.
shader_type spatial;
render_mode specular_disabled;

#include "res://characters/shaders/hair_motion.gdshaderinc"   // first instance uniform: hair_sway
#include "res://characters/shaders/cel_light.gdshaderinc"

instance uniform vec4 hair_color : source_color = vec4(0.96, 0.63, 0.66, 1.0);
instance uniform float glow = 0.0;
uniform vec4 tip_color : source_color = vec4(0.55, 0.16, 0.34, 1.0);
uniform float tip_from = 0.62;   // where along the growth the dark dip begins

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX = hair_motion(VERTEX);
}

void fragment() {
	float edge = tip_from + 0.045 * sin(atan(at.x, at.z) * 9.0 + at.y * 60.0);   // a hand-painted, wavy border
	float w = max(fwidth(COLOR.r), 1e-4);
	float dip = smoothstep(edge - w, edge + w, COLOR.r);
	vec3 c = mix(hair_color.rgb, tip_color.rgb, dip);
	c *= 1.0 - 0.34 * smoothstep(0.30, 0.42, COLOR.g);
	ALBEDO = c;
	EMISSION = c * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.045;
	cel_paint = smoothstep(0.20, 0.42, COLOR.b);
	cel_head = 0.0;
	cel_skin = 1.0;
}
