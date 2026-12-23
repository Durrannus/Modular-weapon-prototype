extends SceneTree
## Checks for what the Highlands' four unique weapon parts do (weapon/unique_fx.gd, weapon/golem.gd), in the arena with a
## scripted player: the Faultline Blade's falling rocks, the Cairn Head sending back what Bulwark blocks, the Cliffstone
## Limbs' boulders, the Geode Crystal's golem, and their seats. (Where they lie: tests/highlands_uniques.gd.)
##   godot --headless --path . --fixed-fps 60 -s tests/uniques.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const Golem := preload("res://scripts/weapon/golem.gd")
const ArrowScript := preload("res://scripts/arrow.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const HOME := Vector2(900, 560)      # the middle of the arena's room, far from every wall

const SWORD := ["faultline_blade", "bronze_grip", "bronze_knob"]
const HAMMER := ["cairn_head", "bronze_haft", "bronze_weight"]
const BOW := ["cliffstone_limbs", "bronze_bow_grip", "gut_string"]
const STAFF := ["bronze_apprentice", "bronze_shaft", "bronze_cap"]

var m
var p
var fails := 0
var made: Array = []


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _near(a: float, b: float, slack := 0.01) -> bool:
	return absf(a - b) <= slack


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		for e in get_nodes_in_group("enemies"):
			if not (e in made):
				e.remove_from_group("enemies")      # (the arena's own are out of this)
				e.queue_free()


## One of the land's own enemies in a group of its own, awake or not, standing still.
func _in_group(kind: String, offset: Vector2, alert := true):
	var e = Make.make(kind)
	var pack := Pack.new()
	pack.home = p.global_position
	pack.alert = alert
	pack.members = [e]
	e.pack = pack
	e.position = p.global_position + offset
	made.append(e)
	m.world.add_child(e)
	e.set_physics_process(false)
	return e


## A slime that stands where it's put (from the player) and can't be killed or shoved. `stuns`: it can be stunned.
func _slime(offset: Vector2, stuns := false):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 500000.0
	e.hp = 500000.0
	e.speed = 0.0
	e.contact_damage = 0.0
	e.knock_resist = 0.001 if stuns else 0.0
	made.append(e)
	return e


func _lost(e) -> float:
	return e.max_hp - e.hp


func _clear() -> void:
	for e in made:
		if is_instance_valid(e):
			e.queue_free()
	made.clear()
	for c in p.get_parent().get_children():
		if c.get_script() == ArrowScript:
			c.queue_free()
	await _frames(2)


## Puts this weapon in the hand: `base` (its three parts), these fittings bottom to top, and `tail` (arrows, a crystal).
func _arm(base: Array, line: Array, tail := "") -> void:
	await _clear()
	var l := line.duplicate()
	while l.size() < 4:
		l.append("")
	var data: Array = base.duplicate()
	data.append(l)
	if tail != "":
		data.append(tail)
	m.build.set_data(data)
	m.build.changed.emit()
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.ability_held = [false, false, false]
	p.input.ability_pressed = [false, false, false]
	p.input.stick_aim = Vector2.RIGHT
	p._reset_combo()
	await _frames(30)
	p._reset_combo()
	p.global_position = HOME
	p.reset_physics_interpolation()
	p.aim_dir = Vector2.RIGHT
	p.dodge_charges = 1
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.hp = p.max_hp
	p.invuln = 0.0
	p.mana = SwingBuild.MANA
	p.rains.clear()
	p.rumbles.clear()
	p.quakes.clear()
	p.orbs.clear()
	p.split_later.clear()
	p.weak_marks.clear()
	await _frames(2)
	p.weapon["crit"] = 0.0
	p.aim_dir = Vector2.RIGHT


func _rocks() -> Array:
	return p.get_parent().get_children().filter(func(n): return n is UniqueFx.Rock)


## One whole swing of the combo.
func _swing() -> void:
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(70)


func _run() -> void:
	await _frames(5)
	p = m.players[0]
	p.unhurt = true
	p.input.kind = "script"
	await _blade()
	await _cairn()
	await _boulders()
	await _golem()
	_seats()
	print("%s  What the four uniques do: %d failed" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# --- The Faultline Blade --------------------------------------------------------------------------------------------

func _blade() -> void:
	await _arm(SWORD, ["shards"])
	_check(str(p.weapon["unique"]) == "faultline_blade", "the Faultline Blade is in the hand")
	await _swing()
	_check(_rocks().is_empty(), "a swing at nothing brings nothing down")
	p._reset_combo()
	var e = _slime(Vector2(40, 0))
	var one: float = p.weapon["damage"]
	await _frames(20)
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var most := 0
	var spread := true
	for i in 45:
		await _frames(1)
		var now := _rocks()
		most = maxi(most, now.size())
		spread = spread and now.all(func(r): return (r.global_position as Vector2).distance_to(e.global_position) <= UniqueFx.ROCK_SPREAD + 40.0)
	_check(most in [2, 3], "a swing that lands brings down two or three (%d)" % most)
	_check(spread, "around the enemy it hit")
	# What they do: worked out over many, each no more than a tenth of a swing, and no rune goes off.
	await _clear()
	while not _rocks().is_empty():          # (the swing's own rocks still lying there would be counted with these)
		await _frames(1)
	e = _slime(Vector2(40, 0))
	var before: int = p.rune_queue.size()
	var n := 0
	for i in 12:
		p.unique_fx.landed([e], one)
		n += 1
	n = _rocks().size()
	await _frames(60)
	var got := _lost(e)
	_check(n >= 24 and n <= 36 and got > 0.0 and got <= one * UniqueFx.ROCK_SHARE * float(n) + 0.01 and _near(fmod(got / (one * UniqueFx.ROCK_SHARE) + 0.001, 1.0), 0.0, 0.01),
		"each that comes down on an enemy does a tenth of the swing (%d rocks, %.1f of a swing's %.1f)" % [n, got, one])
	_check(p.rune_queue.size() == before, "and sets off no rune")
	await _frames(40)
	_check(_rocks().is_empty(), "they are gone soon after")


# --- The Cairn Head -------------------------------------------------------------------------------------------------

func _cairn() -> void:
	await _arm(["bronze_maul", "bronze_haft", "bronze_weight"], ["bulwark"])
	var plain: float = p.weapon["damage"]
	await _arm(HAMMER, ["bulwark"])
	_check(_near(p.weapon["damage"], plain * SwingBuild.UNIQUE_POWER * SwingBuild.CAIRN_SOFT, 0.02), "the Cairn Head's hits are a tenth softer than a unique's")
	var foes := [_slime(Vector2(60, 0)), _slime(Vector2(-60, 0))]
	foes[1].elite = true
	var hurt: Array = []
	for up in [false, true]:
		for e in foes:
			p.bulwark_blocked = -9.0
			if up:
				p._bulwark(4.0, 1.0, Color.WHITE)
			var was := _lost(e)
			p.invuln = 0.0
			p.take_damage(20.0, e.global_position, e)
			hurt.append(_lost(e) - was)
			await _frames(3)
	var worth: float = 20.0 * p.HURT_SHARE
	_check(hurt[0] == 0.0 and hurt[1] == 0.0, "with no Bulwark up nothing goes back")
	_check(_near(hurt[2], worth * UniqueFx.REFLECT) and _near(hurt[3], worth * UniqueFx.REFLECT_TOUGH), "what Bulwark blocks goes back: half, and an eighth to an elite (%s of %.1f)" % [str(hurt), worth])
	p.bulwark_blocked = -9.0
	p._bulwark(4.0, 1.0, Color.WHITE)
	p.take_damage(20.0, p.global_position + Vector2(40, 0), null)
	_check(p.bulwark_left > 0.0, "a hit nobody dealt is only blocked")
	await _arm(["bronze_maul", "bronze_haft", "bronze_weight"], ["bulwark"])
	var e = _slime(Vector2(60, 0))
	p._bulwark(4.0, 1.0, Color.WHITE)
	p.take_damage(20.0, e.global_position, e)
	_check(_lost(e) == 0.0, "any other hammer's Bulwark sends nothing back")
	p._end_bulwark(true)


# --- The Cliffstone Limbs -------------------------------------------------------------------------------------------

func _volley(thread := "") -> Array:
	p._volley(2.0 if thread == "wider" else 1.0, 1.0, Color.WHITE, thread == "split")
	return p.get_parent().get_children().filter(func(n): return n.get_script() == ArrowScript)


func _boulders() -> void:
	await _arm(["bronze_shortbow", "bronze_bow_grip", "gut_string"], ["volley"], "bronze_arrows")
	var plain := _volley()
	_check(plain.all(func(a): return a.boulder == 0.0), "any other bow's Volley is arrows")
	await _arm(BOW, ["volley"], "bronze_arrows")
	var e = _slime(Vector2(120, 0))
	var by = _slime(Vector2(150, 34))
	var far = _slime(Vector2(120, 260))
	var shot := _volley()
	var reach: float = shot[0].left
	_check(shot.size() == SwingBuild.volley_arrows(1.0) and shot.all(func(a): return a.boulder == 1.0 and _near(a.left, float(p.weapon["range"]) * UniqueFx.BOULDER_RANGE, 0.5)), "the Cliffstone Limbs' Volley is as many boulders, that fly less far (%.0f)" % reach)
	_check(shot[0].speed < plain[0].speed if is_instance_valid(plain[0]) else true, "and slower")
	await _frames(60)
	_check(_lost(e) > 0.0 and _lost(by) > 0.0 and _lost(far) == 0.0, "they hurt what they hit and what stands round it, and nobody else (%.1f, %.1f)" % [_lost(e), _lost(by)])
	_check(p.get_parent().get_children().filter(func(n): return n.get_script() == ArrowScript).is_empty(), "a boulder never sticks in the ground: it breaks")
	await _arm(BOW, ["wider", "volley"], "bronze_arrows")
	_check(_volley("wider").size() > shot.size(), "Wider sends more of them")
	await _arm(BOW, ["volley"], "bronze_arrows")
	var end = _slime(Vector2(reach + 20.0, 0))
	var spent := _volley()
	_check(spent.size() == SwingBuild.volley_arrows(1.0), "at the end of its way")
	await _frames(90)
	_check(_lost(end) > 0.0, "a boulder bursts where it comes down")
	await _clear()


# --- The Geode Crystal ----------------------------------------------------------------------------------------------

func _golem() -> void:
	await _arm(STAFF, ["lance"], "geode_crystal")
	await _frames(30)
	_check(p.unique_fx.golem == null, "with mana there is no golem")
	p.mana = p.mana_cap() * 0.2
	await _frames(2)
	var g = p.unique_fx.golem
	_check(g != null and g.mode == "form" and g.global_position.distance_to(p.global_position) < 60.0, "under 30% it forms beside you")
	_check(not g.is_in_group("enemies") and not g.is_in_group("player") and g.collision_layer == 0, "no enemy looks at it, and it is in nobody's way")
	await _frames(60)
	_check(g.mode == "stand" and g.global_position.distance_to(p.global_position) < 80.0, "with nobody to fight it stands by you")
	var near = _slime(Vector2(110, 0))
	var hit = _slime(Vector2(-110, 60))
	p._hit_enemy(hit, 0.0, Vector2.LEFT, 0.0)
	await _frames(90)
	_check(_lost(hit) > 0.0 and _lost(near) == 0.0, "it goes for what you hit, not for the nearest")
	var blow: float = p.unique_fx.golem_blow()
	var step: Dictionary = p.MOVES[str(p.weapon["steps"][0]["move"])]
	_check(_near(blow, float(p.weapon["damage"]) * float(step["power"])) and _near(fmod(_lost(hit) / blow + 0.001, 1.0), 0.0, 0.01), "a blow is worth the staff's first cast (%.1f)" % blow)
	hit.dead = true
	await _frames(100)
	_check(_lost(near) > 0.0, "with that one dead it takes the nearest")
	hit.dead = false
	p.mana = 0.0
	var left: float = g.life
	await _frames(int(left * 60.0) + 10)
	_check(is_instance_valid(g) and g.mode == "crumble", "after ten seconds it falls to pieces")
	await _frames(130)
	p.mana = 0.0
	await _frames(5)
	_check(p.unique_fx.golem == null, "and the next has to wait")
	for i in int(UniqueFx.GOLEM_AGAIN * 60.0):
		p.mana = 0.0
		await _frames(1)
		if p.unique_fx.golem != null:
			break
	_check(p.unique_fx.golem != null, "five seconds")
	if p.unique_fx.golem != null:
		# A pine's trunk in his way, right between you: he steps round it.
		g = p.unique_fx.golem
		for e in [near, hit]:
			e.dead = true                # (nobody for it to go after)
		await _frames(60)
		var post := StaticBody2D.new()
		post.collision_layer = 4
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(12, 8)
		post.add_child(shape)
		p.get_parent().add_child(post)
		post.global_position = p.global_position + Vector2(100, 0)
		g.global_position = p.global_position + Vector2(200, 0)
		await _frames(150)
		_check(is_instance_valid(g) and g.global_position.distance_to(p.global_position) < 80.0, "a trunk between you does not hold it up")
		post.queue_free()
		# The land's enemies live in groups. Awake, he goes for them by himself, with nothing hit by the player; a grouse
		# running off he leaves alone, though it is nearer. (Until version 156 he asked everyone but the moor's creatures
		# for something they do not have, and went for nobody.)
		p.unique_fx.target_t = 0.0
		var grouse = _in_group("capercaillie", Vector2(60, 40))
		await _frames(5)
		_check(is_instance_valid(g) and g.foe == null, "a grouse running off he leaves alone")
		for kind in ["goblin", "hound"]:
			var asleep = _in_group(kind, Vector2(120, 0), false)
			await _frames(5)
			_check(is_instance_valid(g) and g.foe == null, "a %s that has not noticed you he leaves alone too" % kind)
			asleep.pack.alert = true
			await _frames(5)
			_check(is_instance_valid(g) and g.foe == asleep, "an awake %s he goes for by himself, with nothing hit by you" % kind)
			made.erase(asleep)
			asleep.queue_free()
			await _frames(2)
		made.erase(grouse)
		grouse.queue_free()
		for e in [near, hit]:
			e.dead = false
	await _arm(STAFF, ["lance"], "bronze_crystal")
	await _frames(140)
	p.mana = 0.0
	await _frames(400)
	_check(p.unique_fx.golem == null, "with another crystal on, it crumbles and none comes")


# --- Their seats ----------------------------------------------------------------------------------------------------

func _seats() -> void:
	var b := SwingBuild.new()
	b.set_data(["bronze_maul", "bronze_haft", "bronze_weight", ["", ""]])
	var was := b.slot_count()
	b.set_blade("cairn_head")
	_check(b.slot_count() == was + 2, "the Cairn Head gives three seats")
	b.set_data(["bronze_apprentice", "bronze_shaft", "bronze_cap", ["orbit", "chain"], "bronze_crystal"])
	b.set_arrows("geode_crystal")
	_check(b.slot_count() == 3 and b.line == ["orbit", "chain", ""], "the Geode Crystal opens a second seat on a one-seat head")
	b.set_slot(2, "nova")
	var kept := b.get_data()
	_check(SwingBuild.valid_data(kept), "and a weapon with a rune in it is one the save knows")
	var c := SwingBuild.new()
	c.set_data(kept)
	_check(c.line == ["orbit", "chain", "nova"] and c.trophy == 0, "it comes back as it was")
	c.set_arrows("bronze_crystal")
	_check(c.slot_count() == 2 and c.line == ["orbit", "chain"] and SwingBuild.valid_data(c.get_data()), "taken off, the seat goes with it")
	_check(SwingBuild.valid_data(["bronze_apprentice", "bronze_shaft", "bronze_cap", ["orbit", "chain"], "geode_crystal"]), "a Geode staff saved before this still opens")
	c.set_data(["shard~rare~bronze~0", "bronze_shaft", "bronze_cap", ["", "", ""], "geode_crystal"])
	_check(c.slot_count() == 3, "a head that has two keeps two")
