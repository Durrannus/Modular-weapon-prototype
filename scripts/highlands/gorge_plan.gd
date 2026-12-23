extends RefCounted
## Where Echo Gorge's bells hang on a land (the Game Bible, Highlands doc, "Places and quests"): "A long narrow canyon
## where every sound echoes, the keepers' old bronze bells along the walls. The big bell at the entrance plays a short
## tune; ring the gorge's bells in the same order and the sealed alcove at the far end opens." What happens there is
## gorge.gd's.
##
## Nothing here changes how the land is made (world_gen.gd is not touched, `WorldGen.GEN` stays): like the Old Quarry's
## shrine and the Watchpost's cellar it is worked out from the land as it was made and put on it every time the world is
## opened, before a save's digging is done to it again. So an older world keeps everything and gets the bells.
##
## This runs on the thread that lays the land: the map and plain values only, no nodes and no pictures. The same land
## always gives the same plan; the tune and the bells' places come from dice of their own, from the land's number.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")

const BELLS := 4                     # bells along the walls ("Three notes, or four", as the forge remembers it)
const WIDE := 6.2                    # tiles from the gorge's middle line: ground this near it is the gorge's own
const APART := 5.0                   # tiles between two bells
const GREAT_FAR := 9                 # the great bell hangs at most this many steps in from the entrance
const ALCOVE_FAR := 15.0             # the alcove is looked for this near the far end first (tiles) ...
const ALCOVE_LEAST := 9.0            # ... and never this near the great bell
const CHEST_ID := 9201               # its chest's own number in the world's save (crown_plan.gd's begin at its CHEST_ID)


