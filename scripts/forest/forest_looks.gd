extends RefCounted
## What Hollowoak Forest looks like, worked out from its tiles: the small pictures the ground's shader reads (`fields`), and
## which tree, bush or thorn stands where (`things_in`), and each one as something to draw (`stand`). Nothing here changes
## the land: a tile is shut because the map says so, and this only sees to it that it LOOKS shut.
##
## Where a thing stands goes by the tile and the world's number, never by dice, so a chunk taken down and stood again is the
## same chunk. Pictures: art/forest/ (the art thread's stand-ins, cut by tools/new_art/cut_forest.py).

static var UNDER_DARK := 1.0          # how dark it gets there: 1 is as dark as the deepest shade under trees

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Cover := preload("res://scripts/forest/forest_cover.gd")
const Art := preload("res://scripts/art.gd")
const Breath := preload("res://scripts/breath.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")

const TILE := 32.0
const CHUNK := ForestMap.CHUNK
const UNIT := Art.NEW_PX
const MOST_DEEP := 4.0                 # tiles into rock or wood past which it is all the same
const WOOD_DARK := 0.7                 # how much of the deep shade lies on the ground inside close trees
const SHADE_EDGE := 6.0                # tiles over which a patch of deep shade fades out
const SHORE := 0.42                    # how far a shore wanders, as a share of a tile
const REACHES := 4                     # tiles round a dug one that look different for it
const UNDER_MOST := 8.0                # tiles into a dug way at which it is as dark as it gets
const WORN := 0.17                     # how uneven the sides of a dug way are (under the shader's EDGE)
const FOUR := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const WOOD_TINT := Color(0.60, 0.64, 0.67)

## Which tall trees grow on each ground. (What grows low between them: forest_cover.gd.)
const BIG := {
	ForestMap.OLD_WOODS: ["oak_a", "oak_b", "oak_a", "oak_c"], ForestMap.EDGE: ["oak_c", "oak_b", "oak_c"], ForestMap.FERNS: ["oak_b", "oak_c"],
	ForestMap.BOG: ["oak_c", "oak_b"], ForestMap.THORNS: ["oak_a", "oak_b"], ForestMap.HILLS: ["oak_c"], ForestMap.MOOR: ["oak_c"]}
const SOIL := {ForestMap.OLD_WOODS: "litter", ForestMap.BOG: "bog", ForestMap.THORNS: "thorn", ForestMap.FERNS: "fern"}

var map: ForestMap
var fields := {}                       # the shader's pictures by its names for them (shaders/forest_ground.gdshader)
var book: Dictionary
var _deep := PackedFloat32Array()      # how many tiles into rock or close wood each tile of the region is
var _in_rock := PackedFloat32Array()   # the same for rock alone: how far each tile is from what is not rock
var _tall := PackedByteArray()         # may a tall tree stand on the tile: 0 not asked yet, 1 no, 2 yes
const DARK_EDGE := 7.0                # tiles in from the forest's outer edges where it is darkest ...
const CROWN_UP := 7                   # ... and tiles over a tall tree's foot that its crown takes
const CROWNS := [2, 6]                # tiles from the nearest tree up to which its deep shade is whole, and at which there is none
var _near: Array[Vector2i] = []       # the tiles round one, the nearest first
var _shade := PackedFloat32Array()     # 0 to 1, how deep the shade on each tile is
var _under := {}                       # dug tile -> how many tiles it is in from the open
var _shadows := {}                     # how wide a thing is (below zero: an old tree) -> its shadow on the ground ...
var _shadow_pics := {}                 # ... and that shadow as it was drawn
var _crowns: Image
var _cover: Cover
var _one := Mutex.new()


func _init(map_: ForestMap) -> void:
	map = map_
	book = Art.json("forest/trees.json")["pieces"]
	_crowns = Art.image("res://art/forest/trees.png")
	_cover = Cover.new(self)
	_deep = _depths(false)
	_in_rock = _depths(true)
	_tall.resize(_deep.size())
	_keep_seen()
	_shade = _shades()
	_make_fields()


