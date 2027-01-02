// The player's facial ink, in millimetres relative to the eye line in CUSTOM0.
// The same geometry and cel light as the body, drawn over its human features.
shader_type spatial;
render_mode depth_draw_never, specular_disabled;
#include "res://characters/shaders/cel_light.gdshaderinc"

uniform int kind;
uniform bool slim;
uniform vec4 skin_color : source_color;
uniform vec4 eye_color : source_color;
uniform vec4 face_eyes;
uniform vec4 face_brows;
uniform vec4 face_mouth;
uniform float feminine;
uniform int face;
uniform float blink;
uniform float mouth_open;

const int NAMEK = 1;
const int FIRST = 2;
const int SECOND = 3;
const int THIRD = 4;
const int FINAL = 5;
const int FULL = 6;
const int GOLD = 7;
const int BLACK = 8;
const int SOFT = 9;
const int SUPER = 10;
const int KID = 11;
const int PURE = 12;
const vec3 INK = vec3(0.014, 0.006, 0.019);
const vec3 BONE = vec3(1.0, 0.94, 0.81);
varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

float fill(float d) {
	float w = clamp(fwidth(d) * 0.62, 0.3, 4.0);
	return 1.0 - smoothstep(-w, w, d);
}
float oval(vec2 p, vec2 r) { return (length(p / r) - 1.0) * min(r.x, r.y); }
float stroke(vec2 p, vec2 a, vec2 b, float r, float tip) {
	vec2 v = b - a;
	float t = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	return length(p - a - v * t) - mix(r, tip, t);
}

