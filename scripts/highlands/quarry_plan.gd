extends RefCounted
## Where the Old Quarry's jobs are on a land (the Game Bible, Highlands doc, "Places and quests", Old Quarry).
##
##   - THE BLASTING JOB (Darren, 2 December 2026): "Split's keepers' shrine is sealed behind a big natural rockfall of
##     a few huge rounded boulders, clearly bigger than rock tiles. No pickaxe breaks it. Old goblin blasting kegs lie
##     around the Quarry, some in camps, some in awkward spots."
##   - THE CELLAR KEY "hangs on an old foreman's hook inside a collapsed hut you dig into, with no hint given."
##
## Nothing here changes how the land is made (world_gen.gd is not touched, `WorldGen.GEN` stays): like the Scrapyard
## (crown_plan.gd) and the Den's snow (snow.gd), the Quarry's new rooms are worked out from the land as it was made and
## cut into it on every opening of the world, before a save's digging is done to it again. So a world saved by an older
## version of the game keeps everything that was dug in it, and gets the shrine, the rockfall, the kegs and the hut.
##
## THE SHRINE (Claude's layout): a way two tiles wide and three long leaves the Quarry's old cut (first choice: its far
## end, away from the cave; else one of its sides) into a room of five tiles by four. The rockfall fills the way's
## first two tiles (two by two: bigger than a rock tile). A chest stands in the room in front of one of the kit's
## standing stones, with a lantern. The rock round the
## way and the room, a tile thick, is locked (`LandMap.keeps`) so nobody digs round the rockfall: the Bible says only that no pickaxe
## breaks the rockfall, and a tunnel past it would be the same thing.
## A land whose cut has no rock for it on any side (never met in the checks' lands) has `ok` false: no rockfall, no
## kegs, and Split lies in the cut as it has since version 110.
##
## THE FOREMAN'S HUT (Claude's layout): a room of three tiles by two inside the rock of the Quarry's north side, behind
## one tile of rock that faces you (so its broken timbers show). The room and that tile are VEILED like the land's
## hidden rooms (LandMap.veils): they are rock until a blasting keg set at the doorway opens it (Darren, 29 December:
## "i think that needs top be a keg job"; a pickaxe did until then, and still does on a land with no kegs).
## Its veil is added after the land's own, so the numbers a save keeps for those stay right.
##
## THE ROOM BEHIND THE ROCKFALL (Darren, 29 December: "room behind rocks has to be hidden", "just a decenmt chest in the
## other keg room"): under a veil of its own until the rockfall breaks (`shut`, called when everything else has been put
## on the land, so its number comes last and no older world's place moves). A chest stands where the Split thread lay;
## Split is the Shale Wyrm's reward now (deep_quarry_plan.gd `split_spot`).
##
## THE KEGS: five (three break the rockfall; Claude's number). Two in the goblins' camp in the middle of the Quarry,
## one at the Quarry's near edge, and two "in awkward spots": in the nearest other open places, 10 to 34 tiles off.
## Everything is worked out the same way every time for the same land. Nothing here is random but by the land's number.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")

const WAY_LONG := 3            # tiles from the cut to the room
const FALL_DEEP := 2           # of which the rockfall fills this many (it is two wide: the way's own width)
const ROOM_DEEP := 5
const ROOM_WIDE := 4
const WALL := 1                # tiles of plain rock round the way and the room: there when the land is made, never dug
const KEGS := 5
const CHEST_ID := 9205               # the room's chest's own number in the world's save (the Deep Quarry's is 9204)
const KEG_NEAR := 10.0         # an "awkward spot" is another open place at least this far from the Quarry's middle (tiles)
const KEG_FAR := 34.0          # and at most this far
const HUT_FAR := 8             # the hut is looked for this many tiles past the Quarry's edge, at most


