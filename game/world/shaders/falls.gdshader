shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;
// A mountain stream that runs down to the sea and leaps over the steep parts: pale strokes sliding downhill, foam at the edges.
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

varying float night;

void vertex() {
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(VERTEX, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

void fragment() {
	vec2 uv = UV;
	float across = abs(uv.x - 0.5) * 2.0;
	float flow = uv.y * 60.0 - TIME * 1.6;
	float stroke = value_noise(vec2(uv.x * 9.0, flow)) * 0.6 + value_noise(vec2(uv.x * 23.0, flow * 2.3)) * 0.4;
	vec3 water = mix(vec3(0.42, 0.66, 0.70), mix(sky_horizon, vec3(0.96, 0.94, 0.88), 0.5), smoothstep(0.45, 0.75, stroke));
	water = mix(water, vec3(0.97, 0.95, 0.88), smoothstep(0.62, 0.95, across + stroke * 0.25));
	ALBEDO = water * mix(1.0, 0.30, night) * paper(FRAGCOORD.xy);
}
