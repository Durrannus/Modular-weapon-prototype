extends RefCounted
## What Rattlecrown's fight throws at the squad (version 122), drawn by the code as the art thread's approved scenes
## drew them (arena-v1/approved_pound_rings, approved_pound_rings_phase4, approved_falling_scrap,
## approved_knockback_burst: their python is the look, this is the same in the game):
##
##   Ring   a ground pound's ring: a wave of heaved-up floor rolling out from his middle, four gaps in it to stand
##          in. No mark on the floor (Darren, 9 December: "Take away the red bit and just leave a gap").
##   Drop   a lump of scrap falling from above: its own shadow growing on the floor is the warning, it lands, breaks
##          into four bits and fades, so it never blocks the way.
##   Burst  the ring of dust as he gets up off his knee, which shoves whoever is near straight away from him.
##   Floor  what the rings are drawn inside: the Throne Room's floor without what stands on it, so a ring ends at
##          the walls and passes under the throne, the braziers and the piles.
##
## One of the picture's pixels is 0.8 world units; circles on this floor are squashed by 1.15 (as the light's pools).

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")

const PX := 0.8
const SQ := 1.0 / 1.15
const STONE := [Color8(150, 138, 122), Color8(138, 130, 120), Color8(160, 146, 126), Color8(128, 124, 118)]
const DARK := Color8(24, 18, 16)
const MORTAR := Color8(60, 50, 46)
const DUST := Color8(176, 160, 136)
const DUST_L := Color8(196, 182, 156)
const DUST_D := Color8(126, 112, 96)


## Who of the squad is on their feet. (In a class of its own: the classes below cannot call this script's functions.)
class Who:
	static func living(node: Node) -> Array:
		var out: Array = []
		for p in node.get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and not p.is_down:
				out.append(p)
		return out


class Floor extends Node2D:
	var rects: Array = []          # the floor, in this node's own units

	func _ready() -> void:
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		z_index = -6
		add_to_group("unlit")

	func _draw() -> void:
		for r: Rect2 in rects:
			draw_rect(r, Color.WHITE)

	## `whole` without every one of `holes` (all Rect2), as rects that do not overlap.
	static func cut(whole: Rect2, holes: Array) -> Array:
		var out: Array = [whole]
		for h: Rect2 in holes:
			var next: Array = []
			for r: Rect2 in out:
				if not r.intersects(h):
					next.append(r)
					continue
				var i := r.intersection(h)
				if i.position.y > r.position.y:
					next.append(Rect2(r.position.x, r.position.y, r.size.x, i.position.y - r.position.y))
				if i.end.y < r.end.y:
					next.append(Rect2(r.position.x, i.end.y, r.size.x, r.end.y - i.end.y))
				if i.position.x > r.position.x:
					next.append(Rect2(r.position.x, i.position.y, i.position.x - r.position.x, i.size.y))
				if i.end.x < r.end.x:
					next.append(Rect2(i.end.x, i.position.y, r.end.x - i.end.x, i.size.y))
			out = next
		return out


