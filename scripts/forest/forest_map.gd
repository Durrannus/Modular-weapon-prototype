extends "res://scripts/highlands/land_map.gd"
## One Hollowoak Forest, as tiles: a LandMap (so the land's view, its light and what stops you all read it as they read
## the Highlands) with what a forest has besides. scripts/forest/forest_gen.gd makes one from a seed.
##
## A forest's walls are its trees. A tile under close trees keeps the ground it stands on in `kinds` (the painter paints
## moss and fern there) and is shut by `thick`; rock and water shut as they do everywhere.

const Breath := preload("res://scripts/breath.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const STUMPS := ["wood_stump_oak", "wood_stump_grey"]        # what a felled tree leaves, all that a save may say was put here (forest_trees.gd)
const ORES := ["", "iron_ore", "coal"]         # what a tile's ore gives, by `ores`

## What a tile's ground belongs to.
enum { OLD_WOODS, BOG, THORNS, HILLS, FERNS, EDGE, MOOR }
const GROUNDS := ["The old woods", "The bog", "The thorns", "The iron hills", "The ferns", "The open woods", "The Highlands"]

## What shuts a tile besides rock and water.
enum { CLEAR, TREES, BRAMBLES, BURNT, WALL, TRUNK, ROOTS }

var grounds := PackedByteArray()      # by `key`: which of the six grounds (and the moor's edge) a tile is
var ores := PackedByteArray()         # by `key`: 1 iron, 2 coal, in the hills' rock
var burn := PackedByteArray()         # by `key`: how scorched, 0 to 255 (the side that looks to the Ashen Fields)
var places: Array = []                # [{id, name, at, door, rx, ry, reach}] in tiles (forest_gen.gd PLACES)
var glades: Array = []                # the open spots the ways join: [{at, r, place, ground, holds}]
var ways: Array = []                  # [{a, b, line: tiles down its middle, main: worn by many feet, holds}]
var spots: Array = []                 # what is on the land: [{kind, at, where: "glade", "way" or "place", what}]
var entries: Array = []               # the three ways in: [{at, name}]
var stood: Array = []                 # the places' pieces and the ancient trees: [{piece (art/forest/trees.json), at: its foot in tiles, flip}]
var roots: Array = []                 # ancient roots over a way: [{at, tiles they shut, stands: their entry in `stood`, cut, secret: the glade behind them or (-1, -1), holds}] (forest_roots.gd)
var herbs: Array = []                 # what can be gathered: [{piece (as it stands now), grown, cut, item, at, flip, x, y (its foot in the map's pixels)}] (forest_plants.gd)
var small: Array = []                 # the small sites: [{kind, at, stands: the entry in `stood` that changes, or {}}] (forest_sites.gd)
var little: Array = []                # in a world: small things to take where nothing else is yet: [{kind, at, holds: [[thing, how many]], text, stands: {book, piece, at, flip}, left: the piece it leaves}] (forest_little.gd)
var shades: Array = []                # deep shade: [{at, r}]
var shape: Shape                      # which tiles are its own, and how deep in it each lies
var share := PackedFloat32Array()     # by tile of `region`: how deep in it lies, 0 by the Highlands to 1 at the far edge (forest_plan.gd) ...
var within := PackedFloat32Array()    # ... tiles in from its outer edges ...
var seam := PackedFloat32Array()      # ... and from the Highlands (world_shape.gd `seam_at`)
var joined := false                   # it is part of a world: the Highlands begin where it ends
var above: WeakRef = null              # the whole land's map, once this one is part of a world (`let_in`): what is done to the ground here is done there, too
var oak_keep := Rect2i()              # the ground kept for the inside of the Hollow Oak


func _init(fresh := true, shape_: Shape = null) -> void:
	super(fresh)
	shape = shape_
	if not fresh:
		return
	kinds.fill(GRASS)
	for bytes in [grounds, thick, ores, burn]:
		bytes.resize(COUNT)
	thick.fill(TREES)
	region = shape.box.grow(1)           # (what of it is another's is rock here: forest_gen.gd)


func frozen(same = null) -> RefCounted:
	var f = super(same)
	f.shape = shape
	f.within = within
	f.share = share
	f.seam = seam
	f.grounds = grounds
	f.ores = ores
	f.burn = burn
	f.shades = shades
	return f


func ground(x: int, y: int) -> int:
	return grounds[key(x, y)] if inside(x, y) else OLD_WOODS


## Is a tile the forest's own?
func owns(x: int, y: int) -> bool:
	return shape.owner_of(x, y) != Shape.NOBODY


## How deep in the forest a place lies (tiles): 0 by the Highlands, 1 at its far edge.
func share_at(at: Vector2) -> float:
	var t := Vector2i(at.floor()) - region.position
	return share[t.y * region.size.x + t.x] if Rect2i(Vector2i.ZERO, region.size).has_point(t) else 0.0


## The iron hills are dug like the Highlands' rock, and so is what of the Highlands' own hills lies on the forest's side: it looks no different.
## What is fixed: the rock round the hills' places and the glades behind ancient roots (`keeps`: forest_ores.gd).
func fixed(x: int, y: int) -> bool:
	return not ground(x, y) in [HILLS, MOOR] or not owns(x, y) or keeps.any(func(k): return k.has_point(Vector2i(x, y)))


func ore_at(x: int, y: int) -> String:
	return ORES[ores[key(x, y)]] if inside(x, y) and is_rock(x, y) else ""


func dig(x: int, y: int) -> int:
	var was := super(x, y)
	if was >= 0:
		ores[key(x, y)] = 0
		_tell([key(x, y)])
	return was


## The whole land's map, or null.
func _whole() -> RefCounted:
	return above.get_ref() if above != null else null


func _tell(tiles: Array) -> void:
	if _whole() != null:
		for i in tiles:
			_whole().follow(self, i)


func remove_thing(t: Dictionary) -> void:
	super(t)
	if _whole() != null:
		_whole().lift_thing(t)


func add_thing(t: Dictionary) -> void:
	super(t)
	if _whole() != null:
		_whole().stamp_thing(t)


func put_back(k: int) -> Dictionary:
	var t := super(k)
	if _whole() != null and not t.is_empty():
		_whole().stamp_thing(t)
	return t


func unveil(v: int) -> bool:
	var was := super(v)
	if was:
		_tell(Array(veils[v]["tiles"]))
	return was


func _addable() -> Array:
	return STUMPS


# --- What a world's save keeps of it --------------------------------------------------------------------------------------

## As the Highlands' (tiles, trees, plants), and what the forest has besides: the roots cut, the chests opened, the small sites taken
## from and when each is ready again (-1: never). Each by the tile it is at.
func changes() -> Dictionary:
	var out := super()
	out["cut"] = roots.filter(func(r): return r["cut"]).map(func(r): return _number(r["at"]))
	out["chests"] = spots.filter(func(s): return s.has("open")).map(func(s): return _number(s["at"]))
	out["sites"] = small.filter(func(q): return q.has("back")).map(func(q): return [_number(q["at"]), snappedf(q["back"], 0.1) if q["back"] < NEVER else -1.0])
	out["little"] = little.filter(func(f): return f.has("taken")).map(func(f): return _number(f["at"]))
	return out


func apply_changes(d) -> int:
	var odd := super(d)
	if not d is Dictionary:
		return odd
	for i in dug:
		ores[i] = 0
	for h in herbs:
		if is_picked(h["x"], h["y"]):
			h["piece"] = h["cut"]
	for k in roots.size():
		if _numbers(d.get("cut")).has(_number(roots[k]["at"])):
			cut_roots(k)
	for s in spots:
		if s["kind"] == "chest" and _numbers(d.get("chests")).has(_number(s["at"])):
			s["open"] = true
	for f in little:
		if _numbers(d.get("little")).has(_number(f["at"])):
			take_little(f)
	for v in d["sites"] if d.get("sites") is Array else []:
		if v is Array and v.size() == 2 and _numbers(v).size() == 2:
			for q in small:
				if _number(q["at"]) == int(v[0]) and not q["stands"].is_empty() and not q.has("back"):
					empty(q, v[1] if v[1] >= 0.0 else NEVER)
	return odd


## One of the small things is taken, for good: what it leaves stands there, and where that is nothing the ground is free.
func take_little(f: Dictionary) -> void:
	f["taken"] = true
	f["stands"]["piece"] = f["left"]
	if f["left"] in ["", "chips"]:
		var i := _number(f["at"])
		thick[i] = CLEAR
		_tell([i])


## A small site has been taken from: it shows, and nothing is there until the world is `when` seconds old.
func empty(q: Dictionary, when: float) -> void:
	q["back"] = when
	q["stands"]["piece"] = str(q["stands"]["piece"]) + "_bare"


static func _number(at) -> int:
	return key(floori(at.x), floori(at.y))


static func _numbers(list) -> Dictionary:
	var out := {}
	for v in list if list is Array else []:
		if v is int or v is float:
			out[int(v)] = true
	return out


## An axe has gone through roots `k`: the way is open from now on, and what is left of them stands at its sides.
func cut_roots(k: int) -> void:
	var r: Dictionary = roots[k]
	if r["cut"]:
		return
	r["cut"] = true
	for t: Vector2i in r["tiles"]:
		thick[key(t.x, t.y)] = CLEAR
		_tell([key(t.x, t.y)])
	r["stands"]["piece"] = str(r["stands"]["piece"]) + "_cut"


## Every tile somebody could walk to from `from`, as LandMap's, with the trees in the way, too.
func reach(from: Vector2i) -> PackedByteArray:
	var far := steps([from])
	var out := PackedByteArray()
	out.resize(far.size())
	for i in far.size():
		out[i] = 1 if far[i] >= 0 else 0
	return out


## How many tiles' walk (four ways, no corners cut) every tile of the region is from the nearest of `from`: -1 where nobody
## gets to.
func steps(from: Array) -> PackedInt32Array:
	var w := region.size.x
	var far := PackedInt32Array()
	far.resize(w * region.size.y)
	far.fill(-1)
	var line := PackedInt32Array()
	for t: Vector2i in from:
		var i := (t.y - region.position.y) * w + t.x - region.position.x
		if region.has_point(t) and walkable(t.x, t.y) and far[i] < 0:
			far[i] = 0
			line.append(i)
	var open := _open_tiles()
	var n := 0
	while n < line.size():
		var at := line[n]
		n += 1
		if n & 1023 == 0:
			Breath.take()
		for d in [1, -1, w, -w]:
			var i: int = at + d
			if i >= 0 and i < far.size() and far[i] < 0 and open[i] == 1:
				far[i] = far[at] + 1
				line.append(i)
	return far


## The region's tiles, 1 where somebody can stand. (Its rim is always shut: nothing walks off a row's end.)
func _open_tiles() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(region.size.x * region.size.y)
	var i := 0
	for y in range(region.position.y, region.end.y):
		var row := key(0, y)
		Breath.take()
		for x in range(region.position.x, region.end.x):
			var k := kinds[row + x]
			if thick[row + x] == CLEAR and (k < WATER or k > COPPER):
				out[i] = 1
			i += 1
	return out
