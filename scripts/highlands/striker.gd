extends RefCounted
## The Striker's perks, as Darren settled them on 23 December (perks.gd has every word). levels.gd owns one of these and
## passes on what it is told: player.gd's own hits (chance(), more(), worth(), landed()), a finisher that hit
## (finisher()), a dodge that went through an attack (dodged()).
##
## The rules that hold for all of them: only your OWN hits count (a swing, an arrow, a bolt; never a rune's, never a
## ghost's), with any weapon; what they add to your damage goes into levels.gd's more(), a fifth at most together with
## the other trees' (Execution alone is apart). Every number is in the lab ("Role trees", Striker).
##
## Whoever forgets a perk, or whose perk is asleep, has nothing left of it: tick() wipes it.
##
## Claude's: where Darren gave no number (marked so below); that the arrow which hit counts as still in the quiver; that
## Execution can finish anything but a dummy; the glint on the weapon while a Hot Streak is at its most.

const Sfx := preload("res://scripts/sfx.gd")
const GLINT := Color("#fff0b4")

static var PUNISH := 0.1            # the most crit chance Punish adds (Darren: "10% for now")
static var CLOSE_METER := 0.2       # Close Call: this share of the sword's or the hammer's bar (Claude's) ...
static var CLOSE_ARROWS := 1        # ... or this many arrows ("an arrow") ...
static var CLOSE_MANA := 0.1        # ... or this share of the staff's mana (Claude's)
static var FLANK := 0.05            # a hit from behind does this much more (enemy.gd says what is behind)
static var STREAK := 0.02           # Hot Streak: each crit adds this much ...
static var STREAK_MOST := 0.1       # ... up to this ...
static var STREAK_TIME := 5.0       # ... and it is all gone this long after the last crit
static var WIND_EVERY := 3          # Third Wind: every so many finishers that hit
static var HEEL := 0.15             # Achilles Heel: the enemy walks this much slower ...
static var HEEL_TIME := 3.0         # ... for this long
static var EXECUTE_BELOW := 0.25    # Execution: a normal enemy a finisher leaves below this share of its health dies ...
static var EXECUTE_MORE := 0.25     # ... and on an elite or a boss that low a finisher does this much more

var roles                           # levels.gd
var streak: Array = []              # per player: the crits their Hot Streak stands on
var streak_left: Array = []         # and how long it still lasts
var winds: Array = []               # per player: the finishers that hit since Third Wind last blew
var called: Array = []              # per player: the dodge (when it began) that last made a Close Call: one a dodge


func _init(levels) -> void:
	roles = levels


func add_player() -> void:
	streak.append(0)
	streak_left.append(0.0)
	winds.append(0)
	called.append(-99.0)


## Punish: how much more crit chance player i's own hit on e has. In full on a stunned enemy, with any weapon; or by the
## weapon it was struck with: a sword while Focused, a bow by its quiver, a staff by its mana, a hammer on a boss (which
## nothing stuns) by its Force.
func chance(i: int, p, e, shot) -> float:
	if not roles.has(i, "punish") or not is_instance_valid(e):
		return 0.0
	if e.has_method("stunned") and e.stunned():
		return PUNISH
	return PUNISH * clampf(_ready_share(p, e, shot), 0.0, 1.0)


func _ready_share(p, e, shot) -> float:
	if shot != null:
		if int(shot.stamp) != int(p.weapon_stamp):
			return 0.0                      # (shot with a weapon that is no longer in the hand)
		if p._is_bow():
			return float(p.quiver_left() + 1) / float(p.quiver_most()) if p.quiver_most() > 0 else 0.0
		return float(p.mana) / maxf(p.mana_cap(), 1.0) if p._is_staff() else 0.0
	if str(p.meters.kind) == "sword":
		return 1.0 if float(p.meters.focused) > 0.0 else 0.0
	if str(p.meters.kind) == "hammer" and e.is_boss():
		# (A full Force goes into the very blow that lands: that blow still has it.)
		return 1.0 if int(p.meters.spent_tick) == Engine.get_physics_frames() else float(p.meters.fill)
	return 0.0


