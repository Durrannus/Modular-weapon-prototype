extends CanvasLayer
## Pip's shop: his stock on a panel in the inventory's look (version 97; a list of rows on the forge's plates from
## version 46).
##
## The Game Bible: Pip "buys spare parts for coins, sells tin and copper bars and one rotating tier 1 accessory".
## Since version 70 a healing potion, since version 71 the first piece of scrap armour you have not got, and since
## version 97 the bronze blueprint (folk.gd). There are no spare parts to sell him yet, so the shop has no sell side.
##
## Fix list item 13 (Darren, his notes on version 92): "Pip's shop looks like a shop in other games: a browsable
## stock (a grid or list of what he sells, with the picture, name, price and what it does, and your coins shown),
## buy with one press ... Use the inventory's look so it belongs." So:
##   - The panel is the inventory's (panel.png), with its title in the corner (PIP'S SHOP) and your coins on the right.
##   - Under Pip himself, talking, and what he says, his STOCK is a grid of two columns: each thing is the
##     inventory's slot with its picture (a boss thing with its double gold edge), its name, and its price (amber
##     when you have the coins, faint when you have it or know it already).
##   - The foot is the inventory's foot: the name of the one the cursor is on, what you have of it, and what it does
##     in two lines; under them what the buttons do. A press of A (E, Enter or a click) buys it; news of what that did
##     stands in the name's place for a moment, as in the inventory.
##   - Y (Q) asks him about the Scrap Crown, which was a row of its own; B (Escape) leaves.
## Claude's: the two columns, the order of the stock, the words.
##
## The player who spoke to him has the screen; with two players the other one's controls do nothing here. The game
## stands still while it is open. The rules (what a thing costs, whether you can buy one) are folk.gd's.

signal closed(i: int)

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Trade := preload("res://scripts/highlands/pips_trade.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")

const SCREEN := Vector2(640, 360)
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const PALE := Color("#7fe0c0")
const PLATE := Color("#19142a")
const LINE := Color("#12383e")
const SHADOW := Color(0.06, 0.04, 0.11, 0.9)
const W := 360.0                 # the panel's width
const PAD := 12.0
const SLOT := 24.0               # the inventory's slot
const COLS := 2                  # the stock's columns
const CARD_GAP := 8.0
const CARD_W := (W - PAD * 2.0 - CARD_GAP) / 2.0
const CARD_H := 28.0
const CARD_STEP := 30.0
const CARD_CLOSE := 27.0         # ... and with more than five rows, so that the panel still fits the screen
const STOCK_AT := 92.0           # the STOCK heading, down from the panel's top (Pip and his words are above it)
const ROWS_MOST := 6             # more rows than this scroll, so that the picked thing shows (after Rattlecrown he sells more)
const CARDS_AT := 106.0          # the first row of the stock
const FOOT := 82.0               # the inventory's foot: what the cursor is on, and what the buttons do
const NOTE_TIME := 2.5
const BARS := ["tin_bar", "copper_bar"]
const SIPS := ["potion"]         # version 70: the healing potion, after the bars
const FACE_W := 60.0             # Pip's room beside his words

var folk                         # scripts/highlands/folk.gd
var who := 0                     # the player who has the screen
var is_open := false
var top := 0                     # the first row of his stock that shows
var row := 0                     # the thing in his stock the cursor is on (its place in items())
var line := ""                   # what Pip is saying
var note := ""                   # a line of news (what a press did, or why it did nothing)
var note_until := -9.0
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
var rects: Array = []            # for the mouse: [[Rect2, the thing's place]]
var root: Control
var selling := false             # turned to what he buys from you: spare weapon parts (pips_trade.gd)
var sure := ""                   # an epic part pressed once: the second press sells it


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_screen)


## What he sells, first first: the bars, the healing potion, the piece of scrap armour you have not got (version 71),
## his accessory if he has one, and the blueprints you have not bought (version 97).
func items() -> Array:
	if selling:
		return Trade.offers(folk, who).slice(0, Trade.SHOWN)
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


