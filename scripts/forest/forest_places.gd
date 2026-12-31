extends RefCounted
## The ground of each named place in Hollowoak Forest: its size, what is shut and what is open in it. forest_gen.gd calls
## `lay` once the trees have closed in, and `spots` when it tells the map what lies where. The pictures that stand there are
## forest_looks.gd's.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const Art := preload("res://scripts/art.gd")
const PX := 40.0                       # picture pixels to a tile
const OLD_TRUNK := Rect2i(-1, -1, 3, 2)   # what an ancient tree's trunk stands on; the row its roots spread along is one more to either side
const TRODDEN := {"woodcutter": Vector2(2, 1.5), "herbalist": Vector2(4, 2.5), "cart": Vector2(4, 2.5), "oak": Vector2(3, 2), "camp": Vector2(7, 4.5), "hideout": Vector2(3.5, 2.5)}
const WELD := Vector2(0, -5)           # where the Weld Stone stands in the ruin, from its middle: before the mural
const ROUND := 8.0                     # tiles of a square place's corners that are round ...
const BAYS := [4.2, 1.8]               # ... and how far its edge goes in and out: in wide bays, in small nicks
const OUT_BY := 5                      # (it never goes out farther than this)
const RING := 7                       # how thick the thorns stand round the Stag's grove


static func lay(gen) -> void:
	for id: String in ["woodcutter", "herbalist", "cart", "oak", "camp", "hideout"]:
		_clear(gen, gen.plan.spots[id])
	_keep_shut(gen)
	_shrine(gen, gen.plan.spots["shrine"])
	_ruin(gen, gen.plan.spots["ruin"])
	_bear(gen, gen.plan.spots["bear"])
	_grove(gen, gen.plan.spots["grove"])
	_family(gen, gen.plan.spots["family"])


static func _lay_tile(gen, x: int, y: int, thick: int, kind := -1) -> void:
	if x < 1 or y < 1 or x > gen.W - 2 or y > gen.H - 2 or gen.plan.mine[y * gen.W + x] != Plan.OPEN_:
		return
	var i := ForestMap.key(x + gen.corner.x, y + gen.corner.y)
	gen.map.thick[i] = thick
	if kind >= 0:
		gen.map.kinds[i] = kind
	elif ForestMap.rocky(gen.map.kinds[i]) or gen.map.kinds[i] == ForestMap.WATER:
		gen.map.kinds[i] = ForestMap.GRASS


## How far inside an oval of `half` tiles round `at` a tile is: 1 in the middle, 0 at its rim, ragged by `rough`.
static func _within(gen, at: Vector2, half: Vector2, x: int, y: int, rough := 0.16) -> float:
	return 1.0 - Vector2((x - at.x) / half.x, (y - at.y) / half.y).length() + gen.noise(x, y, 6.0, 20) * rough


## The same for a place that is wide and square in itself, in tiles: its corners are round, and its edge goes in and out in bays, so that the
## wood stands round it as raggedly as round any clearing.
static func _in_block(gen, at: Vector2, half: Vector2, t: Vector2i) -> float:
	var off := (Vector2(t) - at).abs() - half + Vector2(ROUND, ROUND)
	var past := off.max(Vector2.ZERO).length() + minf(maxf(off.x, off.y), 0.0) - ROUND
	return gen.noise(t.x, t.y, 15.0, 36) * BAYS[0] + gen.noise(t.x, t.y, 5.0, 37) * BAYS[1] - past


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
			stand(gen, "oak_scraped", sign_of("cart", s) + Vector2(0.5, -0.6))
		"oak":
			stand(gen, "hollow_oak", mid)
		"camp":
			for corner: Vector2 in posts(s):
				stand(gen, "elf_post", corner, corner.x > mid.x)
			for off in [Vector2(-5, -6), Vector2(0.5, -7), Vector2(6, -6), Vector2(-11, 1), Vector2(11, 1)]:
				stand(gen, "elf_tent", mid + off, off.x > 0)
			stand(gen, "oak_scraped", sign_of("camp", s) + Vector2(0.5, -0.6), true)
		"hideout":
			stand(gen, "elf_tent", mid + Vector2(-2.5, -1.5))
			stand(gen, "elf_post", mid + Vector2(2.5, -1.5), true)


