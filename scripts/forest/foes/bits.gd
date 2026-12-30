extends Node2D
## A few leaves, or bits of bark, thrown up and falling (Hollowoak Forest's enemies). A look only: its dice are not the game's.

const Art := preload("res://scripts/art.gd")
const LEAF := ["3f5a34", "56733c", "7a8f4a", "8a6a34"]
const BARK := ["3c3026", "5a4632", "7a6246", "56733c"]
const THORN := ["2f4030", "4a6238", "6a4a3a", "7a8f4a"]
const BOG := ["2e3a2c", "3d4a35", "6d7a4c", "4a7068"]
const LIFE := 0.7
const FALL := 260.0

var _bits: Array = []                # [where, how fast, how high, how fast up, colour, size]
var _t := 0.0


static func burst(from: Node, at: Vector2, n: int, cols: Array, wide := 12.0, up := 80.0) -> void:
	if not is_instance_valid(from) or from.get_parent() == null:
		return
	var b := (load("res://scripts/forest/foes/bits.gd") as GDScript).new() as Node2D
	for k in n:
		var a := randf() * TAU
		b._bits.append([Vector2(cos(a), sin(a) * 0.5) * randf() * wide, Vector2(cos(a), sin(a) * 0.5) * randf_range(10.0, 50.0), randf_range(2.0, 16.0),
			randf_range(0.4, 1.0) * up, Color(cols[randi() % cols.size()]), 2 + randi() % 2])
	b.modulate = from.self_modulate if from.get("view8") != null else Color.WHITE      # (as dark as what they fly off)
	from.get_parent().add_child(b)
	b.global_position = at


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	for b in _bits:
		if b[2] > 0.0:
			b[0] += b[1] * delta
			b[3] -= FALL * delta
			b[2] = maxf(b[2] + b[3] * delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var u := Art.NEW_PX
	var a := minf(1.0, (LIFE - _t) * 4.0)
	for b in _bits:
		draw_rect(Rect2(((b[0] + Vector2(0, -b[2])) / u).round() * u, Vector2(b[5], b[5]) * u), Color(b[4], a))
