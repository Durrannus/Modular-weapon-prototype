extends "res://scripts/foes/creature.gd"
## The Highlands' wildlife (version 85): the rock hare, the ptarmigan and the mountain goat, hunted for what they
## leave (Darren's list after version 50: "rock hares drop small hides + gut, mountain goats drop large hides +
## horn, ptarmigan drop feathers"; his go, 29 November: "Let's add the animal drops").
##
## Harmless and SHY. Like the moor's creatures (creature.gd) a group of them is neutral and never comes at you, but it
## does not wait for a blow: a player coming within `shy` of one, with no rock between, sets the whole group off
## (pack.gd). What each does then is its own: the hare bolts in bursts, the bird bursts up and flies off, the goat
## walks away and runs once it is hit. Left alone a while, they settle where they ended up: that is their home now,
## until they are put away and come back (foes.gd).
##
## CATCHABLE (version 130, Darren 17 December: "Slow down the animals so they can be caught and killed ... Maybe they
## run a little till they are a short distance from player then stop until hit again"): each kind runs off slower than
## a player walks, only until whoever it runs from is its `SAFE` away, and then STOPS (`stopped`): it watches you and
## does not run again, however near you come, until it is hit (`_startled`). Left alone it settles as before.
##
## THEIR PICTURES are the Art builder's wildlife sheet (art/foes/wildlife.png and wildlife.json), in the moor
## sheet's form: one book of "actors" by name, everything facing right.

const WILD_SHEET := "foes/wildlife.png"
const WILD_BOOK := "foes/wildlife.json"

var shy := 0.0                   # a player this near (world units, in sight) sets its group off; set by each kind
var _was_fighting := false
var stopped := false             # it has run its short way and stands until it is hit (version 130)


func _setup() -> void:
	timid = true
	contact_damage = 0.0
	knock_resist = 1.0
	add_to_group("creatures")
	add_to_group("wildlife")


func _calm(delta: float) -> Vector2:
	if _was_fighting:
		_was_fighting = false
		stopped = false
		# Settled again where it ran to: that is its home now (if it can stand there).
		if nav == null or nav.is_free(nav.tile_of(global_position)):
			home = global_position
	return super._calm(delta)


func _fight(delta: float) -> Vector2:
	_was_fighting = true
	if stopped:
		if _dist() > 0.01:
			facing = (target.global_position - global_position).normalized()
		return Vector2.ZERO
	return _flee(delta)


## Hit: a stopped one runs again.
func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	if not dead and stopped:
		stopped = false
		_startled()
	super.take_hit(dmg, dir, knockback, crit, num_color, stun, freeze_time)


## It has run its short way: it stands until it is hit. Each kind sets its own mode too.
func _stop() -> void:
	stopped = true
	if target != null and _dist() > 0.01:
		facing = (target.global_position - global_position).normalized()


## A blow sets a stopped one off again: each kind starts its own run.
func _startled() -> void:
	pass


## What it does once its group is set off: the velocity it wants. Each kind has its own.
func _flee(_delta: float) -> Vector2:
	return Vector2.ZERO


## The way away from whoever is after it, at `spd` (not into a wall), facing that way.
func _run_from(spd: float, delta: float) -> Vector2:
	var v := _away(target.global_position, delta)
	if v.length() > 0.01:
		facing = v.normalized()
	return v * spd * pace()


func _dist() -> float:
	return global_position.distance_to(target.global_position)


# --- Its pictures -------------------------------------------------------------------------

func _art_info() -> Dictionary:
	var p := painted_info()      # the painted look's still (creature.gd, version 129)
	if not p.is_empty():
		return p
	return Art.json(WILD_BOOK).get("actors", {}).get(kind, {})


func _art_tex(anim: String) -> Texture2D:
	var info := _art_info()
	var strip: Dictionary = info.get("strips", {}).get(anim, {})
	return strip_tex(strip.get("box"), str(info.get("sheet", WILD_SHEET)))


func _art_key() -> String:
	return "wild/" + kind


## Walking or standing: the sheet's "move" strip, or its "run" where it has no walk (the hare only bounds).
func _walk_or_stand() -> Array:
	if velocity.length() > 15.0:
		return ["move" if _art_info().get("strips", {}).has("move") else "run", anim_time, true]
	return ["idle", anim_time, true]
