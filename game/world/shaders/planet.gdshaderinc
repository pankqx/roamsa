// The living planet.
// Gameplay is flat. This wraps the picture onto a sphere that touches the ground at planet_origin.
// Every shader drawn in the world must include this and use `render_mode world_vertex_coords`.

global uniform vec3 planet_origin;
global uniform float planet_radius;
global uniform vec3 sun_direction;
global uniform vec3 sky_top;
global uniform vec3 sky_horizon;
global uniform float wetness;
global uniform float wind;

vec3 planet_wrap(vec3 world, inout vec3 normal, out vec3 up) {
	vec2 flat_offset = world.xz - planet_origin.xz;
	float dist = length(flat_offset);
	vec3 dir = dist > 0.001 ? vec3(flat_offset.x, 0.0, flat_offset.y) / dist : vec3(1.0, 0.0, 0.0);
	float angle = min(dist / planet_radius, PI);
	float s = sin(angle);
	float c = cos(angle);
	up = dir * s + vec3(0.0, c, 0.0);
	vec3 forward = dir * c - vec3(0.0, s, 0.0);
	float along = dot(normal, dir);
	normal = (normal - dir * along - vec3(0.0, normal.y, 0.0)) + forward * along + up * normal.y;
	// On the far side of the tiny planet everything meets in one point, so flatten it there.
	float height = planet_radius + world.y * (1.0 - smoothstep(2.0, 2.7, angle));
	return vec3(planet_origin.x, -planet_radius, planet_origin.z) + up * height;
}

// 0 by day, 1 at night. The tiny planet of the menu has daylight all round.
float night_amount(vec3 up) {
	return (1.0 - smoothstep(-0.10, 0.16, dot(up, sun_direction))) * smoothstep(90.0, 300.0, planet_radius);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Soft toy-like shading: a wide ramp instead of a hard lambert edge.
float toy_ramp(float n_dot_l) {
	return smoothstep(-0.12, 0.62, n_dot_l);
}

// glTF stores vertex colours in linear light. The Compatibility renderer linearises them a second time,
// so put them back. OUTPUT_IS_SRGB is only true in that renderer.
vec3 vertex_paint(vec3 color, bool output_is_srgb) {
	if (!output_is_srgb) {
		return color;
	}
	return mix(color * 12.92, 1.055 * pow(max(color, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), color));
}

// Light in the shade: sky from above, warm bounce from below. Generous on purpose, this world has no black shadows.
vec3 toy_ambient(float normal_y, float night) {
	float level = dot(sky_horizon, vec3(0.30, 0.42, 0.28));
	vec3 sky = mix(mix(sky_horizon, sky_top, 0.22), vec3(level), 0.60);
	vec3 bounce = vec3(1.02, 0.82, 0.86) * level * 0.76;
	vec3 ambient = mix(bounce, sky, normal_y * 0.5 + 0.5) * vec3(0.84, 0.75, 0.97);
	// When the sky burns orange the shade turns violet, as a painter would lay it.
	float burning = clamp((sky_horizon.r - sky_horizon.b) * 1.5, 0.0, 1.0);
	ambient *= mix(vec3(1.0), vec3(0.92, 0.84, 1.42), burning);
	return ambient + vec3(0.080, 0.078, 0.18) * night;
}
