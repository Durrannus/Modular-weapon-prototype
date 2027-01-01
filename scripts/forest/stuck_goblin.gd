extends Node2D
## THE GOBLIN IN THE ROOTS (1 January 2027; the Game Bible, Highlands doc, Rattlecrown tab): Hollowoak's trader went after mushrooms and
## the forest closed on him. You hear him shout from the path, an axe that goes through ancient roots (forest_finds.gd ROOT_AXE) cuts him
## free, he thanks you and walks off, and his stall at the goblins' market is open from the next time nobody is looking at it
## (goblin_split.gd `find`), or from its first day where Rattlecrown has not fallen yet.
##
## HE BRINGS HIS OWN KNOT OF ROOTS: some forests have no ancient ones, and no land is laid in another way for him. His place is chosen
## once in the forest as it came out (`lay`, on the thread that lays it: forest_job.gd), kept in the world's save with the forest's other
## people (forest_life.gd `world_data`), and he is put there at every opening before the save's own changes are done. So a world
## that was first opened without him has him too, and nothing that was there has moved. His roots are one of the map's `roots` like the others: what an axe
## does to them, what a lesser one is told, and that they stay cut, is all theirs.
##
## Where: in the further half of the forest (FAR_IN), with his back to the wood and open ground before him, beside a side way and off the
## ones many feet have worn, nobody's place and on nobody's fight; and never where anybody would have to go another way round for him.
## As everywhere here, what he does goes by the game's tick; how he looks is his own.
##
## Claude's: all of it but that he is in roots, shouts, and needs the iron axe. His pictures are stand-ins (the art thread's).

