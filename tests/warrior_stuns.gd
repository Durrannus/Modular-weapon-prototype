extends SceneTree
## THE GOBLIN WARRIOR CAN BE STUNNED (1 January 2027, Darren: "Yes"; scripts/foes/goblin.gd): by everything that says it stuns, for as long
## as a slinger is; an ordinary blow still neither holds nor pushes him; a stun stops a chop he is winding up, and is seen from every side;
## and what nothing could stun nothing stuns now. In the real arena with a scripted player. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/warrior_stuns.gd

const Make := preload("res://scripts/foes/make.gd")
const Player := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const Goblin := preload("res://scripts/foes/goblin.gd")
const Rival := preload("res://scripts/foes/memory_goblin.gd")
const Quarry := preload("res://scripts/highlands/quarry.gd")
const HAMMER := ["iron_maul", "bound_haft", "plain_weight"]
const BOW := ["iron_shortbow", "wrapped_bow_grip", "plain_string", "iron_arrows"]
const SWORD := ["iron_falchion", "wrapped_grip", "plain_pommel"]
const HOME := Vector2(900, 560)          # the middle of the room, far from every wall
const BLOW := Color.WHITE

var m
var p
var fails := 0
var checks := 0
var made: Array = []


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _foe(kind: String, offset: Vector2, rooted := true):
	var e = Make.make(kind) if kind != "rival" else Rival.new()
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 500000.0
	e.hp = e.max_hp
	if rooted:
		e.speed = 0.0
		e.set("wait", 999.0)
		e.set("reload", 999.0)
	made.append(e)
	return e


func _clear() -> void:
	for e in made:
		if is_instance_valid(e):
			e.queue_free()
	made.clear()
	await _frames(3)


## This weapon in the hand, with this line of fittings, everything ready and nobody about.
func _hand(parts: Array, line: Array) -> void:
	await _clear()
	while line.size() < 4:
		line.append("")
	var data: Array = parts.slice(0, 3) + [line] + parts.slice(3)
	_check(SwingBuild.valid_data(data), "(%s with %s is a weapon)" % [parts[0], line]) if not SwingBuild.valid_data(data) else null
	m.build.set_data(data)
	m.build.changed.emit()
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.stick_aim = Vector2.RIGHT
	p.aim_dir = Vector2.RIGHT
	await _frames(60)
	p._reset_combo()
	p.global_position = HOME
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.hp = p.max_hp
	p.unhurt = true
	await _frames(2)
	p.weapon["crit"] = 0.0


func _press() -> void:
	p.input.ability_pressed = [true, false, false]
	p.input.ability_held = [true, false, false]
	await _frames(1)
	p.input.ability_pressed = [false, false, false]
	p.input.ability_held = [false, false, false]


## The longest each of them was held in so many ticks: [by a stun, by a blow].
func _held(them: Array, ticks: int) -> Array:
	var out := them.map(func(_e): return [0.0, 0.0])
	for i in ticks:
		await physics_frame
		for k in them.size():
			out[k][0] = maxf(out[k][0], them[k].stun_time)
			out[k][1] = maxf(out[k][1], them[k].hit_stun)
	return out


