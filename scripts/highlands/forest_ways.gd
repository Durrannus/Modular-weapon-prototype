extends RefCounted
## THE WAYS FROM THE HIGHLANDS INTO HOLLOWOAK FOREST (README, "Joining the forest to the world, step four"). The forest lies right
## up against the Highlands along a whole quarter of their edge (world_shape.gd), and is open to them in several places along it: the
## main way at the mouth exactly opposite the Scrapyard's gate (forest_side.gd), the others to either side of it, each a short way
## through the hills between. Open places lie along the longer ones, none in sight of the next.
##
## `plan` says where all of that lies, from the land as every other plan has left it; `cut` opens it, every time the world is
## opened, before a save's own changes; the save keeps the plan's few numbers, so that a way once walked stays where it is.
## Only the map and plain values: it runs on the thread that lays the land. The ground is made by the Highlands' own maker
## (world_gen.gd), on a copy, so it is the same ground; nothing that was open before is touched.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const Finds := preload("res://scripts/highlands/forest_way_finds.gd")

const C := 4                       # tiles a side of the squares a way is looked for in
const CLEAR := 2                   # squares of rock left round everything that is not for walking into
const OWN := 14.0                  # tiles round a named place where no way comes out
const ENDS_APART := 40.0           # two ways never come out nearer than this to each other in the Highlands (tiles)
const WAYS_APART := 5              # squares: nearer than this another way is a dear neighbour
const STEP := 16.0                 # tiles from one open place to the next ...
const ASIDE := [2.5, 5.0]          # ... each this far to one side of the way, by turns, so that no way is straight
const HOME := 14.0                 # tiles from what players built or put down where nothing of a way comes (its middle line CLEAR squares farther off)
const HIDDEN := 0.0                # ... and from a hidden room, a Forge Spark's pocket, a mites' nest or a stash
const FALL_AT := 6                 # tiles out of the forest that the fall of rock lies ...
const FIRST_AT := 12               # ... and the first open place
const OFF_IT := 1                  # squares: nearer than this to the forest no way runs along beside it
const LONGEST := 170.0             # tiles: a way longer than this is none
const EVERY := 72.0                # tiles of the edge they share to one way through it ...
const MANY := [4, 6]               # ... but no fewer than these, and no more
const GATES_APART := 40.0          # tiles from one's end at the forest to the next one's
const BY_LINE := 0.5               # radians to either side of the line in which the main way comes to the forest
const SAME_SIDE := PI / 3.0        # ... and comes out of the Highlands, where that can't be near the mouth
const AT_MOUTH := [6.0, 12.0, 24.0, 40.0, INF]  # tiles from the mouth that the main way may come out: the nearest that can be reached through the rock (INF: anywhere on that side)
const WIDE := 4                    # tiles a way is wide at its narrowest


## `g`: the Highlands in squares (`squares`), `from`: forest_side.gd's line, `gates`: where a way could come to the forest (its `gates`).
## -> [{line: [Vector2: the forest's first tile, the fall of rock, the open places, the Highlands' ground]}], the main way first, which
## ends at the line's mouth; []: there is no way at all.
static func plan(g: Dictionary, from: Dictionary, shape: Shape, gates: Array) -> Array:
	var may := gates.filter(func(q): return _clear_before(g, q))
	_keep_off(g, shape)
	g["way"] = from["way"]
	g["wander"] = 0.35                   # (the main way goes nearly straight: whoever stands at the mouth is soon at the forest)
	var line := (from["way"] as Vector2).angle()
	var out: Array = []
	var had: Array = []                  # the gates taken
	var ends: Array = []
	for near: float in AT_MOUTH:
		_add(g, may.filter(func(q): return absf(angle_difference(line, q["turn"])) < BY_LINE), ends, Vector2(from["mouth"]), near, had, out)
		if not out.is_empty():
			break
	if out.is_empty():
		return []
	g["wander"] = 1.2
	var wide := wrapf(shape.turns[1] - shape.turns[0], 0.0, TAU)
	var many := clampi(roundi(wide * shape.rim_at(line) / EVERY), MANY[0], MANY[1])
	var slots := range(many).map(func(k): return shape.turns[0] + wide * (k + 0.5) / many)
	slots.sort_custom(func(a, b): return absf(angle_difference(a, had[0]["turn"])) < absf(angle_difference(b, had[0]["turn"])))
	for turn: float in slots.slice(1):
		var its := may.filter(func(q): return absf(angle_difference(turn, q["turn"])) < wide * 0.6 / many and had.all(func(o): return o["at"].distance_to(q["at"]) >= GATES_APART))
		_add(g, its, ends, Vector2.ZERO, INF, had, out)
	while out.size() < MANY[0]:           # (too few found their way: another wherever there is room for one)
		var size := out.size()
		_add(g, may.filter(func(q): return had.all(func(o): return o["at"].distance_to(q["at"]) >= GATES_APART)), ends, Vector2.ZERO, INF, had, out)
		if out.size() == size:
			break
	return out


