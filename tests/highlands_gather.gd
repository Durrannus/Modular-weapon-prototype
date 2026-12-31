extends "res://tests/highlands_tools.gd"
## Gathering heather and flowers by hand (version 84; Darren, 29 November 2026: "I want flowers to be gatherable too add
## that to gatherables note for potions later"): what can be gathered, the attack button doing it with whichever tool is
## in the hand (version 96; the work button before) (and the tool's own work first), the inventory, what the plant leaves in the ground, growing back, the world
## save, and the pad's button for it. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_gather.gd

const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const WildPlants := preload("res://scripts/highlands/wild_plants.gd")
const SEED := 77


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	_items()
	await _gathering()
	await _wild()
	print("%s  gathering heather and flowers: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _items() -> void:
	var ids := ["heather"] + Tools.FLOWERS + WildPlants.ITEMS
	for id in ids:
		_check(Bag.ORDER.has(id) and Bag.NAMES.has(id) and Bag.TEXTS.has(id) and Bag.stack_of(id) == 99, "%s is a material that stacks to 99 (%s)" % [id, Bag.name_of(id)])
		_check(ItemArt.size("item_" + id) == Vector2(16, 16) and ItemArt.size("drop_" + id) == Vector2(12, 12), "%s has the Art builder's inventory and ground pictures" % id)
	for id in WildPlants.ITEMS:
		_check(ItemArt.icon(id) != null and str(Bag.TEXTS[id]).length() > 5 and not str(Bag.TEXTS[id]).contains("Nothing is made"), "%s has an icon, and a few words on what it is (30 December) (\"%s\")" % [id, Bag.TEXTS[id]])
	for k in 6:
		_check(Tools.flower_of("flower_%d" % k) == Tools.FLOWERS[k] and Painter.things.has("flower_%d" % k), "flower_%d in the beds gives %s" % [k, Tools.FLOWERS[k]])
	for kind in ["heath", "flower"]:
		_check(LandGrow.cut_things.has(kind + "_cut_0") and LandGrow.cut_things.has(kind + "_cut_0~") and LandGrow.cut_sheet != null,
			"what a gathered %s leaves in the ground is the Art builder's picture, with its shade" % kind)
	var b := Bag.new()
	_check(b.add("heather", 3) == 3 and b.add("thrift", 1) == 1 and b.count("heather") == 3 and b.slots.size() == 2, "heather and a flower lie in the inventory in stacks of their own")


## A heather bush with open ground west of it to stand on, and the tile it stands on: [{n, x, y}, Vector2 standing place].
func _heather(m: LandMap) -> Array:
	for pl in m.plants:
		if not str(pl["n"]).begins_with("heath_"):
			continue
		var foot := Vector2(float(pl["x"]), float(pl["y"])) * 2.0
		var stand := foot + Vector2(-30.0, -8.0)
		var t := Vector2i(floori(stand.x / TILE), floori(stand.y / TILE))
		if m.walkable(t.x, t.y) and m.kind(t.x, t.y) != LandMap.WATER and _clear(m, stand) and not Snow.snowy_px(m, Vector2(pl["x"], pl["y"])):
			return [pl, stand]
	return []


## A flower clump with room west of it, away from anything a tool works on: [[x, y, picture], Vector2 standing place].
func _flower(m: LandMap) -> Array:
	for r in range(4, 200):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				for cl in LandGrow.flower_clumps(m, m.mouth.x + i, m.mouth.y + j):
					var foot := Vector2(float(cl[0]), float(cl[1])) * 2.0
					var stand := foot + Vector2(-30.0, -8.0)
					var t := Vector2i(floori(stand.x / TILE), floori(stand.y / TILE))
					if m.walkable(t.x, t.y) and m.kind(t.x, t.y) != LandMap.WATER and _clear(m, stand) and not Snow.snowy_px(m, Vector2(cl[0], cl[1])):
						return [cl, stand]
	return []


func _gathering() -> void:
	var g = _game(SEED)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	# The beds' clumps are the ones painted: each stands on its bed's moor grass tile or near it.
	var beds := 0
	for j in range(m.region.position.y, m.region.end.y):
		for i in range(m.region.position.x, m.region.end.x):
			if not LandGrow.flower_clumps(m, i, j).is_empty():
				beds += 1
	_check(beds > 40, "the land has flower beds to gather from (%d, two flowers each)" % beds)
	# Heather, with the mallet: it has nothing of its own to work.
	var hb := _heather(m)
	_check(not hb.is_empty(), "there is a heather bush with room to stand beside it")
	if not hb.is_empty():
		var pl: Dictionary = hb[0]
		p.global_position = hb[1]
		p.input.stick_aim = Vector2.RIGHT
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		_check(tools.weapon_in_hand(0), "(the weapon is in the hand to start with: version 96)")
		for n in 3:
			await _press(p, "tool_next_pressed")
		_check(tools.tool_of(0) == "mallet", "the mallet is picked (three along the bar from the weapon)")
		var before: int = tools.bag_of(0).count("heather")
		var picked_before: int = m.picked.size()
		var cx := int(pl["x"]) / (LandMap.CHUNK * LandMap.TILE_PX)
		var cy := int(pl["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)
		var whole := Painter.paint(m, cx, cy)
		await _work(p, 1)
		_check(tools.bag_of(0).count("heather") == before + 1 and m.picked.size() == picked_before + 1, "one press of the attack button with a tool in the hand gathers a heather bush: one heather in the inventory")
		var got := ""
		for key in m.picked:
			got = str(key)
		_check(m.changes().get("picked", []).size() == m.picked.values().filter(func(v): return float(v) < LandMap.NEVER).size(), "the world save holds what was gathered")
		var cut := Painter.paint(m, cx, cy)
		var differs := whole.get_data() != cut.get_data()
		_check(differs, "the bush is painted out of the ground, its cut stems left in its place")
		# Growing back.
		m.age += Tools.REGROW + 1.0
		tools.grow_back()
		_check(m.picked.size() == picked_before, "a whole day and night later it has grown back")
		_check(Painter.paint(m, cx, cy).get_data() == whole.get_data(), "and the ground is painted as it was")
	# A flower, with the axe when no pine is in reach; then the save brings it back.
	var fl := _flower(m)
	_check(not fl.is_empty(), "there is a flower with room to stand beside it")
	if not fl.is_empty():
		p.global_position = fl[1]
		p.input.stick_aim = Vector2.RIGHT
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		await _press(p, "tool_prev_pressed")
		_check(tools.tool_of(0) == "axe", "the axe is picked")
		# (A bed has two clumps: the nearer one along the aim is the one struck.)
		var found: Dictionary = tools.find(p, tools.hands[0], Vector2.RIGHT)
		_check(found.has("plant") and found["class"] == "flower", "aiming at a flower finds it (%s)" % str(found.get("plant", {}).get("item", "")))
		if found.has("plant"):
			var fp: Dictionary = found["plant"]
			var kind: String = fp["item"]
			_check(kind == Tools.flower_of(str(fp["n"])), "the clump's picture says which flower it is")
			await _work(p, 1)
			_check(tools.bag_of(0).count(kind) == 1 and m.is_picked(int(fp["x"]), int(fp["y"])), "the attack button gathers it: one %s in the inventory" % kind)
			var still := false
			for q in tools.plants_near(p.global_position):
				if int(q["x"]) == int(fp["x"]) and int(q["y"]) == int(fp["y"]):
					still = true
			_check(not still, "a gathered flower can't be gathered again until it grows back")
			var saved: Dictionary = m.changes()
			var again: LandMap = load("res://scripts/highlands/world_gen.gd").make(SEED)
			_check(again.apply_changes(saved) == 0 and again.is_picked(int(fp["x"]), int(fp["y"])), "a world opened from its save still has it gathered")
	# The pickaxe's own work comes first: heather in front of rock does not stop it digging.
	var rock := _face(m, LandMap.ROCK)
	if not rock.is_empty():
		var t: Vector2i = rock[0]
		var hands = tools.hands[0]
		await _press(p, "tool_prev_pressed")
		await _stand(g, p, t, rock[1])
		# A heather bush set between the player and the rock.
		var foot := Vector2i((p.global_position + rock[1] * 14.0) / 2.0)
		var ck := LandMap.chunk_key(foot.x / (LandMap.CHUNK * LandMap.TILE_PX), foot.y / (LandMap.CHUNK * LandMap.TILE_PX))
		var kept: Array = m._plants_by_chunk.get(ck, [])
		m._plants_by_chunk[ck] = kept + [{"n": "heath_0", "x": foot.x, "y": foot.y}]
		var found: Dictionary = tools.find(p, hands, rock[1])
		_check(tools.tool_of(0) == "pickaxe" and found.has("tile"), "with the pickaxe, rock in reach is struck before a heather bush in front of it")
		await _slot(p, 3)
		found = tools.find(p, hands, rock[1])
		_check(tools.tool_of(0) == "mallet" and found.has("plant"), "with the mallet, which has nothing of its own there, the bush is gathered")
		m._plants_by_chunk[ck] = kept
	# The pad: the attack button (X or the right trigger) works the tool in the hand (version 96; it was the left trigger).
	var pad_buttons: Array = []
	for e in InputMap.action_get_events("attack"):
		if e is InputEventJoypadButton:
			pad_buttons.append((e as InputEventJoypadButton).button_index)
		elif e is InputEventJoypadMotion:
			pad_buttons.append((e as InputEventJoypadMotion).axis)
	_check(pad_buttons == [JOY_BUTTON_X, JOY_AXIS_TRIGGER_RIGHT] and not InputMap.has_action("work"),
		"on a controller the attack button gathers with a tool in the hand (there is no work button any more)")
	g.queue_free()
	await _frames(3)


## The moor's small plants (26 December; Darren: "we should be able to dig up the mushrooms and thistles etc for
## ingredients later if not used now"): each of the five is found where it is painted, gathered with one blow, painted out
## of the ground, kept by the save, and back after a day and a night.
func _wild() -> void:
	var g = _game(SEED)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	g.foes.on = false
	var spots := {}                     # an item -> [the plant, where to stand]
	var many := {}
	for j in range(m.region.position.y, m.region.end.y, 6):
		for i in range(m.region.position.x, m.region.end.x, 6):
			for w in WildPlants.near(m, Vector2(i + 3, j + 3) * TILE, 3.0 * TILE):
				many[w["item"]] = int(many.get(w["item"], 0)) + 1
				for off: Vector2 in [Vector2(-26, -4), Vector2(26, -4), Vector2(0, -26), Vector2(0, 26)]:
					if spots.has(w["item"]):
						break
					var stand := Vector2(float(w["x"]), float(w["y"])) * 2.0 + off
					var t := Vector2i((stand / TILE).floor())
					var alone: bool = tools.plants_near(stand).filter(func(q): return Vector2(int(q["x"]) - int(w["x"]), int(q["y"]) - int(w["y"])).length() < 16.0).size() == 1
					if m.walkable(t.x, t.y) and m.kind(t.x, t.y) != LandMap.WATER and _clear(m, stand) and alone:
						spots[w["item"]] = [w, stand]
	print("  (seed %d has about: %s)" % [SEED, many])
	for item in WildPlants.ITEMS:
		_check(spots.has(item), "%s grows on this land with room to stand beside it" % item)
	_check(int(many.get("thistle", 0)) > 20 and int(many.get("toadstool", 0)) > 5, "thistles and toadstools are easy to come by")
	await _slot(p, 3)
	for item in spots:
		var w: Dictionary = spots[item][0]
		p.global_position = spots[item][1]
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		var foot := Vector2(float(w["x"]), float(w["y"]))
		var found := {}
		for turn in 24:
			p.input.stick_aim = Vector2.RIGHT.rotated(TAU * float(turn) / 24.0)
			found = tools.find(p, tools.hands[0], p.input.stick_aim)
			if found.has("plant") and int(found["plant"]["x"]) == int(w["x"]) and int(found["plant"]["y"]) == int(w["y"]):
				break
		_check(found.has("plant") and found["plant"]["item"] == item and int(found["plant"]["x"]) == int(w["x"]), "aiming at it finds the %s" % item)
		await _frames(2)
		var c := Vector2i(foot / float(LandMap.CHUNK * LandMap.TILE_PX))
		var whole := Painter.paint(m, c.x, c.y).get_data()
		var had: int = tools.bag_of(0).count(item)
		await _work(p, 1)
		_check(tools.bag_of(0).count(item) == had + 1 and m.is_picked(int(w["x"]), int(w["y"])), "one blow gathers it: one %s in the inventory" % item)
		var bare := Painter.paint(m, c.x, c.y).get_data()
		_check(bare != whole, "and it is gone from the ground")
		var again: LandMap = load("res://scripts/highlands/world_gen.gd").make(SEED)
		again.apply_changes(m.changes())
		_check(again.is_picked(int(w["x"]), int(w["y"])), "a world opened from its save still has it gathered")
		m.age += Tools.REGROW + 1.0
		tools.grow_back()
		_check(not m.is_picked(int(w["x"]), int(w["y"])) and Painter.paint(m, c.x, c.y).get_data() == whole, "a day and a night later it stands there again")
	# Nothing to pull up where somebody has laid a floor.
	if spots.has("thistle"):
		var w: Dictionary = spots["thistle"][0]
		var t := Vector2i(int(w["x"]) / LandMap.TILE_PX, int(w["y"]) / LandMap.TILE_PX)
		m.laid[t.y * LandMap.SIZE + t.x] = "floor_plank"
		_check(not tools.plants_near(spots["thistle"][1]).any(func(q): return int(q["x"]) == int(w["x"]) and int(q["y"]) == int(w["y"])), "one that a laid floor lies over cannot be gathered")
	g.queue_free()
	await _frames(3)
