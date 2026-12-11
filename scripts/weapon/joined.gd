extends RefCounted
## THE JOIN RULE (version 121): a weapon put together from its parts, as one picture.
##
## Darren, 10-11 December 2026, of the weapon parts art: "can we have where the parts join like blend in a bit?",
## "they look too much like different weapons", "i feel like the parts need to have a blend into each other", and of the
## strongest of the three fades shown, "stronmg fade" (11 December 00:12Z): approved. The art thread's hand-off: "The
## game must do this when a weapon is put together (once per build, cached)". This is its reference code
## (approved_v8_join_rule/code/joins.py: `blend_seams`, `thin`, `fade`, `finish`) in the game's own words:
##
##   1. The parts are laid over one another where they join, as before. Each keeps its own colours.
##   2. A dark ink line INSIDE the weapon where two parts touch becomes a shade (SEAM) of the colours round it.
##   3. An ink edge two pixels thick loses its outer pixel: one outline, one pixel, round the whole weapon.
##   4. Within five pixels of a join each part's colours take some of the other part's (FADE: half at the join).
##   5. Along each part's stretch of the outline the ink takes that part's rarity colour (RIM): a rare part blue, an
##      epic one purple, a unique orange. A crafted or a common part keeps plain ink.
##   6. Under the weapon, a soft glow of three pixels round each rare, epic or unique part (GLOW, GLOW_ALPHA).
##
## Steps 5 and 6 are for the forge and the Character page. Darren, 11 December 00:23Z: IN THE HAND a weapon has no
## glow and no coloured outline. (This file is not used for the hand yet: a new body's weapon is in its drawn frames.)
##
## Everything is worked out in the approved pictures' own pixels. The forge's pictures are those twice as big, so a
## piece is halved coming in and the whole doubled going out. Made once for each build and kept.

const INK := [11, 10, 9]
const RIM := {"rare": [44, 84, 168], "epic": [110, 56, 160], "legendary": [176, 92, 28]}
const GLOW := {"rare": [96, 150, 232], "epic": [168, 104, 224], "legendary": [236, 146, 60]}
const GLOW_ALPHA := [150, 80, 32]              # one, two and three pixels from the part
const FADE := [0.5, 0.4, 0.3, 0.2, 0.1]        # how much of the other part's colour, by pixels from the join
const SEAM := 0.62
const PAD := 4                                 # room round the weapon for the glow
const BIG := 2                                 # forge pixels to one approved pixel

static var _made := {}


## The weapon as one picture. `pieces`, in the order they are laid down: {"tex": a forge picture, "at": where its top
## left goes (forge pixels), "rarity": "" / "common" / "rare" / "epic" / "legendary", and optionally "of": the number of
## an earlier piece it counts as part of (a staff's crystal is part of its head)}. Gives {"tex", "at"}: the picture and
## where to draw it, in the same pixels, with "solid" (what the parts themselves fill) and "used" (that and their glow),
## both measured as "at" is; {} if a piece has no picture. `key` names the build (it is made once).
static func of(key: String, pieces: Array, rim := true) -> Dictionary:
	if not _made.has(key):
		_made[key] = make(pieces, rim)
	return _made[key]


static func make(pieces: Array, rim := true) -> Dictionary:
	# The pieces in the approved pictures' pixels, and the box they fill.
	var smalls: Array = []
	var box := Rect2i()
	for p in pieces:
		var tex: Texture2D = p.get("tex", null)
		var img: Image = tex.get_image() if tex != null else null
		if img == null or img.is_empty():
			return {}
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(maxi(1, img.get_width() / BIG), maxi(1, img.get_height() / BIG), Image.INTERPOLATE_NEAREST)
		var at := Vector2i(floori(float(p["at"].x) / BIG), floori(float(p["at"].y) / BIG))
		var r := Rect2i(at, img.get_size())
		box = r if smalls.is_empty() else box.merge(r)
		smalls.append([img, at])
	if smalls.is_empty():
		return {}
	box = box.grow(PAD)
	var w := box.size.x
	var h := box.size.y
	var n := w * h
	var px := PackedByteArray()
	px.resize(n * 4)
	var lab := PackedByteArray()
	lab.resize(n)
	var rarity := {}                 # label -> rarity
	# 1. Laid over one another.
	for k in smalls.size():
		var label := int(pieces[k].get("of", k)) + 1
		if not pieces[k].has("of"):
			rarity[label] = str(pieces[k].get("rarity", ""))
		var img: Image = smalls[k][0]
		var data := img.get_data()
		var iw := img.get_width()
		var ox: int = smalls[k][1].x - box.position.x
		var oy: int = smalls[k][1].y - box.position.y
		for y in img.get_height():
			for x in iw:
				var s := (y * iw + x) * 4
				var sa := data[s + 3]
				if sa == 0:
					continue
				var d := (oy + y) * w + ox + x
				var da := px[d * 4 + 3]
				if sa == 255 or da == 0:
					px[d * 4] = data[s]
					px[d * 4 + 1] = data[s + 1]
					px[d * 4 + 2] = data[s + 2]
					px[d * 4 + 3] = sa
				else:
					var fa := sa / 255.0
					var fb := da / 255.0 * (1.0 - fa)
					var oa := fa + fb
					for c in 3:
						px[d * 4 + c] = clampi(roundi((data[s + c] * fa + px[d * 4 + c] * fb) / oa), 0, 255)
					px[d * 4 + 3] = clampi(roundi(oa * 255.0), 0, 255)
				lab[d] = label
	px = _blend_seams(px, lab, w, h)
	_thin(px, lab, w, h)
	px = _fade(px, lab, w, h)
	# (What the parts themselves fill, before any glow: the forge stands the weapon on its anvil by this.)
	var solid := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px).get_used_rect()
	if rim:
		_rim(px, lab, w, h, rarity)
		px = _glow(px, lab, w, h, rarity)
	var out := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px)
	var used := out.get_used_rect()
	out.resize(w * BIG, h * BIG, Image.INTERPOLATE_NEAREST)
	var at := Vector2(box.position * BIG)
	return {"tex": ImageTexture.create_from_image(out), "at": at,
		"solid": Rect2(at + Vector2(solid.position * BIG), Vector2(solid.size * BIG)),
		"used": Rect2(at + Vector2(used.position * BIG), Vector2(used.size * BIG))}


