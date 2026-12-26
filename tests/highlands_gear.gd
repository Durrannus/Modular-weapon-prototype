extends SceneTree
## The inventory, the Accessory Satchel, the accessories, the smoke over the Roost (version 47). Prints PASS / FAIL.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_gear.gd
##
## With shots=/some/folder/ (needs a window, so leave out --headless) it saves 640x360 frames instead: the
## inventory's screen for one and two players, an accessory found, the compass, the smoke, Pip's portrait and his
## shop. "seed=123456" picks the world.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Gear := preload("res://scripts/highlands/gear.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const PackScreen := preload("res://scripts/ui/pack_screen.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Shop := preload("res://scripts/ui/shop.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const Make := preload("res://scripts/foes/make.gd")
const Save := preload("res://scripts/save.gd")
const Sim := preload("res://scripts/sim.gd")
const PlayerScript := preload("res://scripts/player.gd")     # (since version 56 the Highlands soften every blow by HURT_SHARE)
const Art := preload("res://scripts/art.gd")
const Lab := preload("res://scripts/lab.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Forge := preload("res://scripts/ui/swing_forge.gd")
const TILE := 32.0
const SWING_TICKS := 29
const ROOT := "user://test_gear_saves"
const SEEDS := [424242, 515151, 123456, 777777, 31337, 202611]

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 424242


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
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
	_shapes()
	_bag()
	_plans()
	await _satchel()
	await _effects()
	await _two_effects()
	await _found()
	await _compass()
	await _screen()
	await _hotbar_screen()
	await _equipment()
	await _two_screens()
	await _lab()
	await _smoke()
	await _pips_ware()
	await _saved()
	print("%s  the inventory and the accessories: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, players := 1, foes := false, characters: Array = [], world := {}, kinds: Array = []):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		if i < kinds.size():
			inputs.append(PlayerInput.make(str(kinds[i]), 0))
		else:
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
	if g.packs != null:
		g.packs.close_all()
	if g.hall != null and g.hall.is_open:
		g.hall.close()
	if g.folk != null and g.folk.shop.is_open:
		g.folk.shop.close()
	paused = false
	Bag.LAB_PACK = 0
	Gear.LAB_SATCHEL = 0
	Gear.LAB_GIVE = 0
	g.queue_free()
	await _frames(3)


func _press(p, field: String) -> void:
	await physics_frame
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


func _put(g, p, at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	g.rig.snap()


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)


func _button(button: int, device := 0) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)


func _fresh_folder(path: String) -> void:
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [path, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = path


## Does a line of news end short of the quests' corner (it is centred on the screen)?
func _fits(g, line: String) -> bool:
	return 320.0 + (g.loot._head_width(line) + 12.0) * 0.5 <= g.folk.track_at().x - 2.0


func _kind(g, kind: String, skip := 0) -> int:
	for k in g.loot.chests.size():
		if str(g.loot.chests[k]["plan"]["kind"]) == kind:
			if skip == 0:
				return k
			skip -= 1
	return -1


func _as_set(cells: Array) -> Dictionary:
	var out := {}
	for c in cells:
		out[c] = true
	return out


## Everything player i has of one accessory: in the inventory and worn.
func _has(g, i: int, id: String) -> int:
	var n: int = g.tools.bag_of(i).count(id)
	for w in g.gear.kits[i].worn:
		if w["id"] == id:
			n += 1
	return n


# --- The pictures are there, and agree with the rules ------------------------------------------

func _art() -> void:
	var book: Dictionary = Art.json("accessories/accessories.json")
	var items: Dictionary = book.get("items", {})
	_check(Accessories.ORDER.size() == 12 and Accessories.ITEMS.size() == 12 and items.size() == 12, "the twelve accessories, in the rules and in the art's book")
	for id in Accessories.ORDER:
		var icon := Art.texture("accessories/%s_icon.png" % id)
		var pack := Art.texture("accessories/%s_pack.png" % id)
		var box := Accessories.box(id)
		_check(icon != null and icon.get_size() == Vector2(24, 24), "%s has its 24 by 24 picture for the inventory" % id)
		_check(pack != null and pack.get_size() == Vector2(box) * 24.0, "%s has its picture for the satchel, the size of its box (%s cells)" % [id, str(box)])
		var theirs: Array = []
		for c in items.get(id, {}).get("cells", []):
			theirs.append([int(c[0]), int(c[1])])
		var ours: Array = Accessories.ITEMS[id]["cells"]
		_check(str(theirs) == str(ours), "%s takes the cells its picture was drawn for (%s)" % [id, str(theirs)])
		_check(str(items.get(id, {}).get("name", "")) == Accessories.name_of(id) and Accessories.text_of(id) != "", "%s is called what the art's book calls it, and says what it does" % id)
	for name in ["cell", "cell_filled", "cell_ok", "cell_blocked"]:
		var tex := Art.texture("accessories/%s.png" % name)
		_check(tex != null and tex.get_size() == Vector2(24, 24), "the satchel's %s is in the game" % name)
	for name in ["slot", "slot_hover", "slot_cursor", "pack_hide", "satchel_hide"]:
		_check(ItemArt.size(name) == Vector2(24, 24), "the inventory art's %s is found (24 by 24)" % name)
	for item in Bag.ORDER:
		_check(ItemArt.size("item_" + item) == Vector2(16, 16) and Bag.name_of(item) != "" and Bag.text_of(item) != "", "%s has its picture, its name and a line about it" % item)
	_check(ItemArt.find("item_wood")[0] == Art.texture("tools/tools.png"), "(what was on the older sheets is still taken from them)")
	_check(["item_stone", "drop_stone", "item_tin_ore", "drop_tin_ore", "item_copper_ore", "drop_copper_ore"].all(func(n): return ItemArt.find(n)[0] == Art.texture("tools/lumps.png")), "stone and ore are in the painted rock's own colours (version 142)")
	var smoke := Art.texture("smoke/smoke.png")
	var puff: Dictionary = Art.json("smoke/smoke.json").get("sprites", {}).get("smoke_puff", {})
	_check(smoke != null and int(puff.get("frames", 0)) == 4 and puff.get("frame") == [18.0, 14.0] or (smoke != null and int(puff.get("frames", 0)) == 4 and int(puff["frame"][0]) == 18 and int(puff["frame"][1]) == 14), "the smoke's four puffs are in the game")
	if smoke != null and puff.has("box"):
		_check(int(puff["box"][0]) + int(puff["box"][2]) <= smoke.get_width() and int(puff["box"][1]) + int(puff["box"][3]) <= smoke.get_height(), "(inside their sheet)")
	var fresh_smoke := Art.texture(Folk.NEW_SMOKE)
	var fresh_book: Dictionary = Art.json(Folk.NEW_SMOKE_BOOK)
	_check(fresh_smoke != null and fresh_smoke.get_size() == Vector2(62 * 7, 44 * 3) and fresh_book.get("cell") == [62.0, 44.0] and (fresh_book.get("ages_at_s", []) as Array).size() == 7,
		"the new look's smoke is in the game: 3 shapes by 7 ages of a puff, 62 by 44 (version 134)")
	var face := Art.texture(Folk.OLD_FACE)
	_check(face != null and face.get_size() == Vector2(48, 48) and face.get_size() == Art.texture("cave/smith_portrait.png").get_size(), "Pip's old portrait is in the game, the cave smith's size")
	# Version 132: the new look's portraits (Darren's pick for the smith's: "Smith portrait has to be 3").
	var fresh := Art.texture(Folk.FACE)
	_check(fresh != null and fresh.get_size() == Vector2(64, 64) and Art.texture(Folk.SMITH_FACE) != null and Art.texture(Folk.SMITH_FACE).get_size() == fresh.get_size(), "Pip's and the smith's new portraits are in the game, 64 pixels square")


# --- Shapes and turning ---------------------------------------------------------------------

func _shapes() -> void:
	_check(str(Accessories.cells("bandolier", 0)) == str([Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)]) and Accessories.box("bandolier") == Vector2i(1, 3), "the Bandolier is one wide and three tall")
	_check(_as_set(Accessories.cells("bandolier", 1)) == _as_set([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]) and Accessories.box("bandolier", 1) == Vector2i(3, 1), "turned a quarter it is three wide and one tall")
	_check(_as_set(Accessories.cells("field_rations", 0)) == _as_set([Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]), "Field Rations are an L")
	_check(_as_set(Accessories.cells("field_rations", 1)) == _as_set([Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1)]), "a quarter turn clockwise: the L's foot comes round to the top")
	_check(_as_set(Accessories.cells("field_rations", 2)) == _as_set([Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0)]), "half a turn")
	_check(_as_set(Accessories.cells("field_rations", 3)) == _as_set([Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]), "three quarters")
	for id in Accessories.ORDER:
		var n: int = (Accessories.ITEMS[id]["cells"] as Array).size()
		var ok := true
		for rot in 5:
			var cells := Accessories.cells(id, rot)
			var box := Accessories.box(id, rot)
			if cells.size() != n or _as_set(cells).size() != n:
				ok = false
			var touch_left := false
			var touch_top := false
			for c: Vector2i in cells:
				if c.x < 0 or c.y < 0 or c.x >= box.x or c.y >= box.y:
					ok = false
				touch_left = touch_left or c.x == 0
				touch_top = touch_top or c.y == 0
			if not touch_left or not touch_top:
				ok = false
		_check(ok and _as_set(Accessories.cells(id, 4)) == _as_set(Accessories.cells(id, 0)), "%s keeps its cells through every turn, inside its box and against its top left corner" % id)
		_check(Accessories.turns(id) == (n > 1), "%s %s" % [id, "can be turned" if n > 1 else "is one cell: it has no turn"])
	_check(Accessories.POOL.size() == 12 and Accessories.POOL.has("dowsing_rod") and Accessories.POOL.all(func(id): return Accessories.has(id)), "every accessory can be found")
	_check(not Accessories.has("stone") and not Accessories.has(3) and Accessories.name_of("mystery_thing") == "Mystery Thing", "(what is not an accessory is not taken for one)")


# --- The one inventory ------------------------------------------------------------------------

func _bag() -> void:
	var b := Bag.new()
	_check(Bag.SLOTS == 24 and Bag.COLS == 6 and Bag.STACK == 99 and b.cap() == 24, "the inventory: 24 slots in rows of six, 99 to a stack")
	_check(b.add("stone", 150) == 150 and b.slots.size() == 2, "materials lie in stacks")
	_check(b.add("thorn_charm", 1) == 1 and b.add("thorn_charm", 1) == 1 and b.slots.size() == 4 and b.count("thorn_charm") == 2, "an accessory has a slot to itself")
	_check(b.add("bandolier", 1) == 1 and b.slots.size() == 5, "whatever its shape: the three-cell Bandolier takes one slot")
	_check(Bag.stack_of("stone") == 99 and Bag.stack_of("bandolier") == 1, "(99 to a stack, one to a slot)")
	_check(b.room("stone") == (24 - 5) * 99 + 48 and b.room("lucky_copper") == 24 - 5, "room: an accessory needs an empty slot")
	_check(Bag.name_of("bandolier") == "Bandolier" and Bag.name_of("tin_bar") == "Tin bar" and Bag.text_of("bandolier").contains("runes"), "it knows what everything is called and does")
	_check(b.take("thorn_charm", 1) and b.slots.size() == 4 and str(b.slots[2]) == str(["thorn_charm", 1]) and str(b.slots[3]) == str(["bandolier", 1]), "a slot that empties closes up, and the rest keep their order")
	_check(not b.take("lucky_copper", 1) and b.slots.size() == 4, "(taking what is not there takes nothing)")
	# Backpacks.
	_check(Bag.PACKS.size() == 4 and str(Bag.PACKS[1]["name"]) == "Hide Pack", "the backpacks: none, the Hide Pack and two after it")
	var sizes: Array = []
	for k in Bag.PACKS.size():
		b.pack = k
		sizes.append(b.cap())
	_check(sizes == [24, 30, 36, 48], "a backpack adds rows of six: %s slots" % str(sizes))
	b.pack = 0
	Bag.LAB_PACK = 2
	_check(b.cap() == 36 and b.pack_now() == 2, "until they can be made the lab says which one everybody carries")
	b.pack = 3
	_check(b.cap() == 48, "(the character's own counts if it is larger)")
	b.pack = 0
	Bag.LAB_PACK = 0
	# Made smaller: nothing is lost.
	var big := Bag.new()
	big.pack = 1
	for n in 30:
		big.add("lucky_copper", 1)
	_check(big.slots.size() == 30 and big.room("stone") == 0, "(a Hide Pack, full: 30 accessories)")
	big.pack = 0
	_check(big.cap() == 24 and big.slots.size() == 30 and big.count("lucky_copper") == 30, "the backpack taken off: everything that was in it is still there")
	_check(big.add("stone", 5) == 0 and big.room("stone") == 0 and big.room("lucky_copper") == 0, "and nothing new goes in")
	_check(big.take("lucky_copper", 7) and big.slots.size() == 23 and big.add("stone", 5) == 5, "until room has been made")
	var full := Bag.new()
	full.add("stone", 24 * 99)
	full.put_back("iron_bracer")
	_check(full.slots.size() == 25 and full.count("iron_bracer") == 1, "something that must not be lost lies past the last slot of a full inventory")
	# What a save holds.
	var old: Array = []
	for n in 20:
		old.append(["stone" if n < 12 else "tin_ore", 99.0])
	var read := Bag.new()
	read.set_data(old)
	_check(read.slots.size() == 20 and read.count("stone") == 12 * 99 and read.count("tin_ore") == 8 * 99 and read.room("wood") == 4 * 99, "a full materials bag from before version 47 is read as it is: its 20 stacks, and four slots free")
	var copy := Bag.new()
	copy.set_data(b.data())
	_check(str(copy.data()) == str(b.data()), "the inventory is saved and read back as it was")
	read.set_data([["stone", 500], ["bandolier", 5], ["wood", -2], "x", ["wood"], [3, 3], ["wood", "many"], null, ["tin_bar", 7]])
	_check(str(read.data()) == str([["stone", 99], ["bandolier", 1], ["tin_bar", 7]]), "a save that makes no sense is read as far as it does (%s)" % str(read.data()))
	read.set_data("nothing")
	_check(read.slots.is_empty(), "(and one that is no list at all is an empty inventory)")
	var many: Array = []
	for n in 200:
		many.append(["stone", 99])
	read.set_data(many)
	_check(read.slots.size() == Bag.MOST, "(a save holds 96 slots at the very most)")


# --- Which chests hold an accessory, on any land ------------------------------------------------

func _plans() -> void:
	var holds := {"plain": 0, "rich": 0}
	var of := {"plain": 0, "rich": 0}
	for seed_value in SEEDS:
		var map: LandMap = WorldGen.make(seed_value)
		var groups := FoePlan.make(map)
		var chests := LootPlan.make(map, groups)
		var again := LootPlan.make(map, FoePlan.make(map))
		_check(str(chests) == str(again), "world %d: the same land's chests hold the same things twice" % seed_value)
		var was := float(LootPlan.GIFT)
		var rich_was := float(LootPlan.RICH_GIFT)
		LootPlan.GIFT = 0.0
		LootPlan.RICH_GIFT = 0.0
		var bare := LootPlan.make(map, groups)
		LootPlan.GIFT = was
		LootPlan.RICH_GIFT = rich_was
		var same := bare.size() == chests.size()
		for k in mini(bare.size(), chests.size()):
			var a: Dictionary = (chests[k] as Dictionary).duplicate()
			var b: Dictionary = (bare[k] as Dictionary).duplicate()
			a.erase("gift")
			b.erase("gift")
			if str(a) != str(b):
				same = false
		_check(same, "world %d: an accessory is on top of what a chest held before: its coins, bars, Memory and place are as they were" % seed_value)
		for c in chests:
			var gift := str(c.get("gift", ""))
			_check(gift == "" or Accessories.POOL.has(gift), "(a chest's accessory is one that can be found)")
			match str(c["kind"]):
				"first":
					_check(gift != "", "world %d: the first chest, by the cave, always holds an accessory (%s)" % [seed_value, gift])
				"hidden":
					_check(gift != "", "world %d: a hidden room's chest always holds an accessory (version 72; %s)" % [seed_value, gift])
				"site":
					of["rich"] += 1
					holds["rich"] += 1 if gift != "" else 0
				_:
					of["plain"] += 1
					holds["plain"] += 1 if gift != "" else 0
	var plain := float(holds["plain"]) / maxf(float(of["plain"]), 1.0)
	var rich := float(holds["rich"]) / maxf(float(of["rich"]), 1.0)
	print("      (%d of %d ordinary chests hold an accessory, %d of %d named places' ones)" % [holds["plain"], of["plain"], holds["rich"], of["rich"]])
	_check(absf(plain - float(LootPlan.GIFT)) < 0.07, "about %d%% of ordinary chests hold one (%d%%)" % [roundi(float(LootPlan.GIFT) * 100.0), roundi(plain * 100.0)])
	_check(absf(rich - float(LootPlan.RICH_GIFT)) < 0.17, "about %d%% of named places' chests (%d%%; only seven a land since version 72, so the share wanders more)" % [roundi(float(LootPlan.RICH_GIFT) * 100.0), roundi(rich * 100.0)])


# --- The satchel ------------------------------------------------------------------------------

