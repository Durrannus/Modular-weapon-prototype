extends "res://scripts/foes/foe.gd"
## The Cliff Hound (version 43). The Game Bible: "lean grey wild dogs in packs that circle before lunging. They
## teach watching your sides", and (23 November) "a mix of pairs and packs of three or four".
##
## A hound runs up, then circles you at a few steps' distance, each going its own way round, and turning away from a
## packmate that comes too near round the ring (version 74), so a pack ends up on every side. One at a time (two, in a pack of four or more) a hound crouches, which is the warning, and lunges
## in a straight line. Hounds after the same player take turns: TURNS seconds from one's crouch to the next one's
## (version 156). A hit while it crouches or as it comes knocks it out of the lunge. After a lunge it stands
## a moment, open.
##
## The ELITE is the pack's white, scarred leader: tougher, bites harder, and it HOWLS to call more hounds in
## ("so take it down first"). A hit while it howls cuts the howl off.
##
## Since version 119 the wild hound is drawn as Darren's approved snow hound (it replaces the grey Cliff Hound) and the
## leader as the goblin-kept white hound with the red mane: see "Its pictures" below.

const Rest := preload("res://scripts/foes/pack.gd")

static var HP := 30.0  # (20 until 26 December 2026; Darren: "enemies are too easy")
static var SPEED := 130.0            # circling (you walk at 143; 150 before version 172, when you walked at 165)
static var RUN := 170.0              # running up to you (195 before version 172)
static var BITE := 9.0
static var CROUCH_TIME := 0.2        # the warning before the lunge (Darren's lab, version 57; was 0.5)
static var LUNGE_SPEED := 560.0
static var LUNGE_DIST := 200.0
static var RING := 118.0             # how far from you it circles
const SPREAD_SHARE := 0.6            # a pack spreads round you: a hound turns away from a packmate nearer than this share of
const SPREAD_MOST := 1.6             # an even share of the ring (radians), and never more than this (version 74)
static var REST_MIN := 1.0           # seconds between one hound's lunges, at least and at most (Darren's lab, version 57; was 1.6)
static var REST_MAX := 2.5  # Darren's lab, 24 Nov (version 57; was 3.2)
static var TURNS := 1.5               # hounds after the same player crouch at least this far apart (version 156; 0: as they like)
static var ELITE_HP := 75.0
static var ELITE_BITE := 13.0
static var HOWL_TIME := 1.1          # how long the howl takes (hit it to cut it off)
static var HOWL_EVERY := 13.0
static var HOWL_CALLS := 2           # hounds that answer one howl
static var HOWL_MOST := 3            # howls in one fight
const LOCK_TIME := 0.15              # the aim stops following you this long before it goes
const RECOVER_TIME := 0.65
const PACK_MOST := 5                 # a howl is not answered while this many hounds are already there

var side := 1.0                # which way round it circles
var ring_off := 0.0            # each hound keeps its own distance, a little nearer or farther
var rest := 1.0                # seconds until it may lunge again
var lunge_dir := Vector2.RIGHT
var lunge_left := 0.0
var struck := {}
var howl_in := 3.0             # the leader: seconds until its next howl
var _turned := 0.0


func _setup() -> void:
	kind = "hound"
	_stats()
	radius = 11.0
	contact_damage = 0.0
	knock_resist = 0.9 if not elite else 0.5
	color = Color("#8c8894") if not elite else Color("#e0e2d0")
	side = 1.0 if Sim.chance() < 0.5 else -1.0
	ring_off = Sim.between(-14.0, 18.0)
	rest = Sim.between(0.8, 2.2)
	howl_in = Sim.between(2.0, 3.0)
	add_to_group("hounds")


func _stats() -> void:
	max_hp = ELITE_HP if elite else own_hp(HP)
	speed = SPEED


## One hound in three goes for the back line (threat.gd), settled the first time it is asked.
var back := -1

func back_line() -> float:
	if Threat.HOUNDS_BACK < 1:
		return 0.0
	if back < 0:
		back = 1 if Threat.one_of_the_third(self) else 0
	return Threat.BACK_FAR if back == 1 else 0.0


