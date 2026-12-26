extends "res://scripts/highlands/place.gd"
## The hunt in the Hound Den's maze: the pack's leader comes at whoever walks into her tunnels, before they ever see her
## lair. Made by den.gd (`hunt`). All of it Claude's (the README says so); what she is out here is scripts/foes/hunted.gd.
##
##   - Whoever comes into the first place of `at` hears her howl, and WARN seconds later she is on them, alone, out of the
##     tunnel ahead. Once they have cost her SHARE of her health she slips off, and nothing holds her.
##   - She leaves paw prints and dark blood to the second place, where she strikes once more, and from there to her
##     lair. There she and her three are fought as they always were, but she has only the health she got away with.
##   - Once a world. Whoever goes round by another way, or into the lair first, has simply not been hunted: she is in there
##     with all the health she has left. Killed once, she comes back in her lair as the rest do and hunts nobody.
##   - If everybody leaves her or falls, she is gone, and tries again the next time.
##
## She is never lost to anybody: the one who strikes is a hound of her own group's looks and not the one in the lair, who
## is there all along and carries the Warhorn's mouthpiece. Nobody can meet both: until the hunt is over the lair's group
## minds only who comes into the lair itself (`_hush_lair`), and whoever does ends the hunt out here.
##
## THE PRINTS ARE STAND-INS (art/den/rooms.png).

const DenThings := preload("res://scripts/highlands/den_things.gd")
const Hunted := preload("res://scripts/foes/hunted.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Sounds := preload("res://scripts/sounds.gd")

## The lab's.
static var SHARE := 0.25             # how much of her health a strike costs her before she slips off
static var MORE := 2.0               # her health out here is so many times what it is in her lair: how long a strike lasts
static var WARN := 1.3               # seconds from her howl until she comes

const KEY := -7001                   # her own group's number among the land's (foes.gd; night.gd's are small ones below 0)
const PIECE := "horn_mouthpiece"
const FROM := [6, 13]                # how many steps off she comes from, at least and at most
const AGAIN := 12.0                  # seconds before she tries again, when they got away from her
const ENOUGH := 14                   # tiles: a place with room for it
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
var wait := -1.0                     # above 0: she has howled, and comes in so long
var rest := 0.0                      # seconds before she tries (again)
var _from := Vector2.ZERO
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


## Where she strikes: first in the hall, then in the larder; where there is none, in the place nearest her lair of those left. [] on a land where the leader has no lair of her own to run to.
static func places(plan_: Dictionary) -> Array:
	if not (plan_["maze"]["places"] as Dictionary).has("lair"):
		return []
	var fit := PLACES.filter(func(n): return plan_["rooms"].has(n) and (plan_["rooms"][n] as Array).size() >= ENOUGH)
	if fit.size() < 2:
		return fit
	var lair := DenThings.middle(plan_["rooms"]["lair"])
	if fit.has("larder"):
		return [fit[0], "larder"] if fit[0] != "larder" else [fit[0], fit[1]]
	var left := fit.slice(1)
	left.sort_custom(func(a, b): return DenThings.middle(plan_["rooms"][a]).distance_to(lair) < DenThings.middle(plan_["rooms"][b]).distance_to(lair))
	return [fit[0], left[0]]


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
		return
	rest = maxf(rest - delta, 0.0)
	if over() or not _foes().on or _lair_busy():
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


## A tile she can come from: on the way to where she runs next, so many steps off, and out of their sight if there is one.
func _where(who) -> Vector2:
	var nav = _foes().nav
	var way: PackedVector2Array = nav.path(who.global_position, middle((at + ["lair"])[stage + 1]))
	var best := Vector2.INF
	var gone := 0.0
	for k in range(1, way.size()):
		var long: float = way[k].distance_to(way[k - 1])
		var s := 0.0
		while s < long:
			var spot: Vector2 = nav.middle_of(_tile(way[k - 1].lerp(way[k], s / long)))
			var steps := (gone + s) / TILE
			if steps > float(FROM[1]):
				return best
			if steps >= float(FROM[0]) and nav.is_free(_tile(spot)):
				best = spot
				if not nav.sees(spot, who.global_position):
					return spot
			s += TILE * 0.5
		gone += long
	return best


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
	world.add_child(she)
	she.max_hp *= maxf(float(MORE), 0.1)
	she.hp = she.max_hp * health_left()
	she.least = she.max_hp * maxf(health_left() - float(SHARE), 0.02)
	she.slipped.connect(_slipped)
	pack.members.append(she)
	foes.packs[KEY] = pack
	pack.wake(she)                       # (she is after them already: nothing startles her)


## The share of her health she has in her next fight.
func health_left() -> float:
	return clampf(1.0 - float(SHARE) * float(stage), 0.1, 1.0) if not done else 1.0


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
	if not she.fleeing and _in_lair():
		rest = AGAIN
		she.leave()                      # (she is in there, and nobody sees two of her)
		return
	if (she.fleeing and she.gone) or (not she.fleeing and not pack.alert):
		if not she.fleeing:
			rest = AGAIN
		pack.members.clear()
		_foes().packs.erase(KEY)
		she.queue_free()
		she = null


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
	if pack == null or stage == 0:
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
	return [stage, done, wait, rest, she != null, she.hp if she != null else 0.0, she.global_position if she != null else Vector2.ZERO]
