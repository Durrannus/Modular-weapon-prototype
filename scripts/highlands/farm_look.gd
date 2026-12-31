extends Node2D
## HOW THE WEE FARM LOOKS (farm.gd has the rules): dark earth with its edges in the grass, wet and paling as it dries; what
## grows in it, from the seed to the wild plant's own picture; the trees; and the frame on the tile the thing in your hand works.
##
## The pictures are the art thread's stand-ins (art/farm/, HANDOFF.md of wee-farm-v1 says how they are laid): a tile of earth is
## four quarters, each one of five states by which neighbours are earth too; earth_wet.png says how water lies in the same
## quarter. A half grown and a ripe plant has a lip of earth over its foot. The ripe ones are the land's own wild plants.
##
## The earth lies over the land's painted ground, in the land's own light (its four corners', as build.gd's walls), and what is
## painted of the wild plants round about and hangs over it is laid on it again, so nothing is cut off at a bed's edge. What
## grows stands in the world by its foot, like everything else, so it is behind you and before you as it should be.
## Looks only: nothing here is asked by the rules but how big a picture is.

const Plants := preload("res://scripts/highlands/farm_plants.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const GrownFoot := preload("res://scripts/highlands/grown_foot.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Art := preload("res://scripts/art.gd")

const TILE := 32.0
const PX := Art.NEW_PX                 # world units to a picture's pixel (40 to a tile)
const SORT := 14.0                     # things sort by their feet, players by their middle
const BOOK := "farm/plants.json"
const REMEMBERS := "farm/remembers.json"      # what a plant leaves on the ground, and heather touched by it (traces.gd)
const SNOWY := "_snow"
const SLICE := 24                      # each bed is looked at once in so many frames, for how it has grown and dried
const LIGHT_SLICE := 6                 # ... and in so many for the light on it
const ROUND := 420.0                   # how far past the screen's edge the earth is drawn (world units)
const POP := 0.16                      # a plant that has grown a stage stands up over this long (seconds)
const THIN := 0.4                      # a tree with somebody behind it
const TOPPLE := [[0.10, 0.05], [0.10, 0.14], [0.09, 0.32], [0.07, 0.62], [0.06, 0.98], [0.06, 1.30]]      # an oak's fall, as the forest's (forest_tools.gd)
const CREAM := Color("#f1e3c0")
const TREE_TO_COME := 0.6              # how much of a sapling is seen where it would go in (a seed's mound is faint as it is)

static var _pieces := {}               # a picture's name -> what `piece` says of it
static var _earths := {}               # what a tile of earth looks like -> its texture
static var _sheets := {}               # the earth's strips, as images


## The earth, on the land.
class Soil extends Node2D:
	var look

	func _draw() -> void:
		look._draw_soil(self)


## The frames, on the land under everybody, and once more, faintly, over them: the tile before you when you face away is
## behind your own back.
class Marks extends Node2D:
	var look
	var much := 1.0

	func _draw() -> void:
		look._draw_marks(self, much)


var farm
var soil: Soil
var frames: Array = []                 # [the one on the ground, the faint one over it]
var rows: Node2D                       # what grows, sorted with everything else that stands in the world
var shown := {}                        # tile -> {node: Sprite2D or null, name, wet, lights: the tile's four corners', over: the wild plants that hang over it}
var _frame := 0
var _at := Vector2.INF                 # where the camera was when the earth was last drawn


func _ready() -> void:
	soil = Soil.new()
	soil.look = self
	soil.z_index = -9
	add_child(soil)
	for over in [false, true]:
		var m := Marks.new()
		m.look = self
		m.z_index = 39 if over else -8
		m.much = 0.3 if over else 1.0
		add_child(m)
		frames.append(m)
	rows = Node2D.new()
	rows.name = "Farm"
	rows.y_sort_enabled = true
	rows.set_meta("land", true)        # (it takes the light by itself)
	farm.world.add_child(rows)


# --- Pictures --------------------------------------------------------------------------------------------------------------------

## A picture of the farm's, the painted moor's or the forest's by its name: {tex, size, at (its foot in it), low (from where to
## where it touches the ground), leaves (a tree's crown, a picture of its own, or null)}, or {}.
static func piece(name: String) -> Dictionary:
	if _pieces.has(name):
		return _pieces[name]
	var own: Dictionary = Art.json(BOOK)
	var out := {}
	for from in [["farm/plants.png", own.get("pieces", {}), "box"], ["farm/remembers.png", Art.json(REMEMBERS).get("pieces", {}), "box"], ["highlands/painted/objects.png", Art.json("highlands/painted/painted.json").get("objects", {}), "rect"],
			["forest/trees.png", Art.json("forest/trees.json").get("pieces", {}), "rect"]]:
		if not from[1].has(name):
			continue
		var its: Dictionary = from[1][name]
		var r: Array = its[from[2]]
		out = {"tex": _cut(from[0], r), "size": Vector2(r[2], r[3]), "at": Vector2(float(its.get("stands_x", its["foot"][0])), float(its["foot"][1])),
			"low": own.get("low", {}).get("half_heather" if name.begins_with("half_heather") else "heather_b" if from[0] == "farm/remembers.png" else name, []), "leaves": _cut(from[0], its["leaves"]) if its.has("leaves") else null}
		break
	_pieces[name] = out
	return out


static func _cut(file: String, r: Array) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = Art.texture(file)
	t.region = Rect2(r[0], r[1], r[2], r[3])
	return t


## Its snowy picture where there is snow, if it has one.
static func _of_snow(name: String, snow: bool) -> String:
	return name + SNOWY if snow and not piece(name + SNOWY).is_empty() else name


## Which picture a bed shows ("" bare earth).
func name_of(t: Vector2i) -> String:
	var b: Dictionary = farm.beds[t]
	var p: String = b["p"]
	if p == "":
		return ""
	var k: float = farm.share(b)
	var snow := _snowy(t)
	var v := int(b["v"])
	if Plants.is_tree(p):
		var row: Array = Plants.TREES[p]
		var which: int = v % row[1].size()
		if int(b["up"]) == 1:
			return _of_snow(row[1][which], snow)
		if int(b["up"]) == 2 and k < 0.6:
			return _of_snow(("shoot_" if k >= 0.15 else "") + str(row[2][which]), snow)
		return _of_snow("half_" + p, snow) if k >= 0.5 else just_sown(p, t)
	if k >= 0.5 and b["touch"] != "":
		return _of_snow(("" if k >= 1.0 else "half_") + "heather_" + b["touch"], snow)
	if k >= 1.0:
		return _of_snow(Plants.PLANTS[p][3][v % Plants.PLANTS[p][3].size()], snow)
	if k >= 0.5:
		return _of_snow(Plants.PLANTS[p][2], snow)
	return just_sown(p, t) if k < 0.15 else _of_snow("sprout_%s_%s" % [Art.json(BOOK)["sprout"].get(p, "pair"), _earth_is(t)], snow)


## What lies in this bed once this has just gone in: the seed's small mound, or the sapling.
func just_sown(p: String, t: Vector2i) -> String:
	return _of_snow("%s_%s" % ["sapling_" + p if Plants.is_tree(p) else "seed", _earth_is(t)], _snowy(t))


func _earth_is(t: Vector2i) -> String:
	return "wet" if farm.wetness(farm.beds[t]) > 0 else "dry"


func _snowy(t: Vector2i) -> bool:
	return Snow.depth(farm.map_at(t), float(t.x) + 0.5, float(t.y) + 0.5) > 0.0


func size_of(t: Vector2i) -> Vector2:
	var its := piece(name_of(t))
	return its.get("size", Vector2(20, 20))


## The name tools.gd knows this tree or stump by: one of the land's own with the same picture, whose felling it has.
func thing_name(b: Dictionary) -> String:
	var row: Array = Plants.TREES[b["p"]]
	var which: int = int(b["v"]) % row[1].size()
	if int(b["up"]) == 2:
		return row[2][which] if row[4].begins_with("stump") else row[4]
	for n: String in Painted.piece_of:
		if n.begins_with(row[3]) and Painted.piece_of[n] == row[1][which]:
			return n
	return row[3] + "0" if row[3].ends_with("_") else row[3]


# --- What stands in a bed -------------------------------------------------------------------------------------------------------

## Something about this tile is not as it was: it and the eight round it are looked at again.
func changed(t: Vector2i) -> void:
	for k in 9:
		var o := t + Vector2i(k % 3 - 1, k / 3 - 1)
		if farm.beds.has(o):
			_show(o)
	if not farm.beds.has(t) and shown.has(t):
		if shown[t]["node"] != null:
			shown[t]["node"].queue_free()
		shown.erase(t)
	soil.queue_redraw()


func _show(t: Vector2i) -> void:
	var b: Dictionary = farm.beds[t]
	if not shown.has(t):
		shown[t] = {"node": null, "name": "", "wet": -1, "lights": _corners(t), "over": _hangs_over(t)}
	var its: Dictionary = shown[t]
	its["wet"] = farm.wetness(b)
	var name := name_of(t)
	if name == its["name"]:
		return
	var had: bool = its["node"] != null
	if had:
		its["node"].queue_free()
	its["name"] = name
	its["node"] = null if name == "" else _stand(t, name)
	if its["node"] != null and had and int(b["up"]) != 2:
		var n: Sprite2D = its["node"]
		n.scale = Vector2(PX * 1.06, PX * 0.8)
		n.create_tween().tween_property(n, "scale", Vector2(PX, PX), POP)
	soil.queue_redraw()


func _stand(t: Vector2i, name: String) -> Sprite2D:
	var b: Dictionary = farm.beds[t]
	var its := piece(name)
	if its.is_empty():
		return null
	var flip: bool = int(b["v"]) >= 2
	var n := Sprite2D.new()
	_dress(n, its, its["tex"], flip)
	n.position = farm.foot(t) - Vector2(0, SORT)
	n.scale = Vector2(PX, PX)
	n.set_meta("snow", name.ends_with(SNOWY))
	n.set_meta("piece", name)
	n.set_meta("bed", t)
	if its["leaves"] != null:
		var l := Sprite2D.new()
		_dress(l, its, its["leaves"], flip)
		n.add_child(l)
	if int(b["up"]) > 0:
		_grass_over(n, t, name, its, flip)
	elif its["low"].size() == 2 and int(its["low"][1]) > int(its["low"][0]):
		_lip(n, its, "wet" if farm.wetness(b) > 0 else "dry", _snowy(t), flip)
	rows.add_child(n)
	_tint(n, shown[t]["lights"] if shown.has(t) else [Color.WHITE])
	return n


static func _dress(s: Sprite2D, its: Dictionary, tex: Texture2D, flip: bool) -> void:
	s.texture = tex
	s.centered = false
	s.flip_h = flip
	s.offset = Vector2(-(its["size"].x - 1.0 - its["at"].x if flip else its["at"].x), -its["at"].y + SORT / PX)


## The earth over a plant's foot: the lip nearest its own width there.
func _lip(n: Sprite2D, its: Dictionary, wet: String, snow: bool, flip: bool) -> void:
	var from := int(its["low"][0])
	var to := int(its["low"][1])
	var wide := to - from + 4
	var best := 14
	for w in Art.json(BOOK).get("lips", [14]):
		if absi(int(w) - wide) < absi(best - wide):
			best = int(w)
	var lip := piece(_of_snow("lip_%d_%s" % [best, wet], snow))
	if lip.is_empty():
		return
	var mid: float = float(from + to + 1) * 0.5 - its["at"].x
	var s := Sprite2D.new()
	s.texture = lip["tex"]
	s.centered = false
	s.offset = Vector2(roundf(-mid if flip else mid) - lip["at"].x, -lip["at"].y + SORT / PX)
	n.add_child(s)


## The ground's own green over a trunk's foot, as over every tree's (painted_land.gd `feet_for`; the forest's is cut ready).
func _grass_over(n: Sprite2D, t: Vector2i, name: String, its: Dictionary, flip: bool) -> void:
	var its_land = farm.land_at(t)
	if its_land != null and its_land.get("looks") != null:
		var book: Dictionary = its_land.looks.book.get(name, {})
		var feet: Array = book.get("feet", {}).get(its_land.looks._soil_under(farm.foot(t) / TILE), [])
		if not feet.is_empty():
			var s := Sprite2D.new()
			s.name = "Feet"
			s.texture = _cut("forest/feet.png", feet)
			s.centered = false
			s.flip_h = flip
			s.offset = Vector2(-(its["size"].x - 1.0 - its["at"].x if flip else its["at"].x), float(feet[4]) - its["at"].y + SORT / PX)
			n.add_child(s)
		return
	if not Painted.ON or Painted.pieces.is_empty():
		return
	var img: Image = its["tex"].get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if flip:
		img.flip_x()
	var foot := Vector2i(int(its["size"].x - 1.0 - its["at"].x if flip else its["at"].x), int(its["at"].y))
	GrownFoot.over(n, Painted.feet_for(img, foot, (t.x * 7 + t.y * 13) & 0xffff, _snowy(t), farm.map_at(t), farm.foot(t) / PX), Vector2(0, SORT / PX), 1.0)


## What was put in is not seen until the hand has set it down (put_move.gd).
func hide_for(t: Vector2i, wait: float) -> void:
	if wait > 0.0 and shown.has(t) and shown[t]["node"] != null:
		var n: Sprite2D = shown[t]["node"]
		n.visible = false
		n.create_tween().tween_callback(n.set_visible.bind(true)).set_delay(wait)


## The picture of the tree or stump on this tile (tools.gd shakes it), or null.
func sprite(t: Vector2i) -> Sprite2D:
	return shown[t]["node"] if shown.has(t) else null


## A tree that has been struck stands as it was again (tools.gd `_unpose`).
func dress_again(n: Sprite2D) -> void:
	var its := piece(str(n.get_meta("piece")))
	_dress(n, its, its["tex"], n.flip_h)
	n.scale = Vector2(PX, PX)
	n.skew = 0.0


## An oak comes down off its stump, away from whoever felled it, as the forest's do. [where its crown lies, how long it takes].
func topple(t: Vector2i, from: Vector2) -> Array:
	var stood := sprite(t)
	var foot: Vector2 = farm.foot(t)
	if stood == null:
		return [foot, 0.0]
	var way := 1.0 if foot.x >= from.x else -1.0
	var tree := Node2D.new()
	tree.position = foot
	var pic: Sprite2D = stood.duplicate()
	for c in pic.get_children():
		if c.name.begins_with("Feet"):
			c.queue_free()
	pic.position = Vector2(0, -SORT)
	pic.scale = Vector2(PX, PX)
	pic.skew = 0.0
	tree.add_child(pic)
	farm.world.add_child(tree)
	var tw := tree.create_tween()
	var took := 0.0
	for step in TOPPLE:
		tw.tween_callback(tree.set_rotation.bind(float(step[1]) * way))
		tw.tween_interval(float(step[0]))
		took += float(step[0])
	tw.tween_property(tree, "modulate:a", 0.0, 0.7)
	tw.tween_callback(tree.queue_free)
	return [foot + Vector2(way * size_of(t).y * PX * 0.62, -10.0), took]


# --- Every frame ---------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_frame += 1
	for m in frames:
		m.queue_redraw()
	if shown.is_empty():
		return
	var all: Array = shown.keys()
	for n in range(_frame % SLICE, all.size(), SLICE):
		if farm.beds.has(all[n]) and (farm.wetness(farm.beds[all[n]]) != shown[all[n]]["wet"] or name_of(all[n]) != shown[all[n]]["name"]):
			changed(all[n])
	var see := _view()
	for n in range(_frame % LIGHT_SLICE, all.size(), LIGHT_SLICE):
		var t: Vector2i = all[n]
		if see.has_point(Vector2(t) * TILE):
			var now := _corners(t)
			if now != shown[t]["lights"]:
				shown[t]["lights"] = now
				soil.queue_redraw()
				if shown[t]["node"] != null:
					_tint(shown[t]["node"], now)
	if see.get_center().distance_to(_at) > ROUND * 0.7:
		soil.queue_redraw()
	_thin(delta)


func _view() -> Rect2:
	var rig = farm.land.rig
	return rig.view_rect() if rig != null and rig.is_inside_tree() else Rect2(-1e7, -1e7, 2e7, 2e7)


## A tree goes thin while somebody stands behind it, as the land's own do (land_view.gd).
func _thin(delta: float) -> void:
	for t in farm.solid:
		var n := sprite(t)
		if n == null or int(farm.beds[t]["up"]) != 1:
			continue
		var r := Rect2(n.position + n.offset * PX, n.texture.get_size() * PX).grow(-6.0)
		var hid: bool = farm.players.any(func(p): return is_instance_valid(p) and r.has_point(p.global_position) and p.global_position.y < farm.foot(t).y - SORT - 6.0)
		n.modulate.a = move_toward(n.modulate.a, THIN if hid else 1.0, delta * 4.0)


## The land's light at a tile's four corners: top left, top right, bottom right, bottom left.
func _corners(t: Vector2i) -> Array:
	return [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)].map(func(c): return _light(Vector2(t + c) * TILE))


