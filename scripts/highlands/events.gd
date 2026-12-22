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
## any other, and saved with the world). Whoever still stands in it is thrown clear and hurt a little (SLIDE_HIT). In
## SLIDE_VEIN of slides one or two of the fallen tiles are tin or copper, drawn as a vein. The mark stays until the way
## is dug through or SLIDE_LASTS seconds have gone.
##
## EMBER FALL (Darren's pick: "at night a few forge embers drift down onto the moor and glow until dawn; pick them up
## for Memory"). At dusk, on EMBER_NIGHTS of the nights when no other event is running: a line (once the night's own
## has been read), and a few seconds later
## EMBERS embers drift down onto open moor within EMBER_FAR tiles of the squad (never in the snow, on the goblin
## ground or in the Scrapyard), each with a mark on the maps. They glow where they lie, and light the ground round them
## in the dark. Walk over one and it is everybody's: EMBER_MEMORY Memory each, and an ember towards an EMBER HEART
## (Claude's proposal in the Bible, built as Claude's choice): every EMBERS_FOR_HEART embers make one, HEART_HEALTH more
## health for good, HEARTS_MOST at most (loot.gd's purse keeps them with the character; gear.gd's refresh adds them).
## At dawn the rest go out.
##
## What an ember looks like, the dust and the pebbles are stand-ins drawn in code (from the kit's own ember and rock
## colours) until the Art builder draws them. The rocks are the land's own rock. Every number here is Claude's, in the
## lab's "Events in the Highlands" group.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Sfx := preload("res://scripts/sfx.gd")

const TILE := 32.0                  # world units in a tile
const UNIT := 2.0                   # world units in an art pixel
static var EVERY_MIN := 360.0       # seconds between one event's end and the next, at least ...
static var EVERY_MAX := 600.0       # ... and at most
const FIRST := 0.5                  # the first comes after this share of that, once the world is opened
const RETRY := 20.0                 # seconds before trying again when nowhere fitted
static var SLIDE_VEIN := 0.35       # the share of slides that bring down a vein
static var SLIDE_HIT := 8.0         # what the rocks do to whoever still stands there
const SLIDE_WARN := 2.5             # seconds of dust and pebbles before the rocks come down
const SLIDE_WIDE := 3               # tiles across a way, at most, for a slide
const SLIDE_DEEP := 2               # tiles deep the rocks lie along the way
const SLIDE_NEAR := 4               # tiles from the player, at least ...
const SLIDE_FAR := 11               # ... and at most
const SLIDE_LASTS := 180.0          # seconds its mark stays if nobody digs through
const KEEP_CLEAR := 3.5             # tiles round anything to use (a chest, Pip, a waystone) that never fill
const MOUTH_CLEAR := 10.0           # tiles round the cave mouth that never fill
static var EMBER_NIGHTS := 0.6      # the share of nights the embers fall (when no other event is running)
static var EMBERS := 6              # embers in a fall
static var EMBER_MEMORY := 12       # Memory an ember gives everybody
static var EMBERS_FOR_HEART := 5    # embers for an Ember heart
static var HEART_HEALTH := 10.0     # health an Ember heart adds for good
static var HEARTS_MOST := 5         # Ember hearts a character can have
const EMBER_NEAR := 12              # tiles from a player an ember lands, at least ...
const EMBER_FAR := 60               # ... and at most
const EMBER_APART := 9.0            # tiles between two embers, at least
const EMBER_AHEAD := 3.0            # seconds between the line and the first ember coming down
const AFTER_NIGHT := 4.5            # seconds after the night's own line at dusk or dawn before the embers' (so neither hides the other)
const EMBER_FALL := 1.6             # seconds an ember takes to come down
const EMBER_PICK := 20.0            # world units: this near and it is picked up
const EMBER_LIGHT := 26.0           # art pixels its glow lights round it in the dark
const EMBER_COLS := [Color("4a1428"), Color("8a2030"), Color("c83c2c"), Color("f06a2a"), Color("ff9c32"), Color("ffc850")]

const WORDS := {
	"slide": "Dust from the rock: a rockslide!",
	"vein": "The rockslide brought down a vein of %s",
	"embers": "Embers are falling from the forge onto the moor",
	"ember": "An ember: %d of %d for an Ember heart",
	"heart": "An Ember heart: %d more health for good",
	"out": "Dawn: the embers go out",
}

