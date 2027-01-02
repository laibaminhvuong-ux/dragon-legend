// The cel light shared by the body (outfit_toon) and the sculpted clothes (garment): 1990s TV-animation look, one hard
// light / shadow edge, one small highlight. Set CEL_* varyings in fragment(). Every light is brought down to the same
// exposure first, so a noon sun on snow keeps skin and cloth in their own colour instead of burning them to white.
varying float cel_skin;    // 1 on bare skin (warm shadow, small highlight), 0 on cloth
varying float cel_paint;   // painted shadow (folds, contact): below 0.5 the surface is in shadow whatever the light does

varying float cel_head;    // 1 on the head and neck: shaded from head_basis (below), not from the mesh
varying vec3 cel_rest;     // rest position on the head

// The head is lit like a drawing: its shadow is one clean shape worked out from the light's direction in the head's own
// frame (Fighter._head_light sets these near the camera), not from the mesh or the shadow map.
uniform float head_lit = 0.0;            // 0 = far or not updated: ordinary cel light
uniform mat3 head_basis = mat3(1.0);     // rest axes of the head -> world
uniform vec3 head_point;                 // world point before the face: the whole face is in the sun or in the shade
uniform float head_bare = 0.0;           // 1 = no hair: the back of the head takes its own light, not the face's (MajinBody)
uniform float cel_soft_face = 0.0;       // women, children: no hard cheek plane

const float CEL_AMBIENT = 0.30;   // share of the sky's ambient light that reaches a fighter (AO output)
const float CEL_CAP = 0.86;       // brightest direct light; with the ambient, lit areas stay just under white

vec3 cel_exposed(vec3 e) { return e / max(1.0, max(e.r, max(e.g, e.b)) / CEL_CAP); }

// Normals of a simple, angular head: a rounded front, flat sides, and a jaw plane turned down below the cheekbone line.
float cel_face(vec3 p, float is_arm, float skin, inout vec3 n, inout vec3 light_vertex, mat4 view) {
	float on = head_lit * step(1.50, p.y) * step(abs(p.x), 0.125) * (1.0 - is_arm) * step(0.5, skin);
	if (on < 0.5) return 0.0;
	if (head_bare < 0.5 || p.z > -0.02) light_vertex = (view * vec4(head_point, 1.0)).xyz;
	float x = p.x / 0.090;
	vec3 m = vec3(x * 1.05, (p.y - 1.685) * 2.4, sqrt(max(0.0, 1.0 - min(x * x, 1.0))) * 0.9 + 0.12);
	float t = clamp((abs(p.x) - 0.018) / 0.062, 0.0, 1.0);
	float bone = p.y - 1.588 - 0.094 * pow(t, 0.70);      // cheekbone line: chin corner, hollow of the cheek, top of the ear
	float jaw = (1.0 - smoothstep(-0.0015, 0.0015, bone)) * step(0.0, abs(p.x) - 0.018) * (1.0 - cel_soft_face);
	m += vec3(sign(p.x) * 0.42, -0.30, -0.05) * jaw;
	float front = smoothstep(-0.02, 0.02, p.z);
	vec3 drawn = normalize(mat3(view) * (head_basis * normalize(m)));
	n = normalize(mix(n, drawn, front * step(1.575, p.y)));
	return 1.0;
}

float cel_edge(vec2 a, vec2 b, vec2 q) { vec2 e = b - a; return ((q.y - a.y) * e.x - (q.x - a.x) * e.y) / length(e); }

uniform float cel_jaw = 0.0;             // 1 draws the jawbone (the player's Human, HalfSaiyan and Saiyan faces)
// Height of the jaw's edge in the head's rest coordinates: ear lobe, corner of the jaw, chin.
float cel_jaw_y(float z) {
	if (z < 0.008) return mix(1.645, 1.607, smoothstep(-0.018, 0.008, z));
	return mix(1.607, 1.566, clamp((z - 0.008) / 0.082, 0.0, 1.0));
}
// The inked edge itself: strongest at the corner, gone before the chin's own outline.
float cel_jaw_line(vec3 p) {
	float w = clamp(fwidth(p.y), 0.0002, 0.003);
	float thick = 0.0013 * smoothstep(-0.018, 0.0, p.z) * (1.0 - smoothstep(0.045, 0.080, p.z));
	return cel_jaw * step(0.02, abs(p.x)) * step(-0.018, p.z) * step(0.0001, thick) * (1.0 - smoothstep(thick, thick + w, abs(p.y - cel_jaw_y(p.z))));
}

// Drawn cast shadows on the head: the nose's wedge, the eye sockets under the brow, the jaw's shadow on the neck.
float cel_head_shadow(vec3 p, vec3 l) {
	float side = l.x >= 0.0 ? -1.0 : 1.0;    // the shadow falls away from the light
	vec2 q = vec2(p.x * side, p.y);
	float len = clamp(abs(l.x) / max(l.z, 0.15), 0.25, 1.0);
	float wedge = max(max(cel_edge(vec2(0.0015, 1.692), vec2(0.0055 + 0.0165 * len, 1.6595), q), cel_edge(vec2(0.0055 + 0.0165 * len, 1.6595), vec2(-0.001, 1.6555), q)), -0.0010 - q.x);
	float neck = p.y - mix(1.548, 1.572, smoothstep(0.0, 0.07, abs(p.x)));
	float under = p.y < 1.602 && p.z < 0.085 ? 1.0 : 0.0;
	float w = clamp(fwidth(p.y), 0.0002, 0.003);
	float s = step(0.04, p.z) * step(1.65, p.y) * smoothstep(-w, w, -wedge);
	if (cel_jaw > 0.5) {   // under the bone, closing towards the ear
		float low = p.y - mix(1.607, 1.545, smoothstep(-0.012, 0.050, p.z));
		return max(s, smoothstep(-w, w, low) * smoothstep(-w, w, cel_jaw_y(p.z) - p.y) * step(-0.014, p.z) * step(p.z, 0.088) * step(-0.2, l.y));
	}
	return max(s, under * smoothstep(-w, w, neck) * step(p.y, 1.60) * step(-0.2, l.y));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp(fwidth(ndl), 0.004, 0.03);
	vec3 e = cel_exposed(LIGHT_COLOR / PI);
	float paint = smoothstep(0.45, 0.6, cel_paint);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02 - w, 0.02 + w, ndl) * smoothstep(0.38, 0.52, ATTENUATION) * paint;
		if (cel_head > 0.5) lit *= 1.0 - cel_head_shadow(cel_rest, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz * head_basis);
		// cloth shadows lean cool, skin shadows stay warm
		vec3 shade = mix(vec3(0.27, 0.27, 0.40), vec3(0.62, 0.38, 0.32), cel_skin);
		float spark = smoothstep(0.90 - w, 0.90 + w, ndl) * mix(0.05, 0.12, cel_skin);
		float edge = smoothstep(0.70, 0.76, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * smoothstep(0.15, 0.25, ndl) * 0.16;
		DIFFUSE_LIGHT += e * (mix(shade, vec3(1.0), lit) + (spark + edge) * lit);
	} else {
		DIFFUSE_LIGHT += e * smoothstep(0.0, 0.12, ndl) * ATTENUATION * mix(0.6, 1.0, paint) * 0.8;   // lamps, ki glow
	}
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT, vec3(1.02));
}
