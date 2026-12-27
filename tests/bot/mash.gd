extends RefCounted
## BATCH 12, BUTTON MASHING AND SAVING AT AWKWARD MOMENTS (Darren, 17 December 2026: "add all that"; 18 December:
## "build them all").
##
## MASHING: every button and stick of the pretend controller pressed at random, fast, for a while, in a few places:
## the cave mouth (the forge, the stations and Pip's spot are all in reach of A), out on the moor, in the middle of a
## fight with goblins, and with the inventory open. After each, the bot backs out of whatever opened (B), puts away
## any card (A) and checks the player can still walk. Anything that stops the game, a script error, or a player who
## cannot move afterwards is reported. (Quit game in the pause menu is the one press it holds back: it would close the
## game. Back to title is fine: the bot loads the game again and goes on.)
##
## SAVING AT AWKWARD MOMENTS: Start, Back to title (which saves) in the middle of things, then the same character and
## world loaded again, and checked: mid-swing, mid-dodge, while mining a rock, in the middle of a fight, while
## knocked down, and with the inventory open. After loading: the game is there, the player is standing and can walk,
## health is a sane number, and the bag is what it was.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- mash seed=424242 out=..
##   tests/bot/mash.sh

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Debug := preload("res://tests/bot/debug.gd")

const BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const MASH_SECONDS := 40.0

var b
var mashes: Array = []           # [{where, presses, opened: {screen: n}, titles, quits_held, ok}]
var saves: Array = []            # [{moment, ok, notes}]


func _init(bot) -> void:
	b = bot


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false
	b._player().knocked_out.connect(func(_p): b.falls += 1)
	var home: Vector2 = b._player().spawn_point

	b._begin("Mashing at the cave mouth (forge, stations and Pip's spot in reach)", "Mashing and awkward saves")
	await _mash("the cave mouth", home)
	b._end()
	b._begin("Mashing out on the moor", "Mashing and awkward saves")
	await _mash("the moor", b._open_ground())
	b._end()
	b._begin("Mashing in the middle of a fight", "Mashing and awkward saves")
	await _mash("a fight with goblins", Vector2.INF, true)
	b._end()
	b._begin("Mashing with the inventory open", "Mashing and awkward saves")
	await _mash("the inventory", home, false, true)
	b._end()

	for m in ["mid-swing", "mid-dodge", "while mining", "in a fight", "while knocked down", "with the inventory open"]:
		b._begin("Back to title %s, then load" % m, "Mashing and awkward saves")
		await _save_at(m)
		b._end()


# --- Mashing -----------------------------------------------------------------------------------

func _mash(where: String, at: Vector2, fight := false, inventory := false) -> void:
	var g = b._game()
	var r := {"where": where, "presses": 0, "opened": {}, "titles": 0, "quits_held": 0, "ok": true}
	b.dbg.heal(0)
	if fight:
		var gr: Dictionary = b._pick_group(["goblins"])
		if gr.is_empty():
			b._fail("no goblins left to mash beside")
			return
		at = b._stand_near(gr["home"], 5)
	if at != Vector2.INF:
		b.dbg.teleport(0, at)
		b._skip = 3
	await b.pad.frames(20)
	await b._clear_cards()
	await b._close_screens()
	if inventory:
		await b.pad.press(JOY_BUTTON_LEFT_STICK)     # (the inventory opens on the left stick's click)
	var t := 0.0
	while t < MASH_SECONDS:
		g = b._game()
		if g == null:
			# Back on the title (mashing went through Back to title): load the game again and go on.
			r["titles"] += 1
			b._remember()
			await b._load_game()
			if b._game() == null:
				b._fail("after mashing went back to the title, the game would not load again")
				r["ok"] = false
				break
			continue
		for s in b._open_screens():
			r["opened"][s] = int(r["opened"].get(s, 0)) + 1
		var btn: int = BUTTONS[b.rng.randi() % BUTTONS.size()]
		if btn == JOY_BUTTON_A and g.pause_menu.is_open() and b._focused().to_upper() == "QUIT GAME":
			r["quits_held"] += 1
			btn = JOY_BUTTON_B
		if b.rng.randf() < 0.3:
			b.pad.walk(Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf())
		if b.rng.randf() < 0.3:
			b.pad.aim(Vector2.from_angle(b.rng.randf() * TAU))
		var hold: int = 1 + b.rng.randi() % 8
		var gap: int = b.rng.randi() % 6
		await b.pad.press(btn, hold, gap)
		r["presses"] += 1
		t += float(hold + gap) / 60.0
		if not b.paused and b.rng.randf() < 0.05:
			await b.pad.frames(30)            # (now and then a breath, so things that take a moment can start)
			t += 0.5
	b.pad.let_go()
	r["ok"] = r["ok"] and await _recover(where)
	mashes.append(r)
	var opened: Array = []
	for s in r["opened"]:
		opened.append(s)
	b._note("%d presses in %.0f s; screens that came up: %s%s%s" % [r["presses"], MASH_SECONDS, ", ".join(opened) if not opened.is_empty() else "none",
		"; went back to the title %d time(s) and loaded again" % r["titles"] if r["titles"] else "",
		"; Quit game held back %d time(s)" % r["quits_held"] if r["quits_held"] else ""])


