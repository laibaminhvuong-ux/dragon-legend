// Terrain splat: ground textures (grass, dirt, sand, forest floor) blended by per-vertex weights (COLOR, UV2). Two
// sampling scales + a macro noise break up visible tiling. Falls back to flat colours without textures.
// Rock and snow are painted (rock_paint.png from tools/blender, snow_paint.gdshaderinc): flat planes and strata laid on
// from three sides so cliffs never stretch, snow lying on ledges, clear light and shadow planes. Without rock_paint the
// scans are used. (The mesh has no tangents, so the scans' normal maps never had an effect: not sampled.)
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/snow_paint.gdshaderinc"

uniform bool has_textures = false;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_paint = false;
#include "res://world/shaders/rock_paint.gdshaderinc"
uniform bool has_ground = false;
uniform sampler2D ground_paint : filter_linear_mipmap_anisotropic, repeat_enable;   // tones: r grass, g earth, b sand, a forest floor
uniform mat3 grass_ramp = mat3(0.2);  // columns: dark, middle, light (linear colours; WorldTerrain.RAMPS x the world's tints)
uniform mat3 dirt_ramp = mat3(0.2);
uniform mat3 sand_ramp = mat3(0.2);
uniform mat3 forest_ramp = mat3(0.2);
uniform vec4 snow_regions[4];         // x, z, radius of snowy areas: snow lies on the ledges of their cliffs
uniform int snow_region_count = 0;
uniform vec4 grass_color : source_color = vec4(0.30, 0.48, 0.20, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.45, 0.36, 0.25, 1.0);
uniform vec4 rock_color : source_color = vec4(0.48, 0.46, 0.43, 1.0);
uniform vec4 sand_color : source_color = vec4(0.82, 0.74, 0.55, 1.0);
uniform vec4 snow_color : source_color = vec4(0.92, 0.94, 0.97, 1.0);
uniform vec4 forest_color : source_color = vec4(0.26, 0.33, 0.17, 1.0);
uniform vec4 grass_tint : source_color = vec4(1.0);
uniform vec4 dirt_tint : source_color = vec4(1.0);
uniform vec4 rock_tint : source_color = vec4(1.0);
uniform vec4 sand_tint : source_color = vec4(1.0);
uniform float tile = 0.22;        // texture repeats per metre (≈4.5 m per tile)
uniform bool tiled_floor = false; // stone worlds (Lookout, Null Realm): polished tiles instead of a ground scan
uniform vec4 tile_color : source_color = vec4(0.93, 0.92, 0.89, 1.0);
uniform vec4 grout_color : source_color = vec4(0.62, 0.6, 0.57, 1.0);
uniform float tile_size = 2.4;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 splat;
varying vec2 splat2;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	splat = COLOR;
	splat2 = UV2;
}

// (not a sin() hash: the compiler reorders it, neighbouring cells disagree far from the origin and seams show)
float vnoise(vec2 p) { return sp_noise(p); }

// sample at two scales, the second rotated, blended by a slow noise, to hide the repeat
vec4 tex2(sampler2D t, vec2 uv, float m) {
	vec2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.37 + 0.17;
	return mix(texture(t, uv), texture(t, r), 0.35 + m * 0.4);
}
vec4 triplanar(sampler2D t, vec3 p, vec3 n) {
	vec3 b = pow(abs(n), vec3(4.0)); b /= (b.x + b.y + b.z);
	return texture(t, p.zy) * b.x + texture(t, p.xz) * b.y + texture(t, p.xy) * b.z;
}

// A ground's three paints by tone, their borders brushy (the tone map's own strokes) but not blurred.
vec3 ramp3(mat3 r, float v) { return mix(mix(r[0], r[1], smoothstep(0.32, 0.46, v)), r[2], smoothstep(0.56, 0.70, v)); }

varying float toon;

const float EPS = 0.004;   // only sample the layers present at this pixel (weights are mostly 0 or 1)

