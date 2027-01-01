extends "res://scripts/foes/wyrm_part.gd"
## The Shale Wyrm (the Bible, "Shale Wyrm and the Deep Quarry"): the optional boss under the Old Quarry. This is its
## head, which has the health, chooses the moves and leads; wyrm_part.gd is every ring behind it.
##
## HOW IT MOVES: the head lays a way behind it as it goes (`way`: places on the floor with a height, STEP apart, below 0
## under the floor) and every ring follows along that way, GAP behind the one before. So one rule does it all: the weave
## in and out of the floor, the burst straight up and over, and rearing up out of a hole and back down it (it goes back
## along its own way). Whatever shows over the floor can be hit; what is under it cannot.
##
## Its moves, always in this order (no phases, the Bible): the weave, the breach, the weave, the acid. THE ART IS A
## STAND-IN (wyrm_art.gd).
##
## SINCE 29 DECEMBER (Darren: "shale wyrm has to deal damage with all its body parts that hit you but head does most. and
## it speeds up the lower health it gets. the acid pools it fires into the air and they land on each player with small
## delay", and "all red marks gone"): every ring that runs into somebody hurts (`_touch`), `haste` is how much quicker it
## is for the health it has lost, its acid goes up out of sight and comes down on each player one gob after another
## (wyrm_fx.gd `Blob`), and what is coming is told by the floor cracking and by a shadow that grows.

const Part := preload("res://scripts/foes/wyrm_part.gd")
const WyrmFx := preload("res://scripts/foes/wyrm_fx.gd")
const Rumble := preload("res://scripts/rumble.gd")

# --- Numbers (the lab's) ---
static var HP := 1350.0             # (750 until version 158, 1200 until 165)
static var HP_MORE := 0.7            # more for each player past the first, as Rattlecrown has
# (Before what they wear and the player's own HURT_SHARE. Up in version 165, after an AI player won 3 of 3 in copper and in
# bronze: its head from 0.40 and the breach from 0.42. In whole bronze a breach takes 30% of your health and its head a
# bit less, as the Bible has it; in whole tin about a third. No blow of it may take over half in whole tin or over a third
# in bronze: highlands_deep.gd. Older numbers: 0.55 and 0.58 in 158, when armour took off more.)
static var TOUCH := 0.535            # what its head does to whoever it runs into, of their whole health (0.52 until 30 Dec 2026: three bites in whole tin left you on 1 health)
static var BODY_TOUCH := 0.26        # ... what a ring of its body does ...
static var TAIL_TOUCH := 0.18        # ... and its tail
static var QUICKER := 0.5            # how much faster it is with no health left, growing evenly from none at full health
static var WARN_QUICKER := 0.5       # its warnings shorten by only this share of that, so a fast Wyrm stays fair (30 Dec 2026)
static var BREACH := 0.54            # what bursting up under somebody does
static var WEAVE_SPEED := 185.0
static var WEAVE_HOPS := 3.0         # times it comes up in one weave
static var FOLLOW := 1.3             # seconds it follows under somebody before the floor cracks
static var CRACK_TIME := 1.0         # from the first crack to the burst: the time to get out
static var SPIT_TELL := 0.75         # it rears up, mouth open
static var SPIT_OPEN := 1.3          # it hangs there after spitting: the time to hit it
static var BLOBS := 4.0              # how many gobs come down on each player ...
static var BLOB_EVERY := 0.45        # ... so many seconds one after the other
static var BLOB_FALL := 0.8          # from a gob's shadow on the floor until it lands: the time to step out of it
static var BLOB_HURT := 8.0          # (5.8 until 29 December, when it came in a fan about one player)
static var POOL_LIFE := 6.0
static var POOL_HURT := 1.8          # each half second in it
static var MORE_RINGS := 0.35        # one blow over several rings: the first counts whole, each other one this much

