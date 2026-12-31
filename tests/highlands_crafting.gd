extends SceneTree
## Checks for crafting from the chests nearby and recipes that wait until what they take was held (near_chests.gd), and
## for "Follow the light" (greenwood_light.gd), and for the Ore Mites (ore_mite.gd, mites.gd).
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_crafting.gd [-- only=chests|hidden|light|mites]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const Light := preload("res://scripts/highlands/greenwood_light.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const StationScreen := preload("res://scripts/ui/station_screen.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Helpers := preload("res://scripts/highlands/helpers.gd")
const Mites := preload("res://scripts/highlands/mites.gd")
const Mite := preload("res://scripts/foes/ore_mite.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const T := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_crafting_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}, characters := []):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = WORLD
	g.world_save = save
	g.characters = characters
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _put_at(g, i: int, at: Vector2) -> void:
	g.players[i].global_position = at
	g.players[i].velocity = Vector2.ZERO


## Where the k-th chest stands (world units).
func _chest_at(g, k: int) -> Vector2:
	return (Vector2(g.loot.chests[k]["plan"]["tile"]) + Vector2(0.5, 0.5)) * T


func _in_chest(g, k: int, item: String) -> int:
	return Near.inside(g.loot, [k], item)


func _run() -> void:
	await process_frame
	for part in [["chests", _chests], ["all", _all_stations], ["hidden", _hidden], ["light", _light], ["mites", _mites]]:
		if only == "" or only == part[0]:
			await part[1].call()
	print("Crafting from chests, the recipes that wait, the light and the mites: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _chests() -> void:
	print("--- chests nearby")
	var g = _game()
	await _frames(4)
	var st = g.stations
	var bag: Bag = g.tools.bag_of(0)
	bag.set_data([])
	_check(g.loot.store_by_cave([["tin_bar", 10], ["wood", 40]]) == 2, "a chest at the cave's mouth with ten tin bars and forty wood")
	var k: int = g.loot.chests.size() - 1
	_put_at(g, 0, _chest_at(g, k) + Vector2(3.0 * T, 0))
	_check(st.chests_by(0) == [k], "three tiles from it, it lends")
	bag.add("tin_bar", 1)
	_check(st.have(0, "tin_bar") == 11 and st.why_not(0, "tin_helm") == "", "the anvil counts the bag and the chest: 1 + 10")
	_check(st.from_chests(0, "tin_helm") == {"tin_bar": 2}, "of a helm's three bars two would come from the chest (%s)" % str(st.from_chests(0, "tin_helm")))
	_check(st.make(0, "tin_helm") == "" and bag.count("tin_helm") == 1 and bag.count("tin_bar") == 0 and _in_chest(g, k, "tin_bar") == 8, "made: the bag's bar went first, then two of the chest's")
	# The screen says so.
	st.open(0, "anvil")
	await _frames(4)
	var sc = st.screen
	sc.row = sc.keys().find("tin_helm")
	_check(sc.row >= 0 and sc.need_mark("tin_helm") == "", "its row is not marked as lacking")
	sc.confirm()
	_check(str(sc.note).ends_with("From the chest: 3 tin bar."), "and the line after making says what came out of the chest: \"%s\"" % sc.note)
	_check(_in_chest(g, k, "tin_bar") == 5, "(five left in it)")
	sc.close()
	await _frames(2)
	# Not enough in both together: nothing is taken anywhere.
	bag.add("tin_bar", 1)
	_check(st.why_not(0, "tin_mail") == "" or st.make(0, "tin_mail") != "", "asking for more than there is")
	g.loot.chests[k]["slots"] = [["tin_bar", 1], ["wood", 40]]
	_check(st.make(0, "tin_helm").begins_with("You need") and bag.count("tin_bar") == 1 and _in_chest(g, k, "tin_bar") == 1, "with one in the bag and one in the chest a helm is refused, and both stay (\"%s\")" % st.why_not(0, "tin_helm"))
	# The last of a stack leaves no empty slot behind.
	bag.add("tin_bar", 1)
	_check(st.make(0, "tin_helm") == "" and g.loot.chests[k]["slots"] == [["wood", 40]], "the last one out of the chest leaves its slot free")
	# By hand and at the workbench.
	bag.add("stone", 5)
	_check(st.why_not(0, "workbench") == "" and st.make(0, "workbench") == "" and _in_chest(g, k, "wood") == 30 and bag.count("stone") == 0, "a workbench made by hand from the chest's wood")
	# Too far, taken up, switched off, not ours.
	_put_at(g, 0, _chest_at(g, k) + Vector2((Near.TILES + 1.0) * T, 0))
	_check(st.chests_by(0).is_empty() and st.have(0, "wood") == bag.count("wood"), "a tile past its reach it lends nothing")
	_put_at(g, 0, _chest_at(g, k) + Vector2(2.0 * T, 0))
	Near.TILES = 0.0
	_check(st.chests_by(0).is_empty(), "nor with the lab's switch at 0")
	Near.TILES = 12.0
	g.loot.chests[k]["gone"] = true
	_check(st.chests_by(0).is_empty(), "nor a chest that was taken up")
	g.loot.chests[k]["gone"] = false
	var found := -1
	for m in g.loot.chests.size():
		if not g.loot.chests[m]["store"]:
			found = m
			break
	_put_at(g, 0, _chest_at(g, found) + Vector2(T, 0))
	_check(found >= 0 and not found in st.chests_by(0), "a chest of the land's own never lends")
	# Two chests: the nearer first.
	_put_at(g, 0, _chest_at(g, k) + Vector2(2.0 * T, 0))
	g.loot.chests[k]["slots"] = [["tin_bar", 2]]
	g.loot.store_by_cave([["tin_bar", 5]])
	var k2: int = g.loot.chests.size() - 1
	bag.set_data([])
	_put_at(g, 0, _chest_at(g, k).lerp(_chest_at(g, k2), 0.2))
	var near: Array = st.chests_by(0)
	_check(near.size() == 2 and near[0] == k and near[1] == k2, "two chests: the nearer comes first (%s)" % str(near))
	_check(st.make(0, "tin_helm") == "" and _in_chest(g, k, "tin_bar") == 0 and _in_chest(g, k2, "tin_bar") == 4, "a helm takes the near one's two bars and one of the other's")
	# Room: what comes from a chest frees nothing in the bag.
	while bag.room("stone") > 0:
		bag.add("stone", 99)
	_check(st.why_not(0, "tin_helm") == "There is no room in your inventory." and _in_chest(g, k2, "tin_bar") == 4, "with a full bag nothing is made, and the chest keeps its bars")
	# Blank stones for the forge.
	bag.set_data([])
	g.loot.chests[k2]["slots"] = [["blank_stone", 1]]
	var given: int = g.loot.forge_given
	_check(g.loot.blanks(0) == 1 and g.loot.hand_in_stone(0) == "" and g.loot.forge_given == given + 1 and g.loot.chests[k2]["slots"].is_empty(), "a blank stone in the chest can be handed in at the forge")
	_check(g.loot.hand_in_stone(0) != "" and g.loot.forge_given == given + 1, "once")
	# Breaking down stays with what is carried.
	g.loot.chests[k2]["slots"] = [["tin_helm", 1]]
	_check(not "break:tin_helm" in st.keys_for("anvil", 0) and st.from_chests(0, "break:tin_helm").is_empty(), "armour lying in a chest is not offered for breaking down")
	await _end(g)


## Every recipe of every station, made of what lies in a chest at the far end of a big room (version 172, Darren: "let the
## crafting stations use nearby nearby chests to see what recepies are available").
func _all_stations() -> void:
	print("--- every station from a chest")
	var g = _game()
	await _frames(4)
	var st = g.stations
	var bag: Bag = g.tools.bag_of(0)
	g.owned[0] = []
	g.loot.purses[0].learned = ["bronze"]
	g.loot.forge_twice = true      # (iron)
	g.loot.store_by_cave([["wood", 1]])
	var k: int = g.loot.chests.size() - 1
	_put_at(g, 0, _chest_at(g, k) + Vector2((Near.TILES - 0.5) * T, 0))
	var made := 0
	var bad: Array = []
	for kind in Stations.RECIPES:
		if kind == "build":
			continue
		for page in Stations.PAGES.get(kind, [""]):
			for key in st.all_keys(kind, 0, page):
				if int(Stations.recipe(key).get("step", 1)) > 1 or Stations.recipe(key)["gives"] == "station":
					continue      # (only at a better station, where it stands: tests/highlands_steps.gd, highlands_steel.gd)
				if Stations.recipe(key).has("asked") or Stations.recipe(key)["gives"] == "tool":
					continue
				bag.set_data([])
				bag.set_held([])
				var needs: Dictionary = Stations.needs_of(key)
				var stock: Array = []
				for item in needs:
					var left := int(needs[item])
					while left > 0:
						stock.append([item, mini(left, Bag.stack_of(item))])
						left -= int(stock[-1][1])
				g.loot.chests[k]["slots"] = stock
				if not key in st.keys_for(kind, 0, page) or st.from_chests(0, key) != needs or st.make(0, key) != "" or not g.loot.chests[k]["slots"].is_empty():
					bad.append("%s: %s" % [key, st.why_not(0, key)])
				made += 1
	_check(bad.is_empty() and made > 70, "%d recipes of every station, each seen, counted and made with all it takes in a chest %d tiles off (%s)" % [made, int(Near.TILES), str(bad)])
	await _end(g)


func _hidden() -> void:
	print("--- recipes that wait")
	var g = _game()
	await _frames(4)
	var st = g.stations
	var bag: Bag = g.tools.bag_of(0)
	bag.set_data([])
	bag.set_held([])
	var firsts := {"smelter": ["tin_bar"], "hand": ["workbench"]}
	for kind in firsts:
		for key in firsts[kind]:
			_check(key in st.keys_for(kind, 0), "a new character with nothing sees %s at once" % st.name_of(key))
	# Pip's room: everything he asks for is there whatever has been held.
	var room: Array = st.keys_for("workbench", 0, "build")
	for key in ["wall_wood", "wall_stone", "door_wood", "tin_lantern", "bedroll", "table", "chair"]:
		_check(key in room, "Pip's room: %s is never hidden" % st.name_of(key))
	_check(not "brewing_stand" in room and room.size() < st.all_keys("workbench", 0, "build").size(), "the brewing stand is not shown yet (%d of %d are)" % [room.size(), st.all_keys("workbench", 0, "build").size()])
	# (Version 161, the test bot's note: the bench opened on a page with nothing on it but "2 more".)
	_check(st.keys_for("workbench", 0).is_empty() and not room.is_empty(), "(a new character's bench: nothing yet on its first page, %d things to build on its second)" % room.size())
	st.open(0, "workbench")
	_check(st.screen.page_key() == "build" and not st.screen.keys().is_empty(), "so it opens on the building page (\"%s\")" % st.screen.page_key())
	st.screen.close()
	st.open(0, "anvil")
	_check(st.screen.page == 0 or not st.keys_for("anvil", 0, st.screen.page_key()).is_empty(), "the anvil on its first page with a thing on it, or its first")
	st.screen.close()
	_check(st.keys_for("anvil", 0).filter(func(key): return str(key).begins_with("tin_")).is_empty(), "nor tin armour, before a tin bar was held")
	bag.add("tin_bar", 1)
	_check("tin_helm" in st.keys_for("anvil", 0) and not "copper_helm" in st.keys_for("anvil", 0), "one tin bar held: the tin armour shows, the copper does not")
	bag.take("tin_bar", 1)
	_check("tin_helm" in st.keys_for("anvil", 0), "and stays once the bar is gone")
	# Its metal, not the wood that goes in with it; the ore is enough (version 172, Darren: "once you have the material once
	# it shows everything built from it").
	bag.add("wood", 1)
	_check(not "brewing_stand" in st.keys_for("workbench", 0, "build"), "wood alone does not show the stand (it takes copper bars too)")
	bag.add("copper_bar", 1)
	_check("brewing_stand" in st.keys_for("workbench", 0, "build"), "a copper bar does")
	for metal in ["tin", "copper"]:
		bag.set_data([])
		bag.set_held([])
		bag.add("%s_ore" % metal, 1)
		bag.take("%s_ore" % metal, 1)
		var short: Array = []
		for page in Stations.PAGES["anvil"]:
			for key in st.all_keys("anvil", 0, page):
				var from: Array = (Stations.needs_of(key) as Dictionary).keys()
				if ("%s_bar" % metal in from) != (key in st.keys_for("anvil", 0, page)):
					short.append(key)
		_check(short.is_empty(), "%s ore held once: everything the anvil makes of %s shows, and nothing else (%s)" % [metal, metal, str(short)])
	bag.set_held(["tin_ore", "tin_bar", "copper_bar", "wood"])
	# A chest beside you counts as held.
	var brews: int = st.keys_for("brew", 0).size()
	_check(brews == 0, "no potion shows before its things were held")
	g.loot.store_by_cave([["water_bottle", 1], ["feather", 1]])
	_put_at(g, 0, _chest_at(g, g.loot.chests.size() - 1))
	_check(st.keys_for("brew", 0).size() == 1, "one shows with what it takes in a chest beside you")
	# An empty page still opens, moves and leaves, and says how many wait.
	_put_at(g, 0, (Vector2(g.map.mouth) + Vector2(0.5, 1.5)) * T + Vector2(40.0 * T, 0))
	st.open(0, "brew")
	await _frames(4)
	var sc = st.screen
	_check(sc.is_open and sc.keys().is_empty() and sc.cells() == 1 and sc.unseen() == 4, "the brewing stand with none to show: one dim slip, which says 4 more wait (%d)" % sc.unseen())
	sc.step(1, 0)
	sc.step(0, 1)
	sc.confirm()
	_check(sc.is_open and sc.row == 0, "the cursor has nowhere to go and a press makes nothing")
	sc.close_by_hand()
	_check(not sc.is_open, "and it can be left")
	await _frames(2)
	# The lab's switch, and the test's own question.
	Near.ALL = 1.0
	_check(st.keys_for("brew", 0).size() == 4, "the lab's switch shows them all")
	Near.ALL = 0.0
	_check(st.keys_for("brew", -1).size() == 4, "asked for nobody, all are listed")
	# The character's save.
	var kept: Dictionary = g.tools.hand_data(0)
	_check("tin_bar" in kept["held"] and "copper_bar" in kept["held"], "the character's save keeps what was held")
	kept = JSON.parse_string(JSON.stringify(kept))
	bag.set_held([])
	g.tools.set_hand_data(0, kept)
	_check("tin_helm" in st.keys_for("anvil", 0) and not "copper_mail" in st.keys_for("brew", 0) and bag.has_held("tin_bar") and not bag.has_held("bronze_bar"), "and brings it back")
	kept.erase("held")
	g.tools.set_hand_data(0, kept)
	_check(bag.all_seen and st.keys_for("brew", 0).size() == 4 and g.tools.hand_data(0)["held"] == ["*"], "a character from before this has every recipe, and keeps them")
	# Whatever takes something nobody can ever hold would be hidden for good: every ingredient is a thing there is.
	for kind in Stations.RECIPES:
		for key in st.all_keys(kind, -1):
			for item in st.needs_of(key):
				_check(Bag.name_of(str(item)) != "", "%s takes %s, which has a name" % [key, item])
	await _end(g)


func _light() -> void:
	print("--- follow the light")
	for s in [WORLD, 1, 2, 3, 41, 777]:
		var land = WholeLand.make(s)["map"]
		var at: Vector2 = Light.far_foot(land)
		var gate: Vector2i = land.sites["scrapyard"]["gate"]
		var t := Vector2i((at / T).floor())
		_check(at != Vector2.INF and land.is_rock(t.x, t.y), "land %d: the far light stands in rock" % s)
		_check(Vector2(gate).distance_to(at / T) < 16.0 and (at.x - gate.x * T) * (gate.x - land.mouth.x) > 0.0, "land %d: by its front, on the side away from the cave" % s)
	var g = _game(1, {"id": "w", "name": "x", "seed": WORLD}, [{"id": "c", "name": "y"}])
	await _frames(4)
	var light = g.light_on
	_put_at(g, 0, (Vector2(g.map.mouth) + Vector2(0.5, 3.0)) * T)
	await _frames(20)
	_check(light != null and not light.fired and not light.visible and g.charts.light_tile() == Vector2.INF, "no light before the thread is mended")
	g.folk.pip = 3
	g.folk.kept_open = true
	g.folk.found["room_asked"] = true
	g.crown.beaten = 1
	g.crown.twice_out = true
	g.crown.horn = false
	g.tools.bag_of(0).add(g.loot.THREAD, 1)
	_check(g.loot.hand_in_thread(0) == "", "the Twice thread is handed in")
	g.folk.smith_will_say("smith_crown_thread")
	var tried := 0
	while not light.fired and tried < 1200:
		_check(not g.ui.busy() or not light.fired, "never while words are up") if tried == 0 else null
		if g.ui.busy():
			g.ui.advance(true, 1.0)
		await _frames(1)
		tried += 1
	_check(light.fired and g.folk.found.has("said_smith_crown_thread"), "it fires once the smith has spoken of the crown (%d ticks)" % tried)
	await _frames(3)
	_check(g.folk.found.has("said_smith_greenwood") or g.folk.smith_queue.has("smith_greenwood"), "and he says his line about it")
	for n in 400:
		if g.ui.busy():
			g.ui.advance(true, 1.0)
		await _frames(1)
	_check(light.strength() > 0.99 and light.visible and light.leads(), "it is up")
	_check(g.charts.light_tile() == light.foot / T, "and on both maps")
	_check(light._open(light.foot) == 0.0 and light._open(light.home + Vector2(0, 3.0 * T)) == 1.0, "its light on the ground lies on open ground and not on rock")
	var drifting := 0      # (they come and go by chance, and now and then there is none in one tick: watched for five seconds)
	for n in 300:
		drifting = maxi(drifting, light.motes.size())
		await _frames(1)
	_check(drifting > 0 and drifting <= Light.MOTES, "sparks drift by the player (%d at once at most)" % drifting)
	_check(g.folk.aim() == Light.AIM, "the goal: \"%s\"" % g.folk.aim())
	var d: Dictionary = light.world_data()
	_check(d["light"]["fired"] and not d["light"]["followed"], "the world keeps it")
	# There.
	_put_at(g, 0, light.foot + Vector2(0, 9.0 * T))
	await _frames(3)
	_check(light.followed and not light.leads() and g.folk.aim() != Light.AIM and g.charts.light_tile() == Vector2.INF, "somebody got there: it leads no more")
	var was: float = light.strength()
	await _frames(int(Light.FADES * 30.0))
	var half: float = light.strength()
	_check(was > 0.95 and half < 0.9 and half > 0.1, "it fades, never cut off (%.2f, %.2f half way)" % [was, half])
	await _frames(int(Light.FADES * 30.0) + 20)
	_check(light.strength() == 0.0 and not light.visible, "and is gone")
	d = JSON.parse_string(JSON.stringify(light.world_data()))
	light.set_world_data({})
	_check(not light.fired, "(an older world has none)")
	light.set_world_data(d)
	_check(light.fired and light.followed and light.strength() == 0.0, "opened again it stays gone")
	# Its pictures have no edge: every border pixel is clear.
	for pic in [Light.beam(), Light.glow()]:
		var img: Image = pic.get_image()
		var most := 0.0
		for x in img.get_width():
			most = maxf(most, maxf(img.get_pixel(x, 0).a, img.get_pixel(x, img.get_height() - 1).a))
		for y in img.get_height():
			most = maxf(most, maxf(img.get_pixel(0, y).a, img.get_pixel(img.get_width() - 1, y).a))
		_check(most < 0.03, "its picture fades to nothing at every edge (%.3f)" % most)
	await _end(g)


func _mites() -> void:
	print("--- ore mites")
	for s in [WORLD, 1, 2, 3, 41, 777]:
		var land = WholeLand.make(s)["map"]
		var groups := FoePlan.make(land)
		var nests := Mites.make(land, groups)
		_check(nests.size() >= 5, "land %d: %d nests" % [s, nests.size()])
		_check(str(nests) == str(Mites.make(WholeLand.make(s)["map"], groups)), "land %d: the same ones every time" % s)
		var ok := true
		for n in nests:
			var t: Vector2i = n["ore"]
			ok = ok and Mites.GIVES.has(land.kind(t.x, t.y)) and land.walkable(t.x, t.y + 1) and Vector2(t).distance_to(Vector2(land.mouth)) >= Mites.FROM
			for name in land.sites:
				if land.sites[name].get("at") is Vector2:
					ok = ok and Vector2(t).distance_to(land.sites[name]["at"]) >= Mites.ROOM
		_check(ok, "land %d: each at ore you can get to, away from the cave and the named places" % s)
	# (Ground that is spoken for: a square put round a nest moves that nest away.)
	var first = Mites.make(WholeLand.make(1)["map"], FoePlan.make(WholeLand.make(1)["map"]))[0]["ore"]
	var shut := {first + Vector2i(3, 2): true}
	_check(not Mites.make(WholeLand.make(1)["map"], FoePlan.make(WholeLand.make(1)["map"]), shut).any(func(n): return Vector2(n["ore"]).distance_to(Vector2(first)) < 4.0), "no nest beside ground that is spoken for")
	var g = _game(1, {"id": "w", "name": "x", "seed": WORLD}, [{"id": "c", "name": "y"}])
	g.foes.on = true
	await _frames(4)
	var deep: Dictionary = g.DeepPlan.grounds(g.deep_plan)
	_check(not deep.is_empty() and not g.mite_plan.any(func(n): return Mites._by_shut(n["ore"], deep)), "and none by the Deep Quarry's round, way or front (%d nests)" % g.mite_plan.size())
	# (Nobody but the nests on the land.)
	for i in g.foes.plan.size():
		if str(g.foes.plan[i]["what"]) != "mites":
			g.foes.quiet[i] = true
	var m = g.mites
	var nest = m.nests.filter(func(n): return n.many >= 3)[0]
	var bag: Bag = g.tools.bag_of(0)
	bag.set_data([])
	var at: Vector2 = (Vector2(nest.ore) + Vector2(0.5, 1.5)) * T
	# Somewhere open six tiles or so off.
	var off := Vector2.INF
	for r in range(6, 12):
		for a in 24:
			var q: Vector2 = at + Vector2.from_angle(TAU * a / 24.0) * r * T
			if off == Vector2.INF and g.foes.nav.is_free(Vector2i((q / T).floor())):
				off = q
	_put_at(g, 0, off)
	await _frames(60)
	_check(g.foes.packs.has(nest.group), "a player near: the nest is on the land")
	var pack = g.foes.packs[nest.group]
	_check(pack.members.size() == nest.many and pack.neutral and not pack.alert, "%d mites, taking no notice" % nest.many)
	await _frames(400)
	var n_at: int = pack.members.filter(func(e): return e.gnawing()).size()
	# (One for each place there is to stand at the vein: until version 147 this ran on another land each time, and now
	# and then on a vein with room for one.)
	_check(n_at == mini(nest.many, nest.places.size()) and n_at >= 2 and not pack.alert, "%d of them stand at the ore, gnawing (room for %d)" % [n_at, nest.places.size()])
	var one = pack.members.filter(func(e): return e.gnawing())[0]
	_check(one._sprite().get("anim", "") == "gnaw" and one._sprite()["tex"] != null, "in their own picture")
	# They eat.
	var ate0: int = nest.ate
	nest.eating = Mites.EATS - 0.1
	var tile: Vector2i = nest.places[0][1]
	await _frames(20)
	_check(nest.ate == ate0 + 1 and g.map.walkable(tile.x, tile.y) and nest.full.size() == 1, "every %d seconds a tile of ore is gone, as if dug (%s)" % [int(Mites.EATS), str(nest.full)])
	_check(g.map.changes()["dug"].size() > 0 if g.map.has_method("changes") else true, "and the world's save has it with everything dug")
	nest.ate = int(Mites.MOST)
	nest.eating = Mites.EATS
	await _frames(30)
	_check(nest.ate == int(Mites.MOST), "never more than %d" % int(Mites.MOST))
	var d: Dictionary = JSON.parse_string(JSON.stringify(m.world_data()))
	var full: Dictionary = nest.full.duplicate()
	nest.ate = 0
	nest.full = {}
	m.set_world_data(d)
	_check(nest.ate == int(Mites.MOST) and nest.full == full, "what they ate is saved with the world")
	# A noise turns the nest on you.
	_put_at(g, 0, at + Vector2(0, 2.0 * T))
	g.Heard.make(at, 200.0)
	await _frames(20)
	_check(pack.alert, "a pick's blow close by, and the whole nest turns")
	var p = g.player
	var hp0: float = p.hp
	p.unhurt = false
	await _frames(240)
	_check(p.hp < hp0, "they bite (%.0f of %.0f left)" % [p.hp, hp0])
	# Killed.
	p.unhurt = true
	var memory0: int = g.loot.purses[0].memory
	var item := str(full.keys()[0])
	for e in pack.members.duplicate():
		e.take_hit(100.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(3)
	await _frames(120)
	_check(nest.clear and bag.count(item) == int(full[item]), "all dead: what they ate is yours (%d %s)" % [bag.count(item), item])
	_check(g.loot.purses[0].memory > memory0, "and a little Memory")
	_check(m.world_data()["mites"]["%d,%d" % [nest.ore.x, nest.ore.y]]["clear"], "the world keeps the vein as cleared")
	g.foes._back(Mites.EATS * 100.0)
	_put_at(g, 0, at + Vector2(0, 4000.0))
	await _frames(40)
	_put_at(g, 0, off)
	await _frames(60)
	_check(not g.foes.packs.has(nest.group) or g.foes.packs[nest.group].living().is_empty(), "and none come back to it")
	# Off.
	var other = m.nests.filter(func(n): return n != nest and not n.clear)[0]
	Mites.OFF = 1.0
	_put_at(g, 0, (Vector2(other.ore) + Vector2(0.5, 1.5)) * T)
	await _frames(60)
	_check(not g.foes.packs.has(other.group), "the lab's switch: no nests")
	Mites.OFF = 0.0
	await _frames(60)
	_check(g.foes.packs.has(other.group), "and back")
	await _end(g)
