extends RefCounted
## The danger marks painted on the floor: lanes (a lunge, a charge) and circles
## (a slam, a falling rock), from the art in art/fx. They are drawn at the art's
## own size so the hatching stays one pixel, on a node that the dark doesn't dim.
## Each returns false when its art is missing, so the caller can fall back.
## SINCE 29 DECEMBER 2026 THEY ARE OFF ("all red marks gone"): with MARKS 0 (below; the lab) lane() and circle() draw
## nothing and return true, so a caller's own red stand-in is not drawn either.

const Art := preload("res://scripts/art.gd")

const HOT := Color("#e0362c")       # the danger red (orange until version 120: Darren, 8 December, "Change to red")


## A lane from `from` along `dir`, `length` world units long. width "thin" is 18
## art pixels across (the pike worm, the horned crab), "wide" is 40 (the knight).
## It reads "aim" while it still follows you and "lock" once it can't turn.
## The chevrons march forward with `t` (seconds).
static func lane(ci: CanvasItem, width: String, locked: bool, from: Vector2, dir: Vector2, length: float, t: float) -> bool:
	if not marks():
		return true    # no red marks (Darren, 29 December 2026): nothing is drawn, and the caller draws no stand-in
	var name := "warn_lane_%s_%s" % [width, "lock" if locked else "aim"]
	var info := Art.piece(name)
	var tile := Art.piece_texture(name)
	var cap := Art.piece_texture(name + "_cap")
	if tile == null or cap == null:
		return false
	var fs: Array = info.get("frame", [16, 18])
	var o: Array = info.get("origin", [0, 9])
	var frames := int(info.get("frames", 4))
	var frame := int(t * float(info.get("fps", 14))) % frames
	var cap_len := float(cap.get_width())
	var body := maxf(length / Art.PIXEL - cap_len, 0.0)   # art pixels of lane before the cap
	ci.draw_set_transform(from, dir.angle(), Vector2(Art.PIXEL, Art.PIXEL))
	var x := 0.0
	while x < body:
		var w := minf(float(fs[0]), body - x)
		ci.draw_texture_rect_region(tile, Rect2(x, -float(o[1]), w, float(fs[1])), Rect2(frame * float(fs[0]), 0, w, float(fs[1])))
		x += float(fs[0])
	ci.draw_texture(cap, Vector2(body, -float(o[1])))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## A circle of `radius` world units that fills as k goes 0 to 1 and flashes at 1.
## The art has one for the knight's slam (92) and one for falling rocks (58); any
## other radius uses the nearer one, scaled.
static func circle(ci: CanvasItem, radius: float, k: float) -> bool:
	if not marks():
		return true    # as lane(): with the marks off nothing is drawn
	var native := 92.0 if absf(radius - 92.0) <= absf(radius - 58.0) else 58.0
	var name := "warn_circle_r%d" % int(native)
	if Art.piece_texture(name) == null:
		return false
	var frames := int(Art.piece(name).get("frames", 8))
	var frame := frames - 1 if k >= 1.0 else clampi(int(k * float(frames - 1)), 0, frames - 2)
	return Art.draw_piece(ci, name, frame, Vector2.ZERO, 0.0, false, Color.WHITE, Art.PIXEL * radius / native)


# --- WARNINGS BY WHAT REALLY HAPPENS (Darren, 29 December 2026: "all red marks gone") --------------------------
# No red mark on the floor for any attack: a boss's, an ordinary enemy's or a keg's. An attack warns by what
# really happens before it: a shadow growing where something comes down, grit and dust falling, the floor
# cracking, dust kicked up as a charger digs in. MARKS = 1 (the lab) brings the old red marks back.
# The pictures are drawn in code: stand-ins, on the Bible's "still to make" list.

static var MARKS := 0

const SHADE := Color(0.03, 0.02, 0.02)
const DUST := Color8(176, 160, 136)
const DUST_L := Color8(206, 192, 166)
const CRACK := Color8(30, 22, 18)
const CRACK_EDGE := Color8(112, 98, 84)
const FLAT := 1.0 / 1.15        # circles on the floor are squashed as the light's pools are


