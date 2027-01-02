extends SceneTree
## THE CONTROLLER'S RUMBLE (version 181, scripts/rumble.gd), counted call by call: who feels it and on which controller, what wins,
## what stops it, what is never felt; then in a real fight, at a boss's slam, a keg and a tool; and that the game comes out the same
## with it and without. What only a hand can tell (is it too strong?) is for the lab's page. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/rumble.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Rumble := preload("res://scripts/rumble.gd")
const Settings := preload("res://scripts/settings.gd")
const Net := preload("res://scripts/net/net.gd")
const Sim := preload("res://scripts/sim.gd")
const Lab := preload("res://scripts/lab.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const Make := preload("res://scripts/foes/make.gd")
const Guardian := preload("res://scripts/cave/guardian.gd")
const Crown := preload("res://scripts/foes/rattlecrown.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const HOME := Vector2(900, 560)
const SWORD := ["iron_falchion", "wrapped_grip", "plain_pommel"]
const HAMMER := ["iron_maul", "bound_haft", "plain_weight"]
const BOW := ["iron_shortbow", "wrapped_bow_grip", "plain_string", "iron_arrows"]

## A controller whose buttons the check presses.
class Pad extends "res://scripts/player_input.gd":
	func poll() -> void:
		pass

## As much of a player as the rumble asks for.
class Body extends Node2D:
	var input
	var index := 0
	var is_down := false
	var max_hp := 100.0
	var hammer := false
	var heft := 1.0
	func _is_hammer() -> bool:
		return hammer
	func _heft() -> float:
		return heft

## An online game, as far as the rumble asks.
class Line extends Node:
	var playing := true
	var my_index := 0
	var local
	var open := false
	func menu_open() -> bool:
		return open

var told: Array = []
var fails := 0
var checks := 0
var m
var p
var swung := 0                      # how far into its chain the last fight came


func _init() -> void:
	Rumble.told = told
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _run() -> void:
	await physics_frame
	_book()
	_alone()
	await _who()
	await _strongest()
	await _stops()
	await _never_back()
	await _near_and_hurt()
	await _setting()
	await _online()
	_lab()
	await _fights()
	await _same()
	await _guardian()
	await _highlands()
	print("%s  rumble: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The script by itself ------------------------------------------------------------------------------------------------------

func _much(what: String) -> float:
	return float(Rumble.BOOK[what]["strong"]) + 0.5 * float(Rumble.BOOK[what]["weak"])


func _book() -> void:
	var wrong: Array = []
	for what in Rumble.BOOK:
		var r: Dictionary = Rumble.BOOK[what]
		if float(r["weak"]) < 0.0 or float(r["weak"]) > 1.0 or float(r["strong"]) < 0.0 or float(r["strong"]) > 1.0 or float(r["secs"]) < 0.05 or float(r["secs"]) > 0.3:
			wrong.append(what)
	_check(wrong.is_empty(), "every rumble lasts 0.05 to 0.3 seconds and is within what a motor takes %s" % str(wrong))
	var order := ["tool", "hit", "heavy", "hammer", "slam"]
	_check(range(1, order.size()).all(func(k): return _much(order[k]) > _much(order[k - 1])), "a tool is lightest, then a blow, a heavy one, a hammer, a hammer's finisher")
	_check(_much("keg") >= _much("hurt") and _much("wyrm") >= _much("hurt"), "a keg and the Wyrm are the strongest")


## One script asks the controllers to shake, and it touches nothing of the game's.
func _alone() -> void:
	var others: Array = []
	var asked := {}
	for path in _scripts("res://scripts"):
		var code := FileAccess.get_file_as_string(path)
		if code.contains("joy_vibration") and not path.ends_with("/rumble.gd"):
			others.append(path)
		for w in RegEx.create_from_string("Rumble\\.(?:feel|near)\\([^\\n]*").search_all(code):
			for q in RegEx.create_from_string("\"([a-z]+)\"").search_all(w.get_string()):
				asked[q.get_string(1)] = true
	_check(others.is_empty(), "rumble.gd is the only script that shakes a controller %s" % str(others))
	var strange := asked.keys().filter(func(w): return not Rumble.BOOK.has(w))
	_check(strange.is_empty(), "what is asked for is in the book %s" % str(strange))
	var code := FileAccess.get_file_as_string("res://scripts/rumble.gd")
	_check(not code.contains("Sim.") and not code.contains("rand"), "it throws no dice")
	_check(not FileAccess.get_file_as_string("res://scripts/game_base.gd").contains("Rumble"), "nothing of it is in the state two computers compare")


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out


func _body(kind: String, device := 0, index := 0) -> Body:
	var b := Body.new()
	b.input = PlayerInput.make(kind, device)
	b.index = index
	b.add_to_group("player")
	root.add_child(b)
	return b


## Everything quiet again, and the count at nothing.
func _quiet() -> void:
	await _frames(40)
	told.clear()


func _who() -> void:
	var b := _body("any")
	await _quiet()
	Rumble.feel(b, "hurt")
	await _frames(2)
	_check(told.is_empty(), "on mouse and keys nothing is felt")
	b.input.using_pad = true
	b.input.pad_seen = 3
	Rumble.feel(b, "hurt")
	await _frames(1)
	_check(told.size() == 1 and told[0][1] == 3, "on a controller it is felt on the one touched last")
	_check(is_equal_approx(Input.get_joy_vibration_strength(3).y, 0.9) and Input.get_joy_vibration_strength(0) == Vector2.ZERO, "Godot is asked for just that, and for no other controller")
	await _quiet()
	for kind in ["kbm", "script", "net"]:
		b.input.kind = kind
		Rumble.feel(b, "hurt")
	await _frames(1)
	_check(told.is_empty(), "nor for keyboard only, a check's player or a partner's")
	b.free()
	var goblin := Node2D.new()
	root.add_child(goblin)
	Rumble.feel(goblin, "rune")
	goblin.free()
	Rumble.feel(null, "break")
	await _frames(1)
	_check(told.is_empty(), "nor for a goblin's rune, or a blow that is nobody's")
	var one := _body("pad", 0, 0)
	var two := _body("pad", 1, 1)
	Rumble.feel(two, "hit")
	await _frames(1)
	_check(told.size() == 1 and told[0][1] == 1, "two controllers: what the second player does, the second feels")
	Rumble.feel(one, "slam")
	await _frames(1)
	_check(told.size() == 2 and told[1][1] == 0 and Input.get_joy_vibration_strength(1).y < 0.3, "and the first player's hammer is the first's alone")
	one.free()
	two.free()


func _strongest() -> void:
	var b := _body("pad")
	await _quiet()
	for what in ["hit", "hit", "slam", "tool", "hit"]:
		Rumble.feel(b, what)
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "slam", "five things in one tick are one rumble, the strongest %s" % str(told))
	Rumble.feel(b, "hit")
	Rumble.feel(b, "slam")
	await _frames(1)
	_check(told.size() == 1, "nothing weaker and nothing equal cuts in on it")
	Rumble.feel(b, "keg")
	await _frames(1)
	_check(told.size() == 2 and told[1][2] == "keg" and told[1][4] <= 1.0, "something stronger does, in its place and not on top")
	await _quiet()
	for i in 120:      # two seconds of blows, one each tick
		Rumble.feel(b, "hit")
		await physics_frame
	var on := 0.0
	for c in told:
		on += float(c[5])
	_check(on < 2.0 * 0.66 and told.size() > 5, "blows every tick for two seconds are still single knocks (%d, %.1f s in all)" % [told.size(), on])
	b.free()


## It starts, then `stop` happens: silent by the next frame, and no more comes.
func _stopped(b, name: String, stop: Callable, undo := Callable()) -> void:
	await _quiet()
	Rumble.feel(b, "keg")
	await _frames(1)
	var went: bool = told.size() == 1 and Input.get_joy_vibration_strength(0).y > 0.5
	stop.call()
	await process_frame
	await process_frame
	var silent := Input.get_joy_vibration_strength(0) == Vector2.ZERO
	if is_instance_valid(b):
		Rumble.feel(b, "keg")
	await _frames(1)
	_check(went and silent and told.size() == 1, "%s stops it at once, and nothing new comes" % name)
	if undo.is_valid():
		undo.call()


func _stops() -> void:
	var b := _body("any")
	b.input.using_pad = true
	await _stopped(b, "the pause", func(): paused = true, func(): paused = false)
	await _stopped(b, "an open screen", func(): b.input.menu = true, func(): b.input.menu = false)
	await _stopped(b, "falling", func(): b.is_down = true, func(): b.is_down = false)
	await _stopped(b, "touching the mouse", func(): b.input.using_pad = false, func(): b.input.using_pad = true)
	await _stopped(b, "the window going behind another", func(): root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT), func(): root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN))
	await _quiet()
	Rumble.feel(b, "keg")
	await _frames(1)
	Rumble.still(b)
	_check(told.size() == 1 and Input.get_joy_vibration_strength(0) == Vector2.ZERO, "a fall stops it in the same tick")
	await _quiet()
	Rumble.feel(b, "keg")
	await _frames(1)
	Rumble._node.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(told.size() == 1 and Input.get_joy_vibration_strength(0) == Vector2.ZERO, "closing the game stops it")
	await _stopped(b, "leaving the land", func(): b.queue_free())


