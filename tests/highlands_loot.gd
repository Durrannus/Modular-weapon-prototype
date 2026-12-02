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
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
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
const TILE := 32.0
const SWING_TICKS := 29
const ROOT := "user://test_loot_saves"

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 424242
var seeds := 12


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
		_check(Bag.NAMES.has(item), "and a name for it")
	for name in ["drop_coins", "item_coins", "memory_mote", "hud_coin", "chest", "chest_empty", "item_horn_body", "item_horn_bell", "item_horn_mouthpiece", "drop_horn_body", "drop_horn_bell", "drop_horn_mouthpiece"]:
		_check(ItemArt.size(name) != Vector2.ZERO, "the loot art has %s" % name)
	_check(ItemArt.size("chest") == Vector2(18, 20) and ItemArt.size("memory_mote") == Vector2(7, 7) and ItemArt.size("drop_coins") == Vector2(12, 12), "one frame of a strip is measured, not the whole strip")
	_check(ItemArt.size("item_nothing") == Vector2.ZERO, "a picture nobody drew has no size")
	for piece in Loot.HORN.values():
		_check(piece in Loot.KEPT and Loot.KEPT_NAMES.has(piece), "%s is a kept thing with a name" % piece)


# --- Where the chests stand ----------------------------------------------------------------

