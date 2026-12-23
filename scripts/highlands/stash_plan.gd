extends RefCounted
## Where the accessory stashes lie on a land (the Game Bible, "Highlands loot": "Accessory stashes"; "Accessories":
## "elites and stashes drop them too"). What is done with them is stashes.gd's.
##
## Worked out every time the world is opened, after every place is on the land and before a save's digging: it puts
## nothing on the land itself, so `WorldGen.GEN` and older worlds stay as they are. It runs on the thread that lays the
## land: the map and plain values only. Its dice are its own.
##
## Claude's choices: MOST of them, far apart and never near the cave; each at the foot of a rock face, away from every
## chest, named place, buried cache and the keeper who sat down, so that it is found by looking along the rocks.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const PagesPlan := preload("res://scripts/highlands/pages_plan.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")

const MOST := 5
const FROM := 60.0                   # tiles from the cave, at least ...
const TO := 230.0                    # ... and at most
const APART := 55.0                  # tiles between two of them
const CLEAR := 9.0                   # and from a cache or the keeper
const TRIES := 5000


## [{tile, holds (an accessory's id)}], no two holding the same.
static func make(map: LandMap, chest_plan: Array, den_plan: Dictionary, pages_plan: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the accessory stashes"])
	var pool := Accessories.POOL.duplicate()
	var busy: Array = (den_plan.get("caches", []) as Array).duplicate()
	if pages_plan.get("body") is Vector2i:
		busy.append(pages_plan["body"])
	var mid := Vector2(map.mouth)
	var out: Array = []
	for n in TRIES:
		if out.size() >= MOST:
			break
		var t := Vector2i((mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(FROM, TO)).floor())
		while Vector2(t).distance_to(mid) > FROM and map.kind(t.x, t.y - 2) == LandMap.GRASS and map.region.has_point(t):
			t.y -= 1                 # (up to the rocks)
		if map.kind(t.x, t.y - 2) != LandMap.ROCK or not DenPlan._cache_fits(map, t, chest_plan):
			continue
		if busy.any(func(b): return Vector2(b).distance_to(Vector2(t)) < CLEAR) or out.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < APART):
			continue
		if not PagesPlan._open_ground(map, t):
			continue
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		out.append({"tile": t, "holds": id})
	return out
