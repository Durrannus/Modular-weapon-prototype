extends SceneTree
## Checks for the Fault (fault_plan.gd, fault.gd): where the rockfall, the altar ground, the door and the cavern are put
## on a land, that nobody gets in round the door and no way is lost, the altar's three waves, leaving and coming back,
## the door, the copper seam, two players, and what the save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_fault.gd [-- only=plans|ring|waves|left|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Fault := preload("res://scripts/highlands/fault.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [1, 2, 3, 52, 77, 4242, 424242]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_fault_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, foes := false, save := {}, night := 0.0, who := {}):
	LandLight.fixed = night
	LandLight.night = night
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
	if not who.is_empty():
		g.characters = [who]
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _prompt(g, text: String) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(0)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(0)) and (it["at"] as Vector2).distance_to(g.players[0].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return true
	return false


func _press(p) -> void:
	await physics_frame
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await physics_frame


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
	if only in ["", "ring"]:
		await _ring()
	if only in ["", "waves"]:
		await _waves()
	if only in ["", "left"]:
		await _left()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  The Fault: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where it all lies --------------------------------------------------------------------------------------

## The tiles that can be got to from `from` inside `box`. `dig`: through every rock a pickaxe opens, too.
func _reach(m: LandMap, from: Vector2i, box: Rect2i, dig := false, open := {}) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var u: Vector2i = t + d
			if not seen.has(u) and box.has_point(u) and (open.has(u) or m.walkable(u.x, u.y) or (dig and LandMap.rocky(m.kind(u.x, u.y)) and not m.fixed(u.x, u.y))):
				seen[u] = true
				todo.append(u)
	return seen


func _set_of(rows: Array) -> Dictionary:
	var out := {}
	for t in rows:
		out[t] = true
	return out


func _plans() -> void:
	var n := {"ok": 0, "same": 0, "fall": 0, "ways": 0, "sealed": 0, "veil": 0, "chest": 0, "seam": 0, "door": 0, "in": 0, "teaser": 0, "ring": 0, "set": 0, "past": 0}
	var words := ""
	for seed_value in SEEDS:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var before := m.kinds.duplicate()
		var plan := FaultPlan.make(m, chests, folk)
		n["same"] += 1 if str(plan) == str(FaultPlan.make(m, chests, folk)) and before == m.kinds else 0
		if not plan["ok"]:
			words += " %d has none" % seed_value
			continue
		n["ok"] += 1
		var line: Array = m.sites["fault"]["line"]
		var mouth := Vector2i(floori(line[0].x), floori(line[0].y))
		var box := Rect2i(Vector2i((line[0] as Vector2).min(line[1])) - Vector2i(40, 40), Vector2i(((line[0] - line[1]) as Vector2).abs()) + Vector2i(80, 80))
		var falls := _set_of(plan["fall"])
		for t: Vector2i in m.sites["fault"]["falls"]:
			for y in range(-6, 7):
				for x in range(-6, 7):
					var u: Vector2i = t + Vector2i(x, y)
					if Vector2(x, y).length() < 6.5 and LandMap.rocky(m.kind(u.x, u.y)):
						falls[u] = true
		var was := _reach(m, mouth, box, false, falls)
		var gplan := GorgePlan.make(m, chests, folk)
		var cplan := CairnPlan.make(m, chests, folk)
		QuarryPlan.stamp(m, QuarryPlan.make(m, chests, folk))
		GorgePlan.stamp(m, gplan)
		CairnPlan.stamp(m, cplan)
		var veils := m.veils.size()
		FaultPlan.stamp(m, plan)
		n["veil"] += 1 if int(plan["veil"]) == veils and m.veils.size() == veils + 1 else 0
		var room := _set_of(plan["room"])
		var shut := _set_of(plan["shut"])
		var front: Vector2i = plan["wall"] + Vector2i(0, 1)
		var now := _reach(m, mouth, box)
		var dug := _reach(m, mouth, box, false, falls)
		n["fall"] += 1 if plan["fall"].size() >= 12 and not now.has(front) and dug.has(front) else 0
		var lost := was.keys().filter(func(t): return not falls.has(t) and not dug.has(t) and not room.has(t) and not shut.has(t))
		n["ways"] += 1 if lost.is_empty() else 0
		if not lost.is_empty():
			words += " (%d loses %d tiles, one at %s)" % [seed_value, lost.size(), lost[0]]
		# Nobody digs round the door, and the door is no rock to dig.
		var any := _reach(m, front, box, true)
		n["sealed"] += 1 if not any.keys().any(func(t): return room.has(t)) and m.fixed(plan["wall"].x, plan["wall"].y) else 0
		n["door"] += 1 if m.walkable(front.x, front.y) and LandMap.rocky(m.kind(plan["wall"].x - 1, plan["wall"].y)) and LandMap.rocky(m.kind(plan["wall"].x + 1, plan["wall"].y)) else 0
		var own := FaultPlan.chests(m, plan)
		n["chest"] += 1 if own.size() == 1 and room.has(own[0]["tile"]) and int(own[0]["id"]) == 9203 and str(own[0]["unique"]) == "fault" and not chests.any(func(o): return int(o["id"]) == 9203) else 0
		m.unveil(int(plan["veil"]))
		var big := _set_of(plan["crystals"].filter(func(c): return int(c["size"]) > 0).map(func(c): return c["tile"]))
		big[own[0]["tile"]] = true
		var inside := {front: true}
		var todo: Array = [front]
		while not todo.is_empty():
			var t: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if room.has(t + d) and m.walkable(t.x + d.x, t.y + d.y) and not big.has(t + d) and not inside.has(t + d):
					inside[t + d] = true
					todo.append(t + d)
		var dry: Array = plan["room"].filter(func(t): return m.walkable(t.x, t.y) and not big.has(t))
		n["in"] += 1 if [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)].any(func(d): return inside.has(own[0]["tile"] + d)) and inside.size() >= dry.size() - 8 else 0
		var seam: Array = plan["seam"]
		var near := seam.filter(func(t): return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return inside.has(t + d)))
		n["seam"] += 1 if seam.size() >= 24 and near.size() >= 8 and seam.all(func(t): return m.kind(t.x, t.y) == LandMap.COPPER and not m.fixed(t.x, t.y)) else 0
		n["teaser"] += 1 if plan["crusts"].size() >= 1 and plan["glints"].size() >= 5 and plan["spill"].size() >= 4 and plan["crusts"].all(func(t): return m.fixed(t.x, t.y)) else 0
		# The ring: whole on open ground, with a floor to fight on, and what stands round it and along the way shuts nothing.
		var rite: Dictionary = plan["rite"]
		var open := _set_of(plan["way"])
		var half: Vector2 = FaultPlan.RING_HALF[rite["size"]]
		var floor_: Array = plan["way"].filter(func(t): return ((Vector2(t) + Vector2(0.5, 0.5) - rite["mid"]) / half).length() < 1.0)
		n["ring"] += 1 if floor_.size() >= 32 and range(72).all(func(k): return open.has(Vector2i(((rite["mid"] as Vector2) + Vector2.from_angle(k * TAU / 72.0) * half).floor()))) else 0
		var stands := _set_of((rite["stones"] as Array).map(func(o): return o["tile"]) + (rite["stakes"] as Array).map(func(o): return o["tile"]))
		n["set"] += 1 if rite["stones"].size() >= 4 and rite["stakes"].size() >= 3 and rite["drags"].size() >= 12 and not stands.has(front) and stands.keys().all(func(t): return ((Vector2(t) + Vector2(0.5, 0.5) - rite["mid"]) / half).length() > 1.05 and _set_of(rite["open"]).has(t)) else 0
		var a_ := {}
		for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT]:
			a_[plan["altar"] + d] = true
		var walk := {front: true}
		var next: Array = [front]
		while not next.is_empty():
			var t: Vector2i = next.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if (open.has(t + d) or plan["crack"].has(t + d) and m.walkable(t.x + d.x, t.y + d.y)) and not stands.has(t + d) and not a_.has(t + d) and not walk.has(t + d):
					walk[t + d] = true
					next.append(t + d)
		var cut_off: Array = open.keys().filter(func(t): return not walk.has(t) and not stands.has(t) and not a_.has(t))
		n["past"] += 1 if cut_off.size() <= 2 and walk.has(plan["entrance"]) else 0
		if cut_off.size() > 2 or not walk.has(plan["entrance"]):
			words += " (%d: the rite shuts off %d tiles %s, the way in %s)" % [seed_value, cut_off.size(), cut_off.slice(0, 2), walk.has(plan["entrance"])]
	var all := SEEDS.size()
	_check(n["ok"] == all, "every land's Fault has its altar, its door and its cavern%s" % words)
	_check(n["same"] == all, "the plan is the same every time, and making it changes nothing on the land")
	_check(n["fall"] == all, "a rockfall shuts the way to the altar until it is dug through (%d of %d)" % [n["fall"], all])
	_check(n["ways"] == all, "no other place is cut off (%d of %d)%s" % [n["ways"], all, words])
	_check(n["sealed"] == all, "no pickaxe gets into the cavern from outside (%d of %d)" % [n["sealed"], all])
	_check(n["door"] == all, "the door stands in a wall that faces you")
	_check(n["veil"] == all, "its veil takes the number after every other")
	_check(n["chest"] == all, "one chest in it, with a number of its own, marked as a place for a unique")
	_check(n["in"] == all, "inside, the crystals shut nothing off and the chest can be walked to (%d of %d)" % [n["in"], all])
	_check(n["seam"] == all, "a rich copper seam in its walls, that can be dug (%d of %d)" % [n["seam"], all])
	_check(n["teaser"] == all, "crusted Emberite in it that cannot, and copper lying along the crack (%d of %d)" % [n["teaser"], all])
	_check(n["ring"] == all, "a whole ring round the altar, on open ground and big enough to fight in (%d of %d)" % [n["ring"], all])
	_check(n["set"] == all, "black stones round it and stakes along the way, none in the ring or before the door (%d of %d)" % [n["set"], all])
	_check(n["past"] == all, "and they shut nobody's way (%d of %d)%s" % [n["past"], all, words])


