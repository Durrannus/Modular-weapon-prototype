extends RefCounted
## Where the Deep Quarry is on a land: the Shale Wyrm's lair (the Game Bible, "Shale Wyrm and the Deep Quarry"): "The
## lair sits behind a sealed shaft at the back of the Old Quarry, blocked by granite (needs a bronze pick), so players
## see it early and come back geared up. Arena: a circular chamber walled in granite, so nobody mines in before a bronze
## pick. After that, players may mine the walls to widen the arena for an easier fight, on purpose." What happens there
## is deep_quarry.gd's.
##
## Like the other places' plans nothing here changes how the land is made (`WorldGen.GEN` stays): it is worked out from
## the land every time the world is opened, after every other place has been put on it (so it keeps clear of them all)
## and before a save's digging. It runs on the thread that lays the land: the map and plain values only. Nothing in it is
## random: the same land always gives the same plan.
##
## THE LAYOUT (Claude's): the round is ROUND tiles from its middle to its wall, in the nearest rock to the Quarry's old
## cut that has room for it and RING tiles of rock round it, nothing else's. A way two tiles wide leads to it from a
## rock face of the Quarry's that looks at you: that is the shaft's mouth, with old timbers round it. All of the way and
## the round is under one veil: rock, until somebody digs through what blocks the mouth. The hoard is a small room
## behind the round's far wall, under a veil of its own, that opens when the Wyrm falls.
## A land with no such rock near its Quarry has `ok` false: no Deep Quarry (none is known).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")

const CHEST_ID := 9204               # its chest's own number in the world's save (the Fault's is 9203)
const ROUND := 9.5                   # tiles from the round's middle tile to its wall
const RING := 3                      # granite round it
const WAY_RING := 2                  # and round the way to it
const WAY_LONG := 60                  # a way longer than this (tiles) is only taken where there is no other
const PLUG := 2                      # tiles of the way that are solid granite at its mouth (it is as wide)
const ALONE := 13.2                  # rock this far from the round's middle belongs to nothing else (tiles)
const FAR := 58                      # it is looked for at most this far from the cut
const MOUTH_FAR := 20                # and its mouth this far (twice as far where that finds nothing)
const APART := 17.0                  # since the land's form LATER: and its mouth at least this far from the keg room's boulders (tiles)
const LAMPS := 9                     # lanterns round the wall
const LAMP_R := 92                   # how far each lights (the land's pixels, 16 to a tile)
const MIDDLE_R := 170                # and what reaches the middle
const SOFT := 9                      # and a ring of light with no lantern to it, between the two: without it the floor lay in
const SOFT_AT := 95.0                # petals of light with dark bands between (the Overseer). This far from the middle ...
const SOFT_R := 92                   # ... and each reaching this far


static func _i(t: Vector2i) -> int:
	return t.y * LandMap.SIZE + t.x


