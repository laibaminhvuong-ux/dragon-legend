shader_type canvas_item;
// Sky Scroll panels: paper grain and soft ink-wash blotches over a StyleBoxFlat (screen-space, no texture).

uniform float grain = 0.08;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = FRAGCOORD.xy;
	float wash = n(p * 0.011) * 0.6 + n(p * 0.045) * 0.4;
	float g = h(floor(p * 0.75));
	COLOR.rgb *= 1.0 + (wash - 0.5) * 0.07 + (g - 0.5) * grain;
}
