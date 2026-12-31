extends RefCounted
## What the fillers of the empty stretches keep off, gathered once for all of them (beacons_plan.gd, cracks_plan.gd):
## what sites_plan.gd asks of a land, and the places others say are theirs with how far to stay from each.

const LandMap := preload("res://scripts/highlands/land_map.gd")

const CLEAR := 6.0                   # tiles from what does not say how far


## `avoid`: places, or [place, how far]. `foe_groups`: foe_plan.gd's. `used`: what players built or dug.
static func of(map: LandMap, chest_plan: Array, foe_groups: Array, mites: Array, avoid: Array, used: Dictionary) -> Dictionary:
	var g := {"map": map, "chests": chest_plan, "foes": [], "mites": [], "taken": {}, "used": used, "put": [], "busy": []}
	for f in foe_groups:
		if str(f.get("what", "")) in ["goblins", "hounds"] and f.get("home") is Vector2:
			g["foes"].append(f["home"])
	for n in mites:
		g["mites"].append(n["home"])
	for a in avoid:
		if a is Vector2i or a is Vector2:
			g["taken"][Vector2i(Vector2(a).floor())] = true
			g["busy"].append([Vector2(a), CLEAR])
		elif a is Array and a.size() == 2 and (a[0] is Vector2i or a[0] is Vector2):
			g["taken"][Vector2i(Vector2(a[0]).floor())] = true
			g["busy"].append([Vector2(a[0]), float(a[1])])
	return g
