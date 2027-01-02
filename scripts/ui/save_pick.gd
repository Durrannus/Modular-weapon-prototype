extends CanvasLayer
## The screen between the title and the Highlands: who plays which character, and in which world.
##
## Darren, 21 November 2026: "It works like terraria, player is saved". A character is its own save and goes into
## any world; a world is its own save (scripts/save.gd). So there are two steps here:
##
##   1  WHO IS PLAYING   Every player who joined on the title screen picks a character from the list, or makes a
##                       new one, in their own column with their own controls. Nobody can pick a character that
##                       somebody else has picked.
##   2  WHICH WORLD      One list for everybody: anyone picks a world, or makes a new one.
##
## A save is deleted with Delete (X on a controller) and a second press to make sure. Deleted saves are moved to the
## saves/deleted folder, not destroyed.
##
## THE LOOK (version 141; the menus thread's start screens kit `/mnt/project-files/art/menus-v3/build-kit-preplay/`,
## read only, its HANDOFF.md the rules, `target_who_1280.png` and `target_which_1280.png` the targets; every piece of
## it drawn by code is A STAND-IN until the proper art): step 1 is the cave's clearing, the saved characters standing
## in a row on the grass, each under a paper label, every player's ring at the feet of the one they are on; step 2 is
## a wooden table with a map sheet for each world, the one you are on lifted. The rows run left to right now, so
## left and right move along them; up and down still do (down is the next one), as before.
## Since 23 December "+ New character" opens the making screen (make_character.gd: the body, the hair, the colours, a
## name), and Y (C on a keyboard) opens it on a saved character. A name left empty stays "Character 3"; worlds are still
## named by the game.

signal chosen(characters: Array, world: Dictionary)
signal back