func _satchel() -> void:
	var g = _game(424242)
	await _frames(5)
	var gear = g.gear
	var bag: Bag = g.tools.bag_of(0)
	var p = g.players[0]
	_check(gear != null and g.packs != null and gear.kits.size() == 1 and p.gear == gear, "the Highlands has the satchel and the inventory's screen")
	_check(gear.size_of(0) == Vector2i(3, 3) and gear.satchel_now(0) == 0, "the first satchel is three by three")
	_check(not gear.wear(0, "tinkers_thimble", 0, 0, 0), "what you have not got cannot be worn")
	for id in ["tinkers_thimble", "tinkers_thimble", "bandolier", "field_rations", "iron_bracer"]:
		bag.add(id, 1)
	bag.add("stone", 40)
	_check(not gear.has(0, "tinkers_thimble") and gear.dodge_speed(p) == 1.0, "in the inventory an accessory does nothing")
	_check(gear.wear(0, "tinkers_thimble", 0, 0, 0) and bag.count("tinkers_thimble") == 1 and gear.has(0, "tinkers_thimble"), "worn: it leaves the inventory for the satchel")
	_check(is_equal_approx(gear.dodge_speed(p), float(Accessories.THIMBLE_DODGE)), "and works from that moment")
	_check(not gear.wear(0, "iron_bracer", 0, 0, 0) and bag.count("iron_bracer") == 1, "a taken cell takes nothing more")
	_check(not gear.wear(0, "stone", 1, 1, 0) and bag.count("stone") == 40, "only accessories go in the satchel")
	_check(gear.wear(0, "bandolier", 1, 0, 0) and gear.taken(0).size() == 4, "the Bandolier down the middle column takes three cells")
	_check(not gear.fits(0, "bandolier", 2, 1, 0) and not gear.fits(0, "bandolier", -1, 0, 0) and not gear.fits(0, "bandolier", 0, 3, 1), "nothing hangs over the edge")
	_check(not gear.fits(0, "field_rations", 0, 1, 0) and gear.first_fit(0, "field_rations").is_empty(), "the L of the Field Rations has nowhere to go now, whichever way it is turned")
	_check(gear.piece_at(0, Vector2i(1, 2)) == 1 and gear.piece_at(0, Vector2i(2, 2)) == -1, "(it knows which piece lies on a cell)")
	_check(gear.shift(0, 1, 0, 2, 1) and _as_set(gear.taken(0).keys()) == _as_set([Vector2i(0, 0), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)]), "the Bandolier turned and laid along the bottom row")
	_check(not gear.shift(0, 1, 0, 0, 1) and int(gear.kits[0].worn[1]["y"]) == 2, "(a move that does not fit leaves the piece where it was)")
	var fit: Array = gear.first_fit(0, "field_rations")
	_check(fit.size() == 3 and gear.fits(0, "field_rations", fit[0], fit[1], fit[2]), "and now the Field Rations fit (%s)" % str(fit))
	var hp_was: float = p.max_hp
	_check(gear.wear(0, "field_rations", fit[0], fit[1], fit[2]) and is_equal_approx(p.max_hp, hp_was * float(Accessories.RATIONS_HEALTH)), "worn, they are more health at once (%d)" % int(p.max_hp))
	_check(gear.wear(0, "tinkers_thimble", 2, 0, 0) or gear.wear(0, "tinkers_thimble", 2, 1, 0) or gear.wear(0, "tinkers_thimble", 1, 0, 0), "(a second Thimble can be worn)")
	_check(is_equal_approx(gear.dodge_speed(p), float(Accessories.THIMBLE_DODGE)), "two of the same do no more than one")
	# Taking off.
	var k: int = gear.piece_at(0, Vector2i(0, 0))
	_check(gear.stow(0, k) and bag.count("tinkers_thimble") == 1, "taken off: back into the inventory")
	_check(gear.has(0, "tinkers_thimble"), "(the other Thimble is still worn)")
	var rations := -1
	for n in gear.kits[0].worn.size():
		if gear.kits[0].worn[n]["id"] == "field_rations":
			rations = n
	p.hp = p.max_hp * 0.5
	_check(gear.stow(0, rations) and is_equal_approx(p.max_hp, hp_was) and is_equal_approx(p.hp, hp_was * 0.5), "the Field Rations off: the health they gave goes, and you keep the same share")
	var held: int = bag.slots.size()
	bag.add("wood", bag.room("wood"))
	_check(bag.room("iron_bracer") == 0 and not gear.stow(0, 0) and gear.kits[0].worn.size() == 2, "with a full inventory a piece stays in the satchel")
	bag.take("wood", bag.count("wood"))
	_check(bag.slots.size() == held, "(room again)")
	# Deep Pockets.
	g.levels.level = 5
	g.levels.perks[0] = ["deep_pockets"]
	_check(gear.size_of(0) == Vector2i(3, 4), "the Delver's Deep Pockets: one more row")
	_check(gear.wear(0, "iron_bracer", 1, 3, 0), "(something on the new row)")
	g.levels.perks[0] = []
	await _frames(2)
	_check(gear.size_of(0) == Vector2i(3, 3) and not gear.has(0, "iron_bracer") and bag.count("iron_bracer") == 1, "the perk forgotten: what was on that row is back in the inventory, not lost")
	# The lab's satchels.
	var sizes: Array = []
	for n in Gear.SATCHELS.size():
		Gear.LAB_SATCHEL = n
		sizes.append(gear.size_of(0))
	_check(sizes == [Vector2i(3, 3), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 5)], "the satchels: %s" % str(sizes))
	_check(gear.wear(0, "iron_bracer", 4, 4, 0), "(the Large Satchel: something in its far corner)")
	bag.add("stone", bag.room("stone"))
	bag.add("wood", bag.room("wood"))
	Gear.LAB_SATCHEL = 0
	await _frames(2)
	_check(not gear.has(0, "iron_bracer") and bag.count("iron_bracer") == 1 and bag.slots.size() == bag.cap() + 1, "the satchel made smaller with a full inventory: the piece lies past the last slot, not lost")
	await _leave(g)


# --- What each accessory does -----------------------------------------------------------------

## Wears it at the first place it fits (it is put in the inventory first).
func _wear(g, i: int, id: String) -> bool:
	g.tools.bag_of(i).add(id, 1)
	var fit: Array = g.gear.first_fit(i, id)
	return not fit.is_empty() and g.gear.wear(i, id, fit[0], fit[1], fit[2])


func _strip(g, i: int) -> void:
	while not g.gear.kits[i].worn.is_empty():
		g.gear.stow(i, 0)
	var bag: Bag = g.tools.bag_of(i)
	for id in Accessories.ORDER:
		bag.take(id, bag.count(id))


func _clear(m: LandMap, at: Vector2) -> bool:
	for t in m.things:
		if Painter.things.get(str(t["n"]), {}).has("solid") and (Vector2(float(t["x"]), float(t["y"])) * 2.0).distance_to(at) < 56.0:
			return false
	return true


## A tile of this kind with open ground beside it to stand on, away from the base: [the tile, the way to face it].
func _face(m: LandMap, kind: int, skip := 0) -> Array:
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
					var side := Vector2i(d.y, d.x)          # (the ground to either side of where you stand is open too, so nothing pushes you off it)
					if m.walkable(s.x, s.y) and m.walkable(s.x + side.x, s.y + side.y) and m.walkable(s.x - side.x, s.y - side.y) and m.kind(s.x, s.y) != LandMap.WATER and _clear(m, (Vector2(s) + Vector2(0.5, 0.5)) * TILE):
						if skip > 0:
							skip -= 1
							continue
						return [t, Vector2(-d)]
	return []


## Mines the nearest tile of tin ore. How much ore it gave.
func _mine(g, p, skip := 0) -> int:
	var ore := _face(g.map, LandMap.TIN, skip)
	if ore.is_empty():
		return -1
	var before: int = g.tools.bag_of(0).count("tin_ore")
	p.global_position = (Vector2(ore[0]) + Vector2(0.5, 0.5) - ore[1]) * TILE
	p.input.stick_aim = ore[1]
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()
	# (Stood there again once anything still moving them has stopped: what was tried before can leave them sliding.)
	p.velocity = Vector2.ZERO
	p.global_position = (Vector2(ore[0]) + Vector2(0.5, 0.5) - ore[1]) * TILE
	await _frames(2)
	g.tools.hold_tool(0, "pickaxe")
	p.input.attack_held = true
	await _wait(func(): return g.map.kind(ore[0].x, ore[0].y) != LandMap.TIN, SWING_TICKS * 12)
	p.input.attack_held = false
	await _frames(SWING_TICKS + 2)
	return g.tools.bag_of(0).count("tin_ore") - before


func _effects() -> void:
	var g = _game(424242)
	await _frames(5)
	var gear = g.gear
	var p = g.players[0]
	var bag: Bag = g.tools.bag_of(0)
	var purse = g.loot.purses[0]
	# Tinker's Thimble.
	p.dodge_charges = 0
	p.dodge_refill = 0.0
	var enough := int(float(p.DODGE_REFILL) * 60.0) + 60
	var plain := await _wait(func(): return p.dodge_charges >= 1, enough)
	_check(_wear(g, 0, "tinkers_thimble"), "(the Thimble on)")
	p.dodge_charges = 0
	p.dodge_refill = 0.0
	var quick := await _wait(func(): return p.dodge_charges >= 1, enough)
	_check(plain > 0 and quick > 0 and absf(float(plain) / float(quick) - float(Accessories.THIMBLE_DODGE)) < 0.06, "Tinker's Thimble: the dodge is back in %d ticks, not %d" % [quick, plain])
	_strip(g, 0)
	# Bandolier.
	_check(gear.rune_speed(p) == 1.0, "(no Bandolier: runes come back as ever)")
	if p.ability_charge.size() > 0:
		p.ability_charge[0] = 0.0
		await _frames(30)
		var slow := float(p.ability_charge[0])
		_check(_wear(g, 0, "bandolier"), "(the Bandolier on)")
		p.ability_charge[0] = 0.0
		await _frames(30)
		var fast := float(p.ability_charge[0])
		_check(slow > 0.0 and absf(fast / slow - float(Accessories.BANDOLIER_RUNES)) < 0.02, "Bandolier: an active rune recharges %d%% as fast" % roundi(fast / maxf(slow, 0.0001) * 100.0))
	else:
		_check(_wear(g, 0, "bandolier") and is_equal_approx(gear.rune_speed(p), float(Accessories.BANDOLIER_RUNES)), "Bandolier: active runes come back faster")
	_strip(g, 0)
	# Field Rations (and the lab changing everybody's health under them).
	var base: float = p.MAX_HP
	_check(_wear(g, 0, "field_rations") and is_equal_approx(p.max_hp, base * float(Accessories.RATIONS_HEALTH)), "Field Rations: 15%% more health (%d)" % int(p.max_hp))
	p.MAX_HP = 200.0
	g.lab_changed()
	_check(is_equal_approx(p.max_hp, 200.0 * float(Accessories.RATIONS_HEALTH)), "(the lab changes everyone's health: the Rations are on top of the new number)")
	p.MAX_HP = base
	g.lab_changed()
	_strip(g, 0)
	_check(is_equal_approx(p.max_hp, base), "(and off again)")
	# Hearthstone Pebble.
	p.hp = 50.0
	await _frames(300)
	_check(is_equal_approx(p.hp, 50.0), "(without the Pebble nothing heals you)")
	_check(_wear(g, 0, "hearthstone_pebble"), "(the Pebble on)")
	gear.kits[0].calm = 0.0
	await _frames(int(float(Accessories.PEBBLE_WAIT) * 60.0) - 6)
	_check(is_equal_approx(p.hp, 50.0), "Hearthstone Pebble: nothing for the first four seconds")
	await _frames(66)
	_check(absf(p.hp - (50.0 + p.max_hp * float(Accessories.PEBBLE_HEAL))) < 0.3, "then about 2%% of your health a second (%.1f after one)" % p.hp)
	var was: float = p.hp
	p.take_damage(5.0)
	await _frames(60)
	_check(is_equal_approx(p.hp, was - 5.0 * PlayerScript.HURT_SHARE), "a hit puts it out again")
	p.invuln = 0.0
	gear.kits[0].calm = 10.0
	gear.dealt(p)
	_check(gear.kits[0].calm == 0.0, "and so does a hit of your own")
	p.hp = p.max_hp - 0.5
	gear.kits[0].calm = 10.0
	await _frames(120)
	_check(is_equal_approx(p.hp, p.max_hp), "(it never heals past full)")
	_strip(g, 0)
	# Ashen Locket.
	purse.memory = 100
	g.levels.fell(0, p.global_position)
	_check(purse.memory == 100 - roundi(100.0 * float(g.levels.FALL_MEMORY)), "(falling leaves half your Memory behind)")
	_check(_wear(g, 0, "ashen_locket"), "(the Locket on)")
	purse.memory = 100
	g.levels.fell(0, p.global_position + Vector2(40, 0))
	_check(purse.memory == 100 - roundi(100.0 * float(Accessories.LOCKET_SHARE)), "Ashen Locket: falling leaves a quarter behind (%d kept)" % purse.memory)
	_strip(g, 0)
	# Lucky Copper.
	_check(gear.coins(0, 10) == 10, "(no Lucky Copper: 10 coins are 10)")
	_check(_wear(g, 0, "lucky_copper") and gear.coins(0, 10) == 12 and gear.coins(0, 0) == 0, "Lucky Copper: 10 coins are 12")
	var k := _kind(g, "site")
	var c: Dictionary = g.loot.chests[k]["plan"]
	purse.coins = 0
	g.loot.open(k, 0)
	g.loot.take(k, 0, 0)     # (the chest's coins: version 60's chests hold what they give until it is taken)
	_check(purse.coins - (int(Loot.GIFT_COINS) if str(c.get("gift", "")) != "" and false else 0) == roundi(float(int(c["coins"])) * float(Accessories.LUCKY_COINS)), "a chest's coins come to a fifth more (%d for %d)" % [purse.coins, int(c["coins"])])
	_strip(g, 0)
	# Banner Pin (alone).
	p.hp = p.max_hp
	p.invuln = 0.0
	p.take_damage(20.0)
	_check(is_equal_approx(p.hp, p.max_hp - 20.0 * PlayerScript.HURT_SHARE), "(no Banner Pin: a hit of 20 is 20, softened as every blow in the Highlands)")
	_check(_wear(g, 0, "banner_pin"), "(the Pin on)")
	p.hp = p.max_hp
	p.invuln = 0.0
	p.take_damage(20.0)
	_check(is_equal_approx(p.hp, p.max_hp - 20.0 * PlayerScript.HURT_SHARE * (1.0 - float(Accessories.PIN_SOFTEN))), "Banner Pin: you take 5%% less (%.1f)" % (p.max_hp - p.hp))
	_strip(g, 0)
	# Iron Bracer.
	p.hp = p.max_hp
	p.invuln = 0.0
	p.take_damage(1.0, p.global_position + Vector2(50, 0))
	var thrown: float = p.hurt_vel.length()
	_check(_wear(g, 0, "iron_bracer"), "(the Bracer on)")
	p.invuln = 0.0
	p.hurt_vel = Vector2.ZERO
	p.take_damage(1.0, p.global_position + Vector2(50, 0))
	_check(thrown > 10.0 and absf(p.hurt_vel.length() / thrown - float(Accessories.BRACER_KNOCK)) < 0.01, "Iron Bracer: a hit throws you half as far")
	_strip(g, 0)
	# Thorn Charm.
	var near = Make.make("hound")
	g.world.add_child(near)
	near.global_position = p.global_position + Vector2(40, 0)
	var far = Make.make("hound")
	g.world.add_child(far)
	far.global_position = p.global_position + Vector2(float(Accessories.THORN_REACH) + 60.0, 0)
	await _frames(2)
	p.invuln = 0.0
	p.unhurt = false
	var near_hp: float = near.hp
	p.take_damage(1.0, near.global_position, near)
	_check(is_equal_approx(near.hp, near_hp), "(no Thorn Charm: an enemy that hits you takes nothing)")
	_check(_wear(g, 0, "thorn_charm"), "(the Charm on)")
	p.invuln = 0.0
	p.take_damage(1.0, near.global_position, near)
	_check(is_equal_approx(near.hp, near_hp - float(Accessories.THORN_DAMAGE)), "Thorn Charm: an enemy that hits you up close takes a small hit back (%.1f)" % (near_hp - near.hp))
	var far_hp: float = far.hp
	p.invuln = 0.0
	p.take_damage(1.0, far.global_position, far)
	_check(is_equal_approx(far.hp, far_hp), "one that hits you from farther off takes nothing")
	p.invuln = 0.0
	p.take_damage(1.0)
	p.invuln = 0.0
	p.take_damage(1.0, near.global_position)
	_check(is_equal_approx(near.hp, near_hp - float(Accessories.THORN_DAMAGE)), "(and a hit that is nobody's hurts nobody back)")
	near.queue_free()
	far.queue_free()
	_strip(g, 0)
	p.unhurt = true
	p.hp = p.max_hp
	# Prospector's Sieve.
	var gives := int(Tools.TILE_GIVES[LandMap.TIN][1])
	Sim.seed_with(3)
	_check(gear.extra_ore(0, "tin_ore") == 0, "(no Sieve: no more ore)")
	_check(_wear(g, 0, "prospectors_sieve"), "(the Sieve on)")
	var more := 0
	for n in 400:
		more += gear.extra_ore(0, "copper_ore")
	_check(absi(more - 100) < 30, "Prospector's Sieve: about one ore in four gives one more (%d of 400)" % more)
	_check(gear.extra_ore(0, "stone") == 0 and gear.extra_ore(0, "wood") == 0, "(only ore)")
	var chance_was := float(Accessories.SIEVE_CHANCE)
	Accessories.SIEVE_CHANCE = 1.0
	var got := await _mine(g, p)
	_check(got == gives + 1, "mined with the Sieve when the dice say so: one more ore (%d, not %d)" % [got, gives])
	Accessories.SIEVE_CHANCE = 0.0
	got = await _mine(g, p)
	_check(got == gives, "and when they do not: the usual (%d)" % got)
	Accessories.SIEVE_CHANCE = chance_was
	_strip(g, 0)
	# The Dowsing Rod can be worn (what it finds: tests/highlands_finds.gd).
	_check(_wear(g, 0, "dowsing_rod") and Accessories.text_of("dowsing_rod").contains("buried caches"), "the Dowsing Rod can be worn, and says what it finds")
	await _leave(g)


func _two_effects() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var gear = g.gear
	var a = g.players[0]
	var b = g.players[1]
	_check(gear.kits.size() == 2 and b.gear == gear, "two players: each has a satchel of their own")
	_check(_wear(g, 1, "banner_pin") and not gear.has(0, "banner_pin"), "(the second player wears the Banner Pin)")
	_put(g, a, b.global_position + Vector2(float(Accessories.PIN_REACH) - 20.0, 0))
	a.hp = a.max_hp
	a.invuln = 0.0
	a.take_damage(20.0)
	_check(is_equal_approx(a.hp, a.max_hp - 19.0 * PlayerScript.HURT_SHARE), "Banner Pin: a teammate near the wearer takes 5% less too")
	_put(g, a, b.global_position + Vector2(float(Accessories.PIN_REACH) + 30.0, 0))
	a.hp = a.max_hp
	a.invuln = 0.0
	a.take_damage(20.0)
	_check(is_equal_approx(a.hp, a.max_hp - 20.0 * PlayerScript.HURT_SHARE), "one farther off does not")
	_check(_wear(g, 0, "banner_pin"), "(both wear one)")
	_put(g, a, b.global_position + Vector2(40, 0))
	a.hp = a.max_hp
	a.invuln = 0.0
	a.take_damage(20.0)
	_check(is_equal_approx(a.hp, a.max_hp - 19.0 * PlayerScript.HURT_SHARE), "two pins do no more than one")
	# What one wears is theirs alone.
	_check(_wear(g, 0, "tinkers_thimble") and gear.dodge_speed(a) > 1.0 and gear.dodge_speed(b) == 1.0, "what one player wears does nothing for the other")
	_check(_wear(g, 1, "field_rations") and b.max_hp > a.max_hp, "(nor does their health)")
	await _leave(g)


# --- Found in chests, and left by elites -----------------------------------------------------

