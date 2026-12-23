extends SceneTree
## Checks for the forge room (scripts/highlands/forge_room.gd) and breaking spare parts down (salvage.gd,
## ui/salvage_page.gd): the door leads down (and with the lab's switch at 0 it is what it was); going down and up; what
## the land makes of a player who is down there; the walls; what each thing in the room does, on keys and on a controller; the threads and the fire;
## two players coming and going by themselves; a squad that is moved; what a part gives and when it asks first.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_forge_room.gd [-- only=door|stay|things|two|salvage]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")
const Salvage := preload("res://scripts/highlands/salvage.gd")
const SalvagePage := preload("res://scripts/ui/salvage_page.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Save := preload("res://scripts/save.gd")

const TILE := 32.0
const COMMON := "cliffbone_grip~common~tin~-8"
const RARE := "recurve~rare~bronze~3"

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_forge_room_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	for i in players:
		g.inputs.append(PlayerInput.make("script"))
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	paused = false
	g.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	await process_frame
	for part in ["door", "stay", "things", "two", "salvage"]:
		if only == "" or only == part:
			await call("_" + part)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Player i presses "use" for one tick.
func _use(g, i := 0) -> void:
	g.players[i].input.interact_pressed = true
	await physics_frame
	g.players[i].input.interact_pressed = false
	await physics_frame


func _down(g, i := 0) -> void:
	g._use_forge(i)
	await _frames(40)


func _door() -> void:
	_check(ForgeRoom.ON == 1.0, "the door by the cave leads down into the forge room (Darren, 23 December: \"Replace door\")")
	ForgeRoom.ON = 0.0
	var g = _game()
	await _frames(20)
	g._use_forge(0)
	_check(g.hall.is_open and not g.room.holds(0), "with the switch off, the door opens the forge's screen where you stand")
	_check(not SalvagePage.ROW in g.hall.rows(), "and its rows are what they were")
	g.hall.close()
	_check(g.room.room == null, "nothing of the room is made")
	await _end(g)
	ForgeRoom.ON = 1.0


func _down_at(g, tile: Vector2) -> void:
	g.room.doubles[0].global_position = tile * TILE
	g.room.doubles[0].reset_physics_interpolation()


func _down_and_walk(g, way: Vector2, ticks: int) -> Vector2:
	g.players[0].input.move = way
	await _frames(ticks)
	g.players[0].input.move = Vector2.ZERO
	return g.room.doubles[0].global_position / TILE


## Going down and up, and what the land makes of it.
func _stay() -> void:
	ForgeRoom.ON = 1.0
	var g = _game()
	await _frames(20)
	var room = g.room
	var p = g.players[0]
	var at: Vector2 = p.global_position
	g._use_forge(0)
	_check(room.holds(0) and room.doubles.is_empty(), "the door: the stairs first, in the dark")
	await _frames(40)
	_check(room.doubles.size() == 1 and room.full() and room.shown.visible and room.veil.color.a == 0.0, "then the room, on the whole screen")
	_check(not p.visible and p.frozen and not p.is_in_group("player") and p.global_position == at, "the land has you standing at the door, out of sight and reach")
	_check(not room.doubles[0].is_in_group("player"), "and does not see you down there")
	p.invuln = 0.0
	await _frames(3)
	var hp: float = p.hp
	p.take_damage(30.0)
	_check(p.hp == hp, "nothing up there can hurt you")
	_check(room.doubles[0].weapon == p.weapon, "your weapon is in your hand")
	p.spirit.on_hud = true            # (what the game's bars do in a window)
	await _frames(2)
	_check(room.doubles[0].spirit.on_hud, "the forge spirit hovers by the bar down here too, and there is no second one")
	g.swap_weapon(0, "bow")
	await _frames(2)
	_check(room.doubles[0].weapon == p.weapon, "and is still yours when you change it")
	# Every way out is rock but the stairs.
	for way in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, 1).normalized(), Vector2(1, 1).normalized()]:
		_down_at(g, Vector2(20.5, 13.0))
		var end: Vector2 = await _down_and_walk(g, way, 260)
		_check(Rect2(6, 4, 29, 16).has_point(end), "walls keep you in, walking %s (%.1f, %.1f)" % [way.round(), end.x, end.y])
	_check(p.global_position == at, "and up there you have not moved a step")
	_down_at(g, ForgeRoom.LAND_AT)
	p.input.dash_pressed = true
	await _frames(2)
	p.input.dash_pressed = false
	_check(room.doubles[0].dodge_timer > 0.0, "you can dodge down there")
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _frames(10)
	p.input.attack_pressed = false
	p.input.attack_held = false
	_check(room.doubles[0].current_step < 0 and p.current_step < 0, "and nobody swings")
	room.leave(0)
	await _frames(40)
	_check(p.visible and not p.frozen and p.global_position.distance_to(at) < 2.0, "up again, where you went down")
	await _end(g)


