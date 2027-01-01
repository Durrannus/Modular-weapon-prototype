extends Node2D
## A WEE FARM (Darren, 31 December 2026: "Yes can we also get a hoe and the ability to craft a watering can from him so you
## can clear ground to plant trees and flowers. So you can start making potions easier and have a wee farm area").
##
## With the hoe in hand the attack button turns the tile you aim at to dark earth. A seed (farm_plants.gd) goes in it, the can
## wets it, and once it is ripe any tool, the hoe, the can or another seed in hand picks it. Darren, 10:05Z: "I want them when
## picked to not regrow only trees if you loose stump": a picked plant is gone and the earth is bare; a felled tree grows again
## from its stump, unless the stump is dug out too. Nothing dies, nothing is eaten.
##
## It is seen and done, not told ("Make all these new systems intuitive"): the tile the thing in your hand will work is framed,
## or crossed out faintly when it will not; wet earth is dark and pales as it dries; a ripe plant is the wild one's picture.
##
## Claude's choices, the numbers in the lab: a plant takes a day watered and twice that dry, a sapling three; one watering lasts
## a day; a ripe plant gives two of itself and always one seed, one time in four a second; a wild plant gathered drops its seed
## one time in four, from when somebody here first has a hoe (`begun`: no seeds that nobody could use yet); a tree needs the
## eight tiles round it free of other trees.
##
## THE GROUND REMEMBERS (traces.gd): a bed keeps the last plant picked there, its petals lie on it, and heather sown in it comes up
## touched by that plant and clears it. Wild heather is plain; sowing anything else sweeps it away.
##
## THE RULES are here, how it looks is farm_look.gd's, the moves with hoe, can and seed are farm_work.gd's. It works in the
## Highlands and in Hollowoak Forest alike, on what both have (a LandMap, tools.gd); base building is asked where there is any.
## A bed grows by the world's own age, not by who is near, so nothing is counted from tick to tick: what it had grown when it
## last changed is kept, with when that was and how long it stays wet. Saved with the world ("farm"), and nothing before it knew
## of any: a save without it has no beds. All of it runs on the tick, on both computers alike.

const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Look := preload("res://scripts/highlands/farm_look.gd")
const Work := preload("res://scripts/highlands/farm_work.gd")
const Traces := preload("res://scripts/highlands/traces.gd")
const MixArt := preload("res://scripts/highlands/mix_art.gd")
const Build := preload("res://scripts/highlands/build.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const PutMove := preload("res://scripts/highlands/put_move.gd")
const Trees := preload("res://scripts/forest/forest_trees.gd")
const Art := preload("res://scripts/art.gd")
const Sim := preload("res://scripts/sim.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Bag := preload("res://scripts/highlands/bag.gd")

const NET_NAME := "farm"
const TILE := 32.0
const FOOT := Vector2(16, 24)           # where what grows stands, from its tile's corner (world units)
const SOIL := [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH, LandMap.PATH, LandMap.YARD]      # ground a hoe goes into
const EVERY := 30                       # ticks between two looks at whether a tree is grown
const REACH_WATER := 62.0               # a can is filled this near water, as a bottle is (brews.gd)
const EARTH := ["5c4632", "735a40", "46362a", "8a6c4c"]

static var PLANT_DAYS := 1.0            # days a plant takes from seed to ripe while its earth is wet ...
static var TREE_DAYS := 3.0             # ... and a sapling to a tree
static var DRY := 0.5                   # how fast either grows in dry earth
static var WET_DAYS := 1.0              # how long one watering lasts
static var GIVES := 2                   # what a ripe plant gives of itself ...
static var SEED_AGAIN := 0.25           # ... beside its one seed, the chance of a second
static var WILD_SEED := 0.25            # the chance that a wild plant drops one as it is gathered
static var HOLDS := 10                  # tiles a full can waters
static var SPEED := 1.0                 # the lab: everything in a bed grows and dries this many times faster
static var LAB_KIT := 0                 # the lab: 1 gives everybody the hoe, a can, and seeds and saplings to try

var game
var map: LandMap
var land
var tools
var world: Node2D
var players: Array = []
## tile -> {p: what grows there ("" bare earth), g: how much of it had grown (seconds, wet earth's) at `at` (the world's age),
## wet: the age until which it is wet, v: which of its pictures and which way round, up: 0 growing, 1 a tree that has grown (the
## ground is green again round it), 2 its stump, left: the plant last picked here ("" none), touch: what the heather growing here
## was touched by}
var beds := {}
var grown := {}                         # plant -> how many were grown and picked here (the herbalist asks: scripts/forest/herbalist.gd)
var begun := false                      # has anybody in this world had a hoe?
var marks: Array = []                   # a player -> what the thing in their hand would do: [] or [tile, 1 yes / 0 no need / -1 no, what they hold]
var aim_at := {}                        # a player -> the tile they aim at, whatever their controls say (the checks)
var look: Look
var body: StaticBody2D
var solid := {}                         # tile -> what stops you at a trunk or a stump
var _ticks := 0


func setup() -> void:
	Trees.know()                        # (an oak may stand in the Highlands too)
	body = StaticBody2D.new()
	body.collision_layer = 4            # as the land's rock
	body.collision_mask = 0
	add_child(body)
	look = Look.new()
	look.farm = self
	add_child(look)


# --- A bed -----------------------------------------------------------------------------------------------------------------

static func day() -> float:
	return LandLight.DAY_MINUTES * 60.0


static func tile_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.y / TILE))


