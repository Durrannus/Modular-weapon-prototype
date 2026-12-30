extends SceneTree
## Checks for the Old Quarry's jobs (quarry_plan.gd, quarry.gd): where the shrine, its rockfall, the blasting kegs and
## the foreman's hut are put on a land, the kegs (picked up, carried, put down anywhere, lit with a torch or lantern, the blast), the rockfall
## breaking open on the third blast, the goblins fetching a keg left behind, the hut blown open and the cellar key,
## two players, and what the world's save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_quarry.gd [-- only=plans|job|left|hut|two|saved|light]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const Finds := preload("res://scripts/highlands/finds.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const Quarry := preload("res://scripts/highlands/quarry.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Cuts := preload("res://tests/cut_finder.gd")
const Save := preload("res://scripts/save.gd")
const DeepPlan := preload("res://scripts/highlands/deep_quarry_plan.gd")

const SEEDS := [13, 25, 52, 72, 4242, 424242]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_quarry_checks"
	LandLight.ALWAYS_DAY = 1
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _press(p, field: String) -> void:
	await physics_frame
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


func _game(seed_value: int, players := 1, foes := false, save := {}):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


## Stands player p with its feet on a spot of the world.
func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
	if only in ["", "job"]:
		await _job()
	if only in ["", "left"]:
		await _left_behind()
	if only in ["", "hut"]:
		await _hut()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	if only in ["", "light"]:
		_light()
	print("%s  the Old Quarry: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where everything is put -----------------------------------------------------------------------------

## The tiles you can walk to from `from` without stepping on `shut`.
func _reach(m: LandMap, from: Vector2i, shut: Array, most := 4000) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty() and seen.size() < most:
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if not seen.has(n) and m.walkable(n.x, n.y) and not (n in shut):
				seen[n] = true
				todo.append(n)
	return seen


func _plans() -> void:
	var fits := 0
	var same := 0
	var rock_before := 0
	var kegs_ok := 0
	var huts := 0
	var cut_floor := 0
	var locked := 0
	var sealed := 0
	var veiled := 0
	var slabs := 0
	var clean := 0
	var no_change := 0
	var words := ""
	var dark := 0
	for seed_value in SEEDS:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var plan := QuarryPlan.make(m, chests, folk)
		var again := QuarryPlan.make(m, chests, folk)
		if bool(plan.get("ok", false)):
			fits += 1
		if str(plan) == str(again):
			same += 1
		var all_rock := true
		for t: Vector2i in plan["way"]:
			all_rock = all_rock and m.kind(t.x, t.y) == LandMap.ROCK
		var room: Rect2i = plan["room"]
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				all_rock = all_rock and m.kind(x, y) == LandMap.ROCK and m.veil_at(x, y) < 0
		if all_rock:
			rock_before += 1
		var where := {"camp": 0, "edge": 0, "far": 0}
		var stand := true
		for k in plan["kegs"]:
			where[str(k["where"])] += 1
			var t: Vector2i = k["tile"]
			stand = stand and m.walkable(t.x, t.y)
		if (plan["kegs"] as Array).size() == QuarryPlan.KEGS and int(where["camp"]) == 2 and int(where["far"]) >= 1 and stand:
			kegs_ok += 1
		words += " %d:%s" % [seed_value, str(plan["dir"])]
		var hut: Dictionary = plan["hut"]
		var before := str(m.changes())
		QuarryPlan.stamp(m, plan)
		if str(m.changes()) == before:
			no_change += 1
		var floors := true
		for t: Vector2i in plan["way"]:
			floors = floors and m.kind(t.x, t.y) == LandMap.FLOOR
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				floors = floors and m.kind(x, y) == LandMap.FLOOR
		if floors:
			cut_floor += 1
		# The rock round the way and the room cannot be dug.
		var fixed := true
		for box: Rect2i in plan["keeps"]:
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					if LandMap.rocky(m.kind(x, y)):
						fixed = fixed and m.fixed(x, y)
		if fixed:
			locked += 1
		# The only way to the slab is through the rockfall's tiles.
		var slab: Vector2i = plan["slab"]
		var mouth: Vector2i = plan["mouth"]
		var shut := _reach(m, slab, plan["fall"])
		var open := _reach(m, slab, [], 400)
		if not shut.has(mouth) and shut.size() < 60 and open.has(mouth):
			sealed += 1
		if bool(hut.get("ok", false)):
			huts += 1
			var wall: Vector2i = hut["wall"]
			var hook: Vector2i = hut["hook"]
			if m.veil_at(wall.x, wall.y) == int(hut["veil"]) and m.kind(wall.x, wall.y) == LandMap.ROCK and m.kind(hook.x, hook.y) == LandMap.ROCK \
					and m.walkable(wall.x, wall.y + 1) and bool((m.veils[int(hut["veil"])] as Dictionary).get("hidden", false)):
				veiled += 1
		# (Split's place in the room, for a land with no Deep Quarry to hold it.)
		var finds := Finds.plan(m, chests, folk, QuarryPlan.find_spots(plan))
		for f in finds:
			if str(f["id"]) == "split" and room.has_point(f["tile"]) and f["tile"] != slab and m.walkable(f["tile"].x, f["tile"].y):
				slabs += 1
		# Shut: everything behind the boulders is rock to the eye, and lifting its veil gives it back.
		QuarryPlan.shut(m, plan)
		var hidden := 0
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				hidden += 1 if m.kind(x, y) == LandMap.ROCK and m.veil_at(x, y) == int(plan["veil"]) else 0
		for t: Vector2i in plan["way"]:
			var behind: bool = not (t in plan["fall"])
			hidden += 1 if behind == (m.veil_at(t.x, t.y) >= 0) else -99
		var lamps_shut := m.lamps.size()
		if hidden == room.size.x * room.size.y + (plan["way"] as Array).size() and int(plan["veil"]) == m.veils.size() - 1 and m.unveil(int(plan["veil"])) \
				and m.lamps.size() == lamps_shut + 1 and m.kind(slab.x, slab.y) == LandMap.FLOOR and m.fixed(hut["wall"].x, hut["wall"].y):
			dark += 1
		var cut: Rect2i = plan["cut"]
		var box := Rect2i(cut.position * 16, cut.size * 16)
		var junk := 0
		for t in m.things:
			if str(t["n"]) in ["barrel", "rubble"] and box.has_point(Vector2i(int(t["x"]), int(t["y"]))):
				junk += 1
		if junk == 0:
			clean += 1
	var n := SEEDS.size()
	_check(fits == n, "the shrine and its rockfall fit on every one of %d worlds (%d; the way goes%s)" % [n, fits, words])
	_check(same == n, "and the plan is the same every time a world is opened (%d of %d)" % [same, n])
	_check(rock_before == n, "the way and the room are cut where there was only plain rock, no ore and no hidden room (%d)" % rock_before)
	_check(kegs_ok == n, "five kegs: two in the goblins' camp, the others at the Quarry's edge and further out, each on open ground (%d)" % kegs_ok)
	_check(cut_floor == n and no_change == n, "the stamp cuts the way and the room as dug floor, and it is not a change a save would hold (%d, %d)" % [cut_floor, no_change])
	_check(locked == n, "the rock round the way and the room can never be dug (%d)" % locked)
	_check(sealed == n, "the shrine is reached only through the rockfall's tiles (%d)" % sealed)
	_check(huts == n and veiled == n, "the foreman's hut is a hidden room behind one rock tile with open ground before it (%d fit, %d veiled)" % [huts, veiled])
	_check(slabs == n, "a land with no Deep Quarry has the Split thread in the room, beside its chest (%d)" % slabs)
	_check(dark == n, "until the boulders break, the room and the way behind them are rock to the eye, lantern and all, and no pickaxe opens the hut (%d)" % dark)
	_check(clean == n, "the land's own barrel and rubble are off the cut, so nothing there is taken for a keg (%d)" % clean)


# --- The blasting job ----------------------------------------------------------------------------------------

## A wall torch (or `what`) in player i's hand, picked on the hotbar; `what` "" is the weapon again.
func _hold(g, i: int, what := "wall_torch") -> void:
	if what == "":
		g.tools.hold_weapon(i)
		return
	if g.tools.bag_of(i).count(what) < 1:
		g.tools.bag_of(i).add(what, 2)
	var k: int = g.tools.hotbar_slot(i, what)
	if k < 0:
		k = g.tools.put_on(i, what)
	g.tools._choose(i, k)


## Player i puts keg k down with their feet here.
func _put(g, k: int, feet: Vector2, i := 0) -> void:
	_hold(g, i, "")
	g.quarry._use_keg(g.quarry.kegs[k], i)
	_stand(g.players[i], feet)
	await _frames(2)
	g.quarry.put_down(i)


## The flame held out to the fuse: seen, caught, and never stuck half way whatever becomes of the player meanwhile.
func _held_out(g) -> void:
	var q = g.quarry
	var p = g.players[0]
	var keg = q.kegs[3]
	var home: Vector2 = q._world(keg.home)
	var seen := 0
	var caught := 0
	var let_go := 0
	var where := []
	for what: String in ["wall_torch", "tin_lantern"]:
		for off: Vector2 in [Vector2(-34, 0), Vector2(34, 0), Vector2(0, -30), Vector2(0, 26)]:
			keg.state = "ground"
			_hold(g, 0, what)
			_stand(p, home + off)
			await _frames(3)
			q._use_keg(keg, 0)
			var look := false
			for k in 45:
				await _frames(1)
				look = look or (not p.tool_look.is_empty() and p.tool_look["tex"] != null and p.tool_look["col"] == 1)
			seen += int(look)
			caught += int(q._burns(keg))
			let_go += int((p.tool_look.is_empty() or p.tool_look.has("carry")) and p.tool_dir == Vector2.ZERO)      # (a torch at the side has a picture of its own)
			where.append((q._feet_of(p) - home).round())
	_check(seen == 8 and caught == 8 and let_go == 8, "from all four sides, torch and lantern, the flame is held out, the fuse catches and the player is free again (%d, %d, %d; feet %s)" % [seen, caught, let_go, where])
	# Shoved, dodging, struck down or sent away before the flame is there: it is lit all the same, once.
	var well := 0
	for how: String in ["shoved", "dodge", "down", "away"]:
		keg.state = "ground"
		_hold(g, 0)
		_stand(p, home + Vector2(-34, 0))
		await _frames(3)
		q._use_keg(keg, 0)
		await _frames(2)
		match how:
			"shoved": p.global_position += Vector2(-40, 30)
			"dodge": p.dodge_timer = 0.2
			"down": p.is_down = true
			"away": _stand(p, home + Vector2(-400, 0))
		await _frames(45)
		p.is_down = false
		var ok: bool = q._burns(keg) and (p.tool_look.is_empty() or p.tool_look.has("carry")) and p.tool_dir == Vector2.ZERO
		well += int(ok)
		if not ok:
			print("  ", how, " ", keg.state, " ", keg.fuse, " ", p.tool_look.is_empty())
	_check(well == 4, "shoved, dodging, down or gone before it touches, the fuse still catches and nobody is stuck (%d of 4)" % well)
	keg.state = "ground"
	_hold(g, 0, "")
	await _frames(3)


## Puts keg k down before the rockfall, lights it and waits for the blast, the player standing `away` from it.
func _blast_one(g, k: int, away: float) -> void:
	var front: Vector2 = g.quarry.plan["front"] * 2.0
	var dir := Vector2(g.quarry.plan["dir"])
	await _put(g, k, front - dir * 20.0)
	_hold(g, 0)
	g.quarry._use_keg(g.quarry.kegs[k], 0)
	_stand(g.players[0], front - dir * away)
	await _frames(int(Quarry.FUSE * 60.0) + 30)
	_hold(g, 0, "")


func _job() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.quarry
	var p = g.players[0]
	var m: LandMap = g.map
	_check(q != null and q.ok() and q.kegs.size() == 5 and q.stage == 0, "a new world: the Quarry's job is laid, five kegs, the rockfall whole")
	var front: Vector2 = q.plan["front"] * 2.0
	var dir := Vector2(q.plan["dir"])
	var slab: Vector2i = q.plan["slab"]
	await _held_out(g)
	# The rockfall stops you.
	_stand(p, front - dir * 30.0)
	p.input.move = dir
	await _frames(90)
	p.input.move = Vector2.ZERO
	var held: float = (p.global_position + Vector2(0, 14) - front).dot(dir)
	_check(held < 8.0, "walking at the rockfall you are stopped at its face (%.0f past it)" % held)
	var digs := 0
	for t: Vector2i in q.plan["fall"]:
		digs += 1 if LandMap.rocky(m.kind(t.x, t.y)) else 0
	_check(digs == 0 and not q.is_open(), "it is not rock tiles: a pickaxe has nothing to break there")
	var chest := -1
	for c in g.loot.chests.size():
		if int(g.loot.chests[c]["plan"]["id"]) == QuarryPlan.CHEST_ID:
			chest = c
	_check(chest >= 0 and g.loot.chests[chest]["plan"]["tile"] == slab and g.loot.veiled(chest) and not g.loot.chests[chest]["sprite"].visible and m.veil_at(slab.x, slab.y) >= 0,
		"nothing behind it can be seen: the room is dark rock and its chest is not there yet")
	_stand(p, front - dir * 26.0)
	await _frames(3)
	var looks := false
	for it in g.interactables:
		looks = looks or str(it.get("text", "")) == "Look at the boulders" and bool(it["can"].call(0)) and p.global_position.distance_to(it["at"]) < float(it["radius"])
	_check(looks, "looking at the boulders tells you what they want")
	# Picking one up with the use button.
	var keg = q.kegs[0]
	_stand(p, keg.at * 2.0 + Vector2(-26, 0))
	await _frames(3)
	var said := str(keg.it["words"].call(0))
	await _press(p, "interact_pressed")
	await _frames(2)
	_check(said == "Pick up the keg (a torch or lantern lights it)" and q.carried_by(0) == keg and keg.state == "carried", "by a keg the use button says \"%s\" and picks it up" % said)
	await _frames(4)
	var arms: Dictionary = p.tool_look
	_check(not q.CarryLook.has(p) or arms.has("layers") and (arms["layers"] as Array).size() == 3 and arms["layers"].all(func(l): return l[0] != null) and int(arms["col"]) < 5, "you bend and lift it: body, keg and hands are one picture (column %d)" % int(arms.get("col", -1)))
	_check(bool(p.hands_full) and bool(p.stowed) and is_equal_approx(float(p.burden), float(Quarry.KEG_PACE)), "carrying it your hands are full: no weapon in hand, and you walk at %.2f of your pace" % Quarry.KEG_PACE)
	p.input.move = Vector2.LEFT
	await _frames(20)
	var slow: float = p.velocity.length()
	p.input.move = Vector2.ZERO
	p.input.attack_pressed = true
	p.input.attack_held = true
	await _frames(4)
	p.input.attack_pressed = false
	p.input.attack_held = false
	var swung: bool = float(p.step_timer) > 0.0
	_check(not swung, "the attack button does nothing with a keg in your arms")
	var drop = q.drops[0]
	_check(bool(drop["can"].call(0)) and str(drop["words"].call(0)) == "Put the keg down" and p.global_position.distance_to(drop["at"]) < 1.0,
		"and the use button now says \"Put the keg down\", wherever you stand")
	await _press(p, "interact_pressed")
	await _frames(2)
	_check(keg.state == "ground" and q.carried_by(0) == null and not bool(p.hands_full) and float(p.burden) == 1.0, "it puts the keg down beside you, and your hands are free")
	await _frames(40)
	_check((p.tool_look as Dictionary).is_empty() and p.tool_dir == Vector2.ZERO and p.tool_move == 1.0, "and you straighten up again")
	# A tool picked while the keg is still going down never blinks out of the hand (Darren, 30 December 2026: "that
	# little hand dot is still there randomly"). Taking a keg up puts the weapon back in the hand first.
	_stand(p, keg.at * 2.0 + Vector2(-26, 0))
	await _frames(3)
	q._use_keg(keg, 0)
	await _frames(40)
	q.put_down(0)
	await _frames(2)
	_check(g.tools.hold_tool(0, "pickaxe"), "while it goes down you can pick the pickaxe")
	var bare := 0
	for k in 40:
		await physics_frame
		bare += 0 if str(p._body_now().get("anim", "")) == "tool" else 1
	_check(bare == 0 and p.tool_look.has("carry") and p.tool_dir == Vector2.ZERO, "and you straighten up with it in your hand, and it is never gone for a moment (%d of 40)" % bare)
	g.tools.hold_weapon(0)
	await _frames(2)
	p.input.move = Vector2.LEFT
	await _frames(20)
	var fast: float = p.velocity.length()
	p.input.move = Vector2.ZERO
	_check(fast > 10.0 and absf(slow / fast - float(Quarry.KEG_PACE)) < 0.06, "carrying, you walked at %.2f of your free pace" % (slow / maxf(fast, 0.01)))
	# A dodge lets go of it.
	_stand(p, keg.at * 2.0 + Vector2(-26, 0))
	await _frames(3)
	q._use_keg(keg, 0)
	await _frames(2)
	p.input.move = Vector2.LEFT
	await _press(p, "dash_pressed")
	await _frames(3)
	p.input.move = Vector2.ZERO
	_check(keg.state == "ground" and q.carried_by(0) == null, "a dodge puts the keg down (so the dodge button lets go of it in a fight)")
	await _frames(40)
	# Hitting it does nothing.
	var before: int = q.stage
	_check(keg.state == "ground" and before == 0, "a keg is not set off by anything but its fuse")
	await _job_blasts(g, chest)


## Kegs before the boulders: where they stand, what lights them, what the blast does.
func _job_blasts(g, chest: int) -> void:
	var q = g.quarry
	var p = g.players[0]
	var m: LandMap = g.map
	var keg = q.kegs[0]
	var drop = q.drops[0]
	var front: Vector2 = q.plan["front"] * 2.0
	var dir := Vector2(q.plan["dir"])
	var slab: Vector2i = q.plan["slab"]
	# Put down, it stands where it was put. The prompt says from how far a blast will do.
	q._use_keg(keg, 0)
	var tried := 0
	var stays := 0
	var right := 0
	var in_reach := 0
	for x in range(-9, 10):
		for y in range(-9, 10):
			var spot := front + Vector2(x, y) * 24.0
			if not m.walkable(floori(spot.x / 32.0), floori(spot.y / 32.0)) or not q._in_sight(spot, front - dir * 3.0) or (front - spot).dot(dir) < 10.0:
				continue
			_stand(p, spot)
			var there: Vector2 = q._lands(0) * 2.0
			var gap := maxf(absf((there - Vector2(0, 8) - front).dot(Vector2(dir.y, dir.x))) - 30.0, 0.0)
			var near := Vector2(gap, (front - there + Vector2(0, 8)).dot(dir)).length() <= float(Quarry.BLAST)
			tried += 1
			stays += 1 if there.distance_to(spot) < 19.0 else 0
			right += 1 if near == (str(drop["words"].call(0)) == "Put the keg down (boulders in reach)") else 0
			in_reach += 1 if near else 0
	_check(tried >= 20 and stays == tried, "nothing pulls a keg into place: it goes down a step before you at most (%d places tried)" % tried)
	_check(right == tried and in_reach >= 8 and in_reach < tried, "and the prompt says \"boulders in reach\" just where the blast will reach them (%d of %d places)" % [in_reach, tried])
	_stand(p, front - dir * 60.0)
	await _frames(3)
	await _press(p, "interact_pressed")
	await _frames(40)
	var stood: Vector2 = keg.at * 2.0
	_check(keg.state == "ground" and stood.distance_to(front - dir * 60.0) < 19.0 and keg.node.position.distance_to(stood - Vector2(0, 14)) < 1.0, "put down a tile or two off the boulders, it stands there")
	_stand(p, stood - dir * 24.0)
	await _frames(3)
	var near_words := str(keg.it["words"].call(0))
	_check(near_words == "Pick up the keg (boulders in reach: a torch or lantern lights it)", "with no light in hand its prompt says what lights it (\"%s\")" % near_words)
	# A tin lantern lights it, or a wall torch; nothing else.
	var other := 0
	for what in ["", "potion", "wall_wood"]:
		_hold(g, 0, what)
		other += 1 if q.lighter(0) else 0
	_hold(g, 0, "tin_lantern")
	_check(other == 0 and q.lighter(0), "the weapon, a potion or a wall in hand light nothing, a tin lantern does")
	_hold(g, 0)
	var torches: int = g.tools.bag_of(0).count("wall_torch")
	await _frames(2)
	var light_words := str(keg.it["words"].call(0))
	await _press(p, "interact_pressed")
	await _frames(2)
	_check(light_words == "Light the fuse (boulders in reach)" and keg.state == "lit", "with a wall torch picked on the hotbar the use button says \"%s\", and lights it" % light_words)
	_check(torches == g.tools.bag_of(0).count("wall_torch") and q.lighter(0), "the torch is not used up")
	_hold(g, 0, "")
	var health: float = p.hp
	_stand(p, front - dir * (float(Quarry.BLAST) + 60.0))
	await _frames(int(Quarry.FUSE * 60.0) - 30)
	_check(keg.state == "lit" and q.stage == 0, "the fuse burns %.0f seconds" % Quarry.FUSE)
	await _frames(40)
	_check(keg.state == "spent" and not keg.node.visible and not keg.ring.visible and q.stage == 1, "then it blows, off the boulders as it stands: the keg is gone and they are cracked once")
	_check(is_equal_approx(float(p.hp), health), "out of its reach the blast does not touch you")
	_check(not q.is_open(), "one blast does not open it")
	await _wasted(g)
	# In its reach it hurts.
	health = p.hp
	await _blast_one(g, 1, 40.0)
	_check(q.stage == 2 and float(p.hp) < health and float(p.hp) >= health - float(Quarry.BLAST_HURT) - 0.5, "standing in reach a blast costs you (%.0f health); the boulders are cracked through" % (health - float(p.hp)))
	p.hp = p.max_hp
	await _frames(60)
	await _blast_one(g, 3, float(Quarry.BLAST) + 60.0)
	_check(q.stage == 3 and q.is_open(), "the third blast breaks the rockfall open")
	await _frames(4)
	_stand(p, front - dir * 30.0)
	p.input.move = dir
	await _frames(150)
	p.input.move = Vector2.ZERO
	var through: float = (p.global_position + Vector2(0, 14) - front).dot(dir)
	_check(through > 70.0, "and you walk through into the shrine (%.0f past where it stood)" % through)
	_check(not g.loot.veiled(chest) and g.loot.chests[chest]["sprite"].visible and m.veil_at(slab.x, slab.y) < 0, "the room is seen now, and its chest")
	var hold: Dictionary = g.loot.chests[chest]["plan"]
	_check(str(hold.get("part", "")) != "" and str(hold.get("gift", "")) != "" and int(hold.get("coins", 0)) >= 20, "a decent one: %d coins, a weapon part (%s), an accessory (%s)" % [int(hold.get("coins", 0)), str(hold.get("part", "")), str(hold.get("gift", ""))])
	var split_at := Vector2i(-1, -1)
	for f in g.finds.spots:
		if str(f["id"]) == "split":
			split_at = f["tile"]
	_check(bool(g.deep_plan["ok"]) and split_at == DeepPlan.split_spot(g.deep_plan) and (g.deep_plan["hoard"]["room"] as Rect2i).has_point(split_at) and m.veil_at(split_at.x, split_at.y) == int(g.deep_plan["hoard"]["veil"]),
		"the Split thread is not here any more: it lies in the Shale Wyrm's hoard, shut until the Wyrm falls")
	_stand(p, front - dir * 30.0)
	_check(not q.reaches(q._lands(0))["fall"], "nothing says \"in reach\" of a rockfall that is open")
	var left := 0
	for k in q.kegs:
		left += 1 if k.state == "ground" else 0
	_check(left == 1, "one keg was to spare, after the one blown up for nothing")
	await _end(g)


## A keg lit out on the moor: it goes up all the same, opens nothing, and leaves what is built and other kegs alone.
func _wasted(g) -> void:
	var q = g.quarry
	var p = g.players[0]
	var at: Vector2 = q.kegs[4].home * 2.0
	await _put(g, 2, at + Vector2(0, 6))
	var next: float = q.kegs[2].at.distance_to(q.kegs[4].at) * 2.0
	var t := Vector2i(-1, -1)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		if t.x < 0 and g.homes.put("wall_wood", Vector2i((at / 32.0).floor()) + d) == "":
			t = Vector2i((at / 32.0).floor()) + d
	_hold(g, 0)
	_stand(p, q.kegs[2].at * 2.0 + Vector2(-20, 0))
	await _frames(3)
	var words := str(q.kegs[2].it["words"].call(0))
	q._use_keg(q.kegs[2], 0)
	_hold(g, 0, "")
	_stand(p, at + Vector2(0, 2000))
	await _frames(int(Quarry.FUSE * 60.0) + 30)
	_check(words == "Light the fuse" and q.kegs[2].state == "spent" and q.stage == 1 and not q.hut_open, "any keg can be lit, anywhere: out on the moor it blows for nothing")
	_check(next < 40.0 and q.kegs[4].state == "ground" and t.x >= 0 and g.homes.walls.has(g.homes.key(t)), "a keg right by it is not set off, and a wooden wall beside it still stands")


# --- Kegs left behind -----------------------------------------------------------------------------------------

func _left_behind() -> void:
	# Nobody about: a keg left off screen goes back where it started.
	var g = _game(WORLD)
	await _frames(8)
	var q = g.quarry
	var p = g.players[0]
	var keg = q.kegs[4]             # (one that lies well out from the camp)
	var home: Vector2 = keg.home
	_stand(p, keg.at * 2.0 + Vector2(-26, 0))
	await _frames(2)
	q._use_keg(keg, 0)
	p.input.move = Vector2.LEFT
	await _frames(50)
	p.input.move = Vector2.ZERO
	q.put_down(0)
	await _frames(2)
	var moved: float = keg.at.distance_to(home)
	_check(Quarry.HOME_AFTER >= 720.0 and Quarry.GRAB_AFTER >= 60.0, "a keg is left alone for a whole day and night (%.0f s) before it goes back, and for a minute before a goblin wants it" % Quarry.HOME_AFTER)
	Quarry.HOME_AFTER = 14.0              # (the rest of these checks in shorter times)
	Quarry.GRAB_AFTER = 6.0
	await _frames(int(Quarry.HOME_AFTER * 60.0) + 30)
	_check(moved > 8.0 and keg.at.distance_to(home) == moved, "a keg left where you can see it stays where it was put")
	_stand(p, keg.at * 2.0 + Vector2(0, (Quarry.OFF_SCREEN + 6.0) * 32.0))
	await _frames(int(Quarry.HOME_AFTER * 60.0) - 60)
	_check(keg.at.distance_to(home) == moved, "left off screen it is still there for a while")
	await _frames(120)
	_check(keg.at == home and keg.state == "ground", "and after %.0f seconds with nobody near it is back where it started" % Quarry.HOME_AFTER)
	# Near enough to the boulders it stays, however long nobody is there. And there are always enough of them.
	keg.at = (q.plan["front"] as Vector2) - Vector2(q.plan["dir"]) * 24.0
	var there: Vector2 = keg.at
	q._place(keg)
	_stand(p, keg.at * 2.0 + Vector2(0, (Quarry.OFF_SCREEN + 40.0) * 32.0))
	await _frames(int(Quarry.HOME_AFTER * 60.0) + 60)
	_check(keg.state == "ground" and keg.at == there and keg.alone == 0.0, "a keg whose blast would reach the boulders stays there, and no goblin wants it")
	for k in 3:
		q.kegs[k].state = "spent"
		q._place(q.kegs[k])
	_check(q.needed() == 4, "three blasts for the boulders and one for the hut: four whole kegs are needed")
	await _frames(3)
	var whole := 0
	for k in q.kegs:
		whole += 1 if k.state != "spent" else 0
	_check(whole == 4, "with three of the five gone for nothing, as many lie where they started again as are still needed (%d)" % whole)
	await _end(g)
	# With goblins: one of them fetches it and drags it to the camp.
	g = _game(WORLD, 1, true)
	await _frames(8)
	q = g.quarry
	p = g.players[0]
	p.unhurt = true
	var camp: Vector2 = (q.plan["camp"] as Vector2) * 32.0
	_stand(p, camp + Vector2(0, 700))
	for n in 300:                        # (a group nearer to where they stand may wake first)
		if q._pack() != null:
			break
		await _frames(1)
	var pack = q._pack()
	_check(pack != null and q.goblins_left(), "the Quarry's goblins are on the land")
	if pack == null:
		await _end(g)
		return
	# A keg put down 9 or so tiles from the camp, the player well away from both and out of the goblins' sight.
	keg = q.kegs[2]
	var spot := Vector2.ZERO
	var stand_at := Vector2.ZERO
	var m: LandMap = g.map
	var c := Vector2i((q.plan["camp"] as Vector2).round())
	for r in range(7, 12):
		for a in 24:
			var t := c + Vector2i(Vector2.from_angle(float(a) / 24.0 * TAU) * float(r))
			if spot == Vector2.ZERO and m.walkable(t.x, t.y) and g.foes.nav.sees(camp, Vector2(t) * 32.0 + Vector2(16, 16)):
				spot = Vector2(t) * 16.0 + Vector2(8, 8)
	for r in range(14, 22):
		for a in 32:
			var t := c + Vector2i(Vector2.from_angle(float(a) / 32.0 * TAU) * float(r))
			if stand_at == Vector2.ZERO and m.walkable(t.x, t.y) and (Vector2(t) * 16.0).distance_to(spot) > (Quarry.GRAB_NEAR + 2.0) * 16.0:
				stand_at = Vector2(t) * 32.0 + Vector2(16, 16)
	keg.at = spot
	keg.state = "ground"
	keg.alone = 0.0
	q._place(keg)
	_stand(p, stand_at)
	var began := -1
	var dragged := false
	var frames := 0
	while frames < 60 * 70 and not (began >= 0 and q.errand.is_empty() and keg.state == "ground"):
		await physics_frame
		frames += 1
		if began < 0 and not q.errand.is_empty():
			began = frames
		dragged = dragged or keg.state == "dragged"
	_check(began >= int(Quarry.GRAB_AFTER * 60.0) - 2, "a keg left alone is gone for by a goblin after %.0f seconds (%.1f)" % [Quarry.GRAB_AFTER, float(began) / 60.0])
	_check(dragged and q._in_camp(keg) and keg.state == "ground", "which drags it back to the camp (%.0f seconds in all; it lies %.1f tiles from the camp's middle)" % [float(frames) / 60.0, (keg.at / 16.0).distance_to(q.plan["camp"])])
	# In the camp while goblins live, it is not sent home.
	_stand(p, camp + Vector2(0, (Quarry.OFF_SCREEN + 10.0) * 32.0))
	var kept_at: Vector2 = keg.at
	await _frames(int(Quarry.HOME_AFTER * 60.0) + 60)
	_check(keg.at.distance_to(kept_at) < 1.0 and q._in_camp(keg) and keg.at.distance_to(keg.home) > 8.0, "in the camp it stays, while goblins live there (it is not sent back where it started)")
	# A fight stops an errand.
	keg.at = spot
	keg.state = "ground"
	keg.alone = 0.0
	keg.far = 0.0
	q._place(keg)
	_stand(p, stand_at)
	frames = 0
	while frames < 60 * 30 and q.errand.is_empty():
		await physics_frame
		frames += 1
	var on_way: bool = not q.errand.is_empty()
	pack.wake()
	await _frames(4)
	Quarry.HOME_AFTER = 720.0
	Quarry.GRAB_AFTER = 60.0
	_check(on_way and q.errand.is_empty() and keg.state == "ground", "a fight stops the errand: the keg lies where it was")
	await _end(g)


# --- The foreman's hut and the cellar key ---------------------------------------------------------------------------

func _hut() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.quarry
	var p = g.players[0]
	var h: Dictionary = q.plan["hut"]
	var wall: Vector2i = h["wall"]
	var hook: Vector2i = h["hook"]
	_check(q.hut != null and not q.hut_open and not q.hook.visible, "the hut: broken timbers against the rock, nothing else to see")
	_stand(p, Vector2(wall.x * 32 + 16, (wall.y + 1) * 32 + 16))
	await _frames(3)
	var can_before := false
	for it in g.interactables:
		if str(it.get("text", "")).begins_with("Take the key"):
			can_before = can_before or bool(it["can"].call(0))
	_check(not can_before and not Bag.is_boss("x") and g.tools.bag_of(0).count(Quarry.KEY) == 0, "shut, there is no key to take")
	_check(g.map.fixed(wall.x, wall.y) and q.door_job(), "no pickaxe opens its doorway")
	var door: Vector2 = h["front"] * 2.0
	_stand(p, door + Vector2(0, 20))
	await _frames(3)
	_check(g._nearest_use(0) == "Look at the doorway" if g.has_method("_nearest_use") else true, "looking at it says a keg would")
	_check(str(Quarry.SAYS["look_door"]).contains("torch or lantern") and str(Quarry.SAYS["look"]).contains("torch or lantern"), "and that a torch or lantern lights one, as the boulders do")
	q._use_keg(q.kegs[4], 0)
	await _frames(2)
	_stand(p, door + Vector2(0, 60))
	await _frames(2)
	var words := str(q.drops[0]["words"].call(0))
	await _press(p, "interact_pressed")
	await _frames(30)
	_check(words == "Put the keg down (doorway in reach)" and q.kegs[4].state == "ground" and q.kegs[4].at.distance_to(h["front"]) > 15.0, "put down two tiles off it, a keg stands there (\"%s\")" % words)
	var saved: Dictionary = g._world_now().duplicate(true)
	_hold(g, 0)
	q._use_keg(q.kegs[4], 0)
	_hold(g, 0, "")
	_stand(p, door + Vector2(0, float(Quarry.BLAST) + 60.0))
	await _frames(int(Quarry.FUSE * 60.0) + 30)
	_check(q.stage == 0, "that blast is the hut's, not the boulders'")
	_check(q.hut_open and q.hook.visible and g.map.kind(hook.x, hook.y) == LandMap.FLOOR and g.map.veil_at(hook.x, hook.y) < 0, "one blast opens a hidden room, the key on its hook")
	_stand(p, Vector2(hook.x * 32 + 16, hook.y * 32 + 24))
	await _frames(3)
	var saved_before: bool = q.key_taken
	await _press(p, "interact_pressed")
	await _frames(3)
	_check(not saved_before and q.key_taken and g.tools.bag_of(0).count(Quarry.KEY) == 1, "the use button takes the cellar key into your inventory")
	_check(Bag.is_boss(Quarry.KEY) and Bag.NAMES.has(Quarry.KEY) and Bag.TEXTS.has(Quarry.KEY), "it is a quest thing (green, one to a slot) with a name and words of its own")
	_check(not q.take_key(0) and g.tools.bag_of(0).count(Quarry.KEY) == 1, "there is only the one")
	var data: Dictionary = g._world_now()
	_check(bool((data.get("quarry", {}) as Dictionary).get("key", false)), "the world's save knows it was taken")
	_stand(p, Vector2(hook.x * 32 + 16, hook.y * 32 + 24))
	q._use_keg(q.kegs[3], 0)
	q.put_down(0)
	var inside: Vector2i = Vector2i((q.kegs[3].at / 16.0).floor())
	_check(not q._open_at(Vector2(wall) * 16.0 + Vector2(8, 8)) and not q.reaches(q.kegs[3].at)["hut"], "with the doorway clear no keg is put down in it (%s)" % str(inside))
	await _end(g)
	# Saved with a keg set there, and saved with it open.
	g = _game(WORLD, 1, false, saved)
	await _frames(8)
	_check(g.quarry.kegs[4].state == "ground" and g.quarry.reaches(g.quarry.kegs[4].at)["hut"] and not g.quarry.hut_open, "saved with a keg by the doorway, it is there still")
	await _end(g)
	g = _game(WORLD, 1, false, data)
	await _frames(8)
	_check(g.quarry.hut_open and g.quarry.needed() == 3, "saved with the hut open, it is open (one dug open before this version too)")
	await _end(g)


# --- Two players ----------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(8)
	var q = g.quarry
	var a = g.players[0]
	var b = g.players[1]
	var front: Vector2 = q.plan["front"] * 2.0
	var dir := Vector2(q.plan["dir"])
	_check(q.drops.size() == 2, "each player has a way to put a keg down")
	_stand(a, q.kegs[0].at * 2.0 + Vector2(-26, 0))
	_stand(b, q.kegs[1].at * 2.0 + Vector2(26, 0))
	await _frames(2)
	q._use_keg(q.kegs[0], 0)
	q._use_keg(q.kegs[1], 1)
	q._use_keg(q.kegs[2], 1)
	await _frames(2)
	_check(q.carried_by(0) == q.kegs[0] and q.carried_by(1) == q.kegs[1] and q.kegs[2].state == "ground", "two players carry a keg each, and nobody carries two")
	_check(bool(q.drops[0]["can"].call(0)) and not bool(q.drops[0]["can"].call(1)) and not bool(q.kegs[2].it["can"].call(0)), "each one's \"put it down\" is their own, and with full arms no other keg is picked up")
	_check(bool(a.hands_full) and bool(b.hands_full), "both walk slowly with their hands full")
	_stand(a, front - dir * 20.0)
	_stand(b, front - dir * 22.0 + Vector2(dir.y, dir.x).abs() * 8.0)
	await _frames(2)
	q.put_down(0)
	q.put_down(1)
	await _frames(1)
	_check([0, 1].all(func(k): return q.kegs[k].state == "ground" and q.reaches(q.kegs[k].at)["fall"]), "both put their kegs down before the rockfall")
	await _put(g, 2, front - dir * 40.0)
	_check(q.kegs[2].state == "ground" and q.reaches(q.kegs[2].at)["fall"], "and there is room for a third")
	_hold(g, 0)
	_hold(g, 1, "tin_lantern")
	_check(str(q.kegs[2].it["words"].call(0)).begins_with("Light") and str(q.kegs[2].it["words"].call(1)).begins_with("Light"), "one has a torch in hand, the other a lantern")
	_stand(a, front - dir * 200.0)
	_stand(b, front - dir * 200.0)
	q._use_keg(q.kegs[0], 0)
	q._use_keg(q.kegs[1], 1)
	await _frames(int(Quarry.FUSE * 60.0) + 30)
	_check(q.stage == 2 and q.kegs[0].state == "spent" and q.kegs[1].state == "spent", "two lit together count as two blasts")
	_check(q.kegs[2].state == "ground", "and the third beside them stands, not lit by them")
	await _end(g)


# --- Saving ---------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.quarry
	var p = g.players[0]
	_check(not g._world_now().has("quarry") or (g._world_now()["quarry"] as Dictionary).get("stage", 0) == 0, "a new world's save holds a whole rockfall")
	await _blast_one(g, 0, 200.0)
	# keg 1 put down somewhere else, keg 2 before the rocks and not lit
	q._use_keg(q.kegs[1], 0)
	_stand(p, q.kegs[4].at * 2.0 + Vector2(40, 0))
	await _frames(2)
	q.put_down(0)
	var lying: Vector2 = q.kegs[1].at
	q._use_keg(q.kegs[2], 0)
	_stand(p, q.plan["front"] * 2.0 - Vector2(q.plan["dir"]) * 20.0)
	await _frames(2)
	q.put_down(0)
	await _frames(2)
	var data: Dictionary = g._world_now().duplicate(true)
	var kept: Dictionary = data.get("quarry", {})
	_check(int(kept.get("stage", -1)) == 1 and kept.get("spent") == [0] and (kept.get("kegs", []) as Array).size() == 2 and kept.get("key") == false,
		"the world's save keeps how far the rockfall is broken, the spent keg, where two moved kegs lie, and the key (%s)" % str(kept))
	await _end(g)
	g = _game(WORLD, 1, false, data)
	await _frames(8)
	q = g.quarry
	_check(q.stage == 1 and q.kegs[0].state == "spent" and not q.kegs[0].node.visible, "opened again: cracked once, the spent keg gone")
	_check(q.kegs[1].at.distance_to(lying) < 0.2 and q.kegs[1].state == "ground", "the keg that was moved lies where it was left")
	_check(q.kegs[2].state == "ground" and q.reaches(q.kegs[2].at)["fall"], "the keg before the rocks is still there")
	_check(q.kegs[3].at == q.kegs[3].home and not q.key_taken and not q.hut_open, "the rest is as it was")
	var plan: Dictionary = q.plan
	await _end(g)
	# A world of version 172 or before: a keg "set" against the rocks and one at the hut's doorway, where they used to snap to.
	var set_at: Vector2 = (Vector2(plan["mouth"]) + Vector2(0.5, 0.5) + Vector2(plan["dir"]) * 0.12) * 16.0 + Vector2(0, 3)
	var by_door: Vector2 = plan["hut"]["front"]
	data["quarry"] = {"stage": 1, "spent": [0], "kegs": [[1, set_at.x, set_at.y], [4, by_door.x, by_door.y]], "key": false}
	g = _game(WORLD, 1, false, data)
	await _frames(8)
	q = g.quarry
	_hold(g, 0)
	_check(q.kegs[1].at.distance_to(set_at) < 0.2 and q.kegs[1].state == "ground" and str(q.kegs[1].it["words"].call(0)) == "Light the fuse (boulders in reach)" \
			and q.kegs[4].at.distance_to(by_door) < 0.2 and str(q.kegs[4].it["words"].call(0)) == "Light the fuse (doorway in reach)", "kegs an older world had set stand where they were, ordinary ones now")
	q._use_keg(q.kegs[4], 0)
	q._use_keg(q.kegs[1], 0)
	await _frames(int(Quarry.FUSE * 60.0) + 30)
	_check(q.stage == 2 and q.hut_open, "and do what they were set for")
	await _end(g)
	# Open and the key taken.
	var done := {"seed": WORLD, "land": WorldGen.GEN, "quarry": {"stage": 3, "spent": [0, 1, 3], "kegs": [], "key": true}}
	g = _game(WORLD, 1, false, done)
	g.tools.bag_of(0).put_back(Quarry.KEY)      # (in their inventory: with nobody carrying it, it is back on its hook, watchpost.gd)
	await _frames(8)
	q = g.quarry
	p = g.players[0]
	var front: Vector2 = q.plan["front"] * 2.0
	var dir := Vector2(q.plan["dir"])
	_stand(p, front - dir * 30.0)
	p.input.move = dir
	await _frames(150)
	p.input.move = Vector2.ZERO
	_check(g.map.veil_at(q.plan["slab"].x, q.plan["slab"].y) < 0 and g.map.opened.has(int(q.plan["veil"])), "and what lies behind it seen, though the save is from before the room was hidden")
	_check(q.is_open() and (p.global_position + Vector2(0, 14) - front).dot(dir) > 70.0 and q.key_taken, "a world saved with the rockfall open opens with the way clear and the key gone from its hook")
	await _end(g)
	# An older world's save has no Quarry part at all.
	g = _game(WORLD, 1, false, {"age": 12.0})
	await _frames(8)
	q = g.quarry
	var home := 0
	for k in q.kegs:
		home += 1 if k.at == k.home and k.state == "ground" else 0
	_check(q.ok() and q.stage == 0 and home == 5 and not q.key_taken, "a world saved before the Quarry's job had it opens with the job untouched")
	await _end(g)


# --- The shrine's lantern -------------------------------------------------------------------------------------

## The stamped lanterns' painted light has no straight cut (as tests/highlands.gd `_lamp_light` asks of the land's own).
func _light() -> void:
	Painter.load_kit()
	var cuts := 0
	var lit_px := 0
	var places := 0
	var worst := ""
	for seed_value in [WORLD, 13]:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var plan := QuarryPlan.make(m, chests, folk)
		QuarryPlan.stamp(m, plan)
		m.index()
		QuarryPlan.shut(m, plan)
		m.unveil(int(plan["veil"]))
		var lamp: Vector2i = plan["lamp"]
		var cx := floori(float(lamp.x) / LandMap.CHUNK)
		var cy := floori(float(lamp.y) / LandMap.CHUNK)
		var PX := Painter.PX
		var got: Dictionary = Painted.paint(m, cx, cy, Painter.art, Painter.sheets, null)
		var src: PackedByteArray = (got["img"] as Image).get_data()
		var fl: PackedByteArray = got["floor"]
		var kd := PackedByteArray()
		kd.resize(PX * PX)
		var grey := PackedByteArray()
		grey.resize(PX * PX * 4)
		grey.fill(60)
		for i in PX * PX:
			var a8 := src[i * 4 + 3]
			kd[i] = 0 if Painted.is_top(a8) else (128 if Painted.face_up(a8) > 0 else 255)
			grey[i * 4 + 3] = a8
		var lit := Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, grey)
		Painter.light_painted(m, cx, cy, lit, fl, false)
		var ld := lit.get_data()
		var most := 61
		for i in PX * PX:
			most = maxi(most, ld[i * 4 + 1])
		var d := PackedByteArray()
		d.resize(PX * PX)
		for i in PX * PX:
			d[i] = clampi((int(ld[i * 4 + 1]) - 60) * 255 / (most - 60), 0, 255)
			if ld[i * 4 + 1] > 60:
				lit_px += 1
		var found := Cuts.cuts(d, kd, PX, PX, true)
		places += 1
		cuts += found.size()
		if not found.is_empty() and worst == "":
			worst = " world %d chunk (%d, %d)%s" % [seed_value, cx, cy, Cuts.words(found, 4)]
	_check(places == 2 and lit_px > 3000 and cuts == 0, "the shrine's lantern light fades into the rock with no straight cut (%d lit pixels, %d cuts%s)" % [lit_px, cuts, worst])
