extends CanvasLayer
## MAKING A CHARACTER (Darren, 23 December 2026: "the character customisation for different hair and clothing colour etc
## and the ability to name a character"): the body, the haircut, the colours, a name.
##
## It opens over the start screens for ONE player: from "+ New character", from a saved character ("change"), and before
## the tutorial cave. The clearing and the paper are the start screens' own (scripts/ui/save_pick.gd). What it makes is a
## look (scripts/look.gd) and a name; whoever opened it keeps them.
##
##   left    a paper list: the name, the body, the haircut, a row for each thing that can be coloured, "Surprise me", "Done"
##   middle  the character, three times its size, walking on the spot; LB and RB (Q and E) turn it
##   right   what the row can be: the colours, the bodies and haircuts, or, for the name, the letters
##
## The Steam Deck: up and down the rows, left and right through a row's choices, A on the name opens the letters, X takes
## a letter back, Y turns the page (big, small, numbers), Start is done from anywhere. On a keyboard the name is typed.
## How it is laid out, the letters' pages, the walk and the random button are Claude's choices.

signal made(look: Dictionary, name: String)
signal back

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Look := preload("res://scripts/look.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")

const SCREEN := Vector2(640, 360)
const LEFT := Rect2(24, 40, 214, 252)
const ROW_TOP := 50.0
const ROW := 21.0
const RIGHT := Rect2(428, 40, 188, 0)       # (as tall as what is on it)
const FEET := Vector2(333, 268)
const BIG := 3.0                            # the body's pixels, in dots
const STEP_FPS := 7.0                       # the walk on the spot
const TURNS := ["down", "right", "up", "left"]
const CHIP := 28.0
const CHIPS := 5                            # colours to a line
const KEY := Vector2(24, 21)
const KEYS := 7                             # letters to a line
const PAGES := ["ABCDEFGHIJKLMNOPQRSTUVWXYZ'-", "abcdefghijklmnopqrstuvwxyz'-", "0123456789.,!?&+:()/"]
const PAGE_NAMES := ["ABC", "abc", "123"]
const HOLD_FIRST := 0.38                    # a direction held on a controller goes on by itself
const HOLD_NEXT := 0.09

var inputs: Array = []        # the players' controls, as the start screens have them
var who := 0                  # whose character this is
var look := {}
var own_look := {}            # the look from before the last surprises, and what the last one gave
var chance_look := {}
var called := ""              # the name so far
var instead := "Character"    # what an empty name becomes ("Character 3")
var heading := "NEW CHARACTER"

var row := 0
var turn := 0                 # which way it faces (TURNS)
var typing := false           # the name is being written
var grid := false             # ... on the letters of the right paper: only for a controller (a keyboard just types)
var page := 0
var key_at := 0               # the letter the cursor is on; past the letters: space, the page, take back, done
var pad_last := false
var t := 0.0
var held := Vector2i.ZERO     # the direction held on the controller, and for how much longer until it counts again
var held_t := 0.0
var stick := Vector2.ZERO
var dice := RandomNumberGenerator.new()      # (the screen's own)
var spots: Array = []         # for the mouse: [[Rect2, what, which], ...]
var foot: Array = []          # ... and the foot's buttons (Plain.foot)
var root: Control


func _ready() -> void:
	layer = 21
	dice.randomize()
	look = Look.clean(look, str(look.get("body", Look.BODIES[0])))
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.draw.connect(_draw_screen)


func _process(delta: float) -> void:
	t += delta
	if held != Vector2i.ZERO:
		held_t -= delta
		if held_t <= 0.0:
			held_t = HOLD_NEXT
			step(held)
	root.queue_redraw()


# --- The rows -------------------------------------------------------------------------------

## The list, top to bottom: [{id, name}, ...].
func rows() -> Array:
	var out: Array = [{"id": "name", "name": "Name"}, {"id": "body", "name": "Body"}]
	if Look.cuts(body()).size() > 1:
		out.append({"id": "cut", "name": "Hair"})
	out.append_array(Look.pieces(body()))
	return out + [{"id": "chance", "name": "Surprise me"}, {"id": "done", "name": "Done"}]