## Where what grows on this tile stands (world).
static func foot(t: Vector2i) -> Vector2:
	return Vector2(t) * TILE + FOOT


## How many seconds in wet earth this takes from seed to ripe, or from stump to tree.
func needs(b: Dictionary) -> float:
	if int(b["up"]) == 2:
		return maxf(tools.tree_wait(), 1.0)
	return maxf((float(TREE_DAYS) if Plants.is_tree(b["p"]) else float(PLANT_DAYS)) * day(), 1.0)


## How long one watering lasts (seconds).
static func lasts() -> float:
	return maxf(float(WET_DAYS) * day() / maxf(float(SPEED), 0.01), 0.1)


## How much of it has grown by now (seconds in wet earth).
func so_far(b: Dictionary) -> float:
	var past := maxf(map.age - float(b["at"]), 0.0)
	var wet := past if int(b["up"]) == 2 else clampf(float(b["wet"]) - float(b["at"]), 0.0, past)
	return float(b["g"]) + (wet + (past - wet) * float(DRY)) * maxf(float(SPEED), 0.0)


## What the ground shows it remembers: the last plant picked here, till heather that takes it up is half grown ("" nothing).
func remembers(b: Dictionary) -> String:
	return b["left"] if b["p"] == "" else b["touch"] if share(b) < 0.5 else ""


## The same, 0 a seed to 1 ripe (a tree: grown).
func share(b: Dictionary) -> float:
	return 1.0 if int(b["up"]) == 1 else clampf(so_far(b) / needs(b), 0.0, 1.0) if b["p"] != "" else 0.0


## How wet its earth is: 2 just watered, 1 drying, 0 dry.
func wetness(b: Dictionary) -> int:
	var left := (float(b["wet"]) - map.age) / lasts()
	return 2 if left > 0.34 else 1 if left > 0.0 else 0


func ripe(b: Dictionary) -> bool:
	return b["p"] != "" and not Plants.is_tree(b["p"]) and share(b) >= 1.0


## Is this tile a bed of earth (a tree that has grown stands on grass again)?
func earth(t: Vector2i) -> bool:
	return beds.has(t) and int(beds[t]["up"]) == 0


## Does something grow on this tile, or stand there? (Nothing is built on it: build.gd, loot.gd.)
func grows(t: Vector2i) -> bool:
	return beds.has(t) and beds[t]["p"] != ""


