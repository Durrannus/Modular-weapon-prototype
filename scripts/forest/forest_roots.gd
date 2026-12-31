extends RefCounted
## ANCIENT ROOTS (Darren, 29 December 2026: "maybe have ancient roots that need iron", "Ok can do this for now but I'm Gona
## have a think on it"). Great roots have grown over some ways through the wood: an axe strong enough goes through them
## (forest_finds.gd ROOT_AXE: the one place that says how strong) and what is cut stays open. Behind them are short ways
## between glades that are near each other and far to walk, and little glades nobody else has found. NOTHING THE MAIN QUEST NEEDS
## is ever behind them: a forest is laid whole without them first, and these are ways and glades besides.
##
## How many, where and what they hide are Claude's. All of it comes from dice of its own, so the forest is otherwise as it was.
## Only the map and plain values, on the thread that lays a land (forest_gen.gd asks).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Breath := preload("res://scripts/breath.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const W := Plan.W
const H := Plan.H

const SHORT_WAYS := 4                 # ways through that spare a long walk
const SECRETS := 5                    # glades of their own
const APART := 40.0                   # tiles between two tangles of roots, at the least
const NEARER := 24.0                  # ... or this, where there is little room
const LONG := 2.2                     # a short way spares a walk at least this many times as long,
const SPARES := 40.0                  # and at least this many tiles of it
const SECRET_R := 3.7                 # half a secret glade's width, tiles
const NEAR_OPEN := -3.5               # (forest_gen.gd `open`) nearer than this to a way or a glade is no close wood
const WIDEST := 5                     # tiles: roots span no more
const HOLDS := ["chest", "hideaway", "chest", "pool", "chest"]      # what lies in the secret glades, in turn

var gen
var plan: Plan
var dice := RandomNumberGenerator.new()
var apart := APART
var found: Array = []                 # [{at: the middle of the roots (forest's own tiles), line, secret: where its glade is, or null}]


func _init(gen_) -> void:
	gen = gen_
	plan = gen.plan
	dice.seed = gen.map.seed_value * 7919 + 173


## Opens the short ways and the secret glades, once the forest's own are open.
func open() -> void:
	_secret_glades()
	_short_ways()
	if found.size() < SECRETS:            # (a forest with little close wood: they may lie nearer each other)
		apart = NEARER
		_secret_glades()


# --- Where there is room for them -----------------------------------------------------------------------------------------

## Is all the ground within `r` tiles close wood, nothing open near it and nothing but trees and thorns to grow there? What
## the glades `own` (nodes) open themselves does not count.
func _wood(at: Vector2, r: float, own: Array = []) -> bool:
	if at.x < r + 5 or at.x > W - r - 6 or plan.inward(at.y) > H - r - 6 or plan.inward(at.y) < Plan.STRIP + r + 7:
		return false
	Breath.take()
	for y in range(floori(at.y - r), ceili(at.y + r) + 1):
		for x in range(floori(at.x - r), ceili(at.x + r) + 1):
			var t := Vector2(x, y)
			if t.distance_to(at) > r:
				continue
			var its := NEAR_OPEN
			for n: int in own:
				its = maxf(its, gen.width_of(n) - t.distance_to(plan.nodes[n]["at"]) + 0.05)
			if gen.open[y * W + x] > its or its < 0.0 and gen.closes(x, y) in [ForestMap.CLEAR, ForestMap.WALL]:
				return false
	return true


func _far_from_others(at: Vector2) -> bool:
	return found.all(func(f): return f["at"].distance_to(at) >= apart)


func _keeps_off_places(at: Vector2) -> bool:
	return plan._free(at, "", "") and plan.spots.keys().all(func(id): return not plan.ground_of(id).grow(5).has_point(at))


## Little glades: up or down the screen from one people know, a short way through the wood, the roots across its mouth.
func _secret_glades() -> void:
	var order := range(plan.nodes.size())
	_shuffle(order)
	for n: int in order:
		if found.size() >= SECRETS:
			return
		var node: Dictionary = plan.nodes[n]
		if node["entry"] >= 0 or node["place"] != "":
			continue
		for up in [-1.0, 1.0]:                     # (above it first: roots seen from before them)
			if _secret_at(n, up):
				break


