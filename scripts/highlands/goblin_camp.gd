extends "res://scripts/highlands/place.gd"
## ONE CAMP OF THE GOBLINS AFTER THE SPLIT (goblin_split.gd), as it is seen: a tall rag and two small ones in its gang's
## colour, whatever it feels about you (Darren, 31 December 2026: "Don't make them turn paler"). A camp of your friends has its
## cooking pot out and a lantern on its rags; a wary one is told by how they stand (pack.gd). The undyed rag is the market's.
##
## Where each stands is worked out once, when the goblins split, and kept by the world. In snow each has its snowy picture.
##
## EVERY PICTURE HERE IS A STAND-IN (art/split/, the art thread's); one that isn't there yet shows the next best.

const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const BOOK := "split/split.json"
const FULL := {"brute": "rag_tusk", "shaman": "rag_eye"}
const PLAIN := "rag_trade"
const FRIEND := "_friend"            # the same rag with a lit lantern on its pole
const POT := "yard_pot"              # stands in a friendly camp where its first small rag was
const LANTERN := 60.0                # how far a lantern's light goes at night (the land's pixels)

var split                            # goblin_split.gd
var camp := {}                       # its line there
var _solids := {}                    # what stops you: which rag -> [its picture's name, its shape]
var _nodes: Array = []               # [its node, its picture's name, its foot]
var _frame := -1
var _t := 0.0


static func things() -> Dictionary:
	return Art.json(BOOK).get("things", {})


## Where a camp's rags stand: three tiles at most. `free`: may something stand on this tile? `not_on`: tiles kept for something
## else (the market's stalls). Always the same for the same ground.
static func rags_for(home: Vector2i, r: float, free: Callable, not_on := {}) -> Array:
	var far := clampi(int(r) + 1, 4, 9) if not_on.is_empty() else 12
	var out: Array = []
	for want in [Vector2i(-far + 1, -2), Vector2i(far - 1, -1), Vector2i(far - 2, 3)]:
		var best := Vector2i(-1, -1)
		var least := INF
		for y in range(home.y - far, home.y + far + 1):
			for x in range(home.x - far, home.x + far + 1):
				var t := Vector2i(x, y)
				var d := Vector2(t - home - want).length_squared()
				if d >= least or not_on.has(t) or out.any(func(o): return maxi(absi(o.x - t.x), absi(o.y - t.y)) < 4) or not _open(t, free):
					continue
				least = d
				best = t
		if best.x >= 0:
			out.append(best)
	return out


static func _open(t: Vector2i, free: Callable) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not free.call(t + Vector2i(x, y)):
				return false
	return true


func begin() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	for k in (camp["rags"] as Array).size():
		var foot := (Vector2(camp["rags"][k]) + Vector2(0.5, 0.6)) * TILE
		_nodes.append([_stand(foot, func(ci): _draw_rag(ci, k)), "", foot])
		_block(camp["rags"][k])
	dress()


## Its rags as its mood is now.
func dress() -> void:
	for k in _nodes.size():
		var row: Array = _nodes[k]
		row[1] = _rag(k)
		(row[0] as Piece).queue_redraw()
		if _solids.has(k) and _solids[k][0] == row[1]:
			continue
		if _solids.has(k):
			_solids[k][1].queue_free()
			_solids.erase(k)
		var solid = things().get(row[1], {}).get("solid")
		if solid is Array:
			_solids[k] = [row[1], _solid(row[2] + Vector2(solid[0], solid[1]) * PX, Vector2(solid[2], solid[3]) * PX)]
	_light()


func _rag(k: int) -> String:
	var small := "_small" if k > 0 else ""
	if camp["side"] == "trade":
		return PLAIN + small
	var name: String = FULL[camp["side"]]
	if camp["mood"] != "friendly":
		return name + small
	if k == 1:
		return POT
	return name + FRIEND + small if things().has(name + FRIEND + small) else name + small


## A friendly camp's lanterns, by night.
func _light() -> void:
	var tag := str(self.name)
	LandLight.extra = LandLight.extra.filter(func(l): return l.get("camp", "") != tag)
	for row in _nodes:
		var light = things().get(row[1], {}).get("light")
		if light is Array:
			var at: Vector2 = row[2] + Vector2(light[0], light[1]) * PX
			LandLight.extra.append({"x": at.x / 2.0, "y": at.y / 2.0, "r": LANTERN, "strength": 0.9, "fire": true, "night": true, "camp": tag})
	if game.land != null:
		game.land.lights_changed()


func _exit_tree() -> void:
	var tag := str(self.name)
	LandLight.extra = LandLight.extra.filter(func(l): return l.get("camp", "") != tag)


func holds(t: Vector2i) -> bool:
	return (camp["rags"] as Array).any(func(at): return maxi(absi(at.x - t.x), absi(at.y - t.y)) <= 1)


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 7.0)
	if f != _frame:
		_frame = f
		if _nearest(Vector2(camp["home"]) * TILE) < 1500.0:
			for row in _nodes:
				(row[0] as Piece).queue_redraw()


func _draw_rag(n: CanvasItem, k: int) -> void:
	if k >= _nodes.size():
		return
	var its: Dictionary = things().get(_nodes[k][1], {})
	if its.is_empty():
		return
	var rows: Array = its["rows"]
	var row := rows.find("snow") if Snow.snowy_px(map, _nodes[k][2] / Art.PIXEL) else 0
	draw_thing(n, its, maxi(row, 0), int(_t * float(its["fps"])) % int(its["frames"]), Vector2(0, SORT_BIAS))


## One picture of the split's book with its foot at `at`: the row, and the frame along it.
static func draw_thing(n: CanvasItem, its: Dictionary, row: int, frame: int, at: Vector2, px := PX) -> void:
	var tex := Art.texture("split/" + str(its["file"]))
	if tex == null:
		return
	var cell := Vector2(its["cell"][0], its["cell"][1])
	var foot: Array = its["foot"] if its.get("foot") is Array else [0, 0]      # (a face has none: `at` is its corner)
	var r := Rect2(at - Vector2(foot[0], foot[1]) * px, cell * px)
	Art.saw(n, r)
	n.draw_texture_rect_region(tex, r, Rect2(Vector2(frame, row) * cell, cell))
