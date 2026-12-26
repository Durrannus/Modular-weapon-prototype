extends CanvasLayer
## The inventory's screen (version 47): what you carry on the left, the Accessory Satchel on the right.
##
## Darren, 23 November 2026: "I want to be able to put accessories in normal inventory with everything else but have
## an accessories equip satchel and when they are put there they are in use. This is where the rows and size
## matters". So the left side is a plain grid of slots (bag.gd: everything lies there, an accessory one to a slot
## and doing nothing), and the right side is the satchel's shape grid (gear.gd), where an accessory takes its own
## cells, can be turned, and works from the moment it is put down.
##
## Tab opens and closes it, or a click of the left stick on a controller (Select is the tool belt's). Every player
## has their own: with two players each opens theirs on their own side of the screen, with their own controls.
## The game stands still while anybody's is open, as it does for the forge and Pip's shop (Claude's choice: a
## screen this size over a fight nobody can see through would not be fair to the other player).
##
## A CHEST'S INVENTORY (version 60). Darren, 25 November 2026: "Chests also need a small inventory so it doesn't
## just spew all over the floor". Opening a chest opens this screen with the chest's own small grid on the right in
## place of the satchel (open_chest()): what is in it for you, to take a stack at a time or all at once. Things are
## only taken out (loot.gd's take() and take_all()); what you leave stays in the chest. Emptied, it closes by
## itself after a moment.
##
## A CHEST PUT DOWN AT THE BASE (version 97, fix list item 12; loot.gd) opens the same way, with its bigger grid
## (loot.gd `grid_of`): it is the squad's storage, so things go in too. A press on a thing in your inventory puts that
## stack in (`_take` asks loot.gd's `put_in`), and a press on one of its slots takes it out.
##
## THE HOTBAR (version 70). A healing potion (and anything else that is used up from the hotbar: tools.gd's USABLE)
## goes onto the hotbar from here: E (A on a controller, or a click) puts it in the first free slot or takes it off
## again, and a key from 1 to 8 puts it in that slot (5 to 8 since version 96: slot 1 is the weapon and 2 to 4 hold
## the tools; 4 to 8 before). Only which kind is in
## which slot is kept there: the potions themselves stay in the inventory.
##
## THE EQUIPMENT PAGE (version 71). Darren, 28 November 2026: "i want an equipment screen to be visible from inventory
## too, so you can unequip armour and wepons etc, and see your stats". The right side of the screen has two pages,
## the satchel and the equipment, turned with C (LB or RB on a controller) or a click on their names. The equipment
## page shows the weapon in hand (E takes it off and puts it back: highlands.gd's empty hands), the armour worn on
## head, body and feet (armour.gd, gear.gd: E on a piece in the inventory wears it, E on a worn piece takes it off),
## and the player's numbers. Claude's choices: the weapon taken off stays on this page, faint, and is not an
## inventory item (its picture is wider than a slot); wearing a piece from the inventory turns to this page.
##
## THE INVENTORY AND THE CHARACTER PAGE (version 92). Darren, 1 December 2026, on the Art builder's mock-up
## (/mnt/project-files/art/hud-and-character-page-v2/): "when I open inventory the equipment bar is at the bottom
## that you can swap items in and out of. I [want] the whole sword displayed", then "I like it add it in". The screen
## has two pages now, named on tabs over it (the forge's tab pictures), turned with C (LB or RB) or a click:
##   - INVENTORY: the bag on the left (its heading says BAG, and how full), the satchel always on the right. With one
##     player the equipment bar (tools.gd: the hotbar) stays lit under it, and the cursor goes down from the bag into
##     it and back up: A picks a thing up and A puts it down in another slot (the two change places if that one is
##     full), Y takes it off the bar. The weapon keeps slot 1 and the tools slots 2 to 4 (version 96).
##   - CHARACTER: the whole weapon as the forge draws it, upright in a well; its name and what is fitted to it (a
##     rune's name in its rune's colour, a thread's word in the threads' bronze); WORN, the head, body and feet with
##     their names; and the numbers in three groups. Y takes the weapon or a worn piece off (A too).
## Claude's choices: the screen always opens on the inventory; wearing a piece from the bag no longer turns the page;
## a weapon taller than the well is drawn smaller, by whole screen pixels, as the forge does; a bag so big that the
## panel reaches down over the bar (the Large Pack) leaves the bar unlit, and things go on and off it the old way.
## Two players have the same two pages, each on their own side, without the lit bar.
##
## WORN, HEAD, BODY, LEGS AND BOOTS (version 95). Darren, 1 December 2026: "no make it legs and the boots are
## accessories amybe with a seperate slot". WORN on the Character page has four places now, two by two: the head and
## the body, then the legs and the boots. Each is a well with the piece's icon (or the place's faint outline when
## nothing is worn) and the place's name under it; the piece's name, defence and what it is are in the foot when the
## cursor is on it. The boots' place is for accessory boots, one pair, never in the satchel; there are none in the
## game yet, so it is empty. Claude's choices: the two-by-two (four rows do not fit the page's height, and the new
## names, "Copper breastplate", are wider than the room beside a well), the names in the foot only, the legs'
## outline made by rule from Art builder 2's scrap leg guards icon (as the other outlines are the scrap icons' edges),
## and the boots' outline the old feet one.
##
## DROPPING A THING, AND THE RARITY COLOURS (version 120). Darren, 8 December 2026: all loot is world loot, "they have
## to be traded to the player that wants", and "No trade screen": a thing is passed on by dropping it on the ground. So
## G (Select on a controller) drops the stack the cursor is on in your bag: it lies in front of you (drops.gd) for
## whoever picks it up with the interact button. The foot's name line says so at its right end while it can be done.
## Claude's: the whole stack goes at once; only things in the bag are dropped (an accessory in the satchel or a worn
## piece is taken off first; the weapon and the tools are never dropped); the button (nothing else on this screen used
## G or Select). And a slot that holds a thing with a rarity has an edge of that rarity's colour, in the bag and in a
## chest (rarity.gd; the Bible: "the item's slot in chest windows, your inventory and the part storage"), and the foot
## names it in that colour. A weapon part found in a chest is a thing in one of its slots now (taken, it is yours at
## the forge).
##
## The rules are gear.gd's, bag.gd's and loot.gd's: this only moves a cursor and asks them. What is in your hand on this
## screen has not left where it was: it moves only when it is put down somewhere it fits, so nothing can be lost
## by closing the screen.

signal closed(i: int, alone: bool)      # (alone: only player i was held by it, the game went on)

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Pad := preload("res://scripts/input_setup.gd")      # (which controller button does what)
const Sfx := preload("res://scripts/sfx.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Gear := preload("res://scripts/highlands/gear.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const ArmourGifts := preload("res://scripts/highlands/armour_gifts.gd")
const EmberFall := preload("res://scripts/highlands/ember_fall.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")

const SCREEN := Vector2(640, 360)
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const PALE := Color("#7fe0c0")
const PLATE := Color("#19142a")
const SHADOW := Color(0.06, 0.04, 0.11, 0.9)
const SLOT := 24.0               # an inventory slot and a satchel cell are the same size (the art's)
const PAD := 12.0
const GAP := 16.0                # between the two grids
const WIDE := PAD + SLOT * 6.0 + GAP + SLOT * 5.0 + PAD      # room for the largest satchel
const TOP := 38.0                # under the health bars (two players)
const TOP_ONE := 24.0            # one player (version 92): higher, so that both pages end above the two bars
const HEAD := 24.0               # the two titles
const FOOT := 82.0               # what the cursor is on, and what the buttons do
const MOST_ROWS := 10            # of slots drawn (eight is the largest backpack; more only when things lie past the last slot)
const CHEST_COLS := 4            # a chest's own small inventory (as loot.gd's)
const CHEST_ROWS := 2
const SHUT_AFTER := 0.35         # an emptied chest's screen closes this long after
const NOTE_TIME := 1.6           # a note on what was just done stands in the name's place this long, or until the cursor moves (version 72)
const PAGES := ["INVENTORY", "CHARACTER"]     # the screen's two pages, on tabs over it (version 92)
const TAB_ROOM := 14.0           # what the tabs need over the panel
const CHAR_TALL := 264.0         # the Character page
const WELL_AT := Vector2(12, 23) # on it: the weapon's well, from the panel's corner ...
const WELL := Vector2(53, 167)   # ... and its size
const FIT_X := 71.0              # the weapon's name and what is fitted to it start here
const FIT_ROOM := 88.0           # how wide a fitted line's words may run
const NAME_ROOM := 103.0         # how wide the weapon's name may run (a longer one takes a second line)
const WORN_BOX := 26.0           # a worn piece's plate
const WORN_GAP := 10.0           # between the two columns of worn places (version 95)
const WORN_NAME := 9.0           # the place's name under a worn piece's plate
const EQ_SPOTS := 5              # the Character page's spots: the weapon, the head, body and legs, the boots
const BOOTS_SPOT := 4            # the accessory boots' place (version 95; empty until there are boots)
const NUM_X := 178.0             # the numbers' column starts here ...
const NUM_W := 114.0             # ... and is this wide
const TEAL := Color("#86d4a4")
const LINE := Color("#12383e")
# THE NO-PLATES LOOK (version 135, Darren's "Build it"; the build kit's screens/inventory.png, character.png and
# chest.png): one player, the Highlands. No plate: the world is dimmed under the HUD; the bag's slots are bigger and
# apart, the satchel beside it, and what the cursor is on is told on an ITEM CARD at the right; the buttons along the
# foot. Two players keep the version 92 look.
const N_PLATE := Rect2(75, 61, 490, 228)   # where the screen stands (it rises for a big backpack)
const N_HEAD := 52.0             # from its top to the first row of slots
const N_FOOT := 44.0             # under the slots: the buttons
const N_PITCH := 31.0            # a bag slot and the gap after it (56 + 6 window pixels)
const N_SLOT := 28.0
const N_CELL := 24.0             # a satchel cell (the accessories' pictures are drawn for it, so the cells touch)
const N_WORN := 32.0             # a worn piece's well on the Character page
# THE INVENTORY AS AN OPEN SATCHEL (version 141; the menus thread's kit `/mnt/project-files/art/menus-v3/build-kit-satchel/`,
# read only, its HANDOFF.md the rules; A STAND-IN drawn by code until the proper art, same files, sizes and places).
# Darren, 22 December: "I like A but will need some proper art for it but as a placeholder it's good for inventory".
# The INVENTORY page of the no-plates look only (one player; not a chest's screen, not the Character page): the bag
# is the pack's own pockets, the satchel a side pouch, the item card a paper tag tied on, the equipment bar a belt
# along the foot (the HUD's two bottom bars are not drawn meanwhile). Only the look changes: `slot_rect`, `cell_rect`
# and `bar_rect` give the kit's places, so the cursor's paths, the mouse and every button are what they were.
static var SATCHEL := true       # a switch, not in the lab: false is version 135's INVENTORY page
const SAT := "ui/satchel/"       # the kit's pieces (tools/new_art/cut_menus3.py) ...
const SAT_BOOK := "ui/satchel/layout.json"     # ... and where each goes, in the 640 x 360 view
const CHEST_SAT := "ui/chest/"                  # the open chest's pieces and places, of the same kit (version 166)
const CHEST_BOOK := "ui/chest/layout.json"
const SAT_INK := Color8(52, 36, 30)            # dark ink on the tag's paper ...
const SAT_INK2 := Color8(110, 84, 60)          # ... and the paler ink of its labels
const SAT_COUNT := Color8(60, 40, 16)          # the count on the brass plate
const SAT_FULL := Color8(150, 40, 34)          # ... when the bag is full
# A rarity's colour darkened for paper. (The kit gives the epic one; the others are Claude's, the same way.)
const SAT_PAPER := {"common": Color8(52, 36, 30), "rare": Color8(40, 88, 150), "epic": Color8(112, 62, 150),
	"legendary": Color8(176, 92, 16), "quest": Color8(46, 112, 58)}
const SAT_TABS := Vector2(33, 13)              # the two tabs' words start here (the kit's place)
const SAT_ROUND := Vector2(95, 107)            # the tag's dark round with the thing's picture ...
const SAT_ROUND_R := 23.0
const SAT_NAME_Y := 131.0                      # ... its name under it, and so on down the tag
const SAT_LEFT := 39.0                         # the tag's words run from here ...
const SAT_RIGHT := 151.0                       # ... to here
const SAT_BELT_TOP := 322.0             # where the belt's leather starts at the screen's right (its picture's row 8)
const SAT_PROMPT_H := 15.0              # how tall a button's picture is
const SAT_NOTE_FOOT := 294.0                   # a note on what was just done ends here, at the tag's foot
# The buttons' words, shorter for the column at the right (it is 84 dots wide). A pair: [not yet, already].
const SAT_WORDS := {"wear or take off": ["wear", "take off"], "on or off the bar": ["on the bar", "off the bar"],
	"take off the bar": "off the bar", "into that slot": "its slot", "put it in the chest": "put in",
	"take everything": "take all"}
const FIXED_SLOTS := "Slot 1 is your weapon, 2 to 4 the tools."     # (version 96: they keep their places on the bar)
const BAR_TEXT := {"potion": "Pick its slot and attack to drink it: it gives back\nsome of your health."}     # what a thing on the bar says in the foot (how it is used; broken as the mock-up breaks it)


## One player's screen.
class View:
	var open := false
	var side := 0                # 0: the cursor is in the inventory, 1: in the satchel (or the chest), 2: on the equipment bar
	var slot := 0                # which inventory slot it is on
	var cell := Vector2i.ZERO    # which satchel cell (with something in hand: the top left cell of its box)
	var held := {}               # what is in hand: {id, rot, from: "bag" or the piece's number in the satchel} ({}: nothing);
	                             # a thing for the bar: {id, use: true, from: "bag" or "bar", k: the bar slot it came from}
	var note := ""
	var note_until := -9.0
	var opened_at := 0.0
	var chest := -1              # the chest whose inventory is open beside yours (loot.gd's number), or -1: the satchel
	var cslot := 0               # which of its slots the cursor is on
	var shut_at := -1.0          # an emptied chest's screen closes by itself at this time
	var page := 0                # 0 the inventory, 1 the Character page (version 92)
	var eq := 0                  # on the Character page: 0 the weapon, 1 to 3 the head, body and legs, 4 the boots
	var bar := 3                 # with `side` 2 the cursor is on the equipment bar: which of its slots (0 to 7)


var game                         # the Highlands scene
var gear                         # scripts/highlands/gear.gd
var tools                        # scripts/highlands/tools.gd (the inventories)
var loot                         # scripts/highlands/loot.gd (the chests)
var players: Array = []
var allowed := true              # the game says whether one may be opened now (not in a dialogue, a journey, the forge)
var views: Array = []
var t := 0.0
var stick_ready := {}
var root: Control
var foot: Array = []             # the buttons' words on the screen now, for the mouse (Plain.foot's rows, version 166)


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_screen)
	for i in players.size():
		views.append(View.new())


func any_open() -> bool:
	for v in views:
		if (v as View).open:
			return true
	return false


func is_open(i: int) -> bool:
	return i >= 0 and i < views.size() and (views[i] as View).open


## May player i open theirs now? Not while anything else has the game stopped, or has the controls.
func can_open(i: int) -> bool:
	if i < 0 or i >= views.size() or not is_instance_valid(players[i]) or players[i].is_down or (Net.online() and i != Net.me()):
		return false
	if any_open():
		return true
	return allowed and not Net.screen_up(get_tree())


## Has an inventory of ours stopped the game? An open chest never does, alone or not (Darren, 26 December 2026: "game doesn't
## pause when u open chest I noticed it did, wouldn't work multiplayer"): the land goes on, whoever has it open stands still
## (highlands.gd `_hold_still`), and a hit shuts it (`_look_up`). The inventory by itself still stops a game played alone.
var stops := false

func _settle() -> void:
	var want: bool = not Net.online() and views.any(func(v): return v.open and v.chest < 0)
	if want != stops:
		stops = want
		Net.pause(get_tree(), want)


## How dark the land is behind the open satchel, as a share of the kit's dark: all of it while the land stands still, less
## while it goes on (an open chest; online always), so that you see who comes (Claude's; lab).
static var LIVE_DARK := 0.45

func _dark() -> float:
	return 1.0 if stops else LIVE_DARK


## Does an open one cover the land for everybody looking at this screen? Not a chest while a friend here plays on beside it.
func covers() -> bool:
	return any_open() and (stops or not _shared())


## Opens player i's screen: their inventory, or with `chest` that chest beside it (`open_chest`).
func open(i: int, chest := -1) -> bool:
	if is_open(i) or not can_open(i):
		return false
	var v: View = views[i]
	v.open = true
	v.chest = chest
	_settle()
	_redraw_hud()
	v.side = 0 if chest < 0 else 1
	v.cslot = 0
	v.page = 0                   # (it always opens on the inventory: the Character page is one press away)
	v.slot = clampi(v.slot, 0, maxi(_slots(i) - 1, 0))
	v.cell = Vector2i.ZERO
	v.held = {}
	v.note = ""
	v.opened_at = t
	v.shut_at = -1.0
	root.visible = true
	Sfx.play(self, "click", -10.0, 0.8)
	return true


## Opens player i's screen on chest k's inventory: the chest's slots on the right, the cursor on the first.
## (Online both computers ask, on the same tick; it opens on player i's own, and the answer is the same on both.)
func open_chest(i: int, k: int) -> bool:
	if loot == null or k < 0 or k >= loot.chests.size():
		return false
	if Net.online() and i != Net.me():
		return true
	if is_open(i):
		close(i)
	return open(i, k) or Net.online()


## Is player i's screen open on a chest?
func in_chest(i: int) -> bool:
	return is_open(i) and (views[i] as View).chest >= 0


func close(i: int) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	v.open = false
	v.held = {}
	v.chest = -1
	v.shut_at = -1.0
	var alone := not stops       # (the others played on meanwhile)
	_settle()
	_redraw_hud()
	Sfx.play(self, "click", -14.0, 0.7)
	root.visible = any_open()
	closed.emit(i, alone)


## The chests' plate on the play screen (loot.gd) leaves the Warhorn's pieces off while the inventory is open (version
## 98): it is drawn again now, though the game stands still.
func _redraw_hud() -> void:
	Hud.belt_up = belt_up()
	Hud.belt_dark = _dark()
	if loot != null and "panel" in loot and loot.panel != null:
		loot.panel.queue_redraw()
	# (Version 135: the world dims under the HUD while it is open, and the game is paused, so it is all drawn again.)
	if game != null and game.has_method("screens_changed"):
		game.screens_changed()


