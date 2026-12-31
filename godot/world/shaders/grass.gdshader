// Grass blades: dark roots to sunlit tips, per-clump colour variation (INSTANCE_CUSTOM), the world wind (WorldWind
// globals) bending them with gusts that travel across the field, light passing through blades (backlight), and blades that shrink to nothing near the
// streaming radius so chunks never pop.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, world_vertex_coords;
#include "res://world/shaders/snow_paint.gdshaderinc"

uniform vec4 root_color : source_color = vec4(0.18, 0.32, 0.09, 1.0);
uniform vec4 tip_color : source_color = vec4(0.62, 0.80, 0.32, 1.0);
uniform vec4 dry_color : source_color = vec4(0.62, 0.62, 0.30, 1.0);
uniform vec4 forest_color : source_color = vec4(0.16, 0.30, 0.10, 1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform bool painted = false;        // the ground's own three paints (WorldTerrain.ramp), blades melt into it
uniform mat3 ramp = mat3(0.2);
uniform float wind_strength = 0.16;   // how far a blade tip leans in a strength-1 wind (metres, roughly)
global uniform vec4 wind_field;   // WorldWind: xy direction (world x, z), z strength, w gustiness
global uniform float wind_time;
uniform float fade_end = 80.0;

varying float var_dry;
varying float var_forest;

void vertex() {
	// world_vertex_coords: VERTEX is already in world space, so the wind can push along its world direction whatever
	// the clump's random rotation. Blades bend more towards the tip (UV.y squared); gust bands roll across the field
	// along the wind, and each clump flutters on its own phase (INSTANCE_CUSTOM.r).
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	vec2 wd = wind_field.xy;
	float ws = wind_field.z;
	float band = sin(dot(origin.xz, wd) * 0.09 - wind_time * 1.7) * 0.5 + 0.5;
	float swell = 0.55 + wind_field.w * (band * 0.9 - 0.25);
	float phase = INSTANCE_CUSTOM.r * 30.0;
	float flutter = sin(wind_time * (3.2 + ws * 1.6) + phase) * (0.35 + 0.25 * ws);
	float side = sin(wind_time * 2.3 + phase * 1.7) * 0.25;
	vec3 push = vec3(wd.x, 0.0, wd.y) * (swell + flutter * 0.45) + vec3(-wd.y, 0.0, wd.x) * side * 0.5;
	vec3 bend = push * ws * wind_strength * 2.2 * h * h;
	VERTEX += bend;
	VERTEX.y -= dot(bend, bend) * 1.5;   // a bent blade gets shorter, not longer
	float d = distance(origin, (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float keep = 1.0 - smoothstep(fade_end * 0.65, fade_end, d);
	VERTEX.y = origin.y + (VERTEX.y - origin.y) * keep;
	var_dry = INSTANCE_CUSTOM.b;
	var_forest = INSTANCE_CUSTOM.g;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	vec3 tip = mix(tip_color.rgb, dry_color.rgb, smoothstep(0.75, 1.0, var_dry) * 0.6);
	tip = mix(tip, forest_color.rgb, var_forest * 0.7);
	vec3 col = mix(root_color.rgb, tip, pow(UV.y, 0.8)) * tint.rgb;
	if (painted) {
		vec3 t = mix(ramp[1], ramp[2], smoothstep(0.25, 0.55, var_dry) * 0.55 + 0.05);
		t = mix(t, ramp[2] * vec3(1.18, 1.06, 0.72), smoothstep(0.86, 0.90, var_dry) * 0.6);   // a few sunlit tufts
		col = mix(mix(ramp[0], ramp[1], 0.5), t, smoothstep(0.15, 0.60, UV.y)) * mix(1.0, 0.66, var_forest);
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	BACKLIGHT = col * 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;   // light a blade as the ground it stands on
	AO = painted ? mix(0.75, 1.0, UV.y) : mix(0.35, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.6;
}

void light() {
	float k = painted ? paint_light(max(dot(NORMAL, LIGHT), 0.0)) + 0.02 : max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += (k + 0.10 * max(dot(-LIGHT, VIEW), 0.0)) * ATTENUATION * LIGHT_COLOR / PI;
}
