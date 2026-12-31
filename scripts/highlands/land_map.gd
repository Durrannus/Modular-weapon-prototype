extends RefCounted
## One Greystone Highlands world, as tiles: what every tile is made of, and the
## things that stand on it. scripts/highlands/world_gen.gd makes one from a seed;
## land_painter.gd draws it; land_view.gd shows the part near the camera.
##
## Nothing in here is random. The same seed always gives the same map, so a world
## save holds the seed and what was changed since (changes(), apply_changes()),
## never the land itself.
##
## Places are in tiles (16 art pixels, 32 world units) from the top left corner of the
## Highlands' own ground, or in art pixels where it says so. The cave mouth stands at its middle.

const SIZE := 768            # tiles a side of the Highlands' own ground, (0, 0) to (767, 767): about 350 tiles out, plus the edge
## THE WHOLE LAND is wider than the Highlands on every side, so that other biomes can lie round them (README, "Joining the
## forest to the world, step two"): its tiles go from (LOW, LOW) up to (END - 1, END - 1), so x and y can be BELOW ZERO.
## The Highlands stay where they always were: moved, every older world would come out another land.
const LOW := -384           # the first column and row (whole chunks, so a chunk's own corner stays on a chunk)
const ROW := 1536            # tiles in a row, and rows
const END := LOW + ROW
const COUNT := ROW * ROW
const WHOLE := Rect2i(LOW, LOW, ROW, ROW)
const ZERO := -LOW * (ROW + 1)      # the number of tile (0, 0)
const FAR_PX := -LOW * 16           # map pixels from the whole land's corner to (0, 0) ...
const ROW_PX := 32768                # ... and a power of two over the map pixels in a row, for a foot's number (thing_key)
## "No such tile". (Vector2i(-1, -1) was that while no tile lay below zero; now it is a tile like any other. So ask
## `== NOWHERE`, never `.x < 0`.) It lies far off the land: `kind` calls it rock, no list or dictionary has its number.
const NOWHERE := Vector2i(-9999, -9999)
const MID := 384             # the tile of the cave mouth
const UNDER_FACE := 2       # buried ore this many tiles straight behind a seen ore face of its kind shows (ore_shows)
const CHUNK := 16            # tiles a side of one painted piece of land
const ROUND := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const TILE_PX := 16
const Veins := preload("res://scripts/highlands/veins.gd")
const ADDABLE := ["pine_stump", "stump_pine", "stump_pine_b", "stump_rowan"]   # what can be put on the land after it is made (a world save may hold nothing else; each tree's own stump: version 138)

## What a tile is made of.
enum { GRASS, SCRUB, HEATH, PATH, YARD, WATER, ROCK, TIN, COPPER, FLOOR, SCREE }
const NAMES := ["grass", "scrub", "heather", "footpath", "yard", "water", "rock", "tin", "copper", "dug floor", "scree"]

var seed_value := 0
var tries := 1                   # how many layouts the generator went through before one passed its checks
var kinds := PackedByteArray()   # ROW x ROW, by `key`
var tones := PackedByteArray()   # 0 = a hollow (darker, long grass), 1 = plain, 2 = a rise (lighter, grazed short)
var things: Array = []           # what stands on the land: [{n: name in the kit, x, y: its foot in art pixels, f: flipped}]
var plants: Array = []           # the heather and scrub bushes, each one its own plant that never overlaps another: [{n, x, y}] (foot, art pixels)
var decals: Array = []           # flat pieces painted into the ground (scraps of the keepers' road): [{n, x, y}]
var floor_decals: Array = []     # pictures painted into dug floor (the Throne Room's paving, version 50): [{sheet, rect, shade, x, y}] (x, y: the top left, art pixels; no wider or deeper than a chunk)
var lamps: Array = []            # lantern light on dug floor: [{x, y, r}] in art pixels
var animals: Array = []          # [{kind, x, y, f}]
var pockets: Array = []          # the open places: [{at: Vector2 (tiles), rx, ry, sealed, gate, site, glen}]
var links: Array = []            # the ways between them: [{a, b, tunnel}]
var sites := {}                  # named places kept for later versions: name -> {at: Vector2 (tiles), pocket}
var base := Rect2()              # the clearing outside the cave, in tiles
var base_at := Vector2.ZERO      # its middle
var base_r := Vector2.ZERO       # its half width and half height
var mouth := Vector2i(MID, MID)  # the rock tile the cave mouth is set into; its feet are at this tile's bottom edge
var spawn := Vector2.ZERO        # where players first stand, in tiles
var turn := 0.0                  # how far the seed turned the compass (radians)
const FIRST := 1
var form := FIRST                # which form the land was made in (WorldGen.FORMS: 1 the first, wide one, 2 the smaller one) ...
var rings: Array = [24.0, 106.0, 204.0, 298.0]   # ... and where its rings end, tiles from the cave (WorldGen.RINGS)
var main_ways := {}             # (the smaller form) named place -> the tiles down the middle of the main way to it, from the cave out
var region := Rect2i()           # the part of the map that has anything but solid rock in it (the Highlands')
## OTHER BIOMES ON THE SAME SHEET (README, "Joining the forest to the world, step three"; biomes.gd puts them there while the
## game runs). `lands`: [{id, shape: which chunks are its own (world_shape.gd), own: its own map, null until it is all in}]. What every tile is
## and what shuts it is copied onto this map (`lay_row`), so whoever asks this map walks from one to the other; what is
## done to its ground is kept by its own map (`dig` and the rest hand it on), and saved with it. `wide`: the Highlands
## and all of them. Its chunks are rock, that nobody digs, until its land is in.
var lands: Array = []
var wide := Rect2i()
var thick := PackedByteArray()   # by `key`: 0, or what stands on a tile so close that nobody gets through (forest_map.gd: trees, thorns, roots). Empty while there is only the Highlands
## Ore, as the seams that run through the rock: one entry for every cluster of tin or copper tiles that touch (corners
## included): {kind: Veins.TIN or Veins.COPPER, cells: [Vector2i tiles], px: {Vector2i art pixel -> what it is},
## pockets: [Vector2i], box: Rect2i in art pixels, set: {tile -> true}, own: {art pixel outside the cluster's own
## tiles -> the tile of the cluster it belongs to}}. Worked out by index() from the ore tiles the map was MADE with
## and the seed, and never again: mining a tile takes that tile's own part of the seam away and leaves the rest of
## the seam exactly where it was (vein_shows()). A save holds the tiles that changed, never this.
##
## The clusters are found when the map is made (index_veins()), but the seams of one are only worked out when they
## are first asked for: by the painter, for the clusters near a piece of land it paints (veins_in()), or all of them
## at once by whoever reads this list. They come out the same either way, whenever it is done: a cluster's seams come
## from its tiles as the land was made, and the seed.
var veins: Array:
	get:
		_lump_lock.lock()
		if not _veins_whole:
			_veins_done = []
			for lump: Dictionary in _lumps:
				if not bool(lump["done"]):
					_lump_finish(lump)
				if lump["v"] != null:
					_veins_done.append(lump["v"])
			_veins_whole = true
		var out := _veins_done
		_lump_lock.unlock()
		return out

