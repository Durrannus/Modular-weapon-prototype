extends "res://tests/online_highlands.gd"
## Two copies of the game in a world Rattlecrown has fallen in: his goblins split there and then, both players at a hostile
## camp, a wary one and a friendly one, a fight between the two gangs, a would-be king, days going by, and Pip's words. Run as
## the other online Highlands tests are:
##   TEST=online_split OUT=/tmp/online_split tests/online_highlands.sh /path/to/godot minutes=9

const Scenes := preload("res://scripts/highlands/scenes.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")

var ready_ := [0, 0]             # how often each player has said that they are ready for the next
var turn := 0                    # how many orders have been carried out
var at_ := {}                    # the camp the two are at


func _initialize() -> void:
	world_file = "pip"
	super._initialize()


## (A world Pip is home in.)
func _read(path: String) -> Dictionary:
	if path != "pip":
		return super._read(path)
	return {"id": "world_1", "name": "Trial", "seed": seed_, "unsaved": true, "land": WorldGen.GEN, "stations": 2, "folk": {"pip": 3, "room": -1, "kept_open": true, "found": ["watch"]}}


func _life() -> void:
	await _rest(60)
	Net.command(["test_equip", Debug.test_weapons()[[2, 22][me]]["data"]])
	await _rest(30)
	await _order(["test_split_fall"])
	await _rest(120)
	_count("the goblins split" if g.split.on and g.split.camps.size() >= 10 else "the split not done")
	await _camp("brute", {"brute": 0, "shaman": 0}, "hostile")
	await _camp("shaman", {"brute": 0, "shaman": 2}, "wary")
	await _camp("shaman", {"brute": 0, "shaman": 5}, "friendly")
	await _gangs({"brute": 0, "shaman": 5})
	await _market()
	await _order(["test_split_grown", 1])
	await _camp("brute", {"brute": 1, "shaman": 1}, "hostile", true)
	_count("they have grown" if at_["step"] == 1 else "the growing not done")
	await _gangs({"brute": 1, "shaman": 1}, 1)
	await _camp("shaman", {"brute": 1, "shaman": 1}, "hostile", true)
	await _order(["test_split_days", 6, {"brute": 5, "shaman": 4}])
	await _rest(120)
	_count("they cool as days go by" if int(g.split.feels["brute"]) < 5 and g.split.kings.is_empty() else "the days not done")
	await _order(["test_split_home"])
	for k in 2:
		if me == k:
			await _visit("Talk to Pip", 200)
			_count("a word with Pip")
		await _order(["test_split_none"])
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	var bad: Array = done.keys().filter(func(k): return str(k).ends_with("not done"))
	if not bad.is_empty():
		print("FAIL: not everything was done: %s" % str(bad))
	over = true
	_report(bad.is_empty())


## Once both are ready, this happens on both computers.
func _order(cmd: Array) -> void:
	var n := turn + 1
	Net.command(["test_split_ready"])
	while not over and turn < n:
		await _step()
		if me == 0 and ready_.min() >= n:
			Net.command(cmd)
			await _rest(20)


## Both at a camp in that mood: it does as it should, and then they fight it to the end (a friendly one after a blow of the first's).
func _camp(side: String, feels: Dictionary, mood: String, king := false) -> void:
	await _order(["test_split_away", feels])
	await _rest(90)
	await _order(["test_split_go", side, king])
	await _rest(150)                 # (one group a quarter second comes onto the land, the nearest first)
	var what := "%s %s%s" % [mood, "red" if side == "brute" else "blue", " king" if king else ""]
	if at_.is_empty() or at_["mood"] != mood or not g.foes.packs.has(at_["band"]):
		print("[%s] %s: %s; players %s tiles off, awake %s, fallen %s" % [role, what, at_, g.players.map(func(p): return (p.global_position / TILE).distance_to(at_.get("home", Vector2.ZERO))), g.foes.packs.keys(), g.foes.fallen.keys()])
		_count(what + " camp not done")
		return
	var pack = g.foes.packs[at_["band"]]
	print("[%s] %s: %s at tick %d" % [role, what, pack.members.map(func(e): return e.art_name() if is_instance_valid(e) else "-"), session.tick])
	if mood != "hostile":
		await _rest(200)
		if pack.alert:
			_count(what + " camp stayed calm: not done")
	await _weapon()
	if mood == "friendly" and me == 0:
		await _walk_to(pack.members[0].global_position, 40.0, 300)
	await _order(["test_split_hit", at_["band"]])
	var before: Array = g.split.feels.values()
	var over_ := func() -> bool: return not g.foes.packs.has(at_["band"]) or pack.living().is_empty()
	await _clear(over_, 60 * 25, 1200.0)
	await _order(["test_split_end", at_["band"]])
	await _rest(60)
	_count(what + " camp beaten" if over_.call() else what + " camp not done")
	print("[%s] felt %s, feel %s" % [role, before, g.split.feels])


