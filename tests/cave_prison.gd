extends SceneTree
## The boat's crate (scripts/cave/crate_screen.gd) and the smith's prison (scripts/cave/prison.gd): two players taking
## the same weapon, swapping, when the crate is done; the chamber, its chains that hold, the posts, and his chains
## going one by one when the guardian falls.
##   godot --headless --path . --fixed-fps 60 -s tests/cave_prison.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const TILE := 32.0

var m
var checks := 0
var fails := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _ticks(n: int) -> void:
	for k in n:
		await physics_frame


func _cave(n: int) -> void:
	if m != null:
		m.queue_free()
		await _ticks(3)
	m = load("res://scripts/cave/cave.gd").new()
	var inputs: Array = []
	for i in n:
		inputs.append(PlayerInput.make("script"))
	m.inputs = inputs
	root.add_child(m)
	await _ticks(2)
	m.ui.cut = {}
	m.ui.card_title = ""
	m.ui.fade = 0.0


func _press(i: int, what: String) -> void:
	m.players[i].input.set(what + "_pressed", true)
	await physics_frame
	m.players[i].input.set(what + "_pressed", false)


func _step(i: int, way: Vector2) -> void:
	m.players[i].input.move = way
	await _ticks(2)
	m.players[i].input.move = Vector2.ZERO
	await _ticks(2)


func _run() -> void:
	await process_frame
	await _crate()
	await _prison()
	print("RESULT: %d checks, %d failed" % [checks, fails])
	quit(0 if fails == 0 else 1)


func _crate() -> void:
	await _cave(2)
	var box = m.crate_screen
	m.stage = "crate"
	for i in 2:
		m.players[i].global_position = Vector2(13.8 + 1.5 * float(i), 62.9) * TILE
	await _ticks(2)
	_check(m.ui.prompts.size() == 1 and str(m.ui.prompts[0]["text"]) == "Search the crate", "by the crate the prompt says so")
	await _press(0, "interact")
	_check(box.is_open(0) and not box.is_open(1) and m.crate_open and box.visible, "\"use\" opens it, for the player who did")
	await _ticks(12)
	var at: Vector2 = m.players[0].global_position
	_check(m.players[0].frozen and not m.players[1].frozen, "whoever looks in stands still; the other walks on")
	await _press(1, "interact")
	await _ticks(12)
	_check(box.is_open(1), "the second player looks in too")
	await _step(0, Vector2.RIGHT)
	await _step(1, Vector2.RIGHT)
	_check(box.under(0) == "bow" and box.under(1) == "bow" and m.players[0].global_position.distance_to(at) < 2.0, "the stick moves the cursor, not the player (%s, %s)" % [box.under(0), box.under(1)])
	await _press(0, "interact")
	await _press(1, "interact")
	_check(box.held(0) == "bow" and box.held(1) == "bow", "two players take the same weapon")
	_check(m.stage == "crate", "nothing starts while somebody is still choosing")
	await _step(1, Vector2.RIGHT)
	await _press(1, "interact")
	_check(box.held(1) == "staff" and box.held(0) == "bow" and m.owned[1].has("wooden_apprentice") and not m.owned[1].has("wooden_shortbow"), "another one puts the first back")
	await _step(1, Vector2.DOWN)
	await _press(1, "interact")
	_check(box.held(1) == "staff" and box.is_open(1), "an empty slot gives nothing")
	# The mouse.
	box.told(1, ["crate", 3])
	_check(box.held(1) == "hammer", "a click on a slot takes what is in it")
	box.told(1, ["crate", 99])
	box.told(1, ["crate", "x"])
	_check(box.held(1) == "hammer" and box.is_open(1), "(nonsense does nothing)")
	box.told(1, ["crate"])
	_check(not box.is_open(1), "Esc or B closes it")
	await _press(0, "interact")
	_check(not box.is_open(0), "\"use\" on the one in your hands closes it, and does not open it again")
	await _ticks(2)
	_check(m.stage == "fight1", "both closed and armed: the first fight starts")
	_check(not m.can_look(0), "not in the middle of the fight")
	for e in get_nodes_in_group("foes"):
		if e != m.guardian:
			e.queue_free()
	m.fighting = false
	m._room_cleared()
	await _ticks(2)
	_check(m.stage == "walk2" and m.can_look(0) and m.can_take(0, "sword") and not m.can_take(0, "bow"), "afterwards you can swap again")
	m._open_crate(0)
	_check(box.is_open(0) and box.under(0) == "bow", "the cursor starts on the one you hold")
	m.players[1].global_position = Vector2(20.5, 48.0) * TILE
	await _ticks(3)
	_check(m.stage == "fight2" and not box.is_open(0) and not m.can_look(0), "once somebody is in the next room the crate is done, and shuts")
	# What is on the screen stays on it, with one player and with two.
	for i in 2:
		var c: Rect2 = box.card_rect(i)
		_check(box.left(i) >= 4.0 + 320.0 * float(i) and c.end.x <= 320.0 * float(i + 1) - 4.0, "player %d's look keeps to their half (%.0f to %.0f)" % [i + 1, box.left(i), c.end.x])


