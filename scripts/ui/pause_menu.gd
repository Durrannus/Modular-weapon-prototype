extends CanvasLayer
## Esc pause menu: Resume, Settings (version 135; Fullscreen is there now), Lab, Back to title, Quit. Pauses the whole game.
## Online it can't pause (the other player is still playing), so it is just a menu:
## the game carries on behind it and your character stands still.

const Art := preload("res://scripts/art.gd")
const Pad := preload("res://scripts/input_setup.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const SettingsScreen := preload("res://scripts/ui/settings_screen.gd")
const LastTouch := preload("res://scripts/ui/last_touch.gd")

signal to_title
signal resumed
signal lab_pressed   # "Lab": the game's numbers (scripts/ui/lab_screen.gd)
signal opened        # the menu has just come up (the Highlands save here)
signal quitting      # "Quit game" was pressed: the game closes after this (the Highlands save here)

var panel: Control
var first_button: Button
var build_menu  # Esc closes the forge first if it's open
var locked := false  # a cutscene or the ending is showing: no pausing
var pauses := true   # false online (set before adding it to the scene)


## The buttons along its foot are those of what was touched last (last_touch.gd; until version 169 they were a controller's
## only while the computer counted one as plugged in, whatever was in somebody's hands).
func _input(event: InputEvent) -> void:
	if LastTouch.feed(event) and is_open():
		art.queue_redraw()
		if settings != null:
			settings.queue_redraw()


## Esc: close the forge if it's open, otherwise open or close this menu.
## Handled here because this node keeps running while the game is paused.
func _unhandled_input(event: InputEvent) -> void:
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE
	# Start on a controller pauses too (and B backs out of this menu).
	var start: bool = event.is_pressed() and Pad.is_pad(event, "pause") and pad_start
	var back: bool = event.is_pressed() and Pad.is_pad(event, "menu_back") and is_open()
	if locked and not is_open():
		return
	# The Settings screen over it takes every press while it is up (B or Esc brings the list back).
	if settings != null and settings.visible:
		settings.press(event)
		get_viewport().set_input_as_handled()
		return
	# A presses the button the menu is on (version 121).
	if is_open() and Pad.pad_accept(event, panel):
		get_viewport().set_input_as_handled()
		return
	if esc or start or back:
		if is_open():
			resume()
		elif build_menu != null and build_menu.is_open:
			build_menu._really_close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	add_child(panel)
	# THE NEW LOOK (version 135, the menus build kit's pause.png): no plate, the world dimmed, the title over a list of
	# words; the one you are on in a pale gold frame. The Buttons are still there for the focus, the mouse and A, but
	# drawn by `_draw_menu` (they show nothing of their own).
	var items: Array = [["Resume", resume], ["Settings", open_settings], ["Back to title" if pauses else "Leave the game", _title], ["Quit game", _quit]]
	if pauses:
		# The lab is not there online: both computers must have the same numbers.
		items.insert(2, ["Lab", func(): lab_pressed.emit()])
	var empty := StyleBoxEmpty.new()
	for k in items.size():
		var b := Button.new()
		b.text = str(items[k][0]).to_upper()
		b.set_meta("words", str(items[k][0]))
		b.focus_mode = Control.FOCUS_ALL
		b.position = Vector2(LIST.x - 9.0, LIST.y + k * STEP - 4.0)
		b.size = Vector2(FRAME_W, 19)
		b.clip_text = true
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(state, empty)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, Color(0, 0, 0, 0))
		b.pressed.connect(items[k][1])
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func(): art.queue_redraw())
		panel.add_child(b)
		buttons.append(b)
		if first_button == null:
			first_button = b
	art = Control.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_menu)
	panel.add_child(art)
	panel.move_child(art, 0)   # under the (empty) buttons, so they keep the mouse


const LIST := Vector2(260, 135)   # the first row's words (dots)
const STEP := 22.0
const FRAME_W := 159.0

var buttons: Array = []
var art: Control
var settings          # scripts/ui/settings_screen.gd, made the first time


func _draw_menu() -> void:
	Plain.dim(art, Plain.PAUSE_DIM)
	var title := "PAUSED" if pauses else "MENU"
	Plain.text(art, Vector2(320.0 - Plain.width(title, "big") * 0.5, 85.0), title, "big", Plain.HEAD)
	for k in buttons.size():
		var b: Button = buttons[k]
		var at := Vector2(LIST.x, LIST.y + k * STEP)
		var on := b.has_focus()
		if on:
			Plain.box(art, Rect2(at.x - 9.0, at.y - 4.0, FRAME_W, 19.0), 8, Color(Plain.SEL, 24.0 / 255.0), Color(Plain.SEL, 200.0 / 255.0), 2)
		Plain.text(art, at + Vector2(0, -1.0 if on else 0.0), str(b.get_meta("words")), "bold" if on else "text", Plain.CREAM if on else Plain.DIM)
	Plain.prompts(art, Vector2(LIST.x, LIST.y + buttons.size() * STEP + 16.0), foot_items())


func foot_items() -> Array:
	return [["pad_a", "choose"], ["pad_b", "back"]] if LastTouch.on_pad() else [["mouse_left", "choose"], ["esc", "back"]]


func is_open() -> bool:
	return panel.visible


func open() -> void:
	panel.visible = true
	if pauses:
		get_tree().paused = true
	first_button.grab_focus()
	art.queue_redraw()
	opened.emit()


func resume() -> void:
	if settings != null:
		settings.visible = false
	panel.visible = false
	if pauses:
		get_tree().paused = false
	resumed.emit()


## "Settings": the Settings screen over the dimmed game, the list hidden until it closes.
func open_settings() -> void:
	if settings == null:
		settings = SettingsScreen.new()
		add_child(settings)
		settings.closed.connect(_settings_closed)
	art.visible = false
	for b in buttons:
		(b as Button).visible = false
	settings.open()


func _settings_closed() -> void:
	art.visible = true
	for b in buttons:
		(b as Button).visible = true
	(buttons[1] as Button).grab_focus()
	art.queue_redraw()


## True where Start should pause (the cave). In the arena Start pauses the enemies.
var pad_start := false


func _title() -> void:
	resume()
	to_title.emit()


func _quit() -> void:
	quitting.emit()
	get_tree().quit()