## {ok, middle (the tile its middle is on), round ({tile: true}), plug (the way's first two by two tiles, what blocks it),
## way (the rest of its tiles), dir (which way it goes in), front (the ground before it: this tile and the next one
## across), hoard {room, wall, chest}, lamps and niches (lanterns' tiles, round the wall and by the way), ring ({tile:
## true}: what is granite)}.
## `taken`: tiles that players have dug or put something on (`used`, below): it keeps clear of those too.
static func make(map: LandMap, quarry: Dictionary, chest_plan: Array = [], taken := {}, look := FAR) -> Dictionary:
	var plan := {"ok": false}
	if not (quarry.get("cut") is Rect2i):
		return plan
	var cut: Rect2i = quarry["cut"]
	var c := cut.position + cut.size / 2
	# How far every tile round the Quarry is from anything that is not plain, unclaimed rock.
	var R := look + 16
	var W := R * 2 + 1
	var from := c - Vector2i(R, R)
	var off := PackedFloat32Array()
	off.resize(W * W)
	var rim := map.region.grow(-6)
	for y in W:
		for x in W:
			var t := from + Vector2i(x, y)
			off[y * W + x] = 99.0 if rim.has_point(t) and LandMap.rocky(map.kind(t.x, t.y)) and not map.veil_of.has(_i(t)) else 0.0
	for k: Rect2i in map.keeps:
		var box := k.intersection(Rect2i(from, Vector2i(W, W)))
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				off[(y - from.y) * W + x - from.x] = 0.0
	for t: Vector2i in taken:
		var at := t - from
		if at.x >= 0 and at.y >= 0 and at.x < W and at.y < W:
			off[at.y * W + at.x] = 0.0
	for y in range(1, W):
		for x in range(1, W - 1):
			var i := y * W + x
			if off[i] > 0.0:
				off[i] = minf(off[i], minf(minf(off[i - 1], off[i - W]) + 1.0, minf(off[i - W - 1], off[i - W + 1]) + 1.4142))
	for y in range(W - 2, -1, -1):
		for x in range(W - 2, 0, -1):
			var i := y * W + x
			if off[i] > 0.0:
				off[i] = minf(off[i], minf(minf(off[i + 1], off[i + W]) + 1.0, minf(off[i + W - 1], off[i + W + 1]) + 1.4142))
	# The nearest place for the round that a way can lead to: from a face of the Quarry's own ground that looks at you, or
	# of the open ground a little further on; and only then (a few lands) from the side or the near edge of either.
	# (A way that would wind on and on is passed over for the next of these, unless they are all longer.)
	var least := {}
	var least_mid := Vector2i.ZERO
	var turns := [[MOUTH_FAR, true, 0], [MOUTH_FAR * 3 / 2, true, 0], [MOUTH_FAR, false, 0], [MOUTH_FAR * 2, false, 0]]
	if map.form >= WorldGen.LATER:
		turns = turns.map(func(t): return [t[0], t[1], APART]) + turns
	for turn in turns:
		if int(turn[2]) == 0 and map.form >= WorldGen.LATER and not least.is_empty():
			break
		var mouths := _mouths(map, off, from, W, c, turn[0], chest_plan).filter(func(m): return _from_kegs(quarry, m[2]) >= float(turn[2]))
		if not taken.is_empty():
			mouths = mouths.filter(func(m): return not taken.has(m[2]))
		if turn[1]:
			mouths = mouths.filter(func(m): return m[1] == Vector2i.UP)
		var reach := _reach(off, from, W, mouths)
		var mid := Vector2i(-1, -1)
		var best := INF
		for t: Vector2i in reach:
			var d := Vector2(t - c).length_squared() + float(t.y) * 0.001 + float(t.x) * 0.000001
			if d < best and t.x - from.x >= 16 and t.y - from.y >= 16 and t.x - from.x < W - 16 and t.y - from.y < W - 16 \
					and off[(t.y - from.y) * W + t.x - from.x] >= ALONE:
				best = d
				mid = t
		if mid.x >= 0:
			var way := _way(off, from, W, mid, mouths)
			if least.is_empty() or (way["line"] as Array).size() < (least["line"] as Array).size():
				least = way
				least_mid = mid
			if (way["line"] as Array).size() <= WAY_LONG:
				break
	if not least.is_empty():
		_lay_out(plan, least_mid, least)
		plan["ok"] = true
	elif look < FAR * 2:
		return make(map, quarry, chest_plan, taken, FAR * 2)       # (one land in a hundred has no room so near)
	return plan


## How far a tile is from the Old Quarry's rockfall (tiles).
static func _from_kegs(quarry: Dictionary, t: Vector2i) -> float:
	return Vector2(t).distance_to(Vector2(quarry["fall"][0])) if quarry.get("ok", false) == true else INF


## Where it lies in a world that is opened. `save`: the world's (null: a new one). A world that was played before there was
## a Deep Quarry may have been dug, built or lived in just where it would go: it is found a place clear of all of that,
## and the world's save keeps which (`kept`), because what is dug later must not move it. Where nothing is clear of the
## digging, clear of what has been put down will do; and where there is no room for that either, there is none.
## `fits`: false where the land is laid out again without its digging (WorldGen.still_fits).
static func open(map: LandMap, quarry: Dictionary, chest_plan: Array, save = null, fits := true) -> Dictionary:
	if not (save is Dictionary):
		return make(map, quarry, chest_plan)
	if fits and (save as Dictionary).get("deep") is Dictionary:
		var at = save["deep"].get("at")
		if at is Dictionary:
			return _again(map, at)
		return make(map, quarry, chest_plan)
	var stood := used(save, false)
	var all := used(save, fits)
	var plan := make(map, quarry, chest_plan, all)
	if not plan["ok"] and all.size() > stood.size():
		plan = make(map, quarry, chest_plan, stood)
	plan["moved"] = true
	return plan


