extends "res://scripts/highlands/scenes/scene.gd"
## A FRESH KILL: a goat lies dead by the way and the crows are at it; beside it a traveller's pack, dropped in a hurry.
## The crows go up as you come. In the pack is a potion, some gut and a hide, or a few coins.

const Look := preload("res://scripts/highlands/herd_look.gd")

const CROWS := 5
const UP := 150.0                    # somebody this near and they all go up
const FINDS := [["potion", 1], ["gut", 3], ["hide_small", 2], ["coins", 14]]

var goat: Piece
var bag: Piece
var searched := false
var crows: Array = []                # [{node, foot, way, off, up}]: up is seconds since it took wing, -1 on the ground


static func fits(g, t: Vector2i) -> bool:
	return g.open_round(t, 2)


func start() -> void:
	_load("fill")
	goat = _own(_stand(at, func(n: Piece) -> void: _draw_goat(n)))
	var side := 1.0 if Sim.chance() < 0.5 else -1.0
	var by := at + Vector2(52.0 * side, 16.0)
	bag = _own(_stand(by, func(n: Piece) -> void:
		_oval(n, Vector2(0, SORT_BIAS - 1.0), Vector2(11, 3))
		_put(n, "pack_open" if searched else "pack", Vector2(0, SORT_BIAS))))
	_own(_grow_in(bag, "pack", by))
	_ask(by, 44.0, 34.0, "Search the pack", func(_i): return not searched, _search)
	for k in CROWS:
		var a := TAU * (float(k) + Sim.between(0.1, 0.7)) / float(CROWS)
		var c := {"foot": at + Vector2(cos(a) * 44.0, sin(a) * 18.0 + 3.0), "way": -signf(cos(a)), "off": float(k) * 1.37, "up": -1.0}
		c["node"] = _own(_stand(c["foot"], func(n: Piece) -> void: _draw_crow(n, c)))
		crows.append(c)


## A crow pecks, looks up, hops; and on the wing beats up and away from whoever came.
func _draw_crow(n: Piece, c: Dictionary) -> void:
	var t: float = clock + c["off"]
	var book := Look.of("crow")
	if not book.is_empty():
		_draw_painted(n, c, book, t)
		return
	if c["up"] < 0.0:
		var pecks := fmod(t, 3.1) < 2.0 and fmod(t, 0.5) < 0.26
		var hop := -2.0 * PX if fmod(t, 5.3) < 0.12 else 0.0
		_oval(n, Vector2(0, SORT_BIAS), Vector2(5, 1.6))
		n.draw_set_transform(Vector2(0, SORT_BIAS + hop), 0.0, Vector2(c["way"], 1.0))
		_put(n, "crow_1" if pecks else "crow_0", Vector2.ZERO)
		return
	var gone: float = c["up"]
	n.draw_set_transform(Vector2(0, SORT_BIAS - 170.0 * gone * minf(gone + 0.3, 1.0)), 0.0, Vector2(c["way"], 1.0))
	_put(n, "crow_2" if fmod(t, 0.24) < 0.12 else "crow_3", Vector2.ZERO, Color(1, 1, 1, clampf(2.2 - gone, 0.0, 1.0)))


## The same from the painted crow (herd_look.gd): three pecks running, a look about, and every second time a hop.
func _draw_painted(n: Piece, c: Dictionary, book: Dictionary, t: float) -> void:
	var name := "idle"
	var into := 0.0
	var high := 0.0
	var shows := 1.0
	if c["up"] >= 0.0:
		name = "fly"
		into = t                                       # (each beats its wings in its own time)
		high = 170.0 * c["up"] * minf(c["up"] + 0.3, 1.0)
		shows = clampf(2.2 - c["up"], 0.0, 1.0)
	elif fmod(t, 3.1) < 1.8:
		name = "peck"
		into = fmod(fmod(t, 3.1), 0.6)
	elif fmod(t, 6.2) > 2.4 and fmod(t, 6.2) < 2.65:
		name = "hop"
		into = fmod(t, 6.2) - 2.4
	var small := 1.0 - 0.6 * clampf(high / UP, 0.0, 1.0)
	Look.draw(n, book, name, Look.frame_at(book, name, into), Vector2(0, SORT_BIAS), c["way"] < 0.0, high, small, Color(1, 1, 1, shows))


## The goat on its side in the grass, dark ground under it.
func _draw_goat(n: Piece) -> void:
	_oval(n, Vector2(6, SORT_BIAS + 0.0), Vector2(23, 5), Color(0.12, 0.05, 0.05, 0.42))
	_put(n, "carcass", Vector2(0, SORT_BIAS))


func _search(i: int) -> void:
	searched = true
	bag.queue_redraw()
	var f: Array = FINDS[mini(int(Sim.chance() * FINDS.size()), FINDS.size() - 1)]
	game.loot.give(i, f[0], f[1], bag.position, 0.0, true)
	Sounds.say(game, "bundle_undo", 1.0, 0.0, bag.position)


func tick(delta: float) -> void:
	super.tick(delta)
	var near := _nearest(at)
	if near < 900.0:
		for c in crows:
			if c["up"] < 0.0 and near < UP - 12.0 * fmod(c["off"], 2.0):
				var by = players.filter(func(p): return is_instance_valid(p))
				by.sort_custom(func(a, b): return a.global_position.distance_to(at) < b.global_position.distance_to(at))
				c["way"] = 1.0 if (c["foot"] as Vector2).x > by[0].global_position.x else -1.0
				c["up"] = 0.0
				Sfx.play(game, "bow", -20.0, 1.7)
			elif c["up"] >= 0.0 and c["up"] < 2.4:
				c["up"] += delta
				c["node"].position.x += c["way"] * 95.0 * delta
			c["node"].queue_redraw()
	over = over or searched
