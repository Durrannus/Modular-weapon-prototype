extends "res://scripts/enemy.gd"
## What the enemies of the Greystone Highlands share (version 43): the Cliff Hound, the Pebble Slinger, the Scrap
## Brute, the Goblin Shaman and its bats (scripts/foes/), and the elite of each.
##
## THEY LIVE SOMEWHERE. Out on the land an enemy belongs to a group with a home (pack.gd; the Highlands' own
## foes.gd wakes the groups near the players and puts the far ones away). A group that has seen nobody stands at
## its home; once one of it sees a player, or is hit, the whole group fights; when everybody has gone far enough
## away it walks home and gets its health back. In the test arena there is no group: an enemy put there fights at
## once, as the arena's own enemies do.
##
## THEY FIND THEIR WAY. The land is mostly rock, so a straight line at the player ends in a wall. Where there is a
## map, `nav` (scripts/highlands/nav.gd) gives the way round, and _go() walks it.
##
## AN ELITE is the same creature, marked (`elite`): tougher, with one trick of its own, drawn from its own
## pictures with a thin rim of light ("glow faintly", the Game Bible). It always counts as the toughest enemy.
## Since version 69 it is also BIGGER AND QUICKER than its kind. Darren, 28 November 2026: "make the elites more
## unique also as they dont look like anything special atm. like a meaner and bigger variant of the original enemie."
## Its body reaches ELITE_SIZE times as far (it is hit, and bites, from further off) and it walks ELITE_SPEED times as
## fast. Until the Art builder draws the elites bigger, its picture is drawn ELITE_SIZE times bigger (a stand-in: one
## art pixel becomes one and a half); a picture the book marks "drawn_big" is drawn as it is. The new look's elites
## (version 115) are drawn about their kind's size; their books say how tall against their kind ("drawn_share"), and
## they are drawn so they stand ELITE_SIZE times as tall as their kind. Its body against the
## rock stays its kind's size, so it still fits every tunnel its kind does. (Claude's: the numbers, and that.)
##
## THEY GO ABOUT THEIR DAY (version 79). Darren, 28 November 2026: "Have them roaming about too and not just still,
## like they do things when not aware of you". A group that has not seen anybody no longer stands still at its home.
## Each of it does one thing for a while, then another, from its kind's list (`_doings`). It wanders a few steps about
## its home, or stands and looks about, or gets on with something (`busy`: a goblin whets its cleaver, a slinger
## rummages in a heap, a brute knocks a dent out of its shield, a shaman stirs its bone pot). It may sit down, round
## the camp fire if its home has one (`fires`), or go over to one of its group and stand with it. A hound sniffs about
## or lies down and sleeps (hound.gd). It throws its own dice for all that (started from where it first stood), so
## the game's shared dice are left for what decides a fight.
##
## Busy, sitting or asleep it is not looking, so it sees and hears only DOZE_SIGHT as far (`wary`, asked by pack.gd).
## When its group notices you, one that was busy, sitting or asleep is startled first: its `notice` strip, about a
## third of a second, before it fights. That is a chance to strike first. The one that was hit is not startled.
## (The pictures are the Art builder's round 8 sheet. Claude's: every number, the list of doings and how often each.)
##
## A WARD (the elite shaman's) makes a goblin impossible to hurt for a few seconds: `warded`.
##
## NO MARKS FOR THEIR ATTACKS. Darren, 23 November: "Not every enemy has to have telegraph markers for its moves,
## only bosses." So none of these, elites included, draws a lane, a circle or a ring: each one's wind-up pose (and
## the sound that goes with it) is the warning. The marks belong to the Forge guardian and to Rattlecrown.

const GOBLINS := ["slinger", "scrap_brute", "shaman", "goblin"]
const SHEET := "foes/enemies.png"
const BOOK := "foes/enemies.json"
const ART_NAMES := {"scrap_brute": "brute"}      # the game's name -> the art's (the arena already has a "brute")
const WARD_WORD_EVERY := 0.7
## An elite beside its kind (version 69; both in the lab).
static var ELITE_SIZE := 1.5
static var ELITE_SPEED := 1.15
## Going about its day (version 79; in the lab).
static var ROAM := 4.0               # tiles from its home it wanders, at most
static var ROAM_PACE := 0.4          # the share of its speed it wanders at
static var DOZE_SIGHT := 0.6         # how far one busy, sitting or asleep sees and hears, as a share of the usual
static var NIGHT_SIT := 8.0           # how much likelier a goblin with a camp fire sits down at it in the dark (2 by day)
static var fires: Array = []         # the land's camp fires (world units): a group with one near its home sits round it
const TILE := 32.0
const WAVE_TIME := 2.2
const FIRE_NEAR := 300.0             # a fire this near its home is its group's (world units)
const FIRE_SIT := 90.0               # and they sit about this far from its middle, on its near side (its smoke goes up behind)
const DOZING := ["busy", "sit", "sleep"]       # (what it does with its eyes elsewhere)
const LIFE_STRIPS := ["busy", "sit", "sleep", "sniff", "wave", "ready"]

