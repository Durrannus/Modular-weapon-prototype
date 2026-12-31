extends SceneTree
## Hollowoak Forest: what its hills and its ground give (30 December 2026). Where the iron, the coal and the plants lie in
## several forests, and that nobody can dig round ancient roots or into a place; then in the game: iron and coal dug, how the
## ground looks the moment a tile is gone, the dark of a long way in, a room shut in the rock, plants gathered and grown again.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_dig.gd [-- seeds=40]

const Forest := preload("res://scripts/forest/forest.gd")
const Gen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plants := preload("res://scripts/forest/forest_plants.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0

var failed := 0
var g
var p
var tools
var map


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var seeds := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.trim_prefix("seeds="))
	for s in range(1, seeds + 1):
		_land(s, Gen.make(s))
	_things()
	Forest.ForestFoes.ON = 0          # (its enemies are not what is tried here: tests/forest_foes.gd)
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script")]
	root.add_child(g)
	await _frames(20)
	p = g.players[0]
	tools = g.tools
	map = g.map
	await _ore("iron_ore", 4)
	await _ore("coal", 3)
	await _fixed()
	await _way_in()
	await _room()
	await _plants()
	await _full()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


# --- The land ---------------------------------------------------------------------------------------------------------------

func _land(s: int, m: ForestMap) -> void:
	var bear := Vector2(m.places.filter(func(q): return q["id"] == "bear")[0]["at"])
	var n := [0, 0, 0]
	var far := [0.0, 0.0, 0.0]
	var seen := [0, 0, 0]                       # the ore somebody walking by can see: open ground within two tiles
	var wrong := 0
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			var o: int = m.ores[ForestMap.key(x, y)]
			if o == 0:
				continue
			n[o] += 1
			far[o] += bear.distance_to(Vector2(x, y))
			wrong += 1 if m.fixed(x, y) or not m.is_rock(x, y) or m.veil_at(x, y) >= 0 else 0
			seen[o] += 1 if range(-2, 3).any(func(v): return range(-2, 3).any(func(u): return m.walkable(x + u, y + v))) else 0
	check("%d: iron to be seen on %d tiles and coal on %d" % [s, seen[1], seen[2]], seen[1] >= 150 and seen[2] >= 80)
	check("%d: coal lies round the bear's cave (%d tiles from it), iron farther out (%d)" % [s, far[2] / n[2], far[1] / n[1]], far[2] / n[2] < far[1] / n[1] * 0.75)
	check("%d: none of it where nobody can dig" % s, wrong == 0)
	_no_way_round(s, m)
	var kinds := {}
	var got := m.reach(Vector2i(m.spawn))
	var lost := 0
	for h in m.herbs:
		kinds[h["item"]] = kinds.get(h["item"], 0) + 1
		var t := Vector2i((h["at"] as Vector2).floor()) - m.region.position
		lost += 1 if got[t.y * m.region.size.x + t.x] == 0 else 0
	check("%d: every ground has its plant %s" % [s, kinds], kinds.size() == 6 and kinds.values().all(func(k): return k >= 6))
	check("%d: every plant can be walked to but %d behind roots or thorns" % [s, lost], lost <= 12)
	var bare := m.spots.filter(func(q): return q["kind"] == "gather" and not m.herbs.any(func(h): return h["at"].distance_to(Vector2(q["at"])) < 4.0))
	check("%d: something grows wherever there should be something to gather (%s)" % [s, bare.map(func(q): return q["at"])], bare.is_empty())


## With every tile dug that can be, what lies behind ancient roots and in the shut places is still shut.
func _no_way_round(s: int, m: ForestMap) -> void:
	var w := m.region.size.x
	var open := PackedByteArray()
	open.resize(w * m.region.size.y)
	for i in open.size():
		var t := Vector2i(i % w, i / w) + m.region.position
		open[i] = 1 if m.walkable(t.x, t.y) or m.is_rock(t.x, t.y) and not m.fixed(t.x, t.y) else 0
	var from := Vector2i(m.spawn) - m.region.position
	var line := [from.y * w + from.x]
	open[line[0]] = 2
	while not line.is_empty():
		var at: int = line.pop_back()
		for d in [1, -1, w, -w]:
			if at + d >= 0 and at + d < open.size() and open[at + d] == 1:
				open[at + d] = 2
				line.append(at + d)
	var round := m.roots.filter(func(r): return r["secret"] != ForestMap.NOWHERE and open[(r["secret"].y - m.region.position.y) * w + r["secret"].x - m.region.position.x] == 2)
	check("%d: nobody digs their way round ancient roots (%s)" % [s, round.map(func(r): return r["secret"])], round.is_empty())


