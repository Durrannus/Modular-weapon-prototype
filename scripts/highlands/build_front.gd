extends RefCounted
## ROCK IN FRONT OF A WALL (version 173). Darren, 30 December 2026: "If there's rock below a wall it has to look like the
## rock is in front of the wall not other way round. So have the rock below it come half way up the wall and you can see
## the top but not the bottom of the wall".
##
## Where the tile below a wall (or a door) is rock, that rock stands RISE of our pixels higher, half way up the face. The
## painter paints it so (`boxes`, laid into its open-or-rock mask with build_paint.gd `squares`), so it has the land's
## own rim, top, snow, ore and marks for the light; and that part of the chunk's picture is drawn once more over the
## wall (`Front`, a node of build.gd's, sorted just after the wall and before a torch on it), through the chunk's own
## light shader. A look only: nothing here blocks, is saved, or is heard of by the rooms.
##
## Everything is worked out from the map and a pixel's place in the world, so the painter (on its thread) and the node
## find the same edge, and neighbouring tiles and chunks meet.

const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

const T := Pieces.T
const RISE := 28                  # half of the face's 56
const SHOULDER := 14              # where the rock ends, or the wall does, it falls away over this many columns
const OVER := SHOULDER + 2        # columns looked at past the tile's sides
const DEEP := 24                  # how far into the rock's own tile it is made rock for sure (its natural edge wobbles there)
const NONE := T
const CH := LandMap.CHUNK
const LEDGE := [3, 7, 10]         # an end falls away in facets: about this far in ...
const DROP := [15, 7, 3]          # ... it is this much lower (each end its own, `_end`)
const BEND := 7                   # how far a line in the painting (a step's side, a face's top) is pushed about (`uneven`)
const GRID := 4                   # (that push is worked out this often)
const KEEP := 256                 # finished pieces kept at most
const AFTER := 0.3                # sorted this far after its wall: past a door's leaf (0.2), before a torch (0.4)


## Is the pixel column `u` of tile (x, y) rock along its top edge (what a wall there has in front of it)? `u` may lie in
## a tile beside it.
static func _rock_at(m, x: int, y: int, u: int) -> bool:
	var tx := x + floori(float(u) / T)
	if not m.is_rock(tx, y):
		return false
	var k := LandMap.key(tx, y)
	if not m.walled.has(k):
		return true
	# (A wall on that rock: it hides what is behind it by itself, and the ground may run in under it.)
	var c := u - (tx - x) * T
	if int(Pieces.shape(m.walled, tx, y)[Pieces.part(c)]) < T:
		return false
	var a := Pieces.arms(m.walled, tx, y)
	if a & (Pieces.N | Pieces.S) == 0:
		return true
	return m.is_rock(tx + (-1 if c < T / 2 else 1), y)


## Does a wall or a door show its face in column `u` of tile (x, y)?
static func _face_at(walled: Dictionary, x: int, y: int, u: int) -> bool:
	var tx := x + floori(float(u) / T)
	if not walled.has(LandMap.key(tx, y)):
		return false
	var n := Pieces.part(u - (tx - x) * T)
	return int(Pieces.shape(walled, tx, y)[n]) < T and not bool(Pieces.goes_on(walled, tx, y)[n])


## A chipped edge, up and down by some 5 pixels, the same wherever it is asked for.
static func _chip(wx: int, wy: int) -> int:
	var out := 0.0
	for o: Array in [[11, 3.6, 51], [4, 1.8, 53]]:
		var n: int = o[0]
		var f := float(posmod(wx, n)) / float(n)
		var a := float(Pieces.hash3(floori(float(wx) / n), wy, o[2]) % 1000) / 500.0 - 1.0
		var b := float(Pieces.hash3(floori(float(wx) / n) + 1, wy, o[2]) % 1000) / 500.0 - 1.0
		out += lerpf(a, b, f) * float(o[1])
	return roundi(out)


## One end of a stretch of rock (its last column is world column `wx`; `side` which end), as [how far in, how much
## lower] four times: broken in facets, not a round arch, and no two ends the same (the Overseer, 30 December: a single
## rock "is a smooth, even arch and looks like a gravestone").
static func _end(wx: int, wy: int, side: int) -> Array:
	var h := Pieces.hash3(wx, wy, 57 + side)
	var low := (h >> 12) % 3 * 2          # (0, 2 or 4 more: a lower shoulder)
	var out: Array = [[0, RISE]]
	for n in 3:
		out.append([int(LEDGE[n]) + (h >> (n * 2)) % 3 - 1, int(DROP[n]) + (h >> (n * 2 + 6)) % 4 - 1 + low])
	out.append([SHOULDER, 0])
	return out


