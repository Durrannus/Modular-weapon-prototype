extends "res://scripts/highlands/place.gd"
## The places of the Hound Den's maze: how each looks, and what there is to do in them besides the hunt (den_hunt.gd). Made
## by den.gd (`rooms`); where everything lies is den_things.gd's. Darren, 26 December: "it's meant to be like a wee maze
## kinda where there's different patches etc", "add in things to do etc so it doesn't just take 10 seconds to do".
##
## All of it Claude's (the README says so):
##   - THE THIN ICE: the pup's collar lies in the middle of a frozen pool. The ice cracks under whoever steps on it and
##     gives way BREAK seconds later, whether they are still there or not, so nobody comes back the way they went. Whoever
##     goes in is in the water to the waist, slow and hurt by the cold until they climb out (cold_water.gd: Darren, 29
##     December). It freezes over again. In a land made since 29 December it is a lake (den_things.gd `_lake`).
##   - THE SLEEPERS: two of the pack sleep deep among loose bones. They hear nothing but a bone crunching underfoot, or
##     somebody right beside them. There is always a way round the bones.
##   - THE PACKED SNOW: the pack's store is shut by it. A pickaxe goes through in SNOW_BLOWS blows, or Nib digs it out for
##     whoever he follows. In there lies the larder, all in one lump of ice, to be broken open.
##   - The adventurer's THREE THINGS (THINGS): the collar, a knife where the hounds sleep, and a last page under a
##     scratched wall. Whoever finds one, the squad has it; laid beside him in the camp they are worth a found part
##     (den.gd `lay_down`), once a world.
##   - Dried meat with the pup's name on its wrapping, a dead miner's purse, and what the store holds.
##
## EVERY PICTURE HERE IS A STAND-IN (art/den/, tools/new_art/make_den_rooms.py).