# --- The altar ------------------------------------------------------------------------------------------------

func _kill(e) -> void:
	e.take_hit(99999.0, Vector2.UP, 0.0, false, Color.WHITE)


## Puts somebody inside the ring, well to one side of the altar (so that nothing it drops takes the prompt), or well outside it.
func _bring(q, e, inside := true) -> void:
	e.global_position = q.ring_mid() + (Vector2(-110, 20) if inside else Vector2(0, q.ring_half().y * 1.25)) - e._feet()


## Fells everybody of this wave as they come, or the first `most` of them, inside the ring.
func _fell(g, q, most := 99) -> void:
	var n := 0
	var w: int = q.wave
	for k in 900:
		await _frames(2)
		if q.wave != w:
			return
		for e in q.living():
			if n < most and not e.summoned:
				n += 1
				_bring(q, e)
				_kill(e)
		if n >= most:
			await _frames(2)
			return


func _ground(q) -> Vector2:
	return q.altar_at() + Vector2(0, 40)


## Only what dies inside the ring counts, and whoever dies outside it is sent again, without loot.
func _ring() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.fault
	var p = g.players[0]
	p.unhurt = true
	_check(is_equal_approx(q.ring_share(q.ring_mid() + Vector2(q.ring_half().x, 0)), 1.0) and q.inside(q.altar_at()) and not q.inside(q.door_at()) and not q.inside((Vector2(q.plan["entrance"]) + Vector2(0.5, 0.5)) * 32.0), "the altar is inside the ring, the door and the way in are not")
	var rite: Dictionary = q.plan["rite"]
	_check(rite["stones"].all(func(o): return not g.foes.nav.is_free(o["tile"])) and rite["stakes"].all(func(o): return not g.foes.nav.is_free(o["tile"])), "whoever finds a way goes round the stones and the stakes")
	_check(LandLight.extra.filter(func(l): return l.has("rite")).size() >= 5, "candles burn there after dark")
	_stand(p, _ground(q))
	await _frames(6)
	q.touch()
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 6)
	var e = q.living()[0]
	_bring(q, e, false)
	_kill(e)
	await _frames(4)
	_check(q.fell.is_empty() and q.motes.is_empty() and q.due.size() == 1 and q.living().size() == 2 and q.wave == 0, "one killed outside the ring does not count")
	_check("ring" in str(g.loot.said).to_lower(), "and it is said why: '%s'" % g.loot.said)
	await _frames(int(60.0 * Fault.LATE) + 6)
	_check(q.living().size() == 3 and q.due.is_empty(), "another comes in its place")
	var again = q.living().filter(func(o): return o.has_meta("no_loot"))
	_check(again.size() == 1 and again[0].kind == "goblin", "of the same kind, with nothing on it")
	var had: int = g.loot.flies.size()
	_bring(q, again[0], false)
	_kill(again[0])
	await _frames(2)
	_check(g.loot.flies.size() <= had, "so killing them outside for loot is no use")
	await _frames(int(60.0 * Fault.LATE) + 6)
	await _fell(g, q)
	_check(q.wave == 1 and q.fell.size() == 3 and q.spent.size() == 1, "killed inside, all three count and the next wave is called")
	await _frames(int(60.0 * (Fault.WAVE_GAP + Fault.MOTE)) + 6)
	_check(q.filled.size() == 3, "three stretches of the channel have filled")
	# The slingers come into the ring by themselves and stay in it with somebody right on them.
	var sling: Array = q.living().filter(func(o): return o.kind == "slinger")
	for o in q.living():
		if o.kind != "slinger":
			o.global_position = (Vector2(g.map.spawn) + Vector2(0.5, 0.5)) * 32.0
			o.set_physics_process(false)
	for o in sling:
		o.max_hp = 1e9
		o.hp = 1e9
	var there := 0
	var ticks := 0
	for k in 1500:
		await physics_frame
		# (the player runs at one of them the whole time)
		var to: Vector2 = sling[k / 500 % 2].global_position - p.global_position
		p.input.move = to.normalized() if to.length() > 30.0 else Vector2.ZERO
		if k > 700:
			ticks += 2
			for o in sling:
				there += 1 if q.inside(o.global_position + o._feet()) else 0
	p.input.move = Vector2.ZERO
	_check(there > ticks * 0.97, "the slingers come into the ring and are not chased out of it (%d of %d)" % [there, ticks])
	# One still to come in another's place, and everybody leaves: nobody is left over.
	sling[0].hp = 1.0
	_bring(q, sling[0], false)
	_kill(sling[0])
	await _frames(3)
	_check(q.due.size() == 1, "one more is due")
	q._leave()
	await _frames(int(60.0 * Fault.LATE) + 10)
	_check(q.living().is_empty() and q.due.is_empty() and q.fell.size() == 3, "given up, nobody comes after all")
	await _end(g)


