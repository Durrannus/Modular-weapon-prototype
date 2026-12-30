extends SceneTree
## Checks for what fills the Highlands' long empty stretches (Darren, 29 December): the keepers' beacons (beacons_plan.gd,
## beacons.gd), the cracks in the rock and their grottos (cracks_plan.gd, cracks.gd, grottos.gd) and the little scenes
## (scenes.gd, scenes/): where they lie on every form of the land, that they are clear of everybody else's things, how far
## it is to something worth remembering, feeding a beacon, digging into each kind of grotto, each scene's own rules and
## when one may start, two players, what the save keeps, and worlds from before.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_fill.gd [-- only=plans|beacon|grotto|scenes|when|two|saved|older] [worlds=40]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LongWalks := preload("res://scripts/highlands/long_walks.gd")
const BeaconsPlan := preload("res://scripts/highlands/beacons_plan.gd")
const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Beacons := preload("res://scripts/highlands/beacons.gd")
const Scenes := preload("res://scripts/highlands/scenes.gd")
const Sim := preload("res://scripts/sim.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [424242, 1, 2, 3]
const WORLD := 424242
const PLACE := 40                    # which lonely spot of that world the scenes are waited for at
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""
var worlds := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
		if a.begins_with("worlds="):
			worlds = int(a.substr(7))
	Save.root = "user://scratch_fill_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _game(seed_value: int, players := 1, save := {}, foes := false):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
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


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	p.reset_physics_interpolation()


## Digs one tile as the pickaxe does when it breaks one (tools.gd `_break`).
func _dig(g, t: Vector2i) -> void:
	g.map.dig(t.x, t.y)
	g.land.changed(t)
	g.land.dug_now(t)
	g.foes.nav.tile_changed(t)
	g.dug_at(t)


## Player i stands somewhere and uses what the prompt says there. What it said.
func _use_at(g, i: int, at: Vector2) -> String:
	_stand(g.players[i], at)
	await _frames(3)
	var said := ""
	for q in g.ui.prompts:
		said = str(q["text"])
	g.players[i].input.interact_pressed = true
	await _frames(1)
	g.players[i].input.interact_pressed = false
	await _frames(2)
	return said


func _run() -> void:
	await _frames(2)
	for part in [["plans", _plans], ["beacon", _beacon], ["grotto", _grotto], ["scenes", _scenes], ["chase", _chases], ["gone", _gone], ["when", _when], ["two", _two], ["saved", _saved], ["older", _older]]:
		if only in ["", part[0]]:
			await part[1].call()
	LandLight.reset()
	print("%s  beacons, grottos and little scenes: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where they lie ---------------------------------------------------------------------------------------------------

func _plans() -> void:
	var seeds: Array = SEEDS if worlds == 0 else range(1, worlds + 1)
	var bad: Array = []
	var counts := {"b": [], "c": [], "kinds": {}}
	var walks := [0.0, 0.0, 0.0, 0.0]
	var n := 0
	for form in WorldGen.FORMS:
		for seed_value in seeds:
			var g = Highlands.new()
			g.world_seed = seed_value
			if form != WorldGen.NEWEST:
				g.world_save = {"form": form, "lay": 0, "land": WorldGen.GEN, "seed": seed_value}
			g.lay_land()
			bad.append_array(_wrong(g).map(func(w): return "%s (world %d, form %d)" % [w, seed_value, form]))
			counts["b"].append(g.beacon_plan.size())
			counts["c"].append(g.crack_plan.size())
			for c in g.crack_plan:
				counts["kinds"][c["kind"]] = int(counts["kinds"].get(c["kind"], 0)) + 1
			if form == WorldGen.NEWEST:
				var was := LongWalks.new(g.map, g._worth_the_walk()).measure()
				var now: Array = g.long_walks.measure()
				for k in 2:
					walks[k] += was[k]
					walks[k + 2] += now[k]
				n += 1
			g.free()
		await process_frame
	for k in ["b", "c"]:
		counts[k].sort()
	_check(bad.is_empty(), "every beacon and every grotto is clear of everybody else's things on %d lands of each form %s" % [seeds.size(), str(bad.slice(0, 8))])
	_check(counts["b"][0] >= 3 and counts["b"][-1] <= BeaconsPlan.MOST, "%d to %d beacons a world" % [counts["b"][0], counts["b"][-1]])
	_check(counts["c"][0] >= 7 and counts["c"][-1] <= CracksPlan.MOST, "%d to %d cracks a world" % [counts["c"][0], counts["c"][-1]])
	_check(counts["kinds"].size() == 4, "all four kinds of grotto come: %s" % str(counts["kinds"]))
	_check(walks[2] / n < walks[0] / n * 0.72 and walks[2] / n < 36.0, "on a new land the walk to something worth remembering is %.1f tiles on average (%.1f without them), %d%% of the ground is over 40 away (%d%%)" % [walks[2] / n, walks[0] / n, roundi(walks[3] / n * 100.0), roundi(walks[1] / n * 100.0)])


## What is wrong with where they lie on this land.
func _wrong(g) -> Array:
	var out: Array = []
	var m: LandMap = g.map
	for b in g.beacon_plan:
		if not m.walkable(b["tile"].x, b["tile"].y) or not m.walkable(b["tile"].x, b["tile"].y + 1):
			out.append("a beacon on something at %s" % b["tile"])
	for i in g.crack_plan.size():
		out.append_array(_wrong_crack(g, i))
	var spots: Array = g.beacon_plan.map(func(b): return Vector2(b["tile"])) + g.crack_plan.map(func(c): return Vector2(c["tile"]))
	for s: Vector2 in spots:
		for name in m.sites:
			if (m.sites[name]["at"] as Vector2).distance_to(s) < 12.0:
				out.append("%s is by %s" % [s, name])
		for o in SitesPlan.clear_of(g.sites_plan):
			if Vector2(o[0]).distance_to(s) < float(o[1]) - 1.0:
				out.append("%s on a small site's ground" % s)
		for t in g._stood_on() + g.stash_plan.map(func(x): return x["tile"]) + g.spark_plan["spots"].map(func(x): return x["tile"]):
			if Vector2(t if not t is Array else t[0]).distance_to(s) < 4.0:
				out.append("%s is by somebody's %s" % [s, str(t)])
	return out


func _wrong_crack(g, i: int) -> Array:
	var out: Array = []
	var m: LandMap = g.map
	var c: Dictionary = g.crack_plan[i]
	for t: Vector2i in CracksPlan.way(c) + CracksPlan.room(c):
		if m.kind(t.x, t.y) != LandMap.ROCK or m.is_granite(t.x, t.y) or m.veil_at(t.x, t.y) >= 0 or m.fixed(t.x, t.y):
			out.append("a grotto not in plain rock at %s" % t)
	for t: Vector2i in CracksPlan.room(c):
		for o: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not LandMap.rocky(m.kind(t.x + o.x, t.y + o.y)):
				out.append("a grotto open to the air at %s" % t)
	if not m.walkable(c["tile"].x, c["tile"].y):
		out.append("no standing before the crack at %s" % c["tile"])
	if (Snow.depth(m, c["tile"].x + 0.5, c["tile"].y - 1.0) > 0.0) != (c["kind"] == "frozen"):
		out.append("ice out of the snow at %s" % c["tile"])
	var near: Array = range(g.crack_plan.size()).filter(func(k): return k != i)
	near.sort_custom(func(a, b): return Vector2(g.crack_plan[a]["tile"]).distance_to(c["tile"]) < Vector2(g.crack_plan[b]["tile"]).distance_to(c["tile"]))
	if not near.is_empty() and Vector2(g.crack_plan[near[0]]["tile"]).distance_to(c["tile"]) < CracksPlan.APART:
		out.append("two grottos close together at %s" % c["tile"])
	if not near.is_empty() and c["kind"] != "frozen" and g.crack_plan[near[0]]["kind"] == c["kind"]:
		out.append("two %s grottos next to each other at %s" % [c["kind"], c["tile"]])
	return out


# --- A beacon ---------------------------------------------------------------------------------------------------------

func _beacon() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var s = g.beacons.spots[0]
	var bag = g.tools.bag_of(0)
	bag.take("wood", bag.count("wood"))
	var before: Vector2 = s.foot + Vector2(0, 26)
	_check(await _use_at(g, 0, before) == "Needs 10 wood" and not s.lit, "a beacon says what it needs")
	bag.add("wood", 13)
	var far := Vector2i(s.tile) + Vector2i(20, 0)
	var seen_far: bool = g.charts.shows(far.x, far.y)
	var past := Vector2i(s.tile) + Vector2i(28, 0)
	var seen_past: bool = g.charts.shows(past.x, past.y)
	var memory: int = g.loot.purses[0].memory
	_check(await _use_at(g, 0, before) == "Feed the beacon (10 wood)" and s.lit and bag.count("wood") == 3, "ten wood in one press and it burns (%d wood left)" % bag.count("wood"))
	_check(not seen_far and g.charts.shows(far.x, far.y) and g.charts.shows(past.x, past.y) == seen_past, "the map shows 25 tiles round it and no more")
	await _frames(60)
	_check(g.loot.purses[0].memory == memory + Beacons.MEMORY, "and it gave %d Memory" % Beacons.MEMORY)
	_check(await _use_at(g, 0, before) != "Feed the beacon (10 wood)", "a burning one asks for nothing more")
	var lights := LandLight.extra.filter(func(l): return l.has("beacon"))
	_check(lights.size() == 1 and lights[0].get("night") == true, "its light is a night's light (%d)" % lights.size())
	_check(g.charts.marks.known().any(func(k): return k[0] == "burning"), "the map marks it as burning")
	# The night's attacks: not for somebody beside it, but for somebody well away from it.
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	await _frames(2)
	_stand(g.players[0], s.foot + Vector2(80, 60))
	var by = g.night.hunted()
	_stand(g.players[0], s.foot + Vector2(Beacons.SAFE + 3.0, 0) * TILE)
	_check(by == null and g.night.hunted() == g.players[0], "no night attack comes for whoever stands by it, and one may again %d tiles off" % int(Beacons.SAFE + 3))
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	_check(g.beacons.holds(s.tile) and g.homes != null, "nothing is built on it")
	await _end(g)
	_check(LandLight.extra.filter(func(l): return l.has("beacon") or l.has("grotto")).is_empty(), "leaving the world puts its lights out")


# --- The grottos ------------------------------------------------------------------------------------------------------

func _find(g, kind: String):
	for s in g.cracks.spots:
		if s.plan["kind"] == kind and not s.open:
			return s
	return null


## Digs in from the face: the crack goes in with whoever digs, and the last of the rock opens the whole room.
func _open(g, s) -> void:
	_stand(g.players[0], (Vector2(s.plan["tile"]) + Vector2(0.5, 0.6)) * TILE)
	await _frames(2)
	for t in s.way:
		_dig(g, t)
		await _frames(1)


func _grotto() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	for kind in ["crystal", "bats", "cache", "frozen"]:
		var s = _find(g, kind)
		if s == null:
			_check(false, "world %d has a %s grotto" % [WORLD, kind])
			continue
		var hidden: bool = s.crack.visible and not g.charts.marks.known().any(func(k): return k[0] == "grotto" and (k[1] as Vector2).distance_to(CracksPlan.middle(s.plan)) < 1.0)
		_dig(g, s.way[0])
		var moved: bool = s.crack.visible and s.foot.y < (s.plan["tile"].y - 0.5) * TILE and not s.open
		await _open(g, s)
		_check(hidden and moved and s.open and not s.crack.visible and s.room.all(func(t): return g.map.kind(t.x, t.y) == LandMap.FLOOR or not g.map.walkable(t.x, t.y)),
			"a %s grotto: the split goes in with you, and %d tiles of rock on it lies open" % [kind, s.way.size()])
		await call("_" + kind, g, s)
	await _end(g)


func _crystal(g, s) -> void:
	_check(s.lights.size() >= 2 and LandLight.extra.filter(func(l): return l.has("grotto")).size() >= 2, "the crystals light it (%d lights)" % s.lights.size())
	var ore := 0
	for t in s.room:
		for o in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if g.map.kind(t.x + o.x, t.y + o.y) in [LandMap.TIN, LandMap.COPPER]:
				ore += 1
	_check(ore >= 3 and ore <= 9, "and there is a little ore in its walls (%d faces)" % ore)


func _bats(g, s) -> void:
	_check(s.waking.size() >= 4 and s.waking.size() <= 6, "%d bats hang asleep as the rock gives way" % s.waking.size())
	var many: int = s.waking.size()
	_check(await _wait(func(): return s.waking.is_empty(), 300) > 0, "and drop off the wall one after another")
	var pack = g.foes.packs.get(-210000 - g.cracks.spots.find(s))
	_check(pack != null and pack.living().size() >= many - 1, "all of them after you")
	for b in pack.living() if pack != null else []:
		b.queue_free()
	await _frames(2)
	var p = g.players[0]
	p.hp = p.max_hp
	var lost: Vector2 = Vector2.ZERO
	for it in g.interactables:
		if str(it["text"]) == "Search the pack" and (it["at"] as Vector2).distance_to(CracksPlan.middle(s.plan) * TILE) < 200.0:
			lost = it["at"]
	var said := await _use_at(g, 0, lost + Vector2(0, 12))
	_check(said == "Search the pack" and s.taken, "somebody lost a pack there (%s)" % said)


func _cache(g, s) -> void:
	var c: Dictionary = {}
	for k in g.loot.chests:
		if int(k["plan"]["id"]) == 9300 + g.cracks.spots.find(s):
			c = k
	_check(not c.is_empty() and c["sprite"].visible and not c["veiled"], "the keepers' chest stands in it")
	_check(not c.is_empty() and not bool(c["plan"].get("blank", false)), "with no Blank stone in it")
	_check(g.foes.nav.steps(Nav.middle_of(s.plan["tile"]), Nav.middle_of(Vector2i(c["plan"]["tile"]) + Vector2i.DOWN)) > 0, "and the way to it is open")


func _frozen(g, s) -> void:
	var it: Dictionary = {}
	for e in g.tools.extras:
		if (e["box"] as Rect2).get_center().distance_to(CracksPlan.middle(s.plan) * TILE) < 130.0 and str(e.get("tool", "")) == "pickaxe":
			it = e
	var bag = g.tools.bag_of(0)
	var count := func(): return ["tin_ore", "potion", "copper_ore"].reduce(func(a, id): return a + bag.count(id), 0)
	var had: int = count.call()
	for k in 4:
		it["strike"].call(0, Vector2.ZERO, 1.0)
	var still: bool = it["can"].call() and count.call() == had
	it["strike"].call(0, Vector2.ZERO, 1.0)
	await _frames(40)
	_check(still and s.taken and not it["can"].call() and count.call() > had, "five blows chip out what is frozen in (%d things)" % (count.call() - had))


# --- The scenes -------------------------------------------------------------------------------------------------------

## A lonely spot that suits `kind`, everybody a good way off from it.
func _spot(g, kind: String, from := 0) -> Vector2i:
	var m: LandMap = g.map
	var n := 0
	for y in range(m.region.position.y + 8, m.region.end.y - 8, 2):
		for x in range(m.region.position.x + 8, m.region.end.x - 8):
			var t := Vector2i(x, y)
			if g.scenes.lonely(t):
				_stand(g.players[0], Nav.middle_of(t) + Vector2(0, 900))
				if Scenes.KINDS[kind].fits(g.scenes, t):
					if n >= from:
						return t
					n += 1
	return Vector2i(-1, -1)


func _scenes() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	g.scenes.on = false
	var p = g.players[0]
	# The fresh kill.
	var t := _spot(g, "kill")
	g.scenes.begin("kill", t)
	var now = g.scenes.now
	await _frames(30)
	var down: bool = now.crows.all(func(c): return c["up"] < 0.0)
	var its: int = g.interactables.size()
	_stand(p, now.at + Vector2(70, 40))
	await _frames(5)
	_check(down and now.crows.all(func(c): return c["up"] >= 0.0), "a fresh kill: the crows go up as you come")
	var said := await _use_at(g, 0, now.bag.position + Vector2(0, 12))
	_check(said == "Search the pack" and now.searched, "and the pack by it is searched once (%s)" % said)
	g.scenes.end()
	await _frames(3)
	_check(g.interactables.size() < its and g.scenes.now == null and is_equal_approx(g.scenes.wait, Scenes.EVERY - 3.0 / 60.0) or absf(g.scenes.wait - Scenes.EVERY) < 0.2, "over, it takes everything of its own away, and the next waits %d seconds" % int(Scenes.EVERY))
	# The stuck goat.
	t = _spot(g, "goat")
	g.scenes.begin("goat", t)
	now = g.scenes.now
	await _frames(2)
	_stand(p, now.at + Vector2(0, 200))
	for k in 3:
		now._strike(now.heaps[2], 1.0)
	await _frames(20)
	_check(now.free and g.loot.drops.lying.any(func(d): return d["item"] == "goat_horn"), "a stuck goat: three blows on the stones let it out, and a horn lies there")
	var rock := 0
	for k in 480:
		await physics_frame
		var gt := Vector2i((now.goat.position / TILE).floor())
		rock += 1 if k > 60 and not g.map.walkable(gt.x, gt.y) else 0
	_check(now.over and now.step == now.road.size() and p.global_position.distance_to(now.goat.position) > Scenes.UNSEEN and rock == 0, "and it is off over the moor, round the rocks, %d away" % int(p.global_position.distance_to(now.goat.position)))
	g.scenes.end()
	await _frames(3)
	await _rivals(g)
	await _thief(g)
	await _end(g)


## Goblins and hounds.
func _rivals(g) -> void:
	var p = g.players[0]
	var t := _spot(g, "rivals")
	g.scenes.begin("rivals", t)
	var now = g.scenes.now
	_stand(p, now.at + Vector2(0, 600))
	var memory: int = g.loot.purses[0].memory
	var lying: int = g.loot.drops.lying.size()
	var fallen := str(g.foes.fallen)
	_check(now.goblins.living().size() == 3 and now.hounds.living().size() == 3 and now.goblins.living()[0].target != p, "rivals: three goblins and three hounds, at each other")
	var least := 6
	var first := -1
	for k in 3600:
		p.hp = p.max_hp
		await physics_frame
		least = now.goblins.living().size() + now.hounds.living().size()
		if least < 6 and first < 0:
			first = k
		if not now.goblins.feud:
			break
	_check(first > 240, "they are still at it some seconds later (the first falls after %.1f s)" % (first / 60.0))
	var won = now.goblins if not now.goblins.living().is_empty() else now.hounds
	_check(not now.goblins.feud and won.living().size() >= 1 and won.living().any(func(e): return e.hp < e.max_hp), "one side wins, and is the worse for it (%d left)" % won.living().size())
	await _frames(120)
	_check(won.living().all(func(e): return e.rivals.is_empty()) and won.living().any(func(e): return e.hp < e.max_hp), "who then keeps its wounds")
	_check(g.loot.drops.lying.size() == lying and str(g.foes.fallen) == fallen and g.loot.purses[0].memory == memory, "those that fell to each other leave nothing, give nobody Memory, and no place's tally counts them")
	_check(p.hp == p.max_hp and not won.hunting() or won.alert, "and nobody far off was hurt")
	g.scenes.end()
	await _frames(3)
	# Near them, they go for you.
	g.scenes.begin("rivals", t)
	now = g.scenes.now
	_stand(p, now.at + Vector2(0, 20))
	var hurt := await _wait(func(): return p.hp < p.max_hp, 600)
	_check(hurt > 0, "stand among them and they go for you as well")
	var foe = now.goblins.living()[0]
	foe.last_hit_by = p
	var earned: int = g.loot.purses[0].memory
	foe.Threat.dealer = p
	foe.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	foe.Threat.dealer = null
	await _frames(2)
	await _frames(60)
	_check((not is_instance_valid(foe) or foe.dead) and g.loot.purses[0].memory > earned, "and one you bring down is yours")
	p.hp = p.max_hp
	g.scenes.end()
	await _frames(3)
	_check(not g.foes.packs.keys().any(func(k): return k <= -200000 and k > -210000), "their groups go with the scene")


func _thief(g) -> void:
	var p = g.players[0]
	var t := _spot(g, "thief")
	if t.x < 0:
		_check(false, "somewhere for a thief")
		return
	g.scenes.begin("thief", t)
	var now = g.scenes.now
	var goblin = now.goblin
	var goal: Vector2 = now.goal
	var from: float = g.foes.nav.steps(goblin.global_position, goal)
	for k in 420:
		_stand(p, goblin.global_position + (goblin.global_position - goal).normalized() * 100.0)
		p.hp = p.max_hp
		await physics_frame
		if not is_instance_valid(goblin) or now.over:
			break
	_check(is_instance_valid(goblin) and g.foes.nav.steps(goblin.global_position, goal) < from - 12 and p.hp == p.max_hp, "a thief runs for his camp and does not fight")
	_check(not g.fight_near(0), "being near him is no fight")
	goblin.Threat.dealer = p
	goblin.last_hit_by = p
	goblin.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	goblin.Threat.dealer = null
	await _frames(3)
	_check((not is_instance_valid(now) or now.over) and (not is_instance_valid(goblin) or goblin.dead), "caught, he drops the sack, and that is the end of it")
	g.scenes.end()
	await _frames(3)


## Player p walks (as fast as anybody walks, round the rocks) toward `to` for this tick.
func _toward(g, p, to: Vector2) -> void:
	var way: PackedVector2Array = g.foes.nav.path(p.global_position, to)
	var next := to
	for k in range(1, way.size()):
		if p.global_position.distance_to(way[k]) > 14.0:
			next = way[k]
			break
	p.input.move = (next - p.global_position).normalized()


## A thief with a long way home, and somebody on the far side of him whom he has yet to see.
func _thief_far(g) -> bool:
	var s = g.scenes
	var p = g.players[0]
	for from in range(0, 400, 7):
		var t := _spot(g, "thief", from)
		if t.x < 0:
			return false
		var goal: Vector2 = s.camp_for(t)
		var at := Nav.middle_of(t)
		if g.foes.nav.steps(at, goal) < 66:
			continue
		var free: Vector2i = g.foes.nav.nearest_free(Nav.tile_of(at + (at - goal).normalized() * 420.0), 4)
		var by := Nav.middle_of(free)
		if free.x < 0 or by.distance_to(at) < 350.0 or not g.foes.nav.clear(by, at) \
				or g.foes.nav.steps(by, goal) < g.foes.nav.steps(at, goal) + 9:       # (his way leads away from them, not past them)
			continue
		s.begin("thief", t)
		_stand(p, by)
		return true
	return false


## The whole of a chase on foot: from first sight until he is caught (`keep` 0), or home with somebody `keep` behind him.
## {ran: how far he went, back: the most he ever turned back, slow: ticks he had calmed down, ticks, walked}.
func _chase(g, keep: float) -> Dictionary:
	var p = g.players[0]
	var now = g.scenes.now
	var goblin = now.goblin
	var last: Vector2 = goblin.global_position
	var least := INF
	var out := {"ran": 0.0, "back": 0.0, "ticks": 0, "kept": true, "seen": false, "walked": 0.0, "slow": 0}
	for k in 4000:
		var off: float = p.global_position.distance_to(goblin.global_position)
		if off > keep:
			_toward(g, p, goblin.global_position)
		else:
			p.input.move = Vector2.ZERO
		p.hp = p.max_hp
		var was: Vector2 = p.global_position
		await physics_frame
		if g.scenes.now != now or not is_instance_valid(goblin):
			out["kept"] = false
			break
		out["seen"] = out["seen"] or now.pack.alert
		if not out["seen"]:
			continue
		out["ticks"] += 1
		out["walked"] += p.global_position.distance_to(was)
		out["slow"] += 1 if not now.pack.alert else 0             # (his group has lost interest: he would walk back)
		out["ran"] += goblin.global_position.distance_to(last)
		last = goblin.global_position
		var to_go: float = g.foes.nav.steps(last, now.goal)
		least = minf(least, to_go)
		out["back"] = maxf(out["back"], to_go - least)
		if now.over or (keep <= 0.0 and off < 46.0):
			break
	p.input.move = Vector2.ZERO
	return out


## Darren's own way of meeting one: on foot, all the way.
func _chases() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	g.scenes.on = false
	var p = g.players[0]
	_check(_thief_far(g), "somewhere for a thief with a long way home")
	var now = g.scenes.now
	var c := await _chase(g, 0.0)
	_check(c["seen"] and c["kept"] and not now.over and c["ran"] > 1400.0 and c["back"] <= 3.0 and c["slow"] == 0, "chased at a plain walk (%d) he never turns round: caught after %.0f s and %d of his way (%.0f tiles back at most)" % [int(c["walked"] / c["ticks"] * 60.0), c["ticks"] / 60.0, int(c["ran"]), c["back"]])
	var goblin = now.goblin
	goblin.Threat.dealer = p
	goblin.last_hit_by = p
	goblin.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	goblin.Threat.dealer = null
	await _frames(3)
	_check(not is_instance_valid(now) or now.over, "and he drops the sack")
	g.scenes.end()
	await _frames(3)
	# And one who gets home, with somebody behind him all the way.
	_check(_thief_far(g), "another")
	now = g.scenes.now
	c = await _chase(g, 230.0)
	goblin = now.goblin
	_check(c["kept"] and now.over and c["back"] <= 3.0 and c["slow"] == 0 and goblin.global_position.distance_to(now.goal) < 80.0, "with somebody 230 behind him all the way he gets home (%.0f s)" % (c["ticks"] / 60.0))
	await _frames(240)
	_check(g.scenes.now == now and is_instance_valid(goblin) and not goblin.dead and goblin.modulate.a > 0.99 and goblin.global_position.distance_to(now.goal) < 100.0, "and stands there with it: he does not vanish before anybody's eyes")
	await _taken_unseen(g, "a thief who is home")
	await _end(g)


## The scene that is on is over: it stays while any of it could be on a screen, and goes once none could.
func _taken_unseen(g, what: String) -> void:
	var now = g.scenes.now
	var at: Vector2 = now.at
	var kept := true
	for off in [Vector2(505, 0), Vector2(-505, 270), Vector2(0, 285), Vector2(700, 0)]:
		_stand(g.players[0], at + off)
		await _frames(3)
		kept = kept and g.scenes.now == now
	for off in range(900, 2000, 100):
		_stand(g.players[0], at + Vector2(off, 0))
		await _frames(2)
		if g.scenes.now == null:
			break
	_check(kept and g.scenes.now == null, "%s: nothing of it goes while it could be on the screen, all of it once it could not" % what)


## Every kind, over, with somebody still near; and none by what anybody has built.
func _gone() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	g.scenes.on = false
	var p = g.players[0]
	p.unhurt = true
	for kind in ["kill", "goat", "thief", "rivals"]:
		var t := _spot(g, kind)
		g.scenes.begin(kind, t)
		var now = g.scenes.now
		_stand(p, now.at + Vector2(0, 260))
		if kind == "goat":
			for k in 3:
				now._strike(now.heaps[2], 1.0)
			await _wait(func(): return now.step == now.road.size(), 900)
		elif kind == "kill":
			now._search(0)
		else:
			for pack in g.foes.packs.values().filter(func(q): return q.id <= -200000 and q.id > -210000):
				for e in pack.members.duplicate():
					e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
		if not now.over:
			_check(false, "%s is over" % kind)
		await _taken_unseen(g, kind)
	# The base.
	for id in ["wall_wood", "floor_plank", "door_wood", "chair", "workbench"]:
		var t := _spot(g, "kill", 30)
		for from in range(30, 300, 10):          # (somewhere it can be built)
			t = _spot(g, "kill", from)
			if range(-2, 3).all(func(x): return range(-1, 2).all(func(y): return g.homes.open(t + Vector2i(9 + x, y)))):
				break
		if id == "door_wood":
			g.homes.put("wall_wood", t + Vector2i(8, 0), t, 0, -1, true)
			g.homes.put("wall_wood", t + Vector2i(10, 0), t, 0, -1, true)
		var said: String = g.homes.put(id, t + Vector2i(9, 0), t, 0, -1, true)
		var near := 0
		for y in range(-10, 11):
			for x in range(-10, 30):
				near += 1 if g.scenes.lonely(t + Vector2i(x, y)) else 0
		_check(said == "" and near == 0, "none by a %s somebody has built, nor for a good way round it%s" % [id, " (%s)" % said if said != "" else ""])
	await _end(g)


# --- When one may start -----------------------------------------------------------------------------------------------

func _when() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	var p = g.players[0]
	var s = g.scenes
	_check(is_equal_approx(s.wait, Scenes.FIRST - 4.0 / 60.0) or s.wait > Scenes.FIRST - 1.0, "none in a world's first %d seconds" % int(Scenes.FIRST))
	var home := Nav.middle_of(g.map.spawn)
	_stand(p, home)
	s.wait = 0.0
	await _frames(900)
	_check(s.now == null, "none while everybody is at home")
	# On the moor: they come, out of sight, never the same twice running, no more than twice each a day.
	var outs := [0, 150, 300, 450].map(func(n): return _spot(g, "kill", PLACE + n))        # (not always from the one place)
	var out: Vector2i = outs[0]
	var came: Array = []
	var waits: Array = []
	var seen := 0
	var close := 0
	var none := 0
	for k in 60:
		s.wait = 0.0
		s._look = 0.0
		_stand(p, Nav.middle_of(outs[k % outs.size()]))
		p.hp = p.max_hp
		var n := await _wait(func(): return s.now != null, 1800)
		if n < 0:                                # (no room for the one that would suit, from here)
			none += 1
			if none > 7 or came.size() >= 8:
				break
			continue
		waits.append(n / 60.0)
		came.append(s.what)
		if p.global_position.distance_to(s.now.at) < Scenes.UNSEEN:
			seen += 1
		if not s.lonely(Vector2i((s.now.at / TILE).floor())) and s.what != "goat":
			close += 1
		s.end()
	var twice := range(1, came.size()).filter(func(k): return came[k] == came[k - 1])
	_check(came.size() >= 3 and came.size() <= 8 and seen == 0 and close == 0, "out on the moor %d come in a day, all out of sight and away from everything: %s (%.0f s to find a place on average)" % [came.size(), ", ".join(came), waits.reduce(func(a, b): return a + b, 0.0) / maxf(waits.size(), 1.0)])
	_check(twice.is_empty() and Scenes.KINDS.keys().all(func(k): return came.count(k) in range(1, Scenes.A_DAY + 1)), "never the same twice running, all four kinds, none more than twice a day")
	s.today.clear()
	# Not at night, in a fight, with somebody down, under the hill, at a boss.
	var may := func() -> bool: return s._quiet()
	_check(may.call(), "(by day, with nothing on, one may)")
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	await _frames(2)
	_check(not may.call(), "none in the dark")
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	await _frames(2)
	p.is_down = true
	_check(not may.call(), "none while somebody is down")
	p.is_down = false
	s.on = false
	s.begin("rivals", _spot(g, "rivals"))
	_stand(p, s.now.at + Vector2(0, 200))
	await _frames(2)
	_check(g.fight_near(0) and not may.call(), "none in a fight")
	s.end()
	await _frames(3)
	_stand(p, Nav.middle_of(g.map.mouth + Vector2i(0, -3)))
	for c in s.game.cracks.spots:
		if c.plan["kind"] == "crystal":
			await _open(g, c)
			_stand(p, CracksPlan.middle(c.plan) * TILE)
			break
	await _frames(2)
	_check(not may.call(), "none while somebody is under the hill")
	_stand(p, Nav.middle_of(out))
	if g.crown != null:
		g.crown.lab_start() if g.crown.has_method("lab_start") else g.start_boss("rattlecrown")
		await _frames(10)
		_check(g.crown.fighting() and not may.call(), "none during a boss's fight")
	await _end(g)
	# One left behind is taken away, and one nobody comes to.
	g = _game(WORLD, 1, {}, true)
	await _frames(4)
	g.scenes.on = false
	g.scenes.begin("kill", _spot(g, "kill", 40))
	_stand(g.players[0], g.scenes.now.at + Vector2(Scenes.LEFT + 200.0, 0))
	await _frames(3)
	_check(g.scenes.now == null, "one everybody has left behind is taken away")
	await _end(g)


# --- Two players ------------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, {}, true)
	await _frames(4)
	g.scenes.on = false
	var s = g.beacons.spots[0]
	g.tools.bag_of(1).add("wood", 10)
	_stand(g.players[0], s.foot + Vector2(60, 60))
	_check(await _use_at(g, 1, s.foot + Vector2(0, 26)) == "Feed the beacon (10 wood)" and s.lit, "the second player feeds a beacon out of their own bag")
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	_stand(g.players[0], s.foot + Vector2(20, 60))
	_stand(g.players[1], s.foot + Vector2(Beacons.SAFE + 4.0, 0) * TILE)
	_check(g.night.hunted() == g.players[1], "by night only the one away from it is hunted")
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var t := _spot(g, "rivals")
	_stand(g.players[0], Nav.middle_of(t) + Vector2(0, 700))
	_stand(g.players[1], Nav.middle_of(t) + Vector2(60, 700))
	g.scenes.begin("rivals", t)
	await _frames(240)
	var went: bool = g.scenes.now.met
	_check(not went and g.scenes.now != null, "two players, one scene: nobody near, and it goes on without them")
	_stand(g.players[1], g.scenes.now.at + Vector2(0, 30))
	var hit := await _wait(func(): return g.players[1].hp < g.players[1].max_hp, 600)
	_check(hit > 0 and g.players[0].hp == g.players[0].max_hp, "whoever comes near is in it, and the other is not")
	_check(g.scenes.net_state().size() > 6 and g.beacons.net_state().size() == g.beacons.spots.size() and g.cracks.net_state().size() == g.cracks.spots.size(), "all of it is in what two computers compare")
	await _end(g)


# --- The save ---------------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD, 1, {}, true)
	await _frames(4)
	var b = g.beacons.spots[1]
	g.tools.bag_of(0).add("wood", 10)
	g.beacons.feed(0, b)
	for kind in ["crystal", "bats", "cache", "frozen"]:
		var s = _find(g, kind)
		if s != null:
			await _open(g, s)
			s.taken = kind != "cache"
	g.scenes.last = "goat"
	await _frames(5)
	var was: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var kinds: PackedByteArray = g.map.kinds.duplicate()
	var lay := str([g.beacon_plan.map(func(x): return x["tile"]), g.cracks.spots.map(func(x): return [x.plan["tile"], x.plan["kind"], x.open, x.taken])])
	var lights := LandLight.extra.filter(func(l): return l.has("grotto") or l.has("beacon")).size()
	await _end(g)
	g = _game(WORLD, 1, was, true)
	await _frames(4)
	var now := str([g.beacon_plan.map(func(x): return x["tile"]), g.cracks.spots.map(func(x): return [x.plan["tile"], x.plan["kind"], x.open, x.taken])])
	_check(now == lay, "a saved world has every beacon and grotto where it was, the opened ones open and what was taken gone")
	_check(g.beacons.spots[1].lit and g.beacons.spots.filter(func(x): return x.lit).size() == 1, "the beacon still burns")
	_check(g.map.kinds == kinds, "and the land is the same tile for tile, the crystals' ore with it")
	_check(LandLight.extra.filter(func(l): return l.has("grotto") or l.has("beacon")).size() == lights, "with the same lights (%d)" % lights)
	_check(g.scenes.last == "goat", "and it knows which scene came last")
	await _end(g)
	# What is not ours in a save harms nothing.
	var odd := was.duplicate(true)
	odd["beacons"] = [[1], "x", [99999, 3, 0], [5, "a", 1]]
	odd["cracks"] = {"no": 1}
	odd["scenes"] = 7
	g = _game(WORLD, 1, odd, true)
	await _frames(4)
	_check(g.beacons.spots.is_empty() and g.scenes.last == "", "a save with nonsense in it opens")
	await _end(g)


## A world from before there were any: somebody dug and built where they would lie.
func _older() -> void:
	var fresh = Highlands.new()
	fresh.world_seed = WORLD
	fresh.world_save = {"form": WorldGen.FIRST, "lay": 0, "land": WorldGen.GEN, "seed": WORLD}
	fresh.lay_land()
	var c: Dictionary = fresh.crack_plan[0]
	var b: Dictionary = fresh.beacon_plan[0]
	var dug: Vector2i = CracksPlan.room(c)[3]
	fresh.free()
	for form in [WorldGen.FIRST, WorldGen.NEWEST]:
		var old := {"form": form, "lay": 0, "land": WorldGen.GEN, "seed": WORLD, "dug": [float(dug.y * LandMap.SIZE + dug.x)] if form == WorldGen.FIRST else [],
			"built": {"floors": [[float(b["tile"].x), float(b["tile"].y), "wood"]]} if form == WorldGen.FIRST else {}}
		var g = _game(WORLD, 1, old, true)
		await _frames(4)
		_check(g.beacons.spots.size() >= 3 and g.cracks.spots.size() >= 7, "a world from before, form %d, is given them too (%d beacons, %d cracks)" % [form, g.beacons.spots.size(), g.cracks.spots.size()])
		if form == WorldGen.FIRST:
			_check(not g.cracks.spots.any(func(s): return s.open or dug in s.room or dug in s.way), "but no grotto where somebody has dug")
			_check(not g.beacons.spots.any(func(s): return s.tile == b["tile"]), "and no beacon where somebody has built")
		await _end(g)
	# One that version 166 saved, with somebody's digging and building in it.
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/world_from_166.json"))["save"]
	var bare = _game(int(kept["seed"]), 1, kept.merged({"beacons": [], "cracks": []}))
	await _frames(4)
	var stood: Array = bare.map.things.map(func(t): return [t["n"], int(t["x"]), int(t["y"])])
	var kinds: PackedByteArray = bare.map.kinds.duplicate()
	var built := str(bare.homes.data())
	await _end(bare)
	var g = _game(int(kept["seed"]), 1, kept)
	await _frames(4)
	var stands: Array = g.map.things.map(func(t): return [t["n"], int(t["x"]), int(t["y"])])
	var ours: Array = g.beacon_plan + g.crack_plan
	var gone := stood.filter(func(t): return not t in stands)
	var far := gone.filter(func(t): return not ours.any(func(o): return Vector2(t[1], t[2]).distance_to(Vector2(o["tile"]) * 16.0) < 90.0))
	_check(g.map.kinds == kinds and str(g.homes.data()) == built and far.is_empty() and gone.size() < 40, "the world from version 166 has the same land and the same buildings, and only %d plants gone from round them %s" % [gone.size(), str(far.slice(0, 3))])
	_check(g.beacons.spots.size() >= 3 and g.cracks.spots.size() >= 7 and not g.cracks.spots.any(func(s): return s.open), "with %d beacons and %d shut grottos of its own" % [g.beacons.spots.size(), g.cracks.spots.size()])
	await _end(g)
