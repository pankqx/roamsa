shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A dome that follows the camera. Cheaper than a Sky resource when colours change all day.
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

uniform vec3 sun_tint = vec3(1.0, 0.8, 0.5);
uniform float cloud_cover = 0.4;
uniform vec3 cloud_light = vec3(1.0);
uniform vec3 cloud_shade = vec3(0.6, 0.65, 0.8);
uniform float stars = 0.0;
uniform float space = 0.0;
uniform vec3 moon_direction = vec3(-0.35, 0.6, -0.55);

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

// Polar position around a direction in the sky: x is distance, y is angle.
vec2 around(vec3 d, vec3 centre) {
	vec3 side = normalize(cross(centre, vec3(0.0, 1.0, 0.02)));
	vec2 p = vec2(dot(d, side), dot(d, cross(side, centre)));
	return vec2(length(p), atan(p.y, p.x));
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 sun = normalize(sun_direction);
	vec3 color = mix(sky_horizon, sky_top, pow(smoothstep(-0.02, 0.75, d.y), 0.62));
	float toward_sun = max(dot(d, sun), 0.0);
	float day = smoothstep(-0.18, 0.05, sun_direction.y);
	color += sun_tint * (pow(toward_sun, 6.0) * 0.20 + pow(toward_sun, 40.0) * 0.20) * day * (1.0 - space);

	vec3 void_color = mix(vec3(0.030, 0.018, 0.110), vec3(0.085, 0.030, 0.190), smoothstep(-0.8, 0.8, d.y + 0.5 * sin(d.x * 2.0)));
	void_color += vec3(0.16, 0.04, 0.20) * pow(value_noise(d.xy * 2.2 + d.z) * value_noise(d.zy * 3.1 + 4.0), 2.0);
	color = mix(color, void_color, space);

	// Stars are stitched: little four-pointed crosses.
	vec3 cell = floor(d * 46.0);
	float star = hash12(cell.xy + cell.z * 37.0);
	vec3 local = abs(fract(d * 46.0) - 0.5);
	float cross_shape = min(length(local.xy * vec2(1.0, 4.0)), length(local.xy * vec2(4.0, 1.0)));
	cross_shape = min(cross_shape, min(length(local.yz * vec2(1.0, 4.0)), length(local.yz * vec2(4.0, 1.0))) + 0.05);
	float twinkle = 0.65 + 0.35 * sin(TIME * 1.6 + star * 80.0);
	color += vec3(1.0, 0.88, 0.62) * step(0.970, star) * smoothstep(0.22, 0.12, cross_shape) * twinkle * max(stars * smoothstep(-0.05, 0.3, d.y), space);

	// The moon wears a ring of dots.
	vec2 m = around(d, normalize(moon_direction));
	if (dot(d, normalize(moon_direction)) > 0.9 && stars > 0.01) {
		float e = fwidth(m.x) * 1.3;
		float disc = 1.0 - smoothstep(-e, e, m.x - 0.052);
		float bite = 1.0 - smoothstep(-e, e, abs(m.x - 0.040) - 0.0015);
		float beads = 1.0 - smoothstep(-e, e, length(vec2(m.x - 0.072, (fract(m.y * 14.0 / TAU) - 0.5) * 0.032)) - 0.0045);
		color = mix(color, vec3(1.0, 0.95, 0.80) * mix(1.0, 0.82, bite), disc * stars);
		color = mix(color, vec3(1.0, 0.82, 0.50), beads * stars * 0.9);
	}

	// The sun is a rangoli that turns once every few minutes.
	vec2 s = around(d, sun);
	if (toward_sun > 0.9 && s.x < 0.16 && space < 0.5) {
		float a = s.y + TIME * 0.03;
		float e = fwidth(s.x) * 1.3;
		vec3 deep = mix(sun_tint, vec3(1.0, 0.36, 0.18), 0.62);
		vec3 pattern = mix(sun_tint, vec3(1.0, 0.92, 0.66), 0.62);
		pattern = mix(pattern, deep, smoothstep(-e, e, s.x - (0.098 + 0.014 * abs(cos(a * 8.0)))));
		float beads = 1.0 - smoothstep(-e, e, length(vec2(s.x - 0.080, (fract(a * 16.0 / TAU) - 0.5) * 0.031)) - 0.0052);
		float hoop = 1.0 - smoothstep(-e, e, abs(s.x - 0.061) - 0.0018);
		pattern = mix(pattern, deep, max(beads, hoop));
		pattern = mix(pattern, vec3(1.0, 0.985, 0.90), 1.0 - smoothstep(-e, e, s.x - 0.054));
		float shape = 1.0 - smoothstep(-e, e, s.x - (0.126 + 0.012 * cos(a * 16.0)));
		color = mix(color, pattern, shape * day * mix(1.0, 0.25, smoothstep(0.7, 1.0, cloud_cover)));
	}

	// Painted clouds: long brush strokes low down, heaped shapes in three flat tones above.
	if (d.y > -0.02 && space < 0.99) {
		float around_sky = atan(d.x, d.z);
		vec2 stroke = vec2(around_sky * 2.6 + TIME * 0.0016, d.y * 15.0);
		stroke.y += value_noise(stroke * vec2(1.4, 0.35)) * 1.3;
		float streak = value_noise(stroke) * 0.65 + value_noise(stroke * vec2(2.7, 1.9) + 3.0) * 0.35;
		float low = smoothstep(0.42, 0.10, d.y) * smoothstep(-0.02, 0.04, d.y);
		float cut = mix(0.60, 0.40, cloud_cover);
		vec3 warm = mix(sky_horizon, sun_tint, 0.30);
		color = mix(color, mix(color, cloud_shade, 0.55), smoothstep(cut, cut + 0.035, streak) * low);
		color = mix(color, mix(warm, cloud_light, 0.5), smoothstep(cut + 0.10, cut + 0.135, streak) * low * 0.85);

		vec2 p = d.xz / (d.y + 0.22) * 1.05 + vec2(TIME * 0.006, TIME * 0.0024);
		float n = value_noise(p) * 0.58 + value_noise(p * 2.3 + 5.3) * 0.28 + value_noise(p * vec2(5.5, 4.6) + 1.7) * 0.14;
		float inside = n - mix(0.66, 0.34, cloud_cover);
		float w = fwidth(n) + 0.004;
		float high = smoothstep(0.10, 0.26, d.y);
		// Tones shift towards the sun, so every heap has a lit side.
		vec2 to_sun = normalize(sun.xz + vec2(0.001)) * 0.16;
		float ahead = value_noise(p + to_sun) * 0.58 + value_noise((p + to_sun) * 2.3 + 5.3) * 0.28 + value_noise((p + to_sun) * vec2(5.5, 4.6) + 1.7) * 0.14;
		float side_light = (n - ahead) * 5.0 + inside * 1.4;
		vec3 cloud = mix(cloud_shade, mix(cloud_shade, cloud_light, 0.55), smoothstep(-w * 4.0, w * 4.0, side_light + 0.10));
		cloud = mix(cloud, cloud_light, smoothstep(-w * 4.0, w * 4.0, side_light - 0.16));
		color = mix(color, cloud, smoothstep(-w, w, inside) * high);
	}
	ALBEDO = color;
}