## The window was said to be behind, and nobody ever says it is back.
func _never_back() -> void:
	var b := _body("pad")
	var press := InputEventJoypadButton.new()
	press.pressed = true
	press.button_index = JOY_BUTTON_X
	var was := Rumble.gaming_mode
	for row in [[false, false, false, "behind for good it stays still, whatever is pressed"], [true, false, true, "a press while the window is in front after all brings it back"],
			[false, true, true, "and in a Deck's Gaming Mode the press alone does"]]:
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _quiet()
		Rumble.front = row[0]
		Rumble.gaming_mode = row[1]
		Rumble.feel(b, "hit")
		await _frames(1)
		var before := told.size()
		Rumble._node._last_pad = 0
		_check(Rumble.try_out("hit").contains("isn't in front"), "(behind: the lab's Play says so)")
		root.push_input(press)
		Rumble.feel(b, "hit")
		await _frames(1)
		_check(before == 0 and (told.size() == 1) == row[2], row[3])
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _quiet()
	Rumble.front = false
	Rumble.gaming_mode = false
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	root.push_input(click)
	_check(not Rumble._node._behind, "a click does too: only the window in front is given one")
	Rumble.front = null
	Rumble.gaming_mode = was
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	b.free()


func _near_and_hurt() -> void:
	var b := _body("pad")
	var felt: Array = []
	for far in [0.0, 150.0, 350.0, 500.0, 600.0]:
		await _quiet()
		b.position = Vector2(far, 0)
		Rumble.near(Vector2.ZERO, "keg")
		await _frames(1)
		felt.append(0.0 if told.is_empty() else told[0][4])
	_check(felt[0] == 1.0 and felt[1] == 1.0 and felt[2] < 0.7 and felt[3] < felt[2] and felt[3] > 0.0 and felt[4] == 0.0, "a keg fades with distance, to nothing %s" % str(felt))
	felt.clear()
	for amount in [2.0, 12.0, 25.0, 80.0]:
		await _quiet()
		Rumble.hurt(b, amount, Vector2(5, 5), null)
		await _frames(1)
		felt.append(told[0][4] if not told.is_empty() else 0.0)
	_check(felt[0] > 0.2 and felt[1] > felt[0] and felt[2] > felt[1] and felt[3] == felt[2], "a harder hit is felt harder %s" % str(felt))
	await _quiet()
	Rumble.hurt(b, 20.0, Vector2.INF, null)
	await _frames(1)
	_check(told.is_empty(), "what hurts from nowhere (cold water) is not felt")
	b.free()