## What has changed since the map was made, for the world save: tiles that were dug or mined (tile index -> what it
## is now), things that were taken away (thing_key -> true) and things that were put there (a felled pine's stump).
## (And which hidden rooms were found: `opened`, below.)
var dug := {}
var gone := {}
var added: Array = []

## Rooms hidden in the rock (version 72; Darren, 28 November: "want chests harder to find with better chest being
## more hidden behind a fake wall or something. the chest area would be covered in FOW and then when u mine the
## entrance the FOW lifts"). Every place sealed in the rock (but the Fault's cavern) is VEILED when the land is made:
## its open ground is rock in `kinds`, so it is painted, lit, walked into, found by the enemies and drawn on the maps
## as rock, and nothing that stands in it is on the land. The first of its tiles that is dug lifts the veil
## (unveil()): the place is back as it was made, all at once. One entry for each: {pocket: the first place's number,
## pockets: every place in it, tiles: PackedInt32Array (tile indexes), kinds: PackedByteArray (what each of them
## really is), things, plants, decals, lamps, animals (what stood in it), hidden: true for a hidden room (a chest,
## and an old dug tunnel that stops at its wall: world_gen.gd _veil), wall: the tile of that wall (NOWHERE
## if it has none)}. Made by world_gen.gd; `opened` (which have been lifted) is saved with the world.
var veils: Array = []
var veil_of := {}                # tile index -> the number of the veil over it (only while it is veiled)
var round_at := NOWHERE # the middle of the Shale Wyrm's round, for its light (land_dark.gd; not saved)
var opened: Array = []           # the veils lifted since the land was made, in the order they were lifted
## Rock that came down on open ground after the land was made (version 74: a rockslide, events.gd): tile index -> what
## it is (ROCK, TIN or COPPER). Saved with the world as "filled"; digging one takes it out again.
var filled := {}

## Where copper starts (version 94; Darren, 1 December 2026: "there is copper right next to the base needs to be
## further out"): no copper lies nearer the cave than this many tiles. It is the Old Quarry's near edge (the Game Bible,
## 30 November: "first copper at the Old Quarry"), set by world_gen.gd when the land is made. `copper_at` is asked by
## whatever puts ore on the land or in a chest.
var copper_from := 0.0


## May copper lie on this tile? (Tiles; the middle of the tile is measured.)
func copper_at(x: int, y: int) -> bool:
	return Vector2(x - MID, y - MID).length() >= copper_from


## Rock that is locked for good by something cut into the land after it was made (the Throne Room's walls,
## version 48): tiles inside any of these can never be dug. Rect2i, in tiles. Never saved: it is set again on
## every opening of the world.
var keeps: Array = []

## Tiles somebody keeps clear, or that water runs over (sites_plan.gd: a hut's floor, a pen, a stream): tile -> true. The
## painter lets no drift of wild plants stand on them. Swapped for a new one, never changed in place; worked out again on
## every opening of the world.
var tidy: Dictionary = {}
var tilled: Dictionary = {}          # tiles that are somebody's bed of earth (farm.gd; swapped, never changed in place): nothing wild is seen or gathered there

## Plants gathered by hand (version 84; Darren, 29 November: "I want flowers to be gatherable too"): a heather bush (one
## of `plants`) or a flower (one of the tall clumps in a bed, land_grow.gd flower_clumps()) -> the world's `age` when it
## grows back. A gathered plant is painted as what it leaves in the ground. The dictionary is only ever swapped for a
## new one, never changed in place, so a chunk being painted on another thread reads it whole. Saved with the world
## ("picked"); `age` too, beside the time of day.
var picked := {}
const NEVER := 1.0e12                   # (seconds: an age no world reaches. A plant that never grows back is not in a save; a tree whose stump was dug out is, in `regrow`)
## FELLED TREES GROW BACK (version 133; Darren 18 December: "allow trees to regrow after 3 night cycles but when player
## is off screen"): the key of a tree that was felled (thing_key) -> the world's `age` from which it may stand again
## (tools.gd puts it back once nobody can see it). Swapped for a new dictionary, never changed in place, as `picked`.
## Saved with the world ("regrow"). `_taken` keeps every thing the land was made with that was taken away since
## (thing_key -> the thing), so a tree comes back as it stood.
var regrow := {}
var _taken := {}
## Buried ore somebody has stood near (version 133, Darren: "I'd like u to be able to see it if ur standing next to
## it like terraria"): tile index -> true. Shown from then on like ore with open ground beside it (hide_buried leaves
## it). Swapped for a new dictionary, never changed in place. Saved with the world ("seen_ore").
var seen_ore := {}
## BASE BUILDING (version 143; build.gd owns these and saves them as the world's "built"): what a paint
## job needs of what the players built. `laid`: tile number -> a floor's material; `clad`: a rock tile's number -> the
## material of the wall standing on it (the tile stays rock); `walled`: tile number -> a wall or a door standing on it
## (build_pieces.gd says what the numbers mean). Each is only ever swapped for a new dictionary, never changed in place.
var laid := {}
var clad := {}
var walled := {}
## Tiles trodden bare in the picture only (version 142: the slush in front of the Hound Den's mouth, snow.gd `stamp`):
## Vector2i -> true. The painter paints them as a path; the land's kinds are as they were. Swapped, never changed.
var trodden := {}
## GRANITE (granite.gd): tile number -> true, on tiles that are plain rock in every other way. Only a bronze pickaxe
## breaks it. Worked out anew every time a world is opened, never saved; swapped for a new dictionary, never changed in
## place. Ask `is_granite`: rock that slid down later, or a tile dug out since, is not.
var granite := {}
var age := 0.0                   # seconds this world has been played since version 84 (the clock plants grow back by)