# --- The ground ---------------------------------------------------------------------------------------------------------

func _at(x: int, y: int) -> int:
	return (y - map.region.position.y) * map.region.size.x + x - map.region.position.x


func _make_fields() -> void:
	var w := map.region.size.x
	var h := map.region.size.y
	var a := PackedByteArray()
	var b := PackedByteArray()
	var c := PackedByteArray()
	var d := PackedByteArray()
	for bytes in [a, b, c, d]:
		bytes.resize(w * h * 4)
	var i := 0
	for y in range(map.region.position.y, map.region.end.y):
		Breath.take()
		for x in range(map.region.position.x, map.region.end.x):
			var j := ForestMap.key(x, y)
			var k := map.kinds[j]
			match map.grounds[j]:
				ForestMap.OLD_WOODS: a[i * 4] = 255
				ForestMap.FERNS: a[i * 4 + 1] = 255
				ForestMap.BOG: a[i * 4 + 2] = 255
				ForestMap.THORNS: a[i * 4 + 3] = 255
				ForestMap.MOOR: b[i * 4] = 255
			b[i * 4 + 1] = map.burn[j]
			c[i * 4] = 255 if k == ForestMap.PATH else 0
			c[i * 4 + 1] = _water(x, y, k)
			c[i * 4 + 2] = 255 if k == ForestMap.FLOOR else 0
			c[i * 4 + 3] = 255 if ForestMap.rocky(k) else 0
			d[i * 4] = 255 if ForestMap.rocky(k) else 0
			d[i * 4 + 1] = 255 if map.grounds[j] == ForestMap.MOOR else 0
			d[i * 4 + 2] = 255 if map.ores[j] == 1 else 0
			d[i * 4 + 3] = 255 if map.ores[j] == 2 else 0
			i += 1
	fields["soft_a"] = _soft(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, a), 3)
	var soft := _soft(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b), 2)
	# (The shade and the depth into rock are soft as they are.)
	for y in h:
		Breath.take()
		for x in w:
			var p := soft.get_pixel(x, y)
			p.b = _shade[y * w + x]
			p.a = _in_rock[y * w + x] / MOST_DEEP
			soft.set_pixel(x, y, p)
	fields["soft_b"] = soft
	fields["sharp"] = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, c)
	fields["stone"] = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	if map.joined:
		var s := PackedByteArray()
		s.resize(w * h)
		for k in s.size():
			s[k] = int(map.seam[k] / Shape.SEAM_MOST * 255.0)
		fields["off_them"] = Image.create_from_data(w, h, false, Image.FORMAT_R8, s)


## Rock has been dug out: these tiles are open floor, the rock round them has light on it again, and a way dug under the hill
## grows darker the farther it goes in. Returns which of the shader's pictures are others now.
func dug(tiles: Array) -> Array:
	var at := map.region.position
	var seen := {}                                # the tiles that look different now
	for t: Vector2i in tiles:
		_uneven(t)
		fields["stone"].set_pixelv(t - at, Color(0, 0, 0, 0))
		_under[t] = UNDER_MOST
		for y in range(-REACHES, REACHES + 1):
			for x in range(-REACHES, REACHES + 1):
				var o := t + Vector2i(x, y)
				if map.region.has_point(o):
					var far := maxi(absi(x), absi(y)) + 0.4 * mini(absi(x), absi(y))
					_in_rock[_at(o.x, o.y)] = minf(_in_rock[_at(o.x, o.y)], far)
					_deep[_at(o.x, o.y)] = minf(_deep[_at(o.x, o.y)], far)
					seen[o] = true
	_let_light_in(tiles.duplicate(), seen)
	for o: Vector2i in seen:
		if map.is_rock(o.x, o.y):
			_shade[_at(o.x, o.y)] = _beside(o)
		elif not _under.has(o):
			_shade[_at(o.x, o.y)] = _wooded(o)
	for o: Vector2i in seen:
		var p: Color = fields["soft_b"].get_pixelv(o - at)
		p.b = _shade[_at(o.x, o.y)]
		p.a = _in_rock[_at(o.x, o.y)] / MOST_DEEP
		fields["soft_b"].set_pixelv(o - at, p)
	return ["sharp", "stone", "soft_b"]


