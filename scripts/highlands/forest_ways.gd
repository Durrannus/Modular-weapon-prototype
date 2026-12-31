extends RefCounted
## THE WAYS FROM THE HIGHLANDS INTO HOLLOWOAK FOREST (README, "Joining the forest to the world, step four"). The forest lies at the
## other end of the Highlands from Rattlecrown's Scrapyard (forest_side.gd). From its main way in a way goes on through the rock to
## the mouth exactly opposite the Scrapyard's gate, and from the others to more open ground on the same side. Open places lie along
## them, none in sight of the next.
##
## `plan` says where all of that lies, from the land as every other plan has left it; `cut` opens it, every time the world is
## opened, before a save's own changes; the save keeps the plan's few numbers, so that a way once walked stays where it is.
## Only the map and plain values: it runs on the thread that lays the land. The ground is made by the Highlands' own maker
## (world_gen.gd), on a copy, so it is the same ground; nothing that was open before is touched.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const ForestPlan := preload("res://scripts/forest/forest_plan.gd")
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
const FALL_AT := 13                # rows from the forest's edge that the fall of rock lies
const FIRST_AT := 27.0             # ... and the first open place
const OVER := 160.0                # tiles all round the main way's mouth that are looked over for the others'
const SPAN := 400.0
const LONGEST := 170.0             # tiles: a third way longer than this is none (nor a second one half as long again)
const SAME_SIDE := PI / 3.0        # the other ways come out on the main one's side of the Highlands (the angle at the cave)
const AT_MOUTH := [6.0, 12.0, 24.0, 40.0, INF]  # tiles from the mouth that the main way may come out: the nearest that can be reached through the rock (INF: anywhere on that side)
const WIDE := 4                    # tiles a way is wide at its narrowest


## `from`: forest_side.gd's line, `lies`: its place for the forest. -> [{in: which of the forest's ways in, line: [Vector2: the
## forest's edge, the fall of rock, the open places, the Highlands' ground]}], the main way first, which ends at the line's mouth.
## `used`: tiles that players dug; the ways keep off them unless there would be less than two. `clear`: {tile: how far off
## every way stays}: what players built or put down (HOME: the rock may be a room's back wall), and what lies hidden in the rock (HIDDEN).
static func plan(map: LandMap, crown: Dictionary, from: Dictionary, lies: Dictionary, used := {}, clear := {}) -> Array:
	var out := _look_for(map, crown, from, lies, used, clear)
	if out.size() > 1 or used.is_empty():
		return out
	var again := _look_for(map, crown, from, lies, {}, clear)
	return again if again.size() > out.size() else out


static func _look_for(map: LandMap, crown: Dictionary, from: Dictionary, lies: Dictionary, used: Dictionary, clear: Dictionary) -> Array:
	var at: Vector2i = lies["at"]
	var mouth := Vector2(from["mouth"])
	var starts: Array = []
	for i in [1, 0, 2]:                  # (the main one first)
		starts.append(Vector2(at.x + lies["plan"].nodes[lies["plan"].node_of("in%d" % i)]["at"].x, edge(at)))
	var area := Rect2(mouth, Vector2.ZERO).grow(OVER)
	for p: Vector2 in starts:
		area = area.expand(p + Vector2(20, 0)).expand(p - Vector2(20, 0))
	area = area.intersection(Rect2(area.position.x, edge(at), area.size.x, SPAN) if off(at) > 0 else Rect2(area.position.x, edge(at) - SPAN, area.size.x, SPAN))
	var whole := Rect2i(area)            # (the same squares as the whole Highlands' own, in which the mouth was found)
	whole.position -= Vector2i(posmod(whole.position.x - map.region.position.x, C), posmod(whole.position.y - map.region.position.y, C))
	var g := squares(map, crown, whole, used, clear)
	g["way"] = from["way"]
	_keep_off(g, edge(at), off(at))
	g["wander"] = 0.35                   # (the main way goes nearly straight: whoever stands at the mouth is soon at the forest)
	var out: Array = []
	var ends: Array = []
	for n in 3:
		var i: int = [1, 0, 2][n]
		var way: Array = []
		for near: float in AT_MOUTH if n == 0 else [INF]:
			way = _way(g, starts[n] + Vector2(0, FIRST_AT * off(at)), ends, mouth, near)
			if not way.is_empty():
				break
		if way.is_empty():
			if n == 0:
				return []
			continue
		var long := _length(PackedVector2Array(way))
		if n > 0 and long > (LONGEST if out.size() > 1 else LONGEST * 1.5):
			continue
		g["wander"] = 1.2
		_dear_beside(g, way)
		ends.append(way[-1])
		out.append({"in": i, "line": _places(g, starts[n], way, map.seed_value * 3 + i, off(at))})
	return out


