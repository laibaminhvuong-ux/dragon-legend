// The plates, horns and tail of a Frost player (FrostBody; tools/blender/char_frost.py): flat palette colours in the shared
// cel light, a drawn rim along plate edges and growth rings. UV = way along the part, metres to its edge; UV2 = palette slot,
// number of rings; COLOR.r = occlusion.
shader_type spatial;
render_mode specular_disabled;

#include "res://characters/shaders/cel_light.gdshaderinc"

uniform vec4 palette[6] : source_color;   // FrostBody.palette: shell, rim, horn, tip, skin, dark

void fragment() {
	int slot = int(UV2.x + 0.5);
	vec3 c = palette[slot].rgb;
	float w = max(fwidth(UV.y), 1e-5);
	if (slot == 0) c = mix(palette[1].rgb, c, smoothstep(0.0065 - w, 0.0065 + w, UV.y));
	if (UV2.y > 0.5) {
		float ring = UV.x * UV2.y;
		float rw = max(fwidth(ring), 1e-4);
		c *= 1.0 - 0.38 * (1.0 - smoothstep(0.07, 0.07 + rw, abs(fract(ring + 0.5) - 0.5))) * (1.0 - smoothstep(0.25, 0.6, rw));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.03;
	cel_head = 0.0;
	cel_skin = slot == 4 ? 1.0 : 0.0;
	cel_paint = smoothstep(0.15, 0.4, COLOR.r);
}
