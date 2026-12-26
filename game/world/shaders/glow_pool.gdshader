shader_type spatial;
render_mode world_vertex_coords, unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A warm circle of light on the ground under every street lamp. Costs almost nothing compared with a real light.
#include "planet.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.38);
varying float night;

void vertex() {
	vec3 p = VERTEX;
	p.y += min(distance(p, CAMERA_POSITION_WORLD) * 0.0025, 0.2);
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(p, n, up);
	NORMAL = n;
	night = night_amount(up);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint * pow(max(1.0 - d, 0.0), 1.8) * 0.42 * night;
}
