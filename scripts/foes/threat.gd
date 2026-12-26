extends RefCounted
## Who an enemy goes for when there are two players or more (version 156). Darren, 23 December: "put like threat levels
## in ... so it just like if I'm playing with friends, it just doesn't feel like they're sitting there doing nothing and
## I'm just tanking", and "I would like slingers to aim for like the back line". Every enemy has one of these; it asks
## choose() each tick where it asked for the nearest player before.
##
## THREAT is the damage each player has done to that enemy in this fight, nothing else. It goes for whoever has done
## most, once that is START of its full health (a boss START_BOSS): until then the nearest, as ever. It changes only for
## somebody LEAD ahead, HOLD seconds after its last change, and never in the middle of a wind-up or a blow. The tally is
## wiped when it goes home, and for a player who is down or gone. A slinger's throw, a shaman's bats and one hound in
## three go for the BACK LINE instead: the player furthest from them that they can see and reach. A boss sends every
## third big move at somebody else, by turns.
##
## A TAUNT (enemy.gd's challenge()) beats all of it. Darren, 23 December: "I don't want it so that the tank has to earn
## it ... it puts everyone's back to zero, but they can only attack the warden for 5 seconds, and then once the 5 seconds
## is up, it basically just gets rid of all the enemy's threat level on anyone. So the enemy attacks the warden." So it
## wipes the tally, nothing done during it counts, and it stays on the Warden afterwards until somebody has done START.
## What goes for the back line comes for the taunt's own time only.
##
## ONE PLAYER PLAYS AS BEFORE: with nobody else in the game nothing is kept and choose() is nearest_player().
## Online it is the game's own (lockstep): ticks only, no dice, no order of nodes; players are told apart by their
## index and the lowest wins a tie; state() goes into what the two computers compare.
## (Every number is Claude's, in the lab.)

static var START := 0.10            # threat turns it once somebody has done this share of its full health...
static var START_BOSS := 0.02       # ...and a boss this share
static var LEAD := 0.25             # how far ahead somebody must be for it to turn to them
static var HOLD := 1.5              # seconds it stays with somebody once it has turned to them
static var BACK_FAR := 400.0        # how far off bats and hounds look for the back line (a slinger: its throw)
## Darren's to switch off, each by itself (1 on, 0 off).
static var BATS_BACK := 1           # a shaman's bats go for the back line
static var HOUNDS_BACK := 1         # one hound in three does
static var BOSS_TURNS := 1          # a boss's every third big move is for another player

const ONE_IN := 3
const LEASH := 640.0                # it does not turn to somebody further than this from its group's home (pack.gd's own)
## What an enemy may be doing (its `mode`, the arena's kinds their `state`) and still turn to somebody else. All the
## rest is a wind-up, a blow, a cast.
const FREE := ["", "idle", "chase", "move", "walk", "advance", "close", "flank", "circle", "hover", "trot", "go", "amble",
	"rest", "recover", "after", "open", "dazed", "dizzy", "stunned", "burrowed", "under", "wake"]

## Whose the next hurt on an enemy is: whoever calls take_hit() says so first (a player, or null for a trap or a keg).
static var dealer = null

var took: Array = [0.0, 0.0, 0.0, 0.0]     # the damage done to it in this fight, by the player's index
var hurt_by := {}                          # who has ever done damage to it, by index: never wiped (the Delver's Second Look)
var who := -1                              # the index of the player it is after (-1: nobody chosen yet)
var since := 0.0                           # seconds since it turned to them
var kept := false                          # it was taunted: it stays with `who` until somebody has done START
var sent := -1                             # a boss: this one big move goes to them
var moves := 0                             # how many big moves so far
var last_sent := -1


## `dmg` has just come off e's health.
func hurt(e, dmg: float) -> void:
	if dealer != null and is_instance_valid(dealer) and dmg > 0.0:
		hurt_by[int(dealer.index)] = true
	if dealer == null or not is_instance_valid(dealer) or e.challenge_left > 0.0 or not _several(e):
		return
	var i := int(dealer.index)
	if i >= 0 and i < took.size() and not dealer.is_down:
		took[i] = float(took[i]) + maxf(dmg, 0.0)


## `by` has just taunted e: everybody's threat on it is gone, and it is theirs.
func taunted(e, by) -> void:
	wipe()
	if _several(e):
		who = int(by.index) if e.back_line() <= 0.0 else -1
		kept = who >= 0


## Who e goes for this tick (enemy.gd puts whoever taunted it before this, while the taunt lasts).
func choose(e, delta: float):
	if not _several(e):
		if who >= 0 or _most() > 0.0:
			wipe()
		return e.nearest_player()
	var up: Array = e.players()
	_wipe_gone(up)
	since += delta
	if e.has_method("fighting") and not e.fighting():
		wipe()                      # (at peace, or on its way home: the fight's tally is over)
		return e.nearest_player()
	if e.get("timid") == true:
		return e.nearest_player()      # (what only runs, runs from whoever is nearest)
	var can := up.filter(func(p): return may(e, p))
	var chosen = _by(can, sent)
	if chosen != null:
		return chosen
	if e.target != null and is_instance_valid(e.target) and up.has(e.target) and e.mid_blow():
		return e.target
	if can.is_empty():
		_nobody()
		return e.nearest_player()
	var now = _by(can, who)
	if now != null and (since < HOLD or kept and not _roused(e)):
		return now
	kept = false
	var best = _best(e, can)
	if now == null:
		who = int(best["p"].index)
		since = HOLD                   # (its first choice, or theirs is gone: free to turn to whoever hurts it)
		return best["p"]
	if best["p"] != now and float(best["worth"]) > _worth(e, now, best["back"]) * (1.0 + LEAD):
		who = int(best["p"].index)
		since = 0.0
		return best["p"]
	return now


