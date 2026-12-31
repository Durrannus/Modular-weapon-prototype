extends RefCounted
## THE WOODS LOOK AS SHUT AS THEY ARE (Darren, 29 December 2026, of gaps in the trees nobody could walk through). The tall
## trees and the great knots of thorn stand first (forest_looks.gd `_tall_one`); then every bit of shut ground that still
## lies bare gets something low and close on it, and what it is goes by how much room there is: nothing broad hangs out over
## open ground, so a way through is seen to be one. tests/forest_gaps.gd measures both.
##
## Worked out for a chunk at a time in half tiles, from the pieces' own pictures. The same chunk always comes out the same.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Breath := preload("res://scripts/breath.gd")
const CHUNK := ForestMap.CHUNK
const REACH := 5                       # tiles round a chunk that its own cells are kept for: as far as a piece can stick out
const SIDE := (CHUNK + REACH * 2) * 2  # half tiles along a side of them
const FULL := 0.5                      # how much of a half tile must be drawn on for it to count as covered
const SHIFTS := [0, -1, 1, -2, 2]      # half tiles either way that a piece may stand from the tile it is for
const OVER := 4.0                      # how much worse a half tile of open ground covered is than one of shut ground is good
const LEFT := 9.0                      # and how much worse one of this tile's own left bare
const TALL := {"ancient": 80, "elf_post": 80, "honey_tree": 60, "owl_tree": 80}    # one that stands alone hides nothing past its lowest rows (picture pixels)
const TWIN := 5.0                      # and how much worse the same thing again right beside itself: no wood is a hedge
const PUSH := 0.9                      # how much a knot of thorn at the edge of open ground is moved out over it, tiles ...
const PULL := 0.2                      # ... less this
const WIDE := 5                        # (only where the open ground is this wide: a narrow way stays as wide as it is)
const STRAY := 0.40                    # of the tiles along there, how many have a runner creep out
const SPRAY := 0.25                    # and how many of the others a bramble
const ANY := 2.5                       # how far chance may turn the choice

## What may fill in, for each kind of wood; the last ones are low, for the edge below a way. (No stump and no thin young tree:
## those are what an axe takes, and close wood cannot be cut.)
const WITH := {
	ForestMap.OLD_WOODS: ["holly", "hazel", "guelder", "bramble_a", "log_b", "bramble_b", "fern_tall"],
	ForestMap.EDGE: ["hazel", "guelder", "holly", "bramble_a", "log_a", "bramble_b", "fern_tall"],
	ForestMap.FERNS: ["guelder", "hazel", "bramble_a", "log_a", "fern_tall", "fern_tall", "bramble_b"],
	ForestMap.BOG: ["guelder", "bramble_a", "log_b", "fern_tall", "bramble_b"],
	ForestMap.THORNS: ["thorn_c", "bramble_a", "bramble_b"],
	ForestMap.HILLS: ["hazel", "holly", "bramble_a", "bramble_b"], ForestMap.MOOR: ["bramble_a", "bramble_b"]}
const WITH_THORNS := ["thorn_c", "thorn_b", "bramble_a", "bramble_b"]
const STRAYS := ["thorn_stray_a", "thorn_stray_b", "thorn_stray_c"]
const WITH_BURNT := ["burnt_b", "thorn_c", "log_b", "bramble_a", "bramble_b", "log_a"]

var looks
var map: ForestMap
var _masks := {}                       # piece, mirrored or not -> its half tiles that are drawn on, from its foot
var _stood: Array = []                 # what the map has stand there, as it was at the start: [piece, at, flip]
var _firsts := {}                      # chunk -> what stands there first


func _init(looks_) -> void:
	looks = looks_
	map = looks.map
	for t in map.stood:
		var its := cut_look(t["piece"])
		if not looks.book[its].get("flat", false):
			_stood.append([its, t["at"], t["flip"]])
			_mask(its, t["flip"])
	for names: Array in WITH.values() + [WITH_THORNS, WITH_BURNT] + looks.BIG.values():
		for name: String in names:                 # (before anybody walks: a picture takes a moment to read)
			_mask(name, false)
			_mask(name, true)


