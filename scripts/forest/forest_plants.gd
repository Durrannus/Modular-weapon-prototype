extends RefCounted
## WHAT GROWS IN HOLLOWOAK FOREST THAT CAN BE GATHERED: one plant to each of its grounds (the strip of moor by the Highlands has the forest edge's), in little patches wherever the forest
## holds "something to gather" (forest_fill.gd) and here and there at a glade's edge. Gathered as the Highlands' flowers are
## (tools.gd: by hand with any tool, one blow), it leaves its cut stems and grows back after a day and a night.
##
## The Game Bible says that the herbalist sells the forest's plants and that potions are brewed of them, and names none: these
## six are real plants of such woods, and Claude's choice. Only the map and plain values: `lay` runs on the thread that lays a land.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
## Each ground's plant: what it gives (bag.gd), its pictures (art/forest/trees.json), what is left when it has been taken.
const HERBS := {
	ForestMap.OLD_WOODS: {"item": "wood_sorrel", "pieces": ["wood_sorrel_a", "wood_sorrel_b"], "cut": "wood_sorrel_cut"},
	ForestMap.FERNS: {"item": "fiddlehead", "pieces": ["fiddlehead_a", "fiddlehead_b"], "cut": "fiddlehead_cut"},
	ForestMap.BOG: {"item": "bog_myrtle", "pieces": ["bog_myrtle_a", "bog_myrtle_b"], "cut": "bog_myrtle_cut"},
	ForestMap.THORNS: {"item": "sloe", "pieces": ["sloe_a", "sloe_b"], "cut": "sloe_cut"},
	ForestMap.EDGE: {"item": "foxglove", "pieces": ["foxglove_a", "foxglove_b"], "cut": "foxglove_cut"},
	ForestMap.MOOR: {"item": "foxglove", "pieces": ["foxglove_a", "foxglove_b"], "cut": "foxglove_cut"},
	ForestMap.HILLS: {"item": "coltsfoot", "pieces": ["coltsfoot_a", "coltsfoot_b"], "cut": "coltsfoot_cut"},
}
const PATCH := [3, 5]                  # plants in a patch ...
const PATCH_R := 2.6                   # ... within so many tiles of its middle
const LONE := 0.45                     # of the other glades, how many have one or two at their edge
const LEAST := 8                       # of each plant in a forest, where there is room for them
const APART := 1.1                     # tiles from one to the next
const CLEAR := 1.6                     # ... and from anything else there is to find


static func lay(gen) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = gen.map.seed_value * 3253 + 29
	for s in gen.map.spots:
		if s["kind"] == "gather":
			var mid := Vector2(s["at"]) + Vector2(0.5, 0.5)
			var had: int = gen.map.herbs.size()
			for k in dice.randi_range(PATCH[0], PATCH[1]):
				_one(gen.map, dice, mid, 0.0, PATCH_R, s)
			if gen.map.herbs.size() == had:
				_one(gen.map, dice, mid, 0.0, PATCH_R + 1.0, s, true)      # (cramped or trodden: one, wherever it can stand)
	for g in gen.map.glades:
		if g["place"] == "" and g["entry"] < 0 and g["holds"] != "gather" and dice.randf() < LONE:
			for k in dice.randi_range(1, 2):
				_one(gen.map, dice, Vector2(g["at"]) + Vector2(0.5, 0.5), g["r"] * 0.6, g["r"] + 0.5, {})
	for ground in HERBS:
		_enough(gen.map, dice, ground)


## A small ground (the bog, mostly) may hold nothing to gather by chance: then its glades have some more.
static func _enough(map: ForestMap, dice: RandomNumberGenerator, ground: int) -> void:
	var its: Array = map.glades.filter(func(g): return g["place"] == "" and map.ground(g["at"].x, g["at"].y) == ground)
	for again in its.size() * 2:
		if map.herbs.filter(func(h): return h["item"] == HERBS[ground]["item"]).size() >= LEAST:
			return
		var g: Dictionary = its[dice.randi() % its.size()]
		for k in 2:
			_one(map, dice, Vector2(g["at"]) + Vector2(0.5, 0.5), g["r"] * 0.4, g["r"] + 0.5, {})


static func _one(map: ForestMap, dice: RandomNumberGenerator, mid: Vector2, from: float, to: float, patch: Dictionary, anywhere := false) -> void:
	for again in 16 if not anywhere else 200:
		var at := mid + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(from, to)
		var t := Vector2i(at.floor())
		if _fits(map, at, t, patch, anywhere):
			var its: Dictionary = HERBS[map.ground(t.x, t.y)]
			var foot := Vector2i((at * ForestMap.TILE_PX).round())
			var piece: String = its["pieces"][dice.randi() % its["pieces"].size()]
			map.herbs.append({"piece": piece, "grown": piece, "cut": its["cut"], "item": its["item"], "at": Vector2(foot) / ForestMap.TILE_PX, "flip": dice.randf() < 0.5, "x": foot.x, "y": foot.y})
			return


## On open ground with nothing worn or wet about it (nor burnt, but for what is meant to be found there), in nobody's way.
static func _fits(map: ForestMap, at: Vector2, t: Vector2i, patch: Dictionary, anywhere: bool) -> bool:
	if not HERBS.has(map.ground(t.x, t.y)) or not map.walkable(t.x, t.y) or not map.walkable(t.x, t.y + 1) and not anywhere:
		return false
	if map.kind(t.x, t.y) == ForestMap.WATER or not anywhere and not map.kind(t.x, t.y) in [ForestMap.GRASS, ForestMap.SCRUB] or patch.is_empty() and map.burn[t.y * ForestMap.SIZE + t.x] > 90:
		return false
	if map.herbs.any(func(h): return h["at"].distance_to(at) < APART) or map.spots.any(func(s): return not is_same(s, patch) and (Vector2(s["at"]) + Vector2(0.5, 0.8)).distance_to(at) < CLEAR):
		return false
	return map.things.all(func(q): return Vector2(q["x"], q["y"]).distance_to(at * 16.0) > 24.0) and map.stood.all(func(s): return s["at"].distance_to(at) > 1.5)
