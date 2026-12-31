// String lights of the modelled festival tree: colour and phase per bulb in the vertex colour.
shader_type spatial;
varying float beat;
void vertex() { beat = sin(TIME * 2.3 + COLOR.a * 6.283) * 0.5 + 0.5; }
void fragment() {
	ALBEDO = COLOR.rgb * 0.4;
	ROUGHNESS = 0.4;
	EMISSION = COLOR.rgb * (0.9 + 2.2 * beat * beat);
}
