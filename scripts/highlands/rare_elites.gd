extends RefCounted
## AN ELITE WHERE THERE IS NONE AS A RULE (the Game Bible, "Highlands loot": "the occasional rare elite spawn"). The
## elites of foe_plan.gd have their places. Now and then, as a band of goblins or hounds far from the cave comes onto the
## land, one of it is an elite this once: it glows, fights and pays like any other (and never carries a piece of the
## Warhorn). Beaten or left behind, that one is an ordinary foe again. Held by foes.gd.
##
## Claude's choices: how often (CHANCE each time such a band comes onto the land), that there is one of them at most, and
## never nearer the cave than foe_plan.gd's own roaming elites. Its dice are its own, so nothing else's rolls move.

const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Make := preload("res://scripts/foes/make.gd")

static var CHANCE := 0.05

var land := 0                      # the land's number
var group := -1                    # whose elite it is now (-1: nobody's), and which of them
var member := -1
var _comes := {}                   # a group -> how many times it has come onto the land


## Group i of the plan comes onto the land: is one of it an elite this time?
func roll(i: int, g: Dictionary, mouth: Vector2) -> void:
	_comes[i] = int(_comes.get(i, 0)) + 1
	if group >= 0 or not fits(g, mouth):
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([land, "a rare elite", i, _comes[i]])
	if dice.randf() >= float(CHANCE):
		return
	var who := able(g)
	group = i
	member = who[dice.randi_range(0, who.size() - 1)]


static func able(g: Dictionary) -> Array:
	return range((g["members"] as Array).size()).filter(func(k): return not (str(g["members"][k][0]) in Make.NO_ELITE))


## Can this group have one? Goblins or hounds of no named place, far from the cave, with no elite of their own.
static func fits(g: Dictionary, mouth: Vector2) -> bool:
	return str(g.get("what", "")) in ["goblins", "hounds"] and str(g.get("site", "")) == "" and not g.has("room") and not g.has("horn") and str(g.get("side", "")) != "trade" \
		and (g["home"] as Vector2).distance_to(mouth) >= FoePlan.ELITE_FAR and not (g["members"] as Array).any(func(m): return bool(m[1])) and not able(g).is_empty()


func is_it(i: int, k: int) -> bool:
	return i == group and k == member


## It was beaten, or its group has left the land.
func over(i: int, k := -1) -> void:
	if i == group and (k < 0 or k == member):
		group = -1
		member = -1