## Out of whatever is open, cards away, then a short walk: does the player move?
func _recover(where: String) -> bool:
	var g = b._game()
	if g == null:
		b._fail("after mashing at %s there is no game" % where)
		return false
	for k in 4:
		if b._open_screens().is_empty() and not g.ui.busy():
			break
		await b._clear_cards()
		await b._close_screens()
	if not b._open_screens().is_empty():
		b._fail("GAME BUG: after mashing at %s, %s would not close with B" % [where, ", ".join(b._open_screens())])
		return false
	if b.paused:
		b._fail("GAME BUG: after mashing at %s the game stayed paused with nothing open" % where)
		return false
	var p = b._player()
	if p.is_down:
		await b._until(func(): return not p.is_down, 15.0)
	if g.get("room") != null and g.room != null and g.room.holds(0):
		b._note("the mashing took the player down into the forge room (Y at the door)")
		if not await b._up_from_forge(0):
			return false
	b.dbg.heal(0)
	var at0: Vector2 = p.global_position
	var moved := 0.0
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		b.pad.walk(dir)
		await b.pad.frames(30)
		moved = maxf(moved, p.global_position.distance_to(at0))
	b.pad.walk(Vector2.ZERO)
	if moved < 12.0:
		b._fail("GAME BUG: after mashing at %s the player cannot walk (frozen: %s)" % [where, str(p.frozen)])
		b._why_still()
		return false
	b._note("afterwards everything closed and the player walks")
	return true


# --- Saving at awkward moments ---------------------------------------------------------------