## What it had grown is written down, before anything about it changes.
func _settle(b: Dictionary) -> void:
	b["g"] = snappedf(so_far(b), 0.1)
	b["at"] = snappedf(map.age, 0.1)


## Whose ground this tile is, and who draws it (null while nobody does): the Highlands, or a biome that has been laid (biomes.gd).
func map_at(t: Vector2i) -> LandMap:
	var its = map.own_map(t.x, t.y)
	return its if its != null else map


func land_at(t: Vector2i):
	return land if map.own_map(t.x, t.y) == null else game.biomes.view_at(t) if game.biomes != null else null


## The tools that work on this tile's ground (tools.gd `guests`): they know what grows wild there.
func tools_at(t: Vector2i):
	var its := map_at(t)
	for by in tools.guests:
		if by.map == its:
			return by
	return tools


func _put(t: Vector2i, b) -> void:
	if b == null:
		beds.erase(t)
	else:
		beds[t] = b
	var its := map_at(t)
	var now := its.tilled.duplicate()   # (a new dictionary: a painter may be reading the old one)
	if earth(t):
		now[t] = true
	else:
		now.erase(t)
	if now.has(t) != its.tilled.has(t):
		its.tilled = now
		_land_changed(t)
	_stop_at(t)
	look.changed(t)


func _land_changed(t: Vector2i) -> void:
	var its = land_at(t)
	if its != null:
		its.changed(t)
		if its.has_method("on_bed"):
			its.on_bed(t)


# --- What the thing in your hand would do ------------------------------------------------------------------------------------

## The tile player i aims at: their own or one of the eight round it, as when building.
func aim(i: int) -> Vector2i:
	return aim_at[i] if aim_at.has(i) else game.homes.aim_tile(i) if _homes() != null else Build.aimed(players[i])


## The same for the Builder's Tool, which reaches further.
func aim_tool(i: int) -> Vector2i:
	return aim_at[i] if aim_at.has(i) else game.homes.tool_tile(i) if _homes() != null else Build.tooled(players[i])


func _homes():
	return game.homes if game != null and "homes" in game else null


## What a press of the attack button does with `id` in player i's hand, aimed at tile t: [what, why not]. What: "hoe", "sow",
## "pour", "fill", "pick", "dry" (an empty can over thirsty earth), "" nothing.
func asks(i: int, id: String, t: Vector2i) -> Array:
	var b: Dictionary = beds.get(t, {})
	if not b.is_empty() and ripe(b):
		return ["pick", ""]
	match id:
		Work.HOE:
			var why := why_hoe(t)
			return ["hoe" if why == "" else "", why]
		Work.CAN:
			var left := int(tools.hands[i].water)
			if earth(t) and wetness(b) < 2 and left > 0:
				return ["pour", ""]
			if left < int(HOLDS) and water_near(i) != Vector2.INF:
				return ["fill", ""]
			if earth(t):
				return ["dry", "The can is empty"] if wetness(b) < 2 else ["", ""]
			return ["", "Nothing to water"]
	var no := why_sow(t, id)
	return ["sow" if no == "" else "", no]


## Why a hoe cannot turn this tile ("" if it can). A bed says nothing: there is nothing left to do.
func why_hoe(t: Vector2i) -> String:
	if not map.inside(t.x, t.y):
		return "Not here"
	if beds.has(t):
		return "Something grows here" if beds[t]["p"] != "" else "Dug already"
	var homes = _homes()
	var zone: String = homes._zone(t, false, true) if homes != null else ""
	if zone != "":
		return zone
	if not map.kind(t.x, t.y) in SOIL:
		return "Only stone here" if map.kind(t.x, t.y) != LandMap.WATER else "Too wet"
	if map.laid.has(Build.key(t)):
		return "A floor is here"
	if homes != null:
		var why: String = homes._free(t, false)
		if why != "":
			return why
	elif not map.walkable(t.x, t.y):
		return "No room here"
	return "Something is in the way" if _in_the_way(t) else ""


