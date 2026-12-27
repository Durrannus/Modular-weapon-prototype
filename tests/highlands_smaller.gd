extends SceneTree
## The smaller Highlands (version 168; Darren, 26 December 2026: "the highlands is too big it has to much boring empty
## space in the outer ring that does nothing"): how far the land goes, that no way leads to nothing, the main ways, their
## signs and the old signposts, the copper there is, digging out through the edge, and that a world from before keeps the
## land it had.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_smaller.gd [-- only=lands|words|edge|older]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Waymarks := preload("res://scripts/highlands/waymarks.gd")
const Save := preload("res://scripts/save.gd")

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
	for part in [["lands", _lands], ["words", _words], ["edge", _edge], ["older", _older]]:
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
	var foreign: Array = []
	var long: Array = []
	var dark := 0                        # from one sign to the next of a place, and how many of those are off the screen
	var steps := 0
	var posts := 0
	var wrong: Array = []
	var idle := 0
	var open := 0
	var copper: Array = []
	var bad := ""
	for seed_value in [424242, 1, 2, 3, 7, 10, 20, 46, 52, 31337]:
		var g = _laid(seed_value)
		var m: LandMap = g.map
		if m.form != WorldGen.SMALL or not is_equal_approx(m.rings[3], EDGE) or not PLACES.all(func(n): return m.sites.has(n) and m.main_ways.has(n)):
			bad += " %d" % seed_value
		broken.append_array(_broken(seed_value, m))
		for spot: Vector2i in m.signs:
			var name: String = m.signs[spot]
			if not (m.main_ways[name] as Array).any(func(t): return maxi(absi(t.x - spot.x), absi(t.y - spot.y)) <= 4):
				stray.append("%s at %s on %d" % [name, spot, seed_value])
			var own := _off(m, name, spot)
			if PLACES.any(func(n): return n != name and _off(m, n, spot) < minf(own, 40.0)):
				foreign.append("%s at %s on %d" % [name, spot, seed_value])
		long.append_array(_long(seed_value, m))
		var chain := _chains(m)
		steps += chain[0]
		dark += chain[1]
		posts += m.things.filter(func(t): return t.has("to")).size()
		wrong.append_array(_posts(seed_value, m))
		var empty := _empty(WholeLand.make(seed_value))
		idle += empty[0]
		open += empty[1]
		copper.append(m.kinds.count(LandMap.COPPER))
		g.free()
	_check(bad == "", "a new world goes %d tiles out and has a main way to every named place%s" % [EDGE, bad])
	_check(broken.is_empty(), "each main way is one unbroken path from the cave's own door to the place %s" % str(broken))
	_check(stray.is_empty(), "a place's signs lie by its own main way %s" % str(stray))
	_check(foreign.is_empty(), "and never on another place's ground %s" % str(foreign))
	var kinds: Array = []
	for name in WorldGen.SIGNS:
		kinds.append_array(WorldGen.SIGNS[name])
	_check(kinds.all(func(k): return kinds.count(k) == 1), "no two places share a kind of sign")
	_check(long.is_empty(), "no main way runs on for 45 tiles with nothing on the screen that names its place %s" % str(long))
	_check(steps > 200 and dark <= steps / 5, "from four signs in five and more the next is on the screen (%d of %d are not)" % [dark, steps])
	_check(posts >= 40 and wrong.is_empty(), "%d signposts on ten lands, and each points the right way to all it names %s" % [posts, str(wrong)])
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


## The main ways of a land that run on too long with neither a sign of their place nor a post that names it on the screen.
func _long(seed_value: int, m: LandMap) -> Array:
	var out: Array = []
	for name: String in m.main_ways:
		var seen: Array = m.signs.keys().filter(func(at): return m.signs[at] == name)
		for t in m.things:
			if t.has("to") and t["to"].has(name):
				seen.append(Vector2i(int(t["x"]) / 16, int(t["y"]) / 16))
		var bare := 0
		var most := 0
		for at: Vector2i in m.main_ways[name]:
			var near: bool = seen.any(func(o): return absi(o.x - at.x) <= 15 and absi(o.y - at.y) <= 8) or _off(m, name, at) < 14.0
			bare = 0 if near else bare + 1
			most = maxi(most, bare)
		if most > 45:
			out.append("%s on %d: %d" % [name, seed_value, most])
	return out