## How much lower an end is, `d` columns in.
static func _down(end: Array, d: int) -> float:
	for n in range(1, end.size()):
		if d <= int(end[n][0]):
			var a: Array = end[n - 1]
			var b: Array = end[n]
			return lerpf(float(a[1]), float(b[1]), float(d - int(a[0])) / float(maxi(int(b[0]) - int(a[0]), 1)))
	return 0.0


## A rock with none beside it, how much lower at its column `u`: its peak off the middle, one side of it sloping away
## to a lower shoulder, and a chip or two out of it. By where it stands.
static func _lone(x: int, y: int, u: int) -> float:
	var h := Pieces.hash3(x, y, 61)
	var left := h & 1 == 0                # (the lower side)
	var peak := 25 + (h >> 1) % 5 if left else 10 + (h >> 1) % 5
	var away := peak - u if left else u - peak
	var out := 0.0
	if away > 0:
		out = minf(float(away) * 0.45, 8.0 + float((h >> 4) % 4))
		if away > 9 + (h >> 6) % 4:
			out += 3.0                    # (a ledge)
	for n in 1 + (h >> 8) % 2:
		var g := Pieces.hash3(x, y, 63 + n)
		var c := 8 + g % 24
		var wide := 2 + (g >> 5) % 2
		if absi(u - c) <= wide:
			out += float(3 + (g >> 7) % 3) - absf(u - c)
	return out


## The first row of tile (x, y) the rock below reaches up to, for each column from -OVER to T + OVER - 1 (NONE: it does
## not), or [] when no wall on this tile has rock in front of it.
static func edge(m, x: int, y: int) -> PackedInt32Array:
	if not (m.is_rock(x, y + 1) or m.is_rock(x - 1, y + 1) or m.is_rock(x + 1, y + 1)):
		return PackedInt32Array()
	# (Asked for several times in each painting: kept until a wall or a rock near by changes.)
	var near := PackedInt32Array()
	for j in range(-2, 3):
		for i in range(-3, 4):
			near.append(int(m.walled.get(LandMap.key(x + i, y + j), 0)))
	for i in range(-2, 3):
		near.append(1 if m.is_rock(x + i, y + 1) else 0)
	var k := LandMap.key(x, y)
	_kept_lock.lock()
	var had: Array = _edges.get(k, [])
	_kept_lock.unlock()
	if not had.is_empty() and had[0] == near:
		return (had[1] as PackedInt32Array).duplicate()
	var out := _edge(m, x, y)
	_kept_lock.lock()
	if _edges.size() >= KEEP * 4:
		_edges.clear()
	_edges[k] = [near, out]
	_kept_lock.unlock()
	return out.duplicate()


