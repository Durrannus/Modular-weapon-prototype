extends SceneTree
## Checks for the wee farm (farm.gd, farm_plants.gd, farm_look.gd, farm_work.gd): every plant's seed and its pictures, the hoe, the
## can, sowing, growing wet and dry, picking, seeds from wild plants, trees and their stumps, the Builder's Tool, building beside
## it, and that all of it is saved and an older save opens without it.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_farm.gd [-- only=lists|hoe|grow|can|wild|trees|build|saved|forest]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Forest := preload("res://scripts/forest/forest.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Farm := preload("res://scripts/highlands/farm.gd")
const Work := preload("res://scripts/highlands/farm_work.gd")
const Look := preload("res://scripts/highlands/farm_look.gd")
const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const T := 32.0
const W := 6
const H := 4

var fails := 0
var checks := 0
var only := ""
var g
var f
var p
var field := Vector2i(-1, -1)           # the top left of W by H tiles a hoe goes into


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_farm_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	await _frames(2)
	if only in ["", "lists"]:
		_lists()
	for part in ["hoe", "grow", "can", "wild", "trees", "build", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	if only in ["", "forest"]:
		await _forest()
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)


func _open(save := {}) -> void:
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = WORLD
	g.world_save = save
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(4)
	f = g.farm
	p = g.players[0]
	if field.x < 0:
		field = _find_field()
		_check(field.x >= 0, "there is a field near the cave: %s" % field)
	_stand(field + Vector2i(1, 1))


func _shut() -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	g = null
	await _frames(2)


func _find_field() -> Vector2i:
	var c := Vector2i(p.global_position / T)
	for r in range(3, 50):
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) == r and range(W * H).all(func(k): return f.why_hoe(Vector2i(x + k % W, y + k / W)) == ""):
					return Vector2i(x, y)
	return Vector2i(-1, -1)


func _stand(t: Vector2i) -> void:
	p.global_position = (Vector2(t) + Vector2(0.5, 0.5)) * T
	p.velocity = Vector2.ZERO


## The thing goes in the inventory and in the hand.
func _hold(id: String, n := 1) -> void:
	g.tools.bag_of(0).add(id, n)
	var k: int = g.tools.put_on(0, id)
	p.input.slot_pick = k
	await _frames(1)
	p.input.slot_pick = -1
	await _frames(2)


## Aims at tile t and presses, for so many ticks.
func _use(t: Vector2i, n := 2, after := 60) -> void:
	p.input.stick_aim = ((Vector2(t) + Vector2(0.5, 0.5)) * T - p.global_position).normalized()
	await _frames(1)
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(n)
	p.input.attack_held = false
	await _frames(after)


func _days(n: float) -> void:
	g.map.age += n * Farm.day()


func _bag(id: String) -> int:
	return g.tools.bag_of(0).count(id)


# --- What there is ---------------------------------------------------------------------------------------------------------

## Has it a picture of its own for the inventory?
func _drawn(id: String) -> bool:
	return ItemArt.icon_used(id).size.x > 2.0


