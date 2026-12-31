// WHAT EVERY LIGHT ON THE LAND GOES BY, shared by the land's own picture (highlands_light.gdshader) and by what is laid over
// it (den_floor.gdshader): what stops a light on its way, how a pool fades and is dithered, and the lights people carry.
// (All of it was in highlands_light.gdshader until version 173. LandLight has the same sums for whoever stands in a light.)

// 32 x 32 tiles round the chunk (8 each side): r how dark, g the rock (0 open; 0.5 a rock with open ground south of
// it, whose lower part is its lit face; 1 the rock's top all through), b how deep in the snow, a 0 a built wall.
uniform sampler2D tiles : filter_nearest;
uniform float ring_soft = 1.0;          // 0: the hard rings of version 68; 1: neighbouring steps dithered right into each other; 2: further
uniform float ring_steps = 6.0;         // how many steps a pool has when soft
uniform vec3 lamp_warm = vec3(1.0, 0.96, 0.88);
uniform int carried_n = 0;              // the torches and lanterns in people's hands (version 173) ...
uniform vec4 carried[4];                // ... x, y (at their feet, art pixels on the map), reach, strength

const float PADT = 8.0;
const float RIM = 1.05;                 // where a soft pool's light runs out (a share of its reach)
const float FADE = 0.85;                // (a touch under a straight line, so the pool reaches about as far as the rings did)
const float BLOCK_FADE = 14.0;           // version 137: map pixels a painted pool fades over past a rock's top in its way
                                        // (version 138: over this much ROCK on the way from the light, see rock_between)
const float WALL_FREE = 5.0;            // a built wall's bar stands in the middle of its tile: a light comes to it whole ...
const float WALL_FADE = 5.5;            // ... and dies away across it (LandLight has both; the grass outside stays dark)
const float BLOCK_FREE = 3.0;           // ... after this much of it
const float BLOCK_OUT = 8.0;            // a point this far inside a tile of rock is taken as the open tile's beside it
const float SHADOW_SOFT = 6.0;          // a shadow's edge is dithered over this far each side (map pixels), never a hard line
const float SOAK = 16.0;                // light soaks this far into rock from the open ground beside it (map pixels: a tile)
const float FOOT_OUT = 4.0;             // a face's foot is looked at this far out from the wall (map pixels)
const float LAMP_FULL = 0.42;           // out to here a lamp's pool is at its brightest (the old inner ring)...
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

// Is this tile (counted from the chunk's first) rock? (The painted look: every tile of rock stops light.)
bool rock_tile(ivec2 t) {
	return texelFetch(tiles, clamp(t + ivec2(8), ivec2(0), ivec2(31)), 0).g > 0.25;
}

// What in this tile stops light: x rock, y a wall or a shut door somebody built (its alpha is 0: build.gd `_stops_in`).
vec2 stops(ivec2 t) {
	vec4 v = texelFetch(tiles, clamp(t + ivec2(8), ivec2(0), ivec2(31)), 0);
	return vec2(v.g > 0.25 ? 1.0 : 0.0, v.a < 0.5 ? 1.0 : 0.0);
}

// How much rock (x) and built wall (y; map pixels) lies on the straight way from a to b (the chunk's own pixels): the way is walked tile
// by tile, so it is exact and changes smoothly as either end moves. Version 138 (Darren: "we don't want it to be cut
// off like the lantern was. We want to keep that for all lighting"): a light is no longer blocked or not, with a hard
// line where the answer changes; it is let through less the more rock is in its way, so the shadow of a corner has
// a soft edge and a light dies away into a wall.
vec2 rock_between(vec2 a, vec2 b) {
	vec2 d = b - a;
	float len = length(d);
	if (len < 0.01) {
		return vec2(0.0);
	}
	vec2 dir = d / len;
	ivec2 t = ivec2(floor(a / 16.0));
	ivec2 st = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
	vec2 per = vec2(abs(dir.x) > 0.00001 ? 16.0 / abs(dir.x) : 1.0e9, abs(dir.y) > 0.00001 ? 16.0 / abs(dir.y) : 1.0e9);
	vec2 edge = vec2(dir.x >= 0.0 ? (float(t.x) + 1.0) * 16.0 - a.x : a.x - float(t.x) * 16.0,
			dir.y >= 0.0 ? (float(t.y) + 1.0) * 16.0 - a.y : a.y - float(t.y) * 16.0);
	vec2 nxt = edge / 16.0 * per;       // how far along the way the next line of tiles is, each way
	float at = 0.0;
	vec2 rock = vec2(0.0);
	for (int n = 0; n < 28; n++) {
		float to = min(min(nxt.x, nxt.y), len);
		rock += (to - at) * stops(t);
		if (to >= len) {
			break;
		}
		at = to;
		if (nxt.x < nxt.y) {
			t.x += st.x;
			nxt.x += per.x;
		} else {
			t.y += st.y;
			nxt.y += per.y;
		}
	}
	return rock;
}