const STEP := 4.0
const GAP := 30.0                    # from the middle of one ring to the next
const BODY := ["body_0", "body_0", "body_1", "body_1", "body_1", "body_2", "body_2", "body_3"]     # eight rings
const DEEP := -60.0                  # where it goes when it is quite gone
const UNDER_SPEED := 340.0
const HOP := 250.0                   # one time up, along the floor
const HOP_HIGH := 24.0
const DIVE := 130.0                  # and under again
const DIVE_DEEP := 30.0
const BURST_SPEED := 430.0
const BURST_HIGH := 120.0
const BURST_SPAN := 175.0
const BURST_REACH := 46.0
const RISE_SPEED := 330.0
const REAR_HIGH := 150.0            # how high it holds its head to spit
const TOUCHES := 34.0                # its head hurts who is this near it; a ring, its own width and BODY_MORE
const BODY_MORE := 8.0
const ORDER := ["weave", "breach", "weave", "spit"]

signal broke_out(at: Vector2)
signal fell(at: Vector2)

# --- Where it fights (the Deep Quarry sets these; anywhere else it is a round of ROOM about where it was put) ---
const ROOM := 270.0
var home := Vector2.INF
var room := ROOM
var floor_at := Callable()           # (place) -> is there floor there? Its acid comes as far as there is, out of its round too

var way: Array = []                  # Vector3: x and y on the floor, z up
var gone := 0.0                      # how far along the way the head is
var parts: Array = []
var mode := "under"
var mode_t := 0.0
var step := -1                       # which move of ORDER
var hops := 0
var heading := Vector2.RIGHT
var goal := 0.0
var _back := 0.0                     # where along the way it sinks back to after the acid
var spot := Vector2.ZERO
var marks: Array = []
var mouth := 0.0                     # the acid gathering in its mouth, 0 to 1
var falling := -1.0
var asleep := false                  # it waits under the floor (until somebody walks in)
var _sunk := -1.0                    # it is being taken back under: how far (go_under)
var _was_up := false
var _dust := 0.0
var _holes: Array = []
var _blows := {}                     # who -> {t, on}: the blow that is landing now
var _clock := 0.0
var _rubble := 0


func _setup() -> void:
	super._setup()
	look = "head"
	whole = self
	radius = 20.0
	show_bar = true              # (the Deep Quarry shows it at the top of the screen instead)
	_stats()


func _stats() -> void:
	max_hp = HP * (1.0 + HP_MORE * float(maxi(players().size() - 1, 0) if is_inside_tree() else 0))


func _ready() -> void:
	var at := global_position
	super._ready()
	add_to_group("foes")
	if home == Vector2.INF:
		home = at
	way = [Vector3(at.x, at.y, DEEP)]
	_put_parts.call_deferred()


func _put_parts() -> void:
	if not is_inside_tree():
		return
	for k in BODY.size() + 1:
		var p = Part.new()
		p.whole = self
		p.look = BODY[k] if k < BODY.size() else "tail"
		get_parent().add_child(p)
		p.radius = 17.0 if k < 5 else (14.0 if k < BODY.size() else 11.0)
		p.max_hp = max_hp
		p.hp = hp
		parts.append(p)
	_place_all()


func _exit_tree() -> void:
	for p in parts + marks + _holes:
		if is_instance_valid(p):
			p.queue_free()


func lab_changed() -> void:
	super.lab_changed()
	_tell_parts()


# --- Being hit ------------------------------------------------------------------------------------------------

func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	hurt_at(self, dmg, crit, num_color)


## What landed on one of its rings (or the head) comes off the one health. A blow that catches several rings at once
## counts whole on the first and MORE_RINGS of it on each other: a wide swing is worth more, but not eight times more.
func hurt_at(part, dmg: float, crit: bool, num_color: Color) -> void:
	if dead:
		return
	var who = part.last_hit_by
	if is_instance_valid(who):
		last_hit_by = who
	var key: int = who.get_instance_id() if is_instance_valid(who) else 0
	var b: Dictionary = _blows.get(key, {})
	if b.is_empty() or _clock - float(b["t"]) > 0.1:
		_blows[key] = {"t": _clock, "on": part}
	elif b["on"] != part:
		dmg *= MORE_RINGS
	threat.hurt(self, minf(dmg, hp))
	hp -= dmg
	var n := DamageNumber.new()
	n.text = str(maxi(roundi(dmg), 1)) + ("!" if crit else "")
	n.color = num_color
	n.crit = crit
	get_parent().add_child(n)
	n.global_position = part.global_position + Vector2(randf_range(-8, 8), -part.z * WyrmArt.LIFT - 22.0)
	if hp <= 0.0:
		_die()
	else:
		_tell_parts()


