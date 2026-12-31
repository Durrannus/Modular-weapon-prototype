shader_type canvas_item;
// Hollowoak Forest's ground, drawn whole from its tiles (scripts/forest/forest_view.gd): which ground lies where, their
// ragged meetings, the ways, the water, the rock with its faces, and the deep shade under thick trees. Worked out for each
// of the picture's own pixels (40 to a tile), so nothing has to be painted beforehand.
// The meetings are the art thread's rule (art/hollowoak-land-v1/HANDOFF.md): a field from 0 to 1 over some tiles, noise
// added, over one half. Stand-ins.

#include "res://shaders/light_ways.gdshaderinc"

uniform vec2 land = vec2(290.0, 355.0);          // its size, in tiles
uniform sampler2D soft_a : filter_linear;        // litter, fern, bog, thorn: 0 to 1, soft over some tiles
uniform sampler2D soft_b : filter_linear;        // moor, scorched, deep shade, how deep in rock (tiles / 4)
uniform sampler2D sharp : filter_linear;         // way, water, dug floor, rock
uniform sampler2D stone : filter_nearest;        // r: rock; g: the moor's grey rock
uniform sampler2D ores : filter_linear;          // (the same picture) b: iron, a: coal
uniform sampler2DArray ground : filter_nearest, repeat_enable;
uniform sampler2DArray face : filter_nearest, repeat_enable;
uniform sampler2D noise : filter_nearest, repeat_enable;
uniform vec2 laid_from = vec2(0.0);              // where its corner lies in the 512 px paintings: they go on from the Highlands' without a step
uniform float seam = 0.0;                        // tiles in from the Highlands' chunks where it gives way to their own picture of the same ground (0: it lies alone)
uniform sampler2D off_them : filter_linear;      // how far in from those a tile lies (world_shape.gd `seam_at`), of 12 tiles

uniform vec3 black = vec3(0.0275, 0.0235, 0.0353);  // rock so deep that there is nothing to see

// PART OF A WORLD (`parted`): the ground is drawn a chunk at a time, each with the light that lies on it, by the Highlands'
// rules and their numbers (highlands_light.gdshader; land_view.gd tells every chunk). The deep shade under the trees is
// part of the dark there: a torch lifts it. Alone, in the lab, the forest is drawn whole and has daylight.
uniform bool parted = false;
uniform vec2 corner = vec2(0.0);                 // the forest's own top left (the pictures' pixels, on the world)
uniform vec2 origin = vec2(0.0);                 // the chunk's (the map's pixels, on the world)
uniform int lamp_n = 0;
uniform vec4 lamps[64];
uniform bool sorted = false;
uniform ivec4 near[64];
uniform int player_n = 0;
uniform vec4 players[4];
uniform vec4 faint = vec4(0.0);
uniform float night = 0.0;
uniform vec3 deep_col = vec3(0.30, 0.30, 0.44);
uniform vec3 night_col = vec3(0.46, 0.46, 0.72);
uniform vec3 fire_warm = vec3(1.10, 0.90, 0.70);
uniform float player_reach = 46.0;
uniform float player_light = 0.42;

const vec3 COOLTINT = vec3(0.62, 0.66, 1.0);
const vec3 SIGHT = vec3(0.88, 0.93, 1.0);
const float T = 40.0;
const float FACE = 64.0;
const float EDGE = 0.18;         // the noise at an edge of rock is never more than 0.32 either way
const float BLACK = 2.6;         // tiles into rock past which its top is black: no face reaches so far in, either
const int MOSS = 0, LITTER = 3, FERN = 5, BOG = 6, WATER = 7, THORN = 8, SINGED = 9, SCORCHED = 10, TRACK = 11, MOOR = 12, FLOOR_ = 13, TOP = 14;

vec4 grain(vec2 p) {
	return (texture(noise, (p + laid_from + 0.5) / 512.0) * 255.0 - 128.0) / 40.0;
}

float rough(vec2 p) {
	vec4 n = grain(p);
	return n.r * 0.55 + n.g * 0.42 + n.b * 0.13;
}

vec3 of(int k, vec2 p) {
	return texture(ground, vec3((p + laid_from + 0.5) / 512.0, float(k))).rgb;
}

