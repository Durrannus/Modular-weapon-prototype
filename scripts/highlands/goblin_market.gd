extends "res://scripts/highlands/place.gd"
## THE GOBLINS' MARKET (goblin_split.gd), at the bottom end of the line between the two gangs, across the Highlands from Hollowoak
## Forest. It belongs to nobody. Where each stall may stand is worked out once, when the goblins split, and kept by the world.

const NOWHERE := Vector2i(-1, -1)
## The ground each pitch wants open round the tile its stall's foot is on, in the order they are taken: the stalls' own widths,
## a row behind and two before the counter.
const PITCHES := [Rect2i(-3, -1, 7, 4), Rect2i(-2, -1, 5, 4), Rect2i(-1, -1, 3, 4), Rect2i(-3, -1, 8, 4), Rect2i(-2, -1, 5, 4), Rect2i(-2, -1, 5, 4),
	Rect2i(-2, -1, 5, 4), Rect2i(-2, -1, 5, 4), Rect2i(-2, -1, 5, 4), Rect2i(-2, -1, 5, 4)]
const FAR := 15                      # tiles from its middle that a stall may stand


## Where the stalls go round this tile: a tile for each of PITCHES, NOWHERE for one there is no room for. The nearest first, no two
## on each other's ground, and nothing that could be walked to is shut off. The same for the same ground. `free`: may it stand here?
static func pitches(home: Vector2i, free: Callable) -> Array:
	var open := {}
	for y in range(-FAR - 3, FAR + 4):
		for x in range(-FAR - 4, FAR + 5):
			var t := home + Vector2i(x, y)
			if free.call(t):
				open[t] = true
	var shut := {}
	var taken := {}
	for t in [home, home + Vector2i(1, 0), home + Vector2i(0, 1), home + Vector2i(1, 1)]:
		taken[t] = true                  # (the middle stays open)
	var can := _reach(home, open, shut)
	var near: Array = can.keys()
	near.sort_custom(func(a, b):
		var da := Vector2(a - home).length_squared()
		var db := Vector2(b - home).length_squared()
		return da < db or da == db and (a.y < b.y or a.y == b.y and a.x < b.x))
	var out: Array = []
	for box: Rect2i in PITCHES:
		var at := NOWHERE
		for t in near:
			if _fits(t, box, can, taken) and _harmless(home, t, box, open, shut, can.size()):
				at = t
				break
		out.append(at)
		if at == NOWHERE:
			continue
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				taken[at + Vector2i(x, y)] = true
		for x in range(box.position.x, box.end.x):
			shut[at + Vector2i(x, 0)] = true
	return out


## Every tile the stalls on these pitches want for themselves: {tile: true}.
static func ground(on: Array) -> Dictionary:
	var out := {}
	for k in on.size():
		if on[k] == NOWHERE:
			continue
		var box: Rect2i = PITCHES[k]
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				out[on[k] + Vector2i(x, y)] = true
	return out


static func _fits(t: Vector2i, box: Rect2i, can: Dictionary, taken: Dictionary) -> bool:
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var o := t + Vector2i(x, y)
			if not can.has(o) or taken.has(o):
				return false
	return true


## With a stall here too, can everything still be walked to that could be?
static func _harmless(home: Vector2i, t: Vector2i, box: Rect2i, open: Dictionary, shut: Dictionary, all: int) -> bool:
	var more := shut.duplicate()
	for x in range(box.position.x, box.end.x):
		more[t + Vector2i(x, 0)] = true
	return _reach(home, open, more).size() >= all - more.size()


static func _reach(home: Vector2i, open: Dictionary, shut: Dictionary) -> Dictionary:
	var seen := {home: true}
	var todo: Array[Vector2i] = [home]
	var k := 0
	while k < todo.size():
		var at := todo[k]
		k += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var to: Vector2i = at + d
			if open.has(to) and not shut.has(to) and not seen.has(to):
				seen[to] = true
				todo.append(to)
	return seen
