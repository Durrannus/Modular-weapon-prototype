extends CanvasLayer
## A crafting station's screen (version 86; its look since version 160): the smelter's, the workbench's, the anvil's,
## the brewing stand's, what is made by hand, and the smith's (scripts/ui/smith_screen.gd).
##
## Version 160 (Darren, 23 December 2026: "Same with the forge and like the forge menus and everything like that. I want
## them redone"; of the mock-ups, 24 December: "The ideas are decent but need new visuals eventually", "But put them
## in"): the station's own board with a paper slip pinned to it for each thing it makes, five to a row, and the picked
## one's card, a paper tag, on the right: its picture, what it is, and what it takes against what you have (green when
## there is enough, red when short). The pictures are stand-ins (scripts/ui/crafted.gd). The rules (what each needs,
## whether you can) are still scripts/highlands/stations.gd's, and nothing about them changed.
##
## The stick, the d-pad, WASD and the arrow keys walk the slips; walking off a board's side turns to the next page where
## there is one, as the shoulder buttons (C on a keyboard) do; the mouse picks, its wheel goes a row up or down and a
## click on a tab turns to it. Enter, Space or E (A on a controller) makes the picked one; B, Esc or Backspace leaves
## (there is no "Leave" row any more). More than three rows: the board scrolls, with a small mark where there is more.
##
## The player who walked up has the screen; with two players the other one's controls do nothing here. The game stands
## still while it is open.
##
## What a slip says: "ready", "need 3" (what it takes of the first thing you are short of, version 105), "have it", or
## "not taught" (it waits for one of Pip's blueprints: bronze), or "not yet" (for something done in this world: iron). At the anvil each kind of armour you carry has a slip to
## break it down (stations.gd `keys_for`). Recipes nobody has held everything for yet are not shown; one last, dim slip
## says how many ("2 more").
##
## Version 103: the anvil has pages, named on tabs (stations.gd `PAGES`): its armour and tools, then the weapon parts it
## makes in every metal, by what they are.

