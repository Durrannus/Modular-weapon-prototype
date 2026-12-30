extends RefCounted
## THE KEG IN YOUR ARMS (Darren, 29 December 2026: "no pick up animation for keg"): you bend and lift it, and walk with it
## held in both hands. The art thread's sheets (art/body/tools/<body>_keg.png and _keg_over.png, copied as they are from
## its hand-off, keg.json their times and where the keg goes): 13 columns (0 to 4 the lift, 4 standing with it, 5 to 12 the
## walk's steps) by 3 rows. The keg is not in them: it is laid between the body and the hands over it. Stand-in art.
##
## quarry.gd holds one of these for each player and asks it once a tick, after the tools have had their say; the player
## draws it as the tools' moves are drawn (player.gd `tool_look`). Putting it down is the lift backwards, and faster.
##
## Everything about the picture is the book's: the frames, their times, where the keg goes ("keg_from_feet") and the point
## of the keg's own piece that goes there is its "middle" (the piece, its foot and its middle are art/quarry/quarry.json's).
## WHILE THERE IS NO BOOK the keg is drawn held before the body, as before: Darren turned the first sheets down.
##
## Claude's choices: you stand still for the first STILL seconds of the lift, and walking on or a dodge ends the putting down.

const Art := preload("res://scripts/art.gd")
const BOOK := "body/tools/keg.json"
const STILL := 0.34
const SLIDE := 0.24
const DOWN_PACE := 2.2           # how much faster than the lift
const FUSE_DOWN := 3             # facing the camera, the fuse lies on the lid from this column on (it would cross the face)

var t := -1.0                    # seconds since it was picked up (-1: nothing in hand)
var down := -1.0                 # seconds of the putting down that are left (-1: none)
var dir := Vector2.DOWN
var shown := false               # the player is drawn from here


static func has(p) -> bool:
	return p.dressed(_file(p, "")) != null and not Art.json(BOOK).is_empty()


static func _file(p, end: String) -> String:
	return "body/tools/%s_keg%s.png" % [str(p.character), end]


static func length() -> float:
	return (Art.json(BOOK)["lift_ms"] as Array).reduce(func(sum, ms): return sum + float(ms), 0.0) / 1000.0


func lift(p, to: Vector2) -> void:
	if has(p):
		t = 0.0
		down = -1.0
		dir = to.normalized() if to.length() > 4.0 else p.face_dir


func put(p, to: Vector2) -> void:
	if t >= 0.0:
		down = length() / DOWN_PACE
		dir = to.normalized() if to.length() > 4.0 else p.face_dir
	t = -1.0


## Is the keg itself drawn in the player's arms?
func holds() -> bool:
	return shown and t >= 0.0


## Once a tick. `keg`: [its sheet, its box there, its foot's row in it, its box with the fuse lying down, the barrel's middle], `off`: how far from their feet it stood when it was picked up (world units).
func tick(p, delta: float, keg: Array, off := Vector2.ZERO) -> void:
	if t < 0.0 and down < 0.0:
		return
	if t >= 0.0:
		t += delta
		_show(p, _column(p), keg, off)
		return
	down -= delta
	if down <= 0.0 or p.is_down or p.dodge_timer > 0.0 or p.current_step >= 0 or (p.input.move.length() > 0.3 and down < 0.12):
		down = -1.0
		_clear(p)
		return
	_show(p, _lifted(down * DOWN_PACE), [], Vector2.ZERO)


func _clear(p) -> void:
	shown = false
	p.tool_dir = Vector2.ZERO
	p.tool_move = 1.0      # (`tool_look` stays what tools.gd has just said: emptied here, a tool in the hand blinked out for a tick)


static func _lifted(at: float) -> int:
	var ms: Array = Art.json(BOOK)["lift_ms"]
	var till := 0.0
	for k in ms.size():
		till += float(ms[k]) / 1000.0
		if at < till:
			return k
	return ms.size() - 1


func _column(p) -> int:
	var walks: bool = p.walk_vel.length() > 30.0 and p.hit_pause <= 0.0
	if t < length() and not (walks and t > STILL):
		return _lifted(t)
	return 5 + int(p.walk_phase * 8.0 / 6.0) % 8 if walks else 4


func _show(p, col: int, keg: Array, off: Vector2) -> void:
	var book: Dictionary = Art.json(BOOK)
	var cell := Vector2(book["cell"][0], book["cell"][1])
	var feet := Vector2(book["feet"][0], book["feet"][1])
	var bends := down >= 0.0 or t < STILL
	shown = true
	p.tool_dir = dir if bends else Vector2.ZERO
	p.tool_move = 0.0 if t >= 0.0 and t < STILL else 1.0
	var row := int({"down": 0, "right": 1, "left": 1, "up": 2}.get(str(p.facing), 0))
	var src := Rect2(Vector2(float(col), float(row)) * cell, cell)
	var body: Array = [p.dressed(_file(p, "")), src, Vector2.ZERO]
	var lay: Array = [body]
	if not keg.is_empty():
		var by: Array = book["keg_from_feet"][str(p.character)][["south", "east", "north"][row]][col]
		# (In the first frames it slides from where it stood to where the hands take it.)
		var first: Array = book["keg_from_feet"][str(p.character)][["south", "east", "north"][row]][0]
		var middle: Vector2 = keg[4]
		var from := off / Art.NEW_PX
		if str(p.facing) == "left":
			from.x = -from.x
		from = (from - Vector2(first[0], first[1]) - Vector2(0, float(keg[2]) - middle.y)) * smoothstep(SLIDE, 0.0, t)
		var part := [keg[0], keg[3] if row == 0 and col >= FUSE_DOWN else keg[1], (feet + Vector2(by[0], by[1]) + from - middle).round()]
		lay = [part, body] if row == 2 else [body, part]
	lay.append([p.dressed(_file(p, "_over")), src, Vector2.ZERO])
	p.tool_look = {"tex": body[0], "col": col, "rest": not bends, "cell": cell, "feet": feet, "layers": lay}
