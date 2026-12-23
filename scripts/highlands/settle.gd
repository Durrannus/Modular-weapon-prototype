extends Node
## A thing just put down settles where it stands (Darren, 22 December 2026: "need a placing animation for putting things
## down"): it drops the last few pixels, gives a little as it lands, and puffs dust at its foot; the thud comes as it
## lands. The player's own move (the bend and set down) is the art thread's and waits for Darren's yes: when it comes,
## whoever plays it passes how long it takes until the hands let go as `wait`.
##
## Only the picture moves, and only by its offset and scale: what stops you, what the enemies walk round and what is
## drawn in front are there at once. It is a child of the sprite, so a piece taken down (or drawn again) in mid-drop
## takes it along. The numbers are Claude's (lab: Highlands base).

const Sfx := preload("res://scripts/sfx.gd")

static var DROP := 9.0             # how far it drops (world units; 0: nothing settles)
static var FALL := 0.11            # seconds it takes to land
static var GIVE := 0.1             # how much shorter and wider it is as it lands
static var EASE := 0.16            # and how long it takes to stand up straight again

var s: Node2D                      # a Sprite2D, or one of base building's walls (anything with a `lift`)
var off := Vector2.ZERO
var size := Vector2.ONE
var from := 0.0                    # the drop (world units)
var t := 0.0
var dust: Array = []               # where it puffs as it lands (world)
var tools
var sound := ""
var landed := false


## `pic`: its picture, standing where it will stand. `puffs`: where the dust comes up. `noise`: the sound it lands with
## ("": none). `share`: how much of the drop. `wait`: seconds before it lets go.
static func down(pic: Node2D, puffs: Array, tools_, noise := "thud", share := 1.0, wait := 0.0) -> void:
	if pic == null or not is_instance_valid(pic) or not pic.is_inside_tree():
		return
	if float(DROP) <= 0.0:
		if noise != "":
			Sfx.play(pic, noise, -9.0, 1.1)
		return
	var n = load("res://scripts/highlands/settle.gd").new()
	n.s = pic
	n.off = pic.offset if pic is Sprite2D else Vector2.ZERO
	n.size = pic.scale
	n.from = float(DROP) * share
	n.t = -wait
	n.dust = puffs
	n.tools = tools_
	n.sound = noise
	pic.add_child(n)
	n._look()


## Only the dust and the sound (a floor, a covering: part of the land's own picture).
static func puff(tools_, at: Vector2, noise: String) -> void:
	if tools_ == null:
		return
	Sfx.play(tools_, noise, -9.0, 1.1)
	if float(DROP) > 0.0:
		tools_._dust(at)


func _process(delta: float) -> void:
	t += delta
	if t >= float(FALL) and not landed:
		landed = true
		if sound != "":
			Sfx.play(s, sound, -9.0, 1.1)
		if tools != null:
			for at in dust:
				tools._dust(at)
	_look()
	if t >= float(FALL) + float(EASE):
		set_process(false)
		queue_free()


func _look() -> void:
	var high := 0.0
	var give := 0.0
	if t < float(FALL):
		var k := clampf(t / maxf(float(FALL), 0.01), 0.0, 1.0)
		high = from * (1.0 - k * k)
	else:
		give = float(GIVE) * (1.0 - clampf((t - float(FALL)) / maxf(float(EASE), 0.01), 0.0, 1.0))
	if s is Sprite2D:
		(s as Sprite2D).offset = off - Vector2(0, roundf(high / maxf(size.y, 0.01)))
	else:
		s.lift = high
		s.queue_redraw()
	s.scale = size * Vector2(1.0 + give * 0.6, 1.0 - give)
