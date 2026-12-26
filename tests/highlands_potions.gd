extends SceneTree
## Checks for the brewed potions (brews.gd): filling bottles at the water's edge and at a well, the brewing stand and
## its four recipes, what each potion does and for how long, moor moss, the hare's foot, and that all of it is saved.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_potions.gd [-- only=lists|brew|drink|moss|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Brews := preload("res://scripts/highlands/brews.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const T := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_potions_checks"
	Near.ALL = 1.0      # (the lists whole: which recipes wait is in highlands_crafting.gd)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}, characters := []):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = WORLD
	g.world_save = save
	g.characters = characters
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _put_at(g, i: int, at: Vector2) -> void:
	g.players[i].global_position = at
	g.players[i].velocity = Vector2.ZERO


## What the interact button would do for player i, in words ("" for nothing).
func _words(g, i := 0) -> String:
	return str(g.brews.uses[i].get("words", "")) if i < g.brews.uses.size() else ""


## A tile of open ground with water right beside it, near the cave.
func _shore(map: LandMap) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(4, LandMap.SIZE - 4):
		for x in range(4, LandMap.SIZE - 4):
			if map.kind(x, y) == LandMap.WATER and map.walkable(x - 1, y) and map.walkable(x - 2, y) and map.kind(x - 1, y) != LandMap.WATER:
				var d := Vector2(x, y).distance_to(Vector2(LandMap.MID, LandMap.MID))
				if d < best_d:
					best_d = d
					best = Vector2i(x - 1, y)
	return best


## Open ground for a piece `wide` tiles across, a few tiles from `from`, with room to stand under it.
func _ground(g, from: Vector2i, id: String) -> Vector2i:
	for r in range(2, 16):
		for y in range(from.y - r, from.y + r + 1):
			for x in range(from.x - r, from.x + r + 1):
				var t := Vector2i(x, y)
				if g.homes.why_not(id, t, t + Vector2i(0, 2)) == "" and g.map.walkable(x, y + 1) and g.map.walkable(x + 1, y + 1) and g.map.walkable(x, y + 2) \
						and g.brews.water_near((Vector2(t) + Vector2(1.0, 1.6)) * T) == Vector2.INF:
					return t
	return Vector2i(-1, -1)


func _run() -> void:
	await _frames(2)
	if only in ["", "lists"]:
		_lists()
	if only in ["", "brew"]:
		await _brew()
	if only in ["", "drink"]:
		await _drink()
	if only in ["", "moss"]:
		await _moss()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  Potions: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The lists -----------------------------------------------------------------------------------

func _lists() -> void:
	for id in Brews.KINDS + ["water_bottle", "hare_foot", "moor_moss", "brewing_stand", "well"]:
		_check(Bag.NAMES.has(id) and Bag.TEXTS.has(id) and ItemArt.icon(id) != null and not ItemArt.find("item_" + id).is_empty() and not ItemArt.find("drop_" + id).is_empty(),
			"%s has a name, a line about it and its pictures" % id)
	for id in Brews.KINDS:
		var needs: Dictionary = Stations.needs_of(id)
		_check(id in Tools.USABLE and Bag.stack_of(id) == Bag.POTIONS, "%s: drunk from the bar, stacked to %d" % [id, Bag.POTIONS])
		_check(needs.size() == 3 and int(needs.get("water_bottle", 0)) == 1 and int(needs.get("heather", 0)) >= 1, "it takes a bottle of water, heather and one special thing (%s)" % str(needs))
	_check(Stations.needs_of("swiftfoot").has("hare_foot") and Stations.needs_of("ironhide").has("granite") and Stations.needs_of("mending").has("moor_moss") and Stations.needs_of("night_eye").has("feather"),
		"the special things are the Bible's: a hare's foot, crushed granite, moor moss, a ptarmigan feather")
	_check(Stations.needs_of("brewing_stand").has("wood") and Stations.needs_of("brewing_stand").has("copper_bar") and Stations.needs_of("well").has("stone") and Stations.needs_of("well").has("wood"),
		"the stand is made from wood and copper bars, the well from stone and wood")
	for id in Bag.TEXTS:
		_check(not str(Bag.TEXTS[id]).contains("once there is brewing"), "%s: its words know there is brewing" % id) if str(Bag.TEXTS[id]).contains("brewing") else null


