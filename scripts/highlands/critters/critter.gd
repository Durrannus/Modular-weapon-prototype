extends Node2D
## ONE LITTLE CRITTER (critters.gd says what they are and who lives where): its picture, the light it stands in, and
## where it is. How it lives is one script for each way of getting about: crawler.gd, flyer.gd, hopper.gd.
##
## `feet` is the place on the ground it belongs to and `lift` how far above that it is drawn: the height it flies at, or
## how far up a boulder or a rock face it has crawled. So a beetle on a boulder is drawn in front of whatever the boulder is
## in front of, and one that falls off only loses its lift.

const Art := preload("res://scripts/art.gd")
const PX := Art.NEW_PX               # one of its pixels is one of the player's
const SORT_BIAS := 14.0              # (land_view.gd: things sort a little above their feet)
const BOOK := "critters/critters.json"
const IN_SHADE := 0.8                # what is left of its colours on an upright face

static var _shadow: Texture2D

var c                                # critters.gd
var kind := ""
var spot := {}                       # where it was put (spots.gd)
var feet := Vector2.ZERO
var lift := 0.0
var sort := 0.0                      # drawn this much farther forward (above 0) or back than its feet say
var move := ""
var left := false
var down := false
var age := 0.0
var leaving := false                 # on its way off the screen; gone for good once it is out of sight
var done := false                    # gone (into the water)
var shade := 1.0
var flies := false                   # its shadow is on the ground below it
var dice := RandomNumberGenerator.new()
var _move_t := 0.0
var _check := 0.0
var _drawn := []


func begin() -> void:
	set_meta("land", "critter")          # (land_view.gd leaves its colours to `take_light`)
	feet = spot["at"]
	lift = float(spot.get("lift", 0.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	start()
	place()


## For each way of living.
func start() -> void:
	pass


func live(_delta: float) -> void:
	pass


## Something is after somebody close by, or the ground is wanted for something else: off with it. `from`: away from here.
func clear_off(_from: Vector2) -> void:
	leaving = true


func tick(delta: float) -> void:
	age += delta
	_move_t += delta
	live(delta)
	place()


func show_move(m: String) -> void:
	if m != move:
		move = m
		_move_t = 0.0


func frame() -> int:
	var b: Dictionary = c.book[kind][move]
	return int(_move_t * 1000.0 / float(b["ms"])) % int(b["frames"])


## Where it is drawn, on the game's own pixels.
func drawn_at() -> Vector2:
	return Vector2(feet.x, feet.y - lift).snapped(Vector2(PX, PX))


func place() -> void:
	position = Vector2(feet.x, feet.y - SORT_BIAS + sort)
	var now := [move, frame(), left, down, drawn_at(), extra_look()]
	if now != _drawn:
		_drawn = now
		queue_redraw()


## The light of the place it is in, as whatever stands there has it.
func take_light() -> void:
	var l: Color = c.land.light_at(light_from())
	self_modulate = Color(l.r * shade, l.g * shade, l.b * shade)


func light_from() -> Vector2:
	return feet


func is_time(every: float, delta: float) -> bool:
	_check -= delta
	if _check > 0.0:
		return false
	_check = every
	return true


## Anything beside its picture that changes how it looks (a thread's length, a ring on the water).
func extra_look():
	return 0


func draw_extra(_at: Vector2) -> void:
	pass


func _draw() -> void:
	if move == "":
		return
	var here := drawn_at() - position
	if flies and lift > 1.0:
		if _shadow == null:
			_shadow = Art.texture("critters/critter_shadow.png")
		var ground := feet.snapped(Vector2(PX, PX)) - position
		draw_texture_rect(_shadow, Rect2(ground - Vector2(2, 1) * PX, _shadow.get_size() * PX), false)
	draw_extra(here)
	var b: Dictionary = c.book[kind][move]
	var size := Vector2(float(b["w"]), float(b["h"]))
	var from := Rect2(Vector2(float(b["x"]) + float(b["step"]) * frame(), float(b["y"])), size)
	# (Turned over, the foot's own pixel stays on the spot.)
	draw_set_transform(here + Vector2(PX if left else 0.0, PX if down else 0.0), 0.0, Vector2(-PX if left else PX, -PX if down else PX))
	draw_texture_rect_region(c.sheet, Rect2(-Vector2(b["foot"][0], b["foot"][1]), size), from)
	draw_set_transform(Vector2.ZERO)
