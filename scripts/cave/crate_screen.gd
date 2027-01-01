extends CanvasLayer
## THE BOAT'S CRATE, OPEN (the Game Bible, "Opening and tutorial cave": "an ordinary chest with the normal chest
## screen. Each player takes one as their starter."). The chests' screen of the no-plates look (pack_screen.gd): the
## crate's slots, what is in your hands, and a card for the weapon the cursor is on: its name, one line and its
## resource, in the Bible's words (cave.gd WORDS "card").
##
## Taking one puts the one you had back, as often as you like, until you leave the starting area (cave.gd
## `can_look`). Everybody has their own look in it, so two players can take the same weapon. A look is part of the
## game's own ticks (the cursor goes by the player's controls, as they are played on both computers online); only the
## mouse and the way out are this computer's own, and go through Net.command.

const Plain := preload("res://scripts/ui/plain.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Pad := preload("res://scripts/input_setup.gd")
const MeterRow := preload("res://scripts/ui/meter_row.gd")

const COLS := 4                       # as every chest: 4 by 2
const ROWS := 2
const SLOT := 28.0
const PITCH := 31.0
const CARD_W := 158.0
const CARD_H := 150.0
const GAP := 16.0
const TOP := 104.0                    # where the headings start
const REPEAT := [0.32, 0.14]          # seconds a held direction waits: before its second step, and after
const EARLY := 0.15                   # the press that opened it does not take anything

var cave
var root: Control
var looks: Array = []                 # a player's: {open, at: the slot, wait, held: the direction, age, note, note_t, just: shut in this tick}


func setup(of_cave) -> void:
	cave = of_cave
	layer = 11
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_draw_all)
	add_child(root)
	visible = false
	for i in cave.players.size():
		looks.append({"open": false, "at": 0, "wait": 0.0, "held": Vector2i.ZERO, "age": 0.0, "note": "", "note_t": 0.0, "just": false})


func is_open(i: int) -> bool:
	return i >= 0 and i < looks.size() and bool(looks[i]["open"])


## Is player i in the crate, or did this very press close it? (The press that closes it must not open it again.)
func has_press(i: int) -> bool:
	return is_open(i) or bool(looks[i]["just"])


func any_open() -> bool:
	return looks.any(func(l): return bool(l["open"]))


func open(i: int) -> void:
	if is_open(i):
		return
	var l: Dictionary = looks[i]
	l["open"] = true
	l["age"] = 0.0
	l["wait"] = 0.0
	l["note"] = ""
	l["held"] = Vector2i(9, 9)        # (the direction you walked up with is not a step)
	var has: int = weapons().find(held(i))
	l["at"] = has if has >= 0 else 0
	visible = any_shown()
	Sounds.play(self, "ui_open", "click", -10.0, 0.8)


func shut(i: int) -> void:
	if not is_open(i):
		return
	looks[i]["open"] = false
	looks[i]["just"] = true
	cave.players[i].need_release = true
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)


## The weapons in it, each in a slot of its own that stays empty while it is in your hands.
func weapons() -> Array:
	return cave.CRATE_WEAPONS


## The weapon player i took ("" none yet).
func held(i: int) -> String:
	return str(cave.builds[i].weapon()) if bool(cave.armed[i]) else ""


## What the cursor of player i is on ("" an empty slot).
func under(i: int) -> String:
	var n := int(looks[i]["at"])
	return str(weapons()[n]) if n < weapons().size() else ""


## The screen's own tick, one with the game's.
func tick(delta: float) -> void:
	for i in looks.size():
		var l: Dictionary = looks[i]
		l["just"] = false
		if not bool(l["open"]):
			continue
		if not cave.can_look(i):
			shut(i)
			continue
		l["age"] = float(l["age"]) + delta
		l["note_t"] = maxf(float(l["note_t"]) - delta, 0.0)
		var inp = cave.players[i].input
		var way := Vector2i(int(signf(inp.move.x)) if absf(inp.move.x) > 0.6 else 0, int(signf(inp.move.y)) if absf(inp.move.y) > 0.6 else 0)
		if way.x != 0:
			way.y = 0
		if way == Vector2i.ZERO:
			l["held"] = way
		elif Vector2i(l["held"]) == Vector2i(9, 9):
			pass
		elif way != Vector2i(l["held"]):
			l["held"] = way
			l["wait"] = REPEAT[0]
			step(i, way)
		else:
			l["wait"] = float(l["wait"]) - delta
			if float(l["wait"]) <= 0.0:
				l["wait"] = REPEAT[1]
				step(i, way)
		if float(l["age"]) >= EARLY and (inp.interact_pressed or (inp.using_pad and inp.dash_pressed)):
			press(i)
	visible = any_shown()
	if visible:
		root.queue_redraw()


