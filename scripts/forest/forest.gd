extends "res://scripts/game_base.gd"
## HOLLOWOAK FOREST, A FIRST LOOK (Darren, 28 December 2026: "Can we start building the hollow oak area so we can see where
## things are placed"): the second biome's land and places, to walk round in. Opened from the lab as a test world by its
## number (scripts/boot.gd `_walk_forest`), never saved, and nothing comes out of it. One quest so far, the herbalist's
## (herbalist.gd, 31 December: her words, her satchel, her shop), paid from a purse that is the lab's own, and three
## of its twelve kinds of enemy (scripts/forest/foes/): pegs with a strip of cloth stand where the rest will be (forest_things.gd).
## Since 30 December its trees are felled, its iron hills dug and its plants gathered (forest_tools.gd), and its ancient roots, small sites and chests do something (forest_finds.gd).
##
## The land is forest_gen.gd's, laid by `lay_land` on a thread while the loading screen shows; forest_view.gd draws it and
## the Highlands' land_solid.gd stops you. Always day. The players are as in the Highlands: their size, pace and bars.

const Highlands := preload("res://scripts/highlands/highlands.gd")
const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const ForestView := preload("res://scripts/forest/forest_view.gd")
const ForestCharts := preload("res://scripts/forest/forest_charts.gd")
const ForestTools := preload("res://scripts/forest/forest_tools.gd")
const ForestFinds := preload("res://scripts/forest/forest_finds.gd")
const ForestFoes := preload("res://scripts/forest/foes/forest_foes.gd")
const Farm := preload("res://scripts/highlands/farm.gd")
const ForestYard := preload("res://scripts/forest/forest_yard.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const Woodcutter := preload("res://scripts/forest/woodcutter.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const ForestTrees := preload("res://scripts/forest/forest_trees.gd")
const CaveUi := preload("res://scripts/cave/cave_ui.gd")
const LandSolid := preload("res://scripts/highlands/land_solid.gd")
const Plain := preload("res://scripts/ui/plain.gd")

const TELL_NEAR := 70.0              # world units: this near a peg, a chest or a place's door its name shows
const FALLING := 26                  # flakes of ash on the screen over scorched ground
static var LAB_COINS := 100          # everybody has at least so many coins to spend here; none go home with them

var number := 1                      # which forest
var map: ForestMap
var land: ForestView
var solid
var charts
var ui: CaveUi                       # prompts, and the line at the top (charts.gd asks it, too)
var tools: ForestTools
var finds: ForestFinds
var foes: ForestFoes
var farm: Farm                       # the wee farm, as in the Highlands (scripts/highlands/farm.gd); not kept, like the rest here
var yard: ForestYard                  # iron, to try out by the way in
var yard_at: Array = []               # (where its things stand)
var owned: Array = []                 # per player: the part ids they can use there
var done_here := ["twice"]            # what counts as done in this world, for its smelter (stations.gd `done_here`)
var brought: Array = []              # what each player came with: {weapon, stowed, hand: their tools and pack, coins}, or {}
var herbalist: Herbalist
var woodcutter: Woodcutter
var purse: Purse                     # the lab's, in the place of the Highlands' loot.gd
var ash: CPUParticles2D
var words: Label


## Who is playing in `from`, the game the lab was open in: how they look, and the weapons they carry.
func bring(from) -> void:
	for i in from.players.size():
		var who: Dictionary = from.looks_of(i)
		given_looks.append(who)
		brought.append({"weapon": from.builds[i].get_data(), "stowed": (from.builds[i].stowed as Dictionary).duplicate(true),
			"hand": from.tools.hand_data(i).duplicate(true) if from.get("tools") != null else {}, "owned": from.owned[i] if "owned" in from else null,
			"coins": int(from.loot.purses[i].coins) if from.get("loot") != null else 0})


func look_of(i: int) -> Dictionary:
	return given_looks[i].get("look", {}) if i < given_looks.size() else {}


func lay_land() -> void:
	map = ForestGen.make(number)
	yard_at = ForestYard.lay(map)


func _ready() -> void:
	randomize()
	if not Net.online():
		Sim.shuffle()
	HudScript.new_look = true
	Art.solid_backings = true
	PlayerScript.SIZE = Highlands.PLAYER_SIZE
	PlayerScript.PACE = Highlands.PLAYER_PACE
	if map == null:
		lay_land()
	ForestTrees.know()
	_make_world()
	_add_players(map.spawn * TILE)
	rig.set_limits(Rect2(Vector2(map.region.position) * TILE, Vector2(map.region.size) * TILE), 0.0)
	rig.snap()
	foes = ForestFoes.new()
	foes.plan_for(map)
	land = ForestView.new()
	land.map = map
	land.world = world
	land.rig = rig
	land.players = players
	add_child(land)
	solid = LandSolid.new()
	land.solid = solid
	add_child(solid)
	solid.setup(map, players, world.get_world_2d().space)
	solid.settle()
	for i in players.size():
		players[i].face_dir = Vector2.UP
		players[i].light.enabled = false      # (it is daylight here)
		_arm(i)
	can_swap = true
	_make_ui()
	hud.mode = "highlands"                    # (its look; there is nothing of the Highlands' here to show)
	build_menu.hotkey = false
	_make_tools()
	_make_map()
	_make_ash()
	_make_words()


func _arm(i: int) -> void:
	var its: Dictionary = brought[i] if i < brought.size() else {}
	if its.is_empty():
		builds[i].load_test("D")
		builds[i].stowed["bow"] = SwingBuild.TEST_BOW.duplicate(true)
	else:
		builds[i].stowed = its["stowed"]
		builds[i].set_data(its["weapon"])
		builds[i].changed.emit()
	var parts = its.get("owned")
	var kit: Dictionary = (builds[i].stowed as Dictionary).duplicate()
	kit[builds[i].weapon()] = builds[i].get_data()
	owned.append((parts as Array).duplicate() if parts is Array else SwingBuild.kit_owned(kit))
	ahead_all.call_deferred(i)


## What each player has on their belt and in their pack came with them; what they do with it here is not kept.
func _make_tools() -> void:
	ui = CaveUi.new()
	add_child(ui)
	ui.cam = rig.camera
	ui.covered = func(): return screen_open() or pause_menu.is_open()
	tools = ForestTools.new()
	tools.game = self
	tools.map = map
	tools.land = land
	tools.players = players
	add_child(tools)
	for i in players.size():
		players[i].input.tools = true
		if i < brought.size() and not (brought[i].get("hand", {}) as Dictionary).is_empty():
			tools.set_hand_data(i, brought[i]["hand"])
		if ForestFinds.LAB_AXE > 0:
			tools.hands[i].belt["axe"] = "iron"
	finds = ForestFinds.new()
	finds.game = self
	finds.map = map
	finds.land = land
	finds.tools = tools
	finds.ui = ui
	finds.players = players
	add_child(finds)
	finds.setup()
	_make_foes()
	farm = Farm.new()
	farm.game = self
	farm.map = map
	farm.land = land
	farm.tools = tools
	farm.players = players
	farm.world = world
	add_child(farm)
	farm.setup()
	tools.farm = farm
	_make_folk()
	_make_yard()


## Iron, to try out (scripts/forest/forest_yard.gd).
func _make_yard() -> void:
	build_menu.sandbox = false
	yard = ForestYard.new()
	yard.game = self
	yard.map = map
	yard.land = land
	yard.tools = tools
	yard.players = players
	add_child(yard)
	yard.setup(yard_at)


## Who lives here (scripts/forest/foes/). A player who falls wakes at the way in: nothing is lost, the forest is the lab's.
func _make_foes() -> void:
	foes.game = self
	foes.world = world
	foes.players = players
	add_child(foes)
	foes.setup()
	foes.nav.looks = land.looks


## The herbalist and the woodcutter, and the lab's coins.
func _make_folk() -> void:
	purse = Purse.new()
	purse.game = self
	for i in players.size():
		purse.purses.append({"coins": maxi(int(brought[i].get("coins", 0)) if i < brought.size() else 0, int(LAB_COINS))})
	herbalist = Herbalist.new()
	woodcutter = Woodcutter.new()
	woodcutter.land = land
	woodcutter.foes = foes
	for one in [herbalist, woodcutter]:
		one.game = self
		one.map = map
		one.world = world
		one.players = players
		one.tools = tools
		one.ui = ui
		one.loot = purse
		add_child(one)
		one.setup()
		finds.its.append_array(one.uses)


## Is a screen open over the game on this computer? (net.gd `screen_up`)
func screen_open() -> bool:
	return build_menu.is_open or charts != null and charts.is_open or _in_a_shop()


## At the herbalist's, the woodcutter's, or one of the yard's screens.
func _in_a_shop() -> bool:
	return herbalist != null and herbalist.shop.is_open or woodcutter != null and woodcutter.shop.is_open or yard != null and yard.open()


## The weapon swapped to is in the hand (as in the Highlands).
func swap_weapon(i: int, to := "") -> void:
	super(i, to)
	if tools != null and to == "":
		tools.hold_weapon(i)


func ground_under(p) -> String:
	return Footsteps.on_land(map, p.global_position, null, {})


func _make_map() -> void:
	charts = ForestCharts.new()
	charts.game = self
	charts.map = map
	charts.players = players
	charts.rig = rig
	charts.can_swap = true
	charts.swap_tapped.connect(_stick_tapped)
	add_child(charts)


## Ash drifts down where the forest is scorched, thicker the nearer the Ashen Fields.
func _make_ash() -> void:
	ash = CPUParticles2D.new()
	ash.amount = FALLING
	ash.lifetime = 9.0
	ash.preprocess = 9.0
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(620, 40)
	ash.direction = Vector2(0.35, 1.0)
	ash.spread = 14.0
	ash.gravity = Vector2.ZERO
	ash.initial_velocity_min = 44.0
	ash.initial_velocity_max = 78.0
	ash.scale_amount_min = 1.6
	ash.scale_amount_max = 3.2
	ash.color = Color(0.62, 0.59, 0.56, 0.8)
	ash.z_index = 40
	add_child(ash)


func _make_words() -> void:
	words = Label.new()
	words.add_theme_font_override("font", Plain.font_of("text"))
	words.add_theme_font_size_override("font_size", 16)
	words.add_theme_color_override("font_color", Plain.CREAM)
	words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	words.add_theme_constant_override("outline_size", 6)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.size = Vector2(300, 24)
	fx_layer.add_child(words)


func _exit_tree() -> void:
	HudScript.new_look = false
	HudScript.covered = false
	Art.solid_backings = false
	PlayerScript.SIZE = 1.0
	PlayerScript.PACE = 1.0
	for p in players:
		if is_instance_valid(p):
			p.input.tools = false


func _physics_process(delta: float) -> void:
	solid.tick()
	_tick_speech(delta)
	_tick_players()
	# (Online nothing waits for one player's screen, or the two games would part: session.gd holds its owner still.)
	var busy: bool = not Net.online() and (charts.is_open or build_menu.is_open or screen_open()) or ui.busy() and ui.whose < 0
	map.age += delta
	tools.tick(delta, busy)
	farm.tick(delta)
	finds.tick(delta, busy)
	foes.tick(delta)
	herbalist.tick(delta)
	woodcutter.tick(delta)
	yard.tick(delta)
	if int(map.age / 2.0) != int((map.age - delta) / 2.0):
		tools.grow_back()
	charts.allowed = not build_menu.is_open and not ui.busy_for(Net.me()) and not _in_a_shop()
	if not Net.online() and screen_open():
		return
	if Input.is_physical_key_pressed(KEY_B) and Input.is_action_just_pressed("swap_weapon"):
		swap_weapon(0)


## A line of speech is put away by a press, and whoever it is said to stands still for it; that press does nothing else (as
## in the Highlands: highlands.gd).
func _tick_speech(delta: float) -> void:
	var pressed := false
	for i in players.size():
		var inp = players[i].input
		if (ui.whose < 0 or ui.whose == i) and (inp.attack_pressed or inp.interact_pressed or inp.using_pad and inp.dash_pressed):
			pressed = true
	var had: Array = range(players.size()).map(func(i): return ui.busy_for(i))
	ui.advance(pressed, delta)
	for i in players.size():
		players[i].frozen = ui.busy_for(i) or had[i]
		if had[i] and not ui.busy_for(i):
			players[i].need_release = true


func _process(_delta: float) -> void:
	var see: Rect2 = rig.view_rect()
	ash.global_position = see.position + Vector2(see.size.x * 0.4, -60)
	var t := Vector2i((see.get_center() / TILE).floor())
	ash.emitting = map.region.has_point(t) and map.burn[ForestMap.key(t.x, t.y)] > 40
	_say_what_is_near()


## The name of what the first player stands by.
func _say_what_is_near() -> void:
	var best := TELL_NEAR
	words.text = ""
	for c in land.chunks.values():
		for n: Node2D in c["node"].get_children():
			var far: float = n.global_position.distance_to(player.global_position) if n.has_meta("says") else INF
			if far < best:
				best = far
				words.text = n.get_meta("says")
				words.position = n.global_position + Vector2(-150, -64)


## A tile has been dug (tools.gd): was it the wall of a room shut in the rock? Then the whole of it is open.
func dug_at(tile: Vector2i) -> void:
	var v := map.veil_at(tile.x, tile.y)
	if v < 0:
		return
	map.unveil(v)
	var tiles := Array(map.veils[v]["tiles"]).map(func(i): return ForestMap.tile(i))
	for t: Vector2i in tiles:
		land.changed(t)
		foes.nav.tile_changed(t)
	land.dug(tiles)
	land.stand_new(land.things.peg(map.spots[map.veils[v]["spot"]]))


func net_state() -> Array:
	return super() + finds.net_state() + farm.net_state() + foes.net_state() + yard.net_state() + herbalist.net_state() + woodcutter.net_state() + purse.purses.map(func(p): return p["coins"]) + [map.things.size(), map.age, map.dug.size(), map.opened.size(), map.picked.size()]


func net_command(i: int, cmd: Array) -> bool:
	if str(cmd[0]) == "act" and cmd.size() == 4 and cmd[3] is Array and i >= 0 and i < players.size():
		Net.acted(net_system(str(cmd[1])), i, str(cmd[2]), cmd[3])
		return true
	return super(i, cmd)


## The systems a screen may ask something of, by their NET_NAME.
func net_system(what: String) -> Object:
	return {"herbalist": herbalist, "woodcutter": woodcutter, "stations": yard.stations}.get(what)


## A tap of a controller's right stick: that player's other weapon.
func _stick_tapped(device: int) -> void:
	for i in players.size():
		var inp = players[i].input
		if (inp.kind == "pad" and inp.device == device) or inp.kind == "any":
			swap_weapon(i)
			return


## What the Highlands' loot.gd is to somebody who sells: everybody's coins, and a line at the top of the screen.
class Purse extends RefCounted:
	var game
	var purses: Array = []               # [{coins}], one a player

	func say(line: String) -> void:
		game.finds.say(line)
