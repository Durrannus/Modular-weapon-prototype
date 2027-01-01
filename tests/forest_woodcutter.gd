extends SceneTree
## Hollowoak Forest's woodcutter (31 December 2026): his hut grown shut, any axe chops him out, the roots that come to the noise, how
## he comes out, what he asks for, the pair to try in the lab's forest, what Mossweave Boots do, what the world keeps; and in
## the Highlands the room he moves into (never Pip's) and the recipe he teaches there.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_woodcutter.gd        ("-- only=forest" or "only=base")

const Forest := preload("res://scripts/forest/forest.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const Woodcutter := preload("res://scripts/forest/woodcutter.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Helpers := preload("res://scripts/highlands/helpers.gd")
const Rooms := preload("res://tests/highlands_rooms.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Art := preload("res://scripts/art.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const SteelLesson := preload("res://scripts/forest/steel_lesson.gd")
const TILE := 32.0
const LANDS := [1, 2, 3, 7, 77, 412]

var failed := 0
var g
var p
var his


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	if only != "base":
		await _forest()
	if only != "forest":
		await _base()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func _forest() -> void:
	_things()
	for n in LANDS:
		_land(n)
	await _open()
	await _knock()
	await _chopped()
	await _comes_out()
	await _asks()
	await _boots()
	_kept()
	await _again()
	await _every_axe()


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _open(told := {}) -> void:
	if g != null:
		g.queue_free()
		await _frames(2)
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script")]
	root.add_child(g)
	await _frames(10)
	g.foes.plan = g.foes.plan.filter(func(q): return q["what"] == "grabbers" and q["site"] == "woodcutter")      # (only who comes to him)
	p = g.players[0]
	his = g.woodcutter
	g.tools.hands[0].belt["axe"] = "iron"      # (made at the anvil, or taken from the yard's rack)


func _put(at: Vector2) -> void:
	p.global_position = at * TILE
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.rig.snap()
	g.land.jumped()
	g.solid.settle()
	await _frames(3)


func _press() -> void:
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await physics_frame


func _hear() -> Array:
	var said: Array = g.ui.lines.duplicate()
	for n in 60:
		if not g.ui.busy():
			break
		await _press()
	await _frames(2)
	return said


func _prompts() -> Array:
	return g.ui.prompts.map(func(q): return q["text"])


func _things() -> void:
	check("Mossweave Boots have a name, a line, a picture, and are carried one to a place", Bag.name_of(Woodcutter.BOOTS) == "Mossweave Boots" and Bag.text_of(Woodcutter.BOOTS) != ""
		and Bag.stack_of(Woodcutter.BOOTS) == 1 and Art.texture("items/mossweave_boots_icon.png") != null and ItemArt.size("item_mossweave_boots") == Vector2(16, 16) and ItemArt.size("drop_mossweave_boots") == Vector2(12, 12))
	check("they are boots, and no faster", Wares.is_boots(Woodcutter.BOOTS) and Wares.pace_of(Woodcutter.BOOTS) == 0.0 and Wares.MOSSWEAVE == Woodcutter.BOOTS)
	var book: Dictionary = Art.json("forest/trees.json")["pieces"]
	check("the hut stands the same, shut, half cut and open", ["hut_wood_half", "hut_wood_open"].all(func(n):
		return ["foot", "solid", "feet", "door"].all(func(k): return book[n][k] == book["hut_wood"][k]) and book[n]["rect"].slice(2) == book["hut_wood"]["rect"].slice(2)))


func _land(n: int) -> void:
	var map = ForestGen.make(n)
	var huts: Array = map.stood.filter(func(t): return t["piece"] == "hut_wood")
	var ok: bool = huts.size() == 1 and not huts[0]["flip"]
	var free := 0
	for off: Vector2 in Woodcutter.STANDS:
		var at: Vector2 = huts[0]["at"] + off if ok else Vector2.ZERO
		free += 1 if map.walkable(floori(at.x), floori(at.y)) else 0
	check("forest %d: one hut, and room for him to stand before it (%d of %d places)" % [n, free, Woodcutter.STANDS.size()], ok and free >= 3)


func _knock() -> void:
	check("nobody is seen, and nothing is asked of you, before you have been there", not his.him.visible and his.aim() == "" and his.world_data()["woodcutter"]["kept"].is_empty())
	await _put(his.hut["at"] + Vector2(-0.4, 1.1))
	check("his door can be knocked on (%s)" % [_prompts()], _prompts().has("Knock"))
	await _press()
	check("somebody answers, with no face to see", g.ui.busy() and g.ui.speaker == Woodcutter.INSIDE and g.ui.portrait == "")
	check("he says it in two lines", (await _hear()) == Woodcutter.KNOCK)
	await _frames(3)
	check("once is enough (%s), and there is something to do: %s" % [_prompts(), his.aim()], not _prompts().has("Knock") and his.aim() != "")


## Swings until `when`, at most `most` blows: how many it took.
func _swing(most: int, when: Callable) -> int:
	g.tools.hold_tool(0, "axe")
	p.input.stick_aim = Vector2.UP
	p.aim_dir = Vector2.UP
	var n := 0
	while n < most and not when.call():
		var was: float = his.chops
		p.input.attack_held = true
		for i in 200:
			await physics_frame
			if his.chops > was:
				n += 1
				break
	p.input.attack_held = false
	return n


func _roots() -> int:
	return g.foes.packs[his.group].living().size() if his.group >= 0 and g.foes.packs.has(his.group) else 0


func _chopped() -> void:
	p.max_hp = 9000.0
	p.hp = 9000.0
	var n := await _swing(8, func(): return his.sent > 0)
	var far: Array = g.foes.packs[his.group].living().map(func(e): return e.global_position.distance_to(p.global_position) / TILE)
	check("the noise brings %d root grabbers after %d blows, from %.0f tiles off and more" % [_roots(), n, far.min()], _roots() == int(Woodcutter.FIRST) and n == 2 and far.min() > 7.0)
	check("a line says so", g.ui.hint == Woodcutter.HEARD)
	n += await _swing(8, func(): return his.kept.has("half"))
	check("half done, a root is out of the way, more of them come (%d now)" % _roots(), his.hut["piece"] == "hut_wood_half" and his._left[0].visible and _roots() == int(Woodcutter.FIRST) + int(Woodcutter.THEN))
	check("the hut on the screen is the new one", g.land.node_of(his.hut) != null and g.land.node_of(his.hut).get_meta("piece") == "hut_wood_half")
	n += await _swing(12, func(): return his.kept.has("free"))
	check("eight swings of an iron axe cut him free (%d), and the door stands open" % n, n == 8 and his.hut["piece"] == "hut_wood_open" and his._left[1].visible and not his._left[0].visible)
	var near := false
	for i in 600:
		await physics_frame
		near = near or g.foes.packs[his.group].living().any(func(e): return e.global_position.distance_to(p.global_position) < 2.0 * TILE)
	check("they get to you", near)


func _comes_out() -> void:
	check("he looks out, and stays in his door while they are about (%.2f)" % his.out, his.him.visible and his.out <= Woodcutter.WAITS and his.him.modulate.r < 0.5 and not his.waits())
	for e in g.foes.packs[his.group].living():
		e._die()
	await _put(his.hut["at"] + Vector2(-0.4, 5.0))
	var seen := {}
	var light := []
	var before := true
	for i in 420:
		await physics_frame
		seen[his.him.anim] = true
		light.append(his.him.modulate.r)
		before = before and his.him.position.y > g.land.node_of(his.hut).position.y
	check("in his doorway he is seen, before the hut and not behind it", before and his.him.ahead == 0.0)
	check("they are gone: he shades his eyes, steps out and comes into the light", seen.has("step_out") and seen.has("walk_down") and light[0] < 0.5 and light[-1] == 1.0 and his.waits())
	check("then he stands where nobody stood, and nobody walks through him", his._feet().distance_to(his._spot()) < 0.01 and not his.body.disabled and g.map.walkable(floori(his._spot().x), floori(his._spot().y)))
	check("no more of them come", _roots() == 0 and his.sent == 2)


func _asks() -> void:
	await _put(his._feet() + Vector2(0, 1.4))
	check("he can be spoken to (%s)" % [_prompts()], _prompts().has("Talk to the woodcutter"))
	await _press()
	check("he asks for a room, by his own face", g.ui.speaker == Woodcutter.NAME and g.ui.portrait == Woodcutter.FACE and (await _hear()) == Woodcutter.OUT)
	check("the lab says what is not there (%s)" % g.ui.hint, g.ui.hint == Woodcutter.LAB and his.aim() == "")
	await _frames(20)
	await _press()
	var bag = g.tools.bag_of(0)
	var given := func(): return [Woodcutter.BOOTS, "iron_hoe", "watering_can"].all(func(id): return bag.count(id) == 1)
	check("spoken to again, he gives you a pair, a hoe and a can to try", (await _hear()) == Woodcutter.TO_TRY and given.call())
	check("... and his shop opens, and the forest waits", his.shop.is_open and paused and his.shop.line == Woodcutter.GREETINGS[0])
	his.shop.close()
	await _frames(20)
	await _press()
	check("one of each is enough: his shop at once, and he says something else", not g.ui.busy() and his.shop.is_open and given.call() and his.shop.line == Woodcutter.GREETINGS[1])
	await _shop()


func _shop() -> void:
	var shop = his.shop
	for k in 20:
		await process_frame
	check("he sells three saplings, and there is one tab", shop.items() == ["pine_sapling", "rowan_sapling", "oak_sapling"] and shop.pages().size() == 1 and shop.rects.size() == 3 and shop.prompts().size() == 2)
	check("none of them waits for anything", shop.items().all(func(id): return not shop.locked(id) and shop.gift_of(id) == ""))
	var purse = g.purse.purses[0]
	purse["coins"] = 18
	shop.confirm()
	shop.row = 2
	shop.confirm()
	check("a pine for 6, an oak for 10", g.tools.bag_of(0).count("pine_sapling") == 1 and g.tools.bag_of(0).count("oak_sapling") == 1 and purse["coins"] == 2)
	shop.confirm()
	check("too few coins: he says so", g.tools.bag_of(0).count("oak_sapling") == 1 and shop.note == "That is 10 coins. You have 2.")
	check("nothing he doesn't have", his.buy(0, "foxglove_seed") != "" and his.buy(4, "oak_sapling") != "")
	shop.close()
	await _frames(20)


func _boots() -> void:
	await _frames(3)
	var ills = Ills.of(p)
	check("the boots are known to be on", ills.mossy)
	ills.mired = 2.0
	var with: float = ills.pace()
	g.tools.bag_of(0).take(Woodcutter.BOOTS, 1)
	await physics_frame
	ills.mired = 2.0
	var without: float = ills.pace()
	check("in the bog they halve what it takes off your pace (%.2f, not %.2f)" % [with, without], is_equal_approx(1.0 - with, (1.0 - without) * 0.5) and without < 0.6)
	ills.clear()


func _kept() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(his.world_data()))
	var other := Woodcutter.new()
	other.set_world_data(d)
	check("what was read is given back as it was, without ever being set up", JSON.stringify(other.world_data()) == JSON.stringify(his.world_data()))
	for bad in [null, [], {"woodcutter": 4}, {"woodcutter": {"kept": "x", "stands": "y", "bed": null}}, {"woodcutter": {"kept": ["free", "nonsense", 3], "stands": 99}}]:
		other.set_world_data(bad)
	check("nonsense in a save does no harm", other.kept.keys() == ["free"] and other.stands == Woodcutter.STANDS.size() - 1 and other.bed == -1)
	other.free()


## A world opened again: him where he was; or a hut half cut.
func _again() -> void:
	var told: Dictionary = his.world_data()
	for what in [[told, "hut_wood_open"], [{"woodcutter": {"kept": ["heard", "half"], "stands": 0, "bed": -1}}, "hut_wood_half"]]:
		if g != null:
			g.queue_free()
			await _frames(2)
			g = null
		var map = ForestGen.make(1)
		var one := Woodcutter.new()
		one.set_world_data(what[0])
		one.map = map
		one.world = Node2D.new()
		one.land = Land.new()
		one.tools = Taker.new()
		one.setup()
		one.players = []
		one.tick(0.1)
		check("opened again: %s" % what[1], one.hut["piece"] == what[1] and one.him.visible == (what[1] == "hut_wood_open") and one.waits() == (what[1] == "hut_wood_open")
			and (one.waits() or one.chops == Woodcutter.BLOWS * 0.5 and one.sent == 2))
		one.world.free()
		one.free()


class Land:
	func restand(_t) -> void:
		pass

	func node_of(_t):
		return null


class Taker:
	var extras: Array = []


## Any axe does it, a poor one takes longer.
func _every_axe() -> void:
	var took := []
	for make in ["basic", "tin", "copper", "bronze"]:
		took.append(ceili(Woodcutter.BLOWS / (float(Tools.POWER[make]) * 2.0)))
	check("a basic, a tin, a copper and a bronze axe take %s swings" % [took], took == [32, 22, 16, 11])
	Forest.ForestFoes.ON = 0
	Woodcutter.FIRST = 0
	Woodcutter.THEN = 0
	await _open()
	await _put(his.hut["at"] + Vector2(-0.4, 1.1))
	g.tools.hands[0].belt["axe"] = "basic"
	var n := await _swing(40, func(): return his.kept.has("free"))
	check("the basic one really does (%d swings)" % n, his.kept.has("free") and absi(n - 32) <= 4)
	Woodcutter.FIRST = 3
	Woodcutter.THEN = 4


# --- At the base, in the Highlands -------------------------------------------------------------------------------------------------------

class Forests:                           # what he needs of a forest's map
	var stood: Array
	var floor_of

	func walkable(x: int, y: int) -> bool:
		return floor_of.walkable(x, y)


func _base() -> void:
	if g != null:
		g.queue_free()
		await _frames(2)
	Build.TEST_STATIONS = 0
	Painter.load_kit()
	var help = Rooms.new()                   # (its `_site`, `_walls` and `_furnish`: how a room is built there)
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(6)
	p = g.player
	var folk = g.folk
	var b = g.homes
	folk.pip = 3
	folk._show()
	var hut: Vector2i = help._site(g, 12, 9)
	his = Woodcutter.new()
	his.map = Forests.new()
	his.map.floor_of = g.map
	his.map.stood = [{"piece": "hut_wood", "at": Vector2(hut) + Vector2(6, 4), "flip": false}]
	his.land = Land.new()
	his.game = g
	his.world = g.world
	his.players = g.players
	his.tools = g.tools
	his.ui = g.ui
	his.loot = g.loot
	his.homes = b
	his.set_world_data({"woodcutter": {"kept": ["heard", "half", "free"], "stands": 0, "bed": -1}})
	g.add_child(his)
	his.setup()
	physics_frame.connect(_his_tick)
	await _frames(5)
	check("cut free, he waits before his hut", his.waits() and his.him.visible and his._feet() == his._spot())
	his.talk(0)
	check("he asks for a room", (await _hear()) == Woodcutter.OUT and his.aim() != "")
	his.talk(0)
	check("and says what makes one", (await _hear()) == [Woodcutter.NO_ROOM])
	check("nobody knows how his boots are made", not g.stations.all_keys("workbench", 0).has("mossweave_boots"))
	# The first room is Pip's: he looks first.
	var one: Vector2i = help._site(g, 9, 10, hut)
	var door: Vector2i = help._walls(g, one)
	help._furnish(g, one, [])
	await _frames(3)
	his.talk(0)
	check("a room without its door: he sees it coming on", (await _hear()) == [Woodcutter.LACKS % "rock or joined walls all round and a wooden door"])
	b.put("door_wood", door, LandMap.NOWHERE, 0, -1, true)
	await _frames(100)
	var pips: int = folk.room_bed
	check("the first room is Pip's, and the woodcutter leaves it to him", pips >= 0 and his.bed < 0 and b.lived_in == {pips: "Pip"})
	# The second is his.
	var two := Vector2i(-1, -1)
	var cave: Vector2i = g.map.spawn
	for off: Vector2i in [Vector2i.ZERO, Vector2i(80, 0), Vector2i(-80, 0), Vector2i(0, 80), Vector2i(0, -80), Vector2i(-120, 60), Vector2i(120, 60)]:
		if two == Vector2i(-1, -1):
			g.map.spawn = cave + off         # (`_site` looks round there)
			two = help._site(g, 9, 10, one)
	g.map.spawn = cave
	b.put("door_wood", help._walls(g, two), LandMap.NOWHERE, 0, -1, true)
	help._furnish(g, two, [])
	await _frames(20)
	check("the second (%s, the first %s) is his" % [two, one], his.bed == Build.key(two + Vector2i(6, 1)) and folk.room_bed == pips and g.loot.said == Woodcutter.ROOM_DONE and his._moving > 0.0)
	await _frames(100)
	check("he stands in it, where nothing can be built, and nobody else sleeps in his bed", Rect2i(two, Vector2i(8, 8)).has_point(his.room) and b.standers.size() == 2 and b.standers[b.key(his.room)] == Woodcutter.NAME
		and b.lived_in == {pips: "Pip", his.bed: Woodcutter.NAME} and his.him.position.distance_to(his._feet() * TILE) < 20.0)
	his.talk(0)
	check("there he teaches his boots and the can", (await _hear()) == Woodcutter.TEACHES and g.loot.knows(0, "mossweave") and g.loot.knows(0, "watering_can") and g.loot.said == Woodcutter.TAUGHT)
	check("... hands over his hoe, and opens his shop", g.tools.bag_of(0).count("iron_hoe") == 1 and his.shop.is_open)
	his.shop.close()
	await _frames(5)
	g.tools.bag_of(0).take("iron_hoe", 1)
	his.talk(0)
	check("lost it? He has another", (await _hear()) == Woodcutter.HOE_TOO and g.tools.bag_of(0).count("iron_hoe") == 1 and his.shop.is_open)
	his.shop.close()
	await _frames(5)
	check("the anvil has the can now", g.stations.keys_for("anvil", 0).has("watering_can"))
	check("the workbench has them now, before you have seen a bog", g.stations.keys_for("workbench", 0).has("mossweave_boots"))
	await _makes()
	_saved_there()
	await _spoiled(two, pips)
	physics_frame.disconnect(_his_tick)
	help.free()


func _his_tick() -> void:
	his.tick(1.0 / 60.0)


func _makes() -> void:
	var needs: Dictionary = g.stations.needs_of("mossweave_boots")
	check("made from hide, moor moss and bog myrtle (%s)" % [needs], needs.keys().all(func(id): return Bag.name_of(id) != "") and needs.size() == 3)
	var up := false      # (this land has none by the cave: one is put up)
	for r in range(2, 14):
		for dx in range(-r, r + 1):
			up = up or g.homes.put("workbench", Vector2i((p.global_position / TILE).floor()) + Vector2i(dx, r)) == ""
	await _frames(3)
	var spot: Dictionary = g.stations.spot_of("workbench")
	var bench: int = g.stations.place_of(spot["tile"])
	var stood: Vector2 = p.global_position
	p.global_position = (spot["foot"] as Vector2) * Art.PIXEL + Vector2(0, 26)
	g.stations.screen.kind = "workbench"
	g.stations.screen.place = bench
	var plain: Array = g.stations.screen.card_of("mossweave_boots")["needs"]
	check("a plain workbench shows them with the better one's picture first (%s)" % [plain], plain[0] == ["workbench_2", 1] and plain.size() == 4 and g.stations.screen.mark_of("mossweave_boots")[0] == "not here"
		and g.stations.make(0, "mossweave_boots", bench) == "You need a better workbench first.")
	g.stations.better(bench, "workbench_2")
	check("not without them", g.stations.make(0, "mossweave_boots", bench) != "")
	for id in needs:
		g.tools.bag_of(0).add(id, needs[id])
	check("with them, a pair is made", g.stations.make(0, "mossweave_boots", bench) == "" and g.tools.bag_of(0).count("mossweave_boots") == 1)
	await _shows_steel()
	p.global_position = stood
	check("worn, they are the pair on your feet, and you are no faster", g.gear.boots_on(0, "mossweave_boots") and g.gear.boots_of(0) == "mossweave_boots" and is_equal_approx(g.gear.pace(p), 1.0))
	var purse: Dictionary = g.loot.purse_data(0)
	g.loot.purses[0].learned = []
	g.loot.set_purse_data(0, purse)
	check("what he taught is in the character's save", g.loot.knows(0, "mossweave") and g.loot.knows(0, "watering_can"))


## Steel tools are his to teach: with the first steel bar in your pack he does it as you talk to him, and gives it back.
func _shows_steel() -> void:
	his.talk(0)
	check("without a steel bar he only opens his shop", his.shop.is_open and not g.loot.knows(0, "steel_axe") and not his.kept.has("steel"))
	his.shop.close()
	await _frames(5)
	g.tools.bag_of(0).add("steel_bar", 1)
	his.talk(0)
	check("with one he shows how steel tools are made, and gives it back", (await _hear()) == SteelLesson.SAYS and g.loot.knows(0, "steel_tools") and g.loot.said == SteelLesson.TAUGHT and g.tools.bag_of(0).count("steel_bar") == 1 and his.kept.has("steel"))
	g.tools.bag_of(0).take("steel_bar", 1)
	check("the anvil lists them, before it is a better one", g.stations.keys_for("anvil", 0).has("steel_axe") and g.stations.short_of("steel_axe", 1) == "anvil_2")
	his.talk(0)
	check("after that it is his shop again", his.shop.is_open)
	his.shop.close()
	await _frames(5)


## A world opened again with him in his room, and Pip without one: Pip does not take it.
func _saved_there() -> void:
	var told: Dictionary = JSON.parse_string(JSON.stringify(his.world_data()))
	var other := Woodcutter.new()
	other.set_world_data(told)
	check("the world keeps where he lives", other.bed == his.bed and other.kept.keys() == his.kept.keys())
	other.free()
	var rooms: Array = Helpers.rooms(g.homes, "pip")
	var free: Dictionary = Helpers.home(rooms, -1, Helpers.taken(g.homes, "Pip"))
	check("his room is no room for Pip", rooms.size() == 2 and not (free.get("tiles", {}) as Dictionary).has(his.bed))
	check("nor Pip's for him, even before Pip has looked round", Helpers.taken(g.homes, Woodcutter.NAME, g).has(g.folk.room_bed))


func _spoiled(two: Vector2i, pips: int) -> void:
	var b = g.homes
	var k := Build.key(two + Vector2i(3, 2))
	b.take_down({"what": "thing", "k": int(b.taken.get(k, k)), "tile": two + Vector2i(3, 2)})
	await _frames(5)
	his.talk(0)
	check("without its table he says so, over his counter, and stays", his.shop.is_open and his.shop.line == Woodcutter.BROKEN % "a table" and his.bed >= 0)
	his.shop.close()
	b.take_down({"what": "thing", "k": his.bed, "tile": b.tile_at(his.bed)})
	await _frames(120)
	check("without his bed he goes back to his hut, and Pip stays where he is", his.bed < 0 and his._feet() == his._spot() and b.lived_in == {pips: "Pip"} and b.standers.size() == 1 and g.folk.room_bed == pips)
