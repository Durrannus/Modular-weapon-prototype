extends Node2D
## Hollowoak Forest on the screen. The ground is one picture worked out by shaders/forest_ground.gdshader from a few small
## pictures of the land, a pixel to a tile, made here; so a forest needs no painting before it can be walked. What stands on
## it (forest_looks.gd says what and where) is made round the camera, a chunk at a time.
##
## A big tree's crown lets somebody behind it be seen: its leaves go thin over whoever stands there (the art thread's rule).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Things := preload("res://scripts/forest/forest_things.gd")
const Ready := preload("res://scripts/forest/forest_ready.gd")
const Trees := preload("res://scripts/forest/forest_trees.gd")
const Art := preload("res://scripts/art.gd")

const UNIT := Art.NEW_PX                         # world units to a picture's pixel
const TILE := 32.0
const CHUNK := ForestMap.CHUNK
const AHEAD := Rect2(-330, -260, 660, 760)     # how much farther than the screen things are stood (a tall tree's foot is far below its crown)
const A_FRAME := 1                              # chunks stood in a frame, once the screen is full
const THIN := 0.24                              # the leaves over somebody behind them ...
const THIN_WOOD := 0.5                          # ... and a trunk or a wall over them
const THIN_LOG := 0.0                           # ... and the great log over whoever is inside it: its far side and a low near rim are pieces of their own, and stay
const TALL := 90                                # picture pixels: what is lower hides nobody
const THIN_IN := 0.15                           # ... this quickly (seconds), and back
const THIN_OUT := 0.30
const SEAM := 13.0                              # rows at its near side over which its picture gives way to the Highlands', where it is part of a world
const RIM := 4.0                                # tiles from its other edges in over which it goes dark ...
const RIM_OUT := 40.0                           # ... and as far out all is dark: no crown stands out over nothing
const RIM_UP := [2.0, 9.0]                      # tiles before its near edge: where the dark of its sides starts to thin out, and where it is gone
const RIM_SIDE := 6.0                           # (at its sides less: the Highlands may lie beside it, forest_side.gd CLEAR)
const BLACK := Color("000001")                  # (as the Highlands' deep rock is once their light has been over it)
const DARK := 0.16                              # how much darker people are in the deepest shade

var map: ForestMap
var world: Node2D
var solid                                       # what stops you (the Highlands' land_solid.gd): told when the land changes
var rig
var players: Array = []
var light                                       # the Highlands' view, where it is part of a world: every light and the time of day come from there (land_view.gd `invite`)
var made: Ready                                  # its pictures, where somebody got them ready beforehand (highlands/biomes.gd)
var looks: Looks
var things: Things
var ground: Polygon2D
var _known := {}                                # chunk -> what grows there (forest_looks.gd `things_in`), once it is worked out
var _asked := {}                                # the chunks the thread is at, and ...
var _task := -1                                 # ... its number (-1: none)
var chunks := {}                                # chunk -> {node, (in a world: at, sprite: its ground, things: what stands on it, for the light,) tall: [[a sprite somebody can be behind, "leaves" or "rect", the thing it is part of]]}


func _ready() -> void:
	z_index = -10
	if made == null:
		made = Ready.new()
		made.work(map)
		while not made.step():
			pass
	looks = made.looks
	things = made.things
	ground = Polygon2D.new()
	var box := Rect2(Vector2(map.region.position) * TILE, Vector2(map.region.size) * TILE)
	ground.polygon = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	ground.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var white := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGB8))
	ground.texture = white
	made.material.set_shader_parameter("land", Vector2(map.region.size))
	if light != null:
		made.material.set_shader_parameter("parted", true)
		made.material.set_shader_parameter("corner", Vector2(map.region.position) * 40.0)
	if map.joined:
		var px := map.region.position * 40
		made.material.set_shader_parameter("laid_from", Vector2(posmod(px.x, 512), posmod(px.y, 512)))
		made.material.set_shader_parameter("seam", SEAM)
		made.material.set_shader_parameter("below", map.below)
		made.material.set_shader_parameter("black", Vector3(BLACK.r, BLACK.g, BLACK.b))
		add_child(_rim(box))
	ground.material = made.material
	ground.visible = light == null       # (in a world it is drawn a chunk at a time, with the light that lies there: `_ground`)
	add_child(ground)
	stand_round(1 << 30)


