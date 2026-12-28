shader_type canvas_item;
// Hollowoak Forest's ground, drawn whole from its tiles (scripts/forest/forest_view.gd): which ground lies where, their
// ragged meetings, the ways, the water, the rock with its faces, and the deep shade under thick trees. Worked out for each
// of the picture's own pixels (40 to a tile), so nothing has to be painted beforehand.
// The meetings are the art thread's rule (art/hollowoak-land-v1/HANDOFF.md): a field from 0 to 1 over some tiles, noise
// added, over one half. Stand-ins.

uniform vec2 tiles = vec2(290.0, 355.0);
uniform sampler2D soft_a : filter_linear;        // litter, fern, bog, thorn: 0 to 1, soft over some tiles
uniform sampler2D soft_b : filter_linear;        // moor, scorched, deep shade, how deep in rock (tiles / 4)
uniform sampler2D sharp : filter_linear;         // way, water, dug floor, rock
uniform sampler2D stone : filter_nearest;        // r: rock; g: the moor's grey rock
uniform sampler2D ores : filter_linear;          // (the same picture) b: iron, a: coal
uniform sampler2DArray ground : filter_nearest, repeat_enable;
uniform sampler2DArray face : filter_nearest, repeat_enable;
uniform sampler2D noise : filter_nearest, repeat_enable;

const float T = 40.0;
const float FACE = 64.0;
const int MOSS = 0, LITTER = 3, FERN = 5, BOG = 6, WATER = 7, THORN = 8, SINGED = 9, SCORCHED = 10, TRACK = 11, MOOR = 12, FLOOR_ = 13, TOP = 14;

vec4 grain(vec2 p) {
	return (texture(noise, (p + 0.5) / 512.0) * 255.0 - 128.0) / 40.0;
}

float rough(vec2 p) {
	vec4 n = grain(p);
	return n.r * 0.55 + n.g * 0.42 + n.b * 0.13;
}

vec3 of(int k, vec2 p) {
	return texture(ground, vec3((p + 0.5) / 512.0, float(k))).rgb;
}

// Is a pixel rock (r over 0.5), and which kind (g / 4)? The tiles' corners are rounded off, and the edge frayed; the noise is
// drawn out down the screen, so that neither a face's foot nor its sides are a comb.
vec2 stone_at(vec2 p) {
	vec4 n = grain(vec2(p.x, floor(p.y / 6.0)) + 91.0);
	float r = texture(sharp, (p + 0.5) / (tiles * T)).a + n.r * 0.05 + n.g * 0.045;
	vec2 at = clamp(floor(p / T), vec2(0.0), tiles - 1.0);
	float grey = texelFetch(stone, ivec2(at), 0).g;
	if (texelFetch(stone, ivec2(at), 0).r < 0.5) {       // (the edge lies on the open tile beside it: that one's rock)
		vec2 to = fract(p / T) - 0.5;
		vec2 by = abs(to.x) > abs(to.y) ? vec2(sign(to.x), 0.0) : vec2(0.0, sign(to.y));
		grey = texelFetch(stone, ivec2(clamp(at + by, vec2(0.0), tiles - 1.0)), 0).g;
	}
	vec2 ore = texture(ores, (p + 0.5) / (tiles * T)).ba + n.g * 0.09 + n.b * 0.03;
	float kind = grey > 0.5 ? 0.75 : (ore.y > 0.36 ? 0.5 : (ore.x > 0.36 ? 0.25 : 0.0));
	return vec2(r, kind);
}

// A field from 0 to 1 with `n` noise on it, near its edge only: none where it is all or nothing, so no specks far from it.
float frayed(float v, float n) {
	return v + n * min(8.0 * v * (1.0 - v), 1.0);
}

float water_at(vec2 p) {
	return frayed(texture(sharp, (p + 0.5) / (tiles * T)).g, rough(p + 300.0) * 0.24);
}

