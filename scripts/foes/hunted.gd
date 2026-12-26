extends "res://scripts/foes/hound.gd"
## The leader of the Hound Den's pack while she hunts whoever comes into her tunnels (den_hunt.gd; Claude's). She fights
## as she does in her lair but calls nobody, and she is never killed out here: once her health is down to `least`, by a
## blow, a rune, a burn, an Execution or anything else, she breaks off, nothing can touch her, and she runs for
## `run_to`. What she carries (the Warhorn's mouthpiece, an elite's leavings) is had from her in the lair.

signal slipped                       # she has had enough of this fight

const FLEE := 330.0                  # how fast she goes (world units a second: a player walks 220)
const AWAY := 5.0                    # seconds, and then she is gone whatever is in her way
const HOME := 15.0                   # the same while somebody could see her bed: they see her all the way in

var least := 1.0                     # her health never goes below this out here
var run_to := Vector2.ZERO
var fleeing := false
var homing := false                  # it is her bed she runs for
var watched := false                 # somebody's screen could show it (den_hunt.gd)
var gone := false                    # she is out of sight, or has run long enough: she can be taken off the land
var _ran := 0.0


func _may_howl() -> bool:
	return false


## Every way there is to hurt an enemy comes through here.
func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	if fleeing or dead:
		return
	super._apply_damage(minf(dmg, maxf(hp - least, 0.0)), crit, num_color)
	if hp <= least + 0.01:
		_slip()


func _die() -> void:
	_slip()


func _slip() -> void:
	hp = maxf(hp, least)
	if fleeing:
		return
	_break_off()
	slipped.emit()


## Somebody could see her bed: she makes for it, whatever she was at.
func go_home(bed: Vector2) -> void:
	if not fleeing:
		_break_off()
	homing = true
	run_to = bed


func _break_off() -> void:
	fleeing = true
	immune = true
	contact_damage = 0.0
	collision_layer = 0                # (nobody shuts her way)
	collision_mask = 4
	_shake_off()
	remove_from_group("hounds")
	Sounds.hush("hound_howl")
	Sounds.foe(self, "hurt")
	_set_mode("circle")


## Whatever had hold of her has it no more.
func _shake_off() -> void:
	staggered = 0.0
	stun_time = 0.0
	hit_stun = 0.0
	freeze = 0.0
	slow_time = 0.0
	burn_time = 0.0
	challenge_left = 0.0
	heel_left = 0.0
	startled = 0.0


func _physics_process(delta: float) -> void:
	if fleeing:
		_shake_off()
	super._physics_process(delta)
	if not fleeing:
		return
	_ran += delta
	var most := HOME if watched else AWAY
	modulate.a = clampf((most - _ran) / 0.5, 0.0, 1.0)
	var near := INF
	for p in players():
		near = minf(near, p.global_position.distance_to(global_position))
	gone = _ran >= most or global_position.distance_to(run_to) < 40.0
	if not watched and near > 420.0 and players().all(func(p): return not sees(p.global_position)):
		gone = true


func _think(delta: float) -> Vector2:
	if not fleeing:
		return super._think(delta)
	var v := _go(run_to, FLEE, delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


func _calm(delta: float) -> Vector2:
	return _go(home, SPEED, delta)
