extends "res://scripts/foes/foe.gd"
## Rattlecrown, the Scrap King, on his feet (version 122: Darren's approved PixelLab Rattlecrown and his four-phase
## fight; the Game Bible, 8 to 14 December). crown.gd runs phase 1 (he sits and his three elites fight) and stands
## him up; this is phases 2 to 4.
##
## No attack of his is marked on the floor (Darren, 9 December). What he does:
##   THE SPIN     He points his hammer at one player, then spins after them for about four seconds, a bit slower
##                than a run, hurting a little whoever he touches. Then he is DIZZY for about a second: the one
##                opening of the fight (he is Open).
##   THE GRAB     A second's wind-up, then a short straight dive. Whoever his fist reaches is lifted, thrown, and
##                lands hard: about a fifth of their health and half a second on the floor. A miss leaves no opening.
##                The red form's SECOND dive (version 156) goes dead straight, where you stood as he set off, and his
##                arm catches only what is right in front of it: a step to the side is enough.
##   THE POUND    (from phase 3) Four slams, a ring of heaved-up floor rolling out from each, with four gaps to
##                stand in that turn from slam to slam. A ring takes about a fifth of your health.
##   FALLING SCRAP comes down through phase 2 from his war cry, a shadow growing where each lump will land; it stops
##                in phase 3 and comes back twice as often in phase 4.
## PHASE 3, at about three quarters of his health: he roars for his boys (crown.gd sends the goblins in through the side doors;
## once more later). He cannot be hurt while he shouts.
## PHASE 4, at half: he drops to one knee, gets up with a burst that shoves away whoever is near, walks
## to the skull on the floor, puts on its gold rings facing away, turns and roars, and goes RED. Nothing hurts him
## from the knee to the end of that roar. From then on every hit of his hurts half as much again, and every attack comes twice: one spin twice as long, the grab tried
## twice with a fast walk between, the pound's rings in pairs that turn opposite ways as they roll.
## He cannot fall before phase 4. When he falls the rings roll off him and he fades.
##
## His pictures are a book of their own (art/foes/rattlecrown.json, tools/new_art/cut_rattlecrown.py): strips named
## <form>_<move>_<facing>, form g (green) or r (red), each with its feet point and each frame's time.
##
## Claude's (lab numbers, the Bible gives "about"): his health, what each attack does, how near he comes before each
## attack, the rest between attacks, and that the grab is drawn facing left or right only (his fist is only measured
## in those views).

const CrownFx := preload("res://scripts/foes/crown_fx.gd")

signal attack_started(kind, twice)     # "spin", "grab" or "pound", as he begins it
signal gave_up(again)                  # he could not get near enough to grab; `again`: the red form tries once more
signal crown_put_on                    # phase 4 has begun (the red roar is over)
signal called                          # he roars for his boys: the goblins come in
signal skull_changed(bare)             # the floor skull's rings are on him (true) or back on it
signal phase_changed(to)
signal kneeling                        # phase 4 begins: he drops to one knee

const RC_BOOK := "foes/rattlecrown.json"

static var HP := 750.0                 # (600 until 22 December; Darren: "he dies too quickly")
static var HP_PER_PLAYER := 0.7        # each player after the first adds this share of it (the guardian's rule)
static var SPEED := 72.0
static var RED_SPEED := 125.0          # his faster, hunched walk in phase 4
static var PHASE3_AT := 0.75           # the share of his health at which he calls the wave
static var PHASE4_AT := 0.5            # and at which he goes for the crown (Darren, 22 December: "his red phase at half health")
static var RED_HURT := 1.5             # in his red form every hit of his hurts this much more (Darren: "50% harder")
static var REST := 1.0                 # he stands this long after an attack
static var SPIN_TIME := 4.0
static var SPIN_SPEED := 180.0         # how fast the spin travels (a run is 220)
static var SPIN_HURT := 7.0            # each touch of the spin
static var SPIN_EVERY := 0.45          # and how often it can touch the same player
static var DIZZY := 1.0
static var GRAB_WINDUP := 1.0
static var GRAB_DIST := 190.0          # how far the dive goes
static var GRAB_NEAR := 210.0          # he grabs once you are this near
static var GRAB_CATCH := 54.0          # how near his reaching arm catches you (version 126: it was 42, round his fist alone)
static var GRAB_TURN := 70.0           # degrees a second his dive bends after whoever he dives at (0: dead straight)
# The red form's second dive comes sooner than a dodge does (8 seconds since version 155), so a step to the side beats
# it: it does not bend, his arm catches less far, and his hand closes a moment later (version 156).
static var AGAIN_TURN := 0.0           # degrees a second it bends after you
static var AGAIN_CATCH := 24.0         # how near his arm it catches you
static var AGAIN_CLOSE := 0.46         # seconds into the dive before his hand closes (the first grab's: as soon as it is out, 0.24)
# The plain blow (version 126, Darren: "think rattle crown needs an auto attack also for inbetween moves"): between
# his big moves he walks up and brings the hammer down on whoever is in front of him. It is the pound's own approved
# lift and slam, turned the way he faces, with no rings and no mark.
static var SMASH_COUNT := 1            # plain blows between two big moves (0: none)
static var SMASH_NEAR := 90.0          # he swings once you are this near
static var SMASH_CHASE := 1.5          # seconds he walks after you for it; not near by then, he goes on to his next big move
static var SMASH_WINDUP := 0.7         # the lift before the hammer comes down
static var SMASH_HURT := 18.0           # (before the share every hurt is cut by: about 12 of a player's 100)
static var SMASH_REACH := 54.0         # how far from where the hammer lands it hurts
static var SMASH_REST := 0.5           # he stands this long after it
const SMASH_OUT := 52.0                # where the hammer lands: this far out from him, the way he is drawn facing
static var THROW_SHARE := 0.2          # the landing takes this share of your health
static var THROW_FAR := 240.0          # how far you are thrown
const SKULL_WALK := 10.0               # the longest his walk to the floor skull may take (then he is simply there)
const SKULL_HURRY := 1.5               # how much faster than his walk he goes to it
const SKULL_STEP := 34.0               # this near his place by the skull he steps in through what is in the way (version 126)
const SKULL_BEFORE := Vector2(0, 24)   # where he walks to first: clear floor just before that place
const SKULL_OUT := Vector2(0, 20)      # and how far he steps back out of it, crowned, before the walls hold him again
static var POUND_GAP := 1.24           # seconds from slam to slam
static var POUND_SLAMS := 4
static var RING_SPEED := 80.0          # the picture's pixels a second (64 world units)
static var RING_SHARE := 0.2           # a ring takes this share of your health
static var RING_GAP := 40.0            # degrees
static var RING_SPIN := 20.0           # phase 4: degrees a second, each ring the other way
static var PAIR_GAP := 1.0             # phase 4: seconds between a pair's two rings
static var SCRAP_EVERY := 1.0          # seconds between lumps of falling scrap (half that in phase 4)
static var SCRAP_FALL := 1.4
static var SCRAP_HURT := 14.0
static var BURST_REACH := 95.0         # the picture's pixels
static var BURST_PUSH := 56.0          # world units (70 of the picture's pixels)

