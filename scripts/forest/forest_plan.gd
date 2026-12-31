extends RefCounted
## Where everything in one Hollowoak Forest lies, before a tile of it is laid: the places, the glades between them and the
## ways that join them. All of it comes from the seed's own dice. Places are in the forest's own tiles (0, 0 the top left of
## the box round it); forest_gen.gd turns the plan into land, forest_fill.gd puts something in every corner of it.
##
## It lies round a quarter of the Highlands (highlands/world_shape.gd), so where a place is goes by how far ACROSS it is, from its first
## border to its second, and how DEEP: from the Highlands to its far edge. The places themselves are never turned: every door
## looks at whoever plays.
##
## The numbers and the layout are Claude's, from the Bible's forest tab and the sketch map (27 December 2026); that there is
## always something round the corner is Darren's rule (28 December), and that no edge of it is cut square (31 December).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const Side := preload("res://scripts/highlands/forest_side.gd")
const Breath := preload("res://scripts/breath.gd")
const APART := 46.0                   # tiles: no two places' middles lie nearer (the Highlands' rule is 40)
const GLADE_APART := 23.0             # tiles between two glades, at the least
const WITHIN_MOST := 40.0             # tiles in from its outer edges that `within` still tells apart
const RIM := 11.0                     # tiles in from its outer edges where nothing is ever open: close wood that goes off into the dark
const HILLSIDE := 14.0                # tiles from the Highlands' edge that no place and no glade but the ways in lies
const EVERY := 74.0                   # tiles between two ways in, where no Highlands say so
const ENTRY := Side.FIRST_IN                     # tiles in from the Highlands' chunks that a way in has its first glade
enum { OUT, OPEN_, WOOD }             # what `mine` says of a tile: another's; the forest's; the forest's, and always close wood

## Every place: its name, half its ground's width and depth, and the door: where the ways come to it, from its middle.
## Where it lies is `_layout`'s: no two worlds are laid out alike.
const PLACES := {
	"woodcutter": ["Woodcutter's hut", Vector2(9, 7), Vector2(0, 3)],
	"herbalist": ["Herbalist's hut", Vector2(9, 7), Vector2(0, 3)],
	"cart": ["Broken Cart", Vector2(14, 11), Vector2(0, 4)],
	"ruin": ["Keepers' ruin", Vector2(21, 16), Vector2(0, 10)],
	"shrine": ["Sunken Shrine", Vector2(17, 13), Vector2(0, 2)],
	"oak": ["Hollow Oak", Vector2(13, 9), Vector2(0, 5)],
	"camp": ["Wood elf camp", Vector2(17, 13), Vector2(0, 3)],
	"hideout": ["Elves' hideout", Vector2(7, 5), Vector2(0, 2)],
	"bear": ["Bear's cave", Vector2(13, 9), Vector2(0, 13)],
	"grove": ["The Stag's grove", Vector2(18, 18), Vector2(0, 0)],
	"family": ["Woodcutter's family grove", Vector2(7, 6), Vector2(0, 11)],
}
const OAK_KEEP := Vector2i(60, 40)    # tiles of close wood behind the Hollow Oak, kept for its inside

## The main ways, worn by feet: from, to. (And each way in to the place nearest it.)
const MAIN := [["woodcutter", "herbalist"], ["herbalist", "cart"], ["cart", "ruin"], ["woodcutter", "shrine"], ["cart", "oak"], ["ruin", "bear"], ["shrine", "camp"], ["shrine", "oak"],
	["oak", "bear"], ["camp", "bear"], ["ruin", "oak"], ["hideout", "shrine"], ["hideout", "cart"], ["family", "oak"], ["family", "ruin"]]

