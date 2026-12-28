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

// 1/depth is a straight line in the depth buffer's own numbers, so two terms of the matrix are enough.
float inverse_depth(vec2 uv, vec2 line) {
	return texture(depth_texture, uv).x * line.x + line.y;
}

// Two soft random numbers for the price of one.
vec2 waver(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 corners = vec4(hash12(i), hash12(i + vec2(1.0, 0.0)), hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)));
	vec4 others = fract(corners * 57.31);
	return mix(mix(vec2(corners.x, others.x), vec2(corners.y, others.y), f.x), mix(vec2(corners.z, others.z), vec2(corners.w, others.w), f.x), f.y);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float scale = VIEWPORT_SIZE.y / 900.0;
	vec2 uv = SCREEN_UV;
	// A slow wobble and a changing width, like a hand holding the knife.
	vec2 hand = waver(uv * VIEWPORT_SIZE / (32.0 * scale));
	float wobble = hand.x;
	uv += (hand - 0.5) * px * 1.1 * scale;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec2 line_up = vec2(INV_PROJECTION_MATRIX[2][3] * 2.0, INV_PROJECTION_MATRIX[3][3] - INV_PROJECTION_MATRIX[2][3]);
	#else
	vec2 line_up = vec2(INV_PROJECTION_MATRIX[2][3], INV_PROJECTION_MATRIX[3][3]);
	#endif
	float c = inverse_depth(uv, line_up);
	float distance_now = 1.0 / max(c, 0.00001);
	float w = weight * scale * mix(0.75, 1.55, wobble) * mix(1.25, 0.75, smoothstep(6.0, 90.0, distance_now));
	vec2 o = px * w;
	float l = inverse_depth(uv - vec2(o.x, 0.0), line_up);
	float r = inverse_depth(uv + vec2(o.x, 0.0), line_up);
	float u = inverse_depth(uv - vec2(0.0, o.y), line_up);
	float d = inverse_depth(uv + vec2(0.0, o.y), line_up);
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
