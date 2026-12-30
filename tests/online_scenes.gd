extends "res://tests/online_highlands.gd"
## Two copies of the game at what fills the Highlands' long empty stretches: one feeds a beacon, they dig into a grotto
## with bats in it and one with ice, and each of the little scenes is played with both at it and with only one there;
## then one comes by itself. And before all that a blasting keg each, put down by one and lit by the other. Run as the other online Highlands tests are:
##   TEST=online_scenes OUT=/tmp/online_scenes tests/online_highlands.sh /path/to/godot minutes=9 host:seed=424242

const Scenes := preload("res://scripts/highlands/scenes.gd")
const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")

var played: Array = []
var turn := 0                    # how many scenes have been asked for
var ready_ := [0, 0]             # how often each player has said that they are ready for the next


func _life() -> void:
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	Net.command(["test_give", "wood", 12])
	Net.command(["test_give", "wall_torch", 2])
	await _rest(30)
	await _keg(0)
	await _keg(1)
	await _feed()
	await _grotto("bats")
	await _grotto("frozen")
	for kind in ["rivals", "thief", "goat", "kill"]:
		for both in [1, 0]:
			if not over:
				await _scene(kind, both)
	# One by itself: the wait is over, and somebody walks about on the moor.
	Net.command(["test_ready"])
	while not over and turn < 9:
		await _step()
		if me == 0 and ready_.min() >= 9:
			Net.command(["test_scene", "none", 1])
			await _rest(20)
	for k in 60 * 60:
		await _step()
		if over or g.scenes.now != null:
			break
	_count("a scene of its own accord" if g.scenes.now != null else "no scene came: not done")
	await _rest(600)
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	var bad: Array = done.keys().filter(func(k): return str(k).ends_with("not done"))
	print("[%s] scenes: %s" % [role, ", ".join(played)])
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(bad))
	over = true
	_report(bad.is_empty())


## Keg n: player n carries it to the Quarry's boulders and puts it down there, the other lights it with a torch in hand.
func _keg(n: int) -> void:
	var q = g.quarry
	var keg = q.kegs[2 + n]
	var front: Vector2 = q.plan["front"] * 2.0
	var dir := Vector2(q.plan["dir"])
	var press := func(want: Callable) -> void:
		for k in 240:
			await _step()
			if over or want.call():
				return
			session.local.interact_pressed = k % 20 == 10
	if me == n:
		await _weapon()
		await _go(q._world(keg.at) + Vector2(-26, -14))
		await press.call(func(): return keg.state == "carried")
		await _go(front - dir * 60.0 - Vector2(0, 14))
		await press.call(func(): return keg.state != "carried")
		await _rest(20)
		await _go(front - dir * 220.0)
	else:
		for k in 1200:
			await _step()
			if over or keg.state == "ground" and q.reaches(keg.at)["fall"]:
				break
		await _go(q._world(keg.at) - dir * 22.0 - Vector2(0, 14))
		for k in 12:
			await _step()
			if q.lighter(me):
				break
			session.local.slot_pick = g.tools.hotbar_slot(me, "wall_torch")
			await _rest(8)
		await press.call(func(): return keg.state == "lit")
		await _go(front - dir * 220.0)
	for k in 60 * 12:
		await _step()
		if over or q.stage > n:
			break
	_count("a keg blown at the boulders" if q.stage > n and keg.state == "spent" else "a keg not done")


func _feed() -> void:
	var s = g.beacons.spots[0]
	await _go(s.foot + Vector2(me * 60.0 - 10.0, 40.0))
	for k in 240:
		await _step()
		if over or s.lit:
			break
		session.local.interact_pressed = me == 0 and k % 20 == 10
	_count("a beacon lit" if s.lit else "a beacon not done")


