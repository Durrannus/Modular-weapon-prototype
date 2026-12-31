extends SceneTree
## Checks for IRON, the step after bronze (31 December 2026): nothing of it before Rattlecrown's rings are on the forge, then its
## bars, tools, armour, weapon parts and the smith's remaking; granite for every pickaxe from bronze up; and that old
## characters keep the test arena's iron. (Its yard in the forest: tests/forest_yard.gd. One of everything saved twice:
## tests/highlands_kept.gd.)
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_iron.gd [-- only=gate|made|granite|armour|smith|old]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const ArmourGifts := preload("res://scripts/highlands/armour_gifts.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Reforge := preload("res://scripts/highlands/reforge.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const HELMS := ["iron_sword_helm", "iron_hammer_helm", "iron_bow_helm", "iron_staff_helm", "iron_guard_helm"]

var fails := 0
var checks := 0
var only := ""
var g
var p
var st
var bag


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_iron_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await _frames(2)
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(6)
	p = g.players[0]
	st = g.stations
	bag = g.tools.bag_of(0)
	for part in ["gate", "made", "granite", "armour", "smith", "old"]:
		if only in ["", part]:
			g.loot.forge_twice = part != "gate"
			await call("_" + part)
	print("%s  iron: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## shot=<folder>: a picture of the screen as it stands (run with a window).
func _shot(name_: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [a.substr(5), name_])


func _iron_keys() -> Array:
	return Stations.made_recipes().keys().filter(func(k): return Stations.recipe(k)["metal"] == "iron") \
		+ Stations.RECIPES["anvil"].map(func(r): return r["key"]).filter(func(k): return str(k).begins_with("iron_"))


## Before the rings: nothing says iron but the smelter, and only to somebody who has some.
func _gate() -> void:
	_check(not "iron_bar" in st.keys_for("smelter", 0), "nobody has seen iron: the smelter says nothing of it")
	bag.add("iron_ore", 4)
	bag.add("wood", 4)
	_check("iron_bar" in st.keys_for("smelter", 0), "with iron ore in the pack it is listed")
	var why: String = st.why_not(0, "iron_bar")
	_check(why == Stations.AFTER["twice"] and why.split(" ").size() <= 9 and st.make(0, "iron_bar") == why and bag.count("iron_ore") == 4, "... and says what it waits for, takes nothing (%s)" % why)
	st.open(0, "smelter")
	await _frames(2)
	st.screen.row = st.screen.keys().find("iron_bar")
	await _frames(2)
	_check(st.screen.card_of("iron_bar")["needs"] == [["twice_thread", 1], ["iron_ore", 2], ["wood", 1]] and not Stations.needs_of("iron_bar").has("twice_thread"),
		"its card shows Rattlecrown's rings first, 0 of 1, before the ore")
	await _shot("iron_waits")
	st.screen.close()
	await _frames(2)
	_check(st.locked(0, "iron_bar") and not st.locked(0, "tin_bar"), "locked, as a recipe nobody taught")
	_check(_iron_keys().all(func(k): return st.later(k)) and not st.later("tin_axe"), "the anvil does not count iron among what is still to be found")
	g.owned[0].append("bronze_sabre")
	bag.add("iron_bar", 9)
	var smith = g.errands.smith
	_check(not "bronze_sabre>iron" in smith.keys_for("smith", 0, "sword") and smith.why_not(0, "bronze_sabre>iron") != "", "the smith says nothing of iron either")
	g.loot.forge_twice = true
	_check(st.screen.card_of("iron_bar")["needs"] == [["iron_ore", 2], ["wood", 1]], "the rings in the forge: they are off the card")
	_check(st.why_not(0, "iron_bar") == "" and st.make(0, "iron_bar") == "" and bag.count("iron_ore") == 2 and bag.count("iron_bar") == 10 and bag.count("wood") == 3, "with the rings: 2 iron ore and 1 wood, a bar")
	_check("bronze_sabre>iron" in smith.keys_for("smith", 0, "sword"), "and the smith works it")
	_check(_iron_keys().all(func(k): return not st.later(k)), "the anvil counts it now")


## Everything the anvil makes in iron: what it takes, that it takes that and gives it, and its pictures.
func _made() -> void:
	var bad: Array = []
	for k: String in _iron_keys():
		var needs := Stations.needs_of(k)
		if int(needs.get("iron_bar", 0)) < 1 or needs.has("wood") or needs.has("bronze_bar"):
			bad.append([k, needs])
		bag.set_data([])
		for item in needs:
			bag.add(item, needs[item])
		var why: String = st.make(0, k)
		if why != "" or needs.keys().any(func(item): return bag.count(item) > 0):
			bad.append([k, why])
	_check(bad.is_empty(), "%d things of iron made, each from its bars, never from Highlands wood %s" % [_iron_keys().size(), bad])
	_check(Stations.needs_of("iron_pickaxe") == {"iron_bar": 2, "oak_wood": 1} and Stations.needs_of("iron_axe") == {"iron_bar": 2, "oak_wood": 1}, "a tool: two iron bars and an oak wood")
	_check(g.tools.make_of(0, "axe") == "iron" and g.tools.make_of(0, "pickaxe") == "iron" and st.has_it(0, "bronze_axe"), "the tools are in the hands, and bronze ones no use any more")
	var no_art: Array = []
	for id in SwingBuild.WEAPON_ORDER.reduce(func(all, kind): return all + SwingBuild.made_parts(kind, "iron"), []):
		if not id in g.owned[0] or SwordArt.icon(id) == null:
			no_art.append(id)
	for who in ["man", "woman"]:
		for tool in ["axe", "pickaxe"]:
			for end in ["", "_up", "_carry"]:
				if Art.texture("body/tools/%s_iron_%s%s.png" % [who, tool, end]) == null:
					no_art.append([who, tool, end])
			var was: String = g.players[0].character
			g.players[0].character = who
			var held: Dictionary = g.tools.carry_look(g.players[0], tool, "iron")      # (the one carried is its own, not the basic one's)
			if held.is_empty() or held["tex"] != g.players[0].dressed("body/tools/%s_iron_%s_carry.png" % [who, tool]):
				no_art.append([who, tool, "carried"])
			g.players[0].character = was
	for id in HELMS + ["iron_cuirass", "iron_legplates", "iron_bar"]:
		if ItemArt.size("item_" + id) != Vector2(16, 16) or ItemArt.size("drop_" + id) != Vector2(12, 12):
			no_art.append(id)
	_check(no_art.is_empty(), "every part is the player's, and everything has its pictures %s" % [no_art])
	for kind in SwingBuild.WEAPON_ORDER:
		var from := _whole(kind, "bronze")
		var to := _whole(kind, "iron")
		var step: float = float(SwingBuild.METALS["iron"]) / float(SwingBuild.METALS["bronze"]) - 1.0
		_check(SwingBuild.valid_data(from) and SwingBuild.valid_data(to) and step >= 0.2 and step <= 0.25, "a whole iron %s, %.0f%% stronger metal than bronze" % [kind, step * 100.0])


func _whole(kind: String, metal: String) -> Array:
	var fits: Array = SwingBuild.CRAFT_FITS[kind].map(func(f): return "%s_%s" % [metal, f])
	var out := [SwingBuild.made_head(kind, metal, SwingBuild.CRAFT_HEADS[kind][0]), fits[0], fits[1] if fits.size() > 1 else "gut_string", ["", ""]]
	if SwingBuild.ranged(kind):
		out.append(SwingBuild.made_shot(kind, metal, SwingBuild.CRAFT_SHOTS[kind][0]))
	return out


## (Asked by the Overseer: a new metal's pickaxe must never bounce off what a lesser one breaks.)
func _granite() -> void:
	var order: Array = Tools.POWER.keys()
	order.sort_custom(func(a, b): return Tools.POWER[a] < Tools.POWER[b])
	var from := order.find("bronze")
	_check(order.find("iron") > from and from > 0, "tools from worst to best: %s" % [order])
	for make in order:
		_check(Granite.breaks(make, Tools.POWER) == (order.find(make) >= from), "granite, a %s pickaxe: %s" % [make, "breaks it" if order.find(make) >= from else "bounces off"])
	_check(not Granite.breaks("", Tools.POWER) and Granite.WORDS.contains("or better"), "no pickaxe breaks nothing; the words say bronze or better")


func _armour() -> void:
	for h: String in HELMS:
		_check(Armour.defence_of(h) > Armour.defence_of(h.replace("iron", "bronze")), "%s: %d, bronze's %d" % [Armour.name_of(h), Armour.defence_of(h), Armour.defence_of(h.replace("iron", "bronze"))])
	var less := func(metal: String, helm: String) -> int: return Armour.less(Armour.defence_of("%s_%s_helm" % [metal, helm]) + Armour.defence_of(metal + "_cuirass") + Armour.defence_of(metal + "_legplates"))
	_check([less.call("bronze", "sword"), less.call("iron", "sword"), less.call("bronze", "guard"), less.call("iron", "guard")] == [22, 26, 24, 29], "a set takes off 26%, 29% with the guard helm (bronze 22%, 24%)")
	_check(HELMS.slice(0, 4).all(func(h): return is_equal_approx(ArmourGifts.MUCH[h], 0.08)) and ArmourGifts.row_of("iron_guard_helm").is_empty(), "each weapon's helm gives 8% of what bronze's gives 5%")
	bag.set_data([])
	bag.add("iron_cuirass", 1)
	_check(st.make(0, "break:iron_cuirass") == "" and bag.count("iron_bar") == 3, "a cuirass breaks down into three iron bars")


## Remade in iron: a found part of iron has a seat more, and it opens empty with every rune where it was: in the hand, put away and
## in a preset.
func _smith() -> void:
	var smith = g.errands.smith
	var head := SwingBuild.found_id("rapier", "rare", "bronze", 0)
	var new := Reforge.becomes(head, "iron")
	SwingBuild.know(head)
	SwingBuild.know(new)
	_check(int(SwingBuild.part_entry(head)["slots"]) == 1 and int(SwingBuild.part_entry(new)["slots"]) == 2, "a rare blade: one seat in bronze, two in iron")
	var b = g.builds[0]
	var was := [head, "bronze_grip", "bronze_knob", ["whirlwind", "leap"]]
	b.set_data(was)
	b.preset_data[1] = was.duplicate(true)
	g.owned[0].append_array([head, "bronze_grip", "bronze_knob"])
	bag.set_data([])
	bag.add("iron_bar", 40)
	g.loot.purses[0].memory = 1000
	var needs: Dictionary = smith.needs_of(head + ">iron")
	_check(smith.make(0, head + ">iron") == "" and b.blade == new and new in g.owned[0] and not head in g.owned[0], "remade, for %s" % [needs])
	_check(b.line == ["whirlwind", "leap", ""] and SwingBuild.valid_data(b.get_data()), "the runes stay where they were, the new seat is empty: %s" % [b.line])
	_check(b.preset_data[1][0] == new and SwingBuild.valid_data(b.preset_data[1]), "and in the preset that had it: %s" % [b.preset_data[1]])
	for id in ["bronze_grip", "bronze_knob"]:
		_check(smith.make(0, id + ">iron") == "" and id.replace("bronze", "iron") in b.get_data(), "its %s too" % id)
	b.take("bow")
	_check(SwingBuild.valid_data(b.stowed["sword"]) and b.stowed["sword"][3] == ["whirlwind", "leap", ""], "put away it is the same")
	_check(Reforge.becomes(new, "iron") == "" and smith.keys_for("smith", 0, "sword").all(func(k): return not str(k).begins_with(new)), "iron is as far as he goes")


## A character from before version 103 may hold the arena's iron parts (two seats): they stay what they are.
func _old() -> void:
	var b = g.builds[0]
	var had := ["iron_broadsword", "wooden_grip", "plain_pommel", ["whirlwind", "leap", "weak_point"]]
	_check(SwingBuild.valid_data(had), "an arena's iron sword with its three runes is still whole")
	b.set_data(had)
	_check(b.get_data() == had and SwingBuild.made_head("sword", "iron", "broadsword") != "iron_broadsword", "and is not the anvil's")
