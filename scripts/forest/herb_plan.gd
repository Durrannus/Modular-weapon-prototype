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
const SHY := 1.8                       # the steps end so far from the satchel
const FOUR := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const WAYS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]      # the pictures' eight ways, from east sunwise


## {stands, lies (tiles), ring: {at, r}, trails: [[{piece, at, flip}, ...], ...], sprigs: the same}, or {} if this land has no hut or hideout.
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


static func _is_clear(map, at: Vector2) -> bool:
	return [Vector2(-0.4, -0.3), Vector2(0.4, -0.3), Vector2(-0.4, 0.3), Vector2(0.4, 0.3)].all(func(o):
		var t := Vector2i((at + o).floor())
		return map.region.has_point(t) and map.walkable(t.x, t.y))


## Two elves went this way, the one a little behind and beside the other: their steps, a pair at a time.
static func _steps(map, tiles: Array, dice: RandomNumberGenerator, shy: float) -> Array:
	var out: Array = []
	var line := _soft(map, tiles)
	for elf in 2:
		var wander := dice.randf() * TAU
		var side := 0.34 if elf == 0 else -0.38
		var due := 0.5 * elf                       # (in pairs)
		for k in range(1, line.size()):
			var way := line[mini(k + 2, line.size() - 1)] - line[maxi(k - 2, 0)]
			var by := ((line[k] - line[k - 1]) / GAP).length()
			var over := due + by
			while due + by >= 1.0 and by > 0.0:
				by -= 1.0 - due
				due = 0.0
				var at := line[k].lerp(line[k - 1], by / maxf(over, 0.001)) + way.normalized().orthogonal() * (side + 0.2 * sin(k * 0.31 + wander))
				if way != Vector2.ZERO and _is_clear(map, at) and (shy == INF or line[line.size() - 1].distance_to(at) >= shy):
					out.append({"piece": "steps_%s_%d" % [WAYS[posmod(roundi(way.angle() / (TAU / 8.0)), 8)], out.size() % 2], "at": at, "flip": false})
			due += by
	return out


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
