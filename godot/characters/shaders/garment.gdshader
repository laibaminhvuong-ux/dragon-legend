// Blender-made clothes (Wayfarer): flat palette colours per piece (UV2.x = slot), ink lines, painted fold shadows and
// accents from the detail map (R shadow, G ink, B accent), baked fold normals; cel lit like the body.
shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://characters/shaders/cel_light.gdshaderinc"

uniform vec4 palette[10] : source_color;   // Wayfarer.SLOTS
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
const int TRIM = 7;
const int LINING = 8;

void fragment() {
	vec3 d = texture(detail_map, UV).rgb;
	vec3 c = palette[int(UV2.x + 0.5)].rgb;
	c = mix(c, palette[TRIM].rgb, smoothstep(0.35, 0.65, d.b));
	c = mix(c, c * 0.16, smoothstep(0.25, 0.75, d.g));
	if (!FRONT_FACING) c = palette[LINING].rgb;
	ALBEDO = c;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.02;   // no shadow-map speckle on the shape itself
	cel_head = 0.0;
	cel_skin = 0.0;
	cel_paint = FRONT_FACING ? d.r : 0.0;
}
