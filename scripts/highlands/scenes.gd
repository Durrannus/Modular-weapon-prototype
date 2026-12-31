extends Node2D
## LITTLE SCENES ON THE LONG WAYS (the Game Bible, Highlands doc, "Filling the empty stretches"; Darren's pick of 29
## December 2026): now and then something is going on ahead of you on a stretch with nothing else on it. Goblins and hounds at
## each other; a dead goat with the crows at it; a goblin making off with a sack. Each is a script of its own in scenes/.
##
## One at a time, and no other for EVERY seconds after it. It starts out of everybody's sight, ahead of where somebody
## is going, by day, on the open moor well away from every place, camp and grotto; never while anybody is in a fight, at
## a boss, under the hill or while the night attacks. One nobody comes to goes away again. Never the same twice running,
## and each at most A_DAY times a day.
##
## Online every machine runs this alike: the game's ticks, its shared dice (sim.gd) and the players' places, never a
## screen. The world's save keeps only which came last ("scenes"). Every number and word is Claude's.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Sim := preload("res://scripts/sim.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const KINDS := {
	"rivals": preload("res://scripts/highlands/scenes/rivals.gd"),
	"kill": preload("res://scripts/highlands/scenes/kill.gd"),
	"thief": preload("res://scripts/highlands/scenes/thief.gd"),
	"gangs": preload("res://scripts/highlands/scenes/gangs.gd"),
}

const GANGS_FIRST := 0.75            # how often it is the gangs' fight, where it could be
static var FIRST := 60.0             # seconds in a world before the first
static var EVERY := 120.0            # and between the end of one and the next
static var A_DAY := 2                # how often each may come in a day

const TILE := 32.0
const LOOK := 1.5                    # seconds between two tries at finding a place
const TRIES := 14
const FAR := [24.0, 36.0]            # tiles ahead that it starts
const UNSEEN := 760.0                # nobody is nearer than this as it starts (world units: past the edge of the screen)
const FROM_HOME := 40.0              # tiles from the cave
const OF_PLACE := 18.0               # tiles from a named place's middle
const OF_CAMP := 15.0                # and from where goblins or hounds live
const OF_BASE := 24.0                # and from anything somebody has built (build.gd)
const LONELY := 14                   # the walk to the nearest thing worth remembering is at least this far (steps)
const LEFT := 1500.0                 # everybody farther off than this has left it behind
const WAITS := 150.0                 # seconds one that nobody has come to waits

var game
var map: LandMap
var world: Node2D
var players: Array = []
var walks                            # long_walks.gd, with everything on it
var on := true
var now = null                       # the scene that is on
var what := ""
var last := ""
var wait := 0.0
var today := {}
var _day := 0
var _look := 0.0
var _was: Array = []                 # where everybody was a while ago: which way they are going
var _was_t := 0.0


func setup(saved = null) -> void:
	wait = FIRST
	last = str(saved) if saved is String and KINDS.has(saved) else ""


func tick(delta: float) -> void:
	_follow(delta)
	if now != null:
		now.tick(delta)
		# (Nothing of it goes while any of it could be on somebody's screen, whatever else is so.)
		var near: float = now.nearest()
		if near > UNSEEN and (now.over or near > LEFT or (not now.met and now.clock > WAITS)):
			end()
		return
	wait -= delta
	if wait > 0.0 or not on:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK
	if not _quiet():
		return
	# (What it is to be comes first, so that one that suits few places comes as often as the others. A goat shut in by fallen stones
	# was the fourth until Darren, 30 December: "The goat trapped by rocks I don't like".)
	var may := _may_be()
	if may.is_empty():
		return
	var kind: String = may[mini(int(Sim.chance() * may.size()), may.size() - 1)]
	if "gangs" in may and Sim.chance() < GANGS_FIRST:
		kind = "gangs"
	var t := _ahead_of(players[mini(int(Sim.chance() * players.size()), players.size() - 1)], kind)
	if t.x >= 0:
		begin(kind, t)


## What it could be now. The two gangs of the goblins' split meet once a day while both would-be kings live, when somebody is
## about in the strip between their lands; goblins who have all made peace fight nobody (goblin_split.gd).
func _may_be() -> Array:
	var war: bool = game.split != null and game.split.at_war() and int(today.get("gangs", 0)) < 1 and players.any(_between)
	var of := KINDS.keys().filter(func(k): return k != "gangs" and int(today.get(k, 0)) < A_DAY and not (k == "rivals" and at_peace()))
	var other := of.filter(func(k): return k != last)
	return (other if not other.is_empty() or not at_peace() else of) + (["gangs"] if war else [])


func at_peace() -> bool:
	return game.split != null and game.split.kings.size() == 2


func _between(p) -> bool:
	return is_instance_valid(p) and absf(p.global_position.x / TILE - Deal.cave().x) < Deal.STRIP + 14.0


## Which way everybody has been going: looked at every few seconds.
func _follow(delta: float) -> void:
	_was_t -= delta
	if _was_t <= 0.0 or _was.size() != players.size():
		_was_t = 4.0
		_was = players.map(func(p): return p.global_position if is_instance_valid(p) else Vector2.ZERO)


