extends RefCounted
## Lays one Hollowoak Forest from its seed: `make(seed)` gives a ForestMap. The plan (forest_plan.gd) says where the places,
## the glades and the ways are, forest_fill.gd what they hold; this makes the tiles: which ground is which, where the trees,
## the rock and the water close in, what each place's ground is like, and where every spot lies.
##
## Only the map and plain values, so it may run on the thread that lays a land. Nothing of the Highlands' own generator is
## used or changed: the forest is a land of its own until it is joined on (design/hollowoak-build-1/JOINING.md).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const Fill := preload("res://scripts/forest/forest_fill.gd")
const Places := preload("res://scripts/forest/forest_places.gd")
const Signs := preload("res://scripts/forest/forest_signs.gd")
const Roots := preload("res://scripts/forest/forest_roots.gd")
const Sites := preload("res://scripts/forest/forest_sites.gd")
const Trees := preload("res://scripts/forest/forest_trees.gd")
const Ores := preload("res://scripts/forest/forest_ores.gd")
const Plants := preload("res://scripts/forest/forest_plants.gd")
const Little := preload("res://scripts/forest/forest_little.gd")
const Breath := preload("res://scripts/breath.gd")
const W := Plan.W
const H := Plan.H
const DOWN := ForestMap.ROW      # what a step one row down adds to a tile's number

const WAY := [1.6, 1.8, 1.55, 2.0, 1.7, 2.4, 2.6]      # half the width of a way through each ground (ForestMap.GROUNDS), tiles
const ROUGH := [2.0, 1.8, 1.7, 2.2, 2.2, 3.0, 2.8]     # how ragged the trees stand beside it
const CORE := 1.45                                      # this near a way's middle it is always open: three tiles wide or near it, so that it is seen to be a way with the bushes hanging over its sides
const SWAY := 7.0                                       # tiles a way out into the Highlands swings to either side at most
const WORN := [0.5, 1.3]                                # half the width of the trodden earth down a way in a world, at its narrowest and its widest
const FAR := 24                                         # tiles' walk: nowhere is farther than this from something

var map: ForestMap
var plan: Plan
var fill: Fill
var roots: Roots
var sites: Sites
var dice: RandomNumberGenerator
var open := PackedFloat32Array()      # W x H: how far inside a way or a glade a tile is (over 0: open)
var corner := Vector2i.ZERO            # the tile its top left corner lies on
var ins = null                         # in a world: which of its three ways in go on into the Highlands (null: a forest of its own, the lab's)
var _noise := {}


static func make(seed_value: int, at := ForestMap.AREA.position, stop: Array = [], ways = null, side := 0) -> ForestMap:
	return new().lay(seed_value, at, stop, ways, side)


## `at`: the tile its top left corner lies on. `ways`: `ins`. `stop`: an empty list; whoever no longer wants the land puts something in it (from
## another thread, too), and it is given up at the next step: then there is no map. (No step takes long.) `side`: forest_plan.gd's.
func lay(seed_value: int, at := ForestMap.AREA.position, stop: Array = [], ways = null, side := 0) -> ForestMap:
	corner = at
	ins = ways
	map = ForestMap.new(true, corner)
	map.seed_value = seed_value
	map.joined = ins != null
	plan = Plan.new(seed_value, Plan.LAB if ins == null else (Plan.BELOW if map.below else Plan.ABOVE), side)
	fill = Fill.new(plan)
	dice = plan.dice
	sites = Sites.new(self)
	roots = Roots.new(self)
	map.scorched = plan.scorched
	map.scrap = Rect2i(plan.scrap.position + corner, plan.scrap.size) if plan.scrap.has_area() else Rect2i()
	map.oak_keep = Rect2i(plan.keep.position + corner, plan.keep.size)
	for step: Callable in [_lay_grounds, _open_up, roots.open, _close_in, roots.pinch, _tidy, _break_up, Places.lay.bind(self), _wear_ways, _way_in, _shut_pockets,
			roots.shut, Ores.lay.bind(self), _tell, _no_long_walks, roots.tell, sites.tell, Trees.lay.bind(self), Plants.lay.bind(self), _fill_spots, map.index]:
		if not stop.is_empty():
			return null
		step.call()
		Breath.take()
	sites.gen = null           # (they and this hold each other: let go, or none of it is ever freed)
	roots.gen = null
	return map


