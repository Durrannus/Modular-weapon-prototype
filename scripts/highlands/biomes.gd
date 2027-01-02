extends Node
## THE OTHER BIOMES OF A WORLD (README, "Joining the forest to the world, step three"; the plan: design/hollowoak-build-1/JOINING.md).
## Each lies on the same big sheet of tiles as the Highlands, on ground of its own right beside theirs (world_shape.gd) that is solid rock until its land is laid
## there; and that happens only once somebody comes near, while the game goes on:
##   "far"     nobody has been near it. Nothing is made.
##   "laying"  somebody has come within NEAR tiles. Each computer lays the biome on a thread of its own (forest_job.gd), which takes
##             a few seconds, and says when its own is ready. Nothing in the game has changed yet.
##   "in"      every computer is ready: from the same tick on both, ROWS rows of it a tick are copied onto the land.
##   "here"    all of it is there: what stands on it too. Whoever walks in walks on it.
## Once begun it goes on to the end whatever anybody does (falls, travels, walks off), and everything that the game's rules
## read changes on the same ticks on both computers; only how long a computer's own laying takes is its own affair.
##
## A biome that nobody has ever been near is made from the world's number, and may still change with the game: the save has only how far out the
## Highlands went when the world first had one (`rim`), so that no border moves with what is built or dug later. Once somebody has been near it or
## one of its ways the save keeps the ways to it, too (forest_ways.gd), and the form it was made in, so that nothing somebody has walked in ever moves; from the first step in it also what was done to it, and it is laid as the world is
## opened, behind the loading screen.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestJob := preload("res://scripts/forest/forest_job.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const ForestView := preload("res://scripts/forest/forest_view.gd")
const ForestReady := preload("res://scripts/forest/forest_ready.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const SeedBag := preload("res://scripts/highlands/seed_bag.gd")
const ForestLife := preload("res://scripts/forest/forest_life.gd")
const Ways := preload("res://scripts/highlands/forest_ways.gd")
const DeepQuarryPlan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const Side := preload("res://scripts/highlands/forest_side.gd")
const Edge := preload("res://scripts/highlands/forest_edge.gd")
const WayThrough := preload("res://scripts/highlands/way_through.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Breath := preload("res://scripts/breath.gd")
const Net := preload("res://scripts/net/net.gd")

const HOME := 40.0                    # tiles from the cave: there, what is asked of your base is the goal
const IN_SIGHT := 40.0                # tiles: whoever is this near a way to a biome may have seen it
const SEEN_FROM := 700.0              # world units: whoever is this near a fall of rock hears it give way
const STIR := 34                      # ticks from one stone of it that stirs to the next, while what lies behind is being made

const NET_NAME := "biomes"
const NET_ACTS := ["ready"]
const TILE := 32.0
const RIM_LEAST := 60.0               # tiles from the cave: no Highlands are smaller, whatever a save says
const FOREST := "forest"
const FORM := 1                       # the form a forest is laid in that nobody has been near yet ...
const FORMS := [1]                    # ... and all that this game can lay (WorldGen.FORMS: a change to how it is laid is a new one, and the old stay)

static var ON := true                 # (since version 177; false: the Highlands alone, as before)
static var NEAR := 190.0              # tiles: somebody this near a biome's ground, and it is laid (at least 25 seconds' walk; on two cores it takes about 23, resting: breath.gd)
static var AT_IT := 40.0               # ... and this near, before it is there: no more resting (about 5 seconds for all of it)
static var ROWS := 6                  # rows of tiles put onto the land in one tick

signal came(id: String)               # a biome is there from now on

var game
var all: Array = []                   # [{id, shape: whose ground is whose (world_shape.gd; null: not known yet), box: round its ground, rim, way: what that is made of, state, row, ready: the computers that are, been, kept: somebody has been near, form, ways, stones: the boulders that shut them until it is there, changes, job, own, view, life, favour: what the herbalist wants there (herb_plan.gd), folk: what the save has of its people}]
var _shader: Shader                    # the forest ground's, kept: let go, it would have to be made ready again (`_draw_once`)


# --- As a world is opened (highlands.gd `lay_land`; it may be on a thread) --------------------------------------------------

## Which biomes this world has. One that somebody has been near lies where the save says; for another room is found and made
## once everything else is cut into the land (`open_ways`). `saved`: the world's save, or {}.
static func plan(map: LandMap, saved: Dictionary) -> Array:
	if not ON:
		return []
	ForestTrees.know()
	var its := _kept(map, saved)
	var known: bool = not its.has("form") or its["form"] in FORMS
	var been: bool = known and its.get("changes") is Dictionary
	var b := {"id": FOREST, "shape": null, "box": Rect2i(), "rim": null, "way": -1, "state": "far" if known else "unknown", "row": 0, "ready": {}, "been": been, "kept": known and its.has("form"),
		"form": its.get("form", FORM), "ways": its.get("ways"), "stones": [], "changes": its.get("changes") if been else null, "job": null, "own": null, "view": null, "life": null, "favour": {}, "folk": its.get("folk")}
	if not its.is_empty():
		_lies(b, map, its["rim"], its["way"])
	# (Laid by a newer game in a way this one does not know: it stays shut, and the save keeps it as it is.)
	return [b]


## Which ground is its own, once the Highlands' outline (`rim`) and the way its main way in lies are known.
static func _lies(b: Dictionary, map: LandMap, rim: PackedFloat32Array, way: int) -> void:
	b["rim"] = rim
	b["way"] = way
	b["shape"] = Shape.new(map.seed_value, way, rim)
	b["shape"].lay_chunks()
	b["box"] = b["shape"].box
	map.make_room(b["id"], b["shape"])


## What the save keeps of it, read back ({}: nothing, or nothing that fits this land; only "rim" and "way": nobody has been near it).
static func _kept(map: LandMap, saved: Dictionary) -> Dictionary:
	var all_ = saved.get("biomes")
	var said = all_.get(FOREST) if all_ is Dictionary else null
	if not said is Dictionary or not said.get("rim") is Array or not (said.get("way") is int or said.get("way") is float):
		return {}
	if said["rim"].size() != Shape.RIMS or not said["rim"].all(func(r): return (r is int or r is float) and r >= RIM_LEAST and r <= Shape.MOST) or said["way"] < 0 or said["way"] >= Shape.WAYS:
		return {}
	var out := {"rim": PackedFloat32Array(said["rim"]), "way": int(said["way"])}
	if not said.has("ways"):
		return out
	if not (said.get("form") is int or said.get("form") is float):
		return {}
	var shape := Shape.new(map.seed_value, out["way"], out["rim"])
	shape.lay_chunks()
	var ways := Ways.read(said["ways"], shape)
	if ways.is_empty():
		return {}
	return out.merged({"form": int(said["form"]), "ways": ways, "changes": said.get("changes"), "folk": said.get("folk")})


## The ways to them are cut into the land, after everybody else's plans and before a save's own changes. `saved`:
## the world's save, or {}: what players dug there. -> {chests, groups}: what lies along them, for the ends of the land's own lists.
static func open_ways(list: Array, map: LandMap, crown: Dictionary, saved: Dictionary, hidden := {}) -> Dictionary:
	var out := {"chests": [], "groups": []}
	var used := {}
	for v in saved["dug"] if saved.get("dug") is Array else []:
		if v is float or v is int:
			used[LandMap.tile(int(v))] = true
	var clear := {}                      # {tile: how far off a way stays}
	for t in hidden:
		clear[t] = Ways.HIDDEN
	for v: Dictionary in map.veils:
		for i in v["tiles"]:
			clear[LandMap.tile(i)] = Ways.HIDDEN
	for t in DeepQuarryPlan.used(saved, false):
		clear[t] = Ways.HOME
	for b: Dictionary in list.duplicate():
		if b["ways"] == null and not _settle(b, map, crown, used, clear):
			list.erase(b)
			continue
		var its := Ways.cut(map, crown, b["ways"], map.seed_value, b["shape"], used)
		for what: String in out:
			out[what].append_array(its[what])
	if not list.is_empty():
		WayThrough.clear_boulders(map)       # (none shuts a way: the rule of the whole land. Before those that are to.)
	for b: Dictionary in list:
		for w in b["ways"] if not b["been"] else []:
			b["stones"].append_array(Ways.shut(map, w))
	return out


## Where the forest is to lie, unless the save says so, and its ways: straight on from the Scrapyard's gate through the cave (forest_side.gd). False: no room.
static func _settle(b: Dictionary, map: LandMap, crown: Dictionary, used: Dictionary, clear: Dictionary) -> bool:
	var g := Ways.squares(map, crown, map.region.grow(12 * Ways.C), used, clear)
	var line := Side.line(crown, g)
	if line["mouth"] == LandMap.NOWHERE:
		return false
	if b["shape"] == null:
		var busy := used.merged(clear)
		for r: Rect2i in map.keeps:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					busy[Vector2i(x, y)] = true
		_lies(b, map, Side.outline(map, busy), Side.way_of(line))
	b["ways"] = Ways.plan(g, line, b["shape"], Side.gates(b["shape"]))
	return not b["ways"].is_empty()


## Those somebody has set foot in are laid now, beside the rest of the opening; `finish` waits for them and puts them in.
## (Something put in `stop` meanwhile: the world is not opened after all, opening.gd `abandon`.)
static func begin(list: Array, number: int, stop: Array) -> void:
	for b: Dictionary in list:
		if b["been"]:
			_start(b, number, stop, false)


static func finish(list: Array, map: LandMap) -> void:
	for b: Dictionary in list:
		if b["job"] == null:
			continue
		b["job"].wait()
		if b["job"].map == null:
			continue                          # (given up)
		for y in range(b["box"].position.y, b["box"].end.y):
			map.lay_row(b["job"].map, y, b["shape"].runs(y))
		b["own"] = b["job"].map
		map.let_in(b["id"], b["own"])
		b["state"] = "here"


static func _start(b: Dictionary, number: int, stop: Array, gently: bool) -> void:
	b["job"] = ForestJob.new()
	b["job"].start(number, b["shape"], b["changes"], stop, gently, b["ways"].map(Ways.gate_of), b["form"], b["folk"])
	b["kept"] = true


# --- While it is played ----------------------------------------------------------------------------------------------------

func setup(game_, list: Array) -> void:
	game = game_
	all = list
	for b: Dictionary in all:
		if b["state"] == "here":
			while not b["job"].step():
				pass
			_show(b)
		elif b["ways"] != null:
			# (The camera goes as far as the ways do, on to where the land will come.)
			var ground: Rect2i = game.map.region
			for w in b["ways"]:
				for at: Vector2 in w["line"]:
					ground = ground.expand(Vector2i(at) - Vector2i(20, 8)).expand(Vector2i(at) + Vector2i(20, 8))
			game.rig.set_limits(Rect2(Vector2(ground.position) * TILE, Vector2(ground.size) * TILE), 0.0)


## What of a biome can be seen along the ways to it: highlands.gd calls it at the end of `_ready`, once the chests stand.
func edges() -> void:
	for b: Dictionary in all:
		if b["id"] == FOREST and b["ways"] != null and b["state"] != "unknown":
			b["edge"] = Edge.new()
			b["edge"].name = "ForestEdge"
			add_child(b["edge"])
			b["edge"].setup(game, b["ways"], b["shape"])
			if b["state"] == "here":
				b["edge"].came(b["ways"], b["own"])
	if not all.is_empty():
		_draw_once()


## The first thing ever drawn with a shader waits for the computer to make it ready: half a second, once a game. So a speck of
## the forest's ground is drawn under the first player as the world opens, not when somebody first walks up to the forest.
func _draw_once() -> void:
	var speck := Sprite2D.new()
	speck.texture = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGB8))
	speck.material = ShaderMaterial.new()
	_shader = load(ForestReady.SHADER)
	speck.material.shader = _shader
	_dress(speck.material)
	speck.scale = Vector2(8, 8)             # (less than a pixel would not be drawn at all)
	speck.z_as_relative = false
	speck.z_index = -60
	game.players[0].add_child(speck)
	get_tree().create_timer(2.0).timeout.connect(speck.queue_free)


