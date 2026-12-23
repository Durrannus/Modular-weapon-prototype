extends SceneTree
## Who an enemy goes for when there are two players (version 156, scripts/foes/threat.gd): the damage each has done to
## it from a tenth of its health on, no flicker, never in the middle of a blow; the back line for slingers, bats and one
## hound in three; the bosses' every third big move; the taunt; and alone, the nearest as ever.
##   godot --headless --path . --fixed-fps 60 -s tests/threat.gd
##   ... -- measure     not a check: one player fights close and one with a bow, and who is hit how often

const PlayerInput := preload("res://scripts/player_input.gd")
const Make := preload("res://scripts/foes/make.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Slinger := preload("res://scripts/foes/slinger.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const Rattlecrown := preload("res://scripts/foes/rattlecrown.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const Threat := preload("res://scripts/foes/threat.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const Sim := preload("res://scripts/sim.gd")
const HOME := Vector2(900, 560)

var fails := 0
var checks := 0
var m
var a            # the first player, who stands close
var b            # the second, further off


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	await physics_frame
	var measuring := "measure" in OS.get_cmdline_user_args()
	if not measuring:
		await _open(1)
		await _alone()
		await _shut()
	await _open(2)
	if measuring:
		await _measure()
		quit()
		return
	await _goes_for_most()
	await _steady()
	await _taunt()
	await _whose()
	await _slinger()
	await _bats_and_hounds()
	await _rattlecrown()
	await _wyrm()
	await _shut()
	print("%s  who the enemies go for: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _open(n: int) -> void:
	m = load("res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("script")] if n == 1 else [PlayerInput.make("script"), PlayerInput.make("script")]
	root.add_child(m)
	await _frames(3)
	m.spawning = false
	m._set_invincible(false)
	m.clear_enemies()
	if is_instance_valid(m.home_dummy):
		m.home_dummy.queue_free()
	Sim.seed_with(156)          # (the same dice every time)
	a = m.players[0]
	b = m.players[1] if n > 1 else null
	await _frames(2)


func _shut() -> void:
	m.queue_free()
	await _frames(3)


## Everybody gone, the first player at HOME, the second `off` from them; nobody can be hurt.
func _reset(off := Vector2(0, 220)) -> void:
	for e in get_nodes_in_group("foes") + get_nodes_in_group("hazards"):
		e.queue_free()
	for p in [a, b]:
		if p == null:
			continue
		_still(p)
		p.global_position = HOME if p == a else HOME + off
		p.reset_physics_interpolation()
		p.hp = p.max_hp
		p.is_down = false
		p.unhurt = true
		p.hurt_vel = Vector2.ZERO
	await _frames(3)


func _still(p) -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false


func _put(kind: String, offset: Vector2, health := 1000.0):
	var e = Make.make(kind)
	e.position = HOME + offset
	m.world.add_child(e)
	e.max_hp = health
	e.hp = health
	return e


func _hurt(p, e, dmg: float) -> void:
	Threat.dealer = p
	e.take_hit(dmg, Vector2.ZERO, 0.0, false, Color.WHITE)


# --- Alone ------------------------------------------------------------------------------------

func _alone() -> void:
	await _reset()
	var e = _put("goblin", Vector2(150, 0))
	await _frames(3)
	_hurt(a, e, 300.0)
	e.challenge(a, 0.2)
	await _frames(30)
	_check(e.target == a and e.threat.who == -1 and e.threat.took == [0.0, 0.0, 0.0, 0.0], "alone it goes for you and keeps no tally")
	_check(e.threat.closest(e) == e.target, "and backs off from whoever it is after, as before")


# --- The tally --------------------------------------------------------------------------------

func _goes_for_most() -> void:
	await _reset()
	var e = _put("goblin", Vector2(140, 0))
	await _frames(3)
	_check(e.target == a, "nobody has hurt it: it goes for the nearest")
	_hurt(b, e, 90.0)
	await _frames(100)
	_check(e.target == a, "one stray arrow (9% of its health) does not turn it")
	_hurt(b, e, 12.0)
	var t := await _wait(func(): return e.target == b, 200)
	_check(t >= 0, "from 10% on it chases whoever shoots it")
	await _frames(240)
	_check(e.global_position.distance_to(b.global_position) < 60.0 and e.target == b, "and runs to them past the nearer one")
	# Nobody's hurt (a keg, a trap) is on nobody's tally.
	var was: Array = e.threat.took.duplicate()
	_hurt(null, e, 50.0)
	_check(e.threat.took == was, "what a trap does to it counts for nobody")
	# Whoever goes down is off it, and it goes for the one standing.
	b.is_down = true
	await _frames(3)
	_check(e.target == a and e.threat.took[1] == 0.0, "somebody down is off the tally at once")
	b.is_down = false
	await _frames(120)
	_check(e.threat.took[1] == 0.0, "and starts from nothing when they are back")
	# Both the same distance off and nothing done: the first player, every time.
	await _reset(Vector2(200, 0))
	e = _put("goblin", Vector2(100, 0))
	await _frames(2)
	_check(e.target == a, "a tie goes to the first player")
	# At peace again: the tally is over.
	await _reset()
	e = _put("goblin", Vector2(200, 0))
	var pack = _pack([e])
	await _frames(2)
	_hurt(b, e, 200.0)
	await _frames(100)
	_check(e.target == b and e.threat.took[1] > 0.0, "(in a pack too it turns to whoever hurt it)")
	pack.alert = false
	await _frames(2)
	_check(e.threat.took[1] == 0.0 and e.threat.who == -1, "the fight over, its tally is wiped")


func _pack(members: Array):
	var pack = Pack.new()
	pack.home = HOME
	pack.members = members
	pack.alert = true
	for e in members:
		e.pack = pack
		e.home = HOME
	return pack


## No flicker: 25% ahead, 1.5 s between two changes, never in a wind-up or a blow.
func _steady() -> void:
	await _reset(Vector2(0, 160))
	var e = _put("goblin", Vector2(120, 80), 10000.0)
	await _frames(3)
	_hurt(a, e, 1000.0)
	await _frames(5)
	_check(e.target == a, "the first to do a tenth has it")
	_hurt(b, e, 1200.0)
	await _frames(200)
	_check(e.target == a, "20% ahead is not enough to turn it")
	_hurt(b, e, 60.0)
	var t := await _wait(func(): return e.target == b, 200)
	_check(t >= 0, "more than 25% ahead is")
	_hurt(a, e, 1000.0)
	var back := await _wait(func(): return e.target == a, 400)
	_check(back >= 85, "and it stays with somebody at least 1.5 s (%.2f)" % (back / 60.0))
	# Two who hurt it by turns, as in a fight: it does not go to and fro.
	var changes := 0
	var last = e.target
	for i in 600:
		if i % 20 == 0:
			_hurt(a if i % 40 == 0 else b, e, 60.0)
		await physics_frame
		if e.target != last:
			last = e.target
			changes += 1
	_check(changes <= 2, "two hurting it alike do not make it dither (%d changes in 10 s)" % changes)
	# In the middle of a blow it stays with whom the blow is for.
	await _reset(Vector2(0, 200))
	e = _put("goblin", Vector2(30, 0), 1000.0)
	await _wait(func(): return e.mode == "windup", 300)
	_check(e.mode == "windup" and e.target == a, "(it winds up at the one beside it)")
	_hurt_quiet(b, e, 500.0)
	var kept := true
	while e.mode in ["windup", "chop"]:
		kept = kept and e.target == a
		await physics_frame
	_check(kept, "it finishes its blow at whom it was for")
	await _frames(100)
	_check(e.target == b, "and then turns")


## (Without the hit's stun, which would spoil the wind-up.)
func _hurt_quiet(p, e, dmg: float) -> void:
	Threat.dealer = p
	e._apply_damage(dmg, false, Color.WHITE)


# --- The taunt --------------------------------------------------------------------------------

## Darren, 23 December: "it puts everyone's back to zero, but they can only attack the warden for 5 seconds, and then ...
## it basically just gets rid of all the enemy's threat level on anyone. So the enemy attacks the warden."
func _taunt() -> void:
	await _reset(Vector2(0, 260))
	var e = _put("goblin", Vector2(60, 180), 1000.0)
	await _frames(3)
	_hurt(b, e, 400.0)
	await _frames(100)
	_check(e.target == b, "the archer with the most threat is chased")
	e.challenge(a, Levels.CHALLENGE_TIME)
	await _frames(2)
	_check(e.target == a and e.threat.took == [0.0, 0.0, 0.0, 0.0], "a taunt turns it and puts everybody's threat to nothing")
	var held := true
	for i in int(Levels.CHALLENGE_TIME * 60.0) - 6:
		if i % 30 == 0:
			_hurt(b, e, 20.0)
		await physics_frame
		held = held and e.target == a
	_check(held, "it goes for the Warden for the whole of it, whatever the archer does")
	await _wait(func(): return e.challenge_left <= 0.0, 60)
	await _frames(60)
	_check(e.threat.took[1] == 0.0, "what was done during the taunt built nothing")
	_check(e.target == a, "after it the enemy is still on the Warden")
	a.global_position = b.global_position + Vector2(0, 500)
	await _frames(100)
	_check(e.target == a, "even with the archer nearer")
	_hurt(b, e, 90.0)
	await _frames(100)
	_check(e.target == a, "until somebody has done a tenth of its health again (9%: no)")
	_hurt(b, e, 15.0)
	_check(await _wait(func(): return e.target == b, 200) >= 0, "(10%: yes)")
	# The Warden gone: the nearest.
	await _reset(Vector2(0, 260))
	e = _put("goblin", Vector2(60, 180), 1000.0)
	await _frames(3)
	e.challenge(a, 0.5)
	await _frames(60)
	_check(e.target == a, "(it stays on the Warden with the other nearer)")
	a.is_down = true
	await _frames(3)
	_check(e.target == b, "with the Warden down it goes for the nearest")
	a.is_down = false
	# A slinger comes to the Warden for the taunt and is back on the back line at once.
	await _reset(Vector2(-90, 0))
	var s = _put("slinger", Vector2(190, 0))
	await _frames(5)
	_check(s.target == b, "(a slinger has its eye on the back line)")
	s.challenge(a, 1.0)
	await _frames(20)
	_check(s.target == a, "a taunt brings a slinger to the Warden")
	await _wait(func(): return s.challenge_left <= 0.0, 90)
	_check(await _wait(func(): return s.target == b, 90) >= 0, "and after it, it is back on the back line")


# --- Whose hurt it is --------------------------------------------------------------------------

func _whose() -> void:
	await _reset(Vector2(0, 200))
	var e = _put("goblin", Vector2(160, 0), 1000.0)
	await _frames(3)
	b._hit_enemy(e, 100.0, Vector2.ZERO, 0.0)
	_check(e.threat.took[1] >= 99.0 and e.threat.took[0] == 0.0, "a player's own blow is theirs")
	var was: float = e.threat.took[1]
	Threat.dealer = b
	e.apply_burn(10.0, 1.2)
	Threat.dealer = a
	await _frames(80)
	_check(e.threat.took[1] >= was + 19.0 and e.threat.took[0] == 0.0, "a burn is whose fire it is (%.0f)" % (e.threat.took[1] - was))
	was = e.threat.took[0]
	var w := RuneFx.new()
	w.kind = "wave"
	w.by = a
	w.damage = 40.0
	w.knock = 0.0
	w.dir = Vector2.RIGHT
	m.world.add_child(w)
	w.global_position = e.global_position - Vector2(20, 0)
	await _frames(10)
	_check(e.threat.took[0] >= was + 39.0, "a rune's wave is whose rune it is")
	# An arrow that flies, from the bow.
	await _reset(Vector2(0, 160))
	m.builds[1].take("bow")
	await _frames(20)
	e = _put("goblin", Vector2(150, 160), 1000.0)
	b.input.stick_aim = Vector2.RIGHT
	for i in 180:
		b.input.attack_pressed = i % 8 == 0
		b.input.attack_held = i % 40 < 30
		await physics_frame
	_still(b)
	_check(e.threat.took[1] > 0.0 and e.threat.took[0] == 0.0, "an arrow is the archer's (%.0f)" % e.threat.took[1])
	m.builds[1].take("sword")


# --- The back line -----------------------------------------------------------------------------

func _slinger() -> void:
	await _reset(Vector2(-100, 0))
	var s = _put("slinger", Vector2(180, 0))
	s.reload = 0.4
	_check(await _wait(func(): return s.mode == "windup", 120) >= 0 and s.target == b, "a slinger takes aim at the one furthest off")
	_check(await _wait(func(): return not get_nodes_in_group("hazards").is_empty(), 120) >= 0, "it throws")
	var stone = get_nodes_in_group("hazards")[0]
	_check(stone.to.distance_to(b.global_position) < 6.0, "and the pebble is for them")
	# Out of its throw: the one it can reach.
	await _reset(Vector2(-400, 0))
	s = _put("slinger", Vector2(180, 0))
	await _frames(5)
	_check(s.target == a, "somebody out of its throw is no use to it: the one it can reach")
	# It backs off from the nearest, though its eye is on the other.
	await _reset(Vector2(-150, 0))
	s = _put("slinger", Vector2(70, 0))
	s.reload = 99.0
	await _frames(50)
	_check(s.target == b and s.global_position.distance_to(a.global_position) > 95.0, "it backs off from the nearest (%d)" % int(s.global_position.distance_to(a.global_position)))


func _bats_and_hounds() -> void:
	await _reset(Vector2(-150, 0))
	var sh = _put("shaman", Vector2(200, 0))
	sh.cast_in = 0.1
	_check(await _wait(func(): return not sh.bats.is_empty(), 300) >= 0, "(a shaman calls its bats)")
	if sh.bats.is_empty():
		return
	var bat = sh.bats[0]
	await _frames(5)
	_check(bat.target == b and sh.target == a, "its bats go for the back line, it does not")
	Threat.BATS_BACK = 0
	b.global_position += Vector2(-400, 0)
	b.reset_physics_interpolation()
	_check(await _wait(func(): return bat.dead or bat.target == a, 400) >= 0, "(switched off, they go for whoever is nearest)")
	Threat.BATS_BACK = 1
	for on in [1, 0]:
		Threat.HOUNDS_BACK = on
		await _reset(Vector2(-150, 0))
		var pack: Array = []
		for k in 3:
			pack.append(_put("hound", Vector2(120 + 20 * k, -60 + 60 * k)))
		var elite = _put("hound", Vector2(190, 40))
		elite.elite = true
		await _frames(4)
		var far := pack.filter(func(h): return h.target == b).size()
		_check(far == (1 if on == 1 else 0) and elite.target == a, "one hound in three goes for the back line%s (%d)" % ["" if on == 1 else ", unless it is switched off", far])
	Threat.HOUNDS_BACK = 1


# --- The bosses --------------------------------------------------------------------------------

func _rattlecrown() -> void:
	for on in [1, 0]:
		Threat.BOSS_TURNS = on
		await _reset(Vector2(0, 170))
		var r = Rattlecrown.new()
		r.position = HOME + Vector2(150, -40)
		m.world.add_child(r)
		await _frames(3)
		var at: Array = []
		r.attack_started.connect(func(what, _twice): at.append([what, r.target]))
		await _wait(func(): return not r.immune, 300)
		_hurt(a, r, r.max_hp * 0.05)
		for i in 60 * 70:
			for p in [a, b]:
				p.hp = p.max_hp
			await physics_frame
			if at.size() >= 6:
				break
		var who := at.map(func(x): return 0 if x[1] == a else 1)
		_check(who == ([0, 0, 1, 0, 0, 1] if on == 1 else [0, 0, 0, 0, 0, 0]), "Rattlecrown's every third spin or grab is for the other%s (%s)" % ["" if on == 1 else ", unless it is switched off", str(who)])
		r.drop_all()
	Threat.BOSS_TURNS = 1
	await _reset(Vector2(0, 170))
	var r = Rattlecrown.new()
	r.position = HOME + Vector2(150, -40)
	m.world.add_child(r)
	await _frames(3)
	await _wait(func(): return not r.immune, 300)
	_hurt(b, r, r.max_hp * 0.01)
	await _frames(100)
	_check(r.target == a, "1% of a boss does not turn him")
	_hurt(b, r, r.max_hp * 0.02)
	_check(await _wait(func(): return r.target == b, 900) >= 0, "2% does")
	r.drop_all()


func _wyrm() -> void:
	await _reset(Vector2(-160, 0))
	var w = Wyrm.new()
	w.position = HOME + Vector2(60, -60)
	m.world.add_child(w)
	await _frames(5)
	_hurt(a, w, w.max_hp * 0.05)
	var at: Array = []
	var step := -1
	for i in 60 * 80:
		await physics_frame
		for p in [a, b]:
			p.hp = p.max_hp
		if w.step != step:
			step = w.step
			at.append([Wyrm.ORDER[step], w.target, w.threat._far_off(w, a, 9999.0) < w.threat._far_off(w, b, 9999.0)])
		if at.size() >= 6:
			break
	var who := at.map(func(x): return "%s %d" % [x[0], 0 if x[1] == a else 1])
	_check(at.size() == 6 and at[0][1] == a and at[1][1] == a and at[2][1] == b and at[4][1] == a and at[5][1] == b, "the Wyrm's every third move is for the other (%s)" % str(who))
	_check(at.size() > 3 and at[3][0] == "spit" and (at[3][1] == b) == bool(at[3][2]), "its spit goes for whoever is furthest off")
	w.queue_free()


# --- Who takes the hits (not a check) ----------------------------------------------------------

const GROUPS := {
	"3 goblins and a slinger": ["goblin", "goblin", "goblin", "slinger"],
	"2 goblins, 2 slingers, a shaman": ["goblin", "goblin", "slinger", "slinger", "shaman"],
	"3 hounds": ["hound", "hound", "hound"],
	"a brute, a goblin, a slinger": ["scrap_brute", "goblin", "slinger"],
}

func _measure() -> void:
	var all := [0.0, 0.0]
	for name in GROUPS:
		var sum := [0.0, 0.0]
		var n := [0, 0]
		var time := 0
		for dice in 12:
			var r: Dictionary = await _fight(GROUPS[name], 100 + dice)
			for k in 2:
				sum[k] += r["lost"][k]
				n[k] += r["hits"][k]
			time += int(r["ticks"])
		for k in 2:
			all[k] += sum[k]
		var whole: float = maxf(sum[0] + sum[1], 0.01)
		print("%-34s close: %3d hits, %4.0f health (%2.0f%%)   bow: %3d hits, %4.0f health (%2.0f%%)   %3.0f s a fight" % [name, n[0], sum[0], 100.0 * sum[0] / whole, n[1], sum[1], 100.0 * sum[1] / whole, time / 720.0])
	print("%-34s close %2.0f%%, bow %2.0f%%" % ["ALL", 100.0 * all[0] / (all[0] + all[1]), 100.0 * all[1] / (all[0] + all[1])])


func _fight(kinds: Array, dice: int) -> Dictionary:
	await _reset(Vector2(-150, 0))
	Sim.seed_with(dice)
	m.builds[0].take("sword")
	m.builds[1].take("bow")
	for p in [a, b]:
		p.unhurt = false
	var foes: Array = []
	for k in kinds.size():
		var e = Make.make(kinds[k])
		e.position = HOME + Vector2(230, 0).rotated((float(k) - float(kinds.size() - 1) * 0.5) * 0.35)
		m.world.add_child(e)
		e.max_hp *= 4.0            # (long enough to say something: a real fight is several groups, one after the other)
		e.hp = e.max_hp
		foes.append(e)
	var lost := [0.0, 0.0]
	var hits := [0, 0]
	var was := [a.hp, b.hp]
	var t := 0
	while t < 60 * 60:
		t += 1
		_drive(a, t, 26.0, 44.0, 70.0)
		_drive(b, t + 3, 110.0, 190.0, 290.0)
		await physics_frame
		for k in 2:
			var p = [a, b][k]
			if p.hp < was[k] - 0.01:
				lost[k] += was[k] - p.hp
				hits[k] += 1
			if p.hp < p.max_hp * 0.6:
				p.hp = p.max_hp
			was[k] = p.hp
		if get_nodes_in_group("foes").all(func(e): return e.dead or e.kind == "bat"):
			break
	return {"lost": lost, "hits": hits, "ticks": t}


## It goes for the nearest: in to `near`..`far` of it, striking inside `reach`.
func _drive(p, i: int, near: float, far: float, reach: float) -> void:
	_still(p)
	var best = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead and not e.immune and (best == null or e.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = e
	if best == null:
		return
	var to: Vector2 = best.global_position - p.global_position
	var d := to.length()
	p.input.stick_aim = to.normalized()
	if d > far:
		p.input.move = to.normalized()
	elif d < near:
		var out: Vector2 = -to.normalized()
		var home: Vector2 = HOME - p.global_position
		p.input.move = (out + (home.normalized() if home.length() > 260.0 else Vector2.ZERO) + out.orthogonal() * 0.4).limit_length(1.0)
	if d < reach:
		p.input.attack_pressed = i % 8 == 0
		p.input.attack_held = i % 40 < 30 if reach > 100.0 else i % 8 < 3