const Art := preload("res://scripts/art.gd")
const Turns := preload("res://scripts/ui/turns.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Save := preload("res://scripts/save.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Look := preload("res://scripts/look.gd")
const Perks := preload("res://scripts/highlands/perks.gd")

const SCREEN := Vector2(640, 360)
const PLAYER_COLORS := Art.PLAYER_COLORS
const FADE := 0.3
# The new look's places (the 640 x 360 view) and colours, as the kit gives them.
const PRE := "ui/preplay/"
const BODIES := ["man", "woman"]                # player one's body and player two's (game_base.gd CHARACTERS)
const SPOTS := [85.0, 190.0, 295.0, 400.0]      # where the characters stand: their feet's x ...
const FEET_Y := 220.0                           # ... and y
const LABEL_TOP := 54.0
const LABEL_W := 100.0
const SHEETS := [60.0, 230.0, 400.0]            # the world sheets' left edges ...
const SHEET_TOP := 64.0                         # ... their top ...
const SHEET := Vector2(150, 200)                # ... and size
const LIFT := 10.0                              # the sheet you are on is this much higher
const PAPER_INK := Color8(52, 36, 30)
const PAPER_INK2 := Color8(112, 84, 60)
const PAPER_WARN := Color8(150, 50, 44)
const DANGER := Color8(170, 50, 44)
const RINGS := [Color8(246, 226, 160), Color8(120, 180, 230)]   # player one's ring (the cursor's pale gold), player two's
const POOL_STEPS := 8
const LINE_STEP := {"bold": 14.0, "text": 12.0, "small": 10.0}
const WHO_SAYS := "A character keeps its weapons, runes, tools, inventory, coins and perks, and can go into any world."
const WORLD_SAYS := "A world keeps its land and the squad's level."
const ASK_SAYS := "It leaves the lists and is moved to the game's saves/deleted folder, where it can still be put back by hand."

var inputs: Array = []        # the players' controls, from the title screen (empty: one player on every device)
var count := 1                # how many are playing
var only_who := false         # joining a friend's game online: a character and no world (`chosen` gives {} for it)
var step := 0                 # 0: who is playing, 1: which world
var characters: Array = []    # every saved character, the one played last first
var worlds: Array = []        # every saved world, the same
var cursor: Array = []        # per player: the row they are on in the character list (the last row is "New character")
var char_top := 0             # the first character the row shows (it scrolls to whoever moved last: `last_moved`)
var last_moved := 0
var pad_last := false         # the last press came from a controller: the buttons are shown as its pictures
var locked: Array = []         # per player: they have picked
var world_cursor := 0
var world_top := 0
var asking := {}              # the save somebody asked to delete: {kind, id, name}
var t := 0.0
var leaving: Array = []       # [characters, world] once everything is picked: the screen fades, then the game starts
var leave_t := 0.0
var stick_ready := {}
var stick_at := {}            # a controller's left stick, as its last two messages left it
var rects: Array = []         # for the mouse: [[Rect2, player or -1 for the world list, row]]
var ends: Array = []          # ... the small arrows at a row's ends: [[Rect2, -1 or 1], ...]
var foot: Array = []          # ... and the foot's buttons, or the note's (Plain.foot)
var root: Control
var _nines := {}              # the stretched papers, made once: name -> StyleBoxTexture
static var _note: StyleBoxTexture = null
var maker = null              # somebody is making or changing a character (make_character.gd): it has the controls
var drafts := {}              # player -> the new character they made here: {look, name}


func _ready() -> void:
	layer = 20
	count = clampi(inputs.size(), 1, 2)
	Input.set_custom_mouse_cursor(null)
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.draw.connect(_draw_screen)
	_read()
	for i in count:
		# Player one starts on the character played last, player two on the one before it.
		cursor.append(mini(i, characters.size()))
		locked.append(false)
	if inputs.is_empty():
		pad_last = not Input.get_connected_joypads().is_empty()
	else:
		pad_last = inputs[0].kind == "pad" or (inputs[0].kind == "any" and bool(inputs[0].get("using_pad")))


## The lists, from the disk.
func _read() -> void:
	characters = Save.list(Save.CHARACTERS)
	worlds = Save.list(Save.WORLDS)


func _process(delta: float) -> void:
	t += delta
	if not leaving.is_empty():
		leave_t += delta
		if leave_t >= FADE:
			set_process(false)
			set_process_input(false)
			chosen.emit(leaving[0], leaving[1])
			return
	root.queue_redraw()


# --- Who pressed what -------------------------------------------------------------

## Which player an event belongs to (-1: nobody who is playing).
func player_of(event: InputEvent) -> int:
	if inputs.size() <= 1:
		return 0
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	for i in count:
		var inp = inputs[i]
		if pad and inp.kind == "pad" and inp.device == event.device:
			return i
		if not pad and inp.kind == "kbm":
			return i
	return -1


func _input(event: InputEvent) -> void:
	if not leaving.is_empty() or maker != null:
		return
	var who := player_of(event)
	if who < 0:
		return
	if event is InputEventMouseMotion:
		var hit := _under_mouse()
		if not hit.is_empty() and asking.is_empty():
			if step == 1 and int(hit[1]) < 0:
				world_cursor = int(hit[2])
			elif step == 0 and int(hit[1]) == who and not locked[who]:
				cursor[who] = int(hit[2])
		return
	if event is InputEventJoypadMotion:
		# The left stick moves the choice: one step for each push, right or down to the next one (the rows run left
		# to right since version 141; a push is read once, by the way it leans most).
		var jm := event as InputEventJoypadMotion
		if jm.axis != JOY_AXIS_LEFT_Y and jm.axis != JOY_AXIS_LEFT_X:
			return
		var lean: Vector2 = stick_at.get(jm.device, Vector2.ZERO)
		if jm.axis == JOY_AXIS_LEFT_X:
			lean.x = jm.axis_value
		else:
			lean.y = jm.axis_value
		stick_at[jm.device] = lean
		var most := lean.x if absf(lean.x) > absf(lean.y) else lean.y
		if maxf(absf(lean.x), absf(lean.y)) < 0.3:
			stick_ready[jm.device] = true
		elif absf(most) > 0.6 and stick_ready.get(jm.device, true):
			stick_ready[jm.device] = false
			if who == 0:
				pad_last = true
			move(who, 1 if most > 0.0 else -1)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if who == 0 and (event is InputEventKey or event is InputEventJoypadButton):
		pad_last = event is InputEventJoypadButton
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm(who)
			KEY_BACKSPACE, KEY_ESCAPE: go_back(who)
			KEY_W, KEY_UP, KEY_A, KEY_LEFT: move(who, -1)
			KEY_S, KEY_DOWN, KEY_D, KEY_RIGHT: move(who, 1)
			KEY_DELETE: ask_delete(who)
			KEY_C: change(who)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm(who)
			JOY_BUTTON_B: go_back(who)
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT: move(who, -1)
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT: move(who, 1)
			JOY_BUTTON_X: ask_delete(who)
			JOY_BUTTON_Y: change(who)
	elif Turns.way(event) != 0:
		wheel(who, Turns.way(event))
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_click(who, root.get_local_mouse_position())
	get_viewport().set_input_as_handled()


## A click: one of the foot's buttons (or the note's), an arrow at a row's end, a character or a world. (Until version 166
## only the last. Darren: "new world arrows to scroll through worlds doesnt work only arow keys do".)
func _click(who: int, m: Vector2) -> void:
	var press := Plain.foot_at(foot, m)
	if not press.is_empty():
		# (A keyboard's words are "Enter: pick"; a controller's button has only the word.)
		match str(press[2]).get_slice(": ", maxi(str(press[2]).get_slice_count(": ") - 1, 0)):
			"pick", "go", "delete it": confirm(who)
			"change": change(who)
			"delete": ask_delete(who)
			"back", "keep it": go_back(who)
		return
	if not asking.is_empty():
		return
	for e in ends:
		if (e[0] as Rect2).has_point(m):
			scroll(who, int(e[1]))
			return
	var hit := _under_mouse()
	if not hit.is_empty() and ((step == 1 and int(hit[1]) < 0) or (step == 0 and int(hit[1]) == who and not locked[who])):
		confirm(who)


## The arrow at a row's end: the next one that way comes into the row, and the cursor goes to it.
func scroll(who: int, way: int) -> void:
	var first := char_top if step == 0 else world_top
	var last := first + (SPOTS.size() if step == 0 else SHEETS.size()) - 1
	var to := first - 1 if way < 0 else last + 1
	move(who, to - (int(cursor[who]) if step == 0 else world_cursor))


## The mouse wheel (turns.gd): the row moves by one, and the cursor keeps its place in it.
func wheel(who: int, by: int) -> void:
	if not asking.is_empty() or (step == 0 and locked[who]):
		return
	var was := char_top if step == 0 else world_top
	var to := Turns.top(was, by, SPOTS.size() if step == 0 else SHEETS.size(), (characters if step == 0 else worlds).size() + 1)
	if to == was:
		return
	if step == 0:
		char_top = to
		last_moved = who
		cursor[who] = int(cursor[who]) + to - was
	else:
		world_top = to
		world_cursor += to - was
	Sounds.play(self, "ui_move", "click", -16.0)


func _under_mouse() -> Array:
	var m := root.get_local_mouse_position()
	for r in rects:
		if (r[0] as Rect2).has_point(m):
			return r
	return []


# --- What the presses do ----------------------------------------------------------

func move(who: int, dy: int) -> void:
	if not asking.is_empty():
		return
	if step == 0:
		if locked[who]:
			return
		cursor[who] = posmod(int(cursor[who]) + dy, characters.size() + 1)
		last_moved = who
	else:
		world_cursor = posmod(world_cursor + dy, worlds.size() + 1)
	Sounds.play(self, "ui_move", "click", -16.0)


## The other player who has already picked this row's character (-1: nobody).
func taken_by(row: int, who: int) -> int:
	if row >= characters.size():
		return -1
	for p in count:
		if p != who and locked[p] and int(cursor[p]) == row:
			return p
	return -1


func confirm(who: int) -> void:
	if not asking.is_empty():
		_delete_now()
		return
	if step == 0:
		if locked[who]:
			return
		var row := int(cursor[who])
		if row < characters.size() and (characters[row].get("newer", false) or taken_by(row, who) >= 0):
			Sounds.play(self, "ui_no", "click", -14.0, 0.7)
			return
		if row >= characters.size():
			_open_maker(who, drafts.get(who, {"look": Look.clean({}, BODIES[who % BODIES.size()]), "name": ""}), new_name(who), "NEW CHARACTER")
			maker.made.connect(func(look: Dictionary, name: String):
				drafts[who] = {"look": look, "name": name}
				_close_maker()
				_lock(who), CONNECT_DEFERRED)
			return
		_lock(who)
		return
	if world_cursor < worlds.size() and worlds[world_cursor].get("newer", false):
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		return
	Sounds.play(self, "ui_choose", "click", -8.0)
	leaving = [picked_characters(), picked_world()]
	leave_t = 0.0


func _lock(who: int) -> void:
	locked[who] = true
	Sounds.play(self, "ui_choose", "pickup", -10.0, 1.2)
	if not (false in locked) and only_who:
		leaving = [picked_characters(), {}]
		leave_t = 0.0
	elif not (false in locked):
		step = 1
		world_cursor = _last_world()


## The look and the name of the saved character a player is on, changed: written to its save at once.
func change(who: int) -> void:
	var row := int(cursor[who])
	if step != 0 or not asking.is_empty() or locked[who] or row >= characters.size() or characters[row].get("newer", false) or taken_by(row, who) >= 0:
		return
	var c: Dictionary = characters[row]
	var given := "Character %d" % Save.number(str(c["id"]))
	_open_maker(who, {"look": Look.clean(c.get("look"), body_of(row)), "name": "" if str(c["name"]) == given else str(c["name"])}, given, "CHANGING %s" % str(c["name"]))
	maker.made.connect(func(look: Dictionary, name: String):
		c["look"] = look
		c["name"] = name if name != "" else given
		Save.write(Save.CHARACTERS, c)
		_close_maker(), CONNECT_DEFERRED)


func _open_maker(who: int, from: Dictionary, given: String, heading: String) -> void:
	maker = load("res://scripts/ui/make_character.gd").new()
	maker.inputs = inputs
	maker.who = who
	maker.look = (from["look"] as Dictionary).duplicate()
	maker.called = str(from["name"])
	maker.instead = given
	maker.heading = heading
	maker.pad_last = pad_last if who == 0 else (who < inputs.size() and inputs[who].kind == "pad")
	maker.back.connect(_close_maker, CONNECT_DEFERRED)
	add_child(maker)
	Sounds.play(self, "ui_choose", "click", -10.0)


func _close_maker() -> void:
	if maker != null:
		maker.queue_free()
		maker = null
	t = maxf(t, FADE)


## What the game calls player `who`'s new character if they do not: "Character 3".
func new_name(who: int) -> String:
	var given: Array = []
	for p in who:
		if int(cursor[p]) >= characters.size():
			given.append(Save.new_id(Save.CHARACTERS, given))
	return "Character %d" % Save.number(Save.new_id(Save.CHARACTERS, given))


## The row of the world player one's character was in last (the top of the list if it is gone, or they are new).
func _last_world() -> int:
	var row := int(cursor[0])
	if row < characters.size():
		var was := str(characters[row].get("world", ""))
		for i in worlds.size():
			if str(worlds[i].get("id", "")) == was:
				return i
	return 0


## What everybody picked: a saved character each, or one that has just been given its name and is not written yet.
func picked_characters() -> Array:
	var out: Array = []
	var given: Array = []
	for p in count:
		if int(cursor[p]) < characters.size():
			out.append(characters[int(cursor[p])])
		else:
			var c := Save.fresh(Save.CHARACTERS, given)
			given.append(c["id"])
			dress(c, drafts.get(p, {}))
			out.append(c)
	return out


## Gives a new character what was made on the making screen.
static func dress(c: Dictionary, made: Dictionary) -> void:
	if made.get("look") is Dictionary:
		c["look"] = made["look"]
	if str(made.get("name", "")) != "":
		c["name"] = made["name"]


func picked_world() -> Dictionary:
	return worlds[world_cursor] if world_cursor < worlds.size() else Save.fresh(Save.WORLDS)


func go_back(who: int) -> void:
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)
	if not asking.is_empty():
		asking = {}
	elif step == 1:
		step = 0
		for p in count:
			locked[p] = false
	elif locked[who]:
		locked[who] = false
	else:
		set_process_input(false)
		back.emit()


