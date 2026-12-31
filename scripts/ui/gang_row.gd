extends RefCounted
## HOW THE TWO GOBLIN GANGS FEEL ABOUT YOU, on Pip's sheet (shop.gd) once they have split (highlands/goblin_split.gd). Darren,
## 31 December 2026: "Yes and pip tells you how each faction currently feels about you". For each its face, a word of Pip's, and
## six marks in its colour, filled as far as it likes you, two and two: a pair a mood. Nothing of it is on the screen elsewhere.

const Crafted := preload("res://scripts/ui/crafted.gd")
const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const W := 116.0                     # how wide one is, in dots ...
const PITCH := 33.0                  # ... and how far apart the two stand
const FACES := {"brute": "face_red", "shaman": "face_blue"}
const INKS := {"brute": Color("#a8483a"), "shaman": Color("#4f6f9e")}
const WORDS := {"hostile": "Wants your boots", "wary": "Not sure of you", "friendly": "On your side"}      # (Claude's)


## Draws both, the first at `at`.
static func draw(ci: CanvasItem, split, at: Vector2) -> void:
	for side in split.GANGS:
		_one(ci, split, side, at)
		at.y += PITCH


static func _one(ci: CanvasItem, split, side: String, at: Vector2) -> void:
	var its: Dictionary = Camp.things().get(FACES[side], {})
	if not its.is_empty():
		Camp.draw_thing(ci, its, 0, 0, at, 1.0)
	Crafted.ink(ci, at + Vector2(27, 0), WORDS[split.mood(side)], "small")
	for k in split.MOST:
		var r := Rect2(at + Vector2(27.0 + 10.0 * k + 4.0 * (k / 2), 12.0), Vector2(8, 8))
		ci.draw_rect(r, Crafted.INK2)
		ci.draw_rect(r.grow(-1.0), INKS[side] if k < int(split.feels[side]) else Color(Crafted.INK2, 0.0))
		if k >= int(split.feels[side]):
			ci.draw_rect(r.grow(-1.0), Color("#e6d6b4"))