## Its other three sides go off into the dark, trees and all, so that nobody sees where the land ends. (Toward its near edge the
## dark thins out over some rows, above the last crowns: one of its ways in may lie near a side.)
func _rim(box: Rect2) -> Node2D:
	var n := Node2D.new()
	n.z_index = 20                    # (over the trees: this view lies 10 under the world)
	n.draw.connect(func() -> void:
		var up := -TILE if map.below else TILE
		var edge := box.position.y if map.below else box.end.y
		var round_it := func(out: float) -> Array:      # (down one side, along the far end and up the other, so many tiles out)
			var far := box.end.y + out * TILE if map.below else box.position.y - out * TILE
			var l := box.position.x - minf(out, RIM_SIDE) * TILE
			var r := box.end.x + minf(out, RIM_SIDE) * TILE
			return [Vector2(l, edge + RIM_UP[1] * up), Vector2(l, edge + RIM_UP[0] * up), Vector2(l, far), Vector2(r, far), Vector2(r, edge + RIM_UP[0] * up), Vector2(r, edge + RIM_UP[1] * up)]
		var lines: Array = [round_it.call(-RIM), round_it.call(0.0), round_it.call(RIM_OUT)]
		var much := [0.0, 1.0, 1.0]                      # (how dark on each of the three lines, but for their two ends)
		for side in 2:
			for k in 5:
				var four := [[side, k], [side, k + 1], [side + 1, k + 1], [side + 1, k]]
				var of := four.map(func(q): return 0.0 if q[1] in [0, 5] else much[q[0]])
				if of.max() <= 0.0:
					continue
				n.draw_polygon(four.map(func(q): return lines[q[0]][q[1]]), of.map(func(v): return Color(BLACK, v))))
	return n


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	looks.let_go()


func _process(delta: float) -> void:
	stand_round(A_FRAME)
	if chunks.is_empty():
		return                    # (nobody is near: in a world of more than this forest that is most of the time)
	_thin_crowns(delta)
	for p in players:
		if is_instance_valid(p) and map.region.has_point(Vector2i((p.global_position / TILE).floor())):
			var k := 1.0 - DARK * looks.shade_at(p.global_position / TILE)
			p.modulate = Color(k, k, k)


## Stands the chunks the camera is near, at most `most` of them that were not there, and takes down the far ones. What grows
## in a chunk takes longer to work out than a frame can spare, so a thread does it, before the chunk is wanted; only one that
## is on the screen already is not waited for.
func stand_round(most: int) -> void:
	var see: Rect2 = rig.view_rect() if rig != null and rig.is_inside_tree() else Rect2(map.spawn * TILE - Vector2(512, 288), Vector2(1024, 576))
	var far := Rect2(see.position + AHEAD.position, see.size + AHEAD.size)
	var want := _chunks_of(far)
	for c: Vector2i in chunks.keys():
		if not want.has(c):
			chunks[c]["node"].queue_free()
			if light != null:
				light.let_go(c)
				chunks[c]["sprite"].queue_free()
			chunks.erase(c)
	_take()
	var now := _chunks_of(see)
	for c: Vector2i in want:
		if most <= 0:
			break
		if not chunks.has(c) and (_known.has(c) or now.has(c) or most > A_FRAME):
			chunks[c] = _stand(c)
			most -= 1
	_ask(_chunks_of(far.grow(TILE * CHUNK)))


func _chunks_of(see: Rect2) -> Dictionary:
	var side := TILE * CHUNK
	var out := {}
	see = see.intersection(Rect2(Vector2(map.region.position) * TILE, Vector2(map.region.size) * TILE))
	for cy in range(floori(see.position.y / side), ceili(see.end.y / side)) if see.has_area() else []:
		for cx in range(floori(see.position.x / side), ceili(see.end.x / side)):
			out[Vector2i(cx, cy)] = true
	return out


## The thread is asked for what grows in the chunks that are not known yet, all of them at one go.
func _ask(want: Dictionary) -> void:
	if _task >= 0:
		return
	for c: Vector2i in want:
		if not _known.has(c):
			_asked[c] = []
	if not _asked.is_empty():
		_task = WorkerThreadPool.add_task(_work_out.bind(looks, _asked))


static func _work_out(looks_: Looks, asked: Dictionary) -> void:
	for c: Vector2i in asked:
		(asked[c] as Array).assign(looks_.things_in(c))


func _take() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_known.merge(_asked)
	_asked = {}


## The squad has been put down somewhere else (the map's click): what stands there is stood at once.
func jumped() -> void:
	stand_round(1 << 30)


func _stand(c: Vector2i) -> Dictionary:
	var node := Node2D.new()
	node.y_sort_enabled = true
	var out := {"node": node, "tall": [], "at": c, "things": []}
	if not _known.has(c):
		_known[c] = looks.things_in(c)
	for t in _known[c]:
		_add(out, looks.stand(t))
	for t in things.chunks.get(c, []):
		_add(out, _thing(t))
	for t in map.things_in(c.x, c.y):
		_add(out, stand_thing(t))
	for n in node.get_children() if not map.tilled.is_empty() else []:
		_on_bed(n)
	world.add_child(node)
	if light != null:
		out["sprite"] = _ground(c)
		light.invite(out)
	return out


