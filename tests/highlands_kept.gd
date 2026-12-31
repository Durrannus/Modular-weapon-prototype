extends SceneTree
## NOTHING IS LOST BY SAVING, and nothing is handed out that does not exist (version 174). A weapon part put in a chest of
## your own was gone when the world was played again, and two of version 173's day scenes gave things with no name.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_kept.gd [-- only=ids|round|names|strange]
##  ids      every thing a table in the game hands out has a name and a picture, in a slot and on the ground
##  round    one of EVERY thing there is, in the inventories of two players, chests put down, a chest of the land's, on the
##           ground, on the bar and worn: saved, played again, saved, played again: the same things and numbers
##  names    a save of 173's with "leather" and "small_hide" in it, everywhere: small hides, as many as there were
##  strange  a thing this game does not know is kept, wherever it is, and can be moved about

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Drops := preload("res://scripts/highlands/drops.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Ways := preload("res://scripts/highlands/waystone_plan.gd")
const Sites := preload("res://scripts/highlands/sites.gd")
const Mites := preload("res://scripts/highlands/mites.gd")
const Nib := preload("res://scripts/highlands/nib.gd")
const Brews := preload("res://scripts/highlands/brews.gd")
const Grottos := preload("res://scripts/highlands/grottos.gd")
const DenRooms := preload("res://scripts/highlands/den_rooms.gd")
const WildPlants := preload("res://scripts/highlands/wild_plants.gd")
const Thief := preload("res://scripts/highlands/scenes/thief.gd")
const Kill := preload("res://scripts/highlands/scenes/kill.gd")
const ForestFinds := preload("res://scripts/forest/forest_finds.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestPlants := preload("res://scripts/forest/forest_plants.gd")
const ForestTools := preload("res://scripts/forest/forest_tools.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const TILE := 32.0
const ROOT := "user://test_kept_saves"
## Words that stand beside a number in the game's scripts and are no things: a new one is either one of these or a mistake.
const WORDS := {"goblin_market.gd": ["barrel"], "delver.gd": ["tin"], "den_maze.gd": ["arch", "early", "camp", "late", "side", "hole", "deep", "lake"],
	"land_painter.gd": ["barrel", "pine_stump"], "waystone_plan.gd": ["quarry"], "forest_places.gd": ["ember_a"], "forest_finds.gd": ["where", "stands"], "forest_plan.gd": ["where"], "world_gen.gd": ["roost", "den", "scrapyard"]}

var fails := 0
var checks := 0
var only := ""
var who: Array = []                # the characters' save names
var where := ""                    # the world's


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	_run()


func _run() -> void:
	await process_frame
	var old_root := Save.root
	Save.root = ROOT
	for part in [["ids", _ids], ["round", _round], ["names", _names], ["strange", _strange]]:
		if only == "" or only == part[0]:
			await part[1].call()
	Save.root = old_root
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


# --- Every thing that is handed out ---------------------------------------------------------------------------------------

func _pictured(id: String) -> bool:
	return Rarity.icon(id) != null or ItemArt.size("item_" + id) != Vector2.ZERO


func _firsts(pairs: Array) -> Array:
	return pairs.map(func(p): return str(p[0]))


## What a list of recipes makes and takes.
func _made() -> Array:
	var out: Array = []
	for kind in Stations.RECIPES:
		for r in Stations.RECIPES[kind]:
			if str(r["gives"]) in ["item", "boots"]:
				out.append(str(r["id"]))
			elif str(r["gives"]) == "part":
				out.append(Rarity.part_thing(str(r["id"])))
	for id in Stations.made_recipes():
		out.append(Rarity.part_thing(str(id)))
	return out


func _taken() -> Array:
	var out: Array = []
	for needs in Stations.NEEDS.values() + Wares.TAKES.values() + [Ways.NEAR_COST, Ways.MID_COST, Ways.FAR_COST, Ways.LAST_COST]:
		out.append_array((needs as Dictionary).keys())
	for needs in Stations.PART_NEEDS.values():
		out.append_array((needs as Dictionary).keys().filter(func(k): return k != "bar"))
	return out


## Every table there is, by a name for it: what it hands out.
func _tables() -> Dictionary:
	var dropped: Array = []
	for d in Loot.DROPS.values():
		dropped.append_array((d as Dictionary).keys())
	var parts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for source in LootPlan.PART_RARITY:
		for k in 400:
			parts.append(Rarity.part_thing(LootPlan.roll_part(str(source), [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()])))
	var found: Array = []
	for lots in [ForestFinds.CHEST, ForestFinds.SECRET, ForestFinds.HOARD]:
		for lot in lots:
			found.append_array(_firsts(lot))
	return {
		"what the wildlife leaves": dropped, "what counts as work": Loot.WORK_MEMORY.keys(), "the Warhorn": Loot.KEPT + [Loot.THREAD, Loot.STONE],
		"found parts": parts, "the uniques": SwingBuild.UNIQUE_PARTS.map(func(id): return Rarity.part_thing(id)),
		"digging": _firsts(Tools.TILE_GIVES.values()) + Tools.RUBBLE, "felling": _firsts(Tools.THING_GIVES.values()), "the bar": Tools.USABLE,
		"the moor's plants": WildPlants.GIVES.values() + WildPlants.ITEMS, "accessories": Accessories.ORDER + Accessories.POOL, "armour": Armour.ORDER + Armour.MADE,
		"what is made": _made(), "what making takes": _taken(), "building": Pieces.ITEMS, "potions": Brews.KINDS, "Pip's shop": Wares.ORDER.filter(func(id): return not Wares.SEWN.has(id)),
		"Pip's rug": [Folk.RUG], "a waystone's own things": _firsts(Ways.LOCAL.values()) + [Ways.LOCAL_ELSE[0]],
		"small sites": _firsts(Sites.GIVES["chest"] + Sites.GIVES["crate"]), "ore mites": Mites.GIVES.values(), "Nib": Nib.FOODS + _firsts(Nib.FILLS),
		"grottos": _firsts(Grottos.LOST) + _firsts(Grottos.FROZEN.map(func(f): return f[0])), "the Den's larder": _firsts(DenRooms.LARDER),
		"the thief's sack": _firsts(Thief.SACK), "the hounds' kill": _firsts(Kill.FINDS),
		"the forest's chests": found, "the forest's rock and trees": ForestMap.ORES.slice(1) + [ForestTools.OAK], "the forest's plants": ForestPlants.HERBS.values().map(func(h): return h["item"])}


func _files(dir: String, out: Array) -> Array:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_files(dir + "/" + d, out)
	return out


## Every ["word", number] and every give("word") written in the scripts, so that a table nobody listed above is seen too.
func _written() -> Array:
	var pair := RegEx.create_from_string("\\[\"([a-z_]+)\", ([0-9.]+|[A-Z_]+|int\\([^)]*\\))(, [0-9.]+)?\\]")
	var hand := RegEx.create_from_string("(?:give|pile|won|add|put_back|drop|_spill|_drop)\\([^()\"]*\"([a-z_]+)\"")
	var good := 0
	var bad: Array = []
	for f in _files("res://scripts/highlands", []) + _files("res://scripts/foes", []) + _files("res://scripts/forest", []):
		for line in FileAccess.get_file_as_string(f).split("\n"):
			for m in pair.search_all(line) + hand.search_all(line):
				var id: String = m.get_string(1)
				if id == "memory" or Rarity.known(id):
					good += 1
				elif not id in WORDS.get((f as String).get_file(), []):
					bad.append("%s: %s" % [(f as String).get_file(), id])
	return [good, bad]


func _ids() -> void:
	var looks = Drops.new()
	var tables := _tables()
	var n := 0
	var wrong: Array = []
	for table in tables:
		if (tables[table] as Array).is_empty():
			wrong.append("%s: nothing in it" % table)
		for id in tables[table]:
			n += 1
			if id == "coins":
				continue
			if not Rarity.known(id) or Bag.now(id) != id and id != "passive_blank" and id != "active_blank":
				wrong.append("%s: %s is no thing" % [table, id])
			elif Rarity.name_of(id) == "" or not _pictured(id):
				wrong.append("%s: %s has no picture" % [table, id])
			elif looks.look_of(id).is_empty():
				wrong.append("%s: %s cannot be seen on the ground" % [table, id])
	_check(wrong.is_empty() and n > 2000, "every thing the game's %d tables hand out has a name and a picture, in a slot and on the ground (%d looked at) %s" % [tables.size(), n, wrong.slice(0, 12)])
	wrong = (Bag.NAMES.keys() + Accessories.ORDER + Armour.PIECES.keys()).filter(func(id): return not _pictured(id) or looks.look_of(id).is_empty())
	_check(wrong.is_empty(), "so does every other thing there is %s" % [wrong])
	looks.free()
	var got := _written()
	_check(got[1].is_empty() and int(got[0]) > 60, "and every thing written beside a number in the scripts is one (%d) %s" % [got[0], got[1]])
	var lost := Bag.RENAMED.keys().filter(func(id): return Bag.RENAMED.has(Bag.RENAMED[id]) or not Rarity.known(Bag.RENAMED[id]))
	_check(lost.is_empty(), "an older name leads to a thing there is, in one step %s" % [lost])


# --- Saved and played again -----------------------------------------------------------------------------------------------

## A world of its own with `n` players, made and written down once.
func _fresh(n: int) -> void:
	who = []
	for i in n:
		var c := Save.fresh(Save.CHARACTERS)
		c["seed"] = i
		who.append(str(c["id"]))
		Save.write(Save.CHARACTERS, c)
	var w := Save.fresh(Save.WORLDS)
	w["seed"] = WORLD
	where = str(w["id"])
	Save.write(Save.WORLDS, w)


## The game with what is on the disk.
func _play():
	var g = Highlands.new()
	g.inputs = who.map(func(_id): return PlayerInput.make("script"))
	g.characters = who.map(func(id): return Save.read(Save.CHARACTERS, id))
	g.world_save = Save.read(Save.WORLDS, where)
	g.world_seed = WORLD
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(4)
	return g


func _stop(g) -> void:
	_check(g.save_now(), "(saved)")
	g.queue_free()
	await _frames(3)


## Every thing there is, [what, how many], and a part of every sort: made, found (common, rare, epic with its effect), unique.
func _everything() -> Array:
	var out: Array = []
	var k := 0
	for id in Bag.NAMES.keys() + Accessories.ORDER + Armour.PIECES.keys():
		if Bag.now(id) != id:
			continue
		k += 1
		out.append([id, 1 if Bag.stack_of(id) == 1 else 1 + k % Bag.stack_of(id)])
	var effect := str(SwingBuild.effect_rolled("rapier", "bronze", 0.5))
	for id in ["tin_blade", SwingBuild.found_id("rapier", "common", "copper", -7), SwingBuild.found_id("rapier", "rare", "bronze", 6), SwingBuild.found_id("rapier", "epic", "bronze", 9, effect)] + SwingBuild.UNIQUE_PARTS:
		out.append([Rarity.part_thing(id), 1])
	return out


## A tile far from everybody for drop number k.
func _far(g, k: int) -> Vector2:
	return (Vector2(g.map.mouth) + Vector2(-14 + (k % 15) * 2, 14 + (k / 15) * 2)) * TILE


## What is where, as text in an order of its own (a drop's place is not asked: it is moved to clear ground).
func _all_of(g) -> Dictionary:
	var out := {}
	for i in who.size():
		var h = g.tools.hands[i]
		var kit = g.gear.kits[i]
		out["inventory %d" % (i + 1)] = str(h.bag.slots)
		var spots: Array = h.places.keys().map(func(id): return [id, h.places[id]])
		spots.sort()
		out["bar %d" % (i + 1)] = str([h.items, spots])
		out["worn %d" % (i + 1)] = str([kit.worn, kit.armour, kit.boots])
	var stores: Array = []
	for ch in g.loot.chests:
		if bool(ch["store"]):
			stores.append(ch["slots"])
	out["chests put down"] = str(stores)
	out["the land's chests"] = str(g.loot.left_data())
	var ground: Array = g.loot.drops.lying.map(func(d): return [str(d["item"]), int(d["n"])])
	ground.sort()
	out["ground"] = str(ground)
	return out


func _same(was: Dictionary, now: Dictionary, when: String) -> void:
	for place in was:
		_check(was[place] == now[place], "%s, %s: the same things and numbers%s" % [when, place, "" if was[place] == now[place] else " (%s, not %s)" % [now[place], was[place]]])


## Chest `k` of the land's stands open with these things left in it.
func _leave_in(g, k: int, slots: Array) -> void:
	g.loot.opened[int(g.loot.chests[k]["plan"]["id"])] = true
	g.loot.chests[k]["state"] = 2
	g.loot.chests[k]["left"] = slots


func _round() -> void:
	_fresh(2)
	var g = await _play()
	var all := _everything()
	_check(all.size() > 90 and all.all(func(s): return Rarity.known(s[0])), "one of every thing there is: %d of them, %d weapon parts" % [all.size(), all.filter(func(s): return Rarity.is_part(s[0])).size()])
	# Two players' inventories: every thing in one of them, a part of every sort in both.
	var mine: Array = all.filter(func(s): return Rarity.is_part(s[0]))
	for i in 2:
		var half := all.filter(func(s): return not Rarity.is_part(s[0])).slice(0, 60) if i == 0 else all.filter(func(s): return not Rarity.is_part(s[0])).slice(60)
		g.tools.bag_of(i).slots = (mine + half).duplicate(true)
		_check(g.tools.bag_of(i).slots.size() <= Bag.MOST, "(player %d carries %d)" % [i + 1, g.tools.bag_of(i).slots.size()])
	# All of them once more in chests put down, and once more on the ground.
	var rest := all.duplicate(true)
	var n := 0
	while not rest.is_empty():
		var took: int = g.loot.store_by_cave(rest)
		if took == 0:
			break
		rest = rest.slice(took)
		n += 1
	_check(rest.is_empty() and n >= 5, "all of them lie in %d chests put down" % n)
	for k in all.size():
		g.loot.drops.drop(str(all[k][0]), int(all[k][1]), _far(g, k), k % 2 == 1)
	_check(g.loot.drops.lying.size() == all.size(), "and on the ground (%d)" % g.loot.drops.lying.size())
	# Two of the land's chests, coins among the things.
	_leave_in(g, 0, [["coins", 140], mine[1].duplicate(), ["tin_ore", 5], ["tin_helm", 1], ["lucky_copper", 1], ["potion", 2]].slice(0, Loot.CHEST_COLS * Loot.CHEST_ROWS))
	_leave_in(g, 1, [mine[3].duplicate(), ["bronze_bar", 2]])
	# The bar, and what is worn.
	for i in 2:
		var carried: Array = g.tools.bag_of(i).slots.map(func(s): return s[0]).filter(func(id): return id in Tools.USABLE)
		for k in mini(carried.size(), g.tools.hands[i].items.size()):
			g.tools.hands[i].items[k] = carried[k]
			g.tools.hands[i].places[carried[k]] = k
		g.gear.kits[i].armour["head"] = "copper_helm"
		g.gear.kits[i].worn = [{"id": "lucky_copper", "x": 0, "y": 0, "rot": 0}]
		g.gear.kits[i].boots = "wanderer_boots"
	await _frames(2)
	var was := _all_of(g)
	for when in ["played again", "and once more"]:
		await _stop(g)
		g = await _play()
		_same(was, _all_of(g), when)
	await _stop(g)
	_bars()


## Every thing that can go on the bar, a bar at a time.
func _bars() -> void:
	var tools = Tools.new()
	tools.hands = [Tools.Hand.new()]
	var h = tools.hands[0]
	var wrong: Array = []
	for from in range(0, Tools.USABLE.size(), h.items.size()):
		for k in h.items.size():
			h.items[k] = Tools.USABLE[from + k] if from + k < Tools.USABLE.size() else ""
		h.places = {h.items[0]: 0}
		var was := str([h.items, h.places])
		tools.set_hand_data(0, JSON.parse_string(JSON.stringify(tools.hand_data(0))))
		if str([h.items, h.places]) != was:
			wrong.append(was)
	_check(wrong.is_empty(), "every thing that goes on the bar is there again (%d) %s" % [Tools.USABLE.size(), wrong])
	tools.free()


# --- Older names ----------------------------------------------------------------------------------------------------------

## The world and the first character on the disk, changed by `how` (character, world): a save as another version wrote it.
func _rewrite(how: Callable) -> void:
	var c := Save.read(Save.CHARACTERS, who[0])
	var w := Save.read(Save.WORLDS, where)
	how.call(c, w)
	Save.write(Save.CHARACTERS, c)
	Save.write(Save.WORLDS, w)


## Saves a world with these slots everywhere a thing can lie, as a version that knew no better wrote it.
func _everywhere(slots: Array, bar: Array) -> void:
	_fresh(1)
	var g = await _play()
	g.loot.store_by_cave([["stone", 3]])
	_leave_in(g, 0, [["stone", 3]])
	g.loot.drops.drop("stone", 3, _far(g, 3))
	await _stop(g)
	_rewrite(func(c: Dictionary, w: Dictionary) -> void:
		c["bag"] = slots.duplicate(true)
		c["held"] = slots.map(func(s): return s[0])
		c["hotbar"] = bar.duplicate()
		c["places"] = {}
		for id in bar:
			c["places"][id] = bar.find(id)
		(w["stores"][0] as Dictionary)["slots"] = slots.duplicate(true)
		for id in w["chest_left"]:
			w["chest_left"][id] = slots.duplicate(true)
		var at: Dictionary = w["drops"][0]
		w["drops"] = slots.map(func(s): return {"item": s[0], "n": s[1], "x": at["x"], "y": at["y"], "walk": false}))


func _names() -> void:
	await _everywhere([["leather", 2], ["small_hide", 4], ["hide_small", 98]], ["leather", "potion", "small_hide", "passive_blank"])
	var want := str([["hide_small", 2], ["hide_small", 4], ["hide_small", 98]])
	for when in ["opened", "opened again"]:
		var g = await _play()
		var bag: Bag = g.tools.bag_of(0)
		_check(bag.count("hide_small") == 104 and bag.slots.all(func(s): return s[0] == "hide_small"), "%s: 104 small hides in the inventory (%s)" % [when, bag.slots])
		var store: Array = g.loot.left_in(g.loot.chests.size() - 1, 0)
		_check(str(store) == want, "in a chest of one's own (%s)" % [store])
		_check(str(g.loot.left_in(0, 0)) == want, "in a chest of the land's (%s)" % [g.loot.left_in(0, 0)])
		var ground: Array = g.loot.drops.lying.map(func(d): return [d["item"], d["n"]])
		_check(str(ground) == want, "on the ground (%s)" % [ground])
		var h = g.tools.hands[0]
		_check(not "leather" in h.items and not "small_hide" in h.items and not h.places.has("leather"), "nothing of the old names on the bar (%s, %s)" % [h.items, h.places])
		_check(bag.has_held("hide_small") and not bag.seen.has("leather") and not bag.seen.has("small_hide"), "and what they have held is a small hide (%s)" % [bag.seen.keys()])
		await _stop(g)


# --- What this game does not know -----------------------------------------------------------------------------------------

func _strange() -> void:
	var odd := [["moon_cheese", 3], ["part:no_such_blade:0", 1], ["part:rapier~rare~moonsilver~6:0", 1]]
	await _everywhere(odd, ["moon_cheese"])
	_rewrite(func(c: Dictionary, _w: Dictionary) -> void:
		c["worn"] = [["moon_ring", 0, 0, 0]]
		c["armour"] = {"head": "moon_hat"})
	for when in ["opened", "opened again"]:
		var g = await _play()
		var bag: Bag = g.tools.bag_of(0)
		_check(str(bag.slots) == str(odd + [["moon_ring", 1], ["moon_hat", 1]]), "%s: things this game does not know are kept in the inventory, those that were worn too (%s)" % [when, bag.slots])
		_check(str(g.loot.left_in(g.loot.chests.size() - 1, 0)) == str(odd) and str(g.loot.left_in(0, 0)) == str(odd), "in both sorts of chest (%s, %s)" % [g.loot.left_in(g.loot.chests.size() - 1, 0), g.loot.left_in(0, 0)])
		_check(str(g.loot.drops.lying.map(func(d): return [d["item"], d["n"]])) == str(odd), "and on the ground")
		await _frames(4)      # (drawn: nothing to see, and no error)
		if when == "opened again":
			_check(g.loot.keep_parts(0).is_empty() and bag.count("part:no_such_blade:0") == 1, "the forge does not take a part it does not know")
			var lay: int = g.loot.drops.lying.size()
			_check(g.loot.drops.let_go(0, "moon_cheese", 3) == 3 and g.loot.drops.lying.size() == lay + 1, "one put down out of the inventory lies there")
			_check(g.loot.drops.take(g.loot.drops.lying[-1], 0) and bag.count("moon_cheese") == 3, "and can be picked up")
			g.loot.take_up(g.loot.chests.size() - 1, 0)
			_check(g.loot.drops.lying.size() == lay + odd.size(), "a chest taken up spills them")
		await _stop(g)