func _prison() -> void:
	await _cave(1)
	var pr = m.prison
	var p = m.players[0]
	m.armed[0] = true
	m.stage = "forge"
	await _ticks(2)
	# The chamber is floor, all of it, and one can walk in from the forge room.
	var n := 0
	for y in m.ROWS:
		for x in range(35, m.COLS):
			if m.is_floor(x, y):
				n += 1
				_check(m.Prison.holds(x, y), "floor east of the forge room is the prison's (%d, %d)" % [x, y])
	_check(n > 130, "the chamber is large (%d tiles)" % n)
	_check(m.cave_data["layout_map_px"].size() > 0 and not m.is_floor(m.COLS - 1, 11) and not m.is_floor(44, 3), "and shut in by rock")
	p.global_position = Vector2(33.0, 11.5) * TILE
	p.input.move = Vector2.RIGHT
	await _ticks(150)
	p.input.move = Vector2.ZERO
	_check(p.global_position.x > 38.5 * TILE, "the way in is open before the guardian wakes (%.1f)" % (p.global_position.x / TILE))
	_check(m.rig.limits.end.x == float(m.COLS) * TILE, "the view follows into it")
	_check(pr.chains.size() == 4 and pr.chains.all(func(c): return c["links"].size() >= 5 and float(c["lit"]) == 1.0), "four chains hold him, lit")
	# A chain that holds is in the way.
	var start := Vector2(41.6, 12.0) * TILE
	p.global_position = start
	p.input.move = Vector2.DOWN
	await _ticks(90)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y < 14.6 * TILE, "nobody walks through a chain that holds (%.1f)" % (p.global_position.y / TILE))
	_check(not m.interactables[3]["can"].call(0), "he cannot be talked to in his chains")
	# The guardian wakes: whoever is in there is brought back, and the posts stand.
	m._wake_guardian()
	await _ticks(5)
	_check(p.global_position.x < 34.5 * TILE and pr.posts_want == 1.0, "the guardian wakes: nobody is left behind the posts (%.1f)" % (p.global_position.x / TILE))
	m.min_hp = 100.0
	p.global_position = Vector2(34.0, 11.5) * TILE
	p.input.move = Vector2.RIGHT
	await _ticks(90)
	p.input.move = Vector2.ZERO
	_check(p.global_position.x < 37.0 * TILE, "and nobody walks in while he fights (%.1f)" % (p.global_position.x / TILE))
	while m.stage != "boss":
		await physics_frame
	m.guardian._apply_damage(9999999.0, false, Color.WHITE)
	await _ticks(3)
	_check(m.stage == "boss_dead" and pr.posts_want == 0.0, "he falls: the posts go down")
	while m.stage == "boss_dead":
		await physics_frame
	await _ticks(2)
	_check(m.stage == "chains" and p.frozen and m.rig.watch != Vector2.INF, "then the view goes to the smith")
	var snapped_at: Array = [-1, -1, -1, -1]
	var dark_at: Array = [-1, -1, -1, -1]
	var tick := 0
	while m.stage == "chains" and tick < 900:
		await physics_frame
		tick += 1
		for k in 4:
			if snapped_at[k] < 0 and bool(pr.chains[k]["snapped"]):
				snapped_at[k] = tick
			if dark_at[k] < 0 and float(pr.chains[k]["lit"]) <= 0.0:
				dark_at[k] = tick
	_check(dark_at[0] > 0 and dark_at[0] < dark_at[1] and dark_at[1] < dark_at[2] and dark_at[2] < dark_at[3], "the chains go dark one by one %s" % str(dark_at))
	var each := true
	for k in 4:
		each = each and snapped_at[k] >= dark_at[k]
	_check(each and snapped_at.min() > 0, "each snaps once it is dark %s" % str(snapped_at))
	_check(tick < 60 * 6, "in under six seconds (%.1f)" % (float(tick) / 60.0))
	_check(m.stage == "smith" and pr.free, "he is free")
	for k in 240:
		await physics_frame
		await process_frame
	_check(m.rig.watch == Vector2.INF and not p.frozen, "the view comes back, and so does the player")
	_check(pr.chains.all(func(c): return c["links"].all(func(l): return not l.falling and l.at.z <= 2.0)), "every link lies on the floor")
	_check(m.smith.global_position.distance_to(m.Prison.STANDS * TILE) < 20.0, "he stands in front of it")
	p.global_position = m.Prison.STANDS * TILE + Vector2(-30, 14)
	await _ticks(3)
	_check(m.ui.prompts.size() == 1 and str(m.ui.prompts[0]["text"]) == "Talk", "and can be talked to")
	# Calling the fight off in the lab leaves him where he was.
	await _cave(1)
	m.stage = "forge"
	m.start_boss("guardian")
	await _ticks(3)
	m.end_boss("guardian")
	_check(m.prison.posts_want == 0.0 and not m.prison.free, "calling the fight off opens the way again and keeps him chained")