// A smooth noise, -1 to 1: one number to every `cell` pixels, and between them eased.
float eased(vec2 p, float cell) {
	vec2 q = p / cell + 7.5;
	vec2 i = floor(q);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), q - i);
	float w = mix(mix(grain(i).a, grain(i + vec2(1.0, 0.0)).a, f.x), mix(grain(i + vec2(0.0, 1.0)).a, grain(i + vec2(1.0, 1.0)).a, f.x), f.y);
	return clamp(w * 0.42, -1.0, 1.0);
}

// The sides of a way somebody has dug wander, up to WANDER pixels in and out, so that none is ruled: what is added to the
// rock there. `dug` is how much of the ground is dug floor: half at such a side, and nothing is added away from one.
const float WANDER = 8.5;

float wander(vec2 p, float dug) {
	if (dug <= 0.0 || dug >= 1.0) { return 0.0; }
	// (A slow bulge, and small bumps that come and go with it: evenly spaced bumps look scalloped.)
	float slow = eased(p + 230.0, 52.0);
	float w = slow * 0.55 + eased(p, 19.0) * (0.25 + 0.2 * slow);
	return w * WANDER / T * 4.0 * dug * (1.0 - dug);
}

// Is a pixel rock (over 0.5)? The tiles' corners are rounded off, and the edge frayed; the noise is drawn out down the
// screen, so that neither a face's foot nor its sides are a comb.
float rock_at(vec2 p) {
	vec4 n = grain(vec2(p.x, floor(p.y / 6.0)) + 91.0);
	vec4 s = texture(sharp, (p + 0.5) / (land * T));
	return s.a + n.r * 0.05 + n.g * 0.045 + wander(p, s.b);
}

// Which kind of rock a pixel is of: 0, 1 iron, 2 coal, 3 the moor's grey.
float kind_at(vec2 p) {
	vec4 n = grain(vec2(p.x, floor(p.y / 6.0)) + 91.0);
	vec2 at = clamp(floor(p / T), vec2(0.0), land - 1.0);
	float grey = texelFetch(stone, ivec2(at), 0).g;
	if (texelFetch(stone, ivec2(at), 0).r < 0.5) {       // (the edge lies on the open tile beside it: that one's rock)
		vec2 to = fract(p / T) - 0.5;
		vec2 by = abs(to.x) > abs(to.y) ? vec2(sign(to.x), 0.0) : vec2(0.0, sign(to.y));
		grey = texelFetch(stone, ivec2(clamp(at + by, vec2(0.0), land - 1.0)), 0).g;
	}
	vec2 ore = texture(ores, (p + 0.5) / (land * T)).ba + n.g * 0.09 + n.b * 0.03;
	return grey > 0.5 ? 3.0 : (ore.y > 0.36 ? 2.0 : (ore.x > 0.36 ? 1.0 : 0.0));
}

// A field from 0 to 1 with `n` noise on it, near its edge only: none where it is all or nothing, so no specks far from it.
float frayed(float v, float n) {
	return v + n * min(8.0 * v * (1.0 - v), 1.0);
}

float water_at(vec2 p) {
	return frayed(texture(sharp, (p + 0.5) / (land * T)).g, rough(p + 300.0) * 0.24);
}

