// Town streets and squares, painted from metres: UV.x across from the centre line, UV.y along, UV2 = half the width, whole length.
// kind: 0 city (asphalt, lane marks, kerb, paved footway), 1 trodden earth with ruts, 2 flagstone path, 3 broken asphalt,
// 4 round square (local position from its centre).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/build_paint.gdshaderinc"
uniform vec4 color : source_color = vec4(0.5, 0.45, 0.38, 1.0);
uniform int kind = 0;
uniform vec4 seg[24];         // city: every road of the town (ends, town frame), so crossings join into one carriageway
uniform float seg_w[24];
uniform int segs = 0;
varying vec3 wpos;
varying vec3 lpos;
void vertex() { lpos = VERTEX; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float gap(vec2 p, vec2 cell) { vec2 f = fract(p / cell), e = min(f, 1.0 - f) * cell; return min(e.x, e.y); }
vec3 flags(vec3 c, vec2 p, vec2 cell, float near) {   // paving: tone per slab, painted light on one edge, dark joints
	float row = floor(p.y / cell.y); p.x += row * cell.x * 0.5;
	vec2 id = vec2(floor(p.x / cell.x), row), f = fract(p / cell);
	vec3 s = c * mix(vec3(0.86, 0.85, 0.93), vec3(1.08, 1.06, 1.0), floor(sp_hash(id + 3.0) * 4.0) / 3.0);
	s *= mix(1.08, 0.94, smoothstep(0.25, 0.32, f.y + (sp_noise(p * 3.0) - 0.5) * 0.3));
	return mix(c, mix(c * vec3(0.55, 0.50, 0.60), s, smoothstep(0.012, 0.04, gap(p, cell))), near);
}
float cracks(vec2 p) { float n = sp_noise(p * 0.55) * 0.65 + sp_noise(p * 2.1) * 0.35; return smoothstep(0.022, 0.006, abs(n - 0.5)); }

void fragment() {
	float n1 = sp_noise(wpos.xz * 0.45), n2 = sp_noise(wpos.xz * 2.1 + 9.0), n3 = sp_noise(wpos.xz * 7.0);
	float near = 1.0 - smoothstep(0.05, 0.25, fwidth(wpos.x) + fwidth(wpos.z));
	float x = abs(UV.x), hw = UV2.x, edge = hw - x;
	if (kind != 0 && kind != 4) {   // country streets run out in a worn, rounded end
		float turn = hw * 0.7; edge = min(edge, turn - length(max(vec2(turn) - vec2(edge, min(UV.y, UV2.y - UV.y) - 0.6), 0.0)));
	}
	vec3 c = color.rgb;
	float r = 0.9;
	if (kind == 0 || kind == 3) {
		float walk = hw * 0.30, k = edge - walk, own = 0.0;     // the footway takes the outer part
		for (int i = 0; i < segs; i++) {
			vec2 a = seg[i].xy, d = seg[i].zw - a;
			float u = dot(lpos.xz - a, d) / dot(d, d);
			float o = seg_w[i] * 0.70 - length(lpos.xz - a - d * clamp(u, 0.0, 1.0));
			if (o > -1.0) own += 1.0;
			k = max(k, o);
		}
		vec3 road = c * mix(0.86, 1.10, floor((n1 * 0.7 + n2 * 0.3) * 4.0) / 3.0);
		if (kind == 0) {
			float dash = step(fract(UV.y / 6.0), 0.5) * smoothstep(0.11, 0.08, x) * step(own, 1.5);
			float line = smoothstep(0.06, 0.03, abs(k - 0.35));
			road = mix(road, vec3(0.86, 0.80, 0.55), dash * 0.9); road = mix(road, vec3(0.80, 0.80, 0.78), line * 0.8);
			vec3 pave = flags(vec3(0.64, 0.58, 0.52), vec2(UV.y, UV.x), vec2(1.6, 0.9), near);
			c = mix(pave, road, smoothstep(-0.02, 0.02, k));
			c = mix(c, vec3(0.80, 0.78, 0.76), smoothstep(0.22, 0.20, abs(k + 0.10))); c = mix(c, c * 0.5, smoothstep(0.06, 0.03, abs(k - 0.10)));
			if (edge < 0.0) c = vec3(0.45, 0.40, 0.40);
			r = 0.8;
		} else {
			float hole = smoothstep(0.62, 0.66, n1 * 0.6 + n2 * 0.4 + 0.25 * smoothstep(1.2, 0.0, edge));
			c = mix(road, road * 0.45, cracks(wpos.xz) * near); c = mix(c, mix(vec3(0.36, 0.29, 0.22), vec3(0.46, 0.38, 0.28), step(0.5, n2)), hole);
			if (edge < (n2 - 0.3) * 1.2) discard;
		}
	} else if (kind == 1) {
		if (edge + 0.55 < n1 * 0.7 + n2 * 0.55 + n3 * 0.15) discard;
		float rut = exp(-pow((x - 1.0 + (n1 - 0.5) * 0.5) / 0.38, 2.0));
		c *= mix(vec3(0.84, 0.80, 0.82), vec3(1.12, 1.08, 1.0), floor((n1 * 0.45 + n2 * 0.55) * 4.0) / 3.0);
		c = mix(c, c * vec3(0.76, 0.70, 0.72), rut * 0.8);
		c = mix(c, c * vec3(1.12, 1.08, 0.98), smoothstep(0.08, 0.05, abs(x - 1.62)) * 0.5);
		vec2 g = wpos.xz * 1.6; vec2 id = floor(g); float peb = smoothstep(0.20, 0.15, length(fract(g) - 0.3 - 0.4 * vec2(sp_hash(id), sp_hash(id + 5.0)))) * step(0.72, sp_hash(id + 11.0));
		c = mix(c, mix(c, vec3(dot(c, vec3(0.333))), 0.6) * 1.18, peb * near);   // stones: the road, greyer and a little lighter
	} else if (kind == 2) {
		if (edge + 0.25 < n1 * 0.42 + n2 * 0.13) discard;   // broad wear: finer noise reads as saw teeth from afar
		c = flags(c, vec2(UV.y, UV.x) + (n2 - 0.5) * 0.22, vec2(1.35, 1.0), near);
		c = mix(c, vec3(0.30, 0.42, 0.16), smoothstep(0.62, 0.68, n1 * 0.5 + n2 * 0.5) * 0.7);
	} else {
		float d = length(lpos.xz), a = atan(lpos.x, lpos.z), ring = floor(d / 1.5);
		float cnt = max(6.0, floor(ring * 5.2)), u = a / 6.2831853 * cnt + 0.5 * mod(ring, 2.0), f = fract(d / 1.5);
		float g = min(min(f, 1.0 - f) * 1.5, min(fract(u), 1.0 - fract(u)) * 6.2831853 * d / cnt);
		vec3 s = c * mix(vec3(0.87, 0.86, 0.94), vec3(1.07, 1.05, 1.0), floor(sp_hash(vec2(floor(u), ring)) * 4.0) / 3.0);
		float band = mod(ring, 5.0) == 3.0 ? 1.0 : 0.0;
		float star = smoothstep(0.02, -0.02, d / 15.0 - 0.45 - 0.55 * pow(abs(cos(a * 4.0)), 6.0));   // an eight-point star round the middle
		s = mix(s, s * vec3(0.95, 0.66, 0.50), band); s = mix(s, s * vec3(0.62, 0.78, 0.86), star * (1.0 - band));
		c = mix(s, mix(s * vec3(0.55, 0.50, 0.60), s, smoothstep(0.012, 0.045, g)), near);
		r = 0.75;
	}
	ALBEDO = bp_gouache(c, wpos * 0.6, 0.8);
	ROUGHNESS = r; SPECULAR = 0.25;
}
void light() { DIFFUSE_LIGHT += bp_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR); }