func close_all() -> void:
	for i in views.size():
		close(i)


func _process(delta: float) -> void:
	t += delta
	for i in views.size():
		var v: View = views[i]
		if v.open and v.shut_at >= 0.0 and t >= v.shut_at:
			close(i)
	if root.visible:
		root.queue_redraw()


## A note on what was just done, in the place of the name of what the cursor is on: for NOTE_TIME, then the name
## is back (the Overseer, on version 71: the note took the name's place while the words below it were the next
## thing's). Moving the cursor ends it at once.
func say(i: int, text: String, seconds := NOTE_TIME) -> void:
	(views[i] as View).note = text
	(views[i] as View).note_until = t + seconds


# --- What a player's screen shows ----------------------------------------------------------

func _bag(i: int) -> Bag:
	return tools.bag_of(i)


## How many rows of slots player i's inventory is drawn with: what it holds, and a row more for anything that
## lies past its last slot (a backpack taken off in the lab).
func rows_of(i: int) -> int:
	var bag := _bag(i)
	return mini(ceili(float(maxi(bag.cap(), bag.slots.size())) / float(Bag.COLS)), MOST_ROWS)


func _slots(i: int) -> int:
	return rows_of(i) * Bag.COLS


## Is the no-plates look on (one player, with the equipment bar: version 135)?
func plain() -> bool:
	return (players.size() == 1 or Net.online()) and _bar_there()


## The bag's slots in the no-plates look: how far apart and how big ([pitch, size]); closer for a big backpack.
func pitch_of(i: int) -> Vector2:
	var rows := rows_of(i)
	var pitch := clampf(floorf((bar_limit() - 4.0 - N_HEAD - N_FOOT) / float(maxi(rows, 1))), N_CELL, N_PITCH)
	return Vector2(pitch, clampf(pitch - 3.0, N_CELL, N_SLOT))


## Do two players share this computer's screen? (Then each has a half of it, in their own colour.)
func _shared() -> bool:
	return players.size() > 1 and not Net.online()


## The whole plate of player i's screen.
func plate(i: int) -> Rect2:
	var v: View = views[i]
	if plain():
		var tall := N_PLATE.size.y
		if v.chest >= 0 or v.page == 0:
			var right := float(_grid(i).y) * pitch_of(i).x if v.chest >= 0 else float(gear.size_of(i).y) * N_CELL + 22.0
			tall = maxf(tall, N_HEAD + maxf(float(rows_of(i)) * pitch_of(i).x, right) + N_FOOT)
		var y := minf(N_PLATE.position.y, bar_limit() - tall)
		if y < 4.0:
			y = minf(N_PLATE.position.y, SCREEN.y - 4.0 - tall)
		return Rect2(N_PLATE.position.x, y, N_PLATE.size.x, tall)
	var x := floorf((SCREEN.x - WIDE) * 0.5)
	if _shared():
		x = 8.0 if i % 2 == 0 else SCREEN.x - 8.0 - WIDE
	var top := TOP if _shared() else TOP_ONE
	var tall := CHAR_TALL
	if v.chest >= 0 or v.page == 0:
		var right := float(_grid(i).y) * SLOT + 14.0 if v.chest >= 0 else float(gear.size_of(i).y) * SLOT + 14.0
		tall = HEAD + maxf(float(rows_of(i)) * SLOT, right) + FOOT
	var y := minf(top, SCREEN.y - 4.0 - tall)
	# One player: a taller bag's panel rises so that it still ends above the equipment bar, while the tabs have room.
	if _bar_there() and top + tall > bar_limit() and bar_limit() - tall >= TAB_ROOM:
		y = bar_limit() - tall
	return Rect2(x, y, WIDE, tall)


## Is there an equipment bar at the bottom centre (the new look: one player)?
func _bar_there() -> bool:
	return tools != null and tools.has_method("fresh") and tools.fresh()


## The panel ends above here to leave the equipment bar clear.
static func bar_limit() -> float:
	return Hud.BARS_END - Hud.BAR_H - 2.0


## Is player i's equipment bar lit under their open screen (it is unless the panel reaches down over it)?
func bar_lit(i: int) -> bool:
	if chest_look(i):
		return false             # (no bar with a chest open: nothing goes to it from here)
	if satchel_look(i):
		return is_open(i)        # (the belt is always there, under the tallest bag too)
	return _bar_there() and is_open(i) and plate(i).end.y <= bar_limit()


## Can player i's cursor go down into the bar now? (From the inventory page, not from a chest's.)
func bar_reach(i: int) -> bool:
	var v: View = views[i]
	return bar_lit(i) and v.chest < 0 and v.page == 0


## Where slot k of player i's equipment bar is on the screen.
func bar_rect(i: int, k: int) -> Rect2:
	if satchel_look(i):
		var loops: Array = sat_book().get("belt", {}).get("loops", [])
		if k >= 0 and k < loops.size():
			return _sat_rect(loops[k])
	return tools.slot_rect(i, k)


# --- The satchel look's places (version 141) ---------------------------------------------------

static func sat_book() -> Dictionary:
	return Art.json(SAT_BOOK)


## A rectangle of the kit's book, [left, top, right, bottom] with both ends drawn.
static func _sat_rect(a) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]) - float(a[0]) + 1.0, float(a[3]) - float(a[1]) + 1.0)


## The kit's bag for player i's rows of slots (4 to 10), and its pouch for their satchel's size; {} if it has none.
func _sat_bag(i: int) -> Dictionary:
	return sat_book().get("bag", {}).get(str(rows_of(i)), {})


func _sat_pouch(i: int) -> Dictionary:
	var size: Vector2i = gear.size_of(i)
	return sat_book().get("pouch", {}).get("%dx%d" % [size.x, size.y], {})


## Is player i's screen drawn as the open satchel now? (The INVENTORY page of the no-plates look, when the kit has
## a bag and a pouch of this player's sizes.)
func satchel_look(i: int) -> bool:
	if not SATCHEL or gear == null or i < 0 or i >= views.size() or not plain():
		return false
	var v: View = views[i]
	return v.chest < 0 and v.page == 0 and not _sat_bag(i).is_empty() and not _sat_pouch(i).is_empty()


# --- The open chest in the satchel look (version 166) --------------------------------------------

## The kit's picture of player i's open chest and where all of it goes (a found chest's 4 by 2 pockets, 5 by 4 for one
## put down at the base); {} if it has none of that size.
func _sat_chest(i: int) -> Dictionary:
	var size := _grid(i)
	return Art.json(CHEST_BOOK).get("chests", {}).get("%dx%d" % [size.x, size.y], {})


## Is player i's screen drawn as the open satchel beside an open chest now? (Darren, 26 December, of version 164:
## "opening chests uses old menu for transferring to inventory".)
func chest_look(i: int) -> bool:
	if not SATCHEL or loot == null or i < 0 or i >= views.size() or not plain():
		return false
	return (views[i] as View).chest >= 0 and not _sat_bag(i).is_empty() and not _sat_chest(i).is_empty()


## A place of the chest's book: [left, top, right, bottom], or for the brass plate [left, top, wide, high].
static func _book_box(a: Array, sized := false) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]) - (0.0 if sized else float(a[0])), float(a[3]) - (0.0 if sized else float(a[1])))


## The "take all" plate under the chest: a button for the mouse too.
func take_all_rect(i: int) -> Rect2:
	return _book_box(_sat_chest(i).get("take_all", {}).get("rect", [0, 0, 0, 0]), true)


## Is the satchel or an open chest on the screen, in place of the HUD's top left and its two bottom bars?
func belt_up() -> bool:
	return is_open(Hud.lead()) and (satchel_look(Hud.lead()) or chest_look(Hud.lead()))


## A slot's own box inside a belt loop (the loop is taller: the slot sits in its middle, as the kit centres a tool).
func belt_slot(i: int, k: int) -> Rect2:
	var loop := bar_rect(i, k)
	return Rect2((loop.get_center() - Vector2(SLOT, SLOT) * 0.5).floor(), Vector2(SLOT, SLOT))


## The name over player i's inventory: BAG (the tab says INVENTORY), or the backpack that makes it bigger; whose it
## is, with two.
func title_of(i: int) -> String:
	var bag := _bag(i)
	var title := "BAG" if bag.pack_now() == 0 else str(Bag.PACKS[bag.pack_now()]["name"]).to_upper()
	return "P%d %s" % [i + 1, title] if _shared() else title


## Where inventory slot n of player i is drawn.
func slot_rect(i: int, n: int) -> Rect2:
	if satchel_look(i) or chest_look(i):
		var pockets: Array = _sat_bag(i).get("pockets", [])
		if n >= 0 and n < pockets.size():
			return _sat_rect(pockets[n])
	var r := plate(i)
	if plain():
		var ps := pitch_of(i)
		return Rect2(r.position.x + 14.0 + float(n % Bag.COLS) * ps.x, r.position.y + N_HEAD + float(n / Bag.COLS) * ps.x, ps.y, ps.y)
	return Rect2(r.position.x + PAD + float(n % Bag.COLS) * SLOT, r.position.y + HEAD + float(n / Bag.COLS) * SLOT, SLOT, SLOT)


## Where the satchel cell at (column, row) of player i is drawn.
func cell_rect(i: int, c: Vector2i) -> Rect2:
	if satchel_look(i):
		var pouch := _sat_pouch(i)
		var from: Array = pouch.get("grid_top_left", [418, 124])
		var cell := float(pouch.get("cell", N_CELL))
		return Rect2(float(from[0]) + float(c.x) * cell, float(from[1]) + float(c.y) * cell, cell, cell)
	var r := plate(i)
	if plain():
		return Rect2(right_x(i) + float(c.x) * N_CELL, r.position.y + N_HEAD + float(c.y) * N_CELL, N_CELL, N_CELL)
	return Rect2(r.position.x + PAD + SLOT * 6.0 + GAP + float(c.x) * SLOT, r.position.y + HEAD + 14.0 + float(c.y) * SLOT, SLOT, SLOT)


## Where slot n of the open chest's inventory is drawn on player i's screen.
func chest_rect(i: int, n: int) -> Rect2:
	if chest_look(i):
		var pockets: Array = _sat_chest(i).get("pockets", [])
		if n >= 0 and n < pockets.size():
			return _book_box(pockets[n])
	var r := plate(i)
	var cols := _grid(i).x
	if plain():
		var ps := pitch_of(i)
		return Rect2(right_x(i) + float(n % cols) * ps.x, r.position.y + N_HEAD + float(n / cols) * ps.x, ps.y, ps.y)
	return Rect2(r.position.x + PAD + SLOT * 6.0 + GAP + float(n % cols) * SLOT, r.position.y + HEAD + 14.0 + float(n / cols) * SLOT, SLOT, SLOT)


## The no-plates look: where the satchel or the chest's grid starts (right of the bag).
func right_x(i: int) -> float:
	return plate(i).position.x + 14.0 + float(Bag.COLS) * pitch_of(i).x + 12.0


## The no-plates look: the item card, at the right of the screen (on the Character page none: the page says it all).
func card_rect(i: int) -> Rect2:
	if satchel_look(i) or chest_look(i):
		return _sat_rect(sat_book().get("tag", {}).get("card_area", [30, 72, 160, 300]))      # (the paper tag)
	var v: View = views[i]
	var r := plate(i)
	var end := right_x(i) + (float(_grid(i).x) * pitch_of(i).x - 3.0 if v.chest >= 0 else float(gear.size_of(i).x) * N_CELL)
	var x := maxf(right_x(i) + 105.0, end + 12.0)
	return Rect2(x, r.position.y + 36.0, r.end.x - 12.0 - x, minf(r.size.y - 48.0, 190.0))


## The open chest's grid on player i's screen, columns by rows: a land's chest's 4 by 2, a chest put down at the
## base 5 by 4 (version 97).
func _grid(i: int) -> Vector2i:
	var v: View = views[i]
	if loot != null and v.chest >= 0 and loot.has_method("grid_of"):
		return loot.grid_of(v.chest)
	return Vector2i(CHEST_COLS, CHEST_ROWS)


## Is the chest open on player i's screen one put down at the base (storage)?
func in_store(i: int) -> bool:
	var v: View = views[i]
	return loot != null and v.chest >= 0 and loot.has_method("is_store") and loot.is_store(v.chest)


## On the Character page: where spot n is (0 the weapon's well; 1 to 4 the head, body, legs and boots, two by two
## under WORN since version 95: the head and the body, then the legs and the boots).
func eq_rect(i: int, n: int) -> Rect2:
	var r := plate(i)
	if plain():
		if n <= 0:
			return Rect2(r.position.x + 14.0, r.position.y + 36.0, 70.0, r.size.y - 36.0 - 30.0)
		return Rect2(r.position.x + 98.0 + float(n - 1) * 37.0, worn_top(i) + 13.0, N_WORN, N_WORN)
	if n <= 0:
		return Rect2(r.position + WELL_AT, WELL)
	var col := (n - 1) % 2
	var row := (n - 1) / 2
	return Rect2(r.position.x + FIT_X + float(col) * (WORN_BOX + WORN_GAP), worn_top(i) + 11.0 + float(row) * worn_step(i), WORN_BOX, WORN_BOX)


## What is fitted to player i's weapon, a line each for the Character page: [{mark ("active", "passive" or "" for
## a line that carries on the one before), kind (whose rune), name (the rune's, "" on a carried-on line), text}].
## A rune and its threads are one line ("Whirlwind twice"); threads that do not fit carry on along the next.
func fitted_rows(i: int) -> Array:
	var b = game.builds[i] if game != null and i < game.builds.size() else null
	if b == null:
		return []
	var stats: Dictionary = b.compute()
	var rows := _fit_rows(SwingBuild.summary(stats))
	if rows.size() > 6:
		rows = _fit_rows(SwingBuild.summary(stats, false))      # (too many to list: the names alone)
	# (The ruby seat's line, version 96, is always said: the runes give way to it.)
	var ruby := rows.filter(func(row): return str(row["kind"]) == "ruby")
	var runes := rows.filter(func(row): return str(row["kind"]) != "ruby")
	return runes.slice(0, 6 - ruby.size()) + ruby


## How wide a fitted line may be on the Character page.
func fit_room() -> float:
	return 165.0 if plain() else FIT_ROOM


func _fit_rows(entries: Array) -> Array:
	var pix := Art.font(Art.TEXT)
	var room := fit_room()
	var rows: Array = []
	for e in entries:
		var words: Array = e["words"]
		var piece := {"mark": str(e["mark"]), "kind": str(e["mark"]), "name": str(words[0]), "text": ""}
		for word in SwingBuild.said_words(e):
			var longer: String = word if str(piece["text"]) == "" else "%s %s" % [piece["text"], word]
			if str(piece["text"]) != "" and pix.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x > room:
				rows.append(piece)
				piece = {"mark": "", "kind": str(e["mark"]), "name": "", "text": word}
			else:
				piece["text"] = longer
		rows.append(piece)
	return rows


## The weapon's name on the Character page: one line, or two when it is too long for one ("Wooden Apprentice Head").
func name_rows(i: int) -> Array:
	if plain():
		return Plain.lines(_weapon_name(i), "bold", 170.0).slice(0, 2)
	return lines_of(Art.font(Art.TEXT), _weapon_name(i), Art.TEXT_SIZE, NAME_ROOM).slice(0, 2)


## How far apart the fitted lines are: 12, or 11 when there are six.
func fit_step(i: int) -> float:
	return 12.0 if fitted_rows(i).size() <= 5 else 11.0


## Where the word WORN is on the Character page (its top): under four fitted lines, lower under more.
func worn_top(i: int) -> float:
	if plain():
		var below := plate(i).position.y + 66.0 + 13.0 * float(name_rows(i).size() - 1) + 12.0 * float(fitted_rows(i).size()) + 6.0
		return maxf(plate(i).position.y + 114.0, below)
	var n := maxi(fitted_rows(i).size(), 4)
	return plate(i).position.y + 35.0 + float(n) * fit_step(i) + 7.0 + 10.0 * float(name_rows(i).size() - 1)


## The no-plates Character page: where the line about what the cursor is on goes (under the worn places).
func told_top(i: int) -> float:
	return worn_top(i) + 13.0 + N_WORN + 13.0


## Is the thing under the cursor named there? Not the weapon: the page's own heading says what it is and whether it is in
## hand, and a second "Tin Broadsword in hand" under the boots read as a line left behind (version 165).
func told_named(i: int) -> bool:
	return not under_cursor(i).has("weapon") and str(foot_of(i)["name"]) != ""


## How far apart the two rows of worn places are: 37 (a well and its place's name under it, and a gap), closer when
## many fitted lines have pushed them down.
func worn_step(i: int) -> float:
	var foot := plate(i).position.y + CHAR_TALL - 62.0
	return minf(37.0, floorf(foot - (worn_top(i) + 11.0) - WORN_BOX - WORN_NAME))


## The two pages' tabs, over the panel: where page n's is (a click on it turns to it).
func tab_rect(i: int, n: int) -> Rect2:
	var r := plate(i)
	if plain():
		var at := tabs_at(i)
		# (Version 141: the words stand 24 dots further right only when a controller's LB is drawn before them. Until
		# now this box was that far right for the mouse too, off the words it is for.)
		var tx := at.x + (24.0 if players[i].input.on_pad() else 0.0)
		for k in n:
			tx += Plain.width(PAGES[k], "caps") + 17.0
		return Rect2(tx - 4.0, at.y - 4.0, Plain.width(PAGES[n], "caps") + 8.0, 18.0)
	var x := r.position.x + 10.0
	for k in n:
		x += _tab_w(k) + 2.0
	return Rect2(x, r.position.y - 12.0, _tab_w(n), TAB_ROOM)


## The no-plates look: where `Plain.tabs` is asked to draw the two tabs (LB first with a controller, then the words).
## The satchel has them at the top left, as its kit; the Character page and a chest keep them on their own plate.
func tabs_at(i: int) -> Vector2:
	if satchel_look(i):
		return Vector2(SAT_TABS.x - (24.0 if players[i].input.on_pad() else 0.0), SAT_TABS.y)
	var r := plate(i)
	return Vector2(r.position.x + 8.0, r.position.y + 10.0)


