extends SceneTree
## ANOTHER BIOME LAID WHILE THE GAME RUNS (scripts/highlands/biomes.gd): the same as one that is laid as the world is opened, tile by
## tile; its own changes kept with it; and saving, closing, falling and travelling in the middle of it. For two players:
## tests/online_biomes.gd. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/biomes.gd [-- only=laid,middle,quit,places]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Opening := preload("res://scripts/highlands/opening.gd")
const Save := preload("res://scripts/save.gd")
const Breath := preload("res://scripts/breath.gd")
const TILE := 32.0
const SEED := 7

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.substr(5) if a.begins_with("only=") else only
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0                   # (but for `_quit`)
	for part: Array in [["laid", _laid], ["middle", _middle], ["quit", _quit], ["places", _places]]:
		if only == "" or part[0] in only.split(","):
			await (part[1] as Callable).call()
	Biomes.ON = false
	print("%s  %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(world := {}, there := true):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = SEED
	g.world_save = world
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	if there:
		root.add_child(g)
		g.players[0].unhurt = true
	return g


## What a world's file would hold, read back from its words.
func _saved(g) -> Dictionary:
	g.world_save["id"] = "test"
	g.world_save["unsaved"] = false
	var d: Dictionary = JSON.parse_string(Save.text_of(g._world_now()))
	d.erase("id")
	return d


func _shut(g) -> void:
	g.world_save = {}
	g.characters = []
	g.free()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Until biome `b` is at `state` (its thread takes real seconds, whatever the game's clock says).
func _until(b: Dictionary, state: String) -> bool:
	var from := Time.get_ticks_msec()
	while b["state"] != state and Time.get_ticks_msec() - from < 60000:
		await physics_frame
	return b["state"] == state


func _under(b: Dictionary, tiles: int) -> Vector2:
	return Vector2(b["box"].get_center().x, b["box"].end.y + tiles) * TILE


## Every tile of the box as `m` has it: what it is, and what shuts it.
func _ground(m: LandMap, box: Rect2i) -> String:
	var out := PackedByteArray()
	for y in range(box.position.y, box.end.y):
		var i := LandMap.key(box.position.x, y)
		out.append_array(m.kinds.slice(i, i + box.size.x))
		out.append_array(m.thick.slice(i, i + box.size.x))
	return out.hex_encode().md5_text()


func _stands(m: LandMap, box: Rect2i) -> Array:
	var out: Array = m.things.filter(func(t): return box.has_point(Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4))).map(func(t): return "%s %d %d %s" % [t["n"], t["x"], t["y"], t["f"]])
	out.sort()
	return out


## The ways as the enemies know them: which tiles are shut, and which free ground hangs together (each stretch by its first tile).
func _ways(nav, box: Rect2i) -> Array:
	var shut := PackedByteArray()
	var hang := PackedInt32Array()
	var firsts := {}
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var t := Vector2i(x, y)
			shut.append(1 if nav.grid.is_point_solid(t) else 0)
			var l: int = nav.label[nav._at(t)]
			l = nav._find(l) if l > 0 else 0
			if l > 0 and not firsts.has(l):
				firsts[l] = LandMap.key(x, y)
			hang.append(firsts.get(l, -1))
	return [shut, hang]


func _boxes(g) -> Array:
	g.solid.settle()
	var out: Array = []
	for key in g.solid.bodies:
		out.append([g.solid.bodies[key]["at"], g.solid.bodies[key]["boxes"]])
	out.sort()
	return out


# --- Laid while it runs, and laid as a world is opened ---------------------------------------------------------------------

func _laid() -> void:
	Biomes.ON = false
	var plain = _game()
	var mark: int = plain.map.mark()
	_check(plain.map.lands.is_empty() and plain.map.thick.is_empty() and not _saved(plain).has("biomes"), "a world without other biomes is as it was")
	var region: Rect2i = plain.map.region
	var highlands := _own_ground(plain.map, region)
	var odd := {"seed": SEED, "count": 2, "land": Highlands.WorldGen.GEN, "form": plain.map.form, "biomes": {"forest": {"form": 1, "at": [1, 2], "changes": {}}, "later": 5}}
	_shut(plain)
	var kept = _game(odd)
	_check(JSON.stringify(_saved(kept).get("biomes")) == JSON.stringify(JSON.parse_string(JSON.stringify(odd["biomes"]))), "a game without other biomes leaves alone what a save says of them")
	_shut(kept)
	Biomes.ON = true

	var a = _game()
	var b: Dictionary = a.biomes.all[0]
	var box: Rect2i = b["box"]
	_check(LandMap.WHOLE.encloses(box) and not box.intersects(a.map.region) and posmod(box.position.x, 16) == 0 and posmod(box.position.y, 16) == 0, "the forest's ground %s lies on the land, clear of the Highlands %s" % [box, region])
	_check(a.map.mark() != 0 and _own_ground(a.map, region) == highlands and mark != 0, "the Highlands are tile for tile as without it")
	await _frames(40)
	_check(b["state"] == "far" and b["job"] == null, "nobody is near: nothing is made")
	var rock := Vector2i(box.get_center())
	_check(a.map.is_rock(rock.x, rock.y) and a.map.fixed(rock.x, rock.y) and not a.map.walkable(rock.x, rock.y), "until then it is rock that nobody digs")
	a.players[0].global_position = _under(b, 100)
	await _frames(3)
	_check(b["state"] == "laying", "somebody within %d tiles: it is laid" % int(Biomes.NEAR))
	var before: String = _ground(a.map, box)
	var came: Array = []
	a.biomes.came.connect(func(id): came.append(id))
	a.foes.nav.labels()
	var once: float = a.foes.nav.labelled_ms
	_check(await _until(b, "in") and _ground(a.map, box) != "" and came.is_empty(), "every computer is ready: it is put in, row by row")
	_check(await _until(b, "here") and came == ["forest"] and _ground(a.map, box) != before, "and then it is there")
	var nav = a.foes.nav
	var step_by_step := _ways(nav, nav.region)
	var trusted: bool = nav.labels_ok
	nav.labels()
	_check(trusted and _ways(nav, nav.region) == step_by_step, "the ways through all the land, joined up row by row, are as when worked out whole (%.0f ms, %.0f with it)" % [once, nav.labelled_ms])
	var alone := ForestGen.make(SEED, b["at"])
	_check(_ground(a.map, box) == _ground(alone, box) and _stands(a.map, box) == _stands(alone, box) and _stands(alone, box).size() > 60, "the very land its number gives (%d trees to fell)" % alone.things.size())
	_check(_own_ground(a.map, region) == highlands, "the Highlands' tiles are still exactly where they were")
	_check(not _saved(a).has("biomes"), "nobody has set foot in it: the save says nothing of it")
	await _deeds(a, b)
	var d := _saved(a)
	var said: Dictionary = d["biomes"]["forest"]
	_check(said["at"] == [float(box.position.x), float(box.position.y)] and int(said["form"]) == Biomes.FORM and said["changes"]["dug"].size() == 3 and said["changes"]["gone"].size() == 1, "somebody has: it keeps where it lies, its form, what was dug and what was felled")
	_check(not d["dug"].any(func(i): return box.has_point(LandMap.tile(int(i)))) and not d["gone"].has(said["changes"]["gone"][0]), "and the Highlands' own list has none of it")

	var c = _game(d.duplicate(true))
	var e: Dictionary = c.biomes.all[0]
	_check(e["state"] == "here" and e["been"] and e["box"] == box, "opened again, it is there from the start")
	c.players[0].global_position = a.players[0].global_position
	await _frames(20)
	_check(_ground(c.map, box) == _ground(a.map, box), "the same ground, dug and all, as when it was laid while the game ran")
	_check(_stands(c.map, box) == _stands(a.map, box), "the same trees stand on it")
	a.foes.nav.labels()
	c.foes.nav.labels()
	_check(_ways(c.foes.nav, box) == _ways(a.foes.nav, box), "the enemies know the same ways through it")
	_check(_boxes(c) == _boxes(a) and _boxes(a).size() > 6, "the same things stop you")
	var same := true
	for name: String in a.biomes.all[0]["view"].looks.fields:
		same = same and a.biomes.all[0]["view"].looks.fields[name].get_data() == c.biomes.all[0]["view"].looks.fields[name].get_data()
	_check(same and not a.biomes.all[0]["view"].chunks.is_empty(), "and it looks the same")
	_check(JSON.stringify(_saved(c)["biomes"]) == JSON.stringify(d["biomes"]), "saved again it says the same")
	_shut(a)
	_shut(c)
	await _elsewhere(d, box)


## Something is dug and felled in it, by somebody who stands there.
func _deeds(g, b: Dictionary) -> void:
	var m: LandMap = g.map
	var own: ForestMap = b["own"]
	var dug := 0
	for y in range(b["box"].position.y, b["box"].end.y):
		for x in range(b["box"].position.x, b["box"].end.x):
			if dug < 3 and m.is_rock(x, y) and not m.fixed(x, y) and m.walkable(x, y + 1):
				g.players[0].global_position = (Vector2(x, y) + Vector2(0.5, 1.5)) * TILE
				m.dig(x, y)
				g.foes.nav.tile_changed(Vector2i(x, y))
				b["view"].dug_now(Vector2i(x, y))
				b["view"].changed(Vector2i(x, y))
				dug += 1
	_check(dug == 3 and own.dug.size() == 3, "its rock can be dug, and its own map knows")
	m.remove_thing(own.things[0])
	await _frames(20)


## The Highlands' own tiles, whatever lies round them.
func _own_ground(m: LandMap, region: Rect2i) -> String:
	var out := PackedByteArray()
	for y in range(region.position.y, region.end.y):
		var i := LandMap.key(region.position.x, y)
		out.append_array(m.kinds.slice(i, i + region.size.x))
	return out.hex_encode().md5_text() + str(m.things.filter(func(t): return region.has_point(Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4))).size())


