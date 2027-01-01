// The ground itself splits (Darren 1 Jan 12:42Z: "Quake and aftershock need to actually crack the ground").
// A crack strip is not a picture but a map, made by code/runes9.py, one texel per strip pixel:
//   B 0-47    ground that has moved: R,G = where its ground comes from (strip pixels x16, 128 = none); lit by B/20
//             (20 as it was, over it lighter: the near lip; under it darker: the far edge)
//   B 48-63   the same, lit warm by a hot split beside it ((B-48)/15 = how warm)
//   B 64-127  the hole: near black, darkest down the middle (64)
//   B 128-255 ember deep in it, (B-128)/127 = how hot, in the rune's colour
// The floor under it is read from the screen, so it cracks whatever it is: grass, a path, snow, a dungeon's stone.
// Drawn on the ground (under everybody), so only the floor is read. How far a strip pixel is on screen comes from
// the derivatives, so any turn, stretch or size of the strip is followed.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec4 ember : source_color = vec4(0.94, 0.42, 0.16, 1.0);

void fragment() {
	// (derivatives first, for every pixel, before any discard or branch: taken inside one they are undefined,
	// and on some drivers that drew a black line down each piece's seam)
	mat2 ju = mat2(dFdx(UV), dFdy(UV));
	mat2 js = mat2(dFdx(SCREEN_UV), dFdy(SCREEN_UV));
	vec4 m = texture(TEXTURE, UV);
	if (m.a < 0.02) {
		discard;
	}
	float code = floor(m.b * 255.0 + 0.5);
	// Which way a step down the strip goes on the screen. Where that is up (Quake lays every other piece upside down, and
	// turns them all with the aim), the near lip and the far one have changed places: light the near one as near.
	bool over = abs(determinant(ju)) > 1e-12 && (js * (inverse(ju) * vec2(0.0, 1.0))).y < 0.0;
	if (over) {
		if (code == 34.0) { code = 9.0; } else if (code == 9.0) { code = 34.0; }
		else if (code == 22.0) { code = 18.0; } else if (code == 18.0) { code = 22.0; }
	}
	vec3 col;
	if (code < 64.0) {
		vec2 d = (floor(m.rg * 255.0 + 0.5) - 128.0) / 16.0;
		// (where the strip's UV is held still at a piece's edge, clip_uv, there is no turn to follow: read straight under)
		vec2 suv = SCREEN_UV;
		if (abs(determinant(ju)) > 1e-12) {
			suv += js * (inverse(ju) * (d * TEXTURE_PIXEL_SIZE));
		}
		vec3 g = texture(screen_tex, suv).rgb;
		if (code < 48.0) {
			col = g * (0.5 + code / 40.0);
		} else {
			// 48-63: the floor right beside a hot split, lit warm by it (Aftershock's burst)
			float w = (code - 48.0) / 15.0;
			col = g * (1.0 + 0.6 * w) + ember.rgb * 0.55 * w;
		}
	} else if (code < 128.0) {
		float k = (code - 64.0) / 63.0;
		col = vec3(0.04, 0.03, 0.024) + vec3(0.1, 0.075, 0.058) * k;
	} else {
		float h = (code - 128.0) / 127.0;
		col = mix(vec3(0.06, 0.04, 0.03), ember.rgb, min(h * 1.3, 1.0));
		col = mix(col, vec3(1.0, 0.9, 0.62), clamp((h - 0.7) / 0.3, 0.0, 1.0) * 0.85);
	}
	COLOR = vec4(col, COLOR.a);
}
