extends SceneTree
## ANOTHER BIOME LAID WHILE THE GAME RUNS (scripts/highlands/biomes.gd): the same as one that is laid as the world is opened, tile by
## tile; its own changes kept with it; and saving, closing, falling and travelling in the middle of it. For two players:
## tests/online_biomes.gd. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/biomes.gd [-- only=laid,middle,quit,places,ways,homes,stays,edge,map] [seeds=7,1]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Opening := preload("res://scripts/highlands/opening.gd")
const Save := preload("res://scripts/save.gd")
const Ways := preload("res://scripts/highlands/forest_ways.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const Spots := preload("res://tests/forest_spots.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const StuckGoblin := preload("res://scripts/forest/stuck_goblin.gd")
const ForestLife := preload("res://scripts/forest/forest_life.gd")
const ForestPlan := preload("res://scripts/forest/forest_plan.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const Breath := preload("res://scripts/breath.gd")
const Light := preload("res://scripts/highlands/greenwood_light.gd")
const TILE := 32.0
const SEED := 7

var fails := 0
var checks := 0
var seeds := [7, 424242, 12345, 1, 88, 303]
var _tiles_before := ""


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
		if a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(n): return int(n))
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0                   # (but for `_quit`)
	for part: Array in [["laid", _laid], ["middle", _middle], ["quit", _quit], ["places", _places], ["ways", _ways_there], ["homes", _homes], ["stays", _stays], ["edge", _edge], ["map", _map]]:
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


## So many tiles before the forest's edge, on the Highlands' side of it.
func _under(b: Dictionary, tiles: int) -> Vector2:
	return Spots.by_way(b, tiles) * TILE


## The trees and stones that stand on its ground.
func _stands(m: LandMap, b: Dictionary) -> Array:
	var out: Array = m.things.filter(func(t): return Spots.owns(b, Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4))).map(func(t): return "%s %d %d %s" % [t["n"], t["x"], t["y"], t["f"]])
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
			l = nav._find(l) if l > 0 and shut[-1] == 0 else 0          # (what a shut tile once belonged to makes no odds)
			if l > 0 and not firsts.has(l):
				firsts[l] = LandMap.key(x, y)
			hang.append(firsts.get(l, -1))
	return [shut, hang]


