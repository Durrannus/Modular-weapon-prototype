extends CanvasLayer
## Pip's shop: his counter, with what he sells laid on a cloth (its look since version 160; a panel in the inventory's
## look from version 97, a list of rows on the forge's plates from version 46).
##
## The Game Bible: Pip "buys spare parts for coins, sells tin and copper bars and one rotating tier 1 accessory".
## Since version 70 a healing potion, since version 71 the first piece of scrap armour you have not got, since version
## 97 the bronze blueprint (folk.gd), and he buys spare parts (pips_trade.gd).
##
## Fix list item 13 (Darren, his notes on version 92): "a browsable stock (a grid or list of what he sells, with the
## picture, name, price and what it does, and your coins shown), buy with one press". Version 160 (Darren, 23 December:
## "Same with the forge and like the forge menus and everything like that. I want them redone"; 24 December: "But put
## them in"; the pictures are stand-ins, scripts/ui/crafted.gd):
##   - Pip in his frame, and what he says on the sheet beside him.
##   - His counter under them: two tabs on its cloth, HE SELLS and HE BUYS, your coins, and his wares as paper slips four
##     to a row, each with a price tag on a string (a price in things is their pictures). More than two rows scroll.
##   - On the right the picked one's card: its picture, what it does, what it costs against what you have (green when
##     you have enough, red when short), and news of the last press.
##   - A (E, Enter or a click) buys or sells; X (T, or a click on a tab) turns him round; Y (Q) asks him about the Scrap
##     Crown; B (Escape) leaves: the buttons are what they were.
## Claude's: the order of the stock, the words.
##
## The player who spoke to him has the screen; with two players the other one's controls do nothing here. The game
## stands still while it is open. The rules (what a thing costs, whether you can buy one) are folk.gd's.

signal closed(i: int)

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Turns := preload("res://scripts/ui/turns.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Trade := preload("res://scripts/highlands/pips_trade.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const GangRow := preload("res://scripts/ui/gang_row.gd")

const SCREEN := Vector2(640, 360)
const COLS := 4                  # his wares: four slips to a row ...
const ROWS_MOST := 2             # ... and two rows; more scroll, so that the picked thing shows
## Where things are, in dots (the menus thread's kit).
const FRAME := Rect2(28, 22, 80, 80)             # Pip's portrait, in its frame (8 dots of wood round it)
const SPEECH := Rect2(116, 30, 484, 82)          # what he says
const SAYS_IN := 18.0                            # its words, in from its sides
const COUNTER := Rect2(24, 124, 592, 208)
const CLOTH := Rect2(40, 150, 380, 174)
const WARE_AT := Vector2(52, 162)
const WARE := Vector2(84, 72)
const PITCH := Vector2(92, 80)
const CARD := Rect2(432, 120, 176, 206)
const CARD_IN := 12.0
const FOOT := Vector2(22, 335)                   # the buttons' row (over the version's corner)
const NOTE_TIME := 2.5
const BARS := ["tin_bar", "copper_bar"]
const SIPS := ["potion"]         # version 70: the healing potion, after the bars

var folk                         # scripts/highlands/folk.gd
var who := 0                     # the player who has the screen
var is_open := false
var top := 0                     # the first row of his wares that shows
var row := 0                     # the thing in his stock the cursor is on (its place in items())
var line := ""                   # what Pip is saying
var note := ""                   # a line of news (what a press did, or why it did nothing)
var note_until := -9.0
var note_bad := false            # the news is why nothing happened (red)
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
var rects: Array = []            # for the mouse: [[Rect2, the thing's place]]
var tab_rects: Array = []        # ... HE SELLS and HE BUYS
var foot: Array = []             # ... and the foot's buttons (Plain.foot)
var root: Control
var page := 0                    # which of the counter's tabs is up
var selling: bool:               # turned to what he buys from you: spare weapon parts (pips_trade.gd)
	get:
		return turned()
var sure := ""                   # an epic part pressed once: the second press sells it
var keeper := "Pip"              # whose shop it is (the herbalist's: scripts/forest/herb_shop.gd) ...
var nothing := "He buys weapon parts you find and do not use. You have none to spare."
var signs := ["He sells", "He buys"]         # ... and what the two tabs of the counter say


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_screen)


## Does whoever keeps this shop buy of player `who`, too?
func buys() -> bool:
	return Trade.open_for(folk, who)