## What `does` it, to a Goblin Warrior and then to a slinger in the same place: he is stunned, as long as the slinger.
func _both(what: String, parts: Array, line: Array, at: Vector2, does: Callable, least: float) -> void:
	var long: Array = []
	for kind in ["goblin", "slinger"]:
		await _hand(parts, line.duplicate())
		var e = _foe(kind, at)
		m.enemies_paused = true              # (he stands where he is put)
		await _frames(2)
		await does.call()
		long.append((await _held([e], 90))[0][0])
		m.enemies_paused = false
	_check(long[0] >= least - 0.05 and absf(long[0] - long[1]) < 0.03, "%s stuns him, as long as a slinger (%.2f s, %.2f)" % [what, long[0], long[1]])


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	m.min_hp = 100.0
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.auto_respawn = true
	p.global_position = HOME
	await _frames(5)
	await _hammers()
	await _hook()
	await _others()
	await _ordinary()
	await _chop_stopped()
	await _seen()
	await _never()
	await _the_rival()
	print("%s  the Goblin Warrior's stuns: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Everything that stuns ----------------------------------------------------------------------------------------------------

func _hammers() -> void:
	await _both("a full Force", HAMMER, [], Vector2(44, 0), _full_force, Meters.FORCE_STUN)
	await _hand(HAMMER, ["stagger"])
	for kind in ["goblin", "slinger"]:
		var e = _foe(kind, Vector2(44, 0))
		await _frames(2)
		p._add_stagger(e, EnemyScript.STAGGER_FULL + 1.0)
		_check(absf(e.stun_time - SwingBuild.STAGGER_STUN) < 0.05 and e.staggered > 1.0 and e.stunned(), "Stagger's break stuns the %s (%.2f s)" % [kind, e.stun_time])
		await _clear()
	await _both("Quake", HAMMER, ["quake"], Vector2(90, 0), _press, SwingBuild.QUAKE_STUN)
	await _both("the shield of Bulwark, bursting,", HAMMER, ["bulwark"], Vector2(50, 20), func(): p.bulwark_stun = SwingBuild.BULWARK_STUN; p._bulwark_burst(BLOW), SwingBuild.BULWARK_STUN)


func _full_force() -> void:
	p.meters.fill = 1.0
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false


func _hook() -> void:
	for line in [["hook"], ["saved_up", "hook"]]:
		await _hand(HAMMER, line.duplicate())
		var e = _foe("goblin", Vector2(170, 0))
		await _frames(2)
		var was: Vector2 = e.global_position
		var from: float = p.global_position.x
		await _press()
		var t := 0
		while t < 60 and (t < 5 or p.lunge_timer > 0.0):
			await physics_frame
			t += 1
		var least: float = (SwingBuild.HOOK_SAVED_STUN if line.size() > 1 else 0.0) + 0.2
		_check(e.global_position.distance_to(was) < 1.0 and p.global_position.x > from + 20.0 and e.stun_time > least, "%s: he is too heavy, you go to him, and he is stunned as you arrive (%.2f s yet)" % [" + ".join(line), e.stun_time])


func _others() -> void:
	await _both("Leap", SWORD, ["leap"], Vector2(70, 0), _press, Player.LEAP_STUN)
	await _both("Arrow Rain saved up", BOW, ["saved_up", "arrow_rain"], Vector2(250, 0), _press, SwingBuild.RAIN_PIN)
	await _both("electrified lightning", SWORD, [], Vector2(50, 0), func(): p._chain(made[0], 5.0, 2, true), 0.35)
	# The falchion's third blow, and a keg: they hold others without a stun's stars, and hold him as long.
	await _hand(SWORD, [])
	var w = _foe("goblin", Vector2(40, 12))
	var s = _foe("slinger", Vector2(40, -12))
	s.global_position = w.global_position + Vector2(0, -24)
	w.mode = "windup"
	w.mode_t = 99.0
	p.input.attack_held = true
	var t: Array = [[0.0, 0.0], [0.0, 0.0]]
	for i in 240:
		await physics_frame
		s.global_position = w.global_position + Vector2(0, -24)      # (each blow pushes him off)
		if p.current_step < 2:
			if t[1][1] > 0.0 and not p.input.attack_held:
				break
			_check(false, "a chop holds him") if w.hit_stun > 0.0 else null
			continue
		p.input.attack_held = false
		t[0][1] = maxf(t[0][1], w.hit_stun)
		t[1][1] = maxf(t[1][1], s.hit_stun)
	_check(t[0][1] >= 0.75 and absf(t[0][1] - t[1][1]) < 0.03, "the falchion's cleave staggers him, as long as a slinger (%.2f s, %.2f)" % [t[0][1], t[1][1]])
	await _clear()
	w = _foe("goblin", Vector2(60, 0))
	w.take_hit(Quarry.BLAST_FOE, Vector2.RIGHT, Quarry.BLAST_PUSH, false, BLOW, Quarry.BLAST_STUN, 0.0)
	_check(absf(w.hit_stun - Quarry.BLAST_STUN) < 0.01 and w.knock == Vector2.ZERO, "so does a powder keg (%.1f s), if he lives" % w.hit_stun)


## Every other blow there is: no hold, no push.
func _ordinary() -> void:
	await _clear()
	var w = _foe("goblin", Vector2(60, 0))
	await _frames(2)
	var held: Array = []
	var n := 0
	for id in Player.MOVES:
		if id == "cleave":
			continue
		n += 1
		p._hit_enemy(w, 1.0, Vector2.RIGHT, 300.0, float(Player.MOVES[id].get("stun", 0.12)), 0.0)
		if w.hit_stun > 0.0 or w.stun_time > 0.0 or w.knock.length() > 0.0 or w.reeling():
			held.append(id)
	_check(held.is_empty() and n > 20, "none of the %d ordinary blows holds or pushes him %s" % [n, held])


# --- What a stun does to him --------------------------------------------------------------------------------------------------

func _chop_stopped() -> void:
	await _clear()
	p.unhurt = false
	p.invuln = 0.0
	var w = _foe("goblin", Vector2(46, 0), false)
	w.wait = 0.0
	for i in 120:
		await physics_frame
		if w.mode == "windup" and w.mode_t < 0.1:
			break
	_check(w.mode == "windup", "(he winds up)")
	p.hp = p.max_hp
	w.apply_stun(1.0)
	_check(w.mode == "close", "a stun stops a chop he is winding up")
	var was: Vector2 = w.global_position
	await _frames(56)
	_check(p.hp == p.max_hp and w.global_position.distance_to(was) < 1.0 and w.stunned(), "  and nothing comes of it: a second on he has not hit, and not moved")
	var back := -1
	for i in 240:
		await physics_frame
		if w.mode == "chop":
			back = i
			break
	_check(back > 30 and back < 150, "  then he starts afresh (%d ticks after)" % back)
	p.unhurt = true


func _seen() -> void:
	await _clear()
	for way: Array in [[Vector2.RIGHT, "hit"], [Vector2.LEFT, "hit"], [Vector2.DOWN, "hit_front"], [Vector2.UP, "hit_back"]]:
		for by in ["a stun", "a stagger"]:
			var w = _foe("goblin", way[0] * -60.0)
			await _frames(3)
			w.facing = way[0]
			if by == "a stun":
				w.apply_stun(1.5)
			else:
				w.take_hit(1.0, Vector2.ZERO, 0.0, false, BLOW, 1.5, 0.0)
			var shown := {}
			for i in 60:
				await process_frame
				var sp: Dictionary = w._sprite()
				shown["%s %d" % [w._shown(sp["anim"], w._art_info())[0], sp["frame"]]] = true
			var right := shown.keys().all(func(k): return str(k).get_slice(" ", 0) == way[1])
			_check(right and shown.size() == 2 and (w._starry() or by != "a stun"), "facing %s, held by %s: he sways (%s)%s" % [way[0], by, ", ".join(shown.keys()), ", stars over him" if by == "a stun" else ""])
			await _clear()


## What could not be stunned before cannot be now.
func _never() -> void:
	var rattle = load("res://scripts/foes/rattlecrown.gd").new()
	var guard = load("res://scripts/cave/guardian.gd").new()
	var part = load("res://scripts/foes/wyrm_part.gd").new()
	for e in [rattle, guard, part]:
		e.apply_stun(3.0)
		_check(e.stun_time == 0.0 and not e.stunned(), "nothing stuns %s" % e.get_script().resource_path.get_file().get_basename())
		e.free()
	var post = EnemyScript.new()
	post.kind = "dummy"
	post.position = HOME + Vector2(80, 0)
	m.world.add_child(post)
	made.append(post)
	await _frames(2)
	post.apply_stun(3.0)
	_check(post.stun_time == 0.0 and not post.can_be_stunned(), "nor the practice post")
	var ward = _foe("goblin", Vector2(60, 0))
	ward.warded = 2.0
	ward.apply_stun(1.0)
	ward.take_hit(1.0, Vector2.RIGHT, 0.0, false, BLOW, 2.0, 0.0)
	_check(not ward.reeling(), "nor a Goblin Warrior under a shaman's ward")


## The goblin who has your Memory is one of his kind: a stun ends the rune he is doing.
func _the_rival() -> void:
	for rune in ["whirlwind", "lance", "leap"]:
		await _clear()
		p.unhurt = false
		var w = _foe("rival", Vector2(150 if rune == "leap" else 100, 0), false)
		w.holds(rune, 0, true)
		w.hp = w.max_hp
		w._rune_in = 0.0
		for i in 400:
			await physics_frame
			p.hp = p.max_hp
			if w.mode == "rune":
				break
		_check(w.mode == "rune", "(he does his %s)" % rune)
		await _frames(3)
		w.apply_stun(1.0)
		p.hp = p.max_hp
		p.invuln = 0.0
		_check(w.mode == "close", "a stun ends the rival's %s" % rune)
		await _frames(50)
		_check(p.hp == p.max_hp and w.stunned(), "  and nothing more of it hurts you")
	p.unhurt = true
