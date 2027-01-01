extends SceneTree
## THE GOBLIN IN THE ROOTS (scripts/forest/stuck_goblin.gd): every forest has a place for him, which moves nothing that was there and
## shuts nobody's way; he shouts, an iron axe frees him, he walks off, and his stall at the market is his, also when he was freed before there
## was a market. For two players: tests/online_biomes.gd. Prints PASS / FAIL lines.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_stuck.gd [-- only=lands,game] [seeds=12] [from=1]

const Spots := preload("res://tests/forest_spots.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Breath := preload("res://scripts/breath.gd")
const Finds := preload("res://scripts/forest/forest_finds.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Gen := preload("res://scripts/forest/forest_gen.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const Plan := preload("res://scripts/forest/foes/forest_plan.gd")
const Stuck := preload("res://scripts/forest/stuck_goblin.gd")
const Plants := preload("res://scripts/highlands/farm_plants.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const SOWN := "yarrow"
const TILE := 32.0
const SEED := 7

var fails := 0
var checks := 0
var seeds := 12
var from := 1
var g
var b: Dictionary
var own: ForestMap
var p


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.substr(5) if a.begins_with("only=") else only
		seeds = int(a.substr(6)) if a.begins_with("seeds=") else seeds
		from = int(a.substr(5)) if a.begins_with("from=") else from
	await process_frame
	Breath.REST = 0.0
	if only in ["", "lands"]:
		for s in range(from, from + seeds):
			_land(s)
	if only in ["", "game"]:
		await _game()
	print("%s  the goblin in the roots: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where he is ------------------------------------------------------------------------------------------------------------

func _land(s: int) -> void:
	var m: ForestMap = Gen.make(s)
	var trails: Array = HerbPlan.make(m).get("trails", [])
	var as_it_was := func(): return JSON.stringify([m.spots, m.stood, m.small, m.little, m.herbs, m.places, m.things.size(), Plan.make(m).map(func(q): return [q["home"], q["band"]])]).md5_text()
	var was: String = as_it_was.call()
	var kinds := m.kinds.duplicate()
	var thick := m.thick.duplicate()
	var far := m.steps([Vector2i(m.spawn)])
	var r := Stuck.lay(m, null, trails)
	if r.is_empty():
		_check(false, "%d: there is a place for him" % s)
		return
	var at: Vector2i = r["place"]
	var mid := Vector2(at) + Vector2(3, 0)
	var then := m.steps([Vector2i(m.spawn)])
	var lost := 0
	var longer := 0
	for i in far.size():
		if far[i] >= 0 and then[i] < 0:
			lost += 1
		elif far[i] >= 0 and then[i] > far[i] + 8:
			longer += 1
	m.stood.pop_back()
	var same: bool = as_it_was.call() == was and m.kinds == kinds
	m.stood.append(r["stands"])
	var main := INF
	var side := INF
	for w in m.ways:
		for t: Vector2i in w["line"]:
			main = minf(main, mid.distance_to(Vector2(t))) if w["main"] else main
			side = side if w["main"] else minf(side, mid.distance_to(Vector2(t)))
	var foes := Plan.make(m).map(func(q): return q["home"].distance_to(mid)).min() as float
	_check(same and lost <= 12 and longer == 0 and main >= 8.0 and side >= Stuck.OFF and side <= Stuck.CALLS - 2.0 and m.share_at(mid) >= 0.45 and foes > 4.9 and r["tiles"].all(func(t): return then[_at(m, t + Vector2i(0, 1 + at.y - t.y))] >= 0),
		"%d: at %s, %.2f deep: nothing else has moved (%s), no way is shut (%d) or longer (%d), %.0f tiles off the main way and %.0f off a side one, %.0f from a fight" % [s, at, m.share_at(mid), same, lost, longer, main, side, foes])
	# Once more, where the save says: and where it says nonsense, where he would be anyway.
	for word in [[at.x, at.y], [1.0, 2], ["x", 3], 7]:
		var again: ForestMap = m.frozen()
		again.roots = []
		again.stood = m.stood.filter(func(q): return not is_same(q, r["stands"]))
		for k in ["glades", "ways", "spots", "small", "little", "herbs", "places", "things", "spawn", "seed_value"]:
			again.set(k, m.get(k))
		again.thick = thick.duplicate()
		if s < from + 2 and Stuck.lay(again, word, trails)["place"] != at:
			_check(false, "%d: kept at %s as %s, and there again" % [s, at, word])


func _at(m: ForestMap, t: Vector2i) -> int:
	return (t.y - m.region.position.y) * m.region.size.x + t.x - m.region.position.x


# --- In a world -------------------------------------------------------------------------------------------------------------

func _open(world: Dictionary) -> void:
	if g != null:
		g.queue_free()
		await _frames(3)
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = SEED
	g.world_save = world
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	p = g.players[0]
	p.unhurt = true
	b = g.biomes.all[0]
	p.global_position = Spots.by_way(b, 60.0) * TILE
	var since := Time.get_ticks_msec()
	while b["state"] != "here" and Time.get_ticks_msec() - since < 90000:
		await physics_frame
	own = b["own"]
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _put(tile: Vector2) -> void:
	p.global_position = tile * TILE
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.rig.snap()
	g.solid.settle()
	await _frames(10)


func _swing(done: Callable, most: int) -> int:
	g.tools.hold_tool(0, "axe")
	p.input.stick_aim = Vector2.UP
	p.aim_dir = Vector2.UP
	var h = g.tools.hands[0]
	var n := 0
	p.input.attack_held = true
	while n < most and not done.call():
		for want in [true, false]:
			for i in 120:
				if h.struck == want:
					break
				await physics_frame
		n += 1
	p.input.attack_held = false
	return n


func _game() -> void:
	await _open({})
	var it = b["life"].stuck
	var r: Dictionary = it.roots
	var place: Vector2i = r["place"]
	_check(it.him != null and r["all"].all(func(t): return not g.map.walkable(t.x, t.y) and not g.foes.nav.is_free(t)), "he is in his roots, and nobody and nothing walks through them")
	g.foes.on = false
	g.loot.said = ""
	await _put(Vector2(place) + Vector2(3, 1.5))
	_check(g.loot.said == Stuck.SHOUT, "he shouts to whoever comes near")
	# (As an older save would have it: the forest been in, and not a word of him.)
	var old: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	_check(old["biomes"]["forest"]["folk"]["stuck"] == [float(place.x), float(place.y)] and not old.has("split"), "the save says where he is")
	old["biomes"]["forest"]["folk"].erase("stuck")
	g.loot.said = ""
	await _frames(60)
	_check(g.loot.said == "", "  once, not all the time")
	await _swing(func(): return r["cut"], 2)
	_check(not r["cut"] and g.loot.said == Finds.HARD, "his roots turn a poor axe, in the same words as any")
	g.tools.give_tool(0, "axe", "iron")
	var n: int = await _swing(func(): return r["cut"], 6)
	_check(r["cut"] and n == 3 and r["tiles"].all(func(t): return g.map.walkable(t.x, t.y) and g.foes.nav.is_free(t)) and not g.map.walkable(place.x, place.y), "three swings of an iron axe go through them (%d); what is left lies at the sides" % n)
	await _frames(2)
	_check(g.loot.said == Stuck.THANKS[1] and it.out >= 0.0 and g.split.found.has("hollowoak") and not g.split.on, "he thanks you, and the world knows he is free though Rattlecrown has not fallen")
	var from_here: Vector2 = it.feet
	await _frames(400)
	_check(it.gone or it.feet.distance_to(from_here) > 4.0 * TILE, "he walks off")
	for k in 40:
		if it.gone:
			break
		await _frames(60)
	_check(it.gone and it.him == null, "  until nobody sees him, and is gone")
	await _after(JSON.parse_string(JSON.stringify(g._world_now())), place)
	await _open(old)
	it = b["life"].stuck
	_check(it.him != null and not it.roots["cut"] and it.roots["place"] == place, "a world whose forest was been in before he was made has him too, in the same place")
	await _in_his_way(old, place)
	g.queue_free()
	await _frames(3)


## The same world again, and then Rattlecrown falls.
func _after(kept: Dictionary, place: Vector2i) -> void:
	_check(kept["split"] == {"found": ["hollowoak"]}, "the save has him free (%s)" % [kept.get("split")])
	await _open(kept)
	var it = b["life"].stuck
	_check(it.gone and it.him == null and it.roots["cut"] and it.roots["place"] == place and g.map.walkable(place.x + 2, place.y), "opened again: his roots are cut and he is gone")
	g.crown.beaten = 1
	await _frames(200)
	var m = g.split.market
	_check(m != null and m.stalls.has("hollowoak") and not m.bare.has("hollowoak") and g.split.news() != g.split.NEW_FACE, "Rattlecrown falls: the market opens with his stall kept from the first day")
	var again: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	_check(again["split"]["found"] == ["hollowoak"] and "hollowoak" in again["split"]["market"]["found"], "and the save has both")


## Such a world, where a torch, a lantern and planted beds are on the very tiles his roots take now; and one of each on the ground before them.
func _in_his_way(old: Dictionary, place: Vector2i) -> void:
	var built: Dictionary = old["built"]
	var on := [["ground_torch", place + Vector2i(2, 0)], ["tin_lantern", place + Vector2i(3, -1)], ["ground_torch", place + Vector2i(1, 1)]]
	for r in on:
		built["things"] = (built.get("things", []) as Array) + [[r[0], r[1].x, r[1].y, 0]]
	var in_roots := place + Vector2i(3, 0)
	var before := LandMap.NOWHERE                        # (the nearest tile before them that can be dug at all)
	for n in 60:
		var t := place + Vector2i(n % 6, 1 + n / 6)
		if before == LandMap.NOWHERE and n != 1 and g.farm.why_hoe(t) == "":
			before = t
	old["farm"] = {"beds": []}
	for t: Vector2i in [in_roots, before]:
		old["farm"]["beds"].append([t.x, t.y, SOWN, 0.5, 0.0, 0.0, 0, 0])
	await _open(JSON.parse_string(JSON.stringify(old)))
	var homes = g.homes
	var it = b["life"].stuck
	var bag = g.tools.bag_of(0)
	_check(it.him != null and it.roots["place"] == place and it.roots["all"].all(func(t): return not g.map.walkable(t.x, t.y) and not homes.things.has(LandMap.key(t.x, t.y)) and not homes.taken.has(LandMap.key(t.x, t.y)) and not g.farm.beds.has(t)),
		"a torch, a lantern and a planted bed where his roots now lie: he is there, and nothing of it is left in the roots")
	_check(homes.things.has(LandMap.key(place.x + 1, place.y + 1)) and g.farm.beds.has(before) and g.map.kind(in_roots.x, in_roots.y) in g.farm.SOIL, "  what stood before them stands")
	_check(bag.count("wall_torch") == 1 and bag.count("tin_lantern") == 1 and bag.count(Plants.seed_of(SOWN)) == 1, "  and the torch, the lantern and the seed are the player's again (%s)" % [[bag.count("wall_torch"), bag.count("tin_lantern"), bag.count(Plants.seed_of(SOWN))]])
