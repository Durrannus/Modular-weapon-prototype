extends RefCounted
## How a world save counts its tiles, and an older one brought up to date (README, "Joining the forest to the world, step
## two").
##
## Tiles, and the feet of trees and plants, are saved as numbers (LandMap.key, LandMap.plant_key). Those numbers changed
## when the land grew past the Highlands, so a save says which way it counts: "count": 2. One that says nothing counts the
## first way: a tile was y * 768 + x, a foot y * 16384 + x. Everything else in a save is written as x and y, and was never
## touched. The seen land has a box of its own (charts.gd).
##
## On opening, and only then: `bring_up`. Both computers of an online game are handed the same save and do the same.
##
## IF THE NUMBERS EVER CHANGE AGAIN: raise NOW and Save.WORLD_FORMAT, freeze the sums of today here as `_tile_2` and
## `_foot_2`, and turn each older count into x and y with its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")

const NOW := 2
const FIRST_ROW := 768            # the first way's tiles in a row ...
const FIRST_ROW_PX := 16384       # ... and its number for a step of one map pixel down

## What a world save holds as numbers: plain lists of tiles, lists of [tile, ...], of feet, and of [foot, ...].
const TILES := ["dug", "seen_ore"]
const TILE_ROWS := ["filled"]
const FEET := ["gone"]
const FOOT_ROWS := ["picked", "regrow"]


## The save counts as the game does now (it is changed where it is). A save of a newer kind is never opened (Save.read).
static func bring_up(save: Dictionary) -> void:
	if count_of(save) >= NOW:
		return
	for k: String in TILES:
		if save.get(k) is Array:
			save[k] = _plain(save[k], _tile)
	for k: String in FEET:
		if save.get(k) is Array:
			save[k] = _plain(save[k], _foot)
	for k: String in TILE_ROWS:
		if save.get(k) is Array:
			save[k] = _rows(save[k], _tile)
	for k: String in FOOT_ROWS:
		if save.get(k) is Array:
			save[k] = _rows(save[k], _foot)
	# The Hound Den's maze: every place and way of it a list of tiles.
	if save.get("den_maze") is Dictionary:
		var maze: Dictionary = (save["den_maze"] as Dictionary).duplicate()
		for part: String in ["places", "ways"]:
			if maze.get(part) is Dictionary:
				var lists := {}
				for name in maze[part]:
					lists[name] = _plain(maze[part][name], _tile) if maze[part][name] is Array else maze[part][name]
				maze[part] = lists
		if maze.get("theirs") is Array:
			maze["theirs"] = _plain(maze["theirs"], _tile)
		save["den_maze"] = maze
	save["count"] = NOW


static func count_of(save: Dictionary) -> int:
	var said = save.get("count", 1)
	return int(said) if said is float or said is int else 1


## (What is no number stays as it is: whoever reads the list passes over it, as before.)
static func _plain(list: Array, by: Callable) -> Array:
	return list.map(func(v): return by.call(int(v)) if v is float or v is int else v)


static func _rows(list: Array, by: Callable) -> Array:
	return list.map(func(r): return [by.call(int(r[0]))] + (r as Array).slice(1) if r is Array and not r.is_empty() and (r[0] is float or r[0] is int) else r)


static func _tile(n: int) -> int:
	return LandMap.key(n % FIRST_ROW, n / FIRST_ROW) if n >= 0 and n < FIRST_ROW * FIRST_ROW else -1


static func _foot(n: int) -> int:
	return LandMap.plant_key(n % FIRST_ROW_PX, n / FIRST_ROW_PX) if n >= 0 else -1
