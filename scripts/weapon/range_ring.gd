extends Node2D
## HOW FAR YOUR WEAPON REACHES, on the ground round you (version 172, Darren, 29 December 2026: "add a range toggle to
## lab so i can see current weapons range in a cirle around player"). Off unless the lab's switch is on (All weapons >
## Testing). It is worked out from the same numbers a blow is (`player.gd` `_move_reach`, `_impact_size`), so what it
## shows is where a blow lands and nothing else: an enemy is hit as soon as its own thin ring touches.
##   the circle      the furthest any blow of the weapon in your hand reaches, or how far its shots fly
##   the pale shape  where the next blow lands (this one, during a swing), the way you aim
static var SHOWN := 0            # 1: the circle shows

const LINE := Color("#bfe6ff")   # (pale blue: red is danger, orange is legendary)
const NEAR := 220.0              # enemies further out than this past the circle get no ring

var player


func _init(of) -> void:
	player = of
	z_index = -7                 # on the ground, under everybody
	visible = false


func _process(_delta: float) -> void:
	visible = SHOWN > 0 and not player.is_down and not player.weapon.is_empty() and not player.stowed
	if visible:
		queue_redraw()


## How far the weapon reaches from the player's middle: the furthest of its blows, or its shots' flight.
func most() -> float:
	var w: Dictionary = player.weapon
	if player._ranged():
		return float(w.get("range", 0.0))
	var out := 0.0
	for step in w.get("steps", []):
		out = maxf(out, far(player.MOVES.get(str(step["move"]), player.MOVES["slash"])))
	return out


## How far this one move lands from the player's middle, straight ahead.
func far(info: Dictionary) -> float:
	var reach: float = player._move_reach(info)
	if str(info["shape"]) == "impact":
		return player._impact_at(info, Vector2.RIGHT).length() + player._impact_size(info)
	return reach


func _draw() -> void:
	var r := most()
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(LINE, 0.75), 1.6)
	if not player._ranged():
		_draw_blow()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) < r + NEAR:
			draw_arc(to_local(e.global_position), e.radius, 0.0, TAU, 32, Color(LINE, 0.6), 1.2)


## Where the next blow lands (the one being swung, during a swing).
func _draw_blow() -> void:
	var steps: Array = player.weapon.get("steps", [])
	if steps.is_empty():
		return
	var k: int = player.current_step if player.current_step >= 0 else player.step_index
	var info: Dictionary = player.MOVES.get(str(steps[posmod(k, steps.size())]["move"]), player.MOVES["slash"])
	var dir: Vector2 = player.anim_dir if player.current_step >= 0 else player.aim_dir
	var reach: float = player._move_reach(info)
	var fill := Color(LINE, 0.16)
	match str(info["shape"]):
		"circle":
			draw_circle(Vector2.ZERO, reach, fill)
		"line":
			var side := dir.orthogonal() * float(info["width"])
			draw_colored_polygon(PackedVector2Array([side, side + dir * reach, dir * reach - side, -side]), fill)
		"impact":
			draw_circle(player._impact_at(info, dir), player._impact_size(info), fill)
		_:
			var half := deg_to_rad(float(info.get("arc", 120.0)) * 0.5)
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 25:
				pts.append(dir.rotated(lerpf(-half, half, i / 24.0)) * reach)
			draw_colored_polygon(pts, fill)
