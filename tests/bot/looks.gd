extends RefCounted
## BATCH 17, MAKING YOUR OWN CHARACTER (version 152, the Overseer's list of 23 December 2026).
##
## Everything done on a pretend controller, from the real title screen:
##   one player  - the making screen's every row (both bodies), turning the body, Surprise me (its row and Y), the
##                 letters (a 12-letter name with a space, a 13th refused, X takes back, Y turns the page), B out of
##                 every step (the letters, the screen, the worlds), an empty name ("Character N"); a character from an
##                 older save changed and renamed (Y), and nothing else in its save changed; one character deleted (X);
##                 then a coloured character played through every weapon, every tool, the forge room, a dodge, falling,
##                 the Deep Quarry and Rattlecrown's grab, with every approved body picture of its body swapped for a
##                 MAGENTA one first: a picture still drawn in the approved colours shows as magenta on the screen
##                 (needs a window: xvfb-run).
##   two players - (looks2) both make a character one after the other on their own controllers (each one's presses
##                 must not reach the other's screen), a world for two; then the tutorial cave's start, where B on
##                 player two's screen goes back to player one's.
##   lookperf    - frame times and memory with four weapons swapped through and swung: the same steps run in an older
##                 version's worktree for the comparison (there the character keeps the approved look).
##
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/bot/play.gd -- looks looks_old=<saves> seed= out=
##   tests/bot/looks.sh

