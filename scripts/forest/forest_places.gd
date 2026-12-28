extends RefCounted
## The ground of each named place in Hollowoak Forest: its size, what is shut and what is open in it. forest_gen.gd calls
## `lay` once the trees have closed in, and `spots` when it tells the map what lies where. The pictures that stand there are
## forest_looks.gd's.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const Art := preload("res://scripts/art.gd")
const PX := 40.0                       # picture pixels to a tile
const OLD_TRUNK := Rect2i(-2, -1, 5, 2)   # what an ancient tree's trunk and roots stand on
const TRODDEN := {"woodcutter": Vector2(2, 1.5), "herbalist": Vector2(4, 2.5), "cart": Vector2(4, 2.5), "oak": Vector2(3, 2), "camp": Vector2(7, 4.5), "hideout": Vector2(3.5, 2.5)}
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
	var mid: Vector2 = s["at"] + Vector2(0.5, 1.0)
	_tread(gen, mid + Vector2(0, 1.5), TRODDEN[s["id"]])
	match str(s["id"]):
		"woodcutter":
			stand(gen, "hut_wood", mid, false, 0.5)
		"herbalist":
			stand(gen, "hut_herb", mid, false, 0.5)
		"cart":
			stand(gen, "cart", mid)
		"oak":
			stand(gen, "hollow_oak", mid)
		"camp":
			for corner: Vector2 in posts(s):
				stand(gen, "elf_post", corner, corner.x > mid.x)
			for off in [Vector2(-5, -6), Vector2(0.5, -7), Vector2(6, -6), Vector2(-11, 1), Vector2(11, 1)]:
				stand(gen, "elf_tent", mid + off, off.x > 0)
		"hideout":
			stand(gen, "elf_tent", mid + Vector2(-2.5, -1.5))
			stand(gen, "elf_post", mid + Vector2(2.5, -1.5), true)


## Ground worn bare by whoever lives there, ragged at its edge.
static func _tread(gen, at: Vector2, half: Vector2) -> void:
	for t: Vector2i in _each(at, half, 1):
		if _within(gen, at, half, t.x, t.y, 0.5) > 0.0 and t.x > 2 and t.y > 2 and t.x < Plan.W - 2:
			var i: int = (t.y + O.y) * SIZE + t.x + O.x
			if gen.map.thick[i] == ForestMap.CLEAR and gen.map.kinds[i] in [ForestMap.GRASS, ForestMap.SCRUB]:
				gen.map.kinds[i] = ForestMap.PATH


## A piece of the places' art stands here, its foot at `foot` (tiles): the tiles its solid boxes lie on are shut. How big it
## is and where it is solid is read from the art's own book, never written here, so a piece drawn anew drops in.
## `deep`: a house is solid this share of its height back from its foot, so that nobody walks in behind it unseen.
## `through`: its doorway is a way in, not a painted dark.
static func stand(gen, piece: String, foot: Vector2, flip := false, deep := 0.0, through := false) -> void:
	gen.map.stood.append({"piece": piece, "at": foot + Vector2(O), "flip": flip})
	for t: Vector2i in tiles_of(piece, foot, flip, deep, through):
		_lay_tile(gen, t.x, t.y, ForestMap.WALL)


static func tiles_of(piece: String, foot: Vector2, flip := false, deep := 0.0, through := false) -> Array:
	var out: Array = []
	var info: Dictionary = Art.json("forest/trees.json")["pieces"][piece]
	for b: Array in info.get("solid", []):
		if through and b[0] >= info["door"][0] and b[2] <= info["door"][1]:
			continue
		var from := Vector2(-b[2] if flip else b[0], minf(b[1], -deep * float(info["rect"][3]))) / PX + foot
		var to := Vector2(-b[0] if flip else b[2], b[3]) / PX + foot
		var a := Vector2i(from.round())
		var z := Vector2i(to.round()).max(a + Vector2i.ONE)
		for y in range(a.y, z.y):
			for x in range(a.x, z.x):
				out.append(Vector2i(x, y))
	return out


## The camp's four lookout posts, one toward each corner of its clearing.
static func posts(s: Dictionary) -> Array:
	return [Vector2(-9.5, -5), Vector2(10.5, -5), Vector2(-9.5, 8), Vector2(10.5, 8)].map(func(v): return s["at"] + v)


static func block(gen, at: Vector2, box: Rect2i, what: int) -> void:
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
		var off := Vector2(t.x - s["at"].x, t.y - s["at"].y)
		var round_it := Vector2(off.x, off.y * 1.25).length()
		var isle := round_it < 6.6 and round_it > 4.8 or absf(off.x) <= 1.0 and off.y > 0.0 and round_it < 6.0     # (round it, and the way to its door)
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.SCRUB if isle or (on_way or ring) and round_it > 4.8 else ForestMap.WATER)
	stand(gen, "shrine", s["at"] + Vector2(0.5, 1.0))


