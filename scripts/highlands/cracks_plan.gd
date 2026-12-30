extends RefCounted
## WHERE THE CRACKS IN THE ROCK ARE, AND THE GROTTOS BEHIND THEM (the Game Bible, Highlands doc, "Filling the empty
## stretches"; Darren's pick of 29 December 2026). A split in a rock face beside a way, a few tiles of plain rock behind
## it, and then a small grotto. What is in one and what happens there is cracks.gd's.
##
## Laid as the Forge Sparks' pockets are: a grotto stays plain rock until somebody digs into it (cracks.gd then opens the
## rest of it, which the world's save keeps as any digging), so nothing here changes how a land is made and older worlds
## have them too. Worked out once for a world, after every place and the beacons are on it and clear of them all; from
## then on the world's save says where they lie. It runs on the thread that lays the land: the map and plain values only.
## Every number here is Claude's.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const BeaconsPlan := preload("res://scripts/highlands/beacons_plan.gd")

const KINDS := ["crystal", "bats", "cache", "frozen"]     # ("frozen" only in the snow, and nothing else there)
const MOST := 14
const APART := 26.0                  # tiles between two of them
const FROM_HOME := 30.0              # tiles from the forge's cave, at least
const WORTH := 26                    # the walk to the nearest thing worth remembering is at least this far (steps)
const BY_WAY := 5                    # a trodden path runs within this many tiles
const OF_PLACE := 15.0               # tiles from a named place's middle
const DEEP := [3, 4, 5]              # tiles of rock between the face and the grotto
const WIDE := [5, 6, 7]
const TALL := [4, 5]
const DEALS := 60                    # how often what each is is dealt afresh, for the best


## [{tile (the open ground before the crack), deep, wide, tall, kind}]. As BeaconsPlan.make.
static func make(map: LandMap, g: Dictionary, walks, kept = null) -> Array:
	if kept is Array:
		return _read(map, kept)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the cracks in the rock"])
	var out: Array = []
	var found: Array = []
	for y in range(map.region.position.y + 12, map.region.end.y - 6):
		for x in range(map.region.position.x + 8, map.region.end.x - 8):
			if map.kind(x, y - 1) != LandMap.ROCK or not map.walkable(x, y) or not map.walkable(x, y + 1):
				continue
			var t := Vector2i(x, y)
			var far: int = walks.walk(t)
			if far >= WORTH and far < walks.FAR and Vector2(t).distance_to(Vector2(map.mouth)) >= FROM_HOME:
				found.append([far, t])
	found.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for f in found:
		if out.size() >= MOST:
			break
		var t: Vector2i = f[1]
		if walks.walk(t) < WORTH or out.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < APART):
			continue
		if not _face(g, t) or not BeaconsPlan.by_way(map, t, BY_WAY) or not _apart(g, t):
			continue
		for n in 4:
			var c := {"tile": t, "deep": DEEP[rng.randi() % DEEP.size()], "wide": WIDE[rng.randi() % WIDE.size()], "tall": TALL[rng.randi() % TALL.size()], "kind": ""}
			if _fits(g, c):
				out.append(c)
				walks.add([t])
				break
	_kinds(map, out, rng)
	return out


## The rock between the face and the grotto, from the face in.
static func way(c: Dictionary) -> Array:
	return range(int(c["deep"])).map(func(n): return (c["tile"] as Vector2i) - Vector2i(0, n + 1))


## The grotto's own tiles: a room with its corners left rock, one of them deeper.
static func room(c: Dictionary) -> Array:
	var out: Array = []
	var w := int(c["wide"])
	var h := int(c["tall"])
	var o := corner(c)
	var bite := posmod((c["tile"] as Vector2i).x * 5 + (c["tile"] as Vector2i).y * 3, 4)
	for j in h:
		for i in w:
			var from_side := mini(i, w - 1 - i)
			var from_end := mini(j, h - 1 - j)
			if from_side + from_end == 0:
				continue
			var n := (1 if i * 2 >= w else 0) + (2 if j * 2 >= h else 0)
			if n == bite and from_side + from_end == 1 and o.x + i != (c["tile"] as Vector2i).x:
				continue
			out.append(o + Vector2i(i, j))
	return out


## The grotto's top left corner.
static func corner(c: Dictionary) -> Vector2i:
	var t: Vector2i = c["tile"]
	var lean := posmod(t.x * 7 + t.y * 11, 3) - 1
	return Vector2i(t.x - int(c["wide"]) / 2 + lean, t.y - int(c["deep"]) - int(c["tall"]))


## The middle of its floor (tiles).
static func middle(c: Dictionary) -> Vector2:
	return Vector2(corner(c)) + Vector2(float(c["wide"]), float(c["tall"])) * 0.5


## Plain grey rock three wide before you, and open ground in front of it with nothing on it that stays.
static func _face(g: Dictionary, t: Vector2i) -> bool:
	var map: LandMap = g["map"]
	for i in range(-1, 2):
		if map.kind(t.x + i, t.y - 1) != LandMap.ROCK or map.kind(t.x + i, t.y - 2) != LandMap.ROCK or not map.walkable(t.x + i, t.y) or map.kind(t.x + i, t.y) == LandMap.FLOOR:
			return false
		for j in range(-2, 3):
			var u := t + Vector2i(i, j)
			if g["used"].has(u) or (j >= 0 and g["taken"].has(u)):
				return false
	for i in range(-3, 4):               # (nor by granite: its dark side would stand next to the split)
		if map.is_granite(t.x + i, t.y - 1):
			return false
	return SitesPlan._no_trees(map, Rect2i(t.x - 1, t.y, 3, 3))


