extends RefCounted
## What can be heard on the land (version 142; Darren, 22 December: "animals need to be scared of you, and attempt to
## run away on sight or noise"). A tool's blow, a swing of a weapon and a player's own steps are each heard so far,
## rock or no rock. Only the animals listen (pack.gd's shy groups, herd.gd). (The distances are Claude's.)

static var WORK := 400.0         # a pickaxe, an axe or a mallet landing its blow, heard this far (world units; a tile is 32)
static var BLOW := 350.0         # a weapon swung, or an arrow or bolt loosed
static var STEPS := 110.0        # somebody walking
const LASTS := 0.4               # seconds a blow of a tool is heard

static var made: Array = []      # [[where, how far, seconds left], ...]


static func make(at: Vector2, reach: float, seconds := LASTS) -> void:
	made.append([at, reach, seconds])


## Once a tick: old sounds go, and what each player is doing now is heard.
static func tick(delta: float, players: Array) -> void:
	for n in made:
		n[2] -= delta
	made = made.filter(func(n): return n[2] > 0.0)
	for p in players:
		if not is_instance_valid(p) or p.is_down:
			continue
		if p.current_step >= 0:
			make(p.global_position, BLOW, delta * 0.5)
		elif p.walk_vel.length() > 30.0 and not p.unheard:
			make(p.global_position, STEPS * p.seen_wild, delta * 0.5)


## Where the sound heard here comes from (the nearest), or INF: nothing is heard.
static func heard(at: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for n in made:
		var d := at.distance_to(n[0])
		if d < float(n[1]) and d < best_d:
			best_d = d
			best = n[0]
	return best


static func clear() -> void:
	made = []