var _things_by_chunk := {}
var _decals_by_chunk := {}
var _floor_decals_by_chunk := {}
var _plants_by_chunk := {}
var _lamps_by_chunk := {}
var _lumps: Array = []           # every cluster of ore tiles, tin before copper, each in reading order: {kind, cells, v: its entry in `veins` (null until worked out, or if it has no seam), done}
var _lumps_by_chunk := {}        # chunk -> [the numbers of the clusters whose seams could reach into it]
var _veins_done: Array = []
var _veins_whole := false
var _indexed := false
var _lump_lock := Mutex.new()    # (version 133) a cluster's seams are worked out once, by whichever thread asks first


func _init(fresh := true) -> void:
	if not fresh:
		return                   # (frozen(): every field is set from the land it copies)
	kinds.resize(COUNT)
	kinds.fill(ROCK)
	tones.resize(COUNT)
	tones.fill(1)


## THE LAND AS IT IS NOW, FOR A PAINTER (version 133; Darren 18 December: "fix map painting crash"). A chunk is
## painted on another thread while the game goes on changing the land (digging, mining, a rockslide, a felled pine),
## and a painter that read the live map could find a list or the tiles half way through being changed: the game
## stopped with "Out of bounds get index" (the test bot saw it 14 times in its overnight run). So each picture is
## painted from a copy taken on the main thread when it is asked for. It costs little beside the painting: the
## tiles are copied (a packed array is shared, not copied, when it is handed on), and the lists by chunk are never
## changed in place (add_thing, remove_thing and the stamps put a new list in), so the copy only needs new
## dictionaries over the same lists. The clusters of ore are shared: their seams are worked out under `_lump_lock`.
## (Version 142: `same`, another copy taken this very moment, whose dictionaries this one may read beside it: a view
## that wants a row of five chunks at once copies them once, not five times, 1.5 ms each on the game's own thread.
## Only for a copy that is painted from and nothing more: its tiles are its own, for `hide_buried`; one that is dug
## or filled before it is painted, as land_view.gd's `dig_ahead` does, takes a copy of its own.)
func frozen(same = null) -> RefCounted:
	var f = get_script().new(false)
	f.seed_value = seed_value
	f.kinds = kinds.duplicate()
	f.tones = tones.duplicate() if same == null else same.tones
	f.sites = sites
	f.pockets = pockets
	f.base = base
	f.base_at = base_at
	f.base_r = base_r
	f.mouth = mouth
	f.spawn = spawn
	f.turn = turn
	f.region = region
	f.wide = wide
	f.thick = thick                           # (never changed under a painter but in a land nobody sees yet. `lands` is not handed on: what is dug on a copy is dug on that copy only)
	f.form = form
	f.rings = rings
	f.copper_from = copper_from
	f.age = age
	f.picked = picked                         # (only ever swapped for a new one: pick(), grow_back())
	f.regrow = regrow
	f.seen_ore = seen_ore
	f.laid = laid                             # (base building: swapped, never changed in place)
	f.clad = clad
	f.walled = walled
	f.trodden = trodden
	f.granite = granite
	f.round_at = round_at
	f.tidy = tidy
	f.tilled = tilled
	f.dug = dug.duplicate() if same == null else same.dug
	f.filled = filled.duplicate() if same == null else same.filled
	f.gone = gone.duplicate() if same == null else same.gone
	f.veil_of = veil_of.duplicate() if same == null else same.veil_of
	f.keeps = keeps.duplicate() if same == null else same.keeps
	f._things_by_chunk = _things_by_chunk.duplicate() if same == null else same._things_by_chunk
	f._decals_by_chunk = _decals_by_chunk.duplicate() if same == null else same._decals_by_chunk
	f._floor_decals_by_chunk = _floor_decals_by_chunk.duplicate() if same == null else same._floor_decals_by_chunk
	f._plants_by_chunk = _plants_by_chunk.duplicate() if same == null else same._plants_by_chunk
	f._lamps_by_chunk = _lamps_by_chunk.duplicate() if same == null else same._lamps_by_chunk
	f._lumps = _lumps                         # (add_vein puts a new list in, never adds to this one)
	f._lumps_by_chunk = _lumps_by_chunk.duplicate() if same == null else same._lumps_by_chunk
	f._lump_lock = _lump_lock
	f._indexed = _indexed
	f._veins_whole = false
	return f


## One number for everything a painter reads off the land (what `frozen()` hands on): it is another number once
## anything that can show in a picture has changed. (Version 141: the first view's chunks are painted while the
## loading screen plays, before the game's nodes are made; a picture painted then is put up only if the land has
## this same mark when the view is made: highlands.gd.)
func mark() -> int:
	return hash([kinds, tones, things, plants, decals, floor_decals, lamps, picked, regrow, seen_ore, dug, filled,
		gone, veil_of, keeps, age, copper_from, trodden, granite.size()])


## ORE YOU HAVE TO DIG TO (version 133; Darren 18 December: "we should have ore deep in the rock also so only
## visible if u dig in like terraria and also gives delver tree perk purpose"). Ore that has no open ground beside it
## (not even at a corner) is not seen: it is painted as plain rock, its seams too, until a tile next to it is dug or
## falls open. The Delver's Ore Sense (levels.gd) still shows it through the rock. Done to a painter's own copy
## (frozen()), on the painting thread, for chunk (cx, cy) and `margin` tiles round it: the game's own map, mining,
## the maps and Ore Sense know where all the ore is.
func hide_buried(cx: int, cy: int, margin := CHUNK) -> void:
	var x0 := maxi(cx * CHUNK - margin, LOW + 1)
	var y0 := maxi(cy * CHUNK - margin, LOW + 1)
	var x1 := mini((cx + 1) * CHUNK + margin, END - 1)
	var y1 := mini((cy + 1) * CHUNK + margin, END - 1)
	var hide := PackedInt32Array()
	for y in range(y0, y1):
		var row := key(0, y)
		for x in range(x0, x1):
			var k := kinds[row + x]
			if k != TIN and k != COPPER or seen_ore.has(row + x):
				continue
			if not ore_shows(x, y):
				hide.append(row + x)
	for i in hide:
		kinds[i] = ROCK