## Is the counter turned to what he buys of you?
func turned() -> bool:
	return page == 1 and buys()


## The counter's tabs (the herbalist's are plants and seeds: herb_shop.gd).
func pages() -> Array:
	return signs if buys() else signs.slice(0, 1)


## What he would buy of player `who`, and what he pays for one.
func offers() -> Array:
	return Trade.offers(folk, who)


func pays(item: String) -> int:
	return Trade.price(folk, item)


## What he sells, first first: the bars, the healing potion, the piece of scrap armour you have not got (version 71),
## his accessory if he has one, and the blueprints you have not bought (version 97).
func items() -> Array:
	if selling:
		return offers().slice(0, Trade.SHOWN)
	var out: Array = BARS.duplicate() + SIPS
	var piece: String = folk.armour_for(who) if folk != null and folk.has_method("armour_for") else ""
	if piece != "":
		out.append(piece)
	var ware: String = folk.ware() if folk != null else ""
	if ware != "":
		out.append(ware)
	if folk != null and folk.has_method("second_ware") and folk.second_ware() != "":
		out.append(folk.second_ware())        # (once Rattlecrown has been beaten)
	if folk != null and folk.has_method("shovel_for") and folk.shovel_for(who):
		out.append("shovel")
	if folk != null and folk.has_method("ware"):
		out += Wares.offered(folk, who)      # (hide packs, boots, bottles: getting around)
	if folk != null and folk.has_method("blueprints_for"):
		out += folk.blueprints_for(who)
	return out


func open(i: int, on := 0) -> void:
	if folk == null or is_open and not Net.online():
		return
	# (Online this runs on both computers: what he says is worked out on both, whatever is open here; the screen opens
	# on its own player's.)
	var said: String = folk.greeting(i) if folk.has_method("greeting") else folk.SHOP_LINE
	if folk.has_method("gifts_shown"):
		folk.gifts_shown(i)
	if is_open or Net.away(i):
		return
	who = i
	is_open = true
	page = clampi(on, 0, pages().size() - 1)
	sure = ""
	row = 0
	top = 0
	note = ""
	line = said
	opened_at = t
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


func say(text: String, seconds := NOTE_TIME, bad := false) -> void:
	note = text
	note_until = t + seconds
	note_bad = bad


## Does this press belong to the player who has the screen? (One player has every device.)
func _mine(event: InputEvent) -> bool:
	var players: Array = folk.players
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
		var hit := _under_mouse()
		if hit >= 0 and hit != row:
			row = hit
			note_until = -9.0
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
			var d := 1 if jm.axis_value > 0.0 else -1
			if jm.axis == JOY_AXIS_LEFT_X:
				step(d, 0)
			else:
				step(0, d)
		return
	if not event.is_pressed() or event.is_echo() or t - opened_at < 0.15:
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: confirm()
			KEY_Q: ask()
			KEY_T, KEY_TAB: turn()
			KEY_BACKSPACE, KEY_ESCAPE: close_by_hand()
			KEY_W, KEY_UP: step(0, -1)
			KEY_S, KEY_DOWN: step(0, 1)
			KEY_A, KEY_LEFT: step(-1, 0)
			KEY_D, KEY_RIGHT: step(1, 0)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm()
			JOY_BUTTON_Y: ask()
			JOY_BUTTON_X: turn()
			JOY_BUTTON_B: close_by_hand()
			JOY_BUTTON_DPAD_UP: step(0, -1)
			JOY_BUTTON_DPAD_DOWN: step(0, 1)
			JOY_BUTTON_DPAD_LEFT: step(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: step(1, 0)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		wheel(Turns.way(event))
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var m := (root.make_input_local(event) as InputEventMouseButton).position
		for n in tab_rects.size():
			if (tab_rects[n] as Rect2).has_point(m):
				if n != page:
					turn()
				return
		var press := Plain.foot_at(foot, m)
		if not press.is_empty():
			match str(press[1]):
				"e", "pad_a": confirm()
				"q", "pad_y": ask()
				"pad_x": turn()
				"esc", "pad_b": close_by_hand()
			return
		var hit := _under_mouse()
		if hit >= 0:
			row = hit
			confirm()


func _under_mouse() -> int:
	var m := root.get_local_mouse_position()
	for r in rects:
		if (r[0] as Rect2).has_point(m):
			return int(r[1])
	return -1


## The cursor moves to the next thing in his stock (or the one before), round from the last to the first.
func move(d: int) -> void:
	var n := items().size()
	row = posmod(row + d, maxi(n, 1))
	note_until = -9.0
	Sounds.play(self, "ui_move", "click", -16.0)


## The cursor moves a step in the grid: across a row, or up and down the rows (round at the ends).
func step(dx: int, dy: int) -> void:
	var n := items().size()
	if n <= 0:
		return
	var rows_n := ceili(float(n) / float(COLS))
	var c := row % COLS
	var r := row / COLS
	if dx != 0:
		c = posmod(c + dx, COLS)
		if r * COLS + c >= n:
			c = 0 if dx > 0 else (n - 1) % COLS
	if dy != 0:
		r = posmod(r + dy, rows_n)
		if r * COLS + c >= n:
			r = 0 if dy > 0 else (n - 1 - c) / COLS
	row = clampi(r * COLS + c, 0, n - 1)
	note_until = -9.0
	Sounds.play(self, "ui_move", "click", -16.0)


## The mouse wheel (turns.gd): his wares move a line, and the cursor keeps its place on the cloth.
func wheel(by: int) -> void:
	var n := items().size()
	var to := Turns.top(top, by, ROWS_MOST, ceili(float(n) / float(COLS)))
	if to == top:
		return
	row = clampi(row + (to - top) * COLS, 0, maxi(n - 1, 0))
	top = to
	note_until = -9.0
	Sounds.play(self, "ui_move", "click", -16.0)


func close_by_hand() -> void:
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)
	close()


