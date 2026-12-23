extends "res://scripts/foes/wild.gd"
## The mountain goat (version 85; the Art builder's wildlife sheet). Rarer than the rest, it keeps to the foot of the
## rock (a ledge) and stands, chews and grazes. It sees you coming from farther off than the others (SHY) and RUNS (since
## version 142; it walked off before) until it is out of breath, and then walks; a blow makes it run again. It takes a few.
## Harder to catch, it leaves more: a large hide and a horn (loot.gd). Since version 130 (wild.gd) it runs slower than
## you walk, and once SAFE away it stands and watches until it is hit. (Claude's numbers.)

static var HP := 20.0
static var SPEED := 45.0             # grazing about
static var SHY := 320.0              # it runs when it sees you this near (it walked off from 150 before version 142)
static var WALK := 75.0              # going on once it is out of breath
static var RUN := 125.0              # running (a player walks at 165; 165 before version 130)
static var RUN_TIME := 2.5           # it runs this long after a blow
static var SAFE := 420.0             # it keeps going until you are this far, then stands (200 before version 142)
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
	if _far(SAFE):
		_ran = 0.0
		_stop()
		return Vector2.ZERO
	if _ran > 0.0 or not _spent:
		return _run_from(RUN if _ran <= 0.0 or not _spent else RUN / maxf(float(TIRED), 0.1), delta)      # (a blow gives it its legs back)
	return _run_from(WALK / maxf(float(TIRED), 0.1), delta)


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
