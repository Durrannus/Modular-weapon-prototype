extends SceneTree
## Checks for the keepers' journal pages (pages_plan.gd, pages.gd), the side quest "Who Put the Forge to Sleep?": where
## they lie on a land, reading them in any order, the last hint, the smith and the forge, that none can be lost, two
## players, and what the save keeps. Also that nothing can be built on the places' ground (build.gd `_of_places`).
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_pages.gd [-- only=plans|quest|two|saved|ground]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const PagesPlan := preload("res://scripts/highlands/pages_plan.gd")
const Pages := preload("res://scripts/highlands/pages.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [1, 2, 3, 7, 41, 52, 77, 4242, 424242]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_pages_checks"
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


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		await _plans()
	if only in ["", "quest"]:
		await _quest()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	if only in ["", "ground"]:
		await _ground()
	if only in ["", "beside"]:
		await _beside()
	LandLight.fixed = -1.0
	print("%s  The keepers' pages: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _plans() -> void:
	var missing := 0
	var by_rock := 0
	for s in SEEDS:
		var g = Highlands.new()
		g.world_seed = s
		g.lay_land()
		var p: Dictionary = g.pages_plan
		var m: LandMap = g.map
		var b: Vector2i = p["body"]
		var ok := b != PagesPlan.NONE
		if ok:
			var d := Vector2(b - m.mouth)
			ok = d.length() >= PagesPlan.FROM - 9.0 and d.length() <= PagesPlan.TO + 9.0
			for name in m.sites:
				ok = ok and (m.sites[name]["at"] as Vector2).distance_to(Vector2(b)) >= 12.0
			for c in g.chest_plan:
				ok = ok and (not c.get("tile") is Vector2i or Vector2(c["tile"] - b).length() >= 4.0)
			ok = ok and str(p["way"]) == PagesPlan.way(d)
			if m.kind(b.x, b.y - 2) == LandMap.ROCK:
				by_rock += 1
			ok = ok and _walks_to(m, m.mouth + Vector2i(0, 2), b)
		_check(ok, "world %d: the keeper sits %s of the cave on open ground, clear of every place and chest, and you can walk there" % [s, p["way"]])
		if bool(g.fault_plan.get("ok", false)):
			var f: Vector2i = p["fault"]
			_check(f != PagesPlan.NONE and m.veil_at(f.x, f.y) == int(g.fault_plan["veil"]) and f != g.fault_plan["chest"] and Vector2(f - g.fault_plan["chest"]).length() < 5.0
				and not (g.fault_plan["crystals"] as Array).any(func(c): return c["tile"] == f), "world %d: the Fault's lies in its shut cavern, near the chest and on nothing else" % s)
		else:
			missing += 1
			_check(p["fault"] == PagesPlan.NONE, "world %d has no cavern: no page either" % s)
		if bool(g.gorge_plan.get("ok", false)):
			var e: Vector2i = p["gorge"]
			_check(m.veil_at(e.x, e.y) == int(g.gorge_plan["alcove"]["veil"]) and e != g.gorge_plan["alcove"]["chest"], "world %d: the gorge's lies in the sealed alcove, beside the chest" % s)
		g.free()
	_check(by_rock >= SEEDS.size() - 1, "he sits against a rock face (%d of %d)" % [by_rock, SEEDS.size()])
	_check(PagesPlan.way(Vector2(0, -5)) == "north" and PagesPlan.way(Vector2(5, 0)) == "east" and PagesPlan.way(Vector2(-4, 4)) == "south-west", "the way is said as the map shows it, north up")


func _walks_to(m: LandMap, from: Vector2i, to: Vector2i) -> bool:
	var seen := {to: true}
	var todo: Array = [to]
	var n := 0
	while n < todo.size():
		var t: Vector2i = todo[n]
		n += 1
		if Vector2(t - from).length() < 3.0:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(t + d) and m.walkable(t.x + d.x, t.y + d.y):
				seen[t + d] = true
				todo.append(t + d)
	return false


func _quest() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.pages
	var p = g.players[0]
	p.unhurt = true
	_check(q.total() == 4 and q.read_so_far() == 0 and q.quest().is_empty() and not g.folk.quests().any(func(r): return r["id"] == "pages"), "nothing is said of the pages before the first is found")
	# The words fit where they are read, and in the game's own letters.
	for kind in ["journal"] + Pages.KINDS:
		var w: String = q.words(kind)
		var most := floori((294.0 - 162.0) / 12.0)
		_check(not w.contains("{") and not w.contains("%") and (kind == "journal" or Plain.lines(w, "text", 112.0).size() <= most), "%s: its words fit the inventory's paper (%d lines)" % [kind, Plain.lines(w, "text", 112.0).size()])
	for kind in Pages.KINDS:
		_check(Rarity.of(Pages.item(kind)) == "quest" and ItemArt.icon(Pages.item(kind)) != null, "%s is a green quest thing with a picture of its own" % Pages.item(kind))
	_check(q.words("fault").contains("%s of the cave" % g.pages_plan["way"]), "the Fault's page says where the last one went: %s" % g.pages_plan["way"])
	# The ones in shut rooms are not seen.
	_check(not q.spots["gorge"].visible and not q.spots["fault"].visible and q.spots["body"].visible and not q.take(0, "gorge"), "two are hidden in their shut rooms, and cannot be taken through the rock")
	# The keeper's own first: any order will do.
	_stand(p, q.at("body") + Vector2(0, 26))
	await _frames(3)
	var it := _entry(g, 0, "Take the page")
	_check(not it.is_empty(), "standing by him, you are asked")
	it["use"].call(0)
	_check(q.state["body"] == "taken" and g.tools.bag_of(0).count("page_body") == 1 and g.ui.card_title == Pages.TITLES["body"] and g.ui.card_body == q.words("body"), "the page is yours, and its words are read out on a card")
	_check(_entry(g, 0, "Take the page").is_empty(), "and it is gone from his hands")
	await _frames(40)
	p.input.interact_pressed = true
	await _frames(2)
	p.input.interact_pressed = false
	await _frames(2)
	_check(g.ui.card_title == "" and g.loot.said.contains("1 of the keepers' 4"), "one press puts it away, and how many there are is said")
	_check(g.folk.quests().back()["id"] == "pages" and str(g.folk.quests().back()["text"]).contains("1 of 4"), "the quest is in the list")
	# The journal counts (the Watchpost tells of it).
	g.watchpost.take_journal(0)
	_check(q.journal and q.read_so_far() == 2 and g.ui.card_body == Pages.JOURNAL, "the Watchpost's journal is one of the four, and can be read")
	g.ui.card_title = ""
	# The smith takes what you have, however few (Darren, 29 December: "dont want the lore pages in inventory all the time").
	var bag = g.tools.bag_of(0)
	var before: int = g.loot.purses[0].memory
	_stand(p, g.folk.smith_home() + Vector2(0, 26))
	await _frames(3)
	var hand := _entry(g, 0, "Give the smith the keepers' pages")
	_check(not hand.is_empty() and q.kept().is_empty() and not q._shelf.visible, "with one page and the journal in your bag, the smith asks for them")
	hand["use"].call(0)
	_check(bag.count("page_body") == 0 and bag.count("keeper_journal") == 0 and g.watchpost.journal == "given" and q.kept() == ["journal", "body"], "one press and he has both: nothing of them is left in the inventory")
	_check(not q.done() and not q.paid and g.loot.purses[0].memory == before and _entry(g, 0, "Give the smith the keepers' pages").is_empty(), "the Memory waits for the last of them")
	# What he has can be read again, on the stone beside him.
	g.ui.card_title = ""
	_stand(p, q._shelf.position + Vector2(0, 16))
	await _frames(70)
	for n in 12:                         # (the smith has his line about the journal to say first)
		if not g.ui.busy():
			break
		p.input.interact_pressed = true
		await _frames(2)
		p.input.interact_pressed = false
		await _frames(30)
	var again := _entry(g, 0, "Read the keepers' pages")
	_check(q._shelf.visible and not again.is_empty(), "they lie on a stone beside him, to be read")
	again["use"].call(0)
	var seen := [g.ui.card_body]
	for n in 2:
		await _frames(40)
		p.input.interact_pressed = true
		await _frames(1)
		p.input.interact_pressed = false
		await _frames(2)
		seen.append(g.ui.card_body if g.ui.card_title != "" else "")
	_check(seen == [Pages.JOURNAL, q.words("body"), ""], "one after another, a press each")
	# With a fight about, no card.
	g.find_room(int(g.gorge_plan["alcove"]["veil"]))
	await _frames(70)
	_check(q.spots["gorge"].visible, "the alcove open, its page is there on the stone")
	var hound = load("res://scripts/highlands/foes.gd").Make.make("hound")
	g.ui.card("Busy", "Something else is up.", 0.0)
	_check(q.take(0, "gorge") and g.ui.card_title == "Busy" and g.loot.said == Pages.SAYS["later"], "with something else on the screen the page only goes in the bag, to be read there")
	hound.free()
	g.ui.card_title = ""
	g.find_room(int(g.fault_plan["veil"]))
	await _frames(70)
	_check(q.take(0, "fault") and q.all_read() and not q.done(), "the last of them, and all are read")
	g.ui.on_card.call()
	g.ui.card_title = ""
	_check(g.loot.said == Pages.SAYS["all"] and str(q.quest()["text"]).contains("smith"), "what they say together is told, and the quest sends you to the smith")
	# A page nobody has is back where it lay; and it is still read.
	g.tools.bag_of(0).take("page_gorge", 1)
	await _frames(70)
	_check(q.state["gorge"] == "" and q.spots["gorge"].visible, "a page nobody has any more is back where it lay")
	_check(q.take(0, "gorge"), "and can be taken again")
	g.ui.card_title = ""
	# The smith.
	var had: int = g.loot.purses[0].memory
	_stand(p, g.folk.smith_home() + Vector2(0, 26))
	await _frames(3)
	it = _entry(g, 0, "Give the smith the keepers' pages")
	_check(not it.is_empty(), "the smith can be shown them")
	it["use"].call(0)
	_check(q.done() and g.loot.purses[0].memory == had + Pages.REWARD and Pages.KINDS.all(func(k): return g.tools.bag_of(0).count(Pages.item(k)) == 0), "he takes the last two, and the fire gives %d Memory for them" % Pages.REWARD)
	_check(g.loot.said == Pages.SAYS["fire"] and _entry(g, 0, "Give the smith the keepers' pages").is_empty() and not q.give(0), "once")
	_check(str(q.quest()["text"]).contains("Hollowoak Forest"), "the quest points on to Hollowoak Forest")
	await _frames(70)
	_check(q.done() and not q.spots["gorge"].has_meta("x") and q.state["gorge"] == "given", "what was given does not come back")
	await _end(g)


func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(8)
	var q = g.pages
	q.journal = true
	g.find_room(int(g.gorge_plan["alcove"]["veil"]))
	g.find_room(int(g.fault_plan["veil"]))
	q.take(0, "gorge")
	g.ui.card_title = ""
	q.take(1, "fault")
	g.ui.card_title = ""
	q.take(1, "body")
	g.ui.card_title = ""
	_check(q.all_read() and g.tools.bag_of(0).count("page_gorge") == 1 and g.tools.bag_of(1).count("page_fault") == 1, "two players: each carries what they found, and all count for both")
	var had := [g.loot.purses[0].memory, g.loot.purses[1].memory]
	_check(q.give(0) and not q.done() and g.loot.said == Pages.SAYS["more"] % [1, 4] and g.loot.purses[0].memory == had[0], "one hands theirs over: the smith waits for the rest")
	_check(q.give(1) and q.done() and g.loot.purses[0].memory == had[0] + Pages.REWARD and g.loot.purses[1].memory == had[1] + Pages.REWARD, "the other hands over the rest: Memory for both")
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD)
	await _frames(6)
	g.pages.take(0, "body")
	g.pages.journal = true
	var w: Dictionary = (g._world_now() as Dictionary).duplicate(true)
	var bag = g.tools.bag_of(0).slots.duplicate(true)
	await _end(g)
	_check(w.has("pages") and w["pages"]["state"]["body"] == "taken", "the world's save has them")
	w = JSON.parse_string(JSON.stringify(w))
	g = _game(WORLD, 1, w.duplicate(true))
	g.tools.bag_of(0).slots = bag
	await _frames(6)
	_check(g.pages.state["body"] == "taken" and g.pages.journal and g.pages.read_so_far() == 2 and g.ui.card_title == "", "opened again: what was read is read, and nothing is shown twice")
	await _end(g)
	# An older world: no pages in its save, its journal found long ago.
	w.erase("pages")
	w["watchpost"]["journal"] = "given"
	g = _game(WORLD, 1, w.duplicate(true))
	await _frames(6)
	_check(g.pages.journal and g.pages.read_so_far() == 1 and g.pages.state["body"] == "", "an older world: its journal counts, and the pages lie there to be found")
	await _end(g)
	# One of version 171, with all of them carried, or all given.
	for how in ["taken", "given"]:
		w["pages"] = {"journal": true, "state": {"gorge": how, "fault": how, "body": how}}
		g = _game(WORLD, 1, w.duplicate(true))
		for kind in Pages.KINDS:
			if how == "taken":
				g.tools.bag_of(0).put_back(Pages.item(kind))
		await _frames(6)
		var memory: int = g.loot.purses[0].memory
		if how == "taken":
			_check(not g.pages.paid and g.pages.give(0) and g.loot.purses[0].memory == memory + Pages.REWARD, "a world of version 171 with every page in the bag: handed in, and paid for")
		else:
			_check(g.pages.paid and g.pages.kept().size() == 4 and g.loot.purses[0].memory == memory, "one that had handed them all in: they lie by the smith, and nothing is paid twice")
		if how == "taken":
			await _end(g)
	await _end(g)


func _ground() -> void:
	var g = _game(WORLD)
	await _frames(6)
	var b = g.homes
	var grid: Vector2i = g.cairn_plan["grid"]
	_check(b.why_not("wall_wood", grid) != "" and b._of_places(grid + Vector2i(2, 1)) and b._of_places(g.cairn_plan["vault"]["front"]) and b._of_places(g.cairn_plan["loose"][0]["tile"]) and not b._of_places(grid + Vector2i(0, 9)),
		"nothing is built on Cairn Field's grid, before its vault or where a stone lies")
	var way: Dictionary = FaultPlan.ways(g.fault_plan)
	_check(way.has(g.fault_plan["entrance"]) and way.has(g.fault_plan["fall"][0]) and way.keys().all(func(t): return b._of_places(t)), "nor on the Fault's way and altar ground (%d tiles)" % way.size())
	_check(b._of_places(g.pages_plan["body"]), "nor where the keeper sits")
	await _end(g)


## The Fault's page and the Gorge's lie by a shut chest, whose own prompt wins where both are near. From the page's
## other side the page is the one that is used, on the keys and on a controller, and the chest stays shut.
func _beside() -> void:
	for s in [WORLD, 4242, 7]:
		for pad in [false, true]:
			var g = _game(s)
			await _frames(20)
			var p = g.players[0]
			p.unhurt = true
			for kind in ["fault", "gorge"]:
				var plan: Dictionary = g.fault_plan if kind == "fault" else g.gorge_plan
				if not bool(plan.get("ok", false)) or g.pages_plan[kind] == PagesPlan.NONE:
					continue
				if g.pages.shut_in(kind):
					g.find_room(g.map.veil_at(g.pages_plan[kind].x, g.pages_plan[kind].y))
				var chest: Vector2 = (Vector2(plan["chest"] if kind == "fault" else plan["alcove"]["chest"]) + Vector2(0.5, 0.75)) * 32.0
				var page: Vector2 = g.pages.at(kind)
				# Somewhere by the page where it is the nearest thing to use.
				var spot := Vector2.INF
				for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
					var o: Vector2 = page + (page - chest).normalized().rotated(turn) * 22.0
					var t := Vector2i((o / 32.0).floor())
					var nearest := ""
					var best := INF
					for it in g.interactables:
						var far: float = (it["at"] as Vector2).distance_to(o - Vector2(0, 14))
						if far < float(it["radius"]) and far < best and bool(it["can"].call(0)):
							best = far
							nearest = str(it["text"])
					if spot == Vector2.INF and g.map.walkable(t.x, t.y) and nearest == "Take the page":
						spot = o
				# (Walked there from beside the chest, with a stick or the keys as a player would.)
				_stand(p, chest + (page - chest).normalized().rotated(0.6) * 26.0)
				p.input.using_pad = pad
				for i in 90:
					var to: Vector2 = spot - (p.global_position + Vector2(0, 14))
					p.input.move = to.normalized() * minf(to.length() / 12.0, 1.0) if to.length() > 2.0 else Vector2.ZERO
					await physics_frame
				p.input.move = Vector2.ZERO
				await _frames(3)
				if pad:
					p.input.dash_pressed = true
				else:
					p.input.interact_pressed = true
				await _frames(1)
				p.input.dash_pressed = false
				p.input.interact_pressed = false
				await _frames(3)
				_check(spot != Vector2.INF and str(g.pages.state[kind]) == "taken", "world %d, %s: the %s's page is taken from its other side, its chest still shut" % [s, "a controller" if pad else "the keys", kind.capitalize()])
				g.ui.card_title = ""
				await _frames(3)
			await _end(g)