func _lists() -> void:
	_check((["heather"] + Tools.FLOWERS).all(func(id): return Plants.PLANTS.has(id)), "every flower of the moor has seeds")
	var book: Dictionary = Art.json("farm/plants.json")
	for plant in Plants.PLANTS:
		var id := Plants.seed_of(plant)
		var row: Array = Plants.PLANTS[plant]
		var ok: bool = id in Plants.SEEDS and id in Bag.ORDER and plant in Bag.ORDER and Bag.name_of(id) == row[0] and Bag.text_of(id) != "" and Plants.of_seed(id) == plant
		var pics: Array = ["seed_wet", "seed_dry", row[2], "sprout_%s_wet" % book["sprout"].get(plant, "pair"), "sprout_%s_dry" % book["sprout"].get(plant, "pair")] + row[3]
		var lost := pics.filter(func(n): return Look.piece(n).is_empty())
		_check(ok and lost.is_empty() and _drawn(id) and Bag.stack_of(id) > 1, "%s: in the inventory, with every picture from seed to ripe %s" % [id, lost if not lost.is_empty() else ""])
	for tree in Plants.TREES:
		var id := Plants.seed_of(tree)
		var row: Array = Plants.TREES[tree]
		var lost: Array = (["sapling_%s_wet" % tree, "sapling_%s_dry" % tree, "half_" + tree] + row[1] + row[2] + row[2].map(func(n): return "shoot_" + n)).filter(func(n): return Look.piece(n).is_empty())
		_check(id in Plants.SEEDS and id in Bag.ORDER and Bag.name_of(id) == row[0] and _drawn(id) and lost.is_empty(), "%s: with every picture from sapling to stump %s" % [id, lost if not lost.is_empty() else ""])
	_check(Plants.SEEDS.size() == Plants.PLANTS.size() + Plants.TREES.size(), "one kind of seed for each, and no more")
	for id in [Work.HOE, Work.CAN]:
		_check(_drawn(id) and id in Tools.USABLE and Bag.stack_of(id) == 1, "%s: a picture, a place on the bar, one of it" % id)
	var r: Dictionary = Stations.recipe("watering_can")
	_check(r.get("learn") == "watering_can" and Stations.needs_of("watering_can") == {"iron_bar": 2, "oak_wood": 1}, "the can is made of two iron bars and one oak wood, once it has been taught")


# --- The hoe ---------------------------------------------------------------------------------------------------------------

func _hoe() -> void:
	await _open()
	var t := field + Vector2i(2, 1)
	await _hold(Work.HOE)
	p.input.stick_aim = Vector2.RIGHT
	await _frames(2)
	_check(f.marks[0] == [t, 1, Work.HOE], "with the hoe in hand the tile it will work is marked: %s" % [f.marks[0]])
	await _use(t, 2, 0)
	_check(p.tool_dir != Vector2.ZERO and not f.beds.has(t), "a press: the hoe is lifted, and nothing is dug before it lands")
	var from: Vector2 = p.global_position
	p.input.move = Vector2.DOWN
	await _frames(10)
	p.input.move = Vector2.ZERO
	_check(p.global_position.distance_to(from) < 2.0, "you stand still for the stroke")
	await _frames(60)
	_check(f.earth(t) and g.map.tilled.has(t) and f.beds[t]["p"] == "" and p.tool_dir == Vector2.ZERO, "one stroke, and the tile is dark earth")
	_check(f.asks(0, Work.HOE, t) == ["", "Dug already"] and f._mark_for(0)[1] == 0, "a second stroke has nothing to do there")
	# Held down along a row.
	p.input.stick_aim = Vector2.RIGHT
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	p.input.move = Vector2.RIGHT
	for k in 400:
		await _frames(1)
		if f.earth(field + Vector2i(4, 1)):
			break
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	_check(f.earth(field + Vector2i(3, 1)) and f.earth(field + Vector2i(4, 1)), "held down and walked along, it hoes a row")
	await _frames(60)
	# Where it will not go.
	var rock := _nearest(func(o): return g.map.kind(o.x, o.y) == LandMap.ROCK)
	var water := _nearest(func(o): return g.map.kind(o.x, o.y) == LandMap.WATER)
	_check(f.why_hoe(rock) != "" and (water.x < 0 or f.why_hoe(water) == "Too wet"), "not into rock, nor water")
	_check(f.why_hoe(Farm.tile_of(g.loot.chests[0]["plan"]["foot"] * Art.PIXEL - Vector2(0, 4))) != "", "nor under a chest")
	var spot: Dictionary = g.stations.spots[0]
	_check(f.why_hoe(spot["tile"]) != "", "nor under a station")
	var tree := {}
	for th in g.map.things:
		if Tools.thing_class(th) in Tools.TREES:
			tree = th
			break
	_check(f.why_hoe(Vector2i(int(tree["x"]) / 16, int(tree["y"]) / 16)) != "", "nor under a tree")
	_stand(rock + Vector2i(0, 1))
	p.input.stick_aim = Vector2.UP
	await _frames(2)
	_check(f.marks[0].size() == 3 and f.marks[0][1] == -1, "a tile it can't work is marked so: %s" % [f.marks[0]])
	# What grows wild on the tile is gathered first.
	var wild := _wild_tile()
	if wild.x >= 0:
		_stand(wild + Vector2i(0, 1))
		var had: int = g.tools.bag_of(0).room("heather")
		var before := Plants.PLANTS.keys().map(func(q): return _bag(q))
		f.hoe(0, wild)
		await _frames(90)
		_check(Plants.PLANTS.keys().map(func(q): return _bag(q)) != before and g.tools.plants_near((Vector2(wild) + Vector2(0.5, 0.5)) * T).all(func(q): return Farm.tile_of(Vector2(q["x"], q["y"]) * Art.PIXEL) != wild),
			"a wild plant on the tile comes up with the hoe, into your inventory (room %d)" % had)
	await _shut()