func _secret_at(n: int, up: float) -> bool:
	var from: Vector2 = plan.nodes[n]["at"]
	var r: float = gen.width_of(n)
	var mouth := from + Vector2(dice.randf_range(-0.3, 0.3) * r, up * (r + 3.0)).round()
	var turn := dice.randf_range(-4.0, 4.0)
	var at := (mouth + Vector2(turn, up * (SECRET_R + dice.randf_range(3.5, 5.5)))).round()
	if not _far_from_others(mouth) or not _keeps_off_places(at) or not _wood(at, SECRET_R + 2.6):
		return false
	# (The way there: straight through the roots, then round to the glade. Nothing else may be near it.)
	var line := PackedVector2Array()
	for i in 41:
		var u := i / 40.0
		line.append(from.lerp(mouth, u * 2.0) if u < 0.5 else mouth.lerp(at, u * 2.0 - 1.0) if u > 0.65 else mouth + Vector2(0, up * (u - 0.5) * 6.0))
	for p in line:
		if p.distance_to(from) > r + 1.0 and not _wood(p, 3.5, [n]):
			return false
	_take(line, mouth)
	gen.stamp(at, SECRET_R, 2.6)
	found.append({"at": mouth, "line": line, "secret": at})
	return true


## Ways through between glades that lie near each other and are far apart on foot.
func _short_ways() -> void:
	var near: Array = []
	for a in plan.nodes.size():
		if plan.nodes[a]["place"] != "" or plan.nodes[a]["entry"] >= 0:
			continue
		var far := _walks(a)
		for b in range(a + 1, plan.nodes.size()):
			var straight: float = plan.nodes[a]["at"].distance_to(plan.nodes[b]["at"])
			if plan.nodes[b]["place"] != "" or plan.nodes[b]["entry"] >= 0 or straight > 46.0 or not far.has(b):
				continue
			if far[b] > straight * LONG and far[b] - straight > SPARES and plan._neighbours(a, b):
				near.append([far[b] - straight, a, b])
	near.sort_custom(func(p, q): return p[0] > q[0])
	var made := 0
	for e in near:
		if made < SHORT_WAYS and _short_way(e[1], e[2]):
			made += 1


## How many tiles' walk every glade is from this one.
func _walks(from: int) -> Dictionary:
	var far := {from: 0.0}
	var line := [from]
	while not line.is_empty():
		var at: int = line.pop_front()
		for n: int in plan.nodes[at].get("links", []):
			var c: float = far[at] + (plan.line_of(at, n)["line"] as PackedVector2Array).size() / 1.6
			if c < far.get(n, INF):
				far[n] = c
				line.append(n)
	return far


func _short_way(a: int, b: int) -> bool:
	var pa: Vector2 = plan.nodes[a]["at"]
	var pb: Vector2 = plan.nodes[b]["at"]
	for again in 6:
		var side := (pb - pa).orthogonal() * dice.randf_range(-0.24, 0.24)
		var line := PackedVector2Array()
		var n := ceili(pa.distance_to(pb) * 1.6)
		for i in n + 1:
			var u := float(i) / n
			line.append(pa.lerp(pb, u) + side * sin(u * PI))
		var shut := _all_wood(line, a, b)
		var at := _steep(line, a, b) if shut else Vector2.INF
		if at != Vector2.INF and _far_from_others(at):
			_take(line, at)
			found.append({"at": at, "line": line, "secret": null})
			return true
	return false


func _all_wood(line: PackedVector2Array, a: int, b: int) -> bool:
	for p in line:
		if p.distance_to(plan.nodes[a]["at"]) > gen.width_of(a) + 1.0 and p.distance_to(plan.nodes[b]["at"]) > gen.width_of(b) + 1.0 \
				and (not _wood(p, 3.5, [a, b]) or not _keeps_off_places(p)):
			return false
	return true


