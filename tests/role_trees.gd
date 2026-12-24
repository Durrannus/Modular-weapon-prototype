extends SceneTree
## The role trees as Darren settled them on 23 and 24 December (perks.gd): what each perk does, that it does nothing
## without being learnt, and that nothing is left of it once it is forgotten. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/role_trees.gd [-- only=striker,warden,mender,shared]
##
## (The trees' shape, the forge's levels and what falling costs are in highlands_levels.gd; two computers with perks are
## in online_highlands.gd.)

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const Striker := preload("res://scripts/highlands/striker.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const Make := preload("res://scripts/foes/make.gd")
const Guardian := preload("res://scripts/cave/guardian.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const MANY := 99999.0

var fails := 0
var checks := 0
var only: Array = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _near(a: float, b: float, off := 0.01) -> bool:
	return absf(a - b) <= off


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
	if only.is_empty() or "shared" in only:
		await _shared()
	if only.is_empty() or "striker" in only:
		await _striker()
	print("%s  the role trees: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(players := 1, characters: Array = []):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.characters = characters
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	for i in players:
		g.players[i].weapon["crit"] = 0.0
		g.players[i].global_position = g.players[i].spawn_point + Vector2(-80.0 + 100.0 * float(i), 60)
	g.levels.level = 15
	return g


func _leave(g) -> void:
	paused = false
	g.queue_free()
	await _frames(3)


## An enemy of this kind standing still, with health to spare. `side`: which way of the player.
func _foe(g, kind: String, at: Vector2, elite := false):
	var e = Make.make(kind, elite)
	e.position = at
	g.world.add_child(e)
	e.max_hp = MANY
	e.hp = MANY
	e.set_physics_process(false)
	return e


func _boss(g, at: Vector2):
	var b = Guardian.new()
	b.team = 2
	b.position = at
	g.world.add_child(b)
	b.max_hp = MANY
	b.hp = MANY
	b.set_physics_process(false)
	b.immune = false
	return b


## One hit of the player's own, of `dmg`: what it took off.
func _hit(p, e, dmg := 100.0, fin := false, shot = null) -> float:
	var was: float = e.hp
	p.finishing = fin
	p._hit_enemy(e, dmg, Vector2.RIGHT, 0.0, 0.0, 0.0, {}, false, shot)
	p.finishing = false
	return was - e.hp


## In front of e, or behind it (an enemy is drawn facing left or right).
func _stand(p, e, behind: bool) -> void:
	var back: Vector2 = e.drawn_back()
	p.global_position = e.global_position + back * (40.0 if behind else -40.0)


# --- What holds for every perk ------------------------------------------------------------------

func _shared() -> void:
	# An older character: every point back, once, and a line that says so.
	var g = await _game(1, [{"perks": ["challenge", "punish", "sharp", "kill_rush"]}])
	var lv = g.levels
	_check((lv.perks[0] as Array).is_empty() and lv.points(0) == 15, "a character from the old trees has every point back")
	_check(int(await _wait(func(): return g.loot.said == Levels.BACK_WORDS, 400)) >= 0, "and is told so (\"%s\")" % g.loot.said)
	g.loot.said = ""
	await _frames(240)
	_check(g.loot.said == "", "once")
	lv.perks[0] = ["punish", "flank"]
	var kept: Dictionary = g._character_now(0)
	await _leave(g)
	g = await _game(1, [kept])
	lv = g.levels
	_check(lv.perks[0] == ["punish", "flank"], "what is learnt in the new trees is kept")
	await _frames(240)
	_check(not str(g.loot.said).contains("role trees"), "and nothing is said of it again")
	# What the perks add, adds together, and is never more than a fifth.
	var p = g.players[0]
	var e = _foe(g, "hound", p.global_position + Vector2(44, 0))
	_stand(p, e, true)
	lv.perks[0] = ["punish", "flank", "close_call", "hot_streak"]
	lv.striker.streak[0] = 5
	lv.striker.streak_left[0] = 5.0
	_check(_near(lv.more(p, e), 0.15) and _near(_hit(p, e), 115.0), "Flank and a whole Hot Streak add up to 15%")
	var was: float = Levels.MORE_MOST
	Levels.MORE_MOST = 0.12
	_check(_near(_hit(p, e), 112.0), "and all of it together stops at the limit")
	Levels.MORE_MOST = was
	_check(_near(Levels.MORE_MOST, 0.2), "(a fifth)")
	# Not a ghost's hit, not a rune's.
	was = e.hp
	p._hit_enemy(e, 100.0, Vector2.RIGHT, 0.0, 0.0, 0.0, {}, true)
	_check(_near(was - e.hp, 100.0), "a ghost's hit has nothing of it")
	_check(_near(_hit(p, e, 100.0, false, _shot(p, "burst")), 100.0), "nor has a rune's")
	_check(_near(_hit(p, e, 100.0, false, _shot(p)), 115.0), "a bolt of your own has")
	# Asleep in a world of a lower level: nothing.
	lv.level = 1
	_check(_near(_hit(p, e), 100.0), "perks that are asleep do nothing")
	await _leave(g)


func _shot(p, rune := "", fin := false) -> Dictionary:
	return {"stamp": p.weapon_stamp, "rune": rune, "finisher": fin, "quiet": false, "through": 0, "crit": 0.0, "crit_damage": 1.5, "bolt": "", "color": Color.WHITE}


# --- The Striker ----------------------------------------------------------------------------------

func _striker() -> void:
	var g = await _game()
	var lv = g.levels
	var s = lv.striker
	var p = g.players[0]
	var e = _foe(g, "hound", p.global_position + Vector2(44, 0))
	var boss = _boss(g, p.global_position + Vector2(0, 200))
	await _frames(2)

	# Punish: up to 10% more crit chance, by the weapon.
	lv.perks[0] = []
	e.stun_time = 5.0
	_check(lv.crit_more(p, e, null) == 0.0, "without Punish a stunned enemy is hit as ever")
	lv.perks[0] = ["punish"]
	_check(_near(lv.crit_more(p, e, null), 0.1) and _near(lv.crit_more(p, e, _shot(p)), 0.1), "Punish: 10% more crit chance on a stunned enemy, with any weapon")
	p.weapon["crit"] = 0.9
	p.weapon["crit_damage"] = 2.0
	var crits := 0
	for n in 60:
		crits += 1 if _hit(p, e, 10.0) > 15.0 else 0
	_check(crits == 60, "(90%% and 10%% is every hit: %d of 60)" % crits)
	p.weapon["crit"] = 0.0
	e.stun_time = 0.0
	e.staggered = 1.0
	_check(_near(lv.crit_more(p, e, null), 0.1), "a Stagger break counts as stunned")
	e.staggered = 0.0
	_check(p.meters.kind == "sword" and lv.crit_more(p, e, null) == 0.0, "a sword that is not Focused has nothing on an enemy that is up")
	p.meters.focused = 3.0
	_check(_near(lv.crit_more(p, e, null), 0.1), "Focused, it has 10%")
	p.meters.focused = 0.0
	p.weapon["weapon"] = "bow"
	var most: int = p.quiver_most()
	p.quiver_left()
	p.quiver = most - 1
	_check(_near(lv.crit_more(p, e, _shot(p)), 0.1), "a bow: the first arrow of a full quiver has it whole")
	p.quiver = 0
	_check(_near(lv.crit_more(p, e, _shot(p)), 0.1 / float(most)), "the last arrow has next to nothing")
	var old := _shot(p)
	old["stamp"] = -5
	p.quiver = most
	_check(lv.crit_more(p, e, old) == 0.0, "an arrow of a bow you have put away has none")
	p.weapon["weapon"] = "staff"
	p.mana = p.mana_cap() * 0.5
	_check(_near(lv.crit_more(p, e, _shot(p)), 0.05), "a staff: half its mana, half of it")
	p.weapon["weapon"] = "hammer"
	await _frames(2)
	p.meters.fill = 0.5
	_check(_near(lv.crit_more(p, boss, null), 0.05) and lv.crit_more(p, e, null) == 0.0, "a hammer: on a boss, which nothing stuns, by its Force")
	p.meters.fill = 1.0
	p.meters.blow(boss)
	_check(p.meters.fill == 0.0 and _near(lv.crit_more(p, boss, null), 0.1), "and the blow a full Force goes into has it whole")

	# Close Call: the weapon's meter tops up, once a dodge.
	lv.perks[0] = ["punish", "close_call"]
	p.meters.fill = 0.0
	p.dodge_started = p.game_time
	p.invuln = 0.2
	_check(not p.can_be_hit(e) and _near(p.meters.fill, Striker.CLOSE_METER), "Close Call: dodging through an attack fills some of the Force")
	p.can_be_hit(e)
	_check(_near(p.meters.fill, Striker.CLOSE_METER), "once a dodge")
	p.dodge_started = p.game_time - 0.01
	p.take_damage(5.0, Vector2.INF, e)
	_check(_near(p.meters.fill, Striker.CLOSE_METER * 2.0), "the next dodge again, also where the attack does not ask first")
	p.weapon["weapon"] = "sword"
	await _frames(2)
	p.meters.fill = 0.9
	p.dodge_started = p.game_time
	p.invuln = 0.2
	p.can_be_hit(e)
	_check(p.meters.focused > 0.0 and p.meters.fill == 0.0, "a sword: it can fill the last of the Focus")
	p.meters.focused = 1.0
	p.dodge_started = p.game_time - 0.01
	p.can_be_hit(e)
	_check(_near(p.meters.focused, 1.0 + Striker.CLOSE_METER * Meters.FOCUS_TIME), "Focused already, it lasts a little longer")
	p.weapon["weapon"] = "bow"
	p.quiver_left()
	p.quiver = 1
	p.dodge_started = p.game_time - 0.02
	p.can_be_hit(e)
	_check(p.quiver == 2, "a bow: an arrow")
	p.weapon["weapon"] = "staff"
	p.mana = 0.0
	p.dodge_started = p.game_time - 0.03
	p.can_be_hit(e)
	_check(_near(p.mana, p.mana_cap() * Striker.CLOSE_MANA), "a staff: some mana")
	p.weapon["weapon"] = "sword"
	p.invuln = 0.0
	await _frames(20)
	p.invuln = 0.5
	p.meters.fill = 0.0
	p.meters.focused = 0.0
	p.can_be_hit(e)
	_check(p.meters.fill == 0.0, "the moment after a hurt is no Close Call")
	p.invuln = 0.0

	# Flank.
	lv.perks[0] = ["punish", "flank"]
	_stand(p, e, true)
	_check(_near(_hit(p, e), 105.0), "Flank: 5% more from behind")
	_stand(p, e, false)
	_check(_near(_hit(p, e), 100.0), "from in front as ever")

	# Keep the Chain.
	lv.perks[0] = ["punish"]
	_check(await _step_after_dodge(p) == 0, "a dodge starts the combo again")
	lv.perks[0] = ["punish", "flank", "keep_the_chain"]
	_check(await _step_after_dodge(p) == 1, "with Keep the Chain it carries on where it was")

	# Hot Streak: 2% a crit, up to 10%, gone 5 s after the last.
	lv.perks[0] = ["punish", "close_call", "hot_streak"]
	_stand(p, e, false)
	p.weapon["crit_damage"] = 2.0
	p.weapon["crit"] = 1.0
	_check(_near(_hit(p, e), 200.0), "the first crit is a crit as ever")
	p.weapon["crit"] = 0.0
	_check(_near(_hit(p, e), 102.0), "Hot Streak: after it you do 2% more")
	_check(_near(_hit(p, e), 102.0), "a hit that does not crit does not end it")
	p.weapon["crit"] = 1.0
	for n in 8:
		_hit(p, e)
	p.weapon["crit"] = 0.0
	_check(_near(_hit(p, e), 110.0) and s.glinting(0), "10% at most, and the weapon glints")
	await _frames(int(Striker.STREAK_TIME * 60.0) - 10)
	_check(_near(_hit(p, e), 110.0), "nearly 5 s later it holds")
	await _frames(15)
	_check(_near(_hit(p, e), 100.0) and not s.glinting(0), "and then it is gone")
	p.weapon["crit"] = 1.0
	_hit(p, e)
	p.weapon["crit"] = 0.0
	lv.perks[0] = ["punish"]
	await _frames(2)
	lv.perks[0] = ["punish", "close_call", "hot_streak"]
	_check(_near(_hit(p, e), 100.0), "forgotten, nothing of it is left")

	# Third Wind: every third finisher that hits, on anything.
	lv.perks[0] = ["punish", "close_call", "hot_streak", "third_wind"]
	p.dodge_charges = 0
	p.dodge_refill = 0.0
	lv.finisher(p, [e])
	lv.finisher(p, [boss])
	_check(p.dodge_charges == 0, "Third Wind: two finishers bring nothing")
	lv.finisher(p, [])
	_check(p.dodge_charges == 0, "one that hits nothing does not count")
	lv.finisher(p, [e, boss])
	_check(p.dodge_charges == p.dodge_most(), "the third brings the dodge back")
	p.dodge_charges = 0
	var arrow := _shot(p, "", true)
	for n in 4:
		arrow["through"] = n
		lv.finisher(p, [e], arrow)
	_check(int(s.winds[0]) == 1 and p.dodge_charges == 0, "an arrow that goes on through four is one finisher")
	lv.perks[0] = ["punish"]
	await _frames(2)
	_check(int(s.winds[0]) == 0, "forgotten, the count is gone")
	p.dodge_charges = p.dodge_most()
	# A real chain: three finishers of the sword.
	lv.perks[0] = ["punish", "close_call", "hot_streak", "third_wind"]
	p._reset_combo()
	await _frames(20)
	p.dodge_charges = 0
	p.input.stick_aim = Vector2.RIGHT
	p.input.attack_held = true
	var from: int = p.dodge_charges
	var took := await _wait(func():
		p.global_position = e.global_position + Vector2(-40, 0)
		p.dodge_refill = 0.0
		return p.dodge_charges > from, 900)
	p.input.attack_held = false
	_check(took > 0, "a sword's third finisher brings it back (after %.1f s)" % (float(took) / 60.0))
	await _frames(40)

	# Achilles Heel: the walk, not the blows; bosses too; two never add up.
	lv.perks[0] = ["punish", "close_call", "hot_streak", "achilles_heel"]
	_hit(p, e)
	_check(e.heel_left == 0.0, "a hit that does not crit slows nobody")
	p.weapon["crit"] = 1.0
	_hit(p, e)
	_hit(p, boss)
	_check(_near(e.heel_left, 3.0) and _near(boss.heel_left, 3.0), "Achilles Heel: a crit slows its walk for 3 s, a boss's too")
	e.mode = "circle"
	_check(_near(e.walk_share(), 0.85), "it walks 15% slower")
	_hit(p, e)
	_check(_near(e.walk_share(), 0.85), "however often it is crit")
	e.mode = "lunge"
	_check(e.walk_share() == 1.0, "its lunge is as quick as ever")
	e.mode = "circle"
	var more: float = lv.more(p, e)
	_check(_near(_hit(p, e), 200.0 * (1.0 + more)), "and it takes no more damage for it")
	p.weapon["crit"] = 0.0
	var w = Wyrm.new()
	_check(w.walk_share() == 1.0, "(the Shale Wyrm's weave as ever)")
	w.heel(0.15, 3.0)
	w.mode = "weave"
	_check(_near(w.walk_share(), 0.85), "the Shale Wyrm's weave is its walk")
	w.free()
	# How far a hound walks with it and without.
	var ways: Array = []
	for slow in [false, true]:
		var h = _foe(g, "hound", p.global_position + Vector2(700, 0))
		h.set_physics_process(true)
		await _frames(2)
		if slow:
			h.heel(0.15, 60.0)
		h.target = p
		ways.append(h.walk_share())
		h.queue_free()
	_check(_near(float(ways[0]), 1.0) and _near(float(ways[1]), 0.85), "(asked of one that walks: %s)" % str(ways))

	# Execution.
	lv.perks[0] = ["punish", "execution"]
	var weak = _foe(g, "hound", p.global_position + Vector2(44, 0))
	weak.max_hp = 100.0
	weak.hp = 60.0
	_hit(p, weak, 30.0, false)
	_check(not weak.dead and _near(weak.hp, 30.0), "a blow that is no finisher executes nobody")
	_hit(p, weak, 4.0, true)
	_check(not weak.dead and _near(weak.hp, 26.0), "a finisher that leaves it above a quarter does not either")
	_hit(p, weak, 4.0, true)
	_check(weak.dead, "Execution: a finisher that leaves it below a quarter finishes it")
	var el = _foe(g, "hound", p.global_position + Vector2(44, 0), true)
	el.max_hp = 1000.0
	el.hp = 1000.0
	_check(_near(_hit(p, el, 100.0, true), 100.0), "an elite above a quarter takes the finisher as ever")
	el.hp = 240.0
	_check(_near(_hit(p, el, 100.0, true), 125.0) and not el.dead, "below it, a quarter more, and it is not finished off")
	_check(_near(_hit(p, el, 10.0, false), 10.0), "only from a finisher")
	boss.max_hp = 1000.0
	boss.hp = 200.0
	_check(_near(_hit(p, boss, 100.0, true), 125.0) and not boss.dead, "a boss the same")
	var one := _shot(p, "", true)
	var far = _foe(g, "slinger", p.global_position + Vector2(200, 0))
	far.max_hp = 100.0
	far.hp = 40.0
	_hit(p, far, 20.0, false, one)
	_check(far.dead, "an arrow that is a finisher finishes too")
	lv.perks[0] = ["punish"]
	el.hp = 240.0
	_check(_near(_hit(p, el, 100.0, true), 100.0), "without it, nothing of the sort")
	await _leave(g)


## The step of the combo that follows the first blow, with a dodge in between.
func _step_after_dodge(p) -> int:
	p._reset_combo()
	p.input.attack_held = false
	await _frames(40)
	p.dodge_charges = p.dodge_most()
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _wait(func(): return p.current_step == 0, 30)
	p.input.attack_pressed = false
	p.input.attack_held = false
	await _wait(func(): return p.hit_time < 0.0, 60)
	p.input.dash_pressed = true
	p.input.move = Vector2.RIGHT
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO
	await _wait(func(): return p.dodge_timer <= 0.0, 30)
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _wait(func(): return p.current_step >= 0, 30)
	var step: int = p.current_step
	p.input.attack_pressed = false
	p.input.attack_held = false
	return step
