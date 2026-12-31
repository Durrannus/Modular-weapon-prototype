extends SceneTree
## The land's events (version 74): the rockslide, one at a time, marked on the maps. (The ember fall was one of them
## until 23 December 2026: tests/highlands_sparks.gd has it now.)
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_events.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Events := preload("res://scripts/highlands/events.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Lab := preload("res://scripts/lab.gd")
const TILE := 32.0
const SEED := 424242

var fails := 0
var checks := 0
var LIVE := false             # (paint from the live map, as before version 133: shows the check can see the crash)


## Counts the errors the engine reports from any thread (version 133's paint race).
class Catcher extends Logger:
	var lock := Mutex.new()
	var errors: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array) -> void:
		lock.lock()
		errors.append("%s:%d (%s) %s" % [file, line, function, rationale if rationale != "" else code])
		lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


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
	Painter.load_kit()
	_rules()
	await _slide()
	await _not_in_the_den()
	await _paint_race()
	print("%s  the Highlands' events: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, foes := false):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _rules() -> void:
	_check(Events.EVERY_MIN == 360.0 and Events.EVERY_MAX == 600.0, "an event every 6 to 10 minutes")
	Lab.setup()
	for key in ["EVERY_MIN", "EVERY_MAX", "SLIDE_HIT"]:
		_check(Lab.by_id.has("events:" + key) and str(Lab.by_id["events:" + key]["group"]) == "Events in the Highlands", "the lab has %s" % key)


# --- Rockslide -------------------------------------------------------------------------------

func _slide() -> void:
	var g = _game(SEED)
	await _frames(3)
	var q = g.player
	var ev = g.events
	var map: LandMap = g.map
	q.unhurt = true
	_check(ev != null and not ev.on and ev.running == "" and ev.marks().is_empty(), "the land has its events (switched off for the checks), and none is running")
	_check(ev.next_in >= Events.EVERY_MIN * Events.FIRST - 0.01 and ev.next_in <= Events.EVERY_MAX * Events.FIRST + 0.01, "the first comes some minutes after the world is opened (%.0f s)" % ev.next_in)
	# Nowhere near the cave mouth.
	_check(ev.slide_spot(q).is_empty(), "no rockslide at the cave mouth")
	# Out in the tunnels: a narrow way in front of the player.
	var stand := _narrow_place(g)
	_check(stand != Vector2.INF, "there is a narrow way somewhere out in the tunnels")
	if stand == Vector2.INF:
		g.queue_free()
		await _frames(3)
		return
	q.global_position = stand
	q.reset_physics_interpolation()
	g.rig.snap()
	await _frames(3)
	var spot: Dictionary = ev.slide_spot(q)
	var ok := not spot.is_empty()
	for u: Vector2i in spot.get("tiles", []):
		var d := Vector2(u - Nav.tile_of(q.global_position)).length()
		if not map.walkable(u.x, u.y) or d < Events.SLIDE_NEAR - 1 or d > Events.SLIDE_FAR * 1.5 or map.fixed(u.x, u.y):
			ok = false
	_check(ok and (spot["tiles"] as Array).size() <= Events.SLIDE_WIDE * Events.SLIDE_DEEP, "its spot is open ground across a narrow way, a few tiles off (%s)" % str(spot.get("tiles", [])))
	_check(g.foes.nav.sees(q.global_position, spot.get("middle", Vector2.ZERO)), "in plain view")
	var dug: Vector2i = spot["tiles"][0]
	var could: bool = ev._may_fill(dug)
	g.farm._put(dug, {"p": "", "g": 0.0, "at": 0.0, "wet": 0.0, "v": 0, "up": 0, "left": "", "touch": ""})
	_check(could and not ev._may_fill(dug), "none comes down on earth somebody has dug")
	g.farm._put(dug, null)
	_check(ev.start_slide(q) and ev.running == "slide" and ev.started == 1, "a rockslide starts")
	_check(g.loot.said == str(Events.WORDS["slide"]), "a line says so first (%s)" % g.loot.said)
	var tiles: Array = ev.slide["tiles"]
	var marks: Array = ev.marks()
	_check(marks.size() == 1 and str(marks[0][1]) == "slide" and (marks[0][0] as Vector2).distance_to(ev.slide["middle"] / TILE) < 0.01, "the maps mark it")
	_check(not ev.start_slide(q) and ev.started == 1, "one event at a time")
	await _frames(20)
	_check(tiles.all(func(u): return map.walkable(u.x, u.y)), "first only dust and pebbles: the way is still open")
	_check(ev._fall != null and is_instance_valid(ev._fall) and ev._fall.bits.size() > 0, "(the pebbles fall: %d)" % (ev._fall.bits.size() if ev._fall != null else 0))
	# Somebody walks in under it: thrown clear and hurt a little.
	q.unhurt = false
	q.invuln = 0.0
	q.hp = q.max_hp
	q.global_position = Nav.middle_of(tiles[0])
	q.reset_physics_interpolation()
	await _wait(func(): return bool(ev.slide["landed"]), int(Events.SLIDE_WARN * 60.0) + 30)
	await _frames(2)
	_check(bool(ev.slide.get("landed", false)) and tiles.all(func(u): return map.is_rock(u.x, u.y)), "then the rocks come down: the way is rock")
	_check(tiles.all(func(u): return not g.foes.nav.is_free(u)), "the enemies' way-finding knows")
	_check(ev._fall == null, "and the pebbles have stopped")
	var pt := Nav.tile_of(q.global_position)
	_check(not tiles.has(pt) and map.walkable(pt.x, pt.y), "whoever stood there is thrown clear (%s)" % str(pt))
	_check(q.hp < q.max_hp, "and hurt a little (%.1f of %.0f)" % [q.hp, q.max_hp])
	q.unhurt = true
	var fell: Array = map.changes()["filled"]
	_check(fell.size() == tiles.size() and fell.all(func(v): return int(v[1]) == LandMap.ROCK), "the fallen rock is one of the world's changes (%d tiles)" % fell.size())
	# Saved and loaded: the same land with the rock in it.
	var n: LandMap = WholeLand.make(SEED)["map"]
	var odd := n.apply_changes(JSON.parse_string(JSON.stringify(map.changes())))
	_check(odd == 0 and tiles.all(func(u): return n.is_rock(u.x, u.y)) and n.changes()["filled"] == map.changes()["filled"], "it is saved with the world, and is there again when it is loaded")
	# Painted as a heap (version 76, the Art builder's ground-fx-v1): a jumble of boulders over the slid tiles, and
	# rubble and dust round its foot on the open tiles beside it.
	_check(Painter.slide_rock != null and Painter.slide_skirt != null, "the heap's pictures are there (slide_rock, slide_skirt)")
	var u0: Vector2i = tiles[0]
	var cx := floori(float(u0.x) / LandMap.CHUNK)
	var cy := floori(float(u0.y) / LandMap.CHUNK)
	# (Version 128: the heap is the old look's; in the painted look slid rock is the rock's own wall and top.)
	var painted := Painter.paint(map, cx, cy)
	var painted_bare := Painter.paint(WholeLand.make(SEED)["map"], cx, cy)     # (the land before the slide)
	var keep: Dictionary = map.filled.duplicate()
	var new_rock := 0
	for u: Vector2i in tiles:
		new_rock += _differ(painted, painted_bare, u, cx, cy)
	_check(painted.has_meta("painted") and new_rock > 0, "in the painted look the slid rock is painted as rock (%d pixels changed)" % new_rock)
	Painted.ON = false
	var heaped := Painter.paint(map, cx, cy)
	map.filled.clear()
	var bare := Painter.paint(map, cx, cy)
	map.filled = keep
	Painted.ON = true
	var on_rock := 0
	var round_it := 0
	for u: Vector2i in _around_slide(tiles, map):
		var d := _differ(heaped, bare, u, cx, cy)
		if tiles.has(u):
			on_rock += d
		else:
			round_it += d
	_check(on_rock > 0 and round_it > 0, "it is painted as a heap of boulders (%d pixels) with rubble round its foot (%d)" % [on_rock, round_it])
	# Rock that slides onto a dug floor is remembered as slid too, and digging it out leaves the floor dug.
	var r := _rock_near(n)
	var ri := r.y * LandMap.SIZE + r.x
	n.dig(r.x, r.y)
	_check(n.fill(r.x, r.y) and n.filled.has(ri) and n.dug.has(ri) and n.is_rock(r.x, r.y), "rock that slides onto a dug floor is slid rock, with the floor dug under it")
	var again: LandMap = WholeLand.make(SEED)["map"]
	_check(again.apply_changes(JSON.parse_string(JSON.stringify(n.changes()))) == 0 and again.is_rock(r.x, r.y) and again.filled.has(ri), "and so it is again when loaded")
	n.dig(r.x, r.y)
	_check(not n.filled.has(ri) and n.dug.has(ri) and n.walkable(r.x, r.y), "dug out, the floor is dug as before")
	# Dug through: the mark goes, and the ground is as it was made.
	for u: Vector2i in tiles:
		map.dig(u.x, u.y)
		g.land.changed(u)
		g.foes.nav.tile_changed(u)
	await _frames(3)
	_check(ev.running == "" and ev.marks().is_empty() and ev.slide.is_empty(), "dug through, the slide is over and its mark gone")
	_check((map.changes()["filled"] as Array).is_empty() and not (map.changes()["dug"] as Array).any(func(i): return tiles.has(Vector2i(int(i) % LandMap.SIZE, int(i) / LandMap.SIZE))), "and the ground is as it was made (nothing left to save)")
	_check(ev.next_in >= Events.EVERY_MIN and ev.next_in <= Events.EVERY_MAX, "the next event is minutes away (%.0f s)" % ev.next_in)
	# A slide is plain rock, always (version 142, Darren: "a rockfall fell as ore, this has to be just rock").
	await _frames(2)
	var veins_before: int = map.veins.size()
	# (From the same narrow way as the first: where he was thrown clear to may have none near.)
	q.global_position = stand
	q.reset_physics_interpolation()
	_check(ev.start_slide(q), "another rockslide")
	await _wait(func(): return ev.slide.is_empty() or bool(ev.slide["landed"]), int(Events.SLIDE_WARN * 60.0) + 30)
	await _frames(2)
	var down: Array = ev.slide.get("tiles", [])
	_check(not down.is_empty() and down.all(func(u): return map.kind(u.x, u.y) == LandMap.ROCK) and map.veins.size() == veins_before, "it is plain rock, every tile of it (%d), and brings no ore" % down.size())
	_check(not FileAccess.get_file_as_string("res://scripts/highlands/events.gd").contains("LandMap.TIN"), "and nothing in the rockslide's code can make it ore")
	# (A world saved before then, with ore from a slide still lying: it keeps it.)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(map.changes()))
	var filled: Array = saved["filled"]
	filled[0][1] = LandMap.TIN
	var n2: LandMap = WholeLand.make(SEED)["map"]
	var veins_made: int = n2.veins.size()
	n2.apply_changes(saved)
	_check(n2.kind(int(filled[0][0]) % LandMap.SIZE, int(filled[0][0]) / LandMap.SIZE) == LandMap.TIN and n2.veins.size() == veins_made + 1, "ore that a slide left in an older world is still there")
	# Mining the ore out takes it back to the ground the land was made with.
	var middle: Vector2 = ev.slide["middle"]
	# Left alone, the mark stays a while, then goes.
	ev.slide["left"] = 0.05
	await _frames(6)
	_check(ev.running == "" and ev.marks().is_empty(), "left alone, its mark goes after a while (the rock stays)")
	_check(map.is_rock(Nav.tile_of(middle).x, Nav.tile_of(middle).y), "(the rock stays)")
	# On by itself: the clock runs down and a slide comes to whoever is in a narrow way.
	ev.on = true
	ev.next_in = 0.05
	await _frames(6)
	_check(ev.running == "slide" or ev.next_in > Events.RETRY - 0.2 and ev.next_in <= Events.RETRY, "switched on, an event comes when its time is up, or is tried again soon where there is no narrow way (%s)" % ev.running)
	ev.on = false
	g.queue_free()
	await _frames(3)


## Where a player could stand with a narrow way in front of them, out in the tunnels. INF if none is found.
func _narrow_place(g) -> Vector2:
	var map: LandMap = g.map
	var q = g.player
	var mouth := Vector2(map.mouth)
	var was: Vector2 = q.global_position
	for r in range(20, 90, 3):
		for s in 40:
			var t := Vector2i((mouth + Vector2.from_angle(TAU * float(s) / 40.0) * float(r)).round())
			if not map.walkable(t.x, t.y) or g.foes.nav.steps(Nav.middle_of(t), Vector2(map.mouth) * TILE) < 0:
				continue
			q.global_position = Nav.middle_of(t)
			if not g.events.slide_spot(q).is_empty():
				q.global_position = was
				return Nav.middle_of(t)
	q.global_position = was
	return Vector2.INF


## The slid tiles in the chunk of the first, and the open tiles beside them.
func _around_slide(tiles: Array, map: LandMap) -> Array:
	var out: Array = []
	for u: Vector2i in tiles:
		if not out.has(u):
			out.append(u)
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var v: Vector2i = u + d
			if not tiles.has(v) and map.walkable(v.x, v.y) and not out.has(v):
				out.append(v)
	return out


## How many pixels of tile `u` differ between two paintings of chunk (cx, cy) (0 if the tile is not in it).
func _differ(a: Image, b: Image, u: Vector2i, cx: int, cy: int) -> int:
	var lx := u.x - cx * LandMap.CHUNK
	var ly := u.y - cy * LandMap.CHUNK
	if lx < 0 or ly < 0 or lx >= LandMap.CHUNK or ly >= LandMap.CHUNK:
		return 0
	var n := 0
	var t := Painter.T            # (40 since version 115)
	for j in t:
		for i in t:
			if a.get_pixel(lx * t + i, ly * t + j) != b.get_pixel(lx * t + i, ly * t + j):
				n += 1
	return n


## A tile of rock near the cave mouth, with open ground beside it.
func _rock_near(m: LandMap) -> Vector2i:
	for r in range(3, 40):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var t := m.mouth + Vector2i(i, j)
				if m.is_rock(t.x, t.y) and m.walkable(t.x + 1, t.y) and m.veil_at(t.x, t.y) < 0 and not m.fixed(t.x, t.y):
					return t
	return m.mouth


# --- The map painted while the game changes it (version 133, Darren: "fix map painting crash") ----------------

const RACE_ROUNDS := 12
const RACE_CHUNKS := 1        # chunks out from the dug spot each way: 3 x 3 painted at once


## Version 168: nowhere in the Hound Den's maze, wherever in it somebody stands. (One shut the tunnel between two players
## there, and the narrow ways of it were where most of them would have come down.)
func _not_in_the_den() -> void:
	var g = _game(SEED, true)
	await _frames(4)
	var q = g.player
	var asked := 0
	var crossed := 0
	var fell: Array = []
	var k := 0
	for t: Vector2i in g.den.inside:
		k += 1
		if not g.events._cross(t, Vector2i(1, 0)).is_empty() or not g.events._cross(t, Vector2i(0, 1)).is_empty():
			crossed += 1
		if k % 9 != 0:
			continue
		asked += 1
		q.global_position = Nav.middle_of(t)
		for u: Vector2i in g.events.slide_spot(q).get("tiles", []):
			if g.den.inside.has(u) or g.foes.nav.blocked.has(u.y * LandMap.SIZE + u.x):
				fell.append(u)
	_check(asked > 50 and crossed == 0 and fell.is_empty(), "no rockslide comes down in the Hound Den's maze (%d places asked, %s)" % [asked, str(fell)])
	g.queue_free()
	await _frames(3)


func _paint_race() -> void:
	LIVE = OS.get_cmdline_user_args().has("live")
	var m: LandMap = WholeLand.make(SEED)["map"]
	var t := _rock_near(m)
	var c := Vector2i(t.x / LandMap.CHUNK, t.y / LandMap.CHUNK)
	# A copy for a painter sees the land as it was when it was taken, whatever the game does after.
	var f: LandMap = m.frozen()
	var was := m.kind(t.x, t.y)
	var things := f.things_in(c.x, c.y).size()
	m.dig(t.x, t.y)
	var stump := {"n": "pine_stump", "x": t.x * LandMap.TILE_PX + 8, "y": t.y * LandMap.TILE_PX + 15}
	m.add_thing(stump)
	_check(f.kind(t.x, t.y) == was and m.kind(t.x, t.y) == LandMap.FLOOR, "a painter's copy of the land keeps the tile as it was when the copy was taken; the land itself is dug")
	_check(f.things_in(c.x, c.y).size() == things and m.things_in(c.x, c.y).size() == things + 1, "and keeps the things as they stood (%d), while the land has the new stump (%d)" % [f.things_in(c.x, c.y).size(), m.things_in(c.x, c.y).size()])
	m.remove_thing(stump)
	_check(m.things_in(c.x, c.y).size() == things and not m.added.has(stump), "taking the stump away again leaves the land's list as it was")
	_check(f.seed_value == m.seed_value and f.sites.size() == m.sites.size() and f.veins_in(c.x, c.y).size() == m.veins_in(c.x, c.y).size(), "the copy has the seed, the places and the ore seams")
	# Then the race itself: the chunks round a stretch of rock painted again and again on other threads, while
	# the main thread digs it, lets rock slide back onto it, and stands and takes away stumps there, as the
	# test bot's overnight run did for hours (it saw "Out of bounds get index" 14 times there).
	var catcher := Catcher.new()
	OS.add_logger(catcher)
	var spots: Array = []
	for j in range(-6, 7):
		for i in range(-6, 7):
			var u := t + Vector2i(i, j)
			if m.inside(u.x, u.y) and m.veil_at(u.x, u.y) < 0 and not m.fixed(u.x, u.y) and (m.is_rock(u.x, u.y) or m.walkable(u.x, u.y)):
				spots.append(u)
	var painted := 0
	var started := Time.get_ticks_msec()
	for r in RACE_ROUNDS:
		var jobs: Array = []
		for cj in range(-RACE_CHUNKS, RACE_CHUNKS + 1):
			for ci in range(-RACE_CHUNKS, RACE_CHUNKS + 1):
				var at := c + Vector2i(ci, cj)
				var src: LandMap = m if LIVE else m.frozen()
				jobs.append(WorkerThreadPool.add_task(func():
					var ore: Array = []
					var img := Painter.paint(src, at.x, at.y, ore)
					LandLight.make(src, at.x, at.y, ore, not img.has_meta("painted"))))
		# While they paint: change the land under them, many times.
		var k := 0
		while not jobs.all(func(id): return WorkerThreadPool.is_task_completed(id)):
			var u: Vector2i = spots[(r * 31 + k * 7) % spots.size()]
			if m.is_rock(u.x, u.y):
				m.dig(u.x, u.y)
			elif m.walkable(u.x, u.y):
				m.fill(u.x, u.y)
			if k % 2 == 0:
				stump = {"n": "pine_stump", "x": u.x * LandMap.TILE_PX + 8, "y": u.y * LandMap.TILE_PX + 15}
				m.add_thing(stump)
			else:
				m.remove_thing(stump)
			k += 1
		for id in jobs:
			WorkerThreadPool.wait_for_task_completion(id)
		if k % 2 == 1:
			m.remove_thing(stump)
		painted += jobs.size()
	OS.remove_logger(catcher)
	print("  painted %d chunks in %d rounds (%.1f s) while the land changed under them%s; errors: %d" % [painted, RACE_ROUNDS, (Time.get_ticks_msec() - started) / 1000.0, " (FROM THE LIVE MAP)" if LIVE else "", catcher.errors.size()])
	for e in catcher.errors.slice(0, 5):
		print("    " + str(e))
	_check(catcher.errors.is_empty(), "painting the land on other threads while the game digs, fills and stands things on it gives no errors (%d)" % catcher.errors.size())