static func _ink(px: PackedByteArray, i: int) -> bool:
	return px[i * 4 + 3] > 0 and absi(px[i * 4] - INK[0]) + absi(px[i * 4 + 1] - INK[1]) + absi(px[i * 4 + 2] - INK[2]) < 12


## Step 2: a dark line inside the weapon, where two parts touch, becomes a shade of the colours round it.
static func _blend_seams(px: PackedByteArray, lab: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var out := px.duplicate()
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if not _ink(px, i):
				continue
			if px[(i - 1) * 4 + 3] == 0 or px[(i + 1) * 4 + 3] == 0 or px[(i - w) * 4 + 3] == 0 or px[(i + w) * 4 + 3] == 0:
				continue                 # (on the weapon's outer edge: kept)
			var first := -1
			var two := false
			var sum := [0.0, 0.0, 0.0]
			var count := 0
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var j: int = i + dy * w + dx
					if px[j * 4 + 3] == 0:
						continue
					if first < 0:
						first = lab[j]
					elif lab[j] != first:
						two = true
					if not _ink(px, j):
						for c in 3:
							sum[c] += px[j * 4 + c]
						count += 1
			if two and count > 0:
				for c in 3:
					out[i * 4 + c] = int(sum[c] / count * SEAM)
	return out


## Step 3: an ink edge two pixels thick loses its outer pixel.
static func _thin(px: PackedByteArray, lab: PackedByteArray, w: int, h: int) -> void:
	var n := w * h
	var ink := PackedByteArray()
	ink.resize(n)
	for i in n:
		ink[i] = 1 if _ink(px, i) else 0
	var cut := PackedByteArray()
	cut.resize(n)
	for d in [[0, 1], [0, -1], [1, 0], [-1, 0]]:              # the way pointing INTO the weapon
		var dy: int = d[0]
		var dx: int = d[1]
		for y in h:
			for x in w:
				var i := y * w + x
				if ink[i] == 0:
					continue
				var y2 := y + 2 * dy
				var x2 := x + 2 * dx
				if y2 < 0 or y2 >= h or x2 < 0 or x2 >= w:
					continue
				var yo := y - dy
				var xo := x - dx
				var outside := yo < 0 or yo >= h or xo < 0 or xo >= w or px[(yo * w + xo) * 4 + 3] == 0
				var i1 := (y + dy) * w + x + dx
				var i2 := y2 * w + x2
				if outside and ink[i1] == 1 and px[i2 * 4 + 3] > 0 and ink[i2] == 0:
					cut[i] = 1
	for i in n:
		if cut[i] == 1:
			px[i * 4] = 0
			px[i * 4 + 1] = 0
			px[i * 4 + 2] = 0
			px[i * 4 + 3] = 0
			lab[i] = 0


## Step 4: within FADE's reach of a join, each part's colours take some of the nearest colour of the other part.
static func _fade(px: PackedByteArray, lab: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var n := w * h
	var reach := FADE.size()
	var ink := PackedByteArray()
	ink.resize(n)
	var labels := {}
	for i in n:
		ink[i] = 1 if _ink(px, i) else 0
		if px[i * 4 + 3] > 0 and lab[i] != 0:
			labels[lab[i]] = true
	var out := px.duplicate()
	for k in labels:
		var dist := PackedInt32Array()
		dist.resize(n)
		dist.fill(99)
		var from := PackedInt32Array()          # the seed whose colour reached a pixel
		from.resize(n)
		var queue := PackedInt32Array()
		# The seeds: the other parts' coloured pixels right by part k.
		for y in h:
			for x in w:
				var i := y * w + x
				if px[i * 4 + 3] == 0 or ink[i] == 1 or lab[i] == k or lab[i] == 0:
					continue
				var near := false
				for dy in range(-2, 3):
					if near or y + dy < 0 or y + dy >= h:
						continue
					for dx in range(-1, 2):
						if x + dx < 0 or x + dx >= w:
							continue
						var j := (y + dy) * w + x + dx
						if px[j * 4 + 3] > 0 and lab[j] == k:
							near = true
							break
				if near:
					dist[i] = 0
					from[i] = i
					queue.append(i)
		var head := 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			if dist[i] >= reach:
				continue
			var y := i / w
			var x := i % w
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var yy: int = y + d[0]
				var xx: int = x + d[1]
				if yy < 0 or yy >= h or xx < 0 or xx >= w:
					continue
				var j := yy * w + xx
				if px[j * 4 + 3] > 0 and lab[j] == k and dist[j] > dist[i] + 1:
					dist[j] = dist[i] + 1
					from[j] = from[i]
					queue.append(j)
		for i in n:
			if px[i * 4 + 3] == 0 or ink[i] == 1 or lab[i] != k or dist[i] < 1 or dist[i] > reach:
				continue
			var t: float = FADE[dist[i] - 1]
			var s := from[i]
			for c in 3:
				out[i * 4 + c] = int(px[i * 4 + c] * (1.0 - t) + px[s * 4 + c] * t)
	return out


## Step 5: the outer outline in each part's rarity colour.
static func _rim(px: PackedByteArray, lab: PackedByteArray, w: int, h: int, rarity: Dictionary) -> void:
	for y in h:
		for x in w:
			var i := y * w + x
			var col = RIM.get(str(rarity.get(lab[i], "")), null)
			if col == null or not _ink(px, i):
				continue
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			if not edge:
				edge = px[(i - 1) * 4 + 3] == 0 or px[(i + 1) * 4 + 3] == 0 or px[(i - w) * 4 + 3] == 0 or px[(i + w) * 4 + 3] == 0
			if edge:
				for c in 3:
					px[i * 4 + c] = col[c]


## Step 6: the glow under the weapon, round each rare, epic or legendary part.
static func _glow(px: PackedByteArray, lab: PackedByteArray, w: int, h: int, rarity: Dictionary) -> PackedByteArray:
	var n := w * h
	var under := PackedByteArray()
	under.resize(n * 4)
	for r in ["rare", "epic", "legendary"]:
		var done := PackedByteArray()
		done.resize(n)
		var any := false
		for i in n:
			if px[i * 4 + 3] > 0 and str(rarity.get(lab[i], "")) == r:
				done[i] = 1
				any = true
		if not any:
			continue
		var cur := done.duplicate()
		var col: Array = GLOW[r]
		for al in GLOW_ALPHA:
			var nxt := cur.duplicate()
			for y in h:
				for x in w:
					var i := y * w + x
					if cur[i] == 1:
						continue
					if (x > 0 and cur[i - 1] == 1) or (x < w - 1 and cur[i + 1] == 1) or (y > 0 and cur[i - w] == 1) or (y < h - 1 and cur[i + w] == 1):
						nxt[i] = 1
			for i in n:
				if nxt[i] == 1 and done[i] == 0:
					_over(under, i, col[0], col[1], col[2], al)
					done[i] = 1
			cur = nxt
	for i in n:
		if px[i * 4 + 3] > 0:
			_over(under, i, px[i * 4], px[i * 4 + 1], px[i * 4 + 2], px[i * 4 + 3])
	return under


## One pixel laid over what is there.
static func _over(px: PackedByteArray, i: int, r: int, g: int, b: int, a: int) -> void:
	var da := px[i * 4 + 3]
	if a == 255 or da == 0:
		px[i * 4] = r
		px[i * 4 + 1] = g
		px[i * 4 + 2] = b
		px[i * 4 + 3] = a
		return
	var fa := a / 255.0
	var fb := da / 255.0 * (1.0 - fa)
	var oa := fa + fb
	px[i * 4] = clampi(roundi((r * fa + px[i * 4] * fb) / oa), 0, 255)
	px[i * 4 + 1] = clampi(roundi((g * fa + px[i * 4 + 1] * fb) / oa), 0, 255)
	px[i * 4 + 2] = clampi(roundi((b * fa + px[i * 4 + 2] * fb) / oa), 0, 255)
	px[i * 4 + 3] = clampi(roundi(oa * 255.0), 0, 255)
