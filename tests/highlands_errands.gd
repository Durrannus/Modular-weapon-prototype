extends SceneTree
## Checks for the three side quests (errands.gd), the smith's remaking of parts (reforge.gd) and Pip's buying of spare
## parts (pips_trade.gd): where the tongs lie, the rules and prices, both screens on the keys and on a pad, two players,
## the save, and that nobody is ever told of them by the goal line.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_errands.gd [-- only=tongs|remake|shiny|hide|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Save := preload("res://scripts/save.gd")
const Errands := preload("res://scripts/highlands/errands.gd")
const Reforge := preload("res://scripts/highlands/reforge.gd")
const Trade := preload("res://scripts/highlands/pips_trade.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Art := preload("res://scripts/art.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")

const SEEDS := [1, 7, 41, 100007, 333333, 424242]
const WORLD := 100007

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_errands_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, save := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = false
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


## The entry with these words player i can use where they stand, or {}.
func _entry(g, i: int, text: String) -> Dictionary:
	for it in g.interactables:
		if str(it["text"]) == text and bool(it["can"].call(i)) and (it["at"] as Vector2).distance_to(g.players[i].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return it
	return {}


## Player i walks to a place, straight, for at most `most` ticks. How near they got.
func _walk(g, i: int, to: Vector2, most := 240) -> float:
	var p = g.players[i]
	for k in most:
		var d: Vector2 = to - (p.global_position + Vector2(0, 14))
		p.input.move = d.normalized() * minf(d.length() / 12.0, 1.0) if d.length() > 2.0 else Vector2.ZERO
		if d.length() <= 2.0:
			break
		await physics_frame
	p.input.move = Vector2.ZERO
	return (p.global_position + Vector2(0, 14)).distance_to(to)


## Player i stands somewhere and uses what the prompt says there. What it said.
func _use_at(g, i: int, at: Vector2) -> String:
	_stand(g.players[i], at)
	await _frames(3)
	var said := ""
	for q in g.ui.prompts:
		said = str(q["text"])
	g.players[i].input.interact_pressed = true
	await _frames(1)
	g.players[i].input.interact_pressed = false
	await _frames(2)
	return said


func _run() -> void:
	await _frames(2)
	for part in ["tongs", "remake", "shiny", "hide", "two", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	LandLight.fixed = -1.0
	print("%s  The side quests: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## The words on the speech box, put away one by one. What was said.
func _hear(g) -> Array:
	var said: Array = g.ui.lines.duplicate() if g.ui.busy() else []
	for k in 40:
		if not g.ui.busy():
			break
		g.ui.typed = 9999.0
		g.players[0].input.interact_pressed = true
		await _frames(1)
		g.players[0].input.interact_pressed = false
		await _frames(2)
	return said


func _press(screen, key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	screen._input(e)


func _pad(screen, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	screen._input(e)


func _tongs() -> void:
	for s in SEEDS:
		var g = _game(s)
		await _frames(2)
		var e = g.errands
		var ok: bool = e.spot.x >= 0
		if ok:
			var d := Vector2(e.spot).distance_to(g.map.sites["quarry"]["at"])
			ok = d <= Errands.FAR * 1.5 and g.map.walkable(e.spot.x, e.spot.y) and not g.foes.nav.path((Vector2(g.map.mouth) + Vector2(0.5, 3.5)) * 32.0, e.at() + Vector2(0, 40)).is_empty()
		_check(ok, "world %d: the tongs lie in the Old Quarry's own ground (%s)" % [s, e.spot])
		if s == WORLD:
			_check(Bag.is_boss("keepers_tongs") and Bag.text_of("keepers_tongs") != "" and ItemArt.icon("keepers_tongs") != null, "they are a quest thing with a picture and words")
			var said := await _use_at(g, 0, e.at() + Vector2(0, 18))
			_check(said == "Take the old tongs" and e.tongs == "taken" and g.tools.bag_of(0).count("keepers_tongs") == 1, "they are taken (%s)" % said)
			g.tools.bag_of(0).take("keepers_tongs", 1)
			await _frames(70)
			_check(e.tongs == "", "tongs nobody has are back where they lay")
			await _use_at(g, 0, e.at() + Vector2(0, 18))
			var had: int = g.loot.purses[0].memory
			said = await _use_at(g, 0, g.folk.smith_home() + Vector2(0, 26))
			var heard := await _hear(g)
			await _frames(60)
			_check(said == "Give the smith the tongs" and e.tongs == "given" and heard.size() == 2 and g.loot.purses[0].memory - had == Errands.REWARD and g.tools.bag_of(0).count("keepers_tongs") == 0,
				"the smith has them: he says so, and %d Memory each (%s, %d)" % [Errands.REWARD, said, g.loot.purses[0].memory - had])
			_check(not str(g.folk.quests()).to_lower().contains("tongs") and not g.folk.aim().to_lower().contains("tongs"), "never on the goal line")
		await _end(g)


func _remake() -> void:
	# The rules, with no game.
	_check(Reforge.becomes("tin_blade", "copper") == "copper_broadsword" and Reforge.becomes("tin_sabre", "bronze") == "bronze_sabre" and Reforge.becomes("copper_sabre", "copper") == ""
		and Reforge.becomes("bronze_maul", "copper") == "" and Reforge.becomes("gut_string", "bronze") == "" and Reforge.becomes("cairn_head", "bronze") == "", "crafted parts go up a metal, never down; a string and a unique not at all")
	var seats := true
	for kind in SwingBuild.WEAPON_ORDER:
		for id in SwingBuild.made_parts(kind, "tin"):
			var new := Reforge.becomes(id, "bronze")
			seats = seats and new != "" and int(SwingBuild.part_entry(new).get("slots", 0)) == int(SwingBuild.part_entry(id).get("slots", 0)) and SwingBuild.kind_words(new) == SwingBuild.kind_words(id)
	_check(seats, "every crafted part of all four weapons can be remade, with its seats and its place")
	var weak := SwingBuild.found_id("rapier", "common", "tin", -8)
	var new := Reforge.becomes(weak, "bronze")
	_check(new == "rapier~common~bronze~-10" and SwingBuild.part_entry(new)["slots"] == SwingBuild.part_entry(weak)["slots"] and Reforge.becomes(SwingBuild.found_id("rapier", "common", "copper", 9), "bronze") == "",
		"a found part comes out at the bottom of the new metal, and one that would come out no stronger is left alone")
	# In the game.
	var g = _game(WORLD)
	await _frames(3)
	var e = g.errands
	var scr = e.smith.screen
	g.owned[0].append(weak)
	g.builds[0].stowed["hammer"][0] = "tin_maul"
	g.builds[0].changed.emit()
	var said := await _use_at(g, 0, g.folk.smith_home() + Vector2(0, 26))
	var heard := await _hear(g)
	_check(said == "Have the smith remake a part" and heard.size() == 2 and str(heard).contains("old quarry") and scr.is_open and paused, "the first time the smith says what he does, and where his tongs were; then his screen is open (%s)" % said)
	_check(scr.pages().size() == 4 and scr.keys().has("tin_blade>copper") and scr.keys().has(weak + ">bronze"), "his pages are the four weapons: %s" % [scr.keys()])
	_check(e.smith.why_not(0, "tin_blade>copper") == "He needs 3 copper bars (you have 0)." and e.smith.locked(0, "tin_blade>bronze"), "he asks for the bars, and bronze waits for Pip's lesson")
	var bag = g.tools.bag_of(0)
	bag.add("copper_bar", 3)
	scr.row = scr.keys().find("tin_blade>copper")
	var line := str(g.builds[0].line)
	scr.opened_at = -9.0
	_press(scr, KEY_ENTER)
	_check(g.builds[0].blade == "copper_broadsword" and str(g.builds[0].line) == line and not g.owned[0].has("tin_blade") and g.owned[0].has("copper_broadsword") and bag.count("copper_bar") == 0,
		"remade: the sword in the hand has the new blade and its runes, the old blade and the bars are gone")
	_check(scr.note.contains("remade"), "and he says so: %s" % scr.note)
	g.loot.learn(0, "bronze")
	bag.add("bronze_bar", 9)
	g.loot.purses[0].memory = 50
	var key := weak + ">bronze"
	_check(e.smith.needs_of(key) == {"bronze_bar": 3, "memory": 80} and e.smith.why_not(0, key).contains("80 Memory"), "a found part costs its bars and Memory: %s" % e.smith.needs_of(key))
	g.loot.purses[0].memory = 90
	_check(e.smith.make(0, key) == "" and g.loot.purses[0].memory == 10 and g.owned[0].has(new) and not g.owned[0].has(weak) and bag.count("bronze_bar") == 6, "with them, it is remade")
	_pad(scr, JOY_BUTTON_RIGHT_SHOULDER)
	_pad(scr, JOY_BUTTON_RIGHT_SHOULDER)
	_check(scr.page_key() == "hammer" and scr.keys().has("tin_maul>bronze"), "the pad turns the pages")
	scr.row = scr.keys().find("tin_maul>bronze")
	_pad(scr, JOY_BUTTON_A)
	_check(g.builds[0].stowed["hammer"][0] == "bronze_maul" and bag.count("bronze_bar") == 2, "a weapon put away has its new part too")
	# Bars in a chest somebody put down beside him count, as at the stations; what is carried goes first.
	_check(g.loot.store_by_cave([["copper_bar", 9]]) == 1, "(a chest with nine copper bars by the cave)")
	bag.add("copper_bar", 1)
	g.owned[0].append("tin_warhammer")
	g.players[0].global_position = (Vector2(g.loot.chests[-1]["plan"]["tile"]) + Vector2(0.5, 1.5)) * 32.0
	var takes := int(e.smith.needs_of("tin_warhammer>copper")["copper_bar"])
	scr.row = scr.keys().find("tin_warhammer>copper")
	_check(e.smith.have(0, "copper_bar") == 10 and e.smith.from_chests(0, "tin_warhammer>copper") == {"copper_bar": takes - 1} and e.smith.why_not(0, "tin_warhammer>copper") == "", "the smith takes bars from a chest nearby too")
	_pad(scr, JOY_BUTTON_A)
	_check(g.owned[0].has("copper_warhammer") and bag.count("copper_bar") == 0 and e.smith.have(0, "copper_bar") == 10 - takes and scr.note.contains("From the chest"), "your own bar first, the rest out of the chest, and the screen says so: %s" % scr.note)
	g.owned[0].append("tin_warhammer")
	g.owned[0].erase("copper_warhammer")
	e.tongs = "given"
	_check(e.smith.needs_of("tin_warhammer>bronze") == {"bronze_bar": 3} and e.smith.needs_of("tin_grip>copper") == {"copper_bar": 1} \
		and e.smith.needs_of("rapier~common~tin~-8>bronze") == {"bronze_bar": 2, "memory": 54}, "with the tongs a third less: 3 bars for 4, 2 for 3, 54 Memory for 80")
	var fits := true
	for id in g.owned[0] + SwingBuild.BASES.keys().map(func(b): return SwingBuild.found_id(b, "common", "tin", -10)):
		SwingBuild.know(id)
		for metal in ["copper", "bronze", "iron", "steel"]:
			if Reforge.becomes(id, metal) != "":
				fits = fits and scr.card_length(id + ">" + metal) + 24.0 <= scr.TAG_MOST and Crafted.name_lines(scr.slip_name(id + ">" + metal), "small", scr.SLIP.x - 4.0).size() <= 2
	_check(fits, "every part's name fits its slip, and what he says of it his card, with two lines of news under it")
	_never_weaker(scr)
	_pad(scr, JOY_BUTTON_B)
	_check(not scr.is_open and not paused, "and B leaves")
	await _end(g)


## What he offers to remake is never the weaker for it, whatever it was rolled (version 166: he used to ask the metal alone),
## and his card says by how much it is the better.
func _never_weaker(scr) -> void:
	var worse := []
	var dumb := []
	var asked := 0
	for base in SwingBuild.BASE_ORDER:
		for roll in [-10, 0, 10]:
			for metal in ["tin", "copper"]:
				var id := SwingBuild.found_id(base, "common", metal, roll)
				SwingBuild.know(id)
				if Reforge.becomes(id, "bronze") == "":
					continue
				asked += 1
				var rows: Array = scr.numbers_of(id + ">bronze").get("rows", [])
				if rows.is_empty():
					dumb.append(id)
				if not rows.any(func(r): return bool(r[3])) and rows.any(func(r): return str(r[2]) != ""):
					worse.append(id)
	_check(asked > 100 and worse.is_empty(), "none of %d found parts comes out of his fire weaker (%s)" % [asked, str(worse.slice(0, 4))])
	_check(dumb.is_empty(), "and each has its numbers on his card (%s)" % str(dumb.slice(0, 4)))


func _shop(g, i := 0):
	g.folk.pip = 3
	g.folk.kept_open = true
	g.folk.shop.open(i)
	g.folk.shop.opened_at = -9.0
	return g.folk.shop


func _shiny() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var e = g.errands
	var spare := [SwingBuild.found_id("dagger", "common", "tin", 0), SwingBuild.found_id("rapier", "rare", "bronze", 2), SwingBuild.found_id("greatsword", "epic", "bronze", 0, "earth")]
	g.owned[0].append_array(spare)
	var worn := SwingBuild.found_id("greatsword", "common", "copper", 0)
	g.owned[0].append(worn)
	g.owned[0].append("cairn_head")
	g.builds[0].preset_data[2] = [worn, "tin_grip", "tin_knob", ["", ""]]
	g.tools.bag_of(0).add(Rarity.part_thing(SwingBuild.found_id("cliffbone_grip", "common", "tin", 3)), 1)
	var shop = _shop(g)
	var first: String = shop.line
	shop.close()
	shop = _shop(g)
	g.folk.found["stone_tip"] = true
	shop.close()
	shop = _shop(g)
	_check(shop.line == Errands.PIP["shiny"] or first == Errands.PIP["shiny"], "Pip says he likes shiny things: %s" % shop.line)
	shop.ask()
	var crown_said: String = shop.line
	shop.ask()
	_check(crown_said == g.folk.crown_words(0) and shop.line == Errands.PIP["shiny"], "asked, he speaks of the crown, and asked again of what he wants")
	_pad(shop, JOY_BUTTON_X)
	_check(shop.selling and shop.items().size() == 4 and not str(shop.items()).contains(worn) and not str(shop.items()).contains("cairn") and not str(shop.items()).contains("tin_blade"),
		"X turns the shop round: spare found parts, kept or carried; none that a weapon or a preset has, no unique, nothing crafted (%s)" % [shop.items()])
	_check(shop.items().map(func(x): return Trade.price(g.folk, x)) == [3, 3, 8, 20], "3 coins for a common part, 8 for a rare one, 20 for an epic one")
	var coins: int = g.loot.purses[0].coins
	_pad(shop, JOY_BUTTON_A)
	_pad(shop, JOY_BUTTON_A)
	_check(g.loot.purses[0].coins - coins == 6 and e.sold == 2 and shop.line == Errands.PIP["shiny_2"] and g.tools.bag_of(0).count("part:cliffbone_grip~common~tin~3:0") == 0 and not g.owned[0].has(spare[0]),
		"two sold: the coins are yours, the parts are gone (%s)" % shop.line)
	var had: int = g.loot.purses[0].memory
	_press(shop, KEY_ENTER)
	_check(e.partners() and shop.line == Errands.PIP["shiny_done"] and Trade.price(g.folk, Rarity.part_thing(spare[2])) == 25, "three sold: partners, and he pays a quarter more")
	_pad(shop, JOY_BUTTON_A)
	_check(g.owned[0].has(spare[2]) and shop.note.contains("Press E again"), "an epic part asks to be pressed twice, and says which button")
	_pad(shop, JOY_BUTTON_A)
	_check(not g.owned[0].has(spare[2]) and shop.items().is_empty(), "and then it is sold")
	_press(shop, KEY_T)
	_check(not shop.selling and shop.items().has("tin_bar"), "T turns it back to his stock")
	shop.close()
	await _frames(90)
	_check(g.loot.purses[0].memory - had == Errands.REWARD, "and Shiny Things gave %d Memory" % (g.loot.purses[0].memory - had))
	var pix := Art.font(Art.TEXT)
	var fits := true
	for key in Errands.PIP:
		fits = fits and shop.lines_of(pix, "\"" + str(Errands.PIP[key]) + "\"", Art.TEXT_SIZE, shop.line_width()).size() <= 4
	_check(fits, "everything he says fits beside him")
	await _end(g)


func _hide() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var bag = g.tools.bag_of(0)
	bag.pack = 0
	g.gear.kits[0].satchel = 0
	bag.add("hide_small", 6)
	bag.add("hide_large", 3)
	bag.add("gut", 4)
	var had: int = g.loot.purses[0].memory
	_check(g.errands.wants(0) == ["shiny", "hide"], "Pip has two things he wants")
	_check(g.folk.buy(0, "pack_hide") == "" and not g.errands.sewn, "the pack alone does not end Hide and Seek")
	_check(g.folk.buy(0, "satchel_hide") == "" and g.errands.sewn and g.folk.said_next == Errands.PIP["hide_done"], "the pack and the satchel do")
	await _frames(90)
	_check(g.loot.purses[0].memory - had == Errands.REWARD and g.errands.wants(0) == ["shiny"], "with %d Memory" % (g.loot.purses[0].memory - had))
	await _end(g)
	# Somebody who comes with both already is not asked for them.
	g = _game(WORLD)
	await _frames(3)
	g.tools.bag_of(0).pack = 1
	g.gear.kits[0].satchel = 1
	_check(g.errands.wants(0) == ["shiny"], "whoever has both already is not asked")
	await _end(g)


func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(3)
	var e = g.errands
	await _use_at(g, 1, e.at() + Vector2(0, 18))
	var had: Array = g.loot.purses.map(func(x): return int(x.memory))
	await _use_at(g, 1, g.folk.smith_home() + Vector2(0, 26))
	await _hear(g)
	await _frames(60)
	_check(e.tongs == "given" and g.loot.purses[0].memory - had[0] == Errands.REWARD and g.loot.purses[1].memory - had[1] == Errands.REWARD, "two players: one brings the tongs, both have the Memory")
	g.owned[1].append(SwingBuild.found_id("dagger", "common", "tin", 0))
	_check(Trade.offers(g.folk, 0).is_empty() and Trade.offers(g.folk, 1).size() == 1, "each sells their own parts")
	e.see_smith(1)
	_check(e.smith.screen.is_open and e.smith.screen.who == 1 and not e.smith.screen._mine(InputEventKey.new()) or g.players[1].input.kind != "pad", "and the smith's screen is whose it is")
	e.smith.screen.close()
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var e = g.errands
	e.take(0)
	e.sold = 2
	e.told["shiny"] = true
	var was: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var spot: Vector2i = e.spot
	e.give(0)
	await _hear(g)
	var later: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, was)
	await _frames(3)
	_check(g.errands.spot == spot and g.errands.tongs == "" and g.errands.sold == 2 and g.errands.told.has("shiny"), "a saved world remembers the parts sold and what was said")
	await _end(g)
	g = _game(WORLD, 1, later)
	await _frames(3)
	_check(g.errands.tongs == "given" and g.errands.smith.needs_of("tin_blade>copper") == {"copper_bar": 2}, "and that the smith has his tongs")
	await _end(g)
	was.erase("errands")
	g = _game(WORLD, 1, was)
	await _frames(3)
	_check(g.errands.tongs == "" and g.errands.sold == 0 and g.errands.spot == spot, "an older world has them all to do")
	await _end(g)