## Does something stand on this tile that a hoe does not take up: a chest, a tree, a post, a place's own piece?
func _in_the_way(t: Vector2i) -> bool:
	var nav = _nav()
	if nav != null and (nav.covered.has(Build.key(t)) or nav.blocked.has(Build.key(t))):
		return true
	var box := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE)).grow(-4.0)
	if _things_round(t).any(func(th): return tools.thing_class(th) != "" and tools.thing_foot(th).intersects(box)):
		return true
	var its := map_at(t)
	if "spots" in its and its.spots.any(func(s): return Vector2i(s["at"]) == t and s["kind"] != "gather"):
		return true
	return "stood" in its and its.stood.any(func(s): return (s["at"] - Vector2(t) - Vector2(0.5, 0.5)).length() < 1.2)


func _nav():
	return game.foes.nav if game != null and "foes" in game and game.foes != null else null


## The land's own things in the chunks round this tile.
func _things_round(t: Vector2i) -> Array:
	var out: Array = []
	var c := Vector2i((Vector2(t) / LandMap.CHUNK).floor())
	for k in 9:
		var o := c + Vector2i(k % 3 - 1, k / 3 - 1)
		out.append_array(map_at(o * LandMap.CHUNK).things_in(o.x, o.y))
	return out


func why_sow(t: Vector2i, id: String) -> String:
	if not earth(t):
		return "Needs dug earth"
	if beds[t]["p"] != "":
		return "Something grows here"
	return "Too near a tree" if Plants.is_tree(Plants.of_seed(id)) and _tree_by(t) else ""


## Does a tree stand, or grow, in the eight tiles round this one?
func _tree_by(t: Vector2i) -> bool:
	for k in 9:
		var o := t + Vector2i(k % 3 - 1, k / 3 - 1)
		if beds.has(o) and Plants.is_tree(beds[o]["p"]):
			return true
	return _things_round(t).any(func(th): return tools.thing_class(th) in tools.TREES and (tools.thing_foot(th).get_center() - foot(t)).length() < TILE * 1.6)


## Water a can can be filled from near player i: a well, a pool, a stream (its place, or INF).
func water_near(i: int) -> Vector2:
	var from: Vector2 = players[i].global_position
	var best := Vector2.INF
	if game != null and "brews" in game and game.brews != null:
		best = game.brews.water_near(from)
	else:
		var here := tile_of(from)
		for k in 25:
			var t := here + Vector2i(k % 5 - 2, k / 5 - 2)
			var at := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
			if map.inside(t.x, t.y) and map.kind(t.x, t.y) == LandMap.WATER and from.distance_to(at) < minf(REACH_WATER, from.distance_to(best)):
				best = at
	for k in _homes().things if _homes() != null else {}:
		var at: Vector2 = (Vector2(Build.tile_at(k)) + Vector2(1.0, 1.0)) * TILE
		if str(_homes().things[k]["id"]) == "well" and from.distance_to(at) < minf(REACH_WATER + 12.0, from.distance_to(best)):
			best = at
	return best


# --- Work --------------------------------------------------------------------------------------------------------------------

## Player i's hoe goes into tile t: what grows wild there is gathered, and it is dark earth from now on.
func hoe(i: int, t: Vector2i) -> bool:
	if why_hoe(t) != "":
		return false
	var mid := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
	var its = tools_at(t)
	for g in its.plants_near(mid):
		if not g.has("bed") and tile_of(Vector2(g["x"], g["y"]) * Art.PIXEL) == t:
			its._gather(i, {"plant": g, "class": g["class"], "at": mid})
	_put(t, {"p": "", "g": 0.0, "at": snappedf(map.age, 0.1), "wet": 0.0, "v": 0, "up": 0, "left": "", "touch": ""})
	return true