## The picture of a dug tile and the rock round it: not quite all or nothing, so that a dug way has no ruled sides.
func _uneven(t: Vector2i) -> void:
	for v in range(-1, 2):
		for u in range(-1, 2):
			var o := t + Vector2i(u, v)
			var p: Color = fields["sharp"].get_pixelv(o - map.region.position)
			if map.is_rock(o.x, o.y):
				p.a = 1.0 - WORN * chance(o.x, o.y, 31)
			elif u == 0 and v == 0:
				p = Color(0, 0, 1, WORN * chance(o.x, o.y, 32))
			fields["sharp"].set_pixelv(o - map.region.position, p)


## How many tiles in from the open each dug tile is, by the shortest way, and how dark it is there.
func _let_light_in(line: Array, seen: Dictionary) -> void:
	while not line.is_empty():
		var t: Vector2i = line.pop_back()
		var near := UNDER_MOST
		for d: Vector2i in FOUR:
			if not map.is_rock(t.x + d.x, t.y + d.y):
				near = minf(near, _under.get(t + d, 0.0) + 1.0)
		_shade[_at(t.x, t.y)] = UNDER_DARK * smoothstep(0.0, UNDER_MOST, minf(near, _under[t]))
		if near < _under[t]:
			_under[t] = near
			for v in range(-1, 2):
				for u in range(-1, 2):
					seen[t + Vector2i(u, v)] = true
			line.append_array(FOUR.map(func(d): return t + d).filter(func(o): return _under.has(o)))


## The light on rock is that of the brightest ground beside it.
func _beside(o: Vector2i) -> float:
	var least := 2.0
	for v in range(-1, 2):
		for u in range(-1, 2):
			if not map.is_rock(o.x + u, o.y + v):
				least = minf(least, _shade[_at(o.x + u, o.y + v)] if _under.has(o + Vector2i(u, v)) else 0.0)
	return least if least < 2.0 else 0.0


## How much of a tile is water, 0 to 255: all or nothing but at an edge, where it wanders, so that no shore runs straight.
func _water(x: int, y: int, k: int) -> int:
	var wet := k == ForestMap.WATER
	for off: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if (map.kind(x + off.x, y + off.y) == ForestMap.WATER) != wet:
			var by := (chance(x, y, 21) + chance(x >> 1, y >> 1, 22)) * 0.5 * SHORE
			return int(255.0 * (1.0 - by if wet else by))
	return 255 if wet else 0


## The picture made soft over about `n` tiles each way.
static func _soft(img: Image, n: int) -> Image:
	var size := img.get_size()
	img.resize(ceili(float(size.x) / n), ceili(float(size.y) / n), Image.INTERPOLATE_BILINEAR)
	img.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	return img


## How many tiles it is from each tile to the nearest open ground (0 on open ground), across corners too; or, for
## `rock_only`, to the nearest that is not rock.
func _depths(rock_only: bool) -> PackedFloat32Array:
	var w := map.region.size.x
	var h := map.region.size.y
	var out := PackedFloat32Array()
	out.resize(w * h)
	for y in h:
		Breath.take()
		for x in w:
			var j := ForestMap.key(x + map.region.position.x, y + map.region.position.y)
			var shut: bool = ForestMap.rocky(map.kinds[j]) or not rock_only and map.thick[j] in [ForestMap.TREES, ForestMap.BRAMBLES, ForestMap.BURNT]
			var v := MOST_DEEP if shut else 0.0
			if shut and x > 0:
				v = minf(v, out[y * w + x - 1] + 1.0)
			if shut and y > 0:
				v = minf(v, minf(out[(y - 1) * w + x] + 1.0, out[(y - 1) * w + mini(x + 1, w - 1)] + 1.4))
			out[y * w + x] = v
	for y in range(h - 1, -1, -1):
		Breath.take()
		for x in range(w - 1, -1, -1):
			var v := out[y * w + x]
			if x < w - 1:
				v = minf(v, out[y * w + x + 1] + 1.0)
			if y < h - 1:
				v = minf(v, minf(out[(y + 1) * w + x] + 1.0, out[(y + 1) * w + maxi(x - 1, 0)] + 1.4))
			out[y * w + x] = v
	return out


