extends RefCounted
## WHERE THE LITTLE CRITTERS LIVE (critters.gd): a boulder's top, a rock face, flowers, the water's edge, a light at
## night. It only ever reads the land. Every place is looked at again while something sits on it (`holds`), so nothing is
## left hanging on rock that has been dug away.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const PX := 0.8
const TILE := 32.0
const CHUNK := 16                    # tiles
const TRIES := 14

## Where on a piece's picture something may crawl, in its own pixels: [its box, lying flat?], and for some the back edge it
## can go over to hide: [from x, to x, y]. Read off the pictures by eye.
const ROCKS := {
	"boulder": {"at": [[Rect2(14, 4, 32, 10), true], [Rect2(24, 22, 14, 15), false]], "edge": [18, 44, 1]},
	"boulder_b": {"at": [[Rect2(16, 6, 32, 14), true]], "edge": [26, 46, 1]},
	"boulder_c": {"at": [[Rect2(23, 14, 11, 17), false]], "edge": [30, 38, 1]},
	"cairn_a": {"at": [[Rect2(14, 42, 28, 2), true], [Rect2(12, 53, 38, 3), true]]},
	"cairn_b": {"at": [[Rect2(8, 49, 22, 4), true], [Rect2(34, 41, 20, 1), true]]},
	"stone_a": {"at": [[Rect2(14, 24, 20, 36), false]]},
	"stone_b": {"at": [[Rect2(27, 22, 10, 20), false], [Rect2(20, 44, 11, 16), false]]},
}
const FACE_LOW := 11.0               # a rock face, from its foot up (world units): clear of the stones along it...
const FACE_HIGH := 38.0              # ...and of its lip
const FACE_THIN := 24.0              # rock a single tile deep shows less of a face
const OPEN_MOOR := [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH]

var c                                # critters.gd
var map: LandMap
var game
var dice: RandomNumberGenerator


# --- What a place is like --------------------------------------------------------------------------------------------

func tile_of(at: Vector2) -> Vector2i:
	return Vector2i((at / TILE).floor())


## Not for them: a base, a boss's ground, the Scrapyard, the Hound Den.
func barred(t: Vector2i) -> bool:
	var i := LandMap.key(t.x, t.y)
	if map.laid.has(i) or game.homes != null and (game.homes.walls.has(i) or game.homes.taken.has(i)):
		return true
	if game.crown_plan.get("ok", false) and (game.crown_plan["yard"] as Rect2i).has_point(t):
		return true
	return game.deep != null and game.deep.holds(t) or game.den != null and game.den.holds(t)


## Is it by anything that somebody built, or in a room?
func at_home(t: Vector2i) -> bool:
	var h = game.homes
	if h == null or h.walls.is_empty() and h.things.is_empty() and map.laid.is_empty():
		return false
	for y in range(-3, 4):
		for x in range(-3, 4):
			var i := LandMap.key(t.x + x, t.y + y)
			if map.laid.has(i) or h.walls.has(i) or h.taken.has(i):
				return true
	return false


func by_something_to_use(at: Vector2) -> bool:
	for it in game.interactables:
		var w = it.get("at")
		if w is Vector2 and at.distance_squared_to(w) < 44.0 * 44.0:
			return true
	return false


func snowy(at: Vector2) -> bool:
	return Snow.depth(map, at.x / TILE, at.y / TILE) > 0.8 and map.kind(tile_of(at).x, tile_of(at).y) != LandMap.FLOOR


## May something on the ground go from one place to the other?
func open_way(at: Vector2, from: Vector2) -> bool:
	var t := tile_of(at)
	return map.walkable(t.x, t.y) and not barred(t) and (c.nav == null or c.nav.clear(from, at))


## A place to go that is away from `from`: straight off if it can, round the side if not.
func way_off(feet: Vector2, from: Vector2, far: float, d: RandomNumberGenerator) -> Vector2:
	var off := (feet - from).normalized() if feet.distance_to(from) > 1.0 else Vector2.RIGHT.rotated(d.randf() * TAU)
	off = off.rotated(d.randf_range(-0.3, 0.3))
	for turn in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var at: Vector2 = feet + off.rotated(turn) * far
		if open_way(at, feet):
			return at
	return feet + off * 4.0