func _light(at: Vector2) -> Color:
	var its = farm.land_at(farm.tile_of(at))
	if its == null or its.has_method("light_at"):
		return its.light_at(at) if LandLight.on and its != null else Color.WHITE
	var k: float = 1.0 - 0.3 * its.looks.shade_at(at / TILE)       # (the forest: under its trees)
	return Color(k, k, k)


static func _tint(n: Sprite2D, lights: Array) -> void:
	var c := Color(0, 0, 0, 0)
	for l in lights:
		c += l / float(lights.size())
	n.self_modulate = Color(c.r, c.g, c.b)
	for one in n.get_children():
		if one is Sprite2D:
			one.self_modulate = n.self_modulate


# --- The earth -----------------------------------------------------------------------------------------------------------------------

func _draw_soil(ci: CanvasItem) -> void:
	var see := _view()
	_at = see.get_center()
	see = see.grow(ROUND)
	var over: Array = []
	for t: Vector2i in shown:
		if not see.has_point(Vector2(t) * TILE):
			continue
		var at := Vector2(t) * TILE
		if not farm.earth(t):
			_shadow(ci, t)
			continue
		var tex := _earth_at(t)
		var cols: Array = shown[t]["lights"]
		if tex != null:
			ci.draw_polygon(PackedVector2Array([at, at + Vector2(TILE, 0), at + Vector2(TILE, TILE), at + Vector2(0, TILE)]), PackedColorArray(cols),
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), tex)
		_draw_left(ci, t)
		over.append(t)
	for t in over:
		for q in shown[t]["over"]:
			if not farm.map_at(t).is_picked(q["x"], q["y"]):
				_draw_over(ci, t, q)