func _things() -> void:
	for id in ["iron_ore", "coal", "oak_wood"] + Plants.HERBS.values().map(func(h): return h["item"]):
		check("%s: a name, a few words and a picture" % id, Bag.ORDER.has(id) and Bag.NAMES.has(id) and str(Bag.TEXTS[id]).length() in range(10, 60) and Tools.ItemArt.size("item_" + id) != Vector2.ZERO and Tools.ItemArt.size("drop_" + id) != Vector2.ZERO)
	var book: Dictionary = Art.json("forest/trees.json")["pieces"]
	check("every plant's pictures are there", Plants.HERBS.values().all(func(h): return (h["pieces"] + [h["cut"]]).all(func(n): return book.has(n))))


# --- In the game ------------------------------------------------------------------------------------------------------------

func _put(tile: Vector2) -> void:
	p.global_position = tile * TILE
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.rig.snap()
	g.land.jumped()
	g.solid.settle()
	await _frames(10)


## Swings the tool in hand `n` times this way.
func _swing(n: int, way: Vector2) -> void:
	p.input.stick_aim = way
	p.aim_dir = way
	p.input.attack_held = true
	var h = tools.hands[0]
	for k in n:
		for i in 120:
			await physics_frame
			if h.struck:
				break
		for i in 120:
			if not h.struck:
				break
			await physics_frame
	p.input.attack_held = false
	await _frames(40)


## A tile of rock with open ground in front of it and rock behind, where `is_it` says so.
func _face(is_it: Callable, deep := 1) -> Vector2i:
	for y in range(map.region.position.y + 24, map.region.end.y - 6):
		for x in range(map.region.position.x + 6, map.region.end.x - 6):
			if map.is_rock(x, y) and is_it.call(x, y) and range(1, 4).all(func(v): return map.walkable(x, y + v)) and range(1, deep).all(func(v): return map.is_rock(x, y - v) and not map.fixed(x, y - v) and (v < 2 or map.is_rock(x - 1, y - v) and map.is_rock(x + 1, y - v))):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _ore(item: String, blows: int) -> void:
	var t := _face(func(x, y): return map.ore_at(x, y) == item)
	await _put(Vector2(t) + Vector2(0.5, 1.8))
	tools.hands[0].belt["pickaxe"] = "basic"
	tools.hold_tool(0, "pickaxe")
	check("%s takes %d blows of a shoddy pickaxe" % [item, blows], is_equal_approx(tools.need_of(tools.find(p, tools.hands[0], Vector2.UP)), blows))
	check("rock is drawn there", g.land.looks.fields["sharp"].get_pixelv(t - map.region.position).a > 0.8)
	var n := 0
	while map.is_rock(t.x, t.y) and n < 6:
		await _swing(1, Vector2.UP)
		n += 1
	var now: Color = g.land.looks.fields["sharp"].get_pixelv(t - map.region.position)
	check("%s dug in %d swings: one piece, open floor, and it is drawn so" % [item, n], map.walkable(t.x, t.y) and tools.bag_of(0).count(item) == 1 and map.ore_at(t.x, t.y) == "" and now.b > 0.9 and now.a < 0.2)
	p.input.move = Vector2.UP
	await _frames(40)
	p.input.move = Vector2.ZERO
	check("and it is walked into", p.global_position.y < (t.y + 1) * TILE)


func _fixed() -> void:
	var bear: Dictionary = map.places.filter(func(q): return q["id"] == "bear")[0]
	var t := _face(func(x, y): return map.fixed(x, y) and map.ground(x, y) == ForestMap.HILLS and Vector2(x, y).distance_to(bear["at"]) < 20.0)
	await _put(Vector2(t) + Vector2(0.5, 1.8))
	await _swing(4, Vector2.UP)
	check("the walls of the bear's cave cannot be dug (%s)" % t, map.is_rock(t.x, t.y))


## The nearest open ground straight to one side of `from`, or straight up: how many tiles, and which way (60: none).
func _way_out(from: Vector2i) -> Dictionary:
	var best := {"n": 60, "dir": Vector2i.ZERO}
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		for u in range(1, best["n"]):
			var at := from + dir * u
			if map.walkable(at.x, at.y):
				best = {"n": u, "dir": dir}
			if map.walkable(at.x, at.y) or map.fixed(at.x, at.y) or map.veil_at(at.x, at.y) >= 0:
				break
	return best