## Along each place's own signs, from the one nearest it outwards: how many steps from one to the next, and how many of
## those lead off the screen (32 by 18 tiles, with whoever walks there in the middle).
func _chains(m: LandMap) -> Array:
	var steps := 0
	var dark := 0
	for name: String in m.main_ways:
		var way: Array = m.main_ways[name].duplicate()
		var along: Array = []            # [how far along the way, the sign]
		for spot: Vector2i in m.signs:
			if m.signs[spot] == name:
				var best := 0
				for k in way.size():
					if Vector2(way[k]).distance_to(spot) < Vector2(way[best]).distance_to(spot):
						best = k
				along.append([best, spot])
		along.sort_custom(func(a, b): return a[0] > b[0])
		for k in range(1, along.size()):
			if absi(int(along[0][0]) - int(along[k][0])) > 100:
				break
			steps += 1
			var off: Vector2i = ((along[k][1] as Vector2i) - along[k - 1][1]).abs()
			if off.x > 16 or off.y > 9:
				dark += 1
	return [steps, dark]


## What the signposts of a land have wrong: the first of them (before the cave's door, or where the one way out of the
## clearing parts) names every place, and each way it shows is the one the main way takes from there.
func _posts(seed_value: int, m: LandMap) -> Array:
	var out: Array = []
	var home := false
	for t in m.things:
		if not t.has("to"):
			continue
		var at := Vector2(t["x"], t["y"]) / 16.0
		home = home or PLACES.all(func(n): return t["to"].has(n))
		if at.distance_to(m.mouth) > 16.0 and not t["to"].has("home"):
			out.append("no way home at %s on %d" % [at, seed_value])
		for name: String in t["to"]:
			if name == "home":
				continue
			var way: Array = m.main_ways[name]
			var k := 0
			for j in way.size():
				if Vector2(way[j]).distance_to(at) < Vector2(way[k]).distance_to(at):
					k = j
			if Vector2(way[k]).distance_to(at) > 12.0:
				out.append("%s: not by its way at %s on %d" % [name, at, seed_value])
				continue
			var ahead := false           # (somewhere in the next thirty tiles the way goes there)
			for j in range(k, mini(k + 30, way.size())):
				ahead = ahead or (Vector2(way[j]).distance_to(at) > 5.0 and absf((Vector2(way[j]) - at).angle_to(t["to"][name])) < PI * 0.25)
			if not ahead:
				out.append("%s: wrong way at %s on %d" % [name, at, seed_value])
	if not home:
		out.append("none that names all of them on %d" % seed_value)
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


# --- What a signpost says ------------------------------------------------------------------------------------------------

func _words() -> void:
	var rows := Waymarks.rows_of({"roost": Vector2(1, 0.1), "den": Vector2(1, -0.1), "gorge": Vector2(1, 0), "quarry": Vector2(0, -1), "home": Vector2(-1, 0)})
	_check(rows.size() == 4 and rows[0][0] == 0 and rows[1][0] == null and rows.any(func(r): return r[1] == Waymarks.HOME and r[0] == 4) and str(rows[0][1]).ends_with(","),
		"places that lie one way share an arrow, and the way back is the cave (%s)" % str(rows))
	var g = _game(424242)
	await _frames(10)
	var w = g.get_node("Waymarks")
	_check(w.posts.size() >= 3 and w.shown.is_empty(), "the land's signposts are read (%d), and none from the cave's door" % w.posts.size())
	var p = g.players[0]
	p.global_position = w.posts[0]["at"] + Vector2(0, 26)
	await _frames(20)
	_check(w.shown.get(0, 0.0) > 0.9 and w.shown.size() == 1, "whoever comes near one reads it")
	g.packs.open(0)
	for i in 3:
		await process_frame
	_check(g._covered() and paused and w.shown.is_empty(), "and not while the inventory is open over the land")
	g.packs.close_all()
	p.global_position = w.posts[0]["at"] + Vector2(0, 200)
	await _frames(10)
	_check(w.shown.is_empty(), "nor from farther off")
	await _end(g)
	await _nobody_covered()


