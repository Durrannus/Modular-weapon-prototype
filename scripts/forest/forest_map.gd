extends "res://scripts/highlands/land_map.gd"
## One Hollowoak Forest, as tiles: a LandMap (so the land's view, its light and what stops you all read it as they read
## the Highlands) with what a forest has besides. scripts/forest/forest_gen.gd makes one from a seed.
##
## A forest's walls are its trees. A tile under close trees keeps the ground it stands on in `kinds` (the painter paints
## moss and fern there) and is shut by `thick`; rock and water shut as they do everywhere.

const Breath := preload("res://scripts/breath.gd")
const AREA := Rect2i(239, 200, 290, 355)       # the forest's own ground on the land's tiles while it is a land of its own (the lab's); in a world it lies where highlands/biomes.gd puts it
const RIM := 3                                 # this near the edge of the forest's ground rock is never dug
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
var shades: Array = []                # deep shade: [{at, r}]
var scorched := ""                    # the side that looks to the Ashen Fields: "left", "right" or "top"
var scrap := Rect2i()                 # the Scrapyard's back, in the strip of the moor
var joined := false                   # it is part of a world: the Highlands begin at its foot
var oak_keep := Rect2i()              # the ground kept for the inside of the Hollow Oak


func _init(fresh := true, corner := AREA.position) -> void:
	super(fresh)
	if not fresh:
		return
	kinds.fill(GRASS)
	for bytes in [grounds, thick, ores, burn]:
		bytes.resize(COUNT)
	thick.fill(TREES)
	region = Rect2i(corner, AREA.size)


func frozen(same = null) -> RefCounted:
	var f = super(same)
	f.grounds = grounds
	f.ores = ores
	f.burn = burn
	f.shades = shades
	return f


func ground(x: int, y: int) -> int:
	return grounds[key(x, y)] if inside(x, y) else OLD_WOODS


## The iron hills are dug like the Highlands' rock. What is fixed: the moor's rock at the forest's foot, the edge of the land,
## and the rock round the hills' places and the glades behind ancient roots (`keeps`: forest_ores.gd).
func fixed(x: int, y: int) -> bool:
	return ground(x, y) != HILLS or not region.grow(-RIM).has_point(Vector2i(x, y)) or keeps.any(func(k): return k.has_point(Vector2i(x, y)))


func ore_at(x: int, y: int) -> String:
	return ORES[ores[key(x, y)]] if inside(x, y) and is_rock(x, y) else ""


func dig(x: int, y: int) -> int:
	var was := super(x, y)
	if was >= 0:
		ores[key(x, y)] = 0
	return was


## An axe has gone through roots `k`: the way is open from now on, and what is left of them stands at its sides.
func cut_roots(k: int) -> void:
	var r: Dictionary = roots[k]
	if r["cut"]:
		return
	r["cut"] = true
	for t: Vector2i in r["tiles"]:
		thick[key(t.x, t.y)] = CLEAR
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
