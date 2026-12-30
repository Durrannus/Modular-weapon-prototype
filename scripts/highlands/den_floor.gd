extends Node2D
## What lies on the floor of one place in the Hound Den's maze (den_rooms.gd makes one for each): a picture as wide as the
## biggest place, cut by shaders/den_floor.gdshader to the ground there is, right up to the rock, breaking up raggedly over
## SPILL tiles of each tunnel that opens into it. It is lit at the corners of its tiles by the land's own light
## (land_view.gd `light_at`), so it goes dark where the floor under it does. Each chunk's part of it shows only once the
## land's own picture and light are up there, so nobody ever sees it lie in the open or in daylight.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const SHADER := preload("res://shaders/den_floor.gdshader")

const PX := Art.NEW_PX
const TILE := 32.0
const ART := 40                      # the pictures' pixels to a tile
const FINE := 2                      # the shape's pixels to a tile
const SPILL := 2.6                   # how far it reaches out into a tunnel (tiles)
const ROUND := 1.7                   # (see _round)
const ROUND_ABOUT := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
const AT_ONCE := 10                  # corners whose light is looked at again each frame, while somebody could see it


## As much of it as lies on one chunk of the land.
class Part extends Node2D:
	var key := 0
	var up := false                  # (its chunk's picture and light are there)
	var corners := PackedInt32Array()    # those of the tiles in it
	var order := PackedInt32Array()
	var of
	var stops: Texture2D             # (what the light is stopped by there, as its chunk has it now)
	var by_hand := false             # somebody carries a light
	func _draw() -> void:
		if not order.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, of._points, of._light)


var land                             # land_view.gd, or null
var moor := Callable()               # is this tile open ground that is no floor (Callable(tile) -> bool)? None of it lies there
var box := Rect2i()                  # the tiles it covers
var parts: Array = []
var _light := PackedColorArray()     # by corner, row by row
var _next := 0
var _points := PackedVector2Array()


## `tiles`: the place's. `mid`: where the picture's middle lies (tiles). `open`: is this tile floor (Callable(tile) -> bool).
## `inside`: it keeps inside its tiles, with a ragged edge there (the ice).
func setup(picture: String, tiles: Array, mid: Vector2, open: Callable, inside := false) -> void:
	var tex := Art.texture(picture)
	if tex == null or tiles.is_empty():
		return
	var cover := _cover(tiles, open, inside)
	box = Rect2i(tiles[0], Vector2i.ONE)
	for t: Vector2i in cover:
		box = box.merge(Rect2i(t, Vector2i.ONE))
	box = box.grow(1)
	var size := Vector2i(tex.get_size())
	var from := (mid * ART).floor() - (Vector2(size) * 0.5).floor()          # its top left, in its own pixels on the land
	position = Vector2(box.position) * TILE
	z_index = -9
	var shape := _shape(cover, open, from, size, inside)
	var by := {}
	var w := box.size.x + 1
	for y in box.size.y + 1:
		for x in w:
			_points.append(Vector2(x, y) * TILE)
	for y in box.size.y:
		for x in box.size.x:
			var t := box.position + Vector2i(x, y)
			if not _by(cover, t):
				continue
			var c := Vector2i(floori(float(t.x) / LandMap.CHUNK), floori(float(t.y) / LandMap.CHUNK))
			if not by.has(c):
				by[c] = PackedInt32Array()
			var i := y * w + x
			by[c].append_array([i, i + 1, i + w, i + 1, i + w + 1, i + w])
	_light.resize(_points.size())
	_light.fill(Color(0.3, 0.3, 0.44, 0.0))
	for c: Vector2i in by:
		var p := Part.new()
		p.of = self
		p.key = LandMap.chunk_key(c.x, c.y)
		p.order = by[c]
		var own := {}
		for i in p.order:
			own[i] = true
		p.corners = PackedInt32Array(own.keys())
		p.visible = false
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("pic", tex)
		m.set_shader_parameter("size", Vector2(size))
		m.set_shader_parameter("shape", shape)
		m.set_shader_parameter("from", from - Vector2(box.position) * ART)
		m.set_shader_parameter("chunk", Vector2(c * LandMap.CHUNK - box.position) * ART)
		m.set_shader_parameter("origin", Vector2(c * LandMap.CHUNK) * 16.0)
		p.material = m
		add_child(p)
		parts.append(p)


## Is this tile covered, or one beside it?
static func _by(cover: Dictionary, t: Vector2i) -> bool:
	for j in range(-1, 2):
		for i in range(-1, 2):
			if cover.has(t + Vector2i(i, j)):
				return true
	return false


## How much of it there is on each tile: 1 all over the place itself, less and less out into the tunnels.
static func _cover(tiles: Array, open: Callable, inside: bool) -> Dictionary:
	var out := {}
	for t: Vector2i in tiles:
		out[t] = 1.0
	if inside:
		return out
	var edge := tiles.duplicate()
	for step in ceili(SPILL):
		var next: Array = []
		for t: Vector2i in edge:
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if not out.has(t + d) and open.call(t + d):
					out[t + d] = 1.0 - (float(step) + 0.5) / SPILL
					next.append(t + d)
		edge = next
	return out


