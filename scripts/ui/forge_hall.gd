extends CanvasLayer
## The forge, as you find it down the cave mouth in the Highlands (version 45).
##
## Two screens (since version 160 on the forge's own stone tablet: scripts/ui/crafted.gd; the role trees wait for theirs):
##
##   THE FORGE     The squad's level, the forge's meter and how much more Memory it needs ("The forge shows how
##                 much more Memory the team needs for the next level", the Game Bible). Under them, what is done
##                 here: GIVE YOUR MEMORY pours everything you carry into the meter; ROLE TREES opens the trees;
##                 WEAPONS AND RUNES opens the forge screen there has always been (scripts/ui/swing_forge.gd).
##                 When a level is reached the forge says its line.
##   ROLE TREES    The four trees side by side, a tree a column: the signature perk on top, three rows of two, the
##                 capstone at the bottom. The words of the perk you are on are underneath, with what a press would
##                 do or why it cannot be learnt yet. R (Y on a controller) forgets every perk for Memory.
##   THE WARHORN   (version 97, fix list item 11: the horn's pieces "are crafted at the forge into the Rusted Warhorn.
##                 Pip no longer mends the horn") While the squad carries a piece of it, a row MAKE THE RUSTED WARHORN
##                 says how many of the three; with all three it joins them, for the bars crown.gd asks (`mend`).
##   BLANK STONES  (version 55; only while you carry one) What a blank rune stone can become: a row for each rune
##                 of the weapon in your hand it could be infused into, one to break a stone down for Memory, and in
##                 co-op one to hand a stone to a teammate (left and right choose who). The rules are loot.gd's.
##                 Since version 124 that is a PASSIVE stone's. An ACTIVE stone has one row, HAND IN THE ACTIVE STONE:
##                 the stone is gone and every player has an active rune to choose, and while you have one to choose
##                 there is a row for each active rune of the weapon in your hand that you cannot fit yet (CHOOSE: ...).
##   THE TWICE THREAD (version 124; only while you carry Rattlecrown's rings) A row HAND IN THE TWICE THREAD: the
##                 rings are gone and everybody playing can thread Twice (and, since version 125, whoever joins
##                 the world later). Both hand-ins UPGRADE THIS WORLD'S FORGE (version 126, Darren: "It's forge
##                 unlocks so need an upgraded forge"): Twice and a chosen rune are had in this world only
##                 (loot.gd `forge_settle`), and the rows and lines say so.
##
## The player who used the cave mouth has the screen; with two players the other one's controls do nothing here.
## The game stands still while it is open, as it does for the forge screen. It is words on the menu kit's plates,
## with the Art builder's roundel, a meter in the Memory bar's own colours, and the four trees' emblems (art/roles/).
##
##   SPARE PARTS   (23 December; since version 163 also without the forge room) A row BREAK DOWN SPARE PARTS: salvage_page.gd.
##
## The rules are scripts/highlands/levels.gd's and perks.gd's; this only shows them and asks for them.

signal closed(i: int)         # the screen has closed; player i had it
signal weapons(i: int)        # player i chose "Weapons and runes": the game opens the forge screen for them
signal travel(i: int)         # player i chose the waystone: the game sends the squad there

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Music := preload("res://scripts/music.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const SCREEN := Vector2(640, 360)
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const EMBER := Color("#f06a40")
const PLATE := Color("#19142a")
const SHADOW := Color(0.06, 0.04, 0.11, 0.9)
const POUR_TIME := 0.9
const Crafted := preload("res://scripts/ui/crafted.gd")
## The forge's own screen on its stone tablet (version 160; the menus thread's numbers, in dots). Every page but the role
## trees' (theirs comes once Darren has been through the perks) is on it.
const TABLET := Rect2(150, 30, 340, 304)
const PLATE_AT := Rect2(162, 38, 316, 22)
const IN_X := 170.0
const IN_W := 300.0
const GROOVE := Rect2(170, 82, 300, 12)      # the Memory meter, cut in the stone
const FLASH_UP := 0.15                       # its light when a level is reached comes up ...
const FLASH_DOWN := 1.2                      # ... and fades away
const FOOT := Vector2(22, 337)               # the buttons' row
const TREES_FOOT := Vector2(18, 331)         # the same on the role trees' page
const ROW_STEP := 26.0                       # a list's rows, apart; closer with more of them ...
const ROW_LEAST := 20.0                      # ... but never under this: then the list scrolls
const NEWS_INK := Color8(246, 226, 160)      # news of the last press, on stone
const ROWS := ["Give your Memory", "Role trees", "Weapons and runes", "Leave"]
const TRAVEL_ROW := "Travel by waystone"     # one more row, above "Leave", once a waystone is lit
const BLANK_ROW := "Blank stones"                 # one more row, above "Weapons and runes", while you carry a blank
const HORN_ROW := "Make the Rusted Warhorn"       # one more row, above those, while the squad carries a piece of it (version 97)
const TWICE_ROW := "Hand in the Twice thread"     # one more row, above the blank stones', while you carry Rattlecrown's rings (version 124)
const KIND_WORDS := {"passive_blank": "passive", "active_blank": "active"}
const Ore := preload("res://scripts/ui/ore_page.gd")             # (a Delver's Ore Knowledge: the capstone's page and row)
const Sparks := preload("res://scripts/ui/sparks_page.gd")       # (its page and its row, while you carry a Forge Spark or have a boost to choose)
const Salvage := preload("res://scripts/ui/salvage_page.gd")     # (its page and its row)
const FIRST_WORDS := "Everything you kill, mine and chop gives Memory. Bring it here and the forge remembers: the whole squad gains a level."
## Under the trees' name.
const TREES_WORDS := "One point for every level of the squad. A row opens once you own a perk from the row above."

const TREE_X := 32.0
const TREE_STEP := 146.0
const TREE_W := 138.0
const HEAD_Y := 62.0
## Version 56 (Darren, 24 November: "a better visual for the level up tree is required. something like borderlands
## trees with icons and connectors"): each tree is drawn as a tree. The signature on top, three rows of two, the
## capstone at the bottom; every perk is a square with its icon, and lines join each row to the next.
const NODE := 20.0                 # a perk's square
const ROW_Y := [90.0, 120.0, 150.0, 180.0, 210.0]    # the top of each row's squares: signature, rows 2 to 4, capstone
const PAIR := 24.0                 # how far a row's two squares stand either side of the tree's middle
const ICONS := "roles/perk_icons.png"     # 16 x 16 stand-ins drawn by Claude (tools/perk_icons/) until the art thread draws them
const INFO := Rect2(32, 236, 576, 86)

var levels                    # scripts/highlands/levels.gd
var loot                      # scripts/highlands/loot.gd, for the blank stones (may be null)
var weapon_name := func(_i): return "weapon"     # what the weapon in player i's hand is called (the game says)
var folk                      # scripts/highlands/folk.gd, for the waystones (may be null)
var players: Array = []
var who := 0                  # the player who has the screen
var is_open := false
var view := "hall"            # "hall", "trees", "blanks", "sparks", "salvage" or "ore"
var at_anvil := false         # it is open at a Field Anvil (delver.gd): the ore's page alone, not the forge's rows
var sure := ""                # the part a second press breaks down (salvage_page.gd)
var blank_row := 0            # the blank stones: the row you are on ...
var give_to := -1             # ... and who a stone would be handed to
var row := 0                  # the hall: the row you are on
var tree := 0                 # the trees: the column ...
var place := 0                # ... and the place in it, 0 (the signature) to 7 (the capstone)
var asking := false           # "Forget your perks?" is up
var note := ""                # a line of news (what a press did, or why it did nothing)
var note_until := -9.0
var flash_at := -9.0          # when a level was last reached: the meter's light
var list_top := 0             # a list longer than the tablet: the first row shown
var foot: Array = []          # for the mouse: the foot's buttons (Plain.foot; not the role trees')
var pour := {}                # the meter running up after a pour: {from, to, t, levels}
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
var rects: Array = []         # for the mouse: [[Rect2, "row" | "perk", a, b]]
var root: Control


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_screen)


