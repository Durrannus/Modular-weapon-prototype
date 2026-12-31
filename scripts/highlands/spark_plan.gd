extends RefCounted
## Where the FORGE SPARKS lie on a land (the Game Bible, Progression doc, "Core loop, Memory and Forge Sparks", and the
## Highlands doc's loot): about five a world, picked from ten or twelve places, each in a small open pocket buried in the
## rock that you dig into. No two in the same area, at least one in each of the inner, the middle and the outer ring,
## never at a named place or in one of the rooms where something else is hidden. What happens there is forge_sparks.gd's.
##
## Nothing here changes how the land is made, or the land itself: a pocket stays plain rock until somebody digs into it
## (forge_sparks.gd then digs the rest of it, which the world's save keeps as it keeps any digging). So it needs no veil
## of its own, no other place's number moves, and an older world gets its Sparks when it is next opened.
##
## This runs on the thread that lays the land: the map and plain values only, no nodes and no pictures. The same land
## always gives the same places, from dice of their own ("the Forge Sparks' pockets").

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")

const SPARKS := 5                    # Forge Sparks in a world
const SPOTS := 12                    # places they are picked from
const APART := 36.0                  # tiles between two places, at least ...
const APART_LEAST := 24.0            # ... and where a ring is too full for that
const IN := [4, 5, 6]                # tiles from the open ground's edge to a pocket's middle: near enough to see its light
const FROM_BASE := 14.0              # tiles past the clearing's edge before the first may lie
const FROM_SITE := 9.0               # tiles past a named place's own edge
const FROM_THING := 6.0              # tiles from a chest, a buried cache or anything else that is somebody's