## Buried ore within `r` tiles of `at` (tiles) that nobody had seen is seen from now on. Returns the tiles newly seen
## (Vector2i), for whoever shows the land to paint again.
func see_ore(at: Vector2, r: float) -> Array:
	var out: Array = []
	var ri := int(ceilf(r))
	var mid := Vector2i(floori(at.x), floori(at.y))
	for y in range(mid.y - ri, mid.y + ri + 1):
		for x in range(mid.x - ri, mid.x + ri + 1):
			var k := kind(x, y)
			if (k != TIN and k != COPPER) or seen_ore.has(key(x, y)) or ore_shows(x, y):
				continue
			if Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(at) <= r:
				out.append(Vector2i(x, y))
	if not out.is_empty():
		var now := seen_ore.duplicate()
		for t: Vector2i in out:
			now[key(t.x, t.y)] = true
		seen_ore = now
	return out


## Is the ore on tile (x, y) seen (open ground beside it, corners too)? False for anything but ore.
## Ore just behind (north of, or north and one across) a seen ore tile of its own kind shows too (the batch 7
## pictures, 18 December): the painted face draws its ore up into the top behind it, so with that tile painted as
## rock the face's top broke into streaks. Only the tiles the face's ore reaches up into (`UNDER_FACE`: the painted face is 64 px and its ore climbs
## about 110 px above its foot, nearly three tiles of 40): the vein's own top, as a face of it always looked.
func ore_shows(x: int, y: int) -> bool:
	var k := kind(x, y)
	if k != TIN and k != COPPER:
		return false
	if _opens(x, y):
		return true
	for d in range(1, UNDER_FACE + 1):
		for i in range(-1, 2):
			if kind(x + i, y + d) == k and (seen_ore.has(key(x + i, y + d)) or _opens(x + i, y + d)):
				return true
	return false


func _opens(x: int, y: int) -> bool:
	for j in range(-1, 2):
		for i in range(-1, 2):
			if not rocky(kind(x + i, y + j)):
				return true
	return false


## Puts `it` in the list of chunk `key` of `by` as a NEW list (a painter may be reading the old one: frozen()).
static func _put_in(by: Dictionary, key: int, it) -> void:
	var now: Array = (by.get(key, []) as Array).duplicate()
	now.append(it)
	by[key] = now


## Takes `it` out of the list of chunk `key` of `by` the same way.
static func _take_out(by: Dictionary, key: int, it) -> void:
	if not by.has(key):
		return
	var now: Array = (by[key] as Array).duplicate()
	now.erase(it)
	by[key] = now


## A TILE'S NUMBER, AND BACK. `key` is the one sum that makes a tile's number out of its place, `tile` the one that undoes
## it: where a tile is in `kinds` and the other sheets, its key in `dug`, `veil_of`, `laid` and every other dictionary by
## tile, and what a world save holds. Never write the sum out by hand: how tiles are counted has changed once (31 December
## 2026; a save says how it counts, save_count.gd) and may again. What holds however they are
## counted: `key` counts along a row, so the tile to the right is one more and the one below it ROW more; `key(0, y)` is
## where row y begins. The five asked most (`kind`, `set_kind`, `tone`, `is_rock`, `walkable`) write the sum out here,
## because a call for each tile made laying a land a fifth slower: they change with `key`.
static func key(x: int, y: int) -> int:
	return y * ROW + x + ZERO


static func tile(k: int) -> Vector2i:
	return Vector2i(k % ROW + LOW, k / ROW + LOW)


func inside(x: int, y: int) -> bool:
	return x >= LOW and y >= LOW and x < END and y < END


## Past the map's edge it is all rock.
func kind(x: int, y: int) -> int:
	if x < LOW or y < LOW or x >= END or y >= END:
		return ROCK
	return kinds[y * ROW + x + ZERO]


func set_kind(x: int, y: int, k: int) -> void:
	if x >= LOW and y >= LOW and x < END and y < END:
		kinds[y * ROW + x + ZERO] = k


func tone(x: int, y: int) -> int:
	if x < LOW or y < LOW or x >= END or y >= END:
		return 1
	return tones[y * ROW + x + ZERO]


## Is this tile granite, still standing?
func is_granite(x: int, y: int) -> bool:
	return granite.has(key(x, y)) and is_rock(x, y) and not filled.has(key(x, y))


static func rocky(k: int) -> bool:
	return k == ROCK or k == TIN or k == COPPER


## Rock, or ore in it, is dug out: the tile becomes dug floor. Returns what it was (ROCK, TIN or COPPER), or -1 if
## there was nothing to dig. The change is remembered for the world save.
func dig(x: int, y: int) -> int:
	if x < LOW or y < LOW or x >= END or y >= END:
		return -1
	var its = own_map(x, y)
	if its != null:
		return its.dig(x, y)                 # (and what it does shows here: `follow`)
	var was := kinds[key(x, y)]
	if not rocky(was):
		return -1
	kinds[key(x, y)] = FLOOR
	if filled.has(key(x, y)):
		filled.erase(key(x, y))       # (rock that slid onto open ground: dug out, the ground is as it was made)
	else:
		dug[key(x, y)] = FLOOR
	return was


## Rock comes down on open ground (version 74: a rockslide): the tile becomes `k` (ROCK, TIN or COPPER). False if it
## cannot be walked on now (it is rock or water already) or is outside the land.
func fill(x: int, y: int, k := ROCK) -> bool:
	if not inside(x, y) or not walkable(x, y) or not rocky(k) or own_map(x, y) != null:      # (nothing comes down in another biome yet)
		return false
	var i := key(x, y)
	kinds[i] = k
	filled[i] = k                        # (on a dug tile it stays dug under it: loading digs it, then fills it. Since
	return true                          # version 76 slid rock is always remembered as slid, as it is painted as a heap)


## Ore that came with rock after the land was made (a rockslide's vein, version 74): its tiles are a cluster of their
## own, so the seams are drawn through them like any other.
func add_vein(cells: Array, k: int) -> void:
	if cells.is_empty():
		return
	var lo: Vector2i = cells[0]
	var hi: Vector2i = cells[0]
	for c: Vector2i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	_lump_lock.lock()
	var lumps := _lumps.duplicate()            # (a new list: a painter may be reading the old one, frozen())
	lumps.append({"kind": Veins.TIN if k == TIN else Veins.COPPER, "cells": cells.duplicate(), "v": null, "done": false})
	_lumps = lumps
	_veins_whole = false
	_lump_lock.unlock()
	for cy in range((lo.y * TILE_PX - SEAM_STRAY) >> 8, ((hi.y * TILE_PX + TILE_PX - 1 + SEAM_STRAY) >> 8) + 1):
		for cx in range((lo.x * TILE_PX - SEAM_STRAY) >> 8, ((hi.x * TILE_PX + TILE_PX - 1 + SEAM_STRAY) >> 8) + 1):
			_put_in(_lumps_by_chunk, chunk_key(cx, cy), _lumps.size() - 1)