func _nearest(ok: Callable) -> Vector2i:
	for r in range(1, 60):
		for y in range(field.y - r, field.y + r + 1):
			for x in range(field.x - r, field.x + r + 1):
				var o := Vector2i(x, y)
				if maxi(absi(x - field.x), absi(y - field.y)) == r and g.map.inside(x, y) and ok.call(o):
					return o
	return Vector2i(-1, -1)


func _wild_tile() -> Vector2i:
	return _nearest(func(o): return f.why_hoe(o) == "" and g.map.walkable(o.x, o.y + 1) \
		and g.tools.plants_near((Vector2(o) + Vector2(0.5, 0.5)) * T).any(func(q): return Farm.tile_of(Vector2(q["x"], q["y"]) * Art.PIXEL) == o))


# --- Growing ---------------------------------------------------------------------------------------------------------------

func _grow() -> void:
	await _open()
	var a := field + Vector2i(2, 1)
	var b := field + Vector2i(1, 2)
	f.hoe(0, a)
	f.hoe(0, b)
	await _hold("harebell_seed", 3)
	await _use(a)
	_check(f.beds[a]["p"] == "harebell" and _bag("harebell_seed") == 2, "a seed goes in the earth with a press")
	var to_come: Array = [f.look.just_sown("harebell", a), f.look.just_sown("pine", a), f.look.just_sown("oak", a)]
	_check(to_come[0] == f.look.name_of(a) and to_come.all(func(n): return not Look.piece(n).is_empty()), "what is shown before a press is what then lies there: %s" % [to_come])
	_check(f.asks(0, "harebell_seed", a)[0] == "" and f.asks(0, "harebell_seed", field + Vector2i(0, 0)) == ["", "Needs dug earth"], "one seed a tile, and only in dug earth")
	await _use(field + Vector2i(1, 0), 2, 20)
	_check(_bag("harebell_seed") == 2, "(aimed at grass, no seed is lost)")
	f.sow(0, b, "harebell_seed")
	f.pour(a)
	_check(f.wetness(f.beds[a]) == 2 and f.wetness(f.beds[b]) == 0, "one is watered, the other not")
	var names := []
	for k in 4:
		names.append(f.look.name_of(a))
		_days(0.2501)
	_check(names == ["seed_wet", "sprout_%s_wet" % Art.json("farm/plants.json")["sprout"].get("harebell", "pair"), Plants.PLANTS["harebell"][2], Plants.PLANTS["harebell"][2]], "it is seen to grow: %s" % [names])
	_check(f.ripe(f.beds[a]) and not f.ripe(f.beds[b]) and absf(f.share(f.beds[b]) - 0.5) < 0.02, "a day in wet earth and it is ripe; dry it is half way")
	_check(f.wetness(f.beds[a]) == 0, "... and one watering has lasted that day")
	var was: Dictionary = g.map.tilled
	g.map.tilled = {Vector2i(-1, -1): true, Vector2i(5, -2): true}
	var under: Array = [g.map.is_picked(-3, -16), g.map.is_picked(80, -17), g.map.is_picked(3, 3), g.map.is_picked(-17, -3), g.map.is_picked(80, -16)]
	g.map.tilled = was
	_check(under == [true, true, false, false, false], "nothing wild grows on a bed whose numbers are below zero, and only there (%s)" % [under])
	_check(f.tool_target(null).is_empty(), "nobody's tool aims at no bed")
	_days(1.01)
	_check(f.ripe(f.beds[b]), "dry, it takes two days")
	_days(30.0)
	_check(f.ripe(f.beds[a]) and f.ripe(f.beds[b]), "nothing dies: a month later both still stand")
	# Picking it.
	Farm.SEED_AGAIN = 0.0
	await _hold(Work.CAN)
	_check(f.asks(0, Work.CAN, a)[0] == "pick" and f.asks(0, Work.HOE, a)[0] == "pick" and f.asks(0, "heather_seed", a)[0] == "pick", "can, hoe or a seed in hand: a ripe one is picked")
	await _use(a, 2, 90)
	_check(_bag("harebell") == 2 and _bag("harebell_seed") == 2, "two harebells and a seed: %d, %d" % [_bag("harebell"), _bag("harebell_seed")])
	_check(f.earth(a) and f.beds[a]["p"] == "" and f.grown["harebell"] == 1, "it is gone, and the earth is bare")
	_days(20.0)
	await _frames(40)
	_check(f.beds[a]["p"] == "", "... for good")
	# With a tool, as a wild one.
	p.input.slot_pick = Tools.FIRST_TOOL + 1
	await _frames(1)
	p.input.slot_pick = -1
	_stand(b + Vector2i(1, 0))
	await _use(b, 30, 90)
	_check(f.beds[b]["p"] == "" and _bag("harebell") == 4, "an axe picks it too, as a wild one")
	Farm.SEED_AGAIN = 1.0
	f.sow(0, a, "harebell_seed")
	f.beds[a]["g"] = 1e6
	var had := _bag("harebell_seed")
	f.harvest(0, a)
	_check(_bag("harebell_seed") == had + 2, "sometimes a second seed")
	Farm.SEED_AGAIN = 0.25
	# Watered half way through.
	f.sow(0, a, "harebell_seed")
	_days(0.5)
	f.pour(a)
	_check(absf(f.share(f.beds[a]) - 0.25) < 0.01, "half a day dry is a quarter grown, and watering it now takes nothing away")
	_days(0.75)
	_check(f.ripe(f.beds[a]), "... and three quarters of a day wet does the rest")
	await _shut()


