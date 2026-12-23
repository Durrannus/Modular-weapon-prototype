extends CanvasLayer
## A crafting station's screen (version 86): the smelter's, the workbench's or the anvil's, on the menu kit's plates
## in Pip's shop's manner.
##
## On the left, what the station makes, one row each, and the way out. On the right, the one under the cursor: its
## picture, what it is, and what it takes from your inventory against what you have (amber when you have enough).
## Enter (A on a controller) makes it. The rules (what each needs, whether you can) are scripts/highlands/stations.gd's.
##
## The player who walked up has the screen; with two players the other one's controls do nothing here. The game stands
## still while it is open.
##
## Version 97: a recipe that waits for one of Pip's blueprints is listed with "learn" (bronze bars at the smelter);
## at the anvil each kind of armour you carry has a row to break it down (stations.gd `keys_for`); and a list longer
## than the plate (the anvil's, with those rows) scrolls, with a small arrow at the end that has more.
##
## Version 103: the anvil has pages, named on tabs under its name (stations.gd `PAGES`): its armour and tools, then the
## weapon parts it makes in every metal, by what they are. A / D, the arrow keys, the d-pad's left and right, the
## stick or the bumpers turn them, and a click on a tab.

signal closed(i: int)

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Armour := preload("res://scripts/highlands/armour.gd")

const SCREEN := Vector2(640, 360)
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const CHEST_INK := Color("#c8a070")   # what comes out of a chest nearby
const AMBER := Color("#ffc850")
const PLATE := Color("#19142a")
const SHADOW := Color(0.06, 0.04, 0.11, 0.9)
const BOX := Rect2(100, 18, 440, 304)
const LIST_W := 200.0         # the list's width; what is under the cursor is on the right of it
const ROWS_AT := 46.0         # the rows' top, down from the plate's
const PAGED_ROWS_AT := 54.0   # ...on a screen with pages (the anvil's, version 103): under its tabs
const TABS_AT := 32.0         # the tabs' top, down from the plate's
const LEAVE := "Leave"
const SOUNDS := {"smelter": "forged", "workbench": "thud", "anvil": "anvil", "brew": "pickup", "smith": "anvil"}

var stations                  # scripts/highlands/stations.gd
var who := 0                  # the player who has the screen
var kind := "smelter"         # whose screen it is
var is_open := false
var row := 0
var note := ""                # a line of news (what a press did, or why it did nothing)
var note_until := -9.0
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
var rects: Array = []         # for the mouse: [[Rect2, row]]
var top := 0                  # a long list (version 97): the first row shown
var page := 0                 # which of the station's pages is shown (version 103: the anvil's)
var tab_rects: Array = []     # for the mouse: [[Rect2, page]]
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


## What this station makes, top row first (its recipes' keys; at the anvil, then a row to break down each kind of
## armour the player carries).
func keys() -> Array:
	return stations.keys_for(kind, who, page_key())


## The station's pages: "" for its own recipes, and at the anvil the weapon parts' pages (version 103).
func pages() -> Array:
	return stations.PAGES.get(kind, [""])


func page_key() -> String:
	var all := pages()
	return str(all[clampi(page, 0, all.size() - 1)])


## Turns to the next page (dir 1) or the one before (-1).
func flip(dir: int) -> void:
	if pages().size() <= 1:
		return
	page = posmod(page + dir, pages().size())
	row = 0
	top = 0
	Sfx.play(self, "click", -12.0, 1.1)


func rows_at() -> float:
	return PAGED_ROWS_AT if pages().size() > 1 else ROWS_AT


## The rows, top first: what it makes, then the way out.
func rows() -> Array:
	var out: Array = []
	for key in keys():
		out.append(stations.name_of(key))
	out.append(LEAVE)
	return out


func open(i: int, which: String) -> void:
	if Net.away(i):
		return                 # (online: it opens on their own computer)
	if is_open or stations == null or not stations.RECIPES.has(which):
		return
	who = i
	kind = which
	is_open = true
	row = 0
	top = 0
	page = 0
	note = ""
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


