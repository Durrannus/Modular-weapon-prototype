extends "res://scripts/forest/foes/forest_foe.gd"
## The walking stump (30 December 2026). The Bible: "looks like an ordinary stump until you get close, then shoves you into bog
## or thorns". "Walks round until you are between it and bog or thorns, leans back and shoves. With neither close by, it smacks
## down with a branch. Keep your back to clear ground. It is slow, and off balance for 1 s after a shove."
##
## It looks for bog or thorns a shove could throw you into (`_ground_for`), and walks to the spot straight across from it. If
## you will not stand for that (PATIENCE), or there is no such ground, it raises a root and brings it down.
##
## A blow does not stop it: it is heavy, so step away, or round it. Its numbers are Claude's first ones (all in the lab).

static var HP := 110.0
static var SPEED := 60.0
static var NEAR := 84.0              # it stirs when somebody is this near (world units)
static var SHOVE := 8.0
static var SHOVE_TILES := 4.0        # how far it throws you
static var SMACK := 14.0
static var WINDUP := 0.6
static var OFF := 1.0                # off balance after a shove
static var REST := 0.9               # after a smack
static var PATIENCE := 2.5           # walking round this long with you in reach, it smacks instead
static var REACH := 66.0             # a shove or a smack reaches so far from its middle
static var UP := 0.72               # getting up when it stirs
const ARC := 0.9
const LOCK := 0.15                   # its aim stops following you this long before the blow
const STOP := 56.0                   # it stands this far from you to strike
const LINED := 0.5                   # near enough in line with the thorns behind you (radians)
const LANDS := 0.045                 # the blow lands this long into its strip
const SHOVE_LEN := 0.3
const SMACK_LEN := 0.455
const SLOWS := 1800.0                # (how a throw slows: player.gd)

var _behind := Vector2.ZERO          # the way from you to the bog or the thorns (none: ZERO)
var _look_t := 0.0
var _round := 0.0                    # how long it has been walking round you
var _wait := 0.0


func _up_takes() -> float:
	return UP


func _setup() -> void:
	kind = "walking_stump"
	_stats()
	radius = 22.0
	contact_damage = 0.0
	knock_resist = 0.12
	flinch = 0.0
	color = WOOD[0]


func _stats() -> void:
	max_hp = HP
	speed = SPEED


func near() -> float:
	return NEAR


## Wood: what hits stone and shields hard (a rock element's blow) hits it hard.
func carries_shield() -> bool:
	return true


func _fight(delta: float) -> Vector2:
	var to: Vector2 = target.global_position - global_position
	var dist := to.length()
	match mode:
		"shove_windup", "smack_windup":
			if mode_t > LOCK and dist > 0.01:
				facing = to / dist
			if mode_t <= 0.0:
				var what := mode.trim_suffix("_windup")
				_set_mode(what, SHOVE_LEN if what == "shove" else SMACK_LEN)
				Sounds.play(self, "foe_heave", "swing", -5.0, 0.6)
		"shove":
			if _lands(LANDS, SHOVE_LEN, delta):
				_shove()
			if mode_t <= 0.0:
				_set_mode("open", OFF)
		"smack":
			if _lands(LANDS, SMACK_LEN, delta):
				_smack()
			if mode_t <= 0.0:
				_set_mode("rest", REST)
		"open", "rest":
			if mode_t <= 0.0:
				_set_mode("walk")
				_round = 0.0
				_look_t = 0.0
				_wait = Sim.between(0.1, 0.5)
		_:
			return _stalk(to, dist, delta)
	return Vector2.ZERO


## Walking round to the far side of you from the thorns, or straight at you.
func _stalk(to: Vector2, dist: float, delta: float) -> Vector2:
	if mode != "walk":
		_set_mode("walk")
	_wait -= delta
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		_behind = _ground_for(target.global_position)
	var there := dist < REACH - 4.0 and sees(target.global_position)
	if there:
		_round += delta
	if there and _wait <= 0.0:
		if _behind != Vector2.ZERO and absf(to.angle_to(_behind)) < LINED:
			return _wind_up("shove_windup", to)
		if _behind == Vector2.ZERO or _round > PATIENCE:
			return _wind_up("smack_windup", to)
	var goal: Vector2 = target.global_position
	if _behind != Vector2.ZERO:
		# Round you, never through you: it goes to a spot a little further round each time.
		var now := (-to).angle()
		var turn := angle_difference(now, (-_behind).angle())
		goal += Vector2.from_angle(now + clampf(turn, -0.7, 0.7)) * (STOP if absf(turn) < 0.7 else STOP + 14.0)
	elif dist < STOP:
		facing = to.normalized() if dist > 0.01 else facing
		return Vector2.ZERO
	var v := _go(goal, speed, delta)
	facing = to.normalized() if dist > 0.01 else facing
	return v


