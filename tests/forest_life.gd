extends SceneTree
## WHAT GOES ON IN HOLLOWOAK FOREST WHERE IT IS PART OF A WORLD (scripts/forest/forest_life.gd): the player's own tools and pack work on
## its ground, its finds, chests, Forge Sparks and enemies are the Highlands' own kind, and all that was dug, cut, taken and opened
## is as it was when the world is opened again. For two players: tests/online_biomes.gd. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_life.gd [-- only=lies,tools,finds,people,foes,saved]

const Spots := preload("res://tests/forest_spots.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Finds := preload("res://scripts/forest/forest_finds.gd")
const Life := preload("res://scripts/forest/forest_life.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Woodcutter := preload("res://scripts/forest/woodcutter.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Save := preload("res://scripts/save.gd")
const Breath := preload("res://scripts/breath.gd")
const TILE := 32.0
const SEED := 7
const KEPT := ["things", "dug", "opened", "picked", "little", "roots", "chests", "sparks", "sites", "lights", "ground", "folk"]

var fails := 0
var checks := 0
var g
var b: Dictionary
var own: ForestMap
var life: Life
var p


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.substr(5) if a.begins_with("only=") else only
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0
	await _open({})
	for part: Array in [["lies", _lies], ["tools", _tools], ["finds", _finds], ["people", _people], ["foes", _foes], ["saved", _saved]]:
		if only == "" or part[0] in only.split(","):
			await (part[1] as Callable).call()
	Biomes.ON = false
	print("%s  %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _open(world: Dictionary) -> void:
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = SEED
	g.world_save = world
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	p = g.players[0]
	p.unhurt = true
	b = g.biomes.all[0]
	p.global_position = Spots.by_way(b, 60.0) * TILE
	var from := Time.get_ticks_msec()
	while b["state"] != "here" and Time.get_ticks_msec() - from < 90000:
		await physics_frame
	own = b["own"]
	life = b["life"]
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _put(tile: Vector2) -> void:
	p.global_position = tile * TILE
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.rig.snap()
	g.solid.settle()
	await _frames(10)


## Swings what is in hand this way until `done`, at most `most` times. How many swings it took.
func _swing(tool: String, way: Vector2, done: Callable, most := 8) -> int:
	g.tools.hold_tool(0, tool)
	p.input.stick_aim = way
	p.aim_dir = way
	var h = g.tools.hands[0]
	var n := 0
	p.input.attack_held = true
	while n < most and not done.call():
		for i in 120:
			await physics_frame
			if h.struck:
				break
		for i in 120:
			if not h.struck:
				break
			await physics_frame
		n += 1
	p.input.attack_held = false
	await _frames(40)
	return n


func _its(c: Dictionary) -> bool:
	return Spots.owns(b, c["plan"]["tile"])


## Uses what is in reach as a player does.
func _use() -> void:
	p.input.interact_pressed = true
	await _frames(1)
	p.input.interact_pressed = false
	await _frames(3)


func _have(item: String) -> int:
	return g.tools.bag_of(0).count(item)


func _count(kind: String) -> Array:
	return own.little.filter(func(f): return f["kind"] == kind)


# --- What lies there ----------------------------------------------------------------------------------------------------------

func _lies() -> void:
	var bare: Array = own.spots.filter(func(s): return s["kind"] in ["find", "trap"])
	var herbs := 0
	for s in bare:
		var at := Vector2(s["at"]) + Vector2(0.5, 0.5)
		if own.little.any(func(f): return Vector2(f["at"]).distance_to(at) < 5.5):
			continue
		herbs += 1 if own.herbs.any(func(h): return h["at"].distance_to(at) < 5.0) else 0
	_check(own.little.size() + herbs >= bare.size() and own.little.size() > 8, "no spot stands bare: %d of %d hold a small thing (%s), %d herbs" % [own.little.size(), bare.size(), ["crate", "wood", "rack"].map(func(what): return _count(what).size()), herbs])
	_check(own.little.all(func(f): return f["holds"].all(func(e): return e[0] == "coins" or Bag.NAMES.has(e[0]))), "and what they hold is all known to the packs")
	var pegs: int = b["view"].things.chunks.values().reduce(func(n, c): return n + c.filter(func(q): return q.has("says")).size(), 0)
	_check(pegs == 0, "nowhere is there a peg (%d)" % pegs)
	var chests: Array = g.loot.chests.filter(func(c): return _its(c))
	_check(chests.size() >= 8 and chests.all(func(c): return Spots.owns(b, c["plan"]["tile"]) and own.walkable(c["plan"]["tile"].x, c["plan"]["tile"].y) and not c["veiled"]), "%d chests of the Highlands' own stand on open ground there" % chests.size())
	var no_ore: bool = chests.all(func(c): return (c["plan"]["items"] as Array).all(func(it): return not it[0] in ["tin_ore", "copper_ore"]))
	_check(no_ore, "with iron in them, no tin or copper")
	var sparks: Array = g.sparks.spots.filter(func(s): return Spots.owns(b, s.tile))
	_check(sparks.size() == Life.sparks(own).size() and sparks.size() >= 3, "%d Forge Sparks, %d of them shut in rock" % [sparks.size(), sparks.filter(func(s): return not s.open).size()])
	_check(life.groups.size() > 20 and life.groups.all(func(i): return g.foes.plan[i]["id"] == i and Spots.owns(b, Vector2i(g.foes.plan[i]["home"]))), "%d groups of its enemies among the land's %d" % [life.groups.size(), g.foes.plan.size()])
	var nav = g.foes.nav
	var shut: Array = chests.filter(func(c): return not nav.is_free(c["plan"]["tile"] + Vector2i(0, 1)))
	_check(shut.is_empty(), "every chest can be stood in front of %s" % [shut.map(func(c): return c["plan"]["tile"])])


# --- Your own tools ------------------------------------------------------------------------------------------------------------

## A tile of rock with open ground in front of it, nobody living near, where `is_it` says so.
func _face(is_it: Callable) -> Vector2i:
	for y in range(own.region.position.y + 30, own.region.end.y - 30):
		for x in range(own.region.position.x + 6, own.region.end.x - 6):
			if own.is_rock(x, y) and not own.fixed(x, y) and is_it.call(x, y) and range(1, 4).all(func(v): return own.walkable(x, y + v)):
				return Vector2i(x, y)
	return LandMap.NOWHERE


func _tools() -> void:
	g.foes.on = false
	for item: Array in [["iron_ore", 1], ["coal", 1]]:
		var t := _face(func(x, y): return own.ore_at(x, y) == item[0])
		await _put(Vector2(t) + Vector2(0.5, 1.8))
		var had := _have(item[0])
		var n := await _swing("pickaxe", Vector2.UP, func(): return not own.is_rock(t.x, t.y))
		_check(_have(item[0]) == had + 1 and own.walkable(t.x, t.y) and g.map.kind(t.x, t.y) == own.kind(t.x, t.y) and g.foes.nav.is_free(t), "%s dug with your own pickaxe in %d swings, into your own pack, on both maps, and enemies may go there" % [item[0], n])
	var trees: Array = own.things.filter(func(q): return str(q["n"]).begins_with("wood_oak") and _well_in(own, Vector2(q["x"], q["y"]) / 16.0) and range(1, 4).all(func(v): return own.walkable(int(q["x"]) >> 4, (int(q["y"]) >> 4) + v)))
	var tree: Dictionary = trees[0]
	await _put(Vector2(tree["x"], tree["y"]) / 16.0 + Vector2(0, 1.0))
	var before := _have("oak_wood")
	var cut := await _swing("axe", Vector2.UP, func(): return not own.things.has(tree), 20)
	await _frames(60)
	_check(not own.things.has(tree) and _have("oak_wood") > before, "a tree felled in %d swings: %d oak wood" % [cut, _have("oak_wood") - before])
	var herb: Dictionary = own.herbs.filter(func(h): return _well_in(own, h["at"]) and range(-1, 2).all(func(x): return own.walkable(floori(h["at"].x) + x, floori(h["at"].y))))[0]
	await _put(herb["at"] + Vector2(0, 0.6))
	var plants := _have(herb["item"])
	await _swing("axe", Vector2.UP, func(): return own.is_picked(herb["x"], herb["y"]), 3)
	_check(own.is_picked(herb["x"], herb["y"]) and _have(herb["item"]) > plants, "a herb gathered by hand: %s" % herb["item"])
	_check(g.tools.hands[0].bag == life.tools.hands[0].bag and life.tools.extras == g.tools.extras, "with one pack and one list of what can be struck")
	g.foes.on = true


# --- Finds ----------------------------------------------------------------------------------------------------------------------

func _finds() -> void:
	g.foes.on = false
	for kind in ["crate", "wood", "rack"]:
		if _count(kind).is_empty():
			continue
		var f: Dictionary = _count(kind)[0]
		var item: Array = f["holds"][-1]
		var had := _have(item[0])
		await _put(f["stands"]["at"] + Vector2(0, 0.9))
		await _use()
		_check(f.has("taken") and _have(item[0]) == had + item[1] and own.walkable(f["at"].x, f["at"].y) == (f["left"] in ["", "chips"]), "%s: %d %s, once" % [f["text"], item[1], item[0]])
	var c: Dictionary = g.loot.chests.filter(func(q): return _its(q) and q["plan"]["kind"] == "plain")[0]
	await _put(Vector2(c["plan"]["tile"]) + Vector2(0.5, 1.4))
	await _use()
	await _frames(40)
	_check(c["state"] != 0, "a chest opens as the Highlands' do")
	g.packs.close(0)
	await _frames(5)
	var honey: Dictionary = own.small.filter(func(q): return q["kind"] == "honey" and not q["stands"].is_empty())[0]
	p.hp = 20.0
	await _put(honey["stands"]["at"] + Vector2(0, 0.9))
	await _use()
	_check(honey.has("back") and p.hp > 50.0, "the honey heals (%d)" % p.hp)
	# Roots: too hard for the axe you have, then not.
	var k := range(own.roots.size()).filter(func(n): return _below(own.roots[n]) != Vector2i.ZERO)
	var r: Dictionary = own.roots[k[0]]
	var by := _below(r)
	await _put(Vector2(by) + Vector2(0.5, 0.6))
	await _swing("axe", Vector2.UP, func(): return r["cut"], 2)
	_check(not r["cut"] and g.loot.said == Finds.HARD, "ancient roots turn a poor axe, and the line at the top says why")
	Finds.ROOT_AXE = 1.0
	await _swing("axe", Vector2.UP, func(): return r["cut"], 26)
	Finds.ROOT_AXE = 4.0
	_check(r["cut"] and r["tiles"].all(func(t): return own.walkable(t.x, t.y) and g.foes.nav.is_free(t)), "and give way to a better one, for enemies too")
	var s = g.sparks.spots.filter(func(q): return Spots.owns(b, q.tile) and not q.open)[0]
	own.dig(s.tile.x, s.tile.y + 1)
	g.dug_at(s.tile + Vector2i(0, 1))
	await _put(Vector2(s.tile) + Vector2(0.5, 1.1))
	var had := _have(g.sparks.ITEM)
	await _use()
	_check(s.open and s.taken and _have(g.sparks.ITEM) == had + 1 and g.map.walkable(s.tile.x, s.tile.y), "a Forge Spark's room opens when its wall is dug, and the Spark is taken")
	g.foes.on = true


## The open tile right below ancient roots (Vector2i.ZERO: none).
func _below(r: Dictionary) -> Vector2i:
	for t: Vector2i in r["tiles"]:
		if own.walkable(t.x, t.y + 1) and own.walkable(t.x, t.y + 2):
			return t + Vector2i(0, 1)
	return Vector2i.ZERO


# --- Its enemies ----------------------------------------------------------------------------------------------------------------

## Puts away what is said, and gives it back.
func _hear() -> Array:
	var said: Array = g.ui.lines.duplicate()
	for n in 60:
		if not g.ui.busy():
			break
		await _use()
	return said


func _on_map(id: String) -> bool:
	return g.charts.pins().any(func(q): return q["id"] == id)


# --- Its people -------------------------------------------------------------------------------------------------------------------

func _people() -> void:
	await _herbalist()
	await _woodcutter()


func _herbalist() -> void:
	var her: Herbalist = life.herbalist
	var plan: Dictionary = her.plan
	_check(not plan.is_empty() and Spots.owns(b, Vector2i(plan["stands"])) and Spots.owns(b, Vector2i(plan["lies"])), "the herbalist stands by her hut and her satchel lies in the hideout")
	_check(own.dug.is_empty() and str(plan) == str(HerbPlan.make(own)) or b["been"], "(worked out beside the land, not in the tick it came)")
	var guards: Array = life.groups.filter(func(i): return Vector2(g.foes.plan[i]["home"]).distance_to(plan["lies"]) < 4.0)
	_check(guards.size() == 1 and g.foes.plan[guards[0]]["members"].size() == 3, "three elves watch over it")
	await _put(plan["stands"] + Vector2(0, 1.4))
	await _frames(20)
	_check(g.folk.aim() == "Follow the smoke on the horizon.", "nothing is asked of whoever only walks by (%s)" % g.folk.aim())
	await _use()
	_check((await _hear()) == Herbalist.ASK and her.kept.has("asked") and g.folk.aim() == "Find the herbalist's satchel", "she asks for it, and that is the goal while you are in the forest")
	g.charts.open()
	var drawn: Rect2 = g.charts.layout()[1]
	_check(drawn.has_point(plan["ring"]["at"]) or g.charts.shown_tiles().encloses(Rect2(plan["ring"]["at"], Vector2.ZERO).grow(plan["ring"]["r"])), "the whole map goes as far as the ring she drew")
	g.charts.close()
	var places: int = g.forest_places()
	g.charts.reveal(plan["lies"] * TILE)
	_check(places >= 1 and g.forest_places() == places + 1, "a place counts as found once it is on the map (%d, then %d)" % [places, g.forest_places()])
	_check(_on_map("satchel") and not _on_map("hideout"), "her ring is on the map, the hideout itself is not")
	await _put(plan["lies"] + Vector2(0, 1.2))
	_check(_on_map("hideout") and not _on_map("satchel"), "once found it is, and the ring is gone")
	her.take(0)
	_check(_have("herb_satchel") == 1 and not her.lies() and g.folk.aim() == "Take the herbalist's satchel back", "the satchel is in the inventory")
	await _put(plan["stands"] + Vector2(0, 1.4))
	her.talk(0)
	_check((await _hear()) == [Herbalist.THANKS] + Herbalist.OPEN and _have("herb_satchel") == 0 and her.shop.is_open and g.screen_open(), "she has it back, and her shop is open")
	her.shop.close()
	g.loot.purses[0].coins = 100
	_check(g.net_system("herbalist") == her and her.buy(0, "poison_cure") == "" and _have("poison_cure") == 1 and g.loot.purses[0].coins == 100 - her.price("poison_cure"), "the cure is bought")
	await _frames(5)
	var ills = Ills.of(p)
	ills.poisoned(p)
	g.tools._choose(0, g.tools.hotbar_slot(0, "poison_cure"))
	g.tools.use(0)
	ills.poisoned(p)
	_check(ills.poison == 0.0 and ills.proof > 0.0, "and keeps poison off")
	ills.clear()


func _woodcutter() -> void:
	var his: Woodcutter = life.woodcutter
	_check(not his.hut.is_empty() and Spots.owns(b, Vector2i(his.hut["at"])) and his.homes == g.homes and his.aim() == "", "the woodcutter's hut is there, grown shut")
	await _put(his.hut["at"] + Vector2(-0.15, 1.6))
	for n in 200:
		if his.kept.has("free"):
			break
		his.strike(0, p.global_position + Vector2(0, -30), 1.0)
		await _frames(1)
	var pack = g.foes.packs.get(his.group)
	_check(his.kept.has("free") and pack != null and pack.members.size() == int(Woodcutter.FIRST) + int(Woodcutter.THEN), "cut out, with %d root grabbers come to the noise" % (pack.members.size() if pack != null else 0))
	for e in pack.members.duplicate() if pack != null else []:
		if is_instance_valid(e) and not e.dead:
			e.take_hit(9999.0, Vector2.DOWN, 0.0, false, Color.WHITE)
	for n in 900:
		if his.waits():
			break
		await physics_frame
	his.talk(0)
	_check((await _hear()) == Woodcutter.OUT and g.folk.aim() == "Make a room for the woodcutter", "once they are gone he comes out and asks for a room")
	var there: Vector2 = p.global_position
	await _put(Vector2(g.map.mouth) + Vector2(0.5, 3.0))
	var at_home: String = g.folk.aim()
	await _put(Vector2(g.map.mouth) + Vector2(0.5, 60.0))
	_check(at_home == "Follow the smoke on the horizon." or at_home == "Make a room for the woodcutter", "(at home: %s)" % at_home)
	await _put(there / TILE)


func _foes() -> void:
	for who in ["root_grabber", "walking_stump", "wood_elf"]:
		var at: Array = life.groups.filter(func(i): return g.foes.plan[i]["members"].any(func(m): return m[0] == who))
		var home: Vector2 = g.foes.plan[at[0]]["home"]
		await _put(home + Vector2(0, 3))
		for i in 240:
			await physics_frame
			if g.foes.packs.has(at[0]):
				break
		var there: Array = g.foes.packs[at[0]].members if g.foes.packs.has(at[0]) else []
		_check(not there.is_empty() and there.any(func(e): return who in e.get_script().resource_path), "%s wakes where it lives (%d in its group)" % [who, there.size()])
		if there.is_empty():
			continue
		var e = there.filter(func(q): return who in q.get_script().resource_path)[0]
		e.take_hit(9999.0, Vector2.DOWN, 0.0, false, Color.WHITE)
		await _frames(30)
		_check(not is_instance_valid(e) or e.dead, "and can be beaten")
	var ills = Ills.of(p)
	ills.mired = 1.0
	await _frames(2)
	_check(is_equal_approx(p.ailing, 1.0 - Ills.MIRE), "the bog's mud slows whoever is in it")
	ills.clear()
	await _frames(2)
	_check(p.ailing == 1.0, "and lets go")


	_stays_out()


## What is the moor's alone, and what may be put down there.
func _stays_out() -> void:
	var on := LandMap.tile_at(p.global_position.x / 2.0, p.global_position.y / 2.0)
	_check(g.map.own_map(on.x, on.y) != null and g.night.hunted() == null and not g.events._free(p), "no hounds hunt whoever is in it, and no rock slides there")
	var t := on
	for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2)]:
		t = on + v
		if g.homes.why_not("tin_lantern", t) == "":
			break
	_check(g.homes.why_not(Pieces.wall_item(Pieces.WOOD), t) != "" and g.homes.why_not(Pieces.floor_item(Pieces.WOOD), t) != "" and g.homes.put("tin_lantern", t) == "", "a lantern can be put down there, a wall or a floor cannot")
	var lit: Array = g.charts.pins(true).filter(func(q): return q["id"] == "bear")
	var bear: Dictionary = own.places.filter(func(q): return q["id"] == "bear")[0]
	g.charts.reveal(Vector2(bear["at"]) * TILE)
	_check(lit.is_empty() and g.charts.pins(true).any(func(q): return q["id"] == "bear" and q["text"] == bear["name"]), "a place of it is on the map once somebody has seen it, and not before")


# --- Kept -------------------------------------------------------------------------------------------------------------------------

func _now() -> Dictionary:
	return {"things": own.things.map(func(t): return own.thing_key(t)).reduce(func(h, k): return h ^ hash(k), own.things.size()), "dug": own.dug.keys().size(), "opened": own.opened.size(), "picked": own.picked.size(),
		"little": own.little.map(func(f): return f.has("taken")), "roots": own.roots.map(func(r): return r["cut"]),
		"chests": g.loot.chests.filter(func(c): return _its(c)).map(func(c): return c["state"] != 0),
		"sparks": g.sparks.spots.filter(func(s): return Spots.owns(b, s.tile)).map(func(s): return [s.tile, s.open, s.taken]),
		"lights": g.homes.things.keys(),
		"folk": life.world_data(),
		"sites": own.small.map(func(q): return q.has("back")),
		"ground": [hash(own.kinds), hash(own.thick)]}


func _saved() -> void:
	g.crown.beaten = 1                      # (he falls with the forest there: the goblins' new camps join the plan behind its groups)
	await _frames(60)
	for i in 40:                            # (a gang that is up and about moves only once it rests, unseen)
		if g.split._waiting.is_empty():
			break
		print("      camps still to move: ", g.split._waiting.map(func(c): return [c["pocket"], c["band"]]))
		await _frames(60)
	_check(g.split._waiting.is_empty(), "(every camp is where it is to be)")
	var camps := _camps()
	_check(g.split.on and camps.size() >= 10 and _own_groups(), "Rattlecrown falls with the forest there: %d camps, and the forest's groups are still its own" % camps.size())
	var was := _now()
	print("      ", was["dug"], " dug, ", was["little"].count(true), " small things, ", was["roots"].count(true), " roots, ", was["chests"].count(true), " chests, ", was["sites"].count(true), " sites")
	g.world_save["id"] = "test"
	g.world_save["unsaved"] = false
	var d: Dictionary = JSON.parse_string(Save.text_of(g._world_now()))
	d.erase("id")
	g.world_save = {}
	g.characters = []
	g.free()
	await _open(d)
	var now := _now()
	for what in KEPT:
		var same: bool = str(was[what]) == str(now[what])
		_check(same, "the world opened again: its %s as they were%s" % [what, "" if same else " (%s, then %s)" % [str(was[what]).left(200), str(now[what]).left(200)]])
	await _frames(60)
	if str(_camps()) != str(camps) or not _own_groups():
		print("      camps were ", camps, "\n      and are ", _camps(), "\n      the forest's own groups: ", _own_groups())
	_check(str(_camps()) == str(camps) and _own_groups(), "... the goblins' camps as they were, and neither theirs nor the forest's groups mixed up by the other order in the plan")


## Every camp of the split goblins: whose, where, who lives there.
func _camps() -> Array:
	return g.split.camps.map(func(c): return [c["side"], c["pocket"], c["king"], g.foes.plan[c["band"]]["what"], c["band"] in life.groups])


## Do the forest's groups stand where it thinks they do in the plan, with nobody else's among them?
func _own_groups() -> bool:
	return not life.groups.is_empty() and life.groups.all(func(k): return g.foes.plan[k]["id"] == k and Spots.owns(b, Vector2i((g.foes.plan[k]["home"] as Vector2).floor()))) \
		and g.split.camps.all(func(c): return not c["band"] in life.groups)


## Is that well away from where the forest meets the Highlands?
func _well_in(own: ForestMap, at: Vector2) -> bool:
	return own.share_at(Vector2i(at)) > 0.2
