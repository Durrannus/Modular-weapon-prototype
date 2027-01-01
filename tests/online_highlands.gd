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
##          screens            each pretend player opens every screen again and again and presses whatever comes to hand
##          room               the forge room switched on in both (it is off since version 163): with screens, down and up again
##          delver             two Delvers: ore cracked and mined, Memory sent home, a Field Anvil each, Ore Knowledge picked
##          events             rockslides come down in front of them and are dug through, embers fall and are picked up
##          roles              every perk of the role trees, two trees each at a time: fights, a friend got back up, a Hearth
##          hints              the hints for a new player: both at their first tin and copper, and Pip's word on bronze
##          places             plants picked, both in and out of the Hound Den by its mouth, the blood altar's three waves
##          den                the Hound Den's maze: the leader's two strikes and its lair, the ice, the packed snow, his things
##          boss=rattlecrown,wyrm   both fight these, from the first word to the hoard, with a fall and a called-off fight
##          oldfx              the rune effects of before 179 on this copy (`join:oldfx`): pictures, so the two stay the same
##          drop=0.2 lag=40 slow=8   as in tests/online_cave.gd
## Each pretend player only touches its own computer's controls; it is moved to far-off places by a test command, which
## goes to both computers like any other (`test_go`).

const Session := preload("res://scripts/net/session.gd")
const Rumble := preload("res://scripts/rumble.gd")
const Net := preload("res://scripts/net/net.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const State := preload("res://tests/online_state.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const TreesWait := preload("res://scripts/highlands/trees_wait.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Sounds := preload("res://scripts/sounds.gd")
const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")
const WildPlants := preload("res://scripts/highlands/wild_plants.gd")
const FxNew := preload("res://scripts/fx/fx_new.gd")
const TILE := 32.0
const KEEP := {"sword": [22.0, 40.0], "hammer": [22.0, 42.0], "bow": [120.0, 190.0], "staff": [100.0, 170.0]}

## Player two's controller: the check presses it, and it rumbles for what player two does, here only (rumble.gd).
class Held extends "res://scripts/player_input.gd":
	func _init() -> void:
		kind = "pad"
	func poll() -> void:
		pass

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
var screens := false            # the player who lives on the screens (`_screens`)
var delver = false              # two Delvers, with every perk of the tree (`_delve`)
var bosses: Array = []          # these fights, one after the other (`_bosses`): rattlecrown, wyrm
var with_roles := false         # the role trees (`_roles`)
var with_smoke := false         # a new world's blank map, and the smith on the smoke (`_smoke`)
var with_hints := false         # the three hints for a new player (`_hints`)
var with_den := false           # everything there is to do in the Hound Den (`_maze`)
var with_places := false        # the plants, the Den and the blood altar (`_places`)
var with_events := false        # the land's events, one after the other (`_events`)
var bedroom := Vector2i(-1, -1) # the room with two beds (`_bedroom`): its corner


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
			"screens": screens = true
			"delver": delver = true
			"boss": bosses = Array(v.split(","))
			"events": with_events = true
			"places": with_places = true
			"den": with_den = true
			"roles": with_roles = true
			"hints": with_hints = true
			"smoke": with_smoke = true
			"room": ForgeRoom.ON = 1.0            # (the forge room, off since version 163: both copies switch it on)
			"oldfx": FxNew.on = false              # (today's rune effects on this one: pictures, so the two stay the same)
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
	# (Whoever is done first goes. The other's game would go on alone in this test, its shared tick standing still, and a save
	# of that has nothing to be compared with. The game itself saves once and goes back to "Play online": boot.gd `_on_dropped`.
	# A friend lost before this copy is done is a fault.)
	session.dropped.connect(func(reason):
		session.dump = null
		if linger < 0:
			print("FAIL: the friend was lost before the end: %s" % reason)
			quit(1))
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
			if (screens or with_hints) and world_file == "":
				# (Everybody who has a screen is at home: Pip and his shop, the smith's reforging, three lit waystones.)
				w = {"id": "world_1", "name": "Screens", "seed": seed_, "land": WorldGen.GEN, "stations": 2,
					"folk": {"pip": 3, "room": -1, "kept_open": true, "stones": ["quarry", "watchpost", "scrapyard"], "found": ["watch"]},
					"errands": {"tongs": "given", "sold": 0, "sewn": false, "told": []}}
			session.start("highlands", w)


func _make_game(_mode: String) -> void:
	started = Time.get_ticks_msec()
	g = load("res://scripts/highlands/highlands.gd").new()
	g.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	g.world_save = session.payload["world"]
	g.characters = session.payload["characters"]
	g.test_hook = _ordered
	root.add_child(g)
	session.attach(g)
	session.local = PlayerInput.make("script") if me == 0 else Held.new()
	Rumble.told = []
	session.local.tools = true
	session.local.using_pad = me == 1       # player one plays with the mouse, player two on a controller
	rng.seed = 100 + me
	print("[%s] playing as player %d in world %d, delay %d ticks, %.1f s to open" % [role, me + 1, g.world_seed, session.delay, float(Time.get_ticks_msec() - started) / 1000.0])
	started = Time.get_ticks_msec()
	session.sampling.connect(_watch)
	if with_events:
		_events()
	elif with_den:
		_maze()
	elif with_places:
		_places()
	elif with_roles:
		_roles()
	elif with_hints:
		_hints()
	elif with_smoke:
		_smoke()
	elif not bosses.is_empty():
		_bosses()
	elif delver:
		_delve()
	elif screens:
		_screens()
	else:
		_life()


func _watch() -> void:
	if over:
		return
	_listen()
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
	l.interact_held = false
	l.dash_held = false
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
	# (And any other screen that a stray press opened: whoever has one open stands still.)
	if not screens and not fiddling and not over and session.tick % 120 == 0:
		var now := _open_now()
		if not now.is_empty() and now[1] != null:
			_count("shut by itself: " + str(now[0]))
			_key(now[1], KEY_ESCAPE)

var fiddling := false


func _me():
	return g.players[me]


var heard := {}                 # the recorded sounds this copy played: name -> how often (it plays only what its own player hears)
var _ringing := {}
var _off := 0                   # ticks on end it has listened from somewhere else than its own player's place
var _off_most := 0


## Whether this copy hears with its own player's ears, and what it has played (scripts/sounds.gd).
func _listen() -> void:
	var who = g.room.doubles.get(me, g.players[me]) if g.room != null else g.players[me]
	if is_instance_valid(who):
		_off = 0 if Sounds.ears.size() == 1 and (Sounds.ears[0] as Vector2).distance_to(who.global_position) < 2.0 * TILE else _off + 1
		_off_most = maxi(_off_most, _off)
	var now := {}
	for crowd in Sounds._on:
		for p in Sounds._on[crowd]:
			if is_instance_valid(p):
				now[p.get_instance_id()] = true
				if not _ringing.has(p.get_instance_id()):
					var name := str(p.get_meta("sound", "?"))
					heard[name] = int(heard.get(name, 0)) + 1
	_ringing = now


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
	var furthest := 1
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
			since = 0 if k > furthest else since       # (further along, though a winding way may lead off for a while)
			furthest = maxi(k, furthest)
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
			furthest = way.size()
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


## Whoever went down to the forge's room by a press beside its door comes up again.
func _up() -> void:
	if over or not g.room.doubles.has(me):
		return
	_count("up from the room again")
	await _walk_below(g.room.spots[3]["at"] + Vector2(0, 10))
	for k in 40:
		await _step()
		session.local.interact_pressed = k == 2


func _tool(id: String) -> bool:
	await _up()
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
	await _up()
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
			if not screens:
				await _empty()
			return
		session.local.interact_pressed = k % 10 == 0

var tried := {}


## Everything out of the chest that is open, and the chest shut (whoever has a screen open walks nowhere).
func _empty() -> void:
	for code in [KEY_Q, KEY_ESCAPE, KEY_ESCAPE, KEY_ESCAPE]:
		if g.packs.is_open(me):
			_key(g.packs, code)
			await _rest(16)
	if g.packs.is_open(me):
		_count("the chest did not shut")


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
		if not seen and g.ui.busy() and g.ui.whose == 1 - me:
			_count("the other one was spoken to first")
			return
		if g.ui.busy() and g.ui.whose == me:
			seen = true
			# (The other one may be held by something of their own: a boss's fist, the forge, its room, a journey.)
			var o := 1 - me
			var own: bool = str(g.players[o].carried) != "" or g.is_forging(o) or g.room.holds(o) or g.folk.travelling(o)
			if not _me().frozen or g.players[o].frozen and not own:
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
	for name in ["build_menu", "pause_menu", "packs", "charts", "hall"]:
		var it = g.get(name)
		var open = it.get("is_open") if it != null else null
		if (open is bool and open) or (it != null and it.has_method("is_open") and (it.is_open(me) if it == g.packs else it.is_open())):
			out.append(name)
	for row in [["the shop", g.folk.shop], ["the waystones", g.waystones.screen], ["a station", g.stations.screen], ["the smith", g.errands.smith.screen]]:
		if row[1] != null and row[1].is_open:
			out.append(row[0])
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


# --- The player who lives on the screens (version 154) ------------------------------------

const KEYS := [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
const Accessories := preload("res://scripts/highlands/accessories.gd")
const GIFTS := {"coins": 400, "potion": 3, "tin_ore": 40, "copper_ore": 40, "wood": 60, "stone": 60, "tin_bar": 30, "copper_bar": 30, "bronze_bar": 20,
	"scrap_helm": 1, "scrap_mail": 1, "scrap_boots": 1, "chest": 1, "memory": 60, "blank_stone": 1, "hide_small": 3, "hide_large": 2, "gut": 2}
const PARTS := ["cliffbone_grip~common~tin~-8", "recurve~rare~bronze~3", "dagger~common~tin~2", "sledge~common~copper~5"]
var pressed_on := {}           # screen -> how many presses that ask something


func _key(screen, code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	screen._input(e)


## What is open on this computer now: [its name, the screen] ([] nothing).
func _open_now() -> Array:
	if g.packs.is_open(me):
		return ["chest" if g.packs.in_chest(me) else "inventory", g.packs]
	for row in [["station", g.stations.screen], ["smith", g.errands.smith.screen], ["shop", g.folk.shop], ["waystones", g.waystones.screen], ["forge", g.hall]]:
		if row[1].is_open:
			return row
	return ["weapons", null] if g.build_menu.is_open else []


const ASKS := {"inventory": [KEY_E, KEY_E, KEY_E, KEY_Q, KEY_R, KEY_C, KEY_G, KEY_5, KEY_6, KEY_7], "chest": [KEY_E, KEY_E, KEY_E, KEY_Q],
	"station": [KEY_E, KEY_C], "smith": [KEY_E, KEY_C], "shop": [KEY_E, KEY_E, KEY_E, KEY_Q, KEY_T], "waystones": [KEY_E], "forge": [KEY_E, KEY_E, KEY_E, KEY_R, KEY_BACKSPACE]}


## So many ticks on whatever screen is open: the cursor goes anywhere, and what asks something is pressed as it comes.
## One screen may lead to the next. Then it is all shut.
func _fiddle(ticks: int) -> bool:
	fiddling = true
	var seen: bool = await _fiddled(ticks)
	fiddling = false
	return seen


func _fiddled(ticks: int) -> bool:
	var seen := {}
	var quiet := 0
	for t in ticks:
		await _step()
		if over:
			return true
		var now := _open_now()
		if now.is_empty():
			quiet += 1
			if quiet > 45:
				break
			if g.ui.busy() and g.ui.whose in [-1, me]:
				quiet = 0
				session.local.attack_pressed = t % 20 == 0
			continue
		quiet = 0
		var name := str(now[0])
		if not seen.has(name):
			seen[name] = true
			_count("opened: " + name)
		if t % 5 != 0:
			continue
		if name == "weapons":
			_forge_press()
		elif rng.randf() < 0.55:
			_key(now[1], KEYS[rng.randi() % KEYS.size()])
		else:
			_key(now[1], ASKS[name][rng.randi() % (ASKS[name] as Array).size()])
			pressed_on[name] = int(pressed_on.get(name, 0)) + 1
	for k in 20:
		var now := _open_now()
		if now.is_empty():
			break
		if now[1] == null:
			g.build_menu._really_close()
		else:
			_key(now[1], KEY_ESCAPE)
		await _rest(14)
	return not seen.is_empty()


## The forge of weapons and runes: a part, a rune or another weapon, as its trays would put it in.
func _forge_press() -> void:
	var b = g.draft
	var owned: Array = g.owned[me] if g.owned[me] is Array else []
	if owned.is_empty() or g.build_menu.finishing >= 0.0:
		return
	pressed_on["weapons"] = int(pressed_on.get("weapons", 0)) + 1
	var id := str(owned[rng.randi() % owned.size()])
	if rng.randf() < 0.15:
		b.take(SwingBuild.WEAPON_ORDER[rng.randi() % 4])
	elif SwingBuild.FITTINGS.has(id):
		if SwingBuild.fits(id, b.weapon()) and b.slot_count() > 0 and not id in b.line:
			b.set_slot(rng.randi() % b.slot_count(), id)
	else:
		# (A part of another weapon, or of another place on it, changes nothing.)
		b.set_blade(id)
		b.set_grip(id)
		b.set_pommel(id)


## Up to a thing of the land that can be used, by its words, and the button: true if a screen came of it.
func _visit(text: String, ticks := 260) -> void:
	for it in g.interactables:
		if not str(it["text"]).begins_with(text) or not bool(it["can"].call(me)):
			continue
		var at: Vector2 = it["at"]
		var best := Vector2.INF
		for y in range(-2, 3):
			for x in range(-2, 3):
				var s := Nav.tile_of(at) + Vector2i(x, y)
				if g.foes.nav.is_free(s) and Nav.middle_of(s).distance_to(at) < float(it["radius"]) - 6.0 and Nav.middle_of(s).distance_to(at) < best.distance_to(at):
					best = Nav.middle_of(s)
		if best == Vector2.INF:
			continue
		await _go(best)
		for k in 30:
			await _step()
			if not _open_now().is_empty() or g.ui.busy() or g.room.holds(me):
				break
			session.local.interact_pressed = k % 15 == 0
		if g.room.holds(me):
			await _below()
		elif not await _fiddle(ticks):
			_count("nothing opened at: " + text)
		return

## Down in the forge room: over to one of its things, the button, whatever opens, and up the stairs again.
func _below() -> void:
	await _rest(30)
	_count("down in the room")
	for turn in 3:
		if not g.room.doubles.has(me):
			return
		var spot: Dictionary = g.room.spots[[0, 1, 2][(turn + me + rounds) % 3]]
		if not await _walk_below(spot["at"] + Vector2(0, 14)):
			_count("lost in the room")
		for k in 16:
			await _step()
			if not _open_now().is_empty():
				break
			session.local.interact_pressed = k == 2
		await _fiddle(400)
	if g.room.doubles.has(me):
		await _walk_below(g.room.spots[3]["at"] + Vector2(0, 10))
		for k in 40:
			await _step()
			session.local.interact_pressed = k == 2
		if g.room.holds(me):
			_count("did not come up")

var rounds := 0


## Round the anvil and the braziers: along the free floor below them, and then up.
func _walk_below(to: Vector2) -> bool:
	var row := 11.6 * TILE
	for way in [Vector2(-1.0, row), Vector2(to.x, row), to]:
		for k in 260:
			await _step()
			if over or not g.room.doubles.has(me):
				return false
			var at: Vector2 = g.room.doubles[me].global_position
			var there := Vector2(at.x if way.x < 0.0 else way.x, way.y)
			if at.distance_to(there) < 9.0:
				break
			session.local.move = (there - at).normalized()
	return g.room.doubles[me].global_position.distance_to(to) < 24.0


## A wall with a door in it, a floor, lights and furniture, each player their own (tiles from a corner nothing stands on),
## the door opened and shut, and then the Builder's Tool taking some of it down again.
const PLAN := [["wall_wood", 0, 0], ["wall_stone", 2, 0], ["wall_stone", 3, 0], ["door_wood", 1, 0], ["floor_plank", 1, 1],
	["floor_stone", 2, 1], ["wall_torch", 2, 0], ["tin_lantern", 3, 1], ["chair", 0, 1], ["table", 1, 3], ["bedroll", 3, 2],
	["workbench", 5, 1], ["bed", 5, 2], ["wall_torch", 0, 2], ["tin_lantern", 4, 0]]

func _build(corner := LandMap.NOWHERE) -> void:
	for k in 400 if corner == LandMap.NOWHERE else 0:
		var c := Vector2i(g.map.spawn) + Vector2i(-12 + (k + me * 57) % 24, 4 + ((k + me * 57) / 24) % 16)
		if range(24).all(func(n): return g.homes.why_not("wall_wood", c + Vector2i(n % 6, n / 6)) == ""):
			corner = c
			break
	if corner == LandMap.NOWHERE:
		_count("nowhere to build")
		return
	Net.command(["test_empty"])
	var way := []
	for n in PLAN.size():
		var id := str(PLAN[n][0])
		var tile := corner + Vector2i(int(PLAN[n][1]), int(PLAN[n][2]))
		await _go((Vector2(corner) + Vector2(2.5, 2.5) + (Vector2(2, 1) if n > 9 else Vector2.ZERO)) * TILE)
		Net.command(["test_give", id, 1])
		Net.command(["test_bar", id, 4 + n % 4])
		await _rest(16)
		for k in 60:
			await _step()
			if _busy():
				continue
			session.local.slot_pick = 4 + n % 4 if k < 3 else -1
			_point(tile)
			session.local.attack_pressed = k % 20 == 12
			if k > 20 and g.tools.bag_of(me).count(id) == 0:
				break
		_count("placed " + id if g.tools.bag_of(me).count(id) == 0 else "not placed " + id)
	# Torches made on the go, from the inventory.
	Net.command(["test_give", "wood", 2])
	await _rest(10)
	if g.packs.open(me):
		await _rest(16)
		g.packs.make_torches(me)
		await _rest(16)
		_count("made torches" if g.tools.bag_of(me).count("wall_torch") >= 3 else "no torches made")
		g.packs.close(me)
		await _rest(6)
	await _visit_at(Vector2(corner) * TILE + Vector2(1.5, 1.2) * TILE)        # the door
	await _visit_at(Vector2(corner) * TILE + Vector2(5.5, 2.0) * TILE)        # the workbench
	await _fiddle(60)
	await _visit_at(Vector2(corner) * TILE + Vector2(3.5, 2.5) * TILE)        # the bedroll (no room to sleep in)
	if await _tool("mallet"):
		await _go((Vector2(corner) + Vector2(2.5, 2.5)) * TILE)
		for k in 160:
			await _step()
			if _busy():
				continue
			_point(corner + Vector2i(int(PLAN[k / 40][1]), int(PLAN[k / 40][2])))
			session.local.attack_held = true
			session.local.attack_pressed = k % 40 == 1


## Aims at a tile: the mouse on it, or the stick pushed as far as it is away.
func _point(tile: Vector2i) -> void:
	var to: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * TILE - _me().global_position
	session.local.aim_offset = to
	if me == 1:
		session.local.stick_aim = to.normalized() * clampf(0.6 + 0.35 * (to.length() / TILE - 1.0) / 2.0, 0.62, 1.0)


func _visit_at(at: Vector2) -> void:
	await _go(at)
	for k in 40:
		await _step()
		if not _busy():
			session.local.interact_pressed = k % 20 == 10


func _screens() -> void:
	await _rest(30 + me * 25)
	for id in Accessories.ITEMS.keys().slice(me * 5, me * 5 + 6):
		Net.command(["test_give", id, 1])
	while not over:
		if _busy():
			await _rest(10)
			continue
		for item in GIFTS:
			Net.command(["test_give", item, GIFTS[item]])
		Net.command(["test_give", Rarity.part_thing(PARTS[(rounds + me) % PARTS.size()]), 1])
		if rounds == me:
			Net.command(["test_give", "twice_thread" if me == 0 else "blank_stone", 1])
		await _rest(20)
		if g.packs.open(me):
			await _fiddle(300)
		await _rest(20)
		await _chest()
		await _fiddle(200)
		var turn := (rounds + me * 2) % 4
		await _visit(["Use the smelter", "Use the anvil", "Use the workbench", "Use the anvil"][turn], 200)
		await _visit("Use the forge")
		await _visit("Talk to Pip", 400)
		await _visit("Have the smith remake", 240)
		await _visit("The waystone", 160)
		await _build()
		rounds += 1
		_count("rounds")


# --- Two Delvers ------------------------------------------------------------------------------

## Every perk of the tree on both, again and again: ore dug (Vein Breaker's cracks, one player's and the other's), an
## anvil set up in the field and the other's screens opened at it, an ore picked there, and Memory sent home.
func _delve() -> void:
	await _rest(30 + me * 25)
	Net.command(["test_perks", ["ore_sense", "vein_breaker", "recall", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"]])
	await _rest(20)
	while not over:
		for k in 3:
			await _mine(LandMap.TIN if (rounds + me) % 2 == 0 else LandMap.COPPER, "ore")
		await _go(g.map.spawn * TILE + Vector2(me * 60.0 - 200.0 - 40.0 * (rounds % 3), 90.0))
		var why := ["?"]
		Net.act(g.stations, "make", me, ["field_anvil", -1], func(w): why[0] = str(w))
		for k in 60:
			await _step()
			if why[0] != "?":
				break
		_count("field anvil set up" if why[0] == "" else "no field anvil: " + why[0])
		await _visit("Work at the Field Anvil", 500)
		var ores: Array = g.delver.learnt[me]
		if not ores.is_empty():
			Net.act(g.hall, "do_for", me, ["ore", str(ores[rounds % ores.size()])])
			await _rest(20)
			_count("ore at work: " + str(g.delver.chosen[me]))
		# (Away from anything the button would use.)
		await _go(g.map.spawn * TILE + Vector2(me * 90.0 - 300.0, 200.0))
		Net.command(["test_give", "memory", 40])
		await _rest(15)
		var had: int = g.loot.purses[me].memory
		for k in 230:
			await _step()
			if _busy():
				break
			session.local.interact_pressed = k == 0
			session.local.interact_held = true
			if g.loot.purses[me].memory < had:
				_count("Memory sent home")
				break
		await _fight(["goblins", "hounds"], "sword" if me == 0 else "bow", false)
		rounds += 1
		_count("rounds")


# --- The role trees (after version 160) -----------------------------------------------------

## Round after round: two whole trees each (never the same two for both), a fight with them, then one of the two falls and
## the other gets them up, then both stand still until a Hearth would burn. A round has each weapon in turn.
func _roles() -> void:
	const TREE := ["warden", "striker", "mender", "delver"]
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(30)
	if TreesWait.ON > 0.5:
		await _journal()
	while not over:
		Net.command(["test_level", 15])
		await _rest(20)
		for k in 2:
			for id in Perks.TREE[TREE[(rounds + me + k) % 4]]:
				Net.act(g.hall, "do_for", me, ["learn", id])
				await _rest(4)
		await _rest(20)
		_count("perks learnt", (g.levels.perks[me] as Array).size())
		await _fight(["goblins", "hounds"], ["sword", "hammer", "bow", "staff"][(rounds + me) % 4], true)
		# Both to one place, and one of them falls.
		var here: Vector2 = Vector2(g.map.spawn) * TILE + Vector2(-60.0 + 34.0 * me, 90.0)
		await _go(here)
		for k in 60 * 60:            # (one fight can be over long before the other)
			if over or g.players[1 - me].global_position.distance_to(here) < 120.0:
				break
			await _step()
		await _rest(60)
		if me == rounds % 2:
			Net.command(["test_fall"])
		await _rest(20)
		if me != rounds % 2:
			for k in 200:
				if g.players[1 - me].is_down:
					break
				await _step()
			await _walk_to(g.players[1 - me].global_position, 34.0, 200)
			for k in 260:
				await _step()
				if not g.players[1 - me].is_down:
					_count("friends got up")
					break
				if me == 1 and rounds % 4 == 0:
					session.local.dash_held = true
				else:
					session.local.interact_held = true
		# (Whoever was got up strikes at once: the first blow has something of its own to go wrong.)
		for k in 260 if me == rounds % 2 else 30:
			await _step()
			session.local.attack_pressed = me == rounds % 2 and k % 6 == 0
		if _me().is_down:
			_count("nobody came")
		Net.command(["test_hurt_me", 0.5])
		await _rest(720)
		_count("warmed by a Hearth" if float(g.levels.mender.glow[me]) > 0.0 else "no Hearth")
		rounds += 1
		_count("rounds")


## Both ask for a perk while the trees are shut, player two brings the journal home, and both ask again.
func _journal() -> void:
	Net.command(["test_level", 3])
	await _rest(30)
	var id: String = ["punish", "kindle"][me]
	Net.act(g.hall, "do_for", me, ["learn", id])
	await _rest(40)
	_count("shut: refused" if (g.levels.perks[me] as Array).is_empty() and g.levels.trees_wait.shut() else "NOT REFUSED")
	if me == 1:
		Net.command(["test_journal", "take"])
		await _rest(60)
		Net.command(["test_journal", "give"])
	for k in 1200:
		if not g.levels.trees_wait.shut():
			break
		await _step()
	await _rest(60)
	Net.act(g.hall, "do_for", me, ["learn", id])
	await _rest(40)
	_count("open: learnt" if id in g.levels.perks[me] else "NOT LEARNT")


# --- A new world's blank map (28 December) ----------------------------------------------------

## A new world: nothing on the map, the arrival card, then the smith on the smoke, said to both; then it is on both maps.
func _smoke() -> void:
	_count("a blank map" if g.folk.smoke_word.waits() and g.charts.smoke_tile() == Vector2.INF and g.folk.aim() == "" else "NOT BLANK")
	var heard_him := false
	for k in 1800:
		await _step()
		heard_him = heard_him or g.ui.talking() and g.ui.whose < 0 and g.ui.speaker == g.folk.SMITH_NAME
		if heard_him and g.charts.smoke_tile() == Vector2.INF and not g.ui.talking():
			_count("NOT MARKED")
		if not _busy() and not g.folk.smoke_word.waits():
			break
	_count("told of the smoke" if heard_him and g.charts.smoke_tile() != Vector2.INF else "NOT TOLD")
	_count("goal: " + g.folk.aim())
	await _walk_to(Nav.middle_of(g.foes.nav.nearest_free(g.map.mouth + Vector2i(-4 + 8 * me, 7))), 10.0, 400)
	await _rest(200)
	_count("said again" if g.ui.busy() else "said once")
	over = true
	_report(["a blank map", "told of the smoke", "said once", "goal: Follow the smoke on the horizon."].all(func(k): return done.has(k)) and not done.has("NOT MARKED"))


# --- The hints for a new player (version 169) -------------------------------------------------

## Both go to tin and to copper with their weapon in hand, each with a prompt of their own; then player one brings Pip a piece of the horn.
func _hints() -> void:
	await _rest(60 + me * 20)
	for kind in [[LandMap.TIN, "tin_ore"], [LandMap.COPPER, "copper_ore"]] if me == 0 else [[LandMap.COPPER, "copper_ore"], [LandMap.TIN, "tin_ore"]]:
		await _weapon()
		var f := _face(kind[0], 90)
		if f.is_empty():
			break
		await _go(Nav.middle_of(f[1]))
		await _walk_to(Vector2(f[0]) * TILE + Vector2(16, 16), 20.0, 60)
		await _rest(50)
		var mine: Array = g.ui.prompts.filter(func(p): return str(p["text"]).ends_with("take out your pickaxe"))
		_count("asked at " + kind[1] if mine.size() == 1 and mine[0]["pad"] == (me == 1) and not g.levels.hints.told[me].has(kind[1]) else "NOT ASKED")
		await _tool("pickaxe")
		await _rest(20)
		if await _work(Nav.middle_of(f[0]), func(): return g.map.kind(f[0].x, f[0].y) != kind[0]):
			_count("mined " + kind[1])
		_count("told of " + kind[1] if g.levels.hints.told[me].has(kind[1]) else "NOT TOLD")
	if me == 0:
		Net.command(["test_give", "horn_body", 1])
		await _rest(20)
		await _go(g.folk.pip_at() + Vector2(20, 24))
		for k in 600:
			await _step()
			if over or g.folk.found.has("bronze_told"):
				break
			session.local.interact_pressed = k % 60 == 30
	for k in 3600:
		if g.folk.found.has("bronze_told") and g.levels.hints.told[1 - me].size() == 2:
			break
		await _step()
	_count("bronze told" if g.folk.found.has("bronze_told") else "NO WORD OF BRONZE")
	_count("goal: " + g.folk.aim())
	await _rest(240)
	over = true
	_report(not done.has("NOT ASKED") and not done.has("NOT TOLD") and done.has("bronze told") and g.folk.aim() == "Find the horn's pieces (1 of 3).")


# --- The land's events, together (version 155) ----------------------------------------------

## A rockslide comes down in front of one of the two and both dig at it; an ember falls beside the other and is fetched.
func _events() -> void:
	await _rest(60)
	Net.command(["test_give", "potion", 3])
	while not over:
		if me == rounds % 2:
			Net.command(["test_slide", rounds])
		await _rest(60)
		if g.events.running == "slide":
			_count("slides seen")
			var tiles: Array = (g.events.slide["tiles"] as Array).duplicate()
			var middle: Vector2 = g.events.slide["middle"]
			if me != rounds % 2:
				var beyond: Vector2i = tiles[0]
				var free: Vector2i = g.foes.nav.nearest_free(beyond + (beyond - Nav.tile_of(g.players[1 - me].global_position)).sign() * 3)
				await _go(Nav.middle_of(free))
			for k in 600:
				await _rest(1)
				if g.events.running != "slide" or bool(g.events.slide.get("landed", false)):
					break
			await _rest(30 + me * 20)
			await _tool("pickaxe")
			for t: Vector2i in tiles:
				if over or not g.map.is_rock(t.x, t.y):
					continue
				if await _walk_to(Nav.middle_of(g.foes.nav.nearest_free(t)), 14.0, 240):
					if await _work(Nav.middle_of(t), func(): return not g.map.is_rock(t.x, t.y), 400):
						_count("slid rock dug")
			_count("slide over: " + ("dug through" if g.events.running == "" else "still there"))
			await _go(middle)
		Net.command(["test_ember"])
		for k in 900:
			await _rest(1)
			if g.ember_fall.embers.any(func(e): return e.landed()):
				break
		var mine: Array = g.ember_fall.embers.filter(func(e): return e.landed())
		if not mine.is_empty():
			var had: int = g.ember_fall.embers.size()
			await _walk_to(mine[mini(me, mine.size() - 1)].at, 6.0, 300)
			await _rest(20)
			if g.ember_fall.embers.size() < had:
				_count("embers fetched")
		await _bedroom()
		rounds += 1
		_count("rounds")


## A finished room by the cave mouth with a bed for each: one of the two asks for it, both walk to their bed and lie down.
func _bedroom() -> void:
	await _rest(20 + me * 40)
	Net.command(["test_bedroom"])
	await _rest(80)
	if bedroom.x < 0:
		_count("no place for a room")
		return
	await _visit_at(Nav.middle_of(bedroom + Vector2i(2 + me * 3, 3)))
	await _rest(20)
	_count("slept" if g.homes.rested.size() > me and float(g.homes.rested[me]) > 400.0 and _me().hp == _me().max_hp else "did not sleep")


## (On both computers.) The room: 6 by 6 inside stone walls, a door, a torch, two beds; the first time it is asked for.
func _make_bedroom() -> void:
	var b = g.homes
	if bedroom.x < 0:
		for n in 1600:
			var c := Vector2i(g.map.spawn) + Vector2i(-20 + n % 40, 4 + n / 40)
			if range(64).all(func(k): return b.why_not("wall_stone", c + Vector2i(k % 8, k / 8)) == ""):
				bedroom = c
				break
		if bedroom.x < 0:
			return
		for k in 64:
			var t := bedroom + Vector2i(k % 8, k / 8)
			if (k % 8 in [0, 7] or k / 8 in [0, 7]) and k != 60:
				b.put("wall_stone", t)
		b.put("door_wood", bedroom + Vector2i(4, 7))
		b.put("wall_torch", bedroom + Vector2i(4, 0), bedroom + Vector2i(4, 3))
		b.put("bed", bedroom + Vector2i(2, 1))
		b.put("bed", bedroom + Vector2i(5, 1))
	g.solid.settle()


## (On both computers, for player i.) Finds the n-th narrow way a slide can close, stands the player before it and lets it fall.
func _slide_for(i: int, n: int) -> void:
	var seen := 0
	var m: LandMap = g.map
	for y in range(20, LandMap.SIZE - 20, 3):
		for x in range(20, LandMap.SIZE - 20, 3):
			var t := Vector2i(x, y)
			if not m.walkable(x, y):
				continue
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if g.events._cross(t, along).is_empty():
					continue
				var stand := t - along * 8
				if not g.foes.nav.is_free(stand) or not g.foes.nav.sees(Nav.middle_of(stand), Nav.middle_of(t)):
					continue
				seen += 1
				if seen <= n * 5:
					continue
				g.players[i].get_up(Nav.middle_of(stand), 0.0)
				g.solid.settle()
				if i == Net.me():
					g.rig.snap()
				g.events.running = ""
				if g.events.start_slide(g.players[i]):
					return
	print("FAIL: no narrow way for a slide")


# --- The bosses, together (version 155) -----------------------------------------------------

## Each fight twice: once it is called off (both fall, so nobody is left in the room), once it is won, with one of the two
## falling half way and coming back. The blows are helped along (`test_hurt`), and nobody dies by accident (`test_heal`).
func _bosses() -> void:
	await _rest(30)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	Net.command(["test_give", "wall_torch", 2])
	await _rest(30)
	for id in bosses:
		for off in [true, false]:
			if over:
				return
			if me == 0:
				Net.command(["test_boss", id])
			await _rest(90)
			await _boss(id, off)
			await _rest(120)
	# (Each walks to what the boss left in its own time, so one can be done long before the other. Whoever is first
	# waits: one that left would leave the other waiting for it to join again.)
	Net.command(["test_done"])
	for k in 60 * 120:
		if through.size() == g.players.size():
			break
		await _step()
	if through.size() < g.players.size():
		print("FAIL: only %s finished" % str(through.keys()))
	over = true
	_report(through.size() == g.players.size())


func _boss_stage(id: String) -> String:
	return str(g.crown.stage) if id == "rattlecrown" else str(g.deep.stage)


func _boss_foes() -> Array:
	var out: Array = Debug.new(g).foes_near(_me().global_position, 900.0).map(func(f): return f["node"])
	if g.deep != null and is_instance_valid(g.deep.wyrm) and not g.deep.wyrm.dead:
		out.append(g.deep.wyrm)
		out.append_array(g.deep.wyrm.parts.filter(func(c): return is_instance_valid(c)))
	return out


## Both walk about in the fight's first moments with a lit torch in hand, and take their weapons again (version 173).
func _by_torchlight(id: String) -> void:
	for k in 12:
		if g.tools.in_hand(me) == ["torch", ""]:
			break
		await _step()
		session.local.slot_pick = g.tools.hotbar_slot(me, "wall_torch")
		await _rest(8)
	var from: Vector2 = _me().global_position
	for k in 240:
		await _step()
		session.local.move = Vector2.from_angle(k * 0.05 + me * PI)
	_count("%s by torchlight" % id if g.tools.in_hand(me) == ["torch", ""] and _me().global_position.distance_to(from) > 1.0 else "FAIL: no torch in hand")
	session.local.move = Vector2.ZERO
	await _weapon()


func _boss(id: String, off: bool) -> void:
	var t := 0
	var fell := false
	var phase := 0
	var said := ""
	if off:
		await _by_torchlight(id)
	while not over and t < 60 * 400:
		await _step()
		t += 1
		var stage := _boss_stage(id)
		if stage != said:
			said = stage
			print("[%s] %s: %s at tick %d" % [role, id, stage, session.tick])
		if id == "rattlecrown" and g.crown.phase() != phase:
			phase = g.crown.phase()
			_count("%s phase %d" % [id, phase])
		if stage in ["won", "falling", "quiet"]:
			break
		if off and fell and stage in ["wait", "asleep"]:
			_count(id + " called off")
			return
		if not off and t > 200 and stage in ["wait", "asleep"]:
			print("FAIL: the fight with %s went back to its start" % id)
			over = true
			_report(false)
			return
		if _busy():
			continue
		# (The fall: both at once ends the fight; one alone comes back to it.)
		if not fell and t > (900 if off else 1500) and (off or me == 1):
			fell = true
			_count("falls")
			Net.command(["test_fall"])
			await _rest(200)
			if not off:
				Net.command(["test_boss_back", id])
				await _rest(30)
			continue
		if off and fell:
			continue
		if t % 60 == me * 30:
			Net.command(["test_heal"])
		if t > 600 and t % 90 == me * 45:
			Net.command(["test_hurt", 0.05])
		var at: Vector2 = _me().global_position
		var target = null
		var near := 900.0
		for e in _boss_foes():
			if e.global_position.distance_to(at) < near:
				near = e.global_position.distance_to(at)
				target = e
		if target == null:
			continue
		_trade(target, near, t)
	if over:
		return
	if t >= 60 * 400:
		print("FAIL: %s was not beaten in %d ticks" % [id, t])
		over = true
		_report(false)
		return
	_count(id + " won")
	# What he leaves: his hoard, and the thread on the floor.
	await _rest(600)
	for text in ["Open", "Pick up", "Open"]:
		await _visit(text, 200)
	await _rest(200)


## One tick of a fight with this one, `near` away: up to it or off it, round it, the blows, a dodge, the runes.
func _trade(target, near: float, t: int) -> void:
	var at: Vector2 = _me().global_position
	var to: Vector2 = target.global_position - at
	_aim(target.global_position)
	var keep: Array = KEEP[str(g.builds[me].weapon())]
	if near > keep[1]:
		var way: PackedVector2Array = g.foes.nav.path(at, target.global_position) if t % 20 == 0 or _way.is_empty() else _way
		_way = way
		while _way.size() > 1 and at.distance_to(_way[0]) < 14.0:
			_way.remove_at(0)
		session.local.move = (_way[0] - at).normalized() if not _way.is_empty() else to.normalized()
	elif near < keep[0]:
		session.local.move = -to.normalized() * 0.8
	else:
		session.local.move = to.normalized().orthogonal() * (0.5 if t % 400 < 200 else -0.5)
	session.local.attack_held = t % 8 < 3
	session.local.attack_pressed = t % 8 == 0
	if t % 170 == 20 + me * 60:
		session.local.dash_pressed = true
	for b in 3:
		var beat := (t + b * 90 + me * 37) % 270
		session.local.ability_pressed[b] = beat == 60
		session.local.ability_held[b] = beat >= 60 and beat < 130


# --- The Den's mouth, the blood altar, the plants (version 166) ------------------------------

## Fights whatever is within `far` until `finished` says so (true) or `limit` ticks have gone. `ring`: at the altar, where
## (but for the first few) only what stands in the ring is gone for, with some help, and the wait is in its middle.
func _clear(finished: Callable, limit: int, far := 700.0, ring := false) -> bool:
	for t in limit:
		await _step()
		if over or finished.call():
			return finished.call()
		if _busy():
			continue
		if t % 60 == me * 30:
			Net.command(["test_heal"])
		var at: Vector2 = _me().global_position
		var target = null
		var near := far
		for e in g.foes.all():
			if not is_instance_valid(e) or e.dead or (ring and g.fault.spent.size() >= 2 and not g.fault.inside(e.global_position + e._feet())):
				continue
			if e.global_position.distance_to(at) < near:
				near = e.global_position.distance_to(at)
				target = e
		if target != null:
			if ring and t % 120 == me * 60 and g.fault.inside(target.global_position + target._feet()):
				Net.command(["test_hurt", 0.1])
			_trade(target, near, t)
		elif ring:
			var back: Vector2 = Nav.middle_of(g.foes.nav.nearest_free(Nav.tile_of(g.fault.ring_mid() + Vector2(me * 60.0 - 30.0, 40.0))))
			_way = g.foes.nav.path(at, back) if t % 20 == 0 else _way
			while _way.size() > 1 and at.distance_to(_way[0]) < 14.0:
				_way.remove_at(0)
			if at.distance_to(back) > 20.0 and not _way.is_empty():
				session.local.move = (_way[0] - at).normalized()
	return false


## Something of the land that can be picked, whatever grows nearest the middle of one of these spots.
func _pick_wild() -> void:
	var tried := 0
	while not over and tried < 12:
		tried += 1
		var spot: Vector2 = _near(g.map.spawn * TILE, 6 + tried * 4 + me)
		var all := WildPlants.near(g.map, spot, 4.0 * TILE)
		if all.is_empty():
			continue
		var q: Dictionary = all[0]
		var foot := Vector2(float(q["x"]), float(q["y"])) * 2.0
		await _go(spot)
		if not await _walk_to(foot + Vector2(0, 14), 12.0, 400):
			continue
		await _tool("mallet")
		if await _work(foot - Vector2(0, 4), func(): return g.map.is_picked(int(q["x"]), int(q["y"])), 200):
			_count("wild plants picked: " + str(q["item"]))
			return


## Both on foot from the snow through the Den's mouth, its hounds, the remains, and out again the same way.
func _den_and_back() -> void:
	var foot: Vector2 = g.den.mouth_foot()
	await _go(foot + Vector2(me * 48.0 - 24.0, 90.0))
	await _weapon()
	await _clear(func(): return false, 60 * 12)          # (those outside it)
	for goal: Vector2 in [foot + Vector2(0, -70), g.den.remains_at() + Vector2(me * 20.0, 26.0), foot + Vector2(me * 30.0 - 15.0, 100.0)]:
		for tries in 6:
			if over or await _walk_to(goal, 24.0, 900):
				break
			await _clear(func(): return false, 60 * 6)
		if over:
			return
		var here: bool = _me().global_position.distance_to(goal) < 40.0
		_count(("" if here else "did not get ") + ["inside the Den", "to its remains", "out of the Den"][mini(2, _den_step)])
		_den_step += 1
		if _den_step == 1:
			_count("in its tunnels" if g.den.in_tunnels(_me().global_position) else "not in its tunnels")
		if _den_step == 2 and me == 0:
			await _visit("Search the remains", 60)
		await _clear(func(): return false, 60 * 4)

var _den_step := 0


## The Hound Den's maze, both of them all the way through it: struck at twice, the thin ice, the sleepers' knife, the packed
## snow, the leader in its lair, and his things laid beside him.
func _maze() -> void:
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(30)
	var den = g.den
	var hunt = den.hunt
	var nav = g.foes.nav                 # (never into the rock beside a narrow mouth)
	await _go(Nav.middle_of(nav.nearest_free(Nav.tile_of(den.mouth_foot() + Vector2(me * 48.0 - 24.0, 90.0)))) - Vector2(0, 14))
	await _weapon()
	await _clear(func(): return false, 60 * 8)
	for n in hunt.at.size():
		var off := false
		for tries in 4:                  # (whoever gets in sight of its bed in the fight sends it home, and it comes again)
			if not off and not over and hunt.stage <= n:
				await _to(_where_it_strikes(hunt.at[n]) + Vector2(me * 24.0 - 12.0, 0.0), "where it strikes: " + hunt.at[n])
			off = await _clear(func(): return hunt.stage > n and hunt.she == null, 60 * 25, 420.0)
		_count(("struck at in the " if off else "did not get rid of it in the ") + hunt.at[n])
	if me == 0:
		await _to(_mid(den.plan["things"]["collar"]), "the ice", 12.0)
		await _rest(90)                  # (stood still on it: in he goes)
		_count("fallen through the ice" if den.rooms.net_state()[4] > den.rooms.BREAK else "not in the ice")
		await _until_far(func(): return float(den.rooms.ice[den.plan["things"]["collar"]]) == 0.0, 60 * 20)
		await _take("collar")
		await _take("page")
	else:
		await _take("knife")
		await _snow_out()
	await _to(hunt.middle("lair") + Vector2(me * 40.0 - 20.0, 50.0), "its lair")
	await _clear(func(): return hunt.done, 60 * 90)
	_count("the leader beaten" if hunt.done else "did not get the leader")
	await _clear(func(): return false, 60 * 10)
	await _to(den.remains_at() + Vector2(me * 24.0 - 6.0, 26.0), "to its remains")
	if me == 1:
		for tries in 4:
			await _press(func(): return den.searched)
			if over or den.searched:
				break
			await _clear(func(): return false, 60 * 10)
			await _to(den.remains_at() + Vector2(18.0, 26.0), "to its remains")
	await _until_far(func(): return den.can_lay(), 60 * 180)      # (the other may still be on the way out of the lair)
	if me == 0:
		for tries in 4:                  # (they may have gone after a hound while they waited)
			await _to(den.remains_at() + Vector2(-6.0, 26.0), "to its remains")
			await _press(func(): return den.rooms.given)
			if over or den.rooms.given:
				break
			await _clear(func(): return false, 60 * 10)
	await _until_far(func(): return den.rooms.given, 60 * 180)
	_count("his things laid beside him" if den.rooms.given else "his things not done")
	if not den.rooms.given:
		print("the remains searched: %s, his things found: %s, he stands %s from the remains" % [den.searched, den.rooms.found, _me().global_position - den.remains_at()])
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	await _rest(240)
	var bad: Array = done.keys().filter(func(k): return str(k).begins_with("did not get") or str(k).begins_with("not in") or str(k).ends_with("not done"))
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(done))
	over = true
	_report(bad.is_empty() and through.size() == g.players.size())


## The tile nearest the middle of a place from which the leader's bed is out of sight: in sight of it, it strikes at nobody.
func _where_it_strikes(name: String) -> Vector2:
	var hunt = g.den.hunt
	var out := Vector2.INF
	for t: Vector2i in g.den.plan["rooms"][name]:
		var at := _mid(t)
		if g.foes.nav.is_free(t) and not hunt._on_screen(at + Vector2(0, 40), hunt.middle("lair")) and not hunt._on_screen(at - Vector2(0, 40), hunt.middle("lair")) \
				and at.distance_to(hunt.middle(name)) < out.distance_to(hunt.middle(name)):
			out = at
	return out if out != Vector2.INF else hunt.middle(name)


func _mid(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE - Vector2(0, 14)


## There on foot, through whatever is in the way.
func _to(goal: Vector2, what: String, near := 28.0) -> bool:
	for tries in 10:
		if over or await _walk_to(goal, near, 1500):
			_count("walked " + what)
			return true
		await _clear(func(): return false, 60 * 5)
	_count("did not get there: " + what)
	print("did not get there: %s, at %s; he stands at %s, %d enemies near" % [what, goal, _me().global_position, g.foes.all().filter(func(e): return e.global_position.distance_to(_me().global_position) < 400.0).size()])
	return false


## Waits, and hits back at whatever comes.
func _until_far(finished: Callable, limit: int) -> void:
	await _clear(finished, limit)


func _press(finished: Callable) -> void:
	for k in 240:
		await _step()
		if over or finished.call():
			return
		session.local.interact_pressed = k % 20 == 10


func _take(thing: String) -> void:
	for tries in 4:                      # (a hound may be on them, or they have fallen on the way)
		await _to(g.den.rooms.at_of(thing) - Vector2(0, 8), "to the " + thing, 14.0)
		await _press(func(): return g.den.rooms.found.has(thing))
		if over or g.den.rooms.found.has(thing):
			break
		await _clear(func(): return false, 60 * 10)
	_count(("took the " if g.den.rooms.found.has(thing) else "did not get the ") + thing)


func _snow_out() -> void:
	var r = g.den.rooms
	for tries in 4:                      # (as in _take: a hound shoves whoever digs, or knocks them down)
		var front: Vector2 = r.snow_front(_me().global_position)
		await _to(front - Vector2(0, 14), "to the packed snow", 14.0)
		await _tool("pickaxe")
		await _work(front + r.snow_way(front) * 24.0, func(): return r.snow_open, 60 * 20)
		if over or r.snow_open:
			break
		await _weapon()
		await _clear(func(): return false, 60 * 10)
	_count("the packed snow dug out" if r.snow_open else "the packed snow not done")
	await _weapon()


## The altar: one touches it, both kill what comes, in the ring and out of it, until the wall opens.
func _altar() -> void:
	# (When both are down or driven off at once the rest of a wave leaves, as in any game, and the altar waits for a hand on
	# it again: until version 173 these two then stood about it till their time was up.)
	var ended := false
	while not over and not ended:
		await _go(g.fault.altar_at() + Vector2(me * 70.0 - 35.0, 60.0))
		if me == 0:
			await _visit("Touch the altar", 1)
		var still := [0]
		var left := func() -> bool:
			still[0] = still[0] + 1 if g.fault.wave < 0 and g.fault.open_t < 0.0 else 0
			return still[0] > 240
		await _clear(func(): return g.fault.is_open() or left.call(), 60 * 240, 900.0, true)
		ended = g.fault.is_open()
	_count("the altar's wall open" if ended else "the altar not done")
	print("[%s] the altar: %d of %d fell in the ring, %d had their loot outside it, wave %d, at tick %d" % [role, g.fault.fell.size(), g.fault.total(), g.fault.spent.size(), g.fault.wave, session.tick])


func _places() -> void:
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(30)
	await _pick_wild()
	if g.den != null and g.den.ok():
		await _den_and_back()
	if g.fault != null and g.fault.ok():
		await _altar()
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	await _rest(240)
	var bad: Array = done.keys().filter(func(k): return str(k).begins_with("did not get") or str(k).begins_with("not in") or str(k).ends_with("not done"))
	if not bad.is_empty() or _den_step < 3 or not done.keys().any(func(k): return str(k).begins_with("wild plants")):
		print("FAIL: not everything was done: %s" % str(done))
	over = true
	_report(bad.is_empty() and through.size() == g.players.size())


var _way := PackedVector2Array()
var through := {}                # who has finished with the bosses (its number: true)


## What the "test_..." commands do. Both computers run this on the same tick, for player i.
func _ordered(i: int, cmd: Array) -> bool:
	var p = g.players[i]
	match str(cmd[0]):
		"test_go":
			p.get_up(Vector2(cmd[1], cmd[2]), 0.0)
			g.solid.settle()
			if i == Net.me():
				g.rig.snap()
		"test_give":
			if str(cmd[1]) == "coins":
				g.loot.purses[i].coins += int(cmd[2])
			elif str(cmd[1]) == "memory":
				g.loot.purses[i].memory += int(cmd[2])
			else:
				g.tools.bag_of(i).add(str(cmd[1]), int(cmd[2]))
		"test_journal":
			g.watchpost.call("take_journal" if str(cmd[1]) == "take" else "give_journal", i)
		"test_done":
			through[i] = true
		"test_empty":
			g.tools.bag_of(i).slots.clear()
		"test_perks":
			g.levels.perks[i] = (cmd[1] as Array).duplicate()
			g.levels.level = maxi(g.levels.level, (cmd[1] as Array).size())
		"test_bar":
			g.tools.put_on(i, str(cmd[1]), int(cmd[2]))
		"test_say":
			if g.ui.busy():                # (as everything in the game that speaks: whoever is first is heard out)
				return true
			g.ui.say("Pip", "", ["This is said to one of you.", "The other walks on."], Callable(), [], i)
		"test_equip":
			g.builds[i].set_data(cmd[1])
			g.builds[i].changed.emit()
			g.tools.hold_weapon(i)
		"test_boss":
			var why: String = g.start_boss(str(cmd[1]))
			if why != "":
				print("FAIL: %s would not start: %s" % [cmd[1], why])
		"test_boss_back":
			p.get_up((g.crown.blow_spot() if str(cmd[1]) == "rattlecrown" else g.deep.lab_open()) + Vector2(i * 40.0, 30.0), 1.0)
			g.solid.settle()
			if i == Net.me():
				g.rig.snap()
		"test_slide":
			_slide_for(i, int(cmd[1]))
		"test_bedroom":
			_make_bedroom()
			if bedroom.x >= 0:
				p.get_up(Nav.middle_of(bedroom + Vector2i(3 + i, 5)), 0.0)
				p.hp = p.max_hp * 0.5
				g.solid.settle()
				if i == Net.me():
					g.rig.snap()
		"test_ember":
			var c := Nav.tile_of(p.global_position)
			for r in range(4, 12):
				var found := false
				for d: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r), Vector2i(r, r), Vector2i(-r, -r)]:
					if g.ember_fall.lands(c + d):
						g.ember_fall.fall(c + d)
						found = true
						break
				if found:
					break
		"test_heal":
			if not p.is_down:
				p.hp = p.max_hp
		"test_level":
			g.levels.level = int(cmd[1])
			g.levels.perks[i] = []
		"test_hurt_me":
			if not p.is_down:
				p.hp = minf(p.hp, p.max_hp * float(cmd[1]))
		"test_fall":
			p.hp = 0.0
			p._fall()
		"test_hurt":
			for e in Debug.new(g).foes_near(p.global_position, 900.0).map(func(f): return f["node"]):
				e.take_hit(e.max_hp * float(cmd[1]), Vector2.RIGHT, 0.0, false, Color.WHITE)
			if g.deep != null and is_instance_valid(g.deep.wyrm) and not g.deep.wyrm.dead:
				g.deep.wyrm.take_hit(g.deep.wyrm.max_hp * float(cmd[1]), Vector2.RIGHT, 0.0, false, Color.WHITE)
		_:
			return false
	return true


func _report(ok: bool) -> void:
	if screens:
		print("[%s] presses that ask something: %s" % [role, pressed_on])
		print("[%s] the squad's level %d, the forge %s, Memory %s, coins %s, perks %s" % [role, g.levels.level, str(g.loot.forge_data()), str(g.loot.purses.map(func(p): return p.memory)),
			str(g.loot.purses.map(func(p): return p.coins)), str(g.levels.perks)])
		var built: Dictionary = g.homes.data()
		print("[%s] built: %s" % [role, ", ".join(built.keys().filter(func(k): return built[k] is Array).map(func(k): return "%s %d" % [k, (built[k] as Array).size()]))])
	if session.desynced:
		print("FAIL: the two games went out of sync")
		ok = false
	if _off_most > 5 or heard.is_empty() and not with_hints and not with_smoke:        # (a short walk to two ores and home: nothing there has a recorded sound)
		print("FAIL: %s, %d ticks on end away from its own player's ears, %d kinds of sound heard" % [role, _off_most, heard.size()])
		ok = false
	print("[%s] heard with its own ears: %s" % [role, ", ".join(heard.keys().map(func(k): return "%s %d" % [k, heard[k]]))])
	var felt := {}
	for c in Rumble.told:
		felt[c[2]] = int(felt.get(c[2], 0)) + 1
	print("[%s] felt on its own controller: %s" % [role, str(felt)])
	if me == 0 and not felt.is_empty():      # (player one is on the mouse: none of player two's blows may reach them)
		print("FAIL: player one felt player two's blows")
		ok = false
	var hp: Array = g.players.map(func(p): return roundi(p.hp))
	print("[%s] did: %s" % [role, ", ".join(done.keys().map(func(k): return "%s %d" % [k, done[k]]))])
	print("[%s] %s at tick %d (waited on %d frames, %.0f s on the clock), health %s, last checksum %d" % [role, "ok" if ok else "FAILED", session.tick, session.waits, float(Time.get_ticks_msec() - started) / 1000.0, hp, int(session._hashes.get(session._last_hash_tick, 0))])
	result_ok = ok
	linger = Time.get_ticks_msec() + 2500