void fragment() {
	vec2 uv = wpos.xz * tile;
	float macro = vnoise(wpos.xz * 0.02) * 0.6 + vnoise(wpos.xz * 0.11) * 0.4;
	float steep = smoothstep(0.82, 0.62, wnorm.y);           // cliffs read as rock regardless of weights
	vec4 w = splat;
	float snow = splat2.x, forest = splat2.y;
	vec3 wn = normalize(wnorm);
	float rock_v = 0.5; vec4 rock = vec4(0.0);
	w.b = max(w.b, steep * (1.0 - snow));
	w.rga *= 1.0 - steep;   // no grass smeared down a cliff
	if (has_paint && (w.b > 0.004 || (snow > 0.004 && wn.y < 0.9))) {
		rock = painted_rock(wpos, wn, 58.0, rock_v);
		// snow keeps to ledges and gentler ground; steep faces show the rock under it
		float lie = smoothstep(0.50, 0.60, wn.y + (rock.a - 0.55) * 0.75 + (macro - 0.5) * 0.35);
		w.b += snow * (1.0 - lie);
		snow *= lie;
		for (int i = 0; i < snow_region_count; i++) {
			vec3 sr = snow_regions[i].xyz;
			if (sr.z <= 0.0) continue;
			float on = smoothstep(sr.z * 1.5, sr.z * 1.1, distance(wpos.xz, sr.xy)) * smoothstep(0.37, 0.41, wn.y * 0.25 + rock.a * 0.75 + (macro - 0.5) * 0.25);
			snow += w.b * on; w.b *= 1.0 - on;
		}
	}
	float sum = w.r + w.g + w.b + w.a + snow + 1e-4;
	if (has_ground) {   // rock and snow meet the soft ground along a brushy line too, not in a blur
		float hard = w.b + snow;
		float on = smoothstep(0.38, 0.62, hard / sum + (vnoise(wpos.xz * 0.9) - 0.5) * 0.4 + (vnoise(wpos.xz * 0.31) - 0.5) * 0.3);
		float kh = on * sum / max(hard, 1e-3), ks = (1.0 - on) * sum / max(sum - hard, 1e-3);
		w.b *= kh; snow *= kh; w.rga *= ks;
	}
	vec3 albedo; float rough = 0.9;
	if (has_ground) {
		// Painted ground: strokes near, the same strokes huge and turned far off, over slow fields of light and dark
		albedo = vec3(0.0);
		if (sum - w.b - snow > EPS) {
			vec4 g1 = texture(ground_paint, wpos.xz / 7.0);
			vec4 g2 = texture(ground_paint, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz / 43.0 + 0.17);
			float near = clamp(1.15 + VERTEX.z / 60.0, 0.12, 1.0);
			float field = vnoise(wpos.xz * 0.013 + 3.0) * 0.6 + vnoise(wpos.xz * 0.047 + g2.r * 0.8) * 0.4;
			vec4 v = 0.5 + (g1 - 0.5) * 0.75 * near + (g2 - 0.5) * 0.55 + (field - 0.5) * vec4(0.75, 0.5, 0.35, 0.4);
			// grounds meet along strokes, not in a blur
			float d = w.g + w.a; float cut = smoothstep(0.38, 0.62, d / max(w.r + d, 1e-3) + (g1.g - 0.5) * 0.4 + (vnoise(wpos.xz * 0.9) - 0.5) * 0.7 + (vnoise(wpos.xz * 0.31) - 0.5) * 0.5);
			float soft = w.r + d; float dk = d > 1e-3 ? w.g / d : 0.0;
			vec3 lush = vec3(0.0), bare = vec3(0.0);
			if (cut < 1.0) {
				lush = ramp3(grass_ramp, v.r);
				if (forest > EPS) lush = mix(lush, ramp3(forest_ramp, v.a), smoothstep(0.3, 0.7, forest + (g1.a - 0.5) * 0.5));
			}
			if (cut > 0.0) bare = mix(ramp3(sand_ramp, v.b), ramp3(dirt_ramp, v.g), smoothstep(0.3, 0.7, dk));
			albedo += mix(lush, bare, cut) * soft;
		}
		if (w.b > EPS) albedo += rock.rgb * rock_tint.rgb * w.b;
		if (snow > EPS) albedo += snow_paint(wpos) * (snow_color.rgb / vec3(0.827, 0.866, 0.931)) * snow;
		albedo /= sum;
	} else if (has_textures) {
		albedo = vec3(0.0);
		if (w.r > EPS) {
			vec3 g = tex2(grass_albedo, uv, macro).rgb;
			if (forest > EPS) g = mix(g, tex2(forest_albedo, uv * 1.3, macro).rgb, forest);
			albedo += g * grass_tint.rgb * w.r;
		}
		if (w.g > EPS) albedo += tex2(dirt_albedo, uv, macro).rgb * dirt_tint.rgb * w.g;
		if (w.b > EPS) albedo += (has_paint ? rock.rgb : triplanar(rock_albedo, wpos * tile * 0.6, wnorm).rgb) * rock_tint.rgb * w.b;
		if (w.a > EPS) albedo += tex2(sand_albedo, uv, macro).rgb * sand_tint.rgb * w.a;
		if (snow > EPS) albedo += (has_paint ? snow_paint(wpos) : tex2(snow_albedo, uv, macro).rgb) * (snow_color.rgb / vec3(0.827, 0.866, 0.931)) * snow;
		albedo /= sum;
		// snow as matte as rock (0.55 drew a shiny seam where snow meets rock on slopes, Snowpeak's hills 0.0.9)
		rough = (0.95 * w.r + 0.92 * w.g + 0.85 * w.b + 0.9 * w.a + 0.85 * snow) / sum;
	} else {
		vec3 g = mix(grass_color.rgb, forest_color.rgb, forest) * grass_tint.rgb;
		albedo = (g * w.r + dirt_color.rgb * dirt_tint.rgb * w.g + rock_color.rgb * rock_tint.rgb * w.b
			+ sand_color.rgb * sand_tint.rgb * w.a + snow_color.rgb * snow) / sum;
	}
	if (!has_ground) albedo *= mix(mix(0.86, 1.12, macro), 1.0, snow / sum);                      // large-scale light/dark variation
	if (tiled_floor && w.a > 0.5) {
		vec2 cellp = wpos.xz / tile_size;
		vec2 f = fract(cellp);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float grout = smoothstep(0.012, 0.03, edge);
		float tint = sp_hash(floor(cellp)) * 0.08 - 0.04;
		albedo = mix(grout_color.rgb, tile_color.rgb + tint, grout);
		rough = mix(0.8, 0.3, grout);
	}
	toon = has_ground ? 1.0 : (has_paint ? (w.b + snow) / sum : 0.0);
	if (toon > 0.0 && w.b > EPS) {   // the light's edge breaks along the painted planes
		vec3 facet = vec3(rock_v - 0.5, (rock.a - 0.6) * 0.6, rock.a - rock_v - 0.1) * 1.1 * w.b / sum;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + facet), 0.0)).xyz);
	}
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = 0.5 - 0.3 * toon;
	if (snow > EPS) EMISSION = vec3(1.0, 0.97, 0.9) * snow / sum * snow_glint(wpos, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, -VERTEX.z) * 0.8;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += mix(max(nl, 0.0), paint_light(nl), toon) * ATTENUATION * LIGHT_COLOR / PI;
	if (tiled_floor) SPECULAR_LIGHT += pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 90.0) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
}
