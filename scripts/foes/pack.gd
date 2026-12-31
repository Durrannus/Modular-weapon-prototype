extends RefCounted
## One group of the Highlands' enemies: a pack of hounds, or some goblins together (version 43), or some of the moor's
## creatures (version 63: a NEUTRAL group, which only a blow wakes), or some wildlife (version 85: neutral too, but a
## player coming within one's `shy` sets them off, and they run).
##
## It has a home (the open place it lives in). Until one of it sees a player it is CALM: everyone goes about its day
## round home (version 79, foe.gd: wandering, sitting, busy; one busy, sitting or asleep sees less far, `wary`).
## When one of them sees or hears a player, or is hit, the whole group is ALERT and fights. When every player has
## gone far enough from its home, it gives up: everyone walks back, gets their health back, and whatever came in
## the middle of the fight (bats, hounds that answered a howl) goes.

const SIGHT := 300.0           # how far one of them sees a player, with no rock between (world units; a tile is 32)
const HEAR := 110.0            # this close it notices you even round a corner
const LEASH := 640.0           # every player this far from its home, and it gives up...
const LEASH_NEAR := 380.0      # ...unless one of them still has a player this close
const GIVE_UP := 1.5           # seconds of that before it does
const LOOK_EVERY := 0.2
## The night (version 73, night.gd): in the dark everyone of the land's groups sees and hears `sight_share` times as
## far, and a neutral group (the moor's creatures) is `wild`: it wakes at the sight of a player like any other. The
## Scrapyard's rooms (a group with a "room") are under a roof and see as by day.
static var sight_share := 1.0
static var wild := false
const WAVES := 300.0           # a friend waves at somebody this near
const DUCKS := 110.0           # and one of the market's ducks from a blow swung this near
const Creature := preload("res://scripts/foes/creature.gd")
const Heard := preload("res://scripts/highlands/noise.gd")

var id := 0
var home := Vector2.ZERO       # world units
var reach := 200.0             # about how far its open place goes from its home (world units)
var members: Array = []        # everyone of it there is right now (the foes' own nodes), those called in too
var plan := {}                 # its entry in the map's plan (foe_plan.gd)
var alert := false
var fight_time := 0.0          # seconds since it last became alert
var howls := 0                 # how many times its leader has called hounds in this fight
var cover: Array = []          # what a slinger can throw from behind: [[the thing's middle (world), its half width]]
var nav = null
var inside := Rect2()          # a Scrapyard room's group (world units): it sees, hears and hunts only who is in here (none: everybody)
var haven := Rect2()           # whoever is in here is left alone, by everybody (the goblins' market)
var feud := false              # at odds with another group (scenes/rivals.gd): it fights on with no player near
var poked := false             # one of a room's group was hit while nobody it could fight was in there: from outside the gate (crown.gd shuts it)
## The moor's creatures (version 63, creature.gd): seeing or hearing a player wakes nothing, only a blow does, and
## they settle again once nobody has hit any of them for a while and nobody stands near (Creature.SETTLE, SETTLE_GAP).
var neutral := false
var since_hit := 0.0           # seconds since one of it was last hit (a neutral group)
## Since the goblins split (goblin_split.gd): whose it is, "brute", "shaman" or "trade" ("": nobody's), how it feels about the
## players, "hostile", "wary" or "friendly", and what its goblins wear (foe.gd: always the gang's own colour, whatever it feels: Darren, 31 December 2026, "Don't make them turn paler").
var side := ""
var mood := "hostile"
var cloth := ""
## How far the goblins have grown (goblin_split.gd `step`): each step gives them this much more health and harder blows, of what they
## began with (`grown`; foe.gd `toughen`, foe_harm.gd), one more goblin a band, and another metal over their scrap.
var step := 0
static var STEP_HP := 0.25
static var STEP_HIT := 0.10
static var FEUD_NEAR := 288.0  # while two gangs fight each other, one that hates you is after a player this near (nine tiles) as well
static var WARY_NEAR := 192.0  # a wary one goes for a player this near (six tiles); one within WATCHES it stands and watches, its weapon up
const WATCHES := 400.0
var _hello := false            # it has waved at whoever is here
var _far := 0.0
var _look := 0.0
var _up: Array = []            # the players standing, this tick


## Whose it is from now on and how it feels: "friendly" fights only who hits it, "trade" nobody.
func turn(to: String, how := "hostile") -> void:
	side = to
	mood = "friendly" if to == "trade" else how
	cloth = {"trade": "market", "shaman": "blue", "brute": "red"}.get(to, "")
	neutral = mood == "friendly"
	if mood != "hostile":
		alert = false
		feud = false
		_far = 0.0


## How far one of them has grown: a camp's hound has not.
func grown(e) -> int:
	return 0 if "hound" in str(e.kind) else step


func grow(to: int) -> void:
	step = to
	for e in members:
		e.toughen()


## Does it leave the players alone: friends, unless one of them hit it?
func spares() -> bool:
	return mood == "friendly" and (feud or not alert)


## How far off player p seems to it: farther than they are with bracken in them (brews.gd).
func _off(e, p) -> float:
	return e.global_position.distance_to(p.global_position) / maxf(float(p.get("seen_foes") if p.get("seen_foes") != null else 1.0), 0.01)


