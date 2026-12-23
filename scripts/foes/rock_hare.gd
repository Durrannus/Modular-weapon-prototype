extends "res://scripts/foes/wild.gd"
## The rock hare (version 85; the Art builder's wildlife sheet). It sits about its home and now and then hops a
## little way. Come within SHY of it and it BOLTS: a burst of running away from you, jinking from side to side, then
## it sits up for a moment to look, and bolts again while you are still within SAFE. Once SAFE away it sits and stays
## sat until it is hit (version 130, wild.gd), and it bolts slower than you walk. One good blow is enough. It leaves a
## small hide and gut (loot.gd). (Claude's numbers.)

static var HP := 5.0
static var SPEED := 60.0             # hopping about
static var SHY := 256.0              # it bolts when it sees you this near (90 before version 142)
static var BOLT := 130.0             # running off (a player walks at 165; 200 before version 130)
static var BOLT_TIME := 0.8          # one burst
static var LOOK := 0.6               # the moment it sits up between bursts
static var SAFE := 330.0             # it bolts again while you are this near; this far away it stops (150 before version 142)
const HARD_BY := 130.0               # with you this close it does not sit up to look between bursts
const JINK := 0.5                    # how far each jink turns it (radians)
const JINK_EVERY := 0.25

var _jink := 0.0
var _jink_t := 0.0


func _setup() -> void:
	kind = "rock_hare"
	super._setup()
	_stats()
	radius = 7.0
	color = Color("#6a4a36")


func _stats() -> void:
	max_hp = HP
	speed = SPEED
	shy = SHY


func _flee(delta: float) -> Vector2:
	match mode:
		"bolt":
			if _far(SAFE):
				_stop()
				return Vector2.ZERO
			if mode_t <= 0.0 and _dist() > HARD_BY:
				_set_mode("look", LOOK)
				return Vector2.ZERO
			_jink_t -= delta
			if _jink_t <= 0.0:
				_jink_t = JINK_EVERY
				_jink = JINK if _jink <= 0.0 else -JINK
			var v := _run_from(BOLT, delta)
			return v.rotated(_jink)
		"look":
			_wind(delta, false)
			if _dist() > 0.01:
				facing = (target.global_position - global_position).normalized() * -1.0
			if (mode_t <= 0.0 and _dist() < SAFE) or _dist() < HARD_BY:
				_set_mode("bolt", BOLT_TIME)
			return Vector2.ZERO
		_:
			_set_mode("bolt", BOLT_TIME)
			Sfx.play(self, "swing", -20.0, 2.2)
	return Vector2.ZERO


func _stop() -> void:
	super._stop()
	_set_mode("look", 0.0)


func _startled() -> void:
	_set_mode("bolt", BOLT_TIME)


func _anim() -> Array:
	if _hit_showing():
		return ["hit", hit_anim, false]
	if mode == "bolt" and velocity.length() > 15.0:
		return ["run", anim_time, true]
	return _walk_or_stand()
