extends SceneTree
## Checks for the active runes (Hook and Leap on a press, Whirlwind on a hold),
## their meters, what the bands do to them, and the passive Weak Point, run in
## the real arena with a scripted player. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/active_runes.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Player := preload("res://scripts/player.gd")

var m
var p
var fails := 0
var swings := 0
var last_step := -1
var most_turns := 0
var lowest := 1.0     # the emptiest button one's meter has been
## A broadsword chain in hits, a Weak Point mark's hit and a Whirlwind cut, read from the game
## (Darren's lab made them 3.1, 1.5 and 0.6 in version 57; they were 3.5, 2.5 and 0.9).
var CHAIN: float = 2.0 + float(Player.MOVES["overhead"]["power"])
var WEAK: float = Player.WEAK_CRIT
## Leap's and Whirlwind's recharges (5 and 7 since point 39, 30 December 2026).
var LEAP: float = float(SwingBuild.FITTINGS["leap"]["recharge"])
var WHIRL_RECHARGE: float = float(SwingBuild.FITTINGS["whirlwind"]["recharge"])
var WHIRL: float = Player.WHIRLWIND_DAMAGE


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		if p.current_step != last_step:
			if p.current_step >= 0:
				swings += 1
			last_step = p.current_step
		most_turns = maxi(most_turns, p.hold_turns)
		lowest = minf(lowest, float(p.ability_charge[0]))


## One tick of a button going down. Leaves it held if `hold` is true (the aim stick let go then: since version 126
## a held Whirlwind goes the way it is pushed).
func _press(b: int, hold := false) -> void:
	if hold:
		p.input.stick_aim = Vector2.ZERO
	p.input.ability_pressed[b] = true
	p.input.ability_held[b] = true
	await _frames(1)
	p.input.ability_pressed[b] = false
	p.input.ability_held[b] = hold


func _release() -> void:
	p.input.ability_held = [false, false, false]
	p.input.ability_pressed = [false, false, false]


## Stands still with nothing pressed until every meter is full again.
func _rest() -> void:
	_release()
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.stick_aim = Vector2.RIGHT
	await _frames(40)
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.dodge_charges = 1
	swings = 0
	most_turns = 0
	lowest = 1.0


func _sword(line: Array) -> void:
	m.build.line = line.duplicate()
	m.build.changed.emit()


## A slime that stands where it's put and can't be shoved or killed.
func _slime(offset: Vector2, pinned := true):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 5000.0
	e.hp = 5000.0
	e.speed = 0.0
	e.contact_damage = 0.0
	if pinned:
		e.knock_resist = 0.0
	return e


## A brute (a big enemy: Weak Point puts a spot on its side) that stands still.
func _brute(offset: Vector2):
	var e = EnemyScript.new()
	e.kind = "brute"
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 5000.0
	e.hp = 5000.0
	e.speed = 0.0
	e.contact_damage = 0.0
	e.knock_resist = 0.0
	return e


## The first swing of the chain, once, aimed along `dir`. Returns after it has landed.
var swing_ticks := 31   # how many ticks the last _swing took


func _swing(dir := Vector2.RIGHT) -> void:
	p._reset_combo()
	p.input.stick_aim = dir
	await _frames(2)
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var more := int(ceilf(p.step_lead * 60.0))     # (plus the new look's lead-in: version 117)
	await _frames(28 + more)
	swing_ticks = 31 + more
	p._reset_combo()


## Swings the whole chain once, aimed along `dir`, and stops after the finisher.
func _chain(dir := Vector2.RIGHT) -> void:
	p._reset_combo()
	p.input.stick_aim = dir
	await _frames(2)
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	for i in 200:
		await _frames(1)
		if p.current_step == p._steps().size() - 1:
			break
	p.input.attack_held = false
	for i in 90:
		await _frames(1)
		if p.current_step < 0:
			break
	await _frames(4)
	p._reset_combo()


func _sword_exact(line: Array) -> void:
	_sword(line)
	p.weapon["crit"] = 0.0


func _clear() -> void:
	for e in get_nodes_in_group("enemies"):
		if e.kind != "dummy":
			e.queue_free()
	await _frames(2)


func _spins() -> int:
	var n := 0
	for node in m.fx_layer.get_children():
		if node is RuneFx and node.kind == "spin":
			n += 1
	return n


