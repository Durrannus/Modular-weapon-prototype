extends RefCounted
## The small maze inside the Hound Den (26 December; Darren: "it's meant to be like a wee maze kinda where there's
## different patches etc", "add in things to do etc so it doesn't just take 10 seconds to do"). den_plan.gd's first
## tunnels stay as they are, because older worlds have had things built, dug and left in them; this cuts more places
## out of the plain rock round them, winding tunnels between those, and says where everything in there goes. What
## happens there is den.gd's.
##
## THE PLACES (Claude's layout): as many of these as there is rock for. Four big ones: "lair", the farthest in, where the
## pack's leader and the Den's chest are; "nest", where two hounds sleep, never on the only way there; "larder" and
## "pool". Three small dead ends: "wall", "store" and "grotto". The first tunnels' chambers are the "hall" (`deep`: the
## leader's before the maze), the "camp" (`mid`: the fallen adventurer's) and the pup's "hole". Up to three of the big
## places have a second way out, so the tunnels run round in loops. What stands in each is den_things.gd's.
##
## Like den_plan.gd it runs on the thread that lays the land: the map and plain values only. The same land gives the
## same maze, and the world's save keeps what was cut (`data`), so it is worked out once for each world.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LATER := 3                              # (WorldGen.LATER, which reads this script's neighbours)
const Snow := preload("res://scripts/highlands/snow.gd")

const REACH := Rect2i(-40, -56, 81, 72)      # the ground it may use, from the opening's tile
const BIG := Vector2(4.8, 3.6)               # about half as wide and high: a place with room for a fight ...
const SMALL := Vector2(2.7, 2.1)             # ... and a dead end's
## THE LAKE (since the land's form LATER, 29 December; Darren: "lake of ice needs to be a lot bigger", "maybe with
## obsicals thet you have to go round"): one great cave dealt before the other places, which is the "pool" then, with
## pillars of rock left standing in it. On the few lands with no rock for it, smaller, or the pool as it was.
const LAKE := [Vector2(9.6, 6.8), Vector2(8.4, 6.0), Vector2(7.2, 5.2)]
const LAKE_WORTH := 40.0
const VEINS := 14                            # tiles of ore at most in it
const PILLARS := 5                           # at most so many pillars ...
const APART := 4.6                           # ... their middles this far from each other (tiles), and two tiles of ice or more to the shore
const ENOUGH := 174.0                        # (nearly everything, and a good walk: dealt no more)
const SIZES := [[1.0, 2], [0.82, 2], [0.68, 1]]      # how big its places are and how many tiles of rock stand between two parts: on a land
                                             # with little rock round the Den it is dealt again, smaller and closer
const POOR := 136.0                          # (what counts as little: less of a maze than this)
const TRIES := 24                            # how often it is dealt, and the best kept
const TURNS := 5                             # how dear a tile is for a tunnel, at most ...
const FAR_IN := 75.0                         # tiles to walk to the leader: about this is best
const HARD := 26                             # ... but for the hard blocks of rock, which it winds round
const HUG := 9                               # and one right beside another part of it
const CLEAR := 11.0                          # tiles: nothing of another place lies nearer than this to the middle of the leader's lair, and
                                             # every one can be walked to without coming nearer: her pack is not to hear or see
                                             # anybody who digs, searches or fights her out there (den_hunt.gd)
const SIGHT := 9.5                           # tiles: how far one of them sees (foes/pack.gd)
const TOO_NEAR := [14.0, 5.0]                # what a place that does costs a maze, and a dead end (there to find, they are worth 12 and 7)
const NEVER := ["arch", "hole", "side"]      # nothing new opens into these of the first tunnels
const OLD := ["arch", "early", "camp", "late", "side", "hole", "deep"]      # the first tunnels


## One part of it: a place or a tunnel.
class Part:
	var bit := 0
	var tiles := {}
	var middle := Vector2i.ZERO


