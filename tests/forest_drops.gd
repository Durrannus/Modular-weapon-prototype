extends SceneTree
## WHAT IS DROPPED BESIDE A TREE (scripts/highlands/drops.gd, landing.gd): beside each kind of tree and stump of Hollowoak Forest, where it is
## part of a world, and of the Highlands. It lies where it can be taken and seen, and nobody lands behind a tree after a journey either.
## What hides it is asked of the picture that is drawn, not of landing.gd's own sums.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_drops.gd

const Spots := preload("res://tests/forest_spots.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const Landing := preload("res://scripts/highlands/landing.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Breath := preload("res://scripts/breath.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0
const PX := 0.8                          # world units to a pixel of the forest's sheet
const ROUND := [Vector2(0, -12), Vector2(0, -30), Vector2(0, -70), Vector2(0, -110), Vector2(-18, -20), Vector2(18, -20), Vector2(50, -90), Vector2(-50, -90), Vector2(0, 10)]      # where it is let go, from the tree's foot
const MANY := 12                         # trees of each kind

var fails := 0
var checks := 0
var book: Dictionary
var sheet: Image


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _run() -> void:
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0
	book = Art.json("forest/trees.json")["pieces"]
	sheet = Art.texture("forest/trees.png").get_image()
	if sheet.is_compressed():
		sheet.decompress()
	for number in [7, 424242]:
		await _world(number)
	Biomes.ON = false
	print("%s  %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _world(number: int) -> void:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")]
	g.world_seed = number
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	for p in g.players:
		p.unhurt = true
	var b: Dictionary = g.biomes.all[0]
	print("world %d" % number)
	g.players[0].global_position = Spots.by_way(b, 30.0) * TILE
	var from := Time.get_ticks_msec()
	while b["state"] != "here" and Time.get_ticks_msec() - from < 60000:
		await physics_frame
	_check(b["state"] == "here", "the forest is laid")
	var trees: Dictionary = _trees(g)
	for name: String in ForestTrees.PIECES:
		if name.contains("stump"):
			trees[name] = _stumps(g, name, trees)
		_check(trees.get(name, []).size() > 0, "there is a %s: %d" % [name, trees.get(name, []).size()])
	_check(trees.keys().any(func(n): return not ForestTrees.PIECES.has(n)), "and the Highlands' own: %s" % [trees.keys().filter(func(n): return not ForestTrees.PIECES.has(n))])
	for name: String in trees:
		_beside(g, name, trees[name])
	_journeys(g, trees)
	g.world_save = {}
	g.characters = []
	g.free()
	await process_frame


## Up to MANY of each kind of tree that stands in this world: name -> [the map's things].
func _trees(g) -> Dictionary:
	var out := {}
	for c in g.map._things_by_chunk:
		for t in g.map._things_by_chunk[c]:
			var n := str(t["n"])
			if (ForestTrees.PIECES.has(n) or n.begins_with("pine") or n.begins_with("rowan")) and out.get_or_add(n, []).size() < MANY:
				out[n].append(t)
	return out


## Stumps where oaks stood (an oak felled leaves one: tools.gd).
func _stumps(g, name: String, trees: Dictionary) -> Array:
	var out: Array = []
	for oak in ForestTrees.STUMPS:
		if ForestTrees.STUMPS[oak] == name and out.is_empty() and trees.get(oak, []).size() > 1:
			var t: Dictionary = trees[oak].pop_back()
			var own = g.map.own_map(int(t["x"]) >> 4, int(t["y"]) >> 4)
			own.remove_thing(t)
			var stump := {"n": name, "x": t["x"], "y": t["y"], "f": t.get("f", false)}
			own.add_thing(stump)
			out.append(stump)
	return out


func _beside(g, name: String, which: Array) -> void:
	var far := 0.0
	var bad: Array = []
	var n := 0
	for t in which:
		var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
		for off: Vector2 in ROUND:
			if not g.map.walkable(floori((foot + off).x / TILE), floori((foot + off).y / TILE)):
				continue                     # (nobody can be there to let it go)
			var d: Dictionary = g.loot.drops.drop("stone", 1, foot + off)
			var at: Vector2 = d["at"]
			n += 1
			far = maxf(far, at.distance_to(foot + off))
			var row := Landing._row(g.map, t)
			if (row["solid"] as Rect2).has_point(at):
				bad.append("in it, let go at %s" % off)
			elif _covered(t, at - foot) > 0.34 if ForestTrees.PIECES.has(name) else Landing.hidden(g, at, [row]) and at.y < foot.y - 20.0 and off.y > -20.0:
				bad.append("behind it at %s, let go at %s" % [at - foot, off])
			g.loot.drops.lying.erase(d)
			if d.has("node") and is_instance_valid(d["node"]):
				d["node"].free()
	_check(bad.is_empty(), "%s: what is let go round it lies clear and can be seen, %d times, %d at most from there%s" % [name, n, roundi(far), "" if bad.is_empty() else ": " + str(bad.slice(0, 4))])


## How much of a thing lying at `at` (from the tree's foot) the tree is drawn over, wood or leaves: 0 to 1.
func _covered(t: Dictionary, at: Vector2) -> float:
	if at.y >= 0.0:
		return 0.0                       # (in front of it)
	var p: Dictionary = book[ForestTrees.PIECES[str(t["n"])]]
	var over := 0
	var all := 0
	for y in range(-16, 0, 2):
		for x in range(-8, 9, 2):
			var q := (at + Vector2(x, y)) / PX
			if bool(t.get("f", false)):
				q.x = -q.x
			q += Vector2(p["foot"][0], p["foot"][1])
			all += 1
			over += 1 if [p["rect"], p.get("leaves", [])].any(func(r): return _ink(r, q)) else 0
	return float(over) / float(all)


func _ink(r: Array, q: Vector2) -> bool:
	return not r.is_empty() and Rect2(0, 0, r[2], r[3]).has_point(q) and sheet.get_pixel(int(r[0]) + int(q.x), int(r[1]) + int(q.y)).a > 0.35


## A journey that ends right behind a tree: both stand near it, on open ground, and neither behind it.
func _journeys(g, trees: Dictionary) -> void:
	for name: String in ["wood_oak_a", "wood_oak_b", "wood_oak_c", "wood_sap_a", "wood_sap_b"]:
		for t in trees[name]:
			var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
			var at: Array = Landing.places(g, foot + Vector2(0, -24), 2)
			var near := Landing._things(g, foot)
			if not at.all(func(p): return Landing.stands(g, p, near) and p.distance_to(foot) < Landing.REACH + 30.0 and _covered(t, p + Vector2(0, Landing.FEET) - foot) <= 0.34) or at[0].distance_to(at[1]) < Landing.APART - 1.0:
				_check(false, "a journey to behind %s ends at %s" % [name, at.map(func(p): return p - foot)])
				return
	_check(true, "a journey that ends behind a tree puts two players beside it")
