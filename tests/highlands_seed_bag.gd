extends SceneTree
## Checks for Pip's seed bag (version 182; seed_bag.gd, bag.gd `seed_bag`, ui/seed_page.gd): what opens it, buying it, every road a
## seed comes in by with a full inventory, sowing out of it, its screen by controller, keyboard and mouse, chests and dropping, two
## players of whom one has it, and that it is saved and a character from before it opens unchanged.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_seed_bag.gd [-- only=holds|sells|roads|screen|chest|friend|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const SeedBag := preload("res://scripts/highlands/seed_bag.gd")
const SeedPage := preload("res://scripts/ui/seed_page.gd")
const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const T := 32.0
const FILL := ["stone", "wood", "tin_ore", "copper_ore", "tin_bar", "copper_bar", "bronze_bar", "iron_bar", "heather", "harebell", "yarrow", "thrift", "tormentil", "scabious",
	"eyebright", "hide_small", "hide_large", "gut", "goat_horn", "feather", "meat", "bone", "granite", "bottle"]
const DONE := ["asked", "done", "found", "grow", "grown"]

var fails := 0
var checks := 0
var only := ""
var g
var p
var bag


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_seed_bag_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	await _frames(2)
	for part in ["holds", "sells", "roads", "screen", "chest", "friend", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _open(save := {}, two := false, characters := []) -> void:
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")] if two else [PlayerInput.make("script")]
	g.world_seed = WORLD
	g.world_save = save
	if not characters.is_empty():
		g.characters = characters
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(4)
	p = g.players[0]
	bag = g.tools.bag_of(0)
	g.packs.allowed = true


func _shut() -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	g = null
	await _frames(2)


## Every slot taken, none of them by a seed.
func _fill(b, slots := FILL) -> void:
	for id in slots:
		b.add(id, 99)


## The herbalist of this world has said so much (as the save has her while her forest isn't up yet).
func _she_said(words: Array) -> void:
	g.biomes.all[0]["folk"] = {"herbalist": words}


func _pip_is_home() -> void:
	g.folk.smoke_word.told = true
	g.folk.pip = 3
	g.folk.kept_open = true


func _seeds_in_slots(b) -> int:
	return b.slots.filter(func(s): return Plants.is_seed(s[0])).size()


# --- The inventory's own sums -----------------------------------------------------------------------------------------------------

func _holds() -> void:
	var b := Bag.new()
	_check(b.add("harebell_seed", 120) == 120 and b.slots.size() == 2 and b.seed_data() == null and not b.keeps("harebell_seed"), "without the bag seeds lie in slots, a stack of 99 each, as ever")
	b.add("stone", 5)
	b.add("oak_sapling", 7)
	_check(b.get_seed_bag() == [["harebell_seed", 120], ["oak_sapling", 7]] and b.slots == [["stone", 5]] and b.seeds == {"harebell_seed": 120, "oak_sapling": 7}, "with it they move in, seeds and saplings, and their slots are free: %s" % [b.slots])
	_check(b.count("harebell_seed") == 120 and b.seeds_held() == 127 and b.has_held("oak_sapling") and b.listed() == ["stone", "harebell_seed", "oak_sapling"], "they count, and are listed, as if they lay in slots")
	_check(b.room("harebell_seed") == 999 - 120 and b.add("harebell_seed", 2000) == 879 and b.add("harebell_seed", 1) == 0 and b.count("harebell_seed") == 999, "it holds 999 of a kind, and says what it took")
	b.put_back("harebell_seed")
	_check(b.count("harebell_seed") == 1000 and b.slots.size() == 1 and b.room("harebell_seed") == 0, "what must never be lost goes in past that")
	_check(b.take("harebell_seed", 1000) and not b.seeds.has("harebell_seed") and not b.take("oak_sapling", 8) and b.count("oak_sapling") == 7, "out again to the last one; never more than there are")
	_check(b.seeds_listed() == ["oak_sapling"], "a kind you have none of is not in it")
	_fill(b, FILL.slice(1))
	_check(b.slots.size() == b.cap() and b.room("wood_sorrel") == 0 and b.room("thistle_seed") == 999 and b.add("thistle_seed", 3) == 3 and b.slots.size() == b.cap(), "a full inventory takes seeds, and nothing else")
	var twin = b.copy()
	_check(twin.slots == b.slots and twin.seeds == b.seeds and twin.take("thistle_seed", 3) and b.count("thistle_seed") == 3, "a copy of it is its own")
	var c := Bag.new()
	c.set_data([["stone", 3], ["yarrow_seed", 4]])
	c.set_seed_data({"yarrow_seed": 2.0, "stone": 9, "oak_sapling": -1, "made_up_seed": 5, "pine_sapling": "x"})
	_check(c.seeds == {"yarrow_seed": 6} and c.slots == [["stone", 3]], "a save is read with care, and seeds left in the slots by an older game go in: %s" % [c.seeds])
	c.set_seed_data(null)
	_check(not c.seed_bag and c.seeds.is_empty(), "no word of it, no bag")
	_check(Plants.SEEDS.all(func(id): return b.keeps(id)) and not b.keeps("foxglove") and SeedPage.rows() * Bag.COLS >= Plants.SEEDS.size(), "all %d kinds have a pocket" % Plants.SEEDS.size())
	for pic in ["seed_bag_open", "seed_bag_shut", "seed_bag_slack"]:
		_check(Art.texture("ui/satchel/%s.png" % pic) != null, "%s is drawn" % pic)
	_check(ItemArt.icon("seed_bag") != null and ItemArt.icon_used("seed_bag").size.x > 10.0, "so is the shop's")


# --- Pip sells it ----------------------------------------------------------------------------------------------------------------

func _sells() -> void:
	await _open()
	var folk = g.folk
	var shop = folk.shop
	_she_said(DONE)
	_check(not SeedBag.waits(folk) and SeedBag.aim(folk) == "", "while Pip has no shop nobody is sent to him")
	_pip_is_home()
	for words: Array in [[], ["asked", "done", "found"], ["asked", "done", "found", "grow"]]:
		_she_said(words)
		shop.open(0)
		_check(not ("seed_bag" in shop.items()) and SeedBag.quest(folk).is_empty() and folk.buy(0, "seed_bag") != "" and not bag.seed_bag, "the herbalist at %s: he does not show it, and nobody speaks of it" % [words])
		shop.close()
	_she_said(DONE)
	_check(Herbalist.GROWN[-1].contains("Pip") and Herbalist.GROWN[-1].contains("bag for seed"), "she says it herself: \"%s\"" % Herbalist.GROWN[-1])
	_check(folk.quests().any(func(q): return q["id"] == "seed_bag") and folk.aim() == SeedBag.AIM, "then the quests have it, and by your cave it is the goal: %s" % folk.aim())
	p.global_position += Vector2(3000, 0)
	_check(folk.aim() != SeedBag.AIM and folk.quests().any(func(q): return q["id"] == "seed_bag"), "far out on the moor the goal is what it was")
	p.global_position -= Vector2(3000, 0)
	# A full inventory with seeds in three of its slots.
	_fill(bag, FILL.slice(0, 20))
	bag.add("harebell_seed", 120)
	bag.add("oak_sapling", 4)
	bag.add("foxglove_seed", 2)
	_check(bag.slots.size() == 24 and bag.cap() == 24 and bag.room("wood_sorrel") == 0, "(a full inventory, seeds in four of its slots)")
	shop.open(0)
	_check("seed_bag" in shop.items() and folk.price("seed_bag") == SeedBag.PRICE and shop.price_words("seed_bag") == "60 coins" and shop.carries("seed_bag") < 0, "he sells it, for 60 coins")
	g.loot.purses[0].coins = 59
	_check(folk.buy(0, "seed_bag") == "That is 60 coins. You have 59." and not bag.seed_bag and g.loot.purses[0].coins == 59, "a coin short he says so, and nothing is taken")
	g.loot.purses[0].coins = 75
	g.tools.flies.clear()
	shop.row = shop.items().find("seed_bag")
	shop.confirm()
	await _frames(2)
	_check(bag.seed_bag and g.loot.purses[0].coins == 15 and bag.slots.size() == 20 and _seeds_in_slots(bag) == 0 and bag.seeds == {"harebell_seed": 120, "oak_sapling": 4, "foxglove_seed": 2}, "bought with a full inventory: the seeds are in it and four slots are free")
	_check(g.tools.flies.size() == 3, "each kind is seen to fly in (%d)" % g.tools.flies.size())
	_check(SeedBag.bought_words(folk, 0) == "Pip sews you the Seed bag. Your 126 seeds are in it.", "and he says so")
	_check(not ("seed_bag" in shop.items()) and folk.buy(0, "seed_bag") != "" and g.loot.purses[0].coins == 15, "once each: it leaves his stock")
	_check(SeedBag.quest(folk).is_empty() and folk.aim() != SeedBag.AIM, "and the lines that sent you are gone")
	shop.close()
	await _shut()


# --- Every road in, with no slot free ------------------------------------------------------------------------------------------------

## Each road brings a seed: [its name, what does it].
func _all_roads() -> Array:
	var at: Vector2 = p.global_position
	return [
		["won from the land", func(): g.tools.won(0, "harebell_seed", 1, at)],
		["picked from a bed", func(): g.farm._give(0, "harebell_seed", 1, at)],
		["found in a chest", func(): g.loot._hand(0, "harebell_seed", 1, at)],
		["walked over", func():
			g.loot.drops.drop("harebell_seed", 1, at, true)
			for d in g.loot.drops.lying:
				d["born"] = -9.0
			g.loot.drops.tick(0.01)],
		["given back by what was built", func():
			g.homes.back = {"harebell_seed": 1}
			g.homes.give_back()],
		["given by the herbalist", func(): bag.put_back("harebell_seed")]]


func _roads() -> void:
	await _open()
	_fill(bag)
	_check(bag.slots.size() == bag.cap(), "(no slot is free)")
	for road: Array in _all_roads().slice(0, 5):
		road[1].call()
		_check(bag.count("harebell_seed") == 0 and bag.slots.size() == 24, "without the bag, %s: there is no room, as ever" % road[0])
	for d in g.loot.drops.lying.duplicate():
		g.loot.drops._lift(d)
	bag.get_seed_bag()
	var n := 0
	for road: Array in _all_roads():
		road[1].call()
		n += 1
		_check(bag.count("harebell_seed") == n and bag.seeds.get("harebell_seed") == n and bag.slots.size() == 24, "with it, %s: it goes in, and takes no slot (%d)" % [road[0], bag.count("harebell_seed")])
	# A shop (the herbalist's own, her counter asks the same of the inventory).
	var her := Herbalist.new()
	her.tools = g.tools
	her.loot = g.loot
	her.kept = {"done": true, "grown": true}
	g.loot.purses[0].coins = 100
	_check(her.buy(0, "foxglove_seed") == "" and bag.seeds.get("foxglove_seed") == 1 and bag.slots.size() == 24 and her.buy(0, "sloe") == "Your inventory is full.", "bought: a seed goes in, a plant does not")
	her.free()
	# Sown out of it.
	var t := _field()
	g.farm.hoe(0, t)
	p.global_position = (Vector2(t) + Vector2(-0.5, 0.5)) * T
	await _frames(2)
	var k: int = g.tools.seed_in_hand(0, "foxglove_seed")
	_check(k >= 4 and g.tools.slot_of(0, g.tools.hands[0].slot) == "foxglove_seed", "a kind out of it is in the hand")
	_check(g.tools.seed_in_hand(0, "harebell_seed") == k and g.tools.hands[0].items.filter(func(id): return Plants.is_seed(str(id))) == ["harebell_seed"], "another takes the same slot of the bar: one for all the seeds")
	g.tools._turn_seed(0, 1)
	_check(g.tools.slot_of(0, k) == "foxglove_seed", "and turning goes through what is in it")
	p.input.stick_aim = Vector2.RIGHT
	await _frames(1)
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(2)
	p.input.attack_held = false
	await _frames(60)
	_check(g.farm.beds.get(t, {}).get("p") == "foxglove" and bag.count("foxglove_seed") == 0 and not bag.seeds.has("foxglove_seed"), "a press sows it, straight out of the bag")
	_check(g.tools.slot_of(0, k) == "harebell_seed", "the last one sown, the next kind there is takes its place")
	await _shut()


func _field() -> Vector2i:
	var c := Vector2i(p.global_position / T)
	for r in range(3, 50):
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if g.farm.why_hoe(Vector2i(x, y)) == "" and g.map.walkable(x - 1, y):
					return Vector2i(x, y)
	return LandMap.NOWHERE


# --- Its screen ----------------------------------------------------------------------------------------------------------------------

func _pad(button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(3)
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _click(at: Vector2) -> void:
	var s = g.packs
	s._point(0, at)
	s._click(0, MOUSE_BUTTON_LEFT, at)
	await _frames(2)


func _screen() -> void:
	await _open()
	g.players[0].input = PlayerInput.make("pad", 0)
	var s = g.packs
	var v = s.views[0]
	bag.add("stone", 5)
	bag.add("harebell_seed", 7)
	bag.add("foxglove_seed", 150)
	s.open(0)
	await _frames(12)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_RIGHT_STICK)
	_check(v.side == 0 and not v.seeds and not SeedPage.here(s, 0) and s.in_slot(0, 1)[0] == "harebell_seed", "without the bag there is nothing to go to")
	s.close(0)
	bag.get_seed_bag()
	s.open(0)
	await _frames(12)
	_check(SeedPage.here(s, 0) and not v.seeds and s.in_slot(0, 1).is_empty() and s.in_slot(0, 0) == ["stone", 5], "it opens on the inventory, where no seed has a slot")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(v.side == SeedPage.SIDE and s.foot_of(0)["name"] == "Seed bag" and s.foot_of(0)["state"] == "157 seeds in it" and not s.can_drop(0), "up from the top row: the bag, and how many are in it")
	_check(s.hints_of(0)[0] == "A: open", "what A does is said")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(v.side == 0 and v.slot == 0, "down again")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(v.side == 1 and v.cell == Vector2i.ZERO, "right of it the satchel")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(v.side == SeedPage.SIDE, "and up from there")
	await _pad(JOY_BUTTON_A)
	_check(v.seeds and v.side == 0 and s.in_slot(0, 0) == ["harebell_seed", 7] and s.in_slot(0, 1) == ["foxglove_seed", 150] and s.in_slot(0, 2).is_empty(), "A opens it: the kinds there are, and nothing of the rest")
	_check("in your hand" in str(s.hints_of(0)) and not ("torches" in str(s.hints_of(0))) and not ("bar" in str(s.hints_of(0))), "its buttons: %s" % [s.hints_of(0)])
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_check(g.tools.slot_of(0, g.tools.hands[0].slot) == "foxglove_seed" and v.seeds, "A on a kind: it is in the hand")
	await _pad(JOY_BUTTON_BACK)
	_check(bag.count("foxglove_seed") == 51 and g.loot.drops.lying.any(func(d): return d["item"] == "foxglove_seed" and int(d["n"]) == 99), "Select drops a stack of 99 of its 150")
	await _pad(JOY_BUTTON_B)
	_check(s.is_open(0) and not v.seeds and v.slot == 0, "B goes back to the inventory")
	await _pad(JOY_BUTTON_RIGHT_STICK)
	_check(v.seeds and not g.charts.is_open, "a click of the right stick opens it from anywhere, and no map")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(v.page == 1 and not v.seeds and not SeedPage.here(s, 0), "the Character page has no bag")
	s.close(0)
	# The keyboard and the mouse.
	g.players[0].input = PlayerInput.make("kbm", 0)
	s.open(0)
	await _frames(12)
	await _key(KEY_F)
	_check(v.seeds, "F opens it")
	await _key(KEY_ESCAPE)
	_check(not v.seeds and s.is_open(0), "Esc goes back")
	await _click(SeedPage.rect(s, 0).get_center())
	_check(v.seeds, "a click opens it")
	await _click(s.slot_rect(0, 0).get_center())
	_check(g.tools.slot_of(0, g.tools.hands[0].slot) == "harebell_seed", "a click on a kind: in the hand")
	await _click(SeedPage.rect(s, 0).get_center())
	_check(not v.seeds and v.side == 0, "and a click shuts it")
	# Nothing is under it, whatever the backpack and the satchel.
	for size in [[0, 0], [1, 1], [2, 2], [3, 3]]:
		bag.pack = size[0]
		g.gear.kits[0].satchel = size[1]
		var r := SeedPage.rect(s, 0).grow(2.0)
		var clear: bool = range(s._slots(0)).all(func(n): return not r.intersects(s.slot_rect(0, n))) and not r.intersects(s.cell_rect(0, Vector2i.ZERO)) and Rect2(4, 4, 632, 352).encloses(r)
		_check(clear, "it is clear of backpack %d and satchel %d, and of the screen's edge" % size)
	s.close(0)
	await _shut()


# --- Chests, and a friend --------------------------------------------------------------------------------------------------------------

func _chest() -> void:
	await _open()
	g.players[0].input = PlayerInput.make("pad", 0)
	var s = g.packs
	var v = s.views[0]
	_fill(bag)
	bag.get_seed_bag()
	bag.add("harebell_seed", 130)
	g.loot._store_at(_field())
	var k: int = g.loot.chests.size() - 1
	var inside: Array = g.loot.chests[k]["slots"]
	inside.append(["sloe_seed", 8])
	inside.append(["coal", 3])
	s.open_chest(0, k)
	await _frames(12)
	await _pad(JOY_BUTTON_A)
	_check(bag.seeds.get("sloe_seed") == 8 and bag.slots.size() == 24 and inside == [["coal", 3]], "out of a chest with no slot free: the seeds come, and go in the bag")
	await _pad(JOY_BUTTON_A)
	_check(inside == [["coal", 3]] and bag.count("coal") == 0, "(the coal does not)")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(v.side == SeedPage.SIDE, "up from the chest's top row: the seed bag")
	await _pad(JOY_BUTTON_A)
	_check(v.seeds and s.in_slot(0, 0) == ["harebell_seed", 130] and "put it in the chest" in str(s.hints_of(0)), "opened beside the chest")
	await _pad(JOY_BUTTON_A)
	_check(inside == [["coal", 3], ["harebell_seed", 99]] and bag.count("harebell_seed") == 31, "A puts a stack of a kind in the chest: %s" % [inside])
	await _pad(JOY_BUTTON_A)
	_check(inside[2] == ["harebell_seed", 31] and not bag.seeds.has("harebell_seed") and s.in_slot(0, 0) == ["sloe_seed", 8], "and then the rest, and the kind leaves the bag")
	for n in 17:
		inside.append(["stone", 99])
	await _pad(JOY_BUTTON_A)
	_check(bag.count("sloe_seed") == 8 and v.note == "The chest is full.", "a full chest says so, and nothing is lost")
	await _pad(JOY_BUTTON_Y)
	_check(bag.count("harebell_seed") == 130 and bag.slots.size() == 24 and inside.size() == 18, "take all: every seed comes, and no more")
	await _pad(JOY_BUTTON_B)
	_check(not v.seeds and s.in_chest(0), "B shuts the bag first ...")
	await _pad(JOY_BUTTON_B)
	_check(not s.is_open(0), "... and then the chest")
	# Whatever size of chest: the bag covers none of its pockets, nor the other's.
	for big in [false, true]:
		g.loot._store_at(_field() + Vector2i(0, 4), big)
		s.open_chest(0, g.loot.chests.size() - 1)
		var r := SeedPage.rect(s, 0)
		_check(range(s._grid(0).x * s._grid(0).y).all(func(n): return not r.intersects(s.chest_rect(0, n))) and range(s._slots(0)).all(func(n): return not r.intersects(s.slot_rect(0, n))) and r.position.y >= 8.0, "clear of %s chest's pockets" % ("a big oak" if big else "a wooden"))
		s.close(0)
	await _shut()


func _friend() -> void:
	await _open({}, true)
	var b2 = g.tools.bag_of(1)
	_she_said(DONE)
	_pip_is_home()
	g.loot.purses[1].coins = 100
	_check(SeedBag.waits(g.folk) and g.folk.buy(1, "seed_bag") == "" and not SeedBag.waits(g.folk), "one of two buys it, and nobody is sent any more")
	_check(b2.seed_bag and not bag.seed_bag and "seed_bag" in g.folk.Wares.offered(g.folk, 0), "it is theirs alone; the other may still buy one")
	b2.add("harebell_seed", 40)
	g.loot._store_at(_field())
	var k: int = g.loot.chests.size() - 1
	_check(g.loot.put_seeds_in(k, 1, "harebell_seed") == 40 and g.loot.take(k, 0, 0) == 40 and bag.slots == [["harebell_seed", 40]] and b2.seeds.is_empty(), "seeds handed over by a chest lie in the slots of whoever has no bag")
	_check(g.loot.put_in(k, 0, 0) == 40 and g.loot.take(k, 1, 0) == 40 and b2.seeds == {"harebell_seed": 40} and bag.slots.is_empty(), "and back, into the bag")
	_check(g.loot.put_seeds_in(k, 0, "harebell_seed") == 0, "(nobody puts in what they have not got)")
	# Dropped between the two: each has full slots, and they stand on it.
	_fill(bag)
	_fill(b2)
	for i in 2:
		g.players[i].global_position = p.global_position
	var n: int = g.loot.drops.let_go(1, "harebell_seed", 30)
	_check(n == 30 and b2.count("harebell_seed") == 10 and g.loot.drops.lying.size() == 1, "thirty are dropped, and stay where they fell")
	var it: Dictionary = g.loot.drops.lying[0]
	_check(not g.loot.drops.take(it, 0) and bag.count("harebell_seed") == 0 and g.loot.drops.lying.size() == 1, "the one without the bag and without a slot can't pick them up")
	_check(g.loot.drops.take(it, 1) and b2.count("harebell_seed") == 40 and b2.slots.size() == 24 and g.loot.drops.lying.is_empty(), "the one with it can")
	g.loot.drops.let_go(1, "harebell_seed", 30)
	bag.take("stone", 99)
	_check(g.loot.drops.take(g.loot.drops.lying[0], 0) and bag.slots.has(["harebell_seed", 30]), "with a slot free the other can too, into the slot")
	# Two at one screen: each their own.
	g.packs.open(0)
	g.packs.open(1)
	await _frames(3)
	_check(not SeedPage.here(g.packs, 0) and SeedPage.here(g.packs, 1) and g.packs.plate(1).encloses(SeedPage.rect(g.packs, 1)), "on one screen only the one who has it sees it")
	SeedPage.turn(g.packs, 1)
	await _frames(3)
	_check(g.packs.title_of(1) == "P2 SEED BAG" and g.packs.in_slot(1, 0) == ["harebell_seed", 10], "and opens it: %s" % [g.packs.in_slot(1, 0)])
	g.packs.close_all()
	await _shut()


# --- Saved ------------------------------------------------------------------------------------------------------------------------------

func _saved() -> void:
	await _open()
	bag.add("stone", 4)
	bag.add("yarrow_seed", 9)
	var old: Dictionary = JSON.parse_string(Save.text_of(g._character_now(0)))
	_check(not old.has("seed_bag"), "a character without it has no word of it in the save")
	bag.get_seed_bag()
	bag.add("pine_sapling", 3)
	g.tools.seed_in_hand(0, "pine_sapling")
	var new: Dictionary = JSON.parse_string(Save.text_of(g._character_now(0)))
	_check(str(new.get("seed_bag")) == str({"yarrow_seed": 9.0, "pine_sapling": 3.0}) or new.get("seed_bag") == {"yarrow_seed": 9.0, "pine_sapling": 3.0}, "one with it keeps what is in it: %s" % [new.get("seed_bag")])
	_check(SavePick.bag_counts(new).has(["yarrow_seed", 9]) and SavePick.bag_counts(new).has(["stone", 4]), "the list of characters counts it")
	await _shut()
	await _open({}, false, [old])
	_check(not bag.seed_bag and bag.slots == [["stone", 4], ["yarrow_seed", 9]], "a character from before it opens as it was, seeds in their slots")
	await _shut()
	await _open({}, false, [new])
	_check(bag.seed_bag and bag.slots == [["stone", 4]] and bag.seeds == {"yarrow_seed": 9, "pine_sapling": 3} and "pine_sapling" in g.tools.hands[0].items, "one with it opens with it, and the sapling on the bar is still there")
	_check(not SeedBag.unlocked(g.folk) and bag.add("yarrow_seed", 1) == 1 and bag.seeds["yarrow_seed"] == 10, "in a world where nobody has met the herbalist it works all the same")
	_check(str(g.net_state()).contains("pine_sapling"), "two computers compare what is in it")
	# The world knows her word from its save alone, and while her forest stands.
	await _shut()