## (For whoever mends it: where two readings of the ways first differ.)
func _first_other(one: Array, two: Array, box: Rect2i) -> void:
	for k in 2:
		var n := 0
		for i in one[k].size():
			if one[k][i] != two[k][i]:
				n += 1
				if n < 4:
					print("  %s at %s: %d and %d" % [["shut", "stretch"][k], box.position + Vector2i(i % box.size.x, i / box.size.x), one[k][i], two[k][i]])
		print("  %s: %d tiles differ" % [["shut", "stretch"][k], n])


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
	var before_it: PackedByteArray = plain.map.kinds.duplicate()
	var odd := {"seed": SEED, "count": 2, "land": Highlands.WorldGen.GEN, "form": plain.map.form, "biomes": {"forest": {"form": 1, "at": [1, 2], "changes": {}}, "later": 5}}
	_shut(plain)
	var kept = _game(odd)
	_check(JSON.stringify(_saved(kept).get("biomes")) == JSON.stringify(JSON.parse_string(JSON.stringify(odd["biomes"]))), "a game without other biomes leaves alone what a save says of them")
	_shut(kept)
	Biomes.ON = true

	var a = _game()
	var b: Dictionary = a.biomes.all[0]
	var box: Rect2i = b["box"]
	_check(LandMap.WHOLE.encloses(box) and _beside(before_it, b["shape"]), "the forest's ground %s lies on the land, on rock where the Highlands %s have nothing open" % [box, region])
	var highlands_now := _own_ground(a.map, region)
	_check(a.map.mark() != 0 and highlands_now != highlands and mark != 0, "there are ways through the Highlands' rock now")
	await _frames(40)
	_check(b["state"] == "far" and b["job"] == null, "nobody is near: nothing is made")
	var rock := Vector2i(Spots.middle(b))
	_check(a.map.is_rock(rock.x, rock.y) and a.map.fixed(rock.x, rock.y) and not a.map.walkable(rock.x, rock.y), "until then it is rock that nobody digs")
	_check(_saved(a)["biomes"]["forest"].keys() == ["rim", "way"], "and the save says no more of it than how far out the Highlands go, and the way it lies")
	_tiles_before = _tiles(a.map, region, b)
	a.players[0].global_position = _under(b, 100)
	await _frames(3)
	_check(b["state"] == "laying", "somebody within %d tiles: it is laid" % int(Biomes.NEAR))
	var before: String = Spots.ground(a.map, b)
	var came: Array = []
	a.biomes.came.connect(func(id): came.append(id))
	a.foes.nav.labels()
	var once: float = a.foes.nav.labelled_ms
	_check(await _until(b, "in") and Spots.ground(a.map, b) != "" and came.is_empty(), "every computer is ready: it is put in, row by row")
	_check(await _until(b, "here") and came == ["forest"] and Spots.ground(a.map, b) != before, "and then it is there")
	var nav = a.foes.nav
	var step_by_step := _ways(nav, nav.region)
	var trusted: bool = nav.labels_ok
	nav.labels()
	if _ways(nav, nav.region) != step_by_step:
		_first_other(step_by_step, _ways(nav, nav.region), nav.region)
	_check(trusted and _ways(nav, nav.region) == step_by_step, "the ways through all the land, joined up row by row, are as when worked out whole (%.0f ms, %.0f with it)" % [once, nav.labelled_ms] + ("" if trusted else " (they were not trusted)"))
	var alone := ForestGen.make(SEED, b["shape"].twin(), [], b["ways"].map(Ways.gate_of))
	StuckGoblin.lay(alone, null, HerbPlan.make(alone).get("trails", []))     # (and the goblin in his roots in it: forest_job.gd)
	_check(Spots.ground(a.map, b) == Spots.ground(alone, b) and _stands(a.map, b) == _stands(alone, b) and _stands(alone, b).size() > 60, "the very land its number gives (%d trees to fell)" % alone.things.size())
	_check(_tiles(a.map, region, b) == _tiles_before, "the Highlands' tiles are still exactly where they were")
	_check(_saved(a)["biomes"]["forest"].keys() == ["form", "rim", "way", "ways"], "nobody has set foot in it: the save says only where it lies, its form, and its ways")
	await _deeds(a, b)
	var d := _saved(a)
	var said: Dictionary = d["biomes"]["forest"]
	_check(said["rim"].size() == Shape.RIMS and int(said["way"]) == b["way"] and int(said["form"]) == Biomes.FORM and said["ways"].size() == b["ways"].size() and said["changes"]["dug"].size() == 3 and said["changes"]["gone"].size() == 1, "somebody has: it keeps where it lies, its form, what was dug and what was felled")
	_check(not d["dug"].any(func(i): return Spots.owns(b, LandMap.tile(int(i)))) and not d["gone"].has(said["changes"]["gone"][0]), "and the Highlands' own list has none of it")

	var c = _game(d.duplicate(true))
	var e: Dictionary = c.biomes.all[0]
	_check(e["state"] == "here" and e["been"] and e["box"] == box, "opened again, it is there from the start")
	c.players[0].global_position = a.players[0].global_position
	await _frames(20)
	_check(Spots.ground(c.map, e) == Spots.ground(a.map, b), "the same ground, dug and all, as when it was laid while the game ran")
	_check(_stands(c.map, e) == _stands(a.map, b), "the same trees stand on it")
	a.foes.nav.labels()
	c.foes.nav.labels()
	if _ways(c.foes.nav, box) != _ways(a.foes.nav, box):
		_first_other(_ways(a.foes.nav, box), _ways(c.foes.nav, box), box)
	_check(_ways(c.foes.nav, box) == _ways(a.foes.nav, box), "the enemies know the same ways through it")
	_check(_boxes(c) == _boxes(a) and _boxes(a).size() > 6, "the same things stop you")
	var same := true
	for name: String in a.biomes.all[0]["view"].looks.fields:
		var alike: bool = a.biomes.all[0]["view"].looks.fields[name].get_data() == c.biomes.all[0]["view"].looks.fields[name].get_data()
		same = same and alike
		if not alike:
			_print_other(name, a.biomes.all[0]["view"].looks.fields[name], c.biomes.all[0]["view"].looks.fields[name])
	_check(same and not a.biomes.all[0]["view"].chunks.is_empty(), "and it looks the same")
	_check(JSON.stringify(_saved(c)["biomes"]) == JSON.stringify(d["biomes"]), "saved again it says the same")
	_shut(a)
	_shut(c)
	await _elsewhere(d)


## Something is dug and felled in it, by somebody who stands there.
func _deeds(g, b: Dictionary) -> void:
	var m: LandMap = g.map
	var own: ForestMap = b["own"]
	var dug := 0
	for y in range(b["box"].position.y, b["box"].end.y):
		for x in range(b["box"].position.x, b["box"].end.x):
			if dug < 3 and Spots.owns(b, Vector2i(x, y)) and m.is_rock(x, y) and not m.fixed(x, y) and m.walkable(x, y + 1):
				g.players[0].global_position = (Vector2(x, y) + Vector2(0.5, 1.5)) * TILE
				m.dig(x, y)
				g.foes.nav.tile_changed(Vector2i(x, y))
				b["view"].dug_now(Vector2i(x, y))
				b["view"].changed(Vector2i(x, y))
				dug += 1
	_check(dug == 3 and own.dug.size() == 3, "its rock can be dug, and its own map knows")
	var tree: Dictionary = own.things[0]
	m.remove_thing(tree)
	g.foes.nav.things_changed(Vector2(tree["x"], tree["y"]))
	await _frames(20)


## The tiles of the Highlands alone (the forest lies on the rock at their edge).
func _tiles(m: LandMap, region: Rect2i, b: Dictionary) -> String:
	var out := PackedByteArray()
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if not Spots.owns(b, Vector2i(x, y)):
				out.append(m.kinds[LandMap.key(x, y)])
	return out.hex_encode().md5_text()


