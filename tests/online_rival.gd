extends "res://tests/online_split.gd"
## Two copies of the game, and two goblins after what the two players dropped (memory_rival.gd): one is there first and takes his
## own up again, the other's goblin gets it in front of them; they beat him together, and it goes back to whose it was. Then the
## same with nobody near, and Memory whose thief walks the whole way home. Run as the others are:
##   TEST=online_rival OUT=/tmp/online_rival tests/online_highlands.sh /path/to/godot minutes=9

const Rival := preload("res://scripts/highlands/memory_rival.gd")
const Runes := preload("res://scripts/foes/goblin_runes.gd")

var spot := Vector2.INF


func _life() -> void:
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(30)
	for rune in ["whirlwind", "hook", "arrow_rain"]:
		await _taken(rune)
	await _far()
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	var bad: Array = done.keys().filter(func(k): return str(k).ends_with("not done"))
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(bad))
	over = true
	_report(bad.is_empty())


## Both fell. The second picks theirs up; the first's goblin takes it, and they beat him.
func _taken(rune: String) -> void:
	await _order(["test_split_rival", rune])
	await _rest(60)
	if g.rival.out.is_empty():
		_count(rune + ": nobody smelled it: not done")
		return
	if me == 1:
		await _walk_to(spot + Vector2(96, 0), 20.0, 300)
	var it: Array = []
	for k in 1500:
		await _step()
		it = g.rival.out.filter(func(r): return r["memory"] > 0 and r["goblin"] != null)
		if over or not it.is_empty():
			break
	_count("a goblin took it" if it.size() == 1 and it[0]["owner"] == 0 and it[0]["rune"] == rune and g.levels.markers.is_empty() else rune + ": not taken: not done")
	print("[%s] %s: %s, markers %d" % [role, rune, g.rival.net_state(), g.levels.markers.size()])
	await _weapon()
	var seen := {}
	await _clear(func():
		for r in g.rival.out:
			if r["goblin"] != null and is_instance_valid(r["goblin"]) and r["goblin"].mode == "rune":
				seen["it"] = true
		return not g.rival.out.any(func(r): return r["memory"] > 0), 60 * 40, 1200.0)
	_count("his %s seen" % rune if seen.has("it") else "his %s not done" % rune)
	await _order(["test_split_rival_end"])
	await _rest(60)
	print("[%s] Memory now %s" % [role, g.loot.purses.map(func(q): return q.memory)])
	_count("it is back whose it was" if g.loot.purses[0].memory >= 90 and g.rival.out.is_empty() else "back: not done")


## With both far away he comes, takes it and goes home.
func _far() -> void:
	await _order(["test_split_rival", "nova"])
	await _order(["test_split_none"])
	await _order(["test_split_home"])
	for k in 60 * 60:
		await _step()
		if over or g.rival.out.any(func(r): return r["owner"] == 0 and r["state"] == "keep"):
			break
	_count("he went home with it" if g.rival.out.any(func(r): return r["owner"] == 0 and r["state"] == "keep") else "home with it: not done")


func _ordered(i: int, cmd: Array) -> bool:
	match str(cmd[0]):
		"test_split_rival":
			turn += 1
			g.scenes.on = false
			g.rival.out.clear()
			g.levels.markers.clear()
			_find()
			g.foes.on = false
			for k in 2:
				g.loot.purses[k].memory = 80
				g.levels.fell(k, spot + Vector2(96 * k, 0))
				g.levels.markers.back()["rune"] = str(cmd[1])
			g.rival._smell()
			for r in g.rival.out:
				r["wait"] = 0.5
				r["i"] = maxi(r["way"].size() - 14, 0)          # (the end of the way is enough)
				r["at"] = r["way"][r["i"]]
			_both_to(spot + Vector2(170, 60))
			return true
		"test_split_rival_end":
			turn += 1
			for r in g.rival.out.duplicate():
				if r["goblin"] != null and is_instance_valid(r["goblin"]):
					r["goblin"].warded = 0.0
					r["goblin"].last_hit_by = g.players[1]
					r["goblin"].take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
			g.rival.out.clear()
			return true
	return super._ordered(i, cmd)


func _find() -> void:
	if spot != Vector2.INF:
		return
	for f in g.foes.plan:
		if str(f["what"]) == "goblins" and not f.has("room"):
			for a in 32:
				var at := Nav.middle_of(Vector2i((f["home"] as Vector2) + Vector2.from_angle(a * TAU / 16.0) * (26.0 + a / 16 * 5.0)))
				if g.rival.open_at(at) and g.foes.nav.clear(at, at + Vector2(200, 0)) and g.rival._from_a_camp(at).size() > 20:
					spot = at
					return
