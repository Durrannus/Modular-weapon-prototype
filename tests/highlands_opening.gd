extends SceneTree
## OPENING A WORLD WHILE THE LOADING SCREEN PLAYS (version 141): the land laid on a thread of its own and the first
## view painted before the game's nodes are made (scripts/highlands/opening.gd) must give exactly the land, the plans
## and the pictures that opening it in one go gives. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_opening.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Opening := preload("res://scripts/highlands/opening.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const Save := preload("res://scripts/save.gd")
const Art := preload("res://scripts/art.gd")
const Boot := preload("res://scripts/boot.gd")
const Forging := preload("res://scripts/ui/forging.gd")

const SEEDS := [424242, 123456]

var fails := 0
var checks := 0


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


func _game(seed_value: int, world := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.world_save = world
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	return g


## Everything about a land that a save does not hold and a player would notice: the tiles, what stands and lies on
## them, and the plans of what is found where.
func _land(g) -> Dictionary:
	var m: LandMap = g.map
	return {"mark": m.mark(), "spawn": m.spawn, "mouth": m.mouth, "region": m.region, "tries": m.tries,
		"chests": var_to_str(g.chest_plan).md5_text(), "folk": var_to_str(g.folk_plan).md5_text(),
		"finds": var_to_str(g.find_plan).md5_text(), "stations": var_to_str(g.station_spots).md5_text(),
		"crown": var_to_str(g.crown_plan.get("rooms", [])).md5_text() + var_to_str(g.crown_plan.get("corner", 0)).md5_text(),
		"relaid": g.relaid, "seed": g.world_seed}


## The pictures up now, chunk key -> the md5 of each one's pixels (its marks in the alpha too).
func _pictures(g) -> Dictionary:
	var out := {}
	for key in g.land.chunks:
		var s = g.land.chunks[key]["sprite"]
		if s != null:
			out[key] = (s as Sprite2D).texture.get_image().get_data().hex_encode().md5_text()
	return out


## The nearest rock tiles to `from` that can be dug and have open ground beside them.
func _rock_near(m: LandMap, from: Vector2i, want: int) -> Array:
	var out: Array = []
	for r in range(1, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r or out.size() >= want:
					continue
				var t := from + Vector2i(dx, dy)
				if m.is_rock(t.x, t.y) and not m.fixed(t.x, t.y) and (not m.is_rock(t.x, t.y + 1) or not m.is_rock(t.x - 1, t.y) or not m.is_rock(t.x + 1, t.y)):
					out.append(t)
	return out


func _saved_game(world: Dictionary, character: Dictionary):
	var g = _game(SEEDS[0], world.duplicate(true))
	g.characters = [character.duplicate(true)]
	return g


func _played_world() -> void:
	var was: String = Save.root
	Save.root = "user://test_saves_opening"
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [Save.root, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	var e = _saved_game(Save.fresh(Save.WORLDS), Save.fresh(Save.CHARACTERS))
	root.add_child(e)
	await _frames(3)
	var m: LandMap = e.map
	var dug := _rock_near(m, Vector2i(m.spawn), 3)
	for t in dug:
		e.tools._break(0, {"tile": t, "kind": m.kind(t.x, t.y), "fixed": false, "at": Vector2(t) * LandView.TILE}, ["stone", 1])
	var tree := {}
	var best := INF
	for t in m.things:
		if e.tools.thing_class(t) == "pine":
			var d := Vector2(float(t["x"]), float(t["y"])).distance_to(Vector2(m.spawn) * float(LandMap.TILE_PX))
			if d < best:
				best = d
				tree = t
	var foot := Vector2i(int(tree.get("x", 0)), int(tree.get("y", 0)))
	if not tree.is_empty():
		e.tools._break(0, {"thing": tree, "class": "pine"}, ["wood", 2])
	m.age += 300.0
	await _frames(3)
	_check(dug.size() == 3 and not tree.is_empty() and e.save_now(true), "(a world with three tiles dug by the cave and its nearest tree felled is saved)")
	var world := Save.read(Save.WORLDS, str(e.world_save.get("id", "")))
	var character := Save.read(Save.CHARACTERS, str(e.characters[0].get("id", "")))
	e.queue_free()
	await _frames(3)
	_check(not world.is_empty() and not character.is_empty(), "(and read back)")
	# In one go.
	var a = _saved_game(world, character)
	root.add_child(a)
	var land_a := _land(a)
	var pics_a := _pictures(a)
	var is_dug := true
	for t in dug:
		is_dug = is_dug and not a.map.is_rock(t.x, t.y)
	var stump := false
	for t in a.map.things:
		if int(t["x"]) == foot.x and int(t["y"]) == foot.y and a.tools.is_stump(str(t["n"])):
			stump = true
	_check(is_dug and stump, "the saved world, opened in one go, has its dug tiles and the felled tree's stump")
	a.queue_free()
	await _frames(3)
	# In parts.
	var b = _saved_game(world, character)
	var job := Opening.new()
	job.start(b)
	while not job.tick():
		await process_frame
	var painted: int = b.first_view.size()
	root.add_child(b)
	_check(painted > 0 and b.first_view_used == painted, "a played world: every picture painted beforehand is still used once its save is all read (%d of %d)" % [b.first_view_used, painted])
	var land_b := _land(b)
	for k in land_a:
		_check(land_a[k] == land_b[k], "a played world: the same %s both ways" % k)
	var pics_b := _pictures(b)
	var same := pics_a.size() == pics_b.size()
	for key in pics_a:
		if pics_b.get(key, "") != pics_a[key]:
			same = false
	_check(same, "a played world: every picture of the first view is the same both ways (%d chunks)" % pics_a.size())
	var near := false
	for t in dug:
		for key in LandView._chunks_of(t):
			near = near or pics_b.has(key)
	_check(near, "(and the dug tiles are in that first view)")
	b.queue_free()
	await _frames(3)
	Save.root = was


## By the clock (without a window frames go by far faster than real time): until `cond` holds, `limit` seconds at most.
func _until(cond: Callable, limit := 120.0) -> bool:
	var from := Time.get_ticks_msec()
	while not cond.call():
		if float(Time.get_ticks_msec() - from) / 1000.0 > limit:
			return false
		await process_frame
	return true


func _front_door() -> void:
	var boot = Boot.new()
	root.add_child(boot)
	await _frames(3)
	_check(is_instance_valid(boot.title), "(the front door opens on the title)")
	boot._start("highlands", [PlayerInput.make("script")])
	await _frames(4)
	var screen = boot.forging
	_check(is_instance_valid(screen) and boot.making != null and boot.game == null and not is_instance_valid(boot.title),
		"the front door: the walker's screen is up and the game is not in the tree while its land is made")
	_check(screen.who == "man" and screen._walk != null and screen._strip != null and screen._back != null and screen.tip in Forging.TIPS,
		"the walker is Player 1's body, on the kit's strip of path, over the title's picture, with a tip under it")
	_check(screen.words() == "Laying out the Greystone Highlands", "a world with no name of its own: \"%s\"" % screen.words())
	var first: int = screen.frame()
	var stages := {}
	var steps := {}
	while boot.making != null and boot.game == null:
		stages[boot.making.stage] = true
		steps[screen._shown] = true
		await process_frame
	_check(stages.has("land") and stages.has("paint"), "frames went by in both stages: the land on its thread, the first view on the painting threads (%s)" % str(stages.keys()))
	_check(screen.frame() > first + 4 and steps.size() > 4, "and the walker went on walking through them (%d steps drawn)" % steps.size())
	var to_cream: bool = is_instance_valid(screen) and screen.leaving >= 0.0 and boot.game == null
	_check(await _until(func(): return boot.game is Highlands), "then the game is in the tree")
	var g = boot.game
	_check(g.first_view_used > 0 and boot.open_times.has("land") and boot.open_times.has("paint"), "with its first view painted beforehand (%d pictures; %s)" % [g.first_view_used, str(boot.open_times)])
	_check(to_cream and g.ui.fade_color == Forging.CREAM, "the walker's screen went to the cream the game fades in from first")
	await _frames(3)
	_check(not is_instance_valid(boot.forging), "and is gone")
	# Back to the title half way through making a world: nothing of it arrives later.
	boot._show_title()
	await _frames(3)
	boot._start("highlands", [PlayerInput.make("script")])
	await _frames(6)
	var job = boot.making
	_check(job != null and job.stage == "land", "(a second world is being made)")
	boot._show_title()
	_check(await _until(func(): return boot.making == null, 60.0), "back to the title while a world is made: the work is waited for and given up")
	await _frames(30)
	_check(boot.game == null and is_instance_valid(boot.title) and not is_instance_valid(boot.forging) and job != null and job.stage == "idle" and job._thread == null,
		"and no game arrives afterwards")
	# A saved world says its own name, and one laid out again says so.
	var named = Forging.new()
	named.world_name = "World 3"
	_check(named.words() == "Laying out World 3", "a saved world's name is on the screen (\"%s\")" % named.words())
	named.older = true
	_check(named.words() == "Laying out World 3 again", "and that an older world is laid out again (\"%s\")" % named.words())
	named.free()
	boot.queue_free()
	await _frames(3)
	paused = false


func _run() -> void:
	await physics_frame
	_check(Opening.in_flight() == maxi(LandView.pool_threads() - 1, 1) and Opening.in_flight() < maxi(LandView.pool_threads(), 2),
		"the first view's pictures never take every thread of the pool: one is left for the engine's own tick (%d of %d)" % [Opening.in_flight(), LandView.pool_threads()])
	for seed_value in SEEDS:
		# 1. In one go, as the checks and every version before this opened a world.
		var a = _game(seed_value)
		root.add_child(a)
		_check(a.first_view_used == 0, "%d: opened in one go, no picture was painted beforehand" % seed_value)
		var land_a := _land(a)
		var pics_a := _pictures(a)
		_check(pics_a.size() >= 6, "%d: the first view is up when the game is (%d chunks)" % [seed_value, pics_a.size()])
		a.queue_free()
		await _frames(3)
		# 2. In parts: the land on its own thread, the first view on the painting threads, then the nodes.
		var b = _game(seed_value)
		var job := Opening.new()
		job.start(b)
		_check(job.stage == "land" and not b.is_inside_tree(), "%d: the land is laid before the game is in the tree" % seed_value)
		var turns := 0
		while not job.tick():
			turns += 1
			await process_frame
		_check(turns >= 2, "%d: the main thread went on turning while the land was made (%d frames)" % [seed_value, turns])
		_check(job.stage == "done" and job.times.has("land") and job.times.has("paint"), "%d: both stages were timed" % seed_value)
		var wanted := Opening.first_chunks(b.map)
		_check(b.first_view.size() == wanted.size() and wanted.size() == pics_a.size(),
			"%d: the pictures painted beforehand are the chunks the view wants first (%d painted, %d wanted, %d shown in one go)" % [seed_value, b.first_view.size(), wanted.size(), pics_a.size()])
		var painted: int = b.first_view.size()
		root.add_child(b)
		_check(b.first_view_used == painted and painted > 0, "%d: every one of them went up (%d of %d)" % [seed_value, b.first_view_used, painted])
		_check(b.land._asked.is_empty() and b.land._asks == painted, "%d: and the view asked for no picture of its own to start (%d jobs for %d chunks)" % [seed_value, b.land._asks, painted])
		var land_b := _land(b)
		for k in land_a:
			_check(land_a[k] == land_b[k], "%d: the same %s both ways" % [seed_value, k])
		var pics_b := _pictures(b)
		var same := pics_a.size() == pics_b.size()
		for key in pics_a:
			if pics_b.get(key, "") != pics_a[key]:
				same = false
		_check(same, "%d: every picture of the first view is the same, pixel for pixel, both ways (%d chunks)" % [seed_value, pics_a.size()])
		# 3. A picture painted beforehand is not used once the land has changed.
		b.queue_free()
		await _frames(3)
		var c = _game(seed_value)
		var job_c := Opening.new()
		job_c.start(c)
		job_c.finish()
		var spot := Vector2i(c.map.spawn) + Vector2i(3, 0)
		c.map.set_kind(spot.x, spot.y, LandMap.FLOOR)
		root.add_child(c)
		_check(c.first_view_used == 0, "%d: the land changed after its first view was painted: none of those pictures is shown" % seed_value)
		var fresh := LandView.paint_one(c.map.frozen(), int(wanted[0].x), int(wanted[0].y))
		var up = c.land.chunks[LandMap.chunk_key(int(wanted[0].x), int(wanted[0].y))]["sprite"]
		_check(up != null and (up as Sprite2D).texture.get_image().get_data() == (fresh[0] as Image).get_data(), "%d: what is shown then is the land as it is now" % seed_value)
		c.queue_free()
		await _frames(3)
	# 5. A world that was played in and saved: what was dug and felled is in the land laid on the thread, so the
	# pictures painted beforehand are still used, and they show it.
	await _played_world()
	# 6. Through the game's own front door, behind the walker.
	await _front_door()
	# 4. A job given up half way leaves nothing running.
	var d = _game(SEEDS[0])
	var job_d := Opening.new()
	job_d.start(d)
	job_d.abandon()
	_check(job_d.stage == "idle" and job_d._thread == null and job_d._flying.is_empty(), "a job given up waits for its thread and leaves no painting behind")
	d.free()
	print("%s  %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)
