// A shadow somebody casts away from a light, along the ground (live_light.gd): darkest at the feet, gone at its end, with soft
// sides. In a few steps dithered into each other on the land's own pixels, as every light here is, so it is no smear.
// UV: x along it (0 behind the feet, 1 its end), y across it (-1 to 1). COLOR.a: how dark.
shader_type canvas_item;
render_mode unshaded;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
const float PX = 0.8;                   // world units to a pixel of the land's pictures
const float STEPS = 5.0;
const vec3 INK = vec3(0.02, 0.025, 0.05);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// (Every pixel of the land's own size is one colour: the place in the shadow is taken at that pixel's middle.)
	vec2 cell = floor(at / PX);
	vec2 off = (cell + 0.5) * PX - at;
	mat2 to_screen = inverse(mat2(dFdx(at), dFdy(at)));
	vec2 step_ = to_screen * off;
	vec2 q = UV + dFdx(UV) * step_.x + dFdy(UV) * step_.y;
	float along = clamp(q.x, 0.0, 1.0);
	float wide = mix(0.72, 0.9, along) * sqrt(clamp(1.0 - pow(abs(along * 2.0 - 1.0), 3.0), 0.0, 1.0));
	float a = smoothstep(0.0, 0.55, wide - abs(q.y)) * pow(1.0 - along, 0.5) * smoothstep(0.0, 0.12, along);
	int i = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	a = clamp(floor(a * STEPS + (BAYER[i] + 0.5) / 16.0), 0.0, STEPS) / STEPS;
	COLOR = vec4(INK, a * COLOR.a);
}
