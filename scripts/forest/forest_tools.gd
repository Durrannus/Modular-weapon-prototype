extends "res://scripts/highlands/tools.gd"
## The Highlands' tools in Hollowoak Forest: an axe fells the trees of its glades (forest_trees.gd) and takes their stumps
## out by the rules of the Highlands' pines. Only what is seen is the forest's own: its trees are made of nodes
## (forest_looks.gd `stand`), so they lean and fall as nodes, turned about their feet in steps. Rock cannot be dug yet
## and nothing is gathered by hand yet: iron, coal and the forest's plants come later.

const LEAN := 0.05                          # how far a struck tree's top leans (skew)
const TOPPLE := [[0.10, 0.05], [0.10, 0.14], [0.09, 0.32], [0.07, 0.62], [0.06, 0.98], [0.06, 1.30]]      # [seconds, turned this far (radians)]
const GONE := 0.7                           # a fallen tree fades over this long (seconds)
const LIES := 0.62                          # how far along its height the middle of its crown is


func plants_near(_from: Vector2) -> Array:
	return []


func look_for_ore() -> int:
	return 0


func _shake(thing: Dictionary, from: Vector2) -> void:
	lean(land.sprite_of(thing), from)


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
