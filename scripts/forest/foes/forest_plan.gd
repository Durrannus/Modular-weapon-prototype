extends RefCounted
## Who lives where in a Hollowoak Forest (30 December 2026). The land has pegged its fights already (map.spots, "fight":
## forest_fill.gd sees to it that there is always something round the corner), so the enemies stand at those pegs and nowhere
## else; besides them, elves lie by a few of the way's traps and by the way into their camp (the Bible: "near their camp and
## traps"), and a few in the small hideout, over the herbalist's satchel. The camp's middle is left free: that fight is the Trapper's.
##
## What a peg holds goes by its ground, and by how deep in the forest it is; never the same as the two nearest pegs. The plan
## has dice of its own, started from the forest's number: the same forest always has the same enemies, and the land's own dice
## are never touched. (The Highlands' edge, the moor, has none.)
##
## Claude's: all of it. Nine more kinds of enemy are to come, and will share these pegs.

const ForestMap := preload("res://scripts/forest/forest_map.gd")

const STUMP := "walking_stump"
const GRAB := "root_grabber"
const ELF := "wood_elf"
## A band: who, and how deep in the forest it begins (0 the way in, 1 the far end).
const BANDS := {
	"grabbers": [[GRAB, GRAB, GRAB, GRAB], 0.0], "pack": [[GRAB, GRAB, GRAB, GRAB, GRAB], 0.4],
	"stump": [[STUMP], 0.0], "stumps": [[STUMP, STUMP], 0.6], "elf": [[ELF], 0.0], "elves": [[ELF, ELF], 0.45],
	"stump and roots": [[STUMP, GRAB, GRAB, GRAB], 0.3], "elf and roots": [[ELF, GRAB, GRAB, GRAB, GRAB], 0.45],
	"stump and elf": [[STUMP, ELF], 0.55], "guards": [[ELF, ELF, ELF], 0.0]}
## How likely each is, by the ground.
const BY_GROUND := {
	ForestMap.OLD_WOODS: {"grabbers": 2.0, "pack": 2.0, "elf": 1.0, "elves": 1.0, "elf and roots": 2.0, "stump and roots": 1.0},
	ForestMap.BOG: {"stump": 3.0, "stumps": 1.0, "stump and roots": 2.0, "stump and elf": 1.0},
	ForestMap.THORNS: {"stump": 3.0, "stumps": 1.0, "stump and roots": 2.0, "stump and elf": 1.0, "grabbers": 1.0},
	ForestMap.HILLS: {"grabbers": 2.0, "stump": 2.0, "stump and roots": 1.0},
	ForestMap.FERNS: {"elf": 3.0, "elves": 3.0, "elf and roots": 2.0},
	ForestMap.EDGE: {"grabbers": 3.0, "stump": 2.0, "elf": 1.5}}
const TRAP_GROUNDS := [ForestMap.OLD_WOODS, ForestMap.THORNS, ForestMap.FERNS]
static var AT_TRAPS := 3             # so many of the way's traps have an elf lying by them
static var GUARDS := 3               # elves over the herbalist's satchel, in the hideout (herbalist.gd)


static func make(map) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([map.seed_value, "who lives in the forest"])
	var out: Array = []
	for s: Dictionary in map.spots:
		var at := Vector2(s["at"])
		var ground: int = map.ground(floori(at.x), floori(at.y))
		if str(s["kind"]) != "fight" or not BY_GROUND.has(ground):
			continue
		var beside := out.duplicate()
		beside.sort_custom(func(a, b): return a["home"].distance_squared_to(at) < b["home"].distance_squared_to(at))
		var not_these := beside.slice(0, 2).map(func(g): return g["band"])
		var band := _pick(BY_GROUND[ground], deep(map, at), not_these, dice)
		_add(out, at, 6.0 if s["where"] == "glade" else 4.0, band, s)
	_by_the_traps(map, out)
	_by_the_camp(map, out)
	_in_the_hideout(map, out)            # (last, so that everybody before it is who they were)
	return out


## 0 at the forest's foot, where the ways in are, to 1 at its far end.
static func deep(map, at: Vector2) -> float:
	return clampf(1.0 - (at.y - map.region.position.y) / float(map.region.size.y), 0.0, 1.0)


static func _pick(weights: Dictionary, how_deep: float, not_these: Array, dice: RandomNumberGenerator) -> String:
	var can: Array = weights.keys().filter(func(b): return how_deep >= BANDS[b][1] and not b in not_these)
	if can.is_empty():
		can = weights.keys().filter(func(b): return how_deep >= BANDS[b][1])
	var total := 0.0
	for b in can:
		total += weights[b]
	var roll := dice.randf() * total
	for b in can:
		roll -= weights[b]
		if roll <= 0.0:
			return b
	return can[-1]


static func _add(out: Array, at: Vector2, reach: float, band: String, spot: Dictionary) -> void:
	out.append({"home": at + Vector2(0.5, 0.5), "r": reach, "what": "forest", "band": band, "spot": spot, "members": BANDS[band][0].map(func(who): return [who, false])})


## Elves by the traps farthest from one another and from every fight.
static func _by_the_traps(map, out: Array) -> void:
	var traps: Array = map.spots.filter(func(s): return str(s["kind"]) == "trap" and map.ground(s["at"].x, s["at"].y) in TRAP_GROUNDS)
	for k in int(AT_TRAPS):
		var best := {}
		var best_d := 18.0
		for s in traps:
			var d := INF
			for g in out:
				d = minf(d, g["home"].distance_to(Vector2(s["at"])))
			if d > best_d:
				best_d = d
				best = s
		if best.is_empty():
			return
		_add(out, Vector2(best["at"]), 4.0, "elf", {})


## Two on watch where the way comes to their camp, outside it.
static func _by_the_camp(map, out: Array) -> void:
	for p in map.places:
		if p["id"] == "camp":
			var way := (Vector2(p["door"]) - Vector2(p["at"])).normalized()
			_add(out, Vector2(p["at"]) + way * (float(p["half"].y) + 7.0), 6.0, "elves", {})


static func _in_the_hideout(map, out: Array) -> void:
	for p in map.places:
		if p["id"] == "hideout" and int(GUARDS) > 0:
			_add(out, Vector2(p["at"]), 4.0, "guards", {})
			var who: Array = out[-1]["members"]
			while who.size() > int(GUARDS):
				who.pop_back()
			while who.size() < int(GUARDS):
				who.append([ELF, false])
