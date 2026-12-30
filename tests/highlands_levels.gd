extends SceneTree
## Memory, the forge's levels, the role trees and what falling costs (version 45). Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_levels.gd
##
## With shots=/some/folder/ (needs a window, so leave out --headless) it saves 640x360 frames instead: the Memory
## bar, the forge's screen, a level gained, the role trees, the four signature perks at work, and a fall.
## "seed=123456" picks the world.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const MemoryCount := preload("res://tools/memory_count.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const Trees := preload("res://scripts/ui/trees_page.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Make := preload("res://scripts/foes/make.gd")
const Rock := preload("res://scripts/foes/rock.gd")
const Arrow := preload("res://scripts/arrow.gd")
const DamageNumber := preload("res://scripts/fx/damage_number.gd")
const Words := preload("res://scripts/fx/words.gd")
const Art := preload("res://scripts/art.gd")
const Hound := preload("res://scripts/foes/hound.gd")
const ScrapBrute := preload("res://scripts/foes/scrap_brute.gd")
const Slinger := preload("res://scripts/foes/slinger.gd")
const Guardian := preload("res://scripts/cave/guardian.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Save := preload("res://scripts/save.gd")
const Sim := preload("res://scripts/sim.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const PlayerScript := preload("res://scripts/player.gd")     # since version 56 the Highlands soften every blow by HURT_SHARE
const TILE := 32.0
const ROOT := "user://test_levels_saves"

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 424242


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	if shot_dir != "":
		await _shots()
		quit()
		return
	_art()
	_the_trees()
	await _forge()
	await _two_players()
	await _learning()
	await _falling()
	await _kill_credit()
	await _words_apart()
	await _ore_sense()
	await _screens()
	await _saved()
	print("%s  levelling: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, players := 1, foes := false, characters: Array = [], world := {}):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.characters = characters
	g.world_save = world
	g.world_seed = seed_value
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	g.watchpost.journal = "given"    # (the smith has had his journal: the wait for it is tests/highlands_trees_wait.gd's)
	return g


func _leave(g) -> void:
	if g.hall != null and g.hall.is_open:
		g.hall.close()
	paused = false
	g.queue_free()
	await _frames(3)


## An enemy of this kind standing still beside a player, with health to spare.
func _foe(g, kind: String, at: Vector2, elite := false):
	var e = Make.make(kind, elite)
	e.position = at
	g.world.add_child(e)
	e.max_hp = 99999.0
	e.hp = 99999.0
	return e


func _still(p) -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.hp = p.max_hp
	p.invuln = 0.0
	p.unhurt = false
	p.hurt_vel = Vector2.ZERO


## Holds the attack button, aimed at an enemy, until `until` says so (a whole chain, to its finisher, takes about
## a second and a half).
func _fight(p, e, until: Callable, most := 360) -> int:
	p.input.stick_aim = (e.global_position - p.global_position).normalized()
	p.input.attack_held = true
	var n := await _wait(until, most)
	p.input.attack_held = false
	await _frames(2)
	return n


# --- The pictures are there ---------------------------------------------------------------

func _art() -> void:
	for name in ["memory_frame", "memory_fill", "memory_empty", "level_badge", "memory_marker", "memory_marker_take", "level_up",
			"challenged", "spark", "spark_fade", "spark_take", "shimmer_tin", "shimmer_copper", "shimmer_chest",
			"emblem_warden", "emblem_striker", "emblem_mender", "emblem_delver", "sharp_glint", "warden_ring"]:
		_check(not ItemArt.find(name).is_empty(), "the art has \"%s\"" % name)
	_check(ItemArt.size("memory_frame") == Vector2(92, 9) and ItemArt.size("memory_fill") == Vector2(80, 4) and Levels.BAR_DROP == 8.0 and ItemArt.size("level_badge") == Vector2(15, 13), "the Memory bar and the roundel are the sizes the screen is laid out for")
	_check(ItemArt.size("memory_marker") == Vector2(16, 34) and ItemArt.origin("memory_marker") == Vector2(8, 31), "the marker stands on its origin")
	_check(ItemArt.size("challenged") == Vector2(24, 12) and ItemArt.origin("challenged") == Vector2(12, 11), "the mark over an enemy's head is measured a frame at a time")
	_check(ItemArt.size("sharp_glint") == Vector2(11, 11) and ItemArt.origin("sharp_glint") == Vector2(5, 5), "the Striker's glint sits on its middle")
	_check(ItemArt.size("warden_ring") == Vector2(165, 105) and ItemArt.origin("warden_ring") == Vector2(82, 52), "the Warden's ring stands on its middle (version 55)")
	_check(ItemArt.size("no_such_thing") == Vector2.ZERO and ItemArt.origin("no_such_thing") == Vector2.ZERO, "a picture there is not has no size")
	# Still what stood in the bag and the purse before.
	_check(ItemArt.size("memory_mote") == Vector2(7, 7) and not ItemArt.find("item_tin_ore").is_empty(), "the older sheets are still read")


# --- The trees, as the Bible has them -----------------------------------------------------

func _the_trees() -> void:
	_check(Perks.TREES == ["warden", "striker", "mender", "delver"], "four trees: Warden, Striker, Mender, Delver")
	var all := {}
	for tree in Perks.TREES:
		var list: Array = Perks.TREE[tree]
		_check(list.size() == 8, "the %s tree has eight perks" % tree)
		for k in list.size():
			var id := str(list[k])
			_check(Perks.known(id) and Perks.name_of(id) != id and Perks.text_of(id).length() > 20 and not all.has(id), "%s has a name and its words" % id)
			_check(Perks.tree_of(id) == tree and Perks.row_of(id) == int(Perks.ROWS[k]), "%s is in its tree, in row %d" % [id, int(Perks.ROWS[k])])
			all[id] = true
	_check(all.size() == 32 and Perks.PERKS.size() == 32, "32 perks in all")
	for id in Perks.BUILT:
		_check(Perks.known(id) and Perks.BUILT.count(id) == 1, "%s is in the trees, and in the list once" % id)
	for tree in Perks.TREES:
		_check(Perks.built(str(Perks.TREE[tree][0])), "the %s's signature is built" % tree)
	for id in Perks.PERKS:
		var words := "%s %s" % [Perks.name_of(id), Perks.text_of(id)]
		_check(not words.contains("Open") and not words.contains("Exposed"), "%s says nothing of Open enemies (they went with the old trees)" % id)
	for gone in ["sharp", "kill_rush", "expose", "plate", "rekindle", "forge_prophet"]:
		_check(not Perks.known(gone), "%s has left the trees" % gone)
	_check(Perks.why_not("close_call", [], 3) == "Needs Punish first." and Perks.why_not("close_call", ["punish"], 3) == "", "a built row-2 perk needs its signature first, and opens with it")
	_check(Perks.why_not("execution", ["punish", "close_call", "flank", "keep_the_chain", "hot_streak"], 3).begins_with("Needs 6 points") and Perks.why_not("execution", ["punish", "close_call", "flank", "keep_the_chain", "hot_streak", "third_wind"], 3) == "", "the Striker's capstone, Execution, after 6 Striker points")
	_check(Perks.row_of("ore_knowledge") == Perks.CAPSTONE and Perks.row_of("unbroken") == Perks.CAPSTONE and Perks.row_of("execution") == Perks.CAPSTONE and Perks.row_of("mending_runes") == Perks.CAPSTONE, "each tree ends in its capstone")
	# What can be learnt, and why not.
	_check(Perks.why_not("challenge", [], 1) == "", "a signature perk can be learnt with a point")
	_check(Perks.why_not("challenge", [], 0).begins_with("No point"), "not without one")
	_check(Perks.why_not("challenge", ["challenge"], 3) == "You have learnt this.", "not twice")
	_check(Perks.why_not("nothing", [], 3) == "There is no such perk." and not Perks.known(7) and not Perks.known(null), "not a perk there is not")
	for tree in Perks.TREES:
		for id in Perks.TREE[tree]:
			if not Perks.built(id):
				_check(Perks.why_not(id, [], 9).begins_with("Not built yet"), "%s is not built yet: it says so, and cannot be bought" % id)
	# Signatures from only two trees.
	_check(Perks.why_not("kindle", ["punish"], 3) == "" and Perks.why_not("ore_sense", ["punish", "kindle"], 3) == "You can only follow two trees, and yours are Striker and Mender.", "a third signature cannot be learnt")
	_check(Perks.signatures_in(["punish", "flank", "kindle"]) == ["striker", "mender"], "(whose they are)")
	# The shape of a tree, which holds for the perks still to come (tried as if every perk were built).
	_check(Perks.why_not("unmoved", [], 3, true) == "Needs Challenge first.", "row 2 needs the signature")
	_check(Perks.why_not("unmoved", ["challenge"], 3, true) == "", "and opens with it")
	_check(Perks.why_not("payback", ["challenge"], 3, true) == "Needs one perk from the row below first." and Perks.why_not("payback", ["challenge", "bodyguard"], 3, true) == "", "a row opens once you own one perk from the row above")
	_check(Perks.why_not("payback", ["challenge", "close_call", "punish"], 3, true) != "", "a perk of another tree does not open it")
	var five := ["challenge", "unmoved", "bodyguard", "payback", "rally"]
	_check(Perks.why_not("unbroken", five, 3, true) == "Needs 6 points in this tree first (you have 5).", "the capstone needs 6 points in its tree")
	var six := five + ["tempered"]
	_check(Perks.why_not("unbroken", six, 3, true) == "", "and can be learnt with them")
	_check(Perks.why_not("execution", six + ["unbroken", "punish", "close_call", "flank", "keep_the_chain", "hot_streak", "third_wind"], 3, true) == "Only one capstone is yours, and you have Unbroken.", "one capstone per character")
	_check(Perks.why_not("unbroken", six, 0, true).begins_with("No point"), "and every perk costs a point")
	_check(Perks.clean(["punish", "punish", 3, "nothing", null, "kindle"]) == ["punish", "kindle"] and Perks.clean("x") == [], "a saved list keeps the perks there are, each once, in order")
	_check(Perks.awake(["punish", "kindle", "ore_sense"], 2) == ["punish", "kindle"] and Perks.awake(["punish"], 0) == [] and Perks.awake(["punish"], 9) == ["punish"], "the first so many perks are awake as the forge has levels")
	_check(Perks.in_tree(["punish", "kindle", "flank"], "striker") == 2 and Perks.capstone_in(["punish", "mending_runes"]) == "mending_runes" and Perks.capstone_in(["punish"]) == "", "points in a tree and the capstone are counted")


# --- The forge's levels -------------------------------------------------------------------

func _forge() -> void:
	_check(is_equal_approx(Levels.need(0), 100.0) and is_equal_approx(Levels.need(1), 400.0) and is_equal_approx(Levels.need(4), 1300.0), "level 1 needs 100 Memory, and each level 300 more")
	_check(Levels.need(Levels.LEVEL_CAP) == 0.0 and Levels.LEVEL_CAP == 15, "level 15 is the last: two signatures and one capstone, so nobody can own more perks")
	var to_five := 0.0
	for n in 5:
		to_five += Levels.need(n)
	_check(is_equal_approx(to_five, 3500.0), "level 5 takes 3500 Memory in all")
	# The curve against the land (version 51): what lies on the way to Rattlecrown (tools/memory_count.gd).
	for w in [424242, 432161]:
		var sums: Dictionary = MemoryCount.world(w)
		var usual := MemoryCount.level_of(float(sums["usual"]))
		var straight := MemoryCount.level_of(float(sums["straight"]))
		_check(usual >= 4 and usual <= 6, "land %d: a usual run to Rattlecrown comes to about level 5 (%d Memory, level %d)" % [w, roundi(float(sums["usual"])), usual])
		_check(straight >= 3 and straight <= usual and float(sums["straight"]) < float(sums["usual"]) * 0.9, "land %d: going straight there comes to less (%d Memory, level %d)" % [w, roundi(float(sums["straight"])), straight])
		_check(MemoryCount.level_of(float(sums["all"])) < Levels.LEVEL_CAP - 4, "land %d: clearing the whole land once leaves levels for later zones (level %d)" % [w, MemoryCount.level_of(float(sums["all"]))])
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var purse = g.loot.purses[0]
	var p = g.players[0]
	_check(lv.level == 0 and lv.banked == 0.0 and lv.points(0) == 0 and (lv.perks[0] as Array).is_empty(), "a new world's squad is level 0, with nothing learnt")
	_check(p.roles == lv, "the player's perks hook into it")
	_check(lv.share(0) == 0.0 and lv.carried(0) == 0, "nothing carried: an empty bar")
	g.loot.give(0, "memory", 60, p.global_position)
	_check(lv.carried(0) == 60 and is_equal_approx(lv.share(0), 0.6), "60 of the 100 it needs: the bar is six tenths full")
	_check(lv.meter() == [0, 100], "the forge's meter reads 0 of 100")
	var got: Dictionary = lv.pour(0)
	_check(int(got["poured"]) == 60 and int(got["levels"]) == 0 and purse.memory == 0 and is_equal_approx(lv.banked, 60.0) and lv.level == 0, "poured in: the forge holds it, and you carry none")
	_check(lv.meter() == [60, 100] and is_equal_approx(lv.each_still(), 40.0), "the meter reads 60 of 100: 40 more")
	g.loot.give(0, "memory", 20, p.global_position)
	_check(is_equal_approx(lv.share(0), 0.5), "your bar is measured against what the forge still needs (20 of 40)")
	await _frames(2)
	_check(not bool(lv.was_full[0]), "(not full yet)")
	g.loot.give(0, "memory", 30, p.global_position)
	await _frames(2)
	_check(lv.share(0) == 1.0 and bool(lv.was_full[0]), "carrying enough for the level fills the bar")
	_check(g.forge_words(0).contains("enough for a level"), "and the cave mouth says so (\"%s\")" % g.forge_words(0))
	got = lv.pour(0)
	_check(int(got["levels"]) == 1 and int(got["from"]) == 0 and lv.level == 1 and is_equal_approx(lv.banked, 10.0) and purse.memory == 0, "the meter fills: the squad is level 1, and what was over is kept towards level 2")
	_check(lv.points(0) == 1 and lv.meter() == [10, 400], "a point to spend, and the meter reads 10 of 400")
	_check(g.loot.clock < g.loot.said_until and g.loot.said.contains("level 1"), "the screen says so (\"%s\")" % g.loot.said)
	_check(lv.rises.size() == 1, "and the level is seen to land on the player")
	_check(g.forge_words(0).contains("1 point to spend"), "the cave mouth says there is a point to spend (\"%s\")" % g.forge_words(0))
	_check(Levels.line_for(1) == Levels.FORGE_LINES[0] and Levels.line_for(6) == Levels.FORGE_LINES[5] and Levels.line_for(7) == Levels.FORGE_LINE_LATER and Levels.line_for(0) == Levels.FORGE_LINE_LATER, "the forge has a line for each of its first levels")
	# One pour can be worth several levels.
	g.loot.give(0, "memory", 390 + 700 + 50, p.global_position)
	got = lv.pour(0)
	_check(int(got["levels"]) == 2 and lv.level == 3 and is_equal_approx(lv.banked, 50.0) and lv.points(0) == 3, "a big pour is worth every level it fills (level %d, %.0f over)" % [lv.level, lv.banked])
	_check(lv.pour(0) == {"poured": 0, "levels": 0, "from": 3, "was": 50.0 / 1000.0}, "pouring nothing does nothing")
	# The last level: nothing more is taken.
	lv.level = Levels.LEVEL_CAP - 1
	lv.banked = 0.0
	g.loot.give(0, "memory", int(Levels.need(lv.level)) + 77, p.global_position)
	got = lv.pour(0)
	_check(lv.level == Levels.LEVEL_CAP and lv.banked == 0.0 and purse.memory == 77 and int(got["poured"]) == int(Levels.need(Levels.LEVEL_CAP - 1)), "at the last level, what is over comes back to you (%d)" % purse.memory)
	_check(int(lv.pour(0)["poured"]) == 0 and purse.memory == 77 and lv.share(0) == 0.0 and lv.meter() == [0, 0], "and the forge takes no more")
	# The bar on the screen.
	_check(is_equal_approx(g.hud.under_bar, Levels.BAR_DROP), "the health bar's neighbours make room for the Memory bar")
	var bar := Rect2(lv.bar_at(0), Vector2(92, 8))
	_check(bar.position.x == 10.0 and bar.position.y >= 7.0 + 11.0 and not bar.intersects(g.loot.purse_rect(0)), "the Memory bar is under the health bar, clear of the purse")
	_check(not Rect2(313, 4, 15, 13).intersects(Rect2(0, Highlands.NOTE_Y, 640, 14)), "the word \"Saved\" is under the squad's level, not on it")
	await _leave(g)


func _two_players() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var lv = g.levels
	_check(lv.squad() == 2 and lv.meter() == [0, 200], "with two players the forge needs twice as much: each one's share")
	g.loot.give(0, "memory", 100, g.players[0].global_position)
	g.loot.give(1, "memory", 40, g.players[1].global_position)
	_check(lv.share(0) == 1.0 and is_equal_approx(lv.share(1), 0.4), "each bar is measured against that player's own share")
	var got: Dictionary = lv.pour(0)
	_check(int(got["levels"]) == 0 and lv.level == 0 and lv.meter() == [100, 200], "one player's whole share fills half the meter")
	_check(is_equal_approx(lv.each_still(), 50.0) and is_equal_approx(lv.share(1), 0.8), "what is still needed is shared out again (50 from each)")
	g.loot.give(1, "memory", 60, g.players[1].global_position)
	got = lv.pour(1)
	_check(int(got["levels"]) == 1 and lv.level == 1 and lv.banked == 0.0, "the second player's share reaches the level")
	_check(lv.points(0) == 1 and lv.points(1) == 1, "everybody levels up at the same time: a point each")
	_check(lv.rises.size() == 2, "and it lands on both of them")
	_check(lv.bar_at(1).x == 640.0 - 10.0 - 92.0 and lv.bar_at(0).x == 36.0, "each bar is under its own health bar")
	_check(not Rect2(lv.bar_at(0), Vector2(92, 8)).intersects(g.loot.purse_rect(0)) and not Rect2(lv.bar_at(1), Vector2(92, 8)).intersects(g.loot.purse_rect(1)), "clear of both purses")
	await _leave(g)


# --- Points and perks ---------------------------------------------------------------------

func _learning() -> void:
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var purse = g.loot.purses[0]
	_check(lv.learn(0, "challenge").begins_with("No point"), "level 0: nothing can be learnt")
	lv.level = 2
	_check(lv.points(0) == 2 and lv.learn(0, "punish") == "" and lv.perks[0] == ["punish"] and lv.points(0) == 1, "a point buys a signature perk")
	_check(lv.has(0, "punish") and lv.has_p(g.players[0], "punish") and lv.any_has("punish") and not lv.has(0, "kindle"), "and it is awake")
	_check(lv.learn(0, "punish") == "You have learnt this." and lv.learn(0, "helping_hand") == "Needs Kindle first." and lv.points(0) == 1, "what cannot be learnt costs nothing")
	_check(lv.learn(0, "kindle") == "" and lv.points(0) == 0 and lv.learn(0, "ore_sense").begins_with("You can only follow two"), "you can take the signatures of two trees, a point each, until the points are spent")
	_check(g._character_now(0).get("perks") == ["punish", "kindle"], "the character knows its perks")
	# Forgetting costs Memory you carry.
	_check(lv.forget_cost(0) == 2 * int(Levels.FORGET_COST), "forgetting two perks costs twice the price of one (%d)" % lv.forget_cost(0))
	_check(not lv.forget(0) and (lv.perks[0] as Array).size() == 2, "without the Memory, nothing is forgotten")
	lv.banked = 150.0
	g.loot.give(0, "memory", 39, g.players[0].global_position)
	_check(not lv.forget(0) and is_equal_approx(lv.banked, 150.0), "what the forge holds does not pay for it")
	g.loot.give(0, "memory", 11, g.players[0].global_position)
	_check(lv.forget(0) and (lv.perks[0] as Array).is_empty() and purse.memory == 10 and lv.points(0) == 2, "with it, every perk is forgotten and the points are yours again (%d Memory left)" % purse.memory)
	_check(not lv.forget(0) and purse.memory == 10, "with nothing learnt there is nothing to forget")
	# A character who has learnt more than this world's forge has levels: the first so many are awake.
	lv.perks[0] = ["ore_sense", "punish", "kindle"]
	lv.level = 1
	_check(lv.awake(0) == ["ore_sense"] and lv.has(0, "ore_sense") and not lv.has(0, "punish") and lv.points(0) == 0, "in a world of a lower level the first perks you learnt are awake, and the rest sleep")
	lv.level = 3
	_check(lv.has(0, "punish") and lv.has(0, "kindle"), "and wake as that world's forge gains levels")
	_check(not lv.has(5, "punish") and lv.points(-1) == 0 and lv.learn(9, "punish") != "", "(nobody is nobody)")
	await _leave(g)


# --- Falling ------------------------------------------------------------------------------

func _falling() -> void:
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var p = g.players[0]
	var purse = g.loot.purses[0]
	var home: Vector2 = p.spawn_point
	# With nothing to lose, nothing is lost and nothing is said.
	_still(p)
	p.global_position = home + Vector2(120, 40)
	await _frames(2)
	p.take_damage(9999.0)
	await _frames(2)
	_check(lv.markers.is_empty() and purse.coins == 0 and purse.memory == 0 and g.loot.clock >= g.loot.said_until, "falling with nothing costs nothing")
	_check(p.global_position.distance_to(home) < 4.0 and p.hp == p.max_hp, "you wake at the cave mouth")
	# With Memory and coins.
	_still(p)
	g.loot.give(0, "memory", 81, p.global_position)
	g.loot.give(0, "coins", 37, p.global_position)
	p.global_position = home + Vector2(150, 60)
	await _frames(2)
	_still(p)
	var there: Vector2 = p.global_position
	p.take_damage(9999.0)
	await _frames(2)
	_check(purse.memory == 41 and purse.coins == 34, "falling: half your carried Memory stays behind (40 of 81), and a tenth of your coins is gone (3 of 37)")
	_check(lv.markers.size() == 1 and int(lv.markers[0]["memory"]) == 40 and (lv.markers[0]["at"] as Vector2).distance_to(there) < 6.0, "the Memory waits where you fell")
	_check(g.loot.clock < g.loot.said_until and g.loot.said.contains("40 Memory") and g.loot.said.contains("3 coins"), "the screen says what it cost (\"%s\")" % g.loot.said)
	_check(g._world_now().get("markers") == [[roundi(there.x), roundi(there.y), 40]], "the world keeps the marker")
	# Banked Memory is safe.
	lv.banked = 55.0
	_still(p)
	p.global_position = home + Vector2(-140, 50)
	await _frames(2)
	_still(p)
	p.take_damage(9999.0)
	await _frames(2)
	_check(is_equal_approx(lv.banked, 55.0) and purse.memory == 21 and lv.markers.size() == 2 and int(lv.markers[1]["memory"]) == 20, "what the forge holds is never lost; a second fall leaves a second marker")
	# Walk over it: it is yours again.
	_still(p)
	await _frames(int(Levels.MARKER_ARMS * 60.0))
	p.global_position = there + Vector2(0, -6)
	await _frames(3)
	_check(lv.markers.size() == 1 and purse.memory == 61, "walking over a marker gives its Memory back (%d)" % purse.memory)
	_check(lv.takes.size() == 1, "(and it is seen to go)")
	_check(g.loot.said.contains("40 Memory back"), "and the screen says so (\"%s\")" % g.loot.said)
	# A marker that has just been left cannot be taken at once.
	lv._marker(p.global_position, 5)
	await _frames(30)
	_check(lv.markers.size() == 2, "a marker cannot be taken in its first moments")
	await _frames(int(Levels.MARKER_ARMS * 60.0) - 20)
	_check(lv.markers.size() == 1 and purse.memory == 66, "and can after them")
	await _leave(g)
	# Anybody may take it.
	g = _game(424242, 2)
	await _frames(5)
	lv = g.levels
	var a = g.players[0]
	var b = g.players[1]
	g.loot.give(1, "memory", 30, b.global_position)
	_still(b)
	b.global_position = b.spawn_point + Vector2(160, 70)
	await _frames(2)
	_still(b)
	var fell_at: Vector2 = b.global_position
	b.take_damage(9999.0)
	await _frames(2)
	_check(b.is_down and lv.markers.is_empty(), "with a friend on their feet player 2 lies there first (role_trees.gd)")
	g.downed.left[1] = 0.01           # nobody comes
	await _frames(2)
	_check(lv.markers.size() == 1 and g.loot.purses[1].memory == 15 and g.loot.purses[0].memory == 0 and g.loot.said.begins_with("Player 2 fell"), "player 2 falls: their Memory waits (\"%s\")" % g.loot.said)
	await _frames(int(Levels.MARKER_ARMS * 60.0))
	a.global_position = fell_at
	await _frames(3)
	_check(lv.markers.is_empty() and g.loot.purses[0].memory == 15 and g.loot.purses[1].memory == 15, "a teammate can collect it")
	await _leave(g)


# --- Challenge (Warden) -------------------------------------------------------------------

## Whose kill it is in the Highlands: the player whose blow last landed, or the nearest one.
func _kill_credit() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var lv = g.levels
	var a = g.players[0]
	var b = g.players[1]
	var home: Vector2 = a.spawn_point
	a.global_position = home + Vector2(0, 60)
	b.global_position = home + Vector2(0, 260)
	await _frames(2)
	var e = _foe(g, "hound", a.global_position + Vector2(40, 0))
	e.rest = 99.0
	await _frames(2)
	a.last_kill_pos = Vector2.INF
	b.last_kill_pos = Vector2.INF
	b._hit_enemy(e, 5.0, Vector2.RIGHT, 0.0, 0.0, 0.0)
	_check(e.last_hit_by == b, "an enemy knows whose blow last landed on it")
	g.foes._on_died(e, 0, 0)
	_check(b.last_kill_pos == e.global_position and a.last_kill_pos == Vector2.INF, "its kill is that player's, though another stands nearer")
	e.last_hit_by = null
	g.foes._on_died(e, 0, 0)
	_check(a.last_kill_pos == e.global_position, "a kill nobody's blow made (a burn) is the nearest player's")
	e.queue_free()
	await _leave(g)
	await _frames(2)


## The words over heads never sit on each other (the project's review of version 54): a Warden's finisher on a
## cluster of hounds with a Payback, a Weak Point mark and a hound's word all at once.
func _words_apart() -> void:
	Words.SHOWN = 1      # (words over heads are a lab switch since version 114)
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var p = g.players[0]
	var home: Vector2 = p.spawn_point
	p.global_position = home + Vector2(0, 60)
	p.unhurt = true
	lv.level = 8
	lv.perks[0] = ["challenge", "unmoved", "bodyguard", "payback"]
	var foes: Array = []
	for at in [Vector2(40, 0), Vector2(50, 12), Vector2(46, -12)]:
		var e = _foe(g, "hound", p.global_position + at)
		e.stun_time = 99.0
		e.knock_resist = 0.0
		foes.append(e)
	await _frames(3)
	lv.finisher(p, foes)
	p._word_up("PAYBACK", Color.WHITE)
	p._label("MARKED", Color.WHITE)
	foes[1]._word("BLOCKED", Color.WHITE)
	p._label("+DODGE", Color.WHITE)
	var seen := {}
	var worst := 0
	for f in 50:
		await physics_frame
		worst = maxi(worst, Words.overlaps().size())
		for w in Words.live:
			if is_instance_valid(w) and w.visible:
				seen[str(w.text)] = true
	_check(worst == 0, "no two words over a group ever overlap (%d did)" % worst)
	_check(seen.has("CHALLENGED ×3") and not seen.has("CHALLENGED"), "a finisher that Challenges three hounds says so once: CHALLENGED ×3 (%s)" % str(seen.keys()))
	_check(seen.has("PAYBACK") and seen.has("MARKED") and seen.has("BLOCKED") and seen.has("+DODGE"), "and every other word still shows, in its turn (%s)" % str(seen.keys()))
	# One newly Challenged says it plainly; one already Challenged by the same player says nothing again.
	for e in foes:
		e.challenge_left = 0.0
	await _frames(60)
	lv.warden.rest[0] = 0.0
	lv.finisher(p, [foes[0]])
	await _frames(2)
	var plain := Words.live.filter(func(w): return is_instance_valid(w) and str(w.text) == "CHALLENGED").size()
	_check(plain == 1, "one hound Challenged: CHALLENGED, plainly")
	await _frames(60)
	lv.finisher(p, [foes[0]])
	await _frames(2)
	_check(Words.live.filter(func(w): return is_instance_valid(w) and str(w.text).begins_with("CHALLENGED")).is_empty(), "the same hound again: no second word")
	# A word that cannot find room for half a second is dropped, not left waiting for ever.
	for k in 6:
		p._label("WORD %d" % k, Color.WHITE)
	await _frames(2)
	var shown := Words.live.filter(func(w): return is_instance_valid(w) and str(w.text).begins_with("WORD")).size()
	_check(shown == Words.MOST, "six words at once over one player: %d shown, the rest wait (%d)" % [Words.MOST, shown])
	await _frames(int(Words.WAIT_MOST * 60.0) + 40)
	_check(Words.overlaps().is_empty(), "and still none overlap")
	for e in foes:
		e.queue_free()
	Words.SHOWN = 0
	await _leave(g)
	await _frames(2)


# --- Ore Sense (Delver) -------------------------------------------------------------------

func _ore_tiles_near(map: LandMap, at: Vector2, far: float) -> int:
	var n := 0
	var c := Vector2i(int(floorf(at.x)), int(floorf(at.y)))
	var r := int(ceilf(far))
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var k := map.kind(x, y)
			if (k == LandMap.TIN or k == LandMap.COPPER) and Vector2(x + 0.5, y + 0.5).distance_to(at) <= far:
				n += 1
	return n


func _ore_sense() -> void:
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var p = g.players[0]
	var map: LandMap = g.map
	# The nearest ore to the cave.
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(map.region.position.y, map.region.end.y):
		for x in range(map.region.position.x, map.region.end.x):
			var k := map.kind(x, y)
			if (k == LandMap.TIN or k == LandMap.COPPER) and Vector2(x, y).distance_to(Vector2(map.spawn)) < best_d:
				best_d = Vector2(x, y).distance_to(Vector2(map.spawn))
				best = Vector2i(x, y)
	_check(best.x >= 0, "(there is ore on this land)")
	p.global_position = (Vector2(best) + Vector2(0.5, 3.5)) * TILE
	await _frames(2)
	lv._sense()
	_check(lv.sensed.is_empty(), "without Ore Sense, nothing shimmers")
	lv.level = 1
	lv.perks[0] = ["ore_sense"]
	lv._sense()
	var want := _ore_tiles_near(map, p.global_position / TILE, Levels.ORE_SENSE_TILES)
	var ores: Array = lv.sensed
	_check(want > 0 and ores.size() == want, "with it, every ore tile near you shimmers through the rock (%d of %d)" % [ores.size(), want])
	_check(ores.all(func(s): return (map.kind(s[0].x, s[0].y) == LandMap.TIN) == (str(s[1]) == "tin") and Vector2(Vector2(s[0]) + Vector2(0.5, 0.5)).distance_to(p.global_position / TILE) <= Levels.ORE_SENSE_TILES), "tin as tin and copper as copper, and nothing farther than it sees")
	# The whole squad sees it: it is on the land, not on one player's screen. And it is looks only.
	var before := Sim.rng.state
	lv._sense()
	lv._process(0.6)
	_check(Sim.rng.state == before, "looking for ore rolls none of the game's dice")
	lv.level = 0
	lv._sense()
	_check(lv.sensed.is_empty(), "asleep, it shows nothing")
	await _leave(g)


# --- The forge's screens ------------------------------------------------------------------

func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)


func _screens() -> void:
	var g = _game(424242)
	await _frames(5)
	var lv = g.levels
	var hall = g.hall
	var p = g.players[0]
	_check(g.forge_words(0) == "Use the forge", "the cave mouth's prompt, with nothing to do there")
	var mouth: Array = g.interactables.filter(func(it): return str(it["text"]) == "Use the forge")
	_check(mouth.size() == 1 and mouth[0].has("words") and mouth[0]["words"].call(0) == g.forge_words(0), "(the cave mouth's words are asked for each player)")
	# The door opens the forge's screen, on the weapons while there is nothing else to do. (The room it led down into in
	# versions 150 to 162 is tests/highlands_forge_room.gd's.)
	g._use_forge(0)
	_check(hall.is_open and hall.view == "hall" and hall.who == 0 and paused and not g.build_menu.is_open and not g.room.anybody(), "the cave mouth opens the forge's screen, and the game stands still")
	_check(hall.row == 2, "with no Memory and no points it starts on the weapons")
	await _frames(12)
	hall.move(0, -2)
	hall.confirm()
	_check(lv.level == 0 and hall.note.contains("no Memory"), "giving nothing says so (\"%s\")" % hall.note)
	hall.go_back()
	_check(not hall.is_open and not paused, "back closes it, and the game goes on")
	await _frames(3)
	# With Memory: it starts on giving. Give: the level, the news, and on to the trees.
	g.loot.give(0, "memory", 130, p.global_position)
	var written: int = g.saves_written
	g._open_hall(0)
	_check(hall.row == 0, "carrying Memory, it starts on GIVE YOUR MEMORY")
	await _frames(12)
	await _key(KEY_S)
	_check(hall.row == 1, "the keys move through its rows")
	await _key(KEY_W)
	_check(hall.row == 0, "both ways")
	await _key(KEY_ENTER)
	_check(lv.level == 1 and g.loot.purses[0].memory == 0 and is_equal_approx(lv.banked, 30.0), "Enter on GIVE YOUR MEMORY pours it all in")
	_check(hall.note.contains("level 1") and not hall.pour.is_empty() and hall.row == 1, "the screen says the squad is level 1, and moves on to the trees (\"%s\")" % hall.note)
	await _frames(80)
	_check(hall.pour.is_empty(), "(the meter has run up)")
	hall.confirm()
	_check(hall.view == "trees" and hall.is_open, "ROLE TREES opens the trees")
	_check(hall.perk_on() == "challenge", "on the Warden's signature")
	await _key(KEY_D)
	_check(hall.tree == 1 and hall.perk_on() == "punish", "right is the next tree")
	await _key(KEY_W)
	_check(hall.place == 1 and hall.perk_on() == "close_call", "up is the next perk of it")
	hall.confirm()
	_check((lv.perks[0] as Array).is_empty() and hall.note == "Needs Punish first.", "a perk you cannot learn yet says why (\"%s\")" % hall.note)
	hall.move(2, 0)
	hall.confirm()
	_check(hall.perk_on() == "helping_hand" and (lv.perks[0] as Array).is_empty() and hall.note == "Needs Kindle first.", "nor can one of the next tree (\"%s\")" % hall.note)
	hall.move(-1, 0)
	hall.move(0, 1)
	_check(Trees.tells(hall, "punish", false).get("press", "") == "learn it, 1 point", "the tag says what a press does")
	hall.confirm()
	_check(lv.perks[0] == ["punish"] and lv.points(0) == 0 and Trees.tells(hall, "punish", false).get("head", "") == "Yours", "Enter learns the perk the cursor is on")
	hall.move(1, 0)
	hall.confirm()
	_check(lv.perks[0] == ["punish"] and hall.note.begins_with("No point"), "with no point left it says why not (\"%s\")" % hall.note)
	hall.move(-9, 0)
	_check(hall.tree >= 0 and hall.tree < 4 and hall.place == 0, "(the cursor stays on the trees)")
	hall.move(0, -99)
	_check(hall.place == 7, "(and on a tree)")
	# Forgetting: asked first, and only with the Memory.
	hall.ask_forget()
	_check(not hall.asking and hall.note.contains("costs 20 Memory"), "forgetting without the Memory says what it costs (\"%s\")" % hall.note)
	g.loot.give(0, "memory", 25, p.global_position)
	await _key(KEY_R)
	_check(hall.asking, "R asks before forgetting")
	hall.go_back()
	_check(not hall.asking and lv.perks[0] == ["punish"] and hall.view == "trees", "back keeps them")
	hall.ask_forget()
	hall.confirm()
	_check(not hall.asking and (lv.perks[0] as Array).is_empty() and g.loot.purses[0].memory == 5 and lv.points(0) == 1, "Enter forgets them, for the Memory")
	await _trees_by_mouse(g)
	hall.go_back()
	_check(hall.view == "hall" and hall.is_open, "back from the trees is the forge")
	hall.ask_forget()
	_check(not hall.asking, "(R does nothing there)")
	# Leaving saves... (this game is not a saved one: nothing is written, and nothing breaks)
	hall.row = 3
	hall.confirm()
	_check(not hall.is_open and not paused and g.saves_written == written, "LEAVE closes it")
	await _frames(3)
	# Weapons and runes: the forge screen there has always been.
	g._open_hall(0)
	hall.row = 2
	hall.confirm()
	_check(not hall.is_open and g.build_menu.is_open and g.forging == 0, "WEAPONS AND RUNES opens the weapon forge")
	g._open_hall(0)
	_check(not hall.is_open, "(the forge does not open one screen over the other)")
	g.build_menu.close()
	await _frames(3)
	_check(not g.build_menu.is_open and not paused, "and that closes as it always did")
	# Words that fit.
	hall.who = 0
	hall.note = ""
	for id: String in Perks.PERKS:
		var room := Trees.TAG.size.y - Trees.WORDS_Y - Trees.COUNTS_UP - 8.0
		var most := 0
		var whys: Array = [Perks.why_not(id, [], 0), Perks.why_not(id, [], 1), Perks.why_not(id, ["challenge", "ore_sense"], 0), Perks.why_not(id, ["ore_knowledge"] + Perks.TREE[Perks.tree_of(id)].filter(func(o): return o != id), 0),
			"The smith needs his journal first. It lies on a lectern in the old watchtower.", "Forgetting your 15 perks costs 300 Memory. You carry 299."]
		for why in whys:
			most = maxi(most, Trees.tag_lines(str(why)).size())
		var words: int = Trees.tag_lines(Perks.text_of(id)).size()
		_check(float(words + most) * 12.0 + 6.0 <= room, "the words of %s and why it is shut fit the tag (%d and %d lines)" % [id, words, most])
	for n in range(1, Levels.FORGE_LINES.size() + 1):
		_check(Plain.lines("\"" + Levels.line_for(n) + "\"", "text", hall.IN_W).size() <= 3, "the forge's line for level %d fits" % n)
	await _leave(g)
	# Two players: the one who used the forge has the screen.
	g = _game(424242, 2)
	await _frames(5)
	g._open_hall(1)
	_check(g.hall.is_open and g.hall.who == 1, "with two players, the screen is the one's who used the forge")
	var key := InputEventKey.new()
	var pad := InputEventJoypadButton.new()
	pad.device = 3
	_check(g.hall._mine(key) == (g.players[1].input.kind == "kbm") or g.players[1].input.kind == "script", "(their own controls drive it)")
	g.players[1].input.kind = "pad"
	g.players[1].input.device = 0
	_check(not g.hall._mine(key) and not g.hall._mine(pad), "another player's controls do not")
	pad.device = 0
	_check(g.hall._mine(pad), "(their controller does)")
	await _leave(g)


## The stones by mouse alone: a socket, the tag's line, the buttons' row. And their lights, which come up and go down softly.
func _trees_by_mouse(g) -> void:
	var hall = g.hall
	var lv = g.levels
	await _frames(3)
	var hit := func(what: String, c := 0, k := 0) -> Array:
		var got: Array = hall.rects.filter(func(r): return r[1] == what and r[2] == c and r[3] == k)
		return got[0] if not got.is_empty() else [Rect2(), ""]
	_check(hall.rects.filter(func(r): return r[1] == "perk").size() == 32, "every perk can be pointed at")
	hall.tree = 1
	hall.move(0, 99)
	_check(hall.perk_on() == "punish" and hall.note == "", "(on Punish)")
	await _frames(3)
	_check((hit.call("press")[0] as Rect2).size.x > 40.0 and (Trees.TAG as Rect2).encloses(hit.call("press")[0]), "the tag's \"learn it\" can be clicked")
	Trees.click(hall, hit.call("press"))
	_check(lv.perks[0] == ["punish"], "and that learns it")
	await _frames(1)
	var early: float = hall.tree_lights.get("punish", 0.0)
	await _frames(40)
	_check(early < 0.5 and hall.tree_lights.get("punish", 0.0) == 1.0, "its light comes up softly (%.2f, then %.2f)" % [early, hall.tree_lights.get("punish", 0.0)])
	_check(hit.call("press")[1] == "press" and not (Trees.TAG as Rect2).intersects(hit.call("press")[0]), "a perk that is yours has no line to click, and A is still in the row of buttons")
	g.loot.give(0, "memory", 20, g.players[0].global_position)
	Trees.click(hall, hit.call("forget"))
	await _frames(3)
	_check(hall.asking and hall.rects.map(func(r): return r[1]) == ["press", "back"], "FORGET ALL can be clicked, and asks: only yes and no are left to click")
	_check(hall.rects.all(func(r): return (Trees.SHEET as Rect2).encloses(r[0])) and not (hall.rects[0][0] as Rect2).intersects(hall.rects[1][0]), "and both stand on the question's own sheet, each with its button")
	Trees.click(hall, hit.call("press"))
	await _frames(1)
	var late: float = hall.tree_lights.get("punish", 0.0)
	await _frames(40)
	_check((lv.perks[0] as Array).is_empty() and late > 0.5 and hall.tree_lights.get("punish", 1.0) == 0.0, "the light goes down softly too (%.2f, then %.2f)" % [late, hall.tree_lights.get("punish", 1.0)])
	Trees.click(hall, hit.call("back"))
	_check(hall.view == "hall" and hall.is_open, "BACK can be clicked")
	hall.row = 1
	hall.confirm()
	_check(hall.view == "trees", "(and in again)")
	# A perk whose world's forge is lower than it was: yours, but asleep, without its light.
	lv.perks[0] = ["punish", "challenge"]
	hall.note = ""
	_check(Trees.tells(hall, "challenge", false).get("head", "") == "Yours, but asleep" and " ".join(Trees.tells(hall, "challenge", false)["lines"]).contains("only level 1"), "a perk this world's forge is too low for says so")
	lv.perks[0] = []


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
	var g = _game(0, 1, false, [who], where)
	await _frames(5)
	var lv = g.levels
	var p = g.players[0]
	_check(lv.level == 0 and (lv.perks[0] as Array).is_empty(), "(a new character in a new world)")
	g.loot.give(0, "memory", 100 + 400 + 700 + 45, p.global_position)
	var written: int = g.saves_written
	g._open_hall(0)
	await _frames(12)
	g.hall.confirm()
	_check(lv.level == 3 and is_equal_approx(lv.banked, 45.0), "(three levels and 45 over)")
	g.hall.row = 1
	g.hall.confirm()
	g.hall.confirm()
	g.hall.move(3, 0)
	g.hall.confirm()
	_check(lv.perks[0] == ["challenge", "ore_sense"], "(two perks learnt)")
	g.hall.go_back()
	g.hall.go_back()
	await _frames(3)
	_check(g.saves_written == written + 2, "leaving the forge saves the world and the character")
	# A fall leaves a marker, which the world keeps.
	g.loot.give(0, "memory", 60, p.global_position)
	p.global_position = p.spawn_point + Vector2(140, 66)
	await _frames(2)
	_still(p)
	var there: Vector2 = p.global_position
	p.take_damage(9999.0)
	await _frames(2)
	_check(g.save_now(), "(saved)")
	var on_disk := Save.read(Save.WORLDS, str(where["id"]))
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	_check(int(on_disk.get("level", -1)) == 3 and is_equal_approx(float(on_disk.get("banked", -1.0)), 45.0), "the world's file holds the squad's level and what the forge holds (%s, %s)" % [str(on_disk.get("level")), str(on_disk.get("banked"))])
	_check(on_disk.get("markers") is Array and (on_disk["markers"] as Array).size() == 1 and int(on_disk["markers"][0][2]) == 30, "and the Memory that waits where somebody fell (%s)" % str(on_disk.get("markers")))
	_check(me.get("perks") == ["challenge", "ore_sense"] and int(me.get("memory", -1)) == 30, "the character's file holds its perks and what it carries (%s, %s)" % [str(me.get("perks")), str(me.get("memory"))])
	await _leave(g)
	# The pick screen says so.
	_check(SavePick.world_words(on_disk).contains("Squad level 3") and SavePick.squad_level(on_disk) == 3 and SavePick.squad_level({"level": "x"}) == 0, "the pick screen shows a world's level (\"%s\")" % SavePick.world_words(on_disk))
	_check(SavePick.perk_words(me) == "2 perks" and SavePick.perk_words({"perks": ["punish"], "trees": 2}) == "1 perk" and SavePick.perk_words({}) == "", "and how many perks a character has")
	# Played again.
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(5)
	lv = g.levels
	_check(lv.level == 3 and is_equal_approx(lv.banked, 45.0) and lv.perks[0] == ["challenge", "ore_sense"] and lv.points(0) == 1, "played again: level 3, 45 in the forge, both perks, one point left")
	_check(lv.markers.size() == 1 and int(lv.markers[0]["memory"]) == 30 and (lv.markers[0]["at"] as Vector2).distance_to(there) < 6.0, "and the marker stands where it was left")
	written = g.saves_written
	g.save_now()
	_check(g.saves_written == written, "nothing is written again while nothing has changed")
	g.players[0].global_position = there
	await _frames(3)
	_check(lv.markers.is_empty() and g.loot.purses[0].memory == 60, "it can be taken straight away, in a later game")
	g.save_now()
	_check((Save.read(Save.WORLDS, str(where["id"])).get("markers") as Array).is_empty(), "and then the world's file has none")
	# What a save might hold that makes no sense is passed over.
	lv.set_world_data({"level": "high", "banked": [], "markers": "many"})
	_check(lv.level == 3 and is_equal_approx(lv.banked, 45.0), "a level that makes no sense is passed over")
	lv.set_world_data({"level": 99, "banked": 1.0e9, "markers": [[1, 2], "x", [3, 4, -5], [100.0, 200.0, 7]]})
	_check(lv.level == Levels.LEVEL_CAP and lv.banked == 0.0 and lv.markers.size() == 1 and int(lv.markers[0]["memory"]) == 7, "one that is too high is the last level; markers are read as far as they make sense")
	lv.set_world_data({"level": 2, "banked": 5000.0, "markers": []})
	_check(lv.level == 2 and lv.banked < Levels.need(2), "the forge never holds a whole level without having gained it")
	lv.set_perks_data(0, {"perks": ["kindle", "kindle", "crown", 4], "trees": 2})
	_check(lv.perks[0] == ["kindle"], "perks this game does not know are left out")
	lv.set_perks_data(0, {"perks": "all"})
	_check(lv.perks[0] == ["kindle"], "a perk list that makes no sense is passed over")
	lv.set_world_data({"level": 3, "banked": 45.0, "markers": []})
	lv.perks[0] = ["challenge", "ore_sense"]
	await _leave(g)
	# The same character in a new world: its perks go with it, but that world's forge is level 0.
	var other := Save.fresh(Save.WORLDS)
	other["seed"] = 515151
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], other)
	await _frames(5)
	lv = g.levels
	_check(lv.level == 0 and lv.perks[0] == ["challenge", "ore_sense"] and lv.awake(0).is_empty() and lv.points(0) == 0, "in a new world the character keeps its perks, asleep: the world's forge decides what is awake")
	g.loot.purses[0].memory = 0
	g.loot.give(0, "memory", 100, g.players[0].global_position)
	lv.pour(0)
	_check(lv.has(0, "challenge") and not lv.has(0, "ore_sense") and lv.points(0) == 0, "as that forge gains a level, the first perk wakes")
	await _leave(g)
	# A world whose land is made differently now: laid out again, but its level is kept. Its markers are not.
	var old_land := Save.read(Save.WORLDS, str(where["id"]))
	old_land["land"] = WorldGen.FITS_FROM - 1
	old_land["markers"] = [[100, 100, 9]]
	old_land["level"] = 3
	g = _game(0, 1, false, [Save.read(Save.CHARACTERS, str(who["id"]))], old_land)
	await _frames(5)
	_check(g.relaid and g.levels.level == 3 and g.levels.markers.is_empty(), "a world laid out again keeps its level, and loses the Memory that lay on its old land")
	await _leave(g)
	# A character and a world from before version 45.
	var old_me := Save.read(Save.CHARACTERS, str(who["id"]))
	old_me.erase("perks")
	var old_world := Save.read(Save.WORLDS, str(where["id"]))
	for key in ["level", "banked", "markers"]:
		old_world.erase(key)
	g = _game(0, 1, false, [old_me], old_world)
	await _frames(5)
	_check(g.levels.level == 0 and g.levels.banked == 0.0 and (g.levels.perks[0] as Array).is_empty() and g.levels.markers.is_empty() and not g.relaid, "a character and a world saved before there were levels play on: level 0, nothing learnt")
	await _leave(g)
	Save.root = old_root