## Tiny pictures for that speck, of the same kinds as the forest's own (forest_ready.gd `step`): a computer may make a shader
## ready once more for pictures of another kind, and then the game stands still where the forest comes into sight after all.
static func _dress(m: ShaderMaterial) -> void:
	var kinds := {"soft_a": [3, Image.FORMAT_RGBA8], "off_them": [3, Image.FORMAT_R8], "noise": [4, Image.FORMAT_RGBA8], "tiles": [16, Image.FORMAT_RGBA8], "ground": [4, Image.FORMAT_RGB8]}
	var like := {"soft_b": "soft_a", "sharp": "soft_a", "stone": "soft_a", "ores": "soft_a", "face": "ground"}
	var made := {}
	for name: String in kinds:
		var img := Image.create(kinds[name][0], kinds[name][0], false, kinds[name][1])
		made[name] = ImageTexture.create_from_image(img)
		if name == "ground":
			made[name] = Texture2DArray.new()
			made[name].create_from_images([img, img])
	for name: String in made.keys() + like.keys():
		m.set_shader_parameter(name, made[like.get(name, name)])


func _exit_tree() -> void:
	for b: Dictionary in all:
		if b["job"] != null:
			b["job"].give_up()


## (What is being laid gives way to the Highlands' own pictures.)
func _process(_delta: float) -> void:
	Breath.give_way = game != null and game.land != null and not game.land._asked.is_empty()
	if game != null and game.charts != null and not game.charts.is_open:
		game.charts.title = "Map of the World" if all.any(func(b): return b["been"]) else "Map of the Highlands"