func _bite() -> float:
	return ELITE_BITE if elite else BITE


## Hounds of this pack that are crouching or in the air right now.
func _lunging() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("hounds"):
		if is_instance_valid(e) and not e.dead and e.pack == pack and e.mode in ["crouch", "lunge"]:
			n += 1
	return n


## Rested, near enough, and not too many of its pack in the air already.
func _may_lunge() -> bool:
	return rest <= 0.0 and mode == "circle" and target != null and global_position.distance_to(target.global_position) < RING + ring_off + 60.0 \
		and _lunging() < (2 if _pack_hounds() >= 4 else 1)


## Whether it is this hound's turn: none has begun a lunge at its target for TURNS seconds, of this pack or another
## (kept on the player, each has their own), and no other one after them has waited longer. Nothing is drawn by lot.
func _my_turn() -> bool:
	if target.game_time < target.hounds_due:
		return false
	for e in get_tree().get_nodes_in_group("hounds"):
		if is_instance_valid(e) and e != self and not e.dead and e.get("target") == target and e.rest < rest and e._may_lunge():
			return false
	return true


func _pack_hounds() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("hounds"):
		if is_instance_valid(e) and not e.dead and e.pack == pack:
			n += 1
	return n


func _fight(delta: float) -> Vector2:
	var to_p: Vector2 = target.global_position - global_position
	var dist := to_p.length()
	_turned -= delta
	match mode:
		"idle":
			_set_mode("circle")
		"circle":
			rest -= delta
			if dist > 0.01:
				facing = to_p / dist
			if elite:
				howl_in -= delta
				if howl_in <= 0.0 and _may_howl():
					_set_mode("howl", HOWL_TIME)
					Sounds.foe(self, "howl")
					return Vector2.ZERO
			var ring := RING + ring_off
			if dist > ring + 90.0 or not sees(target.global_position):
				return _go(target.global_position, RUN, delta)
			if _may_lunge() and _my_turn():
				_set_mode("crouch", CROUCH_TIME)
				lunge_dir = facing
				target.hounds_due = target.game_time + float(TURNS)
				Sfx.play(self, "warn", -15.0, 0.7)
				return Vector2.ZERO
			# Round the ring: sideways, and in or out to keep the distance. Meeting a wall, it turns back the other way.
			if get_slide_collision_count() > 0 and _turned <= 0.0:
				side = -side
				_turned = 0.7
			# And away from the packmate nearest round the ring, while it is too near (version 74: two going opposite
			# ways met and then circled together, so a pack could end up all on one side of you).
			elif _turned <= 0.0:
				var d := _nearest_round()
				if absf(d) < minf(TAU / float(maxi(_pack_hounds(), 2)) * SPREAD_SHARE, SPREAD_MOST) and d != 0.0:
					side = signf(d)
			var out := clampf((dist - ring) / 40.0, -1.0, 1.0)
			var pace := speed
			# Just hit, it does not go back out to its ring, and edges round slowly (version 127, `pressed`).
			if pressed > 0.0:
				out = maxf(out, 0.0)
				pace *= PRESSED_PACE
			var v := facing.orthogonal() * side + facing * out
			# And not on top of another hound.
			for e in allies():
				var gap: Vector2 = global_position - e.global_position
				if gap.length() < 46.0 and gap.length() > 0.1:
					v += gap.normalized() * 0.6
			return v.normalized() * pace
		"crouch":
			if mode_t > LOCK_TIME and dist > 0.01:
				facing = to_p / dist
			lunge_dir = facing
			if mode_t <= 0.0:
				_set_mode("lunge")
				lunge_left = LUNGE_DIST
				struck.clear()
				Sfx.play(self, "dodge", -8.0, 0.8)
				Sounds.foe(self, "bite")
		"lunge":
			lunge_left -= LUNGE_SPEED * delta
			for p in players():
				if struck.has(p.get_instance_id()):
					continue
				if p.global_position.distance_to(global_position) < radius + 16.0 + 4.0 and p.can_be_hit(self):
					struck[p.get_instance_id()] = true
					p.take_damage(_bite(), global_position - lunge_dir * 20.0, self)
			if lunge_left <= 0.0 or (get_slide_collision_count() > 0 and lunge_left < LUNGE_DIST - 40.0):
				_recover(RECOVER_TIME)
				return Vector2.ZERO
			return lunge_dir * LUNGE_SPEED
		"recover":
			if mode_t <= 0.0:
				_set_mode("circle")
		"howl":
			if mode_t <= 0.0:
				_howl()
				_set_mode("circle")
	return Vector2.ZERO


