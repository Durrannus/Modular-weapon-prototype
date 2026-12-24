extends "res://scripts/highlands/place.gd"
## THE MOOR'S LITTLE WATERFALLS AND STREAMS (the Game Bible, Highlands doc, Water: "little waterfalls and streams across
## the moor (not by the forge), where early players fill bottles before they build a well", 15 December). Water comes over
## the edge of a rock face, into a pool, and runs a few tiles down the moor to where it soaks away.
##
## Where they lie is sites_plan.gd's (and the world's save's). They are pictures on the ground: the land's tiles stay
## what they were, so you wade through one and older worlds have them too. `nearer` is what brews.gd asks to fill a
## bottle. EVERY PICTURE HERE IS A STAND-IN (art/streams/, tools/new_art/make_streams.py).

const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")

const Sounds := preload("res://scripts/sounds.gd")

const FALL_HEARD := 12.0 * TILE      # how far off a fall is heard, and the stream it runs away in
const BURN_HEARD := 8.0 * TILE
const SEEN := 900.0                  # one farther from everybody than this stands still

class Stream:
	var tile := Vector2i.ZERO
	var shape := 0
	var flip := false
	var foot := Vector2.ZERO         # the foot of the rock, in the middle of the fall (world units)
	var water: Array = []            # the middles of the tiles its water lies on (world units)
	var fall: Piece
	var shine: Piece
	var frame := 0
	var glint := 0

var plan := {}
var streams: Array = []
var _t := 0.0


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if (plan.get("streams", []) as Array).is_empty():
		return
	_load("streams")
	for p in plan["streams"]:
		var s := Stream.new()
		s.tile = p["tile"]
		s.shape = p["shape"]
		s.flip = p["flip"]
		s.foot = Vector2(float(s.tile.x) + 0.5, float(s.tile.y)) * TILE
		for t in book["tiles"][str(s.shape)]:
			s.water.append(s.foot + Vector2(-t[0] if s.flip else t[0], float(t[1]) + 0.5) * TILE)
		_lay(s.foot, func(c: Piece) -> void: _frame(c, s, "burn_%d" % s.shape, 0))
		s.shine = _lay(s.foot, func(c: Piece) -> void: _frame(c, s, "shine_%d" % s.shape, s.glint))
		s.fall = _lay(s.foot, func(c: Piece) -> void: _frame(c, s, "fall", s.frame))
		streams.append(s)


## Frame `k` of a piece, turned over about the fall where the stream is mirrored.
func _frame(c: Piece, s: Stream, name: String, k: int) -> void:
	var e: Dictionary = book["pieces"][name]
	var b: Array = e["box"]
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if s.flip else 1.0, 1.0))
	c.draw_texture_rect_region(sheet, Rect2(-Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0] + b[2] * k, b[1], b[2], b[3]))


func tick(delta: float) -> void:
	_t += delta
	for s: Stream in streams:
		if _nearest(s.foot) > SEEN:
			continue
		Sounds.hum(game, "waterfall_loop", Sounds.nearness(s.foot, FALL_HEARD))
		for at: Vector2 in s.water:
			Sounds.hum(game, "stream_loop", Sounds.nearness(at, BURN_HEARD))
		var f := int(_t * 1000.0 / float(book["fall_ms"])) % int(book["pieces"]["fall"]["frames"])
		var g := int(_t * 1000.0 / float(book["ms"])) % int(book["pieces"]["shine_0"]["frames"])
		if f != s.frame:
			s.frame = f
			s.fall.queue_redraw()
		if g != s.glint:
			s.glint = g
			s.shine.queue_redraw()


## The nearer of `best` and a stream's water within `reach` of `from` (brews.gd: where a bottle is filled).
func nearer(from: Vector2, best: Vector2, reach: float) -> Vector2:
	for s: Stream in streams:
		if s.foot.distance_to(from) > 300.0:
			continue
		for at: Vector2 in s.water:
			if from.distance_to(at) < minf(reach, from.distance_to(best)):
				best = at
	return best


## Is this tile a stream's own ground? (Nothing is built there: build.gd.)
func holds(t: Vector2i) -> bool:
	return streams.any(func(s): return SitesPlan.covered(s.tile, s.shape, s.flip).has(t) or (absi(t.x - s.tile.x) <= 1 and t.y < s.tile.y and t.y >= s.tile.y - 2))