## The ground it is cut from, and what is cut so far.
class Ground:
	var box := Rect2i()
	var free := PackedByteArray()       # 1: may be cut
	var ore := PackedByteArray()        # 1: ore that may be left standing in the lake, a pillar of it
	var near := PackedInt32Array()      # which parts are within `apart` of a tile (their bits)
	var reach := PackedByteArray()      # 1: a tunnel from the first ones could come here at all (_reach_of) ...
	var cells := PackedInt32Array()     # ... and the tiles that lie under its block somewhere there
	var part := PackedInt32Array()      # which part a tile is (its bit), or 0
	var parts := {}                     # name -> Part
	var joins := {}                     # name -> {what it opens into: true}
	var price := PackedInt32Array()     # what a tunnel pays for a tile: by blocks of rock, so that it goes round the dear ones
	var salt := 0
	var bits := 0
	var door := Vector2i.ZERO           # the opening's tile
	var great := false                  # this land's maze has the lake
	var lakes: Array = []               # [[half its size, the middles there is rock for]], or [] (the older lands)
	var apart := 2                      # tiles of rock left standing between two parts of it

	func deal(dice: int) -> void:
		salt += dice & 0xfff
		price.resize(free.size())
		var rows := box.size.x
		var blocks := PackedInt32Array()          # (one price for each block of three by three tiles)
		var across := (rows + 1) / 3 + 1
		for k in across * ((box.size.y + 3) / 3 + 1):
			var h := Snow._h(k % across, k / across, salt)
			blocks.append(HARD if h < 0.3 else 1 + int(h * TURNS))
		for y in box.size.y:
			var row := (y + salt % 5) / 3 * across
			for x in rows:
				if free[y * rows + x] == 1:
					price[y * rows + x] = blocks[row + (x + salt % 3) / 3]

	func at(t: Vector2i) -> int:
		return (t.y - box.position.y) * box.size.x + t.x - box.position.x

	## A part of it: these tiles, more of them if it is there already. None at all is a part too: where the camp lies right
	## behind the mouth, nothing of the first tunnel comes before it ("early"), and the camp is walked into from the mouth.
	func add(name: String, tiles: Array) -> Part:
		var p: Part = parts.get(name)
		if p == null:
			p = Part.new()
			p.bit = 1 << bits
			bits += 1
			parts[name] = p
			joins[name] = {}
			if not tiles.is_empty():
				p.middle = tiles[tiles.size() / 2]
		for t: Vector2i in tiles:
			if not box.has_point(t):
				continue
			p.tiles[t] = true
			part[at(t)] |= p.bit
			var from := t - box.position
			for y in range(maxi(from.y - apart, 0), mini(from.y + apart + 1, box.size.y)):
				for i in range(y * box.size.x + maxi(from.x - apart, 0), y * box.size.x + mini(from.x + apart + 1, box.size.x)):
					near[i] |= p.bit
		return p

	func copy() -> Ground:
		var g := Ground.new()
		g.box = box
		g.free = free                   # (never changed once made, nor the next)
		g.ore = ore
		g.reach = reach
		g.cells = cells
		g.near = near.duplicate()
		g.part = part.duplicate()
		g.salt = salt
		g.bits = bits
		g.door = door
		g.apart = apart
		g.lakes = lakes
		for k in parts:
			var p := Part.new()
			p.bit = parts[k].bit
			p.middle = parts[k].middle
			p.tiles = parts[k].tiles.duplicate()
			g.parts[k] = p
			g.joins[k] = joins[k].duplicate()
		return g