func body() -> String:
	return str(look["body"])


func on() -> String:
	var r := rows()
	return str(r[clampi(row, 0, r.size() - 1)]["id"])


## What a row can be: [{id, name, ramp (a colour's)}, ...]; [] for the name and the two buttons.
func choices(id: String) -> Array:
	match id:
		"name", "chance", "done":
			return []
		"body":
			return Look.BODIES.map(func(b): return {"id": b, "name": str(Look.book().get("bodies", {}).get(b, {}).get("name", str(b).capitalize()))})
		"cut":
			return Look.cuts(body())
	return Look.colours(body(), id)


## Which of its choices a row is at.
func chosen_of(id: String) -> int:
	var list := choices(id)
	var now := body() if id == "body" else str(look.get(id, Look.OWN))
	for k in list.size():
		if str(list[k]["id"]) == now:
			return k
	return 0


func choose(id: String, k: int) -> void:
	var list := choices(id)
	if list.is_empty():
		return
	var to := str(list[posmod(k, list.size())]["id"])
	if id == "body":
		look["body"] = to            # (a haircut the other body has not goes back to its own; the colours stay)
	else:
		look[id] = to
	look = Look.clean(look, body())
	Look.keep_only([look])
	Sounds.play(self, "ui_move", "click", -16.0)


## The name as it will be: what was typed, or "Character 3".
func name_now() -> String:
	return Look.clean_name(called) if Look.clean_name(called) != "" else instead


# --- Who pressed what -------------------------------------------------------------------------

func _mine(event: InputEvent) -> bool:
	if inputs.size() <= 1:
		return true
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	var inp = inputs[clampi(who, 0, inputs.size() - 1)]
	return (pad and inp.kind == "pad" and inp.device == event.device) or (not pad and inp.kind == "kbm")


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()      # (nothing under this screen hears anything while it is open)
	if not _mine(event):
		return
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_LEFT_X:
			stick.x = jm.axis_value
		elif jm.axis == JOY_AXIS_LEFT_Y:
			stick.y = jm.axis_value
		else:
			return
		var way := Vector2i.ZERO
		if maxf(absf(stick.x), absf(stick.y)) > (0.35 if held != Vector2i.ZERO else 0.6):
			way = Vector2i(int(signf(stick.x)), 0) if absf(stick.x) > absf(stick.y) else Vector2i(0, int(signf(stick.y)))
		_hold(way)
	elif event is InputEventJoypadButton:
		_pad(event as InputEventJoypadButton)
	elif event is InputEventKey and event.is_pressed():
		pad_last = false
		_key(event as InputEventKey)
	elif event is InputEventMouseMotion or (event is InputEventMouseButton and event.is_pressed()):
		if event is InputEventMouseMotion or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT or not _click_foot(root.get_local_mouse_position()):
			_mouse(event)


## A direction on the controller: it counts at once, then goes on while it is held.
func _hold(way: Vector2i) -> void:
	if way == held:
		return
	held = way
	held_t = HOLD_FIRST
	if way != Vector2i.ZERO:
		pad_last = true
		if not _bring_letters():
			step(way)


func _pad(b: InputEventJoypadButton) -> void:
	var ways := {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}
	if ways.has(b.button_index):
		_hold(ways[b.button_index] if b.pressed else Vector2i.ZERO)
		return
	if not b.pressed:
		return
	pad_last = true
	if b.button_index in [JOY_BUTTON_A, JOY_BUTTON_Y] and _bring_letters():
		return
	match b.button_index:
		JOY_BUTTON_A: accept()
		JOY_BUTTON_B: go_back()
		JOY_BUTTON_X:
			if not undo_chance():
				take_back()
		JOY_BUTTON_Y: other_page() if typing else by_chance()
		JOY_BUTTON_LEFT_SHOULDER: turn_by(-1)
		JOY_BUTTON_RIGHT_SHOULDER: turn_by(1)
		JOY_BUTTON_START: finish()


