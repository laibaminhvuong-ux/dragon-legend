// Anime hair, cel lit like the rest of the fighter: flat lit and shadow tones, a jagged highlight painted across each
// clump and a thin rim. Blender-made hair (COLOR.a < 0.75) brings its own lock coordinates, tones and occlusion; the
// built meshes (no vertex colours) take the highlight from the view angle. Per-instance colour and glow: a
// transformation makes the hair shine.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://characters/shaders/hair_motion.gdshaderinc"   // first instance uniform: hair_sway (secondary motion)
#include "res://characters/shaders/cel_light.gdshaderinc"

instance uniform vec4 hair_color : source_color = vec4(0.08, 0.07, 0.07, 1.0);
instance uniform float glow = 0.0;
uniform vec4 tie_color : source_color = vec4(0.85, 0.6, 0.17, 1.0);

varying vec3 at;   // rest position in head space

void vertex() {
	at = VERTEX;
	VERTEX = hair_motion(VERTEX);
}

void fragment() {
	vec3 c = hair_color.rgb;
	float dark = 1.0 - smoothstep(0.015, 0.07, max(c.r, max(c.g, c.b)));
	vec3 base = c + vec3(0.012, 0.014, 0.030) * dark;   // black hair is drawn blue-black, never a hole
	vec3 gloss = mix(min(c * 1.9 + 0.10, vec3(1.0)), vec3(0.13, 0.16, 0.27), dark);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine;
	cel_paint = 1.0;
	if (COLOR.a < 0.75) {
		// one bright band round the head, saw-toothed by direction only, so it runs on from lock to lock
		vec3 d = normalize(at - vec3(0.0, 0.045, -0.01));
		float turn = atan(d.x, d.z) / TAU;
		float down = acos(clamp(dot(d, vec3(0.0, 0.94, 0.34)), -1.0, 1.0));
		if (COLOR.a > 0.55) { turn = UV2.x; down = UV2.y; }   // a skinned mane (Mane) leaves head space: both are baked
		float saw = abs(fract(turn * 13.0 + 0.25) - 0.5) * 2.0;
		shine = step(0.66 + 0.16 * saw, down) * step(down, 0.80 + 0.22 * saw) * step(0.30, COLOR.b);
		base *= 0.86 + 0.24 * COLOR.g;
		cel_paint = smoothstep(0.24, 0.34, COLOR.b);
		if (COLOR.a < 0.4) { base = tie_color.rgb; shine = 0.0; cel_paint = 1.0; }
	} else {
		shine = step(0.74, facing) * step(facing, 0.84);
	}
	ALBEDO = mix(base, gloss, shine * cel_paint * (1.0 - 0.6 * min(glow, 1.0)));
	EMISSION = c * glow * 1.1;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = CEL_AMBIENT;
	LIGHT_VERTEX += NORMAL * 0.045;   // no shadow-map speckle on the shape itself
	cel_head = 0.0;
	cel_skin = 0.0;
}