## What the world's save keeps of a place that was found so: {} where there is none.
static func kept(plan: Dictionary) -> Dictionary:
	if not bool(plan.get("ok", false)):
		return {}
	var line: Array = []
	for t: Vector2i in plan["line"]:
		line.append([t.x, t.y])
	return {"middle": [plan["middle"].x, plan["middle"].y], "dir": [plan["dir"].x, plan["dir"].y], "front": [plan["front"].x, plan["front"].y], "line": line}


static func _again(map: LandMap, at: Dictionary) -> Dictionary:
	var plan := {"ok": false, "moved": true}
	var tile := func(v) -> Vector2i:
		if v is Array and (v as Array).size() == 2 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int):
			return Vector2i(int(v[0]), int(v[1]))
		return Vector2i(-9, -9)
	var mid: Vector2i = tile.call(at.get("middle"))
	var dir: Vector2i = tile.call(at.get("dir"))
	var line: Array = (at["line"] as Array).map(tile) if at.get("line") is Array else []
	var room := map.region.grow(-ceili(ROUND) - RING)
	if not room.has_point(mid) or line.size() <= PLUG or absi(dir.x) + absi(dir.y) != 1 or line.any(func(t): return not map.region.has_point(t)):
		return plan
	_lay_out(plan, mid, {"line": line, "dir": dir, "front": tile.call(at.get("front"))})
	plan["ok"] = true
	return plan


## The tiles of a world's save that players have put something on (what they built, chests put down, things let lie), and
## with `dug` what they have dug as well; and those beside them. {tile: true}.
static func used(save: Dictionary, dug: bool) -> Dictionary:
	var out := {}
	var add := func(x, y) -> void:
		if (x is float or x is int) and (y is float or y is int):
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					out[Vector2i(int(x) + dx, int(y) + dy)] = true
	if save.get("built") is Dictionary:
		for row in (save["built"] as Dictionary).values():
			if row is Array:
				for r in row:
					if r is Array and (r as Array).size() >= 3:
						# (a thing and a station say what they are first)
						add.call(r[1] if r[0] is String else r[0], r[2] if r[0] is String else r[1])
	if save.get("stores") is Array:
		for e in save["stores"]:
			if e is Dictionary:
				add.call(e.get("x"), e.get("y"))
	if dug and save.get("dug") is Array:
		for v in save["dug"]:
			if v is float or v is int:
				out[Vector2i(int(v) % LandMap.SIZE, int(v) / LandMap.SIZE)] = true
	return out


## Every place the way could leave the Quarry's own ground: [its first two by two tiles, the way it goes, the ground
## before it, how good]. A face of rock that looks at you is best, a side next, and the ground's near edge last.
static func _mouths(map: LandMap, off: PackedFloat32Array, from: Vector2i, W: int, c: Vector2i, far: int, chest_plan: Array) -> Array:
	var own := WatchpostPlan.own_ground(map, c, far)
	var busy: Array = []
	for ch in chest_plan:
		if ch.get("tile") is Vector2i:
			busy.append(ch["tile"])
	var tiles: Array = own.keys()
	tiles.sort()
	var out: Array = []
	for g: Vector2i in tiles:
		for row in [[Vector2i.UP, 0.0], [Vector2i.LEFT, 40.0], [Vector2i.RIGHT, 40.0], [Vector2i.DOWN, 60.0]]:
			var dir: Vector2i = row[0]
			var side := Vector2i(absi(dir.y), absi(dir.x))
			if not own.has(g + side) or not own.has(g - dir) or not own.has(g + side - dir):
				continue
			var first := g + dir * (2 if dir.x + dir.y < 0 else 1)
			# (rock all round the first tiles of the way)
			var fits := true
			for k in PLUG * 2:
				for j in range(-1, 3):
					var t := g + dir * (k + 1) + side * j - from
					if t.x < 0 or t.y < 0 or t.x >= W or t.y >= W or off[t.y * W + t.x] <= 0.0:
						fits = false
			if not fits or busy.any(func(b): return maxi(absi(b.x - g.x), absi(b.y - g.y)) <= 2):
				continue
			var s := Vector2(g).distance_to(Vector2(c)) * 0.7 + float(row[1])
			for t in map.things_in(g.x / LandMap.CHUNK, g.y / LandMap.CHUNK):
				var d := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16) - g
				if d.x >= -1 and d.x <= 2 and d.y >= -1 and d.y <= 2:
					s += 6.0                 # (something of the land's stands before it)
			out.append([first, dir, g, s])
	return out


