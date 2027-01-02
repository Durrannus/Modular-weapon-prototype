extends "res://tests/online_highlands.gd"
## Two copies of the game in the same Highlands world, both at work on one wee farm (31 December 2026; farm.gd): they hoe, sow
## and water side by side, reach for the same ripe plant at the same moment, pick each other's, fell a grown tree, take its stump
## out, turn earth back to grass, and turn to the next kind of seed; they sow heather where something else was picked, brew with
## what comes up, and drink it. What each asks the tile is what both games must do. Run as the others are:
##   TEST=online_farm OUT=/tmp/online_farm tests/online_highlands.sh /path/to/godot minutes=4
## Player two alone buys Pip's seed bag first, sows out of it all the while, and at the end drops a stack out of it for player one.
## With "forest seed=7" the farm lies in Hollowoak Forest where it is part of the world, over the line where the numbers go below zero.

const Spots := preload("res://tests/forest_spots.gd")
const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const ForestLife := preload("res://scripts/forest/forest_life.gd")
const SeedBag := preload("res://scripts/highlands/seed_bag.gd")
const W := 6
const H := 3
const SEEDS := ["harebell_seed", "heather_seed", "harebell_seed", "yarrow_seed", "harebell_seed", "foxglove_seed"]

var field := LandMap.NOWHERE
var forest := false
var met := {}                  # how many are at a meeting: its number -> {player: true}
var _meeting := 0


func _initialize() -> void:
	forest = "forest" in OS.get_cmdline_user_args()
	if forest:
		Biomes.ON = true
		ForestLife.FOES = 0
	super()


func _ordered(i: int, cmd: Array) -> bool:
	match str(cmd[0]):
		"test_field":
			field = Vector2i(cmd[1], cmd[2])
		"test_meet":
			met.get_or_add(int(cmd[1]), {})[i] = true
		"test_days":
			g.map.age += float(cmd[1]) * g.farm.day()
		"test_pip_sells":
			SeedBag.FREE = 1               # (without the herbalist's favour: tests/highlands_seed_bag.gd has that)
			g.folk.pip = 3
			g.folk.kept_open = true
			g.loot.purses[i].coins += int(SeedBag.PRICE)
		"test_water":
			g.tools.hands[i].water = int(g.farm.HOLDS)
		_:
			return super(i, cmd)
	return true


## Player two has the seeds in slots, then buys the bag: they go in. Player one never has one.
func _seed_bag() -> void:
	if me == 0:
		return
	Net.command(["test_pip_sells"])
	await _rest(10)
	Net.act(g.folk, "buy", me, [SeedBag.ID])
	await _rest(20)
	var bag = g.tools.bag_of(me)
	_count("bought the bag" if bag.seed_bag and bag.seeds_held() == 7 and not bag.slots.any(func(s): return Plants.is_seed(s[0])) else "NOT bought the bag")


## At the end: player two drops a kind out of the open bag, by its screen, and player one picks it up into a slot.
func _hand_over() -> void:
	if me == 1:
		Net.command(["test_give", "sloe_seed", 12])
	await _rest(10)
	var at: Vector2 = g.players[1].global_position
	if me == 0:
		await _go(at + Vector2(20, 20))
	await _meet()
	if me == 1:
		fiddling = true                  # (nothing shuts it meanwhile)
		g.packs.open(me)
		await _rest(12)
		g.packs.move(me, Vector2i(0, -1))
		g.packs.press(me)
		await _rest(4)
		var k: int = g.tools.bag_of(me).seeds_listed().find("sloe_seed")
		for n in k:
			g.packs.move(me, Vector2i(1, 0))
		g.packs.press(me)
		await _rest(20)
		_count("in the hand out of the bag" if g.tools.slot_of(me, g.tools.hands[me].slot) == "sloe_seed" else "NOT in the hand out of the bag")
		g.packs.drop(me)
		await _rest(30)
		g.packs.close(me)
		fiddling = false
		_count("dropped out of the bag" if g.tools.bag_of(me).count("sloe_seed") == 0 else "NOT dropped out of the bag")
	await _meet()
	for n in 400 if me == 0 else 0:
		if over or g.tools.bag_of(0).count("sloe_seed") > 0:
			break
		if n % 40 == 0:
			for d in g.loot.drops.lying:
				if d["item"] == "sloe_seed":
					await _go(d["at"])
		session.local.interact_pressed = n % 20 == 10
		await _step()
	await _rest(30)
	await _meet()
	_count("handed over" if g.tools.bag_of(0).slots.has(["sloe_seed", 12]) and g.tools.bag_of(1).seed_bag and not g.tools.bag_of(0).seed_bag else "NOT handed over")


## Nobody goes on before both are here.
func _meet() -> void:
	_meeting += 1
	Net.command(["test_meet", _meeting])
	while not over and (met.get(_meeting, {}) as Dictionary).size() < 2:
		await _step()
	await _rest(4)


