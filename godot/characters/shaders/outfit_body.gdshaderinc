// Shared by outfit.gdshader (standard look) and outfit_toon.gdshader (anime look): uniforms, regions, face.

// 0 skin 1 top 2 pants 3 boots 4 belt 5 wrist 6 sleeve 7 forearm 8 hands 9 undershirt 10 plate 11 upper arm 12 trim
// 13 boot trim 14 boot laces
uniform vec4 colors[15] : source_color;
uniform float cloth = 0.0;        // Cloth amount (0 tight .. 1 baggy): soft fold shadows on loose clothes
uniform float sleeve_end = 0.3;   // rest |x| where the clothed part of the arm ends
uniform float boot_top = 0.24;    // rest height of the boots' top edge (Cloth.boot_top)
uniform float boot_detail = 0.0;  // 1 = cuff trim line, wrap laces and a dark sole on the boots
uniform vec4 skin_color : source_color = vec4(0.95, 0.8, 0.65, 1.0);
uniform float skin_metal = 0.0;
uniform float plate_gloss = 0.0;
uniform float cloth_rough = 0.88;   // per outfit / look (Outfits.parts "rough", look.clothRough): gi 0.9 .. leather 0.6
uniform float plate_rough = 0.42;  // armour plate (look.plateRough); was 0.3 + specular 0.6, hot spots
uniform float plate_spec = 0.45;
uniform vec4 eye_color : source_color = vec4(0.16, 0.11, 0.08, 1.0);
uniform int face = 0;            // 0 calm, 1 fierce, 2 smirk, 3 determined, 4 cold, 5 hurt, 6 shout, 7 powered-up glare (Fighter._update_face)
uniform float blink = 0.0;       // 1 = eyes shut (a blink)
uniform float mouth_open = 0.0;  // 0..1 the mouth opens (talking, hurt)
uniform float elder = 0.0;       // 1 = look.age "elder": forehead, cheek and eye-corner lines
uniform float brows = 1.0;
uniform vec4 scalp : source_color = vec4(0.0);   // a = 1: the scalp under the hair is painted in the hair colour, so no bald gap shows below it
uniform vec4 brow_color : source_color = vec4(0.08, 0.06, 0.05, 1.0);
// per-character face proportions (FaceShape); the defaults are the original face
uniform vec4 face_eyes = vec4(1.0, 0.0, 0.0, 0.0);    // size, extra gap, outer-corner tilt, height offset
uniform vec4 face_brows = vec4(1.0, 1.0, 0.0, 0.0);   // thickness, length, arch, height offset
uniform vec4 face_mouth = vec4(1.0, 0.0, 1.0, 0.0);
uniform float feminine = 0.0;   // female faces: bolder lashes with a flick, coloured lips   // width, height offset, iris size, mark (1 scar, 2 freckles)
uniform float manga = 1.0;   // 1 = manga-style painted face (default), 0 = the earlier face
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
// cast batch B4 (CastB4.apply): a pattern on the bare skin, the face in its own colour, the Majin forehead "M"
uniform int skin_pattern = 0;   // 0 none, 1 spots (Cel), 2 plates (cyborg panel seams), 3 majin (soft glossy Boo tone)
uniform vec4 pattern_color : source_color = vec4(0.12, 0.23, 0.07, 1.0);
uniform vec4 face_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a = 1: face front in this colour
uniform float forehead_mark = 0.0;
uniform vec4 mark_color : source_color = vec4(0.1, 0.05, 0.05, 1.0);

varying vec3 rest;
void vertex() { rest = CUSTOM0.xyz; }

