extends RefCounted
## Where the Fault's rockfall, its altar ground, the sealed door and the crystal cavern are on a land (the Game Bible,
## Highlands doc, "The Fault"): "A long crack running through the rock in the outer ring; copper glints along it as a
## tease. Players follow it across the map, mining and fighting. Route: a rockfall stretch you dig through; then a
## sealed door opened by a blood altar; then the crystal cavern with a rich copper seam, a one-time haul likely enough
## for most of your bronze. No guardian at the end. Also crusted Emberite veins as a teaser." The cavern's chest is one
## of the places a unique can lie (the Loot tab: "the end of the Fault"). What happens there is fault.gd's.
##
## The land already has the crack, two falls of rock across it and a cavern at its far end (world_gen.gd). This makes
## of them what the Bible says, every time the world is opened and before a save's digging, so `WorldGen.GEN` stays:
##   - the first fall is made a longer stretch;
##   - past it the crack turns to a wide place under the cavern, where the altar stands before a door in the rock that
##     faces you; what was left of the crack beyond the turn is closed;
##   - the cavern and the way up to it are veiled (land_map.gd `veils`), dark inside, its rock kept from the pickaxe but
##     for the copper seam along its walls.
## It runs on the thread that lays the land: the map and plain values only. Its dice are its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")

const CHEST_ID := 9203               # its chest's own number in the world's save (Cairn Field's is 9202)
const FALL_HALF := 5.5               # the rockfall is this many tiles long each way from its middle
const CAVE_FAR := 11                 # the cavern's own ground is looked for this far from its middle
const ARENA := Vector2(8.0, 5.2)     # half the altar ground's size (tiles)
const BESIDE := 2                    # rock kept between it and anything else
const TURN_FROM := 0.5               # the crack is left no sooner than this share of the way, so the fall is always before it
const SEAM := 36                     # tiles of copper in the cavern's walls
const RING := 4                      # rock round the cavern nobody digs, this many tiles deep
## THE RITE (26 December, Darren: "the blood altar needs a ring around it on the floor and the enemies must die in there
## to count ... same with the walk to it make it feel like a blood ritual and sinister").
const RING_HALF := [Vector2(5.3, 3.5), Vector2(4.25, 2.8)]     # half the channel cut round the altar (tiles): the first that fits (make_fault.py RING)
const WALK := 34                     # the last stretch of the way in that is dressed (tiles)
const LAMPS := 7                      # the crystals that give light: every one but the smallest


