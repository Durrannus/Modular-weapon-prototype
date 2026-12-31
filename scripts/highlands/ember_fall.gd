extends Node
## THE EMBER FALL (the Game Bible, Progression doc, "Core loop, Memory and Forge Sparks"; Darren's pick of 28 November
## 2026: "at night a few forge embers drift down onto the moor and glow until dawn; pick them up for Memory"). It takes
## the place of version 74's (six at once at dusk, some nights, and five of them an Ember heart): the Bible dropped the
## Ember heart, since a lasting boost is a Forge Spark's now.
##
## THE RULES. While it is dark, every night, an ember drifts down now and then onto open moor in sight of the squad,
## slowly enough to be watched. It lies there glowing, lights the ground round it, and those near you are marked on the
## maps. Whoever walks over it gives everybody MEMORY Memory. As dawn begins, before it is any lighter, none fall any
## more and those left go out. Nothing falls in the snow, on the goblins' ground, in the Scrapyard, in a tunnel, on
## anything built, or where any part of it would lie under or in the picture of something that stands there (`clear`).
## It is no event of events.gd's any more, so a rockslide can come on the same night. All of its light comes and goes softly.
##
## DARREN, 26 December 2026: "too many embers at night also the map is littered", "night embers land inside objects like
## rocks", "embers at night need to dissappear when the sun comes up" (they lay there 49 seconds into a dawn of 72).
##
## Claude's (the README has them): every night; one every EVERY seconds or so; at most MOST lying near the squad and EVER
## on the land; the Memory; that an older character keeps the health of the Ember hearts it had made.
##
## The ember is a STAND-IN (art/fx/sparks.png, tools/new_art/make_sparks.py). Its numbers are in the lab's group "Embers
## at night".

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const Landing := preload("res://scripts/highlands/landing.gd")

const TILE := 32.0
const PX := Art.NEW_PX               # world units to one of the pictures' pixels
static var EVERY := 45.0             # seconds between two embers, about (0: none fall)
static var MOST := 3                 # embers lying near the squad at once, at most ...
static var EVER := 8                 # ... and on the whole land
static var MEMORY := 10              # Memory an ember gives everybody
const NEAR := 5                      # tiles from a player one lands, at least ...
const FAR := 17                      # ... and at most: in view, or a step past its edge
const APART := 6.0                   # tiles between two
const ROUND := 34.0                  # tiles: those this near anybody count toward MOST, and are on the maps
const LOOK := Rect2(-17.0, -11.0, 34.0, 22.0)     # picture pixels: what it covers of the ground round where it lies (its ash is the widest of it) ...
const SPARE := 6.0                   # ... and this much more (world units) is kept clear of everything's picture
const DOWN := 220.0                  # world units: how far below it a thing may stand whose picture still reaches it, ...
const SIDE := 130.0                  # ... and how far to each side
const AFTER_NIGHT := 4.5             # seconds after the night's own line at dusk before this one's
const FALL := 5.5                    # seconds one takes to come down ...
const FROM := 300.0                  # ... from this high (picture pixels)
const LAND_LIGHT := 1.6              # seconds before it lands that its light starts to show on the ground
const PICK := 22.0                   # world units: this near and it is picked up
const LIGHTS := [[36.0, 0.34], [21.0, 0.58]]     # its light on the ground: map pixels it reaches and how strong, the wide faint one and the near one
const GO := 4.0                      # seconds one takes to go out at dawn

## What an Ember heart is worth to a character that made some before 23 December 2026 (version 74 to 143): gear.gd's
## `refresh` still adds it. Nothing makes new ones.
const HEART_HEALTH := 10.0

const WORDS := {
	"fall": "Embers from the forge drift down in the dark",
	"out": "Dawn: the last embers go out",
}


