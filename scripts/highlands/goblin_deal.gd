extends RefCounted
## WHO GOES WHERE WHEN THE GOBLINS SPLIT (the Game Bible, Highlands doc, "After he falls: the goblins split"). Darren, 31
## December 2026: "We will have trader camps mainly in middle of map at top and bottom and each faction goes on the right
## and left and they periodically fight in the middle which you will see when exploring"; "Maybe have the two traders
## outposts favour a faction like if you kill more red faction than blue it makes them friendly vise versa".
##
## So, as the map lies on M, in every world: a traders' outpost straight above the safe hills round the cave and one
## straight below them; one gang holds the land to the left and the other the land to the right. The goblins who lived
## round the Scrapyard spread out over all of it. goblin_split.gd asks once, when he falls, and the world keeps the
## answer (what players have built is in it).
##
## Claude's choices:
##   - Where the Scrapyard lies left or right, that side is the big brute's: he kept the old king's ground. Where it lies
##     above or below, the old shaman has the side the elite shaman's band stood on.
##   - The outpost above leans to the brute's gang, the one below to the shaman's.
##   - Each king's camp is deep in his own side. The bands go on as they are, each to the nearest of the new camps (one
##     that lives there already stays). Where a world has too few of them for LEAST camps a side, new ones come.
##   - Nobody camps in the safe hills, on hound ground, in a place with a name or a waystone, by the Scrapyard's gate,
##     or where a player has built. The moor's creatures whose place a camp takes go to a place the goblins left.
##   - The Slinger Roost, the Old Quarry and the Watchpost keep theirs: the old king's own guard, for good. (The elites
##     there carry the Warhorn's pieces: without them he could never be fought again.)

const LandMap := preload("res://scripts/highlands/land_map.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const STRIP := 32.0                  # the middle strip goes this far to each side of the cave (tiles)
const BESIDE := 10.0                 # no gang camps nearer to it than this
const LEAST := 4                     # camps a gang has at least, its king's one of them
const APART := 24.0                  # tiles between two camps, and from the old guard and the gate, where there is room
const NAMED := 36.0                  # an outpost likes to be this far from any place with a name
const ROOMY := 4.3                   # how wide a camp's place is at least; a king's, and an outpost's:
const ROOMY_KING := 5.0
const DEEP := 135.0                  # how far from the middle a king would like to be (tiles, left or right)
const OUT := 120.0                   # and an outpost (up or down): the gangs meet between it and the safe hills
const NEAR := 58.0                   # nobody camps nearer to the cave than this
const BRUTE_CAMP := [["brute_king", true], ["goblin", false], ["goblin", false], ["slinger", false], ["slinger", false]]
const SHAMAN_CAMP := [["shaman_king", true], ["scrap_brute", false], ["goblin", false], ["goblin", false], ["slinger", false]]
const OUTPOST := [["scrap_brute", false], ["goblin", false], ["goblin", false], ["slinger", false], ["slinger", false], ["shaman", false]]
const NEW_CAMP := {"brute": [["scrap_brute", false], ["goblin", false], ["slinger", false], ["slinger", false]],
	"shaman": [["goblin", false], ["goblin", false], ["slinger", false], ["shaman", false]]}


static func cave() -> Vector2:
	return Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)


## The bands that are dealt, by their places in the plan: the goblins' open camps on the moor.
static func bands(plan: Array) -> Array:
	return range(plan.size()).filter(func(i):
		var g: Dictionary = plan[i]
		return str(g["what"]) == "goblins" and str(g.get("site", "")) == "" and not g.has("room") and not g.has("horn") \
			and int(g.get("pocket", -1)) >= 0 and not (g["members"] as Array).is_empty())


