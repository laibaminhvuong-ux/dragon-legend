// Every landmark surface in one material (world/landmark_kit.gd, tools/blender/lm_*.py), so a whole castle is one draw call.
//   COLOR.rgb  the piece's own colour (sRGB-coded)      COLOR.a  (kind * 8 + glow level 0..7) / 255
//   UV         metres / 3 (one painted tile = 3 m)      UV2.x    painted occlusion    UV2.y  1 = far mesh, no texture
// Kinds 0..15 = layers of lm_paint/lm_relief (LandmarkKit.KINDS); 16 glass, 17 dark opening, 18 light, 19 water, 20 cloth.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/snow_paint.gdshaderinc"

uniform sampler2DArray paint_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;

instance uniform vec3 accent = vec3(1.0);   // takes the place of pure magenta in a Blender model

varying flat vec3 tint;
varying flat int kind;
varying flat float glow;
varying vec3 opos;
varying vec3 wn;
varying float metal_v;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	tint = COLOR.r > 0.99 && COLOR.g < 0.01 && COLOR.b > 0.99 ? accent : COLOR.rgb;
	int code = int(COLOR.a * 255.0 + 0.5);
	kind = code / 8;
	glow = float(code - kind * 8);
	opos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = lin(tint);
	float ao = UV2.x;
	float rough = 0.8, metal = 0.0, spec = 0.3;
	vec3 emit = vec3(0.0);
	vec3 vws = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);   // from the eye into the scene
	if (kind < 16) {
		if (UV2.y < 0.5) {
			vec3 t = texture(paint_tex, vec3(UV, float(kind))).rgb * 1.6;
			t = mix(vec3(dot(t, vec3(0.33))), t, 0.55);
			vec3 r = texture(relief_tex, vec3(UV, float(kind))).rgb;
			col *= pow(t, vec3(1.7));
			rough = clamp(0.8 + (r.b - 0.5) * 1.6, 0.2, 1.0);
			// tangent frame from the UVs' screen derivatives: the merged meshes carry no tangents
			vec3 px = dFdx(VERTEX), py = dFdy(VERTEX); vec2 ux = dFdx(UV), uy = dFdy(UV);
			vec3 a = cross(py, NORMAL), b = cross(NORMAL, px);
			vec3 tg = a * ux.x + b * uy.x, bt = a * ux.y + b * uy.y;
			float k = max(dot(tg, tg), dot(bt, bt));
			vec2 n = (r.rg * 2.0 - 1.0) * (1.0 - smoothstep(35.0, 90.0, -VERTEX.z));
			if (k > 1e-12) NORMAL = normalize(NORMAL + (tg * n.x - bt * n.y) * inversesqrt(k) * (kind == 9 ? 0.25 : 0.8));
		}
		if (kind == 9) { metal = 0.25; rough = 0.34; spec = 0.6; col *= 1.25; }
		else if (kind == 7) { metal = 0.30; rough = min(rough, 0.55); spec = 0.5; }
		else if (kind == 8) { rough = 0.42; spec = 0.45; }
		else if (kind == 13) { rough = 0.22; spec = 0.6; }
		// gouache drift over the whole building: broad warm and cool passes, a little lighter towards the sky
		float m = sp_noise(vec2(opos.x + opos.z * 0.6, opos.y * 1.7 - opos.z) * 0.16) * 0.65 + sp_noise(vec2(opos.x - opos.z, opos.y) * 0.5) * 0.35;
		col *= mix(vec3(0.86, 0.87, 0.95), vec3(1.10, 1.06, 0.99), smoothstep(0.25, 0.75, m));
		emit = col * glow * 0.18;
	} else if (kind == 16) {          // glass: a painted sky in the pane, hard diagonal glints, a warm room behind
		vec3 r = reflect(vws, normalize(wn));
		vec3 sky = mix(vec3(0.30, 0.52, 0.72), vec3(0.05, 0.16, 0.42), smoothstep(-0.15, 0.65, r.y));
		float d = UV.x * 1.7 + UV.y * 1.2 + (vws.x + vws.z) * 0.35;
		float f = fract(d);
		float streak = step(0.10, f) * step(f, 0.26) + step(0.32, f) * step(f, 0.37);
		float facing = clamp(-dot(vws, normalize(wn)), 0.0, 1.0);
		float lit = step(2.5, glow);   // a lamp burns behind it: amber wins over the sky
		col = mix(sky, lin(tint), 0.45 + 0.4 * lit) * mix(1.35, 0.75, facing) + vec3(0.30, 0.36, 0.40) * streak * (1.0 - UV2.y) * (1.0 - 0.6 * lit);
		rough = 0.12; spec = 0.7;
		emit = vec3(1.0, 0.62, 0.28) * glow * 0.06 * facing;
	} else if (kind == 17) {          // a dark doorway or slit: deep, a little lighter towards the sill
		col = mix(col * 0.35, col, clamp(ao, 0.0, 1.0)); rough = 0.95; spec = 0.05;
	} else if (kind == 18) {          // lamps, runes, eyes: white-hot in the middle, coloured at the rim
		float facing = clamp(-dot(vws, normalize(wn)), 0.0, 1.0);
		emit = mix(col, mix(col, vec3(1.0), 0.12), smoothstep(0.35, 0.95, facing)) * (0.5 + glow * 0.18);   // the colour must survive the tonemapper
		col *= 0.4; spec = 0.0;
	} else if (kind == 19) {          // still water: flat bands of light that drift
		float w1 = sp_noise(opos.xz * vec2(0.10, 0.22) + TIME * 0.08), w2 = sp_noise(opos.xz * vec2(0.35, 0.8) - TIME * 0.16);
		float b = smoothstep(0.60, 0.63, w1 * 0.55 + w2 * 0.45) * 0.6;
		vec3 r = reflect(vws, vec3(0.0, 1.0, 0.0));
		col = mix(col, col * 1.5 + 0.08, b) + vec3(0.10, 0.16, 0.22) * pow(1.0 - abs(vws.y), 4.0);
		rough = 0.12; spec = 0.6;
	} else {                          // cloth: broad folds
		col *= 0.88 + 0.24 * smoothstep(0.35, 0.65, sin(UV.x * 26.0 + sin(UV.y * 5.0)) * 0.5 + 0.5);
		rough = 0.95; spec = 0.1;
	}
	if (kind != 18 && kind != 16) col *= mix(vec3(0.50, 0.42, 0.52), vec3(1.0), smoothstep(0.0, 0.85, ao));   // violet painted shade
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.92);
	col *= 0.86 / (1.0 + 0.42 * dot(col, vec3(0.33)));   // pale walls keep their brushwork in full sun
	ALBEDO = col;
	AO = mix(0.7, 1.0, ao);
	ROUGHNESS = rough; METALLIC = metal; SPECULAR = spec;
	EMISSION = emit;
	metal_v = metal;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += paint_light(nl) * ATTENUATION * LIGHT_COLOR / PI;
	float h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float g = 1.0 - ROUGHNESS;   // a graphic highlight: one clean shape, no soft bloom
	SPECULAR_LIGHT += smoothstep(0.0, 0.25, nl) * smoothstep(0.992 - g * 0.025, 0.997 - g * 0.02, h) * g * g * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * mix(vec3(0.8), ALBEDO * 3.0, METALLIC) * 0.3;
}