## The plan for this land: {ok (the shrine and its rockfall fit), cut, dir (Vector2i: the way out of the cut), way
## (its tiles), fall (the rockfall's tiles), room (Rect2i), slab (the tile the Split thread lies on), stone (the
## standing stone's tile), lamp (a lantern's tile), keeps ([Rect2i]), front (map pixels: the middle of the rockfall's
## face on the cut's side), set ([map pixels]: where a keg set against it stands), kegs ([{tile, foot (map pixels),
## where}]), hut ({ok, wall, room (Rect2i), hook (tile), mark (map pixels: where its timbers stand)}), camp (tiles)}.
## {} if the land has no Quarry.
static func make(map: LandMap, chest_plan: Array = [], folk_plan: Dictionary = {}) -> Dictionary:
	if not map.sites.has("quarry") or not (map.sites["quarry"] as Dictionary).has("cut"):
		return {}
	var site: Dictionary = map.sites["quarry"]
	var pocket: Dictionary = map.pockets[int(site["pocket"])]
	var at: Vector2 = pocket["at"]
	var cut: Rect2i = site["cut"]
	var plan := {"ok": false, "cut": cut, "camp": at, "kegs": [], "hut": {"ok": false}, "keeps": []}
	var avoid: Array = []
	for c in chest_plan:
		if c.get("tile") is Vector2i:
			avoid.append(c["tile"])
	for key in ["stone", "pip", "roost"]:
		var f = folk_plan.get(key, {})
		if f is Dictionary and f.get("tile") is Vector2i:
			avoid.append(f["tile"])
	# The way out of the cut: straight on from the way in first, then its two sides; on each side its middle first, then
	# along it either way.
	var away := (at - Vector2(LandMap.MID, LandMap.MID)).normalized()
	var on := Vector2i(1 if away.x > 0.0 else -1, 0) if absf(away.x) > absf(away.y) else Vector2i(0, 1 if away.y > 0.0 else -1)
	var dirs: Array = [on, Vector2i(on.y, on.x), Vector2i(-on.y, -on.x)]
	for dir: Vector2i in dirs:
		var along := cut.size.y if dir.x != 0 else cut.size.x
		var mid := along / 2 - 1
		var offs: Array = [mid]
		for k in range(1, along):
			for o in [mid - k, mid + k]:
				if o >= 0 and o <= along - 2:
					offs.append(o)
		for off: int in offs:
			var first: Vector2i
			if dir.x != 0:
				first = Vector2i(cut.end.x if dir.x > 0 else cut.position.x - 1, cut.position.y + off)
			else:
				first = Vector2i(cut.position.x + off, cut.end.y if dir.y > 0 else cut.position.y - 1)
			var shrine := _shrine(map, first, dir)
			if shrine.is_empty():
				continue
			plan.merge(shrine, true)
			plan["ok"] = true
			break
		if bool(plan["ok"]):
			break
	var c := Vector2i(floori(at.x), floori(at.y))
	var own := _own_ground(map, c, ceili(maxf(float(pocket["rx"]), float(pocket["ry"]))) + HUT_FAR)
	if not bool(plan["ok"]):
		# A cut with open ground on every side (two lands in a hundred and fifty): the way leaves the Quarry's own
		# ground instead, at the spot nearest the cut that has the rock for it.
		var mid := Vector2(cut.position) + Vector2(cut.size) * 0.5
		var tiles: Array = own.keys()
		tiles.sort()
		var best := {}
		var best_d := INF
		for g: Vector2i in tiles:
			var d := (Vector2(g) + Vector2(0.5, 0.5)).distance_to(mid)
			if d >= best_d:
				continue
			for dir: Vector2i in [on, Vector2i(on.y, on.x), Vector2i(-on.y, -on.x), -on]:
				var side := Vector2i(absi(dir.y), absi(dir.x))
				if not own.has(g + side) or map.walkable(g.x + dir.x, g.y + dir.y):
					continue
				var shrine := _shrine(map, g + dir, dir)
				if not shrine.is_empty():
					best = shrine
					best_d = d
					break
		if not best.is_empty():
			plan.merge(best, true)
			plan["ok"] = true
	plan["hut"] = _hut(map, plan, own, avoid)
	if bool(plan["ok"]):
		plan["kegs"] = _kegs(map, plan, pocket, avoid)
		if (plan["kegs"] as Array).size() < 3:
			# (Never met: with fewer than three kegs the rockfall could not be broken, so there is none.)
			plan["ok"] = false
			plan["kegs"] = []
			plan["keeps"] = []
	return plan