## What the last plant picked here has left lying on the earth.
func _draw_left(ci: CanvasItem, t: Vector2i) -> void:
	var plant: String = farm.remembers(farm.beds[t])
	var its := piece("left_%s_%s_%d" % [plant, "wet" if int(shown[t]["wet"]) > 0 else "dry", posmod(t.x * 7 + t.y * 3, 2)]) if plant != "" else {}
	if its.is_empty():
		return
	var c := Color(0, 0, 0, 0)
	for l in shown[t]["lights"]:
		c += l * 0.25
	ci.draw_texture_rect(its["tex"], Rect2(Vector2(t) * TILE + farm.FOOT - its["at"] * PX, its["size"] * PX), false, Color(c.r, c.g, c.b))


## A tree's and a stump's shadow on the grass.
func _shadow(ci: CanvasItem, t: Vector2i) -> void:
	var half := Vector2(clampf(size_of(t).x * 0.16, 9.0, 34.0), clampf(size_of(t).x * 0.05, 4.0, 11.0))
	var at: Vector2 = farm.foot(t) - Vector2(0, 2)
	for y in range(int(-half.y / PX), int(half.y / PX) + 1):
		var w := half.x * sqrt(maxf(0.0, 1.0 - pow(float(y) * PX / half.y, 2.0)))
		ci.draw_rect(Rect2(at + Vector2(-w, float(y) * PX).snapped(Vector2(PX, PX)), Vector2(w * 2.0, PX)), Color(0.03, 0.03, 0.05, 0.26))


