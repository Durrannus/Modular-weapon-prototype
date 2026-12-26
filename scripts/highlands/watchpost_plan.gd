extends RefCounted
## Where the Keeper's Watchpost's things are on a land (the Game Bible, Highlands doc, "Places and quests", Keeper's
## Watchpost): the ruined lookout with the keeper's lectern in it, the goblin caravan's camp, the hidden cellar, the way
## the caravan leaves by and the way the keeper's ghost walks. What happens there is watchpost.gd's.
##
## Nothing here changes how the land is made (world_gen.gd is not touched, `WorldGen.GEN` stays): like the Old Quarry's
## shrine (quarry_plan.gd) it is worked out from the land as it was made and put on it every time the world is opened,
## before a save's digging is done to it again. So an older world keeps everything and gets the ruin and the cellar.
##
## THE RUIN (Claude's layout) is five tiles by four with its doorway towards you, on open ground as near the middle of
## the Watchpost as it fits clear of the chest and the waystone, and never so that it shuts a way through. The two old
## posts and the cairn that marked the place until now come off it.
##
## THE CELLAR (Claude's layout): a room of four tiles by three inside the rock, behind one tile of rock that faces
## you, some way from the ruin. The room and that tile are VEILED like the land's hidden rooms (they are rock to look
## at), and the rock round them is locked: "The rock round the cellar is undiggable keeper brickwork." Nobody digs in;
## only its door opens it.
##
## This runs on the thread that lays the land: the map, plain values and one book (`Art.json`, which is locked). The same land
## always gives the same plan; nothing here is random but by the land's number.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WayThrough := preload("res://scripts/highlands/way_through.gd")
const Art := preload("res://scripts/art.gd")

const RUIN := Vector2i(5, 4)         # tiles
const RUIN_FAR := 6                  # its middle is at most this far from the place's (tiles, each way)
const HIDDEN := 4.0                  # it would sooner go this many tiles off than behind the waystone
const ROOM := Vector2i(4, 3)         # the cellar's room
const CELLAR_FAR := 8                # the cellar is looked for this many tiles past the place's edge
const CELLAR_NEAR := 5.0             # and at least this far from the ruin's middle, so there is a walk
const WAY_OUT := 40                  # steps the caravan's way out is long, at most
const WAY_OUT_LEAST := 24            # and at least, where the land has it
## What stops you of the camp's pieces, from their tile's corner, in map pixels (watchpost.gd `_make_camp`).
const CART_BOX := Rect2(-5.0, 4.8, 26.0, 8.0)
const BARREL_BOX := Rect2(2.5, 7.5, 11.0, 4.5)


