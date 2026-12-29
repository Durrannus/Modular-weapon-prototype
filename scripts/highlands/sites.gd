extends "res://scripts/highlands/place.gd"
## THE MOOR'S SMALL SITES (the Game Bible, Highlands doc, "Life on the moor", 7 December): the shepherd's bothy, the
## woodcutter's shelter, the broken cart and the hunter's hide, "two or three of each per world, only where they make
## sense; nothing is just decoration: there is always something to take". Where they lie is sites_plan.gd's.
##
##   - THE BOTHY is a one-room stone hut with a turf roof that you walk into: its roof and front wall fade while somebody
##     is inside, and half way while somebody is hidden behind it. In it, a small chest: coins, ore or a potion.
##   - THE WOODCUTTER'S SHELTER is a lean-to with chopped logs to take and an axe standing in a stump: a tin axe, for
##     whoever still carries the plain one.
##   - THE BROKEN CART is a trader's, on its side by a track: his spilled coins, and a crate.
##   - THE HUNTER'S HIDE has two goat hides on its drying frame and a wattle pen with one goat in it: "three hides
##     towards Pip's rug".
##
## Claude's choices: what exactly each holds (GIVES, by dice of the world's own), that each thing is taken once a world by
## whoever takes it (as everything lying on the land: one lot for the squad), that the axe is there only for a plain axe's
## owner, and the pen's gate. Enemies do not go into the bothy.
##
## The world's save keeps where they lie and what was taken ("sites"). EVERY PICTURE HERE IS A STAND-IN (art/sites/,
## tools/new_art/make_sites.py).

const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Goat := preload("res://scripts/foes/goat.gd")

const REACH := 44.0
const COIN_REACH := 30.0             # the spilled coins are picked up by walking over them
const LOGS := 9                      # wood: three trees' worth
const HIDES := 2
const FADE := 5.0                    # how fast the bothy's roof goes and comes back (shares a second)
const BEHIND := 0.55                 # how much of it is left while somebody is hidden behind it
## What a bothy's chest and a cart's crate can hold: one of these, by the world's own dice.
const GIVES := {
	"chest": [["coins", 18], ["tin_ore", 8], ["potion", 1]],
	"crate": [["water_bottle", 2], ["tin_bar", 3], ["hide_small", 3], ["potion", 1]],
}
const COINS := 12
## Where each thing stands, in the pictures' pixels from the site's own foot (x turned over where the site is mirrored).
const AT := {
	# (Whoever takes something stands before it, and the ground kept clear ends 50 of these pixels below the foot: nothing
	# to take stands lower than the foot itself. Until version 151 the stump stood in front of the logs, the rack behind
	# the tent, where nobody could get at it from the front, and the pen's gate close to the rock: the test bot.)
	"shelter": {"shelter": Vector2(-34, 0), "logs": Vector2(70, 0), "stump": Vector2(-134, 0)},
	"cart": {"cart": Vector2(0, 0), "cart_wheel": Vector2(-88, 12), "crate": Vector2(82, 14), "coins": Vector2(34, 26)},
	"hide": {"hide": Vector2(-72, -64), "rack": Vector2(-120, 0), "pen": Vector2(0, 0)},
}

## One of them.
class Site:
	var n := 0                       # its number in the plan (what the save's words begin with)
	var kind := ""
	var tile := Vector2i.ZERO
	var flip := false
	var foot := Vector2.ZERO         # world units
	var nodes := {}                  # what stands there, by name
	var room := Rect2()              # the bothy's inside, and ...
	var hidden := Rect2()            # ... the ground its roof hides (world units)
	var shown := 1.0                 # how much of the roof is there
	var gate: CollisionShape2D       # the pen's gate, while it is shut
	var pen := Rect2()
	var group := -1                  # the goat's group in foes.plan

