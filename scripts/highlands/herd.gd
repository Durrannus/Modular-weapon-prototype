extends Node
## The cows and the crows (version 142; Darren, 22 December: "animals need to be scared of you, and attempt to run away
## on sight or noise"). Until now they were pictures standing on the land that only played a few frames where they were.
## Now they are taken off the land as it is opened (`take`) and live here: a cow that sees you, or hears you, lumbers
## off until you are well away, stands and looks back, and goes on grazing there; a crow flaps up and flies off, its
## neighbours with it, and comes back once you have been gone a while.
##
## Still only scenery: nothing hits them and they leave nothing. (The hares, the ptarmigan, the goats and the
## capercaillie are the ones to hunt: scripts/foes/wild.gd.) They use a small dice of their own, never the game's.
##
## THEIR PICTURES are the painted ones since version 180: herd_look.gd. Where those are missing it is the old kit's
## (things "cow" and "crow", art/highlands/things.png), whose cow has no running frames: its legs are its own standing
## legs moved a pixel fore and aft under a rocking body. (All of this, and the numbers, are Claude's.)

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Heard := preload("res://scripts/highlands/noise.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Look := preload("res://scripts/highlands/herd_look.gd")

const KINDS := ["cow", "crow"]
static var COW_SEES := 230.0      # a cow runs from somebody this near, in plain sight (world units; a tile is 32)
static var COW_RUN := 108.0       # as it runs (a player walks at 143; 125 before version 172)
static var COW_SAFE := 380.0      # until they are this far
static var CROW_SEES := 200.0
static var CROW_FLY := 240.0
static var CROW_BACK := 25.0      # seconds with nobody near before a crow comes back
const FLOCK := 110.0              # crows this near one that goes up go up as well
const NEAR := 1100.0              # one has a picture while a player is this near...
const FAR := 1500.0               # ...and beyond this it is put back where it lives
const CLIMB := 1.5                # seconds a crow takes to fly out of sight
const RISE := 150.0               # and how high it goes by then
const LOOKS := 5.0                # seconds a cow stands and looks back before it grazes again
const SORT_BIAS := 14.0           # (as the land's things: land_view.gd)

var map: LandMap
var land                          # the land view (for the pictures)
var nav
var world: Node2D
var players: Array = []
var beasts: Array = []            # [{kind, home, flip, node}]


## Takes the cows and the crows off the land: what they were, [{kind, at (world units), flip}]. Nothing random is
## drawn, so the land is otherwise the same. One shut in a hidden room goes too.
static func take(m: LandMap) -> Array:
	var out: Array = []
	var ours := func(t): return str(t.get("n", t.get("kind", ""))) in KINDS
	for t in m.things:
		if ours.call(t):
			out.append({"kind": str(t["n"]), "at": Vector2(float(t["x"]), float(t["y"])) * 2.0, "flip": bool(t.get("f", false))})
	m.things = m.things.filter(func(t): return not ours.call(t))
	m.animals = m.animals.filter(func(t): return not ours.call(t))
	for v in m.veils:
		for list in ["things", "animals"]:
			if (v as Dictionary).get(list) is Array:
				v[list] = (v[list] as Array).filter(func(t): return not ours.call(t))
	m.index()
	return out


func setup(list: Array) -> void:
	for b in list:
		beasts.append({"kind": str(b["kind"]), "home": b["at"], "flip": bool(b["flip"]), "node": null, "perch": float(b.get("perch", 0.0)), "stays": b.get("stays", Callable())})


func tick(delta: float) -> void:
	for b in beasts:
		var node = b["node"]
		var d := INF
		for p in players:
			if is_instance_valid(p):
				d = minf(d, p.global_position.distance_to(node.feet if node != null else b["home"]))
		if node == null:
			if d < NEAR:
				b["node"] = _make(b)
			continue
		if d > FAR:
			node.queue_free()
			b["node"] = null
			continue
		node.tick(delta)


func _make(b: Dictionary) -> Beast:
	var n := Beast.new()
	n.herd = self
	n.kind = b["kind"]
	n.home = b["home"]
	n.left = bool(b["flip"])
	n.perch = float(b["perch"])
	n.stays = b["stays"]
	world.add_child(n)
	n.start()
	return n


## The crows near one that has gone up go up with it.
func flush(at: Vector2, from: Vector2) -> void:
	for b in beasts:
		var n = b["node"]
		if n != null and n.kind == "crow" and n.mode == "calm" and n.feet.distance_to(at) < FLOCK:
			n.scare(from)


## Which way a running cow keeps off the others beside it.
func apart(me) -> Vector2:
	var v := Vector2.ZERO
	for b in beasts:
		var n = b["node"]
		if n != null and n != me and n.kind == "cow":
			var off: Vector2 = me.feet - n.feet
			if off.length() < 60.0:
				v += off.normalized() * (1.0 - off.length() / 60.0) if off.length() > 0.5 else Vector2.RIGHT
	return v


class Beast extends Node2D:
	const SEES_EVERY := 0.1
	var herd
	var kind := "cow"
	var home := Vector2.ZERO
	var feet := Vector2.ZERO        # where it stands (the node itself is a little higher: what is drawn first, land_view.gd)
	var left := false              # facing left (the art faces right)
	var mode := "calm"             # calm, run, look (a cow); calm, fly, gone, land (a crow)
	var mode_t := 0.0
	var from := Vector2.ZERO       # what it runs from
	var steps: Array = []          # [[frame, seconds, the step's name], ...] of its calm life (the old kit's)
	var step := 0
	var step_t := 0.0
	var run_t := 0.0
	var lift := 0.0                # how high a crow is
	var perch := 0.0               # a crow up on a cairn or a stone: how high that is (critters.gd lists them)
	var stays := Callable()        # and whether it still stands (asks the map)
	var _look := 0.0
	var _turn := 0.0
	var _turn_t := 0.0
	var _dir := Vector2.RIGHT
	var _drawn := []
	var look: Look                 # its painted move
	var dice := RandomNumberGenerator.new()

	func start() -> void:
		feet = home
		lift = perch
		if perch > 0.0 and not stays.call():
			mode = "gone"
			visible = false
		position = feet - Vector2(0, SORT_BIAS)
		dice.seed = int(home.x) * 7919 + int(home.y)
		var info: Dictionary = Painter.things[kind]
		var order: Array = info.get("order", [])
		for t in info.get("times", []):
			steps.append([order.find(t[0]), float(t[1]), str(t[0])])
		look = Look.new(kind)
		step_t = dice.randf() * 3.0
		queue_redraw()

	func scare(where: Vector2) -> void:
		from = where
		run_t = 0.0
		if kind == "crow":
			mode = "fly"
			mode_t = CLIMB
			_dir = (feet - where).normalized() if feet.distance_to(where) > 1.0 else Vector2.RIGHT
			_dir = _dir.rotated(dice.randf_range(-0.5, 0.5))
			left = _dir.x < 0.0
			Sfx.play(self, "swing", -22.0, 2.0)
			herd.flush(feet, where)
		else:
			mode = "run"
			mode_t = 1.0

	## Somebody it sees within `reach`, or a sound it hears: where from (INF: nothing).
	func _alarm(reach: float) -> Vector2:
		var best := Vector2.INF
		var best_d := reach
		for p in herd.players:
			if not is_instance_valid(p) or p.is_down:
				continue
			var d := feet.distance_to(p.global_position) / maxf(p.seen_wild, 0.01)
			if d < best_d and (herd.nav == null or herd.nav.sees(feet, p.global_position)):
				best_d = d
				best = p.global_position
		return best if best != Vector2.INF else Heard.heard(feet)

	func tick(delta: float) -> void:
		mode_t -= delta
		_look -= delta
		var looks := _look <= 0.0
		if looks:
			_look = SEES_EVERY
		if kind == "crow":
			_crow(delta, looks)
		else:
			_cow(delta, looks)
		position = feet - Vector2(0, SORT_BIAS)
		if mode != "calm":
			look.play({"run": "run", "look": "idle"}.get(mode, "fly"))
		look.tick(delta, mode == "calm")
		var now := [mode, _frame(), left, int(run_t * 10.0), roundi(lift), look.strip, look.frame()]
		if now != _drawn:
			_drawn = now
			queue_redraw()

	func _live(delta: float) -> void:
		step_t -= delta
		if step_t <= 0.0 and not steps.is_empty():
			step = (step + 1) % steps.size()
			step_t += float(steps[step][1])
			look.begin(steps[step][2])

	## Calm again after a fright: its life begins anew from standing. (It went on from the step it was scared in, so a
	## cow scared as it grazed had its head on the ground at once.) A little longer on its feet than the step says,
	## each its own, so those that ran together don't graze in step.
	func _afresh() -> void:
		mode = "calm"
		step = 0
		step_t = fposmod(home.x * 0.37 + home.y * 0.61, 1.5)
		if not steps.is_empty():
			step_t += float(steps[0][1])
		look.play("idle")

	func _cow(delta: float, looks: bool) -> void:
		match mode:
			"calm", "look":
				if mode == "calm":
					_live(delta)
				elif mode_t <= 0.0:
					_afresh()
				if looks:
					var a := _alarm(herd.COW_SEES)
					if a != Vector2.INF:
						scare(a)
			"run":
				if looks:
					var a := _alarm(herd.COW_SAFE)
					if a != Vector2.INF:
						from = a
						mode_t = maxf(mode_t, 0.4)
				var way := _way(delta)
				if way == Vector2.ZERO or mode_t <= 0.0:
					mode = "look"
					mode_t = LOOKS
					left = from.x < feet.x
					return
				run_t += delta
				if absf(way.x) > 0.2:
					left = way.x < 0.0
				var on: Vector2 = (way + herd.apart(self) * 0.8).limit_length(1.0)
				if herd.nav != null and not herd.nav.clear(feet, feet + on * 40.0):
					on = way                 # (never shouldered into the rock)
				feet += on * herd.COW_RUN * delta

	## The way off, round what stands in it (as the wildlife's: foe.gd `_away`).
	func _way(delta: float) -> Vector2:
		var off := (feet - from).normalized()
		if off == Vector2.ZERO:
			off = Vector2.RIGHT
		if herd.nav == null:
			return off
		_turn_t -= delta
		if _turn_t > 0.0 and herd.nav.clear(feet, feet + off.rotated(_turn) * 48.0):
			return off.rotated(_turn)
		for t in [0.0, 0.7, -0.7, 1.3, -1.3, 1.9, -1.9]:
			if herd.nav.clear(feet, feet + off.rotated(t) * 48.0):
				_turn = t
				_turn_t = 0.5
				return off.rotated(t)
		return Vector2.ZERO

	func _crow(delta: float, looks: bool) -> void:
		match mode:
			"calm":
				_live(delta)
				if looks:
					var a := _alarm(herd.CROW_SEES)
					if a != Vector2.INF or perch > 0.0 and not stays.call():
						scare(a if a != Vector2.INF else feet)
			"fly":
				run_t += delta
				var k := clampf(1.0 - mode_t / CLIMB, 0.0, 1.0)
				lift = perch + RISE * k * (0.5 + 0.5 * k)
				feet += _dir * herd.CROW_FLY * delta
				modulate.a = clampf(mode_t / 0.4, 0.0, 1.0)
				if mode_t <= 0.0:
					mode = "gone"
					mode_t = herd.CROW_BACK
					feet = home
					visible = false
			"gone":
				if looks:
					for p in herd.players:
						if is_instance_valid(p) and home.distance_to(p.global_position) < herd.CROW_SEES * 2.0:
							mode_t = maxf(mode_t, herd.CROW_BACK)
				if perch > 0.0 and not stays.call():
					return                        # (what it sat on is gone, and so is it)
				if mode_t <= 0.0:
					mode = "land"
					mode_t = CLIMB
					visible = true
			"land":
				run_t += delta
				var k := clampf(mode_t / CLIMB, 0.0, 1.0)
				lift = perch + RISE * k * k
				feet = home - Vector2(-1.0 if left else 1.0, 0.0) * 130.0 * k
				modulate.a = clampf((CLIMB - mode_t) / 0.4, 0.0, 1.0)
				if mode_t <= 0.0:
					_afresh()
					feet = home
					lift = perch
					modulate.a = 1.0

	func _frame() -> int:
		if mode in ["fly", "land"]:
			return 2 + int(run_t * 9.0) % 2          # wings up, wings down
		if mode == "run":
			return 1                                  # its tail up
		if mode == "look" or steps.is_empty():
			return 0
		return maxi(int(steps[step][0]), 0)

	func _draw() -> void:
		if not look.there():
			_draw_old()
			return
		var small := 1.0 - 0.6 * clampf(lift / RISE, 0.0, 1.0)
		if perch > 0.0 and mode == "calm":
			small = 0.0                               # (up on a stone: no shadow of its own on the ground)
		Look.draw(self, look.book, look.strip, look.frame(), Vector2(0.0, SORT_BIAS), left, lift, small)

	## From the old kit's pictures.
	func _draw_old() -> void:
		var art: Dictionary = Painter.art[kind]
		var tex: Texture2D = herd.land.thing_texture(kind, _frame())
		var u: float = herd.land.UNIT
		var w := tex.get_width()
		var h := tex.get_height()
		var foot: Array = art.get("foot_at", art["foot"])
		# Its shadow on the ground, not flat under its feet but where the land's other things have theirs.
		var wide := 34.0 if kind == "cow" else 9.0
		var small := 1.0 - 0.6 * clampf(lift / RISE, 0.0, 1.0)
		draw_set_transform(Vector2(0.0, SORT_BIAS - 2.0), 0.0, Vector2(1.0, 0.34) * small)
		if perch <= 0.0 or mode != "calm":
			draw_circle(Vector2.ZERO, wide, Color(0.05, 0.06, 0.09, 0.30))
		var up := lift
		var legs := Vector2.ZERO
		if kind == "cow" and mode == "run":
			var beat := int(run_t * 10.0) % 4
			up += [0.0, 2.0, 4.0, 2.0][beat]          # (one or two of the picture's own old pixels)
			legs = Vector2([0.0, 2.0, 0.0, -2.0][beat], 0.0)
		draw_set_transform(Vector2(0.0, SORT_BIAS - roundf(up)), 0.0, Vector2(-u if left else u, u))
		var at := Vector2(-float(foot[0]), -float(foot[1]))
		if legs == Vector2.ZERO:
			draw_texture(tex, at)
			return
		# The cow running: its legs (the picture's lowest rows, fore and hind) a step apart under its body.
		var cut := h - 16
		var half := int(foot[0])
		draw_texture_rect_region(tex, Rect2(at + legs + Vector2(half, cut), Vector2(w - half, h - cut)), Rect2(half, cut, w - half, h - cut))
		draw_texture_rect_region(tex, Rect2(at - legs + Vector2(0, cut), Vector2(half, h - cut)), Rect2(0, cut, half, h - cut))
		draw_texture_rect_region(tex, Rect2(at, Vector2(w, cut)), Rect2(0, 0, w, cut))
