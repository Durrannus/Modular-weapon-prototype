extends SceneTree
## The role trees as Darren settled them on 23 and 24 December (perks.gd): what each perk does, that it does nothing
## without being learnt, and that nothing is left of it once it is forgotten. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/role_trees.gd [-- only=shared,striker,warden,mender,mending,downed]
## With `shots=/some/folder` (and a window) it saves pictures of the perks at work instead.
##
## (The trees' shape, the forge's levels and what falling costs are in highlands_levels.gd; two computers with perks are
## in online_highlands.gd.)

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const Striker := preload("res://scripts/highlands/striker.gd")
const Warden := preload("res://scripts/highlands/warden.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Downed := preload("res://scripts/highlands/downed.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Mender := preload("res://scripts/highlands/mender.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const Make := preload("res://scripts/foes/make.gd")
const Guardian := preload("res://scripts/cave/guardian.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const PerkLights := preload("res://scripts/ui/perk_lights.gd")
const Art := preload("res://scripts/art.gd")
const FoeHarm := preload("res://scripts/foes/foe_harm.gd")
const MANY := 99999.0


## An arrow that goes on through, as levels.gd's finisher() sees one.
class Pierce:
	extends RefCounted
	var through := 0


var fails := 0
var checks := 0
var only: Array = []
var shot_dir := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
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
	if shot_dir != "":
		await _shots()
		quit()
		return
	if only.is_empty() or "shared" in only:
		await _shared()
	if only.is_empty() or "striker" in only:
		await _striker()
	if only.is_empty() or "warden" in only:
		await _warden()
		await _warden_coop()
	if only.is_empty() or "mender" in only:
		await _mender()
		await _mender_coop()
		await _mending()
	if "mending" in only:
		await _mending()
	if only.is_empty() or "downed" in only:
		await _downed()
	if only.is_empty() or "lights" in only:
		await _lights()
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
	g.watchpost.journal = "given"    # (the smith has had his journal: the wait for it is tests/highlands_trees_wait.gd's)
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
	_check(not "keep_the_chain" in lv.lights.lit(0), "(and nothing is lit)")
	lv.perks[0] = ["punish", "flank", "keep_the_chain"]
	_check(await _step_after_dodge(p) == 1, "with Keep the Chain it carries on where it was")
	_check("keep_the_chain" in lv.lights.lit(0), "and its icon is lit")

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


# --- The Warden -----------------------------------------------------------------------------------

## A hit of this enemy's on p, of `amount` before anything is taken off: what it cost.
func _struck(p, amount: float, by = null, afar := false) -> float:
	p.invuln = 0.0
	p.hurt_vel = Vector2.ZERO
	var was: float = p.hp
	# (`amount` as it lands: an ordinary enemy's blow is made FoeHarm.HARDER as hard, version 172)
	p.take_damage(amount / PlayerScript.HURT_SHARE / FoeHarm.of(1.0, by), p.global_position + Vector2(30, 0), by, afar)
	return was - p.hp


## The Warden's taunt, as good as new.
func _fresh(lv, i := 0) -> void:
	for e in lv.warden.taunted[i]:
		if is_instance_valid(e):
			e.challenge_left = 0.0
	lv.warden.taunted[i] = []
	lv.warden.rest[i] = 0.0


func _dodge(p, way: Vector2) -> void:
	p.input.move = way
	p.dodge_charges = p.DODGE_MAX_CHARGES
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO


func _warden() -> void:
	var g = await _game()
	var lv = g.levels
	var wd = lv.warden
	var p = g.players[0]
	var home: Vector2 = p.global_position
	p.max_hp = 1000.0
	p.hp = 1000.0
	var e = _foe(g, "hound", home + Vector2(44, 0))
	var other = _foe(g, "goblin", home + Vector2(60, 30))
	var boss = _boss(g, home + Vector2(0, -140))

	# Challenge.
	lv.finisher(p, [e])
	_check(e.challenge_left == 0.0, "without Challenge a finisher taunts nobody")
	lv.perks[0] = ["challenge"]
	e.threat.took = [5.0, 0.0, 0.0, 0.0]
	lv.finisher(p, [e, other, boss])
	_check(e.challenged_by == p and _near(e.challenge_left, 5.0) and _near(other.challenge_left, 5.0), "Challenge: every enemy the finisher hits turns on you for 5 s")
	_check(boss.challenged_by == p and _near(boss.challenge_left, 3.0), "a boss for 3 s")
	_check(e.threat.took == [0.0, 0.0, 0.0, 0.0], "and forgets what everybody has done to it")
	var third = _foe(g, "hound", home + Vector2(30, 60))
	await _frames(1)
	lv.finisher(p, [third])
	_check(third.challenge_left == 0.0, "while a taunt is going on, another finisher taunts nobody new")
	_check(_near(_struck(p, 20.0, e), 15.0), "their hits on you are a quarter less")
	_check(_near(_struck(p, 20.0, third), 20.0), "nobody else's are")
	other.challenge_left = 0.0
	boss.challenge_left = 0.0
	await _frames(2)
	_check(not wd.ready(0) and wd.rest[0] == 0.0, "(the taunt lasts as long as the last of them)")
	e.challenge_left = 0.0
	await _frames(1)
	_check(_near(wd.rest[0], Warden.TAUNT_REST, 0.05) and _near(Warden.TAUNT_REST, 20.0), "when it is over, 20 s in which you can taunt nothing")
	lv.finisher(p, [third])
	_check(third.challenge_left == 0.0, "nothing at all: the wait is yours, not each enemy's")
	wd.rest[0] = 0.01
	await _frames(2)
	lv.finisher(p, [third])
	_check(_near(third.challenge_left, 5.0), "and then again")
	# A staff's or a bow's finisher arrives in pieces: the later ones still belong to it.
	_fresh(lv)
	var shot := Pierce.new()
	lv.finisher(p, [e], shot)
	await _frames(3)
	lv.finisher(p, [other], shot)
	_check(e.challenge_left > 0.0 and other.challenge_left > 0.0, "what the same finisher hits a moment later is taunted too")
	# Forgotten in the middle of it: the enemies are free, and nothing is owed.
	lv.perks[0] = []
	await _frames(2)
	_check(e.challenge_left == 0.0 and other.challenge_left == 0.0, "a Challenge that is forgotten lets go of them")

	# Unmoved.
	for k in 3:
		lv.perks[0] = ["challenge", "unmoved"] if k < 2 else ["challenge"]
		p.current_step = 0 if k != 1 else -1
		var cost := _struck(p, 5.0, e)
		var knocked: bool = p.hurt_vel.length() > 1.0
		p.shove(Vector2(600, 0))
		var thrown: bool = p.hurt_vel.length() > 500.0
		p.current_step = -1
		p._reset_combo()
		_check(cost > 0.0 and knocked == (k > 0) and thrown == (k > 0), ["Unmoved: in the middle of a swing nothing throws you, not a hit, not a bash; it still hurts", "out of a swing it does", "and so it does without the perk"][k])
	lv.perks[0] = ["challenge", "unmoved"]
	p.hold_button = 0
	_check(lv.unmoved(p), "a rune you hold is kept going too")
	p.hold_button = -1
	p.hurt_vel = Vector2.ZERO
	# As they do it: the brute's bash, the boar's rush.
	for kind in ["scrap_brute", "boar"]:
		_check(FileAccess.get_file_as_string("res://scripts/foes/%s.gd" % kind).contains("p.shove("), "%s throws through player.gd's shove()" % kind)
	_check(FileAccess.get_file_as_string("res://scripts/foes/crown_fx.gd").contains("p.shove("), "and Rattlecrown's shockwave does")

	# Payback.
	lv.perks[0] = ["challenge", "payback"]
	for id in ["bronze_guard_helm", "bronze_cuirass", "bronze_legplates"]:
		p.gear.kits[0].armour[Armour.slot_of(id)] = id
	var guard: float = p.gear.defence(0)
	_check(guard > 0.0, "(they wear something: %.0f)" % guard)
	e.hp = MANY
	other.hp = MANY
	_struck(p, 5.0, e)
	_struck(p, 5.0, e)
	_struck(p, 5.0, other)
	_struck(p, 5.0, e, true)
	_check(e.hp == MANY and other.hp == MANY, "Payback: two hits of one enemy and one of another do nothing yet, and a stone does not count")
	p.weapon["crit"] = 1.0
	_struck(p, 5.0, e)
	_check(_near(MANY - e.hp, guard * Warden.PAYBACK_SHARE) and other.hp == MANY, "the third of the same enemy's, up close, costs it a sixth of your defence (in thirds of a point since version 173), and never as a crit (%.2f of %.0f)" % [MANY - e.hp, guard])
	p.weapon["crit"] = 0.0
	e.hp = MANY
	_struck(p, 5.0, e)
	_struck(p, 5.0, e)
	_check(e.hp == MANY, "and then its count begins again")
	lv.perks[0] = ["challenge"]
	await _frames(2)
	lv.perks[0] = ["challenge", "payback"]
	_struck(p, 5.0, e)
	_check(e.hp == MANY, "forgotten, the count is gone")

	p.gear.kits[0].armour.clear()

	# Tempered.
	_fresh(lv)
	lv.perks[0] = ["challenge", "tempered"]
	p.dodge_charges = 0
	lv.finisher(p, [e])
	_check(p.dodge_charges == p.dodge_most(), "Tempered: your taunt brings your dodge back")
	p.dodge_charges = 0
	await _frames(1)
	lv.finisher(p, [e])
	_check(p.dodge_charges == 0, "a finisher that taunts nobody does not")
	_fresh(lv)
	lv.perks[0] = ["challenge"]
	lv.finisher(p, [e])
	_check(p.dodge_charges == 0, "nor does a taunt without Tempered")

	# Rally.
	_fresh(lv)
	lv.perks[0] = ["challenge", "rally"]
	lv.finisher(p, [e])
	_check(wd.rallied[0] == 0.0, "(no Rally while the taunt goes on)")
	e.challenge_left = 0.0
	await _frames(1)
	_check(_near(wd.rallied[0], 5.0, 0.05) and _near(_struck(p, 20.0, third), 18.0), "Rally: when the taunt ends you take 10% less for 5 s")
	wd.rallied[0] = 0.01
	await _frames(2)
	p.hp = p.max_hp
	_check(_near(_struck(p, 20.0, third), 20.0), "and then as ever")
	_fresh(lv)
	var brief = _foe(g, "hound", home + Vector2(-40, 0))
	lv.finisher(p, [brief])
	brief.hp = 1.0
	brief._apply_damage(5.0, false, Color.WHITE)
	await _frames(2)
	_check(wd.rallied[0] > 0.0 and wd.rest[0] > 19.0, "everything taunted dead: the taunt ends there, and Rally starts")
	lv.perks[0] = ["challenge"]
	await _frames(1)
	_check(wd.rallied[0] == 0.0, "a Rally that is forgotten is over")

	# Shoulder Charge.
	_fresh(lv)
	lv.perks[0] = ["challenge", "shoulder_charge"]
	other.global_position = home + Vector2(0, 400)
	third.global_position = home + Vector2(0, 440)
	boss.global_position = home + Vector2(0, -400)
	p.global_position = home
	e.global_position = home + Vector2(44, 0)
	e.knock = Vector2.ZERO
	await _dodge(p, Vector2.RIGHT)
	await _wait(func(): return e.challenge_left > 0.0, 20)
	_check(e.challenged_by == p and e.knock.x > 0.0, "Shoulder Charge: what the dodge runs into is shoved and taunted")
	_check(e.stun_time > 0.3 and e.stunned(), "a small one lies flat for a moment, stunned")
	await _frames(60)
	_fresh(lv)
	wd.rest[0] = 20.0
	e.stun_time = 0.0
	e.knock = Vector2.ZERO
	p.global_position = home
	e.global_position = home + Vector2(44, 0)
	await _dodge(p, Vector2.RIGHT)
	await _wait(func(): return e.knock.x > 0.0, 20)
	_check(e.knock.x > 0.0 and e.stun_time > 0.0 and e.challenge_left == 0.0, "while you wait for the taunt it still shoves and floors them, but taunts nobody")
	await _frames(60)
	var brute = _foe(g, "scrap_brute", home + Vector2(46, 0))
	e.global_position = home + Vector2(0, 480)
	wd.rest[0] = 0.0
	p.global_position = home
	await _dodge(p, Vector2.RIGHT)
	await _wait(func(): return brute.challenge_left > 0.0, 20)
	_check(brute.challenge_left > 0.0 and brute.stun_time <= 0.0, "a brute is taunted but stays on its feet")
	await _frames(60)
	_fresh(lv)
	lv.perks[0] = ["challenge"]
	brute.knock = Vector2.ZERO
	p.global_position = home
	brute.global_position = home + Vector2(46, 0)
	await _dodge(p, Vector2.RIGHT)
	await _frames(12)
	_check(brute.challenge_left == 0.0 and brute.knock == Vector2.ZERO, "without it a dodge only dodges")

	# Unbroken.
	var falls := [0]
	p.knocked_out.connect(func(_who): falls[0] += 1)
	lv.perks[0] = ["challenge", "unbroken"]
	p.hp = 10.0
	_struck(p, 500.0, brute)
	_check(p.hp == 1.0 and falls[0] == 0 and p.invuln >= 1.95, "Unbroken: the blow that would knock you out leaves you on 1 health, untouchable for 2 s")
	_check(_near(wd.unbroken_wait[0], 120.0), "once every two minutes")
	_struck(p, 500.0, brute)
	_check(falls[0] == 1, "the next one in that time knocks you out")
	await _leave(g)


func _warden_coop() -> void:
	var g = await _game(2)
	var lv = g.levels
	var wd = lv.warden
	var w = g.players[0]
	var t = g.players[1]
	var home: Vector2 = w.global_position
	for q in [w, t]:
		q.max_hp = 1000.0
		q.hp = 1000.0
	var e = _foe(g, "hound", home + Vector2(44, 0))
	lv.perks[0] = ["challenge", "bodyguard"]
	_check(lv.warden.shows_ring(0) and not lv.warden.shows_ring(1), "in co-op a Warden's reach is drawn round their feet")
	t.hp = 300.0
	_check(_near(_struck(t, 20.0, e), 20.0) and w.hp == 1000.0, "Bodyguard: a friend with health enough takes their own hits")
	t.hp = 190.0
	_check(_near(_struck(t, 20.0, e), 15.0) and _near(w.hp, 995.0), "below a fifth, a quarter of each hit is yours")
	_check(w.hurt_vel == Vector2.ZERO, "(it throws you nowhere)")
	t.hp = 210.0
	w.hp = 1000.0
	_check(_near(_struck(t, 20.0, e), 20.0), "back above it, no more")
	t.hp = 190.0
	t.global_position = home + Vector2(0, Warden.RING + 40.0)
	_check(_near(_struck(t, 20.0, e), 20.0) and w.hp == 1000.0, "nor out of reach")
	t.global_position = home + Vector2(100, 0)
	w.is_down = true
	t.hp = 190.0
	_check(_near(_struck(t, 20.0, e), 20.0), "nor from a Warden who is down")
	w.is_down = false
	w.hp = 100.0
	t.hp = 1000.0
	_check(_near(_struck(w, 20.0, e), 20.0), "and nobody does it for the Warden")
	# Rally reaches the friend who is close.
	lv.perks[0] = ["challenge", "rally"]
	lv.finisher(w, [e])
	e.challenge_left = 0.0
	await _frames(1)
	_check(_near(_struck(t, 20.0, e), 18.0), "Rally: a friend close by takes 10% less too")
	_fresh(lv)
	wd.rallied = [0.0, 0.0]
	t.global_position = home + Vector2(0, Warden.RING + 40.0)
	lv.finisher(w, [e])
	e.challenge_left = 0.0
	await _frames(1)
	_check(_near(_struck(t, 20.0, e), 20.0) and wd.rallied[0] > 0.0, "one further off does not")
	# A taunted enemy's quarter less is for the Warden alone.
	_fresh(lv)
	lv.perks[0] = ["challenge"]
	lv.finisher(w, [e])
	w.hp = 1000.0
	wd.rallied = [0.0, 0.0]
	_check(_near(_struck(t, 20.0, e), 20.0) and _near(_struck(w, 20.0, e), 15.0), "a taunted enemy hits the Warden a quarter less, and nobody else")
	# Unbroken saves the friend.
	lv.perks[0] = ["challenge", "unbroken"]
	t.global_position = home + Vector2(100, 0)
	t.hp = 10.0
	_struck(t, 500.0, e)
	_check(t.hp == 1.0 and _near(wd.unbroken_wait[0], 120.0) and t.invuln >= 1.95, "Unbroken saves a friend close by, and is spent")
	wd.unbroken_wait[0] = 0.0
	t.global_position = home + Vector2(0, Warden.RING + 40.0)
	t.hp = 10.0
	var falls := [0]
	t.knocked_out.connect(func(_who): falls[0] += 1)
	_struck(t, 500.0, e)
	_check(falls[0] == 1 and wd.unbroken_wait[0] == 0.0, "not one further off, and it stays ready")
	_check(lv.net_state().has(wd.state()), "(two machines compare all of it)")
	await _leave(g)


# --- The Mender -----------------------------------------------------------------------------------

func _mender() -> void:
	var g = await _game()
	var lv = g.levels
	var md = lv.mender
	var p = g.players[0]
	var home: Vector2 = p.global_position
	var full: float = p.max_hp
	var e = _foe(g, "hound", home + Vector2(44, 0))

	# Kindle.
	lv.finisher(p, [e])
	_check(md.sparks.is_empty(), "without Kindle a finisher knocks out no Spark")
	lv.perks[0] = ["kindle"]
	lv.finisher(p, [e])
	_check(md.sparks.size() == 1 and _near(md.sparks[0]["left"], 5.0) and md.sparks[0]["at"].x > e.global_position.x, "Kindle: a finisher knocks a Spark out, beyond the enemy, for 5 s")
	lv.finisher(p, [e])
	_check(md.sparks.size() == 1 and _near(md.wait[0], 12.0), "one every 12 s at most")
	md.wait[0] = 0.0
	lv.finisher(p, [e])
	_check(md.sparks.size() == 2, "and after them another")
	md.sparks.resize(1)
	p.global_position = md.sparks[0]["at"]
	await _frames(2)
	_check(md.sparks.size() == 1, "at full health a Spark is left lying")
	p.hp = full * 0.5
	await _frames(1)
	_check(md.sparks.is_empty() and _near(p.hp, full * 0.53), "walking over it heals 3%% (%.1f of %.0f)" % [p.hp, full])
	md.sparks.append({"at": home + Vector2(0, 300), "left": 5.0, "by": 0})
	await _frames(294)
	var there: int = md.sparks.size()
	await _frames(12)
	_check(there == 1 and md.sparks.is_empty(), "it goes out after 5 s")
	md.sparks.append({"at": home + Vector2(0, 300), "left": 5.0, "by": 0})
	lv.perks[0] = []
	await _frames(1)
	_check(md.sparks.is_empty(), "and with Kindle forgotten")

	# Banked Warmth.
	lv.perks[0] = ["kindle", "banked_warmth"]
	p.hp = full
	for k in 4:
		md.sparks.append({"at": p.global_position, "left": 5.0, "by": 0})
		await _frames(1)
		_check(_near(md.shield[0], full * minf(0.03 * float(k + 1), 0.09)), "Banked Warmth: Spark %d at full health: a shield of %.1f" % [k + 1, md.shield[0]])
	_check(md.sparks.size() == 1, "(with the shield full the fourth stays lying)")
	_check(_near(lv.shield_share(p), 0.09) and _near(g.hud.warded(p), 0.09), "the health bar shows it")
	md.sparks.clear()
	_check(_near(_struck(p, 5.0, e), 0.0) and _near(md.shield[0], full * 0.09 - 5.0), "it takes a hit before you do")
	_check(_near(_struck(p, 10.0, e), 10.0 - (full * 0.09 - 5.0)) and md.shield[0] == 0.0, "and what it cannot hold is yours")
	md.shield[0] = 5.0
	md.shield_by[0] = 0
	lv.perks[0] = ["kindle"]
	await _frames(1)
	_check(md.shield[0] == 0.0, "forgotten, the shield is gone")

	# Bolster.
	p.hp = full * 0.5
	lv.perks[0] = ["kindle", "bolster"]
	md.sparks.append({"at": p.global_position, "left": 5.0, "by": 0})
	await _frames(1)
	_check(_near(_hit(p, e), 105.0), "Bolster: whoever takes a Spark does 5% more")
	_check(_near(md.strong[0], 6.0, 0.05), "for 6 s")
	md.strong[0] = 0.01
	await _frames(2)
	_check(_near(_hit(p, e), 100.0), "and then as ever")

	# Flare.
	lv.perks[0] = ["kindle", "flare"]
	p.weapon["crit"] = 1.0
	var far = _foe(g, "hound", p.global_position + Vector2(0, 200))
	e.global_position = p.global_position + Vector2(40, 0)
	e.hp = MANY
	e.knock = Vector2.ZERO
	md.sparks.append({"at": p.global_position, "left": 5.0, "by": 0})
	p.hp = full * 0.5
	await _frames(1)
	_check(_near(MANY - e.hp, float(p.weapon["damage"]) * 0.5) and e.knock.x > 0.0, "Flare: a Spark that is taken hurts what is close by half a blow, never as a crit, and shoves it back (%.2f)" % (MANY - e.hp))
	_check(far.hp == MANY, "not what is further off")
	p.weapon["crit"] = 0.0

	# Drift.
	lv.perks[0] = ["kindle", "drift"]
	md.wait[0] = 0.0
	md.sparks.clear()
	lv.finisher(p, [e])
	_check(_near(md.sparks[0]["left"], 10.0), "Drift: a Spark lasts twice as long")
	e.global_position += Vector2(0, 300)
	p.hp = full
	await _frames(20)
	md.sparks[0]["at"] = p.global_position + Vector2(150, 0)
	await _frames(30)
	_check(_near(md.sparks[0]["at"].distance_to(p.global_position), 150.0), "it stays where it is while nobody is hurt (%.1f)" % md.sparks[0]["at"].distance_to(p.global_position))
	p.hp = full * 0.5
	await _frames(30)
	_check(_near(md.sparks[0]["at"].distance_to(p.global_position), 115.0, 3.0), "and floats to whoever is (%.0f)" % md.sparks[0]["at"].distance_to(p.global_position))
	_check(await _wait(func(): return md.sparks.is_empty(), 200) >= 0 and p.hp > full * 0.5, "until they have it")

	# Hearth.
	lv.perks[0] = ["kindle", "hearth"]
	e.global_position += Vector2(0, 500)
	p.global_position = home
	p.hp = full * 0.5
	p.gear.kits[0].calm = 0.0
	await _frames(200)
	_check(not md.lit[0], "Hearth: not until you are 8 s out of the fight")
	p.gear.kits[0].calm = 7.9
	await _frames(12)
	_check(md.lit[0], "then, standing still, the circle lights")
	p.hp = full * 0.5
	await _frames(60)
	_check(_near(p.hp, full * 0.51, full * 0.001), "and heals 1%% a second (%.2f)" % (p.hp - full * 0.5))
	p.global_position += Vector2(200, 0)
	p.hp = full * 0.5
	await _frames(60)
	_check(not md.lit[0] and _near(p.hp, full * 0.502, full * 0.0005), "walked off, it is out, and you go on healing 0.2%% a second (%.2f)" % (p.hp - full * 0.5))
	await _frames(70)
	_check(md.lit[0], "stand still for 2 s and it lights again")
	_struck(p, 5.0, e)
	var before: float = p.hp
	await _frames(30)
	_check(not md.lit[0] and p.hp > before, "a hit puts it out; what you carry goes on in the fight")
	_check(_near(md.glow[0], 59.5, 0.1), "for a minute in all")
	lv.perks[0] = ["kindle"]
	await _frames(1)
	_check(md.glow[0] == 0.0, "and is gone when it is forgotten")
	await _leave(g)


func _mender_coop() -> void:
	var g = await _game(2)
	var lv = g.levels
	var md = lv.mender
	var m = g.players[0]
	var t = g.players[1]
	var home: Vector2 = m.global_position
	var full: float = t.max_hp
	var e = _foe(g, "hound", home + Vector2(0, 400))
	# Anyone takes a Spark, and it is the Mender's perks that count.
	lv.perks[0] = ["kindle", "bolster", "banked_warmth"]
	t.hp = full * 0.5
	md.sparks.append({"at": t.global_position, "left": 5.0, "by": 0})
	await _frames(1)
	_check(_near(t.hp, full * 0.53) and md.sparks.is_empty(), "a friend may take your Spark")
	_check(_near(_hit(t, e), 105.0) and _near(_hit(m, e), 100.0), "and does the 5% more, not you")
	t.hp = full
	md.sparks.append({"at": t.global_position, "left": 5.0, "by": 0})
	await _frames(1)
	_check(_near(md.shield[1], full * 0.03) and md.shield[0] == 0.0, "or has the shield")
	lv.perks[0] = ["kindle"]
	await _frames(1)
	_check(md.shield[1] == 0.0 and _near(_hit(t, e), 100.0), "all of it gone when the Mender forgets")
	# Drift goes to whoever is worse off.
	lv.perks[0] = ["kindle", "drift"]
	m.global_position = home
	t.global_position = home + Vector2(200, 0)
	m.hp = m.max_hp * 0.6
	t.hp = t.max_hp * 0.4
	md.sparks.append({"at": home + Vector2(90, 0), "left": 9.0, "by": 0})
	await _frames(20)
	_check(md.sparks[0]["at"].x > home.x + 100.0, "Drift goes to whoever is hurt the most, though the other is nearer")
	md.sparks.clear()
	# The Hearth warms everybody in it.
	lv.perks[0] = ["kindle", "hearth"]
	t.global_position = home + Vector2(60, 0)
	m.gear.kits[0].calm = 99.0
	await _wait(func(): return md.lit[0], 200)
	t.hp = full * 0.5
	await _frames(60)
	_check(_near(t.hp, full * 0.51, full * 0.001), "a friend in your Hearth heals too")
	t.global_position = home + Vector2(300, 0)
	t.hp = full * 0.5
	await _frames(60)
	_check(_near(t.hp, full * 0.502, full * 0.0005) and md.glow[1] > 58.0, "and takes the warmth along")
	await _leave(g)


## The runes, each as it is played: weapon parts, what is pressed ("" for a passive one) and how long it is given.
const RUNE_KITS := {
	"sword": ["iron_broadsword", "wrapped_grip", "plain_pommel", ["shockwave", "shards", "leap", "whirlwind", "weak_point", "ghostwield"]],
	"hammer": ["iron_maul", "bound_haft", "plain_weight", ["hook", "momentum", "stagger", "aftershock", "quake", "bulwark"]],
	"bow": ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["ricochet", "pierce", "steady_aim", "volley", "snipe", "arrow_rain"], "iron_arrows"],
	"staff": ["iron_apprentice", "carved_shaft", "plain_cap", ["orbit", "chain", "overflow", "nova", "lance", "spectre"], "iron_crystal"],
}


## Mending Runes, with every rune there is.
func _mending() -> void:
	var all := 0
	for kind in RUNE_KITS:
		var kit: Array = RUNE_KITS[kind]
		for rune in kit[3]:
			all += 1
			await _mending_rune(kit, rune)
	_check(all == SwingBuild.FITTINGS.values().filter(func(f): return f["kind"] == "rune").size(), "(every rune in the game, %d)" % all)
	# Alone: when a rune hits.
	var g = await _game()
	var lv = g.levels
	var md = lv.mender
	var p = g.players[0]
	var e = _foe(g, "hound", p.global_position + Vector2(60, 0))
	p.hp = p.max_hp * 0.5
	p._dealt()
	_check(p.hp == p.max_hp * 0.5, "without Mending Runes a rune heals nobody")
	lv.perks[0] = ["mending_runes"]
	_hit(p, e)
	_check(p.hp == p.max_hp * 0.5, "alone, a plain blow heals nothing")
	p._nova(1.0, 1.0, Color.WHITE, p.global_position)
	_check(_near(p.hp, p.max_hp * 0.52), "a rune that hits an enemy heals you 2%")
	p._nova(1.0, 1.0, Color.WHITE, p.global_position)
	_check(_near(p.hp, p.max_hp * 0.52) and _near(md.mended[0][0], 10.0), "once in 10 s")
	md.mended[0].clear()
	e.global_position += Vector2(900, 0)
	p._nova(1.0, 1.0, Color.WHITE, p.global_position)
	_check(_near(p.hp, p.max_hp * 0.52), "one that hits nobody does not")
	await _leave(g)


func _mending_rune(kit: Array, rune: String) -> void:
	var g = await _game(2)
	var lv = g.levels
	var md = lv.mender
	var m = g.players[0]
	var t = g.players[1]
	var home: Vector2 = m.spawn_point + Vector2(-60, 70)
	var parts := kit.duplicate(true)
	parts[3] = [rune, "", "", ""]
	g.builds[0].set_data(parts)
	g.builds[0].changed.emit()
	await _frames(40)
	m.weapon["crit"] = 0.0
	lv.perks[0] = ["mending_runes"]
	var foes: Array = []
	for at in [Vector2(56, 0), Vector2(110, 22), Vector2(120, -30)]:
		var e = _foe(g, "hound", home + at)
		e.knock_resist = 0.0
		foes.append(e)
	var active: bool = str(SwingBuild.FITTINGS[rune]["trigger"]) == "active"
	var ground: bool = not (rune in Mender.NO_GROUND)
	for near in [true, false]:
		md.mended[0].clear()
		t.hp = t.max_hp * 0.5
		m.hp = m.max_hp * 0.5
		m.mana = m.mana_cap()
		m.ability_charge = [1.0, 1.0, 1.0]
		m._reset_combo()
		m.input.stick_aim = Vector2.RIGHT
		for k in (460 if near else 200):
			m.global_position = home
			t.global_position = home + ((Vector2(90, 0) if rune == "shards" else Vector2(34, 6)) if near else Vector2(-420, 0))
			for n in foes.size():
				foes[n].hp = MANY
			m.input.attack_held = not active and (rune != "steady_aim" or k > 200)
			m.input.ability_pressed[0] = active and k == 5
			m.input.ability_held[0] = active and k >= 5 and k < 65
			await physics_frame
			if near and t.hp > t.max_hp * 0.5:
				break
		m.input.attack_held = false
		m.input.ability_pressed[0] = false
		m.input.ability_held[0] = false
		if near:
			_check(_near(t.hp, t.max_hp * 0.54) and _near(m.hp, m.max_hp * 0.5), "Mending Runes, %s: a friend %s heals 4%%, you nothing (%.1f)" % [rune, "caught in it" if ground else "close by", t.hp - t.max_hp * 0.5])
			await _frames(90)
			_check(_near(t.hp, t.max_hp * 0.54), "...once in 10 s")
		else:
			_check(_near(t.hp, t.max_hp * 0.5), "...and one far off does not (%.1f)" % (t.hp - t.max_hp * 0.5))
	await _leave(g)


# --- Getting a friend up ----------------------------------------------------------------------------

func _knock_out(p) -> void:
	p.invuln = 0.0
	p.hp = 1.0
	_struck(p, 50.0)


func _downed() -> void:
	# Alone: at the forge at once, as ever.
	var g = await _game()
	var p = g.players[0]
	p.global_position += Vector2(200, 0)
	_knock_out(p)
	_check(g.downed == null and not p.is_down and p.hp == p.max_hp and p.global_position == p.spawn_point, "alone, you wake at the forge at once")
	await _leave(g)
	g = await _game(2)
	var lv = g.levels
	var d = g.downed
	var a = g.players[0]
	var b = g.players[1]
	var home: Vector2 = a.global_position + Vector2(160, 0)
	for i in 2:
		g.loot.purses[i].memory = 40
		g.loot.purses[i].coins = 100
	a.global_position = home
	b.global_position = home + Vector2(200, 0)
	await _frames(2)
	_knock_out(b)
	_check(b.is_down and b.global_position.distance_to(home) > 150.0 and _near(d.left[1], 20.0), "with a friend on their feet you lie where you fell, for 20 s")
	_check(g.loot.purses[1].memory == 40 and g.loot.purses[1].coins == 100, "and nothing is lost yet")
	_check(not b.can_be_hit() and _struck(b, 50.0) == 0.0, "nothing hurts whoever lies there")
	await _frames(2)
	_check(d.near(0) == -1 and not a.interact_ready, "a friend far off can do nothing")
	a.global_position = b.global_position + Vector2(-34, 0)
	await _frames(2)
	_check(d.near(0) == 1 and a.interact_ready and g.ui.prompts.any(func(q): return str(q["text"]).begins_with("Hold: get ")), "beside them the prompt says so")
	a.input.interact_held = true
	await _frames(100)
	_check(b.is_down and _near(d.up[1], 100.0 / 180.0, 0.02), "holding Use for a while is not enough (%.2f)" % d.up[1])
	a.input.interact_held = false
	await _frames(2)
	_check(d.up[1] == 0.0, "letting go starts it over")
	var left: float = d.left[1]
	a.input.interact_held = true
	var n: int = await _wait(func(): return not b.is_down, 300)
	_check(absi(n - 180) <= 3 and _near(b.hp, b.max_hp * 0.3) and b.invuln > 1.0, "after 3 s they are up on 30%% of their health (%d ticks, %.0f)" % [n, b.hp])
	_check(b.global_position.distance_to(home) > 150.0 and g.loot.purses[1].memory == 40 and g.loot.purses[1].coins == 100, "where they fell, with all they carried")
	_check(left < 20.0 and d.left[1] == 0.0, "(their time had been running)")
	a.input.interact_held = false
	# (Online: a blow struck while getting up has no lead-in, so how long that takes may not run on the drawing's clock.)
	b.rise_timer = 0.3
	b._process(0.1)
	_check(b.rise_timer == 0.3, "getting up is timed by the tick, never by the drawing")
	b.rise_timer = 0.0
	# Knocked out while something carries you (Rattlecrown's hand): it has hold of you no more.
	for how in ["grabbed", "thrown"]:
		b.carry(how, false, null)
		_knock_out(b)
		_check(b.is_down and str(b.carried) == "", "knocked out while %s, you lie there and are not drawn in his hand" % how)
		b.get_up(Vector2.INF, 0.3)
	# Helping Hand: half the time, and only for a Mender who has it.
	lv.perks[0] = ["kindle", "helping_hand"]
	_knock_out(b)
	a.global_position = b.global_position + Vector2(-34, 0)
	await _frames(2)
	a.input.interact_held = true
	n = await _wait(func(): return not b.is_down, 300)
	_check(absi(n - 90) <= 3 and _near(b.hp, b.max_hp * 0.3), "Helping Hand: in half the time, on the same 30%% (%d ticks)" % n)
	a.input.interact_held = false
	lv.perks[0] = []
	# On a controller A does it too, but not while something is after you: then A is the dodge.
	_knock_out(b)
	a.global_position = b.global_position + Vector2(-34, 0)
	a.input.using_pad = true
	await _frames(2)
	a.input.dash_held = true
	await _frames(20)
	_check(d.up[1] > 0.0, "a controller's A held gets them up as well")
	a.input.dash_held = false
	await _frames(2)
	a.use_on_dodge = false
	a.input.dash_held = true
	_check(not Downed.holds_use(a), "but not while A is only the dodge")
	a.input.dash_held = false
	a.input.interact_held = true
	_check(Downed.holds_use(a), "(Y does)")
	a.input.interact_held = false
	a.input.using_pad = false
	# A save made while somebody lies there (they quit, or the friend does) has them pay, as if they had woken.
	var c: Dictionary = g._character_now(1)
	var w: Dictionary = lv.world_data()
	_check(b.is_down and int(c["memory"]) == 20 and int(c["coins"]) == 90, "saved while lying there, half the Memory and a tenth of the coins are gone from the save")
	_check((w["markers"] as Array).size() == 1 and int(w["markers"][0][2]) == 20 and Vector2(w["markers"][0][0], w["markers"][0][1]).distance_to(b.global_position) < 2.0, "and the Memory waits where they lay")
	_check(int(g._character_now(0)["memory"]) == 40 and g.loot.purses[1].memory == 40 and lv.markers.is_empty(), "nobody else pays, and nothing is taken in the game yet")
	var again = Highlands.new()
	again.inputs = [PlayerInput.make("script")]
	again.characters = [c.duplicate(true)]
	again.world_save = {"seed": 424242, "land": WorldGen.GEN, "level": w["level"], "banked": w["banked"], "markers": w["markers"]}
	again.world_seed = 424242
	again.with_foes = false
	again.welcome = false
	again.with_events = false
	root.add_child(again)
	await _frames(3)
	var one = again.players[0]
	_check(not one.is_down and one.hp == one.max_hp and one.global_position.distance_to(one.spawn_point) < 2.0 and again.loot.purses[0].memory == 20 and again.loot.purses[0].coins == 90 and again.levels.markers.size() == 1, "loaded again they are whole, at the forge, and the Memory still waits out there")
	await _leave(again)
	# Giving up.
	b.input.interact_held = true
	await _wait(func(): return not b.is_down, 200)
	b.input.interact_held = false
	_check(b.hp == b.max_hp and b.global_position.distance_to(b.spawn_point) < 2.0, "holding Use yourself, you wake at the forge")
	_check(g.loot.purses[1].memory == 20 and g.loot.purses[1].coins == 90 and lv.markers.size() == 1, "and pay for it then")
	_check((lv.markers[0]["at"] as Vector2).distance_to(a.global_position) < 60.0, "the Memory waits where you lay")
	# Nobody comes.
	a.global_position = home + Vector2(0, 200)
	b.global_position = home + Vector2(200, 0)
	_knock_out(b)
	n = await _wait(func(): return not b.is_down, 1400)
	_check(absi(n - 1200) <= 3 and b.global_position.distance_to(b.spawn_point) < 2.0, "after 20 s you wake at the forge (%d ticks)" % n)
	# Everybody falls.
	b.global_position = home + Vector2(200, 0)
	_knock_out(b)
	_check(b.is_down, "(one lies there)")
	_knock_out(a)
	await _frames(1)
	_check(not a.is_down and not b.is_down and b.global_position.distance_to(b.spawn_point) < 2.0, "when the last one falls, everybody wakes at the forge")
	await _leave(g)


# --- Pictures ------------------------------------------------------------------------------

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


# --- A sign that a perk worked ----------------------------------------------------------------

## The icons under the health bar (ui/perk_lights.gd): each lights at the place where the perk does something and not
## otherwise, for its owner, stays a second, never more than four, and nothing two computers agree on knows of it.
func _lights() -> void:
	var g = await _game(2)
	var lv = g.levels
	var p = g.players[0]
	var q = g.players[1]
	var on = lv.lights
	var clear := func() -> void:
		for i in 2:
			on.rows[i].fill(null)
	lv.perks[0] = (Perks.TREE["striker"] as Array) + (Perks.TREE["warden"] as Array)
	lv.perks[1] = (Perks.TREE["mender"] as Array).duplicate()
	_check(on.lit(0).is_empty() and on.lit(1).is_empty(), "nothing is lit until something works")
	var before := str(lv.net_state())
	for id in PerkLights.SHOWN:
		_check(Perks.known(id) and (Art.json(PerkLights.ICONS.replace(".png", ".json"))["order"] as Array).has(id), "%s has an icon" % id)
	# How they come, stay and go.
	lv.worked(0, "flank")
	_check(on.lit(0) == ["flank"] and on.lit(1).is_empty(), "it lights for its owner alone")
	on.looks(0.9)
	lv.worked(0, "flank")
	on.looks(0.9)
	_check(on.lit(0) == ["flank"] and PerkLights.shine(on.rows[0][0]) == 1.0, "it is lit a second after the LAST time")
	on.looks(0.2)
	_check(PerkLights.shine(on.rows[0][0]) < 0.7, "then it fades")
	on.looks(0.2)
	_check(on.lit(0).is_empty(), "and is gone")
	for id in ["punish", "flank", "payback", "tempered"]:
		lv.worked(0, id)
		on.looks(0.1)
	lv.worked(0, "punish")
	on.looks(0.1)
	lv.worked(0, "unmoved")
	_check(on.lit(0) == ["punish", "unmoved", "payback", "tempered"], "a fifth takes the place of the oldest, the others stay put (%s)" % str(on.lit(0)))
	lv.worked(0, "challenge")
	_check(on.lit(0).size() == 4 and not "challenge" in on.lit(0), "one that shows itself has no icon")
	_check(str(lv.net_state()) == before, "and none of it is anything two computers must agree on")
	clear.call()
	# Each lights where it works.
	var e = _foe(g, "scrap_brute", p.global_position + Vector2(60, 0))
	e.set_physics_process(false)
	e.hp = MANY
	e.max_hp = MANY
	lv.warden.taunt(0, p, [e], ["blow", 1])
	_check("tempered" in on.lit(0), "Tempered as the taunt begins")
	clear.call()
	for k in 3:
		lv.struck(p, e, false)
		_check(("payback" in on.lit(0)) == (k == 2 and g.gear.defence(0) > 0.0), "Payback on the third hit (%d)" % (k + 1))
	clear.call()
	p.shove(Vector2(100, 0))
	_check(on.lit(0).is_empty(), "standing, a shove throws the Warden and Unmoved is not lit")
	p.current_step = 0
	p.shove(Vector2(100, 0))
	_check(on.lit(0) == ["unmoved"], "in a swing it is")
	p.current_step = -1
	clear.call()
	for k in 3:
		lv.finisher(p, [e])
		_check(("third_wind" in on.lit(0)) == (k == 2), "Third Wind on the third finisher (%d)" % (k + 1))
	clear.call()
	lv.landed(p, e, true, false, float(e.hp))
	_check(on.lit(0) == ["achilles_heel"], "Achilles Heel on a crit")
	clear.call()
	lv.worth(p, e, true)
	_check(not "execution" in on.lit(0), "no Execution on a whole enemy")
	lv.dodged(p, e)
	_check("close_call" in on.lit(0), "Close Call")
	clear.call()
	lv.perks[0] = (Perks.TREE["warden"] as Array).duplicate()
	_check(lv.unbroken(p) and on.lit(0) == ["unbroken"], "Unbroken")
	clear.call()
	q.global_position = p.global_position + Vector2(40, 0)
	q.hp = q.max_hp * 0.1
	lv.guarded(q, 10.0)
	_check("bodyguard" in on.lit(0) and on.lit(1).is_empty(), "a Bodyguard lights for the Warden, not for the friend")
	clear.call()
	p.hp = p.max_hp * 0.5
	lv.mender.rune_over(1, q, func(_x): return true)
	_check(on.lit(1) == ["mending_runes"] and on.lit(0).is_empty(), "Mending Runes for the Mender")
	clear.call()
	lv.mender.sparks.append({"at": p.global_position, "left": 3.0, "by": 1})
	lv.mender._take(0, lv.mender.sparks[0])
	_check(on.lit(1) == ["bolster"], "Bolster for the Mender whose Spark it was")
	clear.call()
	lv.worth(p, e, false)
	_check("bolster" in on.lit(1), "and again with every blow it makes harder")
	clear.call()
	# Two on one screen: in the free place beside each plate, under the coins.
	for i in 2:
		var at: Vector2 = lv.lights_at(i)
		var row := Rect2(at if i == 0 else at - Vector2(PerkLights.STEP * 3.0, 0.0), Vector2(PerkLights.STEP * 3.0 + PerkLights.SIDE, PerkLights.SIDE))
		_check(not row.intersects(g.loot.purse_rect(i)) and Rect2(0, 0, 640, 360).encloses(row), "player %d's row is clear of the coins" % (i + 1))
	await _leave(g)
	# A real swing: Punish lights only when it is Punish that made the crit; Keep the Chain when a dodge kept one.
	g = await _game(1)
	lv = g.levels
	p = g.players[0]
	lv.perks[0] = (Perks.TREE["striker"] as Array).duplicate()
	e = _foe(g, "scrap_brute", p.global_position + Vector2(60, 0))
	e.set_physics_process(false)
	e.hp = MANY
	e.max_hp = MANY
	var had: float = lv.striker.PUNISH
	p.weapon["crit"] = 0.0
	e.stun_time = 9.0
	Striker.PUNISH = 0.0
	p._hit_enemy(e, 5.0, Vector2.RIGHT, 0.0)
	_check(not "punish" in lv.lights.lit(0), "no crit, no Punish")
	Striker.PUNISH = 1.0
	p._hit_enemy(e, 5.0, Vector2.RIGHT, 0.0)
	_check("punish" in lv.lights.lit(0), "a crit that was Punish's lights it")
	lv.lights.rows[0].fill(null)
	p.weapon["crit"] = 1.0
	p._hit_enemy(e, 5.0, Vector2.RIGHT, 0.0)
	_check(not "punish" in lv.lights.lit(0), "a crit you had anyway does not")
	Striker.PUNISH = had
	await _leave(g)


## A Warden and a Mender at the forge by day: the ring, a taunt, a Rally, Sparks, the shield, a Hearth, a friend got up.
func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var g = await _game(2)
	var lv = g.levels
	var p = g.players[0]
	var q = g.players[1]
	var home: Vector2 = p.spawn_point
	p.global_position = home + Vector2(-60, 190)
	q.global_position = home + Vector2(30, 210)
	g.land.settle()
	lv.perks[0] = (Perks.TREE["warden"] as Array).duplicate()
	lv.perks[1] = (Perks.TREE["mender"] as Array).duplicate()
	await _frames(60)
	var foes: Array = []
	for pair in [["hound", Vector2(70, -10)], ["slinger", Vector2(120, 40)], ["scrap_brute", Vector2(-90, 10)], ["shaman", Vector2(-130, -40)]]:
		foes.append(_foe(g, str(pair[0]), p.global_position + (pair[1] as Vector2)))
	await _frames(30)
	await _snap("1_ring")
	lv.finisher(p, foes)
	await _frames(20)
	await _snap("2_taunt")
	for e in foes:
		e.set_physics_process(false)
		e.challenge_left = 0.0
	await _frames(14)
	await _snap("3_rally")
	for e in foes:
		e.queue_free()
	await _frames(60)
	var e = _foe(g, "scrap_brute", q.global_position + Vector2(70, 0))
	p.hp = p.max_hp
	q.hp = q.max_hp
	for k in 3:
		lv.mender.sparks.append({"at": q.global_position + Vector2(-60 + 45 * k, 50), "left": [9.0, 6.0, 1.6][k], "by": 1})
	await _frames(6)
	await _snap("4_spark")
	e.queue_free()
	lv.mender.sparks.clear()
	lv.mender.shield[0] = p.max_hp * 0.09
	lv.mender.shield_by[0] = 1
	lv.mender.shield_by[1] = 1
	lv.mender.shield[1] = q.max_hp * 0.09
	p.hp = p.max_hp * 0.7
	await _frames(20)
	await _snap("5_shield")
	lv.mender.shield[0] = 0.0
	await _frames(60 * 12)
	await _snap("6_hearth")
	p.global_position = q.global_position + Vector2(-26, 0)
	lv.perks[0] = []
	lv.mender.shield = [0.0, 0.0]
	_knock_out(p)
	await _frames(60)
	await _snap("7_down")
	q.input.interact_held = true
	await _frames(45)
	await _snap("8_helped")
	await _frames(60)
	await _snap("9_up")
	await _leave(g)
