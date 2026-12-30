extends RefCounted
## CRAFTING FROM THE CHESTS NEARBY, and which recipes a station shows (23 December 2026; README "Crafting from chests").
##
## The Bible (Items doc, "Crafting, materials and potions"): "forge, workbench, smelter and anvil use materials from
## chests within a few tiles as well as your inventory", and "Recipes show once you have held every ingredient.
## Exception: the goat-hide rug shows as soon as Pip asks for it."
##
## Only chests somebody put down count (loot.gd's stores), never one of the land's own. What you carry goes first, the
## nearest chest after it. Nothing here is saved but what a character has held (bag.gd `seen`, in its save as "held").
##
## Since version 172 (Darren, 29 December 2026) a recipe shows for good once its MATERIAL was held once, dim with what is
## missing: "once you have the material once it shows everything built from it" (`material_of`; it took every ingredient
## before). And chests lend from further off: "let the crafting stations use nearby nearby chests".
##
## Claude's: how far "a few tiles" is (12 from where you stand, 6 before version 172: any room and most yards); that it works at every station and by hand; that
## something lying in a chest beside you counts as held; the recipes that are never hidden (ALWAYS); that a character
## from before this has every recipe it could see.

const Bag := preload("res://scripts/highlands/bag.gd")
const TILE := 32.0
static var TILES := 12.0         # how far a chest may stand from you (0: only what you carry)
static var ALL := 0.0            # 0: a recipe shows once its material has been held; 1: all show
## Never hidden: the first station, and all that Pip's room asks for with what leads there.
const ALWAYS := ["workbench", "smelter", "tin_bar", "wall_wood", "wall_stone", "door_wood", "tin_lantern", "bedroll", "table", "chair"]


## The chests player i can reach into, nearest first (as loot.gd counts them).
static func by(loot, players: Array, i: int) -> Array:
	var out: Array = []
	if loot == null or TILES <= 0.0 or i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return out
	var at: Vector2 = players[i].global_position
	for k in loot.chests.size():
		var ch: Dictionary = loot.chests[k]
		if not bool(ch["store"]) or bool(ch["gone"]):
			continue
		var d := at.distance_to((Vector2(ch["plan"]["tile"]) + Vector2(0.5, 0.5)) * TILE)
		if d <= TILES * TILE:
			out.append([d, k])
	out.sort_custom(func(a, b): return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	return out.map(func(e): return e[1])


## How many of a thing lie in these chests.
static func inside(loot, near: Array, item: String) -> int:
	var n := 0
	for k in near:
		for s in loot.chests[k]["slots"]:
			if str(s[0]) == item:
				n += int(s[1])
	return n


## Takes n of a thing, what the bag holds first and the rest out of the chests. False, and nothing taken, if there are
## not that many.
static func take(loot, near: Array, bag: Bag, item: String, n: int) -> bool:
	var own := mini(bag.count(item), n)
	if own + inside(loot, near, item) < n:
		return false
	bag.take(item, own)
	var left := n - own
	for k in near:
		var slots: Array = loot.chests[k]["slots"]
		for m in range(slots.size() - 1, -1, -1):
			if left <= 0:
				return true
			if str(slots[m][0]) != item:
				continue
			var less := mini(int(slots[m][1]), left)
			slots[m][1] = int(slots[m][1]) - less
			left -= less
			if int(slots[m][1]) <= 0:
				slots.remove_at(m)
	return true


## Does a recipe show for whoever carries this bag? (One that takes nothing, as the Field Anvil, always does.)
static func shows(key: String, needs: Dictionary, bag: Bag, loot, near: Array) -> bool:
	if ALL > 0.5 or key in ALWAYS:
		return true
	var from := material_of(needs)
	return from.is_empty() or from.any(func(item): return bag.has_held(str(item)) or inside(loot, near, str(item)) > 0)


## What a thing is made FROM: its metal, as a bar or as the ore it comes from, whatever else goes in; or, with no metal in
## it, each thing it takes (but not the bottle a potion is drunk from). Holding any one of these once shows it for good.
static func material_of(needs: Dictionary) -> Array:
	var bars: Array = needs.keys().filter(func(item): return str(item).ends_with("_bar"))
	if not bars.is_empty():
		return bars + bars.map(func(item): return str(item).trim_suffix("_bar") + "_ore")
	var ores: Array = needs.keys().filter(func(item): return str(item).ends_with("_ore"))
	if not ores.is_empty():
		return ores
	return needs.keys().filter(func(item): return str(item) != "water_bottle")