func _tell_parts() -> void:
	for p in parts:
		if is_instance_valid(p):
			p.max_hp = max_hp
			p.hp = hp


func apply_burn(damage_per_tick: float, duration: float) -> void:
	burn_damage = maxf(burn_damage if burn_time > 0.0 else 0.0, damage_per_tick)
	burn_time = maxf(burn_time, duration)
	burn_by = Threat.dealer


## (Its `immune` only says that its head is out of reach just now: the fire on it goes under the ground with it.)
func _fire_reaches() -> bool:
	return true


# --- Its way ----------------------------------------------------------------------------------------------------

## Adds to the way: from its end through each of these places, a point every STEP.
func _lay(places: Array) -> void:
	for q: Vector3 in places:
		var from: Vector3 = way.back()
		var far := from.distance_to(q)
		var n := int(far / STEP)
		for k in n:
			way.append(from.move_toward(q, STEP * float(k + 1)))


func _end() -> float:
	return float(way.size() - 1) * STEP


func _at(d: float) -> Vector3:
	if d <= 0.0:
		return way[0]
	var i := d / STEP
	var k := mini(int(i), way.size() - 1)
	return (way[k] as Vector3).lerp(way[mini(k + 1, way.size() - 1)], i - float(k))


## The way behind the tail is forgotten.
func _forget() -> void:
	var keep := GAP * float(BODY.size() + 3)
	var extra := int((gone - keep) / STEP) - 200
	if extra > 0:
		way = way.slice(extra)
		gone -= float(extra) * STEP
		goal -= float(extra) * STEP
		_back -= float(extra) * STEP


func _place_all() -> void:
	_place_one(self, gone)
	for k in parts.size():
		if is_instance_valid(parts[k]):
			_place_one(parts[k], gone - GAP * float(k + 1))


func _place_one(p, d: float) -> void:
	if d < 0.0:
		p.place(p.foot, DEEP, p.dir, 0.0)
		return
	var at := _at(d)
	var a := _at(d - 11.0)
	var b := _at(d + 11.0)
	var run := Vector2(b.x - a.x, b.y - a.y)
	var climb := rad_to_deg(atan2(b.z - a.z, run.length()))
	if p == self and mode in ["rise", "tell", "open"] and at.z > REAR_HIGH * 0.8:
		climb = 38.0 if run.y > run.length() * 0.35 else 0.0       # (its face to them, not its crest)
	# (Going back down its own way it still looks the way it came up.)
	p.place(Vector2(at.x, at.y), at.z, run.normalized() if run.length() > 1.0 else p.dir, climb)


## (Its round is all it goes for: threat.gd.)
func may_go_for(p) -> bool:
	return inside(p.global_position)


func inside(at: Vector2, share := 1.0) -> bool:
	return at.distance_to(home) <= room * share


func _kept_in(at: Vector2, share := 0.86) -> Vector2:
	return home + (at - home).limit_length(room * share)


# --- What it does -------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock += delta
	if falling >= 0.0:
		_fall_apart(delta)
		return
	if _sunk >= 0.0:
		_sink_away(delta)
		return
	super._physics_process(delta)
	challenge_left = maxf(challenge_left - delta, 0.0)
	_update_burn(delta)
	if dead or held or asleep or parts.is_empty():
		return
	target = threat.choose(self, delta)
	if challenge_left > 0.0 and is_instance_valid(challenged_by) and not challenged_by.is_down:
		target = challenged_by
	mode_t += delta
	_act(delta)
	_place_all()
	_break_floor(delta)
	_touch()
	_forget()


func _do(m: String) -> void:
	mode = m
	mode_t = 0.0


## How much quicker it is than at full health: everything it does, and every warning it gives, by that much.
func haste() -> float:
	return 1.0 + float(QUICKER) * (1.0 - clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0))


## How much shorter its warnings are than at full health (the crack, rearing up to spit, a gob's shadow): only
## WARN_QUICKER of `haste`, so that it moves quicker as it weakens but there is still time to get out.
func warned() -> float:
	return 1.0 + (haste() - 1.0) * float(WARN_QUICKER)


func _go(speed_now: float, delta: float) -> bool:
	gone = minf(gone + speed_now * haste() * delta, goal)
	return gone >= goal - 0.01