var dice := RandomNumberGenerator.new()
var spots := {}                       # a place's id -> {id, name, at, door, half}
var nodes: Array = []                 # [{at, r, place: its id or "", entry: which way in it is, the main one 0, or -1}]
var links := {}                       # Vector2i(a, b), a < b -> {line: PackedVector2Array, main}
var shape: Shape
var corner := Vector2i.ZERO           # the tile of the whole land its own (0, 0) is
var W := 0                            # the box round it, tiles
var H := 0
var gates: Array = []                 # where the ways in cross into it: [{at: its first tile there, out: which way the Highlands lie}], the main one first
var mine := PackedByteArray()         # W x H: OUT, OPEN_ or WOOD
var deep := PackedFloat32Array()      # W x H: tiles from the Highlands' edge, about ...
var share := PackedFloat32Array()     # ... the same as a share of all the way to the far edge ...
var within := PackedFloat32Array()    # ... tiles in from the nearest other edge ...
var beside := PackedFloat32Array()    # ... in from the one that looks to the Ashen Fields ...
var seam := PackedFloat32Array()      # ... and from the Highlands' nearest chunk (world_shape.gd `seam_at`)
var keep := Rect2i()                  # the ground kept for the Oak's inside
var scorched := 0                     # the edge that looks to the Ashen Fields: its first border, its second or the far one
var mirrored := false                 # the hills on the first border's side, not the second's
var hills_down := 0.0                 # how far toward the Highlands the hills run: 0 short and wide, 1 long and thin
var grown := {}                       # a ground -> how much bigger (or smaller, below 0) it is than its fair share, tiles

var deals := 0                        # how often it was dealt before it came out whole, and the most tries at the places in one deal
var tries := 0
var apart := APART                    # how far apart the places lie: less only in `_make_do`
static var DEALS := 12                # deals before it makes do (tests/forest.gd: 0, and every forest does)


func _init(seed_value: int, shape_: Shape, gates_: Array) -> void:
	shape = shape_
	corner = shape.box.position - Vector2i.ONE          # (a tile of rock round it all: no row of it ever runs on into the next)
	W = shape.box.size.x + 2
	H = shape.box.size.y + 2
	for q in gates_:
		gates.append({"at": q["at"] - Vector2(corner), "out": q["out"]})
	dice.seed = seed_value
	scorched = dice.randi() % 3
	_measure()
	for again in DEALS:
		deals += 1
		if _deal():
			break
	if spots.size() < PLACES.size() or not _whole():
		_make_do()
	_mark_main()


## All of it, once; false: some place or way in was left without a way to it.
func _deal() -> bool:
	for i in 400:
		Breath.take()
		tries = maxi(tries, i + 1)
		if _deal_places(1.0 + maxf(i - 40, 0.0) * 0.02):
			break
	if spots.size() < PLACES.size():
		return false
	for i in 5:
		nodes.clear()
		links.clear()
		_deal_nodes()
		_join()
		_drop_lost()
		if _whole():
			return true
	return false


## THE WAY OUT where no deal came out whole (never seen in 640 worlds tried): a world must open. Every place goes where there is room for
## it nearest to where the layout has it, closer together only if there is none, and whatever no way reaches gets one, found tile by tile.
func _make_do() -> void:
	var boxes := _layout()
	for share_of: float in [1.0, 0.75, 0.5, 0.0]:
		apart = APART * share_of
		spots.clear()
		if ["oak", "grove", "camp", "bear", "shrine", "ruin", "woodcutter", "herbalist", "cart", "hideout", "family"].all(func(id): return _put_near(id, boxes[id])):
			break
	nodes.clear()
	links.clear()
	_deal_nodes()
	_join()
	_reach_all()
	_drop_lost()


## A place on the nearest ground it can stand on to where its layout has it; false: there is none.
func _put_near(id: String, box: Array) -> bool:
	const STEP := 4
	Breath.take()
	var want := spot(1.0 - box[0] if mirrored else box[0], box[1])
	var may: Array = []
	for y in range(STEP, H - STEP, STEP):
		for x in range(STEP, W - STEP, STEP):
			if inside(Vector2(x, y), RIM, HILLSIDE):
				may.append(Vector2(x, y))
	may.sort_custom(func(a, b): return a.distance_squared_to(want) < b.distance_squared_to(want))
	for at: Vector2 in may:
		_set_down(id, at)
		if _stands(id):
			return true
	spots.erase(id)
	return false