## The words make way for the smith, Pip, the waystone and a prompt: on several lands, before Pip is freed and with him
## in his camp, from every side of each post near them.
func _nobody_covered() -> void:
	var home := Rect2(200, 100, 200, 40)
	var foot := Vector2(300, 170)
	_check(Waymarks.place(home, foot, []) == home and Waymarks.place(home, foot, [Rect2(190, 90, 20, 40)]).position == Vector2(210 + Waymarks.GAP, 100)
		and Waymarks.place(home, foot, [Rect2(390, 90, 20, 40)]).end.x == 390 - Waymarks.GAP, "a post's words go aside, the shorter way, where somebody stands behind them")
	_check(Waymarks.place(home, foot, [Rect2(290, 90, 20, 40)]) == Rect2(200, 170, 200, 40), "and under the post where that would take them away from it")
	var aside := 0
	var looks := 0
	var over: Array = []
	for seed_value in [424242, 3, 10, 52]:
		var g = _game(seed_value)
		await _frames(10)
		var w = g.get_node("Waymarks")
		for pip in [0, 2]:
			g.folk.pip = pip
			g.folk._show()
			for k in w.posts.size():
				var at: Vector2 = w.posts[k]["at"]
				if at.distance_to(g.folk.smith_home()) > 700.0 and at.distance_to(g.folk.stone_feet()) > 700.0:
					continue
				for side in 8:
					g.players[0].global_position = at + Vector2.from_angle(side * PI * 0.25) * 40.0
					g.rig.snap()
					await _frames(2)
					var box: Rect2 = w.box_of(k)
					var off: Array = w.taken()
					looks += 1
					aside += int(absf(box.get_center().x + 4.0 - g.ui._to_screen(at).x) > 4.0 or box.position.y > g.ui._to_screen(at).y)
					if off.any(func(r): return box.intersects(r)):
						over.append("post %d of world %d, side %d, Pip %d" % [k, seed_value, side, pip])
		await _end(g)
	_check(looks >= 60 and aside >= 20 and over.is_empty(), "on four lands they never cover the smith, Pip, the waystone or a prompt (%d looks, %d of them aside) %s" % [looks, aside, str(over)])
	await _no_chest_covered()


## Nor a chest that stands by a post, where there is room to go aside or under it.
func _no_chest_covered() -> void:
	var by := 0
	var over: Array = []
	for seed_value in [8, 5]:
		var g = _game(seed_value)
		await _frames(10)
		var w = g.get_node("Waymarks")
		for k in w.posts.size():
			g.players[0].global_position = w.posts[k]["at"] + Vector2(-30, 20)
			g.rig.snap()
			await _frames(2)
			var chests: Array = w.chests_by(k)
			by += int(not chests.is_empty())
			var box: Rect2 = w.box_of(k)
			if (chests + w.taken()).any(func(r): return box.intersects(r)):
				over.append("post %d of world %d" % [k, seed_value])
		await _end(g)
	_check(by >= 4 and over.is_empty(), "nor a chest that stands by a post (%d posts with one) %s" % [by, str(over)])


# --- Out through the edge ------------------------------------------------------------------------------------------------

## Somebody digs a way out through the rock at the land's edge, on the side away from the Scrapyard, and walks out in it.
func _edge() -> void:
	var g = _game(424242)
	await _frames(10)
	var m: LandMap = g.map
	var c := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var away: Vector2 = (c - (m.sites["scrapyard"]["at"] as Vector2)).normalized()
	var dir := Vector2i(int(signf(away.x)), 0) if absf(away.x) > absf(away.y) else Vector2i(0, int(signf(away.y)))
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
	_check(not kept.is_empty() and int(kept["form"]) == WorldGen.SMALL and kept.has("lay"), "the save says which land it was")
	await _end(g)
	if kept.is_empty():
		return
	kept["seed"] = 424242
	g = _laid(424242, kept)
	_check(g.map.form == WorldGen.SMALL and g.map.kind(t.x, t.y) == LandMap.FLOOR and g.map.kind(from.x, from.y) == m.kind(from.x, from.y), "and the way out is there again when it is opened")
	g.free()


# --- A world from before -------------------------------------------------------------------------------------------------

func _older() -> void:
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLDER))
	var save: Dictionary = kept["save"]
	var was: Dictionary = kept["was"]
	var g = _game(int(save["seed"]), save)
	await _frames(10)
	var m: LandMap = g.map
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var kinds := m.kinds.duplicate()
	for t: Vector2i in g.den_plan["maze"]["tiles"]:       # (the Den's maze, version 167, is cut into every older world)
		kinds[t.y * LandMap.SIZE + t.x] = LandMap.ROCK
	hash.update(kinds)
	_check(m.form == WorldGen.FIRST and g.relaid == false and hash.finish().hex_encode().left(16) == str(was["kinds"]), "a world version 166 saved has the land it had, tile for tile, its digging with it")
	_check(m.dug.size() == int(was["dug"]) and str(m.mouth) == str(was["mouth"]) and str(m.region) == str(was["region"]), "its %d dug tiles, its edge and its cave" % int(was["dug"]))
	_check(m.things.size() == int(was["n_things"]) and m.signs.is_empty() and not m.things.any(func(t): return t.has("to")), "everything that stood on it, and no signposts")
	_check(str(JSON.parse_string(JSON.stringify(g.homes.data()))) == str(was["built"]), "what was built in it")
	var chests: Array = []
	for c in g.loot.chests:
		chests.append([str(c["plan"]["tile"]), str(mini(int(c["state"]), 1)), str(c.get("slots")), c.get("store") == true])
	_check(str(JSON.parse_string(JSON.stringify(chests))) == str(was["chests"]), "and its %d chests, opened or not" % chests.size())
	await _end(g)
