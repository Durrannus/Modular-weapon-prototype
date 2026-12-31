extends SceneTree
## Hollowoak Forest: the first land of it (28 December 2026). Every place there and reached on foot, the rule
## that there is always something round the corner measured, and the forest walked in the game.
##   godot --headless --path . --fixed-fps 60 -s tests/forest.gd [-- seeds=40] [only=land|game]

const Gen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/forest_plan.gd")
const Places := preload("res://scripts/forest/forest_places.gd")
const Fill := preload("res://scripts/forest/forest_fill.gd")
const Boot := preload("res://scripts/boot.gd")
const Forest := preload("res://scripts/forest/forest.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const PlayerScript := preload("res://scripts/player.gd")
const LabScreen := preload("res://scripts/ui/lab_screen.gd")
const Save := preload("res://scripts/save.gd")
const Gaps := preload("res://tests/forest_gaps.gd")
const TILE := 32.0
const LOOKED_AT := 5                           # forests whose woods are gone round by eye (forest_gaps.gd), unless seeds= says more
var tiles_a_second: float = 220.0 * Highlands.PLAYER_PACE / 32.0          # (player.gd MOVE_SPEED)

var failed := 0
var seeds := 12
var only := ""
var walks := {}                                # a place -> the seconds' walk from the nearest way in, one for each seed


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.substr(6))
		elif a.begins_with("only="):
			only = a.substr(5)
	_run()


func _run() -> void:
	Forest.ForestFoes.ON = 0          # (its enemies are not what is tried here: tests/forest_foes.gd)
	if only != "game":
		_lands()
		_makes_do()
	if only != "land":
		await _in_the_game()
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
		if s <= LOOKED_AT or seeds > 12:
			_seen(s, m)
	for k in sums:
		print("  %-34s least %6.2f   middle %6.2f   most %6.2f" % [k, sums[k][0], sums[k][1], sums[k][2]])
	for id in walks:
		walks[id].sort()
		print("  walk to %-26s %3.0f s (%.0f to %.0f)" % [id, walks[id][walks[id].size() / 2], walks[id][0], walks[id][-1]])


## Where no deal at all comes out whole, the forest still does.
func _makes_do() -> void:
	var was: int = Plan.DEALS
	Plan.DEALS = 0
	for s in [1, 2, 3]:
		var m: ForestMap = Gen.make(s)
		var from := m.steps([Vector2i(m.spawn)])
		var got := func(t: Vector2i): return from[(t.y - m.region.position.y) * m.region.size.x + t.x - m.region.position.x] >= 0
		check("%d, made do: all eleven places" % s, m.places.size() == Plan.PLACES.size())
		for p in m.places:
			check("%d, made do: %s is %s" % [s, p["name"], "shut" if p["id"] == "grove" else "reached"], got.call(p["at"]) == false if p["id"] == "grove" else got.call(p["door"]))
		check("%d, made do: every way in" % s, m.entries.size() >= 3 and m.entries.all(func(e): return got.call(e["at"])))
	Plan.DEALS = was
	# (Two forests whose small sites can't all be unlike their neighbours: each still gets one, and nothing after it is left out.)
	for s in [107, 164]:
		var m: ForestMap = Gen.make(s)
		var sites := m.glades.filter(func(g): return g["holds"] == "site").size()
		check("%d, made do: each of its %d small sites is there, its ways and its signs" % [s, sites], sites > 0 and m.small.size() == sites and m.ways.size() > 20 and m.places.size() == Plan.PLACES.size())


