extends "res://scripts/foes/goblin.gd"
## The goblin who has stolen a sack (scenes/thief.gd): he never fights. He sees you, and runs for his camp by the way
## round the rocks, a little slower than you walk; a blow makes him stumble. Down, he drops what he carries.

static var RUN := 122.0              # (you walk at 143)

const Fill := "fill/fill.json"

var timid := true                   # he is never "after you": his group does not hold a door or a waystone shut (pack.gd)
var goal := Vector2.INF              # where he runs to
var sheet: Texture2D
var box: Array = []
var foot: Array = []


func _setup() -> void:
	super._setup()
	sheet = Art.texture("fill/fill.png")
	box = Art.json(Fill)["pieces"]["sack"]["box"]
	foot = Art.json(Fill)["pieces"]["sack"]["foot"]


## Till he sees somebody he stands and gets his breath back, with his eyes open: no sitting down, no going about.
func _doings() -> Dictionary:
	return {}


func _fight(delta: float) -> Vector2:
	if goal == Vector2.INF:
		return Vector2.ZERO
	mode = "advance"
	var v := _go(goal, RUN, delta)
	if v.length() > 0.01:
		facing = v.normalized()
	return v


## The sack slung over his shoulder: seen past his head as he comes at you, on his back as he goes.
func _draw() -> void:
	var front := facing.y > 0.5 and absf(facing.x) < 0.7
	if front and not dead:
		_draw_sack(front)
	super._draw()
	if not front and not dead:
		_draw_sack(front)


func _draw_sack(front: bool) -> void:
	var bob := roundf(sin(anim_time * 12.0)) if velocity.length() > 15.0 else 0.0
	var side := -9.0 * signf(facing.x) if absf(facing.x) > 0.35 else (-9.0 if front else 0.0)
	var from := Vector2(side - float(foot[0]), (-25.0 if front else -17.0) - float(foot[1]) + bob) * Art.NEW_PX
	draw_texture_rect_region(sheet, Rect2(_feet() + from, Vector2(box[2], box[3]) * Art.NEW_PX), Rect2(box[0], box[1], box[2], box[3]))
