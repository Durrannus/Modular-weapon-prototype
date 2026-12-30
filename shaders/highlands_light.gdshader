// The Highlands' light on the land (version 68: step 3 of the new look, after the Art builder's light concept v2/v4).
// Every chunk of painted land is drawn through this, with what scripts/highlands/land_light.gd worked out for it.
// What lies away from light takes the light of where it is: daylight out in the open, the dark under the hill (deeper the
// further from open ground: three hard steps until version 138, the pools' dithered steps since, `dark_steps`), night if the lab's day and night is on. Away from daylight its
// colours go part way to their own brightness in a cool hue, so the dark is blue-violet, not muddy. Lamps, fires and
// everybody's small light light pools: in fine steps dithered into each other since version 78 (Darren: "can we smooth
// the rings? They look quite harsh"; LandLight.RING_SOFT and RING_STEPS, the lab's), the three hard steps with a
// one-pixel checker where two steps meet before (RING_SOFT 0). Never a gradient, never bloom. A pool takes its colour toward the light's warmth, never past the colour's own top. The undug rock's top
// stops light and (in the old look) takes none; the cut face of a wall catches it. In the painted look (version 138)
// no light is cut off anywhere: see `reaches`. Ore on a lit face shines in its own colour, with a
// two-step halo (copper warm, tin cool), and the old tunnels' fungi glow gold.
shader_type canvas_item;
render_mode unshaded;

// 32 x 32 tiles round the chunk (8 each side): r how dark, g the rock (0 open; 0.5 a rock with open ground south of
// it, whose lower part is its lit face; 1 the rock's top all through), b how deep in the snow, a 0 a built wall.
uniform sampler2D tiles : filter_nearest;
// The chunk's own pixels: r 1 shines in its own colour, 2/3 and 1/3 its halo; g which glow (0 copper, 0.5 tin, 1 fungi).
uniform sampler2D glow : filter_nearest;
uniform bool has_glow = false;
uniform vec2 origin;                    // the chunk's top left, art pixels on the map
uniform int lamp_n = 0;
uniform vec4 lamps[64];                 // x, y (art pixels from the chunk's top left), reach, strength (+2: a fire's light)
uniform bool sorted = false;            // many lights: each two tiles square of the chunk has its own list of those that reach it (version 173)
uniform ivec4 near[64];                 // LandLight.near_lists: at most 16 lights a square, the brightest there first, a byte each (255 none)
uniform int player_n = 0;
uniform vec4 players[4];                // where everybody carries their small light: x, y (art pixels on the map)
uniform float night = 0.0;              // 0 day, 1 night
uniform vec3 deep_col = vec3(0.30, 0.30, 0.44);
uniform vec3 night_col = vec3(0.46, 0.46, 0.72);
uniform vec3 snow_day = vec3(0.90, 0.95, 1.0);
uniform vec3 snow_night = vec3(1.3, 1.43, 1.19);
uniform vec3 lamp_warm = vec3(1.0, 0.96, 0.88);
const vec3 snow_lamp = vec3(0.86, 0.66, 0.44);
uniform vec3 fire_warm = vec3(1.10, 0.90, 0.70);
uniform float player_reach = 46.0;
uniform float player_light = 0.42;
uniform float ring_soft = 1.0;          // 0: the hard rings of version 68; 1: neighbouring steps dithered right into each other; 2: further
uniform float ring_steps = 6.0;         // how many steps a pool has when soft
uniform bool only_light = false;        // a check's switch (version 138): draw only how much pool light each pixel takes, as a grey
uniform bool only_kind = false;         // and another: draw only what each pixel is painted as (white ground, grey a face, black a top)
uniform bool only_dark = false;         // and a third: draw only the dark under the hill (white open, black the deepest)
uniform bool painted = false;           // version 128: the painted land marks its rock's tops in the picture's alpha,
                                        // pixel by pixel; there the dark under the hill falls on the tops too.
                                        // (Version 138, painted_land.gd TOP_A: 255 ground; 200 to 254 a top; 1 to
                                        // 120 a face, that many of our pixels above its own painted foot.)