## The way and the room that leave open ground at `first` and the tile beside it (across the way), going `dir`, if
## all of it is plain rock that nothing else has a use for, with a tile of plain rock round it. {} if not.
static func _shrine(map: LandMap, first: Vector2i, dir: Vector2i) -> Dictionary:
	var side := Vector2i(absi(dir.y), absi(dir.x))       # across the way
	var way: Array = []
	var fall: Array = []
	for k in WAY_LONG:
		for s in 2:
			var t := first + dir * k + side * s
			way.append(t)
			if k < FALL_DEEP:
				fall.append(t)
	var a := first + dir * WAY_LONG - side
	var b := first + dir * (WAY_LONG + ROOM_DEEP - 1) + side * (ROOM_WIDE - 2)
	var room := Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1)
	var w1 := first + dir * (WAY_LONG - 1) + side
	var way_box := Rect2i(mini(first.x, w1.x), mini(first.y, w1.y), absi(first.x - w1.x) + 1, absi(first.y - w1.y) + 1)
	# The way, the room and a tile round them (but the cut's own side of the way's first tiles) are plain rock: no
	# ore, no hidden room, nothing locked, not the land's rim.
	for box: Rect2i in [way_box.grow(WALL), room.grow(WALL)]:
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var rel := Vector2i(x, y) - first
				if rel.x * dir.x + rel.y * dir.y < 0:
					continue
				if map.kind(x, y) != LandMap.ROCK or map.veil_at(x, y) >= 0 or map.fixed(x, y):
					return {}
				if x < map.region.position.x + 6 or y < map.region.position.y + 6 or x >= map.region.end.x - 6 or y >= map.region.end.y - 6:
					return {}
	# What is locked: the same tiles (the rock on the cut's side beside the way's mouth too, so no corner is dug past).
	var keeps: Array = [way_box.grow(WALL), room.grow(WALL)]
	# In the room (depth counted along the way from the cut, s across it: the way is s 0 and 1, the room s -1 to 2):
	# the slab where the way's line ends, a standing stone by it against rock that faces you, a lantern in a corner.
	var deep := WAY_LONG + ROOM_DEEP
	var slab: Vector2i
	var stone: Vector2i
	var lamp: Vector2i
	if dir.x != 0:
		slab = first + dir * (deep - 2)
		stone = slab + Vector2i(0, -1)                       # (the room's top row, the wall behind it)
		lamp = first + dir * WAY_LONG + Vector2i(0, -1)
	elif dir.y < 0:
		slab = first + dir * (deep - 2)
		stone = slab + Vector2i(0, -1)                       # (the room's back row)
		lamp = first + dir * (deep - 1) + side * 2
	else:
		slab = first + dir * (deep - 2)
		stone = first + dir * WAY_LONG - side                # (the room's top row, beside where the way comes in)
		lamp = first + dir * WAY_LONG + side * 2
	# The rockfall's face on the cut's side, and where a keg set against it stands: in the cut, before the way.
	var mouth := first - dir
	var front := (Vector2(mouth) + Vector2(side) * 0.5 + Vector2(0.5, 0.5) + Vector2(dir) * 0.5) * 16.0
	var set: Array = []
	for s in 2:
		set.append((Vector2(mouth + side * s) + Vector2(0.5, 0.5) + Vector2(dir) * 0.12) * 16.0 + Vector2(0, 3))
	# A lantern beside the rockfall on the cut's side, so the job is seen from across the Quarry (the cut is dark by
	# day): the open tile next to where the kegs are set, either side. (-1, -1) where neither is open.
	var by := Vector2i(-1, -1)
	for t: Vector2i in [mouth + side * 2, mouth - side]:
		if by.x < 0 and map.walkable(t.x, t.y) and map.veil_at(t.x, t.y) < 0:
			by = t
	return {"dir": dir, "way": way, "fall": fall, "room": room, "slab": slab, "stone": stone, "lamp": lamp,
		"keeps": keeps, "front": front, "set": set, "mouth": mouth, "by": by}


