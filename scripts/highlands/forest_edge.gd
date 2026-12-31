extends Node
## THE FOREST SEEN COMING (Darren, 31 December 2026: "Make all these new systems intuitive"). What of Hollowoak Forest reaches out
## along the ways to it, so that somebody who never heard of it follows it there without a word: oaks over the gap where a way
## leaves the Highlands, fallen leaves on the ground and in the air, ferns; and the nearer the forest the more of all of it,
## and the deeper the shade. On top of that the fall of rock before a forest that is still being made: it stirs, and sheds
## stones and dust, until it gives way (biomes.gd).
##
## Looks only: it stops nobody, hides nothing (a crown goes thin over somebody), holds nothing to use, and is not saved. The trees
## stand on top of the rock, where nobody walks. Where what is goes by the world's number. Pictures: art/forest/edge.png
## (tools/new_art/cut_edge.py). How much and where are Claude's.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const SHEET := "forest/edge.png"
const TILE := 32.0
const BESIDE := 9                     # tiles to each side of a way's line that are looked at
const MOUTH := 14.0                   # tiles from where a way begins that say so
const BASE := 0.12                    # how much there is of it all along a way (1: at the forest's edge) ...
const MOUTH_MOST := 0.55              # ... and where the way begins
const REACH := 85.0                   # tiles from the forest over which it grows from the one to the other
const TREES_APART := [4.0, 15.0]      # tiles from tree to tree, at the forest and where there is least of it
const INTO := 24                      # tiles of the forest's own first ground, the moor's, that it goes on over
const MOUND_IN := 20.0                # world units that the green round a tree's foot lies nearer the way than the tree
const CROWN_UP := 6                   # tiles over a tree's foot that its crown takes
const OAKS := ["oak_a", "oak_b", "oak_c"]
const LOW := ["holly", "hazel"]
const SMALL := ["fern_b", "fern_a", "mush_a", "fern_b", "fern_tall", "mush_b"]
const DRIFTS := 6
const FEW := 3                        # handfuls of leaves, where there is no room for a drift
const SMALLEST := 4                   # ... the narrowest of them
const AWAY := 260.0                   # world units outside the screen at which things are stood
const THIN := 0.4
const LEAVES := 18                    # in the air on one screen, at the forest's edge
const LEAF_COLS := ["b5622e", "8f4a26", "c98a3e", "7d6a2c"]
const Z := {"mound": -8, "drift": -7, "shade": -6}

var game
var pieces := {}                      # every one: {piece, at (world units), flip, kind, open (where its light is asked), much}
var open := {}                        # the open tiles along the ways -> how much of the forest there is, 0 to 1
var _book: Dictionary
var _shape                            # whose ground is whose (world_shape.gd)
var _up := {}                         # those on the screen -> their sprites
var _air: Node2D
var _clock := 0.0
var _turn := 0
var _look: Image
var _count := 0
var _stood: Array = []                # the tiles its trees stand on
var _last := ""                       # the tree stood last: no two alike side by side


## `ways`: biomes.gd's, each {line: [Vector2]} from the forest's edge to the Highlands' ground.
func setup(game_, ways: Array, shape) -> void:
	game = game_
	_shape = shape
	_book = Art.json("forest/edge.json")["pieces"]
	var fresh := {}
	for w in ways:
		_along(w["line"], fresh)
	_lay(fresh, game.map.things, ways.map(func(w): return w["line"][-2]), true)
	_air = Node2D.new()
	_air.name = "Leaves"
	_air.z_index = 30
	_air.set_meta("land", "leaves")          # (it takes the light by itself)
	_air.draw.connect(_draw_air)
	game.world.add_child(_air)


## The forest is there: the same goes on over its first ground, which is moor like the Highlands', to where its own woods begin.
func came(ways: Array, its: LandMap) -> void:
	var fresh := {}
	for k in pieces.keys():                    # (one whose crown would hide the ground that was rock till now)
		if pieces.has(k) and pieces[k]["kind"] == "tree" and not _stands(Vector2i((pieces[k]["at"] / TILE).floor())):
			_gone(k)
	for w in ways:
		var gate: Vector2i = Vector2i(w["line"][0])
		for y in range(gate.y - INTO, gate.y + INTO + 1):
			for x in range(gate.x - INTO, gate.x + INTO + 1):
				var t := Vector2i(x, y)
				var far := Vector2(t - gate).length()
				if far < INTO and its.owns(x, y) and game.map.walkable(x, y) and its.thick[LandMap.key(x, y)] == 0 and its.ground(x, y) == its.MOOR and not open.has(t):
					fresh[t] = lerpf(0.65, 1.0, smoothstep(INTO, INTO * 0.5, far))
	_lay(fresh, its.things, [])