## Is there nothing but plain rock where the forest is to lie, and some tiles round it?
func _beside(kinds: PackedByteArray, shape: Shape) -> bool:
	for y in range(shape.box.position.y, shape.box.end.y):
		for run: Vector2i in shape.runs(y):
			for x in range(run.x, run.y):
				if kinds[LandMap.key(x, y)] != LandMap.ROCK:
					return false
			for d: Vector2i in [Vector2i(run.x - 3, 0), Vector2i(run.y + 2, 0), Vector2i(run.x, -3), Vector2i(run.y - 1, 3)]:
				if LandMap.WHOLE.has_point(Vector2i(d.x, y + d.y)) and kinds[LandMap.key(d.x, y + d.y)] != LandMap.ROCK:
					return false
	return true


## The Highlands' own tiles, whatever lies round them.
func _own_ground(m: LandMap, region: Rect2i) -> String:
	var out := PackedByteArray()
	for y in range(region.position.y, region.end.y):
		var i := LandMap.key(region.position.x, y)
		out.append_array(m.kinds.slice(i, i + region.size.x))
	return out.hex_encode().md5_text() + str(m.things.filter(func(t): return region.has_point(Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4))).size())


## A save whose place for it can't be right any more.
func _elsewhere(d: Dictionary) -> void:
	var bad := d.duplicate(true)
	bad["biomes"]["forest"]["rim"][7] = 3.0
	var g = _game(bad)
	_check(g.biomes.all[0]["rim"][7] > Biomes.RIM_LEAST and g.biomes.all[0]["state"] == "far" and not g.biomes.all[0]["been"], "a save that puts it into the middle of the Highlands: it is worked out anew, untouched")
	_shut(g)
	# Laid by a newer game, in a form this one does not know: it stays shut, and the save as it is.
	var newer := d.duplicate(true)
	newer["biomes"]["forest"]["form"] = 99.0
	g = _game(newer)
	var b: Dictionary = g.biomes.all[0]
	g.players[0].global_position = _under(b, 20)
	await _frames(30)
	_check(b["state"] == "unknown" and b["job"] == null and JSON.stringify(_saved(g)["biomes"]) == JSON.stringify(newer["biomes"]), "a forest in a form that this game does not know is not laid, and its save is left as it is")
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
	var whole := Spots.ground(g.map, b)
	_shut(g)
	# The world as it was saved in the middle: the forest is laid again when somebody comes.
	g = _game(half)
	b = g.biomes.all[0]
	_check(b["state"] == "far", "a world saved in the middle opens as if nobody had come")
	g.players[0].global_position = _under(b, 90)
	_check(await _until(b, "here") and Spots.ground(g.map, b) == whole, "and gets the same forest when somebody does")
	_shut(g)


func _alike(a: Dictionary, b: Dictionary) -> bool:
	for d: Dictionary in [a, b]:
		if d.has("biomes") and not d["biomes"]["forest"].has("changes"):
			d.erase("biomes")                  # (that somebody has been near it, no more)
		for k in ["day", "age", "played", "seconds", "seen", "map_seen"]:
			d.erase(k)
	return JSON.stringify(a) == JSON.stringify(b)


# --- The ways to it ----------------------------------------------------------------------------------------------------------

## What the Highlands have in a world with number `number`, laid as they are without other biomes and then with the ways.
func _ways_in(number: int, form: int, saved := {}) -> Array:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = number
	if form > 0:
		g.world_save = {"seed": number, "count": 2, "land": Highlands.WorldGen.GEN, "form": form}
	if not saved.is_empty():
		g.world_save = saved
	g.with_events = false
	g.welcome = false
	g.begin()
	g.lay_land()
	return [g, g.biome_plan[0] if not g.biome_plan.is_empty() else {}]


## Many worlds, of every form a world was ever laid in.
func _ways_there() -> void:
	await _shut_in()
	var worst := {"ways": 9, "long": 0.0, "same": 0, "empty": 0, "cut": 0, "yard": 0, "hidden": 0, "changed": 0, "twice": 0, "most": 0}
	var n := 0
	for number: int in seeds:
		for form: int in [0, 1, 2]:
			if form > 0 and n % 3 != 0:
				continue
			Biomes.ON = false
			var plain = _ways_in(number, form)[0]
			Biomes.ON = true
			var both := _ways_in(number, form)
			var g = both[0]
			var b: Dictionary = both[1]
			worst["ways"] = mini(worst["ways"], b["ways"].size())
			worst["most"] = maxi(worst["most"], b["ways"].size())
			_way_by_way(g, plain, b, worst)
			if b["ways"].size() < 4:
				print("  world %d, form %d: only %d ways" % [number, form, b["ways"].size()])
			for it in [g, plain]:
				it.free()
		n += 1
	_check(worst["ways"] >= 4, "%d worlds: at least %d ways into the forest in each" % [n, worst["ways"]])
	_check(worst["cut"] == 0, "every one of them can be walked from the cave to the fall of rock, and nothing but that shuts it (%d cannot)" % worst["cut"])
	_check(worst["yard"] == 0, "none goes through the Scrapyard (%d tiles)" % worst["yard"])
	_check(worst["hidden"] == 0, "nor through a hidden room or by a buried Forge Spark, and no granite is left where one is open (%d tiles)" % worst["hidden"])
	_check(worst["changed"] == 0, "nothing that was open before is changed: only rock is opened (%d tiles)" % worst["changed"])
	_check(worst["same"] == 0 and worst["empty"] == 0, "every open place on them holds something, no two in a row the same (%d, %d)" % [worst["empty"], worst["same"]])
	_check(worst["long"] < 26.0, "never more than %.0f tiles from one to the next" % worst["long"])
	_check(worst["twice"] == 0 and worst["most"] >= 4, "no two chests of a world have the same number, the forest's own among them, with %d ways too" % worst["most"])


