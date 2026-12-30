extends Node2D
## A BURNING ROCK OUT OF THE SKY (Darren, 29 December 2026, of the Faultline Blade: "look at starfury from terraria thats
## what i want but with rocks maybe burning as they come down and go cool when they hit the ground"; 30 December, of the
## rock itself: "fault line is [good], make it shower smal and big ones for small damage"). It comes down fast and at a
## slant to where the swing was aimed, breaks there, and what is left of it cools to dark stone and is gone. A big one
## thumps and shoves; a small one only clatters. weapon/unique_fx.gd drops them, a shower to every swing.
##
## It hurts when it lands, counted in the game's ticks, and hurts enemies only; it sets off no rune and stops nobody.
## Its place is where it lands: it stands among what stands there, sorted by its foot. Its light fades in and out and is
## laid on the ground only. The pictures (art/uniques/sky_rock.png, approved by Darren; sky_rock_more.png, the second
## big one and the small ones, stand-ins) are the art thread's.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")

const FALL := 0.3                 # seconds in the air ...
const FROM := Vector2(-150, -300) # ... from here (world units, for one that comes down to the right)
const SORT_BIAS := 14.0
const COOL := 0.22                # a step of its cooling ...
const LIES := 0.5                 # ... then it lies there, dark, this long, and fades
const FADE := 0.5
const SMALL := 0.55               # a small one cools and goes in this share of that time
const GLOW := Color(1.0, 0.55, 0.2)
const BY_DAY := 0.22              # its light in full daylight, against the dark (more turns the snow white)

var by = null                     # the player
var damage := 1.0
var wide := 34.0                  # it hurts who is this near where it lands (and their own width)
var push := 0.0
var stun := 0.0
var side := 1.0                   # 1: it comes down to the right, -1: to the left
var small := false
var look := 0                     # which of the pictures it is, and which way round they lie
var loud := true                  # is it heard? (one thump and a clatter or two to a shower)
var wait := 0.0
var t := 0.0
var down := false
var count := 0
var glow: Node2D

static var _light: ImageTexture = null


static func book(sheet := "sky_rock") -> Dictionary:
	return Art.json("uniques/%s.json" % sheet)["pieces"]


## Which pictures it falls, breaks and cools with.
func _pics() -> Array:
	if small:
		return ["fall_small_" + "abc"[posmod(look, 3)], "hit_small", "cool_small_" + "ab"[posmod(look, 2)]]
	return ["fall" if posmod(look, 2) == 0 else "fall_b", "hit", "cool"]


## Where it will land, as anybody may ask.
func spot() -> Vector2:
	return global_position + Vector2(0, SORT_BIAS)


func _ready() -> void:
	glow = Node2D.new()
	glow.z_index = -6
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.draw.connect(_draw_glow)
	add_child(glow)


func life() -> float:
	return wait + FALL + _cools()


## How long it lies on the ground, till it is gone.
func _cools() -> float:
	return (COOL * 6.0 + LIES + FADE) * (SMALL if small else 1.0)


## There are too many of them about (unique_fx.gd `KEEP`): this one, down already, goes at once.
func hurry() -> void:
	if down:
		t = maxf(t, life() - FADE * 0.6)


func _physics_process(delta: float) -> void:
	t += delta
	if not down and t >= wait + FALL:
		down = true
		_land()
	if t >= life():
		queue_free()


func _process(_delta: float) -> void:
	queue_redraw()
	glow.queue_redraw()


func _land() -> void:
	var at := spot()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var off: Vector2 = e.global_position + Vector2(0, 8) - at
		if off.length() <= wide + float(e.radius):
			var was: Vector2 = e.knock if "knock" in e else Vector2.ZERO
			UniqueFx.Bits.hurt(by, e, damage, off.normalized() if off.length() > 4.0 else Vector2(side, 0.0), push, stun, GLOW)
			if "knock" in e and was.length() > e.knock.length():
				e.knock = was                  # (a pebble does not stop the shove a bigger one gave)
	if small:
		if loud:
			Sfx.play(self, "thud", -17.0, 1.7 + 0.12 * float(count % 4))
		return
	UniqueFx.Bits.chips(get_parent(), at, 7)
	if loud:
		Sfx.play(self, "slam", -10.0, 1.15 + 0.05 * float(count % 4))
	if by != null and is_instance_valid(by):
		by.shake = maxf(by.shake, 3.5)


