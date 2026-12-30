extends RefCounted
## The Mender's perks, as Darren settled them on 23 and 24 December (perks.gd has every word). levels.gd owns one of
## these: finisher() may knock a Spark out, tick() moves the Sparks, lets somebody take them, and keeps the Hearth;
## player.gd says when a rune goes off (rune_off()), what ground it covers (rune_over()) and that it hit something
## (rune_hit()). Every number is in the lab ("Role trees", Mender).
##
## THE SPARK is the tree's middle: a small heal that lies on the ground. Banked Warmth, Drift, Bolster and Flare are
## each something more that a Spark does, and it is always the Mender it came from (`by`) whose perks count, whoever
## takes it.
##
## Whoever forgets a perk, or whose perk is asleep, has nothing left of it, and nobody else has either: tick() wipes it.
##
## MENDING RUNES. A rune that covers ground heals the friends who stand in it, by the rune's own measure (player.gd
## hands over a "is this spot in it?"). One that covers none (NO_GROUND: a shield, a chain, a ghost) heals the friends
## who stand close to the Mender when it goes off. Alone, it is the Mender who is healed, when a rune of theirs hits.
##
## Claude's: how close is close (RING); that a shield from Banked Warmth stays until it is used up; the Hearth's reach;
## how far and how fast a Spark drifts; Flare's reach, shove and damage (half a blow); that alone Mending Runes waits
## its 10 s too; that a friend who needs no healing does not start that wait; and that only somebody who gets
## something from a Spark takes it.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const FEET := 14.0
const PICK := 30.0                  # this near a Spark you take it
const PALE := Color("#7fe0c0")      # the Spark's verdigris, for the number it heals
const WARD := Color("#c6cfd5")      # a banked shield's silver, as on the health bar (ui/shield_piece.gd)
const WARM := Color("#e8b070")      # the Hearth's light
const NO_GROUND := ["hook", "bulwark", "weak_point", "ghostwield", "spectre", "ricochet", "chain", "momentum",
	"stagger", "overflow", "pierce", "steady_aim"]

static var SPARK_EVERY := 12.0      # Kindle: one Spark every so long, at most ...
static var SPARK_HEAL := 0.03       # ... which heals this share of your health ...
static var SPARK_LIFE := 5.0        # ... and lies there this long
static var BANK := 0.03             # Banked Warmth: a Spark taken at full health is a shield of this share ...
static var BANK_MOST := 0.09        # ... and all of them together never more than this
static var CALM := 8.0              # Hearth: this long out of the fight ...
static var STILL := 2.0             # ... and standing still this long lights it ...
static var HEARTH_REACH := 80.0     # ... this far round you (a tile is 32) ...
static var HEARTH_HEAL := 0.01      # ... healing everybody in it this share a second ...
static var GLOW_TIME := 60.0        # ... who goes on healing for this long after ...
static var GLOW_HEAL := 0.002       # ... this share a second
static var DRIFT_REACH := 260.0     # Drift: a Spark floats to somebody hurt this near ...
static var DRIFT_SPEED := 70.0      # ... this fast ...
static var DRIFT_LIFE := 2.0        # ... and lasts so many times as long
static var BOLSTER := 0.05          # Bolster: whoever takes one does this much more ...
static var BOLSTER_TIME := 6.0      # ... for this long
static var FLARE_REACH := 70.0      # Flare: a Spark that is taken hurts everything this near ...
static var FLARE_SHARE := 0.5       # ... by this share of a blow of the Mender's ...
static var FLARE_SHOVE := 260.0     # ... and shoves it this hard
static var MEND := 0.04             # Mending Runes: a friend caught in one heals this share ...
static var MEND_ALONE := 0.02       # ... or, alone, you do when it hits ...
static var MEND_EVERY := 10.0       # ... each of them once in this long
static var RING := 160.0            # "close": as the Warden's

var roles                           # levels.gd
var sparks: Array = []              # [{at: Vector2, left: float, by: int}]
var wait: Array = []                # per player: seconds until their finisher can knock out another
var shield: Array = []              # per player: health their banked shield still holds ...
var shield_by: Array = []           # ... and whose Spark it was
var strong: Array = []              # per player: seconds of a Bolster left ...
var strong_by: Array = []
var glow: Array = []                # per player: seconds they go on healing after a Hearth ...
var glow_by: Array = []
var still: Array = []               # per player: how long they have stood still ...
var stood: Array = []               # ... and where
var lit: Array = []                 # per player: is their Hearth lit?
var mended: Array = []              # per player: {who: seconds until this Mender's runes heal them again}
var takes: Array = []               # looks only: [{at, t}] a Spark going as it is taken
var warmth: Array = []              # looks only: per player, how far their Hearth's light has come up (0 to 1) ...
var warm_at: Array = []             # ... and where it lies


