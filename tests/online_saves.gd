extends "res://tests/online_lobby.gd"
## WHAT IS SAVED ONLINE, whatever happens (tests/online_saves.sh runs a pair of these, and starts a killed one again):
##   round 1   both are given things, the game saves; then the friend's game is made to differ on purpose. Both stop, go back
##             to the "Play online" screen, and go on from the last save.
##   round 2   what was given is there, what was tampered with is not; then the friend's game is killed in the middle.
##             The host is told, everything of theirs is saved. The friend starts the game again and gets back in.
##   round 3   as before; then the host's game is killed. The friend is told, their character is saved, and their game
##             keeps trying until the host is back.
##   round 4   as before; the host leaves, and opens the same world to their friend again.
##   round 5   the line breaks while the land is still being made. The friend goes home, to a world of their own, which has
##             to save; the host presses "Play on alone".
## Round 2 is begun by a host who presses the button the moment it can be pressed, with a friend whose computer is slower;
## round 3 with a controller, from a host who had "Play on alone" picked.
## Each player puts a weapon part into one chest they share every round: all of them are there in the next (version 174).
## Each game but the last is broken off in the middle of a fight (version 156): both computers must have the same count of
## who has hurt the enemy how much, and nothing of it when the friend is back.
##   from=1..5     which round this copy begins at (a copy that was killed goes on at the next)

