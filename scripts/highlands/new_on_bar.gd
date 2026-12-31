extends RefCounted
## WHERE IT WENT (version 172; Darren, 29 December 2026: "i pulled axe oout of log and my invewntory was full where did
## it go ?"). A better tool never goes in the inventory: it takes the old one's slot on the hotbar, and nothing said so.
## Now whatever comes onto the bar by itself is shown going there:
##   * a tool won out in the land (the axe in the log) comes up out of where it was, big, and flies to its slot, which
##     keeps showing the old tool until the new one lands in it
##   * the slot it is in lights up a few times, with its name over it (a tool made at the anvil, a potion, a wall or the
##     shovel that goes on the bar as you get it: only this part)
## Pictures only: nothing here is part of the game's state, so a game for two needs nothing of it. Kept by tools.gd (`news`).
## The look and the times are Claude's.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Plain := preload("res://scripts/ui/plain.gd")

const RISE := 0.5                    # out of where it was, over it
const FLY := 0.6                     # ... and down to its slot
const LIT := 2.8                     # how long the slot is lit after that, with the name over it
const PULSES := 4.0
const UP := 26.0                     # how high it comes up (screen dots)

var list: Array = []                 # [{i, what, old (the picture of what was in the slot, "" for none), from (world; INF: it does not fly), at (tools.gd's clock)}]


## Something has come onto player i's bar: `from` is where in the world it was won (INF: it is simply there now).
func add(i: int, what: String, now: float, from := Vector2.INF, old := "") -> void:
	list = list.filter(func(n): return not (int(n["i"]) == i and str(n["what"]) == what))
	list.append({"i": i, "what": what, "old": old, "from": from, "at": now, "rung": false})


## The slot of player i's bar this is in, or -1.
static func _slot(tools, i: int, what: String) -> int:
	for k in tools.HOTBAR:
		if tools.slot_of(i, k) == what:
			return k
	return -1


static func _flight(n: Dictionary) -> float:
	return RISE + FLY if (n["from"] as Vector2).is_finite() else 0.0


## What player i's slot with `what` in it still shows because the new one is on its way: [its picture's name], or [] once it is there.
func still(i: int, what: String, now: float) -> Array:
	for n in list:
		if int(n["i"]) == i and str(n["what"]) == what and now - float(n["at"]) < _flight(n):
			return [str(n["old"])]
	return []


func tick(tools, now: float) -> void:
	for n in list:
		if not bool(n["rung"]) and now - float(n["at"]) >= _flight(n):
			n["rung"] = true
			if (n["from"] as Vector2).is_finite():
				Sfx.play(tools, "pickup", -9.0, 1.1)
	list = list.filter(func(n): return now - float(n["at"]) < _flight(n) + LIT)


## Drawn over player i's bar on `ci`. `alpha`: the bar's own (it fades while an enemy stands under it).
func draw(tools, ci: CanvasItem, i: int, now: float, alpha := 1.0) -> void:
	for n in list:
		if int(n["i"]) != i:
			continue
		var k := _slot(tools, i, str(n["what"]))
		if k < 0:
			continue
		var r: Rect2 = tools.slot_rect(i, k)
		var t := now - float(n["at"])
		if t < _flight(n):
			_draw_flying(tools, ci, i, n, r, t)
		else:
			_draw_lit(tools, ci, i, str(n["what"]), r, t - _flight(n), alpha)


func _draw_flying(tools, ci: CanvasItem, i: int, n: Dictionary, r: Rect2, t: float) -> void:
	var game = tools.game
	if game == null or not ("rig" in game) or game.rig == null:
		return
	var from: Vector2 = ((n["from"] as Vector2) - game.rig.camera.get_screen_center_position()) / Art.VIEW_UNIT + tools.SIZE * 0.5
	var top := from - Vector2(0, UP)
	var at := top
	var big := 2.0
	if t < RISE:
		var k := clampf(t / (RISE * 0.6), 0.0, 1.0)
		at = from.lerp(top, 1.0 - (1.0 - k) * (1.0 - k))
	else:
		var k := (t - RISE) / FLY
		var ease_in := k * k * (3.0 - 2.0 * k)
		at = top.lerp(r.get_center(), ease_in) - Vector2(0, 24.0 * sin(k * PI))
		big = 2.0 if k < 0.75 else 1.0      # (whole sizes only, so its pixels stay square)
	var name: String = tools._pic(tools.hands[i], "belt", str(n["what"]))
	ci.draw_set_transform(at.floor(), 0.0, Vector2(big, big))
	tools.draw_named(ci, name, Rect2(-10, -10, 20, 20))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_lit(tools, ci: CanvasItem, i: int, what: String, r: Rect2, t: float, alpha: float) -> void:
	var share := clampf(1.0 - t / LIT, 0.0, 1.0)
	var beat := 0.5 + 0.5 * cos(t / LIT * PULSES * TAU)
	var a := snappedf(beat * minf(share * 3.0, 1.0) * alpha, 0.05)
	if a > 0.0:
		Plain.box(ci, r, 8, Color(Plain.SEL, 0.2 * a), Color(Plain.SEL, a), 2)
	var words: String = tools.word_of(i, what)
	var w := Plain.width(words)
	var x := clampf(r.get_center().x - w * 0.5, 4.0, tools.SIZE.x - 4.0 - w)
	Plain.text(ci, Vector2(floorf(x), tools.bar_top(i) - 15.0), words, "text", Color(Plain.CREAM, snappedf(minf(share * 4.0, 1.0) * alpha, 0.05)))
