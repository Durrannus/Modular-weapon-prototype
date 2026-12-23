extends SceneTree
## The land's events (version 74): the rockslide and the ember fall, one at a time, each marked on the maps.
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_events.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Events := preload("res://scripts/highlands/events.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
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
	await _embers()
	await _paint_race()
	print("%s  the Highlands' events: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _rules() -> void:
	_check(Events.EVERY_MIN == 360.0 and Events.EVERY_MAX == 600.0, "an event every 6 to 10 minutes")
	Lab.setup()
	for key in ["EVERY_MIN", "EVERY_MAX", "SLIDE_HIT", "EMBER_NIGHTS", "EMBERS", "EMBER_MEMORY", "EMBERS_FOR_HEART", "HEART_HEALTH", "HEARTS_MOST"]:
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
	_check(ev.start_slide(q) and ev.running == "slide" and ev.started == 1, "a rockslide starts")
	_check(g.loot.said == str(Events.WORDS["slide"]), "a line says so first (%s)" % g.loot.said)
	var tiles: Array = ev.slide["tiles"]
	var marks: Array = ev.marks()
	_check(marks.size() == 1 and str(marks[0][1]) == "slide" and (marks[0][0] as Vector2).distance_to(ev.slide["middle"] / TILE) < 0.01, "the maps mark it")
	_check(not ev.start_embers() and not ev.start_slide(q) and ev.started == 1, "one event at a time")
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
	var n := WorldGen.make(SEED)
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
	var painted_bare := Painter.paint(WorldGen.make(SEED), cx, cy)     # (the land before the slide)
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
	var again := WorldGen.make(SEED)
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
	var n2 := WorldGen.make(SEED)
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
	_check(ev.running == "slide" or ev.next_in == Events.RETRY, "switched on, an event comes when its time is up (%s)" % ev.running)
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


# --- Ember fall ------------------------------------------------------------------------------

func _embers() -> void:
	var g = _game(SEED)
	await _frames(3)
	var q = g.player
	var ev = g.events
	var map: LandMap = g.map
	var purse = g.loot.purses[0]
	q.unhurt = true
	var day := LandLight.day_len()
	# By day nothing falls; at dusk, on its nights, the embers do (after the night's own line).
	ev.on = true
	ev.next_in = 99999.0
	Events.EMBER_NIGHTS = 1.0
	LandLight.clock = day * 0.3
	await _frames(5)
	_check(ev.running == "", "by day no embers")
	LandLight.clock = day * 0.6 - 0.3
	var t := await _wait(func(): return ev.running == "embers", int((0.3 + Events.AFTER_NIGHT) * 60.0) + 60)
	_check(t >= 0 and g.loot.said == str(Events.WORDS["embers"]), "at dusk embers fall, and a line says so (%s)" % g.loot.said)
	_check(t >= int(Events.AFTER_NIGHT * 60.0) - 5, "once the dusk's own line has been read (%.1f s)" % (float(t) / 60.0))
	LandLight.fixed = 1.0
	var spots: Array = ev.embers.map(func(e): return e["tile"])
	_check(spots.size() == Events.EMBERS, "%d of them" % spots.size())
	var me := Nav.tile_of(q.global_position)
	var fine := true
	var why: Array = []
	for k in spots.size():
		var u: Vector2i = spots[k]
		if not map.walkable(u.x, u.y) or not ev._open(u) or Snow.depth(map, float(u.x) + 0.5, float(u.y) + 0.5) > 0.0:
			fine = false
			why.append("%s not open moor" % str(u))
		var d := Vector2(u - me).length()
		if d < Events.EMBER_NEAR - 1.0 or d > Events.EMBER_FAR + 1.0:
			fine = false
			why.append("%s %.2f tiles away" % [str(u), d])
		for j in k:
			if Vector2(u - (spots[j] as Vector2i)).length() < Events.EMBER_APART:
				fine = false
				why.append("%s by %s" % [str(u), str(spots[j])])
	_check(fine, "on open moor, near but not on top of the squad, apart, never in the snow %s" % str(why))
	_check(ev.marks().is_empty(), "while they are still coming down there is nothing to mark")
	t = await _wait(func(): return ev.marks().size() == spots.size(), int((Events.EMBER_AHEAD + Events.EMBER_FALL + 0.7 * float(Events.EMBERS)) * 60.0) + 60)
	_check(t >= 0, "once they lie on the land, the maps mark every one")
	_check(ev.embers.all(func(e): return e["node"] != null and is_instance_valid(e["node"]) and e["node"].landed), "each glows where it lies")
	var lit := LandLight.extra.filter(func(l): return bool(l.get("ember", false)))
	_check(lit.size() == spots.size(), "and lights the ground round it in the dark (%d lights)" % lit.size())
	_check(not ev.start_slide(q), "one event at a time: no rockslide while the embers lie there")
	# Picked up: Memory for everybody, and an ember towards an Ember heart.
	var mem: int = purse.memory
	var first: Dictionary = ev.embers[0]
	q.global_position = first["at"]
	q.reset_physics_interpolation()
	await _frames(3)
	_check(not ev.embers.has(first) and ev.marks().size() == spots.size() - 1, "walk over one and it is picked up, its mark gone")
	_check(purse.memory == mem + Events.EMBER_MEMORY, "it gives %d Memory (%d)" % [Events.EMBER_MEMORY, purse.memory - mem])
	_check(purse.embers == 1 and g.loot.said == str(Events.WORDS["ember"]) % [1, Events.EMBERS_FOR_HEART], "and an ember towards a heart (%s)" % g.loot.said)
	# Enough of them: an Ember heart, more health for good.
	var was_max: float = q.max_hp
	purse.embers = Events.EMBERS_FOR_HEART - 1
	var second: Dictionary = ev.embers[0]
	q.global_position = second["at"]
	q.reset_physics_interpolation()
	await _frames(3)
	_check(purse.hearts == 1 and purse.embers == 0, "%d embers make an Ember heart" % Events.EMBERS_FOR_HEART)
	_check(is_equal_approx(q.max_hp, was_max + Events.HEART_HEALTH), "it is %.0f more health (%.0f, was %.0f)" % [Events.HEART_HEALTH, q.max_hp, was_max])
	_check(g.loot.said == str(Events.WORDS["heart"]) % roundi(Events.HEART_HEALTH), "and says so (%s)" % g.loot.said)
	await _frames(30)
	_check(is_equal_approx(q.max_hp, was_max + Events.HEART_HEALTH), "it stays")
	var rows: Array = g.packs.stats_of(0)
	var row: Array = rows.filter(func(r): return str(r[0]) == "Ember hearts")
	_check(not row.is_empty() and str(row[0][1]) == "1 of %d" % Events.HEARTS_MOST, "the equipment page shows it (%s)" % str(row))
	var data: Dictionary = g.loot.purse_data(0)
	_check(int(data.get("hearts", -1)) == 1 and int(data.get("embers", -1)) == 0, "the character keeps it (%s)" % str(data))
	purse.hearts = 0
	purse.embers = 3
	g.loot.set_purse_data(0, data)
	_check(purse.hearts == 1 and purse.embers == 0, "and has it again when loaded")
	g.loot.set_purse_data(0, {"hearts": -4, "embers": "x"})
	_check(purse.hearts == 0 and purse.embers == 0, "(rubbish in the save is not believed)")
	purse.hearts = Events.HEARTS_MOST
	purse.embers = 0
	var third: Dictionary = ev.embers[0]
	q.global_position = third["at"]
	q.reset_physics_interpolation()
	await _frames(3)
	_check(purse.hearts == Events.HEARTS_MOST and purse.embers == 0, "never more than %d hearts" % Events.HEARTS_MOST)
	purse.hearts = 1
	# Dawn: the rest go out.
	var left_nodes: Array = ev.embers.map(func(e): return e["node"])
	LandLight.fixed = -1.0
	LandLight.clock = day * 0.9 + 0.1
	await _frames(5)
	_check(ev.running == "" and ev.embers.is_empty() and ev.marks().is_empty(), "at dawn the rest go out, and their marks with them")
	_check(not LandLight.extra.any(func(l): return bool(l.get("ember", false))), "and their light")
	t = await _wait(func(): return g.loot.said == str(Events.WORDS["out"]), int(Events.AFTER_NIGHT * 60.0) + 30)
	_check(t >= 0, "a line says so, after the dawn's own")
	_check(left_nodes.all(func(nd): return not is_instance_valid(nd)), "they fade away")
	# No embers on a night that is not one of theirs, nor while a rockslide runs.
	Events.EMBER_NIGHTS = 0.0
	LandLight.clock = day * 0.6 - 0.2
	await _frames(int(Events.AFTER_NIGHT * 60.0) + 40)
	_check(ev.running == "", "on other nights none fall")
	Events.EMBER_NIGHTS = 0.6
	ev.on = false
	g.world_save = {}
	g.queue_free()
	await _frames(3)
	_check(not LandLight.extra.any(func(l): return bool(l.get("ember", false))), "leaving the Highlands leaves no ember light behind")
	LandLight.reset()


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


func _paint_race() -> void:
	LIVE = OS.get_cmdline_user_args().has("live")
	var m: LandMap = WorldGen.make(SEED)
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