float above(float v, float e) { float w = max(fwidth(v), 1e-4); return smoothstep(e - w, e + w, v); }
float inside(float sdf) { float w = clamp(fwidth(sdf) * 0.7, 1e-5, 0.004); return 1.0 - smoothstep(-w, w, sdf); }
float ellipse(vec2 q, vec2 ab) { return (length(q / ab) - 1.0) * min(ab.x, ab.y); }
// Soft cloth folds (stable in rest space, so they follow the animation): 0..1 where a fold's shadow lies.
float fold_band(float v, float w) { return smoothstep(0.72, 0.98, sin(v)) * w; }
float cloth_folds(vec3 p, float is_arm) {
	float ax = abs(p.x);
	float wob = 0.75 + 0.25 * sin(p.x * 23.0 + p.y * 17.0 + p.z * 19.0);   // folds come and go along their length
	float f = 0.0;
	// trousers: bunched zigzag folds above the boots, diagonal creases at the knee, long folds down the thigh
	float pants = above(p.y, boot_top + 0.01) * (1.0 - above(p.y, 0.92)) * (1.0 - is_arm);
	if (pants > 0.0) {
		float lx = p.x - sign(p.x) * 0.089;
		float th = atan(lx, p.z + 0.01);
		float side = sign(p.x);
		f = max(f, fold_band((p.y - boot_top) * 80.0 + 1.1 * sin(th * 3.0 + p.y * 21.0), 1.0 - smoothstep(boot_top + 0.06, boot_top + 0.12, p.y)));
		f = max(f, fold_band(p.y * 40.0 + th * 1.4 * side, smoothstep(0.44, 0.48, p.y) * (1.0 - smoothstep(0.57, 0.64, p.y))) * wob);
		f = max(f, fold_band(th * 2.0 * side + p.y * 16.0, smoothstep(0.64, 0.7, p.y) * (1.0 - smoothstep(0.82, 0.88, p.y)) * 0.9) * wob);
		f *= pants;
	}
	// sleeves: rings bunched near the shoulder and the hem / elbow
	if (is_arm > 0.0 && ax < sleeve_end) {
		float ph = atan(p.z + 0.065, p.y - 1.44);
		float sl = fold_band((ax - 0.2) * 58.0 + 0.9 * sin(ph * 2.0 + ax * 31.0), 1.0) * wob;
		sl *= 1.0 - above(ax, sleeve_end - 0.02);
		f = max(f, sl * is_arm);
	}
	// top: folds fanning up from the sash, diagonal pulls from the armpits on the chest
	float top = above(p.y, 1.0) * (1.0 - above(p.y, 1.36)) * (1.0 - is_arm);
	if (top > 0.0) {
		float th = atan(p.x, p.z);
		f = max(f, fold_band(th * 9.0 + 1.4 * sin(p.y * 13.0 + th * 2.0), (1.0 - smoothstep(1.04, 1.17, p.y))) * wob * top);
		f = max(f, fold_band((p.y + ax * 1.3) * 42.0, smoothstep(0.07, 0.13, ax) * smoothstep(1.12, 1.2, p.y) * (1.0 - smoothstep(1.3, 1.36, p.y)) * 0.85) * wob * top);
	}
	return f;
}

