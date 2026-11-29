extends "res://scripts/foes/wild.gd"
## The mountain goat (version 85; the Art builder's wildlife sheet). Rarer than the rest, it keeps to the foot of the
## rock (a ledge) and stands, chews and grazes. It sees you coming from farther off than the others (SHY) and WALKS
## AWAY, keeping its distance; hit it and it RUNS, about as fast as you, until it is well clear. It takes a few blows.
## Harder to catch, it leaves more: a large hide and a horn (loot.gd). (Claude's numbers.)

static var HP := 20.0
static var SPEED := 45.0             # grazing about
static var SHY := 150.0              # it walks off when you come this near
static var WALK := 75.0              # walking off
static var RUN := 165.0              # once it has been hit (a player walks at 165)
static var RUN_TIME := 2.5           # it runs this long after a blow
static var SAFE := 320.0             # it keeps going until nobody is this near
static var GRAZE := 0.4              # of its stops, the share where it grazes
const GRAZE_TIME := 3.0

var _ran := 0.0


func _setup() -> void:
	kind = "goat"
	super._setup()
	_stats()
	radius = 11.0
	knock_resist = 0.6
	color = Color("#4e3a2c")


func _stats() -> void:
	max_hp = HP
	speed = SPEED
	shy = SHY


func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	if not dead:
		_ran = RUN_TIME
	super.take_hit(dmg, dir, knockback, crit, num_color, stun, freeze_time)


func _flee(delta: float) -> Vector2:
	_ran = maxf(_ran - delta, 0.0)
	if mode in ["idle", "amble", "display"]:
		_set_mode("off")
	if _ran > 0.0:
		return _run_from(RUN, delta)
	if _dist() < SAFE:
		return _run_from(WALK, delta)
	if _dist() > 0.01:
		facing = (target.global_position - global_position).normalized()
	return Vector2.ZERO


## Some of its stops it grazes.
func _rest() -> void:
	if _dice.randf() < float(GRAZE):
		_set_mode("display", GRAZE_TIME)
	else:
		super._rest()


func _anim() -> Array:
	if _hit_showing():
		return ["hit", hit_anim, false]
	if mode == "display" and velocity.length() < 15.0:
		return ["graze", anim_time, true]
	return _walk_or_stand()