## Buys the thing the cursor is on: one press, one of it.
func confirm() -> void:
	var sold := items()
	if sold.is_empty():
		return
	row = clampi(row, 0, sold.size() - 1)
	var item := str(sold[row])
	if selling:
		_sell(item)
		return
	var cost := int(folk.price(item))
	Net.act(folk, "buy", who, [item], func(why): _bought(item, cost, str(why)))


## What came of it ("" it is bought, else why not).
func _bought(item: String, cost: int, why: String) -> void:
	if why == "":
		Sounds.play(self, "ui_coins", "pickup", -8.0, 1.1)
		if folk.said_next != "":
			line = folk.said_next      # (the last thing he wanted sewn: errands.gd)
		if folk.BLUEPRINTS.has(item):
			say("Pip teaches you bronze: the smelter mixes bronze bars now.", 4.0)
		elif Wares.SEWN.has(item):
			say("Pip sews you the %s." % name_of(item), 3.5)
		elif Wares.is_boots(item):
			say("Bought %s for %d coins." % [Bag.name_of(item), cost], 4.0)
		elif item == Wares.SeedBag.ID:
			say(Wares.SeedBag.bought_words(folk, who), 4.0)
		elif item == "cache_map":
			say("Pip scratches a cross on your map.", 4.0)
		elif Accessories.has(item):
			say("Bought the %s for %d coins." % [Bag.name_of(item), cost], 3.5)
		elif Armour.has(item):
			say("Bought the %s for %d coins." % [Armour.name_of(item).to_lower(), cost], 3.5)
		else:
			say("Bought %s %s for %d coins." % ["an" if Bag.name_of(item).left(1) in "AEIOU" else "a", Bag.name_of(item).to_lower(), cost])
		row = clampi(row, 0, maxi(items().size() - 1, 0))      # (a piece of armour or a blueprint leaves his stock)
	elif why == folk.RUG_LINE:
		# Bronze without a goat-hide rug (version 137): he says so himself, spoken.
		line = why
		note = ""
		note_until = -9.0
	else:
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		say(why, NOTE_TIME, true)


## Turns the shop round: from what he sells to what he buys of you, and back.
func turn() -> void:
	if pages().size() < 2:
		return
	page = (page + 1) % pages().size()
	row = 0
	top = 0
	sure = ""
	note_until = -9.0
	Sounds.play(self, "ui_page", "click", -12.0, 1.1)


## Sells him the part the cursor is on. An epic one asks to be pressed twice.
func _sell(item: String) -> void:
	var cost := Trade.price(folk, item)
	if Rarity.of(item) == "epic" and sure != item:
		sure = item
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		say("Sell the %s for %d coins? Press %s again." % [Rarity.name_of(item), cost, "A" if Crafted.on_pad(folk.players, who) else "E"], 4.0)
		return
	sure = ""
	Net.act(folk, "sell_part", who, [item], func(got): _sold(item, cost, str(got[0]), str(got[1])))