## Rock that can never be dug: the hill the cave mouth is set into (the way down to the forge must stay), and the
## rim of the land that has been laid out so far (beyond it the next ring is not made yet).
func fixed(x: int, y: int) -> bool:
	var its = own_map(x, y)
	if its != null:
		return its.fixed(x, y)
	if absi(x - mouth.x) <= 4 and y <= mouth.y and y >= mouth.y - 6:
		return true
	for k in keeps:
		if (k as Rect2i).has_point(Vector2i(x, y)):
			return true
	if not lands.is_empty() and inside(x, y) and not _land_at(x, y).is_empty():      # (where another land is to come, or its edge that nobody gets to)
		return true
	return x < region.position.x + 3 or y < region.position.y + 3 or x >= region.end.x - 3 or y >= region.end.y - 3


## The number of the veil over tile (x, y), or -1 if it is not veiled.
func veil_at(x: int, y: int) -> int:
	if x < LOW or y < LOW or x >= END or y >= END:
		return -1
	return int(veil_of.get(key(x, y), -1))


func _addable() -> Array:
	return ADDABLE


## Lifts veil v: its tiles are what they really are again (a tile of it that was dug is too: its wall was only ever
## a veil), and what stood in it stands on the land again. False if there is no such veil or it was lifted already.
func unveil(v: int) -> bool:
	if v < 0 or v >= veils.size() or opened.has(v):
		return false
	var veil: Dictionary = veils[v]
	var tiles: PackedInt32Array = veil["tiles"]
	var was: PackedByteArray = veil["kinds"]
	for n in tiles.size():
		var i := tiles[n]
		kinds[i] = was[n]
		dug.erase(i)
		veil_of.erase(i)
	for t in veil["things"]:
		stamp_thing(t)
	for d in veil["decals"]:
		stamp_decal(d)
	for l in veil["lamps"]:
		stamp_lamp(l)
	for pl in veil["plants"]:
		plants.append(pl)
		_put_in(_plants_by_chunk, chunk_of(int(pl["x"]), int(pl["y"])), pl)
	animals.append_array(veil["animals"])
	opened.append(v)
	return true


## The chunks a veil's tiles are in (keys), for whoever shows the land.
func veil_chunks(v: int) -> Array:
	var out := {}
	for i in (veils[v]["tiles"] as PackedInt32Array):
		var t := tile(i)
		out[chunk_key(t.x >> 4, t.y >> 4)] = true
	return out.keys()


## One number for a thing, from where its foot is (no two things share a foot).
static func thing_key(t: Dictionary) -> int:
	return plant_key(int(t["x"]), int(t["y"]))


## A thing is taken off the land (a pine is felled, a boulder broken up).
func remove_thing(t: Dictionary) -> void:
	var its = own_map(int(t["x"]) >> 4, int(t["y"]) >> 4)
	if its != null:
		its.remove_thing(t)
		return
	lift_thing(t)
	if added.has(t):
		added.erase(t)
	else:
		gone[thing_key(t)] = true
		_taken[thing_key(t)] = t


## ... and this alone, where another map remembers it.
func lift_thing(t: Dictionary) -> void:
	things.erase(t)
	_take_out(_things_by_chunk, chunk_of(int(t["x"]), int(t["y"])), t)


## One number for a plant (a heather bush or a flower), from where its foot is, as for a thing.
static func plant_key(x: int, y: int) -> int:
	return (y + FAR_PX) * ROW_PX + x + FAR_PX


## The foot (map pixels) a thing's or a plant's number is of.
static func foot_of(k: int) -> Vector2i:
	return Vector2i(k % ROW_PX - FAR_PX, k / ROW_PX - FAR_PX)


## The tile, and the chunk, that a place in map pixels lies in. A plain `/ 16` rounds toward zero, so above or left of
## (0, 0) it gives the wrong one: ask these, or shift (`>> 4`, `>> 8`), or `floori` where the place is not whole pixels.
static func tile_at(x: int, y: int) -> Vector2i:
	return Vector2i(x >> 4, y >> 4)


static func chunk_of(x: int, y: int) -> int:
	return (y >> 8) * 1024 + (x >> 8)


func is_picked(x: int, y: int) -> bool:
	return picked.has(plant_key(x, y)) or not tilled.is_empty() and tilled.has(Vector2i(x >> 4, y >> 4))      # (a foot below zero too)


## A plant is gathered: it grows back once the world has been played `regrow` seconds more.
func pick(x: int, y: int, regrow: float) -> void:
	var now := picked.duplicate()
	now[plant_key(x, y)] = snappedf(age + regrow, 0.1)
	picked = now


## The plants whose time has come grow back. Returns their feet, [Vector2i (art pixels)], so the land can be painted.
func grow_back() -> Array:
	var back: Array = []
	for key in picked:
		if float(picked[key]) <= age:
			back.append(key)
	if back.is_empty():
		return []
	var now := picked.duplicate()
	var feet: Array = []
	for key in back:
		now.erase(key)
		feet.append(foot_of(int(key)))
	picked = now
	return feet


## A tree that was felled (taken away with remove_thing) may stand again once the world's `age` reaches `when`.
func regrow_at(t: Dictionary, when: float) -> void:
	var now := regrow.duplicate()
	now[thing_key(t)] = snappedf(when, 0.1)
	regrow = now


## The keys of the felled trees whose time to grow back has come, nearest first in no order (tools.gd asks).
func regrow_due() -> Array:
	var due: Array = []
	for key in regrow:
		if float(regrow[key]) <= age:
			due.append(key)
	return due


## The thing the land was made with under this key that was taken away since ({} if there is none).
func taken(key: int) -> Dictionary:
	return _taken.get(key, {})


## Things the land was made with that were taken away (thing_key -> thing), for whoever dates older saves' trees.
func taken_all() -> Dictionary:
	return _taken