func _key(k: InputEventKey) -> void:
	var arrows := {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}
	if typing:
		match k.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB:
				if not k.is_echo():
					close_letters()
			KEY_BACKSPACE, KEY_DELETE: take_back()
			_:
				if arrows.has(k.physical_keycode):
					step(arrows[k.physical_keycode])
				elif k.unicode >= 32:
					grid = false         # (a keyboard needs no letters to pick from)
					add_letter(char(k.unicode))
		return
	if arrows.has(k.physical_keycode):
		step(arrows[k.physical_keycode])
		return
	# On the name whoever types is typing the name, W, A, S, D, Q, E and R as well. (Not a key still held from the row
	# they came from.)
	if on() == "name" and (k.unicode > 32 or (k.physical_keycode == KEY_BACKSPACE and called != "")):
		if not k.is_echo():
			open_letters()
			if k.physical_keycode == KEY_BACKSPACE:
				take_back()
			else:
				add_letter(char(k.unicode))
		return
	match k.physical_keycode:
		KEY_W: step(Vector2i.UP)
		KEY_S: step(Vector2i.DOWN)
		KEY_A: step(Vector2i.LEFT)
		KEY_D: step(Vector2i.RIGHT)
		KEY_Q: turn_by(-1)
		KEY_E: turn_by(1)
		KEY_R: by_chance()
		KEY_Z: undo_chance()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not k.is_echo():
				accept()
		KEY_BACKSPACE, KEY_ESCAPE:
			if not k.is_echo():
				go_back()


## A click on one of the foot's buttons does what it says (a keyboard's words are "R: surprise me").
func _click_foot(m: Vector2) -> bool:
	var press := Plain.foot_at(foot, m)
	if press.is_empty():
		return false
	match str(press[2]).get_slice(": ", maxi(str(press[2]).get_slice_count(": ") - 1, 0)):
		"surprise me": by_chance()
		"undo": undo_chance()
		"turn": turn_by(1)
		"take back": take_back()
		"back", "close": go_back()
		"done":
			if typing:
				close_letters()
			else:
				finish()
		"pick", "next", "letters", "letter": accept()
		"ABC", "abc", "123": other_page()
	return true


func _mouse(event: InputEvent) -> void:
	var m := root.get_local_mouse_position()
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	for s in spots:
		if not (s[0] as Rect2).has_point(m):
			continue
		pad_last = false
		match str(s[1]):
			"row":
				if not typing or click:
					row = int(s[2])
					if click:
						typing = false
						if on() in ["name", "chance", "done"]:
							accept()
			"less", "more":
				if click:
					row = int(s[2])
					choose(on(), chosen_of(on()) + (1 if s[1] == "more" else -1))
			"choice":
				if click:
					choose(on(), int(s[2]))
			"key":
				key_at = int(s[2])
				if click:
					press_key()
			"body":
				if click:
					turn_by(1)
		return


# --- What the presses do ------------------------------------------------------------------------

func step(way: Vector2i) -> void:
	if typing and grid:
		_move_key(way)
		return
	if typing:                       # (typed on a keyboard: up and down leave the name)
		if way.y == 0:
			return
		close_letters()
	if way.y != 0:
		row = posmod(row + way.y, rows().size())
		Sounds.play(self, "ui_move", "click", -18.0)
	elif not choices(on()).is_empty():
		choose(on(), chosen_of(on()) + way.x)


func accept() -> void:
	if typing:
		if grid:
			press_key()
		return
	match on():
		"name":
			open_letters()
			Sounds.play(self, "ui_choose", "click", -12.0)
		"chance": by_chance()
		"done": finish()
		_: choose(on(), chosen_of(on()) + 1)


func go_back() -> void:
	if typing:
		close_letters()
		return
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)
	back.emit()


