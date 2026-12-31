extends RefCounted
## WHO GOES WHERE WHEN THE GOBLINS SPLIT (the Game Bible, Highlands doc, "After he falls: the goblins split"). Darren, 31
## December 2026: "split the factions 50/50 making the trading hub at the center of the line"; "And the hollowoak opposite
## to the market on other end of line"; "they periodically fight in the middle which you will see when exploring".
##
## So, as the map lies on M, in every world: a line straight up and down through the cave. One gang holds all the land to its
## left and the other all the land to its right. Hollowoak Forest lies at its top end, the goblins' market at its bottom end.
## The goblins who lived round the Scrapyard spread out over all of it. goblin_split.gd asks once, when he falls, and the
## world keeps the answer (what players have built is in it).
##
## Claude's choices:
##   - Where the Scrapyard lies left or right, that side is the big brute's: he kept the old king's ground. Where it lies
##     above or below, the old shaman has the side the elite shaman's band stood on.
##   - Each king's camp is deep in his own side. The bands go on as they are, each to the nearest of the new camps (one
##     that lives there already stays). Where a world has too few of them for LEAST camps a side, new ones come.
##   - The two camps of each side farthest from its king's never took him for their king, nor anybody for a friend.
##   - The market has the place nearest the line's bottom end that has room for its stalls (goblin_market.gd).
##   - Nobody camps in the safe hills, on hound ground, in a place with a name or a waystone, by the Scrapyard's gate,
##     or where a player has built. The moor's creatures whose place a camp takes go to a place the goblins left.
##   - The Slinger Roost, the Old Quarry and the Watchpost keep theirs: the old king's own guard, for good. (The elites
##     there carry the Warhorn's pieces: without them he could never be fought again.)

const LandMap := preload("res://scripts/highlands/land_map.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Market := preload("res://scripts/highlands/goblin_market.gd")

const STRIP := 32.0                  # the gangs meet this far to each side of the line (tiles)
const BESIDE := 14.0                 # nobody camps nearer to the line than this
const LEAST := 5                     # camps a gang has at least, its king's one of them
const STUBBORN := 2                  # and of those, how many are nobody's friends, whatever you do
const APART := 24.0                  # tiles between two camps, and from the old guard and the gate, where there is room
const NAMED := 26.0                  # the market likes to be this far from any place with a name
const HUB := 34.0                    # and no camp is nearer to it than this
const ROOMY := 4.3                   # how wide a camp's place is at least; a king's:
const ROOMY_KING := 5.0
const DEEP := 135.0                  # how far from the line a king would like to be (tiles)
const NEAR := 58.0                   # nobody camps nearer to the cave than this
const TRY := 8                       # places the market looks over, those nearest the line's end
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


## The bands that are dealt, by their places in the plan: the goblins' open camps on the moor.
static func bands(plan: Array) -> Array:
	return range(plan.size()).filter(func(i):
		var g: Dictionary = plan[i]
		return str(g["what"]) == "goblins" and str(g.get("site", "")) == "" and not g.has("room") and not bool(g.get("horn", false)) \
			and int(g.get("pocket", -1)) >= 0 and not (g["members"] as Array).is_empty())


## The camps after the split: {"camps": [{"band": its place in the plan, or -1 for a new one, "pocket", "side": "trade" (the
## market, the first of them), "brute" or "shaman", "king", "stubborn", "pitches": where the market's stalls may stand}], "moved": [[a
## group of the moor's creatures, its new pocket]]}. `clear`: is this place (tiles, and how far round it) free of what players have
## built and stored? `free`: may something stand on this tile?
static func deal(map: LandMap, plan: Array, clear: Callable, free: Callable) -> Dictionary:
	var left := bands(plan)
	var places_ := places(map, clear)
	var away: Array = plan.filter(func(g): return str(g.get("site", "")) in ["roost", "quarry", "watchpost", "scrapyard"]).map(func(g): return g["home"])
	var camps: Array = []
	var hub := _market(map, clear, free)
	var at_hub := Vector2.INF
	if not hub.is_empty():
		at_hub = map.pockets[hub["pocket"]]["at"]
		camps.append({"band": -1, "pocket": hub["pocket"], "side": "trade", "king": false, "stubborn": false, "pitches": hub["pitches"]})
	var gang := maxi(ceili(left.size() * 0.5), LEAST)
	var west := brute_west(map, plan)
	for part in ["west", "east"]:
		var side := "brute" if (part == "west") == west else "shaman"
		var its := places_.filter(func(k): return _part(map, k) == part and (at_hub == Vector2.INF or at_hub.distance_to(map.pockets[k]["at"]) >= HUB))
		var seat := _seat(map, its, away)
		if seat < 0:
			continue
		var from := camps.size()
		camps.append({"band": -1, "pocket": seat, "side": side, "king": true, "stubborn": false, "pitches": []})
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


## Is the land to the left the big brute's?
static func brute_west(map: LandMap, plan: Array) -> bool:
	var yard: Vector2 = map.sites["scrapyard"]["at"] - cave() if map.sites.has("scrapyard") else Vector2.ZERO
	if absf(yard.x) > absf(yard.y):
		return yard.x < 0.0
	return _old(plan, bands(plan)).x >= cave().x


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


## Which half a place lies in: "west" or "east" of the line, or "" on it.
static func _part(map: LandMap, k: int) -> String:
	var off: float = map.pockets[k]["at"].x - cave().x
	if absf(off) < BESIDE:
		return ""
	return "west" if off < 0.0 else "east"


## Where the market is: {"pocket", "pitches": where its stalls may stand}. As near the bottom end of the line as there is room for
## all of them, away from every place with a name; where nothing has room for all, what has the most.
static func _market(map: LandMap, clear: Callable, free: Callable) -> Dictionary:
	var named: Array = map.sites.values().map(func(s): return Vector2(s["at"]))
	var end := Vector2(cave().x, float(map.region.end.y))
	var bad := {}
	for k in places(map, clear, 3.4):
		var at: Vector2 = map.pockets[k]["at"]
		if at.y > cave().y + NEAR and absf(at.x - end.x) < end.y - cave().y:
			bad[k] = absf(at.x - end.x) + (end.y - at.y) + maxf(0.0, NAMED - _nearest(at, named)) * 4.0
	var row := bad.keys()
	row.sort_custom(func(a, b): return bad[a] < bad[b])
	var best := {}
	var least := INF
	for k in row.slice(0, TRY):
		var pitches := Market.pitches(Vector2i((map.pockets[k]["at"] as Vector2).floor()), free)
		var worse: float = bad[k] + (Market.PITCHES - pitches.size()) * 9.0 + maxf(0.0, Market.spread(pitches) - 7.0) * 8.0
		if worse < least:
			least = worse
			best = {"pocket": k, "pitches": pitches}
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
		camps.append({"band": -1, "pocket": best, "side": side, "king": false, "stubborn": false, "pitches": []})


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
		if c["band"] >= 0 or c["side"] == "trade":
			continue
		for i in left:
			if int(plan[i]["pocket"]) == c["pocket"]:
				c["band"] = i
				left.erase(i)
				break
	var pairs: Array = []
	for i in left:
		for k in camps.size():
			if camps[k]["band"] < 0 and camps[k]["side"] != "trade":      # (the market's goblins come from elsewhere)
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
