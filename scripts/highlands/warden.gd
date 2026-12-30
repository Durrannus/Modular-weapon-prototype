extends RefCounted
## The Warden's perks, as Darren settled them on 23 and 24 December (perks.gd has every word). levels.gd owns one of
## these and passes on what it is told: a finisher that hit (finisher()), a dodge that runs into something (shoulder()),
## a hit on a player (softened(), guarded(), struck(), unmoved(), unbroken()). Every number is in the lab ("Role trees",
## Warden).
##
## THE TAUNT is the tree's middle. A Challenge's finisher and a Shoulder Charge's dodge both start it, and it is ONE
## taunt with one wait: every enemy that finisher or that dodge hits turns on the Warden, and once the last of them is
## done with it (the time is up, or it is dead) the Warden can taunt nothing for TAUNT_REST. The wait is the Warden's
## own, not each enemy's (Darren, 23 December). Tempered hangs on its beginning, Rally on its end.
##
## Whoever forgets a perk, or whose perk is asleep, has nothing left of it, and nobody else has either: tick() wipes it.
##
## Claude's: the reach of "close" (RING, the ring that is drawn); that the wait counts from the taunt's end (told to
## Darren); that a Warden who is down starts no Rally; Shoulder Charge's shove and how long the small ones lie flat.

