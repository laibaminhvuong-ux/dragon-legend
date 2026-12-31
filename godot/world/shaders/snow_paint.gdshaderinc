// Painted snow shared by the ground, the road's edges, the village models and the firs, so they meet without a seam.
const vec2 SP_K = vec2(0.1031, 0.1130);
float sp_scramble(vec2 p) { p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float sp_hash(vec2 p) { return sp_scramble(fract(p * SP_K)); }
// The far corner goes through floor() again: written `i + 1`, the compiler folds it into the hash, neighbouring cells round
// differently far from the origin and every cell border shows as a hard seam. (Same values as sp_hash of each corner.)
float sp_noise(vec2 p) {
	vec2 i = floor(p), j = floor(i + 1.5), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	vec2 a = fract(i * SP_K), b = fract(j * SP_K);
	return mix(mix(sp_scramble(a), sp_scramble(vec2(b.x, a.y)), f.x), mix(sp_scramble(vec2(a.x, b.y)), sp_scramble(b), f.x), f.y);
}
// Gouache tones: long wind-blown strokes in three close whites.
vec3 snow_paint(vec3 w) {
	vec2 p = w.xz + w.y * vec2(0.37, 0.61);
	float n = sp_noise(vec2(p.x * 0.10 + p.y * 0.04, p.y * 0.26)) * 0.6 + sp_noise(vec2(p.x * 0.45, p.y * 1.1) + 7.0) * 0.4;
	vec3 c = mix(vec3(0.44, 0.58, 0.82), vec3(0.60, 0.71, 0.87), smoothstep(0.24, 0.32, n));   // linear colours
	c = mix(c, vec3(0.72, 0.78, 0.87), smoothstep(0.42, 0.50, n));
	return mix(c, vec3(0.82, 0.83, 0.85), smoothstep(0.62, 0.70, n));
}
// Cheap glitter near the camera: rare grid cells that flash as the view moves.
float snow_glint(vec3 w, vec3 view_ws, float dist) {
	if (dist > 22.0) return 0.0;
	vec2 g = w.xz * 9.0 + w.y * 5.0; vec2 c = floor(g);
	float h = sp_hash(c);
	float on = step(0.93, h) * step(0.86, fract(h * 57.0 + dot(view_ws, vec3(3.1, 1.7, 2.3))));
	return on * smoothstep(0.22, 0.05, length(fract(g) - 0.5)) * (1.0 - dist / 22.0);
}
// Painted light: a broad lit plane, a short soft edge, a flat shadow plane.
float paint_light(float nl) { return smoothstep(-0.04, 0.26, nl) * 0.46 + clamp(nl, 0.0, 1.0) * 0.30; }