## The place as a small picture laid over the whole of the floor's: how much of it there is, and how far from rock.
func _shape(cover: Dictionary, open: Callable, from: Vector2, size: Vector2i, inside: bool) -> ImageTexture:
	var w := size.x * FINE / ART
	var h := size.y * FINE / ART
	var raw := PackedByteArray()
	raw.resize(w * h * 2)
	var rock := {}
	for t: Vector2i in cover:
		for j in range(-1, 2):
			for i in range(-1, 2):
				var n := t + Vector2i(i, j)
				if not rock.has(n):
					rock[n] = not cover.has(n) and not open.call(n)
	for y in h:
		for x in w:
			var at := (from + (Vector2(x, y) + Vector2(0.5, 0.5)) * float(ART) / FINE) / ART        # (in tiles)
			var t := Vector2i(at.floor())
			var much: float = cover.get(t, 0.0)
			var far := 1.0
			if inside:
				much = _round(cover, at)
			elif rock.get(t, false):
				# (what of the rock's tile is ground after all belongs to the tile beside it)
				for d: Vector2i in ROUND_ABOUT:
					much = maxf(much, cover.get(t + d, 0.0))
				if much > 0.0 and _is_moor(cover, at):
					much = 0.0
				far = 0.0
			elif much > 0.0:
				far = _off_rock(rock, at)
			raw[(y * w + x) * 2] = int(much * 255.0)
			raw[(y * w + x) * 2 + 1] = int(clampf(far, 0.0, 1.0) * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RG8, raw))


## What of the rock between a place and the moor outside is ground belongs to the moor where that is the nearer of the two.
func _is_moor(cover: Dictionary, at: Vector2) -> bool:
	var t := Vector2i(at.floor())
	var inside := INF
	var outside := INF
	for d: Vector2i in ROUND_ABOUT:
		var off := at.distance_to(at.clamp(Vector2(t + d), Vector2(t + d) + Vector2.ONE))
		if cover.has(t + d):
			inside = minf(inside, off)
		elif moor.is_valid() and moor.call(t + d):
			outside = minf(outside, off)
	return outside < inside


## How far this spot is from the rock beside its tile (tiles; 1 with none there).
static func _off_rock(rock: Dictionary, at: Vector2) -> float:
	var t := Vector2i(at.floor())
	var far := 1.0
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if rock.get(t + d, false):
			far = minf(far, ((at - (Vector2(t) + Vector2(0.5, 0.5))) * Vector2(-d)).dot(Vector2.ONE) + 0.5)
	return far


## How much of a square `ROUND` tiles wide round this place is covered: half of it along a straight side, less at a corner,
## so that what keeps inside its tiles has a round edge and not theirs.
static func _round(cover: Dictionary, at: Vector2) -> float:
	var square := Rect2(at - Vector2(ROUND, ROUND) * 0.5, Vector2(ROUND, ROUND))
	var sum := 0.0
	for y in range(floori(square.position.y), floori(square.end.y) + 1):
		for x in range(floori(square.position.x), floori(square.end.x) + 1):
			if cover.has(Vector2i(x, y)):
				sum += square.intersection(Rect2(x, y, 1, 1)).get_area()
	return sum / square.get_area()


## Looks at the light again, a few corners at a time, while somebody could see it (`seen`); and which pictures the land
## shows: a part whose chunk has just come up has all its light looked at before it is shown.
func look(seen: bool) -> void:
	if land == null or _points.is_empty():
		return
	var changed := false
	for p: Part in parts:
		var c: Dictionary = land.chunks.get(p.key, {})
		var up: bool = c.get("sprite") != null and c.has("light")
		if up:
			var tex = c["sprite"].texture if c.get("painted", false) else null
			if tex != p.material.get_shader_parameter("land") or not p.up:
				p.material.set_shader_parameter("land", tex)
				p.material.set_shader_parameter("painted", tex != null)
		if up:
			# (The lights people carry fall on it as on the land under it.)
			var land_mat: ShaderMaterial = c["sprite"].material
			if land_mat != null and p.stops != land_mat.get_shader_parameter("tiles"):
				p.stops = land_mat.get_shader_parameter("tiles")
				p.material.set_shader_parameter("tiles", p.stops)
			if not LandLight.carried.is_empty() or p.by_hand:
				p.by_hand = not LandLight.carried.is_empty()
				land.hand_to(p.material)
		if up != p.up:
			p.up = up
			p.visible = up
			if up:
				for i in p.corners:
					_look_at(i)
				changed = true
	if seen:
		for k in mini(AT_ONCE, _points.size()):
			changed = _look_at(_next) or changed
			_next = (_next + 1) % _points.size()
	if changed:
		for p: Part in parts:
			p.queue_redraw()


## The land's light at corner `i`, as whichever chunk beside it gives it that is up (with none it keeps what it had).
## Did it change?
func _look_at(i: int) -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(-1, 0), Vector2(0, -1), Vector2(-1, -1)]:
		var at := position + _points[i] + d
		var c := Vector2i((at / (LandMap.CHUNK * TILE)).floor())
		if (land.chunks.get(LandMap.chunk_key(c.x, c.y), {}) as Dictionary).has("light"):
			var col: Color = land.light_at(at, false)      # (what people carry is the shader's own)
			col.a = land.lamp_at(at)              # (how much of a torch's or a lantern's own warm light: the shader paints it in)
			if col.is_equal_approx(_light[i]):
				return false
			_light[i] = col
			return true
	return false
