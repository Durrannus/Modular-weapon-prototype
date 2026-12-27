extends RefCounted
## Where the keepers' journal pages lie on a land (the Game Bible, Highlands doc, side quests): "Who Put the Forge to
## Sleep?: four keeper journal pages (the Watchpost journal, Echo Gorge, the Fault, a keeper's body), all pointing to
## the mural in Hollowoak Forest." What is done with them is pages.gd's; the Watchpost's journal is watchpost.gd's.
##
## Two lie in rooms that are there already: on the empty stone at the back of the gorge's alcove, and beside the chest in
## the Fault's cavern. The keeper who carried the last one sits against the rocks out on the moor.
##
## Worked out every time the world is opened, after every place is on the land and before a save's digging: it puts
## nothing on the land itself, so `WorldGen.GEN` and older worlds stay as they are. It runs on the thread that lays the
## land: the map and plain values only. Its dice are its own.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")

const NONE := Vector2i(-1, -1)
const FROM := 70.0                   # the keeper sits at least this far from the cave (tiles) ...
const TO := 150.0                    # ... and at most this
const TRIES := 6000
const ROOM := 90                     # open tiles round him before the spot counts as open ground
const CLEAR := 9.0                   # tiles between him and a buried cache


## {gorge, fault, body (the tile each page lies on, or NONE), way (which way the body lies from the cave, in words)}.
static func make(map: LandMap, chest_plan: Array, gorge_plan: Dictionary, fault_plan: Dictionary, den_plan: Dictionary) -> Dictionary:
	var plan := {"gorge": NONE, "fault": _by_the_chest(map, fault_plan), "body": _body(map, chest_plan, den_plan.get("caches", [])), "way": ""}
	if bool(gorge_plan.get("ok", false)):
		plan["gorge"] = gorge_plan["alcove"]["slab"]
	if plan["body"] != NONE:
		plan["way"] = way(Vector2(plan["body"] - map.mouth))
	return plan


## Which way `d` points, in words ("north-east").
static func way(d: Vector2) -> String:
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]


## A dry tile of the cavern near its chest, with nothing on it and none of it in the way.
static func _by_the_chest(map: LandMap, plan: Dictionary) -> Vector2i:
	if not bool(plan.get("ok", false)) or int(plan.get("veil", -1)) < 0:
		return NONE
	var v: Dictionary = map.veils[int(plan["veil"])]
	var dry := {}
	for i in (v["tiles"] as PackedInt32Array).size():
		if v["kinds"][i] == LandMap.FLOOR:
			dry[Vector2i(int(v["tiles"][i]) % LandMap.SIZE, int(v["tiles"][i]) / LandMap.SIZE)] = true
	var chest: Vector2i = plan["chest"]
	var busy := {chest: true, chest + Vector2i(0, 1): true}
	for key in ["crystals", "glints"]:
		for c in plan[key]:
			busy[c["tile"]] = true
	var best := NONE
	var best_d := INF
	for t: Vector2i in dry:
		if busy.has(t) or not dry.has(t + Vector2i(0, 1)) or absi(t.x - chest.x) + absi(t.y - chest.y) < 2:
			continue
		var d := Vector2(t - chest).length() + 0.01 * float(t.x + t.y)      # (the same one of two as near)
		if d < best_d:
			best = t
			best_d = d
	return best


## Where the keeper sits: open grass at the foot of a rock face, away from every named place, chest and cache.
static func _body(map: LandMap, chest_plan: Array, caches: Array) -> Vector2i:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the keeper who sat down"])
	var mid := Vector2(map.mouth)
	var spare := NONE                # (with no rock face free: open grass)
	for n in TRIES:
		var t := Vector2i((mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(FROM, TO)).floor())
		# (moved up to the rocks, if there are any just above)
		var up := t
		while t.y - up.y < 8 and map.kind(up.x, up.y - 2) == LandMap.GRASS:
			up.y -= 1
		var by_rock := map.kind(up.x, up.y - 2) == LandMap.ROCK
		if by_rock:
			t = up
		elif spare != NONE:
			continue
		if not DenPlan._cache_fits(map, t, chest_plan) or caches.any(func(c): return c is Vector2i and Vector2(c - t).length() < CLEAR) or not _open_ground(map, t):
			continue
		if by_rock:
			return t
		spare = t
	return spare


static func _open_ground(map: LandMap, from: Vector2i) -> bool:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty() and seen.size() < ROOM:
		var t: Vector2i = todo.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(t + d) and map.walkable(t.x + d.x, t.y + d.y):
				seen[t + d] = true
				todo.append(t + d)
	return seen.size() >= ROOM
