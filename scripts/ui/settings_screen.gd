extends Control
## THE SETTINGS SCREEN (version 135, the menus build kit's settings.png), opened from the pause menu: three pages on
## tabs. GAME: damage numbers, words over heads, screen shake, fullscreen. SOUND: music, sounds and (version 136) voices. CONTROLS: what each
## button does, read from the game's own buttons (nothing to change there yet). What is set is kept on this computer
## (scripts/settings.gd). Claude's choices: the Sound and Controls pages' rows, keys for a keyboard.
## The pause menu hands it every press while it is up (`press`); B or Esc closes it.

const Plain := preload("res://scripts/ui/plain.gd")
const Settings := preload("res://scripts/settings.gd")
const LastTouch := preload("res://scripts/ui/last_touch.gd")
const CrashReports := preload("res://scripts/crash_reports.gd")

signal closed

const PAGES := ["GAME", "SOUND", "CONTROLS"]
## [label, setting, "toggle" or "slider"]
const ROWS := {
	"GAME": [["Damage numbers", "damage_numbers", "toggle"], ["Words over heads", "words", "toggle"], ["Screen shake", "shake", "slider"], ["Controller rumble", "rumble", "slider"], ["Fullscreen", "fullscreen", "toggle"], ["Send crash reports", "crash_reports", "toggle"]],
	"SOUND": [["Music", "music", "slider"], ["Sounds", "sounds", "slider"], ["Voices", "voices", "slider"]],
}
## The Controls page: [what it does, the action whose buttons it shows]; an action that starts with "=" is not an
## action but the buttons themselves, [pad, keys] after a "|".
## (The right stick's click swaps the weapon, and since version 138 HOLDING it opens the whole map (charts.gd): a
## name ending "_hold" is drawn as the stick's picture and "hold", as "_press" is "click". Y reloads a bow only when
## nothing is in reach to use, so its row is marked and said under the list.)
const CONTROLS := [
	["Move", "=stick_l|W A S D"], ["Aim", "=stick_r|Mouse"], ["Attack, use", "attack"], ["Dodge", "dash"],
	["First rune", "ability1"], ["Second rune", "ability2"], ["Third rune", "ability3"], ["Use, talk, pick up", "interact"],
	["Reload a bow *", "reload"], ["Next on the bar", "tool_next"], ["Swap weapon", "swap_weapon"],
	["Inventory", "=stick_l_press|Tab"], ["Map", "=stick_r_hold|M"], ["Pause", "=pad_start|Esc"],
]
const CONTROLS_NOTE := "* Y reloads when there is nothing in reach to use."
## Version 138: A (the dodge) also uses what is in reach on a controller, but not with enemies after you.
const CONTROLS_NOTE_2 := "A also uses what is in reach. With enemies after you it only dodges: use with Y."

const TOP := Vector2(75, 46)       # "SETTINGS"
const TABS := Vector2(165, 48)
const ROW_Y := 85.0
const ROW_STEP := 31.0
const LABEL_X := 80.0
const CONTROL_X := 320.0
const SLIDER_W := 120.0
const STEP := 0.1                  # a slider moves this much a press

var page := 0
var row := 0
var _stick := {}                   # a stick's last value on each axis (a press is the stick crossing half way)
var _tab_rects: Array = []
var _foot: Array = []              # the foot's buttons, for the mouse (Plain.foot)
var _drag := -1                    # the slider the mouse holds


func _ready() -> void:
	# (The offsets too: until version 166 only the anchors were set, on a page already in the tree, so it kept its size of
	# nothing and no click ever reached it. Darren: "should just be clickable".)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	page = 0
	row = 0
	_drag = -1
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## The page's rows. ("Send crash reports" only in a copy that can send them: version 171.)
func rows() -> Array:
	var all: Array = ROWS.get(PAGES[page], [])
	return all if CrashReports.in_copy() else all.filter(func(r): return r[1] != CrashReports.SETTING)


func row_y(k: int) -> float:
	return ROW_Y + k * ROW_STEP


