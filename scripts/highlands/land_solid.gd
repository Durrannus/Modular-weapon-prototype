extends Node
## WHAT STOPS YOU ON THE LAND: the boxes of the rock, the water and the things that stand on it (trees, boulders, the
## stations), for the chunks round every player. Taken out of land_view.gd for online play (version 153).
##
## The view makes a chunk's picture when this computer's CAMERA comes near, a frame at a time, and it used to make the
## chunk's boxes with it. Two computers playing together look at different places at different speeds, so a hound that
## ran past one player's screen met a rock on one computer and not on the other. Here the boxes are made in the game's
## tick, round where the PLAYERS stand, in one fixed order: the same on every computer, whatever each one shows.
##
## `tick()` is called first thing every tick (highlands.gd). A tile dug or built on in one tick stops you or lets you by
## from the start of the next.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Art := preload("res://scripts/art.gd")

const MAP_UNIT := Art.PIXEL             # world units per pixel of the map's own (16 to a tile)
const TILE := 16.0 * MAP_UNIT
const CHUNK := LandMap.CHUNK * TILE
const GIVE := 4.0                       # how far rock and water stand back from open ground (world units)
const LAYER := 4                        # (the walls' layer: players and enemies are stopped by it, arrows and lines of sight ask it)
const NEAR := Vector2(320, 320)         # the ground this far round a player has its boxes the moment they are there, however they came
const AHEAD := 1.0                      # chunks past the edge of a screen's width round a player (as the pictures: land_view.gd AHEAD)
const KEEP := 2                         # chunks past those before they are let go
const A_TICK := 2                       # chunks made in one tick, past the near ones

var map: LandMap
var players: Array = []
var bodies := {}                        # chunk key -> {at: Vector2i, rid: the body, boxes: [Rect2(middle, size)]}
var _due := {}                          # chunk key -> true: the land changed there
var _shapes := {}                       # a box's size -> its shape: most are alike, and one shape serves every body
var _space: RID


func setup(map_: LandMap, players_: Array, space: RID) -> void:
	map = map_
	players = players_
	_space = space


func _exit_tree() -> void:
	for key in bodies:
		PhysicsServer2D.free_rid(bodies[key]["rid"])
	bodies.clear()
	for size in _shapes:
		PhysicsServer2D.free_rid(_shapes[size])
	_shapes.clear()


## The land changed in chunk `key` (land_view.gd `changed`, `things_changed`): its boxes are made again.
func changed(key: int) -> void:
	_due[key] = true


## Every chunk the players want, made now (the start of a game, and the tests').
func settle() -> void:
	tick(1 << 30)


func tick(most := A_TICK) -> void:
	if map == null or players.is_empty():
		return
	var again := _due.keys()
	_due.clear()
	again.sort()
	for key in again:
		if bodies.has(key):
			_make(bodies[key]["at"])
	# Round each player in turn: the near ground at once, the rest a few a tick.
	var keep: Array = []
	var want: Array = []
	for p in players:
		if not is_instance_valid(p):
			continue
		var at: Vector2 = p.global_position
		for c in chunks_in(Rect2(at - NEAR, NEAR * 2.0)):
			if not bodies.has(LandMap.chunk_key(c.x, c.y)):
				_make(c)
		var view := Rect2(at - CameraRig.VIEW * 0.5, CameraRig.VIEW).grow(CHUNK * AHEAD)
		want.append_array(chunks_in(view))
		keep.append(view.grow(CHUNK * float(KEEP)))
	var n := 0
	for c in want:
		if n >= most:
			break
		if not bodies.has(LandMap.chunk_key(c.x, c.y)):
			_make(c)
			n += 1
	for key in bodies.keys():
		var box := Rect2(Vector2(bodies[key]["at"]) * CHUNK, Vector2(CHUNK, CHUNK))
		var kept := false
		for r in keep:
			if (r as Rect2).intersects(box):
				kept = true
		if not kept:
			_free(key)


static func chunks_in(r: Rect2) -> Array:
	var out: Array = []
	for cy in range(floori(r.position.y / CHUNK), floori(r.end.y / CHUNK) + 1):
		for cx in range(floori(r.position.x / CHUNK), floori(r.end.x / CHUNK) + 1):
			out.append(Vector2i(cx, cy))
	return out