const Pad := preload("res://tests/bot/pad.gd")
const Title := preload("res://scripts/ui/title.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")
const Art := preload("res://scripts/art.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

var b                            # the bot (play.gd)
var pad2: Pad
var Look = null                  # scripts/look.gd, when this version has it
var checks: Array = []           # [{what, ok, detail, section}]
var magenta: Array = []          # [{step, pixels, shot}]
var poisoned := 0                # sheets swapped for magenta
var uncoloured: Array = []       # body pictures the looks' lists do not hold
var perf := {}                   # lookperf's numbers
var scanned := 0                 # frames looked at for magenta
var made_look := {}              # the coloured character's look as made on the screen
var made_name := ""


func _init(bot) -> void:
	b = bot
	pad2 = Pad.new(bot, 1)
	if ResourceLoader.exists("res://scripts/look.gd"):
		Look = load("res://scripts/look.gd")


func _check(what: String, ok: bool, detail := "") -> void:
	checks.append({"what": what, "ok": ok, "detail": detail, "section": b.cur.get("name", "")})
	if ok:
		b._note("ok: %s%s" % [what, (" (%s)" % detail) if detail != "" else ""])
	else:
		b._fail("%s%s" % [what, (": %s" % detail) if detail != "" else ""])


func report() -> Dictionary:
	return {"checks": checks, "no_hand": no_hand, "magenta": magenta, "poisoned": poisoned, "uncoloured": uncoloured, "perf": perf, "scanned": scanned,
		"look": made_look, "name": made_name}


# --- Getting about the start screens -----------------------------------------------------------------

func _pick():
	return b.boot.get("pick")


func _maker():
	var p = _pick()
	if is_instance_valid(p) and p.get("maker") != null:
		return p.maker
	var m = b.boot.get("maker")
	return m if is_instance_valid(m) else null


## To the title, `n` controllers joined, the cursor on `mode`, then A.
func _title_to(mode: String, n: int) -> bool:
	if not await b._until(func(): return is_instance_valid(b.boot.get("title")), 30.0):
		b._fail("the title screen never came up")
		return false
	await b.pad.frames(50)
	var title = b.boot.title
	title.joined = []
	await b.pad.press(JOY_BUTTON_A)
	if n > 1:
		await pad2.press(JOY_BUTTON_A)
	if title.joined.size() != n:
		b._fail("%d controller(s) pressed A on the title but %d joined" % [n, title.joined.size()])
		return false
	var want := -1
	for i in Title.ITEMS.size():
		if Title.ITEMS[i][0] == mode:
			want = i
	var tries := 0
	while title.cursor != want and tries < 10:
		await b.pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	if title.cursor != want:
		b._fail("could not reach %s on the title with the cross" % mode)
		return false
	await b.pad.press(JOY_BUTTON_A)
	return true


func _to_pick(n := 1) -> bool:
	if not await _title_to("highlands", n):
		return false
	if not await b._until(func(): return is_instance_valid(_pick()), 10.0):
		b._fail("A on Highlands did not open the character and world screen")
		return false
	await b.pad.frames(20)
	return true


## Player `who`'s cursor to row `row` of the characters, with their own cross.
func _row(who: int, row: int) -> bool:
	var pick = _pick()
	var pd: Pad = b.pad if who == 0 else pad2
	var n := 0
	while is_instance_valid(pick) and int(pick.cursor[who]) != row and n < 20:
		await pd.press(JOY_BUTTON_DPAD_DOWN)
		n += 1
	return is_instance_valid(pick) and int(pick.cursor[who]) == row


func _open_new(who := 0) -> bool:
	var pick = _pick()
	if not await _row(who, pick.characters.size()):
		b._fail("player %d could not reach + New character" % (who + 1))
		return false
	await (b.pad if who == 0 else pad2).press(JOY_BUTTON_A)
	if not await b._until(func(): return _maker() != null, 3.0):
		b._fail("player %d's A on + New character did not open the making screen" % (who + 1))
		return false
	await b.pad.frames(10)
	return true


func _row_of(m, id: String) -> int:
	var r: Array = m.rows()
	for k in r.size():
		if str(r[k]["id"]) == id:
			return k
	return -1


## The maker's cursor to the row `id`, with the cross.
func _to_row(m, id: String, pd: Pad = null) -> bool:
	if pd == null:
		pd = b.pad
	var want := _row_of(m, id)
	var n := 0
	while is_instance_valid(m) and m.row != want and n < 16:
		await pd.press(JOY_BUTTON_DPAD_DOWN if m.row < want else JOY_BUTTON_DPAD_UP)
		n += 1
	return is_instance_valid(m) and m.row == want


## Types `words` on the letter grid with the cross and A (the letters must be open).
func _type(m, words: String, pd: Pad = null) -> bool:
	if pd == null:
		pd = b.pad
	for ch in words:
		var target := -1
		var turns := 0
		while turns < 4:
			if ch == " ":
				target = m.letters().length()          # (the space key, first under the letters)
				break
			target = m.letters().find(ch)
			if target >= 0:
				break
			await pd.press(JOY_BUTTON_Y)
			turns += 1
		if target < 0:
			b._note("the letter '%s' is on no page" % ch)
			return false
		var n := 0
		while m.key_at != target and n < 30:
			var d: Vector2 = m.key_rect(target).get_center() - m.key_rect(m.key_at).get_center()
			var btn := JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
			if absf(d.y) > absf(d.x) * 0.5 and absf(d.y) > 4.0:
				btn = JOY_BUTTON_DPAD_DOWN if d.y > 0 else JOY_BUTTON_DPAD_UP
			await pd.press(btn, 3, 3)
			n += 1
		if m.key_at != target:
			b._note("could not reach '%s' on the letters with the cross" % ch)
			return false
		await pd.press(JOY_BUTTON_A, 3, 3)
	return true


# --- One player ---------------------------------------------------------------------------------------

func run() -> void:
	if OS.get_environment("LOOKS_FROM") == "play":         # (for working on the bot: straight to the coloured character)
		await _to_pick()
		await _play_part()
		return
	b._begin("The making screen on the controller: every row, turning, Surprise me, the letters, B at each step", "Making a character")
	if await _to_pick():
		await _making_screen()
	b._end()
	if not is_instance_valid(_pick()):
		return

	b._begin("A character from version 151's save, changed and renamed with Y: nothing else in its save changes", "Making a character")
	await _change_old()
	b._end()

	b._begin("An empty name, a character played with it, then deleted with X", "Making a character")
	await _empty_name()
	b._end()

	await _play_part()


func _play_part() -> void:
	b._begin("The coloured character: every piece changed, a 12-letter name, into a new world", "Making a character")
	await _coloured()
	b._end()
	var g = b._game()
	if g == null:
		return
	b.dbg = Debug.new(g)
	b._player().knocked_out.connect(func(_p): b.falls += 1)
	b._begin("The look and the name in the game and in its save", "Making a character")
	_in_game()
	b._end()

	b._begin("Body pictures the looks do not colour", "Coloured character at play")
	_uncoloured()
	b._note("%d approved %s pictures were swapped for magenta before the world was made" % [poisoned, made_look.get("body", "")])
	b._end()
	await _play_coloured()


func _making_screen() -> void:
	var pick = _pick()
	var had: int = pick.characters.size()
	b._note("saved characters on the list: %d (version 151's)" % had)
	# B straight out of the screen.
	if not await _open_new():
		return
	var m = _maker()
	_check("the making screen says NEW CHARACTER", str(m.heading) == "NEW CHARACTER", str(m.heading))
	await b.pad.press(JOY_BUTTON_B)
	await b.pad.frames(10)
	_check("B on the making screen closes it and makes nothing", _maker() == null and pick.step == 0 and Save.ids(Save.CHARACTERS).size() == had and not pick.locked[0])
	if not await _open_new():
		return
	m = _maker()
	# Every row, for both bodies.
	var seen := {}
	for body_pass in 2:
		var rows: Array = m.rows()
		b._note("body %s: rows %s" % [m.body(), ", ".join(rows.map(func(r): return str(r["name"])))])
		for k in rows.size():
			var id := str(rows[k]["id"])
			if not await _to_row(m, id):
				_check("the cross reaches the row %s" % id, false)
				continue
			var list: Array = m.choices(id)
			if list.is_empty() or id == "body":
				continue
			var got := {}
			for n in list.size() + 1:
				got[str(m.look.get(id, "own"))] = true
				await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 4)
			var back_to := str(m.look.get(id, "own"))
			await b.pad.press(JOY_BUTTON_DPAD_LEFT, 3, 4)
			var one_back := str(m.look.get(id, "own"))
			seen["%s/%s" % [m.body(), id]] = got.size()
			_check("%s: right goes through all %d choices of %s, left goes back one" % [m.body(), list.size(), id],
				got.size() == list.size() and one_back != back_to, "%d seen" % got.size())
		# The other body.
		if body_pass == 0:
			var before: String = m.body()
			await _to_row(m, "body")
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 6)
			_check("right on Body changes the body", m.body() != before, "%s to %s" % [before, m.body()])
	# Turning.
	var t0: int = m.turn
	await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER)
	var t1: int = m.turn
	await b.pad.press(JOY_BUTTON_LEFT_SHOULDER)
	await b.pad.press(JOY_BUTTON_LEFT_SHOULDER)
	_check("RB and LB turn the body", t1 == posmod(t0 + 1, 4) and m.turn == posmod(t0 - 1, 4))
	await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER)
	# Surprise me, by its row and by Y.
	var k0: String = Look.key(m.look)
	await _to_row(m, "chance")
	await b.pad.press(JOY_BUTTON_A)
	var k1: String = Look.key(m.look)
	await b.pad.press(JOY_BUTTON_Y)
	var k2: String = Look.key(m.look)
	_check("Surprise me (A on its row, then Y) gives another look each time", k1 != k0 and k2 != k1, "%s / %s / %s" % [k0, k1, k2])
	_check("Surprise me keeps the body", m.look["body"] == m.body())
	# The letters.
	await _to_row(m, "name")
	await b.pad.press(JOY_BUTTON_A)
	_check("A on Name opens the letters", m.typing)
	if m.typing:
		var typed := await _type(m, "Wyndham Ross")
		_check("a 12-letter name with a space typed on the letter grid", typed and m.called == "Wyndham Ross", "'%s'" % m.called)
		await _type(m, "x")
		_check("a 13th letter is refused", m.called.length() == 12, "'%s'" % m.called)
		await b.pad.press(JOY_BUTTON_X)
		_check("X takes the last letter back", m.called == "Wyndham Ros", "'%s'" % m.called)
		var page_was: int = m.page
		await b.pad.press(JOY_BUTTON_Y)
		_check("Y turns the letters' page", m.page == (page_was + 1) % 3, "page %d to %d" % [page_was, m.page])
		await b.pad.press(JOY_BUTTON_B)
		_check("B closes the letters and keeps the name, the screen stays", not m.typing and _maker() != null and m.called == "Wyndham Ros", "'%s'" % m.called)
	# Done, then B from the worlds back to the characters: is what was made kept?
	var look_made: Dictionary = m.look.duplicate()
	await _to_row(m, "done")
	await b.pad.press(JOY_BUTTON_A)
	await b.pad.frames(10)
	_check("Done goes on to the worlds", _maker() == null and pick.step == 1, "step %d" % pick.step)
	await b.pad.press(JOY_BUTTON_B)
	await b.pad.frames(10)
	_check("B on the worlds goes back to the characters", pick.step == 0 and not pick.locked[0])
	var draft: Dictionary = pick.drafts.get(0, {})
	_check("the character made is kept when you go back (its look and name)", Look.key(draft.get("look", {})) == Look.key(look_made) and str(draft.get("name", "")) == "Wyndham Ros", str(draft.get("name", "")))
	if not await _open_new():
		return
	m = _maker()
	_check("+ New character again opens it as it was left", Look.key(m.look) == Look.key(look_made) and m.called == "Wyndham Ros", "'%s'" % m.called)
	await b.pad.press(JOY_BUTTON_B)
	await b.pad.frames(10)
	var after_b: Dictionary = pick.drafts.get(0, {})
	b._note("after B on the reopened screen, the kept character is %s" % ("still there" if not after_b.is_empty() else "gone"))
	_check("making screens leave no character file behind", Save.ids(Save.CHARACTERS).size() == had)