void fragment() {
	vec2 size = tiles * T;
	vec2 p = floor(UV * size);
	vec2 at = (p + 0.5) / size;
	float n = rough(p);
	vec4 a = texture(soft_a, at);
	vec4 b = texture(soft_b, at);
	vec4 s = texture(sharp, at);
	// The forest floor, one of three mosses by slow noise, and over it each other ground where it is more than half.
	float q = grain(floor(p * 0.45) + 17.0).r + grain(p + 60.0).b * 0.15;
	vec3 c = of(q > 0.45 ? MOSS + 1 : (q < -0.55 ? MOSS + 2 : MOSS), p);
	if (frayed(a.r, n * 0.34) > 0.5) { c = of(q > 0.2 ? LITTER + 1 : LITTER, p); }
	if (frayed(a.g, rough(p + 111.0) * 0.34) > 0.5) { c = of(FERN, p); }
	if (frayed(a.a, rough(p + 222.0) * 0.34) > 0.5) { c = of(THORN, p); }
	if (frayed(a.b, rough(p + 333.0) * 0.34) > 0.5) { c = of(BOG, p); }
	if (b.r + n * 0.13 > 0.5) { c = of(MOOR, p); }
	if (b.g + n * 0.12 > 0.34) { c = of(SINGED, p); }
	if (b.g + n * 0.12 > 0.62) { c = of(SCORCHED, p); }
	if (s.r + n * 0.15 > 0.42) {
		c = of(TRACK, p);
		if (texture(sharp, at - vec2(0.0, 1.0) / size).r + rough(p - vec2(0.0, 1.0)) * 0.15 <= 0.42) { c *= 0.86; }
	}
	if (s.b + n * 0.05 > 0.5) { c = of(FLOOR_, p); }
	float w = water_at(p);
	if (w > 0.5) {
		c = of(WATER, p);
		if (water_at(p - vec2(0.0, 2.0)) <= 0.5) { c *= 0.62; }
	} else if (max(max(water_at(p + vec2(3.0, 0.0)), water_at(p - vec2(3.0, 0.0))), max(water_at(p + vec2(0.0, 3.0)), water_at(p - vec2(0.0, 3.0)))) > 0.5) {
		c *= 0.72;
	}
	vec2 r = stone_at(p);
	bool is_rock = r.r > 0.5;
	if (is_rock) {
		// A face where open ground lies less than FACE pixels in front of it, else the top, which goes dark with its depth.
		float d = -1.0;
		vec2 at_foot = r;
		for (int j = 1; j <= 8; j++) {
			vec2 ahead = stone_at(p + vec2(0.0, float(j) * 8.0));
			if (ahead.r <= 0.5) {
				d = float(j) * 8.0;
				break;
			}
			at_foot = ahead;
		}
		if (d > 0.0) {
			for (int j = 1; j < 8; j++) {
				if (stone_at(p + vec2(0.0, d - 1.0)).r > 0.5) { break; }
				d -= 1.0;
			}
			at_foot = stone_at(p + vec2(0.0, d - 1.0));      // (one ore the whole height of the wall)
			c = texture(face, vec3((p.x + 0.5) / 512.0, (FACE - d + 0.5) / FACE, floor(at_foot.g * 4.0 + 0.5))).rgb;
			// Its top eight rows, and as many beside rock that goes on, melt into the top behind (as the Highlands' do).
			float lip = FACE - d;
			for (int j = 6; j > 0; j -= 2) {
				if (float(j) < lip && (stone_at(p + vec2(float(j), FACE)).r > 0.5 || stone_at(p + vec2(-float(j), FACE)).r > 0.5)) { lip = float(j); }
			}
			if (lip < 8.0) {
				float k = 0.55 + floor(clamp(lip / 8.0 + ((grain(p).a * 40.0 + 128.0) / 255.0 - 0.5) * 0.14, 0.0, 1.0) * 4.0) / 4.0 * 0.45;
				c = mix(of(TOP + int(floor(r.g * 4.0 + 0.5)), p), c, k);
			}
		} else {
			c = of(TOP + int(floor(r.g * 4.0 + 0.5)), p);
			float deep = b.a * 4.0 * T;
			float lit = clamp(1.0 - (deep - 34.0) / 62.0, 0.0, 1.0);
			lit = floor(lit * 8.0 + (grain(p).a * 40.0 + 128.0) / 255.0) / 8.0;
			c = mix(vec3(7.0, 6.0, 9.0) / 255.0, c, clamp(lit, 0.0, 1.0));
		}
	} else if (stone_at(p - vec2(0.0, 6.0)).r > 0.5) {
		c *= 0.66;                                  // (the shade at a rock's foot)
	}
	// Deep shade: about half as bright at its deepest, in ten fine steps, a few small patches of sun let through.
	float f = clamp(b.b + grain(p + 40.0).r * 0.07 * step(0.05, b.b) + grain(p + 80.0).g * 0.04 * step(0.05, b.b), 0.0, 1.0);
	float sun = clamp(grain(floor(p * 1.3) + 200.0).g - 1.55, 0.0, 0.8) * 0.55 * step(0.2, f);
	f = floor(clamp(f - sun, 0.0, 1.0) * 10.0 + (grain(p).a * 40.0 + 128.0) / 255.0 * 0.95) / 10.0;
	if (!is_rock) { c *= 1.0 - clamp(f, 0.0, 1.0) * vec3(0.56, 0.50, 0.46); }
	COLOR = vec4(c, 1.0);
}
