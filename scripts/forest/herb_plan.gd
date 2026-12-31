extends RefCounted
## THE HERBALIST'S FAVOUR, as one forest's land has it (31 December 2026): where she stands, where the wood elves have put her
## satchel, the ring she draws on your map, and the tracks to follow (the Game Bible, forest tab: "She marks roughly where on
## the map and you follow their tracks from there").
##
## Worked out once from the land, with dice of its own started from the forest's number, so the same forest always has the
## same favour and nobody else's dice are touched. Plain values, no pictures and nothing changed: it may run on another thread.
##
## Claude's: how far off the ring may be, that the steps begin at her door for a few tiles and again at the ring's edge, and
## that two more trails come home from other sides, so that somebody who walks into the ring another way finds steps too.

const STANDS := Vector2(2.3, 3.3)      # where she stands, from her hut's middle (tiles) ...
const LIES := Vector2(-0.5, 0.35)      # ... and the satchel from the hideout's
static var RING := 20.0                # how wide the ring on the map is, from its middle (tiles)
static var RING_OFF := 13.0            # how far its middle may be from the satchel
static var OTHERS := 2                 # trails from other sides
const AT_HERS := 12                    # tiles of steps from her door
const LEAD := 32                       # the steps that lead there begin at least so many tiles of walking before the satchel
const GAP := Vector2(0.675, 0.45)      # tiles from one pair of steps to the next: across the screen, and up or down it
const SOFT := 6                        # a trail's corners are rounded over so many tiles to either side
const SHORT := 13                      # a trail of fewer new tiles than this is not worth laying
const BARE := 1.9                      # tiles of a trail with nothing to see on it, at most
const WIDE := 3.0                      # tiles to either side that a trail looks for the middle of its way
const THINS := 7.0                     # tiles from its end where a trail begins to thin out
const SHY := 1.8                       # the steps end so far from the satchel
const FOUR := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const WAYS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]      # the pictures' eight ways, from east sunwise


## {stands, lies (tiles), ring: {at, r}, trails: [[{piece, at, flip, strong: 0 to 1}, ...], ...], sprigs: the same}, or {} if this land has no hut or hideout.
static func make(map) -> Dictionary:
	var hut := place(map, "herbalist")
	var den := place(map, "hideout")
	if hut.is_empty() or den.is_empty():
		return {}
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([map.seed_value, "the herbalist's satchel"])
	var out := {"stands": Vector2(hut["at"]) + STANDS, "lies": Vector2(den["at"]) + LIES, "trails": [], "sprigs": []}
	var r := float(RING)
	var room := Rect2(map.region).grow(-r - 4.0)
	var mid: Vector2 = out["lies"] + Vector2.from_angle(dice.randf() * TAU) * minf(float(RING_OFF), r * 0.65) * dice.randf_range(0.45, 1.0)
	out["ring"] = {"at": mid.clamp(room.position, room.end), "r": r}
	_lay_trails(map, hut, out, dice)
	return out


static func place(map, id: String) -> Dictionary:
	for p: Dictionary in map.places:
		if p["id"] == id:
			return p
	return {}


static func _lay_trails(map, hut: Dictionary, out: Dictionary, dice: RandomNumberGenerator) -> void:
	var home := open_near(map, out["lies"], 4)
	var far: PackedInt32Array = map.steps([home])
	var trod := {}
	var main := _down(map, far, open_near(map, Vector2(hut["door"]) + Vector2(0.2, -0.6), 4))
	if main.size() < 2:
		return
	var ring: Dictionary = out["ring"]
	var k := 0
	while k < main.size() - LEAD and Vector2(main[k]).distance_to(ring["at"]) > float(ring["r"]):
		k += 1
	var near := main.slice(0, mini(AT_HERS, k))
	var last := main.slice(k)
	out["trails"].append(_steps(map, near, dice, INF))
	out["trails"].append(_steps(map, last, dice, SHY))
	out["sprigs"].append_array(_sprigs(map, near, dice, 5, 9))
	out["sprigs"].append_array(_sprigs(map, last, dice, 6, 11))
	for t: Vector2i in last:
		trod[t] = true
	for n in int(OTHERS):
		var line := _another(map, far, ring, trod)
		if line.size() < SHORT:
			break
		out["trails"].append(_steps(map, line, dice, SHY))
		for t: Vector2i in line:
			trod[t] = true


