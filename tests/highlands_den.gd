extends SceneTree
## Checks for the Hound Den's tunnels and Nib the pup (den_plan.gd, den.gd, nib.gd): where the tunnels are cut on a
## land and that they reach nobody else's, who lives in them, the way in, the fallen adventurer and the loose bones,
## winning Nib and how he follows, stays and goes home, the buried caches and the shovel, what Pip sells and what the
## animals leave, two players, and what the world's save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_den.gd [-- only=plans|inside|remains|nib|caches|shop|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const Den := preload("res://scripts/highlands/den.gd")
const Nib := preload("res://scripts/highlands/nib.gd")
const Mites := preload("res://scripts/highlands/mites.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [6, 13, 25, 31, 52, 4242, 424242]
const WORLD := 424242
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_den_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Until `done` says so, at most `most` ticks. How many it took, or -1.
func _until(done: Callable, most: int) -> int:
	for i in most:
		if done.call():
			return i
		await physics_frame
	return -1


func _game(seed_value: int, players := 1, foes := false, save := {}, who := {}):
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


func _prompt(g, text: String, i := 0) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(i)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(i)) and (it["at"] as Vector2).distance_to(g.players[i].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return true
	return false


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
		_clear_of_others()
	if only in ["", "inside"]:
		await _inside()
	if only in ["", "remains"]:
		await _remains()
	if only in ["", "nib"]:
		await _nib()
	if only in ["", "caches"]:
		await _caches()
	if only in ["", "shop"]:
		await _shop()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	print("%s  the Hound Den: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where everything is put -----------------------------------------------------------------------------

func _reach(m: LandMap, from: Vector2i, box: Rect2i, shut := {}) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if not shut.has(n) and not seen.has(n) and box.has_point(n) and m.walkable(n.x, n.y):
				seen[n] = true
				todo.append(n)
	return seen


func _plans() -> void:
	var n := {"ok": 0, "same": 0, "rock": 0, "whole": 0, "sealed": 0, "chest": 0, "chests": 0, "apart": 0, "size": 0, "caches": 0, "open": 0, "far": 0, "mouth": 0,
			"kept": 0, "big": 0, "cut": 0, "again": 0, "built": 0, "sides": 0, "bed": 0}
	var least := 9.0
	var wides := {}
	var words := ""
	for seed_value in SEEDS:
		var m := WorldGen.make(seed_value)
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var numbers := chests.size()
		var before := m.kinds.duplicate()
		var plan := DenPlan.make(m, chests)
		n["same"] += 1 if str(plan) == str(DenPlan.make(m, chests)) and m.kinds == before else 0
		var spots: Array = plan["caches"]
		n["caches"] += 1 if spots.size() == DenPlan.CACHES else 0
		if spots.size() < DenPlan.CACHES:
			words += " %d has %d caches;" % [seed_value, spots.size()]
		n["open"] += 1 if spots.all(func(t): return m.kind(t.x, t.y) == LandMap.GRASS) else 0
		n["far"] += 1 if spots.all(func(t): return Vector2(t).distance_to(Vector2(m.mouth)) >= DenPlan.CACHE_FROM - 1.5) else 0
		if not bool(plan["ok"]):
			words += " %d has no tunnels;" % seed_value
			continue
		n["ok"] += 1
		var tiles: Array = DenPlan.tiles(plan)
		n["rock"] += 1 if tiles.all(func(t): return m.kind(t.x, t.y) == LandMap.ROCK and m.veil_at(t.x, t.y) < 0) else 0
		DenPlan.move_chest(m, plan, chests)
		DenPlan.stamp(m, plan)
		# Cut wider (26 December), the save's own cut again on a fresh land, and round what somebody hung on the rock.
		var first := {}
		for t in tiles:
			first[t] = true
		var stamped := m.kinds.duplicate()
		var torch: Vector2i = plan["deep"].position + Vector2i(3, plan["deep"].size.y)
		var other := {"ok": true, "used": plan.duplicate(true), "kept": plan.duplicate(true)}
		DenPlan.widen(m, plan)
		var wide: Array = plan["wide"]
		var now := m.kinds.duplicate()
		n["cut"] += 1 if wide.all(func(t): return stamped[t.y * LandMap.SIZE + t.x] == LandMap.ROCK) else 0
		tiles = DenPlan.tiles(plan)
		n["kept"] += 1 if first.keys().all(func(t): return m.kind(t.x, t.y) == LandMap.FLOOR) and tiles.size() == first.size() + wide.size() else 0
		var share := float(tiles.size()) / float(first.size())
		least = minf(least, share)
		n["big"] += 1 if share > 1.55 else 0
		var cols: Vector2i = plan["cols"]
		wides[cols.y - cols.x + 1] = int(wides.get(cols.y - cols.x + 1, 0)) + 1
		var side := true
		for k in 3:
			side = side and LandMap.rocky(m.kind(plan["gap"].x + cols.x - 1, plan["gap"].y - k)) and LandMap.rocky(m.kind(plan["gap"].x + cols.y + 1, plan["gap"].y - k))
			for x in range(cols.x, cols.y + 1):
				side = side and m.kind(plan["gap"].x + x, plan["gap"].y - k) == LandMap.FLOOR and m.walkable(plan["mouth"].x + x, plan["mouth"].y)
		n["sides"] += 1 if side else 0
		m.kinds = stamped.duplicate()
		DenPlan.widen(m, other["kept"], {}, JSON.parse_string(JSON.stringify(DenPlan.data(plan))))
		n["again"] += 1 if m.kinds == now and str(other["kept"]["props"]) == str(plan["props"]) and str(DenPlan.data(other["kept"])) == str(DenPlan.data(plan)) else 0
		m.kinds = stamped.duplicate()
		var used := {}
		for y in range(-1, 2):
			for x in range(-1, 2):
				used[torch + Vector2i(x, y)] = true
		DenPlan.widen(m, other["used"], used)
		n["built"] += 1 if used.keys().all(func(t): return m.kind(t.x, t.y) == stamped[t.y * LandMap.SIZE + t.x]) else 0
		m.kinds = now
		n["bed"] += 1 if plan["props"].all(func(q): return wide.has(q[0]) and not m.walkable(q[0].x, q[0].y - 1)) else 0
		var box := Rect2i(plan["mouth"] - Vector2i(60, 60), Vector2i(120, 120))
		var all := _reach(m, plan["mouth"], box)
		n["whole"] += 1 if tiles.all(func(t): return all.has(t)) else 0
		# (with the opening shut, nothing in the tunnels can be walked to: they touch nobody else's ground)
		var door := {}
		for x in range(cols.x, cols.y + 1):
			door[plan["gap"] + Vector2i(x, 0)] = true
		var outside := _reach(m, plan["mouth"], box, door)
		n["sealed"] += 1 if not tiles.any(func(t): return outside.has(t) and t.y < plan["mouth"].y) else 0
		n["mouth"] += 1 if m.walkable(plan["mouth"].x, plan["mouth"].y) and m.sites["den"]["den_mouth"] == plan["mouth"] else 0
		var own: Array = chests.filter(func(c): return int(c.get("pocket", -1)) == int(m.sites["den"]["pocket"]) and str(c.get("kind", "")) == "site")
		n["chest"] += 1 if own.size() == 1 and (plan["deep"] as Rect2i).has_point(own[0]["tile"]) and own[0]["tile"] != plan["remains"] else 0
		n["chests"] += 1 if chests.size() == numbers else 0
		n["apart"] += 1 if not (plan["deep"] as Rect2i).intersects(plan["mid"]) and not (plan["hole"] as Rect2i).intersects(plan["mid"]) and not (plan["hole"] as Rect2i).intersects(plan["deep"]) else 0
		n["size"] += 1 if int(plan["steps"]) >= DenPlan.LONG - 4 and int(plan["steps"]) <= DenPlan.LONGEST + 1 else 0
	var all_n := SEEDS.size()
	_check(n["ok"] == all_n, "every land's Den has its tunnels (%d of %d;%s)" % [n["ok"], all_n, words])
	_check(n["same"] == all_n, "the same land always gives the same tunnels, and working them out changes nothing")
	_check(n["rock"] == n["ok"], "they are cut out of plain rock only, never a hidden room or somebody else's place")
	_check(n["whole"] == n["ok"], "every tile of them can be walked to from the mouth")
	_check(n["sealed"] == n["ok"], "and only through the mouth")
	_check(n["cut"] == n["ok"] and n["kept"] == n["ok"], "cut wider out of plain rock, every tile of the first tunnels is still floor")
	_check(n["big"] == n["ok"], "and the cave is bigger on every land (the least %.1f times)" % least)
	_check(n["sides"] == n["ok"], "its opening is clear floor four deep between solid rock, level with the ground before it (tiles wide, and on how many lands: %s)" % str(wides))
	_check(n["again"] == n["ok"], "a world's save cuts the very same tiles again")
	_check(n["built"] == n["ok"], "the rock somebody has hung or built something on is left standing")
	_check(n["bed"] == n["ok"], "the ribs and skulls stand against the new walls, never where the first tunnels ran")
	_check(n["mouth"] == n["ok"], "the mouth stands on open ground, and the snow is told where it is")
	_check(n["chest"] == n["ok"] and n["chests"] == n["ok"], "the Den's chest stands in the deepest chamber, and no chest changed its number")
	_check(n["apart"] == n["ok"] and n["size"] == n["ok"], "the three chambers are apart, a fair walk in")
	_check(n["caches"] == all_n and n["open"] == all_n and n["far"] == all_n, "ten caches lie buried in the open moor of every land, none near the cave (%d, %d, %d)" % [n["caches"], n["open"], n["far"]])


## Cut wider, the tunnels leave three tiles of rock round everything buried or tucked in near them: worked out on whole
## lands, and in a saved world whose own Forge Spark lies where a chamber would have grown.
func _clear_of_others() -> void:
	var lands := 0
	var clear := 0
	var words := ""
	for seed_value in SEEDS:
		var g = Highlands.new()
		g.world_seed = seed_value
		g.begin()
		g.lay_land()
		lands += 1
		var near := _nearest_other(g)
		clear += 1 if near == "" else 0
		words += near
		g.free()
	_check(clear == lands, "the wider tunnels stay clear of every Forge Spark, mites' nest and stash (%d of %d lands%s)" % [clear, lands, words])
	var g = Highlands.new()
	g.world_seed = WORLD
	g.begin()
	g.lay_land()
	var wide: Array = g.den_plan["wide"]
	var first: Array = DenPlan.tiles(g.den_plan).filter(func(t): return not wide.has(t))
	g.free()
	var spot := Vector2i(-1, -1)
	for t: Vector2i in wide:             # (a pocket of its own in what was rock before they were cut wider)
		if not first.any(func(f): return maxi(absi(f.x - t.x), absi(f.y - t.y)) < 3) and spot.x < 0:
			spot = t
	g = Highlands.new()
	g.world_seed = WORLD
	g.world_save = {"seed": WORLD, "land": WorldGen.GEN, "sparks": {"spots": [[spot.x, spot.y, 0]]}}
	g.begin()
	g.lay_land()
	wide = g.den_plan["wide"]
	_check(spot.x >= 0 and not wide.is_empty() and wide.all(func(t): return maxi(absi(t.x - spot.x), absi(t.y - spot.y)) > 4), "and of the Sparks an older world's save has (one at %s)" % spot)
	g.free()


## What else lies nearer to a tile the tunnels were widened by than it may, in words, or "".
func _nearest_other(g) -> String:
	var others: Array = []               # [what, tile, how far each way must stay rock]
	for s in g.spark_plan["spots"]:
		others.append(["a Spark", s["tile"], 4])
	for n in g.mite_plan:
		others.append(["a nest", n["ore"], Mites.VEIN + 3])
	for s in g.stash_plan:
		others.append(["a stash", s["tile"], 3])
	for t: Vector2i in g.den_plan["wide"]:
		for o in others:
			if maxi(absi(t.x - o[1].x), absi(t.y - o[1].y)) <= int(o[2]):
				return "; %s at %s on %d" % [o[0], o[1], g.world_seed]
	return ""


# --- Who lives there, and the way in --------------------------------------------------------------------------------

func _inside() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var d = g.den
	var p = g.players[0]
	p.unhurt = true
	_check(d.ok() and d.groups.size() == 3, "the Den's three packs are known (%s)" % str(d.groups))
	var deep: Dictionary = g.foes.plan[int(d.groups["deep"])]
	_check((d.plan["deep"] as Rect2i).has_point(Vector2i((deep["home"] as Vector2).floor())) and (deep["members"] as Array).any(func(m): return bool(m[1])), "the leader and its pack live in the deepest chamber")
	_check(str(deep["site"]) == "den" and str(Loot.HORN["hound"]) == "horn_mouthpiece" and (deep["members"] as Array).all(func(m): return str(m[0]) == "hound"), "and it is still the leader that carries the horn's mouthpiece")
	var others: int = g.foes.plan.filter(func(o): return not str(o.get("site", "")) in ["gorge_hounds", "fault_altar", "hide_goat"] and str(o["what"]) != "mites").size()     # (Echo Gorge's, the Fault's, the Ore Mites and the penned goats come later still)
	_check(int(d.groups["mid"]) == others - 2 and int(d.groups["yard"]) == others - 1, "the two new packs are numbered after every older one")
	# The mouth.
	var foot: Vector2 = d.mouth_foot()
	_stand(p, foot + Vector2(0, 50))
	await _frames(30)
	_check(is_equal_approx(d.mouth.modulate.a, 1.0), "the mouth stands solid while you are before it")
	p.input.move = Vector2.UP
	var got := await _until(func(): return d.in_tunnels(p.global_position) and p.global_position.y < foot.y - 40.0, 180)
	p.input.move = Vector2.ZERO
	_check(got >= 0, "you walk straight in through it")
	_stand(p, foot + Vector2(0, -20))
	await _frames(30)
	_check(is_equal_approx(d.mouth.modulate.a, 1.0), "it stays solid while you walk in under it")
	_stand(p, foot + Vector2(0, -74))
	await _frames(30)
	_check(d.mouth.modulate.a < 0.6, "and thins only while its brow would hide you (%.2f)" % d.mouth.modulate.a)
	# Its sides stop you: from before it and from inside, a push at either side goes nowhere.
	var half := 16.0 * float(d.cols().y - d.cols().x + 1)
	for way: float in [-1.0, 1.0]:
		_stand(p, foot + Vector2(way * (half + 18.0), 30))
		p.input.move = Vector2.UP
		await _frames(50)
		p.input.move = Vector2.ZERO
		_check(not d.in_tunnels(p.global_position) and p.global_position.y + 14.0 > foot.y - 20.0, "the rock beside it on the %s stops you" % ("left" if way < 0.0 else "right"))
		_stand(p, foot + Vector2(0, -30))
		p.input.move = Vector2(way, 0)
		await _frames(50)
		p.input.move = Vector2.ZERO
		_check(absf(p.global_position.x - foot.x) < half, "and so does its side from within")
	# The sleepers.
	_stand(p, foot + Vector2(0, -30))
	await _until(func(): return g.foes.packs.get(int(d.groups["mid"])) != null, 120)
	var pack = g.foes.packs.get(int(d.groups["mid"]))
	_check(pack != null and pack.members.size() == Den.MIDDLE, "two hounds are in the middle chamber")
	if pack != null:
		await _frames(4)
		_check(pack.alert or pack.members.all(func(e): return e.life == "sleep"), "asleep")
		_check(pack.members.all(func(e): return d.in_tunnels(e.global_position)), "in the tunnels, not in the rock")
	await _end(g)


# --- The fallen adventurer -----------------------------------------------------------------------------------------

func _remains() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var d = g.den
	var p = g.players[0]
	_check(not _prompt(g, "Search the remains"), "nothing to search from afar")
	_stand(p, d.remains_at() + Vector2(6, 26))
	await _frames(10)
	_check(_prompt(g, "Search the remains") and not _prompt(g, "Take a loose bone"), "the remains can be searched")
	var part: String = d.part()
	_check(part != "" and part == d.part() and not SwingBuild.part_entry(part).is_empty(), "one found weapon part, always the same one (%s)" % part)
	var lay: int = g.loot.drops.lying.size()
	_check(d.search(0) and d.searched, "searched")
	_check(g.loot.drops.lying.size() == lay + 1 and Rarity.part_of(str(g.loot.drops.lying[-1]["item"])) == part, "the part lies beside them")
	_check(not d.search(0) and g.loot.drops.lying.size() == lay + 1, "and only once")
	_check(_prompt(g, "Take a loose bone"), "then a loose bone can be taken")
	_check(d.take_bone(0) and g.tools.bag_of(0).count("bone") == 1, "one")
	_check(not d.take_bone(0) and not _prompt(g, "Take a loose bone"), "and no second while you have it")
	await _end(g)


# --- Nib -----------------------------------------------------------------------------------------------------------

func _nib() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var d = g.den
	var nib = d.nib
	var p = g.players[0]
	var bag = g.tools.bag_of(0)
	_check(d.in_tunnels(nib.at) and nib.mode == "hole" and nib.anim == "sleep", "the pup sleeps in his hole")
	_stand(p, nib.at + Vector2(-40, 14))
	await _frames(150)
	_check(nib.anim == "idle", "and wakes when you come (%s)" % nib.anim)
	_check(_prompt(g, "Hold out your hand to the pup"), "with no food you can only hold out your hand")
	_check(not nib.feed(0) and not nib.won, "which does not win him")
	bag.add("bone", 1)
	_check(nib.words(0) == "Give the pup a bone", "a bone would")
	bag.add("meat", 2)
	_check(nib.words(0) == "Give the pup some meat", "and meat is offered first")
	nib.use(0)
	_check(nib.won and nib.mode == "follow" and nib.owner_i == 0 and bag.count("meat") == 1 and bag.count("bone") == 1, "fed one piece of meat he is won, and follows")
	# Out through the tunnels after you, and round the rock.
	_stand(p, d.mouth_foot() + Vector2(0, 60))
	var in_rock := 0
	var got := -1
	for i in 1200:
		await physics_frame
		if not g.map.walkable(floori(nib.at.x / TILE), floori(nib.at.y / TILE)):
			in_rock += 1
		if nib.at.distance_to(p.global_position + Vector2(0, 14)) < Nib.HEEL + 4.0:
			got = i
			break
	_check(got >= 0, "he finds his own way out of the tunnels to you (%.1f seconds)" % (got / 60.0))
	_check(in_rock == 0, "never through the rock (%d ticks)" % in_rock)
	# A walk: he keeps up, and does not stand on your feet.
	for c in nib.caches:
		c["state"] = "dug"
	var most := 0.0
	var way := _open_way(g, p.global_position)
	p.input.move = way
	for i in 240:
		await physics_frame
		if i > 90:
			most = maxf(most, nib.at.distance_to(p.global_position + Vector2(0, 14)))
	p.input.move = Vector2.ZERO
	_check(most < 230.0, "walking, he keeps up with you (never more than %.0f behind)" % most)
	await _frames(90)
	var rest: float = nib.at.distance_to(p.global_position + Vector2(0, 14))
	_check(rest > 20.0 and rest < Nib.HEEL * 1.6 and nib.going == 0.0, "and stops beside you when you stop (%.0f)" % rest)
	# Stay and come.
	_stand(p, nib.at + Vector2(24, 4))
	p.velocity = Vector2(200, 0)
	nib._still[0] = 0.0
	_check(not nib.can(0), "walking past him offers nothing")
	p.velocity = Vector2.ZERO
	await _frames(70)
	_check(_prompt(g, "Stay, Nib"), "standing still by him you can tell him to stay")
	nib.use(0)
	var spot: Vector2 = nib.at
	_stand(p, spot + way * 260.0)
	await _frames(120)
	_check(nib.mode == "stay" and nib.at == spot, "and he stays")
	_stand(p, spot + Vector2(24, 4))
	await _frames(70)
	_check(_prompt(g, "Come along, Nib"), "until you tell him to come")
	nib.use(0)
	_check(nib.mode == "follow", "and he does")
	# Left far behind, he goes home; from there he can be fetched again.
	_stand(p, Vector2(g.map.spawn) * TILE)
	got = await _until(func(): return nib.mode == "home", 400)
	_check(got >= 0 and nib.at == nib.home_at(), "left far behind he goes home to the cave (%.1f seconds)" % (got / 60.0))
	_check(g.map.walkable(floori(nib.at.x / TILE), floori(nib.at.y / TILE)), "and waits on open ground")
	_stand(p, nib.at + Vector2(-14, 20))
	await _frames(75)
	_check(nib.at.distance_to(Vector2(g.map.mouth) * TILE) < 14.0 * TILE, "near the cave mouth (%.0f tiles)" % (nib.at.distance_to(Vector2(g.map.mouth) * TILE) / TILE))
	_check(_prompt(g, "Come along, Nib"), "you can fetch him there")
	nib.use(0)
	_check(nib.mode == "follow" and nib.owner_i == 0, "and he comes along")
	await _end(g)


## A way over open ground from here, for a walk of 14 tiles.
func _open_way(g, from: Vector2) -> Vector2:
	for k in 16:
		var d := Vector2.from_angle(float(k) * TAU / 16.0)
		if g.foes.nav.clear(from, from + d * 14.0 * TILE):
			return d
	for k in 16:
		var d := Vector2.from_angle(float(k) * TAU / 16.0)
		if g.foes.nav.clear(from, from + d * 6.0 * TILE):
			return d
	return Vector2.DOWN


# --- The caches ----------------------------------------------------------------------------------------------------

func _caches() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var nib = g.den.nib
	var p = g.players[0]
	var bag = g.tools.bag_of(0)
	_check(nib.caches.size() == DenPlan.CACHES and nib.caches.all(func(c): return not c["node"].visible), "ten caches, none of them to be seen")
	var c: Dictionary = nib.caches[0]
	_stand(p, c["at"] + Vector2(20, 30))
	await _frames(60)
	_check(str(c["state"]) == "" and not _prompt(g, "Dig here"), "you find nothing there without Nib")
	nib.won = true
	nib.owner_i = 0
	nib._be("follow")
	_stand(p, c["at"] + Vector2(190, 40))
	nib.at = c["at"] + Vector2(150, 40)
	var got := await _until(func(): return nib.mode in ["cache", "bark"], 90)
	_check(got >= 0 and nib.hunt == 0, "Nib smells it (%d ticks)" % got)
	got = await _until(func(): return str(c["state"]) == "found", 400)
	_check(got >= 0 and c["node"].visible and nib.at.distance_to(c["at"]) < 24.0, "runs to it, barks and scrapes the ground open")
	_check(not nib.can(0), "(he takes no orders while he does)")
	_stand(p, c["at"] + Vector2(10, 30))
	got = await _until(func(): return nib.mode == "follow", 700)
	_check(got >= 0, "then he is yours again")
	_check(_prompt(g, "Dig here (you need a shovel)") and not nib.dig(0, 0) and str(c["state"]) == "found", "without a shovel you cannot dig there")
	bag.add("shovel", 1)
	_check(_prompt(g, "Dig here"), "with one you can")
	var held: Dictionary = nib.holds(0)
	var coins: int = g.loot.purses[0].coins
	var item: String = str(held["item"][0])
	var had: int = bag.count(item)
	_check(nib.dig(0, 0) and str(c["state"]) == "dug", "dug up")
	await _frames(90)
	_check(g.loot.purses[0].coins == coins + int(held["coins"]) and bag.count(item) == had + int(held["item"][1]), "what it held is yours (%d coins, %s)" % [int(held["coins"]), str(held["item"])])
	_check(not nib.dig(0, 0) and not _prompt(g, "Dig here"), "once")
	_check(bag.count("shovel") == 1, "and the shovel is kept")
	# What they hold on many lands.
	var parts := 0
	var fine := true
	var all := 0
	for s in 60:
		nib.map = LandMap.new()
		nib.map.seed_value = s
		for k in DenPlan.CACHES:
			var h: Dictionary = nib.holds(k)
			all += 1
			parts += 1 if str(h["part"]) != "" else 0
			fine = fine and int(h["coins"]) >= Nib.CACHE_COINS_MIN and int(h["coins"]) <= Nib.CACHE_COINS_MAX and Bag.NAMES.has(str(h["item"][0])) and h["item"][0] != "passive_blank" and h["item"][0] != "active_blank"
	nib.map = g.map
	_check(fine, "every cache holds a few coins and one thing the squad could get elsewhere")
	_check(absf(float(parts) / all - Nib.CACHE_PART) < 0.05, "about one in five a weapon part (%d of %d)" % [parts, all])
	await _end(g)


# --- The shop, and what the animals leave --------------------------------------------------------------------------

func _shop() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var bag = g.tools.bag_of(0)
	_check(not g.folk.shovel_for(0), "Pip has no shovel to sell before Nib is won")
	g.den.nib.won = true
	_check(g.folk.shovel_for(0) and g.folk.price("shovel") == Folk.SHOVEL_PRICE, "and has one after, for %d coins" % Folk.SHOVEL_PRICE)
	g.loot.purses[0].coins = Folk.SHOVEL_PRICE - 1
	_check(g.folk.buy(0, "shovel") != "" and bag.count("shovel") == 0, "not for less")
	g.loot.purses[0].coins = Folk.SHOVEL_PRICE + 3
	_check(g.folk.buy(0, "shovel") == "" and bag.count("shovel") == 1 and g.loot.purses[0].coins == 3, "bought")
	g.loot.purses[0].coins = 100
	_check(g.folk.buy(0, "shovel") != "" and bag.count("shovel") == 1, "nobody is sold a second")
	_check(str(Loot.DROPS["rock_hare"]).contains("meat") and str(Loot.DROPS["goat"]).contains("meat"), "hares and goats leave meat")
	for id in ["meat", "bone", "shovel"]:
		_check(Bag.NAMES.has(id) and Bag.TEXTS.has(id) and Bag.ORDER.has(id) and Rarity.icon(id) != null, "%s has its name, words and picture in the inventory" % id)
	await _end(g)


# --- Two players -------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(8)
	var nib = g.den.nib
	g.tools.bag_of(1).add("bone", 1)
	_stand(g.players[1], nib.at + Vector2(-30, 14))
	_check(nib.feed(1) and nib.owner_i == 1 and g.tools.bag_of(1).count("bone") == 0, "player two can win him, and he follows them")
	_stand(g.players[0], g.players[1].global_position + Vector2(20, 14))
	await _frames(75)
	_check(nib.can(0) and nib.words(0) == "Come along, Nib" and nib.words(1) == "Stay, Nib", "either can call him along")
	nib.use(0)
	_check(nib.owner_i == 0, "and he goes with the last who did")
	nib.caches[2]["state"] = "found"
	g.tools.bag_of(1).add("shovel", 1)
	_check(not nib.dig(2, 0) and nib.dig(2, 1), "whoever has a shovel digs")
	_check(g.den.search(1) and not g.den.search(0), "the remains are searched once for both")
	await _end(g)


# --- The save ----------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD)
	await _frames(8)
	_check(g._world_now().get("den") == {"searched": false, "nib": {"won": false, "caches": []}}, "a new world's save holds nothing found")
	g.den.search(0)
	g.tools.bag_of(0).add("meat", 1)
	g.den.nib.feed(0)
	g.den.nib.caches[1]["state"] = "found"
	g.den.nib.caches[3]["state"] = "dug"
	var data: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var hands: Dictionary = g.tools.hand_data(0).duplicate(true)
	await _end(g)
	g = _game(WORLD, 1, false, data, hands)
	await _frames(8)
	var nib = g.den.nib
	_check(g.den.searched and nib.won, "opened again: the remains are bare and Nib is won")
	_check(nib.mode == "home" and nib.at == nib.home_at(), "he waits at the cave")
	_check(str(nib.caches[1]["state"]) == "found" and str(nib.caches[3]["state"]) == "dug" and nib.caches[3]["node"].visible and str(nib.caches[0]["state"]) == "", "each cache is as it was left")
	await _end(g)
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "age": 12.0})
	await _frames(8)
	_check(g.den.ok() and not g.den.searched and not g.den.nib.won and g.den.nib.mode == "hole", "a world saved before the tunnels has them all untouched")
	await _end(g)
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "den": {"searched": 3, "nib": {"won": "yes", "caches": [4, [1], ["a", "b", "dug"]]}}})
	await _frames(8)
	_check(g.den.ok() and not g.den.searched and not g.den.nib.won, "a damaged save breaks nothing")
	await _end(g)
