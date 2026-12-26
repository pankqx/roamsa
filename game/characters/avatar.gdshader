shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled;
// People. UV.x picks a tint slot (0 painted, 1 primary, 2 secondary, 3 trim). UV.y is shine.
#include "res://world/shaders/planet.gdshaderinc"

uniform vec3 tint_1 : source_color = vec3(1.0);
uniform vec3 tint_2 : source_color = vec3(1.0);
uniform vec3 tint_3 : source_color = vec3(1.0);
uniform float skin_glow = 0.0;
uniform float fade = 1.0;

varying flat int slot;
varying float shine_in;
varying float night;

void vertex() {
	slot = int(UV.x + 0.5);
	shine_in = UV.y;
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(VERTEX, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

void fragment() {
	if (fade < 0.99 && hash12(FRAGCOORD.xy) > fade) {
		discard;
	}
	vec3 paint = vertex_paint(COLOR.rgb, OUTPUT_IS_SRGB);
	if (slot == 1) { paint *= tint_1; }
	else if (slot == 2) { paint *= tint_2; }
	else if (slot == 3) { paint *= tint_3; }
	float ao = COLOR.a;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_shape = smoothstep(0.55, 1.0, 1.0 - facing);
	float occlusion = mix(0.5, 1.0, ao);
	ALBEDO = paint * mix(0.82, 1.0, ao);
	// People stay readable at night: a small lift that scenery does not get.
	EMISSION = ALBEDO * (toy_ambient(n_ws.y, night) * occlusion + 0.10 * night) + sky_horizon * rim_shape * 0.20 * occlusion;
	EMISSION += paint * vec3(0.9, 0.25, 0.12) * skin_glow * (1.0 - facing) * 0.10;
	ROUGHNESS = 1.0 - shine_in;
}

void light() {
	float lit = toy_ramp(dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float shine = 1.0 - ROUGHNESS;
	if (shine > 0.02) {
		vec3 h = normalize(VIEW + LIGHT);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), mix(16.0, 80.0, shine)) * shine * ATTENUATION * LIGHT_COLOR * 0.22;
	}
}
