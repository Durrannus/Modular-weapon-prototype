extends "res://tests/online_highlands.gd"
## Two copies of the game in the same Hollowoak Forest over the network, fighting its enemies together and apart (30 December
## 2026). The game itself opens no forest online yet (it is the lab's), so this puts one in the Highlands' place in a session:
## what the enemies do, and what they do to people, must be the same on both computers before it is let in. Run as the others are:
##   TEST=online_forest OUT=/tmp/online_forest tests/online_highlands.sh /path/to/godot minutes=6

const FIGHTS := ["stump", "grabbers", "elf", "elves", "stump and roots", "elf and roots", "pack", "stump and elf", "stumps"]


const Herbalist := preload("res://scripts/forest/herbalist.gd")


## The forest, with this test's own commands and nothing of the Highlands' that the pretend players ask for.
class Played extends "res://scripts/forest/forest.gd":
	var hook := Callable()
	var room = null

	func net_command(i: int, cmd: Array) -> bool:
		if str(cmd[0]).begins_with("test_"):
			return hook.call(i, cmd)
		return super(i, cmd)


func _ordered(i: int, cmd: Array) -> bool:
	if str(cmd[0]) != "test_poison":
		return super(i, cmd)
	g.foes.Ills.of(g.players[i]).poisoned(g.players[i])
	return true


func _make_game(_mode: String) -> void:
	started = Time.get_ticks_msec()
	g = Played.new()
	g.number = seed_ % 1000
	g.hook = _ordered
	g.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	root.add_child(g)
	session.attach(g)
	session.local = PlayerInput.make("script") if me == 0 else Held.new()
	session.local.tools = true
	session.local.using_pad = me == 1
	session.sampling.connect(_watch)
	print("[%s] playing as player %d in forest %d, %d groups in it" % [role, me + 1, g.number, g.foes.plan.size()])
	started = Time.get_ticks_msec()
	_life()


## (Nobody is kept by the opening here.)
func _up() -> void:
	pass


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
	await _favour()
	await _hut()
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


## The herbalist's favour, by the two of them (31 December): the first one asks what is wrong; the second, who has heard none of
## it, takes the satchel out of the hideout and brings it. Then her shop is open to both, each at their own screen, and what
## they buy there works.
func _favour() -> void:
	var her = g.herbalist
	var beside: Vector2 = (her.plan["stands"] + Vector2(-1.2 + 1.6 * me, 1.4)) * TILE
	await _go(beside)
	if me == 0:
		await _press(func(): return her.speaking)
		await _rest(3)
		_say_if(her.speaking and _me().frozen, "she did not speak to the one who asked")
		await _press(func(): return not her.speaking)
		_count("asked")
	else:
		await _until(func(): return her.speaking, 600)
		_say_if(not _me().frozen, "what is said to a friend holds the other one too")
		await _until(func(): return her.kept.has("asked") and not her.speaking, 900)
	_say_if(her.marks().size() == 1, "the ring is not on both maps")
	if me == 1:
		for tries in 6:                                      # (three elves are about it)
			await _go((her.plan["lies"] + Vector2(0.5, 1.3)) * TILE)
			await _press(func(): return her.holds(1) or _busy())
			if over or her.holds(1):
				break
			await _rest(240)
		_say_if(her.holds(1), "the satchel could not be taken")
		await _go(beside)
		await _press(func(): return her.kept.has("done"))
		_say_if(not her.holds(1) and not her.holds(0), "somebody still has the satchel")
		await _press(func(): return her.shop.is_open)
	else:
		await _until(func(): return her.kept.has("done") and not her.speaking, 60 * 60)
		await _rest(60)
		_say_if(not her.shop.is_open, "a friend's shop opened here")
		await _press(func(): return her.shop.is_open)
	_say_if(her.shop.is_open and her.shop.who == me, "her shop did not open")
	await _rest(20)
	for k in 3:
		her.shop.row = [0, 0, 2 + me][k]
		her.shop.confirm()
		await _rest(15 if k > 0 else 2)                         # (the second press comes while the first is still on its way)
	_say_if(g.tools.bag_of(me).count(Herbalist.CURE) == 2 and g.purse.purses[me]["coins"] < 100, "what was bought is not there: %s" % str(g.tools.bag_of(me).slots))
	her.shop.close()
	_count("bought", 3)
	await _rest(40)
	Net.command(["test_poison"])
	await _until(func(): return g.foes.Ills.of(_me()).poison > 0.0, 60)
	await _step()
	session.local.slot_pick = g.tools.FIRST_ITEM + g.tools.hands[me].items.find(Herbalist.CURE)
	await _rest(20)
	for k in 60:
		await _step()
		session.local.attack_pressed = k % 20 == 5
	_say_if(g.foes.Ills.of(_me()).proof > 0.0 and g.tools.bag_of(me).count(Herbalist.CURE) == 1, "the cure was not drunk")
	_count("cured")
	await _until(func(): return range(2).all(func(i): return g.tools.bag_of(i).count(Herbalist.CURE) == 1), 60 * 40)