## May the way go through the two by two tiles at t (its upper left one)? Rock, with a tile of it to spare all round.
static func _open_to(off: PackedFloat32Array, from: Vector2i, W: int, t: Vector2i) -> bool:
	var a := t - from
	if a.x < 1 or a.y < 1 or a.x >= W - 2 or a.y >= W - 2:
		return false
	var i := a.y * W + a.x
	return minf(minf(off[i], off[i + 1]), minf(off[i + W], off[i + W + 1])) >= 2.0


## Everywhere a way from one of the mouths can get to.
static func _reach(off: PackedFloat32Array, from: Vector2i, W: int, mouths: Array) -> Dictionary:
	var seen := {}
	var todo: Array = []
	for m in mouths:
		for up in range(PLUG, PLUG + 3):
			var t: Vector2i = m[0] + m[1] * up
			if _open_to(off, from, W, t):
				if not seen.has(t):
					seen[t] = true
					todo.append(t)
				break
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			if not seen.has(t + d) and _open_to(off, from, W, t + d):
				seen[t + d] = true
				todo.append(t + d)
	return seen


## The shortest way, two tiles wide, from the round's middle to one of the mouths, through rock with a tile of rock
## to spare on both sides: {line: the upper left tile of each two by two of it, from the mouth in, dir, front}. {} if none.
static func _way(off: PackedFloat32Array, from: Vector2i, W: int, mid: Vector2i, mouths: Array) -> Dictionary:
	var steps := {}
	var back := {}
	var todo: Array = [mid]
	steps[mid] = 0
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		# (On the way it was going first: long straight lines rather than stairs.)
		var dirs: Array = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]
		if back.has(t):
			var on: Vector2i = t - (back[t] as Vector2i)
			dirs.erase(on)
			dirs.push_front(on)
		for d: Vector2i in dirs:
			var n := t + d
			if steps.has(n) or not _open_to(off, from, W, n):
				continue
			steps[n] = int(steps[t]) + 1
			back[n] = t
			todo.append(n)
	var best := INF
	var at: Array = []
	for m in mouths:
		for up in range(PLUG, PLUG + 3):     # (the first tiles run straight in, however close the ground is beside them)
			var t: Vector2i = m[0] + m[1] * up
			if steps.has(t):
				var s := float(steps[t]) + float(m[3])
				if s < best:
					best = s
					at = m
				break
	if at.is_empty():
		return {}
	var out: Array = [at[0]]
	while out.size() <= PLUG or not steps.has(out.back()):
		out.append((out.back() as Vector2i) + (at[1] as Vector2i))
	while Vector2(out.back()).distance_to(Vector2(mid)) > ROUND - 1.5:
		out.append(back[out.back()])
	return {"line": out, "dir": at[1], "front": at[2]}


