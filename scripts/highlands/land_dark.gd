extends RefCounted
## DARK UNDER THE HILL (version 173; Darren, 30 December 2026: "a lot of places in the game are just lit by lanterns
## placed. I want the player to have to light up caves etc so make it dark I. Those areas and torches easy made on the go").
##
## The rule: under the hill there is light only from something you can see burning or glowing. The land's own lanterns,
## and the lights nobody could see the source of, are taken off the land each time it is opened, in this one place
## (`put_out`, highlands.gd, after every stamp, every veil and a save's own changes). So how land is made has not
## changed, no save holds anything of it, and an old world is as dark as a new one. What players put down is never
## touched: it comes later, and is base building's.
##
## STILL LIT: the Fault's crystals, the Scrapyard's fires, the Deep Quarry's round (a boss fight must be seen; the way in
## is dark), and all that is not a lamp of the land's (Forge Sparks, glowing plants, waystones, the altar, the Roost, the
## cave mouth). In the Hound Den: the grotto's glowing caps, the daylight that falls into the first hall, and the dead
## adventurer's last embers (`den_lamps`). Static; no state of its own. What stays and what goes is Claude's reading.

const LandMap := preload("res://scripts/highlands/land_map.gd")

const LANTERN := "lantern"
const DAY_REACH := 46                # the daylight under the hole in the Den's first hall (was 74: the whole hall)
const EMBERS_REACH := 26             # the embers in the den (the map's pixels, 16 to a tile)


## Takes every lantern and every lamp off the land and out of what still lies hidden in it, but those whose fire or
## glow is seen. `fault`, `deep`, `crown`: those places' plans. The lantern posts that stood in the open land till now.
static func put_out(map: LandMap, fault: Dictionary, deep: Dictionary, crown: Dictionary) -> Array:
	var stay := {}
	for l in fault.get("lamps", []):
		stay[_key(l)] = true
	var yard: Rect2i = crown.get("yard", Rect2i()) if crown.get("yard") is Rect2i else Rect2i()
	var round_: Dictionary = deep.get("round", {}) if bool(deep.get("ok", false)) else {}
	var keeps := func(l: Dictionary) -> bool:
		var t := Vector2i(int(l["x"]) / LandMap.TILE_PX, int(l["y"]) / LandMap.TILE_PX)
		return stay.has(_key(l)) or yard.grow(8).has_point(t) or round_.has(t)
	for l in map.lamps.filter(func(l): return not keeps.call(l)):
		map.lamps.erase(l)
		LandMap._take_out(map._lamps_by_chunk, _chunk(l), l)
	var posts := map.things.filter(func(th): return str(th["n"]) == LANTERN and not keeps.call(th))
	for th in posts:
		map.things.erase(th)
		LandMap._take_out(map._things_by_chunk, _chunk(th), th)
	for veil: Dictionary in map.veils:
		veil["lamps"] = (veil["lamps"] as Array).filter(keeps)
		veil["things"] = (veil["things"] as Array).filter(func(th): return str(th["n"]) != LANTERN or keeps.call(th))
	return posts


static func _key(l: Dictionary) -> int:
	return int(l["y"]) * 16384 + int(l["x"])


static func _chunk(l: Dictionary) -> int:
	return LandMap.chunk_key(int(l["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(l["y"]) / (LandMap.CHUNK * LandMap.TILE_PX))


## The Hound Den's lights that still burn, of those its plan has (den_rooms.gd `_make_light`): [{x, y, r, place}].
static func den_lamps(plan: Dictionary) -> Array:
	var out: Array = []
	for l: Dictionary in plan["lamps"]:
		if l["place"] == "grotto" and (plan["props"] as Array).any(func(row): return row[1] == "caps"):
			out.append(l)
		elif l["place"] == "hall":
			out.append(l.merged({"r": mini(int(l["r"]), DAY_REACH)}, true))
	for row: Array in plan["props"]:
		if str(row[1]) == "embers":
			out.append({"x": row[0].x * 16 + 8, "y": row[0].y * 16 + 8, "r": EMBERS_REACH, "place": "wall", "fire": true})
	return out