## {spots: [{tile (the pocket's middle), ring (1 to 3), pocket (the open place it lies by)}], order: [numbers of spots:
## the order they are picked in]}. `avoid`: tiles to keep FROM_THING away from, or [tile, how far] (chests, caches, a way
## nothing may be buried on: whatever the other plans say).
static func make(map: LandMap, avoid: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the Forge Sparks' pockets"])
	var keep: Array = []
	for a in avoid:
		if a is Vector2i:
			keep.append([Vector2(a), FROM_THING])
		elif a is Array and a.size() == 2 and a[0] is Vector2i:
			keep.append([Vector2(a[0] as Vector2i), float(a[1])])
	for name in map.sites:
		var s: Dictionary = map.sites[name]
		var r := 6.0
		var at: Vector2 = s.get("at", Vector2.ZERO)
		if s.has("pocket"):
			var p: Dictionary = map.pockets[int(s["pocket"])]
			at = p["at"]
			r = maxf(float(p["rx"]), float(p["ry"]))
		keep.append([at, r + FROM_SITE])
	var by_ring := {1: [], 2: [], 3: []}
	for k in map.pockets.size():
		var p: Dictionary = map.pockets[k]
		var ring := int(p.get("ring", 0))
		if by_ring.has(ring) and not bool(p.get("sealed", false)) and not bool(p.get("gate", false)) and not bool(p.get("glen", false)) and str(p.get("site", "")) == "":
			by_ring[ring].append(k)
	var spots: Array = []
	for ring: int in [1, 2, 3]:
		var list: Array = by_ring[ring]
		_shuffle(list, rng)
		var want := SPOTS / 3
		var got := 0
		for apart: float in [APART, APART_LEAST]:
			for k: int in list:
				if got >= want:
					break
				if spots.any(func(o): return int(o["pocket"]) == k):
					continue
				var tile := _beside(map, map.pockets[k], rng, keep, spots, apart)
				if tile != LandMap.NOWHERE:
					spots.append({"tile": tile, "ring": ring, "pocket": k})
					got += 1
	# One from each ring first, then the rest as the dice have them.
	var order: Array = range(spots.size())
	_shuffle(order, rng)
	var first: Array = []
	for ring: int in [1, 2, 3]:
		for n: int in order:
			if int(spots[n]["ring"]) == ring:
				first.append(n)
				break
	return {"spots": spots, "order": first + order.filter(func(n): return not (n in first))}


## The tiles of the pocket whose middle is `tile`: three by three, one or two of its corners left rock.
static func room(tile: Vector2i) -> Array:
	var out: Array = []
	var corner := posmod(tile.x * 7 + tile.y * 13, 4)
	var more := posmod(tile.x * 5 + tile.y * 3, 3) == 0
	for j in range(-1, 2):
		for i in range(-1, 2):
			if i != 0 and j != 0:
				var n := (1 if i > 0 else 0) + (2 if j > 0 else 0)
				if n == corner or (more and n == 3 - corner):
					continue
			out.append(tile + Vector2i(i, j))
	return out


## Which SPARKS of the places a world has: the first in the order that nobody has dug into or built on, with one from
## each ring if it can be. `left`: how many, for a world some of whose Sparks have been taken.
static func pick(map: LandMap, plan: Dictionary, left := SPARKS) -> Array:
	var out: Array = []
	var spots: Array = plan.get("spots", [])
	var whole: Array = (plan.get("order", []) as Array).filter(func(n): return untouched(map, spots[n]["tile"]))
	for ring: int in [1, 2, 3]:
		for n: int in whole:
			if int(spots[n]["ring"]) == ring and out.size() < left:
				out.append(n)
				break
	for n: int in whole:
		if out.size() < left and not (n in out):
			out.append(n)
	return out.map(func(n): return spots[n]["tile"])


## Is the pocket at `tile` still rock all through and all round, with nothing of anybody's on it?
static func untouched(map: LandMap, tile: Vector2i) -> bool:
	for j in range(-2, 3):
		for i in range(-2, 3):
			var t := tile + Vector2i(i, j)
			var n := LandMap.key(t.x, t.y)
			if not LandMap.rocky(map.kind(t.x, t.y)) or map.clad.has(n) or map.walled.has(n):
				return false
	return true


## A place for a pocket in the rock beside open place `p`: straight out from its middle to its edge and IN tiles on.
static func _beside(map: LandMap, p: Dictionary, rng: RandomNumberGenerator, keep: Array, spots: Array, apart: float) -> Vector2i:
	var at: Vector2 = p["at"]
	for n in 20:
		var dir := Vector2.from_angle(rng.randf_range(0.0, TAU))
		var deep: int = IN[rng.randi_range(0, IN.size() - 1)]
		var far := 0.0
		var most := maxf(float(p["rx"]), float(p["ry"])) + 8.0
		# (The place's own open ground, from its middle out: where it first stops is its edge.)
		while far < most:
			var o := at + dir * (far + 0.5)
			if not map.walkable(floori(o.x), floori(o.y)):
				break
			far += 0.5
		if far < 2.0 or far >= most:
			continue
		var m := at + dir * (far + float(deep))
		var tile := Vector2i(floori(m.x), floori(m.y))
		if fits(map, tile) and _clear(map, Vector2(tile), keep, spots, apart) and _soft(map, at + dir * far, dir, deep):
			return tile
	return LandMap.NOWHERE


## Can any pickaxe dig straight in from the open ground's edge at `from`? (Granite in the way needs a bronze one.)
static func _soft(map: LandMap, from: Vector2, dir: Vector2, deep: int) -> bool:
	for n in deep * 2 + 1:
		var o := from + dir * (float(n) * 0.5)
		if map.is_granite(floori(o.x), floori(o.y)):
			return false
	return true


## Plain rock for the pocket and a tile all round it, nobody else's, and rock of any kind one more tile out.
static func fits(map: LandMap, tile: Vector2i) -> bool:
	if not map.region.grow(-6).has_point(tile):
		return false
	for j in range(-3, 4):
		for i in range(-3, 4):
			var x := tile.x + i
			var y := tile.y + j
			var k := map.kind(x, y)
			if not LandMap.rocky(k) or map.fixed(x, y) or map.veil_at(x, y) >= 0:
				return false
			if maxi(absi(i), absi(j)) <= 2 and (k != LandMap.ROCK or map.is_granite(x, y)):
				return false
	return true


static func _clear(map: LandMap, at: Vector2, keep: Array, spots: Array, apart: float) -> bool:
	var from_base := (at - map.base_at) / (map.base_r + Vector2(FROM_BASE, FROM_BASE))
	if from_base.length() < 1.0:
		return false
	for k in keep:
		if (k[0] as Vector2).distance_to(at) < float(k[1]):
			return false
	for o in spots:
		if Vector2(o["tile"] as Vector2i).distance_to(at) < apart:
			return false
	return true


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for n in range(a.size() - 1, 0, -1):
		var k := rng.randi_range(0, n)
		var was = a[n]
		a[n] = a[k]
		a[k] = was
