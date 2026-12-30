extends "res://scripts/foes/foe.gd"
## One bat of a Goblin Shaman's swarm (version 43): they "swoop and nip at you. Kill the shaman and the bats
## scatter."
##
## A bat flies (rock and boulders do not stop it). It flutters round you at a couple of steps' distance, then
## swoops straight through where you stand and nips if it meets you, and flutters again. One blow kills a shaman's.
## When its shaman dies, or the fight is over, it scatters: it flies off and is gone.
##
## THE NIGHT'S OWN (`wild`, night_bats.gd). Darren, 26 December 2026: "bats at night also took one hit, make them swoop at
## you random intervals", "then ccircle you wehn not swooping". So these have NIGHT_HP and a health bar, go round you in
## a wide ring (CIRCLE), always the same way, and each breaks out of it and through you when its own dice say so
## (NIGHT_REST_MIN to NIGHT_REST_MAX), to come out on the ring's far side. A shaman's bats are as they were.

static var HP := 4.0
static var NIGHT_HP := 19.0          # the night's own: just more than the hardest common blow (a found sledge's 18.1), so two of those or three of a tin maul
static var SPEED := 130.0      # (150 before version 172, when you walked at 165: you walk at 143)
static var DIVE_SPEED := 350.0  # Darren's lab, 24 Nov (version 57; was 300.0)
static var NIP := 4.0
static var HOVER := 78.0             # how far from you it flutters
static var REST_MIN := 1.0           # seconds between its swoops (Darren's lab, version 57; was 1.6)
static var REST_MAX := 2.0  # Darren's lab, 24 Nov (version 57; was 2.8)
static var CIRCLE := 125.0           # how far from you the night's own go round
static var NIGHT_REST_MIN := 1.0     # seconds between the swoops of one of them, ...
static var NIGHT_REST_MAX := 5.5     # ... anything between the two
const Creature := preload("res://scripts/foes/creature.gd")
const FLY_HEIGHT := 22.0             # how far above its shadow it is drawn (world units)
const DIVE_PAST := 70.0              # a swoop carries on this far past where you stood

var shaman = null
var wild := false                    # one of the night's own (night_bats.gd): no shaman called it
var roost := false                   # one of those asleep in a grotto (grottos.gd): no shaman called it, and it does as a shaman's does
var leaving := false
var side := 1.0
var rest := 1.0
var dive_dir := Vector2.RIGHT
var dive_left := 0.0
var nipped := false
var bob := 0.0
var flutter := 0.0                   # its own clock for the flutter (never the drawing's: that one starts by chance)


func _setup() -> void:
	kind = "bat"
	_stats()
	radius = 7.0
	contact_damage = 0.0
	knock_resist = 1.3
	show_bar = wild
	color = Color("#4a4458")
	side = 1.0 if Sim.chance() < 0.5 else -1.0
	rest = _rest() if wild else Sim.between(0.9, 2.0)
	bob = Sim.between(0.0, TAU)
	_set_mode("hover")


func _ready() -> void:
	super._ready()
	# It flies: nothing on the ground stops it, and it does not shove the others about.
	collision_mask = 0
	collision_layer = 0
	add_to_group("bats")


func _stats() -> void:
	max_hp = NIGHT_HP if wild else HP
	speed = SPEED


## Seconds until its next swoop.
func _rest() -> float:
	return Sim.between(NIGHT_REST_MIN, NIGHT_REST_MAX) if wild else Sim.between(REST_MIN, REST_MAX)


## A shaman's bats go for the back line (threat.gd); the night's own for whoever is nearest.
func back_line() -> float:
	return 0.0 if wild or roost or Threat.BATS_BACK < 1 else Threat.BACK_FAR


func _think(delta: float) -> Vector2:
	mode_t -= delta
	flutter += delta
	if not fighting() or not wild and not roost and (not is_instance_valid(shaman) or shaman.dead):
		scatter()
		return Vector2.ZERO
	if target == null:
		return Vector2.ZERO
	var to_p: Vector2 = target.global_position - global_position
	var dist := to_p.length()
	var ring: float = CIRCLE if wild else HOVER
	match mode:
		"hover":
			rest -= delta
			if dist > 0.01:
				facing = to_p / dist
			if rest <= 0.0 and dist < ring + 80.0:
				_set_mode("dive")
				dive_dir = facing
				dive_left = dist + maxf(DIVE_PAST, ring * 0.9 if wild else 0.0)
				nipped = false
				return Vector2.ZERO
			if dist > ring + 120.0:
				return facing * speed * 1.3
			var v := facing.orthogonal() * side + facing * clampf((dist - ring) / 30.0, -1.0, 1.0)
			return v.normalized() * speed * (0.8 + 0.2 * sin(flutter * 5.0 + bob))
		"dive":
			dive_left -= DIVE_SPEED * delta
			if not nipped:
				for p in players():
					if p.global_position.distance_to(global_position) < radius + 16.0 and p.can_be_hit(self):
						nipped = true
						p.take_damage(NIP, global_position - dive_dir * 10.0, self)
						break
			if dive_left <= 0.0:
				_set_mode("hover")
				rest = _rest()
				if not wild:
					side = -side
				return Vector2.ZERO
			return dive_dir * DIVE_SPEED
	return Vector2.ZERO


## It scatters and is gone (its shaman died, or the fight is over). Nobody gets a kill for it.
func scatter() -> void:
	if leaving or dead:
		return
	leaving = true
	dead = true
	_puff()
	queue_free()


func _puff() -> void:
	var info: Dictionary = super._art_info().get("strips", {}).get("puff", {})   # (the old sheet's puff, painted look too)
	var tex := strip_tex(info.get("box"))
	if tex == null:
		return
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = int(info.get("frames", 3))
	n.fps = float(info.get("fps", 10))
	n.origin = Vector2(8, 8)
	get_parent().add_child(n)
	n.global_position = global_position + Vector2(0, -FLY_HEIGHT)


func _on_hit() -> void:
	if mode == "dive":
		_set_mode("hover")
		rest = _rest()


## A bat leaves no body: only the puff it goes in.
func _die() -> void:
	dead = true
	_puff()
	Sfx.play(self, "squish", -14.0, 1.8)
	died.emit(self)
	queue_free()


## It is drawn above its shadow, and its picture's origin is its middle.
func _feet() -> Vector2:
	return Vector2(0, -FLY_HEIGHT + sin(anim_time * 7.0 + bob) * 2.0)


func _head_y() -> float:
	return -FLY_HEIGHT - 10.0


func _draw_shadow() -> void:
	draw_rect(Rect2(-6, 4, 12, 4), Color(0.098, 0.078, 0.165, 0.35))


func _flip(_anim: String) -> bool:
	return (dive_dir.x if mode == "dive" else facing.x) < 0.0


func _anim() -> Array:
	if mode == "dive":
		return ["dive", anim_time, true]
	return ["fly", anim_time, true]


func flies() -> bool:
	return true


## THE PAINTED LOOK (version 129): the art thread's bat, one still seen from the front, its fly, dive and roost made
## from it (tools/new_art/cut_wild.py, art/foes/painted_wild.json). The old sheet's while `Creature.PAINTED` is off.
func _art_info() -> Dictionary:
	if Creature.PAINTED:
		var p: Dictionary = actors_of(Creature.PAINTED_BOOK).get("bat", {})
		if not p.is_empty():
			return p
	return super._art_info()


func _art_tex(anim: String) -> Texture2D:
	var info := _art_info()
	if info.has("sheet"):
		return strip_tex(info.get("strips", {}).get(anim, {}).get("box"), str(info["sheet"]))
	return super._art_tex(anim)