## The camps after the split: {"camps": [{"band": its place in the plan, or -1 for a new one, "pocket", "side": "trade",
## "brute" or "shaman", "king", "leans": the gang an outpost leans to}], "moved": [[a group of the moor's creatures, its new
## pocket]]}. `clear`: is this place (tiles, and how far round it) free of what players have built and stored?
static func deal(map: LandMap, plan: Array, clear: Callable) -> Dictionary:
	var left := bands(plan)
	var free := places(map, clear)
	var away: Array = plan.filter(func(g): return str(g.get("site", "")) in ["roost", "quarry", "watchpost", "scrapyard"]).map(func(g): return g["home"])
	var camps: Array = []
	for up in [true, false]:
		var at := _outpost(map, free, up)
		if at >= 0:
			free.erase(at)
			camps.append({"band": -1, "pocket": at, "side": "trade", "king": false, "leans": "brute" if up else "shaman"})
	var gang := maxi(ceili((left.size() - camps.size()) * 0.5), LEAST)
	var west := brute_west(map, plan)
	for part in ["west", "east"]:
		var side := "brute" if (part == "west") == west else "shaman"
		var its := free.filter(func(k): return _part(map, k) == part)
		var seat := _seat(map, its, away)
		if seat < 0:
			continue
		camps.append({"band": -1, "pocket": seat, "side": side, "king": true, "leans": ""})
		_spread(map, camps, away, its.filter(func(k): return k != seat), gang - 1, side)
	settle(map, plan, camps, left)
	return {"camps": camps, "moved": moved(map, plan, camps)}


## Is the land to the left the big brute's?
static func brute_west(map: LandMap, plan: Array) -> bool:
	var yard: Vector2 = map.sites["scrapyard"]["at"] - cave() if map.sites.has("scrapyard") else Vector2.ZERO
	if absf(yard.x) > absf(yard.y):
		return yard.x < 0.0
	return _old(plan, bands(plan)).x >= cave().x


## The places on the moor a camp may take (numbers of `map.pockets`).
static func places(map: LandMap, clear: Callable) -> Array:
	var stones := (map.sites.values() as Array).map(func(s): return int(s.get("pocket", -1)))
	var snow := Snow.centre(map)
	return range(map.pockets.size()).filter(func(k):
		var p: Dictionary = map.pockets[k]
		var at: Vector2 = p["at"]
		if bool(p.get("sealed", false)) or str(p.get("site", "")) != "" or bool(p.get("gate", false)) or k in stones or at.distance_to(cave()) < NEAR:
			return false
		if minf(float(p["rx"]), float(p["ry"])) < ROOMY - 1.0 or float(p["rx"]) < ROOMY:
			return false
		if snow != Vector2.INF and at.distance_to(snow) < Snow.REACH + Snow.HOUNDS_NEAR:
			return false
		return clear.call(at, maxf(float(p["rx"]), float(p["ry"]))))


## Which part of the map a place lies in: "up" or "down" the middle strip, "west", "east", or "" beside the strip.
static func _part(map: LandMap, k: int) -> String:
	var off: Vector2 = map.pockets[k]["at"] - cave()
	if absf(off.x) <= STRIP:
		return "up" if off.y < 0.0 else "down"
	if absf(off.x) < STRIP + BESIDE:
		return ""
	return "west" if off.x < 0.0 else "east"


## The place of the outpost above (`up`) or below the cave: straight above or below it, roomy, and away from every place with a name.
static func _outpost(map: LandMap, of: Array, up: bool) -> int:
	var named: Array = map.sites.values().map(func(s): return Vector2(s["at"]))
	var best := -1
	var least := INF
	for k in of:
		var p: Dictionary = map.pockets[k]
		var off: Vector2 = p["at"] - cave()
		if (off.y < 0.0) != up or absf(off.x) > absf(off.y):
			continue
		var bad := absf(absf(off.y) - OUT) * 0.7 + absf(off.x) + (0.0 if minf(float(p["rx"]), float(p["ry"])) >= ROOMY_KING else 25.0) \
			+ maxf(0.0, NAMED - _nearest(p["at"], named)) * 2.0
		if bad < least:
			least = bad
			best = k
	return best