func _things() -> void:
	ForgeRoom.ON = 1.0
	var g = _game()
	await _frames(20)
	g.owned[0] = ["wider"]
	await _down(g)
	var room = g.room
	# On keys and on a controller, each place asks and does its own thing.
	for pad in [false, true]:
		g.players[0].input.using_pad = pad
		_down_at(g, Vector2(20.5, 8.8))
		await _frames(3)
		_check(g.ui.prompts.size() == 1 and str(g.ui.prompts[0]["text"]).begins_with("The forge"), "at the forge, its prompt (%s)" % ("controller" if pad else "keys"))
		if pad:
			g.players[0].input.dash_pressed = true
			await physics_frame
			g.players[0].input.dash_pressed = false
		else:
			await _use(g)
		_check(g.hall.is_open and g.hall.view == "hall", "it opens the forge's screen")
		_check(room.doubles[0].dodge_timer <= 0.0, "with no dodge")
		g.hall.close()
		await _frames(3)
	g.players[0].input.using_pad = false
	_down_at(g, Vector2(22.9, 10.4))
	await _frames(3)
	await _use(g)
	_check(g.build_menu.is_open, "the anvil opens weapons and runes")
	g.build_menu.close()
	await _frames(4)
	_check(room.holds(0), "and closing it leaves you in the room")
	_down_at(g, Vector2(18.1, 10.4))
	await _frames(3)
	_check(g.ui.prompts.is_empty(), "the trough asks nothing of somebody with no spare part")
	g.tools.bag_of(0).add(Rarity.part_thing(COMMON), 1)
	await _frames(2)
	_check(g.ui.prompts.size() == 1 and "spare" in str(g.ui.prompts[0]["text"]), "with one in the inventory it does")
	await _use(g)
	_check(g.hall.is_open and g.hall.view == "salvage" and SalvagePage.rows(g.hall).size() == 1, "and opens on breaking it down")
	g.hall.confirm()
	_check(not COMMON in g.owned[0] and g.levels.carried(0) == int(Salvage.WORTH["common"]), "the part is gone and its Memory is carried")
	_check(g.hall.view == "hall", "nothing left: back at the forge's rows")
	g.hall.close()
	await _frames(3)
	# The prompt is where the thing is on the screen.
	_down_at(g, Vector2(20.5, 8.8))
	await _frames(60)
	var spot: Dictionary = room.spots[0]
	var there: Vector2 = room.on_screen(spot["at"] - Vector2(0, float(spot["lift"])))
	_check(g.ui._to_screen(g.ui.prompts[0]["at"]).distance_to(there) < 2.0, "a prompt stands over its own thing on the screen")
	# The threads and the fire.
	var before: float = room.fire()
	_check(room._hung == ["wider"], "the thread you have hangs on the rack")
	(g.owned[0] as Array).append("twice")
	await _frames(70)
	_check(room._hung == ["twice", "wider"] and room.fire() > before, "a new one joins it and the fire is brighter")
	_check(is_equal_approx(room.lights["forge"].energy, room.fire()), "on the forge itself")
	# The stairs.
	_down_at(g, Vector2(28.5, 4.9))
	await _frames(3)
	await _use(g)
	await _frames(40)
	_check(not room.holds(0) and g.players[0].visible and g.players[0].is_in_group("player"), "the stairs lead up again")
	_check(not room.shown.visible and g.world.visible and g.land.visible, "and the land is there")
	await _end(g)


