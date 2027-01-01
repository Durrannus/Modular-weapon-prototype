extends "res://scripts/forest/foes/forest_foe.gd"
## The wood elf (30 December 2026). The Bible: "Creeps round behind you under its cloak and stabs, with poison. Caught in the
## open, it makes two quick cuts, then slips back into the ferns. Watch for moving leaves and turn to face it. A hit as it
## raises its knives stops the stab and keeps it from hiding for 4 s."
##
## creep    a heap of leaves going along the ground, round you, out of the way you look, until it is behind you. Looked at from
##          near for a moment (SPOT_FOR), or struck, it is caught and stands up
## stab     behind you, when it is its turn (ELVES TAKE TURNS, as the hounds do: `elves_due`), it rises with both knives over
##          its head and brings them down: worse from behind than if you have turned to face it. Poison (ills.gd)
## cuts     caught, or after its stab was stopped, it comes at you: one knife, then the other
## slip     and then away, and under its leaves again, unless it was hit as it raised its knives (OPEN_FOR)
##
## Its first numbers are the Bible's; how near, how fast and how long it takes are Claude's (all in the lab).

static var HP := 45.0
static var CREEP := 84.0             # how fast it goes along under its leaves (you walk at 143)
static var RUN := 125.0              # and on its feet
static var SEES := 300.0             # it is after you from this far (world units)
static var STAB_BACK := 16.0
static var STAB_FACE := 9.0
static var CUT := 6.0
static var WINDUP := 0.5             # before a stab, and before the cuts
static var TURNS := 2.5              # no two elves begin a stab at the same player nearer together than this
static var OPEN_FOR := 4.0           # hit as it raises its knives, it cannot hide for so long
static var SPOT_NEAR := 120.0        # you see it for what it is if you look at it from this near ...
static var SPOT_FOR := 0.45          # ... for this long
static var REST := 1.2               # under its leaves before it tries again
static var UP := 0.42               # getting up from under its leaves
static var HIDE := 0.42             # going down under them
const REACH := 50.0
const ARC := 0.75
const LOCK := 0.12
const RING := 104.0                  # it goes round you at this distance
const CLOSE := 36.0                  # and rises this far behind you
const LOOKING := 0.77                # somebody looks at it if it lies within about 40 degrees of the way they face
const BACK := -0.3                   # behind them: more than about 107 degrees from it
const LANDS := 0.045
const STAB_LEN := 0.43
const CUT_A := 0.25
const CUT_B := 0.315
const SLIP := 170.0                  # it gets this far off before it hides
const LUNGE := 90.0                  # a step into its blows

var open_t := 0.0                    # it cannot hide yet
var spotted := 0.0
var _wait := 0.0
var _round_way := 1.0
var _stir := 0.0
var _hiding := true                  # under its leaves
var _slip_to := Vector2.INF


func _up_takes() -> float:
	return UP


func _setup() -> void:
	kind = "wood_elf"
	_stats()
	radius = 11.0
	contact_damage = 0.0
	knock_resist = 0.8
	color = Color("#56733c")
	_round_way = 1.0 if Sim.chance() < 0.5 else -1.0
	_wait = Sim.between(0.2, 1.2)
	add_to_group("elves")


func _stats() -> void:
	max_hp = HP
	speed = CREEP


func near() -> float:
	return SEES


func _up_strip() -> String:
	return "hide"


func _down_strip() -> String:
	return "hidden"


## It is not startled out of its leaves: it lies in wait, and creeps from where it lies.
func noticed(_was_hit: bool) -> void:
	life = ""
	startled = 0.0
	settled = 0.0
	_rise = false
	_hiding = true
	_wait = Sim.between(0.2, 1.0)


