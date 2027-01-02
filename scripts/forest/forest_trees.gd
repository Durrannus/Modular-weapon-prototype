extends RefCounted
## SINGLE TREES of Hollowoak Forest: those that stand in its glades, which any axe fells for wood. (Close wood cannot be cut:
## Darren, 29 December 2026.) They are the map's own `things`, as the Highlands' pines are, so highlands/tools.gd works them:
## an oak leaves a stump, which grows back if it is left alone and comes out for good after a few more blows; a thin young tree
## leaves none. forest_view.gd draws them from the forest's own sheet.
##
## How many and where are Claude's. Only the map and plain values: `lay` runs on the thread that lays a land.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Art := preload("res://scripts/art.gd")
const PIECES := {"wood_oak_a": "oak_a", "wood_oak_b": "oak_b", "wood_oak_c": "oak_c", "wood_sap_a": "sap_a", "wood_sap_b": "sap_b", "wood_stump_oak": "stump_oak", "wood_stump_grey": "stump_grey"}
const STUMPS := {"wood_oak_a": "wood_stump_oak", "wood_oak_b": "wood_stump_oak", "wood_oak_c": "wood_stump_grey"}
const SOLID := {"wood_sap_a": [6, 4], "wood_sap_b": [6, 4]}         # what stops you at a foot, in the map's pixels (16 to a tile) ...
const SOLID_OAK := [20, 10]                                         # ... and at an oak's, and its stump's
const OAK_ODDS := 0.85                 # of the glades with room for one
const THIN := [0, 3]                   # young trees in a glade
const OAK_ROOM := 5.2                  # half a glade's width that has room for an oak
const CLEAR := 3.0                     # tiles from anything there is to find


## Tells the Highlands' rules what these things are (what stops you, how big, what stump): before a forest is played in.
static func know() -> void:
	var book: Dictionary = Art.json("forest/trees.json")["pieces"]
	for n: String in PIECES:
		var r: Array = book[PIECES[n]]["rect"]
		var f: Array = book[PIECES[n]]["foot"]
		Painter.things[n] = {"rect": [0, 0, int(r[2] * 0.4), int(r[3] * 0.4)], "solid": SOLID.get(n, SOLID_OAK), "stump": STUMPS.get(n, ""),
			"hides": [-int(f[0] * 0.4), -int(f[1] * 0.4), int(r[2] * 0.4), int(f[1] * 0.4)]}      # (from its foot, crown and all: where nothing is let lie behind it, landing.gd)


static func lay(gen) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = gen.map.seed_value * 4391 + 7
	var stood: Array = []
	for g in gen.map.glades:
		if g["place"] != "" or g["entry"] >= 0 or g["holds"] in ["ancient", "site"]:
			continue
		var r: float = g["r"]
		if r >= OAK_ROOM and dice.randf() < OAK_ODDS:
			_one(gen, dice, stood, g, ["wood_oak_a", "wood_oak_b", "wood_oak_c"][dice.randi() % 3], 2)
		for k in dice.randi_range(THIN[0], THIN[1]):
			_one(gen, dice, stood, g, ["wood_sap_a", "wood_sap_b"][dice.randi() % 2], 1)
	for t in stood:
		gen.map.things.append({"n": t["n"], "x": int(t["at"].x * 16.0) + 8, "y": int(t["at"].y * 16.0) + 11, "f": dice.randf() < 0.5})


## A place for one tree in a glade, if there is one: room to go round it, and nothing hidden behind it.
static func _one(gen, dice: RandomNumberGenerator, stood: Array, g: Dictionary, n: String, room: int) -> void:
	for again in 24:
		var off := Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(1.5, g["r"] + 1.0)
		var at: Vector2i = g["at"] + Vector2i(off.round())
		if _fits(gen.map, at, room) and stood.all(func(s): return Vector2(s["at"] - at).length() > (3.0 if room == 1 else 5.0)) and _hides_nothing(gen.map, at, room):
			stood.append({"n": n, "at": at})
			return


static func _fits(map: ForestMap, at: Vector2i, room: int) -> bool:
	for y in range(-1, 2):
		for x in range(-room, room + 1):
			var t := at + Vector2i(x, y)
			if not map.walkable(t.x, t.y) or map.kind(t.x, t.y) == ForestMap.PATH:
				return false
	return true


## An oak's crown is eight tiles wide and hangs over the five behind it.
static func _hides_nothing(map: ForestMap, at: Vector2i, room: int) -> bool:
	for s in map.spots:
		var off := Vector2(s["at"] - at)
		if off.length() < CLEAR or room > 1 and absf(off.x) < 5.0 and off.y < 0.0 and off.y > -7.0:
			return false
	for s in map.stood:
		if Rect2(-3.0, -3.0, 6.0, 6.0).has_point(Vector2(at) - s["at"]) and not s["piece"] in ["oak_scraped"]:
			return false
	return map.roots.all(func(r): return Vector2(r["at"] - at).length() > 4.0)
