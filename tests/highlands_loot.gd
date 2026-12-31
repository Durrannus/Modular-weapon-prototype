extends SceneTree
## Chests, what enemies leave, coins and Memory (version 44). Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_loot.gd
##
## "seeds=20" looks at more lands' chests (12 otherwise). With shots=/some/folder/ (needs a window, so leave out
## --headless) it saves 640x360 frames instead: a chest opened step by step, the purse on the screen, an elite's
## loot, a full bag, and a thrown rock's shadow. "seed=123456" picks the world.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const ChestsAside := preload("res://scripts/highlands/chests_aside.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Cracks := preload("res://scripts/highlands/cracks.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const DeepPlan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const Uniques := preload("res://scripts/highlands/uniques.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Art := preload("res://scripts/art.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Make := preload("res://scripts/foes/make.gd")
const Rock := preload("res://scripts/foes/rock.gd")
const Save := preload("res://scripts/save.gd")
const Sim := preload("res://scripts/sim.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Drops := preload("res://scripts/highlands/drops.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Trade := preload("res://scripts/highlands/pips_trade.gd")
const Nib := preload("res://scripts/highlands/nib.gd")
const Den := preload("res://scripts/highlands/den.gd")
const DenRooms := preload("res://scripts/highlands/den_rooms.gd")
const Sites := preload("res://scripts/highlands/sites.gd")
const Crown := preload("res://scripts/highlands/crown.gd")
const Settle := preload("res://scripts/highlands/settle.gd")
const PackScreen := preload("res://scripts/ui/pack_screen.gd")
const TILE := 32.0
const SWING_TICKS := 29
const ROOT := "user://test_loot_saves"

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 424242
var seeds := 12
var enemy_part := float(Loot.ENEMY_PART)     # (what the game ships with, put back after each test that changes it)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
		elif a.begins_with("seeds="):
			seeds = int(a.substr(6))
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	if shot_dir != "":
		await _shots()
		quit()
		return
	_art()
	_whole_run()
	if "coins" in OS.get_cmdline_user_args():
		quit()
		return
	_plans()
	await _chest()
	await _two_players()
	await _bag_full()
	await _armour_chest()
	await _hidden_room()
	await _work()
	await _drops()
	await _saved()
	await _mined()
	await _blanks()
	await _found()
	await _keepers()
	await _ground()
	await _lab_drop()
	print("%s  chests and loot: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, players := 1, foes := false, characters: Array = [], world := {}):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.characters = characters
	g.world_save = world
	g.world_seed = seed_value
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	g.queue_free()
	await _frames(3)


func _press(p, field: String) -> void:
	await physics_frame
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


## A controller's button, pressed and let go.
func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.device = 0
		ev.button_index = button
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(3)


## Stands a player in front of a chest (just south of it), looking at it.
func _before(g, p, k: int, aside := 0.0) -> void:
	var foot: Vector2 = g.loot.chests[k]["plan"]["foot"]
	p.global_position = foot * 2.0 + Vector2(aside, 20.0)
	p.input.stick_aim = Vector2.UP
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()


func _kind(g, kind: String, skip := 0) -> int:
	for k in g.loot.chests.size():
		if str(g.loot.chests[k]["plan"]["kind"]) == kind:
			if skip == 0:
				return k
			skip -= 1
	return -1


# --- The pictures are there ---------------------------------------------------------------

func _art() -> void:
	for item in Bag.ORDER:
		_check(ItemArt.size("item_" + str(item)) == Vector2(16, 16), "the bag has a picture of %s" % item)
		_check(ItemArt.size("drop_" + str(item)) != Vector2.ZERO, "and one of it lying on the ground")
		_check(not Bag.name_of(item) in ["", item], "and a name for it")
	for name in ["drop_coins", "item_coins", "memory_mote", "hud_coin", "chest", "chest_empty", "item_horn_body", "item_horn_bell", "item_horn_mouthpiece", "drop_horn_body", "drop_horn_bell", "drop_horn_mouthpiece"]:
		_check(ItemArt.size(name) != Vector2.ZERO, "the loot art has %s" % name)
	_check(ItemArt.size("chest") == Vector2(18, 20) and ItemArt.size("memory_mote") == Vector2(7, 7) and ItemArt.size("drop_coins") == Vector2(12, 12), "one frame of a strip is measured, not the whole strip")
	_check(ItemArt.size("item_nothing") == Vector2.ZERO, "a picture nobody drew has no size")
	for piece in Loot.HORN.values():
		_check(piece in Loot.KEPT and Loot.KEPT_NAMES.has(piece), "%s is a kept thing with a name" % piece)


# --- A whole run's coins ---------------------------------------------------------------------

## Darren, 29 December 2026: "feel like coins are still too pleny/plenty". Everything a player who misses nothing gets out
## of one land, added up, against what Pip sells once: enough for the lot and some potions, never so much that nobody has
## to choose. (Before version 172 it was about 3000 coins against 368.)
func _whole_run() -> void:
	var goods := 3 * int(Folk.ACCESSORY_PRICE) + int(Folk.SHOVEL_PRICE) + int(Wares.BOOTS_PRICE)
	for id in Armour.PRICE:
		goods += int(Armour.PRICE[id])
	for seed_value in [1, 2]:
		var land := WholeLand.make(seed_value)
		var sum := {"chests": 0, "accessories twice": 0, "parts sold": 0, "elites": 0.0}
		var had := {}
		for c in land["chests"]:
			sum["chests"] += int(c["coins"])
			if had.has(c["gift"]) and str(c["gift"]) != "":
				sum["accessories twice"] += int(Loot.GIFT_COINS)
			had[c["gift"]] = true
			if str(c.get("part", "")) != "":
				sum["parts sold"] += int(Trade.WORTH.get(SwingBuild.rarity(str(c["part"])), 0))
		for group in land["groups"]:
			for member in group["members"]:
				if bool(member[1]):
					sum["elites"] += (int(Loot.ELITE_COINS_MIN) + int(Loot.ELITE_COINS_MAX)) / 2.0
		sum["caches"] = (land["den"].get("caches", []) as Array).size() * (int(Nib.CACHE_COINS_MIN) + int(Nib.CACHE_COINS_MAX)) / 2.0
		sum["Den"] = DenRooms.PRESENT.values().reduce(func(a, b): return a + b) + int(Den.LAID_COINS)
		sum["small places"] = Sites.COINS + 2 * int(Sites.GIVES["chest"][0][1])
		sum["Rattlecrown, three times"] = int(Crown.FIRST_COINS) + 2 * int(Crown.AGAIN_COINS)
		var all := 0.0
		for k in sum:
			all += float(sum[k])
		if "coins" in OS.get_cmdline_user_args():
			print("land %d: %d coins against %d of goods: %s" % [seed_value, roundi(all), goods, sum])
		_check(all > goods * 1.8 and all < goods * 3.4, "land %d: a whole run gives %d coins, Pip's one-time goods cost %d: he has to be chosen from (%s)" % [seed_value, roundi(all), goods, sum])


# --- Where the chests stand ----------------------------------------------------------------

func _plans() -> void:
	var total := 0
	var tight := 0
	var kinds := {}
	var slowest := 0.0
	for n in seeds:
		var seed_value := 424242 if n == 0 else 1000 + n * 7919
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var t0 := Time.get_ticks_usec()
		var plan := LootPlan.make(m, groups)
		slowest = maxf(slowest, float(Time.get_ticks_usec() - t0) / 1000.0)
		_check(str(plan) == str(LootPlan.make(m, groups)) and str(plan) == str(LootPlan.make(WholeLand.make(seed_value)["map"], groups)), "world %d: the same land gives the same chests" % seed_value)
		total += plan.size()
		var seen := m.reach(Vector2i(m.spawn))
		var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
		var lived := {}
		for g in groups:
			lived[int(g["pocket"])] = g["what"]
		var by_pocket := {}
		var firsts := 0
		var ok_ground := true
		var ok_reach := true
		var ok_clear := true
		var ok_holds := true
		var ok_potions := true
		var potions := 0
		var ok_dressed := true
		var dressed := 0
		var ok_far := true
		var copper_chests := 0
		var copper_near := 0
		var copper_most := 0
		for c in plan:
			kinds[str(c["kind"])] = int(kinds.get(str(c["kind"]), 0)) + 1
			by_pocket[int(c["pocket"])] = c
			var t: Vector2i = c["tile"]
			var p: Dictionary = m.pockets[int(c["pocket"])]
			var hid := str(c["kind"]) == "hidden"
			var open := 0
			for j in range(-1, 2):
				for i in range(-1, 2):
					if _walkable_under(m, t.x + i, t.y + j):
						open += 1
			if not _walkable_under(m, t.x, t.y) or (open < 9 and not hid) or open < 4:
				ok_ground = false
			if open < 9:
				tight += 1
			if m.reached(seen, t.x, t.y) == hid or (m.veil_at(t.x, t.y) >= 0) != hid:
				ok_reach = false
			var foot: Vector2 = c["foot"]
			if foot != Vector2(t.x * 16 + 8, t.y * 16 + 12) or int(c["id"]) != int(c["pocket"]):
				ok_ground = false
			for th in m.things + (m.veils[m.veil_at(t.x, t.y)]["things"] as Array if hid else []):
				if Painter.things.get(str(th["n"]), {}).has("solid") and absf(float(th["x"]) - foot.x) < 12.0 and absf(float(th["y"]) - foot.y) < 6.0:
					ok_clear = false
			if int(c["coins"]) < 1 or int(c["memory"]) < 1 or (c["items"] as Array).is_empty():
				ok_holds = false
			# Nearer the cave than the Old Quarry a chest holds no copper (version 94): its tin and what was copper are
			# one stack of tin (a hidden room's, that held both, up to twelve).
			var near_pocket := (p["at"] as Vector2).distance_to(cave) < m.copper_from
			for it in c["items"]:
				if str(it[0]) == "potion":
					potions += 1
					if int(it[1]) != (2 if str(c["kind"]) in ["hidden", "site"] else 1):
						ok_potions = false
				elif not (str(it[0]) in ["tin_ore", "copper_ore"]) or int(it[1]) < 1 or int(it[1]) > (12 if near_pocket else 6):
					ok_holds = false
				if str(it[0]) == "copper_ore":
					copper_chests += 1
					copper_most = maxi(copper_most, int(it[1]))
					if near_pocket:
						copper_near += 1
			if str(c["kind"]) == "first" and not (c["items"] as Array).has(["potion", 1]):
				ok_potions = false
			var piece := str(c.get("armour", ""))
			if piece != "":
				dressed += 1
				if not Armour.has(piece) or str(c["kind"]) == "first":
					ok_dressed = false
			var d := (p["at"] as Vector2).distance_to(cave)
			match str(c["kind"]):
				"first":
					firsts += 1
					if d < LootPlan.FIRST_FROM or d >= FoePlan.SAFE or lived.has(int(c["pocket"])):
						ok_far = false
				"guarded":
					if not lived.has(int(c["pocket"])):
						ok_far = false
				"plain":
					# (the smaller land also puts one by the moor's creatures, who start no fight, where nothing else is near)
					if str(lived.get(int(c["pocket"]), "creatures")) != "creatures" or (lived.has(int(c["pocket"])) and m.form == WorldGen.FIRST) or d < FoePlan.SAFE:
						ok_far = false
				"hidden":
					if not bool(p.get("hidden", false)) or c["tile"] != p["chest"]:
						ok_far = false
					var plain_most := roundi(float(LootPlan.COINS_MAX) * 1.3 * float(LootPlan.RING_SHARE[int(p.get("ring", 1))]))
					var stacks := 1 if (p["at"] as Vector2).distance_to(cave) < m.copper_from else 2
					if int(c["coins"]) <= roundi(float(LootPlan.COINS_MIN) * LootPlan.RICH) or str(c["gift"]) == "" \
							or (c["items"] as Array).filter(func(it): return str(it[0]) != "potion").size() != stacks or plain_most <= 0:
						ok_far = false
		_check(ok_ground, "world %d: every chest stands on open ground with open ground all round it (a hidden room's may have less)" % seed_value)
		_check(ok_reach, "world %d: every chest can be walked to from the cave, but for the hidden rooms', which are under their veils (version 72)" % seed_value)
		_check(ok_clear, "world %d: no chest stands in something" % seed_value)
		_check(ok_holds, "world %d: every chest holds coins, Memory and a little ore, never bars (Darren, 25 November)" % seed_value)
		_check(ok_potions and potions > 1 and potions < plan.size(), "world %d: healing potions in some chests, not all: always one in the first, two in a richer one (version 70; %d of %d)" % [seed_value, potions, plan.size()])
		_check(ok_dressed and dressed > 0 and float(dressed) < float(plan.size()) * 0.4, "world %d: scrap armour in a few chests, never the first (version 71; a third of the hidden rooms' since version 72; %d of %d)" % [seed_value, dressed, plan.size()])
		_check(copper_near == 0 and copper_chests > 0, "world %d: no chest in a place nearer the cave than the middle ring holds copper (version 130; %d stacks of copper in the chests farther out)" % [seed_value, copper_chests])
		_check(copper_most <= LootPlan.COPPER_MOST, "world %d: and a chest's copper is only a little (at most %d; version 130)" % [seed_value, copper_most])
		_check(ok_far and firsts == 1, "world %d: one first chest in the safe hills, the guarded ones where somebody lives, the plain ones where nobody does, the best in the hidden rooms" % seed_value)
		var sealed := 0
		var hidden := 0
		var ok_hidden := true
		for i in m.pockets.size():
			var pk: Dictionary = m.pockets[i]
			if bool(pk.get("sealed", false)):
				sealed += 1
				if bool(pk.get("hidden", false)):
					hidden += 1
				if bool(pk.get("hidden", false)) != (by_pocket.has(i) and str(by_pocket[i]["kind"]) == "hidden"):
					ok_hidden = false
		_check(ok_hidden and hidden > 3 and hidden < (sealed / 2 if m.form == WorldGen.FIRST else sealed * 2 / 3), "world %d: every hidden room has a chest, and no other place sealed in the rock has one (version 72; %d hidden rooms of %d sealed places)" % [seed_value, hidden, sealed])
		for site in ["watchpost", "quarry"]:
			var pocket := int(m.sites[site]["pocket"])
			_check(by_pocket.has(pocket) and str(by_pocket[pocket]["kind"]) == "site", "world %d: the %s has its chest" % [seed_value, site])
			if by_pocket.has(pocket):
				var plain_most := roundi(float(LootPlan.COINS_MAX) * 1.3)
				var ores := 2 if (m.sites[site]["at"] as Vector2).distance_to(cave) >= m.copper_from else 1      # (no copper nearer than the middle ring: version 130)
				_check(int(by_pocket[pocket]["coins"]) >= roundi(float(LootPlan.COINS_MIN) * LootPlan.RICH) and (by_pocket[pocket]["items"] as Array).filter(func(it): return str(it[0]) != "potion").size() == ores and int(by_pocket[pocket]["memory"]) > roundi(float(LootPlan.MEMORY) * 1.3) and plain_most > 0,
					"world %d: and it is a richer one (%s)" % [seed_value, str(by_pocket[pocket])])
		var inner := plan.filter(func(c): return int(m.pockets[int(c["pocket"])].get("ring", 1)) == 1).size()
		_check(inner >= 6 and inner <= 30 and plan.size() >= 40 and plan.size() <= 100, "world %d: a sensible number of chests (%d in the inner ring, %d in all, for %d open places)" % [seed_value, inner, plan.size(), m.pockets.size()])
	print("      %d lands: %.1f chests a land (%s), %d of them in a tight spot; the slowest plan took %.1f ms" % [seeds, float(total) / float(seeds), str(kinds), tight, slowest])
	var mean := float(total) / float(seeds)
	_check(mean >= 60.0 and mean <= 80.0, "Darren, 24 November: about 60 to 80 chests in the whole Highlands (%.1f a land)" % mean)
	_check(slowest < 300.0, "the chests of a land are worked out quickly (%.1f ms at most, while the land is forged)" % slowest)


## Can somebody stand on tile (x, y), as the land really is under any veil (version 72)?
func _walkable_under(m: LandMap, x: int, y: int) -> bool:
	var v := m.veil_at(x, y)
	if v < 0:
		return m.walkable(x, y)
	var veil: Dictionary = m.veils[v]
	var n := (veil["tiles"] as PackedInt32Array).bsearch(LandMap.key(x, y))
	var k: int = (veil["kinds"] as PackedByteArray)[n]
	return k != LandMap.WATER and not LandMap.rocky(k)


# --- A hidden room (version 72) ----------------------------------------------------------------

## Darren, 28 November: "want chests harder to find with better chest being more hidden behind a fake wall or
## something. the chest area would be covered in FOW and then when u mine the entrance the FOW lifts."
func _hidden_room() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game(0, 1, false, [who], where)
	await _frames(5)
	var m: LandMap = g.map
	var loot = g.loot
	var k := _kind(g, "hidden")
	_check(k >= 0, "the land has hidden rooms with chests in them")
	if k < 0:
		await _leave(g)
		Save.root = old_root
		return
	var c: Dictionary = loot.chests[k]["plan"]
	var p: Dictionary = m.pockets[int(c["pocket"])]
	var tile: Vector2i = c["tile"]
	var v := m.veil_at(tile.x, tile.y)
	var veil: Dictionary = m.veils[v] if v >= 0 else {}
	var wall: Vector2i = p.get("wall", Vector2i(-1, -1))
	var seen := m.reach(Vector2i(m.spawn))
	var before := Vector2i(-1, -1)
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
		if m.reached(seen, wall.x + d.x, wall.y + d.y) and m.kind(wall.x + d.x, wall.y + d.y) == LandMap.FLOOR:
			before = wall + d
	_check(v >= 0 and bool(veil["hidden"]) and m.veil_at(wall.x, wall.y) == v and m.kind(tile.x, tile.y) == LandMap.ROCK and m.kind(wall.x, wall.y) == LandMap.ROCK,
		"its room is under a veil: rock where its ground is, the chest's tile too")
	_check(before.x >= 0, "an old dug tunnel that can be walked to stops at its wall (%s)" % str(wall))
	_check(loot.veiled(k) and not (loot.chests[k]["sprite"] as Sprite2D).visible and not loot.open(k, 0), "its chest is not there to see or open")
	_check(int(roundf(g.charts.kinds_img.get_pixel(tile.x - LandMap.LOW, tile.y - LandMap.LOW).r * 255.0)) == LandMap.ROCK, "the maps show rock there too")
	var things_before := m.things.size()
	# The wall dug from the end of the tunnel, with the pickaxe.
	var pl = g.players[0]
	pl.global_position = (Vector2(before) + Vector2(0.5, 0.5)) * TILE
	pl.input.stick_aim = Vector2(wall - before)
	pl.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()
	if m.is_granite(wall.x, wall.y):
		g.tools.hands[0].belt["pickaxe"] = "bronze"   # (granite.gd: about half the far rooms are shut in it)
	g.tools.hold_tool(0, "pickaxe")
	pl.input.attack_held = true
	await _wait(func(): return m.veil_at(wall.x, wall.y) < 0, SWING_TICKS * 5)
	pl.input.attack_held = false
	await _frames(SWING_TICKS + 2)
	var back := true
	var tiles: PackedInt32Array = veil["tiles"]
	for n in tiles.size():
		if m.kinds[tiles[n]] != (veil["kinds"] as PackedByteArray)[n] or m.veil_at(LandMap.tile(tiles[n]).x, LandMap.tile(tiles[n]).y) >= 0:
			back = false
	_check(m.opened == [v] and back and not m.dug.has(LandMap.key(wall.x, wall.y)), "dug, the veil lifts: the whole room is as it was made, its wall too (it was only ever the veil)")
	_check(m.things.size() == things_before + (veil["things"] as Array).size(), "and what stood in it stands on the land again (%d things)" % (veil["things"] as Array).size())
	seen = m.reach(Vector2i(m.spawn))
	_check(m.reached(seen, tile.x, tile.y - 1) or m.reached(seen, tile.x, tile.y + 1) or m.reached(seen, tile.x - 1, tile.y) or m.reached(seen, tile.x + 1, tile.y), "the chest can be walked to now, through the tunnel")
	_check(not loot.veiled(k) and (loot.chests[k]["sprite"] as Sprite2D).visible and loot.said == g.ROOM_FOUND, "its chest is there, and the screen says so (\"%s\")" % loot.said)
	g.land.settle()
	var path: PackedVector2Array = g.foes.nav.path(pl.global_position, (Vector2(tile) + Vector2(0.5, 1.5)) * TILE)
	_check(path.size() > 1 and (path[path.size() - 1] - (Vector2(tile) + Vector2(0.5, 1.5)) * TILE).length() < TILE * 2.0, "the enemies' way-finding knows the room is open (%d steps)" % path.size())
	await _frames(2)
	_check(int(roundf(g.charts.kinds_img.get_pixel(tile.x - LandMap.LOW, tile.y - LandMap.LOW).r * 255.0)) == (veil["kinds"] as PackedByteArray)[tiles.bsearch(LandMap.key(tile.x, tile.y))], "and the maps show the room")
	_check(loot.open(k, 0) and loot.has_left(k, 0), "the chest opens")
	_check(g.save_now(), "(saved)")
	var on_disk := Save.read(Save.WORLDS, str(where["id"]))
	_check(on_disk.get("opened") is Array and (on_disk["opened"] as Array).size() == 1 and int(on_disk["opened"][0]) == v, "the world's file holds the rooms that were found (%s)" % str(on_disk.get("opened")))
	await _leave(g)
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	m = g.map
	_check(m.opened == [v] and m.veil_at(wall.x, wall.y) < 0 and m.walkable(tile.x, tile.y) and not g.loot.veiled(k) and int(g.loot.chests[k]["state"]) == 2,
		"played again, the room is open and its chest with it (opened)")
	var other := -1
	for n in m.veils.size():
		if not m.opened.has(n):
			other = n
			break
	_check(other >= 0 and int(m.veil_of.get((m.veils[other]["tiles"] as PackedInt32Array)[0], -1)) == other, "and the rooms nobody found are still veiled")
	_check(m.apply_changes({"opened": [v, 99999, "x", -1]}) == 4, "a room found twice, or one this land does not have, is passed over")
	await _leave(g)
	Save.root = old_root


# --- A chest ---------------------------------------------------------------------------------

## A chest with a piece of scrap armour in it (version 71): the piece for whoever has not got it, coins for whoever has.
func _armour_chest() -> void:
	var g = _game(424242)
	await _frames(5)
	var loot = g.loot
	var k := _kind(g, "plain")
	var c: Dictionary = loot.chests[k]["plan"]
	c["armour"] = "scrap_helm"
	c["gift"] = ""
	c["blank"] = false
	loot._fill(k, 0)
	var share: Array = loot.left_in(k, 0)
	_check(share.has(["scrap_helm", 1]) and int(share[0][1]) == int(c["coins"]), "a chest with scrap armour holds the piece for you (%s)" % str(share))
	_check(loot.take_all(k, 0) and g.tools.bag_of(0).count("scrap_helm") == 1, "(taken, it is in your inventory)")
	var k2 := _kind(g, "plain", 1)
	var c2: Dictionary = loot.chests[k2]["plan"]
	c2["armour"] = "scrap_helm"
	c2["gift"] = ""
	c2["blank"] = false
	g.gear.put_on(0, "scrap_helm")
	loot._fill(k2, 0)
	share = loot.left_in(k2, 0)
	_check(not share.has(["scrap_helm", 1]) and int(share[0][1]) == int(c2["coins"]) + int(Loot.GIFT_COINS) and loot.said.contains("Scrap helm again"), "one you wear already is coins instead (\"%s\")" % loot.said)
	await _leave(g)


func _chest() -> void:
	var g = _game(424242)
	await _frames(5)
	var loot = g.loot
	var p = g.players[0]
	_check(loot.chests.size() == g.chest_plan.size() and loot.chests.size() > 5, "the land's chests stand on it (%d)" % loot.chests.size())
	var planned := LootPlan.make(WholeLand.make(424242)["map"], FoePlan.make(g.map))
	DenPlan.move_chest(g.map, g.den_plan, planned)     # (the Hound Den's chest stands at the end of its tunnels)
	planned.append_array(g.crown_plan.get("chests", []))
	planned.append_array(GorgePlan.chests(g.map, g.gorge_plan))     # (and Echo Gorge's alcove's, last of all)
	planned.append_array(CairnPlan.chests(g.map, g.cairn_plan))     # (and Cairn Field's vault)
	planned.append_array(FaultPlan.chests(g.map, g.fault_plan))     # (and the Fault's cavern)
	planned.append_array(DeepPlan.chests(g.map, g.deep_plan))     # (and the Wyrm's hoard)
	var granite: Dictionary = g.map.granite
	Granite.lay(g.map, planned)                        # (a hidden room shut in granite holds more)
	g.map.granite = granite
	Uniques.place(planned, g.uniques)     # (the four unique weapon parts: tests/highlands_uniques.gd)
	ChestsAside.step(g.map, planned, [], [], {}, ChestsAside.data(g.chests_moved))      # (and one that a cairn hid: tests/highlands_reach.gd)
	planned.append_array(g.chest_plan.filter(func(c): return int(c["id"]) == 9206))     # (the Den's islet's: tests/highlands_den_small.gd)
	planned.append_array(Cracks.chests(g.map, g.crack_plan))     # (and the keepers' caches in the grottos)
	planned.append_array(QuarryPlan.chests(g.map, g.quarry_plan))     # (and the room behind the Quarry's rockfall)
	planned.append_array(g.chest_plan.filter(func(c): return int(c["id"]) >= 9400 and int(c["id"]) < 11000))     # (and along the ways to the forest: tests/biomes.gd)
	_check(str(g.chest_plan) == str(planned), "and they are the plan's (with the Scrapyard's two side rooms')")
	var purse = loot.purses[0]
	_check(purse.coins == 0 and purse.memory == 0 and loot.pieces_of(0).is_empty(), "somebody new has no coins, no Memory and none of the Warhorn")
	var k := _kind(g, "first")
	var c: Dictionary = loot.chests[k]["plan"]
	var tile: Vector2i = c["tile"]
	_check(not g.foes.nav.is_free(tile), "the enemies' way-finding knows a chest stands there")
	g.foes.nav.things_changed(c["foot"])
	_check(not g.foes.nav.is_free(tile), "and still does after something near it is broken")
	_check(g.foes.nav.steps(Nav.middle_of(tile + Vector2i(-1, 0)), Nav.middle_of(tile + Vector2i(1, 0))) > 0, "and there is a way round it")
	# Far from it nothing is offered.
	await _frames(3)
	_check(not g.ui.prompts.any(func(pr): return str(pr["text"]) == "Open the chest"), "far from any chest there is nothing to open")
	await _before(g, p, k)
	await _frames(2)
	_check(p.interact_ready and g.ui.prompts.size() == 1 and str(g.ui.prompts[0]["text"]) == "Open the chest", "standing at a chest, it can be opened (%s)" % str(g.ui.prompts))
	# It stops you: walking up into it gets nowhere.
	var foot_y: float = (c["foot"] as Vector2).y * 2.0
	p.input.move = Vector2.UP
	await _frames(50)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y > foot_y - 4.0, "a chest stops you (you are at %.0f, its foot is at %.0f)" % [p.global_position.y, foot_y])
	await _before(g, p, k)
	var bag: Bag = g.tools.bag_of(0)
	var packs = g.packs
	_check(packs != null and packs.loot == loot, "(the game has the inventory's screen, and it knows the chests)")
	await _press(p, "interact_pressed")
	_check(int(loot.chests[k]["state"]) == 1 and loot.opened.has(int(c["id"])), "the interact button opens it")
	_check(purse.memory == int(c["memory"]), "its Memory goes straight into your bar (%d)" % purse.memory)
	var share: Array = loot.left_in(k, 0)
	var gift := str(c.get("gift", ""))
	var want: Array = [["coins", int(c["coins"])]] + (c["items"] as Array) + ([[gift, 1]] if gift != "" else [])
	_check(str(share) == str(want), "everything else waits in the chest for you (%s)" % str(share))
	_check(purse.coins == 0 and bag.count("tin_ore") == 0 and bag.count("tin_bar") == 0, "nothing has come out of it")
	_check(loot.flies.all(func(f): return bool(f["mote"])) and loot.drops.lying.is_empty(), "nothing spills on the floor: only the Memory is seen to rise")
	await _frames(20)
	_check((loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest", 3), "the lid is seen to open, a picture at a time")
	_check(not packs.is_open(0), "(its inventory is not open while the lid is still going up)")
	_check(await _wait(func(): return packs.in_chest(0), 40) >= 0, "once the lid is up, the chest's own small inventory opens beside yours")
	var v = packs.views[0]
	_check(not paused and g.players[0].input.menu and v.side == 1 and v.cslot == 0, "you stand still, the game goes on (version 166), and the cursor is on the chest's first slot")
	_check(packs.under_cursor(0).get("id") == "coins" and packs.under_cursor(0).get("chest") == true, "which holds its coins")
	var cr: Rect2 = packs.chest_rect(0, Loot.CHEST_COLS * Loot.CHEST_ROWS - 1)
	_check(packs.plate(0).encloses(cr.grow(2)) and not cr.intersects(packs.slot_rect(0, 5)) and packs.chest_rect(0, 0).position.x > packs.slot_rect(0, 5).end.x, "its %d slots are on the plate, right of yours (%s)" % [Loot.CHEST_COLS * Loot.CHEST_ROWS, str(cr)])
	packs.press(0)
	_check(purse.coins == int(c["coins"]) and loot.left_in(k, 0).size() == share.size() and str(loot.left_in(k, 0)[0][0]) != "coins", "pressing takes the stack under the cursor: the coins are yours (%d)" % purse.coins)
	packs.move(0, Vector2i(-1, 0))
	_check(v.side == 0 and v.slot == 5, "left of the chest's first slot is your inventory's last column")
	var held := str(loot.left_in(k, 0))
	packs.press(0)
	_check(str(loot.left_in(k, 0)) == held and v.note == "Things go only into a chest put down at your base.", "nothing can be put in a land's chest, only in one put down at the base (\"%s\")" % v.note)
	packs.move(0, Vector2i(1, 0))
	_check(v.side == 1 and v.cslot == 0, "and back")
	packs.quick(0)
	var ok := true
	for it in c["items"]:
		if bag.count(str(it[0])) != int(it[1]):
			ok = false
	_check(ok and (gift == "" or bag.count(gift) == 1) and loot.left_in(k, 0).is_empty(), "the other button takes everything: the ore is in your bag (%s)" % str(bag.data()))
	_check(not str(loot.said).begins_with("Found:"), "(and the accessory, of which the screen says nothing since 30 December)")
	_check(await _wait(func(): return not packs.is_open(0), 40) >= 0 and not paused, "emptied, its inventory closes by itself, and the game goes on")
	await _frames(3)
	_check(not p.interact_ready and g.ui.prompts.is_empty(), "an emptied chest is not offered again")
	_check(not loot.open(k, 0) and not loot.use_chest(k, 0) and purse.coins == int(c["coins"]), "and cannot be opened twice")
	await _frames(120)
	_check(int(loot.chests[k]["state"]) == 2 and (loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest_empty") and loot.flies.is_empty(), "then it stands open and empty")
	_check(g._world_now().get("chest_left") == {}, "(nothing is left in it for the world to keep)")
	_check(g._world_now().get("chests") == [int(c["id"])], "the world knows which chest was opened")
	_check(g._character_now(0).get("coins") == purse.coins and g._character_now(0).get("memory") == purse.memory, "the character knows its coins and Memory")
	# The purse on the screen.
	var r: Rect2 = loot.purse_rect(0)
	# (Version 135, the menus kit's HUD: on the row under the health bar, after the level.)
	_check(Rect2(0, 0, 640, 360).encloses(r.grow(4)) and r.position.x > g.levels.level_end() and r.position.y > 7.0 + 11.0,
		"the purse is drawn under the health bar, after the level (%s)" % str(r))
	_check(not r.grow(4).intersects(g.tools.belt_rect(0).grow(4)), "clear of the tool belt")
	# A richer chest.
	var s := _kind(g, "site")
	var before: int = purse.coins
	var s_far: bool = (g.map.pockets[int(loot.chests[s]["plan"]["pocket"])]["at"] as Vector2).distance_to(Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)) >= g.map.copper_from
	_check(loot.open(s, 0) and loot.take_all(s, 0) and purse.coins - before >= int(loot.chests[s]["plan"]["coins"]) and bag.count("tin_ore") > 0 and (bag.count("copper_ore") > 0) == s_far and bag.count("copper_ore") <= LootPlan.COPPER_MOST and bag.count("tin_bar") + bag.count("copper_bar") == 0, "a named place's chest holds tin, and a little copper out where copper lies")
	_check(g._world_now().get("chests").size() == 2, "(two chests opened now)")
	await _leave(g)


func _two_players() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var loot = g.loot
	var k := _kind(g, "first")
	var c: Dictionary = loot.chests[k]["plan"]
	await _before(g, g.players[1], k)
	await _press(g.players[1], "interact_pressed")
	_check(int(loot.chests[k]["state"]) == 1, "the second player opens a chest")
	# All loot is world loot (version 120): the chest holds ONE set, the same whoever looks; its Memory is everybody's.
	var share: Array = loot.left_in(k, 1)
	_check(share.size() >= 2 and str(share[0]) == str(["coins", int(c["coins"])]) and str(share[1]) == str(c["items"][0]), "the chest holds one set of loot (%s)" % str(share))
	_check(is_same(loot.left_in(k, 0), loot.left_in(k, 1)), "the same for both players: it is the squad's, not a share each")
	_check(loot.purses[0].memory == int(c["memory"]) and loot.purses[1].memory == int(c["memory"]), "its Memory is everybody's")
	var packs = g.packs
	_check(await _wait(func(): return packs.in_chest(1), 40) >= 0 and not packs.is_open(0), "its inventory opens for the one who opened it")
	_check(packs.plate(1).position.x > 320.0 - 8.0, "on their side of the screen")
	# The first player looks in too, while it still holds everything, and takes the coins; the second takes the rest.
	packs.close(1)
	await _before(g, g.players[0], k)
	g.players[1].global_position += Vector2(400, 0)
	await _frames(3)
	_check(g.ui.prompts.any(func(pr): return str(pr["text"]) == "Look in the chest"), "the chest is offered to the first player too (\"Look in the chest\")")
	await _press(g.players[0], "interact_pressed")
	_check(packs.in_chest(0) and str(packs.under_cursor(0).get("id")) == "coins", "and opens at once for them, on the same coins")
	packs.press(0)
	_check(loot.purses[0].coins == int(c["coins"]) and loot.purses[1].coins == 0 and not str(loot.left_in(k, 1)).contains("coins"), "they take the coins: gone from the chest for both, and only the taker has them")
	packs.close(0)
	loot.take_all(k, 1)
	_check(g.tools.bag_of(1).count(str(c["items"][0][0])) == int(c["items"][0][1]) and g.tools.bag_of(0).count(str(c["items"][0][0])) == 0 and not loot.any_left(k) and not loot.has_left(k, 0),
		"the second player takes the rest: nothing is left in it for anybody")
	await _frames(3)
	_check(not g.ui.prompts.any(func(pr): return str(pr["text"]) == "Look in the chest"), "and the emptied chest is not offered again")
	await _frames(70)
	_check((loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest_empty"), "it stands empty")
	var a: Rect2 = loot.purse_rect(0)
	var b: Rect2 = loot.purse_rect(1)
	_check(Rect2(0, 0, 640, 360).encloses(a.grow(4)) and Rect2(0, 0, 640, 360).encloses(b.grow(4)) and not a.grow(4).intersects(b.grow(4)) and b.position.x > 320.0, "each has a purse on their side of the screen (%s, %s)" % [str(a), str(b)])
	loot.give(1, "horn_bell", 1, g.players[1].global_position)
	loot.give(1, "horn_body", 1, g.players[1].global_position)
	loot.give(1, "horn_mouthpiece", 1, g.players[1].global_position)
	b = loot.purse_rect(1)
	_check(Rect2(0, 0, 640, 360).encloses(b.grow(4)) and not a.grow(4).intersects(b.grow(4)) and b.end.x <= 640.0 - 10.0 - 26.0 - 92.0, "with the whole Warhorn in it too (%s)" % str(b))
	await _leave(g)


func _bag_full() -> void:
	var g = _game(424242)
	await _frames(5)
	var loot = g.loot
	var p = g.players[0]
	var bag: Bag = g.tools.bag_of(0)
	_check(bag.add("stone", Bag.SLOTS * Bag.STACK) == Bag.SLOTS * Bag.STACK and bag.room("tin_bar") == 0, "(a bag full of stone)")
	var k := _kind(g, "site")
	var c: Dictionary = loot.chests[k]["plan"]
	var ore := 0
	for it in c["items"]:
		ore += int(it[1])
	var packs = g.packs
	await _before(g, p, k)
	await _press(p, "interact_pressed")
	await _wait(func(): return packs.in_chest(0), 40)
	packs.quick(0)
	_check(loot.purses[0].coins >= int(c["coins"]) and loot.purses[0].memory == int(c["memory"]), "with a full bag, a chest's coins and Memory are still yours")
	var left := func(): return loot.left_in(k, 0).filter(func(sl): return str(sl[0]).ends_with("_ore")).reduce(func(n, sl): return n + int(sl[1]), 0)
	_check(int(left.call()) == ore and bag.count("tin_ore") + bag.count("copper_ore") == 0, "and its ore stays in the chest (%d of %d)" % [int(left.call()), ore])
	_check(loot.drops.lying.is_empty(), "nothing lies on the floor")
	_check(packs.is_open(0) and packs.views[0].note.contains("full"), "the screen stays open and says why (\"%s\")" % packs.views[0].note)
	packs.back(0)
	_check(not packs.is_open(0) and not paused, "(closed)")
	await _frames(70)
	_check((loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest", 4), "the chest stands open with its gold showing while something is left in it")
	await _frames(3)
	_check(g.ui.prompts.any(func(pr): return str(pr["text"]) == "Look in the chest"), "and is offered again")
	_check(bag.take("stone", Bag.STACK * 4), "(room is made)")
	await _press(p, "interact_pressed")
	_check(packs.in_chest(0), "it opens at once")
	packs.quick(0)
	_check(int(left.call()) == 0 and bag.count("tin_ore") + bag.count("copper_ore") == ore, "and the rest comes out now there is room (%s)" % str(bag.data().slice(18)))
	await _wait(func(): return not packs.is_open(0), 40)
	await _leave(g)


# --- Memory for work -------------------------------------------------------------------------

func _clear(m: LandMap, at: Vector2) -> bool:
	for t in m.things:
		if Painter.things.get(str(t["n"]), {}).has("solid") and (Vector2(float(t["x"]), float(t["y"])) * 2.0).distance_to(at) < 56.0:
			return false
	return true


func _face(m: LandMap, kind: int) -> Array:
	for r in range(6, 130):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := Vector2i(m.mouth.x + i, m.mouth.y + j)
				if m.kind(t.x, t.y) != kind or m.fixed(t.x, t.y):
					continue
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
					var s := t + d
					if m.walkable(s.x, s.y) and m.kind(s.x, s.y) != LandMap.WATER and _clear(m, (Vector2(s) + Vector2(0.5, 0.5)) * TILE):
						return [t, Vector2(-d)]
	return []


func _dig(g, p, kind: int, swings: int) -> void:
	var at: Array = _face(g.map, kind)
	p.global_position = (Vector2(at[0]) + Vector2(0.5, 0.5) - at[1]) * TILE
	p.input.stick_aim = at[1]
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()
	g.tools.hold_tool(g.players.find(p), "pickaxe")
	p.input.attack_held = true
	await _frames((swings - 1) * SWING_TICKS + 19)
	p.input.attack_held = false
	await _frames(SWING_TICKS + 2)


func _work() -> void:
	var g = _game(424242)
	await _frames(5)
	var p = g.players[0]
	var purse = g.loot.purses[0]
	await _dig(g, p, LandMap.ROCK, 3)
	_check(g.tools.bag_of(0).count("stone") == 1 and purse.memory == 0, "digging plain rock gives stone and no Memory")
	await _dig(g, p, LandMap.TIN, 4)
	_check(g.tools.bag_of(0).count("tin_ore") == 1 and purse.memory == int(Loot.WORK_MEMORY["tin_ore"]), "mining ore gives a little Memory (%d)" % purse.memory)
	await _dig(g, p, LandMap.COPPER, 4)
	_check(purse.memory == int(Loot.WORK_MEMORY["tin_ore"]) + int(Loot.WORK_MEMORY["copper_ore"]), "and so does copper (%d)" % purse.memory)
	await _leave(g)


# --- What enemies leave ----------------------------------------------------------------------

## Wakes the group whose leader is an elite of this kind and returns [the elite, an ordinary one of its group].
func _wake(g, kind: String) -> Array:
	var foes = g.foes
	var p = g.players[0]
	for i in foes.plan.size():
		var gr: Dictionary = foes.plan[i]
		if not (gr["members"] as Array).any(func(m): return str(m[0]) == kind and bool(m[1])):
			continue
		var home: Vector2 = Nav.middle_of(foes.nav.nearest_free(Nav.tile_of((gr["home"] as Vector2) * TILE), 6))
		p.global_position = home + Vector2(0, 24)
		g.rig.snap()
		await _wait(func(): return foes.packs.has(i), 120)
		if not foes.packs.has(i):
			return []
		var elite = null
		var other = null
		for e in foes.packs[i].members:
			if e.kind == kind and e.elite:
				elite = e
			elif not e.elite and other == null:
				other = e
		return [elite, other]
	return []


func _drops() -> void:
	var g = _game(424242, 1, true)
	await _frames(5)
	var loot = g.loot
	var p = g.players[0]
	var purse = loot.purses[0]
	p.unhurt = true
	Sim.seed_with(7)
	var pieces := 0
	var gift_coins := int(Loot.GIFT_COINS)
	Loot.GIFT_COINS = 0               # (an accessory the dice give twice would be coins too; that is tested in highlands_gear.gd)
	# (No accessory and no weapon part here: only the piece lies where an elite fell. Those are _ground()'s.)
	var gift_chance := float(Loot.ELITE_GIFT)
	var part_chance := float(Loot.ELITE_PART)
	Loot.ELITE_GIFT = 0.0
	Loot.ELITE_PART = 0.0
	Loot.ENEMY_PART = 0.0
	var drops = loot.drops
	for kind in ["hound", "slinger", "scrap_brute"]:
		var pair: Array = await _wake(g, kind)
		_check(pair.size() == 2 and pair[0] != null and pair[1] != null, "(the elite %s and its group are on the land)" % kind)
		if pair.size() < 2 or pair[0] == null or pair[1] == null:
			continue
		var memory: int = purse.memory
		var coins: int = purse.coins
		var ore: int = g.tools.bag_of(0).count("tin_ore") + g.tools.bag_of(0).count("copper_ore")
		var other = pair[1]
		var other_kind := str(other.kind)
		other.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(2)
		_check(purse.memory - memory == int(Loot.MEMORY_FOR[other_kind]) and purse.coins == coins, "a fallen %s leaves its Memory (%d) and nothing else" % [other_kind, purse.memory - memory])
		memory = purse.memory
		var piece := str(Loot.HORN[kind])
		_check(not loot.holds_piece(0, piece) and not drops.has(piece), "(no %s yet)" % piece)
		pair[0].take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(2)
		pieces += 1
		_check(purse.memory - memory == int(Loot.ELITE_MEMORY), "the elite %s leaves an elite's Memory (%d)" % [kind, purse.memory - memory])
		var lo: int = g.gear.coins(0, int(Loot.ELITE_COINS_MIN)) if g.gear != null else int(Loot.ELITE_COINS_MIN)
		var hi: int = g.gear.coins(0, int(Loot.ELITE_COINS_MAX)) if g.gear != null else int(Loot.ELITE_COINS_MAX)
		var got_coins: int = purse.coins - coins
		_check(got_coins >= lo and got_coins <= hi, "coins as a chest would (%d; %d to %d, with a Lucky Copper worn or not)" % [got_coins, lo, hi])
		var got: int = g.tools.bag_of(0).count("tin_ore") + g.tools.bag_of(0).count("copper_ore") - ore
		_check(got >= int(Loot.ELITE_ORE_MIN) and got <= int(Loot.ELITE_ORE_MAX) and g.tools.bag_of(0).count("tin_bar") + g.tools.bag_of(0).count("copper_bar") == 0, "a little ore, as a chest (%d)" % got)
		# Its piece of the Warhorn lies on the ground where it fell (version 120), in the quest items' green, until
		# somebody picks it up with the interact button.
		var lies: Array = drops.lying.filter(func(l): return str(l["item"]) == piece)
		_check(lies.size() == 1 and not bool(lies[0]["walk"]) and int(lies[0]["n"]) == 1 and not loot.holds_piece(0, piece) and Rarity.of(piece) == "quest",
			"and its piece of the Warhorn lies where it fell, one for the squad, not picked up for you: %s" % piece)
		_check(loot.clock < loot.said_until and loot.said.contains("lies where it fell"), "and the screen says so (\"%s\")" % loot.said)
		if lies.size() == 1:
			# (Stood right on it: a chest or Pip may stand close by, and the nearest thing is the one the button works.)
			p.global_position = lies[0]["it"]["at"]
			await _frames(3)
			var want_words := "Pick up %s" % Bag.name_of(piece)
			_check(p.interact_ready and g.ui.prompts.any(func(pr): return str(pr["text"]) == want_words and pr.get("ink") == Rarity.INK["quest"]),
				"standing by it, the prompt names it in the quest items' green (%s)" % str(g.ui.prompts))
			await _press(p, "interact_pressed")
		_check(loot.holds_piece(0, piece) and loot.pieces_of(0).size() == pieces and g.tools.bag_of(0).count(piece) == 1 and not drops.has(piece), "the interact button picks it up: in the inventory (version 97): %s" % piece)
		_check(loot.clock < loot.said_until and loot.said.contains("(%d of 3)" % pieces), "and the screen says so (\"%s\")" % loot.said)
		_check(Bag.new().stack_of(piece) == 1 and Bag.is_boss(piece) and g._character_now(0).get("kept") == [] and str(g._character_now(0).get("bag")).contains(piece), "the character keeps it, a boss thing alone in its slot (in the bag's data; \"kept\" stays empty)")
	Loot.GIFT_COINS = gift_coins
	# The same elite again (it comes back in time): no second piece. One that was called in: nothing at all.
	var again = Make.make("hound", true)
	again.set_meta("horn", true)
	g.world.add_child(again)
	again.global_position = p.global_position + Vector2(40, 0)
	var memory: int = purse.memory
	var said: float = loot.said_until
	loot.foe_died(again)
	_check(loot.pieces_of(0).size() == pieces and g.tools.bag_of(0).count("horn_mouthpiece") == 1 and not drops.has("horn_mouthpiece") and purse.memory - memory == int(Loot.ELITE_MEMORY) and is_equal_approx(said, loot.said_until), "an elite that falls again gives no second piece")
	again.summoned = true
	memory = purse.memory
	var coins: int = purse.coins
	loot.foe_died(again)
	_check(purse.memory == memory and purse.coins == coins, "one that was called into the fight leaves nothing")
	again.queue_free()
	# Fangs (Darren, 26 December: "hound fangs too common i have 33"): one hound in four or so has one, an elite always.
	var fangs := 0
	var wild = Make.make("hound")
	g.world.add_child(wild)
	for n in 400:
		var bag_had: int = g.tools.bag_of(0).count("hound_fang")
		loot.foe_died(wild)
		fangs += 1 if g.tools.bag_of(0).count("hound_fang") > bag_had else 0
		g.tools.bag_of(0).take("hound_fang", g.tools.bag_of(0).count("hound_fang") - bag_had)
	_check(fangs > 65 and fangs < 140, "a hound leaves a fang now and then (%d of 400)" % fangs)
	wild.elite = true
	var had_fangs: int = g.tools.bag_of(0).count("hound_fang")
	loot.foe_died(wild)
	_check(g.tools.bag_of(0).count("hound_fang") == had_fangs + 1, "an elite hound always does")
	wild.queue_free()
	# The elite shaman carries no piece.
	var shaman = Make.make("shaman", true)
	g.world.add_child(shaman)
	coins = purse.coins
	loot.foe_died(shaman)
	_check(loot.pieces_of(0).size() == pieces and drops.lying.is_empty() and purse.coins > coins, "the elite shaman leaves loot but no piece")
	shaman.queue_free()
	# Darren, 24 November: only the three world elites carry the pieces. Any other elite hound, slinger or brute
	# (the Scrapyard's, one made in the arena) leaves elite loot and no piece, even to somebody who lacks it.
	for name in Loot.KEPT:
		g.tools.bag_of(0).take(name, g.tools.bag_of(0).count(name))
	for kind in ["hound", "slinger", "scrap_brute"]:
		var other = Make.make(kind, true)
		g.world.add_child(other)
		other.global_position = p.global_position + Vector2(40, 0)
		coins = purse.coins
		loot.foe_died(other)
		_check(loot.pieces_of(0).is_empty() and drops.lying.is_empty() and purse.coins > coins, "an elite %s that is not the world's leaves loot and no piece" % kind)
		other.queue_free()
	# While the squad holds the mended horn, not even the world's three drop one; once it cracks, they do again.
	_check(g.crown != null, "(the land has Rattlecrown's crown)")
	if g.crown != null:
		var marked = Make.make("scrap_brute", true)
		marked.set_meta("horn", true)
		g.world.add_child(marked)
		marked.global_position = p.global_position + Vector2(40, 0)
		g.crown.horn = true
		loot.foe_died(marked)
		_check(loot.pieces_of(0).is_empty() and not drops.has("horn_body"), "with the horn mended, the Quarry's brute drops no body")
		g.crown.horn = false
		loot.foe_died(marked)
		_check(drops.has("horn_body") and not loot.holds_piece(0, "horn_body"), "once it has cracked (he fell), the body drops again for a rematch")
		loot.foe_died(marked)
		_check(drops.lying.filter(func(l): return str(l["item"]) == "horn_body").size() == 1, "while one lies on the ground, no second one drops")
		# A boss thing is never lost: with the inventory full, it lies past the last slot (version 97).
		var bag = g.tools.bag_of(0)
		var filler := 0
		while bag.slots.size() < bag.cap():
			bag.slots.append(["passive_blank", 1])
			filler += 1
		var body: Dictionary = drops.lying.filter(func(l): return str(l["item"]) == "horn_body")[0]
		_check(drops.take(body, 0) and loot.holds_piece(0, "horn_body") and bag.slots.size() == bag.cap() + 1 and not drops.has("horn_body"), "picked up with a full inventory the body still comes: past the last slot, as a backpack's things do")
		for m in filler:
			bag.take("passive_blank", 1)
		marked.queue_free()
	Loot.ELITE_GIFT = gift_chance
	Loot.ELITE_PART = part_chance
	Loot.ENEMY_PART = enemy_part
	await _leave(g)


# --- Saved -----------------------------------------------------------------------------------

func _fresh_folder(path: String) -> void:
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [path, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = path


## Chests taken up with the pickaxe, carried, and put down at the base as storage (version 97, Darren's v92 notes).
func _mined() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game(0, 1, false, [who], where)
	await _frames(5)
	var loot = g.loot
	var tools = g.tools
	var map: LandMap = g.map
	var p = g.players[0]
	var h = tools.hands[0]
	var bag: Bag = tools.bag_of(0)
	var packs = g.packs
	# A chest of the land well away from the base.
	var k := -1
	for n in loot.chests.size():
		var pl: Dictionary = loot.chests[n]["plan"]
		if not bool(loot.chests[n]["veiled"]) and not bool(pl.get("hoard", false)) and str(pl["kind"]) != "hidden" \
				and Vector2((pl["tile"] as Vector2i) - map.mouth).length() > float(Loot.STORE_REACH) + 3.0:
			k = n
			break
	_check(k >= 0, "(a chest far from the base)")
	if k < 0:
		await _leave(g)
		return
	var c: Dictionary = loot.chests[k]["plan"]
	var id := int(c["id"])
	var tile: Vector2i = c["tile"]
	_check(tools.hold_tool(0, "pickaxe"), "(the pickaxe in hand)")
	await _before(g, p, k)
	_check(tools.find(p, h, Vector2.UP).has("extra"), "the pickaxe aimed at a chest strikes it")
	tools.hold_tool(0, "axe")
	_check(not tools.find(p, h, Vector2.UP).has("extra"), "the axe does not")
	tools.hold_tool(0, "pickaxe")
	# Shut, it is not taken up.
	p.input.attack_held = true
	await _frames(SWING_TICKS * 2 + 4)
	p.input.attack_held = false
	await _frames(SWING_TICKS)
	_check(int(loot.chests[k]["hits"]) == 0 and not bool(loot.chests[k]["gone"]) and int(loot.chests[k]["state"]) == 0, "a shut chest is not taken up: it is opened first")
	loot.open(k, 0)
	var share: Array = (loot.left_in(k, 0) as Array).duplicate(true)
	await _wait(func(): return int(loot.chests[k]["state"]) == 2, 150)
	var coins: int = loot.purses[0].coins
	var things := 0
	var want_coins := 0
	var had := {}
	for slot in share:
		if str(slot[0]) == "coins":
			want_coins += int(slot[1])
		elif not Rarity.is_part(str(slot[0])):
			things += int(slot[1])
			had[str(slot[0])] = bag.count(str(slot[0]))
	# Opened, the pickaxe takes it up in CHEST_BLOWS blows.
	p.input.attack_held = true
	var blows := await _wait(func(): return bool(loot.chests[k]["gone"]), SWING_TICKS * (int(Loot.CHEST_BLOWS) + 3))
	p.input.attack_held = false
	_check(blows >= SWING_TICKS * (int(Loot.CHEST_BLOWS) - 1), "opened, the pickaxe takes it up, after %d blows (%d ticks)" % [int(Loot.CHEST_BLOWS), blows])
	await _frames(3)
	_check(bag.count("chest") == 1 and loot.mined.has(id) and not (loot.chests[k]["sprite"] as Sprite2D).visible and (loot.chests[k]["shape"] as CollisionShape2D).disabled,
		"it is a chest in your inventory, gone from the land: unseen, and walked through")
	_check(g.foes.nav.is_free(tile), "the enemies' way-finding knows it is gone")
	_check(loot.left_in(k, 0).is_empty() and loot.purses[0].coins == coins + want_coins, "what was in it came out: its coins into your purse (%d)" % want_coins)
	# The rest lies on the floor, a drop a stack, for whoever picks it up (version 120): nothing jumps into a bag.
	var fell: Array = loot.drops.lying.filter(func(l): return not Rarity.is_part(str(l["item"])))
	var lying_n: int = fell.reduce(func(n, l): return n + int(l["n"]), 0)
	_check(lying_n == things and things > 0 and fell.size() == had.size() and fell.all(func(l): return not bool(l["walk"])), "and the rest falls on the floor, a drop a stack, for whoever picks it up (%d lying of %d)" % [lying_n, things])
	for l in loot.drops.lying.duplicate():
		loot.drops.take(l, 0)
	var walked := 0
	for id_ in had:
		walked += bag.count(id_) - int(had[id_])
	_check(walked == things and loot.drops.lying.is_empty(), "picked up, it is all in your inventory (%d of %d)" % [walked, things])
	await _frames(4)
	_check(not g.ui.prompts.any(func(pr): return str(pr["text"]) == "Open the chest"), "there is nothing to open there now")
	_check(h.items.has("chest"), "the chest goes on the equipment bar by itself")
	# Carried far from the base, it is not put down.
	tools._choose(0, Tools.FIRST_ITEM + h.items.find("chest"))
	await _frames(2)
	await _press(p, "attack_pressed")
	_check(bag.count("chest") == 1 and loot.chests.size() == g.chest_plan.size(), "far from the base it stays in your hands")
	_check(loot.put_down(0) == "Only at your base", "(and says: Only at your base)")
	var big := Art.font(Art.TEXT_BOLD)
	for words in ["Only at your base", "No room here", "Not by the door", "Too near a chest", "Nowhere to put it", "Open it first", "Inventory full", "None left", "At full health", "Nothing to build", "Too hard to dig"]:
		_check(big.get_string_size(words.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_BOLD_SIZE * 2).x <= 270.0, "(\"%s\" fits the words over your head)" % words)
	# At the base: an open tile near the cave mouth, stood in front of.
	var spot := Vector2i(-1, -1)
	for r in range(3, 12):
		for dx in range(-r, r + 1):
			var t := map.mouth + Vector2i(dx, r)
			if spot.x < 0 and map.walkable(t.x, t.y) and map.walkable(t.x, t.y + 1) and map.walkable(t.x, t.y + 2) and loot._room_for(t) == "":
				spot = t
	_check(spot.x >= 0, "(an open tile near the cave mouth: %s)" % str(spot))
	p.global_position = (Vector2(spot + Vector2i(0, 1)) + Vector2(0.5, 0.5)) * TILE
	p.input.stick_aim = Vector2.UP
	g.rig.snap()
	await _frames(4)
	p.face_dir = Vector2.UP
	var before: int = loot.chests.size()
	await _press(p, "attack_pressed")
	_check(bag.count("chest") == 0 and loot.chests.size() == before + 1, "at the base it is put down in front of you")
	var s: int = loot.chests.size() - 1
	_check(loot.is_store(s) and loot.chests[s]["plan"]["tile"] == spot and int(loot.chests[s]["state"]) == 2 and loot.grid_of(s) == Vector2i(Loot.STORE_COLS, Loot.STORE_ROWS),
		"it is storage, with %d slots" % (Loot.STORE_COLS * Loot.STORE_ROWS))
	_check(not g.foes.nav.is_free(spot), "the enemies' way-finding knows it stands there")
	var pic: Sprite2D = loot.chests[s]["sprite"]
	var foot: Array = loot._chest_book().get("foot", [9, 20])
	await _frames(ceili((Settle.FALL + Settle.EASE) * 60.0) + 4)
	_check(pic.get_children().all(func(c): return c.name == "Feet") and is_equal_approx(pic.offset.x, -float(foot[0])) and is_equal_approx(pic.scale.x, pic.scale.y), "it has settled on its spot (22 December)")
	_check(loot.put_down(0) == "Too near a chest", "another is not put down on top of it")
	# Things go in and come out.
	bag.add("tin_ore", 5)
	var ore := bag.count("tin_ore")
	_check(loot.use_chest(s, 0) and packs.in_chest(0) and packs.in_store(0), "the interact button opens its inventory")
	var v = packs.views[0]
	v.side = 0
	v.slot = -1
	for n in bag.slots.size():
		if str(bag.slots[n][0]) == "tin_ore":
			v.slot = n
	packs.press(0)
	_check(str(loot.left_in(s, 0)) == str([["tin_ore", ore]]) and bag.count("tin_ore") == 0, "pressing on a stack of yours puts it in (%s)" % str(loot.left_in(s, 0)))
	_check(str(loot.left_in(s, 1)) == str(loot.left_in(s, 0)), "what is in it is the whole squad's, not a share each")
	v.side = 1
	v.cslot = 0
	packs.press(0)
	_check(loot.left_in(s, 0).is_empty() and bag.count("tin_ore") == ore, "and pressing on its slot takes it out again")
	v.side = 0
	for n in bag.slots.size():
		if str(bag.slots[n][0]) == "tin_ore":
			v.slot = n
	packs.press(0)
	packs.close(0)
	await _frames(2)
	_check(g.save_now(), "(saved)")
	var on_disk := Save.read(Save.WORLDS, str(where["id"]))
	_check(on_disk.get("mined") is Array and (on_disk["mined"] as Array).size() == 1 and int(on_disk["mined"][0]) == id, "the world's file holds the chest taken up (%s)" % str(on_disk.get("mined")))
	var st = on_disk.get("stores")
	_check(st is Array and (st as Array).size() == 1 and int(st[0]["x"]) == spot.x and int(st[0]["y"]) == spot.y and str(st[0]["slots"]).contains("tin_ore"), "and the one put down, with what is in it (%s)" % str(st))
	await _leave(g)
	# Played again: the chest taken up is gone, the one put down stands, still holding the ore.
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	loot = g.loot
	tools = g.tools
	p = g.players[0]
	bag = tools.bag_of(0)
	_check(bool(loot.chests[k]["gone"]) and not (loot.chests[k]["sprite"] as Sprite2D).visible and g.foes.nav.is_free(tile), "played again, the chest taken up is gone")
	s = loot.chests.size() - 1
	_check(loot.is_store(s) and loot.chests[s]["plan"]["tile"] == spot and str(loot.left_in(s, 0)) == str([["tin_ore", ore]]), "and the one put down stands at the base with the ore in it (%s)" % str(loot.left_in(s, 0)))
	# Taken up again, what is in it falls for whoever took it up, and it is a chest in their inventory again.
	loot.strike_chest(s, 0, Vector2.ZERO)
	_check(not bool(loot.chests[s]["gone"]), "(one blow shakes it)")
	loot.strike_chest(s, 0, Vector2.ZERO)
	_check(bool(loot.chests[s]["gone"]) and bag.count("chest") == 1 and loot.drops.lying.filter(func(l): return str(l["item"]) == "tin_ore" and int(l["n"]) == ore).size() == 1 and loot.stores_data().is_empty(),
		"storage taken up spills its things on the floor, and goes back in the inventory of whoever took it up")
	# What a save might hold that makes no sense is passed over.
	var n_chests: int = loot.chests.size()
	loot.set_mined(["x", 99999, null, -1])
	_check(loot.mined.size() == 1, "chest numbers this land does not have are passed over")
	loot.set_stores([5, {"x": "a"}, {"x": spot.x, "y": spot.y, "slots": [["crown", 1], ["tin_ore", 500], 7, ["coins", 5], ["wood", "lots"]]}])
	_check(loot.chests.size() == n_chests + 1 and str(loot.left_in(loot.chests.size() - 1, 0)) == str([["crown", 1], ["tin_ore", Bag.stack_of("tin_ore")]]), "and storage is read as far as it makes sense, a thing this game does not know kept as it is (%s)" % str(loot.left_in(loot.chests.size() - 1, 0)))
	await _leave(g)
	Save.root = old_root


func _saved() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game(0, 1, false, [who], where)
	await _frames(5)
	var loot = g.loot
	var k := _kind(g, "first")
	var s := _kind(g, "site")
	var id := int(loot.chests[k]["plan"]["id"])
	var shut := _kind(g, "guarded")
	loot.open(k, 0)
	loot.take_all(k, 0)
	loot.open(s, 0)
	loot.take(s, 0, 0)          # (its coins)
	var s_left := str(loot.left_in(s, 0))
	loot.give(0, "horn_bell", 1, g.players[0].global_position)
	var coins: int = loot.purses[0].coins
	var memory: int = loot.purses[0].memory
	var bag_text := str(g.tools.bag_of(0).data())
	_check(g.save_now(), "(saved)")
	var on_disk := Save.read(Save.WORLDS, str(where["id"]))
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	_check(on_disk.get("chests") is Array and (on_disk["chests"] as Array).size() == 2 and int(on_disk["chests"][0]) == mini(id, int(loot.chests[s]["plan"]["id"])), "the world's file holds the chests that were opened (%s)" % str(on_disk.get("chests")))
	_check(on_disk.get("chest_left") is Dictionary and (on_disk["chest_left"] as Dictionary).size() == 1 and (on_disk["chest_left"] as Dictionary).has(str(int(loot.chests[s]["plan"]["id"]))), "and what was left in one of them (%s)" % str(on_disk.get("chest_left")))
	_check(int(me.get("coins", -1)) == coins and int(me.get("memory", -1)) == memory and me.get("kept") == [] and str(me.get("bag")).contains("horn_bell"), "the character's file holds its coins, Memory, and the Warhorn's bell in its inventory (%s, %s, %s)" % [str(me.get("coins")), str(me.get("memory")), str(me.get("kept"))])
	await _leave(g)
	# Played again: the chest is open, the purse is as it was.
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	loot = g.loot
	_check(int(loot.chests[k]["state"]) == 2 and (loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest_empty") and not loot.open(k, 0) and not loot.has_left(k, 0), "played again, the emptied chest stands open and empty")
	_check(int(loot.chests[s]["state"]) == 2 and str(loot.left_in(s, 0)) == s_left and (loot.chests[s]["sprite"] as Sprite2D).texture == loot._frame("chest", 4), "the one with things left in it still holds them, its gold showing (%s)" % str(loot.left_in(s, 0)))
	_check(int(loot.chests[shut]["state"]) == 0, "and the others are shut")
	_check(loot.purses[0].coins == coins and loot.purses[0].memory == memory and loot.pieces_of(0) == ["horn_bell"] and str(g.tools.bag_of(0).data()) == bag_text, "the character has its coins, Memory, bars and the Warhorn's bell")
	var written: int = g.saves_written
	g.save_now()
	_check(g.saves_written == written, "nothing is written again while nothing has changed")
	# What a save might hold that makes no sense is passed over.
	loot.set_opened(["x", 99999, -3, null])
	_check(loot.opened.size() == 2, "chest numbers this land does not have are passed over")
	loot.set_left({"x": [], "99999": [[["coins", 3]]], str(int(loot.chests[shut]["plan"]["id"])): [[["coins", 3]]], str(id): [[["coins", "lots"], ["crown", 1], ["tin_ore", 2], 7]]})
	_check(not loot.has_left(shut, 0) and str(loot.left_in(k, 0)) == str([["crown", 1], ["tin_ore", 2]]), "and what an older save says is left in chests (a share for each player) is read as far as it makes sense: the first share that holds anything (%s)" % str(loot.left_in(k, 0)))
	var rapier := SwingBuild.found_id("rapier", "rare", "bronze", 5)
	loot.set_left({str(id): [["coins", 4], ["crown", 1], ["part:nothing_there_is:3", 1], [Rarity.part_thing(rapier), 1], ["part:ochre_sabre:5", 1], ["tin_ore", "x"], ["tin_ore", 1], 7]})
	_check(str(loot.left_in(k, 0)) == str([["coins", 4], ["crown", 1], ["part:nothing_there_is:3", 1], ["part:%s:0" % rapier, 1], ["part:ochre_sabre:5", 1], ["tin_ore", 1]]) and is_same(loot.left_in(k, 0), loot.left_in(k, 1)), "a save since version 120 holds one set for the chest, a weapon part among its things, and what this game does not know (%s)" % str(loot.left_in(k, 0)))
	_check(Rarity.part_of("part:ochre_sabre:5") == "copper_sabre" and Rarity.name_of("part:ochre_sabre:5") == "Copper Sabre", "(a part of version 120's that is retired, left in a chest, is the part it became: the Ochre Sabre a %s)" % Rarity.name_of("part:ochre_sabre:5"))
	loot.set_purse_data(0, {"coins": "many", "memory": -5, "kept": ["crown", 3, "horn_body", "horn_bell"], "learned": ["bronze", 7, "gold"]})
	_check(loot.purses[0].coins == coins and loot.purses[0].memory == 0 and loot.pieces_of(0) == ["horn_body", "horn_bell"] and g.tools.bag_of(0).count("horn_bell") == 1 and loot.purses[0].learned == ["bronze"],
		"and a purse that makes no sense is read as far as it does (an older character's kept pieces come into its inventory, once each)")
	await _leave(g)
	# A character from before version 44 (no purse in its file), and a world from before it (no chests).
	var old_me := Save.read(Save.CHARACTERS, str(who["id"]))
	for key in ["coins", "memory", "kept"]:
		old_me.erase(key)
	var old_world := Save.read(Save.WORLDS, str(where["id"]))
	old_world.erase("chests")
	g = _game(0, 1, false, [old_me], old_world)
	await _frames(5)
	_check(g.loot.purses[0].coins == 0 and g.loot.purses[0].memory == 0 and g.loot.opened.is_empty() and int(g.loot.chests[k]["state"]) == 0, "a character and a world saved before there were chests play on: no coins, every chest shut")
	_check(not g.relaid, "and the land is not laid out again for it")
	await _leave(g)
	# The pick screen shows a character's coins.
	var with_coins := Save.read(Save.CHARACTERS, str(who["id"]))
	_check(SavePick.bag_counts(with_coins).any(func(part): return str(part[0]) == "tin_ore"), "the pick screen lists the ore in a character's bag")
	Save.root = old_root


# --- Blank rune stones (version 55) ----------------------------------------------------------

func _blanks() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var loot = g.loot
	var hall = g.hall
	# ONE BLANK STONE (version 172, point 43): a world's chests give 3 however many play.
	_check(loot.blank_cap() == 3, "the Blank stones a world's chests give: 3, however many play (%d)" % loot.blank_cap())
	var k := _kind(g, "first")
	var c: Dictionary = loot.chests[k]["plan"]
	c["blank"] = true
	_check(loot.open(k, 1), "(player two opens a chest with a Blank stone in it)")
	_check(str(loot.left_in(k, 1)).count(Loot.STONE) == 1 and is_same(loot.left_in(k, 0), loot.left_in(k, 1)), "ONE stone, in the chest for whoever takes it")
	loot.take_all(k, 1)
	loot.take_all(k, 0)
	_check(g.tools.bag_of(1).count(Loot.STONE) == 1 and g.tools.bag_of(0).count(Loot.STONE) == 0, "(taken: it is theirs)")
	_check(loot.blanks_found == 1 and loot.said.contains("Blank stone"), "the world counts it, and the screen says so (\"%s\")" % loot.said)
	_check(g._world_now().get("blanks") == 1, "(the world save keeps the count)")
	# Past the cap a chest's stone is simply not there.
	loot.blanks_found = loot.blank_cap()
	var k2 := _kind(g, "plain") if _kind(g, "plain") >= 0 else _kind(g, "site")
	loot.chests[k2]["plan"]["blank"] = true
	loot.open(k2, 0)
	loot.take_all(k2, 0)
	_check(g.tools.bag_of(0).count(Loot.STONE) == 0 and loot.blanks_found == loot.blank_cap(), "once the world has given its share, no more")
	loot.blanks_found = 1
	# The older stones are Blank stones now, wherever they are.
	var old_bag := Bag.new()
	old_bag.set_data([["passive_blank", 2], ["active_blank", 1]])
	_check(old_bag.count(Loot.STONE) == 3 and old_bag.count("passive_blank") == 0 and old_bag.count("active_blank") == 0, "an older save's passive and active stones are Blank stones (%s)" % str(old_bag.slots))
	old_bag.add("active_blank", 1)
	_check(old_bag.count(Loot.STONE) == 4, "(and one given under its old name too)")
	# What a pick can become: any rune of the weapon in your hand you cannot fit yet, active or passive.
	g.owned[1] = null                       # (since version 103 a pick-screen character owns its tin weapons' parts only)
	_check(loot.infusions(1).is_empty(), "somebody who can fit every rune already (a test character) has nothing to choose")
	g.owned[1] = ["iron_broadsword", "wrapped_grip", "plain_pommel", "whirlwind", "leap", "ghostwield", "weak_point"]
	_check(g.builds[1].weapon() == "sword" and loot.infusions(1) == ["shockwave", "shards"], "a pick: the sword's runes they cannot fit yet (%s)" % str(loot.infusions(1)))
	_check(loot.infuse(1, Loot.STONE, "shards") != "", "a stone is not infused into a rune any more: it is handed in")
	# At the forge.
	g.builds[1].changed.emit()
	loot.purses[1].memory = 0
	hall.open(1)
	var list: Array = hall.rows()
	_check(hall.BLANK_ROW in list and list.find(hall.BLANK_ROW) == list.find("Weapons and runes") - 1, "the forge has a row for blank stones while you carry one (%s)" % str(list))
	_check(str(list[hall.row]) == hall.BLANK_ROW, "and the screen opens on it when there is no Memory to give or point to spend")
	hall.confirm()
	_check(hall.view == "blanks", "it opens the blank stones")
	var rows: Array = hall.blank_rows()
	_check(rows.size() == 1 and str(rows[0]["do"]) == "hand_in", "a stone has one row: hand it in (no breaking down while somebody has a rune to choose) (%s)" % str(rows.map(func(r): return r["text"])))
	hall.close()
	# Breaking one down: only once nobody playing has a rune left to choose (Claude's).
	g.tools.bag_of(0).add(Loot.STONE, 1)
	var m0: int = loot.purses[0].memory
	_check(not loot.all_known(), "(somebody still has a rune to choose)")
	_check(loot.break_down(0) == Loot.BLANK_MEMORY and loot.purses[0].memory == m0 + Loot.BLANK_MEMORY, "a stone broken down: %d Memory to give" % Loot.BLANK_MEMORY)
	_check(loot.break_down(0) == 0, "(one stone, once)")
	var had_owned: Array = [g.owned[0], g.owned[1]]
	var every: Array = SwingBuild.FITTING_ORDER.filter(func(id): return str(SwingBuild.FITTINGS[id]["kind"]) == "rune")
	g.owned[0] = every.duplicate()
	g.owned[1] = every.duplicate()
	_check(loot.all_known(), "everyone can fit every rune")
	hall.open(1)
	hall.row = hall.rows().find(hall.BLANK_ROW)
	hall.confirm()
	rows = hall.blank_rows()
	_check(rows.size() == 2 and str(rows[1]["do"]) == "break", "then a spare stone can be broken down at the forge (%s)" % str(rows.map(func(r): return r["text"])))
	hall.close()
	g.owned[0] = had_owned[0]
	g.owned[1] = had_owned[1]
	g.tools.bag_of(1).take(Loot.STONE, 1)
	# A STONE IS HANDED IN, FOR EVERYBODY (version 124 for the active stone; Darren, 14 December: "once anyone hands it
	# in it unlocks one per player for the team"; every stone since version 172: "handing a blank stone should give
	# everyone an ability").
	var pick := func(r): return str(r["do"]) == "pick"
	g.tools.bag_of(0).add(Loot.STONE, 1)
	g.owned[0] = ["iron_broadsword", "wrapped_grip", "plain_pommel", "shockwave"]
	var can: Array = loot.infusions(0)
	_check(g.builds[0].weapon() == "sword" and can.size() == 5 and not ("shockwave" in can) and g.tools.bag_of(0).count(Loot.STONE) == 1, "they could choose any of the sword's other runes (%s)" % str(can))
	_check(loot.picks(0) == 0 and loot.pick_rune(0, "leap") != "", "(and nobody chooses a rune without one handed in)")
	hall.open(0)
	hall.row = hall.rows().find(hall.BLANK_ROW)
	hall.confirm()
	rows = hall.blank_rows()
	_check(str(rows[rows.size() - 1]["do"]) == "hand_in" and rows.size() == 1, "at the forge a stone has one row: hand it in (%s)" % str(rows.map(func(r): return r["text"])))
	hall.blank_row = rows.size() - 1
	hall.confirm()
	_check(g.tools.bag_of(0).count(Loot.STONE) == 0 and loot.picks(0) == 1 and loot.picks(1) == 1, "handed in: the stone is gone, and each player has a rune to choose")
	rows = hall.blank_rows()
	_check(hall.view == "blanks" and hall.blank_row == 0 and rows.filter(pick).size() == 5 and str(rows[0]["do"]) == "pick" and str(rows[0]["right"]) == "an active rune" and str(rows[4]["right"]) == "a passive rune", "whoever handed it in can choose at once: a row for each rune of their sword, actives first (%s)" % str(rows.map(func(r): return r["text"])))
	var chosen := str(rows[0]["rune"])
	var fitted: Array = (g.builds[0].line as Array).duplicate(true)
	hall.confirm()
	_check((g.owned[0] as Array).has(chosen) and loot.picks(0) == 0 and hall.blank_rows().filter(pick).is_empty(), "chosen: %s is theirs to fit in a seat, and that was their one choice" % chosen)
	hall.close()
	_check((g.builds[0].line as Array) == fitted, "(choosing fits nothing: the weapon is as it was until they seat the rune themselves)")
	# The other player has every rune of the sword in their hand: their choice waits.
	g.owned[1] = ["iron_broadsword", "wrapped_grip", "plain_pommel"] + SwingBuild.FITTING_ORDER.filter(func(id): return str(SwingBuild.FITTINGS[id]["kind"]) == "rune" and SwingBuild.fits(id, "sword"))
	_check(g.forge_words(1) == "Use the forge: a rune to choose" or g.levels.share(1) >= 1.0 or g.levels.points(1) > 0, "the cave mouth tells the other player there is a rune to choose (\"%s\")" % g.forge_words(1))
	hall.open(1)
	_check(hall.BLANK_ROW in hall.rows(), "the forge has the row for them though they carry no stone")
	hall.row = hall.rows().find(hall.BLANK_ROW)
	hall.confirm()
	rows = hall.blank_rows()
	_check(rows.size() == 1 and str(rows[0]["do"]) == "none", "with every rune of their weapon already: nothing to choose now (%s)" % str(rows.map(func(r): return r["text"])))
	hall.confirm()
	_check(loot.picks(1) == 1 and hall.view == "blanks" and loot.pick_rune(1, "pierce") != "", "the choice waits, and it is never another weapon's rune")
	hall.close()
	_check(int(loot.purse_data(1).get("picks", 0)) == 0 and loot.forge_runes.get("player 0") == [chosen] and loot.forge_lent(0) == ["twice", chosen], "the WORLD'S FORGE keeps what was chosen and the choice still to make; a character's save holds neither (version 126)")
	# THE TWICE THREAD is handed in the same way.
	g.tools.bag_of(0).put_back(Loot.THREAD)
	hall.open(0)
	list = hall.rows()
	_check(hall.TWICE_ROW in list and list.find(hall.TWICE_ROW) < list.find("Weapons and runes") and (str(list[hall.row]) == hall.TWICE_ROW or g.levels.points(0) > 0 or loot.purses[0].memory > 0), "carrying Rattlecrown's rings, the forge has a row to hand them in (%s)" % str(list))
	hall.row = list.find(hall.TWICE_ROW)
	hall.confirm()
	_check(g.tools.bag_of(0).count(Loot.THREAD) == 0 and (g.owned[0] as Array).has("twice") and (g.owned[1] as Array).has("twice") and not (hall.TWICE_ROW in hall.rows()), "handed in: both players can thread Twice, and the row is gone")
	hall.close()
	g.tools.bag_of(0).add(Loot.STONE, 1)
	_check(g.forge_words(0) == "Use the forge: a Blank stone to hand in" or g.levels.share(0) >= 1.0 or g.levels.points(0) > 0, "the cave mouth says there is a stone to hand in (\"%s\")" % g.forge_words(0))
	# The world save.
	var w: Dictionary = g._world_now()
	await _leave(g)
	var g2 = _game(424242, 2, false, [], w)
	await _frames(5)
	_check(g2.loot.blanks_found == 1, "a world played again remembers how many stones it has given")
	await _leave(g2)
	# WHAT IS HANDED IN STAYS WITH THE WORLD'S FORGE (version 125; Darren, 15 December, of somebody who joins the
	# world later: "Yes it's active on the worlds forge").
	_check(w.get("forge") is Dictionary and bool(w["forge"].get("twice", false)) and int(w["forge"].get("stones", 0)) == 1 and (w["forge"].get("runes", {}) as Dictionary).size() == 1 and (w["forge"].get("told", []) as Array).size() == 2, "the world's save holds what its forge was handed, and who has chosen what at it (%s)" % str(w.get("forge")))
	var old_root := Save.root
	_fresh_folder(ROOT)
	var late := Save.fresh(Save.CHARACTERS)
	var g3 = _game(424242, 1, false, [late], w.duplicate(true))
	await _frames(5)
	_check(g3.loot.forge_twice and g3.loot.forge_given == 1, "a world played again remembers what its forge was handed")
	_check(g3.owned[0] is Array and (g3.owned[0] as Array).has("twice") and g3.loot.picks(0) == 1, "somebody who comes to the world later can thread Twice and has an active rune to choose (owns %s, %d to choose)" % [str(g3.owned[0]), g3.loot.picks(0)])
	_check(str(g3.loot.said).contains("forge") and str(g3.loot.said).contains("Twice"), "and is told so (\"%s\")" % str(g3.loot.said))
	_check(g3.forge_words(0).contains("a rune to choose") or g3.levels.share(0) >= 1.0 or g3.levels.points(0) > 0, "the cave mouth says there is a rune to choose (\"%s\")" % g3.forge_words(0))
	g3.loot.said = ""
	g3.loot.forge_arrive()
	_check(g3.loot.picks(0) == 1 and (g3.owned[0] as Array).count("twice") == 1 and not str(g3.loot.said).contains("Twice"), "(once: arriving again gives nothing more, and Twice is not told twice)")
	var w3: Dictionary = g3._world_now()
	var c3: Dictionary = g3._character_now(0)
	await _leave(g3)
	# TWICE AND THE CHOSEN RUNE STAY WITH THE WORLD (version 126; Darren, 15 December: "Twice and rune stays with
	# world", "It's forge unlocks so need an upgraded forge").
	_check(int(c3.get("picks", 0)) == 0 and c3.get("owned") is Array and not (c3["owned"] as Array).has("twice") and (w3["forge"].get("told", []) as Array).has(str(late["id"])), "the character's save holds neither Twice nor the choice: both are the world's forge's")
	var g4 = _game(424242, 1, false, [c3], w3)
	await _frames(5)
	_check(g4.loot.picks(0) == 1 and (g4.owned[0] as Array).has("twice"), "back in that world another day they can thread Twice, and have the one choice still, not a second")
	var mine: String = str(g4.loot.infusions(0)[0])
	_check(g4.builds[0].weapon() == "sword" and g4.loot.pick_rune(0, mine) == "" and (g4.owned[0] as Array).has(mine) and g4.loot.picks(0) == 0, "they choose %s at this world's forge" % mine)
	g4.builds[0].set_slot(1, "twice")
	var bow4: Array = g4.builds[0].stowed["bow"]
	(bow4[3] as Array)[1] = "twice"
	var w4: Dictionary = g4._world_now()
	var c4: Dictionary = g4._character_now(0)
	await _leave(g4)
	_check(not (c4["owned"] as Array).has(mine) and not (c4["owned"] as Array).has("twice") and (w4["forge"]["runes"] as Dictionary).get(str(late["id"])) == [mine], "the world's save keeps the rune they chose; their character's does not")
	# Another world: its forge has not been upgraded, so neither is theirs there, and Twice comes off their weapons.
	var g6 = _game(515151, 1, false, [c4.duplicate(true)], {})
	await _frames(5)
	_check(not (g6.owned[0] as Array).has("twice") and not (g6.owned[0] as Array).has(mine) and g6.loot.picks(0) == 0, "in another world they cannot thread Twice or fit %s: that world's forge has had nothing" % mine)
	_check(str(g6.builds[0].line[1]) == "" and str((g6.builds[0].stowed["bow"] as Array)[3][1]) == "" and str(g6.builds[0].line[0]) == "whirlwind", "Twice is out of its seat on the weapon in their hand and on the one put away; their own rune stays (%s)" % str(g6.builds[0].line))
	_check(str(g6.loot.said).contains("Twice") and str(g6.loot.said).contains("left at the forge of the world"), "and they are told why (\"%s\")" % str(g6.loot.said))
	var c6: Dictionary = g6._character_now(0)
	await _leave(g6)
	# Home again: the forge there has both for them still.
	var g7 = _game(424242, 1, false, [c6], w4)
	await _frames(5)
	_check((g7.owned[0] as Array).has("twice") and (g7.owned[0] as Array).has(mine) and g7.loot.picks(0) == 0, "home again, Twice and %s are theirs at that forge as before, with no second choice" % mine)
	_check(str(g7.builds[0].line[1]) == "", "(the seat is as they left it: empty, until they thread Twice again)")
	await _leave(g7)
	# A PASSIVE PICK STAYS WITH ITS WORLD TOO (version 172: a Blank stone's pick is active or passive).
	var g10 = _game(424242, 1, false, [c6.duplicate(true)], w4)
	await _frames(5)
	g10.tools.bag_of(0).add(Loot.STONE, 1)
	var passives: Array = g10.loot.infusions(0).filter(func(id): return str(SwingBuild.FITTINGS[id].get("trigger", "")) != "active")
	_check(g10.loot.hand_in_stone(0) == "" and not passives.is_empty(), "another stone handed in at home: a passive to choose (%s)" % str(passives))
	var pas: String = str(passives[0]) if not passives.is_empty() else "shockwave"
	var last: int = (g10.builds[0].line as Array).size() - 1
	_check(g10.loot.pick_rune(0, pas) == "" and (g10.owned[0] as Array).has(pas), "they choose the passive %s" % pas)
	g10.builds[0].set_slot(last, pas)
	var w10: Dictionary = g10._world_now()
	var c10: Dictionary = g10._character_now(0)
	await _leave(g10)
	_check(not (c10["owned"] as Array).has(pas) and str(c10).contains(pas), "the character's save holds the passive on its weapon, but not as its own")
	var g11 = _game(515151, 1, false, [c10.duplicate(true)], {})
	await _frames(5)
	_check(not (g11.owned[0] as Array).has(pas) and not (g11.builds[0].line as Array).has(pas), "in another world the passive %s comes out of its seat: it is not theirs there (%s)" % [pas, str(g11.builds[0].line)])
	_check(str(g11.loot.said).contains("left at the forge of the world"), "and they are told why (\"%s\")" % str(g11.loot.said))
	_check(str(g11.builds[0].line[0]) == "whirlwind", "their own rune stays")
	var c11: Dictionary = g11._character_now(0)
	await _leave(g11)
	var g12 = _game(424242, 1, false, [c11], w10)
	await _frames(5)
	_check((g12.owned[0] as Array).has(pas) and g12.loot.picks(0) == 0, "home again, the passive is theirs at that forge, with no second choice")
	await _leave(g12)
	# Characters and worlds from before version 126. A world of version 125: its forge says who was GIVEN a choice,
	# and the character kept the choice not yet made (and Twice). The choice is the world's to give again.
	var old_c := Save.fresh(Save.CHARACTERS)
	old_c["owned"] = SwingBuild.kit_owned(SwingBuild.TIN_KIT) + ["twice"]
	old_c["weapons"] = c4["weapons"].duplicate(true)
	old_c["picks"] = 1
	var old_w := {"seed": 424242, "land": WorldGen.GEN, "forge": {"twice": true, "stones": 1, "had": {str(old_c["id"]): 1}}, "game": 125}
	var g8 = _game(424242, 1, false, [old_c], old_w)
	await _frames(5)
	_check((g8.owned[0] as Array).has("twice") and g8.loot.picks(0) == 1 and g8.loot.purses[0].picks == 0 and int(g8._character_now(0).get("picks", 0)) == 0, "a version 125 character in its version 125 world: Twice still, and the choice it had not made is the forge's to give")
	var c8: Dictionary = g8._character_now(0)
	await _leave(g8)
	# A world of version 124, whose forge kept no record: its rings dropped and are nowhere, so they were handed in.
	var g9 = _game(424242, 1, false, [c8], {"seed": 424242, "land": WorldGen.GEN, "crown": {"beaten": 1, "hoard": "", "twice": true}, "game": 124})
	await _frames(5)
	_check(g9.loot.forge_twice and (g9.owned[0] as Array).has("twice"), "a world whose rings were handed in before its forge kept a record is taken to have Twice")
	await _leave(g9)
	# A world whose forge was handed nothing gives nothing; and what a save might hold that makes no sense is passed over.
	var g5 = _game(424242, 1, false, [Save.fresh(Save.CHARACTERS)], {})
	await _frames(5)
	_check(not g5.loot.forge_twice and g5.loot.forge_given == 0 and g5.loot.picks(0) == 0 and not (g5.owned[0] as Array).has("twice"), "a world whose forge was handed nothing gives a newcomer nothing")
	g5.loot.set_forge_data({"twice": "yes", "stones": "many", "had": {"a": "lots", 3: 1, "b": 2}})
	_check(not g5.loot.forge_twice and g5.loot.forge_given == 0 and g5.loot.forge_had == {"b": 2}, "(a forge record that makes no sense is passed over: %s)" % str(g5.loot.forge_data()))
	await _leave(g5)
	Save.root = old_root


# --- Pictures --------------------------------------------------------------------------------

## Every found part there is to try as a thing: each base at each rarity (in that rarity's first hidden metal), each
## effect an epic of that base can have, and the four uniques.
func _part_ids() -> Array:
	var ids: Array = SwingBuild.UNIQUE_PARTS.duplicate()
	for base in SwingBuild.BASE_ORDER:
		for r in SwingBuild.RARITIES:
			if str(r) != "epic":
				ids.append(SwingBuild.found_id(str(base), str(r), str(SwingBuild.FOUND_METALS[r][0])))
		for effect in SwingBuild.effects_for(str(base)):
			ids.append(SwingBuild.found_id(str(base), "epic", "bronze", 0, str(effect)))
	return ids


## Version 121: found weapon parts are ROLLED (the 9 December parts plan). Where it was found sets how rare it is
## likely to be; then any found base, the rarity's hidden metal, a roll of up to a tenth either way and, for an epic
## one, an effect its kind of part can have. What was rolled is the part's id. (Version 105's named parts, each
## elite's own parts and the roll kept beside the part are retired.)
func _found() -> void:
	# The dice. (The first number picks the rarity: a thousand even steps of it give the weights to a part in a
	# thousand.)
	var odd: Array = []
	var counts := {}
	var seen := {}
	for source in ["enemy", "chest", "site", "elite", "hidden"]:
		var got := {"common": 0, "rare": 0, "epic": 0}
		for n in 1000:
			var x := (float(n) + 0.5) / 1000.0
			var id := LootPlan.roll_part(source, [x, fmod(x * 37.0, 1.0), fmod(x * 11.0, 1.0), fmod(x * 53.0, 1.0), fmod(x * 7.0, 1.0)])
			var bits := SwingBuild.found_bits(id)
			if bits.is_empty() or not SwingBuild.know(id):
				odd.append(id)
				continue
			var r := str(bits["rarity"])
			got[r] = int(got[r]) + 1
			seen[str(bits["base"])] = true
			var effect := str(bits["effect"])
			if not (str(bits["metal"]) in SwingBuild.FOUND_METALS[r]) or absf(float(bits["roll"])) > float(SwingBuild.ROLL) + 0.0001 or (r == "epic") != (effect != "") or (effect != "" and not (effect in SwingBuild.effects_for(str(bits["base"])))):
				odd.append(id)
		counts[source] = got
	_check(odd.is_empty(), "every rolled part is one the game knows: a common one tin or copper, a rare or an epic one bronze, its roll within a tenth, and only an epic has an effect, one its kind of part can have %s" % [odd.slice(0, 6)])
	_check(seen.size() == SwingBuild.BASE_ORDER.size() and seen.size() == 36, "any of the %d found bases can turn up (%d seen)" % [SwingBuild.BASE_ORDER.size(), seen.size()])
	var off: Array = []
	for source in counts:
		var w: Array = LootPlan.PART_RARITY[source]
		var total := float(w[0]) + float(w[1]) + float(w[2])
		for k in 3:
			if absf(float(counts[source][SwingBuild.RARITIES[k]]) / 1000.0 - float(w[k]) / total) > 0.002:
				off.append([source, SwingBuild.RARITIES[k]])
	_check(off.is_empty(), "how rare it is goes by where it was found, as the weights say: %s %s" % [counts, off])
	_check(LootPlan.PART_RARITY["enemy"] == [90.0, 9.0, 1.0] and LootPlan.PART_RARITY["chest"] == [75.0, 22.0, 3.0] and LootPlan.PART_RARITY["elite"] == [65.0, 30.0, 5.0] and LootPlan.PART_RARITY["hidden"] == [40.0, 45.0, 15.0],
		"the plan's weights: an enemy 90/9/1, a chest 75/22/3, an elite 65/30/5, a hidden room's chest 40/45/15")
	_check(is_equal_approx(float(LootPlan.PART_ODDS["chest"]), 0.4) and is_equal_approx(float(LootPlan.PART_ODDS["hidden"]), 1.0) and is_equal_approx(float(Loot.ELITE_PART), 0.6) and is_equal_approx(float(Loot.ENEMY_PART), 0.03),
		"and its odds: a chest holds a part 40% of the time, a hidden room's always; an elite leaves one 60% of the time, an ordinary enemy 3%")
	var least := LootPlan.roll_part("chest", [0.0, 0.0, 0.0, 0.0, 0.0])
	var most := LootPlan.roll_part("hidden", [0.9999, 0.9999, 0.9999, 1.0, 0.9999])
	var last_effects: Array = SwingBuild.effects_for(str(SwingBuild.BASE_ORDER.back()))
	_check(least == "%s~common~tin~-10" % SwingBuild.BASE_ORDER[0] and most == "%s~epic~bronze~10~%s" % [SwingBuild.BASE_ORDER.back(), last_effects.back()] and SwingBuild.know(least) and SwingBuild.know(most),
		"the dice's two ends: %s and %s" % [least, most])
	# Four lands' chests.
	var with := {}
	var all := {}
	odd = []
	for n in 4:
		var m: LandMap = WholeLand.make(424242 if n == 0 else 1000 + n * 7919)["map"]
		for c in LootPlan.make(m, FoePlan.make(m)):
			var kind := str(c["kind"])
			var source := kind if kind in ["first", "hidden", "site"] else "chest"
			var part := str(c.get("part", ""))
			all[source] = int(all.get(source, 0)) + 1
			if part != "":
				with[source] = int(with.get(source, 0)) + 1
				if SwingBuild.found_bits(part).is_empty():
					odd.append(part)
	var plain_share := float(with.get("chest", 0)) / maxf(float(all.get("chest", 0)), 1.0)
	_check(odd.is_empty() and int(with.get("first", 0)) == 0 and int(with.get("hidden", 0)) == int(all.get("hidden", 0)) and int(all.get("hidden", 0)) > 0,
		"four lands' chests: every part in them is a rolled one, never in the first chest, always in a hidden room's (%s of %s) %s" % [with, all, odd])
	_check(int(all.get("chest", 0)) >= 20 and absf(plain_share - float(LootPlan.PART_ODDS["chest"])) < 0.2, "and in about two in five of the ordinary ones (%d of %d)" % [int(with.get("chest", 0)), int(all.get("chest", 0))])
	# A chest with a part: opened, the part is a thing in it, one for the squad; taken, it is the taker's at the forge.
	var g = _game(424242, 1)
	await _frames(5)
	var loot = g.loot
	var k := _kind(g, "guarded")
	var grip := SwingBuild.found_id("cliffbone_grip", "rare", "bronze", 7)
	loot.chests[k]["plan"]["part"] = grip
	_check(g.owned[0] is Array and not (grip in g.owned[0]), "(a new character does not have this Cliffbone Grip)")
	_check(loot.open(k, 0), "(the chest opens)")
	var slots: Array = (loot.left_in(k, 0) as Array).filter(func(sl): return Rarity.is_part(str(sl[0])))
	_check(slots.size() == 1 and Rarity.part_of(str(slots[0][0])) == grip and int(slots[0][1]) == 1 and not (grip in g.owned[0]),
		"opened, the Cliffbone Grip is a thing in the chest, not yet anybody's (%s)" % str(loot.left_in(k, 0)))
	var thing := str(slots[0][0]) if slots.size() == 1 else Rarity.part_thing(grip)
	_check(is_equal_approx(Rarity.roll_of(thing), 0.07) and Rarity.of(thing) == "rare" and Rarity.ink(thing) == Rarity.INK["rare"] and Rarity.name_of(thing) == "Cliffbone Grip" and Rarity.icon(thing) != null,
		"it is rare (blue), as it was rolled, with its name and its picture; its roll is +%d%%" % roundi(Rarity.roll_of(thing) * 100.0))
	_check(not Rarity.text_of(thing).contains("bronze") and not Rarity.text_of(thing).contains("7%"), "its words never name its hidden metal or its roll: \"%s\"" % Rarity.text_of(thing))
	# What a part says in a chest's window or the inventory's foot: what it is, its seats, its Power or what it adds,
	# an epic's effect, in the foot's two lines (the first pictures of version 121 cut a Greatbow of Stone's words
	# off before its Power). And a long name leaves room for less of how it stands.
	var pix := Art.font(Art.TEXT)
	var silk := Art.font("Silkscreen-Regular")
	var foot_w := PackScreen.WIDE - PackScreen.PAD * 2.0
	var cut: Array = []
	var cramped: Array = []
	var forged: Array = ["gut_string"]
	for kind in SwingBuild.WEAPON_ORDER:
		forged.append_array(SwingBuild.made_parts(kind, "bronze"))
	for id in _part_ids() + forged:
		var told := Rarity.text_of(Rarity.part_thing(str(id)))
		if told == "" or PackScreen.lines_of(pix, told, Art.TEXT_SIZE, foot_w).size() > 2:
			cut.append(id)
		var nw := silk.get_string_size(Rarity.name_of(Rarity.part_thing(str(id))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var state := PackScreen.foot_state(silk, ("%s, in the chest" % SwingBuild.rarity(str(id))).to_upper(), foot_w - nw - 10.0)
		if nw > foot_w or nw + 10.0 + silk.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > foot_w:
			cramped.append(id)
	_check(cut.is_empty(), "every part's words fit the foot's two lines (%d parts; too long: %s)" % [(_part_ids() + forged).size(), str(cut)])
	_check(cramped.is_empty(), "and its name, with how it stands after it, fits the line above (too long: %s)" % str(cramped))
	_check(Rarity.text_of(Rarity.part_thing("greatbow~epic~bronze~5~earth")) == "Bow limbs. Two seats. Power 7.6. +25% damage to enemies with shields."
		and Rarity.text_of(Rarity.part_thing("moor_oak_haft~epic~bronze~0~anchor")) == "Hammer haft. One seat. +6% damage, -6% attack speed. First rune +10% while you stand still."
		and Rarity.text_of(Rarity.part_thing("twisted_sinew~common~tin~0")).begins_with("Bowstring. +") and Rarity.text_of(Rarity.part_thing("bronze_knob")) == "Sword pommel. +2% crit chance.",
		"it says what it is first: \"%s\" / \"%s\" / \"%s\"" % [Rarity.text_of(Rarity.part_thing("greatbow~epic~bronze~5~earth")), Rarity.text_of(Rarity.part_thing("moor_oak_haft~epic~bronze~0~anchor")), Rarity.text_of(Rarity.part_thing("twisted_sinew~common~tin~0"))])
	_check(PackScreen.foot_state(silk, "EPIC, IN THE CHEST", 200.0) == "EPIC, IN THE CHEST" and PackScreen.foot_state(silk, "EPIC, IN THE CHEST", 60.0) == "EPIC" and PackScreen.foot_state(silk, "EPIC, IN THE CHEST", 10.0) == "",
		"(how it stands is cut to what comes before its comma, then to nothing, as the room runs out)")
	loot.take_all(k, 0)
	var carried := func(id): return g.tools.bag_of(0).count(Rarity.part_thing(id))
	_check(not (grip in g.owned[0]) and int(carried.call(grip)) == 1 and not str(loot.left_in(k, 0)).contains("part:"),
		"taken, it is in their inventory (version 137) and gone from the chest")
	_check(str(loot.said) == "Found the Cliffbone Grip: take it to the forge to keep it", "and the screen says so: %s" % loot.said)
	var kept: Array = loot.keep_parts(0)
	_check(grip in g.owned[0] and int(carried.call(grip)) == 0 and kept == ["Cliffbone Grip"], "at the forge it is kept there, out of the inventory (%s)" % str(kept))
	loot.find_part(0, grip)
	_check(int((g.owned[0] as Array).count(grip)) == 1, "the very same part found again is kept once")
	var twin := SwingBuild.found_id("cliffbone_grip", "rare", "bronze", -4)
	loot.find_part(0, twin)
	_check(twin in g.owned[0] and grip in g.owned[0], "one that rolled differently is another part: both are kept")
	var had: int = (g.owned[0] as Array).size()
	loot.find_part(0, "cliffbone_grip~rare~gold~3")
	loot.find_part(0, "no_such_part")
	loot.find_part(0, "rapier~rare~bronze~3~wind")
	_check((g.owned[0] as Array).size() == had, "an id that could not have been rolled is no part, and is not kept")
	# The roll is in the damage.
	var b = g.builds[0]
	var data: Array = b.get_data()
	var blade := SwingBuild.found_id("rapier", "rare", "bronze", 7)
	var flat_blade := SwingBuild.found_id("rapier", "rare", "bronze", 0)
	loot.find_part(0, blade)
	var flat: Array = data.duplicate(true)
	flat[0] = flat_blade
	b.set_data(flat)
	var plain := float(b.compute()["damage"])
	var rolled: Array = data.duplicate(true)
	rolled[0] = blade
	b.set_data(rolled)
	var with_roll := float(b.compute()["damage"])
	_check(str(b.get_data()[0]) == blade and plain > 0.0 and is_equal_approx(with_roll, plain * 1.07), "a blade rolled +7%% hits 7%% harder (%.3f, %.3f)" % [with_roll, plain])
	# Saved with the character, and back when played again. An older character's parts become what they are now.
	var me: Dictionary = g._character_now(0)
	_check(not me.has("rolls") and grip in me.get("owned", []) and twin in me.get("owned", []) and blade in me.get("owned", []), "the character's save keeps the parts by their ids (no rolls beside them any more)")
	await _leave(g)
	(me["owned"] as Array).append_array(["houndhide_grip", "ochre_sabre"])
	me["rolls"] = {"houndhide_grip": 0.1, "brutes_slab": 0.5}
	g = _game(424242, 1, false, [me])
	await _frames(5)
	var mine: Array = g.owned[0]
	_check(grip in mine and twin in mine and blade in mine and str(g.builds[0].get_data()[0]) == blade and is_equal_approx(float(g.builds[0].compute()["damage"]), with_roll),
		"played again, the parts are back and the rolled blade is in the hand, hitting as hard")
	_check(not ("houndhide_grip" in mine) and not ("ochre_sabre" in mine) and SwingBuild.renew("houndhide_grip", true) in mine and "copper_sabre" in mine,
		"an older character's Houndhide Grip and Ochre Sabre are the parts they became (%s, the Copper Sabre)" % SwingBuild.renew("houndhide_grip", true))
	_check(not g._character_now(0).has("rolls"), "and the rolls an older character kept beside its parts are let go")
	await _leave(g)
	# An elite leaves a rolled part where it fell; an ordinary enemy now and then.
	var chance := float(Loot.ELITE_PART)
	var enemy_chance := float(Loot.ENEMY_PART)
	var gift_chance := float(Loot.ELITE_GIFT)
	Loot.ELITE_PART = 1.0
	Loot.ENEMY_PART = 0.0
	Loot.ELITE_GIFT = 0.0
	g = _game(424242, 1, true)
	await _frames(5)
	g.players[0].unhurt = true
	var before: Array = (g.owned[0] as Array).duplicate()
	var pair: Array = await _wake(g, "hound")
	_check(pair.size() == 2 and pair[0] != null and pair[1] != null, "(the elite hound and its pack are on the land)")
	var lying := func(): return g.loot.drops.lying.filter(func(l): return Rarity.is_part(str(l["item"])))
	if pair.size() == 2 and pair[1] != null:
		pair[1].take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
		_check((lying.call() as Array).is_empty(), "(with the odds at nothing, an ordinary hound leaves no part)")
	if pair.size() == 2 and pair[0] != null:
		pair[0].take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
	# It lies on the ground where the elite fell (version 120), in its rarity's beam, one for the squad.
	var fell: Array = lying.call()
	_check(fell.size() == 1 and not SwingBuild.found_bits(Rarity.part_of(str(fell[0]["item"]))).is_empty() and not bool(fell[0]["walk"]) and (g.owned[0] as Array) == before,
		"an elite hound leaves one rolled part on the ground, not yet anybody's: %s" % [fell.map(func(l): return l["item"])])
	if fell.size() == 1:
		var item := str(fell[0]["item"])
		_check(Drops.BEAM.has(Rarity.of(item)) and g.loot.said.contains("lies where it fell"), "it has a rarity (%s), so a beam, and the screen says it lies there (\"%s\")" % [Rarity.of(item), g.loot.said])
		g.players[0].global_position = (fell[0]["at"] as Vector2) + Vector2(0, 16)
		await _frames(3)
		_check(g.ui.prompts.any(func(pr): return str(pr["text"]) == "Pick up %s" % Rarity.name_of(item) and pr.get("ink") == Rarity.ink(item)), "the prompt names it in its rarity's colour (%s)" % str(g.ui.prompts))
		await _press(g.players[0], "interact_pressed")
	var in_bag: Array = (g.tools.bag_of(0).slots as Array).filter(func(sl): return Rarity.is_part(str(sl[0])))
	_check(in_bag.size() == 1 and (g.owned[0] as Array) == before and (lying.call() as Array).is_empty(), "picked up, it is in their inventory: %s" % [in_bag])
	g.loot.keep_parts(0)
	var new_parts: Array = (g.owned[0] as Array).filter(func(id): return not (id in before))
	_check(new_parts.size() == 1 and not SwingBuild.found_bits(str(new_parts[0])).is_empty(), "and the forge keeps it: %s" % [new_parts])
	# An ordinary enemy, with the odds made certain: one part, rolled by an enemy's weights. The moor's creatures and
	# the wildlife leave none.
	Loot.ELITE_PART = 0.0
	Loot.ENEMY_PART = 1.0
	var other = null
	for pack in g.foes.packs.values():
		for e in pack.members:
			if is_instance_valid(e) and not e.elite and float(e.hp) > 0.0 and other == null and str(e.kind) in Loot.PART_KINDS:
				other = e
	_check(other != null, "(another ordinary enemy is awake)")
	if other != null:
		var other_kind := str(other.kind)
		other.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
		fell = lying.call()
		_check(fell.size() == 1 and not SwingBuild.found_bits(Rarity.part_of(str(fell[0]["item"]))).is_empty(), "with the odds made certain, an ordinary %s leaves a rolled part too: %s" % [other_kind, fell.map(func(l): return l["item"])])
	_check(Loot.part_source("goblin", false) == "enemy" and Loot.part_source("boar", true) == "elite"
		and ["boar", "badger", "capercaillie", "rock_hare", "ptarmigan", "goat", "bat", "rock"].all(func(kind): return Loot.part_source(str(kind), false) == ""),
		"the goblins and the hounds are the enemies that can; the moor's creatures and the wildlife leave no part")
	# (A boar, and a hound that was called in, with the odds still certain.)
	for made in [["boar", false], ["hound", true]]:
		var beast = Make.make(str(made[0]))
		g.world.add_child(beast)
		beast.global_position = g.players[0].global_position + Vector2(40, 0)
		beast.summoned = bool(made[1])
		var lay: int = (lying.call() as Array).size()
		g.loot.foe_died(beast)
		await _frames(2)
		_check((lying.call() as Array).size() == lay, "a %s%s that falls leaves none, whatever the odds" % [made[0], " that was called in" if bool(made[1]) else ""])
		beast.queue_free()
	Loot.ELITE_PART = chance
	Loot.ENEMY_PART = enemy_chance
	Loot.ELITE_GIFT = gift_chance
	await _leave(g)


## Version 121. Darren, 11 December 2026: "Make the lab allow me to drop any part at my feet".
func _lab_drop() -> void:
	var g = _game(424242, 1)
	await _frames(5)
	var p = g.players[0]
	var drops = g.loot.drops
	var lying := func(): return drops.lying.filter(func(l): return Rarity.is_part(str(l["item"])))
	# The game's side: any part there is, a made one, a found one as it was rolled, a unique.
	var before: Array = (g.owned[0] as Array).duplicate()
	var near := true
	for id in ["bronze_warbow", "rapier~epic~bronze~4~wind", "cairn_head"]:
		var said := str(g.lab_drop_part(id))
		var fell: Array = lying.call()
		var ok: bool = said.begins_with("At your feet: %s" % str(SwingBuild.part_entry(id)["name"])) and not fell.is_empty() and Rarity.part_of(str(fell.back()["item"])) == id
		near = near and ok and (fell.back()["at"] as Vector2).distance_to(p.global_position) <= Drops.APART * 2.0 and not bool(fell.back()["walk"])
		_check(ok, "the lab drops %s: \"%s\"" % [id, said])
	_check(near and (lying.call() as Array).size() == 3 and (g.owned[0] as Array) == before, "they lie at the player's feet, each in a place of its own, as loot does: nobody's yet")
	var told := str(g.lab_drop_part("rapier~epic~bronze~4~wind"))
	_check(told.contains("epic, hidden metal bronze, roll +4%"), "of a found part the lab says what was rolled: \"%s\"" % told)
	_check(str(g.lab_drop_part("no_such_part")) == "That part cannot be dropped here." and str(g.lab_drop_part("rapier~rare~gold~0")) == "That part cannot be dropped here." and (lying.call() as Array).size() == 4,
		"what is no part is not dropped (%d lie there)" % (lying.call() as Array).size())
	# Picked up, it is theirs at the forge.
	var head: Array = (lying.call() as Array).filter(func(l): return Rarity.part_of(str(l["item"])) == "cairn_head")
	p.global_position = (head[0]["at"] as Vector2) + Vector2(0, 16)
	await _frames(3)
	_check(g.ui.prompts.any(func(pr): return str(pr["text"]) == "Pick up Cairn Head" and pr.get("ink") == Rarity.INK["legendary"]), "the prompt names the Cairn Head in orange (%s)" % str(g.ui.prompts))
	await _press(p, "interact_pressed")
	_check(g.tools.bag_of(0).count(Rarity.part_thing("cairn_head")) == 1 and (lying.call() as Array).size() == 3, "picked up, it is in their inventory")
	g.loot.keep_parts(0)
	_check("cairn_head" in g.owned[0] and g.tools.bag_of(0).count(Rarity.part_thing("cairn_head")) == 0, "(and the forge keeps it)")
	for d in (lying.call() as Array).duplicate():
		drops._lift(d)
	# The lab's page: a button for every part of the plan. On a controller the way in is the pause menu: A on its
	# "Lab" row (A pressed nothing in the pause menu or the lab before version 121).
	g.pause_menu.open()
	await _frames(2)
	var rows: Array = g.pause_menu.panel.find_children("*", "Button", true, false).filter(func(b): return (b as Button).text.begins_with("LAB"))
	_check(rows.size() == 1, "(the pause menu has its Lab row)")
	if rows.size() == 1:
		(rows[0] as Button).grab_focus()
		await _pad(JOY_BUTTON_A)
	var s = g.lab_screen
	_check(s.is_open and not g.pause_menu.is_open() and paused, "on a controller, A on the pause menu's Lab row opens the lab")
	g.open_lab()
	_check(s.is_open and s._page_buttons.has("Drop parts"), "the Highlands' lab has a Drop parts page")
	s._show_page("Drop parts")
	await _frames(2)
	var buttons: Array = s._list.find_children("*", "Button", true, false)
	var all_focus: bool = buttons.all(func(b): return (b as Button).focus_mode == Control.FOCUS_ALL and not (b as Button).disabled)
	for b in buttons:
		(b as Button).pressed.emit()
	var got := {}
	var odd: Array = []
	for l in lying.call():
		var id := Rarity.part_of(str(l["item"]))
		got[id] = true
		var bits := SwingBuild.found_bits(id)
		if not bits.is_empty() and (not (str(bits["metal"]) in SwingBuild.FOUND_METALS[bits["rarity"]]) or absf(float(bits["roll"])) > float(SwingBuild.ROLL) + 0.0001):
			odd.append(id)
	var missing: Array = []
	for id in SwingBuild.UNIQUE_PARTS + ["gut_string"]:
		if not got.has(id):
			missing.append(id)
	for kind in ["sword", "bow", "hammer", "staff"]:
		for metal in SwingBuild.CRAFT_METALS:
			for id in SwingBuild.made_parts(kind, str(metal)):
				if not got.has(id):
					missing.append(id)
	var found := {}
	for id in got:
		var bits := SwingBuild.found_bits(str(id))
		if not bits.is_empty():
			found["%s %s %s" % [bits["base"], bits["rarity"], bits["effect"]]] = true
	for base in SwingBuild.BASE_ORDER:
		for want in ["%s common " % base, "%s rare " % base] + SwingBuild.effects_for(str(base)).map(func(e): return "%s epic %s" % [base, e]):
			if not found.has(want):
				missing.append(want)
	_check(buttons.size() == (lying.call() as Array).size() and buttons.size() == got.size() and buttons.size() > 250, "each of its %d buttons drops a part of its own (%d lie there)" % [buttons.size(), (lying.call() as Array).size()])
	_check(missing.is_empty(), "every part of the plan has one: each made part in tin, copper and bronze, the gut string, each found part as a common one, a rare one and an epic one with each effect its kind can have, the four uniques %s" % [missing.slice(0, 8)])
	_check(odd.is_empty(), "a found part's hidden metal and roll are thrown as loot's are (a common one tin or copper, a rare or an epic one bronze, within a tenth) %s" % [odd.slice(0, 6)])
	_check(s.is_open and s._hint.text.begins_with("At your feet: "), "the lab stays open and says what fell: \"%s\"" % s._hint.text)
	# A controller: the buttons take the focus, and A presses the one that has it.
	for d in (lying.call() as Array).duplicate():
		drops._lift(d)
	var first: Button = buttons[0]
	first.grab_focus()
	await _frames(2)
	await _pad(JOY_BUTTON_A)
	_check(all_focus and first.has_focus() and (lying.call() as Array).size() == 1 and Rarity.part_of(str((lying.call() as Array)[0]["item"])) == str(SwingBuild.UNIQUE_PARTS[0]),
		"on a controller every button can take the focus, and A drops the one it is on (%s)" % [(lying.call() as Array).map(func(l): return l["item"])])
	s.close()
	await _frames(2)
	_check(not s.is_open and not paused and (lying.call() as Array).size() == 1, "closed, the game goes on with the part lying there")
	await _leave(g)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var g = _game(shot_seed, 1, true)
	await _frames(10)
	var loot = g.loot
	var p = g.players[0]
	p.unhurt = true
	# A chest, opened a step at a time, and its small inventory (version 60).
	var packs = g.packs
	var k := _kind(g, "first")
	await _before(g, p, k, -40.0)
	await _frames(30)
	await _snap("01_chest_shut")
	await _press(p, "interact_pressed")
	var marks := {3: "02_unlatched", 12: "03_lifting", 20: "04_thrown_open"}
	for n in 21:
		await physics_frame
		if marks.has(n):
			await _snap(marks[n])
	await _wait(func(): return packs.in_chest(0), 40)
	await _frames(4)
	await _snap("05_chest_inventory")
	packs.move(0, Vector2i(1, 0))
	await _frames(2)
	await _snap("06_chest_inventory_ore")
	packs.quick(0)
	await _frames(2)
	await _snap("07_everything_taken")
	await _wait(func(): return not packs.is_open(0), 40)
	await _frames(90)
	await _snap("08_chest_empty")
	# A richer chest (the Watchpost's or the Quarry's).
	var s := _kind(g, "site")
	g.foes.on = false
	await _before(g, p, s, 40.0)
	await _frames(30)
	await _snap("11_site_chest")
	await _press(p, "interact_pressed")
	await _wait(func(): return packs.in_chest(0), 40)
	await _frames(4)
	await _snap("12_site_chest_inventory")
	packs.quick(0)
	await _wait(func(): return not packs.is_open(0), 40)
	# A full bag: what does not fit stays in the chest.
	var s2 := _kind(g, "site", 1)
	var full: Array = []
	for n in Bag.SLOTS:
		full.append(["stone", Bag.STACK])
	g.tools.bag_of(0).set_data(full)
	await _before(g, p, s2, -44.0)
	loot.use_chest(s2, 0)
	await _wait(func(): return packs.in_chest(0), 40)
	packs.quick(0)
	await _frames(4)
	await _snap("13_bag_full_rest_stays")
	packs.back(0)
	await _frames(80)
	await _snap("14_chest_gold_showing")
	g.tools.bag_of(0).set_data([["stone", 12], ["wood", 6], ["tin_ore", 3], ["copper_ore", 2]])
	# An elite falls.
	g.foes.on = true
	var pair: Array = await _wake(g, "hound")
	if pair.size() == 2 and pair[0] != null:
		for e in g.foes.all():
			e.stun_time = 99.0
		p.global_position = pair[0].global_position + Vector2(-60, 10)
		g.rig.snap()
		await _frames(20)
		g.land.settle()
		await _snap("15_elite_hound")
		pair[0].take_hit(pair[0].hp, Vector2.RIGHT, 0.0, false, Color.WHITE)
		for n in 70:
			await physics_frame
			if n == 16 or n == 30 or n == 44 or n == 69:
				await _snap("16_elite_falls_%d" % n)
	# The whole Warhorn in the purse.
	loot.give(0, "horn_body", 1, p.global_position)
	loot.give(0, "horn_mouthpiece", 1, p.global_position)
	await _frames(80)
	await _snap("17_whole_warhorn")
	# A thrown pebble and the elite's rock, over their shadows.
	g.foes.on = false
	for e in g.foes.all():
		e.queue_free()
	p.global_position = g.map.spawn * TILE + Vector2(0, 60)
	g.rig.snap()
	await _frames(20)
	g.land.settle()
	for kind in ["pebble", "rock"]:
		var r := Rock.new()
		r.kind = kind
		r.from = p.global_position + Vector2(-190, -30)
		r.to = p.global_position + Vector2(40, 6)
		r.flight = 1.0
		r.damage = 0.0
		g.world.add_child(r)
		for n in 58:
			await physics_frame
			if n == 8 or n == 28 or n == 44 or n == 56:
				await _snap("18_%s_shadow_%02d" % [kind, n])
		await _frames(30)
	# Two players, each with their purse.
	await _leave(g)
	g = _game(shot_seed, 2)
	await _frames(10)
	k = _kind(g, "first")
	await _before(g, g.players[0], k, -40.0)
	g.players[1].global_position = g.players[0].global_position + Vector2(80, 6)
	g.loot.use_chest(k, 1)
	g.loot.give(1, "horn_bell", 1, g.players[1].global_position)
	await _wait(func(): return g.packs.in_chest(1), 40)
	await _frames(4)
	await _snap("19_two_players_chest_inventory")
	g.packs.quick(1)
	await _wait(func(): return not g.packs.is_open(1), 40)
	await _frames(100)
	await _snap("20_two_players_purses")
	await _leave(g)


## The keepers' finds (version 110): the Wider thread, the Split thread and the Shale Limbs lie in the land, each for a
## character to take once with the interact button. (tests/split_thread.gd checks where they lie on other lands.)
func _keepers() -> void:
	var g = _game(424242, 1)
	await _frames(5)
	var finds = g.finds
	_check(finds != null and finds.spots.size() == 2, "the land has the keepers' two finds (%s)" % (str(finds.spots.size()) if finds != null else "none"))
	if finds == null or finds.spots.size() < 2:
		await _leave(g)
		return
	var k := -1
	for i in finds.spots.size():
		if str(finds.spots[i]["id"]) == "split":
			k = i
	var p = g.players[0]
	_check(k >= 0 and not ("split" in g.owned[0]) and not finds.lies(k) and finds.shut_in(k), "the Split thread waits in the Shale Wyrm's hoard for a new character, unseen")
	g.find_room(int(g.deep_plan["hoard"]["veil"]))
	await _frames(2)
	_check(finds.lies(k), "and lies there once the Wyrm has fallen")
	p.global_position = (finds.spots[k]["foot"] as Vector2) * 2.0 + Vector2(0, 22)
	p.input.stick_aim = Vector2.UP
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	_check(p.interact_ready and g.ui.prompts.any(func(pr): return str(pr["text"]) == "Take the Split thread"), "standing at it, it can be taken (%s)" % str(g.ui.prompts))
	await _press(p, "interact_pressed")
	await _frames(2)
	_check("split" in g.owned[0] and not finds.lies(k), "the interact button takes it: theirs at the forge, gone from its slab")
	var me: Dictionary = g._character_now(0)
	_check("split" in me.get("owned", []), "their save keeps it")
	await _leave(g)
	g = _game(424242, 1, false, [me])
	await _frames(5)
	var gone := true
	for i in g.finds.spots.size():
		if str(g.finds.spots[i]["id"]) == "split":
			gone = not g.finds.lies(i)
	_check(gone and "split" in g.owned[0], "played again, it is still theirs and does not lie there for them")
	await _leave(g)


# --- Loot on the ground, and all loot the squad's (version 120) ------------------------------

func _ground() -> void:
	# How rare things are, and the colours.
	_check(Rarity.of("tinkers_thimble") == "accessory" and Rarity.of("scrap_helm") == "common" and Rarity.of("passive_blank") == "rare" and Rarity.of("active_blank") == "epic" and Rarity.of("blank_stone") == "epic"
		and Rarity.of("horn_bell") == "quest" and Rarity.of("tin_ore") == "" and Rarity.of("coins") == "" and Rarity.ink("tin_ore").a == 0.0,
		"an accessory has a colour of its own (version 172), scrap armour is common, a passive blank rare, an active one and the Blank stone epic, the Warhorn's pieces quest items; ore and coins have no rarity")
	var odd: Array = []
	var ids := _part_ids()
	for id in ids:
		var thing := Rarity.part_thing(str(id))
		var want := SwingBuild.rarity(str(id))
		if Rarity.of(thing) != want or not (want in Rarity.ORDER) or Rarity.icon(thing) == null or Rarity.name_of(thing) == "" or not Rarity.known(thing):
			odd.append(id)
	_check(odd.is_empty() and ids.size() > 200 and Rarity.of(Rarity.part_thing("rapier~rare~bronze~0")) == "rare" and Rarity.of(Rarity.part_thing("greatsword~epic~bronze~0~damage")) == "epic"
		and Rarity.of(Rarity.part_thing("cliffstone_limbs")) == "legendary" and Rarity.of(Rarity.part_thing("copper_sabre")) == "common",
		"each of %d found parts (every base at every rarity, every effect an epic can have, the four uniques) has its rarity, its name and its picture as a thing; a made part is common: %s" % [ids.size(), odd])
	var inks: Array = Rarity.ORDER.map(func(r): return (Rarity.INK[r] as Color).to_html(false))
	var same := false
	for n in inks.size():
		if inks.count(inks[n]) > 1 or inks[n] == Rarity.DANGER.to_html(false):
			same = true
	var c := Rarity.INK
	_check(not same and (c["common"] as Color).s < 0.2 and (c["rare"] as Color).b > (c["rare"] as Color).r and absf((c["epic"] as Color).h - 0.75) < 0.08
		and absf((c["legendary"] as Color).h - 0.08) < 0.04 and absf((c["quest"] as Color).h - 0.35) < 0.06
		and absf((c["accessory"] as Color).h - 0.93) < 0.03 and (c["accessory"] as Color).s < 0.6,
		"common white, rare blue, epic purple, legendary orange, quest items green, accessories rose: six colours, none the danger marks' red (%s)" % [inks])
	# An accessory's glow and beam grow with each step of combining (none can be combined yet: every one is at its first).
	var ones: Array = Accessories.ITEMS.keys().filter(func(id): return Accessories.grade(str(id)) == 1 and Rarity.of(str(id)) == "accessory")
	_check(ones.size() == Accessories.ITEMS.size() and Accessories.glow(1) < Accessories.glow(2) and Accessories.glow(2) < Accessories.glow(3) and Accessories.glow(9) <= 1.0
		and is_equal_approx(Drops.beam_high("tinkers_thimble"), Drops.BEAM["accessory"]) and Rarity.piece_glow("bandolier", 1).get_size() == Vector2(72, 24),
		"every accessory is at its first step; each step of combining makes the glow stronger, and its light in the satchel follows its cells")
	# (Version 121: what was rolled is the part's id, so the thing's own roll is always 0.)
	_check(Rarity.part_thing("rapier~rare~bronze~-7") == "part:rapier~rare~bronze~-7:0" and Rarity.part_of("part:rapier~rare~bronze~-7:0") == "rapier~rare~bronze~-7" and is_equal_approx(Rarity.roll_of("part:rapier~rare~bronze~-7:0"), -0.07)
		and is_equal_approx(Rarity.roll_of("part:rapier~rare~bronze~55:0"), SwingBuild.ROLL) and not Rarity.known("part:no_such_part:1") and not Rarity.known("part:rapier~rare~gold~3:0") and not Rarity.known("crown") and Rarity.known("coins"),
		"a part as a thing carries what was rolled in its id, the roll cut back to a tenth; a thing the game does not know is not one")
	# The danger marks are red now (legendary is orange).
	var Warn = load("res://scripts/fx/warn.gd")
	var hue: float = (Warn.HOT as Color).h
	var orange := 0
	for file in ["fx/warn_circle_r58.png", "fx/warn_lane_wide_lock.png", "fx/warn_lane_thin_aim.png", "fx/warn_ring.png"]:
		var img: Image = Art.texture(file).get_image()
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				if px.a > 0.0 and px.s > 0.4 and px.h > 0.045 and px.h < 0.2:
					orange += 1
	_check(Warn.HOT == Rarity.DANGER and (hue < 0.03 or hue > 0.97) and orange == 0, "the danger marks are red: the code's own colour, and no orange is left in their pictures (%d orange pixels)" % orange)

	var gift_chance := float(Loot.ELITE_GIFT)
	var part_chance := float(Loot.ELITE_PART)
	Loot.ELITE_GIFT = 1.0
	Loot.ELITE_PART = 0.0
	Loot.ENEMY_PART = 0.0
	var g = _game(424242, 2)
	await _frames(5)
	var loot = g.loot
	var drops = loot.drops
	var a = g.players[0]
	var b = g.players[1]
	a.unhurt = true
	b.unhurt = true
	# Small on the ground (Darren, 10 December 2026: "Make loot a little smaller, accessories are huge"), and low in
	# the beam ("Probably a bit high above the bottom of the beam too").
	var big: Array = []
	var things: Array = Accessories.ORDER.duplicate()
	for id in _part_ids():
		things.append(Rarity.part_thing(str(id)))
	things.append_array(["scrap_helm", "scrap_jerkin", "scrap_boots", "horn_bell", "horn_body", "horn_mouthpiece", "passive_blank", "active_blank", "blank_stone", "tin_ore", "wood", Loot.THREAD])
	for it in things:
		var look: Dictionary = drops.look_of(str(it))
		var size: Vector2 = look.get("size", Vector2.ZERO)
		var most := Vector2(16, 13) if Accessories.has(str(it)) else Vector2(30, 24)
		if look.is_empty() or size.x > most.x or size.y > most.y or maxf(size.x, size.y) < 8.0:
			big.append([it, size])
		elif look.has("tex"):
			var img: Image = (look["tex"] as Texture2D).get_image()
			var full: Image = Rarity.icon(str(it)).get_image()
			var box: Vector2 = Rarity.GROUND_THING if ItemArt.painted(str(it)) and not Accessories.has(str(it)) and not Armour.has(str(it)) else Rarity.GROUND_BOX      # (version 177: a painted stone or bar lies as big as its old picture there did)
			if img == null or img.get_used_rect().size != img.get_size() or size.x > box.x or size.y > box.y or size.y >= float(full.get_used_rect().size.y) * 0.75 + 1.0:
				big.append([it, size, "picture"])
	var thimble: Vector2 = drops.look_of("tinkers_thimble")["size"]
	_check(big.is_empty() and thimble.y <= 13.0 and thimble.x <= 12.0 and float(drops.HOVER) <= 6.0,
		"on the ground an accessory is no bigger than 16 by 13 pixels, a part no longer than 30, each under three quarters of its icon, and it hovers no more than 6 over the beam's foot (thimble %s; too big: %s)" % [thimble, big])
	Sim.seed_with(11)
	var home: Vector2 = a.global_position
	b.global_position = home + Vector2(-110, 0)
	var e = Make.make("slinger", true)
	g.world.add_child(e)
	e.global_position = home + Vector2(40, 0)
	var coins := [int(loot.purses[0].coins), int(loot.purses[1].coins)]
	var memory := [int(loot.purses[0].memory), int(loot.purses[1].memory)]
	loot.foe_died(e)
	e.queue_free()
	var ore := func(i: int) -> int: return g.tools.bag_of(i).count("tin_ore") + g.tools.bag_of(i).count("copper_ore")
	_check(loot.purses[0].memory - int(memory[0]) == int(Loot.ELITE_MEMORY) and loot.purses[1].memory - int(memory[1]) == int(Loot.ELITE_MEMORY), "two players, an elite falls: its Memory is everybody's")
	_check(loot.purses[0].coins > int(coins[0]) and loot.purses[1].coins == int(coins[1]) and int(ore.call(0)) >= int(Loot.ELITE_ORE_MIN) and int(ore.call(1)) == 0,
		"its coins and its ore are ONE lot, for the player nearest where it fell (coins %d and %d, ore %d and %d)" % [loot.purses[0].coins, loot.purses[1].coins, int(ore.call(0)), int(ore.call(1))])
	var lies: Array = drops.lying.filter(func(l): return Accessories.has(str(l["item"])))
	_check(lies.size() == 1 and drops.lying.size() == 1 and int(lies[0]["n"]) == 1 and not bool(lies[0]["walk"]), "its accessory lies on the ground: ONE, for the squad (%s)" % [drops.data()])
	if lies.size() != 1:
		Loot.ELITE_GIFT = gift_chance
		Loot.ELITE_PART = part_chance
		Loot.ENEMY_PART = enemy_part
		await _leave(g)
		return
	var d: Dictionary = lies[0]
	var id := str(d["item"])
	var at: Vector2 = d["at"]
	var tile := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
	_check(g.tools.bag_of(0).count(id) == 0 and g.tools.bag_of(1).count(id) == 0 and loot.said == "%s lies where it fell" % Accessories.name_of(id), "nobody has it yet, and the screen says it lies there (\"%s\")" % loot.said)
	_check(g.map.walkable(tile.x, tile.y) and not g.map.is_rock(tile.x, tile.y) and at.distance_to(home + Vector2(40, 0)) < 120.0, "on open ground, where the elite fell")
	_check(d.get("node") is Node2D and (d["node"] as Node2D).get_parent() == g.world and (d["node"] as Node2D).is_in_group("unlit") and Drops.BEAM.has(Rarity.of(id)),
		"it stands in the world in its beam, which the dark does not dim")
	a.global_position = home + Vector2(-300, 0)
	b.global_position = home + Vector2(-340, 0)
	await _frames(3)
	_check(not g.ui.prompts.any(func(pr): return str(pr["text"]).begins_with("Pick up")), "far from it, nothing is offered")
	b.global_position = at + Vector2(0, 16)
	await _frames(3)
	_check(b.interact_ready and g.ui.prompts.any(func(pr): return str(pr["text"]) == "Pick up %s" % Accessories.name_of(id) and pr.get("ink") == Rarity.INK["accessory"]),
		"standing by it, the prompt names it in its rarity's colour (%s)" % str(g.ui.prompts))
	await _frames(40)
	_check(g.tools.bag_of(1).count(id) == 0 and drops.has(id), "it is not picked up by standing there")
	await _press(b, "interact_pressed")
	_check(g.tools.bag_of(1).count(id) == 1 and g.tools.bag_of(0).count(id) == 0 and not drops.has(id) and not str(loot.said).begins_with("Found:"),
		"the interact button picks it up: whoever does has it, and nobody else (\"%s\")" % loot.said)
	_check(not is_instance_valid(d["node"]) or (d["node"] as Node).is_queued_for_deletion(), "(its picture is gone from the land)")
	_check(g.interactables.filter(func(it): return it.has("ink")).is_empty(), "(and so is its button)")
	# Passing it on: there is no trade screen. Player two drops it from the inventory, player one picks it up.
	var packs = g.packs
	b.face_dir = Vector2.DOWN
	_check(packs.open(1), "(player two opens the inventory)")
	var v = packs.views[1]
	var bag1: Bag = g.tools.bag_of(1)
	for n in bag1.slots.size():
		if str(bag1.slots[n][0]) == id:
			v.slot = n
	_check(packs.can_drop(1) and packs.drop_hint(1) == "G: drop" and packs.drop_hint(0) == "", "on a thing in the bag, the foot offers to drop it (\"%s\")" % packs.drop_hint(1))
	packs.drop(1)
	lies = drops.lying.filter(func(l): return str(l["item"]) == id)
	_check(bag1.count(id) == 0 and lies.size() == 1 and v.note == "Dropped %s. It lies in front of you." % Accessories.name_of(id), "dropped, it is out of the bag and on the ground (\"%s\")" % v.note)
	packs.close(1)
	if lies.size() == 1:
		d = lies[0]
		var gap: float = (d["at"] as Vector2).distance_to(b.global_position)
		_check(gap > 8.0 and gap < 90.0 and not bool(d["walk"]), "in front of whoever dropped it (%.0f away)" % gap)
		_check((d["it"]["at"] as Vector2).distance_to(b.global_position) < Drops.REACH - 6.0, "within reach: whoever dropped it could pick it straight back up")
		# Dropped facing down the screen it lies in front of their feet, so its prompt stands over their head, not
		# across their picture (about 43 tall); for somebody standing in front of it, it is just over the thing.
		var top: float = (d["it"]["at"] as Vector2).y - drops.lift_for(d, 1)
		_check(top < b.global_position.y - 50.0, "its prompt stands over the head of whoever stands right behind it (%.0f over their feet)" % (b.global_position.y - top))
		await _frames(40)
		_check(bag1.count(id) == 0 and drops.has(id), "it does not jump back into their bag: it waits for the button")
		b.global_position = home + Vector2(-340, 0)
		a.global_position = (d["at"] as Vector2) + Vector2(0, 16)
		await _frames(3)
		_check(is_equal_approx(drops.lift_for(d, 0), 44.0) and g.ui.prompts.any(func(pr): return is_equal_approx((pr["at"] as Vector2).y, (d["it"]["at"] as Vector2).y - 44.0)), "(and just over the thing for somebody in front of it)")
		await _press(a, "interact_pressed")
		_check(g.tools.bag_of(0).count(id) == 1 and bag1.count(id) == 0 and not drops.has(id), "the other player picks it up: that is how a thing is passed on")
	# A whole stack goes at once; a material glows no colour, and waits for the button like anything dropped by hand.
	var bag0: Bag = g.tools.bag_of(0)
	bag0.add("tin_ore", 12)
	var stack := bag0.count("tin_ore")
	a.face_dir = Vector2.DOWN
	packs.open(0)
	for n in bag0.slots.size():
		if str(bag0.slots[n][0]) == "tin_ore":
			packs.views[0].slot = n
	packs.drop(0)
	packs.close(0)
	lies = drops.lying.filter(func(l): return str(l["item"]) == "tin_ore")
	_check(bag0.count("tin_ore") == 0 and lies.size() == 1 and int(lies[0]["n"]) == stack and not bool(lies[0]["walk"]) and drops.words(lies[0]) == "Pick up Tin ore x %d" % stack and Rarity.of("tin_ore") == "",
		"a stack is dropped whole, as one drop (%s)" % [drops.data()])
	packs.open(0)
	packs.views[0].side = 1
	_check(not packs.can_drop(0) and packs.drop_hint(0) == "", "nothing is dropped from the satchel's side")
	packs.close(0)
	# An accessory everybody has already: coins in its place, for whoever is nearest.
	bag1.add(id, 1)
	var had: int = loot.purses[0].coins
	var n_lying: int = drops.lying.size()
	loot.gift(id, a.global_position)
	_check(loot.purses[0].coins - had == int(Loot.GIFT_COINS) and drops.lying.size() == n_lying and loot.said.contains("again"), "an accessory everybody playing has already turns into coins for the nearest (\"%s\")" % loot.said)
	bag1.take(id, 1)
	loot.gift(id, a.global_position)
	_check(drops.lying.size() == n_lying + 1 and drops.has(id), "one that somebody lacks lies there, to be passed on")
	# A material that does not fit lies there for whoever walks over it with room, as it did.
	b.global_position = home + Vector2(-340, 0)
	a.global_position = home
	bag0.add("stone", Bag.SLOTS * Bag.STACK)
	_check(bag0.room("copper_bar") == 0, "(player one's bag is full)")
	loot.give(0, "copper_bar", 3, home)
	lies = drops.lying.filter(func(l): return str(l["item"]) == "copper_bar")
	_check(lies.size() == 1 and int(lies[0]["n"]) == 3 and bool(lies[0]["walk"]) and not lies[0].has("it"), "a material that does not fit lies where it fell, with no button: it is walked over")
	await _frames(20)
	_check(drops.has("copper_bar") and bag0.count("copper_bar") == 0, "(not by somebody with no room)")
	if lies.size() == 1:
		b.global_position = lies[0]["at"]
		await _frames(3)
		_check(bag1.count("copper_bar") == 3 and not drops.has("copper_bar"), "whoever walks over it with room has it: here the other player")
	# The world keeps what lies on it.
	drops.drop("horn_mouthpiece", 1, home + Vector2(60, 30))
	drops.drop(Rarity.part_thing("rapier~rare~bronze~5"), 1, home + Vector2(-60, 30))
	var data: Array = g._world_now().get("drops")
	_check(data.size() == drops.lying.size() and data.size() >= 4 and str(data).contains("horn_mouthpiece") and str(data).contains("part:rapier~rare~bronze~5:0") and str(data).contains("tin_ore"),
		"what lies on the ground is in the world's save (%s)" % [data])
	var buttons: int = g.interactables.filter(func(it): return it.has("ink")).size()
	drops.set_data(data + [{"item": "", "n": 1, "x": 0, "y": 0}, {"item": "tin_ore"}, 7, {"item": "coins", "n": 5, "x": 1, "y": 1}, {"item": 5, "n": 1, "x": 4, "y": 4}])
	_check(str(drops.data()) == str(data) and g.interactables.filter(func(it): return it.has("ink")).size() == buttons, "read back as written (what makes no sense is passed over), with one button for each")
	var world: Dictionary = g._world_now().duplicate(true)
	await _leave(g)
	g = _game(424242, 1, false, [], world)
	await _frames(5)
	_check(str(g.loot.drops.data()) == str(data), "played again, it all lies where it lay (%s)" % [g.loot.drops.data()])
	# The Warhorn's mouthpiece lying there: the Den's elite drops no second one, and somebody who carries it cannot take another.
	var again = Make.make("hound", true)
	again.set_meta("horn", true)
	g.world.add_child(again)
	again.global_position = g.players[0].global_position + Vector2(40, 0)
	Loot.ELITE_GIFT = 0.0
	g.loot.foe_died(again)
	again.queue_free()
	_check(g.loot.drops.lying.filter(func(l): return str(l["item"]) == "horn_mouthpiece").size() == 1, "a piece that lies on the ground is not dropped a second time")
	var bell: Dictionary = g.loot.drops.lying.filter(func(l): return str(l["item"]) == "horn_mouthpiece")[0]
	g.tools.bag_of(0).put_back("horn_mouthpiece")
	_check(not g.loot.drops.take(bell, 0) and g.tools.bag_of(0).count("horn_mouthpiece") == 1 and g.loot.drops.has("horn_mouthpiece"), "whoever carries that piece already leaves it lying")
	Loot.ELITE_GIFT = gift_chance
	Loot.ELITE_PART = part_chance
	Loot.ENEMY_PART = enemy_part
	await _leave(g)