## How far round the ring (radians, from its target's point of view) this hound is from the nearest packmate after the
## same player: above 0 when it is ahead of it going the way round that `side` 1 goes. 0 for none.
func _nearest_round() -> float:
	var me: float = (global_position - target.global_position).angle()
	var best := 0.0
	for e in allies():
		if not e.is_in_group("hounds") or e.get("target") != target or e.mode in ["crouch", "lunge"]:
			continue
		var d: float = angle_difference((e.global_position - target.global_position).angle(), me)
		if best == 0.0 or absf(d) < absf(best):
			best = d if d != 0.0 else 0.001
	return best


func _recover(time: float) -> void:
	_set_mode("recover", time)
	recover_len = time
	rest = Sim.between(REST_MIN, REST_MAX)


func _may_howl() -> bool:
	if pack != null and pack.howls >= HOWL_MOST:
		return false
	return _pack_hounds() < PACK_MOST


## The howl is done: hounds come running, from out of sight where the land allows.
func _howl() -> void:
	howl_in = HOWL_EVERY
	if pack != null:
		pack.howls += 1
	var game = get_tree().get_first_node_in_group("game")
	for i in HOWL_CALLS:
		if _pack_hounds() >= PACK_MOST:
			break
		if game != null and game.has_method("call_foe"):
			game.call_foe(self, "hound")


## A hit knocks it out of a crouch or a lunge, and cuts a howl off.
func _on_hit() -> void:
	if mode in ["crouch", "lunge"]:
		_recover(0.4)
	elif mode == "howl":
		_set_mode("circle")
		Sounds.hush("hound_howl")
		howl_in = 5.0


## Going about its day (version 79, foe.gd): a hound wanders about, sniffs at the ground (standing, as it has no
## picture of its own for that), and now and then lies down and sleeps.
func _doings() -> Dictionary:
	return {"stand": 1.0, "wander": 4.0, "sniff": 3.0, "sleep": 1.5, "mate": 0.5}


func _stand_down() -> void:
	super._stand_down()
	howl_in = Sim.between(2.0, 3.0)


# --- Its pictures (version 119) -----------------------------------------------------------------
# Darren's approved PixelLab hounds (the hounds art thread's hand-off, art/hounds-approved-v1/; tools/new_art/cut_hounds.py):
# the snow hound is the wild hound (Darren: it replaces the grey Cliff Hound), the white leader with the red mane its
# elite, and the war dog scrap_hound.gd. Each stands and walks in all eight facings and is seen from the front, the
# side and behind for the rest (the side mirrored for the left): the book's "views": "eight", the strips' endings in
# VIEW8 ("" is the side facing right). The facing it is drawn in is the way it runs while it runs, else the way it
# faces (so a hound circling you is seen running round you, and turns to face you as it crouches: Claude's), kept
# until it has turned VIEW_KEEP past the edge of that eighth so it does not flicker between two.
const VIEW8 := ["", "_se", "_s", "_sw", "_w", "_nw", "_n", "_ne"]   # by angle, east first, going round clockwise on the screen
const VIEW_KEEP := 0.15
const LAND_TIME := 0.2              # the attack's last frames (landing) play over the start of the recovery
var view8 := -1                     # which of VIEW8 it is drawn in (worked out each tick)
var recover_len := RECOVER_TIME     # how long this recovery is
var _life_len := 0.0                # how long what it is doing lasts, all told
var _woke := false                  # startled out of its sleep: it jumps up (its wake strip) instead
var _startle_len := 0.0