## {ok, at (the place's middle, tiles), entrance, far (tiles), great (the great bell's tile), bells ([{tile, side (-1:
## the rock is on its left, 1: right), size (0 the smallest, highest, to BELLS - 1)}]), tune ([numbers of bells]),
## sleepers (tile the hounds lie round), alcove ({ok, wall, room, chest, slab, lamp, front, mark (map pixels: the
## door's foot), veil}), line ([places along the gorge's middle, tiles]), keeps, clear}. {} if the land has no gorge.
static func make(map: LandMap, chest_plan: Array = [], folk_plan: Dictionary = {}) -> Dictionary:
	if not map.sites.has("gorge") or not map.sites["gorge"].has("pocket"):
		return {}
	var p: Dictionary = map.pockets[int(map.sites["gorge"]["pocket"])]
	if not bool(p.get("glen", false)):
		return {}
	var at: Vector2 = p["at"]
	var plan := {"ok": false, "at": at, "bells": [], "tune": [], "alcove": {"ok": false}, "keeps": [], "clear": [], "line": []}
	var c := Vector2i(floori(at.x), floori(at.y))
	var line := middle_line(p)
	plan["line"] = line.map(func(row): return row[1])
	var all := WatchpostPlan.own_ground(map, c, 26)
	var own := {}
	for t: Vector2i in all:
		if _off(line, t) <= WIDE:
			own[t] = true
	if own.size() < 60:
		return plan
	var tiles: Array = own.keys()
	tiles.sort()
	# The entrance: where the way from the rest of the land comes in, the one nearest the cave. A gorge has one or two.
	var entrance := Vector2i(-1, -1)
	var best_d := INF
	for t: Vector2i in tiles:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if all.has(t + d) and not own.has(t + d):
				var far := Vector2(t).distance_to(Vector2(map.mouth)) - (30.0 if map.kind(t.x, t.y) == LandMap.PATH else 0.0)
				if far < best_d:
					best_d = far
					entrance = t
	if entrance.x < 0:
		entrance = tiles[0]
	plan["entrance"] = entrance
	var steps := _steps(own, entrance)
	var end := entrance
	for t: Vector2i in tiles:
		if int(steps.get(t, -1)) > int(steps[end]):
			end = t
	plan["far"] = end
	var avoid: Array = []
	for ch in chest_plan:
		if ch.get("tile") is Vector2i:
			avoid.append(ch["tile"])
	for key in ["stone", "pip", "roost"]:
		var f = folk_plan.get(key, {})
		if f is Dictionary and f.get("tile") is Vector2i:
			avoid.append(f["tile"])
	var things: Array = []
	for t in map.things:
		var tile := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)
		if own.has(tile):
			things.append([tile, t])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "Echo Gorge's bells"])
	# The great bell: near the entrance, against a wall, clear of the footpath, with a way past it.
	var great := Vector2i(-1, -1)
	var best := INF
	for t: Vector2i in tiles:
		var n := int(steps.get(t, 999))
		if n > GREAT_FAR or not _room(map, own, t, 1) or _busy(avoid, t, 2):
			continue
		var past := _across(own, t)
		if past < 5:
			continue
		var s := absf(float(n) - 5.0) + _to_wall(own, t) * 0.8 + _clutter(things, t, 2) * 1.5 + rng.randf() * 0.4
		if map.kind(t.x, t.y) == LandMap.PATH or map.kind(t.x + 1, t.y) == LandMap.PATH or map.kind(t.x - 1, t.y) == LandMap.PATH:
			s += 6.0
		if s < best:
			best = s
			great = t
	if great.x < 0:
		return plan
	plan["great"] = great
	# The four along the walls: spread from one end of the gorge to the other, left wall and right by turns.
	var wants := [-0.86, -0.4, 0.3, 0.86]
	var side := -1 if rng.randf() < 0.5 else 1
	var sizes := [0, 1, 2, 3]
	_shuffle(sizes, rng)
	var bells: Array = []
	for k in BELLS:
		var pick := {}
		var pick_s := INF
		for t: Vector2i in tiles:
			if not steps.has(t) or map.kind(t.x, t.y) == LandMap.PATH or _busy(avoid, t, 1) or Vector2(t).distance_to(Vector2(great)) < APART:
				continue
			if bells.any(func(b): return Vector2(b["tile"]).distance_to(Vector2(t)) < APART):
				continue
			# Rock right beside it, open ground above, below and on its other side.
			for s: int in [-1, 1]:
				if own.has(t + Vector2i(s, 0)) or not LandMap.rocky(map.kind(t.x + s, t.y)) or not own.has(t + Vector2i(-s, 0)) or not own.has(t + Vector2i(-2 * s, 0)) \
						or not own.has(t + Vector2i(0, -1)) or not own.has(t + Vector2i(0, 1)):
					continue
				var score := absf(_along(line, t) - float(wants[k])) * 17.0 + (0.0 if s == side else 2.5) + _clutter(things, t, 1) * 1.5
				if score < pick_s:
					pick_s = score
					pick = {"tile": t, "side": s, "size": int(sizes[k])}
		if pick.is_empty():
			return plan
		bells.append(pick)
		side = -int(pick["side"])
	plan["bells"] = bells
	# The tune: each bell once, in an order that is not simply the gorge walked from one end to the other.
	var tune := [0, 1, 2, 3]
	for n in 20:
		_shuffle(tune, rng)
		if tune != [0, 1, 2, 3] and tune != [3, 2, 1, 0]:
			break
	plan["tune"] = tune
	# What stood where they go comes off, and the two posts that marked the gorge until it had its bells.
	for t in things:
		var near: bool = str(t[1]["n"]) == "post" or _reaches(great, t[0], 1) or bells.any(func(b): return _reaches(b["tile"], t[0], 0))
		if near:
			(plan["clear"] as Array).append(t[1])
	# The hounds sleep out in the open, half way to the far end, not right by a bell.
	var lie := Vector2i(-1, -1)
	best = INF
	for t: Vector2i in tiles:
		if not steps.has(t) or not _room(map, own, t, 1) or Vector2(t).distance_to(Vector2(great)) < 7.0:
			continue
		var s := absf(float(steps[t]) - float(steps[end]) * 0.6)
		for b in bells:
			s += maxf(0.0, 4.0 - Vector2(b["tile"]).distance_to(Vector2(t))) * 3.0
		if s < best:
			best = s
			lie = t
	plan["sleepers"] = lie if lie.x >= 0 else c
	for t in things:
		if Vector2(t[0]).distance_to(Vector2(plan["sleepers"])) < 3.5 and str(t[1]["n"]) == "rubble" and not (t[1] in plan["clear"]):
			(plan["clear"] as Array).append(t[1])      # (nobody lies down on stones)
	plan["alcove"] = _alcove(map, own, avoid, things, bells, great, end)
	plan["ok"] = bool(plan["alcove"]["ok"])
	if bool(plan["ok"]):
		var room: Rect2i = plan["alcove"]["room"]
		var wall: Vector2i = plan["alcove"]["wall"]
		plan["keeps"] = [room.grow(1), Rect2i(wall.x - 1, wall.y, 3, 1)]
	return plan


