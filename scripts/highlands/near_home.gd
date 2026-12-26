extends RefCounted
## Small things put right on a land after it has been made, so that no older world is laid out again (`WorldGen.GEN` stays
## as it is). Runs on the thread that lays the land: the map and plain values only. Called by highlands.gd `lay_land`.

const LandMap := preload("res://scripts/highlands/land_map.gd")

## TREES NEAR THE CAVE. The first thing anybody needs is wood, and in 60 of 100 worlds fewer than three trees stood within
## 30 tiles of the cave mouth, in 13 of them none (the test bot, 18 December). A NEW world has at least TREES there that
## can be walked to: what is missing is stood in little groves, by the rules the land's own groves are stood by
## (world_gen.gd `_groves`). Where they stand is written in the world's save ("home_trees") and read back from it, so an
## older world, which has no such list, keeps its land as it is. Felled, they are gone and grow back like any other tree.
const TREES := 6
const WITHIN := 30.0          # tiles from the cave mouth
const FROM := 8.0             # not in the yard before it, where the stations and the first walls go
const MIDDLE := 2.0           # clear of an open place's middle
const REACH := 2.8            # a grove's trees stand this near its first one ...
const APART := 1.9            # ... and this far from each other
const ROOM := 2.2             # and this far from anything else that stands
const SPOKEN := 4.0           # tiles from what is spoken for: chests, stations, camps, waystones
const GROVES_APART := 7.0


## Two of the Scrapyard's heaps side by side were one picture twice (the Overseer, 23 December): every other heap is
## turned round. Only how it is drawn: it lies where it lay.
static func turn_heaps(map: LandMap) -> void:
	var odd := false
	for t in map.things:
		if str(t["n"]).begins_with("heap_"):
			t["f"] = odd
			odd = not odd


static func is_tree(n: String) -> bool:
	return (n.begins_with("pine_") and n != "pine_stump") or n.begins_with("rowan_")


## How far over open ground every tile round the cave mouth is, as far as WITHIN goes: Vector2i -> steps.
static func round_home(map: LandMap) -> Dictionary:
	var from := Vector2i(map.spawn.floor())
	var seen := {from: 0}
	var todo: Array = [from]
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var u := t + d
			if not seen.has(u) and map.walkable(u.x, u.y) and Vector2(u - map.mouth).length() <= WITHIN + 2.0:
				seen[u] = int(seen[t]) + 1
				todo.append(u)
	return seen


## The trees within WITHIN tiles of the cave mouth that can be walked up to (`seen`: `round_home`).
static func trees_near(map: LandMap, seen: Dictionary) -> int:
	var n := 0
	for th in map.things:
		var at := Vector2(th["x"], th["y"]) / 16.0
		if is_tree(str(th["n"])) and at.distance_to(Vector2(map.mouth)) <= WITHIN and seen.has(Vector2i(at.floor())):
			n += 1
	return n


## The trees a new world gets: [[name, x, y, flipped (0 or 1)]] with their feet in map pixels. `spoken`: tiles that are
## spoken for. None where enough stand already.
static func trees(map: LandMap, spoken: Array) -> Array:
	var seen := round_home(map)
	var have := trees_near(map, seen)
	var out: Array = []
	if have >= TREES:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "trees near the cave"])
	var want := TREES + rng.randi() % 3 - have
	# (A cave with little open ground round it: closer to the ways and the rock; then, on the smaller land with its wide
	# main ways, right beside a path, the crown over it.)
	for tight: int in ([0, 1] if map.form == LandMap.FIRST else [0, 1, 2]):
		var spots := _spots(map, seen, spoken, tight)
		var groves: Array = []
		var stood: Array = out.map(func(t): return Vector2(t[1], t[2]) / 16.0)
		while out.size() < want:
			var firsts: Array = spots.filter(func(s): return groves.all(func(o): return Vector2(s - o).length() >= (GROVES_APART if tight == 0 else 3.0)) \
				and stood.all(func(o): return (Vector2(s) + Vector2(0.5, 0.7)).distance_to(o) >= ROOM))
			if firsts.is_empty():
				break
			var first: Vector2i = firsts[rng.randi() % firsts.size()]
			groves.append(first)
			var here: Array = [first]
			var many := mini(2 + rng.randi() % 3, want - out.size())
			for k in range(1, many):
				var close: Array = spots.filter(func(s): return Vector2(s - first).length() <= REACH and here.all(func(o): return Vector2(s - o).length() >= APART) \
					and stood.all(func(o): return (Vector2(s) + Vector2(0.5, 0.7)).distance_to(o) >= APART))
				if close.is_empty():
					break
				here.append(close[rng.randi() % close.size()])
			for k in here.size():
				var t: Vector2i = here[k]
				var kind := "rowan_%d" % (rng.randi() % 3) if k > 0 and k == here.size() - 1 and rng.randf() < 0.5 else "pine_%d" % (rng.randi() % 6)
				out.append([kind, t.x * 16 + 4 + rng.randi() % 9, t.y * 16 + 9 + rng.randi() % 5, rng.randi() % 2])
				stood.append(Vector2(out[-1][1], out[-1][2]) / 16.0)
		if out.size() + have >= TREES:
			break
	return out


