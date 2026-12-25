extends SceneTree
## Checks for the rule that the role trees open once the smith has his journal (scripts/highlands/banners.gd), which
## waits behind a lab switch: what is shut and what is not, how it opens, who can never be locked out, the forge's row,
## the goal, the forge room's banners, two players, and a saved world.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_banners.gd [-- only=off|shut|open|free|two]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Banners := preload("res://scripts/highlands/banners.gd")
const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Save := preload("res://scripts/save.gd")
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_banners_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	for i in players:
		g.inputs.append(PlayerInput.make("script"))
	g.world_seed = WORLD
	g.world_save = save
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
	_check(Banners.ON == 0.0, "the switch is off until the banners are drawn")
	for part in ["off", "shut", "open", "free", "two"]:
		if only == "" or only == part:
			Banners.ON = 0.0 if part == "off" else 1.0
			await call("_" + part)
	Banners.ON = 0.0
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## The words beside the forge's "Role trees" row and what a press on it says.
func _press_trees(g) -> String:
	g.hall.view = "hall"
	g.hall.row = g.hall.rows().find("Role trees")
	g.hall.confirm()
	return str(g.hall.note)


func _off() -> void:
	var g = await _game()
	var lv = g.levels
	lv.level = 1
	_check(g.watchpost.ok() and g.watchpost.journal == "", "(a land with the Watchpost, its journal not found)")
	_check(not lv.banners.shut() and not lv.banners.hang() and lv.banners.aim() == "" and lv.banners.why() == "", "the switch off: the trees are open and nothing speaks of it")
	_check(lv.learn(0, "challenge") == "" and lv.perks[0] == ["challenge"], "and a point can be spent")
	await _end(g)


func _shut() -> void:
	var g = await _game()
	var lv = g.levels
	var b = lv.banners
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
	_check(_press_trees(g).contains("journal") and g.hall.view == "hall" and g.hall.is_open, "the row says what is missing (\"%s\")" % g.hall.note)
	await _frames(2)
	g.loot.purses[0].memory = 2000
	g.hall.row = 0
	g.hall.ask("pour", "", func(got): g.hall._poured_in(got))
	_check(lv.level > 3 and g.hall.note.contains("kept for the role trees") and str(g.hall.rows()[g.hall.row]) != "Role trees", "a new level's point is kept, and it says so (\"%s\")" % g.hall.note)
	g.hall.close()
	# The goal.
	_check(goal == "Follow the smoke on the horizon." and g.folk.aim() == goal, "the goal goes on being Pip while he is not here")
	_check(g.folk.quests().any(func(q): return q["id"] == "banners"), "but the list of quests has it")
	g.folk.pip = 3
	g.folk.kept_open = true
	_check(g.folk.aim() == "Search the old watchtower after dark.", "then the goal is the watchtower (\"%s\")" % g.folk.aim())
	_check(g.folk.aim_lines().size() <= 2, "in two lines")
	g.watchpost.journal = "desk"
	_check(g.folk.aim() == "Take the journal from the watchtower's desk." and g.folk.aim_lines().size() <= 3 and b.why().contains("desk"), "then its desk")
	g.watchpost.take_journal(0)
	g.ui.card_title = ""
	_check(g.folk.aim() == "Bring the smith his journal." and b.why().contains("Bring") and b.shut(), "then the smith")
	# A saved world is as shut as it was, and the journal still with whoever has it.
	var data: Dictionary = g._world_now().duplicate(true)
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	var level: int = lv.level
	await _end(g)
	g = await _game(1, data)
	_check(g.levels.banners.shut() and g.levels.level == level, "opened again it is as shut as it was")
	await _end(g)