var game
var map: LandMap
var world: Node2D
var players: Array = []
var on := true                      # false: no event starts by itself (the checks start them by hand)
var running := ""                   # "", "slide" or "embers"
var next_in := 0.0                  # seconds until the next event (counted while none is running)
var slide := {}                     # the slide: {tiles: [Vector2i], middle: Vector2 (world), warn, landed, left, ore}
var embers: Array = []              # the embers of a fall: {at: Vector2 (world), tile: Vector2i, wait, node}
var phase := ""
var started := 0                    # how many events have started (the checks count them)
var dice := RandomNumberGenerator.new()
var ember_in := -1.0                # seconds until tonight's embers fall (-1: none tonight)
var _pebble := 0.0
var _fall: Node2D                   # the slide's falling pebbles while it warns (a stand-in drawn in code)
var _later := ""                    # a line to say in _later_in seconds
var _later_in := 0.0


func _ready() -> void:
	dice.randomize()
	next_in = dice.randf_range(EVERY_MIN, EVERY_MAX) * FIRST


func _exit_tree() -> void:
	_clear_lights()
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()


## Called by the game every tick (it stands still when the game does).
func tick(delta: float) -> void:
	var now := LandLight.phase()
	if now != phase:
		if phase != "" and now == "dusk" and running == "" and on and dice.randf() < EMBER_NIGHTS:
			ember_in = AFTER_NIGHT
		if now == "dawn":
			ember_in = -1.0
			if running == "embers":
				_embers_out()
		phase = now
	if ember_in >= 0.0:
		ember_in -= delta
		if ember_in < 0.0 and running == "":
			start_embers()
	if _later != "":
		_later_in -= delta
		if _later_in <= 0.0:
			_say(_later)
			_later = ""
	match running:
		"slide":
			_tick_slide(delta)
		"embers":
			_tick_embers(delta)
		_:
			if on:
				next_in -= delta
				if next_in <= 0.0:
					next_in = EVERY_MIN if start_slide() else RETRY


func _end() -> void:
	running = ""
	next_in = dice.randf_range(EVERY_MIN, maxf(EVERY_MAX, EVERY_MIN))


## What the maps mark while an event lasts: [[where (tiles, may be fractions), "slide" or "ember"]].
func marks() -> Array:
	var out: Array = []
	if running == "slide" and not slide.is_empty():
		out.append([(slide["middle"] as Vector2) / TILE, "slide"])
	elif running == "embers":
		for e in embers:
			if float(e["wait"]) <= 0.0:
				out.append([(e["at"] as Vector2) / TILE, "ember"])
	return out


func _say(text: String) -> void:
	if game != null and game.loot != null:
		game.loot.say(text)


## May an event come to player p now? Standing, on the land (not in the Scrapyard, not in a boss fight).
func _free(p) -> bool:
	if not is_instance_valid(p) or p.is_down:
		return false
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
		var ore := -1
		if dice.randf() < SLIDE_VEIN:
			ore = LandMap.TIN if dice.randf() < 0.5 else LandMap.COPPER
			var mid := Nav.tile_of(spot["middle"])
			if ore == LandMap.COPPER and not map.copper_at(mid.x, mid.y):
				ore = LandMap.TIN      # (nearer the cave than the Old Quarry there is no copper: version 94)
		slide = {"tiles": spot["tiles"], "middle": spot["middle"], "warn": SLIDE_WARN, "landed": false, "left": SLIDE_LASTS, "ore": ore}
		# Which of its tiles bring ore is known from the start (version 137), so its rock can be painted while the
		# dust falls (land_view.gd `paint_ahead`) and shows the moment it lands.
		var tiles: Array = spot["tiles"]
		var veined: Array = []
		if ore >= 0:
			veined.append(tiles[dice.randi_range(0, tiles.size() - 1)])
			if dice.randf() < 0.5:
				var more: Vector2i = tiles[dice.randi_range(0, tiles.size() - 1)]
				if not veined.has(more):
					veined.append(more)
		slide["veined"] = veined
		if game != null and game.land != null and game.land.has_method("paint_ahead"):
			game.land.paint_ahead(tiles.map(func(u): return [u, ore if veined.has(u) else LandMap.ROCK]))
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
	var cx := floori(float(u.x) / LandMap.CHUNK)
	var cy := floori(float(u.y) / LandMap.CHUNK)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for th in map.things_in(cx + di, cy + dj):
				var foot := Vector2i(int(th["x"]) / LandMap.TILE_PX, int(th["y"]) / LandMap.TILE_PX)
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