## Which of the three grounds a bed lies in.
func ground_of(t: Vector2i) -> String:
	var its = farm.map_at(t)
	if "grounds" in its:
		return "forest" if its.ground(t.x, t.y) != its.MOOR else "moor"
	return "snow" if _snowy(t) else "moor"


## The picture of this tile's earth, made of its four quarters.
func _earth_at(t: Vector2i) -> Texture2D:
	var its: Dictionary = shown[t]
	var ground := ground_of(t)
	var states: Array = []
	for k in 4:
		var d := Vector2i(1 if k % 2 == 1 else -1, 1 if k > 1 else -1)
		states.append(_state(t, d, farm.earth))
	if int(its["wet"]) > 0:
		for k in 4:
			var d := Vector2i(1 if k % 2 == 1 else -1, 1 if k > 1 else -1)
			states.append(_state(t, d, func(o): return not farm.earth(o) or farm.wetness(farm.beds[o]) > 0))
	var key := [ground, posmod(t.x, 2), posmod(t.y, 2), its["wet"], states]
	if not _earths.has(key):
		_earths[key] = _made(key)
	return _earths[key]


## A quarter's state by the neighbour on its side, the one above or below, and the one between them.
static func _state(t: Vector2i, d: Vector2i, is_in: Callable) -> int:
	var h: bool = is_in.call(t + Vector2i(d.x, 0))
	var v: bool = is_in.call(t + Vector2i(0, d.y))
	if h and v:
		return 4 if is_in.call(t + d) else 3
	return 2 if v else 1 if h else 0