## Everything that grows on a chunk's shut ground: [{name, at (world units, its foot), flip}].
func things_in(chunk: Vector2i) -> Array:
	var from := (chunk * CHUNK - Vector2i(REACH, REACH)) * 2
	var covered := PackedByteArray()
	covered.resize(SIDE * SIDE)
	for cy in range(-1, 2):
		for cx in range(-1, 2):
			for t in _first_in(chunk + Vector2i(cx, cy)):
				_lay(covered, from, t["name"], t["flip"], Vector2i((t["at"] / 16.0).round()))
	for t: Array in _stood:
		if Rect2(chunk * CHUNK, Vector2(CHUNK, CHUNK)).grow(REACH + 8).has_point(t[1]):
			_lay(covered, from, t[0], t[2], Vector2i((t[1] * 2.0).round()))
	var open := _open(from)
	var out: Array = _first_in(chunk).duplicate()
	for y in range(chunk.y * CHUNK + CHUNK - 1, chunk.y * CHUNK - 1, -1):
		for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
			var thick: bool = map.region.has_point(Vector2i(x, y)) and looks._thick(x, y) in [ForestMap.TREES, ForestMap.BRAMBLES, ForestMap.BURNT]
			for again in 3 if thick else 0:
				var t := _fill(covered, open, from, x, y, again, out)
				if t.is_empty():
					break
				out.append(t)
	return _ragged(chunk, out)


## A wall of thorn has no straight side, however straight the land's own line runs there: the knots along open ground stand
## out over it, each as far as it likes, and runners and brambles creep out from between them.
func _ragged(chunk: Vector2i, out: Array) -> Array:
	for i in out.size():
		var t: Dictionary = out[i]
		if not (t["name"] as String).begins_with("thorn"):
			continue
		var at: Vector2 = t["at"] / 32.0
		var half: float = looks.book[t["name"]]["rect"][2] / 80.0
		var x := floori(at.x)
		var y := floori(at.y - 0.5)
		for side in [-1, 1]:
			if _wide(floori(at.x + side * (half + 0.4)), y, side) and not _clear(floori(at.x - side * (half + 0.4)), y):
				out[i] = t.merged({"at": t["at"] + Vector2(side * (looks.chance(x, y, 61) * PUSH - PULL) * 32.0, 0).round()}, true)
	for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
		for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
			if not map.region.has_point(Vector2i(x, y)) or looks._thick(x, y) != ForestMap.BRAMBLES or looks.chance(x, y, 62) > STRAY + SPRAY:
				continue
			for side in [-1, 1]:
				if _wide(x + side, y, side):
					var at := Vector2(x + 0.5 + side * 0.75, y + 0.2 + 0.6 * looks.chance(x, y, 63))
					var runs: bool = looks.chance(x, y, 62) <= STRAY
					out.append({"name": STRAYS[int(looks.chance(x, y, 64) * 2.99)] if runs else "bramble_b", "at": (at * 32.0).round(), "flip": side < 0})
	return out


## Is it open ground from here on, wide enough to be stood out over?
func _wide(x: int, y: int, side: int) -> bool:
	for v in [-1, 0, 1]:
		for u in WIDE:
			if not _clear(x + side * u, y + v):
				return false
	return true


func _clear(x: int, y: int) -> bool:
	return map.region.has_point(Vector2i(x, y)) and looks._thick(x, y) == ForestMap.CLEAR and not ForestMap.rocky(map.kind(x, y))


## Ancient roots are looked at as they are once they are cut: the way through them is a way, whatever lies over it now.
static func cut_look(piece: String) -> String:
	return piece + "_cut" if piece.begins_with("roots_") and not piece.ends_with("_cut") else piece


func _first_in(chunk: Vector2i) -> Array:
	if not _firsts.has(chunk):
		_firsts[chunk] = looks.tall_in(chunk)
	return _firsts[chunk]


## Which half tiles are open ground, where nothing may hang.
func _open(from: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIDE * SIDE)
	for y in range(0, SIDE, 2):
		for x in range(0, SIDE, 2):
			var t := (from + Vector2i(x, y)) / 2
			if map.region.has_point(t) and map.thick[ForestMap.key(t.x, t.y)] in [ForestMap.CLEAR, ForestMap.ROOTS] and not ForestMap.rocky(map.kind(t.x, t.y)):
				var i := y * SIDE + x
				out[i] = 1
				out[i + 1] = 1
				out[i + SIDE] = 1
				out[i + SIDE + 1] = 1
	return out


