extends RefCounted
## Where the Hound Den's tunnels run on a land (the Game Bible, Highlands doc, "Places and quests", Hound Den): "Narrow
## tunnels dug into a hillside, littered with bones; a snowy section", the white Elite Cliff Hound "in the deepest
## chamber", the fallen adventurer's remains, and Nib the lone pup "in a side chamber". What happens there is den.gd's.
##
## Nothing here changes how the land is made (world_gen.gd is not touched, `WorldGen.GEN` stays): like the Old Quarry's
## shrine (quarry_plan.gd) it is worked out from the land as it was made and cut into it every time the world is
## opened, before a save's digging is done to it again. So an older world keeps everything and gets the tunnels.
##
## THE TUNNELS (Claude's layout) go in at the Den's own mouth in the rock (snow.gd's: it is told which tile), two tiles
## wide and winding, through a chamber where the hounds dragged somebody, to the deepest chamber where the pack's
## leader lies; a narrower way off to one side ends in the pup's hole. They are cut only out of plain rock with at
## least one tile of rock left round them, so they never break into another place.
##
## THE MOUTH (26 December; Darren: "the hound den cave mouth we just phase through it, and it has stairs going down
## which isnt proper"): `open_mouth` cuts an opening up to three tiles wide and four deep over the old one, once
## everybody else's place is on the land. Rock that a player hung or built something on stays rock, and the save keeps
## how wide it is (`data`), so a later game never cuts it otherwise and a guest's land is the host's.
##
## THE MAZE round them (den_maze.gd, den_things.gd) is cut after that, by `open_maze`: `plan["maze"]`.
##
## This runs on the thread that lays the land: the map and plain values only, no nodes and no pictures. The same land
## always gives the same plan; what looks random comes from the land's number.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const Maze := preload("res://scripts/highlands/den_maze.gd")

const NECK := 2                      # tiles behind the opening where the tunnel is one tile wide
const DEEP := Vector2i(8, 6)         # tiles: the leader's chamber
const MID := Vector2i(5, 4)          # the fallen adventurer's
const HOLE := Vector2i(4, 3)         # the pup's
const FAR := 26                      # the tunnels stay this near the mouth (tiles, each way)
const LONG := 14                     # the way to the deepest chamber is at least this long ...
const LONGEST := 26                  # ... and at most this
const CACHES := 10                  # buried caches on the moor of every land (nib.gd) ...
const CACHE_FROM := 25.0             # ... at least this far from the cave ...
const CACHE_TO := 150.0              # ... and at most this (tiles)
const CACHE_APART := 18.0
const OPENING := [3, 2, 1]           # tiles: how wide the mouth is, the first that fits
const ARCH := 4                      # its first tiles in have straight sides, for the rock bridged over them
const BEND := 1.6                    # how much the way wanders (0: straight)


## {ok, mouth (the tile before the opening), gap (the opening's tile), way ([tiles]), side ([tiles]), deep, mid, hole
## (Rect2i), remains, chest, pup, bones ([tiles]), glow ([tiles]), yard (the Den's middle outside, tiles)}.
## {} if the land has no Den.
static func make(map: LandMap, chest_plan: Array = []) -> Dictionary:
	if not map.sites.has("den") or not map.sites["den"].has("pocket"):
		return {}
	var site: Dictionary = map.sites["den"]
	var p: Dictionary = map.pockets[int(site["pocket"])]
	var at: Vector2 = p["at"]
	var plan := {"ok": false, "yard": at, "caches": caches(map, chest_plan)}
	var keep: Array = []
	for c in chest_plan:
		if c.get("tile") is Vector2i and int(c.get("pocket", -1)) != int(site["pocket"]):
			keep.append(c["tile"])
	var rx := float(p.get("rx", 8.0))
	var ry := float(p.get("ry", 6.0))
	var want := Vector2(at.x, at.y - ry)
	# (Round the Den itself first; on a land where no rock there faces you, along the ways out of it.)
	for far: int in [8, 24]:
		var mouths: Array = []
		var own := WatchpostPlan.own_ground(map, Vector2i(floori(at.x), floori(at.y)), ceili(maxf(rx, ry)) + far)
		var ground: Array = own.keys()
		ground.sort()
		for t: Vector2i in ground:
			var how := _mouth_fits(map, t, own, keep)
			if how >= 0.0:
				mouths.append([(Vector2(t) + Vector2(0.5, 0.5)).distance_to(want) + how, t])
		mouths.sort()
		for m in mouths.slice(0, 40):
			if _tunnels(map, m[1], plan):
				plan["ok"] = true
				return plan
	return plan