## A way to each place and way in that has none, from the nearest glade that the main way in leads to.
func _reach_all() -> void:
	for a in nodes.size():
		var led := _led()
		if led.has(a) or (nodes[a]["place"] == "" and nodes[a]["entry"] < 0):
			continue
		var way := _walk(a, led.keys().filter(func(n): return nodes[n]["place"] == ""))
		var b: int = node_of("in0") if way.is_empty() else led.keys().filter(func(n): return nodes[n]["at"] == way[-1])[0]
		_link(Vector2i(mini(a, b), maxi(a, b)))
		if not way.is_empty():
			line_of(a, b)["line"] = PackedVector2Array(way)


## The tiles from a glade to the nearest of some others, through what is free; []: there is no way.
func _walk(from: int, to: Array) -> Array:
	var start: Vector2 = nodes[from]["at"].round()
	var ends := {}
	for n: int in to:
		ends[nodes[n]["at"].round()] = nodes[n]["at"]
	var back := {start: start}
	var line := [start]
	var next := 0
	while next < line.size():
		var at: Vector2 = line[next]
		next += 1
		if ends.has(at):
			var out := [ends[at]]
			while at != start:
				at = back[at]
				out.push_front(at)
			return out
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			if not back.has(at + d) and inside(at + d, RIM * 0.5, 4.0) and _free(at + d, nodes[from]["place"], ""):
				back[at + d] = at
				line.append(at + d)
	return []


## The ways in of a forest that is a land of its own (the lab's): one about every EVERY tiles along the Highlands' side, the main one in the middle.
static func gates_alone(shape_: Shape) -> Array:
	var may := Side.gates(shape_)
	var middle: float = shape_.turns[0] + wrapf(shape_.turns[1] - shape_.turns[0], 0.0, TAU) * 0.5
	var off := func(q: Dictionary) -> float: return absf(angle_difference(middle, q["turn"]))
	may.sort_custom(func(a, b): return off.call(a) < off.call(b))
	var out: Array = []
	for q in may:
		if off.call(q) < absf(angle_difference(middle, shape_.turns[1])) * 0.85 and out.all(func(o): return o["at"].distance_to(q["at"]) >= EVERY):
			out.append(q)
	return out


## Where every tile of it lies.
func _measure() -> void:
	mine.resize(W * H)
	for list: PackedFloat32Array in [deep, share, within, beside, seam]:
		list.resize(W * H)
	for y in range(1, H - 1):
		Breath.take()
		for run: Vector2i in shape.runs(y + corner.y):
			for x in range(run.x, run.y):
				var i := y * W + x - corner.x
				shape.look(Vector2(x, y + corner.y))
				deep[i] = shape.out
				share[i] = clampf(shape.out / maxf(shape.out + shape.far, 1.0), 0.0, 1.0)
				within[i] = shape.within()
				beside[i] = shape.first if scorched == 0 else shape.second if scorched == 1 else shape.far
				seam[i] = shape.seam_at(x, y + corner.y)
				mine[i] = OPEN_
	_far_in()


