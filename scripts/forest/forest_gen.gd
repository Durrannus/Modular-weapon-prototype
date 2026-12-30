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
const W := Plan.W
const H := Plan.H
const O := ForestMap.AREA.position
const SIZE := ForestMap.SIZE

const WAY := [1.6, 1.8, 1.55, 2.0, 1.7, 2.4, 2.6]      # half the width of a way through each ground (ForestMap.GROUNDS), tiles
const ROUGH := [2.0, 1.8, 1.7, 2.2, 2.2, 3.0, 2.8]     # how ragged the trees stand beside it
const CORE := 1.45                                      # this near a way's middle it is always open: three tiles wide or near it, so that it is seen to be a way with the bushes hanging over its sides
const FAR := 24                                         # tiles' walk: nowhere is farther than this from something
const SPARK_POCKETS := 3                                # Forge Sparks shut in the hills' rock; two more are inside old trees

var map: ForestMap
var plan: Plan
var fill: Fill
var roots: Roots
var sites: Sites
var dice: RandomNumberGenerator
var open := PackedFloat32Array()      # W x H: how far inside a way or a glade a tile is (over 0: open)
var _noise := {}


static func make(seed_value: int) -> ForestMap:
	return new().lay(seed_value)


func lay(seed_value: int) -> ForestMap:
	map = ForestMap.new()
	map.seed_value = seed_value
	plan = Plan.new(seed_value)
	fill = Fill.new(plan)
	dice = plan.dice
	sites = Sites.new(self)
	roots = Roots.new(self)
	map.scorched = plan.scorched
	map.scrap = Rect2i(plan.scrap.position + O, plan.scrap.size)
	map.oak_keep = Rect2i(plan.keep.position + O, plan.keep.size)
	_lay_grounds()
	_open_up()
	roots.open()
	_close_in()
	roots.pinch()
	_tidy()
	Places.lay(self)
	_wear_ways()
	var in1: Vector2 = plan.nodes[plan.node_of("in1")]["at"]
	map.spawn = in1 + Vector2(O) + Vector2(0.5, 0.5)
	_shut_pockets()
	roots.shut()
	_ores()
	_tell()
	_no_long_walks()
	roots.tell()
	sites.tell()
	Trees.lay(self)
	map.index()
	return map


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
		out.append([ForestMap.EDGE, at[id] + Vector2(0, 8), -8.0 if id == "ruin" else 0.0])
	for m in out:
		m[2] -= plan.grown.get(m[0], 0.0)
	return out


func _lay_grounds() -> void:
	var mids := _middles()
	var own := PackedByteArray()
	own.resize(W * H)
	for y in H:
		for x in W:
			if y > H - Plan.STRIP + noise(x, y, 17.0, 1) * 5.0:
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
		for x in W:
			var i := (y + O.y) * SIZE + x + O.x
			map.grounds[i] = own[y * W + x]
			map.burn[i] = _scorch(x, y)
	for y in range(H - Plan.STRIP - 8, H):
		for x in range(-3, W + 3):
			if x < 0 or x >= W:
				map.grounds[(y + O.y) * SIZE + x + O.x] = ForestMap.MOOR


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
	var off: float = {"left": x, "right": W - 1 - x, "top": y}[plan.scorched]
	var fade := smoothstep(H - Plan.STRIP - 6.0, H - Plan.STRIP - 60.0, float(y))
	return int(clampf((30.0 + noise(x, y, 19.0, 6) * 13.0 - off) / 20.0, 0.0, 1.0) * 255.0 * fade)


# -------------------------------------------------------------------------------------------- the ways and the glades

func _open_up() -> void:
	open.resize(W * H)
	open.fill(-9.0)
	for e: Vector2i in plan.links:
		var l: Dictionary = plan.links[e]
		for at: Vector2 in l["line"]:
			var g := map.ground(int(at.x) + O.x, int(at.y) + O.y)
			stamp(at, WAY[g] + (0.35 if l["main"] else 0.0), CORE)
	for i in plan.nodes.size():
		var old: bool = fill.holds[i] == "ancient"                  # (its roots leave room to go round them)
		stamp(plan.nodes[i]["at"], width_of(i), 5.2 if old else sites.core(i))


## Half the width glade `n` is opened to, tiles: an ancient tree and the bigger small sites take more room.
func width_of(n: int) -> float:
	return maxf(plan.nodes[n]["r"], 6.0 if fill.holds[n] == "ancient" else sites.room(n))


## Opens a round patch: over 0 inside `r` tiles, a sure 9 inside `core`.
func stamp(at: Vector2, r: float, core := 0.0, squash := 1.0) -> void:
	for y in range(maxi(floori(at.y - r - 3), 3), mini(ceili(at.y + r + 3), H - 1) + 1):
		for x in range(maxi(floori(at.x - r - 3), 3), mini(ceili(at.x + r + 3), W - 4) + 1):
			var d := Vector2(x - at.x, (y - at.y) * squash).length()
			var v := 9.0 if d <= core else r - d
			if v > open[y * W + x]:
				open[y * W + x] = v