## One ember.
class Ember extends Node2D:
	var tile := Vector2i.ZERO
	var at := Vector2.ZERO           # where it comes to lie (world units)
	var t := 0.0                     # seconds since it began to fall
	var sway := 0.0
	var turn := 0.0
	var going := -1.0                # seconds it has been going out, or -1
	var lit := 0.0                   # how much of its light is on the ground now
	var sheet: Texture2D
	var book := {}

	func landed() -> bool:
		return t >= FALL

	func _put(name: String, foot: Vector2, frame: int, a: float) -> void:
		var e: Dictionary = book.get(name, {})
		if sheet == null or e.is_empty():
			return
		var b: Array = e["box"]
		var w := float(b[2])
		var h := float(b[3])
		draw_texture_rect_region(sheet, Rect2(foot - Vector2(float(e["foot"][0]), float(e["foot"][1])) * PX, Vector2(w, h) * PX),
			Rect2(float(b[0]) + w * float(posmod(frame, int(e["frames"]))), float(b[1]), w, h), Color(1, 1, 1, a))

	func _draw() -> void:
		var a := 1.0 if going < 0.0 else clampf(1.0 - going / GO, 0.0, 1.0)
		if not landed():
			# It drifts from side to side as it sinks, a little less the nearer it is.
			var k := clampf(t / FALL, 0.0, 1.0)
			var up := (1.0 - k) * FROM
			var off := (sin(t * 1.7 + turn) * 14.0 + sway * 26.0) * (1.0 - k)
			_put("fall", (Vector2(off, -up)).round() * PX, int(t * 9.0), clampf(t / 0.8, 0.0, 1.0) * a)
			return
		var since := t - FALL
		_put("ash", Vector2(0, 1) * PX, 0, clampf(since / 0.6, 0.0, 1.0) * a)
		var beat := 0.5 + 0.5 * sin(since * 1.9 + turn)
		_put("halo_ember", Vector2(0, -1) * PX, 0, clampf(since / 0.8, 0.0, 1.0) * a * (0.82 + 0.18 * beat))
		_put("ember", Vector2.ZERO, int(beat * 2.99), a)


var game
var map: LandMap
var world: Node2D
var players: Array = []
var on := true                       # false: none fall by themselves (the checks let them fall by hand)
var embers: Array = []               # [Ember]: falling, lying and going out
var next_in := 0.0                   # seconds until the next one falls
var dark := false                    # is it an ember's time (`_time`)
var fallen := 0                      # how many have fallen (the checks count them)
var dice := RandomNumberGenerator.new()
var sheet: Texture2D
var book := {}
var _later := ""
var _later_in := 0.0
var _soft := 0.0
var _stood: Array = []               # what stands on the land that is none of the map's own things: the tiles, once ...
var _pieces: Array = []              # ... and the pictures of the tall ones ([foot, picture])
var _asked := false


func _ready() -> void:
	Sim.start(dice)
	sheet = Art.texture("fx/sparks.png")
	book = Art.json("fx/sparks.json").get("pieces", {})


func _exit_tree() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not bool(l.get("ember", false)))


## Every tick (highlands.gd; it stands still when the game does).
func tick(delta: float) -> void:
	var now := _time()
	if now != dark:
		dark = now
		if dark:
			next_in = AFTER_NIGHT + 1.5
			if on and EVERY > 0.0:
				_later = str(WORDS["fall"])
				_later_in = AFTER_NIGHT
		else:
			_later = ""
			if embers.any(func(e): return e.landed()):
				_later = str(WORDS["out"])
				_later_in = AFTER_NIGHT
			for e in embers:
				if e.going < 0.0:
					e.going = 0.0
	if _later != "":
		_later_in -= delta
		if _later_in <= 0.0:
			_say(_later)
			_later = ""
	if dark and on and EVERY > 0.0:
		next_in -= delta
		if next_in <= 0.0:
			next_in = dice.randf_range(EVERY * 0.6, EVERY * 1.4)
			if near() < MOST and embers.size() < EVER:
				fall()
	_tick_embers(delta)


## Is it an ember's time: from the middle of dusk until dawn begins (then they have the nine seconds before the first of
## the day's light to go out in).
static func _time() -> bool:
	return LandLight.dark() and LandLight.phase() != "dawn"


## How many lie (or are coming down) near anybody.
func near() -> int:
	return embers.filter(_is_near).size()


func _is_near(e: Ember) -> bool:
	return players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(e.at) < ROUND * TILE)


