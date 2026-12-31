extends RefCounted
## WHO GOES WHERE WHEN THE GOBLINS SPLIT (the Game Bible, Highlands doc, "After he falls: the goblins split"; Darren, 31
## December 2026: "Yes good"). A fixed deal from the land's own enemies' plan (foe_plan.gd), so that every machine and
## every loading of a world comes to the same one and nothing of it need be saved. goblin_split.gd asks once.
##
## The bands that are dealt are the goblins' open camps on the moor. The named places keep theirs as they are: the
## Slinger Roost has Pip's cage, and the Old Quarry and the Watchpost have the elites who carry the Warhorn's pieces,
## without whom Rattlecrown could never be fought again.
##
## Claude's choices: the old shaman keeps the camp the elite shaman had; the big brute has the biggest camp far from
## him; of the rest TRADERS turn trader, those nearest the way home from the Scrapyard first, so that the change is
## met on the way back from the fight; the others follow whichever king is nearer, half each.

const TRADERS := 0.5
const ROOMY := 5.0                   # a king's camp is at least this wide (tiles), where there is one
const BRUTE_CAMP := [["brute_king", true], ["goblin", false], ["goblin", false], ["slinger", false], ["slinger", false]]
const SHAMAN_CAMP := [["shaman_king", true], ["scrap_brute", false], ["goblin", false], ["goblin", false], ["slinger", false]]


## The bands that can be dealt, by their places in the plan.
static func bands(plan: Array) -> Array:
	return range(plan.size()).filter(func(i):
		var g: Dictionary = plan[i]
		return str(g["what"]) == "goblins" and str(g.get("site", "")) == "" and not g.has("room") and not g.has("horn") \
			and int(g.get("pocket", -1)) >= 0 and not (g["members"] as Array).is_empty())


## {"side": {a band: "trade", "brute" or "shaman"}, "king": {"brute": a band, "shaman": a band}}. `gate`, `cave`: tiles.
static func deal(plan: Array, gate: Vector2, cave: Vector2) -> Dictionary:
	var out := {"side": {}, "king": {}}
	var left := bands(plan)
	if left.is_empty():
		return out
	var old := _shamans(plan, left, cave)
	left.erase(old)
	out["king"]["shaman"] = old
	out["side"][old] = "shaman"
	if left.is_empty():
		return out
	var big := _brutes(plan, left, old, gate, cave)
	left.erase(big)
	out["king"]["brute"] = big
	out["side"][big] = "brute"
	left.sort_custom(func(a, b): return _off_way(plan[a]["home"], gate, cave) < _off_way(plan[b]["home"], gate, cave))
	var n := ceili(float(left.size()) * TRADERS)
	for i in left.slice(0, n):
		out["side"][i] = "trade"
	left = left.slice(n)
	# (Whose it is: the nearer of the two kings, but half each.)
	var lean := func(i): return (plan[i]["home"] as Vector2).distance_to(plan[big]["home"]) - (plan[i]["home"] as Vector2).distance_to(plan[old]["home"])
	left.sort_custom(func(a, b): return lean.call(a) < lean.call(b))
	for k in left.size():
		out["side"][left[k]] = "brute" if k < ceili(left.size() * 0.5) else "shaman"
	return out


## The band the elite shaman leads; failing one, the band farthest from the cave.
static func _shamans(plan: Array, of: Array, cave: Vector2) -> int:
	var best: int = of[0]
	for i in of:
		if (plan[i]["members"] as Array).any(func(m): return str(m[0]) == "shaman" and bool(m[1])):
			return i
		if (plan[i]["home"] as Vector2).distance_to(cave) > (plan[best]["home"] as Vector2).distance_to(cave):
			best = i
	return best


static func _brutes(plan: Array, of: Array, old: int, gate: Vector2, cave: Vector2) -> int:
	var worth := func(i) -> float:
		var home: Vector2 = plan[i]["home"]
		return minf(home.distance_to(plan[old]["home"]), 60.0) + minf(_off_way(home, gate, cave), 30.0) - (0.0 if float(plan[i]["r"]) >= ROOMY else 100.0)
	return of.reduce(func(a, b): return b if worth.call(b) > worth.call(a) else a)


## How far a place is from the straight way between the Scrapyard's gate and the cave (tiles).
static func _off_way(at: Vector2, gate: Vector2, cave: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(at, gate, cave).distance_to(at)