var pack = null                # the group it belongs to, or null (the test arena)
var home := Vector2.INF        # where it stands when nothing is happening
var nav = null                 # the way round the rock, where there is a map
var warded := 0.0              # seconds of a ward left: nothing hurts it
var bound := {}                # {at, half}: ground (an oval) this one goes to and does not back off from (the Fault's ring: fault.gd)
## WHAT RATTLECROWN CALLS INTO HIS FIGHT (his wave, and a hound that answers his champion's howl) keeps the health it had
## before 26 December 2026, when Darren found the land's ordinary enemies too easy and their health went up: his fight is
## as hard as it was. (His three champions are elites; an elite's health did not change.)
static var CALLED_HP := {"goblin": 30.0, "slinger": 14.0, "shaman": 30.0, "hound": 20.0}
var for_boss := false          # one of those (crown.gd sets it before it is on the land)


## Its health: its kind's `hp`, or CALLED_HP's if it fights for Rattlecrown.
func own_hp(hp_of_kind: float) -> float:
	return float(CALLED_HP.get(kind, hp_of_kind)) if for_boss else hp_of_kind


var summoned := false          # it came in the middle of a fight (a bat, a hound that answered a howl), and goes when the fight is over
var mode := "idle"
var mode_t := 0.0

var _path := PackedVector2Array()
var _path_i := 0
var _path_goal := Vector2.INF
var _path_t := 0.0
var _path_stamp := -1
var _clear_t := 0.0
var _clear := true
var _clear_goal := Vector2.INF
var _last_pos := Vector2.INF
var _wanted := 0.0
var _stuck := 0.0
var _side_t := 0.0
var _side := 1.0
var _word_t := 0.0
var _own := 0                  # a small number of its own, from where it first stood: the same on every run and every machine
var worn := false              # it keeps its wounds when the fight is over (scenes/rivals.gd)
var life := ""                 # what it is doing while its group is calm ("" choosing; see THEY GO ABOUT THEIR DAY)
var life_t := 0.0              # and for how much longer
var asleep := 0.0              # above 0: a deep sleeper, that sees and hears only this share of the usual while it sleeps
var startled := 0.0            # seconds of being startled left (its group has just noticed somebody)
var _life_spot := Vector2.INF  # where it is walking to
var _life_mate = null          # the one of its group it went over to
var _life_dice := RandomNumberGenerator.new()
var _crowd_t := 0.0            # (looked at twice a second: is one of its group standing on top of it?)


func _ready() -> void:
	art_set = "foes"
	super._ready()
	add_to_group("highlands_foes")
	toughen()
	if home == Vector2.INF:
		home = position
	_last_pos = position
	# (Never the object's own number: that one differs from run to run, and the fights with it.)
	_own = absi(int(round(position.x)) * 7 + int(round(position.y)) * 13)
	_life_dice.seed = _own * 40503 + 7
	life_t = _life_dice.randf_range(0.0, 2.5)        # (not all of a group starting something at the same moment)
	_grow()


## More health with each step its gang has grown (pack.gd `step`), the same share of it left.
func toughen() -> void:
	if pack == null or pack.grown(self) <= 0:
		return
	var share := hp / max_hp
	_stats()
	max_hp *= 1.0 + pack.STEP_HP * pack.grown(self)
	hp = max_hp * share


func lab_changed() -> void:
	super.lab_changed()
	toughen()
	_grow()


var _kind_radius := -1.0

## An elite is bigger than its kind (version 69): its reach and its picture, never its body against the rock (made
## already, at its kind's size, so it fits the same tunnels). Again whenever the lab changes the size.
func _grow() -> void:
	if _kind_radius < 0.0:
		_kind_radius = radius
	var big := ELITE_SIZE if elite else 1.0
	radius = _kind_radius * big
	var info := _art_info()
	if bool(info.get("drawn_big", false)):
		art_scale = 1.0
	else:   # the new look's elites (version 115) are drawn about their kind's size: "drawn_share" times as tall
		art_scale = maxf(big / float(info.get("drawn_share", 1.0)), 1.0) if elite else 1.0



## How much quicker than its kind it walks.
func pace() -> float:
	return ELITE_SPEED if elite else 1.0


func _set_mode(m: String, time := 0.0) -> void:
	mode = m
	mode_t = time


## Is its group fighting? (An enemy with no group, in the test arena, always is.)
func fighting() -> bool:
	return pack == null or pack.alert


## Everyone it is after: no player, while its gang is friends with them (pack.gd, `spares`); one at odds with another gang minds
## only a player who comes near (FEUD_NEAR), a wary one only one who comes too near.
func players() -> Array:
	if pack == null or pack.mood == "hostile":
		return super.players() if pack == null or not pack.feud or pack.side == "" else super.players().filter(func(p): return p in rivals or p.global_position.distance_to(global_position) < pack.FEUD_NEAR)
	if pack.spares():
		return rivals.filter(func(r): return not r.is_down)
	var out := super.players()
	return out.filter(func(p): return p in rivals or p.global_position.distance_to(global_position) < pack.WARY_NEAR) if pack.feud else out


## Is it fighting beside the players (scenes/gangs.gd), and was this blow one of theirs? Then it went by.
func beside_you() -> bool:
	return pack != null and pack.feud and pack.spares() and Threat.dealer != null


## The others of its group that are still standing (in the arena: every Highlands enemy there).
func allies() -> Array:
	var out: Array = []
	var all: Array = pack.members if pack != null else get_tree().get_nodes_in_group("highlands_foes")
	for e in all:
		if is_instance_valid(e) and e != self and not e.dead and e.pack == pack:
			out.append(e)
	return out


