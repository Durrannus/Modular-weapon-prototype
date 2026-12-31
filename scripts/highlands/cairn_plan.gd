extends RefCounted
## Where Cairn Field's grid, its carved stone, the loose stones and the vault are on a land (the Game Bible, Highlands
## doc, "Cairn Field (7 Dec)"): "the cairn stones lie scattered round the field, a grid is etched into the ground, and a
## carved standing stone nearby shows the pattern. Set the stones on the grid to match and the vault opens." What
## happens there is cairns.gd's.
##
## Like the other places' plans nothing here changes how the land is made (`WorldGen.GEN` stays): it is worked out from
## the land as it was made and put on it every time the world is opened, before a save's digging. It runs on the thread
## that lays the land: the map and plain values only. The same land always gives the same plan, from dice of its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")

const KINDS := ["tall", "tall", "stack", "stack", "stack"]      # the loose stones: two that stand, three stacked ones
const CELLS := 9                     # the grid's hollows, three rows of three, numbered row by row
const HALF := Vector2i(3, 2)         # tiles from the grid's middle to the edge of its rock, a little over
const STONE_UP := 3                  # the carved stone stands this many tiles above the grid's middle
const LOOSE_NEAR := 4.5              # a loose stone lies at least this far from the grid's middle (tiles) ...
const LOOSE_FAR := 13.0              # ... and at most this far
const LOOSE_APART := 4.0
const REACH := 14                    # the field's own ground is looked for this far from its middle (tiles)
const CHEST_ID := 9202               # its chest's own number in the world's save (gorge_plan.gd's is 9201)


## A thing of the land's that a loose stone could be taken for, or lost beside.
static func like_stone(name: String) -> bool:
	return ["cairn", "stone", "boulder"].any(func(w): return name.begins_with(w))


## (The smaller land's field is tighter: a stone of the land's own that lies right beside a loose one goes.)
static func _clear_beside(map: LandMap, plan: Dictionary) -> void:
	if map.form == WorldGen.FIRST:
		return
	for t in map.things:
		var it := Vector2(LandMap.tile_at(int(t["x"]), int(t["y"])))
		if like_stone(str(t["n"])) and not (t in plan["clear"]) and plan["loose"].any(func(o): return Vector2(o["tile"]).distance_to(it) < 2.9):
			(plan["clear"] as Array).append(t)