# --- From an empty bottle to a potion --------------------------------------------------------------

func _brew() -> void:
	var g = _game()
	await _frames(4)
	var bag: Bag = g.tools.bag_of(0)
	var shore := _shore(g.map)
	var by_water := (Vector2(shore) + Vector2(0.5, 0.5)) * T
	_put_at(g, 0, by_water)
	await _frames(3)
	_check(_words(g) == "", "beside water with no bottle there is nothing to press")
	bag.add("bottle", 1)
	await _frames(2)
	_check(_words(g) == "Fill your bottle", "with an empty bottle there is (\"%s\")" % _words(g))
	bag.add("bottle", 2)
	await _frames(2)
	_check(_words(g) == "Fill your 3 bottles", "and it says how many (\"%s\")" % _words(g))
	g.players[0].input.interact_pressed = true
	await _frames(2)
	g.players[0].input.interact_pressed = false
	_check(bag.count("bottle") == 0 and bag.count("water_bottle") == 3, "one press fills them all")
	await _frames(2)
	_check(_words(g) == "", "and then there is nothing left to fill")
	# A full inventory: no bottle is lost.
	bag.set_data([])
	for k in bag.cap() - 1:
		bag.slots.append(["stone", Bag.STACK])
	bag.slots.append(["bottle", 5])
	_check(g.brews.fill(0) == 5 and bag.count("water_bottle") == 5 and bag.slots.size() == bag.cap(), "with the inventory full the water goes where the empty bottles were")
	bag.set_data([])
	# The stand and the well are built like any piece.
	var st = g.stations
	_check("brewing_stand" in st.keys_for("workbench", 0, "build") and "well" in st.keys_for("workbench", 0, "build"), "the workbench lists the brewing stand and the well")
	bag.add("wood", 14)
	bag.add("copper_bar", 3)
	bag.add("stone", 20)
	_check(st.make(0, "brewing_stand") == "" and st.make(0, "well") == "" and bag.count("wood") == 0 and bag.count("copper_bar") == 0 and bag.count("stone") == 0, "and makes them from what the Bible says")
	bag.take("brewing_stand", 1)
	bag.take("well", 1)
	var home: Vector2i = g.map.mouth + Vector2i(8, 10)
	var wt := _ground(g, home, "well")
	_check(wt.x >= 0 and g.homes.put("well", wt) == "", "the well is dug on open ground (%s)" % str(wt))
	_put_at(g, 0, (Vector2(wt) + Vector2(1.0, 1.7)) * T)
	await _frames(3)
	_check(_words(g) == "", "(nothing to fill: nothing to press)")
	bag.add("bottle", 2)
	await _frames(2)
	_check(_words(g) == "Fill your 2 bottles", "at the well bottles can be filled (\"%s\")" % _words(g))
	g.brews.use(0)
	bag.add("bottle", 1)
	g.brews.fill(0)
	_check(bag.count("water_bottle") == 3 and bag.count("bottle") == 0, "again and again")
	var bt := _ground(g, wt + Vector2i(6, 0), "brewing_stand")
	_check(bt.x >= 0 and g.homes.put("brewing_stand", bt) == "", "the brewing stand is stood (%s)" % str(bt))
	_put_at(g, 0, (Vector2(bt) + Vector2(0.5, 1.7)) * T)
	await _frames(3)
	_check(_words(g) == "Use the brewing stand", "beside it, it can be used")
	g.brews.use(0)
	await process_frame
	_check(st.screen.is_open and st.screen.kind == "brew" and st.screen.keys() == Brews.KINDS, "its screen lists the four potions")
	_check(st.why_not(0, "ironhide").contains("heather"), "it says what is missing (\"%s\")" % st.why_not(0, "ironhide"))
	bag.add("heather", 8)
	bag.add("granite", 2)
	bag.add("feather", 1)
	bag.add("hare_foot", 1)
	st.screen.row = 1
	st.screen.confirm()
	_check(bag.count("ironhide") == 1 and bag.count("granite") == 0 and bag.count("water_bottle") == 2 and bag.count("heather") == 6 and st.screen.note == "Made an ironhide potion.", "Ironhide is brewed from water, heather and granite (\"%s\")" % st.screen.note)
	_check(st.make(0, "swiftfoot") == "" and st.make(0, "night_eye") == "" and bag.count("water_bottle") == 0, "so are Swiftfoot and Night-eye")
	_check(st.make(0, "mending") != "", "with no water left, nothing more")
	st.screen.close()
	# Taken down, each comes back as its item.
	_check(g.homes.take_down({"what": "thing", "k": g.homes.key(bt), "tile": bt}, 0) and bag.count("brewing_stand") == 1 and g.homes.take_down({"what": "thing", "k": g.homes.key(wt), "tile": wt}, 0) and bag.count("well") == 1, "both come back with the Builder's Tool")
	await _end(g)


