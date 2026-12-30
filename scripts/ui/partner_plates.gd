extends RefCounted
## THE OTHERS IN THE SQUAD, ON YOUR SCREEN (online, 23 December 2026). Online each player has a screen of their own in the
## look for one player, so the others are only named there: a small plate for each under your own health, with their
## name, a thin health bar and, once they are off your screen, an arrow the way they are and how many tiles off.
## The Overseer's brief: "the friend's screen is the one-player HUD with a small plate for the partner"; what is on the
## plate is Claude's choice.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const ShieldPiece := preload("res://scripts/ui/shield_piece.gd")

const TILE := 32.0            # world units
const HIGH := 21.0            # one plate and the room under it
const BAR := 60.0
const SAME := "Your friend"     # what somebody is called who has the very name you have
const LOW := 0.3              # under this share of health the bar is the ember red


## Draws a plate for every player but `me`, the first with its top left corner at `at`. `view`: the part of the world on
## the screen. Returns where the last one ends.
static func draw(ci: CanvasItem, players: Array, me: int, at: Vector2, view: Rect2, fade: float) -> float:
	var y := at.y
	for i in players.size():
		var p = players[i]
		if i == me or not is_instance_valid(p):
			continue
		var col: Color = Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()]
		var name := name_of(p, i)
		if me >= 0 and me < players.size() and is_instance_valid(players[me]) and name == name_of(players[me], me):
			name = SAME          # (two who never named their character are both "Character 1")
		var wide := Plain.width(name, "small")
		Plain.shade(ci, Rect2(at.x - 3.0, y - 1.0, maxf(BAR, wide + 9.0) + 8.0, HIGH - 3.0), 0.34 * fade, 6)
		Plain.diamond(ci, Vector2(at.x + 3.0, y + 5.0), 3.0, Color(col, fade))
		var x := at.x + 9.0
		x += Plain.text(ci, Vector2(x, y), name, "small", Color(Plain.CREAM, fade))
		var track := Rect2(at.x, y + 12.0, BAR, 4.0)
		var frac := clampf(float(p.hp) / maxf(float(p.max_hp), 1.0), 0.0, 1.0)
		Plain.box(ci, track, 4, Color(0, 0, 0, 0.55 * fade))
		if p.is_down:
			Plain.text(ci, Vector2(track.end.x + 5.0, y + 7.0), "Knocked out", "small", Color(Color("#f06a40"), fade))
		else:
			if frac > 0.0:
				var ramp: Array = Plain.HEALTH
				Plain.box(ci, Rect2(track.position, Vector2(maxf(roundf(BAR * frac), 2.0), track.size.y)), 4, Color(ramp[3] if frac > LOW else ramp[2], 0.92 * fade))
			# (A shield: its silver after the health, its mark and number beside the bar. Version 172.)
			var ward: float = p.roles.shield_share(p) if p.get("roles") != null else 0.0
			var after := track.end.x + ShieldPiece.draw(ci, track.grow_individual(0.0, 1.0, 0.0, 1.0), maxf(roundf(BAR * frac), 2.0), ward, fade)
			if ward > 0.0:
				after += 3.0 + ShieldPiece.mark(ci, Vector2(after + 3.0, y + 8.0), ward * p.max_hp, fade, "small")
			var way := far_off(p.global_position, view)
			if not way.is_empty():
				var tip := Vector2(after + 9.0, track.get_center().y)
				_arrow(ci, tip, way[0], Color(col, fade))
				Plain.text(ci, Vector2(tip.x + 7.0, y + 7.0), "%d" % int(way[1]), "small", Color(Plain.DIM, fade))
		y += HIGH
	return y


## What player i is called: the character's own name, or their number while it has none.
static func name_of(p, i: int) -> String:
	var called = p.get("called")
	return str(called) if called is String and called != "" else "Player %d" % (i + 1)


## [the way to `at` from the middle of `view`, how many tiles off it is], or [] while it is on the screen.
static func far_off(at: Vector2, view: Rect2) -> Array:
	if view.size.x <= 0.0 or view.grow(-TILE * 0.5).has_point(at):
		return []
	var to := at - view.get_center()
	return [to.normalized(), roundi(to.length() / TILE)]


static func _arrow(ci: CanvasItem, mid: Vector2, dir: Vector2, col: Color) -> void:
	var side := dir.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([mid + dir * 5.5, mid - dir * 4.0 + side * 4.5, mid - dir * 4.0 - side * 4.5]), Color(0, 0, 0, 0.6 * col.a))
	ci.draw_colored_polygon(PackedVector2Array([mid + dir * 4.0, mid - dir * 3.0 + side * 3.2, mid - dir * 3.0 - side * 3.2]), col)