static func _lay_out(plan: Dictionary, mid: Vector2i, found: Dictionary) -> void:
	var line: Array = found["line"]
	var round_ := {}
	var r := ceili(ROUND)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if Vector2(x, y).length() <= ROUND:
				round_[mid + Vector2i(x, y)] = true
	var plug: Array = []
	var way: Array = []
	var seen := {}
	for k in line.size():
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var t: Vector2i = line[k] + d
			if seen.has(t) or round_.has(t):
				continue
			seen[t] = true
			(plug if k == 0 else way).append(t)       # (its first two by two tiles are what blocks it)
	plan["middle"] = mid
	plan["round"] = round_
	plan["way"] = way
	plan["line"] = line
	plan["plug"] = plug
	plan["dir"] = found["dir"]
	plan["front"] = found["front"]
	# The hoard: behind the wall furthest up, so its opening faces you.
	var up := mid + Vector2i(0, -int(ROUND) - 1)
	plan["hoard"] = {"wall": up, "room": Rect2i(up.x - 1, up.y - 2, 3, 2), "chest": up + Vector2i(0, -2)}
	# Lanterns round the wall, clear of the way in and of the hoard.
	var into := Vector2.ZERO
	for t: Vector2i in way:
		if Vector2(t).distance_to(Vector2(mid)) < ROUND + 1.6:
			into += Vector2(t - mid).normalized()
	var lamps: Array = []
	for k in LAMPS:
		var a := -PI * 0.5 + (float(k) + 0.5) / float(LAMPS) * TAU
		var best := Vector2i(-1, -1)
		var near := INF
		for t: Vector2i in round_:
			var d := Vector2(t - mid)
			if d.length() < ROUND - 1.1 or absi(t.x - up.x) <= 1 and t.y < mid.y:
				continue
			if way.any(func(w): return maxi(absi(w.x - t.x), absi(w.y - t.y)) <= 1):
				continue
			var s := d.distance_to(Vector2.from_angle(a) * ROUND)
			if s < near:
				near = s
				best = t
		if best.x >= 0 and near < 3.0 and not lamps.has(best):
			lamps.append(best)
	plan["lamps"] = lamps
	# And along the way, in its upper wall, one every so often.
	var by_way: Array = []
	for k in range(PLUG + 3, line.size() - 3):
		var t: Vector2i = line[k] + Vector2i(0, -1)
		if seen.has(t) or not seen.has(t + Vector2i(0, 1)) or by_way.any(func(o): return Vector2(o).distance_to(Vector2(t)) < 7.0):
			continue
		by_way.append(t)
	plan["niches"] = by_way
	for t in by_way:
		way.append(t)
		seen[t] = true
	# What is granite: a shell round all of it, and what blocks its mouth.
	var ring := {}
	for t: Vector2i in plug + way:
		for y in range(-WAY_RING, WAY_RING + 1):
			for x in range(-WAY_RING, WAY_RING + 1):
				ring[t + Vector2i(x, y)] = true
	for y in range(-r - RING, r + RING + 1):
		for x in range(-r - RING, r + RING + 1):
			if Vector2(x, y).length() <= ROUND + float(RING):
				ring[mid + Vector2i(x, y)] = true
	plan["ring"] = ring


## The hoard's chest: "One of the Highlands' shuffled unique chest spots (a good loot chest when the unique isn't there)".
static func chests(map: LandMap, plan: Dictionary) -> Array:
	if not bool(plan.get("ok", false)):
		return []
	var tile: Vector2i = plan["hoard"]["chest"]
	var c := {"id": CHEST_ID, "pocket": -1, "kind": "hidden", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12), "unique": "deep"}
	c.merge(LootPlan._holds(map.seed_value, CHEST_ID, "hidden", true, 3, true))
	return [c]


## Where the Split thread lies: on a slab in the hoard, beside the chest (Darren, 29 December: "split at the wyrm boss
## reward"). (-1, -1) where there is no Deep Quarry.
static func split_spot(plan: Dictionary) -> Vector2i:
	if not bool(plan.get("ok", false)):
		return Vector2i(-1, -1)
	return (plan["hoard"]["chest"] as Vector2i) + Vector2i(1, 1)