func _fight(delta: float) -> Vector2:
	var to: Vector2 = target.global_position - global_position
	var dist := to.length()
	open_t = maxf(open_t - delta, 0.0)
	_wait -= delta
	match mode:
		"idle", "circle":
			return _creep(to, dist, delta)
		"up":                            # out of its leaves; then the stab it rose for, or caught, the cuts
			facing = to.normalized() if dist > 0.01 else facing
			if mode_t <= 0.0:
				if spotted >= SPOT_FOR or dist > REACH * 1.7:
					_set_mode("close")
				else:
					_set_mode("stab_windup", WINDUP)
					Sfx.play(self, "warn", -13.0, 1.4)
		"stab_windup":
			if mode_t > LOCK and dist > 0.01:
				facing = to / dist
			if mode_t <= 0.0:
				_set_mode("stab", STAB_LEN)
				Sounds.play(self, "foe_swing", "swing", -7.0, 1.4)
		"stab":
			if _lands(LANDS, STAB_LEN, delta):
				_stab()
			if mode_t <= 0.0:
				_away_or_close()
			return facing * LUNGE if STAB_LEN - mode_t < 0.12 else Vector2.ZERO
		"close":
			if dist > 0.01:
				facing = to / dist
			if dist < REACH - 8.0 and _wait <= 0.0 and sees(target.global_position):
				_set_mode("cuts_windup", WINDUP)
				Sfx.play(self, "warn", -15.0, 1.7)
				return Vector2.ZERO
			if dist > REACH - 14.0:
				return _go(target.global_position, RUN, delta)
		"cuts_windup":
			if mode_t > LOCK and dist > 0.01:
				facing = to / dist
			if mode_t <= 0.0:
				_set_mode("cut_a", CUT_A)
		"cut_a", "cut_b":
			var length := CUT_A if mode == "cut_a" else CUT_B
			if _lands(LANDS, length, delta):
				_cut(mode == "cut_b")
			if mode_t <= 0.0:
				if mode == "cut_a":
					_set_mode("cut_b", CUT_B)
				else:
					_away_or_close()
			return facing * LUNGE if length - mode_t < 0.12 else Vector2.ZERO
		"slip":
			return _slip(delta)
		"hide":
			if mode_t <= 0.0:
				_hiding = true
				spotted = 0.0
				_wait = Sim.between(0.6, 1.2) * REST
				_round_way = -_round_way
				_set_mode("circle")
	return Vector2.ZERO


# --- Under its leaves -----------------------------------------------------------------------------------------------------