const float PADT = 8.0;
const vec3 COOLTINT = vec3(0.62, 0.66, 1.0);
const vec3 COPPER = vec3(1.2, 0.95, 0.75);
const vec3 TIN = vec3(1.0, 1.06, 1.1);
const vec3 FUNGI = vec3(1.3, 1.1, 0.7);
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
const float FACE_FULL = 25.0;           // a painted face takes its foot's light whole this far up (our pixels) ...
const float FACE_FADE = 35.0;           // ... and less and less over this much more (as version 137's faces did)
const float LAMP_FULL = 0.42;           // out to here a lamp's pool is at its brightest (the old inner ring)...
const float PLAYER_FULL = 0.12;         // ...and what little is made out round everybody in the dark, fading from their feet
const vec3 SIGHT = vec3(0.88, 0.93, 1.0); // (its colour: the ground's own, a touch cool; version 142)
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

vec4 tile_at(vec2 p) {
	ivec2 t = clamp(ivec2(floor(p / 16.0) + PADT), ivec2(0), ivec2(31));
	return texelFetch(tiles, t, 0);
}

// Is this point (the chunk's own pixels) on the rock's dark top?
bool top_at(vec2 p) {
	float g = tile_at(p).g;
	return g > 0.75 || (g > 0.25 && mod(p.y, 16.0) < 6.0);
}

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

// Three hard steps, with a one-pixel checker on the rim of each (the concept's bands3).
float steps3(float v, vec2 w) {
	float q = clamp(v, 0.0, 1.0) * 3.0;
	float k = floor(q);
	if (q - k > 0.82 && mod(w.x + w.y, 2.0) < 1.0) {
		k += 1.0;
	}
	return min(k, 3.0) / 3.0;
}

// The ring of a pool a point is in (3 in the middle, 0 outside), with a checker where two rings meet. As the
// painter's lamplight on dug floor (land_painter.gd, _light), so the two pools are one.
int ring_of(float dd, vec2 w) {
	if (dd >= 1.05) {
		return 0;
	}
	int ring = dd < 0.42 ? 3 : (dd < 0.72 ? 2 : (dd < 1.0 ? 1 : 0));
	bool edge = abs(dd - 0.42) < 0.05 || abs(dd - 0.72) < 0.05 || abs(dd - 1.0) < 0.05;
	if (edge && mod(w.x + w.y, 4.0) < 2.0 && ring > 0) {
		ring -= 1;
	}
	return ring;
}

// How much of a pool reaches a point dd out (a share of its reach) when the rings are soft (version 78): all of it out to
// `full`, then less and less (a touch under a straight line: FADE) down to nothing at RIM, in ring_steps steps; the
// map's pixels (w) take the step above or below by a 4 x 4 ordered dither, as much as ring_soft says. As LandLight.pool.
float pool_share(float dd, float full) {
	return pow(clamp((RIM - dd) / (RIM - full), 0.0, 1.0), FADE);
}

// A share of light (0 to 1) in ring_steps steps, dithered into each other on our pixels (w).
float in_steps(float c, vec2 w) {
	float n = max(ring_steps, 1.0);
	int i = int(mod(w.x, 4.0)) + int(mod(w.y, 4.0)) * 4;
	float t = 0.5 + ((BAYER[i] + 0.5) / 16.0 - 0.5) * ring_soft;
	return clamp(floor(c * n + t), 0.0, n) / n;
}

float pool(float dd, float full, vec2 w) {
	return in_steps(pool_share(dd, full), w);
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
	left = (left < 1.0 ? in_steps(left, w) : 1.0 + in_steps(left - 1.0, w)) * 0.5;
	return 1.0 - left * left;
}

varying flat float front;                    // 1: the rock in front of a built wall (build_front.gd), drawn over the wall