# --- Presses ---------------------------------------------------------------------------------------------------------

## One press from the pause menu.
func press(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		return   # (the mouse comes through _gui_input)
	var dir := _dir(event)
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_ESCAPE, KEY_BACKSPACE:
				close()
			KEY_TAB, KEY_E:
				flip(1)
			KEY_Q:
				flip(-1)
			KEY_ENTER, KEY_SPACE:
				change(0)
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				close()
			JOY_BUTTON_RIGHT_SHOULDER:
				flip(1)
			JOY_BUTTON_LEFT_SHOULDER:
				flip(-1)
			JOY_BUTTON_A:
				change(0)
	if dir.y != 0:
		var n := rows().size()
		if n > 0:
			row = posmod(row + int(dir.y), n)
	elif dir.x != 0:
		change(int(dir.x))
	queue_redraw()


## Up, down, left or right from the keys, the cross or the left stick (once a push).
func _dir(event: InputEvent) -> Vector2:
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_UP, KEY_W: return Vector2(0, -1)
			KEY_DOWN, KEY_S: return Vector2(0, 1)
			KEY_LEFT, KEY_A: return Vector2(-1, 0)
			KEY_RIGHT, KEY_D: return Vector2(1, 0)
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP: return Vector2(0, -1)
			JOY_BUTTON_DPAD_DOWN: return Vector2(0, 1)
			JOY_BUTTON_DPAD_LEFT: return Vector2(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: return Vector2(1, 0)
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y:
			var was: float = _stick.get(m.axis, 0.0)
			_stick[m.axis] = m.axis_value
			if absf(m.axis_value) >= 0.5 and absf(was) < 0.5:
				var s := signf(m.axis_value)
				return Vector2(s, 0) if m.axis == JOY_AXIS_LEFT_X else Vector2(0, s)
	return Vector2.ZERO


## The next or the last page.
func flip(by: int) -> void:
	page = posmod(page + by, PAGES.size())
	row = 0
	queue_redraw()


## Changes the picked row: a toggle turns over (any way), a slider moves `by` steps (0: A or Enter, a step up, round
## to the start after the end).
func change(by: int) -> void:
	var all := rows()
	if all.is_empty():
		return
	var r: Array = all[clampi(row, 0, all.size() - 1)]
	var key := str(r[1])
	if r[2] == "toggle":
		Settings.set_value(key, not bool(Settings.get_value(key)))
	else:
		var v := float(Settings.get_value(key))
		if by == 0:
			v = 0.0 if v >= 0.999 else v + STEP
		else:
			v += by * STEP
		Settings.set_value(key, snappedf(clampf(v, 0.0, 1.0), 0.01))
	queue_redraw()


## The mouse: the row under it is the one picked, a click turns to a page, sets a switch or takes hold of a slider.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		if _drag >= 0 and (m.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_slide(_drag, m.position.x)
		elif _row_at(m.position) >= 0:
			row = _row_at(m.position)
		queue_redraw()
		return
	if not (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	queue_redraw()
	_drag = -1
	if event.pressed:
		_click((event as InputEventMouseButton).position)


func _click(at: Vector2) -> void:
	for k in _tab_rects.size():
		if (_tab_rects[k] as Rect2).has_point(at):
			flip(k - page)
			return
	var press := Plain.foot_at(_foot, at)
	if not press.is_empty() and str(press[1]) in ["esc", "pad_b"]:
		close()
		return
	var k := _row_at(at)
	if k < 0:
		return
	row = k
	var r: Array = rows()[k]
	if r[2] == "toggle":
		for i in 2:
			if Rect2(CONTROL_X + i * 32.0, row_y(k) - 2.0, 29.0, 15.0).has_point(at):
				Settings.set_value(str(r[1]), i == 1)
	elif at.x >= CONTROL_X - 4.0 and at.x <= CONTROL_X + SLIDER_W + 4.0:
		_drag = k
		_slide(k, at.x)


## The row at `at` (-1: none).
func _row_at(at: Vector2) -> int:
	for k in rows().size():
		if at.y >= row_y(k) - 6.0 and at.y <= row_y(k) + 17.0:
			return k
	return -1


func _slide(k: int, x: float) -> void:
	if k < rows().size():
		Settings.set_value(str(rows()[k][1]), snappedf(clampf((x - CONTROL_X) / SLIDER_W, 0.0, 1.0), 0.05))


# --- Drawing --------------------------------------------------------------------------------------------------------

func _draw() -> void:
	Plain.dim(self, Plain.WORLD_DIM.a)
	var pad := LastTouch.on_pad()
	Plain.text(self, TOP, "SETTINGS", "bold", Plain.HEAD)
	_tab_rects = Plain.tabs(self, TABS, PAGES, page, pad)
	if PAGES[page] == "CONTROLS":
		_draw_controls()
	else:
		var all := rows()
		for k in all.size():
			var r: Array = all[k]
			var y := row_y(k)
			if k == row:
				Plain.box(self, Rect2(67.0, y - 6.0, 506.0, 23.0), 8, Color(Plain.SEL, 20.0 / 255.0), Color(Plain.SEL, 190.0 / 255.0), 2)
			Plain.text(self, Vector2(LABEL_X, y), str(r[0]), "text", Plain.CREAM)
			if r[2] == "toggle":
				_toggle(Vector2(CONTROL_X, y), bool(Settings.get_value(str(r[1]))))
			else:
				_slider(Vector2(CONTROL_X, y), float(Settings.get_value(str(r[1]))))
	var items: Array = [["pad_lb", ""], ["pad_rb", "tabs"], ["pad_a", "change"], ["pad_b", "back"]] if pad \
		else [["mouse_left", "change"], ["esc", "back"]]
	if PAGES[page] == "CONTROLS":
		items = items.filter(func(it): return str(it[1]) != "change")
	_foot = Plain.foot(self, Vector2(LABEL_X, 320), items)


## Off and On, the one that is set in a soft box.
func _toggle(at: Vector2, on: bool) -> void:
	for i in 2:
		var r := Rect2(at.x + i * 32.0, at.y - 2.0, 29.0, 15.0)
		var lit := (i == 1) == on
		if lit:
			Plain.box(self, r, 6, Color(1, 1, 1, 30.0 / 255.0), Color(1, 1, 1, 60.0 / 255.0))
		var words := "On" if i == 1 else "Off"
		Plain.text(self, Vector2(r.position.x + r.size.x * 0.5 - Plain.width(words) * 0.5, at.y), words, "text", Plain.CREAM if lit else Plain.DIM)


## A track, the gold part as far as it is set, a pale knob, the number after it.
func _slider(at: Vector2, share: float) -> void:
	share = clampf(share, 0.0, 1.0)
	Plain.box(self, Rect2(at.x, at.y + 4.0, SLIDER_W, 3.0), 3, Color(1, 1, 1, 40.0 / 255.0))
	if share > 0.0:
		Plain.box(self, Rect2(at.x, at.y + 4.0, maxf(3.0, SLIDER_W * share), 3.0), 3, Color(Plain.SEL, 220.0 / 255.0))
	var knob := Vector2(at.x + roundf(SLIDER_W * share), at.y + 5.5)
	draw_circle(knob, 4.5, Color8(20, 16, 14))
	draw_circle(knob, 3.5, Color8(246, 236, 210))
	Plain.text(self, Vector2(at.x + SLIDER_W + 9.0, at.y), "%d" % roundi(share * 100.0), "text", Plain.DIM)


## The Controls page: two columns of what each button does (a controller's button pictures, then the keys).
func _draw_controls() -> void:
	Plain.text(self, Vector2(LABEL_X, ROW_Y - 14.0), "What each button does. They cannot be changed yet.", "small", Plain.DIM)
	var col_w := 250.0
	var per := ceili(CONTROLS.size() / 2.0)
	for k in CONTROLS.size():
		var x := LABEL_X + (k / per) * col_w
		var y := ROW_Y + 4.0 + (k % per) * 28.0
		var c: Array = CONTROLS[k]
		var got := buttons_of(str(c[1]))
		Plain.text(self, Vector2(x, y), str(c[0]), "text", Plain.CREAM)
		var bx := x + 104.0
		for name in got[0]:
			var w := 0.0
			var pic := str(name).trim_suffix("_press").trim_suffix("_hold")       # a stick's click: the stick's picture and "click" (or "hold")
			if not str(name).begins_with("~"):
				var piece := Plain.prompt_piece(pic)
				if not piece.is_empty():
					w = Plain.prompt_mid(self, pic, Vector2(bx + (piece[1] as Rect2).size.x * 0.5, y + 5.0))
			if w > 0.0 and pic != str(name):
				w += 3.0 + Plain.text(self, Vector2(bx + w + 3.0, y + 1.0), "hold" if str(name).ends_with("_hold") else "click", "small", Plain.CREAM)
			if w <= 0.0:
				w = Plain.text(self, Vector2(bx, y + 1.0), str(name).trim_prefix("~"), "small",
					Plain.DIM if str(name) == "~not yet" else Plain.CREAM)
			bx += w + 4.0
		Plain.text(self, Vector2(maxf(x + 168.0, bx + 4.0), y + 1.0), ", ".join(got[1]), "small", Plain.DIM)
	Plain.text(self, Vector2(LABEL_X, ROW_Y + 4.0 + per * 28.0 + 4.0), CONTROLS_NOTE, "small", Plain.DIM)
	Plain.text(self, Vector2(LABEL_X, ROW_Y + 4.0 + per * 28.0 + 15.0), CONTROLS_NOTE_2, "small", Plain.DIM)


## [the controller's buttons as prompt names (or "~words" where there is no picture), the keyboard's keys as words].
static func buttons_of(action: String) -> Array:
	if action.begins_with("="):
		var parts := action.substr(1).split("|")
		var pad := str(parts[0])
		return [[pad], [str(parts[1])]]
	var pads: Array = []
	var keys: Array = []
	if not InputMap.has_action(action):
		return [pads, keys]
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			var n := _pad_name((e as InputEventJoypadButton).button_index)
			if n != "" and not pads.has(n):
				pads.append(n)
		elif e is InputEventJoypadMotion:
			var m := e as InputEventJoypadMotion
			var n := "~RT" if m.axis == JOY_AXIS_TRIGGER_RIGHT else ("pad_lt" if m.axis == JOY_AXIS_TRIGGER_LEFT else "")
			if n != "" and not pads.has(n):
				pads.append(n)
		elif e is InputEventKey:
			var code := (e as InputEventKey).keycode if (e as InputEventKey).keycode != KEY_NONE else (e as InputEventKey).physical_keycode
			keys.append(OS.get_keycode_string(code))
		elif e is InputEventMouseButton:
			match (e as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: keys.append("Left click")
				MOUSE_BUTTON_RIGHT: keys.append("Right click")
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: keys.append("Wheel")
	return [pads.slice(0, 2), keys.slice(0, 2)]


static func _pad_name(b: int) -> String:
	match b:
		JOY_BUTTON_A: return "pad_a"
		JOY_BUTTON_B: return "pad_b"
		JOY_BUTTON_X: return "pad_x"
		JOY_BUTTON_Y: return "pad_y"
		JOY_BUTTON_LEFT_SHOULDER: return "pad_lb"
		JOY_BUTTON_RIGHT_SHOULDER: return "pad_rb"
		JOY_BUTTON_BACK: return "pad_select"
		JOY_BUTTON_START: return "pad_start"
		JOY_BUTTON_LEFT_STICK: return "stick_l_press"
		JOY_BUTTON_RIGHT_STICK: return "stick_r_press"
		JOY_BUTTON_DPAD_RIGHT: return "~Right"
		JOY_BUTTON_DPAD_LEFT: return "~Left"
		JOY_BUTTON_DPAD_UP: return "~Up"
		JOY_BUTTON_DPAD_DOWN: return "~Down"
	return ""
