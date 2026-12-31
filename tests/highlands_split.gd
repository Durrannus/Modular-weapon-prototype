extends SceneTree
## THE GOBLINS SPLIT after Rattlecrown (goblin_split.gd, goblin_deal.gd, goblin_camp.gd, goblin_trade.gd, goblin_yard.gd,
## scenes/gangs.gd, ui/stall.gd): who goes where, that it happens once a world and is kept, what players built is left alone, traders
## who only fight back, buying and selling, the outposts' leaning, the two kings, the Scrapyard at peace and the fights in the middle.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_split.gd [-- only=deal|begin|old|trade|peace|kings|yard|gangs|marks]

const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const Split := preload("res://scripts/highlands/goblin_split.gd")
const Goods := preload("res://scripts/highlands/goblin_trade.gd")
const Scenes := preload("res://scripts/highlands/scenes.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 1
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_split_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(save := {}, foes := true, seed_value := WORLD):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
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


## A world as it is saved once he has fallen `n` times.
static func _beaten(n := 1, more := {}) -> Dictionary:
	return {"seed": WORLD, "land": WorldGen.GEN, "form": WorldGen.NEWEST, "lay": 0, "crown": {"beaten": n, "gate": true, "twice": true}}.merged(more)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	p.reset_physics_interpolation()


## Player 0 stands somewhere and uses what the prompt says there. What it said.
func _use_at(g, at: Vector2) -> String:
	_stand(g.players[0], at)
	await _frames(4)
	var said := ""
	for q in g.ui.prompts:
		said = str(q["text"])
	g.players[0].input.interact_pressed = true
	await _frames(1)
	g.players[0].input.interact_pressed = false
	await _frames(2)
	return said


func _run() -> void:
	await _frames(2)
	for part in [["deal", _deals], ["begin", _begins], ["old", _old], ["trade", _trade], ["peace", _peace], ["kings", _kings], ["yard", _yard], ["gangs", _gangs], ["marks", _marks]]:
		if only in ["", part[0]]:
			await part[1].call()
	LandLight.reset()
	print("%s  the goblins split: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Who goes where ------------------------------------------------------------------------------------------------------

func _deals() -> void:
	for seed_value in [1, 3, 5, 8]:
		var map: LandMap = WholeLand.make(seed_value, WorldGen.NEWEST, -1)["map"]
		var plan := FoePlan.make(map)
		var before := str(plan)
		var out := Deal.deal(map, plan, func(_at, _r): return true)
		var camps: Array = out["camps"]
		var off := func(c): return map.pockets[c["pocket"]]["at"] - Deal.cave()
		var posts: Array = camps.filter(func(c): return c["side"] == "trade")
		_check(posts.size() == 2 and off.call(posts[0]).y < 0.0 and off.call(posts[1]).y > 0.0 and posts.all(func(c): return absf(off.call(c).x) < absf(off.call(c).y)) \
			and posts[0]["leans"] == "brute" and posts[1]["leans"] == "shaman", "world %d: one outpost above and one below" % seed_value)
		var west := Deal.brute_west(map, plan)
		for side in ["brute", "shaman"]:
			var its: Array = camps.filter(func(c): return c["side"] == side)
			_check(its.size() >= Deal.LEAST and its.filter(func(c): return c["king"]).size() == 1 and its.all(func(c): return (off.call(c).x < 0.0) == (west == (side == "brute"))),
				"  the %s's gang has %d camps, all on its own side, one of them its king's" % [side, its.size()])
		var taken := camps.map(func(c): return c["pocket"])
		var all_ := taken.all(func(k): return taken.count(k) == 1)
		_check(all_ and camps.all(func(c): return map.pockets[c["pocket"]]["at"].distance_to(Deal.cave()) >= Deal.NEAR and str(map.pockets[c["pocket"]].get("site", "")) == ""), "  no two in one place, none in the safe hills or a named place")
		_check(str(plan) == before and str(Deal.deal(map, FoePlan.make(map), func(_at, _r): return true)) == str(out), "  and it is the same every time it is asked")


# --- It happens once, for everybody ----------------------------------------------------------------------------------------

func _begins() -> void:
	var g = _game()
	await _frames(20)
	var s = g.split
	_check(not s.on and s.camps.is_empty() and not s.world_data().has("split"), "until he falls nothing has changed")
	var bands: Array = Deal.bands(g.foes.plan)
	# Somebody has built where an outpost would go.
	var at: Vector2i = Vector2i(g.map.pockets[Deal.deal(g.map, g.foes.plan, func(_a, _r): return true)["camps"][0]["pocket"]]["at"])
	g.map.laid[at.y * LandMap.SIZE + at.x] = "floor_plank"
	g.crown.beaten = 1
	await _frames(60)
	g.map.laid.clear()
	_check(s.on and s.camps.size() >= 2 + 2 * Deal.LEAST and s.camps.all(func(c): return c.has("there")), "he falls: %d camps, all of them there with nobody near" % s.camps.size())
	_check(s.camps.all(func(c): return (g.map.pockets[c["pocket"]]["at"] as Vector2).distance_to(Vector2(at)) > 3.0), "none where somebody has built")
	_check(bands.all(func(i): return g.foes.plan[i].has("side")), "every band of the moor has its side")
	_check(s.camps.all(func(c): return (c["rags"] as Array).size() >= 1), "every camp has a rag up")
	_check(s.camps.filter(func(c): return c["side"] == "trade").all(func(c): return c["there"].minding()), "both outposts have a stall and somebody at it")
	var kept: Dictionary = g._world_now().duplicate(true)
	var was := str(s.world_data())
	await _end(g)
	g = _game(JSON.parse_string(JSON.stringify(kept)))
	await _frames(10)
	_check(str(g.split.world_data()) == was and g.split.camps.all(func(c): return c.has("there")), "the world keeps it, and it is all there as it opens")
	await _end(g)


func _old() -> void:
	var g = _game(_beaten(2))
	await _frames(5)
	_check(g.split.on and g.split.camps.all(func(c): return c.has("there")), "a world he fell in before there was any of this has it as it opens")
	await _end(g)
	g = _game(_beaten(0))
	await _frames(60)
	_check(not g.split.on, "one he still sits in has not")
	await _end(g)
	g = _game(_beaten(1, {"split": {"camps": [[1, "x"], 4], "kings": 7, "lean": 900, "sold": "no"}}))
	await _frames(5)
	_check(g.split.on and g.split.camps.size() >= 10 and g.split.lean == 2 * Split.LEAD, "a save that does not read is dealt afresh")
	await _end(g)


# --- Trading ------------------------------------------------------------------------------------------------------------------

func _trade() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var c: Dictionary = s.camps[0]
	var foot: Vector2 = (Vector2(c["stall"]) + Vector2(0.5, 0.6)) * TILE
	_stand(g.players[0], foot + Vector2(0, 40))
	await _frames(90)
	var said := await _use_at(g, foot + Vector2(0, 34))
	_check(said == "Trade" and s.stall.is_open and g.screen_open(), "his stall says Trade, and opens (%s)" % said)
	var goods = s.stall.folk
	var wares: Array = s.stall.items()
	_check(wares.has(Goods.KEG) and wares.has(Goods.MARK) and wares.filter(func(w): return Rarity.is_part(w)).size() == Goods.BEST and wares.all(func(w): return not Rarity.is_part(w) or Rarity.of(w) == "epic"), "kegs, a place on the map and two epic parts (%s)" % [wares])
	var best: String = wares.filter(func(w): return Rarity.is_part(w))[0]
	_check(s.stall.locked(best) and s.stall.price_words(best) == "0 / %d" % Split.LEAD and not s.stall.can_pay(best), "the parts wait for the goal")
	g.loot.purses[0].coins = 200
	_check(s.buy(0, 0, best) != "" and g.loot.purses[0].coins == 200, "and can't be bought")
	var kegs: int = g.quarry.kegs.size()
	_check(s.buy(0, 0, Goods.KEG) == "" and g.quarry.kegs.size() == kegs + 1 and g.loot.purses[0].coins == 200 - Goods.KEG_PRICE, "a keg stands beside the stall")
	_check(g.quarry.kegs[-1].at.distance_to(foot / 2.0) < 60.0, "  near enough to find")
	var place: Vector2 = goods.to_mark()
	_check(not g.charts.seen(int(place.x), int(place.y)) and s.buy(0, 0, Goods.MARK) == "" and g.charts.seen(int(place.x), int(place.y)) and goods.to_mark() != place, "a place nobody had seen is on the map")
	g.tools.bag_of(0).add("hide_large", 2)
	var coins: int = g.loot.purses[0].coins
	s.stall.turn()
	_check(s.stall.items() == ["hide_large"] and s.sell(0, 0, "hide_large") == "" and g.loot.purses[0].coins == coins + int(Goods.PAYS["hide_large"]), "he buys a hide")
	s.lean = -Split.LEAD if c["leans"] == "brute" else Split.LEAD
	s.stall.turn()
	_check(s.friendly(c) and not s.stall.locked(best) and goods.price(Goods.KEG) < Goods.KEG_PRICE and goods.pays("hide_large") > int(Goods.PAYS["hide_large"]), "once he is glad of you everything is better, and the parts are for sale")
	_check(s.buy(0, 0, best) == "" and g.tools.bag_of(0).count(best) == 1 and not s.stall.items().has(best), "one is bought, and is gone for the day")
	s.stall.close()
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(kept)
	await _frames(5)
	_check(g.quarry.kegs.size() == kegs + 1 and g.quarry.kegs[-1].bought and not Goods.at(g.split, g.split.camps[0]).wares().has(best), "the keg and what was sold are kept")
	await _end(g)


# --- They only fight back -------------------------------------------------------------------------------------------------------

func _peace() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var c: Dictionary = s.camps[0]
	var p = g.players[0]
	_stand(p, Vector2(c["home"]) * TILE + Vector2(0, 40))
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	await _frames(300)
	var pack = g.foes.packs.get(c["band"])
	_check(pack != null and pack.living().size() == Deal.OUTPOST.size() and not pack.alert and p.hp == p.max_hp, "stand among the traders in the dark and nothing happens")
	_check(pack.cloth == "trade" and pack.living().any(func(e): return e.art_name().ends_with("_trade")), "they wear no gang's colour")
	_check(pack._hello, "and they have waved")
	var foe = pack.living()[0]
	foe.Threat.dealer = p
	foe.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	foe.Threat.dealer = null
	await _frames(20)
	_check(pack.alert and not c["there"].minding(), "hit one and they all fight, and the counter is empty")
	_stand(p, Vector2(c["home"]) * TILE + Vector2(0, 2600))
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	await _frames(1500)
	_check(c["there"].minding(), "leave them alone and he is back")
	await _end(g)


# --- The two kings --------------------------------------------------------------------------------------------------------------------

func _bring_down(g, foe) -> void:
	foe.last_hit_by = g.players[0]
	foe.Threat.dealer = g.players[0]
	if "broken" in foe:
		foe.broken = true
	foe.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	foe.Threat.dealer = null
	await _frames(3)


func _kings() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var p = g.players[0]
	var red: Dictionary = s.camps.filter(func(c): return c["side"] == "brute" and c["king"])[0]
	_stand(p, Vector2(red["home"]) * TILE + Vector2(0, 100))
	await _frames(40)
	var pack = g.foes.packs.get(red["band"])
	_check(pack != null and pack.side == "brute" and pack.alert, "the big brute's camp goes for you")
	var king = pack.members.filter(func(e): return e.get("king") == true)[0]
	var plain = pack.members.filter(func(e): return e.get("king") != true)[0]
	await _bring_down(g, plain)
	_check(s.lean == 1 and s.goal(s.camps[1]) == [1, Split.LEAD] and s.goal(s.camps[0]) == [0, Split.LEAD], "one red goblin less: the outpost below likes you a little better")
	var lying: int = g.loot.drops.lying.size()
	p.hp = p.max_hp
	await _bring_down(g, king)
	_check(s.kings.has("brute") and g.loot.drops.lying.size() > lying, "the king falls, and leaves a weapon part")
	_check(not pack.alert and pack.side == "trade" and pack.living().all(func(e): return not e.fighting()), "and the rest of them put their weapons down")
	_check(s.camps.filter(func(c): return c["side"] == "brute").all(func(c): return g.foes.plan[c["band"]]["side"] == "trade"), "in every camp of his")
	_check(s.friendly(s.camps[1]) and not s.friendly(s.camps[0]) and not s.at_war(), "the outpost that was against him is glad of you for good, and the fights in the middle are over")
	_check(not (g.foes.plan[red["band"]]["members"] as Array).any(func(m): return str(m[0]) == "brute_king"), "he does not come back")
	var hp: float = p.hp
	await _frames(240)
	_check(p.hp == hp, "nobody there touches you now")
	var blue: Dictionary = s.camps.filter(func(c): return c["side"] == "shaman" and c["king"])[0]
	_stand(p, Vector2(blue["home"]) * TILE + Vector2(0, 100))
	await _frames(40)
	pack = g.foes.packs.get(blue["band"])
	_check(pack.cloth == "blue" and pack.living().any(func(e): return e.art_name().ends_with("_blue")), "the old shaman's goblins wear his blue")
	king = pack.members.filter(func(e): return e.get("king") == true)[0]
	king.warded = 0.0
	await _bring_down(g, king)
	_check(s.kings.size() == 2 and s.camps.all(func(c): return s.side_of(c) == "trade") and s.friendly(s.market.camp) and s.friendly(s.camps[0]), "both beaten: everybody trades, and the market's best is for sale")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var fights: int = g.foes.plan.filter(func(q): return str(q["what"]) == "goblins" and str(q.get("side", "")) != "trade" and not q.has("room") and not (q["members"] as Array).is_empty() and str(q.get("site", "")) != "fault_altar").size()
	_check(fights <= 4, "%d goblin camps are left that fight: the old king's guard" % fights)
	print(g.foes.plan.filter(func(q): return str(q["what"]) == "goblins" and str(q.get("side", "")) != "trade" and not q.has("room")).map(func(q): return [q["site"], q["home"], (q["members"] as Array).size()]))
	await _end(g)
	g = _game(kept)
	await _frames(5)
	_check(g.split.kings.size() == 2 and g.split.camps.all(func(c): return g.foes.plan[c["band"]]["side"] == "trade"), "and it stays so")
	await _end(g)


# --- The Scrapyard ------------------------------------------------------------------------------------------------------------------------

func _yard() -> void:
	var yard := {"pulled": ["a"]}
	var g = _game(_beaten(1, {"crown": {"beaten": 1, "gate": true, "twice": true, "horn": false, "hoard": "", "yard": yard}}))
	await _frames(10)
	var cr = g.crown
	for name in cr.yard.levers:
		cr.yard.pulled[name] = true
	cr._show(true)
	var p = g.players[0]
	_check(cr.gate_up, "the Scrapyard's gate stands open")
	_stand(p, cr.gate_feet() + Vector2(0, -60))
	await _frames(120)
	var pack = g.foes.packs.get(cr.group_of["gatehouse"])
	_check(pack != null and pack.side == "trade" and not pack.alert and p.hp == p.max_hp, "its watch lets you by, war dogs too")
	var foot: Vector2 = g.split.market.camp["counter"]
	_stand(p, foot + Vector2(0, 40))
	await _frames(60)
	var said := await _use_at(g, foot + Vector2(0, 34))
	_check(said == "Trade" and g.split.stall.is_open and g.split.stall.items().any(func(w): return g.split.stall.locked(w)), "the Crane Yard trades, its best not yet (%s)" % said)
	g.split.stall.close()
	var furnace: Dictionary = g.foes.plan[cr.group_of["furnace"]]
	_check(not furnace.has("side"), "from the Furnace on the old guard fights on")
	_check(cr.emptied and not cr.yard.is_open("throne"), "his door has shut")
	cr.horn = true
	said = await _use_at(g, cr.inner_feet() + Vector2(0, 40))
	_check(said == "Blow the Rusted Warhorn" and not cr.emptied and cr.yard.is_open("throne") and cr.seated.visible, "a new horn blown at it calls him back (%s)" % said)
	await _end(g)


# --- The fights in the middle ----------------------------------------------------------------------------------------------------------------

func _gangs() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var p = g.players[0]
	var m: LandMap = g.map
	var spots: Array = []
	for y in range(m.region.position.y + 8, m.region.end.y - 8, 3):
		for x in range(LandMap.MID - int(Deal.STRIP), LandMap.MID + int(Deal.STRIP), 2):
			var t := Vector2i(x, y)
			if g.scenes.lonely(t):
				_stand(p, Nav.middle_of(t) + Vector2(0, 900))
				if Scenes.KINDS["gangs"].fits(g.scenes, t):
					spots.append(t)
	_check(spots.size() >= 20, "there is ground for them to meet on (%d places)" % spots.size())
	if spots.is_empty():
		return
	for k in 3:
		await _one_fight(g, spots[(spots.size() - 1) * k / 2])
	await _end(g)


func _one_fight(g, t: Vector2i) -> void:
	var p = g.players[0]
	_stand(p, Nav.middle_of(t) + Vector2(0, 900))
	g.scenes.on = false
	g.scenes.begin("gangs", t)
	var now = g.scenes.now
	_check(now.goblins.members.size() == 3 and now.hounds.members.size() == 3 and now.goblins.home.x < now.at.x and now.hounds.home.x > now.at.x and now.goblins.side != now.hounds.side,
		"a gang from the left (%s) and one from the right" % now.goblins.side)
	_stand(p, now.at + Vector2(0, 430))
	var lying: int = g.loot.drops.lying.size()
	var lean: int = g.split.lean
	var ended := -1
	for k in 5400:
		p.hp = p.max_hp
		_stand(p, now.at + Vector2(0, 520))
		await physics_frame
		if not now.goblins.feud:
			ended = k
			break
	_check(ended > 120, "  they reach each other and fight it out (%.0f s)" % (ended / 60.0))
	_check(g.split.lean == lean and g.loot.drops.lying.size() > lying, "  what the fallen had lies there, and they are nobody's kills")
	var won = now.goblins if not now.goblins.living().is_empty() else now.hounds
	var far := func(): return won.living().reduce(func(a, e): return maxf(a, absf(e.global_position.x - now.at.x)), 0.0)
	_stand(p, now.at + Vector2(0, 2000))
	for k in 1500:
		await physics_frame
		if g.scenes.now == null or won.living().all(func(e): return not e.fighting()) and far.call() > 400.0:
			break
	_check(g.scenes.now == null or far.call() > 300.0, "  with nobody about the winners go home")
	g.scenes.end()
	await _frames(3)


func _marks() -> void:
	var g = _game(_beaten())
	await _frames(10)
	g.charts.explored.fill(255)
	var kinds := {}
	for o in g.charts.marks.known():
		kinds[o[0]] = int(kinds.get(o[0], 0)) + 1
	_check(kinds.get("outpost", 0) == 2 and kinds.get("red_king", 0) == 1 and kinds.get("blue_king", 0) == 1 and kinds.get("red", 0) >= 3 and kinds.get("blue", 0) >= 3 and not kinds.has("camp"), "the map shows whose every camp is (%s)" % kinds)
	await _end(g)
