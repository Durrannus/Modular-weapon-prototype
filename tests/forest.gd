extends SceneTree
## Hollowoak Forest: the first land of it (28 December 2026). Forty seeds: every place there and reached on foot, the rule
## that there is always something round the corner measured, and the forest walked in the game.
##   godot --headless --path . --fixed-fps 60 -s tests/forest.gd [-- seeds=N] [only=land|game]

const Gen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const Places := preload("res://scripts/forest/forest_places.gd")
const Fill := preload("res://scripts/forest/forest_fill.gd")
const TILES_A_SECOND := 220.0 / 32.0          # (player.gd MOVE_SPEED)

var failed := 0
var seeds := 40
var only := ""
var walks := {}                                # a place -> the seconds' walk from the nearest way in, one for each seed


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.substr(6))
		elif a.begins_with("only="):
			only = a.substr(5)
	if only != "game":
		_lands()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAIL  ", what)


func _lands() -> void:
	var sums := {}
	for s in range(1, seeds + 1):
		var m: ForestMap = Gen.make(s)
		var is_so := _measure(m)
		for k in is_so:
			var was: Array = sums.get(k, [INF, 0.0, -INF])
			sums[k] = [minf(was[0], is_so[k]), was[1] + is_so[k] / seeds, maxf(was[2], is_so[k])]
		_rules(s, m, is_so)
	for k in sums:
		print("  %-34s least %6.2f   middle %6.2f   most %6.2f" % [k, sums[k][0], sums[k][1], sums[k][2]])
	for id in walks:
		walks[id].sort()
		print("  walk to %-26s %3.0f s (%.0f to %.0f)" % [id, walks[id][walks[id].size() / 2], walks[id][0], walks[id][-1]])


func _measure(m: ForestMap) -> Dictionary:
	var from := m.steps(m.entries.map(func(e): return e["at"]))
	var far := m.steps(Places.something(m))
	# The same as the Highlands were measured in version 168: a thing to do itself, not a carved stone or a place's whole ground.
	var plain: Array = m.places.filter(func(p): return not p["shut"]).map(func(p): return p["door"])
	for s in m.spots:
		if s["where"] != "pocket" and s["kind"] != "stone":
			for t in [Vector2i.ZERO, Vector2i(0, 2), Vector2i(0, 3), Vector2i(3, 0), Vector2i(-3, 0)]:
				plain.append(s["at"] + t)
	var far_168 := m.steps(plain)
	var all_168 := 0.0
	var all := 0.0
	var tiles := 0
	var most := 0
	for i in from.size():
		if from[i] >= 0:
			all += far[i]
			all_168 += far_168[i]
			tiles += 1
			most = maxi(most, far[i])
	var held := 0
	var ends := 0
	var empty_ends := 0
	var glades := 0
	for g in m.glades:
		if g["entry"] >= 0:
			continue
		glades += 1
		if g["holds"] != "" and g["holds"] != "stone":
			held += 1
		if g["ways"].size() <= 1:
			ends += 1
			if g["holds"] == "" or g["holds"] == "stone":
				empty_ends += 1
	for p in m.places:
		if p["id"] != "grove":
			var w: int = from[(p["door"].y - m.region.position.y) * m.region.size.x + p["door"].x - m.region.position.x]
			var its: Array = walks.get(p["name"], [])
			its.append(w / TILES_A_SECOND * 0.85)            # (steps are counted four ways; somebody walks the corners off)
			walks[p["name"]] = its
	var out := {"to the nearest, counted as in 168": all_168 / tiles, "to the nearest something, tiles": all / tiles, "the farthest from anything, tiles": float(most), "open places that hold something, %": 100.0 * held / glades,
		"open places": float(glades), "dead ends": float(ends), "empty dead ends": float(empty_ends), "twice running": float(_twins(m)), "open ground, tiles": float(tiles)}
	for k in ["fight", "trap", "site", "find", "chest", "gather", "ancient", "stone", "stag", "spark"]:
		out["spots: " + k] = float(m.spots.filter(func(s): return s["kind"] == k or (k == "spark" and s["what"] == "spark") or (k == "chest" and s["what"] == "chest")).size())
	return out


## Glades next to each other that hold the same kind of thing, with nothing between them.
func _twins(m: ForestMap) -> int:
	var n := 0
	for w in m.ways:
		var a: String = Fill.CLASS.get(m.glades[w["a"]]["holds"], "")
		if a != "" and a != "place" and a == Fill.CLASS.get(m.glades[w["b"]]["holds"], "") and w["holds"] == "":
			n += 1
	return n


func _rules(s: int, m: ForestMap, is_so: Dictionary) -> void:
	var from := m.steps([Vector2i(m.spawn)])
	var w := m.region.size.x
	var got := func(t: Vector2i): return from[(t.y - m.region.position.y) * w + t.x - m.region.position.x] >= 0
	check("%d: all eleven places" % s, m.places.size() == Plan.PLACES.size())
	for p in m.places:
		if p["id"] == "grove":
			check("%d: the grove is shut" % s, m.walkable(p["at"].x, p["at"].y) and not got.call(p["at"]))
			continue
		check("%d: %s is reached" % [s, p["name"]], got.call(p["door"]))
		if p["id"] == "family":
			check("%d: the family grove is shut" % s, m.walkable(p["at"].x, p["at"].y) and not got.call(p["at"]))
		for q in m.places:
			check("%d: %s and %s 40 tiles apart" % [s, p["id"], q["id"]], p == q or Vector2(p["at"]).distance_to(Vector2(q["at"])) >= 40.0)
	check("%d: the bear's cave is walked into" % s, got.call(m.places.filter(func(p): return p["id"] == "bear")[0]["at"]))
	check("%d: three ways in" % s, m.entries.size() == 3 and m.entries.all(func(e): return got.call(e["at"])))
	for g in m.glades:
		check("%d: the glade at %s is reached" % [s, g["at"]], g["place"] != "" or got.call(g["at"] + (Vector2i(0, 2) if g["holds"] == "ancient" else Vector2i.ZERO)))
	check("%d: something about 12 tiles off (%.1f)" % [s, is_so["to the nearest something, tiles"]], is_so["to the nearest something, tiles"] <= 12.0)
	check("%d: never more than 25 (%d)" % [s, is_so["the farthest from anything, tiles"]], is_so["the farthest from anything, tiles"] <= 25.0)
	check("%d: 60%% of the open places hold something (%.0f)" % [s, is_so["open places that hold something, %"]], is_so["open places that hold something, %"] >= 60.0)
	check("%d: no empty dead end" % s, is_so["empty dead ends"] == 0.0)
	check("%d: never the same kind twice running (%d)" % [s, is_so["twice running"]], is_so["twice running"] == 0.0)
	check("%d: ten chests, five sparks, four of the Stag's signs" % s, is_so["spots: chest"] == 10.0 and is_so["spots: spark"] == 5.0 and is_so["spots: stag"] == 4.0)
