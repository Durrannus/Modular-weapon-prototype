extends "res://scripts/forest/foes/forest_foe.gd"
## Root grabbers (30 December 2026). The Bible: "small and weak, in packs; they hold your feet". "Packs of four or five jump at
## your feet and cling. Each one slows you, and three at once hold you still. One wide swing knocks them all off. Don't let
## three get on."
##
## They lie as roots across the ground until you are among them. Each runs up, crouches (the warning) and leaps for your feet; a
## leap that finds them clings there. Any blow of yours that sweeps wide, or a dodge, throws off all that cling; a blow that
## strikes one throws that one. What being clung to does is ills.gd's.
##
## Claude's: every number but the Bible's, that one lets go by itself after CLING seconds (so a bow or a staff is not stuck
## with them), and that they leap no closer together than TURNS.

static var HP := 14.0
static var SPEED := 104.0
static var NEAR := 128.0
static var JUMP := 3.0               # what a leap does
static var FROM := 74.0              # it leaps from this near
static var CROUCH := 0.35            # the warning
static var FLY := 0.3
static var CLING := 5.0              # it holds on this long at most
static var KNOCKED := 0.45           # swept off, it is this long in the air ...
static var DAZED := 1.0              # ... and this long getting its roots under it
static var LEAD := 0.6               # it leaps this share of the way to where you will be (walk another way and it misses)
static var REST := 0.9               # after a leap that missed
static var TURNS := 0.35             # between one's crouch and the next one's at the same player
static var UP := 0.49               # getting up when it stirs
const FEET := 10.0                   # how far from the middle of you it clings (world units: the picture is drawn for it)
const LANDS_ON := 26.0               # its leap takes hold if your feet are this near where it comes down
const WIDE := 100.0                  # a swing of at least this many degrees sweeps them all off
const SWEPT := 320.0

var look := 0
var on = null                        # whom it clings to
var _at := 0.0                       # where round their feet
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _wait := 0.0
var _round_way := 0.0                     # which way round it comes at you
var _seen_blow := -9.0


func _up_takes() -> float:
	return UP


func _setup() -> void:
	kind = "root_grabber"
	_stats()
	radius = 9.0
	contact_damage = 0.0
	knock_resist = 1.0
	color = WOOD[1]
	_wait = Sim.between(0.0, 0.7)
	_round_way = Sim.between(-1.2, 1.2)
	add_to_group("grabbers")


func _ready() -> void:
	look = absi(int(round(position.x)) * 3 + int(round(position.y)) * 5) % 2
	super._ready()


func look_name() -> String:
	return "root_grabber" if look == 0 else "root_grabber_b"


func _stats() -> void:
	max_hp = HP
	speed = SPEED


func near() -> float:
	return NEAR


func carries_shield() -> bool:
	return true                      # (wood: walking_stump.gd)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if mode == "cling" and not dead:
		_hang_on()


func _fight(delta: float) -> Vector2:
	var to: Vector2 = target.global_position - global_position
	var dist := to.length()
	match mode:
		"crouch":
			if dist > 0.01 and mode_t > 0.1:
				facing = to / dist
			if mode_t <= 0.0:
				_leap(to)
		"leap":
			if mode_t <= 0.0:
				_come_down()
				return Vector2.ZERO
			return (_to - _from) / maxf(FLY, 0.05)
		"cling":
			if not is_instance_valid(on) or on.is_down or mode_t <= 0.0:
				_let_go(Vector2.ZERO)
		"dazed":                         # (thrown off: in the air, then finding its feet)
			if mode_t <= 0.0:
				_set_mode("go")
				_wait = Sim.between(0.3, 1.1)
		"rest":
			if mode_t <= 0.0:
				_set_mode("go")
				_wait = Sim.between(0.0, 0.6)
		_:
			return _run_up(to, dist, delta)
	return Vector2.ZERO


## Up to you, each a little to its own side, not on top of one another.
func _run_up(to: Vector2, dist: float, delta: float) -> Vector2:
	if mode != "go":
		_set_mode("go")
	_wait -= delta
	var ills = Ills.of(target)
	if dist < FROM and _wait <= 0.0 and sees(target.global_position) and ills.clinging.size() < 5 and target.game_time >= _due():
		target.set_meta("grabs_due", target.game_time + float(TURNS))
		facing = to.normalized()
		_set_mode("crouch", CROUCH)
		Sfx.play(self, "warn", -20.0, 1.7)
		return Vector2.ZERO
	var goal: Vector2 = target.global_position
	if dist > FROM * 0.8:
		goal -= to.normalized().rotated(_round_way) * FROM * 0.7
	elif dist < FROM * 0.55:
		goal = global_position - to.normalized() * 40.0
	else:
		facing = to.normalized()
		return to.orthogonal().normalized() * signf(_round_way + 0.01) * speed * 0.35
	var v := _go(goal, speed, delta)
	for e in allies():
		var gap: Vector2 = global_position - e.global_position
		if gap.length() < 26.0 and gap.length() > 0.1 and e.kind == kind:
			v += gap.normalized() * speed * 0.5
	return v.limit_length(speed * pace())


