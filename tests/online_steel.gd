extends "res://tests/online_farm.gd"
## Two copies of the game at the same stations (31 December 2026; station_steps.gd, steel_helms.gd): both press for the better smelter in
## the same moment and it is paid for once; both smelt from the one fire; one makes the anvil better, the other the workbench; each
## makes a steel helm and wears it, and what the helms do more is the same in both games; oak pieces go up, and a gate is opened.
##   TEST=online_steel OUT=/tmp/online_steel tests/online_highlands.sh /path/to/godot minutes=4

const Steps := preload("res://scripts/highlands/station_steps.gd")
const SteelHelms := preload("res://scripts/highlands/steel_helms.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")

const Fence := preload("res://scripts/highlands/build_fence.gd")
const Art := preload("res://scripts/art.gd")
const HELM := ["steel_guard_helm", "steel_bow_helm"]


func _ordered(i: int, cmd: Array) -> bool:
	var p = g.players[i]
	match str(cmd[0]):
		"test_rings":
			g.loot.forge_twice = true
			g.light_on.fired = true
		"test_wear":
			g.gear.put_on(i, str(cmd[1]))
		"test_ail":
			Ills.of(p).poisoned(p)
			Ills.of(p).mired = 3.0
			for k in 150:      # (only the forest ticks what ails you)
				Ills.of(p).tick(p, g.map, 1.0 / 60.0)
		"test_helms":
			for k in 7:
				SteelHelms.crit(p)
				p._spend_arrow()
				SteelHelms.kill(p)
		"test_oak":
			var at := Vector2i(cmd[1], cmd[2])
			for k in 3:
				g.homes.put(["fence_oak", "gate_oak", "fence_oak"][k], at + Vector2i(k, 0), Vector2i(-1, -1), 0, i)
			g.homes.put("wall_oak", at + Vector2i(0, 2), Vector2i(-1, -1), 0, i)
		"test_gate":
			Fence.use(g.homes, g.homes.key(Vector2i(cmd[1], cmd[2])))
		_:
			return super(i, cmd)
	return true


func _at(kind: String, side: float) -> int:
	var s: Dictionary = g.stations.spot_of(kind)
	await _go((s["foot"] as Vector2) * Art.PIXEL + Vector2(side, 34))
	await _rest(20)
	return g.stations.place_of(s["tile"])


## What came of making it: "" or why not; "?" if no answer came.
func _make(key: String, place: int) -> String:
	var why := ["?"]
	Net.act(g.stations, "make", me, [key, place], func(w): why[0] = str(w))
	for k in 90:
		await _step()
		if why[0] != "?":
			break
	return why[0]


func _give(what: Dictionary) -> void:
	for id in what:
		Net.command(["test_give", id, int(what[id])])
		await _rest(2)


func _says(ok: bool, what: String) -> void:
	_count(what if ok else "NOT " + what)


func _life() -> void:
	await _rest(60)
	Net.command(["test_empty"])
	Net.command(["test_rings"])
	await _give(Steps.NEEDS["smelter_2"])
	await _give({"iron_ore": 4})
	var fire: int = await _at("smelter", [-30.0, 30.0][me])
	await _meet()
	var why := await _make("up:smelter_2", fire)
	await _meet()
	var left: int = g.tools.bag_of(0).count("iron_bar") + g.tools.bag_of(1).count("iron_bar")
	_says(g.stations.step_at("smelter", fire) == 2 and left == 5 and why != "?", "one better smelter, paid for once")
	await _give({"coal": 5})
	await _meet()
	_says(await _make("iron_bar", fire) == "" and await _make("steel_bar", fire) == "", "smelted")
	await _rest(20)
	_says(g.tools.bag_of(me).count("steel_bar") == 1 and int(g.stations.fires.get(fire, 0)) > 0, "steel, and coal in the fire")
	await _meet()
	await _give(Steps.NEEDS["anvil_2" if me == 0 else "workbench_2"])
	var mine: String = ["anvil", "workbench"][me]
	_says(await _make("up:" + mine + "_2", await _at(mine, 26.0)) == "", "the " + mine + " made better")
	await _meet()
	await _rest(20)
	_says(g.stations.step_at("anvil", g.stations.place_of(g.stations.spot_of("anvil")["tile"])) == 2 and g.stations.step_at("workbench", g.stations.place_of(g.stations.spot_of("workbench")["tile"])) == 2, "both see both")
	Net.command(["test_empty"])
	await _give({"steel_bar": 6, "goat_horn": 1, "hide_large": 1, "feather": 2, "oak_wood": 1})
	var anvil: int = await _at("anvil", [-34.0, 34.0][me])
	_says(await _make(HELM[me], anvil) == "" and await _make("steel_arrows", anvil) == "", "a helm and arrows of steel")
	Net.command(["test_wear", HELM[me]])
	await _rest(20)
	_says(g.gear.worn_in(me, "head") == HELM[me], "worn")
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(20)
	await _meet()
	Net.command(["test_ail"])
	Net.command(["test_helms"])
	await _rest(20)
	_says(Ills.of(g.players[0]).poison <= 0.0 and Ills.of(g.players[1]).poison > 0.0, "the guard helm shakes poison off, the other does not yet")
	await _meet()
	await _oak()
	for k in 90:      # (a few swings, or a shot each: something to hear)
		await _step()
		session.local.attack_held = k % 30 < 20
		session.local.attack_pressed = k % 30 == 0
		session.local.stick_aim = Vector2(0, 1)
	await _meet()
	await _rest(60)
	over = true
	var bad: Array = done.keys().filter(func(k): return str(k).begins_with("NOT"))
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(done))
	print("[%s] steel: %s" % [role, str(done)])
	_report(bad.is_empty() and done.size() >= 9)


func _oak() -> void:
	var at := Vector2i(-1, -1)
	var here := Nav.tile_of(_me().global_position)
	for r in range(3, 12):
		for dx in range(-r, r + 1):
			if at.x < 0 and range(9).all(func(k): return g.homes.why_not("fence_oak", here + Vector2i(dx + k % 3, r + k / 3)) == ""):
				at = here + Vector2i(dx, r)
	if me == 0:
		Net.command(["test_oak", at.x, at.y])
		await _rest(30)
		Net.command(["test_gate", at.x + 1, at.y])
	await _rest(60)
	var up: Array = g.homes.things.values().filter(func(t): return str(t["id"]) in ["fence_oak", "gate_oak"])
	_says(up.size() == 3 and up.any(func(t): return int(t.get("v", 0)) == 1), "a fence and its gate, open")
