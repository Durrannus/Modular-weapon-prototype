shader_type canvas_item;
// What a tree on top of the rock stands on (scripts/highlands/forest_edge.gd): only where the rock's top is; toward the
// rim, which the land paints itself, it goes out in single pixels. `rim`: a pixel a tile, 1 well inside the rock.
uniform sampler2D rim : filter_linear, repeat_disable;
uniform vec4 box;                 // of this piece on its sheet, 0 to 1
uniform vec2 size;                // ... and in pixels
uniform bool turned = false;

void fragment() {
	vec2 q = (UV - box.xy) / box.zw;
	vec2 at = floor(q * size);
	float grain = mod(at.x * 5.0 + at.y * 3.0 + mod(at.x * at.y, 3.0) * 2.0, 8.0) / 8.0;
	float much = texture(rim, vec2(turned ? 1.0 - q.x : q.x, q.y)).r;
	COLOR.a *= step(0.06 + grain * 0.88, much);
}
