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
uniform float sink = 0.0;  // how far below eye level the sea meets the sky, because the world is round
uniform vec3 moon_direction = vec3(-0.35, 0.6, -0.55);
uniform float rainbow = 0.0; // after rain, while the streets are still wet and the sun is out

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

// A dry brush dragged once across the upper sky.
vec3 strokes(vec3 color, vec3 d, float pixel) {
	vec2 p = d.xz / (d.y + 0.34);
	p = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	p.y += sin(p.x * 0.9 + 0.6) * 0.16;
	float body = value_noise(vec2(p.x * 0.75 + TIME * 0.0022, p.y * 5.0)) * 0.66 + value_noise(vec2(p.x * 2.6, p.y * 17.0) + 7.0) * 0.34;
	float w = pixel * 7.0 / (d.y + 0.34) + 0.03;
	float cut = mix(0.76, 0.46, cloud_cover);
	return mix(color, cloud_light, smoothstep(cut - w, cut + w, body) * smoothstep(0.08, 0.30, d.y) * 0.50);
}

// Hills far across the water, cut out in planes: cream where the sun is on them, blue where it is not.
vec4 hills(vec3 d, float rough, float low, float high, float seed, vec3 sun, float pixel) {
	if (d.y > low + high * 1.15 || d.y < -0.02) {
		return vec4(0.0);
	}
	vec2 way = normalize(d.xz);
	float bumps = value_noise(way * rough + seed);
	float peaks = value_noise(way * rough * 4.3 + seed) * 0.34 + value_noise(way * rough * 11.0 + seed) * 0.12;
	float top = low * 0.4 + high * smoothstep(0.34, 0.86, bumps) * (0.30 + peaks * 1.7) - low * smoothstep(0.46, 0.34, bumps);
	float cover = 1.0 - smoothstep(top - pixel, top + pixel, d.y);
	if (cover <= 0.0) {
		return vec4(0.0);
	}
	float around_us = atan(d.x, d.z);
	float plane = dabs(vec2(around_us * 26.0 + d.y * 34.0, d.y * 80.0) + seed);
	float lit = smoothstep(0.44, 0.52, plane * 0.6 + 0.4 * value_noise(way * rough * 15.0 + seed + vec2(0.0, d.y * 30.0)) + 0.10 * dot(way, normalize(sun.xz)));
	vec3 shade = mix(cloud_shade, sky_top, 0.45) * 0.86;
	vec3 color = mix(shade, mix(sky_horizon, vec3(0.90, 0.72, 0.58), 0.50) * dot(sky_horizon, vec3(0.37)), lit * 0.80);
	// The foot disappears in the haze.
	return vec4(mix(sky_horizon, color, smoothstep(-0.02, top * 0.75 + 0.004, d.y) * 0.80), cover);
}

// A bank of heaped clouds standing on the horizon. Every heap is a pile of round puffs,
// and each puff is dabbed on with a flat brush: cream on the lit side, peach between, blue in the shade.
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
	// Worked out only where there is a cloud to paint.
	float dab = -1.0;
	float small = 0.0;
	vec3 peach = mix(cloud_light * vec3(0.96, 0.84, 0.74), cloud_shade, 0.18);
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
			if (dab < 0.0) {
				// Soft gouache: the paint is pushed about by the brush, but its edges stay round.
				vec2 c = vec2(x, y);
				dab = value_noise(c * vec2(4.2, 3.8) + seed) * 0.62 + value_noise(c * vec2(9.5, 8.5) + seed * 1.7) * 0.38;
				small = value_noise(c * vec2(21.0, 18.0) + seed * 0.3);
			}
			// The outline is made of dabs, not of circles.
			float rim = middle + 0.13 * (dab - 0.5) + 0.05 * (small - 0.5) - 0.04;
			float soft = w / radius + 0.035;
			float edge = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.6, rim);
			float sunny = dot(local, light) * 0.80 + (dab - 0.5) * 0.55 + (small - 0.5) * 0.16 - 0.08 * float(row) + local.y * 0.18;
			vec3 tone = mix(cloud_shade, peach, smoothstep(-0.26, -0.10, sunny));
			tone = mix(tone, cloud_light, smoothstep(0.06, 0.22, sunny));
			// A bright lining where the light grazes the rim.
			tone = mix(tone, cloud_light * 1.06, smoothstep(0.80, 0.98, middle) * smoothstep(0.05, 0.5, dot(normalize(local + 0.0001), light)) * 0.6);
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
	vec3 deep = mix(sun_tint, vec3(0.94, 0.60, 0.36), 0.62);
	vec3 pattern = mix(sun_tint, vec3(1.0, 0.92, 0.66), 0.62);
	pattern = mix(pattern, deep, smoothstep(-e, e, s.x - (0.098 + 0.014 * abs(cos(a * 8.0)))));
	float beads = 1.0 - smoothstep(-e, e, length(vec2(s.x - 0.080, (fract(a * 16.0 / TAU) - 0.5) * 0.031)) - 0.0052);
	float hoop = 1.0 - smoothstep(-e, e, abs(s.x - 0.061) - 0.0018);
	pattern = mix(pattern, deep, max(beads, hoop));
	pattern = mix(pattern, vec3(1.0, 0.985, 0.90), 1.0 - smoothstep(-e, e, s.x - 0.054));
	float shape = 1.0 - smoothstep(-e, e, s.x - (0.126 + 0.012 * cos(a * 16.0)));
	return mix(color, pattern, shape * day * mix(1.0, 0.25, smoothstep(0.7, 1.0, cloud_cover)));
}

