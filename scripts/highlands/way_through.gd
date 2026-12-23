extends RefCounted
## Whether somebody can still get by where something stands: asked on foot, for a body as wide as a player's, and not by
## the tiles. A boulder is a little more than a tile across, so one in a way two tiles wide leaves a tile free that
## nobody fits through. (The test bot's walk home, 23 December: 2 of 26 lands had a stretch shut off by a boulder, and 2
## the Watchpost shut off by the caravan's cart.)
##
## The map and plain values only: it runs on the thread that lays the land (highlands.gd `lay_land`). Nothing is random,
## and the same land always gives the same answer. Everything here is in the map's own pixels, 16 to a tile.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")

const BODY := 8.0            # half as wide as a player (player.gd's circle: 16 world units)
const ROOMY := 9.6           # the same with room to spare, for what the game itself puts down (a way a tile wide is 20 across)
const GIVE := 2.0            # how far rock and water stand back where the ground beside them is open (land_view.gd GIVE)
const STEP := 4              # places are tried this far apart
const ROUND := 5             # tiles looked at each way from the thing's own
const LEAST := 48            # places a stretch has at least to count: three tiles' worth. Less is a nook behind something
const FAR := 4000            # tiles gone over for a way round, before it is as good as none


## What stops you of one of the map's things, or an empty box.
static func box_of(t: Dictionary) -> Rect2:
	var info: Dictionary = Painter.thing_info(str(t["n"]))
	if not info.has("solid"):
		return Rect2()
	var size := Vector2(float(info["solid"][0]), float(info["solid"][1]))
	return Rect2(float(t["x"]) - size.x * 0.5, float(t["y"]) - size.y, size.x, size.y)


## Would (or does) `box` part ground that is one stretch without it, with no way round? `solids`: boxes that stand there
## and are not the map's things (chests, a ruin's walls). `own`: the map's thing that `box` is, if it is one. `body`: half
## as wide as whoever is to get by.
static func shuts(map: LandMap, box: Rect2, solids: Array = [], own = null, body := BODY) -> bool:
	var middle := Vector2i((box.get_center() / 16.0).floor())
	var first := middle - Vector2i(ROUND, ROUND)
	var wide := (ROUND * 2 + 1) * 16 / STEP + 1          # places in a row: the window's tiles, both edges with them
	var from := Vector2(first) * 16.0
	var free := PackedByteArray()
	free.resize(wide * wide)
	free.fill(1)
	for y in range(first.y - 1, first.y + ROUND * 2 + 2):
		for x in range(first.x - 1, first.x + ROUND * 2 + 2):
			if not _open(map, x, y):
				var l := GIVE if _open(map, x - 1, y) else 0.0
				var t := GIVE if _open(map, x, y - 1) else 0.0
				var r := GIVE if _open(map, x + 1, y) else 0.0
				var b := GIVE if _open(map, x, y + 1) else 0.0
				_fill(free, wide, Rect2(x * 16.0 + l, y * 16.0 + t, 16.0 - l - r, 16.0 - t - b), from, body)
	var window := Rect2(from, Vector2.ONE * float(ROUND * 2 + 1) * 16.0).grow(body)
	var span := LandMap.CHUNK * LandMap.TILE_PX
	for cy in range(floori(window.position.y / span), floori((window.end.y + 16.0) / span) + 1):
		for cx in range(floori(window.position.x / span), floori(window.end.x / span) + 1):
			for t in map.things_in(cx, cy):
				if own == null or not is_same(t, own):
					var it := box_of(t)
					if it.size.x > 0.0 and it.intersects(window):
						_fill(free, wide, it, from, body)
	for s: Rect2 in solids:
		if s.intersects(window):
			_fill(free, wide, s, from, body)
	var without := _stretches(free, wide)
	_fill(free, wide, box, from, body)
	var with := _stretches(free, wide)
	var parts := {}                                      # a stretch without the thing -> what it falls into with it
	for k in with["size"].size():
		if int(with["size"][k]) >= LEAST:
			var was: int = without["of"][int(with["first"][k])]
			parts[was] = (parts.get(was, []) as Array) + [k]
	for was in parts:
		var here: Array = parts[was]
		for k in range(1, here.size()):
			if not _way_round(map, first, wide, with["of"], here[0], here[k], solids):
				return true
	return false


static func _open(map: LandMap, x: int, y: int) -> bool:
	return map.inside(x, y) and map.walkable(x, y)


