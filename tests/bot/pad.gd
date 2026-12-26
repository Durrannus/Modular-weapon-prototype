extends RefCounted
## A pretend controller for the test bot (tests/bot/play.gd): it presses buttons and pushes sticks through
## Godot's own input, exactly as a pad plugged into the computer would. So every press goes the way Darren's
## Steam Deck presses go: the title screen, the menus and the player's controls all read it the same way.

const DEVICE := 0

var tree: SceneTree
var device := DEVICE    # (batch 9's second player is a second pretend controller, device 1)
var held := {}          # button -> true while it is held down
var sticks := {}        # axis -> value


func _init(tree_: SceneTree, device_ := DEVICE) -> void:
	tree = tree_
	device = device_


func _button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e)
	if down:
		held[b] = true
	else:
		held.erase(b)


func _axis(a: JoyAxis, v: float) -> void:
	if is_equal_approx(float(sticks.get(a, 0.0)), v):
		return
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	sticks[a] = v


func frames(n: int) -> void:
	for i in n:
		await tree.physics_frame


## A quick press: down for a few ticks, then up, then a few ticks before anything else.
func press(b: JoyButton, hold_ticks := 4, after := 6) -> void:
	_button(b, true)
	await frames(hold_ticks)
	_button(b, false)
	await frames(after)


func hold(b: JoyButton) -> void:
	_button(b, true)


func release(b: JoyButton) -> void:
	if held.has(b):
		_button(b, false)


## The left stick, pushed this way (length 0 to 1).
func walk(v: Vector2) -> void:
	v = v.limit_length(1.0)
	_axis(JOY_AXIS_LEFT_X, v.x)
	_axis(JOY_AXIS_LEFT_Y, v.y)


## The right stick (aiming).
func aim(v: Vector2) -> void:
	v = v.limit_length(1.0)
	_axis(JOY_AXIS_RIGHT_X, v.x)
	_axis(JOY_AXIS_RIGHT_Y, v.y)


## Everything let go, sticks back in the middle.
func let_go() -> void:
	for b in held.keys():
		_button(b, false)
	walk(Vector2.ZERO)
	aim(Vector2.ZERO)
