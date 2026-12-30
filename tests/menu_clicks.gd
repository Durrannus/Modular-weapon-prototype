extends SceneTree
## EVERY MENU TAKES THE MOUSE (version 166). Darren's test of 26 December 2026: "character creation naming brings up a
## keyboard on pc for no reason as i just typed it", "new world arrows to scroll through worlds doesnt work only arow keys
## do", "settings and menus use TAB for going betwween menus and should just be clickable". Each tab, arrow, slot and
## word at the foot is clicked where it is drawn, by a real mouse (tests/presses.gd).
##
## godot --headless --path . --fixed-fps 60 -s tests/menu_clicks.gd
const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Save := preload("res://scripts/save.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const Settings := preload("res://scripts/settings.gd")
const SettingsScreen := preload("res://scripts/ui/settings_screen.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Presses := preload("res://tests/presses.gd")

var checks := 0
var failed := 0
var hands: Presses
var g


func _init() -> void:
	Save.root = "user://check_clicks_%d" % Time.get_ticks_msec()
	Settings.file = "user://check_clicks.cfg"
	hands = Presses.new(self)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _run() -> void:
	await process_frame
	for i in 7:
		for kind in [Save.CHARACTERS, Save.WORLDS]:
			var d := Save.fresh(kind)
			d["name"] = "%s %d" % ["Hero" if kind == Save.CHARACTERS else "World", i]
			Save.write(kind, d)
	var pick := SavePick.new()
	pick.inputs = [PlayerInput.make("any")]
	root.add_child(pick)
	await hands.frames(20)
	await _who(pick)
	await _where(pick)
	await _naming(pick)
	pick.queue_free()
	await hands.frames(4)
	await _settings()
	g = Highlands.new()
	g.inputs = [PlayerInput.make("any")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await hands.frames(20)
	await _tabs()
	await _drags()
	await _found_chest()
	await _base_chest()
	await _ten_rows()
	await _satchel()
	await _wheel()
	print("menus by the mouse: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


## The middle of the word at a screen's foot that ends like this.
func _word(foot: Array, says: String) -> Vector2:
	for f in foot:
		if str(f[2]).ends_with(says):
			return (f[0] as Rect2).get_center()
	_check(false, "(a word at the foot says \"%s\": %s)" % [says, str(foot)])
	return Vector2(-5, -5)


## Clicks the arrow at the right end of a row until there is none; what `seen` says after each click.
func _to_the_end(s, seen: Callable) -> Array:
	var out := []
	for n in 8:
		var on: Array = s.ends.filter(func(e): return int(e[1]) > 0)
		if on.is_empty():
			break
		await hands.click((on[0][0] as Rect2).get_center())
		await hands.frames(6)
		out.append(seen.call())
	return out


## A row of the start screens by the mouse's wheel: over the last of the row, two turns on and one too many back.
func _wheel_row(s, what: String, seen: Callable, at: Callable) -> void:
	var over: Vector2 = s.rects[-1][0].get_center()
	while int(seen.call()) > 0:
		await hands.click(over, MOUSE_BUTTON_WHEEL_UP)
	await hands.point(over)
	var from := int(at.call())
	await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
	await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
	_check(int(seen.call()) == 2 and int(at.call()) == from + 2, "the mouse wheel moves the %s (two on), and picks the one under the mouse" % what)
	for r in s.rects.duplicate():
		await hands.point((r[0] as Rect2).get_center())
	_check(int(seen.call()) == 2, "pointing along the row does not move it")
	for n in 3:
		await hands.click(over, MOUSE_BUTTON_WHEEL_UP)
	_check(int(seen.call()) == 0 and int(at.call()) == from, "back at its start it stops")


func _back_one(s) -> void:
	var on: Array = s.ends.filter(func(e): return int(e[1]) < 0)
	_check(not on.is_empty(), "there is an arrow back")
	if not on.is_empty():
		await hands.click((on[0][0] as Rect2).get_center())
		await hands.frames(6)


# --- The start screens --------------------------------------------------------------------------

func _who(s) -> void:
	print("WHO PLAYS")
	_check(s.characters.size() == 7 and s.worlds.size() == 7, "seven characters and seven worlds to pick from")
	var tops := await _to_the_end(s, func(): return int(s.char_top))
	_check(tops.size() >= 3 and int(tops[-1]) >= 3, "the arrow at the right of the characters goes on (%s)" % str(tops))
	await _back_one(s)
	_check(int(s.char_top) < int(tops[-1]), "and the one at the left goes back")
	await _wheel_row(s, "characters", func(): return s.char_top, func(): return s.cursor[0])
	await hands.click(_word(s.foot, "change"))
	_check(s.maker != null, "\"change\" at the foot opens the character")
	if s.maker != null:
		await hands.click(_word(s.maker.foot, "back"))
		_check(s.maker == null, "and \"back\" leaves it")
	await hands.click(_word(s.foot, "delete"))
	await hands.click(_word(s.foot, "keep it"))
	_check(s.asking.is_empty() and s.characters.size() == 7, "\"delete\", then \"keep it\", keeps the character")
	await hands.click(_word(s.foot, "delete"))
	await hands.click(_word(s.foot, "delete it"))
	_check(s.asking.is_empty() and s.characters.size() == 6, "\"delete it\" deletes it")


func _where(s) -> void:
	print("WHICH WORLD")
	await hands.click(_word(s.foot, "pick"))
	await hands.frames(20)
	_check(s.step == 1, "\"pick\" goes on to the worlds")
	var tops := await _to_the_end(s, func(): return int(s.world_top))
	_check(tops.size() >= 3, "the arrow at the right of the worlds goes on (%s)" % str(tops))
	await _back_one(s)
	_check(int(s.world_top) < int(tops[-1]), "and the one at the left goes back")
	await _wheel_row(s, "worlds", func(): return s.world_top, func(): return s.world_cursor)
	await hands.click(_word(s.foot, "back"))
	_check(s.step == 0, "\"back\" goes back to who plays")


func _naming(s) -> void:
	print("NAMING A CHARACTER")
	while s.cursor[0] < s.characters.size():
		s.move(0, 1)
	await hands.frames(4)
	s.confirm(0)
	await hands.frames(10)
	var m = s.maker
	_check(m != null, "a new character is made")
	if m == null:
		return
	await hands.click(m.row_rect(0).get_center())
	_check(m.typing and not m.grid, "a click on the name starts it, and no letters come up")
	await hands.write("Bram")
	_check(m.called == "Bram" and not m.grid, "it is typed on the keyboard (\"%s\"), still without them" % m.called)
	await hands.click(_word(m.foot, "take back"))
	_check(m.called == "Bra", "\"take back\" takes a letter back")
	await hands.tap(KEY_DOWN)
	_check(not m.typing and m.on() == "body", "down leaves the name")
	await hands.click(_word(m.foot, "surprise me"))
	_check(m.can_undo(), "\"surprise me\" is clicked")
	await hands.click(_word(m.foot, "undo"))
	_check(not m.can_undo(), "and \"undo\"")
	await hands.click(m.row_rect(0).get_center())
	await hands.pad_tap(JOY_BUTTON_A)
	_check(m.typing and m.grid and m.called == "Bra", "a controller's A brings the letters up, and writes nothing by it")
	await hands.click(m.key_rect(2).get_center())
	_check(m.called == "Brac", "a letter of them is clicked (\"%s\")" % m.called)
	await hands.tap(KEY_ENTER)
	await hands.click(m.row_rect(m.rows().size() - 1).get_center())
	_check(s.maker == null, "\"Done\" is done")


# --- The settings -------------------------------------------------------------------------------

func _settings() -> void:
	print("THE SETTINGS")
	var z := SettingsScreen.new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(z)
	z.open()
	await hands.frames(10)
	_check(z.size == Vector2(640, 360), "the page fills the screen, so clicks reach it (%s)" % str(z.size))
	for n in [1, 2, 0]:
		await hands.click((z._tab_rects[n] as Rect2).get_center())
		_check(z.page == n, "a click on %s turns to it" % str(z.PAGES[n]))
	for n in z.PAGES.size():
		z.page = n
		z.row = 0
		z.queue_redraw()
		await hands.frames(4)
		for k in z.rows().size():
			await _setting(z, k)
	await hands.click(_word(z._foot, "back"))
	_check(not z.visible, "\"back\" closes them")
	layer.queue_free()


func _setting(z, k: int) -> void:
	var name := str(z.rows()[k][1])
	var y: float = z.row_y(k) + 5.0
	if z.rows()[k][2] == "toggle":
		for i in [0, 1]:
			await hands.click(Vector2(z.CONTROL_X + i * 32.0 + 14.0, y))
			_check(bool(Settings.get_value(name)) == (i == 1), "%s is clicked %s" % [name, "on" if i == 1 else "off"])
	elif name != "":
		await hands.point(Vector2(z.CONTROL_X + 10.0, y))
		await hands.mouse(Vector2(z.CONTROL_X + 10.0, y), true)
		var low := float(Settings.get_value(name))
		await hands.point(Vector2(z.CONTROL_X + z.SLIDER_W * 0.75, y + 20.0), true)
		var high := float(Settings.get_value(name))
		await hands.mouse(Vector2(z.CONTROL_X + z.SLIDER_W * 0.75, y), false)
		_check(low < 0.2 and absf(high - 0.75) < 0.06, "%s is dragged (%.2f to %.2f)" % [name, low, high])


# --- The menus of the game ----------------------------------------------------------------------

func _tabs() -> void:
	print("THE TABS")
	g.packs.open(0)
	await hands.frames(20)
	for n in [1, 0]:
		await hands.click(g.packs.tab_rect(0, n).get_center())
		_check(g.packs.views[0].page == n, "the inventory: %s" % str(g.packs.PAGES[n]))
	g.packs.close(0)
	await hands.frames(10)
	var st = g.stations.screen
	for kind in ["anvil", "workbench", "smelter"]:
		st.open(0, kind)
		await hands.frames(30)
		for n in range(st.tab_rects.size() - 1, -1, -1):
			await hands.click((st.tab_rects[n][0] as Rect2).get_center())
			await hands.frames(8)
			_check(st.page == n, "the %s: tab %d" % [kind, n + 1])
		st.close_by_hand()
		await hands.frames(15)
	var f = g.build_menu
	g._open_weapons(0)
	f._set_tab(0)
	await hands.frames(40)
	for n in [1, 2, 0]:
		await hands.click((f.buttons.get("tab:%d" % n, Rect2(-5, -5, 1, 1)) as Rect2).get_center())
		await hands.frames(8)
		_check(f.tab == n, "the forge: tab %d" % (n + 1))
	f._really_close()
	await hands.frames(20)
	g.pause_menu.open()
	g.pause_menu.open_settings()
	await hands.frames(10)
	await hands.click((g.pause_menu.settings._tab_rects[1] as Rect2).get_center())
	_check(g.pause_menu.settings.page == 1, "the settings under the pause menu")
	g.pause_menu.resume()
	await hands.frames(4)


## Things pulled from the inventory onto the equipment bar with the button held down, and off it again (Darren, 29
## December: "can seem to drag thing onto hotbar like rock anymore"); a click still picks up and the next puts down.
func _drags() -> void:
	print("DRAGGED ONTO THE BAR")
	var packs = g.packs
	var bag = g.tools.bag_of(0)
	for it in [["stone", 20], ["wall_wood", 5], ["potion", 2], ["tin_ore", 3]]:
		bag.add(it[0], it[1])
	packs.open(0)
	await hands.frames(20)
	var slot_of := func(id: String) -> Vector2:
		for n in bag.slots.size():
			if str(bag.slots[n][0]) == id:
				return packs.slot_rect(0, n).get_center()
		return Vector2(-9, -9)
	var drag := func(a: Vector2, b: Vector2) -> void:
		await hands.point(a)
		await hands.mouse(a, true)
		await hands.point(a.lerp(b, 0.5), true)
		await hands.point(b, true)
		await hands.mouse(b, false)
		await hands.frames(2)
	var v = packs.views[0]
	for one in [["stone", 7], ["wall_wood", 5], ["potion", 6]]:
		await drag.call(slot_of.call(one[0]), packs.bar_rect(0, one[1]).get_center())
		_check(g.tools.hotbar_slot(0, one[0]) == one[1] and v.held.is_empty(), "%s is pulled onto slot %d" % [one[0], one[1] + 1])
	await drag.call(packs.bar_rect(0, 7).get_center(), packs.bar_rect(0, 4).get_center())
	_check(g.tools.hotbar_slot(0, "stone") == 4, "and from one slot of the bar to another")
	await drag.call(slot_of.call("tin_ore"), packs.bar_rect(0, 7).get_center())
	_check(g.tools.hotbar_slot(0, "tin_ore") < 0 and v.held.is_empty(), "ore is not for the bar (\"%s\")" % v.note)
	await hands.click(slot_of.call("stone"))
	_check(str(v.held.get("id", "")) == "stone", "a click picks up")
	await hands.click(packs.bar_rect(0, 7).get_center())
	_check(v.held.is_empty() and g.tools.hotbar_slot(0, "stone") == 7, "and the next click puts down")
	for id in ["stone", "wall_wood", "potion"]:
		g.tools.take_off(0, id)
	packs.close(0)
	bag.slots.clear()
	await hands.frames(10)


## A found chest's number, with these things in it, open.
func _found(what: Array) -> int:
	var k := -1
	for n in g.loot.chests.size():
		if k < 0 and not g.loot.is_store(n) and not bool(g.loot.chests[n]["veiled"]):
			k = n
	if int(g.loot.chests[k]["state"]) == 0:
		g.loot.open(k, 0)
	g.loot.chests[k]["state"] = 2
	g.loot.chests[k]["show"] = -1
	g.loot.chests[k]["left"] = what
	g.packs.open_chest(0, k)
	await hands.frames(15)
	return k


func _found_chest() -> void:
	print("A FOUND CHEST")
	var packs = g.packs
	var bag = g.tools.bag_of(0)
	var long := "part:%s:0" % SwingBuild.found_id("greatsword", "epic", "copper", 0, "damage")
	for it in [["tin_ore", 5], ["stone", 14], ["wood", 20], [long, 1]]:
		bag.add(it[0], it[1])
	var k := await _found([[long, 1], ["coins", 35], ["copper_ore", 4], ["feather", 3]])
	var v = packs.views[0]
	_check(packs.chest_look(0) and packs.belt_up() and not packs.bar_lit(0), "it opens in the satchel's look, the equipment bar put away")
	var room: float = packs.SAT_RIGHT - packs.SAT_LEFT
	var words: Array = packs.tag_name_lines(Rarity.name_of(long), room)
	_check(words.size() <= 2 and " ".join(words) == Rarity.name_of(long), "a long name is whole in the tag's two lines (%s)" % str(words))
	for told in ["Things go only into a chest put down at your base.", "Your inventory is full: the rest stays in the chest.", "The chest is full: the rest stays with you."]:
		var said: Array = packs.chest_news(told, 150.0)[1]
		_check(said.size() <= 2 and " ".join(said) == told, "under the chest it says whole: \"%s\"" % told)
	var coins: int = g.loot.purses[0].coins
	await hands.click(packs.chest_rect(0, 1).get_center())
	_check(g.loot.left_in(k, 0).size() == 3 and g.loot.purses[0].coins == coins + 35, "a click on a pocket of the chest takes it")
	await hands.click(packs.slot_rect(0, 0).get_center())
	_check(v.note != "" and v.side == 0 and g.loot.left_in(k, 0).size() == 3, "a click in the bag puts nothing in a found chest, and says so (\"%s\")" % v.note)
	await hands.click(packs.take_all_rect(0).get_center())
	_check(g.loot.left_in(k, 0).is_empty(), "a click on the \"take all\" plate takes everything")
	await hands.frames(40)
	_check(not packs.is_open(0), "and the emptied chest shuts by itself")


func _base_chest() -> void:
	print("THE BASE'S CHEST")
	var packs = g.packs
	var bag = g.tools.bag_of(0)
	g.loot.store_by_cave([["wood", 99], ["wood", 62], ["stone", 99], ["tin_bar", 12], ["meat", 9]])
	var st: int = g.loot.chests.size() - 1
	packs.open_chest(0, st)
	await hands.frames(15)
	_check(packs.chest_look(0) and packs.in_store(0), "it is in the satchel's look too, with its bigger grid")
	var slot := -1
	for n in bag.slots.size():
		if str(bag.slots[n][0]) == "tin_ore":
			slot = n
	await hands.click(packs.slot_rect(0, slot).get_center())
	_check(g.loot.left_in(st, 0).any(func(x): return x[0] == "tin_ore") and bag.count("tin_ore") == 0, "a click on a thing in the bag puts it in")
	var had: int = bag.count("wood")
	await hands.point(packs.chest_rect(0, 0).get_center())
	await hands.click(_word(packs.foot, "take"))
	_check(bag.count("wood") > had, "a click on the word \"take\" takes what the cursor was on")
	await hands.click(_word(packs.foot, "close"))
	_check(not packs.is_open(0), "and one on \"close\" closes it")


func _ten_rows() -> void:
	print("THE BIGGEST BAG")
	var packs = g.packs
	var bag = g.tools.bag_of(0)
	Bag.LAB_PACK = 3
	for x in 60:
		if bag.slots.size() < 60:
			bag.slots.append([["tin_ore", "stone", "wood", "feather"][x % 4], 20])
	await _found([["copper_ore", 4], ["feather", 3]])
	_check(packs.rows_of(0) == 10 and packs.slot_rect(0, 59).end.y < 330.0, "ten rows of slots are on the screen beside a chest")
	var clear := true
	for n in 60:
		clear = clear and not packs.slot_rect(0, n).intersects(packs.chest_rect(0, 0)) and packs.slot_rect(0, n).position.x >= 0.0
	_check(clear, "and stand clear of the chest's own")
	await hands.click(packs.slot_rect(0, 59).get_center())
	_check(packs.views[0].slot == 59, "the last of them is clicked")
	await hands.tap(KEY_TAB)
	_check(not packs.is_open(0), "Tab still closes it")
	bag.slots.resize(8)
	Bag.LAB_PACK = 0


func _satchel() -> void:
	print("THE WORDS UNDER THE INVENTORY")
	var packs = g.packs
	var bag = g.tools.bag_of(0)
	packs.open(0)
	await hands.frames(15)
	await hands.point(packs.slot_rect(0, 5).get_center())
	var had: int = bag.slots.size()
	await hands.click(_word(packs.foot, "drop"))
	_check(bag.slots.size() == had - 1, "\"drop\" is clicked")
	await hands.click(_word(packs.foot, "close"))
	_check(not packs.is_open(0), "and \"close\"")


# --- The wheel (version 172) -----------------------------------------------------------------------
#
# Darren, 29 December: "scrolling through menus like building menu fights with mouse, make mouse unable to scroll and just
# scroll wheel", "pips shop cant scroll eiother".

## A screen with a grid of `cols` and `shown` lines of `lines`: turns of the wheel over its last whole line and back, and
## the mouse over everything on it. `n`: how many things can be picked.
func _wheel_grid(sc, what: String, cols: int, shown: int, lines: int, n: int) -> void:
	await hands.frames(3)
	var over: Vector2 = (sc.rects[0][0] as Rect2).get_center()
	await hands.point(over)
	var most := lines - shown
	var good := true
	for k in most + 2:
		await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
		var to := mini(k + 1, most)
		var under: Array = sc.rects.filter(func(r): return (r[0] as Rect2).has_point(over))
		good = good and int(sc.top) == to and not under.is_empty() and int(under[0][1]) == int(sc.row) and int(sc.row) == to * cols
	_check(good, "%s: each turn of the wheel moves it a line, %d lines to its end and no round again, and the one under the mouse is picked" % [what, most])
	good = true
	for at_end in [true, false]:
		for r in sc.rects.duplicate():
			await hands.point((r[0] as Rect2).get_center())
			good = good and int(sc.row) == int(r[1]) and int(sc.top) == (most if at_end else 0)
		for k in most + 1:
			await hands.click(over, MOUSE_BUTTON_WHEEL_UP)
	_check(good and int(sc.top) == 0, "... pointing at each thing picks it and never moves the list, and the wheel goes back to the top")
	for k in (n - 1) / cols:
		await hands.tap(KEY_DOWN)
	good = int(sc.row) / cols == (n - 1) / cols and int(sc.top) == most
	_check(good, "... and by the keys the list goes after the pick, to its end (row %d, from line %d)" % [int(sc.row), int(sc.top)])


func _wheel() -> void:
	print("THE WHEEL")
	if g.packs.is_open(0):
		g.packs.close(0)
	await hands.frames(4)
	var bag = g.tools.bag_of(0)
	bag.all_seen = true
	for kind in g.stations.RECIPES:
		g.stations.screen.open(0, kind)
		await hands.frames(12)
		var sc = g.stations.screen
		for p in sc.pages().size():
			print("   (%s %d: %d of %d, %d lines)" % [kind, p, sc.keys().size(), sc.unseen(), sc.lines_all()])
			if sc.lines_all() > sc.ROWS:
				await _wheel_grid(sc, "%s, %s" % [kind, sc.page_key()], sc.COLS, sc.ROWS, sc.lines_all(), sc.keys().size())
			sc.flip(1)
		sc.close()
		await hands.frames(4)
	await _dim_slip(bag)
	bag.all_seen = false
	var shop = g.folk.shop
	shop.open(0)
	await hands.frames(4)
	print("   (Pip: %d things)" % shop.items().size())
	await _wheel_grid(shop, "Pip's shop", shop.COLS, shop.ROWS_MOST, ceili(float(shop.items().size()) / float(shop.COLS)), shop.items().size())
	shop.close()
	await _spare_parts()
	await _weapon_forge()


## The spare parts to break down: a list of slips, more than fit.
func _spare_parts() -> void:
	for n in 14:
		var id := SwingBuild.found_id("cliffbone_grip", "common", "tin", n - 7)
		SwingBuild.know(id)
		g.owned[0].append(id)
	var h = g.hall
	h.open(0, "salvage")
	await hands.frames(6)
	var most: int = int(h.list_said[1]) - int(h.list_said[0])
	print("   (spare parts: %d, %d shown)" % [h.list_said[1], h.list_said[0]])
	var over: Vector2 = (h.rects.filter(func(r): return str(r[1]) == "row" or int(r[2]) >= 0)[1][0] as Rect2).get_center()
	await hands.point(over)
	var picked := int(h.blank_row)
	await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
	_check(most > 1 and int(h.list_top) == 1 and int(h.blank_row) == picked + 1, "the wheel moves the spare parts a line and picks the one under the mouse")
	for k in most + 2:
		await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
	_check(int(h.list_top) == most, "... to their end, and no round again")
	for r in h.rects.duplicate():
		await hands.point((r[0] as Rect2).get_center())
	_check(int(h.list_top) == most, "... and pointing along them does not move them")
	h.close()
	await hands.frames(4)


## The weapon forge's cards: the wheel moves the tray a row, the mouse over it or a click on a card does not.
func _weapon_forge() -> void:
	for n in 14:      # (heads enough that the tray has more than it shows)
		var id := SwingBuild.found_id("greatsword", "common", "tin", n - 7)
		SwingBuild.know(id)
		g.owned[0].append(id)
	var f = g.build_menu
	g._open_weapons(0)
	f._set_tab(0)
	await hands.frames(6)
	var over: Vector2 = (f.NL_ROLL as Rect2).get_center() + Vector2(0, 30)
	await hands.point(over)
	var from: float = f.tray_top
	await hands.click(over, MOUSE_BUTTON_WHEEL_DOWN)
	_check(f._tray_most > 0.0 and is_equal_approx(f.tray_top, minf(from + f.TRAY_SCROLL, f._tray_most)), "the wheel moves the forge's cards a row (%.0f of %.0f)" % [f.tray_top, f._tray_most])
	var at: float = f.tray_top
	for n in 6:
		await hands.point((f.NL_ROLL as Rect2).position + Vector2(20.0 + 24.0 * n, 60.0 + 16.0 * n))
	_check(is_equal_approx(f.tray_top, at), "... pointing at them does not")
	await hands.click(over)
	await hands.frames(4)
	_check(is_equal_approx(f.tray_top, at), "... and a click on one leaves them where they lie")
	f.close()
	await hands.frames(4)


## The build page with one recipe not shown yet, so that the dim slip ("1 more") has a row of its own under the last
## whole row: pointing at that row leaves the slips alone (until version 172 they jumped a line), the keys and the wheel
## bring the dim one in.
func _dim_slip(bag) -> void:
	var sc = g.stations.screen
	var needs := {}
	for key in g.stations.all_keys("build", 0):
		for id in g.stations.needs_of(key):
			needs[id] = true
	bag.all_seen = false
	sc.open(0, "build")
	var found := false
	for id in needs:
		bag.seen = needs.duplicate()
		bag.seen.erase(id)
		if bag.count(id) == 0 and sc.unseen() > 0 and sc.keys().size() % sc.COLS == 0 and sc.lines_all() > sc.ROWS:
			found = true
			break
	print("   (a dim slip on a row of its own: %d shown, %d not, %d lines)" % [sc.keys().size(), sc.unseen(), sc.lines_all()])
	if not found:
		sc.close()
		return
	await hands.frames(12)
	var good := true
	for r in sc.rects.duplicate():
		await hands.point((r[0] as Rect2).get_center())
		good = good and int(sc.top) == 0
	_check(good and sc.rects.size() == sc.ROWS * sc.COLS, "pointing at the last whole row does not pull the dim slip in")
	await hands.click(sc.rects[0][0].get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_check(int(sc.top) == 1, "the wheel does")
	await hands.click(sc.rects[0][0].get_center(), MOUSE_BUTTON_WHEEL_UP)
	for k in sc.ROWS - 1:
		await hands.tap(KEY_DOWN)
	_check(int(sc.top) == 1 and int(sc.row) / sc.COLS == sc.ROWS - 1, "and so do the keys, once they come to the last row")
	sc.close()
	await hands.frames(4)