## The gorge's middle line, end to end (world_gen.gd's own curve for a glen): [[t from -1 to 1, tile place]].
static func middle_line(p: Dictionary) -> Array:
	var d: Vector2 = p["glen_dir"]
	var across := Vector2(-d.y, d.x).normalized()
	var out: Array = []
	for n in 41:
		var t := -1.0 + 0.05 * float(n)
		out.append([t, (p["at"] as Vector2) + d * t + across * float(p.get("glen_bend", 0.0)) * (t * t - 0.35)])
	return out


static func _off(line: Array, t: Vector2i) -> float:
	var best := INF
	for row in line:
		best = minf(best, (row[1] as Vector2).distance_to(Vector2(t) + Vector2(0.5, 0.5)))
	return best


static func _along(line: Array, t: Vector2i) -> float:
	var best := INF
	var at := 0.0
	for row in line:
		var d := (row[1] as Vector2).distance_squared_to(Vector2(t) + Vector2(0.5, 0.5))
		if d < best:
			best = d
			at = float(row[0])
	return at


static func _steps(own: Dictionary, from: Vector2i) -> Dictionary:
	var steps := {from: 0}
	var todo: Array = [from]
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if own.has(t + d) and not steps.has(t + d):
				steps[t + d] = int(steps[t]) + 1
				todo.append(t + d)
	return steps


## Is all the ground within r tiles of t the gorge's own?
static func _room(_map: LandMap, own: Dictionary, t: Vector2i, r: int) -> bool:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			if not own.has(t + Vector2i(i, j)):
				return false
	return true


## How many open tiles the row through t has, t among them.
static func _across(own: Dictionary, t: Vector2i) -> int:
	var n := 1
	for d: int in [-1, 1]:
		var x := t.x + d
		while own.has(Vector2i(x, t.y)):
			n += 1
			x += d
	return n


static func _to_wall(own: Dictionary, t: Vector2i) -> float:
	for n in range(1, 8):
		if not own.has(t + Vector2i(n, 0)) or not own.has(t + Vector2i(-n, 0)) or not own.has(t + Vector2i(0, -n)):
			return float(n)
	return 8.0


static func _busy(avoid: Array, t: Vector2i, r: int) -> bool:
	return avoid.any(func(a): return _reaches(t, a, r))


static func _reaches(t: Vector2i, other: Vector2i, r: int) -> bool:
	return maxi(absi(other.x - t.x), absi(other.y - t.y)) <= r


static func _clutter(things: Array, t: Vector2i, r: int) -> float:
	return float(things.filter(func(o): return _reaches(t, o[0], r)).size())


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for n in range(a.size() - 1, 0, -1):
		var k := rng.randi_range(0, n)
		var was = a[n]
		a[n] = a[k]
		a[k] = was


