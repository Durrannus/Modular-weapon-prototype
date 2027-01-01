extends RefCounted
## THE PAINTED COW AND CROW (version 180; Darren, 1 January: "Yep"): which of their painted moves shows, and how it is
## drawn. One of these goes with each animal (herd.gd) and each crow at a fresh kill (scenes/kill.gd). Only the look:
## what sees, hears, runs and flies is theirs, and so are the steps of a calm cow's and crow's life (the old kit's,
## with the old kit's times). Those steps are shorter than some of the painted moves (a tail's step is 0.3 s, its
## swish 0.6), so a step STARTS a move and the move plays to its end whatever the step after it says.
##
## The pictures are the art thread's (art/animals/herd_new.png and .json: each kind's frame, feet, shadow and strips,
## facing right). Without them, or with ON false, `of` gives {} and the old kit's pictures are drawn as before.

const Art := preload("res://scripts/art.gd")

const SHEET := "animals/herd_new.png"
const BOOK := "animals/herd_new.json"
const GRAZING := ["graze", "chew"]    # a cow's steps and moves with its head down
const AFTER := {"graze": "chew"}      # what follows a move that is played once, where it isn't standing
const FLAT := 0.34                    # a shadow's height to its width
const SHADE := Color(0.05, 0.06, 0.09, 0.30)

static var ON := true                 # false: the old kit's pictures (for the checks; not in the lab)

var book: Dictionary                  # its kind's
var strip := "idle"
var t := 0.0                          # seconds into it


## What the book says of `kind`: {} where it is to be drawn from the old pictures.
static func of(kind: String) -> Dictionary:
	if not ON or Art.texture(SHEET) == null:
		return {}
	return (Art.json(BOOK).get("kinds", {}) as Dictionary).get(kind, {})


func _init(kind: String) -> void:
	book = of(kind)


func there() -> bool:
	return not book.is_empty()


## Plays `name` from its start; one that is playing already goes on.
func play(name: String) -> void:
	if strip != name:
		strip = name
		t = 0.0


## The next step of its calm life: which move it starts, if any.
func begin(step: String) -> void:
	if step in GRAZING:
		if not strip in GRAZING:
			play("graze")                 # (its head goes down once, then it chews until the grazing is over)
	elif strip in GRAZING:
		play("rise")
	elif step in ["tail", "hop"]:
		play(step)
	elif step in ["fly_up", "fly_down"]:
		play("fly")


func tick(delta: float, calm: bool) -> void:
	t += delta
	if not there():
		return
	var s: Dictionary = book["strips"][strip]
	var ends: bool = s["once"] or calm and strip == "fly"      # (standing, it beats its wings once)
	if ends and t >= long(strip):
		t -= long(strip)
		strip = "peck" if strip == "hop" else AFTER.get(strip, "idle")


## Seconds the move `name` takes, once through.
func long(name: String) -> float:
	var s: Dictionary = book["strips"][name]
	return float(s["frames"]) / float(s["fps"])


func frame() -> int:
	return frame_at(book, strip, t) if there() else 0


static func frame_at(of_kind: Dictionary, name: String, seconds: float) -> int:
	var s: Dictionary = of_kind["strips"][name]
	var n := int(s["frames"])
	var f := maxi(int(seconds * float(s["fps"])), 0)
	return mini(f, n - 1) if s["once"] else f % n


## Draws frame `f` of the move `name` on `ci`, standing (or `lift` above) the point `at`, with its shadow on the ground
## there: `small` is what is left of that shadow, 0 for none.
static func draw(ci: CanvasItem, of_kind: Dictionary, name: String, f: int, at: Vector2, left: bool, lift := 0.0, small := 1.0, tint := Color.WHITE) -> void:
	var u := float(of_kind["px"])
	var way := -1.0 if left else 1.0
	if small > 0.0:
		var sh: Array = of_kind["shadow"]
		ci.draw_set_transform(at + Vector2(float(sh[0]) * u * way, -2.0), 0.0, Vector2(1.0, FLAT) * small)
		ci.draw_circle(Vector2.ZERO, float(sh[1]) * u, Color(SHADE, SHADE.a * tint.a))
	var b: Array = of_kind["strips"][name]["box"]
	var size := Vector2(of_kind["frame"][0], of_kind["frame"][1])
	var foot := Vector2(of_kind["feet"][0], of_kind["feet"][1])
	ci.draw_set_transform(at - Vector2(0.0, roundf(lift)), 0.0, Vector2(u * way, u))
	ci.draw_texture_rect_region(Art.texture(SHEET), Rect2(-foot, size), Rect2(Vector2(b[0] + f * size.x, b[1]), size), tint)
	ci.draw_set_transform(Vector2.ZERO)