## {ok, fall ([tiles] made rock), shut ([tiles] of the crack's old end, made rock), way ([tiles] opened: the turn and the
## altar ground), arena (its middle, tiles), altar (tile), wall (the door's tile), mark (map pixels: the door's foot),
## entrance (where the way comes into the altar ground), from ([tiles] along the way in, nearest first: where they come
## running from), room ([tiles] veiled), middle (the cavern's, tiles), seam ([tiles]), crystals ([{tile, size}]), crusts
## ([rock tiles that face you]), chest, lamps, glints and spill ([{tile, k}]), keeps, veil}. {} if the land has no Fault.
static func make(map: LandMap, chest_plan: Array, folk_plan: Dictionary) -> Dictionary:
	if not map.sites.has("fault") or not map.sites["fault"].has("line"):
		return {}
	var site: Dictionary = map.sites["fault"]
	var plan := {"ok": false, "veil": -1}
	var line: Array = site["line"]
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the Fault's altar"])
	# The cavern as the land has it, and the crack, each tile with how far along it lies (0 the mouth, 1 the cavern).
	var c := Vector2i(floori(b.x), floori(b.y))
	var falls: Array = site.get("falls", [])
	var cave := {}
	for t: Vector2i in WatchpostPlan.own_ground(map, c, CAVE_FAR):
		if (Vector2(t) + Vector2(0.5, 0.5)).distance_to(b) <= 8.0:
			cave[t] = true
	for y in range(c.y - 6, c.y + 7):          # (its pond, and what stands in it as rock)
		for x in range(c.x - 8, c.x + 9):
			var t := Vector2i(x, y)
			if map.kind(x, y) == LandMap.WATER or (LandMap.rocky(map.kind(x, y)) and _held(cave, t) >= 3):
				cave[t] = true
	if cave.size() < 40 or falls.is_empty():
		return plan
	var crack := {}
	var dir := (b - a).normalized()
	var long := a.distance_to(b)
	var box := Rect2i(Vector2i(a.min(b)) - Vector2i(6, 6), Vector2i((a - b).abs()) + Vector2i(13, 13))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var t := Vector2i(x, y)
			if map.kind(x, y) != LandMap.SCREE or cave.has(t):
				continue
			var p := Vector2(t) + Vector2(0.5, 0.5) - a
			if absf(p.dot(Vector2(-dir.y, dir.x))) <= 5.0:
				crack[t] = p.dot(dir) / long
	# The altar ground: below the cavern, where there is nothing but rock (and the crack).
	var best := INF
	var arena := Vector2.ZERO
	var wall := Vector2i(-1, -1)
	var ground := {}
	for n in 18 * 27 * 2:
		# (a smaller one only where the land has no room for the full size)
		var size := ARENA * (1.0 if n < 18 * 27 else 0.8)
		var dx := n % 27 - 13
		var dy := n / 27 % 18 + 9
		if n == 18 * 27 and wall.x >= 0:
			break
		var at := Vector2(c.x + dx, c.y + dy) + Vector2(0.5, 0.5)
		var s := absf(float(dx)) * 0.6 + float(dy)
		if s >= best:
			continue
		var near := _place(map, at, size, cave, crack)
		if near.is_empty():
			continue
		# The door: over the middle of its top edge, with a straight way up to the cavern's ground.
		var door := Vector2i(-1, -1)
		for off: int in [0, 1, -1, 2, -2, 3, -3]:
			door = _door(map, near, cave, c.x + dx + off, c.y + dy)
			if door.x >= 0:
				break
		if door.x < 0:
			continue
		best = s
		arena = at
		wall = door
		ground = near
	if wall.x < 0:
		return plan
	# The way up from the door, one tile wide, to the cavern.
	var room := cave.duplicate()
	room[wall] = true
	var up := wall
	while not cave.has(up + Vector2i(0, -1)) and up.y > c.y - 10:
		up += Vector2i(0, -1)
		room[up] = true
	# The turn: from the crack, past the fall, to the altar ground, by the easiest rock.
	var way := _turn(map, crack, ground, room, arena, rng)
	if way.is_empty():
		return plan
	var left: float = crack[way["from"]]
	var open := ground.duplicate()
	for t in way["tiles"]:
		open[t] = true
	var shut: Array = []
	for t in crack:
		if float(crack[t]) > left + 0.015 and not open.has(t) and not room.has(t):
			shut.append(t)
	plan["shut"] = shut
	# The rockfall, made longer.
	var f := Vector2(falls[0]) + Vector2(0.5, 0.5)
	var share := (f - a).dot(dir) / long
	plan["fall"] = crack.keys().filter(func(t): return absf(float(crack[t]) - share) * long <= FALL_HALF + _ragged(t) and not open.has(t))
	plan["way"] = open.keys()
	plan["arena"] = arena
	plan["entrance"] = way["entrance"]
	plan["from"] = way["line"]
	plan["wall"] = wall
	plan["mark"] = Vector2(wall.x * 16 + 8, (wall.y + 1) * 16 + 1)
	plan["altar"] = Vector2i(floori(arena.x), floori(arena.y))
	plan["room"] = room.keys()
	plan["middle"] = b
	plan["crack"] = crack
	_furnish(map, plan, room, cave, wall, up, rng)
	for ch in chest_plan:
		if ch.get("tile") is Vector2i and (open.has(ch["tile"]) or room.has(ch["tile"])):
			return plan
	for key in ["stone", "pip", "roost"]:
		var it = folk_plan.get(key, {})
		if it is Dictionary and it.get("tile") is Vector2i and (open.has(it["tile"]) or room.has(it["tile"])):
			return plan
	plan["ok"] = plan["chest"].x >= 0 and (plan["seam"] as Array).size() >= SEAM / 2
	return plan


## A tile's own small dice, 0 to 1: the falls' ragged ends.
static func _ragged(t: Vector2i) -> float:
	return float(posmod(t.x * 7349 + t.y * 9151, 97)) / 97.0


## How many of a tile's four neighbours are in `set`.
static func _held(set_: Dictionary, t: Vector2i) -> int:
	var n := 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		n += 1 if set_.has(t + d) else 0
	return n


static func _in_arena(t: Vector2i, at: Vector2, size: Vector2, grow := 0.0) -> bool:
	var q := (Vector2(t) + Vector2(0.5, 0.5) - at) / (size + Vector2(grow, grow))
	var wob := 0.10 * sin(q.angle() * 3.0 + at.x) + 0.06 * sin(q.angle() * 5.0 + at.y)
	return q.length() <= 1.0 + (wob if grow == 0.0 else 0.12)


## The altar ground's tiles with its middle at `at`, or {}: only rock there and near it, or the crack itself.
static func _place(map: LandMap, at: Vector2, size: Vector2, cave: Dictionary, crack: Dictionary) -> Dictionary:
	var out := {}
	var c := Vector2i(floori(at.x), floori(at.y))
	for y in range(c.y - 9, c.y + 10):
		for x in range(c.x - 12, c.x + 13):
			var t := Vector2i(x, y)
			if not _in_arena(t, at, size, BESIDE):
				continue
			if cave.has(t) or not _free(map, t, crack):
				return {}
			if _in_arena(t, at, size):
				out[t] = true
	return out