func _save_at(moment: String) -> void:
	var g = b._game()
	var p = b._player()
	var r := {"moment": moment, "ok": true}
	b.dbg.heal(0)
	await b._clear_cards()
	await b._close_screens()
	var home: Vector2 = p.spawn_point
	match moment:
		"mid-swing":
			b.dbg.teleport(0, b._open_ground())
			await b.pad.frames(10)
			if not g.tools.weapon_in_hand(0):
				await b.pad.press(JOY_BUTTON_DPAD_UP)
			b.pad.hold(JOY_BUTTON_X)
			await b.pad.frames(9)
		"mid-dodge":
			b.dbg.teleport(0, b._open_ground())    # (by the forge, A would open it: a known bug, not this check)
			b._skip = 3
			await b.pad.frames(10)
			b.pad.walk(Vector2.RIGHT)
			b.pad.hold(JOY_BUTTON_A)
			await b.pad.frames(4)
		"while mining":
			var face: Array = b._find_face(LandMap.ROCK)
			if not face.is_empty():
				b.dbg.teleport(0, Nav.middle_of(face[1]))
				await b.pad.frames(10)
				await b._take("pickaxe")
				b.pad.aim((Nav.middle_of(face[0]) - p.global_position).normalized())
				b.pad.hold(JOY_BUTTON_X)
				await b.pad.frames(40)
		"in a fight":
			var gr: Dictionary = b._pick_group(["goblins", "hounds"])
			if not gr.is_empty():
				b.dbg.teleport(0, b._stand_near(gr["home"], 4))
				b._skip = 3
				await b._until(func(): return g.foes.packs.has(gr["i"]), 6.0)
				if g.foes.packs.has(gr["i"]):
					g.foes.packs[gr["i"]].wake()
				await b.pad.frames(120)
		"while knocked down":
			p.take_damage(p.max_hp * 3.0, p.global_position + Vector2(10, 0))
			await b.pad.frames(20)
			if not p.is_down:
				b._note("(the player was not knocked down by the debug blow: %s)" % str(p.hp))
		"with the inventory open":
			await b.pad.press(JOY_BUTTON_LEFT_STICK)
			await b.pad.frames(10)
	var was_down: bool = p.is_down
	b._remember()
	var bag_was: Dictionary = b.expect.get("bag", {})
	# Start, Back to title, with whatever is held still held.
	if moment == "with the inventory open":
		await b.pad.press(JOY_BUTTON_START)
		await b.pad.frames(10)
		if not g.pause_menu.is_open():
			b._note("Start does nothing while the inventory is open (B closes it first); the bot closes it and goes on")
			r["start_in_inventory"] = false
			await b._close_screens()
		else:
			await b.pad.press(JOY_BUTTON_B)
	await b._to_title()
	b.pad.let_go()
	if b._game() != null:
		b._fail("Start, Back to title did not leave the game %s" % moment)
		r["ok"] = false
		saves.append(r)
		return
	await b._load_game()
	g = b._game()
	if g != null:
		b.dbg = Debug.new(g)    # the loaded game is a new one: the debug mode looks at it from now on
	if g == null:
		b._fail("GAME BUG: after going back to the title %s, the game would not load again" % moment)
		r["ok"] = false
		saves.append(r)
		return
	p = b._player()
	if p.is_down:
		await b._until(func(): return not p.is_down, 15.0)
	var problems: Array = []
	if p.is_down:
		problems.append("the player is still down 15 s after loading")
	if not (float(p.hp) > 0.0 and float(p.hp) <= float(p.max_hp)):
		problems.append("health is %s of %s" % [p.hp, p.max_hp])
	var bag = g.tools.bag_of(0)
	for it in bag_was:
		if int(bag_was[it]) != bag.count(it):
			problems.append("%s in the bag %d before, %d after" % [it, bag_was[it], bag.count(it)])
	var at0: Vector2 = p.global_position
	b.pad.walk(Vector2.RIGHT)
	await b.pad.frames(40)
	b.pad.walk(Vector2.LEFT)
	await b.pad.frames(40)
	b.pad.walk(Vector2.ZERO)
	if p.global_position.distance_to(at0) < 4.0 and p.global_position.distance_to(at0 + Vector2(1, 0)) < 4.0:
		var moved := false
		for dir in [Vector2.UP, Vector2.DOWN]:
			b.pad.walk(dir)
			await b.pad.frames(40)
			if p.global_position.distance_to(at0) > 12.0:
				moved = true
		b.pad.walk(Vector2.ZERO)
		if not moved:
			problems.append("the player cannot walk")
	for x in problems:
		b._fail("GAME BUG: saved %s and loaded again: %s" % [moment, x])
	r["ok"] = problems.is_empty()
	r["down_before"] = was_down
	r["problems"] = problems
	saves.append(r)
	b._note("saved %s%s and loaded: %s" % [moment, " (the player was down)" if was_down else "", "all well" if problems.is_empty() else "; ".join(problems)])
	if not g.tools.weapon_in_hand(0):
		await b.pad.press(JOY_BUTTON_DPAD_UP)


func report() -> Dictionary:
	return {"mashes": mashes, "saves": saves}
