extends "res://scripts/foes/foe.gd"
## What the enemies of Hollowoak Forest share (30 December 2026): the walking stump, the root grabbers and the wood elf, the
## first three of the twelve in the Bible's forest tab. They are the Highlands' kind of enemy (foe.gd: groups with a home, the
## way round, wounds and stuns) with three things of their own:
##
## THEY LIE HIDDEN. With nobody to fight each goes home and settles: a stump shuts its eyes, roots lie down, an elf drops under
## its leaves. Somebody who comes near enough (`near`) or strikes it wakes it, and getting up takes a moment: the time to
## strike first, or to step back.
##
## THEIR PICTURES are eight views of every strip, each strip cut to what is drawn in it with its own "feet" (art/forest/foes.json,
## tools/new_art/cut_forest_foes.py). ALL STAND-INS until PixelLab.
##
## NO MARKS on the ground and no words: the wind-up is the warning, as everywhere.

const Ills := preload("res://scripts/forest/foes/ills.gd")
const Bits := preload("res://scripts/forest/foes/bits.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const FOREST_BOOK := "forest/foes.json"
const VIEWS := ["", "_se", "_s", "_sw", "_w", "_nw", "_n", "_ne"]      # by angle, east first, clockwise on the screen
const VIEW_KEEP := 0.15
const SHADED := Color(0.44, 0.49, 0.52)      # lying hidden in the deepest shade: as dark as the ground and the leaves there
const SHADED_UP := Color(0.68, 0.72, 0.75)   # ... and up and about there: dim, but never too dark to see its wind-up
const SHADE_SPEED := 2.5                     # how fast it goes from one to the other
const WOOD := [Color("8a6a46"), Color("5a4632")]

var view8 := -1
var settled := 1.0                   # 1: lying hidden, 0: up
var up_len := 0.5                    # how long getting up takes (each kind's UP)
var _up_share := 1.0                 # (1 up and about, 0 lying hidden: how bright it is in the shade)
var _shaded := false
var _rise := false                   # (it is getting up: the fight waits)


func _ready() -> void:
	super._ready()
	up_len = _up_takes()
	if pack == null or pack.alert:
		settled = 0.0


## The strip of its getting up, played backwards as it settles; and the one it lies in.
func _up_strip() -> String:
	return "wake"


## How long getting up takes, in seconds: each kind's own number, in the lab (its pictures go as fast as that asks).
func _up_takes() -> float:
	return _length(_up_strip())


func _down_strip() -> String:
	return "sleep"


## How near somebody must come before it stirs (world units), or it is only seen moving about at home.
func near() -> float:
	return 150.0


func wary() -> float:
	return near() / 300.0            # (a share of pack.gd SIGHT)


func noticed(was_hit: bool) -> void:
	super.noticed(was_hit)
	startled = settled * up_len
	_rise = startled > 0.0


func _calm(delta: float) -> Vector2:
	if mode != "idle":
		_stand_down()
	if hp < max_hp and not worn:
		hp = minf(hp + max_hp * 0.4 * delta, max_hp)
	if global_position.distance_to(home) > 20.0 and settled <= 0.0:
		return _walk(home, 0.8, delta)
	settled = minf(settled + delta / maxf(up_len, 0.05), 1.0)
	return Vector2.ZERO


func _think(delta: float) -> Vector2:
	if fighting() and startled > 0.0:
		settled = clampf((startled - delta) / maxf(up_len, 0.05), 0.0, 1.0)
	elif fighting() and _rise:
		_rise = false
		settled = 0.0
		_risen()
	return super._think(delta)


## It has just got up.
func _risen() -> void:
	pass


# --- Blows ---------------------------------------------------------------------------------------------------------------

## Everybody in front of it, as far as `reach` from its middle and `arc` to either side (radians).
func _before(reach: float, arc: float) -> Array:
	return players().filter(func(p):
		var rel: Vector2 = p.global_position - global_position
		return rel.length() < reach and (rel.length() < radius + 6.0 or absf(facing.angle_to(rel)) <= arc))


## A blow that lands `at` seconds into its strip: has it landed in this tick?
func _lands(at: float, length: float, delta: float) -> bool:
	var gone := length - mode_t
	return gone >= at and gone - delta < at


## Its pictures' own time for a strip.
func _length(anim: String) -> float:
	var s: Dictionary = _art_info().get("strips", {}).get(anim, {})
	return float(s.get("frames", 1)) / maxf(float(s.get("fps", 10.0)), 0.01)


# --- Its pictures ----------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if view8 < 0:
		_look8()
	super._physics_process(delta)
	_look8()


## IN THE SHADE IT IS DARK (a look only): as deep as the shade on the ground under it (forest_looks.gd), so softly in and out as
## it walks; darker while it lies hidden, so that a heap of leaves or a stump passes for the forest's own.
func _process(delta: float) -> void:
	super._process(delta)
	if nav == null or nav.get("looks") == null:
		return
	_up_share = move_toward(_up_share, 0.0 if _hidden() else 1.0, delta * SHADE_SPEED) if _shaded else (0.0 if _hidden() else 1.0)
	_shaded = true
	var dark := Color.WHITE.lerp(SHADED.lerp(SHADED_UP, _up_share), nav.looks.shade_at(global_position / TILE))
	if nav.map.lands.is_empty():
		self_modulate = dark
	else:
		set_meta("shade", dark)          # (in a world the time of day and the torches have their say, too: land_view.gd `_tint_actor`)


## What falls where it stood, and flies off it, is as dark as it was.
func _die() -> void:
	var dark := func(n: Node) -> void:
		if n is SpriteOnce or n is Bits:
			n.modulate = self_modulate
	var home_: Node = get_parent()
	home_.child_entered_tree.connect(dark)
	super._die()
	home_.child_entered_tree.disconnect(dark)


## The way it is looked at from: where it walks while it walks, else where it faces; kept until it has clearly turned.
func _look8() -> void:
	var run: Vector2 = velocity - knock
	var v: Vector2 = run if run.length() > 15.0 and _faces_its_way() else facing
	if v.length() < 0.01:
		return
	var a := v.angle()
	if view8 >= 0 and absf(angle_difference(a, float(view8) * PI / 4.0)) < PI / 8.0 + VIEW_KEEP:
		return
	view8 = posmod(roundi(a / (PI / 4.0)), 8)


func _faces_its_way() -> bool:
	return true


## The one strip to show just now, for its kind: [strip, seconds into it, loops].
func _doing() -> Array:
	return []


func _anim() -> Array:
	if settled >= 1.0:
		return [_down_strip(), anim_time, true]
	if settled > 0.0:
		return _fit(_up_strip(), 1.0 - settled)
	var strips: Dictionary = _art_info().get("strips", {})
	var hurt: Dictionary = strips.get("hit", {})
	var doing := _doing()
	if hit_anim < _length("hit") and not hurt.is_empty() and (doing.is_empty() or _flinches()):
		return ["hit", hit_anim, false]
	if not doing.is_empty():
		return doing
	return ["move" if velocity.length() > 15.0 else "idle", anim_time, true]


## Does a hit show even in the middle of what it does?
func _flinches() -> bool:
	return false


func look_name() -> String:
	return kind


func _art_info() -> Dictionary:
	return actors_of(FOREST_BOOK).get(look_name(), {})


func _art_tex(anim: String) -> Texture2D:
	var info := _art_info()
	return strip_tex(info.get("strips", {}).get(anim, {}).get("box"), str(info.get("sheet", "")))


func _art_key() -> String:
	return "forest/" + look_name()


func _shown(anim: String, info: Dictionary) -> Array:
	var name: String = anim + str(VIEWS[maxi(view8, 0)])
	var strips: Dictionary = info.get("strips", {})
	if not strips.has(name):
		name = anim
	var o: Array = strips.get(name, {}).get("feet", info["origin_feet"])
	return [name, false, Vector2(o[0], o[1])]


func _flip(_what: String) -> bool:
	return false


func drawn_back() -> Vector2:
	return -Vector2.from_angle(float(maxi(view8, 0)) * PI / 4.0)


func _head_y() -> float:
	var idle: Dictionary = _art_info().get("strips", {}).get("idle", {})
	return minf(_feet().y - float(idle["feet"][1]) * art_px(), -radius) if idle.has("feet") else -radius


func _draw_shadow() -> void:
	var info := _art_info()
	var box: Array = info.get("shadow", {}).get("box", [])
	var tex := strip_tex(box, str(info.get("sheet", "")))
	if tex != null:
		Art.draw_strip(self, tex, 1, 0, _feet(), Vector2(float(box[2]) * 0.5, float(box[3]) * 0.5 + float(info.get("shadow_up", 1))), false, Color.WHITE, art_px())


## Lying hidden it has no bar over it, whatever is left of it.
func _hidden() -> bool:
	return settled >= 1.0


func _draw_over(ci: CanvasItem) -> void:
	show_bar = not _hidden()
	super._draw_over(ci)


## Wood comes apart: bark, not blood.
func _death_burst() -> void:
	Bits.burst(self, global_position, 8 if radius < 16.0 else 16, Bits.BARK, radius)


func _death_sound() -> void:
	Sfx.play(self, "thud", -8.0, 1.0 if radius < 16.0 else 0.6)


func net_bits() -> Array:
	return [mode, mode_t, settled, startled]