## The mouth: rock straight behind it to cut into and the Den's own open ground before it, no chest beside it. How
## good a place it is (0 the best: open snow with nothing standing near, as snow.gd wants it), or -1 for none.
static func _mouth_fits(map: LandMap, t: Vector2i, own: Dictionary, keep: Array) -> float:
	for dx in range(-1, 2):
		for dy in range(1, 5):
			if map.kind(t.x + dx, t.y - dy) != LandMap.ROCK or map.veil_at(t.x + dx, t.y - dy) >= 0:
				return -1.0
	for d: Vector2i in [Vector2i(0, 1), Vector2i(0, 2)]:
		if not own.has(t + d):
			return -1.0
	for k in keep:
		if Vector2(k as Vector2i).distance_to(Vector2(t)) < 2.5:
			return -1.0
	if Snow._den_fits(map, t.x, t.y, keep):
		return 0.0
	var bad := 3.0
	for dx: int in [-1, 1]:
		if not own.has(t + Vector2i(dx, 0)):
			bad += 3.0
		if not own.has(t + Vector2i(dx, 1)):
			bad += 1.5
	return bad


## Tiles that may be cut out: plain rock, nobody else's, with rock all round it.
static func _plain(map: LandMap, box: Rect2i) -> Dictionary:
	var rock := {}
	for y in range(box.position.y - 1, box.end.y + 1):
		for x in range(box.position.x - 1, box.end.x + 1):
			if LandMap.rocky(map.kind(x, y)) and map.veil_at(x, y) < 0:
				rock[Vector2i(x, y)] = true
	var out := {}
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var t := Vector2i(x, y)
			if map.kind(x, y) != LandMap.ROCK or map.fixed(x, y) or not map.region.grow(-5).has_point(t):
				continue
			var fine := true
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if not rock.has(t + d):
					fine = false
					break
			if fine:
				out[t] = true
	return out