// A point in a tile of rock, moved just out into the nearest open tile beside it (if one is within BLOCK_OUT): a
// light's way is measured to open ground, so a light skimming along a wall's foot is not stopped by the wall's own
// tiles in a straight line (version 138).
vec2 out_of_rock(vec2 q) {
	ivec2 t = ivec2(floor(q / 16.0));
	if (!rock_tile(t)) {
		return q;
	}
	vec2 f = q - vec2(t) * 16.0;
	float best = BLOCK_OUT;
	vec2 r = q;
	if (16.0 - f.y <= best && !rock_tile(t + ivec2(0, 1))) {
		best = 16.0 - f.y;
		r = vec2(q.x, (float(t.y) + 1.0) * 16.0 + 0.5);
	}
	if (f.y <= best && !rock_tile(t + ivec2(0, -1))) {
		best = f.y;
		r = vec2(q.x, float(t.y) * 16.0 - 0.5);
	}
	if (f.x <= best && !rock_tile(t + ivec2(-1, 0))) {
		best = f.x;
		r = vec2(float(t.x) * 16.0 - 0.5, q.y);
	}
	if (16.0 - f.x <= best && !rock_tile(t + ivec2(1, 0))) {
		best = 16.0 - f.x;
		r = vec2((float(t.x) + 1.0) * 16.0 + 0.5, q.y);
	}
	return r;
}

// How much of a light gets past the rock and the walls on its way from `from` to `at` (1 all of it, 0 none). `jit` moves
// where the way is measured to, for the dither (see `reaches`); it never carries light out past a built wall (the second
// walk, to the point itself, is only made for the points in a wall's own shadow edge).
float past_rock(vec2 from, vec2 at, vec2 jit) {
	vec2 by = rock_between(from, out_of_rock(at + jit));
	if (by.y > 0.0 && by.y < WALL_FREE + WALL_FADE) {
		by.y = max(by.y, rock_between(from, at).y);
	}
	return clamp(1.0 - max(by.x - BLOCK_FREE, 0.0) / BLOCK_FADE, 0.0, 1.0) * clamp(1.0 - (by.y - WALL_FREE) / WALL_FADE, 0.0, 1.0);
}

// One open side (or corner) of a tile of rock, `d` from the point, and the light that lies on the ground at `at` there:
// added to `got` (x the light, weighed; y the weights; z how deep in the nearest side is, 1 at its edge). The nearer a
// side, the more it counts, all of it on its very edge and nothing SOAK away: so at every edge of the tile the light is
// just that of the ground across it. (Until version 173 the brightest side won: where a lit rock corner has its other
// side in shadow, the light stopped in a straight line along the tile's edge there.)
void soak(inout vec3 got, float d, vec2 from, vec2 at, vec2 jit, bool ways) {
	float k = 1.0 - d / SOAK;
	if (k > 0.0) {
		float much = k / max(d, 0.01);
		got += vec3(much * (ways ? past_rock(from, at, jit) : 1.0), much, 0.0);
		got.z = max(got.z, k);
	}
}

// What soaks into point p of tile t, a tile of rock, from every open side and corner of it (as `soak` adds it up).
vec3 soaked(ivec2 t, vec2 from, vec2 p, vec2 jit, bool ways) {
	vec2 o = vec2(t) * 16.0;
	vec2 f = p - o;
	bool n = rock_tile(t + ivec2(0, -1));
	bool s = rock_tile(t + ivec2(0, 1));
	bool w = rock_tile(t + ivec2(-1, 0));
	bool e = rock_tile(t + ivec2(1, 0));
	vec3 got = vec3(0.0);
	if (!s) {
		soak(got, 16.0 - f.y, from, vec2(p.x, o.y + 17.0), jit, ways);
	}
	if (!n) {
		soak(got, f.y, from, vec2(p.x, o.y - 1.0), jit, ways);
	}
	if (!w) {
		soak(got, f.x, from, vec2(o.x - 1.0, p.y), jit, ways);
	}
	if (!e) {
		soak(got, 16.0 - f.x, from, vec2(o.x + 17.0, p.y), jit, ways);
	}
	// A corner: the open tile cornerwise, where both tiles beside it are rock.
	if (n && e && !rock_tile(t + ivec2(1, -1))) {
		soak(got, length(vec2(16.0 - f.x, f.y)), from, o + vec2(17.0, -1.0), jit, ways);
	}
	if (n && w && !rock_tile(t + ivec2(-1, -1))) {
		soak(got, length(f), from, o + vec2(-1.0, -1.0), jit, ways);
	}
	if (s && e && !rock_tile(t + ivec2(1, 1))) {
		soak(got, length(vec2(16.0 - f.x, 16.0 - f.y)), from, o + vec2(17.0, 17.0), jit, ways);
	}
	if (s && w && !rock_tile(t + ivec2(-1, 1))) {
		soak(got, length(vec2(f.x, 16.0 - f.y)), from, o + vec2(-1.0, 17.0), jit, ways);
	}
	return got;
}