## {ok (the ruin fits), at (the place's middle, tiles), ruin (Rect2i), solid ([tiles the walls fill]), lectern (map
## pixels: its foot), camp ({name: tile}: fire, cart, banner, barrel, pot; a piece with no room is not there), away
## (tile the caravan leaves by), start (tile the ghost first shows on), cellar ({ok, wall, room, slab, stone, lamp,
## mark (map pixels: the door's foot), front (tile before it), veil}), keeps ([Rect2i]), clear ([things taken off])}.
## {} if the land has no Watchpost.
static func make(map: LandMap, chest_plan: Array = [], folk_plan: Dictionary = {}) -> Dictionary:
	if not map.sites.has("watchpost"):
		return {}
	var pocket: Dictionary = map.pockets[int(map.sites["watchpost"]["pocket"])]
	var at: Vector2 = pocket["at"]
	var plan := {"ok": false, "at": at, "camp": {}, "cellar": {"ok": false}, "keeps": [], "clear": [], "solid": []}
	var avoid: Array = []
	for c in chest_plan:
		if c.get("tile") is Vector2i:
			avoid.append(c["tile"])
	var stone := Vector2i(-1000, -1000)
	for key in ["stone", "pip", "roost"]:
		var f = folk_plan.get(key, {})
		if f is Dictionary and f.get("tile") is Vector2i:
			avoid.append(f["tile"])
			if key == "stone":
				stone = f["tile"]
	var far := ceili(maxf(float(pocket["rx"]), float(pocket["ry"])))
	var c := Vector2i(floori(at.x), floori(at.y))
	var own := own_ground(map, c, far + CELLAR_FAR)
	if own.is_empty():
		return plan
	# What stood there for now: the posts and the cairn (WorldGen._dress_watchpost). Whatever else stands where the
	# ruin goes (a pine, a boulder) comes off too, but the ruin would sooner go where there is nothing.
	var things: Array = []
	for t in map.things:
		var tile := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)
		if maxi(absi(tile.x - c.x), absi(tile.y - c.y)) > far + 3:
			continue
		var name := str(t["n"])
		if name == "post" or (name.begins_with("cairn") and maxi(absi(tile.x - c.x), absi(tile.y - c.y)) <= 3):
			(plan["clear"] as Array).append(t)
		else:
			things.append([tile, t])
	var ruin := _ruin(map, c, own, avoid, things, stone)
	if ruin.size.x > 0:
		plan["ok"] = true
		plan["ruin"] = ruin
		plan["solid"] = solid_tiles(ruin)
		for t in things:
			if _in_the_way(ruin, t[0]):
				(plan["clear"] as Array).append(t[1])
		# (the lectern stands against the back wall, right of the middle: watchpost.gd puts it where the picture does)
		plan["lectern"] = Vector2(ruin.position) * 16.0 + Vector2(48.0, 19.6)
	var middle := Vector2(ruin.position) + Vector2(RUIN) * 0.5 if bool(plan["ok"]) else at
	plan["cellar"] = _cellar(map, own, avoid, ruin, middle)
	if bool((plan["cellar"] as Dictionary)["ok"]):
		var room: Rect2i = plan["cellar"]["room"]
		var wall: Vector2i = plan["cellar"]["wall"]
		plan["keeps"] = [room.grow(1), Rect2i(wall.x - 1, wall.y, 3, 1)]
		avoid.append(plan["cellar"]["front"])
	# The caravan's camp: a fire in front of the doorway, the cart beside it, and the rest round them.
	if bool(plan["ok"]):
		var busy := avoid.duplicate()
		for y in range(ruin.position.y, ruin.end.y):
			for x in range(ruin.position.x, ruin.end.x):
				busy.append(Vector2i(x, y))
		# (nor right beside the waystone, or just before it: it is not to be hidden)
		for y in range(-1, 3):
			for x in range(-1, 2):
				busy.append(stone + Vector2i(x, y))
		var door := Vector2(ruin.position) + Vector2(2.7, 4.0)
		var solids := _solids(ruin, plan["lectern"], chest_plan, stone)
		for piece in [["fire", Vector2(0.0, 2.2)], ["cart", Vector2(4.2, 1.0)], ["banner", Vector2(-3.4, 1.0)], ["barrel", Vector2(3.0, 3.0)], ["pot", Vector2(-2.2, 2.8)]]:
			var box := CART_BOX if str(piece[0]) == "cart" else BARREL_BOX if str(piece[0]) == "barrel" else Rect2()
			var t := _near_free(map, own, door + (piece[1] as Vector2), busy, 9 if str(piece[0]) == "cart" else 7, 5.0, box, solids)
			if t.x < 0 and str(piece[0]) == "cart":
				t = _near_free(map, own, door + (piece[1] as Vector2), busy, 9, 12.0, box, solids)      # (a caravan has its cart: further off, then)
			if t.x >= 0:
				if box.has_area():
					solids.append(Rect2(Vector2(t) * 16.0 + box.position, box.size))
				(plan["camp"] as Dictionary)[str(piece[0])] = t
				for j in range(-1, 2):
					for i in range(-1, 2):
						busy.append(t + Vector2i(i, j))
	plan["away"] = _away(map, c, plan)
	# The ghost is first seen across the place from the cellar's door, so his way goes through the ruin.
	var from := middle
	if bool((plan["cellar"] as Dictionary)["ok"]):
		var d := middle - (Vector2(plan["cellar"]["front"]) + Vector2(0.5, 0.5))
		from = middle + d.normalized() * 5.0
	var shut: Array = plan["solid"]
	var best := c
	var best_d := INF
	var tiles: Array = own.keys()
	tiles.sort()
	for t: Vector2i in tiles:
		var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(from)
		if d < best_d and not (t in shut) and not ruin.has_point(t):
			best = t
			best_d = d
	plan["start"] = best
	return plan


## The tiles of a ruin that its walls fill (what stands in the way of whoever finds a way by the tiles: the enemies).
static func solid_tiles(ruin: Rect2i) -> Array:
	var out: Array = []
	var p := ruin.position
	for x in RUIN.x:
		out.append(p + Vector2i(x, 0))
	for y in range(1, RUIN.y):
		out.append(p + Vector2i(0, y))
		if y != 2:
			out.append(p + Vector2i(RUIN.x - 1, y))      # (the right wall is broken through at its third tile)
	out.append(p + Vector2i(1, RUIN.y - 1))
	return out