## Where on a way roots could lie: where it runs up or down the screen, a little way in from the glade at either end.
func _steep(line: PackedVector2Array, a: int, b: int) -> Vector2:
	var best := Vector2.INF
	var least := 0.75
	for i in range(3, line.size() - 3):
		var off: float = minf(line[i].distance_to(plan.nodes[a]["at"]) - gen.width_of(a), line[i].distance_to(plan.nodes[b]["at"]) - gen.width_of(b))
		var run := (line[i + 3] - line[i - 3]).abs()
		if off < 2.8 or off > 7.0 or run.x / maxf(run.y, 0.01) >= least:
			continue
		least = run.x / maxf(run.y, 0.01)
		best = line[i].round()
	return best


## Opens a way, three tiles wide, dead straight up the screen where the roots will lie.
func _take(line: PackedVector2Array, at: Vector2) -> void:
	for i in line.size():
		if absf(line[i].y - at.y) <= 2.0 and absf(line[i].x - at.x) < 4.0:
			line[i].x = at.x
		gen.stamp(line[i], 1.5, 1.45)
	for y in range(-2, 3):
		gen.stamp(at + Vector2(0, y), 1.1, 1.05)


# --- Once the trees have closed in ----------------------------------------------------------------------------------------

## The wood stands close on either side of the roots, whatever it did by chance.
func pinch() -> void:
	for f in found:
		for y in range(-2, 2):
			for x in range(-5, 6):
				var t: Vector2 = f["at"] + Vector2(x, y)
				if absi(x) > 1:
					gen.close(int(t.x), int(t.y))


## The roots themselves: the way is shut, two tiles deep. (After the pockets nobody can get to have been filled in.)
func shut() -> void:
	for f in found:
		var at: Vector2i = Vector2i(f["at"]) + gen.corner
		var tiles: Array = []
		for y in [at.y - 1, at.y]:
			for side: int in [1, -1]:
				var x: int = at.x if side > 0 else at.x - 1
				while gen.map.walkable(x, y) and absi(x - at.x) <= WIDEST:
					tiles.append(Vector2i(x, y))
					x += side
		var xs := tiles.map(func(t): return t.x)
		if tiles.is_empty() or xs.max() - xs.min() >= WIDEST:
			continue
		for t: Vector2i in tiles:
			gen.map.thick[ForestMap.key(t.x, t.y)] = ForestMap.ROOTS
		var piece := {"piece": ["roots_a", "roots_b"][dice.randi() % 2], "at": Vector2((xs.min() + xs.max() + 1) * 0.5, at.y + 0.9), "flip": dice.randf() < 0.5}
		gen.map.stood.append(piece)
		gen.map.roots.append({"at": at, "tiles": tiles, "stands": piece, "cut": false, "secret": Vector2i(f["secret"]) + gen.corner if f["secret"] != null else ForestMap.NOWHERE, "holds": ""})


## What the secret glades hold, and the word of all of it for the maps.
func tell() -> void:
	var k := 0
	for r in gen.map.roots:
		gen.map.spots.append({"kind": "roots", "at": r["at"], "where": "roots", "what": ""})
		if r["secret"] == ForestMap.NOWHERE:
			continue
		r["holds"] = HOLDS[k % HOLDS.size()]
		k += 1
		var at: Vector2 = Vector2(r["secret"] - gen.corner)
		var side := 1.0 if dice.randf() < 0.5 else -1.0
		match str(r["holds"]):
			"hideaway":                            # somebody lived here once (their tent stands off the way in)
				side = 1.0 if r["at"].x > r["secret"].x else -1.0
				gen.stand_piece("elf_tent", at + Vector2(-1.4 * side + 0.5, 0.2), side > 0)
				gen._spot("chest", at + Vector2(1.6 * side, 0), "secret")
			"pool":                                # water nobody drinks from, and what was dropped in it
				for t: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, -1)]:
					gen.map.set_kind(int(at.x + t.x) + gen.corner.x, int(at.y + t.y) + gen.corner.y, ForestMap.WATER)
				gen._spot("chest", at + Vector2(2.4 * side, 1.4).round(), "secret")
			_:
				gen._spot("chest", at + Vector2(0, -1), "secret")


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