static func _tab_w(n: int) -> float:
	return floorf(Art.font("Silkscreen-Regular").get_string_size(PAGES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 12.0


## The place of equipment spot n ("head", "body", "legs", "boots"; "" for the weapon). Only the first three are armour.
static func eq_slot(n: int) -> String:
	if n == BOOTS_SPOT:
		return "boots"
	return str(Armour.SLOTS[n - 1]) if n >= 1 and n <= Armour.SLOTS.size() else ""


## The name under worn place n: HEAD, BODY, LEGS, BOOTS.
static func worn_label(n: int) -> String:
	return "BOOTS" if n == BOOTS_SPOT else str(Armour.SLOT_NAMES.get(eq_slot(n), "")).to_upper()


## Is player i on the Character page?
func on_equipment(i: int) -> bool:
	var v: View = views[i]
	return is_open(i) and v.chest < 0 and v.page == 1


const NUM_ROWS := 11                 # lines of numbers that fit under each other, starting level with the weapon's name


## Player i's numbers on the Character page, in three groups: [[title, [[name, value], ...]], ...].
func stat_groups(i: int) -> Array:
	var p = players[i]
	var w: Dictionary = p.weapon
	var bare: bool = not p.armed()
	var defence: int = gear.defence(i)
	var pace: float = (1.0 + float(w.get("move_speed", 0.0))) * float(gear.pace(p))      # (of the Highlands' own walking pace: 100% as you are)
	var body: Array = []
	body.append(["Health", "%d / %d" % [ceili(p.hp), roundi(p.max_hp)]])
	body.append(["Defence", "%d, %d%% less" % [defence, Armour.less(defence)] if defence > 0 else "0"])
	body.append(["Move speed", "%d%%" % roundi(pace * 100.0)])
	body.append(["Dodges", str(int(p.dodge_most()))])
	# The weapon: what a blow really does where you stand (in the Highlands every blow is a share of the weapon's own
	# number: SwingBuild.DAMAGE_SHARE; the forge says the same).
	var arm: Array = []
	arm.append(["Damage", "none" if bare else _plain(float(w.get("damage", 0.0)))])
	arm.append(["Attack speed", "none" if bare else "%d%%" % roundi(float(w.get("speed", 1.0)) * (1.0 + float(p._gift("quicker"))) * 100.0)])
	var kind := str(w.get("weapon", "sword"))
	if kind == "bow" or kind == "staff":
		var far: float = float(w.get("range", SwingBuild.BOW_RANGE if kind == "bow" else SwingBuild.STAFF_RANGE)) / SwingBuild.BOW_RANGE
		arm.append(["Range", "none" if bare else "%d%%" % roundi(far * 100.0)])
	else:
		arm.append(["Reach", "none" if bare else "%d%%" % roundi(float(w.get("reach", 1.0)) * 100.0)])
	arm.append(["Crit", "none" if bare else "%d%%, hits x%s" % [roundi((float(w.get("crit", 0.0)) + float(p._gift("crit"))) * 100.0), _plain(float(w.get("crit_damage", 1.0)))]])
	var journey: Array = []
	var levels = game.get("levels") if game != null else null
	if levels != null:
		var learnt: int = (levels.perks[i] as Array).size() if i < levels.perks.size() else 0
		journey.append(["Level", "%d, %d perk%s" % [int(levels.level), learnt, "" if learnt == 1 else "s"]])
	var loot = game.get("loot") if game != null else null
	if loot != null and i < loot.purses.size():
		if int(loot.purses[i].hearts) > 0:
			journey.append(["Ember hearts", "%d, +%d health" % [int(loot.purses[i].hearts), roundi(float(loot.purses[i].hearts) * EmberFall.HEART_HEALTH)]])     # (an older version's: ember_fall.gd)
	var sparks = game.get("sparks") if game != null else null
	if sparks != null:
		journey.append(["Forge Sparks", "%s here" % (str(int(sparks.given)) if int(sparks.given) > 0 else "none")])
	journey.append(["Accessories", "%d in use" % (gear.kits[i].worn as Array).size()])
	if loot != null and i < loot.purses.size():
		journey.append(["Coins", str(int(loot.purses[i].coins))])
	return [["Body", body], ["Weapon", arm], ["Journey", journey]]


## The same numbers as one list: [[name, value], ...].
func stats_of(i: int) -> Array:
	var out: Array = []
	for group in stat_groups(i):
		out.append_array(group[1])
	return out


## One of player i's numbers by its name ("" if it is not shown).
func stat(i: int, name: String) -> String:
	for row in stats_of(i):
		if str(row[0]) == name:
			return str(row[1])
	return ""


static func _plain(n: float) -> String:
	return ("%d" % roundi(n)) if is_equal_approx(n, roundf(n)) else ("%.1f" % (roundf(n * 10.0) / 10.0))


func _weapon_name(i: int) -> String:
	var b = game.builds[i] if game != null and i < game.builds.size() else null
	return str(SwingBuild.head_part(b.blade).get("name", "Weapon")) if b != null else "Weapon"


func _hands_empty(i: int) -> bool:
	return game != null and game.has_method("hands_empty") and game.hands_empty(i)


## What is in slot n of the chest open on player i's screen: [id, how many], or [] if it is empty.
func in_chest_slot(i: int, n: int) -> Array:
	var v: View = views[i]
	if loot == null or v.chest < 0:
		return []
	var share: Array = loot.left_in(v.chest, i)
	return share[n] if n >= 0 and n < share.size() else []


## What a thing is called on this screen (coins are not carried in the bag, but a chest holds them).
static func name_of(id: String) -> String:
	return Rarity.name_of(id)      # (coins and a weapon part in a chest's slot among them: version 120)


static func text_of(id: String) -> String:
	return Rarity.text_of(id)


## What is in inventory slot n of player i: [id, how many], or [] if it is empty.
func in_slot(i: int, n: int) -> Array:
	var bag := _bag(i)
	return bag.slots[n] if n >= 0 and n < bag.slots.size() else []


## What the cursor of player i is on: {id, n, worn: is it in the satchel, k: which piece}, or {} for nothing. On the
## equipment bar: {id ("" for an empty slot), n, worn: false, bar: the slot, tool: true for one of the tools}.
func under_cursor(i: int) -> Dictionary:
	var v: View = views[i]
	if _holds_use(v):
		return {"id": str(v.held["id"]), "n": _bag(i).count(str(v.held["id"])), "worn": false, "held": true, "use": true}
	if not v.held.is_empty():
		return {"id": str(v.held["id"]), "n": 1, "worn": str(v.held["from"]) != "bag", "held": true}
	if v.chest < 0 and v.page == 1:
		if v.eq == 0:
			return {"id": "", "n": 1, "worn": not _hands_empty(i), "weapon": true}
		if v.eq == BOOTS_SPOT:
			return {"id": gear.boots_of(i), "n": 1, "worn": true, "boots": true}
		return {"id": gear.worn_in(i, eq_slot(v.eq)), "n": 1, "worn": true, "armour": eq_slot(v.eq)}
	if v.side == 2:
		var what: String = tools.slot_of(i, v.bar)
		if what == "":
			return {"id": "", "n": 0, "worn": false, "bar": v.bar}
		if v.bar < tools.FIRST_ITEM:
			return {"id": what, "n": 1, "worn": false, "bar": v.bar, "tool": true}
		return {"id": what, "n": _bag(i).count(what), "worn": false, "bar": v.bar}
	if v.side == 0:
		var s := in_slot(i, v.slot)
		return {"id": str(s[0]), "n": int(s[1]), "worn": false} if not s.is_empty() else {}
	if v.chest >= 0:
		var c := in_chest_slot(i, v.cslot)
		return {"id": str(c[0]), "n": int(c[1]), "worn": false, "chest": true} if not c.is_empty() else {}
	var k: int = gear.piece_at(i, v.cell)
	return {"id": str(gear.kits[i].worn[k]["id"]), "n": 1, "worn": true, "k": k} if k >= 0 else {}


## Is what is in hand a thing for the equipment bar (not an accessory)?
static func _holds_use(v: View) -> bool:
	return not v.held.is_empty() and bool(v.held.get("use", false))


## With something in hand in the satchel, its box stays inside the grid.
func _keep_in(i: int) -> void:
	var v: View = views[i]
	var size: Vector2i = gear.size_of(i)
	var box := Vector2i.ONE
	if not v.held.is_empty() and not _holds_use(v):
		box = Accessories.box(str(v.held["id"]), int(v.held["rot"]))
	v.cell = Vector2i(clampi(v.cell.x, 0, maxi(size.x - box.x, 0)), clampi(v.cell.y, 0, maxi(size.y - box.y, 0)))
	v.slot = clampi(v.slot, 0, maxi(_slots(i) - 1, 0))
	v.cslot = clampi(v.cslot, 0, _grid(i).x * _grid(i).y - 1)
	v.eq = clampi(v.eq, 0, EQ_SPOTS - 1)
	v.bar = clampi(v.bar, 0, 7)
	if v.side == 2 and not bar_reach(i):
		v.side = 0


# --- Online: a press is played on both computers (version 154; scripts/net/net.gd `act`) ------
#
# The screen is open only on its own player's computer, and moving about on it is nobody else's business. A press that
# can change something (PRESSES) goes to both computers WITH what the screen showed: which slot the cursor is on, what is
# in hand, which chest. Both then play that press on player i's view, by the same code as at home.

const NET_NAME := "packs"
const NET_ACTS := ["net_press"]
const PRESSES := ["press", "turn", "quick", "drop", "to_slot"]
const SHOWN := ["side", "slot", "cell", "held", "chest", "cslot", "page", "eq", "bar"]     # what a press depends on


func _ask(i: int, what: String, arg := -1) -> void:
	if not is_open(i):
		return
	if not Net.online():
		_play_press(i, what, arg)
		return
	var v: View = views[i]
	var shows := []
	for name in SHOWN:
		shows.append(v.get(name).duplicate() if v.get(name) is Dictionary else v.get(name))
	Net.act(self, "net_press", i, [what, arg, shows])


func net_press(i: int, what: String, arg: int, shows: Array) -> void:
	if not what in PRESSES or shows.size() != SHOWN.size():
		return
	var v: View = views[i]
	for n in SHOWN.size():
		if typeof(shows[n]) != typeof(v.get(SHOWN[n])):
			return
	if int(shows[SHOWN.find("chest")]) >= loot.chests.size():
		return
	# (On the other computer the screen is not open; on this one something may have shut it since. The press counts all the
	# same, or the two games would part.)
	var was := v.open
	for n in SHOWN.size():
		v.set(SHOWN[n], shows[n])
	v.open = true
	_play_press(i, what, arg)
	v.open = was
	if not was:
		v.held = {}
		v.chest = -1
		v.shut_at = -1.0


func _play_press(i: int, what: String, arg: int) -> void:
	match what:
		"press": _press(i)
		"turn": _turn(i)
		"quick": _quick(i)
		"drop": _drop(i)
		"to_slot": _to_slot(i, arg)


# --- What the buttons do -------------------------------------------------------------------

## The cursor moves one step. Off the right edge of the inventory it goes into the satchel, and back. Off the foot of
## the inventory (or of the satchel) it goes down into the equipment bar, and back up (version 92).
func move(i: int, d: Vector2i) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	v.note_until = -9.0
	var rows := rows_of(i)
	var size: Vector2i = gear.size_of(i)
	if v.chest >= 0 and v.side == 1:
		var grid := _grid(i)
		var col := v.cslot % grid.x
		var row := v.cslot / grid.x
		if d.x < 0 and col == 0:
			v.side = 0
			v.slot = mini(row, rows - 1) * Bag.COLS + Bag.COLS - 1
		else:
			v.cslot = clampi(row + d.y, 0, grid.y - 1) * grid.x + clampi(col + d.x, 0, grid.x - 1)
	elif v.page == 1 and v.chest < 0:
		# The Character page: the weapon on the left; beside it the head and the body, under them the legs and the
		# boots (version 95). Left from the head or the legs goes to the weapon, right from it to the head.
		if v.eq == 0:
			if d.x > 0:
				v.eq = 1
		else:
			var col := (v.eq - 1) % 2
			var row := (v.eq - 1) / 2
			if d.x < 0 and col == 0:
				v.eq = 0
			else:
				v.eq = 1 + clampi(row + d.y, 0, 1) * 2 + clampi(col + d.x, 0, 1)
	elif v.side == 2:
		# The equipment bar: along it, and back up into the inventory over the slot.
		if d.y < 0:
			v.side = 0
			v.slot = (rows - 1) * Bag.COLS + _col_over(i, v.bar)
		else:
			v.bar = clampi(v.bar + d.x, 0, 7)
	elif v.side == 0:
		var col := v.slot % Bag.COLS
		var row := v.slot / Bag.COLS
		if d.x > 0 and col == Bag.COLS - 1:
			if not _holds_use(v):      # (a thing for the bar does not go into the satchel)
				v.side = 1
				v.cell = Vector2i(0, mini(row, size.y - 1))
				v.cslot = mini(row, _grid(i).y - 1) * _grid(i).x
		elif d.y > 0 and row == rows - 1 and bar_reach(i) and (v.held.is_empty() or _holds_use(v)):
			v.side = 2
			v.bar = _slot_under(i, slot_rect(i, v.slot).get_center().x)
		else:
			col = clampi(col + d.x, 0, Bag.COLS - 1)
			row = clampi(row + d.y, 0, rows - 1)
			v.slot = row * Bag.COLS + col
	else:
		if d.x < 0 and v.cell.x == 0:
			v.side = 0
			v.slot = mini(v.cell.y, rows - 1) * Bag.COLS + Bag.COLS - 1
		elif d.y > 0 and v.cell.y == size.y - 1 and v.held.is_empty() and bar_reach(i):
			v.side = 2
			v.bar = _slot_under(i, cell_rect(i, v.cell).get_center().x)
		else:
			v.cell += d
	if not v.held.is_empty():
		v.note = ""              # ("It does not fit there" was about where it was)
	_keep_in(i)
	Sfx.play(self, "click", -18.0)


## The bar slot nearest under a place across the screen.
func _slot_under(i: int, x: float) -> int:
	var best := 0
	for k in 8:
		if absf(bar_rect(i, k).get_center().x - x) < absf(bar_rect(i, best).get_center().x - x):
			best = k
	return best


## The inventory's column nearest over a bar slot.
func _col_over(i: int, k: int) -> int:
	var x := bar_rect(i, k).get_center().x
	var best := 0
	for c in Bag.COLS:
		if absf(slot_rect(i, c).get_center().x - x) < absf(slot_rect(i, best).get_center().x - x):
			best = c
	return best


## Puts player i's cursor on slot k of the equipment bar (if it can go there now). True if it did.
func to_bar(i: int, k: int) -> bool:
	if not is_open(i) or not bar_reach(i):
		return false
	var v: View = views[i]
	v.side = 2
	v.bar = clampi(k, 0, 7)
	return true


## Pick up what the cursor is on, or put down what is in hand.
func press(i: int) -> void:
	_ask(i, "press")


func _press(i: int) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	if v.chest >= 0:
		_take(i)
		return
	if v.page == 1:
		_equip(i)
		return
	if _holds_use(v):
		_bar_drop(i)
		return
	if v.held.is_empty():
		if v.side == 2:
			_bar_lift(i)
			return
		var u := under_cursor(i)
		if u.is_empty():
			return
		if _for_hotbar(str(u["id"])) and not bool(u["worn"]):
			if bar_reach(i):
				_bar_lift(i)
			else:
				_hotbar(i, str(u["id"]))
			return
		if (Armour.has(u["id"]) or Wares.is_boots(str(u["id"]))) and not bool(u["worn"]):
			_wear(i, str(u["id"]))
			return
		if not Accessories.has(u["id"]):
			say(i, "Only accessories go in the satchel.")
			Sfx.play(self, "click", -14.0, 0.7)
			return
		if v.side == 0:
			# Out of the inventory: it is shown where it would first fit, ready to be put down.
			v.held = {"id": str(u["id"]), "rot": 0, "from": "bag"}
			var fit: Array = gear.first_fit(i, str(u["id"]))
			v.side = 1
			v.cell = Vector2i(int(fit[0]), int(fit[1])) if not fit.is_empty() else Vector2i.ZERO
			if not fit.is_empty():
				v.held["rot"] = int(fit[2])
		else:
			var w: Dictionary = gear.kits[i].worn[int(u["k"])]
			v.held = {"id": str(w["id"]), "rot": int(w["rot"]), "from": int(u["k"])}
			v.cell = Vector2i(int(w["x"]), int(w["y"]))
		v.note = ""
		_keep_in(i)
		Sfx.play(self, "click", -9.0, 1.2)
		return
	var id := str(v.held["id"])
	var from_bag := str(v.held["from"]) == "bag"
	if v.side == 1:
		var ok: bool = gear.wear(i, id, v.cell.x, v.cell.y, int(v.held["rot"])) if from_bag else gear.shift(i, int(v.held["from"]), v.cell.x, v.cell.y, int(v.held["rot"]))
		if not ok:
			say(i, "It does not fit there.")
			Sfx.play(self, "click", -14.0, 0.7)
			return
		if from_bag:
			say(i, "%s is in use." % Accessories.name_of(id))
		Sfx.play(self, "pickup", -9.0, 1.1)
	elif not from_bag:
		if not gear.stow(i, int(v.held["from"])):
			say(i, "Your inventory is full.")
			Sfx.play(self, "click", -14.0, 0.7)
			return
		say(i, "%s is no longer in use." % Accessories.name_of(id))
		Sfx.play(self, "click", -9.0, 0.9)
	v.held = {}
	_keep_in(i)


## A thing for the bar is picked up: from its slot of the bar (the cursor is on it), or out of the inventory, where
## the cursor then goes down to the slot it is in, or to the first free one, ready to put it down.
func _bar_lift(i: int) -> void:
	var v: View = views[i]
	var u := under_cursor(i)
	if v.side == 2:
		if u.has("tool"):
			say(i, FIXED_SLOTS)
			Sfx.play(self, "click", -14.0, 0.7)
			return
		if str(u.get("id", "")) == "":
			return
		v.held = {"id": str(u["id"]), "rot": 0, "use": true, "from": "bar", "k": v.bar}
	else:
		var id := str(u["id"])
		var on: int = tools.hotbar_slot(i, id)
		v.held = {"id": id, "rot": 0, "use": true, "from": "bar" if on >= 0 else "bag", "k": on}
		v.side = 2
		v.bar = on if on >= 0 else _free_slot(i)
	v.note = ""
	Sfx.play(self, "click", -9.0, 1.2)


## The first slot of the bar with nothing in it (of those that are not the weapon's or the tools'), or the first of
## them if all are full.
func _free_slot(i: int) -> int:
	for k in range(tools.FIRST_ITEM, 8):
		if tools.slot_of(i, k) == "":
			return k
	return tools.FIRST_ITEM


## What is in hand goes down where the cursor is: into that slot of the bar (what was there changes places with it,
## or comes off if this came from the inventory); in the inventory it is let go, and comes off the bar if it was on it.
func _bar_drop(i: int) -> void:
	var v: View = views[i]
	var id := str(v.held["id"])
	var name := Bag.name_of(id)
	var from := int(v.held.get("k", -1))
	if v.side == 2:
		if v.bar < tools.FIRST_ITEM:
			say(i, FIXED_SLOTS)
			Sfx.play(self, "click", -14.0, 0.7)
			return
		var ok: bool = tools.move_on(i, from, v.bar) if from >= 0 else tools.put_on(i, id, v.bar) >= 0
		if not ok:
			return
		say(i, "%s is on the bar, in slot %d." % [name, v.bar + 1])
		Sfx.play(self, "pickup", -9.0, 1.1)
	elif from >= 0:
		tools.take_off(i, id)
		say(i, "%s is off the bar." % name)
		Sfx.play(self, "click", -9.0, 0.9)
	v.held = {}
	_keep_in(i)


## A quarter turn: of what is in hand, or of the piece the cursor is on if it has room to turn where it lies.
func turn(i: int) -> void:
	_ask(i, "turn")


func _turn(i: int) -> void:
	if not is_open(i) or (views[i] as View).chest >= 0 or on_equipment(i):
		return
	var v: View = views[i]
	if _holds_use(v) or v.side == 2:
		return
	if not v.held.is_empty():
		if Accessories.turns(str(v.held["id"])):
			v.held["rot"] = posmod(int(v.held["rot"]) + 1, 4)
			v.note = ""
			_keep_in(i)
			Sfx.play(self, "click", -12.0, 1.4)
		return
	var u := under_cursor(i)
	if u.is_empty() or not bool(u["worn"]) or not Accessories.turns(str(u["id"])):
		return
	var w: Dictionary = gear.kits[i].worn[int(u["k"])]
	if gear.shift(i, int(u["k"]), int(w["x"]), int(w["y"]), int(w["rot"]) + 1):
		Sfx.play(self, "click", -12.0, 1.4)
	else:
		say(i, "No room to turn it there. Pick it up first.")
		Sfx.play(self, "click", -14.0, 0.7)


## The quick way: an accessory in the inventory goes to the first place it fits in the satchel; a piece in the
## satchel goes back into the inventory.
func quick(i: int) -> void:
	_ask(i, "quick")


func _quick(i: int) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	if v.chest >= 0:
		_take_all(i)
		return
	if not v.held.is_empty():
		return
	if on_equipment(i):
		_equip(i)
		return
	var u := under_cursor(i)
	if u.is_empty():
		return
	if v.side == 2:
		# On the bar: what is in the slot comes off it (it stays in the inventory). The tools stay.
		if u.has("tool"):
			say(i, FIXED_SLOTS)
			Sfx.play(self, "click", -14.0, 0.7)
		elif str(u["id"]) != "" and tools.take_off(i, str(u["id"])):
			say(i, "%s is off the bar." % Bag.name_of(str(u["id"])))
			Sfx.play(self, "click", -9.0, 0.9)
		return
	var id := str(u["id"])
	if _for_hotbar(id):
		_hotbar(i, id)
		return
	if Armour.has(id) or Wares.is_boots(id):
		_wear(i, id)
		return
	if not Accessories.has(id):
		say(i, "Only accessories go in the satchel.")
		Sfx.play(self, "click", -14.0, 0.7)
	elif bool(u["worn"]):
		if gear.stow(i, int(u["k"])):
			say(i, "%s is no longer in use." % Accessories.name_of(id))
			Sfx.play(self, "click", -9.0, 0.9)
		else:
			say(i, "Your inventory is full.")
			Sfx.play(self, "click", -14.0, 0.7)
	else:
		var fit: Array = gear.first_fit(i, id)
		if not fit.is_empty() and gear.wear(i, id, int(fit[0]), int(fit[1]), int(fit[2])):
			say(i, "%s is in use." % Accessories.name_of(id))
			Sfx.play(self, "pickup", -9.0, 1.1)
		else:
			say(i, "No room in the satchel. Move or turn something.")
			Sfx.play(self, "click", -14.0, 0.7)
	_keep_in(i)


## Can player i drop what their cursor is on? Only a thing in the bag, with nothing in hand and no chest open.
func can_drop(i: int) -> bool:
	if not is_open(i) or loot == null or not ("drops" in loot) or loot.drops == null:
		return false
	var v: View = views[i]
	return v.chest < 0 and v.page == 0 and v.side == 0 and v.held.is_empty() and not in_slot(i, v.slot).is_empty()


## What the foot says of it ("" when nothing can be dropped): the button, for the device player i is on.
func drop_hint(i: int) -> String:
	if not can_drop(i):
		return ""
	return "Select: drop" if players[i].input.on_pad() else "G: drop"


## Drops the stack the cursor is on onto the ground in front of player i (version 120), for whoever picks it up.
func drop(i: int) -> void:
	_ask(i, "drop")


func _drop(i: int) -> void:
	if not can_drop(i):
		return
	var v: View = views[i]
	var s := in_slot(i, v.slot)
	var id := str(s[0])
	var n := int(s[1])
	var went: int = loot.drops.let_go(i, id, n)
	if went <= 0:
		Sfx.play(self, "click", -14.0, 0.7)
		return
	if _for_hotbar(id) and _bag(i).count(id) <= 0 and tools.hotbar_slot(i, id) >= 0:
		tools.take_off(i, id)      # (none left: its slot on the bar is free again)
	say(i, "Dropped %s. It lies in front of you." % (name_of(id) if went <= 1 else "%s x %d" % [name_of(id), went]))
	_keep_in(i)


## A piece of armour from the inventory is worn in its place (what was worn there goes back into the inventory). The
## note says so; the Character page shows it.
func _wear(i: int, id: String) -> void:
	if Wares.is_boots(id):
		if gear.boots_on(i, id):
			say(i, "You wear %s." % Bag.name_of(id))
			Sfx.play(self, "pickup", -9.0, 1.1)
			_keep_in(i)
		return
	if not gear.put_on(i, id):
		return
	say(i, "You wear the %s: defence %d." % [Armour.name_of(id).to_lower(), gear.defence(i)])
	Sfx.play(self, "pickup", -9.0, 1.1)
	_keep_in(i)


## E (A, Q, Y or a click) on the equipment page: the weapon comes off or goes back into the hand; a worn piece of
## armour goes into the inventory.
func _equip(i: int) -> void:
	var v: View = views[i]
	if v.eq == 0:
		if game == null or not game.has_method("set_hands_empty"):
			return
		var empty := not _hands_empty(i)
		game.set_hands_empty(i, empty)
		say(i, "Your weapon is off. Your hands are empty." if empty else "Your weapon is back in your hand.")
		Sfx.play(self, "click" if empty else "pickup", -9.0, 0.9 if empty else 1.1)
		return
	if v.eq == BOOTS_SPOT:
		var pair: String = gear.boots_of(i)
		if pair == "":
			say(i, "No boots are worn. Pip has a pair to sell.")
			Sfx.play(self, "click", -14.0, 0.7)
		elif gear.boots_off(i):
			say(i, "%s are in your inventory." % Bag.name_of(pair))
			Sfx.play(self, "click", -9.0, 0.9)
		else:
			say(i, "Your inventory is full.")
			Sfx.play(self, "click", -14.0, 0.7)
		return
	var slot := eq_slot(v.eq)
	var id: String = gear.worn_in(i, slot)
	if id == "":
		say(i, "Nothing is worn on your %s." % slot)
		Sfx.play(self, "click", -14.0, 0.7)
		return
	if not gear.take_off(i, slot):
		say(i, "Your inventory is full.")
		Sfx.play(self, "click", -14.0, 0.7)
		return
	say(i, "The %s is in your inventory." % Armour.name_of(id).to_lower())
	Sfx.play(self, "click", -9.0, 0.9)


## The screen turns to its other page, the inventory or the Character page (C, LB or RB, or a click on a tab); to
## page `to` if it says which. Not with a chest open or something in hand.
func flip(i: int, to := -1) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	if v.chest >= 0 or not v.held.is_empty():
		return
	var next := (1 - v.page) if to < 0 else clampi(to, 0, 1)
	if next == v.page:
		return
	v.page = next
	v.note_until = -9.0
	if next == 0:
		v.side = 0
	_keep_in(i)
	_redraw_hud()                # (version 141: the satchel's belt is only on the inventory page)
	Sfx.play(self, "click", -12.0, 1.2)


## Is it something that goes on the hotbar?
func _for_hotbar(id: String) -> bool:
	return tools != null and id in tools.USABLE


## A number key on something for the bar: into that slot.
func _to_slot(i: int, k: int) -> void:
	var u := under_cursor(i)
	if not u.is_empty() and _for_hotbar(str(u["id"])):
		_hotbar(i, str(u["id"]), k)


## On the bar, or off it, the quick way: Q or Y on it in the inventory (E, A or a click too where the cursor cannot
## go down into the bar). Into slot k (0 to 7) when a number key says which.
func _hotbar(i: int, id: String, k := -1) -> void:
	var name := Bag.name_of(id)
	if k < 0 and tools.hotbar_slot(i, id) >= 0:
		tools.take_off(i, id)
		say(i, "%s is off the bar." % name)
		Sfx.play(self, "click", -9.0, 0.9)
		return
	if k >= 0 and k < tools.FIRST_ITEM:
		say(i, FIXED_SLOTS)
		Sfx.play(self, "click", -14.0, 0.7)
		return
	var got: int = tools.put_on(i, id, k)
	if got < 0:
		say(i, "The bar is full. Take something off first.")
		Sfx.play(self, "click", -14.0, 0.7)
		return
	say(i, "%s is on the bar, in slot %d." % [name, got + 1])
	Sfx.play(self, "pickup", -9.0, 1.1)


## With a chest open: the stack under the cursor goes into your inventory (coins into your purse), as much as fits.
## On your own inventory's side nothing happens: things cannot be put in a chest.
func _take(i: int) -> void:
	var v: View = views[i]
	if v.side == 0:
		if not in_store(i):
			say(i, "Things go only into a chest put down at your base.")
			Sfx.play(self, "click", -14.0, 0.7)
			return
		# Into the base's chest (version 97): the stack the cursor is on, as much of it as fits.
		var s := in_slot(i, v.slot)
		if s.is_empty():
			return
		var went: int = loot.put_in(v.chest, i, v.slot)
		if went <= 0:
			say(i, "The chest is full.")
			Sfx.play(self, "click", -14.0, 0.7)
			return
		say(i, "Put in the chest." if went >= int(s[1]) else "The chest is full: the rest stays with you.")
		Sfx.play(self, "pickup", -9.0, 0.9)
		_keep_in(i)
		return
	var c := in_chest_slot(i, v.cslot)
	if c.is_empty():
		return
	var got: int = loot.take(v.chest, i, v.cslot)
	if got <= 0:
		say(i, "Your inventory is full.")
		Sfx.play(self, "click", -14.0, 0.7)
		return
	if got < int(c[1]):
		say(i, "Your inventory is full: the rest stays in the chest.")
	Sfx.play(self, "pickup", -9.0, 1.1)
	_emptied(i)


## With a chest open: everything in it that fits.
func _take_all(i: int) -> void:
	var v: View = views[i]
	if not loot.has_left(v.chest, i):
		return
	var before := _held_in(i)
	if not loot.take_all(v.chest, i):
		var moved := _held_in(i) < before
		say(i, "Your inventory is full: the rest stays in the chest." if moved else "Your inventory is full.")
		Sfx.play(self, "pickup" if moved else "click", -9.0 if moved else -14.0, 1.1 if moved else 0.7)
		return
	Sfx.play(self, "pickup", -9.0, 1.1)
	_emptied(i)


## How many things the chest open on player i's screen still holds for them.
func _held_in(i: int) -> int:
	var n := 0
	for slot in loot.left_in((views[i] as View).chest, i):
		n += int(slot[1])
	return n


## An emptied chest's screen closes by itself a moment later (not the base's chest: things go into it too).
func _emptied(i: int) -> void:
	var v: View = views[i]
	if v.chest >= 0 and not in_store(i) and not loot.has_left(v.chest, i):
		v.shut_at = t + SHUT_AFTER


## Back: lets go of what is in hand (it stays where it was), or closes the screen.
func back(i: int) -> void:
	if not is_open(i):
		return
	var v: View = views[i]
	if v.held.is_empty():
		close(i)
		return
	if str(v.held["from"]) == "bag":
		v.side = 0
	elif _holds_use(v):
		v.side = 2
		v.bar = int(v.held.get("k", v.bar))
	v.held = {}
	_keep_in(i)
	Sfx.play(self, "click", -14.0, 0.7)


# --- The controls ---------------------------------------------------------------------------

## Whose press is this? The player on that device (one player alone has every device). -1: nobody's.
func _whose(event: InputEvent) -> int:
	if Net.online():
		return Net.me()          # (one player to a computer: every press here is theirs)
	for i in players.size():
		if is_instance_valid(players[i]) and players[i].input != null and players[i].input.owns(event):
			return i
	return -1


func _input(event: InputEvent) -> void:
	if game == null or views.is_empty():
		return
	var i := _whose(event)
	var opens: bool = (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_TAB) \
		or Pad.is_pad(event, "inventory")
	if opens:
		if event.is_pressed() and not event.is_echo() and i >= 0:
			if is_open(i):
				close(i)
				get_viewport().set_input_as_handled()
			elif open(i):
				get_viewport().set_input_as_handled()
		return
	if not any_open():
		return
	if Net.hold(self, event):          # (online, while the last press is on its way: this one comes after it)
		get_viewport().set_input_as_handled()
		return
	# No press of whoever has theirs open goes on to anything behind (the pause menu), and nobody's while the game is stopped.
	if not is_open(i) and not stops:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if not is_open(i):
		return
	var v: View = views[i]
	if event is InputEventMouseMotion:
		_point(i, root.get_local_mouse_position())
		return
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis != JOY_AXIS_LEFT_X and jm.axis != JOY_AXIS_LEFT_Y:
			return
		var key := "%d:%d" % [jm.device, jm.axis]
		if absf(jm.axis_value) < 0.3:
			stick_ready[key] = true
		elif absf(jm.axis_value) > 0.6 and stick_ready.get(key, true):
			stick_ready[key] = false
			var step := 1 if jm.axis_value > 0.0 else -1
			move(i, Vector2i(step, 0) if jm.axis == JOY_AXIS_LEFT_X else Vector2i(0, step))
		return
	# Start closes it, also straight after it was opened (the wait below is for the button that opened it, which Start
	# never is: a quick Start did nothing until 23 December).
	if event.is_pressed() and Pad.is_pad(event, "pause"):
		close(i)
		return
	if not event.is_pressed() or t - v.opened_at < 0.12:
		return
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		match code:
			KEY_A, KEY_LEFT: move(i, Vector2i(-1, 0))
			KEY_D, KEY_RIGHT: move(i, Vector2i(1, 0))
			KEY_W, KEY_UP: move(i, Vector2i(0, -1))
			KEY_S, KEY_DOWN: move(i, Vector2i(0, 1))
		if event.is_echo():
			return
		if code >= KEY_1 and code <= KEY_8 and v.chest < 0 and v.held.is_empty() and v.page == 0 and v.side != 2:
			var u := under_cursor(i)
			if not u.is_empty() and _for_hotbar(str(u["id"])):
				_ask(i, "to_slot", code - KEY_1)
			return
		match code:
			KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: press(i)
			KEY_R: turn(i)
			KEY_Q: quick(i)
			KEY_C: flip(i)
			KEY_G: drop(i)
			KEY_ESCAPE, KEY_BACKSPACE: back(i)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT: move(i, Vector2i(-1, 0))
			JOY_BUTTON_DPAD_RIGHT: move(i, Vector2i(1, 0))
			JOY_BUTTON_DPAD_UP: move(i, Vector2i(0, -1))
			JOY_BUTTON_DPAD_DOWN: move(i, Vector2i(0, 1))
			JOY_BUTTON_A: press(i)
			JOY_BUTTON_X: turn(i)
			JOY_BUTTON_Y: quick(i)
			JOY_BUTTON_B: back(i)
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: flip(i)
			JOY_BUTTON_BACK: drop(i)
	elif event is InputEventMouseButton:
		_click(i, (event as InputEventMouseButton).button_index, root.get_local_mouse_position())


## A mouse button on player i's screen: a tab, the chest's "take all" plate, one of the buttons' words, else what is in
## the slot under it.
func _click(i: int, b: int, m: Vector2) -> void:
	var v: View = views[i]
	if b == MOUSE_BUTTON_LEFT:
		for n in PAGES.size() if v.chest < 0 else 0:
			if tab_rect(i, n).has_point(m):
				flip(i, n)
				return
		if chest_look(i) and take_all_rect(i).has_point(m):
			quick(i)
			return
		var word := Plain.foot_at(foot, m) if plain() else []
		if not word.is_empty():
			_foot_press(i, word)
			return
	if not _point(i, m):
		return
	if b == MOUSE_BUTTON_LEFT:
		press(i)
	elif b == MOUSE_BUTTON_RIGHT:
		if v.held.is_empty():
			quick(i)
		else:
			turn(i)


## One of the buttons' words was clicked (version 166): what its button does.
func _foot_press(i: int, word: Array) -> void:
	match str(word[1]) if str(word[1]) != "" else str(word[2]).get_slice(":", 0):
		"e", "pad_a": press(i)
		"r", "pad_x": turn(i)
		"q", "pad_y": quick(i)
		"c", "pad_lb", "pad_rb": flip(i)
		"key:G", "pad_select": drop(i)
		"esc", "pad_b": back(i)
		"tab", "Tab": close(i)


## The mouse is at `m`: the cursor of player i goes to the slot or the cell under it. False if it is over neither.
func _point(i: int, m: Vector2) -> bool:
	var v: View = views[i]
	if v.chest < 0 and v.page == 1:
		for n in EQ_SPOTS:
			if eq_rect(i, n).has_point(m):
				v.eq = n
				return true
		return false
	for n in _slots(i):
		if slot_rect(i, n).has_point(m):
			v.side = 0
			v.slot = n
			return true
	if bar_reach(i) and (v.held.is_empty() or _holds_use(v)):
		for k in 8:
			if bar_rect(i, k).has_point(m):
				v.side = 2
				v.bar = k
				return true
	if v.chest >= 0:
		for n in _grid(i).x * _grid(i).y:
			if chest_rect(i, n).has_point(m):
				v.side = 1
				v.cslot = n
				return true
		return false
	if _holds_use(v):
		return false
	var size: Vector2i = gear.size_of(i)
	for y in size.y:
		for x in size.x:
			if cell_rect(i, Vector2i(x, y)).has_point(m):
				v.side = 1
				v.cell = Vector2i(x, y)
				_keep_in(i)
				return true
	return false


# --- Drawing ----------------------------------------------------------------------------------

func _words(f: Font, at: Vector2, text: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(f, at + Vector2(1, 1), text, align, width, size, Color(SHADOW, SHADOW.a * col.a))
	root.draw_string(f, at, text, align, width, size, col)


## Words broken into lines no wider than `width`.
static func lines_of(f: Font, text: String, size: int, width: float) -> Array:
	var lines: Array = []
	for part in text.split("\n"):      # (a break written into the words is kept)
		var now := ""
		for word in part.split(" ", false):
			var longer := word if now == "" else now + " " + word
			if now != "" and f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				lines.append(now)
				now = word
			else:
				now = longer
		if now != "":
			lines.append(now)
	return lines


## An accessory's picture in the satchel, turned by quarter turns, the top left of its box at `at`.
func _draw_piece(id: String, rot: int, at: Vector2, tint := Color.WHITE) -> void:
	var tex := Art.texture("accessories/%s_pack.png" % id)
	if tex == null:
		return
	var s := tex.get_size()
	match posmod(rot, 4):
		0: root.draw_set_transform(at, 0.0, Vector2.ONE)
		1: root.draw_set_transform(at + Vector2(s.y, 0), PI * 0.5, Vector2.ONE)
		2: root.draw_set_transform(at + Vector2(s.x, s.y), PI, Vector2.ONE)
		3: root.draw_set_transform(at + Vector2(0, s.x), -PI * 0.5, Vector2.ONE)
	root.draw_texture(tex, Vector2.ZERO, tint)
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_cell(name: String, at: Vector2, tint := Color.WHITE) -> void:
	var tex := Art.texture("accessories/%s.png" % name)
	if tex != null:
		root.draw_texture(tex, at, tint)
	else:
		root.draw_rect(Rect2(at, Vector2(SLOT, SLOT)), FAINT, false, 1.0)


## The cursor's brackets over a slot or a cell: pale for one player, in their own colour with two.
func _draw_cursor(i: int, at: Vector2) -> void:
	var col: Color = Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()] if _shared() else INK
	if ItemArt.draw(root, "slot_cursor", at, 1.0, col) == Vector2.ZERO:
		root.draw_rect(Rect2(at + Vector2(0.5, 0.5), Vector2(SLOT - 1.0, SLOT - 1.0)), col, false, 1.0)


func _draw_screen() -> void:
	if not any_open() or gear == null:
		return
	var me: int = Hud.lead()
	if plain():
		# (The world is dimmed under the HUD by its dimmer; the bar stays lit there, where it is.)
		var pv: View = views[me]
		foot = []
		if pv.open and satchel_look(me):
			_draw_sat(me)
			return
		if pv.open and chest_look(me):
			_draw_chest_look(me)
			return
		if pv.open:
			if pv.side == 2 and bar_reach(me):
				var bslot := bar_rect(me, pv.bar)
				if _holds_use(pv):
					ItemArt.draw_small(root, str(pv.held["id"]), Rect2(bslot.position + Vector2(-1.0, -4.0 if fmod(t, 0.8) < 0.4 else -3.0), bslot.size))
				Plain.cursor(root, bslot)
			_draw_plain(me)
		return
	if covers():
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.6))
	# One player: the equipment bar stays lit, where it is, under the open screen (version 92).
	if views.size() > 0 and bar_lit(me):
		var v: View = views[me]
		tools.draw_bar(root, me)
		if v.side == 2 and bar_reach(me):
			var slot := bar_rect(me, v.bar)
			if _holds_use(v):
				# What is in hand hovers over the slot it would go into.
				ItemArt.draw_small(root, str(v.held["id"]), Rect2(slot.position + Vector2(-1.0, -4.0 if fmod(t, 0.8) < 0.4 else -3.0), slot.size))
			_draw_brackets(me, slot)
	for i in views.size():
		if (views[i] as View).open:
			_draw_view(i)