func _way_by_way(g, plain, b: Dictionary, worst: Dictionary) -> void:
	var m: LandMap = g.map
	var yard: Rect2i = g.crown_plan["yard"]
	var stones: Array = b["stones"]
	var before := _free_from(m, stones)
	var after := _free_from(m, [])
	for w in b["ways"]:
		var line: Array = w["line"]
		var row := func(k: int) -> Vector2i: return Vector2i(line[0]) + Ways.out_of(line) * k      # (so many tiles out of the forest)
		if not before.has(Vector2i(line[2])) or before.has(row.call(3)) or not after.has(row.call(1)):
			worst["cut"] += 1
			print("  world %d, form %d, way %d: from the cave to its last place %s, past the rock %s, once it is gone %s, %s" % [g.world_seed, m.form, b["ways"].find(w), before.has(Vector2i(line[2])), before.has(row.call(3)), after.has(row.call(1)), line])
		var last: Array = []
		for i in range(2, line.size()):
			worst["long"] = maxf(worst["long"], line[i].distance_to(line[i - 1])) if i > 2 else worst["long"]
			if i < line.size() - 1:
				var what := _lies(g, line[i])
				var same := what.size() == 1 and what == last
				worst["empty"] += 1 if what.is_empty() else 0
				worst["same"] += 1 if same else 0
				if what.is_empty() or same:
					print("  world %d, form %d, way %d, place %d at %s: '%s' after '%s'" % [g.world_seed, m.form, b["ways"].find(w), i, line[i], what, last])
				last = what
	var hidden := {}
	for v in m.veils:
		for i in v["tiles"]:
			hidden[LandMap.tile(i)] = true
	for spot in g.spark_plan["spots"]:
		for n in 25:
			hidden[spot["tile"] + Vector2i(n % 5 - 2, n / 5 - 2)] = true
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			var i := LandMap.key(x, y)
			if m.kinds[i] != plain.map.kinds[i]:
				worst["changed"] += 0 if LandMap.rocky(plain.map.kinds[i]) else 1
				worst["yard"] += 1 if yard.has_point(Vector2i(x, y)) else 0
				worst["hidden"] += 1 if hidden.has(Vector2i(x, y)) or m.granite.has(i) else 0
	var ids := {}
	var woods := ForestMap.new(true, Shape.alone(1))            # (as many chests as a forest has things to find)
	for k in 300:
		woods.spots.append({"kind": "chest", "at": Vector2i(k, 5), "where": "glade", "what": ""})
	for c in g.chest_plan + ForestLife.chests(woods, 1):
		worst["twice"] += 1 if ids.has(c["id"]) else 0
		ids[c["id"]] = true


## What is to be found within a place's walls: a creature, a chest, ore, a tarn, heather, a stone.
## (All of it: a vein goes some way up from its wall, and can be seen from the next place too.)
func _lies(g, at: Vector2) -> Array:
	var out: Array = []
	for f in g.foe_groups:
		if (f["home"] as Vector2).distance_to(at) < 3.0:
			out.append(f["what"])
	for c in g.chest_plan:
		if Vector2(c["tile"]).distance_to(at) < 8.0:
			out.append("chest" if c["id"] >= Ways.Finds.CHEST_ID else "the Highlands' chest")
	var kinds := {}
	for y in range(int(at.y) - 12, int(at.y) + 7):
		for x in range(int(at.x) - 9, int(at.x) + 10):
			kinds[g.map.kind(x, y)] = true
	for k: Array in [[LandMap.TIN, "ore"], [LandMap.COPPER, "ore"], [LandMap.WATER, "tarn"], [LandMap.HEATH, "heath"]]:
		if kinds.has(k[0]) and not k[1] in out:
			out.append(k[1])
	for t in g.map.things:
		if not "cairn" in out and Vector2(t["x"], t["y"]).distance_to(at * 16.0) < 160.0 and (str(t["n"]).begins_with("cairn") or str(t["n"]).begins_with("stone_")):
			out.append("cairn")
	return out


## Every tile that can be walked to from the cave, with `stones` in the way.
func _free_from(m: LandMap, stones: Array) -> Dictionary:
	var shut := {}
	for t in stones:
		var at := LandMap.tile_at(t["x"], t["y"])
		shut[at] = true
	var out := {Vector2i(m.spawn.floor()): true}
	var line: Array = out.keys()
	while not line.is_empty():
		var c: Vector2i = line.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var to := c + d
			if not out.has(to) and m.walkable(to.x, to.y) and not shut.has(to):
				out[to] = true
				line.append(to)
	return out


