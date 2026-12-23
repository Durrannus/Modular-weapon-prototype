extends "res://scripts/foes/wild.gd"
## The ptarmigan (version 85; the Art builder's wildlife sheet). It sits among the heather and pecks about, hardly
## moving. Come within SHY of it and it BURSTS UP out of the heather (flush), then FLIES OFF away from you, low and
## quick, and comes down to sit again a good way off; come near again and it goes up again. It leaves feathers
## (loot.gd). Since version 130 (wild.gd) it flies slower than you walk, only until you are SAFE away, and once down
## it stays down until it is hit. (Claude's numbers.)

static var HP := 4.0
static var SPEED := 30.0             # pottering about
static var SHY := 190.0              # it goes up when it sees you this near (70 before version 142: it still sits tightest)
static var FLY := 140.0              # flying off (230 before version 130; a player walks at 165)
static var FLY_TIME := 1.3           # before it comes down again
static var SAFE := 300.0             # it comes down sooner once you are this far away (160 before version 142)
const FLUSH := 0.25                  # bursting up (the flush strip: 3 frames at 12 a second)


func _setup() -> void:
	kind = "ptarmigan"
	super._setup()
	_stats()
	radius = 6.0
	color = Color("#7a6050")


func _stats() -> void:
	max_hp = HP
	speed = SPEED
	shy = SHY


func _reach() -> float:
	return TILE * 1.2            # (it keeps to its patch of heather)


func _flee(delta: float) -> Vector2:
	match mode:
		"flush":
			if _dist() > 0.01:
				facing = (global_position - target.global_position).normalized()
			if mode_t <= 0.0:
				_set_mode("fly", FLY_TIME)
			return Vector2.ZERO
		"fly":
			if mode_t <= 0.0 or _far(SAFE):
				_stop()
				return Vector2.ZERO
			return _run_from(FLY, delta)
		"down":
			if _dist() < SHY:
				_set_mode("flush", FLUSH)
				Sfx.play(self, "swing", -16.0, 1.6)
			return Vector2.ZERO
		_:
			_set_mode("flush", FLUSH)
			Sfx.play(self, "swing", -16.0, 1.6)
	return Vector2.ZERO


func _stop() -> void:
	super._stop()
	_set_mode("down", 0.0)


func _startled() -> void:
	_set_mode("flush", FLUSH)
	Sfx.play(self, "swing", -16.0, 1.6)


func _anim() -> Array:
	if _hit_showing():
		return ["hit", hit_anim, false]
	match mode:
		"flush":
			return ["flush", FLUSH - mode_t, false]
		"fly":
			return ["fly", anim_time, true]
	return _walk_or_stand()