## Where the ruin goes: the spot nearest the place's middle whose ground is all open and its own, that keeps clear of
## the chest, the waystone and what grows, and that shuts no way. No size: none fits.
static func _ruin(map: LandMap, c: Vector2i, own: Dictionary, avoid: Array, things: Array, stone := Vector2i(-1000, -1000)) -> Rect2i:
	var best := Rect2i()
	var best_d := INF
	for j in range(-RUIN_FAR, RUIN_FAR + 1):
		for i in range(-RUIN_FAR, RUIN_FAR + 1):
			var r := Rect2i(c + Vector2i(i, j) - Vector2i(2, 2), RUIN)
			var d := Vector2(i, j).length() + (0.4 if j > 0 else 0.0)
			if d >= best_d:
				continue
			var ok := true
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if not own.has(Vector2i(x, y)) or map.kind(x, y) == LandMap.WATER:
						ok = false
				if not ok:
					break
			if not ok:
				continue
			# Room before its doorway.
			for x in range(1, 4):
				for y in 2:
					if not own.has(r.position + Vector2i(x, RUIN.y + y)):
						ok = false
			for t: Vector2i in avoid:
				# (not behind its back wall, where it would not be seen, nor on the way in)
				if r.has_point(t) or (t.x >= r.position.x - 1 and t.x <= r.end.x and t.y >= r.position.y - 2 and t.y < r.position.y) \
						or Rect2i(r.position.x + 1, r.end.y, 3, 2).has_point(t):
					ok = false
				elif r.grow(1).has_point(t):
					d += 1.0
			for t in things:
				if _in_the_way(r, t[0]):
					d += 1.5
			if stone_hides(r, stone):
				d += HIDDEN
			if not ok or d >= best_d or not _open_round(map, r, avoid):
				continue
			best = r
			best_d = d
	return best


## Does the waystone stand right in front of the ruin, as you look at it, so that it covers a corner or the doorway?
## (Its picture is nearly two tiles high and a tile and a half wide.)
static func stone_hides(r: Rect2i, stone: Vector2i) -> bool:
	return stone.y >= r.end.y and stone.y <= r.end.y + 1 and stone.x >= r.position.x - 1 and stone.x <= r.end.x


## Does tile t lie where the ruin stands, or just before its doorway?
static func _in_the_way(r: Rect2i, t: Vector2i) -> bool:
	return r.has_point(t) or Rect2i(r.position.x + 1, r.end.y, 3, 2).has_point(t)


## With the ruin there, can everything that could be walked to round it still be? (Every open tile beside it is
## joined to the others without going far.)
static func _open_round(map: LandMap, r: Rect2i, avoid: Array) -> bool:
	var solid := {}
	for t in avoid:
		solid[t] = true
	for t in solid_tiles(r):
		solid[t] = true
	var ring: Array = []
	var box := r.grow(1)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if not r.has_point(Vector2i(x, y)) and not solid.has(Vector2i(x, y)) and map.walkable(x, y):
				ring.append(Vector2i(x, y))
	if ring.is_empty():
		return false
	var seen := {ring[0]: true}
	var todo: Array = [ring[0]]
	var most := r.grow(5)
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if seen.has(n) or solid.has(n) or not most.has_point(n) or not map.walkable(n.x, n.y):
				continue
			seen[n] = true
			todo.append(n)
	return ring.all(func(t): return seen.has(t))


## The cellar: a wall of rock that faces you on the place's own ground, with plain rock behind it for the room, the
## nearest to the ruin that is not right beside it.
static func _cellar(map: LandMap, own: Dictionary, avoid: Array, ruin: Rect2i, middle: Vector2) -> Dictionary:
	var best := _cellar_at(map, own, avoid, ruin, middle, true)
	return best if bool(best["ok"]) else _cellar_at(map, own, avoid, ruin, middle, false)