vec3 eyes(vec2 p, vec3 c, vec3 shade, float px) {
	bool frost = kind >= FIRST && kind <= BLACK;
	bool calm = frost && kind >= FINAL;
	bool soft = kind == SOFT;
	bool kid = kind == KID;
	bool hollow = kind == PURE;
	bool heavy = kind == SECOND || kind == THIRD || kind == NAMEK;
	float mood = face == 5 ? -1.0 : (face == 1 || face == 6 ? 1.0 : (face == 3 ? 0.8 : (face == 7 ? 0.36 : 0.0)));
	float gap = soft ? 46.0 : (kid ? 36.0 : 38.0);
	float slope = frost ? (calm ? 0.24 : 0.42) : (soft || kid ? 0.0 : 0.28);
	if (kind == SUPER || hollow) slope = 0.48;
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - gap - face_eyes.y * 850.0, p.y - face_eyes.w * 850.0);
	q.y -= (face == 2 ? side * 2.5 : 0.0);
	q /= 1.0 + (face_eyes.x - 1.08) * 0.53;
	float tilt = slope + face_eyes.z * 0.42 + mood * 0.21;
	vec2 e = vec2(q.x, q.y - tilt * q.x);
	float w = soft ? 15.0 : (kid ? 25.0 : (calm ? 25.0 : 26.0));
	float h = soft ? (slim ? 13.0 : 16.0) : (kid ? (slim ? 22.5 : 26.5) : (hollow ? 16.0 : (calm ? 8.0 : 11.0)));
	if (kind == FULL) h = 12.0;
	if (kind == GOLD) w = 28.5;
	if (kind == BLACK) h = 6.8;
	if (kind == THIRD) h = 8.0;
	h += feminine * 1.5 + (face == 6 ? 3.0 : (face == 4 ? -2.5 : 0.0));
	float u = e.x / w;
	float lid = h * (soft ? 0.34 : 0.83) - max(mood, 0.0) * 3.0;
	float edge = max(e.y - lid, oval(e, vec2(w,h)));
	if (!soft && !kid) {
		// Taper both ends of the opening. The dark rim carries on past the temple.
		edge = max(e.y - lid * (1.0 - u*u), -e.y - h * (1.0 - u*u));
	}
	if (kid) edge = oval(e, vec2(w,h - 4.0 * mood));
	float thick = max(px * 0.72, (heavy || hollow ? 6.0 : 3.4) + feminine);
	vec3 rim = kind == BLACK ? vec3(0.54,0.055,0.16) : INK;
	if (heavy || hollow || kind == SUPER || soft) {
		float band = kind == SECOND ? 15.0 : (heavy ? 11.0 : 7.0);
		float ridge = lid + band + face_brows.w * 480.0 + face_brows.z * 2.4;
		float arch = ridge - u * u * 6.0;
		float width = w + 6.0 * face_brows.y;
		float brow = max(abs(e.y - arch) - band * (0.62 + 0.31 * face_brows.x), abs(e.x) - width);
		c = mix(c, kind == SECOND ? shade * 0.6 : shade, fill(brow));
		c = mix(c, c * 1.45 + 0.055, fill(max(abs(e.y - arch - band * 0.84) - 1.8, abs(e.x) - width * 0.78)));
	}
	if (blink > 0.5 || face == 5) {
		float lid_line = max(abs(e.y + 3.0 - u*u * 5.0) - max(2.6,px), abs(e.x)-w);
		return mix(c, rim, fill(lid_line));
	}
	float outer = edge - thick;
	if (!soft && !kid) outer = min(outer, stroke(e, vec2(9.0, lid), vec2(w + 11.0, 5.0), 5.0, 0.3));
	if (kind == THIRD || hollow) outer = min(outer, oval(e, vec2(w + 4.0, h + 8.0)));
	c = mix(c, rim, fill(outer));
	vec3 white = mix(vec3(1.0),vec3(0.64,0.66,0.8),step(lid-3.0,e.y));
	vec3 iris = eye_color.rgb * 1.5 + vec3(0.035,0.012,0.02);
	if (kind == NAMEK) white = vec3(1.0,0.85,0.4);
	if (kind == THIRD || kind == GOLD || hollow) white = INK;
	if (kind == BLACK) white = vec3(1.0,0.19,0.32);
	vec2 center = q + vec2(kid ? 5.0 : 1.0, 0.0);
	vec2 radii = frost ? vec2(calm ? 5.0 : 8.0, 12.0) : vec2(9.0, 12.0);
	if (kid) radii = vec2(6.5);
	if (soft) radii = vec2(11.0,13.0);
	if (hollow) radii = vec2(2.8,4.0);
	radii *= face_mouth.z * (face == 6 ? 0.78 : 1.0);
	white = mix(white, INK, fill(oval(center, radii + 1.4)));
	white = mix(white, iris, fill(oval(center, radii)));
	if (!hollow) {
		vec2 pupil = radii * (frost ? vec2(0.30,0.89) : vec2(0.60));
		white = mix(white, INK, fill(oval(center, pupil)));
		white = mix(white, vec3(1.0), fill(length(center - vec2(side * 3.2, 3.1)) - 2.1));
	}
	return mix(c, white, fill(edge));
}

