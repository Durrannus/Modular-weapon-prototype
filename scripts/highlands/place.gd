extends Node2D
## What the scripts of the Highlands' own places share (cairns.gd, fault.gd): pieces drawn from one sheet and its book,
## standing in the world by their feet and grown into the ground, what stops you, and entries to use.
## Each place sets `book`, `sheet`, `game`, `map`, `world` and `players` before anything here is asked for.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")

const PX := Art.NEW_PX               # world units to one of the pictures' pixels
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const GROUND_Z := -9                 # lying on the ground, under whoever walks there


## A node that draws what it is told to.
class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


var game                             # the Highlands scene
var map: LandMap
var world: Node2D                    # the y-sorted layer everything stands in
var players: Array = []
var sheet: Texture2D
var book := {}                       # {"pieces": {name: {"box", "foot"}}, and what else the place's art says}
var body: StaticBody2D               # what stops you


func _load(folder: String) -> void:
	book = Art.json("%s/%s.json" % [folder, folder])
	sheet = Art.texture("%s/%s.png" % [folder, folder])
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)


func _foes():
	return game.foes if game != null and "foes" in game else null


## Piece `name` with its foot at `at`.
func _put(n: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	var e: Dictionary = (book.get("pieces", {}) as Dictionary).get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	Art.saw(n, Rect2(at - Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX))
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0], b[1], b[2], b[3]), tint)


## A point of piece `name`'s picture, from where its foot stands (world units).
func _in(name: String, p: Array) -> Vector2:
	var f: Array = book["pieces"][name]["foot"]
	return Vector2(float(p[0]) - float(f[0]), float(p[1]) - float(f[1])) * PX


## A node standing in the world with its foot at `foot`: its pieces are put at (0, SORT_BIAS).
func _stand(foot: Vector2, draws: Callable, unlit := false) -> Piece:
	var n := Piece.new()
	n.position = foot - Vector2(0, SORT_BIAS)
	n.draws = draws
	world.add_child(n)
	if unlit:
		n.add_to_group("unlit")
	return n


## A node lying on the ground with its middle at `at`.
func _lay(at: Vector2, draws: Callable, z := GROUND_Z, unlit := false) -> Piece:
	var n := Piece.new()
	n.z_index = z
	n.position = at
	n.draws = draws
	world.add_child(n)
	if unlit:
		n.add_to_group("unlit")
	return n


func _use(at: Vector2, radius: float, lift: float, text: String, can: Callable, use: Callable, words := Callable()) -> Dictionary:
	var it := {"at": at, "radius": radius, "lift": lift, "text": text, "can": can, "use": use}
	if words.is_valid():
		it["words"] = words
	if game != null and "interactables" in game:
		game.interactables.append(it)
	return it


func _solid(at: Vector2, size: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = at + size * 0.5
	body.add_child(shape)
	return shape


func _block(tile: Vector2i) -> void:
	if _foes() != null and _foes().nav != null:
		_foes().nav.block(tile)


## A shadow on the ground, in rows of whole pixels.
func _oval(n: CanvasItem, at: Vector2, half: Vector2, col := Color(0.03, 0.03, 0.05, 0.28)) -> void:
	for y in range(int(-half.y / PX), int(half.y / PX) + 1):
		var w := half.x * sqrt(maxf(0.0, 1.0 - pow(float(y) * PX / half.y, 2.0)))
		n.draw_rect(Rect2(at + Vector2(-w, float(y) * PX).snapped(Vector2(PX, PX)), Vector2(w * 2.0, PX)), col)


## The moor's grass over a piece's foot, as over a tree's or a boulder's (painted_land.gd `feet_for`): it stands in the
## ground, not on it. The sprite, or null.
func _grow_in(n: Piece, name: String, foot: Vector2) -> Sprite2D:
	if not PaintedLand.ON or sheet == null:
		return null
	var img := sheet.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var b: Array = book["pieces"][name]["box"]
	var o: Array = book["pieces"][name]["foot"]
	img = img.get_region(Rect2i(b[0], b[1], b[2], b[3]))
	img.convert(Image.FORMAT_RGBA8)
	var f := PaintedLand.feet_for(img, Vector2i(o[0], o[1]), (int(foot.x) * 7 + int(foot.y) * 13) & 0xffff, false, map, foot / PX)
	if f.is_empty():
		return null
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(f["img"])
	s.centered = false
	s.scale = Vector2(PX, PX)
	s.position = Vector2(-float(f["fx"]), -float(f["fy"])) * PX + Vector2(0, SORT_BIAS)
	n.add_child(s)
	return s


## The living player nearest to a place in the world, and how far (INF: none).
func _nearest(at: Vector2) -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p):
			best = minf(best, p.global_position.distance_to(at))
	return best


func _tell(text: String, seconds := 4.5) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text, seconds)


func _save() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()
