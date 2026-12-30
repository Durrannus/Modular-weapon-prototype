extends SceneTree
## Checks for a character's look and name (23 December): the colours lie where the body's pixels are and nowhere else, a
## look with nothing in it changes no pixel, the making screen on a controller, the keys and the mouse, what the save
## keeps, and everything that draws a body.
##   godot --headless --path . --fixed-fps 60 -s tests/looks.gd [-- only=sheets|words|screen|list|cave|game]

const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const Save := preload("res://scripts/save.gd")
const Boot := preload("res://scripts/boot.gd")
const Maker := preload("res://scripts/ui/make_character.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const NameTag := preload("res://scripts/ui/name_tag.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const HandArt := preload("res://scripts/weapon/hand_art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const C := Save.CHARACTERS

const ROOT := "user://scratch_look_checks"

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = ROOT
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await _frames(2)
	for part in ["sheets", "words", "screen", "list", "cave", "game"]:
		if only in ["", part]:
			_empty_folder()
			await call("_" + part)
	_empty_folder()
	print("%s  looks and names: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _empty_folder() -> void:
	for kind in [C, Save.WORLDS]:
		var dir := DirAccess.open("%s/%s" % [ROOT, kind])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)


## Sheets a haircut leaves as they are, besides the legs and the loose fists (the art thread's list: three pixels of hair).
const PLAIN_IN_A_CUT := {"man_cropped": ["body/hand/man_bow_top.png"], "man_tied": ["body/hand/man_bow_top.png"]}


## A look in which every piece has a colour other than today's (the n-th of its choices).
func _all(body: String, n := 1, cut := 0) -> Dictionary:
	var out := {"body": body}
	if cut > 0:
		out["cut"] = str(Look.cuts(body)[cut]["id"])
	for p in Look.pieces(body):
		var list := Look.colours(body, str(p["id"]))
		out[str(p["id"])] = str(list[1 + (n - 1) % (list.size() - 1)]["id"])
	return out


func _dye(rel: String) -> Image:
	return Art.image(Art.ART_DIR + rel)


# --- The pictures ---------------------------------------------------------------------------------

## Every sheet that shows one of the two bodies with skin, hair or clothes on it.
func _body_sheets(body: String) -> Array:
	var out: Array = []
	for dir in ["body/", "body/grabbed/", "body/hand/", "body/tools/"]:
		var d := DirAccess.open(Art.ART_DIR + dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.begins_with(body + "_") and f.ends_with(".png") and not f.contains("_fx") and not f.ends_with("_fire.png"):      # (a flame has no hair on it, nor cloth)
				out.append(dir + f)
	return out


## A sheet's list: [the numbers, its colours].
func _list_of(body: String, rel: String) -> Array:
	var e: Dictionary = Look._index(body)["sheets"][rel]
	return [Look._places(Art.ART_DIR + Look.DIR + body + ".bin", int(e["at"]), int(e["bytes"]), int(e["count"])), e["colours"]]


func _sheets() -> void:
	for body in Look.BODIES:
		var sheets: Dictionary = Look._index(body)["sheets"]
		var lost := _body_sheets(body).filter(func(rel): return not sheets.has(rel))
		_check(sheets.size() > 60 and lost.is_empty(), "%s: every sheet of the body has its colour regions (%d sheets%s)" % [body, sheets.size(), "" if lost.is_empty() else "; without: " + ", ".join(lost)])
		_check(sheets.keys().all(func(rel): return FileAccess.file_exists(Art.ART_DIR + rel)), "%s: and every list is of a sheet that is there" % body)
		_check(Look.texture("body/%s_walk_down.png" % body, {"body": body}) == Art.texture("body/%s_walk_down.png" % body), "%s: a look with nothing in it is the approved picture itself" % body)
		# What the lists say was drawn IS what is drawn, to the last pixel: so a piece left as it is does not change.
		var wrong: Array = []
		var most := 0
		for rel in sheets:
			var img := _dye(rel)
			img.convert(Image.FORMAT_RGBA8)
			var px := img.get_data().to_int32_array()
			var l := _list_of(body, rel)
			var ink := Look._inks(l[1], {"body": body}, body)
			var at := 0
			var bad := 0
			for v in l[0]:
				at += v >> 10
				if at >= px.size() or px[at] != ink[v & 1023]:
					bad += 1
			most += (l[0] as PackedInt32Array).size()
			if bad > 0:
				wrong.append("%s (%d)" % [rel, bad])
		_check(wrong.is_empty() and most > 100000, "%s: the regions lie on the drawn pixels, colour for colour (%d pixels%s)" % [body, most, "" if wrong.is_empty() else "; not: " + ", ".join(wrong)])
		# One piece at a time: only its own pixels change, and to where the rule puts them.
		var rel := "body/%s_walk_down.png" % body
		var before := _dye(rel)
		var list := _list_of(body, rel)
		var piece_at := {}
		var where := 0
		for v in list[0]:
			where += v >> 10
			piece_at[where] = int(list[1][v & 1023][1])
		for p in Look.pieces(body):
			var id := str(p["id"])
			var to: Dictionary = Look.colours(body, id)[1]
			var after := Look.texture(rel, {"body": body, id: to["id"]}).get_image()
			var ramp: Array = (to["ramp"] as Array).map(func(h): return Color(str(h)))
			var changed := 0
			var bad := 0
			for y in before.get_height():
				for x in before.get_width():
					var a := before.get_pixel(x, y)
					var b := after.get_pixel(x, y)
					var mine: bool = piece_at.get(y * before.get_width() + x, 0) == int(p["n"])
					if mine:
						changed += 1 if a != b else 0
						var want := Look.placed(a, float(p["lo"]), float(p["hi"]), ramp)
						if absf(want.r - b.r) + absf(want.g - b.g) + absf(want.b - b.b) > 0.02 or a.a != b.a:
							bad += 1
					elif a.a != b.a or (a.a > 0.0 and a != b):
						bad += 1
			_check(changed > 20 and bad == 0, "%s: %s in %s changes its own pixels and no others (%d changed, %d wrong)" % [body, id, to["name"], changed, bad])
		for k in range(1, Look.cuts(body).size()):
			var cut := str(Look.cuts(body)[k]["id"])
			var its: Dictionary = Look._index("%s_%s" % [body, cut])["sheets"]
			var strips := ["down", "right", "up", "left"].filter(func(w): return FileAccess.file_exists(Art.ART_DIR + "body/%s_walk_%s.png" % [body, w]))
			var bare := strips.filter(func(w): return not its.has("body/%s_walk_%s.png" % [body, w]))
			var made := Look.texture(rel, {"body": body, "cut": cut})
			var plain := _body_sheets(body).filter(func(s): return not its.has(s))
			var meant: Array = PLAIN_IN_A_CUT.get("%s_%s" % [body, cut], []) + ["body/hand/%s_legs.png" % body, "body/hand/%s_legs_clean.png" % body, "body/new_fist.png", "body/new_fist_grip.png", "body/new_fist_draw.png", "body/new_fist_flat.png", "body/tools/%s_keg_over.png" % body]
			_check(plain.all(func(s): return s in meant), "%s: no sheet of the haircut \"%s\" is missing but those without hair (%s)" % [body, Look.cuts(body)[k]["name"], ", ".join(plain)])
			_check(bare.is_empty() and made != Art.texture(rel) and made.get_size() == Art.texture(rel).get_size(), "%s: the haircut \"%s\" is on the walk, on a sheet of the same size (%d sheets)" % [body, Look.cuts(body)[k]["name"], its.size()])
		# The hands over the keg hold no hair, so they need no sheet of their own for a haircut.
		var skin: int = Look.pieces(body).filter(func(p): return p["id"] == "skin").map(func(p): return int(p["n"]))[0]
		var hands: Dictionary = Look._index(body)["sheets"].get("body/tools/%s_keg_over.png" % body, {})
		_check(not hands.is_empty() and (hands["colours"] as Array).all(func(c): return int(c[1]) == skin), "%s: the sheet of the hands over the keg holds nothing but skin and its outline" % body)
	# Coloured once.
	Look.keep_only([])
	var look := _all("man")
	var n := Look.baked
	var one := Look.texture("body/man_walk_down.png", look)
	var two := Look.texture("body/man_walk_down.png", look.duplicate())
	_check(one == two and Look.baked == n + 1, "a sheet is coloured once, and is the same picture after that")
	Look.texture("body/man_walk_down.png", _all("man", 2))
	Look.keep_only([look])
	_check(Look._made.size() == 1 and Look.texture("body/man_walk_down.png", look) == one, "looks nobody wears any more are let go")
	Look.keep_only([])


func _words() -> void:
	_check(Look.clean(null, "woman") == {"body": "woman"} and Look.clean("rubbish", "man") == {"body": "man"} and Look.clean({}, "man") == {"body": "man"}, "a save without a look, or with rubbish for one, is drawn as the body it had")
	_check(Look.clean({"body": "dragon", "hair": "nonsense", "wings": "big", "skin": 7}, "woman") == {"body": "woman"}, "words this game does not know are left out")
	var all := _all("woman", 2)
	_check(Look.clean(JSON.parse_string(JSON.stringify(all)), "man") == all, "a look comes through a save as it was")
	_check(Look.key({"body": "man", "hair": "own"}) == "" and Look.key(all) != Look.key(_all("woman", 1)), "(two looks are told apart; one that changes nothing is none)")
	_check(Look.clean_name("  Rowan  ") == "Rowan" and Look.clean_name("Bartholomew the Great") == "Bartholomew" and Look.clean_name("\n\t") == "" and Look.clean_name("abcdefghijklmnop").length() == Look.NAME_MOST, "a name is twelve letters at most, with no spaces round it")
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var seen := {}
	var heads := {}
	for i in 40:
		var l := Look.by_chance("man", dice)
		heads[l.get("cut", Look.OWN)] = true
		seen[Look.key(l)] = true
		if Look.clean(l, "man") != l:
			seen = {}
			break
	_check(seen.size() > 35, "\"Surprise me\" gives another look nearly every time (%d of 40)" % seen.size())
	_check(heads.size() == Look.cuts("man").size() and heads.size() == 4, "and with every haircut there is (%s)" % ", ".join(heads.keys()))


# --- The making screen ------------------------------------------------------------------------------

func _maker(inputs := []) -> Maker:
	var m := Maker.new()
	m.inputs = inputs if not inputs.is_empty() else [PlayerInput.make("any")]
	m.look = {"body": "man"}
	m.instead = "Character 3"
	root.add_child(m)
	return m


func _press(m, b: JoyButton, device := 0, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.device = device
	e.pressed = down
	m._input(e)


func _tap(m, b: JoyButton, device := 0) -> void:
	_press(m, b, device)
	_press(m, b, device, false)


func _key(m, code: Key, letter := "") -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	if letter != "":
		e.unicode = letter.unicode_at(0)
	m._input(e)


## The letter `ch` on the controller, walking the grid with the d-pad.
func _pad_letter(m, ch: String) -> void:
	for guard in 3:
		if m.letters().contains(ch):
			break
		_tap(m, JOY_BUTTON_Y)
	var to: int = m.letters().find(ch)
	for guard in 40:
		if m.key_at == to:
			break
		var here := Vector2i(m.key_at % Maker.KEYS, m.key_at / Maker.KEYS)
		var there := Vector2i(to % Maker.KEYS, to / Maker.KEYS)
		if here.y != there.y:
			_tap(m, JOY_BUTTON_DPAD_DOWN if there.y > here.y else JOY_BUTTON_DPAD_UP)
		else:
			_tap(m, JOY_BUTTON_DPAD_RIGHT if there.x > here.x else JOY_BUTTON_DPAD_LEFT)
	_tap(m, JOY_BUTTON_A)


func _screen() -> void:
	var got: Array = []
	var backs := [0]
	var m := _maker()
	m.made.connect(func(l, n): got.append([l, n]))
	m.back.connect(func(): backs[0] += 1)
	await _frames(3)
	var ids: Array = m.rows().map(func(r): return r["id"])
	_check(ids.slice(0, 2) == ["name", "body"] and ids.slice(-2) == ["chance", "done"] and ["cut", "hair", "skin", "scarf", "shirt", "trousers", "boots"].all(func(x): return x in ids), "the rows: name, body, haircut, hair, skin, every piece of clothing, a surprise and done (%s)" % str(ids))
	_check(m.row_rect(ids.size() - 1).end.y <= Maker.LEFT.end.y - 4.0, "(all of them on the paper)")

	# On a controller.
	_tap(m, JOY_BUTTON_START)
	_check(got == [[{"body": "man"}, ""]], "Start at once: today's look, no name of its own")
	got.clear()
	_check(m.name_now() == "Character 3", "(shown as \"Character 3\")")
	_tap(m, JOY_BUTTON_A)
	_check(m.typing and m.foot_items()[0] == ["pad_a", "letter"], "A on the name opens the letters")
	for ch in "Bree 2":
		if ch == " ":
			m.key_at = m.letters().length()
			_tap(m, JOY_BUTTON_A)
		else:
			_pad_letter(m, ch)
	_check(m.name_now() == "Bree 2", "a name with a capital, a space and a number, written with the d-pad (\"%s\")" % m.name_now())
	_tap(m, JOY_BUTTON_X)
	_tap(m, JOY_BUTTON_X)
	_check(m.name_now() == "Bree", "X takes a letter back")
	_tap(m, JOY_BUTTON_B)
	_check(not m.typing and backs[0] == 0, "B closes the letters and not the screen")
	while m.on() != "body":
		_tap(m, JOY_BUTTON_DPAD_DOWN)
	_tap(m, JOY_BUTTON_DPAD_RIGHT)
	_check(m.body() == "woman", "right on Body: the woman")
	while m.on() != "hair":
		_tap(m, JOY_BUTTON_DPAD_DOWN)
	_tap(m, JOY_BUTTON_DPAD_RIGHT)
	_tap(m, JOY_BUTTON_A)
	_check(m.look["hair"] == Look.colours("woman", "hair")[2]["id"], "right and A go through the colours")
	for i in Look.colours("woman", "hair").size() - 2:
		_tap(m, JOY_BUTTON_DPAD_RIGHT)
	_check(not m.look.has("hair"), "and round to the first, today's")
	_tap(m, JOY_BUTTON_DPAD_LEFT)
	var turned: int = m.turn
	_tap(m, JOY_BUTTON_RIGHT_SHOULDER)
	_check(m.turn == posmod(turned + 1, 4), "RB turns the character")
	_tap(m, JOY_BUTTON_LEFT_SHOULDER)
	_tap(m, JOY_BUTTON_LEFT_SHOULDER)
	_check(m.turn == posmod(turned - 1, 4), "LB the other way")
	var was: Dictionary = m.look.duplicate()
	_tap(m, JOY_BUTTON_Y)
	_check(m.look != was and m.body() == "woman" and m.name_now() == "Bree", "Y surprises: another look, the same body and name")
	_check(["pad_x", "undo"] in m.foot_items(), "(and says that X undoes it)")
	_tap(m, JOY_BUTTON_Y)
	_tap(m, JOY_BUTTON_X)
	_check(m.look == was and m.name_now() == "Bree" and not ["pad_x", "undo"] in m.foot_items(), "X brings back the look picked by hand, after two surprises as well")
	_tap(m, JOY_BUTTON_X)
	_check(m.look == was, "(once)")
	# A direction held goes on by itself, let go it stops.
	m.row = 0
	_press(m, JOY_BUTTON_DPAD_DOWN)
	_check(m.row == 1, "(a press counts once)")
	for i in 40:
		m._process(1.0 / 60.0)
	var far: int = m.row
	_press(m, JOY_BUTTON_DPAD_DOWN, 0, false)
	for i in 40:
		m._process(1.0 / 60.0)
	_check(far >= 3 and m.row == far, "a direction held goes on, and stops when let go (row %d)" % far)
	while m.on() != "done":
		_tap(m, JOY_BUTTON_DPAD_UP)
	_tap(m, JOY_BUTTON_A)
	_check(got.size() == 1 and got[0][0] == m.look and got[0][1] == "Bree", "A on Done hands over the look and the name")
	_tap(m, JOY_BUTTON_B)
	_check(backs[0] == 1, "B goes back")
	m.queue_free()
	await _frames(1)

	# On the keys and with the mouse.
	m = _maker()
	await _frames(2)
	_key(m, KEY_ENTER)
	for ch in "Wren of Dee":
		_key(m, KEY_SPACE if ch == " " else (KEY_A + ("ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(ch.to_upper()))) as Key, ch)
	_check(m.name_now() == "Wren of Dee" and m.typing, "typed on the keys, W, A, S, D, Q, E and R among them (\"%s\")" % m.name_now())
	for ch in "xyz":
		_key(m, KEY_X, ch)
	_check(m.called.length() == Look.NAME_MOST, "it stops at twelve letters")
	_key(m, KEY_BACKSPACE)
	_key(m, KEY_ENTER)
	_check(m.name_now() == "Wren of Dee" and not m.typing, "Backspace takes back, Enter closes")
	_key(m, KEY_DOWN)
	_key(m, KEY_D, "d")
	_check(m.body() == "woman", "down, and D: right")
	was = m.look.duplicate()
	_key(m, KEY_R, "r")
	_key(m, KEY_E, "e")
	_check(m.look != was and m.turn == 1, "R surprises, E turns")
	_check(m.name_now() == "Wren of Dee", "and the name that was typed stays")
	_key(m, KEY_Z, "z")
	_check(m.look == was, "Z undoes the surprise")
	_key(m, KEY_R)
	var chanced: Dictionary = m.look.duplicate()
	m.choose("hair", 1)
	if m.look == chanced:            # (the surprise had picked that one itself, one time in a few: nothing was changed)
		m.choose("hair", 2)
	var by_hand: Dictionary = m.look.duplicate()
	_key(m, KEY_Z)
	_check(m.look == by_hand, "not once something was picked by hand after it")
	await _frames(2)
	for s in m.spots:
		_check((s[0] as Rect2).position.x >= 0.0 and Rect2(Vector2.ZERO, Maker.SCREEN).encloses(s[0]), "(the mouse's \"%s\" is on the screen)" % s[1]) if s[1] in ["row", "body"] else null
	_check(["row", "less", "more", "choice", "body"].all(func(w): return m.spots.any(func(s): return s[1] == w)), "the mouse has the rows, their arrows, the choices and the character")
	m.queue_free()
	await _frames(1)

	# On the name, whoever just types is typing the name.
	for first in "qErRwasd7":
		m = _maker()
		was = m.look.duplicate()
		var key: Key = KEY_7 if first == "7" else (KEY_A + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(first.to_upper())) as Key
		_key(m, key, first)
		_key(m, KEY_R, "r")
		_check(m.called == first + "r" and m.typing and m.look == was and m.turn == 0 and m.on() == "name", "on the Name row \"%s\" starts the name with that letter, and nothing else happens (\"%s\")" % [first, m.called])
		m.queue_free()
		await _frames(1)
	m = _maker()
	for ch in "Q7":
		_key(m, KEY_Q if ch == "Q" else KEY_7, ch)
	_key(m, KEY_ENTER)
	_key(m, KEY_X, "x")
	_check(m.name_now() == "Q7x", "typing again later goes on from the name there is")
	_key(m, KEY_ENTER)
	_key(m, KEY_BACKSPACE)
	_check(m.name_now() == "Q7" and m.typing, "and Backspace there takes a letter back")
	_key(m, KEY_ENTER)
	_key(m, KEY_DOWN)
	_check(m.on() == "body", "the arrows still leave the row")
	var held_key := InputEventKey.new()
	held_key.physical_keycode = KEY_W
	held_key.unicode = "w".unicode_at(0)
	held_key.pressed = true
	m._input(held_key)
	held_key.echo = true
	m._input(held_key)
	_check(m.on() == "name" and m.name_now() == "Q7" and not m.typing, "a W still held from the row below writes nothing")
	m.queue_free()
	await _frames(1)

	# Two players: only the one whose character it is.
	m = _maker([PlayerInput.make("kbm"), PlayerInput.make("pad", 1)])
	m.who = 1
	_key(m, KEY_S)
	_tap(m, JOY_BUTTON_DPAD_DOWN, 0)
	_check(m.row == 0, "with two players, the other's controls do nothing")
	_tap(m, JOY_BUTTON_DPAD_DOWN, 1)
	_check(m.row == 1, "and your own do")
	m.queue_free()
	await _frames(1)


# --- The list of characters ---------------------------------------------------------------------------

func _pick(inputs: Array) -> SavePick:
	var s := SavePick.new()
	s.inputs = inputs
	root.add_child(s)
	return s


func _list() -> void:
	# A character from before there were looks.
	var old := Save.fresh(C)
	old.erase("look")
	Save.write(C, old)
	var plain := FileAccess.get_file_as_string(Save.path(C, str(old["id"])))
	_check(not plain.contains("\"look\""), "(a save from before)")
	var got: Array = []
	var s := _pick([PlayerInput.make("pad", 0)])
	s.chosen.connect(func(cs, w): got.append([cs, w]))
	await _frames(3)
	_check(s.body_of(0) == "man" and str(s.label_of(0)[0][0]) == str(old["name"]), "it is on the list as it was")
	_check(["pad_y", "change"] in s.foot_items(), "Y is \"change\"")
	_tap(s, JOY_BUTTON_Y)
	await _frames(1)
	_check(s.maker != null and s.maker.name_now() == str(old["name"]) and s.maker.called == "" and s.maker.look == {"body": "man"}, "it opens the making screen with what the character is")
	s.maker.go_back()
	await _frames(2)
	_check(s.maker == null and FileAccess.get_file_as_string(Save.path(C, str(old["id"]))) == plain, "back out of it: nothing is written")
	_tap(s, JOY_BUTTON_Y)
	await _frames(1)
	s.maker.look = _all("woman")
	s.maker.called = "Wilhelmina"
	s.maker.finish()
	await _frames(2)
	var now := Save.read(C, str(old["id"]))
	_check(now.get("look") == _all("woman") and now["name"] == "Wilhelmina" and now.get("bag") == old.get("bag") and now.get("weapons") == old.get("weapons"), "changed and named: saved, with everything it carried")
	_check(s.body_of(0) == "woman" and str(s.label_of(0)[0][0]) == "Wilhelmina" and s.step == 0 and s.locked == [false], "the list shows it, and nobody has picked yet")
	_check(SavePick.name_kind("Rowan") == "bold" and Plain.width("WWWWWWWWWWWW", SavePick.name_kind("WWWWWWWWWWWW")) <= SavePick.LABEL_W, "the widest name fits its label, in smaller letters")
	# A new one.
	_tap(s, JOY_BUTTON_DPAD_RIGHT)
	_tap(s, JOY_BUTTON_A)
	await _frames(1)
	_check(s.maker != null and s.step == 0 and s.maker.name_now() == "Character 2", "\"New character\" opens the making screen")
	_tap(s.maker, JOY_BUTTON_B)
	await _frames(2)
	_check(s.maker == null and s.locked == [false], "B: back on the list, nothing picked")
	_tap(s, JOY_BUTTON_A)
	await _frames(1)
	s.maker.look = _all("man", 2)
	_tap(s.maker, JOY_BUTTON_START)
	await _frames(2)
	_check(s.step == 1 and Save.ids(C).size() == 1, "made: on to the worlds, and nothing is written before the game starts")
	_tap(s, JOY_BUTTON_A)
	await _frames(40)
	_check(got.size() == 1 and got[0][0][0]["look"] == _all("man", 2) and got[0][0][0]["name"] == "Character 2" and got[0][0][0].get("unsaved", false), "the new character has its look, and \"Character 2\" for want of a name")
	s.queue_free()
	await _frames(2)


# --- Before the cave, and up its stairs ------------------------------------------------------------------

func _cave() -> void:
	var boot := Boot.new()
	root.add_child(boot)
	await _frames(3)
	var pads := [PlayerInput.make("script"), PlayerInput.make("script")]
	boot._chosen("cave", pads)
	await _frames(2)
	_check(is_instance_valid(boot.maker) and boot.game == null and boot.maker.who == 0 and boot.maker.name_now() == "Character 1" and boot.maker.body() == "man", "the tutorial cave starts with the making screen")
	boot.maker.look = _all("woman", 2)
	boot.maker.called = "Ailsa"
	boot.maker.finish()
	await _frames(2)
	_check(boot.maker.who == 1 and boot.maker.name_now() == "Character 2" and boot.maker.body() == "woman", "then player two makes theirs")
	boot.maker.go_back()
	await _frames(2)
	_check(boot.maker.who == 0 and boot.maker.called == "Ailsa" and boot.maker.look == _all("woman", 2), "B goes back to the first, as it was left")
	boot.maker.finish()
	await _frames(2)
	boot.maker.look = _all("man", 3)
	boot.maker.finish()
	await _frames(12)
	var cave = boot.game
	_check(cave != null and not is_instance_valid(boot.maker) and cave.players.size() == 2 and cave.players[0].look == _all("woman", 2) and cave.players[0].character == "woman" and cave.players[0].called == "Ailsa" and cave.players[1].look == _all("man", 3),
		"in the cave both are as they were made")
	var film = load("res://scripts/cave/boat_intro.gd").film(cave.players)
	_check(film.looks == [_all("woman", 2), _all("man", 3)] and film._sheet(0, "body/%s_walk_right.png") == Look.texture("body/woman_walk_right.png", _all("woman", 2)), "and in the boat of the opening")
	var bow := ["wooden_shortbow", "wooden_bow_grip", "plain_string", ["volley"], "wooden_arrows"]
	boot._out_of_cave({"builds": [bow, bow.duplicate(true)], "owned": [], "spirit": [true, true]})
	await _game_up(boot)
	await _frames(20)
	var g = boot.game
	_check(g is Highlands and g.players.size() == 2 and g.players[0].look == _all("woman", 2) and g.players[0].called == "Ailsa" and g.players[1].called == "Character 2", "up the stairs they are the same, in the Highlands")
	var c := Save.read(C, "character_1")
	_check(c.get("look") == _all("woman", 2) and c["name"] == "Ailsa" and boot.given_looks.is_empty(), "and saved")
	boot.queue_free()
	await _frames(3)
	paused = false


func _game_up(boot) -> void:
	var from := Time.get_ticks_msec()
	while not (boot.game is Highlands and boot.game.is_inside_tree()) and Time.get_ticks_msec() - from < 120000:
		await process_frame


# --- In the game ----------------------------------------------------------------------------------------

func _game() -> void:
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")]
	g.given_looks = [{"look": _all("man", 1, 2), "name": "Rowan"}, {"look": _all("woman", 2), "name": "Bramble and more"}]      # (his hair is long: the dearest sheets)
	g.world_seed = 424242
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(10)
	var p = g.players[0]
	var q = g.players[1]
	_check(p.called == "Rowan" and q.called == Look.clean_name("Bramble and more") and p.character == "man" and q.character == "woman", "two characters with looks and names of their own")
	_check(p.look.get("cut") == "long" and p.dressed("body/hand/man_hammer_over.png") != Art.texture("body/hand/man_hammer_over.png"), "his hair is long, also with a hammer")
	_check(p.dressed("body/man_walk_down.png") != Art.texture("body/man_walk_down.png") and q.dressed("body/woman_walk_down.png") != Art.texture("body/woman_walk_down.png"), "both walk in their colours")
	# Every weapon they carry, turned to in a fight for the first time: its sheets were made before, on a thread.
	var from := Time.get_ticks_msec()
	while (g.look_ahead.busy() or Time.get_ticks_msec() - from < 200) and Time.get_ticks_msec() - from < 60000:
		await _frames(1)
	_check(not g.look_ahead.busy(), "the pictures of all they carry are ready (%d ms after the start)" % (Time.get_ticks_msec() - from))
	var before := [Look.baked, Art._cache.size()]
	var turned: Array = []
	for w in 4:
		g.swap_weapon(0)
		turned.append(str(p.weapon["weapon"]))
		p.input.move = Vector2.RIGHT
		for i in 150:
			p.input.attack_held = i % 60 < 50
			p.input.attack_pressed = i % 12 == 0
			await _frames(1)
		p.input.attack_held = false
		await _frames(60)
	var late: Array = Art._cache.keys().slice(before[1]).filter(func(rel): return str(rel).begins_with("body/") and Art._cache[rel] != null)
	_check(turned.size() == 4 and "staff" in turned and "hammer" in turned and Look.baked == before[0] and late.is_empty(), "turning to each weapon and swinging it colours and reads no picture of the body (%s: %d coloured, %s)" % [", ".join(turned), Look.baked - before[0], str(late)])
	var mined := Look._made.keys()
	for tool in ["pickaxe", "axe", "mallet"]:
		g.tools.hold_tool(0, tool)
		p.input.attack_held = true
		await _frames(40)
		p.input.attack_held = false
		await _frames(20)
	g.tools.hold_weapon(0)
	await _frames(20)
	late = Look._made.keys().filter(func(k): return not k in mined)
	_check(late.is_empty(), "nor does taking a tool in hand and swinging it (%s)" % str(late))
	# A weapon taken off is still made ready.
	g.look_ahead.waiting.clear()
	Look.keep_only([])
	g.set_hands_empty(0, true)
	g.look_ahead.waiting.clear()
	g.ahead_all(0)
	var taken_off: String = HandArt.DIR + HandArt.under_sheet("%s_%s" % [p.character, g.builds[0].compute()["weapon"]])
	_check(p.weapon.is_empty() and g.look_ahead.waiting.any(func(w): return w[0] == taken_off), "with the hands empty, the weapon that was taken off is made ready too (%s)" % taken_off)
	g.set_hands_empty(0, false)
	while g.look_ahead.busy():
		await _frames(1)
	# A whole chain of blows colours nothing more.
	var n := Look.baked
	var swings := 0
	p.input.move = Vector2.RIGHT
	for i in 200:
		p.input.attack_held = true
		p.input.attack_pressed = i % 12 == 0
		if p.current_step >= 0:
			swings += 1
		p.queue_redraw()
		await _frames(1)
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	_check(swings > 30 and Look.baked - n <= 6, "every blow's sheets were coloured before the fight (%d more in %d frames of blows)" % [Look.baked - n, swings])
	var held: Dictionary = p._held()
	_check(not held.is_empty() and held["hand"]["under"] == Look.texture(HandArt.DIR + HandArt.under_sheet("man_%s" % held["kind"]), p.look), "and the weapon is held by a coloured hand")
	# The names.
	var tags: Array = g.fx_layer.get_children().filter(func(x): return x.get_script() == NameTag)
	_check(tags.size() == 2 and tags.all(func(x): return x.visible and x.shown == x.player.called), "with two on one screen, both have their name over their head")
	var over: Vector2 = tags[0].global_position - tags[0].player.global_position
	_check(over.y < -30.0 and absf(over.x) < 2.0, "(over it: %s)" % str(over))
	p.hide()
	await _frames(2)
	_check(not tags[0].visible, "a player who is not to be seen has none")
	p.show()
	# The forge room's double.
	if g.room != null:
		g.room.enter(0)
		for i in 200:
			await _frames(1)
			if g.room.doubles.has(0):
				break
		_check(g.room.doubles.has(0) and g.room.doubles[0].look == p.look and g.room.doubles[0].character == "man", "down in the forge room they look the same")
	# What a save keeps.
	g.queue_free()
	await _frames(3)
	var alone = Highlands.new()
	alone.inputs = [PlayerInput.make("script")]
	alone.world_seed = 424242
	alone.with_foes = false
	alone.with_events = false
	alone.welcome = false
	var c := Save.fresh(C)
	c["look"] = _all("woman")
	c["name"] = "Isla"
	alone.characters = [c]
	alone.world_save = Save.fresh(Save.WORLDS)
	alone.world_save["seed"] = 424242
	root.add_child(alone)
	await _frames(10)
	_check(alone.players[0].character == "woman" and alone.players[0].called == "Isla" and not alone.fx_layer.get_children().any(func(x): return x.get_script() == NameTag), "player one is the woman when their character is; alone there is no name over your own head")
	alone.save_now(true)
	var kept := Save.read(C, str(c["id"]))
	_check(kept.get("look") == _all("woman") and kept["name"] == "Isla", "the game's own saving keeps the look and the name")
	alone.queue_free()
	await _frames(3)
