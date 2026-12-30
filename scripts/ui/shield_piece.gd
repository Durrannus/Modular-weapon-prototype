extends RefCounted
## A SHIELD ON A HEALTH BAR (version 172). Darren, 29 December, of the Mender's Banked Warmth: "the shield over health when
## mender gives doest look like shield, it could be mistaken for missing hp". Until then it was the pale END of the health
## itself. Now it is a silver piece of its own PAST the end of the health, so that full health with a shield is longer than
## full, and a small shield with what it still holds stands beside the bar. The same on every bar a player has: the one
## player's, the two players' and a friend's online.
## The mark (art/hud/hud_shield.png) and the silver are the Overseer's stand-ins for proper art.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")

const LIGHT := Color("#f6f9fa")
const BODY := Color("#c6cfd5")
const SHADED := Color("#8c99a3")
const EDGE := Color8(55, 64, 74)
const MARK := Vector2(11, 12)
const LEAST := 4.0            # the smallest piece, with its edge


## The piece after a health that ends `end` dots along the bar `r`, for a shield of `share` of a whole bar's health.
static func rect(r: Rect2, end: float, share: float) -> Rect2:
	return Rect2(r.position + Vector2(end, 0.0), Vector2(maxf(roundf(r.size.x * share) + 1.0, LEAST), r.size.y)) if share > 0.0 else Rect2()


## Draws it. How far past the end of the bar it goes.
static func draw(ci: CanvasItem, r: Rect2, end: float, share: float, fade := 1.0) -> float:
	if share <= 0.0:
		return 0.0
	var p := rect(r, end, share)
	ci.draw_rect(p, Color(EDGE, fade))
	var q := p.grow(-1.0)
	ci.draw_rect(q, Color(BODY, fade))
	ci.draw_rect(Rect2(q.position, Vector2(q.size.x, 1.0)), Color(LIGHT, fade))
	if q.size.y >= 4.0:
		ci.draw_rect(Rect2(q.position.x, q.end.y - 1.0, q.size.x, 1.0), Color(SHADED, fade))
	return maxf(p.end.x - r.end.x, 0.0)


## The shield and how much it still holds, its top left corner at `at`. How wide it is.
static func mark(ci: CanvasItem, at: Vector2, holds: float, fade := 1.0, font := "text") -> float:
	if holds <= 0.0:
		return 0.0
	var tex := Art.texture("hud/hud_shield.png")
	if tex != null:
		ci.draw_texture(tex, at, Color(1, 1, 1, fade))
	return MARK.x + 2.0 + Plain.text(ci, at + Vector2(MARK.x + 2.0, 0.0 if font == "text" else 1.0), "%d" % ceili(holds), font, Color(LIGHT, fade))