## In a world nothing waits for its turn with a peg: every bare spot holds some small thing.
func _fill_spots() -> void:
	if map.joined:
		Little.lay(self)


func _way_in() -> void:
	var in1: Vector2 = plan.nodes[plan.node_of("in1")]["at"]
	map.spawn = in1 + Vector2(corner) + Vector2(0.5, 0.5)


## A number between -1 and 1 for a tile, smooth over about `size` tiles; `salt` for each use its own.
func noise(x: float, y: float, size: float, salt: int) -> float:
	var n: FastNoiseLite = _noise.get(salt)
	if n == null:
		n = FastNoiseLite.new()
		n.seed = map.seed_value * 31 + salt
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.0 / size
		n.fractal_octaves = 2
		_noise[salt] = n
	return clampf(n.get_noise_2d(x, y) * 1.7, -1.0, 1.0)


# ---------------------------------------------------------------------------------------------- the six grounds

## The middles each ground grows from: [ground, where, how much farther than it is a tile counts from it].
func _middles() -> Array:
	var at := {}
	for id: String in plan.spots:
		at[id] = plan.spots[id]["at"]
	var side := -1.0 if plan.mirrored else 1.0                       # (toward the hills)
	var rim := 24.0 if plan.mirrored else W - 25.0                   # (the hills' edge of the map)
	var out: Array = [[ForestMap.OLD_WOODS, at["oak"], -10.0], [ForestMap.OLD_WOODS, at["oak"] + Vector2(-34, 12), 2.0],
		[ForestMap.OLD_WOODS, at["oak"] + Vector2(36, 6), 2.0], [ForestMap.OLD_WOODS, at["oak"] + Vector2(0, -40), 0.0],
		[ForestMap.BOG, at["shrine"], -14.0], [ForestMap.BOG, at["shrine"] + Vector2(-8, 26), 2.0], [ForestMap.BOG, at["shrine"] + Vector2(18, -16), 2.0],
		[ForestMap.THORNS, at["grove"], -22.0], [ForestMap.THORNS, at["grove"] + Vector2(38, -28), 6.0], [ForestMap.THORNS, at["grove"] + Vector2(-38, -28), 6.0],
		[ForestMap.FERNS, at["camp"], -14.0], [ForestMap.FERNS, at["camp"] + Vector2(-8, -40), 2.0], [ForestMap.FERNS, at["camp"] + Vector2(24, 32), 4.0],
		[ForestMap.HILLS, at["bear"], -14.0], [ForestMap.HILLS, at["bear"] + Vector2(2, -52), 6.0],
		[ForestMap.EDGE, Vector2(14, 296), 0.0], [ForestMap.EDGE, Vector2(W - 15, 296), 0.0]]
	# Short hills spread toward the middle; long ones run down along the edge.
	out.append([ForestMap.HILLS, at["bear"] + Vector2(-34 * side * (1.0 - plan.hills_down), 22), 0.0])
	out.append([ForestMap.HILLS, Vector2(rim, at["bear"].y + 46), 0.0])
	if plan.hills_down > 0.35:
		out.append([ForestMap.HILLS, Vector2(rim, lerpf(at["bear"].y + 50, 262.0, plan.hills_down)), 2.0])
	for id in ["woodcutter", "herbalist", "cart", "ruin"]:
		out.append([ForestMap.EDGE, at[id] + Vector2(0, -8 if map.below else 8), -8.0 if id == "ruin" else 0.0])
	for m in out:
		m[2] -= plan.grown.get(m[0], 0.0)
	return out