## Version 151's character on the list: Y changes it.
func _change_old() -> void:
	var pick = _pick()
	if not is_instance_valid(pick) or pick.characters.is_empty():
		b._fail("no saved character from version 151 on the list")
		return
	var c: Dictionary = pick.characters[0]
	var id := str(c["id"])
	var file := Save.path(Save.CHARACTERS, id)
	var before := FileAccess.get_file_as_string(file)
	var old: Dictionary = JSON.parse_string(before)
	b._note("version 151's character: '%s' (%s), %d things in its save, no look: %s" % [c["name"], id, old.size(), str(not old.has("look"))])
	if not await _row(0, 0):
		return
	await b.pad.press(JOY_BUTTON_Y)
	if not await b._until(func(): return _maker() != null, 3.0):
		_check("Y on a saved character opens the making screen", false)
		return
	var m = _maker()
	_check("Y on a saved character opens it as CHANGING <its name>", str(m.heading).begins_with("CHANGING"), str(m.heading))
	await b.pad.press(JOY_BUTTON_B)
	await b.pad.frames(10)
	_check("B out of changing it leaves its save as it was", _maker() == null and FileAccess.get_file_as_string(file) == before)
	await b.pad.press(JOY_BUTTON_Y)
	await b._until(func(): return _maker() != null, 3.0)
	m = _maker()
	if m == null:
		return
	await _to_row(m, "hair")
	await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
	await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
	await _to_row(m, "shirt")
	await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
	await _to_row(m, "name")
	await b.pad.press(JOY_BUTTON_A)
	var n := 0
	while m.called != "" and n < 14:
		await b.pad.press(JOY_BUTTON_X, 3, 3)
		n += 1
	await _type(m, "Old Hand")
	await b.pad.press(JOY_BUTTON_B)
	var want_look: Dictionary = m.look.duplicate()
	await b.pad.press(JOY_BUTTON_START)
	await b.pad.frames(10)
	var after := FileAccess.get_file_as_string(file)
	var now: Dictionary = JSON.parse_string(after) if after != "" else {}
	_check("Start writes the change to its save", str(now.get("name", "")) == "Old Hand" and Look.key(now.get("look", {})) == Look.key(want_look), "name '%s'" % now.get("name", ""))
	var changed: Array = []
	for k in old.keys() + now.keys():
		if k in ["name", "look"] or k in changed:
			continue
		if JSON.stringify(old.get(k)) != JSON.stringify(now.get(k)):
			changed.append(k)
	_check("nothing else in the save changed", changed.is_empty(), "changed: %s" % ", ".join(changed) if not changed.is_empty() else "%d other things the same" % (now.size() - 2))
	pick._read()
	_check("the list shows the new name", str(pick.characters[pick.cursor[0]]["name"]) == "Old Hand" if pick.cursor[0] < pick.characters.size() else false)
	# It still plays: into its own world.
	if not await _row(0, 0):
		return
	await b.pad.press(JOY_BUTTON_A)
	if not await b._until(func(): return not is_instance_valid(pick) or pick.step == 1, 5.0):
		b._fail("A on the changed character did not go on to the worlds")
		return
	if not await b._pick_row(func(): return pick.world_cursor, 0, "version 151's world"):
		return
	await b._arrive()
	var g = b._game()
	if g == null:
		return
	var p = b._player()
	_check("the changed character plays in its world with its new look", Look.key(p.look) == Look.key(want_look), Look.key(p.look))
	var bag = g.tools.bag_of(0)
	_check("version 151's bag is still there", bag.count("stone") + bag.count("wood") + bag.count("tin_ore") > 0, "stone %d, wood %d, tin %d" % [bag.count("stone"), bag.count("wood"), bag.count("tin_ore")])
	await b._to_title()
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	_check("after playing, the save keeps the new name and look", str(again.get("name", "")) == "Old Hand" and Look.key(again.get("look", {})) == Look.key(want_look))


