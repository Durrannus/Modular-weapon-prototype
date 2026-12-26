extends SceneTree
## Checks that nothing standing on the land shuts a way somebody walks (way_through.gd), and that whoever finds a way by
## the tiles (nav.gd: the enemies, the golem, the test bot) is not sent through somebody who stands there.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_ways.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WayThrough := preload("res://scripts/highlands/way_through.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Save := preload("res://scripts/save.gd")

const TILE := 32.0

var fails := 0
var checks := 0


func _init() -> void:
	Save.root = "user://scratch_ways_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	await process_frame
	_rule()
	# World, and the two sides of what was shut there until now: a boulder in 500500 and 73, the caravan's cart in 41 and
	# 909090 (from the scan of 26 lands).
	await _walked(793879, [])
	# (Those spots are on the first form of the land, which a world saved before version 168 keeps.)
	await _walked(500500, [])
	await _walked(500500, [Vector2i(278, 269), Vector2i(280, 280)])
	await _walked(73, [Vector2i(622, 535), Vector2i(621, 526)])
	await _walked(41, [Vector2i(466, 417), Vector2i(453, 417)])
	await _walked(980546, [Vector2i(369, 306), Vector2i(360, 311)])      # (only a tight way past a standing stone: the cart must leave it)
	await _walked(909090, [Vector2i(311, 365), Vector2i(303, 372)])
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## The rule by itself, on a land of rock with a way cut through it.
func _rule() -> void:
	var m := LandMap.new()
	m.kinds.resize(LandMap.SIZE * LandMap.SIZE)
	m.kinds.fill(LandMap.ROCK)
	var cut := func(r: Rect2i) -> void:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				m.kinds[y * LandMap.SIZE + x] = LandMap.GRASS
	cut.call(Rect2i(100, 100, 6, 6))
	cut.call(Rect2i(106, 102, 8, 2))
	cut.call(Rect2i(114, 100, 6, 6))
	var boulder := Rect2(109 * 16.0, 102 * 16.0 + 12.0, 19.0, 5.0)
	_check(WayThrough.shuts(m, boulder), "a boulder in the middle of a way two tiles wide shuts it")
	_check(not WayThrough.shuts(m, Rect2(boulder.position - Vector2(0, 12), boulder.size)), "against the rock at its side it does not")
	_check(not WayThrough.shuts(m, Rect2(102 * 16.0, 103 * 16.0, 19.0, 5.0)), "nor on open ground")
	_check(WayThrough.shuts(m, Rect2(boulder.position - Vector2(0, 12), boulder.size), [Rect2(109 * 16.0, 103 * 16.0 + 2.0, 14.0, 4.0)]), "but it does with a chest across from it")
	cut.call(Rect2i(101, 106, 2, 12))
	cut.call(Rect2i(101, 116, 18, 2))
	cut.call(Rect2i(117, 106, 2, 12))
	_check(not WayThrough.shuts(m, boulder), "and with a way round there is nothing to mend")


## Opens a world. Somebody walks from the first of `ends` to the second and back by the tiles' way, and from below the
## smith home to the cave mouth.
func _walked(seed_value: int, ends: Array) -> void:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	if not ends.is_empty():
		g.world_save = {"seed": seed_value, "land": WorldGen.GEN}
	g.with_foes = true
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	for i in 4:
		await physics_frame
	paused = false
	var left: Array = g.map.things.filter(func(t): return str(t["n"]).begins_with("boulder_") and WayThrough._hemmed(g.map, Vector2i(int(t["x"]) / 16, (int(t["y"]) - 2) / 16)) and WayThrough.shuts(g.map, WayThrough.box_of(t), [], t))
	_check(left.is_empty(), "world %d: no boulder shuts a way" % seed_value)
	var nav = g.foes.nav
	var smith := Nav.tile_of(g.folk.smith_home() - Vector2(0, 1))
	_check(not nav.is_free(smith), "the smith's tile is known to be taken")
	# (all the ways by the tiles past him end at the cave's door)
	for from in [smith + Vector2i(0, 3), smith + Vector2i(0, -1), smith + Vector2i(-2, 0)]:
		if nav.is_free(from) and nav.joined(from, Nav.tile_of(g.folk.forge_spot())):
			_check(await _walk(g, _middle(from), g.folk.forge_spot()), "past the smith to the door from %s" % str(from - smith))
	if ends.size() == 2:
		_check(await _walk(g, _middle(ends[0]), _middle(ends[1])), "on foot from %s to %s" % ends)
		_check(await _walk(g, _middle(ends[1]), _middle(ends[0])), "and back")
	root.remove_child(g)
	g.queue_free()
	for i in 3:
		await physics_frame


func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


## The simplest walker there is: tile's middle to tile's middle, no corner cut and no step aside.
func _walk(g, from: Vector2, to: Vector2) -> bool:
	var p = g.players[0]
	p.global_position = from
	p.velocity = Vector2.ZERO
	g.land.jumped()
	await physics_frame
	var way: PackedVector2Array = g.foes.nav.path(from, to)
	if way.is_empty():
		print("  (no way by the tiles)")
		return false
	way.append(to)
	var k := 0
	for i in 60 * 40:
		p.hp = p.max_hp
		if p.global_position.distance_to(to) < 10.0:
			p.input.move = Vector2.ZERO
			return true
		while k < way.size() - 1 and p.global_position.distance_to(way[k]) < 12.0:
			k += 1
		p.input.move = (way[k] - p.global_position).normalized()
		await physics_frame
	p.input.move = Vector2.ZERO
	print("  (held at %s, tile %s, by way of %s)" % [p.global_position, Nav.tile_of(p.global_position), Nav.tile_of(way[k])])
	return false
