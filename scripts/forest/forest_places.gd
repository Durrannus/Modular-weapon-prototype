extends RefCounted
## The ground of each named place in Hollowoak Forest: its size, what is shut and what is open in it. forest_gen.gd calls
## `lay` once the trees have closed in, and `spots` when it tells the map what lies where. The pictures that stand there are
## forest_looks.gd's.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const RING := 7                       # how thick the thorns stand round the Stag's grove
const O := ForestMap.AREA.position
const SIZE := ForestMap.SIZE


static func lay(gen) -> void:
	for id: String in ["woodcutter", "herbalist", "cart", "oak", "camp", "hideout"]:
		_clear(gen, gen.plan.spots[id])
	_keep_shut(gen)
	_shrine(gen, gen.plan.spots["shrine"])
	_ruin(gen, gen.plan.spots["ruin"])
	_bear(gen, gen.plan.spots["bear"])
	_grove(gen, gen.plan.spots["grove"])
	_family(gen, gen.plan.spots["family"])
	_scrapyard(gen)


static func _lay_tile(gen, x: int, y: int, thick: int, kind := -1) -> void:
	if x < 2 or y < 2 or x >= Plan.W - 2 or y >= Plan.H:
		return
	var i := (y + O.y) * SIZE + x + O.x
	gen.map.thick[i] = thick
	if kind >= 0:
		gen.map.kinds[i] = kind
	elif ForestMap.rocky(gen.map.kinds[i]) or gen.map.kinds[i] == ForestMap.WATER:
		gen.map.kinds[i] = ForestMap.GRASS


## How far inside an oval of `half` tiles round `at` a tile is: 1 in the middle, 0 at its rim, ragged by `rough`.
static func _within(gen, at: Vector2, half: Vector2, x: int, y: int, rough := 0.16) -> float:
	return 1.0 - Vector2((x - at.x) / half.x, (y - at.y) / half.y).length() + gen.noise(x, y, 6.0, 20) * rough


static func _each(at: Vector2, half: Vector2, grow: int) -> Array:
	var out: Array = []
	for y in range(int(at.y - half.y) - grow, int(at.y + half.y) + grow + 1):
		for x in range(int(at.x - half.x) - grow, int(at.x + half.x) + grow + 1):
			out.append(Vector2i(x, y))
	return out


static func _clear(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"], 2):
		if _within(gen, s["at"], s["half"], t.x, t.y) > 0.0:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
	# What stands in its middle: a hut, the cart, the oak's trunk. Its ground is walked round.
	var box: Rect2i = {"woodcutter": Rect2i(-3, -3, 6, 4), "herbalist": Rect2i(-3, -3, 6, 4), "cart": Rect2i(-2, -1, 4, 2), "oak": Rect2i(-5, -6, 10, 7),
		"camp": Rect2i(-1, -1, 2, 2), "hideout": Rect2i(-2, -3, 3, 2)}[s["id"]]
	_block(gen, s["at"], box, ForestMap.WALL if s["id"] != "oak" else ForestMap.TRUNK)
	if s["id"] == "camp":
		for corner in posts(s):
			_block(gen, corner, Rect2i(-1, -1, 2, 2), ForestMap.WALL)


## The camp's four lookout posts, one toward each corner of its clearing.
static func posts(s: Dictionary) -> Array:
	return [Vector2(-9, -6), Vector2(9, -6), Vector2(-9, 7), Vector2(9, 7)].map(func(v): return s["at"] + v)


static func _block(gen, at: Vector2, box: Rect2i, what: int) -> void:
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			_lay_tile(gen, int(at.x) + x, int(at.y) + y, what)


## The ground behind the Hollow Oak that its inside will take: close trees, and no way through.
static func _keep_shut(gen) -> void:
	var r: Rect2i = gen.plan.keep
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if gen.open[y * Plan.W + x] < 1.0:
				_lay_tile(gen, x, y, ForestMap.TREES)


## The shrine stands in open water. The ways that come to it are its causeways, and a ring of stones joins them.
static func _shrine(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"], 2):
		if _within(gen, s["at"], s["half"], t.x, t.y) <= 0.0:
			continue
		var on_way: bool = gen.open[t.y * Plan.W + t.x] > 0.0
		var ring := absf(Vector2((t.x - s["at"].x) / s["half"].x, (t.y - s["at"].y) / s["half"].y).length() - 0.66) < 0.07
		var isle := Vector2(t.x - s["at"].x, (t.y - s["at"].y) * 1.25).length() < 5.6
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.SCRUB if on_way or ring or isle else ForestMap.WATER)
	_block(gen, s["at"], Rect2i(-2, -3, 4, 3), ForestMap.WALL)


## The keepers' ruin: an outer wall broken in many places, and rooms inside it to walk through.
static func _ruin(gen, s: Dictionary) -> void:
	var half: Vector2 = s["half"] - Vector2(2, 2)
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"], 0):
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
	var across := [-half.y, roundf(gen.dice.randf_range(-3, 1)), half.y]
	var down := [-half.x, roundf(gen.dice.randf_range(-9, -6)), roundf(gen.dice.randf_range(6, 9)), half.x]
	for y in across:
		for x in range(int(-half.x), int(half.x) + 1):
			_wall(gen, s, Vector2i(int(at.x) + x, int(at.y + y)), absf(y) == half.y, x)
	for x in down:
		for y in range(int(-half.y), int(half.y) + 1):
			_wall(gen, s, Vector2i(int(at.x + x), int(at.y) + y), absf(x) == half.x, y + 50)
	# A doorway into each room from the next, wherever the years have not made one.
	for i in 3:
		var mid: float = (down[i] + down[i + 1]) * 0.5
		_gap(gen, at + Vector2(mid, across[1]))
		_gap(gen, at + Vector2(mid, across[2]))
	for i in [1, 2]:
		_gap(gen, at + Vector2(down[i], (across[0] + across[1]) * 0.5))
		_gap(gen, at + Vector2(down[i], (across[1] + across[2]) * 0.5))


static func _wall(gen, _s: Dictionary, t: Vector2i, outer: bool, k: int) -> void:
	var gone: float = 0.18 if outer else 0.32
	if gen.noise(t.x + k * 0.3, t.y, 4.0, 21) > gone * 0.5 or gen.open[t.y * Plan.W + t.x] > 0.4:
		return
	_lay_tile(gen, t.x, t.y, ForestMap.WALL)


static func _gap(gen, at: Vector2) -> void:
	_block(gen, at, Rect2i(-1, -1, 3, 3), ForestMap.CLEAR)


## The bear's cave: a room in the rock with a mouth to the south, and room to go round something huge asleep in it.
static func _bear(gen, s: Dictionary) -> void:
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"] + Vector2(4, 4), 0):
		if t.y > int(s["door"].y) - 3 and gen.open[t.y * Plan.W + t.x] > -2.0:
			continue
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.ROCK)
	for t: Vector2i in _each(at, s["half"], 0):
		if _within(gen, at + Vector2(0, -1), s["half"] - Vector2(2, 2), t.x, t.y, 0.12) > 0.0:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.FLOOR)
	for y in range(int(at.y) + 4, int(s["door"].y) + 1):
		var mouth: bool = y < int(s["door"].y) - 1
		for x in range(-1, 2):
			_lay_tile(gen, int(at.x) + x, y, ForestMap.CLEAR, ForestMap.FLOOR if mouth else ForestMap.GRASS)


