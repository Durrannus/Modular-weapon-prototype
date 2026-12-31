extends SceneTree
## The smaller Highlands (version 168; Darren, 26 December 2026: "the highlands is too big it has to much boring empty
## space in the outer ring that does nothing"): how far the land goes, that no way leads to nothing, the main ways and the
## carved stones that say where each goes (27 December: "have it's symbol same as on map carved into a rock"), the copper there is, digging out through the edge, and that a world from before keeps the
## land it had.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_smaller.gd [-- only=lands|stones|edge|older]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")

const TILE := 32.0
const EDGE := 218.0
const PLACES := ["roost", "watchpost", "quarry", "den", "cairns", "gorge", "fault", "scrapyard"]
const OLDER := "res://tests/fixtures/world_from_166.json"

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_smaller_checks" + only
	_run()


func _run() -> void:
	await process_frame
	for part in [["lands", _lands], ["stones", _stones], ["edge", _edge], ["older", _older]]:
		if only == "" or only == part[0]:
			await part[1].call()
	print("%s  the smaller Highlands: %d checks, %d failed" % ["FAIL" if fails > 0 else "PASS", checks, fails])
	quit(1 if fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## A world laid out and nothing more.
func _laid(seed_value: int, save := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.world_save = save
	g.begin()
	g.lay_land()
	return g


func _game(seed_value: int, save := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	return g


func _end(g) -> void:
	g.queue_free()
	await _frames(3)


# --- The land -----------------------------------------------------------------------------------------------------------

func _lands() -> void:
	var broken: Array = []
	var stray: Array = []
	var long: Array = []
	var splits := 0
	var bare: Array = []
	var stones: Array = []
	var benches: Array = []
	var wrong: Array = []
	var idle := 0
	var open := 0
	var copper: Array = []
	var bad := ""
	for seed_value in [424242, 1, 2, 3, 7, 10, 20, 46, 52, 31337]:
		var g = _laid(seed_value)
		var m: LandMap = g.map
		if m.form != WorldGen.NEWEST or not is_equal_approx(m.rings[3], EDGE) or not PLACES.all(func(n): return m.sites.has(n) and m.main_ways.has(n)):
			bad += " %d" % seed_value
		broken.append_array(_broken(seed_value, m))
		stray.append_array(_strays(seed_value, g))
		long.append_array(_long(seed_value, m))
		var parted := _parted(seed_value, m)
		splits += parted[0]
		bare.append_array(parted[1])
		for b in m.things.filter(func(t): return t["n"] in ["smelter", "anvil", "workbench"]):
			if m.things.any(func(t): return t.has("to") and Vector2(int(t["x"]) - int(b["x"]), int(t["y"]) - int(b["y"])).length() < 48.0):
				benches.append("%s on %d" % [b["n"], seed_value])
		stones.append(m.things.filter(func(t): return t.has("to")).size())
		wrong.append_array(_posts(seed_value, m))
		var empty := _empty(WholeLand.make(seed_value))
		idle += empty[0]
		open += empty[1]
		copper.append(m.kinds.count(LandMap.COPPER))
		g.free()
	_check(bad == "", "a new world goes %d tiles out and has a main way to every named place%s" % [EDGE, bad])
	_check(broken.is_empty(), "each main way is one unbroken path from the cave's own door to the place %s" % str(broken))
	_check(benches.is_empty(), "no stone stands within three tiles of the smelter, the anvil or the workbench %s" % str(benches))
	_check(stray.is_empty(), "the carved stones stand beside their ways, on nobody's ground, before no chest and nowhere you could not walk round %s" % str(stray))
	_check(splits >= 80 and bare.size() <= splits / 20, "wherever two main ways part a stone at the start of each has its places' symbols and not the other's (%d of %d without) %s" % [bare.size(), splits, str(bare)])
	_check(long.is_empty(), "no main way runs on for 60 tiles with no stone of its place on the screen %s" % str(long))
	stones.sort()
	_check(stones[0] >= 35 and stones[-1] <= 85 and wrong.is_empty(), "%d to %d stones a land, and each stands where the way to all it names goes on %s" % [stones[0], stones[-1], str(wrong)])
	_check(idle <= open / 50, "hardly a place out there holds nothing and has nothing near (%d of %d)" % [idle, open])
	copper.sort()
	_check(copper[0] >= 1400, "copper enough for four on every land (%d tiles of it at the least, %d at the most)" % [copper[0], copper[-1]])


func _off(m: LandMap, name: String, at: Vector2i) -> float:
	return Vector2(at).distance_to(m.pockets[int(m.sites[name]["pocket"])]["at"])


## The places whose main way does not come to them over trodden ground from the cave's door.
func _broken(seed_value: int, m: LandMap) -> Array:
	var trod := func(t: Vector2i) -> bool: return m.kind(t.x, t.y) in [LandMap.PATH, LandMap.YARD]
	var seen := {}
	var todo: Array = []
	for y in range(-1, 6):
		for x in range(-3, 4):
			var t := m.mouth + Vector2i(x, y)
			if trod.call(t):
				seen[t] = true
				todo.append(t)
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for y in range(-1, 2):
			for x in range(-1, 2):
				var q := t + Vector2i(x, y)
				if not seen.has(q) and trod.call(q):
					seen[q] = true
					todo.append(q)
	var out: Array = []
	for name: String in m.main_ways:
		var way: Array = m.main_ways[name]
		var from: float = Vector2(way[0] if not way.is_empty() else Vector2i.ZERO).distance_to(m.mouth)
		var to: float = _off(m, name, way[-1]) if not way.is_empty() else INF
		var off := way.filter(func(t): return not m.walkable(t.x, t.y)).size()
		if not seen.keys().any(func(t): return Vector2(t).distance_to(m.sites[name]["at"]) < 10.0) or minf(from, _off(m, name, way[0])) > 14.0 or off > 0 or to > 400.0:
			out.append("%s on %d" % [name, seed_value])
	return out


## The main ways of a land that run on too long with no stone of their place on the screen.
func _long(seed_value: int, m: LandMap) -> Array:
	var out: Array = []
	for name: String in m.main_ways:
		var seen: Array = []
		for t in m.things:
			if t.has("to") and t["to"].has(name):
				seen.append(Vector2i(int(t["x"]) / 16, int(t["y"]) / 16))
		var bare := 0
		var most := 0
		for at: Vector2i in m.main_ways[name]:
			var near: bool = seen.any(func(o): return absi(o.x - at.x) <= 15 and absi(o.y - at.y) <= 8) or _off(m, name, at) < 14.0
			bare = 0 if near else bare + 1
			most = maxi(most, bare)
		if most > 60:
			out.append("%s on %d: %d" % [name, seed_value, most])
	return out


## The carved stones of a land that stand on a trail, on a named place's ground or the cave's doorstep, off every way of the
## places they name, against rock on both sides, or before a chest.
func _strays(seed_value: int, g) -> Array:
	var m: LandMap = g.map
	var out: Array = []
	for t in m.things:
		if not t.has("to"):
			continue
		var at := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)
		var ways: Array = t["to"].keys().filter(func(n): return n != "home").map(func(n): return m.main_ways[n])
		var by := ways.all(func(way): return way.any(func(o): return (o - at).length() < 5.0))
		var ground := PLACES.any(func(n): return _off(m, n, at) < WorldGen.OWN_GROUND) or Vector2(at - m.mouth).length() < 7.0
		var wall := (m.is_rock(at.x - 1, at.y) and m.is_rock(at.x + 1, at.y)) or (m.is_rock(at.x, at.y - 1) and m.is_rock(at.x, at.y + 1))
		var chest: bool = g.chest_plan.any(func(c): return absi(c["tile"].x - at.x) <= 1 and c["tile"].y <= at.y and c["tile"].y > at.y - 2)
		if not by or ground or wall or chest or m.kind(at.x, at.y) == LandMap.PATH:
			out.append("%s at %s on %d%s" % [t["n"], at, seed_value, " before a chest" if chest else ""])
	return out


## Wherever the main ways of two places part: [how many there are, those where one of the two has no stone of its own, that
## does not name the other, within sight of where they part].
func _parted(seed_value: int, m: LandMap) -> Array:
	var many := 0
	var out: Array = []
	for a: String in PLACES:
		for b: String in PLACES:
			var way: Array = m.main_ways[a]
			var k := 0
			while k < mini(way.size(), m.main_ways[b].size()) and way[k] == m.main_ways[b][k]:
				k += 1
			if a == b or k >= way.size() - 30 or k >= m.main_ways[b].size() - 30:
				continue
			many += 1
			var told: bool = m.things.any(func(t): return t.has("to") and t["to"].has(a) and not t["to"].has(b) and Vector2(int(t["x"]) / 16, int(t["y"]) / 16).distance_to(way[k]) < 24.0)
			if not told:
				out.append("%s from %s at %s on %d" % [a, b, way[k], seed_value])
	return [many, out]


## The stones of a land that stand where the way to a place they name does not go on: from the way beside a stone, the next
## thirty tiles go where its "to" says.
func _posts(seed_value: int, m: LandMap) -> Array:
	var out: Array = []
	for t in m.things:
		if not t.has("to"):
			continue
		var at := Vector2(t["x"], t["y"]) / 16.0
		for name: String in t["to"]:
			if name == "home":
				continue
			var way: Array = m.main_ways[name]
			var k := 0
			for j in way.size():
				if Vector2(way[j]).distance_to(at) < Vector2(way[k]).distance_to(at):
					k = j
			if not range(k, mini(k + 30, way.size())).any(func(j): return Vector2(way[j]).distance_to(at) > 5.0 and absf((Vector2(way[j]) - at).angle_to(t["to"][name])) < PI / 3.0):
				out.append("%s: wrong way at %s on %d" % [name, at, seed_value])
	return out


## Of the open places past the safe hills: how many have no chest, fight or named place within 36 tiles, and how many there are.
func _empty(land: Dictionary) -> Array:
	var worth: Array = []
	for c in land["chests"]:
		if str(c["kind"]) != "hidden":
			worth.append(Vector2(c["tile"]))
	for f in land["groups"]:
		if str(f["what"]) in ["goblins", "hounds"]:
			worth.append(f["home"])
	for name in land["map"].sites:
		worth.append(land["map"].sites[name]["at"])
	var out := [0, 0]
	for p in land["map"].pockets:
		var at: Vector2 = p["at"]
		if p.get("sealed", false) == true or p.get("gate", false) == true or at.distance_to(Vector2(land["map"].mouth)) < FoePlan.SAFE:
			continue
		out[1] += 1
		out[0] += int(not worth.any(func(w): return at.distance_to(w) < LootPlan.GAP_HOME + 6.0))
	return out


# --- What a stone shows ---------------------------------------------------------------------------------------------------

## The map's own symbols, pixel for pixel and twice as big, and nothing more (Darren: "Don't have arrows on them just the
## symbol"); a stone stands in the world and stops you, and says no words.
func _stones() -> void:
	Painter.load_kit()
	var icons := Art.image("res://art/ui/map/icons.png")
	var order: Array = Art.json("ui/map/icons.json")["order"]
	var wrong: Array = []
	for name: String in PLACES:
		var on_map := {}
		for y in range(4, 13):
			for x in range(3, 14):
				var c := icons.get_pixel(order.find(name) * 16 + x, y)
				if c.a > 0.0 and c.r + c.g + c.b < 1.68:
					on_map[Vector2i(x, y)] = true
		for snow in [false, true]:
			if _cut_in("signstone_" + name, snow) != _twice(on_map):
				wrong.append(name + (" in the snow" if snow else ""))
	_check(wrong.is_empty(), "each place's stone has the very symbol the map has for it, and no arrow %s" % str(wrong))
	var pairs := 0
	for a in PLACES.size():
		for b in PLACES.size():
			var name := "signstone_%s_%s" % [WorldGen.CARVED[a], WorldGen.CARVED[b]]
			if a < b and Painter.art.has(name) and Painter.painted_snow.has(name) and _cut_in(name, false).size() == _cut_in("signstone_" + WorldGen.CARVED[a], false).size() + _cut_in("signstone_" + WorldGen.CARVED[b], false).size():
				pairs += 1
	_check(pairs == 28, "and every two that can share a stone have one (%d)" % pairs)
	var g = _game(424242)
	await _frames(10)
	var t: Dictionary = g.map.things.filter(func(o): return o.has("to"))[0]
	var foot := Vector2(t["x"], t["y"]) * 2.0
	_check(g.foes.nav.is_free(Vector2i(t["x"], t["y"]) / 16) == false or Painter.things[t["n"]].has("solid"), "a stone stops whoever walks into it")
	g.players[0].global_position = foot + Vector2(0, 30)
	await _frames(20)
	_check(g.ui.prompts.is_empty() and not g.has_node("Waymarks"), "and says nothing to whoever stands before it")
	await _end(g)


## The dark pixels cut into the dressed part of a stone's face, from the first of them.
func _cut_in(name: String, snow: bool) -> Dictionary:
	var info: Dictionary = Painter.art_info(name, snow)
	var sheet: Image = Painter.sheets[info["sheet"]]
	var out := {}
	for y in range(21, 60):
		for x in range(17, 39):
			var c := sheet.get_pixel(int(info["rect"][0]) + x, int(info["rect"][1]) + y)
			if c.r + c.g + c.b < 0.75:
				out[Vector2i(x, y)] = true
	return _from_corner(out)


func _twice(cells: Dictionary) -> Dictionary:
	var out := {}
	for c: Vector2i in cells:
		for d in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			out[c * 2 + d] = true
	return _from_corner(out)


func _from_corner(cells: Dictionary) -> Dictionary:
	var least := Vector2i(999, 999)
	for c: Vector2i in cells:
		least = least.min(c)
	var out := {}
	for c: Vector2i in cells:
		out[c - least] = true
	return out


# --- Out through the edge ------------------------------------------------------------------------------------------------

## Somebody digs a way out through the rock at the land's edge, on a side with neither the Scrapyard nor another biome
## (away from the Scrapyard is where the forest lies), and walks out in it.
func _edge() -> void:
	var g = _game(424242)
	await _frames(10)
	var m: LandMap = g.map
	var c := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var away: Vector2 = (c - (m.sites["scrapyard"]["at"] as Vector2)).normalized()
	var dir := Vector2i(int(signf(away.x)), 0) if absf(away.x) > absf(away.y) else Vector2i(0, int(signf(away.y)))
	var free := func(way: Vector2i) -> bool: return not g.biomes.all.any(func(b): return range(-40, 41, 8).any(func(off):
		var there: Vector2i = Vector2i(c) + way * 230 + Vector2i(way.y, way.x) * off
		return b["shape"] != null and b["shape"].owner_of(there.x, there.y) != Shape.NOBODY))
	for way: Vector2i in [Vector2i(-dir.y, dir.x), Vector2i(dir.y, -dir.x)]:
		dir = way if not free.call(dir) else dir
	_check(free.call(dir), "(there is a side with nobody else's ground: %s)" % dir)
	# From the farthest open tile that way which can be walked to from the cave.
	var seen := m.reach(Vector2i(m.spawn))
	var from := Vector2i.ZERO
	var far := 0.0
	for off in range(-40, 41):
		var line := Vector2i(c) + Vector2i(dir.y, dir.x).abs() * off
		for r in range(150, 260):
			var t := line + dir * r
			if m.reached(seen, t.x, t.y) and float(r) > far:
				far = float(r)
				from = t
	_check(far > 190.0 and far < EDGE + 12.0, "the open land ends about where the edge is (%d tiles out)" % int(far))
	var t := from
	var dug := 0
	while not m.fixed(t.x + dir.x, t.y + dir.y) and dug < 400:
		t += dir
		if LandMap.rocky(m.kind(t.x, t.y)):
			m.dig(t.x, t.y)
			g.land.changed(t)
			g.foes.nav.tile_changed(t)
			dug += 1
	_check(dug > 4 and dug < 60, "from there %d tiles of rock can be dug, and then no more" % dug)
	_check(m.region.has_point(t + dir * 2), "and that is still on the land")
	var p = g.players[0]
	p.global_position = (Vector2(from) + Vector2(0.5, 0.5)) * TILE - Vector2(0, 14)
	g.land.jumped()
	await _frames(30)
	p.input.move = Vector2(dir)
	await _frames(int(float(dug + 3) * TILE / 220.0 * 60.0) + 60)
	p.input.move = Vector2.ZERO
	await _frames(20)
	var end := Vector2i(((p.global_position + Vector2(0, 14)) / TILE).floor())
	_check(maxi(absi(end.x - t.x), absi(end.y - t.y)) <= 1, "whoever walks out in it comes to its end and no farther (%s, its end %s)" % [end, t])
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now())) if g.has_method("_world_now") else {}
	_check(not kept.is_empty() and int(kept["form"]) == WorldGen.NEWEST and kept.has("lay"), "the save says which land it was")
	await _end(g)
	if kept.is_empty():
		return
	kept["seed"] = 424242
	g = _laid(424242, kept)
	_check(g.map.form == WorldGen.NEWEST and g.map.kind(t.x, t.y) == LandMap.FLOOR and g.map.kind(from.x, from.y) == m.kind(from.x, from.y), "and the way out is there again when it is opened")
	g.free()


