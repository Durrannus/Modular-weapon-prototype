extends Node
## THE OTHER BIOMES OF A WORLD (README, "Joining the forest to the world, step three"; the plan: design/hollowoak-build-1/JOINING.md).
## Each lies on the same big sheet of tiles as the Highlands, in a box of its own that is solid rock until its land is laid
## there; and that happens only once somebody comes near, while the game goes on:
##   "far"     nobody has been near it. Nothing is made.
##   "laying"  somebody has come within NEAR tiles. Each computer lays the biome on a thread of its own (forest_job.gd), which takes
##             a few seconds, and says when its own is ready. Nothing in the game has changed yet.
##   "in"      every computer is ready: from the same tick on both, ROWS rows of it a tick are copied onto the land.
##   "here"    all of it is there: what stands on it too. Whoever walks in walks on it.
## Once begun it goes on to the end whatever anybody does (falls, travels, walks off), and everything that the game's rules
## read changes on the same ticks on both computers; only how long a computer's own laying takes is its own affair.
##
## A biome that nobody has ever been near is not in the save: it is made from the world's number, and may still change with the
## game. Once somebody has been near it or one of its ways the save keeps where it lies, the ways to it (forest_ways.gd) and the form it was made in, so that nothing
## somebody has walked in ever moves; from the first step in it also what was done to it, and it is laid as the world is
## opened, behind the loading screen.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestJob := preload("res://scripts/forest/forest_job.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const ForestView := preload("res://scripts/forest/forest_view.gd")
const ForestPlan := preload("res://scripts/forest/forest_plan.gd")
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
const FOREST := "forest"
const FORM := 1                       # the form a forest is laid in that nobody has been near yet ...
const FORMS := [1]                    # ... and all that this game can lay (WorldGen.FORMS: a change to how it is laid is a new one, and the old stay)

static var ON := false                # (until there is a way into it: step four)
static var NEAR := 190.0              # tiles: somebody this near a biome's ground, and it is laid (at least 25 seconds' walk; on two cores it takes about 23, resting: breath.gd)
static var AT_IT := 40.0               # ... and this near, before it is there: no more resting (about 5 seconds for all of it)
static var ROWS := 6                  # rows of tiles put onto the land in one tick

signal came(id: String)               # a biome is there from now on

var game
var all: Array = []                   # [{id, box, at: its own top left corner, state, row, ready: the computers that are, been, kept: somebody has been near, form, ways, stones: the boulders that shut them until it is there, changes, job, own, view, life, favour: what the herbalist wants there (herb_plan.gd), folk: what the save has of its people}]


# --- As a world is opened (highlands.gd `lay_land`; it may be on a thread) --------------------------------------------------

## Which biomes this world has. One that somebody has been near lies where the save says; for another room is found and made
## once everything else is cut into the land (`open_ways`). `saved`: the world's save, or {}.
static func plan(map: LandMap, saved: Dictionary) -> Array:
	if not ON:
		return []
	ForestTrees.know()
	var its := _kept(map, saved)
	var known: bool = its.is_empty() or its["form"] in FORMS
	var been: bool = known and its.get("changes") is Dictionary
	var box := Rect2i()
	if not its.is_empty():
		box = Side.box(its["at"])
		map.make_room(FOREST, box)
	# (Laid by a newer game in a way this one does not know: it stays shut, and the save keeps it as it is.)
	return [{"id": FOREST, "box": box, "at": its.get("at", LandMap.NOWHERE), "side": its.get("side", 0), "state": "far" if known else "unknown", "row": 0, "ready": {}, "been": been, "kept": known and not its.is_empty(),
		"form": its.get("form", FORM), "ways": its.get("ways"), "stones": [], "changes": its.get("changes") if been else null, "job": null, "own": null, "view": null, "life": null, "favour": {}, "folk": its.get("folk")}]


## What the save keeps of it, read back ({}: nothing, or nothing that fits this land).
static func _kept(map: LandMap, saved: Dictionary) -> Dictionary:
	var all_ = saved.get("biomes")
	var said = all_.get(FOREST) if all_ is Dictionary else null
	if not said is Dictionary or not (said.get("form") is int or said.get("form") is float):
		return {}
	var at = _tile(said.get("at"))
	if at == null or not LandMap.WHOLE.encloses(Side.box(at)) or Side.box(at).has_point(Vector2i(map.spawn)) or not said.get("ways") is Array or not said.get("side", 0) in [-1, 0, 1, -1.0, 0.0, 1.0]:
		return {}
	var ways := Ways.read(said["ways"])
	return {} if ways.size() != said["ways"].size() else {"at": at, "form": int(said["form"]), "side": int(said.get("side", 0)), "ways": ways, "changes": said.get("changes"), "folk": said.get("folk")}


static func _tile(v):
	return Vector2i(int(v[0]), int(v[1])) if v is Array and v.size() == 2 and v.all(func(n): return n is int or n is float) else null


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
		var its := Ways.cut(map, crown, b["ways"], map.seed_value, b["at"], used)
		for what: String in out:
			out[what].append_array(its[what])
	if not list.is_empty():
		WayThrough.clear_boulders(map)       # (none shuts a way: the rule of the whole land. Before those that are to.)
	for b: Dictionary in list:
		for w in b["ways"] if not b["been"] else []:
			b["stones"].append_array(Ways.shut(map, w))
	return out