const BODY := 28.0
const ROTS := [0.0, 45.0, 85.0, 40.0]  # where the gaps are, slam by slam (degrees)
const GRAB_REACH := 62.0               # his arm's length: the dive stops this short of you, so his hand ends on you and not past you
const GRAB_FROM := 2                   # the lunge's frame at which his hand is out (it stays out to frame 6)
const FIST_LUNGE := {2: Vector2(206, 131), 3: Vector2(207, 131), 4: Vector2(207, 139), 5: Vector2(213, 139), 6: Vector2(207, 135), 7: Vector2(168, 146)}   # his fist in the lunge's frames, facing right, on the 240 canvas whose feet are (120, 187)
const FIST_THROW := Vector2(162, 135)
## His fist in the WEST strips (version 137, Darren: "the grab by rattle crown his hand detatches from his body"): the
## west frames are drawn on their own, not as the east ones mirrored, and in them he pulls whoever he caught back behind
## him and throws them forward; the east's points mirrored left the held body hanging away from his hand. Measured off
## the frames: [x, y from his feet in the strip's pixels, 1 when the hand is on his far side (who he holds is drawn
## behind him)]. The red strips are the same drawings.
const FIST_LUNGE_W := {2: [-33, -46, 0], 3: [-88, -47, 0], 4: [-84, -38, 0], 5: [-55, -29, 0], 6: [-13, -40, 0], 7: [28, -47, 1]}
const FIST_THROW_W := {0: [27, -50, 1], 1: [27, -50, 1], 2: [27, -48, 1], 3: [-20, -50, 0], 4: [-42, -74, 0]}
const CANVAS_FEET := Vector2(120, 187)
const LET_GO := 5                      # the throw's frame at which he lets go
const FLY := 0.84                      # seconds a thrown player is in the air
const WALK_MOST := 3.0                 # seconds he walks after you for a spin before he does it anyway
static var GRAB_CHASE := 3.0           # seconds he walks after you for a grab; not near by then, he gives it up
const GIVE_UP_PAUSE := 0.4             # the red form stands this long between giving a grab up and trying again
const SPIN_REACH := 60.0               # the spin touches this far from his middle

var team := 0                          # how many players his health is for (0: he counts them)
var room := Rect2()                    # with a size (world units): he fights only those inside it, and stays in it
var skull_at := Vector2.INF            # where he stands to take the rings off the floor skull (world; INF: where he is)
var floor: Node2D                      # what the pound's rings are drawn inside (crown.gd's; null in the arena)
var form := "g"
var stage := 2                         # the fight's phase: 2, 3 or 4
var next := ""
var turn := 0                          # which attack of the round is next
var walk_t := 0.0
var aim := Vector2.RIGHT
var side := "e"                        # the grab's view
var mode_len := 1.0                    # how long this mode lasts in all (its pictures are spread over it)
var mode_age := 0.0
var slams := 0                         # rings of this pound already out
var slam_out := false                  # this slam's ring is out
var plain_left := 0                    # plain blows still to come before his next big move (version 126)
var plain_t := 0.0                     # how long he has walked after somebody for one
var smash_view := "s"                  # the way the plain blow is drawn: e, w, n or s, whichever his target is most
var goes := 1                          # goes of this attack still to come, this one counted
var spin_hit := {}                     # player index -> seconds until the spin can touch them again
var held_player = null                 # who he has hold of
var thrown: Array = []                 # [{p, t, from, to}]: whoever is in the air
var wave_due := false                  # crown.gd has asked for the second wave
var skull_bare := false
var scrap_t := 0.0
var scrapping := false
var book := {}
var _dir := "s"


func _setup() -> void:
	kind = "rattlecrown"
	book = Art.json(RC_BOOK)
	_stats()
	radius = BODY
	contact_damage = 0.0
	knock_resist = 0.0                 # nothing knocks him back or stuns him
	color = Color("#6f8f4a")
	_set_mode("war_cry", _len("war_cry"))
	immune = true


func _stats() -> void:
	var n := team
	if n <= 0:
		n = maxi(get_tree().get_nodes_in_group("player").size(), 1) if is_inside_tree() else 1
	max_hp = HP * (1.0 + HP_PER_PLAYER * float(n - 1))
	speed = SPEED


## What a hit of his does now: the red form hits RED_HURT times as hard, whatever the hit is.
func _hard(v: float) -> float:
	return v * (float(RED_HURT) if form == "r" else 1.0)


func phase() -> int:
	return stage


func art_px() -> float:
	return float(book.get("px", 0.8))


func apply_stun(_duration: float) -> void:
	pass


func _head_y() -> float:
	return _feet().y - 128.0 * art_px()


# --- What he is doing ----------------------------------------------------------------------------

func _set_mode(m: String, time := 0.0) -> void:
	super._set_mode(m, time)
	mode_len = maxf(time, 0.001)
	mode_age = 0.0


## Lets go of the walls (and of whoever he would shove), or takes hold of them again: for the step in to the floor
## skull, whose place is nearer the throne than his body may walk (version 126).
var _mask_kept := -1
var _out_to := Vector2.INF             # stepping back out to here (INF: he is not)