func _two() -> void:
	ForgeRoom.ON = 1.0
	var g = _game(2)
	await _frames(20)
	var room = g.room
	var at: Vector2 = g.players[1].global_position
	await _down(g, 0)
	_check(room.pane() == Rect2(0, 0, 320, 360) and g.world.visible, "player 1 goes down: the room has the left half, the land the right")
	_check(g.rig.targets == [g.players[1]], "the land's camera is player 2's")
	g.players[1].input.move = Vector2.RIGHT
	await _frames(60)
	g.players[1].input.move = Vector2.ZERO
	await _frames(50)
	_check(g.players[1].global_position.distance_to(at) > 64.0 and room.doubles.size() == 1, "player 2 walks about up there")
	var x: float = (g.players[1].global_position.x - g.rig.camera.get_screen_center_position().x) * 0.625 + 320.0
	_check(absf(x - 480.0) < 40.0, "in the middle of their half (%d)" % x)
	_check(not room.over_map(), "their small map stays")
	# Player 2 goes far off: player 1 comes up beside them, not dragged through the hill.
	var far: Vector2 = g.map.spawn * TILE + Vector2(0, 900)
	g.players[1].global_position = far
	room.leave(0)
	await _frames(40)
	_check(g.players[0].global_position.distance_to(g.players[1].global_position) < 40.0, "coming up with the other far off, you come up beside them")
	_check(g.rig.targets.size() == 2 and g.rig.shift == Vector2.ZERO, "one screen for both again")
	for p in g.players:
		p.global_position = g.map.spawn * TILE
	await _frames(5)
	await _down(g, 1)
	_check(room.pane().position.x == 320.0 and room.over_map() and not g.charts._corner_shown(), "player 2 alone down there has the right half, and the small map gives way")
	await _down(g, 0)
	_check(room.full() and room.pane().size == Vector2(640, 360) and not g.world.visible, "with both down there the room has the screen")
	room.leave(1)
	await _frames(40)
	_check(room.holds(0) and not room.holds(1) and g.world.visible, "one goes up, the other stays")
	# A squad that is moved is up again.
	for p in g.players:
		p.global_position += Vector2(600, 0)
	await _frames(3)
	_check(not room.anybody() and g.players.all(func(p): return p.visible) and g.rig.shift == Vector2.ZERO, "a squad that is moved comes up at once")
	await _end(g)


func _salvage() -> void:
	ForgeRoom.ON = 1.0
	var g = _game()
	await _frames(20)
	var build = g.builds[0]
	g.owned[0] = ["tin_blade", "wider", RARE, COMMON]
	var list: Array = Salvage.parts(g, 0)
	_check(list.map(func(p): return p["id"]) == [COMMON, RARE], "found parts alone, the commonest first: no made part, no thread")
	_check(int(list[1]["memory"]) > int(list[0]["memory"]), "a rarer one gives more")
	build.grip = COMMON
	_check(Salvage.held_in(build, COMMON) == "sword" and Salvage.break_down(g, 0, COMMON) != "" and COMMON in g.owned[0], "a part in your weapon has to come out first")
	build.grip = "tin_grip"
	build.preset_data[1] = ["tin_blade", COMMON, "tin_pommel", [], ""]
	_check("preset B" in Salvage.preset_of(build, COMMON), "a preset that has it is named")
	build.preset_names[1] = "Boss"
	g.hall.open(0, "salvage")
	g.hall.confirm()
	_check(COMMON in g.owned[0] and "preset B (Boss)" in g.hall.note, "and the first press only warns")
	g.hall.move(0, 1)
	g.hall.move(0, -1)
	g.hall.confirm()
	_check(COMMON in g.owned[0], "moving off it and back, it warns again")
	g.hall.confirm()
	_check(not COMMON in g.owned[0], "the second press breaks it down")
	g.hall.confirm()
	_check(not RARE in g.owned[0] and g.levels.carried(0) == int(Salvage.WORTH["common"]) + int(Salvage.WORTH["rare"]), "a rare spare one goes at once")
	for rarity in ["epic", "legendary"]:
		_check(Salvage.asks({"preset": "", "rarity": rarity}) != "", "%s: it asks first" % rarity)
	g.hall.close()
	g.owned[0] = null
	_check(Salvage.parts(g, 0).is_empty(), "somebody who can fit everything has nothing to break down")
	await _end(g)