func open(i: int) -> void:
	if folk == null or is_open and not Net.online():
		return
	# (Online this runs on both computers: what he says is worked out on both, whatever is open here; the screen opens
	# on its own player's.)
	var said: String = folk.greeting(i) if folk.has_method("greeting") else folk.SHOP_LINE
	if is_open or Net.away(i):
		return
	who = i
	is_open = true
	selling = false
	sure = ""
	row = 0
	top = 0
	note = ""
	line = said
	opened_at = t
	root.visible = true
	Net.pause(get_tree(), true)
	Sfx.play(self, "click", -10.0, 0.8)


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


func say(text: String, seconds := NOTE_TIME) -> void:
	note = text
	note_until = t + seconds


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
		step(0, -1 if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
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
	Sfx.play(self, "click", -16.0)


## The cursor moves a step in the grid: across the two columns, or up and down its rows (round at the ends).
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
	Sfx.play(self, "click", -16.0)


func close_by_hand() -> void:
	Sfx.play(self, "click", -14.0, 0.7)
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
		Sfx.play(self, "pickup", -8.0, 1.1)
		if folk.said_next != "":
			line = folk.said_next      # (the last thing he wanted sewn: errands.gd)
		if folk.BLUEPRINTS.has(item):
			say("Pip teaches you bronze: the smelter mixes bronze bars now.", 4.0)
		elif Wares.SEWN.has(item):
			say("Pip sews you the %s." % name_of(item), 3.5)
		elif Wares.is_boots(item):
			say("Bought %s for %d coins. Put them on in your inventory." % [Bag.name_of(item), cost], 4.0)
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
		Sfx.play(self, "click", -14.0, 0.7)
		say(why)


## Turns the shop round: from what he sells to what he buys of you, and back.
func turn() -> void:
	if not Trade.open_for(folk, who):
		return
	selling = not selling
	row = 0
	top = 0
	sure = ""
	note_until = -9.0
	Sfx.play(self, "click", -12.0, 1.1)


## Sells him the part the cursor is on. An epic one asks to be pressed twice.
func _sell(item: String) -> void:
	var cost := Trade.price(folk, item)
	if Rarity.of(item) == "epic" and sure != item:
		sure = item
		Sfx.play(self, "click", -14.0, 0.7)
		say("Sell the %s for %d coins? Press again." % [Rarity.name_of(item), cost], 4.0)
		return
	sure = ""
	Net.act(folk, "sell_part", who, [item], func(got): _sold(item, cost, str(got[0]), str(got[1])))


## What came of it: "" or why not, and what he says to it.
func _sold(item: String, cost: int, why: String, said: String) -> void:
	if why != "":
		Sfx.play(self, "click", -14.0, 0.7)
		say(why)
		return
	Sfx.play(self, "pickup", -8.0, 0.9)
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

## The panel, for a stock of this many things.
static func box(n: int) -> Rect2:
	var rows_n := clampi(ceili(float(n) / float(COLS)), 1, ROWS_MOST)
	var h := CARDS_AT + float(rows_n) * step_for(n) + FOOT
	return Rect2(floorf((SCREEN.x - W) * 0.5), floorf((SCREEN.y - h) * 0.5) - 4.0, W, h)


## How far apart its rows are, for a stock of this many things.
static func step_for(n: int) -> float:
	return CARD_STEP if ceili(float(n) / float(COLS)) <= 5 else CARD_CLOSE


## The first row that shows when the cursor is on thing k of n and `was` was the first until now.
static func top_for(k: int, n: int, was: int) -> int:
	var rows_n := ceili(float(n) / float(COLS))
	return clampi(clampi(was, k / COLS - ROWS_MOST + 1, k / COLS), 0, maxi(rows_n - ROWS_MOST, 0))


## Where the stock's thing k of n is drawn, on a panel `r`.
static func card_rect(r: Rect2, k: int, n := 0) -> Rect2:
	var apart := step_for(n)
	return Rect2(r.position.x + PAD + float(k % COLS) * (CARD_W + CARD_GAP), r.position.y + CARDS_AT + float(k / COLS) * apart, CARD_W, minf(CARD_H, apart - 1.0))


## How wide Pip's words may run beside him.
static func line_width() -> float:
	return W - PAD * 2.0 - FACE_W


## How wide the foot's words may run.
static func foot_width() -> float:
	return W - PAD * 2.0


## What a piece of armour is, in the foot: the piece, and how much it guards.
static func armour_text(id: String) -> String:
	return "%s Defence %d." % [Armour.text_of(id), Armour.defence_of(id)]


## What a thing in his stock is called.
func name_of(item: String) -> String:
	if Rarity.is_part(item):
		return Rarity.name_of(item)
	return str(folk.ware_name(item)) if folk != null else Bag.name_of(item)


## What it does, for the foot.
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


## Is it bronze, still locked: no goat-hide rug on his floor and none in the inventory (version 137)?
func locked(item: String) -> bool:
	if folk == null or not folk.BLUEPRINTS.has(item) or have_it(item) or folk.found.has("rug"):
		return false
	return folk.tools == null or folk.tools.bag_of(who).count(folk.RUG) < 1


## The words under its name on its card: its price, or that you have it.
func price_words(item: String) -> String:
	if selling:
		return "%d coins" % Trade.price(folk, item)
	if have_it(item):
		return "you know it" if folk.BLUEPRINTS.has(item) else "you have it"
	if folk.BLUEPRINTS.has(item):
		return "for a goat-hide rug" if locked(item) else ("taught free" if folk.found.has("rug") else "give your rug")
	if Wares.SEWN.has(item):
		return Wares.price_words(item, Bag)
	return "%d coins" % int(folk.price(item))


## What the foot says beside its name: how many you carry of a thing that stacks, else its price.
func state_of(item: String) -> String:
	if selling:
		return "he pays %d coins" % Trade.price(folk, item)
	if have_it(item) or folk.BLUEPRINTS.has(item) or Wares.SEWN.has(item):
		return price_words(item)
	var bag = folk.tools.bag_of(who) if folk != null and folk.tools != null else null
	if bag != null and Bag.stack_of(item) > 1:
		return "%d coins, you have %d" % [int(folk.price(item)), int(bag.count(item))]
	return "%d coins" % int(folk.price(item))


## What the buttons do, for the device of the player who has the screen: the foot's two lines.
func hints() -> Array:
	var pad := false
	if folk != null and who < folk.players.size() and is_instance_valid(folk.players[who]):
		pad = folk.players[who].input.on_pad()
	var does := "sell" if selling else "buy"
	if not Trade.open_for(folk, who):
		return ["A: buy     Y: ask about the Scrap Crown", "Stick or d-pad: choose     B: leave"] if pad \
			else ["E or click: buy     Q: ask about the Scrap Crown", "WASD or arrows: choose     Esc: leave"]
	var other := "see his stock" if selling else "sell him spare parts"
	if pad:
		return ["A: %s     X: %s     Y: ask him" % [does, other], "Stick or d-pad: choose     B: leave"]
	return ["E or click: %s     T: %s     Q: ask him" % [does, other], "WASD or arrows: choose     Esc: leave"]


func _words(f: Font, at: Vector2, text: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(f, at + Vector2(1, 1), text, align, width, size, Color(SHADOW, SHADOW.a * col.a))
	root.draw_string(f, at, text, align, width, size, col)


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


## A thing's picture in the middle of a slot: an accessory's own icon, else its icon or bag picture; a boss thing gets
## its double gold edge.
func draw_ware(item: String, slot: Rect2) -> void:
	if Rarity.is_part(item):
		Rarity.draw_in(root, item, slot.grow(-1.0))
		Rarity.draw_edge(root, slot, item)
	elif Accessories.has(item):
		var icon := Art.texture("accessories/%s_icon.png" % item)
		if icon != null:
			root.draw_texture(icon, (slot.position + (slot.size - icon.get_size()) * 0.5).floor())
	elif Wares.SEWN.has(item):
		ItemArt.draw(root, item, (slot.position + (slot.size - ItemArt.size(item)) * 0.5).floor())
	else:
		ItemArt.draw_small(root, item, slot)
	if Bag.is_boss(item):
		ItemArt.draw_boss_edge(root, slot)


## A small arrow, up (-1) or down (1).
func _arrow(at: Vector2, way: float, col: Color) -> void:
	for i in 3:
		root.draw_rect(Rect2(at.x - float(i), at.y + way * (1.0 - float(i)), 1.0 + 2.0 * float(i), 1.0), col)


func _draw_screen() -> void:
	if not is_open or folk == null:
		return
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	rects = []
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.72))
	var sold := items()
	row = clampi(row, 0, maxi(sold.size() - 1, 0))
	var r := box(sold.size())
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, PLATE)
	var x := r.position.x + PAD
	var y := r.position.y
	var w := r.size.x - PAD * 2.0

	# The title, as the inventory's; your coins at the right.
	root.draw_string(silk, Vector2(x + 1.0, y + 17.0), "PIP'S SHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
	if folk.players.size() > 1:
		var tw := silk.get_string_size("PIP'S SHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		_words(silk, Vector2(x + tw + 10.0, y + 17.0), "PLAYER %d" % (who + 1), 8, Art.PLAYER_COLORS[who % Art.PLAYER_COLORS.size()])
	var purse = folk.loot.purses[who]
	var coins := str(int(purse.coins))
	var cw := silk.get_string_size(coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var cx := x + w - cw
	_words(silk, Vector2(cx, y + 17.0), coins, 8, AMBER)
	ItemArt.draw(root, "hud_coin", Vector2(cx - 15.0, y + 7.0))
	_words(pix, Vector2(cx - 15.0 - 4.0 - pix.get_string_size("Your coins", HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x, y + 16.0), "Your coins", Art.TEXT_SIZE, DIM)

	# Pip himself, twice the size he is on the land, talking; and what he says.
	var actor = folk.pip_actor
	if actor != null and actor.sheet != null and (actor.strips as Dictionary).has("talk"):
		var s: Dictionary = actor.strips["talk"]
		var strip: Array = s["box"]
		var n := maxi(int(s.get("frames", 1)), 1)
		var fw := float(strip[2]) / float(n)
		var k := int(t * float(s.get("fps", 5))) % n
		# The old 32 px cell twice its size; the new look's 64 px cell (version 132) one to one, the same room.
		var up := 64.0 / float(strip[3])
		root.draw_texture_rect_region(actor.sheet, Rect2(x - 8.0, y + 22.0, fw * up, float(strip[3]) * up), Rect2(float(strip[0]) + fw * float(k), float(strip[1]), fw, float(strip[3])))
	top = top_for(row, sold.size(), top)
	var said := lines_of(pix, "\"" + line + "\"", Art.TEXT_SIZE, line_width())
	for m in mini(said.size(), 4):
		_words(pix, Vector2(x + FACE_W, y + 40.0 + 12.0 * float(m)), str(said[m]), Art.TEXT_SIZE, INK)

	# His stock: the inventory's slots with their pictures, names and prices, two to a row.
	var over := "YOUR SPARE PARTS" if selling else "STOCK"
	if selling and Trade.offers(folk, who).size() > sold.size():
		over += "  (%d MORE)" % (Trade.offers(folk, who).size() - sold.size())
	root.draw_string(silk, Vector2(x, y + STOCK_AT + 9.0), over, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
	if selling and sold.is_empty():
		_words(pix, Vector2(x, y + CARDS_AT + 14.0), "He buys weapon parts you find and do not use. You have none to spare.", Art.TEXT_SIZE, DIM)
	var hw := ceilf(silk.get_string_size(over, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	var rows_n := ceili(float(sold.size()) / float(COLS))
	var more := rows_n > ROWS_MOST
	root.draw_rect(Rect2(x + hw + 4.0, y + STOCK_AT + 6.0, w - hw - (28.0 if more else 4.0), 1.0), LINE)
	if more:
		# There is more above or below: two small arrows at the end of the line, bright on the side where it goes on.
		_arrow(Vector2(x + w - 15.0, y + STOCK_AT + 6.0), -1.0, AMBER if top > 0 else FAINT)
		_arrow(Vector2(x + w - 5.0, y + STOCK_AT + 6.0), 1.0, AMBER if top + ROWS_MOST < rows_n else FAINT)
	for k in range(top * COLS, mini((top + ROWS_MOST) * COLS, sold.size())):
		var item := str(sold[k])
		var card := card_rect(r, k - top * COLS, sold.size())
		var on := k == row
		rects.append([card, k])
		if not Plain.row(root, card, on):
			root.draw_rect(card, AMBER if on else FAINT, false, 1.0)
		var slot := Rect2(card.position + Vector2(2, floorf((card.size.y - SLOT) * 0.5)), Vector2(SLOT, SLOT))
		if ItemArt.draw(root, "slot", slot.position) == Vector2.ZERO:
			Art.draw_nine(root, "swing/ui/well.png", slot, 3)
		draw_ware(item, slot)
		var shut := locked(item)
		if shut:
			root.draw_rect(slot.grow(-2.0), Color(0.06, 0.05, 0.1, 0.55))      # greyed out and locked until the rug (the Bible)
		var nx := slot.end.x + 6.0
		var room := card.end.x - nx - 4.0
		var name := name_of(item).to_upper()
		if silk.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= room:
			_words(silk, Vector2(nx, card.position.y + (12.0 if card.size.y >= CARD_H else 11.0)), name, 8, AMBER if on else INK)
		else:
			_words(pix, Vector2(nx, card.position.y + (12.0 if card.size.y >= CARD_H else 11.0)), name_of(item), Art.TEXT_SIZE, AMBER if on else INK)
		var dear := not selling and int(folk.price(item)) > int(purse.coins)
		if Wares.SEWN.has(item):
			dear = Wares.lacks(folk.tools.bag_of(who), item) != ""
		var known := have_it(item)
		_words(pix, Vector2(nx, card.end.y - 4.0), price_words(item), Art.TEXT_SIZE, FAINT if known or shut else (DIM if dear else AMBER))
		if on:
			var arrow := Art.texture("swing/ui/cursor.png")
			if arrow != null:
				root.draw_texture(arrow, Vector2(card.end.x - 10.0 - (1.0 if fmod(t, 0.8) < 0.4 else 0.0), card.position.y + 10.0))

	# The foot, as the inventory's: the one the cursor is on, what it does, and what the buttons do.
	var fy := r.end.y - FOOT + 8.0
	root.draw_rect(Rect2(x, fy - 1.0, w, 1.0), Color(FAINT, 0.6))
	if not sold.is_empty():
		var item := str(sold[row])
		var name := name_of(item).to_upper()
		root.draw_string(silk, Vector2(x, fy + 14.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
		var nw := silk.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		root.draw_string(silk, Vector2(x + nw + 10.0, fy + 14.0), state_of(item).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
		var does := lines_of(pix, text_of(item), Art.TEXT_SIZE, w)
		for m in mini(does.size(), 2):
			root.draw_string(pix, Vector2(x, fy + 29.0 + 11.0 * float(m)), str(does[m]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, INK)
	if t < note_until and note != "":
		root.draw_rect(Rect2(x - 2.0, fy + 4.0, w + 4.0, 13.0), PLATE)
		root.draw_string(pix, Vector2(x, fy + 14.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, AMBER)
	var told := hints()
	root.draw_string(pix, Vector2(x, r.end.y - 17.0), str(told[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)
	root.draw_string(pix, Vector2(x, r.end.y - 6.0), str(told[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)
