extends SceneTree
## Checks for the crafting stations' STEPS (scripts/highlands/station_steps.gd): made better where they stand, the ready-made ones
## and the built ones, for what they cost and no other way; the new pictures, in the snow too; what they make then; coal;
## taken up, carried, put down again, saved; what the better workbench builds (oak walls and doors, fences, gates, the big chest); and nobody shut in by the anvil's tub.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_steps.gd [-- only=table|pressed|cave|built|coal|stand|tub|oak|fence|chest|forest|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Spots := preload("res://tests/forest_spots.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")
const Presses := preload("res://tests/presses.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const PARTS := ["table", "pressed", "cave", "built", "coal", "stand", "tub", "oak", "fence", "chest", "forest", "saved"]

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


## Its name, and the line beside it if there is one, end before the player's own (two players).
func _heading(screen: Object) -> void:
	var board: Rect2 = screen.BOARD
	var ends: float = board.position.x + 10.0 + Crafted.plate_width(screen.title())
	if screen._what() != "":
		ends += 8.0 + Plain.width(screen._what())
	_check(ends + 4.0 <= board.end.x - 12.0 - Plain.width("PLAYER 2", "caps"), "%s: its heading leaves room for whose board it is (%d)" % [screen.title(), ends])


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


## It was made better with the mouse, which lies where the board's first slip was. What the board points at stays picked
## until the mouse goes somewhere, and a second press of a double click makes nothing.
func _mouse_rests(hands: Presses) -> void:
	var first: int = st.screen.top * 5
	var at: Vector2 = st.screen.slip_rect(first).get_center()
	bag.add("wood", 9)
	await hands.click(at)
	_check(bag.count("wood") == 9 and str(st.screen.keys()[st.screen.row]) == "wall_oak", "... a double click makes nothing more")
	await hands.point(at + Vector2(3, 2))
	_check(str(st.screen.keys()[st.screen.row]) == "wall_oak", "... the hand on the mouse shakes: it still points at the new thing")
	await hands.point(st.screen.slip_rect(first + 1).get_center())
	_check(st.screen.row == first + 1 and st.screen.top * 5 == first, "... the mouse goes to another slip: that one is picked")
	bag.set_data([])


## The ready-made ones by the cave.
func _cave() -> void:
	g.loot.forge_twice = false
	_check(not "up:smelter_2" in st.keys_for("smelter", 0), "before iron nothing speaks of a better smelter")
	g.loot.forge_twice = true
	var hands := Presses.new(self)
	for kind in Stations.KINDS:
		var id := Steps.id_at(kind, 2)
		var key := Steps.UP + id
		bag.set_data([])
		var place := await _to(kind)
		st.open(0, kind, place)
		await _frames(2)
		_check(st.screen.keys().size() > 0 and str(st.screen.keys()[0]) == key and st.screen.page == st.screen.home, "%s: the better one is the first thing on its board, with nothing in the pack" % kind)
		_check(st.screen.row == (1 if st.screen.keys().size() > 1 else 0), "... and the cursor is on the thing after it, if there is one")
		_heading(st.screen)
		_check(st.screen.mark_of(key)[0] == "need %d" % int(Steps.NEEDS[id].values()[0]) and st.make(0, key, place) != "" and st.id_at(place) == kind, "... it says what is short, and nothing comes of a press")
		_pay(id)
		st.screen.row = 0
		_check(st.make(0, key, -1) != "" and st.make(0, key, place + 1) != "", "... not made anywhere but there")
		if kind == "workbench":
			await _frames(12)
			await hands.click(st.screen.slip_rect(0).get_center())
		else:
			st.screen.confirm()
			await _frames(2)
		_check(st.id_at(place) == id and bag.slots.is_empty() and int(st.steps.get(kind, 0)) == 2, "... paid: it is the %s, and what it took is gone" % st.name_of(key))
		_check(st.screen.is_open and st.screen.step_here() == 2 and not key in st.screen.keys(), "... its board is still open, without that slip")
		_heading(st.screen)
		var on := str(st.screen.keys()[st.screen.row])
		_check(on == {"workbench": "wall_oak", "smelter": "steel_bar"}.get(kind, on) and (kind != "anvil" or st.screen.row == 0 and st.screen.page == 0), "... and points at the first new thing it makes (%s)" % on)
		if kind == "workbench":
			await _mouse_rests(hands)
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
	_check(g.homes.take_down({"what": "station", "k": two, "tile": spots[1]}, 0) and g.homes.put("smelter_2", spots[1]) == "", "a better smelter put up where the other was")
	st.fires[two] = 3
	_check(g.homes.take_down({"what": "station", "k": two, "tile": spots[1]}, 0) and st.fires.is_empty() and g.homes.put("smelter_2", spots[1]) == "" and st.fires.is_empty() and st.world_data()["station_steps"]["fires"].is_empty(), "taken down, its coal goes with it: the next one there starts cold, and the save has none")
	_check(kept["stations"].has(["workbench_2", spots[0].x, spots[0].y]) and kept["stations"].has(["workbench", spots[1].x, spots[1].y]), "both are in the save as what they are")


## Somebody opens a station and presses twice, with all the better one takes in the pack: he makes two of the first
## ordinary thing, and the station stays as it is. Real presses, of a key and of a controller; at all four.
func _pressed() -> void:
	var here := Vector2i((p.global_position / Build.TILE).floor())
	var at := Vector2i(-1, -1)
	for r in range(2, 14):
		for dx in range(-r, r + 1):
			if at.x < 0 and g.homes.why_not("brewing_stand", here + Vector2i(dx, r)) == "" and g.homes.put("brewing_stand", here + Vector2i(dx, r)) == "":
				at = here + Vector2i(dx, r)
	for kind in ["workbench", "smelter", "anvil", "brew"]:
		for pad in [false, true]:
			var id := "brewing_stand_2" if kind == "brew" else Steps.id_at(kind, 2)
			var place := Build.key(at)
			if kind == "brew":
				p.global_position = (Vector2(at) + Vector2(0.5, 1.4)) * Build.TILE
				await _frames(3)
			else:
				place = await _to(kind)
			_pay(id)
			for x in [["tin_ore", 4], ["wood", 8], ["tin_bar", 12], ["stone", 20], ["water_bottle", 2], ["heather", 4], ["hare_foot", 2]]:
				bag.add(x[0], x[1])
			st.open(0, kind, place)
			await _frames(12)
			_check(str(st.screen.keys()[0]) == Steps.UP + id, "%s: the better one is first on the page it opens at (%d)" % [kind, st.screen.page])
			var on := str(st.screen.keys()[st.screen.row])
			for n in 2:
				await _press(pad)
			var whole := true
			for item in Steps.NEEDS[id]:
				whole = whole and bag.count(item) >= int(Steps.NEEDS[id][item])
			_check(not on.begins_with(Steps.UP) and st.step_at(kind, place) == 1 and whole, "%s, two presses of %s: %s, and the better one is neither made nor paid" % [kind, "a controller" if pad else "a key", on])
			if st.screen.pages().size() > 1:
				st.screen.flip(1)
				_check(not st.screen.keys().any(func(key): return key.begins_with(Steps.UP)), "... on that page and not the next")
				st.screen.flip(-1)
				_check(not str(st.screen.keys()[st.screen.row]).begins_with(Steps.UP), "... nor is the cursor on it as its page comes round again")
			st.screen.close()
			await _frames(3)
	g.homes.take_down({"what": "thing", "k": Build.key(at), "tile": at}, 0)


func _press(pad: bool) -> void:
	for down in [true, false]:
		var e: InputEvent
		if pad:
			e = InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_A
		else:
			e = InputEventKey.new()
			e.physical_keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(4)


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
	_heading(st.screen)
	_pay("brewing_stand_2")
	st.screen.row = 0
	st.screen.confirm()
	await _frames(2)
	st.screen.close()
	await _frames(2)
	_check(st.id_at(place) == "brewing_stand_2" and bag.slots.is_empty() and is_instance_valid(g.homes.things[place]["node"]) and g.homes.things[place]["shapes"].size() == 1, "made better: its picture and what stops you are there, once")
	g.brews.use(0)
	await _frames(2)
	_check(st.screen.is_open and st.screen.step_here() == 2 and not "up:brewing_stand_2" in st.screen.keys(), "and it still brews")
	_heading(st.screen)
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


## Open ground for a building of w by h tiles near the cave, cleared (tests/highlands_build.gd's way).
func _ground(w: int, h: int) -> Vector2i:
	var help = load("res://tests/highlands_build.gd").new()
	var out: Vector2i = help._site(g, w, h)
	help.free()
	return out


## Walls and doors of oak: made only at the better workbench, put in the place of wooden ones, saved.
func _oak() -> void:
	var place := await _to("workbench")
	if st.step_at("workbench", place) < 2:
		_check(not "wall_oak" in st.all_keys("workbench", 0, "build", 1), "a plain workbench knows nothing of oak walls")
		st.better(place, "workbench_2")
		await _to("workbench")
	bag.set_data([])
	bag.add("oak_wood", 40)
	bag.add("iron_bar", 6)
	_check(["wall_oak", "door_oak", "fence_oak", "gate_oak", "chest_oak"].all(func(k): return k in st.keys_for("workbench", 0, "build", 2)), "the better one has all five")
	_check(st.make(0, "wall_oak") != "" and st.make(0, "wall_oak", place) == "" and bag.count("wall_oak") == 4, "four oak walls, made there and nowhere else (%s, %s)" % [st.why_not(0, "wall_oak"), st.why_not(0, "wall_oak", [], place)])
	bag.set_data([])
	var b = g.homes
	var at := await _ground(8, 5)
	p.global_position = (Vector2(at) + Vector2(4.5, 4.5)) * Build.TILE
	for x in 5:
		if x != 2:
			b.put("wall_wood", at + Vector2i(x, 1))
	b.put("door_wood", at + Vector2i(2, 1))
	var one := Build.key(at + Vector2i(1, 1))
	b.put("wall_torch", at + Vector2i(1, 1), at + Vector2i(1, 2))
	_check(b.why_not("wall_wood", at + Vector2i(1, 1)) != "" and b.why_not("wall_oak", at + Vector2i(1, 1)) == "", "an oak wall goes where a wooden one stands")
	_check(b.put("wall_oak", at + Vector2i(1, 1), LandMap.NOWHERE, 0, 0) == "" and int(b.walls[one]["mat"]) == Pieces.OAK and bag.count("wall_wood") == 1 and b.torches.has(one * 4 + 2), "... the wooden one comes back, and its torch hangs on")
	b.put("wall_oak", at + Vector2i(3, 1))
	var door := Build.key(at + Vector2i(2, 1))
	b.use_door(door)
	_check(b.why_not("door_wood", at + Vector2i(2, 1)) != "" and b.put("door_oak", at + Vector2i(2, 1), LandMap.NOWHERE, 0, 0) == "" and bag.count("door_wood") == 1 and bool(b.doors[door]["open"]) and b.clear(at + Vector2i(2, 1)), "a door the same way, open as it stood")
	b.use_door(door)
	await _frames(20)
	_check(not b.clear(at + Vector2i(2, 1)) and (b.doors[door]["leaf"] as Sprite2D).texture == b.BuildArt.pic("oak_door_front"), "it shuts, and is an oak one to look at")
	var img: Image = b.BuildArt.tile_image(g.map.walled, at.x + 1, at.y + 1, false)
	var wood: Image = b.BuildArt.tile_image(g.map.walled, at.x, at.y + 1, false)
	_check(img != null and wood != null and img.get_pixel(20, 80) != wood.get_pixel(20, 80) and Pieces.mat_of(g.map.walled, at.x + 2, at.y + 1) == Pieces.OAK, "the wall is drawn in oak, and so is the beam over the door")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(b.data()))
	_check(kept["walls"].any(func(r): return int(r[0]) == at.x + 1 and int(r[2]) == Pieces.OAK) and kept["doors"].any(func(r): return r.size() == 5 and r[4] == "door_oak"), "both are in the save")
	_check(b.take_down({"what": "door", "k": door, "tile": at + Vector2i(2, 1)}, 0) and bag.count("door_oak") == 1 and b.take_down({"what": "wall", "k": one, "tile": at + Vector2i(1, 1)}, 0) and bag.count("wall_oak") == 1, "taken down they come back as what they are")