## Both at the market with every trader there: a keg each, one part for the first who asks, a hide sold, a swap; both at one stall, each with his own screen.
func _market() -> void:
	await _order(["test_split_far"])
	await _rest(90)
	await _order(["test_split_market"])
	await _rest(90)
	var m = g.split.market
	if m == null or m.stalls.size() < 2 or not m.came.has("trinkets"):
		_count("the market not done")
		return
	var said := []
	var part: String = m.stalls["highlands"]["goods"].todays("barrel")      # (both ask for the same one, and only the first gets it)
	var ask := func(what: String, whose: String, item: String):
		Net.act(g.split, what, me, [whose, item], func(why): said.append(str(why)))
	await _visit("Trade", 200)
	var opened: bool = g.split.stall.is_open
	await _rest(20)
	g.split.stall.close()
	ask.call("buy", "highlands", "goblin_keg")
	ask.call("buy", "highlands", part)
	ask.call("sell", "highlands", "hide_small")
	ask.call("buy", "hollowoak", "oak_wood")
	ask.call("buy", "highlands", "goblin_mark")
	ask.call("buy", "hollowoak", "potion")
	await _rest(60)
	print("[%s] the market: a screen %s, %s; kegs %d, coins %s" % [role, opened, said, g.quarry.bought_near(m.stalls["highlands"]["foot"]), g.loot.purses.map(func(q): return int(q.coins))])
	_count("the market" if opened and said.size() == 6 and said[0] == "" and said[2] == "" and said[3] == "" and g.quarry.bought_near(m.stalls["highlands"]["foot"]) == 2 and m.stalls["highlands"]["goods"].gone("barrel") else "the market not done")
	await _order(["test_split_none"])
	await _gate()


## The horn is bought and blown, both go in, and the bars come down behind them.
func _gate() -> void:
	await _order(["test_split_gate", 40.0])
	await _rest(90)
	if me == 0:
		Net.act(g.split, "buy", me, ["highlands", "goblin_horn"], func(_why): pass)
	await _rest(30)
	var had: bool = g.crown.horn
	if me == 1:
		await _visit("Rattlecrown's gate", 5)
	await _order(["test_split_none"])
	await _rest(120)
	var up: bool = g.split.gate.up and g.split.gate.run
	await _order(["test_split_gate", -300.0])
	await _rest(120)
	print("[%s] his gate: horn %s, up %s, then up %s; inside %s" % [role, had, up, g.split.gate.up, g.foes.inside_yard()])
	_count("his gate" if had and up and not g.split.gate.up and g.foes.inside_yard() else "his gate not done")
	await _order(["test_split_far"])
	await _rest(90)


func _gangs(feels: Dictionary, step := 0) -> void:
	await _order(["test_split_away", feels])
	await _rest(60)
	await _order(["test_split_gangs"])
	await _rest(60)
	if g.scenes.now == null or g.scenes.now.hounds == null or g.scenes.now.hounds.step != step:
		_count("the gangs' fight not done")
		return
	var now = g.scenes.now
	await _weapon()
	await _clear(func(): return not is_instance_valid(now) or now.over or now.goblins.living().is_empty() or now.hounds.living().is_empty(), 60 * 30, 1200.0)
	_count("the gangs' fight" if step == 0 else "the grown gangs' fight")
	await _rest(200)
	await _order(["test_split_none"])
	g.scenes.on = false