func _run() -> void:
	await process_frame
	await process_frame
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	m.min_hp = 100.0
	await _clear()
	p.global_position = m.ARENA.get_center() + Vector2(-300, 150)
	await _frames(5)
	var dmg := float(p.weapon["damage"])

	# --- The starting sword: Whirlwind and Leap on buttons one and two ---
	var list: Array = p.weapon["abilities"]
	_check(list.size() == 3 and list[0]["id"] == "whirlwind" and list[1]["id"] == "leap" and list[2]["id"] == "ghostwield", "the arena's sword has Whirlwind, Leap and Ghostwield on buttons one, two and three")
	_check(not ("hook" in p.weapon["line"]) and not SwingBuild.fits("hook", "sword") and SwingBuild.fits("hook", "hammer"), "Hook is off the sword: it is the hammer's (this test still swings it from a sword, put there by hand)")

	# --- Hook: one press drags an enemy to you, then it has to recharge ---
	# (Hook left the sword for the hammer on 11 November. It is put on a sword by
	# hand here, so the rules every button rune shares stay checked. What Hook
	# itself does, one enemy at a time since version 33, is in combat_rules.gd.)
	_sword_exact(["whirlwind", "hook", "leap", ""])   # no lucky crits, so the numbers below are exact
	await _rest()
	var far = _slime(Vector2(200, 0), false)
	await _frames(3)
	var d0: float = far.global_position.distance_to(p.global_position)
	await _press(1)
	await _frames(30)
	var d1: float = far.global_position.distance_to(p.global_position)
	_check(d1 < d0 - 80.0, "pressing Hook's button pulls a far enemy in (%.0f -> %.0f)" % [d0, d1])
	_check(far.hp < 5000.0, "and hurts it a little (%.1f)" % (5000.0 - far.hp))
	_check(float(p.ability_charge[1]) < 0.2, "Hook's meter is empty after use (%.2f)" % p.ability_charge[1])
	var hp_now: float = far.hp
	far.global_position = p.global_position + Vector2(200, 0)
	await _press(1)
	await _frames(20)
	_check(far.hp == hp_now, "pressing again before it's back does nothing")
	_check(p.game_time - float(p.ability_denied[1]) < 1.0, "and the press is noted, so the HUD can shake the slot")
	await _frames(200 + 240)
	_check(p.ability_ready(1), "Hook is ready again after its 8 seconds (%.2f)" % p.ability_charge[1])
	_check(swings == 0, "using Hook never swings the sword")
	far.queue_free()

	# --- Whirlwind: hold to keep spinning, turn after turn, until the meter is empty ---
	await _rest()
	var ring: Array = []
	for o in [Vector2(60, 0), Vector2(-60, 0), Vector2(0, 60), Vector2(0, -60)]:
		ring.append(_slime(o))
	await _frames(3)
	await _press(0, true)
	_check(p.hold_button == 0, "holding Whirlwind's button starts the spin")
	await _frames(20)   # into the second turn
	_check(p.hold_turns == 2, "still held, a second turn follows the first (%d)" % p.hold_turns)
	await _frames(110)
	_check(most_turns == 6, "a full meter is six turns (%d)" % most_turns)
	_check(p.hold_button < 0, "then the spin stops, even with the button still down")
	var worst := 0.0
	var best := 9999.0
	for e in ring:
		worst = maxf(worst, 5000.0 - e.hp)
		best = minf(best, 5000.0 - e.hp)
	_check(absf(best - dmg * WHIRL * 6.0) < 0.01 and absf(worst - best) < 0.01, "every enemy around was cut once a turn (%.1f each, blade %.0f)" % [best, dmg])
	_check(lowest < 0.01, "the meter was emptied (%.2f)" % lowest)
	_release()
	await _frames(5)
	await _press(0, true)
	await _frames(5)
	_check(p.hold_button < 0, "an empty meter won't start a spin")
	_release()
	await _frames(300)
	_check(not p.ability_ready(0), "five seconds on it is not full yet (%.2f)" % p.ability_charge[0])
	await _press(0, true)
	await _frames(5)
	_check(p.hold_button < 0, "and a meter that is only part full won't start a spin either (21 November)")
	_release()
	await _frames(150)
	_check(float(p.ability_charge[0]) >= 1.0, "the meter is full again 7 seconds after stopping (6 until point 39, 30 Dec 2026) (%.2f)" % p.ability_charge[0])

	# A tap is one turn.
	await _rest()
	await _press(0)
	await _frames(40)
	_check(most_turns == 1 and p.hold_button < 0, "a tap is exactly one turn")
	_check(absf(float(p.ability_charge[0]) - 5.0 / 6.0) < 0.06, "and costs a sixth of the meter (%.2f left)" % p.ability_charge[0])
	await _press(0)
	await _frames(3)
	_check(p.hold_button < 0 and most_turns == 1, "but the rest can't be used until the meter is full again")

	# No swinging mid-spin; the swing comes as the spin ends.
	await _rest()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _press(0, true)
	p.input.attack_pressed = false
	await _frames(10)
	_check(swings == 0 and p.current_step < 0, "the sword doesn't swing in the middle of a spin")
	_release()
	await _frames(30)
	_check(swings >= 1, "with attack still held, the chain starts as the spin ends")
	p.input.attack_held = false

	# Walking while spinning is slower, but you do move.
	await _rest()
	p.input.move = Vector2.DOWN
	await _frames(20)
	await _press(0, true)
	await _frames(10)
	var y0: float = p.global_position.y
	await _frames(30)
	var speed: float = (p.global_position.y - y0) * 2.0
	_check(absf(speed - 220.0 * 0.75) < 12.0, "you walk at three quarters speed while spinning (%.0f)" % speed)
	p.input.move = Vector2.ZERO

	# A dodge cuts the spin short.
	await _rest()
	await _press(0, true)
	await _frames(6)
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	await _frames(2)
	_check(p.hold_button < 0 and _spins() == 0, "a dodge ends the spin and takes its blade off the screen")
	_release()

	# A held Whirlwind goes after the mouse; a direction pressed wins; let go, it is the mouse's again (version 126,
	# Darren). On a controller the aim stick stands in for the mouse.
	await _rest()
	p.input.stick_aim = Vector2.ZERO
	await _press(0, true)
	var w0: Vector2 = p.global_position
	await _frames(20)
	_check(p.hold_button == 0 and p.global_position.distance_to(w0) < 2.0, "a held Whirlwind with nothing pushed stands where it is")
	p.input.stick_aim = Vector2.RIGHT
	w0 = p.global_position
	await _frames(20)
	var went: Vector2 = p.global_position - w0
	_check(p.hold_button == 0 and went.x > 20.0 and absf(went.y) < 3.0, "the aim stick pushed, it goes that way with no direction pressed (%s)" % str(went))
	p.input.move = Vector2.DOWN
	await _frames(8)
	w0 = p.global_position
	await _frames(16)
	went = p.global_position - w0
	_check(went.y > 16.0 and absf(went.x) < 3.0, "a direction pressed wins over it (%s)" % str(went))
	p.input.move = Vector2.ZERO
	await _frames(8)
	w0 = p.global_position
	await _frames(16)
	went = p.global_position - w0
	_check(p.hold_button == 0 and went.x > 16.0 and absf(went.y) < 3.0, "and let go, it goes the aim's way again (%s)" % str(went))
	_release()
	await _rest()
	# The mouse itself (read here the way an online player's arrives: as a place from the player).
	p.input.kind = "net"
	p.input.using_pad = false
	p.input.aim_offset = Vector2(0, -300)
	await _press(0, true)
	w0 = p.global_position
	await _frames(20)
	went = p.global_position - w0
	_check(p.hold_button == 0 and went.y < -20.0 and absf(went.x) < 3.0, "with a mouse it goes to where the mouse is (%s)" % str(went))
	p.input.aim_offset = Vector2(0, -6)
	await _frames(10)
	w0 = p.global_position
	await _frames(12)
	_check(p.global_position.distance_to(w0) < 2.0, "and stands once it is on it")
	p.input.kind = "script"
	_release()
	for e in ring:
		e.queue_free()

	# --- Bands on active runes ---
	# Twice: a hold rune gets more turns (Whirlwind: WHIRL_TWICE of its six more, version 172).
	_sword(["twice", "whirlwind", "", ""])
	await _rest()
	_check(int(p.weapon["abilities"][0]["turns"]) == 10, "Twice gives Whirlwind ten turns (SwingBuild.WHIRL_TWICE, version 172)")
	await _press(0, true)
	await _frames(215)
	_check(most_turns == 10, "and holding spins all ten (%d)" % most_turns)
	_release()

	# Wider: a bigger circle.
	_sword(["wider", "whirlwind", "", ""])
	await _rest()
	var edge = _slime(Vector2(110, 0))
	await _frames(3)
	await _press(0)
	await _frames(30)
	_check(edge.hp < 5000.0, "Wider makes the circle reach an enemy 110 away")
	edge.queue_free()

	# Twice on a press rune: it fires twice. (Hook's second chain takes another enemy.)
	_sword(["twice", "hook", "", ""])
	await _rest()
	far = _slime(Vector2(200, 0), false)
	var other = _slime(Vector2(200, 70), false)
	await _frames(3)
	await _press(0)
	await _frames(40)
	_check(absf(_lost(far) - dmg * 0.3) < 0.01 and absf(_lost(other) - dmg * 0.3) < 0.01, "Twice makes one press of Hook throw two chains, at two enemies (%.1f and %.1f)" % [_lost(far), _lost(other)])
	other.queue_free()
	await _frames(2)

	# Saved Up: three times the recharge. (Hook's pay for the wait is a stun, not
	# a harder bite: combat_rules.gd.)
	_sword(["saved_up", "hook", "", ""])
	await _rest()
	far.hp = 5000.0
	await _press(0)
	await _frames(30)
	_check(absf(_lost(far) - dmg * 0.3) < 0.01 and far.stun_time > 1.8, "Saved Up makes Hook stun the enemy it drags in (bite %.1f, stunned %.1f s more)" % [_lost(far), far.stun_time])
	await _frames(480 - 31)
	_check(absf(float(p.ability_charge[0]) - 1.0 / 3.0) < 0.02, "and three times as slow to come back (a third full after 8 seconds: %.2f)" % p.ability_charge[0])

	# On Dodge: a dodge does it too, without touching the meter.
	_sword(["on_dodge", "hook", "", ""])
	await _rest()
	far.hp = 5000.0
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	await _frames(30)
	_check(far.hp < 5000.0, "On Dodge: a dodge fires Hook")
	_check(float(p.ability_charge[0]) >= 1.0, "and leaves its meter full")
	far.queue_free()

	# Every Hit on an active rune (11 November afternoon): the rune stays on its
	# button, and each swing that lands takes half a second off its recharge.
	_sword_exact(["every_hit", "leap", "", ""])
	await _rest()
	list = p.weapon["abilities"]
	_check(list.size() == 1 and list[0]["id"] == "leap" and absf(float(list[0]["refund"]) - 0.5) < 0.001, "Every Hit leaves Leap on its button")
	var near = _slime(Vector2(50, 0))
	var side = _slime(Vector2(0, 60))
	await _frames(3)
	var hp0: float = side.hp
	p.ability_charge[0] = 0.0
	await _swing(Vector2.LEFT)   # a miss: nobody that way
	var missed: float = p.ability_charge[0]
	p.ability_charge[0] = 0.0
	await _swing()               # lands on one enemy
	var landed: float = p.ability_charge[0]
	_check(absf((landed - missed) - 0.5 / LEAP) < 0.005, "a swing that lands takes half a second off Leap's 5 (%.3f of the meter, a miss gives none)" % (landed - missed))
	_check(side.hp == hp0, "and nothing fires by itself any more")
	var second = _slime(Vector2(50, 20))
	await _frames(3)
	p.ability_charge[0] = 0.0
	await _swing()
	_check(absf((float(p.ability_charge[0]) - missed) - 0.5 / LEAP) < 0.005, "one swing counts once, however many enemies it catches (%.3f)" % (float(p.ability_charge[0]) - missed))
	second.queue_free()
	p.ability_charge[0] = 1.0
	await _swing()
	_check(float(p.ability_charge[0]) == 1.0, "a full meter stays full")
	# On a hold rune it is half a second of its refill: a fourteenth of Whirlwind's meter.
	_sword_exact(["every_hit", "whirlwind", "", ""])
	await _rest()
	_check(p.weapon["abilities"].size() == 1 and p.weapon["abilities"][0]["id"] == "whirlwind", "Every Hit leaves Whirlwind on its button too")
	p.ability_charge[0] = 0.0
	await _swing(Vector2.LEFT)
	missed = p.ability_charge[0]
	p.ability_charge[0] = 0.0
	await _swing()
	_check(absf((float(p.ability_charge[0]) - missed) - 0.5 / WHIRL_RECHARGE) < 0.005, "a swing that lands gives Whirlwind a fourteenth of its meter (%.3f)" % (float(p.ability_charge[0]) - missed))
	# Saved Up makes the recharge three times as long, and the half second stays a half second.
	_sword_exact(["every_hit", "saved_up", "leap", ""])
	await _rest()
	p.ability_charge[0] = 0.0
	await _swing(Vector2.LEFT)
	missed = p.ability_charge[0]
	p.ability_charge[0] = 0.0
	await _swing()
	_check(absf((float(p.ability_charge[0]) - missed) - 0.5 / (3.0 * LEAP)) < 0.005, "with Saved Up it is still half a second, of 15 (%.3f)" % (float(p.ability_charge[0]) - missed))
	near.queue_free()
	side.queue_free()

	# --- Shockwave is a light hit now ---
	_sword(["shockwave", "", "", ""])
	await _rest()
	near = _slime(Vector2(50, 0))
	far = _slime(Vector2(190, 0))
	await _frames(3)
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	for i in 80:
		await _frames(1)
		if p.step_index == 0 and p.current_step < 0:
			break
	p.input.attack_held = false
	await _frames(40)
	_check(absf((5000.0 - far.hp) - dmg * Player.SHOCKWAVE_DAMAGE) < 0.01, "Shockwave does 0.3 of the blade's damage, less than a slash (%.1f, blade %.0f)" % [5000.0 - far.hp, dmg])

	near.queue_free()
	far.queue_free()
	await _leap_checks(dmg)
	await _weak_point_checks(dmg)
	await _ghostwield_checks(dmg)

	print("RESULT: %s" % ("all passed" if fails == 0 else "%d failed" % fails))
	quit(1 if fails > 0 else 0)