## The foreman's hut: a wall of rock that faces you on the Quarry's own ground (`own`), with plain rock behind it for
## a room. Its wall tile is under the room's middle, or under one of its ends where that is all that fits.
static func _hut(map: LandMap, plan: Dictionary, own: Dictionary, avoid: Array) -> Dictionary:
	if own.is_empty():
		return {"ok": false}
	var shut: Array = []
	for k in plan.get("keeps", []):
		shut.append((k as Rect2i).grow(1))
	var cut: Rect2i = plan["cut"]
	var found: Array = []
	var tiles: Array = own.keys()
	tiles.sort()
	for g: Vector2i in tiles:
		var wall := g + Vector2i(0, -1)
		if map.kind(wall.x, wall.y) != LandMap.ROCK or cut.grow(1).has_point(wall):
			continue
		# Open ground to stand on in front of it, two tiles wide at least.
		if not (own.has(g + Vector2i(-1, 0)) or own.has(g + Vector2i(1, 0))):
			continue
		var near := false
		for a in avoid:
			if maxi(absi((a as Vector2i).x - g.x), absi((a as Vector2i).y - g.y)) <= 2:
				near = true
		if near:
			continue
		for shift: int in [0, -1, 1]:
			var room := Rect2i(wall.x - 1 + shift, wall.y - 2, 3, 2)
			var ok := true
			var ring := room.grow(1)
			for y in range(ring.position.y, ring.end.y):
				for x in range(ring.position.x, ring.end.x):
					var t := Vector2i(x, y)
					var inside := room.has_point(t) or t == wall
					if y == wall.y and (x < room.position.x or x >= room.end.x):
						continue          # (the corners below the room: nothing walks through a corner)
					# (The room and its wall are plain rock; the rock round them may hold ore.)
					if not LandMap.rocky(map.kind(x, y)) or (inside and map.kind(x, y) != LandMap.ROCK) or map.veil_at(x, y) >= 0 or map.fixed(x, y):
						ok = false
					for k in shut:
						if (k as Rect2i).has_point(t):
							ok = false
			if ok:
				found.append([wall, room])
				break
	if found.is_empty():
		return {"ok": false}
	# Which of them: by the land's number, so a world's hut is always the same one, and not the same place on every land.
	var pick: Array = found[int(absi(hash(map.seed_value * 31 + 7)) % found.size())]
	var wall: Vector2i = pick[0]
	var room: Rect2i = pick[1]
	return {"ok": true, "wall": wall, "room": room, "hook": Vector2i(wall.x, room.position.y),
		"mark": Vector2(wall.x * 16 + 8, (wall.y + 1) * 16 + 2), "set": Vector2(wall.x * 16 + 8, (wall.y + 1) * 16 + 11)}


## The open ground that can be walked to from tile c without going more than `far` tiles from it: {tile: true}.
static func _own_ground(map: LandMap, c: Vector2i, far: int) -> Dictionary:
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