func _empty_name() -> void:
	if not await _to_pick():
		return
	var pick = _pick()
	var had: Array = Save.ids(Save.CHARACTERS)
	if not await _open_new():
		return
	var m = _maker()
	await _to_row(m, "name")
	var n := 0
	while m.called != "" and n < 14:          # (X takes a letter back on the Name row too)
		await b.pad.press(JOY_BUTTON_X, 3, 3)
		n += 1
	var want := str(m.instead)
	await _to_row(m, "done")
	await b.pad.press(JOY_BUTTON_A)
	if not await b._until(func(): return pick.step == 1, 3.0):
		b._fail("Done did not go on to the worlds")
		return
	pick.chosen.connect(func(_c: Array, w: Dictionary): w["seed"] = b.seed_value)
	if not await b._pick_row(func(): return pick.world_cursor, pick.worlds.size(), "New world"):
		return
	await b._arrive()
	var g = b._game()
	if g == null:
		return
	var id := ""
	for k in Save.ids(Save.CHARACTERS):
		if not (k in had):
			id = k
	var c := Save.read(Save.CHARACTERS, id) if id != "" else {}
	await b._to_title()
	c = Save.read(Save.CHARACTERS, id) if id != "" else {}
	_check("an empty name becomes the game's own (%s)" % want, str(c.get("name", "")) == want, "'%s'" % c.get("name", ""))
	# Deleted with X.
	if not await _to_pick():
		return
	pick = _pick()
	var row := -1
	for i in pick.characters.size():
		if str(pick.characters[i]["id"]) == id:
			row = i
	if row < 0 or not await _row(0, row):
		b._fail("the character to delete is not on the list")
		return
	await b.pad.press(JOY_BUTTON_X)
	_check("X asks before deleting", not pick.asking.is_empty())
	await b.pad.press(JOY_BUTTON_B)
	_check("B on the question deletes nothing", pick.asking.is_empty() and FileAccess.file_exists(Save.path(Save.CHARACTERS, id)))
	await b.pad.press(JOY_BUTTON_X)
	await b.pad.press(JOY_BUTTON_A)
	await b.pad.frames(10)
	_check("X then A deletes it (off the list, its file moved away)", not (id in Save.ids(Save.CHARACTERS)) and pick.characters.all(func(x): return str(x["id"]) != id))
	var still: int = pick.characters.size()
	b._note("characters on the list after the delete: %d" % still)


func _coloured() -> void:
	var pick = _pick()
	if not is_instance_valid(pick):
		if not await _to_pick():
			return
		pick = _pick()
	if not await _open_new():
		return
	var m = _maker()
	# LOOKS_BODY=man|woman and LOOKS_CUT=<haircut id> pick those on the pad first (version 159's haircuts).
	for pair in [["body", OS.get_environment("LOOKS_BODY")], ["cut", OS.get_environment("LOOKS_CUT")]]:
		var want := str(pair[1])
		if want == "":
			continue
		var row := str(pair[0])
		await _to_row(m, row)
		var tries := 0
		while (m.body() if row == "body" else str(m.look.get(row, Look.OWN))) != want and tries <= m.choices(row).size() + 1:
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 4)
			tries += 1
		_check("the %s row turned to %s on the pad" % [row, want], (m.body() if row == "body" else str(m.look.get(row, Look.OWN))) == want)
	# Every piece away from the approved colour.
	for r in m.rows():
		var id := str(r["id"])
		var list: Array = m.choices(id)
		if list.is_empty() or id in ["body", "cut"]:
			continue
		await _to_row(m, id)
		var n := 0
		while str(m.look.get(id, "own")) == "own" and n < list.size():
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 4)
			n += 1
		await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 4)
		if str(m.look.get(id, "own")) == "own":
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 4)
	await _to_row(m, "name")
	await b.pad.press(JOY_BUTTON_A)
	var n2 := 0
	while m.called != "" and n2 < 14:
		await b.pad.press(JOY_BUTTON_X, 3, 3)
		n2 += 1
	await _type(m, "Wyndham Ross")
	await b.pad.press(JOY_BUTTON_B)
	made_look = m.look.duplicate()
	made_name = m.called
	b._note("the look made: %s, name '%s'" % [JSON.stringify(made_look), made_name])
	var own: Array = []
	for p in Look.pieces(str(made_look["body"])):
		if str(made_look.get(p["id"], "own")) == "own":
			own.append(p["id"])
	_check("every piece changed from the approved colour", own.is_empty(), ", ".join(own))
	await b.pad.press(JOY_BUTTON_START)
	if not await b._until(func(): return pick.step == 1, 3.0):
		b._fail("Start on the making screen did not go on to the worlds")
		return
	pick.chosen.connect(func(_c: Array, w: Dictionary): w["seed"] = b.seed_value)
	# Every approved picture of the body swapped for magenta before the world is made, so nothing in it has kept one.
	_poison()
	if not await b._pick_row(func(): return pick.world_cursor, pick.worlds.size(), "New world"):
		return
	await b._arrive()


func _in_game() -> void:
	var g = b._game()
	var p = b._player()
	_check("the player in the game has the look made", Look.key(p.look) == Look.key(made_look), Look.key(p.look))
	_check("the player is the body made", str(p.character) == str(made_look["body"]), str(p.character))
	var c: Dictionary = g.characters[0] if not g.characters.is_empty() else {}
	var on_disk := Save.read(Save.CHARACTERS, str(c.get("id", "")))
	_check("the save holds the name and the look", str(on_disk.get("name", "")) == made_name and Look.key(on_disk.get("look", {})) == Look.key(made_look), "'%s'" % on_disk.get("name", ""))
	var tex: Texture2D = p.dressed("body/%s_idle_down.png" % p.character)
	_check("the body is drawn from a coloured picture, not the approved file", tex != null and tex != Art.texture("body/%s_idle_down.png" % p.character) and Look._made.values().has(tex))