## If you can see a gap you can walk through it, and what can be walked to looks like it (Darren, 29 and 30 December).
func _seen(s: int, m: ForestMap) -> void:
	var g := Gaps.new(m)
	var gaps := g.false_gaps()
	check("%d: no false gap in the woods %s" % [s, gaps.slice(0, 3)], gaps.is_empty())
	var all: Array = m.glades.map(func(q): return q["at"]) + m.spots.filter(func(q): return q["where"] != "pocket").map(func(q): return q["at"])
	var hidden := g.hidden(all)
	check("%d: every way to a glade looks like one %s" % [s, hidden.slice(0, 3)], hidden.is_empty())
	# The ancient roots look as shut as they are, and once they are cut the way through them looks open and is.
	for k in m.roots.size():
		m.cut_roots(k)
	var cut := Gaps.new(m)
	gaps = cut.false_gaps()
	check("%d: no false gap once the roots are cut %s" % [s, gaps.slice(0, 3)], gaps.is_empty())
	var behind: Array = m.roots.filter(func(r): return r["secret"] != ForestMap.NOWHERE).map(func(r): return r["secret"])
	hidden = cut.hidden(behind + m.roots.map(func(r): return r["at"]))
	check("%d: every way behind the roots looks like one %s" % [s, hidden.slice(0, 3)], hidden.is_empty())
	var from := m.reach(Vector2i(m.spawn))
	for t: Vector2i in behind:
		check("%d: the secret glade at %s is come to once its roots are cut" % [s, t], range(-2, 3).any(func(d): return from[(t.y + d - m.region.position.y) * m.region.size.x + t.x - m.region.position.x] == 1))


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
			its.append(w / tiles_a_second * 0.92)            # (steps are counted four ways; somebody walks the corners off: `_walking`)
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
	check("%d: %d ways in" % [s, m.entries.size()], m.entries.size() >= 3 and m.entries.all(func(e): return got.call(e["at"])))
	for g in m.glades:
		check("%d: the glade at %s is reached" % [s, g["at"]], g["place"] != "" or got.call(g["at"] + (Vector2i(0, 2) if g["holds"] == "ancient" else Vector2i.ZERO)))
	check("%d: something about 12 tiles off (%.1f)" % [s, is_so["to the nearest something, tiles"]], is_so["to the nearest something, tiles"] <= 12.0)
	check("%d: never more than 25 (%d)" % [s, is_so["the farthest from anything, tiles"]], is_so["the farthest from anything, tiles"] <= 25.0)
	check("%d: 60%% of the open places hold something (%.0f)" % [s, is_so["open places that hold something, %"]], is_so["open places that hold something, %"] >= 60.0)
	check("%d: no empty dead end" % s, is_so["empty dead ends"] == 0.0)
	check("%d: never the same kind twice running (%d)" % [s, is_so["twice running"]], is_so["twice running"] == 0.0)
	_more(s, m, got)
	check("%d: ten chests, five sparks, four of the Stag's signs" % s, is_so["spots: chest"] == 10.0 + m.spots.filter(func(q): return q["where"] in ["log", "secret"]).size() and is_so["spots: spark"] == 5.0 and is_so["spots: stag"] == 4.0)


## Ancient roots, the four small sites and the trees an axe can fell (30 December).
func _more(s: int, m: ForestMap, got: Callable) -> void:
	check("%d: some roots, with glades behind some of them and short ways behind others (%d)" % [s, m.roots.size()], m.roots.size() >= 4 and m.roots.any(func(r): return r["secret"] != ForestMap.NOWHERE))
	for r in m.roots:
		check("%d: roots a way wide at %s" % [s, r["at"]], r["tiles"].size() >= 4 and r["tiles"].size() <= 10 and r["tiles"].all(func(t): return not m.walkable(t.x, t.y)))
		if r["secret"] != ForestMap.NOWHERE:
			check("%d: nobody is behind the roots at %s before they are cut" % [s, r["at"]], not range(-2, 3).any(func(d): return got.call(r["secret"] + Vector2i(0, d))))
	var many := {}
	for q in m.small:
		many[q["kind"]] = many.get(q["kind"], 0) + 1
		var near: Array = m.small.filter(func(o): return o != q)
		near.sort_custom(func(a, b): return Vector2(a["at"]).distance_to(q["at"]) < Vector2(b["at"]).distance_to(q["at"]))
		check("%d: the %s at %s is not what any of its three nearest are" % [s, q["kind"], q["at"]], near.slice(0, 3).all(func(o): return o["kind"] != q["kind"]))
		check("%d: the %s at %s is come to" % [s, q["kind"], q["at"]], got.call(q["at"]))
		if q["kind"] == "log":
			check("%d: the log at %s is walked through" % [s, q["at"]], range(-4, 6).all(func(x): return got.call(q["at"] + Vector2i(x, 0)) and got.call(q["at"] + Vector2i(x, -1))) and not m.walkable(q["at"].x, q["at"].y + 1) and not m.walkable(q["at"].x, q["at"].y - 2))
	for q in m.spots:
		if q["kind"] == "chest" and q["where"] != "secret":
			check("%d: the chest at %s (%s) is come to" % [s, q["at"], q["where"]], [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].any(func(d): return got.call(q["at"] + d)))
	check("%d: all four kinds of small site %s" % [s, many], many.size() == 4)
	check("%d: trees to fell (%d)" % [s, m.things.size()], m.things.size() > 40)
	for t in m.things:
		check("%d: the tree at %d,%d stands in the open" % [s, t["x"] >> 4, t["y"] >> 4], got.call(Vector2i(t["x"] >> 4, t["y"] >> 4)))