## {ok, at (the place's middle, tiles), grid (the tile its middle is on), stone (the carved stone's tile), pattern
## ([for each of the nine hollows: "", "tall" or "stack"]), loose ([{tile, kind}]), vault (as gorge_plan.gd's alcove),
## keeps, clear}. {} if the land has no Cairn Field.
static func make(map: LandMap, chest_plan: Array, folk_plan: Dictionary) -> Dictionary:
	if not map.sites.has("cairns"):
		return {}
	var p: Dictionary = map.pockets[int(map.sites["cairns"]["pocket"])]
	var at: Vector2 = p["at"]
	var plan := {"ok": false, "at": at, "pattern": [], "loose": [], "vault": {"ok": false}, "keeps": [], "clear": []}
	var c := Vector2i(floori(at.x), floori(at.y))
	var own := WatchpostPlan.own_ground(map, c, REACH)
	var tiles: Array = own.keys()
	tiles.sort()
	var avoid: Array = []
	for ch in chest_plan:
		if ch.get("tile") is Vector2i:
			avoid.append(ch["tile"])
	for key in ["stone", "pip", "roost"]:
		var f = folk_plan.get(key, {})
		if f is Dictionary and f.get("tile") is Vector2i:
			avoid.append(f["tile"])
	var things: Array = []
	var like: Array = []             # where the field's own stones stand
	for t in map.things:
		var tile := LandMap.tile_at(int(t["x"]), int(t["y"]))
		if own.has(tile):
			things.append([tile, t])
		if like_stone(str(t["n"])) and Vector2(tile).distance_to(Vector2(c)) < float(REACH) + 4.0:
			like.append(Vector2(tile))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "Cairn Field's stones"])
	# The grid: open ground of the field's own, the nearest to its middle, off the footpath and with little on it.
	var best := INF
	var grid := LandMap.NOWHERE
	for g: Vector2i in tiles:
		var s := (Vector2(g) + Vector2(0.5, 0.5)).distance_to(at)
		if s >= best or s > 9.0:
			continue
		var fits := true
		for y in range(-STONE_UP - 1, HALF.y + 2):
			for x in range(-HALF.x, HALF.x + 1):
				var t := g + Vector2i(x, y)
				if not own.has(t) or map.kind(t.x, t.y) == LandMap.WATER:
					fits = false
					break
				if map.kind(t.x, t.y) == LandMap.PATH and absi(x) < HALF.x:
					s += 0.6
			if not fits:
				break
		if not fits or avoid.any(func(a): return absi(a.x - g.x) <= HALF.x + 1 and a.y >= g.y - STONE_UP - 1 and a.y <= g.y + HALF.y + 2):
			continue
		s += float(things.filter(func(o): return _on_grid(g, o[0])).size()) * 0.8
		if s < best:
			best = s
			grid = g
	if grid == LandMap.NOWHERE:
		return plan
	plan["grid"] = grid
	plan["stone"] = grid + Vector2i(0, -STONE_UP)
	for t in things:
		if _on_grid(grid, t[0]):
			(plan["clear"] as Array).append(t[1])
	# The pattern: the five stones on five of the nine hollows, never a whole row or column of one kind.
	var pattern: Array = []
	for n in 40:
		pattern = KINDS.duplicate()
		while pattern.size() < CELLS:
			pattern.append("")
		GorgePlan._shuffle(pattern, rng)
		if not _plain(pattern):
			break
	plan["pattern"] = pattern
	# The vault's door: the nearest wall of rock that faces you. Nothing loose lies before it.
	var busy := avoid.duplicate()
	for y in range(-STONE_UP - 1, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			busy.append(grid + Vector2i(x, y))
	plan["vault"] = GorgePlan._alcove(map, own, busy, things, [], Vector2i(-1000, -1000), grid)
	if not bool(plan["vault"]["ok"]):
		return plan
	var front: Vector2i = plan["vault"]["front"]
	# The loose stones: round the field, each where it can be walked to.
	var steps := GorgePlan._steps(own, front)
	var loose: Array = []
	var kinds := KINDS.duplicate()
	GorgePlan._shuffle(kinds, rng)
	var turn := rng.randf() * TAU
	for k in kinds.size():
		var pick := LandMap.NOWHERE
		var pick_s := INF
		var a := turn + TAU * float(k) / float(kinds.size())
		var want := Vector2(grid) + Vector2(cos(a) * 8.0, sin(a) * 6.5)
		# (a little nearer each other, where the only ground left is right beside the field's own stones)
		for apart: float in [LOOSE_APART, LOOSE_APART * 0.6]:
			if pick != LandMap.NOWHERE and pick_s < 20.0:
				break
			for t: Vector2i in tiles:
				var far := Vector2(t).distance_to(Vector2(grid))
				if not steps.has(t) or far < LOOSE_NEAR or far > LOOSE_FAR or t in busy or map.kind(t.x, t.y) in [LandMap.PATH, LandMap.WATER]:
					continue
				if not GorgePlan._room(map, own, t, 1) or GorgePlan._busy(avoid, t, 1) or GorgePlan._reaches(t, front, 2):
					continue
				if loose.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < apart) or things.any(func(o): return GorgePlan._reaches(t, o[0], 0)):
					continue
				# (not hidden behind something that stands just below it, nor lost among the field's own stones)
				var s := Vector2(t).distance_to(want) + (3.0 if things.any(func(o): return absi(o[0].x - t.x) <= 1 and o[0].y > t.y and o[0].y <= t.y + 2) else 0.0) \
						+ (20.0 if like.any(func(o): return o.distance_to(Vector2(t)) < 2.9) else 0.0) + rng.randf() * 0.5
				if s < pick_s:
					pick_s = s
					pick = t
		if pick == LandMap.NOWHERE:
			return plan
		loose.append({"tile": pick, "kind": kinds[k]})
	plan["loose"] = loose
	plan["ok"] = true
	var room: Rect2i = plan["vault"]["room"]
	var wall: Vector2i = plan["vault"]["wall"]
	plan["keeps"] = [room.grow(1), Rect2i(wall.x - 1, wall.y, 3, 1)]
	return plan


## Does what stands on tile t stand on the grid's rock, by the carved stone, or just before the grid, where it would hide it?
static func _on_grid(g: Vector2i, t: Vector2i) -> bool:
	return absi(t.x - g.x) <= HALF.x and t.y >= g.y - STONE_UP - 1 and t.y <= g.y + HALF.y + 2


## Is a pattern too plain to be one: a row or a column of one kind of stone, or five in a plain cross or corner?
static func _plain(pattern: Array) -> bool:
	for r in 3:
		if pattern[r * 3] != "" and pattern[r * 3] == pattern[r * 3 + 1] and pattern[r * 3] == pattern[r * 3 + 2]:
			return true
		if pattern[r] != "" and pattern[r] == pattern[r + 3] and pattern[r] == pattern[r + 6]:
			return true
	return false


## The vault's chest, for the end of the land's chest plan: good loot "rolled like other chests (it may or may not
## include a part)", so what it holds is rolled as a named place's. `unique`: one of the ten places a unique can lie.
static func chests(map: LandMap, plan: Dictionary) -> Array:
	if not bool(plan.get("ok", false)):
		return []
	var tile: Vector2i = plan["vault"]["chest"]
	var c := {"id": CHEST_ID, "pocket": -1, "kind": "hidden", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12), "unique": "cairns"}
	c.merge(LootPlan._holds(map.seed_value, CHEST_ID, "site", true, 2, true))
	return [c]


## Puts it on the land, after the Gorge's (its veil takes the next number) and before a save's changes.
static func stamp(map: LandMap, plan: Dictionary) -> void:
	if bool(plan.get("ok", false)):
		_clear_beside(map, plan)
		GorgePlan.stamp(map, {"ok": true, "clear": plan["clear"], "keeps": plan["keeps"], "alcove": plan["vault"]})