## Where the elite shaman's band lives (tiles); failing one, the first band.
static func _old(plan: Array, of: Array) -> Vector2:
	for i in of:
		if (plan[i]["members"] as Array).any(func(m): return str(m[0]) == "shaman" and bool(m[1])):
			return plan[i]["home"]
	return plan[of[0]]["home"] if not of.is_empty() else Vector2.ZERO


## A king's place on his side: deep in it, about level with the cave, roomy, and away from the old guard and the gate.
static func _seat(map: LandMap, of: Array, away: Array) -> int:
	var best := -1
	var least := INF
	for k in of:
		var p: Dictionary = map.pockets[k]
		var off: Vector2 = p["at"] - cave()
		var bad := absf(absf(off.x) - DEEP) + absf(off.y) * 0.6 + (0.0 if minf(float(p["rx"]), float(p["ry"])) >= ROOMY_KING else 40.0) \
			+ maxf(0.0, APART * 1.5 - _nearest(p["at"], away)) * 3.0
		if bad < least:
			least = bad
			best = k
	return best


## `n` more camps of one side, each as far from all the others as there is room for.
static func _spread(map: LandMap, camps: Array, away: Array, of: Array, n: int, side: String) -> void:
	var left := of.duplicate()
	for step in n:
		var best := -1
		var most := -INF
		for k in left:
			var at: Vector2 = map.pockets[k]["at"]
			var gap := _nearest(at, camps.map(func(c): return map.pockets[c["pocket"]]["at"]))
			var guard := _nearest(at, away)
			# (Not so far apart that they all go to the edges: past three times APART farther is no better, and the nearer the better.)
			var worth := minf(gap, APART * 3.0) - maxf(0.0, APART - guard) * 2.0 - at.distance_to(cave()) * 0.15
			if worth > most:
				most = worth
				best = k
		if best < 0:
			return
		left.erase(best)
		camps.append({"band": -1, "pocket": best, "side": side, "king": false, "leans": ""})


static func _nearest(at: Vector2, of: Array) -> float:
	return of.reduce(func(a, b): return minf(a, at.distance_to(b)), 999.0)


## Which band goes to which camp: whoever lives there already stays, the others go to the nearest one still empty.
static func settle(map: LandMap, plan: Array, camps: Array, of: Array) -> void:
	var left := of.duplicate()
	# (The old shaman is the elite shaman of the moor: his band is the one that goes to that king's camp.)
	for c in camps:
		var his: Array = left.filter(func(i): return (plan[i]["members"] as Array).any(func(m): return str(m[0]) == "shaman" and bool(m[1])))
		if c["king"] and c["side"] == "shaman" and not his.is_empty():
			c["band"] = his[0]
			left.erase(his[0])
	for c in camps:
		if c["band"] >= 0:
			continue
		for i in left:
			if int(plan[i]["pocket"]) == c["pocket"]:
				c["band"] = i
				left.erase(i)
				break
	var pairs: Array = []
	for i in left:
		for k in camps.size():
			if camps[k]["band"] < 0:
				pairs.append([(plan[i]["home"] as Vector2).distance_to(map.pockets[camps[k]["pocket"]]["at"]), i, k])
	pairs.sort()
	for row in pairs:
		if camps[row[2]]["band"] < 0 and row[1] in left:
			camps[row[2]]["band"] = row[1]
			left.erase(row[1])


## The moor's creatures out of the camps' places, to those the goblins left (the nearest first).
static func moved(map: LandMap, plan: Array, camps: Array) -> Array:
	var taken := camps.map(func(c): return c["pocket"])
	var empty: Array = bands(plan).map(func(i): return int(plan[i]["pocket"])).filter(func(k): return not k in taken)
	var out: Array = []
	for i in plan.size():
		if str(plan[i]["what"]) != "creatures" or not int(plan[i]["pocket"]) in taken:
			continue
		if empty.is_empty():
			break                            # (they share)
		empty.sort_custom(func(a, b): return (map.pockets[a]["at"] as Vector2).distance_to(plan[i]["home"]) < (map.pockets[b]["at"] as Vector2).distance_to(plan[i]["home"]))
		out.append([i, empty.pop_front()])
	return out
