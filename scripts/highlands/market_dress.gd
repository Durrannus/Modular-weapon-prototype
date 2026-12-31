extends "res://scripts/highlands/place.gd"
## WHAT THE GOBLINS' MARKET IS DRESSED IN (goblin_market.gd). Darren, 31 December 2026: "Have the market stalls have the biome symbol
## on their roof so can see which is which. And add more market place things like bunting etc". The symbol is dyed into the stalls'
## own pictures (heather peaks: Greystone Highlands, a moss oak leaf: Hollowoak Forest). Here are the crates, sacks, baskets and pots
## that stand about (`places` of the split's book; solid ones stop you and nobody is sent through them) and the strings of bunting
## (`bunting`): over everybody's head, nothing one can touch, and each hung only once every trader it is tied to has come (`needs`),
## so the market looks busier as it grows.
##
## Every picture is a STAND-IN (market-dress-v1, the art thread's). Claude's choices: where each thing stands, and which string needs whom.

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const OVER := 25                     # the strings hang over whoever walks there, and over what flies about
const LANTERN := Vector2(12, -37)    # the lamp's light, from its foot (the picture's pixels)

var market                           # goblin_market.gd
var hung := {}                       # the strings that hang: name -> [the string, its shadow]
var stands := {}                     # what stands about: name -> its foot (world units)
var _t := 0.0
var _frame := -1


func begin() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	var spots: Dictionary = Art.json(Camp.BOOK).get("places", {})
	for name in spots:
		var its: Dictionary = Camp.things().get(name, {})
		if its.is_empty():
			continue
		var foot: Vector2 = market.split.crown.at(Vector2(spots[name][0], spots[name][1]))
		stands[name] = foot
		if not its.get("solid") is Array:
			_lay(foot, func(ci): Camp.draw_thing(ci, its, 0, 0, Vector2.ZERO), GROUND_Z, true)
			for t in tiles_under(Rect2(foot - Vector2(its["foot"][0], its["foot"][1]) * PX, Vector2(its["cell"][0], its["cell"][1]) * PX)):
				_block(t)                # (you may walk over his rug; none of them would)
			continue
		_stand(foot, func(ci): _draw_thing(ci, name, its), true)
		var box: Array = its["solid"]
		var ground := Rect2(foot + Vector2(box[0], box[1]) * PX, Vector2(box[2], box[3]) * PX)
		_solid(ground.position, ground.size)
		var tiles := tiles_under(ground)
		for t in tiles if not tiles.is_empty() else [Vector2i((foot / TILE).floor())]:
			_block(t)


## The tiles something of that size takes up: those it covers more than a corner of.
static func tiles_under(ground: Rect2) -> Array:
	var out: Array = []
	for y in range(floori(ground.position.y / TILE), ceili(ground.end.y / TILE)):
		for x in range(floori(ground.position.x / TILE), ceili(ground.end.x / TILE)):
			var on := ground.intersection(Rect2(x * TILE, y * TILE, TILE, TILE)).size
			if on.x > TILE * 0.3 and on.y > TILE * 0.2:
				out.append(Vector2i(x, y))
	return out


## Hangs every string whose traders have all come. (On the tick, from who is there: the same on every computer.)
func hang() -> void:
	var strings: Dictionary = Art.json(Camp.BOOK).get("bunting", {})
	for name in strings:
		var its: Dictionary = strings[name]
		if hung.has(name) or not (its["needs"] as Array).all(func(id): return market.stalls.has(id)):
			continue
		var at: Vector2 = market.split.crown.at(Vector2(its["at"][0], its["at"][1]))
		hung[name] = [_lay(at, func(ci): _draw_string(ci, its), OVER, true), _lay(at, func(ci): _draw_shadow(ci, its), GROUND_Z, true)]


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 4.0)
	if f == _frame or _nearest(market.split.crown.at(market.MIDDLE)) > 1800.0:
		return
	_frame = f
	for name in hung:
		(hung[name][0] as Piece).queue_redraw()


func _draw_thing(n: CanvasItem, name: String, its: Dictionary) -> void:
	var foot := Vector2(0, SORT_BIAS)
	var box: Array = its["solid"]
	_oval(n, foot + Vector2(float(box[0]) + float(box[2]) * 0.5, float(box[1]) + float(box[3])) * PX, Vector2(maxf(float(box[2]) * 0.56, 7.0), 5.0) * PX)
	Camp.draw_thing(n, its, 0, 0, foot)
	if name == "yard_lamp":
		n.draw_texture_rect(market.halo(), Rect2(foot + LANTERN * PX - Vector2.ONE * market.HALO, Vector2.ONE * market.HALO * 2.0), false, Color(1, 1, 1, market.GLOW))


func _draw_string(n: CanvasItem, its: Dictionary) -> void:
	var tex := Art.texture("split/" + str(its["file"]))
	if tex != null:
		var cell := Vector2(its["cell"][0], its["cell"][1])
		n.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, cell * PX), Rect2(Vector2(cell.x * float(int(_t * float(its["fps"])) % int(its["frames"])), 0), cell))


func _draw_shadow(n: CanvasItem, its: Dictionary) -> void:
	var tex := Art.texture("split/" + str(its["shadow"]))
	if tex != null:
		n.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, Vector2(its["cell"][0], its["cell"][1]) * PX), Rect2(0, 0, its["cell"][0], its["cell"][1]))