## `within`: tiles in from its outer edges. The shape tells which side of a ragged edge a tile lies on, never how far off that is, and the
## close wood and the dark there want so many tiles; a hole in it that isn't joined to the outside is no edge. (Twice over the land, down and
## up again.)
func _far_in() -> void:
	const SIDE := 1.0
	const ACROSS := 1.41
	var past := within.duplicate()
	var edge := PackedInt32Array()
	for i in mine.size():
		within[i] = WITHIN_MOST
		if mine[i] == OUT and not shape.is_theirs(Vector2i((i % W + corner.x) >> 4, (i / W + corner.y) >> 4)):
			within[i] = 0.0
			edge.append(i)
	while not edge.is_empty():
		var more := PackedInt32Array()
		for i in edge:
			for d: int in [1, -1, W, -W]:
				if i + d >= 0 and i + d < mine.size() and mine[i + d] != OUT and past[i + d] <= 0.0 and within[i + d] > 0.0:
					within[i + d] = 0.0
					more.append(i + d)
		edge = more
	for way: int in [1, -1]:
		Breath.take()
		var by_row := W * way
		for n in range(W + 1, W * (H - 1) - 1):
			var i := n if way == 1 else W * H - 1 - n
			if mine[i] == OUT or within[i] <= 0.0:
				continue
			var near := minf(within[i - way], within[i - by_row]) + SIDE
			within[i] = minf(within[i], minf(near, minf(within[i - by_row - way], within[i - by_row + way]) + ACROSS))
	for i in mine.size():
		if mine[i] == OPEN_ and within[i] < RIM * 0.5:
			mine[i] = WOOD


func number(at: Vector2) -> int:
	return clampi(roundi(at.y), 0, H - 1) * W + clampi(roundi(at.x), 0, W - 1)


## Does a tile lie in the forest, so many tiles from its outer edges and from the Highlands'?
func inside(at: Vector2, rim: float, near: float) -> bool:
	if at.x < 1.0 or at.y < 1.0 or at.x > W - 2.0 or at.y > H - 2.0:
		return false
	var i := number(at)
	return mine[i] == OPEN_ and within[i] >= rim and deep[i] >= near and seam[i] >= minf(near, Shape.SEAM_MOST)


## The place so far across and so far in (shares), in its own tiles.
func spot(across: float, how_deep: float) -> Vector2:
	return shape.at(across, how_deep) - Vector2(corner)


## A place moved by `off`: tiles across it (x) and further in (y).
func moved(at: Vector2, off: Vector2) -> Vector2:
	var out := (at + Vector2(corner) - Shape.MID).normalized()
	return at + out * off.y + out.orthogonal() * -off.x


## WHERE THE GROUNDS AND PLACES LIE differs from world to world (the Overseer: a second world must hold a surprise): the
## hills on either side, short and wide or long and thin; the grove far in the middle or in the corner across from them,
## with the ferns in the other; the bog at the edge or in the middle, the old woods where it is not. What
## holds in all of them: the huts, the cart and the ruin near the Highlands, the grove, the camp and the bear far in.
## A place -> [how far across, how deep, how much it may stray each way]: shares.
func _layout() -> Dictionary:
	var out := {}
	var in_corner := dice.randf() < 0.45                       # (the grove)
	out["grove"] = [0.18, 0.80, 0.05, 0.05] if in_corner else [0.50, 0.80, 0.10, 0.05]
	out["camp"] = [0.50, 0.74, 0.08, 0.08] if in_corner else [0.19, 0.72, 0.06, 0.09]
	out["bear"] = [0.84, 0.70, 0.05, 0.09]
	hills_down = dice.randf()
	var bog_in := dice.randf() < 0.4                           # (the bog in the middle, the old woods at the edge)
	out["shrine"] = [0.50, 0.44, 0.09, 0.10] if bog_in else [0.16, 0.42, 0.05, 0.11]
	out["oak"] = [0.26, 0.45, 0.06, 0.07] if bog_in else [0.54, 0.46, 0.08, 0.08]
	var hut_far := dice.randf() < 0.4                          # (the hut on the hills' side, the ruin across from it)
	out["woodcutter"] = [0.80 if hut_far else 0.20, 0.15, 0.09, 0.05]
	out["ruin"] = [0.20 if hut_far else 0.80, 0.24, 0.07, 0.06]
	out["cart"] = [0.50, 0.24, 0.10, 0.07]
	out["herbalist"] = [0.36 if dice.randf() < 0.5 else 0.64, 0.14, 0.07, 0.04]
	out["hideout"] = [0.50, 0.38, 0.34, 0.09]
	out["family"] = [0.50, 0.46, 0.40, 0.14]
	for g in ForestMap.MOOR:
		grown[g] = dice.randf_range(-9.0, 9.0)
	mirrored = dice.randf() < 0.5
	return out


