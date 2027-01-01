extends "res://scripts/foes/foe.gd"
## The Goblin Warrior (version 81), the standard goblin. Darren, 28 November 2026: "We also need a standard goblin
## enemy that's in between a sliver and brute", and "same size as slinger". Its look is the Art builder's round 8
## sheet ("goblin" in art/foes/enemies.json): a pot helmet, a cleaver and a rusty buckler.
##
## It comes straight at you and chops. It raises the cleaver overhead (the warning: the pose and a scrape, no mark on
## the floor, as for every goblin) and brings it down in front of it, then rests a moment with the cleaver down before
## it can chop again. A hit while the cleaver is up spoils the chop. Its buckler is for looks only: it never blocks
## (Darren on the Brute's shield: "uncommon so the shield doesn't get annoying"). At most CROWD of its group chop at
## the same player at once; the rest circle at the sides, waiting for a gap. It has no elite.
##
## STUNNED (1 January 2027, Darren: "Yes"): an ordinary blow neither holds him nor pushes him, but what says it stuns stuns him, for as
## long as anybody (before this nothing did, as nothing pushes him). It stops a chop he is winding up. A blow that holds others for STAGGERS or
## more (the falchion's cleave) holds him as long. Held so, he sways with his head thrown back, whichever way he faces.
##
## (All Claude's, from the plan of 28 November: every number, the circling, that it has no elite, its Memory.)

static var HP := 38.0  # (30 until 26 December 2026; Darren: "enemies are too easy")
static var SPEED := 104.0             # (120 before version 172; the slinger walks at 100, the brute at 70; you walk at 143)
static var CHOP := 10.0               # what a chop does (a pebble 7, the brute's club 18)
static var WINDUP := 0.4              # the cleaver raised before the chop
static var REST := 0.6                # the cleaver on the ground after a chop
static var WAIT_MIN := 1.0            # between the end of one chop and the next, at least
static var WAIT_MAX := 1.6            # and at most
static var REACH := 50.0              # from its middle to where the cleaver lands (it stands about this far off)
static var CROWD := 2                 # how many of a group chop at one player at once
const CHOP_TIME := 0.3                # the chop strip: three frames, the first of them the blow
const CHOP_ARC := 1.0                 # the blow lands this far to each side of where it faces (radians)
const LOCK_TIME := 0.15               # the last of the wind-up: it no longer turns
static var STAGGERS := 0.8            # a blow that holds others at least this long holds him too
const SWAY := 0.22                    # stunned: how long each way
const REELS := {"": [2, 3], "_back": [1, 2], "_front": [1, 2]}      # ... and between which frames of his "hit", by the side he is seen from
const FLANK := 40.0                   # one waiting its turn keeps this much further off than its reach

var wait := 0.6                 # seconds before it may chop again
var chopped := false
var _flank_side := 1.0


func _setup() -> void:
	kind = "goblin"
	_stats()
	radius = 10.0
	contact_damage = 0.0
	knock_resist = 0.0
	color = Color("#7a7048")
	wait = Sim.between(0.3, 0.8)
	add_to_group("goblins")


func _stats() -> void:
	max_hp = own_hp(HP)
	speed = SPEED


func _ready() -> void:
	super._ready()
	_flank_side = 1.0 if _own % 2 == 0 else -1.0


## Is it one of those chopping (or about to) at `who`?
func at_it(who) -> bool:
	return not dead and target == who and mode in ["windup", "chop", "rest", "close"]


## May it go in and chop, or are CROWD of its group already at that player?
func _room_to_chop() -> bool:
	var n := 0
	for e in allies():
		if e.kind == "goblin" and e.at_it(target):
			n += 1
	return n < CROWD