## Nobody's middle can be within `body` of `box`.
static func _fill(free: PackedByteArray, wide: int, box: Rect2, from: Vector2, body: float) -> void:
	var a := ((box.position - from - Vector2(body, body)) / STEP).ceil()
	var b := ((box.end - from + Vector2(body, body)) / STEP).floor()
	for y in range(maxi(int(a.y), 0), mini(int(b.y), wide - 1) + 1):
		var py := from.y + float(y * STEP)
		var dy := maxf(maxf(box.position.y - py, py - box.end.y), 0.0)
		for x in range(maxi(int(a.x), 0), mini(int(b.x), wide - 1) + 1):
			var px := from.x + float(x * STEP)
			var dx := maxf(maxf(box.position.x - px, px - box.end.x), 0.0)
			if dx * dx + dy * dy < (body - 0.05) * (body - 0.05):
				free[y * wide + x] = 0


## The stretches the free places make: {of: each place's stretch or -1, size: [places in each], first: [one place of each]}.
static func _stretches(free: PackedByteArray, wide: int) -> Dictionary:
	var of := PackedInt32Array()
	of.resize(free.size())
	of.fill(-1)
	var size: Array = []
	var first: Array = []
	for i in free.size():
		if free[i] == 0 or of[i] >= 0:
			continue
		var k := size.size()
		var todo := PackedInt32Array([i])
		of[i] = k
		var n := 0
		while n < todo.size():
			var at := todo[n]
			n += 1
			var x := at % wide
			if x > 0 and free[at - 1] == 1 and of[at - 1] < 0:
				of[at - 1] = k
				todo.append(at - 1)
			if x < wide - 1 and free[at + 1] == 1 and of[at + 1] < 0:
				of[at + 1] = k
				todo.append(at + 1)
			if at >= wide and free[at - wide] == 1 and of[at - wide] < 0:
				of[at - wide] = k
				todo.append(at - wide)
			if at + wide < free.size() and free[at + wide] == 1 and of[at + wide] < 0:
				of[at + wide] = k
				todo.append(at + wide)
		size.append(todo.size())
		first.append(i)
	return {"of": of, "size": size, "first": first}


## Can one get from stretch `a` to stretch `b` by the ground outside the window? Tile by tile, four ways, so only by
## ways a tile wide or more, and over no tile that something of `solids` stands on.
static func _way_round(map: LandMap, first: Vector2i, wide: int, of: PackedInt32Array, a: int, b: int, solids: Array) -> bool:
	var n := ROUND * 2 + 1
	var window := Rect2i(first, Vector2i(n, n))
	var starts := {}
	var ends := {}
	var stood := {}
	for s: Rect2 in solids:
		for y in range(floori((s.position.y + 3.0) / 16.0), ceili((s.end.y - 3.0) / 16.0)):
			for x in range(floori((s.position.x + 3.0) / 16.0), ceili((s.end.x - 3.0) / 16.0)):
				stood[Vector2i(x, y)] = true
	for k in n:
		var at := k * 16 / STEP + 8 / STEP               # (the middle of the window's edge at each of its tiles)
		for side in [[Vector2i(k, -1), at], [Vector2i(k, n), (wide - 1) * wide + at], [Vector2i(-1, k), at * wide], [Vector2i(n, k), at * wide + wide - 1]]:
			var t: Vector2i = first + (side[0] as Vector2i)
			if _open(map, t.x, t.y) and not stood.has(t):
				if of[side[1]] == a:
					starts[t] = true
				elif of[side[1]] == b:
					ends[t] = true
	if starts.is_empty() or ends.is_empty():
		return false
	var todo: Array = starts.keys()
	var seen := starts.duplicate()
	var k := 0
	while k < todo.size() and k < FAR:
		var t: Vector2i = todo[k]
		k += 1
		if ends.has(t):
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var u := t + d
			if not seen.has(u) and not stood.has(u) and not window.has_point(u) and _open(map, u.x, u.y):
				seen[u] = true
				todo.append(u)
	return false


## The boulders that shut a way are taken off the land, every time it is opened; what was taken off is given back.
## Only what the land was made with changes, so no save holds it and no older world is laid out again.
static func clear_boulders(map: LandMap) -> Array:
	var out: Array = []
	for t in map.things.filter(func(o): return str(o["n"]).begins_with("boulder_")):
		if _hemmed(map, Vector2i(int(t["x"]) / 16, (int(t["y"]) - 2) / 16)) and shuts(map, box_of(t), [], t):
			map.things.erase(t)
			LandMap._take_out(map._things_by_chunk, map.chunk_key(int(t["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(t["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), t)
			out.append(t)
	return out


## Has it rock or water within three tiles on two sides that face each other? (Most have not, and need no closer look.)
static func _hemmed(map: LandMap, at: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		var both := true
		for way: int in [1, -1]:
			var shut := false
			for k in range(1, 4):
				var t := at + d * way * k
				if not _open(map, t.x, t.y):
					shut = true
			both = both and shut
		if both:
			return true
	return false