func _walls(on: bool) -> void:
	if on and _mask_kept >= 0:
		collision_mask = _mask_kept
		_mask_kept = -1
	elif not on and _mask_kept < 0:
		_mask_kept = collision_mask
		collision_mask = 0


## How long a move's strip lasts as drawn (seconds), in the view he is seen in.
func _len(move: String) -> float:
	var s: Dictionary = _strip(move)
	var total := 0.0
	for m in s.get("ms", []):
		total += float(m)
	return maxf(total / 1000.0, 0.1)


func _strip(move: String) -> Dictionary:
	var strips: Dictionary = book.get("strips", {})
	if strips.has(move):
		return strips[move]
	var name := "%s_%s_%s" % [form, move, _view(move)]
	if strips.has(name):
		return strips[name]
	return strips.get("g_%s_%s" % [move, _view(move)], strips.get("g_idle_s", {}))


## The view a move is drawn in: all eight for standing and walking, four for the rest, left or right for the grab.
func _view(move: String) -> String:
	if move.begins_with("grab"):
		return side
	if mode.begins_with("smash") and move.begins_with("pound"):
		return smash_view
	if move == "spin":
		return "s"
	if move == "idle" or move == "walk":
		return _dir
	return {"se": "s", "sw": "s", "ne": "n", "nw": "n"}.get(_dir, _dir)


func _turn_to(v: Vector2) -> void:
	if v.length() < 0.01:
		return
	facing = v.normalized()
	_dir = ["e", "se", "s", "sw", "w", "nw", "n", "ne"][posmod(roundi(facing.angle() / (PI / 4.0)), 8)]


func _physics_process(delta: float) -> void:
	mode_age += delta
	for i in spin_hit.keys():
		spin_hit[i] = float(spin_hit[i]) - delta
		if float(spin_hit[i]) <= 0.0:
			spin_hit.erase(i)
	super._physics_process(delta)
	if dead:
		return
	_tick_thrown(delta)
	_tick_scrap(delta)
	_see_through()
	_through.queue_redraw()
	_through_ghosts.queue_redraw()


func _think(delta: float) -> Vector2:
	mode_t -= delta
	if _out_to != Vector2.INF:
		global_position = global_position.move_toward(_out_to, speed * pace() * delta)
		if global_position.distance_to(_out_to) <= 0.5:
			_out_to = Vector2.INF
			_walls(true)
	if room.has_area() and (target == null or not room.has_point(target.global_position)):
		target = _room_target()
	return _fight(delta)


## (Nobody outside his room: threat.gd.)
func may_go_for(p) -> bool:
	return not room.has_area() or room.has_point(p.global_position)


func _room_target():
	var best = null
	var best_d := INF
	for p in players():
		var d: float = p.global_position.distance_squared_to(global_position)
		if room.has_point(p.global_position) and d < best_d and str(p.carried) == "":
			best = p
			best_d = d
	return best


func _keep_in(v: Vector2, delta: float) -> Vector2:
	if not room.has_area():
		return v
	var to := global_position + v * delta
	var r := room.grow(-BODY)
	if to.x < r.position.x or to.x > r.end.x:
		v.x = 0.0
	if to.y < r.position.y or to.y > r.end.y:
		v.y = 0.0
	return v