## Puts it on the land, after the Fault's (its two veils take the next numbers) and before a save's changes.
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if not bool(plan.get("ok", false)):
		return
	var hoard: Dictionary = plan["hoard"]
	var room: Rect2i = hoard["room"]
	map.keeps.append(room.grow(1))           # (nobody digs into the hoard before the Wyrm has fallen)
	# (Whatever grew before the shaft's mouth is gone: it is walked through.)
	var side := Vector2i(absi((plan["dir"] as Vector2i).y), absi((plan["dir"] as Vector2i).x))
	for t in map.things.duplicate():
		var at := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)
		if at in [plan["front"], plan["front"] + side, plan["front"] - plan["dir"], plan["front"] + side - plan["dir"]]:
			map.things.erase(t)
			LandMap._take_out(map._things_by_chunk, map.chunk_key(at.x / LandMap.CHUNK, at.y / LandMap.CHUNK), t)
	var things: Array = []
	var lamps: Array = []
	var mid: Vector2i = plan["middle"]
	for t: Vector2i in plan["lamps"]:
		things.append({"n": "lantern", "x": t.x * 16 + 8, "y": t.y * 16 + 11, "f": t.x > mid.x})
		lamps.append({"x": t.x * 16 + 8, "y": t.y * 16 + 6, "r": LAMP_R})
	for t: Vector2i in plan["niches"]:
		things.append({"n": "lantern", "x": t.x * 16 + 8, "y": t.y * 16 + 11, "f": false})
		lamps.append({"x": t.x * 16 + 8, "y": t.y * 16 + 6, "r": 60})
	lamps.append({"x": mid.x * 16 + 8, "y": mid.y * 16 + 8, "r": MIDDLE_R})
	for k in SOFT:
		var on := Vector2.from_angle(-PI * 0.5 + float(k) / float(SOFT) * TAU) * SOFT_AT
		lamps.append({"x": mid.x * 16 + 8 + roundi(on.x), "y": mid.y * 16 + 8 + roundi(on.y), "r": SOFT_R})
	plan["veil"] = _veil(map, (plan["round"] as Dictionary).keys() + (plan["way"] as Array), things, lamps, (plan["plug"] as Array).back())
	var inner: Array = [hoard["wall"]]
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			inner.append(Vector2i(x, y))
	hoard["veil"] = _veil(map, inner, [], [{"x": room.position.x * 16 + 24, "y": room.position.y * 16 + 18, "r": 50}], hoard["wall"])


static func _veil(map: LandMap, tiles_: Array, things: Array, lamps: Array, wall: Vector2i) -> int:
	var v := map.veils.size()
	var tiles := PackedInt32Array()
	for t: Vector2i in tiles_:
		tiles.append(_i(t))
	tiles.sort()
	var was := PackedByteArray()
	for i in tiles:
		was.append(LandMap.FLOOR)
		map.kinds[i] = LandMap.ROCK
		map.veil_of[i] = v
	map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was, "things": things, "plants": [], "decals": [],
		"lamps": lamps, "animals": [], "hidden": true, "wall": wall, "cellar": true})
	return v


## Its shell is granite (granite.gd's `LandMap.granite`), whatever ore the land had there. After Granite.lay.
## `leave`: tiles that stay as they are (another place's way); so does everything under another place's veil.
static func harden(map: LandMap, plan: Dictionary, leave := {}) -> void:
	if not bool(plan.get("ok", false)):
		return
	for t: Vector2i in plan["ring"]:
		if LandMap.rocky(map.kind(t.x, t.y)) and not leave.has(t) and int(map.veil_of.get(_i(t), plan["veil"])) >= int(plan["veil"]):
			map.kinds[_i(t)] = LandMap.ROCK
			map.granite[_i(t)] = true


## The ground nobody builds on: the round, the way to it and what they are cut from, and the ground before its mouth.
static func grounds(plan: Dictionary) -> Dictionary:
	if not bool(plan.get("ok", false)):
		return {}
	if not plan.has("grounds"):
		var out: Dictionary = (plan["ring"] as Dictionary).duplicate()
		var side := Vector2i(absi((plan["dir"] as Vector2i).y), absi((plan["dir"] as Vector2i).x))
		for d: Vector2i in [Vector2i.ZERO, side]:
			out[(plan["front"] as Vector2i) + d] = true
			out[(plan["front"] as Vector2i) + d - (plan["dir"] as Vector2i)] = true
		plan["grounds"] = out
	return plan["grounds"]
