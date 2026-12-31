extends SceneTree
## Checks that the Highlands' own places play out the same on two computers (README, "Playing online"): one land opened
## twice, the game's dice (sim.gd) started alike and the looks' dice not, the same two players taken to the same places
## and pressing the same buttons. What every system tells of itself (`net_state`) must match all the way, and hold
## nothing but plain values.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_same.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Save := preload("res://scripts/save.gd")
const Sim := preload("res://scripts/sim.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")

const WORLD := 100007
const STAY := 420                    # ticks at each place
const SYSTEMS := ["quarry", "watchpost", "den", "gorge", "cairns", "fault", "deep", "pages", "sites", "errands"]

var fails := 0
var checks := 0


func _init() -> void:
	Save.root = "user://scratch_same_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _plain(v) -> bool:
	if v is Array:
		return v.all(func(q): return _plain(q))
	return v == null or v is bool or v is int or v is float or v is String or v is Vector2 or v is Vector2i


func _places(g) -> Array:
	var out: Array = [["quarry", (g.quarry.plan["camp"] as Vector2) * 32.0], ["watchpost", g.watchpost.middle()], ["gorge", g.gorge.great.foot],
		["cairns", g.cairns.middle], ["fault", g.fault.bowl.global_position], ["den", g.den.mouth.global_position + Vector2(0, 40)], ["deep", g.deep.home]]
	return out


func _shut(g) -> void:
	g.packs.close_all()
	for q in g.find_children("*", "", true, false):
		if "is_open" in q and q.is_open is bool and q.is_open and q.has_method("close"):
			q.close()
	paused = false


## Where every enemy and animal is and how it fares, in the order the game made them.
func _marks(g) -> Array:
	var out: Array = [Sim.rng.state]
	for e in get_nodes_in_group("foes"):
		if g.is_ancestor_of(e) and not e.is_queued_for_deletion():
			out.append([str(e.kind), e.global_position, e.hp, e.dead])
	return out


func _play(run: int) -> Array:
	seed(500 + run)
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")]
	g.world_seed = WORLD
	g.welcome = false
	g.with_events = false
	await physics_frame                 # (so both begin at the same point of a tick)
	root.add_child(g)
	for i in 4:
		await physics_frame
	Sim.seed_with(4)
	var trace: Array = []
	for place in _places(g):
		for k in 2:
			g.players[k].global_position = place[1] + Vector2(-20 + 40 * k, 30)
			g.players[k].velocity = Vector2.ZERO
		g.land.jumped()
		for i in STAY:
			for k in 2:
				var p = g.players[k]
				p.hp = p.max_hp
				p.input.move = Vector2.from_angle(float(i) * 0.03 + 2.0 * k) if i % 90 > 45 else Vector2.ZERO
				p.input.attack_pressed = i % 40 == 5 + 7 * k
				p.input.interact_pressed = i % 60 == 20 + 9 * k
			if paused:
				_shut(g)                    # (a chest or a list came up: put away at once, on both)
			await physics_frame
			if i % 20 == 0:
				var now := {}
				for name in SYSTEMS:
					now[name] = g.get(name).net_state().duplicate(true)
				now["players"] = g.players.map(func(p): return [p.global_position, p.hp] + p.unique_fx.net_state())
				now["everybody"] = _marks(g)
				trace.append([place[0], i, now])
	root.remove_child(g)
	g.queue_free()
	for i in 3:
		await physics_frame
	return trace


func _run() -> void:
	await process_frame
	# (A forest comes in when its thread is done, which two computers settle between them: tests/online_biomes.gd. Here nobody does.)
	Biomes.NEAR = -1.0
	var one := await _play(0)
	var two := await _play(1)
	var plain := true
	var moved := {}
	var parted := {}
	for n in one.size():
		for name in one[n][2]:
			var a = one[n][2][name]
			var b = two[n][2][name]
			plain = plain and _plain(a)
			if n > 0 and a != one[0][2][name]:
				moved[name] = true
			if a != b and not parted.has(name):
				if name == "everybody":
					for q in mini(a.size(), b.size()):
						if a[q] != b[q]:
							a = ["%d of %d" % [q, a.size()], a[q]]
							b = [b.size(), b[q]]
							break
				parted[name] = "at the %s, tick %d: %s and %s" % [one[n][0], one[n][1], a, b]
	_check(plain, "every place tells of itself in plain values")
	for name in one[0][2]:
		_check(not parted.has(name), "%s: the same on both%s" % [name, "" if not parted.has(name) else " (%s)" % str(parted[name]).left(700)])
	_check(moved.size() >= 6, "(and things did happen: %s)" % ", ".join(moved.keys()))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