## What stands on every tile that is not open: trees, and by their ground rock, water or brambles.
func _close_in() -> void:
	for y in H:
		for x in W:
			var i := (y + O.y) * SIZE + x + O.x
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
			for x in range(4, W - 4):
				var i := (y + O.y) * SIZE + x + O.x
				var is_open := map.thick[i] == ForestMap.CLEAR and not ForestMap.rocky(map.kinds[i]) and map.kinds[i] != ForestMap.WATER
				if (map.thick[i] != ForestMap.CLEAR or is_open and open[y * W + x] < 9.0) and not _in_block(x, y, is_open):
					(shut if is_open else clear).append(Vector2i(x, y))
		for t: Vector2i in clear:
			map.thick[(t.y + O.y) * SIZE + t.x + O.x] = ForestMap.CLEAR
		for t: Vector2i in shut:
			var i := (t.y + O.y) * SIZE + t.x + O.x
			_shut(i, map.grounds[i], t.x, t.y, -0.5)
		if clear.is_empty() and shut.is_empty():
			break
	_drown_scraps()


## A scrap of wood at the bog's edge, too narrow for a bush to stand on, is water too.
func _drown_scraps() -> void:
	var under: Array = []
	for y in range(3, H - 3):
		for x in range(4, W - 4):
			var i := (y + O.y) * SIZE + x + O.x
			if map.thick[i] == ForestMap.CLEAR or not (map.kinds[i - 1] == ForestMap.WATER or map.kinds[i + 1] == ForestMap.WATER or map.kinds[i - SIZE] == ForestMap.WATER or map.kinds[i + SIZE] == ForestMap.WATER):
				continue
			if not [0, -1, -SIZE, -SIZE - 1].any(func(o): return [0, 1, SIZE, SIZE + 1].all(func(d): return map.thick[i + o + d] != ForestMap.CLEAR)):
				under.append(i)
	for i: int in under:
		map.thick[i] = ForestMap.CLEAR
		map.kinds[i] = ForestMap.WATER


## Is this tile one of four in a square that are all open, or all shut, as it is?
func _in_block(x: int, y: int, is_open: bool) -> bool:
	for off: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		var all := true
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			all = all and map.walkable(x + off.x + d.x + O.x, y + off.y + d.y + O.y) == is_open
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
	var i := (y + O.y) * SIZE + x + O.x
	return _with(i, map.grounds[i], x, y, -3.0)


## A tile that wood stands on whatever `_close_in` made of it.
func close(x: int, y: int) -> void:
	var i := (y + O.y) * SIZE + x + O.x
	if closes(x, y) in [ForestMap.TREES, ForestMap.BRAMBLES, ForestMap.BURNT]:
		open[y * W + x] = -1.0
		_shut(i, map.grounds[i], x, y, -3.0)


func stand_piece(piece: String, foot: Vector2, flip := false) -> void:
	Places.stand(self, piece, foot, flip)