vec3 mouth(vec2 p, vec3 c, float px) {
	bool fangs = kind == SECOND || kind == THIRD;
	bool grin = kind == SUPER || kind == KID;
	bool split = kind == PURE;
	float width = kind == NAMEK ? 24.0 : (kind == SOFT ? 38.0 : 42.0);
	if (grin || split) width = kind == KID ? 60.0 : 53.0;
	width *= 1.0 + (face_mouth.x - 1.0) * 0.54;
	float x = p.x / width;
	float curve = grin ? 16.0 : (kind == FIRST || kind == SOFT ? 8.0 : 2.0);
	if (kind == SOFT) curve = 12.0;
	if (kind == NAMEK || kind == SECOND) curve = -5.0;
	if (kind == FULL) curve = -2.5;
	if (kind == GOLD) curve = 5.0;
	if (kind == BLACK) curve = 0.0;
	if (face == 1 || face == 3 || face == 4) curve -= 5.0;
	if (face == 5) curve = -9.0;
	float y = p.y + 58.0 - face_mouth.y * 850.0 - curve * x*x;
	if (face == 2 || kind == FIRST) y -= x * 4.0;
	if (split) y -= abs(fract(x * 3.3) - 0.5) * 12.0 - 3.0;
	float gap = fangs ? (kind == THIRD ? 11.0 : 8.0) : (grin ? 12.0 : 0.0);
	if (face == 5) gap = 1.0;
	gap += face == 6 ? 15.0 : mouth_open * 10.0;
	float open = gap * max(0.0, 1.0-x*x);
	float edge = max(abs(y) - open, abs(p.x) - width);
	vec3 ink = kind == BLACK ? vec3(0.87,0.13,0.27) : INK;
	c = mix(c, ink, fill(edge - max(split ? 3.1 : 1.95, px * 0.82)));
	if (split) {
		vec2 m = vec2(abs(x) * 45.0, y);
		c = mix(c, ink, fill(min(stroke(m,vec2(26,0),vec2(32,-11),2.0,0.2),stroke(m,vec2(40,0),vec2(46,11),2.0,0.2))));
	}
	if (gap > 0.0) {
		float teeth = y - open + 4.0;
		if (fangs) {
			float fang = max(0.0, 1.0 - abs(abs(x)-0.54) * 7.0);
			if (kind == SECOND) fang = max(0.0, 1.0 - abs(abs(x)-0.45) * 8.0);
			if (kind == THIRD) fang = max(fang, 0.76 * (1.0 - abs(fract(x*4.5)-0.5)*2.0));
			teeth += fang * 12.0;
		} else if (grin || face == 5) {
			teeth = abs(y + 0.9 * sin(x*5.0)) - 0.85 - mouth_open * 7.0;
			teeth = min(teeth, abs(fract(x*4.4)-0.5)*12.0 - max(0.0,abs(y)*0.24-0.65));
		}
		vec3 inside = mix(INK, BONE, fill(-teeth));
		c = mix(c, inside, fill(edge) * smoothstep(0.0,3.0,open));
	}
	return c;
}

void fragment() {
	if (rest.z < 0.035 || rest.y < 1.585 || rest.y > 1.765 || abs(rest.x) > 0.094) discard;
	vec2 p = vec2(rest.x, rest.y - 1.692) * 1000.0;
	vec2 a = vec2(abs(p.x),p.y);
	float px = min(6.0, fwidth(p.y));
	vec3 c = skin_color.rgb;
	vec3 shade = c * vec3(0.52,0.36,0.46);
	if (kind == NAMEK) {
		float plate = stroke(a,vec2(4,12),vec2(26,38),4.0,1.0);
		float nose = stroke(a,vec2(8,-34),vec2(17,-28),3.0,0.9);
		c = mix(c,shade,fill(min(plate,oval(a-vec2(0,-33),vec2(19,6)))));
		c = mix(c,INK,fill(nose));
		for (int i=0; i<3; i++) {
			vec2 s = a + vec2(float(i)*3.0,float(i)*7.0);
			c = mix(c,shade,fill(stroke(s,vec2(48,-25),vec2(71,-13),2.8,0.3)));
		}
	} else if (kind < SOFT) {
		float notch = stroke(a,vec2(72,-3),vec2(38,-35),4.0,0.2);
		if (kind <= THIRD || kind == FULL) c = mix(c,shade,fill(notch));
		if (kind == THIRD) c = mix(c,INK,fill(stroke(a,vec2(37,-9),vec2(49,-39),4.0,0.2)));
		if (kind == GOLD || kind == BLACK) c = mix(c,eye_color.rgb,fill(stroke(a,vec2(62,-7),vec2(39,-26),2.6,0.1)));
	} else {
		vec2 spots = a - vec2(slim ? 56.0 : 61.0, -23.0);
		c = mix(c,shade,fill(min(length(spots)-4.0,length(spots-vec2(9,5))-2.5)));
		if (kind == PURE) c = mix(c,INK,fill(stroke(a,vec2(43,-9),vec2(39,-32),5.0,0.2)));
	}
	c = eyes(p,c,shade,px);
	c = mouth(p,c,px);
	ALBEDO = c;
	ALPHA = 1.0;
	AO = CEL_AMBIENT;
	ROUGHNESS = 1.0;
	cel_skin = 1.0;
	cel_paint = 1.0;
	cel_rest = vec3(rest.xy, rest.y > 1.645 ? 0.0 : rest.z); // no human nose wedge
	cel_head = cel_face(rest, 0.0, 1.0, NORMAL, LIGHT_VERTEX, VIEW_MATRIX);
}
