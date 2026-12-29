extends SceneTree
## Checks for the moor's small sites and its little streams (sites_plan.gd, sites.gd, streams.gd): how many there are on
## each of many lands and that they lie on clear ground, that everything in them can be walked to, taken once and is
## remembered, the bothy's roof, the goat in its pen, bottles filled at a stream, two players, older worlds.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_sites.gd [-- only=plans|take|goat|water|two|saved|moor]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Save := preload("res://scripts/save.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const Sites := preload("res://scripts/highlands/sites.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")

const SEEDS := [424242, 777001, 100007, 31, 909090, 246810, 7, 500500, 333333]
const WORLD := 100007

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_sites_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, save := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = false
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


## The entry with these words player i can use where they stand, or {}.
func _entry(g, i: int, text: String) -> Dictionary:
	for it in g.interactables:
		if str(it["text"]) == text and bool(it["can"].call(i)) and (it["at"] as Vector2).distance_to(g.players[i].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return it
	return {}


## Player i walks to a place, straight, for at most `most` ticks. How near they got.
func _walk(g, i: int, to: Vector2, most := 240) -> float:
	var p = g.players[i]
	for k in most:
		var d: Vector2 = to - (p.global_position + Vector2(0, 14))
		p.input.move = d.normalized() * minf(d.length() / 12.0, 1.0) if d.length() > 2.0 else Vector2.ZERO
		if d.length() <= 2.0:
			break
		await physics_frame
	p.input.move = Vector2.ZERO
	return (p.global_position + Vector2(0, 14)).distance_to(to)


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
	for part in ["plans", "take", "goat", "water", "two", "saved", "moor"]:
		if only in ["", part]:
			await call("_" + part)
	LandLight.fixed = -1.0
	print("%s  The small sites and the streams: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _plans() -> void:
	for s in SEEDS:
		var g = Highlands.new()
		g.world_seed = s
		g.lay_land()
		var m: LandMap = g.map
		var n := {}
		var bad: Array = []
		var close := INF
		for x in g.sites_plan["sites"]:
			var kind: String = x["kind"]
			n[kind] = int(n.get(kind, 0)) + 1
			var r := SitesPlan.ground(kind, x["tile"], x["flip"])
			for y in range(r.position.y, r.end.y):
				for i in range(r.position.x, r.end.x):
					if m.kind(i, y) in [LandMap.ROCK, LandMap.WATER] or m.veil_at(i, y) >= 0:
						bad.append("%s on rock or water at %s" % [kind, Vector2i(i, y)])
			for c in g.chest_plan:
				if c.get("tile") is Vector2i and r.grow(1).has_point(c["tile"]):
					bad.append("%s on a chest" % kind)
			for name in m.sites:
				if (m.sites[name]["at"] as Vector2).distance_to(Vector2(x["tile"])) < 8.0:
					bad.append("%s in %s" % [kind, name])
			for y in g.sites_plan["sites"]:
				if y != x:
					close = minf(close, Vector2(y["tile"] - x["tile"]).length())
		_check(bad.is_empty() and close >= SitesPlan.APART, "world %d: the sites lie on open ground, clear of rock, water, chests and places, %d tiles apart or more %s" % [s, SitesPlan.APART, bad.slice(0, 3)])
		var kinds := 0
		var most := 0
		for kind in SitesPlan.KINDS:
			kinds += 1 if int(n.get(kind, 0)) > 0 else 0
			most = maxi(most, int(n.get(kind, 0)))
		_check(kinds >= 3 and most <= 3 and g.sites_plan["sites"].size() >= 6, "world %d has at least three of the four kinds, never more than three of one: %s" % [s, n])
		var wet: Array = []
		for x in g.sites_plan["streams"]:
			if Vector2(x["tile"] - m.mouth).length() < SitesPlan.STREAM_FROM - 8.0:
				wet.append("by the forge")
			if m.kind(x["tile"].x, x["tile"].y - 1) != LandMap.ROCK:
				wet.append("no rock face over it")
			for t in SitesPlan.covered(x["tile"], x["shape"], x["flip"]):
				if not m.walkable(t.x, t.y):
					wet.append("over rock at %s" % t)
		_check(wet.is_empty() and g.sites_plan["streams"].size() >= 4, "world %d: %d streams, each out of a rock face onto open ground, none near the forge %s" % [s, g.sites_plan["streams"].size(), wet.slice(0, 3)])
		var by: Array = []
		for o in SitesPlan.clear_of(g.sites_plan):
			for x in g.spark_plan["spots"]:
				if Vector2(x["tile"]).distance_to(Vector2(o[0])) < o[1]:
					by.append([x["tile"], o[0]])
		_check(by.is_empty() and g.spark_plan["spots"].size() >= 8, "world %d: no Forge Spark's pocket by any of them %s" % [s, by])
		by = []
		for nest in g.mite_plan:
			for x in g.sites_plan["sites"] + g.sites_plan["streams"]:
				if (nest["home"] as Vector2).distance_to(Vector2(x["tile"])) < SitesPlan.OF_MITES - 2.0:
					by.append([x["tile"], nest["ore"]])
		_check(by.is_empty() and not g.mite_plan.is_empty(), "world %d: no mites' nest by any of them (%d nests) %s" % [s, g.mite_plan.size(), by])
		g.free()
	var a = Highlands.new()
	var b = Highlands.new()
	for g in [a, b]:
		g.world_seed = WORLD
		g.lay_land()
	_check(str(a.sites_plan) == str(b.sites_plan), "the same world has the same sites and streams every time")
	a.free()
	b.free()


func _site(g, kind: String):
	for s in g.sites.sites:
		if s.kind == kind:
			return s
	return null


func _take() -> void:
	var g = _game(WORLD)
	await _frames(5)
	var bag = g.tools.bag_of(0)
	var p = g.players[0]
	# The bothy: in at the door, the roof goes, the chest gives once; out again and it is back.
	var s = _site(g, "bothy")
	_check(s != null and _site(g, "shelter") != null and _site(g, "cart") != null and _site(g, "hide") != null, "world %d has all four kinds" % WORLD)
	var b: Dictionary = g.sites.book["bothy"]
	var door: Vector2 = s.foot + Vector2((b["door"][0] + b["door"][1] * 0.5 - b["size"][0] * 0.5) * 0.8, 0)
	_stand(p, door + Vector2(0, 40))
	await _frames(20)
	_check(is_equal_approx(s.shown, 1.0), "outside, the bothy has its roof on")
	var near: float = await _walk(g, 0, door + Vector2(0, -36))
	await _frames(20)
	_check(near < 6.0 and is_equal_approx(s.shown, 0.0), "you walk in at the door, and its roof is gone while you are inside (%.0f, %.2f)" % [near, s.shown])
	var chest: Vector2 = s.nodes["chest"].position + Vector2(0, 14)
	var got: Array = g.sites.holds_of("chest", s.n)
	var had: int = g.loot.purses[0].coins if got[0] == "coins" else bag.count(got[0])
	var said := await _use_at(g, 0, chest + Vector2(-30, 14))
	await _frames(90)
	var has: int = g.loot.purses[0].coins if got[0] == "coins" else bag.count(got[0])
	_check(said == "Open the shepherd's chest" and has - had == int(got[1]) and g.sites.gone(s, "chest"), "its chest gives %s, once (%d)" % [got, has - had])
	said = await _use_at(g, 0, chest + Vector2(-30, 14))
	_check(said != "Open the shepherd's chest", "an empty chest has no prompt")
	_stand(p, s.foot + Vector2(-50, 40))
	await _frames(30)
	_check(is_equal_approx(s.shown, 1.0), "out again, the roof is back")
	_stand(p, Vector2(s.foot.x, s.hidden.get_center().y))
	await _frames(30)
	_check(is_equal_approx(s.shown, Sites.BEHIND), "behind it you are seen through the roof (%.2f)" % s.shown)
	# The woodcutter's shelter: logs, and the axe for whoever has a plain one.
	s = _site(g, "shelter")
	var logs: Vector2 = g.sites._where(s, "logs")
	var wood: int = bag.count("wood")
	said = await _use_at(g, 0, logs + Vector2(0, 16))
	await _frames(60)
	_check(said == "Take the logs" and bag.count("wood") - wood == Sites.LOGS, "the woodcutter's logs are %d wood" % (bag.count("wood") - wood))
	var stump: Vector2 = g.sites._where(s, "stump")
	said = await _use_at(g, 0, stump + Vector2(0, 16))
	_check(said == "Pull out the axe" and str(g.tools.hands[0].belt["axe"]) == "tin", "the axe in the stump is a tin one, on the belt")
	# Where it went (version 172, Darren: "i pulled axe oout of log and my invewntory was full where did it go ?").
	var told := str(g.loot.said) if "said" in g.loot else ""
	_check(g.tools.news.still(0, "axe", g.tools.clock) == ["belt_axe"] and g.tools.tool_name(0, "axe") == "Tin axe", "it is on its way to the bar, whose slot still shows the old one (%s)" % told)
	await _frames(75)
	_check(g.tools.news.still(0, "axe", g.tools.clock) == [] and g.tools.news.list.size() == 1, "then the slot has it, and is lit")
	await _frames(200)
	_check(g.tools.news.list.is_empty(), "and that is over by itself")
	said = await _use_at(g, 0, stump + Vector2(0, 16))
	_check(said != "Pull out the axe", "and it is taken once")
	# The cart: coins by walking over them, and the crate.
	s = _site(g, "cart")
	var coins: int = g.loot.purses[0].coins
	_stand(p, g.sites._where(s, "coins") + Vector2(0, 8))
	await _frames(60)
	_check(g.loot.purses[0].coins - coins == Sites.COINS, "the cart's spilled coins are picked up by walking over them (%d)" % (g.loot.purses[0].coins - coins))
	got = g.sites.holds_of("crate", s.n)
	had = bag.count(got[0])
	said = await _use_at(g, 0, g.sites._where(s, "crate") + Vector2(0, 16))
	await _frames(60)
	_check(said == "Open the crate" and bag.count(got[0]) - had == int(got[1]), "its crate gives %s" % [got])
	# The hunter's hide: two goat hides.
	s = _site(g, "hide")
	had = bag.count("hide_large")
	said = await _use_at(g, 0, g.sites._where(s, "rack") + Vector2(0, 16))
	await _frames(60)
	_check(said == "Take the goat hides" and bag.count("hide_large") - had == 2, "the hunter's frame has two goat hides on it")
	for kind in SitesPlan.KINDS:
		var x = _site(g, kind)
		_check(g.homes == null or g.homes._of_places(x.tile), "nothing is built on a %s's ground" % kind)
	await _end(g)


func _goat() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var s = _site(g, "hide")
	_check(s.group >= 0 and g.foes.plan[s.group]["members"][0][0] == "goat", "a goat lives in the hunter's pen")
	var other := false
	for x in g.foes.plan:
		other = other or (x["id"] != s.group and s.pen.grow(16.0).has_point((x["home"] as Vector2) * 32.0))
	_check(not other, "and nothing else does")
	var r: Rect2 = s.pen
	_check(g.foes.nav.is_free(Vector2i((r.get_center() / 32.0).floor())), "it has ground of its own")
	var gate: Vector2 = s.nodes["gate"].position + Vector2(0, 14)
	_stand(g.players[0], gate + Vector2(0, 26))
	await _frames(3)
	var in_way: float = await _walk(g, 0, gate + Vector2(0, -34), 60)
	_check(in_way > 20.0, "the shut gate stops you")
	var said := await _use_at(g, 0, gate + Vector2(0, 26))
	await _frames(3)
	in_way = await _walk(g, 0, gate + Vector2(0, -34), 120)
	_check(said == "Open the gate" and in_way < 6.0, "open, you walk in (%s, %.0f)" % [said, in_way])
	await _end(g)


func _water() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var bag = g.tools.bag_of(0)
	var fine := true
	for s in g.streams.streams:
		var at: Vector2 = s.water[s.water.size() / 2]
		fine = fine and g.map.walkable(floori(at.x / 32.0), floori(at.y / 32.0)) and g.streams.holds(Vector2i((at / 32.0).floor()))
	_check(fine and g.streams.streams.size() >= 4, "you wade through every one of the %d streams, and nothing is built in one" % g.streams.streams.size())
	bag.add("bottle", 2)
	var full: int = bag.count("water_bottle")
	var s = g.streams.streams[0]
	var said := await _use_at(g, 0, s.water[2] + Vector2(6, 0))
	await _frames(20)
	_check(bag.count("water_bottle") > full and bag.count("bottle") < 2, "an empty bottle is filled at a stream (%s)" % said)
	await _end(g)


func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(3)
	var s = _site(g, "bothy")
	var inside: Vector2 = s.room.get_center() + Vector2(0, 8)
	_stand(g.players[0], inside)
	_stand(g.players[1], s.foot + Vector2(0, 60))
	await _frames(20)
	_check(is_equal_approx(s.shown, 0.0), "two players: the roof is off while either is inside")
	s = _site(g, "shelter")
	await _use_at(g, 1, g.sites._where(s, "logs") + Vector2(0, 16))
	await _frames(60)
	_check(g.tools.bag_of(1).count("wood") == Sites.LOGS and g.tools.bag_of(0).count("wood") == 0, "what is taken is one lot, whoever takes it")
	_check(g.tools.hands[1].belt.get("axe", "") == "basic", "and the axe still waits for either")
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var s = _site(g, "shelter")
	g.sites._logs(s, 0, s.foot)
	g.sites._open_gate(_site(g, "hide"))
	var was: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var lay := str(SitesPlan.data(g.sites_plan))
	await _end(g)
	g = _game(WORLD, 1, was)
	await _frames(3)
	_check(str(SitesPlan.data(g.sites_plan)) == lay, "a saved world has them where they were")
	_check(g.sites.gone(_site(g, "shelter"), "logs") and g.sites.gone(_site(g, "hide"), "gate") and not g.sites.gone(_site(g, "bothy"), "chest"), "and what was taken stays taken")
	await _end(g)
	# An older world: no "sites" in its save, and somebody dug, felled and built where one would lie.
	var old := was.duplicate(true)
	old.erase("sites")
	var first: Dictionary = {}
	var fresh = Highlands.new()
	fresh.world_seed = WORLD
	fresh.lay_land()
	first = fresh.sites_plan["sites"][0]
	fresh.free()
	var t: Vector2i = first["tile"]
	old["dug"] = (old.get("dug", []) as Array) + [float((t.y - 1) * LandMap.SIZE + t.x)]
	g = _game(WORLD, 1, old)
	await _frames(3)
	_check(g.sites_plan["sites"].size() >= 6 and g.sites_plan["streams"].size() >= 4, "an older world is given them too (%d sites, %d streams)" % [g.sites_plan["sites"].size(), g.sites_plan["streams"].size()])
	_check(not g.sites_plan["sites"].any(func(x): return SitesPlan.ground(x["kind"], x["tile"], x["flip"]).has_point(t + Vector2i(0, -1))), "but none on ground that was worked already")
	await _end(g)
	# A world from before there were streams, with a Forge Spark buried in the rock that one comes out of now.
	old = was.duplicate(true)
	var face: Vector2i = Vector2i(int(was["sites"]["streams"][0][1]), int(was["sites"]["streams"][0][2])) - Vector2i(0, 2)
	old["sparks"]["spots"][1] = [face.x, face.y, 0]
	g = _game(WORLD, 1, old)
	await _frames(3)
	var lies: Vector2i = g.sparks.spots[1].tile
	_check(lies.distance_to(face) > 4.0 and SitesPlan.clear_of(g.sites_plan).all(func(o): return Vector2(lies).distance_to(Vector2(o[0])) >= o[1]), "a Forge Spark buried where a stream comes out now lies somewhere else (%s)" % lies)
	await _end(g)


## The moor's last old pictures (tools/new_art/make_moor.py) and the scree's pebbles.
func _moor() -> void:
	var g = _game(WORLD)
	await _frames(3)
	var Painted = Painter.Painted
	var old := {}
	for t in g.map.things:
		var n := str(t["n"])
		if not Painted.piece_of.has(n):
			old[n] = int(old.get(n, 0)) + 1
	_check(old.is_empty(), "nothing that lies on the moor is drawn from the old pictures any more (%s)" % old)
	var right := true
	for n in ["rubble_a", "rubble_b", "rubble_c", "bones_a", "bones_b", "bones_c", "scrap_a", "scrap_b", "scrap_c", "post", "barrel"]:
		right = right and Painted.pieces.has(n) and (n == "barrel" or Painted.pieces.has(n + "_snow"))
	_check(right, "rubble, bones, scrap heaps, the post and the barrel have their pieces, and snowy ones (the barrel is the Roost's, which has none)")
	_check(Painted.painted_in.has("rubble") and Painted.painted_in.has("bones") and not Painted.painted_in.has("barrel") and not Painted.painted_in.has("heap_0"),
			"rubble and bones are painted into the ground; barrels, heaps and posts stand on it")
	# No drift of wild plants on what somebody keeps clear, or in a stream (the Overseer, 23 December).
	var kept := true
	var ground: Array = []
	for x in g.sites_plan["sites"]:
		var r := SitesPlan.ground(x["kind"], x["tile"], x["flip"])
		for y in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x):
				ground.append(Vector2i(i, y))
	for x in g.sites_plan["streams"]:
		ground.append_array(SitesPlan.covered(x["tile"], x["shape"], x["flip"]))
	for t in ground:
		kept = kept and g.map.tidy.has(t)
	_check(ground.size() > 60 and kept and g.map.frozen().tidy.size() == g.map.tidy.size(), "the painter is told of every tile of a site or a stream (%d)" % ground.size())
	var m: LandMap = g.map
	var had := m.tidy
	var grew := [0, 0]
	for k in 2:
		for x in g.sites_plan["sites"]:
			var c := Vector2i(x["tile"])
			var all_round := {}
			for j in range(-14, 15):
				for i in range(-14, 15):
					all_round[c + Vector2i(i, j)] = true
			m.tidy = all_round if k == 1 else {}
			for j in range(-12, 13):
				for i in range(-12, 13):
					grew[k] += Painted.drift(m, c.x + i, c.y + j).size()
	m.tidy = had
	_check(grew[0] > 0 and grew[1] == 0, "wild plants drift over open moor and never over such a tile (%s plants)" % str(grew))
	# The pebbles: thick in some places, none in others, the same each time they are asked for.
	var bare := 0
	var thick := 0
	var all := 0
	for x in range(0, 100, 2):
		for y in range(0, 100, 2):
			var n := 0
			for k in 4:
				n += Painted._fallen(x + k % 2, y + k / 2, WORLD).size()
			all += 1
			bare += int(n == 0)
			thick += int(n >= 6)
	_check(bare > all / 3 and thick > all / 20, "scree is bare in places and thick with pebbles in others (%d patches of %d bare, %d thick)" % [bare, all, thick])
	_check(str(Painted._fallen(31, 77, WORLD)) == str(Painted._fallen(31, 77, WORLD)), "and a tile's pebbles are always the same ones")
	await _end(g)