## What the Striker's perks add to player i's own hit on e, as a share.
func more(i: int, p, e) -> float:
	var out := 0.0
	if flanks(i, p, e):
		out += FLANK
	if roles.has(i, "hot_streak"):
		out += hot(i)
	return out


## Is player i's hit on e one from behind that Flank makes harder?
func flanks(i: int, p, e) -> bool:
	return roles.has(i, "flank") and e.has_method("behind") and e.behind(p.global_position)


func hot(i: int) -> float:
	return minf(float(streak[i]) * STREAK, STREAK_MOST)


## Execution on an elite or a boss: how many times as hard this finisher is.
func worth(i: int, e, fin: bool) -> float:
	if fin and roles.has(i, "execution") and _tough(e) and float(e.hp) < float(e.max_hp) * EXECUTE_BELOW:
		return 1.0 + EXECUTE_MORE
	return 1.0


## Player i's own hit on e has landed (`was`: e's health before it).
func landed(i: int, p, e, crit: bool, fin: bool, was: float) -> void:
	if crit:
		if roles.has(i, "hot_streak"):
			streak[i] = mini(int(streak[i]) + 1, ceili(STREAK_MOST / maxf(STREAK, 0.001)))
			streak_left[i] = STREAK_TIME
		if roles.has(i, "achilles_heel") and e.has_method("heel"):
			e.heel(HEEL, HEEL_TIME)
			roles.worked(i, "achilles_heel")
	if fin and roles.has(i, "execution") and not e.dead and not _tough(e) and str(e.get("kind")) != "dummy" \
			and float(e.hp) < was and float(e.hp) < float(e.max_hp) * EXECUTE_BELOW:
		p._word_up("EXECUTION", GLINT)
		roles.worked(i, "execution")
		e._apply_damage(float(e.hp), false, GLINT)


func _tough(e) -> bool:
	return e.is_boss() or e.get("elite") == true


## A finisher of player i's has hit something (once a finisher, however many it hit). Third Wind: every third one brings
## the dodge back whole.
func finisher(i: int, p) -> void:
	if not roles.has(i, "third_wind"):
		return
	winds[i] = int(winds[i]) + 1
	if int(winds[i]) >= WIND_EVERY:
		winds[i] = 0
		p.dodge_full()
		p._word_up("THIRD WIND", GLINT)
		roles.worked(i, "third_wind")


## An attack found player i in the middle of their dodge. Close Call: the weapon in their hand is topped up, once a dodge.
func dodged(i: int, p, by) -> void:
	if not roles.has(i, "close_call") or by == null or not is_instance_valid(by) or by.get("dead") == true \
			or float(called[i]) == float(p.dodge_started):
		return
	called[i] = p.dodge_started
	if p._is_bow():
		p.quiver = mini(p.quiver_left() + CLOSE_ARROWS, p.quiver_most())
	elif p._is_staff():
		p.mana = minf(p.mana + p.mana_cap() * CLOSE_MANA, p.mana_cap())
	else:
		p.meters.top_up(CLOSE_METER)
	p._word_up("CLOSE CALL", GLINT)
	roles.worked(i, "close_call")
	Sfx.play(roles.game, "click", -8.0, 1.8)


func tick(delta: float) -> void:
	for i in streak.size():
		streak_left[i] = maxf(float(streak_left[i]) - delta, 0.0)
		if float(streak_left[i]) <= 0.0 or not roles.has(i, "hot_streak"):
			streak[i] = 0
			streak_left[i] = 0.0
		if not roles.has(i, "third_wind"):
			winds[i] = 0


## Looks only: does player i's weapon glint (their Hot Streak is at its most)?
func glinting(i: int) -> bool:
	return i < streak.size() and int(streak[i]) > 0 and hot(i) >= STREAK_MOST - 0.0001


## What two computers must agree on.
func state() -> Array:
	return [streak.duplicate(), streak_left.map(func(t): return snappedf(t, 0.01)), winds.duplicate()]
