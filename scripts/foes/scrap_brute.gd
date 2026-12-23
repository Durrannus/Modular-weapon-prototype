extends "res://scripts/foes/foe.gd"
## The Scrap Brute (version 43). The Game Bible: "a bigger, tanky goblin with a battered shield made from old
## forge scrap. It blocks from the front, so hit it from behind or after it swings." Darren, 23 November:
## "uncommon so the shield doesn't get annoying. Usually one at a time."
##
## It walks at you behind its shield and turns to keep the shield on you, but it turns slowly. A blow that comes
## at the shield does nothing (BLOCKED). A blow from the side or behind lands. It raises its weapon (the
## warning), swings, and then for a second the shield hangs at its side and the weapon is on the ground: it is
## OPEN, and a blow from anywhere lands. Stunned or staggered, its shield is down too.
##
## The ELITE has a bronze-plated shield and, every third attack, BASHES with it: a short charge, shield first,
## that knocks you a long way back. After the bash it is open like after a swing.
##
## THE SHIELD BREAKS (version 130; the Bible's rule of 7 to 14 December, Darren 17 December "every brute as range
## struggles if not"): blows that land on the shield are counted (`shield_hits`): a weapon's hit 1, a hammer's finisher
## 2 (the player's `_blow_weight`, handed over in `blow_weight`), a rune's effect once a use (`RUNE_USE`: its hits
## with no longer gap than that are one use; a Snipe through the shield too). At `BREAK_HITS` (`ELITE_BREAK_HITS` for
## the elite's bronze shield) it breaks: `broken`, stunned `BREAK_STUN`, and from then on it never blocks, the elite
## never bashes and it swings `BROKEN_PACE` times as fast (its wind-up and its rest between swings), until it dies (a
## brute that comes back is a new one). A plain brute is then drawn without it (version 141: the approved `brute_broken`
## pictures, `art_name`; first its "crack" frame for 70 ms, `break_anim`, `crack_len`, then the shield's three pieces
## tumble, land and lie where they fell: `_throw_pieces`, `pieces`, shield_pieces.gd); the elite's pictures still show
## his shield until his are drawn (Darren, 22 December: "do the smae for warlord on jan 3rd").

static var HP := 75.0
static var SPEED := 70.0  # Darren's lab, 24 Nov (version 57; was 62.0)
static var CLUB := 18.0
static var TURN := 2.6               # how fast it turns its shield towards you, in radians a second
static var GUARD := 65.0             # the shield covers this many degrees to each side of where it points
static var WINDUP := 0.4            # the weapon raised before the swing (a boulder on a pole, in the art since version 44) (Darren's lab, version 57; was 0.65)
static var OPEN := 0.5               # how long the shield is down after a swing (Darren's lab, version 57; was 1.0)
static var REACH := 66.0             # from its middle to the end of its weapon (Darren's lab, version 57; was 56.0)
static var ELITE_HP := 200.0
static var ELITE_CLUB := 22.0
static var BASH_EVERY := 3           # every this many attacks the elite bashes
static var BASH_WINDUP := 0.75
static var BASH_SPEED := 430.0
static var BASH_DIST := 170.0
static var BASH := 14.0
static var BASH_PUSH := 640.0        # how hard a bash throws you back (a plain hit is 330)
static var BREAK_HITS := 8          # blows on the shield that break a brute's
static var ELITE_BREAK_HITS := 12   # and the elite's bronze one
static var BREAK_STUN := 1.5        # how long the break stuns it
static var BROKEN_PACE := 1.25      # how much faster it swings with its shield gone
const RUNE_USE := 0.6               # a rune's hits on the shield with no longer gap than this are one use
const SWING_ARC := 1.25              # the swing reaches this far to each side of where it points (radians)
const SWING_TIME := 0.3
const LOCK_TIME := 0.2

var attacks := 0               # how many it has made (the elite counts to its bash)
var hit_share := 1.0           # its blows and bash times this (Rattlecrown's champion: crown.gd `CHAMPION_HIT`, version 130)
var cool := 0.6                # seconds before it may attack again
var bash_dir := Vector2.RIGHT
var bash_left := 0.0
var struck := {}
var swung := false
var swing_missed := false           # its last swing hit nobody
var after_swing := false       # Open after a swing (not a bash): it stays as its swing ended, the club down (version 118)
var block_anim := 9.0          # seconds since a blow last landed on the shield
var _blocked_tick := -1
var shield_hits := 0           # what has landed on the shield so far (see the top)
var broken := false            # its shield is gone
var break_anim := 9.0          # seconds since it broke: the first crack shows once (version 141)
var pieces: Node2D = null      # the shield's pieces, flying or lying (a thing of their own in the world: shield_pieces.gd)
const BROKEN_ART := "brute_broken"   # the plain brute's own pictures without the shield (Darren, 22 December: "yes hes good")
const ShieldPieces := preload("res://scripts/foes/shield_pieces.gd")
const PIECES_FLASH := 0.9            # the break's flash where pieces fly (it was 1.6: see `_break_shield`)
var _rune_last := -99.0        # when a rune's effect last landed on the shield (seconds of play)