## The best way from one of these gates, if there is one, goes on the lists.
static func _add(g: Dictionary, gates: Array, ends: Array, mouth: Vector2, near: float, had: Array, out: Array) -> void:
	var its := _way(g, gates, ends, mouth, near)
	if its.is_empty():
		return
	var gate: Dictionary = its[0]
	had.append(gate)
	ends.append(its[1][-1])
	_dear_beside(g, its[1])
	out.append({"line": _places(g, gate, its[1], g["map"].seed_value * 3 + out.size())})


## Is it plain rock all the way from a gate to where its first open place would lie?
static func _clear_before(g: Dictionary, gate: Dictionary) -> bool:
	for k in range(2, FIRST_AT + 3):
		if not _free(g, gate["at"] + Vector2(gate["out"]) * k):
			return false
	return true


## No way runs along beside the forest, nor through it.
static func _keep_off(g: Dictionary, shape: Shape) -> void:
	var size: Vector2i = g["size"]
	var it: PackedByteArray = g["it"]
	for y in size.y:
		for x in size.x:
			var t := Vector2i(g["from"]) + Vector2i(x, y) * C
			if shape.owner_of(t.x, t.y) == Shape.NOBODY:
				continue
			for v in range(maxi(y - OFF_IT, 0), mini(y + OFF_IT + 1, size.y)):
				for u in range(maxi(x - OFF_IT, 0), mini(x + OFF_IT + 1, size.x)):
					it[v * size.x + u] = 1
	g["it"] = it


static func _length(line: PackedVector2Array) -> float:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	return long


## Which way out of the forest a way goes at its beginning: along a row, or a column.
static func out_of(line: Array) -> Vector2i:
	return Vector2i(((line[1] - line[0]) as Vector2).sign()) if line[1].x == line[0].x or line[1].y == line[0].y else Vector2i.ZERO


## Where a way comes to the forest, as forest_plan.gd wants it.
static func gate_of(way: Dictionary) -> Dictionary:
	return {"at": way["line"][0], "out": out_of(way["line"])}


## For the save: whole tiles, and the ways' order.
static func words(ways: Array) -> Array:
	return ways.map(func(w): return w["line"].map(func(p): return [int(p.x), int(p.y)]))


## ... and back ([]: something in it makes no sense for this shape).
static func read(said, shape: Shape) -> Array:
	var out: Array = []
	for w in said if said is Array else []:
		if not w is Array or w.size() < 3 or not w.all(func(p): return p is Array and p.size() == 2 and p.all(func(n): return (n is int or n is float) and absf(n) < LandMap.END)):
			return []
		var line: Array = w.map(func(p): return Vector2(p[0], p[1]))
		var at := Vector2i(line[0])
		var on := at + out_of(line)
		if on == at or shape.owner_of(at.x, at.y) != Shape.SEAM or shape.owner_of(on.x, on.y) != Shape.NOBODY:
			return []
		out.append({"line": line})
	return out


