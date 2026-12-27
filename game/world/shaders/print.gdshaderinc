// The painted film. ROAMSA looks like a hand-painted poster: ink outlines, flat washes, warm light against violet shade,
// with ornament taken from Indian block prints.
// Everything that shades a surface goes through here, so the style can be tuned in one place.

const vec3 INK = vec3(0.030, 0.017, 0.092);

// The block repeats in a half-drop: every second column moves down by half, as printers do.
vec2 half_drop(vec2 p, out vec2 id) {
	float column = floor(p.x);
	p.y += 0.5 * mod(column, 2.0);
	id = vec2(column, floor(p.y));
	return fract(p) - 0.5;
}

// Distance to a four-petalled flower. Below 0 is inside.
float flower(vec2 p, float size, float petals) {
	float a = atan(p.y, p.x);
	return length(p) - size * (0.72 + 0.28 * cos(petals * a));
}

// Light laid down in flat washes with a hard, slightly wavering edge, the way hand-painted film cels were.
// Returns 0 in shade, a middle tone, then full light.
float painted(float light, vec2 p, float waver) {
	light += (value_noise(p * 1.7) - 0.5) * waver;
	return 0.58 * smoothstep(0.27, 0.32, light) + 0.42 * smoothstep(0.62, 0.68, light);
}

// Rows of overlapping scales, used for waves and leaves.
// Returns x: 0 at the rim of a scale to 1 at its heart, y: a random number for that scale.
vec2 scales(vec2 p) {
	vec2 best = vec2(0.0);
	float row = floor(p.y);
	for (int i = 1; i >= -1; i--) {
		float r = row + float(i);
		float shift = 0.5 * mod(r, 2.0);
		float cell = floor(p.x + shift);
		vec2 centre = vec2(cell + 0.5 - shift, r);
		float d = length((p - centre) * vec2(1.0, 0.62)) / 0.63;
		if (d < 1.0) {
			best = vec2(1.0 - d, fract(sin(dot(vec2(cell, r), vec2(12.9898, 78.233))) * 43758.5453));
		}
	}
	return best;
}

// A thin drawn line where v passes through 0, about `px` pixels wide.
float ink_line(float v, float px) {
	float w = fwidth(v) * px;
	return 1.0 - smoothstep(w * 0.45, w, abs(v));
}
