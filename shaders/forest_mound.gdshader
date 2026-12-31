shader_type canvas_item;
// What a tree on top of the rock stands on (scripts/highlands/forest_edge.gd): only where the rock's top is; toward the
// rim, which the land paints itself, it goes out in single pixels. `rim`: a pixel a tile, 1 on its top.
uniform sampler2D rim : filter_linear, repeat_disable;
uniform vec4 box;                 // of this piece on its sheet, 0 to 1
uniform vec2 size;                // ... and in pixels
uniform bool turned = false;
const float GRAIN[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	vec2 q = (UV - box.xy) / box.zw;
	vec2 at = floor(q * size);
	float grain = GRAIN[int(mod(at.y, 4.0)) * 4 + int(mod(at.x, 4.0))] / 16.0;
	float much = texture(rim, vec2(turned ? 1.0 - q.x : q.x, q.y)).r;
	COLOR.a *= step(0.06 + grain * 0.88, much);
}
