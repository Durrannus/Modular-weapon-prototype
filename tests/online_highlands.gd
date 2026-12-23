extends SceneTree
## Two copies of the game in the same Highlands world over the network, each with a pretend player who walks, digs, fells,
## gathers, fights with all four weapons and opens chests. Proves that the two games stay the same (see tests/online_highlands.sh):
##   godot --headless --path . -s tests/online_highlands.gd -- net=host port=24611 minutes=10
##   godot --headless --path . -s tests/online_highlands.gd -- net=join port=24611 minutes=10
## Extras:  world=/file.json   the host's world (a save); without it a new one, seed=424242
##          char=/file.json    this copy's character (a save); without it a new one
##          minutes=10         how long to play (game time)
##          dump=/file         every checksum and what went into it
##          state=/file        everything the game holds, three times a second (tests/online_state.gd), to find a difference
##          drop=0.2 lag=40 slow=8   as in tests/online_cave.gd
## Each pretend player only touches its own computer's controls; it is moved to far-off places by a test command, which
## goes to both computers like any other (`test_go`).

const Session := preload("res://scripts/net/session.gd")
const Net := preload("res://scripts/net/net.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const State := preload("res://tests/online_state.gd")
const TILE := 32.0
const KEEP := {"sword": [22.0, 40.0], "hammer": [22.0, 42.0], "bow": [120.0, 190.0], "staff": [100.0, 170.0]}

var session
var g
var me := 0
var role := "host"
var port := 24611
var minutes := 10.0
var slow := 0
var seed_ := 424242
var world_file := ""
var char_file := ""
var state
var wait_frames := 0
var linger := -1
var result_ok := false
var started := 0
var rng := RandomNumberGenerator.new()
var done := {}                 # what this pretend player did: name -> how often
var over := false


func _initialize() -> void:
	var dump_path := ""
	var drop := 0.0
	var lag := 0
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"net": role = v
			"port": port = int(v)
			"minutes": minutes = float(v)
			"slow": slow = int(v)
			"seed": seed_ = int(v)
			"world": world_file = v
			"char": char_file = v
			"dump": dump_path = v
			"state": state = State.new(v)
			"drop": drop = float(v)
			"lag": lag = int(v)
	me = 0 if role == "host" else 1
	session = Session.new()
	session.port = port
	session.use_router = false
	session.test_drop = drop
	session.test_lag = lag
	session.character = _read(char_file) if char_file != "" else {"id": "character_%d" % (me + 1), "name": "Tester %d" % (me + 1)}
	root.add_child(session)
	Net.session = session
	if dump_path != "":
		session.dump = FileAccess.open(dump_path, FileAccess.WRITE)
	session.start_game.connect(_make_game)
	session.ended.connect(func(reason):
		if linger < 0:
			print("FAIL: the session ended early: %s" % reason)
			quit(1))
	physics_frame.connect(_lobby)


func _read(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		print("FAIL: could not read %s" % path)
		quit(1)
		return {}
	return d


func _lobby() -> void:
	if slow > 0:
		OS.delay_msec(slow)
	if linger >= 0:
		if Time.get_ticks_msec() >= linger:
			quit(0 if result_ok else 1)
		return
	if session.playing:
		return
	if session.peer == null and session.error == "":
		if role == "host":
			session.host()
		else:
			session.join("127.0.0.1")
	if session.error != "":
		print("FAIL: %s" % session.error)
		quit(1)
		return
	if role == "host" and session.linked and not session.their_character.is_empty():
		wait_frames += 1
		if wait_frames == 60:
			print("[%s] ping %.1f ms, delay %d ticks" % [role, session.ping_ms, session.pick_delay()])
			var w := _read(world_file) if world_file != "" else {"id": "world_1", "name": "Trial", "seed": seed_, "unsaved": true}
			session.start("highlands", w)


func _make_game(_mode: String) -> void:
	started = Time.get_ticks_msec()
	g = load("res://scripts/highlands/highlands.gd").new()
	g.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	g.world_save = session.payload["world"]
	g.characters = session.payload["characters"]
	g.test_commands = true
	root.add_child(g)
	session.attach(g)
	session.local = PlayerInput.make("script")
	session.local.tools = true
	session.local.using_pad = me == 1       # player one plays with the mouse, player two on a controller
	rng.seed = 100 + me
	print("[%s] playing as player %d in world %d, delay %d ticks, %.1f s to open" % [role, me + 1, g.world_seed, session.delay, float(Time.get_ticks_msec() - started) / 1000.0])
	started = Time.get_ticks_msec()
	session.sampling.connect(_watch)
	_life()


func _watch() -> void:
	if over:
		return
	if state != null and session.tick % 20 == 0:
		state.take(session.tick, g)
	if session.desynced and state == null:
		over = true
		_report(false)
		return
	if session.tick >= int(minutes * 3600.0):
		over = true
		_report(true)


# --- The pretend player ---------------------------------------------------------------

func _count(what: String, n := 1) -> void:
	done[what] = int(done.get(what, 0)) + n


## The next tick, with nothing pressed yet.
func _step() -> void:
	await session.sampling
	var l = session.local
	l.move = Vector2.ZERO
	l.stick_aim = Vector2.ZERO
	l.attack_held = false
	l.attack_pressed = false
	l.dash_pressed = false
	l.interact_pressed = false
	l.reload_pressed = false
	l.ability_held = [false, false, false]
	l.ability_pressed = [false, false, false]
	l.tool_next_pressed = false
	l.tool_prev_pressed = false
	l.weapon_pressed = false
	l.back_pressed = false
	l.slot_pick = -1
	# (A press beside the door by the cave opens the forge: whoever did not mean to go there leaves it again.)
	if g.build_menu.is_open and not over and session.tick % 40 == 0:
		_count("left the forge")
		g.build_menu._really_close()


func _me():
	return g.players[me]


func _aim(at: Vector2) -> void:
	var to: Vector2 = at - _me().global_position
	session.local.aim_offset = to
	if me == 1:
		session.local.stick_aim = to.normalized()


## A card or somebody speaking, and falling: nothing else until it is over.
func _busy() -> bool:
	if g.ui.busy():
		if session.tick % 40 == me * 20:
			session.local.attack_pressed = true
		return true
	return _me().is_down or _me().frozen


func _rest(ticks: int) -> void:
	for k in ticks:
		await _step()
		if _busy():
			pass


func _walk_to(to: Vector2, near := 10.0, limit := 900) -> bool:
	var way: PackedVector2Array = g.foes.nav.path(_me().global_position, to)
	if way.is_empty():
		return false
	way.append(to)
	var k := 1
	var best := INF
	var since := 0
	var ticks := 0
	while not over and ticks < limit:
		await _step()
		ticks += 1
		if _busy():
			continue
		var at: Vector2 = _me().global_position
		if at.distance_to(to) <= near:
			return true
		while k < way.size() - 1 and at.distance_to(way[k]) < 12.0:
			k += 1
		if at.distance_to(to) < best - 4.0:
			best = at.distance_to(to)
			since = 0
		since += 1
		if since % 150 > 125:
			session.local.move = (way[k] - at).normalized().orthogonal() * (1.0 if since % 300 > 150 else -1.0)
			continue
		if since % 150 == 0:
			way = g.foes.nav.path(at, to)
			if way.is_empty():
				return false
			way.append(to)
			k = 1
		if since > 500:
			return false
		session.local.move = (way[k] - at).normalized()
		_aim(way[k])
		if rng.randf() < 0.004:
			session.local.dash_pressed = true
	return false


## Moves this player (a test command, on both computers on the same tick).
func _go(at: Vector2) -> void:
	Net.command(["test_go", at.x, at.y])
	await _rest(30)


func _tool(id: String) -> bool:
	for k in 12:
		if g.tools.tool_of(me) == id:
			return true
		await _step()
		if _busy():
			continue
		if me == 0:
			session.local.slot_pick = 1 + ["pickaxe", "axe", "mallet"].find(id)
		else:
			session.local.tool_next_pressed = k % 2 == 0
		await _rest(8)
	return g.tools.tool_of(me) == id


func _weapon() -> void:
	for k in 6:
		if g.tools.weapon_in_hand(me):
			return
		await _step()
		if me == 0:
			session.local.slot_pick = 0
		else:
			session.local.weapon_pressed = true
		await _rest(8)


func _work(at: Vector2, finished: Callable, limit := 900) -> bool:
	for k in limit:
		await _step()
		if over or finished.call():
			return finished.call()
		if _busy():
			continue
		_aim(at)
		session.local.attack_held = true
		session.local.attack_pressed = k % 60 == 0
	return false


func _face(kind: int, far := 45) -> Array:
	var m: LandMap = g.map
	var nav = g.foes.nav
	var from: Vector2 = _me().global_position
	var c := Nav.tile_of(from)
	var found: Array = []
	for r in range(1, far):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if m.kind(t.x, t.y) != kind or m.fixed(t.x, t.y):
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					if nav.is_free(t + d) and nav.steps(from, Nav.middle_of(t + d)) >= 0:
						found.append([t, t + d])
						break
		if found.size() >= 4:
			break
	return found[rng.randi() % found.size()] if not found.is_empty() else []


func _mine(kind: int, name: String) -> void:
	var f := _face(kind)
	if f.is_empty() or not await _walk_to(Nav.middle_of(f[1]), 6.0) or not await _tool("pickaxe"):
		return
	var tile: Vector2i = f[0]
	if await _work(Nav.middle_of(tile), func(): return g.map.kind(tile.x, tile.y) != kind):
		_count("mined " + name)


func _fell() -> void:
	var from: Vector2 = _me().global_position
	var picks: Array = []
	for t in g.map.things:
		if Tools.thing_class(t) == "pine":
			var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
			if foot.distance_to(from) < 40.0 * TILE:
				picks.append([foot.distance_squared_to(from), t, foot])
	picks.sort_custom(func(a, b): return a[0] < b[0])
	for pk in picks.slice(me * 2, me * 2 + 4):
		for d: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var s := Nav.tile_of(pk[2]) + d
			if g.foes.nav.is_free(s) and g.foes.nav.steps(from, Nav.middle_of(s)) >= 0:
				if await _walk_to(Nav.middle_of(s), 6.0) and await _tool("axe"):
					if await _work(pk[2] - Vector2(0, 8), func(): return not g.map.things.has(pk[1])):
						_count("trees felled")
				return


## The nearest thing in reach that this player would use is this chest: then the button opens it.
func _chest() -> void:
	var from: Vector2 = _me().global_position
	var best := -1
	var best_d := INF
	for k in g.loot.chests.size():
		var c: Dictionary = g.loot.chests[k]
		if int(c["state"]) != 0 or bool(c["veiled"]) or bool(c["gone"]) or bool(c["store"]) or tried.has(k):
			continue
		var d: float = from.distance_to(c["plan"]["foot"] * 2.0)
		if d < best_d:
			best_d = d
			best = k
	if best < 0:
		return
	tried[best] = true
	var foot: Vector2 = g.loot.chests[best]["plan"]["foot"] * 2.0
	var stand := Vector2.INF
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, -1)]:
		var s := Nav.tile_of(foot - Vector2(0, 4)) + d
		if g.foes.nav.is_free(s):
			stand = Nav.middle_of(s)
			break
	if stand == Vector2.INF:
		return
	if best_d > 30.0 * TILE:
		await _go(_near(stand, 7))
	if not await _walk_to(stand, 10.0):
		return
	for k in 40:
		await _step()
		if _busy():
			continue
		if int(g.loot.chests[best]["state"]) != 0:
			_count("chests opened")
			await _rest(60)
			return
		session.local.interact_pressed = k % 10 == 0

