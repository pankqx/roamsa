shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A dome that follows the camera. Cheaper than a Sky resource when colours change all day.
#include "planet.gdshaderinc"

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

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * value_noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return sum;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = max(d.y, 0.0);
	vec3 color = mix(sky_horizon, sky_top, pow(smoothstep(-0.02, 0.75, d.y), 0.62));
	float toward_sun = max(dot(d, normalize(sun_direction)), 0.0);
	float day = smoothstep(-0.18, 0.05, sun_direction.y);
	color += sun_tint * (pow(toward_sun, 6.0) * 0.22 + pow(toward_sun, 48.0) * 0.35) * day * (1.0 - space);

	vec3 void_color = mix(vec3(0.030, 0.018, 0.110), vec3(0.085, 0.030, 0.190), smoothstep(-0.8, 0.8, d.y + 0.5 * sin(d.x * 2.0)));
	void_color += vec3(0.16, 0.04, 0.20) * pow(value_noise(d.xy * 2.2 + d.z) * value_noise(d.zy * 3.1 + 4.0), 2.0);
	color = mix(color, void_color, space);

	// Stars and moon
	vec3 cell = floor(d * 90.0);
	float star = hash12(cell.xy + cell.z * 37.0);
	float twinkle = 0.6 + 0.4 * sin(TIME * 2.0 + star * 80.0);
	vec3 local = fract(d * 90.0) - 0.5;
	color += vec3(0.95, 0.95, 1.0) * step(0.982, star) * smoothstep(0.32, 0.05, length(local)) * twinkle * max(stars * smoothstep(-0.05, 0.3, d.y), space);
	float moon = smoothstep(0.9983, 0.9988, dot(d, normalize(moon_direction)));
	float crater = value_noise(d.xy * 60.0);
	color = mix(color, vec3(1.0, 0.97, 0.88) * mix(0.86, 1.0, crater), moon * stars);
	color += vec3(0.5, 0.55, 0.8) * pow(max(dot(d, normalize(moon_direction)), 0.0), 60.0) * 0.18 * stars;

	// Sun disc
	float disc = smoothstep(0.9988, 0.9993, toward_sun);
	color = mix(color, vec3(1.0, 0.97, 0.86), disc * day * (1.0 - space));

	// Two layers of fat, painted clouds
	if (d.y > 0.01 && space < 0.99) {
		vec2 p = d.xz / (d.y + 0.16);
		float drift = TIME * 0.006;
		float n = fbm(p * 1.15 + vec2(drift, drift * 0.4));
		float edge = mix(0.66, 0.30, cloud_cover);
		float body = smoothstep(edge, edge + 0.055, n);
		vec2 to_sun = normalize(sun_direction.xz + vec2(0.001)) * 0.12;
		float lit = smoothstep(-0.10, 0.16, n - fbm(p * 1.15 + to_sun + vec2(drift, drift * 0.4)) + 0.05);
		vec3 cloud = mix(cloud_shade, cloud_light, lit);
		color = mix(color, cloud, body * smoothstep(0.02, 0.20, d.y) * (1.0 - space) * 0.95);
	}
	ALBEDO = color;
}