func _init(levels) -> void:
	roles = levels


func add_player() -> void:
	wait.append(0.0)
	shield.append(0.0)
	shield_by.append(-1)
	strong.append(0.0)
	strong_by.append(-1)
	glow.append(0.0)
	glow_by.append(-1)
	still.append(0.0)
	stood.append(Vector2.INF)
	lit.append(false)
	mended.append({})
	warmth.append(0.0)
	warm_at.append(Vector2.ZERO)


# --- Kindle -----------------------------------------------------------------------------------

## Player i's finisher has hit these: a Spark falls out of the first of them, on the side away from whoever struck it
## (where there is ground to lie on).
func finisher(i: int, p, hits: Array) -> void:
	if not roles.has(i, "kindle") or float(wait[i]) > 0.0:
		return
	for e in hits:
		if not is_instance_valid(e):
			continue
		var away: Vector2 = e.global_position - p.global_position
		var at: Vector2 = e.global_position + (away.normalized() * 28.0 if away.length() > 1.0 else Vector2.ZERO)
		if roles.map != null and not roles.map.walkable(int(floorf(at.x / TILE)), int(floorf(at.y / TILE))):
			at = e.global_position
		sparks.append({"at": at, "left": SPARK_LIFE * (DRIFT_LIFE if roles.has(i, "drift") else 1.0), "by": i})
		wait[i] = SPARK_EVERY
		Sfx.play(roles.game, "pickup", -14.0, 1.6)
		return


## Would player k get anything from a Spark of player `by`'s?
func _wants(k: int, by: int) -> bool:
	var p = roles.players[k]
	if not is_instance_valid(p) or p.is_down:
		return false
	return p.hp < p.max_hp or (roles.has(by, "banked_warmth") and float(shield[k]) < p.max_hp * BANK_MOST - 0.01)


func _take(k: int, s: Dictionary) -> void:
	var p = roles.players[k]
	var by := int(s["by"])
	if p.hp < p.max_hp:
		var heal: float = p.max_hp * clampf(SPARK_HEAL, 0.0, 1.0)
		p.hp = minf(p.hp + heal, p.max_hp)
		p._word_up("+%d" % maxi(roundi(heal), 1), PALE)
	else:
		shield[k] = minf(float(shield[k]) + p.max_hp * BANK, p.max_hp * BANK_MOST)
		shield_by[k] = by
		p._word_up("+%d SHIELD" % maxi(roundi(p.max_hp * BANK), 1), WARD)
	Sfx.play(roles.game, "pickup", -9.0, 1.9)
	if roles.has(by, "bolster"):
		strong[k] = BOLSTER_TIME
		strong_by[k] = by
		roles.worked(by, "bolster")
	if roles.has(by, "flare"):
		_flare(by, s["at"])
	takes.append({"at": s["at"], "t": 0.0})
	sparks.erase(s)


func _flare(by: int, at: Vector2) -> void:
	var m = roles.players[by]
	if not is_instance_valid(m) or roles.game == null:
		return
	for e in roles.game.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var gap: Vector2 = e.global_position - at
		if gap.length() > FLARE_REACH + float(e.radius):
			continue
		UniqueFx.Bits.hurt(m, e, float(m.weapon.get("damage", 8.0)) * FLARE_SHARE, gap.normalized() if gap.length() > 1.0 else Vector2.UP, FLARE_SHOVE, 0.12, PALE)
	var ring := RuneFx.new()
	ring.kind = "pulse"
	ring.size = FLARE_REACH / 140.0
	ring.color = PALE
	ring.life = 0.3
	m._fx_root().add_child(ring)
	ring.global_position = at
	Sfx.play(roles.game, "cleave", -12.0, 1.5)


# --- Banked Warmth, Bolster -------------------------------------------------------------------

## What a banked shield leaves of a hit on player k.
func through(k: int, amount: float) -> float:
	var held := minf(float(shield[k]), amount)
	shield[k] = float(shield[k]) - held
	return amount - held