var plan := {}
var sites: Array = []
var taken := {}                      # "3:chest" -> true: what is gone
var _look := 0.0


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if (plan.get("sites", []) as Array).is_empty():
		return
	_load("sites")
	for k in plan["sites"].size():
		var p: Dictionary = plan["sites"][k]
		var s := Site.new()
		s.n = k
		s.kind = p["kind"]
		s.tile = p["tile"]
		s.flip = p["flip"]
		s.foot = (Vector2(s.tile) + Vector2(0.5, 0.75)) * TILE
		sites.append(s)
		call("_make_" + s.kind, s)


func gone(s: Site, what: String) -> bool:
	return taken.has("%d:%s" % [s.n, what])


func _gone_now(s: Site, what: String) -> void:
	taken["%d:%s" % [s.n, what]] = true
	for key in s.nodes:
		if is_instance_valid(s.nodes[key]):
			(s.nodes[key] as Node2D).queue_redraw()
	_save()


## A place of the site's, from its pictures' pixels.
func _spot(s: Site, at: Vector2) -> Vector2:
	return s.foot + Vector2(-at.x if s.flip else at.x, at.y) * PX


func _where(s: Site, name: String) -> Vector2:
	return _spot(s, AT[s.kind][name])


## The piece, turned over left to right about its foot where the site is mirrored.
func _putf(n: CanvasItem, s: Site, name: String, at: Vector2) -> void:
	if not s.flip:
		_put(n, name, at)
		return
	n.draw_set_transform(at, 0.0, Vector2(-1.0, 1.0))
	_put(n, name, Vector2.ZERO)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A piece of a site standing in the ground: its shadow, itself, the grass over its foot. `now` says which picture.
func _set_up(s: Site, key: String, at: Vector2, now: Callable, wide := 0.0, grow := "") -> Piece:
	var n := _stand(at, func(c: Piece) -> void:
		var name := str(now.call())
		if name == "":
			return
		if wide > 0.0:
			_oval(c, Vector2(0, SORT_BIAS - 1.0), Vector2(wide, maxf(wide * 0.16, 3.0)))
		_putf(c, s, name, Vector2(0, SORT_BIAS)))
	if grow != "":
		_grow_in(n, grow, at)
	s.nodes[key] = n
	return n


## A box that stops you, its middle's foot at `at`, `size` in the pictures' pixels: its lower edge on the foot.
func _stop(at: Vector2, size: Vector2) -> CollisionShape2D:
	return _solid(at - Vector2(size.x * 0.5, size.y) * PX, size * PX)


## The tile something with its foot at `at` stands on.
func _tile_at(at: Vector2) -> Vector2i:
	return Vector2i(((at - Vector2(0, 4)) / TILE).floor())


func _shut_tiles(r: Rect2) -> void:
	for y in range(floori(r.position.y / TILE), floori((r.end.y - 0.1) / TILE) + 1):
		for x in range(floori(r.position.x / TILE), floori((r.end.x - 0.1) / TILE) + 1):
			_block(Vector2i(x, y))


# --- The shepherd's bothy ----------------------------------------------------------------------------------