## The woodcutter, chopped out by the two of them: the first one knocks, both cut, each fights what comes to the noise, and he
## stays in his door until it is quiet. Both talk to him, and each gets a pair of his boots of their own.
func _hut() -> void:
	var him = g.woodcutter
	var foot: Vector2 = him.hut["at"]
	var before := (foot + Vector2(-1.3 + 2.2 * me, 0.9)) * TILE
	await _go(before)
	if me == 0:
		await _press(func(): return him.speaking)
		await _press(func(): return not him.speaking)
	else:
		await _until(func(): return him.kept.has("heard") and not him.speaking, 1500)
	_say_if(him.kept.has("heard"), "nobody answered the knock")
	var root_near := func(): return g.foes.all().any(func(e): return is_instance_valid(e) and not e.dead and e.global_position.distance_to(_me().global_position) < 200.0)
	for tries in 40:
		if over or him.kept.has("free"):
			break
		if root_near.call():
			await _clear(func(): return not root_near.call(), 60 * 12, 260.0)
			await _go(before)
		if await _tool("axe"):
			await _work((foot + Vector2(-0.6 + 0.9 * me, -0.4)) * TILE, func(): return him.kept.has("free") or root_near.call(), 240)
	_say_if(him.kept.has("free") and him.sent == 2, "he was not chopped out, or no roots came")
	_count("chopped out")
	await _clear(func(): return him.waits() or not him._roots_near(), 60 * 40, 500.0)
	await _until(func(): return him.waits(), 60 * 20)
	_say_if(him.waits(), "he did not come out")
	await _go(him._feet() * TILE + Vector2(-26 + 52 * me, 22))
	if me == 0:
		await _press(func(): return him.kept.has("asked"))
		await _press(func(): return not him.speaking)
	else:
		await _until(func(): return him.kept.has("asked") and not him.speaking, 1500)
	await _rest(20 + 200 * me)
	await _press(func(): return g.tools.bag_of(me).count("mossweave_boots") == 1)
	await _press(func(): return not him.speaking or _me().frozen == false)
	_say_if(g.tools.bag_of(me).count("mossweave_boots") == 1, "he gave no boots")
	await _until(func(): return range(2).all(func(i): return g.tools.bag_of(i).count("mossweave_boots") == 1), 60 * 40)
	_say_if(range(2).all(func(i): return g.tools.bag_of(i).count("mossweave_boots") == 1), "not both of them have a pair")
	_count("boots")
	# (Another press opens his shop: shut, or they stand in it through every fight that follows, as they did until version 181.)
	if him.shop.is_open:
		him.shop.close()
	await _rest(20)


func _until(so: Callable, most: int) -> void:
	for k in most:
		if over or so.call():
			return
		await _step()


func _say_if(ok: bool, what: String) -> void:
	if not ok and not over:
		print("FAIL: %s (player %d, tick %d)" % [what, me + 1, session.tick])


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