// A rainbow opposite the sun, printed in five flat stripes of the poster's own colours, faint where it meets the sea.
vec3 bow(vec3 color, vec3 d, vec3 sun, float pixel) {
	// The real bow sits low when the sun is high. Posters lift it, and so do we.
	vec3 centre = normalize(vec3(-sun.x, -sun.y * 0.2, -sun.z));
	float r = acos(clamp(dot(d, centre), -1.0, 1.0));
	float band = (r - 0.705) / 0.05;
	if (band < -0.1 || band > 1.1) {
		return color;
	}
	float e = pixel / 0.05 * 1.5;
	vec3 stripe = band < 0.2 ? vec3(0.42, 0.60, 0.67) : band < 0.4 ? vec3(0.47, 0.56, 0.32) : band < 0.6 ? vec3(0.93, 0.78, 0.48) : band < 0.8 ? vec3(0.86, 0.56, 0.36) : vec3(0.74, 0.32, 0.23);
	float inside = smoothstep(-e, e, band) * (1.0 - smoothstep(1.0 - e, 1.0 + e, band));
	return mix(color, stripe, inside * rainbow * 0.42 * smoothstep(-0.02, 0.22, d.y));
}

// High above the city, where the menu's little planet floats: open blue, with clouds far below.
vec3 high_sky(vec3 d, vec3 sun, float pixel) {
	vec3 color = mix(sky_horizon, sky_top, smoothstep(-0.70, 0.30, d.y));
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
	vec3 eye = d;
	d.y += sink * (1.0 - space);
	if (space < 0.99) {
		vec4 near = d.y > -0.02 ? heap(d, 47.0, 0.105, 47.0, sun, pixel) : vec4(0.0);
		if (near.a < 0.995) {
			color = mix(sky_horizon, sky_top, pow(smoothstep(-0.02, 0.75, d.y), 0.62));
			// d was lifted by the sink, so it is no longer of unit length: measure the angle with a unit vector, or the glow spills.
			float toward_sun = clamp(dot(normalize(d), sun), 0.0, 1.0);
			float day = smoothstep(-0.18, 0.05, sun_direction.y);
			// The air round the sun is washed pale, the way paper shows through thin paint. Never brighter than paper,
			// or the glow would swallow half the sky.
			float halo = (pow(toward_sun, 8.0) * 0.30 + pow(toward_sun, 60.0) * 0.35 + pow(toward_sun, 300.0) * 0.30) * day * (1.0 - space);
			color = mix(color, mix(vec3(0.975, 0.955, 0.90), sun_tint, 0.25), clamp(halo, 0.0, 0.92));
			// The air is thicker low down: a pale band of haze along the horizon.
			color = mix(color, mix(sky_horizon, vec3(1.0, 0.97, 0.90), 0.35), (1.0 - smoothstep(-0.02, 0.10, d.y)) * 0.45 * day);
			if (stars > 0.01) {
				color = night_sky(color, d, pixel);
			}
			if (toward_sun > 0.987 && space < 0.5) {
				color = rangoli(color, d, sun, day, pixel);
			}
			if (d.y > 0.05) {
				color = strokes(color, d, pixel);
			}
			if (rainbow > 0.01) {
				color = bow(color, d, sun, pixel);
			}
			if (d.y > -0.02) {
				vec4 far = heap(d, 88.0, 0.030, 11.0, sun, pixel);
				color = color * (1.0 - far.a) + mix(far.rgb, sky_horizon * far.a, 0.38);
				vec4 back = hills(d, 2.1, 0.020, 0.120, 3.0, sun, pixel);
				color = mix(color, mix(back.rgb, sky_horizon, 0.30), back.a);
				vec4 front = hills(d, 3.4, 0.010, 0.060, 41.0, sun, pixel);
				color = mix(color, front.rgb, front.a);
			}
		}
		color = color * (1.0 - near.a) + near.rgb;
	}
	if (space > 0.01) {
		color = mix(color, high_sky(eye, sun, pixel), space);
	}
	ALBEDO = color * paper(FRAGCOORD.xy);
}
