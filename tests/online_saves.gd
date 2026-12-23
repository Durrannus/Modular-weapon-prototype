extends "res://tests/online_lobby.gd"
## WHAT IS SAVED ONLINE, whatever happens (tests/online_saves.sh runs a pair of these, and starts a killed one again):
##   round 1   both are given things, the game saves; then the friend's game is made to differ on purpose. Both stop, go back
##             to the "Play online" screen, and go on from the last save.
##   round 2   what was given is there, what was tampered with is not; then the friend's game is killed in the middle.
##             The host is told, everything of theirs is saved. The friend starts the game again and gets back in.
##   round 3   as before; then the host's game is killed. The friend is told, their character is saved, and their game
##             keeps trying until the host is back.
##   round 4   as before; the host leaves, and plays on alone in the same world.
##   from=1..4     which round this copy begins at (a copy that was killed goes on at the next)

const OnlineSave := preload("res://scripts/net/online_save.gd")
const NOTES := {"host": 7, "join": 11}       # coins given each round

var round_ := 1


func _run() -> void:
	OnlineSave.EVERY = 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			round_ = int(a.substr(5))
	kept = _saved()
	_folder("when this copy started")
	await process_frame
	boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)
	await _frames(20)
	boot._show_online()
	await _frames(5)
	_wire()
	_press("Host a game" if role == "host" else "Join a game")
	await _until(func(): return is_instance_valid(boot.pick), 5.0, "the pick screen")
	await _frames(20)
	await _who()
	if role == "host":
		boot.pick.confirm(0)
	await _until(func(): return is_instance_valid(boot.online_menu), 8.0, "the lobby")
	await _frames(10)
	if role == "host":
		var f := FileAccess.open(out + "/code.txt", FileAccess.WRITE)
		f.store_string(Net.session.code())
		f.close()
	else:
		await _until(func(): return FileAccess.file_exists(out + "/code.txt"), 60.0, "the host's code")
		await create_timer(0.3).timeout
		boot.online_menu.address_box.text = FileAccess.get_file_as_string(out + "/code.txt")
		_press("Join")
	while round_ <= 4:
		await _round()
		round_ += 1
	_end()


func _wire() -> void:
	var s = Net.session
	s.port = port
	s.use_router = false
	if dump != "" and s.dump == null:
		s.dump = FileAccess.open(dump + ".from%d" % round_, FileAccess.WRITE)


## What the "test_..." commands do (on both computers, on the same tick).
func _ordered(i: int, cmd: Array) -> bool:
	var g = boot.game
	match str(cmd[0]):
		"test_coins": g.loot.purses[i].coins += int(cmd[1])
		"test_give": g.tools.bag_of(i).add(str(cmd[1]), int(cmd[2]))
		"test_stone": g.loot.forge_runes[g.loot._forge_name(i)] = ["leap"]
		"test_save": g.save_now()
		_: return false
	return true


func _round() -> void:
	var s = Net.session
	if role == "host":
		if not await _until(func(): return s.linked and not s.their_character.is_empty(), 90.0, "the friend in round %d" % round_):
			_end()
			return
		await _frames(30)
		_press("Play the Highlands together")
	var full := [false]          # (a friend who is back before the host's computer has given the old line up is asked to wait)
	if not await _until(func():
			if role == "join" and s.tries.any(func(t): return str(t["said"]) == "full"):
				full[0] = true
			return is_instance_valid(boot.game) and s.playing, 120.0, "the Highlands in round %d" % round_):
		_end()
		return
	if full[0]:
		print("ok   join: round %d: turned away while the old line was still being given up, and let in after it" % round_)
	var g = boot.game
	var me: int = Net.me()
	g.test_hook = _ordered
	s.local = PlayerInput.make("script")
	s.local.tools = true
	var guest: String = "guest_" + str((s.mine if me == 1 else s.their_character).get("uid", ""))
	_ok(str(g.characters[1].get("id", "")) == guest and guest.length() == 22, "round %d: the friend goes by their own number here (%s)" % [round_, g.characters[1].get("id", "")])
	var had := [(round_ - 1) * int(NOTES["host"]), (round_ - 1) * int(NOTES["join"])]
	_ok(g.loot.purses[0].coins == had[0] and g.loot.purses[1].coins == had[1], "round %d: both have the coins of the rounds before (%d and %d; %s)" % [round_, g.loot.purses[0].coins, g.loot.purses[1].coins, had])
	_ok(g.tools.bag_of(me).count("tin_ore") == round_ - 1 or round_ == 1, "round %d: and what was in their bag (%d)" % [round_, g.tools.bag_of(me).count("tin_ore")])
	if round_ > 1:
		_ok(g.loot.forge_runes.get(guest) == ["leap"], "round %d: the world's forge knows the friend again (%s)" % [round_, g.loot.forge_runes])
	await _ticks(120)
	Net.command(["test_coins", NOTES[role]])
	Net.command(["test_give", "tin_ore", 1])
	if me == 1:
		Net.command(["test_stone"])
	await _ticks(60)
	var before: int = g.keeper.written
	Net.command(["test_save"])
	await _ticks(90)
	_ok(g.keeper.written > before, "round %d: saved while playing (%d files so far)" % [round_, g.keeper.written])
	await _ticks(400)
	_ok(not s.desynced, "round %d: still the same" % round_)
	match round_:
		1:
			if me == 1:
				g.loot.purses[0].coins += 1000           # (a fault, made on purpose: only here)
				g.loot.purses[1].coins += 1000
			await _back("the two games no longer match", "no longer the same")
			_ok(s.linked, "and they are still connected")
		2:
			if me == 1:
				_killed()
			await _back("the friend's game is gone", "friend")
			await _shot("saves_2_dropped")
		3:
			if me == 0:
				_killed()
			await _back("the host's game is gone", "friend")
			await _shot("saves_3_dropped")
		4:
			if me == 0:
				boot.game.quit_to_title.emit()
				await _until(func(): return is_instance_valid(boot.title), 10.0, "the title, after leaving")
				await _frames(20)
				await _alone()
			else:
				await _back("the host left", "left the game")
	if round_ < 4 or role == "join":
		_disk(round_)