var tried := {}


func _near(home: Vector2, tiles: int) -> Vector2:
	var nav = g.foes.nav
	var c := Nav.tile_of(home)
	for r in range(tiles, tiles + 6):
		for k in 16:
			var a := float(k) * TAU / 16.0 + rng.randf() * 0.2
			var t := c + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			if nav.is_free(t):
				var s: int = nav.steps(Nav.middle_of(t), home)
				if s >= 0 and s <= r * 2:
					return Nav.middle_of(t)
	return home


func _gather() -> void:
	var from: Vector2 = _me().global_position
	var best = null
	var best_d := 30.0 * TILE
	for t in g.map.things:
		if str(t["n"]).begins_with("heather"):
			var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
			if foot.distance_to(from) < best_d and not g.map.is_picked(int(t["x"]), int(t["y"])):
				best_d = foot.distance_to(from)
				best = [t, foot]
	if best == null:
		return
	if await _walk_to(best[1] + Vector2(0, 14), 12.0):
		await _tool("mallet")
		if await _work(best[1] - Vector2(0, 4), func(): return g.map.is_picked(int(best[0]["x"]), int(best[0]["y"])), 200):
			_count("plants gathered")


func _fight(kinds: Array, weapon: String, with_friend: bool) -> void:
	var best := -1
	var best_d := INF
	# (Together: both pick the group nearest the cave. Apart: the second player's is the next one out.)
	var picks: Array = []
	for i in g.foes.plan.size():
		var e: Dictionary = g.foes.plan[i]
		if not str(e["what"]) in kinds or e.has("room") or g.foes.quiet.has(i) or (g.foes.fallen.get(i, {}) as Dictionary).size() >= (e["members"] as Array).size() or fought.has(i):
			continue
		picks.append([((e["home"] as Vector2) * TILE).distance_to(g.map.spawn * TILE), i])
	picks.sort_custom(func(a, b): return a[0] < b[0])
	if picks.is_empty():
		return
	best = picks[mini(0 if with_friend else me, picks.size() - 1)][1]
	fought[best] = true
	var home: Vector2 = (g.foes.plan[best]["home"] as Vector2) * TILE
	await _go(_near(home, 9 + me))
	for k in 5:
		if str(g.builds[me].weapon()) == weapon:
			break
		Net.command(["weapon"])
		await _rest(20)
	await _weapon()
	_count("fights")
	var t := 0
	var way := PackedVector2Array()
	var dodge := 0
	var keep: Array = KEEP[weapon]
	while not over and t < 60 * 50:
		await _step()
		t += 1
		if _busy():
			if _me().is_down:
				_count("falls")
				await _rest(200)
				return
			continue
		var at: Vector2 = _me().global_position
		var target = null
		var near := 700.0
		for e in g.foes.all():
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(at) < near:
				near = e.global_position.distance_to(at)
				target = e
		if target == null:
			if t > 300:
				break
			continue
		var to: Vector2 = target.global_position - at
		_aim(target.global_position)
		if to.length() > keep[1]:
			if t % 30 == 0 or way.is_empty():
				way = g.foes.nav.path(at, target.global_position)
			while way.size() > 1 and at.distance_to(way[0]) < 14.0:
				way.remove_at(0)
			session.local.move = (way[0] - at).normalized() if not way.is_empty() else to.normalized()
		elif to.length() < keep[0]:
			session.local.move = -to.normalized() * 0.8
		else:
			session.local.move = to.normalized().orthogonal() * 0.35
		dodge -= 1
		var mode = target.get("mode")
		if dodge <= 0 and near < 80.0 and str(mode) in ["windup", "crouch", "lunge", "swing", "charge"] and rng.randf() < 0.3:
			session.local.dash_pressed = true
			session.local.move = -to.normalized().rotated(0.6)
			dodge = 60
		if to.length() < keep[1] + 40.0:
			session.local.attack_held = t % 8 < 3
			session.local.attack_pressed = t % 8 == 0
		for b in 3:
			var beat := (t + b * 90 + me * 37) % 270
			session.local.ability_pressed[b] = beat == 60
			session.local.ability_held[b] = beat >= 60 and beat < 130
	if not over:
		_count("fights won")