## Is what something sits on still there?
func holds(spot: Dictionary, feet: Vector2) -> bool:
	if spot.has("face"):
		var x := floori(feet.x / TILE)
		return map.is_rock(x, spot["face"]) and not map.is_rock(x, int(spot["face"]) + 1)
	if spot.has("thing"):
		return not map.gone.has(LandMap.thing_key(spot["thing"]))
	if spot.has("plant"):
		return not map.is_picked(spot["plant"].x, spot["plant"].y)
	if spot.has("light"):
		return c.lights.any(func(l): return l["at"].distance_to(spot["light"]) < 8.0)
	return true


# --- Finding one -----------------------------------------------------------------------------------------------------

func _tile_in(area: Rect2) -> Vector2i:
	return tile_of(area.position + Vector2(dice.randf(), dice.randf()) * area.size)


func _chunk_in(area: Rect2) -> Vector2i:
	return _chunk_of(_tile_in(area))


func _chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(t.x >> 4, t.y >> 4)


## A place for one of this kind somewhere in `area`, or {}; whether it may be there is for critters.gd to say.
func find(kind: String, area: Rect2) -> Dictionary:
	match kind:
		"beetle", "snail":
			return _rock(area) if dice.randf() < 0.55 else (_face(area, false) if dice.randf() < 0.4 else _ground(area, OPEN_MOOR + [LandMap.PATH]))
		"spider":
			return _face(area, true) if dice.randf() < 0.8 else _rock(area)
		"woodlouse":
			return _ground(area, [LandMap.FLOOR]) if dice.randf() < 0.7 else _face(area, true)
		"glow_worm":
			return _ground(area, [LandMap.GRASS])
		"butterfly_cream", "butterfly_blue", "bee":
			return _flower(area)
		"dragonfly":
			return _over_water(area)
		"moth":
			return _face(area, true) if dice.randf() < 0.3 else _light(area)
		"bird":
			return _ground(area, OPEN_MOOR + [LandMap.PATH])
		"frog":
			return _bank(area)
	return _snow(area)


func _rock(area: Rect2) -> Dictionary:
	var ch := _chunk_in(area)
	var list := map.things_in(ch.x, ch.y)
	for k in mini(TRIES, list.size()):
		var t: Dictionary = list[dice.randi() % list.size()]
		var art: Dictionary = Painter.art.get(str(t.get("n", "")), {})
		if not ROCKS.has(art.get("piece", "")):
			continue
		var r: Dictionary = ROCKS[art["piece"]]
		var foot: Array = art["foot"]
		var foot_at := Vector2(float(t["x"]), float(t["y"])) * 2.0
		var way := -PX if t.get("f", false) else PX
		var side: Array = r["at"][dice.randi() % r["at"].size()]
		var b: Rect2 = side[0]
		var xs := [foot_at.x + (b.position.x - float(foot[0])) * way, foot_at.x + (b.end.x - float(foot[0])) * way]
		var box := Rect2(minf(xs[0], xs[1]), (float(foot[1]) - b.end.y) * PX, b.size.x * PX, b.size.y * PX)
		# (All along it: one end of a boulder may stand over the edge of a boss's ground.)
		if barred(tile_of(Vector2(box.position.x, foot_at.y))) or barred(tile_of(Vector2(box.end.x, foot_at.y))):
			continue
		var spot := {"on": "wall", "thing": t, "flat": side[1], "box": box, "lift": dice.randf_range(box.position.y, box.end.y),
				"at": Vector2(dice.randf_range(box.position.x, box.end.x), foot_at.y)}
		if r.has("edge"):
			var e: Array = r["edge"]
			var a: float = foot_at.x + (e[0] - float(foot[0])) * way
			var z: float = foot_at.x + (e[1] - float(foot[0])) * way
			spot["edge"] = [minf(a, z), maxf(a, z), (float(foot[1]) - e[2]) * PX]
		return spot
	return {}