const OnlineSave := preload("res://scripts/net/online_save.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Make := preload("res://scripts/foes/make.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Threat := preload("res://scripts/foes/threat.gd")
const HURTS := {"host": 3000, "join": 4000}     # what each does to the enemy (it goes for who has done more: the friend)
const NOTES := {"host": 7, "join": 11}       # coins given each round

var round_ := 1
var noted: Array = []                        # the fight as it was written down: [_counts, _due]
var foe = null                               # the enemy they fight when the game is broken off
var seen := {}                               # the "Play online" page as it came up when a game stopped (`_saw`)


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
	await _in()
	if role == "host":
		var f := FileAccess.open(out + "/code.txt", FileAccess.WRITE)
		f.store_string(Net.session.code())
		f.close()
	else:
		await _until(func(): return FileAccess.file_exists(out + "/code.txt"), 60.0, "the host's code")
		await create_timer(0.3).timeout
		boot.online_menu.address_box.text = FileAccess.get_file_as_string(out + "/code.txt")
		_press("Join")
	while round_ <= 5:
		await _round()
		round_ += 1
	_end()


## From the title to this player's page, with who they are picked.
func _in() -> void:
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


func _wire() -> void:
	var s = Net.session
	s.port = port
	s.use_router = false
	if not s.dropped.is_connected(_saw):
		s.dropped.connect(_saw)
	if dump != "" and s.dump == null:
		s.dump = FileAccess.open(dump + ".from%d" % round_, FileAccess.WRITE)


## A game has just stopped, and boot.gd has shown the page. (Read here and not a frame later: a host who begins again
## straight away has the friend's page gone in a moment.)
func _saw(_reason: String) -> void:
	seen = {"text": str(boot.online_menu.info.text), "view": str(boot.online_menu.view)}
	if role == "host" and round_ == 2:
		_pick_alone.call_deferred()          # (right after the page has picked its own first row: the friend may be back in a moment)


## What the "test_..." commands do (on both computers, on the same tick).
func _ordered(i: int, cmd: Array) -> bool:
	var g = boot.game
	match str(cmd[0]):
		"test_coins": g.loot.purses[i].coins += int(cmd[1])
		"test_give": g.tools.bag_of(i).add(str(cmd[1]), int(cmd[2]))
		"test_stone": g.loot.forge_runes[g.loot._forge_name(i)] = ["leap"]
		"test_save": g.save_now()
		"test_part":
			var bag = g.tools.bag_of(i)
			bag.add(_part(i, round_), 1)
			if _shared(g) < 0:
				g.loot.store_by_cave([])
			g.loot.put_in(_shared(g), i, bag.slots.map(func(b): return b[0]).find(_part(i, round_)))
		"test_foe":
			# (A goblin, and a pack of hounds that take turns at whoever they are after.)
			foe = _fight(g, ["goblin"], Vector2(150, 0))
			_fight(g, ["hound", "hound", "hound"], Vector2(-190, 30))
		"test_hurt":
			Threat.dealer = g.players[i]
			foe.take_hit(float(cmd[1]), Vector2.ZERO, 0.0, false, Color.WHITE)
		"test_note":
			# (Written down on the same tick on both, for the .sh to compare: a hound's turn moves on every second and a half.)
			noted = [_counts(g), _due(g)]
			var f := FileAccess.open(out + "/fight_%d_%s.txt" % [round_, role], FileAccess.WRITE)
			f.store_string(str(noted))
			f.close()
		_: return false
	return true


## The found part player i brings in round n, and the chest both put theirs into (-1: it is not there).
func _part(i: int, n: int) -> String:
	return "part:%s:0" % SwingBuild.found_id("rapier", "rare", "bronze", n * 2 + i)


func _shared(g) -> int:
	for k in g.loot.chests.size():
		if g.loot.is_store(k) and not bool(g.loot.chests[k]["gone"]):
			return k
	return -1


func _parts_in(g) -> Array:
	var out: Array = g.loot.chests[_shared(g)]["slots"].map(func(b): return b[0]) if _shared(g) >= 0 else []
	out.sort()
	return out


func _round() -> void:
	var s = Net.session
	if role == "host":
		if not await _until(func(): return s.linked and is_instance_valid(boot.online_menu) and not (boot.online_menu.start_buttons[0] as Button).disabled, 90.0, "the friend in round %d" % round_):
			_end()
			return
		if round_ == 3:
			await _frames(5)
			var on: Control = root.gui_get_focus_owner()
			_ok(on != null and on == boot.online_menu.start_buttons[0], "the friend is back: \"Play on alone\" is gone, and the start button is picked (%s)" % (on.get_meta("words", "?") if on != null else "nothing"))
			_pad(JOY_BUTTON_A)
			await _frames(5)
			if not s.playing:
				_ok(false, "A on the controller begins the game")
				_press("Play the Highlands together")
		else:
			if round_ != 2:                  # (in round 2 at once: the friend's computer may still be busy with the last game)
				await _frames(30)
			_press("Play the Highlands together")
	if round_ == 5:
		await _loading()
		return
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
	var own := str(s.mine["id"])
	g.test_hook = _ordered
	s.local = PlayerInput.make("script")
	s.local.tools = true
	var guest: String = "guest_" + str((s.mine if me == 1 else s.payload["characters"][1]).get("uid", ""))
	_ok(str(g.characters[1].get("id", "")) == guest and guest.length() == 22, "round %d: the friend goes by their own number here (%s)" % [round_, g.characters[1].get("id", "")])
	var had := [(round_ - 1) * int(NOTES["host"]), (round_ - 1) * int(NOTES["join"])]
	_ok(g.loot.purses[0].coins == had[0] and g.loot.purses[1].coins == had[1], "round %d: both have the coins of the rounds before (%d and %d; %s)" % [round_, g.loot.purses[0].coins, g.loot.purses[1].coins, had])
	_ok(g.tools.bag_of(me).count("tin_ore") == round_ - 1 or round_ == 1, "round %d: and what was in their bag (%d)" % [round_, g.tools.bag_of(me).count("tin_ore")])
	var brought: Array = []
	for n in range(1, round_):
		brought += [_part(0, n), _part(1, n)]
	brought.sort()
	_ok(_parts_in(g) == brought, "round %d: and every weapon part they put in their chest (%d: %s)" % [round_, brought.size(), _parts_in(g)])
	if round_ > 1:
		_ok(g.loot.forge_runes.get(guest) == ["leap"], "round %d: the world's forge knows the friend again (%s)" % [round_, g.loot.forge_runes])
	_ok(_due(g).max() == 0.0, "round %d: no hound waits for its turn yet (%s)" % [round_, _due(g)])
	_ok(_counts(g).is_empty(), "round %d: no enemy holds anything against anybody yet (%s)" % [round_, _counts(g)])
	await _ticks(120)
	if round_ == 1:
		# (A new world: the smith tells of the smoke, and the game saves when he has said it (version 170). Let that be over,
		# or his save already holds what is given here, and the save asked for below has nothing new to write.)
		var by: int = s.tick + 900
		while (g.folk.smoke_word.waits() or g.ui.busy()) and s.playing and s.tick < by:
			await _ticks(10)             # (which presses his words on)
		_ok(g.folk.smoke_word.told and not g.ui.busy(), "round 1: the smith has told of the smoke")
		await _ticks(60)
	Net.command(["test_coins", NOTES[role]])
	Net.command(["test_give", "tin_ore", 1])
	Net.command(["test_part"])
	if me == 1:
		Net.command(["test_stone"])
	await _ticks(60)
	var before: int = g.keeper.written
	Net.command(["test_save"])
	await _ticks(90)
	_ok(g.keeper.written > before, "round %d: saved while playing (%d files so far)" % [round_, g.keeper.written])
	await _ticks(400)
	noted = []
	if me == 0:
		Net.command(["test_foe"])
	await _ticks(20)
	Net.command(["test_hurt", HURTS[role]])
	await _ticks(240)                        # (long enough to turn to the friend, had the host hurt it first: Threat.HOLD)
	_ok(not s.desynced, "round %d: still the same" % round_)
	if me == 0:
		Net.command(["test_note"])
	await _until(func(): return not noted.is_empty(), 20.0, "the note of the fight in round %d" % round_)
	_ok(foe.threat.who == 1 and foe.threat.took[1] > foe.threat.took[0] and foe.threat.took[0] > 0.0, "round %d: in a fight, and it goes for the friend, who has hurt it more (%s)" % [round_, _counts(g)])
	_ok(_due(g).max() > 0.0, "round %d: and the hounds are taking turns (%s)" % [round_, _due(g)])
	await _ticks(120)                        # (so that the other computer has come this far too, before one of them breaks it off)
	match round_:
		1:
			if me == 1:
				g.loot.purses[0].coins += 1000           # (a fault, made on purpose: only here)
				g.loot.purses[1].coins += 1000
				await _until(func(): return s.desynced, 20.0, "the two games no longer match")
				s._apart_at += 2500                      # (the friend's computer is the slower one: it stops later than the host's)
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
			else:
				await _back("the host left", "left the game")
	_disk(round_, own)
	if round_ == 4 and role == "host":
		await _in()


## (The host.) The friend is gone, and "Play on alone" is the row the controller is on.
func _pick_alone() -> void:
	var b: Button = boot.online_menu.alone_button
	_ok(b != null and b.visible, "\"Play on alone\" is there")
	if b != null:
		b.grab_focus()
		_ok(root.gui_get_focus_owner() == b, "and can be picked")


## A button of a controller, as a real one sends it.
func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)


