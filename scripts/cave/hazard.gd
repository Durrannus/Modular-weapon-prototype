extends Node2D
## A warning on the ground that turns into a hit: a circle (the guardian's slam,
## falling rocks) or a lane (its charge, the cracks of its quake). It fills up
## over `delay`, then hurts every player inside. A lane with no damage only
## warns (the charge itself does the hurting).

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Rumble := preload("res://scripts/rumble.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Warn := preload("res://scripts/fx/warn.gd")

var shape := "circle"      # "circle" or "lane"
var radius := 80.0
var delay := 0.7
var damage := 20.0
var length := 400.0        # lane
var width := 70.0          # lane
var dir := Vector2.RIGHT   # lane
var impact := "slam"       # what plays when it lands: "slam", "rock", "crack" (a lane bursting open) or ""
var follow: Node2D = null  # a lane follows the guardian while it aims
var lock_before := 0.0     # lane: it stops turning this long before it goes, and shows it
var _rock: Node2D = null   # the falling rock, once it's on its way
var t := 0.0
var done := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = -5
	# A warning has to read at a glance, so the cave's darkness doesn't dim it.
	material = Art.unshaded()
	add_to_group("hazards")


func _physics_process(delta: float) -> void:
	t += delta
	if is_instance_valid(follow):
		global_position = follow.global_position
	# A rock is seen falling, timed so it meets the floor as the circle fills.
	if impact == "rock" and _rock == null and not done:
		var info := Art.piece("rock_fall")
		var fall := 3.0 / float(info.get("fps", 16))   # the strip's first three frames are the drop
		if not info.is_empty() and t >= delay - fall:
			_rock = Art.play_piece(self, "rock_fall", global_position)
			if _rock != null:
				_rock.z_index = 0
	if not done and t >= delay:
		done = true
		_land()
	if t >= delay + 0.12:
		queue_free()
	queue_redraw()


func _land() -> void:
	if damage <= 0.0:
		return
	if shape == "lane":
		_land_lane()
		return
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_down and p.global_position.distance_to(global_position) <= radius + 10.0:
			p.take_damage(damage, global_position)
	if impact == "":
		return
	Sfx.play(self, "slam", -3.0 if impact == "slam" else -8.0, 1.0 if impact == "slam" else 1.5)
	var tex := Art.texture("cave/slam_impact.png")
	if tex != null and _rock == null:   # a rock breaks in its own strip
		# The art's hit circle is 28 px in radius, so radius / 56 scales it to ours.
		var info: Dictionary = Art.json("cave/cave.json").get("fx", {}).get("slam_impact", {})
		var o: Array = info.get("origin", [48, 48])
		var n := SpriteOnce.new()
		n.texture = tex
		n.glow_texture = Art.glow_texture("cave/slam_impact.png")
		n.frames = int(info.get("frames", 6))
		n.fps = float(info.get("fps", 14))
		n.origin = Vector2(o[0], o[1])
		n.size = radius / 56.0
		get_parent().add_child(n)
		n.z_index = -4
		n.global_position = global_position
	if impact == "slam":
		Rumble.near(global_position, "guardian")
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p.rig != null:
			p.rig.add_shake(9.0 if impact == "slam" else 4.0)
			break


## A lane that hurts: everyone standing on it is hit, and it bursts open from
## the near end outward. No sound or shake here: several go off together, so
## whoever made them does that once.
func _land_lane() -> void:
	var side := dir.orthogonal()
	for p in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(p) or p.is_down:
			continue
		var rel: Vector2 = p.global_position - global_position
		var along := rel.dot(dir)
		if along >= -6.0 and along <= length + 6.0 and absf(rel.dot(side)) <= width * 0.5 + 5.0:
			p.take_damage(damage, global_position)
	var tex := Art.texture("cave/slam_impact.png")
	if impact != "crack" or tex == null:
		return
	var info: Dictionary = Art.json("cave/cave.json").get("fx", {}).get("slam_impact", {})
	var o: Array = info.get("origin", [48, 48])
	var x := 44.0
	var i := 0
	while x < length:
		var n := SpriteOnce.new()
		n.texture = tex
		n.glow_texture = Art.glow_texture("cave/slam_impact.png")
		n.frames = int(info.get("frames", 6))
		n.fps = float(info.get("fps", 14))
		n.origin = Vector2(o[0], o[1])
		n.size = 0.5
		n.wait = 0.035 * i        # looks only: the burst runs outward along the crack
		get_parent().add_child(n)
		n.z_index = -4
		n.global_position = global_position + dir * x
		x += 62.0
		i += 1


func _draw() -> void:
	var k := clampf(t / delay, 0.0, 1.0)
	if not Warn.marks():
		_draw_real(k)
		return
	var hot := Warn.HOT
	var pulse := 0.75 + 0.25 * sin(t * 26.0)
	if shape == "circle":
		if Warn.circle(self, radius, t / delay):
			return
		draw_circle(Vector2.ZERO, radius, Color(hot.r, hot.g, hot.b, 0.16))
		draw_circle(Vector2.ZERO, radius * k, Color(hot.r, hot.g, hot.b, 0.3))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(hot.r, hot.g, hot.b, 0.9 * pulse), 3.0)
	else:
		if Warn.lane(self, "wide" if width >= 60.0 else "thin", t >= delay - lock_before, Vector2.ZERO, dir, length, t):
			return
		var n := dir.orthogonal() * width * 0.5
		var a := Vector2.ZERO
		var b := dir * length
		draw_colored_polygon(PackedVector2Array([a - n, b - n, b + n, a + n]), Color(hot.r, hot.g, hot.b, 0.14 + 0.18 * k))
		draw_line(a - n, b - n, Color(hot.r, hot.g, hot.b, 0.85 * pulse), 3.0)
		draw_line(a + n, b + n, Color(hot.r, hot.g, hot.b, 0.85 * pulse), 3.0)
		# Chevrons marching along the lane show which way it's coming.
		var step := 64.0
		var off := fmod(t * 220.0, step)
		var x := off
		while x < length - 16.0:
			var c := dir * x
			draw_polyline(PackedVector2Array([c - n * 0.5 - dir * 12.0, c, c + n * 0.5 - dir * 12.0]), Color(hot.r, hot.g, hot.b, 0.55), 3.0)
			x += step


## No red mark (Darren, 29 December 2026: "all red marks gone"): what really happens warns. Where the hammer or a
## rock comes down, its shadow grows on the floor and grit falls; a crack of the quake runs open along the floor;
## the charge's lane shows nothing ahead, only the guardian digging in (his wind-up shows which way he faces).
func _draw_real(k: float) -> void:
	var sd := get_instance_id() % 997
	if shape == "circle":
		Warn.shadow(self, Vector2.ZERO, radius, k, t, sd)
	elif damage > 0.0:
		Warn.cracks(self, Vector2.ZERO, dir, length, width, k, t, sd)
	else:
		var body := width * 0.5
		Warn.scuff(self, Vector2.ZERO, dir, body, k, t, sd)
