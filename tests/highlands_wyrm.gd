extends SceneTree
## Checks for the Shale Wyrm (scripts/foes/wyrm.gd, wyrm_part.gd, wyrm_fx.gd): that it leads and its rings follow, what
## can be hit and what a wide blow is worth, each of its moves with its warning and its hurt, its acid, two players, and
## its end. In the test arena, so nothing of the land is in the way.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_wyrm.gd [-- only=body|hits|moves|acid|two|end|same|fight]

const PlayerInput := preload("res://scripts/player_input.gd")
const Main := preload("res://scripts/main.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const WyrmArt := preload("res://scripts/foes/wyrm_art.gd")
const Make := preload("res://scripts/foes/make.gd")
const Sim := preload("res://scripts/sim.gd")

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## An empty arena with this many players in the middle of it.
func _arena(players := 1):
	var g = Main.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	root.add_child(g)
	await _frames(5)
	g.spawning = false
	g.invincible = false
	for e in get_nodes_in_group("foes"):
		e.queue_free()
	await _frames(3)
	for i in players:
		g.players[i].unhurt = false
		g.players[i].global_position = Main.ARENA.get_center() + Vector2(float(i) * 60.0, 0)
	return g


func _close(g) -> void:
	g.queue_free()
	await _frames(3)


## A Wyrm that is about to do `move` first.
func _wyrm(g, move := "weave"):
	var w = g.spawn_enemies("wyrm", 1)[0]
	w.step = {"weave": -1, "breach": 0, "spit": 2}[move]
	await _frames(2)
	return w


## Waits (at most `most` ticks) until `what` says yes: true if it did.
func _until(what: Callable, most := 900) -> bool:
	for i in most:
		if what.call():
			return true
		await physics_frame
	return false


func _still(g) -> void:
	for p in g.players:
		p.unhurt = true


func _run() -> void:
	await process_frame
	for part in ["body", "hits", "moves", "acid", "two", "end", "same", "fight"]:
		if only == "" or only == part:
			await call("_" + part)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _body() -> void:
	var b := WyrmArt.book()
	var all := true
	for name in ["head", "roar", "body_0", "body_1", "body_2", "body_3", "tail"]:
		for k in 16:
			for s in [-80, -30, 0, 45, 90]:
				var c := WyrmArt.cell(name, Vector2.from_angle(float(k) / 16.0 * TAU), s)
				all = all and not c.is_empty() and Rect2(0, 0, 1224, 3640).encloses(c[0])
	_check(all and b.has("bits"), "every part has a picture whichever way it goes and however steeply")
	var right := WyrmArt.cell("head", Vector2.RIGHT, 0)
	var left := WyrmArt.cell("head", Vector2.LEFT, 0)
	_check(right[0] == left[0] and not right[1] and left[1], "its left is its right mirrored")
	var g = await _arena()
	_still(g)
	var w = await _wyrm(g)
	_check(w.parts.size() == 9 and w.parts[8].look == "tail", "eight rings and a tail follow the head")
	_check(w.is_boss() and Make.knows("wyrm") and not Make.knows("wyrm_elite"), "it is a boss, with no elite of its own")
	var hidden := true
	var gap_ok := true
	var ups := 0
	var most := 0
	var was_up := false
	var inside := true
	for i in 900:
		await physics_frame
		if w.mode == "off" and w.mode_t > 1.0:
			break
		var shown := 0
		for q in [w] + w.parts:
			shown += int(not q.immune)
			hidden = hidden and (q.z > 1.0 and q.z < 78.0) == q.is_in_group("enemies") and (q.z > -14.0) == q.visible
			if q.visible:
				inside = inside and w.inside(q.foot, 1.02)
		most = maxi(most, shown)
		if w.z > 0.0 and not was_up:
			ups += 1
		was_up = w.z > 0.0
		for k in w.parts.size() - 1:
			var a = w.parts[k]
			var c = w.parts[k + 1]
			if a.z > 0.0 and c.z > 0.0:
				var far := Vector3(a.foot.x, a.foot.y, a.z).distance_to(Vector3(c.foot.x, c.foot.y, c.z))
				gap_ok = gap_ok and far > 22.0 and far < 31.0
	_check(ups == int(Wyrm.WEAVE_HOPS), "one weave brings it up three times (%d)" % ups)
	_check(most >= 6, "with most of its length over the floor at once (%d of 10)" % most)
	_check(hidden, "what is over the floor shows and can be hit, what is under it cannot")
	_check(gap_ok, "its rings keep their places behind each other, bends and all")
	_check(inside, "and it never leaves the round it fights in")
	await _close(g)


func _hits() -> void:
	var g = await _arena()
	_still(g)
	var p = g.players[0]
	var w = await _wyrm(g)
	await _until(func(): return not w.immune and not w.parts[0].immune and not w.parts[1].immune)
	var was: float = w.hp
	w.parts[0].last_hit_by = p
	w.parts[0].take_hit(10.0, Vector2.UP, 500.0, false, Color.WHITE, 1.0)
	_check(is_equal_approx(w.hp, was - 10.0) and is_equal_approx(w.parts[4].hp, w.hp), "a blow on any ring comes off the one health they share")
	_check(w.last_hit_by == p, "and whoever struck it is known")
	w.parts[1].last_hit_by = p
	w.parts[1].take_hit(10.0, Vector2.UP, 500.0, false, Color.WHITE)
	_check(is_equal_approx(w.hp, was - 10.0 - 10.0 * Wyrm.MORE_RINGS), "the same swing over a second ring counts a share of it")
	await _frames(9)
	was = w.hp
	w.parts[1].take_hit(10.0, Vector2.UP, 500.0, false, Color.WHITE)
	_check(is_equal_approx(w.hp, was - 10.0), "the next swing counts whole again")
	var deep = null
	for q in w.parts:
		if q.immune:
			deep = q
	was = w.hp
	if deep != null:
		deep.take_hit(10.0, Vector2.UP, 0.0, false, Color.WHITE)
	_check(deep != null and is_equal_approx(w.hp, was), "a ring under the floor takes nothing")
	var at: float = w.gone
	w.apply_stun(3.0)
	w.parts[0].apply_stun(3.0)
	w.parts[0].apply_slow(0.9, 3.0)
	await _frames(10)
	_check(w.gone > at + 20.0, "nothing stuns or slows it")
	was = w.hp
	w.parts[0].apply_burn(3.0, 1.2)
	await _frames(80)
	_check(w.hp < was - 5.0 and w.hp > was - 10.0, "fire on a ring burns the whole of it, once")
	# A real sword over it.
	was = w.hp
	await _until(func(): return not w.parts[2].immune)
	for i in 60:
		if not w.parts[2].immune:
			p.global_position = w.parts[2].foot + Vector2(0, 34)
			p.input.stick_aim = Vector2.UP
			p.input.attack_pressed = i % 10 == 0
			p.input.attack_held = true
		await physics_frame
	p.input.attack_pressed = false
	p.input.attack_held = false
	_check(w.hp < was, "a player's own sword hurts it")
	await _close(g)


func _moves() -> void:
	# The order.
	var g = await _arena()
	_still(g)
	var w = await _wyrm(g)
	var seen: Array = []
	var last := -1
	for i in 2600:
		await physics_frame
		if w.step != last:
			last = w.step
			seen.append(Wyrm.ORDER[last])
		if seen.size() >= 5:
			break
	_check(seen == ["weave", "breach", "weave", "spit", "weave"], "the weave, the breach, the weave, the acid, and round again (%s)" % str(seen))
	await _close(g)
	# The breach under somebody who stands still.
	g = await _arena()
	var p = g.players[0]
	w = await _wyrm(g, "breach")
	var warned := await _until(func(): return w.mode == "crack")
	var spot: Vector2 = w.spot
	_check(warned and spot.distance_to(p.global_position) < 20.0, "it follows under somebody, and the floor cracks where they stand")
	var marks := g.find_children("*", "Node2D", true, false).filter(func(n): return n is Wyrm.WyrmFx.Mark)
	_check(marks.size() == 1 and marks[0].global_position.distance_to(spot) < 1.0 and not Wyrm.WyrmFx.Mark.on(), "with no red ring: the floor cracks and shakes")
	var hp: float = p.hp
	var t := 0
	var held := true
	while w.mode == "crack" and t < 300:
		t += 1
		held = held and is_equal_approx(p.hp, hp)
		await physics_frame
	_check(absf(float(t) / 60.0 - Wyrm.CRACK_TIME) < 0.1 and held, "it gives its warning first (%.2f s)" % (float(t) / 60.0))
	await _frames(3)
	_check(is_equal_approx(p.hp, hp - p.max_hp * Wyrm.BREACH), "the burst takes its share of their health (%.0f, before what they wear)" % (hp - p.hp))
	var high := 0.0
	for i in 90:
		high = maxf(high, w.z)
		await physics_frame
	_check(high > 100.0 and w.z < 0.0, "it goes up and over, and down again")
	_check(p.hp > p.max_hp * (1.0 - Wyrm.BREACH - Wyrm.TOUCH - 0.01), "(%.0f left) and hurts them no more than twice doing it" % p.hp)
	await _close(g)
	# Somebody who steps out of the ring.
	g = await _arena()
	p = g.players[0]
	w = await _wyrm(g, "breach")
	await _until(func(): return w.mode == "crack")
	p.global_position = w.spot + Vector2(0, -90)
	await _until(func(): return w.mode == "burst")
	await _frames(30)
	_check(is_equal_approx(p.hp, p.max_hp), "whoever steps out of the ring is not hurt")
	await _close(g)
	# Its head.
	g = await _arena()
	p = g.players[0]
	w = await _wyrm(g)
	await _until(func(): return w.mode == "weave" and w.z > 10.0)
	p.global_position = w.foot + w.dir * 60.0
	await _until(func(): return p.hp < p.max_hp, 40)
	_check(is_equal_approx(p.hp, p.max_hp * (1.0 - Wyrm.TOUCH)), "running into its head takes its share too (%.0f left)" % p.hp)
	await _close(g)
	# Every other piece of it (Darren, 29 December).
	for what in [["body_1", Wyrm.BODY_TOUCH, "a ring of its body"], ["tail", Wyrm.TAIL_TOUCH, "its tail"]]:
		g = await _arena()
		p = g.players[0]
		w = await _wyrm(g)
		p.unhurt = true
		p.global_position = w.home + Vector2(0, 260)
		var q = w.parts.filter(func(b): return b.look == what[0])[0]
		await _until(func(): return w.mode == "weave" and q.z > 12.0 and (w.z < 0.0 or w.foot.distance_to(q.foot) > 90.0), 900)
		p.unhurt = false
		p.invuln = 0.0
		p.hp = p.max_hp
		p.global_position = q.foot - Vector2(0, 8)
		await _until(func(): return p.hp < p.max_hp, 10)
		_check(is_equal_approx(p.hp, p.max_hp * (1.0 - float(what[1]))), "%s takes %.0f%%, less than its head (%.0f left)" % [what[2], float(what[1]) * 100.0, p.hp])
		await _close(g)
	_check(Wyrm.TOUCH > Wyrm.BODY_TOUCH and Wyrm.BODY_TOUCH > Wyrm.TAIL_TOUCH, "its head does the most of them")
	# The less health it has, the faster it is.
	g = await _arena()
	_still(g)
	w = await _wyrm(g)
	await _until(func(): return w.mode == "weave")
	var took: Array = []
	for share in [1.0, 0.5, 0.05]:
		w.hp = w.max_hp * share
		await _until(func(): return w.mode == "weave" and w.gone < w.goal - 60.0)
		var from: float = w.gone
		await _frames(10)
		took.append((w.gone - from) * 6.0)
	_check(took[0] < took[1] - 20.0 and took[1] < took[2] - 20.0 and absf(took[0] - Wyrm.WEAVE_SPEED) < 4.0, "it weaves faster the lower its health gets (%.0f, %.0f, %.0f)" % took)
	# ... but its warnings shorten by only part of that, so there is still time to get out (30 December 2026).
	_check(w.warned() > 1.05 and w.warned() < w.haste() - 0.05, "its warnings shorten by less than it speeds up (%.2f against %.2f)" % [w.warned(), w.haste()])
	await _close(g)


func _acid() -> void:
	var g = await _arena()
	var p = g.players[0]
	var w = await _wyrm(g, "spit")
	await _until(func(): return w.mode == "tell")
	_check(w.look == "roar" and w.z > 90.0 and w.immune, "it rears up with its mouth open, its head out of reach")
	_check(w.parts.filter(func(q): return not q.immune and q.foot.distance_to(w.spot) < 40.0).size() >= 2, "and its neck, where it comes out of the floor, can be hit")
	await _until(func(): return not get_nodes_in_group("acid_gobs").is_empty())
	var gobs := get_nodes_in_group("acid_gobs")
	_check(gobs.size() == int(Wyrm.BLOBS) and gobs.all(func(b): return b.to == Vector2.INF and b.whose == p), "it fires %d gobs up into the air, all for the one player there" % gobs.size())
	_check(w.mode == "open", "and it hangs there afterwards")
	await _until(func(): return get_nodes_in_group("acid_gobs").any(func(b): return b.to != Vector2.INF), 60)
	var b0 = get_nodes_in_group("acid_gobs").filter(func(b): return b.to != Vector2.INF)[0]
	_check(b0.to.distance_to(p.global_position + Vector2(0, 14)) < 2.0 and is_equal_approx(p.hp, p.max_hp), "the first comes down where they stand, its shadow first")
	_check(get_nodes_in_group("acid_gobs").filter(func(b): return b.to != Vector2.INF).size() == 1, "and the others a little after it")
	var t0 := 0
	while get_nodes_in_group("acid_pools").is_empty() and t0 < 120:
		t0 += 1
		await physics_frame
	_check(absf(float(t0) / 60.0 - Wyrm.BLOB_FALL) < 0.1, "it gives them %.2f seconds" % (float(t0) / 60.0))
	await _frames(2)
	_check(is_equal_approx(p.hp, p.max_hp - Wyrm.BLOB_HURT), "whoever stays is splashed (%.0f)" % (p.max_hp - p.hp))
	var back := await _until(func(): return w.mode == "under", 200)
	_check(back and w.z < -40.0, "it sinks back the way it came")
	w.asleep = true
	await _until(func(): return get_nodes_in_group("acid_gobs").is_empty(), 300)
	var pools := get_nodes_in_group("acid_pools")
	_check(pools.size() == int(Wyrm.BLOBS), "%d pools lie there" % pools.size())
	p.hp = p.max_hp
	var hp: float = p.hp
	var on = pools.filter(func(q): return q.holds(p.global_position + Vector2(0, 14)))
	if on.is_empty():
		p.global_position = pools[2].global_position - Vector2(0, 14)
	await _frames(125)
	var lost: float = hp - p.hp
	_check(lost >= Wyrm.POOL_HURT * 3.0 and lost <= Wyrm.POOL_HURT * 5.0, "standing in it hurts a little each half second (%.1f in two seconds)" % lost)
	# Where two pools lie over each other it is still one floor of acid.
	for q in get_nodes_in_group("acid_pools"):
		q.dry()
	await _frames(60)
	for k in 2:
		var q := Wyrm.WyrmFx.Pool.new()
		q.by = w
		q.life = 5.0
		w.get_parent().add_child(q)
		q.global_position = p.global_position + Vector2(k * 4, 14)
	p.hp = p.max_hp
	await _frames(125)
	lost = p.max_hp - p.hp
	_check(lost >= Wyrm.POOL_HURT * 3.0 and lost <= Wyrm.POOL_HURT * 5.0, "and no more where two pools lie over each other (%.1f)" % lost)
	# Nor from one that lands on somebody who has just been bitten.
	hp = p.hp
	await _until(func(): return p.hp < hp, 60)
	hp = p.hp
	await _frames(2)
	var late := Wyrm.WyrmFx.Pool.new()
	late.by = w
	w.get_parent().add_child(late)
	late.global_position = p.global_position + Vector2(0, 14)
	await _frames(20)
	_check(is_equal_approx(p.hp, hp), "a pool that lands on somebody just bitten does not bite at once")
	await _frames(20)
	_check(is_equal_approx(p.hp, hp - Wyrm.POOL_HURT), "it waits its turn with the others")
	p.global_position = Main.ARENA.get_center() + Vector2(0, 460)
	hp = p.hp
	await _frames(40)
	_check(p.hp >= hp, "stepping out of it stops that")
	await _until(func(): return get_nodes_in_group("acid_pools").is_empty(), 400)
	_check(get_nodes_in_group("acid_pools").is_empty(), "the pools dry up")
	await _close(g)


func _two() -> void:
	var g = await _arena(2)
	_still(g)
	var w = await _wyrm(g)
	_check(is_equal_approx(w.max_hp, Wyrm.HP * (1.0 + Wyrm.HP_MORE)) and is_equal_approx(w.hp, w.max_hp), "two players: more health (%.0f)" % w.max_hp)
	await _until(func(): return not w.parts[0].immune and not w.parts[1].immune)
	var was: float = w.hp
	w.parts[0].last_hit_by = g.players[0]
	w.parts[0].take_hit(10.0, Vector2.UP, 0.0, false, Color.WHITE)
	w.parts[1].last_hit_by = g.players[1]
	w.parts[1].take_hit(10.0, Vector2.UP, 0.0, false, Color.WHITE)
	_check(is_equal_approx(w.hp, was - 20.0), "two players' blows at once both count whole")
	await _close(g)


func _end() -> void:
	var g = await _arena()
	_still(g)
	var w = await _wyrm(g, "spit")
	await _until(func(): return get_nodes_in_group("acid_pools").size() == 5)
	await _until(func(): return w.mode == "weave" and w.z > 10.0)
	var died := [0]
	w.died.connect(func(_e): died[0] += 1)
	var parts: Array = w.parts.duplicate()
	w.last_hit_by = g.players[0]
	w.parts[0].last_hit_by = g.players[0]
	w.hp = 5.0
	w.take_hit(50.0, Vector2.UP, 0.0, false, Color.WHITE)
	_check(died[0] == 1 and w.dead, "it dies once")
	_check(get_nodes_in_group("enemies").filter(func(e): return e.kind == "wyrm").is_empty(), "none of it can be hit any more")
	await _frames(60)
	_check(get_nodes_in_group("acid_pools").is_empty(), "its acid dries up with it")
	await _frames(240)
	_check(not is_instance_valid(w) and parts.all(func(q): return not is_instance_valid(q)), "it comes apart and is gone")
	await _close(g)
	g = await _arena()
	w = await _wyrm(g)
	await _until(func(): return w.mode == "weave" and w.z > 10.0)
	w.queue_free()
	await _frames(4)
	_check(get_nodes_in_group("enemies").is_empty(), "taken out of the room, all of it goes")
	await _close(g)


## Two computers play it out the same (README, "Playing online"): the game's dice alike, the looks' dice not.
func _same() -> void:
	var marks: Array = []
	for run in 2:
		var g = await _arena(2)
		seed(100 + run)
		Sim.seed_with(9)
		var w = g.spawn_enemies("wyrm", 1)[0]
		w.step = 2                         # (acid first: the pools are what has dice)
		var trace: Array = []
		for i in 900:
			await physics_frame
			for k in 2:
				var p = g.players[k]
				p.hp = maxf(p.hp, 40.0)
				p.input.move = Vector2.from_angle(float(i) * 0.02 * (1.0 if k == 0 else -0.7)) if i > 420 or i % 60 > 50 else Vector2.ZERO   # (they dawdle at the acid's edge first)
			if i % 30 == 0:
				trace.append([w.foot, w.z, w.mode, g.players[0].hp, g.players[1].hp, g.players[0].global_position])
		marks.append(trace)
		await _close(g)
	var first := -1
	for n in marks[0].size():
		if first < 0 and marks[0][n] != marks[1][n]:
			first = n
	_check(first < 0, "the same dice give the same fight for 15 seconds, however its looks fall%s" % ("" if first < 0 else ": %s and %s" % [marks[0][first], marks[1][first]]))
	_check(marks[0].any(func(q): return minf(q[3], q[4]) < 95.0), "(and somebody was hurt in it)")


## Somebody who plays it as a person would: keeps by its rings, off its head, out of the rings of red.
func _fight() -> void:
	var g = await _arena()
	var p = g.players[0]
	var w = await _wyrm(g)
	w.hp = 160.0
	var ticks := 0
	for i in 9000:
		ticks = i
		if not is_instance_valid(w) or w.dead or p.is_down:
			break
		_play(p, w, i)
		await physics_frame
	var beaten: bool = not is_instance_valid(w) or w.dead
	_check(beaten and not p.is_down, "a player who minds its warnings beats it (160 health in %.0f s, %.0f of their own left)" % [ticks / 60.0, p.hp])
	await _close(g)


func _play(p, w, i: int) -> void:
	var me: Vector2 = p.global_position + Vector2(0, 8)
	var go := Vector2.ZERO
	var best = null
	for q in [w] + w.parts:
		if is_instance_valid(q) and not q.immune and (best == null or q.foot.distance_to(me) < best.foot.distance_to(me)):
			best = q
	p.input.attack_pressed = false
	p.input.attack_held = false
	if best != null:
		var to: Vector2 = best.foot - me
		p.input.stick_aim = to.normalized()
		if to.length() > 60.0:
			go = to.normalized()
		elif to.length() < 38.0:
			go = -to.normalized()
		p.input.attack_held = to.length() < 78.0
		p.input.attack_pressed = to.length() < 78.0 and i % 7 == 0
	if not w.immune and w.foot.distance_to(me) < 95.0 and w.mode in ["weave", "burst"]:
		var side: Vector2 = w.dir.orthogonal()
		go = side if side.dot(me - w.foot) >= 0.0 else -side
	for m in w.marks:
		if is_instance_valid(m) and "reach" in m and m.global_position.distance_to(me) < m.reach + 22.0:
			go += (me - m.global_position).normalized() * 1.5 if me.distance_to(m.global_position) > 2.0 else Vector2.RIGHT
	for q in get_nodes_in_group("acid_pools"):
		if q.global_position.distance_to(me) < 44.0:
			go += (me - q.global_position).normalized() * 1.4
	p.input.move = go.limit_length(1.0)