## A felled tree stands again, as it stood when the land was made: no longer gone, no longer waiting. Its stump is
## the caller's to take away. Returns the tree ({} if the key is not one taken away).
func put_back(key: int) -> Dictionary:
	var t: Dictionary = _taken.get(key, {})
	var now := regrow.duplicate()
	now.erase(key)
	regrow = now
	if t.is_empty():
		return {}
	_taken.erase(key)
	gone.erase(key)
	things.append(t)
	_put_in(_things_by_chunk, chunk_of(int(t["x"]), int(t["y"])), t)
	return t


## A thing is put on the land after the map was made (a stump where a pine stood).
func add_thing(t: Dictionary) -> void:
	var its = own_map(int(t["x"]) >> 4, int(t["y"]) >> 4)
	if its != null:
		its.add_thing(t)
		return
	stamp_thing(t)
	added.append(t)


## A thing that belongs to the land but is put there after it is made, on every opening of the world (the Throne
## Room's lanterns): it is not a change, so no save holds it.
func stamp_thing(t: Dictionary) -> void:
	things.append(t)
	_put_in(_things_by_chunk, chunk_of(int(t["x"]), int(t["y"])), t)


## Lantern light put there the same way.
func stamp_lamp(l: Dictionary) -> void:
	lamps.append(l)
	_put_in(_lamps_by_chunk, chunk_of(int(l["x"]), int(l["y"])), l)


## A heather or scrub bush put there the same way.
func stamp_plant(p: Dictionary) -> void:
	plants.append(p)
	_put_in(_plants_by_chunk, chunk_of(int(p["x"]), int(p["y"])), p)


## A flat piece painted into the ground, put there the same way (the Hound Den's trodden snow and paw prints: snow.gd).
func stamp_decal(d: Dictionary) -> void:
	decals.append(d)
	_put_in(_decals_by_chunk, chunk_of(int(d["x"]), int(d["y"])), d)


## What has changed on this land since it was made, as plain values for the world save: the tiles that were dug or
## mined, the things that were taken away and the things that were put there. Always in the same order, so the same
## land gives the same save.
func changes() -> Dictionary:
	var tiles: Array = dug.keys()
	tiles.sort()
	var taken: Array = gone.keys()
	taken.sort()
	var put: Array = []
	for t in added:
		put.append({"n": str(t["n"]), "x": int(t["x"]), "y": int(t["y"]), "f": bool(t.get("f", false))})
	var lifted: Array = opened.duplicate()
	lifted.sort()
	var fell: Array = []
	var at: Array = filled.keys()
	at.sort()
	for i in at:
		fell.append([int(i), int(filled[i])])
	var gathered: Array = []
	var keys: Array = picked.keys()
	keys.sort()
	for k in keys:
		if float(picked[k]) < NEVER:             # (what lies under a small site is worked out each time: sites_plan.gd)
			gathered.append([int(k), float(picked[k])])
	var waits: Array = []
	var trees: Array = regrow.keys()
	trees.sort()
	for k in trees:
		waits.append([int(k), float(regrow[k])])
	var seen: Array = seen_ore.keys()
	seen.sort()
	return {"dug": tiles, "gone": taken, "added": put, "opened": lifted, "filled": fell, "picked": gathered, "regrow": waits, "seen_ore": seen}


## Does to a newly made map what was done to it when it was saved. Call it once, after the map is made (the seams
## are already worked out from the ore the land was made with, so mined ore leaves the rest of its seam where it
## was). What does not fit this land (a tile that is not rock, a thing that is not there) is passed over; returns
## how many changes were passed over, which is 0 for a save of this same land.
func apply_changes(d) -> int:
	var odd := 0
	if not (d is Dictionary):
		return 0
	# The hidden rooms that were found first (version 72), so that what was dug beyond their walls fits.
	if d.get("opened") is Array:
		for v in d["opened"]:
			if not ((v is int or v is float) and unveil(int(v))):
				odd += 1
	if d.get("dug") is Array:
		for v in d["dug"]:
			var i := int(v)
			if (v is int or v is float) and i >= 0 and i < COUNT and rocky(kinds[i]) and not fixed(tile(i).x, tile(i).y):
				kinds[i] = FLOOR
				dug[i] = FLOOR
			else:
				odd += 1
	if d.get("gone") is Array and not (d["gone"] as Array).is_empty():
		var by_key := {}
		for t in things:
			by_key[thing_key(t)] = t
		for v in d["gone"]:
			if (v is int or v is float) and by_key.has(int(v)):
				remove_thing(by_key[int(v)])
			else:
				odd += 1
	# Rock that slid onto open ground (version 74), and the veins that came with it.
	if d.get("filled") is Array:
		var ore := {TIN: [], COPPER: []}
		for v in d["filled"]:
			var ok := v is Array and (v as Array).size() == 2 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float)
			if ok:
				var i := int(v[0])
				var k := int(v[1])
				ok = i >= 0 and i < COUNT and fill(tile(i).x, tile(i).y, k)
				if ok and k != ROCK:
					(ore[k] as Array).append(tile(i))
			if not ok:
				odd += 1
		for k in ore:
			if not (ore[k] as Array).is_empty():
				add_vein(ore[k], k)
	# Plants gathered and not grown back yet (version 84).
	if d.get("picked") is Array:
		var now := {}
		for v in d["picked"]:
			if v is Array and (v as Array).size() == 2 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float) and int(v[0]) >= 0:
				now[int(v[0])] = float(v[1])
			else:
				odd += 1
		picked = now
	# Felled trees waiting to grow back (version 133): only trees that were taken away.
	if d.get("regrow") is Array:
		var now := {}
		for v in d["regrow"]:
			if v is Array and (v as Array).size() == 2 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float) and _taken.has(int(v[0])):
				now[int(v[0])] = float(v[1])
			else:
				odd += 1
		regrow = now
	# Buried ore that somebody has stood near (version 133).
	if d.get("seen_ore") is Array:
		var now := {}
		for v in d["seen_ore"]:
			if (v is int or v is float) and int(v) >= 0 and int(v) < COUNT:
				now[int(v)] = true
			else:
				odd += 1
		seen_ore = now
	if d.get("added") is Array:
		for t in d["added"]:
			if t is Dictionary and t.get("n") is String and str(t["n"]) in _addable() and (t.get("x") is int or t.get("x") is float) and (t.get("y") is int or t.get("y") is float) \
					and inside(int(t["x"]) >> 4, int(t["y"]) >> 4):
				add_thing({"n": str(t["n"]), "x": int(t["x"]), "y": int(t["y"]), "f": bool(t.get("f", false))})
			else:
				odd += 1
	return odd