signal closed(i: int)

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Turns := preload("res://scripts/ui/turns.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Taught := preload("res://scripts/highlands/taught.gd")     # (tips taught once, per character)

const Crafted := preload("res://scripts/ui/crafted.gd")
const PartStats := preload("res://scripts/ui/part_stats.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Shelf := preload("res://scripts/ui/brew_shelf.gd")          # (the brewing stand's: which heather goes in)

const SCREEN := Vector2(640, 360)
## Where things are, in dots (the menus thread's numbers: its kit's layout.json).
const COLS := 5
const ROWS := 3                                  # rows of slips shown at once; more scroll
const RESTS := 12.0            # (the screen's dots) the pick is the mouse's again once it has gone so far from where it lay
const BOARD := Rect2(22, 46, 398, 40)            # its top and the band its name is on; ROW_H more for each row of slips
const SLIP_AT := Vector2(34, 86)
const SLIP := Vector2(70, 76)
const PITCH := Vector2(76, 80)
const TAG := Rect2(436, 26, 182, 264)            # the card; taller where a page's things have more to say (tag_height)
const TAG_MOST := 306.0
const TAG_IN := 12.0                             # its words, in from its sides
const FOOT := Vector2(22, 335)                   # the buttons' row (over the version's corner)
const BOARDS := {"smelter": "board_smelter", "workbench": "board_workbench", "anvil": "board_anvil", "brew": "board_brew",
	"hand": "board_hand", "smith": "board_smith"}
const MADE := {"smelter": "make_smelter", "workbench": "make_bench", "anvil": "make_anvil", "smith": "make_anvil"}      # (recorded: sounds.gd)
const SOUNDS := {"smelter": "forged", "workbench": "thud", "anvil": "anvil", "brew": "pickup", "smith": "anvil"}

var stations                  # scripts/highlands/stations.gd
var who := 0                  # the player who has the screen
var kind := "smelter"         # whose screen it is
var place := -1               # which one it is: where it stands (stations.gd `place_of`; -1: none in particular)
var is_open := false
var row := 0
var note := ""                # a line of news (what a press did, or why it did nothing)
var note_until := -9.0
var t := 0.0
var opened_at := 0.0
var rests := Vector2.INF       # the board has just turned to something by itself: where the mouse lay then (RESTS)
var stick_ready := {}
var rects: Array = []         # for the mouse: [[Rect2, row]]
var foot: Array = []          # for the mouse: the foot's buttons (Plain.foot)
var top := 0                  # a long page: the first row of slips shown (`row` is the picked slip, counted along the rows)
var home := 0                 # the page it opened at
var column := 0               # the column the cursor keeps to when it goes up and down past a short row
var note_bad := false         # the news is why nothing happened (red), not what was made (green)
var page := 0                 # which of the station's pages is shown (version 103: the anvil's)
var tab_rects: Array = []     # for the mouse: [[Rect2, page]]
var root: Control
var shelf := Shelf.new()


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_screen)
	shelf.screen = self


## What this station makes, top row first (its recipes' keys; at the anvil, then a row to break down each kind of
## armour the player carries). The station made better comes first on the page the board opened at (`home`).
func keys() -> Array:
	var out: Array = stations.keys_for(kind, who, page_key(), step_here())
	var up: String = stations.up_of(kind, step_here()) if home > 0 else ""
	if up != "":
		out.erase(up)
		if page == home:
			out.push_front(up)
	return out


## The step this station stands at (station_steps.gd).
func step_here() -> int:
	return stations.step_at(kind, place)


## The station's pages: "" for its own recipes, and at the anvil the weapon parts' pages (version 103).
func pages() -> Array:
	return stations.PAGES.get(kind, [""])


func page_key() -> String:
	var all := pages()
	return str(all[clampi(page, 0, all.size() - 1)])


## Which page a station opens on: its first with a thing on it (version 161: a new character's workbench opened on a
## page with nothing but "2 more"; the station made better alone is not one), else the first.
func first_page() -> int:
	var all := pages()
	if all.size() > 1:
		for k in all.size():
			if stations.keys_for(kind, who, str(all[k]), step_here()).any(func(key): return not str(key).begins_with(Steps.UP)):
				return k
	return 0


## Turns to the next page (dir 1) or the one before (-1).
func flip(dir: int) -> void:
	if pages().size() <= 1:
		return
	page = posmod(page + dir, pages().size())
	_to_first()
	Sounds.play(self, "ui_page", "click", -12.0, 1.1)


## The cursor on the page's first slip that is not the station made better, so nobody who presses twice for a bar spends
## his iron on that. (On it if there is nothing else.)
func _to_first() -> void:
	row = _first_row()
	top = 0
	column = row % COLS


func _first_row() -> int:
	var made := keys()
	for k in made.size():
		if not str(made[k]).begins_with(Steps.UP):
			return k
	return 0


## The slips' names, in order.
func rows() -> Array:
	return keys().map(func(key): return slip_name(str(key)))


## How many slips are on the board: one for each thing it makes, and the dim one that says how many more there are.
func cells() -> int:
	return keys().size() + (1 if unseen() > 0 else 0)


func open(i: int, which: String, where := -1) -> void:
	if Net.away(i):
		return                 # (online: it opens on their own computer)
	if is_open or stations == null or not stations.RECIPES.has(which):
		return
	who = i
	kind = which
	place = where
	is_open = true
	home = first_page()
	page = home
	_to_first()
	shelf.open()
	note = ""
	opened_at = t
	rests = Vector2.INF
	root.visible = true
	Net.pause(get_tree(), true)
	Sounds.play(self, "ui_open", "click", -10.0, 0.8)


func close() -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	Net.pause(get_tree(), false)
	closed.emit(who)


func _process(delta: float) -> void:
	t += delta
	if is_open:
		root.queue_redraw()


func say(text: String, seconds := 3.0, bad := false) -> void:
	note = text
	note_until = t + seconds
	note_bad = bad


## Does this press belong to the player who has the screen? (One player has every device.)
func _mine(event: InputEvent) -> bool:
	var players: Array = stations.players
	if Net.online() or players.size() <= 1 or who >= players.size() or not is_instance_valid(players[who]):
		return true
	var inp = players[who].input
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return inp.kind == "pad" and inp.device == event.device
	return inp.kind == "kbm"


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if not _mine(event) or Net.hold(self, event):
		return
	if event is InputEventMouseMotion:
		if root.get_local_mouse_position().distance_to(rests) < RESTS:
			return
		rests = Vector2.INF
		var hit := _under_mouse()
		if not shelf.point(root.get_local_mouse_position()) and hit >= 0:
			shelf.at = -1
			row = hit
			column = row % COLS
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
			var dir := 1 if jm.axis_value > 0.0 else -1
			step(dir if jm.axis == JOY_AXIS_LEFT_X else 0, dir if jm.axis == JOY_AXIS_LEFT_Y else 0)
		return
	if not event.is_pressed() or event.is_echo() or t - opened_at < 0.15:
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: confirm()
			KEY_BACKSPACE, KEY_ESCAPE: close_by_hand()
			KEY_W, KEY_UP: step(0, -1)
			KEY_S, KEY_DOWN: step(0, 1)
			KEY_A, KEY_LEFT: step(-1, 0)
			KEY_D, KEY_RIGHT: step(1, 0)
			KEY_C: flip(1)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm()
			JOY_BUTTON_B: close_by_hand()
			JOY_BUTTON_DPAD_UP: step(0, -1)
			JOY_BUTTON_DPAD_DOWN: step(0, 1)
			JOY_BUTTON_DPAD_LEFT: step(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: step(1, 0)
			JOY_BUTTON_LEFT_SHOULDER: flip(-1)
			JOY_BUTTON_RIGHT_SHOULDER: flip(1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		wheel(Turns.way(event))
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var m := (root.make_input_local(event) as InputEventMouseButton).position
		for tr in tab_rects:
			if (tr[0] as Rect2).has_point(m):
				if int(tr[1]) != page:
					flip(int(tr[1]) - page)
				return
		var press := Plain.foot_at(foot, m)
		if not press.is_empty():
			match str(press[1]):
				"e", "pad_a": confirm()
				"pad_rb": flip(1)
				"esc", "pad_b": close_by_hand()
			return
		var hit := _under_mouse()
		if shelf.point(m):
			confirm()
		elif hit >= 0:
			shelf.at = -1
			row = hit
			column = row % COLS
			confirm()


func _under_mouse() -> int:
	var m := root.get_local_mouse_position()
	for r in rects:
		if (r[0] as Rect2).has_point(m):
			return int(r[1])
	return -1


## The cursor goes one slip along (dx) or a row up or down (dy). Off the end of a row it turns the page, onto the same
## row's near end there; where the station has one page it comes round to the row's other end. Up and down go round too,
## and keep to the column they were in past a short row.
func step(dx: int, dy: int) -> void:
	if shelf.step(dx, dy):
		return
	var n := keys().size()
	if dx != 0:
		var line := row / COLS
		var last := mini(line * COLS + COLS, n) - 1
		var to := row + dx
		if n > 0 and to >= line * COLS and to <= last:
			row = to
		elif pages().size() > 1:
			flip(dx)
			n = keys().size()
			line = mini(line, maxi((n - 1) / COLS, 0))
			row = line * COLS if dx > 0 else maxi(mini(line * COLS + COLS, n) - 1, 0)
			column = row % COLS
			_led()
			return
		elif n > 0:
			row = line * COLS if dx > 0 else last
		column = row % COLS
	elif n > 0:
		var lines := (n - 1) / COLS + 1
		row = mini(posmod(row / COLS + dy, lines) * COLS + column, n - 1)
	_led()
	Sounds.play(self, "ui_move", "click", -16.0)


## The mouse wheel (turns.gd): the slips move a line, and the pick keeps its place on the screen.
func wheel(by: int) -> void:
	var to := Turns.top(top, by, ROWS, lines_all())
	if to == top:
		return
	row = clampi(row + (to - top) * COLS, 0, maxi(keys().size() - 1, 0))
	column = row % COLS
	top = to
	Sounds.play(self, "ui_move", "click", -16.0)


func close_by_hand() -> void:
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)
	close()


## Makes the picked one.
func confirm() -> void:
	var made := keys()
	if made.is_empty() or shelf.press():
		return
	row = clampi(row, 0, made.size() - 1)
	var key := str(made[row])
	var words := _made_words(key)
	var lent := lent_of(key)
	if not shelf.into(key).is_empty():
		Net.act(stations, "brew", who, [key, shelf.into(key), place], func(why): _answer(key, words, lent, str(why)))
	else:
		Net.act(stations, "make", who, [key, place], func(why): _answer(key, words, lent, str(why)))


## What it takes, what of that comes out of a chest, and why it cannot be made: at the brewing stand with the heather that is in.
func needs_for(key: String) -> Dictionary:
	return stations.needs_at(who, key, shelf.into(key), place)


func lent_of(key: String) -> Dictionary:
	return stations.from_chests(who, key, shelf.into(key), place)


func why_not(key: String) -> String:
	return stations.why_not(who, key, shelf.into(key), place)


## The station has just been made better: the board turns to the first thing it can make now that it could not before, and this is it.
## (None that shows yet: its first page, and "".)
func _first_new() -> String:
	var all := pages()
	for n in all.size():
		for key in stations.keys_for(kind, who, str(all[n]), step_here()):
			if int(stations.recipe(key).get("step", 1)) == step_here() and not key.begins_with(Steps.UP):
				page = n
				return key
	page = 0
	return ""


## What came of it ("" it is made, else why not).
func _answer(key: String, words: String, lent: Dictionary, why: String) -> void:
	if why == "":
		if key.begins_with(Steps.UP):
			Sfx.play(self, "anvil", -8.0, 0.8)
			key = _first_new()
			rests = root.get_local_mouse_position()
			opened_at = t + 0.25      # (the second press of a double click makes nothing)
		elif kind == "brew":
			Sounds.say(self, "brew")
			words = _brewed_words(words)
			shelf.again()
		else:
			Sounds.play(self, str(MADE.get(kind, "make_bench")), str(SOUNDS.get(kind, "pickup")), -8.0)
		row = keys().find(key) if key in keys() else _first_row()      # (a recipe that shows now may have come in above it)
		say(words if lent.is_empty() else words.get_slice(". ", 0).trim_suffix(".") + ". From the chest: %s." % list_words(lent), 3.0)
		row = clampi(row, 0, maxi(keys().size() - 1, 0))      # (the last of a piece broken down: its slip has gone)
		column = row % COLS
	else:
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		say(why, 3.0, true)


## What came of a brew nobody could know before: what a toadstool turned into, what a good pair does more.
func _brewed_words(words: String) -> String:
	var by := Shelf.Traces.plants(str(stations.last_made.get(who, "")))
	if Shelf.Traces.SURPRISE in Shelf.Traces.plants(shelf.whole(Shelf.Traces.POTIONS[0])):
		return words + " " + " ".join(PackedStringArray(Shelf.Traces.lines(by)))
	return words + (" " + str(Shelf.Traces.pair_of(by)[2]) if not Shelf.Traces.pair_of(by).is_empty() else "")


## What a press that made something says.
func _made_words(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	var name: String = stations.name_of(key)
	match str(r.get("gives", "")):
		"station":
			return "This is a %s now." % name
		"part":
			return "Made the %s. It is at the forge now." % name
		"pack", "satchel":
			return "Made the %s. You are wearing it." % name
		"tool":
			return "Made a %s. It is on your belt." % name.to_lower()
		"bars":
			return "Broke the %s down: %d %s%s." % [Armour.name_of(str(r["id"])).to_lower(), int(r["n"]), Bag.name_of(str(r["bar"])).to_lower(), "" if int(r["n"]) == 1 else "s"]
	if str(r.get("id", "")) == "bronze_bar":
		return "Mixed %d bronze bars." % int(r.get("n", 1))
	if Armour.has(str(r.get("id", ""))):
		if Armour.slot_of(str(r["id"])) == "legs":
			return "Made the %s. They are in your inventory." % name.to_lower()
		return "Made a %s. It is in your inventory." % name.to_lower()
	return "Made %s %s." % ["an" if name.left(1).to_lower() in "aeiou" else "a", name.to_lower()]


## "2 wood", "2 wood and 1 tin bar", "4 wood, 2 stone and 1 tin bar".
static func list_words(what: Dictionary) -> String:
	var out: Array = []
	for item in what:
		out.append("%d %s" % [int(what[item]), Bag.name_of(str(item)).to_lower()])
	return out[0] if out.size() == 1 else ", ".join(out.slice(0, -1)) + " and " + str(out[-1])


## How many of this page's recipes are not shown yet (something they take was never held). A later biome's are not told of.
func unseen() -> int:
	var shown := keys()
	return stations.all_keys(kind, who, page_key(), step_here()).filter(func(key): return not key in shown and not stations.later(key) and not key.begins_with(Steps.UP)).size()


# --- Drawing ------------------------------------------------------------------------------

## Which row of slips is on top, so that the picked one is in view.
func _scroll() -> void:
	var lines := lines_all()
	var line := row / COLS
	top = clampi(top, 0, maxi(lines - ROWS, 0))
	if line < top:
		top = line
	elif line >= top + ROWS:
		top = line - ROWS + 1


## The keys or a controller moved the pick: the slips go after it, and with the last line of them comes the dim slip
## after it, if that one starts a row of its own. (Not in `_scroll`: pointing at a slip never moves the slips.)
func _led() -> void:
	_scroll()
	if keys().size() > 0 and row / COLS == (keys().size() - 1) / COLS:
		top = maxi(top, lines_all() - ROWS)


## How many rows of slips this page has, and how many the board shows at once.
func lines_all() -> int:
	return maxi((cells() - 1) / COLS + 1, 1)


func lines_shown() -> int:
	return mini(lines_all(), ROWS)


## The board, as tall as the rows it shows.
func board_rect() -> Rect2:
	return Rect2(BOARD.position, Vector2(BOARD.size.x, BOARD.size.y + PITCH.y * float(lines_shown()) + 4.0 + shelf.height()))


## Where slip `k` lies (the first row shown is at the top).
func slip_rect(k: int) -> Rect2:
	return Rect2(SLIP_AT + Vector2(float(k % COLS) * PITCH.x, float(k / COLS - top) * PITCH.y), SLIP)


## What sort of thing a recipe makes, in a few words (under its name on the right).
func sort_of(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"station":
			return "This station, made better"
		"part":
			var goes: Array = stations.part_place(id)
			return "%s part: %s" % [str(goes[1]).capitalize(), str(goes[0])] if goes.size() == 2 else "Weapon part"
		"pack":
			return "Backpack"
		"satchel":
			return "Accessory Satchel"
		"tool":
			return "Tool"
		"bars":
			return "Breaking down, for bars"
		"boots":
			return "Boots"
	if Armour.has(id):
		return "Armour, worn on the %s" % str(Armour.slot_of(id))
	if id in Bag.USED:
		return "Potion, drunk from the bar"
	if Wares.is_boots(id):
		return "Boots"
	if page_key() == "build" or kind == "hand":
		return "Building"
	return "Material"


## A slip's mark when you are short of what it takes (version 105, the Overseer's ask): "need 3", what it takes of the
## first thing you have too little of. "" if nothing is short.
func need_mark(key: String) -> String:
	if stations.tools == null or key.begins_with(stations.BREAK):
		return ""
	var needs := needs_for(key)
	for item in needs:
		if stations.have(who, str(item)) < int(needs[item]):
			return "need %d" % int(needs[item])
	return ""


## What a slip calls what it makes: its name, and how many where it makes more than one; a break-down slip the armour's
## own name (its red "BREAK DOWN" is over the picture).
func slip_name(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	if str(r.get("gives", "")) == "bars":
		return Armour.name_of(str(r["id"]))
	return str(stations.name_of(key)) + (" x%d" % int(r["n"]) if int(r.get("n", 1)) > 1 else "")


## What a slip says at its foot, and its colour: ["ready", green], ["need 3", red], ["have it", pale], ["not taught", red], ["not yet", red],
## ["not here", red].
func mark_of(key: String) -> Array:
	if stations.has_it(who, key):
		return ["have it", Crafted.INK2]
	if stations.short_of(key, step_here()) != "":
		return ["not here", Crafted.BAD]
	if stations.locked(who, key):
		return ["not yet" if stations.waits(key) != "" else "not taught", Crafted.BAD]
	if why_not(key) == "":
		return ["ready", Crafted.GOOD]
	if stations.recipe(key).has("perk"):      # (the Field Anvil costs nothing: it is the place, or something after you)
		return ["not now" if stations.game.fight_near(who) else "not here", Crafted.BAD]
	return [need_mark(key), Crafted.BAD]


## Draws what a recipe makes in the middle of `r`, one art pixel to one dot.
func draw_made(key: String, r: Rect2, tint := Color.WHITE) -> void:
	var rec: Dictionary = stations.recipe(key)
	var id: String = shelf.whole(str(rec.get("id", "")))
	match str(rec.get("gives", "")):
		"part":
			Crafted.part(root, id, r.get_center(), 1.0, 0.0, tint)
		"pack", "satchel":
			var one := ItemArt.size(id)
			if one != Vector2.ZERO:
				ItemArt.draw(root, id, (r.position + (r.size - one) * 0.5).floor(), 1.0, tint)
		"tool":
			if stations.tools != null:
				stations.tools.draw_named(root, "belt_%s_%s" % [str(rec["make"]), id], r, tint)
		_:
			ItemArt.draw_small(root, id, r, tint)      # (for "bars": the piece to be broken down)


## The same, twice as big, in the middle of a card: its centre at `mid`. (A weapon part too tall for that is half as big
## again, or a big bow's limbs as they are.)
func draw_made_big(key: String, mid: Vector2) -> void:
	if str(stations.recipe(key).get("gives", "")) == "part":
		Crafted.part(root, str(stations.recipe(key)["id"]), mid - Vector2(0, 2), 2.0, 48.0)
		return
	if str(stations.recipe(key).get("gives", "")) == "station" and _better_picture(str(stations.recipe(key)["id"]), mid):
		return
	root.draw_set_transform(mid, 0.0, Vector2(2, 2))
	draw_made(key, Rect2(-20, -20, 40, 40))
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	shelf.glint(root, mid)


## How much taller than the others' a card's picture is (a better station's: it is as it will stand there).
func picture_more(key: String) -> float:
	var its := _picture_of(key.trim_prefix(Steps.UP)) if key.begins_with(Steps.UP) else []
	return maxf(float(its[1][3]) - 44.0, 0.0) if not its.is_empty() else 0.0


## [its sheet, where on it] of a better station's picture, [] if it has none.
func _picture_of(id: String) -> Array:
	var box: Array = Art.json("highlands/painted/stations2.json").get(id, {}).get("rect", [])
	if box.size() == 4:
		return [Art.texture("highlands/painted/stations2.png"), box]
	var tex := Art.texture("build/%s.png" % id) if Steps.step_of(id) > 1 else null
	return [tex, [0, 0, tex.get_width(), tex.get_height()]] if tex != null else []


func _better_picture(id: String, mid: Vector2) -> bool:
	var its := _picture_of(id)
	if its.is_empty():
		return false
	var box: Array = its[1]
	var size := Vector2(float(box[2]), float(box[3]))
	root.draw_texture_rect_region(its[0], Rect2((mid - size * 0.5).floor(), size), Rect2(Vector2(float(box[0]), float(box[1])), size))
	return true


## The names on this station's tabs.
func page_names() -> Array:
	# (A station may name a page its own way: "workbench:" is the workbench's first page. Base building.)
	return pages().map(func(p): return str(stations.PAGE_NAMES.get(kind + ":" + str(p), stations.PAGE_NAMES.get(str(p), p))))


func _draw_screen() -> void:
	if not is_open or stations == null:
		return
	var pad := Crafted.on_pad(stations.players, who)
	var made := keys()
	row = clampi(row, 0, maxi(made.size() - 1, 0))
	_scroll()
	Crafted.backdrop(root)

	# The pages' tabs, then the board over their feet.
	var board := board_rect()
	tab_rects = []
	if pages().size() > 1:
		var got := Crafted.tabs(root, board.position.x + 14.0, board.position.y + 4.0, page_names(), page, pad, true, board.size.x - 22.0)
		for n in got.size():
			tab_rects.append([got[n], n])
	Crafted.piece(root, str(BOARDS.get(kind, "board_anvil")), board)
	var plate := Rect2(board.position + Vector2(10, 9), Vector2(Crafted.plate_width(title()), 20))
	Crafted.plate(root, plate, title())
	Plain.text(root, Vector2(plate.end.x + 8.0, plate.position.y + 3.0), _what(), "text", Crafted.PALE)
	Crafted.whose(root, Vector2(board.position.x + 12.0, plate.position.y + 4.0), stations.players, who, board.size.x - 24.0, HORIZONTAL_ALIGNMENT_RIGHT)

	# The slips.
	rects = []
	for k in range(top * COLS, mini((top + ROWS) * COLS, cells())):
		if k < made.size():
			rects.append([slip_rect(k), k])
			_draw_slip(str(made[k]), slip_rect(k), k == row, shelf.at < 0)
		else:
			_draw_more(slip_rect(k))
	if top > 0:
		Crafted.mark(root, "more_above", Vector2(board.end.x - 10.0, SLIP_AT.y + 2.0))
	if top + ROWS < lines_all():
		Crafted.mark(root, "more_below", Vector2(board.end.x - 10.0, SLIP_AT.y + PITCH.y * float(lines_shown()) - 10.0))
	shelf.draw(root, Vector2(SLIP_AT.x, SLIP_AT.y + PITCH.y * float(lines_shown()) + 2.0))
	if not made.is_empty():
		_draw_tag(str(made[row]))

	# The foot: what the buttons do (the mouse can click them).
	foot = Plain.foot(root, FOOT, prompts(pad))


func title() -> String:
	return str(stations.NAMES.get(kind, kind)) if step_here() < 2 else str(stations._step_name(stations.id_at(place)))


## What the station does, beside its name. A better one's longer name leaves no room for it ("Hollowoak brewing stand").
func _what() -> String:
	var said := str(stations.WHAT.get(kind, "")) if step_here() < 2 else ""
	return said.left(1).to_upper() + said.substr(1)


## The foot's buttons, "leave" the last.
func prompts(pad: bool) -> Array:
	var out: Array = []
	if not keys().is_empty():
		out.append(["pad_a" if pad else "e", "make it" if shelf.at < 0 else "put it in"])
	if pad and pages().size() > 1:      # (with a mouse the tabs are clicked; C turns the page too)
		out.append_array([["pad_lb", ""], ["pad_rb", "page"]])
	out.append(["pad_b" if pad else "esc", "leave"])
	return out


## A line in paler ink under a slip's name ("" for none): the smith's say what a part is made from (smith_screen.gd).
func slip_under(_key: String) -> String:
	return ""


## One paper slip: what it makes, its name on two lines at most, and how you stand with it.
func _draw_slip(key: String, r: Rect2, picked: bool, pointed := true) -> void:
	var untaught: bool = stations.locked(who, key) or stations.short_of(key, step_here()) != ""
	r = Crafted.slip(root, r, picked, untaught)
	var better := key.begins_with(Steps.UP)
	var breaking := key.begins_with(stations.BREAK) or better
	var under := slip_under(key)
	var mid := r.position + Vector2(floorf(r.size.x * 0.5), 27.0 if breaking else (24.0 if under == "" else 21.0))
	draw_made(key, Rect2(mid - Vector2(20, 20), Vector2(40, 40)), Color(1, 1, 1, 0.45) if untaught else Color.WHITE)
	if breaking:
		Crafted.ink(root, r.position + Vector2(0, 6), "Better" if better else "Break down", "caps", Crafted.GOOD if better else Crafted.BAD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var said := Crafted.name_lines(slip_name(key), "small", r.size.x - 4.0)
	var foot := 40.0 if under == "" else 36.0
	for n in said.size():
		Crafted.ink(root, r.position + Vector2(0.0, foot + (9.0 if under == "" else 8.0) * float(n)), str(said[n]), "small", Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if under != "":
		Crafted.ink(root, r.position + Vector2(0.0, foot + 8.0 * float(said.size())), under, "small", Crafted.INK2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var mark := mark_of(key)
	Crafted.ink(root, r.position + Vector2(0.0, r.size.y - 15.0), str(mark[0]), "text", mark[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if picked and pointed:
		Crafted.cursor(root, r)


## The dim slip after the last: how many more there are to find.
func _draw_more(r: Rect2) -> void:
	r = Crafted.slip(root, r, false, true)
	var tip := Taught.shows(who, "more_recipes")      # (taught once: then the slip says only how many)
	Crafted.ink(root, r.position + Vector2(0, 14.0 if tip else roundf(r.size.y * 0.5) - 6.0), "%d more" % unseen(), "text", Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var said := Plain.lines("Carry what one needs to see it." if tip else "", "small", r.size.x - 8.0)
	for n in said.size():
		Crafted.ink(root, r.position + Vector2(4.0, 32.0 + 10.0 * float(n)), str(said[n]), "small", Crafted.INK2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)


## A weapon part's numbers for the card (part_stats.gd): on your own weapon, against the part it takes the place of (the
## smith's: the old one). Kept until that weapon changes. {} for anything else.
var _numbers := {}

func numbers_of(key: String) -> Dictionary:
	var r: Dictionary = stations.recipe(key)
	if str(r.get("gives", "")) != "part" or stations.game == null or who >= stations.game.builds.size() or stations.game.builds[who] == null:
		return {}
	var build = stations.game.builds[who]
	var id := str(r["id"])
	var sort := PartStats.sort_of(id)
	var like := str(PartStats.weapon_of(build, sort[1])) if not sort.is_empty() else ""
	if not _numbers.has(key) or _numbers[key][0] != like:
		_numbers[key] = [like, PartStats.of(build, id, str(r.get("from", "")))]
	return _numbers[key][1]


## What the card says under those numbers.
static func against_words(n: Dictionary) -> String:
	if n.get("same", false):
		return "It is on your weapon now."
	var yours := "yours as it is now" if n["old"] else "your %s" % str(n["against"])
	return ("Against %s." if (n["rows"] as Array).any(func(r): return str(r[2]) != "") else "The same as with %s.") % yours


## What the card says of one thing, in lines: {name, sort, about, numbers: [[name, number, change, a gain]], against,
## needs: [[item, want]]}.
func card_of(key: String) -> Dictionary:
	var w := TAG.size.x - TAG_IN * 2.0
	var needs := needs_for(key).duplicate()
	if stations.short_of(key, step_here()) != "":
		needs = {stations.short_of(key, step_here()): 1}.merged(needs)
	if stations.opener(key) != "":      # (what opens it, before what it takes; making it never takes that)
		needs = {stations.opener(key): 1}.merged(needs)
	var n := numbers_of(key)
	return {"numbers": n.get("rows", []), "against": Plain.lines(against_words(n), "small", w) if not n.is_empty() else [],
		"name": Plain.lines(slip_name(key) if not key.begins_with(stations.BREAK) else str(stations.name_of(key)), "bold", w),
		"sort": Plain.lines(sort_of(key), "text", w), "about": Plain.lines(str(stations.text_of(key)), "text", w) + (_more_lines(w) if not shelf.into(key).is_empty() else []), "needs": needs.keys().map(func(k): return [str(k), int(needs[k])]), "lit": lit_for(key)}


## How many smeltings the coal in the fire still lasts, for a thing the fire is needed for (0: it has to be fed first).
func lit_for(key: String) -> int:
	return int(stations.fires.get(place, 0)) if kind == "smelter" and stations.needs_of(key).has("wood") else 0


## What the plants in the heather do besides, for the card.
func _more_lines(w: float) -> Array:
	var out: Array = []
	for said in shelf.says():
		out += Plain.lines(said, "text", w)
	return out


## How far down the card the last of what a thing takes reaches, without what a chest lends (`c`: a card with less on it).
func card_length(key: String, c := card_of(key)) -> float:
	return 70.0 + picture_more(key) + 13.0 * float((c["name"] as Array).size()) + 12.0 * float((c["sort"] as Array).size() + (c["about"] as Array).size()) + 24.0 + 19.0 * float((c["needs"] as Array).size() + (1 if int(c["lit"]) > 0 else 0)) + numbers_length(c)


static func numbers_length(c: Dictionary) -> float:
	var under := (c["against"] as Array).size()
	return 12.0 * float((c["numbers"] as Array).size()) + 10.0 * float(under) + (6.0 if under > 0 else 0.0)


## The card is as tall as the page's longest thing asks, so it does not change as the cursor goes from slip to slip.
var _tall := {}

func tag_height() -> float:
	if shelf.on():
		return TAG_MOST       # (it stays as it is while one heather after another goes in)
	var on := kind + ":" + page_key()
	var n := keys().size()
	var like := "%d %s" % [n, str(stations.game.builds[who].to_save()) if stations.game != null and who < stations.game.builds.size() and stations.game.builds[who] != null else ""]
	if not _tall.has(on) or str(_tall[on][0]) != like:
		var most := 0.0
		var w := TAG.size.x - TAG_IN * 2.0
		for key in keys():
			most = maxf(most, card_length(str(key)) + 7.0 + 36.0)      # (a chest's line, and two lines of news)
			# The most there is to say of it once it is made, all of it out of a chest, without what the thing is (`fits`).
			var bare := card_of(str(key))
			bare["about"] = []
			var needs := needs_for(str(key))
			var told := Plain.lines(_made_words(str(key)), "text", w).size() + (Plain.lines("From the chest: %s." % list_words(needs), "text", w).size() if not needs.is_empty() else 0)
			most = maxf(most, card_length(str(key), bare) + 7.0 * float(needs.size()) + 12.0 + 12.0 * float(told))
		_tall[on] = [like, clampf(ceilf(most), TAG.size.y, TAG_MOST)]
	return float(_tall[on][1])


## Is there room on the card for `news` lines at its foot, with `lent` of what it takes coming out of a chest?
func fits(key: String, news: int, lent := 0, c := card_of(key)) -> bool:
	return card_length(key, c) + 7.0 * float(lent) + (12.0 + 12.0 * float(news) if news > 0 else 7.0) <= tag_height()


func _draw_tag(key: String) -> void:
	var r := Rect2(TAG.position, Vector2(TAG.size.x, tag_height()))
	Crafted.tag(root, r)
	draw_made_big(key, Vector2(floorf(r.get_center().x), r.position.y + 46.0 + floorf(picture_more(key) * 0.5)))
	var x := r.position.x + TAG_IN
	var w := r.size.x - TAG_IN * 2.0
	var y := r.position.y + 70.0 + picture_more(key)
	var c := card_of(key)
	var bag = stations.tools.bag_of(who) if stations.tools != null else null
	var lent: Dictionary = lent_of(key) if bag != null else {}
	var news := _news(key, w)
	if t >= note_until and need_mark(key) != "" and not fits(key, news.size(), lent.size()):
		news = []            # (what you are short of stands in red beside what it takes)
	if not fits(key, news.size(), lent.size()):
		c["about"] = []      # (much to say of what was just made: while it is said, what the thing is gives it its room)
	for said in c["name"]:
		Crafted.ink(root, Vector2(x, y), str(said), "bold", Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, w)
		y += 13.0
	y += 1.0
	for said in c["sort"]:
		Crafted.ink(root, Vector2(x, y), str(said), "text", Crafted.INK2, HORIZONTAL_ALIGNMENT_CENTER, w)
		y += 12.0
	y += 3.0
	for said in c["about"]:
		Crafted.ink(root, Vector2(x, y), str(said))
		y += 12.0
	_draw_numbers(c, Vector2(x, y + 4.0), w)
	y += numbers_length(c) + 5.0
	if not (c["needs"] as Array).is_empty():      # (a Delver's Field Anvil takes nothing)
		Crafted.ink(root, Vector2(x, y), "It takes", "caps", Crafted.INK2)
	y += 13.0

	# What it takes: the thing, its name, how many you have of how many it wants, and what comes out of a chest nearby.
	for need in c["needs"]:
		var item := str(need[0])
		var want := int(need[1])
		var have: int = (stations.have(who, item) if not key.begins_with(stations.BREAK) else bag.count(item)) if bag != null else 0
		Crafted.small(root, ItemArt, item, Rect2(x - 1.0, y - 2.0, 18, 18))
		Crafted.ink(root, Vector2(x + 22.0, y + 1.0), Bag.name_of(item))
		Crafted.ink(root, Vector2(x, y + 1.0), "%d / %d" % [have, want], "text", Crafted.GOOD if have >= want else Crafted.BAD, HORIZONTAL_ALIGNMENT_RIGHT, w)
		if lent.has(item):
			Crafted.mark(root, "from_chest", Vector2(x + 22.0, y + 15.0))
			Crafted.ink(root, Vector2(x + 34.0, y + 12.0), "%d from chest" % int(lent[item]), "text", Crafted.LENT)
			y += 7.0
		y += 19.0
	if int(c["lit"]) > 0:      # (the coal that burns already stands in the fuel's place, and costs nothing)
		Crafted.small(root, ItemArt, stations.COAL, Rect2(x - 1.0, y - 2.0, 18, 18))
		Crafted.ink(root, Vector2(x + 22.0, y + 1.0), "Burning")
		Crafted.ink(root, Vector2(x, y + 1.0), "%d left" % int(c["lit"]), "text", Crafted.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, w)
		y += 19.0

	# At its foot: news of the last press, or why it cannot be made. Above it, if there is room, how many you carry.
	var ny := r.end.y - 12.0 - 12.0 * float(news.size())
	var burn: bool = news.size() > 0 and str(news[0][0]).begins_with("It needs fuel")
	if burn:
		# (No fuel: the wood's own picture stands before the words. The Bible: "first use shows 'needs fuel' with a wood icon".)
		ItemArt.draw_small(root, "wood", Rect2(x - 1.0, ny - 2.0, 18, 18))
	for n in news.size():
		Crafted.ink(root, Vector2(x + (20.0 if burn else 0.0), ny + 12.0 * float(n)), str(news[n][0]), "text", news[n][1])
	var item := carried_kind(key)
	if item != "" and bag != null and y + 14.0 <= ny:
		Crafted.ink(root, Vector2(x, y + 1.0), carried_words(key, bag.count(item)), "text", Crafted.INK2)


## A part's numbers: the name on the left, the number at the right and before it what it changes, green or red.
func _draw_numbers(c: Dictionary, at: Vector2, w: float) -> void:
	var y := at.y
	for n in c["numbers"]:
		Crafted.ink(root, Vector2(at.x, y), str(n[0]))
		var wide := Plain.width(str(n[1]))
		Crafted.ink(root, Vector2(at.x + w - wide, y), str(n[1]))
		if str(n[2]) != "":
			Crafted.ink(root, Vector2(at.x + w - wide - 5.0 - Plain.width(str(n[2])), y), str(n[2]), "text", Crafted.GOOD if n[3] else Crafted.BAD)
		y += 12.0
	for said in c["against"]:
		Crafted.ink(root, Vector2(at.x, y), str(said), "small", Crafted.INK2)
		y += 10.0


## How many of it you carry, said without naming where (version 165: it said "In your satchel", which since 24 December is
## the accessories' bag alone). A piece broken down gives bars: it is those that are counted, so they are named.
func carried_words(key: String, n: int) -> String:
	if not key.begins_with(stations.BREAK):
		return "You carry %d" % n
	return "You carry %d %s%s" % [n, Bag.name_of(carried_kind(key)).to_lower(), "" if n == 1 else "s"]


## What of this thing would be counted in your bag ("" for what is not carried there: a weapon part, a tool, a pack).
func carried_kind(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	match str(r.get("gives", "")):
		"item":
			return shelf.whole(str(r["id"]))
		"bars":
			return str(r["bar"])
	return ""


## The card's news, in lines with their colours: what a press did (green; what came out of a chest in blue), why it did
## nothing, or why this one cannot be made (red).
func _news(key: String, w: float) -> Array:
	var out: Array = []
	if t < note_until and note != "":
		var at := note.find("From the chest:") if not note_bad else -1
		for said in Plain.lines(note if at < 0 else note.left(at).strip_edges(), "text", w):
			out.append([said, Crafted.BAD if note_bad else Crafted.GOOD])
		if at >= 0:
			for said in Plain.lines(note.substr(at), "text", w):
				out.append([said, Crafted.LENT])
		return out
	var why := why_not(key)
	if why == "" or (stations.has_it(who, key) and why == "You have it already."):
		return out      # (its slip says "ready" or "have it")
	var told := Plain.lines(why, "text", w - (20.0 if why.begins_with("It needs fuel") else 0.0))
	if told.size() == 2 and " (" in why:      # (too long for one line, it breaks before "(you have ...)")
		told = [why.get_slice(" (", 0), "(" + why.get_slice(" (", 1)]
	return told.map(func(said): return [said, Crafted.BAD])
