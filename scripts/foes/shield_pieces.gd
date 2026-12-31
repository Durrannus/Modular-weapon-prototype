extends Node2D
## A broken shield's pieces (version 141; Darren, 22 December 2026: "yeah go for it"): thrown from a Scrap Brute as his
## shield breaks, they tumble, land and lie on the ground a while, then fade. The art thread's approved strips
## (`art/foes/new/brute_shards*.png`, the book's "pieces": 13 frames of 50 ms, the brute's feet at (66, 82) of a
## 132 x 112 cell, one picture pixel to a window pixel like him; tools/new_art/cut_brute_broken.py).
##
## A thing of its own in the world: it does not follow him, and if he dies the pieces carry on.
##   while they fly   sorted with him: just over him seen side on or from the front, just BEHIND him when he faces
##                    away (the facing-away rule: the body is in front). The world sorts by how far down the screen a
##                    thing stands, so the node stands a hair below or above him and draws where his feet were.
##   at rest          the last frame lies on the ground under every actor (`LYING_Z`: over the land and the Scrapyard's
##                    floor, under the danger marks painted on the floor, which must always be read), for `lie`
##                    seconds, then fades over `fade` (5 s and 1 s: Claude's choice).
## The land's light dims it like anything else that stands in the world (land_view.gd `_light` sets `self_modulate`);
## the fade is `modulate`'s.

const Art := preload("res://scripts/art.gd")

const BOOK := "foes/enemies.json"
const LYING_Z := -8
const APART := 0.5             # how far below (over him) or above (behind him) it stands for the world's sorting

var texture: Texture2D
var frames := 13
var fps := 20.0
var ms: Array = []
var origin := Vector2(66, 82)
var flip := false
var px := 0.8                  # world units to one pixel of the picture
var wait := 0.07               # the first crack shows this long before the pieces fly
var lie := 5.0
var fade := 1.0
var behind := false
var who: Node2D = null         # the brute, while he is there
var at := Vector2.ZERO         # where his feet were (the world)
var t := 0.0
var lying := false


## The pieces of the brute whose shield just broke, seen as he is seen (`view`: "", "_front" or "_back"; `mirrored`:
## the side view facing left), or null where the book has none. Added to the world beside him.
static func throw(brute: Node2D, feet: Vector2, view: String, mirrored: bool, pixel: float, cloth := "") -> Node2D:
	var all: Dictionary = Art.json(BOOK).get("pieces", {})
	var strip: Dictionary = all.get("brute_%s_shards%s" % [cloth, view], all.get("brute_shards" + view, {}))      # (its gang's colour is on the wood)
	var tex: Texture2D = Art.texture(str(strip.get("file", ""))) if strip.has("file") else null
	if tex == null or brute == null or brute.get_parent() == null:
		return null
	var n: Node2D = load("res://scripts/foes/shield_pieces.gd").new()
	n.texture = tex
	n.frames = int(strip.get("frames", 13))
	n.fps = float(strip.get("fps", 20))
	n.ms = strip.get("ms", [])
	var o: Array = strip.get("origin_feet", [66, 82])
	n.origin = Vector2(float(o[0]), float(o[1]))
	n.flip = mirrored and view == ""
	n.px = pixel
	n.behind = str(strip.get("layer", "over")) == "behind"
	n.lie = float(strip.get("lie", 5.0))
	n.fade = float(strip.get("fade", 1.0))
	n.who = brute
	n.at = feet
	brute.get_parent().add_child(n)
	n._stand()
	return n


func _ready() -> void:
	# (It places itself every frame while it flies, so it skips the smoothing between physics ticks.)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = wait <= 0.0


## How long the pieces take to land.
func flight() -> float:
	if ms.size() == frames:
		var total := 0.0
		for m in ms:
			total += float(m)
		return total / 1000.0
	return float(frames) / maxf(fps, 0.01)


## The frame showing now.
func frame() -> int:
	if lying:
		return frames - 1
	if ms.size() == frames:
		return Art.frame_at(ms, t)
	return mini(int(t * fps), frames - 1)


## Where it stands for the world's sorting: by him while it flies, where his feet were once it lies.
func _stand() -> void:
	if lying:
		global_position = at
		return
	var line := at.y
	if who != null and is_instance_valid(who):
		line = who.global_position.y
	global_position = Vector2(at.x, line + (-APART if behind else APART))


func _process(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		visible = wait <= 0.0
		_stand()
		return
	t += delta
	if not lying and t >= flight():
		lying = true
		z_index = LYING_Z
		who = null
	if lying:
		var over := t - flight() - lie
		if over >= fade:
			queue_free()
			return
		modulate.a = 1.0 - clampf(over / maxf(fade, 0.01), 0.0, 1.0)
	_stand()
	queue_redraw()


func _draw() -> void:
	if texture == null:
		return
	Art.draw_strip(self, texture, frames, frame(), at - global_position, origin, flip, Color.WHITE, px)