## Plain rock that may be opened, or the crack.
static func _free(map: LandMap, t: Vector2i, crack: Dictionary) -> bool:
	return map.inside(t.x, t.y) and (crack.has(t) or LandMap.rocky(map.kind(t.x, t.y))) and not map.fixed(t.x, t.y) and map.veil_at(t.x, t.y) < 0


## The rock tile over the altar ground's top edge in column x that can be the door: ground below it, rock beside it, and
## nothing but rock on the way up to the cavern. (-1, -1) if there is none.
static func _door(map: LandMap, ground: Dictionary, cave: Dictionary, x: int, y: int) -> Vector2i:
	var t := Vector2i(x, y)
	while ground.has(t):
		t += Vector2i(0, -1)
	var below := t + Vector2i(0, 1)
	if not ground.has(below) or not ground.has(below + Vector2i(-1, 0)) or not ground.has(below + Vector2i(1, 0)) or ground.has(t + Vector2i(-1, 0)) or ground.has(t + Vector2i(1, 0)):
		return Vector2i(-1, -1)
	var up := t
	for n in 9:
		if cave.has(up):
			# (at least two tiles of rock between the door and the cavern)
			return t if n >= 2 and map.kind(up.x, up.y) != LandMap.WATER else Vector2i(-1, -1)
		if not LandMap.rocky(map.kind(up.x, up.y)) or map.fixed(up.x, up.y) or map.veil_at(up.x, up.y) >= 0:
			return Vector2i(-1, -1)
		up += Vector2i(0, -1)
	return Vector2i(-1, -1)