# --- What each does ------------------------------------------------------------------------------------

func _drink_it(g, id: String, i := 0) -> bool:
	g.tools.bag_of(i).add(id, 1)
	var slot: int = g.tools.put_on(i, id, Tools.FIRST_ITEM)
	g.tools._choose(i, slot)
	g.tools.hands[i].told_at = -9.0
	return g.tools.use(i)


func _drink() -> void:
	var g = _game()
	await _frames(4)
	var p = g.player
	var b = g.brews
	var bag: Bag = g.tools.bag_of(0)
	_check(is_equal_approx(g.gear.pace(p), 1.0) and is_equal_approx(g.gear.armoured(p, 20.0), 20.0), "(nothing drunk: the usual pace, the whole hit)")
	_check(_drink_it(g, "swiftfoot") and bag.count("swiftfoot") == 0 and bag.count("bottle") == 0 and is_equal_approx(g.gear.pace(p), 1.0 + Brews.SWIFT), "Swiftfoot: %d%% faster on your feet" % roundi(Brews.SWIFT * 100.0))
	_check(not _drink_it(g, "swiftfoot") and bag.count("swiftfoot") == 1, "straight after, another is not wasted")
	_check(_drink_it(g, "ironhide") and is_equal_approx(g.gear.armoured(p, 20.0), 20.0 * (1.0 - Brews.IRON)), "Ironhide: a hit of 20 comes to %.1f" % g.gear.armoured(p, 20.0))
	_check(b.time_left(0, "swiftfoot") > 0.0, "and Swiftfoot goes on beside it")
	p.hp = p.max_hp * 0.4
	await _frames(60)
	var was: float = p.hp
	_check(_drink_it(g, "mending"), "Mending is drunk")
	_check(absf(p.hp - was) < 0.01, "(it gives nothing at once)")
	await _frames(120)
	_check(absf((p.hp - was) / p.max_hp - Brews.MEND * 2.0) < 0.002, "in two seconds %.1f%% of your health has come back" % ((p.hp - was) / p.max_hp * 100.0))
	_check(g.tools.hands[0].drink_wait <= 0.0, "the healing potion does not wait for any of them")
	bag.add("potion", 1)
	var hp: float = p.hp
	_check(_drink_it(g, "potion") and p.hp > hp and g.tools.hands[0].drink_wait > 25.0, "and keeps its own 30 seconds")
	# Night-eye clears the map farther.
	var c = g.charts
	var at := Vector2(LandMap.MID + 150, LandMap.MID) * T
	c.reveal(at)
	_check(not c.seen(LandMap.MID + 150 + 28, LandMap.MID), "(the map clears 22 tiles to each side)")
	_check(_drink_it(g, "night_eye"), "Night-eye is drunk")
	await _frames(2)
	c.reveal(at)
	_check(c.seen(LandMap.MID + 150 + 28, LandMap.MID) and c.sight > 1.0, "with Night-eye it clears farther")
	# Knocked down, time stands still; and each ends.
	var left: float = b.time_left(0, "ironhide")
	p.is_down = true
	await _frames(30)
	_check(absf(b.time_left(0, "ironhide") - left) < 0.05, "while you are down no time is lost")
	p.is_down = false
	for id in Brews.KINDS:
		b.left[0][id] = 0.05
	await _frames(8)
	_check((b.left[0] as Dictionary).is_empty() and is_equal_approx(g.gear.pace(p), 1.0) and is_equal_approx(g.gear.armoured(p, 20.0), 20.0) and is_equal_approx(c.sight, 1.0), "each ends when its time is up")
	# The hare's foot.
	var got := 0
	for k in 400:
		if Loot.Sim.chance() < Brews.FOOT_CHANCE:
			got += 1
	_check(got > 60 and got < 140, "about one hare in four leaves its foot (%d in 400)" % got)
	await _end(g)


