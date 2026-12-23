extends "res://scripts/highlands/place.gd"
## ACCESSORY STASHES (stash_plan.gd says where): somebody's bundle, tied up and tucked in at the foot of the rocks. Undo
## it and an accessory lies there in its beam, one for the squad, as an elite's does (or coins, if everybody playing has
## that one). Each is undone once; the world's save keeps which ("stashes").
##
## EVERY PICTURE HERE IS A STAND-IN (art/stash/, tools/new_art/make_finds.py).

const Sfx := preload("res://scripts/sfx.gd")

const REACH := 44.0

var plan: Array = []
var undone := {}                     # a stash's tile -> true
var spots: Array = []


func setup(plan_: Array) -> void:
	# (In a world from before them, not where the players have built or laid something since.)
	plan = plan_.filter(func(s): return not _built(s["tile"]))
	if plan.is_empty():
		return
	_load("stash")
	for k in plan.size():
		var foot := at(k)
		var n := _stand(foot, func(c: Piece) -> void:
			_oval(c, Vector2(0, SORT_BIAS - 1.0), Vector2(22, 5))
			_put(c, "open" if is_undone(k) else "bundle", Vector2(0, SORT_BIAS)))
		_grow_in(n, "bundle", foot)
		_solid(foot + Vector2(-16, -10), Vector2(32, 10))
		_block(plan[k]["tile"])
		spots.append(n)
		_use(foot + Vector2(0, 4), REACH, 38.0, "Undo the bundle", func(_i): return not is_undone(k), func(i): undo(i, k))


func _built(t: Vector2i) -> bool:
	var k := t.y * LandMap.SIZE + t.x
	return map.laid.has(k) or map.walled.has(k) or game != null and "homes" in game and game.homes != null and game.homes.stands(t)


## Where stash k's foot stands (world units).
func at(k: int) -> Vector2:
	return (Vector2(plan[k]["tile"]) + Vector2(0.5, 0.8)) * TILE


func is_undone(k: int) -> bool:
	return undone.has(plan[k]["tile"])


func undo(_i: int, k: int) -> bool:
	if is_undone(k):
		return false
	undone[plan[k]["tile"]] = true
	spots[k].queue_redraw()
	game.loot.gift(str(plan[k]["holds"]), at(k) + Vector2(0, 6), 0.0)
	Sfx.play(game, "thud", -12.0, 1.7)
	_save()
	return true


## Is this ground a stash's (build.gd: nothing is built on it)?
func holds(t: Vector2i) -> bool:
	return plan.any(func(s): return absi(s["tile"].x - t.x) <= 1 and s["tile"].y - t.y in [0, -1])


func world_data() -> Dictionary:
	return {"stashes": undone.keys().map(func(t): return [t.x, t.y])} if not plan.is_empty() else {}


func set_world_data(d) -> void:
	undone.clear()
	for row in (d["stashes"] if d is Dictionary and d.get("stashes") is Array else []):
		if row is Array and row.size() == 2 and plan.any(func(s): return s["tile"] == Vector2i(int(row[0]), int(row[1]))):
			undone[Vector2i(int(row[0]), int(row[1]))] = true
	for n in spots:
		n.queue_redraw()
