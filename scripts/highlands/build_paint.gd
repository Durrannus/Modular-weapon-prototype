extends RefCounted
## BASE BUILDING PAINTED INTO THE LAND (the build version after 140): laid floors, and wall pieces put on standing rock
## (coverings), are part of a chunk's own picture, so the land's light falls on them as on any ground and rock, and
## nothing is cut off at a tile's edge (Darren, 22 December 2026: all light fades).
##
## Static, and run on the PAINTING THREADS, by painted_land.gd `paint` on its own frozen copy of the map (LandMap
## `laid`, `clad`, `walled`: only ever swapped for a new dictionary, never changed in place). Two calls:
##   `fill(O, squares(...))`   after the painter has decided open ground or rock: round a covered tile the rock's outline
##                             is straight (the covered tile whole rock, the open tile beside it open to the tile line).
##   `lay(m, cx, cy, out, O)`  at the end: floors on the open ground of their tiles (1 px ink where a floor ends on bare
##                             ground, the ground just outside a shade darker, a stone floor's rim nibbled, the floor
##                             beside an upright wall run on under it to the tile's middle), the 7 px contact shade
##                             under a built wall's face, and the coverings (the art thread's rock.py `cover`: on a rock
##                             face the 64 px covering picture with the rock biting into its top; on the other open
##                             sides an 8 px strip of the covering's top with ink round it).
## A pixel is decided by its place in the world alone (hashes of world pixels), so chunks meet without a seam and a
## chunk painted twice comes out the same.
##
## With nothing built near a chunk both calls return at once and not a pixel of the land changes.
##
## The pictures are STAND-INS (art/build/, tools/new_art/cut_build.py).

const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Art := preload("res://scripts/art.gd")

const T := 40                     # (painted_land.gd's own numbers: tests/highlands_build.gd checks they agree)
const CH := 16
const PX := CH * T
const PL := 80
const PB := 140
const RW := PX + PL * 2
const RH := PX + PL + PB
const SIZE := Pieces.SIZE
const INK := [11, 10, 9]
const OUT_SHADE := 0.78           # the ground just outside a floor
const CAP := 8                    # a covering's own top over its face, and the width of its strip on the other sides
const COVER_H := 64               # a covering on a rock face
const SQUARE := 20                # how far into the open tile beside a covered one the ground is open for sure
const M := 8                      # the coverings' mask reaches this far past the chunk
const MW := PX + M * 2

static var ready := false
static var tex := {}              # name -> [PackedByteArray RGBA, width, height]


## Reads the pictures (on the main thread, before anything is built: build.gd `_ready`).
static func load_art() -> void:
	if ready:
		return
	for n in ["plank_floor", "stone_floor", "wood_cover_face", "stone_cover_face", "wood_wall_top", "wood_wall_top_upright", "stone_wall_top"]:
		var im := Art.image("res://art/build/%s.png" % n)
		if im == null:
			return
		im.convert(Image.FORMAT_RGBA8)
		tex[n] = [im.get_data(), im.get_width(), im.get_height()]
	ready = true


static func _rock(m, x: int, y: int) -> bool:
	return m.is_rock(x, y)