## What came of it: "" or why not, and what he says to it.
func _sold(item: String, cost: int, why: String, said: String) -> void:
	if why != "":
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		say(why, NOTE_TIME, true)
		return
	Sounds.play(self, "ui_coins", "pickup", -8.0, 0.9)
	say("Sold the %s for %d coins." % [Rarity.name_of(item), cost], 3.0)
	if said != "":
		line = said
	row = clampi(row, 0, maxi(items().size() - 1, 0))


## Asks him about the Scrap Crown: where the pieces you lack are, or what to do with them and the horn. Asked again, he
## says what else he would like (errands.gd).
func ask() -> void:
	Net.act(folk, "asked", who, [], func(said): _said(str(said)))


func _said(words: String) -> void:
	line = words
	note = ""
	note_until = -9.0
	Sfx.play(self, "talk", -10.0, 0.9)


# --- What it shows --------------------------------------------------------------------------

## The first row that shows when the cursor is on thing k of n and `was` was the first until now.
static func top_for(k: int, n: int, was: int) -> int:
	var rows_n := ceili(float(n) / float(COLS))
	return clampi(clampi(was, k / COLS - ROWS_MOST + 1, k / COLS), 0, maxi(rows_n - ROWS_MOST, 0))


## Where the k-th slip that shows lies.
static func ware_rect(k: int) -> Rect2:
	return Rect2(WARE_AT + Vector2(float(k % COLS) * PITCH.x, float(k / COLS) * PITCH.y), WARE)


## How wide Pip's words may run beside him (three lines of them).
static func line_width() -> float:
	return SPEECH.size.x - SAYS_IN * 2.0


## How wide the card's words may run.
static func card_width() -> float:
	return CARD.size.x - CARD_IN * 2.0


## What a thing in his stock is called.
func name_of(item: String) -> String:
	if Rarity.is_part(item):
		return Rarity.name_of(item)
	return str(folk.ware_name(item)) if folk != null else Bag.name_of(item)


## What it does, for the card.
func text_of(item: String) -> String:
	if Rarity.is_part(item):
		return Rarity.text_of(item)
	if Accessories.has(item):
		return Accessories.text_of(item)
	return str(folk.ware_text(item)) if folk != null else Bag.text_of(item)


## Do you have it already, so that he would not sell you another (an accessory, a piece of armour, a blueprint)?
func have_it(item: String) -> bool:
	if folk == null:
		return false
	if folk.BLUEPRINTS.has(item):
		return folk.loot.knows(who, str(folk.BLUEPRINTS[item]["learn"]))
	if Accessories.has(item):
		return folk.loot.owns(who, item)
	if Wares.has(item):
		return Wares.owns(folk, who, item)
	if Armour.has(item):
		return folk.game != null and "gear" in folk.game and folk.game.gear != null and folk.game.gear.owns_piece(who, item)
	return false


## THE GIFT A THING WAITS FOR (31 December 2026; Darren: "make the recipe in shops clearly shown so it's like a wee objective"), "" if it
## waits for none or you carry it. Any keeper's: his GIFTS say which. What the gift is made of, and where, is stations.gd's to say.
func gift_of(item: String) -> String:
	return str(_waits_for(item)["gift"]) if locked(item) else ""


## Its line of the keeper's GIFTS, {} once he has had it (and for all that waits for none).
func _waits_for(item: String) -> Dictionary:
	var gift: Dictionary = folk.GIFTS.get(item, {}) if folk != null else {}
	return {} if gift.is_empty() or have_it(item) or folk.found.has(str(gift["given"])) else gift


## What the gift is made of: [[thing, how many you have, how many it takes], ...], counted as a station counts (the chests nearby, too).
func gift_needs(gift: String) -> Array:
	var stations = folk.game.stations if folk.game != null and "stations" in folk.game else null
	if stations == null:
		return []
	var needs: Dictionary = stations.needs_of(gift)
	return needs.keys().map(func(m): return [str(m), stations.have(who, str(m)), int(needs[m])])


## Where the gift is made, or how it is come by: under its name on the card.
func made_at(gift: String) -> String:
	return str(folk.game.stations.made_at(gift))


## Does it wait for a gift he has not had, and you don't carry (Pip's bronze, version 137)?
func locked(item: String) -> bool:
	var gift := _waits_for(item)
	return not gift.is_empty() and (folk.tools == null or folk.tools.bag_of(who).count(str(gift["gift"])) < 1)


