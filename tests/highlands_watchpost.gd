extends SceneTree
## Checks for the Keeper's Watchpost (watchpost_plan.gd, watchpost.gd): where the ruin, the caravan's camp and the
## hidden cellar are put on a land, the caravan by day and leaving at dark and coming back, its elite's piece of the
## horn, the keeper's ghost, the journal and the smith, the cellar's door and its key, two players, and what the
## world's save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_watchpost.gd [-- only=plans|day|back|lectern|ghost|cellar|two|saved|older]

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
const Watchpost := preload("res://scripts/highlands/watchpost.gd")
const Finds := preload("res://scripts/highlands/finds.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Voice := preload("res://scripts/voice.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [6, 13, 25, 31, 52, 4242, 424242]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_watchpost_checks"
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


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
		await _ways()
	if only in ["", "day"]:
		await _day()
	if only in ["", "back"]:
		await _back()
	if only in ["", "lectern"]:
		await _lectern()
	if only in ["", "ghost"]:
		await _ghost()
	if only in ["", "cellar"]:
		await _cellar()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	if only in ["", "older"]:
		await _older()
	print("%s  the Keeper's Watchpost: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where everything is put -----------------------------------------------------------------------------

func _reach(m: LandMap, from: Vector2i, shut: Array, box: Rect2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if not seen.has(n) and box.has_point(n) and m.walkable(n.x, n.y) and not (n in shut):
				seen[n] = true
				todo.append(n)
	return seen


## The ruin's walls and the Quarry's rockfall are shut tiles on the enemies' map of ways. On land 77 one of them stands
## between two big stretches of ground, and every question about a way worked the whole land out anew (a tenth of a
## second each time, in the middle of a fight).
func _ways() -> void:
	var g = _game(77, 1, true)
	await _frames(8)
	var nav = g.foes.nav
	nav.labels()
	_check(not nav.blocked.is_empty() and nav.labels_ok, "with the ruin's walls up, what hangs together on the land is worked out once and trusted")
	var fine := true
	for key: int in nav.blocked:
		fine = fine and nav.label[nav._at(Vector2i(key % LandMap.SIZE, key / LandMap.SIZE))] == 0
	_check(fine, "and no shut tile is part of any stretch")
	_check(nav.joined(Vector2i(g.map.spawn), Vector2i(((g.foes.plan[1] as Dictionary)["home"] as Vector2).floor())), "the camp can be walked to from the cave")
	await _end(g)


func _plans() -> void:
	var n := {"ruin": 0, "same": 0, "way": 0, "inside": 0, "clear": 0, "camp": 0, "cellar": 0, "sealed": 0, "locked": 0, "wider": 0, "old": 0, "away": 0, "quarry": 0, "seen": 0, "door": 0}
	var words := ""
	for seed_value in SEEDS:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var before := m.kinds.duplicate()
		var plan := WatchpostPlan.make(m, chests, folk)
		var again := WatchpostPlan.make(m, chests, folk)
		n["same"] += 1 if str(plan) == str(again) and m.kinds == before else 0
		if not bool(plan["ok"]):
			words += " %d has no ruin" % seed_value
			continue
		n["ruin"] += 1
		var ruin: Rect2i = plan["ruin"]
		var shut: Array = plan["solid"]
		# Everything that could be walked to round the ruin still can, and so can its inside, through the doorway.
		var c := Vector2i(plan["at"])
		var box := Rect2i(c - Vector2i(16, 16), Vector2i(33, 33))
		var from: Vector2i = plan["start"]
		var free := _reach(m, from, [], box)
		var left := _reach(m, from, shut, box)
		n["way"] += 1 if left.size() == free.size() - shut.size() else 0
		n["inside"] += 1 if left.has(ruin.position + Vector2i(2, 2)) and left.has(ruin.position + Vector2i(3, 3)) else 0
		var clear := true
		for ch in chests:
			if ch.get("tile") is Vector2i and ruin.has_point(ch["tile"]):
				clear = false
		if (folk.get("stone", {}) as Dictionary).get("tile") is Vector2i and ruin.has_point(folk["stone"]["tile"]):
			clear = false
		n["clear"] += 1 if clear else 0
		var stone: Vector2i = (folk.get("stone", {}) as Dictionary).get("tile", Vector2i(-1000, -1000))
		n["seen"] += 1 if not WatchpostPlan.stone_hides(ruin, stone) else 0
		n["door"] += 1 if not Rect2i(ruin.position.x + 2, ruin.end.y, 2, 2).has_point(stone) else 0
		var camp: Dictionary = plan["camp"]
		n["camp"] += 1 if camp.has("fire") and camp.has("banner") and camp.values().all(func(t): return left.has(t) and not ruin.has_point(t)) else 0
		var out := _reach(m, from, shut, Rect2i(c - Vector2i(60, 60), Vector2i(121, 121)))
		n["away"] += 1 if out.has(plan["away"]) and Vector2(plan["away"] - c).length() > 10.0 else 0
		var cellar: Dictionary = plan["cellar"]
		if not bool(cellar["ok"]):
			words += " %d has no cellar" % seed_value
			continue
		n["cellar"] += 1
		var qplan := QuarryPlan.make(m, chests, folk)
		QuarryPlan.stamp(m, qplan)
		var veils := m.veils.size()
		WatchpostPlan.stamp(m, plan)
		n["quarry"] += 1 if int(cellar["veil"]) == veils else 0
		var room: Rect2i = cellar["room"]
		var wall: Vector2i = cellar["wall"]
		var rock := true
		var held := true
		for y in range(room.position.y - 1, room.end.y + 1):
			for x in range(room.position.x - 1, room.end.x + 1):
				rock = rock and LandMap.rocky(m.kind(x, y))
				held = held and m.fixed(x, y)
		n["sealed"] += 1 if rock and LandMap.rocky(m.kind(wall.x, wall.y)) and m.walkable(wall.x, wall.y + 1) else 0
		n["locked"] += 1 if held and m.fixed(wall.x, wall.y) else 0
		var finds := Finds.plan(m, chests, folk, WatchpostPlan.find_spots(plan))
		var wider: Array = finds.filter(func(f): return str(f["id"]) == "wider")
		n["wider"] += 1 if wider.size() == 1 and room.has_point(wider[0]["tile"]) else 0
		var gone := true
		for t in m.things:
			if ruin.has_point(Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)) or (str(t["n"]) == "post" and Vector2(int(t["x"]) / 16.0, int(t["y"]) / 16.0).distance_to(plan["at"]) < 8.0):
				gone = false
		n["old"] += 1 if gone else 0
		m.unveil(int(cellar["veil"]))
		var inside := _reach(m, wall + Vector2i(0, 1), shut, box)
		if not inside.has(cellar["slab"]):
			words += " %d: the slab cannot be reached" % seed_value
	var all := SEEDS.size()
	_check(n["same"] == all, "the plan is the same every time, and making it changes nothing on the land")
	_check(n["door"] == all, "the waystone never stands in front of the ruin's doorway (%d of %d)" % [n["door"], all])
	_check(n["seen"] >= all - 1, "nor in front of its corner, but in a land with no other room for the ruin (%d of %d)" % [n["seen"], all])
	_check(n["ruin"] == all and n["cellar"] == all, "every land tried has the ruin and the cellar (%d and %d of %d%s)" % [n["ruin"], n["cellar"], all, words])
	_check(n["way"] == all and n["inside"] == all, "the ruin shuts no way, and its inside can be walked into")
	_check(n["clear"] == all, "it stands clear of the chest and the waystone")
	_check(n["camp"] == all and n["away"] == all, "the camp's pieces stand on open ground, and the way out leads away")
	_check(n["sealed"] == all and n["locked"] == all, "the cellar is plain rock to look at, with open ground before it, and nobody can dig into it")
	_check(n["wider"] == all and words == "", "the Wider thread lies in the cellar, and can be walked to once it is open%s" % words)
	_check(n["old"] == all, "the old posts and cairn are off the ruin's ground")
	_check(n["quarry"] == all, "the cellar's veil comes after all the others, so older worlds' found rooms keep their numbers")


# --- The caravan by day, and leaving at dark ----------------------------------------------------------------

func _day() -> void:
	var m: LandMap = WholeLand.make(WORLD)["map"]
	var groups := FoePlan.make(m)
	var horns := {}
	for grp in groups:
		if bool(grp.get("horn", false)):
			for mm in grp["members"]:
				if bool(mm[1]):
					horns[str(Loot.HORN.get(str(mm[0]), ""))] = str(grp["site"])
	_check(horns == {"horn_body": "quarry", "horn_bell": "watchpost", "horn_mouthpiece": "den"}, "the horn's body is the quarry brute's, its bell the caravan's, its mouthpiece the white hound's (%s)" % str(horns))
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var q = g.watchpost
	var p = g.players[0]
	p.unhurt = true
	_check(q.ok() and q.has_cellar() and q.group >= 0 and q.state == "camp", "by day the caravan camps at the Watchpost")
	_check(q.camp.all(func(c): return c["node"].visible) and q.cart["node"].visible and q.camp[0]["feet"] in _fires(), "its fire, banner, barrel, pot and cart stand there")
	_check(_filled(g, q).is_empty(), "whoever finds a way by the tiles is never sent where the ruin, the lectern or the cart stands %s" % str(_filled(g, q)))
	var hole: Vector2i = (q.plan["ruin"] as Rect2i).position + Vector2i(4, 2)
	var way: PackedVector2Array = g.foes.nav.path((Vector2(hole) + Vector2(1.5, 0.5)) * 32.0, (Vector2(hole) + Vector2(-1.5, 0.5)) * 32.0)
	_check(not g.foes.nav.is_free(hole) and way.size() > 4, "the hole in the wall is too small for the camp: their way in is the doorway (%d steps)" % way.size())
	# Arriving by the waystone.
	_stand(p, q.middle() + Vector2(0, 100))
	await _frames(40)
	var pack = q._pack()
	_check(pack != null and pack.members.size() == 4 and pack.members[0].kind == "slinger" and pack.members[0].elite and pack.members[0].has_meta("horn"), "an elite slinger, two warriors and a war dog, and the slinger has the bell")
	_check(not pack.alert and bool(pack.plan.get("left", false)), "somebody who arrives all at once has a moment before they notice")
	await _frames(330)
	_check(not bool(pack.plan.get("left", false)), "and then they look about them again")
	# Dark: they pack up and go.
	_stand(p, q.middle() + Vector2(0, 100))
	q._calm = 0.0
	pack.alert = true
	LandLight.fixed = 1.0
	await _frames(20)
	_check(q.state in ["camp", "leaving"] and q.camp.all(func(c): return c["node"].visible), "in a fight they do not pack up")
	pack.plan["left"] = true
	pack.alert = false
	await _frames(240)
	_check(q.state == "leaving" and q.camp.all(func(c): return not c["node"].visible) and g.loot.said != "", "at dark they pack up: fire, banner, barrel and pot are gone")
	var n := 0
	var moved := false
	while q.state != "gone" and n < 60:
		pack.plan["left"] = true
		await _frames(60)
		moved = moved or (q.cart["at"] as Vector2).distance_to(q.cart["home"]) > 120.0
		n += 1
	_check(q.state == "gone" and q._pack() == null and moved, "they walk off, the cart dragged along, and are gone (%d s)" % n)
	n = 0
	while q.cart["node"].visible and n < 5:
		_stand(p, q.middle())
		await _frames(30)
		n += 1
	_check(not q.cart["node"].visible, "and the cart with them")
	await _frames(300)
	_check(q._pack() == null, "nobody comes there in the dark")
	_check(_filled(g, q).is_empty(), "with the cart gone its tiles are free again, and none of the ruin's or the lectern's with them %s" % str(_filled(g, q)))
	# Morning, with nobody about.
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(20)
	LandLight.fixed = 0.0
	await _frames(20)
	_check(q.state == "camp" and q.camp.all(func(c): return c["node"].visible) and not q._foes().quiet.has(q.group), "in the morning, with nobody there, the camp stands again")
	await _end(g)
	# In world 23 (and in 1 of 12) the cart stands so near the wall that they share a tile.
	g = _game(23, 1, false, {"seed": 23, "land": WorldGen.GEN})
	await _frames(6)
	q = g.watchpost
	var shared: Array = q.cart["tiles"].filter(func(t): return q.stone.has(t))
	q._stand_camp(false)
	await _frames(3)
	_check(shared.size() > 0 and _filled(g, q).is_empty(), "and a tile the cart shares with the wall is still the wall's when it goes %s, %s" % [str(shared), str(_filled(g, q))])
	await _end(g)


func _fires() -> Array:
	return load("res://scripts/foes/foe.gd").fires


# --- Its elite beaten, and coming back ----------------------------------------------------------------------

func _back() -> void:
	var g = _game(WORLD, 1, true, {}, 1.0)
	await _frames(8)
	var q = g.watchpost
	var p = g.players[0]
	p.unhurt = true
	_check(q.state == "gone" and not q.cart["node"].visible, "a world opened in the dark has no caravan")
	# Morning with somebody standing in the ruin: they walk in.
	_stand(p, q.middle() + Vector2(0, 30))
	await _frames(20)
	LandLight.fixed = 0.0
	var far: bool = q._unseen(q.away_at())
	await _frames(30)
	if not far:
		_check(q.state == "gone", "in the morning, with somebody in sight of the way in, they wait")
		var away: Vector2 = (q.middle() - q.away_at()).normalized()
		for step in 40:
			var at: Vector2 = q.middle() + away * float(step) * 16.0
			if not g.map.walkable(int(at.x / 32.0), int(at.y / 32.0)):
				break
			_stand(p, at)
		await _frames(30)
	if q.state == "coming":
		var pack = q._pack()
		var n := 0
		while q.state == "coming" and n < 60:
			pack.plan["left"] = true
			await _frames(60)
			n += 1
		_check(q.state == "camp" and q.camp.all(func(c): return c["node"].visible) and q.cart["at"] == q.cart["home"], "the caravan walks in with its cart and makes camp (%d s)" % n)
	else:
		# (No spot of this land is out of sight of the way in and still at the Watchpost: they are there once it is left.)
		_stand(p, Vector2(g.map.spawn) * 32.0)
		await _frames(20)
		_check(q.state == "camp", "and once nobody is about, they are back")
	# The elite falls.
	_stand(p, q.middle() + Vector2(0, 100))
	await _frames(40)
	var pack = q._pack()
	var elite = pack.members.filter(func(e): return e.elite)[0]
	elite.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(30)
	_check(q.beaten and g.loot.drops.has("horn_bell"), "its elite beaten leaves the bell on the ground")
	for e in pack.living():
		e.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(20)
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(30)
	_check(q.state == "gone" and not q.wants_back(), "with the bell about, the caravan stays away")
	var lies: Array = g.loot.drops.lying.filter(func(d): return str(d["item"]) == "horn_bell")
	g.loot.drops.take(lies[0], 0)
	await _frames(20)
	_check(not q.wants_back() and q.state == "gone", "(and while somebody carries it)")
	g.tools.bag_of(0).take("horn_bell", 1)
	g.crown.horn = true
	_check(not q.wants_back(), "(and while the squad has the horn)")
	g.crown.gate_open = true
	_check(q.wants_back(), "the horn blown, it comes back")
	g.crown.gate_open = false
	g.crown.horn = false
	await _frames(20)
	_check(q.state == "camp" and not q.beaten and not (q._foes().fallen.has(q.group)), "with the horn cracked and no bell anywhere, it camps there again: the horn can always be made")
	await _end(g)


# --- The keeper's ghost ----------------------------------------------------------------------------------------

func _ghost() -> void:
	var g = _game(WORLD, 1, false, {}, 1.0)
	g.folk.found["said_smith_watchpost"] = true          # (his own hint about the place, said at night: tests/highlands_audio.gd)
	await _frames(8)
	var q = g.watchpost
	var p = g.players[0]
	_check(not q.ghost["on"] and not q.door_found and not q.door.visible, "nothing of the ghost or the cellar shows while nobody is there")
	_stand(p, (Vector2(q.plan["start"]) + Vector2(0.5, 0.5)) * 32.0 + Vector2(20, 10))
	await _frames(20)
	_check(q.ghost["on"] and q.ghost["node"].visible and q.ghost_seen and g.loot.said == Watchpost.SAYS["ghost"], "in the dark, with somebody near, the ghost appears")
	# Left behind, he waits.
	await _frames(120)
	_stand(p, (q.ghost["at"] as Vector2) + Vector2(0, 10.0 * 32.0))
	await _frames(10)
	var at: Vector2 = q.ghost["at"]
	await _frames(120)
	_check(q.ghost["on"] and (q.ghost["at"] as Vector2).distance_to(at) < 2.0, "when you fall behind he waits")
	var walked := true
	var most := 0.0
	var n := 0
	var last: Vector2 = q.ghost["at"]
	var past := INF
	var stood := 0.0
	while not q.door_found and n < 4000:
		_stand(p, (q.ghost["at"] as Vector2) + Vector2(0, 20))
		await physics_frame
		most = maxf(most, (q.ghost["at"] as Vector2).distance_to(last))
		if last.distance_to(q.lectern_foot()) < 60.0 and last.distance_to(q.ghost["at"]) < 0.01:
			stood += 1.0 / 60.0
		last = q.ghost["at"]
		past = minf(past, last.distance_to(q.lectern_foot()))
		var t := Vector2i(floori(last.x / 32.0), floori(last.y / 32.0))
		if not g.map.walkable(t.x, t.y) or (t in q.plan["solid"]):
			walked = false
		n += 1
	_check(q.door_found and q.door.visible and last.distance_to(q.door_at()) < 30.0, "he leads you to the cellar's door, which nobody saw by day (%.0f s)" % (n / 60.0))
	_check(past < 40.0 and stood < 0.1 and q.journal == "" and not Watchpost.SAYS.has("desk"), "past the lectern on his way (%.0f), without stopping there (%.1f s), and the journal is not his to show" % [past, stood])
	_check(walked and most < 3.0, "he walks round rock and walls and through the doorway, never through them (%.1f at most in a tick)" % most)
	await _frames(300)
	_check(not q.ghost["on"] and not q.ghost["node"].visible, "and he fades away")
	LandLight.fixed = 0.0
	q.ghost_rest = 0.0
	await _frames(30)
	_check(not q.ghost["on"] and q.door.visible, "by day he is not there, but the door still is")
	# The journal, and the smith.
	_stand(p, q.lectern_foot() + Vector2(0, 16))
	await _frames(4)
	_check(_prompt(g, "Take the journal") and q.take_journal(0) and g.tools.bag_of(0).count("keeper_journal") == 1 and not q.take_journal(0), "the journal is taken from the lectern, once")
	_check(g.ui.card_title != "", "and its page is read out on a card (pages.gd)")
	g.ui.card_title = ""
	_check(Bag.is_boss("keeper_journal") and Bag.name_of("keeper_journal") != "" and Bag.text_of("keeper_journal") != "", "it is a quest thing with a name and words of its own")
	_check(Voice.text("smith_journal") != "" and not _prompt(g, "Give the smith the keeper's journal"), "(the smith's line about it is there)")
	_stand(p, g.folk.smith_home() + Vector2(0, 26))
	await _frames(4)
	_check(_prompt(g, "Give the smith the keeper's journal"), "beside the smith: give it to him")
	var had: int = g.tools.bag_of(0).count("blank_stone")
	_check(q.give_journal(0) and q.journal == "given" and g.tools.bag_of(0).count("keeper_journal") == 0 and g.tools.bag_of(0).count("blank_stone") == had + 1, "he takes it, and gives a Blank stone")
	await _frames(10)
	_check(g.ui.talking() and str(g.ui.lines).contains("my hand. They broke it"), "and says whose hand it is written in")
	# Lost, it is back on the lectern.
	q.journal = "taken"
	await _frames(70)
	_check(q.journal == "", "a journal nobody has is back on the lectern")
	await _end(g)


# --- The cellar ------------------------------------------------------------------------------------------------

func _cellar() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.watchpost
	var p = g.players[0]
	g.owned[0] = ["tin_blade"]
	var k: int = -1
	for i in g.finds.spots.size():
		if str(g.finds.spots[i]["id"]) == "wider":
			k = i
	await _frames(4)
	var slab: Vector2 = (Vector2(q.plan["cellar"]["slab"]) + Vector2(0.5, 0.5)) * 32.0
	_check(k >= 0 and g.finds.shut_in(k) and not g.finds.spots[k]["node"].visible, "shut in the cellar, the thread is not seen through the rock")
	_stand(p, slab)
	_check(not _prompt(g, "Take the Wider thread"), "nor taken through it")
	_stand(p, q.door_at() + Vector2(0, 18))
	await _frames(4)
	_check(not _prompt(g, "Try the cellar door") and not q.use_door(0), "nobody finds the door before the keeper has shown it")
	q.door_found = true
	q._show()
	_check(_prompt(g, "Try the cellar door") and not q.use_door(0) and g.loot.said == Watchpost.SAYS["locked"], "without the key it is locked, and says so")
	g.tools.bag_of(0).put_back("cellar_key")
	_check(_prompt(g, "Unlock the cellar") and q.use_door(0) and q.is_open() and g.tools.bag_of(0).count("cellar_key") == 0 and g.loot.said == Watchpost.SAYS["open"], "the foreman's key opens it, and is used up")
	await _frames(10)
	p.input.move = Vector2.UP
	await _frames(70)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y + 14.0 < q.door_at().y - 34.0, "you walk in through the door")
	_stand(p, slab + Vector2(0, 18))
	await _frames(4)
	_check(g.finds.lies(k) and g.finds.spots[k]["node"].visible and _prompt(g, "Take the Wider thread") and g.finds.take(0, k) and "wider" in g.owned[0], "and the Wider thread lies there to be taken")
	_check(not g.map.lamps.any(func(l): return (q.plan["cellar"]["room"] as Rect2i).has_point(Vector2i(int(l["x"]) / 16, int(l["y"]) / 16))), "it is dark (version 173) ...")
	var free: Array = []
	var cellar: Rect2i = q.plan["cellar"]["room"]
	for i in cellar.get_area():
		var t := cellar.position + Vector2i(i % cellar.size.x, i / cellar.size.x)
		if g.homes.why_not("wall_torch", t, Vector2i(-1, -1)) == "":
			free.append(t)
	_check(free.size() >= cellar.get_area() / 3 and g.homes.put("wall_torch", free[0], Vector2i(-1, -1), 0, -1, true) == "", "... until somebody puts a torch down in it (on %d of its %d tiles)" % [free.size(), cellar.get_area()])
	# The key cannot be lost before the door is open.
	var g2 = null
	await _end(g)
	g2 = _game(WORLD)
	await _frames(8)
	g2.quarry.key_taken = true
	await _frames(70)
	_check(not g2.quarry.key_taken, "a key nobody has, with the cellar still shut, hangs on its hook again")
	g2.tools.bag_of(0).put_back("cellar_key")
	g2.quarry.key_taken = true
	await _frames(70)
	_check(g2.quarry.key_taken, "(one in somebody's inventory does not)")
	await _end(g2)


# --- Two players -------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, false, {}, 1.0)
	await _frames(8)
	var q = g.watchpost
	var start: Vector2 = (Vector2(q.plan["start"]) + Vector2(0.5, 0.5)) * 32.0
	_stand(g.players[0], Vector2(g.map.spawn) * 32.0)
	_stand(g.players[1], start + Vector2(10, 20))
	await _frames(20)
	_check(q.ghost["on"], "the ghost comes for whoever is there, player two too")
	_check(q.take_journal(1) and g.tools.bag_of(1).count("keeper_journal") == 1, "player two takes the journal")
	_check(q.give_journal(1) and g.tools.bag_of(1).count("blank_stone") == 1 and g.tools.bag_of(0).count("blank_stone") == 0, "and has the smith's stone for it")
	q.door_found = true
	g.tools.bag_of(0).put_back("cellar_key")
	_check(not q.use_door(1) and q.use_door(0) and q.is_open(), "whoever has the key opens the cellar, for both")
	await _end(g)


# --- The save ----------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var q = g.watchpost
	_check(g._world_now().get("watchpost") == {"beaten": false, "journal": "", "door": false, "seen": false}, "a new world's save holds nothing found")
	q.ghost_seen = true
	q.door_found = true
	q.take_journal(0)
	g.tools.bag_of(0).put_back("cellar_key")
	q.use_door(0)
	q.beaten = true
	var data: Dictionary = g._world_now().duplicate(true)
	_check(data.get("watchpost") == {"beaten": true, "journal": "taken", "door": true, "seen": true}, "the world's save keeps the caravan, the journal, the door and the ghost seen (%s)" % str(data.get("watchpost")))
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	g.tools.bag_of(0).put_back("horn_bell")
	var hands: Dictionary = g.tools.hand_data(0).duplicate(true)
	await _end(g)
	g = _game(WORLD, 1, false, data, 0.0, hands)
	await _frames(8)
	q = g.watchpost
	_check(q.is_open() and q.door.visible and q.journal == "taken" and q.beaten and q.state == "gone", "opened again: the cellar stands open, and the journal is with whoever took it, the caravan beaten while they have its bell")
	await _end(g)
	# An older world, and a damaged save.
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "age": 12.0})
	await _frames(8)
	_check(g.watchpost.ok() and g.watchpost.journal == "" and not g.watchpost.is_open() and g.watchpost.state == "camp", "a world saved before the ruin was there has it all untouched")
	await _end(g)
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "watchpost": {"beaten": "yes", "journal": 4, "door": [], "seen": null}})
	await _frames(8)
	_check(g.watchpost.ok() and g.watchpost.journal == "" and not g.watchpost.door_found and not g.watchpost.beaten, "a damaged save breaks nothing")
	await _end(g)
	# Until 26 December the ghost laid the journal on a desk: "desk" in a save is a journal nobody has taken yet.
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "watchpost": {"beaten": false, "journal": "desk", "door": true, "seen": true}})
	await _frames(8)
	q = g.watchpost
	_check(q.journal == "" and q.door_found and q.door.visible and q.ghost_seen and q.take_journal(0) and q.journal == "taken", "a save from before the lectern: the journal lies on it, and the door and the ghost seen are kept")
	await _end(g)
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "watchpost": {"beaten": false, "journal": "given", "door": false, "seen": true}})
	await _frames(80)
	_check(g.watchpost.journal == "given" and not _prompt(g, "Take the journal"), "and one handed in already stays with the smith")
	await _end(g)


