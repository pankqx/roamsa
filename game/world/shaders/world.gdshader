shader_type spatial;
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled;
// The one material for the whole city. See docs/ART_BIBLE.md for the paint kinds and the printed style.
#include "planet.gdshaderinc"
#include "print.gdshaderinc"

uniform float window_life = 0.55;

varying flat int kind;
varying flat float param;
varying float night;
varying vec3 flat_pos;
varying vec3 flat_normal;
varying vec2 block; // where the printing block lands, in metres
varying float seen_from;

void vertex() {
	kind = int(UV.x + 0.5);
	param = UV.y;
	vec3 p = VERTEX;
	flat_normal = NORMAL;
	if (kind == 5) {
		float t = TIME * (0.9 + wind * 0.5);
		p.x += (sin(t + p.x * 0.35 + p.z * 0.2) + 0.4 * sin(t * 2.3 + p.z)) * 0.07 * param * wind;
		p.z += cos(t * 0.8 + p.x * 0.25 + p.z * 0.3) * 0.06 * param * wind;
	} else if (kind == 6) {
		float t = TIME * (2.2 + wind);
		p += NORMAL * sin(t + p.x * 2.6 + p.y * 1.7 + p.z * 2.1) * 0.07 * param * wind;
	}
	flat_pos = p;
	if (kind == 8) {
		// Painted markings sit a hair above the road. Lift them with distance so they never flicker.
		// Measured from the planet origin, not the camera, so the shadow pass agrees with the picture.
		p.y += min(distance(p.xz, planet_origin.xz) * 0.0012, 0.12);
	}
	vec3 up;
	vec3 n = NORMAL;
	VERTEX = planet_wrap(p, n, up);
	NORMAL = normalize(n);
	night = night_amount(up);
}

vec3 sky_reflection(vec3 view_ws, vec3 n_ws) {
	vec3 r = reflect(view_ws, n_ws);
	float h = clamp(r.y, 0.0, 1.0);
	vec3 sky = mix(sky_horizon, sky_top, pow(h, 0.6));
	float cloud = smoothstep(0.55, 0.75, value_noise(r.xz / max(r.y + 0.35, 0.2) * 2.2));
	return mix(sky, sky_horizon * 1.15, cloud * 0.6);
}

// Painted walls carry a large tone-on-tone motif, like the frescoed mansions of Shekhawati.
vec3 fresco(vec3 paint) {
	float colour = max(max(paint.r, paint.g), paint.b) - min(min(paint.r, paint.g), paint.b);
	vec2 id;
	vec2 c = half_drop(block * vec2(0.95, 0.80), id);
	float aa = fwidth(block.x) + fwidth(block.y) * 0.5 + 0.004;
	float petals = 1.0 - smoothstep(-aa, aa, flower(c, 0.19, 4.0));
	float eye = 1.0 - smoothstep(-aa, aa, length(c) - 0.045);
	float seeds = 1.0 - smoothstep(-aa, aa, abs(length(c) - 0.30) - 0.012);
	seeds *= step(0.35, sin(atan(c.y, c.x) * 12.0));
	float motif = max(petals - eye, seeds) * smoothstep(0.10, 0.30, colour) * (1.0 - smoothstep(35.0, 110.0, seen_from));
	return mix(paint, paint * vec3(0.70, 0.62, 0.80), motif * 0.45);
}

// Every leaf is drawn: overlapping scales with an ink rim.
vec3 leaves(vec3 paint, vec3 facing) {
	vec2 p = facing.y > 0.6 ? flat_pos.xz : vec2(facing.x > facing.z ? flat_pos.z : flat_pos.x, flat_pos.y);
	p *= 2.3;
	float detail = 1.0 - smoothstep(0.16, 0.55, fwidth(p.x) + fwidth(p.y) * 0.5);
	vec2 cell = scales(p);
	float rim = 1.0 - smoothstep(0.05, 0.14 + fwidth(cell.x), cell.x);
	paint *= mix(1.0, mix(0.82, 1.20, cell.y), detail);
	paint = mix(paint, paint * vec3(0.42, 0.40, 0.62), rim * 0.55 * detail);
	return paint * mix(0.90, 1.10, value_noise(flat_pos.xz * 0.5 + flat_pos.y));
}

