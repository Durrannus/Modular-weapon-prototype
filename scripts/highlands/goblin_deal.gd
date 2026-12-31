extends RefCounted
## WHO GOES WHERE WHEN THE GOBLINS SPLIT (the Game Bible, Highlands doc, "After he falls: the goblins split"). Darren, 31
## December 2026: "The scrap yard gatehouse is the market now and from the market the world is split into two factions and at the
## other end is the entrance to hollowoak"; "they periodically fight in the middle which you will see when exploring".
##
## So in every world there is a LINE: from the Scrapyard's gate through the cave and on to the far side of the land, whichever way that
## lies on the map. One gang holds all the land on its one hand, the other all of it on the other. The goblins' market stands at its
## near end, in the Scrapyard's Gatehouse (goblin_market.gd), Hollowoak Forest at its far end. The goblins who lived round the
## Scrapyard spread out over all of it. goblin_split.gd asks once, when he falls, and the world keeps the answer (what players have
## built is in it).
##
## Claude's choices:
##   - The big brute's gang (red) has the half that lies more to the left on the map, the old shaman's (blue) the other.
##   - Each king's camp is deep in his own side. The bands go on as they are, each to the nearest of the new camps (one
##     that lives there already stays). Where a world has too few of them for LEAST camps a side, new ones come.
##   - The two camps of each side farthest from its king's never took him for their king, nor anybody for a friend.
##   - Nobody camps in the safe hills, on hound ground, in a place with a name or a waystone, by the market or a
##     way into the forest, or where a player has built. The moor's creatures whose place a camp takes go to a place the goblins left.
##   - The Slinger Roost, the Old Quarry and the Watchpost keep theirs: the old king's own guard, for good. (The elites
##     there carry the Warhorn's pieces.)

const LandMap := preload("res://scripts/highlands/land_map.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const STRIP := 32.0                  # the gangs meet this far to each side of the line (tiles)
const BESIDE := 14.0                 # nobody camps nearer to the line than this
const LEAST := 5                     # camps a gang has at least, its king's one of them
const STUBBORN := 2                  # and of those, how many are nobody's friends, whatever you do
const APART := 24.0                  # tiles between two camps, and from the old guard and the gate, where there is room
const HUB := 30.0                    # nor to the market or a way into the forest than this
const ROOMY := 4.3                   # how wide a camp's place is at least; a king's:
const ROOMY_KING := 5.0
const DEEP := 135.0                  # how far from the line a king would like to be (tiles)
const NEAR := 58.0                   # nobody camps nearer to the cave than this, and a king would like to be so far from it:
const FAR_KING := 110.0
const BRUTE_CAMP := [["brute_king", true], ["goblin", false], ["goblin", false], ["slinger", false], ["slinger", false]]
const SHAMAN_CAMP := [["shaman_king", true], ["scrap_brute", false], ["goblin", false], ["goblin", false], ["slinger", false]]
const MARKET := [["scrap_brute", false], ["goblin", false], ["goblin", false], ["slinger", false], ["slinger", false], ["shaman", false]]
const NEW_CAMP := {"brute": [["scrap_brute", false], ["goblin", false], ["slinger", false], ["slinger", false]],
	"shaman": [["goblin", false], ["goblin", false], ["slinger", false], ["shaman", false]]}


## The goblins a band has more, once they have grown so many steps.
static func more(step: int) -> Array:
	return range(step).map(func(_k): return ["goblin", false])


static func cave() -> Vector2:
	return Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)


## The end of the line the market stands at (tiles): the Scrapyard's gate. A land without one: the bottom of the map.
static func market(map: LandMap) -> Vector2:
	return Vector2(map.sites["scrapyard"]["gate"]) + Vector2(0.5, 0.5) if map.sites.has("scrapyard") else Vector2(cave().x, float(map.region.end.y))


## The line's other end (tiles): where it leaves the land, whichever side of the map that is. The main way into Hollowoak Forest is
## there (Darren, 31 December 2026: "I want it exact opposite to market"), so nobody camps by it, whether the forest is there yet or not.
static func far_end(map: LandMap) -> Vector2:
	var way := along(map)
	var steps := INF
	for k in 2:
		if absf(way[k]) > 0.001:
			steps = minf(steps, ((float(map.region.end[k]) if way[k] > 0.0 else float(map.region.position[k])) - cave()[k]) / way[k])
	return cave() + way * steps


## Which way the line runs: from the market through the cave.
static func along(map: LandMap) -> Vector2:
	return (cave() - market(map)).normalized()


## The way from the line onto its "right" half: to the right on the map, or down it where the line runs from side to side.
static func across(map: LandMap) -> Vector2:
	var way := along(map).orthogonal()
	return way if way.x > 0.01 or absf(way.x) <= 0.01 and way.y > 0.0 else -way