## Somebody runs along a way before the forest is there: the boulders stop them, wherever they try; and once it is, they walk on.
func _shut_in() -> void:
	Biomes.NEAR = -1.0
	var g = _game()
	var b: Dictionary = g.biomes.all[0]
	var p = g.players[0]
	var through := 0
	for k in b["ways"].size():
		var out: Vector2 = Ways.gate_of(b["ways"][k])["out"]
		for side in range(-5, 6):
			var from := Vector2i((Spots.by_way(b, 6.0, k) + out.orthogonal().abs() * side).floor())
			if not g.map.walkable(from.x, from.y):
				continue
			p.global_position = (Vector2(from) + Vector2(0.5, 0.5)) * TILE
			await _run_in(p, out, 100)
			through += 1 if (Spots.by_way(b, 0.5, k) - p.global_position / TILE).dot(out) > 0.0 else 0
	var live: Array = range(g.foes.plan.size()).filter(func(i): return g.foes.plan[i]["id"] == i and b["ways"].any(func(w): return w["line"].has(g.foes.plan[i]["home"])))
	_check(live.size() == g.way_groups.size() and live.size() > 2, "%d groups of creatures live along them" % live.size())
	g.foes.on = true
	p.global_position = (g.foes.plan[live[0]]["home"] + Vector2(0.5, 3.5)) * TILE
	await _frames(60)
	_check(g.foes.packs.has(live[0]) and not g.foes.packs[live[0]].living().is_empty(), "and are there when somebody comes by")
	g.foes.on = false
	_check(through == 0, "until the forest is there its ways are shut by fallen rock (%d got through)" % through)
	Biomes.NEAR = 190.0
	var ways: Array = b["ways"]
	p.global_position = (Spots.by_way(b, 6.0) + Vector2(0.5, 0.5)) * TILE
	_check(await _until(b, "here") and b["stones"].is_empty(), "once it is, they give way")
	var nav = g.foes.nav
	var home := Vector2i(g.map.spawn.floor())
	var in_it := 0
	for k in ways.size():
		in_it += 1 if nav.joined(home, nav.nearest_free(Vector2i(Spots.by_way(b, -7.0, k)), 3)) else 0
	_check(in_it == ways.size(), "and from the cave there is a way into the forest by each of its %d ways in (%d)" % [ways.size(), in_it])
	var lost := 0
	for place in b["own"].places:
		lost += 0 if place["shut"] or nav.joined(home, place["door"]) else 1         # (one of them lies behind roots)
	_check(lost == 0, "and on to every place in it (%d of %d not)" % [lost, b["own"].places.size()])
	var out0: Vector2 = Ways.gate_of(ways[0])["out"]
	p.global_position = (Spots.by_way(b, 6.0) + Vector2(0.5, 0.5)) * TILE
	await _run_in(p, out0, 200)
	_check((Spots.by_way(b, 0.0) - p.global_position / TILE).dot(out0) > 2.0, "somebody who waited there runs on in")
	_shut(g)


func _run_in(p, out: Vector2, n: int) -> void:
	p.input.move = -out
	await _frames(n)
	p.input.move = Vector2.ZERO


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
	var g2_form: int = g2.map.form
	_shut(g2)
	_check(true, "and with half its rows in")
	# A world with the forest in it, given up while it is being opened.
	var saved := {"seed": SEED, "count": 2, "land": Highlands.WorldGen.GEN, "form": g2_form, "biomes": {"forest": {"form": 1, "rim": Array(b2["rim"]), "way": b2["way"], "ways": Ways.words(b2["ways"]), "changes": {}}}}
	var g3 = _game(saved, false)
	var job := Opening.new()
	job.start(g3)
	OS.delay_msec(2500)
	job.abandon()
	_check(job._thread == null and g3.biome_plan.all(func(b): return b["job"] == null or b["job"].map == null or b["state"] == "here"), "a world given up while it opens leaves nothing running")
	g3.free()


# --- Where it lies ---------------------------------------------------------------------------------------------------------

## "I want it exact opposite to market" (Darren, 31 December 2026), and every biome in a corner of its own.
func _places() -> void:
	var mid := Vector2(LandMap.MID, LandMap.MID)
	for w: Array in [[1, 0], [8, 0], [5, 0], [4, 0], [40, 0], [15, 0], [19, 0], [1, 1], [10, 1], [14, 1]]:      # ([number, form]: out at the left, the bottom, the right, the top)
		Biomes.ON = false
		var plain = _ways_in(w[0], w[1])[0]
		Biomes.ON = true
		var both := _ways_in(w[0], w[1])
		var g = both[0]
		var b: Dictionary = both[1]
		var name := "world %d, form %d" % [w[0], g.map.form]
		if b.is_empty():
			_check(false, name + ": there is no forest")
			continue
		var gate := Vector2(g.crown_plan["gate"].x, g.crown_plan["yard"].end.y)
		var way := (mid - gate).normalized()
		var ends: Array = b["ways"].map(func(v): return v["line"][-1] - mid)
		var off := absf(ends[0].cross(way))
		_check(off < (35.0 if w[0] == 19 else 14.0) and ends[0].dot(way) > 100.0, "%s: its main way comes out opposite the Scrapyard's gate, %.0f tiles from the line through the cave" % [name, off])
		var shape: Shape = b["shape"]
		var wide := 0.0
		for no in shape.chunks.size():
			if shape.chunks[no] != Shape.NOBODY:
				wide = maxf(wide, absf(((Vector2(Shape.chunk_at(no)) + Vector2(0.5, 0.5)) * 16.0 - mid).angle_to(way)))
		_check(ends.size() >= 4 and wide < 1.6, "... its %d ways and all of its ground on that side (%.0f degrees at the most)" % [ends.size(), rad_to_deg(wide)])
		_check(LandMap.WHOLE.encloses(shape.box) and _beside(plain.map.kinds, shape), "... round the corner there, %s, on plain rock" % shape.box)
		var light := Vector2i((Light.by_the_way_in(g.map, b["ways"][0]["line"]) / TILE).floor())
		_check(g.map.is_rock(light.x, light.y) and Vector2(light).distance_to(b["ways"][0]["line"][-1]) < Light.REACHED - 3.0, "... and the light to follow stands in the rock beside its mouth, %.0f tiles off" % Vector2(light).distance_to(b["ways"][0]["line"][-1]))
		for it in [g, plain]:
			it.free()