static func _all(open: Dictionary, r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not open.has(Vector2i(x, y)):
				return false
	return true


static func _hash(t: Vector2i, salt: int) -> float:
	return Snow._h(t.x, t.y, salt)


## Ways over `open` from `from`, two tiles wide (`wide`) or one, each tile with a cost of its own so that they wind:
## [cost, steps, where from]. A way is named by its top left tile.
static func _ways(open: Dictionary, from: Vector2i, wide: bool, salt: int, most: int) -> Array:
	var cost := {from: 0.0}
	var steps := {from: 0}
	var back := {}
	var heap: Array = [[0.0, from]]
	while not heap.is_empty():
		# (a small land: a sorted list is quick enough)
		var top: Array = heap.pop_front()
		var t: Vector2i = top[1]
		if float(top[0]) > float(cost[t]) or int(steps[t]) >= most:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n := t + d
			if not open.has(n) or (wide and not (open.has(n + Vector2i(1, 0)) and open.has(n + Vector2i(0, 1)) and open.has(n + Vector2i(1, 1)))):
				continue
			var c := float(cost[t]) + 1.0 + BEND * 2.0 * _hash(Vector2i(n.x >> 1, n.y >> 1), salt)
			if c < float(cost.get(n, INF)):
				cost[n] = c
				steps[n] = int(steps[t]) + 1
				back[n] = t
				var row := [c, n]
				heap.insert(heap.bsearch_custom(row, func(a, b): return a[0] < b[0]), row)
	return [cost, steps, back]


static func _trace(back: Dictionary, to: Vector2i) -> Array:
	var out: Array = [to]
	while back.has(to):
		to = back[to]
		out.append(to)
	out.reverse()
	return out


static func _tunnels(map: LandMap, mouth: Vector2i, plan: Dictionary) -> bool:
	var salt := int(map.seed_value & 0xffff) + 71
	var gap := mouth + Vector2i(0, -1)
	var box := Rect2i(mouth - Vector2i(FAR, FAR + 6), Vector2i(FAR * 2 + 1, FAR + 14))
	var open := _plain(map, box)
	for lean: int in ([0, -1] if _hash(mouth, salt) < 0.5 else [-1, 0]):
		# (one tile wide for the first tiles behind the opening, so that rock closes round the arch on both sides)
		var from := gap + Vector2i(lean, -2 - NECK)
		var fine := true
		for k in range(1, NECK + 1):
			fine = fine and open.has(gap + Vector2i(0, -k))
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			fine = fine and open.has(from + d)
		if fine and _from(map, mouth, gap, from, open, salt, plan):
			return true
	return false


static func _from(map: LandMap, mouth: Vector2i, gap: Vector2i, from: Vector2i, open: Dictionary, salt: int, plan: Dictionary) -> bool:
	var got := _ways(open, from, true, salt, LONGEST)
	var steps: Dictionary = got[1]
	# The deepest chamber: a way of the right length off, the farther the better, up the hill sooner than along it.
	var rooms: Array = []
	for t: Vector2i in steps:
		var n := int(steps[t])
		if n < LONG:
			continue
		for shift: Vector2i in [Vector2i(-3, -4), Vector2i(0, -2), Vector2i(-6, -2), Vector2i(-3, 0)]:
			var r := Rect2i(t + shift, DEEP)
			if r.grow(2).has_point(gap) or not _all(open, r):
				continue
			rooms.append([-float(n) - float(mouth.y - r.get_center().y) * 0.35 - 3.0 * _hash(r.position, salt + 5), r, t])
	rooms.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1].position < b[1].position))
	var tried := 0
	for row in rooms:
		tried += 1
		if tried > 60:
			break
		var deep: Rect2i = row[1]
		var line := _trace(got[2], row[2])
		# (the way ends where it first comes into the chamber)
		for k in line.size():
			if deep.has_point(line[k]) or deep.has_point(line[k] + Vector2i(1, 1)):
				line = line.slice(0, k + 1)
				break
		if line.size() < LONG - 4:
			continue
		var way := {}
		for t: Vector2i in line:
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				way[t + d] = true
		for k in range(1, NECK + 1):
			way[gap + Vector2i(0, -k)] = true
		var mid := _on_the_way(open, line, deep, gap)
		if mid.size.x == 0:
			continue
		var hole := _hole(open, line, way, [deep, mid], gap, salt)
		if hole.is_empty():
			continue
		plan["mouth"] = mouth
		plan["gap"] = gap
		plan["way"] = way.keys()
		plan["line"] = line
		plan["side"] = hole["way"]
		plan["deep"] = deep
		plan["mid"] = mid
		plan["hole"] = hole["room"]
		plan["steps"] = line.size()
		_furnish(plan, line, salt)
		return true
	return false


## The middle chamber: widens the way about half along it, clear of the deepest one and of the mouth.
static func _on_the_way(open: Dictionary, line: Array, deep: Rect2i, gap: Vector2i) -> Rect2i:
	var n := line.size()
	for share: float in [0.45, 0.52, 0.38, 0.6, 0.32]:
		var t: Vector2i = line[clampi(int(n * share), 0, n - 1)]
		for shift: Vector2i in [Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(-3, -1), Vector2i(0, -1), Vector2i(-2, 0), Vector2i(-2, -2)]:
			var r := Rect2i(t + shift, MID)
			if not r.grow(2).intersects(deep) and not r.grow(2).has_point(gap) and _all(open, r):
				return r
	return Rect2i()


