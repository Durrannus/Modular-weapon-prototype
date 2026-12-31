extends RefCounted
## WHAT STANDS IN THE GROTTOS behind the cracks in the rock (cracks.gd finds and opens them): the four kinds, each laid by
## the grotto's own dice, so it is the same every time the world is opened. `c` is cracks.gd, `s` one of its Spots.
##
## EVERY PICTURE HERE IS A STAND-IN (art/fill/, tools/new_art/make_fill.py). Every number and word is Claude's.

const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Bat := preload("res://scripts/foes/bat.gd")
const Sim := preload("res://scripts/sim.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

const TILE := 32.0
const PX := Art.NEW_PX
const SORT_BIAS := 14.0
const FLOOR_Z := -8                  # lying on its floor

static var BATS_MIN := 4
static var BATS_MAX := 6
static var ICE_BLOWS := 5            # quick blows of a pickaxe to chip out what is frozen in
const BAT_KEY := -210000             # their group's place among the land's (the scenes' begin at -200000)
const LOST := [["coins", 12], ["potion", 1]]                   # beside the bats
const FROZEN := [[["tin_ore", 5]], [["potion", 2]], [["copper_ore", 3]]]      # one of these is in the ice


static func furnish(c, s) -> void:
	match s.plan["kind"]:
		"crystal":
			_crystals(c, s)
		"bats":
			_bats(c, s)
		"cache":
			_cache(c, s)
		"frozen":
			_ice(c, s)


## It has just been broken into.
static func found(c, s) -> void:
	match s.plan["kind"]:
		"bats":
			_wake(c, s)
		"cache":
			for k in c.players.size():
				c.game.loot.give(k, "memory", int(c.MEMORY), CracksPlan.middle(s.plan) * TILE, 0.4)


## A tile of the back wall `n` from the middle, or of the sides.
static func _back(s) -> Array:
	var back: Array = s.room.filter(func(t): return not (t + Vector2i.UP in s.room))
	back.sort_custom(func(a, b): return a.x < b.x)
	return back


static func _mirrored(rng: RandomNumberGenerator) -> float:
	return -1.0 if rng.randf() < 0.5 else 1.0


## Piece `name` standing at `foot`, turned round if `way` is -1; `solid`: it stops you, half as wide as this.
static func _thing(c, name: String, foot: Vector2, way := 1.0, solid := 0.0, unlit := false):
	var n = c._stand(foot, func(p) -> void:
		p.draw_set_transform(Vector2(0, SORT_BIAS), 0.0, Vector2(way, 1.0))
		c._put(p, name, Vector2.ZERO), unlit)
	if solid > 0.0:
		c._solid(foot + Vector2(-solid, -9), Vector2(solid * 2.0, 10))
		c._block(Vector2i((foot / TILE).floor()))
	return n


## A soft light on the ground and on what stands there.
static func _shine(c, s, at: Vector2, halo: String, r: float, strong: float, warm: bool) -> void:
	var off: float = float(s.lights.size()) * 1.7
	s.glows.append(c._lay(at, func(p) -> void: c._put(p, halo, Vector2.ZERO, Color(1, 1, 1, 0.8 + 0.2 * sin(c.clock * 1.1 + off))), FLOOR_Z + 1, true))
	s.lights.append([at, r, strong, warm])


# --- The crystals -----------------------------------------------------------------------------------------------------

## Two or three clumps, no two alike: a great one with its young at its foot, somewhere along the back; a lesser one in a
## corner; sometimes a few by a side wall. Each is its own light.
static func _crystals(c, s) -> void:
	var rng: RandomNumberGenerator = c._dice(s)
	var back := _back(s)
	var left := rng.randf() < 0.5
	var row: Array = back if left else back.duplicate()
	if not left:
		row.reverse()
	var great: Vector2i = row[1 if row.size() < 6 else 1 + rng.randi() % 2]
	_clump(c, s, great, rng, "crystals_0", [["crystals_1", 25.0, 8.0], ["crystals_3", -21.0, 13.0], ["crystals_3", 9.0, 19.0]], 74.0)
	var far: Vector2i = row[-1]
	_clump(c, s, far, rng, "crystals_1", [["crystals_2", 21.0 if far.x < great.x else -21.0, 11.0]], 56.0)
	if s.plan["tall"] >= 5 or rng.randf() < 0.5:
		var side: Array = s.room.filter(func(t): return t.y == back[0].y + 3 and not (t + (Vector2i.LEFT if left else Vector2i.RIGHT) in s.room))
		if not side.is_empty():
			_clump(c, s, side[0], rng, "crystals_2", [], 40.0)


static func _clump(c, s, t: Vector2i, rng: RandomNumberGenerator, name: String, young: Array, r: float) -> void:
	var foot := (Vector2(t) + Vector2(rng.randf_range(0.4, 0.6), rng.randf_range(0.5, 0.62))) * TILE
	var way := _mirrored(rng)
	_thing(c, name, foot, way, 15.0 if name != "crystals_2" else 9.0, true)
	for y in young:
		var at := foot + Vector2(y[1] * way + rng.randf_range(-3, 3), y[2] + rng.randf_range(-2, 2))
		if Vector2i((at / TILE).floor()) in s.room:
			_thing(c, y[0], at, _mirrored(rng), 0.0, true)
	c._lay(foot + Vector2(rng.randf_range(10, 22) * -way, rng.randf_range(12, 20)), func(p) -> void: c._put(p, "shards_%d" % posmod(t.x, 2), Vector2.ZERO), FLOOR_Z)
	_shine(c, s, foot + Vector2(0, -6), "halo", r, 0.9, true)


# --- The bats ---------------------------------------------------------------------------------------------------------

static func _bats(c, s) -> void:
	var rng: RandomNumberGenerator = c._dice(s)
	var mid := CracksPlan.middle(s.plan) * TILE
	c._lay(mid + Vector2(rng.randf_range(-12, 12), -8), func(p) -> void: c._put(p, "droppings", Vector2.ZERO), FLOOR_Z)
	_caps(c, s, rng, 2)
	var t: Vector2i = _back(s)[0 if rng.randf() < 0.5 else -1]
	_lost(c, s, (Vector2(t) + Vector2(0.5, 0.75)) * TILE)


## What somebody lost here: a pack, searched once.
static func _lost(c, s, foot: Vector2) -> void:
	var n = _thing(c, "pack", foot)
	n.draws = func(p) -> void:
		c._oval(p, Vector2(0, SORT_BIAS - 1.0), Vector2(15, 4))
		c._put(p, "pack_open" if s.taken else "pack", Vector2(0, SORT_BIAS))
	c._use(foot, 44.0, 34.0, "Search the pack", func(_i): return not s.taken, func(i) -> void:
		s.taken = true
		n.queue_redraw()
		for f in LOST:
			c.game.loot.give(i, f[0], f[1], foot, 0.0, true)
		c._save())


## Little pale mushrooms at the foot of the walls, and what light there is.
static func _caps(c, s, rng: RandomNumberGenerator, many: int) -> void:
	var edge: Array = s.room.filter(func(t): return not (t + Vector2i.LEFT in s.room) or not (t + Vector2i.RIGHT in s.room))
	for k in many:
		var t: Vector2i = edge.pop_at(rng.randi() % edge.size())
		var foot := (Vector2(t) + Vector2(0.32 if not (t + Vector2i.LEFT in s.room) else 0.68, rng.randf_range(0.5, 0.8))) * TILE
		_thing(c, "caps_%d" % (k % 2), foot, _mirrored(rng), 0.0, true)
		_shine(c, s, foot + Vector2(0, -4), "cap_halo", 62.0, 0.8, false)
		edge = edge.filter(func(u): return absi(u.x - t.x) + absi(u.y - t.y) > 2)


## They hang asleep on the back wall as the rock gives way, and drop off it one after another.
static func _wake(c, s) -> void:
	if c._foes() == null or not c._foes().on:
		return
	var back := _back(s)
	for k in floori(Sim.between(float(BATS_MIN), float(BATS_MAX) + 0.999)):
		var t: Vector2i = back[(k * 2 + 1) % back.size()]
		var at := (Vector2(t) + Vector2(0.28 + 0.44 * float(k % 2) + Sim.between(-0.1, 0.1), 0.02)) * TILE
		var up := -34.0 - Sim.between(0.0, 12.0)
		s.waking.append({"in": 0.9 + 0.22 * float(k), "at": at, "node": c._stand(at, func(p) -> void: c._put(p, "hung_%d" % (k % 2), Vector2(0, SORT_BIAS + up)))})


## Those still to wake (cracks.gd's tick). They are after whoever is nearest, leave nothing, and those left alone fly off.
static func rouse(c, s, delta: float) -> void:
	var foes = c._foes()
	for w in s.waking.duplicate():
		w["in"] -= delta
		if w["in"] > 0.0:
			continue
		s.waking.erase(w)
		w["node"].queue_free()
		var id: int = BAT_KEY - c.spots.find(s)
		if not foes.packs.has(id):
			var pack := Pack.new()
			pack.id = id
			pack.plan = {"what": "bats", "members": [], "home": CracksPlan.middle(s.plan), "r": 3.0}
			pack.nav = foes.nav
			pack.home = CracksPlan.middle(s.plan) * TILE
			pack.reach = 200.0
			foes.packs[id] = pack
		var b = Bat.new()
		b.roost = true
		b.pack = foes.packs[id]
		b.summoned = true                # (nothing to pick up, and nobody waits for it to come back)
		b.home = foes.packs[id].home
		b.position = w["at"] + Vector2(0, 6)
		c.world.add_child(b)
		foes.packs[id].members.append(b)
		foes.packs[id].wake()
		if s.waking.size() % 2 == 0:
			Sfx.play(c.game, "bow", -14.0, 1.9)      # (a rush of small wings)


# --- The keepers' cache -----------------------------------------------------------------------------------------------

## Their chest stands in the middle of the back (loot.gd), between boxes and jars.
static func _cache(c, s) -> void:
	var rng: RandomNumberGenerator = c._dice(s)
	var back := _back(s)
	var way := _mirrored(rng)
	var mid: Vector2 = (Vector2(CracksPlan.corner(s.plan)) + Vector2(float(int(s.plan["wide"]) / 2) + 0.5, 0.8)) * TILE
	_thing(c, "crate", mid + Vector2(39.0 * way, -3), 1.0, 12.0)
	_thing(c, "crate", mid + Vector2(58.0 * way, 9), 1.0, 12.0)
	_thing(c, "jars", mid + Vector2(-42.0 * way, -1), way, 12.0)
	_caps(c, s, rng, 2)
	if c.game.loot != null:
		c.game.loot.uncover()
	c._lay((Vector2(back[0]) + Vector2(float(back.size()) * 0.5, 1.4)) * TILE, func(p) -> void: c._put(p, "cap_halo", Vector2.ZERO, Color(1, 1, 1, 0.5)), FLOOR_Z + 1, true)


# --- The ice ----------------------------------------------------------------------------------------------------------

static func _ice(c, s) -> void:
	var rng: RandomNumberGenerator = c._dice(s)
	var back := _back(s)
	var mid := CracksPlan.middle(s.plan) * TILE
	c._lay(mid + Vector2(rng.randf_range(-10, 10), -14), func(p) -> void: c._put(p, "ice_floor", Vector2.ZERO), FLOOR_Z)
	var n := 0
	for at in [0.75, float(back.size()) - 0.8] + ([float(back.size()) * 0.5 - 0.35] if back.size() > 5 else []):
		var t: Vector2i = back[clampi(int(at), 0, back.size() - 1)]
		_thing(c, "ice_fall_%d" % (n % 2), (Vector2(float(back[0].x) + at, float(t.y) + 0.16)) * TILE, _mirrored(rng))
		n += 1
	_shine(c, s, mid + Vector2(0, -14), "cold_halo", 80.0, 0.75, false)
	var foot := (Vector2(back[back.size() / 2]) + Vector2(0.5, 1.25)) * TILE
	_block_of_ice(c, s, foot, FROZEN[rng.randi() % (3 if c.map.copper_at(back[0].x, back[0].y) else 2)])


## The hump with something in it: a pickaxe chips it down, and what was in it is whoever's struck the last of it.
static func _block_of_ice(c, s, foot: Vector2, holds: Array) -> void:
	if s.taken:
		return
	var shape = c._solid(foot + Vector2(-13, -10), Vector2(26, 11))
	var n = c._stand(foot, func(p) -> void:
		var jolt := sin((c.clock - s.shook) * 60.0) * 1.6 * clampf(1.0 - (c.clock - s.shook) * 5.0, 0.0, 1.0)
		c._oval(p, Vector2(0, SORT_BIAS - 2.0), Vector2(16, 5), Color(0.10, 0.16, 0.28, 0.30))
		c._put(p, "ice_block_%d" % clampi(int(3.0 * s.hits / float(ICE_BLOWS)), 0, 2), Vector2(jolt, SORT_BIAS)))
	s.glows.append(n)
	c._block(Vector2i((foot / TILE).floor()))
	if c.game.tools == null:
		return
	c.game.tools.extras.append({"box": Rect2(foot + Vector2(-16, -26), Vector2(32, 30)), "tool": "pickaxe", "can": func(): return not s.taken,
		"blows": func(): return int(ICE_BLOWS), "strike": func(i, _at, worth := 1.0) -> void:
			s.hits = minf(s.hits + worth, float(ICE_BLOWS))
			s.shook = c.clock
			Sfx.play(c.game, "click", -6.0, 1.4)
			if s.hits < float(ICE_BLOWS) - 0.001:
				return
			s.taken = true
			n.visible = false
			shape.set_deferred("disabled", true)
			c._foes().nav.unblock(Vector2i((foot / TILE).floor()))
			for f in holds:
				c.game.loot.give(i, f[0], f[1], foot, 0.0, true)
			Sfx.play(c.game, "slam", -14.0, 1.8)
			c._save()})
