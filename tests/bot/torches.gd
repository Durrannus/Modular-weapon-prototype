extends RefCounted
## THE BOT LIGHTS ITS OWN WAY (version 173: the caves are dark until somebody puts a torch down). Every half second of
## play, whoever stands in the dark under the hill with no light near them puts a torch down on the ground at their feet,
## from the bag; with none left they make some from their wood, and with no wood they are given a few (`given` says how
## often, for the report). It is put down by the builder itself and not by the controller: aiming a torch is
## tests/highlands_dark.gd's to check, this is so that the pictures and the films show something. Used by play.gd.

const Lights := preload("res://scripts/highlands/build_lights.gd")
const Net := preload("res://scripts/net/net.gd")
const EVERY := 30                # frames between two looks
const DIM := 0.3                 # darker than this at their feet (0 to 1) is dark
const APART := 5.0               # tiles between two of its torches

static var put := 0
static var given := 0


static func keep(g, frame: int) -> void:
	if g == null or frame % EVERY != 0 or Net.online() or g.homes == null or g.land == null or g.tools == null:
		return
	for i in g.players.size():
		var p = g.players[i]
		if not is_instance_valid(p) or not p.visible:
			continue
		var t: Vector2i = g.homes.tile_of(p.global_position)
		if not g.map.inside(t.x, t.y) or g.map.kind(t.x, t.y) != g.map.FLOOR or g.land.light_at(p.global_position).get_luminance() > DIM:
			continue
		if g.homes.lamps_put.any(func(l): return Vector2(float(l["x"]) / 16.0 - t.x, float(l["y"]) / 16.0 - t.y).length() < APART):
			continue
		_one(g, i, t)


static func _one(g, i: int, t: Vector2i) -> void:
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i.ZERO]:
		if g.homes.why_not(Lights.TORCH, t + d) != "":
			continue
		var bag = g.tools.bag_of(i)
		if bag.count(Lights.TORCH) == 0 and bag.count(Lights.WOOD) > 0 and bag.room(Lights.TORCH) >= Lights.MAKES:
			bag.take(Lights.WOOD, 1)
			bag.add(Lights.TORCH, Lights.MAKES)
		if bag.count(Lights.TORCH) > 0:
			bag.take(Lights.TORCH, 1)
		else:
			given += 1
		if g.homes.put(Lights.TORCH, t + d, t) == "":
			put += 1
		return