func _shades() -> PackedFloat32Array:
	var w := map.region.size.x
	var out := PackedFloat32Array()
	out.resize(_deep.size())
	for i in out.size():
		if i & 511 == 0:
			Breath.take()
		out[i] = _in_the_wood(i)
	for s in map.shades:
		var r: float = s["r"]
		var mid := Vector2(s["at"]) - Vector2(map.region.position)
		for y in range(maxi(int(mid.y - r), 0), mini(int(mid.y + r) + 1, map.region.size.y)):
			for x in range(maxi(int(mid.x - r), 0), mini(int(mid.x + r) + 1, w)):
				if _in_rock[y * w + x] <= 0.0:
					out[y * w + x] = maxf(out[y * w + x], _deep_shade(s, Vector2(x, y)))
	return out


## How dark close wood is, the deeper the darker (0 where there is none). `i`: which tile, in this forest's own count.
func _in_the_wood(i: int) -> float:
	var w := map.region.size.x
	var j := ForestMap.key(i % w + map.region.position.x, i / w + map.region.position.y)
	return clampf(WOOD_DARK * (0.4 + 0.6 * _deep[i] / MOST_DEEP), 0.0, 1.0) if map.thick[j] in [ForestMap.TREES, ForestMap.BRAMBLES] else 0.0


## How dark patch `s` of deep shade makes tile `at` (from the forest's corner): only under and beside trees, for it is theirs.
func _deep_shade(s: Dictionary, at: Vector2) -> float:
	var dark := smoothstep(0.0, 1.0, (float(s["r"]) - at.distance_to(Vector2(s["at"]) - Vector2(map.region.position))) / SHADE_EDGE)
	return dark * _crown_near(Vector2i(at) + map.region.position) if dark > 0.0 else 0.0


## How much of the light at a tile the trees round it take: 1 beside them, 0 once none is within CROWNS[1] tiles.
func _crown_near(o: Vector2i) -> float:
	if _near.is_empty():
		for y in range(-CROWNS[1], CROWNS[1] + 1):
			for x in range(-CROWNS[1], CROWNS[1] + 1):
				_near.append(Vector2i(x, y))
		_near.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	for off in _near:
		var t := o + off
		if map.region.has_point(t) and map.thick[ForestMap.key(t.x, t.y)] in [ForestMap.TREES, ForestMap.TRUNK]:
			return smoothstep(CROWNS[1], CROWNS[0], Vector2(off).length())
	return 0.0


## The shade of one tile that is no rock and was never dug, as `_shades` has it for them all.
func _wooded(o: Vector2i) -> float:
	var out := _in_the_wood(_at(o.x, o.y))
	for s in map.shades:
		out = maxf(out, _deep_shade(s, Vector2(o - map.region.position)))
	return out


## How deep the shade is at a place given in tiles: 0 to 1, soft from tile to tile.
func shade_at(tile: Vector2) -> float:
	var p := tile - Vector2(map.region.position) - Vector2(0.5, 0.5)
	var q := Vector2i(p.floor()).clamp(Vector2i.ZERO, map.region.size - Vector2i(2, 2))
	var f := (p - Vector2(q)).clamp(Vector2.ZERO, Vector2.ONE)
	var i := q.y * map.region.size.x + q.x
	var w := map.region.size.x
	return lerpf(lerpf(_shade[i], _shade[i + 1], f.x), lerpf(_shade[i + w], _shade[i + w + 1], f.x), f.y)


# --- What stands on it --------------------------------------------------------------------------------------------------

## A number of its own for each tile and question, 0 to 1.
func chance(x: int, y: int, salt: int) -> float:
	var n := (x * 374761393 + y * 668265263 + (map.seed_value + salt * 7919) * 1274126177) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1103515245) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


