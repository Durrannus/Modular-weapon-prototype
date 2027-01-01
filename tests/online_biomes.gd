extends "res://tests/online_highlands.gd"
## Another biome laid while two play (scripts/highlands/biomes.gd): one goes near it and the other stays at home, one computer is
## much slower at laying it than the other, and it must be put in on the same tick on both; meanwhile one falls and is carried
## off. Then both walk in it, dig, fell, gather, open and take what is there, and fight what lives there, each on their own and together. tests/online_biomes.sh plays that, and again from the worlds as they were saved in the
## middle and at the end: a friend who joins then has the same land.
##   mid=/file.json end=/file.json    (host) where to put the world as it stood half way in, and at the end
##   dawdle=12                        seconds this computer takes longer to lay it
##   there                            the world's players have been in it: it must be there from the start

const Spots := preload("res://tests/forest_spots.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const Finds := preload("res://scripts/forest/forest_finds.gd")
const ForestJob := preload("res://scripts/forest/forest_job.gd")

var files := {}
var there := false
var came_at := -1
var in_at := -1


func _initialize() -> void:
	Biomes.ON = true
	Finds.ROOT_AXE = 1.0              # (the axe they have goes through the goblin's roots)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		match kv[0]:
			"mid", "end": files[kv[0]] = kv[1]
			"dawdle": ForestJob.SLOW = float(kv[1])
			"there": there = true
	super()


func _write(what: String) -> void:
	if role == "host" and files.has(what):
		var d: Dictionary = g._world_now().duplicate()
		d["unsaved"] = false                             # (as in a written save)
		var f := FileAccess.open(files[what], FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()


func _said_ready() -> Array:
	return g.biomes.all[0]["ready"].keys()


func _life() -> void:
	var b: Dictionary = g.biomes.all[0]
	var box: Rect2i = b["box"]
	g.biomes.came.connect(func(_id): came_at = session.tick)
	for p in g.players:
		p.unhurt = true
	await _rest(60)
	if there != (b["state"] == "here"):
		print("FAIL: as the world opens the forest is \"%s\"" % b["state"])
	var one_first := 0
	if not there:
		if me == 1:
			Net.command(["test_go", Spots.by_way(b, 100.0).x * TILE, Spots.by_way(b, 100.0).y * TILE])
		while not over and b["state"] == "far":
			await _step()
		if me == 1:
			await _rest(30)
			Net.command(["test_fall"])                     # (whoever came near falls, and gets up at home)
		while not over and b["state"] == "laying":
			await _step()
			one_first += 1 if _said_ready().size() == 1 else 0
		in_at = session.tick
		while not over and int(b["row"]) < 100 and b["state"] == "in":
			await _step()
		_write("mid")
		if me == 0:
			var far: Vector2 = Vector2(g.map.region.position + Vector2i(60, 60) if box.position.y > LandMap.MID else g.map.region.end - Vector2i(60, 60)) * TILE
			Net.command(["test_go", far.x, far.y])         # (and the other is carried off while the rows go in)
		while not over and b["state"] != "here":
			await _step()
		print("[%s] one was ready %d ticks before the other; put in from tick %d, there at tick %d" % [role, one_first, in_at, came_at])
	# (Now, before either has dug: one is often at work already while the other still walks.)
	print("[%s] the forest's ground as laid: %d" % [role, _ground(box)])
	# In it, each at a place of their own, then together.
	var its = b["own"]
	for turn in 4:
		if over:
			break
		var at: Vector2 = its.places[(turn * 2 + (me if turn < 3 else 0)) % its.places.size()]["door"] if its.places[0]["door"] is Vector2 else Vector2(its.places[0]["door"])
		Net.command(["test_go", at.x * TILE, at.y * TILE])
		await _rest(20)
		for k in 6:
			await _walk_to(_me().global_position + Vector2.from_angle(rng.randf() * TAU) * 160.0, 20.0, 90)
	_count("walked in the forest")
	await _rest(120)
	if not b["been"] or b["view"] == null or b["view"].chunks.is_empty():
		print("FAIL: they were in it, and it is not known or not to be seen")
	await _deeds(its)
	await _rest(120)
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	over = true
	_write("end")                                         # (once the other is done as well: the ground is not left before)
	print("[%s] the forest's ground as left: %d" % [role, _ground(box)])
	_report(b["state"] == "here" and b["been"])


## Each player's own work there (scripts/forest/forest_life.gd): every bit of it has to come out alike on both computers.
func _deeds(its) -> void:
	await _build_on_moor(its)
	var ore: String = ["iron_ore", "coal"][me]
	var t := _ore_face(its, ore)
	if t != LandMap.NOWHERE:
		await _go(Nav.middle_of(t + Vector2i(0, 2)))
		if await _walk_to(Nav.middle_of(t + Vector2i(0, 1)), 6.0) and await _tool("pickaxe") and await _work(Nav.middle_of(t), func(): return not its.is_rock(t.x, t.y)):
			_count("dug " + ore)
	var trees: Array = its.things.filter(func(q): return str(q["n"]).begins_with("wood_oak") and range(1, 4).all(func(v): return g.foes.nav.is_free(LandMap.tile_at(q["x"], q["y"]) + Vector2i(0, v))))
	var tree: Dictionary = trees[me * 3]
	var foot := Vector2(tree["x"], tree["y"]) * 2.0
	await _go(foot + Vector2(0, 3 * TILE))
	if await _walk_to(foot + Vector2(0, TILE), 8.0) and await _tool("axe") and await _work(foot - Vector2(0, 8), func(): return not its.things.has(tree)):
		_count("oaks felled")
	for f in [its.little[me], its.little[4 + me]]:
		await _go(f["stands"]["at"] * TILE + Vector2(0, TILE))
		await _press(func(): return f.has("taken"))
		_count("small things taken" if f.has("taken") else "small things NOT taken")
	var c: Dictionary = g.loot.chests.filter(func(q): return its.region.has_point(q["plan"]["tile"]) and int(q["state"]) == 0)[me * 2]
	await _go(Nav.middle_of(c["plan"]["tile"] + Vector2i(0, 2)))
	await _chest()
	var honey: Dictionary = its.small.filter(func(q): return q["kind"] == "honey" and not q["stands"].is_empty())[me]
	await _go(honey["stands"]["at"] * TILE + Vector2(0, TILE))
	await _press(func(): return honey.has("back"))
	_count("honey taken" if honey.has("back") else "honey NOT taken")
	if me == 0:
		await _favour()
	else:
		await _chop_out()
		await _cut_loose()
	await _go(_me().spawn_point)                          # (nothing of the forest about while they come together)
	for weapon in ["sword", "bow"]:
		await _fight(["forest"], weapon, true)


## The moor at its edge is built on as the Highlands are: each its own house, one at each end.
func _build_on_moor(its) -> void:
	var box: Rect2i = its.region
	var rows := range(box.position.y, box.end.y)
	if me == 1:
		rows.reverse()
	for y in rows:
		for x in range(box.position.x, box.end.x):
			if range(24).all(func(n): return its.owns(x + n % 6, y + n / 6) and g.homes.why_not("wall_wood", Vector2i(x + n % 6, y + n / 6)) == ""):
				await _build(Vector2i(x, y))
				return
	_count("no moor to build on")


## One does the herbalist's favour and buys of her ...
func _favour() -> void:
	var her = g.biomes.herbalist()
	Net.command(["test_give", "coins", 40])
	for turn: Array in [["stands", "asked"], ["lies", ""], ["stands", "done"]]:
		await _go(her.plan[turn[0]] * TILE + Vector2(0, 1.4 * TILE))
		await _press(func(): return her.holds(me) if turn[1] == "" else her.kept.has(turn[1]) and not g.ui.busy())
	_count("satchel brought back" if her.kept.has("done") else "satchel NOT brought back")
	await _rest(20)
	her.shop.close()
	Net.act(her, "buy", me, ["poison_cure"])
	await _rest(20)
	_count("cure bought" if g.tools.bag_of(me).count("poison_cure") > 0 else "cure NOT bought")


## ... while the other cuts the woodcutter out, and the grabbers come to the noise.
func _chop_out() -> void:
	var his = g.biomes.all[0]["life"].woodcutter
	for turn in 4:
		if over or his.kept.has("free"):
			break
		await _go((his.hut["at"] + Vector2(-0.15, 1.1)) * TILE)
		if await _tool("axe"):
			await _work((his.hut["at"] + Vector2(-0.15, -0.3)) * TILE, func(): return his.kept.has("free"))
	_count("woodcutter cut out" if his.kept.has("free") else "woodcutter NOT cut out")


## ... and the goblin in the roots, whom the other sees walk off.
func _cut_loose() -> void:
	var his = g.biomes.all[0]["life"].stuck
	var at: Vector2 = his.roots["stands"]["at"]
	for turn in 4:
		if over or his.roots["cut"]:
			break
		await _go((at + Vector2(0, 0.7)) * TILE)
		if await _tool("axe"):
			await _work((at - Vector2(0, 0.6)) * TILE, func(): return his.roots["cut"])
	await _rest(200)
	_count("goblin cut loose" if his.roots["cut"] and g.split.found.has("hollowoak") else "goblin NOT cut loose")


## A tile of this ore that can be stood in front of.
func _ore_face(its, item: String) -> Vector2i:
	for y in range(its.region.position.y + 30, its.region.end.y - 30):
		for x in range(its.region.position.x + 6, its.region.end.x - 6):
			if its.is_rock(x, y) and not its.fixed(x, y) and its.ore_at(x, y) == item and range(1, 4).all(func(v): return g.foes.nav.is_free(Vector2i(x, y + v))):
				return Vector2i(x, y)
	return LandMap.NOWHERE


func _ground(box: Rect2i) -> int:
	var all := PackedByteArray()
	for y in range(box.position.y, box.end.y):
		var i := LandMap.key(box.position.x, y)
		all.append_array(g.map.kinds.slice(i, i + box.size.x))
		all.append_array(g.map.thick.slice(i, i + box.size.x))
	return hash(all)
