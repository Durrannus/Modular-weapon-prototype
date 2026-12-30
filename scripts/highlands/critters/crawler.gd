extends "res://scripts/highlands/critters/critter.gd"
## The critters that crawl: beetles, snails, spiders, woodlice and, by night, glow-worms (critters.gd). On a boulder, up a
## rock face or over the ground, a little way at a time with a stop between. A beetle or a spider you come close to
## hides behind its boulder; a woodlouse rolls into a ball; a spider on a thread runs up it. Dig the rock away behind
## one on a face and it falls, and scuttles off.

const WAYS := {                      # pace and a rush in the picture's pixels a second; how far it goes at a time; seconds it stops
	"beetle": {"pace": 6.0, "rush": 22.0, "far": [6.0, 22.0], "stop": [0.5, 3.5]},
	"snail": {"pace": 1.0, "rush": 1.0, "far": [4.0, 12.0], "stop": [1.0, 5.0]},
	"spider": {"pace": 34.0, "rush": 60.0, "far": [8.0, 26.0], "stop": [0.8, 5.0]},
	"woodlouse": {"pace": 9.0, "rush": 20.0, "far": [8.0, 30.0], "stop": [0.3, 2.0]},
	"glow_worm": {"pace": 0.8, "rush": 0.8, "far": [3.0, 8.0], "stop": [4.0, 14.0]},
}
const SHY := 46.0                    # somebody this near sends it hiding (world units)
const BALL := 44.0
const DULLS := 70.0                  # a glow-worm dims while somebody is this near
const CALM := 110.0                  # and it comes out again once nobody is within this
const FALL := 420.0

var on := "ground"                   # ground, wall (a boulder or a rock face), thread
var box := Rect2()                   # on a wall: how far it may go, in x and height
var flat := true                     # it lies on something flat (else the whole of its back is seen)
var state := "stop"                  # stop, go, hide, hidden, fall, ball, up
var state_t := 0.0
var to := Vector2.ZERO               # x and height on a wall; a place on the ground
var fast := false
var fell := 0.0
var glow: Sprite2D
var _low := 0.0                      # a thread's end


func start() -> void:
	on = str(spot["on"])
	box = spot.get("box", Rect2())
	flat = bool(spot.get("flat", true))
	shade = 1.0 if flat else IN_SHADE
	sort = 0.5 if on != "ground" else 0.0
	left = dice.randf() < 0.5
	state_t = dice.randf_range(0.0, 2.0)
	if on == "thread":
		to.y = dice.randf_range(12.0, 24.0)
	if kind == "glow_worm":
		glow = Sprite2D.new()
		glow.texture = Art.texture("critters/glow_worm_glow.png")
		glow.scale = Vector2(PX, PX)
		glow.show_behind_parent = true
		glow.modulate.a = 0.0
		add_child(glow)
	_look()


func live(delta: float) -> void:
	state_t -= delta
	if is_time(0.25, delta):
		_look_about()
	match state:
		"stop":
			if state_t <= 0.0:
				_set_off()
		"go", "hide":
			_go(delta)
		"hidden":
			if state_t <= 0.0 and c.near(feet) > CALM:
				_come_out()
		"fall":
			fell += FALL * delta
			lift -= fell * delta
			if lift <= 0.0:
				lift = 0.0
				_on_the_ground(c.nearest(feet))
		"ball":
			if state_t <= 0.0 and c.near(feet) > BALL:
				state = "stop"
				state_t = 0.4
		"up", "hang":
			_hang(delta)
	_look()
	if glow != null:
		_shine(delta)


# --- What goes on round it -------------------------------------------------------------------------------------------

func _look_about() -> void:
	if state == "fall":
		return
	if on != "ground" and not c.spots.holds(spot, feet):
		_fall()
		return
	if on == "ground" and not leaving and c.spots.barred(c.tile_of(feet)):
		clear_off(feet + Vector2(0, 10))
		return
	var d: float = c.near(feet - Vector2(0, lift))
	if kind == "woodlouse" and on == "ground" and d < BALL and state != "ball":
		state = "ball"
		state_t = dice.randf_range(1.5, 3.5)
	elif on == "thread" and d < SHY + 10.0 and state != "up":
		state = "up"
	elif kind in ["beetle", "spider"] and on == "wall" and d < SHY and not state in ["hide", "hidden"]:
		_hide()


func _fall() -> void:
	state = "fall"
	fell = 0.0
	sort = 1.0
	on = "ground"


func _on_the_ground(from: Vector2) -> void:
	on = "ground"
	flat = true
	shade = 1.0
	sort = 0.0
	state = "stop"
	clear_off(from)


func clear_off(from: Vector2) -> void:
	if kind in ["snail", "glow_worm"] and on != "ground" or state == "fall":
		return                               # (nobody ever saw a snail hurry)
	if on == "wall":
		_hide()
		return
	if on == "thread":
		state = "up"
		return
	leaving = true
	fast = true
	state = "go"
	to = c.spots.way_off(feet, from, 60.0, dice)


