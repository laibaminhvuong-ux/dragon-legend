// Anime look (preview, user request 2026-11-06): the same fighter body as outfit.gdshader, lit in cel bands —
// one hard light/shadow edge with a cool-tinted shadow and a bright rim (no glossy highlights). An ink outline is
// drawn by outline.gdshader as the next pass.
shader_type spatial;
render_mode specular_disabled;

#define TOON
#include "res://characters/shaders/outfit_body.gdshaderinc"
// body include rev 6


void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = smoothstep(0.35, 0.55, ATTENUATION);
	float lit = smoothstep(0.0, 0.045, ndl) * att;
	float hi = smoothstep(0.38, 0.62, ndl) * att;   // a second, softer band towards the light (2026-12-13)
	// shadows lean cool like cel art; on bare skin they turn warm (a reddish shadow tone)
	vec3 shade_tint = mix(vec3(0.62, 0.64, 0.8), vec3(0.95, 0.66, 0.6), v_skin);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (mix(shade_tint * 0.3, vec3(0.7), lit) + vec3(0.13) * hi);
}