# --- Leap (active since 11 November): lands at the blade's reach, with a strike ---
func _leap_checks(dmg: float) -> void:
	_sword_exact(["leap", "", "", ""])
	await _rest()
	var stand: float = p._hit_reach() + 14.0 - 12.0
	var far = _slime(Vector2(230, 0))
	await _frames(3)
	var x0: float = p.global_position.x
	await _press(0)
	await _frames(4)
	_check(p.current_step < 0 and not p.leap_landing.is_empty(), "pressing Leap's button sets off the jump")
	await _frames(20)
	var d: float = far.global_position.distance_to(p.global_position)
	_check(p.global_position.x > x0 + 100.0, "Leap jumps you toward a far enemy (%.0f px)" % (p.global_position.x - x0))
	_check(absf(d - stand) < 6.0, "and lands you at the blade's reach from it, not on top (%.0f away, reach %.0f)" % [d, p._hit_reach()])
	_check(absf((5000.0 - far.hp) - dmg * Player.LEAP_DAMAGE) < 0.01, "with one strike as you land, 0.7 of a blade hit (%.1f, blade %.0f)" % [5000.0 - far.hp, dmg])
	_check(float(p.ability_charge[0]) < 0.2, "Leap's meter is empty after use (%.2f)" % p.ability_charge[0])
	var hp_now: float = far.hp
	await _press(0)
	await _frames(20)
	_check(far.hp == hp_now, "pressing again before it's back does nothing")
	await _frames(290)
	_check(p.ability_ready(0), "Leap is ready again after its 5 seconds (%.2f)" % p.ability_charge[0])

	# Standing on top of the enemy: it hops you back out to the blade's reach.
	await _rest()
	p.global_position = far.global_position + Vector2(-30, 0)
	await _frames(3)
	await _press(0)
	await _frames(24)
	d = far.global_position.distance_to(p.global_position)
	_check(absf(d - stand) < 6.0, "from on top of an enemy, Leap hops back out to the blade's reach (%.0f away)" % d)
	far.queue_free()
	await _frames(2)

	# Nobody in range: a short jump the way you aim.
	await _rest()
	x0 = p.global_position.x
	await _press(0)
	await _frames(24)
	_check(absf((p.global_position.x - x0) - 130.0) < 8.0, "with nobody in range, Leap jumps a short way where you aim (%.0f px)" % (p.global_position.x - x0))

	# It prefers the enemy you aim at over a nearer one behind you.
	await _rest()
	var behind = _slime(Vector2(-120, 0))
	var ahead = _slime(Vector2(220, 0))
	await _frames(3)
	await _press(0)
	await _frames(24)
	_check(ahead.hp < 5000.0 and behind.hp == 5000.0, "Leap goes for the enemy you aim at, not a nearer one behind you")
	behind.queue_free()
	ahead.queue_free()
	await _frames(2)

	# Twice: a second leap, to the next enemy.
	_sword_exact(["twice", "leap", "", ""])
	await _rest()
	var one = _slime(Vector2(160, 0))
	var two = _slime(Vector2(160, 150))
	await _frames(3)
	await _press(0)
	await _frames(50)
	_check(one.hp < 5000.0 and two.hp < 5000.0, "Twice: Leap strikes one enemy, then leaps on to the next")
	one.queue_free()
	two.queue_free()
	await _frames(2)

	# On Dodge: a dodge leaps for free.
	_sword_exact(["on_dodge", "leap", "", ""])
	await _rest()
	far = _slime(Vector2(200, 0))
	await _frames(3)
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	await _frames(30)
	_check(far.hp < 5000.0, "On Dodge: a dodge leaps and strikes")
	_check(float(p.ability_charge[0]) >= 1.0, "and leaves its meter full")
	far.queue_free()
	await _frames(2)

	# All three buttons on one sword.
	_sword_exact(["whirlwind", "leap", "ghostwield", ""])
	await _rest()
	await _press(2)
	await _frames(24)
	_check(p.ghost_left > 0.0 and float(p.ability_charge[2]) < 0.2 and float(p.ability_charge[0]) >= 1.0 and float(p.ability_charge[1]) >= 1.0, "the third button uses the third active rune and only its meter")