## Is this pixel of a seam still there? It is while the ore tile it belongs to has not been mined: its own tile if
## that is one of the cluster's, else the cluster's tile nearest to it (a seam strays a few pixels into plain rock).
func vein_shows(v: Dictionary, p: Vector2i) -> bool:
	var t := Vector2i(p.x >> 4, p.y >> 4)
	if not (v["set"] as Dictionary).has(t):
		t = (v["own"] as Dictionary).get(p, t)
	var k := kind(t.x, t.y)
	return k == TIN or k == COPPER


func is_rock(x: int, y: int) -> bool:
	if x < LOW or y < LOW or x >= END or y >= END:
		return true
	var k := kinds[y * ROW + x + ZERO]
	return k == ROCK or k == TIN or k == COPPER


## Can somebody stand here? Rock and water stop you.
func walkable(x: int, y: int) -> bool:
	if x < LOW or y < LOW or x >= END or y >= END:
		return false
	var k := kinds[y * ROW + x + ZERO]
	return k != ROCK and k != TIN and k != COPPER and k != WATER and (thick.is_empty() or thick[y * ROW + x + ZERO] == 0)


# --- Another biome's ground on this sheet (biomes.gd) --------------------------------------------------------------------

## The one of `lands` whose ground tile (x, y) is; {}: the Highlands', or nobody's. (Not a tile outside the whole land.)
func _land_at(x: int, y: int) -> Dictionary:
	for l: Dictionary in lands:
		if (l["shape"].chunks as PackedByteArray)[((y - LOW) >> 4) * (ROW / CHUNK) + ((x - LOW) >> 4)] != 0:
			return l
	return {}


## The map of the biome whose ground tile (x, y) is, once it is in (null: the Highlands, or rock).
func own_map(x: int, y: int) -> RefCounted:
	if lands.is_empty() or not inside(x, y):
		return null
	return _land_at(x, y).get("own")


## The Highlands and the box round every biome.
func all_ground() -> Rect2i:
	return wide if wide.has_area() else region


## A biome will lie on the chunks `shape` gives it, which are rock still.
func make_room(id: String, shape: RefCounted) -> void:
	lands.append({"id": id, "shape": shape, "own": null})
	wide = all_ground().merge(shape.box)
	if thick.is_empty():
		thick.resize(COUNT)


## One row of a biome's own map (`from`, made at the same place) is copied onto this one: `runs`, its own tiles in it (world_shape.gd `runs`).
func lay_row(from: RefCounted, y: int, runs: Array) -> void:
	var its: PackedByteArray = from.kinds
	var shut: PackedByteArray = from.thick
	for run: Vector2i in runs:
		for k in range(key(run.x, y), key(run.y, y)):
			kinds[k] = its[k]
			thick[k] = shut[k]


## All its rows are laid: what stands on it stands on this map too, and from now on it is part of the land.
func let_in(id: String, its: RefCounted) -> void:
	for t: Dictionary in its.things:
		stamp_thing(t)
	for l: Dictionary in lands:
		if l["id"] == id:
			l["own"] = its
	its.above = weakref(self)


## A tile of another biome's ground is not what it was: its own map says so.
func follow(its: RefCounted, i: int) -> void:
	kinds[i] = its.kinds[i]
	thick[i] = its.thick[i]


## Is chunk (cx, cy) another biome's? (Its own view draws it, not the Highlands'. But one right beside the Highlands' is the same hills
## and moor in both, and both draw it: there the one picture gives way to the other.)
func elsewhere(cx: int, cy: int) -> bool:
	return not lands.is_empty() and lands.any(func(l): return l["shape"].apart(cx, cy))


## (No two chunks of the land share a number, below zero either: it is far fewer than 1,024 chunks wide.)
static func chunk_key(cx: int, cy: int) -> int:
	return cy * 1024 + cx


## Sorts everything that stands on the land by the chunk its foot is in, so the
## painter and the view can ask for one chunk's worth.
func index() -> void:
	_things_by_chunk.clear()
	_decals_by_chunk.clear()
	_floor_decals_by_chunk.clear()
	_plants_by_chunk.clear()
	_lamps_by_chunk.clear()
	for pair in [[things, _things_by_chunk], [decals, _decals_by_chunk], [floor_decals, _floor_decals_by_chunk], [lamps, _lamps_by_chunk], [plants, _plants_by_chunk]]:
		for it in pair[0]:
			var key := chunk_of(int(it["x"]), int(it["y"]))
			if not pair[1].has(key):
				pair[1][key] = []
			pair[1][key].append(it)
	index_veins()
	_indexed = true


## Finds every cluster of ore tiles. A cluster is tiles of one ore that touch, corners included. Its seams come from
## the tiles and the seed alone (veins.gd), so they are the same every time; they are worked out when first asked for
## (_lump_finish()). No pixel of a seam lies more than 12 pixels outside its cluster's own tiles (veins.gd), which is
## how a cluster knows which pieces of land its seams could reach.
const SEAM_STRAY := 12

func index_veins() -> void:
	_lumps = []
	_lumps_by_chunk = {}
	_veins_done = []
	_veins_whole = false
	var seen := {}
	for pair in [[TIN, Veins.TIN], [COPPER, Veins.COPPER]]:
		var k: int = pair[0]
		var i := kinds.find(k)
		while i >= 0:
			var start := tile(i)
			if not seen.has(start) and start.x > LOW and start.y > LOW:
				var cells: Array = []
				var stack: Array = [start]
				seen[start] = true
				var lo := start
				var hi := start
				while not stack.is_empty():
					var at: Vector2i = stack.pop_back()
					cells.append(at)
					lo = lo.min(at)
					hi = hi.max(at)
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var to := at + Vector2i(dx, dy)
							if to.x > LOW and to.y > LOW and not seen.has(to) and kind(to.x, to.y) == k:
								seen[to] = true
								stack.append(to)
				_lumps.append({"kind": int(pair[1]), "cells": cells, "v": null, "done": false})
				for cy in range((lo.y * TILE_PX - SEAM_STRAY) >> 8, ((hi.y * TILE_PX + TILE_PX - 1 + SEAM_STRAY) >> 8) + 1):
					for cx in range((lo.x * TILE_PX - SEAM_STRAY) >> 8, ((hi.x * TILE_PX + TILE_PX - 1 + SEAM_STRAY) >> 8) + 1):
						var key := chunk_key(cx, cy)
						if not _lumps_by_chunk.has(key):
							_lumps_by_chunk[key] = []
						_lumps_by_chunk[key].append(_lumps.size() - 1)
			i = kinds.find(k, i + 1)


