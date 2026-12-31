extends RefCounted
## WHAT AN ONLINE GAME SAVES, AND WHERE (version 155; Darren, 23 December: "Sort online coop").
##
## Both computers play the whole game, so both hold the world and both characters. Who writes what:
##   - the HOST's computer writes the world and the host's own character;
##   - the FRIEND's computer writes the friend's own character, and nothing else.
## Each computer has a "character_1" of its own, so a character is never written by the name it has in the game: it is
## written under the name it was picked by on this computer (`mine`), and Save itself refuses every other file while an
## online game runs (`Save.only`).
##
## In the world the friend goes by their character's own number (`Save.own_number`, made once and never changed), as
## "guest_<number>": what the forge keeps for them is theirs again whenever they come back, and is never mixed up with a
## character of the host's.
##
## WHEN: every minute of the game's time, and wherever something in the land saves by itself (a boss beaten, a quest
## done...). All of those happen on the same tick on both computers. (A player closing a screen of their own does not:
## highlands.gd `save_after_screen`.) What is to be written is put together on that
## tick and kept back until the two have compared a checksum from after it, so a game that went wrong is never written
## over one that was right. Leaving, a friend who drops out, and the window being closed write at once.
##
## BEFORE each online game a copy of the saves it may write is put in saves/before_online/<date and time>/. The last
## KEEP of them stay. How to put one back is written in the README and in a text file beside them.

const Save := preload("res://scripts/save.gd")
const Version := preload("res://scripts/version.gd")

const KEEP := 5                        # how many online games' copies stay
static var EVERY := 3600               # ticks between two saves of the game's own (a minute; the checks do not wait that long)
const BEFORE := "before_online"
const HELP := """These are copies of your saved games, made each time just before an online game began. The last %d stay.

To put one back:
1. Close the game.
2. Open the folder with the date and time you want.
3. Copy the file from its "characters" or "worlds" folder over the one with the same name in the "characters" or
   "worlds" folder next to this "before_online" folder.
""" % KEEP

var game                               # the Highlands game
var session                            # the online session (scripts/net/session.gd)
var me := 0                            # which player sits at this computer (0 = the host)
var mine := {}                         # that player's character as it was picked here (a save)
var broken := false                    # the two games stopped being the same: nothing of it is written any more
var ticks := 0
var written := 0                       # how many files this game has written (the checks count them)
var waiting: Array = []                # [{at: the tick it was put together on, files: [[kind, id, text, meat]], tell}]


## An online game is about to begin on this computer.
func begin(g, s) -> void:
	game = g
	session = s
	me = s.my_index
	mine = s.mine


## The world is on the screen (highlands.gd `_ready`): from here until `end` this computer writes only the files that are
## its own. Not from `begin`, which runs before the land is made: a friend can drop out while it is, the half-made game is
## then thrown away without `_exit_tree`, and nothing would ever call `end`.
func hold() -> void:
	Save.only = own_files(session)


## The game is over here (it has just been saved): the saves are anybody's again.
func end() -> void:
	waiting = []
	Save.only = []


## The files an online game writes on this computer: [[kind, id]].
static func own_files(s) -> Array:
	var out: Array = []
	if not (s.mine as Dictionary).is_empty():
		out.append([Save.CHARACTERS, str(s.mine.get("id", ""))])
	if s.my_index == 0 and not (s.world as Dictionary).is_empty():
		out.append([Save.WORLDS, str(s.world.get("id", ""))])
	return out


## Every tick of the game (both computers).
func tick() -> void:
	ticks += 1
	if ticks % EVERY == 0:
		game.save_now(false, false)


## Is it known by now that the two games were the same when this was put together?
func _sure(at: int) -> bool:
	return is_instance_valid(session) and int(session.agreed) >= at


## Writes what has been waiting, once it is known to be right: the newest of it, which has the older in it. (Two games
## that are no longer the same were the same up to `agreed`: what is from before that is still good.)
func settle() -> void:
	if waiting.is_empty() or not _sure(int(waiting[0]["at"])):
		return
	var ready: Dictionary = {}
	while not waiting.is_empty() and _sure(int(waiting[0]["at"])):
		ready = waiting.pop_front()
	_write(ready["files"], bool(ready["tell"]))


