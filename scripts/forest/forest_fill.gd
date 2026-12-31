extends RefCounted
## ALWAYS SOMETHING ROUND THE CORNER (Darren, 28 December 2026: "I want the same rules as highlands that we made where
## there's always something round the corner so it's not boring and just walking"). Says what every glade and way of a
## forest holds: a fight, a trap, a find, a small site, something worth gathering, or a choice of ways. In this first forest they are
## spots only: nothing stands there yet but a marker.
##
## The rules (the brief of 28 December; the numbers are Claude's): no dead end is empty, and the same kind never comes twice
## running along a way. tests/forest.gd measures them.

const Plan := preload("res://scripts/forest/forest_plan.gd")
const CLASS := {"place": "place", "fight": "fight", "trap": "trap", "find": "find", "chest": "find", "gather": "gather",
	"ancient": "gather", "site": "site", "stone": "stone"}
const CHESTS := 6                     # hidden chests at the ends of side ways (more lie in the bear's cave, the shrine and two old trees)
const ANCIENTS := 8                   # ancient trees at glades (one more shuts the family grove)
const ANCIENT_APART := 42.0
const SITES := 17                     # small sites: a glade each with a little place of its own (which kinds: being planned with Darren)
const TRAPS := 15                     # the wood elves set them: round their camp and hideout, and along the Stag's trail
const ELVES := 74.0                   # tiles from the camp, the hideout or the grove that still count as theirs
const EMPTY := 0.14                   # of the glades where ways part, how many hold nothing but the choice

var plan: Plan
var dice: RandomNumberGenerator
var holds: Array = []                 # what each glade holds ("" nothing)
var on_way := {}                      # the ways with something halfway along them: Vector2i -> what


func _init(plan_: Plan) -> void:
	plan = plan_
	dice = plan.dice
	for n in plan.nodes:
		holds.append("place" if n["place"] != "" else "")
	_ancients()
	_dead_ends()
	_small_sites()
	_glades()
	_part_twins()
	_traps()


## How far up a glade lies, 0 at the Highlands' edge and 1 at the top: the fights and traps thicken that way.
func _up(n: int) -> float:
	return clampf((plan.inward(plan.nodes[n]["at"].y) + 1 - Plan.STRIP) / float(Plan.H - Plan.STRIP), 0.0, 1.0)


func _free(n: int) -> bool:
	return holds[n] == "" and plan.nodes[n]["entry"] < 0


func _ancients() -> void:
	var order := range(plan.nodes.size())
	plan._shuffle(order)
	var stood: Array = [plan.spots["family"]["door"]]
	for n: int in order:
		var at: Vector2 = plan.nodes[n]["at"]
		if stood.size() > ANCIENTS or not _free(n) or plan.inward(at.y) < Plan.STRIP + 33 or _beside(n, "gather"):
			continue
		if stood.all(func(s): return s.distance_to(at) >= ANCIENT_APART):
			holds[n] = "ancient"
			stood.append(at)


func _dead_ends() -> void:
	var ends := range(plan.nodes.size()).filter(func(n): return _free(n) and plan.degree(n) <= 1)
	plan._shuffle(ends)
	var chests := 0
	for n: int in ends:
		if chests < CHESTS and plan.inward(plan.nodes[n]["at"].y) > Plan.STRIP + 11 and not _beside(n, "find"):
			holds[n] = "chest"
			chests += 1
		else:
			holds[n] = "gather" if _beside(n, "find") else "find"
	# (Too few ends: the rest lie in glades of their own a little off the worn ways.)
	var order := range(plan.nodes.size())
	plan._shuffle(order)
	for n: int in order:
		if chests < CHESTS and _free(n) and plan.degree(n) == 2 and not _beside(n, "find") and not _on_main(n):
			holds[n] = "chest"
			chests += 1


func _on_main(n: int) -> bool:
	return plan.nodes[n].get("links", []).any(func(o): return plan.line_of(n, o)["main"])


## Does a neighbour of this glade hold that class of thing already?
func _beside(n: int, what: String) -> bool:
	return plan.nodes[n].get("links", []).any(func(o): return CLASS.get(holds[o], "") == what)


func _small_sites() -> void:
	var order := range(plan.nodes.size())
	plan._shuffle(order)
	var stood: Array = []
	for apart in [44.0, 30.0]:
		for n: int in order:
			var at: Vector2 = plan.nodes[n]["at"]
			if stood.size() < SITES and _free(n) and not _beside(n, "site") and stood.all(func(s): return s.distance_to(at) >= apart):
				holds[n] = "site"
				stood.append(at)


func _glades() -> void:
	var order := range(plan.nodes.size())
	plan._shuffle(order)
	for n: int in order:
		if not _free(n):
			continue
		if plan.degree(n) >= 3 and dice.randf() < EMPTY and not _beside(n, "stone"):
			holds[n] = "stone"
			continue
		var weights := {"fight": 0.34 + 0.24 * _up(n), "find": 0.24, "gather": 0.30}
		for k: String in weights.keys():
			if _beside(n, k):
				weights[k] *= 0.03
		holds[n] = _pick(weights)


func _pick(weights: Dictionary) -> String:
	var all := 0.0
	for k in weights:
		all += weights[k]
	var roll := dice.randf() * all
	for k: String in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return k
	return weights.keys()[0]


## Two of a kind next to each other: something else on the way between them, so that they never come one straight after
## the other. A trap where the elves are, elsewhere a find or something to gather.
func _part_twins() -> void:
	for e: Vector2i in plan.links:
		var a: String = CLASS.get(holds[e.x], "")
		if a != "" and a == CLASS.get(holds[e.y], ""):
			on_way[e] = "trap" if _elvish(e) and _traps_set() < TRAPS else ("find" if a != "find" and dice.randf() < 0.5 else ("gather" if a != "gather" else "fight"))


func _traps_set() -> int:
	return on_way.values().count("trap")


## Is this way in the elves' part of the forest, or on the Stag's trail?
func _elvish(e: Vector2i) -> bool:
	var at: Vector2 = (plan.nodes[e.x]["at"] + plan.nodes[e.y]["at"]) * 0.5
	return ["camp", "hideout", "grove"].any(func(id): return plan.spots[id]["at"].distance_to(at) < ELVES * (0.6 if id == "hideout" else 1.0))


func _traps() -> void:
	var order := plan.links.keys()
	plan._shuffle(order)
	for e: Vector2i in order:
		if _traps_set() >= TRAPS:
			return
		if not on_way.has(e) and _elvish(e) and not _trap_past(e, e.x) and not _trap_past(e, e.y):
			on_way[e] = "trap"


## Would a trap on this way come right after another?
func _trap_past(e: Vector2i, n: int) -> bool:
	return plan.nodes[n].get("links", []).any(func(o): return on_way.get(Vector2i(mini(n, o), maxi(n, o)), "") == "trap" and Vector2i(mini(n, o), maxi(n, o)) != e)