func _fight(delta: float) -> Vector2:
	var at: Vector2 = target.global_position if target != null else global_position + facing * 80.0
	var to_p := at - global_position
	match mode:
		"idle":
			if not _again and _change_phase():
				return Vector2.ZERO
			if target == null:
				next = ""
				_retry = false
				return Vector2.ZERO
			if plain_left > 0 and not _again and not _retry:
				plain_t += delta
				_turn_to(to_p)
				if to_p.length() <= float(SMASH_NEAR):
					plain_left -= 1
					_start("smash")
					return Vector2.ZERO
				if plain_t < float(SMASH_CHASE):
					return _keep_in(_go(at, float(RED_SPEED) if form == "r" else speed, delta), delta)
				plain_left = 0             # (not near in time: on to his next big move)
			if next == "":
				next = _pick()
				walk_t = 0.0
				# (With more than one player every third spin or grab goes for another: threat.gd. The pound is for everybody.)
				if next != "pound" and threat.big_move(self) != null:
					return Vector2.ZERO
			walk_t += delta
			_turn_to(to_p)
			var near: bool = to_p.length() <= (float(GRAB_NEAR) if next == "grab" else 330.0)
			if next == "grab" and not near and walk_t >= float(GRAB_CHASE):
				_give_up()
				return Vector2.ZERO
			if near or walk_t >= WALK_MOST or next == "pound":
				if _again:                 # (phase 4's second grab: the same attack, not a new one)
					_again = false
					second = true
					var what := next
					next = ""
					_start(what)
				else:
					_begin(next)
				return Vector2.ZERO
			return _keep_in(_go(at, float(RED_SPEED) if form == "r" else speed, delta), delta)
		"rest":
			if mode_t <= 0.0:
				_set_mode("idle")
			return Vector2.ZERO
		"war_cry":
			if mode_t <= 0.0:
				if _mask_kept >= 0:
					_out_to = global_position + SKULL_OUT          # (back out of the throne's step before the walls hold again)
				immune = false
				scrapping = stage != 3
				scrap_t = 0.4
				if stage == 4:
					crown_put_on.emit()
				_set_mode("rest", 0.4)
			return Vector2.ZERO
		"roar":
			if mode_t <= 0.0:
				immune = false
				_set_mode("rest", 0.5)
			return Vector2.ZERO
		"spin_windup":
			_turn_to(to_p)
			if mode_t <= 0.0:
				_set_mode("spin", float(SPIN_TIME) * (2.0 if stage == 4 else 1.0))
				Sfx.play(self, "dodge", -6.0, 0.5)
			return Vector2.ZERO
		"spin":
			if int(mode_age * 3.0) != int((mode_age - delta) * 3.0):
				Sfx.play(self, "swing", -10.0, 0.6)
			for p in players():
				if not spin_hit.has(int(p.index)) and p.global_position.distance_to(global_position + _feet() * 0.5) <= SPIN_REACH + 14.0 and p.can_be_hit(self):
					spin_hit[int(p.index)] = float(SPIN_EVERY)
					p.take_damage(_hard(float(SPIN_HURT)), global_position, self)
			if mode_t <= 0.0:
				_set_mode("dizzy", float(DIZZY))
				open_for(float(DIZZY))
				return Vector2.ZERO
			if to_p.length() > 8.0:
				aim = aim.lerp(to_p.normalized(), minf(delta * 3.0, 1.0)).normalized()
			return _keep_in(aim * float(SPIN_SPEED), delta)
		"dizzy":
			if mode_t <= 0.0:
				_rest_or_again()
			return Vector2.ZERO
		"grab_windup":
			# He keeps his eye on you until he dives (version 126; before, the dive went where you stood a quarter
			# of a second earlier). The way he is drawn still stops turning that quarter of a second before.
			if to_p.length() > 4.0:
				aim = to_p.normalized()
				if mode_t > 0.25:
					side = "e" if aim.x >= 0.0 else "w"
					_turn_to(Vector2(1.0 if side == "e" else -1.0, 0.0))
			if mode_t <= 0.0:
				_slipped.clear()
				_set_mode("grab_lunge", _len("grab_lunge"))
				Sfx.play(self, "dodge", -5.0, 0.7)
			return Vector2.ZERO
		"grab_lunge":
			var k := _frame("grab_lunge")
			# A dodge at any moment of the dive is a miss, wherever it ends: his hand does not find you again.
			for p in players():
				if p.dodging() and not _slipped.has(p):
					_slipped.append(p)
			if held_player == null and k >= GRAB_FROM and k <= 6 and (not second or mode_age >= float(AGAIN_CLOSE)):
				_catch()
			if held_player != null:
				_hold_at(_fist_in("grab_lunge", k), mode_age)
			if mode_t <= 0.0:
				if held_player != null:
					_set_mode("grab_throw", _len("grab_throw"))
				else:
					_rest_or_again()           # (a miss: no opening)
				return Vector2.ZERO
			# The dive: over the lunge's first four frames.
			var dive := 4.0 * 0.12
			if mode_age >= dive or held_player != null:
				return Vector2.ZERO
			# Version 126 (Darren: "his grab doesn't actually grab the character"): the dive went its whole length
			# whatever was in the way, so he dived straight through anybody nearer than that. Now it bends a
			# little after whoever he dives at, and stops an arm's length short of them.
			if target != null and is_instance_valid(target) and not _slipped.has(target):
				var to_t: Vector2 = target.global_position - global_position
				if to_t.length() > 8.0:
					var most := deg_to_rad(float(AGAIN_TURN if second else GRAB_TURN)) * delta
					aim = aim.rotated(clampf(aim.angle_to(to_t), -most, most))
				if to_t.dot(aim) <= GRAB_REACH and absf(to_t.cross(aim)) <= _catch_most():
					return Vector2.ZERO
			return _keep_in(aim * float(GRAB_DIST) / dive, delta)
		"grab_throw":
			var k := _frame("grab_throw")
			if held_player != null:
				if k >= LET_GO:
					_let_go()
				else:
					_hold_at(_fist_in("grab_throw", k), mode_age + 1.0)
			if mode_t <= 0.0:
				_rest_or_again()
			return Vector2.ZERO
		"smash_windup":
			if mode_t > 0.2 and to_p.length() > 4.0:       # (he stops turning a fifth of a second before it lands)
				_turn_smash(to_p)
			if mode_t <= 0.0:
				_set_mode("smash", _len("pound"))
				_smash()
			return Vector2.ZERO
		"smash":
			if mode_t <= 0.0:
				plain_t = 0.0
				_set_mode("rest", float(SMASH_REST))
			return Vector2.ZERO
		"pound_windup":
			if mode_t <= 0.0:
				slam_out = false
				_set_mode("pound", _len("pound"))
			return Vector2.ZERO
		"pound":
			if not slam_out and mode_age >= 0.33:
				slam_out = true
				_slam()
			if mode_t <= 0.0:
				var per := float(PAIR_GAP) if stage == 4 else float(POUND_GAP)
				if slams >= int(POUND_SLAMS) * (2 if stage == 4 else 1):
					slams = 0
					_rest_or_again()
				else:
					_set_mode("pound_windup", maxf(per - _len("pound"), 0.05))
			return Vector2.ZERO
		"knee_down":
			if mode_t <= 0.0:
				_set_mode("knee_up", _len("defeat") * 0.6)
			return Vector2.ZERO
		"knee_up":
			if mode_t <= 0.0:
				_burst()
				_set_mode("to_skull", SKULL_WALK)
			return Vector2.ZERO
		"to_skull":
			# (Version 126, Darren: "RATTLECROWN STRUGGLES TO PICK UP CROWN TOO". His place by the skull is hard against
			# the throne's step: 18 units nearer than his body can walk. He pushed at the step for the whole of SKULL_WALK,
			# was put there, and was pushed straight out again, so the crown came off thin air beside the skull. Now he
			# walks to the clear floor just before it and steps the last of the way in with the walls let go of, which
			# he takes hold of again when his war cry ends.)
			var spot := (skull_at if skull_at != Vector2.INF else global_position + _feet()) - _feet()
			var left := global_position.distance_to(spot)
			if left <= SKULL_STEP or mode_t <= 0.0:
				_walls(false)
				if left <= 1.0 or mode_t <= 0.0:
					global_position = spot
					if left > 1.0:
						reset_physics_interpolation()
					_turn_to(Vector2.DOWN)
					_set_mode("crown_on", _len("crown_on"))
				else:
					_turn_to(spot - global_position)
					global_position = global_position.move_toward(spot, speed * SKULL_HURRY * pace() * delta)
				return Vector2.ZERO
			_turn_to(spot - global_position)
			return _go(spot + SKULL_BEFORE, speed * SKULL_HURRY, delta)          # round the braziers, not through them
		"crown_on":
			var k := _frame("crown_on")
			var s: Dictionary = _strip("crown_on")
			if not skull_bare and k >= int(s.get("skull_bare_from", 7)):
				skull_bare = true
				skull_changed.emit(true)
				Sfx.play(self, "pickup", -8.0, 0.6)
			if form == "g" and k >= int(s.get("red_from", 26)):
				form = "r"
				Sfx.play(self, "forged", -8.0, 0.6)
			if mode_t <= 0.0:
				form = "r"
				stage = 4
				turn = 0
				phase_changed.emit(4)
				_turn_to(Vector2.DOWN)
				_set_mode("war_cry", _len("war_cry"))
				Sfx.play(self, "warn", -3.0, 0.3)
				Sfx.play(self, "rumble", -10.0, 1.2)
			return Vector2.ZERO
	return Vector2.ZERO