## The half tiles of a piece that are drawn on, from its foot: [x, y, ...]. (y -1 is the half tile its foot stands on.)
func _mask(name: String, flip: bool) -> PackedInt32Array:
	var key := name + ("<" if flip else "")
	if _masks.has(key):
		return _masks[key]
	Breath.take()
	var p: Dictionary = looks.book[name]
	var r: Array = p["rect"]
	var foot := Vector2i(r[2] - p["foot"][0] if flip else p["foot"][0], p["foot"][1])
	var img: Image = looks._crowns.get_region(Rect2i(r[0], r[1], r[2], r[3]))
	if TALL.has(name):
		img.convert(Image.FORMAT_RGBA8)
		img.fill_rect(Rect2i(0, 0, r[2], foot.y - int(TALL[name])), Color(0, 0, 0, 0))
	if flip:
		img.flip_x()
	var out := PackedInt32Array()
	for cy in range(-ceili(foot.y / 20.0), ceili((r[3] - foot.y) / 20.0)):
		for cx in range(-ceili(foot.x / 20.0), ceili((r[2] - foot.x) / 20.0)):
			if _solid_in(img, foot + Vector2i(cx, cy) * 20) >= 49.0 * FULL:
				out.append(cx)
				out.append(cy)
	_masks[key] = out
	return out


## How many of 49 pixels, spread over the 20 x 20 from here, are drawn on.
static func _solid_in(img: Image, from: Vector2i) -> int:
	var n := 0
	for k in 49:
		var q := from + Vector2i(1 + k % 7 * 3, 1 + k / 7 * 3)
		if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixelv(q).a > 0.5:
			n += 1
	return n


func _lay(covered: PackedByteArray, from: Vector2i, name: String, flip: bool, foot: Vector2i) -> void:
	var m := _mask(name, flip)
	var at := foot - from
	for i in range(0, m.size(), 2):
		var x := at.x + m[i]
		var y := at.y + m[i + 1]
		if x >= 0 and y >= 0 and x < SIDE and y < SIDE:
			covered[y * SIDE + x] = 1


## Something for this tile, if any of it lies bare: the piece that covers it, covers most else that is bare, and hangs out
## over open ground the least.
func _fill(covered: PackedByteArray, open: PackedByteArray, from: Vector2i, x: int, y: int, again: int, stood: Array) -> Dictionary:
	var own := Vector2i(x, y) * 2 - from
	var i := own.y * SIDE + own.x
	var bare := 4 - covered[i] - covered[i + 1] - covered[i + SIDE] - covered[i + SIDE + 1]
	if bare == 0:
		return {}
	var best: Array = [-INF, "", Vector2i.ZERO]
	var flip: bool = looks.chance(x, y, 7) < 0.5
	var n := 0
	var twins := {}
	for k in range(stood.size() - 1, maxi(stood.size() - 40, -1), -1):
		var off: Vector2 = stood[k]["at"] / 32.0 - Vector2(x, y)
		if absf(off.x) < 4.5 and absf(off.y) < 2.6:
			twins[stood[k]["name"]] = twins.get(stood[k]["name"], 0.0) + TWIN * 0.5
	for name: String in _names(x, y):
		var m := _mask(name, flip)
		n += 1
		for by: int in SHIFTS:
			var at := own + Vector2i(1 + by, 2)
			var worth: float = looks.chance(x * 5 + by, y, 40 + n + again * 20) * ANY - twins.get(name, 0.0) + _worth(covered, open, m, at, own, bare)
			if worth > best[0]:
				best = [worth, name, at + from]
	var stands: Vector2i = best[2]
	_lay(covered, from, best[1], flip, stands)
	# (Well inside a wood nobody sees its shadow or its foot.)
	return {"name": best[1], "at": Vector2(stands) * 16.0, "flip": flip, "inside": looks._deep_at(stands.x >> 1, (stands.y - 1) >> 1) >= 2.4}


## What a piece is worth with its foot at `at`: what it covers that is bare, less what it hangs over open ground and what it
## leaves bare of the tile it is for (`own`).
static func _worth(covered: PackedByteArray, open: PackedByteArray, m: PackedInt32Array, at: Vector2i, own: Vector2i, bare: int) -> float:
	var worth := 0.0
	var mine := 0
	for k in range(0, m.size(), 2):
		var cx := at.x + m[k]
		var cy := at.y + m[k + 1]
		if cx < 0 or cy < 0 or cx >= SIDE or cy >= SIDE:
			continue
		var c := cy * SIDE + cx
		if open[c] == 1:
			worth -= OVER
		elif covered[c] == 0:
			worth += 0.5
			if cx >> 1 == own.x >> 1 and cy >> 1 == own.y >> 1:
				mine += 1
	return worth - (bare - mine) * LEFT


func _names(x: int, y: int) -> Array:
	match looks._thick(x, y):
		ForestMap.BRAMBLES: return WITH_THORNS
		ForestMap.BURNT: return WITH_BURNT
	return WITH[map.ground(x, y)]
