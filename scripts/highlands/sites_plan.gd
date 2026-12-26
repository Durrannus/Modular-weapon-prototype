extends RefCounted
## WHERE THE MOOR'S SMALL SITES AND ITS STREAMS LIE (the Game Bible, Highlands doc, "Life on the moor": "shepherd's
## bothy, woodcutter's shelter, broken cart, hunter's hide: two or three of each per world, only where they make sense";
## and "little waterfalls and streams across the moor (not by the forge), where early players fill bottles before they
## build a well"). What they are and give is sites.gd's and streams.gd's.
##
## Worked out every time a world is opened, after everything else is on the land and before a save's digging. No tile of
## the land changes (no `WorldGen.GEN`), so older worlds have them too: `stamp` only takes the bushes and loose stones off
## the ground they stand on (never a tree: they look for ground without), as the other places' stamps do, and adds the
## rock a stream comes down to what no pick breaks (`LandMap.keeps`). Where they lie is then written in the world's save ("sites") and
## read back from it: they can never move, whatever is dug, built or added to the game later. A world saved before there
## were any gets them clear of what its players have dug and built.
##
## It runs on the thread that lays the land: the map and plain values only. Its dice are its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Art := preload("res://scripts/art.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const PagesPlan := preload("res://scripts/highlands/pages_plan.gd")

const KINDS := ["hide", "shelter", "bothy", "cart"]      # (the ones that find ground hardest first)
## The ground each needs clear, in tiles from the one its foot stands on (a mirrored one turned over).
const GROUND := {
	"bothy": Rect2i(-3, -4, 7, 6),
	"shelter": Rect2i(-4, -2, 8, 4),
	"cart": Rect2i(-3, -2, 7, 4),
	"hide": Rect2i(-4, -3, 8, 5),
}
const PEN := Rect2i(-1, -3, 6, 5)     # the goat's pen in it, and a tile round it
const FROM := {"bothy": 32.0, "shelter": 26.0, "cart": 26.0, "hide": 40.0}      # tiles from the cave, at least
const APART := 14.0                  # tiles between any two of them ...
const APART_KIND := 36.0             # ... and between two of a kind
const OF_PLACE := 14.0               # tiles from a named place's middle
const OF_CHEST := 6.0
const OF_FOES := 11.0                # tiles from where goblins or hounds live
const OF_MITES := 9.0                # and from an Ore Mites' nest, the streams too
const TREES := 2                     # a woodcutter works where there are trees: this many ...
const TREES_IN := 8.0                # ... within this many tiles
const GOATS_IN := 60.0               # a hunter's hide lies within this of where goats graze (tiles)
const LOOSE := ["boulder_", "gorse_", "bracken_", "juniper_", "reeds_", "cotton_", "bones", "stump"]      # what can be swept off its ground
const CLOSER := 24.0                 # on the smaller form, where fewer than two of a kind found room: this near each other will do, ...
const LESS_ROOMY := 3.0              # ... in open places this wide and deep to the middle
const TRIES := 70                   # spots tried in each of the land's open places
const ROOMY := 4.0                  # ... that is at least this wide and deep to its middle (tiles)
const RUN := 6                       # the ground goes on at least this far each way (a rockslide only shuts narrower ways)

const STREAMS := [5, 7]              # how many a land has
const STREAM_FROM := 40.0            # not by the forge (tiles)
const STREAM_APART := 28.0