func ask_delete(who: int) -> void:
	if not asking.is_empty():
		return
	if step == 0:
		var row := int(cursor[who])
		if locked[who] or row >= characters.size() or taken_by(row, who) >= 0:
			return
		asking = {"kind": Save.CHARACTERS, "id": str(characters[row]["id"]), "name": str(characters[row]["name"])}
	elif world_cursor < worlds.size():
		asking = {"kind": Save.WORLDS, "id": str(worlds[world_cursor]["id"]), "name": str(worlds[world_cursor]["name"])}
	if not asking.is_empty():
		Sounds.play(self, "ui_choose", "click", -12.0, 0.8)


func _delete_now() -> void:
	# Everybody stays on the character they were on, by its name: the rows move up when one goes.
	var on: Array = []
	for p in count:
		on.append(str(characters[int(cursor[p])]["id"]) if int(cursor[p]) < characters.size() else "")
	Save.remove(str(asking["kind"]), str(asking["id"]))
	asking = {}
	_read()
	for p in count:
		var row := mini(int(cursor[p]), characters.size())
		for i in characters.size():
			if str(characters[i]["id"]) == on[p]:
				row = i
		cursor[p] = row
	world_cursor = mini(world_cursor, worlds.size())
	Sounds.play(self, "ui_choose", "click", -8.0, 0.6)


