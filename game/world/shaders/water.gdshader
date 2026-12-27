shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled, cull_back;
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 shallow : source_color = vec3(0.30, 0.86, 0.82);
uniform vec3 deep : source_color = vec3(0.04, 0.38, 0.62);
uniform float wave_height = 0.16;
uniform float foam_width = 1.1;
uniform float pattern_size = 1.7;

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
	// Printed waves: rows of scales with a pale crest and rings inside, riding on the swell.
	float size = pattern_size * exp2(floor(log2(max(length(VERTEX), 10.0) / 22.0)));
	vec2 q = p / size + vec2(sin(TIME * 0.35 + p.y * 0.2) * 0.12, TIME * 0.05) + vec2(a - 0.5, b - 0.5) * 0.30;
	vec2 cell = scales(q);
	float e = (fwidth(q.x) + fwidth(q.y)) * 0.8 + 0.01;
	float crest = 1.0 - smoothstep(0.08, 0.08 + e, cell.x);
	float rings = 1.0 - smoothstep(0.025, 0.025 + e, abs(cell.x - 0.30));
	rings = max(rings, 1.0 - smoothstep(0.025, 0.025 + e, abs(cell.x - 0.52)));
	float show = 1.0 - smoothstep(0.16, 0.50, e);
	color *= mix(1.0, mix(0.86, 1.12, cell.y), show);
	color = mix(color, mix(shallow * 1.25 + 0.15, sky_horizon, 0.4) * mix(1.0, 0.30, night), (crest * 0.38 + rings * 0.12) * show);
	// Sparkles towards the sun, drawn as chunky cells to match the toy look.
	float glint = pow(max(dot(r, normalize(sun_direction + vec3(0.0, 0.02, 0.0))), 0.0), 90.0);
	color += vec3(1.0, 0.86, 0.6) * smoothstep(0.35, 0.6, glint + ripple * 0.35 * step(0.03, glint)) * smoothstep(-0.05, 0.05, sun_direction.y);
	float line = foam_width * (0.55 + 0.45 * sin(TIME * 0.9 + p.x * 0.12)) + ripple * 0.8;
	float foam = (1.0 - smoothstep(line * 0.55, line, thickness)) * step(0.001, thickness);
	color = mix(color, vec3(1.0) * mix(1.0, 0.35, night), foam * 0.85);
	ALBEDO = vec3(0.0);
	EMISSION = color;
	ALPHA = clamp(smoothstep(0.0, 0.5, thickness) * 0.94 + foam, 0.0, 1.0);
}

void light() {
}