## The sealed alcove: a wall of rock that faces you on the gorge's own ground with plain rock behind it, the nearest to
## the far end.
static func _alcove(map: LandMap, own: Dictionary, avoid: Array, things: Array, bells: Array, great: Vector2i, end: Vector2i) -> Dictionary:
	var best := {"ok": false}
	var best_d := INF
	var tiles: Array = own.keys()
	tiles.sort()
	for g: Vector2i in tiles:
		var wall := g + Vector2i(0, -1)
		if map.kind(wall.x, wall.y) != LandMap.ROCK or map.fixed(wall.x, wall.y) or map.veil_at(wall.x, wall.y) >= 0 or not own.has(g + Vector2i(0, 1)):
			continue
		var d := Vector2(g).distance_to(Vector2(end))
		if d > ALCOVE_FAR:
			d += 40.0
		if Vector2(g).distance_to(Vector2(great)) < ALCOVE_LEAST:
			d += 60.0
		# (Sooner with open ground on both sides of the door, and nothing in front of it.)
		for i: int in [-1, 1]:
			if not own.has(g + Vector2i(i, 0)):
				d += 2.0
		d += _clutter(things, g + Vector2i(0, 1), 1) * 2.0
		if d >= best_d or _busy(avoid, g, 1) or bells.any(func(b): return _reaches(b["tile"], g, 1)):
			continue
		for shift: int in [-1, -2, 0, -3]:
			var room := Rect2i(wall.x + shift, wall.y - WatchpostPlan.ROOM.y, WatchpostPlan.ROOM.x, WatchpostPlan.ROOM.y)
			if not WatchpostPlan._plain(map, room, wall):
				continue
			best_d = d
			# The chest at one side of its back, the slab at the other, a lantern in the corner between.
			var left := wall.x - room.position.x >= 2
			best = {"ok": true, "wall": wall, "room": room, "front": g, "veil": -1,
				"chest": Vector2i(room.position.x + (1 if left else 2), room.position.y + 1), "slab": Vector2i(room.position.x + (3 if left else 0), room.position.y + 1),
				"lamp": Vector2i(room.position.x + (0 if left else 3), room.position.y), "mark": Vector2(wall.x * 16 + 8, g.y * 16 + 1)}
			break
	return best


## The alcove's chest, for the end of the land's chest plan (after every other, so no other chest's number moves): the
## best kind there is, as a hidden room's. `unique`: one of the ten places a unique part can lie (the Bible's Loot tab).
static func chests(map: LandMap, plan: Dictionary) -> Array:
	if not bool(plan.get("ok", false)):
		return []
	var tile: Vector2i = plan["alcove"]["chest"]
	var c := {"id": CHEST_ID, "pocket": -1, "kind": "hidden", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12), "unique": "gorge"}
	c.merge(LootPlan._holds(map.seed_value, CHEST_ID, "hidden", true, 2, true))
	return [c]


## What finds.gd lays in the alcove: the Cliffstone Limbs, which lay out in the open by the gorge's cairn until now.
static func find_spots(plan: Dictionary) -> Dictionary:
	return {"cliffstone_limbs": plan["alcove"]["slab"]} if bool(plan.get("ok", false)) else {}


## Puts it on the land: what stood where a bell goes comes off, the alcove is veiled and its rock kept. Once, after the
## plans and the other places' stamps (its veil takes the next number) and before a save's changes.
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if not bool(plan.get("ok", false)):
		return
	for t in plan["clear"]:
		map.things.erase(t)
		LandMap._take_out(map._things_by_chunk, map.chunk_key(int(t["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(t["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), t)
	for k in plan["keeps"]:
		if not map.keeps.has(k):
			map.keeps.append(k)
	var alcove: Dictionary = plan["alcove"]
	var wall: Vector2i = alcove["wall"]
	var room: Rect2i = alcove["room"]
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
	var lamp: Vector2i = alcove["lamp"]
	map.veils.append({"pocket": -1, "pockets": [], "tiles": tiles, "kinds": was,
		"things": [{"n": "lantern", "x": lamp.x * 16 + 8, "y": lamp.y * 16 + 12, "f": false}],
		"plants": [], "decals": [], "lamps": [{"x": lamp.x * 16 + 8, "y": lamp.y * 16 + 6, "r": 46}], "animals": [], "hidden": true, "wall": wall, "cellar": true})
	alcove["veil"] = v