// B4 Cel spots: distance to the nearest of a jittered 3D grid of blobs (rest space, so they follow the animation)
float spot_field(vec3 p) {
	vec3 q = p * 30.0;
	vec3 i = floor(q);
	vec3 f = fract(q);
	float d = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 h = fract(sin(vec3(dot(i + o, vec3(127.1, 311.7, 74.7)), dot(i + o, vec3(269.5, 183.3, 246.1)), dot(i + o, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
				d = min(d, length(o + h - f) / (0.6 + 0.4 * h.x));
			}
		}
	}
	return d;
}

float segment(vec2 q, vec2 a, vec2 b, float r) {
	vec2 pa = q - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

// a brush stroke: a segment whose radius runs from ra to rb
float taper(vec2 q, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = q - a, ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-9), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

void fragment() {
	vec3 p = rest;
	float ax = abs(p.x);
	float glare = 0.0;   // powered-up iris: lit from inside
	// torso, bottom to top (rgb = colour, a = 1 cloth / 0 skin)
	vec4 col = colors[3];
	col = mix(col, colors[2], above(p.y, boot_top));
	col = mix(col, colors[4], above(p.y, 0.93));
	col = mix(col, colors[1], above(p.y, 1.0));
	col = mix(col, colors[12], above(p.y, 1.0) * (1.0 - above(p.y, 1.04)) * plate_gloss);
	col = mix(col, colors[10], above(p.y, 1.13));
	float vneck = above(p.y, 1.36) * above(p.z, 0.03) * (1.0 - above(ax, (p.y - 1.33) * 0.9));
	col = mix(col, colors[9], vneck);
	float neck = max(above(p.y, 1.47) * (1.0 - above(ax, 0.085)), above(p.y, 1.53));
	col = mix(col, colors[0], neck);
	// arms
	vec4 arm = colors[6];
	arm = mix(arm, colors[11], above(ax, 0.3));
	arm = mix(arm, colors[7], above(ax, 0.47));
	arm = mix(arm, colors[5], above(ax, 0.665));
	arm = mix(arm, colors[8], above(ax, 0.735));
	float is_arm = above(ax, 0.2) * above(p.y, 1.22);
	col = mix(col, arm, is_arm);
	// boots: dark sole, wrap laces round the shaft, a contrasting trim line at the cuff
	float boot = (1.0 - above(p.y, boot_top)) * (1.0 - is_arm);
	if (boot > 0.0 && boot_detail > 0.0) {
		// wrap laces: tilted bands, alternating, so they cross on the front of the shin
		float lx = p.x - sign(p.x) * 0.089;
		float lace = 0.0;
		float lace_lo = 0.13, lace_hi = boot_top - 0.045;
		for (int k = 0; k < 3; k++) {
			float yk = mix(lace_lo, lace_hi, float(k) / 2.0);
			float tilt = (k % 2 == 0 ? 0.32 : -0.32) * lx * step(-0.01, p.z);
			lace = max(lace, 1.0 - above(abs(p.y - yk - tilt), 0.0045));
			lace = max(lace, (1.0 - above(abs(p.y - yk + tilt), 0.0045)) * step(-0.01, p.z));
		}
		vec3 bc = col.rgb;
		bc = mix(bc, colors[14].rgb, lace);
		bc = mix(bc, colors[13].rgb, above(p.y, boot_top - 0.03) * (1.0 - above(p.y, boot_top - 0.016)));
		bc = mix(bc, bc * 0.42, 1.0 - above(p.y, 0.017));
		col.rgb = mix(col.rgb, bc, boot);
	}

	float skin = 1.0 - col.a;
	vec3 c = mix(col.rgb, skin_color.rgb, skin);
	// ---- cast batch B4: face colour, skin pattern (bare skin only; the face itself stays clear)
	float face_area = inside(ellipse(vec2(p.x, p.y - 1.668), vec2(0.07, 0.072))) * above(p.z, 0.045) * (1.0 - is_arm);
	c = mix(c, face_tint.rgb, face_tint.a * face_area * skin);
	if (skin_pattern > 0 && skin > 0.0) {
		float on = skin * (1.0 - face_area);
		if (skin_pattern == 1) {
			c = mix(c, pattern_color.rgb, inside(spot_field(p) - 0.42) * on);
		} else if (skin_pattern == 2) {
			float ry = abs(fract(p.y * 7.0 + 0.5) - 0.5) / 7.0;   // seams: rings every 14 cm, lines along the limbs
			float rx = abs(fract(p.x * 6.0 + 0.5) - 0.5) / 6.0;
			c = mix(c, pattern_color.rgb, max(inside(ry - 0.0022), inside(rx - 0.0022)) * on * 0.85);
		} else if (skin_pattern == 3) {
			float belly = inside(ellipse(vec2(p.x, p.y - 1.16), vec2(0.13, 0.2))) * above(p.z, 0.02) * (1.0 - is_arm);
			c = mix(c, c * 1.12 + 0.03, belly * skin);
		} else if (skin_pattern == 4) {   // MajinBody: hands dipped in the dark tone, a row of spots above the wavy border
			float turn = atan(p.z + 0.065, p.y - 1.44);
			float dip = above(ax, 0.625 + 0.016 * sin(turn * 4.0));
			vec2 spot = vec2(ax - 0.575, (fract(turn * 4.0 / TAU + 0.625) - 0.5) * 0.068);
			c = mix(c, pattern_color.rgb, max(dip, inside(length(spot) - 0.0085)) * is_arm * skin);
		}
	}

	// ---- face (front of the head)
	float front = above(p.z, 0.05) * above(p.y, 1.58) * (1.0 - is_arm);
	if (front > 0.0) {
		if (manga > 0.5) {
		// ---- drawn face, 1990s martial-arts TV animation (2026-12-30): large angular eyes set under the brow, a thick upper
		// lash line with a sharp outer corner, solid dark iris with one light, heavy tapered brows, an inked nose, a firm
		// mouth. Lines never get thinner than about a pixel, so an expression still reads at gameplay distance. Parameters
		// as before: face_eyes / face_brows / face_mouth (FaceShape), feminine, elder, brows, blink, mouth_open.
		float px = clamp(fwidth(p.y), 0.0, 0.006);
		vec2 q = vec2(ax - 0.0405 - face_eyes.y, p.y - 1.692 - face_eyes.w);
		q.y -= q.x * (face_eyes.z * 0.45 + 0.06);
		q /= mix(1.0, face_eyes.x, 0.8);
		float cut = 0.0005;         // how far the upper lid comes down (expression)
		float droop = 0.10;         // inner-corner tilt of the upper lid
		float iris_k = 1.0;
		if (face == 1) { cut = 0.0050; droop = 0.42; }       // fierce
		else if (face == 3) { cut = 0.0032; droop = 0.30; }  // determined
		else if (face == 4) { cut = 0.0075; droop = 0.10; }  // cold
		else if (face == 2) { cut = 0.0040; droop = 0.20; }  // smirk
		else if (face == 5) { cut = 0.0100; droop = -0.40; } // hurt: squeezed, inner corners up
		else if (face == 6) { cut = 0.0010; droop = 0.44; iris_k = 0.80; }  // shout: wide open, small iris
		else if (face == 7) { cut = 0.0048; droop = 0.46; iris_k = 0.92; }  // powered-up glare
		vec3 ink_col = vec3(0.030, 0.018, 0.028);
		vec3 skin_shade = skin_color.rgb * vec3(0.60, 0.36, 0.30);
		vec2 ab = mix(vec2(0.0262, 0.0172), vec2(0.0256, 0.0215), feminine);   // half width, half height
		float arch = ab.y * 1.02 * (1.0 - pow(clamp(abs(q.x - 0.004) / (ab.x * 1.04), 0.0, 1.0), 2.6));
		float lid = min(arch, ab.y * 0.80 - cut + droop * q.x);        // the upper lid: an arch cut by a slanted line
		float floor_y = -ab.y * 0.78 * (1.0 - pow(clamp(abs(q.x - 0.003) / (ab.x * 1.05), 0.0, 1.0), 2.2)) + (face == 5 ? 0.004 : 0.0);
		float eye_sdf = max(max(q.y - lid, floor_y - q.y), abs(q.x) - ab.x);
		float shut = step(0.5, blink);
		float eye = inside(eye_sdf) * front * (1.0 - shut);
		vec2 iq = q - vec2(-0.0015, 0.0006);
		vec2 ib = mix(vec2(0.0122, 0.0162), vec2(0.0128, 0.0176), feminine) * mix(1.0, face_mouth.z, 0.6) * iris_k;
		float iris = inside(ellipse(iq, ib)) * eye;
		float pupil = inside(ellipse(iq, ib * (face == 7 ? 0.30 : 0.46))) * eye;
		vec2 lq = vec2(iq.x * sign(p.x), iq.y);                        // the light sits on the same side in both eyes
		float shine = inside(ellipse(lq - vec2(0.0040, 0.0050), max(vec2(0.0034, 0.0042), vec2(px * 0.8)))) * eye;
		vec3 iris_col = mix(eye_color.rgb * 2.4, eye_color.rgb * 0.7, above(iq.y, -ib.y * 0.10 + iq.x * iq.x * 30.0));
		iris_col = mix(iris_col, ink_col, 1.0 - inside(ellipse(iq, ib - max(0.0019, px * 0.7))));
		float lash_t = max(mix(0.0046, 0.0084 + 0.0010 * feminine, smoothstep(-ab.x, ab.x * 0.8, q.x)), px * 1.5);
		float lash = inside(max(abs(q.y - lid - lash_t * 0.42) - lash_t * 0.5, abs(q.x - 0.001) - ab.x * 1.03)) * front;
		vec2 corner = vec2(ab.x * 0.80, min(ab.y * 0.72, ab.y * 0.80 - cut + droop * ab.x * 0.80) + lash_t * 0.40);   // on the lid
		lash = max(lash, inside(taper(q, corner, corner + vec2(ab.x * 0.62, mix(-0.0075, 0.0040, feminine)), 0.0040, 0.0002)) * front);
		float low_r = max(0.0013, px * 0.55);
		float lower = inside(max(abs(q.y - floor_y) - low_r, max(q.x - ab.x * 0.98, -q.x - ab.x * mix(0.10, 0.45, feminine)))) * front;
		c = mix(c, mix(vec3(0.97, 0.97, 0.99), vec3(0.62, 0.64, 0.78), above(q.y, lid - 0.0034)), eye);
		c = mix(c, iris_col, iris);
		c = mix(c, ink_col, pupil);
		c = mix(c, vec3(1.0), shine);
		if (face == 7) glare = iris * (1.0 - pupil);
		c = mix(c, ink_col, max(lash, lower) * (1.0 - shut));
		// a blink: the shut lid as one tapered curved line
		c = mix(c, ink_col, inside(max(abs(q.y + 0.005 - q.x * q.x * 8.0) - max(px * 0.8, mix(0.0016, 0.0032, smoothstep(-ab.x, ab.x, q.x))), abs(q.x) - ab.x)) * front * shut);
		// brows: heavy brush strokes close over the eye, thick at the nose, kinked before the pointed outer end
		float by = 1.7190 + face_eyes.w * 0.8 + face_brows.w * 0.6 + 0.0035 * feminine;
		float tilt = face == 1 ? 0.56 : (face == 3 ? 0.42 : (face == 4 ? 0.14 : (face == 2 ? 0.26 : (face == 5 ? -0.62 : (face >= 6 ? 0.66 : 0.02)))));
		float lift = face == 0 ? 0.0035 : (face == 2 ? 0.0060 * step(0.0, p.x) : (face == 5 ? 0.0050 : 0.0));   // smirk: one brow up
		vec2 bq = vec2(ax - face_eyes.y, p.y - lift);
		float brow_end = 0.030 + 0.045 * face_brows.y;
		vec2 b0 = vec2(0.0125, by - tilt * 0.017);
		vec2 b1 = vec2(mix(0.0125, brow_end, 0.66), by + tilt * 0.016 + 0.0042 + face_brows.z * 0.0014);
		vec2 b2 = vec2(brow_end, by + tilt * 0.016 - 0.0030 * (1.0 - tilt));
		float bt = max(0.0064 * mix(1.0, face_brows.x, 0.55), px * 1.1);
		float brow = inside(min(taper(bq, b0, b1, bt, bt * 0.78), taper(bq, b1, b2, bt * 0.78, 0.0003))) * front * brows;
		c = mix(c, brow_color.rgb * 0.7, brow);
		if (face == 1 || face >= 5) {   // frown lines between the brows
			c = mix(c, skin_shade, inside(taper(vec2(ax, p.y), vec2(0.0055, 1.7030), vec2(0.0070, 1.7230), 0.0014, 0.0002)) * front);
		}
		// nose: an inked bridge line down one side, the underside and a nostril tick (its shadow wedge is in cel_light)
		float nr = max(0.0013, px * 0.5);
		float nose = (1.0 - feminine) * inside(taper(vec2(p.x, p.y), vec2(-0.0062, 1.6640), vec2(-0.0040, 1.6880), nr, 0.0002));
		nose = max(nose, inside(min(taper(vec2(p.x, p.y), vec2(0.0005, 1.6560), vec2(-0.0072, 1.6610), nr, nr * 0.6), taper(vec2(p.x, p.y), vec2(0.0005, 1.6560), vec2(0.0065, 1.6585), nr, 0.0003))));
		c = mix(c, mix(ink_col, skin_shade, 0.35 + 0.5 * feminine), nose * front);
		// cheekbone stroke and the folds beside the mouth: only on hard faces
		float hard = (1.0 - feminine) * (face == 1 || face >= 5 ? 1.0 : 0.0);
		if (hard > 0.0) c = mix(c, skin_shade, inside(taper(vec2(ax, p.y), vec2(0.0185, 1.6560), vec2(0.0275, 1.6360), 0.0013, 0.0002)) * front);
		// mouth
		vec2 mq = vec2(p.x / mix(1.0, face_mouth.x, 0.6), p.y - 1.6310 - face_mouth.y * 0.6);
		float mr = max(mix(0.0018, 0.0014, feminine), px * 0.75);
		float mouth_sdf = 9.0;
		float open_sdf = 9.0;       // an open mouth: dark inside, teeth above (and below when it is clenched or shouting)
		float gap = 0.0;            // how much of the inside is teeth, from the top
		if (face == 6) { open_sdf = max(abs(mq.x) - 0.0205 - (mq.y + 0.004) * 0.28, abs(mq.y + 0.0060) - 0.0155 + mq.x * mq.x * 8.0); gap = 0.0042; }
		else if (face == 5) { open_sdf = max(abs(mq.x) - 0.0165 + mq.y * 0.25, abs(mq.y - 0.0005 + mq.x * mq.x * 12.0) - 0.0052); gap = 0.03; }
		else if (mouth_open > 0.01) { open_sdf = ellipse(mq - vec2(0.0, -0.0040 * mouth_open), vec2(0.0125, 0.0014 + 0.0085 * mouth_open)); gap = 0.0028 * mouth_open; }
		if (face == 2) mouth_sdf = min(taper(mq, vec2(-0.0125, -0.0010), vec2(0.0050, -0.0012), mr * 0.5, mr), taper(mq, vec2(0.0050, -0.0012), vec2(0.0185, 0.0062), mr, mr * 0.5));
		else if (face == 1 || face == 7) mouth_sdf = min(taper(mq, vec2(0.0, 0.0012), vec2(0.0170, -0.0030), mr * 1.1, mr * 0.4), taper(mq, vec2(0.0, 0.0012), vec2(-0.0170, -0.0030), mr * 1.1, mr * 0.4));
		else if (face == 3 || face == 4) mouth_sdf = min(taper(mq, vec2(0.0, 0.0), vec2(0.0155, -0.0010), mr, mr * 0.4), taper(mq, vec2(0.0, 0.0), vec2(-0.0155, -0.0010), mr, mr * 0.4));
		else if (face == 0) mouth_sdf = min(taper(mq, vec2(0.0, -0.0012), vec2(0.0145, 0.0014), mr, mr * 0.4), taper(mq, vec2(0.0, -0.0012), vec2(-0.0145, 0.0014), mr, mr * 0.4));
		if (feminine > 0.5) c = mix(c, vec3(0.72, 0.26, 0.28), inside(ellipse(vec2(mq.x, mq.y + 0.0022), vec2(0.0098, 0.0040))) * front * step(1.0, open_sdf));
		if (open_sdf < 1.0) {
			c = mix(c, vec3(0.30, 0.04, 0.05), inside(open_sdf) * front);
			float top_in = mq.y + (face == 6 ? 0.0060 - 0.0155 + mq.x * mq.x * 8.0 : (face == 5 ? 0.0 : -0.0030));   // 0 at the upper lip
			float teeth = max(open_sdf + 0.0008, -top_in - gap);
			if (face == 6) {
				teeth = min(teeth, max(open_sdf + 0.0008, mq.y + 0.0180));   // the lower row
				c = mix(c, vec3(0.78, 0.26, 0.26), inside(max(open_sdf + 0.0016, ellipse(mq - vec2(0.0, -0.0170), vec2(0.0125, 0.0068)))) * front);   // tongue
			}
			c = mix(c, vec3(0.97, 0.96, 0.93), inside(teeth) * front);
			if (face == 5) c = mix(c, ink_col, inside(abs(mq.y - 0.0005 + mq.x * mq.x * 12.0) - max(0.0006, px * 0.3)) * inside(open_sdf) * front);   // clenched
			mouth_sdf = abs(open_sdf) - mr * 0.75;
		}
		c = mix(c, vec3(0.10, 0.025, 0.03), inside(mouth_sdf) * front);
		c = mix(c, skin_shade, inside(taper(mq, vec2(-0.0055, -0.0118), vec2(0.0050, -0.0122), 0.0011, 0.0003)) * front * step(1.0, open_sdf));   // under the lower lip
		// blush under the eyes (soft), a mark if any
		c = mix(c, c * vec3(1.0, 0.86, 0.84), 0.35 * inside(ellipse(vec2(ax - 0.05, p.y - 1.672), vec2(0.016, 0.006))) * front * (0.4 + feminine * 0.6));
		if (face_mouth.w > 0.5 && face_mouth.w < 1.5) {
			float scar = inside(segment(vec2(p.x, p.y), vec2(-0.062, 1.708), vec2(-0.032, 1.664), 0.0016));
			c = mix(c, skin_color.rgb * vec3(0.72, 0.52, 0.5), scar * front);
		}
		if (elder > 0.5) {   // age lines: two forehead creases, nose-to-mouth cheek lines, crow's feet
			float ln = inside(segment(vec2(p.x, p.y), vec2(-0.03, 1.757), vec2(0.03, 1.757), 0.0011));
			ln = max(ln, inside(segment(vec2(p.x, p.y), vec2(-0.021, 1.767), vec2(0.021, 1.767), 0.001)));
			ln = max(ln, inside(segment(vec2(ax, p.y), vec2(0.017, 1.656), vec2(0.025, 1.629), 0.0011)));
			ln = max(ln, inside(segment(vec2(ax, p.y), vec2(0.068, 1.701), vec2(0.078, 1.707), 0.0009)));
			ln = max(ln, inside(segment(vec2(ax, p.y), vec2(0.068, 1.694), vec2(0.077, 1.689), 0.0009)));
			c = mix(c, skin_color.rgb * vec3(0.6, 0.47, 0.43), ln * front * skin * 0.85);
		}
		} else {
		vec2 q = vec2(ax - 0.039 - face_eyes.y, p.y - 1.703 - face_eyes.w);   // per-eye frame, +x outwards
			q.y -= q.x * face_eyes.z;                      // tilted eyes (outer corner up or down)
			q /= face_eyes.x;                              // bigger or smaller eyes
			float lid = 0.02;                              // upper lid cut (lower = narrower eye)
			float slope = 0.0;
			if (face == 1) { lid = 0.0068; slope = 0.3; }
			else if (face == 3) { lid = 0.009; slope = 0.18; }
			else if (face == 4) { lid = 0.0035; slope = 0.08; }
			else if (face == 2) { lid = 0.011; slope = 0.1; }
			float top_line = lid + slope * q.x;
			float eye_sdf = max(ellipse(q, vec2(0.021, 0.0128)), q.y - top_line);
			float eye = inside(eye_sdf) * front;
			vec2 iq = q - vec2(-0.002, -0.0015);
			float iris = inside(length(iq) - 0.0105 * face_mouth.z) * eye;
			float pupil = inside(length(iq) - 0.0048 * face_mouth.z) * eye;
			float glint = inside(length(iq - vec2(0.004, 0.0045)) - 0.0026) * eye;
			float lash = (1.0 - inside(eye_sdf + 0.0032 + 0.0018 * feminine)) * inside(eye_sdf - 0.0012) * above(q.y + 0.002, 0.0) * front;
			lash = max(lash, feminine * inside(segment(q, vec2(0.018, 0.006), vec2(0.03, 0.013), 0.0016)) * front);   // outer flick
			vec3 iris_col = mix(eye_color.rgb * 0.55, eye_color.rgb * 1.15, smoothstep(0.0105, 0.002, length(iq - vec2(0.0, -0.004))));
			c = mix(c, vec3(0.97, 0.96, 0.95), eye);
			c = mix(c, iris_col, iris);
			c = mix(c, vec3(0.02), pupil);
			c = mix(c, vec3(1.0), glint);
			c = mix(c, vec3(0.05, 0.04, 0.04), lash);
				// brows: inner end lower when fierce/determined/cold, a soft arch when calm
			float by = 1.73 + (face == 0 ? -0.002 : 0.0) + face_eyes.w + face_brows.w;
			float tilt = face == 1 ? 0.36 : (face == 3 ? 0.24 : (face == 4 ? 0.1 : (face == 2 ? 0.12 : -0.08)));
			vec2 bq = vec2(ax - face_eyes.y, p.y);
			float bx = clamp((bq.x - 0.042) / 0.024, -1.0, 1.0);
			bq.y -= face_brows.z * 0.004 * (1.0 - bx * bx);   // arched or flat brows
			float brow_end = 0.02 + 0.044 * face_brows.y;
			float brow = inside(segment(bq, vec2(0.02, by - tilt * 0.02), vec2(brow_end, by + tilt * 0.024 * face_brows.y), 0.0034 * face_brows.x)) * front * brows;
			c = mix(c, brow_color.rgb, brow);
			// mouth
			vec2 mq = vec2(p.x / face_mouth.x, p.y - 1.628 - face_mouth.y);
			float mouth_sdf;
			if (face == 2) mouth_sdf = segment(mq, vec2(-0.016, -0.001), vec2(0.018, 0.005), 0.0018);
			else if (face == 1 || face == 3) mouth_sdf = segment(mq, vec2(-0.016, 0.0), vec2(0.016, 0.0), 0.002) + mq.x * mq.x * 3.0;
			else if (face == 4) mouth_sdf = segment(mq, vec2(-0.013, 0.0), vec2(0.013, 0.0), 0.0015);
			else mouth_sdf = segment(mq, vec2(-0.015, 0.001), vec2(0.015, 0.001), 0.0017) - (0.0003 - mq.x * mq.x * 0.0);
			if (face == 0) mouth_sdf = max(max(abs(length(mq - vec2(0.0, 0.03)) - 0.031) - 0.0017, abs(mq.x) - 0.016), mq.y - 0.015);
			c = mix(c, vec3(0.32, 0.12, 0.1), inside(mouth_sdf) * front);
			if (feminine > 0.5) {   // lips: a soft rose tint around the mouth line
				float lips = inside(ellipse(vec2(mq.x, mq.y + 0.001), vec2(0.017 * face_mouth.x, 0.0055)));
				c = mix(c, vec3(0.72, 0.3, 0.34), lips * 0.75 * front);
			}
			// a mark: a scar across one cheek, or freckles
			if (face_mouth.w > 0.5 && face_mouth.w < 1.5) {
				float scar = inside(segment(vec2(p.x, p.y), vec2(-0.062, 1.708), vec2(-0.032, 1.664), 0.0016));
				c = mix(c, skin_color.rgb * vec3(0.72, 0.52, 0.5), scar * front);
			} else if (face_mouth.w > 1.5) {
				vec2 fq = vec2(ax, p.y) * 260.0;
				float dots = step(0.82, fract(sin(dot(floor(fq), vec2(12.9898, 78.233))) * 43758.5453))
					* step(length(fract(fq) - 0.5), 0.3) * inside(ellipse(vec2(ax - 0.045, p.y - 1.672), vec2(0.022, 0.011)));
				c = mix(c, skin_color.rgb * vec3(0.72, 0.55, 0.42), dots * front);
			}
			// a hint of nose shadow
			c *= 1.0 - 0.08 * inside(ellipse(vec2(p.x, p.y - 1.668), vec2(0.006, 0.011))) * front;
		}
	}

#ifdef TOON
	if (scalp.a > 0.5 && p.y > 1.58 && ax < 0.13 && is_arm < 0.5) {   // drawn hairline: forehead, temple, sideburn, over the ear, nape
		float az = degrees(atan(ax, p.z + 0.008));
		float line_y = az < 50.0 ? mix(1.778, 1.752, az / 50.0) : (az < 66.0 ? mix(1.752, 1.728, (az - 50.0) / 16.0) : (az < 74.0 ? mix(1.728, 1.682, (az - 66.0) / 8.0) : (az < 90.0 ? 1.682
			: (az < 98.0 ? mix(1.682, 1.722, (az - 90.0) / 8.0) : (az < 116.0 ? mix(1.722, 1.690, (az - 98.0) / 18.0) : mix(1.690, 1.610, clamp((az - 116.0) / 24.0, 0.0, 1.0)))))));
		float hairy = inside(line_y - p.y) * skin;
		c = mix(c, scalp.rgb * 0.8, hairy);
	}
	// drawn muscle lines on bare arms: the deltoid's edge, under the biceps, along the forearm
	if (is_arm > 0.5 && ax < 0.60 && skin > 0.5 && feminine < 0.5) {
		vec2 m = vec2(ax, atan(p.y - 1.4408, p.z + 0.065) * 0.050);
		float cutl = min(taper(m, vec2(0.236, 0.072), vec2(0.292, 0.018), 0.0008, 0.0026), taper(m, vec2(0.292, 0.018), vec2(0.262, -0.032), 0.0026, 0.0004));
		cutl = min(cutl, min(taper(m, vec2(0.300, -0.020), vec2(0.360, -0.030), 0.0004, 0.0030), taper(m, vec2(0.360, -0.030), vec2(0.425, -0.014), 0.0030, 0.0003)));
		cutl = min(cutl, taper(m, vec2(0.470, 0.030), vec2(0.575, 0.012), 0.0026, 0.0003));
		cutl = min(cutl, taper(m, vec2(0.300, 0.104), vec2(0.400, 0.092), 0.0024, 0.0003));   // between triceps and biceps, outside
		c = mix(c, skin_color.rgb * vec3(0.62, 0.38, 0.32), inside(cutl));
	}
	// ears: one inner contour line and the shell's hollow
	if (ax > 0.076 && p.y > 1.64 && p.y < 1.73 && p.z < 0.03 && is_arm < 0.5) {
		vec2 eq = vec2(p.z + 0.012, p.y - 1.690);
		float shell = max(abs(ellipse(eq, vec2(0.0115, 0.0190))) - 0.0011, -eq.y - 0.012);
		c = mix(c, skin_color.rgb * vec3(0.42, 0.24, 0.20), inside(min(shell, taper(eq, vec2(0.004, -0.004), vec2(-0.004, 0.007), 0.0016, 0.0004))) * skin);
	}
#endif
	if (forehead_mark > 0.5) {   // B4: the Majin "M", two peaks over the brow line
		vec2 mq = vec2(p.x, p.y - 1.758);
		float m = min(min(segment(mq, vec2(-0.02, -0.012), vec2(-0.012, 0.012), 0.0024), segment(mq, vec2(-0.012, 0.012), vec2(0.0, -0.004), 0.0024)),
			min(segment(mq, vec2(0.0, -0.004), vec2(0.012, 0.012), 0.0024), segment(mq, vec2(0.012, 0.012), vec2(0.02, -0.012), 0.0024)));
		c = mix(c, mark_color.rgb, inside(m) * above(p.z, 0.05) * (1.0 - is_arm));
	}
	float drawn_fold = 0.0;
	float plate = above(p.y, 1.0) * (1.0 - is_arm) * plate_gloss * (1.0 - skin);
	// loose clothes: one flat darker tone in the folds (a cel band, not a gradient), a lighter edge on the sleeve
	// hems and along the raised lapel
	if (cloth > 0.0) {
		float cl = (1.0 - skin) * (1.0 - plate) * (1.0 - boot);
		float fold = above(cloth_folds(p, is_arm) * min(1.0, cloth * 1.3), 0.5) * cl;
#ifdef TOON
		drawn_fold = fold;   // cel look: a fold is a piece of real shadow tone
#else
		c *= 1.0 - 0.17 * fold;
#endif
		float hem = is_arm * step(0.1, sleeve_end) * above(ax, sleeve_end - 0.016) * (1.0 - above(ax, sleeve_end - 0.004));
		float dv = ax - (p.y - 1.33) * 0.9;
		float lapel = above(p.y, 1.37) * above(p.z, 0.03) * above(dv, 0.003) * (1.0 - above(dv, 0.012)) * (1.0 - is_arm);
		c *= 1.0 + 0.14 * max(hem, lapel) * cl * min(1.0, cloth * 2.0);
	}
	#ifndef TOON   // no fabric noise in the cel look
	float weave = (fract(sin(dot(floor(UV * 900.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.05;
	c *= 1.0 + weave * (1.0 - skin) * (1.0 - plate);
#endif
	ALBEDO = c;
#ifdef TOON
	cel_skin = skin * (1.0 - skin_metal);
	cel_paint = 1.0 - drawn_fold;
	AO = CEL_AMBIENT;
#endif
	ROUGHNESS = mix(mix(cloth_rough, mix(0.5, 0.3, skin_metal) - (skin_pattern == 3 ? 0.18 : 0.0), skin), plate_rough, plate);
	METALLIC = skin * skin_metal;
	SPECULAR = mix(mix(0.2, 0.35, skin), plate_spec, plate);
#ifdef TOON
	SPECULAR = 0.0;   // cel look: no glossy reflections, only the drawn highlight in light()
	ROUGHNESS = 1.0;
#endif
	BACKLIGHT = c * 0.22 * skin * (1.0 - skin_metal);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
#ifndef TOON
	EMISSION = rim_color.rgb * rim * 0.06;
#else
	EMISSION = eye_color.rgb * glare * 0.9;
	cel_rest = p;
	cel_head = cel_face(p, is_arm, skin, NORMAL, LIGHT_VERTEX, VIEW_MATRIX);
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.30, 0.17, 0.15), cel_head * cel_jaw_line(p));
	if (cel_head < 0.5) LIGHT_VERTEX += NORMAL * 0.012;   // no shadow-map speckle on the shape itself
#endif
}