# --- Moor moss ---------------------------------------------------------------------------------------------

func _moss() -> void:
	var g = _game()
	await _frames(4)
	var b = g.brews
	var map: LandMap = g.map
	var all: Array = []
	var bad := 0
	var t0 := Time.get_ticks_usec()
	var worst := 0
	for cy in range(6, 42):
		for cx in range(6, 42):
			var t1 := Time.get_ticks_usec()
			var here: Array = b.moss_in(cx, cy)
			worst = maxi(worst, Time.get_ticks_usec() - t1)
			for m in here:
				all.append(m)
				if not map.walkable(int(m["x"]) / 16, int(m["y"]) / 16) or map.kind(int(m["x"]) / 16, int(m["y"]) / 16) == LandMap.WATER or Snow.snowy_px(map, Vector2(m["x"], m["y"])):
					bad += 1
	_check(all.size() > 150 and bad == 0, "%d cushions of moss, all on open ground, none in the water or the snow" % all.size())
	_check(worst < 6000, "a chunk's is worked out in %.2f ms at most (%.2f on average)" % [worst / 1000.0, (Time.get_ticks_usec() - t0) / 1000.0 / 1296.0])
	# Gathered with whatever tool is in hand.
	var home := Vector2(map.mouth) * 16.0
	all.sort_custom(func(x, y): return Vector2(x["x"], x["y"]).distance_to(home) < Vector2(y["x"], y["y"]).distance_to(home))
	var near := Vector2(all[0]["x"], all[0]["y"]).distance_to(home) / 16.0
	_check(near < 60.0, "the nearest grows %d tiles from the cave" % roundi(near))
	var bag: Bag = g.tools.bag_of(0)
	# (one that lies by itself: with another in reach the second blow rightly takes that)
	var alone := all.filter(func(x): return all.all(func(y): return x == y or Vector2(x["x"], x["y"]).distance_to(Vector2(y["x"], y["y"])) > 60.0))
	var m: Dictionary = alone[0]
	var foot := Vector2(m["x"], m["y"]) * 2.0
	_put_at(g, 0, foot + Vector2(-26, -4))
	b._show_moss()
	b._show_moss()
	b._show_moss()
	b._show_moss()
	b._show_moss()
	var pics := 0
	for c in b._shown:
		for s in b._shown[c]:
			pics += int(s.visible and s.get_meta("moss") == m)
	_check(pics == 1, "its picture lies there")
	g.tools.hold_tool(0, "axe")
	g.tools.hands[0].dir = Vector2(1, 0.1).normalized()
	g.tools._strike(0)
	_check(bag.count("moor_moss") == 1 and map.is_picked(int(m["x"]), int(m["y"])), "the work button gathers it")
	g.tools._strike(0)
	_check(bag.count("moor_moss") == 1, "once")
	b._show_moss()
	pics = 0
	for c in b._shown:
		for s in b._shown[c]:
			pics += int(s.visible and s.get_meta("moss") == m)
	_check(pics == 0, "and it is gone")
	map.age += Tools.REGROW + 1.0
	g.tools.grow_back()
	_check(b.moss_near(foot, 40.0).size() >= 1, "until it has grown back")
	# The same in the same world, wherever somebody has dug.
	var before := str(b.moss_in(int(m["x"]) / 256, int(m["y"]) / 256))
	var t := Vector2i(int(m["x"]) / 16, int(m["y"]) / 16)
	for dy in range(-6, 1):
		for dx in range(-6, 7):
			if map.is_rock(t.x + dx, t.y + dy) and not map.fixed(t.x + dx, t.y + dy):
				map.dig(t.x + dx, t.y + dy)
	b._moss = {}
	_check(str(b.moss_in(int(m["x"]) / 256, int(m["y"]) / 256)) == before, "digging the rock beside it moves none of it")
	await _end(g)


