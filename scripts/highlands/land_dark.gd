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
## STILL LIT: the Fault's crystals, the Scrapyard's fires, the Deep Quarry's round by its own lanterns (the way in is dark;
## the round is never darker than `ROUND_LIGHT`, or the fight could not be read: `round_dark`), and all that is not a lamp of the land's (Forge Sparks, glowing plants, waystones, the altar, the Roost, the
## cave mouth). In the Hound Den: the grotto's glowing caps, the daylight that falls into the first hall, and the dead
## adventurer's last embers (`den_lamps`). Static; no state of its own. What stays and what goes is Claude's reading.

const LandMap := preload("res://scripts/highlands/land_map.gd")

const LANTERN := "lantern"
const DAY_REACH := 46                # the daylight under the hole in the Den's first hall (was 74: the whole hall)
const ROUND := 9.5                   # tiles from the middle of the Shale Wyrm's round to its wall (deep_quarry_plan.gd)
const ROUND_OUT := Vector2(0.5, 3.5) # and how far past that its own faint light is all there, and gone
const EMBERS_REACH := 26             # the embers in the den (the map's pixels, 16 to a tile)

## How much light there is in the Shale Wyrm's round away from its lanterns (Darren, 30 December: "keep lit but darken it a
## bit as it looked fully sunlit"): of daylight, before what the lanterns add.
static var ROUND_LIGHT := 0.5
static var ROUND_GLOW := 0.35        # what all its lanterns together leave on the floor in the middle: this much of a lamp's own warm light
static var _shown := Vector2(0.5, 0.35)  # (the two above as the land was last painted)
static var ROUND_REACH := 92         # and how far each lantern's own pool goes (the map's pixels)


## Takes every lantern and every lamp off the land and out of what still lies hidden in it, but those whose fire or
## glow is seen. `fault`, `deep`, `crown`: those places' plans. The lantern posts that stood in the open land till now.
static func put_out(map: LandMap, fault: Dictionary, deep: Dictionary, crown: Dictionary) -> Array:
	var stay := {}
	for l in fault.get("lamps", []):
		stay[_key(l)] = true
	var yard: Rect2i = crown.get("yard", Rect2i()) if crown.get("yard") is Rect2i else Rect2i()
	# (Of the round's lamps only the lanterns: the ones nobody could see, in its middle and between, lit it like the open moor.)
	var round_: Array = deep.get("lamps", []) if bool(deep.get("ok", false)) else []
	if bool(deep.get("ok", false)):
		map.round_at = deep["middle"]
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
	for l in map.lamps + (map.veils[int(deep["veil"])]["lamps"] if deep.has("veil") else []):
		if round_.has(Vector2i(int(l["x"]) / LandMap.TILE_PX, int(l["y"]) / LandMap.TILE_PX)):
			l["r"] = ROUND_REACH
	for veil: Dictionary in map.veils:
		veil["lamps"] = (veil["lamps"] as Array).filter(keeps)
		veil["things"] = (veil["things"] as Array).filter(func(th): return str(th["n"]) != LANTERN or keeps.call(th))
	return posts


## How dark this tile may be at most, by the round's own faint light: 1 anywhere else, and as long as nobody has broken through
## to it. (LandLight.make, on the painting threads.)
static func round_dark(m: LandMap, x: int, y: int) -> float:
	var at: Vector2i = m.round_at
	if at.x < 0 or absi(x - at.x) > 14 or absi(y - at.y) > 14 or m.veil_of.has(at.y * LandMap.SIZE + at.x):
		return 1.0
	var share := 1.0 - smoothstep(ROUND + ROUND_OUT.x, ROUND + ROUND_OUT.y, Vector2(x - at.x, y - at.y).length())
	return 1.0 - share * clampf((ROUND_LIGHT - 0.1) / 0.9, 0.0, 1.0)


## The glow of all the round's lanterns together, over its whole floor: x, y (its middle, the map's pixels), reach, strength (0
## while it is shut). No light of its own: the far ends of nine pools, which add up. (Drawn by highlands_light.gdshader.)
static func round_glow(m: LandMap) -> Vector4:
	var at: Vector2i = m.round_at
	if at.x < 0 or m.veil_of.has(at.y * LandMap.SIZE + at.x):
		return Vector4.ZERO
	return Vector4(at.x * 16.0 + 8.0, at.y * 16.0 + 8.0, (ROUND + 1.6) * 16.0, ROUND_GLOW)


## The lab changed how much light the round has: the land round it is lit afresh.
static func changed(land) -> void:
	if _shown == Vector2(ROUND_LIGHT, ROUND_GLOW) or land == null or land.map == null or land.map.round_at.x < 0:
		return
	_shown = Vector2(ROUND_LIGHT, ROUND_GLOW)
	for y in range(-16, 17, 8):
		for x in range(-16, 17, 8):
			land.changed(land.map.round_at + Vector2i(x, y), true)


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