const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const Drops := preload("res://scripts/highlands/drops.gd")
const DenThings := preload("res://scripts/highlands/den_things.gd")
const DenFloor := preload("res://scripts/highlands/den_floor.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const ColdWater := preload("res://scripts/highlands/cold_water.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandDark := preload("res://scripts/highlands/land_dark.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

## The lab's.
static var BREAK := 0.75             # seconds from the first step on a piece of ice until it gives way ...
static var MEND := 9.0               # ... and until it has frozen over again
static var COLD := 8.0               # what falling in costs (health)
static var SNOW_BLOWS := 6           # quick blows of a pickaxe to dig the packed snow out

const THINGS := ["collar", "knife", "page"]
const REACH := 44.0
const CRUNCH := 10.0                 # how near the middle of a loose bone a foot has to come (world units)
const STRENGTH := {"hall": 0.95, "pool": 0.85, "grotto": 0.62, "lair": 0.62, "larder": 0.6, "nest": 0.66, "store": 0.75, "wall": 0.6, "camp": 0.6, "hole": 0.6}      # how bright each place's light is
const PRESENT := {"purse": 15, "meat": 4, "store": 12}      # coins
const LARDER := [["meat", 2], ["hide_large", 3], ["potion", 2], ["goat_horn", 1], ["hide_small", 3]]      # what lies about when it is broken open, with a weapon part

const SAYS := {
	"meat": "Dried meat. On the wrapping, by hand: \"for Nib\".",
	"collar": "A small collar, frozen in. NIB is cut into the leather.",
	"knife": "A good knife, dropped in a hurry.",
	"page": "The last page: \"She strikes and runs. Follow the blood. She has one bed.\"",
	"purse": "A miner's purse, grown over with moss.",
	"store": "The pack's larder. Somebody's pack froze in with the meat.",
	"marks": "Days cut into the rock. Eleven. Then a hound, and a small one.",
	"all": "That is all three of his things. He lies in the camp.",
	"ice": "The ice gives way!",
	"snow": "Packed snow. A pickaxe would go through it.",
	"nib": "Nib digs the snow away.",
}

var den                              # den.gd
var plan := {}
var floors := {}                     # place -> its den_floor.gd
var ice_floor
var ice := {}                        # tile -> seconds since it was first stepped on (0: whole)
var cold := ColdWater.new()          # whoever fell in
var holes := {}                      # the lake's open water: tiles of `ice` that never freeze over
var _ice_at := {}                    # tile -> the two nodes that draw it (_make_ice)
var loose := {}                      # tile -> {at, node, broken}
var found := {}                      # what was picked up: the three things, "meat", "purse", "store"
var given := false                   # his three things lie beside him
var snow_hits := 0.0
var snow_open := false
var _snow := {}                      # tile -> its node
var _spill: Array = []               # the snow lying round its foot (it stays)
var _shapes: Array = []
var _shook := -9.0
var clock := 0.0
var _larder: Piece                   # the pack's larder, a lump of ice (null: this land has no store)
var _larder_body: CollisionShape2D
var _marks := {}                     # thing -> its node
var _warned := false


func setup(plan_: Dictionary) -> void:
	plan = plan_
	book = Art.json("den/rooms.json").duplicate(true)
	sheet = Art.texture("den/rooms.png")
	body = StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	add_child(body)
	for t in plan["ice"]:
		ice[t] = 0.0
	for t in plan["holes"]:
		holes[t] = true
		ice[t] = float(BREAK) + 0.01
		_block(t)                        # (the hounds go round it)
	cold.setup(self)
	_make_floors()
	_make_ice()
	_make_light()
	_make_props()
	_make_bones()
	_make_things()
	_make_snow()


## A piece of this place's own sheet, or of the Den's older one.
func _put(n: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	if (book.get("pieces", {}) as Dictionary).has(name):
		super._put(n, name, at, tint)
	else:
		den.put(n, name, at, tint)


func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


func _tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func _on_floor(t: Vector2i) -> bool:
	return map.kind(t.x, t.y) == LandMap.FLOOR


# --- How it looks ----------------------------------------------------------------------------------------------------

func _make_floors() -> void:
	for name: String in plan["rooms"]:
		var tiles: Array = plan["rooms"][name]
		var great: bool = name == "pool" and tiles.size() >= DenThings.GREAT
		floors[name] = _floor("den/floor_%s.png" % (name + "_great" if great else name), tiles, DenThings.middle(tiles))
	if not ice.is_empty():
		ice_floor = _floor("den/floor_ice%s.png" % ("_great" if ice.size() >= 60 else ""), ice.keys(), DenThings.middle(ice.keys()), true)


func _floor(picture: String, tiles: Array, mid: Vector2, own := false):
	var f := DenFloor.new()
	f.moor = func(t: Vector2i): return map.walkable(t.x, t.y) and not _on_floor(t)
	f.setup(picture, tiles, mid, _on_floor, own)
	world.add_child(f)
	f.add_to_group("unlit")              # (it is lit corner by corner: den_floor.gd)
	return f


## Each place has a soft light of its own; the tunnels between are dark. (The game's own lights, not the land's: they
## bring out the floor's colours and do not lay a lantern's glow over them.)
func _make_light() -> void:
	for l: Dictionary in LandDark.den_lamps(plan):      # (only what is seen to burn or glow: version 173)
		LandLight.extra.append({"x": l["x"], "y": l["y"], "r": l["r"], "strength": STRENGTH[l["place"]], "fire": bool(l.get("fire", false)), "den": true})
	if plan["rooms"].has("hall"):
		var n := _stand(DenThings.middle(plan["rooms"]["hall"]) * TILE + Vector2(0, 30), func(p): _put(p, "beam", Vector2(0, SORT_BIAS)), true)
		n.z_index = 20                   # (daylight, over whoever stands in it)


func _make_props() -> void:
	for row: Array in plan["props"]:
		var t: Vector2i = row[0]
		var name := str(row[1])
		if row.size() > 2:
			_grow(t, "%s_%d" % [name, posmod(t.x + t.y * 2, 3)], row[2])
			continue
		var foot := (Vector2(t) + Vector2(0.5, 0.6)) * TILE
		var n := _stand(foot, func(p): _put(p, name, Vector2(0, SORT_BIAS)))
		n.scale.x = -1.0 if posmod(t.x, 2) == 0 else 1.0
		if name == "embers":
			continue
		var w: float = clampf(float(book["pieces"][name]["box"][2]) * PX - 16.0, 14.0, 34.0) if book["pieces"].has(name) else (34.0 if name == "ribs" else 18.0)
		_solid(foot - Vector2(w * 0.5, 14), Vector2(w, 13))
		_block(t)
	for row: Array in plan["signs"]:
		var t: Vector2i = row[0]
		var k := posmod(t.x * 3 + t.y, 3)
		if row[1] == "claw":
			_lay((Vector2(t) + Vector2(0.5, -0.4)) * TILE, func(p): _put(p, "claw_%d" % k, Vector2.ZERO), -8)
		else:
			_lay((Vector2(t) + Vector2(0.35, 0.45)) * TILE, func(p): _put(p, "tuft_%d" % k, Vector2.ZERO), -8)
	if not plan["marks"].is_empty():
		var n: int = plan["marks"][1]
		var at := (Vector2(plan["marks"][0]) + Vector2(float(n) * 0.5, -0.38)) * TILE
		var node := _stand(at, func(p): _put(p, "scratches" if n > 2 else "scratches_few", Vector2(0, SORT_BIAS)))
		node.z_index = 0
		_use(at + Vector2(0, 34), 40.0, 30.0, "Look at the scratches", func(_i): return found.has("page"), func(_i): den.tell(SAYS["marks"]))


## Something small out of the foot of a wall (`side`: where the rock is). Caps glow, and light the floor round them.
func _grow(t: Vector2i, name: String, side: Vector2i) -> void:
	var foot := (Vector2(t) + Vector2(0.5 + 0.26 * float(side.x), 0.42 if side.y < 0 else 0.7)) * TILE
	var caps := name.begins_with("caps")
	if caps:
		_lay(foot + Vector2(0, -2), func(p): _put(p, "glow", Vector2.ZERO), -8, true)
	var n := _stand(foot, func(p): _put(p, name, Vector2(0, SORT_BIAS)), caps)
	n.scale.x = -1.0 if side.x > 0 or (side.x == 0 and posmod(t.x, 2) == 0) else 1.0      # (nothing solid: whoever walked close by the wall hung on it)


## Is this tile one of theirs (nothing is built there)?
func holds(t: Vector2i) -> bool:
	return ice.has(t) or loose.has(t) or _snow.has(t) or (plan["things"] as Dictionary).values().has(t) or (plan["props"] as Array).any(func(row): return row[0] == t)


# --- The sleepers' loose bones ----------------------------------------------------------------------------------------

func _make_bones() -> void:
	for t: Vector2i in plan["loose"]:
		loose[t] = []
		var many := 1 + int(DenPlan._hash(t, 51) * 2.99)
		for j in many:
			var k := int(DenPlan._hash(t, 52 + j) * 5.99)
			var at := (Vector2(t) + Vector2(0.2 + 0.6 * DenPlan._hash(t, 56 + j), (float(j) + 0.2 + 0.6 * DenPlan._hash(t, 60 + j)) / float(many))) * TILE
			var b := {"at": at, "broken": false}
			b["node"] = _lay(at, func(p): _put(p, "broken_%d" % (k % 3) if b["broken"] else "loose_%d" % k, Vector2.ZERO), -8)
			b["node"].scale.x = -1.0 if DenPlan._hash(t, 64 + j) < 0.5 else 1.0
			loose[t].append(b)


## A bone under anybody's foot breaks, and the two sleeping there wake.
func _tick_bones() -> void:
	for p in players:
		if not is_instance_valid(p) or p.velocity.length() < 20.0:
			continue
		var feet: Vector2 = p.global_position + Vector2(0, SORT_BIAS)
		for b: Dictionary in loose.get(_tile(feet), []):
			if b["broken"] or feet.distance_to(b["at"]) > CRUNCH:
				continue
			b["broken"] = true
			b["node"].queue_redraw()
			Sfx.play(game, "hit", -5.0, 0.55)
			Sfx.play(game, "click", -6.0, 0.5)
			den.wake_sleepers()


# --- The thin ice -----------------------------------------------------------------------------------------------------

## Each piece of ice has two drawings, its cracks or its hole's edge and the hole's water: every edge lies under all the
## water, so holes side by side are one hole. (Each a little off its tile's middle, for the same reason.)
func _make_ice() -> void:
	for water in [false, true]:
		for t: Vector2i in ice:
			var k := int(DenPlan._hash(t, 70) * 2.99)
			var off := Vector2(DenPlan._hash(t, 71) - 0.5, DenPlan._hash(t, 72) - 0.5) * Vector2(15, 11)
			var n := _lay(_middle(t) + off, func(p):
				if float(ice[t]) >= BREAK:
					_put(p, ("hole_%d" if water else "rim_%d") % k, Vector2.ZERO)
				elif float(ice[t]) > 0.0 and not water:
					_put(p, "crack_2" if float(ice[t]) >= BREAK * 0.45 else "crack_1", Vector2.ZERO), -7 if water else -8)
			n.scale.x = -1.0 if DenPlan._hash(t, 73) < 0.5 else 1.0
			_ice_at[t] = _ice_at.get(t, []) + [n]
		# (Open water is one pool: a piece more between each two tiles of it.)
		for t: Vector2i in holes:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				if holes.has(t + d):
					var k := int(DenPlan._hash(t + d, 74) * 2.99)
					_lay((_middle(t) + _middle(t + d)) * 0.5, func(p): _put(p, ("hole_%d" if water else "rim_%d") % k, Vector2.ZERO), -7 if water else -8)


func _show_ice(t: Vector2i) -> void:
	for n in _ice_at[t]:
		n.queue_redraw()


func _tick_ice(delta: float) -> void:
	for t in ice:
		var was: float = ice[t]
		if was <= 0.0 or holes.has(t):
			continue
		var now := was + delta
		if now >= BREAK + MEND and cold.near(t):
			now = float(BREAK) + float(MEND) - 0.5      # (it does not close over whoever is in it)
		ice[t] = now if now < BREAK + MEND else 0.0
		if (was < BREAK) != (now < BREAK) or (was < BREAK * 0.45) != (now < BREAK * 0.45) or float(ice[t]) == 0.0:
			_show_ice(t)
			if was < BREAK and now >= BREAK:
				Sounds.say(game, "acid_splash", 0.7, -4.0, _middle(t))
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var t := _tile(p.global_position + Vector2(0, SORT_BIAS))
		if ice.has(t) and float(ice[t]) <= 0.0:
			ice[t] = float(BREAK) * 0.4 if cold.is_in(i) else 0.001      # (what somebody climbs out on is cracked already)
			_show_ice(t)
			Sfx.play(game, "click", -7.0, 1.5)
		cold.tick(i, p, ice.has(t) and float(ice[t]) >= BREAK, delta)


# --- What there is to find ----------------------------------------------------------------------------------------------

func at_of(thing: String) -> Vector2:
	return _middle(plan["things"][thing]) + Vector2(0, 4)


func _make_things() -> void:
	for thing: String in ["meat", "collar", "knife", "page", "purse"]:
		if not plan["things"].has(thing):
			continue
		var at := at_of(thing)
		_marks[thing] = _lay(at, func(p):
			_oval(p, Vector2(0, 5), Vector2(8, 3))
			_put(p, thing, Vector2.ZERO), -7)
		var words: String = {"meat": "Take the wrapped meat", "collar": "Take the collar", "knife": "Take the knife", "page": "Take the page", "purse": "Take the purse"}[thing]
		var it := _use(at, REACH, 24.0, words, func(_i): return not found.has(thing), func(i): take(thing, i))
		it["lift_for"] = func(i): return Drops.clear_of(at, 24.0, players[i])           # (never over whoever stands on the ice)
	_make_larder()


func take(thing: String, i: int) -> void:
	if found.has(thing) or i < 0 or i >= players.size():
		return
	found[thing] = true
	_show_things()
	var at := at_of(thing)
	Sounds.play(game, "pick_up", "pickup", -8.0, 1.0)
	if thing == "meat":
		game.loot.give(i, "meat", 1, at)
	if PRESENT.has(thing):
		game.loot.give(i, "coins", int(PRESENT[thing]), at)
	den.tell(SAYS["all"] if thing in THINGS and has_all() else SAYS[thing])
	den.save()


## Everything of the adventurer's this land has is found.
func has_all() -> bool:
	return THINGS.all(func(t): return found.has(t))


func _show_things() -> void:
	for thing in _marks:
		_marks[thing].visible = not found.has(thing)
	if _larder != null:
		_larder.queue_redraw()
		if found.has("store") and not _larder_body.disabled:
			_larder_body.set_deferred("disabled", true)
			if _foes() != null:
				_foes().nav.unblock(plan["things"]["snow"])
	den.show_remains()


## The pack's larder: everything the pack dragged in here, frozen into one lump (Darren, 29 December: "nothing showed but
## I could take a frozen larder or something"). Broken open it all spills out on the floor, a good weapon part in it.
func _make_larder() -> void:
	if not plan["things"].has("snow") or not plan["rooms"].has("store"):
		return
	var t: Vector2i = plan["things"]["snow"]
	var foot := (Vector2(t) + Vector2(0.5, 0.62)) * TILE
	_larder = _stand(foot, func(p):
		_oval(p, Vector2(0, SORT_BIAS - 1.0), Vector2(26, 6))
		_put(p, "larder_open" if found.has("store") else "larder", Vector2(0, SORT_BIAS)))
	_larder_body = _solid(foot - Vector2(26, 15), Vector2(52, 15))
	_block(t)
	_use(foot + Vector2(0, 12), REACH, 66.0, "Break the ice open", func(_i): return snow_open and not found.has("store"), func(i): _take_store(i))


func _take_store(_i: int) -> void:
	if found.has("store"):
		return
	found["store"] = true
	_show_things()
	var at := _middle(plan["things"]["snow"]) + Vector2(0, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the pack's larder"])
	game.loot.drop_part(LootPlan.roll_part("hidden", [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()]), at + Vector2(0, 14), at)
	for k in LARDER.size():
		var way := Vector2.from_angle(PI * (0.08 + 0.84 * float(k) / float(LARDER.size() - 1)))
		game.loot.drops.drop(str(LARDER[k][0]), int(LARDER[k][1]), at + way * Vector2(52, 34), true, at)
	var who: int = game.loot.nearest(at)
	if who >= 0:
		game.loot.give(who, "coins", int(PRESENT["store"]), at)
	for d: Vector2 in [Vector2(-18, -18), Vector2(0, -26), Vector2(18, -18)]:
		_puff(at + d)
	Sfx.play(game, "slam", -6.0, 1.5)
	Sfx.play(game, "gate", -10.0, 1.6)
	den.tell(SAYS["store"])
	den.save()


# --- The packed snow ----------------------------------------------------------------------------------------------------

func _make_snow() -> void:
	for t: Vector2i in plan["snow"]:
		var k := posmod(t.x * 3 + t.y, 3)
		_spill.append(_lay(_middle(t) + Vector2(0, 6), func(p): _put(p, "spill", Vector2.ZERO), -8))
		_snow[t] = _stand((Vector2(t) + Vector2(0.5, 0.98)) * TILE, func(p):
			var shake := sin((clock - _shook) * 60.0) * 1.6 * clampf(1.0 - (clock - _shook) * 5.0, 0.0, 1.0)
			_put(p, "pack_%d" % k, Vector2(shake, SORT_BIAS)))
		_snow[t].scale.x = -1.0 if posmod(t.y, 2) == 0 else 1.0
		_shapes.append(_solid(Vector2(t) * TILE, Vector2(TILE, TILE)))
		_block(t)
		if game != null and "tools" in game and game.tools != null:
			game.tools.extras.append({"box": Rect2(Vector2(t) * TILE, Vector2(TILE, TILE)), "tool": "pickaxe", "can": func(): return not snow_open,
				"blows": func(): return int(SNOW_BLOWS), "strike": func(_i, _at, worth := 1.0): strike_snow(worth)})


func strike_snow(worth: float) -> void:
	if snow_open:
		return
	snow_hits = minf(snow_hits + worth, float(int(SNOW_BLOWS)))
	_shook = clock
	Sfx.play(game, "thud", -8.0, 1.5)
	if snow_hits >= float(int(SNOW_BLOWS)) - 0.001:
		open_snow()


func open_snow(quietly := false) -> void:
	if snow_open:
		return
	snow_open = true
	for t in _snow:
		_snow[t].visible = false
		if _foes() != null:
			_foes().nav.unblock(t)
	for s: CollisionShape2D in _shapes:
		s.set_deferred("disabled", true)
	if quietly:
		return
	Sfx.play(game, "slam", -8.0, 1.3)
	for t in _snow:
		_puff(_middle(t))
	if not plan["rooms"].has("store"):
		var who: int = game.loot.nearest(_middle(plan["things"]["snow"]))
		if who >= 0:
			_take_store(who)
	den.save()


func _puff(at: Vector2) -> void:
	var born := clock
	var n := _stand(at + Vector2(0, 18), func(p):
		var t := (clock - born) / 0.6
		for k in 14:
			var a := float(k) * 2.4
			var r := (10.0 + float(k % 5) * 5.0) * sqrt(t)
			var s := maxf(5.0 - float(k % 3) - t * 4.0, 0.8)
			p.draw_rect(Rect2((Vector2(cos(a) * r, SORT_BIAS - 12.0 + sin(a) * r * 0.6 - t * 14.0)).snapped(Vector2(PX, PX)), Vector2(s, s)), Color(0.9, 0.94, 0.98, 1.0 - t)))
	_puffs.append([n, born])


var _puffs: Array = []

func _tick_snow() -> void:
	if not snow_open and clock - _shook < 0.25:
		for t in _snow:
			_snow[t].queue_redraw()
	for row in _puffs.duplicate():
		row[0].queue_redraw()
		if clock - float(row[1]) >= 0.6:
			row[0].queue_free()
			_puffs.erase(row)
	if snow_open or _warned or _snow.is_empty():
		return
	for p in players:
		if is_instance_valid(p) and _near_snow(p.global_position) < 2.2 * TILE:
			_warned = true
			den.tell(SAYS["snow"])
			return


func _near_snow(at: Vector2) -> float:
	var best := INF
	for t in _snow:
		best = minf(best, at.distance_to(_middle(t)))
	return best


## Where Nib would stand to dig the snow out: the free tile beside it nearest him, or INF (nib.gd).
func snow_front(at: Vector2) -> Vector2:
	var out := Vector2.INF
	if snow_open or _foes() == null:
		return out
	for t: Vector2i in _snow:
		for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var n := t + d
			if _foes().nav.is_free(n) and _foes().nav.joined(_tile(at), n) and (out == Vector2.INF or at.distance_to(_middle(n)) < at.distance_to(out)):
				out = _middle(n)
	return out


## Which way the snow lies from there.
func snow_way(at: Vector2) -> Vector2:
	var best := Vector2.DOWN * 9999.0
	for t in _snow:
		if at.distance_to(_middle(t)) < best.length():
			best = _middle(t) - at
	return best.normalized()


# --- Each tick, and the save ------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	clock += delta
	_tick_ice(delta)
	_tick_bones()
	_tick_snow()


func _process(_delta: float) -> void:
	if game == null or not ("land" in game) or game.land == null or game.rig == null:
		return
	var view: Rect2 = game.rig.view_rect().grow(64.0)
	for f in floors.values() + ([ice_floor] if ice_floor != null else []):
		if f.land == null:
			f.land = game.land
		f.look(view.intersects(Rect2(f.box.position * 32, f.box.size * 32)))


func data() -> Dictionary:
	return {"found": found.keys(), "given": given, "snow": snow_open}


func set_data(d) -> void:
	if not (d is Dictionary):
		return
	for thing in d["found"] if d.get("found") is Array else []:
		found[str(thing)] = true
	given = d.get("given") is bool and bool(d["given"])
	if d.get("snow") is bool and bool(d["snow"]):
		open_snow(true)
	_show_things()


## Online: what must be the same on both computers (asked by den.gd).
func net_state() -> Array:
	var worn := 0.0
	for t in ice:
		worn += float(ice[t])
	return [found.keys(), given, snow_open, snow_hits, worn, cold.net_state(), loose.values().map(func(row): return row.filter(func(b): return b["broken"]).size())]