## Everything on these tiles and on the rock beside them; `before`: no tree on the forest's side (rock now, but its own ground will be there).
func _lay(fresh: Dictionary, things: Array, mouths: Array, before := false) -> void:
	open.merge(fresh, true)
	_grow(fresh, things)
	_trees(fresh, mouths, before)


## How much of the forest there is on each tile a way's walker can stand on.
func _along(line: Array, fresh: Dictionary) -> void:
	var from := 0.0
	var long := 0.0
	for i in range(1, line.size()):
		long += (line[i] as Vector2).distance_to(line[i - 1])
	for i in range(1, line.size()):
		var a: Vector2 = line[i - 1]
		var b: Vector2 = line[i]
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(BESIDE)
		for y in range(floori(box.position.y), ceili(box.end.y)):
			for x in range(floori(box.position.x), ceili(box.end.x)):
				var t := Vector2i(x, y)
				var at := Vector2(t) + Vector2(0.5, 0.5)
				var on := Geometry2D.get_closest_point_to_segment(at, a, b)
				if at.distance_to(on) > BESIDE or _shape.owner_of(x, y) != _shape.NOBODY or not game.map.walkable(x, y):
					continue
				var d := from + on.distance_to(a)
				var much := maxf(lerpf(1.0, BASE, smoothstep(0.0, 1.0, d / minf(REACH, long * 0.8))), MOUTH_MOST * (1.0 - (long - d) / MOUTH))
				fresh[t] = maxf(fresh.get(t, 0.0), much)
		from += b.distance_to(a)


## A number of its own for each tile and question, 0 to 1.
func _chance(t: Vector2i, salt: int) -> float:
	return float(posmod(hash([t.x, t.y, game.map.seed_value, salt]), 65536)) / 65536.0


func _one(piece: String, at: Vector2, kind: String, lit: Vector2) -> void:
	var t := Vector2i((at / TILE).floor())
	_count += 1
	pieces[_count] = {"piece": piece, "at": at.floor(), "flip": _chance(t, 1) < 0.5, "kind": kind, "open": lit}


## Leaves and what is small on the ground.
func _grow(fresh: Dictionary, things: Array) -> void:
	var full := {}
	for s in things:
		full[LandMap.tile_at(s["x"], s["y"])] = true
	for c in game.loot.chests:
		full[c["plan"].get("tile", LandMap.NOWHERE)] = true
	for t: Vector2i in fresh:
		var much: float = open[t]
		var at := (Vector2(t) + Vector2(_chance(t, 2), _chance(t, 3))) * TILE
		if _chance(t, 4) < much * 0.3 + 0.015:
			# (A wide one only where there is room for it: leaves never lie up a face of rock.)
			var room: bool = range(-2, 3).all(func(u): return range(-1, 2).all(func(v): return open.has(t + Vector2i(u, v))))
			if room or range(-1, 2).all(func(u): return open.has(t + Vector2i(u, 0)) and open.has(t + Vector2i(u, -1))):
				_one("drift_%d" % (int(_chance(t, 5) * DRIFTS) if room else SMALLEST), at, "drift", at)
			else:
				_one("few_%d" % int(_chance(t, 5) * FEW), (Vector2(t) + Vector2(0.5, 0.6)) * TILE, "drift", at)
		if full.has(t) or game.map.kind(t.x, t.y) in [LandMap.PATH, LandMap.FLOOR]:
			continue
		if much > BASE + 0.05 and _chance(t, 7) < much * 0.13:
			_one(SMALL[int(_chance(t, 8) * SMALL.size())], at, "small", at)