## The Builder's Tool on a bed: what grows comes up first (its seed, or what it was ripe with), then the grass comes back.
func turn_back(i: int, t: Vector2i) -> void:
	if not earth(t):
		return
	var b: Dictionary = beds[t]
	if ripe(b):
		harvest(i, t)
	elif b["p"] != "":
		_give(i, Plants.seed_of(b["p"]), 1, foot(t))
		b.merge({"p": "", "left": b["touch"], "touch": ""}, true)      # (what the heather had taken up is in the ground again)
		_put(t, b)
	else:
		_put(t, null)
		# (What grew here before the hoe is not there again at once.)
		for g in tools_at(t).plants_near(foot(t)):
			if tile_of(Vector2(g["x"], g["y"]) * Art.PIXEL) == t:
				map_at(t).pick(g["x"], g["y"], tools.REGROW)
		_land_changed(t)
	tools._burst(foot(t), 7, EARTH)
	Sounds.play(game, "hoe", "thud", -9.0, 1.35)


func sow(i: int, t: Vector2i, id: String) -> bool:
	if why_sow(t, id) != "" or not tools.bag_of(i).take(id, 1):
		return false
	var b: Dictionary = beds[t]
	b.merge({"p": Plants.of_seed(id), "g": 0.0, "at": snappedf(map.age, 0.1), "v": int(Sim.chance() * 4.0) % 4,
		"touch": b["left"] if Plants.of_seed(id) == Traces.HEATHER else "", "left": ""}, true)
	_put(t, b)
	look.hide_for(t, PutMove.seen_after(players[i]))
	return true


func pour(t: Vector2i) -> void:
	if earth(t):
		_settle(beds[t])
		beds[t]["wet"] = snappedf(map.age + lasts(), 0.1)
		_put(t, beds[t])


## Player i picks what is ripe on tile t: it is gone, and the earth is bare.
func harvest(i: int, t: Vector2i) -> void:
	var b: Dictionary = beds.get(t, {})
	if b.is_empty() or not ripe(b):
		return
	var item: String = b["p"]
	var at := foot(t) - Vector2(0, 6)
	grown[item] = int(grown.get(item, 0)) + 1
	var got := Traces.touched(item, [b["touch"]])
	b.merge({"p": "", "touch": "", "left": item if Traces.PLANTS.has(item) else ""}, true)
	_put(t, b)
	_petals(b["left"], at)
	tools._burst(at, 5, tools._cols(item))
	Sounds.mix(game, "gather_plant", [["swing", -12.0, 1.6], ["pickup", -14.0, 1.4]])
	_give(i, got, int(GIVES), at)
	_give(i, Plants.seed_of(item), 2 if Sim.chance() < float(SEED_AGAIN) else 1, at)


## A few petals come loose as it is picked, and drift down to where they stay.
func _petals(plant: String, at: Vector2) -> void:
	var cols := MixArt.petals(plant) if plant != "" else []
	for k in 9 if not cols.is_empty() else 0:
		tools.chips.append({"at": at + Vector2(tools.dice.randf_range(-9.0, 9.0), tools.dice.randf_range(-14.0, -4.0)), "vel": Vector2(tools.dice.randf_range(-26.0, 26.0), tools.dice.randf_range(-95.0, -55.0)),
			"life": tools.dice.randf_range(0.36, 0.5), "col": cols[tools.dice.randi() % cols.size()], "size": Vector2(2, 1) if k % 3 == 0 else Vector2(1, 1), "px": Art.NEW_PX})


## Player i has gathered a wild one: does its seed come with it?
func wild(i: int, item: String, at: Vector2) -> void:
	if begun and Plants.PLANTS.has(item) and Sim.chance() < float(WILD_SEED):
		_give(i, Plants.seed_of(item), 1, at)


## Into the inventory, seen to jump out and fly there (as what a tool wins: tools.gd).
func _give(i: int, item: String, n: int, at: Vector2) -> void:
	var away: Vector2 = (at - players[i].global_position).normalized()
	for k in tools.won(i, item, n, at):
		var spot: Vector2 = at + away * tools.dice.randf_range(4.0, 7.0) + away.rotated(PI * 0.5) * tools.dice.randf_range(3.0, 9.0) * (1.0 if k % 2 == 0 else -1.0)
		tools.flies.append({"from": at, "spot": spot, "i": i, "t": 0.0, "wait": tools.LIE + 0.08 * float(k), "item": item})