## An ember starts to fall: at `tile`, or wherever one may land. Null if there is nowhere.
func fall(tile := LandMap.NOWHERE) -> Ember:
	if tile == LandMap.NOWHERE:
		tile = spot()
	if tile == LandMap.NOWHERE or world == null:
		return null
	var e := Ember.new()
	e.tile = tile
	e.at = Nav.middle_of(tile)
	e.position = e.at
	e.sway = dice.randf_range(-1.0, 1.0)
	e.turn = dice.randf_range(0.0, TAU)
	e.sheet = sheet
	e.book = book
	e.z_index = 20                   # (over the trees while it is in the air)
	e.add_to_group("unlit")          # (its own glow is never dimmed by the dark)
	world.add_child(e)
	embers.append(e)
	fallen += 1
	return e


## Where one may land: open moor, NEAR to FAR tiles from somebody, APART from the others.
func spot() -> Vector2i:
	var gate := Vector2.INF
	var crown = game.crown if game != null and "crown" in game else null
	if crown != null and crown.has_method("gate_feet") and crown.plan.get("ok", false):
		gate = crown.gate_feet()
	var foes = game.foes if game != null and "foes" in game else null
	for n in 60:
		if players.is_empty():
			break
		var p = players[dice.randi_range(0, players.size() - 1)]
		if not _free(p):
			continue
		var c := Nav.tile_of(p.global_position)
		var t := c + Vector2i((Vector2.from_angle(dice.randf_range(0.0, TAU)) * dice.randf_range(NEAR, FAR)).round())
		if not lands(t) or players.any(func(o): return is_instance_valid(o) and Vector2(t - Nav.tile_of(o.global_position)).length() < float(NEAR) - 0.8):
			continue
		var at := Nav.middle_of(t)
		if gate != Vector2.INF and at.distance_to(gate) < FoePlan.SCRAP_REACH * TILE:
			continue
		if foes != null and foes.yard.size.x > 0.0 and foes.yard.grow(TILE * 4.0).has_point(at):
			continue
		if foes != null and foes.nav != null and not foes.nav.joined(foes.nav.nearest_free(t), foes.nav.nearest_free(c)):
			continue
		if embers.any(func(e): return Vector2(e.tile - t).length() < APART) or not clear(t):
			continue
		return t
	return LandMap.NOWHERE


## Is tile t open moor an ember may lie on: grown ground (no dug floor, nothing built), wide open, out of the snow?
func lands(t: Vector2i) -> bool:
	if map.own_map(t.x, t.y) != null or not map.walkable(t.x, t.y) or map.veil_at(t.x, t.y) >= 0 or map.kind(t.x, t.y) == LandMap.FLOOR:
		return false
	var n := 0
	for j in range(-2, 3):
		for i in range(-2, 3):
			var u := t + Vector2i(i, j)
			var k := LandMap.key(u.x, u.y)
			if map.laid.has(k) or map.walled.has(k):
				return false
			if map.walkable(u.x, u.y):
				n += 1
	return n == 25 and Snow.depth(map, float(t.x) + 0.5, float(t.y) + 0.5) <= 0.0


## Would one lie on tile t in plain sight: no part of it under, in or against the picture of anything that stands there?
## (Darren, 26 December: "night embers land inside objects like rocks". A tile is free long before a boulder's picture
## ends, and a tree's crown reaches five tiles up from its foot.)
func clear(t: Vector2i) -> bool:
	var at := Nav.middle_of(t)
	var look := Rect2(at + LOOK.position * PX, LOOK.size * PX).grow(SPARE)
	var span := float(LandMap.CHUNK) * TILE
	for cy in range(floori((look.position.y - 32.0) / span), floori((at.y + DOWN) / span) + 1):
		for cx in range(floori((at.x - SIDE) / span), floori((at.x + SIDE) / span) + 1):
			for thing in map.things_in(cx, cy):
				var row: Dictionary = Landing._row(map, thing)
				if not row.is_empty() and (row["picture"] as Rect2).intersects(look):
					return false
	if not _asked and game != null and game.has_method("_stood_on"):
		_asked = true
		_stood = game._stood_on()
		_pieces = game._own_pieces()
	if map.keeps.any(func(r): return (r as Rect2i).has_point(t)) or _pieces.any(func(s): return (s[1] as Rect2).intersects(look)):
		return false
	# (Whatever else has a place of its own, a chest, a station, a waystone: nothing as tall as three tiles stands on it.)
	if _stood.any(func(o): return absi(o.x - t.x) <= 1 and o.y >= t.y - 1 and o.y <= t.y + 3):
		return false
	# (Those were all there when the land was made. What somebody builds comes later, so it is asked every time.)
	for j in range(-1, 4):
		for i in range(-1, 2):
			if _built_over(t + Vector2i(i, j)):
				return false
	var foes = game.foes if game != null and "foes" in game else null
	return foes == null or foes.nav == null or foes.nav.is_free(t)