## A save whose place for it can't be right any more.
func _elsewhere(d: Dictionary, box: Rect2i) -> void:
	var bad := d.duplicate(true)
	bad["biomes"]["forest"]["at"] = [320.0, 320.0]
	var g = _game(bad)
	_check(g.biomes.all[0]["box"] == box and g.biomes.all[0]["state"] == "far", "a save that puts it where the Highlands are: it lies where a new one would, untouched")
	_shut(g)


# --- In the middle of it ---------------------------------------------------------------------------------------------------

func _middle() -> void:
	# Saving, while it is laid and while it is put in.
	var g = _game()
	var b: Dictionary = g.biomes.all[0]
	var p = g.players[0]
	g.map.dig(g.map.mouth.x + 9, g.map.mouth.y - 3)
	await _frames(5)
	var before := _saved(g)
	p.global_position = _under(b, 90)
	await _frames(2)
	_check(b["state"] == "laying" and _alike(_saved(g), before), "a save in the middle of the laying is the save of before")
	# Falling in the middle.
	var home: Vector2 = p.spawn_point
	p.unhurt = false
	p.take_damage(100000.0, p.global_position + Vector2(10, 0))
	await _frames(400)
	_check(p.global_position.distance_to(home) < 200.0 and p.hp > 0.0, "somebody who falls meanwhile wakes at the cave mouth")
	p.unhurt = true
	_check(await _until(b, "in"), "and it goes on")
	before = _saved(g)
	await _frames(12)
	_check(b["state"] == "in" and b["row"] > 0 and b["row"] < b["box"].size.y and _alike(_saved(g), before), "a save with %d of its %d rows in is the save of before, too" % [b["row"], b["box"].size.y])
	var half := _saved(g)
	# Carried off to the other end of the land while the rows go in (a waystone, the lab's map).
	p.global_position = Vector2(g.map.region.end.x - 40, g.map.region.end.y - 40) * TILE
	_check(await _until(b, "here"), "somebody carried off to the far end of the land: it is put in to the end")
	var whole := _ground(g.map, b["box"])
	_shut(g)
	# The world as it was saved in the middle: the forest is laid again when somebody comes.
	g = _game(half)
	b = g.biomes.all[0]
	_check(b["state"] == "far", "a world saved in the middle opens as if nobody had come")
	g.players[0].global_position = _under(b, 90)
	_check(await _until(b, "here") and _ground(g.map, b["box"]) == whole, "and gets the same forest when somebody does")
	_shut(g)