## A fence joins by itself and stops people; its gate opens.
func _fence() -> void:
	var Fence = load("res://scripts/highlands/build_fence.gd")
	var b = g.homes
	bag.set_data([])
	var at := await _ground(7, 6)
	p.global_position = (Vector2(at) + Vector2(5.5, 4.5)) * Build.TILE
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(2, 2)]:
		_check(b.put("fence_oak", at + d) == "", "a fence on %s" % d) if b.why_not("fence_oak", at + d) != "" else b.put("fence_oak", at + d)
	var gate := Build.key(at + Vector2i(1, 2))
	_check(b.put("gate_oak", at + Vector2i(1, 2)) == "" and b.things.size() >= 8, "seven of them and a gate")
	var pics := func(d: Vector2i) -> Texture2D: return (b.things[Build.key(at + d)]["node"] as Sprite2D).texture
	_check(pics.call(Vector2i(0, 0)) == b.BuildArt.pic("fence_oak_1") and pics.call(Vector2i(1, 0)) == b.BuildArt.pic("fence_oak_3") and pics.call(Vector2i(2, 2)) == b.BuildArt.pic("fence_oak_6") and pics.call(Vector2i(0, 1)) == b.BuildArt.pic("fence_oak_4"),
		"each post has rails to the ones beside it, whichever was put down first")
	await _frames(3)
	var inside := (Vector2(at) + Vector2(1.5, 1.5)) * Build.TILE
	var out: Array = []
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		p.global_position = inside
		for n in 40:
			p.velocity = way * 200.0
			p.move_and_slide()
			await physics_frame
		out.append(p.global_position.distance_to(inside) < Build.TILE)
	_check(out.all(func(x): return x), "nobody walks out of it %s" % [out])
	p.global_position = inside
	await _frames(4)
	_check(str(b.uses[0].get("words", "")) == "Open the gate", "the gate is what the button would use (%s)" % b.uses[0])
	b.use(0)
	await _frames(4)
	_check(int(b.things[gate]["v"]) == 1 and pics.call(Vector2i(1, 2)) == b.BuildArt.pic("gate_oak_open"), "it opens")
	var in_it := 0
	for n in 90:
		p.velocity = Vector2.DOWN * 200.0
		p.move_and_slide()
		await physics_frame
		if in_it == 0 and Build.tile_of(p.global_position) == at + Vector2i(1, 2):
			in_it = 1 if not Fence.use(b, gate) else -1
	_check(in_it == 1, "it does not shut on somebody in it")
	_check(p.global_position.y > (float(at.y) + 3.0) * Build.TILE, "and you walk out")
	if int(b.things[gate]["v"]) == 0:
		Fence.use(b, gate)
	var nav = b._nav()
	if nav != null:
		_check(not nav.blocked.has(gate) and nav.blocked.has(Build.key(at)), "enemies know the way through, and that there is none through the fence")
	_check(b.data()["things"].has(["gate_oak", at.x + 1, at.y + 2, 1]), "the save says it stands open")
	b.take_down({"what": "thing", "k": Build.key(at + Vector2i(1, 0)), "tile": at + Vector2i(1, 0)}, 0)
	_check(bag.count("fence_oak") == 1 and pics.call(Vector2i(0, 0)) == b.BuildArt.pic("fence_oak_0"), "one taken down, its neighbours let go of it")


