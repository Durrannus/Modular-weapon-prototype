extends SceneTree
## The role trees with LIVE enemies (the game's own tests/role_trees.gd holds them still): the Warden's taunt on a
## goblin pack and on Rattlecrown, and getting a friend up in a fight with goblins, in his room, while he holds you,
## with a screen open, both falling at once and giving up. Prints PASS / FAIL / NOTE lines and writes what it measured.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/perk_cases.gd -- [only=pack,boss,revive,held,screen,both] [out=dir]
##
## A NOTE is something measured that the spec leaves open: it goes on the page, not counted as a fault.

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Warden := preload("res://scripts/highlands/warden.gd")
const Make := preload("res://scripts/foes/make.gd")
const Rattlecrown := preload("res://scripts/foes/rattlecrown.gd")
const PlayerScript := preload("res://scripts/player.gd")

var fails := 0
var checks := 0
var only: Array = []
var out := "/tmp/perk_cases"
var facts := {}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("out="):
			out = a.substr(4)
	_run()


func _want(part: String) -> bool:
	return only.is_empty() or part in only


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _note(what: String) -> void:
	print("NOTE  " + what)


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
	for part in ["pack", "boss", "revive", "held", "screen", "both"]:
		if _want(part):
			print("--- " + part)
			await call("_" + part)
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open(out.path_join("perk_cases.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(facts, " "))
	f.close()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _game(players := 2, foes := false):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = 424242
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	g.levels.level = 15
	for i in players:
		var p = g.players[i]
		p.weapon["crit"] = 0.0
		p.max_hp = 600.0
		p.hp = 600.0
	return g


func _leave(g) -> void:
	paused = false
	g.queue_free()
	await _frames(3)


## A live enemy of this kind with health to spare.
func _foe(g, kind: String, at: Vector2, hp := 4000.0):
	var e = Make.make(kind, false)
	e.position = at
	g.world.add_child(e)
	e.max_hp = hp
	e.hp = hp
	return e


func _hit(p, e, dmg := 5.0, fin := false) -> void:
	p.finishing = fin
	p._hit_enemy(e, dmg, Vector2.RIGHT, 0.0, 0.0, 0.0, {}, false, null)
	p.finishing = false


func _knock_out(p) -> void:
	p.invuln = 0.0
	p.unhurt = false
	p.hp = 1.0
	p.hurt_vel = Vector2.ZERO
	p.take_damage(50.0 / PlayerScript.HURT_SHARE, p.global_position + Vector2(30, 0), null, false)


## Open ground near the cave mouth: the players' own spawn.
func _ground(g) -> Vector2:
	return g.players[0].spawn_point + Vector2(0, 80)


## Player a holds Use beside player b, walking back beside them whenever a blow knocks them off, for at most `most`
## ticks: [ticks it took or -1, how many times it started over].
func _lift(g, a, b, k: int, most: int) -> Array:
	a.global_position = b.global_position + Vector2(-30, 0)
	a.input.interact_held = true
	var restarts := 0
	var was_up := 0.0
	var n := -1
	for t in most:
		if not b.is_down:
			n = t
			break
		var d: Vector2 = b.global_position + Vector2(-30, 0) - a.global_position
		a.input.move = d.normalized() if d.length() > 8.0 else Vector2.ZERO
		if float(g.downed.up[k]) < was_up - 0.01:
			restarts += 1
		was_up = float(g.downed.up[k])
		await physics_frame
	a.input.move = Vector2.ZERO
	a.input.interact_held = false
	return [n, restarts]


# --- The taunt on a live goblin pack ----------------------------------------------------------------------------

func _pack() -> void:
	for kind in ["goblin", "hound", "slinger"]:
		var g = await _game()
		var lv = g.levels
		var wd = lv.warden
		lv.perks[0] = ["challenge", "tempered", "rally", "payback", "unmoved"]
		var a = g.players[0]
		var b = g.players[1]
		var at := _ground(g)
		a.global_position = at
		b.global_position = at + Vector2(140, 0)
		var pack: Array = []
		for k in 3:
			pack.append(_foe(g, kind, at + Vector2(70, -60 + 60 * k)))
		await _frames(30)
		for e in pack:                       # the friend hurts each of them (threat.gd START: a tenth): it is after the friend
			_hit(b, e, 450.0)
		await _frames(120)
		var on_b: int = pack.filter(func(e): return e.target == b).size()
		if kind != "goblin":
			_note("%s: hurt by the friend, %d of 3 go for the friend (slingers throw at whoever is furthest, one hound in three goes for the back line: threat.gd)" % [kind, on_b])
		else:
			_check(on_b == 3, "%s: hurt by the friend, all three go for the friend (%d of 3)" % [kind, on_b])
		a.dodge_charges = 0
		lv.finisher(a, pack)               # (a finisher that hit all three, as player.gd hands it to levels.gd)
		_check(a.dodge_charges == a.dodge_most(), "%s: Tempered: the taunt brings the Warden's dodge back" % kind)
		var held := [0, 0, 0]
		var after_on_a := [0, 0, 0]
		var hp0: float = a.hp
		var over_at := -1
		var rest_at_over := 0.0
		var rallied := 0.0
		var back_on_b := [-1, -1, -1]
		for t in 60 * 26:
			var going: bool = not (wd.taunted[0] as Array).is_empty()
			if not going and over_at < 0:
				over_at = t
				rest_at_over = float(wd.rest[0])
				rallied = float(wd.rallied[0])
			for k in 3:
				if pack[k].target == a:
					if going:
						held[k] += 1
					else:
						after_on_a[k] += 1
				elif over_at >= 0 and pack[k].target == b and back_on_b[k] < 0:
					back_on_b[k] = t - over_at
			if t % 60 == 30:              # the friend goes on hitting all of them, once a second
				for e in pack:
					_hit(b, e, 100.0)
			await physics_frame
		var s: Array = held.map(func(n): return float(n) / 60.0)
		_check(s.all(func(x): return absf(x - Warden.TAUNT_TIME) < 0.3), "%s: each of the three stays on the Warden the taunt's %.0f s (%s)" % [kind, Warden.TAUNT_TIME, str(s.map(func(x): return snappedf(x, 0.01)))])
		_check(over_at >= 0 and absf(rest_at_over - Warden.TAUNT_REST) < 0.1, "%s: then the 20 s wait (%.1f)" % [kind, rest_at_over])
		_check(rallied > 4.9, "%s: Rally when it ends (%.1f s)" % [kind, rallied])
		var back: Array = back_on_b.map(func(n): return float(n) / 60.0)
		_note("%s: after the taunt, with the friend hitting each for 2.5%% of its health once a second, they went back to the friend after %s s; Warden lost %.0f of %.0f in the 26 s" % [kind, str(back.map(func(x): return snappedf(x, 0.01))), hp0 - a.hp, a.max_hp])
		_check(wd.rest[0] > 0.0 or over_at + 20 * 60 < 26 * 60, "%s: (the wait runs)" % kind)
		# Payback: how much it gives back in a fight
		facts["pack_" + kind] = {"held": s, "rest": rest_at_over, "rally": rallied, "back_to_friend": back, "warden_lost": hp0 - a.hp,
			"payback_hp": 4000.0 * 3.0 - pack.reduce(func(acc, e): return acc + float(e.hp), 0.0)}
		await _leave(g)


# --- The taunt on Rattlecrown -----------------------------------------------------------------------------------

func _to_fight(g):
	var crown = g.crown
	crown.horn = true
	crown.gate_open = true
	for name in ["gatehouse", "crane", "furnace"]:
		crown.yard.pulled[name] = true
	crown._show(true)
	g.folk.pip = 3
	g.folk.kept_open = true
	for p in g.players:
		p.global_position = crown.inner_feet() + Vector2(0, -50)
	await _frames(5)
	for p in g.players:
		p.global_position = crown.blow_spot()
		p.unhurt = true
	await _wait(func(): return crown.stage == "elites", 60 * 14)
	for e in crown.court.members.duplicate() + crown.elites.duplicate():
		if is_instance_valid(e) and not e.dead:
			e.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _wait(func(): return crown.stage == "fight" and is_instance_valid(crown.boss) and not crown.boss.immune, 60 * 12)
	return crown.boss


func _boss() -> void:
	var g = await _game(2, false)
	var lv = g.levels
	var wd = lv.warden
	lv.perks[0] = ["challenge", "tempered", "rally", "payback", "unmoved"]
	var a = g.players[0]
	var b = g.players[1]
	var boss = await _to_fight(g)
	_check(is_instance_valid(boss), "Rattlecrown stands in his room for two")
	if not is_instance_valid(boss):
		await _leave(g)
		return
	boss.max_hp = 99999.0
	boss.hp = 99999.0
	a.global_position = boss.global_position + Vector2(-90, 30)
	b.global_position = boss.global_position + Vector2(90, 30)
	await _frames(20)
	for k in 4:
		_hit(b, boss, 600.0)
	await _frames(60)
	lv.finisher(a, [boss])
	_check(boss.challenged_by == a and absf(boss.challenge_left - Warden.TAUNT_BOSS) < 0.05, "a finisher taunts him for %.0f s" % Warden.TAUNT_BOSS)
	var on_a := 0
	var going_t := 0
	var big_on_a := 0
	var modes := {}
	var rest_at := -1.0
	for t in 60 * 8:
		if not (wd.taunted[0] as Array).is_empty():
			going_t += 1
			if boss.target == a:
				on_a += 1
			modes[str(boss.mode)] = true
		elif rest_at < 0.0:
			rest_at = float(wd.rest[0])
		if t % 60 == 0:
			_hit(b, boss, 600.0)
		await physics_frame
	_check(absf(float(going_t) / 60.0 - Warden.TAUNT_BOSS) < 0.3, "the taunt lasts %.2f s on him" % (float(going_t) / 60.0))
	_note("Rattlecrown: aimed at the Warden for %.2f of the taunt's %.2f s (his moves then: %s); a move he had begun before is not turned" % [float(on_a) / 60.0, float(going_t) / 60.0, ", ".join(modes.keys())])
	_check(absf(rest_at - Warden.TAUNT_REST) < 0.1, "then the 20 s wait (%.1f)" % rest_at)
	facts["boss_taunt"] = {"held": float(going_t) / 60.0, "aimed_at_warden": float(on_a) / 60.0, "modes": modes.keys(), "rest": rest_at}
	# Getting a friend up in his room, while he fights on.
	b.unhurt = false
	a.unhurt = false
	a.max_hp = 2000.0
	a.hp = 2000.0
	b.global_position = boss.global_position + Vector2(0, 110)
	await _frames(2)
	_knock_out(b)
	_check(b.is_down and g.downed.left[1] > 19.0, "in his room a friend who falls lies there for the 20 s")
	var hp0: float = a.hp
	var got: Array = await _lift(g, a, b, 1, 60 * 21)
	var n: int = got[0]
	_check(n >= 0 and b.global_position.distance_to(b.spawn_point) > 100.0, "the Warden gets them up beside him in %.2f s (%s, started over %d times)" % [float(n) / 60.0, "up where they fell" if not b.is_down and b.global_position.distance_to(b.spawn_point) > 100.0 else ("still down" if b.is_down else "woke at the forge"), got[1]])
	_note("getting a friend up under Rattlecrown: %.2f s, started over %d times, the helper lost %.0f of %.0f health meanwhile (helper down: %s)" % [float(n) / 60.0, got[1], hp0 - a.hp, a.max_hp, str(a.is_down)])
	facts["revive_rattlecrown"] = {"seconds": float(n) / 60.0, "helper_lost": hp0 - a.hp, "restarts": got[1], "friend_up": not b.is_down}
	await _leave(g)


# --- Getting a friend up in a fight with goblins ---------------------------------------------------------------

func _revive() -> void:
	for perks in [[], ["kindle", "helping_hand"]]:
		var g = await _game()
		var lv = g.levels
		lv.perks[0] = perks
		var a = g.players[0]
		var b = g.players[1]
		var at := _ground(g)
		a.global_position = at
		b.global_position = at + Vector2(60, 0)
		var pack: Array = []
		for k in 3:
			pack.append(_foe(g, "goblin", at + Vector2(120, -60 + 60 * k), 300.0))
		await _frames(30)
		for e in pack:
			_hit(b, e, 1.0)
		await _frames(60)
		_knock_out(b)
		_check(b.is_down and g.downed.left[1] > 19.0, "%s: a friend knocked down mid fight lies there" % ("Helping Hand" if perks else "no perks"))
		await _frames(30)
		var on_down: int = pack.filter(func(e): return e.target == b).size()
		_check(on_down == 0, "nothing goes on after whoever lies there (%d of 3 still are)" % on_down)
		var hp0: float = a.hp
		var got: Array = await _lift(g, a, b, 1, 60 * 22)
		var n: int = got[0]
		var restarts: int = got[1]
		var want: float = 3.0 * (0.5 if perks else 1.0)
		_check(n >= 0 and not b.is_down, "%s: held Use under goblin blows gets them up (%.2f s, the rule says %.1f)" % ["Helping Hand" if perks else "no perks", float(n) / 60.0, want])
		_note("getting a friend up with 3 goblins on the helper: %.2f s against the rule's %.1f, started over %d times (a blow that knocks the helper out of reach starts it over), helper lost %.0f" % [float(n) / 60.0, want, restarts, hp0 - a.hp])
		_check(absf(b.hp - b.max_hp * 0.3) < 1.0, "on 30%% of their health (%.0f of %.0f)" % [b.hp, b.max_hp])
		facts["revive_goblins_" + ("hand" if perks else "plain")] = {"seconds": float(n) / 60.0, "helper_lost": hp0 - a.hp, "restarts": restarts}
		# Giving up in the middle of it.
		_knock_out(b)
		b.input.interact_held = false
		await _frames(2)
		b.input.interact_held = true
		n = await _wait(func(): return not b.is_down, 200)
		b.input.interact_held = false
		_check(n >= 0 and b.global_position.distance_to(b.spawn_point) < 2.0 and b.hp == b.max_hp, "giving up mid fight: at the forge, whole, in %.2f s" % (float(n) / 60.0))
		await _leave(g)


# --- Falling while Rattlecrown holds you --------------------------------------------------------------------------

func _held() -> void:
	var g = await _game(2, false)
	var a = g.players[0]
	var b = g.players[1]
	var boss = await _to_fight(g)
	if not is_instance_valid(boss):
		_check(false, "Rattlecrown stands in his room")
		await _leave(g)
		return
	boss.max_hp = 99999.0
	boss.hp = 99999.0
	a.unhurt = true
	b.unhurt = false
	a.global_position = boss.global_position + Vector2(-260, 120)
	var caught := false
	for tries in 4:
		await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(b.carried) == "", 900)
		var in_x: float = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
		b.global_position = boss.global_position + Vector2(60.0 * in_x, 0)
		boss.target = b
		boss.plain_left = 0
		boss._again = false
		boss._retry = false
		boss.next = "grab"
		boss.walk_t = 0.0
		boss._set_mode("idle")
		await _wait(func(): return boss.held_player == b or boss.mode == "rest", 400)
		if boss.held_player == b:
			caught = true
			break
	_check(caught, "he grabs the friend")
	if not caught:
		await _leave(g)
		return
	await _frames(10)
	_knock_out(b)
	_check(b.is_down, "knocked down while he holds them (carried: %s)" % str(b.carried))
	var n: int = await _wait(func(): return boss.held_player == null and str(b.carried) == "", 240)
	_check(n >= 0, "he lets go, and they are no longer carried (%.2f s; his hand holds %s, their state \"%s\", at %s, his fist at %s)" % [float(n) / 60.0, "nobody" if boss.held_player == null else "them", str(b.carried), str(b.global_position.round()), str(boss.global_position.round())])
	_check(boss._on_floor(b.global_position, Vector2(10, 8)), "they lie on open floor in his room (%s)" % str(b.global_position))
	var got: Array = await _lift(g, a, b, 1, 60 * 12)
	_check(int(got[0]) >= 0, "and a friend can get them up (%.2f s, started over %d times; the helper down: %s, the fallen still down: %s, lift %.2f)" % [float(got[0]) / 60.0, got[1], str(a.is_down), str(b.is_down), float(g.downed.up[1])])
	facts["held"] = {"let_go_s": float(n) / 60.0, "up": not b.is_down}
	await _leave(g)


# --- A screen open ------------------------------------------------------------------------------------------------

func _screen() -> void:
	var g = await _game()
	var a = g.players[0]
	var b = g.players[1]
	var at := _ground(g)
	a.global_position = at
	b.global_position = at + Vector2(60, 0)
	await _frames(5)
	# The one who falls has the inventory open.
	var opened: bool = g.packs.open(1)
	_check(opened and paused, "the friend opens their inventory: on one computer the game stands still behind it, so nobody falls behind a screen (online: highlands.gd _look_up shuts it, the online test's part)")
	g.packs.close(1)
	_knock_out(b)
	await _frames(3)
	# The helper has a screen open: they get nobody up through it.
	a.global_position = b.global_position + Vector2(-34, 0)
	opened = g.packs.open(0)
	await _frames(2)
	a.input.interact_held = true
	await _frames(60)
	var while_open: float = float(g.downed.up[1])
	a.input.interact_held = false
	_check(while_open == 0.0, "holding Use with the inventory open beside a friend who lies there does nothing (%.0f%% after 1 s)" % (while_open * 100.0))
	if g.packs.is_open(0):
		g.packs.close(0)
	await _frames(2)
	a.input.interact_held = true
	var n: int = await _wait(func(): return not b.is_down, 400)
	a.input.interact_held = false
	_check(n >= 0, "with it shut, they get them up (%.2f s)" % (float(n) / 60.0))
	facts["screen"] = {"up_share_with_screen_open": while_open}
	await _leave(g)


# --- Both fall at once ---------------------------------------------------------------------------------------------

func _both() -> void:
	var g = await _game()
	var a = g.players[0]
	var b = g.players[1]
	var at := _ground(g)
	a.global_position = at + Vector2(0, 200)
	b.global_position = at + Vector2(200, 200)
	await _frames(5)
	_knock_out(a)
	_knock_out(b)
	await _frames(5)
	_check(not a.is_down and not b.is_down, "both knocked down in one tick: both wake (a down %s, b down %s)" % [str(a.is_down), str(b.is_down)])
	_check(a.global_position.distance_to(a.spawn_point) < 2.0 and b.global_position.distance_to(b.spawn_point) < 2.0, "both at the forge")
	# Within a frame of each other, from live goblins.
	a.global_position = at + Vector2(0, 200)
	b.global_position = at + Vector2(40, 200)
	a.hp = 1.0
	b.hp = 1.0
	var pack: Array = []
	for k in 4:
		pack.append(_foe(g, "goblin", at + Vector2(20, 140 + 30 * k), 300.0))
	var n: int = await _wait(func(): return a.is_down or b.is_down or (a.global_position.distance_to(a.spawn_point) < 2.0 and b.global_position.distance_to(b.spawn_point) < 2.0), 60 * 20)
	await _frames(60 * 21)
	_check(not a.is_down and not b.is_down, "falling to goblins one after the other: nobody is left lying for good (a %s, b %s)" % [str(a.is_down), str(b.is_down)])
	await _leave(g)
