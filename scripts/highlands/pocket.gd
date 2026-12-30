extends RefCounted
## Opens a pocket that lay in the rock (a Forge Spark's, a grotto behind a crack): somebody dug into tile `first` of it,
## and the rest of its tiles are dug floor too, at once, on the screen and for the enemies' way round. The land's save
## keeps them as it keeps any digging.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")


static func open(game, map: LandMap, land, room: Array, first: Vector2i) -> void:
	var nav = game.foes.nav if game != null and "foes" in game and game.foes != null else null
	for t: Vector2i in room:
		if t != first and map.dig(t.x, t.y) >= 0:
			if land != null:
				land.changed(t)
			if nav != null:
				nav.tile_changed(t)
	if game != null and "homes" in game and game.homes != null:
		game.homes.opened(room)              # (a wall built on the pocket's rock drops as an item)
	show(land, room)


## Painted at once: with the land helper a whole chunk at a time, once for each the pocket reaches into.
static func show(land, room: Array) -> void:
	var seen := {}
	for t: Vector2i in room:
		var key := LandMap.chunk_key(floori(float(t.x) / LandMap.CHUNK), floori(float(t.y) / LandMap.CHUNK))
		if land != null and land.has_method("dug_now") and (not seen.has(key) or not LandHelper.quick()):
			seen[key] = true
			land.dug_now(t)
