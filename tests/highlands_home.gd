extends SceneTree
## The land round the cave (near_home.gd): a new world has at least six trees near it, an older one keeps its land. Prints
## PASS / FAIL.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_home.gd

const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const NearHome := preload("res://scripts/highlands/near_home.gd")
const Landing := preload("res://scripts/highlands/landing.gd")

var checks := 0
var fails := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _run() -> void:
	await process_frame
	_lands()
	await _worlds()
	await _landing()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


# --- Many lands ----------------------------------------------------------------------------------

func _lands() -> void:
	var few := 0
	for k in 16:
		var m: LandMap = WholeLand.make(1000 + k * 7919)["map"]
		var before := NearHome.trees_near(m, NearHome.round_home(m))
		few += 1 if before < NearHome.TREES else 0
		var ground := m.things.duplicate()
		var list := NearHome.trees(m, [])
		_check(str(list) == str(NearHome.trees(m, [])), "land %d: the same land always gets the same trees" % k)
		_check(list.is_empty() == (before >= NearHome.TREES), "land %d: trees only where fewer than six stand (%d)" % [k, before])
		NearHome.stand(m, list)
		var after := NearHome.trees_near(m, NearHome.round_home(m))
		_check(after >= NearHome.TREES and after <= maxi(before, NearHome.TREES + 2), "land %d: %d trees near the cave (it had %d)" % [k, after, before])
		var wrong: Array = []
		for t in list:
			var at := Vector2(t[1], t[2]) / 16.0
			var on := Vector2i(at.floor())
			if at.distance_to(Vector2(m.mouth)) < NearHome.FROM - 1.0 or not NearHome._moor(m, on, 2):
				wrong.append(t)
			elif ground.any(func(o): return Vector2(o["x"], o["y"]).distance_to(Vector2(t[1], t[2])) < 1.5 * 16.0):
				wrong.append(t)
			elif list.any(func(o): return o != t and Vector2(o[1], o[2]).distance_to(Vector2(t[1], t[2])) < 1.2 * 16.0):
				wrong.append(t)
		_check(wrong.is_empty(), "land %d: each on open moor, off the paths, clear of the yard, of each other and of what stands %s" % [k, wrong])
	_check(few >= 8, "(most lands had too few: %d of 16)" % few)


# --- New and older worlds ------------------------------------------------------------------------

func _open(save: Dictionary, fresh := false, number := 424242):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = number
	g.world_save = save
	g.new_world = fresh
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	return g


func _leave(g) -> void:
	g.queue_free()
	await _frames(3)
	paused = false


func _worlds() -> void:
	var g = await _open({}, true)
	var list: Array = g.home_trees
	var m: LandMap = g.map
	_check(NearHome.trees_near(m, NearHome.round_home(m)) >= NearHome.TREES and not list.is_empty(), "a new world has its trees near the cave")
	var spoken: Array = g.chest_plan.map(func(c): return c.get("tile")) + g.waystone_plan.map(func(s): return s["tile"]) + g.station_spots.map(func(s): return s.get("tile"))
	_check(list.all(func(t): return spoken.all(func(o): return not o is Vector2i or Vector2(o).distance_to(Vector2(t[1], t[2]) / 16.0) > 3.0)), "clear of the chests, the stations and the waystones")
	_check(m.changes().get("added", []).is_empty(), "(they are no change of a player's)")
	# One is felled.
	var one: Dictionary = m.things.filter(func(t): return t["n"] == list[0][0] and t["x"] == list[0][1] and t["y"] == list[0][2])[0]
	m.remove_thing(one)
	var save: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var n_all := m.things.size()
	await _leave(g)
	g = await _open(save)
	_check(str(g.home_trees) == str(list), "saved and opened again: the same trees in the same places")
	_check(g.map.things.size() == n_all and not g.map.things.any(func(t): return t["x"] == list[0][1] and t["y"] == list[0][2]), "and the felled one is still gone")
	await _leave(g)
	# An older world: its save has no list.
	var older := save.duplicate(true)
	older.erase("home_trees")
	older.erase("gone")
	g = await _open(older)
	var plain: LandMap = WholeLand.make(424242)["map"]
	_check(g.home_trees.is_empty() and NearHome.trees_near(g.map, NearHome.round_home(g.map)) == NearHome.trees_near(plain, NearHome.round_home(plain)), "an older world keeps the trees it had")
	save = JSON.parse_string(JSON.stringify(g._world_now()))
	await _leave(g)
	g = await _open(save)
	_check(g.home_trees.is_empty(), "and still after it is saved by this version")
	await _leave(g)
	# Rubbish in a save does no harm.
	_check(NearHome.from_save(plain, [1, ["pine_0"], ["lantern", 5, 5, 0], ["pine_0", -9000, 5, 0], ["pine_0", 1600.0, 1600.0, 1.0]]).size() == 1 and NearHome.from_save(plain, "x").is_empty(), "odd lines in a save are left out")


# --- The others who use that ground --------------------------------------------------------------

## With the new trees standing a waystone journey still ends in the open at the cave's mouth, for one and for four; and
## no tree stands by a Forge Spark's pocket or an Ore Mites' nest.
func _landing() -> void:
	for number in [424242, 1000, 8919, 16838, 465911]:     # (the last is the one whose third station stands further out: version 147)
		var g = await _open({}, true, number)
		var to: Vector2 = g.folk.forge_spot()
		_check(not g.home_trees.is_empty(), "(land %d has new trees)" % number)
		for n in [1, 4]:
			var at: Array = Landing.places(g, to, n)
			var near := Landing._things(g, to)
			var good := at.all(func(p): return Landing.stands(g, p, near) and not Landing.hidden(g, p, near) and p.distance_to(to) <= Landing.REACH)
			_check(at.size() == n and good, "land %d: %d land in the open before the cave %s" % [number, n, at])
		var by: Array = []
		for t in g.home_trees:
			var foot := Vector2(t[1], t[2]) / 16.0
			for s in g.spark_plan["spots"]:
				if foot.distance_to(Vector2(s["tile"])) < 4.0:
					by.append(["spark", t])
			for n in g.mite_plan:
				if foot.distance_to(n["home"]) < 6.0:
					by.append(["mites", t])
		_check(g.spark_plan["spots"].size() >= 5 and not g.mite_plan.is_empty() and by.is_empty(), "land %d: no new tree by a Forge Spark's pocket or a mites' nest %s" % [number, by])
		var yard: Array = g.station_spots.filter(func(s): return s is Dictionary and s.get("tile") is Vector2i)
		_check(yard.size() == 3 and yard.all(func(s): return g.home_trees.all(func(t): return Vector2(s["tile"]).distance_to(Vector2(t[1], t[2]) / 16.0) >= 3.0)), "land %d: all three stations stand, clear of the new trees" % number)
		await _leave(g)