# --- What tools.gd finds here --------------------------------------------------------------------------------------------------

## The ripe plants near `from`, as tools.gd's `plants_near` lists the wild ones.
func ripe_near(from: Vector2, reach: float) -> Array:
	var out: Array = []
	var here := tile_of(from)
	for k in 49:
		var t := here + Vector2i(k % 7 - 3, k / 7 - 3)
		if beds.has(t) and foot(t).distance_to(from) < reach and ripe(beds[t]):
			var at := foot(t) / Art.PIXEL
			out.append({"n": beds[t]["p"], "x": int(at.x), "y": int(at.y), "size": look.size_of(t) * 0.4, "class": "wild", "item": beds[t]["p"], "bed": t})
	return out


## The trees and stumps an axe can strike near `from`, as the land's own things are: {n, x, y, f} and the bed.
func trees_near(from: Vector2) -> Array:
	var out: Array = []
	var here := tile_of(from)
	for k in 25:
		var t := here + Vector2i(k % 5 - 2, k / 5 - 2)
		if beds.has(t) and int(beds[t]["up"]) > 0:
			out.append(thing_of(t))
	return out


func thing_of(t: Vector2i) -> Dictionary:
	var b: Dictionary = beds[t]
	var at := foot(t) / Art.PIXEL
	var row: Array = Plants.TREES[b["p"]]
	return {"n": look.thing_name(b), "x": int(at.x), "y": int(at.y), "f": int(b["v"]) >= 2, "bed": t, "gives": row[5]}


## An axe has brought down what stood on tile t: a tree leaves its stump, which grows again; a stump leaves grass.
func struck_down(t: Vector2i) -> void:
	var b: Dictionary = beds[t]
	if int(b["up"]) == 2:
		_put(t, null)
		return
	b.merge({"up": 2, "g": 0.0, "at": snappedf(map.age, 0.1), "wet": 0.0}, true)
	_put(t, b)


## What the Builder's Tool of player p would take up here, as `extras` in tools.gd are ({}: nothing).
func tool_target(p) -> Dictionary:
	var i := players.find(p)
	var t := aim_tool(i) if i >= 0 else LandMap.NOWHERE
	if not earth(t):
		return {}
	var box := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE))
	return {"extra": {"box": box, "strike": func(by: int, _where = null, _worth = 1.0): turn_back(by, t)}, "at": box.get_center()}


# --- Building on it, standing against it ---------------------------------------------------------------------------------------

## Something has been built on these tiles: the bare earth under it is gone.
func built_on(tiles: Array) -> void:
	for t in tiles:
		if beds.has(t) and beds[t]["p"] == "":
			_put(t, null)


## A trunk and a stump stop you, and the enemies walk round them.
func _stop_at(t: Vector2i) -> void:
	var stands := beds.has(t) and int(beds[t]["up"]) > 0
	if stands == solid.has(t):
		return
	var nav = _nav()
	if not stands:
		(solid[t] as Node).queue_free()
		solid.erase(t)
		if nav != null:
			nav.unblock(t)
		return
	var size: Array = Plants.TREES[beds[t]["p"]][6]
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(size[0], size[1]) * Art.PIXEL
	shape.shape = box
	shape.position = foot(t) - Vector2(0, box.size.y * 0.5)
	body.add_child(shape)
	solid[t] = shape
	if nav != null:
		nav.block(t)


func _somebody_at(t: Vector2i) -> bool:
	var box := Rect2(foot(t) - Vector2(26, 26), Vector2(52, 40))
	return world.get_children().any(func(n): return n is CharacterBody2D and box.has_point(n.global_position + Vector2(0, 10)))


# --- Once a tick ---------------------------------------------------------------------------------------------------------------

