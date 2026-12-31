extends "res://scripts/highlands/scenes/scene.gd"
## A THIEF: a goblin with a small sack over his shoulder, on his way home to his camp with it. He sees you and runs.
## Catch him and he drops the sack. Once he has seen anybody he does not stop before he is home; there he stands among his
## own with it, and once nobody could see him any more he and it are gone.

const Thief := preload("res://scripts/foes/thief.gd")

const SACK := [["tin_bar", 2], ["potion", 1], ["hide_small", 2], ["coins", 18]]
const HOME := 70.0                   # this near his camp he is home

var pack: Pack
var goblin
var goal := Vector2.INF


static func fits(g, t: Vector2i) -> bool:
	return g.open_round(t, 1) and g.camp_for(t) != Vector2.INF


func start() -> void:
	goal = game.scenes.camp_for(Vector2i((at / TILE).floor()))
	pack = _band([Thief], at, "goblins")
	goblin = pack.members[0]
	goblin.goal = goal
	pack.neutral = false


func tick(delta: float) -> void:
	super.tick(delta)
	if over or not is_instance_valid(goblin) or goblin.dead:
		return
	# (It all goes with him: his group's home, or he would turn round and walk back to where he was first seen; and the
	# scene's place, or it would be left behind in the middle of a chase.)
	at = goblin.global_position
	pack.home = at
	goblin.home = at
	pack.feud = pack.alert
	if at.distance_to(goal) < HOME:
		over = true
		pack.feud = false
		goblin.goal = at


func _fell(e) -> void:
	super._fell(e)
	over = true
	var f: Array = SACK[mini(int(Sim.chance() * SACK.size()), SACK.size() - 1)]
	var who: int = game.loot.nearest(e.global_position)
	if who >= 0:
		game.loot.give(who, f[0], f[1], e.global_position, 0.1)