## The way from the crack to the altar ground, three tiles wide: {tiles, from (the crack's tile it leaves at), entrance
## (where it comes in), line ([tiles] from the entrance outward, on along the crack)}, or {}.
static func _turn(map: LandMap, crack: Dictionary, ground: Dictionary, room: Dictionary, arena: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	# What it must keep clear of: the cavern, and every open place that is not the crack.
	var c := Vector2i(floori(arena.x), floori(arena.y))
	var far := 34
	var cost := {}
	var noise := {}
	for y in range(c.y - far, c.y + far + 1):
		for x in range(c.x - far, c.x + far + 1):
			var t := Vector2i(x, y)
			if not map.inside(x, y) or (not crack.has(t) and not ground.has(t) and not _free(map, t, crack)):
				cost[t] = -1.0
	for t in room:
		for y in range(-RING, RING + 1):
			for x in range(-RING, RING + 1):
				cost[t + Vector2i(x, y)] = -1.0
	# From the altar ground's lower half and sides outward, tile by tile, the cheapest first (a bucket for each step).
	var from := {}
	var steps := {}
	var todo: Array = []
	for t: Vector2i in ground:
		if float(t.y) + 0.5 > arena.y - 1.5 and _held(ground, t) < 4:
			steps[t] = 0.0
			todo.append([0.0, t])
	var goal := Vector2i(-1, -1)
	var goal_s := INF
	while not todo.is_empty():
		var k := 0
		for n in todo.size():
			if float(todo[n][0]) < float(todo[k][0]):
				k = n
		var row: Array = todo[k]
		todo[k] = todo.back()
		todo.pop_back()
		var t: Vector2i = row[1]
		if float(row[0]) > float(steps[t]) or float(row[0]) >= goal_s:
			continue
		if crack.has(t) and float(crack[t]) >= TURN_FROM and float(crack[t]) <= 0.93:
			goal = t
			goal_s = float(row[0])
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if ground.has(n) or absi(n.x - c.x) > far - 2 or absi(n.y - c.y) > far - 2 or not _wide(cost, n):
				continue
			if not noise.has(n):
				noise[n] = 1.0 + rng.randf() * 0.9
			var s: float = float(row[0]) + float(noise[n])
			if s < float(steps.get(n, INF)):
				steps[n] = s
				from[n] = t
				todo.append([s, n])
	if goal.x < 0:
		return {}
	var tiles := {}
	var line: Array = []
	var t := goal
	while from.has(t):
		line.push_front(t)
		for y in range(-1, 2):
			for x in range(-1, 2):
				if absi(x) + absi(y) < 2 or rng.randf() < 0.5:
					tiles[t + Vector2i(x, y)] = true
		t = from[t]
	for n in tiles.keys():
		if ground.has(n) or crack.has(n):
			tiles.erase(n)
	# On along the crack toward the mouth, for whoever comes running.
	var back: Array = crack.keys().filter(func(o): return float(crack[o]) < float(crack[goal]) and float(crack[o]) > float(crack[goal]) - 0.2)
	back.sort_custom(func(p, q): return float(crack[p]) > float(crack[q]))
	line.append_array(back)
	return {"tiles": tiles.keys(), "from": goal, "entrance": t, "line": line}


static func _wide(cost: Dictionary, t: Vector2i) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			if cost.has(t + Vector2i(x, y)):
				return false
	return true


## What is in the cavern: the seam in its walls, the crystals, the crusted veins, the chest and the light.
static func _furnish(map: LandMap, plan: Dictionary, room: Dictionary, cave: Dictionary, wall: Vector2i, up: Vector2i, rng: RandomNumberGenerator) -> void:
	var mid: Vector2 = plan["middle"]
	var dry := {}
	for t in cave:
		if map.kind(t.x, t.y) != LandMap.WATER:
			dry[t] = true
	var steps := GorgePlan._steps(dry, up + Vector2i(0, -1))
	# Rock right beside the cavern's ground, but for the side the door is on.
	var edge: Array = []
	var seen := {}
	for t: Vector2i in cave:
		for y in range(-2, 3):
			for x in range(-2, 3):
				var n := t + Vector2i(x, y)
				if absi(x) + absi(y) > 2 or room.has(n) or seen.has(n) or not LandMap.rocky(map.kind(n.x, n.y)) or map.fixed(n.x, n.y) or map.veil_at(n.x, n.y) >= 0:
					continue
				seen[n] = true
				if float(n.y) + 0.5 > mid.y + 2.0 or absi(n.x - wall.x) <= 2 and n.y > mid.y:
					continue
				edge.append(n)
	# The seam: one band round the top of the cavern, to one side of its middle.
	var lean := -1.0 if rng.randf() < 0.5 else 1.0
	var aim := -PI * 0.5 + lean * 0.75
	edge.sort_custom(func(p: Vector2i, q: Vector2i):
		var pa := absf(angle_difference((Vector2(p) - mid).angle(), aim))
		var qa := absf(angle_difference((Vector2(q) - mid).angle(), aim))
		return pa < qa if pa != qa else p < q)
	# The crusted veins first: two faces that look at you, on the side of the top the seam reaches last.
	var crusts: Array = []
	var looks: Array = edge.filter(func(n): return room.has(n + Vector2i(0, 1)) and steps.has(n + Vector2i(0, 1)) and steps.has(n + Vector2i(0, 2)) \
			and [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)].all(func(d): return not room.has(n + d) and LandMap.rocky(map.kind(n.x + d.x, n.y + d.y))))
	looks.reverse()
	for n: Vector2i in looks:
		if not crusts.any(func(o): return absi(o.x - n.x) < 2):
			crusts.append(n)
			if crusts.size() == 2:
				break
	var seam: Array = edge.filter(func(n): return not crusts.any(func(o): return absi(o.x - n.x) <= 1 and absi(o.y - n.y) <= 2)).slice(0, SEAM)
	plan["seam"] = seam
	plan["crusts"] = crusts
	# The chest: at the back, where you can walk to it and round it.
	var chest := Vector2i(-1, -1)
	var best := -INF
	var tiles: Array = dry.keys()
	tiles.sort()
	for t: Vector2i in tiles:
		if not steps.has(t) or not steps.has(t + Vector2i(0, 1)) or not steps.has(t + Vector2i(1, 0)) or not steps.has(t + Vector2i(-1, 0)) or crusts.any(func(o): return absi(o.x - t.x) <= 1 and absi(o.y - t.y) <= 2):
			continue
		if absi(t.x - up.x) <= 1 and t.y > mid.y:
			continue
		var s := float(steps[t]) * 0.5 - (Vector2(t) + Vector2(0.5, 0.5)).distance_to(mid - Vector2(0, 2.4))
		if s > best:
			best = s
			chest = t
	plan["chest"] = chest
	# The crystals: against the walls, big ones first, never shutting a way.
	var crystals: Array = []
	var taken := {chest: true}
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 2), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, -1)]:     # (none hidden behind it)
		taken[chest + d] = true
	for n in crusts:
		for d in 6:
			taken[n + Vector2i(d % 3 - 1, d / 3 + 1)] = true
	var by_wall: Array = tiles.filter(func(t): return steps.has(t) and _held(cave, t) < 4)
	GorgePlan._shuffle(by_wall, rng)
	for size in [2, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0]:
		for t: Vector2i in by_wall:
			if taken.has(t) or absi(t.x - up.x) <= 1 and t.y >= up.y - 3:
				continue
			if crystals.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < (3.0 if size + int(o["size"]) >= 3 else 1.6)):
				continue
			if size > 0:
				var walk := dry.duplicate()
				for o in crystals:
					if int(o["size"]) > 0:
						walk.erase(o["tile"])
				walk.erase(t)
				if GorgePlan._steps(walk, up + Vector2i(0, -1)).size() < walk.size() - 6:
					continue
			crystals.append({"tile": t, "size": size})
			taken[t] = true
			break
	plan["crystals"] = crystals
	var lamps: Array = []
	for o in crystals.slice(0, LAMPS):
		lamps.append({"x": o["tile"].x * 16 + 8, "y": o["tile"].y * 16 + 4, "r": 52 if int(o["size"]) == 2 else 38})
	plan["lamps"] = lamps
	# Copper in the broken stone along the crack: more of it the nearer the cavern.
	var glints: Array = []
	var row: Array = (plan["crack"] as Dictionary).keys() + (plan["way"] as Array)
	row.sort()
	for t: Vector2i in row:
		var s: float = float((plan["crack"] as Dictionary).get(t, 0.95))
		if t in plan["shut"] or t in plan["fall"] or absi(t.x - (plan["altar"] as Vector2i).x) <= 2 and absi(t.y - (plan["altar"] as Vector2i).y) <= 2:
			continue
		if rng.randf() < 0.02 + 0.07 * s and not glints.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < 3.0):
			glints.append({"tile": t, "k": rng.randi_range(0, 2)})
	plan["glints"] = glints
	_roll_stones(map, plan, row)
	# The rock nobody digs: everything round the cavern and the way up to it but the seam, and what is
	# rock only until the door opens, in rows.
	var ring := {}
	for t: Vector2i in room:
		for y in range(-RING, RING + 1):
			for x in range(-RING, RING + 1):
				var n := t + Vector2i(x, y)
				if LandMap.rocky(map.kind(n.x, n.y)) and not room.has(n):
					ring[n] = true
	for n in seam:
		ring.erase(n)
	for n in plan["way"]:
		ring.erase(n)
	for n in (plan["shut"] as Array) + room.keys():
		ring[n] = true
	var keeps: Array = []
	var cells: Array = ring.keys()
	cells.sort_custom(func(p, q): return p.y < q.y or p.y == q.y and p.x < q.x)
	for n: Vector2i in cells:
		if not keeps.is_empty() and (keeps.back() as Rect2i).position.y == n.y and (keeps.back() as Rect2i).end.x == n.x:
			keeps[keeps.size() - 1] = Rect2i(keeps.back().position, Vector2i(keeps.back().size.x + 1, 1))
		else:
			keeps.append(Rect2i(n, Vector2i(1, 1)))
	plan["keeps"] = keeps
	_rite(map, plan)


