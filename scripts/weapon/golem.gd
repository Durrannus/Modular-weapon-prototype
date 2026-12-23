extends CharacterBody2D
## The Geode Crystal's stone golem (unique_fx.gd, which makes it): it gathers itself out of stones beside the player,
## goes after what they are fighting, brings both fists down on it, and falls to pieces after ten seconds. Nothing can
## hurt it and no enemy ever turns to it: it is in no group anybody looks through, and it is in nobody's way.
##
## Its pictures are a stand-in (tools/new_art/make_uniques.py, art/uniques/golem.png): seen from the front, the side and
## behind. It is a child of the world, so the land's light falls on it as on everybody.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")

static var PACE := 175.0
static var REST := 0.35              # between two blows

const REACH := 26.0                  # from its middle to the edge of what it hits
const LEASH := 380.0                 # it goes no further than this from the player
const LOST := 620.0                  # further off than this it gathers itself beside them again
const HEEL := 46.0                   # with nobody to fight it stands this near them
const FEET := 14.0                   # its feet under its middle (world units)

var owner_fx = null
var player = null
var life := 10.0
var mode := "form"                   # form, stand, walk, punch, crumble
var t := 0.0                         # seconds in this mode
var rest := 0.0
var facing := Vector2.DOWN
var foe = null
var _hit := false
var _way := PackedVector2Array()
var _way_k := 0
var _way_t := 0.0
var _held := 0.0                     # seconds without headway
var _side_t := 0.0                   # seconds left of a step aside, and to which side
var _side := 1.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 4                # (walls only)
	var c := CircleShape2D.new()
	c.radius = 9.0
	var s := CollisionShape2D.new()
	s.shape = c
	add_child(s)


static func book() -> Dictionary:
	return Art.json("uniques/golem.json")


static func length_of(strip: String) -> float:
	var s: Dictionary = book().get("strips", {}).get(strip, {})
	return float(s.get("frames", 6)) / float(s.get("fps", 10))


func _nav():
	var g = player.get("roles")
	g = g.get("game") if g != null else null
	return g.foes.nav if g != null and "foes" in g and g.foes != null else null


## An open spot beside the player: the side they do not look to first.
func beside() -> Vector2:
	var side := -1.0 if float(player.aim_dir.x) > 0.0 else 1.0
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	for off: Vector2 in [Vector2(side, 0.2), Vector2(-side, 0.2), Vector2(0.0, 1.0), Vector2(0.0, -1.0)]:
		var to: Vector2 = player.global_position + off * 34.0
		if space.intersect_ray(PhysicsRayQueryParameters2D.create(player.global_position, to + off * 9.0, 4)).is_empty():
			return to
	return player.global_position


func _be(to: String) -> void:
	mode = to
	t = 0.0
	_hit = false


func crumble() -> void:
	if mode != "crumble":
		_be("crumble")
		Sfx.play(self, "thud", -9.0, 0.7)
		UniqueFx.Bits.chips(get_parent(), global_position + Vector2(0, FEET), 10, true)


func _physics_process(delta: float) -> void:
	t += delta
	if not is_instance_valid(player):
		queue_free()
		return
	if mode == "crumble":
		if t >= length_of("crumble") + 1.2:
			owner_fx.golem_gone()
			queue_free()
		return
	if mode == "form":
		if t >= length_of("form"):
			_be("stand")
		return
	life -= delta
	if life <= 0.0:
		crumble()
		return
	rest = maxf(rest - delta, 0.0)
	if mode == "punch":
		var strip: Dictionary = book().get("strips", {}).get("punch", {})
		if not _hit and t >= float(strip.get("hit", 3)) / float(strip.get("fps", 10)):
			_hit = true
			_blow()
		if t >= length_of("punch"):
			rest = REST
			_be("stand")
		return
	if global_position.distance_to(player.global_position) > LOST:
		global_position = beside()
		reset_physics_interpolation()
		_be("form")
		return
	foe = owner_fx.golem_foe(global_position, LEASH)
	if foe != null:
		var off: Vector2 = foe.global_position - global_position
		if off.length() <= REACH + float(foe.radius):
			_face(off)
			_go(Vector2.ZERO)
			if rest <= 0.0:
				_be("punch")
			return
		_go(_to(foe.global_position, delta) * PACE)
		return
	var back: Vector2 = player.global_position - global_position
	_go(_to(player.global_position, delta) * PACE if back.length() > HEEL * (1.0 if mode == "walk" else 1.5) else Vector2.ZERO)


