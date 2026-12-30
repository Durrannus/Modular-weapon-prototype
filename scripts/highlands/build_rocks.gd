extends RefCounted
## RAW STONE PUT BACK INTO THE LAND (version 172; Darren, 29 December 2026: "can seem to drag thing onto hotbar like rock
## anymore", and to whether he wants to place it from there: "yes"). A stone in the bag becomes a tile of plain rock,
## one tile from whoever puts it there (build.gd `place`, kind "rock"); mined, it gives the stone back. The rock is the
## land's own (`LandMap.fill`, as a rockslide's: saved with the land's changes as "filled").
##
## It never shuts anything in for good: not on a place's own ground (build.gd `_zone`), and not where it would close off
## a pocket with a place's ground, a chest of the land's, a helper or a player without a pickaxe in it (`_shuts_in`).
## A player with a pickaxe can always dig out, so they may wall themselves in for the night.
## Static; no state of its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const MOST := 1200                # a stretch of open ground bigger than this is not shut in

static var _asked: Array = []     # what `_shuts_in` was last asked, and what it said (asked every tick while aiming)


static func why_not(homes, t: Vector2i) -> String:
	var why: String = homes._free(t, true)
	if why != "":
		return why
	if homes.map.fixed(t.x, t.y) or homes.map.kind(t.x, t.y) == LandMap.WATER:
		return "Not here"
	if homes.map.laid.has(homes.key(t)):
		return "Not on a floor"
	if homes._under_torch(t):
		return "A torch hangs here"
	return "It would shut the way" if _shuts_in(homes, t) else ""


static func put(homes, t: Vector2i) -> void:
	homes.map.fill(t.x, t.y, LandMap.ROCK)
	if homes.land != null:
		homes.land.changed(t)
	var nav = homes._nav()
	if nav != null:
		nav.tile_changed(t)
	homes._lean_round(t)
	homes._rebox(homes.key(t))


## Would rock on tile t close off a pocket that holds what must stay within reach?
static func _shuts_in(homes, t: Vector2i) -> bool:
	var at: Array = []
	for p in homes.players:
		at.append(homes.tile_of(p.global_position) if is_instance_valid(p) else Vector2i.ZERO)
	var ask := [t, homes.touched, homes._shut, homes.map.dug.size(), homes.map.filled.size(), at]
	if _asked.size() == 2 and _asked[0] == ask:
		return _asked[1]
	var out := false
	var ways := _ways(homes, t)
	if ways.size() > 1:
		for from: Vector2i in ways:
			var pocket := _pocket(homes, from, t)
			if not pocket.is_empty() and _holds(homes, pocket):
				out = true
				break
	elif ways.size() == 1 and not homes.map.walkable(t.x, t.y):
		out = false
	_asked = [ask, out]
	return out


## One tile of each stretch of open ground round t that would no longer meet round it (of its eight neighbours): with
## one or none, nothing is parted.
static func _ways(homes, t: Vector2i) -> Array:
	var ring: Array = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var open: Array = ring.map(func(d): return _way(homes, t + d))
	var out: Array = []
	for n in [0, 2, 4, 6]:                    # (the four sides: a corner alone is no way through)
		if not open[n]:
			continue
		# The first of its stretch, going round: the ground just before it, side and corner, is not both open.
		if not (open[(n + 7) % 8] and open[(n + 6) % 8]):
			out.append(t + ring[n])
	return out


static func _way(homes, t: Vector2i) -> bool:
	return homes.map.walkable(t.x, t.y) and not homes.walls.has(homes.key(t))


## The open ground reached from `from` with rock on `rock`: its tiles, or {} when it goes on past MOST.
static func _pocket(homes, from: Vector2i, rock: Vector2i) -> Dictionary:
	var seen := {homes.key(from): true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d in homes.SIDES:
			var o: Vector2i = t + d
			if o == rock or seen.has(homes.key(o)) or not _way(homes, o):
				continue
			seen[homes.key(o)] = true
			todo.append(o)
		if seen.size() > MOST:
			return {}
	return seen


static func _holds(homes, pocket: Dictionary) -> bool:
	for i in homes.players.size():
		var p = homes.players[i]
		if is_instance_valid(p) and pocket.has(homes.key(homes.tile_of(p.global_position))) and homes.tools != null and not homes.tools._has(i, 1):
			return true
	for k in homes.standers:
		if pocket.has(k):
			return true
	var game = homes.game
	if game != null and "loot" in game and game.loot != null:
		for n in game.loot.chests.size():
			var c: Dictionary = game.loot.chests[n]
			if not bool(c["gone"]) and not game.loot.is_store(n) and pocket.has(homes.key(c["plan"]["tile"])):
				return true
	for k in pocket:
		if homes._zone(homes.tile_at(k)) != "":
			return true
	return false
