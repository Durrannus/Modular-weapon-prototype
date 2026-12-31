extends Node2D
## Nib, the lone pup of the Hound Den, and what he digs up (the Game Bible, Highlands doc, "Pip and Nib"). He is not
## of the pack: he hides in a hole off its tunnels. Fed some meat or a bone he follows whoever fed him, lives at the
## base from then on, and on the moor he smells out buried caches: he runs to one, barks, and scrapes the ground open,
## and anybody with a shovel can dig there. He never fights and nothing hurts him. "Nothing the squad needs is ever in
## a cache."
##
## He digs the packed snow out of the way in the Den's maze too (Claude's; den_rooms.gd).
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - he follows whoever fed him last, or whoever last said "come along". Stand still beside him for a moment to
##     tell him to stay or to come. There is no calling him from afar.
##   - left far behind (or after the waystone, or a fall) he goes home and waits by the cave mouth.
##   - CACHES of them lie on the open moor of every land, never near the cave. Each is dug up once.
##   - a cache holds coins and one other thing, and one in five holds a found weapon part.
##   - "secret spots" are the hidden rooms behind a fake wall: he runs to the wall and barks at it. Nobody needs a shovel
##     there, only a pickaxe. The rooms that belong to a place's own puzzle (the Quarry's hut, the cellar) he leaves
##     alone: no hint is given of those.
##   - Pip sells the shovel, once Nib has been won. Since version 172 it goes on the bar and is dug with by hand too
##     (shovel.gd).
##   - what the world's save keeps: that he was won, his caches found and dug. He starts at the base.
##
## HIS PICTURES ARE STAND-INS: the approved snow hound's, made small by code (tools/new_art/make_den.py).

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const PX := Art.NEW_PX
const TILE := 32.0
const SORT_BIAS := 14.0
const FOODS := ["meat", "bone"]          # what wins him, in the order it is offered
const Shovel := preload("res://scripts/highlands/shovel.gd")
const SHOVEL := Shovel.ID
const VIEW8 := ["", "_se", "_s", "_sw", "_w", "_nw", "_n", "_ne"]

static var TROT := 130.0             # world units a second
static var DASH := 250.0             # and when he has fallen behind (a player walks 220)
static var HEEL := 58.0              # he stops this near whoever he follows (further off while they are fighting)
static var SMELL := 10.0             # tiles: a cache this near, and he is off
static var LOST := 34.0              # tiles: further behind than this for a while, and he goes home
static var STILL := 1.0              # seconds you stand still before he can be told anything
static var CACHE_COINS_MIN := 2
static var CACHE_COINS_MAX := 5
static var CACHE_PART := 0.2         # how often a cache holds a found weapon part
static var CACHE_MEMORY := 10        # and the Memory in each, for everybody ("ore, Memory, rare parts")
static var DRIFT := 6.0              # tiles: the Den's packed snow this near, and he goes to dig it out ...
static var DIG_OUT := 2.6            # ... in so many seconds
static var WALL_AGAIN := 90.0        # seconds before he barks at the same hidden room again

const SAYS := {
	"hungry": "He sniffs at your hand. He is hungry.",
	"won": "The pup eats, and follows you. Call him Nib.",
	"stay": "Nib stays here.",
	"come": "Nib comes along.",
	"home": "Nib has gone home to the cave.",
	"found": "Nib is barking. Something is buried there.",
	"wall": "Nib is barking at the rock. There is something behind it.",
	"no_shovel": "You need a shovel to dig here. Pip sells one.",
}

## What a cache can hold beside its coins: [what, how many], one of them by its own dice.
const FILLS := [["tin_bar", 2], ["copper_ore", 4], ["potion", 1], ["feather", 4], ["hide_large", 1], ["tin_ore", 6], ["bone", 2]]


class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