## {"sites": [{kind, tile, flip}], "streams": [{tile (at the foot of the fall), shape, flip}]}. `foe_groups`:
## foe_plan.gd's, and the Ore Mites' nests ("what" "mites"); `taken`: tiles that are spoken for; `used`: tiles a save's players have dug or built on; `kept`: the
## world save's own list (null or older: worked out afresh).
static func make(map: LandMap, chest_plan: Array, foe_groups: Array, taken: Array, used: Dictionary, kept = null) -> Dictionary:
	var plan := {"sites": [], "streams": []}
	if kept is Dictionary and _read(map, kept, plan):
		return plan
	var g := {"map": map, "chests": chest_plan, "foes": [], "goats": [], "moor": [], "mites": [], "taken": {}, "used": used, "put": []}
	for f in foe_groups:
		if str(f.get("what", "")) == "mites":
			g["mites"].append(f["home"])
			continue
		if str(f.get("what", "")) == "wildlife":
			if (f["members"] as Array).any(func(m): return str(m[0]) == "goat"):
				g["goats"].append(f["home"])
		elif str(f.get("what", "")) != "creatures" and f.get("home") is Vector2:
			g["foes"].append(f["home"])
		if f.get("home") is Vector2:
			g["moor"].append(Vector2i((f["home"] as Vector2).floor()))
	for t in taken:
		if t is Vector2i:
			g["taken"][t] = true
	_streams(g, plan)
	for kind in KINDS:
		_sites(g, plan, kind)
	if map.form != LandMap.FIRST:
		for kind in KINDS:
			_sites(g, plan, kind, true)
	return plan


## Puts them on the land: their ground cleared, and a stream's rock not to be broken (the fall's own tile, one each side,
## and the row above).
static func stamp(map: LandMap, plan: Dictionary) -> void:
	for s in plan.get("sites", []):
		_sweep(map, ground(s["kind"], s["tile"], s["flip"]))
	for s in plan.get("streams", []):
		var t: Vector2i = s["tile"]
		for u in covered(t, s["shape"], s["flip"]):
			_sweep(map, Rect2i(u, Vector2i.ONE))
		map.keeps.append(Rect2i(t.x - 1, t.y - 2, 3, 2))


## The flowers that grew where something lies now are gone for good: nobody picks one out of a hut's floor. No drift of
## wild plants is painted there either (`LandMap.tidy`). After a save's
## changes, which bring their own picked flowers.
static func trample(map: LandMap, plan: Dictionary) -> void:
	var now := map.picked.duplicate()
	var tidy := map.tidy.duplicate()
	var on: Array = []
	for s in plan.get("sites", []):
		on.append(ground(s["kind"], s["tile"], s["flip"]))
	for s in plan.get("streams", []):
		for t in covered(s["tile"], s["shape"], s["flip"]):
			on.append(Rect2i(t, Vector2i.ONE))
	for r: Rect2i in on:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				tidy[Vector2i(x, y)] = true
				for c in LandGrow.flower_clumps(map, x, y):
					now[LandMap.plant_key(int(c[0]), int(c[1]))] = LandMap.NEVER
	map.picked = now
	map.tidy = tidy


## The ground of all of them for others to keep off (the Forge Sparks' pockets, which lie in the rock beside open ground):
## [tile, how many tiles from it].
static func clear_of(plan: Dictionary) -> Array:
	var out: Array = []
	for s in plan.get("sites", []):
		var r := ground(s["kind"], s["tile"], s["flip"])
		out.append([r.get_center(), float(maxi(r.size.x, r.size.y)) * 0.5 + 4.0])
	for s in plan.get("streams", []):
		out.append([(s["tile"] as Vector2i) - Vector2i(0, 1), 7.0])      # (the rock face the water comes out of)
	return out


## What the world's save keeps: plain numbers.
static func data(plan: Dictionary) -> Dictionary:
	var out := {"sites": [], "streams": []}
	for s in plan.get("sites", []):
		out["sites"].append([s["kind"], s["tile"].x, s["tile"].y, 1 if s["flip"] else 0])
	for s in plan.get("streams", []):
		out["streams"].append([s["shape"], s["tile"].x, s["tile"].y, 1 if s["flip"] else 0])
	return out


static func _read(map: LandMap, from: Dictionary, plan: Dictionary) -> bool:
	if not (from.get("sites") is Array and from.get("streams") is Array):
		return false
	for r in from["sites"]:
		if r is Array and r.size() >= 4 and str(r[0]) in KINDS and map.inside(int(r[1]), int(r[2])):
			plan["sites"].append({"kind": str(r[0]), "tile": Vector2i(int(r[1]), int(r[2])), "flip": int(r[3]) == 1})
	for r in from["streams"]:
		if r is Array and r.size() >= 4 and map.inside(int(r[1]), int(r[2])):
			plan["streams"].append({"shape": clampi(int(r[0]), 0, 2), "tile": Vector2i(int(r[1]), int(r[2])), "flip": int(r[3]) == 1})
	return true