func tick(delta: float) -> void:
	for b: Dictionary in all:
		match b["state"]:
			"far":
				b["kept"] = b["kept"] or _by_a_way(b)
				if _nearest(b) <= NEAR:
					b["state"] = "laying"
					_start(b, game.world_seed, [], true)
			"laying":
				_stir(b)
				if _nearest(b) <= AT_IT:
					Breath.hurry()
				if not b.has("said") and b["job"].step():
					b["said"] = true
					Net.act(self, "ready", Net.me(), [b["id"]])
			"in":
				_put_in(b)
			"here":
				b["life"].tick(delta)
				if not b["been"] and _nearest(b) <= 0.0:
					b["been"] = true


## A fall of rock somebody stands before while the land behind it is made is seen to be giving way: stones jump, dust runs down
## it, it grumbles. (Looks only: nothing of it goes into the rules.)
func _stir(b: Dictionary) -> void:
	b["stir"] = int(b.get("stir", 0)) + 1
	if b["stir"] % STIR > 0:
		return
	var near: Array = b["stones"].filter(func(t): return game.players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(Vector2(t["x"], t["y"]) * 2.0) < SEEN_FROM))
	if near.is_empty():
		return
	var n: int = b["stir"] / STIR
	var t: Dictionary = near[posmod(hash(n), near.size())]
	var at := Vector2(t["x"], t["y"]) * 2.0 - Vector2(0, 14)
	game.tools._shake(t, at + Vector2(20.0 if n % 2 == 0 else -20.0, 0))
	game.tools._dust(at)
	game.tools._burst(at, 3, game.tools._cols("stone"))
	Sfx.play(game, "click", -16.0, 0.5 + 0.1 * (n % 4))
	if n % 6 == 1:
		Sfx.play(game, "rumble", -18.0, 1.1)