# --- What players built ---------------------------------------------------------------------------------------------------

## A world saved with rooms and a chest where its ways would go: nothing is opened near them, whatever else was dug there.
func _homes() -> void:
	var first := _ways_in(SEED, 0)
	var ways: Array = first[1]["ways"].map(func(w): return w["line"])
	var form: int = first[0].map.form
	first[0].free()
	print("  (%d ways without them)" % ways.size())
	for case: String in ["a room at the land's edge, by a way", "rooms by every way", "the same, and digging on all of them"]:
		var walls: Array = []
		var stores: Array = []
		var dug: Array = []
		for k in ways.size():
			var line: Array = ways[k]
			var room := Vector2i(line[mini(3 + k % 2, line.size() - 2)]) + Vector2i(4, 0)
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(2, 1)] if k == 0 or case != "a room at the land's edge, by a way" else []:
				walls.append([float(room.x + d.x), float(room.y + d.y), "wall_wood", 0.0])
			if k == 0:
				stores.append({"x": float(room.x + 1), "y": float(room.y + 1)})
			for at: Vector2 in line.slice(2, -1) if case.ends_with("them") else []:
				dug.append(float(LandMap.key(int(at.x), int(at.y))))
		var saved := {"seed": SEED, "count": 2, "land": Highlands.WorldGen.GEN, "form": form, "built": {"walls": walls}, "stores": stores, "dug": dug}
		Biomes.ON = false
		var plain := _ways_in(SEED, form)
		Biomes.ON = true
		var it := _ways_in(SEED, form, saved)
		var near := INF
		for y in range(it[0].map.region.position.y, it[0].map.region.end.y):
			for x in range(it[0].map.region.position.x, it[0].map.region.end.x):
				var i := LandMap.key(x, y)
				if it[0].map.kinds[i] != plain[0].map.kinds[i] and not LandMap.tile(i) in dug.map(func(v): return LandMap.tile(int(v))):
					for r in walls:
						near = minf(near, Vector2(x, y).distance_to(Vector2(r[0], r[1])))
		_check(near >= 12.0 and not it[1].is_empty(), "%s: nothing is opened nearer than %.1f tiles" % [case, near])
		_check(it[1].get("ways", []).size() >= 1, "... and the forest has %d ways in" % it[1].get("ways", []).size())
		plain[0].free()
		it[0].free()


## How far the Highlands go is worked out once, when an older world first gets its forest: whatever is dug and built at their edge later, no
## border moves. And on the moor at the forest's edge, which looks like the Highlands' own, their rules hold: it is hoed for moor plants and built on.
func _stays() -> void:
	Biomes.ON = false
	var old = _game({"seed": 5, "count": 2, "land": Highlands.WorldGen.GEN})
	var older := _saved(old)
	_shut(old)
	Biomes.ON = true
	var g = _game(older)
	var b: Dictionary = g.biomes.all[0]
	var first := [Array(b["rim"]), b["way"], b["shape"].chunks.duplicate(), Ways.words(b["ways"])]
	# Dug far out of the Highlands on three sides, a hut at the end of each.
	var mid := Vector2(LandMap.MID, LandMap.MID)
	var main: Vector2 = (b["ways"][0]["line"][0] - mid).normalized()
	var ends: Array = []
	for turn: float in [0.5, 0.75, 1.0]:
		var way := main.rotated(turn * PI)
		var edge := mid
		for out in range(40, 370):
			var t := Vector2i((mid + way * out).floor())
			if g.map.walkable(t.x, t.y):
				edge = mid + way * out
		for out in 48:
			for side in [-1, 0, 1]:
				var t := Vector2i((edge + way * out + way.orthogonal() * side).floor())
				g.map.dig(t.x, t.y)
		ends.append(Vector2i((edge + way * 46.0).floor()))
	var built := 0
	for t: Vector2i in ends:
		built += int(g.homes.put("wall_wood", t) == "")
	var out_there: int = ends.filter(func(t): return (Vector2(t) - mid).length() > float(b["rim"][Shape.direction((Vector2(t) - mid).angle())]) + 8.0).size()
	_check(built == 3 and out_there >= 2, "an older world with its forest: %d walls built at the end of ways dug out, %d of them well past where the Highlands went" % [built, out_there])
	var d := _saved(g)
	_shut(g)
	g = _game(d.duplicate(true))
	b = g.biomes.all[0]
	_check([Array(b["rim"]), b["way"], b["shape"].chunks, Ways.words(b["ways"])] == first and ends.all(func(t): return g.homes.walls.has(LandMap.key(t.x, t.y))), "saved and opened again: every border and every way is where it was, and so are the walls")
	var forgot := d.duplicate(true)
	forgot.erase("biomes")
	var anew = _game(forgot)
	_check(Array(anew.biomes.all[0]["rim"]) != first[0], "(worked out anew it would have moved: the save is what holds it)")
	_shut(anew)
	# Somebody comes and works the moor at its edge.
	g.players[0].global_position = _under(b, 60)
	await _until(b, "here")
	_check([Array(b["rim"]), b["shape"].chunks] == [first[0], first[2]], "nor does it move when the forest is laid")
	await _on_its_moor(g, b)
	d = _saved(g)
	var beds: Dictionary = g.farm.beds.duplicate(true)
	var walls: Array = g.homes.walls.keys()
	var ground: String = Spots.ground(g.map, b)
	_shut(g)
	g = _game(d)
	b = g.biomes.all[0]
	_check([Array(b["rim"]), b["way"], b["shape"].chunks, Ways.words(b["ways"])] == first and Spots.ground(g.map, b) == ground, "saved with somebody in it and opened again: the same borders, the same ground")
	_check(g.farm.beds.keys() == beds.keys() and g.homes.walls.keys() == walls, "and what was hoed and built there")
	_shut(g)