func tick(_delta: float) -> void:
	_ticks += 1
	while marks.size() < players.size():
		marks.append([])
	if int(LAB_KIT) > 0:
		_kit()
	for i in players.size():
		marks[i] = _mark_for(i)
	if _ticks % EVERY == 0:
		begun = begun or range(players.size()).any(func(i): return tools.bag_of(i).count(Work.HOE) > 0)
		for t in beds.keys():
			var b: Dictionary = beds[t]
			# (A trunk does not come up under anybody: it waits until they have moved on.)
			if int(b["up"]) != 1 and Plants.is_tree(b["p"]) and share(b) >= 1.0 and not _somebody_at(t):
				b["up"] = 1
				_put(t, b)


func _mark_for(i: int) -> Array:
	var p = players[i]
	if not is_instance_valid(p) or p.is_down or p.frozen or p.hands_full:
		return []
	if tools.tool_of(i) == "mallet":
		var t := aim_tool(i)
		return [t, 1, "mallet"] if earth(t) and (_homes() == null or _homes().aims[i].is_empty()) else []
	var id: String = tools.slot_of(i, tools.hands[i].slot)
	if not Work.takes(id):
		return []
	var at := aim(i)
	var what: Array = asks(i, id, at)
	if what[0] == "fill":
		at = tile_of(water_near(i))
	return [at, 1 if not what[0] in ["", "dry"] else 0 if beds.has(at) else -1, id]


## The lab's: a hoe, a can, and some of what there is to sow, topped up.
func _kit() -> void:
	for i in players.size():
		var bag: Bag = tools.bag_of(i)
		for id in [Work.HOE, Work.CAN]:
			if bag.count(id) < 1:
				bag.add(id, 1)
		for id in ["heather_seed", "harebell_seed", "yarrow_seed", "foxglove_seed", "sloe_seed", "pine_sapling", "rowan_sapling", "oak_sapling"]:
			if bag.count(id) < 5:
				bag.add(id, 5 - bag.count(id))


# --- Saved with the world, and the same on both computers ----------------------------------------------------------------------

func net_state() -> Array:
	return [data()]


func data() -> Dictionary:
	var rows: Array = []
	for t in beds:
		var b: Dictionary = beds[t]
		rows.append([t.x, t.y, b["p"], b["g"], b["at"], b["wet"], b["v"], b["up"], b["left"], b["touch"]])
	return {"beds": rows, "grown": grown.duplicate(), "begun": begun}


## Puts back what a save holds (nothing when it holds none). A bed that no longer fits the land (a world laid out again) is
## gone, and its seed comes back with what was built (build.gd `give_back`).
func set_data(d) -> void:
	if not (d is Dictionary):
		return
	begun = d.get("begun") == true
	for p in d.get("grown", {}) if d.get("grown") is Dictionary else {}:
		if Plants.PLANTS.has(p):
			grown[p] = maxi(int(d["grown"][p]), 0)
	for r in d.get("beds", []) if d.get("beds") is Array else []:
		if not (r is Array) or r.size() < 8 or not (r[2] is String):
			continue
		var t := Vector2i(int(r[0]), int(r[1]))
		var known: bool = r[2] == "" or Plants.PLANTS.has(r[2]) or Plants.is_tree(r[2])
		if not known or beds.has(t):
			continue
		if why_hoe(t) != "":
			if _homes() != null and r[2] != "":
				_homes().back[Plants.seed_of(r[2])] = int(_homes().back.get(Plants.seed_of(r[2]), 0)) + 1
			continue
		_put(t, {"p": str(r[2]), "g": float(r[3]), "at": float(r[4]), "wet": float(r[5]), "v": clampi(int(r[6]), 0, 3), "up": clampi(int(r[7]), 0, 2) if Plants.is_tree(r[2]) else 0,
			"left": _trace(r, 8) if r[2] == "" else "", "touch": _trace(r, 9) if r[2] == Traces.HEATHER else ""})


## A plant a saved bed names there ("": none, or a save from before the ground remembered).
static func _trace(r: Array, n: int) -> String:
	return r[n] if r.size() > n and r[n] is String and Traces.PLANTS.has(r[n]) else ""
