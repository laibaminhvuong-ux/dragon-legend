// Facial ink on the player's skinned head. Coordinates in mm from the eye line.
// Values follow FaceShape.People, FaceShape.Stare and Fighter.FACES.
shader_type spatial;
render_mode depth_draw_never, specular_disabled;
#include "res://characters/shaders/cel_light.gdshaderinc"

uniform int lineage;
uniform int stare;
uniform vec4 skin_color : source_color;
uniform vec4 eye_color : source_color;
uniform vec4 brow_color : source_color;
uniform vec4 scalp : source_color;
uniform float brows = 1.0;
uniform vec4 face_eyes;
uniform vec4 face_brows;
uniform vec4 face_mouth;
uniform float feminine;
uniform int face;
uniform float blink;
uniform float mouth_open;
const int HUMAN = 1;
const int HALF = 2;
const int SAIYAN = 3;
const int HARD = 1;
const int TENSE = 2;
const int BARE = 3;
const int BEAST = 4;
const int FOCUS = 5;
const int FURY = 6;
const vec3 INK = vec3(0.028,0.013,0.023);
varying vec3 rest;

void vertex() { rest = CUSTOM0.xyz; }

float fill(float d) {
	float w = clamp(0.65 * fwidth(d), 0.25, 3.5);
	return 1.0 - smoothstep(-w, w, d);
}
float oval(vec2 p, vec2 r) { return (length(p/r)-1.0)*min(r.x,r.y); }
float stroke(vec2 p, vec2 a, vec2 b, float r, float tip) {
	vec2 v = b-a;
	float t = clamp(dot(p-a,v)/dot(v,v),0.0,1.0);
	return length(p-a-v*t) - mix(r,tip,t);
}