## Body pictures on disk that no look's list holds (they would be drawn as approved whatever the look).
func _uncoloured() -> void:
	var body := str(made_look.get("body", "man"))
	var listed: Dictionary = Art.json("body/look/%s.json" % body).get("sheets", {})
	var found: Array = []
	_walk_pngs("res://art/body", body, found)
	for rel in found:
		if not listed.has(rel) and not str(rel).contains("_fx"):
			uncoloured.append(rel)
	b._note("%d %s pictures under art/body; %d in the looks' list; %d not in it (streaks left out): %s" % [found.size(), body, listed.size(), uncoloured.size(), ", ".join(uncoloured.slice(0, 6)) + (" ..." if uncoloured.size() > 6 else "")])


func _walk_pngs(dir: String, body: String, out: Array) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_walk_pngs(dir + "/" + sub, body, out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and (f.begins_with(body + "_") or dir.ends_with("/" + body)):
			out.append((dir + "/" + f).trim_prefix("res://art/"))


## Every body picture of this body put in Art's store as a magenta block of its size: whatever draws the approved
## picture for this character now draws magenta.
func _poison() -> void:
	var body := str(made_look.get("body", "man"))
	var found: Array = []
	_walk_pngs("res://art/body", body, found)
	for rel in found:
		if str(rel).contains("_fx"):
			continue
		var real: Texture2D = Art.texture(rel)
		if real == null:
			continue
		var img := Image.create(maxi(real.get_width(), 1), maxi(real.get_height(), 1), false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 0, 1, 1))
		Art._cache[rel] = ImageTexture.create_from_image(img)
		poisoned += 1
	Look._made.clear()            # (coloured pictures are made again from the files; a fallback kept here would hide one)


# --- Playing the coloured character, watching for magenta ------------------------------------------------

func _scan(step: String) -> void:
	if DisplayServer.get_name() == "headless":
		await b.pad.frames(1)
		return
	await RenderingServer.frame_post_draw
	var img: Image = b.root.get_texture().get_image()
	scanned += 1
	var full := img
	img = img.duplicate()
	img.convert(Image.FORMAT_RGB8)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_NEAREST)
	var data := img.get_data()
	var n := 0
	for i in range(0, data.size(), 3):
		if data[i] > 240 and data[i + 1] < 16 and data[i + 2] > 240:
			n += 1
	if n <= 3:
		return
	var known := magenta.filter(func(x): return x["step"] == step)
	if known.is_empty():
		var shot := "magenta_%d" % magenta.size()
		full.save_png("%s/%s.png" % [b.out, shot])
		magenta.append({"step": step, "pixels": n, "shot": shot, "frames": 1})
		b._note("MAGENTA on screen during %s (%d pixels at half size): a picture drawn in the approved colours" % [step, n])
	else:
		known[0]["frames"] = int(known[0]["frames"]) + 1
		known[0]["pixels"] = maxi(int(known[0]["pixels"]), n)


var _behind := ""


## Looks at every 4th frame while the bot's own steps play (`what` "" stops it).
func _watch_behind(what: String) -> void:
	var was := _behind
	_behind = what
	if what == "" or was != "":
		return
	while _behind != "":
		await _scan(_behind)
		await b.pad.frames(3)


## Frames of `step`, looked at every `every` frames.
func _watch(step: String, frames: int, every := 4) -> void:
	for f in frames:
		if f % every == 0:
			await _scan(step)
		else:
			await b.pad.frames(1)