func _find_field() -> Vector2i:
	var fits := func(x: int, y: int) -> bool: return (not forest or Spots.owns(g.biomes.all[0], Vector2i(x, y))) and range(W * H).all(func(k): return g.farm.why_hoe(Vector2i(x + k % W, y + k / W)) == "")
	if forest:
		var box: Rect2i = g.biomes.all[0]["box"]
		for y in range(box.position.y, box.end.y):
			for x in range(1 - W, 0):
				if fits.call(x, y):
					return Vector2i(x, y)
		return LandMap.NOWHERE
	var c := Nav.tile_of(_me().global_position)
	for r in range(6, 60):
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) == r and fits.call(x, y):
					return Vector2i(x, y)
	return LandMap.NOWHERE


## Both go there, and it is laid.
func _to_the_forest() -> void:
	var b: Dictionary = g.biomes.all[0]
	var near := Spots.by_way(b, 100.0)
	if me == 1:
		Net.command(["test_go", near.x * TILE, near.y * TILE])
	while not over and b["state"] != "here":
		await _step()
	await _meet()


## This player's six tiles, either side of the column it walks in; the other's with `of`.
func _plots(of := me) -> Array:
	var out: Array = []
	for y in H:
		for x in [0, 2]:
			out.append(field + Vector2i(of * 3 + x, y))
	return out


## Beside tile t, in the empty column by it.
func _beside(t: Vector2i) -> void:
	var to := Vector2i(field.x + ((t.x - field.x) / 3) * 3 + 1, t.y)
	if Nav.tile_of(_me().global_position) != to:
		await _go(Nav.middle_of(to))
		await _rest(6)


func _hold(id: String) -> bool:
	for k in 60:
		var held: String = g.tools.slot_of(me, g.tools.hands[me].slot)
		if held == id:
			return true
		await _step()
		if _busy():
			continue
		if Plants.is_seed(id) and Plants.is_seed(held):
			session.local.ability_pressed[0] = true          # (the next kind of seed)
		elif me == 0:
			var at: int = g.tools.hands[me].items.find(id) if not Plants.is_seed(id) else g.tools.hands[me].items.find_custom(Plants.is_seed)
			if at < 0:
				return false
			session.local.slot_pick = g.tools.FIRST_ITEM + at
		else:
			session.local.tool_next_pressed = true
		# (One press, and then until it is seen: on a slow line a second one would go past.)
		for n in 40:
			await _step()
			if g.tools.slot_of(me, g.tools.hands[me].slot) != held:
				break
		await _rest(2)
	return false


## Works each of these tiles with `id` until it is as `finished` says.
func _each(tiles: Array, id: String, name: String, finished: Callable) -> void:
	for t: Vector2i in tiles:
		if over or id != "" and not await _hold(id):
			_count("NOT " + name + ": not in the hand")
			print("[%s] wanted %s, has %d; the bar %s, slot %d; its beds %s" % [role, id, g.tools.bag_of(me).count(id), str(g.tools.hands[me].items), g.tools.hands[me].slot,
				str(_plots().map(func(b): return g.farm.beds.get(b, {}).get("p", "none")))])
			return
		await _beside(t)
		_count(name if await _work(Nav.middle_of(t), finished.bind(t), 240) else "NOT " + name)
		await _rest(10)


func _heather() -> int:
	return g.tools.bag_of(0).count("heather") + g.tools.bag_of(1).count("heather")


## (The right stick is only leant over: pushed all the way it points the Builder's Tool three tiles out.)
func _aim(at: Vector2) -> void:
	super(at)
	session.local.stick_aim *= 0.65


func _wet(t: Vector2i) -> bool:
	return g.farm.wetness(g.farm.beds[t]) == 2


func _grown(t: Vector2i) -> bool:
	return g.farm.beds.has(t) and g.farm.beds[t]["p"] != ""