func _put(name: String, frame: int, at: Vector2, tint := Color.WHITE, way := 1.0) -> void:
	var sheet := "sky_rock" if book().has(name) else "sky_rock_more"
	var e: Dictionary = book(sheet)[name]
	var b: Array = e["box"]
	var f: Array = e["foot"]
	var px := Art.NEW_PX
	var size := Vector2(b[2], b[3])
	draw_set_transform(at.snapped(Vector2(px, px)), 0.0, Vector2(way, 1.0))
	draw_texture_rect_region(Art.texture("uniques/%s.png" % sheet), Rect2(-Vector2(f[0], f[1]) * px, size * px),
		Rect2(Vector2(float(b[0]) + float(e["step"]) * float(frame), b[1]), size), tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var now := t - wait
	if now < 0.0:
		return
	var foot := Vector2(0, SORT_BIAS)
	var pics := _pics()
	var share := SMALL if small else 1.0
	if now < FALL:
		var k := now / FALL
		UniqueFx.Bits.oval(self, foot, (5.0 + 5.0 * k) * share, 0.28 * k)
		_put(pics[0], mini(int(now * 1000.0 / float(book()["fall"]["ms"])), 5), foot + Vector2(0, -10.0 * share) + _off(k), Color.WHITE, side)
		return
	now -= FALL
	var step := mini(int(now / (COOL * share)), 5)
	var left := clampf((_cools() - now) / (FADE * share), 0.0, 1.0)
	var tint: Color = Color.WHITE.lerp(_dim(), clampf(now / (COOL * 5.0 * share), 0.0, 1.0))
	tint.a = left
	if not small:
		UniqueFx.Bits.oval(self, foot, 12.0, 0.26 * left)
	_put(pics[2], step, foot, tint, -1.0 if look & 4 else 1.0)
	var hit := int(now * 1000.0 / float(book()["hit"]["ms"]))
	if hit < int(book()["hit"]["frames"]):
		_put(pics[1], hit, foot, Color.WHITE, -1.0 if look & 8 else 1.0)


## How far from its landing it is, `k` of the way down.
func _off(k: float) -> Vector2:
	return FROM * Vector2(side, 1.0) * (1.0 - pow(k, 1.25))


## The land's light, as whoever brought it down stands in: burning it needs none, cold it is as dark as they are.
func _dim() -> Color:
	return Color((by as CanvasItem).self_modulate, 1.0) if by != null and is_instance_valid(by) else Color.WHITE


## Its light on the ground: up as it nears, brightest as it breaks, and gone with its heat.
func strength() -> float:
	var now := t - wait
	if now < 0.0:
		return 0.0
	var most := 0.26 if small else 0.45      # (a shower's lights lie over one another)
	if now < FALL:
		return most * pow(now / FALL, 2.0)
	var k := clampf(1.0 - (now - FALL) / (COOL * 5.0 * (SMALL if small else 1.0)), 0.0, 1.0)
	return most * k * k


func _draw_glow() -> void:
	var s := strength()
	if s <= 0.004:
		return
	if _light == null:
		_light = _make_light()
	s *= lerpf(1.0, BY_DAY, clampf(_dim().get_luminance(), 0.0, 1.0))
	var half := Vector2(84, 60) * (0.6 if small else 1.0)
	glow.draw_texture_rect(_light, Rect2(Vector2(0, SORT_BIAS) - half, half * 2.0), false, Color(GLOW, s))


## A round light that fades all the way out, in the new look's pixels.
static func _make_light() -> ImageTexture:
	var size := Vector2i(210, 150)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(size) * 0.5) / (Vector2(size) * 0.5)
			var k := clampf(1.0 - d.length(), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, k * k * (3.0 - 2.0 * k)))
	return ImageTexture.create_from_image(img)