## Does this tile's number top all its neighbours' within `rx` and `ry`? So things come evenly, never on a grid.
func _first(x: int, y: int, rx: int, ry: int, salt: int) -> bool:
	var mine := chance(x, y, salt)
	for v in range(-ry, ry + 1):
		for u in range(-rx, rx + 1):
			if (u != 0 or v != 0) and chance(x + u, y + v, salt) >= mine:
				return false
	return true


func _thick(x: int, y: int) -> int:
	return map.thick[ForestMap.key(x, y)] if map.region.has_point(Vector2i(x, y)) else ForestMap.TREES


## Everything that grows in a chunk: [{name, at (world units, its foot), flip}]. (Asked from a thread too, one at a time.)
func things_in(chunk: Vector2i) -> Array:
	_one.lock()
	var out := _cover.things_in(chunk) + _grown(chunk, false)
	_one.unlock()
	return out


## The tall trees and great thorns of a chunk, which stand before anything is filled in between them.
func tall_in(chunk: Vector2i) -> Array:
	return _grown(chunk, true)


func _grown(chunk: Vector2i, tall: bool) -> Array:
	var out: Array = []
	for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
		for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
			if not map.region.has_point(Vector2i(x, y)):
				continue
			var name := ""
			match _thick(x, y):
				ForestMap.TREES: name = _one_of(BIG[map.ground(x, y)], x, y) if tall and _tallest(x, y) else ""
				ForestMap.BURNT: name = _burnt(x, y) if tall else ""
				ForestMap.BRAMBLES: name = _thorn(x, y) if tall else ""
				ForestMap.CLEAR: name = "" if tall else _small(x, y)
			if name != "" and not (tall and _out_of_the_dark(x, y)):
				var off := Vector2(chance(x, y, 5) - 0.5, chance(x, y, 6) - 0.5) * 0.7
				var at := (Vector2(x, y) + Vector2(0.5, 0.6) + off) * TILE
				out.append({"name": name, "at": at.snappedf(TILE * 0.5) if tall else at, "flip": chance(x, y, 7) < 0.5})
	return out


## Would a tree at the dark outer edge of the forest hold its crown out of that dark, over the Highlands' own rock (which forest_view.gd
## never darkens)? It would hang there lit, over nothing.
func _out_of_the_dark(x: int, y: int) -> bool:
	return map.within[_at(x, y)] < DARK_EDGE and range(1, CROWN_UP + 1).any(func(v): return map.shape.is_theirs(Vector2i(x >> 4, (y - v) >> 4)))


func _deep_at(x: int, y: int) -> float:
	return _deep[_at(x, y)] if map.region.has_point(Vector2i(x, y)) else MOST_DEEP


## Is there a way behind this tile (up the screen), so near that a tall tree here would stand over it? Or other open ground
## nearer than `near`: the top of a crown may hang over the edge of a clearing.
func _over_way(x: int, y: int, tall: int, near: int) -> bool:
	for v in range(1, tall + 1):
		for u in [-2, 0, 2]:
			var k := map.kind(x + u, y - v)
			if _thick(x + u, y - v) in [ForestMap.CLEAR, ForestMap.ROOTS] and not ForestMap.rocky(k) and (v <= near or k == ForestMap.PATH):
				return true
	return false


## Would a tall tree here stand into the Hollow Oak's crown?
func _by_giant(x: int, y: int) -> bool:
	for t in map.stood:
		if t["piece"] == "hollow_oak":
			var r: Array = book["hollow_oak"]["rect"]
			var half := float(r[2]) / 80.0
			return Rect2(t["at"].x - half, t["at"].y - float(r[3]) / 40.0, half * 2.0, float(r[3]) / 40.0 + 3.0).has_point(Vector2(x, y))
	return false


## No tall tree where its crown would hang over a carved stone, a chest, or anything else there is to find.
func _keep_seen() -> void:
	for s in map.spots:
		for v in range(1, 7):
			for u in range(-3, 4):
				var t: Vector2i = Vector2i(s["at"]) + Vector2i(u, v)
				if map.region.has_point(t):
					_tall[_at(t.x, t.y)] = 1


