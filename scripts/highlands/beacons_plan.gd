extends RefCounted
## WHERE THE KEEPERS' BEACONS STAND (the Game Bible, Highlands doc, "Filling the empty stretches"; Darren's pick of 29
## December 2026): cold stone beacons on open ground beside the ways, where the walk from one thing worth remembering to
## the next is longest. What is done with them is beacons.gd's.
##
## Worked out once for a world, after every place is on the land and clear of what the others say is theirs; from then on
## the world's save says where they stand and which are lit. It changes no tile, only takes the bushes off the ground
## (`stamp`), so `WorldGen.GEN` and older worlds stay as they are. It runs on the thread that lays the land: the map and
## plain values only. Every number here is Claude's.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")

const MOST := 6
const APART := 45.0                  # tiles between two of them
const FROM_HOME := 40.0              # tiles from the forge's cave, at least
const WORTH := 30                    # the walk to the nearest thing worth remembering is at least this far (steps)
const BY_WAY := 6                    # a trodden path runs within this many tiles
const GROUND := Rect2i(-2, -2, 5, 4) # what it needs clear, from the tile its foot stands on


## [{tile, lit}]. `g`: what everybody else has (fill_ground.gd `of`); `walks`: long_walks.gd; `kept`: the save's list.
static func make(map: LandMap, g: Dictionary, walks, kept = null) -> Array:
	if kept is Array:
		return _read(map, kept)
	var out: Array = []
	var found: Array = []                # [the walk, tile]
	for y in range(map.region.position.y + 6, map.region.end.y - 6):
		for x in range(map.region.position.x + 6, map.region.end.x - 6):
			var t := Vector2i(x, y)
			if posmod(x * 3 + y * 5, 4) == 0 and walks.walk(t) >= WORTH and walks.walk(t) < walks.FAR and Vector2(t).distance_to(Vector2(map.mouth)) >= FROM_HOME:
				found.append([walks.walk(t), t])
	found.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for f in found:
		if out.size() >= MOST:
			break
		var t: Vector2i = f[1]
		if walks.walk(t) < WORTH or out.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < APART):
			continue
		var r := Rect2i(GROUND.position + t, GROUND.size)
		if SitesPlan._clear(g, r, false) and SitesPlan._wide(map, t) and by_way(map, t, BY_WAY) and SitesPlan._alone(g, r):
			out.append({"tile": t, "lit": false})
			walks.add([t])
	return out


## Does a trodden path run within `far` tiles of `t`?
static func by_way(map: LandMap, t: Vector2i, far: int) -> bool:
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			if map.kind(t.x + x, t.y + y) == LandMap.PATH:
				return true
	return false


static func stamp(map: LandMap, plan: Array) -> void:
	for b in plan:
		SitesPlan._sweep(map, Rect2i((b["tile"] as Vector2i) + Vector2i(-1, -1), Vector2i(3, 2)))


## What the world's save keeps of them: [x, y, 1 if lit].
static func data(plan: Array) -> Array:
	return plan.map(func(b): return [b["tile"].x, b["tile"].y, 1 if b["lit"] else 0])


static func _read(map: LandMap, kept: Array) -> Array:
	var out: Array = []
	for r in kept:
		if r is Array and r.size() == 3 and r.all(func(v): return v is float or v is int) and map.inside(int(r[0]), int(r[1])) and out.size() < MOST * 2:
			out.append({"tile": Vector2i(int(r[0]), int(r[1])), "lit": int(r[2]) == 1})
	return out