# --- Weak Point (passive, 11 November): the finisher marks, the next hit is a big crit ---
func _weak_point_checks(dmg: float) -> void:
	_sword_exact(["weak_point", "", "", ""])
	await _rest()
	var near = _slime(Vector2(50, 0))
	await _frames(3)
	await _swing()
	_check(near.weak_marks.is_empty() and absf((5000.0 - near.hp) - dmg) < 0.01, "an ordinary hit doesn't mark (%.1f)" % (5000.0 - near.hp))
	await _chain()
	_check(near.weak_marks.size() == 1 and p.weak_marks.size() == 1, "the finisher marks the enemy it hit")
	near.hp = 5000.0
	await _swing()
	_check(absf((5000.0 - near.hp) - dmg * WEAK) < 0.01, "the next hit on the mark is a big crit: %.2f hits' worth (%.1f, blade %.0f)" % [WEAK, 5000.0 - near.hp, dmg])
	_check(near.weak_marks.is_empty() and p.weak_marks.is_empty(), "and it uses the mark up")
	near.hp = 5000.0
	await _swing()
	_check(absf((5000.0 - near.hp) - dmg) < 0.01, "the hit after that is ordinary again (%.1f)" % (5000.0 - near.hp))

	# One mark at a time: marking another enemy takes the first mark away.
	await _chain()
	var other = _slime(Vector2(-50, 0))
	await _frames(3)
	near.global_position += Vector2(400, 0)
	await _chain(Vector2.LEFT)
	_check(other.weak_marks.size() == 1 and near.weak_marks.is_empty(), "one mark at a time: marking a second enemy takes the first mark away")
	near.queue_free()
	other.queue_free()
	await _frames(2)

	# A mark fades if you leave it.
	await _rest()
	near = _slime(Vector2(50, 0))
	await _frames(3)
	await _chain()
	_check(near.weak_marks.size() == 1, "(marked again)")
	await _frames(int(near.WEAK_LIFE * 60.0) + 10)
	_check(near.weak_marks.is_empty(), "a mark fades after %d seconds" % int(near.WEAK_LIFE))
	near.queue_free()
	await _frames(2)

	# A big enemy gets a spot on one side: you have to hit it from that side.
	await _rest()
	var big = _brute(Vector2(70, 0))
	await _frames(3)
	await _chain()
	_check(big.weak_marks.size() == 1 and big.weak_big(), "a big enemy is marked with a spot")
	var mark: Dictionary = big.weak_marks[0]
	var spot_dir := Vector2.RIGHT.rotated(float(mark["angle"]))
	var from_player: Vector2 = (p.global_position - big.global_position).normalized()
	_check(absf(spot_dir.angle_to(from_player)) > deg_to_rad(70.0), "the spot is never on the side you marked it from (%.0f degrees round)" % rad_to_deg(absf(spot_dir.angle_to(from_player))))
	# From the far side of the spot: an ordinary hit, and the spot stays.
	p.global_position = big.global_position - spot_dir * 75.0
	big.hp = 5000.0
	await _swing(spot_dir)
	_check(absf((5000.0 - big.hp) - dmg) < 0.01 and big.weak_marks.size() == 1, "hitting it from the wrong side is an ordinary hit and leaves the spot (%.1f)" % (5000.0 - big.hp))
	# From the spot's side: the crit.
	p.global_position = big.global_position + spot_dir * 75.0
	big.hp = 5000.0
	await _swing(-spot_dir)
	_check(absf((5000.0 - big.hp) - dmg * WEAK) < 0.01 and big.weak_marks.is_empty(), "stepping round and hitting the spot is the big crit (%.1f)" % (5000.0 - big.hp))

	# Twice: two spots on a big enemy.
	_sword_exact(["twice", "weak_point", "", ""])
	await _rest()
	p.global_position = big.global_position + Vector2(-70, 0)
	await _frames(3)
	await _chain()
	_check(big.weak_marks.size() == 2 and p.weak_marks.size() == 2, "Twice: two spots on a big enemy (%d)" % big.weak_marks.size())
	big.queue_free()
	await _frames(2)

	# Twice on small enemies: two of them marked at once.
	await _rest()
	near = _slime(Vector2(50, -20))
	other = _slime(Vector2(50, 20))
	await _frames(3)
	await _chain()
	_check(near.weak_marks.size() == 1 and other.weak_marks.size() == 1, "Twice: two small enemies marked at once")
	near.queue_free()
	other.queue_free()
	await _frames(2)

	# Every Hit: every hit marks, with a smaller crit, and a crit doesn't re-mark.
	_sword_exact(["every_hit", "weak_point", "", ""])
	await _rest()
	near = _slime(Vector2(50, 0))
	await _frames(3)
	await _swing()
	_check(near.weak_marks.size() == 1, "Every Hit: an ordinary hit marks")
	near.hp = 5000.0
	await _swing()
	_check(absf((5000.0 - near.hp) - dmg * (1.0 + (WEAK - 1.0) * 0.5)) < 0.01, "and the next hit is a smaller crit, half the bonus: %.2f hits' worth (%.2f)" % [1.0 + (WEAK - 1.0) * 0.5, 5000.0 - near.hp])
	_check(near.weak_marks.is_empty(), "the hit that strikes a mark doesn't put a new one on")
	near.queue_free()
	await _frames(2)

	# Saved Up: every third finisher, a huge crit.
	_sword_exact(["saved_up", "weak_point", "", ""])
	await _rest()
	near = _slime(Vector2(50, 0))
	await _frames(3)
	await _chain()
	await _chain()
	_check(near.weak_marks.is_empty(), "Saved Up: the first two finishers don't mark")
	await _chain()
	_check(near.weak_marks.size() == 1, "the third one does")
	near.hp = 5000.0
	await _swing()
	_check(absf((5000.0 - near.hp) - dmg * (1.0 + (WEAK - 1.0) * 3.0)) < 0.01, "and its crit is huge, three times the bonus: %.2f hits' worth (%.1f)" % [1.0 + (WEAK - 1.0) * 3.0, 5000.0 - near.hp])
	near.queue_free()
	await _frames(2)

	# On Dodge: dodging past an enemy marks it.
	_sword_exact(["on_dodge", "weak_point", "", ""])
	await _rest()
	near = _slime(Vector2(60, 30))
	await _frames(3)
	p.input.move = Vector2.RIGHT
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO
	await _frames(20)
	_check(near.weak_marks.size() == 1, "On Dodge: dodging past an enemy marks it")
	near.queue_free()
	await _frames(2)

	# A Heavy pommel's crit damage adds to the mark's crit.
	_sword(["weak_point", "", "", ""])
	m.build.set_pommel("heavy_pommel")
	p.weapon["crit"] = 0.0
	await _rest()
	near = _slime(Vector2(50, 0))
	await _frames(3)
	await _chain()
	near.hp = 5000.0
	await _swing()
	_check(absf((5000.0 - near.hp) - dmg * (WEAK + 0.4)) < 0.01, "a Heavy pommel's +40%% crit damage adds to it (%.1f)" % (5000.0 - near.hp))
	m.build.set_pommel("plain_pommel")
	near.queue_free()
	await _frames(2)


