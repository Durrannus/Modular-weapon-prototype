extends RefCounted
## Where the accessory stashes lie on a land (the Game Bible, "Highlands loot": "Accessory stashes"; "Accessories":
## "elites and stashes drop them too"). What is done with them is stashes.gd's.
##
## Worked out last of all, once for a world: after every place is on the land, and clear of what the others say is theirs
## (the small sites, the streams, the mites' nests, the trees by the cave, the Forge Sparks). From then on the world's
## save says where they lie, as it does for the small sites, so nothing added to the land later can move one. It puts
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
const CLEAR := 9.0                   # and from anything that is somebody else's (where they do not say how far)
const TRIES := 5000


## [{tile, holds (an accessory's id), undone (only in a save's)}], no two holding the same. `avoid`: places to keep CLEAR
## of, or [place, how far]. `used`: tiles players have built on or dug in a world from before there were any
## (DeepPlan.used). `kept`: what the world's save says (`data`), and then nothing is worked out.
static func make(map: LandMap, chest_plan: Array, avoid: Array, used := {}, kept = null) -> Array:
	if kept is Array:
		return _read(map, kept)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the accessory stashes"])
	var pool := Accessories.POOL.duplicate()
	var busy: Array = []                 # [place, how far]
	for a in avoid:
		if a is Vector2i or a is Vector2:
			busy.append([Vector2(a), CLEAR])
		elif a is Array and a.size() == 2 and (a[0] is Vector2i or a[0] is Vector2):
			busy.append([Vector2(a[0]), float(a[1])])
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
		if used.has(t) or used.has(t + Vector2i(0, -1)) or used.has(t + Vector2i(0, -2)) or busy.any(func(b): return (b[0] as Vector2).distance_to(Vector2(t)) < float(b[1])) or out.any(func(o): return Vector2(o["tile"]).distance_to(Vector2(t)) < APART):
			continue
		if not PagesPlan._open_ground(map, t):
			continue
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		out.append({"tile": t, "holds": id})
	return out


## What the world's save keeps of them: [x, y, what it holds, 1 if undone].
static func data(plan: Array, undone: Dictionary) -> Array:
	return plan.map(func(s): return [s["tile"].x, s["tile"].y, s["holds"], 1 if undone.has(s["tile"]) else 0])


## The same read back; whatever is misshapen is left out.
static func _read(map: LandMap, kept: Array) -> Array:
	var out: Array = []
	for r in kept:
		if r is Array and r.size() == 4 and (r[0] is float or r[0] is int) and (r[1] is float or r[1] is int) and r[2] is String and Accessories.has(r[2]) \
				and map.inside(int(r[0]), int(r[1])) and out.size() < MOST:
			out.append({"tile": Vector2i(int(r[0]), int(r[1])), "holds": r[2], "undone": (r[3] is float or r[3] is int) and int(r[3]) == 1})
	return out