func _found() -> void:
	var g = _game(424242)
	await _frames(5)
	var gear = g.gear
	var loot = g.loot
	var p = g.players[0]
	var bag: Bag = g.tools.bag_of(0)
	var purse = loot.purses[0]
	var k := _kind(g, "first")
	var gift := str(loot.chests[k]["plan"].get("gift", ""))
	_check(Accessories.POOL.has(gift), "(the first chest holds the %s)" % gift)
	loot.open(k, 0)
	_check(str(loot.left_in(k, 0)).contains(gift) and bag.count(gift) == 0, "opened: the accessory waits in the chest's inventory (version 60)")
	loot.take_all(k, 0)
	_check(bag.count(gift) == 1 and not gear.has(0, gift), "opened: the accessory is in your inventory, not in use")
	_check(loot.said == "Found: %s" % Accessories.name_of(gift) and _fits(g, loot.said), "and the screen says so (\"%s\")" % loot.said)
	_check(is_equal_approx(gear.kits[0].nudged, gear.clock), "(and for a few seconds which button opens the inventory)")
	_check(Gear.key_words(false) == "Tab" and Gear.key_words(true) == "Click the left stick", "(Tab, or a click of the left stick)")
	# One you have already: coins in its place.
	var coins: int = purse.coins
	loot.gift(gift, p.global_position)
	_check(bag.count(gift) == 1 and purse.coins == coins + int(Loot.GIFT_COINS), "the same one again: %d coins in its place" % int(Loot.GIFT_COINS))
	_check(loot.said == "%s again: %d coins instead" % [Accessories.name_of(gift), int(Loot.GIFT_COINS)] and _fits(g, loot.said), "and the screen says so (\"%s\")" % loot.said)
	var fit: Array = gear.first_fit(0, gift)
	gear.wear(0, gift, fit[0], fit[1], fit[2])
	coins = purse.coins
	loot.gift(gift, p.global_position)
	_check(bag.count(gift) == 0 and purse.coins == coins + int(Loot.GIFT_COINS), "(one you are wearing is one you have)")
	loot.gift("", p.global_position)
	loot.gift("stone", p.global_position)
	_check(purse.coins == coins + int(Loot.GIFT_COINS) and bag.count("stone") == 0, "(a chest with no accessory gives none)")
	for id in Accessories.POOL:
		_check(_fits(g, "Found: %s" % Accessories.name_of(id)) and _fits(g, "%s again: %d coins instead" % [Accessories.name_of(id), int(Loot.GIFT_COINS)]), "the lines for the %s end short of the quests" % Accessories.name_of(id))
	# Version 120: an accessory the squad lacks lies on the ground in its beam, ONE for the squad, until somebody picks
	# it up with the interact button. Nothing with a rarity is picked up by walking over it. With a full inventory it
	# stays where it is.
	var other := "iron_bracer" if gift != "iron_bracer" else "thorn_charm"
	var drops = loot.drops
	loot.gift(other, p.global_position + Vector2(60, 0))
	_check(bag.count(other) == 0 and drops.lying.size() == 1 and str(drops.lying[0]["item"]) == other and not bool(drops.lying[0]["walk"]),
		"one the squad lacks lies where it fell, not picked up for you")
	_check(loot.said == "%s lies where it fell" % Accessories.name_of(other) and _fits(g, loot.said), "and the screen says so (\"%s\")" % loot.said)
	bag.add("stone", bag.room("stone"))
	bag.add("wood", bag.room("wood"))
	p.global_position = (drops.lying[0]["at"] as Vector2) + Vector2(0, 6)
	await _frames(60)
	_check(drops.lying.size() == 1 and bag.count(other) == 0, "walked over, it stays on the ground")
	_check(not drops.take(drops.lying[0], 0) and drops.lying.size() == 1 and bag.count(other) == 0 and loot.said == "Your inventory is full", "with a full inventory the button leaves it there, and the screen says why (\"%s\")" % loot.said)
	bag.take("stone", 99)
	await _frames(8)
	_check(drops.lying.size() == 1, "(room alone does not pick it up either)")
	await _press(p, "interact_pressed")
	_check(bag.count(other) == 1 and drops.lying.is_empty() and not gear.has(0, other), "and the interact button picks it up once there is room: in the inventory, not in use")
	_check(loot.said == "Found: %s" % Accessories.name_of(other), "and the screen says so (\"%s\")" % loot.said)
	bag.take("stone", bag.count("stone"))
	bag.take("wood", bag.count("wood"))
	# Elites: the accessory lies where the elite fell.
	var was := float(Loot.ELITE_GIFT)
	var part_was := float(Loot.ELITE_PART)
	Loot.ELITE_GIFT = 1.0
	Loot.ELITE_PART = 0.0
	var enemy_part_was := float(Loot.ENEMY_PART)
	Loot.ENEMY_PART = 0.0
	Sim.seed_with(11)
	var elite = Make.make("shaman", true)
	g.world.add_child(elite)
	elite.global_position = p.global_position + Vector2(40, 0)
	coins = purse.coins
	loot.foe_died(elite)
	var left: Array = drops.lying.filter(func(l): return Accessories.has(str(l["item"])))
	_check((left.size() == 1 and _has(g, 0, str(left[0]["item"])) == 0 and drops.lying.size() == 1) or (left.is_empty() and loot.said.contains("again")), "an elite leaves an accessory when the dice say so, on the ground where it fell (\"%s\")" % loot.said)
	_check(bag.count("dowsing_rod") == 0 and not drops.has("dowsing_rod"), "(never the Dowsing Rod)")
	Loot.ELITE_GIFT = 0.0
	var lay: int = drops.lying.size()
	loot.foe_died(elite)
	_check(drops.lying.size() == lay, "and none when they do not")
	# With its piece of the Warhorn, the piece's line is the one that stays up.
	Loot.ELITE_GIFT = 1.0
	var hound = Make.make("hound", true)
	hound.set_meta("horn", true)          # (the Hound Den's: the world's elite hound)
	g.world.add_child(hound)
	hound.global_position = p.global_position + Vector2(40, 0)
	loot.foe_died(hound)
	_check(loot.said.contains("Warhorn") and drops.has(str(Loot.HORN["hound"])) and loot.pieces_of(0).is_empty(), "an elite's piece of the Warhorn keeps the screen's line (\"%s\")" % loot.said)
	Loot.ELITE_GIFT = was
	Loot.ELITE_PART = part_was
	Loot.ENEMY_PART = enemy_part_was
	elite.queue_free()
	hound.queue_free()
	await _leave(g)
	# Two players (version 120): ONE accessory in the chest, for whoever takes it.
	g = _game(424242, 2)
	await _frames(5)
	loot = g.loot
	g.tools.bag_of(1).add(gift, 1)
	coins = loot.purses[1].coins
	loot.open(_kind(g, "first"), 0)
	_check(str(loot.left_in(_kind(g, "first"), 0)).contains(gift) and loot.left_in(_kind(g, "first"), 0) == loot.left_in(_kind(g, "first"), 1), "two players: one of them lacks it, so the accessory is in the chest, the same chest for both")
	loot.take_all(_kind(g, "first"), 0)
	loot.take_all(_kind(g, "first"), 1)
	_check(g.tools.bag_of(0).count(gift) == 1 and g.tools.bag_of(1).count(gift) == 1 and not str(loot.left_in(_kind(g, "first"), 1)).contains(gift), "the one who takes it has it; there was one, not one each")
	_check(g.gear.kits[0].nudged > 0.0 and g.gear.kits[1].nudged < 0.0, "(the button is shown to the one who took it)")
	await _leave(g)


# --- The Wayfinder's Compass ------------------------------------------------------------------

func _compass() -> void:
	var g = _game(424242)
	await _frames(40)
	var gear = g.gear
	var p = g.players[0]
	var map: LandMap = g.map
	p.unhurt = true
	_check(gear.visited.is_empty(), "(nowhere has been explored yet: the clearing by the cave is not one of the land's places)")
	_check(gear.kits[0].points == Vector2.INF and gear.arrow_for(0).is_empty(), "without the compass nothing points anywhere")
	_check(_wear(g, 0, "wayfinders_compass"), "(the compass on)")
	await _frames(40)
	var to: Vector2 = gear.kits[0].points
	_check(to != Vector2.INF, "Wayfinder's Compass: it points somewhere")
	var best := -1
	var best_d := INF
	for k in map.pockets.size():
		var pk: Dictionary = map.pockets[k]
		if gear.visited.has(k) or bool(pk.get("sealed", false)):
			continue
		var d: float = (p.global_position as Vector2).distance_to((pk["at"] as Vector2) * TILE)
		if d < best_d:
			best_d = d
			best = k
	_check(best >= 0 and to.is_equal_approx((map.pockets[best]["at"] as Vector2) * TILE), "at the nearest open place nobody has walked into")
	_check(not bool(map.pockets[best].get("sealed", false)), "(never at a place sealed in the rock)")
	var arrow: Array = gear.arrow_for(0)
	if best_d > 500.0:
		_check(arrow.size() == 2 and Rect2(26, 46, 588, 238).grow(1.0).has_point(arrow[0]) and (arrow[1] as Vector2).dot((to - p.global_position).normalized()) > 0.9, "its arrow is at the edge of the screen, on that side")
	# Walk into it: it is explored, and the compass points on.
	_put(g, p, to)
	await _frames(40)
	_check(gear.visited.has(best), "walked into, the place is explored")
	_check(gear.kits[0].points != to, "and the compass points at the next one")
	_check(gear.arrow_for(0).is_empty() or (gear.arrow_for(0)[0] as Vector2) != Vector2.ZERO, "(the arrow goes while the place it points at is in sight)")
	var seen: int = gear.visited.size()
	var data: Dictionary = gear.world_data()
	_check(data.has("visited") and (data["visited"] as Array).size() == seen, "where the squad has been is the world's to save")
	gear.set_world_data({"visited": [best, "x", -4, 999999]})
	_check(gear.visited.size() == 1 and gear.visited.has(best), "(and is read back, as far as it makes sense)")
	p.is_down = true
	_check(gear.arrow_for(0).is_empty(), "(no arrow for somebody who is down)")
	p.is_down = false
	await _leave(g)


# --- The inventory's screen --------------------------------------------------------------------

func _in(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)


func _screen() -> void:
	var g = _game(424242, 1, false, [], {}, ["kbm"])
	await _frames(10)
	var gear = g.gear
	var packs = g.packs
	var bag: Bag = g.tools.bag_of(0)
	var p = g.players[0]
	bag.add("stone", 130)
	bag.add("tin_bar", 3)
	for id in ["tinkers_thimble", "bandolier", "field_rations", "iron_bracer"]:
		bag.add(id, 1)
	_check(not packs.any_open() and not paused, "(the inventory is shut)")
	await _key(KEY_TAB)
	_check(packs.is_open(0) and paused and packs.root.visible, "Tab opens the inventory, and the game stands still")
	var v = packs.views[0]
	_check(v.side == 0 and v.slot == 0 and v.held.is_empty(), "(the cursor is on the first slot)")
	_check(str(packs.under_cursor(0).get("id", "")) == "stone" and int(packs.under_cursor(0)["n"]) == 99, "which holds a stack of stone")
	await _frames(10)
	await _key(KEY_E)
	_check(v.held.is_empty() and v.note == "Only accessories go in the satchel.", "stone cannot be picked up for the satchel (\"%s\")" % v.note)
	await _key(KEY_D)
	await _key(KEY_D)
	_check(v.slot == 2 and str(packs.under_cursor(0)["id"]) == "tin_bar", "D moves the cursor along the row")
	await _key(KEY_S)
	_check(v.slot == 8, "S moves it down a row")
	await _key(KEY_W)
	await _key(KEY_W)
	_check(v.slot == 2, "(W back up, and no farther than the top)")
	await _key(KEY_D)
	_check(v.slot == 3 and str(packs.under_cursor(0)["id"]) == "tinkers_thimble" and not bool(packs.under_cursor(0)["worn"]), "the Thimble lies in a slot, not in use")
	# Pick up, put down.
	await _key(KEY_E)
	_check(str(v.held.get("id", "")) == "tinkers_thimble" and v.side == 1 and v.cell == Vector2i(0, 0), "E picks it up: it is shown over the first cell of the satchel it fits")
	_check(bag.count("tinkers_thimble") == 1 and not gear.has(0, "tinkers_thimble"), "(in hand it has not left the inventory yet)")
	await _key(KEY_D)
	await _key(KEY_S)
	_check(v.cell == Vector2i(1, 1), "the keys move it over the satchel")
	await _key(KEY_E)
	_check(v.held.is_empty() and gear.has(0, "tinkers_thimble") and bag.count("tinkers_thimble") == 0 and gear.piece_at(0, Vector2i(1, 1)) == 0, "E puts it down: it is worn")
	_check(v.note == "Tinker's Thimble is in use." and bool(packs.under_cursor(0)["worn"]), "and the screen says it is in use")
	# Back to the inventory side, and the quick way.
	await _key(KEY_A)
	await _key(KEY_A)
	_check(v.side == 0 and v.slot % Bag.COLS == Bag.COLS - 1, "A off the satchel's left edge goes back to the inventory")
	v.slot = 3
	_check(str(packs.under_cursor(0)["id"]) == "bandolier", "(the slot the Thimble left has closed up: the Bandolier is there now)")
	await _key(KEY_Q)
	_check(gear.has(0, "bandolier") and bag.count("bandolier") == 0 and v.note == "Bandolier is in use.", "Q wears it at the first place it fits")
	var band: Dictionary = gear.kits[0].worn[1]
	_check(int(band["x"]) == 0 and int(band["y"]) == 0 and int(band["rot"]) == 0, "(down the first column)")
	# Something in hand that does not fit; turning it.
	_check(str(packs.under_cursor(0)["id"]) == "field_rations", "(the Field Rations next)")
	await _key(KEY_E)
	_check(str(v.held.get("id", "")) == "field_rations" and v.side == 1, "(picked up)")
	v.cell = Vector2i(0, 1)
	v.held["rot"] = 0
	await _key(KEY_E)
	_check(not v.held.is_empty() and not gear.has(0, "field_rations") and v.note == "It does not fit there.", "put down on taken cells: it stays in hand (\"%s\")" % v.note)
	await _key(KEY_R)
	_check(int(v.held["rot"]) == 1, "R turns what is in hand a quarter")
	v.held["rot"] = 0
	var box := Accessories.box("field_rations", 0)
	for n in 6:
		await _key(KEY_D)
	_check(v.cell.x == 3 - box.x and v.side == 1, "(in hand a piece stops at the satchel's edge)")
	await _key(KEY_ESCAPE)
	_check(v.held.is_empty() and v.side == 0 and packs.is_open(0) and bag.count("field_rations") == 1, "Escape lets go of it: it is where it was, and the screen stays open")
	# Turning a worn piece where it lies; picking a worn piece up and moving it.
	bag.add("thorn_charm", 1)
	gear.wear(0, "thorn_charm", 1, 0, 0)
	v.side = 1
	v.cell = Vector2i(0, 2)
	_check(str(packs.under_cursor(0)["id"]) == "bandolier" and int(packs.under_cursor(0)["k"]) == 1, "(the cursor on the Bandolier in the satchel, with a Thorn Charm beside its top)")
	await _key(KEY_R)
	_check(int(gear.kits[0].worn[1]["rot"]) == 0 and v.note.begins_with("No room to turn it there"), "R on a worn piece with no room to turn says so (\"%s\")" % v.note)
	await _key(KEY_E)
	_check(v.held.get("from") is int and int(v.held["from"]) == 1 and v.cell == Vector2i(0, 0), "E picks a worn piece up")
	await _key(KEY_R)
	v.cell = Vector2i(0, 2)
	await _key(KEY_E)
	band = gear.kits[0].worn[1]
	_check(v.held.is_empty() and int(band["y"]) == 2 and int(band["rot"]) == 1 and gear.has(0, "bandolier"), "turned and put down along the bottom row: it was worn all the while")
	# Taking off.
	v.cell = Vector2i(1, 1)
	await _key(KEY_Q)
	_check(not gear.has(0, "tinkers_thimble") and bag.count("tinkers_thimble") == 1 and v.note == "Tinker's Thimble is no longer in use.", "Q on a worn piece takes it off (\"%s\")" % v.note)
	v.cell = Vector2i(1, 2)
	await _key(KEY_E)
	await _key(KEY_A)
	await _key(KEY_A)
	_check(v.side == 0 and not v.held.is_empty(), "(a worn piece carried over to the inventory)")
	await _key(KEY_E)
	_check(not gear.has(0, "bandolier") and bag.count("bandolier") == 1 and v.note == "Bandolier is no longer in use.", "put down there: it is taken off")
	# A full satchel, a full inventory.
	for cy in 3:
		for cx in 3:
			bag.add("lucky_copper", 1)
			gear.wear(0, "lucky_copper", cx, cy, 0)
	v.side = 0
	v.slot = packs._first_slot_of(0, "iron_bracer")
	await _key(KEY_Q)
	_check(not gear.has(0, "iron_bracer") and v.note == "No room in the satchel. Move or turn something.", "a full satchel takes no more (\"%s\")" % v.note)
	bag.add("wood", bag.room("wood"))
	v.side = 1
	v.cell = Vector2i(2, 2)
	await _key(KEY_Q)
	_check(gear.kits[0].worn.size() == 9 and v.note == "Your inventory is full.", "with a full inventory nothing comes off (\"%s\")" % v.note)
	bag.take("wood", bag.count("wood"))
	# Closing with something in hand loses nothing.
	var all := 0
	for id in Accessories.ORDER:
		all += _has(g, 0, id)
	await _key(KEY_E)
	_check(not v.held.is_empty(), "(a piece in hand)")
	await _key(KEY_TAB)
	var now := 0
	for id in Accessories.ORDER:
		now += _has(g, 0, id)
	_check(not packs.is_open(0) and not paused and now == all and gear.kits[0].worn.size() == 9, "Tab closes it, the game goes on, and what was in hand is where it was")
	# Escape closes it too, and does not open the pause menu behind it.
	await _frames(4)
	await _key(KEY_TAB)
	await _frames(10)
	await _key(KEY_ESCAPE)
	_check(not packs.is_open(0) and not paused, "Escape closes it, and nothing opens behind it")
	# Not while something else has the game.
	g.ui.say("Somebody", "", ["A word."], Callable())
	await _frames(3)
	await _key(KEY_TAB)
	_check(not packs.is_open(0), "it does not open while somebody is speaking")
	while g.ui.talking():
		await _press(p, "interact_pressed")
	await _frames(4)
	g.hall.open(0)
	await _frames(2)
	await _key(KEY_TAB)
	_check(not packs.is_open(0) and g.hall.is_open, "nor over the forge's screen")
	g.hall.close()
	await _frames(4)
	p.is_down = true
	await _key(KEY_TAB)
	_check(not packs.is_open(0), "nor for somebody who is down")
	p.is_down = false
	# The mouse.
	await _key(KEY_TAB)
	await _frames(10)
	packs._point(0, packs.slot_rect(0, 7).get_center())
	_check(v.side == 0 and v.slot == 7, "the mouse puts the cursor on the slot under it")
	packs._point(0, packs.cell_rect(0, Vector2i(2, 1)).get_center())
	_check(v.side == 1 and v.cell == Vector2i(2, 1), "or on the satchel's cell")
	_check(not packs._point(0, Vector2(2, 2)), "(and nowhere else)")
	await _key(KEY_TAB)
	# Everything has its place on the screen, whatever the sizes. First the version 135 plate (the satchel look
	# switched off: a chest's screen still draws the inventory on it), then the open satchel.
	var pix := Art.font(Art.TEXT)
	var whole := Rect2(0, 0, 640, 360)
	PackScreen.SATCHEL = false
	for pack in Bag.PACKS.size():
		for satchel in Gear.SATCHELS.size():
			Bag.LAB_PACK = pack
			Gear.LAB_SATCHEL = satchel
			var plate: Rect2 = packs.plate(0)
			# (Its tabs stand 12 over it since version 92; in the plain look of version 135 they are on it, and the
			# buttons along its foot take N_FOOT.)
			var ok := _in(whole, plate) and plate.position.y - (0.0 if packs.plain() else 12.0) >= 0.0
			var foot_room: float = PackScreen.N_FOOT if packs.plain() else PackScreen.FOOT
			var size: Vector2i = gear.size_of(0)
			for n in bag.cap():
				ok = ok and _in(plate, packs.slot_rect(0, n))
			for cy in size.y:
				for cx in size.x:
					var cr: Rect2 = packs.cell_rect(0, Vector2i(cx, cy))
					ok = ok and _in(plate, cr) and cr.position.x >= packs.slot_rect(0, Bag.COLS - 1).end.x + 8.0
			ok = ok and packs.slot_rect(0, bag.cap() - 1).end.y <= plate.end.y - foot_room + 1.0
			ok = ok and packs.cell_rect(0, Vector2i(0, size.y - 1)).end.y <= plate.end.y - foot_room + 1.0
			_check(ok, "%s and %s: every slot and cell is on the plate, clear of each other and of the words below" % [Bag.PACKS[pack]["name"], Gear.SATCHELS[satchel]["name"]])
	PackScreen.SATCHEL = true
	# THE OPEN SATCHEL (version 141): the same slots and cells, at the places the kit's book gives its pictures.
	var book: Dictionary = PackScreen.sat_book()
	_check(packs.plain() and not book.is_empty(), "(one player in the Highlands: the no-plates look, and the satchel kit's book is there)")
	for pack in Bag.PACKS.size():
		for satchel in Gear.SATCHELS.size():
			Bag.LAB_PACK = pack
			Gear.LAB_SATCHEL = satchel
			var names := "%s and %s" % [Bag.PACKS[pack]["name"], Gear.SATCHELS[satchel]["name"]]
			_check(packs.satchel_look(0), "%s: the inventory is drawn as the open satchel" % names)
			if not packs.satchel_look(0):
				continue
			var bk: Dictionary = packs._sat_bag(0)
			var pouch: Dictionary = packs._sat_pouch(0)
			var bag_tex := Art.texture(PackScreen.SAT + str(bk.get("file", "")).get_file())
			var pouch_tex := Art.texture(PackScreen.SAT + str(pouch.get("file", "")).get_file())
			_check(bag_tex != null and pouch_tex != null, "%s: the bag's and the pouch's pictures are there" % names)
			if bag_tex == null or pouch_tex == null:
				continue
			var bag_r := Rect2(Vector2(float(bk["x"]), float(bk["y"])), bag_tex.get_size())
			var pouch_r := Rect2(Vector2(float(pouch["x"]), float(pouch["y"])), pouch_tex.get_size())
			var size: Vector2i = gear.size_of(0)
			var ok := _in(whole, bag_r) and _in(whole, pouch_r)
			for n in bag.cap():
				var sr: Rect2 = packs.slot_rect(0, n)
				ok = ok and _in(bag_r, sr)
				if n % Bag.COLS > 0:
					ok = ok and sr.position.x >= packs.slot_rect(0, n - 1).end.x
				if n >= Bag.COLS:
					ok = ok and sr.position.y >= packs.slot_rect(0, n - Bag.COLS).end.y
			for cy in size.y:
				for cx in size.x:
					var cr: Rect2 = packs.cell_rect(0, Vector2i(cx, cy))
					ok = ok and _in(pouch_r, cr) and cr.size == Vector2(24, 24) and cr.position.x >= packs.slot_rect(0, Bag.COLS - 1).end.x + 8.0
			_check(ok, "%s: every pocket is on the bag and every cell on the pouch, on the screen, clear of each other" % names)
			var belt_ok := true
			for k in 8:
				var loop: Rect2 = packs.bar_rect(0, k)
				belt_ok = belt_ok and _in(whole, loop) and _in(loop, packs.belt_slot(0, k)) and loop.position.y >= packs.slot_rect(0, bag.cap() - 1).end.y
				belt_ok = belt_ok and (k == 0 or loop.position.x >= packs.bar_rect(0, k - 1).end.x)
			_check(belt_ok, "%s: the belt's eight loops are on the screen under the last pocket, each slot inside its loop" % names)
			var tag: Rect2 = packs.card_rect(0)
			_check(_in(whole, tag) and tag.end.x <= packs.slot_rect(0, 0).position.x and tag.end.y <= packs.bar_rect(0, 0).position.y,
					"%s: the tag's paper is left of the pockets and over the belt (%s)" % [names, str(tag)])
			_check(packs.tab_rect(0, 0).position.x >= 0.0 and packs.tab_rect(0, 1).end.x <= packs.slot_rect(0, 0).position.x and packs.tab_rect(0, 1).end.y <= tag.position.y,
					"%s: the two tabs are at the top left, clear of the pockets and the tag" % names)
	Bag.LAB_PACK = 0
	Gear.LAB_SATCHEL = 0
	var wide := PackScreen.WIDE - PackScreen.PAD * 2.0
	for id in Accessories.ORDER + Bag.ORDER:
		_check(PackScreen.lines_of(pix, Bag.text_of(id), Art.TEXT_SIZE, wide).size() <= 2, "what the %s does fits its two lines" % Bag.name_of(id))
		for note in ["%s is in use." % Bag.name_of(id), "%s is no longer in use." % Bag.name_of(id)]:
			_check(pix.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= wide, "(\"%s\" fits)" % note)
	for line in ["Only accessories go in the satchel.", "It does not fit there.", "Your inventory is full.", "No room in the satchel. Move or turn something.", "No room to turn it there. Pick it up first.",
			"An accessory works only while it is in the satchel.", "E: put down     R: turn", "Q: wear or take off     Tab: close", "Y: wear or take off     B: close", "A: pick up     X: turn"]:
		_check(pix.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= wide, "\"%s\" fits the plate" % line)
	# Past the last slot: a row more is drawn for it.
	Bag.LAB_PACK = 1
	bag.add("stone", bag.room("stone"))
	Bag.LAB_PACK = 0
	_check(bag.slots.size() == 30 and packs.rows_of(0) == 5 and _in(packs.plate(0), packs.slot_rect(0, 29)), "an inventory holding more than its slots (a backpack taken off) shows all of it")
	_check(packs.title_of(0) == "BAG", "(with no backpack its heading says BAG: the tab says INVENTORY)")
	Bag.LAB_PACK = 3
	bag.add("stone", bag.room("stone"))
	for n in 12:
		bag.put_back("lucky_copper")
	Bag.LAB_PACK = 0
	_check(bag.slots.size() == 60 and packs.rows_of(0) == 10 and packs.satchel_look(0) and _in(whole, packs.slot_rect(0, 59)) and packs.slot_rect(0, 59).end.y <= packs.bar_rect(0, 0).position.y,
			"even sixty things in it are all on the screen: the kit's ten-row bag, over the belt")
	PackScreen.SATCHEL = false
	_check(not packs.satchel_look(0) and _in(Rect2(0, 0, 640, 360), packs.plate(0)) and _in(packs.plate(0), packs.slot_rect(0, 59)), "(and on the version 135 plate)")
	PackScreen.SATCHEL = true
	await _leave(g)


