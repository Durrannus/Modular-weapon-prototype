extends RefCounted
## THE WEAPON IN YOUR HAND, SMALL, for slot 1 of the bar (version 177; Darren, 31 December 2026: "No I want a small pic of
## the exact weapon they use"). Put together from its own parts by the join rule, as the forge does it but without a rarity's
## colours, and then laid at the slant the bag's painted tools have, its head to the upper right. Its dots are the painted
## icons' (one to a WINDOW pixel), so it is drawn at half its size on the menus' canvas.
##
## A picture made small turns to mush where its ink line falls between two dots. So the line round the outside is taken off
## first, the colours are made small, and a clean line of one dot is laid round them again.
##
## `of(weapon)` takes what player.gd keeps as `weapon`. Made once for each set of parts and kept. (Claude's: the size, a bow's
## string without its arrow, and a bow turned as the bag's bow is.)

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Joined := preload("res://scripts/weapon/joined.gd")

const BOX := 36                    # window pixels it may fill each way (a slot of the bar is 40)
const MOST := 1.0                  # ... and never bigger than this many dots to one of the approved pictures'
const SUB := 4                     # looks this many times across and down each new dot
const NEED := 7                    # ... and draws it if so many of the 16 are drawn on
const C45 := 0.70710678
const LINE := 0xFF090A0B           # the approved ink (Joined.INK), as an image keeps it (alpha, blue, green, red)

static var _made := {}


## Its picture, or null if a part of it is not drawn in the new look (the caller has the old one).
static func of(weapon: Dictionary) -> Texture2D:
	var kind := str(weapon.get("weapon", "sword"))
	var blade := str(weapon.get("blade", ""))
	var grip := str(weapon.get("grip", ""))
	var pommel := str(weapon.get("pommel", ""))
	var shot := str(weapon.get("arrows", "")) if kind == "staff" else ""
	var key := "%s|%s|%s|%s|%s|%s" % [kind, blade, grip, pommel, shot, SwingBuild.metal_of(blade)]
	if not _made.has(key):
		_made[key] = _bow(blade, grip, pommel) if kind == "bow" else _long(blade, grip, pommel, shot)
	return _made[key]


## Draws it in the middle of `rect`, two of its dots to one of `ci`'s. False, and nothing drawn, if there is no picture.
static func draw(ci: CanvasItem, weapon: Dictionary, rect: Rect2, tint := Color.WHITE) -> bool:
	var tex := of(weapon)
	if tex != null:
		var size := tex.get_size() * 0.5
		ci.draw_texture_rect(tex, Rect2(((rect.position + (rect.size - size) * 0.5) * 2.0).floor() * 0.5, size), false, tint)
	return tex != null


static func _long(blade: String, grip: String, pommel: String, crystal: String) -> Texture2D:
	var whole := Joined.make(SwordArt.pieces(blade, grip, pommel, crystal), false)
	return null if whole.is_empty() else ImageTexture.create_from_image(slanted(whole["small"]))


## (Mirrored, so that it bends to the upper left with the string below, as the bag's bow.)
static func _bow(limbs: String, grip: String, string: String) -> Texture2D:
	var whole := Joined.make(BowArt.pieces(limbs, grip), false)
	if whole.is_empty():
		return null
	var img: Image = whole["small"]
	var ends: Array = BowArt.forge_string(limbs, grip)
	var off := Vector2(whole["at"]) / float(Joined.BIG)
	var top := (ends[0] as Vector2) / float(Joined.BIG) - off
	var bottom := (ends[1] as Vector2) / float(Joined.BIG) - off
	img.flip_x()
	var x := float(img.get_width()) - 1.0 - top.x
	return ImageTexture.create_from_image(slanted(img, [Vector2(x, top.y), Vector2(x, bottom.y)], BowArt.string_color(string)))


## An upright picture made small enough for BOX and laid at 45 degrees, its top to the upper right, with one dot of ink round
## it. `cord`: the two ends of a string, drawn as a line under it.
static func slanted(img: Image, cord: Array = [], cord_col := Color.WHITE) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var px := _bare(img)
	# How far it reaches along the two slants, and so how small it has to be.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for y in h:
		for x in w:
			if px[y * w + x] != 0:
				lo = lo.min(Vector2(x - y - 1, x + y))
				hi = hi.max(Vector2(x - y + 1, x + y + 2))
	for p in cord:
		lo = lo.min(Vector2(p.x - p.y, p.x + p.y + 1.0))
		hi = hi.max(Vector2(p.x - p.y, p.x + p.y + 1.0))
	if hi.x <= lo.x:
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var reach := (hi - lo) * C45
	var k := minf(MOST, (BOX - 2.0) / maxf(reach.x, reach.y))
	var size := Vector2i(ceili(reach.x * k - 0.01) + 2, ceili(reach.y * k - 0.01) + 2)
	var out := _turned(_twice(px, w, h), w * 2, h * 2, size, (lo + hi) * 0.5, k)
	out = _inked(out, size)
	if not cord.is_empty():
		_string(out, size, cord, cord_col, (lo + hi) * 0.5, k)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, out.to_byte_array())