## The land of `area` in squares of C tiles: 0 rock, 1 to keep out of, 2 open ground of the Highlands that can be walked to.
static func squares(map: LandMap, crown: Dictionary, area: Rect2i, used: Dictionary, clear: Dictionary) -> Dictionary:
	var from := area.position
	var size := (area.size + Vector2i(C - 1, C - 1)) / C
	var seen := map.reach(Vector2i(map.spawn.floor()))
	var it := PackedByteArray()
	it.resize(size.x * size.y)
	for y in range(maxi(from.y, map.region.position.y), mini(area.end.y, map.region.end.y)):
		for x in range(maxi(from.x, map.region.position.x), mini(area.end.x, map.region.end.x)):
			var k := map.kind(x, y)
			if LandMap.rocky(k):
				continue
			var n := (y - from.y) / C * size.x + (x - from.x) / C
			var good := map.reached(seen, x, y) and k in [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH, LandMap.PATH, LandMap.SCREE]
			it[n] = 1 if not good or it[n] == 1 else 2
	var g := {"from": from, "size": size, "it": it, "noise": _noise(map.seed_value), "map": map, "seen": seen}
	var keep: Array = map.keeps.duplicate()
	if crown.get("ok", false):
		keep.append((crown["yard"] as Rect2i).grow(3))
	for r: Rect2i in keep:
		for y in range(maxi((r.position.y - from.y) / C, 0), clampi((r.end.y - from.y) / C + 1, 0, size.y)):
			for x in range(maxi((r.position.x - from.x) / C, 0), clampi((r.end.x - from.x) / C + 1, 0, size.x)):
				it[y * size.x + x] = 1
	for t: Vector2i in used:
		var c := (t - from) / C
		if area.has_point(t):
			it[c.y * size.x + c.x] = 1
	for name in map.sites:
		_round(it, size, (map.sites[name]["at"] - Vector2(from)) / C, OWN / C)
	var near := {}                       # (a square once: a big house is many tiles)
	for t: Vector2i in clear:
		var c := Vector2i((Vector2(t - from) / C).floor())
		near[c] = maxf(near.get(c, 0.0), clear[t])
	for c: Vector2i in near:
		if near[c] > 0.0:
			_round(it, size, Vector2(c) + Vector2(0.5, 0.5), (near[c] + C) / C)
	it = _grown(it, size)
	for c: Vector2i in near:
		if near[c] == HIDDEN:
			_round(it, size, Vector2(c), 1.5)      # (its own square and those round it)
	g["it"] = it
	g["near"] = {}
	return g


## The squares within `r` of `mid` are to be kept out of.
static func _round(it: PackedByteArray, size: Vector2i, mid: Vector2, r: float) -> void:
	for y in range(maxi(floori(mid.y - r), 0), clampi(ceili(mid.y + r), 0, size.y)):
		for x in range(maxi(floori(mid.x - r), 0), clampi(ceili(mid.x + r), 0, size.x)):
			if Vector2(x, y).distance_to(mid) < r:
				it[y * size.x + x] = 1