## (Its weave over the ground is its walk: an Achilles Heel slows that. The burst, the spit and its way under do not.)
func walk_share() -> float:
	return 1.0 - heel_much if heel_left > 0.0 else 1.0


func _act(delta: float) -> void:
	match mode:
		"under":
			# Down and out of sight. A breath, then the next move.
			threat.move_done()
			if mode_t > 0.5 and target != null:
				step = (step + 1) % ORDER.size()
				# (With more than one player its spit goes for the back line, and every third move for another: threat.gd.)
				var to = threat.big_move(self, ORDER[step] == "spit", room * 2.0)
				threat.move_begun()
				if to != null and challenge_left <= 0.0:
					target = to
				_begin(ORDER[step])
		"to_weave":
			if _go(UNDER_SPEED, delta):
				hops = int(WEAVE_HOPS)
				_do("weave")
				_hop()
		"weave":
			if _go(WEAVE_SPEED * walk_share(), delta):
				hops -= 1
				if hops > 0:
					_hop()
				else:
					_dive_off()
		"off":
			if _go(WEAVE_SPEED * walk_share(), delta):
				_do("under")
		"follow":
			_follow(delta)
		"crack":
			if mode_t >= CRACK_TIME / warned():
				_burst()
		"burst":
			if _go(BURST_SPEED, delta):
				_do("under")
		"to_spit":
			if _go(UNDER_SPEED, delta):
				_rear()
		"rise":
			if _go(RISE_SPEED, delta):
				look = "roar"
				_do("tell")
		"tell":
			mouth = clampf(mode_t * warned() / SPIT_TELL, 0.0, 1.0)
			if mode_t >= SPIT_TELL / warned():
				_spit()
				_do("open")
		"open":
			mouth = 0.0
			look = "roar" if mode_t < 0.35 else "head"
			if mode_t >= SPIT_OPEN:
				_do("sink")
		"sink":
			gone -= RISE_SPEED * haste() * delta
			if gone <= goal:
				gone = goal
				way = way.slice(0, int(gone / STEP) + 1)
				gone = _end()
				goal = gone
				_do("under")


func _begin(move: String) -> void:
	var here := Vector2(way.back().x, way.back().y)
	match move:
		"weave":
			# It comes up at the far side of whoever it is after and winds through them.
			var out: Vector2 = here - target.global_position
			var from := _kept_in(target.global_position + (out.normalized() if out.length() > 1.0 else Vector2.LEFT) * 230.0, 0.8)
			heading = (target.global_position - from).normalized().rotated(0.7 if (step / 2) % 2 == 0 else -0.7)
			_lay([Vector3(from.x, from.y, DEEP)])
			goal = _end()
			_do("to_weave")
		"breach":
			_do("follow")
		"spit":
			var off: Vector2 = here - target.global_position
			var at := Vector2.ZERO
			# (Beside or above somebody rather than below: its mouth is seen.)
			for turn in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
				at = target.global_position + (off.normalized() if off.length() > 1.0 else Vector2.UP).rotated(turn) * 165.0
				if inside(at, 0.8) and at.y < target.global_position.y + 60.0:
					break
			at = _kept_in(at, 0.8)
			spot = at
			_lay([Vector3(at.x, at.y, DEEP)])
			goal = _end()
			_do("to_spit")


## Up, along and down again, winding: it turns towards whoever it is after, swinging from side to side.
func _hop() -> void:
	var at := Vector2(way.back().x, way.back().y)
	var out: Array = []
	var bend := 1.0 if hops % 2 == 0 else -1.0
	var n := int((DIVE + HOP) / 8.0)
	var first: float = (way.back() as Vector3).z
	for k in n:
		var d := float(k + 1) * 8.0
		var want: Vector2 = (target.global_position - at) if target != null else home - at
		if not inside(at, 0.78):
			want = home - at
		var turn := heading.angle_to(want.normalized()) + bend * sin(d / (DIVE + HOP) * TAU) * 1.0
		heading = heading.rotated(clampf(turn, -1.0, 1.0) * (0.17 if d < DIVE else 0.085))
		at += heading * 8.0
		var up := 0.0
		if d < DIVE:
			var u := d / DIVE
			up = maxf(-DIVE_DEEP * (1.0 - pow(2.0 * u - 1.0, 2.0)), lerpf(first, 0.0, u) if first < -DIVE_DEEP else -DIVE_DEEP)
			if first < -DIVE_DEEP:
				up = lerpf(first, 0.0, u * u)
		else:
			var u := (d - DIVE) / HOP
			up = HOP_HIGH * (1.0 - pow(2.0 * u - 1.0, 4.0))
		out.append(Vector3(at.x, at.y, up))
	_lay(out)
	goal = _end()


