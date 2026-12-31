extends "res://scripts/highlands/place.gd"
## ONE CAMP OF THE GOBLINS AFTER THE SPLIT (goblin_split.gd), as it is seen: a tall rag and two small ones, and where they trade a
## stall with its keeper behind the counter. A rag in a gang's colour always means "attacks you", the pale one "trades"; under an
## outpost's pale rag hangs a strip of the gang it leans to, until it is glad of you.
##
## The keeper goes off the counter while his camp is in a fight. In snow everything has its snowy picture. Where each thing stands
## is worked out once, when the goblins split, and kept by the world.
##
## EVERY PICTURE HERE IS A STAND-IN (art/split/, the art thread's); one that isn't there yet is left out, or its plain one shown.

const Snow := preload("res://scripts/highlands/snow.gd")
const BOOK := "split/split.json"
const RAGS := {"trade": "rag_trade", "brute": "rag_tusk", "shaman": "rag_eye"}
const STRIPS := {"brute": "_red", "shaman": "_blue"}      # the pale rag with a strip of that gang's colour under it
const STALL := Rect2i(-2, -2, 5, 5)  # the ground a stall wants open round its middle tile: it can be walked round, and there is room before it
const NOWHERE := Vector2i(-1, -1)
const REACH := 66.0
const WAVE := 2.0                    # seconds the keeper waves

var split                            # goblin_split.gd
var camp := {}                       # its line there
var stall_node: Piece
var _solids := {}                    # what stops you: which thing -> its shapes
var _nodes := {}                     # which thing ("rag0", "rag1", "rag2", "stall") -> [its node, its picture's name, its row, its foot]
var _frame := -1
var _t := 0.0
var _waved := -9.0


static func things() -> Dictionary:
	return Art.json(BOOK).get("things", {})


## Where a camp's things stand: {"rags": three tiles, "stall": a tile}, those there is room for. `free`: may something stand on this
## tile? Always the same for the same ground.
static func room_for(home: Vector2i, r: float, free: Callable) -> Dictionary:
	var out := {"rags": [], "stall": NOWHERE}
	var far := clampi(int(r) + 1, 4, 9)
	var taken: Array = []
	var stall := _find(home, home + Vector2i(0, -2), far, STALL, free, taken)
	if stall != NOWHERE:
		out["stall"] = stall
		for x in range(-2, 3):
			taken.append(stall + Vector2i(x, 0))
	for want in [Vector2i(-far + 1, -2), Vector2i(far - 1, -1), Vector2i(far - 2, 3)]:
		var at := _find(home, home + want, far, Rect2i(-1, -1, 3, 3), free, taken)
		if at != NOWHERE:
			out["rags"].append(at)
			taken.append(at)
	return out


## The tile nearest to `want`, within `far` of home, with `box` of open ground round it, clear of what is `taken`.
static func _find(home: Vector2i, want: Vector2i, far: int, box: Rect2i, free: Callable, taken: Array) -> Vector2i:
	var best := NOWHERE
	var least := INF
	for y in range(home.y - far, home.y + far + 1):
		for x in range(home.x - far, home.x + far + 1):
			var t := Vector2i(x, y)
			var d := Vector2(t - want).length_squared()
			if d >= least or taken.any(func(o): return maxi(absi(o.x - t.x), absi(o.y - t.y)) < 3) or not _open(t, box, free):
				continue
			least = d
			best = t
	return best


static func _open(t: Vector2i, box: Rect2i, free: Callable) -> bool:
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if not free.call(t + Vector2i(x, y)):
				return false
	return true


func begin() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	for k in (camp["rags"] as Array).size():
		_raise("rag%d" % k, camp["rags"][k])


