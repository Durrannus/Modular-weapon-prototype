extends RefCounted
## A land with every named place whole on it (version 168). A place needs room: Echo Gorge a wall of plain rock for its
## alcove, the Watchpost ground for its ruin, Cairn Field a wall for its vault. A few lands in a hundred lay one of them
## where there was none, and its puzzle was simply missing. A NEW world is laid out again until all of them are there, a
## layout at a time (WorldGen's own next one for the same number), and its save says which layout it was ("lay"), so it
## is made at once the next time, whatever a later version of a place asks for. A world begun before keeps the land it had.
## Runs on the thread that lays the land: only the map and plain values.

const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")

const MOST := 8                   # layouts looked at before the last one is taken as it is


## The land for a number, and its places' plans: {map, lay, groups, chests, folk, quarry, watchpost, den, gorge, cairns,
## fault}. `lay`: the layout a saved world has (-1: a new world, which looks for a whole one).
static func make(seed_value: int, form := WorldGen.NEWEST, lay := -1) -> Dictionary:
	var from := maxi(lay, 0)
	var out := {}
	for n in MOST:
		out = _plans(WorldGen.make(seed_value, form, from))
		if lay >= 0 or form == WorldGen.FIRST or missing(out).is_empty():
			break
		from = int(out["lay"]) + 1
	return out


## The named places that found no room on this land.
static func missing(plans: Dictionary) -> Array:
	var out: Array = []
	for name in ["quarry", "watchpost", "den", "gorge", "cairns", "fault"]:
		var plan: Dictionary = plans[name]
		if plan.get("ok", false) != true:
			out.append(name)
	for part in [["quarry", "hut"], ["watchpost", "cellar"]]:
		if (plans[part[0]].get(part[1], {}) as Dictionary).get("ok", false) != true:
			out.append(part[1])
	if plans["den"].get("ok", false) == true and not DenPlan.roomy_mouth(plans["map"], plans["den"]):
		out.append("mouth")
	return out


## Each plan reads the land as it was made, and the plans before it.
static func _plans(map) -> Dictionary:
	var groups := FoePlan.make(map)
	var chests := LootPlan.make(map, groups)
	var folk := FolkPlan.make(map, groups, chests)
	var out := {"map": map, "lay": maxi(map.tries - 1, 0), "groups": groups, "chests": chests, "folk": folk}
	out["quarry"] = QuarryPlan.make(map, chests, folk)               # (the Old Quarry's shrine, rockfall, kegs and hut)
	out["watchpost"] = WatchpostPlan.make(map, chests, folk)         # (the Watchpost's ruin, camp and cellar)
	out["den"] = DenPlan.make(map, chests)                           # (the Hound Den's tunnels, and the caches buried on the moor)
	DenPlan.move_chest(map, out["den"], chests)
	out["gorge"] = GorgePlan.make(map, chests, folk)                 # (Echo Gorge's bells, its tune and the sealed alcove)
	out["cairns"] = CairnPlan.make(map, chests, folk)                # (Cairn Field's grid, its stones and the vault)
	out["fault"] = FaultPlan.make(map, chests, folk)                 # (the Fault's altar ground, its door and the crystal cavern)
	return out