## The trail from the ring's edge that goes its own way the longest before it meets one that is there.
static func _another(map, far: PackedInt32Array, ring: Dictionary, trod: Dictionary) -> Array:
	var best: Array = []
	for n in 16:
		var line := _down(map, far, open_near(map, ring["at"] + Vector2.from_angle(TAU * n / 16.0) * float(ring["r"]), 5))
		if line.size() > int(ring["r"]) * 5:
			continue                       # (a long way round some other corner of the forest)
		var own: Array = []
		for t: Vector2i in line:
			if range(-2, 3).any(func(y): return range(-2, 3).any(func(x): return trod.has(t + Vector2i(x, y)))):
				break
			own.append(t)
		if own.size() > best.size():
			best = own
	return best


## The open tile nearest `at`, at most `most` tiles from it.
static func open_near(map, at: Vector2, most: int) -> Vector2i:
	var from := Vector2i(at.floor())
	var best := from
	var best_d := INF
	for y in range(from.y - most, from.y + most + 1):
		for x in range(from.x - most, from.x + most + 1):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(at)
			if d < best_d and map.region.has_point(Vector2i(x, y)) and map.walkable(x, y):
				best_d = d
				best = Vector2i(x, y)
	return best


## The shortest walk home from `from`, tile by tile ([] if there is none), turning as often as it can: a slant comes out as steps
## that `_soft` makes straight.
static func _down(map, far: PackedInt32Array, from: Vector2i) -> Array:
	var w: int = map.region.size.x
	var worth := func(t: Vector2i) -> int:
		return far[(t.y - map.region.position.y) * w + t.x - map.region.position.x] if map.region.has_point(t) else -1
	var left: int = worth.call(from)
	if left < 0:
		return []
	var out: Array = [from]
	var last := Vector2i.ZERO
	while left > 0:
		left -= 1
		var ways := FOUR.filter(func(d): return worth.call(out[-1] + d) == left)
		last = ways[0] if ways[0] != last or ways.size() == 1 else ways[1]
		out.append(out[-1] + last)
	return out