## Online each player sees their own look only.
func _mine(i: int) -> bool:
	return not cave.Net.online() or i == cave.Net.me()


func any_shown() -> bool:
	for i in looks.size():
		if is_open(i) and _mine(i):
			return true
	return false


func step(i: int, way: Vector2i) -> void:
	var n := int(looks[i]["at"])
	var x := clampi(n % COLS + way.x, 0, COLS - 1)
	var y := clampi(n / COLS + way.y, 0, ROWS - 1)
	if y * COLS + x != n:
		looks[i]["at"] = y * COLS + x
		Sounds.play(self, "ui_move", "click", -18.0, 1.3)


## Take what the cursor is on (the one you had goes back into its slot). On the one you already hold: done.
func press(i: int) -> void:
	var kind := under(i)
	if kind == "":
		return
	if kind == held(i):
		shut(i)
		return
	var had := held(i)
	if not cave.can_take(i, kind):
		return
	cave._take_weapon(i, kind)
	looks[i]["note"] = "It is yours." if had == "" else "The %s goes back in." % had
	looks[i]["note_t"] = 2.5


## What came over Net.command (or straight from this computer's mouse and buttons).
func told(i: int, cmd: Array) -> void:
	if not is_open(i):
		return
	if cmd.size() == 2 and cmd[1] is int and int(cmd[1]) >= 0 and int(cmd[1]) < COLS * ROWS:
		looks[i]["at"] = int(cmd[1])
		press(i)
	elif cmd.size() == 1:
		shut(i)


func _tell(i: int, cmd: Array) -> void:
	if cave.Net.online():
		cave.Net.command(cmd)
	else:
		told(i, cmd)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	for i in looks.size():
		if not is_open(i) or not _mine(i):
			continue
		var inp = cave.players[i].input
		if not (inp.owns(event) or cave.Net.online()):
			continue
		if event is InputEventMouseMotion:
			var over := slot_at(i, root.get_local_mouse_position())
			if over >= 0 and not cave.Net.online():
				looks[i]["at"] = over
		elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var over := slot_at(i, root.get_local_mouse_position())
			if over >= 0 and float(looks[i]["age"]) >= EARLY:
				_tell(i, ["crate", over])
			get_viewport().set_input_as_handled()
		elif event.is_pressed() and not event.is_echo() and ((event is InputEventKey and (event as InputEventKey).physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE, KEY_TAB]) \
				or Pad.is_pad(event, "menu_back") or Pad.is_pad(event, "pause")):
			_tell(i, ["crate"])
			get_viewport().set_input_as_handled()
		return


# --- Where things are (in the screen's dots) ---------------------------------------------------------

## The left edge of player i's look: the middle of the screen alone (and online), their own half with two.
func left(i: int) -> float:
	var wide := float(COLS) * PITCH - 3.0 + GAP + CARD_W
	var middle := 320.0
	if looks.size() > 1 and not cave.Net.online():
		middle = 160.0 if i == 0 else 480.0
	return roundf(middle - wide * 0.5)


func slot_rect(i: int, n: int) -> Rect2:
	return Rect2(left(i) + float(n % COLS) * PITCH, TOP + 32.0 + float(n / COLS) * PITCH, SLOT, SLOT)


func hand_rect(i: int) -> Rect2:
	return Rect2(left(i), TOP + 32.0 + float(ROWS) * PITCH + 25.0, SLOT, SLOT)


func card_rect(i: int) -> Rect2:
	return Rect2(left(i) + float(COLS) * PITCH - 3.0 + GAP, TOP + 32.0, CARD_W, CARD_H)


func slot_at(i: int, m: Vector2) -> int:
	for n in COLS * ROWS:
		if slot_rect(i, n).has_point(m):
			return n
	return -1