func _physics_process(delta: float) -> void:
	if view8 < 0:
		_look8()
	super._physics_process(delta)
	_look8()


func _look8() -> void:
	var run: Vector2 = velocity - knock      # (never the way a blow knocks it)
	var v: Vector2 = run if run.length() > 15.0 and mode not in ["crouch", "howl"] else facing
	if v.length() < 0.01:
		return
	var a := v.angle()
	if view8 >= 0 and absf(angle_difference(a, float(view8) * PI / 4.0)) < PI / 8.0 + VIEW_KEEP:
		return
	view8 = posmod(roundi(a / (PI / 4.0)), 8)


func _eight(info: Dictionary) -> bool:
	return info.get("views", "") == "eight"


func _shown(anim: String, info: Dictionary) -> Array:
	if not _eight(info):
		return super._shown(anim, info)
	if view8 < 0:
		_look8()
	var o: Array = info["origin_feet"]
	var at := Vector2(o[0], o[1])
	var sfx: String = VIEW8[maxi(view8, 0)]
	if sfx != "" and (info.get("strips", {}) as Dictionary).has(anim + sfx):
		return [anim + sfx, false, at]
	return [anim, view8 in [3, 4, 5], at]


func _flip(anim: String) -> bool:
	if not _eight(_art_info()):
		return super._flip(anim)
	return view8 in [3, 4, 5]


## Its back is away from the way it is drawn facing (what Flank asks).
func drawn_back() -> Vector2:
	if not _eight(_art_info()) or view8 < 0:
		return super.drawn_back()
	return -Vector2.from_angle(float(view8) * PI / 4.0)


func _length(anim: String) -> float:
	var s: Dictionary = _art_info().get("strips", {}).get(anim, {})
	return float(s.get("frames", 1)) / maxf(float(s.get("fps", 10.0)), 0.01)


func _set_life(what: String, time: float) -> void:
	super._set_life(what, time)
	_life_len = time


func noticed(was_hit: bool) -> void:
	var was := life
	super.noticed(was_hit)
	_woke = was == "sleep" and startled > 0.0
	_startle_len = startled


## Asleep it lies down first, sleeps, and gets up again at the end; startled out of its sleep it jumps up.
func _life_anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	if startled > 0.0 and _woke and strips.has("wake"):
		return _fit("wake", 1.0 - startled / maxf(_startle_len, 0.01))
	if life == "sleep" and strips.has("liedown") and pack != null and not fighting() and velocity.length() <= 15.0:
		var down := _length("liedown")
		var up := _length("wake")
		var gone := _life_len - life_t
		if gone < down:
			return ["liedown", gone, false]
		if life_t < up:
			return ["wake", up - life_t, false]
		return ["sleep", gone - down, true]
	return super._life_anim()


## The attack is drawn as one clip, cut into the crouch, the lunge and the landing (cut_hounds.py), each played over
## the game's own time for it (foe.gd `_fit`); the howl over the howl's time.
func _anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	var hit_strip: Dictionary = strips.get("hit", {})
	if mode != "lunge" and not hit_strip.is_empty() and hit_anim < float(hit_strip["frames"]) / float(hit_strip["fps"]):
		return ["hit", hit_anim, false]
	var doing := _life_anim()
	if not doing.is_empty():
		return doing
	match mode:
		"crouch":
			return _fit("crouch", 1.0 - mode_t / maxf(CROUCH_TIME, 0.01))
		"lunge":
			return _fit("lunge", 1.0 - lunge_left / maxf(LUNGE_DIST, 0.01))
		"recover":
			var gone := recover_len - mode_t
			if gone < LAND_TIME and strips.has("land"):
				return _fit("land", gone / LAND_TIME)
		"howl":
			return _fit("howl", 1.0 - mode_t / maxf(HOWL_TIME, 0.01))
	if velocity.length() > 15.0:
		return ["move", anim_time, true]
	return ["idle", anim_time, true]
