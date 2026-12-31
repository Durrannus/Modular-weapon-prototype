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
## A biome where nobody has ever set foot is not in the save: it is made from the world's number, and may still change with the
## game. From the first step in it the save keeps where it lies, the form it was made in and what was done to it, and it
## is laid as the world is opened, behind the loading screen.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestJob := preload("res://scripts/forest/forest_job.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const ForestView := preload("res://scripts/forest/forest_view.gd")
const Breath := preload("res://scripts/breath.gd")
const Net := preload("res://scripts/net/net.gd")

const NET_NAME := "biomes"
const NET_ACTS := ["ready"]
const TILE := 32.0
const FOREST := "forest"
const FORM := 1                       # the form of the forest's land (a change to how it is laid is a new one, as WorldGen.FORMS)

static var ON := false                # (until there is a way into it: step four)
static var NEAR := 160.0              # tiles: somebody this near a biome's ground, and it is laid (about 22 seconds' run; it takes about 17, resting: breath.gd)
static var AT_IT := 40.0               # ... and this near, before it is there: no more resting (about 5 seconds for all of it)
static var ROWS := 6                  # rows of tiles put onto the land in one tick

signal came(id: String)               # a biome is there from now on

var game
var all: Array = []                   # [{id, box, at: its own top left corner, state, row, ready: the computers that are, been, form, changes, job, own, view}]


# --- As a world is opened (highlands.gd `lay_land`; it may be on a thread) --------------------------------------------------

## Which biomes this world has, and where: room is made for them on the land. `saved`: the world's save, or {}.
static func plan(map: LandMap, crown: Dictionary, saved: Dictionary) -> Array:
	if not ON:
		return []
	ForestTrees.know()
	var kept = saved.get("biomes")
	var its: Dictionary = kept[FOREST] if kept is Dictionary and kept.get(FOREST) is Dictionary else {}
	var at := _saved_place(map, its)
	var fits := at != LandMap.NOWHERE
	if not fits:
		at = _place(map, crown)
	var box := _box(at)
	map.make_room(FOREST, box)
	return [{"id": FOREST, "box": box, "at": at, "state": "far", "row": 0, "ready": {}, "been": fits, "form": FORM,
		"changes": its.get("changes") if fits else null, "job": null, "own": null, "view": null}]


## Behind the Scrapyard, above all of the Highlands: whole chunks, so that each is one land's to draw.
static func _place(map: LandMap, crown: Dictionary) -> Vector2i:
	var size := _box(Vector2i.ZERO).size
	var mid := map.region.get_center().x
	if crown.get("ok", false):
		mid = (crown["yard"] as Rect2i).get_center().x
	var c := LandMap.CHUNK
	return Vector2i(clampi(floori(float(mid - size.x / 2) / c) * c, LandMap.LOW, LandMap.END - size.x),
		maxi(floori(float(map.region.position.y) / c) * c - size.y, LandMap.LOW))


static func _box(at: Vector2i) -> Rect2i:
	var c := LandMap.CHUNK
	return Rect2i(at, Vector2i(ceili(float(ForestMap.AREA.size.x) / c) * c, ceili(float(ForestMap.AREA.size.y) / c) * c))


## Where a save says it lies, if it still can.
static func _saved_place(map: LandMap, its: Dictionary) -> Vector2i:
	var said = its.get("at")
	if not (said is Array and said.size() == 2 and (said[0] is int or said[0] is float) and (said[1] is int or said[1] is float)):
		return LandMap.NOWHERE
	var at := Vector2i(int(said[0]), int(said[1]))
	var box := _box(at)
	if posmod(at.x, LandMap.CHUNK) != 0 or posmod(at.y, LandMap.CHUNK) != 0 or not LandMap.WHOLE.encloses(box) or box.intersects(map.region):
		return LandMap.NOWHERE
	return at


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
	b["job"].start(number, b["at"], b["changes"], stop, gently)


# --- While it is played ----------------------------------------------------------------------------------------------------

func setup(game_, list: Array) -> void:
	game = game_
	all = list
	for b: Dictionary in all:
		if b["state"] == "here":
			while not b["job"].step():
				pass
			_show(b)


func _exit_tree() -> void:
	for b: Dictionary in all:
		if b["job"] != null:
			b["job"].give_up()


## (What is being laid gives way to the Highlands' own pictures.)
func _process(_delta: float) -> void:
	Breath.give_way = game != null and game.land != null and not game.land._asked.is_empty()


func tick() -> void:
	for b: Dictionary in all:
		match b["state"]:
			"far":
				if _nearest(b["box"]) <= NEAR:
					b["state"] = "laying"
					_start(b, game.world_seed, [], true)
			"laying":
				if _nearest(b["box"]) <= AT_IT:
					Breath.hurry()
				if not b.has("said") and b["job"].step():
					b["said"] = true
					Net.act(self, "ready", Net.me(), [b["id"]])
			"in":
				_put_in(b)
			"here":
				if not b["been"] and _nearest(b["box"]) <= 0.0:
					b["been"] = true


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
	game.foes.nav.things_laid(its.things)
	b["state"] = "here"
	for key in game.solid.bodies:
		if box.has_point(game.solid.bodies[key]["at"] * LandMap.CHUNK):
			game.solid.changed(key)
	_show(b)
	came.emit(b["id"])


## This computer's own: its picture, the camera and the maps.
func _show(b: Dictionary) -> void:
	var v := ForestView.new()
	v.map = b["own"]
	v.made = b["job"].made
	v.world = game.world
	v.rig = game.rig
	v.players = game.players
	v.solid = game.solid
	b["view"] = v
	b["job"] = null
	game.add_child(v)
	var ground: Rect2i = game.map.all_ground()
	game.rig.set_limits(Rect2(Vector2(ground.position) * TILE, Vector2(ground.size) * TILE), 0.0)
	if game.charts != null:
		game.charts.land_came()


# --- Saves and the other computer -------------------------------------------------------------------------------------------

## The biomes somebody has set foot in. What another version of the game keeps of biomes this one does not know stays as it is.
func world_data() -> Dictionary:
	var had = game.world_save.get("biomes")
	var out: Dictionary = had.duplicate() if had is Dictionary else {}
	for b: Dictionary in all:
		if b["been"]:
			out[b["id"]] = {"form": b["form"], "at": [b["at"].x, b["at"].y], "changes": b["own"].changes()}
	return {} if out.is_empty() else {"biomes": out}


func net_state() -> Array:
	return all.map(func(b): return [b["id"], b["state"], b["row"], b["been"], b["ready"].keys().size()])
