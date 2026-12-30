extends RefCounted
## A TORCH OR LANTERN HELD OUT TO A KEG'S FUSE (Darren, 30 December 2026: "to light them you use a torch or lantern"): the
## art thread's sheets (art/body/tools/<body>_torch_light.png and _lantern_light.png, copied as they are: 4 frames by 3
## rows, drawn as the tools' moves are, player.gd `tool_look`). Stand-in art.
##
## A press by a keg takes you the step or so to where the flame meets its fuse (`STANDS`), before it, behind it or at either
## side, whichever is nearest and open. The fuse catches on the second frame (`start` says how long that is). Lit is lit:
## a dodge or a blow ends the move, not the fuse. quarry.gd holds one of these for each player and asks it once a tick, after
## the tools.
##
## Claude's choices: the step, the places, and that walking on once it has caught cuts the rest short.

const Art := preload("res://scripts/art.gd")
const MS := [90, 90, 300, 120]
const TOUCH := 0.09                  # seconds into the frames: the flame is at the fuse
const CELL := Vector2(128, 122)
const FEET := Vector2(64, 103)
const PACE := 260.0                  # the step to the keg (world units a second), ...
const STEP := 0.24                   # ... and the longest it takes
const LOST := 90.0                   # further off than this (carried away, sent elsewhere) there is no step
## Your feet from the keg's, in the pictures' pixels, for each way you may face.
const STANDS := {
	"torch": {Vector2.DOWN: Vector2(0, -20), Vector2.RIGHT: Vector2(-29, 1), Vector2.LEFT: Vector2(45, 1), Vector2.UP: Vector2(-6, 14)},
	"lantern": {Vector2.DOWN: Vector2(9, -24), Vector2.RIGHT: Vector2(-24, 1), Vector2.LEFT: Vector2(30, 1), Vector2.UP: Vector2(4, 14)},
}

var t := -1.0                        # seconds into it (-1: not lighting anything)
var step := 0.0                      # of which this long is the step to the keg
var to := Vector2.ZERO               # where the player goes (world units, `global_position`)
var dir := Vector2.DOWN
var what := "torch"


static func sheet(p, thing: String) -> Texture2D:
	return p.dressed("body/tools/%s_%s_light.png" % [str(p.character), thing])


## Player p lights a keg whose foot is at `foot` (world units) with this thing of the bar's; `bias` is how far a player's
## feet are under their place, `open` says whether a spot of the world can be stood on. Seconds until the fuse catches.
func start(p, foot: Vector2, thing: String, bias: float, open: Callable) -> float:
	what = "lantern" if thing.contains("lantern") else "torch"
	if sheet(p, what) == null:
		return 0.0
	var best := INF
	to = p.global_position
	dir = (foot - p.global_position - Vector2(0, bias)).normalized()
	for way: Vector2 in STANDS[what]:
		var feet: Vector2 = foot + STANDS[what][way] * Art.NEW_PX
		var d: float = feet.distance_to(p.global_position + Vector2(0, bias))
		if d < best and open.call(feet):
			best = d
			dir = way
			to = feet - Vector2(0, bias)
	step = clampf(best / PACE, 0.0, STEP) if best < LOST else 0.0
	t = 0.0
	return step + TOUCH


## Once a tick.
func tick(p, delta: float) -> void:
	if t < 0.0:
		return
	var left := step - t
	t += delta
	if t >= step + 0.6 or p.is_down or p.frozen or p.dodge_timer > 0.0 or p.current_step >= 0 or (t > step + TOUCH + 0.15 and p.input.move.length() > 0.3) \
			or p.global_position.distance_to(to) > LOST:
		t = -1.0
		p.tool_dir = Vector2.ZERO
		p.tool_move = 1.0      # (`tool_look` stays what tools.gd has just said, so what is in the hand never blinks out)
		return
	if left > 0.0:
		p.move_and_collide((to - p.global_position) * minf(delta / left, 1.0))
	p.tool_dir = dir
	p.tool_move = 0.0
	p.tool_look = {"tex": sheet(p, what), "col": frame(t - step), "rest": false, "cell": CELL, "feet": FEET,
		"fire": Art.texture("body/tools/%s_%s_light_fire.png" % [str(p.character), what])}      # (the flame alone, at full brightness: build_lights.gd `fire`)


static func frame(at: float) -> int:
	for k in MS.size():
		at -= float(MS[k]) / 1000.0
		if at < 0.0:
			return k
	return MS.size() - 1
