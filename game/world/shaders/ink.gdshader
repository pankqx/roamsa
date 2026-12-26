shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Draws the carved lines. Indigo ink by day, gold thread by night.
// Looks for kinks in 1/depth, which is perfectly straight across any flat surface, so walls seen at an angle stay clean.
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform float weight = 1.0;
uniform float night = 0.0;
uniform float reach = 260.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float inverse_depth(vec2 uv, mat4 inv_projection) {
	float raw = texture(depth_texture, uv).x;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	#else
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
	#endif
	return -view.w / view.z;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float scale = VIEWPORT_SIZE.y / 900.0;
	vec2 uv = SCREEN_UV;
	// A slow wobble and a changing width, like a hand holding the knife.
	float wobble = value_noise(uv * VIEWPORT_SIZE / (34.0 * scale));
	uv += (vec2(wobble, value_noise(uv * VIEWPORT_SIZE / (29.0 * scale) + 7.0)) - 0.5) * px * 1.1 * scale;
	float c = inverse_depth(uv, INV_PROJECTION_MATRIX);
	float distance_now = 1.0 / max(c, 0.00001);
	float w = weight * scale * mix(0.75, 1.55, wobble) * mix(1.25, 0.75, smoothstep(6.0, 90.0, distance_now));
	vec2 o = px * w;
	float l = inverse_depth(uv - vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float r = inverse_depth(uv + vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float u = inverse_depth(uv - vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float d = inverse_depth(uv + vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float near = max(c, max(max(l, r), max(u, d)));
	float kink = (abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c)) / max(near, 0.00001);
	float close = 1.0 / near;
	float line = smoothstep(0.030, 0.105, kink);
	line *= 1.0 - smoothstep(reach * 0.30, reach, close) * 0.80;
	line *= 1.0 - smoothstep(1.4, 0.5, close);
	vec3 thread = vec3(1.0, 0.60, 0.20) * (0.75 + 0.35 * wobble);
	ALBEDO = mix(INK, thread, night);
	ALPHA = line * mix(0.88, 0.85, night);
}