## Computer (or, at home, the one computer) `i` has laid its own biome `id`.
func ready(i: int, id: String) -> void:
	for b: Dictionary in all:
		if b["id"] == id and b["state"] == "laying":
			b["ready"][i] = true
			if b["ready"].size() >= (game.players.size() if Net.online() else 1):
				b["state"] = "in"


## How many tiles the nearest player is from a biome's ground (0: somebody is on it).
func _nearest(b: Dictionary) -> float:
	var least := INF
	for p in game.players:
		if is_instance_valid(p):
			least = minf(least, b["shape"].off(p.global_position / TILE))
	return least


## Somebody is where a way to it can be seen, or was (they are long: their lower ends lie farther off than NEAR). From then on it
## stays as it is, whatever is dug there.
func _by_a_way(b: Dictionary) -> bool:
	for p in game.players:
		if is_instance_valid(p):
			for w in b["ways"]:
				if w["line"].any(func(at): return (at as Vector2).distance_to(p.global_position / TILE) < IN_SIGHT):
					return true
	return false


func _put_in(b: Dictionary) -> void:
	var box: Rect2i = b["box"]
	var its: LandMap = b["job"].map
	for n in ROWS:
		if b["row"] >= box.size.y:
			break
		var y: int = box.position.y + int(b["row"])
		var runs: Array = b["shape"].runs(y)
		game.map.lay_row(its, y, runs)
		for run: Vector2i in runs:
			game.foes.nav.row_laid(y, run.x, run.y)
		b["row"] += 1
	if b["row"] < box.size.y:
		return
	its.age = game.map.age
	b["own"] = its
	game.map.let_in(b["id"], its)
	game.foes.nav.rows_laid(b["shape"])
	game.foes.nav.things_laid(its.things)
	b["state"] = "here"
	for key in game.solid.bodies:
		var c: Vector2i = game.solid.bodies[key]["at"] * LandMap.CHUNK
		if b["shape"].owner_of(c.x, c.y) != Shape.NOBODY:
			game.solid.changed(key)
	for c: Vector2i in b["shape"].seams:          # (the Highlands' own picture of what lies right beside them: LandMap.elsewhere)
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(15, 0), Vector2i(0, 15), Vector2i(15, 15)]:
			game.land.changed(c * LandMap.CHUNK + corner, true)
	_show(b)
	enliven()
	b["edge"].came(b["ways"], b["own"])
	_clear(b)
	came.emit(b["id"])