func _alike(a: Dictionary, b: Dictionary) -> bool:
	for d: Dictionary in [a, b]:
		for k in ["day", "age", "played", "seconds", "seen", "map_seen"]:
			d.erase(k)
	return JSON.stringify(a) == JSON.stringify(b)


# --- Closing in the middle -------------------------------------------------------------------------------------------------

func _quit() -> void:
	var worst := 0
	for wait: int in [0, 400, 1200, 2200, 3000, 3600, 8000]:
		Breath.REST = 2.0 if wait == 8000 else 0.0
		var g = _game()
		var b: Dictionary = g.biomes.all[0]
		g.players[0].global_position = _under(b, 90)
		await _frames(2)
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < wait and b["state"] == "laying":
			await physics_frame
		from = Time.get_ticks_msec()
		_shut(g)
		worst = maxi(worst, Time.get_ticks_msec() - from)
	_check(worst < 3000, "a world closed at any moment of it is closed in %d ms at the most" % worst)
	Breath.REST = 0.0
	var g2 = _game()
	var b2: Dictionary = g2.biomes.all[0]
	g2.players[0].global_position = _under(b2, 90)
	await _until(b2, "in")
	await _frames(5)
	_shut(g2)
	_check(true, "and with half its rows in")
	# A world with the forest in it, given up while it is being opened.
	var saved := {"seed": SEED, "count": 2, "land": Highlands.WorldGen.GEN, "form": b2["form"] + 1, "biomes": {"forest": {"form": 1, "at": [b2["box"].position.x, b2["box"].position.y], "changes": {}}}}
	var g3 = _game(saved, false)
	var job := Opening.new()
	job.start(g3)
	OS.delay_msec(2500)
	job.abandon()
	_check(job._thread == null and g3.biome_plan.all(func(b): return b["job"] == null or b["job"].map == null or b["state"] == "here"), "a world given up while it opens leaves nothing running")
	g3.free()


# --- Where it lies ---------------------------------------------------------------------------------------------------------

func _places() -> void:
	for region: Rect2i in [Rect2i(152, 106, 464, 510), Rect2i(56, 40, 660, 660), Rect2i(80, 63, 610, 600)]:
		for mid: int in [region.position.x + 10, region.get_center().x, region.end.x - 10]:
			var m := LandMap.new()
			m.region = region
			var list := Biomes.plan(m, {"ok": true, "yard": Rect2i(mid - 20, region.position.y, 40, 60)}, {})
			var box: Rect2i = list[0]["box"]
			_check(LandMap.WHOLE.encloses(box) and not box.intersects(region) and absi(box.get_center().x - mid) <= 16 and region.position.y - box.end.y < 16, "Highlands %s, the Scrapyard at %d: the forest lies at %s" % [region, mid, box])
