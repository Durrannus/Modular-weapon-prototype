extends RefCounted
## Where everything in one Hollowoak Forest lies, before a tile of it is laid: the places, the glades between them and the
## ways that join them. All of it comes from the seed's own dice. Places are in the forest's own tiles (0, 0 the top left of
## ForestMap.AREA); forest_gen.gd turns the plan into land, forest_fill.gd puts something in every corner of it.
##
## Its near side, where the ways in are, is the one toward the Highlands. In the lab, and in a world where it lies above them, that
## is the bottom; where it lies BELOW them (the way in is at the other end of the land from the Scrapyard: Darren, 31 December
## 2026) the places' order is turned round, top to bottom, but never the places: every door still looks at whoever plays.
##
## The numbers and the layout are Claude's, from the Bible's forest tab and the sketch map (27 December 2026); that there is
## always something round the corner is Darren's rule (28 December).

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const W := 290
const H := 355
enum { LAB, ABOVE, BELOW }            # where it lies: a land of its own, or in a world above or below the Highlands
const STRIP := 26                     # rows of the Highlands' edge along its near side
const APART := 46.0                   # tiles: no two places' middles lie nearer (the Highlands' rule is 40)
const GLADE_APART := 23.0             # tiles between two glades, at the least
const SCRAP := Vector2i(45, 20)       # how much of the Scrapyard's back shows in the strip (in the lab)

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
var nodes: Array = []                 # [{at, r, place: its id or "", entry: 0 to 2 or -1}]
var links := {}                       # Vector2i(a, b), a < b -> {line: PackedVector2Array, main}
var lies := LAB
var side := 0                         # 1: the main way in is at the right end of its near edge, the others next to it; -1: at the left end (highlands/forest_side.gd)
var scrap := Rect2i()                 # the Scrapyard's back wall in the strip (nothing in a world: it is not there)
var keep := Rect2i()                  # the ground kept for the Oak's inside
var scorched := ""
var mirrored := false                 # the hills on the left instead of the right
var hills_down := 0.0                 # how far down the map the hills run: 0 short and wide, 1 long and thin
var grown := {}                       # a ground -> how much bigger (or smaller, below 0) it is than its fair share, tiles


func _init(seed_value: int, lies_ := LAB, side_ := 0) -> void:
	lies = lies_
	side = side_
	dice.seed = seed_value
	for i in 4000:
		if _deal_places():
			break
	scorched = ["left", "right", "top"][dice.randi() % 3]
	for i in 30:
		nodes.clear()
		links.clear()
		_deal_nodes()
		_join()
		_drop_lost()
		if _whole():
			break
	_mark_main()


## How many rows a tile lies in from the near side's last one (which is 0); and the row that lies so far in.
func inward(y: float) -> float:
	return y if lies == BELOW else H - 1 - y


func row(rows_in: float) -> float:
	return inward(rows_in)


## WHERE THE GROUNDS AND PLACES LIE differs from world to world (the Overseer: a second world must hold a surprise): the
## hills on either side, short and wide or long and thin; the grove in the top middle or in the corner across from them,
## with the ferns in the other; the bog low or high, at the edge or in the middle, the old woods where it is not. What
## holds in all of them: the huts, the cart and the ruin near the Highlands, the grove, the camp and the bear far in.
## A place -> [x, y, how far it may stray each way].
func _layout() -> Dictionary:
	var out := {}
	var corner := dice.randf() < 0.45                          # (the grove's)
	out["grove"] = [58, 62, 14, 8] if corner else [146, 66, 24, 10]
	out["camp"] = [146, 78, 20, 22] if corner else [52, 88, 16, 26]
	out["bear"] = [244, 104, 14, 26]
	hills_down = dice.randf()
	var bog_in := dice.randf() < 0.4                           # (the bog in the middle, the old woods at the edge)
	out["shrine"] = [150, 196, 24, 34] if bog_in else [48, 196, 14, 40]
	out["oak"] = [78, 196, 14, 18] if bog_in else [160, 196, 22, 20]
	var hut_far := dice.randf() < 0.4                          # (the hut on the hills' side, the ruin across from it)
	out["woodcutter"] = [232 if hut_far else 56, 284, 24, 16]
	out["ruin"] = [56 if hut_far else 234, 262, 18, 20]
	out["cart"] = [146, 262, 26, 22]
	out["herbalist"] = [104 if dice.randf() < 0.5 else 192, 292, 20, 14]
	out["hideout"] = [145, 216, 95, 26]
	out["family"] = [145, 196, 115, 44]
	for g in ForestMap.MOOR:
		grown[g] = dice.randf_range(-9.0, 9.0)
	mirrored = dice.randf() < 0.5
	return out


