extends Node2D
## A small warm glint on something held (a full Focus or Force, weapon/meters.gd): a soft glow that swells and goes, with
## a short four-armed star of a few dots in it. No ring, nothing white, and it stays on the spot that `where` gives.

const DOT := 2.0                      # one of the art's pixels, in the world
const LASTS := 0.42
const GLOW := Color8(236, 158, 84)    # (warm, as the forge's light)
const STAR := Color8(255, 218, 158)

var size := 1.0                       # 1: the glow is 7 dots from its middle
var where: Callable                   # its place now, or Vector2.INF once there is none
var t := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = 30
	_place()


func _process(delta: float) -> void:
	t += delta
	if t >= LASTS:
		queue_free()
		return
	_place()
	queue_redraw()


func _place() -> void:
	var at: Vector2 = where.call() if where.is_valid() else Vector2.INF
	visible = at != Vector2.INF
	if visible:
		global_position = at


func _draw() -> void:
	var up := sin(clampf(t / LASTS, 0.0, 1.0) * PI)
	var reach := 7.0 * size
	for k in 6:
		draw_circle(Vector2.ZERO, DOT * reach * (1.0 - float(k) / 6.0), Color(GLOW, 0.075 * up))
	var arm := roundi(2.6 * size * up)
	for k in range(-arm, arm + 1):
		var c := Color(STAR, up * (1.0 - 0.7 * absf(k) / float(arm + 1)))
		draw_rect(Rect2(Vector2(float(k) - 0.5, -0.5) * DOT, Vector2(DOT, DOT)), c)
		if k != 0:
			draw_rect(Rect2(Vector2(-0.5, float(k) - 0.5) * DOT, Vector2(DOT, DOT)), c)