# --- What a row says --------------------------------------------------------------

## What a character has in its hands, in a word or two.
static func weapon_words(c: Dictionary) -> String:
	if bool(c.get("swap", false)):
		return "Four weapons"
	var w = c.get("weapons")
	if w is Dictionary and w.get("hand") is Array and (w["hand"] as Array).size() > 0 and w["hand"][0] is String:
		return str(SwingBuild.WEAPON_NAMES[SwingBuild.weapon_of(w["hand"][0])])
	return "Sword"


## How many accessories a character has: those lying in its inventory and those worn in its satchel.
static func accessory_count(c: Dictionary) -> int:
	var n := 0
	var bag := Bag.new()
	bag.set_data(c.get("bag"))
	for s in bag.slots:
		if Accessories.has(s[0]):
			n += int(s[1])
	if c.get("worn") is Array:
		for w in c["worn"]:
			if w is Array and w.size() >= 1 and Accessories.has(w[0]):
				n += 1
	return n


## The materials in a character's inventory: [[item, how many]], in the inventory's own order.
static func bag_counts(c: Dictionary) -> Array:
	var bag := Bag.new()
	bag.set_data(c.get("bag"))
	bag.set_seed_data(c.get("seed_bag"))
	var out: Array = []
	for item in bag.listed():
		out.append([item, bag.count(item)])
	return out


## A world in a sentence: its number, and what has been done to it.
static func world_words(w: Dictionary) -> String:
	if w.get("newer", false):
		return "Saved by a newer version of the game: it cannot be opened here."
	if older_land(w):
		return "Older land: it will be laid out again, without what was dug."
	var dug: int = (w["dug"] as Array).size() if w.get("dug") is Array else 0
	var felled: int = (w["added"] as Array).size() if w.get("added") is Array else 0
	var words := "Number %d." % int(w.get("seed", 0))
	if squad_level(w) > 0:
		words += "  Squad level %d." % squad_level(w)
	if dug > 0:
		words += "  %d dug." % dug
	if felled > 0:
		words += "  %d felled." % felled
	if dug == 0 and felled == 0 and squad_level(w) == 0:
		words += "  Untouched."
	if w.get("restored", false):
		words += "  (From its backup.)"
	return words


## The squad's level in a saved world (0 in one from before there were levels).
static func squad_level(w: Dictionary) -> int:
	return maxi(int(w["level"]), 0) if (w.get("level") is int or w.get("level") is float) else 0


## How many perks a saved character has learnt, in words ("" for none).
static func perk_words(c: Dictionary) -> String:
	var n := Perks.kept(c).size()
	return "" if n == 0 else ("1 perk" if n == 1 else "%d perks" % n)


## Was this world saved on a land that this game makes differently now?
## (Since version 109 only one older than WorldGen.FITS_FROM is sure to be: a GEN 6 world is laid out again only if
## its land is one GEN 7 changed, and the card on opening says so then.)
static func older_land(w: Dictionary) -> bool:
	return int(w.get("land", 0)) < WorldGen.FITS_FROM and not w.get("unsaved", false)


# --- Drawing ----------------------------------------------------------------------

## Keeps the row the cursor is on inside the rows a list shows.
static func window(first: int, on: int, rows: int, total: int) -> int:
	first = clampi(first, maxi(on - rows + 1, 0), on)
	return clampi(first, 0, maxi(total - rows, 0))


func _draw_screen() -> void:
	rects = []
	ends = []
	if step == 0:
		_draw_who()
	else:
		_draw_which()
	if not asking.is_empty():
		_draw_asking()
	# Up out of black when the screen opens, and back down to it when the game starts.
	var dark := maxf(1.0 - t / FADE, 0.0 if leaving.is_empty() else leave_t / FADE)
	if dark > 0.0:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.02, 0.05, minf(dark, 1.0)))


