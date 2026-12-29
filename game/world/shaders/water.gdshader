shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled, cull_back;
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 shallow : source_color = vec3(0.46, 0.70, 0.66);
uniform vec3 deep : source_color = vec3(0.10, 0.34, 0.37);
uniform float wave_height = 0.16;
uniform float foam_width = 1.1;
uniform float pattern_size = 1.0;

varying vec3 flat_pos;
varying float night;

float wave(vec2 p) {
	return sin(p.x * 0.21 + TIME * 0.9) * 0.5 + sin(p.y * 0.27 - TIME * 0.7 + p.x * 0.08) * 0.5;
}

void vertex() {
	vec3 p = VERTEX;
	p.y += wave(p.xz) * wave_height;
	flat_pos = p;
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(p, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

void fragment() {
	vec3 view_ws = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float fade = 1.0 - smoothstep(30.0, 220.0, length(VERTEX));
	vec2 p = flat_pos.xz;
	float a = value_noise(p * 0.55 + vec2(TIME * 0.35, TIME * 0.2));
	float b = value_noise(p * 0.95 - vec2(TIME * 0.3, TIME * 0.42));
	float ripple = a + b - 1.0;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(ripple * 0.35, 0.0, (a - b) * 0.35) * (0.25 + 0.75 * fade));
	float fresnel = pow(1.0 - clamp(dot(-view_ws, n_ws), 0.0, 1.0), 4.0);

	float raw = texture(depth_texture, SCREEN_UV).x;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
	#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float thickness = max(0.0, -behind.z / behind.w + VERTEX.z);

	vec3 r = reflect(view_ws, n_ws);
	vec3 sky = mix(sky_horizon, sky_top, pow(clamp(r.y, 0.0, 1.0), 0.6));
	vec3 water = mix(shallow, deep, smoothstep(0.3, 7.0, thickness)) * mix(1.0, 0.16, night);
	water *= 0.45 + 0.75 * dot(sky_horizon, vec3(0.333));
	vec3 color = mix(water, sky, 0.10 + fresnel * 0.62);
	// Long flat strokes lying on the swell: some deep, some pale, and towards the sun a few of cream.
	float far = length(VERTEX);
	float size = 0.8 * pattern_size * exp2(floor(log2(max(far, 12.0) / 12.0)));
	vec2 q = p / size * vec2(0.42, 1.15) + vec2(sin(TIME * 0.30 + p.y * 0.17) * 0.22 + TIME * 0.03, (a - 0.5) * 0.7);
	float row = floor(q.y);
	q.x += hash12(vec2(row, 1.3)) * 11.0 + TIME * 0.05 * (hash12(vec2(row, 8.1)) - 0.5);
	vec2 inside = vec2(fract(q.x), fract(q.y)) - 0.5;
	float stroke = hash12(vec2(floor(q.x), row));
	// The ends of a stroke run dry.
	float body = 1.0 - smoothstep(0.30, 0.50, abs(inside.x) + 0.20 * abs(inside.y) + 0.22 * (b - 0.5));
	// Far away the strokes melt into one calm sheen, instead of a mosaic.
	float calm = 1.0 - smoothstep(50.0, 240.0, far) * 0.75;
	color *= mix(1.0, mix(0.86, 1.08, stroke), 0.8 * calm);
	color = mix(color, mix(shallow, sky_horizon, 0.55) * mix(1.0, 0.30, night), smoothstep(0.72, 0.78, stroke) * body * 0.60 * calm);
	float glint = pow(max(dot(r, normalize(sun_direction + vec3(0.0, 0.02, 0.0))), 0.0), 14.0);
	color = mix(color, vec3(0.99, 0.90, 0.74), smoothstep(0.70, 0.76, stroke * 0.55 + glint * 0.70) * body * smoothstep(-0.05, 0.05, sun_direction.y) * 0.85);
	color *= paper(FRAGCOORD.xy);
	float line = foam_width * (0.55 + 0.45 * sin(TIME * 0.9 + p.x * 0.12)) + ripple * 0.8;
	float foam = (1.0 - smoothstep(line * 0.55, line, thickness)) * step(0.001, thickness);
	color = mix(color, vec3(0.98, 0.94, 0.84) * mix(1.0, 0.35, night), foam * 0.85);
	ALBEDO = vec3(0.0);
	EMISSION = color;
	ALPHA = clamp(smoothstep(0.0, 0.5, thickness) * 0.94 + foam, 0.0, 1.0);
}

void light() {
}
