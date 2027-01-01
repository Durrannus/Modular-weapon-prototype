extends Node2D
## A WEAPON'S ACTIVE RUNE, THE SIZE OF A GOBLIN (memory_goblin.gd): what the goblin who took your Memory learned of the weapon you
## fell with. Darren, 31 December 2026: "let's do the rival"; the Game Bible, "One of your runes": "Whirlwind: it spins; Hook: it
## drags you in; Snipe: a long shot". Each is seen coming by the raised spear and the rune's own colour at its point, none by a mark
## on the ground.
##
## FROM (what each does, and from how near) is asked by the goblin; `cast` begins one. What flies, runs along the ground or falls is
## one of these nodes in the world (`kind`), which hurts players and nobody else, on the game's own ticks. Every number is Claude's.

const Art := preload("res://scripts/art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const FxNew := preload("res://scripts/fx/fx_new.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Sfx := preload("res://scripts/sfx.gd")

## near, far: how far from you it begins one (world units). warn: seconds the spear is up. time: how long it lasts.
const FROM := {
	"whirlwind": {"near": 0.0, "far": 120.0, "warn": 0.6, "time": 1.4},
	"leap": {"near": 70.0, "far": 210.0, "warn": 0.55, "time": 0.42},
	"ghostwield": {"near": 0.0, "far": 200.0, "warn": 0.6, "time": 0.1},
	"volley": {"near": 60.0, "far": 260.0, "warn": 0.6, "time": 0.2},
	"snipe": {"near": 90.0, "far": 420.0, "warn": 0.95, "time": 0.25},
	"arrow_rain": {"near": 40.0, "far": 280.0, "warn": 0.6, "time": 0.2},
	"quake": {"near": 0.0, "far": 170.0, "warn": 0.7, "time": 0.3},
	"bulwark": {"near": 0.0, "far": 260.0, "warn": 0.4, "time": 0.1},
	"hook": {"near": 80.0, "far": 230.0, "warn": 0.6, "time": 0.45},
	"nova": {"near": 0.0, "far": 78.0, "warn": 0.65, "time": 0.2},
	"lance": {"near": 0.0, "far": 230.0, "warn": 0.65, "time": 1.3},
	"spectre": {"near": 0.0, "far": 280.0, "warn": 0.6, "time": 0.1},
}
static var HURT := {"whirlwind": 8.0, "leap": 13.0, "ghostwield": 6.0, "volley": 6.0, "snipe": 15.0, "arrow_rain": 5.0, "quake": 12.0,
	"hook": 5.0, "nova": 11.0, "lance": 4.0, "spectre": 5.0}
const DULL := Color(0.74, 0.70, 0.62)      # his runes shine less than yours, and never burst white
const SPIN := 48.0                   # how far round it the spin reaches
const SPIN_EVERY := 0.45
const LAND := 44.0
const LINE := 230.0                  # the crack and the beam
const RAIN := Vector2(64, 46)
const RAIN_FALLS := 5
const GHOST := 6.0                   # seconds a ghost stays
const SHIELD := 2.6
const RING := Vector2(84, 63)

var kind := ""                       # "shot", "crack", "rain", "beam", "ghost"
var by = null                        # the goblin
var rune := ""
var dir := Vector2.RIGHT
var speed := 0.0
var left := 0.0                      # a shot: how far it still flies. The rest: how long they last
var hurt := 0.0
var wide := 8.0
var strip := ""
var nav = null
var t := 0.0
var _next := 0.0
var _struck := {}


static func color_of(rune_: String) -> Color:
	return SwingBuild.FITTINGS.get(rune_, {}).get("color", Color.WHITE)


## Is it one a goblin can do?
static func knows(rune_: String) -> bool:
	return FROM.has(rune_)


## The active runes of a player's weapon that a goblin can learn.
static func of_weapon(weapon: Dictionary) -> Array:
	var out: Array = []
	for e in weapon.get("effects", []):
		if knows(str(e.get("id", ""))) and not out.has(str(e["id"])):
			out.append(str(e["id"]))
	return out


static func make(goblin, kind_: String, rune_: String, at: Vector2, values := {}) -> Node2D:
	var n = (load("res://scripts/foes/goblin_runes.gd") as GDScript).new()
	n.kind = kind_
	n.by = goblin
	n.rune = rune_
	n.nav = goblin.nav
	n.hurt = float(HURT.get(rune_, 0.0))
	for k in values:
		n.set(k, values[k])
	goblin.get_parent().add_child(n)
	n.global_position = at
	return n


## A picture played once (or for `life`), as a player's own runes are.
static func play(from: Node, name: String, where: Vector2, angle := 0.0, size := 1.0, life := -1.0) -> SpriteOnce:
	var info := BowArt.fx(name)
	var tex := BowArt.fx_texture(name)
	if tex == null or info.is_empty() or not is_instance_valid(from) or from.get_parent() == null:
		return null
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = int(info.get("frames", 1))
	n.fps = float(info.get("fps", 12))
	var o: Array = info.get("origin", [0, 0])
	n.origin = Vector2(o[0], o[1])
	n.angle = angle
	n.size = size * FxNew.size_of(name)
	n.life = life
	n.modulate = DULL
	n.additive = not FxNew.blends_normal(str(info.get("folder", "swing/fx")), name)
	from.get_parent().add_child(n)
	n.global_position = where
	FxNew.dress(n, name, from.get_parent())
	return n


## Everybody of `players` within an oval round `at` is hurt, once each while `struck` remembers them.
static func round_about(goblin, at: Vector2, half: Vector2, dmg: float, struck := {}, afar := false) -> int:
	var hits := 0
	for p in goblin.players():
		if struck.has(p) or ((p.global_position - at) / half).length() > 1.0:
			continue
		struck[p] = true
		p.take_damage(dmg, at, goblin, afar)
		hits += 1
	return hits


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("hazards")
	z_index = 20


func _physics_process(delta: float) -> void:
	t += delta
	if not is_instance_valid(by) or by.dead:
		if kind != "shot":
			queue_free()
			return
		by = null
	match kind:
		"shot":
			_fly(delta)
		"crack":
			_run(delta)
		"rain":
			_fall_down(delta)
		"beam":
			_burn(delta)
		"ghost":
			_haunt(delta)
	queue_redraw()


func _players() -> Array:
	return by.players() if by != null else get_tree().get_nodes_in_group("player").filter(func(p): return not p.is_down)


## A shot flies flat and stops at rock or at the first player it meets; a dodge lets it by.
func _fly(delta: float) -> void:
	var step := speed * delta
	var was := global_position
	global_position += dir * step
	left -= step
	for p in _players():
		var near := Geometry2D.get_closest_point_to_segment(p.global_position, was, global_position)
		if near.distance_to(p.global_position) <= p.RADIUS + wide and p.can_be_hit(by):
			p.take_damage(hurt, global_position - dir * 12.0, by, true)
			play(self, "snipe_hit" if rune == "snipe" else "bolt_hit", near + Vector2(0, -10), dir.angle(), 0.7)
			queue_free()
			return
	if left <= 0.0 or nav != null and not nav.sees(was, global_position):
		play(self, "bolt_hit", global_position + Vector2(0, -10), dir.angle(), 0.6)
		queue_free()


## The crack runs out along the ground and throws up whoever its front reaches.
func _run(delta: float) -> void:
	var was := maxf(t - delta, 0.0) * speed
	var front := minf(t * speed, left)
	for p in _players():
		var rel: Vector2 = p.global_position + Vector2(0, 10) - global_position
		var along := rel.dot(dir)
		if not _struck.has(p) and along > was - p.RADIUS and along < front + p.RADIUS and absf(rel.dot(dir.orthogonal())) < wide + p.RADIUS:
			_struck[p] = true
			p.take_damage(hurt, global_position + dir * maxf(along - 20.0, 0.0), by)
	if front >= left:
		queue_free()


## The first arrows fall round about and hurt nobody: the warning. Then a fall every so often on the same ground.
func _fall_down(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.32
	_struck["falls"] = int(_struck.get("falls", 0)) + 1
	var fall: int = _struck["falls"]
	for k in 6:
		var turn := randf() * TAU
		var a := play(self, "rain_arrow", global_position + Vector2(cos(turn), sin(turn)) * RAIN * sqrt(randf()))
		if a != null:
			a.hold = 0.8 if FxNew.has("rain_arrow") else 0.3
			a.wait = randf() * 0.2
	Sfx.play(self, "swing", -18.0, 1.5)
	if fall > 2:
		round_about(by, global_position, RAIN, hurt, {}, true)
	if fall >= RAIN_FALLS + 2:
		queue_free()


## The beam goes where the goblin looks, as far as the rock, and burns whoever stands in it.
func _burn(delta: float) -> void:
	left -= delta
	dir = by.facing
	global_position = by.global_position
	_next -= delta
	if left <= 0.0:
		queue_free()
		return
	if _next > 0.0:
		return
	_next = 0.35
	for p in by.players():
		var rel: Vector2 = p.global_position - global_position
		if rel.dot(dir) > 0.0 and rel.dot(dir) < reach() and absf(rel.dot(dir.orthogonal())) < p.RADIUS + 9.0:
			p.take_damage(hurt, global_position, by, true)


func reach() -> float:
	var far := LINE
	if nav != null:
		while far > 40.0 and not nav.sees(global_position, global_position + dir * far):
			far -= 16.0
	return far


## The ghost stands beside the goblin and throws a light at its player now and then.
func _haunt(delta: float) -> void:
	left -= delta
	var beside: Vector2 = by.global_position + by.facing.orthogonal() * 34.0
	global_position = global_position.lerp(beside, minf(delta * 5.0, 1.0))
	if left <= 0.0:
		play(self, "spectre_appear", global_position + Vector2(0, 10))
		queue_free()
		return
	_next -= delta
	if _next <= 0.0 and by.target != null:
		_next = 1.3
		dir = (by.target.global_position - global_position).normalized()
		make(by, "shot", rune, global_position, {"dir": dir, "speed": 230.0, "left": 330.0, "wide": 7.0, "strip": "orbit_orb"})
		Sfx.play(self, "bow", -14.0, 1.6)


# --- What is seen ------------------------------------------------------------------------------------------------------------

func _draw() -> void:
	match kind:
		"shot":
			if strip != "" and _frame(strip, Vector2(0, -10), dir.angle() if strip != "orbit_orb" else 0.0):
				return
			draw_rect(Rect2(-4, -14, 8, 8), color_of(rune))
		"beam":
			_draw_beam()
		"ghost":
			_draw_ghost()


func _frame(name: String, at: Vector2, angle := 0.0, size := 1.0) -> bool:
	var tex := BowArt.fx_texture(name)
	var info := BowArt.fx(name)
	if tex == null or info.is_empty():
		return false
	var o: Array = info.get("origin", [0, 0])
	var n := maxi(int(info.get("frames", 1)), 1)
	Art.draw_strip(self, tex, n, int(t * float(info.get("fps", 12))) % n, at, Vector2(o[0], o[1]), false, Color.WHITE, FxNew.px(name) * size, angle)
	return true


func _draw_beam() -> void:
	var from := dir * 26.0 + Vector2(0, -12)
	var tex := BowArt.fx_texture("lance_beam_1")
	var info := BowArt.fx("lance_beam_1")
	var px := FxNew.px("lance_beam_1")
	var far := (reach() - 26.0) / px
	if tex == null or info.is_empty():
		draw_line(from, from + dir * far * px, color_of(rune), 4.0)
		return
	var n := maxi(int(info.get("frames", 4)), 1)
	var fw := float(tex.get_width()) / n
	var fh := float(tex.get_height())
	draw_set_transform(from, dir.angle(), Vector2(px, px))
	var x := 0.0
	while x < far:
		var w := minf(fw, far - x)
		draw_texture_rect_region(tex, Rect2(x, -float(info["origin"][1]), w, fh), Rect2(int(t * 16.0) % n * fw, 0, w, fh))
		x += fw
	draw_set_transform(Vector2.ZERO)
	_frame("lance_start", from)


## The goblin's own picture, pale and see-through.
func _draw_ghost() -> void:
	var sp: Dictionary = by._sprite()
	if sp.is_empty():
		return
	var fade := clampf(minf(t * 3.0, left * 2.0), 0.0, 1.0) * 0.5
	Art.draw_strip(self, sp["tex"], sp["frames"], sp["frame"], by._feet(), sp["origin"], sp["flip"], Color(color_of(rune), fade), by.art_px())