func _setup() -> void:
	kind = "scrap_brute"
	_stats()
	radius = 16.0
	contact_damage = 0.0
	knock_resist = 0.3 if not elite else 0.15
	color = Color("#c9923a")
	cool = Sim.between(0.4, 0.9)
	add_to_group("goblins")


func _stats() -> void:
	max_hp = ELITE_HP if elite else HP
	speed = SPEED


## Is the shield up?
func guarding() -> bool:
	return not dead and not broken and stun_time <= 0.0 and staggered <= 0.0 and mode in ["idle", "advance", "windup", "bash_windup", "bash"]


## Would a blow travelling in direction `dir` land on the shield? (A blow from above, with no direction, never does.)
func blocks(dir: Vector2) -> bool:
	if not guarding() or dir.length() < 0.01:
		return false
	return absf(facing.angle_to(-dir)) <= deg_to_rad(GUARD)


func _physics_process(delta: float) -> void:
	block_anim += delta
	break_anim += delta
	super._physics_process(delta)


## The name its pictures go by. A plain brute whose shield has broken has pictures of its own, with the shield arm
## empty (version 141: `art/foes/new/brute_broken_*.png`, tools/new_art/cut_brute_broken.py; every strip the same
## size, feet and pace as `brute`'s). The Warlord keeps his bronze shield in the picture until his are drawn.
func art_name() -> String:
	if broken and not elite and actors_of(BOOK, "enemies").has(BROKEN_ART):
		return BROKEN_ART
	return super.art_name()


## How long the first crack shows (the book's "crack": one frame of 70 ms), before the pieces fly.
func crack_len() -> float:
	var strip: Dictionary = Art.json(BOOK).get("enemies", {}).get(BROKEN_ART, {}).get("strips", {}).get("crack", {})
	if strip.is_empty():
		return 0.0
	var ms: Array = strip.get("ms", [])
	if ms.size() != int(strip.get("frames", 0)):
		return float(strip["frames"]) / maxf(float(strip.get("fps", 10)), 0.01)
	var total := 0.0
	for m in ms:
		total += float(m)
	return total / 1000.0


## The shield's pieces leave him (version 141): the strip of the view he is seen in, at his feet, mirrored as he is,
## from the moment the crack has shown. They are not his: they stay where they fall.
func _throw_pieces() -> void:
	var info: Dictionary = Art.json(BOOK).get("enemies", {}).get(BROKEN_ART, {})
	if info.is_empty() or not info.get("strips", {}).has("crack"):
		return
	var seen := _shown("crack", info)
	pieces = ShieldPieces.throw(self, global_position + _feet(), str(seen[0]).trim_prefix("crack"), bool(seen[1]), art_px())
	if pieces != null:
		pieces.wait = crack_len()
		pieces.visible = pieces.wait <= 0.0
		pieces.self_modulate = Color(self_modulate.r, self_modulate.g, self_modulate.b, 1.0)    # (the light he stands in, until the land's own tint reaches them)


