extends Node
## THE LAND'S EVENTS (version 74). Darren picked them from the random events in the research "Making the Highlands
## interesting" on 28 November 2026: "rockslide and emberfall is good so add day and night cycle too" (the night is
## night.gd's; the scrap caravan waits for the redrawn elites).
##
## THE RULES (the research's, agreed with the picks): one event at a time, about every EVERY_MIN to EVERY_MAX seconds
## (counted while none is running); a line on the screen first; a mark on the maps while it lasts (the small one and
## the whole one: charts.gd asks `marks`), never anything floating over the land; a danger is always seen or heard
## before it reaches you.
##
## ROCKSLIDE (Darren's pick: "dust and falling pebbles first, then rocks block a tunnel or narrow way; mine through, and
## the slide sometimes uncovers a vein"). In a narrow way (SLIDE_WIDE tiles across at most, rock on both sides) a few
## tiles in front of a player and in plain view: a line and a rumble, then dust and pebbles fall there for SLIDE_WARN
## seconds, then the way is rock from side to side, SLIDE_DEEP tiles deep (LandMap.fill: the land's own rock, dug like
## any other, and saved with the world). Whoever still stands in it is thrown clear and hurt a little (SLIDE_HIT). It is
## plain rock, never ore (version 142, Darren: "this has to be just rock"). The mark stays until the way
## is dug through or SLIDE_LASTS seconds have gone.
##
## (The ember fall was an event of this script's until 23 December 2026: it is ember_fall.gd's now, and every night's.)
##
## The dust and the pebbles are stand-ins drawn in code (from the kit's own rock colours) until the Art builder draws
## them. The rocks are the land's own rock. Every number here is Claude's, in the lab's "Events in the Highlands" group.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Sim := preload("res://scripts/sim.gd")
const Sfx := preload("res://scripts/sfx.gd")

const TILE := 32.0                  # world units in a tile
const UNIT := 2.0                   # world units in an art pixel
static var EVERY_MIN := 360.0       # seconds between one event's end and the next, at least ...
static var EVERY_MAX := 600.0       # ... and at most
const FIRST := 0.5                  # the first comes after this share of that, once the world is opened
const RETRY := 20.0                 # seconds before trying again when nowhere fitted
static var SLIDE_HIT := 8.0         # what the rocks do to whoever still stands there
const SLIDE_WARN := 2.5             # seconds of dust and pebbles before the rocks come down
const SLIDE_WIDE := 3               # tiles across a way, at most, for a slide
const SLIDE_DEEP := 2               # tiles deep the rocks lie along the way
const SLIDE_NEAR := 4               # tiles from the player, at least ...
const SLIDE_FAR := 11               # ... and at most
const SLIDE_LASTS := 180.0          # seconds its mark stays if nobody digs through
const KEEP_CLEAR := 3.5             # tiles round anything to use (a chest, Pip, a waystone) that never fill
const MOUTH_CLEAR := 10.0           # tiles round the cave mouth that never fill

const WORDS := {
	"slide": "Dust from the rock: a rockslide!",
}

var game
var map: LandMap
var world: Node2D
var players: Array = []
var on := true                      # false: no event starts by itself (the checks start them by hand)
var running := ""                   # "" or "slide"
var next_in := 0.0                  # seconds until the next event (counted while none is running)
var slide := {}                     # the slide: {tiles: [Vector2i], middle: Vector2 (world), warn, landed, left}
var started := 0                    # how many events have started (the checks count them)
var dice := RandomNumberGenerator.new()
var _pebble := 0.0
var _fall: Node2D                   # the slide's falling pebbles while it warns (a stand-in drawn in code)


func _ready() -> void:
	Sim.start(dice)
	next_in = dice.randf_range(EVERY_MIN, EVERY_MAX) * FIRST


func _exit_tree() -> void:
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()


## Called by the game every tick (it stands still when the game does).
func tick(delta: float) -> void:
	match running:
		"slide":
			_tick_slide(delta)
		_:
			if on:
				next_in -= delta
				if next_in <= 0.0:
					next_in = EVERY_MIN if start_slide() else RETRY