// An arched lid, a lifted point or a low wedge. Keep the pupils upright as
// the lid rotates. Its expression also moves the ridge and inner brow.
vec3 eyes(vec2 p, vec3 c, vec3 shade, float px) {
	bool human = lineage == HUMAN;
	bool half_blood = lineage == HALF;
	bool wild = lineage == SAIYAN;
	bool bare = stare == BARE || brows < 0.5;
	bool hurt = face == 5;
	float side = sign(p.x);
	float force = 0.0;
	if (stare == HARD) force = 0.56;
	if (stare == TENSE || bare) force = 0.92;
	if (stare == BEAST || stare == FURY) force = 1.0;
	if (stare == FOCUS) force = 0.28;
	if (face == 1 || face == 3 || face == 6) force = max(force, face == 3 ? 0.62 : 0.85);
	if (hurt) force = -0.8;

	float gap = (human ? 40.0 : (wild ? 37.0 : 39.0)) + feminine * 1.2 + face_eyes.y * 820.0;
	vec2 q = vec2(abs(p.x)-gap, p.y - face_eyes.w * 820.0 + feminine * 1.8);
	q /= 1.0 + (face_eyes.x - 1.08) * 0.57;
	float slope = (human ? 0.025 : (wild ? 0.27 : 0.315)) + face_eyes.z * 0.24 + feminine * 0.045;
	slope += force * (half_blood ? 0.21 : 0.23);
	if (hurt) slope = -0.24;
	vec2 e = vec2(q.x, q.y - q.x*slope);
	float w = (human ? 22.0 : (half_blood ? 27.5 : 27.0)) - feminine*0.8;
	float h = (human ? 15.0 : (half_blood ? 17.8 : 10.8)) + feminine*2.8;
	if (stare == FOCUS || face == 4) h *= 0.78;
	if (stare == FURY || face == 6) h += 3.2;
	float u = e.x / w;
	float dome = 1.0 - u*u;
	float lid = human ? 0.94*h*dome : min(h*dome, (wild ? 0.53 : 0.62)*h + e.x*0.075);
	lid -= force*3.0 + (face == 2 ? 1.5 : 0.0);
	float lower = -h * (human ? 0.82 : 0.72) * (1.0 - pow(abs(u), wild ? 3.2 : 2.3));
	float opening = max(max(e.y-lid, lower-e.y), abs(e.x)-w);
	float line = max(px*0.78, (wild ? 4.2 : (half_blood ? 3.7 : 3.0)) + feminine*0.95);
	if (stare == BEAST) {
		float mask = min(opening - 7.0, stroke(e,vec2(5,1),vec2(38,9),12.0,0.3));
		c = mix(c, vec3(0.105,0.018,0.04), fill(mask));
	}
	if (blink > 0.5 || hurt) {
		c = mix(c, INK, fill(max(abs(e.y+4.0-u*u*4.2)-max(2.2,px),abs(e.x)-w)));
		if (hurt) c = mix(c,shade,fill(stroke(e,vec2(12,-9),vec2(23,-6),1.2,0.2)));
	} else {
		vec3 sclera = mix(vec3(1.0,0.98,0.98),vec3(0.62,0.62,0.73),step(lid-3.1,e.y));
		float radius = (human ? 10.4 : (half_blood ? 10.6 : 8.1)) + feminine*1.2;
		radius *= mix(1.0,face_mouth.z,0.8);
		if (stare == TENSE || stare == FURY || face == 6) radius *= 0.77;
		vec2 center = q + vec2(1.8, 0.6 + 1.4*force);
		vec2 r = vec2(radius, radius*1.24);
		float iris = oval(center,r);
		vec3 pigment = mix(eye_color.rgb*2.1+vec3(0.036,0.018,0.008),eye_color.rgb*0.66,step(-2.0,center.y));
		sclera = mix(sclera,INK,fill(iris-1.3));
		sclera = mix(sclera,pigment,fill(iris+0.4));
		sclera = mix(sclera,INK,fill(oval(center,r*0.51)));
		float catchlight = length(center - vec2(side*radius*0.35,radius*0.31)) - (wild ? 2.1 : 3.0);
		sclera = mix(sclera,vec3(1.0),fill(catchlight));
		c = mix(c,INK,fill(opening-max(0.95,px*0.44)));
		c = mix(c,sclera,fill(opening));
		float lash = max(abs(e.y-lid-line*0.32)-line*0.58,abs(e.x)-w);
		lash = min(lash,stroke(e,vec2(w*0.74,h*0.39-force*3.0),vec2(w+6.5, feminine*6.0+1.0),line*0.57,0.12));
		c = mix(c,INK,fill(lash));
	}
	// Natural arc, high angled arch or a heavy broken blade.
	float height = (human ? 26.0 : (half_blood ? 22.5 : 17.0)) + 2.8*feminine;
	height += face_brows.w*650.0 + (face == 2 ? side*4.0 : 0.0) - force*3.0;
	float rise = (human ? -0.09 : (half_blood ? 0.32 : 0.34)) + force*0.28;
	if (hurt) rise = -0.38;
	float span = 29.0*mix(1.0,face_brows.y,0.55);
	float thick = (wild ? 6.7 : (human ? 3.6 : 5.2)) * (0.58+0.42*face_brows.x);
	thick = max(thick,px*0.9);
	float arch = (half_blood ? 6.0 : 4.3) + face_brows.z*2.4 + feminine*1.5;
	vec2 b = vec2(q.x,q.y-height-rise*q.x);
	float stroke_d = min(stroke(b,vec2(-span,0),vec2(9,arch),thick,thick*0.78),
		stroke(b,vec2(9,arch),vec2(span+3.0,-3.5),thick*0.78,0.25));
	if (human) {
		float t = b.x/span;
		float arc = (arch+2.5)*(1.0-t*t);
		stroke_d = max(abs(b.y-arc)-thick*(0.70-0.36*t),abs(b.x)-span);
		stroke_d = min(stroke_d, length(b+vec2(span,0.0))-thick);
	}
	if (bare) {
		c = mix(c,shade,fill(stroke_d-3.8));
		c = mix(c,skin_color.rgb*1.17,fill(stroke(b,vec2(-span,4),vec2(span,8),4.4,0.25)));
	} else {
		vec3 hair = stare > 0 && scalp.a > 0.0 ? scalp.rgb * 0.45 : brow_color.rgb;
		if (half_blood) hair = mix(hair,INK,0.55);
		c = mix(c,INK,fill(stroke_d-0.85));
		c = mix(c,hair,fill(stroke_d+0.35));
	}
	if (force > 0.7) {
		vec2 a = vec2(abs(p.x),p.y);
		c = mix(c,shade,fill(stroke(a,vec2(5,10),vec2(9,26),1.7,0.2)));
		if (stare == TENSE) c = mix(c,shade,fill(stroke(a,vec2(4,29),vec2(16,33),1.2,0.3)));
	}
	return c;
}

