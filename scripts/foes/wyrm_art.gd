extends RefCounted
## How the Shale Wyrm's pictures are picked and drawn (wyrm.gd's head, wyrm_part.gd's body and tail). EVERY PICTURE IS A
## STAND-IN (tools/new_art/make_wyrm.py): each part is one solid, seen from the game's camera in nine headings (the
## left half is the right one mirrored) and five slopes.

const Art := preload("res://scripts/art.gd")

const BOOK := "foes/wyrm.json"
const SHEET := "foes/new/wyrm.png"
const BITS := "foes/new/wyrm_bits.png"
const LIFT := 0.72           # how far up the screen a thing drawn one world unit up is moved
const LIES := 15.0           # a part's middle is this far up while it lies on the floor
const CUT := 9.0             # what is lower on the screen than this below its place is under the floor


static func book() -> Dictionary:
	return Art.json(BOOK)


static func px() -> float:
	return float(book().get("px", 0.8))


## [the sheet's box, mirrored]: `name` heading along `dir` (on the floor), climbing `slope` degrees.
static func cell(name: String, dir: Vector2, slope: float) -> Array:
	var b := book()
	var p: Dictionary = b.get("parts", {}).get(name, {})
	if p.is_empty():
		return []
	var size := int(p["cell"])
	var a := rad_to_deg(dir.angle())
	var left := absf(a) > 90.0
	if left:
		a = 180.0 - a if a > 0.0 else -180.0 - a
	var k := clampi(roundi((a + 90.0) / 180.0 * float(int(b["headings"]) - 1)), 0, int(b["headings"]) - 1)
	var row := 0
	var slopes: Array = b["slopes"]
	for i in slopes.size():
		if absf(float(slopes[i]) - slope) < absf(float(slopes[row]) - slope):
			row = i
	return [Rect2(k * size, int(p["y"]) + row * size, size, size), left]


## Draws a part whose place on the floor is `foot` and whose middle is `z` up: only what is over the floor.
static func draw(ci: CanvasItem, name: String, foot: Vector2, z: float, dir: Vector2, slope: float, tint := Color.WHITE) -> void:
	var c := cell(name, dir, slope)
	var tex := Art.texture(SHEET)
	if c.is_empty() or tex == null:
		return
	var box: Rect2 = c[0]
	var p := px()
	var mid := (foot + Vector2(0, -z * LIFT)).snapped(Vector2(p, p))
	var rows := box.size.y
	if z < LIES:
		rows = clampf(floorf((foot.y + CUT - mid.y) / p + box.size.y * 0.5), 0.0, box.size.y)
	if rows <= 0.0:
		return
	box.size.y = rows
	var at := mid - Vector2.ONE * (c[0] as Rect2).size.x * 0.5 * p
	ci.draw_texture_rect_region(tex, Rect2(at, Vector2(-1.0 if c[1] else 1.0, 1.0) * box.size * p), box, tint)


## One of the small pictures, its middle at `at`.
static func bit(ci: CanvasItem, name: String, at: Vector2, tint := Color.WHITE, size := 1.0) -> void:
	var b: Array = book().get("bits", {}).get(name, [])
	var tex := Art.texture(BITS)
	if b.is_empty() or tex == null:
		return
	var p := px() * size
	var s := Vector2(float(b[2]), float(b[3]))
	ci.draw_texture_rect_region(tex, Rect2((at - s * p * 0.5).snapped(Vector2(p, p)), s * p), Rect2(float(b[0]), float(b[1]), s.x, s.y), tint)