# --- The lectern, by day ------------------------------------------------------------------------------------------

## The journal lies there from the start, with the caravan camped before it; its words wait until you are away from them.
func _lectern() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var q = g.watchpost
	var p = g.players[0]
	_check(q.state == "camp" and q.journal == "" and not q.door_found, "by day, in a new world: the caravan is camped there, and the journal lies on the lectern")
	_check(q.book["pieces"].has("lectern") and q.book["pieces"].has("lectern_journal") and not q.book["pieces"].has("desk"), "the lectern has its two pictures: with the journal, and bare")
	for k in 60:
		_stand(p, q.lectern_foot() + Vector2(0, 16))
		p.hp = p.max_hp
		await physics_frame
	_check(not q._living().is_empty() and q.camp_near(0), "(the camp is awake round it)")
	_check(_prompt(g, "Take the journal") and q.take_journal(0) and g.tools.bag_of(0).count("keeper_journal") == 1, "it can be taken by day, with the goblins there")
	_check(g.pages.journal and g.pages.unread == 0 and g.ui.card_title == "", "no card covers the screen before their noses: its words wait")
	_stand(p, Vector2(g.map.spawn) * 32.0)
	var n := 0
	while g.ui.card_title == "" and n < 1800:
		_stand(p, Vector2(g.map.spawn) * 32.0)
		p.hp = p.max_hp
		await physics_frame
		n += 1
	_check(g.pages.unread < 0 and g.ui.card_title != "", "and are read once you are away from them (%.0f s)" % (n / 60.0))
	g.ui.card_title = ""
	await _end(g)