## The ground of one chunk, which takes the light's numbers (the pictures it is made of are the same for all).
func _ground(c: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ground.texture
	s.centered = false
	s.scale = Vector2(TILE * CHUNK, TILE * CHUNK)
	s.position = Vector2(c) * TILE * CHUNK
	s.material = made.material.duplicate()
	add_child(s)
	return s


## A tile has been hoed, or is grass again (farm.gd): what grows wild on it is gone, or there again.
func on_bed(tile: Vector2i) -> void:
	for n: Node2D in _chunk_of(Vector2(tile) * TILE).get("node", self).get_children():
		if Vector2i((n.position / TILE).floor()) == tile:
			_on_bed(n)


func _on_bed(n: Node2D) -> void:
	if not n.has_meta("of") or n.get_meta("of").has("item"):
		n.visible = not map.tilled.has(Vector2i((n.position / TILE).floor()))


func _add(to: Dictionary, s: Node2D) -> void:
	to["node"].add_child(s)
	to["things"].append(s)
	if to.has("light"):
		light._tint_thing(s)
	if s.has_node("Leaves"):
		to["tall"].append([s.get_node("Leaves"), "leaves", s])
	if s.has_node("Body") and looks.book[s.get_meta("piece")]["rect"][3] > TALL and not looks.book[s.get_meta("piece")].get("flat", false):
		to["tall"].append([s.get_node("Body"), "rect", s])


func _drop(from: Dictionary, s: Node2D) -> void:
	from["tall"] = from["tall"].filter(func(p): return p[2] != s)
	from["things"].erase(s)
	s.queue_free()


## Something of the map's own `stood`, or a chest: it knows its entry, by which it is found again.
func _thing(t: Dictionary) -> Node2D:
	var n := things.stand(t)
	n.set_meta("of", t)
	return n


## A tree an axe can fell, or its stump (forest_trees.gd): one of the map's `things`.
func stand_thing(t: Dictionary) -> Node2D:
	var n := looks.stand({"name": Trees.PIECES[t["n"]], "at": Vector2(t["x"], t["y"]) * Art.PIXEL, "flip": t["f"]})
	n.set_meta("of", t)
	return n


# --- What changes while it is walked in (tools.gd and forest_finds.gd say so) --------------------------------------------

func _chunk_of(at: Vector2) -> Dictionary:
	return chunks.get(Vector2i((at / (TILE * CHUNK)).floor()), {})


## The node of one of the map's things or entries (null: that ground is not on the screen).
func _node_in(c: Dictionary, of: Dictionary) -> Node2D:
	for n: Node2D in c["node"].get_children() if not c.is_empty() else []:
		if n.has_meta("of") and is_same(n.get_meta("of"), of) and not n.is_queued_for_deletion():
			return n
	return null


func sprite_of(t: Dictionary) -> Node2D:
	return _node_in(_chunk_of(Vector2(t["x"], t["y"]) * Art.PIXEL), t)


func node_of(entry: Dictionary) -> Node2D:
	return _node_in(_chunk_of(entry["at"] * TILE), entry)


## An entry looks different now: another piece stands where it stood.
func restand(entry: Dictionary) -> void:
	var c := _chunk_of(entry["at"] * TILE)
	var was := _node_in(c, entry)
	if was != null:
		_drop(c, was)
		_add(c, _thing(entry))
		on_bed(Vector2i(entry["at"].floor()))


## Trees of the map's have come or gone round this foot (the map's pixels): only they are stood or taken down.
func things_changed(foot: Vector2) -> void:
	var at := Vector2i((foot * Art.PIXEL / (TILE * CHUNK)).floor())
	solid.changed(ForestMap.chunk_key(at.x, at.y))
	if not chunks.has(at):
		return
	var now: Array = map.things_in(at.x, at.y)
	for n: Node2D in chunks[at]["node"].get_children():
		if n.has_meta("of") and n.get_meta("of").has("n") and not now.any(func(t): return is_same(t, n.get_meta("of"))):
			_drop(chunks[at], n)
	for t in now:
		if _node_in(chunks[at], t) == null:
			_add(chunks[at], stand_thing(t))


## A tile lets people through, or stops them, as it did not before.
func changed(tile: Vector2i, _soon := false) -> void:
	if light != null:
		light.changed(tile)
		return
	for y in [-1, 1]:
		for x in [-1, 1]:
			var c := (Vector2(tile + Vector2i(x, y)) / CHUNK).floor()
			solid.changed(ForestMap.chunk_key(int(c.x), int(c.y)))


## Rock has been dug out here: the ground shows it in the same frame.
func dug_now(tile: Vector2i) -> void:
	dug([tile])


func dug(tiles: Array) -> void:
	for name in looks.dug(tiles):
		(made.fields[name] as ImageTexture).update(looks.fields[name])


## Something stands where nothing did (a peg in a room that was shut in the rock).
func stand_new(entry: Dictionary) -> void:
	var c := _chunk_of(entry["at"] * TILE)
	if not c.is_empty():
		_add(c, _thing(entry))


## What stands over somebody behind it goes thin.
func _thin_crowns(delta: float) -> void:
	for c in chunks.values():
		for part in c["tall"]:
			var over: Sprite2D = part[0]
			var foot: Vector2 = (part[2] as Node2D).global_position
			var to := 1.0
			for p in players:
				if is_instance_valid(p) and p.global_position.y < foot.y and looks.hides(part[2], part[1], p.global_position + Vector2(0, -22)):
					to = THIN if part[1] == "leaves" else THIN_LOG if part[2].get_meta("piece") == "log_great" else THIN_WOOD
			over.modulate.a = move_toward(over.modulate.a, to, delta * (1.0 - THIN) / (THIN_IN if to < 1.0 else THIN_OUT))
