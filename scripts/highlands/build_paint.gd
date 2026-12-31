extends RefCounted
## BASE BUILDING PAINTED INTO THE LAND (version 143): laid floors, the shade at a wall's foot, and the rock and ground
## round a wall that stands on standing rock are part of a chunk's own picture, so the land's light falls on them as on
## any ground and rock, and nothing is cut off at a tile's edge (Darren, 22 December 2026: all light fades).
## (Until version 171 a wall on rock was painted flat onto it here; since 172 it is a wall like any other: build_art.gd.)
##
## Static, and run on the PAINTING THREADS, by painted_land.gd `paint` on its own frozen copy of the map (LandMap
## `laid`, `clad`, `walled`: only ever swapped for a new dictionary, never changed in place). Two calls:
##   `fill(O, squares(...))`   after the painter has decided open ground or rock: under a wall on rock the rock's outline
##                             is straight, and the ground runs in under the wall to the tile's middle.
##   `lay(m, cx, cy, out, O)`  at the end: floors on the open ground of their tiles (1 px ink where a floor ends on bare
##                             ground, the ground just outside a shade darker, a stone floor's rim nibbled, the floor
##                             beside an upright wall run on under it to the tile's middle), the 7 px contact shade
##                             under a built wall's face.
## (And last of all build_front.gd `uneven`, on the finished picture: the rock in front of a wall roughened.)
## A pixel is decided by its place in the world alone (hashes of world pixels), so chunks meet without a seam and a
## chunk painted twice comes out the same.
##
## With nothing built near a chunk both calls return at once and not a pixel of the land changes.
##
## The pictures are STAND-INS (art/build/, tools/new_art/cut_build.py).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Front := preload("res://scripts/highlands/build_front.gd")
const Art := preload("res://scripts/art.gd")

const T := 40                     # (painted_land.gd's own numbers: tests/highlands_build.gd checks they agree)
const CH := 16
const PX := CH * T
const PL := 80
const PB := 140
const RW := PX + PL * 2
const RH := PX + PL + PB
const INK := [11, 10, 9]
const OUT_SHADE := 0.78           # the ground just outside a floor
const SQUARE := 20                # how far into the open tile beside a wall on rock the ground is open for sure

static var ready := false
static var tex := {}              # name -> [PackedByteArray RGBA, width, height]


## Reads the pictures (on the main thread, before anything is built: build.gd `_ready`).
static func load_art() -> void:
	if ready:
		return
	for n in ["plank_floor", "stone_floor"]:
		var im := Art.image("res://art/build/%s.png" % n)
		if im == null:
			return
		im.convert(Image.FORMAT_RGBA8)
		tex[n] = [im.get_data(), im.get_width(), im.get_height()]
	ready = true


static func _rock(m, x: int, y: int) -> bool:
	return m.is_rock(x, y)