func _setting() -> void:
	Settings.file = "user://rumble_check.cfg"
	_check(Settings.DEFAULTS["rumble"] == 1.0, "the setting is on to begin with")
	var b := _body("pad")
	await _quiet()
	Settings.set_value("rumble", 0.5)
	Rumble.feel(b, "hurt")
	await _frames(1)
	_check(told.size() == 1 and is_equal_approx(told[0][4], 0.45), "at half it is half as strong")
	Settings.set_value("rumble", 0.0)
	_check(Input.get_joy_vibration_strength(0) == Vector2.ZERO, "turned to nothing it stops")
	await _quiet()
	for what in Rumble.BOOK:
		Rumble.feel(b, what)
	Rumble.near(b.position, "keg")
	await _frames(2)
	_check(told.is_empty(), "and nothing is felt at all")
	var press := InputEventJoypadButton.new()
	press.device = 2
	press.pressed = true
	press.button_index = JOY_BUTTON_DPAD_RIGHT
	root.push_input(press)
	Settings.set_value("rumble", 0.8)
	await _frames(1)
	_check(told.size() == 1 and told[0][1] == 2, "moved with a controller, the slider is felt on that one %s" % str(told))
	await _quiet()
	Settings.set_value("shake", 0.5)
	await _frames(1)
	_check(told.is_empty(), "another slider is not")
	Settings.set_value("shake", 1.0)
	Settings.set_value("rumble", 1.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	b.free()


func _online() -> void:
	var line := Line.new()
	line.local = PlayerInput.make("any")
	line.local.using_pad = true
	line.local.pad_seen = 1
	root.add_child(line)
	Net.session = line
	var me := _body("net", 0, 0)
	var friend := _body("net", 0, 1)
	friend.input.using_pad = true
	await _quiet()
	Rumble.feel(friend, "slam")
	Rumble.hurt(friend, 50.0, Vector2(9, 9), null)
	await _frames(2)
	_check(told.is_empty(), "online a partner's blows and hurts are not felt here")
	Rumble.feel(me, "hit")
	await _frames(1)
	_check(told.size() == 1 and told[0][1] == 1, "my own are, on my own controller")
	await _quiet()
	Rumble.near(Vector2.ZERO, "keg")
	await _frames(1)
	_check(told.size() == 1, "a keg beside us both is one rumble here")
	line.open = true
	await process_frame
	await process_frame
	_check(Input.get_joy_vibration_strength(1) == Vector2.ZERO, "my open screen stops it")
	line.open = false
	line.local.using_pad = false
	await _quiet()
	Rumble.feel(me, "slam")
	await _frames(1)
	_check(told.is_empty(), "and on my mouse nothing is felt, whatever my partner holds")
	Net.session = null
	line.free()
	me.free()
	friend.free()


func _lab() -> void:
	Lab.setup()
	var rows := Lab.rows.filter(func(r): return r["page"] == "Rumble")
	_check(rows.size() == Rumble.BOOK.size() * 2 and "Rumble" in Lab.PAGES, "the lab has a strength and a length for each (%d rows)" % rows.size())
	Lab.set_value("rumble:BOOK/hit/share", 2.0, false)
	_check(float(Rumble.BOOK["hit"]["share"]) == 2.0, "changed there, it is changed in the game")
	Lab.reset("rumble:BOOK/hit/share")
	_check(float(Rumble.BOOK["hit"]["share"]) == 1.0, "and put back")
	_check(Rumble.try_out("keg") != "", "its button says what it did (%s)" % Rumble.try_out("keg"))


# --- In the game ---------------------------------------------------------------------------------------------------------------

func _arena(kind := "pad") -> void:
	if m != null:
		m.queue_free()
		await _frames(2)
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	await _frames(5)
	p = m.players[0]
	p.input = Pad.new()
	p.input.kind = kind
	p.input.using_pad = true
	m.spawning = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.unhurt = true


func _hand(parts: Array, line: Array) -> void:
	while line.size() < 4:
		line.append("")
	m.build.set_data(parts.slice(0, 3) + [line] + parts.slice(3))
	m.build.changed.emit()
	p._reset_combo()
	p.global_position = HOME
	p.input.stick_aim = Vector2.RIGHT
	p.aim_dir = Vector2.RIGHT
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]