## The pup's hole, at the end of a way one tile wide off the main one.
static func _hole(open: Dictionary, line: Array, way: Dictionary, rooms: Array, gap: Vector2i, salt: int) -> Dictionary:
	var left := open.duplicate()
	for t: Vector2i in way:
		for j in range(-1, 2):
			for i in range(-1, 2):
				left.erase(t + Vector2i(i, j))
	for r: Rect2i in rooms:
		for y in range(r.position.y - 1, r.end.y + 1):
			for x in range(r.position.x - 1, r.end.x + 1):
				left.erase(Vector2i(x, y))
	left.erase(gap)
	var best := {}
	var best_s := INF
	for k in range(3, line.size() - 2):
		var from: Vector2i = line[k]
		for side: Array in [[Vector2i(-1, 0), Vector2i.LEFT], [Vector2i(2, 0), Vector2i.RIGHT], [Vector2i(0, -1), Vector2i.UP]]:
			var a: Vector2i = from + (side[0] as Vector2i)
			var d: Vector2i = side[1]
			var out: Array = []
			for n in 7:
				var t := a + d * n
				if n < 1:
					if not open.has(t) or way.has(t) or rooms.any(func(r): return (r as Rect2i).has_point(t)):
						break
				elif not left.has(t):
					break
				out.append(t)
				if n < 2:
					continue
				var room := Rect2i(t + d + (Vector2i(-HOLE.x + 1, -1) if d == Vector2i.LEFT else (Vector2i(0, -1) if d == Vector2i.RIGHT else Vector2i(-1, -HOLE.y + 1))), HOLE)
				if not _all(left, room):
					continue
				var s := absf(float(k) / line.size() - 0.5) * 8.0 + absf(n - 3.0) + 3.0 * _hash(room.position, salt + 9)
				if s < best_s:
					best_s = s
					best = {"room": room, "way": out.duplicate()}
	return best


## Where the things in it lie.
static func _furnish(plan: Dictionary, line: Array, salt: int) -> void:
	var deep: Rect2i = plan["deep"]
	var mid: Rect2i = plan["mid"]
	var hole: Rect2i = plan["hole"]
	var way := {}
	for t in plan["way"]:
		way[t] = true
	# The chest against the back wall of the deepest chamber, the remains in the corner of the middle one that is
	# farthest from the way through, the pup at the back of his hole.
	var into: Vector2i = line[line.size() - 1]
	plan["chest"] = Vector2i(deep.position.x + (1 if into.x > deep.get_center().x else DEEP.x - 2), deep.position.y + 1)
	var best := mid.position
	var best_d := -1.0
	for y in range(mid.position.y, mid.end.y):
		for x in range(mid.position.x + 1, mid.end.x - 1):
			var t := Vector2i(x, y)
			var d := INF
			for w: Vector2i in way:
				d = minf(d, Vector2(w).distance_to(Vector2(t)))
			d += 0.01 * float(mid.end.y - y)
			if d > best_d:
				best_d = d
				best = t
	plan["remains"] = best
	var last: Vector2i = plan["side"][plan["side"].size() - 1]
	plan["pup"] = Vector2i(hole.position.x + (1 if last.x > hole.get_center().x else HOLE.x - 2), hole.position.y + 1)
	# Bones: a scatter along the walls, more of them the deeper in.
	var bones: Array = []
	var taken := {plan["chest"]: true, plan["remains"]: true, plan["pup"]: true, plan["gap"]: true}
	for r: Rect2i in [mid, deep, hole]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var t := Vector2i(x, y)
				var edge := x == r.position.x or x == r.end.x - 1 or y == r.position.y or y == r.end.y - 1
				if not taken.has(t) and edge and _hash(t, salt + 21) < 0.34:
					bones.append(t)
	for t: Vector2i in way:
		if not taken.has(t) and not mid.has_point(t) and not deep.has_point(t) and _hash(t, salt + 22) < 0.15:
			bones.append(t)
	plan["bones"] = bones