## Every place where its layout has it, as near as there is room for it; false: there was none for one of them. `loose`: how many
## times farther than usual they may stray.
func _deal_places(loose: float) -> bool:
	spots.clear()
	var boxes := _layout()
	for id: String in ["oak", "grove", "camp", "bear", "shrine", "ruin", "woodcutter", "herbalist", "cart", "hideout", "family"]:      # (the biggest first)
		var placed := false
		for i in 40:
			_put(id, boxes[id], loose)
			if _stands(id):
				placed = true
				break
		if not placed:
			return false
	return true


func _put(id: String, box: Array, loose: float) -> void:
	var across: float = clampf(box[0] + dice.randf_range(-box[2], box[2]) * loose, 0.02, 0.98)
	_set_down(id, spot(1.0 - across if mirrored else across, clampf(box[1] + dice.randf_range(-box[3], box[3]) * loose, 0.02, 0.98)).round())


func _set_down(id: String, at: Vector2) -> void:
	var p: Array = PLACES[id]
	spots[id] = {"id": id, "name": p[0], "at": at, "half": p[1], "door": at + p[2]}
	if id == "oak":
		keep = Rect2i(Vector2i(at) - Vector2i(OAK_KEEP.x / 2, OAK_KEEP.y + 5), OAK_KEEP)


## Has a place the ground it needs, clear of those that stand already?
func _stands(id: String) -> bool:
	var its := ground_of(id)
	if not _holds(its, RIM) or _on_way_in(its.grow(7)):
		return false
	if id == "oak":
		return _holds(Rect2(keep), 2.0) and not _on_way_in(Rect2(keep).grow(7))
	if Rect2(keep).grow(3).intersects(its):
		return false
	return spots.keys().all(func(o): return o == id or spots[o]["at"].distance_to(spots[id]["at"]) >= apart and not its.grow(5).intersects(ground_of(o)))


## Does one of the ways in come over this ground?
func _on_way_in(r: Rect2) -> bool:
	return gates.any(func(q): return [0.0, 0.5, 1.0, 1.5].any(func(u): return r.has_point(q["at"] - Vector2(q["out"]) * ENTRY * u)))


## Is all of this ground the forest's, so far from its outer edges and clear of the Highlands' hills?
func _holds(r: Rect2, rim: float) -> bool:
	for v in 5:
		for u in 5:
			if not inside(r.position + r.size * Vector2(u, v) * 0.25, rim, HILLSIDE):
				return false
	return true


## The ground a place takes, its door with it.
func ground_of(id: String) -> Rect2:
	var s: Dictionary = spots[id]
	return Rect2(s["at"] - s["half"], s["half"] * 2.0).expand(s["door"] + Vector2(3, 3)).expand(s["door"] - Vector2(3, 3))


func _deal_nodes() -> void:
	for id: String in spots:
		if id != "grove":
			nodes.append({"at": spots[id]["door"], "r": 4.0, "place": id, "entry": -1})
	for i in gates.size():
		nodes.append({"at": (gates[i]["at"] - Vector2(gates[i]["out"]) * ENTRY).round(), "r": 3.5, "place": "", "entry": i})
	for i in 26000:
		var at := Vector2(dice.randf_range(2, W - 3), dice.randf_range(2, H - 3)).round()
		if inside(at, RIM + 2.0, HILLSIDE) and _room_for(at):
			nodes.append({"at": at, "r": dice.randf_range(4.0, 7.2), "place": "", "entry": -1})


