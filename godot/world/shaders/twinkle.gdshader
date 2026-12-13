shader_type spatial;
// Winter Festival string lights (LandmarksXmas): each bulb pulses on its own beat. The bulbs of a tree are one merged
// mesh, so the phase comes from the world position (neighbouring bulbs are ~0.5 m apart and fall out of step).
render_mode cull_back;
uniform vec4 color : source_color = vec4(1.0);
varying float beat;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + VERTEX;
	beat = sin(TIME * 2.3 + w.x * 2.1 + w.y * 3.7 + w.z * 1.3) * 0.5 + 0.5;
}
void fragment() {
	ALBEDO = color.rgb * 0.35;
	ROUGHNESS = 0.4;
	EMISSION = color.rgb * (1.6 + 3.4 * beat * beat);
}
