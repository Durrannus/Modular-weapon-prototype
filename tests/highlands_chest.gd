extends SceneTree
## An open chest (version 166). Darren, 26 December 2026: "opening chests uses old menu for transferring to inventory", then
## "game doesn't pause when u open chest I noticed it did, wouldn't work multiplayer". So: the chest in the satchel's look,
## every press of it by the mouse, and the land going on behind it: whoever has it open stands still and presses nothing in
## the game, everybody else and every enemy carries on, and a hit shuts it.
##
## godot --headless --path . --fixed-fps 60 -s tests/highlands_chest.gd
const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Net := preload("res://scripts/net/net.gd")
const Save := preload("res://scripts/save.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Make := preload("res://scripts/foes/make.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Presses := preload("res://tests/presses.gd")

var checks := 0
var failed := 0
var g
var packs
var loot
var hands: Presses


func _init() -> void:
	Save.root = "user://check_chest"
	hands = Presses.new(self)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	await _game([PlayerInput.make("any")])
	await _goes_on()
	await _drops_by_it()
	await _still()
	await _nothing_after()
	await _shut_by()
	await _waits()
	await _others_stop()
	await _game([PlayerInput.make("kbm"), PlayerInput.make("pad", 0)])
	await _beside_a_friend()
	print("an open chest: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


func _game(inputs: Array) -> void:
	if g != null:
		g.queue_free()
		await _ticks(3)
	g = Highlands.new()
	g.inputs.assign(inputs)
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _ticks(10)
	packs = g.packs
	loot = g.loot


## A found chest with these things in it, open on player i's screen, them standing by it.
func _open(what: Array, i := 0) -> int:
	var k := -1
	for n in loot.chests.size():
		if k < 0 and not loot.is_store(n) and not bool(loot.chests[n]["veiled"]) and not bool(loot.chests[n]["gone"]) and str(loot.chests[n]["plan"].get("kind", "")) != "hidden":
			k = n
	if int(loot.chests[k]["state"]) == 0:
		loot.open(k, i)
	loot.chests[k]["state"] = 2
	loot.chests[k]["show"] = -1
	loot.chests[k]["left"] = what.duplicate(true)
	g.players[i].global_position = loot.mouth_of(k) + Vector2(0, 30)
	await _ticks(20)
	packs.open_chest(i, k)
	await hands.frames(12)
	return k


## How many of a thing player i carries.
func _has(i: int, id: String) -> int:
	return g.tools.bag_of(i).count(id)


# --- Alone --------------------------------------------------------------------------------------

func _goes_on() -> void:
	print("THE GAME GOES ON BEHIND IT")
	var k := await _open([["tin_ore", 5], ["wood", 3]])
	var p = g.players[0]
	_check(packs.in_chest(0) and not paused, "a chest opened alone does not stop the game")
	_check(packs.chest_look(0) and not str(packs.sat_prompts(0)).contains("take all") and str(packs.sat_prompts(0)).contains("close"), "\"take all\" stands once, on its plate: %s" % str(packs.sat_prompts(0)))
	_check(is_equal_approx(Hud.belt_dark, packs.LIVE_DARK) and Hud.belt_dark < 0.7, "and the land behind it is less dark, so that you see who comes (%d%%)" % roundi(Hud.belt_dark * 100.0))
	var age: float = g.map.age
	var clock: float = loot.clock
	var day := LandLight.clock
	await _ticks(90)
	_check(g.map.age - age > 1.4 and loot.clock - clock > 1.4, "the world's time goes on (%.1f s of 1.5)" % (g.map.age - age))
	_check(LandLight.clock != day, "and the time of day")
	_check(packs.in_chest(0), "the chest is still open")
	var foe = Make.make("goblin")
	foe.position = p.global_position + Vector2(130, 10)
	g.world.add_child(foe)
	var was: Vector2 = foe.global_position
	var hp: float = p.hp
	for n in 900:
		if not packs.is_open(0):
			break
		await physics_frame
	_check(foe.global_position.distance_to(was) > 20.0, "an enemy goes about its business (it moved %d)" % int(foe.global_position.distance_to(was)))
	_check(p.hp < hp and not packs.is_open(0), "it strikes, and the blow shuts the chest (health %d of %d)" % [int(p.hp), int(hp)])
	foe.queue_free()
	p.hp = p.max_hp
	_check(loot.left_in(k, 0) == [["tin_ore", 5], ["wood", 3]], "what was in the chest is still there")
	await _ticks(60)


## Dropping out of your own inventory with a chest open (version 172, Darren: "abilkity to drop while looking in chest",
## "from inventory"): G, Select, the wheel's click, or a click on the word.
func _drops_by_it() -> void:
	print("DROPPING WHILE A CHEST IS OPEN")
	var bag = g.tools.bag_of(0)
	for button in ["key", "pad", "wheel"]:
		var k := await _open([["tin_ore", 5], ["wood", 3]])
		bag.add("goat_horn", 4)
		var v = packs.views[0]
		for n in bag.slots.size():
			if str(bag.slots[n][0]) == "goat_horn":
				v.slot = n
		v.side = 1
		v.cslot = 0
		_check(not packs.can_drop(0), "what lies in the chest is not dropped from it")
		v.side = 0
		_check(packs.can_drop(0) and str(packs.sat_prompts(0)).contains("drop"), "on your own side the buttons offer it: %s" % str(packs.sat_prompts(0)))
		if button == "key":
			await hands.tap(KEY_G)
		elif button == "pad":
			await hands.pad_tap(JOY_BUTTON_BACK)
		else:
			await hands.click(packs.slot_rect(0, v.slot).get_center(), MOUSE_BUTTON_MIDDLE)
		var lies: Array = loot.drops.lying.filter(func(l): return str(l["item"]) == "goat_horn")
		_check(_has(0, "goat_horn") == 0 and lies.size() == 1 and int(lies[0]["n"]) == 4, "%s: the stack is out of the bag and on the ground (%s)" % [button, str(v.note)])
		_check(packs.in_chest(0) and loot.left_in(k, 0) == [["tin_ore", 5], ["wood", 3]], "the chest stays open, and what is in it is as it was")
		if lies.size() == 1:
			var at: Vector2 = lies[0]["at"]
			_check(at.distance_to(loot.mouth_of(k)) > g.players[0].global_position.distance_to(loot.mouth_of(k)), "it lies on the side of you the chest is not on")
			loot.drops.take(lies[0], 0)
			_check(_has(0, "goat_horn") == 4, "and can be picked up again")
		bag.take("goat_horn", 4)
		packs.close(0)
		await _ticks(20)


func _still() -> void:
	print("WHOEVER HAS IT OPEN STANDS STILL")
	var p = g.players[0]
	loot.store_by_cave([["wood", 40], ["stone", 6]])      # (the base's chest: Q takes everything, and it does not shut by itself)
	var st: int = loot.chests.size() - 1
	p.global_position = loot.mouth_of(st) + Vector2(0, 30)
	await _ticks(30)
	packs.open_chest(0, st)
	await hands.frames(12)
	var at: Vector2 = p.global_position
	var aim: Vector2 = p.aim_dir
	var held: String = g.builds[0].weapon()
	var slot: int = g.tools.hands[0].slot
	var swung := false
	for code in [KEY_D, KEY_S, KEY_Q, KEY_R, KEY_C, KEY_B, KEY_M, KEY_L, KEY_3, KEY_F]:
		await hands.key(code, true)
		await _ticks(4)
		swung = swung or p.current_step >= 0 or p.dodge_timer > 0.0
		await hands.key(code, false)
		if not packs.is_open(0):
			_check(false, "(%s shut it)" % OS.get_keycode_string(code))
			return
	await hands.point(Vector2(40, 40))
	await hands.mouse(Vector2(40, 40), true)
	await _ticks(10)
	swung = swung or p.current_step >= 0
	await hands.mouse(Vector2(40, 40), false)
	_check(p.aim_dir.is_equal_approx(aim), "they do not turn after the mouse as it goes over the slots")
	await hands.stick(JOY_AXIS_LEFT_X, 1.0)
	await hands.stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(10)
	swung = swung or p.current_step >= 0 or p.dodge_timer > 0.0
	await hands.stick(JOY_AXIS_LEFT_X, 0.0)
	await hands.stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await hands.pad_tap(JOY_BUTTON_RIGHT_STICK)
	await _ticks(4)
	_check(p.global_position.distance_to(at) < 0.5, "they do not walk (keys and stick)")
	_check(not swung, "nor swing or dodge")
	_check(g.builds[0].weapon() == held and g.tools.hands[0].slot == slot, "the weapon and the tool in hand stay as they were (B, the wheel's keys, 3, a tap of the right stick)")
	_check(not g.charts.is_open and not g.lab_screen.is_open, "the map (M) and the lab (L) do not open over it")
	_check(Net.screen_up(self) and g.screen_open(), "the game knows a screen is up")
	_check(not g.charts._corner_shown() and not g.gear.panel.visible and g._covered(), "the small map, the compass and the \"press\" prompts are away")
	packs.close(0)
	await _ticks(4)
	_check(not Net.screen_up(self) and g.charts._corner_shown() and g.gear.panel.visible, "and back once it is shut")


## The press that shuts it does nothing else.
func _nothing_after() -> void:
	print("THE PRESS THAT SHUTS IT IS THAT PRESS ONLY")
	var p = g.players[0]
	for how in ["Esc", "Tab", "a click on \"close\"", "B", "Start", "E on the last thing"]:
		await _open([["tin_ore", 5]])
		p.need_release = false
		p.input.using_pad = how in ["B", "Start"]
		var close_at := Vector2.ZERO
		if how.begins_with("a click"):
			close_at = (packs.foot[-1][0] as Rect2).get_center()
		match how:
			"Esc": await hands.key(KEY_ESCAPE, true)
			"Tab": await hands.key(KEY_TAB, true)
			"B": await hands.pad(JOY_BUTTON_B, true)
			"Start": await hands.pad(JOY_BUTTON_START, true)
			"E on the last thing":
				await hands.tap(KEY_E)
				await _ticks(60)
			_:
				await hands.point(close_at)
				await hands.mouse(close_at, true)
		var did := ""
		for n in 25:
			await physics_frame
			if p.current_step >= 0 or p.queued:
				did = "a swing"
			elif p.dodge_timer > 0.0:
				did = "a dodge"
			elif g.pause_menu.is_open():
				did = "the pause menu"
			elif packs.any_open():
				did = "the screen again"
		_check(not packs.is_open(0) and did == "" and not paused, "%s shuts it and does nothing in the game (%s)" % [how, did if did != "" else "nothing"])
		match how:
			"Esc": await hands.key(KEY_ESCAPE, false)
			"Tab": await hands.key(KEY_TAB, false)
			"B": await hands.pad(JOY_BUTTON_B, false)
			"Start": await hands.pad(JOY_BUTTON_START, false)
			"E on the last thing": pass
			_: await hands.mouse(close_at, false)
		if g.pause_menu.is_open():
			g.pause_menu.resume()
	p.input.using_pad = false
	await _ticks(10)


## What takes them away from it, and nothing is lost or doubled.
func _shut_by() -> void:
	print("WHAT SHUTS IT")
	var p = g.players[0]
	for how in ["a hit", "a hit with something in hand", "falling", "being taken hold of"]:
		var had := _has(0, "tin_ore")
		var k := await _open([["tin_ore", 5], ["wood", 3]])
		if how.ends_with("in hand"):
			await hands.click(packs.chest_rect(0, 0).get_center())        # (the ore into the bag: the hit comes right behind it)
		match how:
			"falling":
				p.invuln = 0.0
				p.take_damage(9999.0)
			"being taken hold of": p.carry("grabbed", false, null)
			_:
				p.invuln = 0.0
				p.take_damage(3.0)
		await _ticks(3)
		_check(not packs.is_open(0) and not paused, "%s shuts it" % how)
		var in_chest := 0
		for slot in loot.left_in(k, 0):
			if str(slot[0]) == "tin_ore":
				in_chest += int(slot[1])
		_check(_has(0, "tin_ore") + in_chest == had + 5, "and nothing is lost or doubled (%d carried, %d in the chest, %d before)" % [_has(0, "tin_ore"), in_chest, had])
		_check((packs.views[0].held as Dictionary).is_empty() and packs.views[0].chest == -1, "nothing is left in hand")
		if how == "falling":
			for n in 600:
				if not p.is_down:
					break
				await physics_frame
		if how == "being taken hold of":
			p.carried = ""
		p.hp = p.max_hp
		await _ticks(40)
	# The base's chest, with a stack going in as the hit lands.
	loot.store_by_cave([["wood", 40]])
	var st: int = loot.chests.size() - 1
	g.tools.bag_of(0).add("stone", 7)
	p.global_position = loot.mouth_of(st) + Vector2(0, 30)
	await _ticks(20)
	packs.open_chest(0, st)
	await hands.frames(12)
	var slot := -1
	for n in g.tools.bag_of(0).slots.size():
		if str(g.tools.bag_of(0).slots[n][0]) == "stone":
			slot = n
	var stones := _has(0, "stone")
	await hands.point(packs.slot_rect(0, slot).get_center())
	p.invuln = 0.0
	p.take_damage(3.0)
	await hands.mouse(packs.slot_rect(0, slot).get_center(), true)       # (a click as the hit lands)
	await hands.mouse(packs.slot_rect(0, slot).get_center(), false)
	await _ticks(3)
	var stored := 0
	for s in loot.chests[st]["slots"]:
		if str(s[0]) == "stone":
			stored += int(s[1])
	_check(not packs.is_open(0) and _has(0, "stone") + stored == stones, "a hit as a stack goes into the base's chest: %d carried and %d in it, %d before" % [_has(0, "stone"), stored, stones])
	p.hp = p.max_hp


## What is said meanwhile waits until it can be read.
func _waits() -> void:
	print("WHAT IS SAID MEANWHILE WAITS")
	await _open([["tin_ore", 5]])
	loot.say("The ground shakes", 2.0)
	await _ticks(240)
	_check(Hud.belt_up and loot.clock < loot.said_until, "a line said while the bag stands over its place waits")
	g.folk.smith_queue = ["smith_memory"]
	g.folk._tick_smith()
	_check(not g.ui.busy() and g.folk.smith_queue.size() == 1, "the smith keeps what he has to say")
	packs.close(0)
	await _ticks(2)
	_check(not Hud.belt_up and loot.clock < loot.said_until, "the line is there once it is shut")
	await _ticks(150)
	_check(loot.clock >= loot.said_until, "and goes after its time")
	for n in 200:
		if not g.ui.busy():
			break
		g.ui.advance(true, 1.0)
		await physics_frame
	g.folk.smith_queue = []


## Every other screen still stops a game played alone.
func _others_stop() -> void:
	print("THE OTHER SCREENS")
	await _ticks(5)
	packs.open(0)
	_check(paused and packs.stops and Hud.belt_dark == 1.0, "the inventory by itself still stops the game, as dark as it was")
	packs.close(0)
	_check(not paused and not packs.stops, "and lets it go")
	g.charts.open()
	_check(paused, "so does the whole map")
	g.charts.close()
	g.stations.screen.open(0, "anvil")
	_check(paused, "and a crafting station")
	g.stations.screen.close()
	_check(not paused, "each of them lets it go again")


# --- Two players on one computer ----------------------------------------------------------------

func _beside_a_friend() -> void:
	print("BESIDE A FRIEND")
	var a = g.players[0]
	var b = g.players[1]
	var k := await _open([["tin_ore", 5], ["wood", 3]])
	b.global_position = a.global_position + Vector2(40, 0)
	await _ticks(10)
	var at: Vector2 = b.global_position
	var mine: Vector2 = a.global_position
	await hands.stick(JOY_AXIS_LEFT_X, 1.0)
	await hands.key(KEY_D, true)
	await _ticks(20)
	await hands.stick(JOY_AXIS_LEFT_X, 0.0)
	await hands.key(KEY_D, false)
	_check(b.global_position.x - at.x > 20.0 and a.global_position.distance_to(mine) < 0.5, "the friend walks on while player one stands at the chest (%d and %d)" % [int(b.global_position.x - at.x), int(a.global_position.distance_to(mine))])
	b.need_release = false
	await hands.stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await hands.pad(JOY_BUTTON_X, true)
	await _ticks(6)
	_check(b.current_step >= 0 and packs.in_chest(0), "and fights on")
	await hands.pad(JOY_BUTTON_X, false)
	await hands.stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(not g._covered(), "their \"press\" prompts are still there")
	b.invuln = 0.0
	b.take_damage(3.0)
	await _ticks(3)
	_check(packs.in_chest(0), "a hit on the friend leaves player one's chest open")
	b.need_release = false
	packs.close(0)
	_check(a.need_release and not b.need_release, "shutting it holds back only its owner's presses")
	# The friend's own bag stops the game for both, as ever, and shutting it does not shut the chest.
	await _open([["tin_ore", 5]])
	packs.open(1)
	_check(paused and packs.in_chest(0), "the friend's bag beside it stops the game")
	packs.close(1)
	_check(not paused and packs.in_chest(0), "and once it is shut the chest is still open and the game goes on")
	# The friend takes the chest up with a pickaxe.
	packs.close(0)
	k = await _open([["tin_ore", 5], ["wood", 3]])
	loot.take_up(k, 1)
	await _ticks(2)
	_check(not packs.is_open(0) and not paused, "the chest taken up by the friend shuts it")
	var lying: int = loot.drops.lying.filter(func(d): return str(d["item"]) == "tin_ore").reduce(func(n, d): return n + int(d["n"]), 0)
	_check(lying == 5, "and what was in it lies on the floor, once (%d ore)" % lying)