## `wide`: with three open tiles before it; else with the one, and the next below (a narrower corner of the place).
static func _cellar_at(map: LandMap, own: Dictionary, avoid: Array, ruin: Rect2i, middle: Vector2, wide: bool) -> Dictionary:
	var best := {"ok": false}
	var best_d := INF
	var tiles: Array = own.keys()
	tiles.sort()
	for g: Vector2i in tiles:
		var wall := g + Vector2i(0, -1)
		if map.kind(wall.x, wall.y) != LandMap.ROCK or map.fixed(wall.x, wall.y) or (ruin.size.x > 0 and ruin.grow(1).has_point(g)):
			continue
		var d := (Vector2(g) + Vector2(0.5, 0.5)).distance_to(middle)
		if d < CELLAR_NEAR:
			d = 40.0 - d                  # (only if nothing else will do)
		if d >= best_d:
			continue
		# Open ground before it, three tiles wide, so the door is seen; nothing standing in front of it.
		if not own.has(g + Vector2i(0, 1)) or (wide and not (own.has(g + Vector2i(-1, 0)) and own.has(g + Vector2i(1, 0)))):
			continue
		if avoid.any(func(a): return maxi(absi((a as Vector2i).x - g.x), absi((a as Vector2i).y - g.y)) <= 1):
			continue
		var fine := false
		var room := Rect2i()
		for shift: int in [-1, -2, 0, -3]:
			room = Rect2i(wall.x + shift, wall.y - ROOM.y, ROOM.x, ROOM.y)
			if _plain(map, room, wall):
				fine = true
				break
		if not fine:
			continue
		best_d = d
		# In the room: the slab with the thread at its far side, one of the keepers' stones behind it, a lantern.
		var slab := Vector2i(room.position.x + 1, room.position.y + 1)
		best = {"ok": true, "wall": wall, "room": room, "slab": slab, "stone": Vector2i(room.position.x + 2, room.position.y),
			"lamp": Vector2i(room.end.x - 1, room.position.y), "front": g, "mark": Vector2(wall.x * 16 + 8, g.y * 16 + 1)}
	return best


## Is the room, its wall tile and a tile round them all plain rock that nothing else has a use for?
static func _plain(map: LandMap, room: Rect2i, wall: Vector2i) -> bool:
	var ring := room.grow(1)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var t := Vector2i(x, y)
			if y == wall.y and (x < wall.x - 1 or x > wall.x + 1):
				if not LandMap.rocky(map.kind(x, y)):
					return false              # (the room's own front wall must be rock all along)
				continue
			if map.kind(x, y) != LandMap.ROCK or map.veil_at(x, y) >= 0 or map.fixed(x, y):
				return false
			if x < map.region.position.x + 5 or y < map.region.position.y + 5 or x >= map.region.end.x - 5 or y >= map.region.end.y - 5:
				return false
	return true


## The open ground that can be walked to from tile c without going more than `far` tiles from it: {tile: true}.
static func own_ground(map: LandMap, c: Vector2i, far: int) -> Dictionary:
	var start := Vector2i(-1, -1)
	for ring in range(0, 4):
		for j in range(-ring, ring + 1):
			for i in range(-ring, ring + 1):
				if start.x < 0 and maxi(absi(i), absi(j)) == ring and map.walkable(c.x + i, c.y + j):
					start = c + Vector2i(i, j)
	if start.x < 0:
		return {}
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var t: Vector2i = stack.pop_back()
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + step
			if seen.has(n) or maxi(absi(n.x - c.x), absi(n.y - c.y)) > far or not map.walkable(n.x, n.y):
				continue
			seen[n] = true
			stack.append(n)
	return seen


## The free tile of the place's own ground nearest to `want` with at least `need` open tiles in the nine round it.
## With a `box` (what stops you of the piece, from its tile's corner) never where it would shut a way (version 151's
## cart did in 2 lands of 26: the Watchpost's one way in lay between it and the rock).
static func _near_free(map: LandMap, own: Dictionary, want: Vector2, busy: Array, need: int, far: float, box := Rect2(), solids: Array = []) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := far
	var tiles: Array = own.keys()
	tiles.sort()
	for t: Vector2i in tiles:
		var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(want)
		if d >= best_d or t in busy or map.kind(t.x, t.y) == LandMap.WATER:
			continue
		var open := 0
		for j in range(-1, 2):
			for i in range(-1, 2):
				if map.walkable(t.x + i, t.y + j):
					open += 1
		var there := Rect2(Vector2(t) * 16.0 + box.position, box.size)
		if open >= need and not (box.has_area() and (WayThrough.shuts(map, there, solids, null, WayThrough.ROOMY) or WayThrough.shuts(map, there, solids))):
			best = t
			best_d = d
	return best


