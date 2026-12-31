extends RefCounted
## THE SMALL FINDS OF HOLLOWOAK FOREST, where it is part of a world. The lab's forest has pegs where a find or a trap will be one
## day; a world has none, and nothing may be bare there (Darren, 28 December 2026: "there's always something round the corner so
## it's not boring"). So each of those spots holds one of four until its own thing is built: a crate somebody left, cut
## wood, a hide on a rack, or a patch of the ground's own plant; never what the two nearest hold. What and how much are Claude's.
##
## Only the map and plain values: `lay` runs on the thread that lays a land, with dice of its own.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plants := preload("res://scripts/forest/forest_plants.gd")

const KINDS := ["crate", "herbs", "wood", "rack"]
const PIECES := {"crate": ["crate", "crate_open", "Search the crate"], "wood": ["logs", "chips", "Take the wood"], "rack": ["rack", "rack_bare", "Take the hide"]}
const FAR := 3                           # it may stand so many tiles from its spot
const COINS := [2, 4]
const IN_CRATE := [["gut", 1], ["feather", 2], ["bottle", 1], ["oak_wood", 2], ["coal", 2]]
const WOOD := [3, 5]


static func lay(gen) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = gen.map.seed_value * 5113 + 41
	var had: Array = []                      # [tile, kind]
	for s in gen.map.spots:
		if not s["kind"] in ["find", "trap"]:
			continue
		var at: Vector2i = s["at"]
		var turn := dice.randi() % KINDS.size()
		had.sort_custom(func(a, b): return (a[0] - at).length_squared() < (b[0] - at).length_squared())
		var near := had.slice(0, 2).map(func(h): return h[1])
		var kind := "herbs"
		for k in KINDS.size():
			var it: String = KINDS[(turn + k) % KINDS.size()]
			if it in near:
				continue
			var there := at if it == "herbs" else _place(gen.map, at)
			if there != ForestMap.NOWHERE:
				kind = it
				at = there
				break
		had.append([at, kind])
		if kind == "herbs":
			for k in dice.randi_range(Plants.PATCH[0], Plants.PATCH[1]):
				Plants._one(gen.map, dice, Vector2(at) + Vector2(0.5, 0.5), 0.0, Plants.PATCH_R, s)
		else:
			_put(gen.map, dice, at, kind)


static func _put(map: ForestMap, dice: RandomNumberGenerator, at: Vector2i, kind: String) -> void:
	var holds: Array = []
	match kind:
		"crate":
			holds = [["coins", dice.randi_range(COINS[0], COINS[1])], IN_CRATE[dice.randi() % IN_CRATE.size()].duplicate()]
		"wood":
			holds = [["oak_wood", dice.randi_range(WOOD[0], WOOD[1])]]
		"rack":
			holds = [["hide_small", dice.randi_range(1, 2)]]
	var its: Array = PIECES[kind]
	map.thick[ForestMap.key(at.x, at.y)] = ForestMap.WALL
	map.little.append({"kind": kind, "at": at, "holds": holds, "text": its[2], "left": its[1],
		"stands": {"book": "sites/sites", "piece": its[0], "at": Vector2(at) + Vector2(0.5, 0.8), "flip": dice.randf() < 0.5}})


## The nearest tile where it is out of the way: in the open with room to go round it, or with its back to the trees and the whole
## width of a way beside it (NOWHERE: none).
static func _place(map: ForestMap, at: Vector2i) -> Vector2i:
	var best := ForestMap.NOWHERE
	for y in range(at.y - FAR, at.y + FAR + 1):
		for x in range(at.x - FAR, at.x + FAR + 1):
			var t := Vector2i(x, y)
			if (best == ForestMap.NOWHERE or (t - at).length_squared() < (best - at).length_squared()) and _fits(map, t):
				best = t
	return best


static func _fits(map: ForestMap, at: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
		if not map.owns(at.x + d.x, at.y + d.y):
			return false                      # (never in the mouth of a way in: what lies past it is no wall)
	var ok := func(from: Vector2i, to: Vector2i) -> bool:
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				if not map.walkable(at.x + x, at.y + y):
					return false
		return true
	if not (ok.call(Vector2i(-2, -2), Vector2i(2, 2)) or ok.call(Vector2i(-1, 0), Vector2i(1, 3)) and not map.walkable(at.x, at.y - 1) and not map.walkable(at.x - 1, at.y - 1) and not map.walkable(at.x + 1, at.y - 1)):
		return false
	return map.things.all(func(t): return Vector2(t["x"], t["y"]).distance_to(Vector2(at) * 16.0 + Vector2(8, 12)) > 40.0) \
		and map.herbs.all(func(h): return h["at"].distance_to(Vector2(at) + Vector2(0.5, 0.8)) > 1.2)