## Trees on top of the rock beside the ways, each right at a way's side, where the green round its foot runs down to the way's own: never
## over a face of rock, where it would stand on a green island in the dark. A crown may hang over a way's side, never over ground behind it.
func _trees(fresh: Dictionary, mouths: Array, before: bool) -> void:
	var could: Array = []
	var seen := {}
	for t: Vector2i in fresh:
		for side: int in [-1, 1]:
			var at := t + Vector2i(side * 2, 0)
			var straight := func(v): return game.map.walkable(t.x, t.y + v) and game.map.is_rock(t.x + side, t.y + v)
			if not straight.call(0) or not (straight.call(-1) or straight.call(1)):
				continue
			if not (before and _shape.owner_of(at.x, at.y) != _shape.NOBODY) and not seen.has(at) and _stands(at):
				could.append([_chance(at, 9), at, t])
			seen[at] = true
	could.sort_custom(func(a, b): return a[0] < b[0])
	for mouth: Vector2 in mouths:              # (one on each side of where a way begins, before all others)
		for side: float in [-1.0, 1.0]:
			var by := could.filter(func(c): return Vector2(c[1]).distance_to(mouth) < MOUTH and (c[1].x - mouth.x) * side > 1.0)
			by.sort_custom(func(a, b): return Vector2(a[1]).distance_to(mouth) < Vector2(b[1]).distance_to(mouth))
			if not by.is_empty():
				_tree(by[0], OAKS)
	for c in could:
		var much: float = open[c[2]]
		var apart := lerpf(TREES_APART[1], TREES_APART[0], much)
		if _stood.all(func(s): return Vector2(s - c[1]).length() > apart):
			_tree(c, OAKS if _chance(c[1], 10) < 0.7 else LOW)


func _tree(c: Array, of: Array) -> void:
	_stood.append(c[1])
	var at := (Vector2(c[1]) + Vector2(0.5, 0.9)) * TILE
	var lit := (Vector2(c[2]) + Vector2(0.5, 0.5)) * TILE
	var k := int(_chance(c[1], 11) * of.size())
	_one(of[k if of[k] != _last else (k + 1) % of.size()], at, "tree", lit)
	_last = pieces[_count]["piece"]
	_one("mound", at - Vector2(signf(at.x - lit.x) * MOUND_IN, 6), "mound", lit)
	if open[c[2]] > 0.4:
		_one("shade", lit - Vector2(0, 10), "shade", lit)


## Rock to stand on, and no open ground or chest behind it that its crown would hide.
func _stands(at: Vector2i) -> bool:
	for v in range(-1, 3):
		for u in range(-1, 2):
			if not game.map.is_rock(at.x + u, at.y + v):
				return false
	for v in range(2, CROWN_UP + 1):
		for u in [-2, 0, 2]:
			if not game.map.is_rock(at.x + u, at.y - v):
				return false
	return true


# --- On the screen ----------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	_turn += 1
	var view: Rect2 = game.rig.view_rect()
	if _turn % 8 == 1:
		_stand_round(view.grow(AWAY))
	for k in _up:
		var s: Sprite2D = _up[k]
		if (k + _turn) % 8 == 0:
			_light(s, pieces[k])
		if pieces[k]["kind"] == "tree":
			var over: bool = game.players.any(func(p): return is_instance_valid(p) and _hides(s, pieces[k], p.global_position + Vector2(0, -20)))
			s.modulate.a = move_toward(s.modulate.a, THIN if over else 1.0, delta * 3.0)
	_air.queue_redraw()


func _stand_round(near: Rect2) -> void:
	for k in _up.keys():
		if not near.has_point(pieces[k]["at"]):
			_up[k].queue_free()
			_up.erase(k)
	for k in pieces:
		if not _up.has(k) and near.has_point(pieces[k]["at"]):
			_up[k] = _sprite(pieces[k])


func _sprite(e: Dictionary) -> Sprite2D:
	var b: Dictionary = _book[e["piece"]]
	var s := Sprite2D.new()
	s.texture = Art.texture(SHEET)
	s.region_enabled = true
	s.region_rect = Rect2(b["rect"][0], b["rect"][1], b["rect"][2], b["rect"][3])
	s.centered = false
	s.offset = -Vector2(b["foot"][0], b["foot"][1])
	s.scale = Vector2(-Art.NEW_PX if e["flip"] else Art.NEW_PX, Art.NEW_PX)
	s.position = e["at"]
	s.z_index = Z.get(e["kind"], 0)
	if e["kind"] == "mound":
		s.material = _rim(e, b)
	s.set_meta("land", "edge")               # (lit from here: the rock a tree stands on is dark)
	_light(s, e)
	game.world.add_child(s)
	return s


