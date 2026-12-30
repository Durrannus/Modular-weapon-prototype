extends "res://scripts/highlands/place.gd"
## The hunt in the Hound Den's maze: the pack's leader comes at whoever walks into her tunnels, before they ever see her
## lair. Made by den.gd (`hunt`). All of it Claude's (the README says so); what she is out here is scripts/foes/hunted.gd.
##
##   - Whoever comes into the first place of `at` hears her howl, and WARN seconds later she sets out from the dark beyond
##     their screen: they see her run in, she stops and growls, and only then goes for them (hunted.gd `_come`). Once they have cost her SHARE of her health she slips off, and nothing holds her.
##   - She leaves paw prints and dark blood to the second place, where she strikes once more, and from there to her
##     lair. There she and her three are fought as they always were, but she has only the health she got away with.
##   - Once a world. Whoever goes round by another way, or into the lair first, has simply not been hunted: she is in there
##     with all the health she has left. Killed once, she comes back in her lair as the rest do and hunts nobody.
##   - If everybody leaves her or falls, she is gone, and tries again the next time.
##
## She is never lost to anybody: the one who strikes is a hound of her own group's looks, and the one with the Warhorn's
## mouthpiece belongs to the lair. Nobody ever sees two of her: while she is out here her place in the lair is empty, and
## the moment she is gone from here the leader is back in it (`_only_one`, which asks every tick what is so and remembers
## nothing, so no way out of the Den can lose her). As soon as somebody's screen could show her bed (`_bed_shows`) she
## breaks off, which is no strike (but what it cost her counts in the next), and runs home for all to see. Until the hunt is over the lair's group minds only who
## comes into the lair itself (`_hush_lair`).
##
## THE PRINTS ARE STAND-INS (art/den/rooms.png).