func _slime(at: Vector2):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = at
	m.world.add_child(e)
	e.max_hp = 5000.0
	e.hp = 5000.0
	e.speed = 0.0
	return e


## Holds the attack for `n` ticks; what was felt. (Whoever stands there is put back each tick: a blow shoves them out of reach.)
func _swing(n: int) -> Array:
	await _quiet()
	var stood := {}
	for e in get_nodes_in_group("enemies"):
		stood[e] = e.position
	for i in n:
		for e in stood:
			e.position = stood[e]
		swung = maxi(swung, p.current_step + 1)
		p.input.attack_held = i < n - 20
		p.input.attack_pressed = i == 0
		await physics_frame
	p.input.attack_held = false
	await _frames(20)
	return told.map(func(c): return c[2])


func _fights() -> void:
	await _arena()
	_hand(SWORD, [])
	await _frames(40)
	p.input.move = Vector2.DOWN
	await _quiet()
	await _frames(40)
	p.input.move = Vector2.ZERO
	_check(told.is_empty(), "walking is not felt")
	_hand(SWORD, [])
	var got := await _swing(110)
	_check(got.is_empty() and swung >= 2, "nor are swings that miss %s" % str(got))
	for k in 5:
		_slime(HOME + Vector2(46, -40 + 20 * k))
	got = await _swing(24)
	_check(got == ["hit"], "one sweep through five enemies is one light knock %s" % str(got))
	got = await _swing(140)
	_check("hit" in got and "heavy" in got, "and a chain ends on a heavier one %s" % str(got))
	var frames := told.map(func(c): return c[0])
	_check(range(1, frames.size()).all(func(k): return frames[k] - frames[k - 1] >= 6), "never two on top of each other")
	_hand(HAMMER, [])
	await _frames(40)
	got = await _swing(200)
	_check("hammer" in got and "slam" in got and not "hit" in got, "a hammer lands harder, its finisher hardest %s" % str(got))
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	_hand(BOW, [])
	_slime(HOME + Vector2(150, 0))
	await _frames(40)
	got = await _swing(90)
	_check("hit" in got and not "hammer" in got, "an arrow is felt as it lands %s" % str(got))
	_hand(HAMMER, ["quake"])
	p.ability_charge = [1.0, 1.0, 1.0]
	for k in 4:
		_slime(HOME + Vector2(60 + 30 * k, 0))
	await _quiet()
	for i in 90:
		p.input.ability_pressed[0] = i == 2
		p.input.ability_held[0] = i >= 2 and i < 30
		await physics_frame
	got = told.map(func(c): return c[2])
	_check(got.count("rune") == 1, "a Quake through five enemies is one %s" % str(got))
	await _hits()