func finish() -> void:
	typing = false
	Sounds.play(self, "ui_choose", "pickup", -10.0, 1.2)
	made.emit(look.duplicate(), Look.clean_name(called))


func turn_by(way: int) -> void:
	turn = posmod(turn + way, TURNS.size())
	Sounds.play(self, "ui_move", "click", -18.0)


## Another look by chance, of the same body (the name stays).
func by_chance() -> void:
	if not can_undo():
		own_look = look.duplicate()
	look = Look.by_chance(body(), dice)
	chance_look = look.duplicate()
	Look.keep_only([look])
	Sounds.play(self, "ui_choose", "click", -10.0, 1.1)


## Is this look the dice's, untouched, so that the one picked by hand can come back?
func can_undo() -> bool:
	return not own_look.is_empty() and look == chance_look


## Brings back the look from before the surprise, however many surprises there were. False when there is none.
func undo_chance() -> bool:
	if typing or not can_undo():
		return false
	look = own_look
	own_look = {}
	Look.keep_only([look])
	Sounds.play(self, "ui_back", "click", -10.0, 0.8)
	return true


# --- The letters ----------------------------------------------------------------------------------

## The keys under the letters: [what it does, its words, how many letters wide].
const UNDER := [["space", "space", 2], ["page", "", 2], ["back", "del", 1], ["ok", "OK", 2]]


## Starts writing the name. The letters to pick from come up for a controller only (Darren, 26 December: "character
## creation naming brings up a keyboard on pc for no reason as i just typed it").
func open_letters() -> void:
	typing = true
	grid = pad_last
	page = 0 if called == "" else 1
	key_at = 0


## A controller picked up in the middle of a name typed on a keyboard: its first press brings the letters. Did it?
func _bring_letters() -> bool:
	if not typing or grid:
		return false
	grid = true
	return true


func letters() -> String:
	return PAGES[page]


## Where key `k` of this page is, on the right paper.
func key_rect(k: int) -> Rect2:
	var from := RIGHT.position + Vector2(10.0, 34.0)
	var n := letters().length()
	if k < n:
		return Rect2(from + Vector2(float(k % KEYS), float(k / KEYS)) * KEY, KEY)
	var x := 0
	for u in k - n:
		x += int(UNDER[u][2])
	return Rect2(from + Vector2(float(x) * KEY.x, 4.0 * KEY.y + 4.0), Vector2(float(int(UNDER[k - n][2])) * KEY.x, KEY.y))


## Moves the cursor to the key nearest that way (round the edge when there is none).
func _move_key(way: Vector2i) -> void:
	var total := letters().length() + UNDER.size()
	var at := key_rect(key_at).get_center()
	var best := -1
	var near := INF
	for round_by: Vector2 in [Vector2.ZERO, Vector2(float(KEYS) * KEY.x, 5.0 * KEY.y + 4.0)]:
		for k in total:
			var to := key_rect(k).get_center() + Vector2(way) * round_by - at
			var along := to.dot(Vector2(way))
			var aside := absf(to.dot(Vector2(way.y, way.x)))
			if k == key_at or along < 4.0:
				continue
			var far := along + aside * 3.0
			if far < near:
				near = far
				best = k
		if best >= 0:
			break
	if best >= 0:
		key_at = best
		Sounds.play(self, "ui_move", "click", -20.0)


func press_key() -> void:
	var n := letters().length()
	if key_at < n:
		add_letter(letters()[key_at])
		return
	match str(UNDER[key_at - n][0]):
		"space": add_letter(" ")
		"page": other_page()
		"back": take_back()
		"ok": close_letters()


## One more letter. After the first the small letters come up by themselves, after a space the big ones.
func add_letter(ch: String) -> void:
	if called.length() >= Look.NAME_MOST or (ch == " " and (called == "" or called.ends_with(" "))) or not Plain.font_of("bold").has_char(ch.unicode_at(0)):
		Sounds.play(self, "ui_no", "click", -14.0, 0.7)
		return
	called += ch
	if page < 2:
		_to_page(0 if ch == " " else 1)
	Sounds.play(self, "ui_move", "click", -14.0, 1.2)