static func _noise(number: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = number * 7 + 5
	n.frequency = 0.11
	return n


## (What is to be kept out of, CLEAR squares more all round; of the open ground beside it only the first.)
static func _grown(it: PackedByteArray, size: Vector2i) -> PackedByteArray:
	var out := it.duplicate()
	for n in it.size():
		if it[n] != 1:
			continue
		for y in range(maxi(n / size.x - CLEAR, 0), mini(n / size.x + CLEAR + 1, size.y)):
			for x in range(maxi(n % size.x - CLEAR, 0), mini(n % size.x + CLEAR + 1, size.x)):
				if it[y * size.x + x] == 0 or maxi(absi(x - n % size.x), absi(y - n / size.x)) < CLEAR:
					out[y * size.x + x] = 1
	return out


## The cheapest way through the rock from any of these gates to open ground: [the gate, [the tiles at its squares' middles]]; []: there is
## none. It is to come out no more than `near` tiles from `mouth` (INF: anywhere on that side of the Highlands, away from the `ends` of the others).
static func _way(g: Dictionary, gates: Array, ends: Array, mouth: Vector2, near: float) -> Array:
	var size: Vector2i = g["size"]
	var it: PackedByteArray = g["it"]
	var cost := {}
	var back := {}
	var open: Array = []
	var gate_of := {}
	for q in gates:
		var start := Vector2i(((q["at"] + Vector2(q["out"]) * FIRST_AT - Vector2(g["from"])) / C).floor())
		if _free(g, _middle(g, start)) and not cost.has(start):
			cost[start] = 0.0
			gate_of[start] = q
			open.append([0.0, start])
	var done := {}
	while not open.is_empty():
		var e: Array = open.pop_front()
		var c: Vector2i = e[1]
		if done.has(c):
			continue
		done[c] = true
		if it[c.y * size.x + c.x] == 2:
			var out := [ground(g, c)]
			while back.has(c):
				c = back[c]
				out.push_front(_middle(g, c))
			return [gate_of[c], out] if _length(PackedVector2Array(out)) <= LONGEST else []
		for d: Vector2i in LandMap.ROUND:
			var to := c + d
			if to.x < 1 or to.y < 1 or to.x >= size.x - 1 or to.y >= size.y - 1 or it[to.y * size.x + to.x] == 1 or done.has(to):
				continue
			if it[to.y * size.x + to.x] == 2 and not _may_end(g, _middle(g, to), ends, mouth, near):
				continue
			var much: float = e[0] + d.length() * (1.0 + (g["noise"].get_noise_2d(to.x, to.y) + 1.0) * g["wander"] + (4.0 if g["near"].has(to) else 0.0))
			if much < cost.get(to, INF):
				cost[to] = much
				back[to] = c
				open.insert(open.bsearch_custom([much, to], func(a, b): return a[0] < b[0]), [much, to])
	return []


## May a way come out here?
static func _may_end(g: Dictionary, at: Vector2, ends: Array, mouth: Vector2, near: float) -> bool:
	if near < INF:
		return at.distance_to(mouth) < near
	return (not ends.is_empty() or absf((at - Shape.MID).angle_to(g["way"])) < SAME_SIDE) and ends.all(func(o): return (o as Vector2).distance_to(at) >= ENDS_APART)


## (The next way is to be another way: squares near this one cost more from now on.)
static func _dear_beside(g: Dictionary, way: Array) -> void:
	for p in way:
		for y in range(-WAYS_APART, WAYS_APART + 1):
			for x in range(-WAYS_APART, WAYS_APART + 1):
				g["near"][Vector2i(((p - Vector2(g["from"])) / C).floor()) + Vector2i(x, y)] = true


static func _middle(g: Dictionary, c: Vector2i) -> Vector2:
	return Vector2(g["from"] + c * C) + Vector2(C, C) * 0.5


## The tile of open ground in square `c`, or just beside it, with the most of it all round, so that a way never comes out at a mere corner.
static func ground(g: Dictionary, c: Vector2i) -> Vector2:
	var map: LandMap = g["map"]
	var good := func(x: int, y: int) -> bool: return map.reached(g["seen"], x, y) and map.walkable(x, y)
	var mid := _middle(g, c)
	var out := mid
	var best := 0.0
	for y in range(int(mid.y) - 4, int(mid.y) + 4):
		for x in range(int(mid.x) - 4, int(mid.x) + 4):
			if good.call(x, y):
				var worth := 1.0 - Vector2(x, y).distance_to(mid) * 0.1
				for off in 9:
					worth += 1.0 if good.call(x + off % 3 - 1, y + off / 3 - 1) else 0.0
				if worth > best:
					best = worth
					out = Vector2(x, y)
	return out


## The open places along it, a step apart, each to one side of the line or the other.
static func _places(g: Dictionary, gate: Dictionary, way: Array, salt: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = salt
	var line := PackedVector2Array(way)
	var long := _length(line)
	var out: Array = [gate["at"], gate["at"] + Vector2(gate["out"]) * FALL_AT]
	var n := roundi(maxf(long - 7.0, 0.0) / STEP)
	var side := 1.0 if dice.randf() < 0.5 else -1.0
	for i in n + 1:
		var u := (long - 7.0) * i / maxi(n, 1)
		var p := _along(line, u)
		var on := (_along(line, u + 4.0) - _along(line, u - 4.0)).normalized()
		for far in [dice.randf_range(ASIDE[0], ASIDE[1]), 1.5, 0.0]:
			var q: Vector2 = p + on.orthogonal() * side * far
			if _free(g, q):
				p = q
				break
		side = -side
		out.append(p.round())
	out.append(way[-1])
	return out


static func _free(g: Dictionary, at: Vector2) -> bool:
	var c := Vector2i(((at - Vector2(g["from"])) / C).floor())
	return Rect2i(Vector2i.ZERO, g["size"]).has_point(c) and g["it"][c.y * g["size"].x + c.x] == 0


static func _along(line: PackedVector2Array, u: float) -> Vector2:
	for i in range(1, line.size()):
		var d := line[i].distance_to(line[i - 1])
		if u <= d:
			return line[i - 1].lerp(line[i], maxf(u, 0.0) / maxf(d, 0.001))
		u -= d
	return line[-1]


# --- The fall of rock ------------------------------------------------------------------------------------------------------

## Boulders shut a way before the forest for as long as the forest is not there (a world is played for some seconds before it is,
## for whoever comes that near), so that nobody comes to where the land ends: the way behind them is out of sight. They
## are boulders like any others; whoever breaks them up comes to a wall of rock. -> the map's things.
static func shut(map: LandMap, way: Dictionary) -> Array:
	var out: Array = []
	var at := Vector2i(way["line"][1])
	var on := out_of(way["line"])
	var beside := Vector2i(absi(on.y), absi(on.x))           # (along the fall: to the right, or down)
	for row in 3:
		var mid := at + on * (row - 1)
		var lo := 0
		var hi := 0
		while map.walkable(mid.x + beside.x * (lo - 1), mid.y + beside.y * (lo - 1)) and lo > -8:
			lo -= 1
		while map.walkable(mid.x + beside.x * (hi + 1), mid.y + beside.y * (hi + 1)) and hi < 8:
			hi += 1
		var far := lo * 16 + 6 + row % 2 * 7                  # (pixels along it)
		while far < hi * 16 + 14:
			var x := mid.x * 16 + (far if on.y != 0 else 0)
			var y := mid.y * 16 + (far if on.x != 0 else 0)
			var roll := posmod(hash([x, y, map.seed_value]), 6000)
			var n := roll % 6
			var t := {"n": "boulder_%d" % n, "x": x + (0 if on.y != 0 else 2 + roll / 6 % 12), "y": y + (6 + roll / 6 % 13 if on.y != 0 else 2), "f": n % 2 == 1}
			map.stamp_thing(t)
			out.append(t)
			far += 12 + roll / 78 % 5
	return out


# --- Cutting them -----------------------------------------------------------------------------------------------------------

## Opens the ways, with all that grows and stands there. -> {chests, groups}: what else is to go on the land's lists (forest_way_finds.gd).
## `shape`: whose ground is whose. `used`: nothing is stood where players dug before the way was there.
static func cut(map: LandMap, crown: Dictionary, ways: Array, number: int, shape: Shape, used := {}) -> Dictionary:
	var g := WorldGen.new()
	g.form = WorldGen.SMALL
	g.m = _copy(map)
	g.K = g.m.kinds
	g.first = LandMap.LOW
	g.past = LandMap.END
	g.lock_lo = g.first + 3
	g.lock_hi = g.past - 4
	var ground := Rect2(ways[0]["line"][0], Vector2.ZERO) if not ways.is_empty() else Rect2()
	for w in ways:
		for p: Vector2 in w["line"]:
			ground = ground.expand(p)
	g.m.region = Rect2i(ground.grow(40.0)).intersection(LandMap.WHOLE)
	g.ns = (number * 7919 + 77) & 0xffff
	if crown.get("ok", false):
		g.yard = crown["yard"]
		g.yl_x0 = g.yard.position.x - 2
		g.yl_x1 = g.yard.end.x + 2
		g.yl_y0 = g.yard.position.y - 2
		g.yl_y1 = g.yard.end.y + 2
	for n in [g.rng, g.far, g.grove]:
		n.seed = number * 13 + 40961
	var middles := []
	for i in ways.size():
		_open_way(g, ways[i]["line"], middles, i, shape)
	g._tidy()
	for line in middles:
		g._lay_main(line)
	g._tone_and_cover()
	Finds.heaths(g)
	g._scree()
	Finds.on_land(g)
	g._dress()
	g._groves()
	g._cover_plants()
	_hand_on(g, map, shape, used)
	return Finds.plan(map, g.m.pockets, crown, number)


## The land as the maker is to see it: the tiles as they are, and nothing on them.
static func _copy(map: LandMap) -> LandMap:
	var m := LandMap.new()
	m.seed_value = map.seed_value
	m.form = map.form
	m.rings = map.rings
	m.kinds = map.kinds.duplicate()
	m.tones = map.tones.duplicate()
	m.copper_from = map.copper_from
	return m


static func _open_way(g: WorldGen, line: Array, middles: Array, which: int, shape: Shape) -> void:
	var dice := g.rng
	for i in range(2, line.size() - 1):
		var nook := dice.randf() < 0.2
		var rx := dice.randf_range(3.8, 4.8) if nook else dice.randf_range(5.0, 7.4)
		var many := dice.randi() % 3
		while rx > 3.8 and _touches(shape, line[i], rx + 3.0):      # (no place is cut off by the forest's edge)
			rx -= 0.6
			many = 0
		var p := {"at": line[i], "rx": rx, "ry": rx * dice.randf_range(0.68, 0.85), "glen": false, "lobes": [], "gate": false, "site": "", "sealed": false,
			"ring": 1, "id": which * 100 + i, "holds": Finds.holds(g.ns + which * 3, i, rx)}
		for k in many:
			var a := dice.randf() * TAU
			p["lobes"].append([Vector2(cos(a) * rx * 0.75, sin(a) * p["ry"] * 0.75), dice.randf_range(2.2, 3.4), dice.randf_range(1.8, 2.6)])
		g._carve_pocket(p)
		g.m.pockets.append(p)
	for i in range(1, line.size()):
		# (Out of the forest it is a plain neck, as wide as the fall of rock that shuts it.)
		var neck := i == 1
		middles.append(g._corridor(line[i - 1], line[i], WIDE, 0.05 if neck else 0.24, WorldGen.GRASS, 0 if neck else 3, 0.6 if neck else dice.randf_range(2.0, 4.0), dice))


static func _touches(shape: Shape, at: Vector2, r: float) -> bool:
	return range(8).any(func(k): return shape.owner_of(floori(at.x + cos(k * TAU / 8.0) * r), floori(at.y + sin(k * TAU / 8.0) * r)) != Shape.NOBODY)


## What was opened is opened on the land itself, and what grows and stands there with it: nothing on the forest's own ground.
static func _hand_on(g: WorldGen, map: LandMap, shape: Shape, used: Dictionary) -> void:
	var own := {}
	for i in g.opened:
		var t := LandMap.tile(i)
		if LandMap.rocky(map.kinds[i]) and not LandMap.rocky(g.K[i]) and shape.owner_of(t.x, t.y) == Shape.NOBODY:
			map.kinds[i] = g.K[i]
			map.tones[i] = g.m.tones[i]
			map.granite.erase(i)
			if not used.has(t):
				own[i] = true
	for p in g.m.pockets:
		_hand_ore(g, map, p, shape)
	for t in g.m.things:
		if own.has(LandMap.key(int(t["x"]) >> 4, int(t["y"]) >> 4)):
			map.stamp_thing(t)
	for p in g.m.plants:
		if own.has(LandMap.key(int(p["x"]) >> 4, int(p["y"]) >> 4)):
			map.stamp_plant(p)


static func _hand_ore(g: WorldGen, map: LandMap, p: Dictionary, shape: Shape) -> void:
	if not p.has("ore"):
		return
	var cells: Array = []
	for y in range(floori(p["at"].y - p["ry"]) - 12, floori(p["at"].y) + 8):
		for x in range(floori(p["at"].x - p["rx"]) - 8, ceili(p["at"].x + p["rx"]) + 8):
			if map.kind(x, y) == LandMap.ROCK and g.m.kind(x, y) == p["ore"] and shape.owner_of(x, y) == Shape.NOBODY:
				map.set_kind(x, y, p["ore"])
				map.granite.erase(LandMap.key(x, y))
				cells.append(Vector2i(x, y))
	map.add_vein(cells, p["ore"])