## Whether a tall tree may stand on a tile: in close wood, not at its rim, and not where its crown would hang over a way.
func _may_be_tall(x: int, y: int) -> bool:
	if not map.region.has_point(Vector2i(x, y)):
		return false
	var i := _at(x, y)
	if _tall[i] == 0:
		_tall[i] = 2 if _thick(x, y) == ForestMap.TREES and _deep[i] >= 1.0 and not _over_way(x, y, 5, 3) and not _by_giant(x, y) else 1
	return _tall[i] == 2


## Of the tiles round it where one may, does the tall tree stand on this one?
func _tallest(x: int, y: int) -> bool:
	if not _may_be_tall(x, y):
		return false
	var mine := chance(x, y, 1)
	for v in range(-1, 2):
		for u in range(-3, 4):
			if (u != 0 or v != 0) and chance(x + u, y + v, 1) >= mine and _may_be_tall(x + u, y + v):
				return false
	return true


func _burnt(x: int, y: int) -> String:
	return _one_of(["burnt_a", "burnt_c"], x, y) if _first(x, y, 2, 1, 1) and _deep_at(x, y) > 1.2 and not _over_way(x, y, 5, 5) else ""


## The thorn wall: great knots that lie over each other, one to about three tiles of it.
func _thorn(x: int, y: int) -> String:
	if _deep_at(x, y) < 1.2 or _over_way(x, y, 3, 3):
		return ""
	var mine := chance(x, y, 1)
	for v in range(-1, 2):
		for u in range(-1, 2):
			if (u != 0 or v != 0) and chance(x + u, y + v, 1) >= mine and _thick(x + u, y + v) == ForestMap.BRAMBLES:
				return ""
	return _one_of(["thorn_a", "thorn_b"], x, y)


## Small growth on open ground, which stops nobody.
func _small(x: int, y: int) -> String:
	var k := map.kind(x, y)
	if k == ForestMap.WATER or k == ForestMap.PATH or k == ForestMap.FLOOR or ForestMap.rocky(k):
		return ""
	var g := map.ground(x, y)
	var often: float = {ForestMap.FERNS: 0.55, ForestMap.OLD_WOODS: 0.22, ForestMap.EDGE: 0.16, ForestMap.BOG: 0.2}.get(g, 0.05)
	if chance(x, y, 8) > often or not _first(x, y, 1, 1, 3) or map.burn[ForestMap.key(x, y)] > 90:
		return ""
	return _one_of(["fern_b", "fern_a", "fern_b"] if g == ForestMap.FERNS else ["mush_a", "fern_b", "mush_b", "fern_b"], x, y)


func _one_of(names: Array, x: int, y: int) -> String:
	return names[mini(int(chance(x, y, 4) * names.size()), names.size() - 1)]


# --- Each as something to draw ------------------------------------------------------------------------------------------

func _soil_under(at: Vector2) -> String:
	var t := Vector2i((at / TILE).floor())
	var j := ForestMap.key(t.x, t.y)
	if map.burn[j] > 150:
		return "scorched"
	return SOIL.get(map.grounds[j], "moss")


## A Node2D at the thing's foot: its shadow, its wood, its leaves (apart, so that they can go thin), and the ground grown
## back over its foot. (`inside` close wood it has no shadow and no foot to see.)
func stand(t: Dictionary) -> Node2D:
	var p: Dictionary = book[t["name"]]
	var at: Vector2 = t["at"]
	var n := Node2D.new()
	n.position = at.round()
	n.set_meta("piece", t["name"])
	n.set_meta("flip", t["flip"])
	n.scale = Vector2(-UNIT if t["flip"] else UNIT, UNIT)
	var foot := Vector2(p["foot"][0], p["foot"][1])
	var f := shade_at(at / TILE)
	var tint := Color.WHITE.lerp(WOOD_TINT, f)
	var body := _cut("forest/trees.png", p["rect"], -foot, tint)
	if p.get("flat", false):
		body.z_index = -6
	elif not p.get("wet", false) and not p.get("bare", false) and not t.get("inside", false):
		var under := Sprite2D.new()
		under.texture = _shadow(t["name"])
		under.z_index = -5
		n.add_child(under)
	body.name = "Body"
	n.add_child(body)
	var feet: Array = (p["feet"] as Dictionary).get(_soil_under(at), [])
	if not feet.is_empty() and not t.get("inside", false):
		var grown := _cut("forest/feet.png", feet, Vector2(-foot.x, feet[4] - foot.y), Color.WHITE.lerp(Color(0.44, 0.50, 0.54), f))
		grown.set_meta("feet", true)
		n.add_child(grown)
	if p.has("leaves"):
		var l := _cut("forest/trees.png", p["leaves"], -foot, Color.WHITE)
		l.name = "Leaves"
		n.add_child(l)
	return n