func _free(key: int) -> void:
	if bodies.has(key):
		PhysicsServer2D.free_rid(bodies[key]["rid"])
		bodies.erase(key)


## A box for every run of rock or water that has open ground beside it. (Rock deep inside a hill needs none.) Where a
## box has open ground at a side, that side stands back by GIVE: somebody is as wide as a tile, and a tunnel dug one
## tile wide must be wide enough to walk. Then the things that stop you.
## Boxes that are as they were are left alone.
func _make(at: Vector2i) -> void:
	var key := LandMap.chunk_key(at.x, at.y)
	var boxes := boxes_of(at)
	if bodies.has(key):
		if bodies[key]["boxes"] == boxes:
			return
		_free(key)
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_collision_layer(body, LAYER)
	PhysicsServer2D.body_set_collision_mask(body, 0)
	for b: Rect2 in boxes:
		if not _shapes.has(b.size):
			var s := PhysicsServer2D.rectangle_shape_create()
			PhysicsServer2D.shape_set_data(s, b.size * 0.5)
			_shapes[b.size] = s
		PhysicsServer2D.body_add_shape(body, _shapes[b.size], Transform2D(0.0, b.position))
	PhysicsServer2D.body_set_space(body, _space)
	bodies[key] = {"at": at, "rid": body, "boxes": boxes}


## A chunk's boxes: [Rect2(a box's MIDDLE, its size)].
func boxes_of(at: Vector2i) -> Array:
	var out: Array = []
	var x0 := at.x * LandMap.CHUNK
	var y0 := at.y * LandMap.CHUNK
	for y in range(y0, y0 + LandMap.CHUNK):
		var x := x0
		while x < x0 + LandMap.CHUNK:
			if not _edge(x, y):
				x += 1
				continue
			var from := x
			var up := map.walkable(x, y - 1)
			var down := map.walkable(x, y + 1)
			while x < x0 + LandMap.CHUNK and _edge(x, y) and map.walkable(x, y - 1) == up and map.walkable(x, y + 1) == down:
				x += 1
			var left := float(from) * TILE + (GIVE if map.walkable(from - 1, y) else 0.0)
			var right := float(x) * TILE - (GIVE if map.walkable(x, y) else 0.0)
			var top := float(y) * TILE + (GIVE if up else 0.0)
			var bottom := float(y + 1) * TILE - (GIVE if down else 0.0)
			out.append(Rect2(Vector2((left + right) * 0.5, (top + bottom) * 0.5), Vector2(right - left, bottom - top)))
	for t in map.things_in(at.x, at.y):
		var info := info_of(map, t)
		if info.has("solid") and info.has("rect"):
			var box := box_of(Vector2(float(t["x"]), float(t["y"])), info)
			out.append(Rect2(box.get_center(), box.size))
	return out


## What stops you of a thing whose foot is at `foot` (the map's pixels), in the world. ("solid_x": how far to the right of the foot its
## middle is, for a thing that is wider on one side: the better anvil's tub.)
static func box_of(foot: Vector2, info: Dictionary) -> Rect2:
	var solid: Array = info.get("solid", [0, 0])
	var size := Vector2(float(solid[0]), float(solid[1]))
	return Rect2((foot + Vector2(float(info.get("solid_x", 0.0)) - size.x * 0.5, -size.y)) * MAP_UNIT, size * MAP_UNIT)


## What the kit says of a thing where it stands: in the snow a thing with a snowy picture of its own has its own box.
static func info_of(m: LandMap, t: Dictionary) -> Dictionary:
	var name := str(t["n"])
	if Painter.snow_things.has(name) and not (Painted.ON and Painter.painted_snow.has(name)) and Painter.snowy_thing(m, t):
		return Painter.snow_things[name]
	return Painter.things.get(name, {})


func _edge(x: int, y: int) -> bool:
	if map.walkable(x, y):
		return false
	for j in range(-1, 2):
		for i in range(-1, 2):
			if map.walkable(x + i, y + j):
				return true
	return false