## Player i comes to the forge.
## Player i has the screen, on `page` (the forge room's trough opens it on "salvage", if there is anything to break down).
func open(i: int, page := "hall") -> void:
	if is_open or Net.away(i):         # (online it opens on their own computer)
		return
	who = i
	is_open = true
	view = "hall"
	asking = false
	note = ""
	pour = {}
	flash_at = -9.0
	list_top = 0
	opened_at = t
	# On what there is to do: Memory to give, else points to spend, else a blank stone, else the weapons.
	var list := rows()
	# (And before a blank stone, the Twice thread to hand in: version 124.)
	row = 0 if levels.carried(who) > 0 and levels.need(levels.level) > 0.0 else (1 if levels.points(who) > 0 and not levels.trees_wait.shut() else (list.find(TWICE_ROW) if TWICE_ROW in list
		else (list.find(BLANK_ROW) if BLANK_ROW in list else (list.find(Sparks.ROW) if Sparks.ROW in list else list.find("Weapons and runes")))))
	blank_row = 0
	sure = ""
	at_anvil = page == "ore"
	if page == "salvage" and not Salvage.rows(self).is_empty() or at_anvil:
		view = page
	give_to = -1
	root.visible = true
	Net.pause(get_tree(), true)
	Sfx.play(self, "click", -10.0, 0.8)


## The rows of the forge's own screen: what is done here.
func rows() -> Array:
	var out: Array = ROWS.duplicate()
	if _horn_pieces() > 0 and folk != null and folk.crown() != null and not folk.crown().horn:
		out.insert(out.find("Weapons and runes"), HORN_ROW)
	if loot != null and loot.carries_thread(who):
		out.insert(out.find("Weapons and runes"), TWICE_ROW)
	if loot != null and loot.forge_stones(who):
		out.insert(out.find("Weapons and runes"), BLANK_ROW)
	if Sparks.wanted(self):
		out.insert(out.find("Weapons and runes"), Sparks.ROW)
	if Ore.wanted(self):
		out.insert(out.find("Weapons and runes") + 1, Ore.ROW)
	if Salvage.wanted(self):
		out.insert(out.find("Weapons and runes") + 1, Salvage.ROW)
	if folk != null and folk.any_stone_lit():
		out.insert(out.size() - 1, TRAVEL_ROW)
	return out


## How many of the Warhorn's three pieces the squad carries (the most any one of them has: folk.gd `pieces`).
func _horn_pieces() -> int:
	return int(folk.pieces()) if folk != null else 0


## The rows of the blank stones: [{do: "pick" | "none" | "infuse" | "break" | "give" | "hand_in", kind, rune, text,
## right}]. First an active rune to choose, if you have one to choose (version 124: "pick", a row for each active rune
## of the weapon in your hand you cannot fit yet; "none" when there is no such rune). Then a passive stone's rows, as
## they have been since version 55. Last an active stone's one row: hand it in, for everybody.
func blank_rows() -> Array:
	var out: Array = []
	if loot == null:
		return out
	if loot.picks(who) > 0:
		var runes: Array = loot.infusions(who, "active_blank")
		for id in runes:
			out.append({"do": "pick", "kind": "active_blank", "rune": id, "text": "Choose: %s" % str(SwingBuild.FITTINGS[id]["name"]), "right": "an active rune"})
		if runes.is_empty():
			out.append({"do": "none", "kind": "active_blank", "rune": "", "text": "No active rune to choose", "right": "with this weapon"})
	if loot.blanks(who, "passive_blank") > 0:
		var kind := "passive_blank"
		for id in loot.infusions(who, kind):
			out.append({"do": "infuse", "kind": kind, "rune": id, "text": "Infuse: %s" % str(SwingBuild.FITTINGS[id]["name"]), "right": "a passive stone"})
		out.append({"do": "break", "kind": kind, "rune": "", "text": "Break down a passive stone", "right": "+%d Memory" % int(loot.BLANK_MEMORY)})
		if players.size() > 1:
			out.append({"do": "give", "kind": kind, "rune": "", "text": "Hand a passive stone over", "right": "to your friend" if Net.online() else "to player %d" % (_give_target() + 1)})
	if loot.blanks(who, "active_blank") > 0:
		out.append({"do": "hand_in", "kind": "active_blank", "rune": "", "text": "Hand in the active stone", "right": "upgrades this forge"})
	return out


## Who a stone would be handed to: the one chosen with left and right, else the next player.
func _give_target() -> int:
	if give_to < 0 or give_to >= players.size() or give_to == who:
		give_to = (who + 1) % maxi(players.size(), 1)
	return give_to


func close() -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	Net.pause(get_tree(), false)
	closed.emit(who)


func _process(delta: float) -> void:
	t += delta
	if not is_open:
		return
	if not pour.is_empty():
		var before: float = pour["t"]
		pour["t"] = before + delta
		# The meter runs through a whole level: the forge rings as each one is reached.
		var was := _poured(before)
		var now := _poured(float(pour["t"]))
		if floorf(now) > floorf(was) and floorf(now) <= float(pour["to_level"]):
			Sfx.play(self, "anvil", -7.0, 1.4)
			flash_at = t
		if float(pour["t"]) >= POUR_TIME + 0.2:
			pour = {}
	root.queue_redraw()