func _end() -> void:
	running = ""
	next_in = dice.randf_range(EVERY_MIN, maxf(EVERY_MAX, EVERY_MIN))


## What the maps mark while an event lasts: [[where (tiles, may be fractions), "slide"]].
func marks() -> Array:
	var out: Array = []
	if running == "slide" and not slide.is_empty():
		out.append([(slide["middle"] as Vector2) / TILE, "slide"])
	return out


func _say(text: String) -> void:
	if game != null and game.loot != null:
		game.loot.say(text)


## May an event come to player p now? Standing, on the land (not in the Scrapyard, not in a boss fight).
func _free(p) -> bool:
	if not is_instance_valid(p) or p.is_down:
		return false
	var on := Nav.tile_of(p.global_position)
	if map.own_map(on.x, on.y) != null:
		return false                       # (no slides in another biome: they are the Highlands')
	var crown = game.crown if game != null and "crown" in game else null
	if crown != null and crown.fighting():
		return false
	var foes = game.foes if game != null and "foes" in game else null
	if foes != null and foes.yard.size.x > 0.0 and foes.yard.has_point(p.global_position):
		return false
	return true


# --- Rockslide -------------------------------------------------------------------------------

## A rockslide in front of a player (`near`, or whoever it may come to). False if no narrow way near anybody fits.
func start_slide(near = null) -> bool:
	if running != "":
		return false
	var who: Array = [near] if near != null else players.duplicate()
	for p in who:
		if not _free(p):
			continue
		var spot := slide_spot(p)
		if spot.is_empty():
			continue
		slide = {"tiles": spot["tiles"], "middle": spot["middle"], "warn": SLIDE_WARN, "landed": false, "left": SLIDE_LASTS}
		# Its rock is painted while the dust falls (version 137: land_view.gd `paint_ahead`), so it shows the moment it lands.
		var tiles: Array = spot["tiles"]
		if game != null and game.land != null and game.land.has_method("paint_ahead"):
			game.land.paint_ahead(tiles.map(func(u): return [u, LandMap.ROCK]))
		running = "slide"
		started += 1
		_pebble = 0.0
		_say(str(WORDS["slide"]))
		Sfx.play(game, "rumble", -9.0, 1.0)
		return true
	return false


## Where a slide could come down in front of player p: {tiles: [Vector2i], middle: Vector2 (world)}, {} for nowhere.
## A narrow way (rock on both sides, SLIDE_WIDE across at most, going on beyond), SLIDE_NEAR to SLIDE_FAR tiles away, in
## plain view, clear of everybody, of anything to use, of anything standing there and of the cave mouth.
func slide_spot(p) -> Dictionary:
	var nav = game.foes.nav if game != null and game.foes != null else null
	var c := Nav.tile_of(p.global_position)
	var found: Array = []
	for r in range(SLIDE_NEAR, SLIDE_FAR + 1):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if not map.walkable(t.x, t.y):
					continue
				for along in [Vector2i(1, 0), Vector2i(0, 1)]:
					var tiles := _cross(t, along)
					if tiles.is_empty():
						continue
					var middle := Vector2.ZERO
					for u: Vector2i in tiles:
						middle += Nav.middle_of(u)
					middle /= float(tiles.size())
					if nav != null and not nav.sees(p.global_position, middle):
						continue
					found.append({"tiles": tiles, "middle": middle})
		if found.size() >= 6:
			break
	if found.is_empty():
		return {}
	return found[dice.randi_range(0, found.size() - 1)]