# --- Two players -------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(2)
	await _frames(4)
	_check(_drink_it(g, "swiftfoot", 1), "the second player drinks one")
	_check(is_equal_approx(g.gear.pace(g.players[1]), 1.0 + Brews.SWIFT) and is_equal_approx(g.gear.pace(g.players[0]), 1.0), "it works in them alone")
	_drink_it(g, "night_eye", 1)
	await _frames(2)
	_check(g.charts.sight > 1.0, "but the map, which is everybody's, clears farther for both")
	var by_water := (Vector2(_shore(g.map)) + Vector2(0.5, 0.5)) * T
	for i in 2:
		_put_at(g, i, by_water)
	g.tools.bag_of(1).add("bottle", 1)
	await _frames(3)
	_check(_words(g, 0) == "" and _words(g, 1) == "Fill your bottle", "each fills their own bottles")
	await _end(g)


# --- Saved ---------------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(1, {"seed": WORLD, "id": "potions", "name": "Potions", "unsaved": true}, [{"id": "drinker", "name": "Drinker"}])
	await _frames(4)
	var wt := _ground(g, g.map.mouth + Vector2i(8, 10), "well")
	g.homes.put("well", wt)
	_drink_it(g, "mending")
	g.tools.bag_of(0).add("water_bottle", 2)
	g.brews.left[0]["mending"] = 90.0
	var who: Dictionary = g._character_now(0).duplicate(true)
	var world: Dictionary = g._world_now().duplicate(true)
	world.erase("unsaved")
	await _end(g)
	_check(absf(float(who["brews"]["mending"]) - 90.0) < 1.1, "what works in you is in your character's save")
	who = JSON.parse_string(JSON.stringify(who))
	g = _game(1, world, [who])
	await _frames(4)
	_check(absf(g.brews.time_left(0, "mending") - 90.0) < 2.0 and g.tools.bag_of(0).count("water_bottle") == 2, "and goes on when you come back (%.0f s left)" % g.brews.time_left(0, "mending"))
	_check(g.homes.things.has(g.homes.key(wt)) and str(g.homes.things[g.homes.key(wt)]["id"]) == "well", "the well still stands")
	g.brews.set_data(0, {"brews": {"mending": 99999, "nonsense": 5, "swiftfoot": "x"}})
	_check(g.brews.left[0] == {"mending": float(Brews.LASTS) * 2.0}, "a save that says something odd is put right")
	g.brews.set_data(0, {})
	_check((g.brews.left[0] as Dictionary).is_empty(), "a character from before potions has none in them")
	await _end(g)