## The tiles a site's ground takes (its rectangle, turned over where it is mirrored).
static func ground(kind: String, tile: Vector2i, flip: bool) -> Rect2i:
	return _turned(GROUND[kind], tile, flip)


static func _turned(r: Rect2i, tile: Vector2i, flip: bool) -> Rect2i:
	if flip:
		r.position.x = -(r.position.x + r.size.x - 1)
	return Rect2i(tile + r.position, r.size)


## The land's open places that are nobody's own, in an order the dice make.
static func _places(g: Dictionary, rng: RandomNumberGenerator, roomy := ROOMY) -> Array:
	var map: LandMap = g["map"]
	# (nearer ones come up more often than far ones, so that some lie where a new player walks)
	var mid := Vector2(map.mouth)
	var named := {}
	for name in map.sites:
		named[int(map.sites[name].get("pocket", -1))] = true
	var out: Array = []
	for k in map.pockets.size():
		var p: Dictionary = map.pockets[k]
		if not named.has(k) and not bool(p.get("sealed", false)) and minf(float(p["rx"]), float(p["ry"])) >= roomy:
			out.append([(p["at"] as Vector2).distance_to(mid) * rng.randf_range(0.35, 1.0), k, p])
	out.sort_custom(func(a, b): return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	return out.map(func(e): return e[2])


static func _in_place(p: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	var at: Vector2 = p["at"]
	return Vector2i((at + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * Vector2(float(p["rx"]), float(p["ry"]))).floor())


## The two or three of a kind. `again`: a second look for the second one, where the first look found less.
static func _sites(g: Dictionary, plan: Dictionary, kind: String, again := false) -> void:
	var map: LandMap = g["map"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "a small site", kind, "again"] if again else [map.seed_value, "a small site", kind])
	var want := 2 if again else 2 + rng.randi() % 2
	var apart := CLOSER if again else APART_KIND
	var got: Array = (plan["sites"] as Array).filter(func(s): return s["kind"] == kind).map(func(s): return s["tile"])
	var mid := Vector2(map.mouth)
	for p in _places(g, rng, LESS_ROOMY if again else ROOMY):
		if got.size() >= want:
			break
		var middle: Vector2 = p["at"]
		if middle.distance_to(mid) < FROM[kind] or got.any(func(o): return Vector2(o).distance_to(middle) < apart):
			continue
		if kind == "hide" and not (g["goats"] as Array).any(func(h): return h.distance_to(middle) < GOATS_IN):
			continue
		if kind == "shelter" and _trees(map, Vector2i(middle), 14.0) < TREES:
			continue
		for n in TRIES * (4 if kind in ["hide", "shelter"] else 2):
			var t := _in_place(p, rng)
			var flip := rng.randf() < 0.5
			if not _clear(g, ground(kind, t, flip), kind == "cart") or not _wide(map, t) or not _alone(g, ground(kind, t, flip)):
				continue
			if kind == "hide" and (g["moor"] as Array).any(func(h): return _turned(PEN, t, flip).has_point(h)):
				continue                 # (nobody else's home is inside the pen)
			if kind == "shelter" and _trees(map, t, 14.0 if again else TREES_IN) < TREES or kind == "cart" and not _on_track(map, t):
				continue
			if not PagesPlan._open_ground(map, t):
				continue
			got.append(t)
			g["put"].append(Vector2(t))
			plan["sites"].append({"kind": kind, "tile": t, "flip": flip})
			break


## The tiles a stream's picture reaches (its book's: art/streams/streams.json).
static func covered(t: Vector2i, shape: int, flip: bool) -> Array:
	return (Art.json("streams/streams.json")["cover"][str(shape)] as Array).map(func(u): return t + Vector2i(-int(u[0]) if flip else int(u[0]), int(u[1])))


## Streams: a face of grey rock that looks at you, with moor below it.
static func _streams(g: Dictionary, plan: Dictionary) -> void:
	var map: LandMap = g["map"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the little streams"])
	var want := rng.randi_range(STREAMS[0], STREAMS[1])
	var mid := Vector2(map.mouth)
	var got: Array = []
	for p in _places(g, rng, 3.0):
		if got.size() >= want:
			break
		var middle: Vector2 = p["at"]
		if middle.distance_to(mid) < STREAM_FROM or got.any(func(o): return Vector2(o).distance_to(middle) < STREAM_APART):
			continue
		var first := rng.randi() % 6
		# (each way down from the rocks at its top, the middle of the place first, and each shape either way round)
		var found := false
		for n in range(0, int(p["rx"]) + 2):
			for side in ([1, -1] if n > 0 else [1]):
				var t := Vector2i(floori(middle.x) + n * side, floori(middle.y))
				while map.walkable(t.x, t.y) and floori(middle.y) - t.y < 20:
					t.y -= 1
				t.y += 1
				if t.y > floori(middle.y) or not _face(g, t) or not _alone(g, Rect2i(t.x - 2, t.y, 5, 5), false):
					continue
				for k in 6:
					var shape := (first + k) % 3
					var flip := (first + k) >= 6 != (first >= 3)
					var on := covered(t, shape, flip)
					if on.all(func(u): return _clear(g, Rect2i(u, Vector2i.ONE), false)) and PagesPlan._open_ground(map, t + Vector2i(0, 3)):
						got.append(t)
						g["put"].append(Vector2(t) + Vector2(0, 2))
						plan["streams"].append({"tile": t, "shape": shape, "flip": flip})
						found = true
						break
				if found:
					break
			if found:
				break


## Plain grey rock behind the fall: three wide and three deep, none of it ore, granite or
## anybody's.
static func _face(g: Dictionary, t: Vector2i) -> bool:
	var map: LandMap = g["map"]
	for j in range(1, 4):
		var half := 1
		for i in range(-half, half + 1):
			var u := t + Vector2i(i, -j)
			if not map.inside(u.x, u.y) or map.kind(u.x, u.y) != LandMap.ROCK or map.veil_at(u.x, u.y) >= 0 or map.is_granite(u.x, u.y) or g["used"].has(u):
				return false
	for r: Rect2i in map.keeps:
		if r.intersects(Rect2i(t.x - 1, t.y - 3, 3, 3)):
			return false
	return true


## Is all of `r` open moor (grass, scrub, heath; tracks too where `tracks`) with nothing on it that stays?
static func _clear(g: Dictionary, r: Rect2i, tracks: bool) -> bool:
	var map: LandMap = g["map"]
	if not map.region.grow(-5).encloses(r):
		return false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var k := map.kind(x, y)
			if not (k == LandMap.GRASS or k == LandMap.SCRUB or k == LandMap.HEATH or (tracks and k == LandMap.PATH)):
				return false
			var t := Vector2i(x, y)
			if g["used"].has(t) or g["taken"].has(t) or map.veil_at(x, y) >= 0:
				return false
	return _no_trees(map, r)


## Is `r` away from everybody else's: the named places, chests, what is spoken for, the rock nobody breaks, each other,
## the snow; and (`calm`) from where goblins and hounds live?
static func _alone(g: Dictionary, r: Rect2i, calm := true) -> bool:
	var map: LandMap = g["map"]
	var c := Vector2(r.position) + Vector2(r.size) * 0.5
	for name in map.sites:
		if (map.sites[name]["at"] as Vector2).distance_to(c) < OF_PLACE:
			return false
	for t: Vector2i in g["taken"]:
		if r.grow(3).has_point(t):
			return false
	for ch in g["chests"]:
		if ch.get("tile") is Vector2i and Vector2(ch["tile"]).distance_to(c) < OF_CHEST:
			return false
	for h: Vector2 in g["foes"]:
		if calm and h.distance_to(c) < OF_FOES:
			return false
	for h: Vector2 in g["mites"]:
		if h.distance_to(c) < OF_MITES:
			return false
	for o: Vector2 in g["put"]:
		if o.distance_to(c) < APART:
			return false
	for k: Rect2i in map.keeps:
		if r.grow(2).intersects(k):
			return false
	if Snow.depth(map, c.x, c.y) > -1.0 or Snow.depth(map, float(r.position.x), float(r.position.y)) > -1.0 or Snow.depth(map, float(r.end.x), float(r.end.y)) > -1.0:
		return false
	for a in map.animals:
		if r.grow(1).has_point(Vector2i(int(a["x"]) / 16, int(a["y"]) / 16)):
			return false                 # (a cow or a crow of the moor's starts out here)
	return true


## Nothing on it that stays: a lantern, a cairn, a tree with its foot there or its crown hanging over it from just below.
## (What is loose is swept off.)
static func _no_trees(map: LandMap, r: Rect2i) -> bool:
	var px := Rect2(Vector2(r.position) * 16.0, Vector2(r.size) * 16.0)
	var span := float(LandMap.CHUNK * 16)
	for cy in range(floori((px.position.y - 40.0) / span), floori((px.end.y + 60.0) / span) + 1):
		for cx in range(floori((px.position.x - 40.0) / span), floori((px.end.x + 40.0) / span) + 1):
			for th in map.things_in(cx, cy):
				var name := str(th["n"])
				if not _loose(name) and px.grow_individual(12.0, 8.0, 12.0, 34.0 if _is_tree(name) else 12.0).has_point(Vector2(th["x"], th["y"])):
					return false
	return true


## The bushes, plants and loose stones are taken off `r` (as the other places' stamps do it: no save holds this).
static func _sweep(map: LandMap, r: Rect2i) -> void:
	var px := Rect2(Vector2(r.position) * 16.0, Vector2(r.size) * 16.0).grow_individual(6.0, 2.0, 6.0, 20.0)
	for pair in [[map.things, map._things_by_chunk, false], [map.plants, map._plants_by_chunk, true]]:
		for it in (pair[0] as Array).filter(func(o): return px.has_point(Vector2(o["x"], o["y"])) and (bool(pair[2]) or _loose(str(o["n"])))):
			(pair[0] as Array).erase(it)
			LandMap._take_out(pair[1], map.chunk_key(int(it["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(it["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), it)


static func _loose(name: String) -> bool:
	return LOOSE.any(func(n): return name.begins_with(n))


static func _is_tree(name: String) -> bool:
	return (name.begins_with("pine_") and not name.begins_with("pine_stump")) or name.begins_with("rowan")


static func _trees(map: LandMap, t: Vector2i, within := TREES_IN) -> int:
	var at := Vector2(t.x * 16 + 8, t.y * 16 + 8)
	var span := float(LandMap.CHUNK * 16)
	var c := Vector2i((at / span).floor())
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for th in map.things_in(c.x + dx, c.y + dy):
				if _is_tree(str(th["n"])) and Vector2(th["x"], th["y"]).distance_to(at) < within * 16.0:
					n += 1
	return n


## A cart lies half on its track: some of the track under it or right before it, and grass as well.
static func _on_track(map: LandMap, t: Vector2i) -> bool:
	var n := 0
	for j in range(0, 2):
		for i in range(-2, 3):
			n += int(map.kind(t.x + i, t.y + j) == LandMap.PATH)
	return n >= 3 and map.kind(t.x, t.y - 1) != LandMap.PATH


## The ground goes on either way across and up and down (nothing here can come to stand in a narrow way through).
static func _wide(map: LandMap, t: Vector2i) -> bool:
	for along: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var n := 1
		for side in [1, -1]:
			var u: Vector2i = t + along * side
			while n < RUN and map.walkable(u.x, u.y):
				n += 1
				u += along * side
		if n < RUN:
			return false
	return true