func _make_bothy(s: Site) -> void:
	var b: Dictionary = book["bothy"]
	var size := Vector2(b["size"][0], b["size"][1])
	var thick := float(b["thick"])
	var o := s.foot - Vector2(size.x * 0.5, size.y) * PX         # the plan's corner
	var on := func(p) -> Vector2: return o + Vector2(p[0], p[1]) * PX
	s.nodes["floor"] = _lay(o, func(c: Piece) -> void: _put(c, "bothy_floor", Vector2.ZERO))
	s.nodes["bed"] = _lay(on.call(b["bed"]), func(c: Piece) -> void: _put(c, "bed", Vector2.ZERO))
	s.nodes["hearth"] = _lay(on.call(b["hearth"]), func(c: Piece) -> void: _put(c, "hearth", Vector2.ZERO))
	for part in ["back", "left", "right", "front_l", "front_r"]:
		var name := "bothy_" + str(part)
		s.nodes[part] = _stand(on.call(book["pieces"][name]["at"]), func(c: Piece) -> void: _put(c, name, Vector2(0, SORT_BIAS)))
	s.nodes["crook"] = _stand(on.call(b["crook"]), func(c: Piece) -> void: _put(c, "crook", Vector2(0, SORT_BIAS)))
	var chest: Vector2 = on.call(b["chest"])
	s.nodes["chest"] = _stand(chest, func(c: Piece) -> void:
		_oval(c, Vector2(0, SORT_BIAS - 1.0), Vector2(17, 3))
		_put(c, "chest_open" if gone(s, "chest") else "chest", Vector2(0, SORT_BIAS)))
	_stop(chest, Vector2(38, 12))
	_use(chest + Vector2(0, 4), REACH, 44.0, "Open the shepherd's chest", func(i): return not gone(s, "chest") and _inside(s, i),
		func(i): _open(s, i, "chest", chest))
	for r in b["solid"]:
		_solid(on.call(r), Vector2(r[2], r[3]) * PX)
	_shut_tiles(Rect2(o, size * PX))
	s.room = Rect2(o + Vector2(thick, thick) * PX, (size - Vector2(thick * 2.0, thick)) * PX).grow_individual(0, 0, 0, 2.0)
	var box: Array = book["pieces"]["bothy_shell"]["box"]
	s.hidden = Rect2(o.x - 4.0, s.foot.y - float(box[3]) * PX + 40.0, size.x * PX + 8.0, 0.0)
	s.hidden.end.y = o.y + 4.0
	s.nodes["shell"] = _stand(s.foot, func(c: Piece) -> void: _put(c, "bothy_shell", Vector2(0, SORT_BIAS)))
	var foot := _grow_in(s.nodes["shell"], "bothy_shell", s.foot)
	if foot != null:                       # (no grass in the doorway: it is trodden bare)
		foot.region_enabled = true
		var way := (float(b["door"][0]) + float(b["door"][1])) * PX
		var whole := foot.texture.get_size()
		var cut := clampf((way - size.x * 0.5 * PX - foot.position.x) / PX, 0.0, whole.x)
		foot.region_rect = Rect2(cut, 0, whole.x - cut, whole.y)
		foot.position.x += cut * PX
		var other := foot.duplicate() as Sprite2D
		var left := clampf((float(b["door"][0]) * PX - size.x * 0.5 * PX - (foot.position.x - cut * PX)) / PX, 0.0, whole.x)
		other.region_rect = Rect2(0, 0, left, whole.y)
		other.position.x = foot.position.x - cut * PX
		s.nodes["shell"].add_child(other)


func _inside(s: Site, i: int) -> bool:
	return i >= 0 and i < players.size() and is_instance_valid(players[i]) and s.room.grow(3.0).has_point(players[i].global_position + Vector2(0, 10))


func _tick_roof(s: Site, delta: float) -> void:
	var want := 1.0
	for i in players.size():
		if _inside(s, i):
			want = 0.0
		elif is_instance_valid(players[i]) and s.hidden.has_point(players[i].global_position + Vector2(0, 10)):
			want = minf(want, BEHIND)
	if s.shown != want:
		s.shown = move_toward(s.shown, want, FADE * delta)
		(s.nodes["shell"] as Node2D).modulate.a = s.shown


## Opens a chest or a crate: what is in it goes to whoever opened it.
func _open(s: Site, i: int, what: String, at: Vector2) -> void:
	if gone(s, what):
		return
	var got := holds_of(what, s.n)
	_gone_now(s, what)
	Sfx.play(game, "pickup" if what == "chest" else "thud", -5.0)
	game.loot.give(i, str(got[0]), int(got[1]), at + Vector2(0, -8), 0.12, true)
	_save()