func _hits() -> void:
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	m.invincible = false
	p.unhurt = false
	p.invuln = 0.0
	await _quiet()
	p.take_damage(6.0, p.global_position + Vector2(20, 0))
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "hurt", "being hit is felt")
	p.take_damage(6.0, p.global_position + Vector2(20, 0))
	await _frames(1)
	_check(told.size() == 1, "a hit dodged through is not")
	p.invuln = 0.0
	await _quiet()
	p.take_damage(1.0)
	p.take_share(1.0)
	await _frames(1)
	_check(told.is_empty(), "nor cold water, nor what drips (poison, acid, a friend's share)")
	p._bulwark_burst(Color.WHITE)
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "break", "a guard breaking is")
	var brute = Make.make("scrap_brute")
	brute.position = HOME + Vector2(80, 0)
	m.world.add_child(brute)
	await _quiet()
	brute.Threat.dealer = p
	brute._break_shield()
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "break", "and a brute's shield that you break")
	brute.queue_free()
	await _quiet()
	p.invuln = 0.0
	p.take_damage(6.0, p.global_position + Vector2(20, 0))
	await _frames(1)
	p.invuln = 0.0
	p.take_damage(99999.0, p.global_position + Vector2(20, 0))
	await process_frame
	_check(told.size() == 1 and Input.get_joy_vibration_strength(0) == Vector2.ZERO, "knocked out: still at once")


## The same fight with the same dice, felt and not felt.
func _same() -> void:
	var was: Array = []
	for felt in [true, false]:
		await _arena("pad")
		_hand(HAMMER, ["quake"])
		await _frames(40)
		p.global_position = HOME
		m.invincible = false
		p.unhurt = false
		Rumble.STRENGTH = 1.0 if felt else 0.0
		Sim.seed_with(77)
		for k in 3:
			var e = _slime(HOME + Vector2(60 + 30 * k, -24 + 24 * k))
			e.speed = 60.0
		told.clear()
		var out: Array = []
		for i in 300:
			p.input.attack_held = i > 90 and i < 260
			p.input.attack_pressed = i == 91
			p.input.ability_pressed[0] = i == 5
			p.input.ability_held[0] = i >= 5 and i < 60
			await physics_frame
			out.append([p.global_position, p.hp, Sim.rng.state, get_nodes_in_group("enemies").map(func(e): return [e.hp, e.global_position])])
		_check(told.is_empty() != felt, "a fight %s (%d)" % ["with the rumble" if felt else "and one without", told.size()])
		if felt:
			was = out
		else:
			_check(was == out, "comes out the same, tick for tick and die for die")
	Rumble.STRENGTH = 1.0