## The rocks come down: the way is rock, whoever stands in it is thrown clear, and perhaps a vein came with it.
func _land_slide() -> void:
	slide["landed"] = true
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()
	_fall = null
	var tiles: Array = slide["tiles"]
	var ore := int(slide["ore"])
	var veined: Array = slide.get("veined", [])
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
		map.fill(u.x, u.y, ore if veined.has(u) else LandMap.ROCK)
	if not veined.is_empty():
		map.add_vein(veined, ore)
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
	if ore >= 0:
		_say(str(WORDS["vein"]) % ("tin" if ore == LandMap.TIN else "copper"))


## The walkable tile nearest `from` that is not one of the slide's.
func _clear_of(from: Vector2i, set: Dictionary) -> Vector2i:
	for r in range(1, 6):
		var best := Vector2i(-1, -1)
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var t := from + Vector2i(i, j)
				if not set.has(t) and map.walkable(t.x, t.y) and (best.x < 0 or Vector2(t - from).length() < Vector2(best - from).length()):
					best = t
		if best.x >= 0:
			return best
	return from


# --- Ember fall ------------------------------------------------------------------------------

## The embers fall. False if no open moor near anybody can take them.
func start_embers() -> bool:
	if running != "":
		return false
	var spots := ember_spots()
	if spots.is_empty():
		return false
	embers = []
	for k in spots.size():
		embers.append({"at": Nav.middle_of(spots[k]), "tile": spots[k], "wait": EMBER_AHEAD + EMBER_FALL + float(k) * 0.7, "node": null})
	running = "embers"
	started += 1
	_say(str(WORDS["embers"]))
	Sfx.play(game, "forged", -14.0, 0.6)
	return true


## Where the embers of a fall land: open moor (wide open ground, outside the snow, the goblin ground and the
## Scrapyard), EMBER_NEAR to EMBER_FAR tiles from somebody, EMBER_APART apart, up to EMBERS of them.
func ember_spots() -> Array:
	var out: Array = []
	var gate := Vector2.INF
	var crown = game.crown if game != null and "crown" in game else null
	if crown != null and crown.has_method("gate_feet") and crown.plan.get("ok", false):
		gate = crown.gate_feet()
	var foes = game.foes if game != null else null
	var tries := 0
	while out.size() < EMBERS and tries < 900:
		tries += 1
		var p = players[dice.randi_range(0, players.size() - 1)]
		if not _free(p):
			continue
		var c := Nav.tile_of(p.global_position)
		# (rounded, not cut toward nothing, so a spot is never more than half a tile in each way nearer than EMBER_NEAR:
		# version 137)
		var t := c + Vector2i((Vector2.from_angle(dice.randf_range(0.0, TAU)) * dice.randf_range(EMBER_NEAR, EMBER_FAR)).round())
		if not map.walkable(t.x, t.y) or map.veil_at(t.x, t.y) >= 0 or not _open(t):
			continue
		var at := Nav.middle_of(t)
		if Snow.depth(map, float(t.x) + 0.5, float(t.y) + 0.5) > 0.0:
			continue
		if gate != Vector2.INF and at.distance_to(gate) < FoePlan.SCRAP_REACH * TILE:
			continue
		if foes != null and foes.yard.size.x > 0.0 and foes.yard.grow(TILE * 4.0).has_point(at):
			continue
		if foes != null and foes.nav != null and foes.nav.steps(at, p.global_position) < 0 and foes.nav.steps(at, Vector2(map.mouth) * TILE) < 0:
			continue
		var apart := true
		for o: Vector2i in out:
			if Vector2(o - t).length() < EMBER_APART:
				apart = false
		if apart:
			out.append(t)
	return out


## Wide open ground round tile t (not a tunnel).
func _open(t: Vector2i) -> bool:
	var n := 0
	for j in range(-2, 3):
		for i in range(-2, 3):
			if map.walkable(t.x + i, t.y + j):
				n += 1
	return n >= 22


func _tick_embers(delta: float) -> void:
	var lit := false
	for e in embers.duplicate():
		if float(e["wait"]) > 0.0:
			e["wait"] = float(e["wait"]) - delta
			if e["node"] == null and float(e["wait"]) <= EMBER_FALL:
				e["node"] = _ember_node(e)
			if float(e["wait"]) <= 0.0:
				lit = true
				if e["node"] != null:
					e["node"].landed = true
			continue
		for i in players.size():
			var p = players[i]
			if is_instance_valid(p) and not p.is_down and p.global_position.distance_to(e["at"]) < EMBER_PICK:
				pick(e)
				lit = true
				break
	if lit:
		_lights()
	if embers.is_empty():
		_clear_lights()
		_end()