func _way_in() -> void:
	var t := _face(func(x, y): return not map.fixed(x, y) and map.veil_at(x, y) < 0 and range(12, 60).has(_way_out(Vector2i(x, y - 10))["n"]), 12)
	await _put(Vector2(t) + Vector2(0.5, 2.0))
	var took := 0
	for v in 11:
		map.dig(t.x, t.y - v)
		var was := Time.get_ticks_usec()
		g.land.changed(t - Vector2i(0, v))
		g.land.dug_now(t - Vector2i(0, v))
		took = maxi(took, Time.get_ticks_usec() - was)
	print("      a tile dug is drawn in %.2f ms at most" % (took / 1000.0))
	var dark := range(0, 11).map(func(v): return g.land.looks.shade_at(Vector2(t) + Vector2(0.5, 0.5 - v)))
	check("a way in grows darker, a little at a time %s" % [dark.map(func(d): return snappedf(d, 0.01))], dark[0] < 0.15 and dark[10] > 0.85 and range(1, 11).all(func(v): return dark[v] >= dark[v - 1] - 0.001 and dark[v] - dark[v - 1] < 0.3))
	# Another way out from its end, to the nearest open ground: the light comes in there as it did at the first.
	var from := t - Vector2i(0, 10)
	var best := _way_out(from)
	for u in range(1, best["n"]):
		var at: Vector2i = from + best["dir"] * u
		map.dig(at.x, at.y)
		g.land.changed(at)
		g.land.dug_now(at)
	var inside: Vector2i = from + best["dir"] * maxi(best["n"] - 3, 0)
	var there: float = g.land.looks.shade_at(Vector2(inside) + Vector2(0.5, 0.5))
	check("a second mouth, %d tiles along, lets the light in (%.2f, a way in as deep %.2f)" % [best["n"], there, dark[3]], best["n"] < 60 and there < dark[3] + 0.2 and there < dark[10] - 0.2)
	var fresh = load("res://scripts/forest/forest_looks.gd").new(map)
	var worst := 0.0
	for y in range(t.y - 20, t.y + 6):
		for x in range(t.x - 6, t.x + 20):
			worst = maxf(worst, absf(fresh.fields["soft_b"].get_pixelv(Vector2i(x, y) - map.region.position).a - g.land.looks.fields["soft_b"].get_pixelv(Vector2i(x, y) - map.region.position).a))
	check("the rock round it is lit as if the land had been laid so (within %.2f tiles)" % (worst * 4.0), worst < 0.2)


func _room() -> void:
	var v: Dictionary = map.spots.filter(func(q): return q["where"] == "pocket")[0]
	var at: Vector2i = v["at"]
	check("a room shut in the rock looks like rock", map.is_rock(at.x, at.y) and map.veil_at(at.x, at.y) >= 0 and g.land.looks.fields["sharp"].get_pixelv(at - map.region.position).a > 0.8)
	var pegs: int = g.land.things.chunks.values().reduce(func(n, c): return n + c.filter(func(q): return q.get("says", "") == "spark").size(), 0)
	map.dig(at.x, at.y + 1)
	g.land.changed(at + Vector2i(0, 1))
	g.land.dug_now(at + Vector2i(0, 1))
	g.dug_at(at + Vector2i(0, 1))
	await _put(Vector2(at) + Vector2(0.5, 1.2))
	var now: int = g.land.things.chunks.values().reduce(func(n, c): return n + c.filter(func(q): return q.get("says", "") == "spark").size(), 0)
	check("its wall dug, all nine tiles of it are open, and what is in it stands there", range(-1, 2).all(func(y): return range(-1, 2).all(func(x): return map.walkable(at.x + x, at.y + y))) and now == pegs + 1 and map.veil_at(at.x, at.y) < 0)


func _plants() -> void:
	for ground in Plants.HERBS:
		var its: Dictionary = Plants.HERBS[ground]
		var h: Dictionary = {}
		var way := Vector2.ZERO
		for q in map.herbs:
			for d in [Vector2.LEFT, Vector2.RIGHT]:
				var from: Vector2i = Vector2i((q["at"] - d * 0.9).floor())
				if h.is_empty() and q["item"] == its["item"] and map.walkable(from.x, from.y) and map.herbs.all(func(o): return is_same(o, q) or o["at"].distance_to(q["at"] - d * 0.9) > 2.0) and map.things.all(func(o): return Vector2(o["x"], o["y"]).distance_to(q["at"] * 16.0) > 64.0):
					h = q
					way = d
		await _put(h["at"] - way * 0.9 - Vector2(0, 0.1))
		tools.hold_tool(0, "axe")
		way = (h["at"] * TILE - Vector2(0, 8) - p.global_position).normalized()
		await _swing(1, way)
		check("%s gathered by hand: one of it, and its cut stems are left (%s)" % [its["item"], h["piece"]], tools.bag_of(0).count(its["item"]) == 1 and h["piece"] == its["cut"] and g.land.node_of(h) != null)
		await _swing(1, way)
		check("... and no more of it", tools.bag_of(0).count(its["item"]) == 1)
	map.age += Tools.REGROW + 1.0
	await _frames(140)
	check("after a day and a night they have all grown again", map.herbs.all(func(q): return q["piece"] == q["grown"]) and map.picked.is_empty())


func _full() -> void:
	var bag = tools.bag_of(0)
	bag.add("stone", 99 * 40)
	var had: int = bag.count("coal")
	tools.won(0, "sloe", 500, Vector2.ZERO)
	tools.won(0, "sloe", 1, Vector2.ZERO)
	await _frames(3)
	check("with no room left the screen says so (%s)" % g.ui.hint, g.ui.hint == "Your inventory is full" and bag.count("coal") == had)