static func _edge(m, x: int, y: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := T + OVER * 2
	var rock := PackedByteArray()
	var full := PackedByteArray()
	rock.resize(n)
	full.resize(n)
	var any := false
	for i in n:
		var u := i - OVER
		rock[i] = 1 if _rock_at(m, x, y + 1, u) else 0
		full[i] = 1 if rock[i] == 1 and _face_at(m.walled, x, y, u) else 0
		any = any or full[i] == 1 and u >= 0 and u < T
	if not any:
		return out
	var alone: bool = m.is_rock(x, y + 1) and not m.is_rock(x - 1, y + 1) and not m.is_rock(x + 1, y + 1)
	out.resize(n)
	for i in n:
		out[i] = NONE
		if rock[i] == 0:
			continue
		# How far in from where the rock ends, and how near a wall it stands in front of.
		var u := i - OVER
		var down := 0.0
		for s in range(1, SHOULDER):
			if i - s >= 0 and rock[i - s] == 0:
				down = maxf(down, _down(_end(x * T + u - s, y, 0), s))
				break
		for s in range(1, SHOULDER):
			if i + s < n and rock[i + s] == 0:
				down = maxf(down, _down(_end(x * T + u + s, y, 1), s))
				break
		if full[i] == 0:
			var off := SHOULDER
			var at := 0
			for s in range(1, SHOULDER):
				if i - s >= 0 and full[i - s] == 1 or i + s < n and full[i + s] == 1:
					off = s
					at = 1 if i - s >= 0 and full[i - s] == 1 else 0
					break
			if off == SHOULDER:
				continue
			down = maxf(down, _down(_end(x * T + u + (SHOULDER - off) * (1 if at == 1 else -1), y, at), SHOULDER - off))
		if alone:
			down += _lone(x, y, u)
		var row := T - RISE + roundi(down) + _chip(x * T + u, y)
		if row < T - 2:
			out[i] = maxi(row, 2)
	return out


## The boxes of rock for the painter (build_paint.gd `squares`; its region begins at world pixel (ox, oy)).
static func boxes(m, x0: int, y0: int, ch: int, ox: int, oy: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	var walled: Dictionary = m.walled
	for y in range(y0 - 3, y0 + ch + 4):
		for x in range(x0 - 3, x0 + ch + 3):
			if not walled.has(LandMap.key(x, y)):
				continue
			var e := edge(m, x, y)
			if e.is_empty():
				continue
			for r: Array in _runs(e, 0, e.size()):
				var u: int = r[0]
				# (Beside the tile only on bare ground: a wall there has its own, and rock is rock already.)
				if (u < 0 and (walled.has(LandMap.key(x - 1, y)) or m.is_rock(x - 1, y))) or (u >= T and (walled.has(LandMap.key(x + 1, y)) or m.is_rock(x + 1, y))):
					continue
				out.append_array([x * T + u - ox, y * T + int(r[2]) - oy, r[1], T - int(r[2]) + mini(DEEP, T - int(r[2])), 0])
	return out


## NO STRAIGHT LINE IN THE RAISED ROCK (the Overseer, 30 December, of a step between rock one tile deep and two: "a dead
## straight upright edge ... with a dead level line running left from it. That's the tile grid showing"). The land's
## painter takes a face's top and its sides from its foot and its tile, and the approved painting of the tops has long
## straight stone edges of its own; on a piece this small any of them reads as a cut. So in the raised rock and the tile it stands on every
## pixel of rock is taken from one a few pixels off, by a noise of its place in the world: all lines there are pushed
## about as the top edge is. Colours and the marks for the light move together; ground is never taken, nor moved.
## (Run on the chunk's finished picture, at the end of painted_land.gd `paint`.) A tile dug out is painted at once, not
## on a thread (land_view.gd `dug_now`), so each wall's finished piece is kept, and made again only when the painting
## under it has changed.
static func uneven(m, x0: int, y0: int, img: Image) -> Image:
	var walled: Dictionary = m.walled
	if walled.is_empty():
		return img
	var lay: Array = []
	for y in range(y0 - 1, y0 + CH):
		for x in range(x0, x0 + CH):
			if walled.has(LandMap.key(x, y)) and m.is_rock(x, y + 1):
				var e := edge(m, x, y)
				if not e.is_empty():
					lay.append(_piece(e, Vector2i(x, y), Vector2i(x0, y0), img))
	for l: Array in lay:          # (all taken from the picture first: a piece looks a little past its own tile)
		img.blit_rect(l[0], Rect2i(Vector2i.ZERO, (l[0] as Image).get_size()), l[1])
	return img


static var _edges := {}           # tile number -> [the walls and the rock near it, its edge]
static var _kept := {}            # the wall's tile and the chunk's -> [the painting under it, its edge, the piece, `_push`]
static var _kept_lock := Mutex.new()


## The finished piece for the wall on tile `t` in the picture of the chunk whose first tile is `o`: [picture, where].
static func _piece(e: PackedInt32Array, t: Vector2i, o: Vector2i, img: Image) -> Array:
	var whole := Rect2i(Vector2i.ZERO, img.get_size())
	var at := (t - o) * T
	var own := Rect2i(at, Vector2i(T, T * 2)).intersection(whole)
	var area := own.grow(BEND + 1).intersection(whole)
	var under := img.get_region(area).get_data()
	var key := Vector4i(t.x, t.y, o.x, o.y)
	_kept_lock.lock()
	var had: Array = _kept.get(key, [])
	_kept_lock.unlock()
	if not had.is_empty() and had[0] == under and had[1] == e:
		return [had[2], own.position]
	var push: PackedInt32Array = had[3] if not had.is_empty() else _push(t, own, at, whole.size)
	var made := _bend(e, under.to_int32_array(), push, own, area, at.x)
	_kept_lock.lock()
	if _kept.size() >= KEEP:
		_kept.clear()
	_kept[key] = [under, e, made, push]
	_kept_lock.unlock()
	return [made, own.position]


## For each pixel of `own` how far off the one it shows is, as (across + 32) + (down + 32) * 64. By place alone.
static func _push(t: Vector2i, own: Rect2i, at: Vector2i, size: Vector2i) -> PackedInt32Array:
	# (The push is worked out every GRID pixels and is even between.)
	var nx := T / GRID + 1
	var across := PackedFloat32Array()
	var down := PackedFloat32Array()
	for v in range(0, T * 2 + 1, GRID):
		for u in range(0, T + 1, GRID):
			across.append(_sway(t.x * T + u, t.y * T + v, false))
			down.append(_sway(t.x * T + u, t.y * T + v, true))
	var out := PackedInt32Array()
	for b in range(own.position.y, own.end.y):
		var v := b - at.y
		var g := float(v % GRID) / GRID
		for u in T:
			var a := at.x + u
			# (Nothing at the foot or at a chunk's own edge.)
			var by := mini(mini(T * 2 - v, mini(b, size.y - 1 - b)), mini(a, size.x - 1 - a))
			var much := minf(float(by) / 10.0, 1.0)
			var n := (v / GRID) * nx + u / GRID
			var f := float(u % GRID) / GRID
			var q := roundi(lerpf(lerpf(across[n], across[n + 1], f), lerpf(across[n + nx], across[n + nx + 1], f), g) * much)
			var r := roundi(lerpf(lerpf(down[n], down[n + 1], f), lerpf(down[n + nx], down[n + nx + 1], f), g) * much)
			out.append(clampi(q, -a, size.x - 1 - a) + 32 + (clampi(r, -b, size.y - 1 - b) + 32) * 64)
	return out


static func _bend(e: PackedInt32Array, under: PackedInt32Array, push: PackedInt32Array, own: Rect2i, area: Rect2i, left: int) -> Image:
	var out := PackedInt32Array()
	out.resize(own.size.x * own.size.y)
	var w := area.size.x
	var n := 0
	for b in own.size.y:
		var i := (own.position.y - area.position.y + b) * w + left - area.position.x
		for u in T:
			var c := under[i]
			if (c >> 24) & 255 != 255 and e[OVER + u] < NONE:         # (255: ground)
				var p := push[n]
				var from := under[i + (p & 63) - 32 + ((p >> 6) - 32) * w]
				if (from >> 24) & 255 != 255:
					c = from
			out[n] = c
			n += 1
			i += 1
	return Image.create_from_data(own.size.x, own.size.y, false, Image.FORMAT_RGBA8, out.to_byte_array())


## How far a place is pushed, -BEND to BEND: across (`down` false) or up and down. Along the line it breaks it swings
## to the other side every 8 to 20 pixels, by more or less each time, so no long line is left straight and none becomes
## an even zigzag; with a finer noise (4 pixels) in it.
static func _sway(wx: int, wy: int, down: bool) -> float:
	var salt := 71 if down else 81
	var along := float(wx if down else wy)
	var over := float(wy if down else wx)
	along += (_smooth(along / 23.0, over / 31.0, salt) - 0.5) * 20.0
	along /= 13.0
	var n := floori(along)
	var a := (0.1 + 0.6 * _smooth(float(n), over / 17.0, salt + 1)) * (1.0 if n & 1 == 0 else -1.0)
	var b := (0.1 + 0.6 * _smooth(float(n + 1), over / 17.0, salt + 1)) * (-1.0 if n & 1 == 0 else 1.0)
	var fine := (_smooth(float(wx) / 4.0, float(wy) / 4.0, salt + 2) - 0.5) * 0.6
	return (lerpf(a, b, along - float(n)) + fine) * float(BEND)


## A noise of a place, 0 to 1, smooth between whole numbers.
static func _smooth(x: float, y: float, salt: int) -> float:
	var i := floori(x)
	var j := floori(y)
	var top := lerpf(float(Pieces.hash3(i, j, salt) & 1023), float(Pieces.hash3(i + 1, j, salt) & 1023), x - float(i))
	var low := lerpf(float(Pieces.hash3(i, j + 1, salt) & 1023), float(Pieces.hash3(i + 1, j + 1, salt) & 1023), x - float(i))
	return lerpf(top, low, y - float(j)) / 1023.0


## Columns side by side with the same edge as one box: [first column, how many, row]. Cut at the tile's own sides.
static func _runs(e: PackedInt32Array, from: int, to: int) -> Array:
	var out: Array = []
	var i := from
	while i < to:
		var s := i
		while i < to and e[i] == e[s] and (i == s or (i - OVER) % T != 0):
			i += 1
		if e[s] < NONE:
			out.append([s - OVER, i - s, e[s]])
	return out


## The rock in front of the wall on one tile: that much of the chunk's picture, drawn over the wall. (Color(1, 1, 0) is
## how the light's shader knows it: it leaves the ground out, and lights it as the rock it is, not the wall's own tile.)
class Front extends Node2D:
	var tile := Vector2i.ZERO
	var runs: Array = []
	var tex: Texture2D
	var down := 0.0               # how far under the node the tile's bottom edge is, in the picture's pixels

	func _draw() -> void:
		if tex == null:
			return
		var at := Vector2(posmod(tile.x, CH), posmod(tile.y, CH)) * T
		for r: Array in runs:
			var from := Vector2(float(r[0]), float(r[2]))
			var size := Vector2(float(r[1]), T - float(r[2]))
			draw_texture_rect_region(tex, Rect2(from + Vector2(0, down - T), size), Rect2(at + from, size), Color(1, 1, 0))


## What of tile t's picture stands in front of its wall ([] nothing).
static func runs(m, t: Vector2i) -> Array:
	if not m.walled.has(LandMap.key(t.x, t.y)):
		return []
	var e := edge(m, t.x, t.y)
	if e.is_empty():
		return []
	for i in T:
		if not _face_at(m.walled, t.x, t.y, i):
			e[OVER + i] = NONE
	return _runs(e, OVER, OVER + T)


## The rock before the wall on tile number k, as the map has it now (from build.gd `_make`).
static func make(homes, k: int) -> void:
	var t: Vector2i = homes.tile_at(k)
	var r := runs(homes.map, t)
	var node: Front = homes.fronts.get(k)
	if r.is_empty():
		if node != null:
			node.queue_free()
			homes.fronts.erase(k)
		return
	if node == null:
		node = Front.new()
		node.tile = t
		node.down = (homes.SORT_BIAS - AFTER) / homes.PXU
		node.scale = Vector2(homes.PXU, homes.PXU)
		node.position = Vector2(float(t.x), float(t.y + 1)) * homes.TILE - Vector2(0, homes.SORT_BIAS - AFTER)
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node.add_to_group("unlit")       # (the land's own shader lights it)
		homes.world.add_child(node)
		homes.fronts[k] = node
	if node.runs != r:
		node.runs = r
		node.queue_redraw()


## Every frame: each piece shows the picture its chunk shows, and goes when its wall does. (It stays whole while the wall
## is seen through: whoever stands behind the wall stands above it.) A chunk painted anew has the walls on it looked at
## again (rock dug out below one, or put there).
static func keep(homes) -> void:
	if homes.land == null or (homes.map.walled.is_empty() and homes.fronts.is_empty()):
		return
	var chunks: Dictionary = homes.land.chunks
	for key in chunks:
		var s = chunks[key]["sprite"]
		if s == null or is_same(homes.front_pics.get(key), s.texture):
			continue
		homes.front_pics[key] = s.texture
		var at: Vector2i = (chunks[key]["at"] as Vector2i) * CH
		for y in CH:
			for x in CH:
				var k: int = LandMap.key(at.x + x, at.y + y)
				if homes.map.walled.has(k):
					make(homes, k)
	for key in homes.front_pics.keys():
		if not chunks.has(key):
			homes.front_pics.erase(key)
	for k in homes.fronts.keys():
		var node: Front = homes.fronts[k]
		if homes._rec(k).is_empty():
			node.queue_free()
			homes.fronts.erase(k)
			continue
		var c: Dictionary = chunks.get(LandMap.chunk_key(node.tile.x >> 4, node.tile.y >> 4), {})
		var s = c.get("sprite")
		var tex: Texture2D = s.texture if s != null else null
		if not is_same(tex, node.tex):
			node.tex = tex
			node.queue_redraw()
		node.material = s.material if s != null else null
