extends Node
## THE LITTLE CRITTERS OF THE HIGHLANDS (Darren, 30 December 2026: "add little things like the crows about the land or
## little critters crawling on things etc. u don't interact with them but they just make it more alive"). Beetles and
## snails on the boulders, spiders and woodlice under the hill, butterflies and bees at the flowers, a dragonfly and a frog by
## the water, small birds, a white mouse in the snow; by night glow-worms, and moths round the lights.
##
## THEY ARE ONLY TO LOOK AT. Nothing in the game's rules reads them, they are in no group, nothing of them is saved or sent
## online, and they use a dice of their own, never the game's (sim.gd): each player's screen has its own. They live only round
## the screen and come and go off its edge, never appearing or vanishing in sight. None in a base, a boss's ground, the
## Scrapyard or the Hound Den, and none by a thing somebody can use; they clear off from a fight.
##
## Beside it in critters/: spots.gd (where each lives), critter.gd and crawler.gd, flyer.gd, hopper.gd (how). The pictures
## are art/critters/, stand-ins. Every kind, number and habit is Claude's.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Spots := preload("res://scripts/highlands/critters/spots.gd")
const Critter := preload("res://scripts/highlands/critters/critter.gd")
const Crawler := preload("res://scripts/highlands/critters/crawler.gd")
const Flyer := preload("res://scripts/highlands/critters/flyer.gd")
const Hopper := preload("res://scripts/highlands/critters/hopper.gd")

static var ON := 1
static var MOST := 30                # on the screen and just off it: about a third of them are in sight
static var UNDER := 0.45             # of that, under the hill

const TILE := 32.0
const RING := 260.0                  # how far off the screen they may be put
const GONE := 320.0                  # and how far off it they are let go
const JUMP := 200.0                  # the view moving this far in a frame is a jump, not a walk...
const STILL := 30.0                  # ...and it has come to rest once it moves less than this
const EVERY := 0.15                  # seconds between two tries at finding a place for one more
const FIGHT := 300.0                 # they clear off from this close to somebody in a fight

## kind: how it lives; how often it is picked by day, by night; the most of it at once.
const KINDS := {
	"beetle": {"is": Crawler, "day": 4.0, "night": 2.0, "most": 5},
	"snail": {"is": Crawler, "day": 2.5, "night": 2.5, "most": 4},
	"spider": {"is": Crawler, "day": 2.0, "night": 2.0, "most": 3},
	"woodlouse": {"is": Crawler, "day": 1.5, "night": 1.5, "most": 6},
	"glow_worm": {"is": Crawler, "day": 0.0, "night": 5.0, "most": 5},
	"butterfly_cream": {"is": Flyer, "day": 4.0, "night": 0.0, "most": 5},
	"butterfly_blue": {"is": Flyer, "day": 3.0, "night": 0.0, "most": 4},
	"bee": {"is": Flyer, "day": 4.0, "night": 0.0, "most": 5},
	"dragonfly": {"is": Flyer, "day": 3.0, "night": 0.0, "most": 2},
	"moth": {"is": Flyer, "day": 1.0, "night": 5.0, "most": 5},
	"bird": {"is": Hopper, "day": 2.0, "night": 0.0, "most": 4},
	"frog": {"is": Hopper, "day": 3.0, "night": 3.0, "most": 2},
	"mouse": {"is": Hopper, "day": 3.0, "night": 3.0, "most": 2},
}

## THE CROWS UP ON THINGS (herd.gd has the crows themselves): one in so many of the moor's cairns and standing stones has one,
## and the Watchpost's old walls. The piece -> [where its feet are, from the piece's own foot, in its pixels].
const PERCH_ONE_IN := 4
const PERCHES := {"cairn_a": [-2, 63], "cairn_b": [2, 61], "stone_a": [-12, 77], "stone_b": [18, 73]}

var game
var map: LandMap
var land
var nav
var world: Node2D
var players: Array = []
var book := {}
var sheet: Texture2D
var spots: Spots
var all: Array = []                  # every critter there is
var lights: Array = []               # what a moth goes to: [{at, lift, under}]
var _dice := RandomNumberGenerator.new()
var _view := Rect2()
var _try := 0.0
var _look := 0.0
var _fight := false
var _turn := 0                       # whose light is looked at next
var _begun := false


## The critters of a Highlands game that is being made.
static func of(g) -> Node:
	var c = new()
	c.name = "Critters"
	c.game = g
	c.map = g.map
	c.land = g.land
	c.nav = g.foes.nav
	c.world = g.world
	c.players = g.players
	g.add_child(c)
	c.setup()
	return c