# --- What it does each tick ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if warded > 0.0 and not dead:
		warded = maxf(warded - delta, 0.0)
	if safe():
		knock = Vector2.ZERO
		freeze = 0.0
	_word_t = maxf(_word_t - delta, 0.0)
	# Which way it is seen from is followed here too, at the start of the tick and at its end, and not only when it is
	# drawn: Flank goes by it, and two computers playing together draw at different moments.
	if turns():
		_look()
	super._physics_process(delta)
	if turns():
		_look()
	_out_of_rock(delta)


## Should it ever find itself inside rock or water (far from the camera the land has no walls yet, and a hard knock
## can come at the wrong moment), it is put back on the nearest ground it can stand on. Looked at twice a second.
var _rock_t := 0.0

func _out_of_rock(delta: float) -> void:
	_rock_t -= delta
	if _rock_t > 0.0 or nav == null or dead or collision_mask == 0:
		return
	_rock_t = 0.5
	var tile: Vector2i = nav.tile_of(global_position)
	if nav.map.walkable(tile.x, tile.y):
		return
	var to: Vector2i = nav.nearest_free(tile, 8)
	if to != nav.map.NOWHERE:
		global_position = nav.middle_of(to)
		knock = Vector2.ZERO
		reset_physics_interpolation()


func _think(delta: float) -> Vector2:
	mode_t -= delta
	if not fighting():
		return _calm(delta)
	if startled > 0.0:
		startled -= delta
		return Vector2.ZERO
	if target == null:
		return Vector2.ZERO
	return _fight(delta) if bound.is_empty() else _held_in(delta)


## Fighting on the ground it is `bound` to: outside it, between blows, it goes in; inside, it does not step out.
func _held_in(delta: float) -> Vector2:
	var half: Vector2 = bound["half"]
	var out := (global_position + _feet() - (bound["at"] as Vector2)) / half
	if out.length() > 0.78 and mode in ["idle", "move"]:
		var to: Vector2 = (bound["at"] as Vector2) + out.normalized() * half * 0.62 - _feet()
		return _walk(to, 1.0, delta)
	var v := _fight(delta)
	var off := out + v.normalized() * 14.0 / half
	if v == Vector2.ZERO or off.length() <= 0.78 or off.length() <= out.length():
		return v
	# (along its edge instead, whichever way takes it further from whoever is after it)
	var along := (out * half).orthogonal().normalized()
	if target != null and along.dot(global_position - target.global_position) < 0.0:
		along = -along
	return along * v.length() * 0.8


## Fighting: the velocity it wants. Each kind has its own.
func _fight(_delta: float) -> Vector2:
	return Vector2.ZERO


## Nothing to fight: it gets its health back and goes about its day round its home (version 79), walking home first
## if it is far from it. A kind with nothing to do (`_doings` empty) walks home and stands there, as all did before.
func _calm(delta: float) -> Vector2:
	if mode != "idle":
		_stand_down()
	if hp < max_hp and not worn:
		hp = minf(hp + max_hp * 0.4 * delta, max_hp)
	var doings := _doings()
	if pack == null or summoned or doings.is_empty():
		life = ""
		if global_position.distance_to(home) > 26.0:
			return _walk(home, 0.8, delta)
		return Vector2.ZERO
	if life != "home" and global_position.distance_to(home) > leash():
		_set_life("home", 30.0)
	life_t -= delta
	_crowd_t -= delta
	match life:
		"home":
			if global_position.distance_to(home) < 26.0:
				_next_life(doings)
				return Vector2.ZERO
			return _walk(home, 0.8, delta)
		"wander", "to_sit":
			if global_position.distance_to(_life_spot) < 8.0 or life_t <= 0.0:
				if life == "to_sit":
					var fire := _fire()
					if fire != Vector2.INF and absf(fire.x - global_position.x) > 2.0:
						facing = Vector2(signf(fire.x - global_position.x), 0.0)
					_set_life("sit", _life_dice.randf_range(8.0, 16.0))
				else:
					_set_life("stand", _life_dice.randf_range(1.0, 2.5))
				return Vector2.ZERO
			return _walk(_life_spot, float(ROAM_PACE), delta)
		"to_mate":
			if not _mate_ok():
				_set_life("stand", 1.0)
				return Vector2.ZERO
			var at: Vector2 = _life_mate.global_position
			if global_position.distance_to(at) < _gap_to(_life_mate) + 4.0 or life_t <= 0.0:
				_face_to(at)
				if _life_mate.life in ["stand", "with_mate"]:
					_life_mate._face_to(global_position)
				_set_life("with_mate", _life_dice.randf_range(3.0, 6.0))
				return Vector2.ZERO
			return _walk(at, float(ROAM_PACE), delta)
		_:
			if life_t <= 0.0:
				_next_life(doings)
			elif _crowd_t <= 0.0:
				_crowd_t = 0.5
				_make_room()
	return Vector2.ZERO


## What its kind does while its group is calm, and how often (version 79): {doing: weight}. Empty: it stands at home.
## Doings: "stand", "wander", "busy", "sit" (by the camp fire if there is one), "mate" (it goes over to one of its group),
## and the hound's "sniff" and "sleep".
func _doings() -> Dictionary:
	if kind in GOBLINS:
		return {"stand": 2.0, "wander": 4.0, "busy": 2.0, "sit": 2.0, "mate": 1.0}
	return {}


func _set_life(what: String, time: float) -> void:
	life = what
	life_t = time