// THE PAINTED LOOK'S RULE FOR EVERY LIGHT (version 138; Darren: "we don't want it to be cut off like the lantern
// was. We want to keep that for all lighting"). How much of a light standing at `from` reaches point p (1 all, 0
// none), by the rock about. It goes by where p is, so it changes smoothly from pixel to pixel:
//   on open ground: what gets past the rock on the straight way there;
//   in a tile of rock: the light of the open ground beside that tile, soaking in from each open side (and corner)
//     and gone SOAK in, so it fades across the last tile and is nothing at the far edge; between two open sides it goes
//     over from the light of one to the light of the other (`soak`).
// (A painted face also takes the light at its own foot, up the wall: the fragment's `climb`.)
// `jit` moves where each way is measured to (the 4 x 4 dither's places within SHADOW_SOFT), so a shadow's edge is
// dithered out like a pool's own steps. `ways` false: a light that rock does not stop (the small one you carry).
float reaches(vec2 from, vec2 p, vec2 jit, bool ways) {
	ivec2 t = ivec2(floor(p / 16.0));
	if (!rock_tile(t)) {
		return ways ? past_rock(from, p, jit) : 1.0;
	}
	vec3 got = soaked(t, from, p, jit, ways);
	return got.y > 0.0 ? got.z * got.x / got.y : 0.0;
}

// How much of a light reaches the ground at a face's own painted foot, q. The painted foot runs a little inside its tile
// of rock: there it is the light of the open sides about it, whole up to half a tile in. (Until version 173 it was the
// light of the nearest side alone, so round a lit corner the face went dark in one straight line, where the other side
// came nearer.)
float at_foot(vec2 from, vec2 q) {
	ivec2 t = ivec2(floor(q / 16.0));
	if (!rock_tile(t)) {
		return past_rock(from, q, vec2(0.0));
	}
	vec3 got = soaked(t, from, q, vec2(0.0), true);
	return got.y > 0.0 ? min(got.z * 2.0, 1.0) * got.x / got.y : 0.0;
}

// How much of a pool reaches a point dd out (a share of its reach) when the rings are soft (version 78): all of it out to
// `full`, then less and less (a touch under a straight line: FADE) down to nothing at RIM, in ring_steps steps; the
// map's pixels (w) take the step above or below by a 4 x 4 ordered dither, as much as ring_soft says. As LandLight.pool.
float pool_share(float dd, float full) {
	return pow(clamp((RIM - dd) / (RIM - full), 0.0, 1.0), FADE);
}

// The step this pixel (w) takes of two, by the 4 x 4 dither: asked once a pixel, for every light on it (`in_steps`).
float dither_at(vec2 w) {
	int i = int(mod(w.x, 4.0)) + int(mod(w.y, 4.0)) * 4;
	return 0.5 + ((BAYER[i] + 0.5) / 16.0 - 0.5) * ring_soft;
}

// A share of light (0 to 1) in ring_steps steps, dithered into each other on our pixels (t: `dither_at`).
float in_steps(float c, float t) {
	float n = max(ring_steps, 1.0);
	return clamp(floor(c * n + t), 0.0, n) / n;
}