## Stones rolled out of the rockfall at both its ends, so that it is seen for what it is: heaps against it, fewer
## further off. (Dice of their own.)
static func _roll_stones(map: LandMap, plan: Dictionary, row: Array) -> void:
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([map.seed_value, "the Fault's fallen stones"])
	var spill: Array = []
	for t: Vector2i in row:
		if t in plan["shut"] or t in plan["fall"] or not (plan["crack"] as Dictionary).has(t):
			continue
		var off := 99.0
		for o: Vector2i in plan["fall"]:
			off = minf(off, Vector2(o).distance_to(Vector2(t)))
		if off < 1.2 and roll.randf() < 0.8:
			spill.append({"tile": t, "k": spill.size() % 2, "off": Vector2(roll.randf_range(-0.2, 0.2), roll.randf_range(-0.3, 0.2))})
		elif off < 2.3 and roll.randf() < 0.6:
			spill.append({"tile": t, "k": 2, "off": Vector2(roll.randf_range(-0.25, 0.25), roll.randf_range(-0.3, 0.3))})
		elif off < 4.3 and roll.randf() < 0.25:
			spill.append({"tile": t, "k": 3, "off": Vector2(roll.randf_range(-0.25, 0.25), roll.randf_range(-0.3, 0.3))})
	plan["spill"] = spill


