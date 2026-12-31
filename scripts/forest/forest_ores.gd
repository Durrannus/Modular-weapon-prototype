extends RefCounted
## WHAT THE IRON HILLS HOLD (the Game Bible, "Hollowoak Forest": iron near, coal deep): iron in the rock on the near side, coal
## round the bear's cave, and three rooms shut in the rock with a Forge Spark in each. The rock is dug as the Highlands' is
## (forest_map.gd `fixed` says what is not). How much there is and where the one gives way to the other are Claude's.
##
## Only the map and plain values: `lay` runs on the thread that lays a land. The veins go by the forest's own noise, never by
## its dice, so that changing them moves nothing else.

const Plan := preload("res://scripts/forest/forest_plan.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Breath := preload("res://scripts/breath.gd")

const COAL_SHARE := 0.38               # of the hills' rock, the part nearest the bear's cave: coal lies there, iron in the rest
const WANDER := 9.0                    # tiles by which the line between them wanders
const DEEPEST := 6                     # tiles from open ground past which there is no ore: nobody would ever know of it
const IRON := 0.46                     # the noise over which a tile is ore: higher is less
const COAL := 0.44
const POCKETS := 3                     # Forge Sparks shut in the rock (two more are inside old trees)
const ROUND_PLACE := 3                 # tiles of rock round a place in the hills that cannot be dug: its walls
const ROUND_SECRET := 7                # ... and round a glade behind ancient roots, so that nobody digs round them


static func lay(gen) -> void:
	_keep(gen)
	var deep := _depth(gen)
	var rock: Array = []               # [[how far from the bear, tile]]
	var room: Array = []
	var bear: Vector2 = gen.plan.spots["bear"]["at"]
	for y in range(Plan.STRIP + 6 if gen.map.below else 4, Plan.H - (4 if gen.map.below else Plan.STRIP + 6)):
		Breath.take()
		for x in range(4, Plan.W - 4):
			var i: int = ForestMap.key(x + gen.corner.x, y + gen.corner.y)
			if gen.map.grounds[i] != ForestMap.HILLS or gen.map.kinds[i] != ForestMap.ROCK:
				continue
			var d := deep[y * Plan.W + x]
			if d <= DEEPEST:
				rock.append([bear.distance_to(Vector2(x, y)) + gen.noise(x, y, 14.0, 13) * WANDER, Vector2i(x, y)])
			if d >= 3 and d <= 7:
				room.append(Vector2(x, y))
	rock.sort()
	for n in rock.size():
		var t: Vector2i = rock[n][1]
		var coal := n < rock.size() * COAL_SHARE
		if not gen.map.fixed(t.x + gen.corner.x, t.y + gen.corner.y) and gen.noise(t.x, t.y, 7.0 if coal else 6.0, 12 if coal else 11) > (COAL if coal else IRON):
			gen.map.ores[ForestMap.key(t.x + gen.corner.x, t.y + gen.corner.y)] = 2 if coal else 1
	_pockets(gen, room)


## The rock nobody can dig: the walls of the hills' places, and what lies round a secret glade.
static func _keep(gen) -> void:
	for id: String in gen.plan.spots:
		var s: Dictionary = gen.plan.spots[id]
		if s.has("half"):
			var half: Vector2 = s["half"] + Vector2(ROUND_PLACE, ROUND_PLACE)
			gen.map.keeps.append(Rect2i(Vector2i((Vector2(s["at"]) - half).floor()) + gen.corner, Vector2i((half * 2.0).ceil()) + Vector2i.ONE))
	for r in gen.map.roots:
		if r["secret"] != ForestMap.NOWHERE:
			gen.map.keeps.append(Rect2i(r["secret"], Vector2i.ONE).grow(ROUND_SECRET))


## A spark's room is nine tiles that look like the rock round them until one of them is dug, as the Highlands' hidden rooms.
static func _pockets(gen, room: Array) -> void:
	gen.plan._shuffle(room)
	var dug: Array = []
	for apart in [30.0, 18.0, 8.0]:
		for at: Vector2 in room:
			if dug.size() < POCKETS and dug.all(func(o): return o.distance_to(at) > apart) and _all_rock(gen, at):
				dug.append(at)
				_pocket(gen, at)


static func _pocket(gen, at: Vector2) -> void:
	var tiles := PackedInt32Array()
	var kinds := PackedByteArray()
	for y in range(-1, 2):
		for x in range(-1, 2):
			var i: int = ForestMap.key(int(at.x) + x + gen.corner.x, int(at.y) + y + gen.corner.y)
			tiles.append(i)
			kinds.append(ForestMap.FLOOR)
			gen.map.ores[i] = 0
			gen.map.veil_of[i] = gen.map.veils.size()
	gen.map.veils.append({"tiles": tiles, "kinds": kinds, "things": [], "decals": [], "lamps": [], "plants": [], "animals": [],
		"spot": gen.map.spots.size()})
	gen._spot("spark", at, "pocket")


static func _all_rock(gen, at: Vector2) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var t: Vector2i = Vector2i(at) + Vector2i(x, y) + gen.corner
			if not gen.map.is_rock(t.x, t.y) or gen.map.fixed(t.x, t.y) or gen.map.veil_at(t.x, t.y) >= 0:
				return false
	return true


## How many tiles each tile of the forest is from open ground.
static func _depth(gen) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(Plan.W * Plan.H)
	out.fill(-1)
	var line := PackedInt32Array()
	for y in Plan.H:
		Breath.take()
		for x in Plan.W:
			if gen.map.walkable(x + gen.corner.x, y + gen.corner.y):
				out[y * Plan.W + x] = 0
				line.append(y * Plan.W + x)
	var n := 0
	while n < line.size():
		var at := line[n]
		n += 1
		if n & 255 == 0:
			Breath.take()
		for j: int in gen._round(at):
			if out[j] < 0:
				out[j] = out[at] + 1
				line.append(j)
	return out
