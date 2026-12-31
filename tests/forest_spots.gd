extends RefCounted
## PLACES FOR THE CHECKS THAT NEED THE FOREST OF A WORLD (it has no box of its own: scripts/highlands/world_shape.gd). `b`: biomes.gd `all[0]`.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const Ways := preload("res://scripts/highlands/forest_ways.gd")


## So many tiles out of the forest from where its way `k` comes in (0: its main one), below 0 in it (tiles, from the way's middle).
static func by_way(b: Dictionary, out: float, k := 0) -> Vector2:
	var gate := Ways.gate_of(b["ways"][k])
	return Vector2(gate["at"]) + Vector2(gate["out"]) * out


## The middle of it: always its own ground, once it is there.
static func middle(b: Dictionary) -> Vector2:
	return b["shape"].at(0.5, 0.5).floor()


## Is that tile its own?
static func owns(b: Dictionary, t: Vector2i) -> bool:
	return LandMap.WHOLE.has_point(t) and b["shape"].owner_of(t.x, t.y) != Shape.NOBODY


## `m`'s tiles that are its own, what each is and what shuts it, as one word.
static func ground(m: LandMap, b: Dictionary) -> String:
	var out := PackedByteArray()
	for y in range(b["box"].position.y, b["box"].end.y):
		for run: Vector2i in b["shape"].runs(y):
			out.append_array(m.kinds.slice(LandMap.key(run.x, y), LandMap.key(run.y, y)))
			out.append_array(m.thick.slice(LandMap.key(run.x, y), LandMap.key(run.y, y)))
	return out.hex_encode().md5_text()


## The nearest tile of it that can be walked on to a place in it.
static func open_by(g, b: Dictionary, at: Vector2i) -> Vector2i:
	for r in 60:
		for y in range(at.y - r, at.y + r + 1):
			for x in range(at.x - r, at.x + r + 1):
				if maxi(absi(x - at.x), absi(y - at.y)) == r and owns(b, Vector2i(x, y)) and g.map.walkable(x, y):
					return Vector2i(x, y)
	return LandMap.NOWHERE