func take_back() -> void:
	if (typing or on() == "name") and called != "":
		called = called.left(called.length() - 1)
		if page < 2 and (called == "" or called.ends_with(" ")):
			_to_page(0)
		Sounds.play(self, "ui_back", "click", -14.0, 0.8)


func other_page() -> void:
	_to_page((page + 1) % PAGES.size())
	Sounds.play(self, "ui_page", "click", -14.0)


## Turns to a page; the cursor stays on the key it is on, by its place.
func _to_page(to: int) -> void:
	var under := key_at - letters().length()
	page = to
	key_at = letters().length() + under if under >= 0 else mini(key_at, letters().length() - 1)


func close_letters() -> void:
	typing = false
	called = Look.clean_name(called)
	Sounds.play(self, "ui_choose", "click", -12.0)


# --- Drawing ---------------------------------------------------------------------------------------

func _draw_screen() -> void:
	spots = []
	var land := Art.texture(SavePick.PRE + "who_backdrop_1280.png")
	if land != null:
		root.draw_texture_rect(land, Rect2(Vector2.ZERO, SCREEN), false)
	else:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color8(18, 22, 16))
	for k in 60:
		root.draw_rect(Rect2(0.0, 300.0 + float(k), SCREEN.x, 1.0), Color(Color8(6, 5, 8), 120.0 / 255.0 * clampf(float(k) / 20.0, 0.0, 1.0)))
	Plain.text(root, Vector2(20, 13), "WHO ARE YOU?", "bold", Plain.HEAD)
	var side := heading if inputs.size() <= 1 else "PLAYER %d, %s" % [who + 1, heading]
	Plain.text(root, Vector2(0, 15), side, "caps", Plain.DIM if inputs.size() <= 1 else SavePick.ring_ink(who), HORIZONTAL_ALIGNMENT_RIGHT, 620.0)
	_draw_body()
	_draw_rows()
	if typing and grid:
		_draw_letters()
	elif not choices(on()).is_empty():
		_draw_choices()
	var items := foot_items()
	foot = Plain.foot(root, Vector2(floorf((SCREEN.x - Plain.prompts_width(items)) * 0.5), 325.0), items)


func foot_items() -> Array:
	if typing:
		if pad_last:
			return [["pad_a", "letter"], ["pad_x", "take back"], ["pad_y", PAGE_NAMES[(page + 1) % PAGES.size()]], ["pad_b", "close"]]
		return [["", "Type the name"], ["", "Backspace: take back"], ["", "Enter: done"]]
	if pad_last:
		var a := "next"
		match on():
			"name": a = "letters"
			"chance": a = "surprise me"
			"done": a = "done"
		return [["pad_a", a], ["pad_lb", ""], ["pad_rb", "turn"], ["pad_y", "surprise me"]] + ([["pad_x", "undo"]] if can_undo() else []) + [["pad_start", "done"], ["pad_b", "back"]]
	if on() == "name":
		return [["", "Type the name"], ["", "Arrows: choose"], ["", "Esc: back"]]
	return [["", "Arrows: choose"], ["", "Q / E: turn"], ["", "R: surprise me"]] + ([["", "Z: undo"]] if can_undo() else []) + [["", "Enter: %s" % ("done" if on() == "done" else "pick")], ["", "Esc: back"]]