# --- In the game ----------------------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Waits for the front door to have a game of this kind up, by the clock.
func _up(boot, kind: Script) -> void:
	var from := Time.get_ticks_msec()
	while not (is_instance_valid(boot.game) and boot.game.get_script() == kind) and Time.get_ticks_msec() - from < 120000:
		await process_frame
	await _frames(20)


## Every save there is, file -> what is in it.
func _saves() -> Dictionary:
	var out := {}
	for kind in [Save.CHARACTERS, Save.WORLDS]:
		for f in DirAccess.get_files_at(Save.folder(kind)):
			out[kind + "/" + f] = FileAccess.get_file_as_string(Save.folder(kind) + "/" + f)
	return out


func _button(under: Node, words: String) -> Button:
	for b in under.find_children("*", "Button", true, false):
		if (b as Button).text == words:
			return b
	return null


func _in_the_game() -> void:
	Save.root = "user://test_forest"
	for kind in [Save.CHARACTERS, Save.WORLDS]:
		DirAccess.make_dir_recursive_absolute(Save.folder(kind))
		for f in DirAccess.get_files_at(Save.folder(kind)):
			DirAccess.remove_absolute(Save.folder(kind) + "/" + f)
	var boot = Boot.new()
	root.add_child(boot)
	await _frames(3)
	var inputs := [PlayerInput.make("script"), PlayerInput.make("script")]
	boot._start("highlands", inputs, {}, {"characters": [Save.fresh(Save.CHARACTERS), Save.fresh(Save.CHARACTERS)], "world": Save.fresh(Save.WORLDS)})
	await _up(boot, Highlands)
	var g = boot.game
	var size: float = PlayerScript.SIZE
	var had: Array = g.builds[0].get_data()
	var land: PackedByteArray = g.map.kinds.duplicate()
	# From the lab's own page and button, as a player does it.
	g.open_lab()
	g.lab_screen._pick_page(LabScreen.FOREST)
	var again := _button(g.lab_screen, "WALK FOREST %d" % LabScreen.forest_seed)
	check("the lab has a page for the forest, with its buttons", again != null and _button(g.lab_screen, "WALK A NEW FOREST") != null)
	_button(g.lab_screen, "+10").pressed.emit()
	check("the lab picks which forest (%s)" % again.text, again.text == "WALK FOREST 11")
	again.pressed.emit()
	await _up(boot, Forest)
	check("the button walks into that forest", boot.game is Forest and boot.game.map.seed_value == 11 and not paused)
	var before := _saves()
	check("the Highlands left behind are saved (%d files)" % before.size(), before.size() >= 3)
	g = boot.game
	check("both players came, with their weapons, at the Highlands' size", g.players.size() == 2 and g.builds[0].get_data() == had and is_equal_approx(PlayerScript.SIZE, size))
	await _walking(g)
	await _the_map(g)
	# Another forest from this one, then home: no save has changed, and the Highlands are as they were.
	g.open_lab()
	g.lab_screen._pick_page(LabScreen.FOREST)
	_button(g.lab_screen, "+1").pressed.emit()
	_button(g.lab_screen, "WALK FOREST 12").pressed.emit()
	await _frames(5)
	await _up(boot, Forest)
	check("a second forest opens from the first", boot.game is Forest and boot.game.number == 12 and boot.game.players.size() == 2)
	boot.game.quit_to_title.emit()
	await _frames(6)
	check("back to the title from the forest", is_instance_valid(boot.title) and boot.game == null)
	check("nothing of the forest was saved, and no save was touched", _saves() == before)
	boot._start("highlands", inputs, {}, {"characters": [Save.read(Save.CHARACTERS, "character_1"), Save.read(Save.CHARACTERS, "character_2")], "world": Save.read(Save.WORLDS, "world_1")})
	await _up(boot, Highlands)
	check("the Highlands open again as they were", boot.game.map.kinds == land and is_equal_approx(PlayerScript.SIZE, size))
	boot.queue_free()
	await _frames(3)


