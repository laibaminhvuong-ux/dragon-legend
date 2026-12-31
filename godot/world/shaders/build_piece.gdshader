// The painted building look for code-built pieces that have no UVs (primitives, MeshMerge output): patterns are laid along the
// surface in world space, so any size, any rotation and merged meshes work. kind: 0 plain paint, 1 plaster, 2 fitted stone,
// 3 boards (upright), 4 roof tiles, 5 metal panels, 6 glass, 7 courses only (stone rings on round walls), 8 paving.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/build_paint.gdshaderinc"
uniform vec4 color : source_color = vec4(0.9, 0.88, 0.82, 1.0);
uniform int kind = 1;
uniform float size = 1.0;      // pattern scale
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float glow = 0.0;      // emission of the paint itself
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Rows of bricks: x tone per brick, y gap distance (m), z height within the brick 0..1
vec3 bricks(vec2 p, vec2 cell, float shift) {
	float row = floor(p.y / cell.y);
	p.x += row * shift * cell.x + sp_hash(vec2(row, 3.0)) * cell.x;
	vec2 id = vec2(floor(p.x / cell.x), row), f = fract(p / cell);
	vec2 e = min(f, 1.0 - f) * cell;
	return vec3(sp_hash(id + 17.0), min(e.x, e.y), f.y);
}

void fragment() {
	vec3 n = normalize(wn);
	float up = abs(n.y);
	vec3 t = up > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = up > 0.95 ? vec3(0.0, 0.0, 1.0) : cross(n, t);
	vec2 p = vec2(dot(wpos, t), dot(wpos, b)) / size;
	float px = fwidth(p.y) + fwidth(p.x) * 0.5;            // pattern lines fade out before they alias
	float near = 1.0 - smoothstep(0.03, 0.14, px);
	vec3 c = color.rgb;
	float r = rough, wob = sp_noise(p * 1.7) * 0.08;
	vec3 e = vec3(0.0);
	if (kind == 2 || kind == 7 || kind == 8) {
		vec3 k = kind == 7 ? vec3(sp_hash(vec2(floor(p.y / 0.55), 1.0)), min(fract(p.y / 0.55), 1.0 - fract(p.y / 0.55)) * 0.55, fract(p.y / 0.55))
			: bricks(p + wob, kind == 8 ? vec2(1.2, 1.2) : vec2(1.05, 0.55), 0.5);
		vec3 s = c * mix(vec3(0.84, 0.83, 0.92), vec3(1.10, 1.07, 1.0), floor(k.x * 4.0) / 3.0);
		if (kind != 8) s *= mix(vec3(0.80, 0.78, 0.88), vec3(1.10), smoothstep(0.30, 0.42, k.z + wob * 2.0));
		c = mix(c, mix(c * vec3(0.48, 0.42, 0.52), s, smoothstep(0.012, 0.035, k.y)), near);
	} else if (kind == 3) {
		float w = 0.26, id = floor(p.x / w), f = fract(p.x / w);
		vec3 s = c * mix(0.82, 1.10, sp_hash(vec2(id, 9.0))) * mix(0.90, 1.05, smoothstep(0.4, 0.5, sp_noise(vec2(p.x * 14.0, p.y * 0.7))));
		c = mix(c, mix(c * vec3(0.42, 0.36, 0.42), s, smoothstep(0.0, 0.018, min(f, 1.0 - f) * w)), near);
	} else if (kind == 4) {
		vec2 cell = vec2(0.42, 0.36);
		float row = floor(p.y / cell.y);
		float x = p.x / cell.x + 0.5 * mod(row, 2.0), fx = fract(x) * 2.0 - 1.0, fy = fract(p.y / cell.y);
		float nose = 0.24 * (1.0 - sqrt(max(0.0, 1.0 - fx * fx))), d = fy - nose;
		vec3 s = c * mix(vec3(0.86, 0.84, 0.92), vec3(1.10, 1.06, 1.0), floor(sp_hash(vec2(floor(x), row)) * 3.0) / 2.0);
		s = mix(s, s * 1.22 + 0.02, smoothstep(0.20, 0.12, d)); s = mix(s, s * vec3(0.70, 0.66, 0.80), smoothstep(0.45, 0.8, fx));
		s = mix(s, s * 0.5, max(smoothstep(0.0, -0.03, d), smoothstep(0.80, 0.98, fy) * 0.7));
		c = mix(c, s, near);
	} else if (kind == 5) {
		vec3 k = bricks(p, vec2(2.4, 1.2), 0.0);
		c = mix(c, mix(c * 0.45, c * mix(0.94, 1.05, k.x), smoothstep(0.008, 0.022, k.y)), near);
		c *= mix(vec3(0.88, 0.88, 0.96), vec3(1.10), smoothstep(0.42, 0.50, sp_noise(vec2(p.x * 0.35 + p.y * 0.2, 2.0))));
	} else if (kind == 6) {
		float st = fract((p.x + p.y * 0.8) / 3.1);
		c = mix(c * vec3(0.62, 0.72, 0.92), c * 1.15, smoothstep(0.30, 0.70, sp_noise(vec2(p.x * 0.3, p.y * 0.8))));
		c = mix(c, vec3(0.86, 0.94, 1.0), 0.55 * smoothstep(0.10, 0.115, st) * smoothstep(0.32, 0.305, st)); r = 0.2;
	}
	c = bp_gouache(c, wpos, kind == 6 ? 0.0 : (kind == 1 ? 1.0 : 0.6));
	ALBEDO = c; ROUGHNESS = r; METALLIC = metal; SPECULAR = 0.3;
	EMISSION = c * glow;
}
void light() { DIFFUSE_LIGHT += bp_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR); }