## The Stag's grove: open grass, and thorns all the way round it. There is no way in.
static func _grove(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"] + Vector2(RING, RING), 3):
		var d: float = Vector2(t) .distance_to(s["at"]) + gen.noise(t.x, t.y, 9.0, 22) * 1.6
		if d < s["half"].x:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
		elif d < s["half"].x + RING:
			_lay_tile(gen, t.x, t.y, ForestMap.BRAMBLES)


## The woodcutter's family grove: a small glade off a way. An ancient tree has grown across its only way in.
static func _family(gen, s: Dictionary) -> void:
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"], 2):
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR if _within(gen, at, s["half"], t.x, t.y) > 0.0 else ForestMap.TREES)
	for y in range(int(at.y + s["half"].y) - 2, int(s["door"].y) - 1):
		for x in range(-3, 4):
			_lay_tile(gen, int(at.x) + x, y, ForestMap.CLEAR if absi(x) <= 1 else ForestMap.TREES)
	_block(gen, family_tree(s), Rect2i(-2, -1, 5, 3), ForestMap.TRUNK)


static func family_tree(s: Dictionary) -> Vector2:
	return s["at"] + Vector2(0, s["half"].y + 1)


## The back of Rattlecrown's Scrapyard, standing up into the strip of moor.
static func _scrapyard(gen) -> void:
	var r: Rect2i = gen.plan.scrap
	for y in range(r.position.y - 3, r.end.y):
		for x in range(r.position.x - 2, r.end.x + 2):
			_lay_tile(gen, x, y, ForestMap.CLEAR, ForestMap.ROCK)


## Is this open tile one that nobody can reach on purpose?
static func meant_shut(gen, at: Vector2) -> bool:
	var g: Dictionary = gen.plan.spots["grove"]
	var f: Dictionary = gen.plan.spots["family"]
	return at.distance_to(g["at"]) < g["half"].x + 3 or Rect2(f["at"] - f["half"] - Vector2(2, 2), f["half"] * 2 + Vector2(4, 6)).has_point(at)


## What the places themselves hold.
static func spots(gen) -> void:
	var p: Dictionary = gen.plan.spots
	for id: String in ["shrine", "oak", "cart", "camp"]:
		var side := Vector2(p[id]["half"].x - 3, -2) if id != "shrine" else Vector2(4, 1)
		gen._spot("stag", p[id]["at"] + side, "place", id)
	gen._spot("chest", p["bear"]["at"] + Vector2(-8, -3), "place", "bear")
	gen._spot("chest", p["shrine"]["at"] + Vector2(-9, -8), "place", "shrine")
	gen._spot("ancient", family_tree(p["family"]), "place", "family")


## Every tile where somebody has come to something: beside a spot (one shut in rock does not count) or on a place's ground.
static func something(map: ForestMap) -> Array:
	var out: Array = []
	for s in map.spots:
		if s["where"] == "pocket":
			continue
		for y in range(-4, 5):
			for x in range(-4, 5):
				if Vector2(x, y).length() <= 4.2:
					out.append(s["at"] + Vector2i(x, y))
	for p in map.places:
		if not p["shut"]:
			for t in _each(Vector2(p["at"]), p["half"], 0):
				out.append(t)
	return out
