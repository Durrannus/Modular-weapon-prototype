extends RefCounted
## What a sword and a hammer build by hitting (the Game Bible, How weapons work: "Meters and resources"; Darren's, 10 to
## 15 December). One of these belongs to each player (player.gd `meters`), which tells it what happens:
##
##  - FOCUS, the sword's: "Landing hits fills it; getting hit knocks some off. Full: Focused for about 5 s, attacking
##    faster. Builds slower on bosses."
##  - FORCE, the hammer's: "Hammer hits on any enemy fill it; full = the next enemy hit is stunned and the bar empties.
##    About a quarter of the rate on bosses; a full bar on a boss makes that hit do double damage instead."
##
## Only the weapon's own blows count, not its runes. A blow is worth what its type's blows are worth in damage, so a
## dagger and a greatsword fill the bar in the same time. The first enemy a swing hits counts whole, the others OTHERS.
## The bow's quiver and the staff's mana are in player.gd; all four are drawn in one place by ui/meter_row.gd.
## Every number is in the lab (Sword, "Focus"; Hammer, "Force").

const Art := preload("res://scripts/art.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Rumble := preload("res://scripts/rumble.gd")
const Glint := preload("res://scripts/fx/glint.gd")
const SteelHelms := preload("res://scripts/highlands/steel_helms.gd")

static var OTHERS := 0.34             # each further enemy a swing hits, against the first
static var FOCUS_HITS := 14.0         # a broadsword's hits to fill it
static var FOCUS_TIME := 5.0          # seconds Focused
static var FOCUS_PACE := 0.2          # how much faster meanwhile
static var FOCUS_LOST := 0.25         # of the whole bar, for each hit you take
static var FOCUS_BOSS := 0.5          # a boss fills it at this rate
static var FORCE_HITS := 6.0          # a maul's hits to fill it
static var FORCE_STUN := 1.5          # seconds
static var FORCE_BOSS := 0.25
static var FORCE_BLOW := 2.0          # the blow it goes into, on a boss

const GLINT_EVERY := 1.4              # a full Force glints on the hammer this often

var p                                 # the player
var fill := 0.0                       # 0 to 1
var focused := 0.0                    # seconds left
var kind := ""                        # whose bar it is: another weapon in the hand starts empty
var flash := 0.0                      # it was just filled, or spent (the HUD brightens)
var lost := 0.0                       # some was just knocked off (the HUD shows it go)
var _glint := 0.0


## Has the weapon in the hand a bar of this sort?
func builds() -> bool:
	return kind == "sword" or kind == "hammer"


func full() -> bool:
	return kind == "hammer" and fill >= 0.999


## What the HUD draws: how full, 0 to 1 (Focused: what is left of it).
func shown() -> float:
	return clampf(focused / maxf(FOCUS_TIME, 0.01), 0.0, 1.0) if focused > 0.0 else fill


## How much faster the sword is.
func pace() -> float:
	return 1.0 + FOCUS_PACE if focused > 0.0 and kind == "sword" else 1.0


func tick(delta: float) -> void:
	flash = maxf(flash - delta, 0.0)
	lost = maxf(lost - delta * 0.6, 0.0)
	var now := str(p.weapon.get("weapon", "sword")) if p.weapon.has("blade") else ""
	if now != kind:
		kind = now
		empty()
	if p.is_down:
		empty()
	focused = maxf(focused - delta, 0.0)
	_glint -= delta
	if full() and _glint <= 0.0 and not p.stowed:
		_shine(0.75)


func empty() -> void:
	fill = 0.0
	focused = 0.0
	flash = 0.0
	lost = 0.0


## A swing is about to land on `e`: what its damage is multiplied by (a full Force on a boss; the bar empties).
func blow(e) -> float:
	if not full() or not is_instance_valid(e) or e.dead or e.immune or not e.is_boss():
		return 1.0
	_spend(e)
	return FORCE_BLOW


## A swing has landed on these. A full Force stuns the first that a stun takes hold of (a raised shield stops it, and
## the bar stays full); anything else fills the bar.
func landed(hits: Array) -> void:
	if hits.is_empty() or not builds() or spent_tick == Engine.get_physics_frames():
		return
	if full():
		for e in hits:
			if not is_instance_valid(e) or e.dead or e.is_boss():
				continue
			var was := float(e.stun_time)
			e.apply_stun(FORCE_STUN * SteelHelms.stun(p))
			if float(e.stun_time) > was:
				_spend(e)
				return
		return
	if focused > 0.0:
		return
	var worth := 0.0
	var first := true
	for e in hits:
		if not is_instance_valid(e):
			continue
		var rate := 1.0
		if e.is_boss():
			rate = FOCUS_BOSS if kind == "sword" else FORCE_BOSS
		worth += rate * (1.0 if first else OTHERS)
		first = false
	add(worth)


## `worth` in hits of the weapon's middle type.
func add(worth: float) -> void:
	var heft := float(p.weapon.get("heft", 1.0))
	_fill_by(worth * heft * heft / maxf(FOCUS_HITS if kind == "sword" else FORCE_HITS, 0.1))


func _fill_by(share: float) -> void:
	var before := fill
	fill = minf(fill + share, 1.0)
	if fill < 0.999 or before >= 0.999:
		return
	flash = 0.35
	if kind == "sword":
		fill = 0.0
		focused = FOCUS_TIME
	else:
		fill = 1.0
	_shine(1.0)
	Sounds.say(p, "focus_full" if kind == "sword" else "force_full")
	Rumble.feel(p, "ready")


## A share of the bar on top (a Striker's Close Call). Focused already: that much longer, up to a whole FOCUS_TIME.
func top_up(share: float) -> void:
	if not builds():
		return
	if focused > 0.0:
		focused = minf(focused + share * FOCUS_TIME, FOCUS_TIME)
		return
	_fill_by(share)


## The player was hurt.
func hurt() -> void:
	if kind != "sword" or focused > 0.0 or fill <= 0.0:
		return
	var less := minf(FOCUS_LOST, fill)
	fill -= less
	lost = less


var spent_tick := -1

func _spend(e) -> void:
	spent_tick = Engine.get_physics_frames()
	Rumble.feel(p, "break")
	fill = 0.0
	flash = 0.35
	# (Small, warm and soft: Darren does not want white bursts.)
	var spot := Glint.new()
	spot.size = 1.9
	var at: Vector2 = e.global_position + Vector2(0, -float(e.radius) * 0.7)
	spot.where = func(): return at
	Art.fx_root(p).add_child(spot)
	Sounds.say(p, "hammer_stun")


## A small glint on the weapon's head.
func _shine(size: float) -> void:
	_glint = GLINT_EVERY
	p.weapon_glint(size)