## The ring round the altar and all that is set about it and along the way in, plan["rite"]: {size (which of RING_HALF),
## mid (its middle, tiles), stones [{tile, at, k}] and stakes [{tile, at, k}] (they stand, and shut their tile), dead,
## smears, burnt, slabs and bones [{at, k}] and the trail's drags [{at, d, k}] (they lie), open ([tiles] they may lie on)}. Its own dice; nothing of it is on the land.
static func _rite(map: LandMap, plan: Dictionary) -> void:
	var r := Rite.new()
	r.rng.seed = hash([map.seed_value, "the Fault's rite"])
	for t in plan["way"]:
		r.way[t] = true
	r.mid = Vector2(plan["altar"]) + Vector2(0.5, 0.45)
	r.front = plan["wall"] + Vector2i(0, 1)
	r.entrance = plan["entrance"]
	var size := RING_HALF.size() - 1
	for k in RING_HALF.size():
		if range(48).all(func(n): return r.way.has(Vector2i((r.mid + Vector2.from_angle(n * TAU / 48.0) * (RING_HALF[k] as Vector2) * 1.07).floor()))):
			size = k
			break
	r.half = RING_HALF[size]
	r.out = {"size": size, "mid": r.mid, "stones": [], "stakes": [], "dead": [], "drags": [], "smears": [], "burnt": [], "slabs": [], "bones": []}
	plan["rite"] = r.out
	_rite_ground(map, plan, r)
	r.out["open"] = r.open.keys()
	# (in this order: they share the dice)
	_rite_stones(r)
	_rite_burnt(r)
	_rite_walk(r)
	_rite_blood(r)
	_rite_edge(r)


## What `_rite` works with: its dice, the ring, the ground and what has been laid on it so far.
class Rite:
	var rng := RandomNumberGenerator.new()
	var way := {}                    # the altar ground's tiles
	var open := {}                   # all the ground you walk on from the rockfall to the door
	var line: Array = []             # the way along it, nearest the altar first
	var mid := Vector2.ZERO          # the ring's middle ...
	var half := Vector2.ONE          # ... and half its size (tiles)
	var front := Vector2i.ZERO       # the tile before the door
	var entrance := Vector2i.ZERO    # where the walk comes in
	var taken := {}                  # tiles something stands on
	var out := {}                    # what `plan["rite"]` says


static func _rite_ground(map: LandMap, plan: Dictionary, r: Rite) -> void:
	var fall := {}
	for t in plan["fall"]:
		fall[t] = true
	r.open = r.way.duplicate()
	for t in plan["crack"]:
		if not fall.has(t) and map.walkable(t.x, t.y) and not t in plan["shut"]:
			r.open[t] = true
	for t: Vector2i in plan["from"]:
		if fall.has(t) or r.line.size() >= WALK * 3:
			break
		if r.open.has(t) and (r.line.is_empty() or Vector2(r.line.back()).distance_to(Vector2(t)) >= 1.0):
			r.line.append(t)


## The black stones: round the back and the sides of the ring, outside it, clear of the door and of the way in.
static func _rite_stones(r: Rite) -> void:
	var into := (Vector2(r.entrance) + Vector2(0.5, 0.5) - r.mid).angle()
	var turn := r.rng.randf_range(-0.08, 0.08)
	for a in [-2.45, -0.69, -2.0, -1.14, 3.05, 0.09, 2.55, 0.59]:
		var angle := float(a) + turn
		for far in [1.36, 1.28, 1.44, 1.22]:
			var at := r.mid + Vector2.from_angle(angle) * r.half * float(far)
			var t := Vector2i(at.floor())
			if not r.way.has(t) or not r.way.has(t + Vector2i(0, 1)) or absi(t.x - r.front.x) <= 1 or absf(angle_difference(angle, into)) < 0.42:
				continue
			if r.out["stones"].any(func(o): return Vector2(o["at"]).distance_to(at) < 2.3) or not _still_open(r.open, r.taken, t, r.front, r.entrance, r.line):
				continue
			r.taken[t] = true
			r.out["stones"].append({"tile": t, "at": Vector2(t.x + 0.5, t.y + 0.75), "k": r.out["stones"].size() % 2})
			break


## Burnt earth where the ring's edge breaks up.
static func _rite_burnt(r: Rite) -> void:
	for n in 7:
		var at := r.mid + Vector2.from_angle(n * TAU / 7.0 + r.rng.randf_range(-0.3, 0.3)) * r.half * r.rng.randf_range(1.14, 1.3)
		if _clear_of_rock(r.open, at, Vector2(1.2, 0.8)):
			r.out["burnt"].append({"at": at, "k": n % 2})


