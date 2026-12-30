extends "res://scripts/highlands/critters/critter.gd"
## The critters on legs: a few small birds pecking about together, a frog by the water, a white mouse in the snow
## (critters.gd). Come near and the birds are all up at once and away off the screen, the frog is in the water with a
## ring where it went, and the mouse is off over the snow.

const SHY := {"bird": 125.0, "frog": 66.0, "mouse": 130.0}
const HOP := {"bird": [9.0, 4.0, 0.16], "frog": [14.0, 7.0, 0.27]}     # how far, how high, how long
const RING := 0.8                    # seconds the ring on the water takes to go
const DASH := 100.0

var state := "stand"                 # stand, peck, hop, run, fly, ring
var state_t := 0.0
var flock: Array = []                # the birds it is with, itself too
var to := Vector2.ZERO
var from := Vector2.ZERO
var into := false                    # this hop ends in the water
var _way := Vector2.RIGHT
var _bold := 0.0


func start() -> void:
	left = dice.randf() < 0.5
	state_t = dice.randf_range(0.2, 2.0)
	flock = spot.get("flock", [self])
	_bold = dice.randf_range(0.85, 1.15)
	_look()


func live(delta: float) -> void:
	state_t -= delta
	if is_time(0.12, delta) and not leaving:
		if c.near(feet) < float(SHY[kind]) * _bold or c.spots.barred(c.tile_of(feet)):
			clear_off(c.nearest(feet))
	match state:
		"stand", "peck":
			if state_t <= 0.0:
				_next()
		"hop":
			_hop()
		"run":
			_run(delta)
		"fly":
			feet += _way * 165.0 * delta
			lift += 62.0 * delta
		"ring":
			done = state_t <= 0.0
	_look()


func clear_off(where: Vector2) -> void:
	if leaving:
		return
	if kind == "bird":
		for b in flock:
			if is_instance_valid(b):
				b.fly_off(where)
		return
	leaving = true
	from = where
	if kind == "frog":
		if state != "hop":
			_leap(c.spots.water_by(feet, 40.0), true)
	else:
		_dash()


## (The first one up takes the others with it, each a moment later than the last.)
func fly_off(where: Vector2) -> void:
	if leaving:
		return
	leaving = true
	flies = true
	state = "fly"
	_way = (feet - where).normalized() if feet.distance_to(where) > 1.0 else Vector2.RIGHT
	_way = (_way + Vector2(0, -0.25)).normalized().rotated(dice.randf_range(-0.3, 0.3))
	left = _way.x < 0.0


func _next() -> void:
	if kind == "mouse":
		_dash()
		return
	if kind == "bird" and dice.randf() < 0.55:
		state = "stand" if state == "peck" else "peck"
		state_t = dice.randf_range(0.5, 2.2)
		return
	for k in 5:
		var at := feet + Vector2(HOP[kind][0], 0.0).rotated(dice.randf() * TAU) * Vector2(1.0, 0.6)
		if at.distance_to(spot["at"]) < 46.0 and c.spots.open_way(at, feet):
			_leap(at, false)
			return
	state = "stand"
	state_t = 1.0


func _leap(at: Vector2, water: bool) -> void:
	if at == Vector2.INF:
		at = c.spots.way_off(feet, from, 14.0, dice)
		water = false
	from = feet
	to = at
	into = water
	left = to.x < feet.x
	state = "hop"
	state_t = HOP[kind][2]
	_move_t = 0.0


func _hop() -> void:
	var h: Array = HOP[kind]
	var long := maxf(from.distance_to(to) / float(h[0]), 1.0)       # (a leap for the water is as long as it has to be)
	var k := clampf(1.0 - state_t / float(h[2]), 0.0, 1.0)
	feet = from.lerp(to, k)
	lift = sin(k * PI) * float(h[1]) * minf(long, 1.8)
	if k < 1.0:
		return
	lift = 0.0
	if into:
		state = "ring"
		state_t = RING
	elif leaving:
		_leap(c.spots.water_by(feet, 40.0), true)
	else:
		state = "stand"
		state_t = dice.randf_range(0.3, 1.6) if kind == "bird" else dice.randf_range(2.0, 7.0)


func _dash() -> void:
	state = "run"
	if leaving or dice.randf() < 0.2:
		leaving = true
		to = c.spots.way_off(feet, c.nearest(feet), 140.0, dice)
	else:
		to = feet
		for k in 6:
			var at := feet + Vector2(dice.randf_range(40.0, 110.0), 0.0).rotated(dice.randf() * TAU) * Vector2(1.0, 0.7)
			if c.spots.snowy(at) and c.spots.open_way(at, feet):
				to = at
				break
	left = to.x < feet.x


func _run(delta: float) -> void:
	feet = feet.move_toward(to, DASH * (1.25 if leaving else 1.0) * delta)
	if feet.distance_to(to) > 0.5:
		return
	if leaving:
		_dash()
		return
	state = "stand"
	state_t = dice.randf_range(0.8, 3.5)


func _look() -> void:
	match state:
		"peck", "hop", "run", "fly":
			show_move(state)
		"ring":
			move = ""
		_:
			show_move("stand" if kind == "bird" else "sit")


func place() -> void:
	if state != "ring":
		super.place()
		return
	position = Vector2(feet.x, feet.y - SORT_BIAS)
	queue_redraw()


func frame() -> int:
	return super.frame() if move != "" else 0


func _draw() -> void:
	if state != "ring":
		super._draw()
		return
	var k := 1.0 - clampf(state_t / RING, 0.0, 1.0)
	for ring in [0.0, 0.3]:
		var r: float = (k - ring) * 13.0
		if r < 1.0:
			continue
		var n := int(r * 4.0) + 8
		var last := Vector2.INF
		for i in n:                          # (a pixel at a time, like the rest of the water)
			var at := (Vector2(cos(TAU * i / n), 0.45 * sin(TAU * i / n)) * r + Vector2(0, SORT_BIAS)).snapped(Vector2(PX, PX))
			if at != last:
				draw_rect(Rect2(at, Vector2(PX, PX)), Color(0.80, 0.88, 0.93, 0.6 * (1.0 - k)))
			last = at