## No way goes past another's fall of rock: the rows nearest the forest are for each way's own neck alone.
static func _keep_off(g: Dictionary, last: int, down: int) -> void:
	var size: Vector2i = g["size"]
	for y in size.y:
		if (_middle(g, Vector2i(0, y)).y - last) * down < FIRST_AT - C:
			for x in size.x:
				g["it"][y * size.x + x] = 1


static func _length(line: PackedVector2Array) -> float:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	return long


## Does a forest whose corner is `at` lie below the Highlands?
static func below(at: Vector2i) -> bool:
	return at.y > LandMap.MID


## The line between its ground and theirs; and which way out of it they lie: 1 down, -1 up.
static func edge(at: Vector2i) -> int:
	return at.y if below(at) else at.y + ForestPlan.H


static func off(at: Vector2i) -> int:
	return -1 if below(at) else 1


## For the save: whole tiles, and the ways' order.
static func words(ways: Array) -> Array:
	return ways.map(func(w): return {"in": w["in"], "line": w["line"].map(func(p): return [int(p.x), int(p.y)])})


## ... and back. (One that makes no sense is left out.)
static func read(said: Array) -> Array:
	var out: Array = []
	for w in said:
		if w is Dictionary and w.get("in") in [0, 1, 2, 0.0, 1.0, 2.0] and w.get("line") is Array and w["line"].size() > 2 \
				and w["line"].all(func(p): return p is Array and p.size() == 2 and p.all(func(n): return n is int or n is float)):
			out.append({"in": int(w["in"]), "line": w["line"].map(func(p): return Vector2(p[0], p[1]))})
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