func _put(g, tile: Vector2) -> void:
	for p in g.players:
		p.global_position = tile * TILE
		p.velocity = Vector2.ZERO
		p.reset_physics_interpolation()
	g.land.jumped()
	g.solid.settle()


## Somebody goes on foot from the way in to the Hollow Oak's door by the steps the land was measured by; and no wood,
## water, rock or wall lets them through.
func _walking(g) -> void:
	var m: ForestMap = g.map
	var p = g.players[0]
	var door: Vector2i = m.places.filter(func(q): return q["id"] == "oak")[0]["door"]
	var from := m.steps([door])
	var r := m.region
	var far := func(t: Vector2i) -> int: return from[(t.y - r.position.y) * r.size.x + t.x - r.position.x] if r.has_point(t) else -1
	_put(g, m.spawn)
	await _frames(3)
	var ticks := 0
	var stuck := 0
	var was: Vector2 = p.global_position
	while Vector2i((p.global_position / TILE).floor()) != door and ticks < 60 * 150 and stuck < 90:
		var t := Vector2i((p.global_position / TILE).floor())
		for i in 3:                                      # (three steps ahead, so that corners are walked off a little)
			var best := t
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if far.call(t + d) >= 0 and (far.call(best) < 0 or far.call(t + d) < far.call(best)):
					best = t + d
			t = best
			if i == 0 and stuck > 10:
				break
		p.input.move = ((Vector2(t) + Vector2(0.5, 0.6)) * TILE - p.global_position).normalized()
		g.players[1].global_position = p.global_position      # (the squad's screen is one: nobody can be left behind)
		await physics_frame
		ticks += 1
		stuck = stuck + 1 if p.global_position.distance_to(was) < 1.0 else 0
		was = p.global_position
	p.input.move = Vector2.ZERO
	print("  on foot from the way in to the Hollow Oak: %.0f s" % (ticks / 60.0))
	check("the Hollow Oak is walked to (%s, %s)" % [p.global_position / TILE, door], Vector2i((p.global_position / TILE).floor()) == door)
	var through := 0
	for id in ["ruin", "shrine", "grove", "herbalist", "bear"]:
		for way in [Vector2.UP, Vector2.LEFT, Vector2(1, 1).normalized()]:
			_put(g, Vector2(m.places.filter(func(q): return q["id"] == id)[0]["door"]) + Vector2(0.5, 0.6))
			p.input.move = way
			g.players[1].input.move = way
			for i in 100:
				await physics_frame
				if not m.walkable(floori(p.global_position.x / TILE), floori(p.global_position.y / TILE)):
					through += 1
	for q in g.players:
		q.input.move = Vector2.ZERO
	check("nothing solid is walked into (%d ticks)" % through, through == 0)


## The map: every place on it by name and badge, opened and used with a controller, and a press goes there.
func _the_map(g) -> void:
	var pins: Array = g.charts.pins()
	check("the elves' hideout is on the map only once somebody has found it", not pins.any(func(q): return q["id"] == "hideout"))
	g.herbalist.kept["found"] = true
	pins = g.charts.pins()
	for id in Plan.PLACES:
		check("%s is on the map" % id, pins.any(func(q): return q["id"] == id and q["icon"]))
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_RIGHT_STICK
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(40)
	check("a controller's held stick opens the map", g.charts.is_open)
	for pin in pins.filter(func(q): return q["icon"]).slice(0, 6):
		if not g.charts.is_open:
			g.charts.open()
			await _frames(12)
		g.charts.point = pin["at"]
		check("the pointer over %s says so" % pin["text"], g.charts.pointed(pins, pin["at"]).get("text", "") == pin["text"])
		var a := InputEventJoypadButton.new()
		a.button_index = JOY_BUTTON_A
		a.pressed = true
		Input.parse_input_event(a)
		await _frames(4)
		var place: Array = g.map.places.filter(func(q): return q["id"] == pin["id"])
		var t: Vector2 = g.players[0].global_position / TILE
		check("a press goes to %s (%s)" % [pin["text"], t], not g.charts.is_open and g.map.walkable(floori(t.x), floori(t.y)) and (place.is_empty() or t.distance_to(Vector2(place[0]["at"])) < 14.0))