var game
var map: LandMap
var world: Node2D
var players: Array = []
var den                              # den.gd
var plan := {}
var sheet: Texture2D
var book := {}
var node: Piece
var clock := 0.0
var won := false
var mode := "hole"                   # hole, follow, stay, home, cache, bark
var owner_i := -1                    # the player he follows
var at := Vector2.ZERO               # his feet, world units
var facing := Vector2.DOWN
var going := 0.0                     # how fast he goes now
var anim := "sleep"
var anim_t := 0.0
var it := {}                         # his entry among the things that can be used
var caches: Array = []               # [{tile, at, state ("" not found, "found", "dug"), node}]
var hunt := -1                       # the cache he is after
var _way := PackedVector2Array()
var _way_k := 0
var _way_to := Vector2.INF
var _way_t := 0.0
var _sniff := 0.0
var _behind := 0.0
var _idle := 0.0                     # seconds he has stood still
var _bark := 0.0
var _still: Array = []               # how long each player has stood still
var _hole_awake := false
var _beg := 0.0                      # seconds until he may whine again (only for the ear)
var _walls := {}                     # a hidden room's veil -> the clock when he may bark at it again
var _wall := -1                      # the one he runs to or barks at
var _drift_again := 0.0              # the clock when he may try the packed snow again
var _wall_at := Vector2.ZERO         # where he stands to do it


func setup(plan_: Dictionary) -> void:
	plan = plan_
	book = Art.json("den/nib.json")
	sheet = Art.texture("den/nib.png")
	node = Piece.new()
	node.draws = _draw_nib
	world.add_child(node)
	at = hole_at()
	it = {"at": at, "radius": 44.0, "lift": 34.0, "text": "Nib", "words": func(i): return words(i), "can": func(i): return can(i), "use": func(i): use(i)}
	if game != null and "interactables" in game:
		game.interactables.append(it)
	for t: Vector2i in plan.get("caches", []):
		_make_cache(t)
	_place()


## Where he hides until somebody wins him: his hole off the tunnels, or on a land too cramped for them, the open Den.
func hole_at() -> Vector2:
	if bool(plan.get("ok", false)):
		var t: Vector2i = plan["pup"]
		return Vector2(float(t.x) + 0.5, float(t.y) + 0.7) * TILE
	var nav = _nav()
	var spot := (plan["yard"] as Vector2) * TILE + Vector2(40, 30)
	return _open(spot) if nav != null else spot


## Where he waits at the base: beside the smith, or the nearest open ground to there where nothing else can be used, so
## that standing by him you can still tell him to come.
func home_at() -> Vector2:
	var spot := Vector2(float(map.mouth.x) + 2.5, float(map.mouth.y) + 3.5) * TILE
	if game != null and "folk" in game and game.folk != null and game.folk.smith != null:
		spot = game.folk.smith_home() + Vector2(-52, 26)
	var nav = _nav()
	for ring in 9:
		for k in maxi(ring * 8, 1):
			var a := spot + Vector2.from_angle(PI * 0.5 + float(k) * TAU / maxf(ring * 8.0, 1.0)) * float(ring) * TILE
			if _alone(a) and (nav == null or nav.is_free(_tile(a))):
				return a
	return _open(spot)


func _alone(spot: Vector2) -> bool:
	if game == null or not ("interactables" in game):
		return true
	for other in game.interactables:
		if not is_same(other, it) and spot.distance_to(other["at"]) < float(other["radius"]) + 34.0 and other["can"].call(0):
			return false
	return true


func _open(spot: Vector2) -> Vector2:
	var nav = _nav()
	if nav == null:
		return spot
	var t := _tile(spot)
	if nav.is_free(t):
		return spot
	return nav.middle_of(nav.nearest_free(t, 5)) + Vector2(0, 6)


func _nav():
	return game.foes.nav if game != null and "foes" in game and game.foes != null else null


func _tools():
	return game.tools if game != null and "tools" in game else null


func _tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func _player(i: int):
	return players[i] if i >= 0 and i < players.size() and is_instance_valid(players[i]) else null


func _feet(p) -> Vector2:
	return p.global_position + Vector2(0, SORT_BIAS)


# --- Winning him, and telling him what to do ---------------------------------------------------------------------

func food_of(i: int) -> String:
	if _tools() == null or i < 0 or i >= _tools().hands.size():
		return ""
	for f in FOODS:
		if _tools().bag_of(i).count(f) > 0:
			return f
	return ""