func say(text: String, seconds := 3.0) -> void:
	note = text
	note_until = t + seconds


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
		var hit := _under_mouse()
		if hit >= 0:
			row = hit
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
			if jm.axis == JOY_AXIS_LEFT_X:
				flip(1 if jm.axis_value > 0.0 else -1)
			else:
				move(1 if jm.axis_value > 0.0 else -1)
		return
	if not event.is_pressed() or event.is_echo() or t - opened_at < 0.15:
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: confirm()
			KEY_BACKSPACE, KEY_ESCAPE: close_by_hand()
			KEY_W, KEY_UP: move(-1)
			KEY_S, KEY_DOWN: move(1)
			KEY_A, KEY_LEFT: flip(-1)
			KEY_D, KEY_RIGHT: flip(1)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm()
			JOY_BUTTON_B: close_by_hand()
			JOY_BUTTON_DPAD_UP: move(-1)
			JOY_BUTTON_DPAD_DOWN: move(1)
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: flip(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: flip(1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var m := (root.make_input_local(event) as InputEventMouseButton).position
		for tr in tab_rects:
			if (tr[0] as Rect2).has_point(m):
				if int(tr[1]) != page:
					flip(int(tr[1]) - page)
				return
		if _under_mouse() >= 0:
			confirm()


func _under_mouse() -> int:
	var m := root.get_local_mouse_position()
	for r in rects:
		if (r[0] as Rect2).has_point(m):
			return int(r[1])
	return -1


func move(dy: int) -> void:
	row = posmod(row + dy, rows().size())
	Sfx.play(self, "click", -16.0)


func close_by_hand() -> void:
	Sfx.play(self, "click", -14.0, 0.7)
	close()


## Makes the one under the cursor (or leaves, on the last row).
func confirm() -> void:
	var made := keys()
	row = clampi(row, 0, made.size())
	if row >= made.size():
		close_by_hand()
		return
	var key := str(made[row])
	var words := _made_words(key)
	var lent: Dictionary = stations.from_chests(who, key)
	Net.act(stations, "make", who, [key], func(why): _answer(key, words, lent, str(why)))


## What came of it ("" it is made, else why not).
func _answer(key: String, words: String, lent: Dictionary, why: String) -> void:
	if why == "":
		if kind == "brew":
			Sounds.say(self, "brew")
		else:
			Sfx.play(self, str(SOUNDS.get(kind, "pickup")), -8.0)
		row = maxi(keys().find(key), 0)      # (a recipe that shows now may have come in above it)
		say(words if lent.is_empty() else words.get_slice(". ", 0).trim_suffix(".") + ". From the chest: %s." % list_words(lent), 3.0)
		row = clampi(row, 0, rows().size() - 1)      # (the last of a piece broken down: its row has gone)
	else:
		Sfx.play(self, "click", -14.0, 0.7)
		say(why, 3.0)


## What a press that made something says.
func _made_words(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	var name: String = stations.name_of(key)
	match str(r.get("gives", "")):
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


## How many of this page's recipes are not shown yet (something they take was never held).
func unseen() -> int:
	return stations.all_keys(kind, who, page_key()).size() - keys().size()


# --- Drawing ------------------------------------------------------------------------------

## How far apart the rows are, for this many: 22, closer with more (the anvil's thirteen). `at`: where they start.
static func row_pitch(n: int, at := ROWS_AT) -> float:
	return clampf(floorf((BOX.size.y - at - 14.0) / float(maxi(n, 1))), 18.0, 22.0)


## How many rows the plate shows at once; a longer list scrolls (version 97).
static func shown_rows(n: int, at := ROWS_AT) -> int:
	return mini(n, floori((BOX.size.y - at - 14.0) / row_pitch(n, at)))


## Keeps the row under the cursor in view.
func _scroll(n: int) -> void:
	var seen := shown_rows(n, rows_at())
	top = clampi(top, 0, maxi(n - seen, 0))
	if row < top:
		top = row
	elif row >= top + seen:
		top = row - seen + 1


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


## What sort of thing a recipe makes, in a few words (under its name on the right).
func sort_of(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"part":
			var place: Array = stations.part_place(id)
			return "%s part: %s" % [str(place[1]).capitalize(), str(place[0])] if place.size() == 2 else "Weapon part"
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
	return "Material"


var _used := {}   # a part's icon: the part of it its picture fills (worked out once)


func _used_of(id: String, tex: Texture2D) -> Rect2:
	if not _used.has(id):
		var img := tex.get_image()
		_used[id] = Rect2(img.get_used_rect()) if img != null else Rect2(Vector2.ZERO, tex.get_size())
	return _used[id]


## A row's mark when you are short of what it takes (version 105, the Overseer's ask): "need 3", what it takes of the
## first thing you have too little of. "" if nothing is short.
func need_mark(key: String) -> String:
	if stations.tools == null or key.begins_with(stations.BREAK):
		return ""
	var needs: Dictionary = stations.needs_of(key)
	for item in needs:
		if stations.have(who, str(item)) < int(needs[item]):
			return "need %d" % int(needs[item])
	return ""


## How wide the well for what a recipe makes is: 34, or wider for a long part's icon (a blade's, version 103).
func well_w(key: String) -> float:
	var rec: Dictionary = stations.recipe(key)
	if str(rec.get("gives", "")) != "part":
		return 34.0
	var tex: Texture2D = stations.part_icon(str(rec.get("id", "")))
	return 34.0 if tex == null else maxf(34.0, tex.get_size().x + 8.0)


## Draws what a recipe makes in the middle of `r`, one art pixel to one pixel.
func draw_made(key: String, r: Rect2) -> void:
	var rec: Dictionary = stations.recipe(key)
	var id := str(rec.get("id", ""))
	match str(rec.get("gives", "")):
		"part":
			# (Its icon whole, in the middle: the new look's icons are all one size, version 121.)
			var tex: Texture2D = stations.part_icon(id)
			if tex != null:
				root.draw_texture(tex, (r.position + (r.size - tex.get_size()) * 0.5).floor())
		"pack", "satchel":
			var one := ItemArt.size(id)
			if one != Vector2.ZERO:
				ItemArt.draw(root, id, (r.position + (r.size - one) * 0.5).floor())
		"tool":
			if stations.tools != null:
				stations.tools.draw_named(root, "belt_%s_%s" % [str(rec["make"]), id], r)
		"bars":
			ItemArt.draw_small(root, id, r)      # (the piece to be broken down)
		_:
			ItemArt.draw_small(root, id, r)


func _draw_screen() -> void:
	if not is_open or stations == null:
		return
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	rects = []
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.72))
	var r := BOX
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, PLATE)
	var x := r.position.x + 16.0
	var y := r.position.y
	var w := r.size.x - 32.0
	_words(silk, Vector2(x, y + 28.0), str(stations.NAMES.get(kind, kind)).to_upper(), 16, AMBER)
	var title_w := silk.get_string_size(str(stations.NAMES.get(kind, kind)).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_words(silk, Vector2(x + title_w + 10.0, y + 28.0), str(stations.WHAT.get(kind, "")).to_upper(), 8, DIM)
	if stations.players.size() > 1:
		_words(silk, Vector2(x, y + 16.0), "PLAYER %d" % (who + 1), 8, Art.PLAYER_COLORS[who % Art.PLAYER_COLORS.size()], w, HORIZONTAL_ALIGNMENT_RIGHT)

	# The pages' tabs (the anvil's, version 103).
	tab_rects = []
	if pages().size() > 1:
		var tx := x
		for n in pages().size():
			# (A station may name a page its own way: "workbench:" is the workbench's first page. Base building.)
			var label := str(stations.PAGE_NAMES.get(kind + ":" + str(pages()[n]), stations.PAGE_NAMES.get(str(pages()[n]), pages()[n]))).to_upper()
			var tw := silk.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 12.0
			var tr := Rect2(tx, y + TABS_AT, tw, 15.0)
			tab_rects.append([tr, n])
			var on := n == page
			if not Plain.row(root, tr, on):
				root.draw_rect(tr, AMBER if on else FAINT, false, 1.0)
			_words(silk, Vector2(tr.position.x + 6.0, tr.position.y + 11.0), label, 8, AMBER if on else DIM)
			tx += tw + 3.0

	# The list.
	var made := keys()
	var all := rows()
	var at := rows_at()
	row = clampi(row, 0, all.size() - 1)
	var pitch := row_pitch(all.size(), at)
	_scroll(all.size())
	var seen := shown_rows(all.size(), at)
	for k in range(top, top + seen):
		var rr := Rect2(x, y + at + float(k - top) * pitch, LIST_W, pitch - 3.0)
		var on := k == row
		rects.append([rr, k])
		if not Plain.row(root, rr, on):
			root.draw_rect(rr, AMBER if on else FAINT, false, 1.0)
		var tx := rr.position.x + 7.0
		if on:
			var arrow := Art.texture("swing/ui/cursor.png")
			if arrow != null:
				root.draw_texture(arrow, Vector2(tx + (1.0 if fmod(t, 0.8) < 0.4 else 0.0), rr.position.y + (rr.size.y - 7.0) * 0.5 - 1.0))
			tx += 12.0
		var base := rr.position.y + floorf(rr.size.y * 0.5) + 4.0
		_words(silk, Vector2(tx, base), str(all[k]).to_upper(), 8, AMBER if on else INK)
		if k < made.size():
			var key := str(made[k])
			var mark := ""
			var col := DIM
			if stations.has_it(who, key):
				mark = "have it"
				col = FAINT
			elif stations.locked(who, key):
				mark = "learn"
				col = FAINT
			elif stations.why_not(who, key) == "" and not key.begins_with(stations.BREAK):
				mark = "ready"            # (a break-down row is always ready: it is there only while the piece is carried)
				col = AMBER
			else:
				mark = need_mark(key)     # (short of something: what it takes of the first thing short, version 105)
			if mark != "":
				_words(pix, Vector2(rr.position.x + 6.0, base), mark, Art.TEXT_SIZE, col, rr.size.x - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	# A list that scrolls: a small arrow at whichever end has more.
	var mid := x + floorf(LIST_W * 0.5)
	if top > 0:
		var ay := y + at - (5.0 if at > ROWS_AT else 6.0)   # (under the tabs on a screen with pages)
		root.draw_colored_polygon(PackedVector2Array([Vector2(mid - 4.0, ay + 3.0), Vector2(mid + 4.0, ay + 3.0), Vector2(mid, ay - 1.0)]), DIM)
	if top + seen < all.size():
		var ay := y + at + float(seen) * pitch + 1.0
		root.draw_colored_polygon(PackedVector2Array([Vector2(mid - 4.0, ay), Vector2(mid + 4.0, ay), Vector2(mid, ay + 4.0)]), DIM)

	# The one under the cursor, on the right.
	var px := x + LIST_W + 14.0
	var pw := r.end.x - 16.0 - px
	var py := y + at
	var foot := y + r.size.y - 18.0
	if row < made.size():
		var key := str(made[row])
		var well := Rect2(px, py, well_w(key), 34.0)
		if not Art.draw_nine(root, "swing/ui/well.png", well, 3):
			root.draw_rect(well, FAINT, false, 1.0)
		draw_made(key, well)
		_words(silk, Vector2(well.end.x + 8.0, py + 14.0), stations.name_of(key).to_upper(), 8, AMBER)
		_words(pix, Vector2(well.end.x + 8.0, py + 28.0), sort_of(key), Art.TEXT_SIZE, DIM)
		var ty := py + 50.0
		var said := lines_of(pix, stations.text_of(key), Art.TEXT_SIZE, pw)
		for n in mini(said.size(), 4):
			_words(pix, Vector2(px, ty + 12.0 * float(n)), str(said[n]), Art.TEXT_SIZE, INK)
		ty += 12.0 * float(mini(said.size(), 4)) + 14.0
		_words(silk, Vector2(px, ty), "IT TAKES", 8, FAINT)
		ty += 6.0
		var needs: Dictionary = stations.needs_of(key)
		var bag = stations.tools.bag_of(who) if stations.tools != null else null
		var lent: Dictionary = stations.from_chests(who, key) if bag != null else {}
		for item in needs:
			var have: int = (stations.have(who, str(item)) if not key.begins_with(stations.BREAK) else bag.count(str(item))) if bag != null else 0
			var want := int(needs[item])
			var nr := Rect2(px, ty, 18.0, 18.0)
			ItemArt.draw_small(root, str(item), nr)
			_words(pix, Vector2(px + 22.0, ty + 13.0), Bag.name_of(str(item)), Art.TEXT_SIZE, INK)
			_words(pix, Vector2(px, ty + 13.0), "%d / %d" % [have, want], Art.TEXT_SIZE, AMBER if have >= want else DIM, pw, HORIZONTAL_ALIGNMENT_RIGHT)
			# (What comes out of a chest nearby says so: a small chest and how many, before the count.)
			if lent.has(item):
				var words := "%d from chest" % int(lent[item])
				var nx := px + pw - pix.get_string_size("%d / %d" % [have, want], HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x - 8.0 - pix.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x
				_words(pix, Vector2(nx, ty + 13.0), words, Art.TEXT_SIZE, CHEST_INK)
			ty += 19.0
		# Under it: news of the last press, or why it cannot be made, or how to make it.
		var why: String = stations.why_not(who, key)
		if t < note_until and note != "":
			for n in mini(lines_of(pix, note, Art.TEXT_SIZE, pw).size(), 2):
				_words(pix, Vector2(px, foot - 12.0 + 12.0 * float(n)), str(lines_of(pix, note, Art.TEXT_SIZE, pw)[n]), Art.TEXT_SIZE, AMBER)
		elif why != "":
			# (No fuel: the wood's own picture stands before the words. The Bible: "first use shows 'needs fuel' with a wood icon".)
			var burn: float = 20.0 if why.begins_with("It needs fuel") else 0.0
			if burn > 0.0:
				ItemArt.draw_small(root, "wood", Rect2(px - 1.0, foot - 19.0, 18.0, 18.0))
			var told := lines_of(pix, why, Art.TEXT_SIZE, pw - burn)      # (too long for one line, it breaks before "(you have ...)", which was cut off)
			if told.size() == 2 and " (" in why:
				told = [why.get_slice(" (", 0), "(" + why.get_slice(" (", 1)]
			for n in mini(told.size(), 2):
				_words(pix, Vector2(px + burn, foot + 12.0 * float(n + 1 - mini(told.size(), 2))), str(told[n]), Art.TEXT_SIZE, AMBER if burn > 0.0 else DIM)
		else:
			_words(pix, Vector2(px, foot), "Enter or A: make it", Art.TEXT_SIZE, AMBER)
	else:
		if t < note_until and note != "":
			_words(pix, Vector2(px, foot), note, Art.TEXT_SIZE, AMBER, pw)
		_words(pix, Vector2(px, py + 14.0), "Back to the land.", Art.TEXT_SIZE, DIM)
		var more := unseen()
		if more > 0:
			var hint_lines := lines_of(pix, "%d more recipe%s here. One shows once you have held everything it takes." % [more, "" if more == 1 else "s"], Art.TEXT_SIZE, pw)
			for n in hint_lines.size():
				_words(pix, Vector2(px, py + 36.0 + 12.0 * float(n)), str(hint_lines[n]), Art.TEXT_SIZE, INK)

	# The bottom band: what the buttons do.
	for band in 3:
		root.draw_rect(Rect2(0, SCREEN.y - 32 + 2 * band, SCREEN.x, 32 - 2 * band), Color(PLATE, 0.5))
	var hint := "W / S or stick: choose     Enter or A: make it     Backspace or B: leave"
	if pages().size() > 1:
		hint = "W / S or stick: choose     A / D or bumpers: page     Enter or A: make it     B: leave"
	root.draw_string(pix, Vector2(10, SCREEN.y - 16), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, DIM)