## The main ways are trodden bare down the middle, a mere track here and there.
func _wear_ways() -> void:
	for e: Vector2i in plan.links:
		var l: Dictionary = plan.links[e]
		if not l["main"]:
			continue
		for at: Vector2 in l["line"]:
			var thin := noise(at.x, at.y, 9.0, 10) < -0.55
			for off in [Vector2(0, 0)] if thin else [Vector2(0, 0), Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
				var t := Vector2i((at + off).round()) + O
				if map.walkable(t.x, t.y):
					map.set_kind(t.x, t.y, ForestMap.PATH)


## Open tiles nobody can get to are closed again, but for the places that are meant to be shut.
func _shut_pockets() -> void:
	var seen := map.reach(Vector2i(map.spawn))
	for y in H:
		for x in W:
			var t := Vector2i(x, y) + O
			if map.walkable(t.x, t.y) and seen[y * W + x] == 0 and not Places.meant_shut(self, Vector2(x, y)):
				_shut(t.y * SIZE + t.x, map.ground(t.x, t.y), x, y, -2.0)


# ---------------------------------------------------------------------------------------------- iron, coal and the sparks

func _ores() -> void:
	var deep := _depth()
	var room: Array = []
	for y in range(4, H - Plan.STRIP - 6):
		for x in range(4, W - 4):
			var i := (y + O.y) * SIZE + x + O.x
			if map.grounds[i] != ForestMap.HILLS or map.kinds[i] != ForestMap.ROCK:
				continue
			var d := deep[y * W + x]
			if d <= 4 and noise(x, y, 6.0, 11) > 0.42:
				map.ores[i] = 1
			elif d >= 4 and noise(x, y, 7.0, 12) > 0.40:
				map.ores[i] = 2
			if d >= 3 and d <= 7:
				room.append(Vector2(x, y))
	plan._shuffle(room)
	var dug: Array = []
	for apart in [30.0, 18.0, 8.0]:
		for at: Vector2 in room:
			if dug.size() < SPARK_POCKETS and dug.all(func(o): return o.distance_to(at) > apart) and _all_rock(at):
				dug.append(at)
				_pocket(at)


## A spark's pocket: nine tiles of floor shut in the rock.
func _pocket(at: Vector2) -> void:
	for y in range(-1, 2):
		for x in range(-1, 2):
			map.set_kind(int(at.x) + x + O.x, int(at.y) + y + O.y, ForestMap.FLOOR)
	_spot("spark", at, "pocket")


func _all_rock(at: Vector2) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			if not map.is_rock(int(at.x) + x + O.x, int(at.y) + y + O.y):
				return false
	return true


## How many tiles each tile of the forest is from open ground.
func _depth() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(W * H)
	out.fill(-1)
	var line := PackedInt32Array()
	for y in H:
		for x in W:
			if map.walkable(x + O.x, y + O.y):
				out[y * W + x] = 0
				line.append(y * W + x)
	var n := 0
	while n < line.size():
		var at := line[n]
		n += 1
		for j: int in _round(at):
			if out[j] < 0:
				out[j] = out[at] + 1
				line.append(j)
	return out


# ---------------------------------------------------------------------------------------------- what the map is told

func _spot(kind: String, at: Vector2, where: String, what := "") -> void:
	map.spots.append({"kind": kind, "at": Vector2i(at.round()) + O, "where": where, "what": what})


## Everything on the land, for whoever draws, marks or measures it.
func _tell() -> void:
	for id: String in Plan.PLACES:
		var s: Dictionary = plan.spots[id]
		map.places.append({"id": id, "name": s["name"], "at": Vector2i(s["at"]) + O, "door": Vector2i(s["door"]) + O, "half": s["half"],
			"shut": id in ["grove", "family"]})
	var hollow := ["spark", "chest", "chest", "spark"]
	for i in plan.nodes.size():
		var n: Dictionary = plan.nodes[i]
		map.glades.append({"at": Vector2i(n["at"]) + O, "r": n["r"], "place": n["place"], "entry": n["entry"], "holds": fill.holds[i], "ways": n.get("links", [])})
		if n["entry"] >= 0:
			map.entries.append({"at": Vector2i(n["at"]) + O, "name": "A way in"})
		elif n["place"] == "" and fill.holds[i] != "stone":
			var inside: String = hollow.pop_back() if fill.holds[i] == "ancient" and not hollow.is_empty() else ""
			_spot(fill.holds[i], n["at"], "glade", inside if fill.holds[i] != "site" else sites.kinds[i])
			if fill.holds[i] == "ancient":
				Places.old_tree(self, n["at"])
	for e: Vector2i in plan.links:
		var l: Dictionary = plan.links[e]
		var line := Array(l["line"]).map(func(p): return Vector2i(p.round()) + O)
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
			var mid := Vector2(w["line"][w["line"].size() / 2] - O)
			for p: Vector2i in w["line"]:
				if w["holds"] == "" and Vector2(p - O).distance_to(at) + mid.distance_to(at) * 0.2 < near:
					near = Vector2(p - O).distance_to(at) + mid.distance_to(at) * 0.2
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
		_spot(best["holds"], Vector2(line[line.size() / 2] - O), "way")


## The nearest tile on foot with open ground all round it, and off any roots, so that a find is not in a corner.
func _roomy_by(at: Vector2) -> Vector2:
	var line := [Vector2i(at) + O]
	var n := 0
	while n < line.size() and n < 160:                 # (the steps somebody would take from here, nearest first)
		var t: Vector2i = line[n]
		n += 1
		if range(9).all(func(k): return map.walkable(t.x + k % 3 - 1, t.y + k / 3 - 1)) and map.roots.all(func(r): return Vector2(r["at"] - t).length() > 3.5):
			return Vector2(t - O)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
			if map.walkable(t.x + d.x, t.y + d.y) and not line.has(t + d):
				line.append(t + d)
	return at


## Deep shade under the closest trees: in the old woods most, in the ferns and the thorns now and then.
func _shade() -> void:
	for n in plan.nodes:
		var g := map.ground(int(n["at"].x) + O.x, int(n["at"].y) + O.y)
		var odds: float = {ForestMap.OLD_WOODS: 0.5, ForestMap.FERNS: 0.2, ForestMap.THORNS: 0.3}.get(g, 0.0)
		if n["place"] == "" and dice.randf() < odds:
			map.shades.append({"at": n["at"] + Vector2(O), "r": dice.randf_range(9.0, 14.0)})
