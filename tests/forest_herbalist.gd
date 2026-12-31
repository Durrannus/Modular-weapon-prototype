extends SceneTree
## Hollowoak Forest's herbalist (31 December 2026): what every land's favour is like (her ring, the elves' steps, the guards), the
## favour from her first word to her shop, the satchel that can't be lost, the poison cure, and what the world keeps of it.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_herbalist.gd

const Forest := preload("res://scripts/forest/forest.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const FoePlan := preload("res://scripts/forest/foes/forest_plan.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const FarmPlants := preload("res://scripts/highlands/farm_plants.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Art := preload("res://scripts/art.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const TILE := 32.0
const LANDS := [1, 2, 3, 7, 77, 412]

var failed := 0
var g
var p
var her


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for n in LANDS:
		_land(n)
	Forest.ForestFoes.ON = 0
	await _open()
	_things()
	await _asks()
	await _looked_for()
	await _taken()
	await _never_lost()
	await _brought()
	await _shop()
	await _grow()
	await _cure()
	_kept()
	await _open()
	await _found_first()
	Forest.ForestFoes.ON = 1
	await _open()
	await _guarded()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## A forest of its own, one player in it.
func _open() -> void:
	if g != null:
		g.queue_free()
		await _frames(2)
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script")]
	root.add_child(g)
	await _frames(10)
	p = g.players[0]
	her = g.herbalist


func _put(at: Vector2) -> void:
	p.global_position = at * TILE
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.solid.settle()
	await _frames(3)


func _press(how := "key") -> void:
	p.input.using_pad = how == "pad"
	if how == "pad":
		p.input.dash_pressed = true
	else:
		p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	p.input.dash_pressed = false
	await physics_frame


## Presses until she has said it all: how many lines there were.
func _hear() -> Array:
	var said: Array = g.ui.lines.duplicate()
	for n in 40:
		if not g.ui.busy():
			break
		await _press()
	await _frames(2)
	return said


func _prompts() -> Array:
	return g.ui.prompts.map(func(q): return q["text"])


# --- What each land has ------------------------------------------------------------------------------------------------------

func _land(n: int) -> void:
	var map = ForestGen.make(n)
	var its := HerbPlan.make(map)
	var say := "forest %d: " % n
	check(say + "a favour in it, the same each time", not its.is_empty() and var_to_str(its) == var_to_str(HerbPlan.make(map)))
	if its.is_empty():
		return
	var open := func(at: Vector2) -> bool: return map.walkable(floori(at.x), floori(at.y))
	check(say + "she stands in the open, and room beside her", open.call(its["stands"]) and [Vector2(0, 1.2), Vector2(-1.4, 0)].any(func(o): return open.call(its["stands"] + o)))
	check(say + "the satchel lies in the open, and room beside it", open.call(its["lies"]) and [Vector2(0, 1.2), Vector2(-1.2, 0), Vector2(1.2, 0)].any(func(o): return open.call(its["lies"] + o)))
	var ring: Dictionary = its["ring"]
	var off: float = its["lies"].distance_to(ring["at"])
	check(say + "it lies well inside her ring (%.1f of %.0f) and not in its middle" % [off, ring["r"]], off < ring["r"] - 3.0 and off > 3.0)
	check(say + "the ring lies on the forest", Rect2(map.region).encloses(Rect2(ring["at"], Vector2.ZERO).grow(ring["r"])))
	var trails: Array = its["trails"]
	check(say + "steps at her door and at least one trail home", trails.size() >= 2 and trails[0].size() >= 10 and trails[1].size() >= 26)
	check(say + "every step and sprig is in the open", trails.all(func(t): return t.all(func(s): return open.call(s["at"]))) and its["sprigs"].all(func(s): return open.call(s["at"])))
	var strong: Array = trails[1].map(func(s): return s["strong"])
	check(say + "no two steps alike: from %.2f to %.2f" % [strong.min(), strong.max()], strong.max() - strong.min() > 0.25 and strong.max() > 0.6 and strong.max() <= 1.0)
	check(say + "the first begins at her door", trails[0][0]["at"].distance_to(HerbPlan.place(map, "herbalist")["door"]) < 4.0)
	check(say + "the last of them comes to the satchel", trails.slice(1, 2).all(func(t): return t.any(func(s): return s["at"].distance_to(its["lies"]) < 4.5)))
	var gaps: Array = trails.slice(1).map(func(t): return _widest(t))
	check(say + "nobody loses them: the widest gap is %.1f tiles" % gaps.max(), gaps.max() < 3.2)
	var plan := FoePlan.make(map)
	FoePlan.GUARDS = 0
	var bare := FoePlan.make(map)
	FoePlan.GUARDS = 3
	var guards: Array = plan.filter(func(e): return e["band"] == "guards")
	check(say + "three elves guard it, at the hideout", guards.size() == 1 and guards[0]["members"].size() == 3 and guards[0]["home"].distance_to(its["lies"]) < 4.0)
	check(say + "... and everybody else is who they were", var_to_str(bare.map(func(e): return [e["home"], e["members"]])) == var_to_str(plan.slice(0, -1).map(func(e): return [e["home"], e["members"]])))


## The most tiles from any step that shows well to the next one further on (they lie in the order they were walked).
static func _widest(trail: Array) -> float:
	var clear := trail.filter(func(s): return s["strong"] > 0.4)
	var most := 0.0
	for i in clear.size() - 1:
		var near := INF
		for j in range(i + 1, clear.size()):
			near = minf(near, clear[i]["at"].distance_to(clear[j]["at"]))
		most = maxf(most, near)
	return most


# --- The things themselves ---------------------------------------------------------------------------------------------------

func _things() -> void:
	for id in [Herbalist.SATCHEL, Herbalist.CURE]:
		check("%s has a name, a line and its pictures" % id, Bag.name_of(id) != id and Bag.text_of(id) != "" and ItemArt.icon(id) != null and ItemArt.size("item_" + id) == Vector2(16, 16) and ItemArt.size("drop_" + id) == Vector2(12, 12))
	check("the satchel is a quest thing with a slot to itself", Bag.is_boss(Herbalist.SATCHEL) and Bag.stack_of(Herbalist.SATCHEL) == 1)
	check("the cure goes on the bar and stacks as a potion does", Herbalist.CURE in Tools.USABLE and Bag.stack_of(Herbalist.CURE) == Bag.POTIONS)
	var folk: Dictionary = Art.json("forest/folk/folk.json")["actors"]["herbalist"]
	check("her strips stand and talk", folk["strips"].has("idle") and folk["strips"].has("talk") and Art.texture(Herbalist.FACE).get_size() == Vector2(64, 64))


# --- The favour ----------------------------------------------------------------------------------------------------------------

func _asks() -> void:
	check("nothing on the map and no quest before she is met", her.marks().is_empty() and her.aim() == "")
	check("the hideout is not named on the map", not g.charts.pins().any(func(q): return q["id"] == "hideout"))
	check("she sees to her pot while nobody is near", her.her.anim == "idle_side")
	await _put(her.plan["stands"] + Vector2(0, 1.4))
	check("beside her: her prompt, and she turns from her pot", _prompts() == ["Talk to the herbalist"] and her.her.anim == "turn")
	await _press()
	check("she speaks, and you stand still for it", g.ui.talking() and p.frozen and g.ui.speaker == Herbalist.NAME)
	var from: Vector2 = p.global_position
	p.input.move = Vector2.RIGHT
	await _frames(20)
	p.input.move = Vector2.ZERO
	check("... you can't walk off", p.global_position.distance_to(from) < 1.0)
	check("... she moves her mouth", her.her.anim == "talk")
	var said := await _hear()
	check("three short lines", said.size() == 3 and said.all(func(l): return l.length() < 110))
	check("you are free again, and the press did nothing else", not p.frozen and not g.ui.busy() and her.her.anim in ["idle", "blink"])
	check("she has drawn a ring on the map", her.marks().size() == 1 and g.charts.pins().any(func(q): return q["id"] == "satchel"))
	check("the quest says so in a few words", her.aim() == "Find the herbalist's satchel")
	await _press()
	said = await _hear()
	check("asked again she says one line", said.size() == 1 and her.shop != null and not her.shop.is_open)


func _looked_for() -> void:
	await _put(her.plan["lies"] + Vector2(-1.0, 12.0))
	await _frames(2)
	check("near it but not there: not found", not her.kept.has("found"))
	await _put(her.plan["lies"] + Vector2(0.4, 1.4))
	await _frames(2)
	check("at the hideout: found, its name is on the map and her ring is gone", her.kept.has("found") and her.marks().is_empty() and g.charts.pins().any(func(q): return q["id"] == "hideout"))


func _taken() -> void:
	check("the satchel lies there to be taken", her.satchel.visible and _prompts() == ["Take the satchel"])
	await _press("pad")
	check("taken with a controller: it is in the inventory", her.holds(0) and g.tools.bag_of(0).count(Herbalist.SATCHEL) == 1)
	check("... and no longer lies there", not her.satchel.visible and _prompts().is_empty())
	check("... the screen says so once, and the quest sends you back", g.ui.hint == "You took the herbalist's satchel." and her.aim() == "Take the herbalist's satchel back")


func _never_lost() -> void:
	var bag = g.tools.bag_of(0)
	bag.take(Herbalist.SATCHEL, 1)
	await _frames(2)
	check("gone from every inventory, it lies in the hideout again", her.satchel.visible and _prompts() == ["Take the satchel"])
	var was: Array = bag.slots.duplicate(true)
	while bag.slots.size() < bag.cap():
		bag.slots.append(["stone", 99])
	await _press()
	check("a full inventory still takes it", her.holds(0))
	bag.slots.assign(was)
	bag.put_back(Herbalist.SATCHEL)


func _brought() -> void:
	await _put(her.plan["stands"] + Vector2(-0.6, 1.4))
	await _press("pad")
	check("brought back: she takes it", not her.holds(0) and her.kept.has("done") and g.ui.talking())
	var said := await _hear()
	check("... thanks you, and hints that there is more to learn", said[0] == Herbalist.THANKS and "more I can teach you" in said[-1])
	check("... and her shop opens", her.shop.is_open and paused)
	check("the quest and the ring are gone", her.aim() == "" and her.marks().is_empty() and not her.satchel.visible)


func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	her.shop._input(e)


func _button(b: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	her.shop._input(e)


func _shop() -> void:
	var shop = her.shop
	for k in 20:
		await process_frame
	check("she sells the cure and the forest's six plants", shop.items() == ["poison_cure", "wood_sorrel", "fiddlehead", "bog_myrtle", "sloe", "coltsfoot", "foxglove"])
	check("two tabs, and only what the buttons do", not shop.buys() and shop.pages().size() == 2 and shop.prompts().size() == 2)
	var purse = g.purse.purses[0]
	purse["coins"] = 40
	_button(JOY_BUTTON_A)
	check("A buys the cure for 15", g.tools.bag_of(0).count("poison_cure") == 1 and purse["coins"] == 25)
	_key(KEY_D)
	_key(KEY_E)
	check("the keys buy the next thing", g.tools.bag_of(0).count("wood_sorrel") == 1 and purse["coins"] == 19)
	_button(JOY_BUTTON_Y)
	_button(JOY_BUTTON_X)
	check("there is nothing to ask and nothing to sell her: the other tab is seeds", not shop.selling and shop.line != "" and shop.page == 1 and shop.items().size() == 19)
	_key(KEY_TAB)
	check("... and back", shop.page == 0 and shop.items()[0] == "poison_cure")
	for k in 3:
		await process_frame
	var fox: Array = shop.rects.filter(func(r): return r[1] == 6)
	check("every ware is drawn", shop.rects.size() == 7 and fox.size() == 1)
	shop.row = 6
	shop.confirm()
	check("foxglove costs half as much again", g.tools.bag_of(0).count("foxglove") == 1 and purse["coins"] == 10)
	shop.row = 0
	shop.confirm()
	check("too few coins: nothing bought, and she says why", purse["coins"] == 10 and g.tools.bag_of(0).count("poison_cure") == 1 and shop.note == "That is 15 coins. You have 10.")
	var bag = g.tools.bag_of(0)
	var was: Array = bag.slots.duplicate(true)
	while bag.slots.size() < bag.cap():
		bag.slots.append(["stone", 99])
	check("a full inventory: nothing bought", her.buy(0, "sloe") == "Your inventory is full." and purse["coins"] == 10)
	bag.slots.assign(was)
	check("nothing she doesn't have", her.buy(0, "bronze_bar") != "" and her.buy(0, Herbalist.SATCHEL) != "" and her.buy(7, "sloe") != "")
	_button(JOY_BUTTON_B)
	check("B leaves, and the forest goes on", not shop.is_open and not paused)


## Her second favour: foxgloves grown from seed open the forest's seeds.
func _grow() -> void:
	var shop = her.shop
	var bag = g.tools.bag_of(0)
	var purse = g.purse.purses[0]
	await _frames(5)
	await _press()
	check("spoken to again she has another favour, and gives the seed for it", g.ui.busy() and her.kept.has("grow") and bag.count("foxglove_seed") == int(Herbalist.TO_START))
	check("she says so in few words, and where a hoe is to be had", (await _hear()) == Herbalist.GROW + [Herbalist.NO_HOE] and her.aim() == "Grow foxgloves from seed: 0 of 5")
	shop.turn()
	for k in 3:
		await process_frame
	var seeds: Array = shop.items()
	check("the moor's seeds are for sale, the forest's shown shut", seeds.filter(func(id): return shop.locked(id)) == FarmPlants.seeds_from(FarmPlants.FOREST) and seeds.size() == 19)
	purse["coins"] = 30
	shop.row = 0
	shop.confirm()
	check("a moor seed is 4 coins", bag.count(seeds[0]) == 1 and purse["coins"] == 26)
	shop.row = seeds.find("sloe_seed")
	for k in 3:
		await process_frame
	check("a shut one's card shows the foxglove and how many have grown", shop.gift_of("sloe_seed") == "foxglove" and shop.gift_needs("foxglove") == [["foxglove", 0, 5]] and shop.price_things("sloe_seed") == [["foxglove", 5]] and shop.made_at("foxglove") != "")
	shop.confirm()
	check("... and it can't be bought", bag.count("sloe_seed") == 0 and purse["coins"] == 26 and shop.note == "Grow 5 foxgloves first.")
	shop.close()
	await _frames(5)
	bag.add("foxglove", 6)
	check("foxgloves picked wild don't count", her.wanted() == ["foxglove", 0, 5])
	for k in 5:
		g.farm.beds[Vector2i(k, 0)] = {"p": "foxglove", "g": 1e7, "at": 0.0, "wet": 0.0, "v": 0, "up": 0, "left": "", "touch": ""}
		g.farm.harvest(0, Vector2i(k, 0))
		g.farm.beds.erase(Vector2i(k, 0))
	check("grown ones do", her.wanted() == ["foxglove", 5, 5] and her.aim() == "Tell the herbalist: your foxgloves grew")
	var had: int = bag.count("foxglove")
	await _press()
	check("she is told: the forest's seeds are for sale, and you keep the flowers", (await _hear()) == Herbalist.GROWN and her.kept.has("grown") and shop.is_open and shop.page == 1 and bag.count("foxglove") == had and her.aim() == "")
	shop.row = seeds.find("sloe_seed")
	shop.confirm()
	check("... at 8 coins", bag.count("sloe_seed") == 1 and purse["coins"] == 18)
	shop.close()
	await _frames(5)
	await _press()
	await _frames(2)
	check("from now on she opens her shop at once", shop.is_open and not g.ui.busy())
	for k in 20:
		await process_frame
	_key(KEY_ESCAPE)
	await _frames(5)
	check("Escape leaves", not shop.is_open and not paused)


# --- The cure --------------------------------------------------------------------------------------------------------------------

func _cure() -> void:
	var ills = Ills.of(p)
	var h = g.tools.hands[0]
	var bag = g.tools.bag_of(0)
	bag.add("poison_cure", 3)
	await _frames(3)
	var slot: int = h.items.find("poison_cure")
	check("the cure goes onto the bar by itself", slot >= 0)
	h.slot = Tools.FIRST_ITEM + slot
	p.hp = p.max_hp
	ills.poisoned(p)
	await _frames(40)
	var hurt: float = p.hp
	check("poison takes your health", hurt < p.max_hp and ills.poison > 0.0)
	g.finds.ill[0] = 9.0
	check("the cure is drunk", g.tools.use(0) and bag.count("poison_cure") == 3)
	await _frames(60)
	check("... poison stops at once, a bad mushroom's too", ills.poison == 0.0 and p.hp >= hurt and g.finds.ill[0] == 0.0)
	ills.poisoned(p)
	check("... and none takes for a while", ills.poison == 0.0)
	check("a second one is not wasted", not g.tools.use(0) and bag.count("poison_cure") == 3)
	ills.proof = 0.02
	await _frames(4)
	ills.poisoned(p)
	check("after that it does again", ills.poison > 0.0)
	ills.clear()


# --- What the world keeps -----------------------------------------------------------------------------------------------------------

func _kept() -> void:
	var told = JSON.parse_string(JSON.stringify(her.world_data()))
	var other := Herbalist.new()
	other.set_world_data(told)
	check("what the world keeps comes back, in a land not laid yet", other.world_data() == her.world_data() and other.kept.has("done"))
	for junk in [null, 3, {}, {"herbalist": 4}, {"herbalist": ["nonsense", 2]}]:
		other.set_world_data(junk)
		check("... and out of %s nothing" % JSON.stringify(junk), other.kept.is_empty())
	other.free()


func _found_first() -> void:
	await _put(her.plan["lies"] + Vector2(0.4, 1.4))
	await _press()
	check("found before she is met: it can be taken, and nobody says whose it is", her.holds(0) and g.ui.hint == "Somebody's satchel, full of plants.")
	await _put(her.plan["stands"] + Vector2(-0.6, 1.4))
	await _press()
	var said := await _hear()
	check("... and brought to her it is all done at once", said[0] == Herbalist.FIRST and her.kept.has("done") and her.shop.is_open)
	her.shop.close()
	await _frames(3)


func _guarded() -> void:
	await _put(her.plan["lies"] + Vector2(1.0, 3.0))
	await _frames(30)
	var i: int = g.foes.plan.find_custom(func(e): return e["band"] == "guards")
	check("three wood elves about the hideout", g.foes.packs.has(i) and g.foes.packs[i].members.size() == 3)
	var hp: float = p.hp
	var hurt := false
	for k in 60 * 12:
		await physics_frame
		hurt = hurt or p.hp < hp or p.is_down
		if hurt:
			break
	check("... who go for whoever comes for it", hurt)