## Whether the old red marks are drawn (the lab's switch).
static func marks() -> bool:
	return MARKS != 0


## A number from 0 to 1 that is always the same for the same i and sd (so nothing flickers from frame to frame).
static func _h(i: int, sd: int) -> float:
	return float(hash(Vector2i(i, sd)) % 10007) / 10007.0


## Where something comes down on `radius` world units round `at`: its shadow on the floor grows and darkens as k
## goes 0 to 1, and grit falls into it from above. At k = 1 the shadow is the size of the hit.
static func shadow(ci: CanvasItem, at: Vector2, radius: float, k: float, t: float, sd := 0) -> void:
	k = clampf(k, 0.0, 1.0)
	var r := radius * (0.45 + 0.55 * k)
	var tex := _soft(int(ceil(r / Art.PIXEL)))
	var size := Vector2(tex.get_width(), tex.get_height()) * Art.PIXEL
	ci.draw_texture_rect(tex, Rect2(at - size * 0.5, size), false, Color(1, 1, 1, SHADOW_MIN + (SHADOW_MOST - SHADOW_MIN) * k))
	grit(ci, at, radius, k, t, sd)


## THE SHADOW'S ONE SOFT EDGE (the Overseer, 30 December: three rings inside each other read as a target; Darren's
## rule, nothing is cut off). A squashed disc `r` art pixels across its half-width, in the game's own pixels:
## darkest in the middle, fading out to nothing at its edge, the steps between shades broken up by a 4 x 4 dither so
## no ring shows. Made once for each size and kept (`_softs`).
static var _softs := {}
static var SHADOW_MIN := 0.3      # how dark its middle is as it first shows (0 to 1)
static var SHADOW_MOST := 0.75    # and when it comes down
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const SHADES := 6                 # shades of the shadow between its middle and nothing