## The falls of rock that shut its ways give way.
func _clear(b: Dictionary) -> void:
	for w in b["ways"]:
		# (Whoever has broken through them already sees the wall of rock behind them come down.)
		var end: Vector2 = w["line"][0] * TILE
		if game.players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(end) < SEEN_FROM):
			for x in range(-3, 4):
				game.tools._dust(end + Vector2(x * TILE, -8))
	for t: Dictionary in b["stones"]:
		if not game.map.things.has(t):
			continue                               # (somebody has broken it up)
		var foot := Vector2(t["x"], t["y"])
		var tile := LandMap.tile_at(t["x"], t["y"])
		WayThrough.take_off(game.map, t)
		game.foes.nav.things_changed(foot)
		game.land.changed(tile)
		game.land.things_changed(foot)
		if game.players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(foot * 2.0) < SEEN_FROM):
			game.tools._dust(foot * 2.0 - Vector2(0, 12))
			game.tools._burst(foot * 2.0 - Vector2(0, 12), 5, game.tools._cols("stone"))
			if is_same(t, b["stones"][0]):
				Sfx.play(game, "slam", -6.0, 0.8)
				Sfx.play(game, "rumble", -10.0, 1.3)
	b["stones"] = []


## Its picture, the camera and the maps.
func _show(b: Dictionary) -> void:
	var v := ForestView.new()
	v.map = b["own"]
	v.made = b["job"].made
	v.world = game.world
	v.rig = game.rig
	v.players = game.players
	v.solid = game.solid
	v.light = game.land
	b["view"] = v
	if game.charts != null:
		game.charts.land_came(b["job"].on_map, b["own"])
	b["favour"] = b["job"].favour
	b["job"] = null
	game.add_child(v)
	var ground: Rect2i = game.map.all_ground()
	game.rig.set_limits(Rect2(Vector2(ground.position) * TILE, Vector2(ground.size) * TILE), 0.0)


## All that goes on there (forest_life.gd), once the Highlands' own systems are all there: highlands.gd calls it at the end of `_ready`.
func enliven() -> void:
	for b: Dictionary in all:
		if b["state"] == "here" and b["life"] == null:
			b["life"] = ForestLife.new()
			b["life"].name = "ForestLife"
			add_child(b["life"])
			b["life"].setup(game, b["own"], b["view"], b["favour"], b["folk"])


