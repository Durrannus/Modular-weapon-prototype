extends RefCounted
## ALWAYS SOMETHING ROUND THE CORNER (Darren, 28 December 2026: "I want the same rules as highlands that we made where
## there's always something round the corner so it's not boring and just walking"). Says what every glade and way of a
## forest holds: a fight, a trap, a find, something worth gathering, or a choice of ways. In this first forest they are
## spots only: nothing stands there yet but a marker.
##
## The rules (the brief of 28 December; the numbers are Claude's): no dead end is empty, and the same kind never comes twice
## running along a way. tests/forest.gd measures them.

const Plan := preload("res://scripts/forest/forest_plan.gd")
const CLASS := {"place": "place", "fight": "fight", "trap": "trap", "find": "find", "chest": "find", "gather": "gather",
	"ancient": "gather", "stone": "stone"}
const CHESTS := 6                     # hidden chests at the ends of side ways (more lie in the bear's cave, the shrine and two old trees)
const ANCIENTS := 8                   # ancient trees at glades (one more shuts the family grove)
const ANCIENT_APART := 42.0
const EMPTY := 0.14                   # of the glades where ways part, how many hold nothing but the choice

var plan: Plan
var dice: RandomNumberGenerator
var holds: Array = []                 # what each glade holds ("" nothing)
var traps := {}                       # the ways with a trap on them: Vector2i -> true


func _init(plan_: Plan) -> void:
	plan = plan_
	dice = plan.dice
	for n in plan.nodes:
		holds.append("place" if n["place"] != "" else "")
	_ancients()
	_dead_ends()
	_glades()
	_part_twins()
	_more_traps()


## How far up a glade lies, 0 at the Highlands' edge and 1 at the top: the fights and traps thicken that way.
func _up(n: int) -> float:
	return clampf(1.0 - plan.nodes[n]["at"].y / float(Plan.H - Plan.STRIP), 0.0, 1.0)


func _free(n: int) -> bool:
	return holds[n] == "" and plan.nodes[n]["entry"] < 0


func _ancients() -> void:
	var order := range(plan.nodes.size())
	plan._shuffle(order)
	var stood: Array = [plan.spots["family"]["door"]]
	for n: int in order:
		var at: Vector2 = plan.nodes[n]["at"]
		if stood.size() > ANCIENTS or not _free(n) or at.y > Plan.H - Plan.STRIP - 34 or _beside(n, "gather"):
			continue
		if stood.all(func(s): return s.distance_to(at) >= ANCIENT_APART):
			holds[n] = "ancient"
			stood.append(at)


func _dead_ends() -> void:
	var ends := range(plan.nodes.size()).filter(func(n): return _free(n) and plan.degree(n) <= 1)
	plan._shuffle(ends)
	var chests := 0
	for n: int in ends:
		if chests < CHESTS and plan.nodes[n]["at"].y < Plan.H - Plan.STRIP - 12 and not _beside(n, "find"):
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


## Two of a kind next to each other: a trap on the way between them, so that they never come one straight after the other.
func _part_twins() -> void:
	for e: Vector2i in plan.links:
		if CLASS.get(holds[e.x], "") == CLASS.get(holds[e.y], "") and holds[e.x] != "":
			traps[e] = true


func _more_traps() -> void:
	for e: Vector2i in plan.links:
		if traps.has(e) or plan.nodes[e.x]["entry"] >= 0 or plan.nodes[e.y]["entry"] >= 0:
			continue
		if dice.randf() < 0.04 + 0.22 * _up(e.x) and not _trap_past(e, e.x) and not _trap_past(e, e.y):
			traps[e] = true


## Would a trap on this way follow another with nothing between them but an empty glade?
func _trap_past(e: Vector2i, n: int) -> bool:
	if holds[n] != "":
		return false
	return plan.nodes[n].get("links", []).any(func(o): return traps.has(Vector2i(mini(n, o), maxi(n, o))) and Vector2i(mini(n, o), maxi(n, o)) != e)