## The character, large, walking on the spot, its name over its head.
func _draw_body() -> void:
	for k in 10:
		SavePick.oval(root, FEET + Vector2(0, -2), Vector2(190, 40) * (1.0 - 0.8 * float(k) / 10.0), Color(Plain.SEL, 0.03))
	SavePick.oval(root, FEET + Vector2(0, -3), Vector2(74, 17), Color(0, 0, 0, 0.30))
	var name := "body/%s_walk_%s.png" % [body(), TURNS[turn]]
	var tex := Look.texture(name, look)
	var book: Dictionary = Art.json("body/%s.json" % body())
	var cell := Vector2(70, 68)
	var feet := Vector2(35, 65)
	if book.get("frame") is Array and book.get("origin_feet") is Array:
		cell = Vector2(float(book["frame"][0]), float(book["frame"][1]))
		feet = Vector2(float(book["origin_feet"][0]), float(book["origin_feet"][1]))
	if tex != null:
		var f := int(t * STEP_FPS) % maxi(int(tex.get_width() / cell.x), 1)
		root.draw_texture_rect_region(tex, Rect2(FEET - feet * BIG, cell * BIG), Rect2(Vector2(float(f) * cell.x, 0.0), cell))
	spots.append([Rect2(FEET - Vector2(60, 180), Vector2(120, 190)), "body", 0])
	Plain.text(root, Vector2(FEET.x - 90.0, 48.0), name_now(), "bold", Plain.HEAD if Look.clean_name(called) != "" else Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, 180.0)


func _paper(r: Rect2) -> void:
	var note := SavePick.note_paper()
	if note != null:
		note.draw(root.get_canvas_item(), Rect2(r.position - Vector2(2, 5), r.size + Vector2(6, 12)))
	else:
		root.draw_rect(r, Color8(226, 208, 164))


func row_rect(n: int) -> Rect2:
	return Rect2(LEFT.position.x + 6.0, ROW_TOP + ROW * float(n), LEFT.size.x - 12.0, ROW - 2.0)