## Who draws the biome this tile lies in (null: nobody yet, or it is the Highlands).
func view_at(t: Vector2i):
	var its = game.map.own_map(t.x, t.y)
	for b: Dictionary in all if its != null else []:
		if b["own"] == its:
			return b["view"]
	return null


## A tile has been dug (highlands.gd `dug_at`).
func dug(tile: Vector2i) -> void:
	for b: Dictionary in all:
		if b.get("edge") != null:
			b["edge"].dug(tile)
		if b["life"] != null and b["shape"].owner_of(tile.x, tile.y) != Shape.NOBODY:
			b["life"].dug(tile)


# --- Its people (forest_life.gd) --------------------------------------------------------------------------------------------

func _life() -> ForestLife:
	for b: Dictionary in all:
		if b["life"] != null:
			return b["life"]
	return null


func herbalist() -> Object:
	return _life().herbalist if _life() != null else null


## What they ask for, as the goal's line (folk.gd `aim`): on the forest's own ground ...
func aim_there() -> String:
	if _life() == null or not all.any(func(b): return b["state"] == "here" and _nearest(b) <= 0.0):
		return ""
	return _life().aim() if _life().aim() != "" else SeedBag.aim(game.folk)


## ... and, near your cave, the room the woodcutter would like there, or what Pip sews for whoever did the herbalist's favour.
func aim_home() -> String:
	var his = _life().woodcutter if _life() != null else null
	var home := Vector2(game.map.mouth) * TILE
	if not game.players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(home) < HOME * TILE):
		return ""
	return his.aim() if his != null and his.kept.has("asked") and his.aim() != "" else SeedBag.aim(game.folk)


## What they have drawn on the maps, and whether the elves' hideout has been found (it is on no map before).
func marks() -> Array:
	return _life().herbalist.marks() if _life() != null else []


## How many of their named places somebody has seen (by the world's own map, so alike on both computers): the goblins and their
## market go by it (highlands.gd `forest_places`).
func places_seen() -> int:
	var n := 0
	for b: Dictionary in all:
		for q in b["own"].places if b["own"] != null else []:
			n += 1 if game.charts.seen(floori(q["at"].x), floori(q["at"].y)) else 0
	return n


## Where each way to the forest leaves the Highlands (tiles), the middle one first; []: there is no forest.
func mouths() -> Array:
	for b: Dictionary in all:
		if b["id"] == FOREST and b["ways"] != null:
			return b["ways"].map(func(w): return w["line"][-1])
	return []


## The line of the middle way in (tiles; its mouth last); [] without a forest.
func main_way() -> Array:
	for b: Dictionary in all:
		if b["id"] == FOREST and b["ways"] != null and not b["ways"].is_empty():
			return b["ways"][0]["line"]
	return []


func has_found(place: String) -> bool:
	return place != "hideout" or _life() != null and _life().herbalist.kept.has("found")


# --- Saves and the other computer -------------------------------------------------------------------------------------------

## How far out the Highlands went, and what is to stay of the biomes somebody has been near. What another version of the game keeps of biomes this one does not know stays as it is.
func world_data() -> Dictionary:
	var had = game.world_save.get("biomes")
	var out: Dictionary = had.duplicate() if had is Dictionary else {}
	for b: Dictionary in all:
		if b["state"] != "unknown":
			out[b["id"]] = {"rim": Array(b["rim"]).map(func(r): return int(r)), "way": b["way"]}
			if b["kept"]:
				out[b["id"]].merge({"form": b["form"], "ways": Ways.words(b["ways"])})
			if b["been"]:
				out[b["id"]]["changes"] = b["own"].changes()
				out[b["id"]]["folk"] = b["life"].world_data() if b["life"] != null else b["folk"]
	return {} if out.is_empty() else {"biomes": out}


func net_state() -> Array:
	return all.map(func(b): return [b["id"], b["state"], b["row"], b["been"], b["kept"], b["ready"].keys().size(), b["life"].net_state() if b["life"] != null else []])