## Where the buried caches lie: open grass with nothing standing near, spread over the moor by dice of their own.
static func caches(map: LandMap, chest_plan: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the buried caches"])
	var mid := Vector2(map.mouth)
	var out: Array = []
	for n in 2400:
		if out.size() >= CACHES:
			break
		var t := Vector2i((mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(CACHE_FROM, CACHE_TO)).floor())
		if _cache_fits(map, t, chest_plan) and not out.any(func(o): return Vector2(o).distance_to(Vector2(t)) < CACHE_APART * (1.0 if n < 1200 else 0.6)):
			out.append(t)
	return out


static func _cache_fits(map: LandMap, t: Vector2i, chest_plan: Array) -> bool:
	if not map.region.grow(-4).has_point(t):
		return false
	for j in range(-1, 2):
		for i in range(-1, 2):
			if map.kind(t.x + i, t.y + j) != LandMap.GRASS:
				return false
	if map.veil_at(t.x, t.y) >= 0:
		return false
	for name in map.sites:
		if (map.sites[name]["at"] as Vector2).distance_to(Vector2(t)) < 12.0:
			return false
	for c in chest_plan:
		if c.get("tile") is Vector2i and Vector2(c["tile"]).distance_to(Vector2(t)) < 4.0:
			return false
	var foot := Vector2(t.x * 16 + 8, t.y * 16 + 8)
	var cx := floori(foot.x / (LandMap.CHUNK * 16))
	var cy := floori(foot.y / (LandMap.CHUNK * 16))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for thing in map.things_in(cx + di, cy + dj) + map.plants_in(cx + di, cy + dj):
				if absf(float(thing["x"]) - foot.x) < 26.0 and absf(float(thing["y"]) - foot.y) < 24.0:
					return false
	return true


## The Den's own chest goes down to the deepest chamber (it keeps its number, so a save still knows it).
static func move_chest(map: LandMap, plan: Dictionary, chest_plan: Array) -> void:
	if not bool(plan.get("ok", false)):
		return
	for c in chest_plan:
		if int(c.get("pocket", -1)) == int(map.sites["den"]["pocket"]) and str(c.get("kind", "")) == "site":
			var t: Vector2i = plan["chest"]
			c["tile"] = t
			c["foot"] = Vector2(t.x * 16 + 8, t.y * 16 + 12)


## Cuts it into the land. Call it once, after the plans and before a save's changes are done to the land.
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if not bool(plan.get("ok", false)):
		return
	for t: Vector2i in tiles(plan):
		map.set_kind(t.x, t.y, LandMap.FLOOR)
	map.sites["den"]["den_mouth"] = plan["mouth"]      # (snow.gd lays its trodden ground there and stands no mouth of its own)


## Every tile of the tunnels.
static func tiles(plan: Dictionary) -> Array:
	var out := {plan["gap"]: true}
	for t in plan["way"] + plan["side"]:
		out[t] = true
	for r: Rect2i in [plan["deep"], plan["mid"], plan["hole"]]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				out[Vector2i(x, y)] = true
	for t in plan.get("wide", []):
		out[t] = true
	return out.keys()


# --- The opening -------------------------------------------------------------------------------------------------

## What the world's save keeps of it: [the opening's first column, its last], from the old one's.
static func data(plan: Dictionary) -> Array:
	return [int(plan["cols"].x), int(plan["cols"].y)] if plan.has("cols") else []


## Cuts the opening. Call it once, when every other place is on the land and before a save's digging is done to it
## again. `used`: tiles that are somebody's (tile -> true). `kept`: what the save says (`data`), and then nothing is
## worked out.
static func open_mouth(map: LandMap, plan: Dictionary, used := {}, kept = null) -> void:
	if not bool(plan.get("ok", false)):
		return
	var cols := Vector2i.ZERO
	if kept is Array and kept.size() == 2 and (kept[0] is float or kept[0] is int) and (kept[1] is float or kept[1] is int):
		cols = Vector2i(clampi(int(kept[0]), -2, 0), clampi(int(kept[1]), 0, 2))
	else:
		cols = _opening(map, plan, used)
	plan["cols"] = cols
	plan["wide"] = []
	for x in range(cols.x, cols.y + 1):
		for k in range(-1, ARCH):
			var t: Vector2i = plan["gap"] + Vector2i(x, -k)
			if map.kind(t.x, t.y) == LandMap.ROCK:
				map.set_kind(t.x, t.y, LandMap.FLOOR)
				plan["wide"].append(t)


## Cuts the maze (den_maze.gd). Call it once, after `open_mouth`. `kept`: what the save says of it (`Maze.data`), and
## then nothing is worked out.
static func open_maze(map: LandMap, plan: Dictionary, used := {}, kept = null) -> void:
	if not bool(plan.get("ok", false)):
		return
	var maze := Maze.from_save(kept)
	if maze.is_empty():
		maze = Maze.make(map, plan, plan["cols"], used)
	plan["maze"] = maze
	for t: Vector2i in maze["tiles"]:
		if map.kind(t.x, t.y) == LandMap.ROCK:
			map.set_kind(t.x, t.y, LandMap.FLOOR)
	if not maze.has("theirs"):
		maze["theirs"] = Maze.theirs(map, plan, used)
	plan["wide"].append_array(maze["tiles"])


## May this tile be cut out for the opening (or is it cut already)?
static func _may(map: LandMap, t: Vector2i, used: Dictionary) -> bool:
	return map.kind(t.x, t.y) == LandMap.FLOOR or (map.kind(t.x, t.y) == LandMap.ROCK and not map.fixed(t.x, t.y) and map.veil_at(t.x, t.y) < 0 and not map.is_granite(t.x, t.y) and not used.has(t))


## The opening: as wide as there is rock to stand on both sides of it, over the old one's tile. Returns its first and
## last column, from that tile.
static func _opening(map: LandMap, plan: Dictionary, used: Dictionary) -> Vector2i:
	for wide: int in OPENING:
		var best := Vector2i.ZERO
		var best_s := INF
		for lo in range(1 - wide, 1):
			var s := _opening_worth(map, plan["gap"], lo, lo + wide - 1, used)
			if s < best_s:
				best_s = s
				best = Vector2i(lo, lo + wide - 1)
		if best_s < INF:
			return best
	return Vector2i.ZERO


## Is there rock for a proper mouth here, at least two tiles wide? (A new world is laid out again where there is none:
## whole_land.gd.)
static func roomy_mouth(map: LandMap, plan: Dictionary) -> bool:
	# (asked as the land will be once the tunnels are cut: one that turns right behind the mouth leaves it no wall)
	var was := {}
	for t: Vector2i in tiles(plan):
		var i := LandMap.key(t.x, t.y)
		was[i] = map.kinds[i]
		map.kinds[i] = LandMap.FLOOR
	var roomy := false
	for lo: int in [-1, 0]:
		roomy = roomy or _opening_worth(map, plan["gap"], lo, lo + 1, {}) < INF
	for i: int in was:
		map.kinds[i] = was[i]
	return roomy


## How good an opening from column `lo` to `hi` is: 0 the best, INF if it cannot be.
static func _opening_worth(map: LandMap, gap: Vector2i, lo: int, hi: int, used: Dictionary) -> float:
	var s := absf(float(lo + hi)) * 0.4
	for x in range(lo, hi + 1):
		for k in ARCH:
			if not _may(map, gap + Vector2i(x, -k), used):
				return INF
		var before := gap + Vector2i(x, 1)
		if not map.walkable(before.x, before.y):       # (the rock steps forward there: cut back, if there is open ground before that)
			if not (_may(map, before, used) and map.walkable(before.x, before.y + 1)):
				return INF
			s += 1.5
	for side: int in [-1, 1]:
		var x := lo - 1 if side < 0 else hi + 1
		for k in ARCH - 1:
			if not LandMap.rocky(map.kind(gap.x + x, gap.y - k)):
				return INF
			if not LandMap.rocky(map.kind(gap.x + x + side, gap.y - k)):
				s += 0.3                                 # (rather two tiles of it than one)
	return s
