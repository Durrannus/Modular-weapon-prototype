extends SceneTree
## Checks for version 169's three hints for a new player (scripts/highlands/hints.gd) and the four small faults a new
## player met: the words and buttons on an empty slot, one name for the satchel, the pause menu's buttons on a controller,
## and the bar's empty slots.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_hints.gd [-- only=aim|bronze|ore|two|bags|pause|bar]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Art := preload("res://scripts/art.gd")
const Hints := preload("res://scripts/highlands/hints.gd")
const Taught := preload("res://scripts/highlands/taught.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const PackScreen := preload("res://scripts/ui/pack_screen.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Lab := preload("res://scripts/lab.gd")
const LastTouch := preload("res://scripts/ui/last_touch.gd")
const Save := preload("res://scripts/save.gd")
const Presses := preload("res://tests/presses.gd")
const WORLD := 424242
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_hints_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(kinds: Array = ["script"], save := {}, who: Array = []):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	for kind in kinds:
		g.inputs.append(PlayerInput.make(kind))
	g.world_seed = WORLD
	g.world_save = save
	g.characters = who
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(8)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _run() -> void:
	await process_frame
	for part in ["aim", "bronze", "ore", "two", "bags", "pause", "bar", "taught"]:
		if only == "" or only == part:
			await call("_" + part)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


# --- 1. The horn's pieces --------------------------------------------------------------------------

func _aim() -> void:
	var g = await _game()
	var folk = g.folk
	folk.pip = 0
	_check(folk.aim() == "Follow the smoke on the horizon.", "before Pip the goal says nothing of the horn")
	folk.pip = 2
	_check(folk.aim() == "Meet Pip at the cave mouth.", "nor before he has told of it")
	folk.pip = 3
	_check(folk.aim() == folk.ROOM_AIM, "his room comes first")
	folk.kept_open = true
	_check(folk.aim() == "Find the horn's pieces (0 of 3).", "then the horn's pieces (\"%s\")" % folk.aim())
	_check(folk.aim_lines().size() <= 2, "in two lines at most")
	g.levels.level = 1
	_check(folk.aim() == "Find the smith's journal in the old watchtower.", "a point that waits for the journal comes before them")
	g.watchpost.journal = "given"
	for n in 3:
		g.tools.bag_of(0).add(["horn_body", "horn_bell", "horn_mouthpiece"][n], 1)
		_check(folk.aim() == ("Find the horn's pieces (%d of 3)." % (n + 1) if n < 2 else "Take the horn's pieces to the forge."), "with %d of them: \"%s\"" % [n + 1, folk.aim()])
	Hints.HORN = 0.0
	_check(folk.aim() == "Find a way into the Scrapyard.", "the lab's switch off: as it was")
	Hints.HORN = 1.0
	g.tools.bag_of(0).add("tin_bar", 20)
	g.tools.bag_of(0).add("copper_bar", 20)
	_check(g.crown.mend(0) == "" and folk.aim() == "Find a way into the Scrapyard.", "the horn whole: as it was")
	g.crown.gate_open = true
	_check(folk.aim() == "Defeat Rattlecrown.", "and his gate open, as it was")
	g.crown.gate_open = false
	g.crown.hoard = "shut"
	_check(folk.aim() == "Open the King's hoard.", "and his hoard")
	g.crown.hoard = ""
	g.crown.horn = false
	g.crown.beaten = 1
	_check(not folk.aim().contains("horn"), "once he has been beaten nobody is sent for them again (\"%s\")" % folk.aim())
	await _end(g)


# --- 2. Bronze first -------------------------------------------------------------------------------

## Speaks to Pip and hears him out: everything he says.
func _hear(g, i := 0) -> Array:
	var out: Array = []
	g.folk.talk(i)
	for k in 12:
		if not g.ui.busy():
			break
		for l in g.ui.lines:
			if not out.has(l):
				out.append(l)
		g.ui.advance(true, 1.0)
		g.ui.advance(true, 1.0)
		await _frames(2)
	if g.folk.shop.is_open:
		out.append("SHOP")
		g.folk.shop.close()
	paused = false
	await _frames(2)
	return out


func _bronze() -> void:
	var g = await _game()
	var folk = g.folk
	folk.pip = 3
	folk.found["room_asked"] = true
	var first: Array = await _hear(g)
	_check(not first.is_empty() and not first.has(Hints.BRONZE_LINE), "no piece of the horn yet: he says nothing of bronze (%s)" % str(first))
	g.tools.bag_of(0).add("horn_body", 1)
	_check(g.start_boss("wyrm") == "" and g.fight_near(0) and not g.levels.hints.bronze_due(0), "nor in a fight")
	g.players[0].unhurt = true
	g.end_boss("wyrm")
	await _frames(5)
	g.ui.card_title = ""
	Hints.BRONZE = 0.0
	_check(not g.levels.hints.bronze_due(0), "nor with the lab's switch off")
	Hints.BRONZE = 1.0
	var blade: String = g.builds[0].blade
	g.builds[0].blade = "bronze_sabre"
	_check(not g.levels.hints.bronze_due(0), "nor to somebody who fights with bronze")
	g.builds[0].blade = blade
	var told: Array = await _hear(g)
	_check(told.has(Hints.BRONZE_LINE) and told.size() > 1, "without a room for him: after what he says of it (%s)" % str(told))
	_check(g._world_now()["folk"]["found"].has("bronze_told"), "the world keeps that he has")
	var data: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	_check(not (await _hear(g)).has(Hints.BRONZE_LINE), "once")
	folk.found.erase("bronze_told")
	folk.kept_open = true
	told = await _hear(g)
	_check(told == [Hints.BRONZE_LINE, "SHOP"], "with his shop open: the line, then the shop (%s)" % str(told))
	_check(await _hear(g) == ["SHOP"], "and the next time the shop alone")
	_check(folk.box_lines(Hints.BRONZE_LINE).size() == 1, "it fits the box in one go")
	folk.found.erase("bronze_told")
	g.crown.beaten = 1
	_check(not g.levels.hints.bronze_due(0), "not to those who have beaten him")
	await _end(g)
	g = await _game(["script"], data)
	g.tools.bag_of(0).add("horn_body", 1)
	_check(not g.levels.hints.bronze_due(0), "nor again when the world is opened again")
	await _end(g)


# --- 3. The pickaxe at the first ore ---------------------------------------------------------------

## Where a player can stand right below ore of this kind that shows.
func _below(g, kind: int, from := 0) -> Vector2:
	var m = g.map
	var n := 0
	for y in range(1, LandMap.SIZE - 2):
		for x in range(1, LandMap.SIZE - 1):
			if m.kinds[y * LandMap.SIZE + x] == kind and m.ore_shows(x, y) and m.walkable(x, y + 1) and m.walkable(x, y + 2) and _calm(g, Vector2i(x, y + 1)):
				n += 1
				if n > from:
					return Vector2(x + 0.5, y + 1.35) * TILE
	return Vector2.INF


## Nothing to use in reach, so that no other prompt has the place.
func _calm(g, t: Vector2i) -> bool:
	var at := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
	return not g.interactables.any(func(it): return at.distance_to(it["at"]) < float(it["radius"]) + 40.0)


func _asks(g) -> Array:
	return g.ui.prompts.filter(func(p): return str(p["text"]).ends_with("take out your pickaxe"))


func _stand(g, i: int, at: Vector2) -> void:
	g.players[i].get_up(at, 1.0)
	await _frames(Hints.STILL + 6)


func _ore() -> void:
	var g = await _game()
	var h = g.levels.hints
	var home: Vector2 = g.players[0].global_position
	var tin := _below(g, LandMap.TIN)
	var copper := _below(g, LandMap.COPPER)
	_check(tin != Vector2.INF and copper != Vector2.INF, "(tin at %s, copper at %s)" % [tin, copper])
	_check(_asks(g).is_empty() and h.told[0] == [], "away from ore nothing is shown")
	g.players[0].get_up(tin, 1.0)
	await _frames(8)
	_check(_asks(g).is_empty(), "nor to somebody who only runs past")
	await _frames(Hints.STILL)
	var p: Array = _asks(g)
	_check(p.size() == 1 and p[0]["text"] == "Tin ore: take out your pickaxe" and p[0]["key"] == "2" and not p[0]["pad"], "standing at tin: its name and the pickaxe's key (%s)" % str(p))
	_check(p.size() == 1 and Vector2(p[0]["at"]).y < tin.y - 40.0, "over the ore, not on the player")
	g.players[0].input.using_pad = true
	g.players[0].input.kind = "any"
	await _frames(2)
	p = _asks(g)
	_check(p.size() == 1 and p[0]["pad"] and p[0]["button"] == "select", "on a controller: Select, as the bar has it")
	# (The buttons shown do pick it.)
	g.players[0].input.kind = "script"
	g.players[0].input.using_pad = false
	g.players[0].get_up(home, 1.0)
	await _frames(3)
	_check(_asks(g).is_empty() and h.told[0] == [], "walked off before it could be read: gone, and it will come again")
	await _stand(g, 0, tin)
	_check(_asks(g).size() == 1, "(it does)")
	_check(int(g.tools.TOOLS.find("pickaxe")) == 0 and g.tools.hands[0].slot == 0, "(the weapon in hand, the pickaxe in slot 2)")
	g.tools._pick(0, 1)
	await _frames(2)
	_check(g.tools.tool_of(0) == "pickaxe" and _asks(g).is_empty() and h.told[0] == ["tin_ore"], "the pickaxe in hand, by the next on the bar: gone for good")
	g.tools.hold_weapon(0)
	await _stand(g, 0, tin)
	_check(_asks(g).is_empty(), "tin never asks this character again")
	await _stand(g, 0, copper)
	p = _asks(g)
	_check(p.size() == 1 and p[0]["text"] == "Copper ore: take out your pickaxe", "copper does, once of its own")
	Hints.PICKAXE = 0.0
	await _frames(2)
	_check(_asks(g).is_empty(), "the lab's switch off: nothing")
	Hints.PICKAXE = 1.0
	await _stand(g, 0, copper)
	await _frames(Hints.READ)
	g.players[0].get_up(home, 1.0)
	await _frames(3)
	_check(h.told[0] == ["copper_ore", "tin_ore"], "read and walked away from: told too")
	var who: Dictionary = JSON.parse_string(JSON.stringify(g._character_now(0)))
	_check(who["ore_told"] == ["copper_ore", "tin_ore"], "it is in the character's save")
	await _end(g)
	await _older(who, tin, copper)


## A character that comes back, and characters from before the hints.
func _older(who: Dictionary, tin: Vector2, copper: Vector2) -> void:
	var before := who.duplicate(true)
	before.erase("ore_told")
	for case in [["back again", who, {}, true, true], ["from before, holding tin ore", before, {"tin_ore": 3}, true, false],
			["from before, holding copper ore", before, {"copper_ore": 1}, false, true], ["from before, with a bronze bar", before, {"bronze_bar": 1}, true, true],
			["from before, with nothing of either", before, {}, false, false]]:
		var c: Dictionary = (case[1] as Dictionary).duplicate(true)
		var slots: Array = []
		for id in case[2]:
			slots.append([id, case[2][id]])
		if not slots.is_empty():
			c["bag"] = slots
		var g = await _game(["script"], {}, [c])
		var knows: Array = g.levels.hints.told[0]
		_check(knows.has("tin_ore") == case[3] and knows.has("copper_ore") == case[4], "a character %s knows %s" % [case[0], str(knows)])
		if case[0] == "from before, holding tin ore":
			await _stand(g, 0, tin)
			_check(_asks(g).is_empty(), "and is never asked at tin")
			await _stand(g, 0, copper)
			_check(_asks(g).size() == 1, "but once at copper")
		await _end(g)


func _two() -> void:
	var g = await _game(["kbm", "pad"])
	var tin := _below(g, LandMap.TIN)
	g.players[0].get_up(tin - Vector2(5, 0), 1.0)
	g.players[1].get_up(tin + Vector2(5, 0), 1.0)
	await _frames(Hints.STILL + 8)
	var p: Array = _asks(g)
	_check(p.size() == 2 and not p[0]["pad"] and p[1]["pad"], "two at one screen: each has their own button (%s)" % str(p))
	_check(p.size() == 2 and absf(p[0]["at"].y - p[1]["at"].y) >= 18.0 * Art.VIEW_UNIT, "one over the other")
	for x in [8, 16, 24]:                     # (at two pieces of the same face too)
		g.players[0].get_up(tin + Vector2(x - 9, 0), 1.0)
		g.players[1].get_up(tin + Vector2(x + 9, 6), 1.0)
		await _frames(4)
		p = _asks(g)
		_check(p.size() == 2 and absf(p[0]["at"].y - p[1]["at"].y) >= 18.0 * Art.VIEW_UNIT, "and clear of each other %d along the face (%s)" % [x, str(p.map(func(q): return q["at"]))])
	g.tools.hold_tool(1, "pickaxe")
	await _frames(2)
	p = _asks(g)
	_check(p.size() == 1 and not p[0]["pad"] and g.levels.hints.told == [[], ["tin_ore"]], "player two takes the pickaxe out: theirs alone goes")
	g.folk.pip = 3
	g.folk.kept_open = true
	g.tools.bag_of(1).add("horn_bell", 1)
	_check(str(g.folk.quests()).contains("pieces from the three elites: 1 of 3"), "the list of quests counts the pieces for two")
	_check(g.levels.hints.bronze_due(0), "and Pip has his word on bronze for either of them")
	await _end(g)


# --- The four faults -------------------------------------------------------------------------------

func _bags() -> void:
	var g = await _game(["any"])
	var packs = g.packs
	var hands := Presses.new(self)
	g.tools.bag_of(0).slots.clear()
	g.tools.bag_of(0).add("tin_ore", 4)
	g.tools.bag_of(0).add("tinkers_thimble", 1)
	packs.open(0)
	await _frames(4)
	var v = packs.views[0]
	_check(packs.satchel_look(0), "(the satchel is open)")
	for pad in [false, true]:
		g.players[0].input.using_pad = pad
		var said := "on a controller" if pad else "with the keyboard"
		v.side = 0
		v.slot = 5
		_check(packs.under_cursor(0).is_empty() and packs.card_of(0)["after"] == "Empty.", "an empty slot is called that, %s" % said)
		_check(_buttons(packs) == ["close"], "and offers nothing but to close: %s" % str(packs.sat_prompts(0)))
		v.slot = 0
		_check(_buttons(packs) == ["drop", "close"], "ore can be dropped, not worn or turned: %s" % str(packs.sat_prompts(0)))
		v.slot = 1
		_check(str(packs.under_cursor(0).get("id", "")) == "tinkers_thimble" and _buttons(packs).has("wear") and _buttons(packs).has("pick up"), "an accessory can be picked up and worn: %s" % str(packs.sat_prompts(0)))
		v.side = 1
		v.cell = Vector2i(2, 2)
		_check(packs.card_of(0)["after"].contains("satchel") and _buttons(packs) == ["close"], "an empty place in the satchel has the satchel's words, and no buttons")
	# In real presses: the button that is no longer offered does nothing there, and what is offered works.
	v.side = 0
	v.slot = 5
	await hands.point(packs.slot_rect(0, 5).get_center())
	await hands.tap(KEY_E)
	await hands.tap(KEY_R)
	await hands.tap(KEY_Q)
	_check(v.held.is_empty() and v.note == "", "(pressing them there does nothing)")
	await hands.point(packs.slot_rect(0, 1).get_center())
	await hands.tap(KEY_Q)
	_check(g.gear.kits[0].worn.size() == 1, "(and wearing the thimble does)")
	packs.close(0)
	await _frames(2)
	_no_pouch()
	await _end(g)
	await _chest()


func _buttons(packs) -> Array:
	var out: Array = []
	for row in packs.sat_prompts(0):
		for it in row:
			if str(it[1]) != "":
				out.append(str(it[1]).trim_suffix(": "))
	return out


## Nothing a player reads calls the satchel a pouch.
func _no_pouch() -> void:
	var bad: Array = []
	var word := RegEx.create_from_string("\"[^\"\\n]*[ ][Pp]ouch[^\"\\n]*\"")
	for dir in ["res://scripts/ui", "res://scripts/highlands", "res://scripts/cave", "res://scripts"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
					if not line.strip_edges().begins_with("#") and word.search(line) != null:
						bad.append(f + ": " + line.strip_edges())
	_check(bad.is_empty(), "nothing on the screen says \"pouch\" %s" % str(bad))


func _chest() -> void:
	var g = await _game(["any"])
	var k := -1
	for n in g.loot.chests.size():
		if k < 0 and not g.loot.is_store(n) and not bool(g.loot.chests[n]["veiled"]) and not bool(g.loot.chests[n]["gone"]) and str(g.loot.chests[n]["plan"].get("kind", "")) != "hidden":
			k = n
	g.loot.open(k, 0)
	g.loot.chests[k]["state"] = 2
	g.loot.chests[k]["show"] = -1
	g.loot.chests[k]["left"] = [["tin_ore", 5], ["wood", 3]]
	g.players[0].global_position = g.loot.mouth_of(k) + Vector2(0, 30)
	await _frames(20)
	g.packs.open_chest(0, k)
	await _frames(3)
	var v = g.packs.views[0]
	v.side = 1
	v.cslot = 7
	_check(g.packs.in_chest_slot(0, 7).is_empty() and g.packs.hints_of(0)[0] == "Q: take everything", "an empty place in a chest offers only taking everything (%s)" % str(g.packs.hints_of(0)))
	v.cslot = 0
	_check(str(g.packs.hints_of(0)[0]).begins_with("E: take     "), "a thing in it can be taken")
	await _end(g)


func _pause() -> void:
	var g = await _game(["any"])
	g.pause_menu.pad_start = true
	var hands := Presses.new(self)
	var menu = g.pause_menu
	await hands.pad(JOY_BUTTON_START, true)
	await hands.pad(JOY_BUTTON_START, false)
	_check(menu.is_open() and str(menu.foot_items()) == str([["pad_a", "choose"], ["pad_b", "back"]]), "Start on a controller: the pause menu shows A and B (%s)" % str(menu.foot_items()))
	await hands.pad(JOY_BUTTON_B, true)
	await hands.pad(JOY_BUTTON_B, false)
	_check(not menu.is_open(), "(and B does go back)")
	await hands.tap(KEY_ESCAPE)
	_check(menu.is_open() and str(menu.foot_items()) == str([["mouse_left", "choose"], ["esc", "back"]]), "Esc on a keyboard: the mouse and Esc (%s)" % str(menu.foot_items()))
	menu.open_settings()
	await hands.pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await hands.pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	_check(menu.settings.visible and LastTouch.on_pad() and menu.foot_items()[0][0] == "pad_a", "a controller touched, in the settings under it: its buttons again")
	menu.resume()
	await _end(g)


func _bar() -> void:
	_check(Plain.HUD_SLOT.a >= 0.9, "nothing on the ground shows through the bar's slots (%.2f)" % Plain.HUD_SLOT.a)
	_check(Hints.HORN == 1.0 and Hints.BRONZE == 1.0 and Hints.PICKAXE == 1.0, "all three hints are on")
	Lab.setup()
	_check(Lab.find("hints for a new player").size() == 3, "each has its switch in the lab")


# --- Tips taught once, per character (taught.gd, 30 December) ---------------------------------------

func _taught() -> void:
	var g = await _game()
	var hints = g.levels.hints
	_check(Taught.now == hints.taught, "the Highlands' store is the one tips ask")
	_check(Taught.shows(0, "satchel"), "a tip shows the first time")
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int((Taught.LONG + 0.4) * 1000.0):
		Taught.shows(0, "satchel")
		await process_frame
	_check(Taught.shows(0, "satchel"), "and stays up while it is being read, past its time")
	_check(hints.taught.taught(0, "satchel"), "(by now it counts as taught)")
	start = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int((Taught.AWAY + 0.3) * 1000.0):
		await process_frame
	_check(not Taught.shows(0, "satchel"), "once out of sight it does not come back")
	_check(Taught.shows(0, "chest"), "another tip is its own")
	_check(Taught.once(0, "part_to_forge") and not Taught.once(0, "part_to_forge"), "a line said once is said the first time only")
	var saved: Dictionary = hints.data(0)
	_check(saved.get("taught") is Dictionary and float(saved["taught"].get("satchel", 0.0)) >= Taught.LONG, "the character's save keeps what it was taught (%s)" % str(saved.get("taught")))
	hints.set_data(0, {"taught": {}})
	_check(Taught.shows(0, "satchel"), "a character that was taught nothing is shown it again")
	hints.set_data(0, saved)
	_check(not Taught.once(0, "part_to_forge") and hints.taught.taught(0, "satchel"), "and read back, it knows it all again")
	hints.set_data(0, {"taught": "nonsense"})
	_check(hints.taught.data(0).is_empty(), "(a save with nonsense in it reads as nothing taught)")
	await _end(g)
	_check(Taught.now == null and Taught.shows(0, "satchel"), "the world gone, nothing asks its store: every tip shows again")