const Art := preload("res://scripts/art.gd")
const Breath := preload("res://scripts/breath.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Net := preload("res://scripts/net/net.gd")
const Sounds := preload("res://scripts/sounds.gd")

const WHO := "hollowoak"              # his stall at the market (goblin_market.gd TRADERS)
const WIDE := 6                       # tiles his roots lie across, two deep; cut, the two in the middle are free
const FREE := [2, 3]
const FAR_IN := 0.5                   # how deep in the forest he may be, at the least (forest_map.gd `share`) ...
const BEST_IN := 0.68                 # ... and where he would be if there were a place for him anywhere
const OFF := 2.0                      # tiles from his middle to the middle of any way, at the least (a way is five wide) ...
const NEARER := [1.0, 0.75, 0.55]     # where a forest has no room for him so far from everything else, he lies this much nearer
const WELL_OFF := 5.0                 # ... and at best
const WOODS := [ForestMap.OLD_WOODS, ForestMap.BOG, ForestMap.THORNS, ForestMap.FERNS, ForestMap.EDGE]


# --- Where he is ------------------------------------------------------------------------------------------------------------

## Puts him in this forest: {} if it has no room for him (none so far). `kept`: where he was the last time ([x, y]), or null.
## `trails`: the elves' steps (herb_plan.gd), which he keeps off.
static func lay(map: ForestMap, kept = null, trails := []) -> Dictionary:
	var at := ForestMap.NOWHERE
	if kept is Array and kept.size() == 2 and (kept[0] is int or kept[0] is float) and (kept[1] is int or kept[1] is float):
		at = Vector2i(int(kept[0]), int(kept[1]))
		if not _room(map, at):
			at = ForestMap.NOWHERE
	if at == ForestMap.NOWHERE:
		at = _choose(map, trails)
	if at == ForestMap.NOWHERE:
		return {}
	var tiles: Array = []
	var all: Array = []
	for y in [at.y - 1, at.y]:
		for n in WIDE:
			var t := Vector2i(at.x + n, y)
			map.thick[ForestMap.key(t.x, t.y)] = ForestMap.ROOTS
			all.append(t)
			if n in FREE:
				tiles.append(t)
	var b := posmod(hash([map.seed_value, "the goblin in the roots"]), 2)
	var piece := {"piece": ["roots_a", "roots_b"][b], "at": Vector2(at.x + WIDE * 0.5, at.y + 0.9), "flip": false}
	map.stood.append(piece)
	map.roots.append({"at": Vector2i(at.x + 2, at.y), "tiles": tiles, "all": all, "stands": piece, "cut": false, "secret": ForestMap.NOWHERE, "holds": "", "who": WHO, "place": at})
	return map.roots[-1]


## His roots among the map's, or {}.
static func of(map: ForestMap) -> Dictionary:
	for r in map.roots:
		if r.has("who"):
			return r
	return {}


## Could his roots lie here (`at`: their lower left tile)? The middle of them on open ground, their ends on it or in the wood, their backs to
## the wood, and the ground before them free, three tiles deep.
static func _room(map: ForestMap, at: Vector2i) -> bool:
	if not map.region.grow(-4).encloses(Rect2i(at.x, at.y - 2, WIDE, 6)):
		return false
	var wood := 0
	for n in WIDE:
		for y in range(at.y - 2, at.y + 4):
			var x := at.x + n
			var open := map.walkable(x, y)
			if y == at.y - 2:
				wood += 0 if open else 1
			elif not map.ground(x, y) in WOODS or not map.owns(x, y) or map.kind(x, y) == ForestMap.PATH:
				return false
			elif not open and (y > at.y or n > 0 and n < WIDE - 1 or not map.thick[ForestMap.key(x, y)] in [ForestMap.TREES, ForestMap.BRAMBLES]):
				return false
	return wood >= WIDE - 2


static func _choose(map: ForestMap, trails: Array) -> Vector2i:
	var far := map.steps([Vector2i(map.spawn)])
	var near := _what_is_near(map, trails)
	for room: float in NEARER:
		var at := _best(map, far, near, room)
		if at != ForestMap.NOWHERE:
			return at
	return ForestMap.NOWHERE


## The best of every open tile somebody can walk to with the wood right above it. `room`: how much of what he keeps off he does keep off.
static func _best(map: ForestMap, far: PackedInt32Array, near: Dictionary, room: float) -> Vector2i:
	var w := map.region.size.x
	var best := ForestMap.NOWHERE
	var least := INF
	for y in range(6, map.region.size.y - 6):
		Breath.take()
		for i in range(y * w + 6, (y + 1) * w - 6):
			if far[i] < 0 or far[i - w] >= 0 or map.share[i] < FAR_IN:
				continue
			var at := map.region.position + Vector2i(i - y * w - 2, y + 1)
			if _room(map, at):
				var cost := _cost(map, at, near, room)
				if cost < least and _walked(map, far, at) and not _shuts(map, at):
					least = cost
					best = at
	return best


## {"things": what he may not be near [[tile, how near]], "main", "side": the ways' tiles}
static func _what_is_near(map: ForestMap, trails: Array) -> Dictionary:
	var things: Array = []
	for s in map.spots:
		things.append([Vector2(s["at"]), 9.0 if s["kind"] in ["fight", "trap"] else 6.0])
	for s in map.stood + map.small + map.little:
		things.append([Vector2(s["at"]), 5.0])
	for h in map.herbs:
		things.append([Vector2(h["at"]), 4.0])
	for p in map.places:
		things.append([Vector2(p["at"]), float(maxi(p["half"].x, p["half"].y)) + 9.0])
	for t in map.things:
		things.append([Vector2(t["x"], t["y"]) / 16.0, 4.0])
	for trail in trails:
		for step in trail:
			things.append([step["at"], 4.0])
	var out := {"things": things, "main": [], "side": []}
	for w in map.ways:
		out["main" if w["main"] else "side"].append_array(w["line"])
	return out


## How badly he would lie there: INF where he may not.
static func _cost(map: ForestMap, at: Vector2i, near: Dictionary, room: float) -> float:
	var mid := Vector2(at) + Vector2(WIDE * 0.5, 0.0)
	var cost := absf(map.share_at(mid) - BEST_IN) * 20.0
	for e in near["things"]:
		var d: float = mid.distance_to(e[0])
		if d < e[1] * room:
			return INF
		cost += maxf(e[1] + 4.0 - d, 0.0)
	for t: Vector2i in near["main"]:
		if mid.distance_squared_to(Vector2(t)) < 64.0:
			return INF
	var side := INF
	for t: Vector2i in near["side"]:
		side = minf(side, mid.distance_squared_to(Vector2(t)))
	side = sqrt(side)
	return INF if side > 13.0 or side < OFF else cost + absf(side - WELL_OFF) * (4.0 if side < WELL_OFF else 1.0)


## Can somebody walk to him, without an axe?
static func _walked(map: ForestMap, far: PackedInt32Array, at: Vector2i) -> bool:
	var t := at + Vector2i(2, 1) - map.region.position
	return far[t.y * map.region.size.x + t.x] >= 0


## Would he be in anybody's way: does the ground round him hang together without what he lies on?
static func _shuts(map: ForestMap, at: Vector2i) -> bool:
	var box := Rect2i(at.x - 5, at.y - 6, WIDE + 10, 12)
	var his := Rect2i(at.x, at.y - 1, WIDE, 2)
	var all := _flood(map, box, at + Vector2i(2, 1), Rect2i())
	for t in all.keys():
		if his.has_point(t):
			all.erase(t)
	return _flood(map, box, at + Vector2i(2, 1), his).size() < all.size()


static func _flood(map: ForestMap, box: Rect2i, from: Vector2i, but: Rect2i) -> Dictionary:
	var seen := {from: true}
	var line := [from]
	while not line.is_empty():
		var t: Vector2i = line.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to: Vector2i = t + d
			if box.has_point(to) and not but.has_point(to) and not seen.has(to) and map.walkable(to.x, to.y):
				seen[to] = true
				line.append(to)
	return seen


# --- What he does -----------------------------------------------------------------------------------------------------------

const TILE := 32.0
const UNIT := Art.NEW_PX
const STUCK := "forest/folk/stuck_goblin.json"     # him in the roots: made for these two tangles, drawn over them
const BOOK := "foes/enemies.json"                  # ... and out of them: one of the market's, with nothing in his hands
const KIND := "goblin_market"
static var CALLS := 15.0              # tiles: he shouts to whoever comes so near ...
const AGAIN := 9.0                    # ... and again after so many seconds, for as long as they are
const LEAVES := 1.6                   # ... times CALLS away, and the next time he comes near he says it all again
const SHOUT := "“Oi! Over here! The roots have got me!”"
const THANKS := ["“Free! I owe you one. Come and see me at the market!”", "“Free! I owe you one. I’m away home!”"]      # (the second while there is no market yet)
const STANDS := [0.9, 2.6]            # seconds: he gets his feet under him, then waves, until ...
const ASIDE := 15.0                   # world units: he comes out to the side whoever cut him free is not standing on
const PACE := 3.0                     # ... he walks off, so many tiles a second
const LEG := 42.0                     # tiles he looks ahead for the next stretch of his way
const SEEN := Vector2(720, 460)       # half of what a player sees, and him besides (world units): past it he is gone
const FADES := 0.8                    # seconds, where there is no way on

var game
var map: ForestMap
var view                              # forest_view.gd
var players: Array = []
var roots := {}                       # his line of the map's `roots`
var him: Folk.Actor
var out := -1.0                       # seconds since he was cut free (-1: he is stuck, or gone)
var gone := false
var feet := Vector2.ZERO              # where he stands (world units)
var _told := {}                       # the players near him who have heard him out
var _next := 0.0                      # until he shouts again
var _way := PackedVector2Array()
var _n := 0
var _fade := -1.0
var _looks := ""


func setup() -> void:
	roots = of(map)
	if roots.is_empty() or roots["cut"]:
		gone = true
		_is_found()                       # (a world whose goblins fall out later hears of it, too)
		return
	feet = roots["stands"]["at"] * TILE
	him = Folk.Actor.new()
	him.size = UNIT / Folk.Actor.PX
	game.world.add_child(him)
	var its: Dictionary = Art.json(STUCK)[roots["stands"]["piece"]]
	_wears(its, "stuck")
	him.at = float(posmod(map.seed_value, 7)) * 0.1
	var off := Vector2(its["feet_from_piece_foot"][0], its["feet_from_piece_foot"][1]) * UNIT
	him.position = Vector2(feet.x + off.x, feet.y + 1.0)
	him.ahead = Folk.Actor.LIFT + 1.0 - off.y


## One of his pictures (`its`: a strip of its own file).
func _wears(its: Dictionary, name: String) -> void:
	if _looks == name:
		return
	_looks = name
	var frame: Array = its.get("frame", [67, 64])
	var foot: Array = its.get("origin_feet", [31, 60])
	him.sheet = Art.texture(its["file"])
	him.origin = Vector2(foot[0], foot[1])
	him.strips = {name: {"box": [0, 0, int(frame[0]) * int(its["frames"]), frame[1]], "frames": its["frames"], "fps": its["fps"]}}
	him.play(name)


func _strip(name: String) -> void:
	_wears(Art.json(BOOK)["enemies"][KIND]["strips"][name], name)


func _process(delta: float) -> void:
	if him != null:
		him.step(delta)


func tick(delta: float) -> void:
	if gone:
		return
	if out < 0.0:
		_shout(delta)
		if roots["cut"]:
			_cut_free()
		return
	out += delta
	him.position = feet - Vector2(0, Folk.Actor.LIFT)
	if out < STANDS[0]:
		_strip("idle_front")
	elif out < STANDS[1]:
		_strip("wave_front")
	else:
		_walk(delta)


## Who comes near hears him out once, and then his voice every few seconds until they are at the roots.
func _shout(delta: float) -> void:
	_next -= delta
	var near := INF
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		var d: float = players[i].global_position.distance_to(feet) / TILE
		near = minf(near, d)
		if d < CALLS and not _told.has(i):
			_told[i] = true
			_next = 0.0
			if not Net.online() or i == Net.me():
				game.loot.say(SHOUT)
		elif d > CALLS * LEAVES:
			_told.erase(i)
	if near < CALLS and _next <= 0.0:
		_next = AGAIN
		Sounds.say(self, "goblin_warrior_notice", 1.15, 0.0, feet)


func _cut_free() -> void:
	out = 0.0
	var by = null
	for p in players:
		if is_instance_valid(p) and (by == null or p.global_position.distance_to(feet) < by.global_position.distance_to(feet)):
			by = p
	feet.x += ASIDE if by == null or by.global_position.x <= feet.x else -ASIDE
	him.ahead = 0.0
	him.under = "shadow_s"
	_told.clear()
	game.loot.say(THANKS[0 if game.split != null and game.split.market != null else 1])
	Sounds.say(self, "goblin_warrior_notice", 1.25, 0.0, feet)
	_is_found()


func _is_found() -> void:
	if not roots.is_empty() and game.split != null:
		game.split.find(WHO)


## He goes the way everybody goes, towards the forest's way in, a stretch at a time, until nobody can see him.
func _walk(delta: float) -> void:
	if not _in_sight():
		_away()
		return
	if _fade >= 0.0:
		_fade += delta
		him.modulate.a = maxf(1.0 - _fade / FADES, 0.0)
		if _fade >= FADES:
			_away()
		return
	if _n >= _way.size():
		_way = _stretch()
		_n = 1
		if _way.size() < 2:
			_fade = 0.0
			return
	var to := _way[_n]
	var step := feet.move_toward(to, PACE * TILE * delta) - feet
	feet += step
	if absf(step.x) > absf(step.y):
		_strip("move")
		him.scale.x = signf(step.x)
	elif step != Vector2.ZERO:
		_strip("move_back" if step.y < 0.0 else "move_front")
		him.scale.x = 1.0
	if feet.distance_squared_to(to) < 1.0:
		_n += 1


func _in_sight() -> bool:
	return players.any(func(p): return is_instance_valid(p) and absf(p.global_position.x - feet.x) < SEEN.x and absf(p.global_position.y - feet.y) < SEEN.y)


## The next of it: to the tile of a way, not too far off, that lies nearest the way in.
func _stretch() -> PackedVector2Array:
	var at := feet / TILE
	var home := Vector2(map.spawn)
	var best := at
	for w in map.ways:
		for t: Vector2i in w["line"]:
			if Vector2(t).distance_to(at) < LEG and Vector2(t).distance_to(home) < best.distance_to(home) - 2.0 and map.walkable(t.x, t.y):
				best = Vector2(t)
	return game.foes.nav.path(feet, Nav.middle_of(Vector2i(best))) if best != at else PackedVector2Array()


func _away() -> void:
	gone = true
	him.queue_free()
	him = null


func world_data() -> Dictionary:
	return {} if roots.is_empty() else {"stuck": [roots["place"].x, roots["place"].y]}


func net_state() -> Array:
	return [out, gone, feet, _told.size(), _n, _way.size()]