## What it holds: [the thing, how many].
func holds_of(kind: String, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "small site", kind, n])
	var list: Array = GIVES[kind]
	var got: Array = (list[rng.randi() % list.size()] as Array).duplicate()
	if str(got[0]) == "tin_ore" and map.copper_at(sites[n].tile.x, sites[n].tile.y):
		got = ["copper_ore", 5]          # (out where copper is found, it is copper)
	return got


# --- The woodcutter's shelter --------------------------------------------------------------------------------

func _make_shelter(s: Site) -> void:
	var at := _where(s, "shelter")
	_set_up(s, "shelter", at, func(): return "shelter", 48.0, "shelter")
	# (its back and its sides stop you: you can stand under the front of it)
	_stop(at + Vector2(0, -26) * PX, Vector2(104, 14))
	for x in [-49, 49]:
		_stop(at + Vector2(x, 0) * PX, Vector2(8, 38))
	_shut_tiles(Rect2(at + Vector2(-52, -40) * PX, Vector2(104, 40) * PX))
	var logs := _where(s, "logs")
	s.nodes["chips"] = _lay(logs, func(c: Piece) -> void: _put(c, "chips", Vector2(0, 2)))
	_set_up(s, "logs", logs, func(): return "" if gone(s, "logs") else "logs", 28.0)
	s.gate = _stop(logs, Vector2(66, 14))
	_use(logs + Vector2(0, 4), REACH, 46.0, "Take the logs", func(_i): return not gone(s, "logs"), func(i): _logs(s, i, logs))
	var stump := _where(s, "stump")
	_set_up(s, "stump", stump, func(): return "stump" if gone(s, "axe") else "stump_axe", 20.0, "stump")
	_stop(stump, Vector2(34, 12))
	_block(_tile_at(stump))
	_use(stump + Vector2(0, 4), REACH, 54.0, "Pull out the axe", func(i): return not gone(s, "axe") and _wants_axe(i), func(i): _axe(s, i, stump))


func _logs(s: Site, i: int, at: Vector2) -> void:
	if gone(s, "logs"):
		return
	_gone_now(s, "logs")
	_let_go(s)
	Sfx.play(game, "thud", -5.0)
	game.loot.give(i, "wood", LOGS, at + Vector2(0, -10), 0.0, true)
	_save()


## What stood in the way is gone (the logs, the gate).
func _let_go(s: Site) -> void:
	if s.gate != null and is_instance_valid(s.gate):
		s.gate.set_deferred("disabled", true)


func _wants_axe(i: int) -> bool:
	return i >= 0 and i < game.tools.hands.size() and str(game.tools.hands[i].belt.get("axe", "")) in ["", "basic"]


func _axe(s: Site, i: int, at: Vector2) -> void:
	if gone(s, "axe"):
		return
	var old: String = game.tools.tool_name(i, "axe").to_lower() if game.tools.make_of(i, "axe") != "" else ""
	if not game.tools.give_tool(i, "axe", "tin", at + Vector2(0, -16)):
		return
	_gone_now(s, "axe")
	Sfx.play(game, "thud", -5.0, 1.2)
	_tell("You pulled a tin axe out of the stump. " + ("It is on your bar." if old == "" else "It takes your %s's place on the bar." % old))


# --- The broken cart -----------------------------------------------------------------------------------------

func _make_cart(s: Site) -> void:
	var at := _where(s, "cart")
	_set_up(s, "cart", at, func(): return "cart", 40.0, "cart")
	_stop(at + (Vector2(2, 0) if s.flip else Vector2(-2, 0)) * PX, Vector2(80, 16))
	_shut_tiles(Rect2(at + Vector2(-30, -10) * PX, Vector2(60, 8) * PX))
	s.nodes["cart_wheel"] = _lay(_where(s, "cart_wheel"), func(c: Piece) -> void:
		_oval(c, Vector2(0, -8), Vector2(23, 12))
		_putf(c, s, "cart_wheel", Vector2.ZERO))
	var crate := _where(s, "crate")
	_set_up(s, "crate", crate, func(): return "crate_open" if gone(s, "crate") else "crate", 15.0, "crate")
	_stop(crate, Vector2(32, 12))
	_block(_tile_at(crate))
	_use(crate + Vector2(0, 4), REACH, 44.0, "Open the crate", func(_i): return not gone(s, "crate"), func(i): _open(s, i, "crate", crate))
	s.nodes["coins"] = _lay(_where(s, "coins"), func(c: Piece) -> void:
		if not gone(s, "coins"):
			_put(c, "coins", Vector2.ZERO))


