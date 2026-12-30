extends "res://scripts/highlands/scenes/scene.gd"
## A STUCK GOAT: rock has come down off the face and shut a goat in against it. It butts at the stones,
## and they rattle. Break them with a pickaxe and it is off over the moor; a horn it has knocked off lies where it stood.

const BLOWS := 3
const PACE := 190.0                  # how fast it runs once it is out (world units a second)
const AWAY := 1000.0                 # and how far
const HOLDS := 9.0                   # seconds between its butts at the stones, about

var goat: Piece
var heaps: Array = []                # [{at, node, shape, hits}]
var free := false
var out := 0.0                       # seconds since it got out
var way := Vector2.DOWN              # which way it goes
var road := PackedVector2Array()     # where it runs, round the rocks
var step := 0
var butt := 2.0
var shook := -9.0


## At the foot of a rock face, with room before it.
static func fits(g, t: Vector2i) -> bool:
	return g.foot_of_rock(t)


## Up the land from `t` to the first face of rock.
static func by(g, t: Vector2i) -> Vector2i:
	for n in 14:
		if not g.map.walkable(t.x, t.y - n):
			return t - Vector2i(0, n - 1)
	return t


func start() -> void:
	_load("fill")
	at = Vector2(at.x, (floorf(at.y / TILE) + 0.42) * TILE)
	goat = _own(_stand(at, _draw_goat))
	for d: Vector2 in [Vector2(-31, 6), Vector2(31, 6), Vector2(-3, 23)]:
		var h := {"at": at + d, "hits": 0.0, "node": null, "shape": null}
		h["node"] = _own(_stand(h["at"], func(n: Piece) -> void:
			var jolt := sin((clock - shook) * 60.0) * 1.6 * clampf(1.0 - (clock - shook) * 5.0, 0.0, 1.0)
			_oval(n, Vector2(0, SORT_BIAS - 2.0), Vector2(17, 5))
			_put(n, "stones_%d" % heaps.find(h), Vector2(jolt, SORT_BIAS))))
		_own(_grow_in(h["node"], "stones_%d" % heaps.size(), h["at"]))
		h["shape"] = _own(_solid(h["at"] + Vector2(-15, -10), Vector2(30, 11)))
		heaps.append(h)
		var strike := {"box": Rect2(h["at"] + Vector2(-17, -20), Vector2(34, 24)), "tool": "pickaxe", "can": func(): return not free,
			"blows": func(): return BLOWS, "strike": func(_i, _at, worth := 1.0): _strike(h, worth)}
		game.tools.extras.append(strike)
		_strikes.append(strike)


func _strike(h: Dictionary, worth: float) -> void:
	h["hits"] += worth
	shook = clock
	h["node"].queue_redraw()
	Sfx.play(game, "thud", -8.0, 1.3)
	if h["hits"] < BLOWS - 0.001:
		return
	free = true
	h["node"].visible = false
	h["shape"].disabled = true
	way = ((h["at"] as Vector2) - at).normalized()
	road = _road_away(h["at"] + way * 20.0)
	game.loot.drops.drop("goat_horn", 1, at + Vector2(0, 10))
	Sfx.play(game, "rumble", -16.0, 1.6)


func tick(delta: float) -> void:
	super.tick(delta)
	if free:
		out += delta
		over = out >= 4.0
		_run(delta)
		goat.queue_redraw()
		return
	butt -= delta
	if butt <= 0.0:
		butt = HOLDS + 2.0 * sin(clock)
		var near := _nearest(at)
		if near < 700.0:                 # (a goat's own voice is still to be made: till then the stones are heard)
			shook = clock
			Sfx.play(game, "rumble", -20.0 - near / 60.0, 2.0)
	if _nearest(at) < 900.0:
		goat.queue_redraw()
		if clock - shook < 0.3:
			for h in heaps:
				h["node"].queue_redraw()


## The way it takes from `from`: round the rocks to open ground well past the edge of anybody's screen, as far from
## everybody as there is.
func _road_away(from: Vector2) -> PackedVector2Array:
	var best := PackedVector2Array([from])
	var best_d := 0.0
	for k in 16:
		var to: Vector2 = from + Vector2.from_angle(TAU * float(k) / 16.0) * AWAY
		var t: Vector2i = foes.nav.nearest_free(Nav.tile_of(to), 4)
		if t.x < 0:
			continue
		var there := Nav.middle_of(t)
		var steps: int = foes.nav.steps(from, there)
		var d := _nearest(there) - maxf(float(steps) * TILE - AWAY * 1.6, 0.0)      # (not by a long way round)
		if steps > 0 and d > best_d:
			best_d = d
			best = foes.nav.path(from, there)
			best[0] = from
	return best


## Along its way; at the end of it, it stands and grazes until nobody could see it any more.
func _run(delta: float) -> void:
	var left := PACE * delta
	while step < road.size() and left > 0.0:
		var to := road[step] - goat.position
		if to.length() <= left:
			goat.position = road[step]
			left -= to.length()
			step += 1
		else:
			way = to.normalized()
			goat.position += way * left
			left = 0.0


## The goat itself: it stands, lowers its head to the stones now and then, and runs once it is out.
func _draw_goat(n: Piece) -> void:
	var info: Dictionary = Art.json("foes/painted_wild.json")["actors"]["goat"]
	var name := "move" if free and step < road.size() else ("graze" if fmod(clock, 5.0) > 3.6 else "idle")
	var strip: Dictionary = info["strips"][name]
	var b: Array = strip["box"]
	var w := float(info["frame"][0])
	var o: Array = info["origin_feet"]
	var k := int(clock * float(strip["fps"])) % int(strip["frames"])
	_oval(n, Vector2(2, SORT_BIAS - 1.0), Vector2(18, 5))
	n.draw_set_transform(Vector2(0, SORT_BIAS), 0.0, Vector2(-1.0 if free and way.x < -0.3 else 1.0, 1.0))
	n.draw_texture_rect_region(Art.texture(info["sheet"]), Rect2(-Vector2(o[0], o[1]) * PX, Vector2(w, info["frame"][1]) * PX), Rect2(b[0] + w * k, b[1], w, b[3]))
