extends "res://tests/online_highlands.gd"
## Two copies of the game in the same Hollowoak Forest over the network, fighting its enemies together and apart (30 December
## 2026). The game itself opens no forest online yet (it is the lab's), so this puts one in the Highlands' place in a session:
## what the enemies do, and what they do to people, must be the same on both computers before it is let in. Run as the others are:
##   TEST=online_forest OUT=/tmp/online_forest tests/online_highlands.sh /path/to/godot minutes=6

const FIGHTS := ["stump", "grabbers", "elf", "elves", "stump and roots", "elf and roots", "pack", "stump and elf", "stumps"]


## The forest, with this test's own commands and nothing of the Highlands' that the pretend players ask for.
class Played extends "res://scripts/forest/forest.gd":
	var hook := Callable()
	var room = null

	func net_command(i: int, cmd: Array) -> bool:
		if str(cmd[0]).begins_with("test_"):
			return hook.call(i, cmd)
		return super(i, cmd)


func _make_game(_mode: String) -> void:
	started = Time.get_ticks_msec()
	g = Played.new()
	g.number = seed_ % 1000
	g.hook = _ordered
	g.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	root.add_child(g)
	session.attach(g)
	session.local = PlayerInput.make("script")
	session.local.tools = true
	session.local.using_pad = me == 1
	session.sampling.connect(_watch)
	print("[%s] playing as player %d in forest %d, %d groups in it" % [role, me + 1, g.number, g.foes.plan.size()])
	started = Time.get_ticks_msec()
	_life()


func _busy() -> bool:
	return _me().is_down or _me().frozen


func _open_now() -> Array:
	return ["station", g.yard.stations.screen] if g.yard.open() else []


## At the work yard by the way in: both at its things at once, each in an order of their own, pressing what they like at the
## smelter and the anvil, so what is made and worn must come out the same on both computers.
func _yard() -> void:
	for turn in 2:
		for what in [["chest", "smelter", "anvil", "iron", "chest", "anvil"], ["chest", "iron", "anvil", "bronze", "smelter", "anvil"]][me]:
			if over:
				return
			var k: int = g.ForestYard.THINGS.find_custom(func(it): return it[0] == what)
			await _go((g.yard.at[k] + Vector2(0, 0.7)) * TILE)
			for t in 40:
				await _step()
				session.local.interact_pressed = t == 20
				if g.yard.open():
					break
			_count("used the yard's " + what)
			if what in ["smelter", "anvil"] and not await _fiddle(400):
				_count("NOT OPENED: " + what)


func _life() -> void:
	await _rest(60)
	await _yard()
	var turn := 0
	while not over:
		await _rest(30)                                       # (all of them fallen: nothing more to do but walk about)
		for band: String in FIGHTS:
			if over:
				return
			var i: int = g.foes.plan.find_custom(func(e): return e["band"] == band and not g.foes.fallen.has(g.foes.plan.find(e)))
			if i < 0:
				continue
			turn += 1
			Net.command(["test_equip", Debug.test_weapons()[[2, 22, 12][(turn + me) % 3]]["data"]])
			# (Every third fight the second one stays at the way in: only one there.)
			var there := me == 0 or turn % 3 != 0
			var home: Vector2 = Nav.middle_of(g.foes.nav.nearest_free(Nav.tile_of(g.foes.plan[i]["home"] * TILE) + Vector2i(1 + me * 2, 3), 6))
			await _go(home if there else g.map.spawn * TILE)
			await _rest(180)                                  # (let them do their worst first)
			if there:
				await _clear(func(): return g.foes.all().filter(func(e): return is_instance_valid(e) and not e.dead and e.global_position.distance_to(home) < 700.0).is_empty(), 60 * 14, 700.0)
				_count(band)


## What was done to them is counted by the health, the slowness and the holds that came with it.
func _watch() -> void:
	_off = 0
	_off_most = 0                    # (nobody's own ears yet in the forest: that comes with opening it to two computers)
	super()
	if over or g == null:
		return
	var ills = g.foes.Ills.of(_me())
	for what in [["poisoned", ills.poison > 0.0], ["held", ills.held > 0.0], ["clung to", not ills.clinging.is_empty()], ["mired", ills.mired > 0.0], ["thrown", ills._flight > 0.0]]:
		if what[1] and not _was.get(what[0], false):
			_count(what[0])
		_was[what[0]] = what[1]

var _was := {}