## The characters the row shows now, first to last: it scrolls to keep whoever moved last in sight. The last row
## of the list is "New character".
func shown_characters() -> Array:
	var total := characters.size() + 1
	char_top = window(char_top, int(cursor[clampi(last_moved, 0, count - 1)]), SPOTS.size(), total)
	return range(char_top, mini(char_top + SPOTS.size(), total))


## What of the screen is the n-th shown character's, for the mouse: its label down to the words under its feet.
static func spot_rect(n: int) -> Rect2:
	return Rect2(float(SPOTS[n]) - LABEL_W * 0.5, LABEL_TOP, LABEL_W, FEET_Y + 24.0 - LABEL_TOP)


## The worlds whose sheets are on the table now (the last of the list is "New world").
func shown_worlds() -> Array:
	var total := worlds.size() + 1
	world_top = window(world_top, world_cursor, SHEETS.size(), total)
	return range(world_top, mini(world_top + SHEETS.size(), total))


## The n-th sheet's place, lifted or not.
static func sheet_rect(n: int) -> Rect2:
	return Rect2(float(SHEETS[n]), SHEET_TOP - LIFT, SHEET.x, SHEET.y + LIFT)


## A player's ring and words: player one's the cursor's pale gold, player two's blue, the others their own colours.
static func ring_ink(p: int) -> Color:
	return RINGS[p] if p < RINGS.size() else PLAYER_COLORS[p % PLAYER_COLORS.size()]


## Which body a character is drawn as here: its own; one from before there were looks has none, and is the body of the
## player whose ring is on it (who it will be in the game: player one's man, player two's woman), else player one's.
func body_of(row: int) -> String:
	if row < characters.size() and characters[row].get("look") is Dictionary:
		return str(Look.clean(characters[row]["look"], BODIES[0])["body"])
	for p in count:
		if int(cursor[p]) == row:
			return BODIES[p % BODIES.size()]
	return BODIES[0]


## What a character's paper label says, top to bottom: [[words, "bold" / "text" / "small", colour], ...].
func label_of(row: int) -> Array:
	if row >= characters.size():
		return [["+ New character", "text", PAPER_INK], ["a look and a name", "small", PAPER_INK2], ["of your own", "small", PAPER_INK2]]
	var c: Dictionary = characters[row]
	if c.get("newer", false):
		var cannot: Array = [[str(c["name"]), name_kind(str(c["name"])), PAPER_INK2]]
		for l in Plain.lines("Saved by a newer version of the game: it cannot be played here.", "small", LABEL_W - 8.0):
			cannot.append([str(l), "small", PAPER_WARN])
		return cannot
	var out: Array = [[str(c["name"]), name_kind(str(c["name"])), PAPER_INK]]
	var first := weapon_words(c)
	if perk_words(c) != "":
		first = "%s, %s" % [first, perk_words(c)]
	out.append([first, "small", PAPER_INK2])
	if (c.get("coins") is int or c.get("coins") is float) and int(c["coins"]) > 0:
		out.append(["1 coin" if int(c["coins"]) == 1 else "%d coins" % int(c["coins"]), "small", PAPER_INK2])
	var worn := accessory_count(c)
	if worn > 0:
		out.append(["1 accessory" if worn == 1 else "%d accessories" % worn, "small", PAPER_INK2])
	out.append([Save.when(float(c.get("played", 0.0))), "small", PAPER_INK2])
	out.append([Save.how_long(float(c.get("seconds", 0.0))) + " played", "small", PAPER_INK2])
	if c.get("restored", false):
		out.append(["(from its backup)", "small", PAPER_INK2])
	return out


## The largest letters a name fits its label in.
static func name_kind(name: String) -> String:
	for kind in ["bold", "text"]:
		if Plain.width(name, kind) <= LABEL_W - 8.0:
			return kind
	return "small"


## How tall a label of these lines is (the kit: 12, and each line's step).
static func label_tall(lines: Array) -> float:
	var tall := 12.0
	for l in lines:
		tall += float(LINE_STEP[str(l[1])])
	return tall


## What a world's sheet says under its island: the same kind of list.
func sheet_of(row: int) -> Array:
	if row >= worlds.size():
		return [["New world", "bold", PAPER_INK], ["a land nobody", "text", PAPER_INK2], ["has seen", "text", PAPER_INK2]]
	var w: Dictionary = worlds[row]
	var out: Array = [[str(w["name"]), "bold", PAPER_INK]]
	var dug: int = (w["dug"] as Array).size() if w.get("dug") is Array else 0
	var felled: int = (w["added"] as Array).size() if w.get("added") is Array else 0
	if squad_level(w) > 0:
		out.append(["Squad level %d" % squad_level(w), "text", PAPER_INK2])
	elif dug == 0 and felled == 0 and not w.get("newer", false):
		out.append(["Untouched", "text", PAPER_INK2])
	# (Version 142: two lines where one would run off the sheet, "today 23:18, under a minute played".)
	var when := Save.when(float(w.get("played", 0.0)))
	var long := Save.how_long(float(w.get("seconds", 0.0))) + " played"
	if Plain.width("%s, %s" % [when, long], "small") <= SHEET.x - 10.0:
		out.append(["%s, %s" % [when, long], "small", PAPER_INK2])
	else:
		out.append([when, "small", PAPER_INK2])
		out.append([long, "small", PAPER_INK2])
	if w.get("newer", false) or older_land(w):
		for l in Plain.lines(world_words(w), "small", SHEET.x - 10.0):
			out.append([str(l), "small", PAPER_WARN])
		return out
	# (Its number and what has been done to it, as the old row said: Claude's choice, the kit's sheet has room.)
	var more := "Number %d" % int(w.get("seed", 0))
	if dug > 0:
		more += ", %d dug" % dug
	if felled > 0:
		more += ", %d felled" % felled
	for l in Plain.lines(more, "small", SHEET.x - 10.0):
		out.append([str(l), "small", PAPER_INK2])
	if w.get("restored", false):
		out.append(["(from its backup)", "small", PAPER_INK2])
	return out


