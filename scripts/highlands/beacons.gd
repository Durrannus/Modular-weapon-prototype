extends "res://scripts/highlands/place.gd"
## THE KEEPERS' BEACONS (beacons_plan.gd says where; the Game Bible, Highlands doc, "Filling the empty stretches"; Darren's
## pick of 29 December 2026). A drum of the keepers' stone with an iron basket on it, full of old ash. Feed it WOOD and
## it burns for good: it shows the land REVEALS tiles round it on the map, it is a light in the night whose glow fades softly, the
## night's attacks look for nobody within SAFE tiles of it, and whoever is playing gets a little Memory the first time.
##
## The world's save keeps where they stand and which are lit ("beacons"). Every number and word is Claude's, but for how
## much of the map one shows, which is the Overseer's (so the map stays blank until it is walked).
##
## EVERY PICTURE HERE IS A STAND-IN (art/fill/, tools/new_art/make_fill.py).

const LandLight := preload("res://scripts/highlands/land_light.gd")
const BeaconsPlan := preload("res://scripts/highlands/beacons_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")

static var WOOD := 10                # what one burns
static var REVEALS := 25.0           # tiles round it that the map shows
static var SAFE := 12.0              # tiles round it where the night's attacks look for nobody
static var MEMORY := 25              # for each player there, once

const REACH := 54.0
const LIGHT := 118.0                 # map pixels its fire lights at night (as the Roost's)
const SEEN := 900.0
const TOP := 78.0                    # its basket's rim over its foot, in the picture's pixels

const SAYS := {
	"lit": "The beacon burns. It shows you the land round it.",
}


class Spot:
	var tile := Vector2i.ZERO
	var foot := Vector2.ZERO
	var lit := false
	var node: Piece
	var fire: Piece
	var catching := 0.0              # seconds since it was lit


var land
var spots: Array = []
var clock := 0.0


func setup(plan_: Array) -> void:
	if plan_.is_empty():
		return
	_load("fill")
	for b in plan_:
		var s := Spot.new()
		s.tile = b["tile"]
		s.lit = b["lit"]
		s.catching = 9.0
		s.foot = (Vector2(s.tile) + Vector2(0.5, 0.7)) * TILE
		s.node = _stand(s.foot, func(n: Piece) -> void:
			_oval(n, Vector2(2, SORT_BIAS - 3.0), Vector2(25, 8))
			_put(n, "beacon_lit" if s.lit else "beacon", Vector2(0, SORT_BIAS)))
		_grow_in(s.node, "beacon", s.foot)
		s.fire = _stand(s.foot + Vector2(0, 0.1), func(n: Piece) -> void: _draw_fire(n, s), true)
		s.fire.visible = s.lit
		_solid(s.foot + Vector2(-21, -16), Vector2(42, 16))
		_block(s.tile)
		spots.append(s)
		var it := _use(s.foot + Vector2(0, 6), REACH, 86.0, "Feed the beacon (%d wood)" % WOOD, func(_i): return not s.lit, func(i): feed(i, s))
		it["words"] = func(i): return "Feed the beacon (%d wood)" % WOOD if _wood(i) >= WOOD else "Needs %d wood" % WOOD
	_lights()


func _wood(i: int) -> int:
	return game.tools.bag_of(i).count("wood") if game.tools != null else 0


## Player i feeds it: ten wood in one go, and it burns for good.
func feed(i: int, s: Spot) -> bool:
	if s.lit or _wood(i) < WOOD:
		Sfx.play(game, "click", -10.0, 0.7)
		return false
	game.tools.bag_of(i).take("wood", WOOD)
	s.lit = true
	s.catching = 0.0
	s.fire.visible = true
	s.node.queue_redraw()
	if game.charts != null:
		game.charts.clear_round(s.foot, REVEALS)
	for k in players.size():
		game.loot.give(k, "memory", MEMORY, s.foot + Vector2(0, -40), 0.4)
	_tell(SAYS["lit"])
	Sfx.play(game, "forged", -10.0, 0.8)
	_lights()
	_save()
	return true


## Is a place in the world by a burning beacon (night.gd)?
func guards(at: Vector2) -> bool:
	return spots.any(func(s): return s.lit and s.foot.distance_to(at) <= SAFE * TILE)


func tick(delta: float) -> void:
	clock += delta
	for s: Spot in spots:
		if not s.lit or _nearest(s.foot) > SEEN:
			continue
		s.catching += delta
		s.fire.queue_redraw()


## The approved camp fire's flames in the basket, and their light on the air round them: it breathes, and has no edge.
func _draw_fire(n: Piece, s: Spot) -> void:
	var up := clampf(s.catching / 0.8, 0.0, 1.0)
	var at := Vector2(0, SORT_BIAS - 0.1 - 72.0 * PX)
	var beat := 0.82 + 0.10 * sin(clock * 5.3 + s.foot.x) + 0.08 * sin(clock * 9.1)
	_put(n, "fire_halo", at + Vector2(0, -8.0 * PX), Color(1, 1, 1, up * beat * (0.55 + 0.45 * LandLight.night)))
	_put(n, "flame_%d" % posmod(int(clock * 8.0 + s.foot.x), 8), at + Vector2(0, 8.0 * PX), Color(1, 1, 1, up))


func _lights() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("beacon"))
	for k in spots.size():
		if spots[k].lit:
			LandLight.extra.append({"x": spots[k].foot.x / 2.0, "y": spots[k].foot.y / 2.0, "r": LIGHT, "strength": 0.95, "fire": true, "night": true, "beacon": k})
	if land != null and is_instance_valid(land) and land.has_method("lights_changed"):
		land.lights_changed()


func _exit_tree() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("beacon"))


## Is this ground a beacon's (build.gd: nothing is built on it)?
func holds(t: Vector2i) -> bool:
	return spots.any(func(s): return absi(t.x - s.tile.x) <= 1 and t.y - s.tile.y in [-1, 0, 1])


func world_data() -> Dictionary:
	return {"beacons": BeaconsPlan.data(spots.map(func(s): return {"tile": s.tile, "lit": s.lit}))}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return spots.map(func(s): return s.lit)