## How far a place (tiles) is from the line: under 0 in its left half, over 0 in its right one.
static func aside(map: LandMap, at: Vector2) -> float:
	return (at - cave()).dot(across(map))


## The bands that are dealt, by their places in the plan: the goblins' open camps on the moor.
static func bands(plan: Array) -> Array:
	return range(plan.size()).filter(func(i):
		var g: Dictionary = plan[i]
		return str(g["what"]) == "goblins" and str(g.get("site", "")) == "" and not g.has("room") and not bool(g.get("horn", false)) \
			and int(g.get("pocket", -1)) >= 0 and not (g["members"] as Array).is_empty())


## The camps after the split: {"camps": [{"band": its place in the plan, or -1 for a new one, "pocket", "side": "brute" or "shaman",
## "king", "stubborn"}], "moved": [[a group of the moor's creatures, its new pocket]]}. `clear`: is this place (tiles, and how far round
## it) free of what players have built and stored? `quiet`: more places like the
## line's two ends, with nobody's camp near them (tiles).
static func deal(map: LandMap, plan: Array, clear: Callable, quiet := []) -> Dictionary:
	var left := bands(plan)
	var places_ := places(map, clear)
	var away: Array = plan.filter(func(g): return str(g.get("site", "")) in ["roost", "quarry", "watchpost", "scrapyard"]).map(func(g): return g["home"])
	var camps: Array = []
	var gang := maxi(ceili(left.size() * 0.5), LEAST)
	var hubs: Array = [market(map), far_end(map)] + quiet
	for part in [-1, 1]:
		var side := "brute" if part < 0 else "shaman"
		var its := places_.filter(func(k): return _part(map, k) == part and _nearest(map.pockets[k]["at"], hubs) >= HUB)
		var seat := _seat(map, its, away)
		if seat < 0:
			continue
		var from := camps.size()
		camps.append({"band": -1, "pocket": seat, "side": side, "king": true, "stubborn": false})
		_spread(map, camps, away, its.filter(func(k): return k != seat), gang - 1, side)
		_harden(map, camps.slice(from))
	settle(map, plan, camps, left)
	return {"camps": camps, "moved": moved(map, plan, camps)}


## The two farthest from their king's camp (the first of `its`) are nobody's friends.
static func _harden(map: LandMap, its: Array) -> void:
	var seat: Vector2 = map.pockets[its[0]["pocket"]]["at"]
	var rest := its.slice(1)
	rest.sort_custom(func(a, b): return seat.distance_to(map.pockets[a["pocket"]]["at"]) > seat.distance_to(map.pockets[b["pocket"]]["at"]))
	for c in rest.slice(0, STUBBORN):
		c["stubborn"] = true


## The places on the moor a camp may take (numbers of `map.pockets`).
static func places(map: LandMap, clear: Callable, roomy := ROOMY) -> Array:
	var stones := (map.sites.values() as Array).map(func(s): return int(s.get("pocket", -1)))
	var snow := Snow.centre(map)
	return range(map.pockets.size()).filter(func(k):
		var p: Dictionary = map.pockets[k]
		var at: Vector2 = p["at"]
		if bool(p.get("sealed", false)) or str(p.get("site", "")) != "" or bool(p.get("gate", false)) or k in stones or at.distance_to(cave()) < NEAR:
			return false
		if minf(float(p["rx"]), float(p["ry"])) < roomy - 1.0 or float(p["rx"]) < roomy:
			return false
		if snow != Vector2.INF and at.distance_to(snow) < Snow.REACH + Snow.HOUNDS_NEAR:
			return false
		return clear.call(at, maxf(float(p["rx"]), float(p["ry"]))))


## Which half a place lies in: -1 the left, 1 the right, 0 on the line.
static func _part(map: LandMap, k: int) -> int:
	var off := aside(map, map.pockets[k]["at"])
	return 0 if absf(off) < BESIDE else int(signf(off))


## A king's place on his side: deep in it, about level with the cave, roomy, and away from the old guard and the gate.
static func _seat(map: LandMap, of: Array, away: Array) -> int:
	var best := -1
	var least := INF
	for k in of:
		var p: Dictionary = map.pockets[k]
		var bad := absf(absf(aside(map, p["at"])) - DEEP) + absf((p["at"] - cave()).dot(along(map))) * 0.6 + (0.0 if minf(float(p["rx"]), float(p["ry"])) >= ROOMY_KING else 40.0) \
			+ maxf(0.0, APART * 1.5 - _nearest(p["at"], away)) * 3.0 + maxf(0.0, FAR_KING - (p["at"] as Vector2).distance_to(cave())) * 1.5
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
		camps.append({"band": -1, "pocket": best, "side": side, "king": false, "stubborn": false})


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