## A paper picture stretched to any size: its corners kept, its middle stretched (made once for each).
func _nine(name: String, left: float, top_m: float, right: float, bottom: float, region := Rect2()) -> StyleBoxTexture:
	if _nines.has(name):
		return _nines[name]
	var box: StyleBoxTexture = null
	var tex := Art.texture(PRE + name + ".png")
	if tex != null:
		box = StyleBoxTexture.new()
		box.texture = tex
		if region.size.x > 0.0:
			box.region_rect = region
		box.set_texture_margin(SIDE_LEFT, left)
		box.set_texture_margin(SIDE_TOP, top_m)
		box.set_texture_margin(SIDE_RIGHT, right)
		box.set_texture_margin(SIDE_BOTTOM, bottom)
	_nines[name] = box
	return box


## Lines of ink on paper, centred in `wide` from `left`, no shadows. Where they ended.
func _ink_lines(lines: Array, left: float, y: float, wide: float) -> float:
	for l in lines:
		var kind := str(l[1])
		Plain.text(root, Vector2(left, y), str(l[0]), kind, l[2], HORIZONTAL_ALIGNMENT_CENTER, wide, false)
		y += float(LINE_STEP[kind])
	return y


## The sheet's paper without its pin, for the delete note (made once): the pin is the picture's rows 0 to 8 and
## columns 70 to 79, and the paper and its edge from the ten columns to its left are laid over it. The paper's
## middle is laid side by side, not stretched, so its grain stays as drawn.
static func note_paper() -> StyleBoxTexture:
	if _note != null:
		return _note
	var box: StyleBoxTexture = null
	var tex := Art.texture(PRE + "which_sheet.png")
	var img: Image = tex.get_image() if tex != null else null
	if img != null and img.get_width() >= 154 and img.get_height() >= 208:
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.blit_rect(img.duplicate(), Rect2i(60, 0, 10, 9), Vector2i(70, 0))
		box = StyleBoxTexture.new()
		box.texture = ImageTexture.create_from_image(img)
		box.set_texture_margin(SIDE_LEFT, 10.0)
		box.set_texture_margin(SIDE_TOP, 9.0)
		box.set_texture_margin(SIDE_RIGHT, 12.0)
		box.set_texture_margin(SIDE_BOTTOM, 14.0)
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_note = box
	return box


## A soft pool of light on the grass: ovals one inside the other, so it fades out and has no edge.
func _pool(mid: Vector2, size: Vector2, most: float) -> void:
	for k in POOL_STEPS:
		_ellipse(mid, size * (1.0 - 0.75 * float(k) / float(POOL_STEPS)), Color(Plain.SEL, most / float(POOL_STEPS)))


func _ellipse(mid: Vector2, size: Vector2, col: Color) -> void:
	oval(root, mid, size, col)


static func oval(ci: CanvasItem, mid: Vector2, size: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 32:
		var a := TAU * float(k) / 32.0
		pts.append(mid + Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5))
	ci.draw_colored_polygon(pts, col)


## A player's ring round a character's feet: a thin oval, dotted for everybody but player one.
func _ring(mid: Vector2, size: Vector2, col: Color, dotted: bool) -> void:
	var n := 56
	var pts := PackedVector2Array()
	for k in n + 1:
		var a := TAU * float(k) / float(n)
		pts.append(mid + Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5))
	if dotted:
		for k in range(0, n, 2):
			root.draw_line(pts[k], pts[k + 1], col, 1.0)
	else:
		root.draw_polyline(pts, col, 1.0)


## A small pale arrow at a row's end, when there is more that way (it is clicked to go there, and is lit under the mouse);
## beside it the players whose ring is out there.
func _more(at: Vector2, way: float, who: Array) -> void:
	var r := Rect2(at - Vector2(16, 24), Vector2(32, 48))
	ends.append([r, int(way)])
	var over := r.has_point(root.get_local_mouse_position())
	if over:
		Plain.box(root, r, 6, Color(Plain.HEAD, 0.14))
	var col := Color(Plain.HEAD, 1.0 if over else (0.75 if fmod(t, 1.0) < 0.6 else 0.5))
	root.draw_colored_polygon(PackedVector2Array([at + Vector2(-3.0 * way, -5.0), at + Vector2(4.0 * way, 0.0), at + Vector2(-3.0 * way, 5.0)]), col)
	for k in who.size():
		Plain.text(root, Vector2(at.x - 8.0, at.y + 9.0 + 9.0 * float(k)), "P%d" % (int(who[k]) + 1), "caps", ring_ink(int(who[k])), HORIZONTAL_ALIGNMENT_CENTER, 16.0)