func _guardian() -> void:
	await _arena()
	var g = Guardian.new()
	g.position = HOME + Vector2(200, 0)
	m.world.add_child(g)
	g.set_physics_process(false)
	p.global_position = HOME
	p.unhurt = true
	await _quiet()
	g._shake(9.0)
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "guardian", "the forge guardian's slam is felt")
	await _quiet()
	p.global_position = HOME + Vector2(-700, 0)
	g._shake(9.0)
	await _frames(1)
	_check(told.is_empty(), "and not from far off")
	g.queue_free()
	p.global_position = HOME
	var king = Crown.new()
	king.position = HOME + Vector2(120, 0)
	m.world.add_child(king)
	king.set_physics_process(false)
	await _quiet()
	king._slam()
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "crown", "Rattlecrown's slam is felt %s" % str(told))
	king.queue_free()
	var worm = Wyrm.new()
	worm.position = HOME + Vector2(0, 150)
	m.world.add_child(worm)
	worm.set_physics_process(false)
	worm.spot = HOME + Vector2(60, 150)
	await _quiet()
	worm._burst()
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "wyrm", "and the Wyrm breaking through %s" % str(told))
	await _ready_ticks()
	m.queue_free()
	m = null
	await _frames(2)


## A Snipe drawn until its ring closes: one short tick, and nothing of the shot itself when it hits nobody. And the hammer's
## Force filling up.
func _ready_ticks() -> void:
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	_hand(BOW, ["snipe"])
	await _frames(60)
	await _quiet()
	for i in 90:
		p.input.ability_pressed[0] = i == 2
		p.input.ability_held[0] = i >= 2 and i < 80
		await physics_frame
	var got := told.map(func(c): return c[2])
	_check(got == ["ready"], "a Snipe drawn all the way is one tick %s" % str(got))
	_hand(HAMMER, [])
	await _frames(40)
	await _quiet()
	p.meters._fill_by(1.0)
	await _frames(1)
	p.meters._fill_by(1.0)
	await _frames(20)
	got = told.map(func(c): return c[2])
	_check(got == ["ready"], "and so is a hammer's full Force %s" % str(got))


func _highlands() -> void:
	Painter.load_kit()
	var g = Highlands.new()
	g.inputs = [Pad.new()]
	g.inputs[0].kind = "pad"
	g.inputs[0].using_pad = true
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	p = g.players[0]
	p.unhurt = true
	var keg = g.quarry.kegs[0]
	p.global_position = g.quarry._world(keg.at) + Vector2(0, 60)
	await _quiet()
	g.quarry._blast(keg)
	await _frames(1)
	_check(told.size() == 1 and told[0][2] == "keg", "a keg going off beside you is felt %s" % str(told))
	var h = g.tools.hands[0]
	h.belt["pickaxe"] = "tin"
	h.tool = g.tools.TOOLS.find("pickaxe")
	var at := _rock_face(g)
	p.global_position = (Vector2(at) + Vector2(0.5, 1.6)) * g.tools.TILE
	p.input.stick_aim = Vector2.UP
	p.stowed = true
	await _quiet()
	for i in 60:
		p.input.attack_held = i < 30
		p.input.attack_pressed = i == 0
		await physics_frame
	var got := told.map(func(c): return c[2])
	_check(not got.is_empty() and got.all(func(w): return w == "tool"), "a pickaxe that bites is felt, lightly %s" % str(got))
	p.input.stick_aim = Vector2.DOWN
	await _quiet()
	for i in 60:
		p.input.attack_held = i < 30
		p.input.attack_pressed = i == 0
		await physics_frame
	_check(told.is_empty(), "and one swung at nothing is not %s" % str(told))
	g.free()


## A piece of rock with two dug or open tiles under it.
func _rock_face(g) -> Vector2i:
	var c: Vector2i = Vector2i((p.global_position / g.tools.TILE).floor())
	for r in range(2, 120):
		for x in range(c.x - r, c.x + r + 1):
			for y in [c.y - r, c.y + r]:
				if g.map.inside(x, y) and g.map.is_rock(x, y) and not g.map.fixed(x, y) and not g.map.is_rock(x, y + 1) and not g.map.is_rock(x, y + 2) and not g.map.is_rock(x, y + 3) and g.map.walkable(x, y + 1) and g.map.walkable(x, y + 2):
					return Vector2i(x, y)
	return c