func _plans() -> void:
	var total := 0
	var tight := 0
	var kinds := {}
	var slowest := 0.0
	for n in seeds:
		var seed_value := 424242 if n == 0 else 1000 + n * 7919
		var m := WorldGen.make(seed_value)
		var groups := FoePlan.make(m)
		var t0 := Time.get_ticks_usec()
		var plan := LootPlan.make(m, groups)
		slowest = maxf(slowest, float(Time.get_ticks_usec() - t0) / 1000.0)
		_check(str(plan) == str(LootPlan.make(m, groups)) and str(plan) == str(LootPlan.make(WorldGen.make(seed_value), groups)), "world %d: the same land gives the same chests" % seed_value)
		total += plan.size()
		var seen := m.reach(Vector2i(m.spawn))
		var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
		var lived := {}
		for g in groups:
			lived[int(g["pocket"])] = true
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
					if lived.has(int(c["pocket"])) or d < FoePlan.SAFE:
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
		_check(copper_near == 0 and copper_chests > 0, "world %d: no chest in a place nearer the cave than the Old Quarry holds copper (version 94; %d stacks of copper in the chests farther out)" % [seed_value, copper_chests])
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
		_check(ok_hidden and hidden > 3 and hidden < sealed / 2, "world %d: every hidden room has a chest, and no other place sealed in the rock has one (version 72; %d hidden rooms of %d sealed places)" % [seed_value, hidden, sealed])
		for site in ["watchpost", "quarry"]:
			var pocket := int(m.sites[site]["pocket"])
			_check(by_pocket.has(pocket) and str(by_pocket[pocket]["kind"]) == "site", "world %d: the %s has its chest" % [seed_value, site])
			if by_pocket.has(pocket):
				var plain_most := roundi(float(LootPlan.COINS_MAX) * 1.3)
				_check(int(by_pocket[pocket]["coins"]) >= roundi(float(LootPlan.COINS_MIN) * LootPlan.RICH) and (by_pocket[pocket]["items"] as Array).filter(func(it): return str(it[0]) != "potion").size() == 2 and int(by_pocket[pocket]["memory"]) > roundi(float(LootPlan.MEMORY) * 1.3) and plain_most > 0,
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
	var n := (veil["tiles"] as PackedInt32Array).bsearch(y * LandMap.SIZE + x)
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
	_check(int(roundf(g.charts.kinds_img.get_pixel(tile.x, tile.y).r * 255.0)) == LandMap.ROCK, "the maps show rock there too")
	var things_before := m.things.size()
	# The wall dug from the end of the tunnel, with the pickaxe.
	var pl = g.players[0]
	pl.global_position = (Vector2(before) + Vector2(0.5, 0.5)) * TILE
	pl.input.stick_aim = Vector2(wall - before)
	pl.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()
	g.tools.hold_tool(0, "pickaxe")
	pl.input.attack_held = true
	await _wait(func(): return m.veil_at(wall.x, wall.y) < 0, SWING_TICKS * 5)
	pl.input.attack_held = false
	await _frames(SWING_TICKS + 2)
	var back := true
	var tiles: PackedInt32Array = veil["tiles"]
	for n in tiles.size():
		if m.kinds[tiles[n]] != (veil["kinds"] as PackedByteArray)[n] or m.veil_at(tiles[n] % LandMap.SIZE, tiles[n] / LandMap.SIZE) >= 0:
			back = false
	_check(m.opened == [v] and back and not m.dug.has(wall.y * LandMap.SIZE + wall.x), "dug, the veil lifts: the whole room is as it was made, its wall too (it was only ever the veil)")
	_check(m.things.size() == things_before + (veil["things"] as Array).size(), "and what stood in it stands on the land again (%d things)" % (veil["things"] as Array).size())
	seen = m.reach(Vector2i(m.spawn))
	_check(m.reached(seen, tile.x, tile.y - 1) or m.reached(seen, tile.x, tile.y + 1) or m.reached(seen, tile.x - 1, tile.y) or m.reached(seen, tile.x + 1, tile.y), "the chest can be walked to now, through the tunnel")
	_check(not loot.veiled(k) and (loot.chests[k]["sprite"] as Sprite2D).visible and loot.said == g.ROOM_FOUND, "its chest is there, and the screen says so (\"%s\")" % loot.said)
	g.land.settle()
	var path: PackedVector2Array = g.foes.nav.path(pl.global_position, (Vector2(tile) + Vector2(0.5, 1.5)) * TILE)
	_check(path.size() > 1 and (path[path.size() - 1] - (Vector2(tile) + Vector2(0.5, 1.5)) * TILE).length() < TILE * 2.0, "the enemies' way-finding knows the room is open (%d steps)" % path.size())
	await _frames(2)
	_check(int(roundf(g.charts.kinds_img.get_pixel(tile.x, tile.y).r * 255.0)) == (veil["kinds"] as PackedByteArray)[tiles.bsearch(tile.y * LandMap.SIZE + tile.x)], "and the maps show the room")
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
	_check(other >= 0 and m.veil_at((m.veils[other]["tiles"] as PackedInt32Array)[0] % LandMap.SIZE, (m.veils[other]["tiles"] as PackedInt32Array)[0] / LandMap.SIZE) == other, "and the rooms nobody found are still veiled")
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
	var planned := LootPlan.make(WorldGen.make(424242), FoePlan.make(g.map))
	planned.append_array(g.crown_plan.get("chests", []))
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
	_check(loot.flies.all(func(f): return bool(f["mote"])) and loot.lying.is_empty(), "nothing spills on the floor: only the Memory is seen to rise")
	await _frames(20)
	_check((loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest", 3), "the lid is seen to open, a picture at a time")
	_check(not packs.is_open(0), "(its inventory is not open while the lid is still going up)")
	_check(await _wait(func(): return packs.in_chest(0), 40) >= 0, "once the lid is up, the chest's own small inventory opens beside yours")
	var v = packs.views[0]
	_check(paused and v.side == 1 and v.cslot == 0, "the game stands still, and the cursor is on the chest's first slot")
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
	_check(gift == "" or loot.said == "Found: %s" % Accessories.name_of(gift), "(and the accessory, which the screen will say once it closes)")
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
	_check(Rect2(0, 0, 640, 360).encloses(r.grow(4)) and r.position.x > 10.0 + 92.0, "the purse is drawn beside the health bar (%s)" % str(r))
	_check(not r.grow(4).intersects(g.tools.belt_rect(0).grow(4)), "clear of the tool belt")
	# A richer chest.
	var s := _kind(g, "site")
	var before: int = purse.coins
	_check(loot.open(s, 0) and loot.take_all(s, 0) and purse.coins - before >= int(loot.chests[s]["plan"]["coins"]) and bag.count("tin_ore") > 0 and bag.count("copper_ore") > 0 and bag.count("tin_bar") + bag.count("copper_bar") == 0, "a named place's chest holds both kinds of ore")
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
	for i in 2:
		var share: Array = loot.left_in(k, i)
		_check(loot.purses[i].memory == int(c["memory"]) and share.size() >= 2 and str(share[0]) == str(["coins", int(c["coins"])]) and str(share[1]) == str(c["items"][0]), "player %d has their own full share of it waiting in it (%s)" % [i + 1, str(share)])
	var packs = g.packs
	_check(await _wait(func(): return packs.in_chest(1), 40) >= 0 and not packs.is_open(0), "its inventory opens for the one who opened it")
	_check(packs.plate(1).position.x > 320.0 - 8.0, "on their side of the screen")
	packs.quick(1)
	await _wait(func(): return not packs.is_open(1), 40)
	_check(g.tools.bag_of(1).count(str(c["items"][0][0])) == int(c["items"][0][1]) and loot.left_in(k, 1).is_empty() and loot.has_left(k, 0), "they take theirs; the first player's is still there")
	await _before(g, g.players[0], k)
	g.players[1].global_position += Vector2(400, 0)
	await _frames(3)
	_check(g.ui.prompts.any(func(pr): return str(pr["text"]) == "Look in the chest"), "the chest is offered to the first player (\"Look in the chest\")")
	await _press(g.players[0], "interact_pressed")
	_check(packs.in_chest(0), "and opens at once for them")
	packs.quick(0)
	await _wait(func(): return not packs.is_open(0), 40)
	_check(loot.purses[0].coins == int(c["coins"]) and g.tools.bag_of(0).count(str(c["items"][0][0])) == int(c["items"][0][1]) and not loot.any_left(k), "who takes their own")
	await _frames(70)
	_check((loot.chests[k]["sprite"] as Sprite2D).texture == loot._frame("chest_empty"), "and only then does it stand empty")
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
	_check(loot.lying.is_empty(), "nothing lies on the floor")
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
	await _frames((swings - 1) * SWING_TICKS + 16)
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
		_check(not loot.holds_piece(0, piece), "(no %s yet)" % piece)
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
		_check(loot.holds_piece(0, piece) and loot.pieces_of(0).size() == pieces and g.tools.bag_of(0).count(piece) == 1, "and its piece of the Warhorn, in the inventory (version 97): %s" % piece)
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
	_check(loot.pieces_of(0).size() == pieces and g.tools.bag_of(0).count("horn_bell") == 1 and purse.memory - memory == int(Loot.ELITE_MEMORY) and is_equal_approx(said, loot.said_until), "an elite that falls again gives no second piece")
	again.summoned = true
	memory = purse.memory
	var coins: int = purse.coins
	loot.foe_died(again)
	_check(purse.memory == memory and purse.coins == coins, "one that was called into the fight leaves nothing")
	again.queue_free()
	# The elite shaman carries no piece.
	var shaman = Make.make("shaman", true)
	g.world.add_child(shaman)
	coins = purse.coins
	loot.foe_died(shaman)
	_check(loot.pieces_of(0).size() == pieces and purse.coins > coins, "the elite shaman leaves loot but no piece")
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
		_check(loot.pieces_of(0).is_empty() and purse.coins > coins, "an elite %s that is not the world's leaves loot and no piece" % kind)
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
		_check(loot.pieces_of(0).is_empty(), "with the horn mended, the Quarry's brute drops no body")
		g.crown.horn = false
		loot.foe_died(marked)
		_check(loot.holds_piece(0, "horn_body"), "once it has cracked (he fell), the body drops again for a rematch")
		# A boss thing is never lost: with the inventory full, it lies past the last slot (version 97).
		var bag = g.tools.bag_of(0)
		bag.take("horn_body", 1)
		var filler := 0
		while bag.slots.size() < bag.cap():
			bag.slots.append(["passive_blank", 1])
			filler += 1
		loot.foe_died(marked)
		_check(loot.holds_piece(0, "horn_body") and bag.slots.size() == bag.cap() + 1, "with a full inventory the body still comes: past the last slot, as a backpack's things do")
		for m in filler:
			bag.take("passive_blank", 1)
		marked.queue_free()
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
		else:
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
	var lying_mine: int = loot.lying.filter(func(l): return int(l["i"]) == 0).size()
	var walked := 0
	for id_ in had:
		walked += bag.count(id_) - int(had[id_])
	_check(lying_mine + walked == things and lying_mine > 0, "and the rest falls on the floor for you, picked up as you walk over it (%d lying, %d picked up, of %d)" % [lying_mine, walked, things])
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
	_check(bool(loot.chests[s]["gone"]) and bag.count("chest") == 1 and loot.lying.filter(func(l): return str(l["item"]) == "tin_ore" and int(l["i"]) == 0).size() == ore and loot.stores_data().is_empty(),
		"storage taken up spills its things for the one who took it up, and goes back in their inventory")
	# What a save might hold that makes no sense is passed over.
	var n_chests: int = loot.chests.size()
	loot.set_mined(["x", 99999, null, -1])
	_check(loot.mined.size() == 1, "chest numbers this land does not have are passed over")
	loot.set_stores([5, {"x": "a"}, {"x": spot.x, "y": spot.y, "slots": [["crown", 1], ["tin_ore", 500], 7, ["coins", "lots"]]}])
	_check(loot.chests.size() == n_chests + 1 and str(loot.left_in(loot.chests.size() - 1, 0)) == str([["tin_ore", Bag.stack_of("tin_ore")]]), "and storage is read as far as it makes sense (%s)" % str(loot.left_in(loot.chests.size() - 1, 0)))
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
	_check(not loot.has_left(shut, 0) and str(loot.left_in(k, 0)) == str([["tin_ore", 2]]), "and what a save says is left in chests is read as far as it makes sense (%s)" % str(loot.left_in(k, 0)))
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
	_check(loot.blank_cap() == 16, "the passive blanks a world gives: 12 solo and 4 more for a second player (%d)" % loot.blank_cap())
	var k := _kind(g, "first")
	var c: Dictionary = loot.chests[k]["plan"]
	c["blank"] = true
	_check(loot.open(k, 1), "(player two opens a chest with a passive blank in it)")
	_check(str(loot.left_in(k, 1)).contains("passive_blank") and not str(loot.left_in(k, 0)).contains("passive_blank"), "ONE stone, in the share of whoever opened it (Claude's: it is meant to be handed round)")
	loot.take_all(k, 0)
	loot.take_all(k, 1)
	_check(g.tools.bag_of(1).count("passive_blank") == 1 and g.tools.bag_of(0).count("passive_blank") == 0, "(taken: it is theirs)")
	_check(loot.blanks_found == 1 and loot.said.contains("passive blank stone"), "the world counts it, and the screen says so (\"%s\")" % loot.said)
	_check(g._world_now().get("blanks") == 1, "(the world save keeps the count)")
	# Past the cap a chest's blank is simply not there.
	loot.blanks_found = loot.blank_cap()
	var k2 := _kind(g, "plain") if _kind(g, "plain") >= 0 else _kind(g, "site")
	loot.chests[k2]["plan"]["blank"] = true
	loot.open(k2, 0)
	loot.take_all(k2, 0)
	_check(g.tools.bag_of(0).count("passive_blank") == 0 and loot.blanks_found == loot.blank_cap(), "once the world has given its share, no more")
	loot.blanks_found = 1
	# What a stone can become.
	g.owned[1] = null                       # (since version 103 a pick-screen character owns its tin weapons' parts only)
	_check(loot.infusions(1, "passive_blank").is_empty(), "somebody who can fit every rune already (a test character) has nothing to infuse")
	g.owned[1] = ["iron_broadsword", "wrapped_grip", "plain_pommel", "whirlwind", "leap", "ghostwield", "weak_point"]
	_check(g.builds[1].weapon() == "sword" and loot.infusions(1, "passive_blank") == ["shockwave", "shards"], "a passive stone: the sword's passives they cannot fit yet (%s)" % str(loot.infusions(1, "passive_blank")))
	_check(loot.infusions(1, "active_blank").is_empty(), "(they have all three of its actives)")
	_check(loot.infuse(1, "passive_blank", "leap") != "" and loot.infuse(1, "passive_blank", "pierce") != "", "it cannot become an active rune, or another weapon's")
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
	_check(rows.size() == 4 and str(rows[0]["rune"]) == "shockwave" and str(rows[2]["do"]) == "break" and str(rows[3]["do"]) == "give", "a row for each rune it could become, one to break it down, one to hand it over (%s)" % str(rows.map(func(r): return r["text"])))
	hall.blank_row = 1
	hall.confirm()
	_check((g.owned[1] as Array).has("shards") and g.tools.bag_of(1).count("passive_blank") == 0, "infused: Shards is theirs to fit, and the stone is gone")
	_check(hall.view == "hall" and not (hall.BLANK_ROW in hall.rows()), "with no stone left, back to the forge's rows, and the row is gone")
	hall.close()
	# Breaking one down.
	g.tools.bag_of(0).add("passive_blank", 1)
	g.tools.bag_of(0).add("active_blank", 1)
	var m0: int = loot.purses[0].memory
	_check(loot.break_down(0, "passive_blank") == Loot.BLANK_MEMORY and loot.purses[0].memory == m0 + Loot.BLANK_MEMORY, "a stone broken down: %d Memory to give" % Loot.BLANK_MEMORY)
	_check(loot.break_down(0, "passive_blank") == 0, "(one stone, once)")
	# Handing one over.
	_check(loot.hand_over(0, 1, "active_blank") == "" and g.tools.bag_of(0).count("active_blank") == 0 and g.tools.bag_of(1).count("active_blank") == 1, "a stone handed to a teammate is in their inventory")
	_check(loot.hand_over(0, 1, "active_blank") != "" and loot.hand_over(1, 1, "active_blank") != "", "(nothing to hand, or nobody to hand it to)")
	_check(loot.infusions(1, "active_blank").is_empty(), "(an active stone, for somebody with every active rune of their weapon: nothing to infuse)")
	hall.open(1)
	hall.row = hall.rows().find(hall.BLANK_ROW)
	hall.confirm()
	rows = hall.blank_rows()
	_check(rows.size() == 2 and str(rows[0]["do"]) == "break", "then only breaking down or handing over (%s)" % str(rows.map(func(r): return r["text"])))
	hall.blank_row = 1
	hall.confirm()
	_check(g.tools.bag_of(0).count("active_blank") == 1 and g.tools.bag_of(1).count("active_blank") == 0, "handed back from the forge's screen")
	hall.close()
	_check(g.forge_words(0) == "Go down to the forge: a blank stone to infuse" or g.levels.share(0) >= 1.0 or g.levels.points(0) > 0, "the cave mouth says there is a stone to infuse (\"%s\")" % g.forge_words(0))
	# The world save.
	var w: Dictionary = g._world_now()
	await _leave(g)
	var g2 = _game(424242, 2, false, [], w)
	await _frames(5)
	_check(g2.loot.blanks_found == 1, "a world played again remembers how many stones it has given")
	await _leave(g2)


# --- Pictures --------------------------------------------------------------------------------

## Version 105: weapon parts found in chests and on elites (the Weapon Parts doc), each with a damage roll.
func _found() -> void:
	# The dice: plain chests never hold a purple part, the common ones come most often, a named place's often its own.
	var got := {}
	for n in 1000:
		var id := LootPlan.pick_part((float(n) + 0.5) / 1000.0, false)
		got[SwingBuild.rarity(id)] = int(got.get(SwingBuild.rarity(id), 0)) + 1
	_check(not got.has("purple") and not got.has("") and int(got.get("common", 0)) > int(got.get("found", 0)), "a plain chest's part: common ones most often, never a purple one (%s)" % [got])
	got = {}
	for n in 1000:
		var id := LootPlan.pick_part((float(n) + 0.5) / 1000.0, true)
		got[SwingBuild.rarity(id)] = int(got.get(SwingBuild.rarity(id), 0)) + 1
	_check(int(got.get("purple", 0)) > 0 and int(got.get("purple", 0)) < int(got.get("found", 0)), "a named place's or a hidden room's: purple ones too, rarest of all (%s)" % [got])
	_check(LootPlan.found_part("site", "quarry", 0.0, 0.0) == "ochre_sabre" and LootPlan.found_part("site", "quarry", 0.99, 0.0) == "quarry_sledge" and LootPlan.found_part("site", "den", 0.0, 0.0) == "cliffbone_grip",
		"the Old Quarry's chest often holds the Ochre Sabre or the Quarry Sledge, the Den's the Cliffbone Grip")
	var parts := 0
	var firsts := 0
	var odd: Array = []
	for n in 4:
		var m := WorldGen.make(424242 if n == 0 else 1000 + n * 7919)
		for c in LootPlan.make(m, FoePlan.make(m)):
			var part := str(c.get("part", ""))
			if part != "":
				parts += 1
				if not (part in SwingBuild.FOUND_PARTS) or (SwingBuild.rarity(part) == "purple" and not (str(c["kind"]) in ["site", "hidden"])):
					odd.append(part)
				if str(c["kind"]) == "first":
					firsts += 1
	_check(parts >= 4 and odd.is_empty() and firsts == 0, "four lands' chests hold %d found parts, never in the first chest, purple ones only where they may be (%s)" % [parts, odd])
	# A chest with a part: opened, the part is the player's at the forge, with a roll of their own.
	var g = _game(424242, 1)
	await _frames(5)
	var loot = g.loot
	var k := _kind(g, "guarded")
	loot.chests[k]["plan"]["part"] = "houndhide_grip"
	_check(g.owned[0] is Array and not ("houndhide_grip" in g.owned[0]), "(a new character does not have the Houndhide Grip)")
	_check(loot.open(k, 0), "(the chest opens)")
	await _wait(func(): return str(loot.said).begins_with("Found the"), 200)
	var roll := float(g.builds[0].rolls.get("houndhide_grip", 99.0))
	_check("houndhide_grip" in g.owned[0] and absf(roll) <= SwingBuild.ROLL + 0.0001, "opened, the Houndhide Grip is theirs at the forge, its damage rolled %+.2f (at most a tenth either way)" % roll)
	_check(str(loot.said) == "Found the Houndhide Grip (%s)" % SwingBuild.roll_words(roll), "and the screen says so: %s" % loot.said)
	_check(is_equal_approx(loot.find_part(0, "houndhide_grip", -0.1), maxf(roll, -0.1)) and is_equal_approx(float(g.builds[0].rolls["houndhide_grip"]), roll), "found again with a worse roll, the better one is kept")
	_check(is_equal_approx(loot.find_part(0, "houndhide_grip", 0.1), 0.1) and int((g.owned[0] as Array).count("houndhide_grip")) == 1, "a better one takes its place (and it is owned once)")
	# The roll is in the damage.
	var b = g.builds[0]
	var data: Array = b.get_data()
	b.set_data(["iron_broadsword", "houndhide_grip", "plain_pommel", ["", "", "", ""]])
	var with_roll := float(b.compute()["damage"])
	b.rolls = {}
	var plain := float(b.compute()["damage"])
	_check(is_equal_approx(with_roll, plain * 1.1), "a grip rolled +10%% makes the weapon hit 10%% harder (%.2f, %.2f)" % [with_roll, plain])
	b.rolls = {"houndhide_grip": 0.1, "brutes_slab": -0.05}
	b.set_data(data)
	# Saved with the character, and back when played again.
	var me: Dictionary = g._character_now(0)
	_check(me.get("rolls") is Dictionary and is_equal_approx(float(me["rolls"].get("houndhide_grip", 0.0)), 0.1) and "houndhide_grip" in me.get("owned", []), "the character's save keeps the part and its roll (%s)" % str(me.get("rolls")))
	await _leave(g)
	me["rolls"]["brutes_slab"] = 0.5   # (a roll past a tenth, from a changed file, is cut back)
	g = _game(424242, 1, false, [me])
	await _frames(5)
	_check(is_equal_approx(float(g.builds[0].rolls.get("houndhide_grip", 0.0)), 0.1) and is_equal_approx(float(g.builds[0].rolls.get("brutes_slab", 0.0)), SwingBuild.ROLL), "played again, the rolls are back (%s)" % str(g.builds[0].rolls))
	await _leave(g)
	# An elite leaves one of its own kind's parts.
	var chance := float(Loot.ELITE_PART)
	var own := float(Loot.ELITE_OWN)
	Loot.ELITE_PART = 1.0
	Loot.ELITE_OWN = 1.0
	g = _game(424242, 1, true)
	await _frames(5)
	g.players[0].unhurt = true
	var before: Array = (g.owned[0] as Array).duplicate()
	var pair: Array = await _wake(g, "hound")
	if pair.size() == 2 and pair[0] != null:
		pair[0].take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
	var new_parts: Array = (g.owned[0] as Array).filter(func(id): return not (id in before))
	_check(new_parts.size() == 1 and str(new_parts[0]) in Loot.ELITE_PARTS["hound"] and g.builds[0].rolls.has(str(new_parts[0])), "an elite hound leaves one of the hounds' parts: %s" % [new_parts])
	Loot.ELITE_PART = chance
	Loot.ELITE_OWN = own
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
	_check(finds != null and finds.spots.size() == 3, "the land has the keepers' three finds (%s)" % (str(finds.spots.size()) if finds != null else "none"))
	if finds == null or finds.spots.size() < 3:
		await _leave(g)
		return
	var k := -1
	for i in finds.spots.size():
		if str(finds.spots[i]["id"]) == "split":
			k = i
	var p = g.players[0]
	_check(k >= 0 and not ("split" in g.owned[0]) and finds.spots[k]["node"].visible, "the Split thread lies in the Old Quarry for a new character")
	p.global_position = (finds.spots[k]["foot"] as Vector2) * 2.0 + Vector2(0, 22)
	p.input.stick_aim = Vector2.UP
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	_check(p.interact_ready and g.ui.prompts.any(func(pr): return str(pr["text"]) == "Take the Split thread"), "standing at it, it can be taken (%s)" % str(g.ui.prompts))
	await _press(p, "interact_pressed")
	await _frames(2)
	_check("split" in g.owned[0] and not finds.spots[k]["node"].visible, "the interact button takes it: theirs at the forge, gone from the ground")
	var me: Dictionary = g._character_now(0)
	_check("split" in me.get("owned", []), "their save keeps it")
	await _leave(g)
	g = _game(424242, 1, false, [me])
	await _frames(5)
	var gone := true
	for spot in g.finds.spots:
		if str(spot["id"]) == "split":
			gone = not spot["node"].visible
	_check(gone and "split" in g.owned[0], "played again, it is still theirs and does not lie there for them")
	await _leave(g)
