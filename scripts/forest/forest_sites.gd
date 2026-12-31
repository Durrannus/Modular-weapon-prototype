extends RefCounted
## THE FOUR SMALL SITES of Hollowoak Forest, where they go and what stands there (Darren, 29 December 2026: "Mushroom rings I
## like the idea but we have waystones already so can't do that. No animal in snare, like the log and honey tree", and
## "Yes" to the ring as a gamble and to the owl's roost):
##   honey   an old tree with a comb in a split of its trunk
##   log     a trunk hollow from end to end, walked through, with something left in it
##   ring    a ring of mushrooms with one great odd one in the middle
##   roost   a tall grey tree over open ground, and what its owl has carried home
## A site is never the same as any of the three nearest to it, and the log's way through and the ground under the owl's
## tree get the roomiest glades. (The hornets and the owl come with the forest's enemies.)
##
## What you do at them is forest_finds.gd's. Only the map and plain values here: it runs on the thread that lays a land.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const KINDS := ["log", "roost", "honey", "ring"]
const ROOM := {"log": 7.6, "roost": 7.0, "honey": 5.0, "ring": 5.2}       # half a glade's width it opens at least, tiles
const CORE := {"log": 6.2, "roost": 5.0, "honey": 3.6, "ring": 4.2}       # and how much of that is sure
const NEAREST := 3
const LOG_DEEP := 2.65                # how far behind the great log's foot its far side stands, tiles

var gen
var kinds := {}                       # a glade (its node) -> which site it holds
var dice := RandomNumberGenerator.new()


func _init(gen_) -> void:
	gen = gen_
	dice.seed = gen.map.seed_value * 6151 + 41
	var nodes := range(gen.plan.nodes.size()).filter(func(n): return gen.fill.holds[n] == "site")
	for again in 60:
		if _deal(nodes):
			return
	_deal(nodes, true)


func room(n: int) -> float:
	return ROOM.get(kinds.get(n, ""), 0.0)


func core(n: int) -> float:
	return CORE.get(kinds.get(n, ""), 2.0)


## A kind for every site. The roomiest glades choose first, and big things like room; whatever a glade gets is none of
## what its nearest sites have, nor what those that count it among their nearest have. (That can't always be: about one
## forest in ninety never came out in 60 deals. `make_do`: a site left with nothing gets the kind that lies farthest off.)
func _deal(nodes: Array, make_do := false) -> bool:
	kinds.clear()
	var near := {}
	for n: int in nodes:
		var others := nodes.filter(func(o): return o != n)
		others.sort_custom(func(a, b): return _apart(n, a) < _apart(n, b))
		near[n] = others.slice(0, NEAREST)
	var order := nodes.duplicate()
	var likes := {}
	for n: int in order:
		likes[n] = gen.plan.nodes[n]["r"] + dice.randf() * 1.5 - (2.0 if gen.fill._on_main(n) else 0.0)
	order.sort_custom(func(a, b): return likes[a] > likes[b])
	var count := {}
	for n: int in order:
		var may := KINDS.filter(func(k): return near[n].all(func(o): return kinds.get(o, "") != k) and nodes.all(func(o): return not n in near[o] or kinds.get(o, "") != k))
		if may.is_empty() and not make_do:
			return false
		if may.is_empty():
			may = [_farthest(n)]
		# (The fewest so far first; and early on, while the glades are roomy, the log and the roost.)
		var best := ""
		var least := INF
		for k: String in may:
			var v: float = count.get(k, 0) + dice.randf() * 1.2 - (1.0 if k in ["log", "roost"] and kinds.size() < nodes.size() / 2 else 0.0)
			if v < least:
				least = v
				best = k
		kinds[n] = best
		count[best] = count.get(best, 0) + 1
	return KINDS.all(func(k): return count.get(k, 0) >= 2)


## The kind whose nearest one is farthest from this site.
func _farthest(n: int) -> String:
	var best := ""
	var far := -1.0
	for k: String in KINDS:
		var near := INF
		for o: int in kinds:
			if kinds[o] == k:
				near = minf(near, _apart(n, o))
		if near > far:
			far = near
			best = k
	return best


func _apart(a: int, b: int) -> float:
	return gen.plan.nodes[a]["at"].distance_to(gen.plan.nodes[b]["at"])


## Puts each one on the land. (The log stands so that two rows of floor lie open through it: its own solid boxes say so.)
func tell() -> void:
	for n: int in kinds:
		var at: Vector2 = gen.plan.nodes[n]["at"].round()
		var flip := dice.randf() < 0.5
		var stands := {}
		match str(kinds[n]):
			"honey":
				gen.stand_piece("honey_tree", at + Vector2(0.5, 0.0), flip)
				stands = gen.map.stood[-1]
			"log":
				_log(at, flip)
			"ring":
				stands = _ring(at, flip)
			"roost":
				gen.stand_piece("owl_tree", at + Vector2(0.5, -1.0), flip)
				stands = _stand("owl_hoard", at + Vector2(0.5 + (-1.6 if flip else 1.6), 0.9), flip)
		gen.map.small.append({"kind": kinds[n], "at": Vector2i(at) + gen.corner, "stands": stands})


## A piece that nobody walks into.
func _stand(piece: String, at: Vector2, flip: bool) -> Dictionary:
	gen.map.stood.append({"piece": piece, "at": at + Vector2(gen.corner), "flip": flip})
	return gen.map.stood[-1]


## The great log, trodden from end to end so that nothing grows in it, and a chest in there.
func _log(at: Vector2, flip: bool) -> void:
	var foot := at + Vector2(0.5, 1.6)
	_stand("log_great_in", foot, flip)
	_stand("log_great_far", foot + Vector2(0, -LOG_DEEP), flip)
	gen.stand_piece("log_great_rim", foot, flip)
	_stand("log_great", foot + Vector2(0, 0.02), flip)              # (over its rim)
	for x in range(-4, 6):
		for y in [-1, 0]:
			gen.map.set_kind(int(at.x) + x + gen.corner.x, int(at.y) + y + gen.corner.y, ForestMap.PATH)
	gen._spot("chest", at + Vector2(dice.randi_range(-1, 2), -1), "log")


func _ring(at: Vector2, flip: bool) -> Dictionary:
	var many := 11
	for k in many:
		var a := TAU * k / many + dice.randf_range(-0.12, 0.12)
		_stand(["mush_a", "mush_b"][dice.randi() % 2], at + Vector2(0.5 + cos(a) * 2.7, 0.7 + sin(a) * 1.9), dice.randf() < 0.5)
	return _stand("mush_great", at + Vector2(0.5, 0.8), flip)