// The torches and lanterns in people's hands (version 173, Darren: "The torch in hand needs to be lit as a portable light
// source"): each a pool as one that stands there, by the same rule, moving with its bearer. The dither lies on the land (t),
// so nothing crawls. p: the point (the chunk's own pixels), foot and climb a painted face's (0 elsewhere); `least`: what is
// there already, under which nothing need be asked.
float by_hand(vec2 origin_at, vec2 p, vec2 foot, float climb, vec2 jit, float t, float least) {
	float most = 0.0;
	for (int i = 0; i < carried_n; i++) {
		vec4 l = carried[i];
		vec2 at = l.xy - origin_at;
		vec2 d = p - at;
		d.y *= 1.3;
		float dd = length(d) / l.z;
		if (dd >= RIM) {
			continue;
		}
		float c = pool_share(dd, LAMP_FULL);
		if ((c + 1.0 / ring_steps) * l.w <= max(most, least)) {
			continue;
		}
		vec2 from = out_of_rock(at);
		float r = reaches(from, p, jit, true);
		if (climb > r) {
			r = max(r, climb * at_foot(from, foot));
		}
		most = max(most, in_steps(c * r, t) * l.w);
	}
	return most;
}

// Three hard steps, with a one-pixel checker on the rim of each (the concept's bands3).
float steps3(float v, vec2 w) {
	float q = clamp(v, 0.0, 1.0) * 3.0;
	float k = floor(q);
	if (q - k > 0.82 && mod(w.x + w.y, 2.0) < 1.0) {
		k += 1.0;
	}
	return min(k, 3.0) / 3.0;
}

// The dark under the hill at a point (0 out in the open, 1 the deepest), in steps. With hard rings (ring_soft 0): the
// three bands of version 68, a checker where two meet. Soft (version 138, Darren: "we don't want it to be cut off
// like the lantern was. We want to keep that for all lighting", and of a cave's way in, "it just gets cut off rather
// than fading"): the bands' edges were straight lines across a tunnel's floor and through a lantern's pool, so the
// dark now comes on like a pool goes out, in ring_steps steps dithered right into each other.
float dark_steps(float v, vec2 w) {
	if (ring_soft <= 0.0) {
		return steps3(v, w);
	}
	// (Version 173: the steps are laid in the light's square root, twice as many, so they grow finer toward the dark. The
	// deep keeps a tenth of the light, and there one even step's first dots stood on it as a line.)
	float left = sqrt(1.0 - clamp(v, 0.0, 1.0)) * 2.0;
	float t = dither_at(w);
	left = (left < 1.0 ? in_steps(left, t) : 1.0 + in_steps(left - 1.0, t)) * 0.5;
	return 1.0 - left * left;
}

// How much of a light's warmth the ground at a point takes: a dug or a cave's floor all of it, open ground less and less a tile
// out from one, none further off (the tiles' green: 0 open, 0.16 floor, above that rock, which has no say). As
// land_painter.gd `_ground_share`, near enough.
float floor_share(vec2 at) {
	vec2 q = at / 16.0 - 0.5 + PADT;
	vec2 f = fract(q);
	vec2 much = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		float g = texelFetch(tiles, clamp(ivec2(floor(q)) + o, ivec2(0), ivec2(31)), 0).g;
		float k = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
		much += g > 0.25 ? vec2(0.0) : vec2(g > 0.08 ? k : 0.0, k);
	}
	return much.y > 0.0 ? much.x / much.y : 0.0;
}

// A lamp's warm light as the painter lays it into a dug floor (land_painter.gd LAMP_GAIN, LAMP_WARM and LAMP_ADD): what a
// colour is multiplied by (`mul`) and what is added, for a light of this level (0 to 1). `soft`: a wall's face or a rock's rim.
const vec3 LAID_MUL[4] = vec3[4](vec3(1.0), vec3(1.452, 1.2936, 1.1088), vec3(2.006, 1.666, 1.292), vec3(2.709, 2.15, 1.548));
const vec3 SOFT_MUL[4] = vec3[4](vec3(1.0), vec3(1.1911, 1.1231, 1.0436), vec3(1.4105, 1.2811, 1.1387), vec3(1.6759, 1.483, 1.2754));
const vec3 LAID_ADD[4] = vec3[4](vec3(0.0), vec3(0.0392, 0.0157, 0.0), vec3(0.0863, 0.0353, 0.0), vec3(0.1333, 0.0627, 0.0078));

void laid(float level, bool soft, out vec3 mul, out vec3 add) {
	float v = clamp(level, 0.0, 1.0) * 3.0;
	int lo = min(int(v), 2);
	float f = v - float(lo);
	mul = soft ? mix(SOFT_MUL[lo], SOFT_MUL[lo + 1], f) : mix(LAID_MUL[lo], LAID_MUL[lo + 1], f);
	add = mix(LAID_ADD[lo], LAID_ADD[lo + 1], f) * (soft ? 0.4 : 1.0);
}
