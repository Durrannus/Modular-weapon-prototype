extends Node
## WHAT GOES ON IN HOLLOWOAK FOREST WHERE IT IS PART OF A WORLD (README, "Joining the forest to the world, step four"). The forest was
## built as a game of its own in the lab (forest.gd); here its parts are hung on the Highlands' systems instead, so that everything
## there is, its night, its loot, its saves and its two players, holds on both grounds:
##   tools    forest_tools.gd says what a tool does on its ground; the hands, the packs and the clock are the Highlands'
##   finds    forest_finds.gd: roots, honey, mushrooms, hoards and the small things, on the Highlands' lists of what can be used and struck
##   chests   the Highlands' own chests (loot.gd), theirs to fill, open and keep
##   Sparks   the Highlands' own (forge_sparks.gd): three in the rock, two at the foot of an old tree
##   people   the herbalist and the lost woodcutter (herbalist.gd, woodcutter.gd): their words, her shop, his room at the players' base
##   trader   the goblin in the roots, whose stall at the goblins' market waits for him (stuck_goblin.gd)
##   enemies  the forest's groups (foes/forest_plan.gd) join the land's, and what they do besides hurting (ills.gd) is ticked here
## biomes.gd makes it in the tick the forest's ground is all there, on both computers in the same one; so it is part of the
## game's rules, and nothing in it goes by how a computer draws.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Tools := preload("res://scripts/forest/forest_tools.gd")
const Finds := preload("res://scripts/forest/forest_finds.gd")
const Trees := preload("res://scripts/forest/forest_trees.gd")
const Plan := preload("res://scripts/forest/foes/forest_plan.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const Woodcutter := preload("res://scripts/forest/woodcutter.gd")
const StuckGoblin := preload("res://scripts/forest/stuck_goblin.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")

const CHEST_ID := 11000               # its chests' own numbers in the world's save (the ways' go from 9400 on, a hundred a way: sixteen ways fit)
const CHEST_KIND := {"secret": "hidden", "place": "site"}      # what a chest holds, as the Highlands' of that kind (else a plain one)

static var FOES := 1                  # (the checks: 0 leaves the forest empty)

var game
var map: ForestMap
var view                              # forest_view.gd
var tools: Tools
var finds: Finds
var herbalist: Herbalist
var woodcutter: Woodcutter
var stuck: StuckGoblin
var groups := []                      # its groups' numbers among the land's


## `favour`: what the herbalist wants (herb_plan.gd; {}: worked out now). `kept`: what the save has of its people.
func setup(game_, map_: ForestMap, view_, favour := {}, kept = null) -> void:
	game = game_
	map = map_
	view = view_
	tools = Tools.new()
	tools.name = "ForestTools"
	tools.map = map
	tools.land = view
	tools.serve(game.tools)
	tools.farm = game.farm
	add_child(tools)
	finds = Finds.new()
	finds.name = "ForestFinds"
	finds.host = game
	finds.game = game
	finds.map = map
	finds.land = view
	finds.tools = tools
	finds.players = game.players
	add_child(finds)
	finds.setup()
	game.loot.more(chests(map, game.world_seed), game.world_save)
	game.sparks.more(sparks(map))
	_people()
	_folk(favour, kept)


## Its chests, as loot_plan.gd's entries. Ore of the forest's own, iron, is in them where the Highlands' hold tin and copper.
static func chests(map_: ForestMap, number: int) -> Array:
	var out: Array = []
	for n in map_.spots.size():
		var s: Dictionary = map_.spots[n]
		if s["kind"] != "chest" and not (s["kind"] == "ancient" and s["what"] == "chest"):
			continue
		var at := _by_the_tree(map_, s["at"]) if s["kind"] == "ancient" else Vector2i(s["at"])
		var c := {"id": CHEST_ID + n, "pocket": -1, "kind": CHEST_KIND.get(s["where"], "plain"), "tile": at, "foot": Vector2(at.x * 16 + 8, at.y * 16 + 13)}
		c.merge(LootPlan._holds(number, c["id"], c["kind"], true, 3, true))
		for it in c["items"]:
			if it[0] in ["tin_ore", "copper_ore"]:
				it[0] = "iron_ore"
		out.append(c)
	return out


## Where its Forge Sparks lie: in the rooms in the rock, and at the feet of old trees.
static func sparks(map_: ForestMap) -> Array:
	var out: Array = []
	for s in map_.spots:
		if s["kind"] == "spark":
			out.append(Vector2i(s["at"]))
		elif s["kind"] == "ancient" and s["what"] == "spark":
			out.append(_by_the_tree(map_, s["at"]))
	return out


## The first open tile in front of an old tree's trunk.
static func _by_the_tree(map_: ForestMap, at: Vector2i) -> Vector2i:
	for off: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(2, 2), Vector2i(-2, 2)]:
		if map_.walkable(at.x + off.x, at.y + off.y):
			return at + off
	return at


