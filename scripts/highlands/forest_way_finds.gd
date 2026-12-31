extends RefCounted
## WHAT LIES ALONG THE WAYS INTO HOLLOWOAK FOREST (forest_ways.gd opens them): every open place holds something and no two
## in a row the same (Darren, 28 December 2026: "there's always something round the corner so it's not boring and just
## walking"). A fight, a heath with something living on it, ore in the wall, a chest, a tarn, a cairn or a standing stone.
## Which, how many and what is in them are Claude's.
##
## `on_land` puts what the land itself holds there, on the maker's copy; `plan` says which chests and creatures there are, once the
## ways are open on the land.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")

const HOLDS := ["fight", "heath", "ore", "chest", "fight", "tarn", "cairn"]      # what the open places hold, by turns
const SMALL := {"fight": "ore", "tarn": "heath"}       # (what a place too small for one of them holds instead) ...
const ROOM := 4.6                    # ... narrower than this, tiles from its middle
const CHEST_ID := 9400               # the chests' own numbers in the world's save, by way and place (the caches' begin at 9300)
const ORE := [5, 8]                  # tiles of ore in a vein, at the least and the most
const HEATH := 3.2                   # tiles across the heather in a heath
const SCOUTS := [["goblin", false], ["slinger", false], ["scrap_hound", false]]     # goblins, near their own ground
const HOUNDS := [["hound", false], ["hound", false]]                                # ... and elsewhere, now and then


## What each place of a way holds. `n`: which place it is; `wide`: half its width.
static func holds(number: int, n: int, wide: float) -> String:
	var it: String = HOLDS[posmod(number + n, HOLDS.size())]
	return SMALL.get(it, it) if wide < ROOM else it


## Before anything grows: tarns (where the way itself leaves no room for one there is a heath), and heather's ground.
static func heaths(g: WorldGen) -> void:
	for p in g.m.pockets:
		if p["holds"] == "tarn":
			for n in 40:
				if not p.has("tarn"):
					g._tarn(p, g.far)
			if not p.has("tarn"):
				p["holds"] = "heath"
		if p["holds"] != "heath":
			continue
		var at: Vector2 = p["at"]
		for y in range(floori(at.y - HEATH), ceili(at.y + HEATH) + 1):
			for x in range(floori(at.x - HEATH), ceili(at.x + HEATH) + 1):
				var off := Vector2(x + 0.5, y + 0.5) - at
				if off.length() < HEATH + sin(off.angle() * 3.0 + at.x) * 0.7 and g.m.kind(x, y) in [LandMap.GRASS, LandMap.SCRUB]:
					g.m.set_kind(x, y, LandMap.HEATH)


## Ore, cairns; each in the other's place where there is no room for it.
static func on_land(g: WorldGen) -> void:
	for p in g.m.pockets:
		if p["holds"] == "ore" and not _ore(g, p) and _cairn(g, p):
			p["holds"] = "cairn"
		elif p["holds"] == "cairn" and not _cairn(g, p) and _ore(g, p):
			p["holds"] = "ore"


static func _cairn(g: WorldGen, p: Dictionary) -> bool:
	var near: Array = g._spots(p)["roomy"].filter(func(t): return Vector2(t).distance_to(p["at"]) < p["rx"] + 2.0)
	var at := g._take(near, [], 1.0, g.far)
	if at == LandMap.NOWHERE:
		return false
	g._thing(["cairn_%d", "stone_%d"][g.far.randi() % 2] % (g.far.randi() % 2), at)
	return true


## A vein in the wall at the place's back, where it is seen from the place.
static func _ore(g: WorldGen, p: Dictionary) -> bool:
	var at: Vector2 = p["at"]
	var walls: Array = []
	for y in range(floori(at.y - p["ry"] - 4.0), floori(at.y)):
		for x in range(floori(at.x - p["rx"]), ceili(at.x + p["rx"]) + 1):
			if g.m.kind(x, y) == LandMap.ROCK and g.m.walkable(x, y + 1):
				walls.append(Vector2i(x, y))
	p["ore"] = LandMap.COPPER if g.far.randf() < 0.6 else LandMap.TIN
	for n in 12:
		if not walls.is_empty() and g._vein(walls[g.far.randi() % walls.size()], g.far.randi_range(ORE[0], ORE[1]), p["ore"], g.far) > 1:
			return true
	return false


## -> {chests, groups}, for the ends of the land's own lists.
static func plan(map: LandMap, places: Array, crown: Dictionary, number: int) -> Dictionary:
	var out := {"chests": [], "groups": []}
	var dice := RandomNumberGenerator.new()
	dice.seed = number * 29 + 4099
	var yard := Vector2(crown["yard"].get_center()) if crown.get("ok", false) else Vector2.INF
	for p in places:
		var at: Vector2 = p["at"]
		var rolls := [dice.randf(), dice.randf()]
		match p["holds"]:
			"chest":
				var c := _chest(map, p, number)
				if not c.is_empty():
					out["chests"].append(c)
			"fight":
				var g := {"id": -1, "pocket": -1, "home": at, "r": p["rx"], "members": [], "what": "", "site": ""}
				if at.distance_to(yard) < FoePlan.SCRAP_REACH:
					g["what"] = "goblins"
					g["members"] = SCOUTS.duplicate(true)
				elif rolls[0] < 0.4:
					g["what"] = "hounds"
					g["members"] = HOUNDS.duplicate(true)
				else:
					FoePlan._creatures(g, rolls[0], rolls[1], false, false, 2)
				out["groups"].append(g)
			"heath":
				FoePlan._wild_group(out["groups"], -1, at, 2.0, "ptarmigan" if rolls[0] < 0.5 else "rock_hare", 2)
	return out


static func _chest(map: LandMap, p: Dictionary, number: int) -> Dictionary:
	var tile := LootPlan._stand(map, p["at"], p["at"] - Vector2(0, p["ry"] * 0.5), maxf(p["rx"], p["ry"]))
	if tile == LandMap.NOWHERE:
		return {}
	var c := {"id": CHEST_ID + int(p["id"]), "pocket": -1, "kind": "plain", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)}
	c.merge(LootPlan._holds(number, c["id"], "plain", true, 3, true))
	return c