func _both_to(at: Vector2) -> void:
	for k in g.players.size():
		g.players[k].get_up(Nav.middle_of(g.foes.nav.nearest_free(Nav.tile_of(at) + Vector2i(0, k * 2), 14)), 0.0)
		g.players[k].hp = g.players[k].max_hp
		if k == Net.me():
			g.rig.snap()
	g.solid.settle()


## Where one stands and looks at a camp without coming too near (world units).
func _looking_on(home: Vector2) -> Vector2:
	for r in [13.0, 14.0, 15.0, 12.0]:
		for k in 32:
			var t := Vector2i((home + Vector2.from_angle(TAU * k / 32.0) * r).floor())
			if g.foes.nav.is_free(t) and g.foes.nav.is_free(t + Vector2i(0, 2)):
				return Nav.middle_of(t)
	return home * TILE


func _ordered(i: int, cmd: Array) -> bool:
	if str(cmd[0]) == "test_split_ready":
		ready_[i] += 1
		return true
	if not str(cmd[0]).begins_with("test_split_"):
		return super._ordered(i, cmd)
	turn += 1
	match str(cmd[0]):
		"test_split_fall":
			g.scenes.on = false
			g.crown.twice_out = true         # (his rings have been picked up)
			g.crown.beaten = 1
		"test_split_away":                # (in the safe hills, far from every camp, so that they may all change)
			for side in cmd[1]:
				g.split.feels[side] = int(cmd[1][side])
			_both_to(Nav.middle_of(g.map.spawn))
		"test_split_go":
			at_ = {}
			for c in g.split.camps:
				if at_.is_empty() and c["side"] == str(cmd[1]) and c["king"] == bool(cmd[2]) and not c["stubborn"] and c["band"] >= 0 and not g.foes.fallen.has(c["band"]):
					at_ = c
			if not at_.is_empty():
				_both_to(at_["home"] * TILE + Vector2(0, 230.0) if bool(cmd[2]) or g.split.mood(str(cmd[1])) != "wary" else _looking_on(at_["home"]))
		"test_split_hit":                 # one of them is hit, so that the calm ones fight too
			var pack = g.foes.packs.get(int(cmd[1]))
			if pack != null and not pack.living().is_empty():
				pack.living()[0].last_hit_by = g.players[0]
				pack.living()[0].take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		"test_split_end":
			var pack = g.foes.packs.get(int(cmd[1]))
			for e in pack.living() if pack != null else []:
				e.warded = 0.0           # (a shaman's ward would take the blow)
				e.last_hit_by = g.players[0]
				e.take_hit(e.max_hp * 40.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		"test_split_far":
			g.split.Market.EVERYBODY = 1
			_both_to(Nav.middle_of(g.map.spawn))
		"test_split_market":
			for k in g.players.size():
				g.loot.purses[k].coins = 500
				g.tools.bag_of(k).add("hide_small", 2)
				g.tools.bag_of(k).add("wood", 12)
			_both_to(g.split.market.stalls["highlands"]["foot"] + Vector2(4, 60))
		"test_split_gate":
			_both_to(g.split.gate.at() + Vector2(0, float(cmd[1])))
		"test_split_grown":
			g.split.MORE = int(cmd[1])
		"test_split_days":
			for side in cmd[2]:
				g.split.feels[side] = int(cmd[2][side])
			g.map.age += float(cmd[1]) * LandLight.day_len()
		"test_split_home":
			_both_to(Nav.middle_of(g.map.spawn))
		"test_split_gangs":
			_begin_gangs()
	return true


func _begin_gangs() -> void:
	var m: LandMap = g.map
	for y in range(m.region.position.y + 12, m.region.end.y - 12, 2):
		for x in range(m.region.position.x + 12, m.region.end.x - 12):
			var t := Vector2i(x, y)
			if absf(g.split.Deal.aside(m, Vector2(t))) < 34.0 and g.scenes.lonely(t) and Scenes.KINDS["gangs"].fits(g.scenes, t):
				_both_to(Nav.middle_of(t + Vector2i(3, 4)))
				g.scenes.begin("gangs", t)
				return
