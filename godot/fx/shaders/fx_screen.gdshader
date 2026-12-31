// Full-screen accents (fx/fx_screen.gd shows this rect only while one plays): the impact frame, one drawing in two or
// three flat tones with ink spokes round the hit, and radial speed lines.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 centre = vec2(0.5);
uniform float aspect = 1.777;
uniform float impact = 0.0;
uniform float lines = 0.0;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.5, 1.0);
float h1(float p) { return fract(sin(p * 127.1 + seed) * 43758.5453); }
float spokes(float ang, float n, float density) {   // wedge-shaped strokes; returns the stroke's inner radius (9 = none)
	float s = ang / TAU * n; float i = floor(s); float f = abs(fract(s) - 0.5) * 2.0;
	return h1(i) < density ? 0.16 + 0.42 * h1(i + 31.0) + f * 0.55 : 9.0;
}
void fragment() {
	vec2 p = (SCREEN_UV - centre) * vec2(aspect, 1.0);
	float d = length(p); float ang = atan(p.y, p.x) + PI;
	vec4 outc = vec4(0.0);
	if (impact > 0.5) {
		vec3 c = texture(screen, SCREEN_UV).rgb;
		float l = dot(c, vec3(0.3, 0.59, 0.11));
		vec3 flat_c = l > 0.60 ? vec3(0.98, 0.97, 0.93) : (l > 0.30 ? tint.rgb * 0.8 : vec3(0.04, 0.03, 0.07));
		float s = min(spokes(ang, 46.0, 0.55), spokes(ang + 0.4, 90.0, 0.35));
		flat_c = mix(flat_c, vec3(0.04, 0.03, 0.07), smoothstep(s, s + 0.03, d));
		flat_c = mix(flat_c, vec3(1.0), 1.0 - smoothstep(0.05, 0.13, d));
		outc = vec4(flat_c, 1.0);
	} else if (lines > 0.0) {
		float s = min(spokes(ang, 80.0, 0.30), spokes(ang + 0.7, 140.0, 0.22)) + 0.42 - lines * 0.25;
		outc = vec4(vec3(1.0), smoothstep(s, s + 0.18, d) * 0.55 * lines);
	}
	COLOR = outc;
}