## Enemies of one group, awake, beside the host's player.
func _fight(g, kinds: Array, off: Vector2):
	var pack = Pack.new()
	pack.home = g.players[0].position + off
	pack.alert = true
	for k in kinds.size():
		var e = Make.make(kinds[k])
		e.position = pack.home + Vector2(0, 44 * k)
		g.world.add_child(e)
		e.max_hp = 20000.0
		e.hp = e.max_hp
		e.pack = pack
		e.home = pack.home
		pack.members.append(e)
	return pack.members[0]


## When the next hound may go for each player (player.gd `hounds_due`).
func _due(g) -> Array:
	return g.players.map(func(p): return p.hounds_due)


## Every enemy of the land that has been hurt by somebody: who it goes for, and what each has done to it.
func _counts(g) -> Array:
	var all: Array = []
	for e in g.get_tree().get_nodes_in_group("foes"):
		if is_instance_valid(e) and "threat" in e and (e.threat.who >= 0 or e.threat.took.any(func(x): return x > 0.0)):
			all.append([e.kind, e.threat.who, e.threat.took])
	return all


## Round 5: the line breaks while both computers are still making the land.
func _loading() -> void:
	var s = Net.session
	if not await _until(func(): return boot.making != null or not seen.is_empty(), 60.0, "the land being made"):
		_end()
		return
	await _frames(15)                        # (so that the other computer is at it too; it may be the quicker one to break off)
	_ok(boot.game == null and (boot.making != null or not seen.is_empty()), "the world is not open yet")
	if s.playing:
		s._lose_friend("Lost the connection to your friend.")
	await _back("the line broke while the land was made", "friend")      # ("Lost the connection to your friend.", or "Your friend left the game." where the other was the quicker one)
	await _until(func(): return boot.making == null, 60.0, "the half-made land being given up")
	await _frames(20)
	_ok(Save.only.is_empty(), "nothing holds the saves back (%s)" % [Save.only])
	_ok(preload("res://scripts/player.gd").SIZE == 1.0 and SwingBuild.DAMAGE_SHARE == 1.0, "and the cave and the arena have their own numbers")
	if role == "host":
		await _alone()
	else:
		await _home()