const DenThings := preload("res://scripts/highlands/den_things.gd")
const Hunted := preload("res://scripts/foes/hunted.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Sounds := preload("res://scripts/sounds.gd")

## The lab's.
static var SHARE := 0.25             # how much of her health a strike costs her before she slips off
static var MORE := 3.0               # her health out here is so many times what it is in her lair: how long a strike lasts
static var WARN := 1.3               # seconds from her howl until she comes

const KEY := -7001                   # her own group's number among the land's (foes.gd; night.gd's are small ones below 0)
const PIECE := "horn_mouthpiece"
const FROM := [8, 34]                # how many steps off she comes from, at least and at most
const AGAIN := 12.0                  # seconds before she tries again, when they got away from her
const ENOUGH := [14, 11]             # tiles: a place with room for it, or with just enough where there are not two
const VIEW := Vector2(1024, 576)     # world units: everybody's screen, whatever the camera does (camera_rig.gd)
const BESIDE := 64.0                 # world units: her bed is about to come into view this far off the screen
const STEPS := 112.0                 # and so far a fight wanders from where it began: a place's own ground counts as this much nearer her bed
const HARDLY := 0.05                 # the share of a place's tiles her bed may show from
const PLACES := ["hall", "larder", "wall", "grotto", "camp"]      # (never the sleepers', the pool or the pup's)

const SAYS := {
	"howl": "Something is hunting you.",
	"slip": "She slips off into the dark. Follow the blood.",
	"last": "She is hurt, and making for her bed.",
}

var den                              # den.gd
var plan := {}
var at: Array = []                   # the places she strikes in, one after the other
var stage := 0                       # how many of them are behind her
var done := false                    # she has been killed in this world
var she                              # hunted.gd, or null
var kept := 1.0                      # the share of her health she ran home with from a strike that was broken off: hers until everybody has left the Den
var wait := -1.0                     # above 0: she has howled, and comes in so long
var rest := 0.0                      # seconds before she tries (again)
var _from := Vector2.ZERO
var _ended := Vector2.INF            # where she was when she was last taken off the land out here, and which way she looked
var _way := Vector2.DOWN
var _trails: Array = []              # one for each strike: its nodes
var _settling := false               # her pack was woken while she is out here, and lies down again
var clock := 0.0


func setup(plan_: Dictionary) -> void:
	plan = plan_
	book = Art.json("den/rooms.json")
	sheet = Art.texture("den/rooms.png")
	at = places(plan)
	var foes = _foes()
	if foes == null or at.is_empty():
		return
	var way: Array = at + ["lair"]
	for k in at.size():
		_trails.append(_trail(middle(way[k]), middle(way[k + 1])))
	_show()


## Where she strikes: first in the hall, then in the larder; where there is none, in the place nearest her lair of those
## left. Only where her bed cannot come into view while they fight, for that sends her home: with one such place she
## strikes once, and with none in the one that sees it least. [] on a land where the leader has no lair to run to.
static func places(plan_: Dictionary) -> Array:
	if not (plan_["maze"]["places"] as Dictionary).has("lair"):
		return []
	var lair := DenThings.middle(plan_["rooms"]["lair"])
	var fit: Array = []
	for enough: int in ENOUGH:
		if fit.size() < 2:
			fit = PLACES.filter(func(n): return _room_in(plan_, n) >= enough and _seen_from(plan_["rooms"][n], lair) <= HARDLY)
	if fit.is_empty():
		fit = PLACES.filter(func(n): return _room_in(plan_, n) >= int(ENOUGH[-1]))
		fit.sort_custom(func(a, b): return _seen_from(plan_["rooms"][a], lair, BESIDE) < _seen_from(plan_["rooms"][b], lair, BESIDE))
		return fit.slice(0, 1)
	if fit.size() < 2:
		return fit
	if fit[0] != "hall":
		fit.sort_custom(func(a, b): return DenThings.middle(plan_["rooms"][a]).distance_to(lair) > DenThings.middle(plan_["rooms"][b]).distance_to(lair))
		return [fit[0], fit[-1]]
	if fit.has("larder"):
		return ["hall", "larder"]
	var left := fit.slice(1)
	left.sort_custom(func(a, b): return DenThings.middle(plan_["rooms"][a]).distance_to(lair) < DenThings.middle(plan_["rooms"][b]).distance_to(lair))
	return [fit[0], left[0]]


static func _room_in(plan_: Dictionary, name: String) -> int:
	return (plan_["rooms"].get(name, []) as Array).size()


## The share of a place's tiles from which her bed could be on the screen, or a few steps from there.
static func _seen_from(tiles: Array, lair: Vector2, beside := BESIDE + STEPS) -> float:
	var n := tiles.filter(func(t): return _on_screen((Vector2(t) + Vector2(0.5, 0.5)) * TILE, lair * TILE, beside)).size()
	return float(n) / float(maxi(tiles.size(), 1))


## Could a screen with its middle here show what lies there, or is it about to?
static func _on_screen(middle_: Vector2, there: Vector2, beside := BESIDE) -> bool:
	var off := (there - middle_).abs()
	return off.x < VIEW.x * 0.5 + beside and off.y < VIEW.y * 0.5 + beside


func middle(name: String) -> Vector2:
	return DenThings.middle(plan["rooms"][name]) * TILE


func _lair_pack():
	return _foes().packs.get(int(den.groups.get("deep", -1))) if _foes() != null else null


# --- What she left behind -------------------------------------------------------------------------------------------

## Prints one after the other along the way from one place to the next, and blood between them.
func _trail(from: Vector2, to: Vector2) -> Array:
	var out: Array = []
	var way: PackedVector2Array = _foes().nav.path(from, to)
	var left := 0.0
	var n := 0
	for k in range(1, way.size()):
		var d := way[k] - way[k - 1]
		var long := d.length()
		while left < long:
			var ahead := d / maxf(long, 0.01)
			var spot := way[k - 1] + ahead * left + ahead.orthogonal() * (5.0 if n % 2 == 0 else -5.0) + Vector2(posmod(n * 7, 5) - 2, posmod(n * 11, 5) - 2)
			var name := "paw_%d" % posmod(roundi(d.angle() / (TAU / 8.0)), 8)
			out.append(_lay(spot, func(p): _put(p, name, Vector2.ZERO), -8))
			if n % 5 != 3:
				var drop := "drops_%d" % posmod(n / 2 + n, 3)
				out.append(_lay(spot + Vector2(posmod(n * 5, 9) - 4, 4), func(p): _put(p, drop, Vector2.ZERO), -8))
			n += 1
			left += 19.0
		left -= long
	return out


func _show() -> void:
	for k in _trails.size():
		for n in _trails[k]:
			n.visible = k < stage and not done


# --- The hunt -------------------------------------------------------------------------------------------------------

func over() -> bool:
	return done or stage >= at.size()


## Whoever is in this place, on their feet, or null.
func _who_in(name: String):
	var tiles: Array = plan["rooms"][name]
	for p in players:
		if is_instance_valid(p) and not p.is_down and p.knocked_out_timer <= 0.0 and tiles.has(_tile(p.global_position + Vector2(0, SORT_BIAS))):
			return p
	return null


func _tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func tick(delta: float) -> void:
	clock += delta
	if _foes() == null or at.is_empty():
		return
	_watch_lair()
	_hush_lair()
	if she != null:
		_tick_her()
	else:
		_wait_for_them(delta)
	_only_one()


## She is in her lair: is there anybody to go for?
func _wait_for_them(delta: float) -> void:
	rest = maxf(rest - delta, 0.0)
	if over() or not _foes().on or _lair_busy() or _bed_shows():
		wait = -1.0
		return
	if wait > 0.0:
		wait -= delta
		if wait <= 0.0:
			wait = -1.0
			_strike()
		return
	if rest > 0.0:
		return
	var who = _who_in(at[stage])
	if who == null:
		return
	_from = _where(who)
	if _from == Vector2.INF:
		rest = 1.0
		return
	wait = float(WARN)
	den.tell(SAYS["howl"])
	Sounds.say(game, "hound_howl", 1.0, 0.0, _from)


## The leader's own group awake, or somebody in the lair: the hunt out here is off.
func _lair_busy() -> bool:
	var pack = _lair_pack()
	return (pack != null and pack.alert) or _in_lair()


func _in_lair() -> bool:
	var bed := _bed()
	return players.any(func(p): return is_instance_valid(p) and bed.has_point(p.global_position))


func _bed_shows() -> bool:
	return _shows(middle("lair"))


## Could this spot be on somebody's screen, or is it about to be? Whoever is down still sees; two who share one screen
## have its middle between them.
func _shows(there: Vector2) -> bool:
	var here: Array = players.filter(func(p): return is_instance_valid(p)).map(func(p): return p.global_position)
	if here.size() > 1:
		var between: Vector2 = here.reduce(func(sum, at_): return sum + at_, Vector2.ZERO) / float(here.size())
		if here.all(func(at_): return (at_ - between).abs().x < VIEW.x * 0.5 and (at_ - between).abs().y < VIEW.y * 0.5):
			here.append(between)
	return here.any(func(at_): return _on_screen(at_, there))


## The lair's ground, and a tile round it.
func _bed() -> Rect2:
	var tiles: Array = plan["rooms"]["lair"]
	var r := Rect2(Vector2(tiles[0]), Vector2.ONE)
	for t: Vector2i in tiles:
		r = r.merge(Rect2(Vector2(t), Vector2.ONE))
	return Rect2(r.position * TILE, r.size * TILE).grow(TILE)


## Until the hunt is over the lair's group sees, hears and goes for nobody but who comes in there: no work in a place
## nearby and no fight of hers out here wakes them, and what does (an arrow shot in) does not end that fight: they lie
## down again. Hit while she is not out here, they come as any pack does.
func _hush_lair() -> void:
	var pack = _lair_pack()
	if pack == null:
		return
	_settling = pack.alert and (she != null or _settling) and not _in_lair()
	pack.inside = _bed() if not over() and (not pack.alert or _settling) else Rect2()


## A tile she can come from: on the way to where she runs next (or to another place), the nearest that nobody's screen
## shows. Where there is none, the farthest one out of their sight, and she comes up out of the dark there.
func _where(who) -> Vector2:
	var best := Vector2.INF
	var most := 0.0
	var names: Array = [(at + ["lair"])[stage + 1]] + (plan["rooms"] as Dictionary).keys().filter(func(n): return n != at[stage] and not n in ["store", "hole"])
	for name: String in names:
		for row: Array in _along(who, middle(name)):
			var spot: Vector2 = row[0]
			if not _shows(spot):
				return spot
			var worth := float(row[1]) + (100.0 if not _foes().nav.sees(spot, who.global_position) else 0.0)
			if worth > most:
				most = worth
				best = spot
	return best


## The free tiles on the way there from this player, nearest first: [[where, how many steps off]].
func _along(who, there: Vector2) -> Array:
	var nav = _foes().nav
	var way: PackedVector2Array = nav.path(who.global_position, there)
	var out: Array = []
	var gone := 0.0
	for k in range(1, way.size()):
		var long: float = way[k].distance_to(way[k - 1])
		var s := 0.0
		while s < long:
			var spot: Vector2 = nav.middle_of(_tile(way[k - 1].lerp(way[k], s / long)))
			var steps := (gone + s) / TILE
			if steps > float(FROM[1]):
				return out
			if steps >= float(FROM[0]) and nav.is_free(_tile(spot)):
				out.append([spot, steps])
			s += TILE * 0.5
		gone += long
	return out


func _strike() -> void:
	var foes = _foes()
	var who = _who_in(at[stage])
	if who == null:
		rest = 2.0
		return
	she = Hunted.new()
	she.elite = true
	var pack := Pack.new()
	pack.id = KEY
	pack.plan = {"what": "hounds", "members": [], "home": middle(at[stage]) / TILE, "r": 4.0, "hunt": true}
	pack.nav = foes.nav
	pack.home = middle(at[stage])
	pack.reach = 160.0
	she.pack = pack
	she.nav = foes.nav
	she.home = _from
	she.position = _from
	she.facing = (who.global_position - _from).normalized()
	she.run_to = middle((at + ["lair"])[stage + 1])
	she.bed = middle("lair")
	she.after = who
	world.add_child(she)
	she.max_hp *= maxf(float(MORE), 0.1)
	she.hp = she.max_hp * health_left()
	she.least = she.max_hp * maxf(_at_most() - float(SHARE), 0.02)
	she.slipped.connect(_slipped)
	pack.members.append(she)
	foes.packs[KEY] = pack
	pack.wake(she)                       # (she is after them already: nothing startles her)


## The share of her health she has in her next fight.
func health_left() -> float:
	return minf(_at_most(), kept) if not done else 1.0


## What the strikes have left her.
func _at_most() -> float:
	return clampf(1.0 - float(SHARE) * float(stage), 0.1, 1.0)


func _slipped() -> void:
	stage += 1
	_show()
	den.tell(SAYS["slip"] if stage < at.size() else SAYS["last"])
	den.save()


func _tick_her() -> void:
	if not is_instance_valid(she):
		she = null
		return
	var pack = she.pack
	var lost: bool = not she.fleeing and not pack.alert
	if not she.homing and (lost or _bed_shows()):
		if not she.fleeing:
			rest = AGAIN
			kept = 1.0 if lost else she.hp / she.max_hp
		she.go_home()
	if she.fleeing and (she.spent() or not _shows(she.global_position) and not _bed_shows()):
		pack.members.clear()
		_foes().packs.erase(KEY)
		_ended = she.global_position
		_way = she.facing
		she.queue_free()
		she = null


## While she is out here the leader's place in the lair is empty; when she is not, the leader is in it, unless she has been
## killed there. Whoever ran in stands where she ended, and otherwise she lies in the middle, where nobody can see her.
func _only_one() -> void:
	var pack = _lair_pack()
	var k := leader()
	if pack == null or k < 0:
		return                           # (her group is not on the land; it comes with all of its own)
	var hers: Array = pack.members.filter(func(e): return is_instance_valid(e) and int(e.get_meta("member", -1)) == k)
	if she != null:
		for e in hers:
			pack.members.erase(e)
			e.queue_free()
		return
	var deep := int(den.groups["deep"])
	if not hers.is_empty() or (_foes().fallen.get(deep, {}) as Dictionary).has(k):
		return
	var ran_in: bool = (plan["rooms"]["lair"] as Array).has(_tile(_ended))
	_foes().put_back(deep, k, _ended if ran_in else middle("lair"))
	var e = pack.members[-1]
	e.hp = e.max_hp * health_left()
	if ran_in:
		e.facing = _way
	_ended = Vector2.INF


## The one in the lair: she has only the health the strikes have left her, until she has been killed once.
func _watch_lair() -> void:
	if done:
		return
	var deep := int(den.groups.get("deep", -1))
	if (_foes().fallen.get(deep, {}) as Dictionary).has(leader()):
		done = true
		_show()
		den.save()
		return
	var pack = _lair_pack()
	if kept < 1.0 and (pack == null or not players.any(func(p): return is_instance_valid(p) and den.in_tunnels(p.global_position))):
		kept = 1.0                       # (nobody is in the Den: she licks her wounds, but not what the strikes cost her)
	if pack == null or health_left() >= 1.0:
		return
	for e in pack.members:
		if is_instance_valid(e) and not e.dead and e.has_meta("horn"):
			e.hp = minf(e.hp, e.max_hp * health_left())


## Which of the lair's group she is.
func leader() -> int:
	var members: Array = _foes().plan[int(den.groups["deep"])]["members"]
	for k in members.size():
		if bool(members[k][1]):
			return k
	return -1


## Older worlds do not say whether she was ever beaten: whoever has what she carries has beaten her.
func beaten_before() -> bool:
	if game == null or not ("loot" in game) or game.loot == null:
		return false
	return game.loot.squad_holds(PIECE) or game.loot.drops.has(PIECE) or game.loot._horn_mended()


func arrive() -> void:
	if not done and beaten_before():
		done = true
		_show()


# --- The save ---------------------------------------------------------------------------------------------------------

func data() -> Dictionary:
	return {"stage": stage, "done": done}


func set_data(d) -> void:
	if d is Dictionary:
		stage = clampi(int(d["stage"]) if d.get("stage") is float or d.get("stage") is int else 0, 0, at.size())
		done = d.get("done") is bool and bool(d["done"])
	_show()


## Online: what must be the same on both computers (asked by den.gd).
func net_state() -> Array:
	return [stage, done, wait, rest, kept, she != null, she.hp if she != null else 0.0, she.global_position if she != null else Vector2.ZERO]