func _play_coloured() -> void:
	var g = b._game()
	var p = b._player()
	b._skip = 3
	await b._clear_cards()
	if OS.get_environment("LOOKS_ONLY") == "heads":
		b._begin("Every head that can be made or found, and the four uniques: in hand and struck", "Coloured character at play")
		await _every_head()
		b._end()
		return
	if OS.get_environment("LOOKS_ONLY") == "grab":
		b._begin("Rattlecrown's grab: held, thrown, landing", "Coloured character at play")
		await _grab()
		b._end()
		return
	b._begin("The magenta watch sees a swapped picture (its own check)", "Coloured character at play")
	if DisplayServer.get_name() != "headless":
		var probe := Sprite2D.new()
		probe.texture = Art.texture("body/%s_idle_down.png" % p.character)     # (a swapped one: magenta)
		probe.global_position = p.global_position + Vector2(40, 0)
		probe.z_index = 50
		g.world.add_child(probe)
		await b.pad.frames(3)
		await _scan("the watch's own check")
		probe.queue_free()
		var seen := magenta.filter(func(x): return x["step"] == "the watch's own check")
		_check("a magenta picture put on screen on purpose is seen", not seen.is_empty(), "%d pixels" % (seen[0]["pixels"] if not seen.is_empty() else 0))
		magenta = magenta.filter(func(x): return x["step"] != "the watch's own check")
		await b.pad.frames(3)
	b._end()
	b._begin("Standing and walking", "Coloured character at play")
	await _watch("standing", 30)
	for way in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		b.pad.walk(way * 0.8)
		await _watch("walking", 30)
	b.pad.walk(Vector2.ZERO)
	await _watch("standing", 10)
	b._end()

	b._begin("Every weapon: in hand, three blows, its rune", "Coloured character at play")
	var kinds: Array = ["sword", "bow", "hammer", "staff"]
	for kind in kinds:
		if not await b._arm(kind):
			continue
		await _watch("%s at rest" % kind, 16)
		for k in 3:
			await b.pad.press(JOY_BUTTON_X, 4, 0)
			await _watch("%s blow" % kind, 24, 3)
		b.pad.walk(Vector2.RIGHT * 0.8)
		await b.pad.press(JOY_BUTTON_X, 4, 0)
		await _watch("%s blow while walking" % kind, 24, 3)
		b.pad.walk(Vector2.ZERO)
		await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER, 4, 0)
		await _watch("%s rune" % kind, 60, 4)
		b.dbg.heal(0)
	b._end()

	b._begin("Every head that can be made or found, and the four uniques: in hand and struck", "Coloured character at play")
	await _every_head()
	b._end()

	b._begin("Every tool: at rest, walking, swung", "Coloured character at play")
	var tools: Array = ["pickaxe", "axe", "mallet"]
	for t in tools:
		var n := 0
		while g.tools.tool_of(0) != t and n < 6:
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
			n += 1
		if g.tools.tool_of(0) != t:
			b._fail("could not take the %s in hand with the cross" % t)
			continue
		await _watch("%s at rest" % t, 20)
		b.pad.walk(Vector2.LEFT * 0.8)
		await _watch("%s walking" % t, 30)
		b.pad.walk(Vector2.ZERO)
		await b.pad.press(JOY_BUTTON_X, 6, 0)
		await _watch("%s swung" % t, 50, 3)
	if await b._clear_cards():
		await _real_tools()
	b._end()

	b._begin("A dodge", "Coloured character at play")
	await b._arm(kinds[0])
	var dodged := false
	for k in 3:
		b.pad.walk(Vector2.RIGHT)
		await b.pad.frames(4)
		await b.pad.press(JOY_BUTTON_A, 4, 0)
		for f in 20:
			if p.dodging() or p.dodge_timer > 0.0:
				dodged = true
			if f % 2 == 0:
				await _scan("dodge")
			else:
				await b.pad.frames(1)
		b.pad.walk(Vector2.ZERO)
	_check("A dodges", dodged)
	b._end()

	b._begin("The forge room: down the stairs, walking, up again", "Coloured character at play")
	await _forge_room()
	b._end()

	b._begin("Falling, lying, getting up at the cave", "Coloured character at play")
	await b.pad.frames(30)
	var why := "unhurt %s, invuln %.2f, bulwark %.2f, down %s, health %.0f" % [str(p.unhurt), p.invuln, float(p.get("bulwark_left")), str(p.is_down), p.hp]
	p.invuln = 0.0
	p.take_damage(p.max_hp * 5.0, p.global_position + Vector2(10, 0))
	_check("the player falls (in the Highlands alone: straight back up at the cave)", p.is_down or p.knocked_out_timer > 0.0, "health %.0f after; before the blow: %s" % [p.hp, why])
	await _watch("knocked down", 90, 3)
	await b._until(func(): return not p.is_down and p.knocked_out_timer <= 0.0, 30.0)
	await _watch("up again", 40)
	_check("up again after falling", not p.is_down)
	b._end()

	b._begin("The Deep Quarry: the Wyrm comes up, a bite", "Coloured character at play")
	await _deep()
	b._end()

	b._begin("Rattlecrown's grab: held, thrown, landing", "Coloured character at play")
	await _grab()
	b._end()

	b._begin("What the magenta watch found", "Coloured character at play")
	b._note("%d frames looked at in all" % scanned)
	if DisplayServer.get_name() == "headless":
		b._note("no window: the magenta watch needs one (xvfb-run); the steps were played without it")
	_check("no approved body picture drawn for the coloured character", magenta.is_empty(), ", ".join(magenta.map(func(x): return "%s (%d frames)" % [x["step"], x["frames"]])))
	b._end()


## Debug.test_weapons(): the anvil's heads in each metal, each found head common and rare, the uniques. Each is put in
## the hand and swung twice; a weapon with no turned pictures of its own falls back to the approved example frames.
var no_hand: Array = []


func _every_head() -> void:
	var g = b._game()
	var p = b._player()
	var had: Array = g.builds[0].get_data().duplicate(true)
	var list: Array = Debug.test_weapons()
	if OS.get_environment("LOOKS_HEADS") != "":
		list = list.filter(func(w): return str(w["source"]) in OS.get_environment("LOOKS_HEADS").split(","))
	for w in list:
		if not b.dbg.equip(0, w["data"]):
			b._fail("could not put %s in the hand" % w["name"])
			continue
		await b.pad.frames(8)
		if (p.call("_held").get("hand", {}) as Dictionary).is_empty():
			no_hand.append(str(w["name"]))
		for k in 2:
			await b.pad.press(JOY_BUTTON_X, 4, 0)
			await _watch(str(w["name"]), 21, 3)
		b.dbg.heal(0)
	b._note("%d weapons put in the hand and swung; %d drawn from the example frames, not their own parts: %s" % [list.size(), no_hand.size(), ", ".join(no_hand)])
	b.dbg.equip(0, had)
	await b.pad.frames(10)


## The pickaxe on real rock and the axe on a real tree (the moves of a real blow).
func _real_tools() -> void:
	_watch_behind("mining and felling for real")
	await b._mine(LandMap.ROCK, "stone")
	await _watch("after mining", 10)
	await b._fell()
	_watch_behind("")
	await _watch("after felling", 10)


func _forge_room() -> void:
	var g = b._game()
	if g.get("room") == null or g.room == null or not g.room.wanted():
		b._note("this game has its forge room switched off (version 163 on): the door opens the forge's menu")
		return
	var door := {}
	for it in g.interactables:
		if str(it["text"]).begins_with("Go down to the forge"):
			door = it
	if door.is_empty():
		b._fail("no \"Go down to the forge\" by the cave")
		return
	b.dbg.teleport(0, door["at"] + Vector2(0, 24))
	await b.pad.frames(30)
	await b._clear_cards()
	await b.pad.press(JOY_BUTTON_Y, 4, 10)
	await b._until(func(): return g.room.doubles.has(0), 3.0)
	if not g.room.doubles.has(0):
		b._fail("Y at the door did not take the player down")
		return
	var d = g.room.doubles[0]
	_check("the double in the forge room has the look", Look.key(d.look) == Look.key(made_look))
	await _watch("forge room standing", 30)
	b.pad.walk(Vector2.LEFT * 0.8)
	await _watch("forge room walking", 45)
	b.pad.walk(Vector2.ZERO)
	await b.pad.press(JOY_BUTTON_X, 4, 0)
	await _watch("forge room blow", 30, 3)
	_watch_behind("forge room, up the stairs")
	var up: bool = await b._up_from_forge(0)
	_watch_behind("")
	_check("up the stairs again", up)
	await _watch("back on the land", 20)