func _lay_grounds() -> void:
	var mids := _middles()
	var own := PackedByteArray()
	own.resize(W * H)
	var wander := 20.0 if ins != null else 0.0                       # (in a world the woods reach down into the Highlands here and there, and those up into them)
	for y in H:
		Breath.take()
		for x in W:
			if plan.inward(y) < Plan.STRIP - 1 - noise(x, y, 17.0, 1) * 5.0 - (noise(x, y * 0.5, 44.0, 31) - 0.35) * wander:
				own[y * W + x] = ForestMap.MOOR
				continue
			var at := Vector2(x + noise(x, y, 40.0, 2) * 17.0 + noise(x, y, 7.0, 4) * 3.0, y + noise(x, y, 40.0, 3) * 17.0 + noise(x, y, 7.0, 5) * 3.0)
			var best := INF
			for m in mids:
				var d: float = at.distance_to(m[1]) + m[2]
				if d < best:
					best = d
					own[y * W + x] = m[0]
	_one_piece(own)
	for y in H:
		Breath.take()
		for x in W:
			var i := ForestMap.key(x + corner.x, y + corner.y)
			map.grounds[i] = own[y * W + x]
			map.burn[i] = _scorch(x, y)
	for y in range(0 if map.below else H - Plan.STRIP - 8, Plan.STRIP + 8 if map.below else H):
		for x in range(-3, W + 3):
			if x < 0 or x >= W:
				map.grounds[ForestMap.key(x + corner.x, y + corner.y)] = ForestMap.MOOR


## Every ground in one piece (Darren: "they can stretch but they are one piece"): a scrap of one cut off from the rest of
## it goes to whatever lies beside it.
func _one_piece(own: PackedByteArray) -> void:
	var seen := PackedByteArray()
	seen.resize(W * H)
	var parts: Array = []
	for i in W * H:
		if seen[i] == 0:
			parts.append([own[i], _part(own, seen, i)])
	var most := {}
	for p in parts:
		if p[0] >= 0 and (not most.has(p[0]) or p[1].size() > most[p[0]][1].size()):
			most[p[0]] = p
	for p in parts:
		if p[0] < 0 or most[p[0]] == p:
			continue
		var to: int = p[0]
		for i in p[1]:
			for j in _round(i):
				if own[j] != p[0]:
					to = own[j]
		for i in p[1]:
			own[i] = to


## Every tile of the same ground that hangs together with this one.
func _part(own: PackedByteArray, seen: PackedByteArray, i: int) -> Array:
	var line := [i]
	seen[i] = 1
	var n := 0
	while n < line.size():
		var at: int = line[n]
		n += 1
		for j in _round(at):
			if seen[j] == 0 and own[j] == own[at]:
				seen[j] = 1
				line.append(j)
	return line


func _round(i: int) -> Array:
	var out: Array = []
	if i % W > 0:
		out.append(i - 1)
	if i % W < W - 1:
		out.append(i + 1)
	if i >= W:
		out.append(i - W)
	if i < W * (H - 1):
		out.append(i + W)
	return out


## How scorched a tile is: most along the side that looks to the Ashen Fields, fading over about thirty tiles.
func _scorch(x: int, y: int) -> int:
	var off: float = {"left": x, "right": W - 1 - x, "top": H - 1 - plan.inward(y)}[plan.scorched]
	var fade := smoothstep(H - Plan.STRIP - 6.0, H - Plan.STRIP - 60.0, H - 1.0 - plan.inward(y))
	return int(clampf((30.0 + noise(x, y, 19.0, 6) * 13.0 - off) / 20.0, 0.0, 1.0) * 255.0 * fade)


# -------------------------------------------------------------------------------------------- the ways and the glades

func _open_up() -> void:
	open.resize(W * H)
	open.fill(-9.0)
	for e: Vector2i in plan.links:
		var l: Dictionary = plan.links[e]
		Breath.take()
		for at: Vector2 in l["line"]:
			var g := map.ground(int(at.x) + corner.x, int(at.y) + corner.y)
			stamp(at, WAY[g] + (0.35 if l["main"] else 0.0), CORE)
	for i in plan.nodes.size():
		var old: bool = fill.holds[i] == "ancient"                  # (its roots leave room to go round them)
		stamp(plan.nodes[i]["at"], width_of(i), 5.2 if old else sites.core(i))
	for line in _out():
		for at: Vector2 in line:
			stamp(at, WAY[ForestMap.MOOR], CORE + 0.5)


