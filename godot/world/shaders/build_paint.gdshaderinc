// Painted building look shared by the town kit (build_kit), code-built pieces without UVs (build_piece) and landmarks:
// gouache colour drift, coloured occlusion, painted light planes. Noise and paint_light come from the snow kit's include.
#include "res://world/shaders/snow_paint.gdshaderinc"

// Slow drift between a warmer and a cooler mix of the same paint, in broad brush strokes. w = world position.
vec3 bp_gouache(vec3 col, vec3 w, float amount) {
	float n = sp_noise(vec2((w.x + w.z) * 0.22, w.y * 0.55)) * 0.6 + sp_noise(vec2((w.x - w.z) * 0.9, w.y * 2.1) + 5.0) * 0.4;
	float t = smoothstep(0.30, 0.38, n) * 0.5 + smoothstep(0.56, 0.62, n) * 0.5;
	return col * mix(vec3(1.0), mix(vec3(0.90, 0.90, 0.97), vec3(1.07, 1.045, 0.99), t), amount);
}
// Occlusion as paint: violet-brown in the corners, never plain grey.
vec3 bp_ao(vec3 col, float ao) { return col * mix(vec3(0.46, 0.38, 0.50), vec3(1.0), smoothstep(0.05, 0.92, ao)); }
// Splash of earth where a wall meets the ground. h = metres above it.
vec3 bp_foot(vec3 col, float h, vec3 w) {
	if (h >= 1.05) return col;   // above the highest splash: skip the noise
	float n = sp_noise(vec2((w.x + w.z) * 1.3, (w.x - w.z) * 1.3));
	return mix(col, col * vec3(0.74, 0.66, 0.60), (1.0 - smoothstep(0.10, 0.55 + n * 0.5, h)) * 0.55);
}
vec3 bp_light(float nl, float att, vec3 light) { return paint_light(nl) * att * light / PI; }