## Where one can stand: moor all round it, off the ways between the open places and clear of their middles, of what
## stands and of what is spoken for.
static func _spots(map: LandMap, seen: Dictionary, spoken: Array, tight: int) -> Array:
	var mouth := Vector2(map.mouth)
	var near := func(at: Vector2) -> bool: return at.distance_to(mouth) <= WITHIN + 8.0
	var things: Array = map.things.map(func(t): return Vector2(t["x"], t["y"]) / 16.0).filter(near)
	things.append_array(map.animals.map(func(a): return Vector2(a["x"], a["y"]) / 16.0).filter(near))
	var taken: Array = spoken.filter(func(t): return t is Vector2i and near.call(Vector2(t)))
	var middles: Array = map.pockets.map(func(p): return p["at"])
	var ways: Array = []
	for l in map.links:
		var a := int(l["a"])
		var b := int(l["b"])
		if a >= 0 and b >= 0 and a < middles.size() and b < middles.size():
			if Geometry2D.get_closest_point_to_segment(mouth, middles[a], middles[b]).distance_to(mouth) <= WITHIN + 4.0:
				ways.append([middles[a], middles[b]])
	middles = middles.filter(near)
	var off: float = [2.0, 1.2, 0.0][tight]
	var out: Array = []
	for t: Vector2i in seen:
		var here := Vector2(t) + Vector2(0.5, 0.7)
		var far := here.distance_to(mouth)
		if far < FROM or far > WITHIN - 1.0 or not _moor(map, t, tight):
			continue
		if ways.any(func(w): return Geometry2D.get_closest_point_to_segment(here, w[0], w[1]).distance_to(here) < off) \
				or middles.any(func(o): return here.distance_to(o) < MIDDLE) or things.any(func(o): return here.distance_to(o) < ROOM) \
				or taken.any(func(o): return Vector2(o).distance_to(Vector2(t)) < SPOKEN) \
				or map.keeps.any(func(r): return (r as Rect2i).grow(2).has_point(t)):
			continue
		out.append(t)
	return out


## Grass, scrub or heath on it and all round it; no path, yard or water a tree's crown would hang over (tight 2: over a
## path it may).
static func _moor(map: LandMap, t: Vector2i, tight: int) -> bool:
	for j in range([-3, -2, 0][tight], 2):
		for i in range(-1, 2):
			if not map.inside(t.x + i, t.y + j):
				return false
			var k := map.kind(t.x + i, t.y + j)
			if k == LandMap.PATH or k == LandMap.YARD or k == LandMap.WATER or k == LandMap.FLOOR:
				return false
			if j >= -1 and not (k == LandMap.GRASS or k == LandMap.SCRUB or k == LandMap.HEATH):
				return false
	return true


## Puts them on the land. Not a change of a player's, so the save's own list of changes does not hold them.
static func stand(map: LandMap, list: Array) -> void:
	for t in list:
		map.stamp_thing({"n": t[0], "x": t[1], "y": t[2], "f": t[3] == 1})


## A save's list, read with care: anything odd in it is left out.
static func from_save(map: LandMap, list) -> Array:
	var out: Array = []
	if list is Array:
		for t in list:
			if t is Array and t.size() >= 4 and is_tree(str(t[0])) and map.inside(int(t[1]) / 16, int(t[2]) / 16):
				out.append([str(t[0]), int(t[1]), int(t[2]), int(t[3])])
	return out