class Ring extends Node2D:
	const BAND := 7.0              # how near the ring's line your feet are for it to hit (the picture's pixels)
	var r := 14.0                  # its radius now (the picture's pixels)
	var speed := 80.0              # pixels a second
	var rot := 0.0                 # where the first gap's middle is (radians)
	var spin := 0.0                # the gaps turn this fast as it rolls out (radians a second)
	var gap := deg_to_rad(40.0)
	var most := 700.0              # it is spent at this radius (off the floor)
	var damage := 20.0
	var share := 0.0               # over 0: it takes this share of whoever it hits' health instead
	var by = null
	var hit := {}
	var seed_n := 1

	func _ready() -> void:
		scale = Vector2(PX, PX)
		add_to_group("crown_shots")
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func in_gap(angle: float) -> bool:
		for k in 4:
			if absf(angle_difference(rot + float(k) * PI * 0.5, angle)) < gap * 0.5:
				return true
		return false

	## Is this place (world) on the ring's line right now, and not in a gap?
	func touches(at: Vector2) -> bool:
		var d := (at - global_position) / PX
		d.y /= SQ
		return absf(d.length() - r) <= BAND and not in_gap(d.angle())

	func _physics_process(delta: float) -> void:
		r += speed * delta
		rot += spin * delta
		if r >= most:
			queue_free()
			return
		for p in Who.living(self):
			if not hit.has(int(p.index)) and touches(p.global_position + Vector2(0, 10)) and p.can_be_hit(by):
				hit[int(p.index)] = true
				p.take_damage(float(p.max_hp) * share if share > 0.0 else damage, global_position, by if is_instance_valid(by) else null)
		queue_redraw()

	func _draw() -> void:
		var life := clampf(1.0 - 0.6 * r / most, 0.4, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, SQ))
		var n := maxi(int(r * 0.35), 10)
		for k in 4:
			var a0 := rot + float(k) * PI * 0.5 + gap * 0.5
			var a1 := rot + float(k + 1) * PI * 0.5 - gap * 0.5
			draw_arc(Vector2.ZERO, r + 10.0, a0, a1, n, Color(DUST, 0.28 * life), 12.0 * life)
			draw_arc(Vector2.ZERO, r - 7.5, a0, a1, n, DARK, 3.0)
			draw_arc(Vector2.ZERO, r - 5.0, a0, a1, n, MORTAR, 2.0)
			draw_arc(Vector2.ZERO, r - 1.25, a0, a1, n, STONE[1], 5.5)
			draw_arc(Vector2.ZERO, r + 2.75, a0, a1, n, STONE[2], 2.5)
			draw_arc(Vector2.ZERO, r + 4.5, a0, a1, n, Color8(70, 58, 50), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		# Broken stones standing up in the lip: little blocks with a lit top and a dark side.
		for i in int(r * 0.5):
			var a := rng.randf_range(0.0, TAU)
			var rad := r + rng.randf_range(-2.0, 2.0)
			var w := float(rng.randi_range(3, 6))
			var h := float(rng.randi_range(3, 5))
			var col: Color = STONE[rng.randi_range(0, 3)]
			if in_gap(a):
				continue
			var at := Vector2(cos(a) * rad, sin(a) * rad * SQ).floor()
			draw_rect(Rect2(at.x, at.y - h, w, h), col)
			draw_rect(Rect2(at.x, at.y - h, w, 1.0), col.lightened(0.12))
			draw_rect(Rect2(at.x + w - 1.0, at.y - h, 1.0, h), col.darkened(0.4))
			draw_rect(Rect2(at.x, at.y, w, 1.0), DARK)
		# Dust thrown out ahead of it, and chips.
		for i in int(r * 0.7 * life):
			var a := rng.randf_range(0.0, TAU)
			var out := r + 5.0 + rng.randf() * rng.randf() * 16.0 * life
			if in_gap(a):
				continue
			draw_rect(Rect2(floorf(cos(a) * out), floorf(sin(a) * out * SQ), 2.0, 1.0), Color(DUST, 0.8))
		for i in int(r * 0.25 * life):
			var a := rng.randf_range(0.0, TAU)
			var out := r + rng.randf_range(2.0, 14.0)
			var up := rng.randf_range(4.0, 14.0) * life
			var col: Color = STONE[rng.randi_range(0, 3)]
			if in_gap(a):
				continue
			var at := Vector2(cos(a) * out, sin(a) * out * SQ - up).floor()
			draw_rect(Rect2(at.x, at.y, 2.0, 2.0), col)
			draw_rect(Rect2(at.x, at.y + 2.0, 2.0, 1.0), DARK)


class Drop extends Node2D:
	const FRAME := 0.062
	const HIGH := 330.0            # it falls from this far up (the picture's pixels)
	const AREA := 28.0             # and lands on this much floor
	var fall := 1.4                # seconds in the air: the shadow under it is the warning
	var damage := 14.0
	var chunk: Texture2D
	var flip := false
	var by = null
	var t := 0.0
	var landed := false
	var air: Node2D
	var seed_n := 1

	func _ready() -> void:
		scale = Vector2(PX, PX)
		z_index = -5
		add_to_group("crown_shots")
		add_to_group("hazards")
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		air = Node2D.new()
		air.z_index = 9            # (the lump in the air is over everybody)
		add_child(air)
		air.draw.connect(_draw_air)

	func _physics_process(delta: float) -> void:
		t += delta
		if not landed and t >= fall:
			landed = true
			Sfx.play(self, "thud", -8.0, 0.7)
			for p in Who.living(self):
				var d: Vector2 = (p.global_position + Vector2(0, 10) - global_position) / PX
				if Vector2(d.x / (AREA + 6.0), d.y / (AREA / 1.6 + 6.0)).length() <= 1.0 and p.can_be_hit(by):
					p.take_damage(damage, global_position, by if is_instance_valid(by) else null)
		if t >= fall + 18.0 * FRAME:
			queue_free()
			return
		queue_redraw()
		air.queue_redraw()

	func _draw() -> void:
		if not landed:
			# Its own shadow, growing and darkening as it comes down.
			var p := clampf(t / fall, 0.0, 1.0)
			var rx := AREA * (0.35 + 0.65 * p)
			var dark := 0.35 + 0.45 * p
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0 / 1.6))
			draw_circle(Vector2.ZERO, rx, Color(0, 0, 0, dark * 0.45))
			draw_circle(Vector2.ZERO, rx * 0.6, Color(0, 0, 0, dark * 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var k := (t - fall) / FRAME
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var fade := 1.0 - k / 18.0
		for i in 7:                            # the cracks it leaves, fading
			var a := rng.randf_range(0.0, TAU)
			var far := rng.randf_range(10.0, AREA)
			var to := Vector2(cos(a) * far, sin(a) * far / 1.6)
			draw_line(Vector2.ZERO, to, Color(DARK, fade), 1.0)
			draw_line(Vector2(0, 1), to + Vector2(0, 1), Color(MORTAR, fade * 0.8), 1.0)
		if k < 9.0:                            # a ring of dust
			var out := 6.0 + k * 3.2
			for i in int(out * 4.0):
				var a := rng.randf_range(0.0, TAU)
				var d := out * rng.randf_range(0.75, 1.05)
				if rng.randf() < 1.0 - k / 9.0:
					draw_rect(Rect2(floorf(cos(a) * d), floorf(sin(a) * d / 1.6 - k * 0.6), 2.0, 2.0), Color(DUST, 0.9))
		if k < 12.0:                           # chips
			for i in 8:
				var a := rng.randf_range(0.0, TAU)
				var v := rng.randf_range(2.0, 3.6)
				var at := Vector2(cos(a) * v * k, sin(a) * v * k / 1.6 - (4.5 * k - 0.45 * k * k))
				if at.y > 6.0:
					continue
				draw_rect(Rect2(floorf(at.x), floorf(at.y), 2.0, 1.0), STONE[i % 4])
				draw_rect(Rect2(floorf(at.x), floorf(at.y) + 1.0, 1.0, 1.0), DARK)

	func _draw_air() -> void:
		if chunk == null:
			return
		var size := chunk.get_size()
		if not landed:
			var p := clampf(t / fall, 0.0, 1.0)
			var turned := flip != (int(p * 8.0) % 2 == 1)      # it tumbles
			var at := Vector2(-size.x * 0.5, -size.y + 6.0 - HIGH * (1.0 - p * p)).floor()
			air.draw_texture_rect(chunk, Rect2(at + (Vector2(size.x, 0) if turned else Vector2.ZERO), Vector2(-size.x if turned else size.x, size.y)), false)
			return
		var k := (t - fall) / FRAME
		if k >= 15.0:
			return
		var corner := Vector2(-size.x * 0.5, -size.y + 6.0).floor()
		if k < 3.0:
			air.draw_texture_rect(chunk, Rect2(corner + (Vector2(size.x, 0) if flip else Vector2.ZERO), Vector2(-size.x if flip else size.x, size.y)), false)
			return
		var kk := k - 3.0                      # four bits slide apart, hop and fade
		var half := (size * 0.5).floor()
		for q in 4:
			var b := Vector2(half.x if q % 2 == 1 else 0.0, half.y if q >= 2 else 0.0)
			var off := Vector2((1.0 if q % 2 == 1 else -1.0) * kk * 1.6, (1.0 if q >= 2 else -1.0) * kk * 0.6 - maxf(0.0, 3.0 * kk - 0.4 * kk * kk))
			air.draw_texture_rect_region(chunk, Rect2((corner + b + off).floor(), half), Rect2(b, half), Color(1, 1, 1, clampf(1.0 - kk / 12.0, 0.0, 1.0)))


class Burst extends Node2D:
	const FRAME := 0.06
	const GROW := 9.0
	const LIFE := 22.0
	var reach := 95.0              # the picture's pixels
	var t := 0.0

	func _ready() -> void:
		scale = Vector2(PX, PX)
		z_index = -5
		add_to_group("crown_shots")
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	## Shoves everybody inside its reach straight away from `from` (world), `push` world units; no hurt.
	static func shove(node: Node, from: Vector2, reach_px: float, push: float) -> void:
		for p in Who.living(node):
			var d: Vector2 = p.global_position + Vector2(0, 10) - from
			if Vector2(d.x, d.y * 1.15).length() <= reach_px * PX:
				var dir := d.normalized() if d.length() > 1.0 else Vector2.DOWN
				p.hurt_vel = dir * sqrt(2.0 * 1800.0 * push)

	func _physics_process(delta: float) -> void:
		t += delta
		if t >= LIFE * FRAME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := t / FRAME
		var p := minf(1.0, k / GROW)
		var r := 14.0 + (reach - 14.0) * (1.0 - (1.0 - p) * (1.0 - p))
		var fade := 1.0 if k < GROW else 1.0 - (k - GROW) / (LIFE - GROW)
		var rise := (k - GROW) * 0.5 if k > GROW else 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 150:
			var a := TAU * float(i % 100) / 100.0 + rng.randf_range(-0.03, 0.03)
			var rr := r * (rng.randf_range(0.9, 1.04) if i < 100 else rng.randf_range(0.62, 0.85))
			var keep := rng.randf()
			var size := (3.0 + 3.4 * p * rng.randf_range(0.7, 1.2)) * (1.0 if i < 100 else 0.7)
			if i >= 100 and keep > 0.6 * fade:
				continue
			var c := Vector2(cos(a) * rr, sin(a) * rr * SQ - rise - 2.0).floor()
			draw_rect(Rect2(c.x - size, c.y - size * 0.8, size * 2.0, size * 1.6), Color(DUST, fade * 0.85))
			draw_rect(Rect2(c.x - size, c.y - size * 0.8, size * 1.2, size * 0.6), Color(DUST_L, fade * 0.85))
			draw_rect(Rect2(c.x - size * 0.6, c.y + size * 0.3, size * 1.6, size * 0.5), Color(DUST_D, fade * 0.85))
			if k < GROW + 4.0 and i < 100:
				var l := Vector2(cos(a) * (r - 3.0), sin(a) * (r - 3.0) * SQ).floor()
				draw_rect(Rect2(l.x, l.y, 2.0, 1.0), Color(STONE[i % 4], fade))
				draw_rect(Rect2(l.x, l.y + 1.0, 2.0, 1.0), Color(DARK, fade))
		if k < 14.0:
			for i in 14:
				var a := rng.randf_range(0.0, TAU)
				var v := rng.randf_range(6.0, 10.0)
				var up := 5.0 * k - 0.5 * k * k
				if up < -2.0:
					continue
				var at := Vector2(cos(a) * (16.0 + v * k), sin(a) * (16.0 + v * k) * SQ - up).floor()
				draw_rect(Rect2(at.x, at.y, 2.0, 1.0), STONE[i % 4])
				draw_rect(Rect2(at.x, at.y + 1.0, 1.0, 1.0), DARK)
