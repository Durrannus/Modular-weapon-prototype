extends RefCounted
## NO FALSE GAPS in Hollowoak Forest (Darren, 29 December 2026: a gap in the trees "visually is a big enough gap the
## character could fit through logically"). What is drawn of a whole forest is laid down as cells, `Q` to a tile: the wood,
## bushes, thorns and walls as their own pictures have them (not the crowns, which hang overhead). Then somebody as wide as
## a player goes everywhere there is bare ground to see. A FALSE GAP is bare ground they could go a whole tile into where
## the land lets nobody in; a HIDDEN WAY is open land they could only come to through something drawn over it.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Art := preload("res://scripts/art.gd")
const Q := 8                                   # cells to a tile (5 picture pixels each)
const BODY := Vector2i(5, 3)                   # what somebody's feet and legs take, cells: 0.6 of a tile wide
const TALL := ["ancient", "elf_post", "honey_tree", "owl_tree"]      # each stands alone and is plainly a trunk: only its lowest 2 tiles count
const DEEP := 8                                # cells in: this far is a gap somebody would try

var map: ForestMap
var looks: Looks
var w: int
var h: int
var drawn: Image
var _masks := {}
var gone := PackedByteArray()                  # cells come to by `hidden`
var _row := PackedInt32Array()                 # sums of drawn cells, so that a body's room is asked in four looks


func _init(map_: ForestMap) -> void:
	map = map_
	looks = Looks.new(map)
	w = map.region.size.x * Q
	h = map.region.size.y * Q
	drawn = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c := ForestMap.CHUNK
	var r := map.region
	for cy in range(floori(float(r.position.y) / c), floori(float(r.end.y) / c) + 1):
		for cx in range(floori(float(r.position.x) / c), floori(float(r.end.x) / c) + 1):
			for t in looks.things_in(Vector2i(cx, cy)):
				_lay(t["name"], t["at"] / 32.0, t["flip"])
	for t in map.stood:
		_lay(t["piece"], t["at"], t["flip"])
		if t["piece"] == "elf_post":                 # (a lookout on legs, solid between them)
			drawn.fill_rect(Rect2i(Vector2i(((t["at"] - Vector2(map.region.position)) * Q).round()) - Vector2i(12, 8), Vector2i(24, 8)), Color.WHITE)
	for s in map.spots:
		if s["kind"] == "stone":                     # (a carved stone, a tile wide: forest_things.gd draws it)
			drawn.fill_rect(Rect2i((s["at"] - map.region.position) * Q, Vector2i(Q, Q)), Color.WHITE)
	_sum()


func _lay(name: String, at: Vector2, flip: bool) -> void:
	var p: Dictionary = looks.book[name]
	if name == "log_great_rim":                          # (walked through from end to end: its two sides)
		for b: Array in p["solid"]:
			drawn.fill_rect(Rect2i(Vector2i(((at - Vector2(map.region.position)) * Q + Vector2(b[0], b[1]) * Q / 40.0).round()), Vector2i((Vector2(b[2] - b[0], b[3] - b[1]) * Q / 40.0).round())), Color.WHITE)
		return
	if p.get("flat", false) or name in ["log_great", "log_great_far"] or name.begins_with("mush") or name.begins_with("owl_hoard") or name in ["fern_a", "fern_b"]:      # (low: stepped over)
		return
	var m := _mask(name, flip)
	var foot := Vector2(p["foot"][0], p["foot"][1])
	if flip:
		foot.x = p["rect"][2] - foot.x
	drawn.blend_rect(m, Rect2i(Vector2i.ZERO, m.get_size()), Vector2i(((at - Vector2(map.region.position)) * Q - foot * Q / 40.0).round()))


func _mask(name: String, flip: bool) -> Image:
	var key := name + str(flip)
	if not _masks.has(key):
		var r: Array = looks.book[name]["rect"]
		var img := looks._crowns.get_region(Rect2i(r[0], r[1], r[2], r[3]))
		img.convert(Image.FORMAT_RGBA8)
		if name in TALL:
			img.fill_rect(Rect2i(0, 0, r[2], int(looks.book[name]["foot"][1]) - 80), Color(0, 0, 0, 0))
		if name == "bear_cave":                      # (its mouth is a door)
			var door: Array = looks.book[name]["door"]
			img.fill_rect(Rect2i(int(looks.book[name]["foot"][0]) + int(door[0]), 0, int(door[1] - door[0]), r[3]), Color(0, 0, 0, 0))
		if flip:
			img.flip_x()
		img.resize(maxi(roundi(r[2] * Q / 40.0), 1), maxi(roundi(r[3] * Q / 40.0), 1), Image.INTERPOLATE_TRILINEAR)
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, Color.WHITE if img.get_pixel(x, y).a > 0.5 else Color(0, 0, 0, 0))
		_masks[key] = img
	return _masks[key]


func _sum() -> void:
	var bytes := drawn.get_data()
	_row.resize((w + 1) * (h + 1))
	for y in h:
		var run := 0
		var at := (y + 1) * (w + 1)
		for x in w:
			if bytes[(y * w + x) * 4 + 3] > 127:
				run += 1
			_row[at + x + 1] = _row[at - w - 1 + x + 1] + run


