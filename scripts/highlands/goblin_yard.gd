extends "res://scripts/highlands/place.gd"
## THE CRANE YARD AS A GOBLIN MARKET, once the goblins have split (goblin_split.gd): three stalls, lamps, a rug of odds and ends, a
## pot and a cart, set down on the Scrapyard's floor. Nothing of the room itself is changed; whoever lives there has put his weapon
## down. Its best things wait for both would-be kings to be beaten.
##
## The places are the picture's pixels (crown.gd `at`), clear of the crane, the crate's way and both doorways. Claude's choices.

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const STALLS := [["stall_kegs", Vector2(420, 2385)], ["stall_hides", Vector2(395, 2790)], ["stall_maps", Vector2(985, 2800)]]
const REST := [["yard_lamp", Vector2(480, 2800)], ["yard_lamp", Vector2(640, 2660)], ["yard_lamp", Vector2(1130, 2570)], ["yard_lamp", Vector2(330, 2390)],
	["yard_rags", Vector2(778, 2812)], ["yard_sign", Vector2(700, 2745)], ["yard_rug", Vector2(565, 2806)], ["yard_pot", Vector2(880, 2690)], ["yard_cart", Vector2(1180, 2805)]]
const REACH := 66.0

var split
var foes
var crown
var camp := {"pocket": -1, "side": "trade", "king": false, "leans": "", "band": -1}
var _all: Array = []                 # [node, its picture's name]
var _frame := -1
var _t := 0.0


func begin() -> void:
	camp["band"] = int(crown.group_of.get("crane", -1))
	camp["counter"] = crown.at(STALLS[0][1])
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	for row in STALLS + REST:
		_set_down(row[0], row[1])
	for row in STALLS:
		var buys: bool = row[0] == "stall_hides"
		_use(crown.at(row[1]) + Vector2(0, 10), REACH, 84.0, "Trade", func(_i): return minding(), func(i): split.trade(camp, i, buys))


func _set_down(name: String, px: Vector2) -> void:
	var its: Dictionary = Camp.things().get(name, {})
	if its.is_empty():
		return
	var foot: Vector2 = crown.at(px)
	var flat: bool = its.get("solid") == null
	var n: Piece = _lay(foot, func(ci): _draw_one(ci, name, Vector2.ZERO), GROUND_Z, true) if flat else _stand(foot, func(ci): _draw_one(ci, name, Vector2(0, SORT_BIAS)), true)
	_all.append([n, name])
	if flat:
		return
	for box in its["solid"] if its["solid"][0] is Array else [its["solid"]]:
		var r := Rect2(Vector2(box[0], box[1]) * PX + foot, Vector2(box[2], box[3]) * PX)
		_solid(r.position, r.size)
		crown.yard.blocks.append(Rect2(px + Vector2(box[0], box[1]), Vector2(box[2], box[3])))
		for x in range(floori(r.position.x / TILE), floori((r.end.x - 1.0) / TILE) + 1):
			_block(Vector2i(x, floori(r.get_center().y / TILE)))


func minding() -> bool:
	return split.minding(camp)


func dress() -> void:
	pass


func holds(_t2: Vector2i) -> bool:
	return false                     # (nothing is built inside the Scrapyard)


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 7.0)
	if f != _frame:
		_frame = f
		if _nearest(camp["counter"]) < 1800.0:
			for row in _all:
				(row[0] as Piece).queue_redraw()


func _draw_one(n: CanvasItem, name: String, at: Vector2) -> void:
	var its: Dictionary = Camp.things()[name]
	var row := 1 if name.begins_with("stall") and not minding() else 0
	Camp.draw_thing(n, its, row, int(_t * float(its["fps"])) % int(its["frames"]), at)