static func _apart(g: Dictionary, t: Vector2i) -> bool:
	var c := Vector2(t)
	for name in g["map"].sites:
		if (g["map"].sites[name]["at"] as Vector2).distance_to(c) < OF_PLACE:
			return false
	for b in g["busy"]:
		if (b[0] as Vector2).distance_to(c) < float(b[1]) + 3.0:
			return false
	return true


## Is all its rock plain, nobody else's, and rock all round it?
static func _fits(g: Dictionary, c: Dictionary) -> bool:
	var map: LandMap = g["map"]
	var o := corner(c)
	var r := Rect2i(o, Vector2i(int(c["wide"]), int(c["tall"])))
	if not map.region.grow(-5).encloses(r.grow(2)):
		return false
	for k: Rect2i in map.keeps:
		if k.intersects(r.grow(2)):
			return false
	for b in g["busy"]:
		if r.grow(2).has_point(Vector2i((b[0] as Vector2).floor())) or (b[0] as Vector2).distance_to(middle(c)) < float(b[1]) + 2.0:
			return false
	for y in range(r.position.y - 2, r.end.y + 2):
		for x in range(r.position.x - 2, r.end.x + 2):
			var inside := r.has_point(Vector2i(x, y))
			if not _plain(g, x, y, inside):
				return false
	for t: Vector2i in way(c):
		for i in range(-1, 2):
			if not _plain(g, t.x + i, t.y, i == 0) and t.y < (c["tile"] as Vector2i).y - 1:
				return false
	return true


static func _plain(g: Dictionary, x: int, y: int, grey: bool) -> bool:
	var map: LandMap = g["map"]
	var k := map.kind(x, y)
	if (k != LandMap.ROCK if grey else not LandMap.rocky(k)):
		return false
	return not map.is_granite(x, y) and map.veil_at(x, y) < 0 and not map.fixed(x, y) and not g["used"].has(Vector2i(x, y)) and not map.clad.has(y * LandMap.SIZE + x)


## What each of them is: ice in the snow; elsewhere never the same as its nearest, nor as the next one on where that can
## be. Dealt a few times over, and the best of them kept.
static func _kinds(map: LandMap, plan: Array, rng: RandomNumberGenerator) -> void:
	var near: Array = []
	for c in plan:
		var others := range(plan.size()).filter(func(k): return plan[k] != c)
		others.sort_custom(func(a, b): return Vector2(plan[a]["tile"]).distance_to(Vector2(c["tile"])) < Vector2(plan[b]["tile"]).distance_to(Vector2(c["tile"])))
		near.append(others.slice(0, 2))
	var best: Array = []
	var least := 1 << 20
	for n in DEALS:
		var dealt: Array = plan.map(func(c): return "frozen" if Snow.depth(map, float(c["tile"].x) + 0.5, float(c["tile"].y) - 1.0) > 0.0 else "")
		for i in plan.size():
			if dealt[i] == "":
				var pool := ["crystal", "bats", "cache"]
				for k in near[i]:
					pool.erase(dealt[k])
				dealt[i] = pool[rng.randi() % pool.size()]
		var bad := 0
		for i in plan.size():
			for k in near[i].size():
				if dealt[i] == dealt[near[i][k]] and dealt[i] != "frozen":
					bad += [100, 1][k]
		if bad < least:
			least = bad
			best = dealt
	for i in plan.size():
		plan[i]["kind"] = best[i]


static func stamp(map: LandMap, plan: Array) -> void:
	for c in plan:
		SitesPlan._sweep(map, Rect2i((c["tile"] as Vector2i) + Vector2i(-1, 0), Vector2i(3, 1)))


## What the world's save keeps of them: [x, y, deep, wide, tall, kind, 1 once what lay in it is taken].
static func data(plan: Array) -> Array:
	return plan.map(func(c): return [c["tile"].x, c["tile"].y, c["deep"], c["wide"], c["tall"], c["kind"], 1 if bool(c.get("taken", false)) else 0])


static func _read(map: LandMap, kept: Array) -> Array:
	var out: Array = []
	for r in kept:
		if r is Array and r.size() in [6, 7] and r.slice(0, 5).all(func(v): return v is float or v is int) and str(r[5]) in KINDS and map.inside(int(r[0]), int(r[1])) \
				and int(r[2]) in DEEP and int(r[3]) in WIDE and int(r[4]) in TALL and out.size() < MOST * 2:
			out.append({"tile": Vector2i(int(r[0]), int(r[1])), "deep": int(r[2]), "wide": int(r[3]), "tall": int(r[4]), "kind": str(r[5]), "taken": r.size() == 7 and r[6] is float and r[6] == 1.0 or r.size() == 7 and r[6] is int and r[6] == 1})
	return out
