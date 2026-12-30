extends "res://scripts/foes/hound.gd"
## The leader of the Hound Den's pack while she hunts whoever comes into her tunnels (den_hunt.gd; Claude's). She fights
## as she does in her lair but calls nobody, and she is never killed out here: once her health is down to `least`, by a
## blow, a rune, a burn, an Execution or anything else, she breaks off, nothing can touch her, and she runs for
## `run_to`. What she carries (the Warhorn's mouthpiece, an elite's leavings) is had from her in the lair.

signal slipped                       # she has had enough of this fight

const FLEE := 330.0                  # how fast she goes (world units a second: a player walks 220)
const AWAY := 5.0                    # seconds, and then she is gone whatever is in her way, for whoever kept up with her
const NEAR := 176.0                  # she is there once she is this near whom she comes for and sees them ...
const GROWL := 0.6                   # ... and stands so long, growling, before she goes for them (Claude's)
const TOO_LONG := 9.0                # (and whatever happens she has come after this long)
const HOME := 15.0                   # the same on her way to her bed: they may see her all the way in

var least := 1.0                     # her health never goes below this out here
var run_to := Vector2.ZERO           # where she makes for once she has had enough, and she runs on from there to ...
var bed := Vector2.ZERO              # ... her bed (den_hunt.gd takes her off the land once nobody's screen can show her)
var fleeing := false
var after = null                     # whom she is coming for, out of the dark of the tunnels (null: she is there, and fights)
var _came := 0.0
var _growl := 0.0                    # she has come: so long yet she stands and shows her teeth
var homing := false                  # it is only her bed she runs for
var _ran := 0.0


func _may_howl() -> bool:
	return false


## Every way there is to hurt an enemy comes through here.
func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	if fleeing or dead:
		return
	after = null                       # (whoever hits her first has her at once)
	_growl = 0.0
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


## Somebody could see her bed, or she has lost them: she makes for it, whatever she was at.
func go_home() -> void:
	if not fleeing:
		_break_off()
	homing = true
	run_to = bed


## She is in her bed, or has run so long that she has faded away: she can be taken off the land whoever is looking.
func spent() -> bool:
	return _ran >= (HOME if homing else AWAY) or run_to == bed and global_position.distance_to(bed) < 40.0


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
	modulate.a = clampf(((HOME if homing else AWAY) - _ran) / 0.5, 0.0, 1.0)
	if global_position.distance_to(run_to) < 40.0:
		run_to = bed


func _think(delta: float) -> Vector2:
	if after != null and not fleeing:
		return _come(delta)
	if _growl > 0.0 and not fleeing:
		_growl -= delta
		return Vector2.ZERO
	if not fleeing:
		return super._think(delta)
	var v := _go(run_to, FLEE, delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


## Down the tunnel to them, in full sight (Darren, 29 December: she "just appears out of nowhere").
func _come(delta: float) -> Vector2:
	_came += delta
	if not is_instance_valid(after) or _came > TOO_LONG:
		after = null
		return Vector2.ZERO
	var off: Vector2 = after.global_position - global_position
	if off.length() < NEAR and (nav == null or nav.sees(global_position, after.global_position)):
		after = null
		_growl = GROWL
		startled = GROWL
		facing = off.normalized()
		Sounds.foe(self, "notice")
		return Vector2.ZERO
	var v := _go(after.global_position, FLEE, delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


func _calm(delta: float) -> Vector2:
	return _go(home, SPEED, delta)