## Does Pip tell how the two goblin gangs feel about you (gang_row.gd)?
func gangs() -> bool:
	return keeper == "Pip" and folk.game != null and "split" in folk.game and folk.game.split != null and folk.game.split.on


## The words of its price: what it costs, or that you have it.
func price_words(item: String) -> String:
	if selling:
		return "%d coin%s" % [pays(item), "" if pays(item) == 1 else "s"]
	if have_it(item):
		return "you know it" if folk.BLUEPRINTS.has(item) else "you have it"
	var gift := _waits_for(item)
	if not gift.is_empty():
		return "for a %s" % name_of(str(gift["gift"])).to_lower() if locked(item) else str(gift["give"])
	if folk.BLUEPRINTS.has(item):
		return "taught free"
	if Wares.SEWN.has(item):
		return Wares.price_words(item, Bag)
	return "%d coins" % int(folk.price(item))


## The foot's buttons, for the device of the player who has the screen; "leave" the last.
func prompts() -> Array:
	var pad := Crafted.on_pad(folk.players, who) if folk != null else false
	var out: Array = []
	if not items().is_empty():
		out.append(["pad_a" if pad else "e", "sell" if selling else "buy"])
	if pad and pages().size() > 1:        # (with a mouse his two tabs are clicked; T and Tab turn him too)
		out.append(["pad_x", turn_words()])
	out.append(["pad_y" if pad else "q", "ask him" if buys() else "ask about the Scrap Crown"])
	out.append(["pad_b" if pad else "esc", "leave"])
	return out


## What the button that turns the counter round is called.
func turn_words() -> String:
	return "see his stock" if selling else "sell him spare parts"


## Words broken into lines no wider than `width`.
static func lines_of(f: Font, text: String, size: int, width: float) -> Array:
	var lines: Array = []
	var now := ""
	for word in text.split(" ", false):
		var longer := word if now == "" else now + " " + word
		if now != "" and f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			lines.append(now)
			now = word
		else:
			now = longer
	if now != "":
		lines.append(now)
	return lines


## A thing's picture in the middle of `r`: an accessory's own icon, else its icon or bag picture.
func draw_ware(item: String, r: Rect2, tint := Color.WHITE) -> void:
	if Rarity.is_part(item):
		Crafted.part(root, Rarity.part_of(item), r.get_center(), 1.0, 0.0, tint)
	elif Accessories.has(item):
		var icon := ItemArt.trinket(item)
		Rarity.draw_glow(root, item, r.get_center(), tint.a)
		if icon != null:
			root.draw_texture(icon, (r.position + (r.size - icon.get_size()) * 0.5).floor(), tint)
	elif Wares.SEWN.has(item):
		ItemArt.draw(root, item, (r.position + (r.size - ItemArt.size(item)) * 0.5).floor(), 1.0, tint)
	else:
		ItemArt.draw_small(root, item, r, tint)


## What a thing's name is written in on paper: a weapon part's rarity, an accessory's rose, ink for the rest.
func name_ink(item: String) -> Color:
	return Crafted.PAPER.get(Rarity.of(item), Crafted.INK) if Rarity.is_part(item) or Accessories.has(item) else Crafted.INK


## A price in things, for the tag's pictures: [[thing, how many], ...] (hides for a pack, the rug for bronze). [] in coins.
func price_things(item: String) -> Array:
	if selling or have_it(item):
		return []
	var gift := _waits_for(item)
	if not gift.is_empty():
		return [[str(gift["gift"]), 1]]
	if Wares.SEWN.has(item):
		var need: Dictionary = Wares.takes(item)
		return need.keys().map(func(m): return [str(m), int(need[m])])
	return []


## Could you pay for it now (always, for what he buys)?
func can_pay(item: String) -> bool:
	if selling:
		return true
	if not _waits_for(item).is_empty():
		return not locked(item)
	if folk.BLUEPRINTS.has(item):
		return true
	if Wares.SEWN.has(item):
		return Wares.lacks(folk.tools.bag_of(who), item) == ""
	return int(folk.price(item)) <= int(folk.loot.purses[who].coins)