## Has somebody built something on this tile (a wall, a chest, a station, a bedroll; not a floor)?
func _built_over(t: Vector2i) -> bool:
	return game != null and "homes" in game and game.homes != null and game.homes.stands(t)


func _free(p) -> bool:
	if not is_instance_valid(p) or p.is_down:
		return false
	var crown = game.crown if game != null and "crown" in game else null
	if crown != null and crown.fighting():
		return false
	var foes = game.foes if game != null and "foes" in game else null
	return not (foes != null and foes.yard.size.x > 0.0 and foes.yard.has_point(p.global_position))


func _tick_embers(delta: float) -> void:
	var lit := false
	_soft += delta
	var beat := _soft >= 0.1         # (a light that is coming or going moves ten times a second)
	if beat:
		_soft = 0.0
	for e: Ember in embers.duplicate():
		var was := e.landed()
		e.t += delta
		if e.landed() and not was:
			e.z_index = 0
			e.position = e.at
		if e.going >= 0.0:
			e.going += delta
		# Its light comes up on the ground as it nears it, and goes with it.
		var want := clampf((e.t - (FALL - LAND_LIGHT)) / LAND_LIGHT, 0.0, 1.0) if e.going < 0.0 else clampf(1.0 - e.going / GO, 0.0, 1.0) * (1.0 if was else 0.0)
		if beat and not is_equal_approx(want, e.lit):
			e.lit = want
			lit = true
		e.queue_redraw()
		if e.going >= GO:
			_gone(e)
			lit = true
		elif e.landed() and e.going < 0.0 and _built_over(e.tile):
			pick(e)                  # (somebody builds on top of it: it is theirs, never under a chest)
			lit = true
		elif e.landed() and e.going < 0.0:
			for p in players:
				if is_instance_valid(p) and not p.is_down and p.global_position.distance_to(e.at) < PICK:
					pick(e)
					lit = true
					break
	if lit:
		_lights()


func _gone(e: Ember) -> void:
	embers.erase(e)
	if is_instance_valid(e):
		e.queue_free()


## An ember is picked up: everybody gets its Memory.
func pick(e: Ember) -> void:
	var at := e.at
	_gone(e)
	if game != null and "loot" in game and game.loot != null:
		for i in players.size():
			if is_instance_valid(players[i]):
				game.loot.give(i, "memory", MEMORY, at, 0.0)
	Sfx.play(game, "pickup", -7.0, 1.3)


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	return [dark, next_in, fallen, embers.map(func(e): return [e.tile, e.t, e.going])]


## What the maps mark, only those near somebody: [[where (tiles, may be fractions), "ember"]].
func marks() -> Array:
	return embers.filter(func(e): return e.landed() and e.going < 0.0 and _is_near(e)).map(func(e): return [e.at / TILE, "ember"])


func _lights() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not bool(l.get("ember", false)))
	for e: Ember in embers:
		if e.lit > 0.0:
			for l in LIGHTS:
				LandLight.extra.append({"x": e.at.x / 2.0, "y": e.at.y / 2.0 - 2.0, "r": l[0], "night": true, "fire": true, "strength": float(l[1]) * e.lit, "ember": true})
	if game != null and is_instance_valid(game) and game.land != null and game.land.has_method("lights_changed"):
		game.land.lights_changed()


func _say(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text)
