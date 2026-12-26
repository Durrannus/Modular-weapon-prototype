extends RefCounted
## A real mouse, keyboard and controller for the checks: every press goes in at the front door (`Input.parse_input_event`),
## so whatever stands in its way in the game stands in its way here. Places are the screen's own dots (640 x 360).
##
##     var hands := Presses.new(self)
##     await hands.click(packs.chest_rect(0, 1).get_center())

var tree: SceneTree


func _init(tree_: SceneTree) -> void:
	tree = tree_


func frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _at(event: InputEventMouse, at: Vector2) -> InputEventMouse:
	event.position = tree.root.get_screen_transform() * at      # (the window's own pixels)
	event.global_position = event.position
	return event


## `held`: with the left button down (a slider being dragged).
func point(at: Vector2, held := false) -> void:
	if DisplayServer.get_name() != "headless":
		Input.warp_mouse(tree.root.get_screen_transform() * at)       # (in a window the game asks the real pointer too)
	var e: InputEventMouseMotion = _at(InputEventMouseMotion.new(), at)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Input.parse_input_event(e)
	await frames(3)


func mouse(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e: InputEventMouseButton = _at(InputEventMouseButton.new(), at)
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	await frames(2)


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await point(at)
	await mouse(at, true, button)
	await mouse(at, false, button)
	await frames(2)


## `letter`: what the key writes, for a name being typed.
func key(code: Key, down: bool, letter := "") -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.unicode = letter.unicode_at(0) if letter != "" else 0
	Input.parse_input_event(e)
	await frames(2)


func tap(code: Key, letter := "") -> void:
	await key(code, true, letter)
	await key(code, false, letter)


func write(word: String) -> void:
	for letter in word:
		await tap(OS.find_keycode_from_string(letter.to_upper()), letter)


func pad(button: JoyButton, down: bool, device := 0) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	e.device = device
	Input.parse_input_event(e)
	await frames(2)


func pad_tap(button: JoyButton, device := 0) -> void:
	await pad(button, true, device)
	await pad(button, false, device)


func stick(axis: JoyAxis, value: float, device := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = device
	Input.parse_input_event(e)
	await frames(2)
