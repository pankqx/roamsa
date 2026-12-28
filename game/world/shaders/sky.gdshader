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
	// As far away as can be drawn, so that everything in front hides it before it costs anything.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = -POSITION.w * 0.999999;
	#else
	POSITION.z = POSITION.w * 0.0000001;
	#endif
}

// Polar position around a direction in the sky: x is distance, y is angle.
vec2 around(vec3 d, vec3 centre) {
	vec3 side = normalize(cross(centre, vec3(0.0, 1.0, 0.02)));
	vec2 p = vec2(dot(d, side), dot(d, cross(side, centre)));
	return vec2(length(p), atan(p.y, p.x));
}

// Long dry-brush strokes across the upper sky, in two flat tones. They all run the same way, like a painted backdrop.
vec3 strokes(vec3 color, vec3 d, vec3 sun, float pixel) {
	vec2 p = d.xz / (d.y + 0.34);
	p = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	p.y += sin(p.x * 0.9 + 0.6) * 0.16;
	vec2 q = vec2(p.x * 0.75 + TIME * 0.0022, p.y * 6.2);
	float body = value_noise(q) * 0.60 + value_noise(q * vec2(2.2, 2.4) + 7.0) * 0.28 + value_noise(q * vec2(1.1, 7.0) + 2.0) * 0.12;
	float w = pixel * 7.0 / (d.y + 0.34) + 0.006;
	float cut = mix(0.70, 0.44, cloud_cover);
	float show = smoothstep(0.05, 0.22, d.y);
	float glow_side = smoothstep(-0.4, 0.9, dot(d, sun));
	vec3 under = mix(cloud_shade, mix(sky_top, sky_horizon, 0.45), 0.40);
	vec3 over = mix(mix(sky_horizon, cloud_light, 0.62), cloud_light, glow_side);
	color = mix(color, under, smoothstep(cut - 0.11 - w, cut - 0.11 + w, body) * show * 0.55);
	return mix(color, over, smoothstep(cut - w, cut + w, body) * show * 0.88);
}

// A bank of heaped clouds standing on the horizon. Every heap is a pile of round puffs,
// and each puff has a lit side, a middle tone and a shaded foot.
// Works from the front puff to the back one and stops as soon as nothing behind can show.
// Returns colour (already multiplied by cover) and cover.
vec4 heap(vec3 d, float count, float floor_y, float seed, vec3 sun, float pixel) {
	float unit = TAU / count;
	float y = (d.y - floor_y) / unit;
	if (y < -0.4 || y > 3.4) {
		return vec4(0.0);
	}
	float turn = atan(d.x, d.z) / TAU + 0.5 + TIME * 0.00012;
	float x = turn * count;
	float column = floor(x);
	float sizes[3];
	float tallest = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = mod(column + float(i - 1), count) / count * TAU;
		float crowd = value_noise(vec2(sin(a), cos(a)) * 2.6 + seed);
		sizes[i] = smoothstep(mix(0.52, 0.10, cloud_cover), mix(0.80, 0.50, cloud_cover), crowd);
		tallest = max(tallest, sizes[i]);
	}
	if (tallest < 0.01 || y > 0.6 + 2.8 * tallest) {
		return vec4(0.0);
	}
	// Which way the light comes from, in the plane of the sky.
	float sun_turn = atan(sun.x, sun.z) / TAU + 0.5;
	float across = fract(sun_turn - turn + 0.5) - 0.5;
	vec2 light = normalize(vec2(clamp(across * 9.0, -1.0, 1.0), 0.35 + clamp(sun.y, 0.0, 1.0)));
	float w = pixel / unit * 1.2 + 0.004;
	vec4 result = vec4(0.0);
	for (int row = 0; row < 4; row++) {
		for (int i = 2; i >= 0; i--) {
			float size = sizes[i];
			if (size < 0.01 || result.a > 0.995) {
				continue;
			}
			float cell = column + float(i - 1);
			float id = mod(cell, count);
			float r1 = hash12(vec2(id, float(row) * 7.0 + seed));
			float r2 = hash12(vec2(id + 31.0, float(row) * 3.0 + seed));
			float radius = mix(0.74, 1.19, r1 * r1) * mix(0.42, 1.0, size) * (1.0 - 0.10 * float(row));
			vec2 centre = vec2(cell + 0.25 + 0.5 * r2, (-0.05 + float(row) * 0.58 * (0.55 + 0.75 * r2)) * size);
			vec2 local = (vec2(x, y) - centre) / radius;
			float middle = length(local);
			if (middle > 1.12) {
				continue;
			}
			// The outline is not a perfect circle: a hand drew it.
			float rim = middle + 0.045 * sin(atan(local.y, local.x) * 5.0 + r1 * 20.0);
			float edge = 1.0 - smoothstep(1.0 - w / radius, 1.0 + w / radius, rim);
			float k = w * 1.4 / radius;
			vec3 tone = mix(cloud_shade, mix(cloud_shade, cloud_light, 0.62), 1.0 - smoothstep(-k, k, length(local - light * 0.42) - 0.98 - 0.10 * float(row)));
			tone = mix(tone, cloud_light, 1.0 - smoothstep(-k, k, length(local - light * 0.62) - 0.80 - 0.06 * float(row)));
			result += vec4(tone, 1.0) * edge * (1.0 - result.a);
		}
	}
	// Flat feet, fading into the haze.
	float foot = sin(x * 2.1 + seed) * 0.05;
	return result * smoothstep(foot - 0.02 - w, foot + 0.10 + w, y);
}

