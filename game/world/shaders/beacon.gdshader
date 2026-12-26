shader_type spatial;
render_mode world_vertex_coords, unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "planet.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.36, 0.48);
varying float height;

void vertex() {
	height = VERTEX.y;
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(VERTEX, n, up);
	NORMAL = n;
}

void fragment() {
	float fade = 1.0 - smoothstep(0.0, 13.0, height);
	float bands = 0.75 + 0.25 * sin(height * 3.0 - TIME * 3.0);
	ALBEDO = tint * fade * bands * 0.75;
}
