extends RefCounted
## THE MOVE OF PUTTING A THING DOWN (Darren, 22 December 2026: "need a placing animation for putting things down"): you
## bend and set it on the ground. The art thread's sheets (art/body/tools/<body>_put.png, copied as they are from its
## hand-off, put.json its times): 4 frames by 3 rows, whole pictures as the tools' moves are, so the player draws it the
## same way (player.gd `tool_look`). Stand-in art.
##
## It plays for a chest and for whatever base building stands on the ground by itself (`KINDS`), once it IS down as far
## as the rules go; a thing that may not stand there plays nothing. Walls, floors and wall torches are laid with no
## bending: 0.44 s for each would slow building. The thing is seen from the second frame, and settles (settle.gd).
##
## tools.gd holds one of these for each player and asks it once a tick.
##
## Claude's choices: a door is one of them; you stand still while you bend, and walking on after the thing is down cuts
## the last of it short.

const Art := preload("res://scripts/art.gd")
const BOOK := "body/tools/put.json"
const NEAR := 8.0
const KINDS := ["thing", "station", "door"]

var t := -1.0                 # seconds into it (-1: not bending)
var dir := Vector2.DOWN


static func sheet(p) -> Texture2D:
	return p.dressed("body/tools/%s_put.png" % str(p.character))


## Seconds until the thing is seen (0 for a character without the sheet).
static func seen_after(p) -> float:
	var book: Dictionary = Art.json(BOOK)
	if sheet(p) == null or book.is_empty():
		return 0.0
	var out := 0.0
	for k in int(book.get("down_from", 1)):
		out += float(book["ms"][k]) / 1000.0
	return out


## How far toward the player a thing put down at `at` starts, sideways (world units): out of their hands.
static func toward(p, at: Vector2) -> float:
	var x: float = p.global_position.x - at.x
	return signf(x) * NEAR if absf(x) > 12.0 else 0.0


static func length() -> float:
	var out := 0.0
	for ms in Art.json(BOOK).get("ms", []):
		out += float(ms) / 1000.0
	return out


func start(p, way: Vector2) -> void:
	if sheet(p) != null:
		t = 0.0
		dir = way.normalized() if way.length() > 0.1 else p.face_dir


## Once a tick, after the tools have had their say. A dodge, a swing, a card or walking on ends it.
func tick(p, delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	var down := seen_after(p) + 0.2
	if t >= length() or p.is_down or p.frozen or p.dodge_timer > 0.0 or p.current_step >= 0 or (t > down and p.input.move.length() > 0.3):
		t = -1.0
		p.tool_dir = Vector2.ZERO
		p.tool_move = 1.0      # (its picture stays what tools.gd has just said: emptied here, a tool in the hand blinked out for a tick)
		return
	var book: Dictionary = Art.json(BOOK)
	p.tool_dir = dir
	p.tool_move = 0.0
	p.tool_look = {"tex": sheet(p), "col": frame(t), "rest": false, "cell": Vector2(book["cell"][0], book["cell"][1]), "feet": Vector2(book["feet"][0], book["feet"][1])}


static func frame(at: float) -> int:
	var ms: Array = Art.json(BOOK)["ms"]
	var till := 0.0
	for k in ms.size():
		till += float(ms[k]) / 1000.0
		if at < till:
			return k
	return ms.size() - 1