## The big chest: 7 by 5, put down from the bar, saved, and taken up again as itself.
func _chest() -> void:
	var loot = g.loot
	bag.set_data([])
	bag.add("chest_oak", 1)
	var at := Vector2i(-1, -1)
	for r in range(4, 16):
		for dx in range(-r, r + 1):
			var t: Vector2i = g.map.mouth + Vector2i(dx, r)
			if at.x < 0 and loot.no_store(t) == "" and loot.no_store(t + Vector2i(0, 1)) == "" and g.map.walkable(t.x, t.y + 2):
				at = t - Vector2i(1, 1)
	p.global_position = (Vector2(at) + Vector2(1.5, 2.4)) * Build.TILE
	b_aim(at + Vector2i(1, 1))
	var was: int = loot.chests.size()
	_check(loot.put_down(0, "chest_oak") == "" and loot.chests.size() == was + 1 and loot.is_big(was) and loot.grid_of(was) == Vector2i(7, 5), "a big chest stands there (%s)" % loot.no_store(at + Vector2i(1, 1)))
	bag.set_data([])
	for n in 36:
		bag.slots.append(["stone", 1])
	var went := 0
	for n in 34:
		loot.chests[was]["slots"].append(["wood", 40])
	went = loot.put_in(was, 0, 0) + loot.put_in(was, 0, 0)
	_check(loot.chests[was]["slots"].size() == 35 and went >= 1, "it holds thirty-five stacks and no more (%d)" % loot.chests[was]["slots"].size())
	var saved: Array = JSON.parse_string(JSON.stringify(loot.stores_data()))
	_check(saved[-1].get("big") == true and saved[-1]["slots"].size() == 35, "the save has all of them")
	var layout: Dictionary = Art.json("ui/chest/layout.json")["chests"]["7x5"]
	_check(layout["pockets"].size() == 35 and Art.texture("ui/chest/chest_7x5.png").get_width() == int(layout["w"]), "its screen has a pocket for each")
	loot.set_stores(saved)
	_check(loot.is_big(loot.chests.size() - 1) and loot.chests[-1]["slots"].size() == 35, "and it is as it was when the world is opened again")
	loot._gone(loot.chests.size() - 1)
	bag.set_data([])
	loot.chests[was]["slots"] = []
	_check(loot.take_up(was, 0) and bag.count("chest_oak") == 1 and bag.count("chest") == 0, "taken up, it is the big one")