# --- Drawing -----------------------------------------------------------------------------------------

func _draw_all() -> void:
	Plain.dim(root)
	for i in looks.size():
		if is_open(i) and _mine(i):
			_draw_look(i)


func _draw_look(i: int) -> void:
	var l: Dictionary = looks[i]
	var x := left(i)
	var pad: bool = cave.players[i].input.on_pad()
	var w := Plain.text(root, Vector2(x, TOP), "SHIP'S CRATE", "bold", Plain.HEAD)
	if looks.size() > 1 and not cave.Net.online():
		Plain.text(root, Vector2(x + w + 9.0, TOP + 2.0), "Player %d" % (i + 1), "text", Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()])
	else:
		Plain.text(root, Vector2(x + w + 9.0, TOP + 2.0), "take one", "text", Plain.DIM)
	Plain.text(root, Vector2(x, TOP + 20.0), "IN THE CRATE", "caps", Plain.HEAD)
	var mine := held(i)
	for n in COLS * ROWS:
		var r := slot_rect(i, n)
		Plain.slot(root, r)
		if n < weapons().size() and str(weapons()[n]) != mine:
			_picture(str(weapons()[n]), r.get_center(), 1.0)
	Plain.text(root, Vector2(x, hand_rect(i).position.y - 12.0), "IN YOUR HANDS", "caps", Plain.HEAD if mine != "" else Plain.DIM)
	Plain.slot(root, hand_rect(i))
	if mine != "":
		_picture(mine, hand_rect(i).get_center(), 1.0)
		Plain.text(root, hand_rect(i).position + Vector2(SLOT + 7.0, 8.0), str(cave.WORDS[mine]["card"][0]), "text")
	Plain.cursor(root, slot_rect(i, int(l["at"])))
	_draw_card(i)
	var y := card_rect(i).end.y + 10.0
	if float(l["note_t"]) > 0.0:
		Plain.text(root, Vector2(x, y), str(l["note"]), "text", Color(Plain.HEAD, clampf(float(l["note_t"]) / 0.4, 0.0, 1.0)))
	else:
		Plain.text(root, Vector2(x, y), "Swap as often as you like in this room.", "small", Plain.DIM)
	var kind := under(i)
	var row: Array = []
	if kind != "":
		row.append(["pad_a" if pad else "e", "Keep it" if kind == mine else ("Take it" if mine == "" else "Swap")])
	row.append(["pad_b" if pad else "esc", "Close"])
	Plain.prompts(root, Vector2(x, y + 15.0), row)


func _picture(kind: String, mid: Vector2, times: float) -> void:
	var tex := Art.texture("cave/ui/pick_%s.png" % kind)
	if tex != null:
		var size := tex.get_size() * times
		root.draw_texture_rect(tex, Rect2((mid - size * 0.5).floor(), size), false)


func _draw_card(i: int) -> void:
	var c := card_rect(i)
	Plain.box(root, c, 8, Color(0, 0, 0, 110.0 / 255.0), Color(1, 1, 1, 30.0 / 255.0))
	var kind := under(i)
	if kind == "":
		Plain.text(root, c.position + Vector2(9.0, 10.0), "An empty slot.", "text", Plain.DIM)
		return
	var words: Array = cave.WORDS[kind]["card"]
	_picture(kind, Vector2(c.get_center().x, c.position.y + 34.0), 2.0)
	Plain.text(root, Vector2(c.position.x, c.position.y + 64.0), str(words[0]), "bold", Plain.CREAM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
	var y := c.position.y + 82.0
	for line in Plain.lines(str(words[1]), "text", c.size.x - 18.0):
		Plain.text(root, Vector2(c.position.x, y), str(line), "text", Plain.CREAM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		y += 12.0
	# Its resource: the meter as it stands under the health bar, and what it does.
	y = c.end.y - 42.0
	MeterRow.draw_sample(root, kind, Vector2(roundf(c.get_center().x - MeterRow.WIDE * 0.5), y))
	y += 11.0
	for line in Plain.lines(str(words[2]), "text", c.size.x - 14.0):
		Plain.text(root, Vector2(c.position.x, y), str(line), "text", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		y += 12.0