# --- The can ---------------------------------------------------------------------------------------------------------------

func _can() -> void:
	await _open()
	for k in W * H:
		f.hoe(0, field + Vector2i(k % W, k / W))
	await _hold(Work.CAN)
	var a := field + Vector2i(2, 1)
	_check(f.asks(0, Work.CAN, a) == ["dry", "The can is empty"], "a new can is empty")
	await _use(a)
	_check(f.wetness(f.beds[a]) == 0 and g.tools.hands[0].water == 0, "tipped over dry earth, nothing comes out")
	# A well beside the field.
	var well := field + Vector2i(-3, 0)
	g.homes.things[Build.key(well)] = {"id": "well", "face": 0} if not g.homes.things.has(Build.key(well)) else g.homes.things[Build.key(well)]
	_stand(well + Vector2i(2, 1))
	await _frames(2)
	_check(f.asks(0, Work.CAN, field + Vector2i(20, 20))[0] == "fill" or f.water_near(0) != Vector2.INF, "beside a well it can be filled")
	var at: Vector2 = p.global_position
	p.input.stick_aim = Vector2.LEFT
	await _use(Farm.tile_of(at) + Vector2i(-1, 0))
	_check(g.tools.hands[0].water == int(Farm.HOLDS), "... and is, with a press: %d" % g.tools.hands[0].water)
	g.homes.things.erase(Build.key(well))
	_stand(field + Vector2i(1, 1))
	await _use(a, 2, 70)
	_check(f.wetness(f.beds[a]) == 2 and g.tools.hands[0].water == 9, "it waters a tile, and holds nine more")
	_check(f.asks(0, Work.CAN, a)[0] == "", "wet earth wants no more")
	# Along a row, held.
	p.input.attack_pressed = true
	p.input.attack_held = true
	p.input.stick_aim = Vector2.RIGHT
	await _frames(1)
	p.input.attack_pressed = false
	for k in 3:
		_stand(field + Vector2i(1 + k, 1))
		await _frames(60)
	p.input.attack_held = false
	await _frames(40)
	_check(range(2, 5).all(func(x): return f.wetness(f.beds[field + Vector2i(x, 1)]) == 2), "held down, it waters each tile you come to")
	g.tools.hands[0].water = 0
	_days(0.8)
	_check(f.wetness(f.beds[a]) == 1, "the earth pales as the day goes")
	_days(0.3)
	_check(f.wetness(f.beds[a]) == 0, "... and is dry the next")
	await _shut()