func _room_for(at: Vector2) -> bool:
	if Rect2(keep).grow(6).has_point(at):
		return false
	if at.distance_to(spots["grove"]["at"]) < 33.0:
		return false
	for id: String in spots:
		if id != "grove" and ground_of(id).grow(9).has_point(at):
			return false
	for n in nodes:
		if n["at"].distance_to(at) < GLADE_APART:
			return false
	return true


## Which glades are joined: neighbours with nothing between them, then fewer of those, so that the ways fork, come round
## again and now and then end. Every place but the shut ones keeps two ways out at least.
func _join() -> void:
	var near: Array = []
	for a in nodes.size():
		for b in range(a + 1, nodes.size()):
			if nodes[a]["at"].distance_to(nodes[b]["at"]) < 60.0 and _neighbours(a, b):
				near.append(Vector2i(a, b))
	_shuffle(near)
	var group := range(nodes.size())
	var spare: Array = []
	for e: Vector2i in near:                                  # everything joined, once ...
		var ga: int = group[e.x]
		var gb: int = group[e.y]
		if ga == gb:
			spare.append(e)
			continue
		for i in group.size():
			if group[i] == gb:
				group[i] = ga
		_link(e)
	for e: Vector2i in spare:                                 # ... then the loops
		var few := mini(degree(e.x), degree(e.y))
		var wants := 0.5
		if (nodes[e.x]["place"] != "" and degree(e.x) < 3) or (nodes[e.y]["place"] != "" and degree(e.y) < 3):
			wants = 1.0
		elif few <= 1:
			wants = 0.45
		elif maxi(degree(e.x), degree(e.y)) >= 4:
			wants = 0.12
		if dice.randf() < wants:
			_link(e)


## Has every place its glade, and every way in?
func _whole() -> bool:
	for id: String in spots:
		if id != "grove" and node_of(id) < 0:
			return false
	return range(gates.size()).all(func(i): return node_of("in%d" % i) >= 0 and degree(node_of("in%d" % i)) > 0)


## The glades that the main way in leads to.
func _led() -> Dictionary:
	var seen := {node_of("in0"): true}
	var line := seen.keys()
	while not line.is_empty():
		for n: int in nodes[line.pop_back()].get("links", []):
			if not seen.has(n):
				seen[n] = true
				line.append(n)
	return seen


## A glade that no way could reach is no glade: the trees keep it.
func _drop_lost() -> void:
	var seen := _led()
	var now := {}
	var kept: Array = []
	for i in nodes.size():
		if seen.has(i):
			now[i] = kept.size()
			kept.append(nodes[i])
	if kept.size() == nodes.size():
		return
	for n in kept:
		n["links"] = n.get("links", []).map(func(o): return now[o])
	var joined := {}
	for e: Vector2i in links:
		if seen.has(e.x) and seen.has(e.y):
			joined[Vector2i(now[e.x], now[e.y])] = links[e]
	nodes = kept
	links = joined


## No other glade in the circle between the two, and the straight way between them keeps off what is shut.
func _neighbours(a: int, b: int) -> bool:
	var pa: Vector2 = nodes[a]["at"]
	var pb: Vector2 = nodes[b]["at"]
	if nodes[a]["entry"] >= 0 and nodes[b]["entry"] >= 0:
		return false
	var mid := (pa + pb) * 0.5
	var r := pa.distance_to(pb) * 0.5
	for i in nodes.size():
		if i != a and i != b and nodes[i]["at"].distance_to(mid) < r * 0.96:
			return false
	for k in 13:
		var p := pa.lerp(pb, k / 12.0)
		if not inside(p, RIM * 0.75, 4.0) or not _free(p, nodes[a]["place"], nodes[b]["place"]):
			return false
	return true


