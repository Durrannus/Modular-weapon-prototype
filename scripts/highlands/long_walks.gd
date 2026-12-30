extends RefCounted
## HOW FAR IT IS TO THE NEAREST THING WORTH REMEMBERING, from every tile somebody can walk on: a named place, a small
## site, a waterfall, a stash, a waystone, and whatever is laid after them. The keepers' beacons and the cracks in the rock
## (beacons_plan.gd, cracks_plan.gd) are laid where that is farthest, so they fill the long empty stretches first.
## Steps are counted along the ground, not as the crow flies. It runs on the thread that lays the land: plain values only.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const FAR := 1 << 20

var map: LandMap
var box := Rect2i()
var steps := PackedInt32Array()


func _init(map_: LandMap, from: Array) -> void:
	map = map_
	box = map.region.grow(2).intersection(Rect2i(1, 1, LandMap.SIZE - 2, LandMap.SIZE - 2))
	steps.resize(box.size.x * box.size.y)
	steps.fill(-1)
	for y in range(box.position.y + 1, box.end.y - 1):
		for x in range(box.position.x + 1, box.end.x - 1):
			if map.walkable(x, y):
				steps[(y - box.position.y) * box.size.x + x - box.position.x] = FAR
	add(from)


## Something worth the walk stands at each of these tiles now (or beside it, where it stands in the rock).
func add(from: Array) -> void:
	var line := PackedInt32Array()
	for t in from:
		var n := _by(Vector2i(t))
		if n >= 0 and steps[n] > 0:
			steps[n] = 0
			line.append(n)
	var w := box.size.x
	var k := 0
	while k < line.size():
		var n := line[k]
		k += 1
		var next := steps[n] + 1
		for o in [n + 1, n - 1, n + w, n - w]:
			if steps[o] > next:
				steps[o] = next
				line.append(o)


## The walk from tile `t` to the nearest of them; -1 where nobody walks, FAR where nothing can be walked to.
func walk(t: Vector2i) -> int:
	if not box.has_point(t):
		return -1
	return steps[(t.y - box.position.y) * box.size.x + t.x - box.position.x]


## [the mean walk, the share of the ground farther than `far`] (the checks').
func measure(far := 40) -> Array:
	var sum := 0
	var n := 0
	var over := 0
	for v in steps:
		if v >= 0 and v < FAR:
			sum += v
			n += 1
			over += int(v > far)
	return [float(sum) / maxf(n, 1.0), float(over) / maxf(n, 1.0)]


func _by(t: Vector2i) -> int:
	for r in 6:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and walk(t + Vector2i(x, y)) >= 0:
					return (t.y + y - box.position.y) * box.size.x + t.x + x - box.position.x
	return -1