## A rock face that looks at you: rock with open ground (or, `under`, the floor of a cave) at its foot.
func _face(area: Rect2, under: bool) -> Dictionary:
	for k in TRIES:
		var t := _tile_in(area)
		if not _is_face(t, under):
			continue
		var x0 := t.x
		var x1 := t.x
		while t.x - x0 < 3 and _is_face(Vector2i(x0 - 1, t.y), under):
			x0 -= 1
		while x1 - t.x < 3 and _is_face(Vector2i(x1 + 1, t.y), under):
			x1 += 1
		var high := FACE_HIGH if map.is_rock(t.x, t.y - 1) else FACE_THIN
		var box := Rect2(x0 * TILE + 7.0, FACE_LOW, (x1 + 1 - x0) * TILE - 14.0, high - FACE_LOW)
		var spot := {"on": "wall", "face": t.y, "flat": false, "box": box, "lift": dice.randf_range(box.position.y, box.end.y),
				"at": Vector2(clampf((t.x + dice.randf()) * TILE, box.position.x, box.end.x), (t.y + 1) * TILE)}
		if under and high == FACE_HIGH and dice.randf() < 0.35:
			spot["top"] = high
		return spot
	return {}


func _is_face(t: Vector2i, under: bool) -> bool:
	return map.is_rock(t.x, t.y) and not map.is_rock(t.x, t.y + 1) and (map.kind(t.x, t.y + 1) == LandMap.FLOOR) == under and map.kind(t.x, t.y + 1) != LandMap.WATER and not barred(t + Vector2i.DOWN)


func _ground(area: Rect2, kinds: Array) -> Dictionary:
	for k in TRIES:
		var t := _tile_in(area)
		var at := (Vector2(t) + Vector2(dice.randf_range(0.2, 0.8), dice.randf_range(0.2, 0.8))) * TILE
		if map.kind(t.x, t.y) in kinds and open_way(at, at) and Snow.depth(map, t.x, t.y) < -0.5:
			return {"on": "ground", "at": at}
	return {}


func _snow(area: Rect2) -> Dictionary:
	for k in TRIES:
		var t := _tile_in(area)
		var at := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
		if snowy(at) and open_way(at, at):
			return {"on": "ground", "at": at}
	return {}


func _flower(area: Rect2) -> Dictionary:
	var g := flower_in(area)
	return {} if g.is_empty() else {"at": g["at"], "goal": g}


## Something in flower: a bed's tall clumps, heather or gorse. {at, lift, plant or thing}.
func flower_in(area: Rect2) -> Dictionary:
	var ch := _chunk_in(area)
	var plants := map.plants_in(ch.x, ch.y)
	var things := map.things_in(ch.x, ch.y)
	for k in TRIES:
		var t := _tile_in(area)
		for f in LandGrow.flower_clumps(map, t.x, t.y):
			var it := _in_flower(Vector2(f[0], f[1]), dice.randf_range(12.0, 14.5), area)
			if not it.is_empty():
				return it
		if not plants.is_empty():
			var p: Dictionary = plants[dice.randi() % plants.size()]
			if str(p.get("n", "")).begins_with("heath_"):
				var it := _in_flower(Vector2(p["x"], p["y"]), dice.randf_range(17.0, 23.0), area)
				if not it.is_empty():
					return it
		if not things.is_empty():
			var g: Dictionary = things[dice.randi() % things.size()]
			if str(g.get("n", "")).begins_with("gorse_"):
				var at := Vector2(g["x"], g["y"]) * 2.0
				if area.has_point(at) and Snow.depth(map, at.x / TILE, at.y / TILE) < -0.5:
					return {"at": at + Vector2(dice.randf_range(-12, 12), 0.5), "lift": dice.randf_range(18.0, 28.0), "thing": g}
	return {}


func _in_flower(p: Vector2, lift: float, area: Rect2) -> Dictionary:
	var at := p * 2.0
	var t := tile_of(at)
	if not area.has_point(at) or map.is_picked(int(p.x), int(p.y)) or barred(t) or Snow.depth(map, t.x, t.y) > -0.5:
		return {}
	return {"at": at + Vector2(dice.randf_range(-5, 5), 0.5), "lift": lift, "plant": Vector2i(p)}