// A meadow printed in rows: tufts, with a small flower here and there.
vec3 meadow(vec3 paint) {
	paint *= mix(vec3(0.86, 0.92, 0.80), vec3(1.10, 1.05, 0.92), value_noise(flat_pos.xz * 0.16));
	vec2 id;
	vec2 c = half_drop(flat_pos.xz * 1.25, id);
	float w = (fwidth(flat_pos.x) + fwidth(flat_pos.z)) * 0.8;
	float clear = 1.0 - smoothstep(0.05, 0.22, w);
	c += (vec2(hash12(id), hash12(id + 9.0)) - 0.5) * 0.30;
	float blade = 1.0;
	for (int i = -1; i <= 1; i++) {
		float lean = float(i);
		vec2 q = c - vec2(lean * (0.09 + 0.22 * (0.12 + c.y)), 0.0);
		blade = min(blade, max(abs(q.x) - 0.026, abs(c.y) - 0.13 + 0.03 * abs(lean)));
	}
	paint = mix(paint, paint * vec3(0.56, 0.66, 0.62), (1.0 - smoothstep(-w, w, blade)) * 0.75 * clear);
	if (hash12(id + 31.0) > 0.88) {
		vec3 petal = hash12(id + 5.0) > 0.5 ? vec3(0.95, 0.30, 0.38) : vec3(1.0, 0.76, 0.22);
		paint = mix(paint, petal, (1.0 - smoothstep(-w, w, flower(c + vec2(0.0, 0.13), 0.085, 5.0))) * clear);
	}
	return paint;
}