func can(i: int) -> bool:
	if not won:
		return true
	if mode in ["cache", "bark", "wall", "wall_bark", "drift"] or i >= _still.size() or float(_still[i]) < STILL:
		return false
	# (He never stands in the way of anything else that can be used there.)
	var p = _player(i)
	for other in game.interactables:
		if not is_same(other, it) and p != null and p.global_position.distance_to(other["at"]) < float(other["radius"]) and other["can"].call(i):
			return false
	return true


func words(i: int) -> String:
	if not won:
		var f := food_of(i)
		return "Hold out your hand to the pup" if f == "" else ("Give the pup some meat" if f == "meat" else "Give the pup a bone")
	return "Stay, Nib" if mode == "follow" and owner_i == i else "Come along, Nib"


func use(i: int) -> void:
	if not won:
		feed(i)
	elif mode == "follow" and owner_i == i:
		_be("stay")
		den.tell(SAYS["stay"])
		_yip()
	else:
		owner_i = i
		_be("follow")
		den.tell(SAYS["come"])
		_yip()


func feed(i: int) -> bool:
	var f := food_of(i)
	if f == "":
		den.tell(SAYS["hungry"])
		Sounds.say(game, "nib_beg", 1.0, 0.0, at)
		return false
	_tools().bag_of(i).take(f, 1)
	won = true
	owner_i = i
	_be("follow")
	den.tell(SAYS["won"])
	_yip()
	den.save()
	return true


func _yip() -> void:
	Sounds.say(game, "nib_yip", 1.0, 0.0, at)


func _be(to: String) -> void:
	mode = to
	_way_to = Vector2.INF
	_behind = 0.0
	_idle = 0.0
	going = 0.0


# --- Getting about --------------------------------------------------------------------------------------------------

## A step towards `to`, round the rock. True once he is within `near` of it.
func _step(to: Vector2, pace: float, near: float, delta: float) -> bool:
	if at.distance_to(to) <= near:
		going = 0.0
		return true
	var nav = _nav()
	var next := to
	_way_t -= delta
	if nav != null and not nav.clear(at, to):
		if _way_t <= 0.0 or _way_to.distance_to(to) > 40.0:
			_way = nav.path(at, to)
			_way_k = 1 if _way.size() > 1 else 0
			_way_to = to
			_way_t = 0.5
		if _way.is_empty():
			going = 0.0
			return false
		while _way_k < _way.size() - 1 and at.distance_to(_way[_way_k]) < 6.0:
			_way_k += 1
		next = _way[_way_k]
	else:
		_way_to = Vector2.INF
		_way_t = 0.0
	going = move_toward(going, pace, 900.0 * delta)
	var d := next - at
	if d.length() > 0.5:
		facing = facing.lerp(d.normalized(), minf(delta * 12.0, 1.0)).normalized() if facing.dot(d) > -0.9 * d.length() else d.normalized()
	at = at.move_toward(next, going * delta)
	return false


func _nearest(spot: Vector2) -> float:
	var best := INF
	for k in players.size():
		if _player(k) != null:
			best = minf(best, (players[k].global_position as Vector2).distance_to(spot))
	return best


func _go_home(say := true) -> void:
	owner_i = -1
	_be("home")
	at = home_at()
	facing = Vector2.DOWN
	if say:
		den.tell(SAYS["home"])