## Wary: whoever comes near is stared at, and near enough, gone for.
func _guard() -> void:
	for e in members:
		if e.summoned or e.held:
			continue
		var near := INF
		var who = null
		for p in _up:
			var d: float = _off(e, p)
			if d < near:
				near = d
				who = p
		if who == null or near > WATCHES or nav != null and not nav.sees(e.global_position, who.global_position):
			continue
		if near < WARY_NEAR:
			wake()
			return
		e.watch(who.global_position)


## Friends wave at whoever comes, once for every time somebody comes: one of a gang's camp, two of the market's.
func _greet() -> void:
	var near := INF
	var who = null
	for p in _up:
		for e in members:
			var d: float = e.global_position.distance_to(p.global_position)
			if d < near:
				near = d
				who = p
	if near > WAVES:
		_hello = _hello and near < WAVES + 200.0
		return
	if _hello:
		return
	_hello = true
	var by := members.filter(func(e): return e.has_method("wave_at") and e.can_wave())
	by.sort_custom(func(a, b): return a.global_position.distance_squared_to(who.global_position) < b.global_position.distance_squared_to(who.global_position))
	for e in by.slice(0, 2 if side == "trade" else 1):
		e.wave_at(who.global_position)


## The market's goblins fight nobody and nothing hurts them (foes.gd). A blow swung beside one makes him duck.
func _duck() -> void:
	for p in _up:
		if p.current_step >= 0:
			for e in members:
				if e.global_position.distance_to(p.global_position) < DUCKS:
					e.duck()


## The wildlife and the capercaillie (version 85, wild.gd): a neutral group that the sight of a player, or since version
## 142 any noise one of them hears (noise.gd), sets off without a blow.
func _shy() -> void:
	for e in members:
		var near := _shy_of(e)
		if near <= 0.0 or e.held:
			continue
		if Heard.heard(e.global_position) != Vector2.INF:
			wake()
			return
		for p in _up:
			var d: float = e.global_position.distance_to(p.global_position)
			if d < near * float(p.get("seen_wild") if p.get("seen_wild") != null else 1.0) and (nav == null or nav.sees(e.global_position, p.global_position)):
				wake()
				return


## How near a player may come before this one runs from the sight of them (0: it does not).
static func _shy_of(e) -> float:
	return float(e.get("shy")) if e.get("shy") != null else 0.0


## It notices somebody. `hit`: the one of it that was hit, if that is how (it is not startled; the others are).
func wake(hit = null) -> void:
	if mood == "friendly" and hit == null:
		return                     # (nothing but a blow)
	if hit != null and inside.size.x > 0.0 and _up.is_empty():
		poked = true
	if not alert:
		alert = true
		fight_time = 0.0
		howls = 0
		for e in members:
			if is_instance_valid(e) and not e.dead and e.has_method("noticed"):
				e.noticed(e == hit)
	_far = 0.0
	since_hit = 0.0


## Is it after the players? (Alert, and not just a flock of something timid running off: then a waystone still
## works, folk.gd.)
func hunting() -> bool:
	return alert and members.any(func(e): return is_instance_valid(e) and not e.dead and e.get("timid") != true)


func living() -> Array:
	var out: Array = []
	for e in members:
		if is_instance_valid(e) and not e.dead:
			out.append(e)
	return out


func tick(delta: float, players: Array) -> void:
	members = members.filter(func(e): return is_instance_valid(e) and not e.dead)
	var up: Array = []
	for p in players:
		if is_instance_valid(p) and not p.is_down and p.is_in_group("player") and p.knocked_out_timer <= 0.0 \
				and (inside.size.x <= 0.0 or inside.has_point(p.global_position)) and (side == "trade" or haven.size.x <= 0.0 or not haven.has_point(p.global_position)):
			up.append(p)
	_up = up
	if alert:
		fight_time += delta
		var gone := not feud
		for p in up:
			if p.global_position.distance_to(home) < maxf(LEASH, reach + 320.0):
				gone = false
			for e in members:
				if not e.summoned and e.global_position.distance_to(p.global_position) < LEASH_NEAR and e.global_position.distance_to(home) < LEASH * 1.5:
					gone = false
		_far = _far + delta if gone else 0.0
		if neutral:
			# A neutral group settles once it has been left alone a while, with nobody standing near any of it.
			since_hit += delta
			if since_hit >= float(Creature.SETTLE):
				var near := false
				for p in up:
					for e in members:
						if e.global_position.distance_to(p.global_position) < maxf(float(Creature.SETTLE_GAP), _shy_of(e) + 20.0):
							near = true
				if not near:
					_far = GIVE_UP
		if _far >= GIVE_UP or members.is_empty():
			alert = false
			_far = 0.0
		return
	if plan.get("left", false):
		return                     # (a hunting pack that gave up, night.gd: it goes, and only a blow wakes it)
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	if mood == "wary":
		_guard()
		return
	if neutral:
		_look *= 0.5
		_shy()
		if mood == "friendly":
			_greet()
			if side == "trade":
				_duck()
			return
		if alert or not wild:
			return
	var share := 1.0 if plan.has("room") else sight_share
	for e in members:
		if e.summoned or e.held:
			continue
		var s: float = share * (e.wary() if e.has_method("wary") else 1.0)
		for p in up:
			var d: float = _off(e, p)
			if d < HEAR * s or (d < SIGHT * s and (nav == null or nav.sees(e.global_position, p.global_position))):
				wake()
				return