## Where the Stag has left its sign at a place: hoofprints, or an oak it has rubbed its antlers on.
static func sign_of(id: String, s: Dictionary) -> Vector2:
	return s["at"] + (Vector2(-3, 4) if id == "shrine" else Vector2(s["half"].x - 4, 1 if id == "oak" else -2))


## Ground worn bare by whoever lives there, ragged at its edge.
static func _tread(gen, at: Vector2, half: Vector2) -> void:
	for t: Vector2i in _each(at, half, 1):
		if _within(gen, at, half, t.x, t.y, 0.5) > 0.0 and gen.plan.inside(Vector2(t), 0.0, 0.0):
			var i: int = ForestMap.key(t.x + gen.corner.x, t.y + gen.corner.y)
			if gen.map.thick[i] == ForestMap.CLEAR and gen.map.kinds[i] in [ForestMap.GRASS, ForestMap.SCRUB]:
				gen.map.kinds[i] = ForestMap.PATH


## A piece of the places' art stands here, its foot at `foot` (tiles): the tiles its solid boxes lie on are shut. How big it
## is and where it is solid is read from the art's own book, never written here, so a piece drawn anew drops in.
## `deep`: a house is solid this share of its height back from its foot, so that nobody walks in behind it unseen.
## `through`: its doorway is a way in, not a painted dark.
static func stand(gen, piece: String, foot: Vector2, flip := false, deep := 0.0, through := false) -> void:
	gen.map.stood.append({"piece": piece, "at": foot + Vector2(gen.corner), "flip": flip})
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
		if to.y - from.y < 0.7:
			a.y = floori((from.y + to.y) * 0.5)      # (a thin wall: the row it stands on, never the one before it)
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
			if gen.open[y * gen.W + x] < 1.0:
				_lay_tile(gen, x, y, ForestMap.TREES)


## The shrine stands in open water. The ways that come to it are its causeways, and a ring of stones joins them.
static func _shrine(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"], 2):
		if _within(gen, s["at"], s["half"], t.x, t.y) <= 0.0:
			continue
		var on_way: bool = gen.open[t.y * gen.W + t.x] > 0.0
		var ring := absf(Vector2((t.x - s["at"].x) / s["half"].x, (t.y - s["at"].y) / s["half"].y).length() - 0.66) < 0.07
		var off := Vector2(t.x - s["at"].x, t.y - s["at"].y)
		var round_it := Vector2(off.x, off.y * 1.25).length()
		var isle := round_it < 6.6 and round_it > 4.8 or absf(off.x) <= 1.0 and off.y > 0.0 and round_it < 6.0     # (round it, and the way to its door)
		isle = isle or absf(off.x) < 6.5 and off.y > 2.5 and off.y < 6.5                                        # (and before it)
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.SCRUB if isle or (on_way or ring) and round_it > 4.8 else ForestMap.WATER)
	stand(gen, "shrine", s["at"] + Vector2(0.5, 1.0))
	for t: Vector2i in tiles_of("shrine", s["at"] + Vector2(0.5, 1.0)):
		if absf(t.x - s["at"].x) > 1.0:
			gen.map.kinds[ForestMap.key(t.x + gen.corner.x, t.y + gen.corner.y)] = ForestMap.WATER