func _deep() -> void:
	var g = b._game()
	if g.get("deep") == null or g.deep == null or not g.deep.has_method("lab_open"):
		b._note("this game has no Deep Quarry")
		return
	var at: Vector2 = g.deep.lab_open()
	if at == Vector2.INF or at == Vector2.ZERO:
		b._note("the Deep Quarry did not open from the lab")
		return
	b.dbg.teleport(0, at)
	await b.pad.frames(20)
	await b._clear_cards()
	var p = b._player()
	var hp0: float = p.hp
	var t := 0
	while t < 1500 and p.hp >= hp0 - 0.1 and not p.is_down:
		if t % 4 == 0:
			await _scan("Deep Quarry")
		else:
			await b.pad.frames(1)
		t += 1
		if g.deep.wyrm != null and is_instance_valid(g.deep.wyrm) and t % 30 == 0:
			var w: Vector2 = g.deep.wyrm.global_position
			if w.distance_to(p.global_position) > 60.0:
				b.pad.walk((w - p.global_position).normalized() * 0.5)
			else:
				b.pad.walk(Vector2.ZERO)
	b.pad.walk(Vector2.ZERO)
	b._note("in the Deep Quarry for %.0f s: the Wyrm %s, health %.0f to %.0f" % [t / 60.0, str(g.deep.stage), hp0, p.hp])
	await _watch("Deep Quarry hurt", 60, 3)
	g.deep.reset()
	b.dbg.heal(0)
	await b.pad.frames(30)


func _grab() -> void:
	var g = b._game()
	var started: String = b.dbg.start_boss()
	var crown = g.crown
	await b.pad.frames(30)
	b._note("Rattlecrown: '%s'; then stage %s, %d standing in his room, the player at %s, down %s, his room %s" % [started, crown.stage, crown.standing_in_room(), str(b._player().global_position.round()), str(b._player().is_down), str(crown.room_rect())])
	# (His three champions come first: struck down here, since this step is about his grab, not them.)
	var seen := {"stage": str(crown.stage)}
	var champs := func() -> bool:
		if str(crown.stage) != str(seen["stage"]):
			b._note("his stage %s to %s; %d standing in his room; the player at %s, down %s; the Deep Quarry %s" % [seen["stage"], crown.stage, crown.standing_in_room(), str(b._player().global_position.round()), str(b._player().is_down), str(g.deep.stage) if g.get("deep") != null else "-"])
			seen["stage"] = str(crown.stage)
		if str(crown.stage) == "elites":
			for e in crown.elites:
				if is_instance_valid(e) and not e.dead:
					e.take_hit(99999.0, Vector2.DOWN, 0.0, false, Color.WHITE)
		return crown.get("boss") != null and is_instance_valid(crown.boss) and str(crown.stage) == "fight"
	if not await b._until(champs, 90.0):
		b._fail("his fight never began (stage %s)" % str(crown.stage))
		b.dbg.end_boss()
		return
	var boss = crown.boss
	var p = b._player()
	var held := false
	for tries in 4:
		b.dbg.heal(0)
		p.global_position = boss.global_position + Vector2(70, 10)
		boss.target = p
		boss.goes = 1
		boss._start("grab")
		for f in 240:
			if str(p.carried) != "":
				held = true
			if f % 3 == 0:
				await _scan("Rattlecrown's grab" if str(p.carried) == "" else "held by Rattlecrown (%s)" % p.carried)
			else:
				await b.pad.frames(1)
		if held:
			await _watch("after the throw", 120, 3)
			break
	_check("Rattlecrown's grab took the player (held, thrown, landing)", held)
	b.dbg.end_boss()
	await b.pad.frames(60)


# --- Two players, and the tutorial cave ------------------------------------------------------------------

