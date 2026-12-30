extends "res://scripts/highlands/critters/critter.gd"
## The critters that fly: butterflies and bees from flower to flower, a dragonfly over the water, moths round a light at
## night or flat against the wall of a cave (critters.gd). They come from off the screen and go off it again.

const WAYS := {                      # pace (world units a second), how high it goes, how much it bobs, seconds it sits, flowers it visits
	"butterfly_cream": {"pace": 36.0, "high": 22.0, "bob": 4.0, "sit": [2.0, 7.0], "visits": [3, 7]},
	"butterfly_blue": {"pace": 42.0, "high": 18.0, "bob": 4.0, "sit": [1.5, 5.0], "visits": [3, 7]},
	"bee": {"pace": 62.0, "high": 16.0, "bob": 1.5, "sit": [1.2, 3.5], "visits": [5, 12]},
	"moth": {"pace": 46.0, "high": 28.0, "bob": 4.0, "sit": [2.0, 4.0], "visits": [1, 1]},
	"dragonfly": {"pace": 210.0, "high": 15.0, "bob": 1.0, "sit": [0.5, 2.2], "visits": [14, 30]},
}
const SHY := 38.0                    # somebody this near a sitting one sends it up

var state := "fly"                   # fly, sit, round (a moth and its light), hover, off
var state_t := 0.0
var goal := {}                       # {at, lift}: the flower, the reed, the water
var visits := 0
var turn := 0.0                      # where it is on its way round a light
var wide := 14.0
var _way := Vector2.RIGHT
var _phase := 0.0
var _off := Vector2.RIGHT


func start() -> void:
	flies = true
	_phase = dice.randf() * TAU
	turn = dice.randf() * TAU
	var w: Dictionary = WAYS[kind]
	visits = dice.randi_range(w["visits"][0], w["visits"][1])
	goal = spot["goal"]
	if spot.get("on", "") == "wall":             # a moth asleep on a cave's wall
		state = "sit"
		state_t = INF
		shade = IN_SHADE
		flies = false
		sort = 0.5
	elif spot.get("there", false):                # it is there already (the first look at a place)
		feet = goal["at"]
		lift = float(goal["lift"])
		_arrive()
	else:
		lift = float(w["high"])
	_look()


func live(delta: float) -> void:
	state_t -= delta
	if is_time(0.2, delta):
		_look_about()
	match state:
		"fly", "off":
			_fly(delta)
		"round":
			_round(delta)
		"hover":
			lift = float(goal["lift"]) + sin(age * 7.0 + _phase) * 1.2
			if state_t <= 0.0:
				_next()
		"sit":
			if state_t <= 0.0:
				_next()
	_look()


func _look_about() -> void:
	if state == "off":
		return
	if c.out_of_hours(kind) and spot.get("on", "") != "wall":
		clear_off(feet - _way)
		return
	if state in ["sit", "round"] and not c.spots.holds(goal if spot.get("on", "") != "wall" else spot, feet):
		_up()
		return
	if state == "sit" and c.near(feet) < SHY:
		_up()


## Off whatever it sat on.
func _up() -> void:
	flies = true
	shade = 1.0
	sort = 0.0
	if spot.get("on", "") == "wall":
		spot = {"at": feet}
		goal = c.spots.light_near(feet)
		if goal.is_empty():
			clear_off(c.nearest(feet))
		else:
			state = "fly"
		return
	_next()


func clear_off(from: Vector2) -> void:
	if state == "off":
		return
	leaving = true
	flies = true
	shade = 1.0
	sort = 0.0
	state = "off"
	_off = (feet - from).normalized() if feet.distance_to(from) > 1.0 else Vector2.RIGHT.rotated(dice.randf() * TAU)


func _next() -> void:
	visits -= 1
	if visits <= 0 and kind != "moth":
		clear_off(feet - Vector2.RIGHT.rotated(dice.randf() * TAU))
		return
	var g: Dictionary = c.spots.next_goal(kind, feet, dice)
	if g.is_empty():
		clear_off(feet - Vector2.RIGHT.rotated(dice.randf() * TAU))
		return
	goal = g
	state = "fly"


func _arrive() -> void:
	var w: Dictionary = WAYS[kind]
	state_t = dice.randf_range(w["sit"][0], w["sit"][1])
	if kind == "moth":
		state = "round"
		turn = (feet - Vector2(goal["at"])).angle()
	elif kind == "dragonfly" and not goal.get("reed", false):
		state = "hover"
	else:
		state = "sit"
		feet = goal["at"]
		lift = float(goal["lift"])


## Never a straight line: it swings from side to side and bobs as it goes, and comes down only over what it is going to.
func _fly(delta: float) -> void:
	var w: Dictionary = WAYS[kind]
	var on := Vector2(goal["at"]) - feet if state == "fly" else _off * 200.0
	var d := on.length()
	var swing := 0.0 if kind == "dragonfly" else (0.35 if kind == "bee" else 0.95) * sin(age * 3.1 + _phase) * clampf(d / 40.0, 0.0, 1.0)
	var want := on.normalized().rotated(swing + sin(age * 7.3 + _phase * 2.0) * 0.3 * clampf(d / 40.0, 0.0, 1.0))
	_way = _way.lerp(want, minf(delta * 7.0, 1.0)) if kind != "dragonfly" else on.normalized()
	var pace: float = float(w["pace"]) * (1.35 if state == "off" else 1.0)
	feet += (_way * pace * delta).limit_length(maxf(d, 0.01))
	var high := float(w["high"]) + sin(age * 8.0 + _phase) * float(w["bob"])
	if state == "off":
		high += 30.0
	elif d < 34.0:
		high = lerpf(float(goal["lift"]), high, d / 34.0)
	lift = move_toward(lift, high, 46.0 * delta)
	if absf(_way.x) > 0.15:
		left = _way.x < 0.0
	if state == "fly" and d < 2.5 and absf(lift - float(goal["lift"])) < 4.0 or state == "fly" and kind == "moth" and d < 18.0:
		_arrive()


## A moth round its light: round and round, never the same ring, now and then right in at it.
func _round(delta: float) -> void:
	turn += delta * (2.6 + 1.4 * sin(age * 0.9 + _phase))
	wide = 13.0 + 8.0 * sin(age * 1.3 + _phase * 3.0)
	var ring := Vector2(goal["at"]) + Vector2(cos(turn) * wide, sin(turn) * wide * 0.45)
	feet = feet.move_toward(ring, 90.0 * delta)
	lift = move_toward(lift, float(goal["lift"]) + sin(age * 2.3 + _phase) * 7.0 + sin(age * 9.0) * 1.5, 50.0 * delta)


func _look() -> void:
	match kind:
		"dragonfly":
			show_move("sit" if state == "sit" else "hover")
		"moth":
			show_move("rest" if state == "sit" else "fly")
		_:
			show_move("sit" if state == "sit" else "fly")


func light_from() -> Vector2:
	return feet + Vector2(0, 5) if sort > 0.0 else feet
