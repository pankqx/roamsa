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
	} else if (slot == 2) {
		paint *= tint_2;
	} else if (slot == 3) {
		paint *= tint_3;
	}
	float ao = COLOR.a;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_shape = smoothstep(0.55, 1.0, 1.0 - facing);
	float occlusion = mix(0.5, 1.0, ao);
	ALBEDO = paint * mix(0.82, 1.0, ao);
	// People stay readable at night: a small lift that scenery does not get.
	EMISSION = ALBEDO * (toy_ambient(n_ws.y, night) * occlusion + 0.10 * night) + sky_horizon * rim_shape * 0.14 * occlusion;
	EMISSION += paint * vec3(0.9, 0.25, 0.12) * skin_glow * (1.0 - facing) * 0.10;
	ROUGHNESS = 1.0 - shine_in;
}

void light() {
	float lit = toy_ramp(dot(NORMAL, LIGHT)) * clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		lit = mix(lit, stamp(lit, FRAGCOORD.xy * seen_from * 0.0011, seen_from), 0.5);
	}
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float shine = 1.0 - ROUGHNESS;
	if (shine > 0.02) {
		vec3 h = normalize(VIEW + LIGHT);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), mix(16.0, 80.0, shine)) * shine * ATTENUATION * LIGHT_COLOR * 0.22;
	}
}