func run_two() -> void:
	b._begin("Two players make characters one after the other, each on their own controller", "Making a character")
	if not await _to_pick(2):
		b._end()
		return
	var pick = _pick()
	var looks: Array = [{}, {}]
	var names := ["Ann Maker", "Bo Two"]
	for who in 2:
		var pd: Pad = b.pad if who == 0 else pad2
		var other: Pad = pad2 if who == 0 else b.pad
		if not await _open_new(who):
			b._end()
			return
		var m = _maker()
		_check("player %d's making screen is player %d's" % [who + 1, who + 1], int(m.who) == who)
		# The other player's presses must not reach it.
		var k0: String = Look.key(m.look)
		var r0: int = m.row
		await other.press(JOY_BUTTON_DPAD_DOWN)
		await other.press(JOY_BUTTON_Y)
		await other.press(JOY_BUTTON_B)
		_check("the other player's cross, Y and B do nothing on it", _maker() == m and m.row == r0 and Look.key(m.look) == k0)
		await pd.press(JOY_BUTTON_Y)
		await _to_row(m, "name", pd)
		await pd.press(JOY_BUTTON_A)
		await _type(m, names[who], pd)
		await pd.press(JOY_BUTTON_B)
		looks[who] = m.look.duplicate()
		await pd.press(JOY_BUTTON_START)
		await b.pad.frames(10)
		_check("player %d's Start makes it and locks their choice" % (who + 1), _maker() == null and pick.locked[who])
	if not await b._until(func(): return pick.step == 1, 3.0):
		b._fail("both made but the screen did not go on to the worlds")
		b._end()
		return
	pick.chosen.connect(func(_c: Array, w: Dictionary): w["seed"] = b.seed_value)
	if not await b._pick_row(func(): return pick.world_cursor, pick.worlds.size(), "New world"):
		b._end()
		return
	await b._arrive()
	var g = b._game()
	if g != null and g.players.size() == 2:
		for who in 2:
			_check("player %d plays with the look and name they made" % (who + 1), Look.key(g.players[who].look) == Look.key(looks[who]) and str(g.characters[who].get("name", "")) == names[who], "'%s'" % g.characters[who].get("name", ""))
		var k := 0
		while g.ui.busy() and k < 8:
			await pad2.press(JOY_BUTTON_A, 4, 20)
			k += 1
		await _watch("two players", 60)
		await b._to_title()
	else:
		b._fail("two made characters but %d player(s) are in the game" % (g.players.size() if g != null else 0))
	b._end()

	b._begin("The tutorial cave's start for two: each makes a character, B on player two's goes back to player one's", "Making a character")
	if not await _title_to("cave", 2):
		b._end()
		return
	if not await b._until(func(): return _maker() != null, 10.0):
		b._fail("Tutorial with two did not open a making screen")
		b._end()
		return
	var m1 = _maker()
	_check("player one's making screen comes first", int(m1.who) == 0)
	await b.pad.press(JOY_BUTTON_Y)
	var l1: Dictionary = m1.look.duplicate()
	await b.pad.press(JOY_BUTTON_START)
	var id1: int = m1.get_instance_id()
	if not await b._until(func(): return _maker() != null and _maker().get_instance_id() != id1 and int(_maker().who) == 1, 5.0):
		b._fail("after player one's Start, player two's making screen did not come")
		b._end()
		return
	var m2 = _maker()
	await pad2.press(JOY_BUTTON_B)
	var id2: int = m2.get_instance_id()
	await b._until(func(): return _maker() != null and _maker().get_instance_id() != id2, 5.0)
	var back = _maker()
	_check("B on player two's goes back to player one's, as it was left", back != null and int(back.who) == 0 and Look.key(back.look) == Look.key(l1))
	if back == null:
		b._end()
		return
	await b.pad.press(JOY_BUTTON_START)
	await b._until(func(): return _maker() != null and int(_maker().who) == 1, 5.0)
	m2 = _maker()
	await pad2.press(JOY_BUTTON_Y)
	var l2: Dictionary = m2.look.duplicate()
	await pad2.press(JOY_BUTTON_START)
	if not await b._until(func(): return b._game() != null or (b.boot.get("game") != null and is_instance_valid(b.boot.game)), 30.0):
		b._fail("after both making screens the tutorial cave did not start")
		b._end()
		return
	var cave = b.boot.get("game")
	await b.pad.frames(120)
	if cave != null and cave.get("players") != null and cave.players.size() == 2:
		_check("the cave's two players have the looks made", Look.key(cave.players[0].look) == Look.key(l1) and Look.key(cave.players[1].look) == Look.key(l2), "%s / %s" % [Look.key(cave.players[0].look), Look.key(cave.players[1].look)])
	else:
		b._note("the cave game has %s players yet (the opening may still be playing)" % (str(cave.players.size()) if cave != null and cave.get("players") != null else "no"))
	await _watch("the cave's opening", 120, 6)
	b._end()


# --- Frame times and memory with four weapons (lookperf; also run in an older version) --------------------

func run_perf() -> void:
	var g = b._game()
	if g == null:
		return
	b.dbg = Debug.new(g)
	await b._clear_cards()
	b._begin("Four weapons in hand in turn, walking and striking: frame times and memory", "Speed")
	var p = b._player()
	perf["look"] = Look.key(p.look) if Look != null else "(no looks in this version)"
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var tex0 := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	b._frame_ms = PackedFloat32Array()
	b._frame_at = PackedFloat32Array()
	var kinds := ["sword", "bow", "hammer", "staff"]
	for round in 2:
		for kind in kinds:
			if not await b._arm(kind):
				continue
			for k in 4:
				b.pad.walk(Vector2.from_angle(float(k) * TAU / 4.0) * 0.8)
				await b.pad.press(JOY_BUTTON_X, 4, 0)
				await b.pad.frames(30)
			b.pad.walk(Vector2.ZERO)
			await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER, 4, 0)
			await b.pad.frames(60)
			b.dbg.heal(0)
	var arr := Array(b._frame_ms)
	arr.sort()
	perf["frames"] = arr.size()
	perf["mean_ms"] = arr.reduce(func(a, x): return a + x, 0.0) / maxf(arr.size(), 1.0)
	perf["p95_ms"] = arr[int(arr.size() * 0.95)] if not arr.is_empty() else 0.0
	perf["worst_ms"] = arr[-1] if not arr.is_empty() else 0.0
	perf["slow"] = arr.filter(func(x): return x > 16.7).size()
	perf["memory_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	perf["memory_grew_mb"] = (Performance.get_monitor(Performance.MEMORY_STATIC) - mem0) / 1048576.0
	perf["texture_mb"] = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	perf["texture_grew_mb"] = (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - tex0) / 1048576.0
	perf["coloured"] = int(Look.baked) if Look != null else 0
	perf["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	b._note("frames %d: mean %.2f ms, 95%% under %.2f, worst %.1f, %d slow; memory %.0f MB (grew %.1f), textures %.0f MB (grew %.1f); %d sheets coloured" % [
		perf["frames"], perf["mean_ms"], perf["p95_ms"], perf["worst_ms"], perf["slow"], perf["memory_mb"], perf["memory_grew_mb"], perf["texture_mb"], perf["texture_grew_mb"], perf["coloured"]])
	b._end()