func _deal_places() -> bool:
	spots.clear()
	var boxes := _layout()
	for id: String in PLACES:
		var p: Array = PLACES[id]
		var box: Array = boxes[id]
		var at := Vector2(box[0] + dice.randf_range(-box[2], box[2]), box[1] + dice.randf_range(-box[3], box[3])).round()
		if mirrored:
			at.x = W - 1 - at.x
		if lies == BELOW:
			at.y = H - 1 - at.y
		spots[id] = {"id": id, "name": p[0], "at": at, "half": p[1], "door": at + p[2]}
		var inside := Rect2(9, STRIP + 5 if lies == BELOW else 9, W - 18, H - STRIP - 14)
		if not inside.encloses(ground_of(id)):
			return false
	var oak: Vector2 = spots["oak"]["at"]
	keep = Rect2i(Vector2i(oak) - Vector2i(OAK_KEEP.x / 2, OAK_KEEP.y + 5), OAK_KEEP)
	for a: String in spots:
		if a != "oak" and Rect2(keep).grow(3).intersects(ground_of(a)):
			return false
		for b: String in spots:
			if a < b and (spots[a]["at"].distance_to(spots[b]["at"]) < APART or ground_of(a).grow(5).intersects(ground_of(b))):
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
	var hand := -1.0 if dice.randf() < 0.5 else 1.0
	var mid := roundi(W * 0.5 + dice.randf_range(-14, 14))
	scrap = Rect2i(mid - SCRAP.x / 2, H - SCRAP.y, SCRAP.x, SCRAP.y) if lies == LAB else Rect2i()
	var ins := [dice.randf_range(28, 52), mid + hand * (SCRAP.x * 0.5 + 7), dice.randf_range(236, 262)]
	if side != 0:
		var from := W - 15.0 if side > 0 else 15.0
		ins = [from - side * (24.0 + ins[0]), from, from - side * (ins[2] - 124.0)]          # (52 to 76 tiles from it, and 112 to 138)
	for i in 3:
		nodes.append({"at": Vector2(ins[i], row(6)).round(), "r": 3.5, "place": "", "entry": i})
	for i in 9000:
		var at := Vector2(dice.randf_range(12, W - 12), dice.randf_range(12, H - 9)).round()
		at.y = H - 1 - at.y if lies == BELOW else at.y
		if _room_for(at):
			nodes.append({"at": at, "r": dice.randf_range(4.0, 7.2), "place": "", "entry": -1})


func _room_for(at: Vector2) -> bool:
	if Rect2(keep).grow(6).has_point(at) or lies == LAB and Rect2(scrap).grow(6).has_point(at):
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
	return range(3).all(func(i): return node_of("in%d" % i) >= 0 and degree(node_of("in%d" % i)) > 0)


## A glade that no way could reach is no glade: the trees keep it.
func _drop_lost() -> void:
	var seen := {node_of("in1"): true}
	var line := seen.keys()
	while not line.is_empty():
		for n: int in nodes[line.pop_back()].get("links", []):
			if not seen.has(n):
				seen[n] = true
				line.append(n)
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
		if not _free(pa.lerp(pb, k / 12.0), nodes[a]["place"], nodes[b]["place"]):
			return false
	return true


func _free(at: Vector2, a: String, b: String) -> bool:
	if Rect2(keep).grow(3).has_point(at) or lies == LAB and Rect2(scrap).grow(3).has_point(at):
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
			clear = clear and (_free(at, nodes[a]["place"], nodes[b]["place"]) and at.x > 6 and at.x < W - 6 and inward(at.y) > 4 and inward(at.y) < H - 7)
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
	for i in 3:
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