func tick(delta: float) -> void:
	clock += delta
	while _still.size() < players.size():
		_still.append(0.0)
	for k in players.size():
		var p = _player(k)
		_still[k] = float(_still[k]) + delta if p != null and p.velocity.length() < 8.0 and not p.is_down else 0.0
	var was := at
	match mode:
		"hole":
			var near := _nearest(at)
			_hole_awake = near < 3.2 * TILE if not _hole_awake else near < 5.0 * TILE
			if _hole_awake:
				for k in players.size():
					if _player(k) != null and players[k].global_position.distance_to(at) <= near + 1.0:
						facing = (_feet(players[k]) - at).normalized()
						_beg -= delta
						if _beg <= 0.0 and food_of(k) != "":
							_beg = randf_range(5.0, 9.0)
							Sounds.say(game, "nib_beg", 1.0, 0.0, at)
		"follow":
			_follow(delta)
		"cache":
			_to_cache(delta)
		"bark":
			_scrape(delta)
		"wall", "wall_bark":
			_at_wall(delta)
		"drift":
			_at_drift(delta)
		"stay":
			if _nearest(at) > LOST * TILE:
				_behind += delta
				if _behind > 20.0:
					_go_home()
			else:
				_behind = 0.0
	_idle = 0.0 if at.distance_to(was) > 0.05 else _idle + delta
	it["at"] = at - Vector2(0, 8)
	_look(delta)
	_place()


func _follow(delta: float) -> void:
	var p = _player(owner_i)
	if p == null:
		_go_home(false)
		return
	var to := _feet(p)
	var d := at.distance_to(to)
	if d > LOST * TILE:
		_behind += delta
		if _behind > 3.0 or d > 3.0 * LOST * TILE:
			_go_home()
			return
	else:
		_behind = 0.0
	var heel: float = float(HEEL) * (2.0 if game.has_method("fight_near") and game.fight_near(owner_i) else 1.0)
	# (He sets off once you are a good way ahead and comes right up, so he does not shuffle at your every step.)
	if going > 0.0 or d > heel * 1.5:
		if _step(to, lerpf(float(TROT), float(DASH), clampf((d - heel * 1.5) / 160.0, 0.0, 1.0)), heel, delta):
			going = 0.0
	_sniff -= delta
	if _sniff <= 0.0:
		_sniff = 0.4
		var k := smell()
		if k >= 0:
			hunt = k
			_be("cache")
			_yip()
		elif smell_wall():
			_be("wall")
			_yip()
		elif _smell_drift():
			_be("drift")
			_yip()


# --- The hidden rooms -----------------------------------------------------------------------------------------------

## Is there a hidden room nobody has found that he can smell, and a place before its wall to bark from? (`_wall`, `_wall_at`.)
func smell_wall() -> bool:
	var nav = _nav()
	if nav == null:
		return false
	var best := float(SMELL) * TILE
	_wall = -1
	for v in map.veils.size() + _cracks().size():
		var t := _wall_tile(v)
		if t == LandMap.NOWHERE or float(_walls.get(v, -1.0)) > clock:
			continue
		var d := at.distance_to((Vector2(t) + Vector2(0.5, 0.5)) * TILE)
		if d >= best:
			continue
		for side: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var o := t + side
			if nav.is_free(o) and nav.joined(_tile(at), o) and nav.steps(at, (Vector2(o) + Vector2(0.5, 0.5)) * TILE) in range(0, int(SMELL * 2.5)):
				best = d
				_wall = v
				_wall_at = (Vector2(o) + Vector2(0.5, 0.6)) * TILE
				break
	return _wall >= 0


## The cracks in the rock with a grotto behind them (cracks.gd): numbered on from the hidden rooms.
func _cracks() -> Array:
	return game.cracks.spots if game != null and "cracks" in game and game.cracks != null else []


## The rock to dig at for hidden room or crack `v`; (-1, -1) where there is nothing left to find.
func _wall_tile(v: int) -> Vector2i:
	if v >= map.veils.size():
		var s = _cracks()[v - map.veils.size()]
		return LandMap.NOWHERE if s.open else s.way[0]
	var veil: Dictionary = map.veils[v]
	if not bool(veil.get("hidden", false)) or veil.has("hut") or veil.has("cellar") or map.opened.has(v):
		return LandMap.NOWHERE
	return veil.get("wall", LandMap.NOWHERE)