## Round a covered tile the rock is square. `O` is the painter's open-or-rock mask (RW x RH, its pixel (0, 0) the world's
## (x0 * T - PL, y0 * T - PL)).
static func squares(m, x0: int, y0: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	var clad: Dictionary = m.clad
	if clad.is_empty():
		return out
	var found: Array = []
	for ty in range(y0 - 3, y0 + CH + 5):
		for tx in range(x0 - 3, x0 + CH + 3):
			if clad.has(ty * SIZE + tx) and _rock(m, tx, ty):
				found.append(Vector2i(tx, ty))
	var ox := x0 * T - PL
	var oy := y0 * T - PL
	for t: Vector2i in found:
		out.append_array([t.x * T - ox, t.y * T - oy, T, T, 0])
	for t: Vector2i in found:
		if not _rock(m, t.x, t.y + 1):
			out.append_array([t.x * T - ox, t.y * T + T - oy, T, SQUARE, 1])
		if not _rock(m, t.x, t.y - 1):
			out.append_array([t.x * T - ox, t.y * T - SQUARE - oy, T, SQUARE, 1])
		if not _rock(m, t.x + 1, t.y):
			out.append_array([t.x * T + T - ox, t.y * T - oy, SQUARE, T, 1])
		if not _rock(m, t.x - 1, t.y):
			out.append_array([t.x * T - SQUARE - ox, t.y * T - oy, SQUARE, T, 1])
	return out


## Lays the boxes of `squares` into the region's open pixels, in their order (land.c does the same).
static func fill(O: PackedByteArray, boxes: PackedInt64Array) -> void:
	for i in range(0, boxes.size(), 5):
		var xa := maxi(boxes[i], 0)
		var xb := mini(boxes[i] + boxes[i + 2], RW)
		var v := boxes[i + 4]
		for py in range(maxi(boxes[i + 1], 0), mini(boxes[i + 1] + boxes[i + 3], RH)):
			var r := py * RW
			for px in range(xa, xb):
				O[r + px] = v


## The floor's material on each half of tile (tx, ty): [left, right] (0: none). A tile with its own floor has it all
## over; a tile an upright wall or a side door runs through takes each neighbour's floor to its middle.
static func _halves(laid: Dictionary, walled: Dictionary, cache: Dictionary, tx: int, ty: int) -> Array:
	var k := ty * SIZE + tx
	if cache.has(k):
		return cache[k]
	var f := int(laid.get(k, 0))
	var out := [f, f]
	if f == 0:
		var c := int(walled.get(k, 0))
		if c == Pieces.SIDE_DOOR or (c != 0 and bool(Pieces.bars(walled, tx, ty)[1])):
			out = [int(laid.get(k - 1, 0)), int(laid.get(k + 1, 0))]
	cache[k] = out
	return out


## The floor at a pixel of the world (0: none): its tile's half, less the nibbled rim (stone: bites along every side
## that ends on bare ground; planks: only at their ends, left and right).
static func _floor_px(laid: Dictionary, walled: Dictionary, cache: Dictionary, wx: int, wy: int) -> int:
	var tx := wx / T
	var ty := wy / T
	var u := wx - tx * T
	var v := wy - ty * T
	var h := _halves(laid, walled, cache, tx, ty)
	var mat := int(h[0] if u < T / 2 else h[1])
	if mat == 0:
		return 0
	if u == 0 or u == T - 1:
		var nk := ty * SIZE + tx + (-1 if u == 0 else 1)
		if not laid.has(nk) and not walled.has(nk):
			var run := (wy >> 1) if mat == Pieces.STONE else (wy >> 2)
			if Pieces.hash3(wx, run, 31) % 100 < (30 if mat == Pieces.STONE else 34):
				return 0
	if mat == Pieces.STONE and (v == 0 or v == T - 1):
		var nk := (ty + (-1 if v == 0 else 1)) * SIZE + tx
		if not laid.has(nk) and not walled.has(nk) and Pieces.hash3(wx >> 1, wy, 37) % 100 < 30:
			return 0
	return mat


## Floors, the built walls' contact shade and the coverings, painted into chunk (cx, cy)'s picture `out` (PX x PX RGBA).
static func lay(m, cx: int, cy: int, out: PackedByteArray, O: PackedByteArray) -> void:
	var laid: Dictionary = m.laid
	var clad: Dictionary = m.clad
	var walled: Dictionary = m.walled
	if not ready or (laid.is_empty() and clad.is_empty() and walled.is_empty()):
		return
	var x0 := cx * CH
	var y0 := cy * CH
	var any_floor := false
	var any_wall := false
	var covers: Array = []
	for ty in range(y0 - 2, y0 + CH + 3):
		for tx in range(x0 - 2, x0 + CH + 2):
			var k := ty * SIZE + tx
			if laid.has(k):
				any_floor = true
			if walled.has(k):
				any_wall = true
			if clad.has(k) and _rock(m, tx, ty):
				covers.append(Vector2i(tx, ty))
	if any_floor:
		_floors(m, x0, y0, out, O, laid, walled)
	if any_wall:
		_wall_shade(x0, y0, out, O, walled)
	if not covers.is_empty():
		_covers(m, x0, y0, out, O, clad, covers)


static func _floors(m, x0: int, y0: int, out: PackedByteArray, O: PackedByteArray, laid: Dictionary, walled: Dictionary) -> void:
	var cache := {}
	var ox := x0 * T
	var oy := y0 * T
	var plank: Array = tex["plank_floor"]
	var stone: Array = tex["stone_floor"]
	for tj in CH:
		for ti in CH:
			var tx := x0 + ti
			var ty := y0 + tj
			var own := _halves(laid, walled, cache, tx, ty)
			var here := int(own[0]) != 0 or int(own[1]) != 0
			var near := here
			if not near:
				for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
					var o := _halves(laid, walled, cache, tx + int(d[0]), ty + int(d[1]))
					if int(o[0]) != 0 or int(o[1]) != 0:
						near = true
						break
			if not near:
				continue
			var is_walled := walled.has(ty * SIZE + tx)
			for v in T:
				var py := tj * T + v
				var wy := oy + py
				var orow := (py + PL) * RW + PL
				for u in T:
					var px := ti * T + u
					if O[orow + px] == 0:
						continue              # rock: a floor lies only on the open ground of its tile
					var wx := ox + px
					var rim := u < 2 or u >= T - 2 or v < 2 or v >= T - 2 or (u >= T / 2 - 2 and u < T / 2 + 2)
					var mat := int(own[0] if u < T / 2 else own[1])
					if mat != 0 and rim:
						mat = _floor_px(laid, walled, cache, wx, wy)
					var o4 := (py * PX + px) * 4
					if mat == 0:
						# Bare ground beside a floor: a shade darker along the floor's rim. (Not under a wall.)
						if rim and not is_walled and (_floor_px(laid, walled, cache, wx - 1, wy) != 0 or _floor_px(laid, walled, cache, wx + 1, wy) != 0 \
								or _floor_px(laid, walled, cache, wx, wy - 1) != 0 or _floor_px(laid, walled, cache, wx, wy + 1) != 0):
							out[o4] = int(float(out[o4]) * OUT_SHADE)
							out[o4 + 1] = int(float(out[o4 + 1]) * OUT_SHADE)
							out[o4 + 2] = int(float(out[o4 + 2]) * OUT_SHADE)
						continue
					var inked := false
					if rim:
						for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
							var nx := wx + int(d[0])
							var ny := wy + int(d[1])
							if _floor_px(laid, walled, cache, nx, ny) != 0 or walled.has((ny / T) * SIZE + nx / T):
								continue
							var rx := nx - ox + PL
							var ry := ny - oy + PL
							if rx >= 0 and ry >= 0 and rx < RW and ry < RH and O[ry * RW + rx] == 1:
								inked = true
								break
					if inked:
						out[o4] = INK[0]
						out[o4 + 1] = INK[1]
						out[o4 + 2] = INK[2]
						out[o4 + 3] = 255
						continue
					var t: Array = stone if mat == Pieces.STONE else plank
					var data: PackedByteArray = t[0]
					var si := ((wy % int(t[2])) * int(t[1]) + (wx % int(t[1]))) * 4
					var k := 1.0
					# The contact shade under standing rock (the painter's own, laid again over the floor).
					for up in range(1, 8):
						if O[orow - up * RW + px] == 0:
							k = 0.72 + 0.04 * float(up - 1)
							break
					out[o4] = int(float(data[si]) * k)
					out[o4 + 1] = int(float(data[si + 1]) * k)
					out[o4 + 2] = int(float(data[si + 2]) * k)
					out[o4 + 3] = 255


## The 7 px contact shade on the ground under every built wall's face (66 percent growing to 93).
static func _wall_shade(x0: int, y0: int, out: PackedByteArray, O: PackedByteArray, walled: Dictionary) -> void:
	for ty in range(y0 - 1, y0 + CH):
		for tx in range(x0, x0 + CH):
			var c := int(walled.get(ty * SIZE + tx, 0))
			if c == 0 or c == Pieces.SIDE_DOOR:
				continue
			var b := Pieces.bars(walled, tx, ty)
			var py0 := (ty + 1 - y0) * T
			for u in T:
				if Pieces.first_row(b, u) >= T or (bool(b[5]) and u >= Pieces.BX0 and u < Pieces.BX1):
					continue
				var px := (tx - x0) * T + u
				for i in 7:
					var py := py0 + i
					if py < 0 or py >= PX or O[(py + PL) * RW + px + PL] == 0:
						continue
					var o4 := (py * PX + px) * 4
					var k := 0.66 + 0.045 * float(i)
					out[o4] = int(float(out[o4]) * k)
					out[o4 + 1] = int(float(out[o4 + 1]) * k)
					out[o4 + 2] = int(float(out[o4 + 2]) * k)


## The coverings. A mask first (0 nothing; 1 wood strip, its boards left to right; 2 stone strip; 5 wood strip, boards
## up the screen; 3 wood face; 4 stone face), then the pixels.
static func _covers(m, x0: int, y0: int, out: PackedByteArray, O: PackedByteArray, clad: Dictionary, covers: Array) -> void:
	var ox := x0 * T
	var oy := y0 * T
	var cm := PackedByteArray()
	cm.resize(MW * MW)
	var lo := Vector2i(MW, MW)
	var hi := Vector2i(-1, -1)
	for t: Vector2i in covers:
		var mat := int(clad[t.y * SIZE + t.x])
		var X := t.x * T - ox + M
		var Y0 := t.y * T - oy + M
		var box := Rect2i()
		if not _rock(m, t.x, t.y + 1):
			# Open ground south of it: the covering stands on the rock's face.
			var h := COVER_H if _rock(m, t.x, t.y - 1) else T
			box = Rect2i(X, Y0 + T - h, T, h)
			_mask(cm, box, 2 + mat)
			# The rock comes down over its top here and there (1 to 3 px wide, 1 or 2 deep, every 5 to 13 px).
			var s := Pieces.hash3(t.x, t.y, 77)
			var xx := s % 6
			while xx < T - 1:
				s = (s * 1103515245 + 12345) & 0x7fffffff
				var w := [1, 2, 2, 3][(s >> 8) % 4] as int
				var deep := [1, 1, 2][(s >> 12) % 3] as int
				_mask(cm, Rect2i(X + xx, Y0 + T - h, mini(w, T - xx), deep), 0)
				xx += w + 4 + (s >> 16) % 7
		else:
			if not _rock(m, t.x + 1, t.y):
				_mask(cm, Rect2i(X + T - CAP, Y0, CAP, T), 5 if mat == Pieces.WOOD else 2)
			if not _rock(m, t.x - 1, t.y):
				_mask(cm, Rect2i(X, Y0, CAP, T), 5 if mat == Pieces.WOOD else 2)
			if not _rock(m, t.x, t.y - 1):
				_mask(cm, Rect2i(X, Y0, T, CAP), mat)
			box = Rect2i(X, Y0, T, T)
		lo = lo.min(box.position)
		hi = hi.max(box.end)
	# The 8 x 8 corner where a front strip meets the side strip of the covered tile beside and above it.
	for t: Vector2i in covers:
		if _rock(m, t.x, t.y - 1) or not _rock(m, t.x, t.y + 1):
			continue
		for dx in [1, -1]:
			var above := Vector2i(t.x + dx, t.y - 1)
			if not clad.has(above.y * SIZE + above.x) or not _rock(m, above.x, above.y) or not _rock(m, t.x + dx, t.y):
				continue
			var box := Rect2i((t.x + dx) * T - ox + M + (0 if dx > 0 else T - CAP), t.y * T - oy + M, CAP, CAP)
			_mask(cm, box, int(clad[t.y * SIZE + t.x]), true)
			lo = lo.min(box.position)
			hi = hi.max(box.end)
	lo = (lo - Vector2i(3, 3)).max(Vector2i(M, M))
	hi = (hi + Vector2i(3, 3)).min(Vector2i(M + PX, M + PX))
	for my in range(lo.y, hi.y):
		var py := my - M
		var wy := oy + py
		for mx in range(lo.x, hi.x):
			var px := mx - M
			var c := cm[my * MW + mx]
			var o4 := (py * PX + px) * 4
			if O[(py + PL) * RW + px + PL] == 1:
				continue                  # open ground: nothing of a covering lies on it
			if c == 0:
				# The two rows of rock just over a covering's top are darkened (and what bites into it).
				var under := cm[(my + 1) * MW + mx]
				var under2 := cm[(my + 2) * MW + mx]
				if under == 3 or under == 4 or under2 == 3 or under2 == 4:
					out[o4] = int(float(out[o4]) * 0.72)
					out[o4 + 1] = int(float(out[o4 + 1]) * 0.72)
					out[o4 + 2] = int(float(out[o4 + 2]) * 0.72)
				continue
			var wx := ox + px
			var left := cm[my * MW + mx - 1]
			var right := cm[my * MW + mx + 1]
			var up := cm[(my - 1) * MW + mx]
			var down := cm[(my + 1) * MW + mx]
			if c == 3 or c == 4:
				# A face: the covering's picture read by world x, its bottom on its tile's bottom edge.
				var tx := wx / T
				var ty := wy / T
				if not (clad.has(ty * SIZE + tx) and _rock(m, tx, ty) and not _rock(m, tx, ty + 1)):
					ty += 1               # (the top of the covering of the tile below)
				var from_foot := (ty + 1) * T - 1 - wy
				var h := COVER_H if _rock(m, tx, ty - 1) else T
				var row := COVER_H - 1 - from_foot
				if from_foot >= h - CAP:
					row = h - 1 - from_foot
				var t: Array = tex["wood_cover_face" if c == 3 else "stone_cover_face"]
				var data: PackedByteArray = t[0]
				var si := (row * int(t[1]) + wx % int(t[1])) * 4
				var ink := (left != 3 and left != 4 and wx % T == 0) or (right != 3 and right != 4 and wx % T == T - 1)
				out[o4] = INK[0] if ink else data[si]
				out[o4 + 1] = INK[1] if ink else data[si + 1]
				out[o4 + 2] = INK[2] if ink else data[si + 2]
				# (It is a face to the light: lit from its own foot, fading up it.)
				var a := out[o4 + 3]
				if a == 0 or a > 120:
					out[o4 + 3] = clampi(from_foot + 1, 1, 120)
				continue
			# A strip of the covering's top, ink round it; where its edge meets the rock, about one pixel in six is rock.
			var edge := left == 0 or right == 0 or up == 0 or down == 0
			if edge and Pieces.hash3(wx, wy, 53) % 100 < 16 and _rock_beside(O, cm, px, py, mx, my):
				continue
			if edge:
				out[o4] = INK[0]
				out[o4 + 1] = INK[1]
				out[o4 + 2] = INK[2]
				continue
			var t: Array = tex["stone_wall_top" if c == 2 else ("wood_wall_top_upright" if c == 5 else "wood_wall_top")]
			var data: PackedByteArray = t[0]
			var si := ((wy % int(t[2])) * int(t[1]) + wx % int(t[1])) * 4
			out[o4] = data[si]
			out[o4 + 1] = data[si + 1]
			out[o4 + 2] = data[si + 2]


## Is one of the four pixels beside chunk pixel (px, py) rock that no covering lies on?
static func _rock_beside(O: PackedByteArray, cm: PackedByteArray, px: int, py: int, mx: int, my: int) -> bool:
	for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		if cm[(my + int(d[1])) * MW + mx + int(d[0])] == 0 and O[(py + int(d[1]) + PL) * RW + px + int(d[0]) + PL] == 0:
			return true
	return false


static func _mask(cm: PackedByteArray, box: Rect2i, v: int, only_empty := false) -> void:
	var xa := maxi(box.position.x, 1)
	var xb := mini(box.end.x, MW - 1)
	for y in range(maxi(box.position.y, 1), mini(box.end.y, MW - 2)):
		var r := y * MW
		for x in range(xa, xb):
			if not only_empty or cm[r + x] == 0:
				cm[r + x] = v
