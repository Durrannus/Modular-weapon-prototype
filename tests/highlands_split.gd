extends SceneTree
## THE GOBLINS SPLIT after Rattlecrown (goblin_split.gd, goblin_deal.gd, goblin_camp.gd, scenes/gangs.gd, ui/gang_row.gd): who goes
## where, that it happens once a world and is kept, what players built is left alone, how each gang comes to feel about the players
## and cools again, what a hostile, a wary and a friendly camp do, the two kings and who comes after them, the fights along the
## line, the map's marks and what Pip tells.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_split.gd [-- only=deal|begin|old|feels|moods|kings|gangs|gangs2|gangs3|marks|pip|market|gate|trade|grow]

const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const Split := preload("res://scripts/highlands/goblin_split.gd")
const Market := preload("res://scripts/highlands/goblin_market.gd")
const Trade := preload("res://scripts/highlands/goblin_trade.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Scenes := preload("res://scripts/highlands/scenes.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Save := preload("res://scripts/save.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Art := preload("res://scripts/art.gd")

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
	for part in [["deal", _deals], ["begin", _begins], ["old", _old], ["feels", _feels], ["moods", _moods], ["kings", _kings], ["gangs", _gangs.bind(1)], ["gangs2", _gangs.bind(2)], ["gangs3", _gangs.bind(3)], ["marks", _marks], ["pip", _pip], ["market", _market], ["dress", _dress], ["gate", _gate], ["trade", _trade], ["grow", _grow]]:
		if only in ["", part[0]]:
			await part[1].call()
	LandLight.reset()
	print("%s  the goblins split: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Who goes where ------------------------------------------------------------------------------------------------------

func _deals() -> void:
	for seed_value in [1, 3, 4, 8]:
		var map: LandMap = WholeLand.make(seed_value, WorldGen.NEWEST, -1)["map"]
		var plan := FoePlan.make(map)
		var before := str(plan)
		var out := Deal.deal(map, plan, func(_at, _r): return true)
		var camps: Array = out["camps"]
		var at := func(c): return map.pockets[c["pocket"]]["at"]
		var off := func(c): return Deal.aside(map, at.call(c))
		var gate := Deal.market(map)
		_check(gate == Vector2(map.sites["scrapyard"]["gate"]) + Vector2(0.5, 0.5) and absf(Deal.aside(map, gate)) < 0.01 and absf(Deal.aside(map, gate + Deal.along(map) * 200.0)) < 0.01 \
			and Deal.along(map).dot(Deal.cave() - gate) > 0.0 and Deal.across(map).x >= 0.0, "world %d: the line runs from the Scrapyard's gate through the cave (%s)" % [seed_value, Deal.along(map)])
		for side in ["brute", "shaman"]:
			var its: Array = camps.filter(func(c): return c["side"] == side)
			_check(its.size() >= Deal.LEAST and its.filter(func(c): return c["king"]).size() == 1 and its.filter(func(c): return c["stubborn"] and not c["king"]).size() == Deal.STUBBORN \
				and its.all(func(c): return (off.call(c) < 0.0) == (side == "brute") and absf(off.call(c)) >= Deal.BESIDE),
				"  the %s's gang has %d camps, all in its own half, one its king's and two that care for nobody" % [side, its.size()])
		var taken := camps.map(func(c): return c["pocket"])
		_check(taken.all(func(k): return taken.count(k) == 1) and camps.all(func(c): return at.call(c).distance_to(Deal.cave()) >= Deal.NEAR and str(map.pockets[c["pocket"]].get("site", "")) == "") \
			and camps.all(func(c): return at.call(c).distance_to(gate) >= Deal.HUB), "  no two in one place, none in the safe hills, a named place or by the market")
		var end := Deal.far_end(map)
		_check(absf(Deal.aside(map, end)) < 0.01 and (end - Deal.cave()).dot(Deal.along(map)) > 60.0 and Rect2(map.region).grow(0.5).has_point(end) and camps.all(func(c): return at.call(c).distance_to(end) >= Deal.HUB),
			"  nor where the line leaves the land, opposite the market (%s)" % end)
		_check(str(plan) == before and str(Deal.deal(map, FoePlan.make(map), func(_at, _r): return true)) == str(out), "  and it is the same every time it is asked")
		var way: Vector2 = at.call(camps[2])
		_check(Deal.deal(map, plan, func(_at, _r): return true, [way])["camps"].all(func(c): return at.call(c).distance_to(way) >= Deal.HUB), "  nor any by a way into the forest")


# --- It happens once, for everybody ----------------------------------------------------------------------------------------

func _begins() -> void:
	var g = _game()
	await _frames(20)
	var s = g.split
	_check(not s.on and s.camps.is_empty() and not s.world_data().has("split"), "until he falls nothing has changed")
	var bands: Array = Deal.bands(g.foes.plan)
	var yard: Array = g.foes.plan.filter(func(q): return str(q.get("site", "")) in ["roost", "quarry", "watchpost"] or q.has("room") and str(q["room"]) != "gatehouse").duplicate(true)
	# Somebody has built where a king's camp would be.
	var kings: Array = Deal.deal(g.map, g.foes.plan, func(_a, _r): return true)["camps"].filter(func(c): return c["king"])
	var at: Vector2i = Vector2i(g.map.pockets[kings[0]["pocket"]]["at"])
	g.map.laid[LandMap.key(at.x, at.y)] = "floor_plank"
	# ... and has a bed where the other's would be.
	var bed: Vector2i = Vector2i(g.map.pockets[kings[1]["pocket"]]["at"])
	g.farm._put(bed, {"p": "", "g": 0.0, "at": 0.0, "wet": 0.0, "v": 0, "up": 0, "left": "", "touch": ""})
	g.crown.beaten = 1
	await _frames(60)
	g.map.laid.clear()
	_check(s.on and s.camps.size() >= 2 * Deal.LEAST and s.camps.all(func(c): return c.has("there")), "he falls: %d camps, all of them there with nobody near" % s.camps.size())
	_check(s.camps.all(func(c): return (g.map.pockets[c["pocket"]]["at"] as Vector2).distance_to(Vector2(at)) > 3.0), "none where somebody has built")
	_check(kings.size() == 2 and s.camps.all(func(c): return (g.map.pockets[c["pocket"]]["at"] as Vector2).distance_to(Vector2(bed)) > 3.0), "nor where somebody has a bed of earth")
	_check(s.camps.all(func(c): return c["rags"].all(func(t): return g.farm.why_hoe(t) != "" and g.farm.why_hoe(t + Vector2i(1, 0)) != "")), "and nobody digs a bed under a camp's rag")
	g.farm._put(bed, null)
	_check(bands.all(func(i): return g.foes.plan[i].has("side")), "every band of the moor has its side")
	_check(g.foes.plan.filter(func(q): return str(q.get("site", "")) in ["roost", "quarry", "watchpost"] or q.has("room")) == yard, "the old king's guard and his rooms behind the Gatehouse are as they were")
	_check(g.foes.plan.filter(func(q): return str(q.get("site", "")) == "scrapyard" and not q.has("room")).map(func(q): return [str(q.get("side", "")), (q["members"] as Array).size()]) in [[["trade", 6], ["", 0]], [["", 0], ["trade", 6]]], "  the hounds' Gatehouse is the market now, and nobody is on watch outside")
	_check(s.camps.all(func(c): return (c["rags"] as Array).size() >= 1), "every camp has a rag up")
	_check(s.feels == {"brute": 0, "shaman": 0} and s.camps.all(func(c): return c["mood"] == "hostile"), "both gangs hate you")
	s._feel("brute", 3)
	s.kings["shaman"] = 0
	var kept: Dictionary = g._world_now().duplicate(true)
	var was := str(s.world_data())
	await _end(g)
	g = _game(JSON.parse_string(JSON.stringify(kept)))
	await _frames(1)
	_check(str(g.split.feels) == str(s_feels(3)) and g.split.kings.keys() == ["shaman"] and g.split.camps.all(func(c): return c.has("there")), "the world keeps it, and it is all there as it opens")
	_check(str(g.split.world_data()["split"]["camps"].map(func(c): return [c[0], c[1], c[2], c[3], c[5]])) == str(kept["split"]["camps"].map(func(c): return [c[0], c[1], c[2], c[3], c[5]])), "  each camp where it was (%d letters)" % was.length())
	_check(g.split.camps.all(func(c): return c["mood"] == g.split.mood_of(c)), "  in the mood of its gang")
	await _end(g)


static func s_feels(red: int) -> Dictionary:
	return {"brute": red, "shaman": 0}


func _old() -> void:
	var g = _game(_beaten(2))
	await _frames(5)
	_check(g.split.on and g.split.camps.all(func(c): return c.has("there")), "a world he fell in before there was any of this has it as it opens")
	await _end(g)
	g = _game(_beaten(0))
	await _frames(60)
	_check(not g.split.on, "one he still sits in has not")
	await _end(g)
	g = _game(_beaten(1, {"split": {"camps": [[1, "x"], 4], "kings": 7, "feels": {"brute": 900}, "beaten": "no", "said": []}}))
	await _frames(5)
	_check(g.split.on and g.split.camps.size() >= 10 and g.split.feels["brute"] == Split.MOST, "a save that does not read is dealt afresh")
	await _end(g)


# --- How they feel -------------------------------------------------------------------------------------------------------------

func _bring_down(g, foe) -> void:
	foe.last_hit_by = g.players[0]
	foe.Threat.dealer = g.players[0]
	if "broken" in foe:
		foe.broken = true
	foe.warded = 0.0
	foe.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	foe.Threat.dealer = null
	await _frames(3)


func _camp(s, side: String, king := false, stubborn := false) -> Dictionary:
	return s.camps.filter(func(c): return c["side"] == side and c["king"] == king and c["stubborn"] == stubborn)[0]


## Player 0 goes to a camp, and its band is on the land.
func _go(g, c: Dictionary, off := Vector2(0, 100)):
	_stand(g.players[0], Vector2(c["home"]) * TILE + off)
	await _frames(40)
	return g.foes.packs.get(c["band"])


func _feels() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var p = g.players[0]
	var red := _camp(s, "brute")
	var pack = await _go(g, red)
	_check(pack != null and pack.side == "brute" and pack.alert, "a red camp goes for you")
	var all: Array = pack.members.duplicate()
	for k in all.size():
		p.hp = p.max_hp
		_check(k > 0 or s.feels["shaman"] == 0, "  nothing for one of them")
		await _bring_down(g, all[k])
	_check(s.feels == {"brute": 0, "shaman": 1}, "the whole band beaten: the blue gang likes you better by one (%s)" % s.feels)
	s._feel("shaman", 3)
	s._feel("brute", 2)
	_check(s.mood("shaman") == "friendly" and s.mood("brute") == "wary", "two is wary, four is friends")
	await _frames(60)
	_check(s.camps.filter(func(c): return c["side"] == "shaman").all(func(c): return c["mood"] == ("hostile" if c["stubborn"] else "friendly")), "every blue camp nobody sees changes, but for two")
	_check(red["mood"] == "hostile", "a red one with somebody by it does not")
	_stand(p, Vector2(red["home"]) * TILE + Vector2(0, 2600))
	await _frames(400)
	_check(red["mood"] == "wary", "  until they have gone")
	# The days go by.
	var day := LandLight.day_len()
	for n in range(1, 9):
		g.map.age += day
		await _frames(35)
		if n == Split.FADE:
			_check(s.feels == {"brute": 2, "shaman": 4}, "three days they remember")
	_check(s.feels == {"brute": 0, "shaman": 0} and s.camps.slice(1).all(func(c): return c["mood"] == "hostile"), "then one less a day, and they fight you again (%s)" % s.feels)
	await _end(g)


# --- What a camp does ---------------------------------------------------------------------------------------------------------------

func _moods() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var p = g.players[0]
	s.feels = {"brute": 2, "shaman": 4}
	await _frames(60)
	var red := _camp(s, "brute")
	await _go(g, red, Vector2(0, 900))
	await _frames(300)
	var pack = g.foes.packs.get(red["band"])
	_check(pack.mood == "wary" and not pack.alert and str(pack.members[0].art_name()).ends_with("_red"), "a wary camp leaves you alone from off")
	_stand(p, _near(g, pack, 250.0, 380.0))
	await _frames(40)
	var up: Array = pack.living().filter(func(e): return e.life == "ready" and e.kind != "scrap_hound")
	_check(not pack.alert and not up.is_empty() and up.all(func(e): return e.facing.dot((p.global_position - e.global_position).normalized()) > 0.9 and e._anim()[0] in ["ready", "windup"]), "come nearer and they stand up and face you (%s)" % [up.map(func(e): return [e.art_name(), e._anim()[0], snappedf(e.facing.dot((p.global_position - e.global_position).normalized()), 0.01)])])
	_stand(p, _near(g, pack, 90.0, 150.0))
	await _frames(20)
	_check(pack.alert, "too near, and they go for you")
	_stand(p, Vector2(red["home"]) * TILE + Vector2(0, 2600))
	await _frames(300)
	var blue := _camp(s, "shaman")
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	pack = await _go(g, blue, Vector2(0, 40))
	p.hp = p.max_hp
	await _frames(300)
	_check(pack.mood == "friendly" and not pack.alert and p.hp == p.max_hp, "stand among friends in the dark and nothing happens")
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var one = pack.living().filter(func(e): return e.kind == "goblin")[0]
	one.Threat.dealer = p
	one.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	one.Threat.dealer = null
	await _frames(20)
	_check(pack.alert and one.hp < one.max_hp and one.players().has(p), "hit one and that band fights")
	_stand(p, g.crown.at(Vector2(775, 3560)))
	await _frames(160)
	pack = g.foes.packs.get(g.crown.group_of["gatehouse"])
	_check(pack != null and pack.side == "trade" and pack._hello and not pack.alert and pack.living().any(func(e): return e.art_name().ends_with("_market")), "at the market they wave")
	await _end(g)


## Open ground where the nearest of a band is no nearer than `least` and no farther than `most`, in sight of it.
func _near(g, pack, least: float, most: float) -> Vector2:
	for r in range(60, 900, 20):
		for k in 32:
			var to: Vector2 = pack.home + Vector2.from_angle(TAU * k / 32.0) * float(r)
			if not g.foes.nav.is_free(Nav.tile_of(to)):
				continue
			var by: Array = pack.living()
			by.sort_custom(func(x, y): return x.global_position.distance_to(to) < y.global_position.distance_to(to))
			var d: float = by[0].global_position.distance_to(to)
			if d >= least and d <= most and g.foes.nav.sees(by[0].global_position, to):
				return to
	return pack.home


# --- The two kings --------------------------------------------------------------------------------------------------------------------

func _kings() -> void:
	var g = _game(_beaten())
	await _frames(10)
	var s = g.split
	var p = g.players[0]
	var red := _camp(s, "brute", true)
	var pack = await _go(g, red)
	var king = pack.members.filter(func(e): return e.get("king") == true)[0]
	_check(king.elite and king.max_hp > 300.0 and pack.alert, "the big brute's camp goes for you")
	var lying: int = g.loot.drops.lying.size()
	await _bring_down(g, king)
	_check(s.kings.has("brute") and g.loot.drops.lying.size() > lying and s.feels == {"brute": 0, "shaman": 3}, "he falls, leaves a weapon part, and the blue gang likes you better by three")
	for e in pack.members.duplicate():
		p.hp = p.max_hp
		await _bring_down(g, e)
	_check(s.feels["shaman"] == 3, "the rest of his camp counts for no more")
	_check(s.camps.filter(func(c): return c["side"] == "brute").all(func(c): return c["mood"] == "hostile"), "his gang goes on without him")
	_check(not (g.foes.plan[red["band"]]["members"] as Array).any(func(m): return str(m[0]) == "brute_king"), "his place is empty")
	var blue := _camp(s, "shaman", true)
	pack = await _go(g, blue)
	_check(pack.cloth == "blue" and pack.living().any(func(e): return e.art_name().contains("_blue")), "the old shaman's goblins wear his blue")
	king = pack.members.filter(func(e): return e.get("king") == true)[0]
	await _bring_down(g, king)
	_check(s.kings.size() == 2 and s.feels == {"brute": 3, "shaman": 0}, "the old shaman falls: now the red ones like you better (%s)" % s.feels)
	_stand(p, Vector2(blue["home"]) * TILE + Vector2(0, 2600))
	await _frames(300)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(kept)
	await _frames(5)
	s = g.split
	red = _camp(s, "brute", true)
	var has := func(): return (g.foes.plan[red["band"]]["members"] as Array).any(func(m): return str(m[0]) == "brute_king")
	_check(s.kings.size() == 2 and not has.call(), "and it stays so")
	_stand(g.players[0], Vector2(red["home"]) * TILE + Vector2(0, 300))
	for n in Split.AFTER:
		g.map.age += LandLight.day_len()
		await _frames(35)
	_check(s.kings.is_empty() and not has.call(), "five days on another is to come, but not while you stand there")
	_stand(g.players[0], Vector2(red["home"]) * TILE + Vector2(0, 2600))
	await _frames(400)
	_check(has.call(), "  and once you have gone, there he is")
	await _end(g)


# --- The fights in the middle ----------------------------------------------------------------------------------------------------------------

func _gangs(which: int) -> void:
	var g = _game(_beaten())
	await _frames(10)
	var p = g.players[0]
	var m: LandMap = g.map
	var spots: Array = []
	for y in range(m.region.position.y + 8, m.region.end.y - 8, 3):
		for x in range(m.region.position.x + 8, m.region.end.x - 8, 2):
			var t := Vector2i(x, y)
			if absf(Deal.aside(m, Vector2(t))) < Deal.STRIP and g.scenes.lonely(t):
				_stand(p, Nav.middle_of(t) + Deal.along(g.map) * 900.0)
				if Scenes.KINDS["gangs"].fits(g.scenes, t):
					spots.append(t)
	_check(spots.size() >= 20, "there is ground for them to meet on (%d places)" % spots.size())
	if spots.is_empty():
		return
	if which == 1:
		await _one_fight(g, spots[0])
		await _end(g)
		return
	if which == 3:                 # (both gangs grown: one more a side with each step)
		for step in [1, 2]:
			g.split.MORE = step
			await _one_fight(g, spots[0 if step == 1 else -1], step)
		g.split.MORE = 0
		await _end(g)
		return
	await _one_fight(g, spots[-1])
	await _beside(g, spots[spots.size() / 3])
	_check(spots.all(func(t): return Deal.market(m).distance_to(Vector2(t)) > 25.0), "never by the market")
	await _end(g)


func _one_fight(g, t: Vector2i, step := 0) -> void:
	var p = g.players[0]
	_stand(p, Nav.middle_of(t) + Deal.along(g.map) * 900.0)
	g.scenes.on = false
	g.scenes.begin("gangs", t)
	var now = g.scenes.now
	if now.hounds == null or now.goblins == null:
		_check(false, "both gangs come, grown by %d" % step)
		g.scenes.end()
		return
	if step > 0:
		var chief = now.goblins.members.back()
		_check(now.goblins.step == step and now.hounds.step == step and chief.kind == "goblin" and absf(chief.max_hp - 38.0 * (1.0 + 0.25 * step)) < 0.1, "both gangs grown by %d (%.0f health)" % [step, chief.max_hp])
	_check(now.goblins.members.size() == 3 + step and now.hounds.members.size() == 3 + step and Deal.aside(g.map, now.goblins.home / TILE) < Deal.aside(g.map, now.hounds.home / TILE) and now.goblins.side == "brute" and now.hounds.side == "shaman",
		"red from its own hand, blue from the other")
	_stand(p, now.at + Deal.along(g.map) * 430.0)
	await _frames(2)
	var lying: int = g.loot.drops.lying.size()
	var feels := str(g.split.feels)
	var ended := -1
	for k in 5400:
		p.hp = p.max_hp
		_stand(p, now.at + Deal.along(g.map) * 520.0)
		await physics_frame
		if not now.goblins.feud:
			ended = k
			break
	_check(ended > 120, "  they reach each other and fight it out (%.0f s)" % (ended / 60.0))
	_check(str(g.split.feels) == feels and g.loot.drops.lying.size() > lying, "  what the fallen had lies there, and they are nobody's kills")
	var won = now.goblins if not now.goblins.living().is_empty() else now.hounds
	var far := func(): return won.living().reduce(func(a, e): return maxf(a, e.global_position.distance_to(now.at)), 0.0)
	_stand(p, now.at + Deal.along(g.map) * 2000.0)
	for k in 1500:
		await physics_frame
		if g.scenes.now == null or won.living().all(func(e): return not e.fighting()) and far.call() > 400.0:
			break
	_check(g.scenes.now == null or far.call() > 300.0, "  with nobody about the winners go home")
	g.scenes.end()
	await _frames(3)


## A gang you are friends with, at odds with the other: it fights beside you.
func _beside(g, t: Vector2i) -> void:
	var p = g.players[0]
	_stand(p, Nav.middle_of(t) + Deal.along(g.map) * 900.0)
	g.split.feels = {"brute": 4, "shaman": 0}
	g.scenes.begin("gangs", t)
	var now = g.scenes.now
	var red = now.goblins if now.goblins.side == "brute" else now.hounds
	var blue = now.hounds if red == now.goblins else now.goblins
	_stand(p, red.home + Vector2(0, 40))
	await _frames(30)
	var one = red.living()[0]
	var foe = blue.living()[0]
	var far: bool = foe.global_position.distance_to(p.global_position) > foe.pack.FEUD_NEAR
	_check(red.spares() and not one.players().has(p) and foe.players().has(p) != far, "friends go for the others and not for you")
	_stand(p, foe.global_position + Vector2(0, 90))
	_check(foe.players().has(p) and not one.players().has(p), "  the others for you as well, once you are near")
	one.Threat.dealer = p
	one.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	one.Threat.dealer = null
	_check(one.hp == one.max_hp and red.spares(), "  no blow of yours hurts one")
	for e in blue.members.duplicate():
		p.hp = p.max_hp
		await _bring_down(g, e)
	_check(g.split.feels["brute"] == 5 and g.split.feels["shaman"] == 0, "  beat the others with them and they like you better")
	p.hp = p.max_hp
	_stand(p, one.global_position + Vector2(30, 0))
	await _frames(180)
	_check(p.hp == p.max_hp and not red.alert, "  and afterwards they leave you be")
	g.scenes.end()
	await _frames(3)


# --- The map, and Pip ------------------------------------------------------------------------------------------------------------------

func _marks() -> void:
	var g = _game(_beaten())
	await _frames(10)
	g.charts.explored.fill(255)
	var count := func():
		var kinds := {}
		for o in g.charts.marks.known():
			kinds[o[0]] = int(kinds.get(o[0], 0)) + 1
		return kinds
	var kinds: Dictionary = count.call()
	_check(kinds.get("market_new", 0) == 1 and kinds.get("red_king", 0) == 1 and kinds.get("blue_king", 0) == 1 and kinds.get("red", 0) >= 4 and kinds.get("blue", 0) >= 4, "the map shows whose every camp is (%s)" % kinds)
	g.split.feels = {"brute": 2, "shaman": 5}
	await _frames(60)
	kinds = count.call()
	_check(kinds.get("red_wary", 0) >= 2 and kinds.get("blue_friendly", 0) >= 2 and kinds.get("red", 0) == Deal.STUBBORN and kinds.get("blue", 0) == Deal.STUBBORN, "  and how it feels about you (%s)" % kinds)
	await _end(g)


func _pip() -> void:
	var g = _game(_beaten(1, {"folk": {"pip": 3}}))
	await _frames(10)
	var s = g.split
	g.folk.found["shop_seen"] = true
	g.folk.found["stone_tip"] = true
	_check(g.folk.shop.gangs() and s.news() == "", "Pip's sheet shows the two gangs")
	s.feels = {"brute": 0, "shaman": 5}
	_check(s.news() == "", "of one that warms to you he has no news")
	s.feels = {"brute": 0, "shaman": 3}
	var said: String = g.folk.greeting(0)
	_check(said == Split.LINES["shaman"]["wary"], "one that cools is the first thing he says (%s)" % said)
	_check(g.folk.greeting(0) != said, "  once")
	await _end(g)


# --- The market ------------------------------------------------------------------------------------------------------------------------

## So many of the Highlands' places seen, player 0 far from all.
func _see(g, n: int) -> void:
	for at in g.split.named().slice(0, n):
		g.charts.clear_round(Vector2(at) * TILE, 4.0)


func _market() -> void:
	var g = _game(_beaten(1, {"folk": {"pip": 3}}))
	await _frames(20)
	var s = g.split
	var m = s.market
	_check(m != null and m.stalls.keys() == ["highlands"] and m.bare.keys() == ["hollowoak", "east", "front_left", "front_right"] and m.anybody_new(), "five stalls: the Highlands' is open from the start, the other four stand bare")
	_check(g.crown.yard.is_open("main") and g.crown.gate_up and (m.rags["rags"] as Array).size() >= 1, "  the Scrapyard's front gate is up, a plain rag before it")
	var home: Vector2 = g.crown.gate_feet() + Vector2(0, 40)      # (before the front gate)
	_walkable(g, home)
	for id in m.bare:
		var foot: Vector2 = m.foot_of(Market.row_of(id))
		_check(not g.interactables.any(func(it): return (it["at"] as Vector2).distance_to(foot) < 70.0) and not g.foes.nav.is_free(Vector2i(((foot + Vector2(2, -2)) / TILE).floor())), "  %s: nothing to press there, and nobody walks through it" % id)
	g.charts.explored.fill(0)
	g.charts.clear_round(Deal.market(g.map) * TILE, 6.0)
	var mark := func(): return g.charts.marks.known().any(func(o): return o[0] == "market_new")
	_check(mark.call(), "  its mark on the map glints")
	var his: Vector2 = m.stalls["highlands"]["foot"]
	_stand(g.players[0], his + Vector2(0, 200))
	await _frames(40)
	_check(m._called.has("highlands") and float(m.stalls["highlands"]["wave"]) > 0.0 and not m.came["highlands"], "  he calls out as you come near")
	_stand(g.players[0], his + Vector2(0, 44))
	await _frames(40)
	_check(not m.anybody_new() and not mark.call(), "  and once you have been to him, no glint")
	_see(g, 7)
	await _frames(60)
	_check(not m.came.has("barrel") and m.stalls["highlands"]["its"]["file"].ends_with("_open.png"), "seven places seen: nothing changes while you stand there")
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	await _frames(60)
	_check(m.stalls["highlands"]["its"]["file"].ends_with("_barrel.png") and m.is_new("highlands") and mark.call(), "  once you are gone his barrel stands there, and the map glints again")
	s.said = {"brute": s.mood("brute"), "shaman": s.mood("shaman")}
	_check(s.news() == "", "  (no new face, so Pip has nothing to say)")
	_stand(g.players[0], his + Vector2(0, 200))
	await _frames(40)
	_check(m._called.has("highlands"), "  and he calls out again")
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	_see(g, 99)
	await _frames(60)
	_check(s.found_in("highlands") == s.named().size() and m.stalls["highlands"]["its"]["file"].ends_with("_charms.png") and m.stalls.size() == 1, "every place of the Highlands seen (%d): the trinkets too, and nobody else has come" % s.named().size())
	await _found(g, mark)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(s.world_data()))
	var tiles: Array = m.rags["rags"].duplicate()
	await _end(g)
	g = _game(_beaten(1, kept))
	await _frames(20)
	m = g.split.market
	_check(m.rags["rags"] == tiles and m.came == {"highlands": true, "barrel": false, "trinkets": false, "hollowoak": false} and m.stalls.size() == 2 and m.bare.size() == 3, "loaded again: the same rags, stalls and new things")
	_walkable(g, home)
	_check(g.foes.nav.steps(home, g.split.gate.at() + Vector2(0, 40)) >= 0, "  and through to his gate")
	await _peace(g)
	await _end(g)
	# A world of a build in which there were seven traders.
	kept["split"].erase("found")
	kept["split"]["market"] = {"came": {"kegs": true, "maps": true, "hides": false, "barrel": true, "peddler": true}, "sold": {"barrel": 1}, "told": [], "rags": kept["split"]["market"]["rags"]}
	g = _game(_beaten(1, kept))
	await _frames(20)
	m = g.split.market
	_check(m.stalls.keys() == ["highlands"] and m.came.get("barrel") == true and m.sold == {"barrel": 1}, "a world with the seven older stalls opens with these five")
	await _end(g)


## One can walk up to every stall somebody has.
func _walkable(g, home: Vector2) -> void:
	for id in g.split.market.stalls:
		var spot: Vector2 = g.split.market.stalls[id]["foot"] + Vector2(4, 40)
		_check(g.foes.nav.is_free(Vector2i((spot / TILE).floor())) and g.foes.nav.steps(home, spot) >= 0, "  one can walk up to %s" % id)


## A land's goblin is found: his stall is his from the next time nobody looks. Before that Pip has one word about him.
func _found(g, mark: Callable) -> void:
	var s = g.split
	var m = s.market
	var clues: Dictionary = m.CLUES
	_check(clues.keys() == ["hollowoak"], "Pip has a clue for each land whose goblin there is to be found, and for no other")
	m.CLUES = {"hollowoak": "a clue", "highlands": "none"}
	_check(s.news() == "", "of a land nobody has seen a place of, Pip has no clue")
	Split.SEEN = {"forest": 1}
	_check(s.news() == "a clue" and s.news() == "", "  and one clue once somebody has")
	_stand(g.players[0], m.foot_of(Market.row_of("hollowoak")) + Vector2(0, 44))
	await _frames(10)
	s.find("hollowoak")
	await _frames(60)
	_check(m.bare.has("hollowoak") and not m.stalls.has("hollowoak"), "the forest's goblin found: his stall stays bare while you look at it")
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	await _frames(60)
	_check(m.stalls.has("hollowoak") and not m.bare.has("hollowoak") and m.dress.hung.has("bunting_hollowoak_highlands") and mark.call(), "  and is his the next time, with a string of bunting across")
	_check(s.news() == s.NEW_FACE and s.news() == "", "  Pip has heard of him, once")
	Split.SEEN = {}
	m.CLUES = clues


## Nobody is hurt in there, whoever tries.
func _peace(g) -> void:
	var p = g.players[0]
	var i: int = g.crown.group_of["gatehouse"]
	_stand(p, g.crown.at(Vector2(775, 3450)))
	await _frames(60)
	var pack = g.foes.packs.get(i)
	_check(pack != null and pack.living().size() == Deal.MARKET.size() and pack.living().all(func(e): return e.immune and e.art_name().ends_with("_market")), "the market's own goblins are about, in undyed cloth, with nothing to fight with")
	if pack == null:
		return
	var one = pack.living()[1]
	one.take_hit(999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(not one.dead and one.hp == one.max_hp and not pack.alert, "  a blow does nothing to one, and nobody minds")
	_stand(p, one.global_position + Vector2(30, 14))
	p.input.attack_pressed = true
	await _frames(14)
	p.input.attack_pressed = false
	_check(one.life == "sit", "  but he ducks")
	p.hp = p.max_hp
	var wild = g.foes.packs.values().filter(func(q): return q != pack)
	g.foes.haven = g.foes.haven
	_check(g.foes.haven.has_point(p.global_position) and wild.all(func(q): return q.haven == g.foes.haven) and not g.foes.rooms.has_point(p.global_position), "  nobody else is after anybody in there")


## What the market is dressed in: it grows with the traders, stops nobody on the way to a stall or the gate, and its goblins have nothing
## to fight with and nothing that hurts them.
func _dress() -> void:
	var g = _game(_beaten(1, {"folk": {"pip": 3}}))
	await _frames(20)
	var m = g.split.market
	var strings: Dictionary = Art.json(Camp.BOOK)["bunting"]
	var hangs := func() -> Array:
		var out: Array = m.dress.hung.keys()
		out.sort()
		return out
	_check(hangs.call() == ["bunting_front_left", "bunting_front_right", "bunting_wall_left", "bunting_wall_right"], "with the first trader the four strings by the walls are hung")
	_check(m.dress.hung.values().all(func(n): return n[0].z_index > 20 and n[1].z_index < 0), "  over everybody's head, their shadow on the ground")
	for row in Market.TRADERS.filter(func(r): return r["stall"] != ""):
		_check(Camp.things()[row["stall"]]["land"] == row["land"], "%s has the mark of his own land on his roof (%s)" % [row["id"], row["land"]])
	await _end(g)
	Market.EVERYBODY = 1
	g = _game(_beaten(1, {"folk": {"pip": 3}}))
	await _frames(20)
	m = g.split.market
	_check(m.dress.hung.size() == strings.size() - 1 and m.dress.stands.size() == 7, "with the forest's too there is one from stall to stall (%d strings), and seven things stand about" % m.dress.hung.size())
	await _ways(g, m)
	await _safe(g)
	await _end(g)
	Market.EVERYBODY = 0


## On foot from the front gate to every stall and to his gate, each used when one is there.
func _ways(g, m) -> void:
	var p = g.players[0]
	var from: Vector2 = g.crown.gate_feet() + Vector2(0, 40)
	var spots := {}
	for id in m.stalls:
		spots[id] = m.stalls[id]["foot"] + Vector2(4, 40)
	spots["his gate"] = g.split.gate.at() + Vector2(0, 40)
	for id in spots:
		_stand(p, from)
		var way: PackedVector2Array = g.foes.nav.path(from, spots[id])
		var t := 0
		while t < 900 and not way.is_empty() and p.global_position.distance_to(spots[id]) > 8.0:
			while way.size() > 1 and p.global_position.distance_to(way[0]) < 14.0:
				way.remove_at(0)
			p.input.move = ((way[0] if way.size() > 1 else spots[id]) - p.global_position).normalized()
			await physics_frame
			t += 1
		p.input.move = Vector2.ZERO
		await _frames(4)
		var said: Array = g.ui.prompts.map(func(q): return str(q["text"]))
		p.input.interact_pressed = true
		await _frames(1)
		p.input.interact_pressed = false
		await _frames(3)
		_check(p.global_position.distance_to(spots[id]) < 20.0 and (g.split.stall.is_open if id != "his gate" else said.size() == 1), "  walked to %s in %.1f s and used it (%s)" % [id, t / 60.0, said])
		g.split.stall.close()
		await _frames(3)


## Everything there is to hurt somebody with, thrown at each of the market's goblins; and what they show meanwhile, frame by frame.
func _safe(g) -> void:
	var p = g.players[0]
	var pack = g.foes.packs.get(int(g.crown.group_of["gatehouse"]))
	var calm := ["idle", "move", "sit", "busy", "notice", "wave"]
	var shown := {}
	var look := func():
		for e in pack.members:
			shown[str(e._anim()[0])] = true
			if e._art_tex(str(e._anim()[0])) == null:
				shown["%s of %s: no picture" % [e._anim()[0], e.kind]] = true
	look.call()                              # (the first frame they are there)
	physics_frame.connect(look)
	var at: Array = pack.members.map(func(e): return e.global_position)
	for k in pack.members.size():
		var e = pack.members[k]
		e.take_hit(500.0, Vector2.RIGHT, 400.0, true, Color.WHITE, 1.0, 0.1)
		e._apply_damage(500.0, false, Color.WHITE)
		e.apply_burn(50.0, 3.0)
		e.apply_slow(0.5, 2.0)
		e.apply_stun(2.0)
		e.add_stagger(500.0)
		e.knock = Vector2(900, 0)
		await _frames(2)
		_check(e.hp == e.max_hp and e.burn_time <= 0.0 and e.stun_time <= 0.0 and e.global_position.distance_to(at[k]) < 12.0, "  %s: blows, fire, frost, stuns and shoves do nothing" % e.kind)
	var one = pack.members[0]
	g.foes.haven = g.foes.haven
	g.quarry.add_keg(one.global_position + Vector2(20, 0))
	g.quarry._blast(g.quarry.kegs.back())
	var dbg := Debug.new(g)
	for w in Debug.test_weapons():           # (each with its runes, all of them, right beside one or the other)
		dbg.equip(0, w["data"])
		for k in 4:
			_stand(p, pack.members[k % pack.members.size()].global_position + Vector2(30, 10))
			p.hp = p.max_hp
			p.input.aim_offset = Vector2(-30, 0)
			p.input.ability_pressed = [k == 1, k == 2, k == 3]
			p.input.ability_held = [k == 1, k == 2, k == 3]
			p.input.attack_pressed = k == 0
			await _frames(2)
			p.input.attack_pressed = false
			p.input.ability_pressed = [false, false, false]
			await _frames(16)
			p.input.ability_held = [false, false, false]
			await _frames(6)
	await _frames(300)
	physics_frame.disconnect(look)
	_check(pack.members.size() == Deal.MARKET.size() and pack.members.all(func(e): return not e.dead and e.hp == e.max_hp) and not pack.alert, "  runes, a keg and a blade beside them: all as they were")
	_check(shown.keys().all(func(a): return a in calm), "  and never a weapon in anybody's hand (%s)" % ", ".join(shown.keys()))


# --- His gate ------------------------------------------------------------------------------------------------------------------------------

func _gate() -> void:
	var g = _game(_beaten(1))
	await _frames(20)
	var crown = g.crown
	var gate = g.split.gate
	var p = g.players[0]
	_check(gate != null and not gate.run and not gate.up and not crown.yard.is_open("gatehouse"), "a world he fell in: his own gate is down")
	_check(not crown.horn and gate.words().contains("only the Rusted Warhorn"), "  and wants a horn (%s)" % gate.words())
	_stand(p, gate.at() + Vector2(0, 40))
	await _frames(20)
	gate.use()
	await _frames(90)
	_check(not gate.up and not gate.run, "  without one it stays down")
	var purse = g.loot.purses[0]
	purse.coins = 25
	var goods = g.split.market.stalls["highlands"]["goods"]
	_check(Trade.HORN in goods.wares() and g.split.buy(0, "highlands", Trade.HORN) == "" and crown.horn and int(purse.coins) == 25 - Trade.HORN_PRICE, "the trader sells one for %d coins" % Trade.HORN_PRICE)
	_check(g.split.buy(0, "highlands", Trade.HORN) != "" and int(purse.coins) == 25 - Trade.HORN_PRICE, "  one at a time")
	_check(str(crown.quest(0).get("text", "")).contains("Rattlecrown's gate"), "  and the quest says where to blow it (%s)" % crown.quest(0).get("text", ""))
	var crane: int = crown.group_of["crane"]
	for name in ["crane", "furnace"]:
		var i: int = crown.group_of[name]
		g.foes.fallen[i] = {}
		for k in (g.foes.plan[i]["members"] as Array).size():
			g.foes.fallen[i][k] = 9999.0
	var said: String = await _use_at(g, gate.at() + Vector2(0, 40))
	_check(said == "Blow the Rusted Warhorn" and gate.run and not gate.up, "you blow it at his gate (%s)" % said)
	await _frames(70)
	_check(gate.up and crown.yard.is_open("gatehouse") and not g.foes.fallen.has(crane), "  the bars go up, and everybody behind them is back")
	var steps: int = g.foes.nav.steps(gate.at() + Vector2(0, 40), gate.at() - Vector2(0, 120))
	_check(steps >= 0, "  the way is free")
	_stand(p, gate.at() - Vector2(0, 260))
	await _frames(60)
	_check(not gate.up and gate.words().contains("Raise") and g.foes.inside_yard() and crown.horn, "  they come down behind you, and are raised without another horn")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	crown.start()
	await _frames(10)
	crown._won()
	await _frames(20)
	_check(crown.beaten == 2 and not crown.horn and gate.run and gate.up, "he falls again: the horn cracks and the gate goes up")
	crown.open_hoard(0)
	_stand(p, gate.at() + Vector2(0, 30))
	await _frames(60)
	_check(gate.up, "  it waits for whoever stands in it")
	_stand(p, gate.at() + Vector2(0, 220))
	await _frames(400)
	_check(not gate.up and not gate.run and not crown.yard.is_open("gatehouse"), "  and once everybody is out it wants another horn")
	await _end(g)
	g = _game(kept)
	await _frames(20)
	_check(g.split.gate.run and not g.split.gate.up and g.crown.horn and g.split.gate.words().contains("Raise"), "a world left in the middle of it: the gate may be raised")
	await _end(g)


func _trade() -> void:
	Market.EVERYBODY = 1
	var g = _game(_beaten(1, {"folk": {"pip": 3}}))
	await _frames(20)
	var s = g.split
	var m = s.market
	var bag = g.tools.bag_of(0)
	var purse = g.loot.purses[0]
	var his = m.stalls["highlands"]["goods"]
	var part: String = his.todays("barrel")
	var charm: String = his.todays("trinkets")
	bag.add("hide_small", 1)
	var said: String = await _use_at(g, m.stalls["highlands"]["foot"] + Vector2(4, 40))
	_check(said == "Trade" and s.stall.is_open and s.stall.items() == [Trade.KEG, Trade.MARK, Trade.HORN, part, charm], "you use his stall and see all he has (%s, %s)" % [said, s.stall.items()])
	s.stall.turn()
	_check(s.stall.selling and s.stall.items() == ["hide_small"], "  and on the counter's other side what he would buy of you")
	bag.take("hide_small", 1)
	s.stall.close()
	await _frames(2)
	purse.coins = 5
	_check(s.buy(0, "highlands", Trade.KEG) != "" and int(purse.coins) == 5, "five coins are not enough for a keg")
	purse.coins = 1000
	var got := range(4).map(func(_k): return s.buy(0, "highlands", Trade.KEG))
	_check(got.slice(0, 3) == ["", "", ""] and got[3] != "" and g.quarry.bought_near(m.stalls["highlands"]["foot"]) == 3 and int(purse.coins) == 1000 - 3 * Trade.KEG_PRICE, "three kegs stand beside him, a fourth he keeps (%s)" % got[3])
	var seen: int = s.found_in("highlands")
	var there: Vector2 = m.stalls["highlands"]["goods"].to_mark()
	_check(s.buy(0, "highlands", Trade.MARK) == "" and g.charts.seen(int(there.x), int(there.y)) and m.told == [Vector2i(there)] and s.found_in("highlands") == seen, "a place you had not seen is on your map, and counts for nothing yet")
	_stand(g.players[0], there * TILE)
	await _frames(40)
	_check(m.told.is_empty(), "  it does once you have been there")
	bag.add("hide_small", 2)
	purse.coins = 0
	_check(m.stalls["highlands"]["goods"].offers(0) == ["hide_small"] and s.sell(0, "highlands", "hide_small") == "" and int(purse.coins) == 2 and bag.count("hide_small") == 1 and s.sell(0, "highlands", "meat") != "", "he buys a hide, and nothing you have not got")
	purse.coins = 1000
	for it in [part, charm]:
		_check(his.price(it) > 0 and s.buy(0, "highlands", it) == "" and not it in his.wares() and s.buy(0, "highlands", it) == "It is gone.", "one a day (%s)" % Trade.Bag.name_of(it))
	g.map.age += LandLight.day_len()
	_check(his.wares().size() == 5 and his.todays("barrel") in his.wares() and his.todays("trinkets") in his.wares(), "  another at dawn")
	_check(not Trade.HORN in m.stalls["hollowoak"]["goods"].wares() and s.boss_down("rattlecrown") and not s.boss_down("stag"), "what calls a boss back is at his own land's stall")
	bag.add("wood", 12)
	purse.coins = 50
	var oak: int = bag.count("oak_wood")
	_check(s.buy(0, "hollowoak", "oak_wood") == "" and bag.count("oak_wood") == oak + 5 and bag.count("wood") == 0 and int(purse.coins) == 50 and s.buy(0, "hollowoak", "oak_wood") != "", "the forest's swaps, and wants no coins")
	_check(s.buy(0, "hollowoak", "swiftfoot") == "" and bag.count("swiftfoot") == 1 and int(purse.coins) == 50 - 35, "a potion of his")
	var fair := range(40).map(func(k):
		g.map.age = LandLight.day_len() * (k + 0.5)
		return [his.todays("barrel"), his.price(his.todays("barrel"))])
	_check(fair.all(func(f): return f[1] >= 15) and range(1, 40).filter(func(k): return fair[k][0] != fair[k - 1][0]).size() > 30, "forty days of the barrel: seldom the same twice")
	await _end(g)
	Market.EVERYBODY = 0


# --- Goblins grown with the game ----------------------------------------------------------------------------------------------------

func _grow() -> void:
	var g = _game(_beaten())
	await _frames(20)
	var s = g.split
	var c := _camp(s, "brute")
	var pack = await _go(g, c, Vector2(0, 700))
	var plain := {}
	for e in pack.members:
		plain[e.kind] = [e.max_hp, e.art_name()]
	var many: int = pack.members.size()
	var watch: Array = g.foes.plan.filter(func(q): return str(q.get("site", "")) != "").map(func(q): return (q["members"] as Array).size())
	Split.MORE = 1
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	await _frames(90)
	pack = await _go(g, c, Vector2(0, 700))
	_check(pack.step == 1 and pack.members.size() == many + 1, "the first place of the forest seen: one more goblin a camp")
	for e in pack.members:
		if plain.has(e.kind) and not e.elite and not "hound" in e.kind:
			_check(is_equal_approx(e.max_hp, plain[e.kind][0] * 1.25) and is_equal_approx(e.hp, e.max_hp) and str(e.art_name()).ends_with("_1"), "  a %s has a quarter more health (%.0f, was %.0f) and another metal on (%s)" % [e.kind, e.max_hp, plain[e.kind][0], e.art_name()])
	var one = pack.members[0]
	var hit: float = one.Harm.of(10.0, one) if "Harm" in one else 0.0
	_check(hit == 0.0 or is_equal_approx(hit, 11.0 * load("res://scripts/foes/foe_harm.gd").HARDER), "  and hits a tenth harder")
	var king = await _go(g, _camp(s, "brute", true), Vector2(0, 700))
	_check(is_equal_approx(king.members[0].max_hp, load("res://scripts/foes/brute_king.gd").KING_HP * 1.25), "  the big brute too (%.0f)" % king.members[0].max_hp)
	_check(watch == g.foes.plan.filter(func(q): return str(q.get("site", "")) != "").map(func(q): return (q["members"] as Array).size())  and g.foes.plan[g.crown.group_of["gatehouse"]]["step"] == 0, "  the old king's places and the market are as they were")
	Split.MORE = 2
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	await _frames(90)
	pack = await _go(g, c, Vector2(0, 700))
	var gob: Array = pack.members.filter(func(e): return e.kind == "goblin" and not e.elite)
	_check(pack.members.size() == many + 2 and is_equal_approx(gob[0].max_hp, plain["goblin"][0] * 1.5) and str(gob[0].art_name()).ends_with("_2"), "a second step counts from the start, not from the first (%.0f)" % gob[0].max_hp)
	Split.MORE = 0
	_stand(g.players[0], Vector2(g.map.mouth) * TILE + Vector2(0, 60))
	await _frames(90)
	pack = await _go(g, c, Vector2(0, 700))
	_check(pack.members.size() == many and pack.step == 0, "  and none of it adds up twice")
	await _end(g)