func _at_wall(delta: float) -> void:
	if _wall < 0 or _player(owner_i) == null or _wall_tile(_wall) == LandMap.NOWHERE:
		_be("follow")
		return
	if mode == "wall":
		_behind += delta
		if _step(_wall_at, DASH, 10.0, delta):
			_be("wall_bark")
			_bark = 0.0
			facing = ((Vector2(_wall_tile(_wall)) + Vector2(0.5, 0.5)) * TILE - at).normalized()
			den.tell(SAYS["wall"])
		elif _behind > 9.0:
			_walls[_wall] = clock + WALL_AGAIN      # (something is in his way)
			_be("follow")
		return
	_bark += delta
	if fmod(_bark, 0.7) < delta:
		_yip()
	if _bark > 9.0 or (_bark > 2.6 and _nearest(at) < 3.0 * TILE):
		_walls[_wall] = clock + WALL_AGAIN
		_be("follow")


# --- The packed snow in the Den (den_rooms.gd) ---------------------------------------------------------------------------

## Is the snow that shuts the pack's larder near, and a place before it he can get to? (`_wall_at`.)
func _smell_drift() -> bool:
	if den.rooms == null or den.rooms.snow_open or clock < _drift_again or den.rooms._near_snow(at) > DRIFT * TILE:
		return false
	_wall_at = den.rooms.snow_front(at)
	_bark = 0.0
	return _wall_at != Vector2.INF and _nav().steps(at, _wall_at) in range(0, int(DRIFT * 2.0))


## He runs to it and digs it out: DIG_OUT seconds, and there is the larder.
func _at_drift(delta: float) -> void:
	_behind += delta
	if den.rooms.snow_open or _player(owner_i) == null or _behind > 9.0 + float(DIG_OUT):
		_drift_again = clock + WALL_AGAIN
		_be("follow")
	elif _bark > 0.0 or _step(_wall_at, DASH, 8.0, delta):
		if _bark == 0.0:
			Sounds.say(game, "nib_dig", 1.0, 0.0, at)
			den.tell(den.rooms.SAYS["nib"])
			facing = den.rooms.snow_way(at)
		_bark += delta
		if _bark >= float(DIG_OUT):
			den.rooms.open_snow()
			_yip()


# --- The caches -----------------------------------------------------------------------------------------------------

func _make_cache(t: Vector2i) -> void:
	var n := Piece.new()
	n.position = Vector2(float(t.x) + 0.5, float(t.y) + 0.5) * TILE
	n.z_index = -9                   # on the ground, under whoever walks there
	var c := {"tile": t, "at": n.position, "state": "", "node": n}
	n.visible = false
	n.draws = func(p: Piece) -> void: den.put(p, "hole" if c["state"] == "dug" else "earth", Vector2.ZERO)
	world.add_child(n)
	caches.append(c)
	var k := caches.size() - 1
	if game != null and "interactables" in game:
		game.interactables.append({"at": n.position, "radius": 46.0, "lift": 26.0, "text": "Dig here", "can": func(_i): return c["state"] == "found",
			"words": func(i): return "Dig here" if has_shovel(i) else "Dig here (you need a shovel)", "use": func(i): _dig_here(k, i)})


## The nearest cache nobody has found that he can smell and walk to, or -1.
func smell() -> int:
	var nav = _nav()
	var best := -1
	var best_d := float(SMELL) * TILE
	for k in caches.size():
		var c: Dictionary = caches[k]
		var d := at.distance_to(c["at"])
		if str(c["state"]) != "" or d >= best_d:
			continue
		if nav != null and not (nav.is_free(c["tile"]) and nav.joined(_tile(at), c["tile"]) and nav.steps(at, c["at"]) <= int(SMELL * 2.0)):
			continue
		best = k
		best_d = d
	return best


## How many lie there that nobody has found.
func hidden() -> int:
	return caches.filter(func(c): return str(c["state"]) == "").size()


## Cache k is found, however it was: the earth over it shows, and anybody with a shovel can dig there.
func find(k: int) -> void:
	if k < 0 or k >= caches.size() or str(caches[k]["state"]) != "":
		return
	caches[k]["state"] = "found"
	_show(caches[k])


## Pip's map (pips_wares.gd): the one nearest the cave that nobody has found. False when there is none left.
func chart() -> bool:
	var best := -1
	for k in caches.size():
		if str(caches[k]["state"]) == "" and (best < 0 or _from_cave(k) < _from_cave(best)):
			best = k
	find(best)
	return best >= 0