func begin(kind: String, t: Vector2i) -> void:
	what = kind
	now = KINDS[kind].new()
	now.game = game
	now.map = map
	now.world = world
	now.players = players
	now.foes = game.foes
	now.at = (Vector2(t) + Vector2(0.5, 0.6)) * TILE
	add_child(now)
	now.start()
	last = kind
	today[kind] = int(today.get(kind, 0)) + 1


func end() -> void:
	if now != null:
		remove_child(now)                # (at once: the next one's groups may have its groups' numbers)
		now.queue_free()
	now = null
	what = ""
	wait = EVERY


## Is it a time for one: day, nobody fighting, at a boss or under the hill, and no attack on?
func _quiet() -> bool:
	if LandLight.dark():
		today.clear()
		return false
	if game.foes == null or not game.foes.on or (game.night != null and game.night.attacked()) or (game.crown != null and game.crown.fighting()):
		return false
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p) or p.is_down or game.fight_near(i):
			return false
		var t := Nav.tile_of(p.global_position)
		if map.kind(t.x, t.y) == LandMap.FLOOR:
			return false
	return true


## A tile on the open moor ahead of player p that suits `kind`, out of everybody's sight. (-1, -1): none found this time.
func _ahead_of(p, kind: String) -> Vector2i:
	var i := players.find(p)
	var going: Vector2 = p.global_position - _was[i] if i < _was.size() else Vector2.ZERO
	for n in TRIES:
		var a := Sim.between(-0.9, 0.9) + going.angle() if going.length() > 40.0 else Sim.between(0.0, TAU)
		var at: Vector2 = p.global_position + Vector2.from_angle(a) * Sim.between(FAR[0], FAR[1]) * TILE
		var t := Nav.tile_of(at)
		at = Nav.middle_of(t)
		if not lonely(t) or not KINDS[kind].fits(self, t) or players.any(func(q): return is_instance_valid(q) and q.global_position.distance_to(at) < UNSEEN):
			continue
		var steps: int = game.foes.nav.steps(p.global_position, Nav.middle_of(t))
		if steps >= 0 and steps < 60:
			return t
	return Vector2i(-1, -1)


## Open moor, far from everything.
func lonely(t: Vector2i) -> bool:
	if not map.inside(t.x, t.y) or not map.walkable(t.x, t.y) or map.kind(t.x, t.y) == LandMap.FLOOR or walks.walk(t) < LONELY:
		return false
	var c := Vector2(t)
	if c.distance_to(Vector2(map.mouth)) < FROM_HOME:
		return false
	for name in map.sites:
		if (map.sites[name]["at"] as Vector2).distance_to(c) < OF_PLACE:
			return false
	for f in _groups():
		if str(f["what"]) in ["goblins", "hounds"] and (f["home"] as Vector2).distance_to(c) < OF_CAMP:
			return false
	for name in ["stashes", "sparks", "sites", "streams", "beacons", "cracks", "pages", "errands", "split"]:
		var o = game.get(name)
		if o != null and o.has_method("holds") and o.holds(t):
			return false
	return not by_a_base(c)


## Who lives where: as the land was made, and since the goblins split as it is now (goblin_split.gd).
func _groups() -> Array:
	return game.foes.plan if game.split != null and game.split.on else game.foe_groups


## Is anything somebody has built near tile `c`: a wall, a floor, a torch, a station, a thing put down?
func by_a_base(c: Vector2) -> bool:
	var homes = game.get("homes")
	if homes == null:
		return false
	for built: Dictionary in [homes.walls, homes.clads, homes.doors, homes.things, homes.benches, homes.tops, map.laid]:
		for k in built:
			if c.distance_to(Vector2(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE)) < OF_BASE:
				return true
	for k in homes.torches:                  # (a torch's number is its wall's times four, and its side)
		if c.distance_to(Vector2((int(k) / 4) % LandMap.SIZE, (int(k) / 4) / LandMap.SIZE)) < OF_BASE:
			return true
	return false


## Open ground `r` tiles each way.
func open_round(t: Vector2i, r: int) -> bool:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if not game.foes.nav.is_free(t + Vector2i(x, y)):
				return false
	return true


## The goblins' camp a thief at `t` would run for: not too near, not too far, and away from the players (world units; INF:
## none).
func camp_for(t: Vector2i) -> Vector2:
	var best := Vector2.INF
	var best_d := 80.0
	for f in _groups():
		if str(f["what"]) == "goblins" and not f.has("room") and str(f.get("side", "")) != "trade":
			var d := (f["home"] as Vector2).distance_to(Vector2(t))
			var past: bool = players.any(func(p): return (p.global_position / TILE).distance_to(f["home"]) < d + 3.0)
			if d >= 18.0 and d < best_d and not past:
				best = (f["home"] as Vector2) * TILE
				best_d = d
	return best


func world_data() -> Dictionary:
	return {"scenes": last}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return [what, last, snappedf(wait, 0.01)] + (now.net_state() if now != null else [])