## Under a wall that stands on rock (`clad`; version 172) the rock is square, and the ground beside it runs in under the
## wall to the tile's middle, so the wall stands in its tile exactly as one on open ground does. `O` is the painter's
## open-or-rock mask (RW x RH, its pixel (0, 0) the world's (x0 * T - PL, y0 * T - PL)).
static func squares(m, x0: int, y0: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	var clad: Dictionary = m.clad
	if m.walled.is_empty():
		return out
	var found: Array = []
	for ty in range(y0 - 3, y0 + CH + 5):
		for tx in range(x0 - 3, x0 + CH + 3):
			if clad.has(LandMap.key(tx, ty)) and _rock(m, tx, ty):
				found.append(Vector2i(tx, ty))
	var ox := x0 * T - PL
	var oy := y0 * T - PL
	for t: Vector2i in found:
		out.append_array([t.x * T - ox, t.y * T - oy, T, T, 0])
	for t: Vector2i in found:
		for r: Rect2i in _ground_in(m, t):
			out.append_array([t.x * T + r.position.x - ox, t.y * T + r.position.y - oy, r.size.x, r.size.y, 1])
		if not _rock(m, t.x, t.y + 1):
			out.append_array([t.x * T - ox, t.y * T + T - oy, T, SQUARE, 1])
		if not _rock(m, t.x, t.y - 1):
			out.append_array([t.x * T - ox, t.y * T - SQUARE - oy, T, SQUARE, 1])
		if not _rock(m, t.x + 1, t.y):
			out.append_array([t.x * T + T - ox, t.y * T - oy, SQUARE, T, 1])
		if not _rock(m, t.x - 1, t.y):
			out.append_array([t.x * T - SQUARE - ox, t.y * T - oy, SQUARE, T, 1])
	out.append_array(Front.boxes(m, x0, y0, CH, ox, oy))
	return out


## What of rock tile `t` lies on the open side of the wall that stands on it (boxes in the tile's own pixels).
static func _ground_in(m, t: Vector2i) -> Array:
	var walled: Dictionary = m.walled
	var a := Pieces.arms(walled, t.x, t.y)
	var out: Array = []
	var level := T - Pieces.TH
	if a & (Pieces.N | Pieces.S) == 0 or a & Pieces.N == 0 and a & (Pieces.E | Pieces.W) != 0:
		if not _rock(m, t.x, t.y - 1):
			out.append(Rect2i(0, 0, T, level))       # a wall left to right with open ground behind it
	if a & (Pieces.N | Pieces.S) == 0:
		return out
	for side: Array in [[Pieces.W, -1, 0], [Pieces.E, 1, T / 2]]:
		var open := not _rock(m, t.x + int(side[1]), t.y)
		if a & int(side[0]) == 0:
			if open:
				out.append(Rect2i(int(side[2]), 0, T / 2, T))
		elif a & Pieces.N and (open or not _rock(m, t.x + int(side[1]), t.y - 1)):
			out.append(Rect2i(int(side[2]), 0, T / 2, level))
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
	var k := LandMap.key(tx, ty)
	if cache.has(k):
		return cache[k]
	var f := int(laid.get(k, 0))
	var out := [f, f]
	if f == 0:
		if walled.has(k) and Pieces.arms(walled, tx, ty) & (Pieces.N | Pieces.S):
			out = [int(laid.get(k - 1, 0)), int(laid.get(k + 1, 0))]
	cache[k] = out
	return out


## The floor at a pixel of the world (0: none): its tile's half, less the nibbled rim (stone: bites along every side
## that ends on bare ground; planks: only at their ends, left and right).
static func _floor_px(laid: Dictionary, walled: Dictionary, cache: Dictionary, wx: int, wy: int) -> int:
	var tx := floori(float(wx) / T)
	var ty := floori(float(wy) / T)
	var u := wx - tx * T
	var v := wy - ty * T
	var h := _halves(laid, walled, cache, tx, ty)
	var mat := int(h[0] if u < T / 2 else h[1])
	if mat == 0:
		return 0
	if u == 0 or u == T - 1:
		var nk := LandMap.key(tx + (-1 if u == 0 else 1), ty)
		if not laid.has(nk) and not walled.has(nk):
			var run := (wy >> 1) if mat == Pieces.STONE else (wy >> 2)
			if Pieces.hash3(wx, run, 31) % 100 < (30 if mat == Pieces.STONE else 34):
				return 0
	if mat == Pieces.STONE and (v == 0 or v == T - 1):
		var nk := LandMap.key(tx, ty + (-1 if v == 0 else 1))
		if not laid.has(nk) and not walled.has(nk) and Pieces.hash3(wx >> 1, wy, 37) % 100 < 30:
			return 0
	return mat


## Floors and the built walls' contact shade, painted into chunk (cx, cy)'s picture `out` (PX x PX RGBA).
static func lay(m, cx: int, cy: int, out: PackedByteArray, O: PackedByteArray) -> void:
	var laid: Dictionary = m.laid
	var walled: Dictionary = m.walled
	if not ready or (laid.is_empty() and walled.is_empty()):
		return
	var x0 := cx * CH
	var y0 := cy * CH
	var any_floor := false
	var any_wall := false
	for ty in range(y0 - 2, y0 + CH + 3):
		for tx in range(x0 - 2, x0 + CH + 2):
			var k := LandMap.key(tx, ty)
			if laid.has(k):
				any_floor = true
			if walled.has(k):
				any_wall = true
	if any_floor:
		_floors(m, x0, y0, out, O, laid, walled)
	if any_wall:
		_wall_shade(x0, y0, out, O, walled)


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
			var is_walled := walled.has(LandMap.key(tx, ty))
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
							if _floor_px(laid, walled, cache, nx, ny) != 0 or walled.has(LandMap.key(floori(float(nx) / T), floori(float(ny) / T))):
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
					var si := (posmod(wy, int(t[2])) * int(t[1]) + posmod(wx, int(t[1]))) * 4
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
			var c := Pieces.piece(walled, tx, ty)
			if c == 0 or c == Pieces.SIDE_DOOR:
				continue
			var form := Pieces.shape(walled, tx, ty)
			var on := Pieces.goes_on(walled, tx, ty)
			var py0 := (ty + 1 - y0) * T
			for u in T:
				if int(form[Pieces.part(u)]) >= T or bool(on[Pieces.part(u)]):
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