## What stands at the Watchpost and is not one of the map's things, as boxes in map pixels: the ruin's walls, the
## keeper's lectern, the chests and the waystone.
static func _solids(ruin: Rect2i, lectern: Vector2, chest_plan: Array, stone: Vector2i) -> Array:
	var out: Array = [Rect2(lectern - Vector2(9.5, 6.0), Vector2(19.0, 6.0)), Rect2(Vector2(stone) * 16.0 + Vector2(-1.0, 7.0), Vector2(18.0, 5.0))]
	for r in Art.json("watchpost/watchpost.json").get("ruin", {}).get("solid", []):
		out.append(Rect2(Vector2(ruin.position) * 16.0 + Vector2(r[0], r[1]) * 0.4, Vector2(r[2], r[3]) * 0.4))
	for c in chest_plan:
		if c.get("tile") is Vector2i:
			out.append(Rect2(Vector2(c["tile"] as Vector2i) * 16.0 + Vector2(1.0, 8.0), Vector2(14.0, 4.0)))
	return out


## The tile the caravan leaves by and comes back from: along the open ground, as many steps off as the land gives up
## to WAY_OUT, on the Scrapyard's side of the place where there is a choice.
static func _away(map: LandMap, c: Vector2i, plan: Dictionary) -> Vector2i:
	var shut := {}
	for t in plan["solid"]:
		shut[t] = true
	var from := c
	if bool(plan["ok"]):
		from = (plan["ruin"] as Rect2i).position + Vector2i(2, RUIN.y)
	var steps := {from: 0}
	var todo: Array = [from]
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		if int(steps[t]) >= WAY_OUT:
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if steps.has(n) or shut.has(n) or not map.walkable(n.x, n.y):
				continue
			steps[n] = int(steps[t]) + 1
			todo.append(n)
	var yard: Vector2 = map.sites["scrapyard"]["at"] if map.sites.has("scrapyard") else Vector2(from)
	var best := from
	var best_s := -INF
	for t: Vector2i in todo:
		var n := int(steps[t])
		var s := float(mini(n, WAY_OUT)) * 2.0 + (40.0 if n >= WAY_OUT_LEAST else 0.0) - Vector2(t).distance_to(yard) * 0.3
		if s > best_s:
			best = t
			best_s = s
	return best


## Puts it on the land: the old posts and cairn off, the cellar veiled and locked. Call it once, after the plans and
## before a save's changes are done to the land (after quarry_plan.gd's, whose veil has its own number). Sets the
## cellar's "veil" (-1 without one).
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if plan.is_empty():
		return
	if bool(plan["ok"]):
		for t in plan["clear"]:
			map.things.erase(t)
			LandMap._take_out(map._things_by_chunk, map.chunk_key(int(t["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(t["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), t)
		_clear_plants(map, plan["ruin"])
	for k in plan["keeps"]:
		if not map.keeps.has(k):
			map.keeps.append(k)
	var cellar: Dictionary = plan["cellar"]
	cellar["veil"] = -1
	if not bool(cellar.get("ok", false)):
		return
	var wall: Vector2i = cellar["wall"]
	var room: Rect2i = cellar["room"]
	var tiles := PackedInt32Array()
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			tiles.append(y * LandMap.SIZE + x)
	tiles.append(wall.y * LandMap.SIZE + wall.x)
	tiles.sort()
	var was := PackedByteArray()
	var v := map.veils.size()
	for i in tiles:
		was.append(LandMap.FLOOR)
		map.veil_of[i] = v
	var stone: Vector2i = cellar["stone"]
	var lamp: Vector2i = cellar["lamp"]
	map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was,
		"things": [{"n": "stone_1", "x": stone.x * 16 + 8, "y": stone.y * 16 + 14, "f": false}, {"n": "lantern", "x": lamp.x * 16 + 8, "y": lamp.y * 16 + 12, "f": false}],
		"plants": [], "decals": [], "lamps": [{"x": lamp.x * 16 + 8, "y": lamp.y * 16 + 6, "r": 46}], "animals": [], "hidden": true, "wall": wall, "cellar": true})
	cellar["veil"] = v


## Heather and tufts that stood where the ruin's paving is.
static func _clear_plants(map: LandMap, r: Rect2i) -> void:
	var box := Rect2i(r.position * 16, r.size * 16)
	for pl in map.plants.duplicate():
		if box.has_point(Vector2i(int(pl["x"]), int(pl["y"]))):
			map.plants.erase(pl)
			LandMap._take_out(map._plants_by_chunk, map.chunk_key(int(pl["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(pl["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), pl)


## Where the Wider thread lies on this land, for finds.gd: {"wider": its tile} in the cellar, or {} (as before).
static func find_spots(plan: Dictionary) -> Dictionary:
	var cellar: Dictionary = plan.get("cellar", {})
	return {"wider": cellar["slab"]} if bool(cellar.get("ok", false)) else {}