# --- Seeds from wild plants --------------------------------------------------------------------------------------------------

func _wild() -> void:
	await _open()
	Farm.WILD_SEED = 1.0
	var t := _wild_tile()
	_check(t.x >= 0, "there is a wild plant near by")
	f.wild(0, "heather", p.global_position)
	_check(_bag("heather_seed") == 0 and not f.begun, "no seeds before anybody here has had a hoe")
	g.tools.bag_of(0).add(Work.HOE, 1)
	await _frames(Farm.EVERY + 2)
	_check(f.begun and f.data()["begun"], "from then on they drop, and the world keeps that")
	g.tools.bag_of(0).take(Work.HOE, 1)
	_stand(t + Vector2i(0, 1))
	p.input.slot_pick = Tools.FIRST_TOOL + 1
	await _frames(1)
	p.input.slot_pick = -1
	await _use(t, 40, 90)
	var got: Array = Plants.PLANTS.keys().filter(func(q): return _bag(q) > 0)
	_check(got.size() >= 1 and got.all(func(q): return _bag(Plants.seed_of(q)) > 0), "gathered by hand, it drops its own seed: %s" % [got])
	Farm.WILD_SEED = 0.0
	var seeds := func(): return Plants.SEEDS.reduce(func(n, id): return n + _bag(id), 0)
	var n: int = seeds.call()
	f.wild(0, "heather", p.global_position)
	_check(seeds.call() == n, "... or it doesn't")
	Farm.WILD_SEED = 0.25
	var hits := 0
	for k in 400:
		n = seeds.call()
		f.wild(0, "heather", p.global_position)
		hits += int(seeds.call() > n)
		if _bag("heather_seed") > 40:
			g.tools.bag_of(0).take("heather_seed", 40)
	_check(hits > 60 and hits < 145, "one time in four: %d of 400" % hits)
	# Seeds on the bar: one slot for all of them.
	await _frames(30)
	_check(g.tools.hands[0].items.all(func(id): return not Plants.is_seed(str(id))), "seeds don't push onto the bar of somebody without a hoe")
	for id in ["heather_seed", "yarrow_seed", "sloe_seed"]:
		g.tools.bag_of(0).add(id, 2)
	await _hold("heather_seed", 0)
	var slot: int = g.tools.hands[0].slot
	p.input.ability_pressed[0] = true
	await _frames(1)
	p.input.ability_pressed[0] = false
	await _frames(1)
	_check(g.tools.slot_of(0, slot) == "yarrow_seed" or Plants.is_seed(g.tools.slot_of(0, slot)) and g.tools.slot_of(0, slot) != "heather_seed", "the ability button turns to the next seed: %s" % g.tools.slot_of(0, slot))
	await _shut()


# --- Trees -------------------------------------------------------------------------------------------------------------------