## Where the running meter is `at` seconds into a pour: the level, and how full the meter is, as one number.
func _poured(at: float) -> float:
	var k := clampf(at / POUR_TIME, 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)
	return lerpf(float(pour["from"]), float(pour["to"]), k)


func say(text: String, seconds := 4.0) -> void:
	note = text
	note_until = t + seconds


# --- Who pressed what ---------------------------------------------------------------------

## Does this press belong to the player who has the screen? (One player has every device.)
func _mine(event: InputEvent) -> bool:
	if Net.online() or players.size() <= 1 or who >= players.size() or not is_instance_valid(players[who]):
		return true
	var inp = players[who].input
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if pad:
		return inp.kind == "pad" and inp.device == event.device
	return inp.kind == "kbm"


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	# Everything is swallowed while the screen is up: the other player's presses too.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if not _mine(event) or Net.hold(self, event):
		return
	if event is InputEventMouseMotion:
		var hit := _under_mouse()
		if not hit.is_empty() and not asking:
			if str(hit[1]) == "row":
				row = int(hit[2])
			elif str(hit[1]) == "blank":
				blank_row = int(hit[2])
			else:
				tree = int(hit[2])
				place = int(hit[3])
		return
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis != JOY_AXIS_LEFT_Y and jm.axis != JOY_AXIS_LEFT_X:
			return
		var key := "%d:%d" % [jm.device, jm.axis]
		if absf(jm.axis_value) < 0.3:
			stick_ready[key] = true
		elif absf(jm.axis_value) > 0.6 and stick_ready.get(key, true):
			stick_ready[key] = false
			var step := 1 if jm.axis_value > 0.0 else -1
			move(step if jm.axis == JOY_AXIS_LEFT_X else 0, step if jm.axis == JOY_AXIS_LEFT_Y else 0)
		return
	if not event.is_pressed() or event.is_echo() or t - opened_at < 0.15:
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: confirm()
			KEY_BACKSPACE, KEY_ESCAPE: go_back()
			KEY_W, KEY_UP: move(0, -1)
			KEY_S, KEY_DOWN: move(0, 1)
			KEY_A, KEY_LEFT: move(-1, 0)
			KEY_D, KEY_RIGHT: move(1, 0)
			KEY_R: ask_forget()
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm()
			JOY_BUTTON_B: go_back()
			JOY_BUTTON_DPAD_UP: move(0, -1)
			JOY_BUTTON_DPAD_DOWN: move(0, 1)
			JOY_BUTTON_DPAD_LEFT: move(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: move(1, 0)
			JOY_BUTTON_Y: ask_forget()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if not asking and not _under_mouse().is_empty():
			confirm()
		elif view != "trees":
			var press := Plain.foot_at(foot, (root.make_input_local(event) as InputEventMouseButton).position)
			if not press.is_empty() and str(press[1]) in ["esc", "pad_b"]:
				go_back()
			elif not press.is_empty() and str(press[1]) in ["e", "pad_a"]:
				confirm()


func _under_mouse() -> Array:
	var m := root.get_local_mouse_position()
	for r in rects:
		if (r[0] as Rect2).has_point(m):
			return r
	return []


# --- What a press here does to the game (version 154) -------------------------------------
#
# The screen only shows and asks. What changes the game is `do_for`, one name for each thing: online it runs on both
# computers on the same tick, and what came of it is told to the screen that asked (scripts/net/net.gd `act`).

const NET_NAME := "hall"
const NET_ACTS := ["do_for", "weapons_for", "travel_for"]


func do_for(i: int, what: String, arg):
	match what:
		"forget":
			return levels.forget(i)
		"learn":
			return levels.learn(i, str(arg))
		"pour":
			var got: Dictionary = levels.pour(i)
			if folk != null and int(got["poured"]) > 0:
				folk.smith_will_say("smith_memory")     # (version 136: the first time, as you leave the forge)
			if int(got["levels"]) > 0:
				_tell_friends(i, "The squad is level %d. You have %s %s." % [levels.level, "a point" if int(got["levels"]) == 1 else "%d points" % int(got["levels"]), "kept for the role trees" if levels.trees_wait.shut() else "to spend at the forge"])
			return got
		"twice":
			var why: String = loot.hand_in_thread(i)
			if why == "":
				if folk != null:
					folk.smith_will_say("smith_crown_thread")     # (version 136: as you leave the forge)
				_tell_friends(i, "Your friend handed in the Twice thread. This world's forge has it now.")
			return why
		"horn":
			var why: String = folk.crown().mend(i)
			if why == "":
				_tell_friends(i, "Your friend made the Rusted Warhorn.")
			return why
		"pick":
			return loot.pick_rune(i, str(arg))
		"hand_in":
			var why: String = loot.hand_in_stone(i)
			if why == "":
				_tell_friends(i, "Your friend handed in an active stone. You have an active rune to choose at the forge.")
			return why
		"infuse":
			return loot.infuse(i, "passive_blank", str(arg))
		"break":
			return loot.break_down(i, "passive_blank")
		"give":
			var why: String = loot.hand_over(i, int(arg), "passive_blank")
			if why == "" and int(arg) == Net.me():
				_tell_friends(i, "Your friend gave you a passive stone.")
			return why
		"spark":
			var why: String = Sparks.of(self).hand_in(i)
			if why == "":
				_tell_friends(i, "Your friend handed in a Forge Spark. You have a lasting boost to choose at the forge.")
			return why
		"ore":
			return Ore.of(self).pick(i, str(arg))
		"boost":
			return Sparks.of(self).choose(i, str(arg))
		"salvage":
			return Salvage.Salvage.break_down(folk.game, i, str(arg))
	return ""


## Online: a line on the OTHER players' screens about what player i just did here for everybody.
func _tell_friends(i: int, text: String) -> void:
	if loot != null and Net.away(i):
		loot.tell(text, 6.0)


func ask(what: String, arg = "", then := Callable()) -> void:
	Net.act(self, "do_for", who, [what, arg], then)


## Player i goes on from here to weapons and runes, or off by waystone (online both computers have to know).
func weapons_for(i: int) -> void:
	weapons.emit(i)


func travel_for(i: int) -> void:
	travel.emit(i)


func _go_on(where: String) -> void:
	if Net.online():
		Net.act(self, where, who, [], func(_n): close())      # (it stays up for the few ticks the asking takes)
		return
	var i := who
	close()
	call(where, i)


## A press that came to nothing: why, in words.
func _no(why: String, seconds := 2.5) -> void:
	Sfx.play(self, "click", -14.0, 0.7)
	say(why, seconds)


# --- What the presses do ------------------------------------------------------------------

func move(dx: int, dy: int) -> void:
	if asking:
		return
	if view == "hall":
		if dy != 0:
			row = posmod(row + dy, rows().size())
			Sfx.play(self, "click", -16.0)
		return
	if view == "blanks" or view == "sparks" or view == "salvage" or view == "ore":
		var list: Array = blank_rows() if view == "blanks" else (Sparks.rows(self) if view == "sparks" else (Ore.rows(self) if view == "ore" else Salvage.rows(self)))
		if list.is_empty():
			return
		if dy != 0:
			blank_row = posmod(blank_row + dy, list.size())
			sure = ""
			Sfx.play(self, "click", -16.0)
		elif dx != 0 and view != "salvage" and str(list[clampi(blank_row, 0, list.size() - 1)]["do"]) == "give" and players.size() > 2:
			var to := _give_target()
			for k in players.size():
				to = posmod(to + dx, players.size())
				if to != who and is_instance_valid(players[to]):
					break
			give_to = to
			Sfx.play(self, "click", -16.0)
		return
	# The trees are drawn as trees (version 56): up and down go row to row, keeping to the side you are on; left and
	# right go square to square along the row, on into the next tree.
	var r: int = Perks.ROWS[place]
	var side := (place - 1) % 2 if r > 0 and r < Perks.CAPSTONE else 0
	if dx != 0:
		if r > 0 and r < Perks.CAPSTONE:
			var along := posmod(tree * 2 + side + dx, Perks.TREES.size() * 2)
			tree = along / 2
			side = along % 2
		else:
			tree = posmod(tree + dx, Perks.TREES.size())
	r = clampi(r + dy, 0, Perks.CAPSTONE)
	place = 0 if r == 0 else (7 if r == Perks.CAPSTONE else 1 + (r - 1) * 2 + side)
	if dx != 0 or dy != 0:
		Sfx.play(self, "click", -16.0)


## The perk the trees' cursor is on.
func perk_on() -> String:
	return str(Perks.TREE[Perks.TREES[tree]][place])


func confirm() -> void:
	if asking:
		asking = false
		var had: int = (levels.perks[who] as Array).size()
		var cost: int = levels.forget_cost(who)
		ask("forget", "", func(done):
			if done:
				Sfx.play(self, "anvil", -8.0, 0.7)
				say("Forgotten: %d %s to spend again, for %d Memory." % [had, "point" if had == 1 else "points", cost]))
		return
	if view == "blanks":
		_blank_do()
		return
	if view == "sparks":
		Sparks.press(self)
		return
	if view == "ore":
		Ore.press(self)
		return
	if view == "salvage":
		Salvage.press(self)
		return
	if view == "trees":
		var id := perk_on()
		ask("learn", id, func(why):
			if str(why) == "":
				Sfx.play(self, "pickup", -8.0, 1.2)
				say("%s learnt." % Perks.name_of(id))
			else:
				_no(str(why)))
		return
	match str(rows()[clampi(row, 0, rows().size() - 1)]):
		"Give your Memory":
			_give()
		"Role trees":
			if levels.trees_wait.shut():
				_no(levels.trees_wait.why())
				return
			view = "trees"
			note = ""
			Sfx.play(self, "click", -8.0)
		BLANK_ROW:
			view = "blanks"
			note = ""
			blank_row = 0
			Sfx.play(self, "click", -8.0)
		Sparks.ROW:
			view = "sparks"
			note = ""
			blank_row = 0
			Sfx.play(self, "click", -8.0)
		Ore.ROW:
			view = "ore"
			note = ""
			blank_row = 0
			Sfx.play(self, "click", -8.0)
		Salvage.ROW:
			view = "salvage"
			note = ""
			sure = ""
			blank_row = 0
			Sfx.play(self, "click", -8.0)
		TWICE_ROW:
			ask("twice", "", func(why):
				if str(why) != "":
					_no(str(why), 3.0)
					return
				Sfx.play(self, "anvil", -8.0, 1.2)
				say("This world's forge has Twice now. Fit it under Weapons and runes.", 8.0)
				row = clampi(rows().find("Weapons and runes"), 0, rows().size() - 1))
		HORN_ROW:
			ask("horn", "", func(why):
				if str(why) != "":
					_no(str(why), 3.0)
					return
				Sfx.play(self, "anvil", -8.0, 1.1)
				say("The Rusted Warhorn is made. Blow it at the Scrapyard gate.")
				row = clampi(row, 0, rows().size() - 1))
		"Weapons and runes":
			_go_on("weapons_for")
		TRAVEL_ROW:
			_go_on("travel_for")
		_:
			Sfx.play(self, "click", -14.0, 0.7)
			close()


## GIVE YOUR MEMORY: everything you carry goes into the forge.
func _give() -> void:
	if levels.need(levels.level) <= 0.0:
		Sfx.play(self, "click", -14.0, 0.7)
		say("The forge remembers all it can for now.")
		return
	if levels.carried(who) <= 0:
		Sfx.play(self, "click", -14.0, 0.7)
		say("You carry no Memory. Everything you kill, mine and chop gives some.")
		return
	ask("pour", "", func(got): _poured_in(got))


## The Memory is in: the meter runs up.
func _poured_in(got: Dictionary) -> void:
	var to: float = float(levels.level) + (levels.banked / levels.need(levels.level) if levels.need(levels.level) > 0.0 else 0.0)
	pour = {"from": float(got["from"]) + float(got["was"]), "to": to, "to_level": levels.level, "t": 0.0, "levels": int(got["levels"])}
	Sfx.play(self, "pickup", -8.0, 0.9)
	if int(got["levels"]) > 0:
		Music.sting(self, "sting_level_up")     # (version 136)
		say("The squad is level %d. Everyone has %s %s." % [levels.level, "a point" if int(got["levels"]) == 1 else "%d points" % int(got["levels"]), "kept for the role trees" if levels.trees_wait.shut() else "to spend"], 8.0)
		if levels.points(who) > 0 and not levels.trees_wait.shut():
			row = 1
	else:
		say("You gave %d Memory." % int(got["poured"]))


## BLANK STONES: what the row you are on does.
func _blank_do() -> void:
	var list := blank_rows()
	if list.is_empty():
		go_back()
		return
	var r: Dictionary = list[clampi(blank_row, 0, list.size() - 1)]
	var kind := str(r["kind"])
	match str(r["do"]):
		"pick":
			ask("pick", str(r["rune"]), func(why):
				if str(why) == "":
					Sfx.play(self, "anvil", -8.0, 1.2)
					say("%s is yours. Fit it in a seat under Weapons and runes." % str(SwingBuild.FITTINGS[r["rune"]]["name"]), 6.0)
				else:
					_no(str(why))
				_blank_after())
		"none":
			Sfx.play(self, "click", -14.0, 0.7)
			say("Come back with another weapon in your hand.", 3.0)
		"hand_in":
			ask("hand_in", "", func(why):
				if str(why) == "":
					Sfx.play(self, "anvil", -8.0, 1.1)
					say("This world's forge is upgraded. %s." % ("Everyone has an active rune to choose" if players.size() > 1 else "You have an active rune to choose"), 6.0)
					blank_row = 0
				else:
					_no(str(why))
				_blank_after())
		"infuse":
			ask("infuse", str(r["rune"]), func(why):
				if str(why) == "":
					Sfx.play(self, "anvil", -8.0, 1.2)
					say("%s is yours. Fit it under Weapons and runes." % str(SwingBuild.FITTINGS[r["rune"]]["name"]), 6.0)
				else:
					_no(str(why))
				_blank_after())
		"break":
			ask("break", "", func(m):
				Sfx.play(self, "pickup", -8.0, 0.9)
				say("Broken down: %d Memory to give." % int(m))
				_blank_after())
		"give":
			var to := _give_target()
			ask("give", to, func(why):
				if str(why) == "":
					Sfx.play(self, "pickup", -8.0, 1.1)
					say(("Your friend has your %s stone." % str(KIND_WORDS[kind])) if Net.online() else "Player %d has your %s stone." % [to + 1, str(KIND_WORDS[kind])])
				else:
					_no(str(why))
				_blank_after())


## With no stones left, back to the forge's own rows.
func _blank_after() -> void:
	var left := blank_rows()
	if left.is_empty():
		view = "hall"
		row = clampi(rows().find("Weapons and runes"), 0, rows().size() - 1)
	else:
		blank_row = clampi(blank_row, 0, left.size() - 1)


func go_back() -> void:
	Sfx.play(self, "click", -14.0, 0.7)
	if asking:
		asking = false
	elif view == "trees" or view == "blanks" or view == "sparks" or view == "salvage" or (view == "ore" and not at_anvil):
		if view == "ore":
			row = clampi(rows().find(Ore.ROW), 0, rows().size() - 1)
		if view == "blanks":
			row = clampi(rows().find(BLANK_ROW), 0, rows().size() - 1) if BLANK_ROW in rows() else row
		if view == "salvage":
			row = clampi(rows().find(Salvage.ROW), 0, rows().size() - 1) if Salvage.ROW in rows() else row
		if view == "sparks":
			row = clampi(rows().find(Sparks.ROW), 0, rows().size() - 1) if Sparks.ROW in rows() else row
		view = "hall"
		note = ""
	else:
		close()


## R (Y on a controller), on the trees: forget every perk, for Memory you carry.
func ask_forget() -> void:
	if view != "trees" or asking:
		return
	var had: int = (levels.perks[who] as Array).size()
	if had == 0:
		say("You have no perks to forget.", 2.5)
	elif levels.carried(who) < levels.forget_cost(who):
		say("Forgetting your %s costs %d Memory. You carry %d." % ["perk" if had == 1 else "%d perks" % had, levels.forget_cost(who), levels.carried(who)])
	else:
		asking = true
	Sfx.play(self, "click", -12.0, 0.8)


# --- Drawing ------------------------------------------------------------------------------

func _words(f: Font, at: Vector2, text: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(f, at + Vector2(1, 1), text, align, width, size, Color(SHADOW, SHADOW.a * col.a))
	root.draw_string(f, at, text, align, width, size, col)


func _width(f: Font, text: String, size: int) -> float:
	return ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


## Words broken into lines no wider than `width`.
static func lines_of(f: Font, text: String, size: int, width: float) -> Array:
	var lines: Array = []
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			lines.append(line)
			line = word
		else:
			line = longer
	if line != "":
		lines.append(line)
	return lines


func _draw_screen() -> void:
	if not is_open or levels == null:
		return
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	rects = []
	if view != "trees":
		Crafted.backdrop(root, 140.0 / 255.0)
		match view:
			"hall": _draw_hall(silk)
			"blanks": _draw_blanks()
			"sparks": Sparks.draw(self)
			"ore": Ore.draw(self)
			"salvage": Salvage.draw(self)
		var pad := Crafted.on_pad(players, who)
		var items := [["pad_a" if pad else "e", "do it"], ["pad_b" if pad else "esc", "leave" if view == "hall" or at_anvil else "back"]]
		if view == "blanks" and players.size() > 2:
			items.insert(1, ["stick_l" if pad else "key:A D", "who to"])
		foot = Plain.foot(root, FOOT, items)
		return
	# The role trees, as they were (their own new screen waits for the perks).
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.72))
	_draw_trees(silk, pix)
	# The bottom band: what the buttons do.
	for band in 3:
		root.draw_rect(Rect2(0, SCREEN.y - 32 + 2 * band, SCREEN.x, 32 - 2 * band), Color(PLATE, 0.5))
	# (Version 166: the new menus' button pictures, for whichever was touched last. Only this row: the page keeps its look
	# until Darren has one he likes.)
	if asking:
		_draw_asking(silk, pix)
	else:
		Plain.prompts(root, TREES_FOOT, trees_items())