## The weave is over: down until the tail is gone.
func _dive_off() -> void:
	var at := Vector2(way.back().x, way.back().y)
	var out: Array = []
	for k in 12:
		var to := at + heading * 10.0
		if not inside(to, 0.9):
			heading = heading.rotated(0.3)
			to = at + heading * 10.0
		at = to
		out.append(Vector3(at.x, at.y, DEEP * (1.0 - pow(1.0 - float(k + 1) / 12.0, 2.0))))
	_lay(out)
	# (and on, down there, for as long as it is: the whole of it goes under)
	_lay([Vector3(home.x, home.y, DEEP)])
	goal = _end()
	_do("off")


## Under somebody, wherever they go; then the floor cracks where they stand.
func _follow(delta: float) -> void:
	if target == null:
		return
	var at := Vector2(way.back().x, way.back().y)
	var to := _kept_in(target.global_position + Vector2(0, 8), 0.92)
	var next := at.move_toward(to, UNDER_SPEED * haste() * delta)
	_lay_loose(Vector3(next.x, next.y, DEEP))
	gone = _end()
	goal = gone
	_rumble(delta, next, 1.0)
	if mode_t >= FOLLOW / haste() and next.distance_to(to) < 14.0:
		spot = next
		var c := WyrmFx.Crack.new()
		c.time = CRACK_TIME / warned()
		_put(c, spot)
		var m := WyrmFx.Mark.new()
		m.reach = BURST_REACH
		m.time = CRACK_TIME / warned()
		_put(m, spot)
		marks = [c, m]
		Sfx.play(self, "rumble", -4.0, 1.15)
		for p in players():
			p.shake = maxf(p.shake, 4.0)
		_do("crack")
	elif mode_t >= FOLLOW * 3.0:
		mode_t = FOLLOW       # (it has all the time in the world; but it stays with them)


## (A piece shorter than STEP waits until it adds up.)
func _lay_loose(q: Vector3) -> void:
	if (way.back() as Vector3).distance_to(q) >= STEP:
		_lay([q])


func _put(n: Node2D, at: Vector2) -> void:
	get_parent().add_child(n)
	n.global_position = at


func _burst() -> void:
	var away: Vector2 = home - spot
	# It arches over sideways more than away from the camera: its whole length is seen.
	var d := Vector2(signf(away.x) if absf(away.x) > 4.0 else 1.0, clampf(away.y / maxf(room, 1.0), -0.5, 0.5)).normalized()
	heading = d
	way.append(Vector3(spot.x, spot.y, DEEP))
	var out: Array = []
	for k in 40:
		var u := float(k + 1) / 40.0
		var at := spot + d * BURST_SPAN * u
		out.append(Vector3(at.x, at.y, DEEP + (BURST_HIGH - DEEP) * 4.0 * u * (1.0 - u)))
	_lay(out)
	_lay([Vector3(home.x, home.y, DEEP)])
	goal = _end()
	_do("burst")
	Sounds.say(self, "wyrm_burst")
	Rumble.near(spot, "wyrm")
	UniqueFx.Bits.chips(get_parent(), spot, 16, true)
	for p in players():
		p.shake = maxf(p.shake, 8.0)
		if (p.global_position + Vector2(0, 8)).distance_to(spot) < BURST_REACH and p.can_be_hit(self):
			p.take_damage(float(p.max_hp) * BREACH, spot, self)
	broke_out.emit(spot)