## Which way to go to get to `to`: straight there, or by the land's own way round rock where it has one. Held up by
## something narrow (a pine's trunk may stand in the middle of a tile that is free: nav.gd `BROAD`) he steps aside.
func _to(to: Vector2, delta: float) -> Vector2:
	var d := _way_to(to, delta)
	if mode == "walk" and get_real_velocity().length() < PACE * 0.3:
		_held += delta
	else:
		_held = maxf(_held - delta * 2.0, 0.0)
	if _held > 0.3:
		_held = 0.0
		_side_t = 0.45
		_side = -_side
	if _side_t > 0.0:
		_side_t -= delta
		d = (d + d.orthogonal() * _side * 1.3).normalized()
	return d


func _way_to(to: Vector2, delta: float) -> Vector2:
	var nav = _nav()
	if nav == null or nav.clear(global_position, to):
		_way_t = 0.0
		return (to - global_position).normalized()
	_way_t -= delta
	if _way_t <= 0.0:
		_way = nav.path(global_position, to)
		_way_k = 1 if _way.size() > 1 else 0
		_way_t = 0.5
	if _way.is_empty():
		return Vector2.ZERO
	while _way_k < _way.size() - 1 and global_position.distance_to(_way[_way_k]) < 14.0:
		_way_k += 1
	# (the corner is cut where the next turn can already be walked to, as the foes do)
	if _way_k < _way.size() - 1 and nav.clear(global_position, _way[_way_k + 1]):
		_way_k += 1
	return (_way[_way_k] - global_position).normalized()


func _go(v: Vector2) -> void:
	velocity = v
	if v != Vector2.ZERO:
		_face(v)
		move_and_slide()
	var now := "walk" if v != Vector2.ZERO else "stand"
	if mode != now:
		_be(now)


func _face(d: Vector2) -> void:
	if d.length() > 0.5:
		facing = d.normalized()


## Both fists come down: what it was after, if that is still there, and nobody else.
func _blow() -> void:
	var at := global_position + facing * REACH
	UniqueFx.Bits.chips(get_parent(), at + Vector2(0, 8), 5)
	Sfx.play(self, "thud", -8.0, 0.9)
	if foe == null or not is_instance_valid(foe) or foe.dead or foe.immune or global_position.distance_to(foe.global_position) > REACH * 1.6 + float(foe.radius):
		return
	UniqueFx.Bits.hurt(player, foe, owner_fx.golem_blow(), facing, 60.0, 0.12, UniqueFx.VIOLET)


func _process(_delta: float) -> void:
	queue_redraw()


## The strip's frame now (it stops on its last, but for standing and walking).
func frame() -> int:
	var s: Dictionary = book().get("strips", {}).get(mode, {})
	var k := int(t * float(s.get("fps", 8)))
	var n := int(s.get("frames", 1))
	return int(s.get("from", 0)) + (k % n if mode in ["stand", "walk"] else mini(k, n - 1))


func _draw() -> void:
	var tex := Art.texture("uniques/golem.png")
	var b := book()
	if tex == null or b.is_empty():
		draw_circle(Vector2(0, -6), 14.0, UniqueFx.STONE)
		return
	var fade := 1.0 if mode != "crumble" else clampf((length_of("crumble") + 1.2 - t) / 0.5, 0.0, 1.0)
	var row := 1
	if absf(facing.y) > absf(facing.x) * 1.1:
		row = 0 if facing.y > 0.0 else 2
	var cell := float(b["cell"])
	var foot := Vector2(b["foot"][0], b["foot"][1])
	var px := Art.NEW_PX
	UniqueFx.Bits.oval(self, Vector2(0, FEET - 1.0), 17.0, 0.28 * fade)
	draw_set_transform(Vector2(0, FEET), 0.0, Vector2(-px if row == 1 and facing.x < 0.0 else px, px))
	draw_texture_rect_region(tex, Rect2(-foot, Vector2(cell, cell)), Rect2(frame() * cell, row * cell, cell, cell), Color(1, 1, 1, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
