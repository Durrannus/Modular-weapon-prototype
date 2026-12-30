extends Node2D
## LIGHT THAT LIVES (version 173; Darren, 30 December 2026: "The shale wyrm area keep lit but darken it a bit as it looked
## fully sunlit make it dynamic light with the torches and characters").
##
## Two things, for every torch and lantern under the hill and on the moor by night, and so in the Shale Wyrm's round:
##   - each flame flickers softly on its own time (`flicker`, asked by land_view.gd `_flicker` for the light on the ground:
##     its strength by a few in a hundred, slowly; its reach stays, or the pool's fine steps would crawl over the floor);
##   - whoever moves casts a shadow away from the light, short beside it and longer further off, turning as they pass from
##     one light to the next (this node: under everybody and under the acid, on the ground).
## The round's own dimness is land_dark.gd's (`round_dark`), and who stands near a light is lit by it as anywhere
## (LandLight.sample).
##
## TO LOOK AT ONLY: nothing in a rule asks after any of it, nothing is sent or saved. Every number is Claude's.

const LandLight := preload("res://scripts/highlands/land_light.gd")
const SHADER := preload("res://shaders/cast_shadow.gdshader")

const UNIT := 2.0                    # world units to one of the map's pixels
const Z := -7                        # on the ground: over the Den's floors, under cracks and acid (-5) and everybody
const EVERY := 3                     # frames between two looks at the lights about somebody
const FLICKER := 0.09                # how much of its strength a flame may lose at most
const TURN := 0.16                   # seconds a shadow takes to follow (most of the way)
const SHORT := 20.0                  # a shadow beside a light, in world units past the feet, ...
const LONG := 60.0                   # ... and one at the edge of its reach
const DARK := 0.78                   # how dark one is at most, at the feet
const SELF := 8.0                    # a light this near somebody's feet (the map's pixels) is in their own hand: it pushes no way, and pales the others' shadows

static var on := true                # (a check's or a picture's switch; not in the lab)

var land                             # land_view.gd
var _cast := {}                      # who -> [the shadow's way and length (world units), how dark, seen this frame]
var _frame := 0


## How bright the flame that stands at this place (the map's pixels) burns now, 1 at most: three slow waves of its own.
static func flicker(at: Vector2) -> float:
	if not on:
		return 1.0
	var t := Time.get_ticks_msec() / 1000.0
	var own := fposmod(at.x * 0.7310 + at.y * 1.3170, 97.0)
	var wave := sin(t * 2.3 + own) * 0.45 + sin(t * 5.1 + own * 2.7) * 0.35 + sin(t * 9.7 + own * 5.3) * 0.2
	return 1.0 - FLICKER * (0.5 - 0.5 * wave)


func _ready() -> void:
	name = "LiveLight"
	z_index = Z
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat


func _process(delta: float) -> void:
	if land == null:
		return
	_frame += 1
	var had := _cast.size()
	if on and LandLight.on:
		var view: Rect2 = land.rig.view_rect().grow(48.0) if land.rig != null else Rect2()
		for n in land._movers:
			_look(n, view, delta)
	else:
		_cast.clear()
	for n in _cast.keys():
		if not is_instance_valid(n) or not bool(_cast[n][2]):
			_cast.erase(n)
		else:
			_cast[n][2] = false
	if had > 0 or not _cast.is_empty():
		queue_redraw()


## What this one's shadow should be now, eased to.
func _look(n, view: Rect2, delta: float) -> void:
	if not is_instance_valid(n) or not n.visible or not view.has_point(n.global_position) or ("carried" in n and n.carried != "") or ("kind" in n and n.kind == "bat"):
		return
	var was: Array = _cast.get(n, [Vector2.ZERO, 0.0, true, Vector2.ZERO, 0.0])
	if not _cast.has(n) or posmod(int(n.get_instance_id() / 2) + _frame, EVERY) == 0:
		var now := falls(land, feet(n) / UNIT)
		was[3] = Vector2(now.x, now.y)
		was[4] = now.z
	if not _cast.has(n):
		was[0] = was[3]
	var k := 1.0 - exp(-delta / TURN * 2.0)
	was[0] = (was[0] as Vector2).lerp(was[3], k)
	was[1] = lerpf(was[1], was[4], k)
	was[2] = true
	_cast[n] = was


static func feet(n) -> Vector2:
	if "foot" in n and n.foot is Vector2:
		return n.foot                     # (the Wyrm's rings: under them on the floor, however high they are)
	return n.global_position + (n._feet() if n.has_method("_feet") else Vector2(0, 14))


## The shadow of somebody whose feet are at this point (the map's pixels): which way and how far it falls (world units), and
## how dark it is (0 none, 1 all). Every light that reaches there pushes it its own way, the brighter the harder, so it
## turns smoothly between two; between two alike it is short and faint. In daylight there is none.
static func falls(view_, at: Vector2) -> Vector3:
	var c: Dictionary = view_.chunk_at(at)
	if c.is_empty():
		return Vector3.ZERO
	var push := Vector2.ZERO
	var sum := 0.0
	for l in lights(c):
		var got := _from(c["light"], l, at)
		push += Vector2(got.x, got.y)
		sum += got.z
	if sum <= 0.0:
		return Vector3.ZERO
	var away := push / sum
	return Vector3(away.x, away.y, clampf(sqrt(sum), 0.0, 1.0) * minf(away.length() / SHORT, 1.0) * LandLight.dimness(c["light"], at))


## Every light that may reach chunk c, as [x, y (the map's pixels), reach, strength].
static func lights(c: Dictionary) -> Array:
	var o: Vector2 = c["light"]["origin"]
	var out: Array = []
	for l: Vector4 in c["lamps"]:
		if l.z <= 0.0:
			break
		out.append(Vector4(l.x + o.x, l.y + o.y, l.z, l.w - 2.0 if l.w >= 2.0 else l.w))
	out.append_array(Array(LandLight.carried))
	return out


## What one light does to it: its way times how far it falls, times how much this light counts (z).
static func _from(d: Dictionary, l: Vector4, at: Vector2) -> Vector3:
	var off := at - Vector2(l.x, l.y)
	var far := (off * Vector2(1.0, 1.3)).length()
	if far >= l.z * LandLight.RIM:
		return Vector3.ZERO
	if far < SELF:
		return Vector3(0.0, 0.0, l.w * 0.6)
	var much: float = LandLight._share_of(d, Vector2(l.x, l.y) - (d["origin"] as Vector2), l.z, at - (d["origin"] as Vector2)) * l.w
	much *= much
	var way := off.normalized() * Vector2(1.0, 0.72) * lerpf(SHORT, LONG, clampf(far / l.z, 0.0, 1.0))
	return Vector3(way.x * much, way.y * much, much)


func _draw() -> void:
	for n in _cast:
		var row: Array = _cast[n]
		if not is_instance_valid(n) or float(row[1]) < 0.03:
			continue
		var way: Vector2 = row[0]
		var long := way.length()
		if long < 1.0:
			continue
		var wide := clampf(float(n.radius) if "radius" in n else 14.0, 10.0, 30.0) * 1.05
		var dir := way / long
		var side := Vector2(-dir.y, dir.x) * wide * Vector2(1.0, 0.72)
		var from := feet(n) - dir * wide * 0.5
		var to := feet(n) + way + dir * wide
		var col := Color(1, 1, 1, float(row[1]) * DARK * (n.modulate.a if n is CanvasItem else 1.0))
		draw_polygon(PackedVector2Array([from - side, from + side, to + side, to - side]), PackedColorArray([col, col, col, col]),
				PackedVector2Array([Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]))