## The keepers' ruin: what is left of nine halls, three by three, each a back wall, two sides coming toward you, and low
## stubs of its front; two of the nine are lost to the trees. The mural stands in the middle one of the back row, and an
## arch is a way through each back wall that still has one.
static func _ruin(gen, s: Dictionary) -> void:
	for t: Vector2i in _each(s["at"], s["half"], OUT_BY):
		if _in_block(gen, s["at"], s["half"], t) > 0.0:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR)
	var lost: Array = [[0, 2, 6, 8][gen.dice.randi() % 4], [3, 5][gen.dice.randi() % 2]]
	for i in 9:
		var back: Vector2 = s["at"] + Vector2((i % 3 - 1) * 13.5, [-9.0, 1.0, 10.0][i / 3])
		if i in lost:
			_lost_hall(gen, back)
			continue
		_hall(gen, back + Vector2(gen.dice.randi_range(-1, 1), gen.dice.randi_range(-1, 0)), i == 1, i % 3 == 2 or i + 1 in lost)
	block(gen, s["at"] + WELD, Rect2i(0, 0, 1, 1), ForestMap.WALL)


static func _lost_hall(gen, back: Vector2) -> void:
	for t: Vector2i in _each(back + Vector2(0, 2), Vector2(4, 3), 0):
		if _within(gen, back + Vector2(0, 2), Vector2(4, 3), t.x, t.y, 0.3) > 0.0 and gen.open[t.y * gen.W + t.x] <= 0.0:
			_lay_tile(gen, t.x, t.y, ForestMap.TREES)
	_wall(gen, "ruin_b", back + Vector2(-5, 0))
	_wall(gen, "ruin_stub", back + Vector2(5.4, 4))


## One hall, `back` the middle of its back wall's foot. The pieces join as the art's own hand-off says: the back wall on one
## line, the sides' feet a wall's length further down, so that their far ends meet it (where a way took that end of the back wall, no side stands alone). `last`: no hall stands to its
## right (one that does lends it its own left side).
static func _hall(gen, back: Vector2, great: bool, last: bool) -> void:
	var pieces: Dictionary = Art.json("forest/trees.json")["pieces"]
	var wide := func(n: String) -> float: return float(pieces[n]["rect"][2]) / PX
	var row: Array = [["ruin_mural", "ruin_arch", "ruin_a"], ["ruin_a", "ruin_arch", "ruin_b"], ["ruin_b", "ruin_a"], ["ruin_a", "ruin_stub", "ruin_b"]][0 if great else gen.dice.randi_range(1, 3)]
	if not great and gen.dice.randf() < 0.5:
		row.reverse()
	var long := 0.0
	for n: String in row:
		long += wide.call(n) - 0.05
	var x := back.x - long * 0.5
	var stands: Array = []
	for n: String in row:
		stands.append(_wall(gen, n, Vector2(x + wide.call(n) * 0.5, back.y), n != "ruin_mural" and gen.dice.randf() < 0.5))
		x += wide.call(n) - 0.05
	for k: int in [-1, 1]:
		var side: String = ["ruin_side", "ruin_side", "ruin_side_b"][gen.dice.randi() % 3]
		var far := (absf(pieces[side]["solid"][0][1]) - 15.0) / PX
		if (k < 0 or last) and stands[0 if k < 0 else -1]:
			_wall(gen, side, Vector2(back.x + k * (long * 0.5 + 0.5), back.y + far))
		if gen.dice.randf() < 0.7:
			_wall(gen, "ruin_pillar", back + Vector2(k * 2.6, 3.0))
		if gen.dice.randf() < 0.85:
			_wall(gen, ["ruin_b", "ruin_stub"][gen.dice.randi() % 2], back + Vector2(k * long * 0.34, 6.0), gen.dice.randf() < 0.5)
		if gen.dice.randf() < 0.8:
			gen.map.stood.append({"piece": ["ruin_flags", "ruin_flags_b"][gen.dice.randi() % 2], "at": back + Vector2(k * gen.dice.randf_range(1.5, 4.0), gen.dice.randf_range(1.2, 4.6)) + Vector2(gen.corner), "flip": gen.dice.randf() < 0.5})