## Works out one cluster's seams: where its metal is, pixel by pixel.
func _lump_finish(lump: Dictionary) -> void:
	lump["done"] = true
	var cells: Array = lump["cells"]
	var seams := Veins.paths(cells, int(lump["kind"]), seed_value)
	var px: Dictionary = seams["px"]
	if px.is_empty():
		return
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for p: Vector2i in px:
		lo = lo.min(p)
		hi = hi.max(p)
	var box := Rect2i(lo, hi - lo + Vector2i.ONE)
	# Which of the cluster's tiles each pixel belongs to: its own, or for a pixel that strays into plain
	# rock, the nearest (the first of them in the cluster's order, if two are as near).
	var cell_set := {}
	for c: Vector2i in cells:
		cell_set[c] = true
	var own := {}
	for p: Vector2i in px:
		if cell_set.has(Vector2i(p.x >> 4, p.y >> 4)):
			continue
		var best := Vector2i.ZERO
		var best_d := 1 << 30
		for c: Vector2i in cells:
			var ddx := maxi(maxi(c.x * TILE_PX - p.x, p.x - (c.x * TILE_PX + TILE_PX - 1)), 0)
			var ddy := maxi(maxi(c.y * TILE_PX - p.y, p.y - (c.y * TILE_PX + TILE_PX - 1)), 0)
			if ddx * ddx + ddy * ddy < best_d:
				best_d = ddx * ddx + ddy * ddy
				best = c
		own[p] = best
	lump["v"] = {"kind": int(lump["kind"]), "cells": cells, "px": px, "pockets": seams["pockets"], "box": box, "set": cell_set, "own": own}


## The ore clusters with a seam pixel in chunk (cx, cy), tin before copper, each in reading order.
func veins_in(cx: int, cy: int) -> Array:
	var out: Array = []
	_lump_lock.lock()
	for n: int in _lumps_by_chunk.get(chunk_key(cx, cy), []):
		var lump: Dictionary = _lumps[n]
		if not bool(lump["done"]):
			_lump_finish(lump)
		if lump["v"] == null:
			continue
		var box: Rect2i = lump["v"]["box"]
		if cx >= box.position.x >> 8 and cx <= (box.end.x - 1) >> 8 and cy >= box.position.y >> 8 and cy <= (box.end.y - 1) >> 8:
			out.append(lump["v"])
	_lump_lock.unlock()
	return out


func things_in(cx: int, cy: int) -> Array:
	return _things_by_chunk.get(chunk_key(cx, cy), [])


func plants_in(cx: int, cy: int) -> Array:
	return _plants_by_chunk.get(chunk_key(cx, cy), [])


func decals_in(cx: int, cy: int) -> Array:
	return _decals_by_chunk.get(chunk_key(cx, cy), [])


func floor_decals_in(cx: int, cy: int) -> Array:
	return _floor_decals_by_chunk.get(chunk_key(cx, cy), [])


func lamps_in(cx: int, cy: int) -> Array:
	return _lamps_by_chunk.get(chunk_key(cx, cy), [])


## Every tile somebody could walk to from `from` without digging, as a byte per
## tile of the region (1 = reached). Used by the generator's checks and the tests.
##
## It goes a run of tiles at a time: from a tile it marks the whole stretch of walkable ground to its left and right,
## then looks along the rows above and below that stretch for ground it has not been to.
func reach(from: Vector2i) -> PackedByteArray:
	var w := region.size.x
	var h := region.size.y
	var seen := PackedByteArray()
	seen.resize(w * h)
	if not region.has_point(from) or not walkable(from.x, from.y):
		return seen
	var k := kinds
	var x0 := region.position.x
	var y0 := region.position.y
	var stack := PackedInt32Array([(from.y - y0) * w + (from.x - x0)])
	var top := 1
	while top > 0:
		top -= 1
		var at := stack[top]
		if seen[at] == 1:
			continue
		var y := at / w
		var x := at - y * w
		var row_s := y * w
		var row_k := key(x0, y + y0)
		var l := x
		while l > 0:
			var kk := k[row_k + l - 1]
			if (kk >= WATER and kk <= COPPER) or seen[row_s + l - 1] == 1:
				break
			l -= 1
		var r := x
		while r < w - 1:
			var kk := k[row_k + r + 1]
			if (kk >= WATER and kk <= COPPER) or seen[row_s + r + 1] == 1:
				break
			r += 1
		for i in range(row_s + l, row_s + r + 1):
			seen[i] = 1
		for dy in [-1, 1]:
			var ny: int = y + dy
			if ny < 0 or ny >= h:
				continue
			var n_s := ny * w
			var n_k := key(x0, ny + y0)
			var in_run := false
			for i in range(l, r + 1):
				var kk := k[n_k + i]
				if (kk >= WATER and kk <= COPPER) or seen[n_s + i] == 1:
					in_run = false
				elif not in_run:
					in_run = true
					if top < stack.size():
						stack[top] = n_s + i
					else:
						stack.append(n_s + i)
					top += 1
	return seen


func reached(seen: PackedByteArray, x: int, y: int) -> bool:
	if not region.has_point(Vector2i(x, y)):
		return false
	return seen[(y - region.position.y) * region.size.x + (x - region.position.x)] == 1


## How much of the land between two distances from the cave is open, 0 to 1.
func open_share(r0: float, r1: float) -> float:
	var open := 0
	var all := 0
	var lo := r0 * r0
	var hi := r1 * r1
	var far := ceili(r1)
	var k := kinds
	for y in range(maxi(region.position.y, MID - far), mini(region.end.y, MID + far + 1)):
		var dy := (y - MID) * (y - MID)
		var row := key(0, y)
		for x in range(maxi(region.position.x, MID - far), mini(region.end.x, MID + far + 1)):
			var d2 := float((x - MID) * (x - MID) + dy)
			if d2 < lo or d2 > hi:
				continue
			all += 1
			var kk := k[row + x]
			if kk != ROCK and kk != TIN and kk != COPPER:
				open += 1
	return float(open) / float(maxi(all, 1))
