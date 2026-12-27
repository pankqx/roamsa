shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled;
// People. UV.x picks a tint slot (0 painted, 1 primary, 2 secondary, 3 trim). UV.y is shine.
// UV2 is centimetres around and along the garment, so cloth can carry a real print.
#include "res://world/shaders/planet.gdshaderinc"
#include "res://world/shaders/print.gdshaderinc"

uniform vec3 tint_1 : source_color = vec3(1.0);
uniform vec3 tint_2 : source_color = vec3(1.0);
uniform vec3 tint_3 : source_color = vec3(1.0);
uniform float skin_glow = 0.0;
uniform float fade = 1.0;
// 0 plain, 1 buti (small flowers), 2 stripes, 3 ikat, 4 checks, 5 leheriya (diagonal waves)
uniform int print_id = 0;
uniform bool is_hair = false;

varying flat int slot;
varying float shine_in;
varying float night;
varying vec2 cloth;
varying float seen_from;

void vertex() {
	slot = int(UV.x + 0.5);
	shine_in = UV.y;
	cloth = UV2;
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(VERTEX, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

float cloth_print(vec2 p) {
	float w = (fwidth(p.x) + fwidth(p.y)) * 0.7;
	float close = 1.0 - smoothstep(1.2, 5.0, w);
	float ink = 0.0;
	vec2 id;
	if (print_id == 1) {
		vec2 c = half_drop(p / 6.5, id);
		float e = w / 6.5;
		ink = 1.0 - smoothstep(-e, e, flower(c, 0.27, 4.0));
		ink -= 1.0 - smoothstep(-e, e, length(c) - 0.065);
	} else if (print_id == 2) {
		float v = abs(fract(p.y / 7.5) - 0.5);
		ink = 1.0 - smoothstep(0.16, 0.16 + w / 7.5, v);
	} else if (print_id == 3) {
		// Ikat: stacked diamonds whose edges bleed, because the thread was dyed before weaving.
		vec2 q = p / vec2(11.0, 13.0);
		float bleed = (value_noise(vec2(floor(p.x * 1.6), p.y * 0.5)) - 0.5) * 0.14;
		float d = abs(fract(q.x) - 0.5) + abs(fract(q.y) - 0.5) + bleed;
		ink = smoothstep(0.20, 0.24, d) - smoothstep(0.34, 0.38, d) + 1.0 - smoothstep(0.08, 0.12, d);
	} else if (print_id == 4) {
		vec2 v = abs(fract(p / 9.0) - 0.5);
		vec2 bars = 1.0 - smoothstep(vec2(0.13), vec2(0.13 + w / 9.0), v);
		ink = bars.x * 0.5 + bars.y * 0.5;
	} else {
		float v = abs(fract((p.y + p.x * 0.55 + sin(p.x * 0.42) * 1.1) / 6.0) - 0.5);
		ink = 1.0 - smoothstep(0.13, 0.13 + w / 6.0, v);
	}
	return clamp(ink, 0.0, 1.0) * mix(0.35, 1.0, close);
}

void fragment() {
	if (fade < 0.99 && hash12(FRAGCOORD.xy) > fade) {
		discard;
	}
	seen_from = length(VERTEX);
	vec3 shade = vertex_paint(COLOR.rgb, OUTPUT_IS_SRGB);
	vec3 paint = shade;
	if (slot == 1) {
		vec3 dye = tint_1;
		if (print_id > 0) {
			dye = mix(tint_1, tint_3, cloth_print(cloth));
		}
		paint *= dye;
		if (is_hair) {
			// Strands are drawn in two flat tones that follow the lock.
			float strand = value_noise(vec2(cloth.x * 1.15, cloth.y * 0.05)) * 0.7 + value_noise(vec2(cloth.x * 2.9 + 4.0, cloth.y * 0.09)) * 0.3;
			float sharp = fwidth(strand) + 0.01;
			paint = mix(paint * vec3(0.42, 0.38, 0.56), paint, smoothstep(0.40 - sharp, 0.40 + sharp, strand));
			paint = mix(paint, paint * 1.55 + vec3(0.018, 0.010, 0.008), smoothstep(0.66 - sharp, 0.66 + sharp, strand) * 0.8);
		}
	} else if (slot == 2) {
		paint *= tint_2;
	} else if (slot == 3) {
		paint *= tint_3;
	}
	float ao = COLOR.a;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float occlusion = mix(0.62, 1.0, ao);
	ALBEDO = paint * mix(0.86, 1.0, ao);
	// Shade is violet, with one darker wash on the side that faces away from the sun.
	float away = dot(n_ws, normalize(sun_direction)) + (value_noise(cloth * 0.16) - 0.5) * 0.16;
	vec3 shade_wash = mix(vec3(0.78, 0.60, 0.86), vec3(1.06, 0.90, 1.10), smoothstep(-0.42, -0.36, away));
	shade_wash = mix(shade_wash, vec3(1.02, 1.00, 1.08), night * 0.6);
	// A clean band of light along the edge.
	float rim_shape = smoothstep(0.60, 0.66, 1.0 - facing) * smoothstep(-0.25, 0.25, n_ws.y + 0.35);
	// People stay readable at night: a small lift that scenery does not get.
	EMISSION = ALBEDO * (toy_ambient(n_ws.y, night) * shade_wash * occlusion + 0.10 * night) + sky_horizon * (0.35 + paint) * rim_shape * 0.16;
	EMISSION += paint * vec3(0.9, 0.22, 0.10) * skin_glow * (1.0 - facing) * 0.08;
	ROUGHNESS = 1.0 - shine_in;
}

void light() {
	float lit = toy_ramp(dot(NORMAL, LIGHT)) * clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float n = dot(NORMAL, LIGHT) + (value_noise(cloth * 0.16) - 0.5) * 0.12;
		lit = (0.74 * smoothstep(0.10, 0.15, n) + 0.34 * smoothstep(0.66, 0.71, n)) * smoothstep(0.35, 0.60, ATTENUATION);
	}
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float shine = 1.0 - ROUGHNESS;
	if (shine > 0.02) {
		vec3 h = normalize(VIEW + LIGHT);
		float glint = pow(max(dot(NORMAL, h), 0.0), mix(14.0, 60.0, shine));
		if (is_hair) {
			// Streaks in the hair's own colour, broken up strand by strand.
			glint *= 0.45 + 0.55 * step(0.45, value_noise(vec2(cloth.x * 3.4, cloth.y * 0.05)));
		}
		vec3 gloss = is_hair ? ALBEDO * 3.2 + vec3(0.035, 0.022, 0.040) : vec3(1.0);
		SPECULAR_LIGHT += smoothstep(0.42, 0.50, glint) * shine * clamp(ATTENUATION, 0.0, 1.0) * LIGHT_COLOR * gloss * (is_hair ? 0.42 : 0.16);
	}
}