func b_aim(t: Vector2i) -> void:
	g.homes.aim_at[0] = t


## On the moor inside Hollowoak's own ground a tile's number may be any: a station built there is made better, burns coal, and
## is in the save, as at home.
func _forest() -> void:
	var b: Dictionary = g.biomes.all[0]
	p.global_position = Spots.by_way(b, 20) * Build.TILE
	await _till_here(b)
	var at := LandMap.NOWHERE
	var all: Rect2i = b["box"]
	for y in range(all.position.y, all.end.y, 2):
		for x in range(all.position.x, all.end.x, 2):
			var t := Vector2i(x, y)
			if (at == LandMap.NOWHERE or mini(t.x, t.y) < mini(at.x, at.y)) and g.map.own_map(x, y) != null and g.homes.why_not("smelter", t) == "":
				at = t
	_check(at != LandMap.NOWHERE, "a place for a smelter on the moor of the forest's own ground (%s)" % at)
	if at == LandMap.NOWHERE:
		return
	p.global_position = (Vector2(at) + Vector2(0.5, 1.5)) * Build.TILE
	await _frames(30)
	var place := Build.key(at)
	_check(g.homes.put("smelter", at) == "" and st.id_at(place) == "smelter" and st.place_of(at) == place, "it stands there")
	await _frames(3)
	_pay("smelter_2")
	_check(st.make(0, "up:smelter_2", place) == "" and st.id_at(place) == "smelter_2" and st.step_at("smelter", place) == 2, "made better (%s)" % st.why_not(0, "up:smelter_2", [], place))
	bag.set_data([])
	bag.add("tin_ore", 2)
	bag.add("coal", 1)
	_check(st.make(0, "tin_bar", place) == "" and int(st.fires.get(place, 0)) == int(Stations.COAL_LASTS) - 1, "its coal burns")
	await _frames(3)
	_check(g.map.things_in(at.x >> 4, at.y >> 4).filter(func(t): return str(t["n"]) in ["smelter", "smelter_2"] and LandMap.tile_at(int(t["x"]), int(t["y"])) == at).size() == 1, "one smelter stands on that tile, no more")
	await _game(JSON.parse_string(JSON.stringify(g._world_now())))
	await _till_here(g.biomes.all[0])
	_check(st.id_at(place) == "smelter_2" and int(st.fires.get(place, 0)) == int(Stations.COAL_LASTS) - 1, "opened again: the better one, with its coal")
	_check(g.homes.take_down({"what": "station", "k": place, "tile": at}, 0) and not st.fires.has(place), "and taken down")


## The forest is laid by a thread of its own, in real seconds.
func _till_here(b: Dictionary) -> void:
	var from := Time.get_ticks_msec()
	while b["state"] != "here" and Time.get_ticks_msec() - from < 60000:
		await physics_frame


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