## The ways that go on out of it, from the glade at the way in to the near side's last row: each bends to one side and the other, and
## is back where it began in the last row, where the Highlands' own way meets it (forest_ways.gd).
func _out() -> Array:
	var out: Array = []
	for i: int in ins if ins != null else []:
		var from: Vector2 = plan.nodes[plan.node_of("in%d" % i)]["at"]
		var line: Array = []
		var long := int(plan.inward(from.y)) + 1
		for k in range(0, long * 4):
			var gone := k * 0.25
			var free := minf(1.0, minf(gone, long - 1 - gone) / 5.0)
			var y := from.y + (-gone if map.below else gone)
			line.append(Vector2(from.x + noise(i * 40.0, y, 11.0, 12) * SWAY * maxf(free, 0.0), y))
		out.append(line)
	return out


## Half the width glade `n` is opened to, tiles: an ancient tree and the bigger small sites take more room.
func width_of(n: int) -> float:
	return maxf(plan.nodes[n]["r"], 6.0 if fill.holds[n] == "ancient" else sites.room(n))


## Opens a round patch: over 0 inside `r` tiles, a sure 9 inside `core`.
func stamp(at: Vector2, r: float, core := 0.0, squash := 1.0) -> void:
	for y in range(maxi(floori(at.y - r - 3), 0 if map.below else 3), mini(ceili(at.y + r + 3), H - 4 if map.below else H - 1) + 1):
		for x in range(maxi(floori(at.x - r - 3), 3), mini(ceili(at.x + r + 3), W - 4) + 1):
			var d := Vector2(x - at.x, (y - at.y) * squash).length()
			var v := 9.0 if d <= core else r - d
			if v > open[y * W + x]:
				open[y * W + x] = v


## What stands on every tile that is not open: trees, and by their ground rock, water or brambles.
func _close_in() -> void:
	for y in H:
		Breath.take()
		for x in W:
			var i := ForestMap.key(x + corner.x, y + corner.y)
			var g := map.grounds[i]
			var v := open[y * W + x]
			map.thick[i] = ForestMap.CLEAR
			map.kinds[i] = _soil(g, x, y)
			if v + noise(x, y, 5.0, 7) * ROUGH[g] > 0.0 and v > -3.0:
				continue
			_shut(i, g, x, y, v)


## No wood stands a single tile wide or deep: a bush is broader than that, and would hang out over the ground round it. And no
## nick in a wood's edge is only one tile wide: it would look like a way in.
func _tidy() -> void:
	for again in 3:
		var clear: Array = []
		var shut: Array = []
		for y in range(3, H - 3):
			Breath.take()
			for x in range(4, W - 4):
				var i := ForestMap.key(x + corner.x, y + corner.y)
				var is_open := map.thick[i] == ForestMap.CLEAR and not ForestMap.rocky(map.kinds[i]) and map.kinds[i] != ForestMap.WATER
				if (map.thick[i] != ForestMap.CLEAR or is_open and open[y * W + x] < 9.0) and not _in_block(x, y, is_open):
					(shut if is_open else clear).append(Vector2i(x, y))
		for t: Vector2i in clear:
			map.thick[ForestMap.key(t.x + corner.x, t.y + corner.y)] = ForestMap.CLEAR
		for t: Vector2i in shut:
			var i := ForestMap.key(t.x + corner.x, t.y + corner.y)
			_shut(i, map.grounds[i], t.x, t.y, -0.5)
		if clear.is_empty() and shut.is_empty():
			break
	_drown_scraps()


## Where the forest's first ground is moor, in a world, no edge of rock runs straight for long and no bay has square corners,
## as along the Highlands' own ways: a corner is filled where there is room, and a straight edge gets a nick two or three tiles long.
func _break_up() -> void:
	if ins == null:
		return
	var own := RandomNumberGenerator.new()                       # (dice of its own: the rest of the forest stays as it is)
	own.seed = map.seed_value * 17 + 5
	var fill_: Array = []
	for y in range(3, H - 3):
		Breath.take()
		for x in range(4, W - 4):
			if open[y * W + x] < 2.0 and _bare(x, y) and _square_corner(x, y):
				fill_.append(Vector2i(x, y))
	for t: Vector2i in fill_:
		_shut(ForestMap.key(t.x + corner.x, t.y + corner.y), ForestMap.MOOR, t.x, t.y, -0.5)
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_nick(d, own)