var fought := {}


## Something is said to this player alone: they stand still for it and put it away, and the other one is never held.
func _said() -> void:
	if g.ui.busy():
		return
	Net.command(["test_say"])
	var seen := false
	for k in 240:
		await _step()
		if g.ui.busy() and g.ui.whose == me:
			seen = true
			if not _me().frozen or g.players[1 - me].frozen and str(g.players[1 - me].carried) == "" and not g.is_forging(1 - me):
				print("FAIL: a line said to player %d holds %s" % [me + 1, "nobody" if not _me().frozen else "the other one too"])
				over = true
				_report(false)
				return
			session.local.attack_pressed = k % 20 == 0
		elif seen:
			_count("lines put away")
			return
	print("FAIL: the line said to player %d never went (up %s, to %d; a screen open here: %s; line %d of %d, %d letters)" % [me + 1, g.ui.busy(), g.ui.whose, _screen_names(), g.ui.line_i, g.ui.lines.size(), int(g.ui.typed)])
	over = true
	_report(false)


## Which screens are open on this computer, by name (for a complaint that says why).
func _screen_names() -> String:
	var out: Array = []
	for name in ["build_menu", "pause_menu", "packs", "charts", "hall", "stations", "folk", "homes", "room", "pages", "waystones", "loot"]:
		var it = g.get(name)
		if it == null:
			continue
		for part in [it] + ["screen", "shop", "menu"].map(func(k): return it.get(k)).filter(func(x): return x is Object):
			var open = part.get("is_open")
			if (open is bool and open) or (open is Callable and part.has_method("is_open") and part.is_open()):
				out.append(name)
	return ", ".join(out) if not out.is_empty() else ("something" if session.menu_open() else "none")


