extends Node
## A thing just put down settles where it stands (Darren, 22 December 2026: "need a placing animation for putting things
## down"): it drops the last few pixels, gives a little as it lands, and puffs dust at its foot; the thud comes as it
## lands. While the player still bends to set it down (put_move.gd) it is not seen: `wait` is how long that is.
##
## Only the picture moves, and only by its offset and scale: what stops you, what the enemies walk round and what is
## drawn in front are there at once. It is a child of the sprite, so a piece taken down (or drawn again) in mid-drop
## takes it along. The numbers are Claude's (lab: Highlands base).

const Sounds := preload("res://scripts/sounds.gd")

static var DROP := 9.0             # how far it drops (world units; 0: nothing settles)
static var FALL := 0.11            # seconds it takes to land
static var GIVE := 0.1             # how much shorter and wider it is as it lands
static var EASE := 0.16            # and how long it takes to stand up straight again

const PUFF := 0.85                 # its dust: a little of it, the colour of the ground
const EARTH := Color(0.80, 0.70, 0.54, 0.8)

var s: Node2D                      # a Sprite2D, or one of base building's walls (anything with a `lift`)
var off := Vector2.ZERO
var size := Vector2.ONE
var clear := 1.0                   # how clear its picture is once it is seen
var from := 0.0                    # the drop (world units)
var t := 0.0
var dust: Array = []               # where it puffs as it lands (world)
var tools
var sound := ""
var side := 0.0                    # it comes from this much to the side: out of the hands of whoever set it down
var seen := Callable()             # called once it is seen (whoever draws its shadow draws it from then on)
var landed := false


## `pic`: its picture, standing where it will stand. `puffs`: where the dust comes up. `noise`: the sound it lands with
## ("": none). `share`: how much of the drop. `wait`: seconds before it is seen and drops. `side_`: how far to the side it
## starts (world units). `seen_`: called when a thing that waited is seen.
static func down(pic: Node2D, puffs: Array, tools_, noise := "thud", share := 1.0, wait := 0.0, side_ := 0.0, seen_ := Callable()) -> void:
	if pic == null or not is_instance_valid(pic) or not pic.is_inside_tree():
		return
	if float(DROP) <= 0.0:
		if noise != "":
			_thump(pic, noise)
		return
	var n = load("res://scripts/highlands/settle.gd").new()
	n.s = pic
	n.off = pic.offset if pic is Sprite2D else Vector2.ZERO
	n.size = pic.scale
	n.clear = pic.self_modulate.a
	n.from = float(DROP) * share
	n.t = -wait
	n.dust = puffs
	n.tools = tools_
	n.sound = noise
	n.side = side_
	n.seen = seen_ if wait > 0.0 else Callable()
	pic.add_child(n)
	n._look()


## How it lands: "thud" or "click", and "/stone" after it for what is made of stone.
static func _thump(from: Node, noise: String) -> void:
	Sounds.play(from, "build_stone" if noise.ends_with("/stone") else "build_wood", noise.get_slice("/", 0), -9.0, 1.1)


## Only the dust and the sound (a floor, raw stone put down as rock: part of the land's own picture).
static func puff(tools_, at: Vector2, noise: String) -> void:
	if tools_ == null:
		return
	_thump(tools_, noise)
	if float(DROP) > 0.0:
		tools_._dust(at, PUFF, EARTH)


func _process(delta: float) -> void:
	t += delta
	if t >= float(FALL) and not landed:
		landed = true
		if sound != "":
			_thump(s, sound)
		if tools != null:
			for at in dust:
				tools._dust(at, PUFF, EARTH)
	_look()
	if t >= 0.0 and seen.is_valid():
		seen.call()
		seen = Callable()
	if t >= float(FALL) + float(EASE):
		set_process(false)
		queue_free()


func _look() -> void:
	s.self_modulate.a = clear if t >= 0.0 else 0.0
	var high := 0.0
	var give := 0.0
	var over := 0.0
	if t < float(FALL):
		var k := clampf(t / maxf(float(FALL), 0.01), 0.0, 1.0)
		high = from * (1.0 - k * k)
		over = side * (1.0 - k)
	else:
		give = float(GIVE) * (1.0 - clampf((t - float(FALL)) / maxf(float(EASE), 0.01), 0.0, 1.0))
	if s is Sprite2D:
		(s as Sprite2D).offset = off + Vector2(roundf(over / maxf(size.x, 0.01)), -roundf(high / maxf(size.y, 0.01)))
	else:
		s.lift = high
		s.queue_redraw()
	s.scale = size * Vector2(1.0 + give * 0.6, 1.0 - give)
