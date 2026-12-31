extends SceneTree
## Hollowoak Forest's enemies (30 December 2026): who lives where, the walking stump, the root grabbers, the wood elf, and what
## they do to people besides hurting them.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_foes.gd

const Forest := preload("res://scripts/forest/forest.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Plan := preload("res://scripts/forest/foes/forest_plan.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Stump := preload("res://scripts/forest/foes/walking_stump.gd")
const Grabber := preload("res://scripts/forest/foes/root_grabber.gd")
const Elf := preload("res://scripts/forest/foes/wood_elf.gd")
const Charts := preload("res://scripts/forest/forest_charts.gd")
const Sim := preload("res://scripts/sim.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const TILE := 32.0
const HARM := 1.2                    # (foe_harm.gd: an ordinary enemy's blow, on top of its own number)

var failed := 0
var g
var p


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script")]
	root.add_child(g)
	var dice := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dice="):
			dice = int(a.split("=")[1])
	Sim.rng.seed = dice              # (the same fights each time: `-- dice=2` for others)
	await _frames(5)
	p = g.players[0]
	_who_lives_where()
	_pictures()
	await _all_awake_and_home()
	await _stump_hides()
	await _stump_smacks()
	await _stump_shoves(ForestMap.BRAMBLES)
	await _stump_shoves(ForestMap.WATER)
	await _grabbers()
	await _elf_stabs()
	await _elf_stopped()
	await _elf_found_out()
	await _elves_take_turns()
	await _poison()
	await _fallen()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Ticks until it is so, at most `most`: how many it took, or -1.
func _until(so: Callable, most: int) -> int:
	for i in most:
		if so.call():
			return i
		await physics_frame
	return -1


# --- The plan ------------------------------------------------------------------------------------------------------------

func _who_lives_where() -> void:
	for number in [1, 2]:
		var map = g.map if number == 1 else ForestGen.make(number)
		var plan := Plan.make(map)
		var again := Plan.make(map)
		check("forest %d: the same groups each time (%d)" % [number, plan.size()], plan.map(func(e): return [e["home"], e["band"]]) == again.map(func(e): return [e["home"], e["band"]]))
		var kinds := {}
		for e in plan:
			for m in e["members"]:
				kinds[m[0]] = true
		check("... all three kinds in it, 20 to 45 groups", kinds.size() == 3 and plan.size() >= 20 and plan.size() <= 45)
		var pegs: Array = plan.filter(func(e): return not e["spot"].is_empty())
		check("... most at the land's own pegs for a fight", pegs.all(func(e): return e["spot"]["kind"] == "fight") and pegs.size() >= plan.size() - 5)
		check("... the map has words for every band", plan.all(func(e): return Charts.WHO.has(e["band"])) and Charts.WHO.size() == Plan.BANDS.size())
		check("... nobody within 10 tiles of a way in", plan.all(func(e): return e["home"].distance_to(map.spawn) > 10.0))
		var alike := 0
		for n in range(1, pegs.size()):
			var beside: Array = pegs.slice(0, n)
			beside.sort_custom(func(a, b): return a["home"].distance_squared_to(pegs[n]["home"]) < b["home"].distance_squared_to(pegs[n]["home"]))
			alike += int(beside[0]["band"] == pegs[n]["band"])
		check("... hardly ever the same as its neighbour (%d of %d)" % [alike, pegs.size()], alike <= 2)
	var shut: Array = g.foes.plan.filter(func(e): return g.foes.nav.steps(g.map.spawn * TILE, _middle(e["home"])) < 0)
	# (A peg for a fight on the Highlands' edge has nobody yet: it still says only "A fight".)
	var said: Array = g.charts.pins().map(func(q): return q["text"]).filter(func(q): return q.begins_with("A fight: "))
	var lived: int = g.map.spots.filter(func(s): return s.has("lives")).size()
	check("the map says who waits at each fight (%d of %d)" % [said.size(), lived], lived > 20 and said.size() == lived)
	check("everybody can be walked to (%s)" % str(shut.map(func(e): return e["home"])), shut.is_empty())


func _pictures() -> void:
	var missing: Array = []
	for who in [["walking_stump", ["sleep", "wake", "idle", "move", "shove_windup", "shove", "off_balance", "smack_windup", "smack", "hit", "death"]],
			["root_grabber", ["sleep", "wake", "idle", "move", "crouch", "leap", "cling", "knocked", "hit", "death"]],
			["root_grabber_b", ["sleep", "wake", "idle", "move", "crouch", "leap", "cling", "knocked", "hit", "death"]],
			["wood_elf", ["hidden", "hide", "creep", "idle", "move", "stab_windup", "stab", "cuts_windup", "cut_a", "cut_b", "hit", "death"]]]:
		var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/forest/foes.json"))["actors"]
		for strip: String in who[1]:
			for view in ["", "_se", "_s", "_sw", "_w", "_nw", "_n", "_ne"]:
				if not book[who[0]]["strips"].has(strip + view) and not book[who[0]]["strips"].has(strip):
					missing.append(who[0] + " " + strip + view)
	check("every strip they ask for is there (%s)" % str(missing), missing.is_empty())


# --- Setting a fight up --------------------------------------------------------------------------------------------------

func _middle(tile: Vector2) -> Vector2:
	return g.foes.Nav.middle_of(g.foes.nav.nearest_free(Vector2i(tile)))


## Only this one group on the land, at `home`, and the player at `at`.
func _group(members: Array, home: Vector2, at: Vector2) -> Array:
	for e in g.foes.all():
		e.free()
	g.foes.packs.clear()
	g.foes.fallen.clear()
	g.foes.plan = [{"home": home, "r": 2.0, "what": "forest", "band": "test", "spot": {}, "members": members.map(func(w): return [w, false])}]
	p.max_hp = 1000.0
	p.get_up(at, 0.0)
	p.hp = p.max_hp
	p.invuln = 0.0
	p.hurt_vel = Vector2.ZERO
	p.dodge_charges = p.dodge_most()      # (the check before may have spent it)
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.set_meta("grabs_due", 0.0)
	Ills.of(p).clear()
	Ills.of(p).clinging.clear()
	Ills.of(p).elves_due = 0.0
	g.solid.settle()
	g.rig.snap()
	await _until(func(): return not g.foes.all().is_empty(), 120)
	return g.foes.all()


## So many tiles straight below it, once it stands where it lives.
func _stand(e, tiles: float) -> void:
	p.global_position = e.global_position + Vector2(0, tiles * TILE)
	p.velocity = Vector2.ZERO


## Looking this way, whatever goes on.
func _look(way: Vector2) -> void:
	p.input.stick_aim = way
	p.aim_dir = way
	p.face_dir = way


## A free place with room round it; or (`by`) with thorns or bog beginning two or three tiles below it.
func _place(by := -1, room := 5) -> Vector2:
	var free := Rect2i(-room, -room, room * 2 + 1, room * 2 + 1) if by < 0 else Rect2i(-2, -5, 5, 6)
	for y in range(g.map.region.position.y + 14, g.map.region.end.y - 14):
		for x in range(g.map.region.position.x + 14, g.map.region.end.x - 14):
			if _all_free(Rect2i(free.position + Vector2i(x, y), free.size)) and (by < 0 or range(-1, 2).all(func(u): return _below(by, x + u, y))):
				return Vector2(x, y) + Vector2(0.5, -0.5 if by >= 0 else 0.5)
	return Vector2.INF


func _all_free(r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not g.foes.nav.is_free(Vector2i(x, y)):
				return false
	return true


func _below(by: int, x: int, y: int) -> bool:
	return _is(by, x, y + 1) or g.map.walkable(x, y + 1) and _is(by, x, y + 2)


func _is(by: int, x: int, y: int) -> bool:
	var i := ForestMap.key(x, y)
	return g.map.thick[i] == by if by == ForestMap.BRAMBLES else g.map.kinds[i] == by


# --- Everybody at once -----------------------------------------------------------------------------------------------------

func _all_awake_and_home() -> void:
	var groups: Array = g.foes.plan.duplicate()
	var stuck: Array = []
	for i in groups.size():
		var pack = g.foes._wake(i)
		for e in pack.members:
			if not g.foes.nav.is_free(g.foes.nav.tile_of(e.global_position)):
				stuck.append([groups[i]["band"], e.global_position / TILE])
	await _frames(2)
	check("all %d groups stand on free ground (%s)" % [groups.size(), str(stuck)], stuck.is_empty())


# --- The walking stump ---------------------------------------------------------------------------------------------------------

func _stump_hides() -> void:
	var at := _place()
	var foes: Array = await _group(["walking_stump"], at, (at + Vector2(0, 5)) * TILE)
	var e = foes[0]
	_stand(e, 5.0)
	await _frames(120)
	check("a stump lies still with somebody five tiles off, no bar over it", e.settled >= 1.0 and not e.fighting() and e._hidden())
	_stand(e, 2.0)
	var woke: int = await _until(func(): return e.fighting(), 60)
	check("two tiles off it wakes (after %d ticks), and takes its time getting up" % woke, woke >= 0 and e.settled > 0.5)


func _stump_smacks() -> void:
	var at := _place()
	var foes: Array = await _group(["walking_stump"], at, (at + Vector2(0, 2)) * TILE)
	var e = foes[0]
	_stand(e, 2.0)
	var wound: int = await _until(func(): return e.mode == "smack_windup", 400)
	check("with no thorns by, it raises a root", wound >= 0)
	var took: int = await _until(func(): return p.hp < p.max_hp, 90)
	check("... and brings it down %d ticks later for 14 (%.1f)" % [took, p.max_hp - p.hp], took >= 36 and took <= 44 and is_equal_approx(p.max_hp - p.hp, 14.0 * HARM))
	await _until(func(): return e.mode == "smack_windup", 400)
	p.hp = p.max_hp
	await _frames(20)
	p.global_position += Vector2(0, 3) * TILE
	await _until(func(): return e.mode == "rest", 90)
	check("whoever steps away from it is not hit", p.hp == p.max_hp)


func _stump_shoves(by: int) -> void:
	var name := "thorns" if by == ForestMap.BRAMBLES else "the bog"
	var at := _place(by)
	if at == Vector2.INF:
		check("a place by %s to try it" % name, false)
		return
	var from := at * TILE
	var foes: Array = await _group(["walking_stump"], at - Vector2(0, 1.8), from)
	var e = foes[0]
	e.global_position = (at - Vector2(0, 1.8)) * TILE      # (a group stands where there is room for it: here it may be too far off to wake)
	var wound: int = await _until(func(): return e.mode == "shove_windup", 400)
	check("by %s it leans back to shove" % name, wound >= 0)
	from = p.global_position
	var ills = Ills.of(p)
	await _until(func(): return p.hp < p.max_hp, 90)
	check("... for 8 (%.1f)" % (p.max_hp - p.hp), is_equal_approx(p.max_hp - p.hp, 8.0 * HARM))
	var hp: float = p.hp
	var there: int = await _until(func(): return p.hp < hp or ills.mired > 0.0, 60)
	var gone: float = from.distance_to(p.global_position) / TILE
	if by == ForestMap.BRAMBLES:
		check("... into the thorns, which take 6 (%.1f, %.1f tiles off)" % [hp - p.hp, gone], there >= 0 and is_equal_approx(hp - p.hp, float(Ills.THORNS)) and gone > 1.0)
	else:
		check("... into the bog, which holds on for 2 s at half pace (%.1f tiles off)" % gone, there >= 0 and ills.mired > 1.9 and is_equal_approx(ills.pace(), 0.5) and gone > 1.0)
	await _until(func(): return e.mode == "open", 30)
	var open: int = await _until(func(): return e.mode != "open", 90)
	check("... and it is off balance for a second (%d ticks)" % open, open >= 59 and open <= 61)


# --- Root grabbers ----------------------------------------------------------------------------------------------------------

func _grabbers() -> void:
	var at := _place()
	var foes: Array = await _group(["root_grabber", "root_grabber", "root_grabber", "root_grabber", "root_grabber"], at, (at + Vector2(0, 2)) * TILE)
	var ills = Ills.of(p)
	check("five of them have 14 health each", foes.size() == 5 and foes.all(func(e): return e.max_hp == 14.0))
	var paces := {}
	var held := -1
	var tick := 0
	while tick < 600 and held < 0:
		await physics_frame
		tick += 1
		paces[ills.clinging.size()] = ills.pace()
		if ills.held > 0.0:
			held = tick
	check("each one on you takes a quarter of your pace (%s)" % str(paces), is_equal_approx(paces.get(0, 0.0), 1.0) and is_equal_approx(paces.get(1, 0.75), 0.75) and is_equal_approx(paces.get(2, 0.5), 0.5))
	check("three hold you still", held > 0 and ills.clinging.size() >= 3 and ills.pace() == 0.0)
	check("a leap takes 3", is_equal_approx(fmod(p.max_hp - p.hp + 0.001, 3.0 * HARM), 0.001) or is_zero_approx(fmod(p.max_hp - p.hp, 3.0 * HARM)))
	var for_: int = await _until(func(): return ills.held <= 0.0, 120)
	check("... for a second (%d ticks)" % for_, for_ >= 57 and for_ <= 61)
	var again: int = await _until(func(): return ills.held > 0.0, 230)
	check("... and not again for four, however many cling", again < 0)
	await _swing_clears(ills)
	await _dodge_clears(at)
	await _hold_ends(at, "a dodge")
	await _hold_ends(at, "a wide swing")


func _swing_clears(ills) -> void:
	await _until(func(): return ills.clinging.size() >= 3, 900)
	var on: int = ills.clinging.size()
	_look(Vector2.DOWN)
	p.input.attack_held = true
	var off: int = await _until(func(): return ills.clinging.is_empty(), 90)
	p.input.attack_held = false
	check("one wide swing knocks all %d off" % on, on >= 3 and off >= 0)
	check("... and those left lie dazed", g.foes.all().filter(func(e): return not e.dead).all(func(e): return e.mode != "cling"))


func _dodge_clears(at: Vector2) -> void:
	await _group(["root_grabber", "root_grabber", "root_grabber", "root_grabber"], at, (at + Vector2(0, 2)) * TILE)
	var ills = Ills.of(p)
	await _until(func(): return ills.clinging.size() >= 2, 600)
	var on: int = ills.clinging.size()
	p.input.move = Vector2.DOWN
	p.input.dash_pressed = true
	await physics_frame
	p.input.dash_pressed = false
	var off: int = await _until(func(): return ills.clinging.is_empty(), 20)
	p.input.move = Vector2.ZERO
	check("a dodge tears you out of them (%d were on)" % on, on >= 2 and off >= 0)


## Held still, and then out of them: the hold ends with the roots, not with its second.
func _hold_ends(at: Vector2, how: String) -> void:
	var foes: Array = await _group(["root_grabber", "root_grabber", "root_grabber", "root_grabber"], at, (at + Vector2(0, 2)) * TILE)
	_stand(foes[0], 1.0)
	var ills = Ills.of(p)
	var held: int = await _until(func(): return ills.held > 0.0, 900)
	if how == "a dodge":
		p.input.move = Vector2.DOWN
		p.input.dash_pressed = true
	else:
		_look(Vector2.DOWN)
		p.input.attack_held = true
	await physics_frame
	p.input.dash_pressed = false
	var off: int = await _until(func(): return ills.clinging.is_empty(), 50)
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	var back: int = await _until(func(): return is_equal_approx(ills.pace(), 1.0), 60)
	check("held, then %s: the pace is whole again %d ticks after the last lets go (%d ticks into the hold, burden %.2f)" % [how, back, off + 1, p.burden],
		held >= 0 and off >= 0 and off < 50 and back >= 0 and back <= 2 and ills.held <= 0.0)
	check("... and nothing holds them again for four seconds from then", ills.free > 3.9)


# --- The wood elf ---------------------------------------------------------------------------------------------------------

func _elf_stabs() -> void:
	var at := _place(-1, 7)               # (room to creep all the way round without coming near)
	var foes: Array = await _group(["wood_elf"], at, (at + Vector2(0, 4)) * TILE)
	var e = foes[0]
	_look(Vector2.UP)
	var ills = Ills.of(p)
	var seen := false
	var wound := -1
	for i in 900:
		await physics_frame
		_look(Vector2.UP)
		seen = seen or e.mode == "circle" and not e._hidden()
		if e.mode == "stab_windup":
			wound = i
			break
	var behind: float = (e.global_position - p.global_position).normalized().dot(p.face_dir)
	check("it creeps round under its leaves and rises behind you (tick %d, %.2f)" % [wound, behind], wound >= 0 and not seen and behind < -0.3)
	p.hp = p.max_hp                  # (it may have been found out on the way, and have cut)
	Ills.of(p).clear()
	var took := -1
	for i in 60:
		await physics_frame
		_look(Vector2.UP)
		if p.hp < p.max_hp:
			took = i
			break
	check("... stabs %d ticks later for 16 (%.1f), with poison" % [took, p.max_hp - p.hp], took >= 30 and took <= 38 and is_equal_approx(p.max_hp - p.hp, 16.0 * HARM) and ills.poison > 3.9)
	var hid: int = await _until(func(): return e.mode == "circle" and e._hidden(), 300)
	check("... slips off and is under its leaves again (%d ticks)" % hid, hid > 0 and e.global_position.distance_to(p.global_position) > 100.0)


func _elf_stopped() -> void:
	var at := _place(-1, 7)
	var foes: Array = await _group(["wood_elf"], at, (at + Vector2(0, 4)) * TILE)
	var e = foes[0]
	_look(Vector2.UP)
	await _until(func(): return e.mode == "stab_windup", 900)
	p.hp = p.max_hp                  # (it may have been found out on the way, and have cut)
	Ills.of(p).clear()
	await _frames(6)
	e.take_hit(5.0, Vector2.DOWN, 0.0, false, Color.WHITE)
	await _frames(2)
	check("a hit as it raises its knives stops the stab (%s, %.1f)" % [e.mode, p.max_hp - p.hp], e.mode == "close" and p.hp == p.max_hp and Ills.of(p).poison <= 0.0)
	var hid := false
	for i in 220:
		await physics_frame
		hid = hid or e._hidden()
	check("... and it does not hide for 4 s", not hid)


func _elf_found_out() -> void:
	var at := _place()
	var foes: Array = await _group(["wood_elf"], at, (at + Vector2(0, 3)) * TILE)
	var e = foes[0]
	var hits: Array = []
	var hp: float = p.hp
	for i in 420:
		await physics_frame
		_look((e.global_position - p.global_position).normalized())
		if p.hp < hp - 0.01:
			hits.append(snappedf(hp - p.hp, 0.1))
			hp = p.hp
		if hits.size() >= 2:
			break
	check("looked at from near it is found out, and makes two cuts of 6 (%s)" % str(hits), hits == [snappedf(6.0 * HARM, 0.1), snappedf(6.0 * HARM, 0.1)])


func _elves_take_turns() -> void:
	var at := _place()
	await _group(["wood_elf", "wood_elf", "wood_elf"], at, (at + Vector2(0, 4)) * TILE)
	var began: Array = []
	var was := {}
	for i in 1500:
		await physics_frame
		_look(Vector2.UP)
		p.hp = p.max_hp
		for e in g.foes.all():
			if e.mode == "stab_windup" and was.get(e) != "stab_windup":
				began.append(i)
			was[e] = e.mode
	var least := 9999
	for k in range(1, began.size()):
		least = mini(least, began[k] - began[k - 1])
	check("three elves take turns: %d stabs, never nearer together than %d ticks" % [began.size(), least], began.size() >= 3 and least >= 150)


# --- What they do besides ---------------------------------------------------------------------------------------------------

func _poison() -> void:
	await _group([], _place(), g.map.spawn * TILE)
	var ills = Ills.of(p)
	ills.poisoned(p)
	await _frames(120)
	ills.poisoned(p)
	check("poison starts again and never adds up", ills.poison <= 4.0)
	await _frames(300)
	check("... 2 a second: 12 in the 6 s of the two (%.1f)" % (p.max_hp - p.hp), absf(p.max_hp - p.hp - 12.0) < 1.1 and ills.poison <= 0.0)


func _fallen() -> void:
	var at := _place()
	await _group(["root_grabber", "root_grabber", "root_grabber", "root_grabber"], at, (at + Vector2(0, 2)) * TILE)
	var ills = Ills.of(p)
	await _until(func(): return not ills.clinging.is_empty(), 600)
	ills.poisoned(p)
	p.hp = 0.0
	p._fall()
	await _frames(3)
	check("whoever falls has nothing clinging to them and no poison", ills.clinging.is_empty() and ills.poison <= 0.0)
	check("... and none of them came along", g.foes.all().all(func(e): return e.global_position.distance_to(at * TILE) < 8.0 * TILE))
