extends RefCounted
## WHERE THE KEEPERS' WAYSTONES STAND, and what each takes to mend (getting around, the version after 143).
##
## The Game Bible: "Fast travel for every player, not a perk. Old keeper stones found broken and repaired with materials
## you carry; every repaired stone links to all others and to the forge." "Cost rises with distance from the forge, not
## by ring; stones are spread out (no two close)": about 80 tiles apart at least. The first is at the Old Quarry; one
## stands at the Keeper's Watchpost; the last is near Rattlecrown's Scrapyard.
##
## `make` works them out every time a world is opened, after everything else has been put on the land and before a save's
## digging, so no save holds where they are, and older worlds have them too. The Watchpost's own stone (version 46) is
## folk_plan.gd's and folk.gd's: here it is only something to keep clear of, and to price.
##   - The Old Quarry's stands on the Quarry's own ground, on the side you come from.
##   - Every other stands by a named place, in the nearest ordinary open place beside it (never in the place itself, whose
##     ground belongs to its puzzle), the Scrapyard's first, then each named place far enough from all the others.
## Claude's choices: which places have one, that the Quarry's and the Watchpost's may be nearer each other than 80 tiles
## (the Bible puts a stone at both, and they lie 50 to 80 apart), and every cost.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")

const APART := 80.0                # tiles between two stones, at least
const BESIDE := 45.0               # a stone by a named place is at most this far from its middle
const MIDDLE := 130.0              # tiles from the forge: nearer than this a stone takes MID, farther FAR
const WIDE := 26.0                 # the stone's top lies to its right (folk_plan.gd)
const NAMES := {"quarry": "the Old Quarry", "watchpost": "the Keeper's Watchpost", "scrapyard": "the Scrapyard", "gorge": "Echo Gorge",
	"den": "the Hound Den", "cairns": "the Cairn Field", "fault": "the Fault", "roost": "the Slinger Roost"}
const MORE := ["gorge", "den", "cairns", "fault", "roost"]      # asked in this order, after the Quarry's and the Scrapyard's
## What mending takes, by how far out it is (the lab has them).
static var NEAR_COST := {"stone": 10, "tin_bar": 2}
static var MID_COST := {"stone": 20, "tin_bar": 4, "copper_bar": 2}
static var FAR_COST := {"copper_bar": 4}
static var LAST_COST := {"bronze_bar": 2}
const LOCAL := {"den": ["hound_fang", 3]}                      # ... and far out one thing of the place it stands in
const LOCAL_ELSE := ["goat_horn", 1]


