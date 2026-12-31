extends SceneTree
## THE WEE FARM IN ANOTHER BIOME OF THE WORLD (scripts/highlands/farm.gd, biomes.gd): a tile of the forest's own map, and one whose numbers
## are below zero, are hoed, sown, watered and picked, saved, and opened again. For two players: tests/online_biomes.sh.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_farm.gd

const Spots := preload("res://tests/forest_spots.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Save := preload("res://scripts/save.gd")
const Breath := preload("res://scripts/breath.gd")
const TILE := 32.0

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(number: int, world := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = number
	g.world_save = world
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	g.players[0].unhurt = true
	return g


func _saved(g) -> Dictionary:
	g.world_save["id"] = "test"
	g.world_save["unsaved"] = false
	var d: Dictionary = JSON.parse_string(Save.text_of(g._world_now()))
	d.erase("id")
	return d


func _shut(g) -> void:
	g.world_save = {}
	g.characters = []
	g.free()


func _run() -> void:
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0
	for number in [7, 424242]:
		await _world(number)
	Biomes.ON = false
	print("%s  %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## A tile of open ground in the forest with room round it that a hoe can turn, no tree by it, where something wild grows if `wild` (NOWHERE: none).
func _spot(g, b: Dictionary, zero: bool, wild: bool) -> Vector2i:
	var box: Rect2i = b["box"]
	var herbs := {}
	for p in b["own"].herbs:
		herbs[Vector2i(int(p["x"]) >> 4, int(p["y"]) >> 4)] = true
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var t := Vector2i(x, y)
			if not Spots.owns(b, t) or not Spots.owns(b, t + Vector2i(4, 4)) or not Spots.owns(b, t - Vector2i(4, 4)):
				continue
			if zero and x >= 0 and y >= 0 or not g.map.walkable(x, y):
				continue
			if range(-2, 2).any(func(k): return g.farm.why_hoe(t + Vector2i(k, 0)) != "" or g.farm.why_hoe(t + Vector2i(k, 1)) != ""):
				continue
			if g.farm._tree_by(t + Vector2i(1, 0)):
				continue
			if not wild or herbs.has(t):
				return t
	return LandMap.NOWHERE


## What grows wild on this tile and is seen.
func _wild(g, t: Vector2i) -> Array:
	return g.farm.tools_at(t).plants_near(g.farm.foot(t)).filter(func(p): return g.farm.tile_of(Vector2(p["x"], p["y"]) * 2.0) == t)


func _world(number: int) -> void:
	var g = _game(number)
	var b: Dictionary = g.biomes.all[0]
	var box: Rect2i = b["box"]
	print("world %d, the forest in %s" % [number, box])
	g.players[0].global_position = Spots.by_way(b, 30.0) * TILE
	var from := Time.get_ticks_msec()
	while b["state"] != "here" and Time.get_ticks_msec() - from < 60000:
		await physics_frame
	_check(b["state"] == "here", "the forest is laid")
	var f = g.farm
	var other := _spot(g, b, false, true)
	_check(other != LandMap.NOWHERE, "there is ground to hoe in it where something wild grows: %s" % other)
	g.players[0].global_position = (Vector2(other) + Vector2(0.5, 1.5)) * TILE
	await _frames(20)
	var wild: Array = _wild(g, other)
	_check(wild.size() > 0 and f.hoe(0, other) and _wild(g, other).is_empty() and b["own"].tilled.has(other), "a hoe there clears it: %d wild plants, then none" % wild.size())
	_check(wild.all(func(p): return g.tools.bag_of(0).count(p["item"]) > 0), "and what grew there is yours: %s" % [wild.map(func(p): return p["item"])])
	var below := box.position.x < 0 or box.position.y < 0
	var at := _spot(g, b, below, false)
	_check(at != LandMap.NOWHERE and at != other, "and %s: %s" % ["with a number below zero" if below else "another", at])
	g.players[0].global_position = (Vector2(at) + Vector2(0.5, 1.5)) * TILE
	await _frames(20)
	var own: LandMap = b["own"]
	_check(f.map_at(at) == own and f.hoe(0, at) and f.hoe(0, at + Vector2i(1, 0)), "a hoe turns it")
	_check(own.tilled.has(at) and not g.map.tilled.has(at) and own.is_picked(at.x * 16 + 3, at.y * 16 + 3), "the forest's own map knows, so nothing wild grows on it")
	var bag = g.tools.bag_of(0)
	for id in ["foxglove_seed", "oak_sapling"]:
		bag.add(id, 1)
	_check(f.sow(0, at, "foxglove_seed"), "a seed goes in (%s)" % f.why_sow(at, "foxglove_seed"))
	f.pour(at)
	await _frames(30)
	_check(f.wetness(f.beds[at]) == 2 and f.look.ground_of(at) in ["forest", "moor"] and f.look.sprite(at) != null, "it is watered, and seen in the forest's earth (%s)" % f.look.ground_of(at))
	var d := _saved(g)
	_check(d["farm"]["beds"].size() == 3, "all three beds are in the save")
	_shut(g)
	var h = _game(number, d.duplicate(true))
	f = h.farm
	await _frames(10)
	_check(h.biomes.all[0]["state"] == "here" and f.beds.size() == 3 and f.beds.has(other) and f.beds.has(at) and f.beds[at]["p"] == "foxglove" and f.wetness(f.beds[at]) > 0, "opened again, they are where they were, and wet (%s)" % [f.beds])
	_check(h.biomes.all[0]["own"].tilled.has(at) and not h.map.tilled.has(at) and h.homes.back.is_empty(), "on the forest's own map again; nothing was given back")
	h.players[0].global_position = (Vector2(at) + Vector2(0.5, 1.5)) * TILE
	h.map.age += f.day()
	await _frames(40)
	_check(f.ripe(f.beds[at]), "a day later it is ripe")
	await _press(h, at, f.foot(at) + Vector2(0, 30), func(): return f.beds[at]["p"] == "")
	_check(h.tools.bag_of(0).count("foxglove") == int(f.GIVES) and f.beds[at]["p"] == "", "picked: %d foxgloves" % h.tools.bag_of(0).count("foxglove"))
	_check(f.remembers(f.beds[at]) == "foxglove", "its petals stay on the forest's earth")
	await _oak(h, at + Vector2i(1, 0))
	h.tools.bag_of(0).add("heather_seed", 1)
	_check(f.sow(0, at, "heather_seed") and f.beds[at]["touch"] == "foxglove", "and heather sown there takes them up")
	h.tools.bag_of(0).set_data([])
	f.turn_back(0, at)
	_check(h.tools.bag_of(0).count("heather_seed") == 1 and f.remembers(f.beds[at]) == "foxglove", "taken up again, the seed is yours and the petals lie there still")
	f.turn_back(0, at)
	await _frames(5)
	_check(not f.beds.has(at) and not h.biomes.all[0]["own"].tilled.has(at), "turned back, it is the forest's ground again")
	_shut(h)


## The axe in hand, from this place, at what stands on tile t, until `done` (as a player does it).
func _press(g, t: Vector2i, from: Vector2, done: Callable) -> void:
	var p = g.players[0]
	g.tools.hands[0].belt["axe"] = "bronze"
	p.global_position = from
	p.velocity = Vector2.ZERO
	p.input.slot_pick = g.tools.FIRST_TOOL + 1
	await _frames(2)
	p.input.slot_pick = -1
	await _frames(20)
	p.input.stick_aim = (g.farm.foot(t) + Vector2(0, -4) - from).normalized()
	for n in 12:
		p.input.attack_pressed = true
		p.input.attack_held = true
		await _frames(1)
		p.input.attack_pressed = false
		for k in 120:
			await _frames(1)
			if done.call():
				break
		p.input.attack_held = false
		await _frames(30)
		if done.call():
			break
	await _frames(120)


## An oak on a bed in the forest: grown, felled and dug out by the axe, and its stump is a bed's.
func _oak(g, t: Vector2i) -> void:
	var f = g.farm
	g.tools.bag_of(0).add("oak_sapling", 1)
	_check(f.sow(0, t, "oak_sapling"), "an oak sapling goes in (%s)" % f.why_sow(t, "oak_sapling"))
	for k in 3:
		f.pour(t)
		g.map.age += f.day()
	await _frames(40)
	_check(f.beds[t]["up"] == 1 and f.solid.has(t) and f.look.sprite(t) != null, "three days watered, it is a tree")
	var from: Vector2 = f.foot(t) + Vector2(-34, -2)
	await _press(g, t, from, func(): return f.beds[t]["up"] == 2)
	_check(f.beds[t]["up"] == 2 and g.tools.bag_of(0).count("oak_wood") > 0, "an axe fells it: %d oak wood, and its stump" % g.tools.bag_of(0).count("oak_wood"))
	await _press(g, t, from, func(): return not f.beds.has(t))
	_check(not f.beds.has(t) and not f.solid.has(t), "and digs the stump out")