func _rear() -> void:
	var to: Vector2 = (target.global_position - spot) if target != null else home - spot
	heading = to.normalized() if to.length() > 1.0 else Vector2.DOWN
	_back = _end()
	var out: Array = []
	for k in 24:
		var u := float(k + 1) / 24.0
		# Straight up out of the hole, then the neck bends over towards them.
		var lean := pow(maxf(u - 0.45, 0.0) / 0.55, 1.6) * 74.0
		var up := DEEP + (REAR_HIGH - DEEP) * sin(minf(u * 1.12, 1.0) * PI * 0.5) - 14.0 * maxf(u - 0.86, 0.0) / 0.14
		out.append(Vector3(spot.x + heading.x * lean, spot.y + heading.y * lean, up))
	_lay(out)
	goal = _end()
	_do("rise")
	Sounds.say(self, "wyrm_roar")


## Where a gob meant for `to` comes down: there, or as near as there is floor on the way.
func _wet(from: Vector2, to: Vector2) -> Vector2:
	if not floor_at.is_valid():
		return _kept_in(to, 0.97)
	var at := to
	while at.distance_to(from) > 40.0 and not (floor_at.call(at) and floor_at.call(at + Vector2(0, -20)) and floor_at.call(at + Vector2(16, 0)) and floor_at.call(at - Vector2(16, 0))):
		at = at.move_toward(from, 10.0)
	return at


## Its acid goes straight up out of sight, and comes down on everybody in the fight, one gob after another: each where
## that player stands when its shadow shows, so whoever keeps moving is missed.
func _spit() -> void:
	Sounds.say(self, "wyrm_spit")
	var of: Array = players().filter(func(p): return is_instance_valid(p) and not p.is_down)
	for i in of.size():
		for k in int(BLOBS):
			var b := WyrmFx.Blob.new()
			b.by = self
			b.whose = of[i]
			b.from = foot + dir * 20.0
			b.up = z + 4.0
			b.wait = 0.5 + (float(k) * float(BLOB_EVERY) + 0.12 * float(i)) / haste()
			b.fall = float(BLOB_FALL) / warned()
			b.slant = float(k - 1) * 10.0
			b.damage = BLOB_HURT
			b.pool = {"life": POOL_LIFE, "damage": POOL_HURT}
			get_parent().add_child(b)
	goal = _back


## Every piece of it hurts whoever it runs into, while it moves low enough to: the head the most, then a ring, then its
## tail. (Reared up to spit it stands still, and its neck is there to be hit.)
func _touch() -> void:
	if not mode in ["to_weave", "weave", "burst", "off", "under", "rise", "to_spit", "follow"]:
		return
	for p in players():
		var feet: Vector2 = p.global_position + Vector2(0, 8)
		var by := _runs_into(feet)
		if by != null and p.can_be_hit(self):
			p.take_damage(float(p.max_hp) * (float(TOUCH) if by == self else (float(TAIL_TOUCH) if by.look == "tail" else float(BODY_TOUCH))), by.foot, self)


## Which piece of it is on that place: the head if it is, else the nearest ring, or null.
func _runs_into(feet: Vector2) -> Part:
	if z >= 2.0 and z <= 52.0 and feet.distance_to(foot) < TOUCHES:
		return self
	var best: Part = null
	var near := INF
	for q in parts:
		if not is_instance_valid(q) or q.z < 2.0 or q.z > 40.0:
			continue
		var d := feet.distance_to(q.foot)
		if d < float(q.radius) + BODY_MORE and d < near:
			near = d
			best = q
	return best


## Holes where the head goes through the floor, open while anything of it is in them; dust over it while it goes just
## under.
func _break_floor(delta: float) -> void:
	var up := z > -8.0
	if up != _was_up:
		_was_up = up
		var at := foot + (dir * (8.0 if up else -4.0) if absf(slope) < 60.0 else Vector2.ZERO)
		var old := _holes.filter(func(h): return is_instance_valid(h) and h.left > 0.0 and h.global_position.distance_to(at) < 30.0)
		if old.is_empty():
			var h := WyrmFx.Hole.new()
			_put(h, at)
			_holes.append(h)
		UniqueFx.Bits.chips(get_parent(), foot, 9, true)
		Sfx.play(self, "slam", -11.0, 1.1)
		for p in players():
			p.shake = maxf(p.shake, 2.5)
	for h in _holes.duplicate():
		if not is_instance_valid(h):
			_holes.erase(h)
			continue
		for p in [self] + parts:
			if is_instance_valid(p) and p.z > -45.0 and p.z < 34.0 and p.foot.distance_to(h.global_position) < 40.0:
				h.used()
				break
	if not up and z > -45.0 and mode in ["weave", "off"]:
		_rumble(delta, foot, 0.7)