func _turn_to(dir: Vector2, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var by := clampf(facing.angle_to(dir), -TURN * delta, TURN * delta)
	facing = facing.rotated(by).normalized()


func _fight(delta: float) -> Vector2:
	var to_p: Vector2 = target.global_position - global_position
	var dist := to_p.length()
	match mode:
		"idle":
			_set_mode("advance")
		"advance":
			cool -= delta
			_turn_to(to_p, delta)
			var facing_it := dist > 0.01 and absf(facing.angle_to(to_p)) < 0.5
			if cool <= 0.0 and facing_it:
				if elite and not broken and attacks % BASH_EVERY == BASH_EVERY - 1 and dist < BASH_DIST + 30.0 and sees(target.global_position):
					_set_mode("bash_windup", BASH_WINDUP)
					bash_dir = facing
					Sfx.play(self, "warn", -11.0, 0.6)
					return Vector2.ZERO
				if dist < REACH + 8.0:
					_set_mode("windup", WINDUP / _pace())
					Sfx.play(self, "warn", -13.0, 0.8)
					return Vector2.ZERO
			if dist > REACH - 6.0:
				return _go(target.global_position, speed, delta)
		"windup":
			if mode_t > WINDUP / _pace() - LOCK_TIME:
				_turn_to(to_p, delta)
			if mode_t <= 0.0:
				_set_mode("swing", SWING_TIME)
				swung = false
		"swing":
			if not swung and mode_t <= SWING_TIME - 0.1:
				swung = true
				attacks += 1
				Sfx.play(self, "swing", -6.0, 0.6)
				Sounds.foe(self, "attack")
				swing_missed = true
				for p in players():
					var rel: Vector2 = p.global_position - global_position
					if rel.length() < REACH + 16.0 and absf(facing.angle_to(rel)) <= SWING_ARC:
						if p.can_be_hit(self):
							swing_missed = false
						p.take_damage((ELITE_CLUB if elite else CLUB) * hit_share, global_position, self)
			if mode_t <= 0.0:
				_set_mode("open", OPEN)
				after_swing = true
				# A swing that hit nobody: it is Open (the Striker's word) for the second its shield is down.
				if swing_missed:
					open_for(OPEN)
		"open":
			if mode_t <= 0.0:
				_set_mode("advance")
				after_swing = false
				cool = 0.5 / _pace()
		"bash_windup":
			if mode_t > LOCK_TIME:
				_turn_to(to_p, delta * 2.0)
			bash_dir = facing
			if mode_t <= 0.0:
				_set_mode("bash")
				bash_left = BASH_DIST
				struck.clear()
				attacks += 1
				Sfx.play(self, "dodge", -5.0, 0.6)
		"bash":
			bash_left -= BASH_SPEED * delta
			for p in players():
				if struck.has(p.get_instance_id()):
					continue
				if p.global_position.distance_to(global_position) < radius + 16.0 + 6.0 and p.can_be_hit(self):
					struck[p.get_instance_id()] = true
					var before: float = p.hp
					p.take_damage(BASH * hit_share, global_position - bash_dir * 20.0, self)
					if p.hp < before or p.knocked_out_timer > 0.0:
						p.hurt_vel = bash_dir * BASH_PUSH
						Sfx.play(self, "anvil", -12.0, 0.7)
			if bash_left <= 0.0 or (get_slide_collision_count() > 0 and bash_left < BASH_DIST - 40.0):
				_set_mode("open", OPEN + 0.2)
				after_swing = false
				if struck.is_empty():
					open_for(OPEN + 0.2)
				return Vector2.ZERO
			return bash_dir * BASH_SPEED
	return Vector2.ZERO


func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	if dead or immune:
		return
	var weight := blow_weight
	blow_weight = 0
	if warded <= 0.0 and blocks(dir):
		if pack != null:
			pack.wake(self)
		_blocked_tick = Engine.get_physics_frames()
		block_anim = 0.0
		if _count_shield(weight):
			return
		_say("BLOCKED", Color("#e0e2d0"))
		Sfx.play(self, "anvil", -15.0, 1.5)
		Sfx.play(self, "click", -8.0, 0.5)
		return
	super.take_hit(dmg, dir, knockback, crit, num_color, stun, freeze_time)


## A Snipe that goes through the shield (version 75, the player's `_rune_arrow_hit`): the shield takes it, shakes, and
## part of it comes through (`dmg`, already cut to SwingBuild.SNIPE_SHIELD). Nothing else rides on it (no stun, no
## stagger, no burn), and it is told apart from a block by its word and its sound: a ringing split, not a dull knock.
func pierced(dmg: float, dir: Vector2, knockback: float, num_color: Color) -> void:
	if dead or immune:
		return
	block_anim = 0.0
	blow_weight = 0
	if _count_shield(0):
		return
	_say("THROUGH", Color("#ffc850"))
	Sfx.play(self, "anvil", -9.0, 1.05)
	Sfx.play(self, "finisher", -12.0, 1.8)
	_blocked_tick = Engine.get_physics_frames()       # (so what rides on a blow does not ride on this one)
	super.take_hit(dmg, dir, knockback, false, num_color, 0.0, 0.0)


## A blow landed on the shield (`weight` as `blow_weight` says; 0 a rune's effect, counted once a use): true if that
## broke it.
func _count_shield(weight: int) -> bool:
	if broken or dead:
		return false
	if weight > 0:
		shield_hits += weight
	else:
		var now := float(Sim.tick) / float(Engine.physics_ticks_per_second)
		if now - _rune_last > RUNE_USE:
			shield_hits += 1
		_rune_last = now
	if shield_hits < break_hits():
		return false
	_break_shield()
	return true


## How many blows on the shield break it.
func break_hits() -> int:
	return ELITE_BREAK_HITS if elite else BREAK_HITS


## The shield breaks: it is stunned, and from now on it never blocks or bashes and swings faster.
func _break_shield() -> void:
	broken = true
	block_anim = 9.0
	break_anim = 0.0
	if not elite:
		_throw_pieces()
	if mode in ["bash_windup", "bash"]:
		_set_mode("advance")
	super.apply_stun(BREAK_STUN)
	_word_t = 0.0
	_say("SHIELD BROKEN", Color("#ffc850"))
	Sfx.play(self, "anvil", -6.0, 0.8)
	Sfx.play(self, "finisher", -6.0, 0.7)
	# (Version 141: where the shield's pieces fly the flash is smaller, `PIECES_FLASH`: at 1.6 it hid the crack and
	# the first third of the pieces' flight. Claude's choice. The elite, who has no pieces yet, keeps the big one.)
	Art.play_piece(self, "weak_break", global_position + facing * radius, 0.0, PIECES_FLASH if pieces != null and is_instance_valid(pieces) else 1.6)


## Its wind-up and its rest, quicker once the shield is gone.
func _pace() -> float:
	return BROKEN_PACE if broken else 1.0


## What rides on a blow the shield stopped (a stun, a stagger, a burn) is stopped with it.
func _just_blocked() -> bool:
	return _blocked_tick == Engine.get_physics_frames()


func add_stagger(points: float) -> bool:
	return false if _just_blocked() else super.add_stagger(points)


func apply_stun(duration: float) -> void:
	if not _just_blocked():
		super.apply_stun(duration)


func apply_burn(damage_per_tick: float, duration: float) -> void:
	if not _just_blocked():
		super.apply_burn(damage_per_tick, duration)


func apply_slow(amount: float, duration: float) -> void:
	if not _just_blocked():
		super.apply_slow(amount, duration)


## Nothing but a stun stops its swing or its bash.
func _on_hit() -> void:
	if mode in ["bash_windup", "bash"]:
		hit_stun = 0.0
		knock = Vector2.ZERO


func _stand_down() -> void:
	super._stand_down()
	cool = 0.6


func _anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	# The shield cracks (version 141): one frame, from the blow that broke it, before anything else is shown. Then
	# he is drawn without it, and its pieces fly as a thing of their own (`_throw_pieces`).
	if broken and strips.has("crack") and break_anim < crack_len():
		return ["crack", break_anim, false]
	var block_strip: Dictionary = strips.get("block", {})
	if not block_strip.is_empty() and block_anim < float(block_strip["frames"]) / float(block_strip["fps"]) and guarding():
		return ["block", block_anim, false]
	var hit_strip: Dictionary = strips.get("hit", {})
	# (It does not flinch while it winds up and swings either, version 118: the drawn wind-up stays readable.)
	if not mode in ["bash", "bash_windup", "windup", "swing"] and not hit_strip.is_empty() and hit_anim < float(hit_strip["frames"]) / float(hit_strip["fps"]):
		return ["hit", hit_anim, false]
	var doing := _life_anim()
	if not doing.is_empty():
		return doing
	match mode:
		# Version 118: the approved swing, cut where the club comes down: the raise over the wind-up, the blow over
		# the swing (the club lands a tenth of a second in), and Open after it, the club still down.
		"windup":
			return _fit("windup", 1.0 - mode_t / maxf(WINDUP / _pace(), 0.01))
		"swing":
			return _fit("swing", 1.0 - mode_t / SWING_TIME)
		"open":
			if after_swing and strips.has("swing"):
				return _fit("swing", 1.0)
			return ["open", anim_time, true]
		"bash_windup":
			return ["bash_windup", anim_time, true]
		"bash":
			return ["bash", 0.0 if bash_left > BASH_DIST * 0.5 else 0.1, false]
	if _starry() and strips.has("open"):
		return ["open", anim_time, true]
	if velocity.length() > 10.0:
		return ["move", anim_time, true]
	return ["idle", anim_time, true]


func carries_shield() -> bool:
	return not broken