func _people() -> void:
	game.foes.nav.looks = view.looks
	for g: Dictionary in Plan.make(map) if FOES > 0 else []:
		g["id"] = game.foes.plan.size()
		g["pocket"] = -1
		g["site"] = ""
		groups.append(g["id"])
		game.foes.plan.append(g)
	for p in game.players:
		p.knocked_out.connect(func(who): Ills.of(who).fell())


## The herbalist and the woodcutter. He may live at the players' base already: he is there from the first moment.
func _folk(favour: Dictionary, kept) -> void:
	herbalist = Herbalist.new()
	herbalist.name = "Herbalist"
	herbalist.plan = favour
	woodcutter = Woodcutter.new()
	woodcutter.name = "Woodcutter"
	woodcutter.land = view
	woodcutter.foes = game.foes
	woodcutter.homes = game.homes
	for one in [herbalist, woodcutter]:
		one.game = game
		one.map = map
		one.world = game.world
		one.players = game.players
		one.tools = game.tools
		one.ui = game.ui
		one.loot = game.loot
		one.set_world_data(kept)
		add_child(one)
		one.setup()
		game.interactables.append_array(one.uses)
	herbalist.shop.root.visibility_changed.connect(game.screens_changed)
	stuck = StuckGoblin.new()
	stuck.name = "StuckGoblin"
	stuck.game = game
	stuck.map = map
	stuck.players = game.players
	add_child(stuck)
	stuck.setup()


## What is asked of whoever is in the forest: her satchel first, he can wait.
func aim() -> String:
	return herbalist.aim() if herbalist.aim() != "" else woodcutter.aim()


func world_data() -> Dictionary:
	return herbalist.world_data().merged(woodcutter.world_data()).merged(stuck.world_data())


func tick(delta: float) -> void:
	finds.tick(delta, false)
	herbalist.tick(delta)
	woodcutter.tick(delta)
	stuck.tick(delta)
	for i in game.players.size():
		var p = game.players[i]
		if is_instance_valid(p):
			Ills.of(p).mossy = game.gear.boots_of(i) == Wares.MOSSWEAVE
			Ills.of(p).tick(p, game.map, delta)
			p.ailing = Ills.of(p).pace() * finds.pace(i)


func _process(delta: float) -> void:
	for p in game.players:
		if is_instance_valid(p):
			Ills.of(p).show(p, delta)


## A tile has been dug: if it was the wall of a room shut in the rock, the whole of it is open.
func dug(tile: Vector2i) -> void:
	var v := map.veil_at(tile.x, tile.y)
	if v < 0:
		return
	map.unveil(v)
	var tiles := Array(map.veils[v]["tiles"]).map(func(i): return ForestMap.tile(i))
	for t: Vector2i in tiles:
		view.changed(t)
		game.foes.nav.tile_changed(t)
	view.dug(tiles)


func net_state() -> Array:
	return finds.net_state() + herbalist.net_state() + woodcutter.net_state() + stuck.net_state() + game.players.map(func(p): return Ills.of(p).net_state()) \
		+ [map.things.size(), map.dug.size(), map.opened.size(), map.picked.size(), map.regrow.size(), groups.size()]
