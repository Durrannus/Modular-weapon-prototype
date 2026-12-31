extends RefCounted
## WHERE HOLLOWOAK FOREST LIES. "I want it exact opposite to market" (Darren, 31 December 2026): a line runs from the gate of
## Rattlecrown's Scrapyard (the goblins' market) through the cave, and where it leaves the Highlands' open ground on the other side
## is the MOUTH of the forest's main way. Round that the forest takes a whole quarter of what lies round the Highlands, right up
## against them, with borders that wander (world_shape.gd: "have it more like an area like we did in the map", Darren, the same day).
##
## How far out the Highlands go in each direction (`outline`) is worked out once, when a world first gets its forest, and is in its
## save from then on: whatever is dug or built out there later, no border ever moves.
## Only the map and plain values: it runs on the thread that lays the land, after everything else is cut into it.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Ways := preload("res://scripts/highlands/forest_ways.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")

const ROOM_IN := 24                # tiles from a gate into the forest that must be its own ground ...
const OFF_SIDES := 16.0            # ... and this far from its outer edges
const FIRST_IN := 15               # tiles in from a gate that the first glade lies (forest_plan.gd ENTRY) ...
const OFF_HILLS := 6.0             # ... which is this far past the Highlands' edge at the least
const BESIDE := 10.0               # tiles from the line that the mouth may lie: the open ground nearest the line's very end


## -> {mouth: the tile, way: which way the line runs there}. `g`: the Highlands in squares (forest_ways.gd).
static func line(crown: Dictionary, g: Dictionary) -> Dictionary:
	var mid := Vector2(LandMap.MID, LandMap.MID)
	var gate := mid + Vector2(0, -100)
	if crown.get("ok", false):
		var yard: Rect2i = crown["yard"]
		gate = Vector2((crown["gate"] as Vector2i).x if crown.has("gate") else yard.get_center().x, yard.end.y)
	var way := (mid - gate).normalized()
	var out := {"mouth": LandMap.NOWHERE, "way": way}
	var from_out := _from_outside(g)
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
		if out["mouth"] != LandMap.NOWHERE:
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


## How far out the Highlands go, by direction: all that isn't plain rock, and all of `busy` ({tile: anything}: what players built and what lies hidden).
static func outline(map: LandMap, busy: Dictionary) -> PackedFloat32Array:
	var reach := PackedFloat32Array()
	reach.resize(Shape.RIMS)
	var r := map.region
	var tell := func(x: int, y: int) -> void:
		var d := Vector2(x + 0.5 - LandMap.MID, y + 0.5 - LandMap.MID)
		var k := Shape.direction(d.angle())
		reach[k] = maxf(reach[k], d.length())
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			# (What has its like on every side is nobody's outermost.)
			var i := LandMap.key(x, y)
			if map.kinds[i] != LandMap.ROCK and (map.kinds[i - 1] == LandMap.ROCK or map.kinds[i + 1] == LandMap.ROCK or map.kinds[i - LandMap.ROW] == LandMap.ROCK or map.kinds[i + LandMap.ROW] == LandMap.ROCK):
				tell.call(x, y)
	for t: Vector2i in busy:
		tell.call(t.x, t.y)
	return Shape.rims(reach)


## Which way the line runs, in the shape's whole numbers.
static func way_of(from: Dictionary) -> int:
	return posmod(roundi((from["way"] as Vector2).angle() / TAU * Shape.WAYS), Shape.WAYS)


## Every place where a way could go from the Highlands' chunks into the forest's: the middle of a side between two of them.
## -> [{at: the forest's first tile there (Vector2), out: which way the Highlands lie, turn: its direction from the cave}]
static func gates(shape: Shape) -> Array:
	var them: Array = []
	for no in shape.chunks.size():
		if shape.chunks[no] != Shape.SEAM:
			continue
		var c := Shape.chunk_at(no)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var half := LandMap.CHUNK / 2
			var at := Vector2(c * LandMap.CHUNK + Vector2i(half, half) + d * (half - 1 if d.x + d.y > 0 else half))
			if shape.is_theirs(c + d) and _runs_in(shape, at, d):
				them.append({"at": at, "out": d, "turn": (at - Shape.MID).angle()})
	return them


## Is it the forest's own ground straight in from there, with room round a way's first tiles and at its end?
static func _runs_in(shape: Shape, at: Vector2, d: Vector2i) -> bool:
	if not range(0, ROOM_IN + 1, 3).all(func(k): return shape.owner_of(floori(at.x) - d.x * k, floori(at.y) - d.y * k) != Shape.NOBODY):
		return false
	var first := at - Vector2(d) * FIRST_IN
	shape.look(first)
	return shape.out > OFF_HILLS and _room(shape, first) and _room(shape, at - Vector2(d) * ROOM_IN)


## Is there forest (or the Highlands) all round a place, OFF_SIDES tiles out?
static func _room(shape: Shape, at: Vector2) -> bool:
	for r: float in [OFF_SIDES, OFF_SIDES * 0.66, OFF_SIDES * 0.33]:
		for k in 12:
			var p := at + Vector2.from_angle(TAU * k / 12.0) * r
			if shape.is_theirs(Vector2i(floori(p.x) >> 4, floori(p.y) >> 4)):
				continue
			shape.look(p)
			if shape.within() <= 0.0:
				return false
	return true