## Is it time for the next phase? Begins it and says so.
func _change_phase() -> bool:
	if stage == 2 and hp <= max_hp * float(PHASE3_AT):
		stage = 3
		turn = 0
		scrapping = false
		_call_wave()
		phase_changed.emit(3)
		return true
	if stage == 3 and hp <= max_hp * float(PHASE4_AT):
		immune = true
		scrapping = false
		_set_mode("knee_down", _len("defeat"))
		Sfx.play(self, "thud", -6.0, 0.6)
		kneeling.emit()
		return true
	if stage == 3 and wave_due:
		wave_due = false
		_call_wave()
		return true
	return false


## crown.gd asks for the wave's second call (the first is cleared): he roars again once he is between attacks.
func call_again() -> void:
	if stage == 3 and not dead:
		wave_due = true


func _call_wave() -> void:
	immune = true                      # (only while he shouts)
	_turn_to(Vector2.DOWN)
	_set_mode("roar", _len("roar"))
	Sfx.play(self, "warn", -3.0, 0.35)
	Sfx.play(self, "rumble", -12.0, 1.3)
	called.emit()


func _pick() -> String:
	var round_: Array = ["spin", "grab"] if stage == 2 else ["spin", "grab", "pound"]
	var what: String = round_[turn % round_.size()]
	turn += 1
	return what


func _begin(what: String) -> void:
	next = ""
	if what != "pound":
		threat.move_begun()
	goes = 2 if stage == 4 and what == "grab" and not _retry else 1
	attack_started.emit(what, stage == 4 and not (_retry and what == "grab"))
	_retry = false
	second = false
	_start(what)


func _start(what: String) -> void:
	var to: Vector2 = (target.global_position - global_position) if target != null else facing
	match what:
		"spin":
			aim = to.normalized() if to.length() > 1.0 else facing
			_turn_to(aim)
			_set_mode("spin_windup", _len("spin_windup"))
			Sfx.play(self, "warn", -8.0, 0.8)
		"grab":
			aim = to.normalized() if to.length() > 1.0 else facing
			side = "e" if aim.x >= 0.0 else "w"
			_turn_to(Vector2(1.0 if side == "e" else -1.0, 0.0))
			_set_mode("grab_windup", float(GRAB_WINDUP))
			Sfx.play(self, "warn", -8.0, 1.1)
		"smash":
			_turn_smash(to if to.length() > 1.0 else facing)
			_set_mode("smash_windup", float(SMASH_WINDUP))
			Sfx.play(self, "swing", -8.0, 0.5)
		"pound":
			_turn_to(Vector2.DOWN)
			slams = 0
			_set_mode("pound_windup", _len("pound_windup"))
			Sfx.play(self, "warn", -8.0, 0.6)


## An attack is over: the same again (phase 4's second grab, after a fast walk), or a rest. The red form's
## second grab comes whether the first missed or he threw somebody (Darren, 14 December), and has its own
## GRAB_CHASE seconds to get near.
func _rest_or_again() -> void:
	goes -= 1
	if goes > 0 and target != null:
		next = "grab"
		walk_t = 0.0
		_again = true
		_set_mode("idle")
		return
	_again = false
	threat.move_done()
	plain_left = int(SMASH_COUNT)          # (the plain blows come after the rest, before his next big move)
	plain_t = 0.0
	_set_mode("rest", float(REST))


## He walked after somebody for a grab and could not get near in GRAB_CHASE seconds: he gives it up, with no
## wind-up and no dive (Darren, 14 December: "he gives up"). In the red form he then tries once more, as he
## does after a throw or a miss; a second try that runs out too is the end of it.
func _give_up() -> void:
	var last := _again or _retry or stage != 4 or target == null
	_again = false
	_retry = false
	next = ""
	gave_up.emit(not last)
	if last:
		threat.move_done()
		_set_mode("rest", float(REST))
		return
	_retry = true
	next = "grab"
	walk_t = 0.0
	_set_mode("rest", GIVE_UP_PAUSE)       # (he stops a moment, so the giving up shows, then comes on again)

var _again := false
var second := false                    # this grab is the red form's second one (AGAIN_TURN, AGAIN_CATCH)
var _slipped: Array = []               # who dodged during this dive (version 126)
var _retry := false                    # the red form's second walk, after he gave the first grab up


# --- The grab ------------------------------------------------------------------------------------

func _frame(move: String) -> int:
	var s := _strip(move)
	var ms: Array = s.get("ms", [])
	var total := 0.0
	for m in ms:
		total += float(m)
	if total <= 0.0:
		return 0
	return Art.frame_at(ms, mode_age * (total / 1000.0) / mode_len, false)


## His fist's place in the world for a point of the 240 canvas (drawn facing right; mirrored when he faces left).
func fist(canvas: Vector2) -> Vector2:
	var off := (canvas - CANVAS_FEET) * art_px()
	if side == "w":
		off.x = -off.x
	return global_position + _feet() + off


## Where his grabbing hand is in this frame of the lunge or the throw: [its place in the world, on his far side].
func _fist_in(move: String, k: int) -> Array:
	if side == "w":
		var w: Dictionary = FIST_LUNGE_W if move == "grab_lunge" else FIST_THROW_W
		var e: Array = w.get(k, w[w.keys().max()] if k > int(w.keys().max()) else w[w.keys().min()])
		return [global_position + _feet() + Vector2(float(e[0]), float(e[1])) * art_px(), int(e[2]) == 1]
	var c: Vector2 = FIST_LUNGE.get(k, FIST_LUNGE[7]) if move == "grab_lunge" else FIST_THROW
	return [fist(c), false]