## The tiles a slide across the way at t fills, the way running along `along`; [] if it does not fit there.
func _cross(t: Vector2i, along: Vector2i) -> Array:
	var across := Vector2i(along.y, along.x)
	var row: Array = [t]
	for side in [1, -1]:
		var k := 1
		while map.walkable(t.x + across.x * k * side, t.y + across.y * k * side):
			row.append(t + across * k * side)
			k += 1
			if row.size() > SLIDE_WIDE:
				return []
		if not map.is_rock(t.x + across.x * k * side, t.y + across.y * k * side):
			return []               # (water at the side, not rock: not a way through the rock)
	var tiles: Array = []
	for d in SLIDE_DEEP:
		for u: Vector2i in row:
			var v: Vector2i = u + along * d
			if not map.walkable(v.x, v.y):
				return []
			tiles.append(v)
	# The way must go on both sides of it, or it is a dead end being closed.
	var before: Vector2i = t - along
	var after: Vector2i = t + along * SLIDE_DEEP
	if not map.walkable(before.x, before.y) or not map.walkable(after.x, after.y):
		return []
	for u: Vector2i in tiles:
		if not _may_fill(u):
			return []
	return tiles


func _may_fill(u: Vector2i) -> bool:
	if map.fixed(u.x, u.y) or map.veil_at(u.x, u.y) >= 0:
		return false
	# Nor on earth somebody has dug, or a tree they planted (farm.gd).
	if game != null and "farm" in game and game.farm != null and game.farm.beds.has(u):
		return false
	var at := Nav.middle_of(u)
	if at.distance_to(Vector2(map.mouth) * TILE) < MOUTH_CLEAR * TILE:
		return false
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(at) < TILE * 1.5:
			return false
	if game != null:
		for it in game.interactables:
			if (it["at"] as Vector2).distance_to(at) < KEEP_CLEAR * TILE:
				return false
		var foes = game.foes
		if foes != null and foes.yard.size.x > 0.0 and foes.yard.grow(TILE * 4.0).has_point(at):
			return false
		# Not in the Hound Den's maze: it would shut its leader off from whoever she hunts, and lie over its prints and
		# bones. Nor on anything a place has put on the land.
		if game.den != null and game.den.in_tunnels(at) or foes != null and foes.nav.blocked.has(LandMap.key(u.x, u.y)):
			return false
	var cx := floori(float(u.x) / LandMap.CHUNK)
	var cy := floori(float(u.y) / LandMap.CHUNK)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for th in map.things_in(cx + di, cy + dj):
				var foot := LandMap.tile_at(int(th["x"]), int(th["y"]))
				if absi(foot.x - u.x) <= 1 and absi(foot.y - u.y) <= 1:
					return false
	return true


func _tick_slide(delta: float) -> void:
	if not bool(slide["landed"]):
		slide["warn"] = float(slide["warn"]) - delta
		if _fall == null and world != null:
			_fall = Pebbles.new()
			_fall.tiles = slide["tiles"]
			_fall.cols = game.tools._cols("stone") if game != null and game.tools != null else [Color("6c6a78")]
			world.add_child(_fall)
		_pebble -= delta
		if _pebble <= 0.0:
			_pebble = 0.18
			var tiles: Array = slide["tiles"]
			var u: Vector2i = tiles[dice.randi_range(0, tiles.size() - 1)]
			var at := Nav.middle_of(u) + Vector2(dice.randf_range(-10.0, 10.0), dice.randf_range(-8.0, 8.0))
			if game != null and game.tools != null:
				game.tools._dust(at)
		if float(slide["warn"]) <= 0.0:
			_land_slide()
		return
	slide["left"] = float(slide["left"]) - delta
	var through := true
	for u: Vector2i in slide["tiles"]:
		if map.is_rock(u.x, u.y):
			through = false
	if through or float(slide["left"]) <= 0.0:
		slide = {}
		_end()