vec3 night_sky(vec3 color, vec3 d, float pixel) {
	// Stars are stitched: little four-pointed crosses.
	vec3 cell = floor(d * 46.0);
	float star = hash12(cell.xy + cell.z * 37.0);
	if (star > 0.970) {
		vec3 local = abs(fract(d * 46.0) - 0.5);
		float cross_shape = min(length(local.xy * vec2(1.0, 4.0)), length(local.xy * vec2(4.0, 1.0)));
		cross_shape = min(cross_shape, min(length(local.yz * vec2(1.0, 4.0)), length(local.yz * vec2(4.0, 1.0))) + 0.05);
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.6 + star * 80.0);
		color += vec3(1.0, 0.88, 0.62) * smoothstep(0.22, 0.12, cross_shape) * twinkle * stars * smoothstep(-0.05, 0.3, d.y);
	}
	// The moon wears a ring of dots.
	if (dot(d, normalize(moon_direction)) > 0.9) {
		vec2 m = around(d, normalize(moon_direction));
		float e = pixel * 1.5;
		float disc = 1.0 - smoothstep(-e, e, m.x - 0.052);
		float bite = 1.0 - smoothstep(-e, e, abs(m.x - 0.040) - 0.0015);
		float beads = 1.0 - smoothstep(-e, e, length(vec2(m.x - 0.072, (fract(m.y * 14.0 / TAU) - 0.5) * 0.032)) - 0.0045);
		color = mix(color, vec3(1.0, 0.95, 0.80) * mix(1.0, 0.82, bite), disc * stars);
		color = mix(color, vec3(1.0, 0.82, 0.50), beads * stars * 0.9);
	}
	return color;
}

// The sun is a rangoli that turns once every few minutes.
vec3 rangoli(vec3 color, vec3 d, vec3 sun, float day, float pixel) {
	vec2 s = around(d, sun);
	float a = s.y + TIME * 0.03;
	float e = pixel * 1.5;
	vec3 deep = mix(sun_tint, vec3(1.0, 0.36, 0.18), 0.62);
	vec3 pattern = mix(sun_tint, vec3(1.0, 0.92, 0.66), 0.62);
	pattern = mix(pattern, deep, smoothstep(-e, e, s.x - (0.098 + 0.014 * abs(cos(a * 8.0)))));
	float beads = 1.0 - smoothstep(-e, e, length(vec2(s.x - 0.080, (fract(a * 16.0 / TAU) - 0.5) * 0.031)) - 0.0052);
	float hoop = 1.0 - smoothstep(-e, e, abs(s.x - 0.061) - 0.0018);
	pattern = mix(pattern, deep, max(beads, hoop));
	pattern = mix(pattern, vec3(1.0, 0.985, 0.90), 1.0 - smoothstep(-e, e, s.x - 0.054));
	float shape = 1.0 - smoothstep(-e, e, s.x - (0.126 + 0.012 * cos(a * 16.0)));
	return mix(color, pattern, shape * day * mix(1.0, 0.25, smoothstep(0.7, 1.0, cloud_cover)));
}

// High above the city, where the menu's little planet floats: open blue, with clouds far below.
vec3 high_sky(vec3 d, vec3 sun, float pixel) {
	vec3 color = mix(mix(sky_horizon, sky_top, 0.25), sky_top, smoothstep(-0.75, 0.50, d.y));
	const float FLOOR = -0.62;
	vec4 bank = heap(d, 34.0, FLOOR, 23.0, sun, pixel);
	return color * (1.0 - bank.a) + bank.rgb;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 sun = normalize(sun_direction);
	// How much sky one pixel covers. Taken here, because derivatives are not reliable inside branches.
	float pixel = (length(dFdx(d)) + length(dFdy(d))) * 0.6;
	vec3 color = vec3(0.0);
	if (space < 0.99) {
		vec4 near = d.y > -0.02 ? heap(d, 47.0, 0.105, 47.0, sun, pixel) : vec4(0.0);
		if (near.a < 0.995) {
			color = mix(sky_horizon, sky_top, pow(smoothstep(-0.02, 0.75, d.y), 0.62));
			float toward_sun = max(dot(d, sun), 0.0);
			float day = smoothstep(-0.18, 0.05, sun_direction.y);
			color += sun_tint * (pow(toward_sun, 6.0) * 0.20 + pow(toward_sun, 40.0) * 0.20) * day * (1.0 - space);
			if (stars > 0.01) {
				color = night_sky(color, d, pixel);
			}
			if (toward_sun > 0.987 && space < 0.5) {
				color = rangoli(color, d, sun, day, pixel);
			}
			if (d.y > 0.05) {
				color = strokes(color, d, sun, pixel);
			}
			if (d.y > -0.02) {
				vec4 far = heap(d, 88.0, 0.030, 11.0, sun, pixel);
				color = color * (1.0 - far.a) + mix(far.rgb, sky_horizon * far.a, 0.38);
			}
		}
		color = color * (1.0 - near.a) + near.rgb;
	}
	if (space > 0.01) {
		color = mix(color, high_sky(d, sun, pixel), space);
	}
	ALBEDO = color;
}
