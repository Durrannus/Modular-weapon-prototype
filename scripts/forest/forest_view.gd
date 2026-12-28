extends Node2D
## Hollowoak Forest on the screen. The ground is one picture worked out by shaders/forest_ground.gdshader from a few small
## pictures of the land, a pixel to a tile, made here; so a forest needs no painting before it can be walked. What stands on
## it (forest_looks.gd says what and where) is made round the camera, a chunk at a time.
##
## A big tree's crown lets somebody behind it be seen: its leaves go thin over whoever stands there (the art thread's rule).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Things := preload("res://scripts/forest/forest_things.gd")
const Art := preload("res://scripts/art.gd")

const TILE := 32.0
const CHUNK := ForestMap.CHUNK
const AHEAD := Rect2(-330, -260, 660, 760)     # how much farther than the screen things are stood (a tall tree's foot is far below its crown)
const A_FRAME := 3                              # chunks stood in one frame, once the screen is full
const GROUNDS := ["moss_a", "moss_b", "moss_c", "litter_a", "litter_b", "fern", "bog", "bog_water", "thorn", "singed", "scorched", "track",
	"#painted/grass_a", "#painted/dug_floor", "top_forest", "top_iron", "top_coal", "#painted/top_grey_joined"]
const FACES := ["face_forest", "face_iron_full", "face_coal_full", "#painted/face_grey"]
const THIN := 0.24                              # the leaves over somebody behind them ...
const THIN_WOOD := 0.5                          # ... and a trunk or a wall over them
const TALL := 90                                # picture pixels: what is lower hides nobody
const THIN_IN := 0.15                           # ... this quickly (seconds), and back
const THIN_OUT := 0.30
const DARK := 0.16                              # how much darker people are in the deepest shade

var map: ForestMap
var world: Node2D
var rig
var players: Array = []
var looks: Looks
var things: Things
var ground: Polygon2D
var chunks := {}                                # chunk -> {node, tall: [[a sprite somebody can be behind, "leaves" or "rect", the thing it is part of]]}


func _ready() -> void:
	z_index = -10
	looks = Looks.new(map)
	things = Things.new(map, looks)
	ground = Polygon2D.new()
	var box := Rect2(Vector2(map.region.position) * TILE, Vector2(map.region.size) * TILE)
	ground.polygon = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	ground.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var white := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGB8))
	ground.texture = white
	ground.material = _material()
	add_child(ground)
	stand_round(1 << 30)


func _material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/forest_ground.gdshader")
	m.set_shader_parameter("tiles", Vector2(map.region.size))
	for name: String in looks.fields:
		m.set_shader_parameter(name, ImageTexture.create_from_image(looks.fields[name]))
	m.set_shader_parameter("ores", ImageTexture.create_from_image(looks.fields["stone"]))       # (read softly, for the veins)
	m.set_shader_parameter("ground", _array(GROUNDS))
	m.set_shader_parameter("face", _array(FACES))
	m.set_shader_parameter("noise", Art.texture("forest/ground/noise.png"))
	return m


func _array(names: Array) -> Texture2DArray:
	var all: Array[Image] = []
	for n: String in names:
		var img: Image = Art.image("res://art/" + ("highlands/" + n.substr(1) if n.begins_with("#") else "forest/ground/" + n) + ".png")
		img = img.duplicate()
		img.convert(Image.FORMAT_RGB8)
		all.append(img)
	var out := Texture2DArray.new()
	out.create_from_images(all)
	return out


func _process(delta: float) -> void:
	stand_round(A_FRAME)
	_thin_crowns(delta)
	for p in players:
		if is_instance_valid(p):
			var k := 1.0 - DARK * looks.shade_at(p.global_position / TILE)
			p.modulate = Color(k, k, k)


## Stands the chunks the camera is near, at most `most` of them that were not there, and takes down the far ones.
func stand_round(most: int) -> void:
	var see: Rect2 = rig.view_rect() if rig != null and rig.is_inside_tree() else Rect2(map.spawn * TILE - Vector2(512, 288), Vector2(1024, 576))
	see = Rect2(see.position + AHEAD.position, see.size + AHEAD.size)
	var side := TILE * CHUNK
	var want := {}
	for cy in range(floori(see.position.y / side), floori(see.end.y / side) + 1):
		for cx in range(floori(see.position.x / side), floori(see.end.x / side) + 1):
			want[Vector2i(cx, cy)] = true
	for c: Vector2i in chunks.keys():
		if not want.has(c):
			chunks[c]["node"].queue_free()
			chunks.erase(c)
	for c: Vector2i in want:
		if most <= 0:
			break
		if not chunks.has(c):
			chunks[c] = _stand(c)
			most -= 1


## The squad has been put down somewhere else (the map's click): what stands there is stood at once.
func jumped() -> void:
	stand_round(1 << 30)


func _stand(c: Vector2i) -> Dictionary:
	var node := Node2D.new()
	node.y_sort_enabled = true
	var tall: Array = []
	for s: Node2D in looks.things_in(c).map(looks.stand) + things.chunks.get(c, []).map(things.stand):
		node.add_child(s)
		if s.has_node("Leaves"):
			tall.append([s.get_node("Leaves"), "leaves", s])
		if s.has_node("Body") and looks.book[s.get_meta("piece")]["rect"][3] > TALL:
			tall.append([s.get_node("Body"), "rect", s])
	world.add_child(node)
	return {"node": node, "tall": tall}


## What stands over somebody behind it goes thin.
func _thin_crowns(delta: float) -> void:
	for c in chunks.values():
		for part in c["tall"]:
			var over: Sprite2D = part[0]
			var foot: Vector2 = (part[2] as Node2D).global_position
			var to := 1.0
			for p in players:
				if is_instance_valid(p) and p.global_position.y < foot.y and looks.hides(part[2], part[1], p.global_position + Vector2(0, -22)):
					to = THIN if part[1] == "leaves" else THIN_WOOD
			over.modulate.a = move_toward(over.modulate.a, to, delta * (1.0 - THIN) / (THIN_IN if to < 1.0 else THIN_OUT))