## The rocks come down: the way is rock, whoever stands in it is thrown clear. Plain rock, always
## (version 142, Darren: "a rockfall fell as ore, this has to be just rock").
func _land_slide() -> void:
	slide["landed"] = true
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()
	_fall = null
	var tiles: Array = slide["tiles"]
	var set := {}
	for u: Vector2i in tiles:
		set[u] = true
	for p in players:
		if not is_instance_valid(p):
			continue
		var pt := Nav.tile_of(p.global_position)
		if set.has(pt):
			var clear := _clear_of(pt, set)
			p.global_position = Nav.middle_of(clear)
			p.reset_physics_interpolation()
			if not p.is_down:
				p.take_damage(SLIDE_HIT, slide["middle"], null)
	for u: Vector2i in tiles:
		map.fill(u.x, u.y, LandMap.ROCK)
	if game != null and game.land != null and game.land.has_method("show_ahead"):
		game.land.show_ahead()             # (painted while the dust fell: version 137)
	var foes = game.foes if game != null else null
	for u: Vector2i in tiles:
		if game != null and game.land != null:
			game.land.changed(u)
		if foes != null and foes.nav != null:
			foes.nav.tile_changed(u)
		if game != null and game.tools != null:
			game.tools._dust(Nav.middle_of(u))
			game.tools._burst(Nav.middle_of(u), 4, game.tools._cols("stone"))
	Sfx.play(game, "slam", -6.0, 0.8)
	Sfx.play(game, "rumble", -10.0, 1.3)
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(slide["middle"]) < 420.0:
			p.shake = maxf(p.shake, 5.0)


## The walkable tile nearest `from` that is not one of the slide's.
func _clear_of(from: Vector2i, set: Dictionary) -> Vector2i:
	for r in range(1, 6):
		var best := LandMap.NOWHERE
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var t := from + Vector2i(i, j)
				if not set.has(t) and map.walkable(t.x, t.y) and (best == LandMap.NOWHERE or Vector2(t - from).length() < Vector2(best - from).length()):
					best = t
		if best != LandMap.NOWHERE:
			return best
	return from


## A slide's warning: pebbles falling off the rock over the way, bouncing once and gone. A stand-in drawn in code (the
## rock's own colours) until the Art builder draws one.
class Pebbles extends Node2D:
	var tiles: Array = []
	var cols: Array = []
	var bits: Array = []             # [{at (world), vel, floor (world y), life, col, size (art px), bounced}]
	var dice := RandomNumberGenerator.new()
	var _next := 0.0

	func _ready() -> void:
		dice.randomize()
		z_index = 1

	func _process(delta: float) -> void:
		_next -= delta
		while _next <= 0.0 and not tiles.is_empty():
			_next += 0.05
			var u: Vector2i = tiles[dice.randi_range(0, tiles.size() - 1)]
			var ground := Nav.middle_of(u) + Vector2(dice.randf_range(-14.0, 14.0), dice.randf_range(-10.0, 10.0))
			bits.append({"at": ground + Vector2(dice.randf_range(-6.0, 6.0), -dice.randf_range(70.0, 120.0)), "vel": Vector2(dice.randf_range(-20.0, 20.0), dice.randf_range(20.0, 80.0)),
				"floor": ground.y, "life": 1.4, "col": cols[dice.randi() % cols.size()], "size": [Vector2(2, 2), Vector2(2, 1), Vector2(1, 1), Vector2(3, 2)][dice.randi() % 4], "bounced": false})
		for b in bits:
			b["vel"] = (b["vel"] as Vector2) + Vector2(0, 900.0 * delta)
			b["at"] = (b["at"] as Vector2) + (b["vel"] as Vector2) * delta
			b["life"] = float(b["life"]) - delta
			if (b["at"] as Vector2).y >= float(b["floor"]):
				b["at"] = Vector2((b["at"] as Vector2).x, float(b["floor"]))
				if bool(b["bounced"]):
					b["life"] = minf(float(b["life"]), 0.25)
					b["vel"] = Vector2.ZERO
				else:
					b["bounced"] = true
					b["vel"] = Vector2((b["vel"] as Vector2).x * 0.5, -(b["vel"] as Vector2).y * 0.3)
		bits = bits.filter(func(b): return float(b["life"]) > 0.0)
		queue_redraw()

	func _draw() -> void:
		for b in bits:
			var at: Vector2 = ((b["at"] as Vector2) / UNIT).round() * UNIT
			var size: Vector2 = (b["size"] as Vector2) * UNIT
			draw_rect(Rect2(at - Vector2(UNIT, UNIT), size + Vector2(UNIT, UNIT) * 2.0), Color(0.098, 0.078, 0.165, 0.55))
			draw_rect(Rect2(at, size), b["col"])