func _on_its_moor(g, b: Dictionary) -> void:
	var own = b["own"]
	var moor: Array = []
	var wood: Array = []
	for y in range(b["box"].position.y, b["box"].end.y):
		for x in range(b["box"].position.x, b["box"].end.x):
			if own.owns(x, y) and own.walkable(x, y) and own.kind(x, y) == own.GRASS:
				(moor if own.ground(x, y) == own.MOOR else wood).append(Vector2i(x, y))
	_check(moor.size() > 200, "there is moor inside its own ground (%d open tiles)" % moor.size())
	var hoed: Array = moor.filter(func(t): return g.farm.why_hoe(t) == "")
	var in_wood: Array = wood.filter(func(t): return g.farm.why_hoe(t) == "")
	_check(hoed.size() > moor.size() * 0.5 and g.farm.hoe(0, hoed[0]) and g.farm.look.ground_of(hoed[0]) == "moor", "it is hoed as the Highlands are, and is moor to what is sown (%d of them can be)" % hoed.size())
	_check(in_wood.is_empty() or g.farm.look.ground_of(in_wood[0]) == "forest", "and the wood's ground beside it is forest to it")
	g.players[0].global_position = (Vector2(hoed[0]) + Vector2(0.5, 0.5)) * TILE
	await _frames(5)
	_check(b["been"] and g.farm.beds.has(hoed[0]), "(somebody stands by it)")
	var may: Array = moor.filter(func(t): return t != hoed[0] and g.homes.why_not("wall_wood", t) == "")
	_check(may.size() > moor.size() * 0.5 and g.homes.put("wall_wood", may[-1]) == "", "it is built on as they are (%d tiles)" % may.size())
	_check(wood.all(func(t): return g.homes.why_not("wall_wood", t) != ""), "and the wood's ground is not")
	# Nothing of the Highlands' own plants can be gathered there that nobody sees.
	var unseen := 0
	for t: Vector2i in moor:
		unseen += g.tools.plants_near((Vector2(t) + Vector2(0.5, 0.5)) * TILE).filter(func(pl): return own.owns(floori(pl["x"] / 16.0), floori(pl["y"] / 16.0))).size()
	_check(unseen == 0, "%d of the Highlands' heather and flowers lie unseen on it" % unseen)


# --- The whole map with the forest on it ----------------------------------------------------------------------------------------

## As big as the Highlands alone are drawn, opened on the player, moved with the stick, the mouse and the arrows.
func _map() -> void:
	var g = _game()
	await _frames(5)
	var b: Dictionary = g.biomes.all[0]
	var c = g.charts
	var see := func(box: Rect2i) -> void:
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				c.explored[LandMap.key(x, y)] = 255
		c._seen_dirty = true
	see.call(g.map.region)
	c.open()
	var alone: Array = c.layout()
	_check(not alone[3], "before the forest is there the whole map is as it always was")
	c.close()
	Biomes.NEAR = 5000.0
	_check(await _until(b, "here"), "(the forest comes)")
	Biomes.NEAR = 190.0
	see.call(b["box"])
	c.open()
	c.by_pad = true
	var l: Array = c.layout()
	var tile: Vector2 = g.players[0].global_position / TILE
	_check(l[3] and is_equal_approx(l[2], alone[2]), "with it the land is drawn as big as before (%.2f dots a tile, was %.2f)" % [l[2], alone[2]])
	_check((l[1] as Rect2).has_point(tile) and absf((l[1] as Rect2).get_center().y - tile.y) < 40.0, "and opens on the player (%s of %s, somebody at %s)" % [l[1], c.shown_tiles(), tile])
	var all: Rect2 = c.shown_tiles()
	_check((l[1] as Rect2).size.x < all.size.x or (l[1] as Rect2).size.y < all.size.y, "(there is more of it than the paper holds)")
	c._push = {0: Vector2(0, 1)}
	for i in 60 * 6:
		c._move_point(1.0 / 60.0)
	var end: Rect2 = c.layout()[1]
	_check(end.end.y > all.end.y - 1.5 and (end.end.y - all.end.y) * float(l[2]) < 32.0 and c.PAPER.grow(1.0).has_point(c.point), "the stick held down brings its lower edge onto the paper, the cursor with it")
	c._push = {}
	c.hop(Vector2.UP)
	_check(c.PAPER.grow(1.0).has_point(c.point) and not c.pointed(c.pins(), c.point).is_empty(), "the arrows hop to the next place, and the map comes along")
	c._shift(Vector2(0, -5000))
	c.by_pad = false
	c._opened_at = -10.0
	c.point = Vector2(320, c.PAPER.end.y - 2.0)
	for i in 60 * 6:
		c._move_point(1.0 / 60.0)
	var low: float = (c.layout()[1] as Rect2).end.y - all.end.y
	_check(low > -1.5 and low * float(l[2]) < 14.0, "the mouse at the lower edge moves it down to its end")
	c.point = Vector2(320, 180)
	var still: Rect2 = c.layout()[1]
	for i in 30:
		c._move_point(1.0 / 60.0)
	_check(still == c.layout()[1], "and not while it is anywhere else")
	c.close()
	c.open()
	_check((c.layout()[1] as Rect2).position.distance_to((l[1] as Rect2).position) < 1.5, "opened again it is on the player again")
	c.close()
	_shut(g)