static func _cut(file: String, rect: Array, off: Vector2, tint: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.texture(file)
	s.region_enabled = true
	s.region_rect = Rect2(rect[0], rect[1], rect[2], rect[3])
	s.centered = false
	s.offset = off
	s.modulate = tint
	return s


## Is this place (world units) behind the drawn leaves ("leaves") or the wood or walls ("rect") of a thing made by `stand`?
func hides(tree: Node2D, part: String, where: Vector2) -> bool:
	var p: Dictionary = book[tree.get_meta("piece")]
	var l: Array = p[part]
	var q := (where - tree.global_position) / UNIT
	if tree.get_meta("flip"):
		q.x = -q.x
	var at := Vector2i((q + Vector2(p["foot"][0], p["foot"][1])).floor())
	if not Rect2i(0, 0, l[2], l[3]).has_point(at):
		return false
	return _crowns.get_pixel(int(l[0]) + at.x, int(l[1]) + at.y).a > 0.5


## Every shadow there is, before anybody walks: a wide one takes longer to draw than a frame. (forest_ready.gd: on a thread.)
func draw_shadows() -> void:
	for name: String in book:
		if not book[name].get("flat", false):
			draw_shadow(book[name]["rect"][2], name == "ancient")


## Makes one of them that is drawn into something to show; false once there is none left.
func show_shadow() -> bool:
	for key: float in _shadow_pics:
		if not _shadows.has(key):
			shadow_of(absf(key), key < 0.0)
			return true
	return false


func _shadow(name: String) -> Texture2D:
	return shadow_of(book[name]["rect"][2], name == "ancient")


## The shadow a thing `wide` pixels across lies in: an oval round its foot, dark in the middle, its outer part going out in
## six dithered steps. (An `old` tree's is broader.)
func shadow_of(wide: float, old := false) -> Texture2D:
	var key := -wide if old else wide
	if not _shadows.has(key):
		_shadows[key] = ImageTexture.create_from_image(draw_shadow(wide, old))
	return _shadows[key]


func draw_shadow(wide: float, old := false) -> Image:
	var key := -wide if old else wide
	if _shadow_pics.has(key):
		return _shadow_pics[key]
	var half := Vector2(maxf(wide * (0.56 if old else 0.5), 6.0), maxf(wide * (0.27 if old else 0.2), 3.0)).ceil()
	var img := Image.create(int(half.x) * 2, int(half.y) * 2, false, Image.FORMAT_RGBA8)
	var dark := 0.48 if old else 0.40
	for y in img.get_height():
		Breath.take()
		for x in img.get_width():
			var d := ((Vector2(x, y) + Vector2(0.5, 0.5) - half) / half).length()
			var v := clampf((1.0 - d) / 0.6, 0.0, 1.0) * 6.0
			var step := floorf(v + float((x * 5 + y * 3 + (x ^ y) * 2) % 8) / 8.0) / 6.0
			img.set_pixel(x, y, Color(0.02, 0.03, 0.02, dark * clampf(step, 0.0, 1.0)))
	_shadow_pics[key] = img
	return img


## The trees' sheet, read already.
func sheet() -> Image:
	return _crowns


## (The two hold each other: let go, or neither is ever freed.)
func let_go() -> void:
	_cover = null