## Can a body stand with its middle at this cell, by what is drawn?
func bare(x: int, y: int) -> bool:
	var x0 := x - BODY.x / 2
	var y0 := y - BODY.y / 2
	if x0 < 0 or y0 < 0 or x0 + BODY.x > w or y0 + BODY.y > h:
		return false
	var a := y0 * (w + 1) + x0
	var b := a + BODY.y * (w + 1)
	return _row[b + BODY.x] - _row[b] - _row[a + BODY.x] + _row[a] == 0


## Every false gap: [{at: tile, deep: cells in}].
func false_gaps() -> Array:
	var reach := map.reach(Vector2i(map.spawn))
	var tw := map.region.size.x
	# 0 may be gone to (shut by what stands there, so it must look shut), 1 open ground, 2 rock, water or nowhere.
	var what := PackedByteArray()
	what.resize(reach.size())
	for i in reach.size():
		var t := map.region.position + Vector2i(i % tw, i / tw)
		var k := map.kind(t.x, t.y)
		what[i] = 1 if reach[i] == 1 else (2 if map.thick[t.y * ForestMap.SIZE + t.x] == ForestMap.CLEAR or ForestMap.rocky(k) or k == ForestMap.WATER else 0)
	var far := {}
	var line := PackedInt32Array()
	for i in reach.size():
		if what[i] != 0:
			continue
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var t := Vector2i(i % tw, i / tw)
			var o: Vector2i = t + d
			if o.x < 0 or o.y < 0 or o.x >= tw or o.y >= map.region.size.y or what[o.y * tw + o.x] != 1:
				continue
			for k in Q:                       # (the cells of the tile along that side)
				var c := t * Q + (Vector2i(0 if d.x < 0 else Q - 1, k) if d.x != 0 else Vector2i(k, 0 if d.y < 0 else Q - 1))
				if not far.has(c.y * w + c.x) and bare(c.x, c.y):
					far[c.y * w + c.x] = 1
					line.append(c.y * w + c.x)
	var n := 0
	while n < line.size():
		var at := line[n]
		n += 1
		for step in [1, -1, w, -w]:
			var to: int = at + step
			var x := to % w
			var y := to / w
			if not far.has(to) and what[(y / Q) * tw + x / Q] == 0 and bare(x, y):
				far[to] = far[at] + 1
				line.append(to)
	# One gap for each patch of bare ground: its deepest cell.
	var out: Array = []
	var by_depth := far.keys()
	by_depth.sort_custom(func(a, b): return far[a] > far[b])
	for i: int in by_depth:
		if far[i] < DEEP:
			break
		var t := Vector2i(i % w / Q, i / w / Q) + map.region.position
		if out.all(func(o): return Vector2(o["at"] - t).length() > 3.0):
			out.append({"at": t, "deep": far[i], "thick": map.thick[t.y * ForestMap.SIZE + t.x], "ground": map.ground(t.x, t.y)})
	return out


## Open tiles somebody could not come to by the bare ground there is to see, for each of `where` (tiles).
func hidden(where: Array) -> Array:
	var tw := map.region.size.x
	var seen := PackedByteArray()
	seen.resize(w * h)
	var from := (map.spawn - Vector2(map.region.position)) * Q
	var line := PackedInt32Array([int(from.y) * w + int(from.x)])
	seen[line[0]] = 1
	var n := 0
	var open := map.reach(Vector2i(map.spawn))
	while n < line.size():
		var at := line[n]
		n += 1
		for step in [1, -1, w, -w]:
			var to: int = at + step
			if to < 0 or to >= seen.size() or seen[to] == 1:
				continue
			seen[to] = 1
			if open[(to / w / Q) * tw + to % w / Q] == 1 and bare(to % w, to / w):
				line.append(to)
			else:
				seen[to] = 2
	gone = seen
	return where.filter(func(t: Vector2i):
		if open[(t.y - map.region.position.y) * tw + t.x - map.region.position.x] == 0:
			return false                               # (shut on purpose)
		var q := (t - map.region.position) * Q
		for y in range(-Q, 2 * Q):
			for x in range(-Q, 2 * Q):
				var i: int = (q.y + y) * w + q.x + x
				if i >= 0 and i < seen.size() and seen[i] == 1:
					return false
		return true)


## A picture of it, for looking at: what is drawn, the open ground, and how far the bare ground took somebody.
func picture(area: Rect2i) -> Image:
	var tw := map.region.size.x
	var open := map.reach(Vector2i(map.spawn))
	var img := Image.create(area.size.x * Q, area.size.y * Q, false, Image.FORMAT_RGB8)
	for y in img.get_height():
		for x in img.get_width():
			var c := (area.position - map.region.position) * Q + Vector2i(x, y)
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
				continue
			var o := open[(c.y / Q) * tw + c.x / Q] == 1
			var d := drawn.get_pixel(c.x, c.y).a > 0.5
			img.set_pixel(x, y, Color("8a5a3a") if d and o else (Color("2c4a2c") if d else (Color("80b0ff") if o and gone[c.y * w + c.x] == 1 else Color("d8d0a0") if o else Color("c03030"))))
	return img