func _rumble(delta: float, at: Vector2, much: float) -> void:
	_dust -= delta
	if _dust > 0.0:
		return
	_dust = 0.09
	UniqueFx.Bits.chips(get_parent(), at + Vector2(randf_range(-14, 14), randf_range(-8, 8)), 2, randf() < 0.6 * much)
	if mode == "follow" and int(mode_t / 0.09) % 5 == 0:
		for p in players():
			p.shake = maxf(p.shake, 1.6)


# --- Left alone ---------------------------------------------------------------------------------------------------

## Nobody is left to fight: wherever it is it goes straight down through the floor, and then it is gone, its marks at
## once and its acid with it (deep_quarry.gd brings another, whole, when somebody comes back).
func go_under() -> void:
	if dead or _sunk >= 0.0:
		return
	_sunk = 0.0
	mouth = 0.0
	look = "head"
	_clear()
	for p in [self] + parts:
		if is_instance_valid(p):
			p.remove_from_group("enemies")
	remove_from_group("foes")
	Sounds.say(self, "wyrm_dive")


func _sink_away(delta: float) -> void:
	_sunk += delta
	var gone_all := true
	for p in [self] + parts:
		if not is_instance_valid(p):
			continue
		p.place(p.foot, p.z - (60.0 + 260.0 * _sunk) * delta, p.dir, p.slope)
		p.show_up(p.shown, false)
		gone_all = gone_all and not p.shown
	if gone_all and _sunk > 0.5:
		queue_free()


## Its warnings go, and its acid dries up.
func _clear() -> void:
	for m in marks:
		if is_instance_valid(m):
			m.queue_free()
	marks = []
	for q in get_tree().get_nodes_in_group("acid_pools") + get_tree().get_nodes_in_group("acid_gobs"):
		if q.by == self:
			q.dry()


# --- Its end ------------------------------------------------------------------------------------------------------

## It drops to the floor and comes apart, head first, ring by ring.
func _die() -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	falling = 0.0
	mouth = 0.0
	look = "roar"
	_clear()
	for p in [self] + parts:
		if is_instance_valid(p):
			p.dead = true
			p.immune = true
			p.remove_from_group("enemies")
	remove_from_group("foes")
	Sounds.say(self, "wyrm_die")
	died.emit(self)


func _fall_apart(delta: float) -> void:
	falling += delta
	var all: Array = [self] + parts
	for k in all.size():
		var p = all[k]
		if not is_instance_valid(p) or not p.visible:
			continue
		p.flash = maxf(p.flash - delta, 0.0)
		if p.z > WyrmArt.LIES:
			p.z = maxf(p.z - (90.0 + falling * 420.0) * delta, WyrmArt.LIES)
			p.slope = move_toward(p.slope, 0.0, 160.0 * delta)
		if falling > 0.75 + float(k) * 0.11:
			p.visible = false
			p.shown = false
			if p.z > -8.0:
				var r := WyrmFx.Rubble.new()
				r.look = k
				_put(r, p.foot)
				Sfx.play(p, "slam", -14.0, 1.2 + 0.05 * float(k))
	if falling > 0.75 + float(all.size()) * 0.11 + 0.4:
		fell.emit(foot)
		queue_free()


# --- Drawing ------------------------------------------------------------------------------------------------------

func _draw() -> void:
	super._draw()
	if shown and mouth > 0.05:
		var at := foot - global_position + Vector2(0, -z * WyrmArt.LIFT) + dir * Vector2(24, 17)
		WyrmArt.bit(self, "blob_%d" % (int(anim_time * 10.0) % 4), at + Vector2(0, 4), Color.WHITE, 0.4 + 0.7 * mouth)


## Online: what must be the same on both computers, on top of what every enemy tells (asked by deep_quarry.gd): where
## it is in its moves, and the acid it has left.
func net_state() -> Array:
	var out: Array = [foot, z, gone, mode, mode_t, step, hops, hp, asleep]
	for q in get_tree().get_nodes_in_group("acid_pools"):
		out.append_array([q.global_position, q.wide, q.t, q.life])
	for q in get_tree().get_nodes_in_group("acid_gobs"):
		out.append_array([q.to, q.t])
	return out