## How much more player k's hits do for a Spark they took (Bolster).
func more(k: int) -> float:
	return BOLSTER if float(strong[k]) > 0.0 else 0.0


# --- Mending Runes ----------------------------------------------------------------------------

func _mends(i: int) -> bool:
	return i >= 0 and roles.has(i, "mending_runes")


## A rune of player i's has gone off. If it covers no ground, the friends who stand close are healed.
func rune_off(i: int, p, id: String) -> void:
	if _mends(i) and id in NO_GROUND:
		rune_over(i, p, func(q): return q.global_position.distance_to(p.global_position) <= RING)


## A rune of player i's covers some ground now. `inside`: is this player standing in it?
func rune_over(i: int, p, inside: Callable) -> void:
	if not _mends(i):
		return
	for k in roles.players.size():
		var q = roles.players[k]
		if k != i and is_instance_valid(q) and not q.is_down and q.hp < q.max_hp and not mended[i].has(k) and inside.call(q):
			_mend(i, k, MEND)


## A rune of player i's has hit an enemy: alone, that heals them.
func rune_hit(i: int, p) -> void:
	if _mends(i) and roles.players.size() == 1 and not p.is_down and p.hp < p.max_hp and not mended[i].has(i):
		_mend(i, i, MEND_ALONE)


func _mend(i: int, k: int, share: float) -> void:
	var q = roles.players[k]
	mended[i][k] = MEND_EVERY
	q.hp = minf(q.hp + q.max_hp * share, q.max_hp)
	q._word_up("+%d" % maxi(roundi(q.max_hp * share), 1), PALE)
	roles.worked(i, "mending_runes")
	Sfx.play(roles.game, "pickup", -11.0, 1.7)


# --- Once a tick ------------------------------------------------------------------------------

func tick(delta: float) -> void:
	for i in wait.size():
		wait[i] = maxf(float(wait[i]) - delta, 0.0)
		strong[i] = maxf(float(strong[i]) - delta, 0.0)
		if float(strong[i]) > 0.0 and not roles.has(int(strong_by[i]), "bolster"):
			strong[i] = 0.0
		if float(shield[i]) > 0.0 and (not roles.has(int(shield_by[i]), "banked_warmth") or not is_instance_valid(roles.players[i]) or roles.players[i].is_down):
			shield[i] = 0.0
		for k in (mended[i] as Dictionary).keys():
			mended[i][k] = float(mended[i][k]) - delta
			if float(mended[i][k]) <= 0.0:
				mended[i].erase(k)
	_hearths(delta)
	for s in sparks.duplicate():
		_spark(s, delta)


## One Spark's tick: it goes out, floats on, or is taken by the nearest who gets something from it.
func _spark(s: Dictionary, delta: float) -> void:
	var by := int(s["by"])
	s["left"] = float(s["left"]) - delta
	if float(s["left"]) <= 0.0 or not roles.has(by, "kindle"):
		sparks.erase(s)
		return
	if roles.has(by, "drift"):
		var worst := -1
		for k in roles.players.size():
			var p = roles.players[k]
			if not is_instance_valid(p) or p.is_down or p.hp >= p.max_hp or p.global_position.distance_to(s["at"]) > DRIFT_REACH:
				continue
			if worst < 0 or p.hp / p.max_hp < roles.players[worst].hp / roles.players[worst].max_hp:
				worst = k
		if worst >= 0:
			s["at"] = (s["at"] as Vector2).move_toward(roles.players[worst].global_position, DRIFT_SPEED * delta)
	elif float(s["left"]) > SPARK_LIFE:
		s["left"] = SPARK_LIFE      # (a Drift forgotten: no longer than any other)
	var best := -1
	var best_d := PICK
	for k in roles.players.size():
		if not _wants(k, by):
			continue
		var d: float = roles.players[k].global_position.distance_to(s["at"])
		if d < best_d or (best < 0 and d <= best_d):
			best = k
			best_d = d
	if best >= 0:
		_take(best, s)