## His fingers over the body he holds: the red hand while he is red (version 124, approved 14 December; versions 122
## and 123 drew the green hand in both forms).
func grip_for(who: String) -> Texture2D:
	var red: Texture2D = Art.texture("body/grabbed/grip_red_%s.png" % who) if form == "r" else null
	return red if red != null else Art.texture("body/grabbed/grip_%s.png" % who)


## How near his arm this dive catches you: less far in the red form's second one (version 156).
func _catch_most() -> float:
	return float(AGAIN_CATCH if second else GRAB_CATCH)


## Who his hand closes on: anybody within GRAB_CATCH of his arm (from his middle, GRAB_REACH out the way he dives)
## or of his drawn fist, who is not behind him and has not dodged this dive. Until version 126 it was 42 round the
## fist's farthest place only, from the lunge's fourth frame.
func _catch() -> void:
	var hand: Vector2 = _fist_in("grab_lunge", maxi(_frame("grab_lunge"), 2))[0]
	var from := global_position + Vector2(0, -6)
	var ahead := from + aim * GRAB_REACH               # (a dive up or down the screen catches what is in front of him too)
	for p in players():
		if str(p.carried) != "" or _slipped.has(p):
			continue
		var body: Vector2 = p.global_position + Vector2(0, -6)
		if (body - from).dot(aim) < -10.0:
			continue
		var arm: float = body.distance_to(Geometry2D.get_closest_point_to_segment(body, from, ahead))
		if minf(arm, body.distance_to(hand)) <= _catch_most() and p.can_be_hit(self):
			held_player = p
			p.carry("grabbed", side == "e", grip_for(str(p.carried_who())))
			Sfx.play(self, "hook", -6.0, 0.7)
			return


func _hold_at(spot: Array, age: float) -> void:
	var p = held_player
	if not is_instance_valid(p) or p.is_down:
		held_player = null
		return
	var at: Vector2 = spot[0]
	# In front of him, or behind him when his hand is on his far side (version 137): drawn in the same place either
	# way (the lift makes up the difference), but sorted by where the player's own origin is against his.
	var ground := Vector2(at.x + (4.0 if side == "e" else -4.0), global_position.y + _feet().y + 2.0)
	if spot[1]:
		ground.y = global_position.y + p.FEET.y * p.SIZE - 2.0
	p.carried_at(ground, ground.y - at.y, age)


func _let_go() -> void:
	var p = held_player
	held_player = null
	if not is_instance_valid(p) or p.is_down:
		return
	var from: Vector2 = _fist_in("grab_throw", LET_GO - 1)[0]
	var dir := 1.0 if side == "e" else -1.0
	var to := Vector2(from.x + dir * float(THROW_FAR), global_position.y + _feet().y + 24.0)
	if room.has_area():
		var r := room.grow(-40.0)
		to = Vector2(clampf(to.x, r.position.x, r.end.x), clampf(to.y, r.position.y, r.end.y))
	for k in 9:                           # never onto a brazier or a heap: a shorter throw until it is open floor
		var c := to.lerp(Vector2(from.x, to.y), float(k) / 8.0)
		if _on_floor(c, Vector2(26, 14)):          # (room for somebody lying down)
			to = c
			break
	p.carry("thrown", side == "e", null)
	thrown.append({"p": p, "t": 0.0, "from": from, "ground": global_position.y + _feet().y, "to": to})
	Sfx.play(self, "swing", -5.0, 0.6)


## Is this open floor (clear of whatever stands in the room)? Always so where there is no room to ask.
func _on_floor(c: Vector2, half := Vector2(9, 6)) -> bool:
	if floor == null or not ("rects" in floor):
		return true
	for off in [Vector2.ZERO, Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(-half.x, half.y), Vector2(half.x, half.y)]:
		var inside := false
		for r: Rect2 in floor.rects:
			if r.has_point(c + off):
				inside = true
				break
		if not inside:
			return false
	return true


func _tick_thrown(delta: float) -> void:
	for d in thrown.duplicate():
		var p = d["p"]
		if not is_instance_valid(p) or p.is_down or str(p.carried) != "thrown":
			thrown.erase(d)
			continue
		d["t"] = float(d["t"]) + delta
		var t := clampf(float(d["t"]) / FLY, 0.0, 1.0)
		var from: Vector2 = d["from"]
		var to: Vector2 = d["to"]
		var ground := Vector2(lerpf(from.x, to.x, t), lerpf(float(d["ground"]), to.y, t))
		var high := (float(d["ground"]) - from.y) * (1.0 - t) + 56.0 * sin(PI * t)
		p.carried_at(ground, high, float(d["t"]))
		if t >= 1.0:
			thrown.erase(d)
			p.land(p.max_hp * _hard(float(THROW_SHARE)), global_position, self)
			Sfx.play(self, "thud", -4.0, 0.7)
			if p.rig != null:
				p.rig.add_shake(5.0)


## Everybody he has hold of or has thrown is let down where they are (the fight is called off, or he fell).
func drop_all() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and str(p.carried) != "":
			p.carry("", false, null)
	held_player = null
	thrown.clear()


# --- The pound, the burst, the scrap -------------------------------------------------------------

## The plain blow is drawn the way his target mostly is: to a side when they are more beside him than above or
## below (the pound's own four views; the eight ways he walks would send a blow at somebody low to his side
## straight down the screen).
func _turn_smash(v: Vector2) -> void:
	_turn_to(v)
	if absf(v.x) >= absf(v.y):
		smash_view = "e" if v.x >= 0.0 else "w"
	else:
		smash_view = "s" if v.y >= 0.0 else "n"


## Where the plain blow's hammer lands.
func smash_at() -> Vector2:
	var way: Vector2 = {"e": Vector2.RIGHT, "w": Vector2.LEFT, "n": Vector2.UP, "s": Vector2.DOWN}[smash_view]
	return global_position + Vector2(0, 8) + way * SMASH_OUT


## The plain blow lands: whoever is within SMASH_REACH of the hammer's head is hurt, unless they dodge it.
func _smash() -> void:
	var at := smash_at()
	for p in players():
		if str(p.carried) == "" and p.global_position.distance_to(at) <= float(SMASH_REACH) and p.can_be_hit(self):
			p.take_damage(_hard(float(SMASH_HURT)), global_position, self)
	Sfx.play(self, "slam", -9.0, 0.9)
	for p in players():
		if p.rig != null:
			p.rig.add_shake(2.0)
			break