func _waves() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.fault
	var p = g.players[0]
	p.unhurt = true
	_check(q.ok() and not q.is_open() and q.level() == 0 and q.hoard.all(func(n): return not n.visible), "the bowl is dry, the door shut, and nothing of the cavern shows")
	var way: Dictionary = FaultPlan.ways(g.fault_plan)
	_check(way.has(g.fault_plan["entrance"]) and way.has(g.fault_plan["fall"][0]) and way.keys().all(func(t): return g.homes._of_places(t)), "nothing is built on its way and altar ground (%d tiles)" % way.size())
	_stand(p, _ground(q))
	await _frames(20)
	_check(q.living().is_empty() and not q.fighting(), "nobody is there until the altar is touched")
	_check(_prompt(g, "Touch the altar"), "it can be touched")
	await _press(p)
	await _frames(2)
	_check(q.wave == 0 and not _prompt(g, "Touch the altar"), "touched, they are on their way, and it is not touched twice")
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 6)
	var up: Array = q.living()
	_check(up.size() == 3 and up.all(func(e): return e.kind == "goblin" and (absf(e.global_position.x - p.global_position.x) > 600.0 or absf(e.global_position.y - p.global_position.y) > 350.0)), "three goblins first, from out of sight")
	var far: float = up[0].global_position.distance_to(q.altar_at())
	await _frames(200)
	_check(up[0].global_position.distance_to(q.altar_at()) < far - 200.0, "and they come running to the altar")
	await _fell(g, q)
	_check(q.wave == 1 and q.fell.size() == 3, "all three down, the second wave is called")
	await _frames(int(60.0 * maxf(Fault.WAVE_GAP, 1.2)) + 6)
	_check(q.level() == 1 and q.living().size() == 6, "the blood is in the bowl, and six more are here")
	_check(q.living().filter(func(e): return e.kind == "slinger").size() == 2 and q.living().any(func(e): return e.kind == "scrap_hound"), "with slingers and a war dog")
	await _fell(g, q)
	await _frames(int(60.0 * Fault.WAVE_GAP) + 6)
	_check(q.wave == 2 and q.living().size() == 5 and q.living().any(func(e): return e.kind == "shaman"), "the last wave has the shaman")
	_check(not q.is_open(), "the door is still shut")
	await _fell(g, q)
	await _frames(20)
	_check(q.wave == -1 and q.fell.size() == q.total(), "every one of them fell")
	await _frames(int(60.0 * (Fault.MOTE + Fault.RUN + 1.0)))
	_check(q.level() == 4 and q.is_open() and q.hoard.all(func(n): return n.visible), "the bowl is full, the door is open and the crystals stand in the cavern")
	_check(not _prompt(g, "Touch the altar"), "the altar has had its fill")
	var up_from: Vector2 = (Vector2(q.plan["wall"]) + Vector2(0.5, 0.5)) * 32.0
	_check(g.map.walkable(q.plan["wall"].x, q.plan["wall"].y) and g.foes.nav.steps(up_from + Vector2(0, 40), (Vector2(q.plan["chest"]) + Vector2(0.5, 1.5)) * 32.0) > 0, "there is a way through it to the chest")
	var k: int = -1
	for i in g.loot.chests.size():
		if int(g.loot.chests[i]["plan"]["id"]) == 9203:
			k = i
	_check(k >= 0 and not g.loot.veiled(k), "and the chest can be opened")
	await _frames(400)
	_check(q.living().is_empty(), "nobody comes any more")
	await _end(g)