## Behind its boulder, or along the rock out of your way.
func _hide() -> void:
	fast = true
	if spot.has("edge"):
		state = "hide"
		to = Vector2(clampf(feet.x, spot["edge"][0], spot["edge"][1]), float(spot["edge"][2]))
		return
	state = "go"
	var away := 1.0 if feet.x > c.nearest(feet).x else -1.0
	to = Vector2(clampf(feet.x + away * 40.0, box.position.x, box.end.x), lift)
	if absf(to.x - feet.x) < 6.0:
		to = Vector2(feet.x, box.end.y)


func _come_out() -> void:
	sort = 0.5
	fast = false
	state = "go"
	to = Vector2(clampf(feet.x, box.position.x, box.end.x), dice.randf_range(box.position.y, box.end.y))


# --- Getting about ------------------------------------------------------------------------------------------------

func _set_off() -> void:
	var w: Dictionary = WAYS[kind]
	var far := dice.randf_range(w["far"][0], w["far"][1]) * PX
	state = "go"
	fast = leaving
	if on == "wall":
		# Along or up and down, never slantwise: its pictures are one or the other.
		var up := dice.randf() < 0.4 and box.size.y > 5.0
		var by := far if dice.randf() < 0.5 else -far
		to = Vector2(feet.x, clampf(lift + by, box.position.y, box.end.y)) if up else Vector2(clampf(feet.x + by, box.position.x, box.end.x), lift)
		return
	if on == "thread":
		state = "hang"
		to.y = dice.randf_range(12.0, 26.0)
		return
	if leaving:
		to = c.spots.way_off(feet, c.nearest(feet), 60.0, dice)
		return
	for k in 4:
		to = feet + Vector2(far, 0.0).rotated(dice.randf() * TAU) * Vector2(1.0, 0.7)
		if c.spots.open_way(to, feet):
			return
	to = feet


func _go(delta: float) -> void:
	var w: Dictionary = WAYS[kind]
	var pace: float = (w["rush"] if fast else w["pace"]) * PX * delta
	var here := Vector2(feet.x, lift) if on == "wall" else feet
	var next := here.move_toward(to, pace)
	var way := next - here
	if absf(way.x) > 0.01:
		left = way.x < 0.0
	_face_up = absf(way.y) > absf(way.x) * 1.2 if way.length() > 0.001 else _face_up
	if _face_up:
		down = way.y < 0.0 if on == "wall" else way.y > 0.0
	if on == "wall":
		feet.x = next.x
		lift = next.y
	else:
		feet = next
	if next.distance_to(to) > 0.05:
		return
	if state == "hide":
		state = "hidden"
		state_t = dice.randf_range(6.0, 14.0)
		sort = -0.5
		lift -= 7.0                          # (over the back edge and down behind it)
		return
	state = "stop"
	fast = false
	state_t = 0.0 if leaving else dice.randf_range(w["stop"][0], w["stop"][1])


var _face_up := false


func _hang(delta: float) -> void:
	var top: float = spot["top"]
	var aim := top if state == "up" else to.y
	lift = move_toward(lift, aim, (60.0 if state == "up" else 7.0) * PX * delta)
	if absf(lift - aim) > 0.05:
		return
	if state == "up":
		on = "wall"
		_hide()
		return
	state = "stop"
	state_t = dice.randf_range(2.0, 6.0)


# --- How it looks ----------------------------------------------------------------------------------------------------

## The picture for how it lies and which way it goes: standing still, the last one, not moving its legs.
func _look() -> void:
	if state == "ball":
		show_move("ball")
		return
	if on == "thread":
		show_move("thread")
		down = false
		return
	var up: bool = _face_up and not (flat and c.book[kind].has("top") and not c.book[kind].has("top_up"))
	var m := ("top_up" if flat else "face_up") if up else ("top" if flat else "face")
	if not c.book[kind].has(m):
		m = "face" if c.book[kind].has("face") and not flat else "top"
		up = false
	if not up:
		down = false
	show_move(m)
	if state in ["stop", "hidden"] and kind != "glow_worm":
		_move_t = 0.0


func light_from() -> Vector2:
	return feet + Vector2(0, 5) if on != "ground" else feet


func _shine(delta: float) -> void:
	var want: float = clampf(c.night() * 2.0 - 0.8, 0.0, 1.0)
	if c.near(feet) < DULLS:
		want *= 0.15
	want *= 0.85 + 0.15 * sin(age * 1.7)
	glow.modulate.a = move_toward(glow.modulate.a, want, delta * 0.7)
	glow.position = drawn_at() - position


func extra_look():
	return roundi(float(spot.get("top", 0.0)) - lift) if on == "thread" else 0


func draw_extra(at: Vector2) -> void:
	if on == "thread":
		var long := roundf((float(spot["top"]) - lift) / PX) * PX
		draw_rect(Rect2(at + Vector2(0, -long), Vector2(PX, maxf(long - 2.0 * PX, 0.0))), Color(0.62, 0.64, 0.68, 0.75))