## Is this the open tile in a square corner of rock, with room beside it both ways?
func _square_corner(x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if not _wall(x - d.x, y) or not _wall(x, y - d.y) or not _bare(x + d.x, y + d.y):
			continue
		if range(1, 4).all(func(k): return _bare(x + d.x * k, y)) and range(1, 3).all(func(k): return _bare(x, y + d.y * k)):
			return true
	return false


## Nicks in the edges that look the way `d` out of the open.
func _nick(d: Vector2i, own: RandomNumberGenerator) -> void:
	var down := absi(d.x) > 0
	for a in range(4, (W if down else H) - 4):
		var run := 0
		var long := own.randi_range(3, 5)
		for b in range(4, (H if down else W) - 4):
			var t := Vector2i(a, b) if down else Vector2i(b, a)
			var edge := _bare(t.x, t.y) and range(1, 4).all(func(k): return _wall(t.x + d.x * k, t.y + d.y * k))
			run = run + 1 if edge else 0
			if run >= long:
				for k in own.randi_range(2, 3):
					var it := t + d - (Vector2i(0, k) if down else Vector2i(k, 0))
					var i := ForestMap.key(it.x + corner.x, it.y + corner.y)
					map.kinds[i] = _soil(ForestMap.MOOR, it.x, it.y)
					map.grounds[i] = ForestMap.MOOR
				run = 0
				long = own.randi_range(3, 5)


func _bare(x: int, y: int) -> bool:
	return map.grounds[ForestMap.key(x + corner.x, y + corner.y)] == ForestMap.MOOR and map.walkable(x + corner.x, y + corner.y)


func _wall(x: int, y: int) -> bool:
	return map.kinds[ForestMap.key(x + corner.x, y + corner.y)] == ForestMap.ROCK


## A scrap of wood at the bog's edge, too narrow for a bush to stand on, is water too.
func _drown_scraps() -> void:
	var under: Array = []
	for y in range(3, H - 3):
		Breath.take()
		for x in range(4, W - 4):
			var i := ForestMap.key(x + corner.x, y + corner.y)
			if map.thick[i] == ForestMap.CLEAR or not (map.kinds[i - 1] == ForestMap.WATER or map.kinds[i + 1] == ForestMap.WATER or map.kinds[i - DOWN] == ForestMap.WATER or map.kinds[i + DOWN] == ForestMap.WATER):
				continue
			if not [0, -1, -DOWN, -DOWN - 1].any(func(o): return [0, 1, DOWN, DOWN + 1].all(func(d): return map.thick[i + o + d] != ForestMap.CLEAR)):
				under.append(i)
	for i: int in under:
		map.thick[i] = ForestMap.CLEAR
		map.kinds[i] = ForestMap.WATER


## Is this tile one of four in a square that are all open, or all shut, as it is?
func _in_block(x: int, y: int, is_open: bool) -> bool:
	for off: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		var all := true
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			all = all and map.walkable(x + off.x + d.x + corner.x, y + off.y + d.y + corner.y) == is_open
		if all:
			return true
	return false


func _soil(g: int, x: int, y: int) -> int:
	var n := noise(x, y, 11.0, 8)
	match g:
		ForestMap.MOOR:
			return ForestMap.HEATH if n > 0.35 else ForestMap.GRASS
		ForestMap.FERNS:
			return ForestMap.SCRUB if n > -0.1 else ForestMap.GRASS
		ForestMap.HILLS:
			return ForestMap.SCREE if n > 0.45 else ForestMap.GRASS
	return ForestMap.SCRUB if n > 0.5 else ForestMap.GRASS


func _shut(i: int, g: int, x: int, y: int, v: float) -> void:
	var what := _with(i, g, x, y, v)
	if what == ForestMap.WALL:
		map.kinds[i] = ForestMap.ROCK
	elif what == ForestMap.CLEAR:
		map.kinds[i] = ForestMap.WATER
	else:
		map.thick[i] = what


## What shuts a tile there: a kind of wood, or rock (WALL) or water (CLEAR).
func _with(i: int, g: int, x: int, y: int, v: float) -> int:
	var n := noise(x, y, 13.0, 9)
	if g == ForestMap.MOOR or (g == ForestMap.HILLS and n > -0.35):
		return ForestMap.WALL
	if g == ForestMap.BOG and n > -0.3 and v < -0.6:
		return ForestMap.CLEAR
	if map.burn[i] > 120:
		return ForestMap.BURNT
	return ForestMap.BRAMBLES if g == ForestMap.THORNS and n > -0.25 else ForestMap.TREES


func closes(x: int, y: int) -> int:
	var i := ForestMap.key(x + corner.x, y + corner.y)
	return _with(i, map.grounds[i], x, y, -3.0)


## A tile that wood stands on whatever `_close_in` made of it.
func close(x: int, y: int) -> void:
	var i := ForestMap.key(x + corner.x, y + corner.y)
	if closes(x, y) in [ForestMap.TREES, ForestMap.BRAMBLES, ForestMap.BURNT]:
		open[y * W + x] = -1.0
		_shut(i, map.grounds[i], x, y, -3.0)


func stand_piece(piece: String, foot: Vector2, flip := false) -> void:
	Places.stand(self, piece, foot, flip)


## The main ways are trodden bare down the middle, a mere track here and there.
func _wear_ways() -> void:
	for line in plan.links.values().filter(func(l): return l["main"]).map(func(l): return l["line"]) + _out():
		Breath.take()
		if ins != null:
			_wear(line)
			continue
		for at: Vector2 in line:
			var thin := noise(at.x, at.y, 9.0, 10) < -0.55
			for off in [Vector2(0, 0)] if thin else [Vector2(0, 0), Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
				var t := Vector2i((at + off).round()) + corner
				if map.walkable(t.x, t.y):
					map.set_kind(t.x, t.y, ForestMap.PATH)


## In a world the trodden earth grows wider and narrower over several tiles, never at once, and is narrower toward the
## Highlands, as their own ways are.
func _wear(line: Array) -> void:
	var moor := 0.0
	for k in line.size():
		var at: Vector2 = line[k]
		var there := 1.0 if map.ground(int(at.x) + corner.x, int(at.y) + corner.y) == ForestMap.MOOR else 0.0
		var step: float = at.distance_to(line[k - 1]) if k > 0 else 0.0
		moor = there if k == 0 else move_toward(moor, there, step / 8.0)
		var least := lerpf(-0.55, 0.3, moor)
		var r := lerpf(WORN[0], WORN[1], smoothstep(least - 0.5, least + 0.5, noise(at.x, at.y, 13.0, 10)))
		var on := Vector2(line[mini(k + 3, line.size() - 1)] - line[maxi(k - 3, 0)]).normalized()
		var mid := at + on.orthogonal() * noise(at.x, at.y, 9.0, 13) * 0.6
		for off: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var t := Vector2i(at.round()) + off
			if (off == Vector2i.ZERO or Vector2(t).distance_to(mid) < r) and map.walkable(t.x + corner.x, t.y + corner.y):
				map.set_kind(t.x + corner.x, t.y + corner.y, ForestMap.PATH)


## Open tiles nobody can get to are closed again, but for the places that are meant to be shut.
func _shut_pockets() -> void:
	var seen := map.reach(Vector2i(map.spawn.floor()))
	for y in H:
		Breath.take()
		for x in W:
			var t := Vector2i(x, y) + corner
			if map.walkable(t.x, t.y) and seen[y * W + x] == 0 and not Places.meant_shut(self, Vector2(x, y)):
				_shut(ForestMap.key(t.x, t.y), map.ground(t.x, t.y), x, y, -2.0)


# ---------------------------------------------------------------------------------------------- what the map is told

func _spot(kind: String, at: Vector2, where: String, what := "") -> void:
	map.spots.append({"kind": kind, "at": Vector2i(at.round()) + corner, "where": where, "what": what})


## Everything on the land, for whoever draws, marks or measures it.
func _tell() -> void:
	for id: String in Plan.PLACES:
		var s: Dictionary = plan.spots[id]
		map.places.append({"id": id, "name": s["name"], "at": Vector2i(s["at"]) + corner, "door": Vector2i(s["door"]) + corner, "half": s["half"],
			"shut": id in ["grove", "family"]})
	var hollow := ["spark", "chest", "chest", "spark"]
	for i in plan.nodes.size():
		var n: Dictionary = plan.nodes[i]
		map.glades.append({"at": Vector2i(n["at"]) + corner, "r": n["r"], "place": n["place"], "entry": n["entry"], "holds": fill.holds[i], "ways": n.get("links", [])})
		if n["entry"] >= 0:
			map.entries.append({"at": Vector2i(n["at"]) + corner, "name": "A way in"})
			if ins != null and not n["entry"] in ins:              # (nobody comes in here: it is a glade at a way's end, with something in it)
				_spot("chest" if fill._beside(i, "gather") else "gather", n["at"], "glade")
		elif n["place"] == "" and fill.holds[i] != "stone":
			var inside: String = hollow.pop_back() if fill.holds[i] == "ancient" and not hollow.is_empty() else ""
			_spot(fill.holds[i], n["at"], "glade", inside if fill.holds[i] != "site" else sites.kinds[i])
			if fill.holds[i] == "ancient":
				Places.old_tree(self, n["at"])
	for e: Vector2i in plan.links:
		var l: Dictionary = plan.links[e]
		var line := Array(l["line"]).map(func(p): return Vector2i(p.round()) + corner)
		map.ways.append({"a": e.x, "b": e.y, "line": line, "main": l["main"], "holds": fill.on_way.get(e, "")})
		if fill.on_way.has(e):
			_spot(fill.on_way[e], l["line"][l["line"].size() / 2], "way")
	Places.spots(self)
	Signs.set_up(self)
	_shade()


## Wherever somebody would walk too long and meet nothing, the way there gets something: of another kind than what lies at
## either end of it.
func _no_long_walks() -> void:
	for i in 24:
		var far := map.steps(Places.something(map))
		var worst := 0
		for j in far.size():
			if far[j] > far[worst]:
				worst = j
		if far[worst] <= FAR:
			return
		var at := Vector2(worst % W, worst / W)
		var best := {}
		var near := INF
		for w in map.ways:
			var mid := Vector2(w["line"][w["line"].size() / 2] - corner)
			for p: Vector2i in w["line"]:
				if w["holds"] == "" and Vector2(p - corner).distance_to(at) + mid.distance_to(at) * 0.2 < near:
					near = Vector2(p - corner).distance_to(at) + mid.distance_to(at) * 0.2
					best = w
		var ends := [Fill.CLASS.get(map.glades[best["a"]]["holds"], ""), Fill.CLASS.get(map.glades[best["b"]]["holds"], "")] if not best.is_empty() else []
		var kinds := ["gather", "find", "fight", "site"].filter(func(k): return not k in ends)
		var what: String = kinds[dice.randi() % kinds.size()]
		if what == "site":                                        # (a small site takes a glade)
			what = kinds.filter(func(k): return k != "site")[0]
		if best.is_empty() or near > 9.0:
			_spot(what, _roomy_by(at), "nook")
			continue
		best["holds"] = what
		var line: Array = best["line"]
		_spot(best["holds"], Vector2(line[line.size() / 2] - corner), "way")


## The nearest tile on foot with open ground all round it, and off any roots, so that a find is not in a corner.
func _roomy_by(at: Vector2) -> Vector2:
	var line := [Vector2i(at) + corner]
	var n := 0
	while n < line.size() and n < 160:                 # (the steps somebody would take from here, nearest first)
		var t: Vector2i = line[n]
		n += 1
		if range(9).all(func(k): return map.walkable(t.x + k % 3 - 1, t.y + k / 3 - 1)) and map.roots.all(func(r): return Vector2(r["at"] - t).length() > 3.5):
			return Vector2(t - corner)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
			if map.walkable(t.x + d.x, t.y + d.y) and not line.has(t + d):
				line.append(t + d)
	return at


## Deep shade under the closest trees: in the old woods most, in the ferns and the thorns now and then.
func _shade() -> void:
	for n in plan.nodes:
		var g := map.ground(int(n["at"].x) + corner.x, int(n["at"].y) + corner.y)
		var odds: float = {ForestMap.OLD_WOODS: 0.5, ForestMap.FERNS: 0.2, ForestMap.THORNS: 0.3}.get(g, 0.0)
		if n["place"] == "" and dice.randf() < odds:
			map.shades.append({"at": n["at"] + Vector2(corner), "r": dice.randf_range(9.0, 14.0)})