func _from_cave(k: int) -> float:
	return Vector2(caches[k]["tile"] - map.mouth).length()


## The crosses on the map: where a cache has been found and not dug yet, in tiles (charts.gd).
func crosses() -> Array:
	return caches.filter(func(c): return str(c["state"]) == "found").map(func(c): return Vector2(c["tile"]) + Vector2(0.5, 0.5))


func _to_cache(delta: float) -> void:
	if hunt < 0 or str(caches[hunt]["state"]) != "" or _player(owner_i) == null:
		_be("follow")
		return
	_behind += delta
	if _step(caches[hunt]["at"] + Vector2(0, 8), DASH, 10.0, delta):
		_be("bark")
		_bark = 0.0
		Sounds.say(game, "nib_dig", 1.0, 0.0, at)
		facing = Vector2.DOWN
	elif _behind > 9.0:
		_be("follow")               # (something is in his way: he gives it up for now)


func _scrape(delta: float) -> void:
	_bark += delta
	var c: Dictionary = caches[hunt]
	if fmod(_bark, 0.7) < delta:
		_yip()
	if _bark > 1.3 and str(c["state"]) == "":
		find(hunt)
		Sounds.say(game, "nib_found", 1.0, 0.0, at)
		den.tell(SAYS["found"])
		den.save()
	# He stays by it barking until somebody has come, dug it, or he has had enough.
	if str(c["state"]) == "dug" or _bark > 9.0 or (_bark > 2.6 and _nearest(at) < 3.0 * TILE):
		_be("follow")


func _show(c: Dictionary) -> void:
	c["node"].visible = str(c["state"]) != ""
	c["node"].queue_redraw()


func has_shovel(i: int) -> bool:
	return _tools() != null and i >= 0 and i < _tools().hands.size() and _tools().bag_of(i).count(SHOVEL) > 0


## What cache k holds: worked out from the land's number, so waiting or trying again changes nothing.
func holds(k: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "a buried cache", k])
	var coins := rng.randi_range(int(CACHE_COINS_MIN), maxi(int(CACHE_COINS_MAX), int(CACHE_COINS_MIN)))
	var fill: Array = FILLS[rng.randi_range(0, FILLS.size() - 1)]
	var dice: Array = [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()]
	return {"coins": coins, "item": fill, "part": LootPlan.roll_part("chest", dice) if rng.randf() < float(CACHE_PART) else ""}


## The cache nearest to where the blade goes in, or to the feet of whoever digs, that is found and not dug (-1: none).
func open_near(blade: Vector2, feet: Vector2, reach: float) -> int:
	var best := -1
	var best_d := reach
	for k in caches.size():
		var d := minf(blade.distance_to(caches[k]["at"]), feet.distance_to(caches[k]["at"]))
		if str(caches[k]["state"]) == "found" and d <= best_d:
			best = k
			best_d = d
	return best


## "Dig here": whoever has a shovel digs, with the move (shovel.gd), and the cache opens as the blade goes in.
func _dig_here(k: int, i: int) -> void:
	var p = _player(i)
	if has_shovel(i) and p != null and Shovel.sheet(p) != null:
		_tools().hands[i].shovel.start(p, caches[k]["at"] - p.global_position, k)
	else:
		dig(k, i)


func dig(k: int, i: int) -> bool:
	var c: Dictionary = caches[k]
	if str(c["state"]) != "found":
		return false
	if not has_shovel(i):
		den.tell(SAYS["no_shovel"])
		return false
	c["state"] = "dug"
	_show(c)
	var h := holds(k)
	var from: Vector2 = c["at"]
	game.loot.give(i, "coins", int(h["coins"]), from)
	game.loot.give(i, str(h["item"][0]), int(h["item"][1]), from, 0.15)
	for j in players.size():
		if _player(j) != null:
			game.loot.give(j, "memory", int(CACHE_MEMORY), from, 0.1)
	if str(h["part"]) != "":
		game.loot.drop_part(str(h["part"]), from + Vector2(0, 26), from)
	Sfx.play(game, "thud", -7.0, 1.2)
	Sfx.play(game, "pickup", -8.0, 1.0)
	den.save()
	return true


