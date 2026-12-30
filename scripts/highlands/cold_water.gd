extends RefCounted
## Whoever is in icy water (Darren, 29 December 2026: "it just pushed you off. it should partly submerge you and make you
## take damage"). Made by den_rooms.gd (`cold`), which says each tick who stands where the water is open.
##
## They are in it to the waist (player.gd `sunk`), walk at PACE of their speed, can neither strike nor dodge, and lose
## health when they go in and each second after. Walking on to firm ground, or on to ice that still holds, is climbing
## out. The cold alone never knocks anybody out (Claude's, as before).

const Art := preload("res://scripts/art.gd")
const Sounds := preload("res://scripts/sounds.gd")

## The lab's. (What going in costs is den_rooms.gd's COLD.)
static var AGAIN := 3.0              # health lost each further second in the water
static var PACE := 0.42              # how fast they get along in it, against walking

const DEEP := 24.0                   # how far they go down (world units)
const DOWN_PACE := 190.0             # ... and how fast they go down and come up again (world units a second)
const FOOT := 14.0                   # a player's feet lie this far under where they are (SORT_BIAS)

var rooms                            # den_rooms.gd
var _in := {}                        # player number -> seconds in the water
var _rings := {}                     # player number -> the two nodes that draw the water round them


func setup(rooms_) -> void:
	rooms = rooms_


func is_in(i: int) -> bool:
	return _in.has(i)


## Is anybody in the water here or right beside it?
func near(t: Vector2i) -> bool:
	for i: int in _in:
		var p = rooms.players[i]
		if is_instance_valid(p) and (rooms._tile(p.global_position + Vector2(0, FOOT)) - t).length_squared() <= 2:
			return true
	return false


func tick(i: int, p, water: bool, delta: float) -> void:
	if water and (is_in(i) or not p.dodging()):
		if not is_in(i):
			_in[i] = 0.0
			_bite(p, float(rooms.COLD))
			rooms.den.tell(rooms.SAYS["ice"])
			Sounds.say(rooms.game, "acid_splash", 0.8, 0.0, p.global_position)
			_show(i, p)
		var was: float = _in[i]
		_in[i] = was + delta
		if floori(was) != floori(was + delta):
			_bite(p, float(AGAIN))
			Sounds.say(rooms.game, "acid_splash", 1.1, -12.0, p.global_position)
		p.burden = float(PACE)
		p.hands_full = true
	elif is_in(i):
		_in.erase(i)
		p.burden = 1.0
		p.hands_full = false
		Sounds.say(rooms.game, "acid_splash", 1.3, -8.0, p.global_position)
	if is_in(i) or p.sunk > 0.0:
		p.sunk = move_toward(p.sunk, DEEP if is_in(i) else 0.0, DOWN_PACE * delta)
		_cut(p, p.sunk > 0.0)
	_tick_rings(i, p)


func _bite(p, much: float) -> void:
	var hurt := minf(much, p.hp - 1.0)
	if hurt > 0.0 and not p.is_down:
		p.take_damage(hurt)


## Nothing of them is drawn under the water's top.
func _cut(p, on: bool) -> void:
	var rid: RID = p.get_canvas_item()
	RenderingServer.canvas_item_set_custom_rect(rid, on, Rect2(-300, -400, 600, 400 + FOOT))
	RenderingServer.canvas_item_set_clip(rid, on)      # (and again by the player's own _draw)


# --- The water round them ---------------------------------------------------------------------------------------------

func _show(i: int, p) -> void:
	if _rings.has(i):
		return
	var back = rooms._lay(p.global_position, func(n): rooms._put(n, "ripple_%d" % (int(rooms.clock * 5.0) % 4), Vector2.ZERO), -6)
	var front = rooms._stand(p.global_position, func(n):
		for x in range(-9, 9):
			if posmod(x * 7 + int(rooms.clock * 6.0) * 3, 5) > 1:
				n.draw_rect(Rect2(Vector2(float(x), -1.0 - float(posmod(x + int(rooms.clock * 5.0), 2))) * Art.NEW_PX, Vector2(1, 1) * Art.NEW_PX * 1.02), Color("#96ced8")))
	_rings[i] = [back, front]


func _tick_rings(i: int, p) -> void:
	if not _rings.has(i):
		return
	for n in _rings[i]:
		if not is_in(i) and p.sunk <= 0.0:
			n.queue_free()
			continue
		n.global_position = (p.global_position + Vector2(0, FOOT)).snapped(Vector2(Art.NEW_PX, Art.NEW_PX)) + Vector2(0, 0.5)
		n.queue_redraw()
	if not is_in(i) and p.sunk <= 0.0:
		_rings.erase(i)


## Online: what must be the same on both computers.
func net_state() -> Array:
	return [_in.keys(), _in.values()]
