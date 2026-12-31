extends "res://scripts/highlands/tools.gd"
## The Highlands' tools in Hollowoak Forest, by the Highlands' rules: an axe fells the trees of its glades (forest_trees.gd) and
## takes their stumps out, a pickaxe digs the iron hills (forest_ores.gd), and its plants are gathered by hand
## (forest_plants.gd). Here is only what is the forest's own: what its rock, trees and plants give, their colours, and how
## they are seen: trees are made of nodes (forest_looks.gd `stand`), so they lean and fall as nodes, turned about their feet
## in steps.
##
## Claude's: a tile of iron takes 4 blows of a shoddy pickaxe and coal 3 (tools.gd NEED, in the lab; tin and copper take 3), any
## pickaxe digs both, one piece from a tile, and the forest's trees give oak wood, a thing of its own.

const ORE_COLS := {"iron_ore": ["4a3428", "6e4a34", "8a5a3c", "62666f", "868c9a", "c4c8d4"], "coal": ["141216", "1e1c20", "2a272c", "3c3a42", "5a5862", "46494e"]}
## The bits that fly off a plant as it is gathered.
const HERB_COLS := {"wood_sorrel": ["4a7a4a", "6c9a58", "e8e6da", "f4f2ea"], "fiddlehead": ["35503f", "5a7a3c", "7f9c50", "8a5a34"], "bog_myrtle": ["4c6440", "6c7844", "8a6a3c", "b08a4c"],
	"sloe": ["2a2a48", "3c3f6a", "6a70a0", "4c4438"], "foxglove": ["8a3c74", "b8609c", "d890b8", "4c6440"], "coltsfoot": ["d8a024", "f0c848", "f8e08c", "6c7844"]}
const OAK := "oak_wood"
const LEAN := 0.05                          # how far a struck tree's top leans (skew)
const TOPPLE := [[0.10, 0.05], [0.10, 0.14], [0.09, 0.32], [0.07, 0.62], [0.06, 0.98], [0.06, 1.30]]      # [seconds, turned this far (radians)]
var host                                    # the Highlands' tools, where the forest is part of a world: their hands, players and clock are these, and they say when a blow falls
const GONE := 0.7                           # a fallen tree fades over this long (seconds)
const LIES := 0.62                          # how far along its height the middle of its crown is


## In a world: the tools that work on the forest's ground (biomes.gd). What shows on the screen's edge is the Highlands' to draw.
func serve(host_) -> void:
	host = host_
	game = host.game
	players = host.players
	hands = host.hands
	extras = host.extras                         # (one list: whatever a tool can strike, on whichever ground it stands)
	host.guests.append(self)


func _ready() -> void:
	super()
	layer.visible = host == null


func tick(delta: float, busy: bool) -> void:
	if host == null:
		super(delta, busy)
		return
	clock = host.clock
	map.age = game.map.age
	_forget()


func _mine(i: int) -> bool:
	return host == null or host._for(players[i], hands[i].dir) == self


func find(p, h: Hand, dir: Vector2) -> Dictionary:
	var t := super(p, h, dir)
	if t.has("tile"):
		var ore := map.ore_at(t["tile"].x, t["tile"].y) as String
		if ore != "":
			t["gives"] = [ore, 1]
			t["as"] = ore.trim_suffix("_ore")
	elif t.has("thing") and not t["thing"].has("bed") and str(THING_GIVES[t["class"]][0]) == "wood":
		t["gives"] = [OAK, THING_GIVES[t["class"]][1]]
	return t


func plants_near(from: Vector2) -> Array:
	var out: Array = []
	for g in map.herbs:
		if (g["at"] * TILE).distance_to(from) < REACH + 40.0 and not map.is_picked(g["x"], g["y"]):
			var r: Array = land.looks.book[g["piece"]]["rect"]
			out.append({"n": g["piece"], "x": g["x"], "y": g["y"], "class": "wild", "item": g["item"], "size": Vector2(r[2], r[3]) * 0.4, "of": g})
	return out + farm.ripe_near(from, REACH + 40.0) if farm != null else out


func _gather(i: int, t: Dictionary) -> void:
	super(i, t)
	if t["plant"].has("bed"):
		return
	t["plant"]["of"]["piece"] = t["plant"]["of"]["cut"]
	land.restand(t["plant"]["of"])


func grow_back() -> void:
	super()
	for g in map.herbs:
		if g["piece"] == g["cut"] and not map.is_picked(g["x"], g["y"]):
			g["piece"] = g["grown"]
			land.restand(g)


## (In the lab's forest nothing can lie on the ground: what there is no room for is lost, and the screen says why.)
func full(i: int, words := "Your inventory is full") -> void:
	if host != null:
		super(i, words)
		return
	if clock - float(hands[i].full_at) >= FULL_AGAIN:
		hands[i].full_at = clock
		game.finds.say(words)


func _cols(what: String) -> Array:
	var own: Array = ORE_COLS.get(what, HERB_COLS.get(what, []))
	return own.map(func(c): return Color(c)) if not own.is_empty() else super(what)


func _sound(what: String) -> void:
	super("copper_ore" if what == "iron_ore" else "stone" if what == "coal" else what)


func look_for_ore() -> int:
	return 0


func _shake(thing: Dictionary, from: Vector2) -> void:
	lean(farm.look.sprite(thing["bed"]) if thing.has("bed") else land.sprite_of(thing), from)


## A standing piece leans away from a blow and settles.
static func lean(n: Node2D, from: Vector2) -> void:
	if n == null:
		return
	if n.has_meta("shake") and (n.get_meta("shake") as Tween).is_valid():
		(n.get_meta("shake") as Tween).kill()
	var away := (1.0 if from.x <= n.global_position.x else -1.0) * signf(n.scale.x)
	var tw := n.create_tween()
	n.set_meta("shake", tw)
	n.skew = LEAN * away
	tw.tween_interval(SWAY[0])
	tw.tween_property(n, "skew", -LEAN * 0.6 * away, 0.0)
	tw.tween_interval(SWAY[1])
	tw.tween_property(n, "skew", 0.0, 0.0)


func _fell(thing: Dictionary, from: Vector2) -> Array:
	if thing.has("bed"):
		return farm.look.topple(thing["bed"], from)
	var foot := Vector2(float(thing["x"]), float(thing["y"])) * UNIT
	var way := 1.0 if foot.x >= from.x else -1.0
	var tree: Node2D = land.stand_thing(thing)
	for n in tree.get_children():
		if n.z_index < 0 or n.has_meta("feet"):        # (its shadow and the ground at its foot stay where they are)
			n.queue_free()
	land.world.add_child(tree)
	var tw := tree.create_tween()
	var took := 0.0
	for step in TOPPLE:
		tw.tween_callback(tree.set_rotation.bind(float(step[1]) * way))
		tw.tween_interval(float(step[0]))
		took += float(step[0])
	tw.tween_property(tree, "modulate:a", 0.0, GONE)
	tw.tween_callback(tree.queue_free)
	var tall: float = float(land.looks.book[tree.get_meta("piece")]["foot"][1]) * land.UNIT
	return [foot + Vector2(way * tall * LIES, -10.0), took]