# --- How he looks ---------------------------------------------------------------------------------------------------

func _look(delta: float) -> void:
	var want := "idle"
	if going > 12.0:
		want = "move"
	elif mode == "hole":
		want = "idle" if _hole_awake else "sleep"
	elif mode in ["bark", "wall_bark"] or (mode == "drift" and _bark > 0.0):
		want = "crouch"
	elif mode in ["stay", "home"] and _idle > 6.0:
		want = "sleep"
	if want == anim:
		anim_t += delta
		return
	# He lies down before he sleeps, and gets up after.
	if want == "sleep" and anim != "liedown":
		want = "liedown"
	elif want == "sleep" and anim_t < _length("liedown"):
		anim_t += delta
		return
	elif want == "idle" and anim == "sleep":
		want = "wake"
	elif want == "idle" and anim == "wake" and anim_t < _length("wake"):
		anim_t += delta
		return
	anim = want
	anim_t = 0.0


func _length(name: String) -> float:
	var r: Dictionary = (book.get("rows", {}) as Dictionary).get(name, {})
	return float(r.get("frames", 1)) / maxf(float(r.get("fps", 8.0)), 0.1)


func _place() -> void:
	node.position = at - Vector2(0, SORT_BIAS)
	node.queue_redraw()


func _draw_nib(n: Piece) -> void:
	if sheet == null or book.is_empty():
		return
	var rows: Dictionary = book["rows"]
	var view := posmod(roundi(facing.angle() / (PI / 4.0)), 8)
	var name := anim + str(VIEW8[view])
	var flip := false
	if not rows.has(name):
		# (seen from three sides only: the side turned round for the left)
		var side := "_s" if view in [2] else ("_n" if view in [6] else "")
		name = anim + side
		flip = side == "" and view in [3, 4, 5]
	var r: Dictionary = rows.get(name, {})
	if r.is_empty():
		return
	var f := int(anim_t * float(r["fps"]))
	f = mini(f, int(r["frames"]) - 1) if anim in ["liedown", "wake"] else posmod(f, int(r["frames"]))
	var cell := Vector2(book["cell"][0], book["cell"][1])
	var feet := Vector2(book["feet"][0], book["feet"][1])
	var pts := PackedVector2Array()
	for a in 12:
		pts.append(Vector2(cos(float(a) * TAU / 12.0) * 13.0, SORT_BIAS - 1.0 + sin(float(a) * TAU / 12.0) * 4.0))
	n.draw_colored_polygon(pts, Color(0.03, 0.03, 0.05, 0.3))
	var size := cell * PX
	var corner := Vector2(0, SORT_BIAS) - feet * PX
	if flip:
		corner.x = -(cell.x - feet.x) * PX
		size.x = -size.x
	n.draw_texture_rect_region(sheet, Rect2(corner, size), Rect2(Vector2(f, int(r["row"])) * cell, cell))


# --- The save ---------------------------------------------------------------------------------------------------------

func data() -> Dictionary:
	var found: Array = []
	for c in caches:
		if str(c["state"]) != "":
			found.append([c["tile"].x, c["tile"].y, str(c["state"])])
	return {"won": won, "caches": found}


func set_data(d) -> void:
	if not (d is Dictionary):
		return
	won = d.get("won") is bool and bool(d["won"])
	for row in (d["caches"] if d.get("caches") is Array else []):
		if not (row is Array) or row.size() < 3 or not (str(row[2]) in ["found", "dug"]):
			continue
		for c in caches:
			if c["tile"] == Vector2i(int(row[0]), int(row[1])):
				c["state"] = str(row[2])
				_show(c)
	if won:
		_go_home(false)
		_place()


## Online: what must be the same on both computers (asked by den.gd).
func net_state() -> Array:
	var out: Array = [won, mode, owner_i, at, hunt, _wall, _behind, _idle, _bark]
	for c in caches:
		out.append(str(c["state"]))
	return out