## A piece of the ruin's walls, unless a way goes through there or something stands there already.
## Answers whether it stands.
static func _wall(gen, piece: String, foot: Vector2, flip := false) -> bool:
	var through := piece == "ruin_arch"
	for t: Vector2i in tiles_of(piece, foot, flip, 0.0, through):
		var i: int = ForestMap.key(t.x + gen.corner.x, t.y + gen.corner.y)
		if gen.open[t.y * gen.W + t.x] > 0.4 or gen.map.thick[i] == ForestMap.WALL and piece in ["ruin_pillar", "ruin_b", "ruin_stub"]:
			return false
	stand(gen, piece, foot, flip, 0.0, through)
	return true


## The bear's cave: a room in the rock with a mouth to the south, and room to go round something huge asleep in it.
static func _bear(gen, s: Dictionary) -> void:
	var at: Vector2 = s["at"]
	for t: Vector2i in _each(at, s["half"] + Vector2(2, 2), OUT_BY):
		if t.y > int(s["door"].y) - 3 and gen.open[t.y * gen.W + t.x] > -2.0 or maxf(_in_block(gen, at, s["half"] + Vector2(2, 2), t), _within(gen, at + Vector2(0, -1), s["half"] + Vector2(1, 1), t.x, t.y, 0.12)) <= 0.0:
			continue                                      # (rock all round its room, whatever the edge does)
		_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.ROCK)
	for t: Vector2i in _each(at, s["half"], 0):
		if _within(gen, at + Vector2(0, -1), s["half"] - Vector2(2, 2), t.x, t.y, 0.12) > 0.0:
			_lay_tile(gen, t.x, t.y, ForestMap.CLEAR, ForestMap.FLOOR)
	for y in range(int(at.y) + 4, int(s["door"].y) + 1):
		var mouth: bool = y < int(s["door"].y) - 1
		for x in range(-1, 2):
			_lay_tile(gen, int(at.x) + x, y, ForestMap.CLEAR, ForestMap.FLOOR if mouth else ForestMap.GRASS)
	# The cave's mouth is set in a level stretch of the wall, its foot on the wall's own.
	var foot := int(s["door"].y) - 1
	for y in range(foot - 4, foot + 3):
		for x in range(-8, 9):
			if absi(x) > 1 or y >= foot:
				_lay_tile(gen, int(at.x) + x, y, ForestMap.CLEAR, ForestMap.GRASS if y >= foot else ForestMap.ROCK)
	stand(gen, "bear_cave", Vector2(int(at.x) + 0.5, foot), false, 0.0, true)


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
	block(gen, at, Rect2i(OLD_TRUNK.position + Vector2i(-1, deep - 1), Vector2i(OLD_TRUNK.size.x + 2, 1)), ForestMap.TRUNK)
	gen.map.stood.append({"piece": "ancient", "at": at.floor() + Vector2(0.5, float(deep) - 1.2) + Vector2(gen.corner), "flip": gen.dice.randf() < 0.5})


static func family_tree(s: Dictionary) -> Vector2:
	return s["at"] + Vector2(0, s["half"].y + 1)


## Is this open tile one that nobody can reach on purpose?
static func meant_shut(gen, at: Vector2) -> bool:
	var g: Dictionary = gen.plan.spots["grove"]
	var f: Dictionary = gen.plan.spots["family"]
	return at.distance_to(g["at"]) < g["half"].x + 3 or Rect2(f["at"] - f["half"] - Vector2(2, 2), f["half"] * 2 + Vector2(4, 6)).has_point(at)


## What the places themselves hold.
static func spots(gen) -> void:
	var p: Dictionary = gen.plan.spots
	for id: String in ["shrine", "oak", "cart", "camp"]:
		var at := sign_of(id, p[id])
		gen._spot("stag", at + (Vector2(1, 1) if id in ["cart", "camp"] else Vector2.ZERO), "place", id)
		if id in ["shrine", "oak"]:
			gen.map.stood.append({"piece": "hoofprints", "at": at + Vector2(gen.corner) + Vector2(0.5, 1.3), "flip": id == "shrine"})
	gen._spot("chest", p["bear"]["at"] + Vector2(-8, -3), "place", "bear")
	gen._spot("chest", p["shrine"]["at"] + Vector2(-5, -2), "place", "shrine")      # (on the ground round it, to the side)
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
