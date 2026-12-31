extends SceneTree
## PLAYING ONLINE FROM THE TITLE, as two people would (tests/online_lobby.sh runs one of these for each): the real front
## door (boot.gd), "Play online", hosting or joining, picking a character and a world, the code, the start, a short walk in
## the Highlands, and leaving.
##   net=host | join     which of the two this copy is
##   out=<folder>        where the code is handed over (code.txt), and where the pictures go
##   saves=<folder>      this copy's saved games (never the player's own)
##   port=24621          the port for this trial
##   seconds=20          how long to play
##   shots               take pictures of every page (needs a window)
##   dump=<file>         every checksum
##   still=host:26       that copy stands still for so many seconds while its world is made, as a slow computer does: the
##                       other waits, can still open its menu, and the two then play as ever (version 173)
## Only buttons that are on the screen are pressed. It says "FAIL ..." for each thing that is not as it should be.

const Save := preload("res://scripts/save.gd")
const Net := preload("res://scripts/net/net.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const JoinCode := preload("res://scripts/net/join_code.gd")

var role := "host"
var out := "/tmp/online_lobby"
var port := 24621
var seconds := 20.0
var shots := false
var dump := ""
var still := 0.0       # how long the copy named in `still` stands still
var still_here := false
var boot
var fails := 0
var kept := {}         # this copy's saved games before the game began: file -> what was in it
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"net": role = v
			"out": out = v
			"saves": Save.root = v
			"port": port = int(v)
			"seconds": seconds = float(v)
			"shots": shots = true
			"dump": dump = v
			"still":
				still_here = v.get_slice(":", 0) == role
				still = float(v.get_slice(":", 1))
	_run()


func _run() -> void:
	kept = _saved()
	await process_frame
	boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)
	await _frames(20)
	boot._show_online()
	await _frames(5)
	var s = Net.session
	s.port = port
	s.use_router = false
	if dump != "":
		s.dump = FileAccess.open(dump, FileAccess.WRITE)
	await _shot("1_choose")
	_press("Host a game" if role == "host" else "Join a game")
	await _until(func(): return is_instance_valid(boot.pick), 5.0, "the pick screen")
	await _frames(20)
	await _shot("2_who")
	_ok(boot.pick.only_who == (role == "join"), "only the host is asked for a world")
	await _who()
	if role == "host":
		await _shot("3_world")
		boot.pick.confirm(0)
	await _until(func(): return is_instance_valid(boot.online_menu), 8.0, "the lobby")
	await _frames(10)
	if role == "host":
		await _host(s)
	else:
		await _join(s)
	if still > 0.0 and still_here and await _until(func(): return boot.making != null, 30.0, "the world being made"):
		OS.delay_msec(int(still * 1000.0))
	if not await _until(func(): return is_instance_valid(boot.game), 90.0, "the Highlands"):
		_end()
		return
	if still > 0.0 and not await _waited_for(s):
		_end()
		return
	await _play(s)
	_end()


## The other copy stands still while its world is made: this one waits for it, and nobody is thrown out.
func _waited_for(s) -> bool:
	if not still_here:
		await _until(func(): return s._note.visible, 20.0, "being told that it waits for the friend")
		await create_timer(minf(12.0, still * 0.5)).timeout
		_ok(s.playing and is_instance_valid(boot.game), "it still waits (notice: \"%s\")" % s.notice)
		if not is_instance_valid(boot.game):
			return false
		var menu = boot.game.pause_menu
		menu.open()
		await _frames(5)
		_ok(menu.is_open() and menu.can_process(), "the menu can be opened while it waits")
		menu.resume()
		await _frames(5)
	return await _until(func(): return s.playing and s.tick > 60, 60.0, "both playing after the wait")


## Picks the character it stands on; a new one is made first (version 152), each player's in its own colours.
func _who() -> void:
	boot.pick.confirm(0)
	await _frames(5)
	if is_instance_valid(boot.pick) and boot.pick.maker != null:      # (a character that is there already is picked by now, and the screen gone)
		boot.pick.maker.look = MADE[role]["look"].duplicate()
		boot.pick.maker.called = MADE[role]["name"]
		await _frames(20)
		await _shot("2_making")
		boot.pick.maker.finish()
		made = true
	await _frames(20)