# --- Pictures --------------------------------------------------------------------------------

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


## Frames while the game stands still (a screen is up): the pictures still have to be drawn.
func _idle(n: int) -> void:
	for i in n:
		await process_frame


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var g = _game(shot_seed)
	await _frames(10)
	var lv = g.levels
	var hall = g.hall
	var p = g.players[0]
	p.unhurt = true
	var home: Vector2 = p.spawn_point
	g.land.settle()
	# The Memory bar: empty, part full, full.
	await _frames(20)
	await _snap("01_bar_empty_level_0")
	g.loot.give(0, "memory", 45, p.global_position + Vector2(60, 20))
	await _frames(70)
	await _snap("02_bar_part_full")
	g.loot.give(0, "coins", 23, p.global_position + Vector2(-60, 20))
	g.loot.give(0, "memory", 60, p.global_position + Vector2(60, 20))
	await _frames(8)
	await _snap("03_enough_for_a_level")
	await _frames(70)
	p.global_position = home + Vector2(60, 50)
	await _frames(90)
	await _snap("04_bar_full")
	p.global_position = home
	await _frames(20)
	await _snap("04_cave_mouth_says_so")
	# The forge's screen.
	g._open_hall(0)
	await _idle(20)
	await _snap("05_forge_before_giving")
	hall.confirm()
	await _idle(14)
	await _snap("06_forge_pouring")
	await _idle(60)
	await _snap("07_forge_level_1")
	hall.confirm()
	await _idle(10)
	await _snap("08_trees_a_point_to_spend")
	hall.move(1, 0)
	hall.confirm()
	await _idle(10)
	await _snap("09_trees_punish_learnt")
	hall.move(0, 1)
	await _idle(300)
	await _snap("10_trees_close_call_built")
	hall.move(1, 0)
	await _idle(10)
	await _snap("10b_trees_mender_not_built_yet")
	hall.move(-1, 2)
	hall.move(2, 4)
	await _idle(10)
	await _snap("11_trees_delver_capstone")
	g.loot.give(0, "memory", 64, p.global_position)
	hall.ask_forget()
	await _idle(10)
	await _snap("12_forget_asked")
	hall.go_back()
	hall.go_back()
	await _idle(10)
	await _snap("13_forge_after")
	hall.go_back()
	await _frames(4)
	# The level lands on the player.
	lv.perks[0] = []
	lv.level = 0
	lv.banked = 0.0
	g.loot.purses[0].memory = 100
	p.global_position = home + Vector2(0, 70)
	await _frames(20)
	lv.pour(0)
	for n in 50:
		await physics_frame
		if n in [6, 18, 26, 34, 44]:
			await _snap("14_level_up_%02d" % n)
	await _frames(240)
	# (The perks at work are pictured by role_trees.gd.)
	lv.level = 4
	lv.perks[0] = ["ore_sense"]
	# Ore Sense.
	var map: LandMap = g.map
	var best := Vector2i(-1, -1)
	var best_n := 0
	for y in range(map.region.position.y + 6, map.region.end.y - 6, 3):
		for x in range(map.region.position.x + 6, map.region.end.x - 6, 3):
			if map.walkable(x, y) and Vector2(x, y).distance_to(Vector2(map.spawn)) < 60.0:
				var n := _ore_tiles_near(map, Vector2(x + 0.5, y + 0.5), 7.0)
				if n > best_n:
					best_n = n
					best = Vector2i(x, y)
	if best.x >= 0:
		p.global_position = (Vector2(best) + Vector2(0.5, 0.5)) * TILE
		g.rig.snap()
		lv.level = 0
		await _frames(40)
		g.land.settle()
		await _frames(5)
		await _snap("23_ore_without_ore_sense")
		lv.level = 4
		for n in 4:
			await _frames(31)
			await _snap("24_ore_sense_%d" % n)
	# Copper too.
	best = Vector2i(-1, -1)
	var best_d := INF
	for y in range(map.region.position.y + 6, map.region.end.y - 6):
		for x in range(map.region.position.x + 6, map.region.end.x - 6):
			if map.kind(x, y) == LandMap.COPPER:
				for step in [Vector2i(0, 3), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, -3), Vector2i(0, 5), Vector2i(5, 0), Vector2i(-5, 0)]:
					var t: Vector2i = Vector2i(x, y) + step
					if map.walkable(t.x, t.y) and Vector2(t).distance_to(Vector2(map.spawn)) < best_d:
						best_d = Vector2(t).distance_to(Vector2(map.spawn))
						best = t
	if best.x >= 0:
		p.global_position = (Vector2(best) + Vector2(0.5, 0.5)) * TILE
		g.rig.snap()
		await _frames(60)
		g.land.settle()
		await _frames(20)
		await _snap("25_ore_sense_copper")
	# A fall.
	lv.level = 1
	lv.banked = 30.0
	g.loot.purses[0].memory = 90
	g.loot.purses[0].coins = 40
	var there := home + Vector2(120, 150)
	p.global_position = there
	g.rig.snap()
	await _frames(30)
	g.land.settle()
	await _snap("26_before_the_fall")
	p.unhurt = false
	p.invuln = 0.0
	p.take_damage(9999.0)
	await _frames(40)
	await _snap("27_fell_woke_at_the_cave")
	p.unhurt = true
	p.global_position = there + Vector2(-70, 10)
	g.rig.snap()
	await _frames(100)
	g.land.settle()
	await _snap("28_the_marker")
	await _frames(13)
	await _snap("29_the_marker_later")
	p.global_position = there + Vector2(-8, 0)
	await _frames(4)
	await _snap("30_marker_taken")
	await _frames(14)
	await _snap("31_memory_flying_back")
	await _frames(60)
	await _snap("32_after")
	await _leave(g)
	# Two players.
	g = _game(shot_seed, 2)
	await _frames(10)
	g.land.settle()
	g.loot.give(0, "memory", 70, g.players[0].global_position)
	g.loot.give(1, "memory", 100, g.players[1].global_position)
	g.loot.give(1, "coins", 112, g.players[1].global_position)
	g.loot.give(1, "horn_bell", 1, g.players[1].global_position)
	g.levels.level = 2
	g.levels.banked = 40.0
	g.levels.perks[1] = ["kindle"]
	await _frames(120)
	await _snap("33_two_players")
	g._open_hall(1)
	await _idle(20)
	await _snap("34_two_players_forge")
	g.hall.row = 1
	g.hall.confirm()
	g.hall.move(2, 0)
	await _idle(10)
	await _snap("35_two_players_trees")
	await _leave(g)
