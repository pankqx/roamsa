// The travel poster. ROAMSA looks as if it was painted in gouache on cream paper: flat planes laid down in visible brush dabs,
// warm light, cool blue shade, and no outlines.
// Everything that shades a surface goes through here, so the style can be tuned in one place.

const vec3 INK = vec3(0.10, 0.10, 0.11);
const vec3 PAPER = vec3(0.965, 0.900, 0.770);

// One field of brush dabs. Every dab is a short stroke with a ragged edge, and neighbours run in different directions.
// Returns a random number for the dab at p, 0 to 1.
float dabs(vec2 p) {
	vec2 patch_id = floor(p * 0.23);
	float lean = (hash12(patch_id + 2.3) - 0.5) * 1.5;
	p += (value_noise(p * 2.1) - 0.5) * vec2(0.9, 0.7);
	p = vec2(p.x + lean * p.y * 0.55, (p.y - lean * p.x * 0.35) * 1.9);
	float row = floor(p.y);
	p.x += hash12(vec2(row, 3.7)) * 9.0;
	return hash12(vec2(floor(p.x), row + 0.5));
}

// The cheap kind: straight strokes in one direction, for small and distant things.
float strips(vec2 p) {
	p = vec2(p.x + p.y * 0.35, p.y - p.x * 0.25);
	float row = floor(p.y);
	return hash12(vec2(floor(p.x + hash12(vec2(row, 3.7)) * 9.0), row + 0.5));
}

// Dabs that keep about the same size on the screen, however far away the wall is. p is in metres.
float brush(vec2 p, float distance_now) {
	float level = log2(max(distance_now, 7.0) / 7.0);
	float step_now = floor(level);
	float size = 0.24 * exp2(step_now);
	if (distance_now > 110.0) {
		return mix(0.5, strips(p / size * vec2(1.0, 1.9)), 0.8);
	}
	float blend = level - step_now;
	return mix(dabs(p / size), dabs(p / (size * 2.0) + 40.0), blend);
}

// What a dab does to a colour: some are a little lighter, a few lean warm, a few lean cool.
vec3 laid_on(vec3 paint, float dab) {
	paint *= 1.0 + (dab - 0.5) * 0.12;
	paint = mix(paint, paint * vec3(1.07, 0.98, 0.87), smoothstep(0.62, 0.82, dab) * 0.6);
	return mix(paint, paint * vec3(0.88, 0.97, 1.06), smoothstep(0.38, 0.18, dab) * 0.6);
}

// The tooth of the paper.
float paper(vec2 pixel) {
	return 1.0 + (hash12(floor(pixel * 0.7)) - 0.5) * 0.030;
}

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

// Light laid down in planes: shade, a narrow half tone, full light. The dab decides where exactly the edge falls.
float painted(float light, float dab, float waver) {
	light += (dab - 0.5) * waver;
	return 0.50 * smoothstep(0.20, 0.30, light) + 0.50 * smoothstep(0.48, 0.60, light);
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
