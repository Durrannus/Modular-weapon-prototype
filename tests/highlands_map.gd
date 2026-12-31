extends SceneTree
## Darren's notes after playing version 55 (version 56): the player drawn smaller, walking slower, every blow doing
## less, the small map in the corner with the land that has been seen, the whole map on M, and the role trees drawn
## as trees. Version 57: the lab's map switch (Darren: "add map reveal to the lab and click on it to teleport. can only
## teleport to ground walkable"). Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_map.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Charts := preload("res://scripts/highlands/charts.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Trees := preload("res://scripts/ui/trees_page.gd")
const ForgeHall := preload("res://scripts/ui/forge_hall.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0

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


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	await _rules()
	if OS.get_cmdline_user_args().has("marks"):       # (these alone: -- marks)
		await _small_marks()
		await _clear_marks()
		_hills()
		print("%d checks, %d failed" % [checks, fails])
		quit(1 if fails > 0 else 0)
		return
	await _map()
	await _whole_map()
	await _saved()
	await _lab_map()
	await _icons()
	await _small_marks()
	await _clear_marks()
	_hills()
	_trees()
	print("%s  the Highlands' map, Darren's version 55 notes and the lab's map switch: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, players := 1, save := {}, foes := false):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	g.queue_free()
	await _frames(30)
	paused = false


## A controller's right stick clicked in, or let go.
func _stick(down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = JOY_BUTTON_RIGHT_STICK
	e.pressed = down
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


# --- Smaller, slower, softer ----------------------------------------------------------------------

func _rules() -> void:
	var g = _game(5601)
	await _frames(5)
	var p = g.players[0]
	_check(is_equal_approx(PlayerScript.SIZE, Highlands.PLAYER_SIZE) and Highlands.PLAYER_SIZE < 1.0, "in the Highlands the player is drawn smaller (%.2f)" % PlayerScript.SIZE)
	_check(is_equal_approx(p.body_circle.radius, PlayerScript.RADIUS * Highlands.PLAYER_SIZE), "and their body is as much smaller (radius %.1f)" % p.body_circle.radius)
	_check(is_equal_approx(p.trail_layer.scale.x, Highlands.PLAYER_SIZE) and is_equal_approx(p.weapon_group.scale.x, Highlands.PLAYER_SIZE), "the swing and the weapon are drawn to match")
	_check(is_equal_approx(p._hit_reach(), (p._reach_px() + PlayerScript.REACH_MARGIN) * Highlands.PLAYER_SIZE), "and the swing reaches as far as it is drawn")
	_check(PlayerScript.RADIUS * 2.0 * Highlands.PLAYER_SIZE < TILE, "the player is narrower than a tile (%.0f of %.0f world units)" % [PlayerScript.RADIUS * 2.0 * Highlands.PLAYER_SIZE, TILE])
	_check(is_equal_approx(PlayerScript.PACE, Highlands.PLAYER_PACE) and Highlands.PLAYER_PACE < 1.0, "the player walks slower (%.2f of before)" % PlayerScript.PACE)
	# Walk right for a second on open ground and see how far it goes.
	var m: LandMap = g.map
	var start: Vector2 = p.global_position
	p.input.move = Vector2.RIGHT
	await _frames(60)
	p.input.move = Vector2.ZERO
	var went: float = p.global_position.x - start.x
	_check(went > 0.0 and went <= PlayerScript.MOVE_SPEED * Highlands.PLAYER_PACE * 1.1, "a second's walk goes no further than the slower pace (%.0f world units)" % went)
	_check(is_equal_approx(SwingBuild.DAMAGE_SHARE, Highlands.DAMAGE_DEALT) and Highlands.DAMAGE_DEALT < 1.0, "the squad's blows do less (%.2f)" % SwingBuild.DAMAGE_SHARE)
	var b: Dictionary = g.builds[0].compute()
	SwingBuild.DAMAGE_SHARE = 1.0
	var full: Dictionary = g.builds[0].compute()
	SwingBuild.DAMAGE_SHARE = Highlands.DAMAGE_DEALT
	_check(is_equal_approx(float(b["damage"]), float(full["damage"]) * Highlands.DAMAGE_DEALT), "and the forge's own numbers say so (%.1f of %.1f)" % [float(b["damage"]), float(full["damage"])])
	_check(is_equal_approx(PlayerScript.HURT_SHARE, Highlands.DAMAGE_TAKEN) and Highlands.DAMAGE_TAKEN < 1.0, "enemies' blows do less too (%.2f)" % PlayerScript.HURT_SHARE)
	var hp: float = p.hp
	p.take_damage(10.0, p.global_position + Vector2(40, 0))
	_check(is_equal_approx(hp - p.hp, 10.0 * Highlands.DAMAGE_TAKEN), "a blow of 10 takes %.1f" % (hp - p.hp))
	# The lab's sliders change them while the game runs.
	Highlands.PLAYER_SIZE = 1.0
	g.lab_changed()
	_check(is_equal_approx(PlayerScript.SIZE, 1.0) and is_equal_approx(p.body_circle.radius, PlayerScript.RADIUS) and is_equal_approx(p.trail_layer.scale.x, 1.0), "the lab's size slider takes effect at once")
	Highlands.PLAYER_SIZE = 0.75
	g.lab_changed()
	await _leave(g)
	_check(is_equal_approx(PlayerScript.SIZE, 1.0) and is_equal_approx(PlayerScript.PACE, 1.0) and is_equal_approx(SwingBuild.DAMAGE_SHARE, 1.0) and is_equal_approx(PlayerScript.HURT_SHARE, 1.0), "leaving the Highlands puts the arena and the cave back as they were")


# --- The small map -----------------------------------------------------------------------------

func _map() -> void:
	var g = _game(5602)
	await _frames(12)
	var c = g.charts
	_check(c != null, "the Highlands have a map")
	if c == null:
		await _leave(g)
		return
	var m: LandMap = g.map
	var p = g.players[0]
	var at: Vector2i = Vector2i((p.global_position / TILE).floor())
	_check(c.seen(at.x, at.y), "the land where the player stands has been seen")
	_check(c.seen(at.x + 18, at.y) and c.seen(at.x - 18, at.y) and c.seen(at.x, at.y + 10), "and the land on the screen around them")
	_check(not c.seen(at.x + 60, at.y) and not c.seen(at.x, at.y + 40), "but not the land two screens away")
	var before: int = c.seen_count()
	_check(before > 600 and before < 1400, "about a screen's worth has been seen (%d tiles)" % before)
	# Somewhere far off, seen once the screen is there.
	c.reveal(Vector2(at + Vector2i(90, 0)) * TILE)
	_check(c.seen(at.x + 90, at.y) and c.seen_count() > before, "the map remembers what has been on the screen")
	var r: Rect2 = c.rect()
	_check(r.end.x <= 640.0 - 9.0 and r.position.y >= 9.0 and r.size == Vector2(Charts.VIEW, Charts.VIEW), "the small map is in the top right corner (%s)" % str(r))
	var track: Vector2 = g.folk.track_at()
	_check(track.y > r.end.y, "the quests are listed under it")
	var corners: Array = g.folk.hud_corners()
	_check(corners.any(func(x): return (x as Rect2).encloses(r)), "and the far-off smoke keeps clear of it")
	# Digging shows on the map.
	var from := m.dug.size()
	var rock := Vector2i(-1, -1)
	for dy in range(-12, 13):
		for dx in range(-20, 21):
			if rock.x < 0 and LandMap.rocky(m.kind(at.x + dx, at.y + dy)) and not m.fixed(at.x + dx, at.y + dy):
				rock = Vector2i(at.x + dx, at.y + dy)
	_check(rock.x >= 0, "(there is rock on the screen to dig)")
	if rock.x >= 0:
		m.dig(rock.x, rock.y)
		await _frames(2)
		_check(m.dug.size() == from + 1 and c.kinds_img.get_pixel(rock.x - LandMap.LOW, rock.y - LandMap.LOW).r8 == LandMap.FLOOR, "a dug tile is dug floor on the map")
	# Shown while playing; put away while a screen stops the game.
	await _frames(2)
	_check(c.corner.visible, "the small map shows while the game is played")
	g.packs.open(0)
	await process_frame
	await process_frame
	_check(not c.corner.visible, "and is put away while the inventory is open")
	g.packs.close(0)
	await _frames(2)
	# Two players: under the second player's bars.
	await _leave(g)
	var g2 = _game(5602, 2)
	await _frames(12)
	var r2: Rect2 = g2.charts.rect()
	_check(r2.position.y >= 74.0, "with two players it is under the second player's bars (%s)" % str(r2))
	_check(g2.folk.track_at().y > r2.end.y, "and the quests under it")
	await _leave(g2)


# --- The whole map, on M ---------------------------------------------------------------------

func _whole_map() -> void:
	var g = _game(5603)
	await _frames(12)
	var c = g.charts
	_check(not c.is_open and not paused, "the whole map starts closed")
	c._input(_key(KEY_M))
	_check(c.is_open and paused, "M opens the whole map and the game stands still")
	_check(not g.packs.can_open(0), "the inventory cannot open over it")
	var shown: Rect2 = c.shown_tiles()
	var p = g.players[0]
	var at: Vector2 = p.global_position / TILE
	_check(shown.has_point(at) and shown.has_point(Vector2(g.map.mouth)), "it shows the land that has been seen, with the player and the cave in it")
	# (Version 161: on paper the rock is brown ink; the small map keeps its own colours.)
	await process_frame
	var ink: Image = (c.mat.get_shader_parameter("palette") as Texture2D).get_image()
	var small_ink: Image = (c.corner_mat.get_shader_parameter("palette") as Texture2D).get_image()
	for kind in [LandMap.ROCK, LandMap.TIN, LandMap.COPPER]:
		var col: Color = ink.get_pixel(kind, 0)
		_check(col.r > col.g and col.g > col.b, "land of kind %d is brown on the paper map (%s)" % [kind, col.to_html(false)])
		_check(small_ink.get_pixel(kind, 0).to_html(false) == str(c.COLOURS[kind]), "and as it was on the small one")
	var a: Rect2 = c.area()
	# (While Pip is caged the whole map also takes in the Roost's smoke, far off: version 59. Without it:)
	_check(c.smoke_tile() != Vector2.INF and shown.has_point(c.smoke_tile()), "while Pip is caged it takes in the Roost's smoke too")
	var was: int = g.folk.pip
	g.folk.pip = 2
	var small: Rect2 = c.shown_tiles()
	g.folk.pip = was
	_check(minf(a.size.x / small.size.x, a.size.y / small.size.y) >= 3.0 - 0.001, "a small seen land is drawn big (three pixels a tile at least)")
	await process_frame
	c._input(_key(KEY_M))
	_check(c.is_open, "(a press the moment it opens does not shut it)")
	c.clock += 1.0
	c._input(_key(KEY_M))
	_check(not c.is_open and not paused, "M again closes it and the game goes on")
	c._input(_key(KEY_M))
	c.clock += 1.0
	c._input(_key(KEY_ESCAPE))
	_check(not c.is_open and not paused, "Esc closes it too")
	g.packs.open(0)
	c._input(_key(KEY_M))
	_check(not c.is_open, "M does nothing while the inventory is open")
	g.packs.close(0)
	await _frames(2)
	# Version 138 (the Overseer's pick, shown to Darren): on a controller HOLDING the right stick opens the whole map;
	# a tap still swaps the weapon, now when the stick is let go.
	_check(g.can_swap and c.can_swap, "(a new character carries every weapon, so the right stick swaps)")
	var taps: Array = []
	c.swap_tapped.connect(func(d): taps.append(d))
	p.input.kind = "any"                # (one player on whatever was touched last, as the game is started)
	var held: String = g.builds[0].weapon()
	Input.parse_input_event(_stick(true))
	await _frames(6)                    # (a tenth of a second)
	_check(not c.is_open and taps.is_empty() and g.builds[0].weapon() == held, "the right stick pressed: nothing yet")
	Input.parse_input_event(_stick(false))
	await _frames(30)
	_check(taps == [0] and not c.is_open and g.builds[0].weapon() != held, "let go at once: the weapon is swapped (%s to %s) and the map stays shut" % [held, g.builds[0].weapon()])
	await _frames(int(Charts.MAP_HOLD * 60.0) + 6)
	_check(not c.is_open, "and the map does not open afterwards")
	held = g.builds[0].weapon()
	Input.parse_input_event(_stick(true))
	await _frames(int(Charts.MAP_HOLD * 60.0) - 4)
	_check(not c.is_open, "held, but not yet for %.2f s: still shut" % Charts.MAP_HOLD)
	await _frames(8)
	_check(c.is_open and paused, "held for %.2f s: the whole map opens" % Charts.MAP_HOLD)
	Input.parse_input_event(_stick(false))
	await _frames(30)
	_check(c.is_open and taps.size() == 1 and g.builds[0].weapon() == held, "letting go after a hold neither shuts the map nor swaps the weapon")
	c.clock += 1.0
	Input.parse_input_event(_stick(true))
	await _frames(2)
	_check(not c.is_open and not paused, "a click of the stick shuts the open map")
	Input.parse_input_event(_stick(false))
	await _frames(30)
	_check(taps.size() == 1 and g.builds[0].weapon() == held, "and letting go of that click swaps nothing")
	# With a screen up the tap swaps nothing (as B never did), and a hold cannot open the map over it.
	g.packs.open(0)
	Input.parse_input_event(_stick(true))
	await _frames(int(Charts.MAP_HOLD * 60.0) + 6)
	Input.parse_input_event(_stick(false))
	await _frames(30)
	_check(not c.is_open, "held with the inventory open: no map")
	g.packs.close(0)
	await _frames(2)
	# Where nothing swaps (a character brought in with one weapon), a click opens the map at once, as before.
	c.can_swap = false
	c.clock += 1.0
	Input.parse_input_event(_stick(true))
	await _frames(2)
	_check(c.is_open, "where no weapon swaps, a click of the right stick opens the map at once")
	Input.parse_input_event(_stick(false))
	await _frames(2)
	c.close()
	c.can_swap = true
	p.input.kind = "script"
	await _frames(2)
	# Once a lot has been seen, it all fits.
	for x in range(0, LandMap.SIZE, 30):
		c.reveal(Vector2(x, LandMap.MID) * TILE)
	shown = c.shown_tiles()
	_check(shown.size.x > 300.0, "a long way seen makes a wide map (%d tiles)" % int(shown.size.x))
	_check(c.open(), "(it opens)")
	var scale := minf(a.size.x / shown.size.x, a.size.y / shown.size.y)
	_check(shown.size.x * scale <= a.size.x + 0.5 and shown.size.y * scale <= a.size.y + 0.5, "and it is drawn small enough to fit")
	c.close()
	# The names of the places, once they have been seen.
	var named := 0
	for name in Charts.PLACE_NAMES:
		_check(g.map.sites.has(name) or name in ["roost", "den", "cairns", "gorge"], "(%s is a place in this world)" % name)
		if g.map.sites.has(name):
			named += 1
	_check(named >= 4, "the map knows the names of the land's places (%d)" % named)
	await _leave(g)


# --- Saved with the world -------------------------------------------------------------------

func _saved() -> void:
	var g = _game(5604)
	await _frames(12)
	var c = g.charts
	c.reveal(Vector2(LandMap.MID + 100, LandMap.MID) * TILE)
	var seen: int = c.seen_count()
	var world: Dictionary = g._world_now().duplicate(true)
	_check(world.get("seen") is String and str(world["seen"]).length() < 20000, "what has been seen is saved with the world, small (%d characters)" % str(world.get("seen", "")).length())
	await _leave(g)
	var g2 = _game(5604, 1, world)
	await _frames(12)
	_check(g2.charts.seen(LandMap.MID + 100, LandMap.MID) and g2.charts.seen_count() >= seen, "and it is all seen again when the world is opened (%d of %d)" % [g2.charts.seen_count(), seen])
	await _leave(g2)
	var copy = Charts.new()
	copy.set_world_data({"seen": "rubbish"})
	copy.set_world_data({"seen": 12})
	copy.set_world_data({})
	_check(copy.explored.is_empty(), "a save that does not read leaves the land unseen")
	copy.free()


# --- The lab's map switch: all of it shown, and a click takes you there (version 57) ---------------

func _lab_map() -> void:
	var g = _game(5605)
	await _frames(12)
	var c = g.charts
	var m: LandMap = g.map
	var nav = g.foes.nav
	var first: Vector2 = g.players[0].global_position
	_check(Charts.LAB_MAP == 0, "the lab's map switch starts off")
	c.open()
	var mid: Rect2 = c.layout()[0]
	_check(not c.click(mid.get_center()) and c.is_open and g.players[0].global_position == first, "while it is off a click on the map does nothing")
	c.close()
	var seen_before: int = c.seen_count()
	var far := Vector2i(m.region.end.x - 10, LandMap.MID)
	_check(not c.shows(far.x, far.y), "(the far edge of the land has not been seen)")
	Charts.LAB_MAP = 1
	_check(c.shows(far.x, far.y) and c.shown_tiles().encloses(Rect2(m.region)), "the switch shows the whole land")
	_check(c.seen_count() == seen_before, "without counting it as seen in the world's save")
	c.open()
	# Every place has its icon, clear of the others, and no name stands on the land (Darren, 26 December 2026).
	var pins: Array = c.pins()
	var icons: Array = pins.filter(func(p): return p["icon"])
	var near := INF
	for i in icons.size():
		for j in range(i + 1, icons.size()):
			near = minf(near, (icons[i]["at"] as Vector2).distance_to(icons[j]["at"]))
	_check(icons.size() == m.sites.keys().filter(func(n): return n in Charts.PLACE_NAMES).size() + 1 + int(g.deep_plan.get("ok", false)), "the whole land on one small map: every place has an icon (%d)" % icons.size())
	_check(near >= 12.0, "and none lies over another (the nearest two are %.1f dots apart)" % near)
	c.close()
	# Clicks all over the whole map: every one that goes lands the squad on ground somebody can stand on.
	var rng := RandomNumberGenerator.new()
	rng.seed = 57
	var went := 0
	var refused := 0
	var bad := 0
	var closed := true
	var said := true
	for k in 150:
		if not c.is_open:
			c.open()
		var dest: Rect2 = c.layout()[0]
		var at := dest.position + Vector2(rng.randf() * dest.size.x, rng.randf() * dest.size.y)
		if c.click(at):
			went += 1
			closed = closed and not c.is_open and not paused
			var t := Vector2i((g.players[0].global_position / TILE).floor())
			if not m.walkable(t.x, t.y) or not nav.is_free(t):
				bad += 1
		else:
			refused += 1
			said = said and c.note == "Can't go there" and c.is_open
	_check(went >= 10 and bad == 0, "every click that goes lands on ground that can be stood on (%d went, %d off it)" % [went, bad])
	_check(closed, "and the map closes as the squad arrives")
	_check(refused > 0 and said, "a click on solid rock, far from any ground, says \"Can't go there\" and the map stays open (%d)" % refused)
	if c.is_open:
		c.close()
	# A click on rock right beside open ground goes to the ground beside it.
	var edge := Vector2i(-1, -1)
	var home := Vector2i((first / TILE).floor())
	for dy in range(-12, 13):
		for dx in range(-20, 21):
			var t := home + Vector2i(dx, dy)
			if edge.x < 0 and m.is_rock(t.x, t.y) and nav.is_free(t + Vector2i(0, 1)):
				edge = t
	_check(edge.x >= 0 and c.landing(edge) != edge and c.landing(edge).x >= 0 and m.walkable(c.landing(edge).x, c.landing(edge).y), "a click on rock beside open ground lands on the ground beside it")
	_check(c.landing(LandMap.NOWHERE) == LandMap.NOWHERE and c.landing(Vector2i(LandMap.SIZE + 5, 3)) == LandMap.NOWHERE, "off the land nobody goes anywhere")
	# A real click of the mouse's left button on the whole map does the same.
	var aim: Vector2i = c.landing(home + Vector2i(0, 3))
	c.open()
	var lay: Array = c.layout()
	var on_map: Vector2 = (lay[0] as Rect2).position + (Vector2(aim) + Vector2(0.5, 0.5) - (lay[1] as Rect2).position) * float(lay[2])
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = c.screen.get_global_transform_with_canvas() * on_map
	c._input(press)
	_check(c.is_open, "(a click in the first moment after opening is not taken, as with the keys)")
	await _frames(12)
	c._input(press)
	var now := Vector2i((g.players[0].global_position / TILE).floor())
	_check(aim.x >= 0 and now == aim and not c.is_open, "a click of the mouse on the whole map takes the squad there (%s, wanted %s)" % [now, aim])
	if c.is_open:
		c.close()
	Charts.LAB_MAP = 0
	_check(not c.shows(far.x, far.y), "switched off, the map is what has really been seen again")
	await _leave(g)
	# Two players: both arrive, each on ground of their own.
	var g2 = _game(5605, 2)
	await _frames(12)
	Charts.LAB_MAP = 1
	var spot: Vector2i = g2.charts.landing(Vector2i((g2.players[0].global_position / TILE).floor()) + Vector2i(0, 4))
	g2.charts.go_to(spot)
	var ta := Vector2i((g2.players[0].global_position / TILE).floor())
	var tb := Vector2i((g2.players[1].global_position / TILE).floor())
	_check(ta == spot and tb != ta and g2.map.walkable(tb.x, tb.y) and g2.foes.nav.is_free(tb), "with two players both go, the second on the free ground beside the first")
	Charts.LAB_MAP = 0
	await _leave(g2)


# --- The small marks and the hills (map_marks.gd, map_hills.gd) -------------------------------------

func _small_marks() -> void:
	var g = _game(2, 1, {}, true)
	await _frames(12)
	var c = g.charts
	var marks = c.marks
	var small := func() -> Array: return c.pins().filter(func(p): return p.has("small"))
	c.open()
	_check(small.call().all(func(p): return c.shows(int(_tile_of(c, p).x), int(_tile_of(c, p).y))) and small.call().size() < 4, "a new world's map has hardly a small mark (%d)" % small.call().size())
	Charts.LAB_MAP = 1
	var kinds := {}
	for p in small.call():
		kinds[p["id"]] = int(kinds.get(p["id"], 0)) + 1
	_check(["bothy", "shelter", "cart", "hide", "fall", "tarn", "camp"].all(func(k): return kinds.has(k)) and not kinds.has("stash") and not kinds.has("cleared"), "all of it shown: every kind of small mark, no stash and no camp crossed out (%s)" % str(kinds))
	Charts.LAB_MAP = 0
	# One is marked from the moment its ground is seen, and named when it is pointed at.
	var cart: Array = marks._still.filter(func(s): return s[0] == "cart" and not c.shows(int(s[1].x), int(s[1].y)))[0]
	var before: int = small.call().filter(func(p): return p["id"] == "cart").size()
	c.reveal((cart[1] as Vector2) * TILE)
	var carts: Array = small.call().filter(func(p): return p["id"] == "cart")
	_check(before == 0 and carts.size() == 1 and carts[0]["text"] == "Broken cart", "a broken cart is marked once its ground is seen (%d, then %d)" % [before, carts.size()])
	_check(str(c.pointed(c.pins(), carts[0]["at"]).get("text", "")) == "Broken cart", "pointed at, it says what it is")
	# A stash only once it is open; a camp is crossed out when all its bands are down, and stays so in the save.
	var stash: Vector2i = g.stashes.plan[0]["tile"]
	c.reveal((Vector2(stash) + Vector2(0.5, 0.5)) * TILE)
	_check(marks.known().all(func(o): return o[0] != "stash"), "a stash that has been seen but not opened is not given away")
	g.stashes.undone[stash] = true
	_check(marks.known().filter(func(o): return o[0] == "stash").size() == 1, "once it is open it is marked")
	c.close()
	var camp: Array = marks._camps.filter(func(k): return (k[0] as Array).size() > 1)[0]
	c.reveal((camp[1] as Vector2) * TILE)
	var is_down := func() -> bool: return marks.known().any(func(o): return o[0] == "cleared" and o[1] == camp[1])
	for n in (camp[0] as Array).size():
		_check(not is_down.call(), "a camp of %d bands is not beaten with %d down" % [(camp[0] as Array).size(), n])
		var i: int = camp[0][n]
		for k in (g.foes.plan[i]["members"] as Array).size():
			if not g.foes.fallen.has(i):
				g.foes.fallen[i] = {}
			g.foes.fallen[i][k] = 100.0
		await _frames(30)
	_check(is_down.call() and c.net_state() == [Vector2i(camp[1])], "with every band down it is crossed out, on both computers of an online game")
	g.foes.fallen.clear()
	await _frames(30)
	_check(is_down.call(), "and stays so when goblins live there again")
	var world: Dictionary = g._world_now().duplicate(true)
	world = JSON.parse_string(JSON.stringify(world))
	await _leave(g)
	var g2 = _game(2, 1, world, true)
	await _frames(12)
	_check(g2.charts.marks.known().any(func(o): return o[0] == "cleared" and o[1] == camp[1]) and g2.charts.marks.known().any(func(o): return o[0] == "stash"), "the camp and the stash are marked so when the world is opened again")
	g2.charts.set_world_data({"camps": "rubbish"})
	_check(g2.charts.marks.cleared.is_empty(), "a save without camps, or one that does not read, has none crossed out")
	await _leave(g2)


func _tile_of(c, pin: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	for o in c.marks.known():
		var l: Array = c.layout()
		var at: Vector2 = (l[0] as Rect2).position + ((o[1] as Vector2) - (l[1] as Rect2).position) * float(l[2])
		if o[0] == pin["id"] and at.distance_to(pin["at"]) <= 12.0:
			best = o[1]
	return best


## On many worlds, of both forms, no small mark lies over a place's icon, a waystone's or another small one, and few are left
## out for want of room.
func _clear_marks() -> void:
	Charts.LAB_MAP = 1
	var over := 0
	var out := 0
	var all := 0
	var slow := 0
	var forms := {}
	for n in 20:
		var g = _game(9000 + n, 1, {"seed": 9000 + n, "land": preload("res://scripts/highlands/world_gen.gd").GEN, "form": 1} if n % 4 == 0 else {}, true)
		await _frames(2)
		forms[g.map.form] = int(forms.get(g.map.form, 0)) + 1
		var c = g.charts
		c.open()
		var t := Time.get_ticks_usec()
		var pins: Array = c.pins()
		t = Time.get_ticks_usec() - t
		var again := Time.get_ticks_usec()
		c.pins()
		slow = maxi(slow, Time.get_ticks_usec() - again)
		var small: Array = pins.filter(func(p): return p.has("small"))
		all += small.size()
		out += c.marks.known().size() - small.size()
		for p in small:
			for q in pins:
				if not is_same(p, q) and (p["at"] as Vector2).distance_to(q["at"]) < (12.0 if q["icon"] else 9.0):
					over += 1
		c.close()
		await _leave(g)
	Charts.LAB_MAP = 0
	_check(forms.get(1, 0) == 5 and forms.get(preload("res://scripts/highlands/world_gen.gd").NEWEST, 0) == 15, "(five of them are lands from before version 168: %s)" % str(forms))
	_check(over == 0 and all > 20 * 12, "on 20 worlds no small mark lies over another mark (%d of %d)" % [over, all])
	_check(out * 20 <= all, "and hardly one is left out for want of room (%d)" % out)
	_check(slow < 4000, "asked for again they come at once (%.2f ms at worst)" % (slow / 1000.0))


func _hills() -> void:
	var kinds := PackedByteArray()
	kinds.resize(LandMap.COUNT)
	kinds.fill(LandMap.ROCK)
	var region := Rect2i(100, 100, 200, 200)
	for y in range(100, 300):
		for x in range(100, 300):
			if x < 160 or x > 180:
				kinds[LandMap.key(x, y)] = LandMap.GRASS
	var pic := Charts.MapHills.work(kinds, region)
	var at := func(x: int, y: int) -> int: return pic[LandMap.key(x, y) * 2]
	var ink := func(x: int, y: int) -> int: return pic[LandMap.key(x, y) * 2 + 1]
	_check(at.call(163, 200) > 150 and at.call(177, 200) < 106, "a ridge between two plains is lit on its left side and dark on its right (%d, %d)" % [at.call(163, 200), at.call(177, 200)])
	_check(ink.call(170, 200) == 255 and ink.call(165, 200) == 0 and at.call(130, 200) == 128, "its top is inked, its sides and the plain are not")
	var hills = Charts.MapHills.new()
	var m = LandMap.new()
	m.region = region
	m.kinds = kinds
	hills.ask(m)
	hills.settle()
	_check(hills._out[0] == pic, "the picture shown is that one")
	hills.ask(m)
	_check(hills._job < 0, "and it is not worked out again while the land is the same")
	kinds = kinds.duplicate()
	kinds[LandMap.key(170, 200)] = LandMap.FLOOR
	m.kinds = kinds
	hills.ask(m)
	_check(hills._job >= 0, "but it is after rock was dug")
	hills.settle()


# --- The places' icons, and what is pointed at (26 December 2026) -----------------------------------

func _icons() -> void:
	var book: Dictionary = preload("res://scripts/art.gd").json(Charts.ICONS_BOOK)
	var strip: Texture2D = preload("res://scripts/art.gd").texture(Charts.ICONS)
	for name in Charts.PLACE_NAMES.keys() + ["cave", "deep"]:
		_check((book["order"] as Array).has(name), "%s has a picture for the map" % name)
	_check(strip != null and strip.get_width() == int(book["cell"]) * (book["order"] as Array).size() and strip.get_height() == int(book["cell"]), "the strip is as long as its book says")
	var g = _game(5605)
	await _frames(12)
	var c = g.charts
	var post: Vector2 = g.map.sites["watchpost"]["at"]
	var ids := func() -> Array: return c.pins().map(func(p): return p["id"])
	_check(ids.call().has("cave") and not ids.call().has("watchpost"), "a place nobody has found has no icon; your own cave has")
	c.reveal(post * TILE)
	_check(ids.call().has("watchpost"), "found, it has one")
	c.open()
	await _frames(12)
	var pin: Dictionary = c.pins().filter(func(p): return p["id"] == "watchpost")[0]
	# The mouse: on the icon it says the name, off it nothing.
	var to := InputEventMouseMotion.new()
	to.position = c.screen.get_global_transform_with_canvas() * ((pin["at"] as Vector2) + Vector2(3, -2))
	c._input(to)
	_check(str(c.pointed(c.pins(), c.point).get("text", "")) == "Keeper's Watchpost", "the mouse on the icon: \"Keeper's Watchpost\"")
	var slip: Rect2 = c.slip_rect(pin)
	_check(not slip.intersects(Rect2(pin["at"], Vector2.ZERO).grow(8.0)) and Charts.PAPER.encloses(slip) and slip.size.y <= 13.0, "on a small slip clear of the icon and on the paper (%s)" % slip)
	to.position = c.screen.get_global_transform_with_canvas() * ((pin["at"] as Vector2) + Vector2(0, 40))
	c._input(to)
	_check(c.pointed(c.pins(), c.point).is_empty() and not c.by_pad, "off it: no name")
	# A controller: the cross hops from icon to icon, the stick moves the cursor, slower over an icon.
	c.point = c.pins().filter(func(p): return p["id"] == "cave")[0]["at"]
	var way: Vector2 = (pin["at"] as Vector2) - c.point
	c._input(_cross(JOY_BUTTON_DPAD_RIGHT if absf(way.x) > absf(way.y) and way.x > 0.0 else JOY_BUTTON_DPAD_LEFT if absf(way.x) > absf(way.y) else JOY_BUTTON_DPAD_DOWN if way.y > 0.0 else JOY_BUTTON_DPAD_UP))
	_check(c.by_pad and str(c.pointed(c.pins(), c.point).get("id", "")) == "watchpost" and c.is_open, "the cross hops from the cave to the Watchpost")
	var over_from: Vector2 = c.point
	c._input(_tilt(JOY_AXIS_LEFT_X, 1.0))
	c._process(0.02)
	var slow: float = c.point.x - over_from.x
	c.point = over_from + Vector2(0, 40)
	c._process(0.02)
	var fast: float = c.point.x - over_from.x
	_check(slow > 0.0 and fast > slow * 2.0, "the left stick moves the cursor, slower over an icon (%.1f against %.1f dots)" % [slow, fast])
	for k in 300:
		c._process(0.02)
	_check(Charts.PAPER.grow(0.1).has_point(c.point), "and never off the paper")
	c._input(_tilt(JOY_AXIS_LEFT_X, 0.0))
	var rests: Vector2 = c.point
	c._process(0.1)
	_check(c.point == rests, "let go, it rests")
	# With the lab's switch, A goes where the cursor is, as a click does; without it A does nothing.
	c.point = c.pins().filter(func(p): return p["id"] == "cave")[0]["at"] + Vector2(0, 6)
	c._input(_cross(JOY_BUTTON_A))
	_check(c.is_open, "A does nothing on the map ...")
	Charts.LAB_MAP = 1
	c.point = c.pins().filter(func(p): return p["id"] == "watchpost")[0]["at"]
	c._input(_cross(JOY_BUTTON_A))
	Charts.LAB_MAP = 0
	_check(not c.is_open and g.players[0].global_position.distance_to(post * TILE) < 20.0 * TILE, "... but with the lab's map switch it goes there")
	if c.is_open:
		c.close()
	await _leave(g)


func _cross(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


func _tilt(axis: JoyAxis, far: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = far
	return e


# --- The role trees ------------------------------------------------------------------------------

func _trees() -> void:
	# Every perk has its icon.
	var order: Array = Art.json("roles/perk_icons.json").get("order", [])
	var icons := Art.texture("roles/perk_icons.png")
	_check(icons != null and icons.get_width() == 128 and icons.get_height() == 64, "the perks' icons are there")
	for tree in Perks.TREES:
		for id in Perks.TREE[tree]:
			_check(str(id) in order, "%s has an icon" % id)
	# The sockets stand on their stone as a tree that grows up, none on another, beside the tag.
	for c in Perks.TREES.size():
		var stone := Rect2(Trees.STONE_X + Trees.STONE_STEP * float(c), Trees.TOP, Trees.STONE_W, Trees.FOOT_Y - Trees.TOP)
		var sig := Trees.middle(c, 0)
		_check(is_equal_approx(sig.x, Trees.middle(c, 7).x) and sig.y > Trees.middle(c, 7).y, "%s: the capstone stands over the signature" % Perks.TREES[c])
		for k in range(1, 7, 2):
			var l := Trees.middle(c, k)
			var r := Trees.middle(c, k + 1)
			_check(l.y == r.y and l.y < sig.y and l.y > Trees.middle(c, 7).y and is_equal_approx(l.x + r.x, 2.0 * sig.x), "%s: row %d is two sockets either side of the middle" % [Perks.TREES[c], (k + 1) / 2 + 1])
		for i in 8:
			_check(stone.encloses(Trees.socket(c, i)), "%s: socket %d is on its stone" % [Perks.TREES[c], i])
			for j in range(i + 1, 8):
				if Trees.socket(c, i).intersects(Trees.socket(c, j)):
					_check(false, "%s: sockets %d and %d do not touch" % [Perks.TREES[c], i, j])
	# The cursor goes the way the tree is drawn: up is toward the capstone.
	var hall = ForgeHall.new()
	hall.view = "trees"
	hall.tree = 1
	hall.place = 0
	hall.move(0, -1)
	_check(hall.place == 1, "up from the signature is the row over it")
	hall.move(1, 0)
	_check(hall.tree == 1 and hall.place == 2, "right goes to the socket beside it")
	hall.move(1, 0)
	_check(hall.tree == 2 and hall.place == 1, "and on into the next stone")
	hall.move(0, -1)
	_check(hall.place == 3, "up keeps to the side you are on")
	hall.move(-1, 0)
	_check(hall.tree == 1 and hall.place == 4, "left goes back into the stone before")
	hall.move(0, -9)
	_check(hall.place == 7, "up to the capstone")
	hall.move(1, 0)
	_check(hall.tree == 2 and hall.place == 7, "right from a capstone is the next capstone")
	hall.move(0, 1)
	_check(hall.place == 5, "down from the capstone is the row under it")
	hall.move(0, 9)
	_check(hall.place == 0, "and down to the signature")
	hall.tree = 0
	hall.place = 1
	hall.move(-1, 0)
	_check(hall.tree == 3 and hall.place == 2, "left of the first stone goes round to the last")
	hall.free()