const Threat := preload("res://scripts/foes/threat.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const UNIT := Art.PIXEL
const FEET := 14.0
const BRONZE := Color("#d08a3c")
## Everything the Warden draws in the world, the big ring and the mark over a taunted enemy (enemy.gd): never the player's
## own colour, which is a red for player 1. Red on the ground means danger, and nothing else.
static var PALE := BRONZE.lightened(0.2)
const RING_SHOWS := 0.35            # looks only: how strongly the ring lies there all the time ...
const RING_RESTS := 0.18            # ... and while it only stands for an Unbroken that rests
const PULSE := 0.7                  # looks only: how long a Rally takes to spread

static var RING := 160.0            # "close": about three body lengths (a body is 27 art px, 54 here)
static var TAUNT_TIME := 5.0        # an enemy turns on the Warden for this long ...
static var TAUNT_BOSS := 3.0        # ... a boss for this long ...
static var TAUNT_REST := 20.0       # ... and then the Warden can taunt nothing for this long
static var TAUNT_SOFTEN := 0.25     # its hits on them do this much less meanwhile
static var GUARD_BELOW := 0.2       # Bodyguard: a friend below this share of their health ...
static var GUARD_SHARE := 0.25      # ... has this much of each hit taken for them
static var PAYBACK_EVERY := 3       # Payback: every so many hits from the same enemy, up close ...
static var PAYBACK_SHARE := 0.17    # ... it takes this share of your defence (0.5 until version 173, when defence came in thirds)
static var SHOVE := 320.0           # Shoulder Charge: how hard a dodge shoves (Claude's) ...
static var FLAT := 0.6              # ... and how long a small enemy lies flat, stunned (Claude's)
static var RALLY_TIME := 5.0        # Rally: this long after a taunt ...
static var RALLY_LESS := 0.1        # ... everyone close takes this much less
static var UNBROKEN_TIME := 2.0     # Unbroken: 1 health and untouchable this long ...
static var UNBROKEN_EVERY := 120.0  # ... once every this long

var roles                           # levels.gd
var taunted: Array = []             # per player: the enemies their taunt is on (empty: none going on)
var taunt_key: Array = []           # and the finisher or the dodge it came from: the rest of that one still joins in
var rest: Array = []                # per player: seconds until they can taunt again
var hits: Array = []                # per player: {an enemy's instance id: how often it has hit them since Payback}
var rallied: Array = []             # per player: seconds of a Rally left on them ...
var rally_by: Array = []            # ... and whose it is
var unbroken_wait: Array = []       # per player: seconds until their Unbroken can save somebody again

var pulses: Array = []              # looks only: [{who, t}] a Rally spreading from its Warden's feet


func _init(levels) -> void:
	roles = levels


func add_player() -> void:
	taunted.append([])
	taunt_key.append(null)
	rest.append(0.0)
	hits.append({})
	rallied.append(0.0)
	rally_by.append(-1)
	unbroken_wait.append(0.0)


# --- The taunt ------------------------------------------------------------------------------

## Player i's finisher or dodge (`key` says which one) has hit these: they turn on them, if the taunt is ready, or if
## this is the very one it began with.
func taunt(i: int, p, list: Array, key) -> void:
	var going: bool = not (taunted[i] as Array).is_empty()
	if p.is_down or (taunt_key[i] != key if going else float(rest[i]) > 0.0):
		return
	var fresh: Array = []
	for e in list:
		if not is_instance_valid(e) or e.dead or not e.has_method("challenge"):
			continue
		e = body(e)
		if e.challenge(p, TAUNT_BOSS if e.is_boss() else TAUNT_TIME, false) and not (taunted[i] as Array).has(e):
			taunted[i].append(e)
			fresh.append(e)
	if fresh.is_empty():
		return
	# One word for the lot, over the first of them (the ring over each head shows who).
	fresh[0]._word("CHALLENGED" if fresh.size() == 1 else "CHALLENGED ×%d" % fresh.size(), Color("#e8e4bc"))
	if not going:
		taunt_key[i] = key
		if roles.has(i, "tempered"):
			p.dodge_full()
			roles.worked(i, "tempered")


## Can player i taunt now?
func ready(i: int) -> bool:
	return (taunted[i] as Array).is_empty() and float(rest[i]) <= 0.0


## The whole of an enemy that is hit in parts (the Shale Wyrm).
static func body(e):
	var whole = e.get("whole")
	return whole if whole != null and is_instance_valid(whole) else e


func _watch(i: int, p) -> void:
	if (taunted[i] as Array).is_empty():
		return
	var may: bool = roles.has(i, "challenge") or roles.has(i, "shoulder_charge")
	taunted[i] = taunted[i].filter(func(e):
		if not is_instance_valid(e) or e.dead or float(e.challenge_left) <= 0.0 or e.challenged_by != p:
			return false
		if not may:
			e.challenge_left = 0.0
		return may)
	if not (taunted[i] as Array).is_empty():
		return
	# It is over.
	taunt_key[i] = null
	rest[i] = TAUNT_REST
	if roles.has(i, "rally") and not p.is_down:
		_rally(i, p)


func _rally(i: int, p) -> void:
	for k in rallied.size():
		var q = roles.players[k]
		if is_instance_valid(q) and not q.is_down and _close(p, q):
			rallied[k] = RALLY_TIME
			rally_by[k] = i
	pulses.append({"who": p, "t": 0.0})
	p._word_up("RALLY", BRONZE)
	Sfx.play(roles.game, "anvil", -10.0, 1.2)


func _close(p, q) -> bool:
	return p == q or p.global_position.distance_to(q.global_position) <= RING


## Shoulder Charge: player i is dodging. Each enemy the dodge runs into is shoved back (once a dodge) and taunted if the
## taunt is ready; a small one is knocked flat for a moment, which is a stun like any other.
func shoulder(i: int, p) -> void:
	if not roles.has(i, "shoulder_charge") or roles.game == null:
		return
	for e in roles.game.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.kind == "dummy" or p.shouldered.has(e.get_instance_id()):
			continue
		if e.global_position.distance_to(p.global_position) > float(e.radius) + 16.0 + 8.0:
			continue
		p.shouldered[e.get_instance_id()] = true
		e.knock = (p.dodge_dir as Vector2) * SHOVE * float(e.knock_resist)
		taunt(i, p, [e], ["dodge", p.dodge_started])
		if small(e):
			e.stun_time = maxf(float(e.stun_time), FLAT)
		Sfx.play(roles.game, "thud", -8.0, 1.2)


## A small enemy, for Shoulder Charge: no elite, no boss, no bigger than a hound.
static func small(e) -> bool:
	return not e.is_boss() and e.get("elite") != true and float(e.radius) <= 12.0


# --- A hit on a player ----------------------------------------------------------------------

## What a hit of this enemy's on player k comes to: less from one they have taunted, less with a Rally.
func softened(k: int, p, amount: float, by) -> float:
	if by != null and is_instance_valid(by) and "challenged_by" in by and by.challenged_by == p and float(by.challenge_left) > 0.0:
		amount *= 1.0 - clampf(TAUNT_SOFTEN, 0.0, 1.0)
	if float(rallied[k]) > 0.0:
		amount *= 1.0 - clampf(RALLY_LESS, 0.0, 1.0)
	return amount


## Bodyguard: what of this hit reaches player p, who is below GUARD_BELOW of their health, when a Warden (not p) stands
## close. The rest lands on the nearest one. Alone, or back above it, or out of reach, nothing changes.
func guarded(p, amount: float) -> float:
	if roles.players.size() < 2 or amount <= 0.0 or float(p.hp) >= float(p.max_hp) * GUARD_BELOW:
		return amount
	var best = null
	for w in roles.players:
		if w == p or not is_instance_valid(w) or w.is_down or not roles.has_p(w, "bodyguard") or not _close(w, p):
			continue
		if best == null or w.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
			best = w
	if best == null:
		return amount
	var share := amount * clampf(GUARD_SHARE, 0.0, 1.0)
	best.take_share(share)
	roles.worked_p(best, "bodyguard")
	return amount - share


## Player k was hit by this enemy and it hurt. Payback: every third time the same one does it up close (`afar`: it was
## a stone or anything else that flies), it takes half of what they wear in defence.
func struck(k: int, p, by, afar: bool) -> void:
	if not roles.has(k, "payback") or afar or by == null or not is_instance_valid(by) or by.get("dead") == true or not by.has_method("take_hit"):
		return
	by = body(by)
	var id: int = by.get_instance_id()
	var n := int((hits[k] as Dictionary).get(id, 0)) + 1
	if n < PAYBACK_EVERY:
		hits[k][id] = n
		return
	hits[k].erase(id)
	var gear = p.gear
	var dmg: float = float(gear.defence(k)) * PAYBACK_SHARE if gear != null else 0.0
	if dmg <= 0.0:
		return
	Threat.dealer = p
	by.last_hit_by = p
	by.flash = 0.1
	by._apply_damage(dmg, false, BRONZE)      # (what it gave back is not a blow: no shield stops it, and it never crits)
	p._word_up("PAYBACK", BRONZE)
	roles.worked(k, "payback")
	Sfx.play(roles.game, "anvil", -9.0, 0.8)


## Is player p in the middle of a move that Unmoved keeps going: a swing, a held rune, a Snipe's draw or a Leap?
func unmoved(p) -> bool:
	return roles.has_p(p, "unmoved") and (int(p.current_step) >= 0 or int(p.hold_button) >= 0 or p._drawing_rune() or not (p.leap_landing as Dictionary).is_empty())


## Unbroken: a blow is about to knock player i down. If they have it ready, or a friend close by has, it does not: they
## are left on 1 health and untouchable for UNBROKEN_TIME, and that Unbroken rests UNBROKEN_EVERY.
func unbroken(i: int, p) -> bool:
	var who := -1
	if roles.has(i, "unbroken") and float(unbroken_wait[i]) <= 0.0:
		who = i
	else:
		for k in roles.players.size():
			var w = roles.players[k]
			if k != i and is_instance_valid(w) and not w.is_down and roles.has(k, "unbroken") and float(unbroken_wait[k]) <= 0.0 and _close(w, p):
				who = k
				break
	if who < 0:
		return false
	unbroken_wait[who] = float(UNBROKEN_EVERY)
	p.invuln = maxf(float(p.invuln), UNBROKEN_TIME)
	p._word_up("UNBROKEN", BRONZE)
	roles.worked(who, "unbroken")
	Sfx.play(roles.game, "anvil", -4.0, 0.8)
	return true


# --- Once a tick ----------------------------------------------------------------------------

func tick(delta: float) -> void:
	for s in pulses:
		s["t"] = float(s["t"]) + delta
	pulses = pulses.filter(func(s): return float(s["t"]) < PULSE)
	for i in rest.size():
		rest[i] = maxf(float(rest[i]) - delta, 0.0)
		unbroken_wait[i] = maxf(float(unbroken_wait[i]) - delta, 0.0)
		rallied[i] = maxf(float(rallied[i]) - delta, 0.0)
		if float(rallied[i]) > 0.0 and not roles.has(int(rally_by[i]), "rally"):
			rallied[i] = 0.0
		if is_instance_valid(roles.players[i]):
			_watch(i, roles.players[i])
		if (hits[i] as Dictionary).is_empty():
			continue
		if not roles.has(i, "payback"):
			hits[i] = {}
			continue
		for id in (hits[i] as Dictionary).keys():
			var e = instance_from_id(id)      # (the count lasts as long as the fight with it does)
			if e == null or not is_instance_valid(e) or e.dead or (e.has_method("fighting") and not e.fighting()):
				hits[i].erase(id)


## Does player i's ring show (co-op, with a perk that works on whoever is close)?
func shows_ring(i: int) -> bool:
	return roles.players.size() > 1 and (roles.has(i, "bodyguard") or roles.has(i, "rally") or roles.has(i, "unbroken"))


## On the ground, under everybody: a faint ring round a Warden's feet in pale bronze, whoever it is, as far as "close"
## reaches (the Art builder's warden_ring: white and grey, tinted; its dark ink fades with it). Fainter still when all it
## stands for is an Unbroken that rests.
func draw_under(ci: Node2D, clock: float) -> void:
	# A Rally: a ring of short bronze strokes that spreads from the Warden's feet to the edge of "close" and fades (a
	# stand-in).
	for s in pulses:
		if not is_instance_valid(s["who"]):
			continue
		var k := clampf(float(s["t"]) / PULSE, 0.0, 1.0)
		var from: Vector2 = s["who"].global_position + Vector2(0, FEET)
		var reach := RING * lerpf(0.15, 1.0, 1.0 - pow(1.0 - k, 2.0))
		var tint := Color(PALE, 0.85 * minf(k * 6.0, 1.0) * (1.0 - k * k))
		for n in 64:
			var a := TAU * float(n) / 64.0
			var out := Vector2(cos(a), sin(a) * 0.62)
			for d in 3:
				ci.draw_rect(Rect2(((from + out * (reach - 5.0 * float(d))) / UNIT).floor() * UNIT, Vector2.ONE * UNIT), Color(tint, tint.a * (1.0 - 0.3 * float(d))))
	for i in roles.players.size():
		var w = roles.players[i]
		if not shows_ring(i) or not is_instance_valid(w) or w.is_down:
			continue
		var mid: Vector2 = ((w.global_position + Vector2(0, FEET)) / UNIT).floor()
		var resting: bool = float(unbroken_wait[i]) > 0.0 and not roles.has(i, "bodyguard") and not roles.has(i, "rally")
		var col := Color(PALE, RING_RESTS if resting else RING_SHOWS)
		if ItemArt.draw(ci, "warden_ring", (mid - ItemArt.origin("warden_ring")) * UNIT, UNIT, col) != Vector2.ZERO:
			continue
		# Without the picture: dashes, each with a dark edge, so the ring reads on pale sand and on dark floor alike.
		var edge := Color(0.06, 0.04, 0.09, col.a * 0.5)
		var r := RING / UNIT
		for k in 44:
			var a := TAU * float(k) / 44.0 + clock * 0.15
			var at := (mid + Vector2(cos(a), sin(a) * 0.62) * r).floor()      # (seen from above at the game's slant)
			ci.draw_rect(Rect2((at - Vector2(1, 1)) * UNIT, Vector2(UNIT * 6.0, UNIT * 3.0)), edge)
			ci.draw_rect(Rect2(at * UNIT, Vector2(UNIT * 4.0, UNIT)), col)


## What two computers must agree on.
func state() -> Array:
	return [taunted.map(func(l): return l.size()), rest.map(_snap), hits.map(func(d): return _sorted(d.values())),
		rallied.map(_snap), rally_by.duplicate(), unbroken_wait.map(_snap)]


static func _snap(t) -> float:
	return snappedf(float(t), 0.01)


static func _sorted(l: Array) -> Array:
	l.sort()
	return l
