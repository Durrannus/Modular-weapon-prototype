extends RefCounted
## WHERE HOLLOWOAK FOREST LIES. "I want it exact opposite to market" (Darren, 31 December 2026): a line runs from the gate of
## Rattlecrown's Scrapyard (the goblins' market) through the cave, and where it leaves the Highlands' open ground on the other side
## is the MOUTH of the forest's main way. The forest is never turned: its ways in are along its top edge, or its bottom one where the
## line runs up the map. "The highlands is the central area with the other biomes connected to it in each corner" (Darren, the same
## day): it fills the corner on the line's side, and its main way in is at the end of that edge which is nearest to the line
## (`side`, forest_plan.gd). Where the line comes out at a side of the Highlands, the way soon bends down into it. The other three
## corners stay free: it never reaches past the middle of the sheet by more than half its own width.
## Only the map and plain values: it runs on the thread that lays the land, after everything else is cut into it.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Ways := preload("res://scripts/highlands/forest_ways.gd")
const ForestPlan := preload("res://scripts/forest/forest_plan.gd")

const BESIDE := 10.0               # tiles from the line that the mouth may lie: the open ground nearest the line's very end
const FIRST_AT := 27               # rows from the forest's edge to the way's first open place (forest_ways.gd)
const CLEAR := Vector2i(6, 12)     # tiles of plain rock at least between anything of the Highlands and the forest's ground (beside it, and at its near edge)
const LEAST := 24.0                # tiles from the mouth to that first place, at least: a way, not a door
const LOOK := 170                  # tiles from the mouth that are looked over for room


## -> {mouth: the tile, way: which way the line runs there, down: does the forest lie below, square: the mouth's number in `g`, squares: `g`, far: _far_from}. `g`: the Highlands in squares (forest_ways.gd).
static func line(crown: Dictionary, g: Dictionary) -> Dictionary:
	var mid := Vector2(LandMap.MID, LandMap.MID)
	var gate := mid + Vector2(0, -100)
	if crown.get("ok", false):
		var yard: Rect2i = crown["yard"]
		gate = Vector2((crown["gate"] as Vector2i).x if crown.has("gate") else yard.get_center().x, yard.end.y)
	var way := (mid - gate).normalized()
	var out := {"mouth": LandMap.NOWHERE, "way": way, "down": way.y >= 0.0}
	var from_out := _from_outside(g)
	out["squares"] = g
	for wide: float in [BESIDE, BESIDE * 3.0, BESIDE * 9.0]:         # (where players have built just there: as near to it as can be)
		var best := -INF
		for n in g["it"].size():
			if g["it"][n] != 2 or from_out[n] == 0:
				continue
			var t := Ways.ground(g, Vector2i(n % g["size"].x, n / g["size"].x))
			var off := t - mid
			var beside := absf(off.cross(way))
			if beside < wide and off.dot(way) > 60.0 and off.dot(way) - beside * 1.5 > best:
				best = off.dot(way) - beside * 1.5
				out["mouth"] = Vector2i(t)
				out["square"] = n
		if out["mouth"] != LandMap.NOWHERE:
			out["far"] = _far_from(g, out["square"])
			break
	return out


## The squares that can be come to through plain rock from beyond the Highlands (1), so that the mouth is never behind something else.
static func _from_outside(g: Dictionary) -> PackedByteArray:
	var size: Vector2i = g["size"]
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	var open := PackedInt32Array([size.x + 1])          # (its corner: always rock)
	out[size.x + 1] = 1
	while not open.is_empty():
		var n := open[-1]
		open.remove_at(open.size() - 1)
		if g["it"][n] != 0:
			continue
		for d: int in [-size.x - 1, -size.x, -size.x + 1, -1, 1, size.x - 1, size.x, size.x + 1]:
			var x := (n + d) % size.x
			var y := (n + d) / size.x
			if out[n + d] == 0 and g["it"][n + d] != 1 and x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1:
				out[n + d] = 1
				open.append(n + d)
	return out