func _tick_coins(s: Site) -> void:
	if gone(s, "coins"):
		return
	var at := _where(s, "coins")
	for i in players.size():
		var p = players[i]
		if is_instance_valid(p) and not p.is_down and (p.global_position + Vector2(0, SORT_BIAS)).distance_to(at) < COIN_REACH:
			_gone_now(s, "coins")
			Sfx.play(game, "pickup", -6.0)
			game.loot.give(i, "coins", COINS, at, 0.0)
			_save()
			return


# --- The hunter's hide ---------------------------------------------------------------------------------------

func _make_hide(s: Site) -> void:
	var at := _where(s, "hide")
	_set_up(s, "hide", at, func(): return "hide", 54.0, "hide")
	_stop(at, Vector2(112, 30))
	_shut_tiles(Rect2(at + Vector2(-54, -28) * PX, Vector2(108, 26) * PX))
	var rack := _where(s, "rack")
	_set_up(s, "rack", rack, func(): return "rack_bare" if gone(s, "hides") else "rack", 34.0, "rack")
	_stop(rack, Vector2(78, 8))
	_shut_tiles(Rect2(rack + Vector2(-39, -8) * PX, Vector2(78, 8) * PX))
	_use(rack + Vector2(0, 6), REACH, 58.0, "Take the goat hides", func(_i): return not gone(s, "hides"), func(i): _hides(s, i, rack))
	_make_pen(s)


func _hides(s: Site, i: int, at: Vector2) -> void:
	if gone(s, "hides"):
		return
	_gone_now(s, "hides")
	Sfx.play(game, "pickup", -5.0, 0.9)
	game.loot.give(i, "hide_large", HIDES, at + Vector2(0, -20), 0.0, true)
	_save()


## The pen: a wattle fence round one goat, and a gate at its front.
func _make_pen(s: Site) -> void:
	var size := Vector2(book["pen"]["size"][0], book["pen"]["size"][1])
	var g := Vector2(book["pen"]["gate"][0], book["pen"]["gate"][1])         # where the gate starts, how wide it is
	var corner: Vector2 = AT["hide"]["pen"]                                 # its front left corner
	var on := func(x: float, y: float) -> Vector2: return _spot(s, corner + Vector2(x, y))
	var runs := {"pen_back": [size.x * 0.5, -size.y, size.x], "pen_front_l": [g.x * 0.5, 0.0, g.x], "pen_front_r": [(g.x + g.y + size.x) * 0.5, 0.0, size.x - g.x - g.y]}
	for name: String in runs:
		var at: Vector2 = on.call(runs[name][0], runs[name][1])
		_set_up(s, name, at, func(): return name, 0.0, name)
		_stop(at, Vector2(float(runs[name][2]) + 4.0, 7.0))
	for x in [0.0, size.x]:
		var at: Vector2 = on.call(x, 0.0)
		s.nodes["pen_side_%d" % int(x)] = _stand(at + Vector2(0, 0.2), func(c: Piece) -> void: _put(c, "pen_side", Vector2(0, SORT_BIAS)))
		_stop(at, Vector2(8, size.y + 6.0))
	var gate: Vector2 = on.call(g.x + g.y * 0.5, 0.0)
	var hinge: Vector2 = on.call(g.x, 0.0)
	s.nodes["gate"] = _stand(gate, func(c: Piece) -> void:
		if gone(s, "gate"):
			_putf(c, s, "gate_open", hinge - gate + Vector2(0, SORT_BIAS))
		else:
			_putf(c, s, "gate", Vector2(0, SORT_BIAS)))
	s.gate = _stop(gate, Vector2(g.y, 7.0))
	var a: Vector2 = on.call(0.0, 0.0)
	var b: Vector2 = on.call(size.x, 0.0)
	s.pen = Rect2(minf(a.x, b.x), a.y - size.y * PX, size.x * PX, size.y * PX)
	_use(gate + Vector2(0, 8), REACH, 40.0, "Open the gate", func(_i): return not gone(s, "gate"), func(_i): _open_gate(s))
	# What finds a way by the tiles goes round it, but the goat inside has to have ground of its own: its middle stays free.
	for t in _rim(s.pen):
		_block(t)