func _life() -> void:
	await _rest(60)
	if forest:
		await _to_the_forest()
	if me == 0:
		var at := _find_field()
		Net.command(["test_field", at.x, at.y])
	while not over and field == LandMap.NOWHERE:
		await _step()
	if forest:
		var its = g.map.own_map(field.x, field.y)
		_count("a field over the line" if its != null and its == g.map.own_map(field.x + W - 1, field.y) and field.x < 0 and field.x + W > 0 else "NOT a field over the line")
		var to := Nav.middle_of(field + Vector2i(1 + me * 3, 1))
		Net.command(["test_go", to.x, to.y])
		await _rest(20)
	for it in [["iron_hoe", 1], ["watering_can", 1], ["harebell_seed", 3], ["heather_seed", 1], ["yarrow_seed", 1], ["foxglove_seed", 1], ["pine_sapling", 1]]:
		Net.command(["test_give"] + it)
		await _rest(2)
	Net.command(["test_water"])
	await _meet()
	await _seed_bag()
	await _meet()
	await _each(_plots(), "iron_hoe", "hoed", func(t): return g.farm.earth(t))
	await _meet()
	for k in SEEDS.size():
		await _each([_plots()[k]], SEEDS[k], "sown", _grown)
	await _each(_plots(), "watering_can", "watered", _wet)
	await _meet()
	if me == 0:
		Net.command(["test_days", 1.05])
	await _rest(30)
	# One ripe heather, and two who reach for it at once.
	var first: Vector2i = _plots(0)[1]
	await _beside(first) if me == 0 else await _go(Nav.middle_of(first + Vector2i(1, 0)))
	var had := _heather()
	await _meet()
	await _work(Nav.middle_of(first), func(): return not _grown(first), 240)
	await _rest(60)
	_count("one harvest for one plant" if _heather() == had + int(g.farm.GIVES) and int(g.farm.grown.get("heather", 0)) == 1 else "NOT one harvest for one plant")
	await _meet()
	await _each(_plots(1 - me).filter(_grown), "", "picked the other's", func(t): return not _grown(t))
	await _meet()
	await _mixing()
	await _meet()
	await _trees()
	await _meet()
	await _hand_over()
	await _meet()
	await _rest(120)
	over = true
	var bad: Array = done.keys().filter(func(k): return str(k).begins_with("NOT"))
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(done))
	print("[%s] the farm: %s" % [role, str(g.farm.data())])
	_report(bad.is_empty() and done.get("hoed", 0) == 6 and done.get("sown", 0) == 6 and done.has("felled") and done.has("handed over"))


## Heather each in two beds that remember what was picked there; it comes up touched, and is brewed and drunk (traces.gd).
func _mixing() -> void:
	var mine: Array = []
	var by: Array = []
	for t in _plots():
		var left: String = g.farm.remembers(g.farm.beds[t])
		if left != "" and not left in by and mine.size() < 2:
			mine.append(t)
			by.append(left)
	for it in [["heather_seed", 2], ["water_bottle", 1], ["moor_moss", 2]]:
		Net.command(["test_give"] + it)
		await _rest(2)
	await _each(mine, "heather_seed", "sown to be touched", _grown)
	await _meet()
	if me == 0:
		Net.command(["test_days", 2.1])
	await _rest(30)
	await _each(mine, "", "picked touched heather", func(t): return not _grown(t))
	await _rest(60)
	var bag = g.tools.bag_of(me)
	_count("two kinds of it" if by.size() == 2 and by.all(func(q): return bag.count("heather=" + q) >= 2) else "NOT two kinds of it")
	var st = g.stations
	st.open(me, "brew")
	await _step()
	var sc = st.screen
	sc.row = sc.keys().find("mending")
	sc.shelf.mix = by.map(func(q): return "heather=" + q)
	var whole: String = sc.shelf.whole("mending")
	sc.confirm()
	await _rest(20)
	sc.close()
	_count("brewed" if bag.count(whole) == 1 and "=" in whole else "NOT brewed")
	if await _hold(whole):
		for k in 90:
			if g.brews.time_left(me, "mending") > 0.0:
				break
			session.local.attack_held = k % 12 < 6
			session.local.attack_pressed = k % 12 == 0
			await _step()
	_count("drunk" if g.brews.time_left(me, "mending") > 0.0 and g.brews.mixed[me]["mending"].size() == 2 else "NOT drunk")
	await _meet()
	print("[%s] in them: %s" % [role, str(g.brews.mixed)])


## A pine each, watered until it is grown; each fells the other's and takes its stump out; then the earth goes back to grass.
func _trees() -> void:
	var mine: Vector2i = _plots()[0]
	await _each([mine], "pine_sapling", "planted", _grown)
	await _beside(mine)
	for k in 4:
		Net.command(["test_water"])
		await _each([mine], "watering_can", "watered", _wet)
		await _meet()
		if me == 0:
			Net.command(["test_days", 0.95])
		await _rest(20)
	var theirs: Vector2i = _plots(1 - me)[0]
	await _go(Nav.middle_of(theirs + Vector2i(1, 0)))
	await _rest(90)
	await _tool("axe")
	_count("felled" if await _work(g.farm.foot(theirs) - Vector2(0, 4), func(): return int(g.farm.beds.get(theirs, {"up": 1})["up"]) != 1, 1500) else "NOT felled")
	await _rest(90)
	_count("its stump out" if await _work(g.farm.foot(theirs) - Vector2(0, 4), func(): return not g.farm.beds.has(theirs), 1500) else "NOT its stump out")
	await _tool("mallet")
	for t: Vector2i in _plots().slice(1, 3):
		await _beside(t)
		_count("turned back" if await _work(Nav.middle_of(t), func(): return not g.farm.beds.has(t), 600) else "NOT turned back")
