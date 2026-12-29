extends SceneTree
## Checks for the four unique weapon parts (uniques.gd): ten spots hard to get to on every land, one of each part among
## them and never two in one, the same every time, an older world's opened chests left out, the save, and one taken out
## of its chest by hand.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_uniques.gd [-- only=deal|game|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Uniques := preload("res://scripts/highlands/uniques.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const DeepPlan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [1, 2, 3, 6, 11, 52, 77, 4242, 424242]       # (6 and 4242 have fewer than ten so far out)
const WORLD := 424242
const PLACES := [GorgePlan.CHEST_ID, CairnPlan.CHEST_ID, FaultPlan.CHEST_ID, DeepPlan.CHEST_ID]

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_uniques_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, foes := false, save := {}, night := 0.0, who := {}):
	LandLight.fixed = night
	LandLight.night = night
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
	if not who.is_empty():
		g.characters = [who]
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _run() -> void:
	await _frames(2)
	if only in ["", "deal"]:
		await _deal()
	if only in ["", "game"]:
		await _taken()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  The four uniques: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where they lie -----------------------------------------------------------------------------------------

func _chest(g, id: int) -> Dictionary:
	for c in g.chest_plan:
		if int(c["id"]) == id:
			return c
	return {}


func _deal() -> void:
	var n := {"ten": 0, "far": 0, "four": 0, "same": 0, "chests": 0, "apart": 0}
	var where := {}
	for seed_value in SEEDS:
		var g = Highlands.new()
		g.world_seed = seed_value
		g.begin()
		g.lay_land()
		var spots: Array = Uniques.spots(g.chest_plan, g.map.spawn, seed_value, Uniques.far_out(g.map))
		n["ten"] += 1 if spots.size() == Uniques.SPOTS else 0
		var own: Array = spots.filter(func(id): return id in PLACES)
		var far := spots.all(func(id): return id in PLACES or (str(_chest(g, id)["kind"]) == "hidden" and Vector2(_chest(g, id)["tile"]).distance_to(g.map.spawn) >= minf(Uniques.far_out(g.map), _tenth(g))))
		n["far"] += 1 if far and own.size() == g.chest_plan.filter(func(c): return int(c["id"]) in PLACES).size() else 0
		n["four"] += 1 if g.uniques.size() == 4 and g.uniques.values().all(func(id): return id in spots and g.uniques.values().count(id) == 1) else 0
		n["same"] += 1 if g.uniques == Uniques.deal(g.chest_plan, g.map.spawn, seed_value, null, null, [], Uniques.far_out(g.map)) else 0
		var held := {}
		for c in g.chest_plan:
			if SwingBuild.rarity(str(c.get("part", ""))) == "legendary":
				held[str(c["part"])] = held.get(str(c["part"]), 0) + 1
				# (and everything else that such a chest holds)
				n["chests"] += 1 if int(g.uniques.get(c["part"], -1)) == int(c["id"]) and int(c["coins"]) > 0 and not (c["items"] as Array).is_empty() else 0
		n["apart"] += 1 if held.size() == 4 and held.values().all(func(k): return k == 1) else 0
		for part in g.uniques:
			where[int(g.uniques[part])] = true
		g.free()
	var all := SEEDS.size()
	_check(n["ten"] == all, "every land has ten spots that can hold a unique (%d of %d)" % [n["ten"], all])
	_check(n["far"] == all, "the sealed places' chests, and hidden rooms far out (%d)" % n["far"])
	_check(n["four"] == all, "each of the four lies in one of them, no two in one chest (%d)" % n["four"])
	_check(n["same"] == all, "the same every time the land is made")
	_check(n["chests"] == all * 4 and n["apart"] == all, "a chest with one holds the rest of its loot too, and no other chest of the land has one (%d, %d)" % [n["chests"], n["apart"]])
	_check(where.size() >= 12, "they are shuffled from land to land (%d different chests on %d lands)" % [where.size(), all])
	# An older world, saved before this: only chests nobody has opened.
	var g = Highlands.new()
	g.world_seed = WORLD
	g.begin()
	g.lay_land()
	var spots: Array = Uniques.spots(g.chest_plan, g.map.spawn, WORLD, Uniques.far_out(g.map))
	var fresh: Dictionary = g.uniques
	var open: Array = [float(fresh["cairn_head"]), 3.0]
	var older: Dictionary = Uniques.deal(g.chest_plan, g.map.spawn, WORLD, null, open, [], Uniques.far_out(g.map))
	_check(older.size() == 4 and older.values().all(func(id): return id in spots and id != int(open[0])), "an older world deals its four over the spots nobody has opened")
	_check(Uniques.deal(g.chest_plan, g.map.spawn, WORLD, older, open + [older["geode_crystal"]], [], Uniques.far_out(g.map)) == older, "what was dealt stays where it is, opened or not")
	var every: Array = Uniques.deal(g.chest_plan, g.map.spawn, WORLD, null, spots, [], Uniques.far_out(g.map)).values()
	_check(every.size() == 4 and every.all(func(id): return not (id in spots) and str(_chest(g, id)["kind"]) == "hidden"), "with all ten open, they lie in hidden rooms still shut")
	for odd in [3, [], {"cairn_head": "here"}, {"cairn_head": 1.0e6, "nothing": 4}, {"cairn_head": 9202, "geode_crystal": 9202.0}]:
		var dealt: Dictionary = Uniques.deal(g.chest_plan, g.map.spawn, WORLD, odd, odd, [], Uniques.far_out(g.map))
		_check(dealt.size() == 4 and dealt.values().all(func(id): return dealt.values().count(id) == 1 and not _chest(g, id).is_empty()), "a save with %s for them still has all four" % str(odd))
	g.free()


