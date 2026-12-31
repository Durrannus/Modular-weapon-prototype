extends SceneTree
## The three test crafting stations by the cave mouth (version 86): the smelter, the workbench and the anvil. Darren's
## go, 29 November: "Let's add the animal drops and smelter etc". Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_stations.gd
##
## Their pictures and what they make (the new armour, tools and parts), where they stand on several lands (in a work
## yard by the cave mouth, on open ground, clear of the door, the chests, Pip's camp and everything else, the same
## every time), that the kit's scenery hares are gone and the cows and crows are not; then in a game: walking up and
## pressing E (or A) opens a station's screen, the keys and the pad move it and make, every recipe takes what it
## needs and gives what it makes, refuses without enough or without room, the smelter glows, and what was made is in
## the character's save.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const StationScreen := preload("res://scripts/ui/station_screen.gd")
const SwingForge := preload("res://scripts/ui/swing_forge.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Save := preload("res://scripts/save.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0
const SEEDS := [424242, 1, 7, 123456, 987654, 31337]
const LEAN := 465911             # a world with too little room in its yard for all three
const ROOT := "user://test_station_saves"

var fails := 0
var checks := 0


func _init() -> void:
	Near.ALL = 1.0      # (the lists whole: which recipes wait is in highlands_crafting.gd)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	_art()
	_rules_alone()
	_where()
	_further_out()
	await _in_game()
	await _screen()
	await _mid_fight()
	await _anvil_pages()
	await _saved()
	print("%s  the crafting stations: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The art ---------------------------------------------------------------------------------

func _art() -> void:
	_check(Painter.sheets.get("stations") != null and Painter.sheets.get("stations_marks") != null, "the stations' sheet and their marks' sheet are loaded (art/highlands/stations.png, stations_marks.png)")
	for kind in ["smelter", "smelter_lit", "workbench", "anvil"]:
		var info: Dictionary = Painter.things.get(kind, {})
		_check(not info.is_empty() and str(info.get("sheet", "")) == "stations", "%s: a kit thing on the stations' sheet" % kind)
		if info.is_empty():
			continue
		_check(info.has("solid") and info.has("shadow") and info.has("mark") and Painter.things.has(kind + "~"), "%s: it stops you, throws a shadow, sits in its mark in the ground (rule 26), and has its shaded twin" % kind)
		var img: Image = Painter.sheets["stations"]
		var r: Array = info["rect"]
		_check(int(r[0]) + int(r[2]) <= img.get_width() and int(r[1]) + int(r[3]) <= img.get_height() and not img.get_region(Rect2i(r[0], r[1], r[2], r[3])).is_invisible(), "%s: its picture is on the sheet" % kind)
	for piece in Armour.MADE:
		_check(Armour.has(piece) and ItemArt.icon(piece) != null and Armour.defence_of(piece) > 0 and Armour.slot_of(piece) in Armour.SLOTS, "%s: a piece of armour with its icon and its defence" % piece)
	_check(not ("tin_helm" in Armour.ORDER), "the made armour is not in the chests' dice (Armour.ORDER is as it was)")
	for make in ["tin", "copper"]:
		for tool in ["pickaxe", "axe"]:
			var book: Dictionary = Art.json("tools/tools_metal.json").get("sprites", {})
			_check(book.has("hand_%s_%s" % [make, tool]) and book.has("belt_%s_%s" % [make, tool]) and book.has("glyph_%s_%s" % [make, tool]), "a %s %s has its pictures in the hand, on the belt and on the hotbar" % [make, tool])
	_check(SwingBuild.STRINGS.has("gut_string") and Stations.part_icon("gut_string") != null and Art.json("swing/bow/bow.json").get("strings", {}).has("gut_string"), "the Gut String is a bow string, with its icon")
	# (Version 121, the 9 December plan: the workbench's grips are gone; each weapon's one crafted grip and one crafted
	# pommel-type part are made at the anvil, and the Heather-Wrapped Shaft is a found part.)
	_check(SwingBuild.SHAFTS.has("tin_shaft") and Stations.part_place("tin_shaft") == ["shaft", "staff"] and Stations.part_icon("tin_shaft") != null, "the Tin Plain Shaft is a staff shaft, with its icon")
	_check(Stations.part_place("tin_knob") == ["pommel", "sword"] and Stations.part_place("copper_weight") == ["counterweight", "hammer"] and Stations.part_place("bronze_cap") == ["cap", "staff"] and Stations.part_icon("tin_knob") != null and str(Stations.part_info("bronze_cap").get("name", "")) == "Bronze End Cap",
		"a knob, a plain weight and an end cap are weapon parts too, each named and with its icon")
	_check(SwingBuild.BASES.has("heather_shaft") and not SwingBuild.SHAFTS.has("heather_shaft") and Stations.recipe("heather_shaft").is_empty() and Stations.recipe("wrapped_grip").is_empty() and Stations.recipe("bound_haft").is_empty() and Stations.recipe("horn_bow_grip").is_empty(),
		"the workbench makes no grips any more (the Heather-Wrapped Shaft is found, the wrapped and bound ones are gone)")


## What each station makes: every recipe has what it needs, a name and a picture.
func _rules_alone() -> void:
	var n := 0
	for kind in Stations.KINDS:
		for r in Stations.RECIPES[kind]:
			n += 1
			var key := str(r["key"])
			var needs: Dictionary = Stations.needs_of(key)
			_check(not needs.is_empty(), "%s takes something" % key)
			for item in needs:
				_check(Bag.NAMES.has(str(item)) and int(needs[item]) > 0, "%s takes %s, a thing you carry" % [key, str(item)])
			match str(r["gives"]):
				"part":
					_check(Stations.part_place(str(r["id"])).size() == 2 and Stations.part_icon(str(r["id"])) != null, "%s is a weapon part with its icon" % key)
				"item":
					_check(Bag.NAMES.has(str(r["id"])) or Armour.has(str(r["id"])), "%s is a thing you carry" % key)
				"tool":
					_check(Tools.POWER.has(str(r["make"])) and float(Tools.POWER[str(r["make"])]) > float(Tools.POWER["basic"]), "%s is a better tool than the basic one" % key)
	_check(n == 47, "the three stations make 47 things between them besides the anvil's weapon parts (%d; bronze bars, a bronze pickaxe and axe since version 97; arrows to the anvil's pages since version 103; the workbench's five grips gone with version 121; the goat-hide rug since version 137; the hide pack and satchel sewn by Pip now; the Feathered Boots since 23 December; one bronze chest and legs since version 159; ten of iron and ten of steel since 31 December)" % n)
	_check(str(Stations.recipe("bronze_bar").get("learn", "")) == "bronze" and int(Stations.recipe("bronze_bar")["n"]) == 2 and Stations.needs_of("bronze_bar") == {"copper_ore": 3, "tin_ore": 1, "wood": 1},      # (base building: and a piece of wood, the smelter's fuel)
		"bronze bars wait for Pip's blueprint: two from 3 copper ore and 1 tin ore")
	_check(not Stations.recipe("bronze_pickaxe").has("learn") and Stations.needs_of("bronze_pickaxe") == {"bronze_bar": 2, "wood": 1}, "a bronze pickaxe takes 2 bronze bars and a wood, at the anvil")
	# Breaking armour down (version 97): half the bars it took, rounded down, at least one; scrap gives a tin bar.
	var halves := {"tin_helm": ["tin_bar", 1], "tin_mail": ["tin_bar", 2], "tin_boots": ["tin_bar", 1], "copper_helm": ["copper_bar", 1], "copper_mail": ["copper_bar", 2],
		"copper_boots": ["copper_bar", 1], "bronze_guard_helm": ["bronze_bar", 2], "bronze_cuirass": ["bronze_bar", 3], "bronze_legplates": ["bronze_bar", 2], "scrap_helm": ["tin_bar", 1], "scrap_jerkin": ["tin_bar", 1], "scrap_boots": ["tin_bar", 1]}
	for id in halves:
		_check(Stations.bars_of(id) == halves[id] and str(Stations.recipe("break:" + id).get("gives", "")) == "bars" and Stations.needs_of("break:" + id) == {id: 1},
			"%s breaks down into %d %s" % [Armour.name_of(id), int(halves[id][1]), str(halves[id][0])])
	_check(float(Tools.POWER["copper"]) > float(Tools.POWER["tin"]) and float(Tools.POWER["bronze"]) > float(Tools.POWER["copper"]), "a copper tool is better than a tin one, and bronze better still")


# --- Where they stand ------------------------------------------------------------------------

## The land as the Highlands makes it, up to the stations.
func _made(seed_value: int) -> Dictionary:
	var map: LandMap = WholeLand.make(seed_value)["map"]
	var groups := FoePlan.make(map)
	var chests := LootPlan.make(map, groups)
	var folk := FolkPlan.make(map, groups, chests)
	var crown := CrownPlan.make(map)
	CrownPlan.stamp(map, crown)
	if crown.get("ok", false):
		chests.append_array(crown["chests"])
	var tiles: Array = []
	for c in chests:
		if c.get("tile") is Vector2i:
			tiles.append(c["tile"])
	Snow.stamp(map, tiles)
	var cows := 0
	var crows := 0
	var hares := 0
	for t in map.things:
		cows += 1 if str(t["n"]) == "cow" else 0
		crows += 1 if str(t["n"]) == "crow" else 0
		hares += 1 if str(t["n"]) == "hare" else 0
	Highlands.strip_scenery_hares(map)
	var keep: Array = tiles.duplicate()
	keep.append(folk["pip"]["tile"])
	return {"map": map, "chests": tiles, "pip": folk["pip"]["tile"], "cows": cows, "crows": crows, "hares": hares, "spots": Stations.stamp(map, keep)}


func _where() -> void:
	var hares_were := 0
	for seed_value in SEEDS:
		var got := _made(seed_value)
		var map: LandMap = got["map"]
		var spots: Array = got["spots"]
		hares_were += int(got["hares"])
		var left := {"hare": 0, "cow": 0, "crow": 0}
		for t in map.things:
			if left.has(str(t["n"])):
				left[str(t["n"])] += 1
		var hidden := 0
		for v in map.veils:
			for t in (v["things"] as Array) + (v["animals"] as Array):
				hidden += 1 if str(t.get("n", t.get("kind", ""))) == "hare" else 0
		var in_list := 0
		for a in map.animals:
			in_list += 1 if str(a["kind"]) == "hare" else 0
		_check(left["hare"] == 0 and hidden == 0 and in_list == 0, "%d: no scenery hare is left on the land, in its hidden rooms or in its list of animals" % seed_value)
		_check(left["cow"] == int(got["cows"]) and left["crow"] == int(got["crows"]), "%d: the cows and crows are all still there (%d cows, %d crows)" % [seed_value, left["cow"], left["crow"]])
		_check(spots.size() == 3, "%d: all three stations stand on the land (%d)" % [seed_value, spots.size()])
		var tiles: Array = []
		for s in spots:
			var t: Vector2i = s["tile"]
			var kind := str(s["kind"])
			tiles.append(t)
			_check(map.things.has(s["thing"]) and str(s["thing"]["n"]) == kind, "%d: the %s is a thing of the land" % [seed_value, kind])
			_check(Vector2(t - map.mouth).length() <= 10.0, "%d: the %s is in the yard by the cave mouth (%s tiles off)" % [seed_value, kind, str(t - map.mouth)])
			_check(map.walkable(t.x, t.y) and map.walkable(t.x, t.y - 1) and map.walkable(t.x, t.y + 1), "%d: the %s stands on open ground with room to stand by it" % [seed_value, kind])
			_check(not (absi(t.x - map.mouth.x) <= 2 and t.y - map.mouth.y <= 5), "%d: the %s is not in front of the cave's door" % [seed_value, kind])
			for c in got["chests"]:
				_check(Vector2(t - (c as Vector2i)).length() >= Stations.KEEP, "%d: the %s is clear of the chest at %s" % [seed_value, kind, str(c)])
			_check(Vector2(t - (got["pip"] as Vector2i)).length() >= Stations.KEEP, "%d: the %s is clear of Pip's camp" % [seed_value, kind])
			_check(_reach(map, Vector2i(floori(map.spawn.x), floori(map.spawn.y)), t + Vector2i(0, 1)), "%d: the %s can be walked to from where the squad comes out" % [seed_value, kind])
			var foot: Vector2 = s["foot"]
			var crowd := 0
			for o in map.things:
				if o == s["thing"] or str(o["n"]) in Stations.KINDS:
					continue
				if foot.distance_to(Vector2(float(o["x"]), float(o["y"]))) < Stations.CLEAR:
					crowd += 1
			_check(crowd == 0, "%d: nothing else stands right by the %s (%d)" % [seed_value, kind, crowd])
		for a in tiles.size():
			for b in range(a + 1, tiles.size()):
				_check(Vector2(tiles[a] - tiles[b]).length() >= float(Stations.APART), "%d: two stations are apart" % seed_value)
		var again := _made(seed_value)
		var same := (again["spots"] as Array).size() == spots.size()
		for k in mini(spots.size(), (again["spots"] as Array).size()):
			same = same and again["spots"][k]["tile"] == spots[k]["tile"]
		_check(same, "%d: they stand in the same places every time the land is opened" % seed_value)
	_check(hares_were > 0, "(there were scenery hares on these lands to take off: %d)" % hares_were)


## World 465911 (the test bot, 18 December) had a smelter and a workbench and no anvil: two crows sat by the last open
## ground its yard had. A new world like it has all three (version 147); a world begun before then keeps its two.
func _further_out() -> void:
	var got := {}
	var lay := 0
	for how in ["new", "older", "since", "again"]:
		var g = Highlands.new()
		g.inputs = [PlayerInput.make("script")]
		g.world_seed = LEAN
		if how == "older":
			g.world_save = {"seed": LEAN, "land": WorldGen.GEN}
		elif how == "since":                 # (from between versions 147 and 167: that same land, and the third is made)
			g.world_save = {"seed": LEAN, "land": WorldGen.GEN, "stations": Stations.RULE}
		elif how == "again":
			g.world_save = {"seed": LEAN, "land": WorldGen.GEN, "stations": Stations.RULE, "form": WorldGen.NEWEST, "lay": lay}
		g.begin()
		g.lay_land()
		if how == "new":
			lay = g.map_lay
		var at := {}
		for s in g.station_spots:
			at[str(s["kind"])] = s["tile"]
		got[how] = at
		if how == "new":
			var map: LandMap = g.map
			_check(at.size() == 3, "%d: a new world has all three stations (%s)" % [LEAN, str(at.keys())])
			if at.has("anvil"):
				var t: Vector2i = at["anvil"]
				var info: Dictionary = Painter.things["anvil"]
				var foot := Vector2(t.x * LandMap.TILE_PX + 8, t.y * LandMap.TILE_PX + 13)
				_check(Vector2(t - map.mouth).length() <= float(Stations.FAR), "its anvil is not far off (%s tiles from the mouth)" % str(t - map.mouth))
				_check(_reach(map, Vector2i(map.spawn.floor()), t + Vector2i.DOWN), "and can be walked to")
				_check(not (absi(t.x - map.mouth.x) <= 2 and t.y - map.mouth.y <= 5), "it is not in front of the cave's door")
				var near: Array = map.things.filter(func(o): return not (str(o["n"]) in Stations.KINDS) and foot.distance_to(Vector2(float(o["x"]), float(o["y"]))) < Stations.CLEAR + float(info["solid"][0]) * 0.5)
				_check(near.is_empty(), "nothing stands right by it (%s)" % str(near.map(func(o): return o["n"])))
				_check(g.chest_plan.all(func(c): return not (c.get("tile") is Vector2i) or Vector2(c["tile"] - t).length() >= Stations.KEEP), "and no chest")
		g.free()
	_check((got["older"] as Dictionary).size() == 2 and not got["older"].has("anvil"), "a world begun before version 147 keeps the two it had (%s)" % str(got["older"]))
	var same := true
	for kind in got["older"]:
		same = same and got["older"][kind] == got["since"].get(kind)
	_check(same and (got["since"] as Dictionary).size() == 3, "and those stand where the three of a later world on that land do")
	_check(got["again"] == got["new"], "a new world opened again has its three where they were")


## Can `to` be walked to from `from`, round the rock, near the cave mouth?
func _reach(map: LandMap, from: Vector2i, to: Vector2i) -> bool:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_front()
		if t == to:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if seen.has(n) or absi(n.x - from.x) > 30 or absi(n.y - from.y) > 30 or not map.walkable(n.x, n.y):
				continue
			seen[n] = true
			todo.append(n)
	return false


# --- In a game -------------------------------------------------------------------------------

func _game(seed_value: int, characters: Array = [], world := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.characters = characters
	g.world_save = world
	g.world_seed = seed_value
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	if g.stations != null and g.stations.screen.is_open:
		g.stations.screen.close()
	paused = false
	g.queue_free()
	await _frames(3)


func _press(p, field: String) -> void:
	await physics_frame
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


func _put(g, at: Vector2) -> void:
	g.player.global_position = at
	g.player.reset_physics_interpolation()
	g.rig.snap()


## Where a player stands to use a station: just in front of it.
func _front(s: Dictionary) -> Vector2:
	return (s["foot"] as Vector2) * Art.PIXEL + Vector2(0, 22)


func _give(bag, what: Dictionary) -> void:
	for item in what:
		bag.add(str(item), int(what[item]))


func _in_game() -> void:
	var g = _game(424242)
	await _frames(4)
	var st = g.stations
	_check(st != null and st.spots.size() == 3, "the Highlands has its three stations")
	if st == null or st.spots.size() < 3:
		await _leave(g)
		return
	var prompts := 0
	for it in g.interactables:
		if str(it.get("text", "")).begins_with("Use the ") and str(it["text"]) != "Use the forge":      # (that is the door by the cave)
			prompts += 1
	_check(prompts == 3, "each can be used where you stand beside it (%d)" % prompts)
	g.owned[0] = []                         # (a character from the cave: it has found no parts yet)
	var bag = g.tools.bag_of(0)
	# The smelter.
	var smelter: Dictionary = st.spot_of("smelter")
	_put(g, _front(smelter))
	await _frames(30)
	_check(g.land.sprite_of(smelter["thing"]) != null, "the smelter is stood on the land")
	await _press(g.player, "interact_pressed")
	_check(st.screen.is_open and st.screen.kind == "smelter" and g.get_tree().paused, "pressing E beside the smelter opens its screen, and the game stands still")
	_check(g._covered(), "and no prompt shows under it")
	_check(st.why_not(0, "tin_bar").begins_with("You need 2 tin ore"), "with no ore, a bar cannot be made: \"%s\"" % st.why_not(0, "tin_bar"))
	bag.add("tin_ore", 5)
	bag.add("copper_ore", 2)
	bag.add("wood", 3)                      # (base building: the smelter burns a piece of wood for each bar)
	_check(st.make(0, "tin_bar") == "" and st.make(0, "tin_bar") == "" and bag.count("tin_ore") == 1 and bag.count("tin_bar") == 2, "two tin bars from four tin ore")
	_check(st.make(0, "tin_bar") != "" and bag.count("tin_ore") == 1 and bag.count("tin_bar") == 2, "and not a third from one")
	_check(st.make(0, "copper_bar") == "" and bag.count("copper_bar") == 1 and bag.count("copper_ore") == 0, "a copper bar from two copper ore")
	st.screen.close()
	await _frames(2)
	_check(not g.get_tree().paused, "leaving lets the game go on")
	_check(st.working(), "the smelter glows after a bar")
	var sprite: Sprite2D = g.land.sprite_of(smelter["thing"])
	_check(sprite != null and str(sprite.get_meta("shown", "")) == "smelter_lit", "its picture is the lit one")
	await _frames(int(Stations.LIT * 60.0) + 20)
	_check(not st.working() and sprite != null and str(sprite.get_meta("shown", "")) == "smelter", "and goes out after %s seconds" % str(Stations.LIT))
	# The anvil: armour, again and again; tools, only when better.
	bag.add("tin_bar", 20)
	bag.add("copper_bar", 20)
	bag.add("wood", 10)
	var tin0: int = bag.count("tin_bar")
	_check(st.make(0, "tin_helm") == "" and st.make(0, "tin_helm") == "" and bag.count("tin_helm") == 2 and bag.count("tin_bar") == tin0 - 6, "two tin helms (3 bars each); armour can be made again")
	_check(st.make(0, "copper_mail") == "" and bag.count("copper_mail") == 1, "copper mail")
	_check(g.gear.put_on(0, "copper_mail") and g.gear.defence(0) == Armour.defence_of("copper_mail"), "it can be worn, and guards as much as it says (%d)" % g.gear.defence(0))
	_check(g.tools.make_of(0, "pickaxe") == "basic", "(the pickaxe is the basic one)")
	_check(st.make(0, "copper_pickaxe") == "" and g.tools.make_of(0, "pickaxe") == "copper" and g.tools.tool_name(0, "pickaxe") == "Copper pickaxe", "the anvil makes a copper pickaxe: it takes the basic one's place")
	var bars: int = bag.count("tin_bar")
	_check(st.why_not(0, "tin_pickaxe") == "You have a better one already." and st.make(0, "tin_pickaxe") != "" and bag.count("tin_bar") == bars, "a tin pickaxe is worse than a copper one: it is not made, and nothing is taken")
	_check(st.make(0, "tin_axe") == "" and g.tools.make_of(0, "axe") == "tin" and st.make(0, "copper_axe") == "" and g.tools.make_of(0, "axe") == "copper", "a tin axe, then a copper one over it")
	_check(st.has_it(0, "tin_axe") and st.has_it(0, "copper_axe"), "and then neither axe can be made")
	# Bronze (version 97): the smelter mixes it only once Pip's blueprint is bought.
	bag.add("copper_ore", 6)
	bag.add("tin_ore", 2)
	_check(st.locked(0, "bronze_bar") and st.why_not(0, "bronze_bar") == Stations.BLUEPRINTS["bronze"] and st.make(0, "bronze_bar") != "" and bag.count("copper_ore") >= 6,
		"without the blueprint the smelter does not mix bronze: \"%s\"" % st.why_not(0, "bronze_bar"))
	_check(g.loot.learn(0, "bronze") and not st.locked(0, "bronze_bar") and not g.loot.learn(0, "bronze"), "(the blueprint is bought: the character knows bronze)")
	var cu: int = bag.count("copper_ore")
	var sn: int = bag.count("tin_ore")
	_check(st.make(0, "bronze_bar") == "" and bag.count("bronze_bar") == 2 and bag.count("copper_ore") == cu - 3 and bag.count("tin_ore") == sn - 1, "then it mixes two bronze bars from 3 copper ore and 1 tin ore")
	_check(st.make(0, "bronze_bar") == "" and bag.count("bronze_bar") == 4, "(and two more)")
	_check(st.make(0, "bronze_pickaxe") == "" and g.tools.make_of(0, "pickaxe") == "bronze" and g.tools.tool_name(0, "pickaxe") == "Bronze pickaxe" and bag.count("bronze_bar") == 2,
		"the anvil makes a bronze pickaxe over the copper one")
	_check(g.tools.boxes.has("belt_bronze_pickaxe") and g.tools.boxes.has("hand_bronze_axe") and g.tools._tex(g.tools.boxes["belt_bronze_pickaxe"]) == g.tools.bronze_sheet and g.tools.bronze_sheet != null,
		"the bronze tools have their pictures (Claude's stand-ins)")
	_check(g.tools._pic(g.tools.hands[0], "belt", "pickaxe") == "belt_bronze_pickaxe", "and the bar draws the bronze one")
	# Breaking armour down (version 97): the rows are the pieces in the inventory, not the worn one.
	var anvil_keys: Array = st.keys_for("anvil", 0)
	var its_own: int = Stations.RECIPES["anvil"].filter(func(r): return str(r.get("shown", "")) != "learned" and int(r.get("step", 1)) == 1).size()      # (the watering can is shown once the woodcutter has taught it)
	_check("break:tin_helm" in anvil_keys and not "break:copper_mail" in anvil_keys and not "watering_can" in anvil_keys and anvil_keys.size() == its_own + 1,
		"the anvil has a row to break down each kind of armour you carry (the tin helms), not the copper mail you wear (%s)" % str(anvil_keys.slice(its_own)))
	_check(st.why_not(0, "break:copper_mail") == "Not in your inventory. Take a worn one off first.", "a worn piece must be taken off first")
	var tb: int = bag.count("tin_bar")
	_check(st.make(0, "break:tin_helm") == "" and bag.count("tin_helm") == 1 and bag.count("tin_bar") == tb + 1, "a tin helm breaks down into 1 tin bar (it took 3)")
	g.gear.take_off(0, "body")
	tb = bag.count("copper_bar")
	_check(st.make(0, "break:copper_mail") == "" and bag.count("copper_mail") == 0 and bag.count("copper_bar") == tb + 2, "taken off, the copper breastplate breaks down into 2 copper bars (it took 5)")
	bag.add("scrap_jerkin", 1)
	tb = bag.count("tin_bar")
	_check(st.make(0, "break:scrap_jerkin") == "" and bag.count("scrap_jerkin") == 0 and bag.count("tin_bar") == tb + int(Stations.SCRAP_BARS), "goblin scrap breaks down into a tin bar")
	_check(st.name_of("break:tin_helm") == "Break down: tin helm" and st.text_of("break:tin_helm").contains("1 tin bar"), "(its row and words: \"%s\")" % st.text_of("break:tin_helm"))
	# The workbench: parts once; the pack and the satchel once.
	_give(bag, {"hide_small": 20, "hide_large": 6, "gut": 10, "goat_horn": 4, "feather": 6, "heather": 6, "wood": 10})
	# (Version 121: the workbench makes one part, the bow's gut string. A new character's tin bow has one already;
	# this one, as if from the cave, has no parts yet.)
	_check("gut_string" in SwingBuild.kit_owned(SwingBuild.TIN_KIT) and not ("gut_string" in g.owned[0]), "(a new character's bow has its gut string already; this one has none)")
	for key in ["gut_string"]:
		var id := str(Stations.recipe(key)["id"])
		_check(st.why_not(0, key) == "" and st.make(0, key) == "" and id in g.owned[0], "the workbench makes the %s: it is yours at the forge" % st.name_of(key))
		_check(st.why_not(0, key) == "You have it already." and st.make(0, key) != "", "(once)")
	_check(bag.count("goat_horn") == 4 and bag.count("gut") == 8 and bag.count("heather") == 6 and bag.count("feather") == 6, "and it took its two gut and nothing else (feathers are the anvil's arrows' now)")
	_check(int(bag.pack) == 0 and bag.cap() == Bag.SLOTS, "(no backpack yet: %d slots)" % bag.cap())
	_check(Stations.recipe("hide_pack").is_empty() and Stations.recipe("hide_satchel").is_empty(), "(the Hide Pack and the Hide Satchel are Pip's to sew now: highlands_getabout)")
	# A test character (every part is theirs already).
	g.owned[0] = null
	_check(st.has_it(0, "gut_string") and st.why_not(0, "gut_string") == "This character can use every part already.", "a test character can use every part already, and is told so")
	g.owned[0] = []
	# No room.
	while bag.room("stone") > 0:
		bag.add("stone", 99)
	var helms: int = bag.count("tin_helm")
	_check(bag.room("tin_helm") == 0 and st.why_not(0, "tin_helm") == "There is no room in your inventory." and st.make(0, "tin_helm") != "" and bag.count("tin_helm") == helms, "with no room in the inventory, armour is not made: \"%s\"" % st.why_not(0, "tin_helm"))
	await _leave(g)


## A group of `kind` standing `tiles` off the player, put on the land by hand as night.gd puts its hunting packs.
func _group(g, key: int, kind: String, tiles: float, n := 1) -> Pack:
	var pack := Pack.new()
	pack.id = key
	pack.plan = {"what": "test", "members": [], "home": g.player.global_position / 32.0, "r": 3.0}
	pack.nav = g.foes.nav
	pack.home = g.player.global_position
	pack.reach = 2000.0
	g.foes.packs[key] = pack
	for k in n:
		var e = Make.make(kind, false)
		e.pack = pack
		e.nav = g.foes.nav
		e.position = g.player.global_position + Vector2(tiles * 32.0, float(k) * 20.0)
		e.home = e.position
		g.foes.world.add_child(e)
		pack.members.append(e)
	return pack


func _rid(g, key: int) -> void:
	var pack: Pack = g.foes.packs.get(key, null)
	if pack == null:
		return
	for e in pack.members:
		if is_instance_valid(e):
			e.queue_free()
	g.foes.packs.erase(key)


func _y_prompt(g) -> bool:
	return g.ui.prompts.any(func(pr): return str(pr.get("button", "a")) == "y")


## Version 138 (Darren's list: A must not open a chest or the forge when it is a dodge mid-fight; how is Claude's):
## on a controller, with enemies after you close by, A only dodges, Y still uses and the prompt shows Y. And the
## press that puts a card away uses nothing (the arrival card's A also opened the forge).
func _mid_fight() -> void:
	var g = _game(424242)
	await _frames(4)
	var st = g.stations
	var sc = st.screen
	var p = g.player
	var anvil: Dictionary = st.spot_of("anvil")
	_put(g, _front(anvil))
	p.input.using_pad = true
	await _frames(6)
	_check(p.interact_ready and p.use_on_dodge and not g.fight_near(0) and not g.ui.prompts.is_empty() and not _y_prompt(g), "by the anvil with nothing about: A uses, and the prompt shows A")
	# A flock of something timid running off is not a fight.
	var birds := _group(g, -901, "capercaillie", 6.0, 2)
	birds.wake()
	await _frames(3)
	_check(birds.alert and not birds.hunting() and not g.fight_near(0) and p.use_on_dodge, "a startled flock running off is not a fight")
	_rid(g, -901)
	# Hounds that have not noticed you, and hounds after you but far off: A still uses.
	var hounds := _group(g, -902, "hound", 10.0)
	await _frames(3)
	_check(not hounds.alert and not g.fight_near(0) and p.use_on_dodge, "hounds near by that have not noticed you: A still uses")
	_rid(g, -902)
	hounds = _group(g, -903, "hound", Highlands.USE_FIGHT + 8.0)
	hounds.wake()
	await _frames(3)
	_check(hounds.hunting() and not g.fight_near(0) and p.use_on_dodge, "hounds after you %d tiles off: A still uses" % int(Highlands.USE_FIGHT + 8.0))
	_rid(g, -903)
	# After you and close: A is the dodge and nothing else.
	_put(g, _front(anvil))
	await _frames(3)
	hounds = _group(g, -904, "hound", 10.0)
	hounds.wake()
	await _frames(3)
	_check(g.fight_near(0) and p.interact_ready and not p.use_on_dodge, "hounds after you within %d tiles: A no longer uses what is in reach" % int(Highlands.USE_FIGHT))
	_check(_y_prompt(g), "and the prompt shows Y")
	var charges: int = p.dodge_charges
	await _press(p, "dash_pressed")
	_check(not sc.is_open, "A beside the anvil mid-fight does not open it")
	_check(p.dodge_charges == charges - 1 and p.dodge_timer > 0.0, "it dodges (%d dodges left of %d)" % [p.dodge_charges, charges])
	await _frames(30)
	_put(g, _front(anvil))
	await _frames(3)
	p.input.using_pad = true
	_check(g.fight_near(0) and _y_prompt(g), "(still mid-fight, back by the anvil)")
	await _press(p, "interact_pressed")
	_check(sc.is_open and sc.kind == "anvil", "Y still opens it mid-fight")
	sc.close()
	paused = false
	await _frames(4)
	# The keyboard is as it was: Space dodges, E uses (the prompt shows the key).
	p.input.using_pad = false
	_put(g, _front(anvil))
	await _frames(3)
	_check(not _y_prompt(g), "on the keyboard the prompt is as it was")
	p.input.using_pad = true
	# The fight over, A uses again.
	_rid(g, -904)
	_put(g, _front(anvil))
	await _frames(6)
	_check(not g.fight_near(0) and p.use_on_dodge and not _y_prompt(g), "with the hounds gone the prompt shows A again")
	await _press(p, "dash_pressed")
	_check(sc.is_open, "and A opens the anvil")
	sc.close()
	paused = false
	await _frames(4)
	# A card put away beside the anvil: that press only puts it away.
	_put(g, _front(anvil))
	g.ui.card("A card", "Some words.")
	await _frames(30)
	_check(g.ui.busy(), "(a card is up)")
	await _press(p, "dash_pressed")
	_check(not g.ui.busy() and not sc.is_open, "A puts the card away and opens nothing")
	await _frames(4)
	_check(not sc.is_open, "nor a moment later")
	await _press(p, "dash_pressed")
	_check(sc.is_open, "the next A opens the anvil")
	sc.close()
	paused = false
	await _frames(4)
	p.input.using_pad = false
	g.ui.card("A card", "Some words.")
	await _frames(30)
	await _press(p, "interact_pressed")
	_check(not g.ui.busy() and not sc.is_open, "the same on the keyboard: E puts the card away and opens nothing")
	await _leave(g)


## The screen itself: the keys and the pad move it, make, and leave.
func _screen() -> void:
	var g = _game(424242)
	await _frames(4)
	var st = g.stations
	var sc = st.screen
	g.owned[0] = []
	var bag = g.tools.bag_of(0)
	bag.add("tin_ore", 4)
	var anvil: Dictionary = st.spot_of("anvil")
	_put(g, _front(anvil))
	await _frames(6)
	g.player.input.using_pad = true
	await _press(g.player, "dash_pressed")
	_check(sc.is_open and sc.kind == "anvil", "A on a controller opens the anvil beside you")
	# (Version 160: its list is a board of paper slips, five to a row and three rows at a time, and there is no way-out row.)
	_check(sc.keys().size() == 28 and sc.rows().size() == 28, "a slip for each of its twenty-eight things, fourteen of them bronze and iron armour (%d)" % sc.rows().size())
	await _frames(2)
	var seen: Rect2 = sc.board_rect()
	_check(sc.lines_shown() == 3 and sc.rects.size() == 15 and seen.end.y + 4.0 <= StationScreen.FOOT.y and seen.end.x + 8.0 <= StationScreen.TAG.position.x, "three rows of five on its board, clear of the buttons and of the card (%s)" % str(seen))
	var inside := true
	for got in sc.rects:
		inside = inside and seen.grow(-4.0).encloses(got[0])
	_check(inside, "every slip lies on the board")
	await _frames(12)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	pad.pressed = true
	sc._input(pad)
	_check(sc.row == 25, "the d-pad moves the cursor (up from the top goes round to the last row)")
	await _frames(2)
	_check(sc.top == sc.lines_all() - 3 and sc.top > 0 and seen.encloses(sc.slip_rect(sc.row)), "and the board scrolls down to it (top row %d of %d)" % [sc.top, sc.lines_all()])
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	sc._input(pad)
	await _frames(2)
	_check(sc.row == 0 and sc.top == 0, "and down from there back round to the top")
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	pad.pressed = true
	sc._input(pad)
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	sc._input(pad)
	_check(sc.row == 6, "right goes along the row, down keeps to its column")
	# The slips you can see, and the card beside them: every word in its place, whatever is picked.
	var fits := true
	for k in sc.keys().size():
		var key_k := str(sc.keys()[k])
		var bare: Dictionary = sc.card_of(key_k)
		bare["about"] = []
		var takes: Dictionary = st.needs_of(key_k)
		var told: int = Plain.lines(sc._made_words(key_k), "text", StationScreen.TAG.size.x - 24.0).size() + Plain.lines("From the chest: %s." % sc.list_words(takes), "text", StationScreen.TAG.size.x - 24.0).size()
		fits = fits and sc.fits(key_k, Plain.lines(str(st.why_not(0, key_k)), "text", StationScreen.TAG.size.x - 24.0).size()) and sc.fits(key_k, told, takes.size(), bare)
		fits = fits and sc.card_length(key_k) <= StationScreen.TAG_MOST
		if sc.card_length(key_k) > StationScreen.TAG_MOST:
			print("      too long for the card: ", key_k, " ", sc.card_length(key_k))
	_check(fits and StationScreen.TAG.position.y + sc.tag_height() <= StationScreen.FOOT.y, "what each says fits its card")
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.pressed = true
	sc._input(pad)
	_check(not sc.is_open, "B leaves")
	await _frames(4)
	# With armour in the inventory the anvil's first page is longer still (version 97).
	for id in ["tin_helm", "copper_mail", "scrap_helm", "tin_boots"]:
		bag.add(id, 1)
	st.open(0, "anvil")
	var many: int = sc.rows().size()
	_check(many == 32 and str(sc.keys()[28]).begins_with(Stations.BREAK) and str(sc.rows()[28]) == Armour.name_of(str(sc.keys()[28]).trim_prefix(Stations.BREAK)), "four kinds of armour carried: four slips more to break them down (%d)" % many)
	# (What you carry is said without naming a bag: "satchel" is the accessories' own word, version 165.)
	_check(sc.carried_words("tin_pick", 3) == "You carry 3" and sc.carried_words(Stations.BREAK + "tin_helm", 1) == "You carry 1 tin bar" and sc.carried_words(Stations.BREAK + "tin_helm", 4) == "You carry 4 tin bars", "how many you carry, in plain words (\"%s\")" % sc.carried_words(Stations.BREAK + "tin_helm", 4))
	sc.step(0, -1)
	sc.root.queue_redraw()
	await _frames(2)
	_check(sc.row == 30 and sc.top == sc.lines_all() - 3, "up from the top goes to the last row, and the board scrolls down to it (top row %d)" % sc.top)
	sc.step(0, 1)
	await _frames(2)
	_check(sc.row == 0 and sc.top == 0, "and back round to the top")
	sc.close()
	for id in ["tin_helm", "copper_mail", "scrap_helm", "tin_boots"]:
		bag.take(id, 1)
	await _frames(4)
	# The smelter, by the keyboard.
	g.player.input.using_pad = false
	var smelter: Dictionary = st.spot_of("smelter")
	_put(g, _front(smelter))
	await _frames(6)
	await _press(g.player, "interact_pressed")
	_check(sc.is_open and sc.kind == "smelter", "E opens the smelter beside you")
	await _frames(12)
	bag.add("wood", 1 - bag.count("wood"))  # (base building: a piece of wood for the smelter's fire)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	sc._input(key)
	_check(bag.count("tin_bar") == 1 and bag.count("tin_ore") == 2 and sc.note.begins_with("Made a tin bar"), "Enter makes the one under the cursor: \"%s\"" % sc.note)
	key = InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	sc._input(key)
	_check(sc.row == 1, "D moves along")
	key = InputEventKey.new()
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	sc._input(key)
	_check(bag.count("copper_bar") == 0 and sc.note.begins_with("You need 2 copper ore"), "without the ore it says so: \"%s\"" % sc.note)
	# With two players, the other one's controls do nothing there.
	var other := InputEventJoypadButton.new()
	other.device = 3
	_check(sc._mine(other), "(one player has every device)")
	await _frames(2)
	sc.root.queue_redraw()
	key = InputEventKey.new()
	key.physical_keycode = KEY_BACKSPACE
	key.pressed = true
	sc._input(key)
	_check(not sc.is_open and not g.get_tree().paused, "Backspace leaves")
	await _leave(g)


## A part's numbers on its card (version 166; Darren, 26 December: "smith crafting doest tell you the stats of a part"): the
## forge's own, of your weapon with it on, and what each changes against the part it takes the place of.
func _part_numbers(g) -> void:
	var sc = g.stations.screen
	sc.who = 0
	var said := func(key: String) -> Dictionary:
		var out := {}
		for row in sc.numbers_of(key)["rows"]:
			out[str(row[0]).to_lower()] = row
		return out
	var build = g.builds[0]
	var kind: String = build.weapon()
	_check(kind == "sword", "(they carry a sword)")
	var b := SwingBuild.new()
	b.set_data(build.get_data())
	var now: float = SwingForge.stat_values(b.compute())["damage"]
	SwingForge._fit_part(b, "bronze_sabre")
	var then: float = SwingForge.stat_values(b.compute())["damage"]
	var blade: Dictionary = said.call("bronze_sabre")
	_check(blade.has("damage") and str(blade["damage"][1]).contains(SwingForge.stat_text("damage", then).get_slice(" ", 1)) and str(blade["damage"][2]) == SwingForge.delta_text("damage", then - now) and bool(blade["damage"][3]) == (then > now),
		"a bronze sabre's card gives the damage your sword would have, and how much more that is: %s" % str(blade.get("damage")))
	var words: String = sc.against_words(sc.numbers_of("bronze_sabre"))
	_check(words == "Against your %s." % SwingBuild.part_entry(build.blade)["name"], "and against what (\"%s\")" % words)
	_check(sc.against_words({"same": true, "old": false, "rows": []}) == "It is on your weapon now.", "the part on it already says so")
	var dumb := []
	for w in SwingBuild.WEAPON_ORDER:
		for key in g.stations.keys_for("anvil", 0, w):
			var n: Dictionary = sc.numbers_of(str(key))
			if (n.get("rows", []) as Array).is_empty():
				dumb.append(key)
	_check(dumb.is_empty(), "every part the anvil makes has numbers, for whichever weapon (none for %s)" % str(dumb))



# --- The anvil's weapon parts (version 103) ---------------------------------------------------
func _anvil_pages() -> void:
	var pages: Array = Stations.PAGES["anvil"]
	_check(pages == ["", "sword", "bow", "arrows", "hammer", "staff", "crystals"], "the anvil has seven pages: armour and tools, then swords, bows, arrows, hammers, staffs and crystals")
	# (Version 121: each weapon's three middle types and its one grip and one pommel-type part, less the bow's string,
	# in four metals; plain arrows and point crystals only.)
	var sizes := {"sword": 25, "bow": 20, "arrows": 5, "hammer": 25, "staff": 25, "crystals": 5}
	for page in sizes:
		var keys: Array = Stations.made_keys(page)
		_check(keys.size() == sizes[page], "the %s page makes %d things: what the anvil makes of it in tin, copper, bronze, iron and steel (%d)" % [page, sizes[page], keys.size()])
		var bad: Array = []
		for k in keys:
			var r: Dictionary = Stations.recipe(k)
			var info: Dictionary = Stations.part_info(k)
			var metal := str(info.get("metal", ""))
			if info.is_empty() or Stations.part_icon(k) == null or str(r.get("metal", "")) != metal \
					or not Stations.needs_of(k).has(metal + "_bar") or str(SwingBuild.part_entry(k).get("metal", "")) != metal or Stations.part_place(k).is_empty() \
					or (str(r.get("learn", "")) == "bronze") != (metal == "bronze") or Stations._station_of(k) != "anvil":
				bad.append(k)
		_check(bad.is_empty(), "each is a weapon part with its tray picture, made of its metal's bars, bronze only with Pip's blueprint %s" % str(bad))
	_check(Stations.made_keys("sword") == ["tin_sabre", "tin_blade", "tin_falchion", "tin_grip", "tin_knob", "copper_sabre", "copper_broadsword", "copper_falchion", "copper_grip", "copper_knob",
		"bronze_sabre", "bronze_broadsword", "bronze_falchion", "bronze_grip", "bronze_knob",
		"wrought_sabre", "wrought_broadsword", "wrought_falchion", "iron_grip", "iron_knob",
		"steel_sabre", "steel_broadsword", "steel_falchion", "steel_grip", "steel_knob"], "tin first, steel last, each metal's blades then its grip and its knob; the tin broadsword is the cave's tin blade: %s" % [Stations.made_keys("sword")])
	_check(Stations.made_keys("bow") == ["tin_shortbow", "tin_flatbow", "tin_warbow", "tin_bow_grip", "copper_shortbow", "copper_flatbow", "copper_warbow", "copper_bow_grip", "bronze_shortbow", "bronze_flatbow", "bronze_warbow", "bronze_bow_grip",
		"wrought_shortbow", "wrought_flatbow", "wrought_warbow", "iron_bow_grip", "steel_shortbow", "steel_flatbow", "steel_warbow", "steel_bow_grip"],
		"the bows: a shortbow, a flatbow, a warbow and a grip in each metal (the string is the workbench's)")
	_check(Stations.made_keys("arrows") == ["tin_arrows", "copper_arrows", "bronze_arrows", "iron_arrows", "steel_arrows"] and Stations.made_keys("crystals") == ["tin_crystal", "copper_crystal", "bronze_crystal", "iron_crystal", "steel_crystal"], "plain arrows and point crystals in every metal, and no arrowhead or cut")
	_check(Stations.needs_of("tin_flatbow") == {"tin_bar": 2, "wood": 2} and Stations.needs_of("copper_arrows") == {"copper_bar": 1, "feather": 2, "wood": 1}, "a bow takes bars and wood, arrows bars, feathers and wood")
	_check(Stations.needs_of("tin_grip") == {"tin_bar": 1, "wood": 1} and Stations.needs_of("copper_haft") == {"copper_bar": 1, "wood": 1} and Stations.needs_of("bronze_knob") == {"bronze_bar": 1} and Stations.needs_of("tin_cap") == {"tin_bar": 1}, "a grip-type part takes a bar and wood, a pommel-type part a bar")
	_check(not Stations.made_recipes().has("tin_storm") and not Stations.made_recipes().has("iron_dagger"), "no storm head (the lab's) and none of the test kit's two-seat iron")
	var found_made: Array = []
	for id in ["tin_dagger", "copper_rapier", "bronze_greatsword", "tin_longbow", "copper_recurve", "bronze_hunters", "tin_sledge", "copper_wand", "bronze_rod", "tin_orb", "copper_broadhead", "tin_ring"]:
		if Stations.made_recipes().has(id) or not Stations.recipe(id).is_empty():
			found_made.append(id)
	_check(found_made.is_empty(), "the found types and the arrowheads and cuts are not made here any more %s" % [found_made])

	var g = _game(515151)
	await _frames(4)
	var st = g.stations
	var sc = st.screen
	var bag = g.tools.bag_of(0)
	_check(g.owned[0] is Array and (g.owned[0] as Array).has("tin_blade"), "a new character owns the cave's tin weapons")
	_check(st.why_not(0, "tin_blade") == "You have it already.", "so the tin broadsword says it is had already")
	_check(st.why_not(0, "copper_sabre").begins_with("You need 3 copper bar"), "without bars the copper sabre says what it needs: \"%s\"" % st.why_not(0, "copper_sabre"))
	_give(bag, {"copper_bar": 3})
	_check(st.make(0, "copper_sabre") == "" and (g.owned[0] as Array).has("copper_sabre") and bag.count("copper_bar") == 0, "with three copper bars it is made: the copper sabre is the character's at the forge")
	_give(bag, {"bronze_bar": 6})
	_check(st.locked(0, "bronze_maul") and st.why_not(0, "bronze_maul") == Stations.BLUEPRINTS["bronze"], "a bronze head waits for Pip's blueprint: \"%s\"" % st.why_not(0, "bronze_maul"))
	g.loot.learn(0, "bronze")
	_check(st.make(0, "bronze_maul") == "" and (g.owned[0] as Array).has("bronze_maul") and bag.count("bronze_bar") == 2, "once learned, four bronze bars make a bronze maul")
	_check(st.text_of("copper_fork").contains("Half the staff's metal, the crystal the other half.") and not (st.text_of("copper_sabre") + st.text_of("bronze_maul") + st.text_of("copper_fork")).contains("harder than"), "how much harder a metal hits is in the card's numbers now (version 166), not in its words")
	_part_numbers(g)
	_check(st.text_of("bronze_grip").begins_with("One seat. +4% attack speed.") and st.text_of("tin_knob").begins_with("No bonus.") and st.name_of("copper_weight") == "Copper Plain Weight" and not st.text_of("bronze_grip").contains("harder than tin"),
		"a grip or a pommel-type part says what its own metal gives: \"%s\"" % st.text_of("bronze_grip").strip_edges())

	# The screen's pages, by the keyboard, the pad and the mouse.
	var anvil: Dictionary = st.spot_of("anvil")
	_put(g, _front(anvil))
	await _frames(6)
	st.open(0, "anvil")
	await _frames(12)
	_check(sc.page == 0 and sc.page_key() == "" and sc.rows().size() == 28, "the anvil opens on its first page: armour and tools (%d slips)" % sc.rows().size())
	_check(sc.need_mark("copper_sabre") == "need 3" and sc.need_mark("bronze_crystal") == "" and sc.need_mark(Stations.BREAK + "scrap_helm") == "", "a slip you are short for says how many it needs (\"%s\"); one you can make says nothing" % sc.need_mark("copper_sabre"))
	sc.root.queue_redraw()
	await _frames(2)
	var last: Rect2 = sc.tab_rects[-1][0]
	var board: Rect2 = sc.board_rect()
	_check(sc.tab_rects.size() == 7 and last.end.x <= board.end.x - 6.0, "its seven tabs fit along the board's top (the last ends at %d of %d)" % [int(last.end.x), int(board.end.x)])
	_check((sc.tab_rects[0][0] as Rect2).position.y >= 4.0 and last.end.y <= StationScreen.SLIP_AT.y - 6.0, "and sit above the slips")
	_check(Stations.part_icon("copper_falchion").get_size() == Vector2(20, 20), "every part's icon is one size")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.pressed = true
	sc._input(key)
	_check(sc.page == 1 and sc.page_key() == "sword" and sc.rows().size() == 20 and sc.keys()[0] == "tin_sabre", "C turns to the swords: twelve blades, four grips and four knobs (%d slips)" % sc.rows().size())
	sc.step(0, 1)
	sc.step(1, 0)
	_check(sc.row == 6 and sc.page == 1, "(the cursor walks the page)")
	key = InputEventKey.new()
	key.physical_keycode = KEY_RIGHT
	key.pressed = true
	for k in 4:
		sc._input(key)
	_check(sc.page == 2 and sc.row == 5 and sc.top == 0, "the right arrow goes along the row, and off its end turns on to the bows, at the same row's start (slip %d)" % sc.row)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
	pad.pressed = true
	sc._input(pad)
	_check(sc.page_key() == "arrows", "the right bumper turns to the arrows")
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	pad.pressed = true
	sc._input(pad)
	_check(sc.page_key() == "bow" and sc.row == 4, "d-pad left off a row's start turns back, to that row's end (slip %d)" % sc.row)
	pad = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	pad.pressed = true
	sc._input(pad)
	_check(sc.page_key() == "sword", "and the left bumper")
	key = InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	sc._input(key)
	_check(sc.page == 0 and sc.row == 4, "A off a row's start turns back a page too")
	sc.row = 0
	sc._input(key)
	_check(sc.page_key() == "crystals", "A off the start turns back, round past the first page to the last")
	sc.root.queue_redraw()
	await _frames(2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (sc.tab_rects[4][0] as Rect2).get_center()
	sc._input(click)
	_check(sc.page_key() == "hammer", "a click on a tab turns to it")
	_give(bag, {"tin_bar": 4})
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	sc.row = 0
	sc._input(enter)
	_check((g.owned[0] as Array).has("tin_maul") and bag.count("tin_bar") == 4, "the tin maul is the cave's: had already, nothing taken")
	sc.row = 1
	sc._input(enter)
	_check((g.owned[0] as Array).has("tin_warhammer") and bag.count("tin_bar") == 0, "Enter makes the tin warhammer under the cursor")
	sc.close()
	st.open(0, "anvil")
	_check(sc.page == 0, "it opens on its first page again")
	sc.close()
	await _leave(g)


# --- Saved -----------------------------------------------------------------------------------

func _fresh_folder(path: String) -> void:
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [path, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = path


func _saved() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game(0, [who], where)
	await _frames(5)
	var st = g.stations
	g.owned[0] = []                         # (as if from the cave: no parts found yet)
	var bag = g.tools.bag_of(0)
	_give(bag, {"hide_small": 8, "gut": 6, "hide_large": 3, "copper_bar": 7, "wood": 4})
	var anvil: Dictionary = st.spot_of("anvil")
	_put(g, _front(anvil))
	await _frames(6)
	await _press(g.player, "interact_pressed")
	_check(st.screen.is_open, "(the anvil's screen)")
	st.make(0, "copper_pickaxe")
	st.make(0, "copper_mail")
	var written: int = g.saves_written
	st.screen.close()
	await _frames(3)
	_check(g.saves_written > written, "leaving a station saves what was made")
	_check(int(Save.read(Save.WORLDS, str(where["id"])).get("stations", 0)) == Stations.RULE, "and the world's save says how its stations looked for their places")
	_check(st.make(0, "gut_string") == "" and g.folk.buy(0, "pack_hide") == "" and g.folk.buy(0, "satchel_hide") == "", "(the Gut String, and Pip's Hide Pack and Hide Satchel)")
	g.loot.learn(0, "bronze")
	g.save_now()
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	_check(int(me.get("pack", -1)) == 1 and int(me.get("satchel", -1)) == 1 and (me.get("belt") as Dictionary).get("pickaxe") == "copper", "the Hide Pack, the Hide Satchel and the copper pickaxe are in the character's save")
	_check(me.get("learned") == ["bronze"], "and the bronze blueprint learned (%s)" % str(me.get("learned")))
	await _leave(g)
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	bag = g.tools.bag_of(0)
	_check(g.tools.make_of(0, "pickaxe") == "copper", "played again: the copper pickaxe is on the belt")
	_check(bag.count("copper_mail") == 1, "the copper mail is in the inventory")
	_check(g.owned[0] is Array and "gut_string" in g.owned[0], "the Gut String is still theirs at the forge")
	_check(int(bag.pack) == 1 and int(g.gear.kits[0].satchel) == 1, "the Hide Pack and the Hide Satchel are still worn")
	_check(g.stations.spots.size() == 3, "and the stations stand where they did")
	_check(g.loot.knows(0, "bronze") and not g.stations.locked(0, "bronze_bar"), "the smelter still mixes bronze for them")
	await _leave(g)
	Save.root = old_root