## It picks what to do next, by its own dice.
func _next_life(doings: Dictionary) -> void:
	_life_mate = null
	var weights := doings.duplicate()
	if weights.has("sit") and _fire() != Vector2.INF:
		var night: bool = pack != null and pack.wild
		weights["sit"] = float(weights["sit"]) * (float(NIGHT_SIT) if night else 2.0)      # (round a camp fire they sit more ...)
		if night:
			weights["wander"] = float(weights.get("wander", 0.0)) * 0.3      # (... and in the dark they gather round it)
	if life in weights and weights.size() > 1:
		weights[life] = float(weights[life]) * 0.3        # (and seldom the same thing twice running)
	var total := 0.0
	for w in weights.values():
		total += float(w)
	var roll := _life_dice.randf() * total
	var pick := "stand"
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			pick = k
			break
	match pick:
		"wander":
			_life_spot = _roam_spot()
			if _life_spot == Vector2.INF:
				_set_life("stand", 1.5)
			else:
				_set_life("wander", 7.0)
		"sit":
			var fire := _fire()
			if fire != Vector2.INF:
				_life_spot = _fire_spot(fire)
				if _life_spot != Vector2.INF:
					_set_life("to_sit", 8.0)
					return
			_set_life("sit", _life_dice.randf_range(8.0, 16.0))
		"mate":
			_life_mate = _pick_mate()
			if _life_mate == null:
				_set_life("stand", 1.5)
			else:
				_set_life("to_mate", 7.0)
		"busy":
			_set_life("busy", _life_dice.randf_range(4.0, 9.0))
		"sniff":
			_set_life("sniff", _life_dice.randf_range(2.0, 5.0))
		"sleep":
			_set_life("sleep", _life_dice.randf_range(8.0, 16.0))
		_:
			_set_life("stand", _life_dice.randf_range(1.5, 4.0))