static func _made(key: Array) -> Texture2D:
	var out := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	var wet := int(key[3])
	for k in 4:
		var q := Vector2i(k % 2, k / 2)
		var from := func(state: int) -> Rect2i: return Rect2i(state * 80 + int(key[1]) * 40 + q.x * 20, int(key[2]) * 40 + q.y * 20, 20, 20)
		var r: Rect2i = from.call(int(key[4][k]))
		out.blit_rect(_strip(key[0], "dry"), r, q * 20)
		if wet == 0:
			continue
		var damp := _strip(key[0], "damp")
		var soaked := _strip(key[0], "wet")
		var lies := _strip("wet", "")
		var w: Rect2i = from.call(int(key[4][4 + k]))
		for y in 20:
			for x in 20:
				var v := roundi(lies.get_pixel(w.position.x + x, w.position.y + y).r8)
				if v == 0 or wet == 1 and v < 2:
					continue
				var c := (soaked if v == 2 and wet == 2 else damp).get_pixel(r.position.x + x, r.position.y + y)
				if c.a > 0.0:
					out.set_pixel(q.x * 20 + x, q.y * 20 + y, c)
	return ImageTexture.create_from_image(out)


static func _strip(ground: String, how: String) -> Image:
	var name := "earth_" + ground + ("_" + how if how != "" else "")
	if not _sheets.has(name):
		var img: Image = Art.image("res://art/farm/%s.png" % name)
		if how != "" and img.get_format() != Image.FORMAT_RGBA8:
			img = img.duplicate()
			img.convert(Image.FORMAT_RGBA8)
		_sheets[name] = img
	return _sheets[name]


