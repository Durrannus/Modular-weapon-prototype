extends RefCounted
## BATS AT NIGHT (the Game Bible, "Highlands enemies": bats are "summoned by shamans; also come out at night"). Held by
## night.gd, which calls `tick`. Every so often in the dark, a few bats find whoever is farthest out on the open moor:
## they come out of the dark from past the edge of the screen, swoop and nip as a shaman's do, and are gone again after
## STAY seconds, at dawn, or when everybody is home.
##
## Claude's choices: how many and how often; that they leave nothing behind (as a shaman's do), so nobody stands out
## there killing them; and that they never come where a prowling pack would not (the safe hills, the Scrapyard, a boss's
## fight), nor into a closed room: walls do not stop a bat, so they turn away from it instead. One flock at a time, and
## none while a pack is hunting: two things at once out of the dark is too much for one player.

const Bat := preload("res://scripts/foes/bat.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const TILE := 32.0

static var FIRST := 40.0           # seconds into the dark before the first come ...
static var EVERY := 60.0           # ... and between the last of one flock and the next (0: none come)
static var FLOCK_MIN := 2
static var FLOCK_MAX := 3
static var STAY := 22.0            # seconds before they have had enough
const FAR := 700.0                 # how far off they come from (the screen reaches 640 to each side)
const KEY := -100000               # their place among the groups (night.gd's packs count down from -1)

var night
var pack: Pack = null
var wait := 0.0
var left := 0.0
var flocks := 0                    # how many have come (the checks count them)


## It has just become dark.
func dusk() -> void:
	wait = float(FIRST)


func tick(delta: float) -> void:
	if pack != null:
		left -= delta
		var living := pack.living()
		if living.is_empty() or left <= 0.0 or not night.dark or _shut_out():
			_away()
		return
	if not night.dark or night.foes == null or not night.foes.on or float(EVERY) <= 0.0:
		return
	wait -= delta
	if wait > 0.0:
		return
	wait = float(night.TRY_AGAIN)
	var p = night.hunted()
	if p == null or not night.prowlers.is_empty() or night.howl_left >= 0.0 or _indoors(p):
		return
	_come(p)


func _come(p) -> void:
	pack = Pack.new()
	pack.id = KEY
	pack.plan = {"what": "bats", "members": [], "home": p.global_position / TILE, "r": 3.0}
	pack.nav = night.foes.nav
	pack.home = p.global_position
	pack.reach = 200.0
	night.foes.packs[KEY] = pack
	var from := Vector2.from_angle(Sim.between(0.0, TAU))
	for k in floori(Sim.between(float(FLOCK_MIN), float(maxi(FLOCK_MAX, FLOCK_MIN)) + 0.999)):
		var b = Bat.new()
		b.wild = true
		b.pack = pack
		b.summoned = true                # (nothing to pick up, and nobody waits for it to come back)
		b.home = p.global_position
		b.position = p.global_position + from * (FAR + 30.0 * float(k)) + from.orthogonal() * 34.0 * float(k)
		night.foes.world.add_child(b)
		pack.members.append(b)
	pack.wake()
	left = float(STAY)
	flocks += 1
	if night.game != null:
		Sfx.play(night.game, "bow", -16.0, 1.9)      # (a rush of small wings)


## Nobody is left out there for them: everybody is home, down, under a roof, or at a boss.
func _shut_out() -> bool:
	var p = night.hunted()
	return p == null or _indoors(p)


func _indoors(p) -> bool:
	var homes = night.game.homes if night.game != null and "homes" in night.game else null
	return homes != null and bool(homes.room_at(Vector2i((p.global_position / TILE).floor())).get("closed", false))


func _away() -> void:
	for b in pack.living():
		b.scatter()
	pack.members.clear()
	night.foes.packs.erase(KEY)
	pack = null
	wait = float(EVERY)