func _trees() -> void:
	await _open()
	for k in W * H:
		f.hoe(0, field + Vector2i(k % W, k / W))
	for id in Plants.SEEDS.slice(-3):
		g.tools.bag_of(0).add(id, 3)
	for tree in Plants.TREES:
		var t := field + Vector2i(2, 1)
		_stand(field + Vector2i(1, 3))
		_check(f.sow(0, t, Plants.seed_of(tree)), "%s: a sapling goes in" % tree)
		_check(f.why_sow(t + Vector2i(1, 1), Plants.seed_of(tree)) == "Too near a tree" and f.why_sow(t + Vector2i(2, 0), Plants.seed_of(tree)) == "" and f.why_sow(t + Vector2i(1, 0), "heather_seed") == "",
			"... no second tree in the eight tiles round it; a flower may stand there")
		for k in 3:
			f.pour(t)
			_days(1.0)
		await _frames(int(Farm.EVERY) + 2)
		_check(f.beds[t]["up"] == 1 and f.solid.has(t) and not f.earth(t) and not g.map.tilled.has(t), "... three days watered: a tree, and grass at its foot")
		# Somebody walks into it.
		_stand(t + Vector2i(-1, 0))
		p.global_position.y = Farm.foot(t).y - 4.0
		p.input.move = Vector2.RIGHT
		await _frames(40)
		p.input.move = Vector2.ZERO
		_check(p.global_position.x < Farm.foot(t).x, "... its trunk stops you")
		var wood: String = Plants.TREES[tree][5]
		var had := _bag(wood)
		await _chop(t, 1)
		_check(f.beds[t]["up"] == 2 and _bag(wood) > had, "... an axe fells it: %d %s and its stump" % [_bag(wood) - had, wood])
		_check(f.look.name_of(t).trim_suffix("_snow") in Plants.TREES[tree][2], "... the stump that is its own: %s" % f.look.name_of(t))
		g.map.age += g.tools.tree_wait() + 1.0
		_stand(field + Vector2i(1, 3))
		await _frames(int(Farm.EVERY) + 2)
		_check(f.beds[t]["up"] == 1, "... left, the stump grows a tree again")
		await _chop(t, 1)
		await _chop(t, 2)
		_check(not f.beds.has(t) and not f.solid.has(t), "... and dug out too, it is grass for good")
		f.hoe(0, t)
	await _shut()


## Swings the axe at the tree or stump on tile t until it is no longer that.
func _chop(t: Vector2i, up: int) -> void:
	g.tools.hands[0].belt["axe"] = "bronze"
	p.global_position = Farm.foot(t) + Vector2(-34, -2)
	p.velocity = Vector2.ZERO
	p.input.slot_pick = Tools.FIRST_TOOL + 1
	await _frames(1)
	p.input.slot_pick = -1
	await _frames(20)
	p.input.stick_aim = Vector2.RIGHT
	for n in 12:
		p.input.attack_pressed = true
		p.input.attack_held = true
		await _frames(1)
		p.input.attack_pressed = false
		for k in 120:
			await _frames(1)
			if not f.beds.has(t) or int(f.beds[t]["up"]) != up:
				break
		p.input.attack_held = false
		await _frames(30)
		if not f.beds.has(t) or int(f.beds[t]["up"]) != up:
			break
	await _frames(120)


# --- Building beside it, and taking it up again -------------------------------------------------------------------------------

func _build() -> void:
	await _open()
	var a := field + Vector2i(2, 1)
	var b := field + Vector2i(3, 1)
	f.hoe(0, a)
	f.hoe(0, b)
	g.tools.bag_of(0).add("yarrow_seed", 1)
	f.sow(0, a, "yarrow_seed")
	_check(g.homes.why_not("wall_wood", a, Vector2i(p.global_position / T)) != "", "nothing is built on a plant: %s" % g.homes.why_not("wall_wood", a, Vector2i(p.global_position / T)))
	_check(g.homes.why_not("wall_wood", b, Vector2i(p.global_position / T)) == "", "on bare earth it may be: '%s'" % g.homes.why_not("wall_wood", b, Vector2i(p.global_position / T)))
	g.tools.bag_of(0).add("wall_wood", 1)
	_check(g.homes.put("wall_wood", b, Vector2i(p.global_position / T), 0, 0) == "", "(a wall goes up)")
	await _frames(3)
	_check(not f.beds.has(b), "... and the earth under it is gone")
	g.homes.take_down({"what": "wall", "k": Build.key(b), "tile": b}, 0)
	await _frames(3)
	_check(f.why_hoe(b) == "", "... taken down, it is grass a hoe goes into again: '%s'" % f.why_hoe(b))
	# The Builder's Tool.
	_stand(field + Vector2i(1, 1))
	p.input.slot_pick = Tools.FIRST_TOOL + 2
	await _frames(1)
	p.input.slot_pick = -1
	p.input.stick_aim = Vector2.RIGHT
	f.aim_at[0] = a
	await _frames(12)
	_check(f.marks[0] == [a, 1, "mallet"], "the Builder's Tool marks the bed: %s" % [f.marks[0]])
	await _use(a, 24, 60)
	_check(f.beds.has(a) and f.beds[a]["p"] == "" and _bag("yarrow_seed") == 1, "a blow of it: the seed comes back")
	await _use(a, 24, 60)
	_check(not f.beds.has(a) and not g.map.tilled.has(a), "another: grass again")
	f.aim_at.clear()
	await _shut()