## An ember is picked up: everybody gets its Memory and an ember towards an Ember heart.
func pick(e: Dictionary) -> void:
	embers.erase(e)
	if e["node"] != null and is_instance_valid(e["node"]):
		e["node"].queue_free()
	var loot = game.loot if game != null else null
	if loot == null:
		return
	var said := ""
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		loot.give(i, "memory", EMBER_MEMORY, e["at"], 0.0)
		var purse = loot.purses[i]
		if int(purse.hearts) >= HEARTS_MOST:
			continue
		purse.embers = int(purse.embers) + 1
		if int(purse.embers) >= EMBERS_FOR_HEART:
			purse.embers = int(purse.embers) - EMBERS_FOR_HEART
			purse.hearts = int(purse.hearts) + 1
			if game.gear != null:
				game.gear.refresh(i)
			players[i].hp = minf(players[i].hp + HEART_HEALTH, players[i].max_hp)
			said = str(WORDS["heart"]) % roundi(HEART_HEALTH)
		elif said == "":
			said = str(WORDS["ember"]) % [int(purse.embers), EMBERS_FOR_HEART]
	if said != "":
		_say(said)
	Sfx.play(game, "pickup", -7.0, 1.3)


func _embers_out() -> void:
	for e in embers:
		if e["node"] != null and is_instance_valid(e["node"]):
			e["node"].going = true
	var any := embers.any(func(e): return float(e["wait"]) <= 0.0)
	embers = []
	_clear_lights()
	if any:
		_later = str(WORDS["out"])      # (after the night's own line at dawn)
		_later_in = AFTER_NIGHT
	_end()


## The embers that lie on the land light the ground round them in the dark (LandLight.extra).
func _lights() -> void:
	_clear_lights(false)
	for e in embers:
		if float(e["wait"]) <= 0.0:
			var at: Vector2 = (e["at"] as Vector2) / UNIT
			LandLight.extra.append({"x": at.x, "y": at.y - 2.0, "r": EMBER_LIGHT, "night": true, "fire": true, "strength": 0.8, "ember": true})
	if game != null and game.land != null and game.land.has_method("lights_changed"):
		game.land.lights_changed()


func _clear_lights(tell := true) -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not bool(l.get("ember", false)))
	if tell and game != null and is_instance_valid(game) and game.land != null and game.land.has_method("lights_changed"):
		game.land.lights_changed()


func _ember_node(e: Dictionary) -> Node2D:
	if world == null:
		return null
	var n := Ember.new()
	n.position = e["at"]
	n.drift = dice.randf_range(-40.0, 40.0)
	world.add_child(n)
	return n


## An ember: it drifts down from above with a short trail, then lies glowing, a little brighter now and then; at dawn
## it fades. A stand-in drawn in code (the kit's ember colours) until the Art builder draws one.
class Ember extends Node2D:
	var t := 0.0
	var landed := false
	var going := false
	var gone := 0.0
	var drift := 0.0

	func _ready() -> void:
		add_to_group("unlit")          # (its own glow is never dimmed by the dark)
		z_index = 1

	func _process(delta: float) -> void:
		t += delta
		if going:
			gone += delta
			if gone >= 1.2:
				queue_free()
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(UNIT, UNIT))     # (drawn in art pixels)
		var cols: Array = EMBER_COLS
		var fade := clampf(1.0 - gone / 1.2, 0.0, 1.0)
		if not landed:
			var k := clampf(t / EMBER_FALL, 0.0, 1.0)
			var up := (1.0 - k) * 120.0
			var at := Vector2(drift * 0.5 * (1.0 - k), -up - 3.0).round()
			for s in range(4, 0, -1):
				var back := at + Vector2(-drift * 0.01 * float(s), -float(s) * 3.0)
				draw_rect(Rect2(back.round(), Vector2(1, 2)), Color(cols[4 - mini(s, 3)], 0.85 - 0.18 * float(s)))
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), cols[3])
			draw_rect(Rect2(at, Vector2(1, 1)), cols[5])
			return
		var pulse := 0.5 + 0.5 * sin(t * 3.1)
		draw_rect(Rect2(-3, -3, 7, 3), Color(cols[0], 0.7 * fade))                  # (its shadow and ash under it)
		draw_rect(Rect2(-2, -4, 5, 3), Color(cols[1], fade))
		draw_rect(Rect2(-1, -5, 3, 3), Color(cols[2], fade))
		draw_rect(Rect2(-1, -4, 2, 1), Color(cols[3].lerp(cols[4], pulse), fade))
		draw_rect(Rect2(0, -4, 1, 1), Color(cols[4].lerp(cols[5], pulse), fade))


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