## The tiles a fence runs over.
static func _rim(r: Rect2) -> Array:
	var out := {}
	for k in 25:
		var u := float(k) / 24.0
		for at in [Vector2(r.position.x + r.size.x * u, r.position.y - 4.0), Vector2(r.position.x + r.size.x * u, r.end.y - 4.0),
				Vector2(r.position.x, r.position.y + r.size.y * u), Vector2(r.end.x, r.position.y + r.size.y * u)]:
			out[Vector2i((at / TILE).floor())] = true
	return out.keys()


func _open_gate(s: Site) -> void:
	if gone(s, "gate"):
		return
	_gone_now(s, "gate")
	_let_go(s)
	Sfx.play(game, "thud", -5.0, 0.8)


## Everything the save says is already done, done: asked once the world's save is read.
func _begin() -> void:
	for s: Site in sites:
		if gone(s, "logs") or gone(s, "gate"):
			_let_go(s)
		if s.kind == "hide" and not gone(s, "goat") and _foes() != null:
			s.group = _foes().plan.size()
			_foes().plan.append({"id": s.group, "pocket": -1, "home": s.pen.get_center() / TILE, "r": 0.8, "members": [["goat", false]], "what": "wildlife", "site": "hide_goat"})
	_redraw()


## The goat in the pen: it does not shy at you while the gate is shut (there is nowhere to run), and one that was killed
## does not come back.
func _tick_goat(s: Site) -> void:
	var foes = _foes()
	if foes == null or s.group < 0 or gone(s, "goat"):
		return
	if foes.fallen.has(s.group):
		foes.fallen[s.group][0] = INF
		_gone_now(s, "goat")
		return
	var pack = foes.packs.get(s.group)
	if pack == null:
		return
	for e in pack.living():
		if gone(s, "gate"):
			e.shy = Goat.SHY
		else:
			e.shy = 0.0
			var r := s.pen.grow_individual(-14.0, 4.0, -14.0, -22.0)
			e.global_position = e.global_position.clamp(r.position, r.end)
			e.home = s.pen.get_center() + Vector2(0, -8)


# --- Each tick, and the save ----------------------------------------------------------------------------------

func tick(delta: float) -> void:
	for s: Site in sites:
		if _nearest(s.foot) > 1000.0:
			continue
		match s.kind:
			"bothy": _tick_roof(s, delta)
			"cart": _tick_coins(s)
			"hide": _tick_goat(s)


func _redraw() -> void:
	for s: Site in sites:
		for key in s.nodes:
			(s.nodes[key] as Node2D).queue_redraw()


## Is this tile a site's own ground? (Nothing is built there: build.gd.)
func holds(t: Vector2i) -> bool:
	return sites.any(func(s): return SitesPlan.ground(s.kind, s.tile, s.flip).has_point(t))


func world_data() -> Dictionary:
	var out := SitesPlan.data(plan)
	out["taken"] = taken.keys()
	return {"sites": out}


func set_world_data(d: Dictionary) -> void:
	taken = {}
	var from = d.get("sites")
	if from is Dictionary and from.get("taken") is Array:
		for w in from["taken"]:
			if w is String:
				taken[w] = true
	_begin()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = taken.keys()
	out.sort()
	return out