## The line down the middle of these tiles with its corners rounded, wherever that keeps it off trees and rock.
static func _soft(map, tiles: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in tiles.size():
		var at := Vector2(tiles[k]) + Vector2(0.5, 0.5)
		for wide in [SOFT, 3, 1]:
			var n := mini(wide, mini(k, tiles.size() - 1 - k))
			var sum := Vector2.ZERO
			for j in range(k - n, k + n + 1):
				sum += Vector2(tiles[j]) + Vector2(0.5, 0.5)
			if _is_clear(map, sum / float(2 * n + 1)):
				at = sum / float(2 * n + 1)
				break
		out.append(at)
	return out


## That line, drawn over to the middle of the open way (a shortest walk hugs every corner, where boughs hide the ground).
static func _midway(map, line: PackedVector2Array) -> PackedVector2Array:
	var over := PackedFloat32Array()
	var ways := PackedVector2Array()
	for k in line.size():
		var across := (line[mini(k + 3, line.size() - 1)] - line[maxi(k - 3, 0)]).normalized().orthogonal()
		var room := [0.0, 0.0]
		for side in 2:
			while room[side] < WIDE and _is_seen(map, line[k] + across * (room[side] + 0.5) * (1.0 if side == 0 else -1.0)):
				room[side] += 0.5
		over.append(clampf((room[0] - room[1]) * 0.5, -1.4, 1.4))
		ways.append(across)
	var out := PackedVector2Array()
	for k in line.size():
		var n := mini(5, mini(k, line.size() - 1 - k))
		var sum := 0.0
		for j in range(k - n, k + n + 1):
			sum += over[j]
		var at := line[k] + ways[k] * sum / float(2 * n + 1)
		out.append(at if _is_clear(map, at) else line[k])
	return out


## Is the ground there open and not behind a tree's boughs, which stand up over the two tiles north of it?
static func _is_seen(map, at: Vector2) -> bool:
	if not _is_clear(map, at):
		return false
	var t := Vector2i(at.floor())
	return range(1, 3).all(func(d): return map.walkable(t.x, t.y + d) or map.kind(t.x, t.y + d) == map.WATER)


static func _is_clear(map, at: Vector2) -> bool:
	return [Vector2(-0.4, -0.3), Vector2(0.4, -0.3), Vector2(-0.4, 0.3), Vector2(0.4, 0.3)].all(func(o):
		var t := Vector2i((at + o).floor())
		return map.region.has_point(t) and map.walkable(t.x, t.y))


## THREE ELVES SCURRIED THIS WAY, not a line of soldiers (the reviewer, of the first film: "like a railway line"). Two go side by
## side, weaving, so they cross and drift apart; the third shows only here and there, a little aside. About a third of the steps
## are missing, in clumps, and each is as strong as the ground takes it (`_takes`), so that the trail comes and goes and yet
## never stops for more than BARE tiles. The last few before the fire thin out.
## (The dice are thrown as often as before, whatever is laid, so that what comes after them stays where it was.)
static func _steps(map, tiles: Array, dice: RandomNumberGenerator, shy: float) -> Array:
	var line := _midway(map, _soft(map, tiles))
	var own := RandomNumberGenerator.new()
	own.seed = hash([dice.randf(), dice.randf(), tiles.size()])
	var laid: Array = []
	for elf in 3:
		laid.append_array(_scurry(map, line, own, elf, shy))
	laid.sort_custom(func(a, b): return a["gone"] < b["gone"] or a["gone"] == b["gone"] and a["elf"] < b["elf"])
	var out: Array = []
	var last := 0.0
	for s: Dictionary in laid:
		if s["lost"] and s["gone"] - last < BARE:
			continue
		if (s["strong"] > 0.45 or s["lost"]) and _is_seen(map, s["at"]):
			last = s["gone"]
		if s["lost"]:
			s["strong"] = maxf(s["strong"], 0.6)
		out.append({"piece": "steps_%s_%d" % [s["way"], out.size() % 2], "at": s["at"], "flip": false, "strong": s["strong"]})
	return out


## One elf's steps along that line: [{at, way, strong, gone: tiles along the line, lost: not to be seen, elf}].
static func _scurry(map, line: PackedVector2Array, own: RandomNumberGenerator, elf: int, shy: float) -> Array:
	var out: Array = []
	var weave := [own.randf() * TAU, own.randf() * TAU, own.randf_range(0.26, 0.36), own.randf_range(0.62, 0.86)]
	var run := own.randi_range(4, 10) if elf < 2 else 0          # so many steps yet to be seen (over 0) or not (under)
	var due := own.randf()
	var before := Vector2.INF
	for k in range(1, line.size()):
		var way := (line[mini(k + 2, line.size() - 1)] - line[maxi(k - 2, 0)]).normalized()
		var aside: float = 0.34 * sin(k * weave[2] + weave[0]) + 0.2 * sin(k * weave[3] + weave[1]) + (0.95 if elf == 2 else 0.0) * signf(sin(k * 0.11 + weave[0]))
		var at := line[k] + way.orthogonal() * aside
		if before == Vector2.INF:
			before = at
			continue
		var by := ((at - before) / GAP).length()
		due += by
		if due >= 1.0 and by > 0.0:
			due = own.randf_range(-0.22, 0.2)                    # (no two strides are the same)
			run = (run - 1 if run > 1 else -own.randi_range(2, 4)) if run > 0 else run + 1 if run < -1 else own.randi_range(5, 11) if elf < 2 else own.randi_range(3, 6)
			if elf == 2 and run == -1:
				run = -own.randi_range(9, 20)
			var left := line[line.size() - 1].distance_to(at)
			var thin := 1.0 if shy == INF else clampf((left - shy) / THINS, 0.0, 1.0)
			var lost := run < 0 or own.randf() > 0.35 + 0.65 * thin
			if shy == INF:
				lost = own.randf() < 0.12                       # (fresh from her door, on bare earth)
			var foot := at + Vector2(own.randf_range(-0.07, 0.07), own.randf_range(-0.05, 0.05))
			if way != Vector2.ZERO and _is_clear(map, foot) and left >= (0.0 if shy == INF else shy):
				var to := at - before if at.distance_to(before) > 0.05 else way
				out.append({"at": foot, "way": WAYS[posmod(roundi(to.angle() / (TAU / 8.0)), 8)], "gone": float(k), "lost": lost, "elf": elf,
					"strong": _takes(map, foot) * own.randf_range(0.66, 1.0) * (0.55 + 0.45 * thin)})
		before = at
	return out


## How well the ground there takes a step, 0 to 1: bare earth best, grass poorly, and by the water's edge the mud closes again.
static func _takes(map, at: Vector2) -> float:
	var bare := 0.0
	for o in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var t := Vector2i((at + o).floor())
		var k: int = map.kind(t.x, t.y)
		if k == map.WATER:
			return 0.3
		var share := (1.0 - absf(at.x - t.x - 0.5)) * (1.0 - absf(at.y - t.y - 0.5))
		bare += share if k == map.PATH else 0.0
	return lerpf(0.72, 1.0, bare)


## Something of hers fell out here and there on the way.
static func _sprigs(map, tiles: Array, dice: RandomNumberGenerator, least: int, most: int) -> Array:
	var out: Array = []
	var k := dice.randi_range(2, least)
	while k < tiles.size() - 3:
		var at := Vector2(tiles[k]) + Vector2(dice.randf_range(0.1, 0.9), dice.randf_range(0.1, 0.9))
		if _is_clear(map, at):
			out.append({"piece": "sprig_%d" % dice.randi_range(0, 2), "at": at, "flip": dice.randf() < 0.5})
		k += dice.randi_range(least, most)
	return out