## Where the kegs lie: [{tile, foot, where}].
static func _kegs(map: LandMap, plan: Dictionary, pocket: Dictionary, avoid_: Array) -> Array:
	var avoid := avoid_.duplicate()
	var hut: Dictionary = plan["hut"]
	if bool(hut.get("ok", false)):
		avoid.append((hut["wall"] as Vector2i) + Vector2i(0, 1))
	var at: Vector2 = pocket["at"]
	var r := maxf(float(pocket["rx"]), float(pocket["ry"]))
	var seen := map.reach(Vector2i(floori(map.spawn.x), floori(map.spawn.y)))
	var out: Array = []
	var put := func(middle: Vector2, want: Vector2, reach: float, where: String) -> bool:
		for need in [9, 6, 4]:
			var t := LootPlan._stand(map, middle, want, reach, need, avoid)
			if t.x < 0 or not map.reached(seen, t.x, t.y):
				continue
			avoid.append(t)
			out.append({"tile": t, "foot": Vector2(t.x * 16 + 8, t.y * 16 + 12), "where": where})
			return true
		return false
	var home := (Vector2(LandMap.MID, LandMap.MID) - at).normalized()
	# The camp's two, either side of its middle; one at the Quarry's near edge, where you come in.
	put.call(at, at + Vector2(-2.5, 1.0), r, "camp")
	put.call(at, at + Vector2(2.5, -1.0), r, "camp")
	put.call(at, at + home * (r - 1.5), r, "edge")
	# Two in the nearest other open places.
	var near: Array = []
	for i in map.pockets.size():
		var p: Dictionary = map.pockets[i]
		if bool(p.get("sealed", false)) or str(p.get("site", "")) != "" or bool(p.get("hidden", false)):
			continue
		var d := (p["at"] as Vector2).distance_to(at)
		if d >= KEG_NEAR and d <= KEG_FAR:
			near.append([d, i])
	near.sort()
	for pair in near:
		if out.size() >= KEGS:
			break
		var p: Dictionary = map.pockets[int(pair[1])]
		put.call(p["at"], p["at"], maxf(float(p["rx"]), float(p["ry"])), "far")
	# (A Quarry with no other place near: the rest lie round its own ground.)
	var turn := 0
	while out.size() < KEGS and turn < 8:
		var a := float(turn) * TAU / 8.0 + 0.4
		put.call(at, at + Vector2(cos(a), sin(a)) * (r - 1.0), r, "edge")
		turn += 1
	return out


## Cuts the way and the room into the land, stands the shrine's stone and lantern, locks the rock round them, and
## veils the foreman's hut. Call it once, right after the land and the plans are made and before a save's changes are
## done to it. Sets the plan's hut "veil" (the number of its veil, -1 without one).
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if plan.is_empty():
		return
	if bool(plan.get("ok", false)):
		for t: Vector2i in plan["way"]:
			map.set_kind(t.x, t.y, LandMap.FLOOR)
		var room: Rect2i = plan["room"]
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				map.set_kind(x, y, LandMap.FLOOR)
		_clear_cut(map, plan["cut"])
		var by: Vector2i = plan.get("by", Vector2i(-1, -1))
		for t in map.things:
			var d := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16) - by
			if by.x >= 0 and (d == Vector2i.ZERO or (str(t.get("n", "")) == "lantern" and maxi(absi(d.x), absi(d.y)) <= 3)):
				by = Vector2i(-1, -1)              # (something stands there, or the land's own lantern lights the place)
		if by.x >= 0:
			map.stamp_thing({"n": "lantern", "x": by.x * 16 + 8, "y": by.y * 16 + 12, "f": false})
			map.stamp_lamp({"x": by.x * 16 + 8, "y": by.y * 16 + 6, "r": 46})
		for k in plan["keeps"]:
			if not map.keeps.has(k):
				map.keeps.append(k)
	var hut: Dictionary = plan["hut"]
	hut["veil"] = -1
	if bool(hut.get("ok", false)):
		var wall: Vector2i = hut["wall"]
		var room: Rect2i = hut["room"]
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
			map.kinds[i] = LandMap.ROCK
			map.veil_of[i] = v
		# (Nothing else lies in it: the hook and its key are quarry.gd's, a barrel would be taken for a keg, and the
		# kit's rubble is still an old picture.)
		var things: Array = []
		map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was, "things": things, "plants": [], "decals": [],
			"lamps": [], "animals": [], "hidden": true, "wall": wall, "hut": true})
		hut["veil"] = v


