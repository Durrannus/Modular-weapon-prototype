extends SceneTree
## Checks for what the Game Bible had and the game had not (23 December): the Feathered Boots, the Dowsing Rod, what Pip
## sells once Rattlecrown is beaten, accessory stashes, bats and bigger packs at night, a rare elite, Nib and the hidden
## rooms, and the small words that went with them.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_finds.gd [-- only=plans|boots|pip|rod|stash|nib|night|elite|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Night := preload("res://scripts/highlands/night.gd")
const NightBats := preload("res://scripts/highlands/night_bats.gd")
const Raids := preload("res://scripts/highlands/night_raids.gd")
const Bat := preload("res://scripts/foes/bat.gd")
const RareElites := preload("res://scripts/highlands/rare_elites.gd")
const Dowsing := preload("res://scripts/highlands/dowsing.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const Errands := preload("res://scripts/highlands/errands.gd")
const StashPlan := preload("res://scripts/highlands/stash_plan.gd")
const StationScreen := preload("res://scripts/ui/station_screen.gd")
const Nib := preload("res://scripts/highlands/nib.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Shop := preload("res://scripts/ui/shop.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const TILE := 32.0
const WORLD := 424242
const SEEDS := [1, 7, 77, 4242]

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_finds_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _until(done: Callable, most: int) -> int:
	for i in most:
		if done.call():
			return i
		await physics_frame
	return -1


func _game(seed_value: int, players := 1, foes := false, save := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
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
	p.reset_physics_interpolation()


func _prompt(g, text: String, i := 0) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(i)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(i)) and (it["at"] as Vector2).distance_to(g.players[i].global_position + Vector2(0, 14)) < float(it["radius"]):
			return true
	return false


func _run() -> void:
	await _frames(2)
	for part in ["plans", "boots", "pip", "rod", "stash", "nib", "night", "elite", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	print("%s  the Bible's small missing things: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where the stashes lie -------------------------------------------------------------------------------------------

func _plans() -> void:
	for seed_value in SEEDS:
		var g = _game(seed_value)
		await _frames(4)
		var plan: Array = g.stash_plan
		var mouth := Vector2(g.map.mouth)
		_check(plan.size() >= 3 and plan.size() <= 5, "world %d: %d accessory stashes" % [seed_value, plan.size()])
		_check(plan.all(func(s): return Vector2(s["tile"]).distance_to(mouth) > 50.0 and g.map.kind(s["tile"].x, s["tile"].y - 2) == LandMap.ROCK and g.map.walkable(s["tile"].x, s["tile"].y)),
			"  each at the foot of the rocks, none near the cave")
		var held := {}
		for s in plan:
			held[s["holds"]] = true
		_check(held.size() == plan.size() and held.keys().all(func(id): return Accessories.POOL.has(id)), "  each with an accessory, no two the same")
		_check(plan.all(func(s): return g.den.nib.caches.all(func(c): return Vector2(c["tile"]).distance_to(Vector2(s["tile"])) >= 9.0)), "  none on a buried cache")
		# (The small sites, the streams, the Sparks, the mites' nests, the trees by the cave and the waystones came with others' versions.)
		var others: Array = []
		for t in g.spark_plan["spots"].map(func(o): return o["tile"]) + g.sparks.spots.map(func(o): return o.tile) + g.mite_plan.map(func(n): return n["home"]) + g.waystone_plan.map(func(w): return w["tile"]):
			others.append([Vector2(t), 9.0])
		for t in g.home_trees:
			others.append([Vector2(t[1], t[2]) / 16.0, 4.0])
		for c in SitesPlan.clear_of(g.sites_plan) + Errands.clear_of(g.map):
			others.append([Vector2(c[0]), float(c[1])])
		_check(others.size() > 20 and plan.all(func(s): return others.all(func(o): return (o[0] as Vector2).distance_to(Vector2(s["tile"])) >= o[1])), "  and clear of all %d things of the others" % others.size())
		await _end(g)


# --- The Feathered Boots ------------------------------------------------------------------------------------------------

func _boots() -> void:
	var g = _game(WORLD, 2)
	await _frames(4)
	var st = g.stations
	var bag = g.tools.bag_of(0)
	var gear = g.gear
	var p = g.players[0]
	var key := "feathered_boots"
	_check(not (key in st.keys_for("workbench", 0)), "nobody sees the recipe before they have held what it takes")
	bag.add("wanderer_boots", 1)
	bag.add("feather", 4)
	_check(key in st.keys_for("workbench", 0), "with the boots and a feather it shows at the workbench")
	_check(st.why_not(0, key) != "" and st.have(0, "feather") == 4, "five feathers are wanted (%s)" % st.why_not(0, key))
	bag.add("feather", 3)
	_check(gear.boots_on(0, "wanderer_boots") and st.have(0, "wanderer_boots") == 1 and bag.count("wanderer_boots") == 0, "the pair on your feet counts")
	_check(st.make(0, key) == "" and gear.boots_of(0) == key and bag.count("feather") == 2 and bag.count(key) == 0, "made: the worn pair is the Feathered Boots now")
	_check(is_equal_approx(gear.pace(p), 1.05), "and you walk 5% faster, the first stage's 3 kept")
	_check(st.why_not(0, key) == "You have it already.", "once")
	_check(Wares.owns(g.folk, 0, "wanderer_boots") and not ("wanderer_boots" in Wares.offered(g.folk, 0)), "Pip does not sell you the old pair again")
	var other = g.tools.bag_of(1)
	other.add("wanderer_boots", 1)
	other.add("feather", 5)
	_check(st.make(1, key) == "" and other.count(key) == 1 and other.count("wanderer_boots") == 0 and gear.boots_of(1) == "", "a pair in the inventory stays in the inventory")
	_check(gear.boots_on(1, key) and is_equal_approx(gear.pace(g.players[1]), 1.05) and gear.boots_off(1) and other.count(key) == 1, "on and off like the others")
	_check(Art.texture("items/feathered_boots_icon.png") != null and ItemArt.size("item_feathered_boots") == Vector2(16, 16), "they have their picture")
	_other_pairs(st, g, key)
	var kept: Dictionary = gear.kit_data(0)
	gear.set_kit_data(0, {})
	gear.set_kit_data(0, kept)
	_check(gear.boots_of(0) == key, "and are in the character's save")
	await _end(g)


## Made out of the pair it takes, wherever that is; any other pair is left alone (31 December: a second kind came with the woodcutter).
func _other_pairs(st, g, key: String) -> void:
	var bag = g.tools.bag_of(1)
	var gear = g.gear
	var none := func():
		bag.slots.clear()
		gear.kits[1].boots = ""
	none.call()
	bag.add("feather", 5)
	bag.add("wanderer_boots", 1)
	gear.kits[1].boots = "mossweave_boots"
	_check(st.make(1, key) == "" and gear.boots_of(1) == "mossweave_boots" and bag.count(key) == 1 and bag.count("wanderer_boots") == 0, "Mossweave Boots on your feet stay there while the pair in the bag is made better")
	none.call()
	bag.add("feather", 5)
	bag.add("mossweave_boots", 1)
	gear.kits[1].boots = "wanderer_boots"
	_check(st.make(1, key) == "" and gear.boots_of(1) == key and bag.count("mossweave_boots") == 1 and bag.count(key) == 0, "and the other way round the worn pair is made better and the Mossweave Boots stay in the bag")
	none.call()
	g.loot.learn(1, "mossweave")
	var bench := _better_bench(g, 1)
	var needs: Dictionary = st.needs_of("mossweave_boots")
	for item in needs:
		bag.add(str(item), int(needs[item]))
	gear.kits[1].boots = "wanderer_boots"
	_check(st.make(1, "mossweave_boots", bench) == "" and gear.boots_of(1) == "wanderer_boots" and bag.count("mossweave_boots") == 1, "making Mossweave Boots takes no pair off your feet")
	none.call()
	bag.add("stone", 999999)
	var full: bool = bag.room("mossweave_boots") == 0
	gear.kits[1].boots = "wanderer_boots"
	bag.slots[0] = ["hide_large", 40]
	bag.slots[1] = ["moor_moss", 40]
	bag.slots[2] = ["bog_myrtle", 40]
	_check(full and st.make(1, "mossweave_boots", bench) == "There is no room in your inventory." and bag.count("hide_large") == 40, "with no room for the new pair it is not made, and nothing is taken (\"%s\")" % st.why_not(1, "mossweave_boots", [], bench))
	none.call()


# --- Pip, once Rattlecrown has been beaten -------------------------------------------------------------------------------

func _pip() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var folk = g.folk
	var nib = g.den.nib
	var purse = g.loot.purses[0]
	folk.pip = 3
	folk.kept_open = true
	folk.shop.who = 0
	var before: Array = folk.shop.items()
	_check(folk.second_ware() == "" and not ("cache_map" in before) and before.filter(func(x): return Accessories.has(x)).size() == 1, "before the boss he has one accessory and no map")
	purse.coins = 500
	_check(folk.buy(0, "cache_map") != "" and purse.coins == 500, "(and sells none)")
	folk.crown().beaten = 1
	var after: Array = folk.shop.items()
	var two: Array = after.filter(func(x): return Accessories.has(x))
	_check(two.size() == 2 and two[0] != two[1] and "cache_map" in after, "after him: two accessories and a buried-cache map (%s)" % ", ".join(two))
	var top := 0
	var seen := true
	for k in range(17) + range(16, -1, -1):
		top = Shop.top_for(k, 17, top)
		seen = seen and k / Shop.COLS >= top and k / Shop.COLS < top + Shop.ROWS_MOST
	_check(seen and top == 0 and Shop.top_for(7, 8, 0) == 0, "with more than two rows of four it scrolls, and the picked thing always shows")
	await _shop_by_hand(g, folk.shop)
	for level in 12:
		g.levels.level = level
		_check(folk.second_ware() != folk.ware(), "(level %d: never the same one twice)" % level)
	g.levels.level = 0
	_check("shovel" in after, "and a shovel for it, though nobody has won Nib")
	_check(nib.crosses().is_empty(), "no cross on the map yet")
	_check(folk.buy(0, "cache_map") == "" and purse.coins == 500 - Wares.MAP_PRICE and nib.crosses().size() == 1 and g.tools.bag_of(0).count("cache_map") == 0, "bought, a cross is on the map and nothing in the inventory")
	var k: int = range(nib.caches.size()).filter(func(n): return nib.caches[n]["state"] == "found")[0]
	_check(nib.caches[k]["node"].visible and nib.caches.all(func(c): return Vector2(c["tile"] - g.map.mouth).length() >= Vector2(nib.caches[k]["tile"] - g.map.mouth).length()), "it is the nearest to the cave")
	g.tools.bag_of(0).add("shovel", 1)
	var memory: int = purse.memory
	_check(nib.dig(k, 0), "it can be dug up")
	await _frames(100)
	_check(purse.memory == memory + int(Nib.CACHE_MEMORY) and nib.crosses().is_empty(), "it holds Memory too, and the cross goes")
	var spent: int = purse.coins
	for n in 9:
		folk.buy(0, "cache_map")
	spent -= purse.coins
	_check(nib.hidden() == 0 and not ("cache_map" in folk.shop.items()) and folk.buy(0, "cache_map") != "", "when all are known he has no more maps")
	_check(spent == Wares.MAP_PRICE * 9 and nib.data()["caches"].size() == 10, "ten maps, ten caches, kept with the world")
	await _end(g)


## The longest stock there is, by controller, by the mouse's wheel and by the mouse, and turned to what he buys and back.
func _shop_by_hand(g, shop) -> void:
	g.owned[0].append(SwingBuild.found_id("dagger", "common", "tin", 0))
	shop.open(0)
	for i in 20:
		await process_frame
	var n: int = shop.items().size()
	var met := {}
	# (Along each row and round to its start, then down to the next: four to a row since version 160.)
	for k in ceili(float(n) / float(shop.COLS)) * (shop.COLS + 1):
		met[shop.row] = true
		_push(shop, JOY_BUTTON_DPAD_DOWN if k % (shop.COLS + 1) == shop.COLS else JOY_BUTTON_DPAD_RIGHT)
		await process_frame
		if not shop.rects.any(func(r): return int(r[1]) == shop.row):
			met["lost"] = true
	_check(n > 12 and met.size() == n and not met.has("lost"), "a controller gets to all %d things, and the picked one is always drawn (%d)" % [n, met.size()])
	while shop.row >= shop.COLS:
		_push(shop, JOY_BUTTON_DPAD_UP)
	await process_frame
	await process_frame
	for k in shop.ROWS_MOST:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		w.pressed = true
		shop._input(w)
	await process_frame
	await process_frame
	_check(shop.top > 0 and shop.rects.any(func(r): return int(r[1]) >= shop.ROWS_MOST * shop.COLS) and shop.rects.all(func(r): return shop.CLOTH.encloses(r[0])), "the wheel scrolls it, and what shows is what the mouse can press (from row %d)" % shop.top)
	_push(shop, JOY_BUTTON_X)
	await process_frame
	_check(shop.selling and shop.top == 0 and shop.row == 0 and shop.items().size() == 1, "X: what he buys, from its top")
	_push(shop, JOY_BUTTON_X)
	await process_frame
	_check(not shop.selling and shop.items().size() == n and shop.row == 0, "and back")
	shop.close()


func _push(shop, button: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		shop._input(e)


# --- The Dowsing Rod -----------------------------------------------------------------------------------------------------

func _rod() -> void:
	_check(Accessories.POOL.has("dowsing_rod") and Accessories.POOL.size() == Accessories.ORDER.size(), "the rod can be found like the others")
	var g = _game(WORLD)
	await _frames(4)
	var rod = g.dowsing
	var nib = g.den.nib
	var p = g.players[0]
	var c: Dictionary = nib.caches[1]
	_stand(p, c["at"] + Vector2(5.0 * TILE, 0))
	g.tools.bag_of(0).add("dowsing_rod", 1)
	await _frames(40)
	_check(rod.wearers().is_empty() and rod.glints.is_empty() and not rod.visible, "carried, it does nothing")
	_check(g.gear.wear(0, "dowsing_rod", 0, 0, 0), "in the satchel:")
	await _frames(90)
	_check(rod.glints.has("cache1") and float(rod.glints["cache1"][1]) > 0.9 and rod.visible, "a buried cache five tiles off glints")
	_check(str(c["state"]) == "" and not c["node"].visible, "it is not found by that")
	_check(rod._near < 6.0, "and the rod hums")
	_stand(p, c["at"] + Vector2(TILE, 0))
	var got := await _until(func(): return str(c["state"]) == "found", 60)
	_check(got >= 0 and c["node"].visible and g.loot.said == Dowsing.SAYS, "walk over it and it is found (%s)" % g.loot.said)
	_check(g.folk.shovel_for(0), "and Pip has a shovel for you, Nib or no Nib")
	_stand(p, c["at"] + Vector2(Dowsing.REACH + 3.0, 0) * TILE)
	got = await _until(func(): return not rod.glints.has("cache1"), 120)
	_check(got > 20, "walk off and the glint fades, it is not cut off (%d ticks)" % got)
	if not g.stash_plan.is_empty():
		_stand(p, g.stashes.at(0) + Vector2(60, 40))
		await _frames(80)
		_check(rod.glints.has("stash0"), "a stash glints")
		g.stashes.undo(0, 0)
		await _frames(80)
		_check(not rod.glints.has("stash0"), "until it is undone")
	if g.pages.state.has("body"):
		_stand(p, g.pages.at("body") + Vector2(60, 40))
		await _frames(80)
		_check(rod.glints.has("body"), "and so does the keeper who sat down")
	await _end(g)


# --- The stashes ----------------------------------------------------------------------------------------------------------

func _stash() -> void:
	var g = _game(WORLD, 2)
	await _frames(4)
	var s = g.stashes
	var id: String = g.stash_plan[0]["holds"]
	var p = g.players[0]
	_stand(p, s.at(0) + Vector2(0, 26))
	_stand(g.players[1], s.at(0) + Vector2(30, 30))
	await _frames(4)
	_check(_prompt(g, "Undo the bundle"), "you stand before a bundle")
	_check(s.holds(g.stash_plan[0]["tile"]) and not s.holds(g.stash_plan[0]["tile"] + Vector2i(4, 0)), "nothing can be built on it")
	_check(s.undo(0, 0) and g.loot.drops.has(id), "undone, the %s lies there in its beam, one for the squad" % Accessories.name_of(id))
	_check(not s.undo(0, 0) and not _prompt(g, "Undo the bundle"), "once")
	if g.stash_plan.size() > 1:
		var next: String = g.stash_plan[1]["holds"]
		for i in 2:
			g.tools.bag_of(i).add(next, 1)
		_stand(p, s.at(1) + Vector2(0, 26))
		await _frames(2)
		s.undo(0, 1)
		_check(not g.loot.drops.has(next) and g.loot.said.contains("coins instead"), "one everybody has is coins instead (%s)" % g.loot.said)
	await _end(g)


# --- Nib at a hidden room ---------------------------------------------------------------------------------------------------

func _nib() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var nib = g.den.nib
	var p = g.players[0]
	var nav = nib._nav()
	nib.won = true
	nib.owner_i = 0
	var tried := 0
	var room := -1
	for v in g.map.veils.size():
		var veil: Dictionary = g.map.veils[v]
		if not bool(veil.get("hidden", false)) or veil.has("hut") or veil.has("cellar") or veil["wall"].x < 0:
			continue
		for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var o: Vector2i = veil["wall"] + d
			if nav.is_free(o):
				tried += 1
				if room < 0:
					room = v
					_stand(p, (Vector2(o) + Vector2(0.5, 0.5)) * TILE)
				break
	_check(tried >= 3, "%d hidden rooms on this land have a wall he can stand before" % tried)
	for c in nib.caches:
		c["state"] = "dug"            # (none to run to first)
	nib.at = p.global_position + Vector2(0, 14)
	nib._be("follow")
	var got := await _until(func(): return nib.mode == "wall_bark", 240)
	_check(got >= 0 and nib._wall == room, "beside its wall he runs to it and barks (%d ticks)" % got)
	_check(g.loot.said == Nib.SAYS["wall"] and not nib.can(0), "and you are told: %s" % g.loot.said)
	_check(not g.map.opened.has(room), "the room is still there to be dug into")
	got = await _until(func(): return nib.mode == "follow", 700)
	_check(got >= 0, "then he is yours again")
	await _frames(120)
	_check(nib.mode == "follow", "and does not bark at the same wall over and over")
	nib._walls.clear()
	g.map.opened.append(room)
	await _frames(60)
	_check(nib.mode == "follow", "nor at a room that has been found")
	_check(range(g.map.veils.size()).filter(func(v): return g.map.veils[v].has("hut") or g.map.veils[v].has("cellar")).size() > 0, "(the hut and the cellars are there, and he keeps quiet about them)")
	await _end(g)


# --- The night ----------------------------------------------------------------------------------------------------------------

## Darren, 26 December: "make them swoop at you random intervals", "then ccircle you wehn not swooping".
func _circling(flock: Array, p) -> void:
	var gone_round := {}               # bat -> the angle it has gone round p while it was not swooping
	var was := {}
	var waits: Array = []
	var since := {}
	var far: Array = []
	for n in 1500:
		await physics_frame
		for b in flock:
			if not is_instance_valid(b) or b.dead:
				continue
			var off: Vector2 = b.global_position - p.global_position
			if b.mode == "hover":
				if since.has(b) and float(since[b]) > 1.0:
					far.append(off.length())
					if was.has(b):
						gone_round[b] = float(gone_round.get(b, 0.0)) + angle_difference(float(was[b]), off.angle())
				was[b] = off.angle()
				since[b] = float(since.get(b, 0.0)) + 1.0 / 60.0
			else:
				was.erase(b)
				if float(since.get(b, 0.0)) > 0.0:
					waits.append(float(since[b]))
				since[b] = 0.0
		if n % 200 == 199:
			night_long(flock)
	_check(gone_round.size() == flock.size() and gone_round.values().all(func(a): return absf(a) > PI) and (gone_round.values().all(func(a): return a > 0.0) or gone_round.values().all(func(a): return a < 0.0)),
		"between swoops they go round you, all the same way (%s of a turn)" % str(gone_round.values().map(func(a): return snappedf(a / TAU, 0.1))))
	far.sort()
	_check(far.size() > 100 and absf(float(far[far.size() / 2]) - Bat.CIRCLE) < 25.0, "in a wide ring (%.0f from you)" % (far[far.size() / 2] if not far.is_empty() else 0.0))
	waits.sort()
	_check(waits.size() >= 6 and float(waits[-1]) - float(waits[0]) > 1.5, "and swoop when it suits them, no two waits alike (%d swoops, %.1f to %.1f s apart)" % [waits.size(), waits[0], waits[-1]])


## (The flock stays as long as a check looks at it.)
func night_long(flock: Array) -> void:
	for b in flock:
		if is_instance_valid(b) and b.pack != null:
			bats_now.left = 30.0


var bats_now


## A stand-in for night.gd: what night_raids.gd asks of it, and nothing else.
class QuietNight:
	extends RefCounted
	const TRY_AGAIN := 6.0
	var dark := false
	var foes := {"on": true}
	var bats = self
	var clock := 0.0
	var on_until := -1.0
	var came: Array = []                # [when, "hounds" or "bats", when it was over]
	var someone = "somebody"

	func attacked() -> bool:
		return clock < on_until

	func hunted():
		return someone

	func howl(_p) -> bool:
		return _start("hounds", 45.0)

	func come(_p) -> bool:
		return _start("bats", 30.0)

	func _start(kind: String, lasts: float) -> bool:
		on_until = clock + lasts
		came.append([clock, kind, on_until])
		return true


## Two hundred nights of the clock alone (night_raids.gd), at the game's own numbers.
func _nights() -> void:
	var day := LandLight.day_len()
	LandLight.fixed = -1.0
	var most := 0
	var least := 99
	var nearest := 9999.0
	var last := 0.0
	var kinds := {}
	var mixed := true
	var starts: Array = []
	for n in 200:
		var q := QuietNight.new()
		var r = Raids.new()
		r.night = q
		LandLight.clock = day * 0.63
		LandLight.night = 0.25
		while LandLight.clock > day * 0.6 and LandLight.clock < day * 0.999:
			LandLight.tick(0.1)
			q.clock += 0.1
			if LandLight.dark() != q.dark:
				q.dark = LandLight.dark()
				if q.dark:
					r.dusk()
					q.set_meta("dusk", q.clock)
			r.tick(0.1)
		most = maxi(most, q.came.size())
		least = mini(least, q.came.size())
		starts.append(float(q.came[0][0]) - float(q.get_meta("dusk")) if not q.came.is_empty() else -1.0)
		for k in q.came.size():
			kinds[q.came[k][1]] = int(kinds.get(q.came[k][1], 0)) + 1
			last = maxf(last, float(q.came[k][0]) - float(q.get_meta("dusk")))
			if k > 0:
				nearest = minf(nearest, float(q.came[k][0]) - float(q.came[k - 1][2]))
				mixed = mixed and q.came[k][1] != q.came[k - 1][1]
	_check(most == 2 and least >= 1, "a night has two attacks (%d at most, %d at least in 200 nights)" % [most, least])
	_check(nearest >= 70.0 - 0.1, "never sooner than 70 s after the last was over (%.2f s, looked at ten times a second)" % nearest)
	_check(mixed and absf(float(int(kinds["bats"]) - int(kinds["hounds"]))) < 60.0, "hounds and bats take turns (%s)" % str(kinds))
	starts.sort()
	_check(float(starts[0]) >= 25.0 and float(starts[-1]) <= 51.0, "the first comes %.0f to %.0f s into the dark" % [starts[0], starts[-1]])
	_check(last < 0.3125 * day - Raids.LATE + 1.0, "none sets out just before dawn (the last %.0f s into the dark)" % last)
	# Nobody out on the land: none comes, and none is used up.
	var q := QuietNight.new()
	var r = Raids.new()
	r.night = q
	q.dark = true
	q.someone = null
	LandLight.fixed = 1.0
	r.dusk()
	for n in 1200:
		q.clock += 0.1
		r.tick(0.1)
	_check(q.came.is_empty() and r.left == 2, "with everybody at home there is none, and none is used up")
	q.someone = "somebody"
	for n in 70:
		q.clock += 0.1
		r.tick(0.1)
	_check(q.came.size() == 1, "it comes once somebody is out there again")


func _night() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(4)
	var night = g.night
	var bats = night.bats
	bats_now = bats
	var p = g.players[0]
	var first := Raids.FIRST
	var apart := Raids.APART
	Raids.HOUNDS = 0
	Raids.FIRST = 0.3
	Raids.APART = 0.3
	Raids.LOOSE = 0.0
	Raids.MOST = 9
	var mouth := Vector2(g.map.mouth) * TILE
	_check(night.pack_size(mouth) == 4 and night.pack_size(mouth + Vector2(160.0 * TILE, 0)) == 5, "four hounds hunt together at night, five far out")
	_stand(p, mouth + Vector2(0, 90))
	LandLight.fixed = 1.0
	await _frames(420)
	_check(bats.flocks == 0, "no bats in the safe hills")
	var out := _open(g, 55.0)
	LandLight.fixed = 0.0
	await _frames(4)
	_stand(p, out)
	g.rig.snap()
	p.hp = 1000.0
	p.max_hp = 1000.0
	await _frames(200)
	_check(bats.flocks == 0, "none by day")
	LandLight.fixed = 1.0
	var got := await _until(func(): return bats.pack != null, 900)
	_check(got >= 0 and bats.flocks == 1, "in the dark, out on the moor, they come (%d ticks)" % got)
	if bats.pack != null:
		var flock: Array = bats.pack.members.duplicate()
		_check(flock.size() >= 2 and flock.size() <= 3 and flock.all(func(b): return b.global_position.distance_to(p.global_position) > 600.0), "%d of them, from past the edge of the screen" % flock.size())
		var memory: int = g.loot.purses[0].memory
		var hp: float = p.hp
		got = await _until(func(): return p.hp < hp, 1200)
		_check(got >= 0, "they swoop and nip (%d ticks)" % got)
		await _circling(flock, p)
		_check(flock.all(func(b): return is_instance_valid(b) and b.max_hp == Bat.NIGHT_HP and b.show_bar), "a night bat has %d health and a bar for it" % int(Bat.NIGHT_HP))
		for b in flock:
			if is_instance_valid(b) and not b.dead:
				b.take_hit(Bat.NIGHT_HP, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(10)
		_check(bats.pack == null and not g.foes.packs.has(NightBats.KEY) and g.loot.purses[0].memory == memory, "killed, they leave nothing behind")
	got = await _until(func(): return bats.pack != null, 900)
	_check(got >= 0, "more come later")
	LandLight.fixed = 0.0
	await _frames(6)
	_check(bats.pack == null and get_nodes_in_group("bats").all(func(b): return b.leaving or b.dead), "at dawn they are gone")
	LandLight.fixed = 1.0
	await _until(func(): return bats.pack != null, 900)
	_stand(p, mouth + Vector2(0, 90))
	await _frames(6)
	_check(bats.pack == null, "and when you are home")
	Raids.HOUNDS = 1
	Raids.FIRST = first
	Raids.APART = apart
	Raids.LOOSE = 25.0
	Raids.MOST = 2
	_nights()
	# Round the fires: the same goblin, the same dice, by day and in the dark.
	var foe = null
	for i in g.foes.plan.size():
		if str(g.foes.plan[i]["what"]) == "goblins" and not g.foes.plan[i].has("room"):
			var pack = g.foes._wake(i)
			if not pack.members.is_empty():
				foe = pack.members[0]
				break
	_check(foe != null, "a goblin to watch")
	if foe != null:
		var kept: Array = Foe.fires
		Foe.fires = [foe.home + Vector2(40, 0)]
		var sat := {}
		for dark in [false, true]:
			Pack.wild = dark
			sat[dark] = 0
			for n in 400:
				foe.life = "stand"
				foe._next_life(foe._doings())
				if foe.life in ["to_sit", "sit"]:
					sat[dark] += 1
		Pack.wild = false
		Foe.fires = kept
		_check(sat[true] > sat[false] * 1.8 and sat[true] > 240, "a goblin with a fire goes and sits at it far more at night (%d of 400 times, %d by day)" % [sat[true], sat[false]])
	LandLight.fixed = 0.0
	await _end(g)


## Open ground this many tiles out from the cave, away from the enemies.
func _open(g, far: float) -> Vector2:
	var mouth := Vector2(g.map.mouth) * TILE
	var best := mouth
	var best_d := 0.0
	for r in range(int(far), int(far) + 40, 3):
		for s in 48:
			var at := mouth + Vector2.from_angle(TAU * float(s) / 48.0) * float(r) * TILE
			if not g.foes.nav.is_free(Nav.tile_of(at)) or g.foes.nav.steps(at, mouth) < 0:
				continue
			var near := INF
			for gr in g.foes.plan:
				near = minf(near, ((gr["home"] as Vector2) * TILE).distance_to(at))
			if near > best_d:
				best_d = near
				best = Nav.middle_of(Nav.tile_of(at))
	return best


# --- A rare elite ----------------------------------------------------------------------------------------------------------------

func _elite() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(4)
	var foes = g.foes
	var mouth := Vector2(g.map.mouth)
	var can: Array = range(foes.plan.size()).filter(func(i): return RareElites.fits(foes.plan[i], mouth))
	_check(can.size() >= 8, "%d bands on this land can have one now and then" % can.size())
	_check(can.all(func(i): return (foes.plan[i]["home"] as Vector2).distance_to(mouth) >= FoePlan.ELITE_FAR and str(foes.plan[i]["site"]) == "" and not foes.plan[i].has("room") and not foes.plan[i].has("horn")),
		"none near the cave, none of a named place's or the Scrapyard's")
	# How often, over many comings of each.
	var rare = RareElites.new()
	rare.land = WORLD
	var hits := 0
	var n := 0
	for i in can:
		for k in 60:
			rare.roll(i, foes.plan[i], mouth)
			n += 1
			if rare.group >= 0:
				hits += 1
				rare.over(rare.group)
	_check(absf(float(hits) / n - RareElites.CHANCE) < 0.02, "about one coming in twenty (%d of %d)" % [hits, n])
	RareElites.CHANCE = 1.0
	foes.on = false
	var a = foes._wake(can[0])
	var b = foes._wake(can[1])
	var elites: Array = a.members.filter(func(e): return e.elite)
	_check(elites.size() == 1 and not elites[0].has_meta("horn"), "one of the band is an elite, with no piece of the Warhorn")
	_check(b.members.all(func(e): return not e.elite), "and only one at a time in the whole land")
	var who = elites[0]
	var k: int = who.get_meta("member")
	who.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(4)
	_check(foes.rare.group == -1 and foes.fallen[can[0]].has(k), "beaten, it is over")
	RareElites.CHANCE = 0.0
	foes._sleep(can[0])
	foes.fallen.clear()
	a = foes._wake(can[0])
	_check(a.members.all(func(e): return not e.elite) and a.members.size() == (foes.plan[can[0]]["members"] as Array).size(), "and the band comes back as it always was")
	RareElites.CHANCE = 1.0
	foes._sleep(can[1])
	b = foes._wake(can[1])
	_check(b.members.any(func(e): return e.elite), "(another may have one)")
	foes._sleep(can[1])
	_check(foes.rare.group == -1, "left behind, it is over too")
	RareElites.CHANCE = 0.05
	await _end(g)


# --- The save, and the words ---------------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD)
	await _frames(4)
	g.stashes.undo(0, 0)
	g.den.nib.chart()
	var world: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var plan: Array = g.stash_plan
	var nib: Dictionary = g.den.nib.data()
	_check(world["stashes"].size() == plan.size() and int(world["stashes"][0][3]) == 1 and int(world["stashes"][1][3]) == 0, "the world's save has where each bundle lies and which is undone")
	for bad in [[1, [2], ["a", "b", "ashen_locket", 0]], [[0, 0, "no such thing", 0]], [[-4, 9, "ashen_locket", 1]]]:
		_check(StashPlan.make(g.map, [], [], {}, bad).is_empty(), "a broken save is no trouble")
	_check(nib["caches"].size() == 1 and nib["caches"][0][2] == "found", "and the cross Pip made")
	# Words.
	var st = g.stations
	g.tools.bag_of(0).add("tin_ore", 4)
	_check(st.why_not(0, "tin_bar").begins_with("It needs fuel"), "no wood: %s" % st.why_not(0, "tin_bar"))
	_check(ItemArt.size("item_wood") != Vector2.ZERO, "and the wood's picture stands before it")
	_check(st.screen.sort_of("feathered_boots") == "Boots", "the workbench calls the Feathered Boots boots")
	await _end(g)
	# The same world opened again, with a bundle moved in its save: the save is believed, not the dice.
	world["stashes"][2][0] = float(plan[2]["tile"].x + 1)
	g = _game(WORLD, 1, false, world)
	await _frames(4)
	_check(g.stash_plan.size() == plan.size() and g.stash_plan[2]["tile"] == plan[2]["tile"] + Vector2i(1, 0) and g.stash_plan[1]["holds"] == plan[1]["holds"], "opened again, they lie where the save says")
	_check(g.stashes.is_undone(0) and not g.stashes.is_undone(1), "and the one undone stays undone")
	await _end(g)
	# A world from before there were any, where somebody has dug just where the first would lie.
	world.erase("stashes")
	var there: Vector2i = plan[0]["tile"]
	world["dug"] = (world["dug"] if world.get("dug") is Array else []) + [(there.y - 2) * LandMap.SIZE + there.x]
	g = _game(WORLD, 1, false, world)
	await _frames(4)
	_check(g.stash_plan.size() >= 3 and not g.stash_plan.any(func(o): return o["tile"] == there) and g.stashes.undone.is_empty(), "an older world gets its own, all tied, none where the players have been digging")
	await _end(g)


## The workbench by the cave made better, with player i beside it: its place.
func _better_bench(g, i: int) -> int:
	var spot: Dictionary = g.stations.spot_of("workbench")
	var place: int = g.stations.place_of(spot["tile"])
	g.stations.better(place, "workbench_2")
	g.players[i].global_position = (spot["foot"] as Vector2) * Art.PIXEL + Vector2(0, 26)
	return place