func _due() -> float:
	return float(target.get_meta("grabs_due", 0.0))


func _leap(to: Vector2) -> void:
	_from = global_position
	_to = global_position + (to + (target.velocity as Vector2).limit_length(200.0) * FLY * LEAD).limit_length(FROM + 26.0)
	_set_mode("leap", FLY)
	Sfx.play(self, "dodge", -14.0, 1.5)


func _come_down() -> void:
	for p in players():
		if p.global_position.distance_to(global_position) > LANDS_ON or not p.is_in_group("player"):
			continue
		if p.dodging():
			p.can_be_hit(self)           # (a leap dodged through counts as one)
			continue
		if p.can_be_hit(self):
			var was: Vector2 = p.hurt_vel
			p.take_damage(JUMP, Vector2.INF, self)
			p.hurt_vel = was             # (it holds on: it does not throw you back)
		if p.is_down:
			continue
		on = p
		_at = (global_position - p.global_position).angle()
		_seen_blow = p.landed_at
		Ills.of(p).clinging.append(self)
		collision_layer = 0
		collision_mask = 0
		_set_mode("cling", CLING)
		Sfx.play(self, "thud", -14.0, 1.4)
		return
	_set_mode("rest", REST)


## Round your feet, where it took hold, spread out from the others there.
func _hang_on() -> void:
	if not is_instance_valid(on):
		return
	for e in Ills.of(on).clinging:
		if e != self and is_instance_valid(e):
			var d := angle_difference(e._at, _at)
			if absf(d) < 1.1:
				_at += (signf(d) if d != 0.0 else (1.0 if get_index() > e.get_index() else -1.0)) * 0.08
	var out := Vector2.from_angle(_at)
	global_position = on.global_position + on.FEET * on.SIZE + Vector2(out.x, out.y * 0.6) * FEET - _feet()
	facing = -out
	velocity = Vector2.ZERO
	if on.dodging():
		_let_go(out)
	elif on.landed_at > _seen_blow:
		_seen_blow = on.landed_at
		if _wide(on):
			_let_go(out)


## Does the blow they have just landed sweep wide? (A thrust, an arrow or a bolt does not.)
static func _wide(p) -> bool:
	var steps: Array = p._steps()
	if steps.is_empty() or p.current_step < 0:
		return false
	var info: Dictionary = p.MOVES.get(str(steps[p.current_step % steps.size()]), {})
	match str(info.get("shape", "")):
		"circle", "impact":
			return true
		"arc":
			return float(info.get("arc", 120.0)) >= WIDE
	return false


## Off your feet: thrown this way, or (ZERO) of itself.
func _let_go(way: Vector2) -> void:
	if is_instance_valid(on):
		Ills.of(on).clinging.erase(self)
	on = null
	collision_layer = 2
	collision_mask = 2 | 4
	if way == Vector2.ZERO:
		way = -facing
	facing = -way
	knock = way * SWEPT
	_set_mode("dazed", KNOCKED + DAZED)


func _on_hit() -> void:
	if mode == "cling":
		var way: Vector2 = (global_position - on.global_position).normalized() if is_instance_valid(on) else -facing
		_let_go(way)
	elif mode in ["crouch", "leap"]:
		_set_mode("dazed", DAZED)


func _stand_down() -> void:
	if mode == "cling":
		_let_go(Vector2.ZERO)
	super._stand_down()


func _die() -> void:
	if is_instance_valid(on):
		Ills.of(on).clinging.erase(self)
	super._die()


func _doing() -> Array:
	match mode:
		"crouch":
			return _fit("crouch", 1.0 - mode_t / maxf(CROUCH, 0.01))
		"leap":
			return _fit("leap", 1.0 - mode_t / maxf(FLY, 0.01))
		"cling":
			return ["cling", anim_time, true]
		"dazed":
			var gone := KNOCKED + DAZED - mode_t
			if gone < KNOCKED:
				return _fit("knocked", gone / maxf(KNOCKED, 0.01))
	return []


func _faces_its_way() -> bool:
	return mode == "go" or mode == "idle"


func net_bits() -> Array:
	return super.net_bits() + [_at, on != null]