## Hides the room behind the rockfall, and the way behind the boulders, until they break: rock to the eye and to the
## light, under a veil that takes the number after every other place's. And the hut's doorway is no pickaxe's any more
## where there are kegs to open it. Call it when everything else is on the land, before a save's changes are done to it.
static func shut(map: LandMap, plan: Dictionary) -> void:
	plan["veil"] = -1
	if not bool(plan.get("ok", false)):
		return
	var tiles := PackedInt32Array()
	for t: Vector2i in plan["way"]:
		if not (t in plan["fall"]):
			tiles.append(t.y * LandMap.SIZE + t.x)
	var room: Rect2i = plan["room"]
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			tiles.append(y * LandMap.SIZE + x)
	tiles.sort()
	var was := PackedByteArray()
	var v := map.veils.size()
	for i in tiles:
		was.append(LandMap.FLOOR)
		map.kinds[i] = LandMap.ROCK
		map.veil_of[i] = v
	var stone: Vector2i = plan["stone"]
	var lamp: Vector2i = plan["lamp"]
	map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was, "plants": [], "decals": [], "animals": [],
		"things": [{"n": "stone_1", "x": stone.x * 16 + 8, "y": stone.y * 16 + 14, "f": false}, {"n": "lantern", "x": lamp.x * 16 + 8, "y": lamp.y * 16 + 12, "f": false}],
		"lamps": [{"x": lamp.x * 16 + 8, "y": lamp.y * 16 + 6, "r": 46}], "hidden": true, "wall": (plan["fall"] as Array).back(), "cellar": true})
	plan["veil"] = v
	var hut: Dictionary = plan["hut"]
	if bool(hut.get("ok", false)):
		map.keeps.append(hut["room"])
		map.keeps.append(Rect2i(hut["wall"], Vector2i.ONE))


## An older world whose rockfall was broken before the room had a veil: it is open. After the save's changes.
static func reopen(map: LandMap, plan: Dictionary, save: Dictionary, blasts: int) -> void:
	var q = save.get("quarry")
	if q is Dictionary and int(plan.get("veil", -1)) >= 0 and (q.get("stage") is float or q.get("stage") is int) and int(q["stage"]) >= blasts:
		map.unveil(int(plan["veil"]))


## The chest in the room: what a hidden room's holds.
static func chests(map: LandMap, plan: Dictionary) -> Array:
	if not bool(plan.get("ok", false)):
		return []
	var tile: Vector2i = plan["slab"]
	var c := {"id": CHEST_ID, "pocket": -1, "kind": "hidden", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12), "plain": true}
	c.merge(LootPlan._holds(map.seed_value, CHEST_ID, "hidden", true, 3, true))
	return [c]


## The land's own barrel and rubble in the cut come off it: the barrel would be taken for a blasting keg, and the
## rubble lies where the kegs are set and carried through. Nothing random is drawn and no save knows of it (they were
## scenery nobody could take), so the land is otherwise the same.
static func _clear_cut(map: LandMap, cut: Rect2i) -> void:
	var box := Rect2i(cut.position * 16, cut.size * 16)
	for t in map.things.duplicate():
		if str((t as Dictionary).get("n", "")) in ["barrel", "rubble"] and box.has_point(Vector2i(int(t["x"]), int(t["y"]))):
			map.things.erase(t)
			LandMap._take_out(map._things_by_chunk, map.chunk_key(int(t["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(t["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), t)


## Where the Split thread lies on this land, for finds.gd, before it is known whether the land has a Deep Quarry to hold
## it (`finds.gd` `move`): {"split": its tile} beside the room's chest, or {} (it lies in the cut).
static func find_spots(plan: Dictionary) -> Dictionary:
	if not bool(plan.get("ok", false)):
		return {}
	var dir: Vector2i = plan["dir"]
	return {"split": (plan["slab"] as Vector2i) + Vector2i(absi(dir.y), absi(dir.x))}