func _draw_screen() -> void:
	if not is_open or folk == null:
		return
	rects = []
	tab_rects = []
	var pad := Crafted.on_pad(folk.players, who)
	var sold := items()
	row = clampi(row, 0, maxi(sold.size() - 1, 0))
	top = top_for(row, sold.size(), top)
	Crafted.backdrop(root)

	# Pip in his frame, and what he says on the sheet beside him.
	Crafted.piece(root, "pip_frame", FRAME)
	var face := Art.texture(folk.FACE)
	if face != null:
		root.draw_texture(face, (FRAME.get_center() - face.get_size() * 0.5).floor())
	Crafted.piece(root, "speech", SPEECH)
	Crafted.ink(root, SPEECH.position + Vector2(SAYS_IN, 9), keeper, "caps", Crafted.INK2)
	Crafted.whose(root, SPEECH.position + Vector2(SAYS_IN, 9), folk.players, who, line_width(), HORIZONTAL_ALIGNMENT_RIGHT)
	var said := Plain.lines("\"" + line + "\"", "text", line_width() - (GangRow.W if gangs() else 0.0))
	if gangs() and said.size() <= 4:
		GangRow.draw(root, folk.game.split, Vector2(SPEECH.end.x - GangRow.W - 8.0, SPEECH.position.y + 13.0))
	else:                                  # (he is on about something longer)
		said = Plain.lines("\"" + line + "\"", "text", line_width())
	for m in mini(said.size(), 4):
		Crafted.ink(root, SPEECH.position + Vector2(SAYS_IN, 24.0 + 13.0 * float(m)), str(said[m]))

	# His counter, its cloth and tabs, and your coins.
	Crafted.piece(root, "counter", COUNTER)
	Crafted.piece(root, "cloth", CLOTH)
	tab_rects = Crafted.tabs(root, CLOTH.position.x + 12.0, CLOTH.position.y + 1.0, pages(), page, pad, false)
	var more: int = offers().size() - sold.size() if selling else 0
	if more > 0:        # (he looks at Trade.SHOWN of them at a time)
		Plain.text(root, Vector2(tab_rects[-1].end.x + 10.0, CLOTH.position.y - 15.0), "and %d more" % more, "text", Crafted.PALE2)
	var coins := "%d coin%s" % [int(folk.loot.purses[who].coins), "" if int(folk.loot.purses[who].coins) == 1 else "s"]
	var cw := ceilf(Plain.width(coins))
	Plain.text(root, Vector2(CLOTH.end.x - 4.0 - cw, CLOTH.position.y - 15.0), coins, "text", Crafted.COINS)
	ItemArt.draw(root, "hud_coin", Vector2(CLOTH.end.x - 4.0 - cw - 15.0, CLOTH.position.y - 14.0))

	# What is on the cloth.
	for k in range(top * COLS, mini((top + ROWS_MOST) * COLS, sold.size())):
		var r := ware_rect(k - top * COLS)
		rects.append([r, k])
		_draw_slip(str(sold[k]), r, k == row)
	var mid := WARE_AT.x + (PITCH.x * float(COLS) - 8.0) * 0.5 - 4.0
	if top > 0:
		Crafted.mark(root, "more_above", Vector2(mid, WARE_AT.y - 8.0))
	if (top + ROWS_MOST) * COLS < sold.size():
		Crafted.mark(root, "more_below", Vector2(mid, WARE_AT.y + PITCH.y * float(ROWS_MOST) - 2.0))
	if sold.is_empty():
		var none := Plain.lines(nothing, "text", CLOTH.size.x - 60.0)
		for m in none.size():
			Crafted.ink(root, Vector2(CLOTH.position.x, CLOTH.position.y + 60.0 + 13.0 * float(m)), str(none[m]), "text", Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, CLOTH.size.x)
	if not sold.is_empty():
		_draw_card(str(sold[row]))

	foot = Plain.foot(root, FOOT, prompts())


