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

#include "res://shaders/light_ways.gdshaderinc"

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
uniform vec4 faint = vec4(0.0);          // the glow a whole room's lanterns leave on its floor together (land_dark.gd `round_glow`): x, y (on the map), reach, strength
uniform float night = 0.0;              // 0 day, 1 night
uniform vec3 deep_col = vec3(0.30, 0.30, 0.44);
uniform vec3 night_col = vec3(0.46, 0.46, 0.72);
uniform vec3 snow_day = vec3(0.90, 0.95, 1.0);
uniform vec3 snow_night = vec3(1.3, 1.43, 1.19);
const vec3 snow_lamp = vec3(0.86, 0.66, 0.44);
uniform vec3 fire_warm = vec3(1.10, 0.90, 0.70);
uniform float player_reach = 46.0;
uniform float player_light = 0.42;
uniform bool only_light = false;        // a check's switch (version 138): draw only how much pool light each pixel takes, as a grey
uniform bool only_kind = false;         // and another: draw only what each pixel is painted as (white ground, grey a face, black a top)
uniform bool only_dark = false;         // and a third: draw only the dark under the hill (white open, black the deepest)
uniform bool painted = false;           // version 128: the painted land marks its rock's tops in the picture's alpha,
                                        // pixel by pixel; there the dark under the hill falls on the tops too.
                                        // (Version 138, painted_land.gd TOP_A: 255 ground; 200 to 254 a top; 1 to
                                        // 120 a face, that many of our pixels above its own painted foot.)

const vec3 COOLTINT = vec3(0.62, 0.66, 1.0);
const vec3 COPPER = vec3(1.2, 0.95, 0.75);
const vec3 TIN = vec3(1.0, 1.06, 1.1);
const vec3 FUNGI = vec3(1.3, 1.1, 0.7);
const float FAINT_EDGE = 0.15;          // the last of its reach, over which `faint` dies away (LandLight.FAINT_FULL)
const float FACE_FULL = 25.0;           // a painted face takes its foot's light whole this far up (our pixels) ...
const float FACE_FADE = 35.0;           // ... and less and less over this much more (as version 137's faces did)
const float PLAYER_FULL = 0.12;         // ...and what little is made out round everybody in the dark, fading from their feet
const vec3 SIGHT = vec3(0.88, 0.93, 1.0); // (its colour: the ground's own, a touch cool; version 142)
vec4 tile_at(vec2 p) {
	ivec2 t = clamp(ivec2(floor(p / 16.0) + PADT), ivec2(0), ivec2(31));
	return texelFetch(tiles, t, 0);
}

// Is this point (the chunk's own pixels) on the rock's dark top?
bool top_at(vec2 p) {
	float g = tile_at(p).g;
	return g > 0.75 || (g > 0.25 && mod(p.y, 16.0) < 6.0);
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

float pool(float dd, float full, float t) {
	return in_steps(pool_share(dd, full), t);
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
	// The pools: the brightest light that reaches here. In the old look the rock's top takes none and stops a lamp's
	// dead. In the painted look (version 138) nothing is cut off: see `reaches`. (The rock's top is painted fading
	// to black, so light soaking into it shows on its chipped rim and nowhere further in.)
	float L = 0.0;
	float t = dither_at(w);
	float in_paint = 0.0;       // the most of a lamp's level the painter has laid in here already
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
				if ((carried_n > 0 || faint.w > 0.0) && l.w < 2.0) {
					in_paint = max(in_paint, in_steps(c, t));
				}
				if (c * s <= L) {
					continue;
				}
				vec2 from = out_of_rock(l.xy);
				float r = reaches(from, p, jit, true);
				if (climb > r) {
					r = max(r, climb * at_foot(from, foot));
				}
				c *= r;
				float lv = (ring_soft > 0.0 ? in_steps(c, t) : c) * s;
				if (lv > L) {
					L = lv;
					warm = wc;
				}
				continue;
			}
			float lv = (ring_soft > 0.0 ? pool(dd, LAMP_FULL, t) : float(ring_of(dd, w)) / 3.0) * s;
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
		// The torches and lanterns in people's hands. A lamp that stands somewhere has its warmth painted into the floor about it:
		// what is carried lays the same on here, beyond what a lamp's paint has given already, so nothing jumps as it is put down.
		if (painted && (carried_n > 0 || faint.w > 0.0)) {
			float lv = by_hand(origin, p, foot, climb, jit, t, min(L, in_paint));
			if (lv > L) {
				L = lv;
				warm = lamp_warm;
			}
			// (It adds to every pool, so none has a dark rim where it ends; into the rock it goes as far as any light.)
			float much = faint.w > 0.0 ? faint.w * smoothstep(0.0, 1.0, clamp((1.0 - distance(wm, faint.xy) / faint.z) / FAINT_EDGE, 0.0, 1.0)) : 0.0;
			if (much > 0.0) {
				much *= max(reaches(vec2(0.0), p, vec2(0.0), false), climb);
				lv = max(lv, in_paint);
				lv += (1.0 - lv) * much;
				L += (1.0 - L) * much;
			}
			if (lv > in_paint) {
				float share = 1.0;
				if (top) {
					share = a8 > 253.5 ? 0.0 : (1.0 - (253.0 - a8) / 40.0) * min(floor_share(p) * 2.0, 1.0);
				} else if (face) {
					share = clamp(1.0 - (a8 - 8.0) / 56.0, 0.0, 1.0) * floor_share(foot);
				} else {
					share = floor_share(p);
				}
				vec3 mul;
				vec3 add;
				vec3 mul0;
				vec3 add0;
				laid(lv, top || face, mul, add);
				laid(in_paint, top || face, mul0, add0);
				B = min(mix(B, (B - add0) / mul0 * mul + add, share), vec3(1.0));
			}
		}
		// (Snow on the rocks and at their foot under the hill takes the flame's own colour: white, it glared out of the deeper dark of version 173.)
		if (top || face) {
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
				lv = in_steps(pool_share(dd, PLAYER_FULL) * into * need, t) * player_light;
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
	float lum = dot(B, vec3(0.30, 0.59, 0.11));
	vec3 cool = B * away * (1.0 - k) + lum * away * COOLTINT * k * 1.15;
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