## The equipment bar from the inventory (version 70; since version 92 the cursor goes down into it): E picks a thing
## up and puts it down in a slot, Q takes it off or puts it on the quick way, a number key picks its slot.
func _hotbar_screen() -> void:
	var g = _game(424242, 1, false, [], {}, ["kbm"])
	await _frames(10)
	var packs = g.packs
	var tools = g.tools
	var bag: Bag = tools.bag_of(0)
	bag.add("stone", 5)
	bag.add("potion", 2)
	await _frames(3)
	_check(tools.hotbar_slot(0, "potion") == 4, "(the potions went on the bar by themselves, in slot 5)")
	await _key(KEY_TAB)
	var v = packs.views[0]
	await _frames(10)
	_check(v.page == 0 and packs.bar_lit(0) and packs.bar_reach(0), "one player: the inventory opens on its own page, with the equipment bar lit under it")
	_check(packs.plate(0).end.y <= tools.bar_plate(0).position.y - 2.0, "(the screen ends above the bar: %s over %s)" % [str(packs.plate(0)), str(tools.bar_plate(0))])
	# (Version 141: as the open satchel the belt is the bar, and the HUD's top left and its two bottom bars are not
	# drawn under it: the tabs stand in that corner, as the kit's picture.)
	var HudScript = g.hud.get_script()
	_check(packs.satchel_look(0) and packs.belt_up() and HudScript.belt_up and HudScript.top_fade() == 0.0, "(it is the open satchel: the HUD's top left and bottom bars give way to its tabs and its belt)")
	_check(packs.bar_rect(0, 4) != tools.slot_rect(0, 4) and Rect2(0, 0, 640, 360).encloses(packs.bar_rect(0, 7)), "(the belt's loops are where the bar's slots are pointed at and drawn)")
	await _key(KEY_D)
	_check(str(packs.under_cursor(0).get("id", "")) == "potion", "(the cursor is on the potions)")
	# (the buttons stand in a column at the right: every row of them ends on the screen)
	var col: Array = PackScreen.sat_book().get("prompts_column", [556, 235, 17])
	var rows_now: Array = packs.sat_prompts(0)
	var widest := 0.0
	for row in rows_now:
		widest = maxf(widest, Plain.prompts_width(row))
	var last_top: float = PackScreen.sat_prompts_top(rows_now.size()) + float(col[2]) * float(rows_now.size() - 1)
	_check(rows_now.size() >= 4 and float(col[0]) + widest <= 638.0 and last_top + PackScreen.SAT_PROMPT_H <= PackScreen.SAT_BELT_TOP,
			"the buttons for a potion (%d rows, the widest %d) fit their column, the last ending at %d over the belt's leather" % [rows_now.size(), int(widest), int(last_top + PackScreen.SAT_PROMPT_H)])
	_check(PackScreen.sat_prompts_top(3) == float(col[1]) and PackScreen.sat_prompts_top(8) + float(col[2]) * 7.0 + PackScreen.SAT_PROMPT_H <= PackScreen.SAT_BELT_TOP, "(a longer column starts higher, so its last row still ends over the belt)")
	_check(str(packs.foot_of(0)["name"]) == "Healing potion  x 2" and str(packs.foot_of(0)["state"]) == "on the bar, slot 5", "the foot names them and says where they stand (%s)" % str(packs.foot_of(0)))
	_check(packs.hints_of(0) == ["E: pick up     Q: on or off the bar", "1 to 8: into that slot     C: character     Tab: close"], "and what the keys do (%s)" % str(packs.hints_of(0)))
	# Down from the bag's last row into the bar, and back up.
	for n in packs.rows_of(0) - 1:
		await _key(KEY_S)
	_check(v.side == 0 and v.slot / Bag.COLS == packs.rows_of(0) - 1, "(down to the bag's last row)")
	await _key(KEY_S)
	var over: float = packs.slot_rect(0, v.slot).get_center().x
	var nearest := true
	for k in 8:
		nearest = nearest and absf(packs.bar_rect(0, k).get_center().x - over) >= absf(packs.bar_rect(0, v.bar).get_center().x - over)
	_check(v.side == 2 and nearest, "down again: the cursor is on the bar, in the slot under where it was (slot %d)" % (v.bar + 1))
	await _key(KEY_W)
	_check(v.side == 0 and v.slot / Bag.COLS == packs.rows_of(0) - 1, "and up again: back in the bag's last row")
	await _key(KEY_S)
	for n in 9:
		await _key(KEY_A)
	_check(v.side == 2 and v.bar == 0 and packs.under_cursor(0).has("tool") and str(packs.under_cursor(0)["id"]) == "weapon", "left along the bar to the weapon in slot 1, and no farther (version 96)")
	_check(str(packs.foot_of(0)["name"]) == tools.weapon_name(0) and str(packs.foot_of(0)["state"]) == "in hand" and str(packs.hints_of(0)[0]) == "", "(the foot names the weapon, says it is in the hand, and offers nothing to do with it: %s)" % str(packs.foot_of(0)))
	await _key(KEY_E)
	_check(v.held.is_empty() and v.note == PackScreen.FIXED_SLOTS and v.note == "Slot 1 is your weapon, 2 to 4 the tools.", "the weapon cannot be picked up off the bar (\"%s\")" % v.note)
	await _key(KEY_Q)
	_check(tools.slot_of(0, 0) == "weapon" and v.note == PackScreen.FIXED_SLOTS, "nor taken off it")
	await _key(KEY_D)
	_check(v.bar == 1 and str(packs.under_cursor(0)["id"]) == "pickaxe" and str(packs.foot_of(0)["name"]) == "Pickaxe" and str(packs.foot_of(0)["state"]) == "on the bar, slot 2", "slot 2: the pickaxe (%s)" % str(packs.foot_of(0)))
	await _key(KEY_E)
	_check(v.held.is_empty() and v.note == PackScreen.FIXED_SLOTS, "a tool cannot be picked up either")
	for n in 3:
		await _key(KEY_D)
	_check(v.bar == 4 and str(packs.under_cursor(0)["id"]) == "potion" and int(packs.under_cursor(0)["n"]) == 2, "slot 5: the potions, and how many you carry")
	_check(packs.foot_of(0) == {"name": "Healing potion  x 2", "state": "on the bar, slot 5", "text": PackScreen.BAR_TEXT["potion"]}, "the foot says how a thing on the bar is used (%s)" % str(packs.foot_of(0)))
	_check(packs.hints_of(0) == ["E: pick up     Q: take off the bar", "C: character     Tab: close"], "and the keys for it (%s)" % str(packs.hints_of(0)))
	await _key(KEY_E)
	_check(PackScreen._holds_use(v) and str(v.held["from"]) == "bar" and tools.hotbar_slot(0, "potion") == 4, "E picks them up (they have not left their slot yet)")
	_check(packs.hints_of(0) == ["E: put down", "Esc: let go"], "(put down, or let go: %s)" % str(packs.hints_of(0)))
	await _key(KEY_D)
	await _key(KEY_D)
	await _key(KEY_E)
	_check(v.held.is_empty() and tools.hotbar_slot(0, "potion") == 6 and tools.slot_of(0, 4) == "" and v.note == "Healing potion is on the bar, in slot 7.", "and E puts them down two slots along (\"%s\")" % v.note)
	# Two things change places. (Only the potion goes on the bar yet: a stand-in holds the other slot.)
	tools.hands[0].items[7 - Tools.FIRST_ITEM] = "stone"
	await _key(KEY_E)
	await _key(KEY_D)
	await _key(KEY_E)
	_check(v.held.is_empty() and tools.hotbar_slot(0, "potion") == 7 and tools.slot_of(0, 6) == "stone", "put down on a full slot, the two change places")
	tools.hands[0].items[6 - Tools.FIRST_ITEM] = ""
	_check(tools.move_on(0, 7, 4) and tools.hotbar_slot(0, "potion") == 4 and tools.slot_of(0, 7) == "" and not tools.move_on(0, 4, 1) and not tools.move_on(0, 4, 0) and not tools.move_on(0, 6, 5),
		"(tools.gd's move_on: to an empty slot, never onto the weapon or the tools, nothing from an empty slot)")
	v.bar = 4
	# In hand, let go; in hand over a tool's slot.
	await _key(KEY_E)
	await _key(KEY_A)
	_check(v.bar == 3 and PackScreen._holds_use(v), "(in hand, carried over the mallet's slot)")
	await _key(KEY_E)
	_check(PackScreen._holds_use(v) and tools.slot_of(0, 3) == "mallet" and v.note == PackScreen.FIXED_SLOTS, "it does not go into a tool's slot (\"%s\")" % v.note)
	await _key(KEY_ESCAPE)
	_check(v.held.is_empty() and v.side == 2 and v.bar == 4 and tools.hotbar_slot(0, "potion") == 4 and packs.is_open(0), "Escape lets go of it: it is where it was, and the cursor with it")
	await _key(KEY_Q)
	_check(tools.hotbar_slot(0, "potion") == -1 and bag.count("potion") == 2 and v.note == "Healing potion is off the bar.", "Q takes them off the bar: they stay in the bag (\"%s\")" % v.note)
	_check(str(packs.foot_of(0)["name"]) == "Slot 5" and str(packs.foot_of(0)["state"]) == "empty", "(the slot is empty now, and the foot says so)")
	await _key(KEY_E)
	_check(v.held.is_empty() and v.side == 2, "E on an empty slot does nothing")
	# Out of the bag onto the bar.
	await _key(KEY_W)
	v.slot = 1
	_check(v.side == 0 and str(packs.foot_of(0)["state"]) == "not on the bar", "(up in the bag, on the potions: not on the bar)")
	await _key(KEY_E)
	_check(PackScreen._holds_use(v) and str(v.held["from"]) == "bag" and v.side == 2 and v.bar == 4, "E picks them up out of the bag: the cursor goes down to the first free slot")
	await _key(KEY_E)
	_check(v.held.is_empty() and tools.hotbar_slot(0, "potion") == 4 and v.note == "Healing potion is on the bar, in slot 5.", "and E puts them on the bar there (\"%s\")" % v.note)
	await _key(KEY_W)
	v.slot = 1
	await _key(KEY_E)
	_check(PackScreen._holds_use(v) and str(v.held["from"]) == "bar" and v.side == 2 and v.bar == 4, "picked up in the bag while on the bar: the cursor goes down to their own slot")
	await _key(KEY_W)
	_check(v.side == 0 and PackScreen._holds_use(v), "(carried back up into the bag)")
	for n in 7:
		await _key(KEY_D)
	_check(v.side == 0, "(a thing for the bar does not go into the satchel)")
	await _key(KEY_E)
	_check(v.held.is_empty() and tools.hotbar_slot(0, "potion") == -1 and v.note == "Healing potion is off the bar.", "put down in the bag, they come off the bar (\"%s\")" % v.note)
	# The quick way, and the number keys.
	v.slot = 1
	await _key(KEY_Q)
	_check(tools.hotbar_slot(0, "potion") == 4 and v.note == "Healing potion is on the bar, in slot 5.", "Q in the bag puts them on, in the first free slot (\"%s\")" % v.note)
	await _key(KEY_Q)
	_check(tools.hotbar_slot(0, "potion") == -1 and v.held.is_empty() and v.note == "Healing potion is off the bar.", "and Q takes them off again")
	await _key(KEY_7)
	_check(tools.hotbar_slot(0, "potion") == 6 and v.note == "Healing potion is on the bar, in slot 7.", "key 7 puts them in slot 7 (\"%s\")" % v.note)
	await _key(KEY_3)
	_check(tools.hotbar_slot(0, "potion") == 6 and tools.slot_of(0, 2) == "axe" and v.note == PackScreen.FIXED_SLOTS, "the tools' slots are not for them (\"%s\")" % v.note)
	await _key(KEY_1)
	_check(tools.hotbar_slot(0, "potion") == 6 and tools.slot_of(0, 0) == "weapon" and v.note == PackScreen.FIXED_SLOTS, "nor the weapon's")
	await _key(KEY_A)
	await _key(KEY_7)
	_check(tools.hotbar_slot(0, "potion") == 6 and str(packs.under_cursor(0).get("id", "")) == "stone", "a number key on stone does nothing")
	# The mouse.
	packs._point(0, packs.bar_rect(0, 6).get_center())
	_check(v.side == 2 and v.bar == 6, "the mouse puts the cursor on the bar's slot under it")
	packs._point(0, packs.slot_rect(0, 0).get_center())
	_check(v.side == 0 and v.slot == 0, "(and back on a slot of the bag)")
	# The other page: the bar stays lit, out of reach.
	await _key(KEY_C)
	_check(v.page == 1 and packs.bar_lit(0) and not packs.bar_reach(0) and not packs.to_bar(0, 3), "on the Character page the bar is lit but the cursor does not go into it")
	await _key(KEY_C)
	await _key(KEY_TAB)
	_check(not packs.is_open(0) and tools.hands[0].slot == 0, "closing the inventory, the number keys pressed in it do not change your slot")
	# A chest's inventory (version 166, its new look): no bar with it, and nothing goes to one.
	var chest := -1
	for k in g.loot.chests.size():
		if chest < 0 and g.loot.open(k, 0) and g.loot.has_left(k, 0):
			chest = k
	_check(chest >= 0 and packs.open_chest(0, chest), "(a chest is opened)")
	await _frames(10)
	_check(packs.chest_look(0) and not packs.bar_lit(0) and not packs.bar_reach(0) and not packs.to_bar(0, 3), "with a chest open no bar is drawn, and nothing goes to it")
	v.side = 0
	v.slot = (packs.rows_of(0) - 1) * Bag.COLS
	await _key(KEY_S)
	_check(v.side == 0, "(down from the bag's last row goes nowhere then)")
	packs.close(0)
	await _frames(4)
	# The open satchel's belt is always there, in reach of the cursor, whatever the bag's size (version 141).
	for pack in Bag.PACKS.size():
		Bag.LAB_PACK = pack
		packs.open(0)
		await _frames(10)
		v.side = 0
		v.slot = (packs.rows_of(0) - 1) * Bag.COLS
		await _key(KEY_S)
		_check(packs.satchel_look(0) and packs.bar_lit(0) and packs.bar_reach(0) and v.side == 2, "%s (%d rows): the satchel's belt is under it, and down from the last row goes onto it (look %s, lit %s, reach %s, side %d, slot %d)" % [Bag.PACKS[pack]["name"], packs.rows_of(0), str(packs.satchel_look(0)), str(packs.bar_lit(0)), str(packs.bar_reach(0)), v.side, v.slot])
		_check(g.hud.get_script().belt_up, "(the HUD's own bars are not drawn meanwhile)")
		packs.close(0)
		await _frames(2)
		_check(not g.hud.get_script().belt_up, "(and are back when it shuts)")
	# The version 135 plate (the satchel look switched off): a bag so big that the screen reaches down over the bar,
	# the bar is not lit, and things go on it the old way.
	PackScreen.SATCHEL = false
	for pack in Bag.PACKS.size():
		Bag.LAB_PACK = pack
		packs.open(0)
		var plate: Rect2 = packs.plate(0)
		if pack == 0:
			_check(not packs.tab_rect(0, 0).intersects(g.hud.health_plate(g.players[0])) and not plate.intersects(g.hud.health_plate(g.players[0])), "(the plate and its tabs are clear of the health plate)")
		var clear: bool = plate.end.y <= PackScreen.bar_limit()
		_check(packs.bar_lit(0) == clear and (clear or packs.rows_of(0) >= 8), "%s (%d rows): the bar is %s" % [Bag.PACKS[pack]["name"], packs.rows_of(0), "lit under it" if clear else "covered, and not lit"])
		_check(packs.tab_rect(0, 0).position.y >= 0.0 and packs.tab_rect(0, 1).end.x <= plate.end.x, "(its tabs are on the screen: %s)" % str(packs.tab_rect(0, 0)))
		if not clear:
			v.side = 0
			v.slot = packs._first_slot_of(0, "potion")
			var was: int = tools.hotbar_slot(0, "potion")
			await _frames(10)
			await _key(KEY_E)
			_check(v.held.is_empty() and (tools.hotbar_slot(0, "potion") >= 0) != (was >= 0), "there E puts a potion on the bar or takes it off, as before (\"%s\")" % v.note)
			_check(packs.hints_of(0)[0] == "E: on or off the bar     1 to 8: into that slot", "(and the foot says so)")
		packs.close(0)
	PackScreen.SATCHEL = true
	Bag.LAB_PACK = 0
	var pix := Art.font(Art.TEXT)
	var silk := Art.font("Silkscreen-Regular")
	var wide: float = PackScreen.WIDE - PackScreen.PAD * 2.0
	_check(PackScreen.lines_of(pix, Bag.text_of("potion"), Art.TEXT_SIZE, wide).size() <= 2 and PackScreen.lines_of(pix, PackScreen.BAR_TEXT["potion"], Art.TEXT_SIZE, wide).size() == 2, "what a healing potion does fits its two lines, in the bag and on the bar")
	_check(not Bag.text_of("potion").to_lower().contains("hotbar"), "(no words on the screen say \"hotbar\" any more: \"%s\")" % Bag.text_of("potion"))
	for line in ["Healing potion is on the bar, in slot 8.", "Healing potion is off the bar.", PackScreen.FIXED_SLOTS, "The bar is full. Take something off first.",
			"E: on or off the bar     1 to 8: into that slot", "A: on or off the bar", "E: pick up     Q: on or off the bar", "A: pick up     Y: on or off the bar",
			"1 to 8: into that slot     C: character     Tab: close", "A: pick up     Y: take off the bar", "E: pick up     Q: take off the bar", "LB, RB: character     B: close",
			"A tool's slot: the tools keep slots 2 to 4."]:
		_check(pix.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= wide, "\"%s\" fits the plate" % line)
	_check(PackScreen.lines_of(pix, "Pick up a thing you can use in your bag and put it down here.", Art.TEXT_SIZE, wide).size() <= 2
		and PackScreen.lines_of(pix, "Your weapon's slot. It is off: put it back in hand on the Character page.", Art.TEXT_SIZE, wide).size() <= 2, "(an empty slot's words fit two lines)")
	for said in ["Your weapon keeps slot 1. Pick it and the attack button swings it.", "A tool keeps its slot. Pick it to hold it, and the attack button works it."]:
		_check(PackScreen.lines_of(pix, said, Art.TEXT_SIZE, wide).size() <= 2, "(\"%s\" fits the foot's two lines)" % said)
	var named: float = silk.get_string_size("HEALING POTION  X 99", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0 + silk.get_string_size("ON THE BAR, SLOT 8", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_check(named <= wide, "a thing's name, how many and where it stands fit one line of the foot (%d of %d)" % [int(named), int(wide)])
	_check(ItemArt.icon("potion") != null and ItemArt.icon("potion").get_size() == Vector2(24, 24) and ItemArt.icon_used("potion").size.x <= 18.0 and ItemArt.icon_used("potion").size.y <= 18.0,
		"the Art builder's potion icon is in the game, and its flask fits a slot of the bar (%s)" % str(ItemArt.icon_used("potion")))
	await _leave(g)


## The Character page and the scrap armour (version 71: the equipment page; its new shape, version 92).
func _equipment() -> void:
	for id in Armour.ORDER:
		_check(Armour.has(id) and Armour.SLOTS.has(Armour.slot_of(id)) and Armour.defence_of(id) > 0 and Bag.stack_of(id) == 1 and Bag.name_of(id) == Armour.name_of(id),
			"%s is armour, worn on the %s, guards %d, lies alone in its slot" % [id, Armour.slot_of(id), Armour.defence_of(id)])
		_check(ItemArt.icon(id) != null and ItemArt.icon(id).get_size() == Vector2(24, 24), "(the Art builder's icon for the %s is in the game)" % Armour.name_of(id))
	for slot in Armour.SLOTS:
		_check(Art.texture("items/slot_%s.png" % slot) != null, "(and the empty %s slot's outline)" % slot)
	# Version 95: head, body and legs; the boots' own place; the defence ladder; every piece drawn on both crew.
	_check(Armour.SLOTS == ["head", "body", "legs"] and Art.texture("items/slot_boots.png") != null, "armour is worn on the head, the body and the legs, and the boots' place has its outline")
	_check(Armour.name_of("tin_mail") == "Tin breastplate" and Armour.name_of("copper_mail") == "Copper breastplate" and Armour.name_of("scrap_boots") == "Scrap leg guards" and Armour.name_of("tin_boots") == "Tin leg plates" and Armour.name_of("copper_boots") == "Copper leg plates", "the pieces' new names: breastplates and leg armour")
	var ladder := {}
	for id in Armour.PIECES:
		_check(not ("ring" in Armour.text_of(id)) and not ("boot" in Armour.text_of(id).to_lower()), "(what the %s is says nothing of rings or boots)" % Armour.name_of(id))
		ladder[Armour.make_of(id)] = int(ladder.get(Armour.make_of(id), 0)) + Armour.defence_of(id)
	_check([Armour.defence_of("scrap_helm"), Armour.defence_of("scrap_jerkin"), Armour.defence_of("scrap_boots")] == [1, 2, 1]
		and [Armour.defence_of("tin_helm"), Armour.defence_of("tin_mail"), Armour.defence_of("tin_boots")] == [2, 3, 1]
		and [Armour.defence_of("copper_helm"), Armour.defence_of("copper_mail"), Armour.defence_of("copper_boots")] == [3, 4, 2]
		and ladder["scrap"] < ladder["tin"] and ladder["tin"] < ladder["copper"], "the defence ladder: what is made at the anvil guards more than found scrap (%s)" % str(ladder))
	var worn_book: Dictionary = Art.json("body/worn/worn.json")
	var body_book: Dictionary = Art.json("body/crew_a.json")
	_check((worn_book.get("rows", []) as Array) == (body_book["strips"] as Dictionary).keys() + ["down"], "the worn sheets' rows are the body's strips, then the knocked-out one")
	for crew in ["crew_a", "crew_b"]:
		for slot in Armour.SLOTS:
			for make in Armour.MAKES:
				var rel := "body/worn/%s_%s_%s.png" % [crew, slot, make]
				var sheet := Art.texture(rel)
				var shine := Art.glow_texture(rel)
				_check(sheet != null and shine != null and sheet.get_size() == Vector2(336, 2408) and shine.get_size() == sheet.get_size(), "(%s's %s %s is drawn, with its lit rim)" % [crew, make, slot])
	_check(is_equal_approx(Armour.cut(100.0, 0), 100.0) and is_equal_approx(Armour.cut(100.0, 6), 100.0 * 50.0 / 56.0) and is_equal_approx(Armour.cut(100.0, 50), 50.0) and is_equal_approx(Armour.cut(100.0, 999), 100.0 * (1.0 - Armour.DEFENCE_MOST)),
		"50 defence halves a hit, each point is worth less than the one before, never more than DEFENCE_MOST")
	var g = _game(424242, 1, false, [], {}, ["kbm"])
	await _frames(10)
	# (The arena's iron test sword, as a pick-screen character had until version 103: these numbers are its.)
	g.builds[0].load_test("D")
	g.owned[0] = null
	g.players[0].set_weapon(g.weapon_stats(0))
	await _frames(2)
	var packs = g.packs
	var gear = g.gear
	var p = g.players[0]
	var bag: Bag = g.tools.bag_of(0)
	bag.add("scrap_helm", 1)
	bag.add("scrap_jerkin", 1)
	bag.add("stone", 3)
	await _key(KEY_TAB)
	var v = packs.views[0]
	await _frames(10)
	_check(v.page == 0 and PackScreen.PAGES == ["INVENTORY", "CHARACTER"], "the screen opens on the inventory, the first of its two pages")
	_check(str(packs.under_cursor(0).get("id", "")) == "scrap_helm", "(the cursor is on the scrap helm)")
	_check(str(packs.foot_of(0)["state"]) == "defence %d" % Armour.defence_of("scrap_helm") and packs.hints_of(0)[0] == "E: wear it", "(the foot says what it guards, and that E wears it)")
	await _key(KEY_E)
	_check(gear.worn_in(0, "head") == "scrap_helm" and bag.count("scrap_helm") == 0 and gear.defence(0) == Armour.defence_of("scrap_helm"), "E on a piece of armour wears it: on your head, out of the inventory")
	_check(v.page == 0 and v.note == "You wear the scrap helm: defence %d." % gear.defence(0), "the page stays where it is, and says so (\"%s\")" % v.note)
	_check(str(packs.under_cursor(0).get("id", "")) == "scrap_jerkin", "(the jerkin moved up into the helm's slot)")
	await _key(KEY_Q)
	_check(gear.worn_in(0, "body") == "scrap_jerkin" and gear.defence(0) == Armour.defence_of("scrap_helm") + Armour.defence_of("scrap_jerkin"), "Q wears it too")
	var hp_before: float = p.hp
	p.unhurt = false
	p.take_damage(20.0)
	var lost: float = hp_before - p.hp
	p.hp = p.max_hp
	_check(lost > 0.0 and is_equal_approx(gear.armoured(p, 20.0), Armour.cut(20.0, gear.defence(0))), "a hit is cut by what you wear (lost %.2f of 20)" % lost)
	gear.kits[0].armour["head"] = ""
	gear.kits[0].armour["body"] = ""
	p.invuln = 0.0
	p.take_damage(20.0)
	var bare_lost: float = hp_before - p.hp
	p.hp = p.max_hp
	gear.kits[0].armour["head"] = "scrap_helm"
	gear.kits[0].armour["body"] = "scrap_jerkin"
	_check(bare_lost > lost and is_equal_approx(lost / bare_lost, Armour.through(Armour.defence_of("scrap_helm") + Armour.defence_of("scrap_jerkin"))), "(without it the same hit takes more: %.2f)" % bare_lost)
	# The Character page.
	await _key(KEY_C)
	_check(v.page == 1 and packs.on_equipment(0) and v.eq == 0 and packs.under_cursor(0).has("weapon"), "C turns to the Character page: the cursor is on the weapon")
	await _key(KEY_W)
	await _key(KEY_S)
	await _key(KEY_A)
	_check(v.eq == 0, "(up, down and left of the weapon there is nothing)")
	await _key(KEY_D)
	_check(v.eq == 1 and str(packs.under_cursor(0).get("armour", "")) == "head", "right of the weapon: the head")
	# (Version 95: the head and the body, then the legs and the boots, two by two.)
	await _key(KEY_S)
	await _key(KEY_S)
	_check(v.eq == 3 and str(packs.under_cursor(0).get("armour", "")) == "legs", "down: the legs, and no farther")
	_check(packs.foot_of(0) == {"name": "Legs", "state": "nothing worn", "text": "Armour from your bag is worn here, and guards you."} and packs.hints_of(0)[1] == "C: inventory     Tab: close", "an empty place: the foot says so (%s)" % str(packs.foot_of(0)))
	await _key(KEY_D)
	_check(v.eq == PackScreen.BOOTS_SPOT and packs.under_cursor(0).has("boots") and str(packs.foot_of(0)["name"]) == "Boots" and str(packs.foot_of(0)["state"]) == "nothing worn" and packs.hints_of(0)[1] == "C: inventory     Tab: close", "right of the legs: the boots' own place, empty (%s)" % str(packs.foot_of(0)))
	await _key(KEY_E)
	_check(v.note == "No boots are worn. Pip has a pair to sell." and gear.worn_in(0, "legs") == "", "E there says so (\"%s\")" % v.note)
	await _key(KEY_W)
	_check(v.eq == 2 and str(packs.under_cursor(0).get("armour", "")) == "body", "up from the boots: the body")
	await _key(KEY_D)
	_check(v.eq == 2, "(nothing right of the body)")
	await _key(KEY_A)
	_check(packs.told_named(0), "(a worn piece is named under the row)")
	_check(v.eq == 1 and packs.foot_of(0) == {"name": "Scrap helm", "state": "defence %d" % Armour.defence_of("scrap_helm"), "text": Armour.text_of("scrap_helm")}, "the worn helm: its name, what it guards, what it is (%s)" % str(packs.foot_of(0)))
	_check(packs.hints_of(0)[1] == "Q: take off     C: inventory     Tab: close", "(and the keys, on one line: %s)" % str(packs.hints_of(0)[1]))
	await _key(KEY_Q)
	_check(gear.worn_in(0, "head") == "" and bag.count("scrap_helm") == 1 and v.note == "The scrap helm is in your inventory.", "Q on the worn helm takes it off, into the inventory (\"%s\")" % v.note)
	await _key(KEY_E)
	_check(v.note == "Nothing is worn on your head.", "E on an empty place says so (\"%s\")" % v.note)
	await _key(KEY_A)
	_check(not packs.told_named(0), "(the page's heading says what the weapon is: no second line of it under the worn row, version 165)")
	_check(v.eq == 0 and packs.foot_of(0)["state"] == "in hand" and packs.hints_of(0)[1] == "Q: take off     C: inventory     Tab: close", "left again: the weapon, in hand")
	await _key(KEY_Q)
	_check(g.hands_empty(0) and not p.armed() and v.note == "Your weapon is off. Your hands are empty.", "Q on the weapon takes it off: empty hands (\"%s\")" % v.note)
	_check(packs.stat(0, "Damage") == "none" and packs.stat(0, "Crit") == "none" and not bool(packs.under_cursor(0)["worn"]), "(its numbers are shown as none)")
	_check(packs.foot_of(0)["state"] == "taken off" and packs.hints_of(0)[1] == "Q: put back in hand     C: inventory     Tab: close", "(the foot says it is taken off, and how to put it back)")
	_check(packs.fitted_rows(0).size() > 0 and packs.name_rows(0) == ["Iron Broadsword"], "(it stays on the page, with its name and what is fitted to it)")
	await _key(KEY_E)
	_check(not g.hands_empty(0) and p.armed() and v.note == "Your weapon is back in your hand.", "and E puts it back (\"%s\")" % v.note)
	# The numbers.
	var groups: Array = packs.stat_groups(0)
	var lines: Array = packs.stats_of(0)
	var names: Array = lines.map(func(l): return str(l[0]))
	_check(groups.map(func(gr): return str(gr[0])) == ["Body", "Weapon", "Journey"] and groups.all(func(gr): return (gr[1] as Array).size() == 4), "the page shows your numbers in three groups of four")
	_check(names == ["Health", "Defence", "Move speed", "Dodges", "Damage", "Attack speed", "Reach", "Crit", "Level", "Forge Sparks", "Accessories", "Coins"], "(%s)" % str(lines))
	_check(packs.stat(0, "Move speed") == "100%", "(walking as fast as ever: %s)" % packs.stat(0, "Move speed"))
	_check(packs.stat(0, "Defence") == "%d, %d%% less" % [Armour.defence_of("scrap_jerkin"), Armour.less(Armour.defence_of("scrap_jerkin"))], "(defence, and what it takes off a hit: %s)" % packs.stat(0, "Defence"))
	_check(packs.stat(0, "Dodges") == str(int(p.DODGE_MAX_CHARGES)) and packs.stat(0, "Coins") == str(int(g.loot.purses[0].coins)), "(dodges and coins as they are)")
	# Damage is what a blow really does here: in the Highlands a share of the weapon's own number, and the forge
	# says the same (the Overseer's ruling on the mock-up).
	var own: Dictionary = g.builds[0].compute()
	_check(SwingBuild.DAMAGE_SHARE < 1.0 and packs.stat(0, "Damage") == PackScreen._plain(float(own["damage"])) and packs.stat(0, "Damage") == "4.9",
		"Damage is what a hit really does in the Highlands: %s (the share is %.2f)" % [packs.stat(0, "Damage"), SwingBuild.DAMAGE_SHARE])
	_check(is_equal_approx(float(Forge.stat_values(own)["damage"]), float(own["damage"])) and is_equal_approx(float(p.weapon["damage"]), float(own["damage"])), "and the forge's Damage is the same number (%.2f)" % float(Forge.stat_values(own)["damage"]))
	_check(packs.stat(0, "Crit") == "%d%%, hits x%s" % [roundi(float(own["crit"]) * 100.0), PackScreen._plain(float(own["crit_damage"]))], "(crit: how often, and how hard: %s)" % packs.stat(0, "Crit"))
	# What is fitted: a rune's name, its threads' words after it, as the forge's summary has them.
	g.builds[0].line = ["twice", "whirlwind", "leap", "weak_point"]
	g.builds[0].changed.emit()
	await _frames(2)
	var rows: Array = packs.fitted_rows(0)
	_check(rows.size() == 3 and rows[0] == {"mark": "active", "kind": "active", "name": "Whirlwind", "text": "Whirlwind twice"} and str(rows[1]["text"]) == "Leap" and rows[2] == {"mark": "passive", "kind": "passive", "name": "Weak Point", "text": "Weak Point"},
		"what is fitted to the weapon, a line each: %s" % str(rows.map(func(r): return r["text"])))
	_check(SwingBuild.RUNE_INK == {"active": Color("#a886c8"), "passive": Color("#6ab0a4")} and SwingBuild.THREAD_INK == Color("#cf8a48"), "a rune's name is in its rune's colour, a thread's word in the threads' bronze (Darren, 1 December)")
	var long: Array = packs._fit_rows([{"mark": "active", "words": ["Spectral Bulwark", "twice", "wider", "saved up", "on dodge"]}, {"mark": "passive", "words": ["Shards"]}])
	var fits := true
	for row in long:
		fits = fits and pix_width(str(row["text"])) <= packs.fit_room() + 12.0
	_check(long.size() >= 3 and str(long[0]["name"]) == "Spectral Bulwark" and str(long[1]["mark"]) == "" and str(long[1]["name"]) == "" and str(long[1]["kind"]) == "active" and str(long[long.size() - 1]["text"]) == "Shards" and fits,
		"threads that do not fit a line carry on along the next, with no mark of their own (%s)" % str(long.map(func(r): return r["text"])))
	# The ruby seat (version 96): a line of its own after the runes, with the ruby in front of it, the seat's name
	# in the ruby's ink; the runes give way to it; with no runes it is under "No runes fitted.".
	var was_grip := str(g.builds[0].grip)
	var was_line: Array = (g.builds[0].line as Array).duplicate()
	g.builds[0].set_blade("iron_broadsword")
	g.builds[0].set_grip("gilded_grip")
	g.builds[0].line = ["twice", "whirlwind", "leap", "weak_point"]
	g.builds[0].changed.emit()
	await _frames(2)
	var gilded: Array = packs.fitted_rows(0)
	var ruby_at := gilded.map(func(r): return r["kind"]).find("ruby")
	var fit_all := true
	for row in gilded:
		fit_all = fit_all and pix_width(str(row["text"])) <= packs.fit_room() + 12.0
	_check(ruby_at >= 3 and gilded[ruby_at] == {"mark": "ruby", "kind": "ruby", "name": "Ruby:", "text": str(gilded[ruby_at]["text"])} and str(gilded[ruby_at]["text"]).begins_with("Ruby:")
		and gilded.slice(ruby_at + 1).all(func(r): return r["mark"] == "" and r["kind"] == "ruby") and fit_all and gilded.size() <= 6,
		"the ruby seat has its own line after the runes: %s" % str(gilded.map(func(r): return r["text"])))
	_check(" ".join(gilded.slice(ruby_at).map(func(r): return r["text"])) == "Ruby: Whirlwind once more", "and says what the ruby does to what is in it (%s)" % str(gilded.slice(ruby_at).map(func(r): return r["text"])))
	_check(SwingBuild.name_ink("ruby") == SwingBuild.RUBY_INK and SwingBuild.rest_ink("ruby") == SwingBuild.RUBY_REST, "(the seat's name in the ruby's ink)")
	g.builds[0].line = ["", "", "", ""]
	g.builds[0].changed.emit()
	await _frames(2)
	var bare_ruby: Array = packs.fitted_rows(0)
	_check(not bare_ruby.is_empty() and bare_ruby.all(func(r): return r["kind"] == "ruby") and " ".join(bare_ruby.map(func(r): return r["text"])) == "Ruby: doubles what is set in it",
		"an empty ruby seat says what it would do (%s)" % str(bare_ruby.map(func(r): return r["text"])))
	g.builds[0].set_grip(was_grip)
	g.builds[0].line = was_line
	g.builds[0].changed.emit()
	await _frames(2)
	await _key(KEY_C)
	_check(v.page == 0 and v.side == 0, "C turns back to the inventory")
	await _key(KEY_C)
	_check(v.page == 1 and v.eq == 0, "and to the Character page again")
	packs._point(0, packs.eq_rect(0, 2).get_center())
	_check(v.eq == 2, "the mouse puts the cursor on a worn piece's place")
	_check(not packs._point(0, Vector2(2, 2)), "(and nowhere else)")
	# A full inventory: nothing comes off.
	bag.add("stone", 99 * bag.cap())
	_check(not gear.take_off(0, "body") and gear.worn_in(0, "body") == "scrap_jerkin", "with the inventory full the jerkin stays on")
	bag.take("stone", bag.count("stone"))
	# The page and everything on it has its place.
	var r: Rect2 = packs.plate(0)
	# (Version 135's plain look: the page is the inventory's plate, its tabs on it and its buttons along its foot.)
	var plain: bool = packs.plain()
	var foot: float = r.end.y - 22.0 if plain else r.position.y + PackScreen.CHAR_TALL - 60.0
	var well: Vector2 = packs.eq_rect(0, 0).size if plain else PackScreen.WELL
	_check(r.size.y == (PackScreen.N_PLATE.size.y if plain else PackScreen.CHAR_TALL) and r.position.y - (0.0 if plain else 12.0) >= 0.0 and r.end.y <= g.tools.bar_plate(0).position.y - 2.0, "the Character page is on the screen, over the equipment bar (%s)" % str(r))
	var spots: Array = [packs.eq_rect(0, 0), packs.eq_rect(0, 1), packs.eq_rect(0, 2), packs.eq_rect(0, 3)]
	var apart := true
	for a in spots.size():
		apart = apart and _in(r, spots[a]) and (spots[a] as Rect2).end.y <= foot
		for b in range(a + 1, spots.size()):
			apart = apart and not (spots[a] as Rect2).intersects(spots[b])
	var worn_size := Vector2(PackScreen.N_WORN, PackScreen.N_WORN) if plain else Vector2(PackScreen.WORN_BOX, PackScreen.WORN_BOX)
	_check(apart and spots[0].size == well and spots[1].size == worn_size, "the weapon's well and the three worn places are on it, clear of each other and of the foot")
	if plain:
		var t0: Rect2 = packs.tab_rect(0, 0)
		var t1: Rect2 = packs.tab_rect(0, 1)
		_check(t0.end.x < t1.position.x and t0.position.y == t1.position.y and r.encloses(t0) and r.encloses(t1) and t1.end.y <= packs.eq_rect(0, 0).position.y, "the two tabs stand side by side along its top")
	else:
		_check(packs.tab_rect(0, 0).end.x + 2.0 == packs.tab_rect(0, 1).position.x and packs.tab_rect(0, 1).end.y == r.position.y + 2.0 and packs.tab_rect(0, 0).position.x == r.position.x + 10.0, "the two tabs stand side by side on its top edge")
	var tall := 0.0
	for gr in groups:
		tall += (17.0 if plain else 14.0) + 12.0 * float((gr[1] as Array).size())
	# (The plain look: the last group's 5 under it is no line.)
	_check(r.position.y + (36.0 + tall - 5.0 if plain else 12.0 + tall) <= (r.end.y if plain else foot), "its numbers end above the foot (%d groups, %d high)" % [groups.size(), int(tall)])
	var num_w: float = r.size.x - 305.0 if plain else PackScreen.NUM_W
	for l in lines + [["Health", "999 / 999"], ["Defence", "20, 60% less"], ["Level", "20, 20 perks"], ["Crit", "100%, hits x2.5"], ["Ember hearts", "5 of 5"], ["Accessories", "12 in use"], ["Coins", "99999"]]:
		_check(pix_width(str(l[0])) + 6.0 + pix_width(str(l[1])) <= num_w, "\"%s  %s\" fits the numbers' column" % [l[0], l[1]])
	if plain:
		_check(98.0 + 170.0 < 290.0 and 98.0 + 9.0 + packs.fit_room() < 290.0, "(the weapon's name and the fitted lines stop short of the numbers)")
	else:
		_check(PackScreen.FIT_X + PackScreen.NAME_ROOM < PackScreen.NUM_X and PackScreen.FIT_X + 11.0 + PackScreen.FIT_ROOM < PackScreen.NUM_X, "(the weapon's name and the fitted lines stop short of the numbers)")
	# The whole weapon in its well, whatever it is.
	# (Version 115: its grip and pommel are the approved parts' pictures, its iron blade the old one, a stand-in.
	# Version 121: a Highlands character's wrapped grip and plain pommel are the anvil's tin grip and tin knob now, whose
	# pictures are two pixels shorter together.)
	_check(packs.weapon_size(0) == Vector2(38, 122) and packs.weapon_zoom(0) == 1.0, "the Iron Broadsword stands whole in the well at the forge's own size (%s)" % str(packs.weapon_size(0)))
	var kinds: Array = [["sword", "iron_greatsword", "long_grip"], ["staff", "wooden_apprentice", ""], ["bow", "", ""], ["hammer", "", ""]]
	for kit in kinds:
		if g.builds[0].weapon() != str(kit[0]):
			g.swap_weapon(0, str(kit[0]))
		if str(kit[1]) != "":
			g.builds[0].set_blade(str(kit[1]))
		if str(kit[2]) != "":
			g.builds[0].set_grip(str(kit[2]))
		g.builds[0].changed.emit()
		await _frames(3)
		var size: Vector2 = packs.weapon_size(0)
		var zoom: float = packs.weapon_zoom(0)
		if plain:      # (22 December 2026: one size for every weapon; the longest reach a little out of the well, never as far as the tabs or the foot)
			_check(size.x > 0.0 and size.x <= well.x - 4.0 and zoom == 1.0 and size.y <= well.y + 24.0, "%s (%s) stands at the one size every weapon has (%s at %.2f)" % [packs._weapon_name(0), kit[0], str(size), zoom])
		_check(plain or size.x > 0.0 and size.x * zoom <= well.x - 4.0 + 0.01 and size.y * zoom <= well.y - 8.0 + 0.01 and (zoom == 1.0 or size.y > well.y - 8.0 or size.x > well.x - 6.0),
			"%s (%s): the whole of it fits the well (%s at %.2f)" % [packs._weapon_name(0), kit[0], str(size), zoom])
		var named: Array = packs.name_rows(0)
		_check(named.size() <= 2 and named.all(func(n): return (Plain.width(str(n), "bold") <= 170.0 if plain else pix_width(str(n)) <= PackScreen.NAME_ROOM)), "(its name fits beside it: %s)" % str(named))
		_check(packs.eq_rect(0, 3).end.y <= foot and packs.eq_rect(0, 1).position.y >= packs.worn_top(0) + 11.0, "(the worn places are still above the foot under it)")
		_check(packs.stat(0, "Range" if kit[0] in ["staff", "bow"] else "Reach") != "", "(it shows its %s)" % ("range" if kit[0] in ["staff", "bow"] else "reach"))
	g.swap_weapon(0, "sword")
	await _frames(3)
	# Many fitted lines: the lines close up and the worn places move down, still above the foot.
	var b = g.builds[0]
	b.set_blade("iron_greatsword")
	b.set_grip("long_grip")
	b.trophy = 1
	b._refit(b.grip_slots())
	for many in [5, 6]:
		var line: Array = []
		for n in b.slot_count():
			line.append(["whirlwind", "leap", "ghostwield", "weak_point", "shards", "shockwave"][n] if n < many else "")
		b.line = line
		b.changed.emit()
		await _frames(2)
		var step: float = 12.0 if plain else packs.fit_step(0)
		var last: float = r.position.y + 45.0 + float(many - 1) * step
		if plain:
			last = r.position.y + 66.0 + 13.0 * float(packs.name_rows(0).size() - 1) + float(many) * step
		_check(b.slot_count() == 6 and packs.fitted_rows(0).size() == many and (plain or step == (12.0 if many <= 5 else 11.0)), "%d runes fitted: a line each, %d apart" % [many, int(step)])
		var spaced: bool = packs.eq_rect(0, 4).end.y + 12.0 <= foot if plain else packs.worn_step(0) >= PackScreen.WORN_BOX
		_check(packs.worn_top(0) >= last + 3.0 and spaced and packs.eq_rect(0, 3).end.y <= foot and not packs.eq_rect(0, 1).intersects(packs.eq_rect(0, 2)) and not packs.eq_rect(0, 2).intersects(packs.eq_rect(0, 3)),
			"(the three worn places still fit under them, %d apart, above the foot)" % int(packs.worn_step(0)))
	b.trophy = 0
	b._refit(b.grip_slots())
	b.changed.emit()
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	var wide: float = PackScreen.WIDE - PackScreen.PAD * 2.0
	for id in Armour.ORDER + Armour.MADE:
		_check(PackScreen.lines_of(pix, Armour.text_of(id), Art.TEXT_SIZE, wide).size() <= 2, "what the %s is fits its two lines" % Armour.name_of(id))
		_check(pix.get_string_size("You wear the %s: defence 99." % Armour.name_of(id).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= wide, "(the line for wearing the %s fits)" % Armour.name_of(id))
		_check(silk.get_string_size(Armour.name_of(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0 + silk.get_string_size("DEFENCE 99", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= wide, "(its name and what it guards fit one line of the foot)")
		# (Version 95: a worn piece's name is in the foot, not beside its place.)
		_check(silk.get_string_size(Armour.name_of(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= wide * 0.6, "(its name leaves room in the foot for what it guards)")
	for line in ["Your weapon. Taken off, it waits here: empty hands cannot fight, but the tools still work.", "Armour from your bag is worn here, and guards you."]:
		_check(PackScreen.lines_of(pix, line, Art.TEXT_SIZE, wide).size() <= 2, "\"%s\" fits its two lines" % line)
	for line in ["Your weapon is off. Your hands are empty.", "Nothing is worn on your head.", "Q: wear or take off     C: character     Tab: close",
			"Y: wear or take off     LB, RB: character     B: close", "Y: take off     LB, RB: inventory     B: close", "Y: put back in hand     LB, RB: inventory     B: close",
			"Q: put back in hand     C: inventory     Tab: close"]:
		_check(pix.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= wide, "\"%s\" fits the plate" % line)
	await _key(KEY_TAB)
	# Empty hands outside: no attack, and the swap button takes the weapon back up.
	g.set_hands_empty(0, true)
	await _frames(2)
	_check(not p.armed(), "with empty hands there is no weapon to attack with")
	var kind: String = g.builds[0].weapon()
	g.swap_weapon(0)
	await _frames(2)
	_check(g.swaps[0] and not g.hands_empty(0) and p.armed() and g.builds[0].weapon() == kind, "the swap button takes the same weapon back up first")
	await _leave(g)
	# A controller: the same page with its own buttons.
	g = _game(424242, 1, false, [], {}, ["pad"])
	await _frames(10)
	packs = g.packs
	g.gear.kits[0].armour["legs"] = "scrap_boots"
	await _button(JOY_BUTTON_LEFT_STICK)
	await _frames(10)
	v = packs.views[0]
	_check(packs.is_open(0) and v.page == 0 and packs.hints_of(0)[1].ends_with("LB, RB: character     B: close"), "a controller: a click of the left stick opens the inventory (%s)" % str(packs.hints_of(0)))
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(v.page == 1, "RB turns to the Character page")
	await _button(JOY_BUTTON_DPAD_RIGHT)
	await _button(JOY_BUTTON_DPAD_DOWN)
	await _button(JOY_BUTTON_DPAD_DOWN)
	_check(v.eq == 3 and packs.hints_of(0)[1] == "Y: take off     LB, RB: inventory     B: close", "the cross moves to the leg guards (%s)" % str(packs.hints_of(0)[1]))
	await _button(JOY_BUTTON_Y)
	_check(g.gear.worn_in(0, "legs") == "" and g.tools.bag_of(0).count("scrap_boots") == 1, "Y takes them off")
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	_check(v.page == 0, "LB turns back to the inventory")
	await _button(JOY_BUTTON_B)
	_check(not packs.is_open(0), "and B closes it")
	await _leave(g)
	# Two players: the second one's page turns with LB, and only theirs; no bar is lit under two screens.
	g = _game(424242, 2, false, [], {}, ["kbm", "pad"])
	await _frames(10)
	packs = g.packs
	await _key(KEY_TAB)
	await _button(JOY_BUTTON_LEFT_STICK)
	await _frames(10)
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	_check(packs.views[1].page == 1 and packs.views[0].page == 0, "two players: LB turns the second player's page only")
	_check(packs.plate(0).end.y <= 356.0 and packs.plate(1).end.y <= 356.0 and not packs.plate(0).intersects(packs.plate(1)), "(both plates on the screen, side by side)")
	_check(not packs.bar_lit(0) and not packs.bar_lit(1) and not packs.bar_reach(0) and not packs.to_bar(0, 3), "(with two players no bar is lit under the screens, and no cursor goes into it)")
	var tabs_ok := true
	for i in 2:
		for n in 2:
			tabs_ok = tabs_ok and packs.tab_rect(i, n).position.y >= 0.0 and packs.tab_rect(i, n).end.x <= packs.plate(i).end.x and packs.tab_rect(i, n).position.x >= packs.plate(i).position.x
	_check(tabs_ok, "(each has its two tabs over its own plate)")
	await _leave(g)


func pix_width(text: String) -> float:
	return Art.font(Art.TEXT).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x


func _two_screens() -> void:
	var g = _game(424242, 2, false, [], {}, ["kbm", "pad"])
	await _frames(10)
	var gear = g.gear
	var packs = g.packs
	g.tools.bag_of(0).add("thorn_charm", 1)
	g.tools.bag_of(1).add("iron_bracer", 1)
	await _button(JOY_BUTTON_LEFT_STICK)
	_check(packs.is_open(1) and not packs.is_open(0) and paused, "two players: a click of the left stick opens the second player's own inventory")
	_check(packs.plate(1).position.x > 320.0 and packs.plate(0).end.x < 320.0, "each on their own side of the screen")
	var silk := Art.font("Silkscreen-Regular")
	for pack in Bag.PACKS.size():
		Bag.LAB_PACK = pack
		for i in 2:
			var wide_now: float = silk.get_string_size(packs.title_of(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + silk.get_string_size("96 / 48", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			_check(packs.title_of(i).begins_with("P%d " % (i + 1)) and wide_now + 6.0 <= PackScreen.SLOT * 6.0, "\"%s\" and its count fit over the slots" % packs.title_of(i))
	Bag.LAB_PACK = 0
	_check(not packs.plate(0).intersects(packs.plate(1)), "(side by side, not over each other)")
	await _frames(10)
	await _key(KEY_D)
	_check(packs.views[1].slot == 0 and packs.views[0].slot == 0, "the first player's keys do nothing to the second player's screen")
	await _key(KEY_TAB)
	_check(packs.is_open(0) and packs.is_open(1) and paused, "the first player opens theirs beside it")
	await _frames(10)
	await _button(JOY_BUTTON_Y)
	_check(gear.has(1, "iron_bracer") and not gear.has(0, "iron_bracer"), "Y wears what the second player's cursor is on, in their own satchel")
	await _key(KEY_Q)
	_check(gear.has(0, "thorn_charm") and not gear.has(1, "thorn_charm"), "Q does the same for the first player")
	await _button(JOY_BUTTON_DPAD_RIGHT)
	_check(packs.views[1].slot == 1 and packs.views[0].slot == 0, "the pad's cross moves its own cursor only")
	await _button(JOY_BUTTON_B)
	_check(not packs.is_open(1) and packs.is_open(0) and paused, "B closes the second player's: the game still stands while the first is open")
	await _key(KEY_TAB)
	_check(not packs.any_open() and not paused, "and goes on when the last one closes")
	# The left stick's click is the inventory's here, not the lab's.
	await _frames(6)
	await _button(JOY_BUTTON_LEFT_STICK)
	_check(packs.is_open(1), "(the stick's click again: open)")
	await _frames(10)
	await _button(JOY_BUTTON_LEFT_STICK)
	await _frames(6)
	_check(not packs.any_open() and not paused and g.lab_screen != null and not g.lab_screen.is_open, "the stick's click closes it, and does not open the lab behind it")
	var hints := ["A: pick up     X: turn", "Y: wear or take off     B: close", "B: let go", "A: put down     X: turn"]
	var pix := Art.font(Art.TEXT)
	for line in hints:
		_check(pix.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= PackScreen.WIDE - PackScreen.PAD * 2.0, "(\"%s\" fits)" % line)
	await _leave(g)


# --- The lab ---------------------------------------------------------------------------------

func _lab() -> void:
	Lab.setup()
	for id in ["bag:LAB_PACK", "gear:LAB_SATCHEL", "gear:LAB_GIVE", "loot_plan:GIFT", "loot_plan:RICH_GIFT", "loot:ELITE_GIFT", "loot:GIFT_COINS", "folk:ACCESSORY_PRICE", "folk:SMOKE_SIGN",
			"accessories:THIMBLE_DODGE", "accessories:PEBBLE_WAIT", "accessories:PEBBLE_HEAL", "accessories:LOCKET_SHARE", "accessories:LUCKY_COINS", "accessories:PIN_SOFTEN", "accessories:PIN_REACH",
			"accessories:THORN_DAMAGE", "accessories:THORN_REACH", "accessories:BRACER_KNOCK", "accessories:SIEVE_CHANCE", "accessories:BANDOLIER_RUNES", "accessories:RATIONS_HEALTH"]:
		_check(Lab.by_id.has(id), "the lab has %s" % id)
	_check(Lab.PAGES.has("Inventory") and Lab.PAGE_NOTES.has("Inventory"), "on a page of its own")
	var g = _game(424242, 2)
	await _frames(5)
	var gear = g.gear
	Bag.LAB_PACK = 1
	Gear.LAB_SATCHEL = 1
	g.lab_changed()
	_check(g.tools.bag_of(0).cap() == 30 and g.tools.bag_of(1).cap() == 30, "the lab's backpack: everybody carries the Hide Pack (30 slots)")
	_check(gear.size_of(0) == Vector2i(3, 4) and gear.size_of(1) == Vector2i(3, 4), "the lab's satchel: everybody wears the Hide Satchel (3 by 4)")
	_check(int(g.tools.bag_of(0).pack) == 0 and int(gear.kits[0].satchel) == 0, "(the characters own none: nothing of the lab's is written into them)")
	Gear.LAB_GIVE = 1
	await _frames(40)
	var all := true
	for i in 2:
		for id in Accessories.ORDER:
			if _has(g, i, id) != 1:
				all = false
	_check(all, "the lab's switch: everybody has one of every accessory")
	await _frames(80)
	all = true
	for i in 2:
		for id in Accessories.ORDER:
			if _has(g, i, id) != 1:
				all = false
	_check(all, "(and no second ones while it stays on)")
	Gear.LAB_GIVE = 0
	await _leave(g)


# --- The smoke over the Roost, and Pip's portrait --------------------------------------------

func _smoke() -> void:
	var g = _game(424242, 1, true)
	await _frames(10)
	var folk = g.folk
	var p = g.players[0]
	p.unhurt = true
	_check(folk.has_roost() and folk.pip == 0 and folk.smoke != null and folk.smoking() and folk.smoke.visible, "while Pip is caged, smoke stands over the Roost")
	_check(folk.smoke.z_index > 40 and folk.smoke.position == folk.smoke_feet(), "(over everything on the land, rising from beside the cage)")
	# Version 59 (Darren: "actually have big smoke coming from the camp fire when u get to the location"): a thick
	# column of five strands from a bigger hearth, not one thread.
	var list: Array = folk.column(100.0)
	var per_strand := int(Folk.SMOKE_LIFE / Folk.COLUMN_EVERY)
	_check(list.size() > per_strand * 3 and list.size() <= per_strand * 5, "five strands of puffs, the side ones ragged: %d in the column" % list.size())
	var ordered := true
	var whole := true
	var top := 0.0
	var low_wide := 0.0
	var high_wide := 0.0
	var mirrored := 0
	for n in list.size():
		var at: Vector2 = list[n][0]
		if at != at.round():
			whole = false
		top = minf(top, at.y)
		if n > 0 and (list[n][0] as Vector2).y < (list[n - 1][0] as Vector2).y:
			ordered = false
		if n > 0 and int(list[n][1]) > int(list[n - 1][1]):
			ordered = false
		if bool(list[n][2]):
			mirrored += 1
	# (column() gives places in the pictures' own pixels: the old art's, or since version 134 the new puffs', 2.5 to an
	# old one; `up` turns the old art's numbers into them.)
	var up: float = Folk.UNIT / folk.smoke_px()
	var lows: Array = list.filter(func(q): return (q[0] as Vector2).y > -14.0 * up)
	var highs: Array = list.filter(func(q): return (q[0] as Vector2).y < -150.0 * up and (q[0] as Vector2).y > -170.0 * up)
	for group in [[lows, 0], [highs, 1]]:
		var xs: Array = (group[0] as Array).map(func(q): return (q[0] as Vector2).x)
		if not xs.is_empty():
			var w: float = float(xs.max()) - float(xs.min())
			if int(group[1]) == 0:
				low_wide = w
			else:
				high_wide = w
	_check(ordered, "the oldest and highest first, the newest and lowest drawn last")
	_check(mirrored > list.size() / 3 and mirrored < list.size() * 2 / 3, "about every other puff mirrored (%d of %d)" % [mirrored, list.size()])
	_check(whole, "always on whole pixels")
	_check(top < -240.0 * up and top > -260.0 * up, "the column climbs about 250 old art pixels, past the top of the screen (%d)" % int(-top / up))
	_check(low_wide <= 16.0 * up and high_wide >= 30.0 * up, "it widens as it rises: %d old pixels across at the fire, %d up high" % [int(low_wide / up), int(high_wide / up)])
	if folk.smoke_book().is_empty():
		_check(int(list[0][1]) == 3 and int(list[list.size() - 1][1]) == 0, "a puff opens out as it ages: fresh at the foot, breaking up at the top")
		_check(list.filter(func(q): return int(q[1]) == 2).size() > list.size() / 2, "most of the column is the art's wide puffs")
	else:
		# Version 134 (Darren: "The smoke needs updated at pips cage area", "Yep" to the light grey): the approved puffs.
		var last: int = (folk.smoke_book()["ages_at_s"] as Array).size() - 1
		_check(folk.new_look() and is_equal_approx(folk.smoke_px(), Art.NEW_PX), "the new look's smoke: one picture pixel to one window pixel, as Pip and the camp")
		_check(int(list[0][1]) == last and int(list[list.size() - 1][1]) == 0, "a puff opens out as it ages: fresh at the foot, the last, faded age at the top")
		_check(list.filter(func(q): return int(q[1]) >= 4).size() > list.size() / 2, "most of the column is the older, opened puffs")
		var shapes := {}
		for q in list:
			shapes[int(q[3])] = true
		_check(shapes.size() == 3, "the three shapes of puff take turns")
	if folk.new_look():
		_check(folk.fire != null and folk.fire.visible and folk.fires.is_empty() and folk.fire.anim == "burn", "the camp fire is the new look's one big fire (version 132)")
	else:
		_check(folk.fire != null and folk.fire.visible and folk.fires.size() == 2 and folk.fires.all(func(f): return f.visible), "the camp fire is a bigger hearth: three of the Art builder's fires together")
	var slow := true
	for step in 120:
		var a: Array = folk.column(50.0 + float(step) / 60.0)
		var b: Array = folk.column(50.0 + float(step + 1) / 60.0)
		for q in b:
			if (q[0] as Vector2).y > -4.0:
				continue          # (a puff just made)
			var near := false
			for o in a:
				var d: Vector2 = (q[0] as Vector2) - (o[0] as Vector2)
				if absf(d.x) <= 2.0 and absf(d.y) <= 1.0:
					near = true
					break
			if not near:
				slow = false
	_check(slow, "small, slow movement: from one tick to the next no puff moves more than a pixel up")
	# The far-off plume at the screen's edge: off since version 69 (Darren, 28 November: "take the smoke signal indicator
	# off the game and only have it on the map"); the lab can put it back, and how it works is checked with it there.
	_check(int(Folk.SMOKE_SIGN) == 0 and folk.smoke_sign().is_empty(), "no plume stands at the screen's edge: the smoke is on the map only")
	_check(str(folk.quests()[0]["text"]).begins_with("Follow the smoke"), "and the quest still says to follow the smoke (on the map, and at the Roost)")
	Folk.SMOKE_SIGN = 5
	var sign: Array = folk.smoke_sign()
	var to: Vector2 = folk.smoke_feet() - p.global_position
	_check(to.length() > 1500.0, "(the Roost is a long way from where you start: %d tiles)" % int(to.length() / TILE))
	_check(sign.size() == 1 and Rect2(18, 40, 604, 300).grow(1.0).has_point(sign[0]), "far from the Roost a small plume stands at the edge of the screen")
	if sign.size() == 1:
		var at: Vector2 = sign[0]
		_check(at.x < 20.0 or at.x > 620.0 or at.y < 50.0 or at.y > 336.0, "right at the edge (%s)" % str(at))
		_check((at - Vector2(320, 180)).normalized().dot(to.normalized()) > 0.7, "on the Roost's side")
		_check(folk.hud_corners().all(func(r): return not Rect2(at.x - 9.0, at.y - folk.sign_height() + 4.0, 18.0, folk.sign_height() + 12.0).intersects(r)), "clear of the bars, the quests and the belts")
	_check(folk.puffs(folk.clock, float(int(Folk.SMOKE_SIGN))).size() == int(Folk.SMOKE_SIGN), "(%d puffs tall)" % int(Folk.SMOKE_SIGN))
	# Nobody is lost in it.
	var start: Vector2 = p.global_position
	_put(g, p, folk.smoke_feet() + Vector2(-20.0, -120.0))
	await _frames(60)
	_check(folk.in_smoke(p.global_position) and folk.smoke.modulate.a < 0.5, "standing in the column, it thins so you can see yourself (%.2f)" % folk.smoke.modulate.a)
	_put(g, p, folk.smoke_feet() + Vector2(260.0, 120.0))
	await _frames(60)
	_check(not folk.in_smoke(p.global_position) and folk.smoke.modulate.a > 0.99, "and it thickens again once you step out")
	# The smoke on the maps (version 59; Darren: "the smoke signal should show on the map not just floating there").
	var charts = g.charts
	_check(charts.smoke_tile() == folk.smoke_feet() / 32.0, "while Pip is caged, the maps know where the smoke rises")
	var st: Vector2 = charts.smoke_tile()
	charts.explored.fill(0)
	charts.reveal(Vector2(charts.map.mouth) * 32.0)
	_check(not charts.shows(int(st.x), int(st.y)) and charts.shown_tiles().has_point(st), "the whole map takes the smoke in even where nobody has been")
	var lay: Array = charts.layout()
	var named: Array = charts.name_spots(lay[0], lay[1], lay[2]).filter(func(n): return str(n["text"]) == "Smoke")
	_check(named.size() == 1, "with the word \"Smoke\" by it, until the Roost has been seen")
	if named.size() == 1:
		var mark: Vector2 = (lay[0] as Rect2).position + (st - (lay[1] as Rect2).position) * float(lay[2])
		_check((named[0]["rect"] as Rect2).position.y >= mark.round().y + 4.0, "and a few pixels clear of the mark's spark (the word's top at %.0f, the spark at %.0f; the Overseer, version 59)" % [(named[0]["rect"] as Rect2).position.y, mark.round().y])
	# Once the Roost is seen its name takes the word's place, as clear of the mark (the Overseer, version 62).
	charts.reveal(folk.smoke_feet())
	lay = charts.layout()
	var roost_name: Array = charts.name_spots(lay[0], lay[1], lay[2]).filter(func(n): return str(n["text"]) == "Slinger Roost")
	var words: Array = charts.name_spots(lay[0], lay[1], lay[2]).filter(func(n): return str(n["text"]) == "Smoke")
	_check(charts.shows(int(st.x), int(st.y)) and roost_name.size() == 1 and words.is_empty(), "once the Roost has been seen its name is by the smoke, not the word \"Smoke\"")
	if roost_name.size() == 1:
		var mark: Vector2 = ((lay[0] as Rect2).position + (st - (lay[1] as Rect2).position) * float(lay[2])).round()
		var r: Rect2 = roost_name[0]["rect"]
		_check(r.position.y >= mark.y + 4.0 and not r.intersects(Rect2(mark + Vector2(-4, -17), Vector2(8, 19))), "and \"Slinger Roost\" is as clear of the mark as the word was (its top at %.0f, the spark at %.0f; the Overseer, version 62)" % [r.position.y, mark.y])
	charts.explored.fill(0)
	charts.reveal(Vector2(charts.map.mouth) * 32.0)
	_put(g, p, start)
	await _frames(2)
	# At the Roost the real smoke is in sight: no far-off plume.
	g.foes.on = false
	_put(g, p, folk.pip_landing() + Vector2(0, 60))
	await _frames(6)
	_check(folk.smoke_sign().is_empty(), "with the Roost on the screen there is only its own smoke")
	_put(g, p, folk.smoke_feet() - Vector2(0, 360.0 + 160.0))
	await _frames(6)
	_check(folk.smoke_sign().is_empty(), "(nor from above it, while the top of the plume is still on the screen)")
	_put(g, p, folk.smoke_feet() + Vector2(0, 360.0 + 160.0))
	await _frames(6)
	_check(folk.smoke_sign().size() == 1 and (folk.smoke_sign()[0] as Vector2).y < 60.0, "from below, with the Roost just off the top of the screen, the far-off plume is at the top")
	# Wherever the Roost lies from the squad, the plume is clear of what sits in the corners.
	var clear := true
	for turn in 72:
		_put(g, p, folk.smoke_feet() + Vector2.from_angle(float(turn) * TAU / 72.0) * 3000.0)
		var where: Array = folk.smoke_sign()
		if where.size() != 1:
			clear = false
			continue
		var w: Vector2 = where[0]
		if not Rect2(8, 8, 624, 344).has_point(w) or not Rect2(8, 8, 624, 344).has_point(w - Vector2(0, folk.sign_height() - 8.0)):
			clear = false
		for r: Rect2 in folk.hud_corners():
			if Rect2(w.x - 9.0, w.y - folk.sign_height() + 4.0, 18.0, folk.sign_height() + 12.0).intersects(r):
				clear = false
	_check(clear, "from every side the far-off plume is on the screen and clear of the bars, the quests and the belts")
	# Since version 52: beside the belts and the swing path it stands above their band, never level with it.
	var above_band := true
	for turn in 72:
		_put(g, p, folk.smoke_feet() + Vector2.from_angle(float(turn) * TAU / 72.0) * 3000.0)
		var where: Array = folk.smoke_sign()
		if where.size() != 1:
			continue
		var w: Vector2 = where[0]
		for r: Rect2 in folk.hud_corners():
			if r.get_center().y > Folk.SIZE.y * 0.5 and w.x + 12.0 > r.position.x - 16.0 and w.x - 12.0 < r.end.x + 16.0 and w.y + 18.0 >= r.position.y:
				above_band = false
	_check(above_band, "beside the belts and the swing path the far-off plume stands above them, not level with them")
	_put(g, p, folk.pip_landing() + Vector2(0, 22))
	await _frames(6)
	# The cage broken: the fire dies.
	for n in int(Folk.CAGE_BLOWS):
		folk.strike_cage(0)
	_check(folk.pip == 1 and is_equal_approx(folk.smoke_until, folk.clock), "the cage broken: no new smoke")
	var still: int = folk.column(folk.clock + 5.0, folk.smoke_until).size()
	_check(folk.smoking() and still > 0 and still < folk.column(folk.clock, folk.smoke_until).size(), "what is in the air drifts up and away")
	_check(folk.column(folk.clock + Folk.SMOKE_LIFE + 1.0, folk.smoke_until).is_empty(), "and then there is none")
	_check(folk.smoke_sign().is_empty(), "(and no far-off plume: Pip is out)")
	await _frames(2)
	if folk.new_look():
		_check(folk.fire.visible, "the new look's camp fire burns on: only the tall smoke stops (version 132)")
	else:
		_check(not folk.fire.visible and folk.fires.all(func(f): return not f.visible), "the fire is left to die")
	_check(g.charts.smoke_tile() == Vector2.INF, "and the maps have no smoke on them")
	# Pip speaks with his face beside his words.
	await _wait(func(): return g.ui.talking(), 400)
	_check(g.ui.talking() and str(g.ui.portrait) == Folk.FACE, "Pip speaks with his portrait in the speech box")
	while g.ui.talking():
		await _press(p, "interact_pressed")
	folk.clock += Folk.SMOKE_LIFE + 1.0
	await _frames(3)
	_check(not folk.smoking() and not folk.smoke.visible, "(the smoke has gone)")
	Folk.SMOKE_SIGN = 0
	var world: Dictionary = g._world_now()
	await _leave(g)
	# A world where he was freed before: no smoke at all.
	g = _game(424242, 1, false, [], world)
	await _frames(5)
	_check(g.folk.pip >= 2 and not g.folk.smoking() and g.folk.smoke_sign().is_empty() and (g.folk.smoke == null or not g.folk.smoke.visible), "a world where Pip is free already has no smoke")
	await _leave(g)


# --- Pip's accessory ---------------------------------------------------------------------------

func _pips_ware() -> void:
	var g = _game(424242)
	await _frames(5)
	var folk = g.folk
	var shop = folk.shop
	var bag: Bag = g.tools.bag_of(0)
	var purse = g.loot.purses[0]
	var ware: String = folk.ware()
	_check(Accessories.POOL.has(ware), "Pip has one accessory for sale (%s)" % ware)
	_check(folk.ware() == ware, "(the same one each time you look)")
	g.levels.level += 1
	var next: String = folk.ware()
	_check(next != ware and Accessories.POOL.has(next), "it changes when the forge's level rises (%s)" % next)
	g.levels.level -= 1
	_check(shop.items() == ["tin_bar", "copper_bar", "potion", "scrap_helm", ware, "pack_hide", "satchel_hide", "wanderer_boots", "bottle", "blueprint_bronze"], "his stock has it, after the bars, the healing potion and the scrap helm, before the bronze blueprint (%s)" % str(shop.items()))
	_check(folk.price(ware) == int(Folk.ACCESSORY_PRICE) and folk.price("tin_bar") == int(Folk.TIN_PRICE), "(its price is the lab's)")
	folk.pip = 3
	folk.kept_open = true          # (his shop open without a room: tests/highlands_rooms.gd has the room)
	folk.found["room_asked"] = true
	folk._show()
	purse.coins = int(Folk.ACCESSORY_PRICE) - 1
	shop.open(0)
	shop.row = 4
	shop.confirm()
	_check(bag.count(ware) == 0 and shop.note == "That is %d coins. You have %d." % [int(Folk.ACCESSORY_PRICE), int(Folk.ACCESSORY_PRICE) - 1], "too few coins: nothing (\"%s\")" % shop.note)
	purse.coins = int(Folk.ACCESSORY_PRICE) + 5
	shop.confirm()
	_check(bag.count(ware) == 1 and purse.coins == 5 and shop.note.begins_with("Bought the %s for %d coins." % [Accessories.name_of(ware), int(Folk.ACCESSORY_PRICE)]), "bought: it is in your inventory (\"%s\")" % shop.note)
	_check(is_equal_approx(g.gear.kits[0].nudged, g.gear.clock), "(and the screen will say which button opens it)")
	purse.coins = 100
	shop.confirm()
	_check(bag.count(ware) == 1 and purse.coins == 100 and shop.note == "You have one. A second would do nothing more.", "he will not sell you a second (\"%s\")" % shop.note)
	# Scrap armour (version 71): the first piece you have not got, one at a time.
	shop.row = 3
	shop.confirm()
	_check(bag.count("scrap_helm") == 1 and purse.coins == 100 - int(Armour.PRICE["scrap_helm"]) and shop.note == "Bought the scrap helm for %d coins." % int(Armour.PRICE["scrap_helm"]), "he sells the scrap helm (\"%s\")" % shop.note)
	_check(shop.items()[3] == "scrap_jerkin" and folk.price("scrap_jerkin") == int(Armour.PRICE["scrap_jerkin"]), "then the jerkin, in its place")
	_check(folk.buy(0, "scrap_helm") == "You have one. A second would do nothing more.", "(and not a second helm)")
	g.gear.put_on(0, "scrap_helm")
	_check(shop.items()[3] == "scrap_jerkin", "(worn, it still counts as yours)")
	bag.add("scrap_jerkin", 1)
	bag.add("scrap_boots", 1)
	_check(not shop.items().any(func(x): return Armour.has(str(x))) and shop.items().size() == 9, "with all three he sells no more armour (%s)" % str(shop.items()))
	var pix := Art.font(Art.TEXT)
	# What he says after a sale and what each thing is fit his card, whatever is picked (version 160: a paper tag beside
	# the cloth his wares lie on, where the foot of his plate was).
	var room: float = Shop.card_width()
	for id in Armour.ORDER + Accessories.POOL + ["tin_bar", "copper_bar", "potion", "blueprint_bronze"]:
		var item := str(id)
		var title: int = Plain.lines(shop.name_of(item), "bold", room).size()
		var said: int = Shop.lines_of(pix, shop.text_of(item), Art.TEXT_SIZE, room).size()
		var news: int = Shop.lines_of(pix, "Bought the %s for %d coins." % [shop.name_of(item).to_lower(), 9999], Art.TEXT_SIZE, room).size()
		var asked: int = Plain.lines(shop.price_words(item), "text", room * 0.6).size()
		_check(66.0 + 13.0 * title + 12.0 * said + 4.0 + 12.0 * asked + 12.0 * news + 10.0 <= Shop.CARD.size.y, "(%s: its name, what it is, its price and the news of buying it fit his card: %d, %d, %d and %d lines)" % [shop.name_of(item), title, said, asked, news])
		_check(Crafted.name_lines(shop.name_of(item), "small", Shop.WARE.x - 4.0).all(func(one): return Plain.width(str(one), "small") <= Shop.WARE.x - 4.0), "(and its name fits its slip)")
	_check(Shop.lines_of(pix, "Pip teaches you bronze: the smelter mixes bronze bars now.", Art.TEXT_SIZE, room).size() <= 5, "(and the line for bronze)")
	for held in [false, true]:
		g.players[0].input.using_pad = held
		_check(Shop.FOOT.x + Plain.prompts_width(shop.prompts()) <= 640.0 - 16.0, "(the buttons' row fits: %s)" % ("a controller" if held else "keys"))
	g.players[0].input.using_pad = false
	for k in Shop.COLS * Shop.ROWS_MOST:
		_check(Shop.CLOTH.encloses(Shop.ware_rect(k)), "(slip %d lies on his cloth)" % (k + 1))
	_check(Shop.CLOTH.end.x <= Shop.CARD.position.x and Shop.COUNTER.end.y <= Shop.FOOT.y and Shop.SPEECH.end.y <= Shop.CLOTH.position.y - 18.0, "(the cloth, the card, his words and the buttons are clear of each other)")
	shop.close()
	await _leave(g)


# --- Saved -----------------------------------------------------------------------------------

func _saved() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game(0, 1, false, [who], where)
	await _frames(5)
	var gear = g.gear
	var bag: Bag = g.tools.bag_of(0)
	g.players[0].unhurt = true
	_put(g, g.players[0], gear.unexplored_from(g.players[0].global_position))
	await _frames(40)
	_put(g, g.players[0], g.map.spawn * TILE)
	bag.add("stone", 120)
	bag.add("thorn_charm", 1)
	bag.add("bandolier", 1)
	bag.add("iron_bracer", 1)
	_check(gear.wear(0, "bandolier", 0, 2, 1) and gear.wear(0, "iron_bracer", 1, 1, 0), "(two worn, one in the inventory)")
	bag.add("scrap_boots", 1)
	_check(gear.put_on(0, "scrap_boots"), "(scrap boots worn)")
	g.set_hands_empty(0, true)
	bag.pack = 1
	gear.kits[0].satchel = 1
	var bag_text := str(bag.data())
	var kit_text := str(gear.kit_data(0))
	var seen: int = gear.visited.size()
	var written: int = g.saves_written
	g.packs.open(0)
	await _idle(3)
	g.packs.close(0)
	_check(g.saves_written > written, "closing the inventory saves the character")
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	var on_disk := Save.read(Save.WORLDS, str(where["id"]))
	_check(me.get("bag") is Array and int(me.get("pack", -1)) == 1 and int(me.get("satchel", -1)) == 1 and me.get("worn") is Array and (me["worn"] as Array).size() == 2, "the character's file holds its inventory, its backpack, its satchel and what is worn (%s)" % str(me.get("worn")))
	_check(on_disk.get("visited") is Array and (on_disk["visited"] as Array).size() == seen and seen > 0, "the world's file holds where the squad has been")
	_check(me.get("armour") is Dictionary and str(me["armour"].get("legs", "")) == "scrap_boots" and not me["armour"].has("feet") and bool(me.get("bare", false)), "and the armour worn, and that the weapon is taken off (%s)" % str(me.get("armour")))
	_check(SavePick.accessory_count(me) == 3 and SavePick.bag_counts(me).any(func(part): return str(part[0]) == "stone" and int(part[1]) == 120), "the pick screen counts its accessories (3) beside its materials")
	await _leave(g)
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	gear = g.gear
	bag = g.tools.bag_of(0)
	_check(str(bag.data()) == bag_text and int(bag.pack) == 1 and bag.cap() == 30, "played again: the inventory and the backpack are as they were")
	_check(str(gear.kit_data(0)) == kit_text and gear.size_of(0) == Vector2i(3, 4) and gear.has(0, "bandolier") and gear.has(0, "iron_bracer"), "and so are the satchel and what is worn in it, working")
	_check(gear.worn_in(0, "legs") == "scrap_boots" and gear.defence(0) == Armour.defence_of("scrap_boots") and g.hands_empty(0) and not g.players[0].armed(), "and the leg guards, and the empty hands")
	# (Version 115: the new look's bodies have no worn pictures yet, a known gap; the old crew's still do.)
	var drawn_on: bool = g.players[0]._new_body() or g.players[0].worn_texture("legs") != null
	_check(g.players[0].worn_look == {"legs": "scrap"} and drawn_on, "(and they are drawn on the character: %s)" % str(g.players[0].worn_look))
	var me_p = g.players[0]
	var after_rim: bool = me_p.worn_layers.size() == 3 and me_p.worn_rims.size() == 3
	for k in me_p.worn_layers.size():
		after_rim = after_rim and me_p.worn_layers[k].get_index() > me_p.rim.get_index() and me_p.worn_rims[k].get_index() == me_p.worn_layers[k].get_index() + 1 and me_p.worn_rims[k].material != null and me_p.worn_layers[k].material == null
	_check(after_rim and me_p.WORN_ORDER == ["legs", "body", "head"], "the worn layers are drawn over the body's lit rim: legs, body, head, each with its own unshaded rim after it")
	var strips_found := true
	for strip in (Art.json("body/crew_a.json")["strips"] as Dictionary).keys() + ["down"]:
		strips_found = strips_found and me_p.worn_row(str(strip)) >= 0
	_check(strips_found, "(every body strip, and the knocked-out one, has its row in the worn sheets)")
	_check(gear.visited.size() >= seen and not g.relaid, "and where the squad has been (the land is not laid out again)")
	written = g.saves_written
	g.save_now()
	_check(g.saves_written == written, "nothing is written again while nothing has changed")
	# A character saved before version 95 wore its boots on its feet: they are leg armour now, worn on the legs.
	gear.set_kit_data(0, {"armour": {"head": "tin_helm", "feet": "tin_boots"}})
	_check(gear.worn_in(0, "legs") == "tin_boots" and gear.worn_in(0, "head") == "tin_helm" and gear.worn_in(0, "body") == "" and not gear.kits[0].armour.has("feet"), "an older save's boots on the feet come back as leg plates on the legs (%s)" % str(gear.kits[0].armour))
	_check(g.players[0].worn_look == {"head": "tin", "legs": "tin"}, "(and the character wears them: %s)" % str(g.players[0].worn_look))
	await _leave(g)
	# A character from before version 47: a materials bag of 20 stacks and nothing else.
	var old_me := Save.read(Save.CHARACTERS, str(who["id"]))
	for key in ["pack", "satchel", "worn"]:
		old_me.erase(key)
	var stacks: Array = []
	for n in 20:
		stacks.append([Bag.ORDER[n % 6], 99])      # (the six materials there were then)
	old_me["bag"] = stacks
	var old_world := Save.read(Save.WORLDS, str(where["id"]))
	old_world.erase("visited")
	g = _game(0, 1, false, [old_me], old_world)
	await _frames(5)
	bag = g.tools.bag_of(0)
	_check(bag.slots.size() == 20 and bag.count("stone") == 99 * 4 and bag.cap() == 24 and bag.room("thorn_charm") == 4, "a character saved before version 47 keeps its whole materials bag, with four slots to spare")
	_check(int(bag.pack) == 0 and g.gear.size_of(0) == Vector2i(3, 3) and g.gear.kits[0].worn.is_empty() and not g.relaid, "and starts with no backpack and an empty first satchel (the land is not laid out again)")
	await _leave(g)
	# A save that holds what cannot be.
	var odd := Save.read(Save.CHARACTERS, str(who["id"]))
	odd["bag"] = [["stone", 10]]
	odd["pack"] = 99
	odd["satchel"] = -3
	odd["worn"] = [["bandolier", 0, 0, 0], ["iron_bracer", 0, 1, 0], ["field_rations", 2, 2, 0], ["crown_of_kings", 1, 0, 0], ["thorn_charm", 1, 0], "x", ["tinkers_thimble", 2, 0, 7]]
	g = _game(0, 1, false, [odd], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	gear = g.gear
	bag = g.tools.bag_of(0)
	_check(int(bag.pack) == Bag.PACKS.size() - 1 and int(gear.kits[0].satchel) == 0, "a save that makes no sense: the backpack and satchel are ones there are")
	_check(gear.has(0, "bandolier") and gear.has(0, "tinkers_thimble") and gear.kits[0].worn.size() == 2 and int(gear.kits[0].worn[1]["rot"]) == 0, "what fits where the save says is worn")
	_check(bag.count("iron_bracer") == 1 and bag.count("field_rations") == 1, "what lies on another piece or over the edge is in the inventory, not lost")
	_check(bag.count("crown_of_kings") == 0 and bag.count("thorn_charm") == 0, "(and what this game does not know, or cannot read, is left out)")
	await _leave(g)
	Save.root = old_root


# --- Pictures --------------------------------------------------------------------------------

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


## Frames while the game stands still (a screen is up): the pictures still have to be drawn.
func _idle(n: int) -> void:
	for i in n:
		await process_frame


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var g = _game(shot_seed, 1, true)
	await _frames(10)
	var gear = g.gear
	var packs = g.packs
	var folk = g.folk
	var loot = g.loot
	var p = g.players[0]
	var bag: Bag = g.tools.bag_of(0)
	p.unhurt = true
	g.land.settle()
	await _frames(60)
	# The far-off smoke, and the quest that says to follow it.
	await _snap("01_far_off_smoke_shows_the_way")
	# The first chest: an accessory.
	var k := _kind(g, "first")
	var chest: Dictionary = loot.chests[k]["plan"]
	_put(g, p, (chest["foot"] as Vector2) * 2.0 + Vector2(-40, 26))
	g.land.settle()
	await _frames(20)
	loot.open(k, 0)
	loot.take_all(k, 0, true)
	await _frames(70)
	await _snap("02_an_accessory_found")
	await _frames(60)
	await _snap("03_which_button_opens_the_inventory")
	# The inventory.
	bag.add("stone", 130)
	bag.add("wood", 40)
	bag.add("tin_ore", 12)
	bag.add("copper_ore", 7)
	bag.add("copper_bar", 2)
	for id in ["tinkers_thimble", "bandolier", "field_rations", "prospectors_sieve", "wayfinders_compass"]:
		if bag.count(id) == 0:
			bag.add(id, 1)
	await _frames(500)
	packs.open(0)
	await _idle(20)
	await _snap("04_the_inventory")
	var v = packs.views[0]
	v.slot = packs._first_slot_of(0, "bandolier")
	await _idle(6)
	await _snap("05_an_accessory_in_the_inventory_does_nothing")
	packs.press(0)
	await _idle(6)
	await _snap("06_picked_up_over_the_satchel")
	packs.press(0)
	await _idle(6)
	await _snap("07_worn_and_in_use")
	v.side = 0
	v.slot = packs._first_slot_of(0, "field_rations")
	packs.press(0)
	v.cell = Vector2i(0, 1)
	v.held["rot"] = 0
	await _idle(6)
	await _snap("08_it_does_not_fit_there")
	packs.press(0)
	await _idle(6)
	await _snap("09_it_does_not_fit_there_said")
	packs.turn(0)
	v.cell = Vector2i(1, 0)
	await _idle(6)
	await _snap("10_turned_it_fits")
	packs.press(0)
	v.side = 0
	v.slot = packs._first_slot_of(0, "wayfinders_compass")
	packs.quick(0)
	v.slot = packs._first_slot_of(0, "tinkers_thimble")
	packs.quick(0)
	v.side = 1
	v.cell = Vector2i(0, 2)
	packs.press(0)
	packs.turn(0)
	v.cell = Vector2i(0, 2)
	await _idle(6)
	await _snap("11_a_worn_piece_picked_up_and_turned")
	packs.back(0)
	v.side = 0
	v.slot = 0
	await _idle(6)
	await _snap("12_materials_cannot_be_worn")
	packs.press(0)
	await _idle(6)
	await _snap("13_materials_cannot_be_worn_said")
	packs.close(0)
	await _frames(30)
	# The compass's arrow.
	await _frames(40)
	await _snap("14_the_compass_points_to_somewhere_new")
	# Bigger: the Hide Pack and Hide Satchel; the largest of both.
	Bag.LAB_PACK = 1
	Gear.LAB_SATCHEL = 1
	packs.open(0)
	await _idle(12)
	await _snap("15_hide_pack_and_hide_satchel")
	Bag.LAB_PACK = 3
	Gear.LAB_SATCHEL = 3
	Gear.LAB_GIVE = 1
	packs.close(0)
	await _frames(40)
	Gear.LAB_GIVE = 0
	for id in ["dowsing_rod", "banner_pin", "iron_bracer", "thorn_charm", "lucky_copper"]:
		var fit: Array = gear.first_fit(0, id)
		if not fit.is_empty():
			gear.wear(0, id, fit[0], fit[1], fit[2])
	packs.open(0)
	v.side = 1
	v.cell = Vector2i(3, 3)
	await _idle(12)
	await _snap("16_the_largest_pack_and_satchel")
	# Taken off again: what no longer fits is kept past the last slot.
	bag.add("stone", bag.room("stone"))
	Bag.LAB_PACK = 0
	Gear.LAB_SATCHEL = 0
	packs.close(0)
	await _frames(4)
	packs.open(0)
	v.side = 0
	v.slot = 26
	await _idle(12)
	await _snap("17_made_smaller_nothing_is_lost")
	packs.close(0)
	bag.take("stone", bag.count("stone"))
	await _frames(10)
	# The smoke over the Roost.
	var group := int(folk.plan["roost"]["group"])
	_put(g, p, folk.pip_landing() + Vector2(-60, 120))
	g.land.settle()
	await _frames(120)
	await _snap("18_smoke_over_the_roost")
	_put(g, p, folk.pip_landing() + Vector2(-60, 330))
	g.land.settle()
	await _frames(60)
	await _snap("19_the_top_of_the_plume_from_below")
	_put(g, p, folk.pip_landing() + Vector2(700, 500))
	g.land.settle()
	await _frames(60)
	await _snap("20_just_out_of_sight_the_far_off_smoke")
	if g.foes.packs.has(group):
		for e in g.foes.packs[group].members.duplicate():
			e.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		g.foes.packs[group].alert = false
	g.foes.on = false
	_put(g, p, folk.pip_landing() + Vector2(0, 22))
	await _frames(100)
	for n in int(Folk.CAGE_BLOWS):
		folk.strike_cage(0)
		await _frames(20)
	await _wait(func(): return g.ui.talking(), 400)
	await _frames(30)
	await _snap("21_pip_speaks_with_his_portrait")
	while g.ui.talking():
		await _press(p, "interact_pressed")
	await _frames(240)
	await _snap("22_the_smoke_thins_once_he_is_free")
	# Pip's shop, with his accessory.
	folk.pip = 3
	folk.kept_open = true          # (his shop open without a room: tests/highlands_rooms.gd has the room)
	folk.found["room_asked"] = true
	folk._show()
	_put(g, p, folk.pip_home() + Vector2(0, 28))
	g.land.settle()
	await _frames(30)
	loot.purses[0].coins = 55
	bag.take(folk.ware(), bag.count(folk.ware()))
	for n in gear.kits[0].worn.size():
		if gear.kits[0].worn[n]["id"] == folk.ware():
			gear.stow(0, n)
			bag.take(folk.ware(), 1)
			break
	folk.shop.open(0)
	folk.shop.row = folk.shop.items().find(folk.ware())
	await _idle(12)
	await _snap("23_pips_accessory")
	folk.shop.confirm()
	await _idle(8)
	await _snap("24_bought")
	folk.shop.confirm()
	await _idle(8)
	await _snap("25_he_will_not_sell_a_second")
	folk.shop.close()
	await _leave(g)
	# Two players.
	g = _game(shot_seed, 2)
	await _frames(20)
	g.land.settle()
	for i in 2:
		g.tools.bag_of(i).add("stone", 60 + 80 * i)
		g.tools.bag_of(i).add("tin_bar", 4)
		for id in (["bandolier", "lucky_copper", "thorn_charm"] if i == 0 else ["field_rations", "iron_bracer", "banner_pin", "hearthstone_pebble"]):
			g.tools.bag_of(i).add(id, 1)
	_wear(g, 0, "thorn_charm")
	_wear(g, 1, "field_rations")
	_wear(g, 1, "banner_pin")
	g.tools.bag_of(0).take("thorn_charm", 1)
	g.tools.bag_of(1).take("field_rations", 1)
	g.tools.bag_of(1).take("banner_pin", 1)
	g.gear.nudge(0)
	g.gear.nudge(1)
	await _frames(30)
	await _snap("26_two_players_the_button_for_each")
	g.packs.open(0)
	await _idle(10)
	await _snap("27_two_players_one_inventory_open")
	g.packs.open(1)
	g.packs.views[1].slot = 2
	g.packs.press(1)
	g.packs.views[0].side = 1
	g.packs.views[0].cell = Vector2i(0, 0)
	await _idle(10)
	await _snap("28_two_players_both_open")
	g.packs.close_all()
	await _leave(g)
