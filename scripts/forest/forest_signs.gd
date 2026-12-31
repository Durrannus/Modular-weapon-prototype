extends RefCounted
## The carved stones of Hollowoak Forest: where ways part, one at the mouth of each way that is the shortest to a named place
## not too far off, with the map's symbols of the (at most two) places it leads to and nothing else, as in the Highlands.
## A way that leads to a place nobody can get into has none. Land rules only: plain values, no pictures.

const Plan := preload("res://scripts/forest/forest_plan.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Places := preload("res://scripts/forest/forest_places.gd")

const NEAR := 130.0                  # a stone tells of places no farther than this by the ways (tiles)
const MOST := 2                      # symbols on one stone
const ORDER := ["woodcutter", "herbalist", "cart", "ruin", "shrine", "oak", "camp", "hideout", "bear"]      # as they stand on a stone

## The places' names in the symbols' books (art/forest/signs.json).
const SIGNS := {"woodcutter": "hut_wood", "herbalist": "hut_herb", "camp": "elf_camp", "family": "family_grove"}


static func set_up(gen) -> void:
	var plan: Plan = gen.plan
	var toward := {}
	for id: String in ORDER:
		toward[id] = plan.costs(plan.node_of(id))
	for i in plan.nodes.size():
		var n: Dictionary = plan.nodes[i]
		var links: Array = n.get("links", [])
		if n["entry"] >= 0 or n["place"] != "" or links.size() < 3 or not (gen.fill.holds[i] == "stone" or gen.fill._on_main(i)):
			continue
		var told := {}                 # the neighbour a way goes to -> [[how far, place]]
		for id: String in ORDER:
			var far: float = toward[id][0].get(i, INF)
			if far <= NEAR:
				told.get_or_add(toward[id][1][i], []).append([far, id])
		for to: int in told:
			var list: Array = told[to]
			list.sort_custom(func(a, b): return a[0] < b[0])
			var on := list.slice(0, MOST).map(func(e): return e[1])
			on.sort_custom(func(a, b): return ORDER.find(a) < ORDER.find(b))
			_stand(gen, n, plan.line_of(i, to)["line"], "signstone_" + "_".join(on.map(func(id): return SIGNS.get(id, id))))


## On the edge of the clearing, beside the way's mouth: a step off the way, never on it.
static func _stand(gen, n: Dictionary, line: PackedVector2Array, what: String) -> void:
	var from: Vector2 = n["at"]
	var out := line if line[0].distance_to(from) < line[line.size() - 1].distance_to(from) else _turned(line)
	var k := 0
	while k < out.size() - 2 and out[k].distance_to(from) < float(n["r"]) - 0.5:
		k += 1
	var way := (out[mini(k + 3, out.size() - 1)] - out[k]).normalized()
	for side in [2.0, -2.0, 3.0, -3.0]:
		for back in [0.0, 1.0, -1.0, 2.0]:
			var at: Vector2 = (out[k] + way.orthogonal() * side - way * back).round()
			var t: Vector2i = Vector2i(at) + gen.corner
			if gen.map.walkable(t.x, t.y) and gen.map.kind(t.x, t.y) != ForestMap.PATH and _clear_of(gen, at, n):
				gen._spot("stone", at, "glade", what)
				gen.map.thick[ForestMap.key(t.x, t.y)] = ForestMap.TRUNK
				return


static func _turned(line: PackedVector2Array) -> PackedVector2Array:
	var out := line.duplicate()
	out.reverse()
	return out


## Not on any way's middle, and not against another stone nor before the ends of a hollow log.
static func _clear_of(gen, at: Vector2, n: Dictionary) -> bool:
	for site: int in gen.sites.kinds:
		var off: Vector2 = gen.plan.nodes[site]["at"] - at
		if gen.sites.kinds[site] == "log" and absf(off.x) < 8.0 and absf(off.y) < 3.0:
			return false
	for s in gen.map.spots:
		if s["kind"] == "stone" and Vector2(s["at"] - gen.corner).distance_to(at) < 3.0:
			return false
	for to: int in n["links"]:
		var i: int = gen.plan.nodes.find(n)
		for p: Vector2 in gen.plan.line_of(i, to)["line"]:
			if p.distance_to(at) < 1.6:
				return false
	return at.distance_to(n["at"]) > 1.5