func setup() -> void:
	book = Art.json(Critter.BOOK).get("critters", {})
	sheet = Art.texture("critters/critters.png")
	_dice.randomize()
	spots = Spots.new()
	spots.c = self
	spots.map = map
	spots.game = game
	spots.dice = _dice


func tile_of(at: Vector2) -> Vector2i:
	return Vector2i((at / TILE).floor())


func night() -> float:
	return LandLight.night if LandLight.on else 0.0


## How far the nearest player is, and where.
func near(at: Vector2) -> float:
	return at.distance_to(nearest(at)) if not players.is_empty() else INF


func nearest(at: Vector2) -> Vector2:
	var best := Vector2(1e6, 1e6)
	for p in players:
		if is_instance_valid(p):
			var feet: Vector2 = p.global_position + Vector2(0, Critter.SORT_BIAS)
			if at.distance_squared_to(feet) < at.distance_squared_to(best):
				best = feet
	return best


## How many are within `reach` of a place (of one kind, or of any).
func about(at: Vector2, reach: float, kind := "") -> int:
	return all.filter(func(n): return (kind == "" or n.kind == kind) and n.feet.distance_to(at) < reach).size()


func out_of_hours(kind: String) -> bool:
	return float(KINDS[kind]["night" if night() > 0.5 else "day"]) <= 0.0


# --- Every frame -----------------------------------------------------------------------------------------------------

## (In _process, not on the game's ticks: they are looks, each machine's own.)
func _process(delta: float) -> void:
	if ON == 0 or game.rig == null or book.is_empty():
		clear()
		return
	var was := _view
	_view = game.rig.view_rect()
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_about()
	var moved := was.get_center().distance_to(_view.get_center())
	if moved > JUMP:
		clear()
	if not _begun:
		if moved > STILL and was.has_area():
			return
		_begun = true
		_look_about()
		for k in MOST * 6:
			_one_more(true)
	_try -= delta
	if _try <= 0.0 and not _fight:
		_try = EVERY
		_one_more(false)
	_tick_all(delta)


func _tick_all(delta: float) -> void:
	var stays := _view.grow(GONE)
	var seen := _view.grow(24.0)
	for n in all.duplicate():
		n.tick(delta)
		var at: Vector2 = n.drawn_at()
		if n.done or not stays.has_point(at) or n.leaving and not seen.has_point(at):
			all.erase(n)
			n.queue_free()
	for k in mini(3, all.size()):
		_turn = (_turn + 1) % all.size()
		all[_turn].take_light()


func clear() -> void:
	for n in all:
		n.queue_free()
	all.clear()
	_begun = false


## Twice a second: the lights a moth would see, and whether anybody is in a fight.
func _look_about() -> void:
	_fight = false
	for i in players.size():
		if is_instance_valid(players[i]) and game.fight_near(i):
			_fight = true
			for n in all:
				if not n.leaving and n.feet.distance_to(players[i].global_position) < FIGHT:
					n.clear_off(players[i].global_position)
	lights.clear()
	var area := _view.grow(RING)
	for l in LandLight.extra:
		if float(l.get("strength", 1.0)) > 0.3:
			_add_light(Vector2(l["x"], l["y"]) * 2.0, 20.0, area)
	if game.homes != null:
		for l in game.homes.lights():
			_add_light(Vector2(l["x"], l["y"]) * 2.0, 22.0, area)
	var a := LandMap.tile_at(floori(area.position.x / TILE), floori(area.position.y / TILE))
	var b := LandMap.tile_at(floori(area.end.x / TILE), floori(area.end.y / TILE))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for l in map.lamps_in(x, y):
				_add_light(Vector2(l["x"], l["y"]) * 2.0, 28.0, area)


## (A torch or a lantern somebody has put down is in the base's list and among the map's lamps: it is one light.)
func _add_light(at: Vector2, lift: float, area: Rect2) -> void:
	if area.has_point(at) and not lights.any(func(l): return l["at"].distance_to(at) < 12.0):
		var t := tile_of(at)
		lights.append({"at": at, "lift": lift, "under": map.kind(t.x, t.y) == LandMap.FLOOR})


# --- One more --------------------------------------------------------------------------------------------------------

func most() -> int:
	var t := tile_of(_view.get_center())
	return ceili(MOST * UNDER) if map.kind(t.x, t.y) == LandMap.FLOOR else MOST


func _pick() -> String:
	var when := "night" if night() > 0.5 else "day"
	var sum := 0.0
	for k in KINDS:
		sum += float(KINDS[k][when])
	var at := _dice.randf() * sum
	for k in KINDS:
		at -= float(KINDS[k][when])
		if at < 0.0:
			return k
	return "beetle"