func _creep(to: Vector2, dist: float, delta: float) -> Vector2:
	if mode != "circle":
		_set_mode("circle")
	if dist < 0.01:
		return Vector2.ZERO
	_stir -= delta
	if _stir <= 0.0 and velocity.length() > 20.0:
		_stir = 0.45
		Bits.burst(self, global_position + _feet(), 2, Bits.LEAF, 8.0, 45.0)
	if _looked_at(target, SPOT_NEAR):
		spotted += delta
		if spotted >= SPOT_FOR:
			_caught()
			return Vector2.ZERO
	else:
		spotted = maxf(spotted - delta * 0.5, 0.0)
	var back: Vector2 = -target.face_dir
	var now := -to / dist
	var turn := now.angle_to(back)
	var mine := _wait <= 0.0 and _my_turn()
	if mine and absf(turn) < 0.9 and dist < CLOSE + 16.0 and sees(target.global_position):
		Ills.of(target).elves_due = target.game_time + float(TURNS)
		_get_up()
		return Vector2.ZERO
	var goal: Vector2
	if absf(turn) < 0.6:
		goal = target.global_position + back * (CLOSE if mine else RING)
	else:
		if absf(turn) > 2.6:
			turn = _round_way * absf(turn)        # (straight in front of you either way is as long: it keeps to its own)
		goal = target.global_position + now.rotated(clampf(turn, -0.6, 0.6)) * RING
	var v := _go(goal, CREEP, delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


## Is it lying where they look, this near?
func _looked_at(p, from: float) -> bool:
	var rel: Vector2 = global_position - p.global_position
	return rel.length() < from and rel.normalized().dot(p.face_dir) > LOOKING and sees(p.global_position)


## Nobody has begun a stab at them for a while, and no other elf that waits has a better place for it.
func _my_turn() -> bool:
	if target.game_time < Ills.of(target).elves_due:
		return false
	for e in get_tree().get_nodes_in_group("elves"):
		if is_instance_valid(e) and e != self and not e.dead and e.get("target") == target and e.mode in ["up", "stab_windup", "stab"]:
			return false
	return true


func _get_up() -> void:
	_hiding = false
	_set_mode("up", 0.25)
	Bits.burst(self, global_position + _feet(), 9, Bits.LEAF, 14.0, 110.0)
	Sfx.play(self, "dodge", -10.0, 1.2)


func _caught() -> void:
	spotted = SPOT_FOR
	_wait = 0.0
	_get_up()


# --- Its knives ------------------------------------------------------------------------------------------------------------

func _stab() -> void:
	for p in _before(REACH + 8.0, ARC):
		if not p.can_be_hit(self):
			continue
		var rel: Vector2 = (global_position - p.global_position).normalized()
		p.take_damage(STAB_BACK if rel.dot(p.face_dir) < BACK else STAB_FACE, global_position, self)
		if not p.is_down and p.hurt_flash > 0.0 and p.is_in_group("player"):
			Ills.of(p).poisoned(p)


## The second cut comes too soon after the first for the moment nothing can hurt you: that moment is the first one's own, so
## the second goes through it (never through a dodge).
func _cut(second: bool) -> void:
	Sounds.play(self, "foe_swing", "swing", -9.0, 1.7 if second else 1.5)
	for p in _before(REACH + 4.0, ARC):
		if second and p == _cut_who and not p.dodging():
			p.invuln = 0.0
		if p.can_be_hit(self):
			p.take_damage(CUT, global_position, self)
			p.hurt_vel *= 1.0 if second else 0.3      # (the first does not throw them out of the second's reach)
			_cut_who = p
	if second:
		_cut_who = null


var _cut_who = null


func _away_or_close() -> void:
	if open_t > 0.0:
		_wait = 0.7
		_set_mode("close")
		return
	_slip_to = Vector2.INF
	_set_mode("slip", 1.6)


## Off, and down under its leaves.
func _slip(delta: float) -> Vector2:
	var from: Vector2 = target.global_position
	if mode_t <= 0.0 or global_position.distance_to(from) > SLIP:
		if open_t > 0.0:
			_set_mode("close")
			return Vector2.ZERO
		_set_mode("hide", HIDE)
		Bits.burst(self, global_position + _feet(), 8, Bits.LEAF, 14.0, 80.0)
		return Vector2.ZERO
	var v := _away(from, delta) * RUN
	if v != Vector2.ZERO:
		facing = v.normalized()
	return v


## Struck: under its leaves it is found out; as it raises its knives the stab is over, and it cannot hide for a while.
func _on_hit() -> void:
	match mode:
		"stab_windup", "up":
			open_t = OPEN_FOR
			_hiding = false
			_wait = 0.8
			_set_mode("close")
		"cuts_windup":
			_wait = 0.6
			_set_mode("close")
		"circle", "idle", "hide":
			if _hiding or mode == "hide":
				_caught()


func _stand_down() -> void:
	super._stand_down()
	open_t = 0.0
	spotted = 0.0
	settled = 1.0 if _hiding else 0.0


func _doing() -> Array:
	match mode:
		"idle", "circle":
			if _hiding and fighting():
				return ["creep" if velocity.length() > 12.0 else "hidden", anim_time, true]
		"up":
			return _fit("hide", mode_t / 0.25)
		"hide":
			return _fit("hide", 1.0 - mode_t / maxf(HIDE, 0.01))
		"stab_windup", "cuts_windup":
			return _fit(mode, 1.0 - mode_t / maxf(WINDUP, 0.01))
		"stab":
			return ["stab", STAB_LEN - mode_t, false]
		"cut_a":
			return ["cut_a", CUT_A - mode_t, false]
		"cut_b":
			return ["cut_b", CUT_B - mode_t, false]
	return []


func _faces_its_way() -> bool:
	return mode in ["idle", "circle", "slip"]


## Under its leaves it has no bar over it: the leaves are all there is to see.
func _hidden() -> bool:
	return settled >= 1.0 or _hiding and mode in ["idle", "circle"]


func _death_burst() -> void:
	Bits.burst(self, global_position + _feet(), 12, Bits.LEAF, 14.0, 90.0)


func _death_sound() -> void:
	Sounds.play(self, "foe_falls", "squish", -9.0, 1.2)


func net_bits() -> Array:
	return super.net_bits() + [open_t, spotted, _hiding]