static func _soft(r: int) -> ImageTexture:
	r = maxi(r, 2)
	if _softs.has(r):
		return _softs[r]
	var w := r * 2 + 1
	var h := int(ceil(float(r) * FLAT)) * 2 + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx := (float(x) - float(r)) / float(r)
			var dy := (float(y) - float(h / 2)) / (float(r) * FLAT)
			var d := sqrt(dx * dx + dy * dy)
			var a := 1.0 - smoothstep(0.15, 1.0, d)       # darkest in the middle, nothing at the edge
			var step: float = floorf(a * SHADES + float(BAYER[(y % 4) * 4 + x % 4]) / 16.0) / SHADES
			img.set_pixel(x, y, Color(SHADE, clampf(step, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_softs[r] = tex
	return tex


## Grit and small stones falling into a circle from above, more of them as k nears 1.
static func grit(ci: CanvasItem, at: Vector2, radius: float, k: float, t: float, sd := 0) -> void:
	var n := int(4.0 + 14.0 * clampf(k, 0.0, 1.0))
	for i in n:
		var a := _h(i, sd) * TAU
		var d := sqrt(_h(i + 97, sd)) * radius * 0.85
		var fall := 70.0
		var y := fmod(t * (150.0 + 90.0 * _h(i + 31, sd)) + _h(i + 7, sd) * fall, fall)
		var spot := at + Vector2(cos(a) * d, sin(a) * d * FLAT)
		var c := DUST_L if i % 3 == 0 else DUST
		var s := 3.0 if i % 4 == 0 else 2.0
		ci.draw_rect(Rect2(spot + Vector2(-s * 0.5, -fall + y), Vector2(s, s)), Color(c, 0.7 + 0.3 * (y / fall)))


## The floor cracking open from `from` along `dir`: the crack runs out as k goes 0 to 1 (it reaches `length` at
## k = 0.85), with grit thrown up along it. `width` is how wide the hit is: little cracks branch off to its edges.
static func cracks(ci: CanvasItem, from: Vector2, dir: Vector2, length: float, width: float, k: float, t: float, sd := 0) -> void:
	k = clampf(k, 0.0, 1.0)
	var reach := length * clampf(k / 0.85, 0.0, 1.0)
	var side := dir.orthogonal()
	var step := 14.0
	var pts := PackedVector2Array([from])
	var x := step
	var i := 0
	while x < reach:
		var off := (_h(i, sd) - 0.5) * minf(width * 0.35, 12.0)
		pts.append(from + dir * x + side * off)
		# A branch towards the edge of the hit every few steps.
		if i % 3 == 1:
			var s := 1.0 if _h(i + 50, sd) > 0.5 else -1.0
			var tip: Vector2 = pts[pts.size() - 1] + (dir * 8.0 + side * s * width * 0.42)
			ci.draw_line(pts[pts.size() - 1], tip, Color(CRACK, 0.75), 2.0)
		x += step
		i += 1
	if reach > 2.0:
		pts.append(from + dir * reach)
		ci.draw_polyline(pts, Color(CRACK_EDGE, 0.6), 6.0)
		ci.draw_polyline(pts, Color(CRACK, 1.0), 3.5)
		# Dust kicked up at the crack's running end.
		var end := from + dir * reach
		for j in 5:
			var up := fmod(t * 60.0 + float(j) * 7.0, 22.0)
			_mote(ci, end + side * ((_h(j, sd + 3) - 0.5) * 18.0) + Vector2(0, -up), 3.0 + up * 0.15, 0.9 - up / 26.0)


## A charger digging in to go along `dir`: scrapes in the floor under its feet and dust thrown out behind it.
## Nothing reaches out along its way: its own turn and wind-up show where it goes.
static func scuff(ci: CanvasItem, at: Vector2, dir: Vector2, body: float, k: float, t: float, sd := 0) -> void:
	k = clampf(k, 0.0, 1.0)
	var side := dir.orthogonal()
	for s in [-1.0, 1.0]:
		var a: Vector2 = at + side * s * body * 0.45
		ci.draw_line(a - dir * body * 0.2, a - dir * body * (0.2 + 0.7 * k), Color(CRACK, 0.55), 2.0)
	var n := int(5.0 + 11.0 * k)
	for i in n:
		var life := fmod(t * 2.2 + _h(i, sd), 1.0)
		var spread := (_h(i + 11, sd) - 0.5) * body * 1.4
		var p := at - dir * (body * 0.5 + life * (22.0 + 34.0 * k)) + side * spread + Vector2(0, -life * 12.0)
		_mote(ci, p, 3.0 + 5.0 * life, 0.95 * (1.0 - life))


## Dust puffing up round a body's feet, quicker as k nears 1 (a creature rearing up, a keg's fuse spitting).
static func puff(ci: CanvasItem, at: Vector2, body: float, k: float, t: float, sd := 0) -> void:
	k = clampf(k, 0.0, 1.0)
	var n := int(6.0 + 10.0 * k)
	for i in n:
		var life := fmod(t * (1.2 + 2.4 * k) + _h(i, sd), 1.0)
		var a := _h(i + 5, sd) * TAU
		var p := at + Vector2(cos(a), sin(a) * FLAT) * (body * 0.7 + life * 16.0) + Vector2(0, -life * 14.0)
		_mote(ci, p, 3.0 + 4.0 * life, 0.95 * (1.0 - life))


## One mote of dust: a pale clump with a darker underside, `size` world units across.
static func _mote(ci: CanvasItem, at: Vector2, size: float, alpha: float) -> void:
	var r := Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size))
	ci.draw_rect(Rect2(r.position + Vector2(0, size * 0.35), Vector2(size, size * 0.65)), Color(DUST, alpha))
	ci.draw_rect(Rect2(r.position + Vector2(size * 0.2, 0), Vector2(size * 0.6, size * 0.6)), Color(DUST_L, alpha))