## The friend goes home: their own character, in a world of their own, and it saves.
func _home() -> void:
	_press("Back")
	await _frames(5)
	_press("Back")
	await _until(func(): return is_instance_valid(boot.title), 10.0, "the title")
	await _frames(20)
	boot._chosen("highlands", [PlayerInput.make("any")])
	await _until(func(): return is_instance_valid(boot.pick), 5.0, "the pick screen at home")
	await _frames(20)
	boot.pick.confirm(0)
	await _frames(20)
	boot.pick.confirm(0)
	if not await _until(func(): return is_instance_valid(boot.game), 90.0, "a world of the friend's own"):
		return
	await _frames(60)
	var g = boot.game
	_ok(g.players.size() == 1 and not g.from_online and g.keeper == null, "at home")
	_ok(g.loot.purses[0].coins == 4 * int(NOTES["join"]), "with what was earned online (%d)" % g.loot.purses[0].coins)
	_ok(_saves_here(g), "and it saves, the world too")
	_folder("after going home")


## Does this game, at home, reach the disk?
func _saves_here(g) -> bool:
	g.loot.purses[0].coins += 1
	if not g.save_now():
		return false
	var c := Save.read(Save.CHARACTERS, str(g.characters[0]["id"]))
	return int(c.get("coins", -1)) == g.loot.purses[0].coins and not Save.read(Save.WORLDS, str(g.world_save["id"])).is_empty()


## Back on the "Play online" screen, which says why.
func _back(what: String, words: String) -> void:
	if not await _until(func(): return not seen.is_empty(), 40.0, "the online screen after %s" % what):
		return
	_ok(str(seen["text"]).contains(words), "it says so (%s)" % str(seen["text"]).replace("\n", " / "))
	_ok(str(seen["view"]) == ("host" if role == "host" else "join"), "on this player's own page")
	seen = {}
	await process_frame                      # (the old game is freed at the end of that frame)
	_ok(Save.only.is_empty(), "and the saves are nobody's in particular again")
	await _frames(20)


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
func _disk(n: int, own: String) -> void:
	_folder("after round %d (%s)" % [n, ["the two games stopped matching", "the friend's game was killed", "the host's game was killed", "the host left"][n - 1]])
	var c := Save.read(Save.CHARACTERS, own)
	_ok(int(c.get("coins", -1)) == n * int(NOTES[role]), "round %d: %s coins in the save (%s)" % [n, n * int(NOTES[role]), c.get("coins", "none")])
	_ok(str(c.get("name", "")) == str(MADE[role]["name"]), "under the character's own name (%s)" % c.get("name", ""))
	var worlds := DirAccess.get_files_at(Save.folder(Save.WORLDS)) if DirAccess.dir_exists_absolute(Save.folder(Save.WORLDS)) else PackedStringArray()
	_ok(worlds.size() > 0 if role == "host" else worlds.is_empty(), "the world is %s" % ("here" if role == "host" else "not here"))
	var chars: Array = Array(DirAccess.get_files_at(Save.folder(Save.CHARACTERS))).filter(func(f): return f.ends_with(".json"))
	_ok(chars.size() == 1, "and one character only (%s)" % ", ".join(chars))
	var copies := OnlineSave.kept(Save.root + "/" + OnlineSave.BEFORE)
	# (After round 1 the host begins again at once, so the friend's next copy may be there already.)
	_ok(copies.size() == n - 1 or (n == 1 and role == "join" and copies.size() == 1), "a copy of the saves from before each game (%d)" % copies.size())


## The host goes on without anybody, with the row that says so.
func _alone() -> void:
	var c := Save.read(Save.CHARACTERS, "character_1")
	_ok(int(c.get("coins", 0)) == 4 * int(NOTES["host"]), "the host has the coins of all four rounds (%s)" % c.get("coins", "none"))
	await _until(func(): return (boot.online_menu.alone_button as Button).is_visible_in_tree(), 30.0, "\"Play on alone\"")      # (the friend's game tries to get in again until they have gone home)
	_press("Play on alone")
	if not await _until(func(): return is_instance_valid(boot.game), 90.0, "the world, alone"):
		return
	await _frames(60)
	var g = boot.game
	_ok(g.players.size() == 1 and not g.from_online and g.keeper == null, "alone in it")
	_ok(g.loot.purses[0].coins == 4 * int(NOTES["host"]), "with everything (%d)" % g.loot.purses[0].coins)
	_ok((g.loot.forge_runes as Dictionary).keys().any(func(k): return str(k).begins_with("guest_")), "and the forge still knows the friend")
	_ok(_saves_here(g), "and it saves as at home")
	_ok(not is_instance_valid(Net.session), "the door is shut")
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