const MADE := {"host": {"name": "Bree", "look": {"body": "woman", "cut": "bob", "hair": "black", "shirt": "loch"}},
	"join": {"name": "Tom", "look": {"body": "man", "cut": "long", "hair": "copper", "trousers": "moss"}}}
var made := false
var made_world := false
var s_mine := {}       # this copy's character, as it was picked


func _host(s) -> void:
	var menu = boot.online_menu
	_ok(menu.view == "host", "after picking, the host's page is there (%s)" % menu.view)
	_ok(s.error == "", "hosting began (%s)" % s.error)
	await _shot("4_waiting")
	# A friend's code, read back wrong: said plainly.
	_press("Let my friend in (they get no answer)")
	await _frames(5)
	menu.address_box.text = "NOT A CODE"
	_press("Let them in")
	await _frames(5)
	_ok(s.error != "", "a code that cannot be read is said to be wrong (%s)" % s.error)
	await _shot("5_let_in")
	_press("Back")
	await _frames(5)
	var code: String = s.code()
	_ok(code.length() >= 14, "there is a code to send (%s)" % code)
	var f := FileAccess.open(out + "/code.txt", FileAccess.WRITE)
	f.store_string(code)
	f.close()
	if not await _until(func(): return s.linked and not s.their_character.is_empty(), 60.0, "the friend"):
		return
	await _frames(40)
	await _shot("6_friend_in")
	_ok(not (menu.start_buttons[0] as Button).disabled, "the game can be started")
	_press("Play the Highlands together")


func _join(s) -> void:
	var menu = boot.online_menu
	_ok(menu.view == "join", "after picking, the join page is there (%s)" % menu.view)
	menu.address_box.text = "HELLO"
	_press("Join")
	await _frames(3)
	_ok(s.error != "" and s.peer == null, "a code that is no code is said to be wrong (%s)" % s.error)
	await _shot("4_wrong_code")
	# An address where nobody hosts: it tries, says so, and keeps trying.
	menu.address_box.text = "127.0.0.1:%d" % (port + 7)
	_press("Join")
	await _frames(5)
	await _shot("5_trying")
	await _until(func(): return s.stuck(), 20.0, "being told nobody answers")
	await _frames(5)
	await _shot("6_no_answer")
	_press("Back")
	await _frames(5)
	_press("Join a game")
	await _until(func(): return is_instance_valid(boot.pick), 5.0, "the pick screen again")
	await _frames(20)
	await _who()
	await _until(func(): return is_instance_valid(boot.online_menu), 8.0, "the lobby again")
	await _frames(5)
	menu = boot.online_menu
	if not await _until(func(): return FileAccess.file_exists(out + "/code.txt"), 60.0, "the host's code"):
		return
	await create_timer(0.3).timeout
	menu.address_box.text = FileAccess.get_file_as_string(out + "/code.txt").to_lower().replace("-", " ")
	_press("Join")
	await _until(func(): return s.linked, 40.0, "getting in with the code")
	await _frames(30)
	await _shot("7_in")


