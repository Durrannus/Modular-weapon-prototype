extends SceneTree
## Checks for the Highlands' little critters (Darren, 30 December: "little critters crawling on things etc. u don't interact
## with them"; critters.gd, critters/): how many there are, that none comes or goes in sight, that nothing in the game knows of
## them, that none hangs on rock that has gone, that they clear off, the night's, the lab's switch, the crows up on things.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_critters.gd [-- only=walk|same|rock|off|night|crows]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Critters := preload("res://scripts/highlands/critters.gd")
const Herd := preload("res://scripts/highlands/herd.gd")
const Sim := preload("res://scripts/sim.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_critter_checks"
	_run()


func _run() -> void:
	await process_frame
	for part in [["walk", _walk], ["same", _same], ["rock", _rock], ["off", _off], ["night", _night], ["crows", _crows]]:
		if only == "" or only == part[0]:
			await part[1].call()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _game(foes := false):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	Critters.ON = 1
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = WORLD
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(g, feet: Vector2) -> void:
	var p = g.players[0]
	p.unhurt = true
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	g.rig.snap()


## None but the one put there, and no more to come.
func _alone(c) -> void:
	c.clear()
	c._begun = true
	c._try = 1e9


## A place for one of `kind` anywhere on the land that `ok` likes.
func _find(g, kind: String, ok := func(_s): return true) -> Dictionary:
	var c = g.critters
	var land: Rect2i = g.map.region
	for k in 4000:
		var at := (Vector2(land.position) + Vector2(randf(), randf()) * Vector2(land.size)) * TILE
		var s: Dictionary = c.spots.find(kind, Rect2(at - Vector2(400, 300), Vector2(800, 600)))
		if not s.is_empty() and not c.spots.barred(c.tile_of(s["at"])) and ok.call(s):
			return s
	return {}


func _put(g, kind: String, spot: Dictionary, beside: Vector2):
	_stand(g, spot["at"] + beside)
	await _frames(3)
	_alone(g.critters)
	if spot.has("goal"):
		spot["there"] = true
	return g.critters.make(kind, spot)


# --- Walking about -------------------------------------------------------------------------------------------------------

func _walk() -> void:
	var g = _game()
	await _frames(3)
	var c = g.critters
	_check(c.all.size() >= 6 and c.all.size() <= Critters.MOST + 3, "there are some as the land is first shown (%d)" % c.all.size())
	var home: Vector2 = g.players[0].global_position + Vector2(0, 14)
	var known := {}
	for n in c.all:
		known[n.get_instance_id()] = true
	var popped := 0
	var gone_in_sight := 0
	var met := 0
	var sum := 0
	var most := 0
	var bad := 0
	var by_use := 0
	var kinds := {}
	var seen: Rect2 = g.rig.view_rect()
	var way := PackedVector2Array([home])
	for site in ["quarry", "gorge", "watchpost"]:
		if g.map.sites.has(site):
			way.append_array(g.foes.nav.path(way[-1], Vector2(g.map.sites[site]["at"]) * TILE))
	var leg := 1
	var feet := home
	for i in 5400:
		# (At a walk's pace, with a stop now and then to look about.)
		if leg < way.size() and i % 900 < 600:
			feet = feet.move_toward(way[leg], 143.0 / 60.0)
			leg += 1 if feet.distance_to(way[leg]) < 1.0 else 0
		_stand(g, feet)
		var before: Array = c.all.map(func(n): return [n, n.get_instance_id(), n.drawn_at(), n.kind])
		await process_frame
		seen = g.rig.view_rect().grow(-4.0)
		for row in before:
			if not c.all.has(row[0]) and row[3] != "frog" and seen.has_point(row[2]):
				gone_in_sight += 1
		var here := 0
		for n in c.all:
			if not known.has(n.get_instance_id()):
				known[n.get_instance_id()] = true
				met += 1
				kinds[n.kind] = true
				if seen.has_point(n.drawn_at()):
					popped += 1
				if c.spots.by_something_to_use(n.feet) and not n.flies:
					by_use += 1
			if seen.has_point(n.drawn_at()):
				here += 1
			if c.spots.barred(c.tile_of(n.feet)) and not n.flies and not n.leaving and n.age > 0.6:
				bad += 1
				if bad % 20 == 1:
					print("      in a barred place: %s, %s, %s at %s" % [n.kind, n.get("on"), n.state, c.tile_of(n.feet)])
		sum += here
		most = maxi(most, here)
	_check(met > 20 and kinds.size() >= 7, "others come as you walk (%d, of %d kinds)" % [met, kinds.size()])
	_check(popped == 0, "none appears in sight (%d)" % popped)
	_check(gone_in_sight == 0, "and none vanishes in sight (%d)" % gone_in_sight)
	_check(sum / 5400.0 > 2.0 and sum / 5400.0 < 14.0 and most <= Critters.MOST, "a few on the screen, never a swarm (%.1f, most %d)" % [sum / 5400.0, most])
	_check(bad == 0, "none stays in a base, a boss's ground, the Scrapyard or the Den (%d)" % bad)
	_check(by_use == 0, "none is put by something you can use (%d)" % by_use)
	await _end(g)


# --- Nothing in the game knows of them -----------------------------------------------------------------------------------

func _same() -> void:
	var g = _game()
	await _frames(5)
	var c = g.critters
	var things: int = g.interactables.size()
	_check(c.all.size() > 5 and c.all.all(func(n): return n.get_groups().is_empty() and not n is CollisionObject2D and not n.has_method("take_hit")), "they are in no group, stop nothing and cannot be hit")
	# Half a minute of them in one go, nothing else of the game moving.
	seed(9)
	Sim.seed_with(77)
	var was := [hash(g.net_state()), Sim.rng.state]
	for i in 1800:
		c._process(1.0 / 60.0)
	var now := [hash(g.net_state()), Sim.rng.state]
	var next := randi()
	seed(9)
	_check(was == now, "half a minute of them changes nothing in the game's state and rolls none of its dice")
	_check(next == randi(), "nor the engine's")
	_check(things == g.interactables.size(), "and they give no prompt")
	Critters.ON = 0
	await _frames(3)
	_check(c.all.is_empty() and g.world.get_children().all(func(n): return str(n.get_meta("land", "")) != "critter"), "the lab's switch takes them all away")
	await _end(g)


# --- Rock that goes ------------------------------------------------------------------------------------------------------

func _dig(g, t: Vector2i) -> void:
	g.map.dig(t.x, t.y)
	g.land.changed(t)
	g.land.dug_now(t)
	g.foes.nav.tile_changed(t)
	g.dug_at(t)


func _rock() -> void:
	var g = _game()
	await _frames(3)
	var c = g.critters
	for kind in ["beetle", "spider"]:
		var spot := _find(g, kind, func(s): return s.has("face") and not s.has("top"))
		var n = await _put(g, kind, spot, Vector2(110, 30))
		await _frames(30)
		_check(is_instance_valid(n) and n.on == "wall" and n.lift > 8.0, "a %s is up on a rock face" % kind)
		for x in range(-4, 5):
			var t := Vector2i(c.tile_of(n.feet).x + x, spot["face"])
			if g.map.is_rock(t.x, t.y):
				_dig(g, t)
		await _frames(75)
		_check(is_instance_valid(n) and n.on == "ground" and n.lift == 0.0 and n.leaving, "the rock dug away behind it, it falls and scuttles off (%s)" % str([n.on, n.state, n.lift, n.leaving, n.feet, spot] if is_instance_valid(n) else "gone"))
	var spot := _find(g, "moth", func(s): return s.has("face"))
	spot["goal"] = {}
	spot.erase("top")
	var m = await _put(g, "moth", spot, Vector2(110, 30))
	m.spot.erase("there")
	await _frames(20)
	_check(m.state == "sit" and not m.flies, "a moth asleep on a cave's wall")
	_dig(g, Vector2i(c.tile_of(m.feet).x, spot["face"]))
	await _frames(30)
	_check(m.flies and m.state != "sit", "its rock dug away, it flies up")
	# A boulder broken up under a beetle, a flower picked under a butterfly.
	spot = _find(g, "beetle", func(s): return s.has("thing"))
	var b = await _put(g, "beetle", spot, Vector2(130, 30))
	await _frames(10)
	g.map.remove_thing(spot["thing"])
	await _frames(60)
	_check(is_instance_valid(b) and b.on == "ground" and b.lift == 0.0 and b.leaving, "a boulder broken up under a beetle: it is on the ground")
	spot = _find(g, "butterfly_blue", func(s): return s["goal"].has("plant"))
	var f = await _put(g, "butterfly_blue", spot, Vector2(130, 30))
	f.state_t = 100.0
	await _frames(10)
	var sat: bool = f.state == "sit"
	g.map.pick(spot["goal"]["plant"].x, spot["goal"]["plant"].y, 500.0)
	await _frames(20)
	_check(sat and (f.state != "sit" or f.goal.get("plant") != spot["goal"]["plant"]), "a flower picked under a butterfly: it is off again")
	await _end(g)


# --- Clearing off --------------------------------------------------------------------------------------------------------

func _off() -> void:
	# (No enemies on the land for this: a pack hunting near by sends them off too, and the place is found by chance.)
	var g = _game()
	await _frames(3)
	var c = g.critters
	var spot := _find(g, "bird")
	_stand(g, spot["at"] + Vector2(230, 30))
	await _frames(3)
	_alone(c)
	c._put("bird", spot, true)
	await _frames(40)
	_check(c.all.size() >= 2 and c.all.all(func(n): return not n.leaving), "a few birds peck about while you keep off (%d)" % c.all.size())
	_stand(g, spot["at"] + Vector2(70, 10))
	await _frames(30)
	_check(c.all.size() >= 2 and c.all.all(func(n): return n.state == "fly"), "come near and they are all up at once")
	await _frames(420)
	_check(c.all.is_empty(), "and gone off the screen (%d left)" % c.all.size())
	spot = _find(g, "frog")
	var frog = await _put(g, "frog", spot, Vector2(150, 30))
	await _frames(20)
	_check(is_instance_valid(frog) and not frog.leaving, "a frog sits by the water")
	_stand(g, frog.feet + Vector2(40, 0))
	await _frames(90)
	_check(c.all.is_empty() or frog.leaving, "come near and it hops for the water")
	await _end(g)
	# A fight: whoever is near it leaves.
	g = _game(true)
	await _frames(3)
	c = g.critters
	var group: Dictionary = g.foes.plan.filter(func(q): return q["what"] == "goblins")[0]
	_stand(g, group["home"] * TILE + Vector2(150, 0))
	for i in 600:
		await physics_frame
		if g.foes.packs.has(int(group["id"])):
			break
	_alone(c)
	var by := g.players[0].global_position as Vector2 + Vector2(60, 0)
	var bee = c.make("butterfly_cream", {"at": by, "goal": {"at": by, "lift": 14.0}, "there": true})
	g.foes.packs[int(group["id"])].wake()
	for i in 90:
		await physics_frame
	_check(g.fight_near(0) and (not is_instance_valid(bee) or bee.leaving), "in a fight, one close by clears off")
	await _end(g)


# --- Night ---------------------------------------------------------------------------------------------------------------

func _night() -> void:
	var g = _game()
	await _frames(3)
	var c = g.critters
	var spot := _find(g, "bee")
	var bee = await _put(g, "bee", spot, Vector2(150, 30))
	var worm_at := _find(g, "glow_worm")
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	await _frames(60)
	_check(not is_instance_valid(bee) or bee.leaving, "a bee goes home at dusk")
	var worm = await _put(g, "glow_worm", worm_at, Vector2(160, 40))
	await _frames(150)
	var bright: float = worm.glow.modulate.a
	_check(bright > 0.6, "a glow-worm glows by night (%.2f)" % bright)
	_stand(g, worm.feet + Vector2(30, 10))
	await _frames(120)
	_check(worm.glow.modulate.a < bright * 0.5, "and dims while you are close (%.2f)" % worm.glow.modulate.a)
	# Moths round a light that is lit, and gone from one that is not.
	var foot: Vector2 = g.beacons.spots[0].foot
	LandLight.extra.append({"x": foot.x / 2.0, "y": foot.y / 2.0, "r": 60, "strength": 0.9, "check": true})
	_stand(g, foot + Vector2(170, 40))
	await _frames(5)
	_alone(c)
	c._look_about()
	var l: Dictionary = c.spots._round_it(c.lights.filter(func(x): return x["at"].distance_to(foot) < 9.0)[0])
	var moth = c.make("moth", {"at": foot, "goal": l, "there": true})
	await _frames(300)
	_check(is_instance_valid(moth) and moth.state == "round" and moth.feet.distance_to(foot) < 30.0, "a moth goes round and round a light")
	LandLight.extra = LandLight.extra.filter(func(x): return not x.has("check"))
	await _frames(90)
	_check(not is_instance_valid(moth) or moth.state != "round" or moth.feet.distance_to(foot) > 30.0, "the light out, it leaves it")
	# One somebody has put down is in two lists (the base's and the map's lamps), and is one light.
	var here: Vector2 = g.homes.torch_light(0) if g.homes.lights().is_empty() else Vector2.ZERO
	g.homes.torches[0] = {"node": null}
	g.map.stamp_lamp({"x": roundi(here.x), "y": roundi(here.y), "r": 40})
	c._view = Rect2(here * 2.0 - Vector2(500, 300), Vector2(1000, 600))
	c._look_about()
	_check(c.lights.filter(func(x): return x["at"].distance_to(here * 2.0) < 20.0).size() == 1, "a torch put down is one light to a moth, not two")
	g.homes.torches.erase(0)
	# In the dark under the hill they are as dark as the floor they stand on.
	# (Several places are tried: some of the floors found are by a cave's mouth, where it is still half light.)
	var unlit := func(s): return s["on"] == "ground" and g.map.lamps.all(func(q): return (Vector2(q["x"], q["y"]) * 2.0).distance_to(s["at"]) > 400.0)
	for k in 12:
		var dark := _find(g, "woodlouse", unlit)
		if dark.is_empty():
			break
		var w = await _put(g, "woodlouse", dark, Vector2(200, 40))
		g.land.settle()
		w.take_light()
		var floor_light: Color = g.land.light_at(w.feet)
		if floor_light.v < 0.6 or k == 11:
			_check(w.self_modulate.is_equal_approx(floor_light) and floor_light.v < 0.6, "a woodlouse in an unlit cave is as dark as the floor (%.2f)" % floor_light.v)
			break
	await _end(g)


# --- The crows up on things ----------------------------------------------------------------------------------------------

func _crows() -> void:
	var g = _game()
	await _frames(3)
	var up: Array = g.herd.beasts.filter(func(b): return b["perch"] > 0.0)
	var own: int = g.herd_plan.size()
	_check(up.size() >= 4 and g.herd.beasts.size() == own + up.size() and g.herd.beasts.slice(own).all(func(b): return b["perch"] > 0.0), "crows sit up on some cairns and stones, after the land's own in the list (%d and %d)" % [up.size(), own])
	var again := Critters.perched(g.map)
	_check(again.size() == up.size() and range(up.size()).all(func(k): return again[k]["at"] == up[k]["home"]), "the same ones every time")
	var b: Dictionary = up[0]
	var home: Vector2 = b["home"]
	_stand(g, home + Vector2(500, 0))
	await _frames(10)
	var n = b["node"]
	_check(n != null and n.mode == "calm" and n.lift == b["perch"], "one sits up there while nobody is near (%.0f up)" % b["perch"])
	_stand(g, home + Vector2(60, 40))
	for i in 20:
		await physics_frame
	_check(n.mode == "fly" and n.lift > b["perch"], "and flies up from there when you come")
	_stand(g, home + Vector2(700, 0))
	for i in int((Herd.CROW_BACK + 5.0) * 60.0):
		await physics_frame
	_check(n.mode == "calm" and n.lift == b["perch"] and n.feet == home, "it comes back to its stone")
	for t in g.map.things:
		if (Vector2(t["x"], t["y"]) * 2.0).distance_to(home) < 30.0 and str(t["n"]).get_slice("_", 0) in ["cairn", "stone"]:
			g.map.remove_thing(t)
			break
	for i in 120:
		await physics_frame
	_check(n.mode == "gone" and not n.visible, "its stone gone, so is the crow, for good (%s)" % n.mode)
	await _end(g)