## The cheapest way through the rock from here to open ground: the tiles at its squares' middles. Empty: there is none. It is to
## come out no more than `near` tiles from `mouth` (INF: anywhere on that side of the Highlands, away from the `ends` of the others).
static func _way(g: Dictionary, from: Vector2, ends: Array, mouth: Vector2, near: float) -> Array:
	var size: Vector2i = g["size"]
	var it: PackedByteArray = g["it"]
	var start := Vector2i(((from - Vector2(g["from"])) / C).floor())
	var cost := {start: 0.0}
	var back := {}
	var open := [[0.0, start]]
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
			return out
		for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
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
	return absf((at - Vector2(LandMap.MID, LandMap.MID)).angle_to(g["way"])) < SAME_SIDE and ends.all(func(o): return (o as Vector2).distance_to(at) >= ENDS_APART)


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
static func _places(g: Dictionary, from: Vector2, way: Array, salt: int, down: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = salt
	var line := PackedVector2Array(way)
	var long := _length(line)
	var out: Array = [from, (from + Vector2(dice.randf_range(-1.5, 1.5), FALL_AT * down)).round()]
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
	for row in 3:
		var y := at.y + row - 1
		var lo := at.x
		var hi := at.x
		while map.walkable(lo - 1, y) and at.x - lo < 8:
			lo -= 1
		while map.walkable(hi + 1, y) and hi - at.x < 8:
			hi += 1
		var x := lo * 16 + 6 + row % 2 * 7
		while x < hi * 16 + 14:
			var roll := posmod(hash([x, y, map.seed_value]), 6000)
			var n := roll % 6
			var t := {"n": "boulder_%d" % n, "x": x, "y": y * 16 + 6 + roll / 6 % 13, "f": n % 2 == 1}
			map.stamp_thing(t)
			out.append(t)
			x += 12 + roll / 78 % 5
	return out


# --- Cutting them -----------------------------------------------------------------------------------------------------------

## Opens the ways, with all that grows and stands there. -> {chests, groups}: what else is to go on the land's lists (forest_way_finds.gd).
## `at`: the forest's corner. `used`: nothing is stood where players dug before the way was there.
static func cut(map: LandMap, crown: Dictionary, ways: Array, number: int, at: Vector2i, used := {}) -> Dictionary:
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
		_open_way(g, ways[i]["line"], middles, i, off(at))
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
	_hand_on(g, map, at, used)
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


static func _open_way(g: WorldGen, line: Array, middles: Array, which: int, down: int) -> void:
	var dice := g.rng
	for i in range(2, line.size() - 1):
		var nook := dice.randf() < 0.2
		var rx := dice.randf_range(3.8, 4.8) if nook else dice.randf_range(5.0, 7.4)
		var p := {"at": line[i], "rx": rx, "ry": rx * dice.randf_range(0.68, 0.85), "glen": false, "lobes": [], "gate": false, "site": "", "sealed": false,
			"ring": 1, "id": which * 100 + i, "holds": Finds.holds(g.ns + which * 3, i, rx)}
		for k in dice.randi() % 3:
			var a := dice.randf() * TAU
			p["lobes"].append([Vector2(cos(a) * rx * 0.75, sin(a) * p["ry"] * 0.75), dice.randf_range(2.2, 3.4), dice.randf_range(1.8, 2.6)])
		g._carve_pocket(p)
		g.m.pockets.append(p)
	for i in range(1, line.size()):
		# (Out of the forest it is a plain neck, as wide as the fall of rock that shuts it.)
		var neck := i == 1
		middles.append(g._corridor(line[i - 1] + Vector2(0, -down if neck else 0), line[i], WIDE, 0.05 if neck else 0.24, WorldGen.GRASS, 0 if neck else 3, 0.6 if neck else dice.randf_range(2.0, 4.0), dice))


## What was opened is opened on the land itself, and what grows and stands there with it.
static func _hand_on(g: WorldGen, map: LandMap, at: Vector2i, used: Dictionary) -> void:
	var own := {}
	var last := edge(at)
	for i in g.opened:
		if LandMap.rocky(map.kinds[i]) and not LandMap.rocky(g.K[i]) and (LandMap.tile(i).y < last) == below(at):
			map.kinds[i] = g.K[i]
			map.tones[i] = g.m.tones[i]
			map.granite.erase(i)
			if not used.has(LandMap.tile(i)):
				own[i] = true
	for p in g.m.pockets:
		_hand_ore(g, map, p)
	for t in g.m.things:
		if own.has(LandMap.key(int(t["x"]) >> 4, int(t["y"]) >> 4)):
			map.stamp_thing(t)
	for p in g.m.plants:
		if own.has(LandMap.key(int(p["x"]) >> 4, int(p["y"]) >> 4)):
			map.stamp_plant(p)


static func _hand_ore(g: WorldGen, map: LandMap, p: Dictionary) -> void:
	if not p.has("ore"):
		return
	var cells: Array = []
	for y in range(floori(p["at"].y - p["ry"]) - 12, floori(p["at"].y) + 8):
		for x in range(floori(p["at"].x - p["rx"]) - 8, ceili(p["at"].x + p["rx"]) + 8):
			if map.kind(x, y) == LandMap.ROCK and g.m.kind(x, y) == p["ore"]:
				map.set_kind(x, y, p["ore"])
				map.granite.erase(LandMap.key(x, y))
				cells.append(Vector2i(x, y))
	map.add_vein(cells, p["ore"])