// The brightest light that comes to a pixel (x; y: how much of it is a lamp's or a carried torch's, whose warmth lies in a dug floor;
// z: 1 a fire's own light). `q`: the pixel's middle (the map's pixels, from the chunk's top left); `up`: how far up a wall's
// face it is (our pixels; 0: no face).
vec3 lights(vec2 q, vec2 w, float up) {
	int jx = int(mod(w.x + 2.0, 4.0)) + int(mod(w.y + 1.0, 4.0)) * 4;
	int jy = int(mod(w.y + 3.0, 4.0)) + int(mod(w.x, 4.0)) * 4;
	vec2 jit = (vec2(BAYER[jx], BAYER[jy]) / 15.0 - 0.5) * 2.0 * SHADOW_SOFT;
	float climb = up > 0.0 ? clamp(1.0 - max(up - 25.0, 0.0) / 35.0, 0.0, 1.0) : 0.0;
	vec2 foot = up > 0.0 ? q + vec2(0.0, up / 2.5 + FOOT_OUT) + jit : q;
	float t = dither_at(w);
	vec3 most = vec3(0.0);
	ivec4 list = ivec4(-1);
	if (sorted) {
		ivec2 sq = clamp(ivec2(q) / 32, ivec2(0), ivec2(7));
		list = near[sq.y * 8 + sq.x];
	}
	for (int i = 0; i < (sorted ? min(lamp_n, 16) : lamp_n); i++) {
		int which = sorted ? (list[i >> 2] >> ((i & 3) * 8)) & 255 : i;
		if (which == 255) { break; }
		vec4 l = lamps[which];
		float fire = l.w >= 2.0 ? 1.0 : 0.0;
		float s = l.w - 2.0 * fire;
		vec2 d = q - l.xy;
		d.y *= 1.3;
		float dd = length(d) / l.z;
		if (dd >= RIM) { continue; }
		float c = pool_share(dd, LAMP_FULL);
		if (c * s <= most.x) { continue; }
		vec2 from = out_of_rock(l.xy);
		float r = reaches(from, q, jit, true);
		if (climb > r) { r = max(r, climb * at_foot(from, foot)); }
		float lv = in_steps(c * r, t) * s;
		if (lv > most.x) { most = vec3(lv, fire > 0.5 ? most.y : lv, fire); }
	}
	if (carried_n > 0) {
		float lv = by_hand(origin, q, foot, climb, jit, t, most.x);
		if (lv > most.x) { most = vec3(lv, lv, 0.0); }
	}
	float much = faint.w > 0.0 ? faint.w * smoothstep(0.0, 1.0, clamp((1.0 - distance(origin + q, faint.xy) / faint.z) / 0.15, 0.0, 1.0)) : 0.0;
	if (much > 0.0) {
		much *= max(reaches(vec2(0.0), q, vec2(0.0), false), climb);
		most.xy += (1.0 - most.xy) * much;
	}
	return most;
}

// Colour `c` in the light of where it is. `shade`: how much of each colour the trees above let through; `of_rock`: a rock's top or face.
vec3 in_light(vec3 c, vec3 shade, vec2 hi, float up, bool of_rock) {
	vec2 q = (hi + 0.5) / 2.5;
	vec2 w = origin * 2.5 + hi;
	vec2 at = q / 16.0 - 0.5 + PADT;
	vec2 f = fract(at);
	ivec2 a = clamp(ivec2(floor(at)), ivec2(0), ivec2(30));
	float under = mix(mix(texelFetch(tiles, a, 0).r, texelFetch(tiles, a + ivec2(1, 0), 0).r, f.x), mix(texelFetch(tiles, a + ivec2(0, 1), 0).r, texelFetch(tiles, a + ivec2(1, 1), 0).r, f.x), f.y);
	vec3 away = mix(mix(vec3(1.0), night_col, night), deep_col, dark_steps(under, w));
	float dim = clamp((1.0 - (away.r + away.g + away.b) / 3.0) / 0.55, 0.0, 1.0);
	if (of_rock && up <= 0.0) { away *= mix(1.0, 0.75, night); }
	vec3 got = lights(q, w, up);
	if (got.y > 0.0) {
		vec3 mul;
		vec3 add;
		laid(got.y, of_rock, mul, add);
		float share = of_rock ? (up > 0.0 ? clamp(1.0 - (up - 8.0) / 56.0, 0.0, 1.0) * floor_share(q + vec2(0.0, up / 2.5 + FOOT_OUT)) : min(floor_share(q) * 2.0, 1.0)) : floor_share(q);
		c = min(mix(c, c * mul + add, share), vec3(1.0));
	}
	vec3 warm = got.z > 0.5 ? fire_warm : lamp_warm;
	float need = smoothstep(0.2, 0.75, under);
	for (int i = 0; i < player_n && need > 0.0; i++) {
		vec2 d = origin + q - players[i].xy;
		d.y *= 1.3;
		float dd = length(d) / player_reach;
		if (dd >= RIM) { continue; }
		float lv = in_steps(pool_share(dd, 0.12) * max(reaches(vec2(0.0), q, vec2(0.0), false), up > 0.0 ? 1.0 : 0.0) * need, dither_at(w)) * player_light;
		if (lv > got.x) {
			got.x = lv;
			warm = SIGHT;
		}
	}
	float k = 0.45 * dim;
	float lum = dot(c, vec3(0.30, 0.59, 0.11));
	return mix((c * away * (1.0 - k) + lum * away * COOLTINT * k * 1.15) * shade, min(c * warm, vec3(1.0)), got.x);
}

