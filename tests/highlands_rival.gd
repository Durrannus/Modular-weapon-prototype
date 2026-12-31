extends SceneTree
## WHO TAKES THE MEMORY YOU DROPPED (memory_rival.gd, foes/memory_goblin.gd, foes/goblin_runes.gd): it is safe until the night, a
## goblin of a hostile band comes for it at his own pace, whoever is first has it, what he is once he has it, each rune a goblin's
## size, what beating him gives and to whom, where nobody comes, what the map shows and what a world keeps.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_rival.gd [-- only=night|first|takes|runes|fair|wood|two|turns|kept|split]

const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Rival := preload("res://scripts/highlands/memory_rival.gd")
const Goblin := preload("res://scripts/foes/memory_goblin.gd")
const Runes := preload("res://scripts/foes/goblin_runes.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 1
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_rival_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(save := {}, n := 1):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	g.inputs = range(n).map(func(_i): return PlayerInput.make("script"))
	g.world_seed = WORLD
	g.world_save = save if not save.is_empty() else {"seed": WORLD, "land": WorldGen.GEN, "form": WorldGen.NEWEST, "lay": 0}
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	g.scenes.on = false
	for i in n:
		g.players[i].called = ["Darren", "Moss"][i]
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.hurt_vel = Vector2.ZERO
	p.reset_physics_interpolation()


func _dark(on: bool) -> void:
	LandLight.fixed = 1.0 if on else 0.0
	LandLight.night = LandLight.fixed


func _run() -> void:
	await _frames(2)
	for part in [["night", _night], ["first", _first], ["takes", _takes], ["runes", _runes], ["fair", _fair], ["wood", _wood], ["two", _two], ["turns", _turns], ["kept", _kept], ["split", _split]]:
		if only in ["", part[0]]:
			await part[1].call()
	LandLight.reset()
	print("%s  the Memory's rival: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## An open place a goblin would come to, `least` tiles or more from its band, and where nobody lives within twelve.
func _open(g, least := 25.0) -> Vector2:
	var homes: Array = g.foes.plan.map(func(f): return f["home"])
	var best := Vector2.INF
	var best_d := INF
	for f in g.foes.plan:
		if str(f["what"]) != "goblins" or f.has("room"):
			continue
		for a in 48:
			var at := Nav.middle_of(Vector2i((f["home"] as Vector2) + Vector2.from_angle(a * TAU / 16.0) * (least + 4.0 * (a / 16))))
			if g.rival.open_at(at) and g.foes.nav.clear(at, at + Vector2(280, 0)) and homes.all(func(h): return h.distance_to(at / TILE) > minf(least, 14.0)) and not g.rival._from_a_camp(at).is_empty():
				var d: float = at.distance_to(g.players[0].spawn_point)
				if d < best_d:
					best = at
					best_d = d
	return best


## Player i falls there with 80 Memory: half of it lies there.
func _fall(g, i: int, at: Vector2) -> Dictionary:
	g.loot.purses[i].memory = 80
	g.levels.fell(i, at)
	return g.levels.markers.back()


## Steps on until `done`, at most `most` seconds; the seconds it took, or -1.
func _until(done: Callable, most: float) -> float:
	for k in int(most * 60.0):
		if done.call():
			return k / 60.0
		await physics_frame
	return -1.0


# --- The night -----------------------------------------------------------------------------------------------------------

func _night() -> void:
	var g = _game()
	await _frames(5)
	var r = g.rival
	var at := _open(g)
	_check(at != Vector2.INF and r.out.is_empty(), "there is open ground a goblin would come to")
	var m := _fall(g, 0, at)
	_check(int(m["memory"]) == 40 and m["of"] == 0 and m["who"] == "Darren", "what you drop is yours by name")
	await _frames(240)
	_check(r.out.is_empty(), "nobody comes for it by day")
	_dark(true)
	await _frames(int(Rival.AFTER_DARK * 60.0) - 60)
	_check(r.out.is_empty(), "nor as the night's own word stands")
	await _frames(70)
	_check(r.out.size() == 1 and r.out[0]["state"] == "smells" and "A goblin has smelled your Memory" in g.loot.said, "then a goblin has smelled it, and a line says so (%s)" % g.loot.said)
	if r.out.is_empty():
		await _end(g)
		return
	var row: Dictionary = r.out[0]
	var seen := func(what): return g.charts.marks.whose().filter(func(o): return o[0] == what)
	_check(seen.call("memory").size() == 1 and seen.call("memory")[0][2] == "Your Memory" and seen.call("smeller").size() == 1 and seen.call("smeller")[0][2] == "A goblin after your Memory", "the map shows it and him")
	var was: Vector2 = row["at"]
	var ms := Time.get_ticks_msec()
	var took: float = await _until(func(): return row["state"] != "smells" and row["state"] != "goes" and row["state"] != "takes", 400.0)
	print("      %d tiles of way walked in %.0f s of the game, %.1f s here" % [row["way"].size(), took, (Time.get_ticks_msec() - ms) / 1000.0])
	_check(took >= Rival.SOONEST - 8.0 and row["at"].distance_to(at) < 40.0 and was.distance_to(at) > 500.0, "he is there %.0f s later, no sooner" % took)
	_check(g.levels.markers.is_empty() and row["memory"] == 40 and row["goblin"] == null and g.loot.said == "%s has your Memory" % row["name"], "and has it, with nobody near (%s)" % g.loot.said)
	_check(seen.call("rival").size() == 1 and seen.call("rival")[0][2] == "%s, who has your Memory" % row["name"], "the map's mark is his now")
	took = await _until(func(): return row["state"] == "keep", 400.0)
	_check(took > 0.0 and row["at"].distance_to(was) > 6.0 * TILE and row["at"].distance_to(was) < 16.0 * TILE, "he goes home and stands by his camp")
	_dark(false)
	await _frames(60)
	_fall(g, 0, at)
	_dark(true)
	await _frames(500)
	_check(r.out.size() == 1, "one rival a player")
	await _end(g)


func _first() -> void:
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	var at := _open(g)
	var p = g.players[0]
	_fall(g, 0, at)
	r._smell()
	var row: Dictionary = r.out[0]
	_stand(p, at)
	await _frames(100)
	_check(g.levels.markers.is_empty() and g.loot.purses[0].memory == 80 and r.out.is_empty(), "there first, it is yours, and nobody sets out")
	# On his way he is a goblin like another, who minds nobody.
	_stand(p, p.spawn_point)
	_fall(g, 0, at)
	r._smell()
	row = r.out[0]
	row["wait"] = 0.0
	await _until(func(): return row["at"].distance_to(at) < 500.0, 200.0)
	_stand(p, row["at"] + Vector2(70, 0))
	await _frames(20)
	var e = row["goblin"]
	_check(e != null and e.max_hp == Goblin.HP and not e.elite and e.art_name() == "goblin" and not row["pack"].alert, "somebody near, he is there to be seen: a goblin like another")
	var from: Vector2 = e.global_position
	for k in 90:
		_stand(p, e.global_position + Vector2(70, 0))
		await physics_frame
	_check(not row["pack"].alert and e.global_position.distance_to(at) < from.distance_to(at) - 50.0, "  who walks on past you")
	e.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(5)
	_check(row["pack"].alert, "  until you hit him")
	e.last_hit_by = p
	e.take_hit(500.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(5)
	_check(r.out.is_empty() and g.levels.markers.size() == 1 and int(g.levels.markers[0]["memory"]) == 20 + 20, "  and beaten, the Memory still lies there")
	# Somebody quicker while he is close by: he turns round, and is gone once nobody sees him.
	r._smell()
	row = r.out[0]
	row["wait"] = 0.0
	await _until(func(): return row["at"].distance_to(at) < 300.0, 200.0)
	_stand(p, at)
	await _frames(90)
	_check(g.levels.markers.is_empty() and r.out.size() == 1 and row["state"] == "away" and r.marks().is_empty(), "taken from under his nose, he turns round")
	_stand(p, p.spawn_point)
	await _frames(20)
	_check(r.out.is_empty() and not g.foes.packs.has(Rival.KEY), "  and is gone")
	await _end(g)


# --- He has it -----------------------------------------------------------------------------------------------------------

## A rival who has just taken player 0's Memory there, beside them. His row.
func _rival_at(g, at: Vector2, rune := "", memory := 40) -> Dictionary:
	for p in g.players:
		_stand(p, at + Vector2(120, 0))
	g.rival.out.clear()
	var row := {"n": g.rival._number(), "owner": 0, "who": g.players[0].called, "name": "Snig", "rune": rune, "memory": memory, "step": 0, "state": "keep", "at": at, "camp": at, "marker": at, "wait": 0.0,
		"way": PackedVector2Array(), "i": 0, "pack": null, "goblin": null}
	g.rival.out.append(row)
	await _frames(2)
	return row


func _takes() -> void:
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	var at := _open(g)
	var p = g.players[0]
	_fall(g, 0, at)
	g.levels.markers[0]["rune"] = "quake"
	r._smell()
	var row: Dictionary = r.out[0]
	row["wait"] = 0.0
	await _until(func(): return row["at"].distance_to(at) < 200.0, 200.0)
	_stand(p, at + Vector2(300, 0))
	await _until(func(): return row["state"] == "home", 20.0)
	var e = row["goblin"]
	_check(e != null and e.elite and e.max_hp == Goblin.RIVAL_HP and e.hp == e.max_hp and e.rune == "quake" and e.art_name() == "sash_0" and not e._sprite().is_empty(), "in front of you he takes it: an elite in your colour, with your rune")
	_stand(p, e.global_position + Vector2(90, 0))
	await _frames(30)
	_check(row["pack"].alert, "  and hostile from then on")
	var purse = g.loot.purses[0]
	var had: int = purse.memory
	var coins: int = purse.coins
	e.last_hit_by = p
	e.take_hit(5000.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(5)
	_check(purse.memory == had + 50 + int(g.loot.ELITE_MEMORY) and purse.coins > coins and r.out.is_empty(), "beaten, he gives it back and a quarter more, and what an elite leaves (%d Memory, %d coins)" % [purse.memory - had, purse.coins - coins])
	_check(g.loot.said.contains("is beaten: 50 Memory back") or g.loot.said_until > 0.0, "  a line says so (%s)" % g.loot.said)
	# Far off he is put away, and stays as strong as he was.
	row = await _rival_at(g, at, "nova")
	e = row["goblin"]
	_check(e != null and e.max_hp == Goblin.RIVAL_HP, "he waits by his camp")
	_stand(p, p.spawn_point)
	await _frames(200)
	_check(row["goblin"] == null and r.out.size() == 1, "  put away with nobody near")
	g.map.age += 20.0 * LandLight.day_len()
	_stand(p, at + Vector2(300, 0))
	await _frames(5)
	_check(row["goblin"] != null and row["goblin"].max_hp == Goblin.RIVAL_HP and row["memory"] == 40, "  and twenty days later no stronger, with no more Memory")
	await _end(g)


## Each rune is seen coming, does what it does, and lets a dodge by.
func _runes() -> void:
	_check(SwingBuild.FITTINGS.keys().filter(func(k): return SwingBuild.FITTINGS[k].get("kind") == "rune" and SwingBuild.FITTINGS[k].get("trigger") == "active").all(func(k): return Runes.knows(k)), "a goblin can learn every active rune there is")
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var at := _open(g)
	var p = g.players[0]
	for rune in Runes.FROM:
		var row: Dictionary = await _rival_at(g, at, rune)
		var e = row["goblin"]
		var far := clampf((float(Runes.FROM[rune]["near"]) + float(Runes.FROM[rune]["far"])) * 0.45, 60.0, 170.0)
		var spot := at + Vector2(far, 0)
		e.pack.wake(e)
		e._rune_in = 0.0
		var up := -1
		var hurt := -1
		var moved := 0.0
		var hits := 0
		p.hp = p.max_hp
		for k in 420:
			e.wait = 9.0               # (none of his ordinary blows)
			if rune not in ["hook"]:
				_stand(p, spot if rune != "ghostwield" or k < 100 else e.global_position + Vector2(34, 0))
			if rune == "ghostwield" and k == 110:
				e._set_mode("chop", Goblin.CHOP_TIME)
				e.chopped = false
				e.facing = Vector2.RIGHT
			if up < 0 and e.mode == "rune_up":
				up = k
			if e.mode == "rune" or up >= 0:
				e._rune_in = 9.0
			if p.hp < p.max_hp:
				hits += 1
				p.hp = p.max_hp
				hurt = k if hurt < 0 else hurt
				p.invuln = 0.0
			await physics_frame
			moved = maxf(moved, spot.distance_to(p.global_position)) if rune == "hook" else 0.0
		var ok := up >= 0 and hurt > up + int(float(Runes.FROM[rune]["warn"]) * 60.0) - 3
		if rune == "bulwark":
			ok = up >= 0 and hits == 0
		elif rune == "hook":
			ok = ok and moved > far * 0.4
		_check(ok, "%s: seen %.2f s before it hurts (%d times)%s" % [rune, (hurt - up) / 60.0, hits, ", and drags you %.0f" % moved if rune == "hook" else ""])
		if is_instance_valid(e):
			g.rival._forget(row)
		await _frames(3)
	var row: Dictionary = await _rival_at(g, at, "bulwark")
	var e = row["goblin"]
	e.pack.wake(e)
	e._rune_in = 0.0
	await _until(func(): return e.warded > 0.0, 5.0)
	e.take_hit(20.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(e.hp == e.max_hp, "under the Bulwark nothing hurts him")
	await _until(func(): return e.warded <= 0.0, 5.0)
	e.take_hit(20.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(e.hp < e.max_hp, "  and then it does")
	g.rival._forget(row)
	row = await _rival_at(g, at, "nova")
	e = row["goblin"]
	_stand(p, at + Vector2(50, 0))
	e.pack.wake(e)
	e._rune_in = 0.0
	await _until(func(): return e.mode == "rune_up", 5.0)
	e.take_hit(3.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(e.mode == "close", "a hit while his spear is up spoils it")
	g.rival._forget(row)
	row = await _rival_at(g, at, "")
	e = row["goblin"]
	_check(e.rune == "" and e.elite, "from a weapon with none he learns none")
	await _end(g)


# --- What is fair --------------------------------------------------------------------------------------------------------

func _fair() -> void:
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	var p = g.players[0]
	var yard: Vector2 = g.foes.yard.get_center()
	var floor_ := Vector2.INF
	for y in range(g.map.region.position.y, g.map.region.end.y, 3):
		for x in range(g.map.region.position.x, g.map.region.end.x, 3):
			if floor_ == Vector2.INF and g.map.kind(x, y) == LandMap.FLOOR and Vector2(x, y).distance_to(Vector2(g.map.mouth)) > 45.0:
				floor_ = Nav.middle_of(Vector2i(x, y))
	var places := [["by the cave", p.spawn_point + Vector2(0, 300)], ["in the Scrapyard", yard], ["under the ground", floor_]]
	for where in places:
		_fall(g, 0, where[1])
		r._smell()
		_check(r.out.is_empty() and g.levels.markers.size() == 1, "%s nobody comes for it" % where[0])
		g.levels.markers.clear()
	var at := _open(g)
	g.levels._marker(at, 40)
	r._smell()
	_check(r.out.is_empty(), "nor for what an older world kept")
	g.levels.markers.clear()
	Rival.ON = 0
	_fall(g, 0, at)
	r._smell()
	_check(r.out.is_empty(), "switched off, for none")
	Rival.ON = 2
	await _frames(240)
	_check(r.out.size() == 1, "the lab's 2: at once")
	Rival.ON = 1
	r.out.clear()
	g.levels.markers.clear()
	# The most of several.
	_fall(g, 0, at)
	g.loot.purses[0].memory = 20
	g.levels.fell(0, at + Vector2(64, 0))
	r._smell()
	_check(r.out.size() == 1 and (r.out[0]["marker"] as Vector2).distance_to(at) < 1.0, "of several he goes for the most")
	await _end(g)


## In Hollowoak Forest, once it lies there, nobody comes for it yet.
func _wood() -> void:
	var was := Biomes.ON
	Biomes.ON = true
	var g = _game()
	var b: Dictionary = g.biomes.all[0]
	var box: Rect2i = b["box"]
	g.foes.on = false
	g.players[0].unhurt = true
	_stand(g.players[0], Vector2(Vector2(box.get_center()).clamp(Vector2(g.map.region.position), Vector2(g.map.region.end))) * TILE)
	_check(await _until(func(): return b["state"] == "here", 600.0) >= 0.0, "Hollowoak Forest is laid")
	var at := Vector2.INF
	for y in range(box.position.y, box.end.y, 5):
		for x in range(box.position.x, box.end.x, 5):
			if at == Vector2.INF and g.map.own_map(x, y) != null and g.foes.nav.is_free(Vector2i(x, y)):
				at = Nav.middle_of(Vector2i(x, y))
	_check(at != Vector2.INF and g.map.own_map(Nav.tile_of(at).x, Nav.tile_of(at).y) != null, "there is open ground in it: %s" % Nav.tile_of(at))
	_fall(g, 0, at)
	g.rival._smell()
	_check(g.rival.out.is_empty() and g.levels.markers.size() == 1, "in Hollowoak Forest nobody comes for it")
	await _end(g)
	Biomes.ON = was


func _two() -> void:
	var g = _game({}, 2)
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	var at := _open(g)
	_fall(g, 0, at)
	_fall(g, 1, at + Vector2(96, 0))
	r._smell()
	_check(r.out.size() == 2 and r.out[0]["name"] != r.out[1]["name"] and r.whose(1) == "Moss's" and r.whose(0) == "Darren's", "two players, a goblin each, by name (%s, %s)" % [r.out[0]["name"], r.out[1]["name"]])
	r.out.clear()
	g.levels.markers.clear()
	var row: Dictionary = await _rival_at(g, at, "leap")
	row["owner"] = 1
	row["who"] = "Moss"
	var had: Array = g.loot.purses.map(func(q): return q.memory)
	row["goblin"].last_hit_by = g.players[0]
	row["goblin"].take_hit(5000.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(3)
	_check(g.loot.purses[1].memory == had[1] + 50 + 40 and g.loot.purses[0].memory == had[0] + 40, "anybody may beat him: the Memory goes back to whose it was")
	row = await _rival_at(g, at, "leap")
	row["who"] = "Fern"
	row["goblin"].last_hit_by = g.players[0]
	row["goblin"].take_hit(5000.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(g.levels.markers.size() == 1 and int(g.levels.markers[0]["memory"]) == 50, "and if they are not playing it lies where he fell")
	await _end(g)


## Two characters who play one world in turn are both player 1: each has a rival of their own there, side by side.
func _turns() -> void:
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var at := _open(g)
	var row: Dictionary = await _rival_at(g, at)
	_check(row["goblin"].art_name() == "sash_0" and g.charts.marks.whose()[0][3] == 0, "he wears his player's colour, on the map too")
	var save: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(save)
	g.players[0].called = "Fern"
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	_stand(g.players[0], at + Vector2(200, 0))
	await _frames(5)
	var hers = r.out[0]
	_check(hers["goblin"] != null and hers["goblin"].art_name() == "sash_4" and not hers["goblin"]._sprite().is_empty() and g.charts.marks.whose()[0][3] == -1, "another plays the world: he is in undyed cloth, on the map too")
	_check(g.charts.marks.picture("rival", -1).get_image().get_data() != g.charts.marks.picture("rival", 0).get_image().get_data(), "  and that is seen there")
	_fall(g, 0, at + Vector2(64, 0))
	r._smell()
	_check(r.out.size() == 2 and r.out[1]["owner"] == 0 and r.out[1]["n"] != r.out[0]["n"], "they fall there too: a goblin comes for theirs as well")
	var mine = r.out[1]
	mine["at"] = at + Vector2(64, 0)
	mine["wait"] = 0.0
	mine["state"] = "goes"
	mine["way"] = PackedVector2Array([mine["at"]])
	await _until(func(): return mine["state"] in ["home", "keep"], 10.0)
	mine["way"] = PackedVector2Array([mine["at"]])
	await _frames(5)
	var ids: Array = g.foes.packs.values().filter(func(k): return k.plan.has("rival"))
	_check(ids.size() == 2 and ids[0] != ids[1] and mine["goblin"].art_name() == "sash_0" and hers["goblin"].art_name() == "sash_4", "both stand there, each a band of his own")
	var had: int = g.loot.purses[0].memory
	mine["goblin"].last_hit_by = g.players[0]
	mine["goblin"].take_hit(5000.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(3)
	_check(r.out == [hers] and g.foes.packs.has(hers["pack"].id) and is_instance_valid(hers["goblin"]) and not hers["goblin"].dead and g.loot.purses[0].memory == had + ceili(mine["memory"] * 1.25) + 40, "one beaten, his Memory is back and the other still stands")
	var hp: float = hers["goblin"].hp
	hers["goblin"].last_hit_by = g.players[0]
	hers["goblin"].take_hit(5000.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(3)
	_check(hp > 0.0 and r.out.is_empty() and g.levels.markers.size() == 1 and int(g.levels.markers[0]["memory"]) == 50, "then the other: his lies there for Darren")
	await _end(g)


func _kept() -> void:
	var g = _game()
	await _frames(5)
	g.foes.on = false
	var r = g.rival
	var at := _open(g)
	_fall(g, 0, at)
	g.levels.markers[0]["rune"] = "hook"
	var save: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(save)
	await _frames(5)
	g.foes.on = false
	r = g.rival
	_check(g.levels.markers.size() == 1 and g.levels.markers[0].get("rune") == "hook" and g.levels.markers[0].get("who") == "Darren", "a world keeps whose it is and what it would teach")
	r._smell()
	r.out[0]["wait"] = 0.0
	await _frames(300)
	var row: Dictionary = r.out[0]
	var before := [row["name"], row["state"], (row["at"] as Vector2).round()]
	save = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(save)
	r = g.rival
	_check(r.out.size() == 1 and [r.out[0]["name"], r.out[0]["state"]] == before.slice(0, 2) and r.out[0]["at"].distance_to(before[2]) < 40.0 and r.out[0]["way"].size() > 3, "and who is on his way for it (%s)" % str(before))
	row = r.out[0]
	await _until(func(): return row["state"] == "keep", 500.0)
	save = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(save)
	r = g.rival
	_check(r.out.size() == 1 and r.out[0]["state"] == "keep" and r.out[0]["memory"] == 40 and r.out[0]["rune"] == "hook" and g.levels.markers.is_empty(), "and who has it")
	await _end(g)


## Once the goblins have split, only a band that is no friend of yours sends one.
func _split() -> void:
	var g = _game({"seed": WORLD, "land": WorldGen.GEN, "form": WorldGen.NEWEST, "lay": 0, "crown": {"beaten": 1, "gate": true, "twice": true}})
	await _frames(10)
	var r = g.rival
	var at := _open(g)
	g.split.feels = {"brute": 6, "shaman": 6}
	await _frames(120)
	_fall(g, 0, at)
	r._smell()
	_check(r.out.size() == 1, "with both gangs your friends there is still somebody")
	if r.out.size() == 1:
		var near: Array = g.foes.plan.filter(func(f): return Nav.middle_of(g.foes.nav.nearest_free(Nav.tile_of((f["home"] as Vector2) * TILE), 6)).distance_to(r.out[0]["camp"]) < 2.0 and str(f["what"]) == "goblins")
		_check(not near.is_empty() and near.all(func(f): return str(f.get("side", "")) != "trade" and str(f.get("mood", "hostile")) == "hostile"), "  of those who care for nobody, never a friend or a trader")
	await _end(g)