## The maze for this land: {"tiles": [what is cut], "places": {name: [tiles]}, "ways": {name: [tiles]}, "steps": {name: how
## far it is from the opening}}, as much of it as fits. `used`: tiles that are somebody's.
static func make(map: LandMap, plan: Dictionary, cols: Vector2i, used: Dictionary) -> Dictionary:
	var best: Array = [-INF, null, []]
	for row in SIZES:
		if best[0] < POOR:
			_best_of(_ground(map, plan, cols, used, int(row[1])), float(row[0]), hash([map.seed_value, "the maze", row[0]]), best)
	# (Dead ends there was no ground for far off: half as far from the leader is better than none, and where there is still
	# none at all, wherever one fits.)
	var g: Ground = best[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the maze's last dead ends"])
	_dead_ends(g, rng, best[2][0], best[2][1], _farthest(g.parts.keys().filter(func(k: String): return k.begins_with("big")), _walk(g)), 0.5)
	if not g.parts.keys().any(func(k: String): return k.begins_with("small")):
		_dead_ends(g, rng, best[2][0], best[2][1], "", 1.0)
	return _plan_of(g)


## Deals the maze again and again; `best` ends as [how good, the ground, [how big its places are,
## where a dead end has room]] of the best.
static func _best_of(first: Ground, share: float, dice: int, best: Array) -> void:
	first.lakes = _lake_spots(first) if first.great else []
	var big := _spots(first, BIG * share)
	var small := _spots(first, SMALL * share)
	for n in TRIES:
		var g := first.copy()
		var worth := _deal(g, hash([dice, n]), share, big, small)
		if worth > best[0]:
			best[0] = worth
			best[1] = g
			best[2] = [share, small]
		if worth >= ENOUGH:
			return


# --- The save ----------------------------------------------------------------------------------------------------

## The Den's floor that was somebody's when the maze was cut (a builder's, in an older world), out of `used`: den_things.gd
## lays everything clear of these, and of nothing that is built there later, so the save keeps them and nothing moves.
static func theirs(map: LandMap, plan: Dictionary, used: Dictionary) -> Array:
	var box := Rect2i((plan["gap"] as Vector2i) + REACH.position, REACH.size)
	var out: Array = used.keys().filter(func(t): return box.has_point(t) and map.kind(t.x, t.y) == LandMap.FLOOR)
	out.sort()
	return out


## What the world's save keeps of it: {"places": {name: [tiles as numbers]}, "ways": the same, "steps": {name: steps},
## "theirs": [tiles as numbers]}.
static func data(maze: Dictionary) -> Dictionary:
	if maze.is_empty():
		return {}
	var out := {"places": {}, "ways": {}, "steps": (maze["steps"] as Dictionary).duplicate()}
	for kind: String in ["places", "ways"]:
		for k: String in maze[kind]:
			out[kind][k] = _numbers(maze[kind][k])
	out["theirs"] = _numbers(maze.get("theirs", []))
	return out


static func _numbers(tiles: Array) -> Array:
	return tiles.map(func(t): return t.y * LandMap.SIZE + t.x)


static func _tiles(numbers) -> Array:
	var out: Array = []
	for v in numbers if numbers is Array else []:
		if v is float or v is int:
			out.append(Vector2i(int(v) % LandMap.SIZE, int(v) / LandMap.SIZE))
	return out


## The maze as `make` gave it, from what the save says, or {}.
static func from_save(d) -> Dictionary:
	if not (d is Dictionary) or not (d.get("places") is Dictionary) or not (d.get("ways") is Dictionary) or not (d.get("steps") is Dictionary):
		return {}
	var out := {"tiles": [], "places": {}, "ways": {}, "steps": {}}
	var cut := {}
	for k in d["steps"]:
		out["steps"][str(k)] = int(d["steps"][k])
	for kind: String in ["places", "ways"]:
		for k in d[kind]:
			var tiles := _tiles(d[kind][k])
			for t: Vector2i in tiles:
				cut[t] = true
			out[kind][str(k)] = tiles
	if d.get("theirs") is Array:
		out["theirs"] = _tiles(d["theirs"])
	out["tiles"] = cut.keys()
	out["tiles"].sort()
	return out


# --- The ground ------------------------------------------------------------------------------------------------

static func _ground(map: LandMap, plan: Dictionary, cols: Vector2i, used: Dictionary, apart: int) -> Ground:
	var g := Ground.new()
	g.apart = apart
	g.great = map.form >= LATER
	g.door = plan["gap"]
	var gap: Vector2i = plan["gap"]
	g.box = Rect2i(gap + REACH.position, REACH.size)
	g.salt = int(map.seed_value & 0xffff) + 171
	var n := g.box.size.x * g.box.size.y
	g.free.resize(n)
	g.near.resize(n)
	g.part.resize(n)
	var line: Array = plan["line"]
	var mid: Rect2i = plan["mid"]
	var in_mid := line.size() / 2
	for k in line.size():
		if mid.has_point(line[k]):
			in_mid = k
			break
	# The first tunnels, in parts: the way in as far as a fork may leave it, on to the camp, the camp, and on from there.
	var early: Array = []
	var middle: Array = _tiles_of(mid)
	var late: Array = []
	for k in line.size():
		var four := _tiles_of(Rect2i(line[k], Vector2i(2, 2)))
		if k < in_mid - 3:
			early.append_array(four)
		elif k < in_mid + 6:
			middle.append_array(four)
		else:
			late.append_array(four)
	var arch: Array = plan["way"].filter(func(t): return t.y > gap.y - 5)
	for x in range(cols.x, cols.y + 1):
		for k in range(-1, 4):
			arch.append(gap + Vector2i(x, -k))
	g.add("arch", arch)
	g.add("early", early)
	g.add("camp", middle)
	g.add("late", late)
	g.add("side", plan["side"])
	g.add("hole", _tiles_of(plan["hole"]))
	g.add("deep", _tiles_of(plan["deep"]))
	_free(map, g, used)
	# The rock beside the opening, and that behind the chest, the remains and the pup, stays.
	for t: Vector2i in _tiles_of(Rect2i(gap + Vector2i(cols.x - 3, -4), Vector2i(cols.y - cols.x + 7, 6))):
		g.free[g.at(t)] = 0
	for name: String in ["chest", "remains", "pup"]:
		var t: Vector2i = plan[name]
		while g.part[g.at(t)] != 0:
			t.y -= 1
		for q: Vector2i in _tiles_of(Rect2i(t + Vector2i(-1, -2), Vector2i(3, 3))):
			g.free[g.at(q)] = 0
	_reach_of(g)
	return g


## Where a tunnel's two by two block could ever come to from the first tunnels: a place put down in rock cut off from
## that needs no way looked for (most of the time it took, on a land with little rock round its Den).
static func _reach_of(g: Ground) -> void:
	var w := g.box.size.x
	var n := g.free.size()
	var no := 0
	for k: String in NEVER:
		no |= g.parts[k].bit
	var ok := PackedByteArray()
	ok.resize(n)
	for i in n:
		ok[i] = 1 if (g.part[i] != 0 and (g.part[i] & no) == 0) or (g.part[i] == 0 and g.free[i] == 1 and (g.near[i] & no) == 0) else 0
	g.reach.resize(n)
	var todo := PackedInt32Array()
	for i in n:
		if g.part[i] != 0 and ok[i] == 1:
			g.reach[i] = 1
			todo.append(i)
	while not todo.is_empty():
		var i := todo[-1]
		todo.remove_at(todo.size() - 1)
		for d: int in [-w, -1, 1, w]:
			var j := i + d
			if j >= 0 and j + w + 1 < n and g.reach[j] == 0 and ok[j] + ok[j + 1] + ok[j + w] + ok[j + w + 1] == 4:
				g.reach[j] = 1
				todo.append(j)
	for i in range(w + 1, n):
		if ok[i] == 1 and g.reach[i] + g.reach[i - 1] + g.reach[i - w] + g.reach[i - w - 1] > 0:
			g.cells.append(i)


## What may be cut: plain rock, nobody's, with two tiles of rock round it to everything that is not the Den's.
static func _free(map: LandMap, g: Ground, used: Dictionary) -> void:
	var rows := g.box.size.x
	g.ore.resize(g.free.size())
	var open := PackedByteArray()          # ground that is not ours, dug or walked on
	open.resize(g.free.size())
	var land := map.region.grow(-5)
	for i in g.free.size():
		var t := g.box.position + Vector2i(i % rows, i / rows)
		var k := map.kind(t.x, t.y)
		if g.part[i] == 0 and (not LandMap.rocky(k) or map.veil_at(t.x, t.y) >= 0):
			open[i] = 1
		elif k == LandMap.ROCK and land.has_point(t) and not map.fixed(t.x, t.y) and not map.is_granite(t.x, t.y) and not used.has(t):
			g.free[i] = 1
		elif LandMap.rocky(k) and k != LandMap.ROCK and land.has_point(t) and not map.fixed(t.x, t.y) and not map.is_granite(t.x, t.y) and not used.has(t):
			g.ore[i] = 1
	var end := g.box.size.y
	for i in open.size():                # (one tile of rock to anybody else's ground, as the first tunnels)
		if open[i] == 0:
			continue
		var x := i % rows
		var y := i / rows
		for v in range(maxi(y - 1, 0), mini(y + 2, end)):
			for u in range(maxi(x - 1, 0), mini(x + 2, rows)):
				g.free[v * rows + u] = 0
				g.ore[v * rows + u] = 0
	for x in rows:
		g.free[x] = 0
		g.free[(end - 1) * rows + x] = 0
	for y in end:
		g.free[y * rows] = 0
		g.free[y * rows + rows - 1] = 0


# --- Dealing it out ----------------------------------------------------------------------------------------------

## Puts the places down and joins them. How good a maze it is: every place, every loop, and most of all a way round to
## the leader that is not the old straight one.
static func _deal(g: Ground, dice: int, share: float, big: Array, small: Array) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	g.deal(dice)
	var worth := 0.0
	var rooms: Array = []
	for row: Array in g.lakes:
		if _put_lake(g, rng, row[0], row[1]):
			worth += LAKE_WORTH
			break
	for name: String in ["big_0", "big_1", "big_2"] + ([] if g.parts.has("lake") else ["big_3"]):
		if _put(g, rng, name, BIG * share, big, 27.0, NEVER):
			rooms.append(name)
			worth += [36.0, 24.0, 12.0, 12.0][rooms.size() - 1]      # (hers, and one more she can strike in, before all else)
	# Each place on to somewhere else as well: the loops.
	var loops := 0
	rooms.reverse()
	for name: String in (["lake"] if g.parts.has("lake") else []) + rooms + ["deep"]:
		if loops < 3 and _join(g, name, NEVER + g.joins[name].keys(), "on_" + name):
			loops += 1
			worth += 16.0 if loops < 3 else 8.0
	# The farthest in is the leader's. And small ones at dead ends, that nothing else opens into, well away from her.
	var lair := _farthest(rooms, _walk(g))
	worth += 7.0 * float(_dead_ends(g, rng, share, small, lair, 1.0))
	if lair == "":
		return worth + 0.5 * (FAR_IN - absf(FAR_IN))
	# A good walk in to her, and none of the others on her doorstep.
	var far := int(_walk(g)[lair])
	for name: String in _too_near(g, lair):
		worth -= TOO_NEAR[1] if name.begins_with("small") else TOO_NEAR[0]
	return worth + 0.5 * (FAR_IN - absf(FAR_IN - float(far)))


## Puts down the dead ends that are not there yet, CLEAR (or that share of it, `off`) of the leader's lair. How many it did.
static func _dead_ends(g: Ground, rng: RandomNumberGenerator, share: float, small: Array, lair: String, off: float) -> int:
	var names := ["small_0", "small_1", "small_2"]
	var ends := NEVER + g.parts.keys().filter(func(k: String): return k in names or k.trim_prefix("to_") in names)
	if lair != "":
		ends.append_array([lair] + g.joins[lair].keys().filter(func(k: String): return k.begins_with("to_") or k.begins_with("on_")))
	var n := 0
	for name: String in names:
		if not g.parts.has(name) and _put(g, rng, name, SMALL * share, small, 16.0, ends, _middle(g, lair), off):
			ends.append_array([name, "to_" + name])
			n += 1
	return n


## The one of these places that is farthest in, or "".
static func _farthest(names: Array, steps: Dictionary) -> String:
	var best := ""
	for k: String in names:
		if best == "" or int(steps[k]) > int(steps[best]) or (steps[k] == steps[best] and k > best):
			best = k
	return best


## The middle of a part, or Vector2.INF when there is none of that name.
static func _middle(g: Ground, name: String) -> Vector2:
	if not g.parts.has(name):
		return Vector2.INF
	var sum := Vector2.ZERO
	for t: Vector2i in g.parts[name].tiles:
		sum += Vector2(t)
	return sum / float(g.parts[name].tiles.size())


## The places that lie nearer than CLEAR to the middle of the leader's, are only walked to by coming so near, or are in
## plain sight of it.
static func _too_near(g: Ground, lair: String) -> Array:
	var mid := _middle(g, lair)
	var round_it := _walk(g, lair, mid)
	return g.parts.keys().filter(func(k: String) -> bool:
		if k == lair or not (k in ["deep", "camp", "hole", "lake"] or k.begins_with("big") or k.begins_with("small")):
			return false
		var near := INF
		for t: Vector2i in g.parts[k].tiles:
			near = minf(near, Vector2(t).distance_to(mid))
		return near < CLEAR or not round_it.has(k) or (near < SIGHT + BIG.x and _in_sight(g, g.parts[k].tiles.keys(), g.parts[lair].tiles.keys())))


## Can one of these tiles be seen from one of those, no farther than a hound sees? (Every other tile is asked.)
static func _in_sight(g: Ground, a: Array, b: Array) -> bool:
	for i in range(0, a.size(), 2):
		for j in range(0, b.size(), 2):
			var way := Vector2(b[j] - a[i])
			var long := way.length()
			if long > SIGHT:
				continue
			var steps := ceili(long * 2.0)
			var open := true
			for n in range(1, steps):
				if g.part[g.at(Vector2i((Vector2(a[i]) + way * float(n) / float(steps)).round()))] == 0:
					open = false
					break
			if open:
				return true
	return false


## How many steps it is from the opening to each part: name -> steps (nothing for one that cannot be walked to).
## Without going through part `but`, if one is named, nor nearer than CLEAR to `shy_of`.
static func _walk(g: Ground, but := "", shy_of := Vector2.INF) -> Dictionary:
	var w := g.box.size.x
	var out := {}
	var got := 0
	var left := g.part.duplicate()
	if but != "":
		for t: Vector2i in g.parts[but].tiles:
			left[g.at(t)] = 0
	if shy_of != Vector2.INF:
		var r := ceili(CLEAR)
		for t: Vector2i in _tiles_of(Rect2i(Vector2i(shy_of) - Vector2i(r, r), Vector2i(r * 2 + 2, r * 2 + 2)).intersection(g.box)):
			if Vector2(t).distance_squared_to(shy_of) < CLEAR * CLEAR:
				left[g.at(t)] = 0
	var now := PackedInt32Array()
	now.append(g.at(g.door))
	left[g.at(g.door)] = 0
	var steps := 0
	while not now.is_empty():
		var next := PackedInt32Array()
		steps += 1
		for i in now:
			for d: int in [-w, -1, 1, w]:
				var bits: int = left[i + d]
				if bits == 0:
					continue
				left[i + d] = 0
				next.append(i + d)
				if (bits & ~got) != 0:
					got |= bits
					_reached(g, bits, steps, out)
		now = next
	return out


## These parts were come to, so many steps in (what was come to before keeps its own).
static func _reached(g: Ground, bits: int, steps: int, out: Dictionary) -> void:
	for k: String in g.parts:
		if (g.parts[k].bit & bits) != 0 and not out.has(k):
			out[k] = steps


## A place put down and joined to what is nearest but for `shun`, all of it CLEAR (or that share
## of it) of `shy_of`, or nothing done.
static func _put(g: Ground, rng: RandomNumberGenerator, name: String, half: Vector2, spots: Array, most: float, shun: Array, shy_of := Vector2.INF, share := 1.0) -> bool:
	if not _place(g, rng, name, half, spots, most, shy_of, CLEAR * share + half.x):
		return false
	if _join(g, name, shun, "to_" + name):
		return true
	_take_back(g, name)
	return false


## Every middle where a room this size would have rock to be cut from.
static func _spots(g: Ground, half: Vector2) -> Array:
	var out: Array = []
	var r := Vector2i(half.ceil())
	for y in range(g.box.position.y + r.y, g.box.end.y - r.y):
		for x in range(g.box.position.x + r.x, g.box.end.x - r.x):
			if _room(g, Vector2i(x, y), half):
				out.append(Vector2i(x, y))
	return out


## Puts a place down on rock that has room for it, no farther than `most` tiles from something that is there already.
static func _place(g: Ground, rng: RandomNumberGenerator, name: String, half: Vector2, spots: Array, most: float, shy_of: Vector2, by: float) -> bool:
	if spots.is_empty():
		return false
	for n in 60:
		var mid: Vector2i = spots[rng.randi() % spots.size()]
		if not _room(g, mid, half) or (shy_of != Vector2.INF and Vector2(mid).distance_to(shy_of) < by):
			continue
		var near := false
		for k: String in g.parts:
			if k != "arch" and not g.parts[k].tiles.is_empty() and Vector2(g.parts[k].middle).distance_to(Vector2(mid)) < most:
				near = true
				break
		if not near:
			continue
		var r := Vector2i(half.ceil())
		g.add(name, _tiles_of(Rect2i(mid - r, r * 2 + Vector2i.ONE)).filter(func(t): return _in_room(t, mid, half, g.salt)))
		return true
	return false


## Is tile `t` in a room of about this size round `mid` (round, with an uneven edge)?
static func _in_room(t: Vector2i, mid: Vector2i, half: Vector2, salt: int) -> bool:
	var u := (Vector2(t - mid) / half).abs()
	return pow(pow(u.x, 2.4) + pow(u.y, 2.4), 1.0 / 2.4) + 0.5 * (Snow._noise(t.x, t.y, 2.2, salt) - 0.5) < 1.0


static func _room(g: Ground, mid: Vector2i, half: Vector2) -> bool:
	var r := Rect2i(mid - Vector2i(half.ceil()), Vector2i(half.ceil()) * 2 + Vector2i.ONE)
	if not g.box.encloses(r):
		return false
	for y in range(r.position.y, r.end.y):
		var i := g.at(Vector2i(r.position.x, y))
		for x in r.size.x:
			if g.free[i + x] == 0 or g.near[i + x] != 0:
				return false
	return true


## Every other middle where there is rock for the lake: for the biggest there is any for, and the next smaller.
static func _lake_spots(g: Ground) -> Array:
	var out: Array = []
	for half: Vector2 in LAKE:
		var tiles := _lake_tiles(g, Vector2i.ZERO, half)
		var spots: Array = []
		var r := Vector2i(half.ceil())
		for y in range(g.box.position.y + r.y + 1, g.box.end.y - r.y - 1, 2):
			for x in range(g.box.position.x + r.x + 1, g.box.end.x - r.x - 1, 2):
				if _lake_fits(g, tiles, Vector2i(x, y)):
					spots.append(Vector2i(x, y))
		if not spots.is_empty():
			out.append([half, spots])
			if out.size() == 2:
				break
	return out


static func _lake_tiles(g: Ground, mid: Vector2i, half: Vector2) -> Array:
	var r := Vector2i(half.ceil())
	return _tiles_of(Rect2i(-r, r * 2 + Vector2i.ONE)).filter(func(t): return _in_room(t, Vector2i.ZERO, half, g.salt)).map(func(t): return t + mid)


## Plain rock, but for a little ore, which is left standing in it.
static func _lake_fits(g: Ground, tiles: Array, mid: Vector2i) -> bool:
	var veins := 0
	var from := mid - g.box.position
	for t: Vector2i in tiles:
		var i := (t.y + from.y) * g.box.size.x + t.x + from.x
		if g.near[i] != 0:
			return false
		if g.free[i] == 0:
			veins += 1
			if g.ore[i] == 0 or veins > VEINS:
				return false
	return true


static func _put_lake(g: Ground, rng: RandomNumberGenerator, half: Vector2, spots: Array) -> bool:
	var shape := _lake_tiles(g, Vector2i.ZERO, half)
	for n in 12:
		var mid: Vector2i = spots[rng.randi() % spots.size()]
		if not _lake_fits(g, shape, mid):
			continue
		g.add("lake", _in_one(shape.map(func(t): return t + mid).filter(func(t): return g.free[g.at(t)] == 1)))
		if _join(g, "lake", NEVER, "to_lake"):
			return true
		_take_back(g, "lake")
	return false


## The biggest piece of these tiles that hangs together (a vein can cut a corner of the lake off: it stays rock).
static func _in_one(tiles: Array) -> Array:
	var left := {}
	for t: Vector2i in tiles:
		left[t] = true
	var best: Array = []
	while left.size() > best.size():
		var piece: Array = [left.keys()[0]]
		left.erase(piece[0])
		var k := 0
		while k < piece.size():
			for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
				if left.erase(piece[k] + d):
					piece.append(piece[k] + d)
			k += 1
		if piece.size() > best.size():
			best = piece
	return best


static func _take_back(g: Ground, name: String) -> void:
	var p: Part = g.parts[name]
	for i in g.near.size():
		g.near[i] &= ~p.bit
		g.part[i] &= ~p.bit
	if p.bit == 1 << (g.bits - 1):
		g.bits -= 1                     # (there are 31 of them: a lake that is tried and tried again used them all up)
	g.parts.erase(name)
	g.joins.erase(name)


# --- The tunnels -------------------------------------------------------------------------------------------------

## Cuts a winding tunnel two tiles wide, here and there three, from part `a` to whatever is nearest but for `shun`, and
## near nothing of that. (`shun` holds the ways into `a` too: only their far ends are kept clear of.)
static func _join(g: Ground, a: String, shun: Array, name: String) -> bool:
	var no := 0
	for k: String in shun:
		no |= g.parts[k].bit if g.parts.has(k) else 0
	var line := _way(g, g.parts[a], no)
	if line.is_empty():
		return false
	var tiles := {}
	for k in line.size():
		var bulge := line.size() > 6 and Snow._h(k / 4, 7, g.salt + line.size()) < 0.3
		for t: Vector2i in _tiles_of(Rect2i(line[k], Vector2i(3, 3) if bulge else Vector2i(2, 2))):
			var i := g.at(t)
			if g.part[i] == 0 and g.free[i] == 1 and (g.near[i] & no) == 0:
				tiles[t] = true
	if tiles.is_empty():
		return false
	var there := g.part[g.at(line[-1])]
	g.add(name, tiles.keys())
	g.joins[a][name] = true
	for k: String in g.parts:
		if (g.parts[k].bit & there) != 0:
			g.joins[k][name] = true
			g.joins[a][k] = true
	return true


## The cheapest way for a two by two block from `a` to any other part but `no` (bits), over rock that may be cut, every
## tile with a price of its own so that it winds: [the block's top left tiles], or [].
static func _way(g: Ground, a: Part, no: int) -> Array:
	var w := g.box.size.x
	var n := g.free.size()
	if not (a.tiles as Dictionary).keys().any(func(t): return g.reach[g.at(t)] == 1):
		return []
	var price := PackedInt32Array()
	price.resize(n)
	var shut: int = no | g.parts["arch"].bit
	for i in g.cells:
		if g.part[i] != 0:
			price[i] = 1 if (g.part[i] & shut) == 0 else 0
		elif g.free[i] == 1 and (g.near[i] & no) == 0:
			price[i] = g.price[i] + (HUG if g.near[i] != 0 else 0)
	var cost := PackedInt32Array()
	cost.resize(n)
	cost.fill(1 << 28)
	var back := PackedInt32Array()
	back.resize(n)
	var queue: Array = []
	queue.resize(900)
	var begin := PackedInt32Array()
	for t: Vector2i in a.tiles:
		var i := g.at(t)
		cost[i] = 0
		back[i] = -1
		begin.append(i)
	queue[0] = begin
	var theirs := ~(a.bit | shut)
	for c in queue.size():
		for i: int in (queue[c] if queue[c] != null else PackedInt32Array()):
			if cost[i] != c:
				continue
			if (g.part[i] & theirs) != 0 and (g.part[i + w + 1] & theirs) != 0:
				return _back_from(g, back, i)
			for d: int in [-w, -1, 1, w]:
				var j := i + d
				if j < 0 or j + w + 1 >= n or price[j] == 0 or price[j + 1] == 0 or price[j + w] == 0 or price[j + w + 1] == 0:
					continue
				var to := c + price[j]
				if to < cost[j] and to < queue.size():
					cost[j] = to
					back[j] = i
					_queue_up(queue, to, j)
	return []


static func _queue_up(queue: Array, at: int, tile: int) -> void:
	if queue[at] == null:
		queue[at] = PackedInt32Array()
	queue[at].append(tile)


static func _back_from(g: Ground, back: PackedInt32Array, i: int) -> Array:
	var out: Array = []
	while i >= 0:
		out.append(g.box.position + Vector2i(i % g.box.size.x, i / g.box.size.x))
		i = back[i]
	out.reverse()
	return out


# --- What it comes to --------------------------------------------------------------------------------------------

static func _plan_of(g: Ground) -> Dictionary:
	var out := {"tiles": [], "places": {}, "ways": {}, "steps": _walk(g)}
	var cut := {}
	for name: String in g.parts:
		if name in OLD:
			continue
		if name == "lake":
			for t: Vector2i in _pillars(g):
				g.parts["lake"].tiles.erase(t)
		out["places" if name.begins_with("big") or name.begins_with("small") or name == "lake" else "ways"][name] = g.parts[name].tiles.keys()
		for t in g.parts[name].tiles:
			cut[t] = true
	out["tiles"] = cut.keys()
	out["tiles"].sort()
	_name(g, out)
	return out


## The rock left standing in the lake: [tiles]. Two or three tiles wide and two deep, well apart, with ice to go round each.
static func _pillars(g: Ground) -> Array:
	var tiles: Dictionary = g.parts["lake"].tiles
	var out: Array = []
	var mids: Array = []
	var spots := tiles.keys()
	spots.sort_custom(func(a, b): return Snow._h(a.x, a.y, g.salt + 9) < Snow._h(b.x, b.y, g.salt + 9))
	for t: Vector2i in spots:
		var wide := 2 + int(Snow._h(t.x, t.y, g.salt + 10) * 1.99)
		var mid := Vector2(t) + Vector2(wide, 2) * 0.5
		if mids.size() >= PILLARS or mids.any(func(m): return m.distance_to(mid) < APART):
			continue
		if _tiles_of(Rect2i(t - Vector2i(3, 3), Vector2i(wide + 6, 8))).all(func(n): return tiles.has(n)):
			mids.append(mid)
			out.append_array(_tiles_of(Rect2i(t, Vector2i(wide, 2))))
	return out


## What each place is, by how far in it lies: the farthest the leader's lair, the nest one that the way there does not
## need, then the larder and the pool; of the dead ends the nearest is the scratched wall, then the store, then the
## grotto. (With too few of them the rest is den.gd's to put elsewhere.)
static func _name(g: Ground, out: Dictionary) -> void:
	var steps: Dictionary = out["steps"]
	var big: Array = []
	var small: Array = []
	for k: String in out["places"]:
		if k != "lake":
			(big if k.begins_with("big") else small).append(k)
	for l: Array in [big, small]:
		l.sort_custom(func(a, b): return int(steps[a]) < int(steps[b]) or (steps[a] == steps[b] and a < b))
	var names := {"lake": "pool"} if out["places"].has("lake") else {}
	if not big.is_empty():
		names[big.pop_back()] = "lair"
	var near := _too_near(g, names.find_key("lair")) if names.find_key("lair") != null else []
	var lake := names.has("lake")
	if big.size() > (1 if lake else 2):
		var nest: String = big[-1]
		for k: String in ([big[1], big[0]] if lake else [big[1], big[2], big[0]]):
			if _walk(g, k).has(names.find_key("lair")):
				nest = k
				break
		names[nest] = "nest"
		big.erase(nest)
	if big.size() == 2 and near.has(big[0]) and not near.has(big[1]):
		big.reverse()                    # (she strikes in the larder: rather the one that is not on her doorstep)
	for n in big.size():
		names[big[n]] = ["larder", "pool"][n]
	for n in small.size():
		names[small[n]] = ["wall", "store", "grotto"][n]
	var places := {}
	for k: String in names:
		places[names[k]] = out["places"][k]
		steps[names[k]] = steps[k]
	out["places"] = places


static func _tiles_of(r: Rect2i) -> Array:
	var out: Array = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out
