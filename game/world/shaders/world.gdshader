shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled;
// The one material for the whole city. See docs/ART_BIBLE.md for the paint kinds.
#include "planet.gdshaderinc"

uniform float window_life = 0.55;

varying flat int kind;
varying flat float param;
varying float night;
varying vec3 flat_pos;
varying vec3 flat_normal;

void vertex() {
	kind = int(UV.x + 0.5);
	param = UV.y;
	vec3 p = VERTEX;
	flat_normal = NORMAL;
	if (kind == 5) {
		float t = TIME * (0.9 + wind * 0.5);
		p.x += (sin(t + p.x * 0.35 + p.z * 0.2) + 0.4 * sin(t * 2.3 + p.z)) * 0.07 * param * wind;
		p.z += cos(t * 0.8 + p.x * 0.25 + p.z * 0.3) * 0.06 * param * wind;
	} else if (kind == 6) {
		float t = TIME * (2.2 + wind);
		p += NORMAL * sin(t + p.x * 2.6 + p.y * 1.7 + p.z * 2.1) * 0.07 * param * wind;
	}
	flat_pos = p;
	if (kind == 8) {
		// Painted markings sit a hair above the road. Lift them with distance so they never flicker.
		// Measured from the planet origin, not the camera, so the shadow pass agrees with the picture.
		p.y += min(distance(p.xz, planet_origin.xz) * 0.0012, 0.12);
	}
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(p, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

vec3 sky_reflection(vec3 view_ws, vec3 n_ws) {
	vec3 r = reflect(view_ws, n_ws);
	float h = clamp(r.y, 0.0, 1.0);
	vec3 sky = mix(sky_horizon, sky_top, pow(h, 0.6));
	float cloud = smoothstep(0.55, 0.75, value_noise(r.xz / max(r.y + 0.35, 0.2) * 2.2));
	return mix(sky, sky_horizon * 1.15, cloud * 0.6);
}

void fragment() {
	vec3 paint = vertex_paint(COLOR.rgb, OUTPUT_IS_SRGB);
	float ao = COLOR.a;
	vec3 view_ws = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float gloss = 0.0;
	vec3 glow = vec3(0.0);

	// Hand-painted unevenness so large surfaces are never one flat tone.
	vec2 wp = abs(flat_normal.y) > 0.6 ? flat_pos.xz : vec2(flat_pos.x + flat_pos.z, flat_pos.y);
	float mottled = value_noise(wp * 0.45) * 0.65 + value_noise(wp * 1.9) * 0.35;
	paint *= mix(0.93, 1.06, mottled);

	if (kind == 1) {
		gloss = 1.0;
		paint = mix(paint, sky_reflection(view_ws, n_ws), 0.10 + fresnel * 0.45);
	} else if (kind == 2) {
		float clock = floor(TIME / 47.0 + param * 13.0);
		float lit = step(1.0 - window_life, hash12(vec2(param * 91.7, clock)));
		vec3 warm = mix(vec3(1.0, 0.62, 0.24), vec3(1.0, 0.86, 0.55), hash12(vec2(param * 37.0, 3.0)));
		vec3 glass = mix(paint * 0.55, sky_reflection(view_ws, n_ws), 0.42 + fresnel * 0.5);
		float streak = smoothstep(0.46, 0.5, fract((wp.x + wp.y) * 0.31 + param)) * smoothstep(0.66, 0.62, fract((wp.x + wp.y) * 0.31 + param));
		paint = glass + streak * 0.10 * (1.0 - night);
		glow = warm * lit * night * 1.25;
		paint *= 1.0 - 0.6 * night;
		gloss = 0.8;
	} else if (kind == 3) {
		glow = paint * mix(0.10, 2.3, night);
	} else if (kind == 4) {
		glow = paint * mix(0.42, 2.0, night);
	} else if (kind == 5) {
		// Dabs of light and dark read as clumps of leaves.
		vec2 leaf_uv = flat_pos.xz * 1.7 + flat_pos.y * vec2(1.3, 1.9);
		float dabs = smoothstep(0.42, 0.62, value_noise(leaf_uv * 1.6));
		float detail = 1.0 - smoothstep(0.1, 0.6, fwidth(leaf_uv.x));
		paint *= mix(vec3(1.0), mix(vec3(0.80, 0.86, 0.92), vec3(1.14, 1.10, 0.92), dabs), 0.7 * detail);
		paint = mix(paint, paint * vec3(1.14, 1.06, 0.72), value_noise(flat_pos.xz * 0.12) * 0.35);
	} else if (kind == 7) {
		float grain = value_noise(flat_pos.xz * 9.0);
		paint *= mix(0.95, 1.05, grain);
		float puddle = smoothstep(0.52, 0.64, value_noise(flat_pos.xz * 0.33) + 0.18 * wetness);
		float wet = wetness * mix(0.55, 1.0, puddle);
		paint = mix(paint, paint * 0.55, wet);
		paint = mix(paint, sky_reflection(view_ws, n_ws), wet * (0.10 + puddle * 0.32 + fresnel * 0.4));
		gloss = wet;
	}

	if (kind == 9) {
		// Paving stones with a soft joint that fades out before it can shimmer.
		vec2 t = flat_pos.xz / 1.3;
		float w = max(fwidth(t.x), fwidth(t.y)); // before the row shift, which would break the derivative
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 edge = abs(fract(t) - 0.5);
		float joint = smoothstep(0.47 - w, 0.49, max(edge.x, edge.y)) * (1.0 - smoothstep(0.08, 0.35, w));
		paint *= mix(0.93, 1.05, hash12(floor(t))) * (1.0 - 0.20 * joint);
		paint = mix(paint, paint * 0.72, wetness * 0.8);
		paint = mix(paint, sky_reflection(view_ws, n_ws), wetness * (0.06 + fresnel * 0.35));
		gloss = wetness * 0.6;
	} else if (kind == 10) {
		float patches = value_noise(flat_pos.xz * 0.16);
		float blades = value_noise(flat_pos.xz * vec2(9.0, 4.0)) * (1.0 - smoothstep(0.05, 0.5, fwidth(flat_pos.x) * 4.0));
		paint *= mix(vec3(0.86, 0.92, 0.80), vec3(1.12, 1.06, 0.92), patches);
		paint *= 1.0 + (blades - 0.5) * 0.20;
	} else if (kind == 11) {
		float ripple = sin(flat_pos.z * 5.0 + value_noise(flat_pos.xz * 0.8) * 6.0) * (1.0 - smoothstep(0.05, 0.5, fwidth(flat_pos.z) * 3.0));
		paint *= 1.0 + ripple * 0.035;
		paint = mix(paint * 0.74, paint, smoothstep(-1.0, -0.35, flat_pos.y));
	}

	float occlusion = mix(0.42, 1.0, ao);
	vec3 ambient = toy_ambient(n_ws.y, night);
	vec3 rim = sky_horizon * fresnel * 0.16 * occlusion;

	ALBEDO = paint * mix(0.74, 1.0, ao);
	EMISSION = ALBEDO * ambient * occlusion + rim * paint + glow;
	ROUGHNESS = 1.0 - gloss * 0.8;
	METALLIC = 0.0;
	SPECULAR = gloss;
}

void light() {
	float n_dot_l = dot(NORMAL, LIGHT);
	float lit = toy_ramp(n_dot_l) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float shine = 1.0 - ROUGHNESS;
	if (shine > 0.05) {
		vec3 h = normalize(VIEW + LIGHT);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 90.0) * shine * ATTENUATION * LIGHT_COLOR * 0.35;
	}
}