## A mound's material: it lies on the rock's top and runs out over the open ground right beside it, never over a face.
func _rim(e: Dictionary, b: Dictionary) -> ShaderMaterial:
	var tiles := Vector2i((Vector2(b["rect"][2], b["rect"][3]) * Art.NEW_PX / TILE).ceil())
	var from: Vector2 = e["at"] / TILE - Vector2(tiles) * 0.5
	var img := Image.create(tiles.x, tiles.y, false, Image.FORMAT_R8)
	for y in tiles.y:
		for x in tiles.x:
			var t := Vector2i((from + Vector2(x, y) + Vector2(0.5, 0.5)).floor())
			var beside: bool = game.map.walkable(t.x, t.y) and [-1, 1].any(func(u): return _top(t + Vector2i(u, 0)))
			img.set_pixel(x, y, Color(0.6, 0.6, 0.6) if beside else Color.WHITE if _top(t) else Color.BLACK)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/forest_mound.gdshader")
	var sheet: Vector2 = Art.texture(SHEET).get_size()
	m.set_shader_parameter("rim", ImageTexture.create_from_image(img))
	m.set_shader_parameter("box", Vector4(b["rect"][0] / sheet.x, b["rect"][1] / sheet.y, b["rect"][2] / sheet.x, b["rect"][3] / sheet.y))
	m.set_shader_parameter("size", Vector2(b["rect"][2], b["rect"][3]))
	m.set_shader_parameter("turned", e["flip"])
	return m


## Rock seen from above, not a face of it.
func _top(t: Vector2i) -> bool:
	return range(0, 3).all(func(v): return game.map.is_rock(t.x, t.y + v))


func _light(s: Sprite2D, e: Dictionary) -> void:
	if e["kind"] == "shade":
		return
	var c: Color = game.land.light_at(e["open"])
	s.self_modulate = Color(c.r, c.g, c.b)


## Is this place behind what is drawn of a tree?
func _hides(s: Sprite2D, e: Dictionary, where: Vector2) -> bool:
	if where.y > e["at"].y or absf(where.x - e["at"].x) > 200.0:
		return false
	if _look == null:
		_look = Art.image(Art.ART_DIR + SHEET)
	var q: Vector2 = (where - s.position) / s.scale - s.offset
	return Rect2(Vector2.ZERO, s.region_rect.size).has_point(q) and _look.get_pixelv(Vector2i(s.region_rect.position + q)).a > 0.5


## Leaves on the wind, out of the forest.
func _draw_air() -> void:
	var view: Rect2 = game.rig.view_rect().grow(24.0)
	var mid := Vector2i((view.get_center() / TILE).floor())
	var much := 0.0
	for off: Vector2i in [Vector2i.ZERO, Vector2i(7, 0), Vector2i(-7, 0), Vector2i(0, 5), Vector2i(0, -5)]:
		much = maxf(much, open.get(mid + off, 0.0))
	for i in ceili(LEAVES * much) if much > 0.0 else 0:
		var pace := 0.7 + 0.6 * _chance(Vector2i(i, 0), 20)
		var turn := _clock * (1.6 + pace) + i * 2.4
		var at := Vector2(_chance(Vector2i(i, 1), 20), _chance(Vector2i(i, 2), 20)) * 4000.0 + Vector2(11.0, 26.0) * pace * _clock + Vector2(sin(turn) * 9.0, sin(turn * 2.0) * 2.0)
		at = (at - view.position).posmodv(view.size) + view.position
		if not open.has(Vector2i((at / TILE).floor())):
			continue
		var c := Color(LEAF_COLS[i % LEAF_COLS.size()])
		c *= game.land.light_at(at)
		var flat := absf(cos(turn))
		var px := Art.NEW_PX
		_air.draw_rect(Rect2((at / px).round() * px, Vector2(3.0 if flat > 0.4 else 2.0, 2.0 if flat > 0.4 else 3.0) * px), Color(c.r, c.g, c.b))


# --- What changes -----------------------------------------------------------------------------------------------------------------

## A tile has been dug: a tree that stood on it, or at its edge, goes, and the ground at its foot with it.
func dug(tile: Vector2i) -> void:
	for k in pieces.keys():
		if pieces.has(k) and pieces[k]["kind"] == "tree" and (pieces[k]["at"] / TILE).distance_to(Vector2(tile) + Vector2(0.5, 0.5)) < 1.8:
			_gone(k)


func _gone(tree: int) -> void:
	for k in [tree, tree + 1]:                 # (its mound comes right after it: `_tree`)
		if _up.has(k):
			var s: Sprite2D = _up[k]
			var tw := s.create_tween()
			tw.tween_property(s, "modulate:a", 0.0, 0.5)
			tw.tween_callback(s.queue_free)
			_up.erase(k)
		pieces.erase(k)


func _exit_tree() -> void:
	for s in _up.values():
		if is_instance_valid(s):
			s.queue_free()
	if is_instance_valid(_air):
		_air.queue_free()