## Walking somewhere at `share` of its speed, facing the way it goes.
func _walk(goal: Vector2, share: float, delta: float) -> Vector2:
	var v := _go(goal, speed * share * pace(), delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


func _face_to(at: Vector2) -> void:
	if at.distance_to(global_position) > 1.0:
		facing = (at - global_position).normalized()


## How far from home it wanders: ROAM tiles, less in a small place.
func _roam_reach() -> float:
	var r := maxf(float(ROAM), 0.0) * TILE
	if pack != null:
		r = minf(r, maxf(float(pack.reach) * 0.7, 48.0))
	return r


## How far apart two of a group keep while they stand about (centres, world units): each must read as its own foe, so
## about half a body width shows between them (the project's review of version 79).
func _gap_to(e) -> float:
	return 0.75 * (body_w() + float(e.body_w()))


## About how wide its picture is (world units): its frame, less the frame's spare edge. (Since version 118 a goblin's
## frame also holds its raised club and its body lying down: "stand_w" is the frame it had standing.)
func body_w() -> float:
	var info := _art_info()
	var f: Array = info.get("frame", [24, 24])
	return float(info.get("stand_w", f[0])) * art_px() * 0.8


## A strip played over a stretch of the game's own time, `share` (0 to 1) of the way through it, whatever its frames
## and their times (version 118): the approved moves are drawn as one clip each, cut where the blow lands, and each
## half is fitted to the kind's own wind-up and blow (which the lab can change), so the drawn wind-up always ends as
## the blow lands. Every view of a strip has the same length (tools/new_art/cut_goblin_moves.py).
func _fit(anim: String, share: float) -> Array:
	var strip: Dictionary = _art_info().get("strips", {}).get(anim, {})
	var length := float(strip.get("frames", 1)) / maxf(float(strip.get("fps", 10.0)), 0.01)
	return [anim, clampf(share, 0.0, 1.0) * length * 0.999, false]


## Standing still with one of its group well inside the gap (walked into, or both stopped on one spot): it steps aside,
## out to the gap.
func _make_room() -> void:
	for e in allies():
		var d: float = global_position.distance_to(e.global_position)
		var gap: float = _gap_to(e)
		if d >= gap * 0.7:
			continue                  # (a little nearer than the gap is fine: it only steps aside from real crowding)
		var away: Vector2 = (global_position - e.global_position).normalized() if d > 0.5 else Vector2.from_angle(_life_dice.randf() * TAU)
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
			var to: Vector2 = global_position + away.rotated(turn) * (gap - d + 10.0)
			if _roam_ok(to, global_position):
				_life_spot = to
				_set_life("wander", 2.0)
				return
		return


## How far from home it may be before it walks back: a little past where it wanders, or as far as its camp fire.
func leash() -> float:
	var far := _roam_reach() + 64.0
	var fire := _fire()
	if fire != Vector2.INF:
		far = maxf(far, home.distance_to(fire) + FIRE_SIT * 1.6)
	return far


## A spot to wander to: open ground near its home, in sight of it (so it stays in its own place), or INF.
func _roam_spot() -> Vector2:
	var reach := _roam_reach()
	for i in 6:
		var a := _life_dice.randf() * TAU
		var r := sqrt(_life_dice.randf()) * reach
		var p := home + Vector2(cos(a), sin(a) * 0.8) * r
		if _roam_ok(p, home):
			return p
	return Vector2.INF


func _roam_ok(p: Vector2, from: Vector2) -> bool:
	if nav == null:
		return true
	return nav.is_free(nav.tile_of(p)) and nav.sees(from, p) and nav.sees(global_position, p)


## Its group's camp fire, if one is near its home (world units), or INF.
func _fire() -> Vector2:
	for f in fires:
		if (f as Vector2).distance_to(home) < FIRE_NEAR:
			return f
	return Vector2.INF


## A place to sit round the fire, a little off from where the others of its group sit or are going to: beside it or in
## front of it, never behind it where its smoke goes up.
func _fire_spot(fire: Vector2) -> Vector2:
	var taken: Array = []
	for e in allies():
		taken.append(e._life_spot if e.life in ["to_sit", "wander"] and e._life_spot != Vector2.INF else e.global_position)
	for i in 12:
		var a := _life_dice.randf_range(-0.35, PI + 0.35)
		var p := fire + Vector2(cos(a), sin(a) * 0.75) * FIRE_SIT * _life_dice.randf_range(0.9, 1.25)
		if not _roam_ok(p, fire):
			continue
		if taken.any(func(q): return (q as Vector2).distance_to(p) < _gap_to(self)):
			continue
		return p
	return Vector2.INF


## One of its group to go and stand with: near, standing about, and not off somewhere itself.
func _pick_mate():
	var best = null
	var best_d := 240.0
	for e in allies():
		if e.summoned or not (e.life in ["stand", "busy", "sit", "sniff"]):
			continue
		var d := global_position.distance_to(e.global_position)
		if d < best_d and nav_sees(e.global_position):
			best = e
			best_d = d
	return best


func nav_sees(at: Vector2) -> bool:
	return nav == null or nav.sees(global_position, at)


func _mate_ok() -> bool:
	return _life_mate != null and is_instance_valid(_life_mate) and not _life_mate.dead and not fighting()


## How wide awake it is: busy, sitting or asleep it sees and hears only DOZE_SIGHT as far (pack.gd asks).
## Deep in its sleep (`asleep`: the two in the Hound Den's nest, den.gd) only that far.
func wary() -> float:
	if asleep > 0.0 and life == "sleep" and not fighting():
		return asleep
	return clampf(float(DOZE_SIGHT), 0.0, 1.0) if life in DOZING and not fighting() else 1.0


func can_wave() -> bool:
	return _art_info().get("strips", {}).has("wave")


## Down behind his arms for a moment (pack.gd, `_duck`: the sitting picture stands in for it).
func duck() -> void:
	_set_life("sit", 1.2)


## A friend waves at somebody there (pack.gd, `_greet`).
func wave_at(at: Vector2) -> void:
	_face_to(at)
	_set_life("wave", WAVE_TIME)


## Its group is wary of somebody there (pack.gd, `_guard`): on its feet, its weapon up, turned to them for as long as they stay.
func watch(at: Vector2) -> void:
	_face_to(at)
	_set_life("ready", 0.6)


## Its group has just noticed somebody (pack.gd's wake). Busy, sitting or asleep it is startled first, unless it is
## the one that was hit.
func noticed(was_hit: bool) -> void:
	if life in DOZING and not was_hit:
		var strip: Dictionary = _art_info().get("strips", {}).get("notice", {})
		startled = clampf(float(strip.get("frames", 3)) / float(strip.get("fps", 8)), 0.25, 0.5)
	life = ""
	life_t = 0.0
	_life_mate = null
	Sounds.foe(self, "notice")


## What it is seen doing while it goes about its day or is startled: [strip, seconds into it, loops], or [] for its
## kind's own choice. A strip its kind has no picture for is left to the kind (idle).
func _life_anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	if startled > 0.0 and strips.has("notice"):
		var n: Dictionary = strips["notice"]
		return ["notice", maxf(float(n["frames"]) / float(n["fps"]) - startled, 0.0), false]
	if pack == null or fighting() or velocity.length() > 15.0:
		return []
	if life in LIFE_STRIPS and strips.has(life):
		return [life, anim_time, true]
	if life == "ready" and strips.has("windup"):      # (until there is a picture of it: its weapon half way up)
		return _fit("windup", 0.45)
	return []


## It stops what it was in the middle of (the fight is over).
func _stand_down() -> void:
	_set_mode("idle")


# --- Finding the way ----------------------------------------------------------------------

## Can it see that place: no rock in between? (Always, where there is no map.)
func sees(at: Vector2) -> bool:
	return nav == null or nav.sees(global_position, at)


## The velocity that takes it towards `goal` at `spd`: straight there if nothing is in the way, otherwise along the
## way round. If it is making no headway (a boulder, another enemy) it steps to one side for a moment.
func _go(goal: Vector2, spd: float, delta: float) -> Vector2:
	var to := goal - global_position
	if to.length() < 6.0:
		_wanted = 0.0
		return Vector2.ZERO
	var dir := to.normalized()
	if nav != null:
		_clear_t -= delta
		if _clear_t <= 0.0 or goal.distance_to(_clear_goal) > 40.0:
			_clear_t = 0.15 + float(_own % 7) * 0.01
			_clear_goal = goal
			_clear = nav.clear(global_position, goal)
		if not _clear:
			dir = _along_path(goal, delta, dir)
	# No headway? Step aside.
	if _last_pos != Vector2.INF and _wanted > 1.0:
		if global_position.distance_to(_last_pos) < _wanted * delta * 0.3:
			_stuck += delta
		else:
			_stuck = maxf(_stuck - delta * 2.0, 0.0)
	_last_pos = global_position
	if _stuck > 0.3:
		_stuck = 0.0
		_side_t = 0.45
		_side = -_side
	if _side_t > 0.0:
		_side_t -= delta
		dir = (dir + dir.orthogonal() * _side * 1.3).normalized()
	spd *= pace()
	_wanted = spd
	return dir * spd


func _along_path(goal: Vector2, delta: float, straight: Vector2) -> Vector2:
	_path_t -= delta
	if _path_t <= 0.0 or goal.distance_to(_path_goal) > 48.0 or _path_stamp != nav.stamp:
		_path_t = 0.5 + float(_own % 5) * 0.03
		_path_goal = goal
		_path_stamp = nav.stamp
		_path = nav.path(global_position, goal)
		_path_i = 1
	if _path.size() < 2:
		return straight
	while _path_i < _path.size() - 1 and global_position.distance_to(_path[_path_i]) < 14.0:
		_path_i += 1
	# Cut the corner where the next turn can already be walked to.
	if _path_i < _path.size() - 1 and nav.clear(global_position, _path[_path_i + 1]):
		_path_i += 1
	var to: Vector2 = _path[mini(_path_i, _path.size() - 1)] - global_position
	return to.normalized() if to.length() > 1.0 else straight


## A way to back off from `from` that is not straight into a wall: away from it, or as near to that as the land
## allows. (Kept for a moment once chosen, so it does not dither between two ways.)
var _flee_turn := 0.0
var _flee_t := 0.0

func _away(from: Vector2, delta: float) -> Vector2:
	var away := (global_position - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	if nav == null:
		return away
	_flee_t -= delta
	if _flee_t > 0.0 and nav.clear(global_position, global_position + away.rotated(_flee_turn) * 44.0):
		return away.rotated(_flee_turn)
	for turn in [0.0, 0.7, -0.7, 1.3, -1.3, 1.9, -1.9]:
		var d := away.rotated(turn)
		if nav.clear(global_position, global_position + d * 44.0):
			_flee_turn = turn
			_flee_t = 0.5
			return d
	return Vector2.ZERO


# --- Being hit ----------------------------------------------------------------------------

func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	if dead or immune:
		return
	if beside_you():
		return
	if pack != null:
		pack.wake(self)
	if warded > 0.0:
		_say("WARDED", Color("#8ba688"))
		Sfx.play(self, "anvil", -22.0, 2.4)
		return
	super.take_hit(dmg, dir, knockback, crit, num_color, stun, freeze_time)
	if not dead:
		Sounds.foe(self, "hurt")


func _death_sound() -> void:
	if not Sounds.foe(self, "die"):
		super._death_sound()
	elif Sounds.has("foe_falls"):
		Sounds.say(self, "foe_falls")      # (its body, under its voice)


## One of the market's (goblin_market.gd): nothing whatever hurts him, holds him or throws him about.
func safe() -> bool:
	return pack != null and pack.side == "trade"


func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	if warded > 0.0 or safe():
		return
	super._apply_damage(dmg, crit, num_color)


func add_stagger(points: float) -> bool:
	return false if warded > 0.0 or safe() else super.add_stagger(points)


func apply_stun(duration: float) -> void:
	if warded <= 0.0 and not safe():
		super.apply_stun(duration)


func apply_burn(damage_per_tick: float, duration: float) -> void:
	if warded <= 0.0 and not safe():
		super.apply_burn(damage_per_tick, duration)


func apply_slow(amount: float, duration: float) -> void:
	if warded <= 0.0 and not safe():
		super.apply_slow(amount, duration)


## A word over its head (BLOCKED, WARDED), not more often than every so often; only with the lab's switch on since
## version 114 (`Words.SHOWN`).
func _say(word: String, col: Color) -> void:
	if _word_t > 0.0 or Words.SHOWN <= 0:
		return
	_word_t = WARD_WORD_EVERY
	var n := DamageNumber.new()
	n.text = word
	n.color = col
	get_parent().add_child(n)
	n.global_position = global_position + Vector2(0, _head_y() - 4.0)


## A goblin or a hound is flesh and blood: dust where it falls, not the forge's green.
func _death_burst() -> void:
	var tex := Art.texture("cave/dust_puff.png")
	if tex == null:
		return
	for i in 2:
		var n := SpriteOnce.new()
		n.texture = tex
		n.frames = 4
		n.fps = 12.0
		n.origin = Vector2(8, 10)
		get_parent().add_child(n)
		n.z_index = 0
		n.global_position = global_position + Vector2(randf_range(-10, 10), randf_range(0, 10))


# --- Its pictures -------------------------------------------------------------------------
# The Art builder hands the Highlands' enemies over as ONE sheet and a book of boxes (art/foes/enemies.png and
# enemies.json, with its README): each strip of frames is cut out of the sheet here, when it is first wanted.

static var _strips := {}       # sheet -> {box -> its picture}

## A strip of the sheet as a picture of its own (null if the book has no such box). `from` is another sheet (the moor
## creatures': creature.gd).
static func strip_tex(box, from := SHEET) -> Texture2D:
	if not (box is Array) or (box as Array).size() != 4:
		return null
	if not _strips.has(from):
		_strips[from] = {}
	var cut: Dictionary = _strips[from]
	if not cut.has(box):
		var sheet := Art.texture(from)
		var tex: AtlasTexture = null
		if sheet != null:
			tex = AtlasTexture.new()
			tex.atlas = sheet
			tex.region = Rect2(float(box[0]), float(box[1]), float(box[2]), float(box[3]))
		cut[box] = tex
	return cut[box]


## Something a slinger throws, or another loose piece of the sheet ("shots" in the book): {tex, frames, fps,
## origin}, or empty. Since version 118 a piece may be a picture of its own ("file": the elite slinger's big rock).
static func shot(name: String) -> Dictionary:
	var info: Dictionary = Art.json(BOOK).get("shots", {}).get(name, {})
	var tex: Texture2D = Art.texture(str(info["file"])) if info.has("file") else strip_tex(info.get("box"))
	if tex == null:
		return {}
	var o: Array = info.get("origin", [0, 0])
	return {"tex": tex, "frames": int(info.get("frames", 1)), "fps": float(info.get("fps", 10)), "origin": Vector2(o[0], o[1])}


## Draws frame `frame` of a loose piece with its origin at `at` (false if the art has none), `px` world units to its
## pixel (the old sheet's pieces are Art.PIXEL).
static func draw_shot(ci: CanvasItem, name: String, frame: int, at: Vector2, angle := 0.0, px := Art.PIXEL) -> bool:
	var s := shot(name)
	if s.is_empty():
		return false
	Art.draw_strip(ci, s["tex"], s["frames"], frame, at, s["origin"], false, Color.WHITE, px, angle)
	return true


## Plays a loose piece once at a place in the world (a puff of dust, a rock breaking). Returns it, or null.
static func play_shot(from: Node, name: String, where: Vector2) -> Node2D:
	var s := shot(name)
	if s.is_empty() or not is_instance_valid(from) or from.get_parent() == null:
		return null
	var n := SpriteOnce.new()
	n.texture = s["tex"]
	n.frames = s["frames"]
	n.fps = s["fps"]
	n.origin = s["origin"]
	from.get_parent().add_child(n)
	n.global_position = where
	return n


static var _actors := {}       # book -> its actors

## The actors ("enemies" or "actors") of one of the art's books, looked up once: every foe asks many times a frame.
static func actors_of(from: String, part := "actors") -> Dictionary:
	if not _actors.has(from):
		_actors[from] = Art.json(from).get(part, {})
	return _actors[from]


## The name its pictures go by in the book: an elite has its own.
func art_name() -> String:
	var name: String = ART_NAMES.get(kind, kind)
	if elite and actors_of(BOOK, "enemies").has(name + "_elite"):
		return name + "_elite"
	return dressed(name)


## The same goblin in its gang's cloth, where the book has one so (goblin_split.gd: "goblin_blue"; the market's, with nothing to fight with: "goblin_market"), and in the metal
## its gang has grown to ("_1", "_2").
func dressed(name: String) -> String:
	if pack == null or pack.cloth == "":
		return name
	var book := actors_of(BOOK, "enemies")
	var its: String = name + "_" + pack.cloth
	for n in range(mini(pack.step, 2), 0, -1):
		if book.has("%s_%d" % [its, n]):
			its += "_%d" % n
			break
	return its if book.has(its) else name


func _art_info() -> Dictionary:
	return actors_of(BOOK, "enemies").get(art_name(), {})


func _art_tex(anim: String) -> Texture2D:
	var strip: Dictionary = _art_info().get("strips", {}).get(anim, {})
	if strip.has("row"):           # one picture for all the strips of a goblin, a row for each (the gangs', 31 December 2026)
		return _row_tex(str(strip["file"]), int(strip["row"]), int(strip["frames"]))
	if strip.has("file"):
		return Art.texture(str(strip["file"]))   # the new look's strips are pictures of their own (version 115)
	return strip_tex(strip.get("box"))


static var _rows := {}         # "picture:row" -> that row as a picture

func _row_tex(file: String, row: int, frames: int) -> Texture2D:
	var key := "%s:%d" % [file, row]
	if not _rows.has(key):
		var cell: Array = _art_info()["frame"]
		var tex := AtlasTexture.new()
		tex.atlas = Art.texture(file)
		tex.region = Rect2(0, row * int(cell[1]), frames * int(cell[0]), cell[1])
		_rows[key] = tex if tex.atlas != null else null
	return _rows[key]


func _art_key() -> String:
	return "foes/" + art_name()


# --- Seen from behind (version 89) ----------------------------------------------------------
# Darren, 30 November: the goblins' own pictures are the view from the front and the side, as they always were, and a
# goblin that turns its back on the camera is seen from behind (the Art builder's `<anim>_back` strips, the same
# figure facing away). The kinds whose book has them turn; hounds, bats and the animals are drawn as before.

## Facing this far up the screen (the y of its facing, out of 1) a goblin turns its back: about the three of a
## player's eight facings that go up the screen. It turns round again once it faces less far up than BACK_OFF, so one
## walking on that slant does not flicker between the two.
const BACK_ON := 0.38
const BACK_OFF := 0.2
## How far to one side it must face (the x of its facing) before it turns to that side: one walking straight up or
## down the screen keeps the side it had, whatever small drift its path has.
const SIDE_DEAD := 0.26
var back_now := false             # seen from behind
var front_now := false            # seen from the front (the new look's goblins, version 115: down the screen as far as BACK_ON)
var left_now := false             # turned to the left


## Is it a kind that is seen from behind too?
func turns() -> bool:
	return (_art_info().get("strips", {}) as Dictionary).has("idle_back")


## Where it is looking, kept until it has clearly turned.
func _look() -> void:
	if facing.y < -BACK_ON:
		back_now = true
	elif facing.y > -BACK_OFF:
		back_now = false
	if facing.y > BACK_ON:
		front_now = true
	elif facing.y < BACK_OFF:
		front_now = false
	if absf(facing.x) > SIDE_DEAD:
		left_now = facing.x < 0.0


func _flip(anim: String) -> bool:
	if not turns():
		return super._flip(anim)
	_look()
	return left_now


## From behind it shows `<anim>_back`. The back strips are drawn with the weapon on the picture's LEFT (the front ones
## have it on the right), so a back strip is mirrored when the goblin faces RIGHT: its weapon stays on the side it
## faces and its blow goes at its target. A mirrored strip is turned over about the left edge of its feet's pixel
## (Art.draw_strip), so the back's feet are taken one pixel further over than the book's `origin_feet_back`; that puts
## the back view on exactly the pixels the front one stood on, and its feet do not move when it turns.
func _shown(anim: String, info: Dictionary) -> Array:
	var strips: Dictionary = info.get("strips", {})
	if not strips.has("idle_back"):
		return super._shown(anim, info)
	_look()
	if info.get("views", "") == "four":
		# The new look (version 115): drawn from the front, the back and the right side (mirrored for the left); the
		# front and the back are never mirrored.
		var o4: Array = info["origin_feet"]
		if back_now and strips.has(anim + "_back"):
			return [anim + "_back", false, Vector2(o4[0], o4[1])]
		if front_now and strips.has(anim + "_front"):
			return [anim + "_front", false, Vector2(o4[0], o4[1])]
		return [anim, left_now, Vector2(o4[0], o4[1])]
	if back_now and strips.has(anim + "_back"):
		var f: Array = info["origin_feet"]
		var o: Array = info.get("origin_feet_back", [int(info["frame"][0]) - 1 - int(f[0]), f[1]])
		return [anim + "_back", not left_now, Vector2(float(o[0]) + 1.0, float(o[1]))]
	var front: Array = info["origin_feet"]
	return [anim, left_now, Vector2(front[0], front[1])]


## Seen from behind, its back is towards the camera: down the screen (what Flank asks).
func drawn_back() -> Vector2:
	if turns():
		_look()
		if back_now:
			return Vector2.DOWN
		if front_now and _art_info().get("views", "") == "four":
			return Vector2.UP
	return super.drawn_back()


## A foe this far outside the screen (world units) is not drawn afresh: nothing of it reaches in from there.
const UNSEEN := 220.0

## Is it well off the screen? (Of the view it stands in, whichever that is.)
func far_off() -> bool:
	if not is_inside_tree():
		return false
	var on := get_global_transform_with_canvas()
	return not get_viewport_rect().grow(UNSEEN * on.get_scale().x).has_point(on.origin)


## About thirty foes and animals stand on the land round the squad and most are out of sight: those keep the picture
## they had. Which way one is seen from is still followed every frame, because Flank goes by it (`drawn_back`).
func _redraw() -> void:
	if far_off():
		if turns():
			_look()
		return
	super._redraw()


func _draw() -> void:
	# An elite's rim: a thin pale bronze line on its lit side, drawn by the art for every frame, under the enemy.
	if elite and not dead:
		var sp := _sprite_now()
		if not sp.is_empty():
			var rim := _art_tex(str(sp.get("shown", sp["anim"])) + "_rim")
			if rim != null:
				Art.draw_strip(self, rim, sp["frames"], sp["frame"], _feet(), sp["origin"], sp["flip"], Color.WHITE, art_px())
		else:
			draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 24, Color("#f0c070"), 2.0)
	# A ward is three scrap shields going round the goblin: the far half under it, the near half over it.
	if warded > 0.0 and not dead:
		_draw_ward("back")
	super._draw()
	if warded > 0.0 and not dead:
		_draw_ward("front")


## One half of the ward ("back" or "front"). It flickers in its last half second, as a mark about to go does.
func _draw_ward(half: String) -> void:
	var flicker := warded < 0.5 and int(warded * 12.0) % 2 == 0
	var info: Dictionary = Art.json(BOOK).get("enemies", {}).get("ward_big" if radius >= 16.0 else "ward", {})
	var strip: Dictionary = info.get("strips", {}).get(half, {})
	var tex := strip_tex(strip.get("box"))
	if tex != null:
		if not flicker:
			var o: Array = info.get("origin_feet", [0, 0])
			var n := int(strip.get("frames", 4))
			Art.draw_strip(self, tex, n, int(anim_time * float(strip.get("fps", 6))) % maxi(n, 1), _feet(), Vector2(o[0], o[1]), false, Color.WHITE, art_px())
		return
	if half == "front":      # no art: a plain bronze ring
		draw_arc(Vector2(0, -radius * 0.5), radius + 9.0, 0.0, TAU, 28, Color(Color("#c9923a"), 0.3 if flicker else 0.9), 2.0)


## An elite's health bar is there from the start of a fight, so it can be told from the others at a glance.
func _draw_over(ci: CanvasItem) -> void:
	super._draw_over(ci)
	if elite and not dead and hp >= max_hp and show_bar and pack != null and pack.alert:
		_draw_bar(ci)