func _draw_rows() -> void:
	var list := rows()
	_paper(Rect2(LEFT.position, Vector2(LEFT.size.x, ROW_TOP - LEFT.position.y + ROW * float(list.size()) + 8.0)))
	for n in list.size():
		var id := str(list[n]["id"])
		var r := row_rect(n)
		var here := n == row
		if here:
			Plain.box(root, r, 4, Color(SavePick.PAPER_INK, 0.12), SavePick.PAPER_INK if not typing else SavePick.PAPER_INK2, 2)
		var top := r.position.y + 4.0
		if id in ["chance", "done"]:
			Plain.text(root, Vector2(r.position.x, top), str(list[n]["name"]), "bold" if id == "done" else "text", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false)
			spots.append([r, "row", n])
			continue
		Plain.text(root, Vector2(r.position.x + 7.0, top), str(list[n]["name"]), "text", SavePick.PAPER_INK2, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		var x := r.position.x + 82.0
		var wide := r.end.x - x - 4.0
		if id == "name":
			var words := called if called != "" else instead
			if typing:
				words = called + ("_" if fmod(t, 0.9) < 0.5 and called.length() < Look.NAME_MOST else " ")
			Plain.text(root, Vector2(x, top - 1.0), words, "bold", SavePick.PAPER_INK if called != "" or typing else Color(SavePick.PAPER_INK2, 0.7), HORIZONTAL_ALIGNMENT_CENTER, wide, false)
			spots.append([r, "row", n])
			continue
		var list_of := choices(id)
		var now: Dictionary = list_of[chosen_of(id)]
		var in_from := x + 12.0
		if now.has("ramp"):
			_chip(Rect2(in_from, r.position.y + 4.0, 16.0, 11.0), now["ramp"])
			in_from += 18.0
		Plain.text(root, Vector2(in_from, top + (1.0 if now.has("ramp") else 0.0)), str(now["name"]), "small" if now.has("ramp") else "text", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.end.x - 14.0 - in_from, false)
		for way in [-1.0, 1.0]:
			var mid := Vector2(x + 5.0 if way < 0.0 else r.end.x - 8.0, r.get_center().y)
			root.draw_colored_polygon(PackedVector2Array([mid + Vector2(-2.0 * way, -4.0), mid + Vector2(3.0 * way, 0.0), mid + Vector2(-2.0 * way, 4.0)]),
				SavePick.PAPER_INK if here else Color(SavePick.PAPER_INK2, 0.6))
			spots.append([Rect2(mid - Vector2(8, 9), Vector2(16, 18)), "less" if way < 0.0 else "more", n])
		spots.append([r, "row", n])


## A colour, as a strip of its own shades, light above dark.
func _chip(r: Rect2, ramp: Array) -> void:
	root.draw_rect(r.grow(1.0), Color8(11, 10, 9))
	var n := ramp.size()
	for k in n:
		var y0 := roundf(r.size.y * float(k) / float(n))
		var y1 := roundf(r.size.y * float(k + 1) / float(n))
		root.draw_rect(Rect2(r.position + Vector2(0, y0), Vector2(r.size.x, y1 - y0)), Color(str(ramp[n - 1 - k])))


func choice_rect(k: int, coloured: bool) -> Rect2:
	var from := RIGHT.position + Vector2(10.0, 32.0)
	if coloured:
		return Rect2(from + Vector2(float(k % CHIPS), float(k / CHIPS)) * Vector2(34.0, 34.0) + Vector2(3, 3), Vector2(CHIP, CHIP))
	return Rect2(from + Vector2(0.0, 20.0 * float(k)), Vector2(RIGHT.size.x - 20.0, 18.0))


func _draw_choices() -> void:
	var id := on()
	var list := choices(id)
	var coloured: bool = list[0].has("ramp")
	var at := chosen_of(id)
	var end := choice_rect(list.size() - 1, coloured).end.y
	_paper(Rect2(RIGHT.position, Vector2(RIGHT.size.x, end - RIGHT.position.y + (26.0 if coloured else 10.0))))
	Plain.text(root, Vector2(RIGHT.position.x, RIGHT.position.y + 11.0), str(rows()[row]["name"]), "bold", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, RIGHT.size.x, false)
	for k in list.size():
		var r := choice_rect(k, coloured)
		spots.append([r, "choice", k])
		if coloured:
			_chip(r, list[k]["ramp"])
			if k == at:
				Plain.box(root, r.grow(3.0), 4, Color(0, 0, 0, 0), SavePick.PAPER_INK, 3)
		else:
			if k == at:
				Plain.box(root, r, 4, Color(SavePick.PAPER_INK, 0.12), SavePick.PAPER_INK, 2)
			Plain.text(root, Vector2(r.position.x, r.position.y + 3.0), str(list[k]["name"]), "text", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false)
	if coloured:
		Plain.text(root, Vector2(RIGHT.position.x, end + 7.0), str(list[at]["name"]), "text", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, RIGHT.size.x, false)


func _draw_letters() -> void:
	var n := letters().length()
	var last := key_rect(n + UNDER.size() - 1)
	_paper(Rect2(RIGHT.position, Vector2(RIGHT.size.x, last.end.y - RIGHT.position.y + 10.0)))
	Plain.text(root, Vector2(RIGHT.position.x, RIGHT.position.y + 11.0), "%d of %d letters" % [called.length(), Look.NAME_MOST], "text", SavePick.PAPER_INK2, HORIZONTAL_ALIGNMENT_CENTER, RIGHT.size.x, false)
	for k in n + UNDER.size():
		var r := key_rect(k)
		spots.append([r, "key", k])
		if k >= n:
			Plain.box(root, r.grow(-1.5), 4, Color(SavePick.PAPER_INK, 0.08))
		if k == key_at:
			Plain.box(root, r.grow(-1.0), 4, Color(SavePick.PAPER_INK, 0.14), SavePick.PAPER_INK, 3)
		var words := letters()[k] if k < n else str(UNDER[k - n][1])
		if k >= n and str(UNDER[k - n][0]) == "page":
			words = PAGE_NAMES[(page + 1) % PAGES.size()]
		Plain.text(root, Vector2(r.position.x, r.position.y + (4.0 if k < n else 5.0)), words, "bold" if k < n else "text", SavePick.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false)