## Its dots as whole numbers (0 for none), without the ink line round the outside.
static func _bare(img: Image) -> PackedInt32Array:
	var w := img.get_width()
	var h := img.get_height()
	var raw := img.get_data()
	var px := raw.to_int32_array()
	for i in w * h:
		if raw[i * 4 + 3] < 128:
			px[i] = 0
	var got := px.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			if px[i] != 0 and raw[i * 4] + raw[i * 4 + 1] + raw[i * 4 + 2] < 45 \
					and (x == 0 or y == 0 or x == w - 1 or y == h - 1 or px[i - 1] == 0 or px[i + 1] == 0 or px[i - w] == 0 or px[i + w] == 0):
				got[i] = 0
	return got


## Twice as big, its slants kept smooth (the Scale2x rule), so that turning it leaves no steps.
static func _twice(px: PackedInt32Array, w: int, h: int) -> PackedInt32Array:
	var got := PackedInt32Array()
	got.resize(w * h * 4)
	for y in h:
		for x in w:
			var i := y * w + x
			var c := px[i]
			var up := px[i - w] if y > 0 else 0
			var down := px[i + w] if y < h - 1 else 0
			var left := px[i - 1] if x > 0 else 0
			var right := px[i + 1] if x < w - 1 else 0
			var o := y * 4 * w + x * 2
			got[o] = up if left == up and left != down and up != right else c
			got[o + 1] = up if up == right and up != left and right != down else c
			got[o + 2 * w] = left if down == left and down != right and left != up else c
			got[o + 2 * w + 1] = right if right == down and right != up and down != left else c
	return got


## Turned and made small. `mid`: what stands in the middle, along the two slants.
static func _turned(px: PackedInt32Array, w: int, h: int, size: Vector2i, mid: Vector2, k: float) -> PackedInt32Array:
	var got := PackedInt32Array()
	got.resize(size.x * size.y)
	var per := 1.0 / (k * C45)                    # one new dot, along a slant of the old ones
	for oy in size.y:
		for ox in size.x:
			got[oy * size.x + ox] = _most(px, w, h, mid + (Vector2(ox, oy) - Vector2(size) * 0.5) * per, per / SUB)
	return got


## The colour that covers most of one new dot, whose corner is at `at` along the two slants (0: too little of it is drawn on).
static func _most(px: PackedInt32Array, w: int, h: int, at: Vector2, step: float) -> int:
	var seen := {}
	var n := 0
	for sy in SUB:
		var v := at.y + (sy + 0.5) * step
		for sx in SUB:
			var u := at.x + (sx + 0.5) * step
			var x := floori(u + v)                    # (half of it is the old dot; the picture is twice as big)
			var y := floori(v - u)
			var c := px[y * w + x] if x >= 0 and y >= 0 and x < w and y < h else 0
			if c != 0:
				seen[c] = int(seen.get(c, 0)) + 1
				n += 1
	var best := 0
	var got := 0
	for c in seen:
		if n >= NEED and int(seen[c]) > best:
			best = int(seen[c])
			got = c
	return got


static func _inked(px: PackedInt32Array, size: Vector2i) -> PackedInt32Array:
	var got := px.duplicate()
	var line := LINE - 0x100000000                # (whole numbers of 32 bits have a sign)
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			if px[i] == 0 and ((x > 0 and px[i - 1] != 0) or (x < size.x - 1 and px[i + 1] != 0) or (y > 0 and px[i - size.x] != 0) or (y < size.y - 1 and px[i + size.x] != 0)):
				got[i] = line
	return got


static func _string(px: PackedInt32Array, size: Vector2i, cord: Array, col: Color, mid: Vector2, k: float) -> void:
	var ends: Array = []
	for p in cord:
		var at := (Vector2(p.x - p.y, p.x + p.y + 1.0) - mid) * C45 * k + Vector2(size) * 0.5
		ends.append(at.floor().clamp(Vector2.ZERO, Vector2(size) - Vector2.ONE))
	var far: Vector2 = (ends[1] - ends[0]).abs()
	var steps := maxi(1, int(maxf(far.x, far.y)))
	var ink := col.to_abgr32()
	for s in steps + 1:
		var at := (ends[0] as Vector2).lerp(ends[1], float(s) / steps).round()
		var i := int(at.y) * size.x + int(at.x)
		if px[i] == 0:
			px[i] = ink - 0x100000000 if ink > 0x7FFFFFFF else ink