## The keepers' ruin: an outer wall broken in many places, and rooms inside it to walk through. The mural stands in the
## back wall, an arch is left of the wall across the middle, and pillars of what the roof stood on.
static func _ruin(gen, s: Dictionary) -> void:
	var half: Vector2 = s["half"] - Vector2(2, 2)
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"], 0):
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
	var across := [-half.y + 2.0, roundf(gen.dice.randf_range(-3, 1)), half.y]
	var down := [-half.x, roundf(gen.dice.randf_range(-9, -6)), roundf(gen.dice.randf_range(6, 9)), half.x]
	stand(gen, "ruin_mural", at + Vector2(0.5, across[0]))
	stand(gen, "ruin_arch", at + Vector2(0.5, across[1]), false, 0.0, true)
	# Doorways from room to room, kept free whatever else stands.
	var free: Array = [at + Vector2(0.5, across[1])]
	for i in 3:
		free.append(at + Vector2((down[i] + down[i + 1]) * 0.5, across[1]))
	for i in [1, 2]:
		free.append(at + Vector2(down[i], (across[0] + across[1]) * 0.5))
		free.append(at + Vector2(down[i], (across[1] + across[2]) * 0.5))
	for y: float in across:
		var x := -half.x
		while x < half.x - 2.0:
			var piece: String = "ruin_a" if gen.dice.randf() < 0.75 else "ruin_b"
			x += _wall(gen, piece, at + Vector2(x, y), Vector2(1, 0), free)
	for x: float in down:
		var y := -half.y + 7.0
		while y < half.y:
			y += _wall(gen, "ruin_side", at + Vector2(x, y), Vector2(0, 1), free)
	for off in [Vector2(-4, -5), Vector2(5, -5), Vector2(-4, 6), Vector2(5, 6), Vector2(-13, 3), Vector2(14, -4)]:
		if gen.dice.randf() < 0.8:
			_wall(gen, "ruin_pillar", at + off, Vector2.ZERO, free)


## One length of the ruin's wall from here on, unless a way or a doorway goes through, something stands there, or the years
## have taken it. Returns how many tiles on the next may begin.
static func _wall(gen, piece: String, from: Vector2, along: Vector2, free: Array) -> float:
	var info: Dictionary = Art.json("forest/trees.json")["pieces"][piece]
	var long := Vector2(info["rect"][2], info["rect"][3]).dot(along) / PX
	var foot := from + along * long * 0.5 if along.x > 0.0 else from
	var flip: bool = gen.dice.randf() < 0.5
	var gone: bool = along != Vector2.ZERO and gen.dice.randf() < 0.12
	if gone:
		return 2.5
	for t: Vector2i in tiles_of(piece, foot, flip):
		var i: int = (t.y + O.y) * SIZE + t.x + O.x
		if gen.map.thick[i] != ForestMap.CLEAR or gen.open[t.y * Plan.W + t.x] > 0.4 or free.any(func(f): return f.distance_to(Vector2(t) + Vector2(0.5, 0.5)) < 1.8):
			return 1.0
	stand(gen, piece, foot, flip)
	return ceilf(long + 0.3)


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
	stand(gen, "bear_cave", at + Vector2(0.5, s["door"].y - at.y - 0.4), false, 0.0, true)


## The Stag's grove: open grass, and thorns all the way round it. There is no way in.
static func _grove(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"] + Vector2(RING, RING), 3):
		var d: float = Vector2(t) .distance_to(s["at"]) + gen.noise(t.x, t.y, 9.0, 22) * 1.6
		if d < s["half"].x:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
		elif d < s["half"].x + RING:
			_lay_tile(gen, t.x, t.y, ForestMap.BRAMBLES)
	for e in [["ember_a", -7, -5], ["ember_b", 8, -4], ["ember_b", -9, 6], ["ember_a", 6, 8], ["ember_b", 1, -11]]:
		stand(gen, e[0], s["at"] + Vector2(e[1], e[2]), e[1] > 0)


## The woodcutter's family grove: a small glade off a way. An ancient tree has grown across its only way in.
static func _family(gen, s: Dictionary) -> void:
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"], 2):
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR if _within(gen, at, s["half"], t.x, t.y) > 0.0 else ForestMap.TREES)
	for y in range(int(at.y + s["half"].y) - 2, int(s["door"].y) - 1):
		for x in range(-3, 4):
			_lay_tile(gen, int(at.x) + x, y, ForestMap.CLEAR if absi(x) <= 1 else ForestMap.TREES)
	old_tree(gen, family_tree(s), 3)
	old_tree(gen, at + Vector2(-4, -2))
	old_tree(gen, at + Vector2(4, -1))


## An ancient tree, its trunk and roots shut.
static func old_tree(gen, at: Vector2, deep := 2) -> void:
	block(gen, at, Rect2i(OLD_TRUNK.position, Vector2i(OLD_TRUNK.size.x, deep)), ForestMap.TRUNK)
	gen.map.stood.append({"piece": "ancient", "at": at.floor() + Vector2(0.5, float(deep) - 1.2) + Vector2(O), "flip": gen.dice.randf() < 0.5})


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
		gen.map.stood.append({"piece": "hoofprints", "at": p[id]["at"] + side + Vector2(O) + Vector2(0.5, 0.9), "flip": side.x < 0})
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