## Its rags as they are now, and its stall where it trades (`unseen`: nobody is near enough to see one appear).
func dress(unseen: bool) -> void:
	var side: String = split.side_of(camp)
	for k in (camp["rags"] as Array).size():
		var name: String = RAGS[side]
		if k == 0 and side == "trade" and str(camp["leans"]) != "" and not split.friendly(camp):
			name += STRIPS[camp["leans"]]
		_show("rag%d" % k, _known(name + ("_small" if k > 0 else ""), RAGS[side] + ("_small" if k > 0 else "")))
	if side == "trade" and unseen and camp["stall"] != NOWHERE and not _nodes.has("stall"):
		_raise("stall", camp["stall"])
		_show("stall", "stall_camp")
		_use(_nodes["stall"][3] + Vector2(0, 10), REACH, 84.0, "Trade", func(_i): return minding(), func(i): split.trade(camp, i))


## The picture of that name, or failing it the other.
static func _known(name: String, other: String) -> String:
	return name if things().has(name) else other


func _raise(which: String, t: Vector2i) -> void:
	var foot := (Vector2(t) + Vector2(0.5, 0.6)) * TILE
	var n := _stand(foot, func(ci): _draw_thing(ci, which))
	_nodes[which] = [n, "", "", foot]


func _show(which: String, name: String) -> void:
	var row: Array = _nodes[which]
	if row[1] == name:
		return
	row[1] = name
	(row[0] as Piece).queue_redraw()
	if _solids.has(which):
		return
	var solid = things().get(name, {}).get("solid")
	if solid is Array:
		var foot: Vector2 = row[3]
		_solids[which] = _solid(foot + Vector2(solid[0], solid[1]) * PX, Vector2(solid[2], solid[3]) * PX)
		var t := Vector2i((foot / TILE).floor())
		for x in range(-1, 2) if which == "stall" else [0]:
			_block(t + Vector2i(x, 0))


## Is somebody behind the counter: nobody of his camp is fighting, and not all of them are dead?
func minding() -> bool:
	return split.side_of(camp) == "trade" and _nodes.has("stall") and split.minding(camp)


func holds(t: Vector2i) -> bool:
	for at: Vector2i in camp["rags"]:
		if maxi(absi(at.x - t.x), absi(at.y - t.y)) <= 1:
			return true
	var s: Vector2i = camp["stall"]
	return s != NOWHERE and STALL.has_point(t - s)


## The keeper waves at whoever comes (looks only).
func hail() -> void:
	_waved = _t


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 7.0)
	if f != _frame:
		_frame = f
		if _nearest(Vector2(camp["home"]) * TILE) < 1500.0:
			for row in _nodes.values():
				(row[0] as Piece).queue_redraw()


func _draw_thing(n: CanvasItem, which: String) -> void:
	var name := str(_nodes[which][1])
	var its: Dictionary = things().get(name, {})
	if its.is_empty():
		return
	var foot: Vector2 = _nodes[which][3]
	var snowy: bool = Snow.snowy_px(map, foot / Art.PIXEL)
	var rows: Array = its["rows"]
	if which == "stall":
		_draw_row(n, its, "idle" if minding() else "empty", snowy, rows)
	else:
		_draw_row(n, its, "plain", snowy, rows)


func _draw_row(n: CanvasItem, its: Dictionary, row: String, snowy: bool, rows: Array) -> void:
	var said := "snow" if row == "plain" and snowy else (row + "_snow" if snowy else row)
	draw_thing(n, its, maxi(rows.find(said if said in rows else row), 0), int(_t * float(its["fps"])) % int(its["frames"]), Vector2(0, SORT_BIAS))


## One picture of the split's book with its foot at `at`: the row, and the frame along it.
static func draw_thing(n: CanvasItem, its: Dictionary, row: int, frame: int, at: Vector2, px := PX) -> void:
	var tex := Art.texture("split/" + str(its["file"]))
	if tex == null:
		return
	var cell := Vector2(its["cell"][0], its["cell"][1])
	var r := Rect2(at - Vector2(its["foot"][0], its["foot"][1]) * px, cell * px)
	Art.saw(n, r)
	n.draw_texture_rect_region(tex, r, Rect2(Vector2(frame, row) * cell, cell))