## Given up half way: the rest go, what fell stays in the bowl, and the next touch brings only those still missing.
func _left() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.fault
	var p = g.players[0]
	p.unhurt = true
	_stand(p, _ground(q))
	await _frames(6)
	q.touch()
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 6)
	await _fell(g, q)
	await _frames(int(60.0 * Fault.WAVE_GAP) + 6)
	await _fell(g, q, 2)
	_check(q.wave == 1 and q.fell.size() == 5 and q.living().size() == 4, "five down, four still up")
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(int(60.0 * Fault.GIVE_UP) + 20)
	_check(not q.fighting() and q.living().is_empty() and q.fell.size() == 5, "everybody gone, the rest leave and the bowl keeps what it has")
	_stand(p, _ground(q))
	await _frames(400)
	_check(q.living().is_empty() and _prompt(g, "Touch the altar"), "nobody waits there, and it can be touched again")
	await _press(p)
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 8)
	_check(q.wave == 1 and q.living().size() == 4, "only the four still missing come (wave %d, %d here)" % [q.wave, q.living().size()])
	await _end(g)


func _two() -> void:
	var g = _game(WORLD, 2, false)
	await _frames(8)
	var q = g.fault
	for i in 2:
		g.players[i].unhurt = true
		_stand(g.players[i], _ground(q) + Vector2(-20 + 40 * i, 0))
	await _frames(6)
	q.touch()
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 6)
	var alone = g.foes.Make.make("goblin")
	g.world.add_child(alone)
	_check(q.living().size() == 3 and is_equal_approx(q.living()[0].max_hp, alone.max_hp * (1.0 + Fault.WAVE_HP)), "two players: the same number of them, each with more health")
	alone.queue_free()
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.fault
	var p = g.players[0]
	p.unhurt = true
	_check(q.world_data() == {"fault": {"fell": [], "spent": []}}, "the save says nobody has fallen")
	_stand(p, _ground(q))
	await _frames(6)
	q.touch()
	await _frames(int(60.0 * Fault.FIRST_AFTER) + 6)
	_bring(q, q.living()[0], false)
	_kill(q.living()[0])
	await _frames(int(60.0 * Fault.LATE) + 10)
	await _fell(g, q)
	var part: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, false, part)
	await _frames(8)
	q = g.fault
	_check(q.fell.size() == 3 and q.spent.size() == 1 and q.filled.size() == 3 and q.level() == 1 and not q.fighting() and not q.is_open(), "saved half way, the bowl keeps its blood and nobody is fighting")
	for k in q.total():
		q.fell[k] = true
	part = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, false, part)
	await _frames(int(60.0 * (Fault.RUN + 1.0)) + 10)
	_check(g.fault.is_open(), "saved in the moment before the door gave, it gives")
	# (one of the seam dug, and saved: the land is laid the same way with it)
	var t: Vector2i = g.fault.plan["seam"][0]
	g.map.dig(t.x, t.y)
	var world: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, false, world)
	await _frames(8)
	_check(g.fault.is_open() and g.fault.level() == 4 and g.fault.hoard.all(func(n): return n.visible), "opened, it is open when the world is opened again")
	_check(g.map.walkable(t.x, t.y), "and the copper that was dug is gone")
	await _end(g)
	for odd in [null, 3, [], {"fell": "all"}, {"fell": [-2, 99, "a", null, 1.0]}, {"fell": [], "spent": [null, "x", 70]}]:
		var save := {"seed": WORLD}
		if odd != null:
			save["fault"] = odd
		g = _game(WORLD, 1, false, save)
		await _frames(4)
		_check(g.fault.ok() and g.fault.fell.size() <= 1 and not g.fault.is_open(), "a save with %s for the Fault opens" % str(odd))
		await _end(g)