## Tries to put one more in: `anywhere` when the place is only just being shown, else off the screen (one that flies may be
## bound for a flower in sight: it comes in from the edge).
func _one_more(anywhere: bool) -> void:
	if all.size() >= most():
		return
	var kind := _pick()
	if all.filter(func(n): return n.kind == kind).size() >= int(KINDS[kind]["most"]):
		return
	var spot := spots.find(kind, _view.grow(RING))
	if spot.is_empty():
		return
	var at: Vector2 = spot["at"]
	var lifted := at - Vector2(0, float(spot.get("lift", 0.0)))
	var t := spots.tile_of(at)
	if spots.barred(t) or spots.at_home(t) and not spot.get("goal", {}).has("light") or spots.by_something_to_use(at) or about(at, 40.0) > 0 and not spot.has("goal"):
		return
	var in_sight := _view.grow(30.0).has_point(lifted) or _view.grow(30.0).has_point(at)
	if spot.has("goal"):
		spot["there"] = anywhere or not in_sight
		if in_sight and not anywhere:
			spot["at"] = _edge_by(at)
	elif in_sight and not anywhere:
		return
	_put(kind, spot, anywhere)


## The place just off the screen that is nearest this one, a little to one side.
func _edge_by(at: Vector2) -> Vector2:
	var out := _view.grow(30.0)
	var ways := [Vector2(out.position.x, at.y), Vector2(out.end.x, at.y), Vector2(at.x, out.position.y), Vector2(at.x, out.end.y + 30.0)]
	ways.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at))
	return ways[0] + Vector2(0, _dice.randf_range(-60.0, 60.0)) if ways[0].y == at.y else ways[0] + Vector2(_dice.randf_range(-60.0, 60.0), 0)


func _put(kind: String, spot: Dictionary, anywhere: bool) -> void:
	if kind == "moth" and spot.get("on", "") == "wall":
		spot["goal"] = {}
		spot.erase("top")
	elif kind == "spider" and spot.has("top"):
		spot["on"] = "thread"
	var ones := [make(kind, spot)]
	# A few birds together; two or three woodlice.
	var more := {"bird": 3, "woodlouse": 2}
	if not more.has(kind) or spot["on"] != "ground":
		return
	var want := 1 + _dice.randi_range(1, more[kind])
	for k in 12:                             # (rock, a chest or the like may be in the way of some)
		if ones.size() >= want:
			break
		var at: Vector2 = spot["at"] + Vector2(_dice.randf_range(16.0, 34.0) * (1.0 if kind == "bird" else 0.7), 0).rotated(_dice.randf() * TAU) * Vector2(1.0, 0.7)
		if spots.open_way(at, spot["at"]) and not spots.by_something_to_use(at) and (anywhere or not _view.grow(16.0).has_point(at)):
			ones.append(make(kind, {"on": "ground", "at": at}))
	for n in ones:
		if kind == "bird":
			n.flock = ones


func make(kind: String, spot: Dictionary) -> Critter:
	var n: Critter = KINDS[kind]["is"].new()
	n.c = self
	n.kind = kind
	n.spot = spot
	n.dice.seed = _dice.randi()
	world.add_child(n)
	n.begin()
	n.take_light()
	all.append(n)
	return n


# --- The crows up on things ------------------------------------------------------------------------------------------

## For herd.gd's list, after the land's own crows: [{kind, at, flip, perch, stays}]. By the land alone, so it is the same on
## every machine and every time the world is opened.
static func perched(m: LandMap) -> Array:
	var out: Array = []
	for t in m.things:
		var piece := str(Painter.art.get(str(t.get("n", "")), {}).get("piece", ""))
		if not PERCHES.has(piece) or hash([m.seed_value, int(t["x"]), int(t["y"]), "crow"]) % PERCH_ONE_IN != 0:
			continue
		if Snow.depth(m, float(t["x"]) / 16.0, float(t["y"]) / 16.0) > 0.0:
			continue
		var p: Array = PERCHES[piece]
		var side := -1.0 if t.get("f", false) else 1.0
		var key := LandMap.thing_key(t)
		out.append({"kind": "crow", "at": Vector2(float(t["x"]) * 2.0 + side * p[0] * Art.NEW_PX, float(t["y"]) * 2.0 + 1.0), "flip": hash([key, "way"]) % 2 == 0,
				"perch": p[1] * Art.NEW_PX, "stays": func() -> bool: return not m.gone.has(key)})
	return out