## In place of highlands.gd's own `save_now` while playing online.
func save(leaving := false, tell := true) -> bool:
	if broken:
		settle()
		waiting = []
		return true
	# (Everything is put together on both computers, though each writes only its own: nothing may happen on one of them
	# that does not happen on the other. And a check can then see that both would have written the same.)
	var all: Array = game._saves_now()
	var files: Array = []
	var now := Time.get_unix_time_from_system()
	var who := -1
	for pair in all:
		var d: Dictionary = pair[1]
		if pair[0] == Save.CHARACTERS:
			who += 1
			while who < game.characters.size() and (game.characters[who] as Dictionary).is_empty():
				who += 1
			if who != me or mine.is_empty():
				continue
			d = as_mine(d)
		elif me != 0:
			continue
		var id := str(d.get("id", ""))
		if not Save.good_id(pair[0], id):
			continue
		var meat: String = game._meat(d)
		if game._saved_text.get(id, "") == meat and not (leaving and now - float(game._saved_at.get(id, 0.0)) >= game.SAVE_APART):
			continue
		d["played"] = now
		files.append([pair[0], id, Save.text_of(d), meat])
	if is_instance_valid(session) and session.dump != null and not leaving:      # (each leaves when it leaves)
		_dump(all)
	if leaving:
		waiting = []
		return _write(files, tell)
	if not files.is_empty():
		waiting.append({"at": int(session.tick), "files": files, "tell": tell})
		while waiting.size() > 4:          # (never more than a few: a newer one has everything an older one has)
			waiting.remove_at(1)
	return true


## A character as it is in the game, as this computer's own save: under the name, the number and the look it was picked
## with here (the other computer is only told a cleaned copy of those), and in the world it was last played in at home.
func as_mine(d: Dictionary) -> Dictionary:
	var c := d.duplicate()
	for key in ["id", "name", "look", "uid", "made"] + (["world"] if me != 0 else []):
		if mine.has(key):
			c[key] = mine[key]
		else:
			c.erase(key)
	return c


func _write(files: Array, tell: bool) -> bool:
	var failed := false
	for f in files:
		if Save.write_text(f[0], f[1], f[2]):
			game._saved_text[f[1]] = f[3]
			game._saved_at[f[1]] = Time.get_unix_time_from_system()
			game.saves_written += 1
			written += 1
		else:
			failed = true
	if failed:
		game.save_word = "Could not save: the disk may be full"
		game.save_failed = true
		game.save_note = 6.0
	elif tell and not files.is_empty():
		game.save_word = "Saved"
		game.save_failed = false
		game.save_note = game.SAVE_NOTE
	return not failed


## (The checks.) What both computers would write, a fingerprint of each part, among the checksums they compare.
func _dump(all: Array) -> void:
	var parts: Array = []
	for pair in all:
		for key in (pair[1] as Dictionary):
			if not (key in ["played", "seconds", "taught"]):      # (the tips a character was shown are its own computer's: taught.gd)
				parts.append("%s.%s=%s" % [str(pair[1].get("id", "")), key, var_to_str(pair[1][key]).md5_text().left(8)])
	parts.sort()
	var words := " ".join(parts)
	session.dump.store_line("%d %s SAVE %s" % [session.tick, words.md5_text().left(12), words])


# --- The copies made before ------------------------------------------------------------------------

## Copies the saves this computer's side of an online game may write, as they are on the disk now, into a folder of their
## own. Returns that folder ("" if there was nothing to copy: a new character in a new world).
static func keep_before(s) -> String:
	var files := own_files(s).filter(func(f): return Save.good_id(f[0], f[1]) and FileAccess.file_exists(Save.path(f[0], f[1])))
	if files.is_empty():
		return ""
	var root := "%s/%s" % [Save.root, BEFORE]
	var name := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var to := "%s/%s" % [root, name]
	for f in files:
		DirAccess.make_dir_recursive_absolute("%s/%s" % [to, f[0]])
		var file := "%s/%s/%s.json" % [to, f[0], f[1]]
		if not FileAccess.file_exists(file):
			DirAccess.copy_absolute(Save.path(f[0], f[1]), file)
	var note := FileAccess.open(root + "/How to put one back.txt", FileAccess.WRITE)
	if note != null:
		note.store_string(HELP)
		note.close()
	_only_the_last(root)
	return to


## The names of the copies there are, the oldest first.
static func kept(root: String) -> Array:
	var is_one := RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\d_\\d\\d-\\d\\d-\\d\\d$")
	if not DirAccess.dir_exists_absolute(root):
		return []
	var out: Array = Array(DirAccess.get_directories_at(root)).filter(func(n): return is_one.search(n) != null)
	out.sort()
	return out


## Older copies than the last KEEP go. (Only what this script puts there: saves in two folders in a folder named by a date.)
static func _only_the_last(root: String) -> void:
	var all := kept(root)
	while all.size() > KEEP:
		var old := "%s/%s" % [root, all.pop_front()]
		for kind in [Save.CHARACTERS, Save.WORLDS]:
			if not DirAccess.dir_exists_absolute("%s/%s" % [old, kind]):
				continue                              # (a friend's has no world in it)
			for f in DirAccess.get_files_at("%s/%s" % [old, kind]):
				if f.ends_with(".json") and Save.good_id(kind, f.trim_suffix(".json")):
					DirAccess.remove_absolute("%s/%s/%s" % [old, kind, f])
			DirAccess.remove_absolute("%s/%s" % [old, kind])
		DirAccess.remove_absolute(old)          # (a folder with anything else in it stays)