## One of his wares: its picture, its name on two lines at most, its price on a tag.
func _draw_slip(item: String, r: Rect2, picked: bool) -> void:
	var shut := locked(item)      # (greyed out until the rug: the Bible)
	r = Crafted.slip(root, r, picked, shut or have_it(item))
	var mid := r.position + Vector2(floorf(r.size.x * 0.5), 22.0)
	draw_ware(item, Rect2(mid - Vector2(15, 15), Vector2(30, 30)), Color(1, 1, 1, 0.45) if shut else Color.WHITE)
	var said := Crafted.name_lines(name_of(item), "small", r.size.x - 4.0)
	for n in said.size():
		Crafted.ink(root, r.position + Vector2(0.0, 36.0 + 9.0 * float(n)), str(said[n]), "small", name_ink(item), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Crafted.price_tag(root, r.position + Vector2(floorf(r.size.x * 0.5), 55.0), price_words(item), price_things(item), ItemArt)
	if picked:
		Crafted.cursor(root, r)


## The picked one's card.
func _draw_card(item: String) -> void:
	Crafted.tag(root, CARD)
	var mid := Vector2(floorf(CARD.get_center().x), CARD.position.y + 43.0)
	if Rarity.is_part(item):
		Crafted.part(root, Rarity.part_of(item), mid - Vector2(0, 1), 2.0, 48.0)
	else:
		root.draw_set_transform(mid, 0.0, Vector2(2, 2))
		draw_ware(item, Rect2(-15, -15, 30, 30))
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var x := CARD.position.x + CARD_IN
	var w := card_width()
	var y := CARD.position.y + 66.0
	for said in Plain.lines(name_of(item), "bold", w):
		Crafted.ink(root, Vector2(x, y), str(said), "bold", name_ink(item), HORIZONTAL_ALIGNMENT_CENTER, w)
		y += 13.0
	y += 1.0
	var gift := gift_of(item)
	if gift != "":
		_draw_gift(gift, Vector2(x, y), w)
		_draw_news(w)
		return
	for said in Plain.lines(text_of(item), "text", w):
		Crafted.ink(root, Vector2(x, y), str(said))
		y += 12.0
	y += 3.0
	# What it costs, or what he pays.
	Crafted.ink(root, Vector2(x, y + 2.0), "He pays" if selling else "Costs", "caps", Crafted.INK2)
	var room := w - ceilf(Plain.width("HE PAYS" if selling else "COSTS", "caps")) - 8.0
	for said in Plain.lines(price_words(item).trim_prefix("for "), "text", room):
		Crafted.ink(root, Vector2(x + w - room, y), str(said), "text", Crafted.INK2 if have_it(item) else (Crafted.GOOD if can_pay(item) else Crafted.BAD), HORIZONTAL_ALIGNMENT_RIGHT, room)
		y += 12.0
	if not _draw_news(w) and carries(item) >= 0:
		Crafted.ink(root, Vector2(x, CARD.end.y - 22.0), "You carry %d" % carries(item), "text", Crafted.INK2)


## At the card's foot: news of the last press. False if there is none.
func _draw_news(w: float) -> bool:
	var news: Array = Plain.lines(note, "text", w) if t < note_until and note != "" else []
	var ny := CARD.end.y - 10.0 - 12.0 * float(news.size())
	for n in news.size():
		Crafted.ink(root, Vector2(CARD.position.x + CARD_IN, ny + 12.0 * float(n)), str(news[n]), "text", Crafted.BAD if note_bad else Crafted.GOOD)
	return not news.is_empty()


## The gift it waits for: its picture, its name and where it is made; under it what it takes, each with how many you have of
## how many, ticked once you have them.
func _draw_gift(gift: String, at: Vector2, w: float) -> void:
	Crafted.small(root, ItemArt, gift, Rect2(at.x, at.y + 5.0, 32, 26))
	Crafted.ink(root, at + Vector2(40, 5), name_of(gift), "text")
	Crafted.ink(root, at + Vector2(40, 18), made_at(gift), "caps", Crafted.INK2)
	var y := at.y + 40.0
	for need in gift_needs(gift):
		var all: bool = int(need[1]) >= int(need[2])
		Crafted.small(root, ItemArt, str(need[0]), Rect2(at.x + 7.0, y - 2.0, 18, 18))
		Crafted.ink(root, Vector2(at.x + 40.0, y + 1.0), "%d / %d" % [mini(int(need[1]), int(need[2])), int(need[2])], "text", Crafted.GOOD if all else Crafted.INK)
		if all:
			Crafted.tick(root, Vector2(at.x + w - 14.0, y + 3.0))
		y += 19.0


## How many of a thing that stacks you carry (-1: not such a thing).
func carries(item: String) -> int:
	if selling or have_it(item) or folk.BLUEPRINTS.has(item) or Wares.SEWN.has(item) or item == Wares.SeedBag.ID or Bag.stack_of(item) <= 1 or folk.tools == null:
		return -1
	return int(folk.tools.bag_of(who).count(item))
