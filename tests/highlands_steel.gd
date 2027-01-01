extends SceneTree
## Checks for STEEL, Hollowoak's metal (31 December 2026): nothing of it at a plain station, all of it at the better ones; what
## each thing takes and its pictures; armour; the one thing more each helm does; the smith; the brewing stand's poison cure.
## (The stations' own steps: tests/highlands_steps.gd. The woodcutter's lesson: tests/forest_woodcutter.gd.)
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_steel.gd [-- only=gate|made|armour|helms|ills|smith|cure]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const ArmourGifts := preload("res://scripts/highlands/armour_gifts.gd")
const SteelHelms := preload("res://scripts/highlands/steel_helms.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Reforge := preload("res://scripts/highlands/reforge.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const HELMS := {"sword": "steel_sword_helm", "hammer": "steel_hammer_helm", "bow": "steel_bow_helm", "staff": "steel_staff_helm"}
const PARTS := ["gate", "made", "armour", "helms", "ills", "smith", "cure"]

var fails := 0
var checks := 0
var only := ""
var g
var p
var st
var bag
var dbg


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_steel_checks%s" % only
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
	dbg = Debug.new(g)
	g.loot.forge_twice = true
	for part in PARTS:
		if only in ["", part]:
			await call("_" + part)
	print("%s  steel: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Player 0 stands at that ready-made station, which is of this step now. Its place.
func _at(kind: String, step: int) -> int:
	var s: Dictionary = st.spot_of(kind)
	var place := Stations.place_of(s["tile"])
	if st.step_at(kind, place) != step:
		st.better(place, Steps.id_at(kind, step))
	p.global_position = (s["foot"] as Vector2) * Art.PIXEL + Vector2(0, 40)
	await _frames(3)
	return place


func _steel_keys() -> Array:
	return Stations.made_recipes().keys().filter(func(k): return Stations.recipe(k)["metal"] == "steel") \
		+ Stations.RECIPES["anvil"].map(func(r): return r["key"]).filter(func(k): return str(k).begins_with("steel_"))


func _pay(key: String) -> void:
	bag.set_data([])
	for item in Stations.needs_of(key):
		bag.add(item, int(Stations.needs_of(key)[item]))


## At a plain station it is not listed and cannot be made, whatever you have; and nothing hints at a thing that is not there.
func _gate() -> void:
	var fire := await _at("smelter", 1)
	_pay("steel_bar")
	st.open(0, "smelter", fire)
	await _frames(2)
	_check(not "steel_bar" in st.screen.keys() and "up:smelter_2" == str(st.screen.keys()[0]), "a plain smelter with iron and coal in the pack: the better smelter comes first, steel is not listed")
	st.screen.close()
	await _frames(2)
	_check(st.make(0, "steel_bar", fire) == "You need a better smelter first." and bag.count("iron_bar") == 1, "... nor made there")
	var anvil := await _at("anvil", 1)
	bag.add("steel_bar", 20)
	_check(_steel_keys().size() == 30 and _steel_keys().all(func(k): return not k in st.keys_for("anvil", 0, "", 1) and st.make(0, k, anvil) != ""), "a plain anvil makes none of steel's %d things" % _steel_keys().size())
	fire = await _at("smelter", 2)
	_pay("steel_bar")
	st.open(0, "smelter", fire)
	await _frames(2)
	_check("steel_bar" in st.screen.keys() and st.screen.card_of("steel_bar")["needs"] == [["iron_bar", 1], ["coal", 2]] and int(st.screen.card_of("steel_bar")["lit"]) == 0, "the better one: an iron bar and two coal, and no wood or other fuel on the card")
	st.screen.close()
	await _frames(2)
	st.fires.erase(fire)
	_check(st.make(0, "steel_bar", fire) == "" and bag.count("steel_bar") == 1 and bag.count("iron_bar") == 0 and bag.count("coal") == 0, "a steel bar")


## Everything the better anvil makes in steel: what it takes, that it takes that and gives it, and its pictures.
func _made() -> void:
	var anvil := await _at("anvil", 2)
	_pay("steel_axe")
	_check(st.make(0, "steel_axe", anvil) != "" and not "steel_axe" in st.keys_for("anvil", 0, "", 2), "nobody has shown you steel tools: not made, not listed")
	g.loot.learn(0, "steel_tools")
	_check("steel_axe" in st.keys_for("anvil", 0, "", 2), "shown: listed")
	var bad: Array = []
	for k: String in _steel_keys():
		var needs := Stations.needs_of(k)
		if int(needs.get("steel_bar", 0)) < 1 or needs.has("wood") or needs.has("iron_bar"):
			bad.append([k, needs])
		_pay(k)
		var why: String = st.make(0, k, anvil)
		if why != "" or needs.keys().any(func(item): return bag.count(item) > 0):
			bad.append([k, why])
	_check(bad.is_empty(), "%d things of steel made, each from its bars, never from Highlands wood %s" % [_steel_keys().size(), bad])
	_check(g.tools.make_of(0, "axe") == "steel" and g.tools.make_of(0, "pickaxe") == "steel" and st.has_it(0, "iron_axe"), "the tools are in the hands, and iron ones no use any more")
	var no_art: Array = []
	for id in SwingBuild.WEAPON_ORDER.reduce(func(all, kind): return all + SwingBuild.made_parts(kind, "steel"), []):
		if not id in g.owned[0] or SwordArt.icon(id) == null:
			no_art.append(id)
	for who in ["man", "woman"]:
		for tool in ["axe", "pickaxe"]:
			var was: String = p.character
			p.character = who
			var held: Dictionary = g.tools.carry_look(p, tool, "steel")
			if held.is_empty() or held["tex"] != p.dressed("body/tools/%s_steel_%s_carry.png" % [who, tool]):
				no_art.append([who, tool, "carried"])
			for end in ["", "_up"]:
				if Art.texture("body/tools/%s_steel_%s%s.png" % [who, tool, end]) == null:
					no_art.append([who, tool, end])
			p.character = was
	for id in HELMS.values() + ["steel_guard_helm", "steel_cuirass", "steel_legplates", "steel_bar"]:
		if ItemArt.size("item_" + id) != Vector2(16, 16) or ItemArt.size("drop_" + id) != Vector2(12, 12) or ItemArt.icon(id) == null and id != "steel_bar":
			no_art.append(id)
	_check(no_art.is_empty(), "every part is the player's, and everything has its pictures %s" % [no_art])
	for kind in SwingBuild.WEAPON_ORDER:
		_check(SwingBuild.valid_data(_whole(kind, "steel")), "a whole steel %s" % kind)


func _whole(kind: String, metal: String) -> Array:
	var fits: Array = SwingBuild.CRAFT_FITS[kind].map(func(f): return "%s_%s" % [metal, f])
	var out := [SwingBuild.made_head(kind, metal, SwingBuild.CRAFT_HEADS[kind][0]), fits[0], fits[1] if fits.size() > 1 else "gut_string", ["", ""]]
	if SwingBuild.ranged(kind):
		out.append(SwingBuild.made_shot(kind, metal, SwingBuild.CRAFT_SHOTS[kind][0]))
	return out


func _armour() -> void:
	var all: Array = HELMS.values() + ["steel_guard_helm", "steel_cuirass", "steel_legplates"]
	_check(all.all(func(id): return Armour.has(id) and Armour.defence_of(id) > Armour.defence_of(id.replace("steel", "iron")) and not Armour.ORDER.has(id)), "each piece guards more than iron's, and none is found")
	var less := func(metal: String, helm: String) -> int: return Armour.less(Armour.defence_of("%s_%s_helm" % [metal, helm]) + Armour.defence_of(metal + "_cuirass") + Armour.defence_of(metal + "_legplates"))
	_check([less.call("steel", "sword"), less.call("steel", "guard")] == [31, 33], "a set takes off 31%%, 33%% with the guard helm (iron 26%%, 29%%): %d %d" % [less.call("steel", "sword"), less.call("steel", "guard")])
	bag.set_data([])
	bag.add("steel_cuirass", 1)
	_check(st.make(0, "break:steel_cuirass", await _at("anvil", 2)) == "" and bag.count("steel_bar") == 3, "a cuirass breaks down into three steel bars")
	for kind in HELMS:
		_check(ArmourGifts.row_of(HELMS[kind]) == [ArmourGifts.row_of(HELMS[kind].replace("steel", "iron"))[0], "+8%"] and ArmourGifts.more_of(HELMS[kind]).size() == 2 and ArmourGifts.more_of(HELMS[kind].replace("steel", "iron")).is_empty(),
			"%s: iron's 8%%, and %s" % [Armour.name_of(HELMS[kind]), ArmourGifts.more_of(HELMS[kind])])
	_check(ArmourGifts.more_of("steel_guard_helm")[1] == "x2 as fast off", "the guard helm's card: %s" % [ArmourGifts.more_of("steel_guard_helm")])


func _wear(ids: Array) -> void:
	for slot in Armour.SLOTS:
		g.gear.take_off(0, slot)
	for id in ids:
		if bag.count(id) == 0:
			dbg.give(0, id)
		g.gear.put_on(0, id)


func _hold(kind: String) -> void:
	for w in Debug.test_weapons():
		if w["kind"] == kind and w["metal"] == "copper":
			dbg.equip(0, w["data"])
			break
	await _frames(3)


## With the helm on and off, and with another weapon in the hand.
func _helms() -> void:
	bag.set_data([])
	await _hold("sword")
	for worn in [false, true]:
		_wear([HELMS["sword"]] if worn else [])
		p.meters.fill = 0.5
		p.meters.focused = 0.0
		SteelHelms.crit(p)
		_check(is_equal_approx(p.meters.fill, 0.54 if worn else 0.5), "a crit with the sword, the helm %s: Focus %.2f" % ["on" if worn else "off", p.meters.fill])
	p.meters.fill = 0.97
	SteelHelms.crit(p)
	_check(p.meters.focused > 0.0 and p.meters.fill == 0.0, "... and it can be the one that fills it")
	p.meters.focused = 1.0
	SteelHelms.crit(p)
	_check(p.meters.focused <= 1.0, "Focused already, it adds nothing")
	_wear([HELMS["hammer"]])
	_check(SteelHelms.stun(p) == 1.0, "the hammer's helm with a sword in the hand does nothing")
	await _hold("hammer")
	_check(is_equal_approx(SteelHelms.stun(p), 1.25), "with a hammer a stun lasts a quarter longer")
	await _hold("bow")
	for worn in [false, true]:
		_wear([HELMS["bow"]] if worn else [])
		p.arrows_gone = 0
		var gone := 0
		for n in 20:
			p.reload_t = 0.0
			p.quiver = 3
			p._spend_arrow()
			gone += 3 - int(p.quiver)
		_check(p.quiver_most() > 3 and gone == (16 if worn else 20), "twenty arrows with the helm %s take %d from the quiver" % ["on" if worn else "off", gone])
	await _hold("staff")
	for worn in [false, true]:
		_wear([HELMS["staff"]] if worn else [])
		p.mana = 10.0
		p.on_kill()
		_check(is_equal_approx(p.mana, 10.0 + (p.mana_cap() * 0.06 if worn else 0.0)), "a kill with the helm %s: mana 10 to %.1f of %.0f" % ["on" if worn else "off", p.mana, p.mana_cap()])
	p.mana = p.mana_cap()
	p.on_kill()
	_check(p.mana == p.mana_cap(), "never over the most there is")


## The guard helm: poison, a hold and the bog are over twice as fast, with any weapon, and nothing more.
func _ills() -> void:
	bag.set_data([])
	await _hold("bow")
	var took := {}
	for worn in [false, true]:
		_wear(["steel_guard_helm"] if worn else ["iron_guard_helm"])
		for what in ["poison", "mired"]:
			var ills = Ills.new()
			ills.set(what, 4.0)
			var n := 0
			while float(ills.get(what)) > 0.0 and n < 999:
				ills.tick(p, null, 1.0 / 60.0)
				n += 1
			took[[what, worn]] = n
			p.hp = p.max_hp
	_check(absi(took[["poison", false]] - 240) < 3 and absi(took[["poison", true]] - 120) < 3 and absi(took[["mired", true]] * 2 - took[["mired", false]]) < 4, "poison and bog, in ticks: %s" % [took])


func _smith() -> void:
	var smith = g.errands.smith
	_check(Reforge.becomes("wrought_sabre", "steel") == "steel_sabre", "the smith's next step after iron")
	var head := SwingBuild.found_id("rapier", "rare", "iron", 0)
	var new := Reforge.becomes(head, "steel")
	SwingBuild.know(head)
	SwingBuild.know(new)
	g.builds[0].take("sword")
	g.builds[0].set_data([head, "iron_grip", "iron_knob", ["whirlwind", "", ""]])
	g.owned[0].append_array([head, "iron_grip", "iron_knob"])
	bag.set_data([])
	bag.add("steel_bar", 40)
	g.loot.purses[0].memory = 1000
	_check(smith.make(0, head + ">steel") == "" and new in g.owned[0] and not head in g.owned[0] and g.builds[0].blade == new, "a found iron blade is remade in steel, for %s" % [smith.needs_of(head + ">steel")])
	_check(smith.make(0, "iron_grip>steel") == "" and SwingBuild.valid_data(g.builds[0].get_data()), "and its grip")
	_check(["tin", "copper", "bronze", "iron"].all(func(m): return Reforge.becomes(new, m) == ""), "nothing goes back")
	g.loot.forge_twice = false
	_check(smith.make(0, "iron_knob>steel") != "", "not before Rattlecrown's rings are on the forge")
	g.loot.forge_twice = true


## The brewing stand's: at the better one, from the forest's plants and no heather, whatever heather is chosen for the potions.
func _cure() -> void:
	var here := Vector2i((p.global_position / 32.0).floor())
	var at := Vector2i(-1, -1)
	for r in range(2, 14):
		for dx in range(-r, r + 1):
			if at.x < 0 and g.homes.put("brewing_stand", here + Vector2i(dx, r)) == "":
				at = here + Vector2i(dx, r)
	var place := Stations.place_of(at)
	p.global_position = (Vector2(at) + Vector2(0.5, 1.4)) * 32.0
	await _frames(3)
	_pay("poison_cure")
	bag.add("heather", 2)
	_check(not "poison_cure" in st.keys_for("brew", 0, "", 1) and st.make(0, "poison_cure", place) != "", "a plain brewing stand brews no poison cure")
	st.better(place, "brewing_stand_2")
	await _frames(3)
	g.brews.use(0)
	await _frames(2)
	_check(st.screen.is_open and "poison_cure" in st.screen.keys(), "the better one lists it")
	st.screen.row = st.screen.keys().find("poison_cure")
	_check(st.screen.shelf.into("poison_cure").is_empty() and st.screen.shelf.into("mending").size() == 2 and st.screen.why_not("poison_cure") == "", "no heather goes in, and it is ready")
	st.screen.confirm()
	await _frames(3)
	st.screen.close()
	_check(bag.count("poison_cure") == 1 and bag.count("heather") == 2 and bag.count("bog_myrtle") == 0 and bag.count("water_bottle") == 0, "one poison cure, and the heather is still there")