# --- The wild plants round about ---------------------------------------------------------------------------------------------------------

## The land's painted plants that hang over this tile though they stand beside it: [{name, at (their foot, picture pixels of the
## world), flip, x, y (their foot in the map's pixels)}]. Asked once a bed: where they grow never changes.
func _hangs_over(t: Vector2i) -> Array:
	var out: Array = []
	var m: LandMap = farm.map_at(t)
	if "grounds" in m or not Painted.ON or Painted.pieces.is_empty():
		return out                    # (the forest's stand by themselves)
	for k in 20:
		var o := t + Vector2i(k % 5 - 2, k / 5)
		for q in Painted.drift(m, o.x, o.y):
			_hang(out, t, str(q["n"]), Vector2(q["px"], q["py"]), q["f"], int(q["x"]), int(q["y"]))
		for cl in LandGrow.flower_clumps(m, o.x, o.y):
			_hang(out, t, "flower_" + LandGrow.flower_of(str(cl[2])), (Vector2(cl[0], cl[1]) * Painted.UP).round(), false, int(cl[0]), int(cl[1]))
	var c := Vector2i((Vector2(t) / LandMap.CHUNK).floor())
	for k in 9:
		for pl in m.plants_in(c.x + k % 3 - 1, c.y + k / 3 - 1):
			if str(pl["n"]).begins_with("heath_"):
				var hh := Painted._h(int(pl["x"]), int(pl["y"]), 3)
				_hang(out, t, "heather_a" if hh % 2 == 0 else "heather_b", (Vector2(pl["x"], pl["y"]) * Painted.UP).round(), (hh >> 1) % 2 == 1, int(pl["x"]), int(pl["y"]))
		for th in m.things_in(c.x + k % 3 - 1, c.y + k / 3 - 1):
			if Painted.painted_in.has(str(th["n"])):
				_hang(out, t, str(Painted.piece_of.get(str(th["n"]), "")), (Vector2(th["x"], th["y"]) * Painted.UP).round(), bool(th.get("f", false)), int(th["x"]), int(th["y"]))
	return out


