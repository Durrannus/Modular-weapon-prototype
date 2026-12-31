extends SceneTree
## The work yard by the way into Hollowoak Forest (scripts/forest/forest_yard.gd): it finds its place in many forests, blocks
## nobody, and iron can be smelted, made, worn and fought in there, with a controller and with the mouse.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_yard.gd [seeds=40] [shot=/tmp/yard.png]

const Forest := preload("res://scripts/forest/forest.gd")
const Gen := preload("res://scripts/forest/forest_gen.gd")
const Yard := preload("res://scripts/forest/forest_yard.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const TILE := 32.0

var failed := 0
var seeds := 5
var shot := ""
var g
var p
var yard


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.substr(6))
		elif a.begins_with("shot="):
			shot = a.substr(5)
	_run.call_deferred()


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	_places()
	Forest.ForestFoes.ON = 0
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")]
	root.add_child(g)
	await _frames(20)
	p = g.players[0]
	yard = g.yard
	if shot != "":
		await _picture()
	await _chest()
	await _stations()
	await _racks()
	await _bench()
	await _solid()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


## In every forest: six places, near the way in, apart, and none on another thing.
func _places() -> void:
	var short: Array = []
	var close: Array = []
	for n in range(1, seeds + 1):
		var m = Gen.make(n)
		var at := Yard.lay(m)
		if at.size() != Yard.THINGS.size():
			short.append([n, at.size()])
		var far: PackedInt32Array = m.steps([Vector2i(m.spawn)])
		for a in at:
			var there: Vector2i = Vector2i(a.floor()) + Vector2i.DOWN - m.region.position
			if far[there.y * m.region.size.x + there.x] < 0:
				close.append("%d: nobody gets there" % n)
			if at.any(func(b): return a != b and a.distance_to(b) < Yard.APART) or a.distance_to(m.spawn) < 3.0 or a.distance_to(m.spawn) > 18.0:
				close.append(n)
	check("a yard of %d things in each of %d forests %s" % [Yard.THINGS.size(), seeds, short], short.is_empty())
	check("... apart from one another and from where you come in %s" % [close], close.is_empty())


func _at(what: String) -> void:
	var k: int = Yard.THINGS.find_custom(func(t): return t[0] == what)
	for q in g.players:
		q.global_position = (yard.at[k] + Vector2(0, 0.7)) * TILE
		q.velocity = Vector2.ZERO
		q.reset_physics_interpolation()
	g.rig.snap()
	await _frames(6)


## Player i presses the button that uses what they stand by.
func _use(i := 0) -> void:
	await physics_frame
	g.players[i].input.interact_pressed = true
	await physics_frame
	g.players[i].input.interact_pressed = false
	await process_frame


func _chest() -> void:
	await _at("chest")
	check("its words stand over it", g.ui.prompts.any(func(q): return q["text"] == Yard.WORDS["chest"]))
	await _use()
	var bag = g.tools.bag_of(0)
	check("the chest fills your pack with what iron needs", Yard.FILLS.keys().all(func(id): return bag.count(id) == Yard.FILLS[id]))
	bag.take("iron_ore", 5)
	await _use()
	check("... and again, never past so many", Yard.FILLS.keys().all(func(id): return bag.count(id) == Yard.FILLS[id]))


