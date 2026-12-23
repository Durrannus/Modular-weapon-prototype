extends SceneTree
## The controller's buttons are read in one place, scripts/input_setup.gd (the InputMap), by everybody, and Start closes
## what is open before it pauses. Prints PASS / FAIL.
##
##   godot --headless --path . --fixed-fps 60 -s tests/pad_buttons.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Pad := preload("res://scripts/input_setup.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")

## Which button does what, as it was before it was all read from the list (nothing has moved).
const TODAY := {
	"attack": [JOY_BUTTON_X], "dash": [JOY_BUTTON_A], "interact": [JOY_BUTTON_Y], "reload": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START],
	"ability1": [JOY_BUTTON_RIGHT_SHOULDER], "ability2": [JOY_BUTTON_LEFT_SHOULDER], "ability3": [JOY_BUTTON_B],
	"tool_next": [JOY_BUTTON_BACK, JOY_BUTTON_DPAD_RIGHT], "tool_prev": [JOY_BUTTON_DPAD_LEFT], "bar_weapon": [JOY_BUTTON_DPAD_UP], "bar_back": [JOY_BUTTON_DPAD_DOWN],
	"inventory": [JOY_BUTTON_LEFT_STICK], "whole_map": [JOY_BUTTON_RIGHT_STICK], "swap_weapon": [JOY_BUTTON_RIGHT_STICK], "build": [JOY_BUTTON_Y], "menu_back": [JOY_BUTTON_B],
}
const SPARE := JOY_BUTTON_PADDLE1        # (a button nothing uses, to move things to)

var checks := 0
var fails := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _run() -> void:
	await process_frame
	_table()
	await _moved()
	for kind in ["any", "pad"]:
		await _start(kind)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _event(button: int, down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = button as JoyButton
	e.pressed = down
	return e


func _button(button: int) -> void:
	Input.parse_input_event(_event(button, true))
	await _frames(3)
	Input.parse_input_event(_event(button, false))
	await _frames(3)


# --- The list -----------------------------------------------------------------------------------

func _table() -> void:
	for name in TODAY:
		var has: Array = InputMap.action_get_events(name).filter(func(e): return e is InputEventJoypadButton).map(func(e): return int(e.button_index))
		_check(has == TODAY[name], "%s is on the buttons it always was (%s)" % [name, has])
		var wrong := 0
		for b in JOY_BUTTON_DPAD_RIGHT + 1:
			if Pad.is_pad(_event(b, true), name) != (b in TODAY[name]):
				wrong += 1
		_check(wrong == 0, "%s answers to those and to no other" % name)
	# Nobody reads the player's buttons past the list. (Inside a menu A, B, X, Y and the cross are the menu's own.)
	for file in ["player_input.gd", "game_base.gd", "main.gd", "ui/pause_menu.gd", "highlands/charts.gd", "highlands/highlands.gd", "cave/crate_screen.gd"]:
		var src := FileAccess.get_file_as_string("res://scripts/" + file)
		_check(src != "" and not src.contains("JOY_BUTTON_"), "%s names no button of its own" % file)


## A button moved in the list is moved for one player on their own and for two alike, and the old one does nothing.
func _moved() -> void:
	var both: Array = []
	for kind in ["any", "pad"]:
		var inp = PlayerInput.make(kind)
		inp.tools = true
		both.append(inp)
	for name in ["attack", "dash", "interact", "ability1", "ability2", "ability3", "tool_prev", "bar_weapon"]:
		var kept: Array = InputMap.action_get_events(name)
		var old := 0
		for e in kept:
			if e is InputEventJoypadButton:
				old = e.button_index
				InputMap.action_erase_event(name, e)
		var fresh := InputEventJoypadButton.new()
		fresh.device = -1
		fresh.button_index = SPARE
		InputMap.action_add_event(name, fresh)
		for b in [old, SPARE]:
			Input.parse_input_event(_event(b, true))
			await _frames(1)
			for inp in both:
				inp.feed(_event(b, true))
				_check(inp._held(name) == (b == SPARE) and inp._latched[name] == (b == SPARE), "%s moved: button %d %s it (%s)" % [name, b, "works" if b == SPARE else "no longer works", inp.kind])
				for n in inp._latched:
					inp._latched[n] = false
			Input.parse_input_event(_event(b, false))
			await _frames(1)
		InputMap.action_erase_events(name)
		for e in kept:
			InputMap.action_add_event(name, e)
	# The equipment bar's own only where there is a bar.
	for inp in both:
		inp.tools = false
		_check(not inp._event_is(_event(JOY_BUTTON_DPAD_LEFT, true), "tool_prev"), "no bar: the cross does nothing to it (%s)" % inp.kind)


# --- Start closes what is open -------------------------------------------------------------------

func _start(kind: String) -> void:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make(kind, 0)]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(10)
	var packs = g.packs
	var menu = g.pause_menu
	for how in ["opened", "on the Character page", "with a thing picked up", "at once"]:
		await _button(JOY_BUTTON_LEFT_STICK)
		_check(packs.is_open(0) and paused, "%s: the inventory opens" % kind)
		if how != "at once":
			await _frames(12)
		if how == "on the Character page":
			await _button(JOY_BUTTON_RIGHT_SHOULDER)
		elif how == "with a thing picked up":
			g.tools.bag_of(0).add("wood", 3)
			await _button(JOY_BUTTON_A)
		var had: int = g.tools.bag_of(0).count("wood")
		await _button(JOY_BUTTON_START)
		_check(not packs.any_open() and not menu.is_open() and not paused, "%s: Start closes the inventory (%s), and the game goes on" % [kind, how])
		_check(g.tools.bag_of(0).count("wood") == had, "(nothing is lost)")
		packs.close_all()
		menu.resume()
		await _frames(4)
	await _button(JOY_BUTTON_START)
	_check(menu.is_open() and paused, "%s: with nothing open Start pauses" % kind)
	await _button(JOY_BUTTON_START)
	_check(not menu.is_open() and not paused, "and goes on again")
	paused = false
	g.queue_free()
	await _frames(3)