## What the buttons do on the role trees' page: [the button's picture, the word].
func trees_items() -> Array:
	var pad := Crafted.on_pad(players, who)
	if asking:
		return [["pad_a" if pad else "e", "forget them"], ["pad_b" if pad else "esc", "keep them"]]
	return [["stick_l" if pad else "key:W A S D", "choose"], ["pad_a" if pad else "e", "learn"],
		["pad_y" if pad else "r", "forget them all"], ["pad_b" if pad else "esc", "back"]]


## The stone tablet with a page's name on its plate.
func tablet(title: String) -> void:
	Crafted.piece(root, "tablet", TABLET)
	Crafted.plate(root, PLATE_AT, title)


## A page of its own under the forge's (blank stones, Sparks, spare parts): its name, whose it is, and what it is about
## beside a small picture. How far down its rows may begin.
func sub_page(title: String, picture: String, words: String) -> float:
	tablet(title)
	var y := PLATE_AT.end.y + 5.0
	if players.size() > 1:
		Crafted.whose(root, Vector2(IN_X, y), players, who, IN_W, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 10.0
	var x := IN_X
	if picture != "":
		ItemArt.draw(root, picture, Vector2(x, y + 2.0))
		x += 22.0
	var told := Plain.lines(words, "text", IN_X + IN_W - x)
	var n := mini(told.size(), 3)
	for k in n:
		Plain.text(root, Vector2(x, y + 1.0 + 12.0 * float(k)), str(told[k]), "text", Crafted.PALE)
	return y + 8.0 + 12.0 * float(maxi(n, 2))


## A list of `n` rows between two heights, the picked one always in view, with a mark where there is more. `one` draws
## row k: one.call(k, where, picked).
func slips(n: int, picked: int, from: float, to: float, what: String, one: Callable) -> void:
	if n <= 0:
		return
	var step := clampf(floorf((to - from) / float(n)), ROW_LEAST, ROW_STEP)
	var shown := mini(n, floori((to - from) / step))
	if shown < n:
		step = maxf(step, floorf((to - from) / float(shown)))
	list_top = clampi(clampi(list_top, picked - shown + 1, picked), 0, n - shown)
	for k in range(list_top, list_top + shown):
		var r := Rect2(IN_X, from + float(k - list_top) * step, IN_W, step - 4.0)
		rects.append([r, what, k, 0])
		one.call(k, r, k == picked)
	if list_top > 0:
		Crafted.mark(root, "more_above", Vector2(TABLET.end.x - 16.0, from + 2.0))
	if list_top + shown < n:
		Crafted.mark(root, "more_below", Vector2(TABLET.end.x - 16.0, from + step * float(shown) - 10.0))


## Words at the tablet's foot, `most` lines at the most: what the picked row does, or for a while the news of a press.
func foot_words(about: String, most := 3, room := IN_W) -> void:
	var news := t < note_until and note != ""
	var told := Plain.lines(note if news else about, "text", IN_W if news else room)
	for n in mini(told.size(), most):
		Plain.text(root, Vector2(IN_X, TABLET.end.y - 10.0 - 12.0 * float(most - n)), str(told[n]), "text", NEWS_INK if news else Crafted.PALE)


## The squad's level in its roundel, with its top left corner at `at`.
func _badge(at: Vector2, level: int, silk: Font) -> void:
	if ItemArt.draw(root, "level_badge", at) == Vector2.ZERO:
		root.draw_rect(Rect2(at, Vector2(15, 13)), PLATE)
	var words := str(level)
	root.draw_string(silk, at + Vector2(3.0 + floorf((9.0 - _width(silk, words, 8)) * 0.5) + 1.0, 10.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)


func _draw_hall(silk: Font) -> void:
	var list := rows()
	var quote := list.size() <= 6              # (with more rows there is no room for the forge's line)
	tablet("The forge")
	var x := IN_X
	var w := IN_W

	# The level and the meter. While a pour runs, they are where the pour has got to.
	var level: int = levels.level
	var need: float = levels.need(level)
	var frac: float = levels.banked / need if need > 0.0 else 0.0
	if not pour.is_empty():
		var at := _poured(float(pour["t"]))
		if at < float(pour["to"]) - 0.0005:
			level = int(floorf(at))
			frac = at - floorf(at)
			need = levels.need(level)
	_badge(Vector2(x, 66.0), level, silk)
	Plain.text(root, Vector2(x + 21.0, 67.0), "Squad level %d" % level, "caps", Crafted.PALE)
	Crafted.whose(root, Vector2(x, 67.0), players, who, w, HORIZONTAL_ALIGNMENT_RIGHT)
	Crafted.piece(root, "groove", GROOVE)
	var inner := GROOVE.grow(-2.0)
	var fw := roundf(inner.size.x * clampf(frac, 0.0, 1.0))
	if fw > 0.0:
		Crafted.piece(root, "groove_fill", Rect2(inner.position, Vector2(maxf(fw, 6.0), inner.size.y)))
	for q in [0.25, 0.5, 0.75]:
		root.draw_rect(Rect2(inner.position.x + roundf(inner.size.x * q), inner.position.y, 1, inner.size.y), Crafted._ink("groove_cut"))
	# A level has just been reached: the groove lights up and fades (its ends fade too: no light is ever cut off).
	var since := t - flash_at
	var lit_up := clampf(since / FLASH_UP, 0.0, 1.0) * clampf(1.0 - (since - FLASH_UP) / FLASH_DOWN, 0.0, 1.0) if since >= 0.0 else 0.0
	if lit_up > 0.0:
		Crafted.piece(root, "groove_flash", Rect2(GROOVE.position - Vector2(8, 8), GROOVE.size + Vector2(16, 16)), Color(1, 1, 1, lit_up))
	# The same in words, for the whole squad (while a pour runs, where the pour has got to).
	var said := "The forge remembers all it can for now."
	if need > 0.0:
		var n := float(levels.squad())
		var holds := roundi(frac * need * n)
		var needs := roundi(need * n)
		said = "%d of %d Memory. It needs %d more for level %d" % [holds, needs, maxi(needs - holds, 0), level + 1]
		said += ": %d from each of you." % ceili(need * (1.0 - frac)) if players.size() > 1 else "."
	var news := t < note_until and note != ""
	var told := Plain.lines(note if news and not quote else said, "text", w)      # (with many rows the news stands here)
	for n in mini(told.size(), 2):
		Plain.text(root, Vector2(x, 96.0 + 12.0 * float(n)), str(told[n]), "text", NEWS_INK if news and not quote else Crafted.PALE)

	# What is done here.
	var carried: int = levels.carried(who)
	var points: int = levels.points(who)
	var rights := {"Give your Memory": "You carry %d" % carried if carried > 0 else "You carry none",
		"Role trees": levels.trees_wait.row_words() if levels.trees_wait.shut() else "1 point to spend" if points == 1 else ("%d points to spend" % points if points > 1 else "No points to spend"),
		TRAVEL_ROW: "To a stone you mended", BLANK_ROW: _stones_words(), HORN_ROW: "%d of 3 pieces" % _horn_pieces(), TWICE_ROW: "Upgrades this forge", Sparks.ROW: Sparks.right(self), Ore.ROW: Ore.right(self), Salvage.ROW: Salvage.right(self)}
	var from := 130.0 if list.size() <= 7 else 126.0
	slips(list.size(), row, from, TABLET.end.y - (58.0 if quote else 8.0), "row", func(k: int, r: Rect2, on: bool):
		var what := str(list[k])
		var lit: bool = (k == 0 and carried > 0 and levels.need(levels.level) > 0.0) or (k == 1 and points > 0 and not levels.trees_wait.shut()) or what in [BLANK_ROW, TWICE_ROW, Sparks.ROW] or (what == Ore.ROW and Ore.to_do(self)) \
			or (what == HORN_ROW and _horn_pieces() >= 3)
		Crafted.slip_row(root, r, on, what, [[str(rights.get(what, "")), Crafted.TO_DO if lit else Crafted.INK2, "bold" if lit else "text"]]))

	# The forge's own words: the line of the level the squad has reached. For a while, the news of a press in their place.
	if quote and news:
		foot_words("", 3)
	elif quote:
		Plain.text(root, Vector2(x, TABLET.end.y - 58.0), "The forge", "caps", Crafted.PALE2)
		foot_words("\"" + levels.line_for(level) + "\"" if level >= 1 else FIRST_WORDS, 3)


## "2 passive, 1 active": the blank stones player `who` carries.
func _carry_words() -> String:
	if loot == null:
		return ""
	var bits: Array = []
	for kind in ["passive_blank", "active_blank"]:
		if loot.blanks(who, kind) > 0:
			bits.append("%d %s" % [loot.blanks(who, kind), str(KIND_WORDS[kind])])
	return ", ".join(bits)


## The hall's words beside the blank stones' row: what you carry, or the rune you have to choose (version 124).
func _stones_words() -> String:
	if loot != null and loot.picks(who) > 0:
		return "A rune to choose" if loot.picks(who) == 1 else "%d runes to choose" % loot.picks(who)
	return _carry_words()


## The line under the blank stones' name.
func _stones_tell() -> String:
	var carry := _carry_words()
	var n: int = loot.picks(who) if loot != null else 0
	var choose := "an active rune to choose" if n == 1 else "%d active runes to choose" % n
	var weapon := str(weapon_name.call(who))
	if n > 0 and carry != "":
		return "You carry %s, and have %s: one of the %s in your hand." % [carry, choose, weapon]
	if n > 0:
		return "You have %s: one of the %s in your hand, yours in this world." % [choose, weapon]
	# (An active stone is not made into a rune any more: it is handed in, for everybody. Version 124.)
	var passive: int = loot.blanks(who, "passive_blank") if loot != null else 0
	var active: int = loot.blanks(who, "active_blank") if loot != null else 0
	if active > 0 and passive > 0:
		return "You carry %s. A passive stone becomes a rune of the %s in your hand; an active stone is handed in." % [carry, weapon]
	if active > 0:
		return "You carry %s. An active stone is handed in here: %s a new active rune." % [carry, "every player may then choose" if players.size() > 1 else "you may then choose"]
	return "You carry %s. A stone becomes a rune of the %s in your hand, yours for good." % [carry, weapon]


func _draw_blanks() -> void:
	var list := blank_rows()
	var from := sub_page("Blank stones", "item_passive_blank", _stones_tell())
	slips(list.size(), clampi(blank_row, 0, maxi(list.size() - 1, 0)), from, TABLET.end.y - 50.0, "blank", func(k: int, r: Rect2, on: bool):
		Crafted.slip_row(root, r, on, str(list[k]["text"]), [[str(list[k]["right"]), Crafted.INK2]]))
	# What the row you are on does, in words.
	var about := ""
	if not list.is_empty():
		var on_row: Dictionary = list[clampi(blank_row, 0, list.size() - 1)]
		match str(on_row["do"]):
			"infuse", "pick":
				about = str(SwingBuild.FITTINGS[on_row["rune"]].get("desc", ""))
			"none":
				about = "You can fit every active rune of your %s already. Your choice waits: come back with another weapon in your hand." % str(weapon_name.call(who))
			"hand_in":
				about = "The stone is gone, and %s, here at the forge. It works once it is fitted in a seat." % ("every player may choose one new active rune of the weapon in their hand" if players.size() > 1 else "you may choose one new active rune of the weapon in your hand")
			"break":
				about = "The stone is gone, and its Memory is yours to give to the forge."
			"give":
				about = "The stone goes into player %d's inventory.%s" % [_give_target() + 1, " Left and right choose who." if players.size() > 2 else ""]
		if str(on_row["kind"]) == "passive_blank" and loot.infusions(who, str(on_row["kind"])).is_empty() and str(on_row["do"]) != "infuse" and loot.blanks(who, str(on_row["kind"])) > 0:
			about += " You can fit every %s rune of your %s already." % [str(KIND_WORDS[on_row["kind"]]), str(weapon_name.call(who))]
	foot_words(about)


func _draw_trees(silk: Font, pix: Font) -> void:
	var plate := Rect2(16, 12, 608, 316)
	if not Art.draw_nine(root, "swing/ui/panel.png", plate, 8):
		root.draw_rect(plate, PLATE)
	var mine: Array = levels.perks[who]
	var awake: Array = levels.awake(who)
	var points: int = levels.points(who)
	_words(silk, Vector2(32, 38), "ROLE TREES", 16, AMBER)
	var head := "SQUAD LEVEL %d     %s" % [levels.level, "1 POINT TO SPEND" if points == 1 else "%d POINTS TO SPEND" % points]
	_words(silk, Vector2(32, 38), head, 8, AMBER if points > 0 else DIM, 576.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_words(pix, Vector2(32, 54), TREES_WORDS, Art.TEXT_SIZE, INK)
	if players.size() > 1:
		_words(silk, Vector2(32, 26), "PLAYER %d" % (who + 1), 8, Art.PLAYER_COLORS[who % Art.PLAYER_COLORS.size()], 576.0, HORIZONTAL_ALIGNMENT_RIGHT)

	var icons := Art.texture(ICONS)
	var order: Array = Art.json(ICONS.replace(".png", ".json")).get("order", [])
	for c in Perks.TREES.size():
		var tree_id := str(Perks.TREES[c])
		var x := TREE_X + float(c) * TREE_STEP
		# The column's head: the tree's emblem, its name, and what it is for.
		var lead := 20.0 if ItemArt.draw(root, "emblem_" + tree_id, Vector2(x, HEAD_Y)) != Vector2.ZERO else 0.0
		_words(silk, Vector2(x + lead, HEAD_Y + 8.0), str(Perks.TREE_NAMES[tree_id]).to_upper(), 8, AMBER if c == tree else INK)
		_words(pix, Vector2(x + lead, HEAD_Y + 19.0), str(Perks.TREE_DOES[tree_id]), Art.TEXT_SIZE, DIM)
		# The lines first, under the squares: each row to the next, lit where the way is open to you.
		var mid := x + TREE_W * 0.5
		var in_tree := Perks.in_tree(mine, tree_id)
		for r in Perks.CAPSTONE:
			var from := [0] if r == 0 else [1 + (r - 1) * 2, 2 + (r - 1) * 2]
			var open := false
			for k in from:
				if str(Perks.TREE[tree_id][k]) in mine:
					open = true
			if r + 1 == Perks.CAPSTONE:
				open = in_tree >= Perks.CAPSTONE_NEEDS
			_draw_link(r, mid, from, mine, tree_id, open)
		for k in 8:
			var id := str(Perks.TREE[tree_id][k])
			var rr := node_rect(c, k)
			var on := c == tree and k == place
			rects.append([rr.grow(3.0), "perk", c, k])
			var have := id in mine
			var up := id in awake
			var can := Perks.why_not(id, mine, points) == ""
			var built := Perks.built(id)
			# Yours and awake: amber. Yours and asleep in this world: dim. Yours to learn now: pale, with an amber
			# corner. Not open yet: faint. Not built yet: fainter still.
			var col := AMBER if up else (DIM if have else (INK if can else FAINT))
			var a := 1.0 if (have or can or built) else 0.45
			root.draw_rect(rr, Color("#232238") if (have or can) else PLATE)
			root.draw_rect(rr, Color(col, a), false, 1.0)
			var n := order.find(id)
			if icons != null and n >= 0:
				root.draw_texture_rect_region(icons, Rect2(rr.position + Vector2(2, 2), Vector2(16, 16)), Rect2(float(n % 8) * 16.0, float(n / 8) * 16.0, 16, 16), Color(col, a))
			if can and not have:
				root.draw_rect(Rect2(rr.end.x - 4.0, rr.position.y + 1.0, 3, 3), AMBER)
			if on:
				var f := rr.grow(2.0)
				root.draw_rect(f, AMBER, false, 1.0)
				var arrow := Art.texture("swing/ui/cursor.png")
				if arrow != null:
					root.draw_texture(arrow, Vector2(f.position.x - float(arrow.get_width()) - 2.0 + (1.0 if fmod(t, 0.8) < 0.4 else 0.0), rr.position.y + 6.0))

	# The perk the cursor is on, in words.
	if not Art.draw_nine(root, "swing/ui/well.png", INFO, 3):
		root.draw_rect(INFO, FAINT, false, 1.0)
	var on_id := perk_on()
	var on_tree := str(Perks.TREES[tree])
	var ix := INFO.position.x + 10.0
	var iy := INFO.position.y
	_words(silk, Vector2(ix, iy + 14.0), Perks.name_of(on_id).to_upper(), 8, AMBER)
	var where := "%s, %s" % [str(Perks.TREE_NAMES[on_tree]), str(Perks.ROW_NAMES[Perks.ROWS[place]]).to_lower()]
	_words(pix, Vector2(ix + _width(silk, Perks.name_of(on_id).to_upper(), 8) + 10.0, iy + 14.0), where, Art.TEXT_SIZE, DIM)
	var state := ""
	var state_col := DIM
	if on_id in awake:
		state = "Yours."
		state_col = AMBER
	elif on_id in mine:
		state = "Yours, but asleep: this world's forge is only level %d." % levels.level
	else:
		var why := Perks.why_not(on_id, mine, points)
		state = "Learn it for 1 point." if why == "" else why
		state_col = AMBER if why == "" else DIM
	if t < note_until and note != "":
		state = note
		state_col = AMBER
	_words(pix, Vector2(ix, iy + 14.0), state, Art.TEXT_SIZE, state_col, INFO.size.x - 20.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var lines := lines_of(pix, Perks.text_of(on_id), Art.TEXT_SIZE, INFO.size.x - 20.0)
	for n in mini(lines.size(), 5):
		_words(pix, Vector2(ix, iy + 30.0 + 12.0 * float(n)), str(lines[n]), Art.TEXT_SIZE, INK)


## Where perk k of tree column c is drawn (version 56): the signature on top, three rows of two, the capstone.
func node_rect(c: int, k: int) -> Rect2:
	var mid := TREE_X + float(c) * TREE_STEP + TREE_W * 0.5
	var r: int = Perks.ROWS[k]
	var cx := mid
	if r > 0 and r < Perks.CAPSTONE:
		cx = mid - PAIR if (k - 1) % 2 == 0 else mid + PAIR
	return Rect2(roundf(cx - NODE * 0.5), ROW_Y[r], NODE, NODE)


## The lines from row r (the squares `from`) down to the next row: a short line out of each square, a bar across,
## and a short line into each square below. Lit amber when the row below is open to you, faint while it is not.
func _draw_link(r: int, mid: float, from: Array, mine: Array, tree_id: String, open: bool) -> void:
	var lit := Color(AMBER, 0.85)
	var dark := Color(FAINT, 0.8)
	var top: float = ROW_Y[r] + NODE
	var bottom: float = ROW_Y[r + 1]
	var bar := roundf((top + bottom) * 0.5)
	var to := [mid] if r + 1 == Perks.CAPSTONE else [mid - PAIR, mid + PAIR]
	var xs: Array = []
	for k in from:
		var x := roundf(mid if r == 0 else (mid - PAIR if (int(k) - 1) % 2 == 0 else mid + PAIR))
		xs.append(x)
		root.draw_rect(Rect2(x - 1.0, top, 2.0, bar - top), lit if str(Perks.TREE[tree_id][k]) in mine else dark)
	for x in to:
		xs.append(roundf(x))
	var lo: float = xs.min()
	var hi: float = xs.max()
	if hi > lo:
		root.draw_rect(Rect2(lo - 1.0, bar - 1.0, hi - lo + 2.0, 2.0), lit if open else dark)
	for x in to:
		root.draw_rect(Rect2(roundf(x) - 1.0, bar, 2.0, bottom - bar), lit if open else dark)


## "Forget your perks?", over everything else.
func _draw_asking(silk: Font, pix: Font) -> void:
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.6))
	var r := Rect2(140, 126, 360, 92)
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, PLATE)
	var had: int = (levels.perks[who] as Array).size()
	_words(silk, Vector2(r.position.x, r.position.y + 26.0), "FORGET YOUR %s?" % ("PERK" if had == 1 else "%d PERKS" % had), 16, AMBER, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_words(pix, Vector2(r.position.x, r.position.y + 46.0), "It costs %d of the %d Memory you carry." % [levels.forget_cost(who), levels.carried(who)], Art.TEXT_SIZE, INK, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_words(pix, Vector2(r.position.x, r.position.y + 59.0), "You get %s back to spend again." % ("your point" if had == 1 else "all %d points" % had), Art.TEXT_SIZE, INK, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var items := trees_items()
	Plain.prompts(root, Vector2(floorf(r.get_center().x - Plain.prompts_width(items) * 0.5), r.position.y + 67.0), items)