## The stones of this land, the Watchpost's aside, nearest the forge first: [{id, name, pocket, tile, foot (map pixels)}].
## `taken` are tiles that are spoken for: chests, finds, stations, the places' own things.
static func make(map: LandMap, folk_plan: Dictionary, taken: Array) -> Array:
	var out: Array = []
	var keep := taken.duplicate()
	var stand: Array = []          # where stones stand already
	var own: Dictionary = folk_plan.get("stone", {})
	if own.get("tile") is Vector2i:
		stand.append(Vector2(own["tile"]))
		keep.append(own["tile"])
	for k in ["pip", "roost"]:
		if (folk_plan.get(k, {}) as Dictionary).get("tile") is Vector2i:
			keep.append(folk_plan[k]["tile"])
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	if map.sites.has("quarry"):
		var pocket := int(map.sites["quarry"]["pocket"])
		var p: Dictionary = map.pockets[pocket]
		var at: Vector2 = p["at"]
		var way := (cave - at).normalized() if at.distance_to(cave) > 0.5 else Vector2.DOWN
		var tile := _spot(map, p, at + way * minf(float(p["rx"]), float(p["ry"])) * 0.6, keep)
		if tile != LandMap.NOWHERE:
			_add(out, stand, keep, "quarry", pocket, tile)
	var named := {}
	for name in map.sites:
		named[int(map.sites[name].get("pocket", -1))] = true
	for id in ["scrapyard"] + MORE:
		if not map.sites.has(id) or int(map.sites[id].get("pocket", -1)) < 0:
			continue
		var middle: Vector2 = map.pockets[int(map.sites[id]["pocket"])]["at"]
		var by: Array = []
		for k in map.pockets.size():
			var p: Dictionary = map.pockets[k]
			var d := (p["at"] as Vector2).distance_to(middle)
			if named.has(k) or bool(p.get("sealed", false)) or d > BESIDE or _near(p["at"], stand):
				continue
			by.append([d, k])
		by.sort_custom(func(a, b): return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
		for pair in by:
			var p: Dictionary = map.pockets[int(pair[1])]
			var tile := _spot(map, p, p["at"], keep)
			if tile != LandMap.NOWHERE and not _near(Vector2(tile), stand):
				_add(out, stand, keep, id, int(pair[1]), tile)
				break
	return out


static func _spot(map: LandMap, p: Dictionary, want: Vector2, keep: Array) -> Vector2i:
	for need in [9, 6]:
		var tile := LootPlan._stand(map, p["at"], want, maxf(float(p["rx"]), float(p["ry"])), need, keep, WIDE)
		if tile != LandMap.NOWHERE and _open(map, tile):
			return tile
	return LandMap.NOWHERE


## Not on rock kept for good, nor under anything hidden: the ground a named place has already spoken for.
static func _open(map: LandMap, t: Vector2i) -> bool:
	return map.walkable(t.x, t.y) and not map.fixed(t.x, t.y) and not map.veil_of.has(LandMap.key(t.x, t.y))


static func _near(at: Vector2, stand: Array) -> bool:
	return stand.any(func(s): return at.distance_to(s) < APART)


static func _add(out: Array, stand: Array, keep: Array, id: String, pocket: int, tile: Vector2i) -> void:
	stand.append(Vector2(tile))
	keep.append(tile)
	out.append({"id": id, "name": NAMES[id], "pocket": pocket, "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)})


## What it takes to mend the stone `id` that stands on this tile: {item: how many}.
static func cost(id: String, tile: Vector2i) -> Dictionary:
	if id == "quarry":
		return NEAR_COST
	if id == "scrapyard":
		return LAST_COST
	if Vector2(tile).distance_to(Vector2(LandMap.MID, LandMap.MID)) < MIDDLE:
		return MID_COST
	var out := FAR_COST.duplicate()
	var local: Array = LOCAL.get(id, LOCAL_ELSE)
	out[local[0]] = int(local[1])
	return out


# --- Paying for it, out of the whole squad's bags ------------------------------------------------

## How many of a thing the squad carries.
static func carried(tools, players: Array, item: String) -> int:
	var n := 0
	if tools != null:
		for i in players.size():
			n += int(tools.bag_of(i).count(item))
	return n


static func enough(tools, players: Array, need: Dictionary) -> bool:
	for item in need:
		if carried(tools, players, str(item)) < int(need[item]):
			return false
	return true


## Takes it, player i's own things first. False (and nothing taken) if the squad has not got it all.
static func pay(tools, players: Array, i: int, need: Dictionary) -> bool:
	if tools == null or not enough(tools, players, need):
		return false
	var order: Array = [i]
	for k in players.size():
		if k != i:
			order.append(k)
	for item in need:
		var left := int(need[item])
		for k in order:
			var bag = tools.bag_of(k)
			var n := mini(int(bag.count(str(item))), left)
			if n > 0:
				bag.take(str(item), n)
				left -= n
	return true


## In words: "10 stone and 2 tin bars".
static func words(need: Dictionary, bag_class, by := " and ") -> String:
	var out: Array = []
	for item in need:
		var n := int(need[item])
		var name: String = bag_class.name_of(str(item)).to_lower()
		out.append("%d %s%s" % [n, name, "" if n == 1 or str(item) == "stone" else "s"])
	if out.size() < 2:
		return "".join(out)
	var last: String = out.pop_back()
	return ", ".join(out) + by + last


## How far along the squad is: "4 of 10 stone, 0 of 2 tin bars".
static func count_words(tools, players: Array, need: Dictionary, bag_class) -> String:
	var out: Array = []
	for item in need:
		out.append("%d of %s" % [mini(carried(tools, players, str(item)), int(need[item])), words({item: need[item]}, bag_class)])
	return ", ".join(out)


## What of it the squad has: "You have 4 stone and 0 tin bars." (The words by the stone already say what it needs.)
static func have_words(tools, players: Array, need: Dictionary, bag_class) -> String:
	var have := {}
	for item in need:
		have[item] = carried(tools, players, str(item))
	return "%s %s." % ["You have" if players.size() < 2 else "The squad has", words(have, bag_class)]