func _stations() -> void:
	var st = yard.stations
	var bag = g.tools.bag_of(0)
	await _at("smelter")
	await _use()
	check("the smelter's screen opens, and the game waits", st.screen.is_open and st.screen.kind == "smelter" and g.get_tree().paused)
	check("... with iron in it, as Rattlecrown's rings are on the forge here", "iron_bar" in st.screen.keys() and st.why_not(0, "iron_bar") == "")
	st.screen.row = st.screen.keys().find("iron_bar")
	st.screen.confirm()
	check("iron ore and wood become a bar", bag.count("iron_bar") == Yard.FILLS["iron_bar"] + 1 and bag.count("iron_ore") == Yard.FILLS["iron_ore"] - 2)
	st.screen.close()
	await _frames(4)
	check("it closes, and the game goes on", not g.get_tree().paused and not g.screen_open())
	await _at("anvil")
	await _use()
	check("the anvil opens", st.screen.is_open and st.screen.kind == "anvil")
	var was: int = yard.gear.defence(0)
	check("an iron cuirass is made ...", st.make(0, "iron_cuirass") == "")
	check("... and put on at once", yard.gear.worn_in(0, "body") == "iron_cuirass" and yard.gear.defence(0) == was + Armour.defence_of("iron_cuirass"))
	for key in ["iron_axe", "iron_pickaxe"]:
		check("%s: made, and it is the one in hand" % key, st.make(0, key) == "" and g.tools.make_of(0, key.trim_prefix("iron_")) == "iron")
	check("an iron blade is made, and is yours at the bench", st.make(0, "wrought_sabre") == "" and "wrought_sabre" in g.owned[0])
	check("the other player's things stay theirs", yard.gear.defence(1) == 0 and not "wrought_sabre" in g.owned[1])
	st.screen.close()
	await _frames(4)


func _racks() -> void:
	var b = g.builds[0]
	b.set_data(["bronze_sabre", "bronze_grip", "bronze_knob", ["whirlwind", ""]])
	var runes: Array = b.line.duplicate()
	var hurt := {}
	for metal in ["bronze", "iron"]:
		await _at(metal)
		await _use()
		var all: Array = b.stowed.values() + [b.get_data()]
		check("%s: all four weapons in it, whole" % metal, all.size() == 4 and all.all(func(d): return SwingBuild.valid_data(d) and SwingBuild.metal_of(d[0]) == metal))
		check("... their parts yours at the bench", all.all(func(d): return [d[0], d[1], d[2]].all(func(id): return id in g.owned[0])))
		check("... with your runes in them", runes.filter(func(r): return r != "").all(func(r): return r in b.line))
		check("... the tools", g.tools.make_of(0, "axe") == metal and g.tools.make_of(0, "pickaxe") == metal)
		check("... and its armour, the helm for the weapon in hand", yard.gear.worn_in(0, "head") == "%s_%s_helm" % [metal, b.weapon()] and yard.gear.worn_in(0, "legs") == metal + "_legplates")
		p.invuln = 0.0
		p.hp = p.max_hp
		p.take_damage(30.0, p.global_position + Vector2(20, 0), null)
		hurt[metal] = p.max_hp - p.hp
		p.hp = p.max_hp
		await _frames(60)
	check("a blow of 30 does less through iron: %.1f, bronze %.1f" % [hurt["iron"], hurt["bronze"]], hurt["iron"] < hurt["bronze"] and hurt["iron"] > hurt["bronze"] * 0.85)
	g.swap_weapon(0)
	await _frames(4)
	await _at("iron")
	await _use()
	check("another weapon in hand: the rack gives its helm", yard.gear.worn_in(0, "head") == "iron_%s_helm" % b.weapon())


func _bench() -> void:
	await _at("forge")
	await _use()
	check("the bench opens your weapons", g.build_menu.is_open)
	check("... with only the parts you have", g.build_menu.owned == g.owned[0] and not g.build_menu.sandbox)
	g.build_menu.close()
	await _frames(4)


## Somebody who walks at the anvil from below stops at it.
func _solid() -> void:
	await _at("anvil")
	var from: Vector2 = p.global_position
	p.input.move = Vector2.UP
	await _frames(40)
	p.input.move = Vector2.ZERO
	check("nobody walks through the anvil (%.0f units up)" % (from.y - p.global_position.y), from.y - p.global_position.y < 24.0)


func _picture() -> void:
	await _frames(30)
	root.get_texture().get_image().save_png(shot)
	for what in ["anvil", "iron"]:
		await _at(what)
		await _frames(20)
		root.get_texture().get_image().save_png(shot.replace(".png", "_%s.png" % what))
	await _at("anvil")