## The Hearths: a Mender out of the fight who stands still lights one where they stand; it goes out as they walk off or
## the fight finds them.
func _hearths(delta: float) -> void:
	for i in still.size():
		var p = roles.players[i]
		lit[i] = false
		if not is_instance_valid(p):
			continue
		if p.is_down or p.global_position.distance_to(stood[i]) > 1.0:
			still[i] = 0.0
			stood[i] = p.global_position
		else:
			still[i] = float(still[i]) + delta
		if not roles.has(i, "hearth") or p.gear == null or float(p.gear.kits[i].calm) < CALM or float(still[i]) < STILL:
			continue
		lit[i] = true
		for k in roles.players.size():
			var q = roles.players[k]
			if is_instance_valid(q) and not q.is_down and q.global_position.distance_to(p.global_position) <= HEARTH_REACH:
				glow[k] = GLOW_TIME + delta
				glow_by[k] = i
	for k in glow.size():
		glow[k] = maxf(float(glow[k]) - delta, 0.0)
		var q = roles.players[k]
		if not is_instance_valid(q) or q.is_down or not roles.has(int(glow_by[k]), "hearth"):
			glow[k] = 0.0
		if float(glow[k]) <= 0.0:
			continue
		# (Warmed this tick: the circle's own healing; otherwise what they carry away from it.)
		q.hp = minf(q.hp + q.max_hp * (HEARTH_HEAL if float(glow[k]) >= GLOW_TIME - 0.001 else GLOW_HEAL) * delta, q.max_hp)


# --- Looks --------------------------------------------------------------------------------------

func looks(delta: float) -> void:
	for s in takes:
		s["t"] = float(s["t"]) + delta
	takes = takes.filter(func(s): return float(s["t"]) < 4.0 / 12.0)
	for i in warmth.size():
		if lit[i]:
			warm_at[i] = stood[i]
		warmth[i] = move_toward(float(warmth[i]), 1.0 if lit[i] else 0.0, delta / 0.7)


## On the ground, under everybody.
func draw_under(ci: Node2D, clock: float) -> void:
	# The Hearth (a stand-in): warm light that fades out to nothing, and embers round its rim.
	for i in warmth.size():
		var k := float(warmth[i])
		if k <= 0.0:
			continue
		var mid: Vector2 = warm_at[i] + Vector2(0, FEET)
		var half := Vector2(HEARTH_REACH, HEARTH_REACH * 0.62) * 1.25
		ci.draw_texture_rect(Art.light_texture(), Rect2(mid - half, half * 2.0), false, Color(WARM, (0.42 + 0.04 * sin(clock * 2.1)) * k))
		for n in 26:
			var a := TAU * float(n) / 26.0 + 0.12 * sin(float(n) * 2.4)
			var beat := 0.7 + 0.3 * sin(clock * 1.7 + float(n) * 1.9)
			var at := ((mid + Vector2(cos(a) * HEARTH_REACH, sin(a) * HEARTH_REACH * 0.62)) / UNIT).floor()
			ci.draw_rect(Rect2(at * UNIT, Vector2(UNIT * (2.0 if n % 3 == 0 else 1.0), UNIT * (2.0 if n % 4 == 0 else 1.0))), Color(WARM.lightened(0.35), 0.95 * beat * k))
	# The Sparks: a green square cross (the Memory mote is an amber diamond), hatched in its last two seconds.
	var o := ItemArt.origin("spark")
	for n in sparks.size():
		var s: Dictionary = sparks[n]
		var at := ((s["at"] as Vector2) / UNIT).floor()
		if ItemArt.draw(ci, "spark_fade" if float(s["left"]) < 2.0 else "spark", (at - o) * UNIT, UNIT, Color.WHITE, int(clock * 6.0) + n) == Vector2.ZERO:
			ci.draw_rect(Rect2((at + Vector2(-1, -9)) * UNIT, Vector2(2, 8) * UNIT), PALE)
			ci.draw_rect(Rect2((at + Vector2(-4, -6)) * UNIT, Vector2(8, 2) * UNIT), PALE)
	for s in takes:
		ItemArt.draw(ci, "spark_take", ((((s["at"] as Vector2) / UNIT).floor()) - o) * UNIT, UNIT, Color.WHITE, clampi(int(float(s["t"]) * 12.0), 0, 3))


## What two computers must agree on.
func state() -> Array:
	return [wait.map(_snap), sparks.map(func(s): return [(s["at"] as Vector2).round(), _snap(s["left"]), s["by"]]), shield.map(_snap),
		shield_by.duplicate(), strong.map(_snap), strong_by.duplicate(), glow.map(_snap), glow_by.duplicate(), lit.duplicate(),
		mended.map(func(d): return d.size())]


static func _snap(t) -> float:
	return snappedf(float(t), 0.01)
