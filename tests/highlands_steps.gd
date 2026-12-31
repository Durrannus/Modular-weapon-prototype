extends SceneTree
## Checks for the crafting stations' STEPS (scripts/highlands/station_steps.gd): made better where they stand, the ready-made ones
## and the built ones, for what they cost and no other way; the new pictures, in the snow too; what they make then; coal;
## taken up, carried, put down again, saved; and nobody shut in by the anvil's tub.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_steps.gd [-- only=table|cave|built|coal|stand|tub|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")
const PARTS := ["table", "cave", "built", "coal", "stand", "tub", "saved"]

var fails := 0
var checks := 0
var only := ""
var g
var p
var st
var bag


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_steps_checks%s" % only
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(world := {}) -> void:
	if g != null:
		g.queue_free()
		await _frames(3)
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.world_save = world
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(8)
	p = g.players[0]
	st = g.stations
	bag = g.tools.bag_of(0)
	g.loot.forge_twice = true


func _run() -> void:
	await _frames(2)
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	await _game()
	for part in PARTS:
		if only in ["", part]:
			await call("_" + part)
	print("%s  steps: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Everything `id` costs is in the pack, and nothing else.
func _pay(id: String) -> void:
	bag.set_data([])
	for item in Steps.NEEDS[id]:
		bag.add(item, int(Steps.NEEDS[id][item]))


## Player 0 stands just below the station that is there. Its place.
func _to(kind: String, built := false) -> int:
	for s in st.spots:
		if str(s["kind"]) == kind and bool(s.get("built", false)) == built:
			p.global_position = (s["foot"] as Vector2) * Art.PIXEL + Vector2(0, 26)
			await _frames(3)
			return Stations.place_of(s["tile"])
	return -1


## Every step has a piece, a name, a price, a picture and one in the snow, on the land and in the hand.
func _table() -> void:
	var bad: Array = []
	for kind in Steps.STEPS:
		_check(Steps.of(Steps.id_at(kind, 1)) == [kind, 1] and Steps.id_at(kind, 99) == str(Steps.STEPS[kind][-1]["id"]), "%s: its steps are told from its names, and one nobody knows is the last" % kind)
		for r in Steps.STEPS[kind]:
			var id := str(r["id"])
			if not Pieces.has(id) or not id in Pieces.ITEMS or Pieces.kind_of(id) != Pieces.kind_of(Steps.id_at(kind, 1)) or not Steps.NEEDS.has(id):
				bad.append([id, "piece"])
			if Bag.name_of(id) != Steps.name_of(id, Stations.NAMES[kind]) or Bag.text_of(id) == "" or Art.texture("items/%s_icon.png" % id) == null:
				bad.append([id, "bag", Bag.name_of(id)])
			if kind == "brew":
				if Art.texture("build/%s.png" % id) == null or Art.texture("build/%s_snow.png" % id) == null:
					bad.append([id, "pictures"])
			elif not Painter.things.has(id) or str(Painter.art[id].get("sheet", "")) != "stations2" or not Painter.painted_snow.has(id):
				bad.append([id, "pictures"])
	_check(bad.is_empty(), "each has its piece, name, price and pictures, snowy too %s" % [bad])
	_check(["smelter", "smelter_lit", "anvil", "workbench"].all(func(n): return Painter.painted_snow.has(n)), "today's stations have their snowy pictures as well")
	_check(Steps.after("smelter_2") == "" and Steps.after("smelter") == "smelter_2" and Steps.after("chair") == "", "the last step has none after it, and a chair has none")


## The ready-made ones by the cave.
func _cave() -> void:
	g.loot.forge_twice = false
	_check(not "up:smelter_2" in st.keys_for("smelter", 0), "before iron nothing speaks of a better smelter")
	g.loot.forge_twice = true
	for kind in Stations.KINDS:
		var id := Steps.id_at(kind, 2)
		var key := Steps.UP + id
		bag.set_data([])
		var place := await _to(kind)
		st.open(0, kind, place)
		await _frames(2)
		_check(st.screen.keys().size() > 0 and str(st.screen.keys()[0]) == key and st.screen.row == 0 and st.screen.page == 0, "%s: the better one is the first thing on its board, with nothing in the pack" % kind)
		_check(st.screen.mark_of(key)[0] == "need %d" % int(Steps.NEEDS[id].values()[0]) and st.make(0, key, place) != "" and st.id_at(place) == kind, "... it says what is short, and nothing comes of a press")
		_pay(id)
		_check(st.make(0, key, -1) != "" and st.make(0, key, place + 1) != "", "... not made anywhere but there")
		st.screen.confirm()
		await _frames(2)
		_check(st.id_at(place) == id and bag.slots.is_empty() and int(st.steps.get(kind, 0)) == 2, "... paid: it is the %s, and what it took is gone" % st.name_of(key))
		_check(st.screen.is_open and st.screen.step_here() == 2 and not key in st.screen.keys(), "... its board is still open, without that slip")
		st.screen.close()
		await _frames(3)
		var sprite = g.land.sprite_of(st._thing_at(place))
		_check(sprite != null and str(sprite.get_meta("land")) == id and g.map.things.filter(func(t): return str(t["n"]) in [kind, id]).size() == 1, "... its new picture stands there, once")
	_check(st.make(0, "tin_bar", -1) != "" , "(nothing left to make a bar of)")
	bag.add("tin_ore", 2)
	bag.add("wood", 1)
	_check(st.make(0, "tin_bar") == "", "it makes all it made before")


## One the players built, taken up and put down again, beside a plain one of the same kind.
func _built() -> void:
	var here := Vector2i((p.global_position / Build.TILE).floor())
	var spots: Array = []
	for r in range(3, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := here + Vector2i(dx, dy)
				if spots.size() < 2 and g.homes.why_not("workbench", t) == "" and (spots.is_empty() or absi(spots[0].x - t.x) > 4):
					if g.homes.put("workbench", t) == "":
						spots.append(t)
	_check(spots.size() == 2, "two workbenches built")
	var one := Build.key(spots[0])
	var two := Build.key(spots[1])
	p.global_position = (Vector2(spots[0]) + Vector2(0.5, 1.5)) * Build.TILE
	await _frames(2)
	_pay("workbench_2")
	_check(st.make(0, "up:workbench_2", one) == "" and st.id_at(one) == "workbench_2" and st.id_at(two) == "workbench" and g.homes.benches[one]["kind"] == "workbench_2", "one of them made better: that one, and not the other")
	_check(g.homes.uses[0].get("words", "") == "Use the workbench", "it is used as before (%s)" % g.homes.uses[0].get("words", ""))
	g.homes.use(0)
	await _frames(2)
	_check(st.screen.is_open and st.screen.kind == "workbench" and st.screen.place == one and st.screen.step_here() == 2, "its own board opens, at its own step")
	st.screen.close()
	await _frames(2)
	_check(g.homes.take_down({"what": "station", "k": one, "tile": spots[0]}, 0) and bag.count("workbench_2") == 1 and bag.count("workbench") == 0 and st.id_at(one) == "", "taken up, it is the better one in the pack")
	_check(g.homes.put("workbench_2", spots[0]) == "" and st.step_at("workbench", one) == 2, "and put down again it still is")
	var kept: Dictionary = g.homes.data()
	_check(kept["stations"].has(["workbench_2", spots[0].x, spots[0].y]) and kept["stations"].has(["workbench", spots[1].x, spots[1].y]), "both are in the save as what they are")


## The better smelter's coal.
func _coal() -> void:
	var place := await _to("smelter")
	st.better(place, "smelter_2")
	st.fires = {}
	bag.set_data([])
	bag.add("tin_ore", 20)
	bag.add("wood", 1)
	_check(st.needs_at(0, "tin_bar", [], place) == {"tin_ore": 2, "wood": 1}, "with no coal about it burns wood")
	bag.add("coal", 2)
	_check(st.needs_at(0, "tin_bar", [], place) == {"tin_ore": 2, "coal": 1} and st.needs_at(0, "tin_bar") == {"tin_ore": 2, "wood": 1}, "with coal it burns that; a plain smelter never does")
	var made := 0
	for n in int(Stations.COAL_LASTS):
		made += 1 if st.make(0, "tin_bar", place) == "" else 0
	_check(made == int(Stations.COAL_LASTS) and bag.count("coal") == 1 and bag.count("wood") == 1 and st.fires.is_empty(), "one piece lasts %d smeltings, and then it is burnt out" % made)
	st.make(0, "tin_bar", place)
	_check(bag.count("coal") == 0 and int(st.fires[place]) == int(Stations.COAL_LASTS) - 1, "the next takes another")
	st.open(0, "smelter", place)
	await _frames(2)
	_check(int(st.screen.card_of("tin_bar")["lit"]) == 3 and st.screen.card_of("tin_bar")["needs"] == [["tin_ore", 2]], "the card shows the coal that burns, 3 left, and asks for ore alone")
	st.screen.close()
	st.lit_until = -1.0
	await _frames(4)
	var sprite = g.land.sprite_of(st._thing_at(place))
	_check(str(sprite.get_meta("shown", "")) == "smelter_lit_2", "its fire is seen burning while coal is left")
	st.fires = {}
	await _frames(4)
	_check(str(sprite.get_meta("shown", "")) == "smelter_2", "and out when it is not")


## The brewing stand, which is a thing and no station of the land.
func _stand() -> void:
	var here := Vector2i((p.global_position / Build.TILE).floor())
	var at := Vector2i(-1, -1)
	for r in range(2, 14):
		for dx in range(-r, r + 1):
			if at.x < 0 and g.homes.why_not("brewing_stand", here + Vector2i(dx, r)) == "" and g.homes.put("brewing_stand", here + Vector2i(dx, r)) == "":
				at = here + Vector2i(dx, r)
	var place := Build.key(at)
	p.global_position = (Vector2(at) + Vector2(0.5, 1.4)) * Build.TILE
	await _frames(3)
	_check(st.id_at(place) == "brewing_stand" and st.step_at("brew", place) == 1, "a brewing stand stands there")
	g.brews.use(0)
	await _frames(2)
	_check(st.screen.is_open and st.screen.place == place and str(st.screen.keys()[0]) == "up:brewing_stand_2", "its board opens with the better one first")
	_pay("brewing_stand_2")
	st.screen.confirm()
	await _frames(2)
	st.screen.close()
	await _frames(2)
	_check(st.id_at(place) == "brewing_stand_2" and bag.slots.is_empty() and is_instance_valid(g.homes.things[place]["node"]) and g.homes.things[place]["shapes"].size() == 1, "made better: its picture and what stops you are there, once")
	g.brews.use(0)
	await _frames(2)
	_check(st.screen.is_open and st.screen.step_here() == 2 and not "up:brewing_stand_2" in st.screen.keys(), "and it still brews")
	st.screen.close()
	await _frames(2)
	_check(g.homes.take_down({"what": "thing", "k": place, "tile": at}, 0) and bag.count("brewing_stand_2") == 1, "taken up, it is the better one in the pack")


## The anvil's tub: whoever stood there is put out of it, and it stops you.
func _tub() -> void:
	var place := await _to("anvil")
	st.better(place, "anvil")
	await _frames(3)
	var foot: Vector2 = Vector2.ZERO
	for s in st.spots:
		if Stations.place_of(s["tile"]) == place:
			foot = (s["foot"] as Vector2) * Art.PIXEL
	p.global_position = foot + Vector2(32, -4)
	await _frames(4)
	_check(p.global_position.distance_to(foot + Vector2(32, -4)) < 6.0, "(beside today's anvil there is room to stand)")
	_pay("anvil_2")
	_check(st.make(0, "up:anvil_2", place) == "", "made better with somebody standing where its tub goes")
	await _frames(4)
	var out: Vector2 = p.global_position
	_check(out.y > foot.y + 8.0, "they stand below it now")
	for way in [Vector2(0, 40), Vector2(60, 0)]:
		p.global_position = out
		var hit = p.move_and_collide(way, true)
		_check(hit == null, "and can walk off %s" % way)
	var into = p.move_and_collide(Vector2(0, -30), true)
	_check(into != null, "but not back through the tub")


## The world remembers: the ready-made ones' steps, the built ones and the coal.
func _saved() -> void:
	for kind in ["smelter", "anvil"]:
		st.better(await _to(kind), Steps.id_at(kind, 2))
	var place := await _to("smelter")
	st.fires = {place: 3}
	var world: Dictionary = g._world_now().duplicate(true)
	world = JSON.parse_string(JSON.stringify(world))
	await _game(world.duplicate(true))
	_check(st.id_at(place) == "smelter_2" and st.fires == {place: 3} and st.steps.get("smelter") == 2 and st.steps.get("anvil") == 2, "opened again: the better smelter with its coal, the better anvil")
	var bench := await _to("workbench")
	_check(st.step_at("workbench", bench) == 1 or only == "", "the workbench as it was")
	_check(g.homes.lost == 0, "nothing that was built is lost")
	world.erase("station_steps")
	await _game(world)
	_check(st.steps.is_empty() and st.fires.is_empty() and st.id_at(place) == "smelter", "a world from before has plain ones")