## Back on the "Play online" screen, which says why.
func _back(what: String, words: String) -> void:
	if not await _until(func(): return is_instance_valid(boot.online_menu) and not is_instance_valid(boot.game), 40.0, "the online screen after %s" % what):
		return
	await _frames(20)
	_ok(str(boot.online_menu.info.text).contains(words), "it says so (%s)" % str(boot.online_menu.info.text).replace("\n", " / "))
	_ok(boot.online_menu.view == ("host" if role == "host" else "join"), "on this player's own page")
	_ok(Save.only.is_empty(), "and the saves are nobody's in particular again")


## (For whoever reads the run.) Everything in this computer's saves folder, a line for each file.
func _folder(when: String) -> void:
	print("SAVES %s %s" % [role, when])
	var todo: Array = [Save.root]
	var lines: Array = []
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for d in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			var file := dir + "/" + f
			var what := ""
			if f.ends_with(".json"):
				var d = JSON.parse_string(FileAccess.get_file_as_string(file))
				if d is Dictionary and str(d.get("kind", "")) == "character":
					what = "%s, number %s, %d coins, %d tin ore" % [d.get("name", "?"), str(d.get("uid", "none")).left(4) + "...", int(d.get("coins", 0)), _ore(d)]
				elif d is Dictionary:
					what = "%s, %d s played, dug %d, the forge knows %s" % [d.get("name", "?"), int(d.get("seconds", 0)), (d.get("dug", []) as Array).size() if d.get("dug") is Array else 0, str(((d.get("forge", {}) as Dictionary).get("runes", {}) as Dictionary).keys()).left(24)]
			lines.append("SAVES   %-62s %7d bytes  %s  %s" % [file.trim_prefix(Save.root + "/"), FileAccess.get_file_as_bytes(file).size(), FileAccess.get_md5(file).left(8), what])
	lines.sort()
	for l in lines:
		print(l)
	if lines.is_empty():
		print("SAVES   (nothing)")


func _ore(d: Dictionary) -> int:
	var n := 0
	for s in (d.get("bag", []) as Array):
		if s is Array and s.size() == 2 and str(s[0]) == "tin_ore":
			n += int(s[1])
	return n


## What is on this computer's disk after round n.
func _disk(n: int) -> void:
	_folder("after round %d (%s)" % [n, ["the two games stopped matching", "the friend's game was killed", "the host's game was killed", "the host left"][n - 1]])
	var s = Net.session
	var c := Save.read(Save.CHARACTERS, str(s.mine["id"]))
	_ok(int(c.get("coins", -1)) == n * int(NOTES[role]), "round %d: %s coins in the save (%s)" % [n, n * int(NOTES[role]), c.get("coins", "none")])
	_ok(str(c.get("name", "")) == str(MADE[role]["name"]), "under the character's own name (%s)" % c.get("name", ""))
	var worlds := DirAccess.get_files_at(Save.folder(Save.WORLDS)) if DirAccess.dir_exists_absolute(Save.folder(Save.WORLDS)) else PackedStringArray()
	_ok(worlds.size() > 0 if role == "host" else worlds.is_empty(), "the world is %s" % ("here" if role == "host" else "not here"))
	var chars: Array = Array(DirAccess.get_files_at(Save.folder(Save.CHARACTERS))).filter(func(f): return f.ends_with(".json"))
	_ok(chars.size() == 1, "and one character only (%s)" % ", ".join(chars))
	var copies := OnlineSave.kept(Save.root + "/" + OnlineSave.BEFORE)
	_ok(copies.size() == n - 1, "a copy of the saves from before each game (%d)" % copies.size())


## The host picks the same two again and goes on without anybody.
func _alone() -> void:
	var c := Save.read(Save.CHARACTERS, "character_1")
	var w := Save.read(Save.WORLDS, "world_1")
	_ok(int(c.get("coins", 0)) == 4 * int(NOTES["host"]), "the host has the coins of all four rounds (%s)" % c.get("coins", "none"))
	boot._start("highlands", [PlayerInput.make("any")], {}, {"characters": [c], "world": w})
	if not await _until(func(): return is_instance_valid(boot.game), 90.0, "the world, alone"):
		return
	await _frames(60)
	var g = boot.game
	_ok(g.players.size() == 1 and not g.from_online and g.keeper == null, "alone in it")
	_ok(g.loot.purses[0].coins == 4 * int(NOTES["host"]), "with everything (%d)" % g.loot.purses[0].coins)
	_ok((g.loot.forge_runes as Dictionary).keys().any(func(k): return str(k).begins_with("guest_")), "and the forge still knows the friend")
	_ok(g.save_now(), "and it saves as at home")
	_folder("after playing on alone")


func _ticks(n: int) -> void:
	var s = Net.session
	var to: int = s.tick + n
	var from := Time.get_ticks_msec()
	while is_instance_valid(s) and s.playing and s.tick < to and Time.get_ticks_msec() - from < 60000:
		await physics_frame              # (not the session's own signal: it stops with the friend's game)
		s.local.attack_pressed = is_instance_valid(boot.game) and boot.game.ui.busy() and s.tick % 40 == 0


func _killed() -> void:
	print("[%s] killed in round %d with %d failed" % [role, round_, fails])
	OS.kill(OS.get_process_id())
	OS.delay_msec(5000)
