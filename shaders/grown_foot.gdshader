// The grass, earth or snow laid over a thing's foot (scripts/highlands/grown_foot.gd), lit as the ground it is a piece of:
// highlands_light.gdshader draws the ground's colours part way to their own brightness in a cool hue where it is dark,
// and a tint alone leaves the grass greener than the grass beside it. The tint is the light at the foot.
shader_type canvas_item;
render_mode unshaded;

const vec3 COOLTINT = vec3(0.62, 0.66, 1.0);     // (as highlands_light.gdshader)

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 b = texture(TEXTURE, UV);
	float k = 0.45 * clamp((1.0 - (tint.r + tint.g + tint.b) / 3.0) / 0.55, 0.0, 1.0);
	float lum = dot(b.rgb, vec3(0.30, 0.59, 0.11));
	COLOR = vec4(b.rgb * tint.rgb * (1.0 - k) + lum * tint.rgb * COOLTINT * k * 1.15, b.a * tint.a);
}
