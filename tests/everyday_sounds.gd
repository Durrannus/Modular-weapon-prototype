extends SceneTree
## The everyday sounds (version 181): footsteps (scripts/footsteps.gd), what a weapon sounds like (scripts/blow_sounds.gd)
## and the moments that are heard as before while they have no recording (scripts/sounds.gd `play`, `mix`).
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/everyday_sounds.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Make := preload("res://scripts/foes/make.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Steps := preload("res://scripts/footsteps.gd")
const Blows := preload("res://scripts/blow_sounds.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Sim := preload("res://scripts/sim.gd")
const Net := preload("res://scripts/net/net.gd")

class Foe extends Node2D:
	var kind := "goblin"
	var _blocked_tick := -1

class Smith extends Node2D:
	var hammer := false
	var heft := 1.0
	func _is_hammer() -> bool: return hammer
	func _heft() -> float: return heft

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _run() -> void:
	await physics_frame
	await _moments()
	await _gives_way()
	await _blows()
	_bog()
	Painter.load_kit()
	await _land()
	print("%s  everyday_sounds: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Everything that sounds now: recorded ones by their name, those made in code as "code".
func _now() -> Array:
	return root.get_children().filter(func(c): return c is AudioStreamPlayer and not c.is_queued_for_deletion()).map(func(c): return str(c.get_meta("sound", "code")))


func _quiet() -> void:
	for c in root.get_children():
		if c is AudioStreamPlayer:
			c.free()
	Sounds._on.clear()
	Sounds._next.clear()


## A moment with a recording says it; one whose file is missing keeps the sound it always had, all of it.
func _moments() -> void:
	var t := Node2D.new()
	root.add_child(t)
	var file := str(Sounds.BOOK["pick_rock"]["files"][0])
	var was = Sounds.stream("pick_rock")
	Sounds._streams[file] = null
	_quiet()
	Sounds.mix(t, "pick_rock", [["click", -5.0, 0.7], ["hit", -9.0, 0.75]])
	_check(_now() == ["code", "code"], "without its file a blow on rock keeps today's two sounds (%s)" % [_now()])
	Sounds._streams[file] = was
	for name in Sounds.BOOK:
		if str(Sounds.BOOK[name]["files"][0]).begins_with("everyday/"):
			_quiet()
			Sounds.play(t, name, "click")
			_check(_now() == [name if Sounds.has(name) else "code"], "%s is heard once, recorded if it can be (%s)" % [name, _now()])
	_quiet()
	Net.theirs = true
	Sounds.play(t, "ui_move", "click")
	_check(_now().is_empty(), "nothing of the other player's screen")
	Net.theirs = false
	t.free()
	await physics_frame


## An enemy's warning, its voice or the beep, is the clearest: what starts just after it is quieter, for a moment only.
func _gives_way() -> void:
	var t := Foe.new()
	root.add_child(t)
	var loud := func(name: String) -> float:
		_quiet()
		return Sounds.say(t, name).volume_db
	Sfx.warned = -1000
	var full: float = loud.call("hit_flesh")
	for warning in ["beep", "voice"]:
		if warning == "beep":
			Sfx.play(t, "warn")
		else:
			Sounds.say(t, "goblin_warrior_attack")
		_check(is_equal_approx(loud.call("hit_flesh"), full - Sounds.GIVE_WAY), "a blow right after an enemy's %s is quieter" % warning)
		_check(is_equal_approx(loud.call("goblin_warrior_hurt"), Sounds.level("goblin_warrior_hurt")), "a voice is not (%s)" % warning)
		_check(is_equal_approx(loud.call("player_hit"), Sounds.level("player_hit")), "nor is being struck yourself (%s)" % warning)
		for i in 20:
			await physics_frame
		_check(is_equal_approx(loud.call("hit_flesh"), full), "and a third of a second later it is itself again (%s)" % warning)
	_quiet()
	t.free()


## What is struck is told apart, and a shield that rang is the sound of the blow.
func _blows() -> void:
	var p := Smith.new()
	root.add_child(p)
	var foe := Foe.new()
	root.add_child(foe)
	for c in [["goblin", "flesh"], ["ore_mite", "stone"], ["dummy", "wood"], ["walking_stump", "wood"], ["hound", "flesh"]]:
		foe.kind = c[0]
		_check(Blows.struck([foe]) == c[1], "a %s is %s" % c)
	var soft := Foe.new()
	root.add_child(soft)
	foe.kind = "scrap_brute"
	foe._blocked_tick = Engine.get_physics_frames()
	_check(Blows.struck([foe]) == "shield" and Blows.struck([foe, soft]) == "flesh", "a blow all in the shield rings; one that also cuts somebody does not")
	_quiet()
	Blows.landed(p, [foe])
	_check(_now().is_empty() if Sounds.has("hit_metal") else _now() == ["code"], "the brute's shield speaks for itself (%s)" % [_now()])
	for c in [[1.5, "swing_heavy"], [0.8, "swing_light"]]:
		_quiet()
		p.heft = c[0]
		Blows.swung(p)
		_check(_now() == [c[1] if Sounds.has(c[1]) else "code"], "a blade of heft %s is %s" % c)
	p.hammer = true
	p.heft = 1.0
	_quiet()
	Blows.swung(p)
	Blows.landed(p, [soft])
	_check(_now() == (["swing_hammer", "hammer_flesh"] if Sounds.has("hammer_flesh") and Sounds.has("swing_hammer") else _now()), "a hammer has its own (%s)" % [_now()])
	_quiet()
	for n in [p, foe, soft]:
		n.free()
	await physics_frame


func _bog() -> void:
	_check(Steps.in_bog(Vector2(335, 30) / 1.25) == "step_water", "a foot in one of the bog's pools splashes")
	_check(Steps.in_bog(Vector2(300, 190) / 1.25) == "step_grass", "on its moss it is soft")
	_check(Steps.in_bog(Vector2(335 + 512, 30 + 1024) / 1.25) == "step_water", "and so it goes on, painting after painting")


func _land() -> void:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	for i in 5:
		await physics_frame
	_grounds(g)
	await _walk(g)
	g.queue_free()
	await physics_frame


func _grounds(g) -> void:
	var map: LandMap = g.map
	var p = g.players[0]
	var home: Vector2 = p.global_position
	var t := Vector2i((home / 32.0).floor()) + Vector2i(0, 3)
	var at := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
	var was := map.kind(t.x, t.y)
	var said := func() -> String: return Steps.on_land(map, at, g.streams, g.farm.beds)
	for c in [[LandMap.GRASS, "step_grass"], [LandMap.HEATH, "step_grass"], [LandMap.PATH, "step_path"], [LandMap.YARD, "step_path"], [LandMap.FLOOR, "step_rock"], [LandMap.SCREE, "step_scree"]]:
		map.set_kind(t.x, t.y, c[0])
		_check(said.call() == c[1], "ground %d is %s (%s)" % [c[0], c[1], said.call()])
	map.set_kind(t.x, t.y, LandMap.GRASS)
	map.laid[LandMap.key(t.x, t.y)] = Pieces.WOOD
	_check(said.call() == "step_wood", "a wooden floor is wood")
	map.laid[LandMap.key(t.x, t.y)] = Pieces.STONE
	_check(said.call() == "step_rock", "a stone one is not")
	map.laid.erase(LandMap.key(t.x, t.y))
	g.farm.beds[t] = {"p": "", "up": 0}
	_check(said.call() == "step_path", "hoed earth is earth")
	g.farm.beds.erase(t)
	map.set_kind(t.x, t.y, was)
	_check(Steps.on_land(map, g.streams.streams[0].water[0], g.streams, {}) == "step_water", "a stream is water")
	var den := Snow.centre(map)
	_check(den != Vector2.INF and _snow_round(map, den), "and round the Hound Den there is snow")
	_check(g.ground_under(p) in Steps.ON.values(), "the game asks the same (%s)" % g.ground_under(p))


func _snow_round(map: LandMap, den: Vector2) -> bool:
	for y in range(-12, 13):
		for x in range(-12, 13):
			var at := (den + Vector2(x, y)) * 32.0
			if Steps.on_land(map, at, null, {}) == "step_snow":
				return true
	return false


## How many steps are heard in `ticks` ticks of going `way`.
func _steps_in(g, way: Vector2, ticks: int) -> Array:
	var out: Array = []
	for i in ticks:
		g.players[0].input.move = way
		g.steps.last.clear()
		await physics_frame
		if g.steps.last.has(0):
			out.append(i)
	g.players[0].input.move = Vector2.ZERO
	return out


func _walk(g) -> void:
	var p = g.players[0]
	p.global_position += Vector2(0, 60)
	await _steps_in(g, Vector2.ZERO, 20)
	Sim.seed_with(7)
	var dice: int = Sim.rng.state
	_check((await _steps_in(g, Vector2.ZERO, 60)).is_empty(), "standing still makes no step")
	var steps: Array = await _steps_in(g, Vector2.DOWN, 120)
	var gaps: Array = []
	for i in range(1, steps.size()):
		gaps.append(steps[i] - steps[i - 1])
	_check(steps.size() in [5, 6, 7], "two seconds of walking is about six steps (%d)" % steps.size())
	_check(gaps.all(func(n): return n >= 17 and n <= 24), "evenly, a third of a second apart (%s)" % [gaps])
	_check(Sim.rng.state == dice, "the game's own dice were not touched")
	var file := FileAccess.get_file_as_string("res://scripts/footsteps.gd")
	_check(not file.contains("noise.gd\")") and not file.contains("Sim."), "and the animals hear no more of it than before")
	for what in ["frozen", "is_down"]:
		p.set(what, true)
		_check(not Steps.walks(p), "%s: no step" % what)
		p.set(what, false)
	p.walk_vel = Vector2(200, 0)
	p.dodge_timer = 0.1
	_check(not Steps.walks(p), "nor in a roll")
	p.dodge_timer = 0.0
	p.carried = "grabbed"
	_check(not Steps.walks(p), "nor in Rattlecrown's fist")
	p.carried = ""
