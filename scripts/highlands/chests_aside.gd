extends RefCounted
## NO CHEST STANDS HALF BEHIND SOMETHING (26 December: the AI player's test of 162 saw Cairn Field's chest behind a cairn;
## in 40 lands, 13 had that and 23 a covered chest). loot_plan.gd `_stand` keeps a chest clear of tall things by the first pictures' sizes, and the
## painted cairns, stones and boulders are bigger; and a place stands its own pieces after the chests are dealt.
##
## So once everything else is on the land, a chest whose picture is covered steps aside: to the nearest tile where a chest
## may stand (`_stand`'s own rules), in plain sight and clear of everybody's ground. Only where it stands changes: its
## number, what it holds and whether it was opened are as they were, and nothing else on the land moves, so older worlds
## get it too. The world's save keeps where each one went, so a later game never moves it again and a guest's land is the
## host's. The map and plain values only: it runs on the thread that lays the land (highlands.gd `lay_land`).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WayThrough := preload("res://scripts/highlands/way_through.gd")
const Art := preload("res://scripts/art.gd")

const COVERED := 0.12        # more than this share of its picture behind something, and it steps aside
const DOWN := 220.0          # world units: how far below it a thing may stand whose picture still reaches it
const SIDE := 110.0
const FAR := [2.0, 5.0, 9.0]  # tiles (and two more) it may go at most: a step if it can
const PX := 0.8              # world units to a painted picture's pixel (Art.NEW_PX)


## `shown`: what the places stand themselves ([foot, picture], world units: `piece`). `avoid`: tiles that are somebody's.
## `used`: tiles players have built on (tile -> true). `kept`: what the world's save says (`data`), and then nothing is
## worked out. Returns {a chest's number: the tile it went to}.
static func step(map: LandMap, chest_plan: Array, shown: Array, avoid: Array, used := {}, kept = null) -> Dictionary:
	var out := {}
	if kept is Array:
		for r in kept:
			if r is Array and r.size() == 3 and r.all(func(v): return v is float or v is int) and map.inside(int(r[1]), int(r[2])):
				out[int(r[0])] = Vector2i(int(r[1]), int(r[2]))
	else:
		var others: Array = avoid.duplicate()
		for c in chest_plan:
			others.append(c["tile"])
		for c in chest_plan:
			var t: Vector2i = c["tile"]
			if bool(c.get("hoard", false)) or map.veil_at(t.x, t.y) >= 0 or not map.walkable(t.x, t.y) or _keeps(map, t) or cover(map, t, shown) <= COVERED:
				continue
			var middle := Vector2(t) + Vector2(0.5, 0.5)
			var near: Array = others.filter(func(o): return o != t and maxi(absi(o.x - t.x), absi(o.y - t.y)) < 16)
			var free := func(at: Vector2i) -> bool:
				return not used.has(at) and not _keeps(map, at) and not near.any(func(o): return absi(o.x - at.x) <= 1 and o.y > at.y and o.y <= at.y + 3) \
						and cover(map, at, shown) <= COVERED * 0.5
			for far in FAR:
				var to := LootPlan._stand(map, middle, middle, far, 9, near, 0.0, free)
				if to != LandMap.NOWHERE:
					out[int(c["id"])] = to
					others.append(to)
					break
	for c in chest_plan:
		if out.has(int(c["id"])):
			var t: Vector2i = out[int(c["id"])]
			c["tile"] = t
			c["foot"] = Vector2(t.x * 16 + 8, t.y * 16 + 12)
	return out


## What the world's save keeps of it: [the chest's number, x, y].
static func data(moved: Dictionary) -> Array:
	return moved.keys().map(func(id): return [id, moved[id].x, moved[id].y])


## How much of a chest on tile t would be behind something, 0 to 1.
static func cover(map: LandMap, t: Vector2i, shown: Array) -> float:
	var foot := (Vector2(t) + Vector2(0.5, 0.75)) * 32.0
	var chest: Dictionary = Art.json("loot/chest_new.json").get("chest", {})
	if chest.is_empty():
		return 0.0
	var look := Rect2(foot - Vector2(float(chest["foot"][0]), float(chest["foot"][1])) * PX, Vector2(float(chest["frame"][0]), float(chest["frame"][1])) * PX)
	var all := 0.0
	var span := float(LandMap.CHUNK) * 32.0
	for cy in range(floori(foot.y / span), floori((foot.y + DOWN) / span) + 1):
		for cx in range(floori((foot.x - SIDE) / span), floori((foot.x + SIDE) / span) + 1):
			for th in map.things_in(cx, cy):
				if float(th["y"]) * 2.0 > foot.y:
					all += WayThrough.covers(map, th, look)
	for s in shown:
		if (s[0] as Vector2).y > foot.y:
			all += look.intersection(s[1]).get_area() / look.get_area()
	return minf(all, 1.0)


## A place's own piece: `file` its book, `name` the piece, `foot` where it stands (world units).
static func piece(file: String, name: String, foot: Vector2) -> Array:
	var e: Dictionary = (Art.json(file).get("pieces", {}) as Dictionary).get(name, {})
	if e.is_empty():
		return [foot, Rect2(foot, Vector2.ZERO)]
	return [foot, Rect2(foot - Vector2(float(e["foot"][0]), float(e["foot"][1])) * PX, Vector2(float(e["box"][2]), float(e["box"][3])) * PX)]


static func _keeps(map: LandMap, t: Vector2i) -> bool:
	return map.keeps.any(func(r): return (r as Rect2i).has_point(t))