vec3 mouth(vec2 p, vec3 c, vec3 shade, float px) {
	bool wild = lineage == SAIYAN;
	float width = (lineage == HUMAN ? 20.0 : (wild ? 18.5 : 15.5)) - feminine*1.3;
	width *= mix(1.0,face_mouth.x,0.65);
	float lift = lineage == HUMAN ? 5.1 : (wild ? 1.4 : -1.4);
	if (face == 1 || face == 3 || face == 5 || stare == TENSE || stare == FURY) lift = -3.5;
	if (face == 4 || stare == FOCUS || face == 7) lift = -1.2;
	float gap = 10.0 * mouth_open;
	if (face == 6) { gap = 16.0; width = 22.5; }
	float u = p.x/width;
	float y = p.y + 59.0 - feminine*2.0 - face_mouth.y*750.0 - u*u*lift;
	if (face == 2 || (wild && stare == 0 && face == 0)) y -= (face == 2 ? 4.5 : 2.5)*u;
	y += gap*0.25;
	float open = gap*max(0.0,1.0-0.6*u*u);
	float edge = max(abs(y)-open,abs(p.x)-width+max(-y,0.0)*0.24);
	float thick = max(px*0.74,1.6);
	c = mix(c,shade,fill(stroke(vec2(p.x,y),vec2(-7,-7.0-gap),vec2(6,-7.0-gap),1.1,0.3)));
	c = mix(c,mix(INK,vec3(0.28,0.042,0.045),feminine*0.56),fill(edge-thick));
	if (gap > 0.0) {
		float fang = wild && face == 6 ? max(0.0,1.0-abs(abs(u)-0.56)*6.0)*5.0 : 0.0;
		float teeth = max(y-open+4.2+fang,-y-open+2.3);
		vec3 inner = mix(vec3(0.25,0.027,0.04),INK,step(-gap*0.38,y));
		if (face == 5) teeth = abs(y)-0.9;
		c = mix(c,mix(inner,vec3(0.97,0.92,0.86),fill(-teeth)),fill(edge));
	}
	return c;
}

void fragment() {
	if (rest.z < 0.04 || rest.y < 1.593 || rest.y > 1.765 || abs(rest.x) > 0.09) discard;
	vec2 p = vec2(rest.x,rest.y-1.692)*1000.0;
	vec2 a = vec2(abs(p.x),p.y);
	float px = min(6.0,fwidth(p.y));
	vec3 c = skin_color.rgb;
	vec3 shade = c * vec3(0.58,0.37,0.35);
	c = eyes(p,c,shade,px);
	float length_n = (lineage == HALF ? 29.0 : 34.0) - 3.0*feminine;
	float bridge = stroke(p,vec2(-4,-9),vec2(-5,-length_n+3.0),0.16,1.3-0.5*feminine);
	float tip = stroke(p,vec2(-6,-length_n+3.0),vec2(1,-length_n),1.35,0.56);
	c = mix(c, mix(INK,shade,0.4),fill(min(bridge,tip)));
	if (lineage == HALF) {
		c = mix(c,shade,fill(stroke(a,vec2(61,-12),vec2(47,-21),1.65,0.16)));
	}
	if (lineage == SAIYAN) {
		c = mix(c,shade,fill(stroke(a,vec2(62,-15),vec2(35,-25),1.9,0.12)));
		if (stare == TENSE || stare == FURY) c = mix(c,shade,fill(stroke(a,vec2(54,-23),vec2(44,-27),1.2,0.2)));
	}
	if (face_mouth.w == 1.0 && p.x > 0.0) c = mix(c,shade,fill(stroke(p,vec2(42,-17),vec2(47,-34),1.5,0.2)));
	if (face_mouth.w == 2.0) {
		float dots = min(length(a-vec2(43,-25)),min(length(a-vec2(50,-22)),length(a-vec2(55,-26))));
		c = mix(c,shade,fill(dots-1.6));
	}
	c = mouth(p,c,shade,px);
	// Leave the scalp and its temples to the underlying outfit shader.
	if (scalp.a > 0.5 && rest.y > 1.72) {
		float az = degrees(atan(abs(rest.x),rest.z+0.008));
		float limit = az < 50.0 ? mix(1.778,1.752,az/50.0) : mix(1.752,1.728,(az-50.0)/16.0);
		if (rest.y > limit) discard;
	}
	ALBEDO = c;
	ALPHA = 1.0;
	AO = CEL_AMBIENT;
	ROUGHNESS = 1.0;
	cel_skin = 1.0;
	cel_paint = 1.0;
	cel_rest = rest;
	cel_head = cel_face(rest,0.0,1.0,NORMAL,LIGHT_VERTEX,VIEW_MATRIX);
}