## A round of everything, again and again, at each player's own moments.
func _life() -> void:
	await _rest(30 + me * 25)
	var weapons := ["sword", "bow", "hammer", "staff"]
	var turn := me
	while not over:
		await _mine(LandMap.ROCK, "rock")
		await _said()
		await _fell()
		await _chest()
		await _fight(["goblins", "hounds"], weapons[turn % 4], turn % 2 == 0)
		await _gather()
		await _mine(LandMap.TIN, "tin")
		await _chest()
		await _fight(["creatures", "wildlife", "hounds"], weapons[(turn + 1) % 4], false)
		await _mine(LandMap.COPPER, "copper")
		if turn % 2 == 1:
			await _go(g.map.spawn * TILE + Vector2(me * 40.0, 0))
		turn += 1
		_count("rounds")


func _report(ok: bool) -> void:
	if session.desynced:
		print("FAIL: the two games went out of sync")
		ok = false
	var hp: Array = g.players.map(func(p): return roundi(p.hp))
	print("[%s] did: %s" % [role, ", ".join(done.keys().map(func(k): return "%s %d" % [k, done[k]]))])
	print("[%s] %s at tick %d (waited on %d frames, %.0f s on the clock), health %s, last checksum %d" % [role, "ok" if ok else "FAILED", session.tick, session.waits, float(Time.get_ticks_msec() - started) / 1000.0, hp, int(session._hashes.get(session._last_hash_tick, 0))])
	result_ok = ok
	linger = Time.get_ticks_msec() + 2500