## The first digs in from the face, the second stands behind; then both see to what is in there.
func _grotto(kind: String) -> void:
	var s = null
	for o in g.cracks.spots:
		if s == null and o.plan["kind"] == kind:
			s = o
	if s == null:                        # (a world with none in the snow)
		return
	await _go(Nav.middle_of((s.plan["tile"] as Vector2i) + Vector2i(0, me)))
	if me == 0:
		await _tool("pickaxe")
		for t: Vector2i in s.way:
			await _walk_to(Nav.middle_of(t + Vector2i.DOWN), 6.0, 200)
			await _work(Nav.middle_of(t), func(): return s.open or not LandMap.rocky(g.map.kind(t.x, t.y)), 900)
	for k in 60 * 40:
		if over or s.open:
			break
		await _step()
	_count("a grotto open: " + kind if s.open else "a grotto not done")
	if kind == "bats":
		await _weapon()
		await _rest(180)
		await _clear(func(): return s.waking.is_empty() and not g.foes.all().any(func(e): return is_instance_valid(e) and not e.dead and e.get("roost") == true), 60 * 40)
	elif me == 0:
		var ice := Vector2.ZERO
		for e in g.tools.extras:
			if (e["box"] as Rect2).get_center().distance_to(CracksPlan.middle(s.plan) * TILE) < 130.0:
				ice = (e["box"] as Rect2).get_center()
		await _walk_to(Nav.middle_of(Nav.tile_of(ice) + Vector2i.DOWN), 8.0, 400)
		await _work(ice, func(): return s.taken, 900)
		_count("chipped out of the ice" if s.taken else "the ice not done")
	await _rest(120)


## `both`: 1, both come to it; 0, only the first, and the other is far off.
func _scene(kind: String, both: int) -> void:
	var n := turn + 1
	Net.command(["test_ready"])
	while not over and turn < n:
		await _step()
		if me == 0 and ready_.min() >= n:
			Net.command(["test_scene", kind, both])
			await _rest(20)
	await _rest(60)
	if g.scenes.now == null:
		_count(kind + " not done")
		return
	played.append("%s for %s" % [kind, "two" if both == 1 else "one"])
	var id: int = g.scenes.now.get_instance_id()
	var done_ := func() -> bool: return g.scenes.now == null or g.scenes.now.get_instance_id() != id or g.scenes.now.over
	if both == 0 and me == 1:
		await _rest(60 * 6)
	elif kind in ["rivals", "thief"]:
		await _weapon()
		await _clear(done_, 60 * (12 if kind == "rivals" else 5), 1200.0)
		if kind == "thief" and not done_.call():          # (he is quick: this one is caught)
			Net.command(["test_hurt", 0.6])
			await _rest(30)
	elif kind == "goat":
		var heap: Vector2 = g.scenes.now.heaps[2]["at"]
		await _tool("pickaxe")
		await _walk_to(heap + Vector2(me * 24.0 - 12.0, 26.0), 10.0, 500)
		await _work(heap - Vector2(0, 8), func(): return done_.call() or g.scenes.now.free, 700)
	else:
		await _walk_to(g.scenes.now.bag.position + Vector2(me * 30.0 - 10.0, 20.0), 10.0, 500)
		for k in 120:
			await _step()
			if done_.call():
				break
			session.local.interact_pressed = k % 20 == 10 + me * 3
	print("[%s] %s for %s: %s at tick %d" % [role, kind, "two" if both == 1 else "one", "over" if done_.call() else "still on", session.tick])
	await _rest(120)


## (On both computers.) A lonely place that suits it, and whoever is to be at it stands by.
func _ordered(i: int, cmd: Array) -> bool:
	if str(cmd[0]) == "test_ready":
		ready_[i] += 1
		return true
	if str(cmd[0]) != "test_scene":
		return super._ordered(i, cmd)
	turn += 1
	var s = g.scenes
	s.on = false
	if s.now != null:
		s.end()
	var m: LandMap = g.map
	for y in range(m.region.position.y + 12, m.region.end.y - 12, 2):
		for x in range(m.region.position.x + 12, m.region.end.x - 12):
			var t := Vector2i(x, y)
			if not s.lonely(t) or not Scenes.KINDS[str(cmd[1]) if str(cmd[1]) != "none" else "kill"].fits(s, t):
				continue
			var near := Vector2i(g.foes.nav.nearest_free(t + Vector2i(6, 3), 4))
			if g.foes.nav.steps(Nav.middle_of(t), Nav.middle_of(near)) < 0:
				continue
			for k in g.players.size():
				var at := Nav.middle_of(near + Vector2i(0, k))
				if k == 1 and int(cmd[2]) == 0:
					at = Nav.middle_of(g.map.spawn)
				g.players[k].get_up(at, 0.0)
				if k == Net.me():
					g.rig.snap()
			g.solid.settle()
			if str(cmd[1]) == "none":
				s.on = true
				s.today.clear()
				s.wait = 0.5
			else:
				s.begin(str(cmd[1]), t)
			return true
	return true