## The buttons along the foot: a controller's as pictures, a keyboard's as words (the kit has no Enter key). They
## start at x 220, or further left when a keyboard's words would not fit from there.
func _draw_foot(items: Array) -> void:
	var w := Plain.prompts_width(items)
	foot = Plain.foot(root, Vector2(minf(220.0, floorf((SCREEN.x - w) * 0.5)), 325.0), items)


func foot_items() -> Array:
	var act := "pick" if step == 0 else "go"
	if pad_last:
		return [["pad_a", act]] + ([["pad_y", "change"]] if step == 0 else []) + [["pad_x", "delete"], ["pad_b", "back"]]
	return [["", "A / D: choose"], ["", "Enter: %s" % act]] + ([["", "C: change"]] if step == 0 else []) + [["", "Delete: delete"], ["", "Backspace: back"]]


## Step 1: the clearing, the characters in a row on the grass.
func _draw_who() -> void:
	var back := Art.texture(PRE + "who_backdrop_1280.png")
	if back != null:
		root.draw_texture_rect(back, Rect2(Vector2.ZERO, SCREEN), false)
	else:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color8(18, 22, 16))
	# A soft dark band behind the words along the foot.
	for k in 98:
		root.draw_rect(Rect2(0.0, 262.0 + float(k), SCREEN.x, 1.0), Color(Color8(6, 5, 8), 120.0 / 255.0 * clampf(float(k) / 20.0, 0.0, 1.0)))
	Plain.text(root, Vector2(20, 13), "WHO IS PLAYING?", "bold", Plain.HEAD)
	Plain.text(root, Vector2(0, 15), "STEP 1 OF 2" if not only_who else "TO JOIN A FRIEND", "caps", Plain.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 620.0)
	var total := characters.size() + 1
	var shown := shown_characters()
	for n in shown.size():
		var row: int = shown[n]
		var x: float = SPOTS[n]
		var feet := Vector2(x, FEET_Y)
		var mine := int(cursor[0]) == row
		for p in count:
			if not locked[p]:
				rects.append([spot_rect(n), p, row])
		# The pool of light at the feet (stronger under player one's pick), then the body, or a new one's outline.
		_pool(feet + Vector2(0, -1), Vector2(88, 22), 0.30 if mine else 0.16)
		if row >= characters.size():
			var outline := Art.texture(PRE + "who_new_outline.png")
			if outline != null:
				root.draw_texture(outline, feet - Vector2(35, 65))
		else:
			_draw_body(Look.clean(characters[row].get("look"), body_of(row)), feet, 0.45 if characters[row].get("newer", false) else 1.0)
		var lines := label_of(row)
		var tall := label_tall(lines)
		var paper := _nine("who_label_h58" if tall <= 62.0 else ("who_label_h68" if tall <= 72.0 else "who_label_h78"), 4.0, 4.0, 7.0, 8.0)
		var lr := Rect2(x - LABEL_W * 0.5, LABEL_TOP, LABEL_W, tall)
		if paper != null:
			paper.draw(root.get_canvas_item(), Rect2(lr.position, lr.size + Vector2(3, 4)))
		else:
			root.draw_rect(lr, Color8(226, 208, 164))
		_ink_lines(lines, lr.position.x, LABEL_TOP + 6.0, LABEL_W)
	# Everybody's ring at the feet of the character they are on, and who they are under it (READY once picked).
	var off_left: Array = []
	var off_right: Array = []
	var on_spot := {}
	for p in count:
		var row := int(cursor[p])
		if row < char_top:
			off_left.append(p)
			continue
		if row >= char_top + SPOTS.size():
			off_right.append(p)
			continue
		var feet := Vector2(float(SPOTS[row - char_top]), FEET_Y)
		var nth := int(on_spot.get(row, 0))        # (two players on one character: the second ring is a little wider)
		on_spot[row] = nth + 1
		_ring(feet + Vector2(0, -1), Vector2(68.0 + 8.0 * float(nth), 16.0 + 4.0 * float(nth)), ring_ink(p), p > 0)
		var words := "READY" if locked[p] else ""
		if count > 1:
			words = ("PLAYER %d READY" if locked[p] else "PLAYER %d") % (p + 1)
		if words != "":
			Plain.text(root, Vector2(feet.x - 60.0, 233.0 + 10.0 * float(nth)), words, "caps", ring_ink(p), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
	if char_top > 0:
		_more(Vector2(22.0, 150.0), -1.0, off_left)
	if char_top + SPOTS.size() < total:
		_more(Vector2(463.0, 150.0), 1.0, off_right)
	var said := Plain.lines(WHO_SAYS, "text", 360.0)
	for n in said.size():
		Plain.text(root, Vector2(0, 280.0 + 12.0 * float(n)), str(said[n]), "text", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	if asking.is_empty():
		_draw_foot(foot_items())


## One frame of a body standing, facing us, its feet at `feet` (one of its pixels to a dot of the view).
func _draw_body(look: Dictionary, feet: Vector2, alpha: float) -> void:
	var who := str(look["body"])
	var tex := Look.texture("body/%s_idle_down.png" % who, look)
	if tex == null:
		return
	var book: Dictionary = Art.json("body/%s.json" % who)
	var cell := Vector2(70, 68)
	var origin := Vector2(35, 65)
	if book.get("frame") is Array and (book["frame"] as Array).size() >= 2:
		cell = Vector2(float(book["frame"][0]), float(book["frame"][1]))
	if book.get("origin_feet") is Array and (book["origin_feet"] as Array).size() >= 2:
		origin = Vector2(float(book["origin_feet"][0]), float(book["origin_feet"][1]))
	root.draw_texture_rect_region(tex, Rect2(feet - origin, cell), Rect2(Vector2.ZERO, cell), Color(1, 1, 1, alpha))


## Step 2: the table, a map sheet for each world.
func _draw_which() -> void:
	var table := Art.texture(PRE + "which_table.png")
	if table != null:
		root.draw_texture(table, Vector2.ZERO)
	else:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color8(40, 28, 22))
	Plain.text(root, Vector2(20, 13), "WHICH WORLD?", "bold", Plain.HEAD)
	Plain.text(root, Vector2(0, 15), "STEP 2 OF 2", "caps", Plain.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 620.0)
	var total := worlds.size() + 1
	var shown := shown_worlds()
	for n in shown.size():
		var row: int = shown[n]
		var x: float = SHEETS[n]
		var on := row == world_cursor
		var top := SHEET_TOP - (LIFT if on else 0.0)
		rects.append([sheet_rect(n), -1, row])
		var paper := Art.texture(PRE + ("which_sheet_lifted.png" if on else "which_sheet.png"))
		if paper != null:
			root.draw_texture(paper, Vector2(x, top - 3.0))
		else:
			root.draw_rect(Rect2(x, top, SHEET.x, SHEET.y), Color8(226, 208, 164))
		var fresh := row >= worlds.size()
		var faded: bool = not fresh and worlds[row].get("newer", false)
		var island := Art.texture(PRE + ("which_island_new.png" if fresh else "which_island_%d.png" % posmod(int(worlds[row].get("seed", 0)), 4)))
		if island != null:
			root.draw_texture(island, Vector2(x + 10.0, top + 12.0), Color(1, 1, 1, 0.45 if faded else 1.0))
		if fresh:
			var mid := Vector2(x + 75.0, top + 67.0)
			root.draw_rect(Rect2(mid.x - 7.0, mid.y - 1.5, 14.0, 3.0), PAPER_INK2)
			root.draw_rect(Rect2(mid.x - 1.5, mid.y - 7.0, 3.0, 14.0), PAPER_INK2)
		_ink_lines(sheet_of(row), x + 5.0, top + 128.0, SHEET.x - 10.0)
		if on:
			Plain.box(root, Rect2(x - 4.0, top - 4.0, SHEET.x + 8.0, SHEET.y + 8.0), 4, Color(0, 0, 0, 0), Plain.SEL, 2)
	if world_top > 0:
		_more(Vector2(40.0, 164.0), -1.0, [])
	if world_top + SHEETS.size() < total:
		_more(Vector2(572.0, 164.0), 1.0, [])
	var who: Array = []
	for p in count:
		var row := int(cursor[p])
		var fresh := str(drafts.get(p, {}).get("name", ""))
		who.append(str(characters[row]["name"]) if row < characters.size() else (fresh if fresh != "" else "a new character"))
	Plain.text(root, Vector2(0, 291.0), "Playing %s" % " and ".join(who), "text", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	Plain.text(root, Vector2(0, 304.0), WORLD_SAYS, "small", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	if asking.is_empty():
		_draw_foot(foot_items())


## "Delete Character 3?", on a paper note over everything else.
func _draw_asking() -> void:
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(Color8(6, 5, 6), 0.6))
	var r := ask_rect()
	var note := note_paper()
	if note != null:
		note.draw(root.get_canvas_item(), Rect2(r.position - Vector2(2, 5), r.size + Vector2(6, 12)))
	else:
		root.draw_rect(r, Color8(226, 208, 164))
	var y := r.position.y + 12.0
	Plain.text(root, Vector2(r.position.x, y), "DELETE %s?" % str(asking["name"]).to_upper(), "bold", PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false)
	y += 20.0
	for l in Plain.lines(ASK_SAYS, "text", r.size.x - 28.0):
		Plain.text(root, Vector2(r.position.x, y), str(l), "text", PAPER_INK2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false)
		y += 12.0
	# The two buttons, in ink (the danger word in red).
	var items := ask_items()
	var x := floorf(r.position.x + (r.size.x - Plain.prompts_width(items)) * 0.5)
	var top := r.end.y - 26.0
	foot = []
	var where := Plain.prompt_rects(Vector2(x, top), items)
	for n in items.size():
		foot.append([where[n], str(items[n][0]), str(items[n][1])])
		# (Framed since version 172, as on every question's sheet: Crafted.choices.)
		Plain.box(root, where[n], 5, Color(PAPER_INK, 0.2 if (where[n] as Rect2).has_point(root.get_local_mouse_position()) else 0.07), Color(PAPER_INK, 0.75))
		var got: Array = Plain.prompt_piece(str(items[n][0])) if str(items[n][0]) != "" else []
		if not got.is_empty():
			var box: Rect2 = got[1]
			root.draw_texture_rect_region(got[0], Rect2(Vector2(x, top), box.size), box)
			x += box.size.x + 4.0
		x += Plain.text(root, Vector2(x, top + 1.0), str(items[n][1]), "text", DANGER if n == 0 else PAPER_INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false) + 13.0


func ask_rect() -> Rect2:
	return Rect2(170, 125, 300, 110)


func ask_items() -> Array:
	if pad_last:
		return [["pad_a", "delete it"], ["pad_b", "keep it"]]
	return [["", "Enter: delete it"], ["", "Backspace: keep it"]]