func _wind_up(which: String, to: Vector2) -> Vector2:
	facing = to.normalized()
	_set_mode(which, WINDUP)
	Sfx.play(self, "rumble", -16.0, 1.5)
	return Vector2.ZERO


## The way from `at` to the nearest bog or thorns a shove from here would reach, that this one can also get behind you for.
## The nearer to where it stands now the better. ZERO: there is none.
func _ground_for(at: Vector2) -> Vector2:
	if nav == null or not ("thick" in nav.map):
		return Vector2.ZERO
	var best := Vector2.ZERO
	var best_cost := INF
	var now := (at - global_position).angle()
	for k in 16:
		var way := Vector2.from_angle(TAU * k / 16.0)
		var far := _thorns_along(at, way)
		if far < 0.0 or not nav.is_free(nav.tile_of(at - way * STOP)):
			continue
		var cost := absf(angle_difference(now, way.angle())) + far / (TILE * 3.0)
		if cost < best_cost:
			best_cost = cost
			best = way
	return best


## How far from `at` this way bog or thorns begin, within a shove: -1 if there are none, or a tree or a rock comes first.
func _thorns_along(at: Vector2, way: Vector2) -> float:
	var far := 16.0
	while far <= SHOVE_TILES * TILE:
		var t: Vector2i = nav.tile_of(at + way * far)
		if not nav.map.walkable(t.x, t.y):
			var i := ForestMap.key(t.x, t.y)
			return far if nav.map.thick[i] == ForestMap.BRAMBLES or nav.map.kinds[i] == ForestMap.WATER else -1.0
		far += 16.0
	return -1.0


func _shove() -> void:
	Sfx.play(self, "slam", -10.0, 1.2)
	for p in _before(REACH + 8.0, ARC):
		if not p.can_be_hit(self):
			continue
		var way := _throw(p.global_position)
		p.take_damage(SHOVE, global_position, self)
		if p.is_down:
			continue
		p.shove(way * sqrt(2.0 * SLOWS * SHOVE_TILES * TILE))
		Ills.of(p).thrown(way)


## The way it throws you from `at`: the way it faces, or a little to the side of it if that is where the thorns are.
func _throw(at: Vector2) -> Vector2:
	if nav != null and "thick" in nav.map:
		for turn: float in [0.0, 0.15, -0.15, 0.3, -0.3, 0.45, -0.45]:
			if _thorns_along(at, facing.rotated(turn)) >= 0.0:
				return facing.rotated(turn)
	return facing


func _smack() -> void:
	Sfx.play(self, "slam", -8.0, 0.9)
	Bits.burst(self, global_position + facing * 48.0 + _feet(), 6, Bits.BARK, 10.0, 60.0)
	for p in _before(REACH + 8.0, ARC * 0.7):
		if p.can_be_hit(self):
			p.take_damage(SMACK, global_position, self)


func _risen() -> void:
	Bits.burst(self, global_position + _feet(), 10, Bits.BARK, 26.0, 50.0)
	_wait = 0.3


func _doing() -> Array:
	match mode:
		"shove_windup", "smack_windup":
			return _fit(mode, 1.0 - mode_t / maxf(WINDUP, 0.01))
		"shove":
			return ["shove", SHOVE_LEN - mode_t, false]
		"smack":
			return ["smack", SMACK_LEN - mode_t, false]
		"open":
			return _fit("off_balance", 1.0 - mode_t / maxf(OFF, 0.01))
	return []


func _faces_its_way() -> bool:
	return mode != "walk"


func _death_sound() -> void:
	Sfx.play(self, "slam", -8.0, 0.7)