func _play(s) -> void:
	var g = boot.game
	var me: int = Net.me()
	s_mine = s.mine.duplicate(true)
	made_world = bool(s.world.get("unsaved", false))
	_ok(me == (0 if role == "host" else 1), "this copy is player %d" % (me + 1))
	_ok(g.players.size() == 2, "two players are in the land")
	if made:
		for i in 2:
			var who: Dictionary = MADE[["host", "join"][i]]
			_ok(g.players[i].called == who["name"] and g.players[i].look == who["look"] and g.players[i].character == who["look"]["body"], "player %d is %s here too, in %s" % [i + 1, g.players[i].called, g.players[i].look])
	s.local = PlayerInput.make("script")
	s.local.tools = true
	s.local.using_pad = role == "join"
	rng.seed = 7 + me
	var way := Vector2.RIGHT.rotated(TAU * rng.randf())
	var from := Time.get_ticks_msec()
	var taken := 0
	var n := 0
	while float(s.tick) < seconds * 60.0 and Time.get_ticks_msec() - from < 200000 and is_instance_valid(g) and is_instance_valid(s):
		await s.sampling
		n += 1
		var l = s.local
		l.attack_pressed = g.ui.busy() and n % 40 == 0
		l.move = Vector2.ZERO
		if not g.ui.busy():
			if n % 90 == 0:
				way = Vector2.RIGHT.rotated(TAU * rng.randf())
			l.move = way if n > 240 else Vector2.ZERO
			l.attack_held = n % 200 < 60
			l.aim_offset = way * 60.0
		if shots and n in [30, 420, 900]:
			taken += 1
			await _shot("8_playing_%d" % taken)
	_ok(is_instance_valid(s) and s.playing, "still playing together at the end")
	if not is_instance_valid(s):
		return
	_ok(not s.desynced, "the two games are the same")
	_ok(s._last_hash_tick > 0, "they were compared")
	print("[%s] played to tick %d, delay %d, waited %d frames, world %d, health %s" % [role, s.tick, s.delay, s.waits, g.world_seed, g.players.map(func(p): return roundi(p.hp))])
	if role == "host":
		await create_timer(1.0).timeout
		if is_instance_valid(boot.game):
			boot.game.quit_to_title.emit()
		await _until(func(): return is_instance_valid(boot.title), 10.0, "the title, after leaving")
	else:
		await _until(func(): return is_instance_valid(boot.online_menu), 30.0, "the online screen, after the friend left")
		_ok(boot.online_menu != null and boot.online_menu.view == "join" and str(boot.online_menu.info.text).contains("Your friend left the game."), "and it says why")
	await _frames(20)
	await _shot("9_after")
	_ok(not Net.online(), "nobody is online any more")
	# What was saved: the world on the host's computer, each character on its own player's, and nothing else.
	var now := _saved()
	var mine: String = "characters/%s.json" % str(s_mine.get("id", ""))
	var other: Array = now.keys().filter(func(f): return now[f] != kept.get(f, "") and not (f in [mine, mine + ".bak"]) and not (role == "host" and f.begins_with("worlds/")))
	_ok(now.has(mine) and now[mine] != kept.get(mine, ""), "this player's character is saved (%s)" % mine)
	_ok(other.is_empty(), "nothing else was written (%s)" % ", ".join(other))
	_ok(now.keys().filter(func(f): return f.begins_with("worlds/") and f.ends_with(".json")).size() == kept.keys().filter(func(f): return f.begins_with("worlds/") and f.ends_with(".json")).size() + (1 if role == "host" and made_world else 0), "only the host has the world")
	var me_now := Save.read(Save.CHARACTERS, str(s_mine.get("id", "")))
	_ok(str(me_now.get("name", "")) == str(s_mine.get("name", "")) and str(me_now.get("uid", "")) == str(s_mine.get("uid", "-")), "under its own name and number (%s, %s)" % [me_now.get("name", ""), me_now.get("uid", "")])


func _end() -> void:
	print("[%s] %s" % [role, "ALL WELL" if fails == 0 else "%d FAILED" % fails])
	quit(0 if fails == 0 else 1)


# --- Small helps ------------------------------------------------------------------------

## Every file of this copy's saved games, and what is in it.
func _saved() -> Dictionary:
	var all := {}
	for kind in [Save.CHARACTERS, Save.WORLDS]:
		if not DirAccess.dir_exists_absolute(Save.folder(kind)):
			continue
		for f in DirAccess.get_files_at(Save.folder(kind)):
			all[kind + "/" + f] = FileAccess.get_md5(Save.folder(kind) + "/" + f)
	return all


func _ok(good: bool, words: String) -> void:
	print("%s %s: %s" % ["ok  " if good else "FAIL", role, words])
	if not good:
		fails += 1


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _until(done: Callable, most: float, what: String) -> bool:
	var from := Time.get_ticks_msec()
	while not done.call():
		if Time.get_ticks_msec() - from > most * 1000.0:
			_ok(false, "%s never came" % what)
			return false
		await process_frame
	return true


func _press(words: String) -> void:
	for b in boot.online_menu.box.get_children():
		if b is Button and str(b.get_meta("words", "")) == words:
			if (b as Button).disabled:
				_ok(false, "\"%s\" cannot be pressed" % words)
			else:
				(b as Button).pressed.emit()
			return
	_ok(false, "there is no \"%s\"" % words)


func _shot(name: String) -> void:
	if not shots:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, role, name])