# --- Saved -------------------------------------------------------------------------------------------------------------------

func _saved() -> void:
	await _open()
	for k in W * H:
		f.hoe(0, field + Vector2i(k % W, k / W))
	for id in ["heather_seed", "foxglove_seed", "oak_sapling"]:
		g.tools.bag_of(0).add(id, 2)
	f.sow(0, field, "heather_seed")
	f.sow(0, field + Vector2i(1, 0), "foxglove_seed")
	f.sow(0, field + Vector2i(4, 1), "oak_sapling")
	f.pour(field)
	f.grown["foxglove"] = 3
	_days(0.3)
	g.tools.hands[0].water = 7
	g.tools.bag_of(0).add(Work.CAN, 1)
	var was: Dictionary = f.data()
	var hand: Dictionary = g.tools.hand_data(0)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	_check(kept.has("farm") and kept["farm"]["beds"].size() == W * H, "the world's save has the farm in it")
	await _shut()
	await _open(kept)
	_check(JSON.stringify(JSON.parse_string(JSON.stringify(f.data()))) == JSON.stringify(JSON.parse_string(JSON.stringify(was))), "opened again, every bed is as it was")
	_check(f.look.shown.size() == W * H and f.look.shown[field]["name"] != "", "... and seen")
	g.tools.set_hand_data(0, JSON.parse_string(JSON.stringify(hand)))
	_check(g.tools.hands[0].water == 7, "the water in the can is kept with the character")
	# What does not fit.
	var rock := _nearest(func(o): return g.map.kind(o.x, o.y) == LandMap.ROCK)
	var bad: Dictionary = JSON.parse_string(JSON.stringify(was))
	bad["beds"].append_array([[rock.x, rock.y, "sloe", 0, 0, 0, 0, 0], ["x"], 7, [1, 2, "nothing", 0, 0, 0, 0, 0], [field.x, field.y, "yarrow", 0, 0, 0, 0, 0]])
	bad["grown"]["nonsense"] = 4
	await _shut()
	kept["farm"] = bad
	await _open(kept)
	_check(f.beds.size() == W * H and not f.grown.has("nonsense") and f.beds[field]["p"] == "heather", "what a save should not hold is left out")
	_check(_bag("sloe_seed") == 1, "a bed the land no longer has room for gives its seed back: %d, %s, %s" % [_bag("sloe_seed"), rock, g.homes.back])
	await _shut()
	kept.erase("farm")
	await _open(kept)
	_check(f.beds.is_empty() and f.grown.is_empty(), "a world saved before there were farms has none")
	await _shut()


# --- In Hollowoak Forest -------------------------------------------------------------------------------------------------------

func _forest() -> void:
	g = Forest.new()
	g.inputs = [PlayerInput.make("script")]
	g.number = 1
	root.add_child(g)
	await _frames(20)
	f = g.farm
	p = g.players[0]
	field = Vector2i(-1, -1)
	field = _find_field()
	_check(field.x >= 0, "the forest has room for a bed too: %s" % field)
	_stand(field + Vector2i(1, 1))
	await _hold(Work.HOE)
	await _use(field + Vector2i(2, 1))
	_check(f.earth(field + Vector2i(2, 1)), "the hoe goes in there")
	g.tools.bag_of(0).add("foxglove_seed", 1)
	_check(f.sow(0, field + Vector2i(2, 1), "foxglove_seed"), "a foxglove seed goes in")
	_days(2.0)
	await _use(field + Vector2i(2, 1), 2, 90)
	_check(_bag("foxglove") == 2 and f.grown["foxglove"] == 1, "two days later two foxgloves")
	await _shut()
