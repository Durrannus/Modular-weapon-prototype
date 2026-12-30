// What lies on the floor of a place in the Hound Den (den_floor.gd): its picture, right up to wherever the land's own
// picture (`land`, one chunk of it) has ground rather than rock, and out into the tunnels with a ragged edge that breaks
// up. It is lit by what each corner of its tiles is told (COLOR), so it goes dark with the floor it lies on.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/light_ways.gdshaderinc"

uniform sampler2D pic : filter_nearest;
uniform sampler2D shape : filter_linear;     // red: 1 all over the place, falling to 0 out in the tunnels; green: how far from rock
uniform sampler2D land : filter_nearest;     // the chunk under this part of it (painted_land.gd: its alpha is 1 where there is ground)
uniform bool painted = false;                // (that chunk has its picture)
uniform vec2 size;                           // the picture's size, in its own pixels
uniform vec2 from;                           // the picture's top left, in its own pixels from this node
uniform vec2 chunk;                          // the chunk's top left, the same
uniform vec2 origin;                         // the chunk's top left, art pixels on the map (light_ways.gdshaderinc)
uniform float px = 0.8;                      // world units to a pixel

varying vec4 lit;
varying vec2 at;

void vertex() {
	lit = COLOR;
	at = VERTEX / px;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float lump(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A torch's or a lantern's warm light, painted into this floor as the land's painter paints it into a dug one
// (land_painter.gd LAMP_GAIN, LAMP_WARM, LAMP_ADD, a little less of it, as these pictures are lighter: version 173; until then a torch here lit hardly anything).
// (What is pale already, the snow under the hole in the roof, the ice and the straw, takes less of it the paler it is,
// and keeps its own light and dark: all of it burnt the snow out to one plain white patch. Earth is lit as before.)
const float PALE = 0.35;
vec3 warmed(vec3 c, float much) {
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	float gain = l > PALE ? (PALE * 1.65 + (l - PALE) * 0.42) / l : 1.65;
	return mix(c, c * gain * vec3(1.26, 1.0, 0.72) + vec3(34.0, 16.0, 2.0) / 255.0 * gain / 1.65, much);
}

void fragment() {
	vec2 q = floor(at);
	vec2 p = q - from;
	vec2 on = q - chunk;
	bool ground = !painted || texelFetch(land, ivec2(on), 0).a > 0.998;
	vec4 c = texelFetch(pic, ivec2(p), 0);
	vec4 s = texture(shape, (p + 0.5) / size);
	float k = s.r + (lump(p / 23.0) - 0.5) * 0.66 + (lump(p / 9.0) - 0.5) * 0.34 + (hash(p) - 0.5) * 0.08;
	if (!ground || c.a < 0.5 || k < 0.5) {
		COLOR = vec4(0.0);
	} else {
		float foot = 0.74 + 0.26 * smoothstep(0.0, 1.0, s.g + (lump(p / 7.0) - 0.5) * 0.35);      // (darker in against the rock)
		// (What people carry in their hands, by the land's own rule and on its own dither: version 173.)
		float held = 0.0;
		vec3 light = lit.rgb;
		if (carried_n > 0 && painted) {
			vec2 w = origin * 2.5 + on;
			int jx = int(mod(w.x + 2.0, 4.0)) + int(mod(w.y + 1.0, 4.0)) * 4;
			int jy = int(mod(w.y + 3.0, 4.0)) + int(mod(w.x, 4.0)) * 4;
			vec2 jit = (vec2(BAYER[jx], BAYER[jy]) / 15.0 - 0.5) * 2.0 * SHADOW_SOFT;
			vec2 there = (on + 0.5) / 2.5;
			held = by_hand(origin, there, there, 0.0, jit, dither_at(w), 0.0);
			light = mix(light, lamp_warm, held);
		}
		COLOR = vec4(warmed(c.rgb, clamp(max(lit.a, held), 0.0, 1.0)) * light * foot * (k < 0.53 ? 0.86 : 1.0), 1.0);
	}
}