// Is a pixel the top of rock, with no open ground so near in front of it that it is a face?
bool on_top(vec2 p) {
	for (int j = 0; j <= 8; j++) {
		if (rock_at(p + vec2(0.0, float(j) * 8.0)) <= 0.5) { return false; }
	}
	return true;
}

void fragment() {
	vec2 size = land * T;
	vec2 hi = floor(UV * 640.0);
	vec2 p = parted ? origin * 2.5 + hi - corner : floor(UV * size);
	float from_them = seam > 0.0 ? texture(off_them, (p + 0.5) / size).r * 12.0 : 12.0;
	bool gone = false;          // (clear at the end, not `discard`: with that in it, all of this took twice as long to draw)
	if (from_them < 11.95) {
		float over = seam - from_them + clamp((rough(p + 440.0) + eased(p, 90.0) * 2.0) * 0.95, -2.9, 2.9);     // (tiles over to the Highlands' side)
		if (abs(over) < 2.5 && on_top(p)) { over += dither_at(p) * 5.0 - 2.5; }    // (their tops of rock go dark otherwise: one goes over into the other)
		gone = over > 0.0;
	}
	vec2 at = (p + 0.5) / size;
	float n = rough(p);
	vec4 a = texture(soft_a, at);
	vec4 b = texture(soft_b, at);
	vec4 s = texture(sharp, at);
	// The forest floor, one of three mosses by slow noise, and over it each other ground where it is more than half.
	float q = grain(floor(p * 0.45) + 17.0).r + grain(p + 60.0).b * 0.15;
	vec3 c = of(q > 0.45 ? MOSS + 1 : (q < -0.55 ? MOSS + 2 : MOSS), p);
	if (frayed(a.r, n * 0.34) > 0.5) { c = of(q > 0.2 ? LITTER + 1 : LITTER, p); }
	// (Where there is none of a ground its edge is not asked after: most of the picture is one ground.)
	if (a.g > 0.0 && frayed(a.g, rough(p + 111.0) * 0.34) > 0.5) { c = of(FERN, p); }
	if (a.a > 0.0 && frayed(a.a, rough(p + 222.0) * 0.34) > 0.5) { c = of(THORN, p); }
	if (a.b > 0.0 && frayed(a.b, rough(p + 333.0) * 0.34) > 0.5) { c = of(BOG, p); }
	if (b.r + n * 0.13 > 0.5) { c = of(MOOR, p); }
	if (b.g + n * 0.12 > 0.34) { c = of(SINGED, p); }
	if (b.g + n * 0.12 > 0.62) { c = of(SCORCHED, p); }
	// (On the moor of a world a way is worn as raggedly as the Highlands' that it goes on from.)
	float worn = seam > 0.0 ? mix(0.15, 0.36, b.r) : 0.15;
	if (frayed(s.r, n * worn) > 0.42) {
		c = of(TRACK, p);
		if (frayed(texture(sharp, at - vec2(0.0, 1.0) / size).r, rough(p - vec2(0.0, 1.0)) * worn) <= 0.42) { c *= 0.86; }
		if (seam > 0.0) { c *= mix(1.0, 1.07, b.r); }    // (and as dry)
	}
	// (Of what is not rock, more than half: so the floor goes with the rock's side, however that wanders.)
	if (s.b > 0.0 && s.b / max(1.0 - s.a, 0.02) + n * 0.16 > 0.5) {
		c = of(FLOOR_, p) * vec3(1.10, 1.03, 0.92);  // (warmer than the Highlands', as the hills' stone is)
		c *= 1.0 - 0.42 * smoothstep(0.06, 0.5, s.a + wander(p, s.b));  // (and dim along its walls)
	}
	if (s.g > 0.05) {
		float w = water_at(p);
		if (w > 0.5) {
			c = of(WATER, p);
			if (water_at(p - vec2(0.0, 2.0)) <= 0.5) { c *= 0.62; }
		} else if (max(max(water_at(p + vec2(3.0, 0.0)), water_at(p - vec2(3.0, 0.0))), max(water_at(p + vec2(0.0, 3.0)), water_at(p - vec2(0.0, 3.0)))) > 0.5) {
			c *= 0.72;
		}
	}
	// (Only an edge is worked out closely.)
	float up = 0.0;                                   // how far up a face this is
	bool is_rock = s.a > EDGE && (s.a > 1.0 - EDGE || rock_at(p) > 0.5);
	float in_rock = b.a * 4.0;                       // tiles
	if (is_rock && in_rock > BLACK) {
		c = black;
	} else if (is_rock) {
		// A face where open ground lies less than FACE pixels in front of it, else the top, which goes dark with its depth.
		float d = -1.0;
		for (int j = 1; j <= 8; j++) {
			if (rock_at(p + vec2(0.0, float(j) * 8.0)) <= 0.5) {
				d = float(j) * 8.0;
				break;
			}
		}
		if (d > 0.0) {
			for (float by = 4.0; by >= 1.0; by *= 0.5) {      // (its very foot, halving)
				if (rock_at(p + vec2(0.0, d - by)) <= 0.5) { d -= by; }
			}
			up = d;
			// (One ore the whole height of the wall, but for its sides, which wander a little: asked well inside the rock, for its foot wanders too.)
			vec2 foot = p + vec2(0.0, d - 16.0);
			vec2 ore = texture(ores, (foot + 0.5) / size).ba;
			if (ore.x + ore.y > 0.0) { foot.x += eased(p + 500.0, 19.0) * 8.0; }
			c = texture(face, vec3((p.x + laid_from.x + 0.5) / 512.0, (FACE - d + 0.5) / FACE, kind_at(foot))).rgb;
			// Its top eight rows, and as many beside rock that goes on, melt into the top behind (as the Highlands' do).
			float lip = FACE - d;
			for (int j = 6; j > 0; j -= 2) {
				if (float(j) < lip && (rock_at(p + vec2(float(j), FACE)) > 0.5 || rock_at(p + vec2(-float(j), FACE)) > 0.5)) { lip = float(j); }
			}
			if (lip < 8.0) {
				float k = 0.55 + floor(clamp(lip / 8.0 + ((grain(p).a * 40.0 + 128.0) / 255.0 - 0.5) * 0.14, 0.0, 1.0) * 4.0) / 4.0 * 0.45;
				c = mix(of(TOP + int(kind_at(p) + 0.5), p), c, k);
			}
		} else {
			c = of(TOP + int(kind_at(p) + 0.5), p);
			float lit = clamp(1.0 - (in_rock * T - 34.0) / 62.0, 0.0, 1.0);
			lit = floor(lit * 8.0 + (grain(p).a * 40.0 + 128.0) / 255.0) / 8.0;
			c = mix(black, c, clamp(lit, 0.0, 1.0));
		}
	} else if (texture(sharp, at - vec2(0.0, 6.0) / size).a > EDGE && rock_at(p - vec2(0.0, 6.0)) > 0.5) {
		c *= 0.66;                                  // (the shade at a rock's foot)
	}
	// Deep shade: about half as bright at its deepest, in ten fine steps, a few small patches of sun let through.
	float f = clamp(b.b + grain(p + 40.0).r * 0.07 * step(0.05, b.b) + grain(p + 80.0).g * 0.04 * step(0.05, b.b), 0.0, 1.0);
	float sun = clamp(grain(floor(p * 1.3) + 200.0).g - 1.55, 0.0, 0.8) * 0.55 * step(0.2, f);
	f = floor(clamp(f - sun, 0.0, 1.0) * 10.0 + (grain(p).a * 40.0 + 128.0) / 255.0 * 0.95) / 10.0;
	vec3 shade = 1.0 - clamp(f, 0.0, 1.0) * vec3(0.56, 0.50, 0.46);
	if (parted) {
		c = p.x < 0.0 || p.y < 0.0 || p.x >= size.x ? black : (is_rock && in_rock > BLACK ? c : in_light(c, shade, hi, up, is_rock));
	} else {
		c *= shade;
	}
	COLOR = vec4(c, gone ? 0.0 : 1.0);
}
