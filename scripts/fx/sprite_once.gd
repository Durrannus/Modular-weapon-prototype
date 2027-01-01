extends Node2D
## Plays a sprite strip (a death splat, a rune effect) and then removes itself.
## Set texture, frames, fps and origin. Optional: angle (radians, strips face
## right), size (extra scale), additive glow, life (loop the strip until then),
## and velocity / follow to move it.

const Art := preload("res://scripts/art.gd")
const Glow := preload("res://scripts/glow.gd")

var texture: Texture2D
var glow_texture: Texture2D   # optional: the strip's glowing pixels, kept bright in the dark
var _glow: Node2D
var frames := 1
var fps := 8.0
var origin := Vector2.ZERO
var feet := Vector2.ZERO
var flip := false
var angle := 0.0
var size := 1.0
var additive := false
var life := -1.0          # > 0: loop the strip for this long
var velocity := Vector2.ZERO
var follow: Node2D = null
var follow_offset := Vector2.ZERO
var fade_out := false
var wait := 0.0           # > 0: stay hidden this long before playing (a row of bursts going off in turn)
var hold := 0.0           # > 0: once the strip has played, its last frame stays this long and fades
var fade_tail := 0.0      # > 0 (with life): it fades out over this many of its last seconds
var backwards := false    # the strip plays from its last frame to its first (something leaving the way it came)
var ms: Array = []        # each frame's own time (Art.strip_frame); fps must then give the strip's whole length
var t := 0.0
var mate = null           # the strip this one is another part of: it plays in step with it and goes with it (fx_new.gd)


func _ready() -> void:
	# Effects place and move themselves every frame, so they skip the smoothing
	# the engine does between physics ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = 30
	visible = wait <= 0.0
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
	if glow_texture != null:
		_glow = Glow.new()
		add_child(_glow)
		_glow.put(glow_texture, frames, 0, feet, origin, flip, Art.PIXEL * size, angle)


func _process(delta: float) -> void:
	if mate != null:
		_with_mate()
		return
	if wait > 0.0:
		wait -= delta
		visible = wait <= 0.0
		if follow != null and is_instance_valid(follow):
			global_position = follow.global_position + follow_offset     # (so it starts where what it follows is now)
		return
	t += delta
	var end := life if life > 0.0 else float(frames) / fps + hold
	if t >= end:
		queue_free()
		return
	position += velocity * delta
	if follow != null:
		if is_instance_valid(follow):
			global_position = follow.global_position + follow_offset
	queue_redraw()
	if _glow != null:
		_glow.put(glow_texture, frames, _frame(), feet, origin, flip, Art.PIXEL * size, angle)


func _with_mate() -> void:
	if not is_instance_valid(mate):
		queue_free()
		return
	for k in ["t", "life", "visible", "modulate", "fade_out", "fade_tail", "hold", "global_position"]:
		set(k, mate.get(k))
	queue_redraw()


func _frame() -> int:
	if mate != null and is_instance_valid(mate):
		t = mate.t     # (read as it is drawn, so it is never a tick behind)
	var frame := int(t * fps)
	if ms.size() == frames:
		frame = Art.frame_at(ms, t, life > 0.0)
	elif life <= 0.0:
		frame = mini(frame, frames - 1)
	if backwards:
		frame = frames - 1 - posmod(frame, frames)
	return frame


func _draw() -> void:
	if texture == null:
		return
	var frame := _frame()
	var tint := Color.WHITE
	if fade_out and life > 0.0:
		tint.a = clampf(1.0 - t / life, 0.0, 1.0) * 1.5
	elif fade_tail > 0.0 and life > 0.0:
		tint.a = clampf((life - t) / fade_tail, 0.0, 1.0)
	elif hold > 0.0 and life <= 0.0 and t > float(frames) / fps:
		tint.a = clampf(1.0 - (t - float(frames) / fps) / hold, 0.0, 1.0)
	Art.draw_strip(self, texture, frames, frame, feet, origin, flip, tint, Art.PIXEL * size, angle)
