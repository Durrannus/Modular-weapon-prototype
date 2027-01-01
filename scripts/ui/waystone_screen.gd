extends CanvasLayer
## Where to, by waystone: the list of the forge and every lit stone (getting around, the version after 143). Since version 160
## a paper sheet with a brass plate pinned over its top (scripts/ui/crafted.gd): a row for each place, the forge first and then outward, with how far each lies from here.
##
## Up and down choose (W and S, the arrows, the stick, the d-pad, the mouse), A or E goes there, B or Escape stays. The
## player who used the stone has the screen; the game stands still while it is open. What a journey is, is folk.gd's.

signal chosen(i: int, place: Dictionary)      # {} when nobody goes anywhere

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const SCREEN := Vector2(640, 360)
const W := 288.0
const PAD := 8.0
const TOP := 26.0                # the first row, from the sheet's top
const ROW := 22.0
const FOOT := 38.0

var stones                       # scripts/highlands/waystones.gd
var who := 0
var is_open := false
var from := ""                   # the stone they stand at, or the forge
var places: Array = []           # waystones.gd `places`
var row := 0
var t := 0.0
var opened_at := 0.0
var stick_ready := {}
var foot: Array = []             # the foot's buttons, for the mouse (Plain.foot)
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
	Sounds.play(self, "ui_open", "click", -10.0, 0.8)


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
		var press := Plain.foot_at(foot, root.get_local_mouse_position())
		if hit >= 0:
			row = hit
			confirm()
		elif not press.is_empty() and str(press[1]) in ["esc", "pad_b"]:
			stay()
		elif not press.is_empty() and str(press[1]) in ["e", "pad_a"]:
			confirm()


func _under_mouse() -> int:
	var m := root.get_local_mouse_position()
	for k in places.size():
		if row_rect(k).has_point(m):
			return k
	return -1


func move(d: int) -> void:
	row = posmod(row + d, maxi(places.size(), 1))
	Sounds.play(self, "ui_move", "click", -16.0)


func confirm() -> void:
	Sounds.play(self, "ui_choose", "click", -10.0, 1.1)
	close(places[clampi(row, 0, places.size() - 1)])


func stay() -> void:
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)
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


## The foot of the sheet: what the buttons do (their pictures since version 161).
func hints() -> Array:
	if Crafted.on_pad(stones.players, who):
		return [["pad_a", "go"], ["stick_l", "choose"], ["pad_b", "stay"]]
	return [["e", "go"], ["key:W", ""], ["key:S", "choose"], ["esc", "stay"]]


func _draw_screen() -> void:
	if not is_open:
		return
	Crafted.backdrop(root)
	var r := box()
	Crafted.piece(root, "sheet", r)
	Crafted.plate(root, Rect2(r.position + Vector2(12, -8), Vector2(140, 22)), "The waystones")
	Crafted.whose(root, r.position + Vector2(PAD, 5.0), stones.players, who, W - PAD * 2.0 - 6.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for k in places.size():
		var at := row_rect(k)
		var id := str(places[k].get("id", ""))
		Crafted.mark(root, "forge_mark" if id == "forge" else "stone_lit", at.position + Vector2(6, 4))
		Crafted.ink(root, at.position + Vector2(24, 4), str(places[k]["name"]), "text", Crafted.INK)
		Crafted.ink(root, at.position + Vector2(24, 4), far_words(places[k]), "text", Crafted.INK2, HORIZONTAL_ALIGNMENT_RIGHT, at.size.x - 32.0)
		if k == row:
			var f := at.grow_individual(-1.0, -1.0, -1.0, -1.0)
			root.draw_rect(f.grow(-0.75), Crafted.GOLD, false, 1.5)
	var said := hints()
	foot = Plain.foot(root, Vector2(r.get_center().x - Plain.prompts_width(said) * 0.5, r.end.y - 25.0).floor(), said, Crafted.INK)