func _slam() -> void:
	var n := slams
	slams += 1
	var ring := CrownFx.Ring.new()
	ring.by = self
	ring.speed = float(RING_SPEED)
	ring.gap = deg_to_rad(float(RING_GAP))
	ring.share = _hard(float(RING_SHARE))
	ring.seed_n = 11 + n
	if stage == 4:
		ring.rot = deg_to_rad(float(ROTS[(n / 2) % ROTS.size()]) + (45.0 if n % 2 == 1 else 0.0))
		ring.spin = deg_to_rad(float(RING_SPIN)) * (1.0 if n % 2 == 0 else -1.0)
	else:
		ring.rot = deg_to_rad(float(ROTS[n % ROTS.size()]))
	var at := global_position + _feet()
	if floor != null and is_instance_valid(floor):
		floor.add_child(ring)
		ring.global_position = at
		ring.most = (room.size.length() if room.has_area() else 900.0) / CrownFx.PX
	else:
		ring.z_index = -5
		get_parent().add_child(ring)
		ring.global_position = at
		ring.most = 520.0
	Sfx.play(self, "slam", -4.0, 0.7)
	Sfx.play(self, "rumble", -14.0, 1.5)
	for p in players():
		if p.rig != null:
			p.rig.add_shake(4.0)
			break


func _burst() -> void:
	var b := CrownFx.Burst.new()
	b.reach = float(BURST_REACH)
	get_parent().add_child(b)
	b.global_position = global_position + _feet()
	CrownFx.Burst.shove(self, global_position + _feet(), float(BURST_REACH), float(BURST_PUSH))
	Sfx.play(self, "shockwave", -6.0, 1.2)


func _tick_scrap(delta: float) -> void:
	if not scrapping or dead or held:
		return
	scrap_t -= delta
	if scrap_t > 0.0:
		return
	scrap_t = float(SCRAP_EVERY) * (0.5 if stage == 4 else 1.0) * Sim.between(0.85, 1.15)
	var area := room.grow(-48.0) if room.has_area() else Rect2(global_position - Vector2(300, 200), Vector2(600, 400))
	var at := Vector2.INF
	var ps := players()
	for tries in 12:
		var c := Vector2(Sim.between(area.position.x, area.end.x), Sim.between(area.position.y, area.end.y))
		if tries < 6 and not ps.is_empty() and Sim.chance() < 0.5:
			var p = ps[mini(int(Sim.between(0.0, float(ps.size()))), ps.size() - 1)]
			c = p.global_position + Vector2(Sim.between(-30.0, 30.0), Sim.between(-20.0, 30.0))
		if not area.has_point(c) or c.distance_to(global_position + _feet()) < 56.0:
			continue
		if nav != null and not nav.map.walkable(nav.tile_of(c).x, nav.tile_of(c).y):
			continue
		if not _on_floor(c):
			continue
		at = c
		break
	if at == Vector2.INF:
		return
	var d := CrownFx.Drop.new()
	d.by = self
	d.fall = float(SCRAP_FALL)
	d.damage = _hard(float(SCRAP_HURT))
	var lump := 1 + mini(int(Sim.between(0.0, 8.0)), 7)
	d.chunk = Art.texture("scrapyard/new/chunk_%d.png" % lump)
	d.turn = Art.texture("scrapyard/new/chunk_%d_turn.png" % lump)      # (the same lump turning as it falls, version 140)
	d.flip = Sim.chance() < 0.5
	d.seed_n = int(Sim.between(0.0, 100000.0))
	get_parent().add_child(d)
	d.global_position = at


# --- Being hit, and falling ----------------------------------------------------------------------

## He cannot fall before phase 4: a blow that would end him sooner leaves him a breath.
func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	if stage < 4 or mode in ["crown_on", "to_skull", "knee_down", "knee_up"]:
		dmg = minf(dmg, hp - 1.0)
		if dmg <= 0.0:
			return
	super._apply_damage(dmg, crit, num_color)


## Where his gold rings come to rest when he falls now (world): the red fall's last frame says where they lie from his
## feet (the book's "rings", version 124: crown.gd leaves the Twice thread there). Never off the open floor: a spot in
## a wall or on the dais is brought back towards him. His feet, for a fall without the rings.
func rings_at() -> Vector2:
	var feet := global_position + _feet()
	var r = _strip("crown_off").get("rings") if form == "r" else null
	if not (r is Array and (r as Array).size() == 2):
		return feet
	var at := feet + Vector2(float(r[0]), float(r[1])) * art_px()
	for k in 8:
		# (The rings lie ON that spot: the box asked about is their own, from the spot up, so a fall with his feet
		# against the room's bottom wall still leaves them beside him.)
		if _on_floor(at - Vector2(0, 4), Vector2(10, 3.5)):
			return at
		at = at.lerp(feet, 0.25)
	return feet


## ... and how long after his fall begins they lie still.
func rings_after() -> float:
	return _len("crown_off") if form == "r" else 0.0


func _die() -> void:
	dead = true
	drop_all()
	if skull_bare:
		skull_changed.emit(false)
	var s: Dictionary = _strip("crown_off") if form == "r" else _strip("defeat")
	var tex := Art.texture(str(s.get("file", "")))
	if tex != null:
		var fall := SpriteOnce.new()
		fall.texture = tex
		fall.frames = int(s["frames"])
		fall.ms = s.get("ms", [])
		fall.fps = float(fall.frames) / _len("crown_off" if form == "r" else "defeat")     # (with `ms`, fps gives the strip's whole length)
		fall.hold = 1.2
		fall.size = art_px() / Art.PIXEL
		fall.origin = Vector2(float(s["origin"][0]), float(s["origin"][1]))
		fall.feet = _feet()
		fall.add_to_group("unlit")
		get_parent().add_child(fall)
		fall.global_position = global_position
	Sfx.play(self, "anvil", -6.0, 0.5)
	died.emit(self)
	queue_free()