## A boss picks its next big move (move_begun() when it does it: one he gives up walking for is not counted). Every third goes for another than the one with the most against them, by turns;
## `back`: this one goes for the back line, within `reach`. The player it is sent at, or null: the usual one.
func big_move(e, back := false, reach := 0.0):
	sent = -1
	if not _several(e):
		return null
	var can: Array = e.players().filter(func(p): return may(e, p))
	if can.size() < 2:
		return null
	if back:
		var far = null
		for p in _in_turn(can):
			if _far_off(e, p, reach) > (_far_off(e, far, reach) if far != null else 0.0):
				far = p
		sent = int(far.index) if far != null else -1
		return far
	if BOSS_TURNS < 1 or (moves + 1) % ONE_IN != 0:
		return null
	var top = _by(can, who)
	if top == null:
		top = _best(e, can)["p"]
	var rest := _in_turn(can).filter(func(p): return p != top)
	var next = rest[0]
	for p in rest:
		if int(p.index) > last_sent:
			next = p
			break
	last_sent = int(next.index)
	sent = last_sent
	return next


func move_begun() -> void:
	moves += 1


## The big move is over: it is after whoever it was after.
func move_done() -> void:
	sent = -1


## Whoever stands closest to e, for one that keeps its distance: with its eye on somebody else it still backs off from
## the one beside it. Alone: its target.
func closest(e):
	return e.nearest_player() if _several(e) else e.target


## May e be sent after p at all? Not out of its room (the Scrapyard's), not far off from its home, and not where the
## kind itself says no (`may_go_for`).
static func may(e, p) -> bool:
	if e.has_method("may_go_for") and not e.may_go_for(p):
		return false
	var pack = e.get("pack")
	if pack == null:
		return true
	if pack.inside.size.x > 0.0:
		return pack.inside.has_point(p.global_position)
	return p.global_position.distance_to(pack.home) < maxf(LEASH, float(pack.reach) + 320.0)


## Is e one of the third of its pack's hounds that goes for the back line? (Asked once of each; the leader never does.)
static func one_of_the_third(e) -> bool:
	if e.elite:
		return false
	var all := 1
	var already := 0
	for o in e.allies():
		if o.is_in_group("hounds"):
			all += 1
			already += 1 if o.back == 1 else 0
	return already < all / ONE_IN


## What both computers must agree on.
func state() -> Array:
	return [who, kept, sent, moves, last_sent, minf(since, 60.0), took.duplicate()]


# --- Inside ----------------------------------------------------------------------------------

static func _several(e) -> bool:
	return e.get_tree().get_node_count_in_group("player") > 1


## The fight is over, or it is whole again: nobody has done anything to it.
func wipe() -> void:
	took.fill(0.0)
	_nobody()
	sent = -1


func _nobody() -> void:
	who = -1
	kept = false


## Has somebody done enough to it for threat to count?
func _roused(e) -> bool:
	return _most() > 0.0 and _most() >= float(e.max_hp) * (START_BOSS if e.is_boss() else START) - 0.001


func _most() -> float:
	return maxf(maxf(took[0], took[1]), maxf(took[2], took[3]))


## Whoever is down or gone is off the tally.
func _wipe_gone(up: Array) -> void:
	if _most() <= 0.0:
		return
	var here := [false, false, false, false]
	for p in up:
		if int(p.index) >= 0 and int(p.index) < here.size():
			here[int(p.index)] = true
	for i in took.size():
		if not here[i]:
			took[i] = 0.0


static func _by(can: Array, index: int):
	if index >= 0:
		for p in can:
			if int(p.index) == index:
				return p
	return null


static func _in_turn(can: Array) -> Array:
	var out := can.duplicate()
	out.sort_custom(func(a, b): return int(a.index) < int(b.index))
	return out


## {p, worth, back}: whom it would go for if it chose now.
func _best(e, can: Array) -> Dictionary:
	for back in ([true, false] if e.back_line() > 0.0 else [false]):
		var best = null
		var most := 0.0
		for p in _in_turn(can):
			var w := _worth(e, p, back)
			if w > most:
				most = w
				best = p
		if best != null:
			return {"p": best, "worth": most, "back": back}
	return {"p": _in_turn(can)[0], "worth": 0.0, "back": false}


func _worth(e, p, back: bool) -> float:
	if back:
		return _far_off(e, p, e.back_line())
	if not _roused(e):                                    # (nobody has hurt it to speak of: the nearest)
		return 1000.0 / maxf(p.global_position.distance_to(e.global_position), 1.0)
	var i := int(p.index)
	return float(took[i]) if i >= 0 and i < took.size() else 0.0


## How far off p is, or nothing when it cannot see or reach them.
static func _far_off(e, p, reach: float) -> float:
	var d: float = p.global_position.distance_to(e.global_position)
	if d > reach or e.has_method("sees") and not e.sees(p.global_position):
		return 0.0
	return d
