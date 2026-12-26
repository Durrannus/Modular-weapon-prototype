extends RefCounted
## WHEN THE NIGHT ATTACKS (26 December 2026). Darren: "night attacks are too frequent happened every 30s or so". The
## hunting packs (night.gd) and the night's bats (night_bats.gd) each kept a clock of their own, so in a dark of nearly
## four minutes one or the other came about every 33 seconds. This is the one clock for both. Held by night.gd, which
## calls `dusk` as it gets dark and `tick` while it is.
##
## A NIGHT: MOST attacks. The first comes FIRST seconds or so into the dark. The next is never sooner than APART seconds after the last one is over: its hounds dead or gone home, its bats dead or
## flown. So there are never two at once. Hounds and bats take turns, and dice say which begins. With nobody out on the
## open land there is no attack and none is used up; the clock looks again a little later. None sets out so late in the
## night that dawn would send it home again.
##
## Every number is Claude's, in the lab's "Night in the Highlands".

const LandLight := preload("res://scripts/highlands/land_light.gd")
const Sim := preload("res://scripts/sim.gd")

static var FIRST := 25.0           # seconds into the dark before the first attack, at least ...
static var APART := 70.0           # ... and from the end of one to the next, at least
static var LOOSE := 25.0           # up to this much more, by dice, for both
static var MOST := 2               # attacks a night (0: none)
static var HOUNDS := 1             # 0: no hunting packs, only bats
static var BATS := 1               # 0: no bats, only hunting packs
const LATE := 25.0                 # seconds of the dark that must be left for one to set out

var night
var next_in := 0.0                 # seconds until the next looks for the squad
var left := 0                      # attacks still to come tonight
var turn := 0                      # whose turn it is: 0 hounds, 1 bats
var on := false                    # one is on now


## It has just become dark.
func dusk() -> void:
	left = maxi(int(MOST), 0)
	turn = 0 if Sim.chance() < 0.5 else 1
	next_in = _wait(FIRST)
	on = false


static func _wait(least: float) -> float:
	return float(least) + Sim.between(0.0, maxf(float(LOOSE), 0.0))


func tick(delta: float) -> void:
	if night.attacked():
		on = true
		return
	if on:
		on = false
		next_in = _wait(APART)
	if left <= 0 or not night.dark or night.foes == null or not night.foes.on or not _time_left():
		return
	next_in -= delta
	if next_in > 0.0:
		return
	next_in = float(night.TRY_AGAIN)
	var p = night.hunted()
	if p == null:
		return
	# (Whoever's turn it is; the other kind if that one cannot come where they stand.)
	for k in [turn, 1 - turn]:
		if (int(HOUNDS) if k == 0 else int(BATS)) > 0 and (night.howl(p) if k == 0 else night.bats.come(p)):
			turn = 1 - k
			left -= 1
			return


## Is there enough of the dark left? (A check that holds the night still has all the time in the world.)
func _time_left() -> bool:
	return LandLight.fixed >= 0.0 or (0.95 - LandLight.share()) * LandLight.day_len() > LATE