# --- His pictures --------------------------------------------------------------------------------

func _move_now() -> Array:             # [move, seconds into it, loops, over how long it is spread (0: its own times)]
	match mode:
		"idle":
			return ["walk" if velocity.length() > 8.0 else "idle", mode_age, true, 0.0]
		"rest":
			return ["idle", mode_age, true, 0.0]
		"spin":
			return ["spin", mode_age, true, 0.0]
		"dizzy":
			return ["dizzy", mode_age, false, mode_len]
		"knee_down":
			return ["defeat", mode_age, false, mode_len]
		"knee_up":
			return ["defeat", mode_len - mode_age, false, mode_len / 0.6]
		"to_skull":
			return ["walk", mode_age, true, 0.0]
		"grab_windup", "spin_windup", "pound_windup", "grab_lunge", "grab_throw", "pound", "roar", "war_cry", "crown_on":
			return [mode, mode_age, false, mode_len]
		"smash_windup":
			return ["pound_windup", mode_age, false, mode_len]
		"smash":
			return ["pound", mode_age, false, mode_len]
	return ["idle", mode_age, true, 0.0]


## He is always drawn: his room is small and his moves reach far.
func far_off() -> bool:
	return false


func _sprite() -> Dictionary:
	var m := _move_now()
	var move := str(m[0])
	var s := _strip(move)
	if s.is_empty():
		return {}
	var tex := Art.texture(str(s["file"]))
	if tex == null:
		return {}
	var ms: Array = s.get("ms", [])
	var n := int(s["frames"])
	var total := 0.0
	for v in ms:
		total += float(v)
	var t := float(m[1])
	if float(m[3]) > 0.0 and total > 0.0:
		t = t * (total / 1000.0) / float(m[3])
	var frame := 0
	if move == "spin":
		var from := int(s.get("loop_from", 1))
		var k := int(t / 0.08)
		frame = k if k < from else from + (k - from) % maxi(n - from, 1)
	elif move == "pound_windup" and slams != 0:
		frame = clampi(n - 3 + int(float(m[1]) / maxf(mode_len, 0.01) * 3.0), 0, n - 1)     # (a later slam: only the lift's end)
	else:
		frame = Art.frame_at(ms, maxf(t, 0.0), bool(m[2]))
	return {"tex": tex, "glow": null, "frames": n, "frame": frame, "origin": Vector2(float(s["origin"][0]), float(s["origin"][1])), "flip": false,
		"anim": move, "shown": move}


func _draw() -> void:
	if mode == "spin" and not dead:
		_draw_wind("wind_back")
	super._draw()
	if mode == "spin" and not dead:
		_draw_wind("wind_front")


func _draw_wind(name: String) -> void:
	var s: Dictionary = book.get("strips", {}).get(name, {})
	var tex := Art.texture(str(s.get("file", "")))
	if tex == null:
		return
	var n := int(s["frames"])
	Art.draw_strip(self, tex, n, int(mode_age / 0.08) % n, _feet(), Vector2(float(s["origin"][0]), float(s["origin"][1])), false, Color.WHITE, art_px())


# --- Players behind him show through him -----------------------------------------------------------

const THROUGH_GHOST := 0.9             # how strongly a player behind him shows through his body
const GHOST_EDGE := Color("#fff1d6")   # the pale edge round that shape

var _through: Node2D                   # his body again, as a mask only (nothing of it is drawn)
var _through_ghosts: Node2D            # players behind him, inside the mask
static var _ghost_mat: ShaderMaterial = null


func _see_through() -> void:
	if _through != null:
		return
	_through = Node2D.new()
	_through.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_through.z_index = 1                   # over everything on the floor's level, him included
	_through.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	add_child(_through)
	_through.draw.connect(_draw_body_mask)
	_through_ghosts = Node2D.new()
	_through_ghosts.material = _ghost_material()
	_through.add_child(_through_ghosts)
	_through_ghosts.draw.connect(_draw_ghosts)


static func _ghost_material() -> ShaderMaterial:
	if _ghost_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nrender_mode unshaded;\nvarying vec4 tint;\nvoid vertex() { tint = COLOR; }\nvoid fragment() { COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a); }\n"
		_ghost_mat = ShaderMaterial.new()
		_ghost_mat.shader = sh
	return _ghost_mat


func _draw_body_mask() -> void:
	var sp := _sprite()
	if sp.is_empty():
		return
	Art.draw_strip(_through, sp["tex"], sp["frames"], sp["frame"], _feet(), sp["origin"], sp["flip"], Color.WHITE, art_px())


## The box his picture fills right now (world).
func body_box() -> Rect2:
	var sp := _sprite()
	if sp.is_empty():
		return Rect2(global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var tex: Texture2D = sp["tex"]
	var size := Vector2(float(tex.get_width()) / float(maxi(int(sp["frames"]), 1)), float(tex.get_height()))
	var o: Vector2 = sp["origin"]
	return Rect2(global_position + _feet() - o * art_px(), size * art_px())


func behind_him() -> Array:
	var out: Array = []
	var box := body_box()
	for p in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(p) or not p.visible or p.global_position.y >= global_position.y or str(p.carried) != "":
			continue
		if box.intersects(Rect2(p.global_position + Vector2(-16.0, -50.0), Vector2(32.0, 56.0))):
			out.append(p)
	return out


func _draw_ghosts() -> void:
	for p in behind_him():
		var col: Color = Art.PLAYER_COLORS[int(p.index) % Art.PLAYER_COLORS.size()]
		col.a = THROUGH_GHOST
		var off: Vector2 = p.global_position - global_position
		var b: Dictionary = p._body_now()
		if b.is_empty():
			_through_ghosts.draw_circle(off, 15.0, col)
			continue
		for edge in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			_through_ghosts.draw_set_transform(off + (b["at"] as Vector2) + edge * Art.PIXEL, float(b["angle"]), b["scale"])
			p._draw_body_on(_through_ghosts, b, GHOST_EDGE)
		_through_ghosts.draw_set_transform(off + (b["at"] as Vector2), float(b["angle"]), b["scale"])
		p._draw_body_on(_through_ghosts, b, col)
		_through_ghosts.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