# --- The forest seen coming (scripts/highlands/forest_edge.gd) -----------------------------------------------------------------

## Looks only, and never in anybody's way: its trees stand on rock with rock behind them, everything else on open ground; it grows thicker
## toward the forest and begins with a tree on the rock where a way begins; a tree whose rock is dug goes.
func _edge() -> void:
	var g = _game()
	await _frames(5)
	var b: Dictionary = g.biomes.all[0]
	var e = b["edge"]
	var tile := func(q): return Vector2i((q["at"] / TILE).floor())
	var trees: Array = e.pieces.values().filter(func(q): return q["kind"] == "tree")
	var low: Array = e.pieces.values().filter(func(q): return q["kind"] in ["small", "drift"])
	_check(trees.size() >= b["ways"].size() and trees.all(func(q): return g.map.is_rock(tile.call(q).x, tile.call(q).y)), "%d trees on the rock beside its ways" % trees.size())
	_check(low.size() > 60 and low.all(func(q): return g.map.walkable(tile.call(q).x, tile.call(q).y)), "%d drifts of leaves and small plants on their ground" % low.size())
	for w in b["ways"]:
		var line: Array = w["line"]
		# (Of a hundred tiles of open ground: a way is not as wide everywhere.)
		var thick := func(at: Vector2) -> float:
			var n := 0
			for y in range(int(at.y) - 13, int(at.y) + 14):
				for x in range(int(at.x) - 13, int(at.x) + 14):
					n += 1 if g.map.walkable(x, y) and Vector2(x, y).distance_to(at) < 14.0 else 0
			return low.filter(func(q): return Vector2(tile.call(q)).distance_to(at) < 14.0).size() * 100.0 / maxi(n, 1)
		var near: float = thick.call(line[2])
		var far: float = thick.call(line[line.size() / 2 + 1])
		# (Half way along a short one is near both its ends.)
		_check((near > far or line[-1].distance_to(line[0]) < 80.0) and far > 0.0, "way %d: more of it at the forest (%.0f) than half way (%.0f)" % [b["ways"].find(w), near, far])
		var mouth: Vector2 = line[-2]
		_check(trees.any(func(q): return Vector2(tile.call(q)).distance_to(mouth) < 18.0), "... and a tree where it begins")
	var kinds := hash(g.map.kinds)
	var tree: Dictionary = trees[0]
	var had: int = e.pieces.size()
	g.map.dig(tile.call(tree).x, tile.call(tree).y)
	g.dug_at(tile.call(tree))
	_check(hash(g.map.kinds) != kinds and not e.pieces.values().any(func(q): return is_same(q, tree)) and e.pieces.size() <= had - 2, "the rock under a tree dug: the tree is gone")
	Biomes.NEAR = 5000.0
	_check(await _until(b, "here"), "the forest comes")
	Biomes.NEAR = 190.0
	var over: Array = e.pieces.values().filter(func(q): return Spots.owns(b, tile.call(q)))
	for q in over:
		if not q["kind"] in ["tree", "mound"] and not g.map.walkable(tile.call(q).x, tile.call(q).y):
			print("  a %s at %s, on ground %d" % [q["kind"], tile.call(q), g.map.kind(tile.call(q).x, tile.call(q).y)])
	_check(over.size() > 20 and over.all(func(q): return q["kind"] in ["tree", "mound"] or g.map.walkable(tile.call(q).x, tile.call(q).y)), "and the same goes on over its first ground (%d)" % over.size())
	_check(e.pieces.values().all(func(q): return q["kind"] != "tree" or g.map.is_rock(tile.call(q).x, tile.call(q).y)), "with no tree left standing where the rock is open now")
	_shut(g)


func _print_other(name: String, one: Image, two: Image) -> void:
	var n := 0
	for y in one.get_height():
		for x in one.get_width():
			if one.get_pixel(x, y) != two.get_pixel(x, y):
				n += 1
				if n < 4:
					print("  %s at (%d, %d): %s, opened again %s" % [name, x, y, one.get_pixel(x, y), two.get_pixel(x, y)])
	print("  %d of them in %s" % [n, name])