## Where the forest is to lie, and its ways: straight on from the Scrapyard's gate through the cave (forest_side.gd). False: no room.
static func _settle(b: Dictionary, map: LandMap, crown: Dictionary, used: Dictionary, clear: Dictionary) -> bool:
	var busy := used.merged(clear)
	for r: Rect2i in map.keeps:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				busy[Vector2i(x, y)] = true
	var line := Side.line(crown, Ways.squares(map, crown, map.region.grow(5 * Ways.C), used, clear))
	if line["mouth"] == LandMap.NOWHERE:
		return false
	var its := Side.place(map, line, busy)
	if its.is_empty():
		return false
	b["at"] = its["at"]
	b["side"] = its["side"]
	b["box"] = Side.box(its["at"])
	b["ways"] = Ways.plan(map, crown, line, its, used, clear)
	map.make_room(FOREST, b["box"])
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
			map.lay_row(b["job"].map, b["box"], y)
		b["own"] = b["job"].map
		map.let_in(b["id"], b["own"])
		b["state"] = "here"


static func _start(b: Dictionary, number: int, stop: Array, gently: bool) -> void:
	b["job"] = ForestJob.new()
	b["job"].start(number, b["at"], b["changes"], stop, gently, b["ways"].map(func(w): return w["in"]), b["form"], b["side"])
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
			b["edge"].setup(game, b["ways"], Ways.off(b["at"]))
			if b["state"] == "here":
				b["edge"].came(b["ways"], b["own"])


func _exit_tree() -> void:
	for b: Dictionary in all:
		if b["job"] != null:
			b["job"].give_up()


## (What is being laid gives way to the Highlands' own pictures.)
func _process(_delta: float) -> void:
	Breath.give_way = game != null and game.land != null and not game.land._asked.is_empty()
	if game != null and game.charts != null and not game.charts.is_open:
		var at := Vector2i((game.rig.view_rect().get_center() / TILE).floor())
		game.charts.title = "Hollowoak Forest" if all.any(func(b): return b["state"] == "here" and b["box"].has_point(at)) else "Map of the Highlands"


func tick(delta: float) -> void:
	for b: Dictionary in all:
		match b["state"]:
			"far":
				b["kept"] = b["kept"] or _by_a_way(b)
				if _nearest(b["box"]) <= NEAR:
					b["state"] = "laying"
					_start(b, game.world_seed, [], true)
			"laying":
				_stir(b)
				if _nearest(b["box"]) <= AT_IT:
					Breath.hurry()
				if not b.has("said") and b["job"].step():
					b["said"] = true
					Net.act(self, "ready", Net.me(), [b["id"]])
			"in":
				_put_in(b)
			"here":
				b["life"].tick(delta)
				if not b["been"] and _nearest(b["box"]) <= 0.0:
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


## How many tiles the nearest player is from this ground (0: somebody is on it).
func _nearest(box: Rect2i) -> float:
	var least := INF
	var ground := Rect2(Vector2(box.position) * TILE, Vector2(box.size) * TILE)
	for p in game.players:
		if is_instance_valid(p):
			var at: Vector2 = p.global_position
			least = minf(least, 0.0 if ground.has_point(at) else at.distance_to(at.clamp(ground.position, ground.end)) / TILE)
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
		game.map.lay_row(its, box, y)
		game.foes.nav.row_laid(y, box.position.x, box.end.x)
		b["row"] += 1
	if b["row"] < box.size.y:
		return
	its.age = game.map.age
	b["own"] = its
	game.map.let_in(b["id"], its)
	game.foes.nav.last_row_laid(box.end.y - 1, box.position.x, box.end.x)
	game.foes.nav.things_laid(its.things)
	b["state"] = "here"
	for key in game.solid.bodies:
		if box.has_point(game.solid.bodies[key]["at"] * LandMap.CHUNK):
			game.solid.changed(key)
	for x in range(box.position.x, box.end.x, LandMap.CHUNK / 2):
		game.land.changed(Vector2i(x, Ways.edge(b["at"])), true)
		game.land.changed(Vector2i(x, Ways.edge(b["at"]) - 1), true)          # (the Highlands' own picture of the rows beside theirs: LandMap.elsewhere)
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
		if b["life"] != null and b["box"].has_point(tile):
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
	return _life().aim() if _life() != null and all.any(func(b): return b["state"] == "here" and _nearest(b["box"]) <= 0.0) else ""


## ... and, near your cave, the room the woodcutter would like there.
func aim_home() -> String:
	var his = _life().woodcutter if _life() != null else null
	var home := Vector2(game.map.mouth) * TILE
	return his.aim() if his != null and his.kept.has("asked") and game.players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(home) < HOME * TILE) else ""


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

## The biomes somebody has been near. What another version of the game keeps of biomes this one does not know stays as it is.
func world_data() -> Dictionary:
	var had = game.world_save.get("biomes")
	var out: Dictionary = had.duplicate() if had is Dictionary else {}
	for b: Dictionary in all:
		if b["kept"]:
			out[b["id"]] = {"form": b["form"], "at": [b["at"].x, b["at"].y], "side": b["side"], "ways": Ways.words(b["ways"])}
			if b["been"]:
				out[b["id"]]["changes"] = b["own"].changes()
				out[b["id"]]["folk"] = b["life"].world_data() if b["life"] != null else b["folk"]
	return {} if out.is_empty() else {"biomes": out}


func net_state() -> Array:
	return all.map(func(b): return [b["id"], b["state"], b["row"], b["been"], b["kept"], b["ready"].keys().size(), b["life"].net_state() if b["life"] != null else []])