# --- One taken, and two players -----------------------------------------------------------------------------

func _taken() -> void:
	var g = _game(WORLD, 2, false)
	await _frames(6)
	for part in SwingBuild.UNIQUE_PARTS:
		var k := -1
		for i in g.loot.chests.size():
			if int(g.loot.chests[i]["plan"]["id"]) == int(g.uniques[part]):
				k = i
		_check(k >= 0 and g.loot.veiled(k), "%s: its chest is there, out of sight in a place still shut" % SwingBuild.part_entry(part)["name"])
		if g.loot.veiled(k):
			var t: Vector2i = g.loot.chests[k]["plan"]["tile"]
			g.find_room(g.map.veil_at(t.x, t.y))
		await _frames(2)
		var p = g.players[1]
		_stand(p, (Vector2(g.loot.chests[k]["plan"]["tile"]) + Vector2(0.5, 1.4)) * 32.0)
		g.loot.open(k, 1)
		var rows: Array = g.loot.left_in(k, 1)
		var mine: Array = rows.filter(func(r): return Rarity.is_part(str(r[0])) and Rarity.part_of(str(r[0])) == part)
		_check(mine.size() == 1 and Rarity.of(str(mine[0][0])) == "legendary", "opened, it holds the part, one for the squad")
		g.loot.take(k, 1, rows.find(mine[0]))
		await _frames(60)
		_check(g.tools.bag_of(1).count(str(mine[0][0])) == 1 and g.loot.left_in(k, 0).all(func(r): return Rarity.part_of(str(r[0])) != part), "taken by one player, it is in that inventory and gone for the other")
	g.loot.keep_parts(1)
	_check(SwingBuild.UNIQUE_PARTS.all(func(part): return part in g.owned[1] and not (part in g.owned[0])), "at the forge all four are theirs to fit")
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(6)
	var world: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var was: Dictionary = g.uniques.duplicate()
	_check(world.get("uniques") is Dictionary and (world["uniques"] as Dictionary).size() == 4, "the world's save says where the four lie")
	await _end(g)
	# (swapped in the save: the save is what counts, whatever a later version's dice say)
	var swapped: Dictionary = world.duplicate(true)
	swapped["uniques"]["cairn_head"] = was["geode_crystal"]
	swapped["uniques"]["geode_crystal"] = was["cairn_head"]
	g = _game(WORLD, 1, false, swapped)
	await _frames(4)
	_check(int(g.uniques["cairn_head"]) == int(was["geode_crystal"]) and str(_chest(g, int(was["geode_crystal"]))["part"]) == "cairn_head", "opened again, they lie where the save says")
	await _end(g)
	world.erase("uniques")
	world["chests"] = [was["faultline_blade"]]
	g = _game(WORLD, 1, false, world)
	await _frames(4)
	_check(g.uniques.size() == 4 and not (int(was["faultline_blade"]) in g.uniques.values()), "a world saved before this gets its four in chests still shut")
	await _end(g)
	# The Limbs somebody took off the Gorge's slab before this: one of each in a world, so they are not dealt again.
	var who := {"name": "Old", "owned": ["bronze_broadsword", "cliffstone_limbs"]}
	world.erase("uniques")          # (that game has put its own in)
	world["chests"] = []
	g = _game(WORLD, 1, false, world.duplicate(true), 0.0, who)
	await _frames(4)
	_check(int(g.uniques["cliffstone_limbs"]) == Uniques.GONE and g.chest_plan.all(func(c): return str(c.get("part", "")) != "cliffstone_limbs") and g.uniques.values().filter(func(id): return int(id) >= 0).size() == 3,
		"an older world whose Limbs somebody has does not deal them again")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, false, kept)
	await _frames(4)
	_check(int(g.uniques["cliffstone_limbs"]) == Uniques.GONE and g.uniques.size() == 4, "nor later, whoever opens it")
	await _end(g)
	_check(Uniques.found_before([{"name": "Bag", "bag": [["part:cliffstone_limbs:0", 1]]}], {}).size() == 1 and Uniques.found_before([{}], {"stores": [{"items": [["part:shale_limbs:0", 1]]}]}).size() == 1
		and Uniques.found_before([{"name": "New", "owned": ["bronze_recurve"]}, {}], {}).is_empty(), "carried, or put away in the world's storage, counts too")


## How far out the last of the hidden rooms is that a land needs for its ten spots.
func _tenth(g) -> float:
	var far: Array = g.chest_plan.filter(func(c): return str(c["kind"]) == "hidden" and not c.has("unique") and not c.has("plain")).map(func(c): return Vector2(c["tile"]).distance_to(g.map.spawn))
	far.sort()
	return float(far[far.size() - (Uniques.SPOTS - g.chest_plan.filter(func(c): return c.has("unique")).size())])