func _draw_view(i: int) -> void:
	var v: View = views[i]
	var silk := Art.font("Silkscreen-Regular")
	var bag := _bag(i)
	var r := plate(i)
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, PLATE)
	if v.chest < 0:
		_draw_tabs(i)
		if v.page == 1:
			_draw_character(i)
			# (Whose page it is, over the plate's right end: 23 December.)
			Plain.text(root, Vector2(r.position.x, r.position.y - 14.0), str(players[i].called), "text", Plain.HEAD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4.0)
			return
	var x := r.position.x + PAD
	var y := r.position.y
	var sx := x + SLOT * 6.0 + GAP

	# The inventory: BAG (or the backpack that makes it bigger), and how full it is.
	root.draw_string(silk, Vector2(x + 1.0, y + 17.0), title_of(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()] if _shared() else AMBER)
	_words(silk, Vector2(x, y + 17.0), "%d / %d" % [bag.slots.size(), bag.cap()], 8, DIM if bag.slots.size() < bag.cap() else AMBER, SLOT * 6.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for n in _slots(i):
		var at := slot_rect(i, n).position
		var over := n >= bag.cap()
		if over:
			_draw_cell("cell_blocked", at)      # past the last slot: it is kept, and nothing new goes in until there is room
		elif ItemArt.draw(root, "slot", at) == Vector2.ZERO:
			Art.draw_nine(root, "swing/ui/well.png", Rect2(at, Vector2(SLOT, SLOT)), 3)
		var s := in_slot(i, n)
		if s.is_empty():
			continue
		var id := str(s[0])
		var lifted: bool = not v.held.is_empty() and str(v.held["from"]) == "bag" and v.held["id"] == id and n == _first_slot_of(i, id)
		if Accessories.has(id):
			Rarity.draw_edge(root, Rect2(at, Vector2(SLOT, SLOT)), id)
			var icon := Art.texture("accessories/%s_icon.png" % id)
			if icon != null:
				root.draw_texture(icon, at, Color(1, 1, 1, 0.3) if lifted else Color.WHITE)
		else:
			_draw_thing(id, int(s[1]), at)
			var on: int = tools.hotbar_slot(i, id) if _for_hotbar(id) else -1
			if on >= 0:
				_words(silk, Vector2(at.x + 2.0, at.y + 8.0), str(on + 1), 8, AMBER)      # which slot of the bar it is in

	if v.chest >= 0:
		_draw_chest(i, sx, y)
	else:
		_draw_satchel(i, sx, y)

	# The cursor.
	if v.chest >= 0 and v.side == 1:
		_draw_cursor(i, chest_rect(i, v.cslot).position)
	elif v.chest >= 0:
		_draw_cursor(i, slot_rect(i, v.slot).position)
	_draw_foot(i)


# --- The no-plates look (version 135) -------------------------------------------------------------

func _draw_plain(i: int) -> void:
	var v: View = views[i]
	var r := plate(i)
	var pad: bool = players[i].input.on_pad()
	if v.chest < 0:
		Plain.tabs(root, tabs_at(i), PAGES, v.page, pad)
		if v.page == 1:
			_draw_plain_character(i)
			return
	else:
		var cw := Plain.text(root, Vector2(r.position.x + 14.0, r.position.y + 7.0), "CHEST" if not in_store(i) else "YOUR CHEST", "bold", Plain.HEAD)
		var share: Array = loot.left_in(v.chest, i)
		var says := "put in, take out" if in_store(i) else ("take what you want" if not share.is_empty() else "empty")
		Plain.text(root, Vector2(r.position.x + 14.0 + cw + 10.0, r.position.y + 9.0), says, "text", Plain.DIM)
	var bag := _bag(i)
	var bx := r.position.x + 14.0
	var ps := pitch_of(i)
	var head_y := r.position.y + 36.0
	# The bag (or the backpack that makes it bigger), and how full it is.
	Plain.text(root, Vector2(bx, head_y), title_of(i), "caps", Plain.HEAD)
	Plain.text(root, Vector2(bx, head_y - 1.0), "%d / %d" % [bag.slots.size(), bag.cap()], "small", Plain.DIM if bag.slots.size() < bag.cap() else AMBER, HORIZONTAL_ALIGNMENT_RIGHT, float(Bag.COLS) * ps.x - 3.0)
	for n in _slots(i):
		var sr := slot_rect(i, n)
		if n >= bag.cap():
			Plain.box(root, sr, 8, Color(0.3, 0.05, 0.05, 0.35), Color(1, 0.4, 0.4, 0.25))      # past the last slot
		else:
			Plain.slot(root, sr)
		var got := in_slot(i, n)
		if got.is_empty():
			continue
		var id := str(got[0])
		var lifted: bool = not v.held.is_empty() and str(v.held["from"]) == "bag" and v.held["id"] == id and n == _first_slot_of(i, id)
		_draw_plain_thing(id, int(got[1]), sr, Color(1, 1, 1, 0.3) if lifted else Color.WHITE)
		var on: int = tools.hotbar_slot(i, id) if _for_hotbar(id) else -1
		if on >= 0:
			Plain.text(root, sr.position + Vector2(2.0, 0.5), str(on + 1), "small", AMBER)      # which slot of the bar it is in
	if v.chest >= 0:
		_draw_plain_chest(i)
	else:
		_draw_plain_satchel(i)
	_draw_card(i, card_rect(i))
	# A note on what was just done, over the buttons; then the buttons.
	var fy := r.end.y - 34.0
	if t < v.note_until and v.note != "":
		Plain.text(root, Vector2(bx, fy - 14.0), v.note, "text", AMBER)
	var hints := hints_of(i)
	foot = Plain.foot(root, Vector2(bx, fy), _prompt_items(str(hints[0]) + ("     " + drop_hint(i) if drop_hint(i) != "" and str(hints[0]) != "" else ""), pad))
	foot += Plain.foot(root, Vector2(bx, fy + 15.0), _prompt_items(str(hints[1]), pad))


## A stack in a slot of the no-plates look: its rarity's glow under its picture, how many in the corner.
func _draw_plain_thing(id: String, n: int, sr: Rect2, tint := Color.WHITE, pocket := Rect2()) -> void:
	var mid := sr.get_center()
	if Bag.is_boss(id):
		Plain.box(root, sr.grow(-1.0), 8, Color(0, 0, 0, 0), Color(Rarity.ink_of("quest"), 0.8), 2)
	if Accessories.has(id):
		var icon := Art.texture("accessories/%s_icon.png" % id)
		if icon != null:
			root.draw_texture(icon, (mid - icon.get_size() * 0.5).floor(), tint)
		return
	if Rarity.is_part(id):
		Rarity.draw_in(root, id, Rect2(mid - Vector2(12, 12), Vector2(24, 24)), 1.0, tint)
		return
	var rare := Rarity.of(id)
	if rare in ["rare", "epic", "legendary"]:
		var g := SwordArt.slot_glow(rare)
		if g != null:
			root.draw_texture(g, (mid - g.get_size() * 0.5).round(), Color(1, 1, 1, tint.a))
	var icon := ItemArt.icon(id)
	if icon != null:
		root.draw_texture(icon, (mid - icon.get_size() * 0.5).floor(), tint)
	else:
		var one := ItemArt.size("item_" + id)
		ItemArt.draw(root, "item_" + id, (mid - one * 0.5).floor(), 1.0, tint)
	if Bag.stack_of(id) > 1 or n > 1:
		if pocket.size.x > 0.0:
			# (the satchel look: at the pocket's bottom right, on its leather lip)
			Plain.text(root, Vector2(pocket.position.x, pocket.end.y - 11.0), str(n), "small", Color(Plain.CREAM, tint.a), HORIZONTAL_ALIGNMENT_RIGHT, pocket.size.x - 2.5)
		else:
			if icon != null and icon.get_height() > 16:
				# (a picture as big as its pocket reaches under the number: a soft dark behind it)
				var wide := Plain.width(str(n), "small")
				root.draw_rect(Rect2(sr.end.x - 3.0 - wide, sr.end.y - 8.5, wide + 2.0, 8.0), Color(0.08, 0.06, 0.07, 0.6 * tint.a))
			Plain.text(root, Vector2(sr.position.x, sr.end.y - 9.5), str(n), "small", Color(Plain.CREAM, tint.a), HORIZONTAL_ALIGNMENT_RIGHT, sr.size.x - 2.0)


func _draw_plain_satchel(i: int) -> void:
	var v: View = views[i]
	var r := plate(i)
	var sx := right_x(i)
	var size: Vector2i = gear.size_of(i)
	var sat: int = gear.satchel_now(i)
	var as_pouch := satchel_look(i)        # (version 141: the kit's pouch is the panel; its name and words are drawn with it)
	var head_y := r.position.y + 36.0
	if not as_pouch:
		var hw := Plain.text(root, Vector2(sx, head_y), "SATCHEL" if sat == 0 else str(Gear.SATCHELS[sat]["name"]).to_upper(), "caps", Plain.HEAD)
		Plain.text(root, Vector2(sx + hw + 8.0, head_y - 1.0), "in use", "small", Plain.TEAL_WORD)
	var worn: Array = gear.kits[i].worn
	var held_k := int(v.held["from"]) if not v.held.is_empty() and str(v.held["from"]) != "bag" else -1
	var full_cells: Dictionary = gear.taken(i, held_k)
	if not as_pouch:
		for cy in size.y:
			for cx in size.x:
				var c := Vector2i(cx, cy)
				Plain.box(root, cell_rect(i, c).grow(-1.0), 8, Color(0, 0, 0, (90.0 if full_cells.has(c) else 70.0) / 255.0), Color(1, 1, 1, 30.0 / 255.0))
	for k in worn.size():
		var piece: Dictionary = worn[k]
		_draw_piece(str(piece["id"]), int(piece["rot"]), cell_rect(i, Vector2i(int(piece["x"]), int(piece["y"]))).position, Color(1, 1, 1, 0.3) if k == held_k else Color.WHITE)
	if not as_pouch:
		var under := r.position.y + N_HEAD + float(size.y) * N_CELL + 4.0
		for n in [0, 1]:
			Plain.text(root, Vector2(sx, under + 10.0 * float(n)), ["Accessories here", "are worn."][n], "small", Plain.DIM)
	# What is in hand, and the cursor.
	if _holds_use(v) or v.side == 2:
		if v.side == 0:
			var sr := slot_rect(i, v.slot)
			if _holds_use(v):
				ItemArt.draw_small(root, str(v.held["id"]), Rect2(sr.position + Vector2(2, -3.0 if fmod(t, 0.8) < 0.4 else -2.0), Vector2(24, 24)))
			Plain.cursor(root, sr)
	elif not v.held.is_empty():
		var id := str(v.held["id"])
		var rot := int(v.held["rot"])
		if v.side == 1:
			var fits: bool = gear.fits(i, id, v.cell.x, v.cell.y, rot, held_k)
			for c in Accessories.cells(id, rot):
				var bad := full_cells.has(v.cell + c)
				Plain.box(root, cell_rect(i, v.cell + c).grow(-1.0), 8, Color(0.6, 0.1, 0.1, 0.35) if bad else Color(0.3, 0.6, 0.4, 0.3))
			_draw_piece(id, rot, cell_rect(i, v.cell).position + Vector2(0, -2.0 if fmod(t, 0.8) < 0.4 else -1.0), Color(1, 1, 1, 0.95 if fits else 0.6))
			var box := Rect2(cell_rect(i, v.cell).position, Vector2.ZERO)
			for c in Accessories.cells(id, rot):
				box = box.merge(cell_rect(i, v.cell + c))
			Plain.cursor(root, box.grow(-1.0))
		else:
			var sr := slot_rect(i, v.slot)
			var icon := Art.texture("accessories/%s_icon.png" % id)
			if icon != null:
				root.draw_texture(icon, (sr.get_center() - icon.get_size() * 0.5).floor() + Vector2(0, -2.0 if fmod(t, 0.8) < 0.4 else -1.0))
			Plain.cursor(root, sr)
	elif v.side == 0:
		Plain.cursor(root, slot_rect(i, v.slot))
	else:
		Plain.cursor(root, cell_rect(i, v.cell).grow(-1.0))


func _draw_plain_chest(i: int) -> void:
	var v: View = views[i]
	var r := plate(i)
	var sx := right_x(i)
	var share: Array = loot.left_in(v.chest, i)
	var cols := _grid(i).x
	var cap := cols * _grid(i).y
	var head_y := r.position.y + 36.0
	Plain.text(root, Vector2(sx, head_y), "IN THE CHEST", "caps", Plain.HEAD)
	Plain.text(root, Vector2(sx, head_y - 1.0), "%d / %d" % [share.size(), cap], "small", Plain.DIM, HORIZONTAL_ALIGNMENT_RIGHT, float(cols) * pitch_of(i).x - 3.0)
	for n in cap:
		var cr := chest_rect(i, n)
		Plain.slot(root, cr)
		if n < share.size():
			_draw_plain_thing(str(share[n][0]), int(share[n][1]), cr)
	Plain.cursor(root, chest_rect(i, v.cslot) if v.side == 1 else slot_rect(i, v.slot))


# --- The inventory as an open satchel (version 141) -------------------------------------------------

static var _vig: ImageTexture

## The soft dark toward the screen's edges that the kit lays over the dimmed world (nothing in the middle, 150 of 255
## at the corners), made once, a quarter of the view's size.
static func _sat_vignette() -> Texture2D:
	if _vig == null:
		var img := Image.create(160, 90, false, Image.FORMAT_RGBA8)
		for y in 90:
			for x in 160:
				var dx := (float(x) * 4.0 + 2.0 - 320.0) / 380.0
				var dy := (float(y) * 4.0 + 2.0 - 180.0) / 235.0
				img.set_pixel(x, y, Color(6.0 / 255.0, 5.0 / 255.0, 6.0 / 255.0, clampf(dx * dx + dy * dy, 0.0, 1.0) * 150.0 / 255.0))
		_vig = ImageTexture.create_from_image(img)
	return _vig


## The satchel look's cursor: a pale gold frame a dot and a half outside a pocket or a loop, with a faint gold fill.
func _sat_cursor(r: Rect2) -> void:
	Plain.box(root, r.grow(1.5), 9, Color(Plain.SEL, 24.0 / 255.0), Color(Plain.SEL, 230.0 / 255.0), 2)


func _draw_sat(i: int) -> void:
	var v: View = views[i]
	var pad: bool = players[i].input.on_pad()
	var book := sat_book()
	var pouch := _sat_pouch(i)
	# The dark toward the screen's edges, then the kit's four pieces in its order: bag, pouch, tag, belt.
	root.draw_texture_rect(_sat_vignette(), Rect2(Vector2.ZERO, SCREEN), false, Color(1, 1, 1, _dark()))
	for piece in [_sat_bag(i), pouch, book.get("tag", {}), book.get("belt", {})]:
		_draw_kit(SAT, piece)
	Plain.tabs(root, tabs_at(i), PAGES, v.page, pad)
	_draw_sat_bag(i)
	# The pouch: the satchel's name over it, and under it what it is for.
	var sat: int = gear.satchel_now(i)
	var title: Array = pouch.get("title_centre", [454, 99])
	Plain.text(root, Vector2(float(title[0]) - 70.0, float(title[1])), "SATCHEL" if sat == 0 else str(Gear.SATCHELS[sat]["name"]), "caps", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, 140.0)
	var under := float(pouch.get("under_text_top", 217))
	for n in 2:
		Plain.text(root, Vector2(float(title[0]) - 70.0, under + 9.0 * float(n)), ["worn while", "in the pouch"][n], "small", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, 140.0)
	# The belt: what is in each loop (the equipment bar's own slots), the one in hand in a fainter frame; with the
	# keyboard, each slot's number key small in its corner.
	for k in tools.HOTBAR:
		tools.draw_slot(root, i, k, belt_slot(i, k), Color.WHITE)
		if not pad:
			Plain.text(root, bar_rect(i, k).position + Vector2(2.5, 1.0), str(k + 1), "small", Color(Plain.CREAM, 150.0 / 255.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		if k == tools.hands[i].slot:
			Plain.box(root, bar_rect(i, k).grow(1.0), 8, Color(0, 0, 0, 0), Color(Plain.SEL, 150.0 / 255.0), 2)
	if v.side == 2 and bar_reach(i):
		if _holds_use(v):
			# What is in hand hovers over the loop it would go into.
			ItemArt.draw_small(root, str(v.held["id"]), Rect2(belt_slot(i, v.bar).position + Vector2(-1.0, -4.0 if fmod(t, 0.8) < 0.4 else -3.0), Vector2(SLOT, SLOT)))
		_sat_cursor(bar_rect(i, v.bar))
	# What is worn in the pouch, what is in hand, and the cursor in the bag or the pouch: as the no-plates look.
	_draw_plain_satchel(i)
	_draw_tag(i)
	_draw_sat_prompts(i)


## A piece of a kit, at its own place in the view.
func _draw_kit(from: String, piece: Dictionary) -> void:
	var tex := Art.texture(from + str(piece.get("file", "")).get_file())
	if tex != null:
		root.draw_texture(tex, Vector2(float(piece.get("x", 0)), float(piece.get("y", 0))))


## What is in the open bag: how full it is on the brass plate on its flap, and each pocket's thing.
func _draw_sat_bag(i: int) -> void:
	var v: View = views[i]
	var bag := _bag(i)
	var bk := _sat_bag(i)
	var count_at: Array = sat_book().get("count_text_centre", [286, 48])
	Plain.text(root, Vector2(float(count_at[0]) - 40.0, float(count_at[1]) + 2.0), "%d / %d" % [bag.slots.size(), bag.cap()], "text",
			SAT_COUNT if bag.slots.size() < bag.cap() else SAT_FULL, HORIZONTAL_ALIGNMENT_CENTER, 80.0, false)
	# What is in the pockets: each thing's picture in the pocket's open part, how many on its leather lip.
	var icon_y := float(bk.get("icon_centre_y_in_pocket", 12))
	for n in _slots(i):
		var sr := slot_rect(i, n)
		if n >= bag.cap():
			Plain.box(root, sr, 8, Color(0.3, 0.05, 0.05, 0.45), Color(1, 0.4, 0.4, 0.35))      # past the last slot
		var got := in_slot(i, n)
		if got.is_empty():
			continue
		var id := str(got[0])
		var lifted: bool = not v.held.is_empty() and str(v.held["from"]) == "bag" and v.held["id"] == id and n == _first_slot_of(i, id)
		var box := Rect2(floorf(sr.get_center().x) - 12.0, sr.position.y + icon_y - 12.0, 24.0, 24.0)
		_draw_plain_thing(id, int(got[1]), box, Color(1, 1, 1, 0.3) if lifted else Color.WHITE, sr)
		var on: int = tools.hotbar_slot(i, id) if _for_hotbar(id) else -1
		if on >= 0:
			Plain.text(root, sr.position + Vector2(2.0, 0.5), str(on + 1), "small", AMBER)      # which slot of the bar it is in


## The open chest beside the open bag (version 166, the menus thread's kit build-kit-chest; a stand-in until there is
## proper art): bag, chest, its brass plate, the paper tag, then the things and the words. No pouch, belt or tabs.
func _draw_chest_look(i: int) -> void:
	var v: View = views[i]
	var pad: bool = players[i].input.on_pad()
	var bk := _sat_chest(i)
	var book := Art.json(CHEST_BOOK)
	root.draw_texture_rect(_sat_vignette(), Rect2(Vector2.ZERO, SCREEN), false, Color(1, 1, 1, _dark()))
	_draw_kit(SAT, _sat_bag(i))
	_draw_kit(CHEST_SAT, bk)
	var brass := take_all_rect(i)
	var plate_is := {"file": book.get("take_all_piece", {}).get("file", ""), "x": brass.position.x, "y": brass.position.y}
	_draw_kit(CHEST_SAT, plate_is)
	_draw_kit(SAT, sat_book().get("tag", {}))
	_draw_sat_bag(i)
	# Whose chest it is, over its lid, and what to do with it.
	var share: Array = loot.left_in(v.chest, i)
	var mid: Array = bk.get("title_centre", [474, 80])
	var room := float(bk.get("note_width", 150))
	var x := float(mid[0]) - room * 0.5
	var name := "YOUR CHEST" if in_store(i) else "CHEST"
	Plain.text(root, Vector2(x, float(bk.get("second_line_top", 84)) - 10.0), name, "caps" if Plain.width(name, "caps") <= room else "small", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, room)
	var says := "put in, take out" if in_store(i) else ("take what you want" if not share.is_empty() else "empty")
	Plain.text(root, Vector2(x, float(bk.get("second_line_top", 84))), says, "small", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, room)
	for n in mini(share.size(), _grid(i).x * _grid(i).y):
		_draw_plain_thing(str(share[n][0]), int(share[n][1]), chest_rect(i, n))
	_sat_cursor(chest_rect(i, v.cslot) if v.side == 1 else slot_rect(i, v.slot))
	_draw_take_all(brass, pad)
	_draw_tag(i)
	# News of the last press, under the brass plate.
	if t < v.note_until and v.note != "":
		var at: Array = bk.get("note_centre_top", [474, 254])
		var said := chest_news(v.note, room)
		for n in said[1].size():
			Plain.text(root, Vector2(x, float(at[1]) + 12.0 * float(n)), str(said[1][n]), str(said[0]), Plain.SEL, HORIZONTAL_ALIGNMENT_CENTER, room)
	var under := _draw_sat_prompts(i)
	for n in 2:
		Plain.text(root, under + Vector2(0.0, 5.0 + 9.0 * float(n)), ["left / right:", "bag or chest"][n], "small", Plain.DIM)


## A line of news under the chest's plate, two lines at most ("small" letters when it is longer): [letters, lines].
static func chest_news(note: String, room: float) -> Array:
	var said := Plain.lines(note, "text", room)
	return ["text", said] if said.size() <= 2 else ["small", Plain.lines(note, "small", room).slice(0, 2)]


## The words on the brass plate: the button (or the key) and "take all", lit under the mouse.
func _draw_take_all(brass: Rect2, pad: bool) -> void:
	if brass.has_point(root.get_local_mouse_position()):
		Plain.box(root, brass.grow(-1.0), 4, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0))
	var x := brass.position.x + 6.0
	if pad:
		x += Plain.prompt_mid(root, "pad_y", Vector2(x + 7.0, brass.get_center().y)) + 5.0
	else:
		x += Plain.text(root, Vector2(x + 1.0, brass.position.y + 3.0), "Q", "bold", SAT_COUNT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false) + 5.0
	Plain.text(root, Vector2(x, brass.position.y + 3.0), "take all", "text", SAT_COUNT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)


## The buttons, in a column at the right, clear of the biggest pouch, each to be clicked as well. Where the next would go.
func _draw_sat_prompts(i: int) -> Vector2:
	var col: Array = sat_book().get("prompts_column", [556, 235, 17])
	var rows := sat_prompts(i)
	var top := sat_prompts_top(rows.size())
	for n in rows.size():
		foot += Plain.foot(root, Vector2(float(col[0]), top + float(col[2]) * float(n)), rows[n])
	return Vector2(float(col[0]), top + float(col[2]) * float(rows.size()))


## Where a column of so many buttons starts: the kit's place, or higher when there are so many that the last would
## run down onto the belt's leather.
static func sat_prompts_top(n: int) -> float:
	var col: Array = sat_book().get("prompts_column", [556, 235, 17])
	return minf(float(col[1]), SAT_BELT_TOP - SAT_PROMPT_H - float(col[2]) * float(maxi(n, 1) - 1))


## The buttons for player i in the satchel look, one to a row: each row is a list for `Plain.prompts`. They are the
## buttons `hints_of` gives, with shorter words (the column is narrow); the button that turns to the Character page is
## left to the tabs, which show it.
func sat_prompts(i: int) -> Array:
	var pad: bool = players[i].input.on_pad()
	var u := under_cursor(i)
	var hints := hints_of(i)
	var first := str(hints[0])
	if drop_hint(i) != "" and first != "":
		first += "     " + drop_hint(i)
	var rows: Array = []
	for line in [first, str(hints[1])]:
		for part in str(line).split("     ", false):
			var bits := str(part).split(": ", true, 1)
			if bits.size() < 2:
				rows.append(_prompt_items(str(part), pad))
				continue
			var words := str(bits[1])
			if words == "character" or (words == "take everything" and chest_look(i)):      # (its tab, its plate, say so)
				continue
			var short = SAT_WORDS.get(words, words)
			if short is Array:
				var already := bool(u.get("worn", false))
				if words != "wear or take off":
					already = str(u.get("id", "")) != "" and tools.hotbar_slot(i, str(u["id"])) >= 0
				short = short[1] if already else short[0]
			rows.append(_prompt_items("%s: %s" % [bits[0], short], pad))
	return rows


## The paper tag, the satchel look's item card: what the cursor is on in a dark round ringed in its rarity's colour,
## its name, what kind of thing it is, its numbers and what it does, in dark ink with no shadows; at its foot, for a
## moment, a note on what was just done (with a chest open that stands under the chest, and the foot says whether the
## thing is in it).
func _draw_tag(i: int) -> void:
	var v: View = views[i]
	var c := card_of(i)
	var room := SAT_RIGHT - SAT_LEFT
	var floor_y := SAT_NOTE_FOOT
	if v.chest >= 0 and v.side == 1 and str(c["name"]) != "":
		var at: Array = Art.json(CHEST_BOOK).get("in_the_chest_line_centre", [95, 284])
		floor_y = float(at[1]) - 4.0
		Plain.text(root, Vector2(SAT_LEFT, floor_y), "In the chest", "small", SAT_INK2, HORIZONTAL_ALIGNMENT_CENTER, room, false)
		if str(c["kind"]) == "in the chest":
			c["kind"] = ""
	elif v.chest < 0 and t < v.note_until and v.note != "":
		var noted := Plain.lines(v.note, "text", room)
		floor_y = SAT_NOTE_FOOT - 12.0 * float(noted.size()) - 4.0
		root.draw_rect(Rect2(SAT_LEFT, floor_y, room, 1.0), Color(SAT_INK2, 0.55))
		for n in noted.size():
			Plain.text(root, Vector2(SAT_LEFT, floor_y + 4.0 + 12.0 * float(n)), str(noted[n]), "text", SAT_INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
	if str(c["name"]) == "":
		var told := Plain.lines(str(c["after"]), "text", room)
		for n in told.size():
			Plain.text(root, Vector2(SAT_LEFT, 92.0 + 12.0 * float(n)), str(told[n]), "text", SAT_INK2, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		return
	var id := str(c["id"])
	var rare := str(c["rare"])
	var ink: Color = SAT_PAPER.get(rare, SAT_INK)
	root.draw_circle(SAT_ROUND, SAT_ROUND_R, Color(SAT_INK, 235.0 / 255.0))
	root.draw_arc(SAT_ROUND, SAT_ROUND_R - 2.5, 0.0, TAU, 48, Color(Rarity.ink_of(rare) if rare != "" else Plain.CREAM, 0.85), 1.0)
	if id != "":
		_draw_tag_picture(id, SAT_ROUND)
	var y := SAT_NAME_Y
	for line in tag_name_lines(str(c["name"]), room):
		Plain.text(root, Vector2(SAT_LEFT, y), str(line), "bold", ink, HORIZONTAL_ALIGNMENT_CENTER, room, false)
		y += 13.0
	y += 2.0
	if str(c["kind"]) != "":
		Plain.text(root, Vector2(SAT_LEFT - 6.0, y), str(c["kind"]), "small", SAT_INK2, HORIZONTAL_ALIGNMENT_CENTER, room + 12.0, false)
		y += 14.0
	var rows: Array = c["rows"]
	for row in rows:
		Plain.text(root, Vector2(SAT_LEFT, y), str(row[0]), "text", SAT_INK2, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		Plain.text(root, Vector2(SAT_LEFT, y), str(row[1]), "text", SAT_INK, HORIZONTAL_ALIGNMENT_RIGHT, room, false)
		y += 12.0
	if not rows.is_empty():
		y += 4.0
	var said := Plain.lines(str(c["after"]), "text", room)
	for n in mini(said.size(), floori((floor_y - 2.0 - y) / 12.0)):
		Plain.text(root, Vector2(SAT_LEFT, y + 12.0 * float(n)), str(said[n]), "text", ink if bool(c["fx"]) else SAT_INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)


## A name's two lines at most on the tag. How many there are ("Healing potion x 3") never ends up cut in two: "x 3"
## stays on the name's last line when it fits, and has a line of its own when it does not.
static func tag_name_lines(name: String, room: float) -> Array:
	var cut := name.rfind(" x ")
	if cut > 0 and name.substr(cut + 3).is_valid_int() and Plain.width(name, "bold") > room:
		var lines: Array = Plain.lines(name.substr(0, cut), "bold", room).slice(0, 1)
		lines.append(name.substr(cut + 1))
		return lines
	return Plain.lines(name, "bold", room).slice(0, 2)


## A thing's picture in the tag's round, twice the size it has in a pocket, its rarity's glow under it (the glow at
## its own size, as the kit draws it).
func _draw_tag_picture(id: String, at: Vector2) -> void:
	if Rarity.is_part(id):
		var tex := SwordArt.icon(Rarity.part_of(id))
		if tex != null:
			var g := SwordArt.slot_glow(Rarity.of(id))
			if g != null:
				root.draw_texture(g, (at - g.get_size() * 0.5).round())
			root.draw_texture_rect(tex, Rect2((at - tex.get_size()).round(), tex.get_size() * 2.0), false)
			return
	var icon := Art.texture("accessories/%s_icon.png" % id) if Accessories.has(id) else ItemArt.icon(id)
	if icon != null:
		var k := 2.0 if icon.get_size().x <= 20.0 else 1.5
		root.draw_texture_rect(icon, Rect2((at - icon.get_size() * k * 0.5).round(), icon.get_size() * k), false)
		return
	var one := ItemArt.size("item_" + id)
	if one != Vector2.ZERO:
		ItemArt.draw(root, "item_" + id, (at - one).floor(), 2.0)


## What the item card says of what player i's cursor is on: {id, name ("" for nothing: `after` is all there is to
## say), rare, kind (what sort of thing, or how it stands), rows ([[label, value]]: its numbers), after (what it
## does), fx (that last line is a found part's own effect: told in its rarity's colour)}. The no-plates card and the
## satchel's tag both draw this.
func card_of(i: int) -> Dictionary:
	var u := under_cursor(i)
	var told := foot_of(i)
	var id := str(u.get("id", ""))
	var out := {"id": id, "name": str(told["name"]), "rare": Rarity.of(id) if id != "" else "", "kind": str(told["state"]),
		"rows": [], "after": str(told["text"]).replace("\n", " "), "fx": false}
	if str(out["name"]) == "":
		return out
	var rows: Array = []
	if id != "" and Rarity.is_part(id):
		var pid := Rarity.part_of(id)
		out["kind"] = ("%s %s" % [str(Rarity.WORDS.get(str(out["rare"]), "")), SwingBuild.kind_words(pid).to_lower()]).strip_edges()
		var e := SwingBuild.part_entry(pid)
		if e.has("slots"):
			if SwingBuild.BLADES.has(pid) or SwingBuild.LIMBS.has(pid) or SwingBuild.HEADS.has(pid) or SwingBuild.STAFF_HEADS.has(pid):
				rows.append(["Power", "%.1f" % SwingBuild.power_of(e)])
			rows.append(["Seats", str(int(e.get("slots", 1)))])
		var mods := SwingBuild.mod_words(SwingBuild.found_mods(e)) if e.has("base") else ""
		var fx := SwingBuild.effect_words(str(e.get("effect", "")))
		var after := (mods + ". " if mods != "" else "") + fx
		if after.strip_edges() == "":
			after = str(e.get("says", ""))
		out["after"] = after
		out["fx"] = fx != ""
	elif id != "" and Armour.has(id):
		rows.append(["Defence", str(Armour.defence_of(id))])
		if not ArmourGifts.row_of(id).is_empty():
			rows.append(ArmourGifts.row_of(id))
	out["rows"] = rows
	return out


## The item card: what the cursor is on, big, its name in its rarity's colour, what kind of thing it is, its numbers,
## and what it does.
func _draw_card(i: int, c: Rect2) -> void:
	if c.size.x < 40.0:
		return
	Plain.box(root, c, 8, Color(0, 0, 0, 110.0 / 255.0), Color(1, 1, 1, 30.0 / 255.0))
	var told := card_of(i)
	var mid := c.position.x + c.size.x * 0.5
	var room := c.size.x - 18.0
	var id := str(told["id"])
	if str(told["name"]) == "":
		var said := Plain.lines(str(told["after"]), "text", room)
		for n in said.size():
			Plain.text(root, Vector2(c.position.x + 9.0, c.position.y + 10.0 + 12.0 * float(n)), str(said[n]), "text", Plain.DIM)
		return
	# Its picture, three times its size (a part's rarity glow under it).
	if id != "":
		_draw_big(id, Vector2(mid, c.position.y + 36.0))
	var rare := str(told["rare"])
	var ink: Color = Rarity.ink_of(rare) if rare != "" else Plain.CREAM
	var y := c.position.y + 70.0
	for line in Plain.lines(str(told["name"]), "bold", room).slice(0, 2):
		Plain.text(root, Vector2(c.position.x, y), str(line), "bold", ink, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		y += 14.0
	if str(told["kind"]) != "":
		Plain.text(root, Vector2(c.position.x, y), str(told["kind"]), "small", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		y += 13.0
	for row in told["rows"]:
		Plain.text(root, Vector2(c.position.x + 9.0, y), str(row[0]), "text", Plain.DIM)
		Plain.text(root, Vector2(c.position.x + 9.0, y), str(row[1]), "text", Plain.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, room)
		y += 12.0
	y += 3.0
	var said := Plain.lines(str(told["after"]), "text", room)
	var most := floori((c.end.y - 4.0 - y) / 12.0)
	for n in mini(said.size(), most):
		Plain.text(root, Vector2(c.position.x + 9.0, y + 12.0 * float(n)), str(said[n]), "text", ink if bool(told["fx"]) else Plain.CREAM)


## A thing's picture three times its size (a part twice its icon's, which is drawn at half size), centred on `at`.
func _draw_big(id: String, at: Vector2) -> void:
	if Rarity.is_part(id):
		var pid := Rarity.part_of(id)
		var tex := SwordArt.icon(pid)
		if tex != null:
			var g := SwordArt.slot_glow(Rarity.of(id))
			if g != null:
				root.draw_texture_rect(g, Rect2((at - g.get_size() * 1.5).round(), g.get_size() * 3.0), false)
			root.draw_texture_rect(tex, Rect2((at - tex.get_size() * 1.5).round(), tex.get_size() * 3.0), false)
			return
	var icon := Art.texture("accessories/%s_icon.png" % id) if Accessories.has(id) else ItemArt.icon(id)
	if icon != null:
		root.draw_texture_rect(icon, Rect2((at - icon.get_size()).round(), icon.get_size() * 2.0), false)
		return
	var one := ItemArt.size("item_" + id)
	if one != Vector2.ZERO:
		ItemArt.draw(root, "item_" + id, (at - one * 1.5).floor(), 3.0)


## A line of the buttons' words ("A: pick up     X: turn") as the row's buttons and words.
func _prompt_items(line: String, pad: bool) -> Array:
	var keys := {"A": "pad_a", "B": "pad_b", "X": "pad_x", "Y": "pad_y", "LB": "pad_lb", "RB": "pad_rb", "Select": "pad_select",
		"E": "e", "Q": "q", "R": "r", "C": "c", "F": "f", "Tab": "tab", "Esc": "esc", "G": "", "Start": "pad_start"}
	var out: Array = []
	for part in line.split("     ", false):
		var bits := str(part).split(": ", true, 1)
		if bits.size() < 2:
			out.append(["", str(part).strip_edges()])
			continue
		var names := str(bits[0]).split(", ")
		for k in names.size():
			var key := str(names[k]).strip_edges()
			var pic := str(keys.get(key, ""))
			var words := str(bits[1]) if k == names.size() - 1 else ""
			if pic == "" and key.length() == 1:
				out.append(["key:" + key, words])        # (version 141: a key with no stone of its own, as G)
			elif pic == "" or Plain.prompt_piece(pic).is_empty():
				out.append(["", "%s: %s" % [key, bits[1]] if k == names.size() - 1 else key + ","])
			else:
				out.append([pic, words])
	return out


func _draw_plain_character(i: int) -> void:
	var v: View = views[i]
	var r := plate(i)
	# (Whose page it is, in the corner over the numbers: 23 December.)
	Plain.text(root, Vector2(r.position.x, tabs_at(i).y), str(players[i].called), "bold", Plain.HEAD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 15.0)
	var bare := _hands_empty(i)
	# The weapon, whole, upright in its well (faint when it is taken off).
	var well := eq_rect(i, 0)
	Plain.box(root, well, 10, Color(0, 0, 0, 70.0 / 255.0), Color(1, 1, 1, 30.0 / 255.0))
	_draw_weapon(i, well, Color(1, 1, 1, 0.3) if bare else Color.WHITE)
	# What it is, and what is fitted to it.
	var fx := r.position.x + 98.0
	Plain.text(root, Vector2(fx, r.position.y + 36.0), "TAKEN OFF" if bare else "IN HAND", "caps", Plain.DIM if bare else Plain.HEAD)
	var named := name_rows(i)
	var b = game.builds[i] if game != null and i < game.builds.size() else null
	var name_ink := Plain.CREAM
	if b != null and not bare:
		var rare := SwingBuild.rarity(str(b.blade))
		if rare in ["rare", "epic", "legendary"]:
			name_ink = Rarity.ink_of(rare)
	for k in named.size():
		Plain.text(root, Vector2(fx, r.position.y + 47.0 + 13.0 * float(k)), str(named[k]), "bold", Plain.DIM if bare else name_ink)
	var sy := r.position.y + 66.0 + 13.0 * float(named.size() - 1)
	var rows := fitted_rows(i)
	if rows.filter(func(row): return str(row["kind"]) != "ruby").is_empty():
		Plain.text(root, Vector2(fx, sy), "No runes fitted.", "text", Plain.DIM)
		sy += 12.0 if not rows.is_empty() else 0.0
	for row in rows:
		var kind := str(row["kind"])
		var rune_col: Color = SwingBuild.name_ink(kind)
		var thread_col: Color = SwingBuild.rest_ink(kind)
		if bare:
			rune_col = rune_col.darkened(0.45)
			thread_col = thread_col.darkened(0.45)
		var mark := str(row["mark"])
		if mark == "active":
			root.draw_rect(Rect2(fx + 1.0, sy + 3.0, 4.0, 4.0), rune_col)
		elif mark == "passive":
			root.draw_circle(Vector2(fx + 3.0, sy + 5.0), 2.0, rune_col)
		elif mark != "":
			var tex := Art.texture("swing/ui/mark_%s.png" % mark)
			if tex != null:
				root.draw_texture(tex, Vector2(fx, sy + 8.0 - float(tex.get_height())), Color(1, 1, 1, 0.45) if bare else Color.WHITE)
		var name := str(row["name"])
		var text := str(row["text"])
		if name != "" and text.begins_with(name):
			var nw := Plain.text(root, Vector2(fx + 9.0, sy), name, "text", rune_col)
			Plain.text(root, Vector2(fx + 9.0 + nw, sy), text.substr(name.length()), "text", thread_col)
		else:
			Plain.text(root, Vector2(fx + 9.0, sy), text, "text", thread_col)
		sy += 12.0
	# What is worn: the head, body, legs and boots in a row.
	var wy := worn_top(i)
	Plain.text(root, Vector2(fx, wy), "WORN", "caps", Plain.HEAD)
	for n in range(1, EQ_SPOTS):
		var box := eq_rect(i, n)
		Plain.slot(root, box)
		var slot := eq_slot(n)
		var id: String = gear.worn_in(i, slot) if n != BOOTS_SPOT else gear.boots_of(i)
		var tex := ItemArt.icon(id) if id != "" else Art.texture("items/slot_%s.png" % slot)
		if tex != null:
			root.draw_texture(tex, (box.get_center() - tex.get_size() * 0.5).floor(), Color.WHITE if id != "" else Color(1, 1, 1, 0.35))
		Plain.text(root, Vector2(box.position.x - 6.0, box.end.y + 2.0), worn_label(n).capitalize(), "small", Plain.TEAL_WORD if id != "" else Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, N_WORN + 12.0)
	# What the cursor is on, under the worn row.
	var told := foot_of(i)
	var ty := told_top(i)
	if ty + 12.0 > r.end.y - 22.0:
		pass                       # (no room above the buttons with many fitted lines: the page says it all)
	elif t < v.note_until and v.note != "":
		Plain.text(root, Vector2(fx, ty), v.note, "text", AMBER)
	elif told_named(i):
		var nw := Plain.text(root, Vector2(fx, ty), str(told["name"]), "text", Plain.HEAD)
		Plain.text(root, Vector2(fx + nw + 6.0, ty + 1.0), str(told["state"]), "small", Plain.DIM)
	var said := Plain.lines(str(told["text"]), "small", 175.0)
	for n in mini(said.size(), maxi(floori((r.end.y - 34.0 - (ty + 13.0)) / 10.0), 0)):
		Plain.text(root, Vector2(fx, ty + 13.0 + 10.0 * float(n)), str(said[n]), "small", Plain.DIM)
	# The numbers, in three groups.
	var nx := r.position.x + 290.0
	var nw2 := r.end.x - 15.0 - nx
	var groups := stat_groups(i)
	var ny := numbers_top(r, groups)
	for group in groups:
		Plain.heading(root, Vector2(nx + 6.0, ny), str(group[0]))
		ny += 12.0
		for line in group[1]:
			Plain.text(root, Vector2(nx, ny), str(line[0]), "text", Plain.DIM)
			Plain.text(root, Vector2(nx, ny), str(line[1]), "text", Plain.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, nw2)
			ny += 12.0
		ny += 5.0
	Plain.cursor(root, eq_rect(i, v.eq))
	foot = Plain.foot(root, Vector2(r.position.x + 14.0, r.end.y - 20.0), _prompt_items(str(hints_of(i)[1]), players[i].input.on_pad()))


## Where the numbers begin: level with the weapon's name, or a line higher for every line past NUM_ROWS, so that the
## last one never reaches the bar and the forge spirit under it (version 146: the Forge Sparks' line pushed "Coins" onto it).
static func numbers_top(r: Rect2, groups: Array) -> float:
	var rows := 0
	for group in groups:
		rows += (group[1] as Array).size()
	return r.position.y + 36.0 - 12.0 * float(maxi(rows - NUM_ROWS, 0))


## The open chest's inventory, at the right of player i's screen: its name, how full it is, and what is in it for
## them. (Its slots are the inventory's slot art: it is a small inventory.)
func _draw_chest(i: int, sx: float, y: float) -> void:
	var silk := Art.font("Silkscreen-Regular")
	var v: View = views[i]
	var share: Array = loot.left_in(v.chest, i)
	var cap := _grid(i).x * _grid(i).y
	_words(silk, Vector2(sx, y + 17.0), "CHEST", 8, AMBER)
	if in_store(i):
		_words(silk, Vector2(sx, y + 30.0), "PUT IN, TAKE OUT", 8, PALE)
	else:
		_words(silk, Vector2(sx, y + 30.0), "TAKE WHAT YOU WANT" if not share.is_empty() else "EMPTY", 8, PALE if not share.is_empty() else DIM)
	_words(silk, Vector2(sx, y + 17.0), "%d / %d" % [share.size(), cap], 8, DIM, SLOT * 5.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for n in cap:
		var at := chest_rect(i, n).position
		if ItemArt.draw(root, "slot", at) == Vector2.ZERO:
			Art.draw_nine(root, "swing/ui/well.png", Rect2(at, Vector2(SLOT, SLOT)), 3)
		if n >= share.size():
			continue
		_draw_thing(str(share[n][0]), int(share[n][1]), at)


## One stack in a slot, its top left at `at`: its picture, and how many under it (not for an accessory, alone in its
## slot).
func _draw_thing(id: String, n: int, at: Vector2) -> void:
	var silk := Art.font("Silkscreen-Regular")
	if Bag.is_boss(id):
		ItemArt.draw_boss_edge(root, Rect2(at, Vector2(SLOT, SLOT)))      # (version 97: a boss thing's double gold edge)
	else:
		Rarity.draw_edge(root, Rect2(at, Vector2(SLOT, SLOT)), id)        # (version 120: its rarity's colour)
	if Accessories.has(id):
		var icon := Art.texture("accessories/%s_icon.png" % id)
		if icon != null:
			root.draw_texture(icon, at)
		return
	if Rarity.is_part(id):
		Rarity.draw_in(root, id, Rect2(at + Vector2(2, 2), Vector2(SLOT - 4.0, SLOT - 4.0)))      # (a found part in a chest)
		return
	var icon := ItemArt.icon(id)
	if icon != null:
		root.draw_texture(icon, at)      # its own 24 by 24 icon (version 70: the healing potion)
	else:
		ItemArt.draw(root, "item_" + id, at + Vector2(4, 4))
	if Bag.stack_of(id) > 1 or n > 1:      # (a piece of armour lies alone in its slot, like an accessory)
		_words(silk, Vector2(at.x, at.y + SLOT - 2.0), str(n), 8, INK, SLOT - 2.0, HORIZONTAL_ALIGNMENT_RIGHT)


## The satchel: its name and size, its cells, and what is worn in them; what is in hand, and the cursor.
func _draw_satchel(i: int, sx: float, y: float) -> void:
	var silk := Art.font("Silkscreen-Regular")
	var v: View = views[i]
	var size: Vector2i = gear.size_of(i)
	var sat: int = gear.satchel_now(i)
	# (Its name is over it again since version 92; a bigger one's name is under that.)
	_words(silk, Vector2(sx, y + 17.0), "SATCHEL", 8, AMBER)
	_words(silk, Vector2(sx, y + 30.0), "WORN: IN USE" if sat == 0 else str(Gear.SATCHELS[sat]["name"]).to_upper(), 8, PALE)
	_words(silk, Vector2(sx, y + 30.0), "%d X %d" % [size.x, size.y], 8, DIM, SLOT * 5.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var worn: Array = gear.kits[i].worn
	var held_k := int(v.held["from"]) if not v.held.is_empty() and str(v.held["from"]) != "bag" else -1
	var full_cells: Dictionary = gear.taken(i, held_k)
	for cy in size.y:
		for cx in size.x:
			var c := Vector2i(cx, cy)
			_draw_cell("cell_filled" if full_cells.has(c) else "cell", cell_rect(i, c).position)
	for k in worn.size():
		var piece: Dictionary = worn[k]
		_draw_piece(str(piece["id"]), int(piece["rot"]), cell_rect(i, Vector2i(int(piece["x"]), int(piece["y"]))).position, Color(1, 1, 1, 0.3) if k == held_k else Color.WHITE)

	# What is in hand, and the cursor.
	if _holds_use(v) or v.side == 2:
		# (A thing for the bar, or the cursor on the bar: the screen draws those over the bar. In the inventory, on
		# its way: it hovers over the slot.)
		if v.side == 0:
			var at := slot_rect(i, v.slot).position
			if _holds_use(v):
				ItemArt.draw_small(root, str(v.held["id"]), Rect2(at + Vector2(0, -3.0 if fmod(t, 0.8) < 0.4 else -2.0), Vector2(SLOT, SLOT)))
			_draw_cursor(i, at)
	elif not v.held.is_empty():
		var id := str(v.held["id"])
		var rot := int(v.held["rot"])
		if v.side == 1:
			var fits: bool = gear.fits(i, id, v.cell.x, v.cell.y, rot, held_k)
			for c in Accessories.cells(id, rot):
				_draw_cell("cell_blocked" if full_cells.has(v.cell + c) else "cell_ok", cell_rect(i, v.cell + c).position)
			_draw_piece(id, rot, cell_rect(i, v.cell).position + Vector2(0, -2.0 if fmod(t, 0.8) < 0.4 else -1.0), Color(1, 1, 1, 0.95 if fits else 0.6))
			for c in Accessories.cells(id, rot):
				_draw_cursor(i, cell_rect(i, v.cell + c).position)
		else:
			var at := slot_rect(i, v.slot).position
			var icon := Art.texture("accessories/%s_icon.png" % id)
			if icon != null:
				root.draw_texture(icon, at + Vector2(0, -2.0 if fmod(t, 0.8) < 0.4 else -1.0))
			_draw_cursor(i, at)
	elif v.side == 0:
		_draw_cursor(i, slot_rect(i, v.slot).position)
	else:
		_draw_cursor(i, cell_rect(i, v.cell).position)


## The two pages' tabs over the panel (the forge's tab pictures: the chosen one stands proud), and beside them the
## button that turns the page.
func _draw_tabs(i: int) -> void:
	var silk := Art.font("Silkscreen-Regular")
	var v: View = views[i]
	var r := plate(i)
	var end := r.position.x
	for n in PAGES.size():
		var tr := tab_rect(i, n)
		var on := n == v.page
		if not Art.draw_nine(root, "swing/ui/tab_selected.png" if on else "swing/ui/tab.png", tr, 4):
			root.draw_rect(tr, PLATE)
			root.draw_rect(tr, AMBER if on else FAINT, false, 1.0)
		root.draw_string(silk, Vector2(tr.position.x + 6.0, r.position.y + (0.0 if on else 2.0)), PAGES[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, INK if on else DIM)
		end = tr.end.x
	var x := end + 2.0 + 5.0
	if players[i].input.on_pad():
		var w: float = Hud.draw_prompt(root, "pad_lb", Vector2(x + 11.0, r.position.y + 3.0))
		Hud.draw_prompt(root, "pad_rb", Vector2(x + w + 2.0 + 11.0, r.position.y + 3.0))
	else:
		Hud.draw_prompt(root, "c", Vector2(x + 7.0, r.position.y + 4.0))


## The Character page (version 92): the whole weapon as the forge draws it, its name and what is fitted to it, what is
## worn, and the numbers in three groups.
func _draw_character(i: int) -> void:
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	var v: View = views[i]
	var r := plate(i)
	var x := r.position.x + PAD
	var y := r.position.y + 12.0
	var bare := _hands_empty(i)

	# The weapon, whole, upright in its well (faint when it is taken off).
	root.draw_string(silk, Vector2(x, y + 9.0), "WEAPON", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
	var well := eq_rect(i, 0)
	if not Art.draw_nine(root, "swing/ui/well.png", well, 3):
		root.draw_rect(well, Color("#0f0b18"))
	_draw_weapon(i, well, Color(1, 1, 1, 0.3) if bare else Color.WHITE)

	# What it is, and what is fitted to it: a rune's name in its rune's colour, a thread's word in the threads' bronze.
	var bx := r.position.x + FIT_X
	root.draw_string(silk, Vector2(bx, y + 9.0), "TAKEN OFF" if bare else "IN HAND", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT if bare else TEAL)
	var named := name_rows(i)
	for k in named.size():
		root.draw_string(pix, Vector2(bx, y + 19.0 + 10.0 * float(k)), str(named[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM if bare else INK)
	var rows := fitted_rows(i)
	var step := fit_step(i)
	var sy := y + 33.0 + 10.0 * float(named.size() - 1)
	if rows.filter(func(row): return str(row["kind"]) != "ruby").is_empty():
		root.draw_string(pix, Vector2(bx, sy), "No runes fitted.", HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, FAINT)
		sy += step if not rows.is_empty() else 0.0
	for row in rows:
		var kind := str(row["kind"])
		if str(row["mark"]) != "":
			var mark := Art.texture("swing/ui/mark_%s.png" % row["mark"])
			if mark != null:
				# (Its foot on the words' foot: the ruby's, 8 tall, a pixel lower than a rune's. Version 96.)
				root.draw_texture(mark, Vector2(bx + 1.0, sy - float(mark.get_height())), Color(1, 1, 1, 0.45) if bare else Color.WHITE)
		var name := str(row["name"])
		var text := str(row["text"])
		var rune_col: Color = SwingBuild.name_ink(kind)
		var thread_col: Color = SwingBuild.rest_ink(kind)
		if bare:
			rune_col = rune_col.darkened(0.45)
			thread_col = thread_col.darkened(0.45)
		if name != "" and text.begins_with(name):
			root.draw_string(pix, Vector2(bx + 11.0, sy), name, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, rune_col)
			var nw := pix.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x
			root.draw_string(pix, Vector2(bx + 11.0 + nw, sy), text.substr(name.length()), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, thread_col)
		else:
			root.draw_string(pix, Vector2(bx + 11.0, sy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, thread_col)
		sy += step

	# What is worn (version 95): the head and the body, then the legs and the boots, each a well with its piece's icon
	# (or the place's faint outline) and the place's name under it. The piece's own name is in the foot.
	var wy := worn_top(i)
	_group_head("WORN", Vector2(bx, wy), bx + 100.0)
	for n in range(1, EQ_SPOTS):
		var box := eq_rect(i, n)
		if not Art.draw_nine(root, "swing/ui/well.png", box, 3):
			root.draw_rect(box, Color("#0f0b18"))
		var slot := eq_slot(n)
		var id: String = gear.worn_in(i, slot) if n != BOOTS_SPOT else gear.boots_of(i)
		var tex := ItemArt.icon(id) if id != "" else Art.texture("items/slot_%s.png" % slot)
		if tex != null:
			root.draw_texture(tex, box.position + Vector2(1, 1))
		root.draw_string(silk, Vector2(box.position.x - 10.0, box.end.y + 8.0), worn_label(n), HORIZONTAL_ALIGNMENT_CENTER, WORN_BOX + 20.0, 8, TEAL if id != "" else FAINT)

	# The numbers, in three groups.
	var nx := r.position.x + NUM_X
	var ny := y
	for group in stat_groups(i):
		_group_head(str(group[0]), Vector2(nx, ny), nx + NUM_W)
		ny += 11.0
		for line in group[1]:
			root.draw_string(pix, Vector2(nx, ny + 10.0), str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)
			root.draw_string(pix, Vector2(nx, ny + 10.0), str(line[1]), HORIZONTAL_ALIGNMENT_RIGHT, NUM_W, Art.TEXT_SIZE, INK)
			ny += 12.0
		ny += 3.0

	_draw_brackets(i, eq_rect(i, v.eq))
	_draw_char_foot(i)


## A small heading with a thin rule after it, out to `end` (the Character page's WORN, BODY, WEAPON, JOURNEY).
func _group_head(title: String, at: Vector2, end: float) -> void:
	var silk := Art.font("Silkscreen-Regular")
	root.draw_string(silk, Vector2(at.x, at.y + 9.0), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
	var w := ceilf(silk.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	root.draw_rect(Rect2(at.x + w + 4.0, at.y + 6.0, end - (at.x + w + 4.0) + 1.0, 1.0), LINE)


## What of its forge frame player i's weapon fills: a sword's, hammer's or staff's own pixels (SwordArt.drawn_rect), a
## bow's whole frame.
func weapon_rect(i: int) -> Rect2:
	var b = game.builds[i] if game != null and i < game.builds.size() else null
	if b == null:
		return Rect2()
	if b.weapon() == "bow":
		return Rect2(Vector2.ZERO, BowArt.forge_size(b.blade, b.grip))
	return SwordArt.drawn_rect(b.blade, b.grip, b.pommel, "forge")


## How big player i's weapon is as the forge draws it.
func weapon_size(i: int) -> Vector2:
	return weapon_rect(i).size


## How big it is drawn in the well: its own size when that fits, else smaller by a whole number of screen pixels for
## each of its own, as the forge does (so the pixels stay square). On a window so small that one of its pixels is one
## of the screen's there is no such size, and it is drawn as big as fits.
func weapon_zoom(i: int) -> float:
	# ONE SIZE FOR EVERY WEAPON in the no-plates look (22 December 2026, Darren's "check all weapons dont do this", as at the
	# forge): the well holds nearly every build at the forge's own size, and the longest few stand up to 11 dots out of it
	# at each end (between the tabs and the foot) rather than shrink to half for one longer pommel.
	if plain():
		return 1.0
	var size := weapon_size(i)
	if size == Vector2.ZERO:
		return 1.0
	var well := WELL
	var fit := minf((well.y - 8.0) / size.y, (well.x - 6.0) / size.x)
	if fit >= 1.0:
		return 1.0
	var screen := maxf(roundf(float(get_window().size.y) / SCREEN.y), 1.0) if is_inside_tree() else 1.0
	var whole := floorf(fit * screen)
	return whole / screen if whole >= 1.0 else fit


## The whole weapon, with nothing fitted on it (the spirit holds the runes), in the middle of the well.
func _draw_weapon(i: int, well: Rect2, tint: Color) -> void:
	var b = game.builds[i] if game != null and i < game.builds.size() else null
	if b == null:
		return
	var fills := weapon_rect(i)
	var zoom := weapon_zoom(i)
	var at := (well.position + (well.size - fills.size * zoom) * 0.5 - fills.position * zoom).floor()
	root.draw_set_transform(at, 0.0, Vector2(zoom, zoom))
	if b.weapon() == "bow":
		BowArt.draw_forge(root, b.blade, b.grip, b.pommel, b.arrows, [], {}, Vector2.ZERO, tint)
	else:
		SwordArt.draw(root, b.blade, b.grip, [], "forge", {}, Vector2.ZERO, tint, b.pommel, false, b.arrows if b.weapon() == "staff" else "")
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The cursor round a box of any size (a bar slot, a worn piece's plate, the weapon's well): four bright corners on
## its edge, pale for one player, in their own colour with two.
func _draw_brackets(i: int, r: Rect2) -> void:
	var col: Color = Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()] if _shared() else INK
	for side in [[r.position.x - 1.0, 1.0], [r.end.x, -1.0]]:
		for edge in [[r.position.y - 1.0, 1.0], [r.end.y, -1.0]]:
			var cx: float = side[0]
			var cy: float = edge[0]
			root.draw_rect(Rect2(minf(cx, cx + 5.0 * float(side[1])), cy, 6.0, 1.0), col)
			root.draw_rect(Rect2(cx, minf(cy, cy + 5.0 * float(edge[1])), 1.0, 6.0), col)


## Under the grids: what the cursor is on (its name, how many, and in fainter words where it stands: on the bar, in
## use, what it guards), what it is for, a note on what was just done, and what the buttons do.
func _draw_foot(i: int) -> void:
	var v: View = views[i]
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	var r := plate(i)
	var x := r.position.x + PAD
	var fy := r.end.y - FOOT + 8.0
	var w := r.size.x - PAD * 2.0
	root.draw_rect(Rect2(x, fy - 1.0, w, 1.0), Color(FAINT, 0.6))
	var u := under_cursor(i)
	var told := foot_of(i)
	if str(told["name"]) != "":
		# Its name, in its rarity's colour if it has one (version 120); then how it stands; and at the right end the
		# button that drops it, while there is room.
		var rare := Rarity.of(str(u["id"])) if u.has("id") else ""
		root.draw_string(silk, Vector2(x, fy + 14.0), str(told["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Rarity.ink_of(rare) if rare != "" else AMBER)
		var nw := silk.get_string_size(str(told["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var state := foot_state(silk, str(told["state"]).to_upper(), w - nw - 10.0)
		root.draw_string(silk, Vector2(x + nw + 10.0, fy + 14.0), state, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
		var sw := silk.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var hint := drop_hint(i).to_upper()
		var hw := silk.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		if hint != "" and x + nw + 10.0 + sw + 8.0 <= x + w - hw:
			root.draw_string(silk, Vector2(x + w - hw, fy + 14.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, DIM)
	var said := lines_of(pix, str(told["text"]), Art.TEXT_SIZE, w)
	for n in mini(said.size(), 2):
		root.draw_string(pix, Vector2(x, fy + 29.0 + 11.0 * float(n)), str(said[n]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, INK if str(told["name"]) != "" else DIM)
	if t < v.note_until and v.note != "":
		root.draw_rect(Rect2(x - 2.0, fy + 4.0, w + 4.0, 13.0), PLATE)
		root.draw_string(pix, Vector2(x, fy + 14.0), v.note, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, AMBER)
	var lines := hints_of(i)
	root.draw_string(pix, Vector2(x, r.end.y - 17.0), str(lines[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)
	root.draw_string(pix, Vector2(x, r.end.y - 6.0), str(lines[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)


## How a thing stands, as much of it as there is room for after its name: all of it ("EPIC, IN THE CHEST"), else what
## comes before its comma ("EPIC"), else nothing. (Version 121: an epic found part's name can fill most of the line.)
static func foot_state(f: Font, state: String, room: float) -> String:
	for words in [state, state.get_slice(",", 0)]:
		if f.get_string_size(str(words), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= room:
			return str(words)
	return ""


## What the foot says of what player i's cursor is on: {name ("" for nothing), state, text}.
func foot_of(i: int) -> Dictionary:
	var v: View = views[i]
	var u := under_cursor(i)
	if v.chest < 0 and v.page == 1:
		if u.has("weapon"):
			return {"name": _weapon_name(i), "state": "in hand" if bool(u["worn"]) else "taken off",
				"text": "Your weapon. Taken off, it waits here: empty hands cannot fight, but the tools still work."}
		if u.has("boots"):
			if str(u["id"]) != "":
				return {"name": Bag.name_of(str(u["id"])), "state": "worn", "text": Bag.text_of(str(u["id"]))}
			return {"name": "Boots", "state": "nothing worn",
				"text": "Boots are accessories, worn here one pair at a time and never in the satchel. Pip sells a pair."}
		var worn := str(u["id"])
		if worn == "":
			return {"name": str(Armour.SLOT_NAMES[str(u["armour"])]), "state": "nothing worn",
				"text": "Armour from your bag is worn here, and guards you."}
		return {"name": Armour.name_of(worn), "state": "defence %d" % Armour.defence_of(worn), "text": Armour.text_of(worn)}
	if u.has("bar"):
		var k := int(u["bar"])
		if u.has("tool") and k == tools.WEAPON_SLOT:
			return {"name": tools.weapon_name(i), "state": "in hand" if tools.weapon_in_hand(i) else "on the bar, slot 1",
				"text": "Your weapon keeps slot 1. Pick it and the attack button swings it."}
		if u.has("tool"):
			return {"name": tools.tool_name(i, str(u["id"])), "state": "in hand" if tools.hands[i].slot == k else "on the bar, slot %d" % (k + 1),
				"text": "A tool keeps its slot. Pick it to hold it, and the attack button works it."}
		if str(u["id"]) == "":
			if k == tools.WEAPON_SLOT:
				return {"name": "Slot 1", "state": "empty", "text": "Your weapon's slot. It is off: put it back in hand on the Character page."}
			if k < tools.FIRST_ITEM:
				return {"name": "Slot %d" % (k + 1), "state": "empty", "text": "A tool's slot: the tools keep slots 2 to 4."}
			return {"name": "Slot %d" % (k + 1), "state": "empty", "text": "Pick up a thing you can use in your bag and put it down here."}
	if u.is_empty():
		if in_store(i):
			return {"name": "", "state": "", "text": "Your base's chest, the squad's: put things in from your inventory, and take them out again."}
		if v.chest >= 0:
			return {"name": "", "state": "", "text": "Take what you want. What you leave stays in the chest." if loot.has_left(v.chest, i) else "The chest is empty."}
		return {"name": "", "state": "", "text": "An accessory works only while it is in the satchel."}
	var id := str(u["id"])
	var name := name_of(id)
	if int(u["n"]) > 1:
		name = "%s  x %d" % [name, int(u["n"])]
	var state := ""
	var text := text_of(id)
	if u.has("chest"):
		state = "in the chest" if not Rarity.is_part(id) else "%s, in the chest" % str(Rarity.WORDS[Rarity.of(id)]).to_lower()
	elif Rarity.is_part(id):
		state = "take it to the forge to keep"      # (version 137: parts are carried until the forge keeps them)
	elif Accessories.has(id):
		state = "in use" if bool(u["worn"]) else "not in use"
	elif Armour.has(id):
		state = "defence %d" % Armour.defence_of(id)
	elif _for_hotbar(id):
		var on: int = int(u["bar"]) if u.has("bar") else tools.hotbar_slot(i, id)
		state = "on the bar, slot %d" % (on + 1) if on >= 0 else "not on the bar"
		if on >= 0:
			text = str(BAR_TEXT.get(id, text))      # (it is on the bar already: only how it is used)
	return {"name": name, "state": state, "text": text}


## What the buttons do now, for the device player i is on: the foot's two lines (the Character page shows only the
## second).
func hints_of(i: int) -> Array:
	var v: View = views[i]
	var u := under_cursor(i)
	var pad: bool = players[i].input.on_pad()
	var shut := "B: close" if pad else "Tab: close"
	if v.chest >= 0:
		if in_store(i) and v.side == 0:
			return ["A: put it in the chest     Y: take everything" if pad else "E: put it in the chest     Q: take everything", shut]
		return ["A: take     Y: take everything" if pad else "E: take     Q: take everything", shut]
	if v.page == 1:
		var back_to := "LB, RB: inventory" if pad else "C: inventory"
		var does := ""
		if u.has("weapon"):
			does = "take off" if bool(u["worn"]) else "put back in hand"
		elif str(u["id"]) != "":
			does = "take off"
		var first := (("Y: %s     " if pad else "Q: %s     ") % does) if does != "" else ""
		return ["", "%s%s     %s" % [first, back_to, shut]]
	var other := "LB, RB: character" if pad else "C: character"
	if not v.held.is_empty():
		var put := "A: put down" if pad else "E: put down"
		if not _holds_use(v):
			put += "     X: turn" if pad else "     R: turn"
		return [put, "B: let go" if pad else "Esc: let go"]
	if u.has("bar"):
		var thing: bool = str(u["id"]) != "" and not u.has("tool")
		return [("A: pick up     Y: take off the bar" if pad else "E: pick up     Q: take off the bar") if thing else "", "%s     %s" % [other, shut]]
	if not u.is_empty() and (Armour.has(str(u["id"])) or Wares.is_boots(str(u["id"]))):
		return ["A: wear it" if pad else "E: wear it", "%s     %s" % [other, shut]]
	if not u.is_empty() and _for_hotbar(str(u["id"])) and not bool(u["worn"]):
		if bar_reach(i):
			if pad:
				return ["A: pick up     Y: on or off the bar", "%s     %s" % [other, shut]]
			return ["E: pick up     Q: on or off the bar", "1 to 8: into that slot     %s     %s" % [other, shut]]
		return ["A: on or off the bar" if pad else "E: on or off the bar     1 to 8: into that slot", "%s     %s" % [other, shut]]
	return ["A: pick up     X: turn" if pad else "E: pick up     R: turn",
		("Y: wear or take off     %s     %s" if pad else "Q: wear or take off     %s     %s") % [other, shut]]


## The Character page's foot: the weapon or the worn piece the cursor is on, what it is, and the buttons on one line.
func _draw_char_foot(i: int) -> void:
	var v: View = views[i]
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	var r := plate(i)
	var x := r.position.x + PAD
	var fy := r.position.y + CHAR_TALL - 60.0
	var w := r.size.x - PAD * 2.0
	root.draw_rect(Rect2(x, fy, w + 1.0, 1.0), LINE)
	var told := foot_of(i)
	root.draw_string(silk, Vector2(x, fy + 15.0), str(told["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
	var nw := silk.get_string_size(str(told["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	root.draw_string(silk, Vector2(x + nw + 10.0, fy + 15.0), str(told["state"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
	var said := lines_of(pix, str(told["text"]), Art.TEXT_SIZE, w)
	for n in mini(said.size(), 2):
		root.draw_string(pix, Vector2(x, fy + 25.0 + 11.0 * float(n)), str(said[n]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, INK)
	if t < v.note_until and v.note != "":
		root.draw_rect(Rect2(x - 2.0, fy + 5.0, w + 4.0, 13.0), PLATE)
		root.draw_string(pix, Vector2(x, fy + 15.0), v.note, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, AMBER)
	root.draw_string(pix, Vector2(x, fy + 52.0), str(hints_of(i)[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)


## The first slot that holds this thing (what is lifted out of the inventory is shown faint there).
func _first_slot_of(i: int, id: String) -> int:
	var bag := _bag(i)
	for n in bag.slots.size():
		if bag.slots[n][0] == id:
			return n
	return -1