## Water: a tarn's or a pond's tiles, and the pools of the moor's streams.
func _water_in(area: Rect2) -> Vector2:
	if game.streams != null and not game.streams.streams.is_empty() and dice.randf() < 0.5:
		var s = game.streams.streams[dice.randi() % game.streams.streams.size()]
		if area.has_point(s.foot) and not s.water.is_empty():
			return s.water[dice.randi() % s.water.size()]
	for k in TRIES * 2:
		var t := _tile_in(area)
		if map.kind(t.x, t.y) == LandMap.WATER and Snow.depth(map, t.x, t.y) < -0.5:
			return (Vector2(t) + Vector2(dice.randf_range(0.25, 0.75), dice.randf_range(0.25, 0.75))) * TILE
	return Vector2.INF


func _over_water(area: Rect2) -> Dictionary:
	var w := _water_in(area)
	return {} if w == Vector2.INF else {"at": w, "goal": {"at": w, "lift": 13.0}}


## A frog's place: dry ground a hop or two from the water.
func _bank(area: Rect2) -> Dictionary:
	var w := _water_in(area)
	if w == Vector2.INF:
		return {}
	for k in 8:
		var at := w + Vector2(dice.randf_range(20.0, 30.0), 0.0).rotated(dice.randf() * TAU)
		if open_way(at, at) and map.kind(tile_of(at).x, tile_of(at).y) != LandMap.FLOOR and not _wet(at):
			return {"on": "ground", "at": at}
	return {}


func _wet(at: Vector2) -> bool:
	return game.streams != null and game.streams.streams.any(func(s): return s.water.any(func(w): return w.distance_to(at) < 18.0))


## The nearest water to jump into, or INF.
func water_by(feet: Vector2, reach: float) -> Vector2:
	var best := Vector2.INF
	var near := reach
	var t := tile_of(feet)
	for y in range(-2, 3):
		for x in range(-2, 3):
			if map.kind(t.x + x, t.y + y) == LandMap.WATER:
				var tile := Rect2(Vector2(t.x + x, t.y + y) * TILE, Vector2(TILE, TILE)).grow(-10.0)
				var at := feet.clamp(tile.position, tile.end)
				if feet.distance_to(at) < near:
					near = feet.distance_to(at)
					best = at
	if game.streams != null:
		for s in game.streams.streams:
			for w in s.water:
				if feet.distance_to(w) < near:
					near = feet.distance_to(w)
					best = w
	return best


func _light(area: Rect2) -> Dictionary:
	var ones: Array = c.lights.filter(func(l): return area.has_point(l["at"]) and (l["under"] or c.night() > 0.5))
	if ones.is_empty():
		return {}
	var g := _round_it(ones[dice.randi() % ones.size()])
	return {} if g.is_empty() else {"at": g["at"], "goal": g}


func _round_it(l: Dictionary) -> Dictionary:
	if at_home(tile_of(l["at"])) and game.homes.room_at(tile_of(l["at"]))["ok"] or c.about(l["at"], 40.0, "moth") >= 2:
		return {}
	return {"at": l["at"], "lift": l["lift"], "light": l["at"]}


func light_near(feet: Vector2) -> Dictionary:
	for l in c.lights:
		if feet.distance_to(l["at"]) < 220.0 and (l["under"] or c.night() > 0.5):
			return _round_it(l)
	return {}


## Where one that flies goes next.
func next_goal(kind: String, feet: Vector2, _d: RandomNumberGenerator) -> Dictionary:
	if kind == "moth":
		return light_near(feet)
	var round_it := Rect2(feet - Vector2(130, 100), Vector2(260, 200))
	if kind != "dragonfly":
		return flower_in(round_it)
	if dice.randf() < 0.3:
		var ch := _chunk_of(tile_of(feet))
		for t in map.things_in(ch.x, ch.y):
			var at := Vector2(t["x"], t["y"]) * 2.0
			if str(t.get("n", "")).begins_with("reeds_") and round_it.has_point(at) and dice.randf() < 0.4:
				return {"at": at + Vector2(0, 0.5), "lift": 21.0, "reed": true, "thing": t}
	var w := _water_in(round_it)
	return {} if w == Vector2.INF else {"at": w, "lift": dice.randf_range(9.0, 17.0)}