# --- Ghostwield (active, 11 November afternoon): a ghost sword copies every swing ---
func _lost(e) -> float:
	return 5000.0 - float(e.hp)


func _ghostwield_checks(dmg: float) -> void:
	var g := 0.35   # what the ghost's copy does, as a share of the swing (it was a half until 21 November)
	_sword_exact(["ghostwield", "", "", ""])
	await _rest()
	_check(p.ghost_left == 0.0, "a new sword starts with no ghost out")
	var near = _slime(Vector2(50, 0))
	await _frames(3)
	await _swing()
	_check(absf(_lost(near) - dmg) < 0.01, "before it is called, a swing is just a swing (%.1f)" % _lost(near))
	await _press(0)
	_check(absf(float(p.ghost_left) - 8.0) < 0.1, "pressing its button calls the ghost sword for 8 seconds (%.2f)" % p.ghost_left)
	_check(float(p.ability_charge[0]) < 0.05 and not p.ability_ready(0), "and empties its meter: the 45 seconds run from the press")
	_check(absf(float(p.ghost_power) - g) < 0.001 and p.ghost_count == 1, "one copy of each swing, at about a third of its strength")
	near.hp = 5000.0
	p._reset_combo()
	p.input.stick_aim = Vector2.RIGHT
	await _frames(2)
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(6 + int(ceilf(p.step_lead * 60.0)))     # (plus the new look's lead-in: version 117)
	var first := _lost(near)
	await _frames(22)
	p._reset_combo()
	_check(absf(first - dmg) < 0.01 and absf(_lost(near) - dmg * (1.0 + g)) < 0.01, "the ghost copies the swing a moment later, at a third of its strength (%.1f, then %.1f)" % [first, _lost(near)])
	near.hp = 5000.0
	await _chain()
	await _frames(20)
	_check(absf(_lost(near) - dmg * CHAIN * (1.0 + g)) < 0.01, "a whole chain: %.2f hits and the ghost's %.3f (%.1f, blade %.0f)" % [CHAIN, CHAIN * g, _lost(near), dmg])
	_check(float(p.ability_charge[0]) < 0.2, "its meter is still filling while it is out (%.2f)" % p.ability_charge[0])
	# Its time runs out.
	p.ghost_left = 0.2
	await _frames(20)
	_check(p.ghost_left == 0.0, "after its time the ghost sword goes")
	near.hp = 5000.0
	await _swing()
	_check(absf(_lost(near) - dmg) < 0.01, "and a swing is just a swing again (%.1f)" % _lost(near))

	# Twice: two copies of each swing.
	_sword_exact(["twice", "ghostwield", "", ""])
	await _rest()
	await _press(0)
	near.hp = 5000.0
	await _swing()
	_check(p.ghost_count == 2 and absf(_lost(near) - dmg * (1.0 + 2.0 * g)) < 0.01, "Twice: the ghost copies each swing twice (%.1f)" % _lost(near))

	# Wider: it stays longer.
	_sword_exact(["wider", "ghostwield", "", ""])
	await _rest()
	_check(p.ghost_left == 0.0, "changing the sword sends the ghost away")
	await _press(0)
	_check(absf(float(p.ghost_left) - 8.0 * 4.0 / 3.0) < 0.1, "Wider: a third longer, about 11 seconds instead of 8 (%.2f)" % p.ghost_left)

	# Saved Up: a full copy, and three times the recharge.
	_sword_exact(["saved_up", "ghostwield", "", ""])
	await _rest()
	await _press(0)
	near.hp = 5000.0
	await _swing()
	_check(absf(_lost(near) - dmg * 2.0) < 0.01, "Saved Up: the ghost copies at full strength (%.1f)" % _lost(near))
	_check(absf(float(p.weapon["abilities"][0]["recharge"]) - 135.0) < 0.01, "and takes 135 seconds to come back")

	# Every Hit: your hits bring it back sooner, but not while it is still out.
	_sword_exact(["every_hit", "ghostwield", "", ""])
	await _rest()
	await _press(0)
	var c0 := float(p.ability_charge[0])
	await _swing()
	var gained := float(p.ability_charge[0]) - c0
	_check(gained < (float(swing_ticks) + 0.5) / 60.0 / 45.0, "Every Hit: no time off while the ghost is still out (%.4f)" % gained)
	p.ghost_left = 0.01
	await _frames(3)
	c0 = float(p.ability_charge[0])
	near.hp = 5000.0
	await _swing()
	gained = float(p.ability_charge[0]) - c0
	_check(absf(gained - (0.5 / 45.0 + float(swing_ticks) / 60.0 / 45.0)) < 0.002, "once it has gone, a landed swing takes half a second off (%.4f)" % gained)

	# The ghost's copies aren't your hits: they give no time back to another rune.
	_sword_exact(["every_hit", "leap", "ghostwield", ""])
	await _rest()
	await _press(1)
	p.ability_charge[0] = 0.0
	await _swing()
	_check(float(p.ability_charge[0]) < 0.4, "the ghost's copy of a hit gives nothing back to an Every Hit rune (%.3f)" % p.ability_charge[0])

	# On Dodge: the ghost cuts along the dodge, out or not.
	_sword_exact(["on_dodge", "ghostwield", "", ""])
	await _rest()
	near.hp = 5000.0
	p.input.move = Vector2.RIGHT
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO
	await _frames(20)
	_check(p.ghost_left == 0.0 and absf(_lost(near) - dmg * g) < 0.01, "On Dodge: the ghost cuts what you dodge through for a third of a hit (%.1f)" % _lost(near))
	near.queue_free()
	await _frames(2)
	near = _slime(Vector2(50, 0))
	await _frames(3)

	# Its hits set the passive runes off again, as ghosted effects at its strength.
	_sword_exact(["ghostwield", "shockwave", "", ""])
	await _rest()
	await _press(0)
	near.hp = 5000.0
	await _chain()
	await _frames(24)
	_check(absf(_lost(near) - dmg * (CHAIN + Player.SHOCKWAVE_DAMAGE) * (1.0 + g)) < 0.01, "Shockwave: the ghost's finisher sends a second wave at a third of its strength (%.2f, want %.2f)" % [_lost(near), dmg * (CHAIN + Player.SHOCKWAVE_DAMAGE) * (1.0 + g)])

	_sword_exact(["ghostwield", "saved_up", "shockwave", ""])
	await _rest()
	await _press(0)
	near.hp = 5000.0
	await _chain()
	await _frames(24)
	_check(absf(_lost(near) - dmg * CHAIN * (1.0 + g)) < 0.01, "Saved Up Shockwave: no wave, and no ghost wave, on the first finisher (%.2f)" % _lost(near))
	await _chain()
	await _frames(24)
	near.hp = 5000.0
	await _chain()
	await _frames(24)
	_check(absf(_lost(near) - dmg * (CHAIN + 3.0 * Player.SHOCKWAVE_DAMAGE) * (1.0 + g)) < 0.01, "the third finisher's big wave gets its ghost too, and the count isn't thrown (%.2f, want %.2f)" % [_lost(near), dmg * (CHAIN + 3.0 * Player.SHOCKWAVE_DAMAGE) * (1.0 + g)])
	near.hp = 5000.0
	await _chain()
	await _frames(24)
	_check(absf(_lost(near) - dmg * CHAIN * (1.0 + g)) < 0.01, "and the fourth has none again (%.2f)" % _lost(near))

	# (Back to the middle first: by now the fight has drifted against the east
	# wall, and a wall stops shards.)
	_sword_exact(["ghostwield", "shards", "", ""])
	p.global_position = m.ARENA.get_center()
	near.global_position = p.global_position + Vector2(50, 0)
	await _rest()
	var far = _slime(Vector2(160, 0))
	await _frames(3)
	await _press(0)
	near.hp = 5000.0
	await _swing()
	await _frames(20)
	_check(absf(_lost(far) - dmg * 0.6 * (1.0 + g)) < 0.01, "Shards: the ghost's hit sends its own shards on, at a third of their strength (%.2f, want %.2f)" % [_lost(far), dmg * 0.6 * (1.0 + g)])
	far.queue_free()
	await _frames(2)

	# Weak Point: the ghost leaves your mark alone (it is for your own sword).
	_sword_exact(["ghostwield", "weak_point", "", ""])
	await _rest()
	await _press(0)
	near.hp = 5000.0
	await _chain()
	await _frames(20)
	_check(near.weak_marks.size() == 1 and absf(_lost(near) - dmg * CHAIN * (1.0 + g)) < 0.01, "Weak Point: the ghost's copy of the finisher doesn't spend the mark (%.1f)" % _lost(near))
	near.hp = 5000.0
	await _swing()
	_check(near.weak_marks.is_empty() and absf(_lost(near) - dmg * (WEAK + g)) < 0.01, "your next hit takes the big crit, and the ghost copies it as an ordinary hit (%.1f)" % _lost(near))
	near.queue_free()
	await _frames(2)
	_sword_exact(["whirlwind", "leap", "ghostwield", "weak_point"])
	await _rest()