## The walk: stakes against its walls, blood dragged down its middle, black slabs that lie closer the nearer the altar.
static func _rite_walk(r: Rite) -> void:
	var since := 1.0
	var bled := 0.0
	for n in r.line.size():
		var t: Vector2i = r.line[n]
		var gone := 1.0 if n == 0 else Vector2(t).distance_to(Vector2(r.line[n - 1]))
		if gone > 6.0:
			continue
		since += gone
		bled += gone
		if since >= 4.0 and _rite_stake(r, t):
			since = r.rng.randf_range(-0.6, 0.6)
		if bled >= 5.0:
			bled = r.rng.randf_range(-1.5, 1.0)
			var at := Vector2(t) + Vector2(0.5 + r.rng.randf_range(-0.5, 0.5), 0.5)
			var k := 0 if r.rng.randf() < 0.4 else 1
			if _clear_of_rock(r.open, at, Vector2(0.65, 0.45)):
				r.out["smears"].append({"at": at, "k": k})
		if ((Vector2(t) + Vector2(0.5, 0.5) - r.mid) / r.half).length() > 1.35:
			var near := clampf(1.0 - float(n) / 26.0, 0.0, 1.0)
			var spot := Vector2(t) + Vector2(0.5 + r.rng.randf_range(-0.8, 0.8), 0.5 + r.rng.randf_range(-0.6, 0.6))
			if r.rng.randf() < 0.05 + 0.65 * near * near and _clear_of_rock(r.open, spot, Vector2(0.55, 0.4)) and not r.out["slabs"].any(func(o): return Vector2(o["at"]).distance_to(spot) < 1.15):
				r.out["slabs"].append({"at": spot, "k": r.rng.randi_range(0, 1)})
			elif r.rng.randf() < 0.16 and _clear_of_rock(r.open, spot, Vector2(0.45, 0.3)):
				r.out["bones"].append({"at": spot, "k": r.rng.randi_range(0, 2)})


## A stake against the wall nearest `t`, if one may stand there.
static func _rite_stake(r: Rite, t: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)] if r.out["stakes"].size() % 2 == 0 else [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		var u := t
		while r.open.has(u + d) and absi(u.x - t.x) + absi(u.y - t.y) < 4:
			u += d
		if r.open.has(u + d) or not r.open.has(u - d) or not r.open.has(u - d * 2) or r.taken.has(u) or not r.open.has(u + Vector2i(0, 1)):
			continue
		if r.out["stakes"].any(func(o): return Vector2(o["tile"]).distance_to(Vector2(u)) < 3.5) or ((Vector2(u) + Vector2(0.5, 0.5) - r.mid) / r.half).length() < 1.3 or not _still_open(r.open, r.taken, u, r.front, r.entrance, r.line):
			continue
		r.taken[u] = true
		r.out["stakes"].append({"tile": u, "at": Vector2(u.x + 0.5 + d.x * 0.12, u.y + 0.7), "k": r.out["stakes"].size() % 3})
		return true
	return false


## And whatever was brought here was dragged, all the way to the ring, over ground where nothing thrives any more.
static func _rite_blood(r: Rite) -> void:
	var path: Array = []
	for n in r.line.size():
		var sum := Vector2.ZERO
		var most := 0
		for o in range(maxi(n - 5, 0), mini(n + 6, r.line.size())):
			if Vector2(r.line[o]).distance_to(Vector2(r.line[n])) < 7.0:
				sum += Vector2(r.line[o]) + Vector2(0.5, 0.5)
				most += 1
		path.append(sum / float(most))
	var door := Vector2(r.entrance) + Vector2(0.5, 0.5)
	path.push_front(door)
	path.push_front(r.mid + ((door - r.mid) / r.half).normalized() * r.half * 0.9)
	var gone_ := 0.0
	var laid := 0
	for n in path.size() - 1:
		var a: Vector2 = path[n]
		var b: Vector2 = path[n + 1]
		var long := a.distance_to(b)
		if long > 6.0 and n > 1:
			break
		while gone_ < long:
			var at := a.lerp(b, gone_ / long)
			# (its direction as drawn: the eight the pieces run at)
			var ahead := b - a if n < 2 else (path[mini(n + 3, path.size() - 1)] as Vector2) - (path[maxi(n - 2, 1)] as Vector2)
			r.out["drags"].append({"at": at + Vector2(sin(laid * 0.5), cos(laid * 0.7)) * 0.12, "d": posmod(roundi(atan2(ahead.y / 0.8, ahead.x) / (PI / 8.0)), 8), "k": r.rng.randi_range(0, 2)})
			if laid % 2 == 0:
				r.out["dead"].append({"at": at + Vector2(r.rng.randf_range(-0.5, 0.5), r.rng.randf_range(-0.3, 0.3)), "k": laid / 2 % 2})
			laid += 1
			gone_ += 0.95
		gone_ -= long


## The dead ground and the bones round the ring itself.
static func _rite_edge(r: Rite) -> void:
	for n in 14:
		r.out["dead"].append({"at": r.mid + Vector2.from_angle(n * TAU / 14.0 + r.rng.randf_range(-0.15, 0.15)) * r.half * r.rng.randf_range(1.08, 1.32), "k": n % 2})
	for n in 5:
		var at := r.mid + Vector2.from_angle(n * TAU / 5.0 + r.rng.randf_range(-0.5, 0.5)) * r.half * r.rng.randf_range(1.12, 1.4)
		if _clear_of_rock(r.open, at, Vector2(0.45, 0.4)) and not r.taken.has(Vector2i(at.floor())):
			r.out["bones"].append({"at": at, "k": n % 3})


## Is every part of a thing this big (half its size, in tiles) on open ground?
static func _clear_of_rock(open: Dictionary, at: Vector2, half: Vector2) -> bool:
	for y in [-1.0, 0.0, 1.0]:
		for x in [-1.0, 0.0, 1.0]:
			if not open.has(Vector2i((at + half * Vector2(x, y)).floor())):
				return false
	return true


## With something standing on tile t as well, is all the ground that was open still in one piece, but for t itself, and
## can whatever is a whole tile wide still get by it? (The eight tiles round it: what is open of them hangs together.)
static func _still_open(open: Dictionary, set_: Dictionary, t: Vector2i, front: Vector2i, into: Vector2i, line: Array) -> bool:
	if t == front or set_.has(t) or Vector2(t).distance_to(Vector2(into)) < 1.6 or (not line.is_empty() and Vector2(t).distance_to(Vector2(line[0])) < 1.6):
		return false
	var round_: Array = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]
	var free: Array = round_.map(func(d): return open.has(t + d) and not set_.has(t + d))
	var runs := 0
	for n in 8:
		if free[n] and not free[(n + 7) % 8]:
			# (a corner alone is no way through)
			if n % 2 == 1 or free[(n + 1) % 8]:
				runs += 1
	return runs <= 1


