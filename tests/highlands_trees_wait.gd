extends SceneTree
## Checks for the rule that the role trees open once the smith has his journal (scripts/highlands/trees_wait.gd), which
## has a lab switch: what is shut and what is not, how it opens, who can never be locked out, the forge's row, the goal,
## two players, and a saved world. It sets the switch itself, both ways,
## so it holds whichever way the game has it.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_trees_wait.gd [-- only=off|shut|open|free|older|two|told]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Trees := preload("res://scripts/ui/trees_page.gd")
const TreesWait := preload("res://scripts/highlands/trees_wait.gd")
const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Save := preload("res://scripts/save.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_trees_wait_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}, who: Array = []):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	for i in players:
		g.inputs.append(PlayerInput.make("script"))
	g.world_seed = WORLD
	g.world_save = save
	g.characters = who
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(8)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _run() -> void:
	await process_frame
	var as_it_is := [TreesWait.ON, ForgeRoom.ON]
	for part in ["off", "shut", "open", "free", "older", "two", "told"]:
		if only == "" or only == part:
			TreesWait.ON = 0.0 if part == "off" else 1.0
			ForgeRoom.ON = 0.0
			await call("_" + part)
	TreesWait.ON = as_it_is[0]
	ForgeRoom.ON = as_it_is[1]
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## The words beside the forge's "Role trees" row and a press on it.
func _press_trees(g) -> void:
	g.hall.view = "hall"
	g.hall.row = g.hall.rows().find("Role trees")
	g.hall.confirm()


func _off() -> void:
	var g = await _game()
	var lv = g.levels
	lv.level = 1
	_check(g.watchpost.ok() and g.watchpost.journal == "", "(a land with the Watchpost, its journal not found)")
	_check(not lv.trees_wait.shut() and lv.trees_wait.aim() == "" and lv.trees_wait.why() == "", "the switch off: the trees are open and nothing speaks of it")
	_check(lv.learn(0, "challenge") == "" and lv.perks[0] == ["challenge"], "and a point can be spent")
	await _end(g)


func _shut() -> void:
	var g = await _game()
	var lv = g.levels
	var b = lv.trees_wait
	var goal: String = g.folk.aim()
	_check(b.shut() and b.aim() == "" and b.quest().is_empty(), "shut, and with no point to spend nothing is said of it")
	lv.level = 3
	lv.perks[0] = ["challenge"]
	_check(lv.points(0) == 2 and lv.has(0, "challenge"), "the points are there, and a perk they had goes on working")
	_check(lv.learn(0, "unmoved") == b.why() and b.why() != "" and lv.perks[0] == ["challenge"] and lv.points(0) == 2, "nothing is learnt (\"%s\")" % b.why())
	g.loot.purses[0].memory = 500
	_check(not lv.forget(0) and lv.perks[0] == ["challenge"] and g.loot.purses[0].memory == 500, "nothing is forgotten, and nothing paid")
	_check(not g.forge_words(0).contains("to spend"), "the door does not call for points that cannot be spent (\"%s\")" % g.forge_words(0))
	g.loot.purses[0].memory = 0
	g._open_hall(0)
	_check(str(g.hall.rows()[g.hall.row]) != "Role trees", "nor does the forge's screen start on them")
	_press_trees(g)
	await _frames(2)
	_check(g.hall.view == "trees" and str(Trees.tells(g.hall, "unmoved", true)["lines"]).contains("journal"), "the trees can be read, and the tag says what is missing")
	_check(g.hall.rects.filter(func(r): return str(r[1]) != "perk").map(func(r): return r[1]) == ["back"], "there is nothing to press there but back")
	g.loot.purses[0].memory = 500
	g.hall.place = 1
	g.hall.confirm()
	g.hall.ask_forget()
	_check(lv.perks[0] == ["challenge"] and lv.points(0) == 2 and not g.hall.asking and g.hall.note == "", "A learns nothing and Y forgets nothing")
	g.hall.go_back()
	_check(g.hall.view == "hall" and g.hall.is_open, "(back to the forge's menu)")
	g.loot.purses[0].memory = 2000
	g.hall.row = 0
	g.hall.ask("pour", "", func(got): g.hall._poured_in(got))
	_check(lv.level > 3 and g.hall.note.contains("kept for the role trees") and str(g.hall.rows()[g.hall.row]) != "Role trees", "a new level's point is kept, and it says so (\"%s\")" % g.hall.note)
	g.hall.close()
	# The goal.
	_check(goal == "Follow the smoke on the horizon." and g.folk.aim() == goal, "the goal goes on being Pip while he is not here")
	_check(g.folk.quests().any(func(q): return q["id"] == "smiths_journal"), "but the list of quests has it")
	g.folk.pip = 3
	g.folk.kept_open = true
	_check(g.folk.aim() == "Find the smith's journal in the old watchtower.", "then the goal is the watchtower (\"%s\")" % g.folk.aim())
	_check(g.folk.aim_lines().size() <= 3, "in three lines at most")
	_check(b.row_words() == "The smith needs his journal", "the forge's row says what the smith lacks")
	_check(b.why().contains("lectern"), "and the forge says it is on its lectern")
	g.watchpost.take_journal(0)
	g.ui.card_title = ""
	_check(b.row_words() == "Bring the smith his journal", "and the forge's row asks for it (version 166)")
	_check(g.folk.aim() == "Bring the smith his journal." and b.why().contains("Bring") and b.shut(), "then the smith")
	# A saved world is as shut as it was, and the journal still with whoever has it.
	var data: Dictionary = g._world_now().duplicate(true)
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	var level: int = lv.level
	await _end(g)
	g = await _game(1, data)
	_check(g.levels.trees_wait.shut() and g.levels.level == level, "opened again it is as shut as it was")
	await _end(g)


## All of it on the forge's own menu.
func _open() -> void:
	var g = await _game()
	var lv = g.levels
	lv.level = 1
	await _hand_in(g, TreesWait.OPENED)
	g._use_forge(0)
	_check(g.hall.is_open and g.hall.view == "hall" and str(g.hall.rows()[g.hall.row]) == "Role trees", "the door opens the forge's menu, on the trees")
	_press_trees(g)
	_check(g.hall.view == "trees" and lv.learn(0, "challenge") == "", "they open there, and the point is spent")
	g.hall.go_back()
	_check(g.hall.is_open and g.hall.view == "hall", "back is the forge's menu")
	g.hall.close()
	var data: Dictionary = g._world_now().duplicate(true)
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	await _end(g)
	g = await _game(1, data)
	await _frames(20)
	_check(not g.levels.trees_wait.shut() and g.loot.said != TreesWait.OPENED, "a world where he has had it is open at once, and nothing is said")
	await _end(g)


## Player one brings the smith his journal: his words, his stone, then `line`, once.
func _hand_in(g, line: String) -> void:
	var lv = g.levels
	var p = g.players[0]
	g.watchpost.take_journal(0)
	g.ui.card_title = ""
	p.global_position = g.folk.smith_home() + Vector2(0, 12)
	await _frames(4)
	var stones: int = g.tools.bag_of(0).count("passive_blank")
	_check(g.watchpost.give_journal(0) and not lv.trees_wait.shut(), "the smith has his journal: they are open")
	_check(g.tools.bag_of(0).count("passive_blank") == stones + 1, "and his stone is given as ever")
	await _frames(10)
	_check(g.ui.talking() and str(g.ui.lines).contains("my hand") and g.loot.said != line, "he says his own words first")
	for k in 900:
		if not g.ui.talking():
			break
		p.input.interact_pressed = k % 20 == 0
		await physics_frame
	p.input.interact_pressed = false
	await _frames(3)
	_check(g.loot.said == line, "then the line about the trees (\"%s\")" % line)
	g.loot.said = ""
	await _frames(30)
	_check(g.loot.said == "", "once")
	_check(g.forge_words(0).contains("1 point to spend"), "the door calls again (\"%s\")" % g.forge_words(0))


## Nobody is ever locked out.
func _free() -> void:
	var g = await _game()
	var b = g.levels.trees_wait
	_check(b.shut(), "(shut)")
	var post: Dictionary = g.watchpost.plan
	g.watchpost.plan = {}
	_check(not b.shut() and b.aim() == "", "a land without the Watchpost: open from the start")
	g.watchpost.plan = {"ok": false}
	_check(not b.shut(), "or whose ruin found no room")
	g.watchpost.plan = post
	var smith = g.folk.smith
	g.folk.smith = null
	_check(not b.shut(), "or with no smith to take it")
	g.folk.smith = smith
	ForgeRoom.ON = 1.0
	_check(b.shut(), "with the forge room it is shut just the same")
	ForgeRoom.ON = 0.0
	await _end(g)


func _older() -> void:
	var g = await _game(1, {}, [{"perks": ["challenge", "punish", "sharp"]}])
	g.levels.level = 3
	var said := ""
	for k in 400:
		said = g.loot.said
		if said != "":
			break
		await physics_frame
	_check(said == Levels.BACK_WORDS_SHUT and g.levels.points(0) == 3 and g.levels.learn(0, "challenge") != "", "a character from the old trees has every point back, and is told they wait (\"%s\")" % said)
	g.loot.said = ""
	await _frames(500)
	_check(g.loot.said == "" and g._character_now(0)["point_told"] == true, "and that is their telling: nothing says it again")
	await _end(g)


func _two() -> void:
	var g = await _game(2)
	var lv = g.levels
	lv.level = 2
	_check(lv.learn(0, "punish") != "" and lv.learn(1, "kindle") != "", "two players: shut for both")
	g.watchpost.take_journal(1)
	g.ui.card_title = ""
	_check(g.watchpost.give_journal(1) and lv.learn(0, "punish") == "" and lv.learn(1, "kindle") == "", "player two brings it, and it is open for both")
	await _end(g)


## Why a first point waits, said once to a character (version 166): after the forge's screen is shut, never in a fight.
func _told() -> void:
	var g = await _game()
	var lv = g.levels
	await _frames(150)
	_check(g.loot.said == "", "no point yet: nothing is said")
	g._open_hall(0)
	g.loot.purses[0].memory = 200
	g.hall.row = 0
	g.hall.ask("pour", "", func(got): g.hall._poured_in(got))
	_check(lv.points(0) > 0, "a first point, poured at the forge")
	await _frames(400)
	_check(g.loot.said != TreesWait.WAITS and g._character_now(0)["point_told"] == false, "not under the forge's own screen, which says it itself")
	g.hall.close()
	_check(g.start_boss("wyrm") == "", "(a fight)")
	g.players[0].unhurt = true
	await _frames(30)
	for k in 1200:
		if g.loot.clock >= g.loot.said_until:
			break
		await physics_frame
	await _frames(120)
	_check(g.fight_near(0) and g.loot.said != TreesWait.WAITS, "nor in a fight")
	g.end_boss("wyrm")
	var n := 0
	while g.loot.said != TreesWait.WAITS and n < 1500:
		n += 1
		if g.ui.busy():                      # (a card is put away first, as anybody would)
			_check(g.loot.said != TreesWait.WAITS, "nor over a card") if n == 1 else null
			g.ui.advance(true, 1.0)
		await physics_frame
	_check(g.loot.said == TreesWait.WAITS and not g.fight_near(0), "then the line at the top says why it waits (\"%s\")" % g.loot.said)
	_check(lv.trees_wait.shut() and lv.points(0) > 0, "and the point is kept")
	g.loot.said = ""
	lv.level += 1
	await _frames(500)
	_check(g.loot.said == "", "once: the next point says nothing")
	var who: Dictionary = JSON.parse_string(JSON.stringify(g._character_now(0)))
	var data: Dictionary = g._world_now().duplicate(true)
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	await _end(g)
	g = await _game(1, data, [who])
	await _frames(500)
	_check(g.levels.points(0) > 0 and g.levels.trees_wait.shut() and g.loot.said != TreesWait.WAITS, "nor when the character comes back")
	await _end(g)
	# Somebody else's first point, with the journal in the bag.
	g = await _game(1, data, [{}])
	g.watchpost.take_journal(0)
	g.ui.card_title = ""
	for k in 1500:
		if g.loot.said == TreesWait.WAITS_TAKEN:
			break
		await physics_frame
	_check(g.loot.said == TreesWait.WAITS_TAKEN, "with the journal in the bag it says whom it is for (\"%s\")" % g.loot.said)
	await _end(g)