func _hang(out: Array, t: Vector2i, name: String, at: Vector2, flip: bool, x: int, y: int) -> void:
	var stands := Vector2i(x >> 4, y >> 4)
	if Painted.VARIED.has(name) or stands == t:
		return
	if Snow.snowy_px(farm.map_at(t), Vector2(x, y)):
		name += SNOWY
	var its := piece(name) if Painted.pieces.has(name) else {}
	if its.is_empty():
		return
	var left: float = its["size"].x - 1.0 - its["at"].x if flip else its["at"].x
	var r := Rect2(at - Vector2(left, its["at"].y), its["size"])
	if r.intersects(Rect2(Vector2(t) * 40.0, Vector2(40, 40))):
		out.append({"name": name, "r": r, "flip": flip, "x": x, "y": y})


## The part of a wild plant that lies over tile t, as the land has it painted.
func _draw_over(ci: CanvasItem, t: Vector2i, q: Dictionary) -> void:
	var r: Rect2 = q["r"]
	var part := r.intersection(Rect2(Vector2(t) * 40.0, Vector2(40, 40)))
	var tex: AtlasTexture = piece(q["name"])["tex"]
	var from := part.position - r.position
	if q["flip"]:
		from.x = r.size.x - from.x - part.size.x
	var c := Color(0, 0, 0, 0)
	for l in shown[t]["lights"]:
		c += l * 0.25
	var to := Rect2(part.position * PX, part.size * PX)
	if q["flip"]:
		to.size.x = -to.size.x
	ci.draw_texture_rect_region(tex.atlas, to, Rect2(tex.region.position + from, part.size), Color(c.r, c.g, c.b))


# --- The frame on the tile it will work ------------------------------------------------------------------------------------------------------

func _draw_marks(ci: CanvasItem, much: float) -> void:
	for m in farm.marks:
		if m.is_empty():
			continue
		var r := Rect2(Vector2(m[0]) * TILE, Vector2(TILE, TILE))
		if int(m[1]) == 1:
			var sows: bool = Plants.is_seed(m[2]) and farm.beds.has(m[0]) and farm.beds[m[0]]["p"] == ""
			if not sows:
				ci.draw_rect(r, Color(CREAM, 0.13 * much))
			elif much >= 1.0:
				_to_come(ci, m[0], Plants.of_seed(m[2]))
			_frame_in(ci, r, Color(CREAM, 0.9 * much), 1.0)
			continue
		_frame_in(ci, r, Color(CREAM, 0.38 * much), 0.3)
		if int(m[1]) < 0:
			var mid := r.get_center()
			for k in range(-4, 5):
				for way in [1.0, -1.0]:
					ci.draw_rect(Rect2(mid + Vector2(float(k), float(k) * way) * PX * 1.5 - Vector2(PX, PX), Vector2(PX, PX) * 2.0), Color(CREAM, 0.42 * much))


## What a press would leave in this bed, on the ground and under everybody: the seed's small mound, or the sapling, faint.
func _to_come(ci: CanvasItem, t: Vector2i, p: String) -> void:
	var its := piece(just_sown(p, t))
	if not its.is_empty():
		ci.draw_texture_rect(its["tex"], Rect2(farm.foot(t) - its["at"] * PX, its["size"] * PX), false, Color(1, 1, 1, TREE_TO_COME if Plants.is_tree(p) else 1.0))


## A frame round a tile; `whole` under 1: only so much of each side, from the corners.
static func _frame_in(ci: CanvasItem, r: Rect2, col: Color, whole: float) -> void:
	var w := PX * 2.0
	var side := (r.size.x if whole >= 1.0 else r.size.x * whole)
	for x in [0.0, r.size.x - w]:
		for y in [0.0, r.size.y - side] if whole < 1.0 else [0.0]:
			ci.draw_rect(Rect2(r.position + Vector2(x, y), Vector2(w, side)), col)
	for y in [0.0, r.size.y - w]:
		for x in [w, r.size.x - side] if whole < 1.0 else [w]:
			ci.draw_rect(Rect2(r.position + Vector2(x, y), Vector2(side - w if whole < 1.0 else r.size.x - w * 2.0, w)), col)
