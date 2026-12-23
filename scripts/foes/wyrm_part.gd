extends "res://scripts/enemy.gd"
## A ring of the Shale Wyrm's body, or its tail (wyrm.gd's head moves them all). It can be hit whenever it shows over the
## floor (and is not high overhead), and what lands on it comes off the one health they share (`whole`).

const OVERHEAD := 78.0       # higher up than this it is over everybody's head: blows on the floor under it miss
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const WyrmArt := preload("res://scripts/foes/wyrm_art.gd")

var whole = null             # the head
var look := "body_0"         # which picture
var z := -100.0              # how far up its middle is (world units); below 0 it is under the floor
var dir := Vector2.RIGHT
var slope := 0.0
var shown := false           # some of it is over the floor
var foot := Vector2.ZERO     # its place on the floor
var shape: CollisionShape2D


func _setup() -> void:
	kind = "wyrm"
	radius = 17.0
	max_hp = 1000.0
	contact_damage = 0.0
	knock_resist = 0.0
	show_bar = false
	color = Color("#69737a")


func _ready() -> void:
	super._ready()
	collision_mask = 0
	collision_layer = 0
	for c in get_children():
		if c is CollisionShape2D:
			shape = c
	remove_from_group("foes")            # (the head stands for the whole of it)
	place(global_position, -100.0, dir, 0.0)


## Where the head has it now.
func place(at: Vector2, up: float, way: Vector2, climb: float) -> void:
	foot = at
	z = up
	if way.length() > 0.01:
		dir = way
		facing = way
	slope = climb
	# (Of two over the same spot the higher one is in front: a hair further down the screen.)
	global_position = at + Vector2(0, clampf(up, -40.0, 120.0) * 0.02)
	show_up(up > -14.0, up > 1.0 and up < OVERHEAD)


func show_up(seen: bool, bare: bool) -> void:
	shown = seen
	visible = seen
	if bare == is_in_group("enemies") and bare != immune:
		return
	immune = not bare
	if bare:
		add_to_group("enemies")
	else:
		remove_from_group("enemies")
		weak_marks.clear()
	if shape != null:
		shape.set_deferred("disabled", not bare)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_tick_marks(delta)
	_tick_stagger(delta)
	flash = maxf(flash - delta, 0.0)
	hit_anim += delta
	exposed_left = maxf(exposed_left - delta, 0.0)
	open_left = maxf(open_left - delta, 0.0)
	challenge_rest = maxf(challenge_rest - delta, 0.0)


func apply_stun(_duration: float) -> void:
	pass


func apply_slow(_amount: float, _duration: float) -> void:
	pass


func apply_burn(damage_per_tick: float, duration: float) -> void:
	if whole != null and whole != self:
		whole.apply_burn(damage_per_tick, duration)


func add_stagger(points: float) -> bool:
	return whole.add_stagger(points) if whole != null and whole != self else super.add_stagger(points)


func stagger_break(time: float) -> void:
	if whole != null and whole != self:
		whole.stagger_break(time)
	else:
		super.stagger_break(time)


func is_open() -> bool:
	return whole.is_open() if whole != null and whole != self else super.is_open()


func expose(time: float) -> void:
	if whole != null and whole != self:
		whole.expose(time)


func challenge(by, time: float, rest := 0.0, say := true) -> bool:
	return whole.challenge(by, time, rest, say) if whole != null and whole != self else super.challenge(by, time, rest, say)


func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	if whole != null:
		whole.hurt_at(self, dmg, crit, num_color)


func _process(delta: float) -> void:
	anim_time += delta
	if shown:
		_redraw()


func _anim() -> Array:
	return ["idle", anim_time, true]


func _sprite() -> Dictionary:
	return {}


func _draw_shadow() -> void:
	pass


## (Its health bar and what else stands over an enemy's head: over its own head only.)
func _draw_over(ci: CanvasItem) -> void:
	if whole == self:
		super._draw_over(ci)


func _head_y() -> float:
	return -z * WyrmArt.LIFT - 46.0


func _draw() -> void:
	if not shown:
		return
	var at := foot - global_position
	# Its shadow lies on the floor, fainter the higher it goes.
	if z > WyrmArt.LIES * 0.6:
		var far := clampf(z / 110.0, 0.0, 1.0)
		var wide := (24.0 if look != "tail" else 15.0) * (1.0 - 0.25 * far)
		draw_set_transform(at + Vector2(0, 6), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, wide, Color(0.02, 0.03, 0.05, 0.42 - 0.24 * far))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var glare := 1.0 + clampf(flash / 0.1, 0.0, 1.0) * 0.8
	WyrmArt.draw(self, look, at, z, dir, slope, Color(glare, glare, glare))
