extends SceneTree
## PERKS THROUGH A CHARACTER'S LIFE (test bot, overnight 25 December 2026; planning's list: "save, load, die and change
## worlds with perks"). The perks are the character's, the level is the world's (levels.gd `level`), so:
##   1. a level 15 world: the whole Striker and seven of the Mender learnt at the forge's own `learn`;
##   2. saved and opened again (the character's save and the world's): the same perks, all awake;
##   3. falling alone and waking at the forge: the perks stay, and a character saved while lying keeps them;
##   4. the same character in a new world (level 0) and in one of level 5: what is awake, points, nothing forgotten;
##   5. back to the first world: all fifteen awake again.
## godot --headless --path . --fixed-fps 60 -s tests/bot/perk_life.gd [-- out=<folder>]

const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Perks := preload("res://scripts/highlands/perks.gd")

var failed := 0
var passed := 0
var notes: Array = []
var out_dir := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  " + what)
	else:
		failed += 1
		print("FAIL  " + what)
	notes.append([ok, what])


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _game(character: Dictionary, world: Dictionary):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	g.characters = [character.duplicate(true)]
	if not world.is_empty():
		g.world_save = world.duplicate(true)
	root.add_child(g)
	await _frames(8)
	return g


func _leave(g) -> void:
	paused = false
	g.queue_free()
	await _frames(3)


func _run() -> void:
	var want: Array = Perks.TREE["striker"] + (Perks.TREE["mender"] as Array).slice(0, 7)
	# 1. Learnt in a level 15 world.
	var g = await _game({}, {})
	var lv = g.levels
	lv.level = 15
	var why_all: Array = []
	for id in want:
		var why: String = lv.learn(0, id)
		if why != "":
			why_all.append("%s: %s" % [id, why])
	_check(why_all.is_empty(), "the whole Striker and seven of the Mender learnt at level 15 %s" % str(why_all))
	_check(lv.points(0) == 0, "no points left (%d)" % lv.points(0))
	_check(lv.learn(0, Perks.TREE["mender"][7]) != "", "a sixteenth is refused: \"%s\"" % lv.learn(0, Perks.TREE["mender"][7]))
	var c: Dictionary = g._character_now(0)
	var w: Dictionary = g._world_now()
	w["seed"] = 424242
	_check(c.get("perks", []) == want, "the character's save holds the fifteen in order")
	_check(int(w.get("level", -1)) == 15 or int((w.get("levels", {}) as Dictionary).get("level", -1)) == 15 or str(w).find("\"level\": 15") >= 0, "the world's save holds level 15")
	await _leave(g)

	# 2. Opened again.
	g = await _game(c, w)
	lv = g.levels
	_check(lv.level == 15, "opened again: the world is level %d" % lv.level)
	_check(lv.perks[0] == want, "opened again: the same perks in the same order")
	_check(lv.awake(0).size() == 15, "opened again: %d of 15 awake" % lv.awake(0).size())
	var all_have := true
	for id in want:
		all_have = all_have and lv.has(0, id)
	_check(all_have, "opened again: every one of them works (has)")

	# 3. Falling alone.
	var p = g.players[0]
	g.loot.purses[0].memory = 100
	p.hp = 0.0
	p._fall()
	await _frames(1)
	_check(not p.is_down and p.global_position.distance_to(p.spawn_point) < 1.0, "alone, falling wakes them at the forge at once")
	var lying: Dictionary = g._character_now(0)
	_check(lying.get("perks", []) == want, "a character saved while lying keeps its perks")
	var n := 0
	while p.is_down and n < 60 * 40:
		await physics_frame
		n += 1
	_check(not p.is_down, "wakes again alone (%.1f s)" % (n / 60.0))
	_check(lv.perks[0] == want and lv.awake(0).size() == 15, "after waking: the perks are the same, all awake")
	notes.append([true, "Memory after falling: %d of 100 carried" % int(g.loot.purses[0].memory)])
	print("NOTE  Memory after falling: %d of 100 carried" % int(g.loot.purses[0].memory))
	c = g._character_now(0)
	await _leave(g)

	# 4. Another world.
	g = await _game(c, {})
	lv = g.levels
	_check(lv.perks[0] == want, "a new world: the character still has all fifteen (level %d)" % lv.level)
	_check(lv.awake(0).size() == mini(lv.level, 15), "a new world of level %d: %d awake" % [lv.level, lv.awake(0).size()])
	_check(lv.points(0) == 0, "a new world: no points to spend (%d)" % lv.points(0))
	_check(not lv.has(0, "execution") or lv.level >= 8, "a new world: the Striker's capstone sleeps")
	lv.level = 5
	await _frames(2)
	var awake5: Array = lv.awake(0)
	_check(awake5.size() == 5, "level 5: five awake %s" % str(awake5))
	print("NOTE  awake at level 5: %s" % str(awake5))
	notes.append([true, "awake at level 5: %s" % str(awake5)])
	var c2: Dictionary = g._character_now(0)
	_check(c2.get("perks", []) == want, "saved in the other world: nothing forgotten")
	await _leave(g)

	# 5. Back home.
	g = await _game(c2, w)
	lv = g.levels
	_check(lv.level == 15 and lv.perks[0] == want and lv.awake(0).size() == 15, "back in the first world: level %d, %d awake" % [lv.level, lv.awake(0).size()])
	await _leave(g)

	print("perk_life: %d passed, %d failed" % [passed, failed])
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("perk_life.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"passed": passed, "failed": failed, "notes": notes}, " "))
	quit(1 if failed > 0 else 0)