## The cavern's chest: a hidden room's loot. `unique`: one of the ten places a unique can lie ("the end of the Fault").
static func chests(map: LandMap, plan: Dictionary) -> Array:
	if not bool(plan.get("ok", false)):
		return []
	var tile: Vector2i = plan["chest"]
	var c := {"id": CHEST_ID, "pocket": -1, "kind": "hidden", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12), "unique": "fault"}
	c.merge(LootPlan._holds(map.seed_value, CHEST_ID, "hidden", true, 3, true))
	return [c]


## Puts it on the land, after Cairn Field's (its veil takes the next number) and before a save's changes.
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if not bool(plan.get("ok", false)):
		return
	var S := LandMap.SIZE
	var room := {}
	for t in plan["room"]:
		room[t] = true
	var bare := {}                  # nothing the land had there stays
	for key in ["fall", "shut", "way", "room", "seam"]:
		for t in plan[key]:
			bare[t] = true
	for pair in [[map.things, map._things_by_chunk], [map.plants, map._plants_by_chunk], [map.decals, map._decals_by_chunk], [map.animals, null]]:
		for it in (pair[0] as Array).filter(func(o): return bare.has(Vector2i(int(o["x"]) / 16, int(o["y"]) / 16))):
			(pair[0] as Array).erase(it)
			if pair[1] != null:
				LandMap._take_out(pair[1], map.chunk_key(int(it["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(it["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), it)
	for t: Vector2i in (plan["fall"] as Array) + (plan["shut"] as Array):
		map.kinds[LandMap.key(t.x, t.y)] = LandMap.ROCK
	for t: Vector2i in plan["way"]:
		map.kinds[LandMap.key(t.x, t.y)] = LandMap.SCREE
	for t: Vector2i in plan["seam"]:
		map.kinds[LandMap.key(t.x, t.y)] = LandMap.COPPER
	map.add_vein(plan["seam"], LandMap.COPPER)
	map.keeps.append_array(plan["keeps"])
	# The cavern, dark under the hill, and its veil.
	var tiles := PackedInt32Array()
	for t: Vector2i in plan["room"]:
		tiles.append(LandMap.key(t.x, t.y))
	tiles.sort()
	var was := PackedByteArray()
	var v := map.veils.size()
	for i in tiles:
		was.append(LandMap.WATER if map.kinds[i] == LandMap.WATER else LandMap.FLOOR)
		map.kinds[i] = LandMap.ROCK
		map.veil_of[i] = v
	map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was, "things": [], "plants": [], "decals": [],
		"lamps": plan["lamps"], "animals": [], "hidden": true, "wall": plan["wall"], "cellar": true})
	plan["veil"] = v


## Every tile the Fault's quest runs over outside its cavern: the rockfall you dig through and the opened way with the
## altar ground, {tile: true}. Nothing harder than plain rock may be laid on them (granite), and nothing built.
static func ways(plan: Dictionary) -> Dictionary:
	if not bool(plan.get("ok", false)):
		return {}
	if not plan.has("ways"):
		var out := {}
		for key in ["fall", "way"]:
			for t in plan[key]:
				out[t] = true
		plan["ways"] = out
	return plan["ways"]