## A save's pieces as words, whatever order its kinds are in.
func _sorted(d: Dictionary) -> Array:
	var out := d.keys().map(func(k): return "%s %s" % [k, str(d[k])])
	out.sort()
	return out


# --- A world from before -------------------------------------------------------------------------------------------------

func _older() -> void:
	Biomes.ON = false      # (the Highlands\' own land: the ways to the forest are cut into every world, older ones too: tests/biomes.gd)
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLDER))
	var save: Dictionary = kept["save"]
	var was: Dictionary = kept["was"]
	save.merge({"beacons": [], "cracks": []})            # (it is given beacons and grottos since version 173: tests/highlands_fill.gd looks at that)
	var g = _game(int(save["seed"]), save)
	await _frames(10)
	var m: LandMap = g.map
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var kinds := m.kinds.duplicate()
	for t: Vector2i in g.den_plan["maze"]["tiles"]:       # (the Den's maze, version 167, is cut into every older world)
		kinds[LandMap.key(t.x, t.y)] = LandMap.ROCK
	# (The room behind the Old Quarry's rockfall is hidden till it breaks, since version 172: the same room, its stone and its lantern, and a chest.)
	var room: Dictionary = m.veils[int(g.quarry_plan["veil"])]
	_check(room["tiles"].size() == 22 and Array(room["tiles"]).all(func(i): return kinds[i] == LandMap.ROCK), "the keg room's %d tiles are hidden in it now" % room["tiles"].size())
	for k in room["tiles"].size():
		kinds[room["tiles"][k]] = room["kinds"][k]
	for y in LandMap.SIZE:                               # (the Highlands' own ground out of the bigger land)
		hash.update(kinds.slice(LandMap.key(0, y), LandMap.key(0, y) + LandMap.SIZE))
	_check(m.form == WorldGen.FIRST and g.relaid == false and hash.finish().hex_encode().left(16) == str(was["kinds"]), "a world version 166 saved has the land it had, tile for tile, its digging with it")
	_check(m.dug.size() == int(was["dug"]) and str(m.mouth) == str(was["mouth"]) and str(m.region) == str(was["region"]), "its %d dug tiles, its edge and its cave" % int(was["dug"]))
	# (The land's own lantern posts are taken off as it opens, since version 173: land_dark.gd. The room had one.)
	_check(m.things.size() + room["things"].size() + g.posts.size() + 1 == int(was["n_things"]) and not m.things.any(func(t): return t.has("to")), "everything that stood on it but its %d lantern posts, and no carved stones" % g.posts.size())
	# (Version 172: a wall, on open ground or on rock, says how it is turned, 0 for one from before, and there are things on tables.)
	var now: Dictionary = JSON.parse_string(JSON.stringify(g.homes.data()))
	for key in ["walls", "covers"]:
		for r: Array in now[key]:
			_check(r.size() == 4 and int(r[3]) == 0, "(a %s from before is not turned: %s)" % [key.trim_suffix("s"), str(r)])
			r.resize(3)
	_check(now["tops"].is_empty(), "(and nothing stands on a table)")
	now.erase("tops")
	now["v"] = was["built"]["v"]
	_check(_sorted(now) == _sorted(was["built"]), "what was built in it (%s)" % str(now))
	var chests: Array = []
	for c in g.loot.chests:
		if int(c["plan"]["id"]) == QuarryPlan.CHEST_ID:
			continue
		chests.append([str(c["plan"]["tile"]), str(mini(int(c["state"]), 1)), str(c.get("slots")), c.get("store") == true])
	_check(str(JSON.parse_string(JSON.stringify(chests))) == str(was["chests"]), "and its %d chests, opened or not" % chests.size())
	await _end(g)