void vertex() {
	front = 1.0 - step(0.001, COLOR.b);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec3 B = base.rgb;
	// Version 115: the chunk's picture is 640 art pixels (40 a tile); the light's numbers are in the map's own pixels
	// (16 a tile), 2.5 of ours to one of them. The dither and the checkers are on our pixels.
	vec2 hi = floor(UV * 640.0);
	vec2 p = (hi + 0.5) / 2.5;          // this pixel's middle, from the chunk's top left (the map's pixels)
	vec2 w = origin * 2.5 + hi;         // this pixel, counted on the whole land (for the dither)
	vec2 wm = origin + p;               // and on the map
	float a8 = floor(base.a * 255.0 + 0.5);
	bool top = painted ? (a8 > 199.5 && a8 < 254.5) : top_at(p);
	// (The painted look, version 138: where a light's way is measured to is moved a little for each pixel, by the
	// 4 x 4 dither, two ways round: see `reaches`.)
	int jx = int(mod(w.x + 2.0, 4.0)) + int(mod(w.y + 1.0, 4.0)) * 4;
	int jy = int(mod(w.y + 3.0, 4.0)) + int(mod(w.x, 4.0)) * 4;
	vec2 jit = (vec2(BAYER[jx], BAYER[jy]) / 15.0 - 0.5) * 2.0 * SHADOW_SOFT;
	// A painted face (the alpha says how high up its wall this pixel is) takes the light of the ground at its own
	// painted foot, all of it low down and less up toward its top: `climb`, measured to `foot`. The foot is the
	// picture's own, pixel by pixel, so a cliff whose foot runs across the tiles is lit along it with no steps.
	bool face = painted && a8 > 0.5 && a8 < 199.5;
	float climb = 0.0;
	vec2 foot = p;
	if (face) {
		climb = clamp(1.0 - max(a8 - FACE_FULL, 0.0) / FACE_FADE, 0.0, 1.0);
		foot = p + vec2(0.0, a8 / 2.5 + FOOT_OUT) + jit;
	}
	if (front > 0.5) {
		p.y = (floor(p.y / 16.0) + 1.0) * 16.0 + 0.5;       // (it is lit as the rock it stands on, outside the wall)
		wm = origin + p;
	}
	// How dark it is here, and how deep in the snow (both smooth between tiles, then the dark in steps).
	vec2 q = p / 16.0 - 0.5 + PADT;
	vec2 i0 = floor(q);
	vec2 f = q - i0;
	ivec2 a = clamp(ivec2(i0), ivec2(0), ivec2(31));
	ivec2 b = clamp(ivec2(i0) + 1, ivec2(0), ivec2(31));
	vec4 t00 = texelFetch(tiles, a, 0);
	vec4 t10 = texelFetch(tiles, ivec2(b.x, a.y), 0);
	vec4 t01 = texelFetch(tiles, ivec2(a.x, b.y), 0);
	vec4 t11 = texelFetch(tiles, b, 0);
	vec4 tm = mix(mix(t00, t10, f.x), mix(t01, t11, f.x), f.y);
	float dark = (top && !painted) ? 0.0 : dark_steps(tm.r, w);   // (the rock's top keeps its own dark colour under the hill: it is not lit)
	float snow = smoothstep(0.0, 1.0, tm.b);
	vec3 away = mix(mix(vec3(1.0), night_col, night), deep_col, dark);
	away *= mix(vec3(1.0), mix(snow_day, snow_night, night), snow);
	float dim = clamp((1.0 - (away.r + away.g + away.b) / 3.0) / 0.55, 0.0, 1.0);
	if (top) {
		away *= mix(1.0, 0.75, night);  // the rock's top darker still at night
	}
	float k = 0.45 * dim;
	float lum = dot(B, vec3(0.30, 0.59, 0.11));
	vec3 cool = B * away * (1.0 - k) + lum * away * COOLTINT * k * 1.15;
	// The pools: the brightest light that reaches here. In the old look the rock's top takes none and stops a lamp's
	// dead. In the painted look (version 138) nothing is cut off: see `reaches`. (The rock's top is painted fading
	// to black, so light soaking into it shows on its chipped rim and nowhere further in.)
	float L = 0.0;
	vec3 warm = lamp_warm;
	if (painted || !top) {
		ivec4 list = ivec4(-1);
		if (sorted) {
			ivec2 sq = clamp(ivec2(p) / 32, ivec2(0), ivec2(7));
			list = near[sq.y * 8 + sq.x];
		}
		for (int i = 0; i < (sorted ? min(lamp_n, 16) : lamp_n); i++) {
			int which = i;
			if (sorted) {
				which = (list[i >> 2] >> ((i & 3) * 8)) & 255;
				if (which == 255) {
					break;
				}
			}
			vec4 l = lamps[which];
			float s = l.w;
			vec3 wc = lamp_warm;
			if (s >= 2.0) {
				s -= 2.0;
				wc = fire_warm;
			}
			vec2 d = p - l.xy;
			d.y *= 1.3;
			float dd = length(d) / l.z;
			if (painted) {
				if (dd >= RIM) {
					continue;
				}
				float c = ring_soft > 0.0 ? pool_share(dd, LAMP_FULL) : float(ring_of(dd, w)) / 3.0;
				if (c * s <= L) {
					continue;
				}
				vec2 from = out_of_rock(l.xy);
				float r = reaches(from, p, jit, true);
				if (climb > r) {
					r = max(r, climb * at_foot(from, foot));
				}
				c *= r;
				float lv = (ring_soft > 0.0 ? in_steps(c, w) : c) * s;
				if (lv > L) {
					L = lv;
					warm = wc;
				}
				continue;
			}
			float lv = (ring_soft > 0.0 ? pool(dd, LAMP_FULL, w) : float(ring_of(dd, w)) / 3.0) * s;
			if (lv <= L) {
				continue;
			}
			bool blocked = false;
			for (int j = 1; j < 12; j++) {
				if (top_at(mix(l.xy, p, float(j) / 12.0))) {
					blocked = true;
					break;
				}
			}
			if (!blocked) {
				L = lv;
				warm = wc;
			}
		}
		// (Snow on the rocks under the hill takes the flame's own colour: white, it glared out of the deeper dark of version 173.)
		if (top) {
			warm *= mix(vec3(1.0), snow_lamp, snow * dark);
		}
		// Round a player, only where it is dark under the hill, the ground can be made out a little way (version 142,
		// Darren: "player has some sort of glow on them too which shouldnt be there": until then a warm pool went with
		// them everywhere, by day and on the moor at night as well).
		float need = smoothstep(0.2, 0.75, tm.r);
		for (int i = 0; i < player_n; i++) {
			if (need <= 0.0) {
				break;
			}
			vec2 d = wm - players[i].xy;
			d.y *= 1.3;
			float dd = length(d) / player_reach;
			if (dd >= 1.05) {
				continue;
			}
			float into = painted ? max(reaches(vec2(0.0), p, vec2(0.0), false), climb) : 1.0;
			float lv;
			if (ring_soft > 0.0) {
				lv = in_steps(pool_share(dd, PLAYER_FULL) * into * need, w) * player_light;
			} else {
				float r = dd < 0.55 ? 2.0 : (dd < 1.0 ? 1.0 : 0.0);
				if ((abs(dd - 0.55) < 0.06 || abs(dd - 1.0) < 0.06) && mod(w.x + w.y, 4.0) < 2.0 && r > 0.0) {
					r -= 1.0;
				}
				lv = r / 2.0 * player_light * into * need;
			}
			if (lv > L) {
				L = lv;
				warm = SIGHT;
			}
		}
	}
	vec3 col = mix(cool, min(B * warm, vec3(1.0)), L);
	if (has_glow) {
		vec4 g = texelFetch(glow, ivec2(hi), 0);
		if (g.r > 0.9) {
			col = B;                    // ore on a lit face shines in its own colour
		} else if (g.r > 0.1) {
			vec3 hue = g.g < 0.25 ? COPPER : (g.g < 0.75 ? TIN : FUNGI);
			float h = (g.r > 0.5 ? 0.8 : 0.4) * dim;
			col = mix(col, max(col, min(B * hue, vec3(1.0))), h);
		}
	}
	if (only_light) {
		col = vec3(L);
	} else if (only_dark) {
		col = vec3(1.0 - dark);
	} else if (only_kind) {
		col = vec3(top ? 0.0 : (face ? 0.5 : 1.0));
	}
	COLOR = vec4(col, front > 0.5 && base.a > 0.999 ? 0.0 : (painted ? 1.0 : base.a));      // (in front of a wall, its ground is not drawn)
}