func _fight(delta: float) -> Vector2:
	var to_p: Vector2 = target.global_position - global_position
	var dist := to_p.length()
	if dist > 0.01 and mode in ["idle", "advance", "close", "flank"]:
		facing = to_p / dist
	match mode:
		"idle":
			_set_mode("advance")
		"advance", "close", "flank":
			wait -= delta
			if mode != "close" and not _room_to_chop():
				_set_mode("flank")
				# Waiting its turn: round to the side, a little further off than it reaches.
				var keep := REACH + FLANK
				var round_ := to_p.orthogonal().normalized() * _flank_side if dist > 0.01 else Vector2.ZERO
				var inout := (dist - keep) / maxf(keep, 1.0)
				var want := (round_ * 0.6 + to_p.normalized() * clampf(inout, -1.0, 1.0)).normalized()
				if dist < keep * 0.8 or dist > keep * 1.3:
					return _go(global_position + want * 30.0, speed * 0.7, delta)
				return want * speed * 0.35 * pace()
			_set_mode("close")
			if wait <= 0.0 and dist < REACH + 6.0 and sees(target.global_position):
				_set_mode("windup", WINDUP)
				Sfx.play(self, "warn", -15.0, 1.1)
				return Vector2.ZERO
			if dist > REACH - 6.0:
				return _go(target.global_position, speed, delta)
		"windup":
			if mode_t > LOCK_TIME and dist > 0.01:
				facing = to_p / dist
			if mode_t <= 0.0:
				_set_mode("chop", CHOP_TIME)
				chopped = false
		"chop":
			if not chopped:
				chopped = true
				_chop()
			if mode_t <= 0.0:
				_set_mode("rest", REST)
		"rest":
			if mode_t <= 0.0:
				_set_mode("close")
				wait = Sim.between(WAIT_MIN, WAIT_MAX)
	return Vector2.ZERO


## The cleaver comes down in front of it.
func _chop() -> void:
	Sounds.play(self, "foe_swing", "swing", -7.0, 1.2)
	Sounds.foe(self, "attack")
	for p in players():
		var rel: Vector2 = p.global_position - global_position
		if rel.length() < REACH + 8.0 and absf(facing.angle_to(rel)) <= CHOP_ARC:
			p.take_damage(CHOP, global_position, self)


func can_be_stunned() -> bool:
	return true


func apply_stun(duration: float) -> void:
	super.apply_stun(duration)
	if stun_time > 0.0:
		_reels()


func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	var was := hp
	super.take_hit(dmg, dir, knockback, crit, num_color, stun, freeze_time)
	if stun >= STAGGERS - 0.001 and can_be_stunned() and hp < was and not dead:
		hit_stun = maxf(hit_stun, stun)
		_reels()


## Stunned, he lets go of what he was about to do.
func _reels() -> void:
	if mode == "windup" or mode == "chop" and not chopped:
		_set_mode("close")
		wait = 0.6


## Does a stun or a stagger hold him just now?
func reeling() -> bool:
	return stunned() or hit_stun > 0.0


## A hit while the cleaver is up spoils the chop.
func _on_hit() -> void:
	if mode == "windup":
		_set_mode("close")
		wait = 0.6


func _stand_down() -> void:
	super._stand_down()
	wait = 0.6


func _anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	var hit_strip: Dictionary = strips.get("hit", {})
	if reeling() and not hit_strip.is_empty():
		return ["hit", _sway(hit_strip), false]
	if not hit_strip.is_empty() and hit_anim < float(hit_strip["frames"]) / float(hit_strip["fps"]):
		return ["hit", hit_anim, false]
	var doing := _life_anim()
	if not doing.is_empty():
		return doing
	match mode:
		"windup":
			return _fit("windup", 1.0 - mode_t / maxf(WINDUP, 0.01))
		# Version 118: the approved stab lands on its first frame and plays as drawn (about half a second), on through
		# the rest that follows; its last frame (the spear drawn back) stays until the rest is over.
		"chop":
			return ["chop", CHOP_TIME - mode_t, false]
		"rest":
			return ["chop", CHOP_TIME + REST - mode_t, false]
	if velocity.length() > 15.0:
		return ["move", anim_time, true]
	return ["idle", anim_time, true]


## Seconds into his "hit" that show the frame he sways to now.
func _sway(strip: Dictionary) -> float:
	_look()
	var pair: Array = REELS["_back" if back_now else ("_front" if front_now else "")]
	var n: int = pair[int(anim_time / SWAY) % 2]
	var ms: Array = strip.get("ms", [])
	if ms.size() <= n:
		return (float(n) + 0.5) / maxf(float(strip.get("fps", 10)), 0.01)
	var t := float(ms[n]) * 0.5
	for i in n:
		t += float(ms[i])
	return t / 1000.0