func _open() -> void:
	var g = await _game()
	var lv = g.levels
	lv.level = 1
	# No banners in the forge room yet.
	g._use_forge(0)
	await _frames(40)
	var room = g.room
	room.doubles[0].global_position = ForgeRoom.BANNERS * 32.0
	room.doubles[0].reset_physics_interpolation()
	await _frames(3)
	_check(room._is_floor(int(ForgeRoom.BANNERS.x), int(ForgeRoom.BANNERS.y)) and (room.doubles[0].global_position as Vector2).distance_to(ForgeRoom.BANNERS * 32.0) < 6.0, "(where you would stand is floor, and free)")
	_check(room.spot_of(0) < 0, "no banners hang in the forge room")
	room.clear()
	await _frames(3)
	# The journal comes home.
	var p = g.players[0]
	g.watchpost.journal = "desk"
	g.watchpost.take_journal(0)
	g.ui.card_title = ""
	p.global_position = g.folk.smith_home() + Vector2(0, 12)
	await _frames(4)
	var stones: int = g.tools.bag_of(0).count("passive_blank")
	_check(g.watchpost.give_journal(0) and not lv.banners.shut() and lv.banners.hang(), "the smith has his journal: they are open")
	_check(g.tools.bag_of(0).count("passive_blank") == stones + 1, "and his stone is given as ever")
	await _frames(10)
	_check(g.ui.talking() and str(g.ui.lines).contains("my hand") and g.loot.said != Banners.HUNG, "he says his own words first")
	for k in 900:
		if not g.ui.talking():
			break
		p.input.interact_pressed = k % 20 == 0
		await physics_frame
	p.input.interact_pressed = false
	await _frames(3)
	_check(g.loot.said == Banners.HUNG, "then the line about the banners")
	g.loot.said = ""
	await _frames(30)
	_check(g.loot.said == "", "once")
	_check(g.forge_words(0).contains("1 point to spend"), "the door calls again (\"%s\")" % g.forge_words(0))
	# The banners.
	g._use_forge(0)
	await _frames(40)
	room.doubles[0].global_position = ForgeRoom.BANNERS * 32.0
	room.doubles[0].reset_physics_interpolation()
	await _frames(3)
	_check(g.ui.prompts.size() == 1 and str(g.ui.prompts[0]["text"]) == "Role trees", "at the banners, their prompt")
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await physics_frame
	_check(g.hall.is_open and g.hall.view == "trees", "they open the trees straight away")
	_check(g.hall.perk_on() != "" and lv.learn(0, "challenge") == "", "and the point is spent")
	g.hall.go_back()
	_check(not g.hall.is_open, "back leaves them, not to the forge's rows")
	await _frames(3)
	g._open_hall(0)
	_press_trees(g)
	_check(g.hall.view == "trees", "the forge's own row opens them too")
	g.hall.go_back()
	_check(g.hall.is_open and g.hall.view == "hall", "and there back is the forge's rows")
	g.hall.close()
	var data: Dictionary = g._world_now().duplicate(true)
	data.merge({"seed": WORLD, "land": WorldGen.GEN}, true)
	await _end(g)
	# A world where he already has it: open at once, with no news of it.
	g = await _game(1, data)
	await _frames(20)
	_check(g.levels.banners.hang() and not g.levels.banners.shut() and g.loot.said != Banners.HUNG, "a world where he has had it is open at once, and nothing is said")
	await _end(g)


## Nobody is ever locked out.
func _free() -> void:
	var g = await _game()
	var b = g.levels.banners
	_check(b.shut(), "(shut)")
	var post: Dictionary = g.watchpost.plan
	g.watchpost.plan = {}
	_check(not b.shut() and not b.hang() and b.aim() == "", "a land without the Watchpost: open from the start")
	g.watchpost.plan = {"ok": false}
	_check(not b.shut(), "or whose ruin found no room")
	g.watchpost.plan = post
	var smith = g.folk.smith
	g.folk.smith = null
	_check(not b.shut(), "or with no smith to take it")
	g.folk.smith = smith
	ForgeRoom.ON = 0.0
	_check(not b.shut(), "the old door, with no room to hang them in: open")
	ForgeRoom.ON = 1.0
	_check(b.shut(), "(and shut again)")
	await _end(g)


func _two() -> void:
	var g = await _game(2)
	var lv = g.levels
	lv.level = 2
	_check(lv.learn(0, "punish") != "" and lv.learn(1, "kindle") != "", "two players: shut for both")
	g.watchpost.journal = "desk"
	g.watchpost.take_journal(1)
	g.ui.card_title = ""
	_check(g.watchpost.give_journal(1) and lv.learn(0, "punish") == "" and lv.learn(1, "kindle") == "", "player two brings it, and it is open for both")
	await _end(g)
