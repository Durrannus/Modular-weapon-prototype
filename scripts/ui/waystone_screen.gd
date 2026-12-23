extends CanvasLayer
## Where to, by waystone: the list of the forge and every lit stone (getting around, the version after 143). A plate in
## the look of Pip's shop: a row for each place, the forge first and then outward, with how far each lies from here.
##
## Up and down choose (W and S, the arrows, the stick, the d-pad, the mouse), A or E goes there, B or Escape stays. The
## player who used the stone has the screen; the game stands still while it is open. What a journey is, is folk.gd's.

signal chosen(i: int, place: Dictionary)      # {} when nobody goes anywhere

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")

const SCREEN := Vector2(640, 360)
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const PLATE := Color("#19142a")
const SHADOW := Color(0.06, 0.04, 0.11, 0.9)
const W := 264.0
const PAD := 12.0
const TOP := 28.0
const ROW := 22.0
const FOOT := 34.0

var stones                       # scripts/highlands/waystones.gd
var who := 0
var is_open := false
var from := ""                   # the stone they stand at, or the forge
var places: Array = []           # waystones.gd `places`
var row := 0
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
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


func open(i: int, places_: Array, from_: String) -> void:
	if is_open or places_.is_empty():
		return
	who = i
	places = places_
	from = from_
	row = 0
	is_open = true
	opened_at = t
	root.visible = true
	Net.pause(get_tree(), true)
	Sfx.play(self, "click", -10.0, 0.8)


func close(place := {}) -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	Net.pause(get_tree(), false)
	chosen.emit(who, place)


func _process(delta: float) -> void:
	t += delta
	if is_open:
		root.queue_redraw()


## Does this press belong to the player who has the screen? (One player has every device.)
func _mine(event: InputEvent) -> bool:
	var players: Array = stones.players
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
		if jm.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(jm.axis_value) < 0.3:
			stick_ready[jm.device] = true
		elif absf(jm.axis_value) > 0.6 and stick_ready.get(jm.device, true):
			stick_ready[jm.device] = false
			move(1 if jm.axis_value > 0.0 else -1)
		return
	if not event.is_pressed() or event.is_echo() or t - opened_at < 0.15:
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: confirm()
			KEY_BACKSPACE, KEY_ESCAPE: stay()
			KEY_W, KEY_UP: move(-1)
			KEY_S, KEY_DOWN: move(1)
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: confirm()
			JOY_BUTTON_B: stay()
			JOY_BUTTON_DPAD_UP: move(-1)
			JOY_BUTTON_DPAD_DOWN: move(1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var hit := _under_mouse()
		if hit >= 0:
			row = hit
			confirm()


func _under_mouse() -> int:
	var m := root.get_local_mouse_position()
	for k in places.size():
		if row_rect(k).has_point(m):
			return k
	return -1


func move(d: int) -> void:
	row = posmod(row + d, maxi(places.size(), 1))
	Sfx.play(self, "click", -16.0)


func confirm() -> void:
	Sfx.play(self, "click", -10.0, 1.1)
	close(places[clampi(row, 0, places.size() - 1)])


func stay() -> void:
	Sfx.play(self, "click", -14.0, 0.7)
	close()


# --- What it shows --------------------------------------------------------------------------

func box() -> Rect2:
	var h := TOP + ROW * float(places.size()) + FOOT
	return Rect2(floorf((SCREEN.x - W) * 0.5), floorf((SCREEN.y - h) * 0.5), W, h)


func row_rect(k: int) -> Rect2:
	var r := box()
	return Rect2(r.position.x + PAD, r.position.y + TOP + ROW * float(k), W - PAD * 2.0, ROW - 2.0)


## How far a place lies from here and which way, in words: "120 tiles north east".
func far_words(place: Dictionary) -> String:
	var here: Vector2 = stones.folk.forge_spot()
	if from != "forge" and who < stones.players.size() and is_instance_valid(stones.players[who]):
		here = stones.players[who].global_position
	var d: Vector2 = ((place["at"] as Vector2) - here) / 32.0
	const WAYS := ["east", "south east", "south", "south west", "west", "north west", "north", "north east"]
	return "%d tiles %s" % [roundi(d.length()), WAYS[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]


func hints() -> String:
	var pad: bool = who < stones.players.size() and is_instance_valid(stones.players[who]) and stones.players[who].input.on_pad()
	return "A: go     Stick or d-pad: choose     B: stay" if pad else "E or click: go     W, S: choose     Esc: stay"


func _words(f: Font, at: Vector2, text: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(f, at + Vector2(1, 1), text, align, width, size, Color(SHADOW, SHADOW.a * col.a))
	root.draw_string(f, at, text, align, width, size, col)


func _draw_screen() -> void:
	if not is_open:
		return
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.06, 0.04, 0.09, 0.6))
	var r := box()
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, PLATE)
	_words(silk, r.position + Vector2(PAD + 1.0, 17.0), "THE WAYSTONES", 8, AMBER)
	if stones.players.size() > 1:
		_words(silk, r.position + Vector2(PAD, 17.0), "PLAYER %d" % (who + 1), 8, Art.PLAYER_COLORS[who % Art.PLAYER_COLORS.size()], W - PAD * 2.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for k in places.size():
		var at := row_rect(k)
		var on := k == row
		if not Plain.row(root, at, on):
			root.draw_rect(at, AMBER if on else FAINT, false, 1.0)
		_words(pix, at.position + Vector2(8.0, 14.0), str(places[k]["name"]), Art.TEXT_SIZE, AMBER if on else INK)
		_words(pix, at.position + Vector2(8.0, 14.0), far_words(places[k]), Art.TEXT_SIZE, DIM, at.size.x - 16.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_words(pix, Vector2(r.position.x + PAD, r.end.y - 12.0), hints(), Art.TEXT_SIZE, DIM)