## How far it is from the mouth to each square of plain rock, by plain rock alone (squares; INF: there is no way).
static func _far_from(g: Dictionary, mouth: int) -> PackedFloat32Array:
	var size: Vector2i = g["size"]
	var out := PackedFloat32Array()
	out.resize(size.x * size.y)
	out.fill(INF)
	var line := PackedInt32Array([mouth])
	out[mouth] = 0.0
	var next := 0
	while next < line.size():
		var n := line[next]
		next += 1
		for d: int in [-size.x, -1, 1, size.x, -size.x - 1, -size.x + 1, size.x - 1, size.x + 1]:
			var x := (n + d) % size.x
			var y := (n + d) / size.x
			var far := out[n] + (1.0 if absi(d) == 1 or absi(d) == size.x else 1.414)
			if x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1 and g["it"][n + d] == 0 and far < out[n + d] - 0.01:
				out[n + d] = far
				line.append(n + d)
	return out


## Where its own corner lies, and which end of its near edge the main way is at: {at, side, plan}; {} where there is no room at all.
## (The end away from the corner it fills; the other one only where there is no room so.)
static func place(map: LandMap, from: Dictionary, busy: Dictionary) -> Dictionary:
	var mouth := Vector2(from["mouth"])
	var way: Vector2 = from["way"]
	var down: bool = from["down"]
	var ends := _ends(map, down, busy)
	var out := {}
	var least := INF
	for side: int in [1, -1] if way.x <= 0.0 else [-1, 1]:
		if not out.is_empty():
			break
		var plan := ForestPlan.new(map.seed_value, ForestPlan.BELOW if down else ForestPlan.ABOVE, side)
		var in1 := roundi(plan.nodes[plan.node_of("in1")]["at"].x)
		for n in range(-LOOK / LandMap.CHUNK, LOOK / LandMap.CHUNK + 1):
			var edge := (floori(mouth.y / LandMap.CHUNK) + n) * LandMap.CHUNK
			var y := edge - (FIRST_AT if down else -FIRST_AT)
			if (y - mouth.y) * (1.0 if down else -1.0) < 0.0:
				continue                              # (the mouth would lie among the rows of the falls of rock, where no way goes)
			for x in range(int(mouth.x) - LOOK, int(mouth.x) + LOOK):
				var off := Vector2(x, y) - mouth
				if off.length() < LEAST or off.length() >= least:
					continue
				var worth := _walk(from, Vector2i(x, y)) + absf(off.cross(way)) * 0.6
				if worth >= least:
					continue
				var at := Vector2i(x - in1, edge if down else edge - ForestPlan.H)
				if _room(map, ends, at, down):
					least = worth
					out = {"at": at, "side": side, "plan": plan}
	return out


## The whole chunks a forest whose corner is `at` takes.
static func box(at: Vector2i) -> Rect2i:
	var c := LandMap.CHUNK
	var from := Vector2i(floori(float(at.x) / c) * c, floori(float(at.y) / c) * c)
	var end := at + Vector2i(ForestPlan.W, ForestPlan.H)
	return Rect2i(from, Vector2i(ceili(float(end.x) / c) * c, ceili(float(end.y) / c) * c) - from)


## Tiles from the mouth to a first open place here, by plain rock all the way (INF: there is none).
static func _walk(from: Dictionary, at: Vector2i) -> float:
	var g: Dictionary = from["squares"]
	var c := Vector2i((Vector2(at - g["from"]) / Ways.C).floor())
	var near := c.clamp(Vector2i.ONE, g["size"] - Vector2i(2, 2))      # (beyond the Highlands' own ground it is all plain rock)
	return (from["far"][near.y * g["size"].x + near.x] + Vector2(c).distance_to(Vector2(near))) * Ways.C


static func _room(map: LandMap, ends: PackedInt32Array, at: Vector2i, down: bool) -> bool:
	var its := box(at)
	if not LandMap.WHOLE.encloses(its):
		return false
	for x in range(maxi(its.position.x - CLEAR.x, map.region.position.x), mini(its.end.x + CLEAR.x, map.region.end.x)):
		var last := ends[x - map.region.position.x]
		if last + CLEAR.y > its.position.y if down else last - CLEAR.y < its.end.y:
			return false
	return true


## For every column of the Highlands: the last row, toward the forest, with anything in it but plain rock.
static func _ends(map: LandMap, down: bool, busy: Dictionary) -> PackedInt32Array:
	var r := map.region
	var out := PackedInt32Array()
	for x in range(r.position.x, r.end.x):
		var last := -LandMap.SIZE if down else LandMap.SIZE * 2
		for n in r.size.y:
			var y := r.end.y - 1 - n if down else r.position.y + n
			if map.kinds[LandMap.key(x, y)] != LandMap.ROCK or busy.has(Vector2i(x, y)):
				last = y
				break
		out.append(last)
	return out
