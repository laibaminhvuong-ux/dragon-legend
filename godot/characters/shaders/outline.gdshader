// Ink outline (anime look): the mesh again, pushed out along its normals and drawn back-faces only in a dark colour, so
// a line shows round the silhouette and where parts overlap. The line has the same width on screen at any distance and
// lens (thinner far away), and swells and thins along the shape like a brush line: heavier on the underside.
shader_type spatial;
// Drawn once, after the solid things (ALPHA, first of the see-through ones: Fighter.outline_material's priority): as a
// solid it also went through the depth pass and all four shadow maps, an eighth of a crowd's GPU time for nothing.
render_mode unshaded, cull_front, depth_draw_always;

#include "res://characters/shaders/hair_motion.gdshaderinc"   // hair_sway: the line follows moving hair (zero elsewhere)

uniform float width = 0.0030;    // of the screen height, half of it at close range
uniform float back = 0.03;       // m behind the surface: big = silhouette only, small = also lines between layers
uniform float max_width = 0.016;  // m: the line stops growing with distance here (giants raise it)
uniform vec4 ink : source_color = vec4(0.045, 0.03, 0.05, 1.0);

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(hair_motion(VERTEX), 1.0);
	float dist = max(-view_pos.z, 0.05);
	float screen = 2.0 * dist / abs(PROJECTION_MATRIX[1][1]);   // metres of world height in view at this depth
	if (PROJECTION_MATRIX[3][3] > 0.5) screen = 2.0 / abs(PROJECTION_MATRIX[1][1]);   // orthogonal
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = (vec4(n, 0.0) * VIEW_MATRIX).y;
	float brush = 0.95 - 0.35 * up + 0.28 * sin(dot(VERTEX, vec3(19.0, 23.0, 17.0)));
	float w = clamp(screen * width, 0.0022, max_width) * brush;
	view_pos.xyz += n * w;
	view_pos.z -= back;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	ALBEDO = ink.rgb;
	ALPHA = 1.0;
}