## A save from the middle of the horn quest, made before the bell and the mouthpiece changed carriers: the squad has the
## white hound's bell, or the Roost's mouthpiece, and that elite was beaten. The piece they lack is still to be had.
func _older() -> void:
	for has: String in ["horn_bell", "horn_mouthpiece"]:
		var first = _game(WORLD)
		await _frames(8)
		first.tools.bag_of(0).put_back("horn_body")
		first.tools.bag_of(0).put_back(has)
		var hands: Dictionary = first.tools.hand_data(0).duplicate(true)
		await _end(first)
		var g = _game(WORLD, 1, true, {"seed": WORLD, "land": WorldGen.GEN, "age": 900.0}, 0.0, hands)
		await _frames(8)
		var p = g.players[0]
		p.unhurt = true
		var lacks := "horn_mouthpiece" if has == "horn_bell" else "horn_bell"
		var from := "hound" if has == "horn_bell" else "slinger"
		var other := "slinger" if has == "horn_bell" else "hound"
		_check(g.loot.holds_piece(0, has) and not g.loot.holds_piece(0, lacks), "an older save: they carry %s and lack %s" % [has, lacks])
		var group := -1
		for i in g.foes.plan.size():
			var row: Dictionary = g.foes.plan[i]
			if bool(row.get("horn", false)) and (row["members"] as Array).any(func(m): return str(m[0]) == from and bool(m[1])):
				group = i
		_check(group >= 0, "(somebody on this land carries %s)" % lacks)
		_check(not g.foes.fallen.has(group) and not g.foes.quiet.has(group), "  its carrier stands there again when the world is opened")
		# That elite was beaten already, in this very sitting: its camp fills again once its time is up.
		g.foes.fallen[group] = {0: 0.3}
		await _frames(40)
		_stand(p, (g.foes.plan[group]["home"] as Vector2) * 32.0 + Vector2(0, 120))
		await _frames(60)
		var pack = g.foes.packs.get(group)
		var elite: Array = pack.members.filter(func(e): return is_instance_valid(e) and e.elite) if pack != null else []
		_check(elite.size() == 1, "  beaten once more, it comes back")
		if elite.size() == 1:
			elite[0].take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
			await _frames(30)
			_check(g.loot.drops.has(lacks) and not g.loot.drops.has(has), "  and leaves %s, not a second %s" % [lacks, has])
			for d in g.loot.drops.lying.filter(func(x): return str(x["item"]) == lacks):
				g.loot.drops.take(d, 0)
			_check(g.folk.pieces() >= 3 and g.crown.can_mend(), "  so the Warhorn can be made")
		# The other elite has nothing more to give.
		var again := -1
		for i in g.foes.plan.size():
			var row: Dictionary = g.foes.plan[i]
			if bool(row.get("horn", false)) and (row["members"] as Array).any(func(m): return str(m[0]) == other and bool(m[1])):
				again = i
		_check(again != group, "  (%s is another's)" % has)
		await _end(g)


## The tiles round the ruin that the way-finder calls free and nobody can stand in the middle of (version 168: the test bot
## stood pushing at the cart, which is wider than its tile).
func _filled(g, q) -> Array:
	var out: Array = []
	var ruin: Rect2i = q.plan["ruin"]
	var p = g.players[0]
	var was: Vector2 = p.global_position
	for y in range(ruin.position.y - 5, ruin.end.y + 8):
		for x in range(ruin.position.x - 8, ruin.end.x + 8):
			p.global_position = (Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0
			var hit := KinematicCollision2D.new()
			if g.foes.nav.is_free(Vector2i(x, y)) and p.test_move(p.global_transform, Vector2(0.01, 0), hit) and hit.get_collider() is StaticBody2D:
				out.append(Vector2i(x, y))
	p.global_position = was
	return out