func _free(at: Vector2, a: String, b: String) -> bool:
	if Rect2(keep).grow(3).has_point(at):
		return false
	if at.distance_to(spots["grove"]["at"]) < 29.0:
		return false
	for id: String in spots:
		var shut: bool = id in ["bear", "family", "oak"]      # (these have a front: nothing comes through their backs)
		var s: Dictionary = spots[id]
		if shut and Rect2(s["at"] - s["half"], s["half"] * 2.0).grow(6 if id == "bear" else 2).has_point(at) and at.y < s["door"].y - 2.0:
			return false
		if not shut and id != a and id != b and ground_of(id).grow(2).has_point(at):
			return false
	return true


func degree(n: int) -> int:
	return (nodes[n].get("links", []) as Array).size()


func _link(e: Vector2i) -> void:
	for pair in [[e.x, e.y], [e.y, e.x]]:
		var its: Array = nodes[pair[0]].get("links", [])
		its.append(pair[1])
		nodes[pair[0]]["links"] = its
	links[e] = {"line": _bend(e.x, e.y), "main": false}


## A way between two glades. It bends, so that what lies at its end comes into view on the way: never a straight.
func _bend(a: int, b: int) -> PackedVector2Array:
	var pa: Vector2 = nodes[a]["at"]
	var pb: Vector2 = nodes[b]["at"]
	var along := pb - pa
	var side := along.orthogonal().normalized() * (1.0 if dice.randf() < 0.5 else -1.0)
	var out := PackedVector2Array()
	for shrink in [1.0, 0.5, 0.2, 0.0]:
		out.clear()
		var far: float = along.length() * dice.randf_range(0.17, 0.27) * shrink
		var twist: float = dice.randf_range(-0.35, 0.35) * far
		var clear := true
		var n := ceili(along.length() * 1.6)
		for i in n + 1:
			var u := float(i) / n
			var at := pa + along * u + side * (sin(u * PI) * far + sin(u * TAU) * twist * 1.6)
			clear = clear and (_free(at, nodes[a]["place"], nodes[b]["place"]) and inside(at, RIM * 0.75, 5.0))
			out.append(at)
		if clear:
			break
	return out


func line_of(a: int, b: int) -> Dictionary:
	return links[Vector2i(mini(a, b), maxi(a, b))]


func node_of(id: String) -> int:
	for i in nodes.size():
		if nodes[i]["place"] == id or (nodes[i]["entry"] >= 0 and id == "in%d" % nodes[i]["entry"]):
			return i
	return -1


func _mark_main() -> void:
	for i in gates.size():
		var its := node_of("in%d" % i)
		var first := ["woodcutter", "herbalist", "cart", "ruin"]
		first.sort_custom(func(a, b): return spots[a]["door"].distance_to(nodes[its]["at"]) < spots[b]["door"].distance_to(nodes[its]["at"]))
		_wear(its, node_of(first[0]))
	for m in MAIN:
		_wear(node_of(m[0]), node_of(m[1]))


func _wear(from: int, to: int) -> void:
	var way := route(from, to)
	for i in range(1, way.size()):
		line_of(way[i - 1], way[i])["main"] = true


## The shortest way from one glade to another, a worn one liked better: the glades it goes through.
func route(from: int, to: int) -> Array:
	var back: Dictionary = costs(from, to)[1]
	var out := [to]
	while back.has(out[0]):
		out.push_front(back[out[0]])
	return out


## [how far each node is from this one by the ways, the node before it on the way there]; worn ways count for less.
func costs(from: int, to := -1) -> Array:
	var cost := {from: 0.0}
	var back := {}
	var open := [from]
	while not open.is_empty():
		var at: int = open[0]
		for n: int in open:
			if cost[n] < cost[at]:
				at = n
		if at == to:
			break
		open.erase(at)
		for n: int in nodes[at].get("links", []):
			var l := line_of(at, n)
			var c: float = cost[at] + (l["line"] as PackedVector2Array).size() * (0.55 if l["main"] else 1.0)
			if c < cost.get(n, INF):
				cost[n] = c
				back[n] = at
				open.append(n)
	return [cost, back]


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