void fragment() {
	vec3 paint = vertex_paint(COLOR.rgb, OUTPUT_IS_SRGB);
	float ao = COLOR.a;
	vec3 view_ws = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 n_ws = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float gloss = 0.0;
	vec3 glow = vec3(0.0);

	vec3 facing = abs(flat_normal);
	block = facing.y > 0.6 ? flat_pos.xz : (facing.x > facing.z ? flat_pos.zy : flat_pos.xy);
	seen_from = length(VERTEX);

	// Ink never takes evenly, and close up you can see the cloth.
	paint *= mix(0.94, 1.05, value_noise(block * 0.45) * 0.65 + value_noise(block * 1.9) * 0.35);
	float weave = value_noise(block * vec2(70.0, 24.0)) * value_noise(block.yx * vec2(70.0, 24.0));
	paint *= 1.0 + (weave - 0.25) * 0.16 * (1.0 - smoothstep(4.0, 16.0, seen_from));

	if (kind == 0) {
		if (facing.y < 0.4) {
			paint = fresco(paint);
		}
	} else if (kind == 1) {
		gloss = 1.0;
		paint = mix(paint, sky_reflection(view_ws, n_ws), 0.10 + fresnel * 0.45);
	} else if (kind == 2) {
		float clock = floor(TIME / 47.0 + param * 13.0);
		float lit = step(1.0 - window_life, hash12(vec2(param * 91.7, clock)));
		vec3 warm = mix(vec3(1.0, 0.62, 0.24), vec3(1.0, 0.86, 0.55), hash12(vec2(param * 37.0, 3.0)));
		vec3 glass = mix(paint * 0.55, sky_reflection(view_ws, n_ws), 0.42 + fresnel * 0.5);
		float slant = fract((block.x + block.y) * 0.31 + param);
		float streak = smoothstep(0.46, 0.5, slant) * smoothstep(0.66, 0.62, slant);
		paint = glass + streak * 0.10 * (1.0 - night);
		glow = warm * lit * night * 1.25;
		paint *= 1.0 - 0.6 * night;
		gloss = 0.8;
	} else if (kind == 3) {
		glow = paint * mix(0.10, 2.3, night);
	} else if (kind == 4) {
		glow = paint * mix(0.42, 2.0, night);
	} else if (kind == 5) {
		paint = leaves(paint, facing);
	} else if (kind == 7) {
		paint *= mix(0.95, 1.05, value_noise(flat_pos.xz * 9.0));
		float puddle = smoothstep(0.52, 0.64, value_noise(flat_pos.xz * 0.33) + 0.18 * wetness);
		float wet = wetness * mix(0.55, 1.0, puddle);
		paint = mix(paint, paint * 0.55, wet);
		paint = mix(paint, sky_reflection(view_ws, n_ws), wet * (0.10 + puddle * 0.32 + fresnel * 0.4));
		gloss = wet;
	} else if (kind == 9) {
		// Paving stones with a soft joint that fades out before it can shimmer.
		vec2 t = flat_pos.xz / 1.3;
		float w = max(fwidth(t.x), fwidth(t.y)); // before the row shift, which would break the derivative
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 edge = abs(fract(t) - 0.5);
		float joint = smoothstep(0.47 - w, 0.49, max(edge.x, edge.y)) * (1.0 - smoothstep(0.08, 0.35, w));
		paint *= mix(0.93, 1.05, hash12(floor(t))) * (1.0 - 0.24 * joint);
		// Now and then a tile has a flower set into it.
		vec2 inset = fract(t) - 0.5;
		float bloom = 1.0 - smoothstep(-w, w, flower(inset, 0.30, 8.0));
		bloom -= 1.0 - smoothstep(-w, w, length(inset) - 0.09);
		paint = mix(paint, paint * vec3(0.80, 0.50, 0.48), bloom * step(0.90, hash12(floor(t) + 17.0)) * (1.0 - smoothstep(0.10, 0.45, w)));
		paint = mix(paint, paint * 0.72, wetness * 0.8);
		paint = mix(paint, sky_reflection(view_ws, n_ws), wetness * (0.06 + fresnel * 0.35));
		gloss = wetness * 0.6;
	} else if (kind == 10) {
		paint = meadow(paint);
	} else if (kind == 11) {
		float ripple = sin(flat_pos.z * 5.0 + value_noise(flat_pos.xz * 0.8) * 6.0) * (1.0 - smoothstep(0.05, 0.5, fwidth(flat_pos.z) * 3.0));
		paint *= 1.0 + ripple * 0.05;
		paint = mix(paint * 0.74, paint, smoothstep(-1.0, -0.35, flat_pos.y));
	}

	float occlusion = mix(0.42, 1.0, ao);
	vec3 ambient = toy_ambient(n_ws.y, night);
	vec3 rim = sky_horizon * fresnel * 0.12 * occlusion;

	ALBEDO = paint * mix(0.74, 1.0, ao);
	EMISSION = ALBEDO * ambient * occlusion + rim * paint + glow;
	ROUGHNESS = 1.0 - gloss * 0.8;
	METALLIC = 0.0;
	SPECULAR = gloss;
}

void light() {
	float lit = toy_ramp(dot(NORMAL, LIGHT)) * clamp(ATTENUATION, 0.0, 1.0);
	// Glass stays smooth. Everything else is painted.
	if (LIGHT_IS_DIRECTIONAL && kind != 2) {
		float flat_wash = painted(toy_ramp(dot(NORMAL, LIGHT)), block, abs(flat_normal.y) > 0.6 ? 0.0 : 0.10);
		lit = flat_wash * smoothstep(0.30, 0.62, ATTENUATION + (value_noise(block * 2.6) - 0.5) * 0.22);
	}
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float shine = 1.0 - ROUGHNESS;
	if (shine > 0.05) {
		vec3 h = normalize(VIEW + LIGHT);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 90.0) * shine * ATTENUATION * LIGHT_COLOR * 0.35;
	}
}
