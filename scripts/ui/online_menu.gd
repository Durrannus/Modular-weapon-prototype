extends CanvasLayer
## The "Play online" screen. Each player first picks who they are (and the host which world: boot.gd shows the usual
## pick screen for that). Then the host sends their code to their friend, who types or pastes it and joins. When both
## are connected the host starts the game. The work is done by the session (scripts/net/session.gd); this screen only
## shows what it says and passes on the button presses.
##
## HOW FAR IT GOT, IN WORDS (on 10 November a friend could not get in, and nobody could tell why): both screens show
## the way in as a list of steps, each with a mark for done, under way, or stuck, and a stuck one says what to do.

signal back                  # leave for the title screen
signal pick(kind: String)    # "host" or "join": the player picks who they are first (and the host the world)
signal alone                 # the host goes on without the friend who dropped out

## THE LOOK (version 141, the start screens kit's part 5: "Use the title's background, shade and logo. Put the online
## menu's items and the lobby text in the title's centred menu style", Claude's to lay out; all of it a STAND-IN
## until the proper art): the title's picture, shade and logo, and under the logo one centred column: the view's
## name, what the session says, then the buttons as the title's rows (plain words; the one with the focus bold, in
## the cursor's pale gold, a small diamond each side). The Buttons, the address field and what they do are as
## before. A on a controller presses the focused button since this version (before, only keys did).

const KEPT := "The game saves by itself: the world on the host's computer, each character on its own player's."
const ONLY_THEM := "Send it to your friend only: it holds your home's address."     # (the Overseer's words)
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Title := preload("res://scripts/ui/title.gd")
const Pad := preload("res://scripts/input_setup.gd")
const SteamLink := preload("res://scripts/net/steam_link.gd")
const Version := preload("res://scripts/version.gd")
## Through Steam (28 December 2026, steam_link.gd): two views of their own, "steam_host" and "steam_join", shown only in a
## copy with Steam built in while Steam runs. The code's views are as they were.
const STEAM_NAMES := {"steam_host": "HOSTING ON STEAM", "steam_join": "JOIN A STEAM FRIEND"}

const SCREEN := Vector2(640, 360)
const BACK := "title/highlands.png"     # the title's picture
const INK := Color8(214, 204, 184)      # a row that is not picked (the title's)
const BAD := Color8(232, 110, 98)       # what went wrong: a red that reads on the dark picture
const SAVED := "user://online.cfg"
const WIDTH := 384.0
const WIDE := 480.0                     # the column of the views with steps in them
const TOP := 146.0                      # where the column starts, under the logo
const TOP_HIGH := 20.0                  # and in the views that leave the logo out to have the room
const ROW_H := 17.0                     # a button's row
const FIELD_W := 330.0
const STEP_H := 13.0                    # a line of a step
const GOOD := Color8(150, 200, 140)     # the mark of a step that is done
const DARK := 0.45                      # how much darker the picture is behind the words
const GAP := 6.0                        # between the words and the buttons

var session            # the online session, made by boot.gd before this is shown
var view := ""         # "choose", "host", "let_in" (a page of hosting) or "join"
var start_view := ""   # the view to open with ("" works it out)
var root: Control
var box: VBoxContainer
var info: Label        # the long text in the middle
var status: Label      # what the session says is going on
var problem: Label     # the last thing that went wrong
var address_box: LineEdit
var start_buttons: Array = []
var copy_button: Button
var join_button: Button
var alone_button: Button   # "Play on alone": after a game whose friend dropped out, until they are back
var way: Control        # the steps, drawn (session.steps())
var code_box: Control   # this computer's code, drawn big
var way_lines: Array = []   # [[mark or "", words]], as they are drawn
var letters: Control    # the letters to pick with a controller (null: shut)
var letter_at := Vector2i.ZERO
var stick_free := true
var clock := 0.0
var art: Control        # the background, drawn under everything
var steam: Node         # the Steam link (steam_link.gd), or null in a copy without Steam
var friend_box: VBoxContainer   # "steam_join": a row for each friend who is hosting


func _ready() -> void:
	layer = 20
	Input.set_custom_mouse_cursor(null)
	root = Control.new()
	root.size = SCREEN
	add_child(root)
	art = Control.new()
	art.size = SCREEN
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_back)
	root.add_child(art)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	root.add_child(box)
	session.lobby_changed.connect(_refresh)
	_link_steam()
	# Coming back from a game that just ended, the two computers are still connected.
	if session.peer != null and session.steam_way:
		_show("steam_host" if session.hosting else "steam_join")
	elif session.peer != null:
		_show("host" if session.hosting else "join")
	elif start_view == "join" and session.by_steam and steam != null:
		_show("steam_join")
	elif start_view == "host":
		_host()
	else:
		_show(start_view if start_view != "" else "choose")
		# (The friend dropped out, or the line broke: this computer tries to get back in by itself.)
		if view == "join" and session.notice != "" and _saved_address() != "":
			_join()


func _process(delta: float) -> void:
	clock += delta
	if way != null and way_lines.any(func(l): return l[0] == "wait"):
		way.queue_redraw()


## The title's picture, its shade and the logo, and the picture darkened a little more behind the column of words.
func _draw_back() -> void:
	var back := Art.texture(BACK)
	if back != null:
		art.draw_texture_rect(back, Rect2(Vector2.ZERO, SCREEN), false)
	else:
		art.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color8(12, 10, 12))
	var shade := Art.texture(Title.TITLE_SHADE)
	if shade != null:
		art.draw_texture_rect(shade, Rect2(Vector2.ZERO, SCREEN), false)
	var logo := Art.texture(Title.LOGO) if Title.NAME == Title.LOGO_NAME else null
	if view != "choose":
		# (The other views need the room: no logo, the whole picture darker.)
		art.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(Color8(6, 5, 8), 0.72))
		return
	if logo != null:
		art.draw_texture(logo, Title.LOGO_AT)
	else:
		Plain.text(art, Vector2(0, Title.LOGO_AT.y + 12.0), Title.NAME, "big", Color8(246, 232, 200), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	# (A band as wide as the screen that comes in over 40 dots, so it has no edge anywhere.)
	for y in range(int(TOP) - 44, int(SCREEN.y)):
		art.draw_rect(Rect2(0.0, float(y), SCREEN.x, 1.0), Color(Color8(6, 5, 8), DARK * clampf(float(y - (int(TOP) - 44)) / 40.0, 0.0, 1.0)))


# --- Building each view ---------------------------------------------------------------

func _wide() -> float:
	return WIDTH if view == "choose" else WIDE


func _show(v: String) -> void:
	view = v
	_shut_letters()
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.position = Vector2(floorf((SCREEN.x - _wide()) * 0.5), TOP if v == "choose" else TOP_HIGH)
	box.custom_minimum_size = Vector2(_wide(), 0)
	box.size = Vector2(_wide(), 0)
	art.queue_redraw()
	start_buttons = []
	copy_button = null
	join_button = null
	alone_button = null
	address_box = null
	way = null
	way_lines = []
	code_box = null
	friend_box = null
	if v == "choose":
		session.by_steam = false
	_heading(STEAM_NAMES[v] if STEAM_NAMES.has(v) else {"choose": "PLAY ONLINE", "host": "HOSTING A GAME", "let_in": "LET YOUR FRIEND IN", "join": "JOINING A GAME"}[v])
	info = _text("", Plain.DIM)
	_gap(GAP)
	status = null
	var first: Control = null
	match v:
		"choose":
			info.text = "Two players, one on each computer, each with their own character. One of you hosts, in one of their worlds, and sends the other the code the game shows. The other joins with that code. You both need the same version of the game: the number in the bottom-left corner.\n\n" + KEPT + " A copy of your saves is kept from before each game."
			first = _button("Host a game", func(): pick.emit("host"))
			_button("Join a game", func(): pick.emit("join"))
			_steam_rows()
			_button("Back", func(): back.emit())
		"host":
			info.text = _who_line()
			_steps_box()
			_code_line("YOUR CODE")
			start_buttons = [_button("Play the Highlands together", func(): session.start("highlands", session.world))]
			copy_button = _button("Copy my code", _copy)
			_button("Let my friend in (they get no answer)", func(): _show("let_in"))
			if session.played:
				alone_button = _button("Play on alone", func(): alone.emit())
			start_buttons.append(_button("Play the tutorial cave", func(): session.start("cave")))
			start_buttons.append(_button("Play in the test arena", func(): session.start("arena")))
			_button("Stop hosting", _stop)
			first = copy_button
		"let_in":
			info.text = "When your friend gets no answer, it is your router or Windows that turns them away.\n\nAsk them for the code on THEIR screen and put it here. Your computer then knocks at theirs again and again, and that opens the way for them. They only have to leave their game trying."
			_field("Your friend's code", "", func(): _let_in())
			_button("Paste", _paste)
			join_button = _button("Let them in", _let_in)
			_button("Back", func(): _show("host"))
			first = address_box
		"join":
			info.text = _who_line() + "\nType or paste the code on your friend's screen."
			_field("Your friend's code, such as 4D8G-4HD0-R2M0-250Y", _saved_address(), func(): _join())
			_button("Paste", _paste)
			join_button = _button("Join", _join)
			_steps_box()
			copy_button = _button("Copy my own code", _copy)
			_button("Back", _stop)
			first = address_box
		"steam_host", "steam_join":
			first = _steam_view(v)
	problem = _text("", BAD)
	_refresh()
	if first != null:
		first.grab_focus.call_deferred()


## Who this player is, and the host's world.
func _who_line() -> String:
	var me := str(session.character.get("name", ""))
	if me == "":
		return ""
	var who := "You are %s." % me
	var hosts := view in ["host", "steam_host"]
	if hosts and not (session.world as Dictionary).is_empty():
		who = "You are %s, in %s." % [me, str(session.world.get("name", "a new world"))]
	if session.notice != "":
		# (The last game stopped by itself: why, and that nothing is lost.)
		return "%s\n%s" % [session.notice + ("" if session.notice.contains("save") else (" Your character and your world are saved." if hosts else " Your character is saved.")), who]
	return who + "\n" + KEPT


func _field(hint: String, was: String, done: Callable) -> void:
	address_box = LineEdit.new()
	address_box.placeholder_text = hint
	address_box.text = was
	address_box.max_length = 80
	address_box.custom_minimum_size = Vector2(FIELD_W, 20)
	_style_field(address_box)
	address_box.text_submitted.connect(func(_t): done.call())
	box.add_child(address_box)


## The way in, step by step.
func _steps_box() -> void:
	way = Control.new()
	way.mouse_filter = Control.MOUSE_FILTER_IGNORE
	way.draw.connect(_draw_way)
	box.add_child(way)


func _code_line(over: String) -> void:
	code_box = Control.new()
	code_box.custom_minimum_size = Vector2(_wide(), 45.0)
	code_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	code_box.draw.connect(func():
		var code: String = session.code()
		Plain.text(code_box, Vector2(0, 2), over if code != "" else "", "caps", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, _wide())
		# The first four groups are enough to type; the rest, where there is a rest, is a help for the computers.
		var short := code.left(19)
		var more := code.substr(19)
		var w := Plain.width(short, "bold") + (Plain.width(more, "text") if more != "" else 0.0)
		var x := floorf((_wide() - w) * 0.5)
		x += Plain.text(code_box, Vector2(x, 13), short, "bold", Plain.SEL)
		if more != "":
			Plain.text(code_box, Vector2(x, 14), more, "text", Plain.DIM)
		if code != "":
			Plain.text(code_box, Vector2(0, 28), ONLY_THEM, "text", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, _wide()))
	box.add_child(code_box)


func _draw_way() -> void:
	var y := 0.0
	for l in way_lines:
		var mid := Vector2(5.5, y + 6.5)
		match str(l[0]):
			"ok":
				way.draw_polyline(PackedVector2Array([mid + Vector2(-3, 0), mid + Vector2(-1, 2.5), mid + Vector2(3.5, -3)]), GOOD, 1.5)
			"bad":
				way.draw_line(mid + Vector2(-2.5, -2.5), mid + Vector2(2.5, 2.5), BAD, 1.5)
				way.draw_line(mid + Vector2(-2.5, 2.5), mid + Vector2(2.5, -2.5), BAD, 1.5)
			"wait":
				for k in 3:
					way.draw_rect(Rect2(mid + Vector2(-4.0 + 3.0 * float(k), 0.0), Vector2(2, 2)), Color(Plain.SEL, 1.0 if int(clock * 3.0) % 3 == k else 0.35))
			"todo":
				way.draw_rect(Rect2(mid + Vector2(-2, -2), Vector2(4, 4)), Color(Plain.DIM, 0.6), false, 1.0)
		Plain.text(way, Vector2(16, y), str(l[1]), "text", BAD if l[2] == "bad" else (Plain.CREAM if l[2] in ["ok", "wait", "say"] else Plain.DIM))
		y += STEP_H


func _gap(tall: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, tall)
	box.add_child(gap)


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(_wide(), 16)
	_font(l, "caps", Plain.HEAD)
	box.add_child(l)


func _text(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(_wide(), 0)
	_font(l, "text", col)
	l.add_theme_constant_override("line_spacing", 0)
	box.add_child(l)
	return l


## One of the plain look's fonts on a label, with the words' drop shadow.
func _font(l: Control, kind: String, col: Color) -> void:
	l.add_theme_font_override("font", Plain.font_of(kind))
	l.add_theme_font_size_override("font_size", Plain.size_of(kind))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Plain.SHADE)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)


## A button as one of the title's rows: a Button with nothing of its own drawn, its words written over it
## (`_draw_row`). The mouse over it gives it the focus, so the mouse and the keys pick the same row.
func _button(text: String, pressed: Callable, into: Control = null) -> Button:
	var b := Button.new()
	b.set_meta("words", text)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(_wide(), ROW_H)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.draw.connect(_draw_row.bind(b))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(func():
		Sounds.play(self, "ui_choose", "click", -10.0)
		pressed.call())
	(box if into == null else into).add_child(b)
	return b


func _draw_row(b: Button) -> void:
	var words := str(b.get_meta("words", ""))
	var on := b.has_focus() and not b.disabled
	var kind := "bold" if on else "text"
	var w := ceilf(Plain.width(words, kind))
	var x := floorf((b.size.x - w) * 0.5)
	var top := floorf((b.size.y - 13.0) * 0.5)
	Plain.text(b, Vector2(x, top - (1.0 if on else 0.0)), words, kind, Plain.SEL if on else (Color(Plain.DIM, 0.45) if b.disabled else INK))
	if on:
		Plain.diamond(b, Vector2(x - 11.5, top + 6.5), 2.5, Plain.SEL)
		Plain.diamond(b, Vector2(x + w + 11.5, top + 6.5), 2.5, Plain.SEL)


func _style_field(field: LineEdit) -> void:
	_font(field, "text", Plain.CREAM)
	field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	field.add_theme_color_override("font_placeholder_color", Color(Plain.DIM, 0.6))
	field.add_theme_color_override("caret_color", Plain.SEL)
	for state in ["normal", "focus", "read_only"]:
		var well := StyleBoxFlat.new()
		well.bg_color = Color(Color8(8, 6, 6), 0.7)
		well.border_color = Plain.SEL if state == "focus" else Color(Plain.DIM, 0.7)
		well.set_border_width_all(1)
		well.content_margin_left = 6
		well.content_margin_right = 6
		well.content_margin_top = 3
		well.content_margin_bottom = 3
		field.add_theme_stylebox_override(state, well)


# --- What the buttons do ----------------------------------------------------------------

func _host() -> void:
	if session.by_steam and steam != null and SteamLink.usable():
		_show("steam_host")
		if not steam.host():
			_refresh()
		return
	session.host()
	_show("host" if session.error == "" else "choose")


func _join() -> void:
	if address_box == null or session.linked:
		return
	var typed := address_box.text.strip_edges()
	if session.join(typed):
		var cfg := ConfigFile.new()
		cfg.set_value("online", "address", typed)
		cfg.save(SAVED)
	_refresh()


func _let_in() -> void:
	if address_box != null and session.let_in(address_box.text.strip_edges()):
		_show("host")
	else:
		_refresh()


## What was copied goes into the field.
func _paste() -> void:
	if address_box != null and address_box.editable:
		address_box.text = DisplayServer.clipboard_get().strip_edges().left(80)
		if join_button != null:
			join_button.grab_focus()


## Stop hosting or joining and go back to the first view.
func _stop() -> void:
	session.close()
	if steam != null:
		steam.leave()
	_show("choose")


func _saved_address() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVED) == OK:
		return str(cfg.get_value("online", "address", ""))
	return ""


func _copy() -> void:
	var code: String = session.code()
	if code != "":
		DisplayServer.clipboard_set(code)
		copy_button.set_meta("words", "Copied. Send it to your friend only")
		copy_button.queue_redraw()


# --- Showing what the session says --------------------------------------------------------

func _refresh() -> void:
	if not is_instance_valid(session) or info == null:
		return
	problem.text = session.error
	if problem.text == "" and steam != null and view in STEAM_NAMES:
		problem.text = steam.why
	problem.visible = problem.text != ""
	var lines: Array = session.steps()
	match view:
		"steam_join":
			_list_friends()
			if session.linked:
				lines.append(["wait", "Waiting for your friend to start the game.%s" % _ping_text()])
		"host", "steam_host":
			if session.linked:
				var them := str((session.their_character as Dictionary).get("name", ""))
				if them != "":
					var same := them == str((session.character as Dictionary).get("name", ""))          # (two "Character 1"s)
					lines.append(["ok", ("They are called %s too.%s" if same else "They are %s.%s") % [them, _ping_text()]])
				else:
					lines.append(["wait", "Waiting for them to say who they are..."])
			for k in start_buttons.size():
				var b: Button = start_buttons[k]
				b.disabled = not session.linked or (k == 0 and ((session.their_character as Dictionary).is_empty() or (session.character as Dictionary).is_empty()))
				b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
				b.queue_redraw()
			if alone_button != null:
				alone_button.visible = not session.linked
			# Once a friend is in, the start button is what you want next.
			if not (start_buttons[0] as Button).disabled and copy_button != null and copy_button.has_focus():
				(start_buttons[0] as Button).grab_focus.call_deferred()
			if code_box != null:
				code_box.queue_redraw()
		"join":
			var busy: bool = session.peer != null
			if session.linked:
				lines.append(["wait", "Waiting for your friend to start the game.%s" % _ping_text()])
			elif session.stuck():
				lines.append(["say", "It keeps trying. On your friend's computer it is nearly always one of these:"])
				lines.append(["", "Windows is stopping the game. A new copy asks once: tick both boxes, then Allow."])
				lines.append(["", "Your friend picks \"Let my friend in\" and puts in your own code:"])
				lines.append(["", session.code()])
				lines.append(["", "Or swap over: you host, and your friend joins you."])
			address_box.editable = not busy
			join_button.disabled = busy
			join_button.focus_mode = Control.FOCUS_NONE if busy else Control.FOCUS_ALL
			join_button.queue_redraw()
			copy_button.visible = busy and not session.linked
	if way != null:
		_lay_way(lines)
	_keep_picked()


## A row that goes away, or that cannot be pressed any more, takes the focus with it, and with nothing picked a controller
## and the arrow keys can do nothing: then the first row that can be pressed is picked. (On the host's page that is the
## start button when a friend is there, else "Copy my code", from which `_refresh` goes on to the start button.)
func _keep_picked() -> void:
	var at := box.get_viewport().gui_get_focus_owner()
	if at != null and at.is_visible_in_tree():
		return
	for c in ([copy_button] if copy_button != null and (start_buttons.is_empty() or (start_buttons[0] as Button).disabled) else []) + box.get_children():
		if c is Button and (c as Button).visible and not (c as Button).disabled:
			(c as Button).grab_focus()
			return


## The steps as lines no wider than the column; the second line of a long one stands under the first.
func _lay_way(lines: Array) -> void:
	way_lines = []
	for l in lines:
		var n := 0
		for words in Plain.lines(str(l[1]), "text", _wide() - 18.0):
			way_lines.append([l[0] if n == 0 else "", words, l[0]])
			n += 1
	way.custom_minimum_size = Vector2(_wide(), STEP_H * float(way_lines.size()) + 5.0)
	way.queue_redraw()


func _ping_text() -> String:
	if session.linked and session.ping_ms >= 0.0:
		return " (ping %d ms)" % roundi(session.ping_ms)
	return ""


# --- The letters, for a controller ---------------------------------------------------------

## With a controller, A on the field opens the letters of a code: the stick or the cross walks them, A writes one, X
## takes the last one away, B or Start is done.
const JoinCode := preload("res://scripts/net/join_code.gd")
const ACROSS := 8
const CELL := 26.0

func _open_letters() -> void:
	if letters != null or address_box == null or not address_box.editable:
		return
	letters = Control.new()
	letters.size = SCREEN
	letters.mouse_filter = Control.MOUSE_FILTER_STOP
	letters.draw.connect(_draw_letters)
	root.add_child(letters)


func _shut_letters() -> void:
	if letters != null:
		letters.queue_free()
		letters = null


func _draw_letters() -> void:
	letters.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0, 0, 0, 0.75))
	var at := Vector2(floorf((SCREEN.x - CELL * ACROSS) * 0.5), 130.0)
	Plain.text(letters, Vector2(0, 70), "YOUR FRIEND'S CODE", "caps", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	Plain.text(letters, Vector2(0, 92), address_box.text + "_", "bold", Plain.SEL, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	for k in JoinCode.LETTERS.length():
		var r := Rect2(at + Vector2(float(k % ACROSS), float(k / ACROSS)) * CELL, Vector2(CELL - 3.0, CELL - 3.0))
		Plain.slot(letters, r)
		var on := Vector2i(k % ACROSS, k / ACROSS) == letter_at
		if on:
			Plain.cursor(letters, r)
		Plain.text(letters, Vector2(r.position.x, r.position.y + 5.0), JoinCode.LETTERS[k], "bold" if on else "text", Plain.SEL if on else Plain.CREAM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var items := [["pad_a", "write"], ["pad_x", "take back"], ["pad_b", "done"]]
	Plain.prompts(letters, Vector2(floorf((SCREEN.x - Plain.prompts_width(items)) * 0.5), 250.0), items)


func _letters_input(event: InputEvent) -> void:
	var step := Vector2i.ZERO
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis != JOY_AXIS_LEFT_X and jm.axis != JOY_AXIS_LEFT_Y:
			return
		var lean := Vector2(Input.get_joy_axis(jm.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(jm.device, JOY_AXIS_LEFT_Y))
		if lean.length() < 0.3:
			stick_free = true
		elif lean.length() > 0.6 and stick_free:
			stick_free = false
			step = Vector2i(int(signf(lean.x)), 0) if absf(lean.x) > absf(lean.y) else Vector2i(0, int(signf(lean.y)))
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT: step = Vector2i.LEFT
			JOY_BUTTON_DPAD_RIGHT: step = Vector2i.RIGHT
			JOY_BUTTON_DPAD_UP: step = Vector2i.UP
			JOY_BUTTON_DPAD_DOWN: step = Vector2i.DOWN
			JOY_BUTTON_A:
				var bare := address_box.text.replace("-", "")
				if bare.length() < 48:
					address_box.text = _in_fours(bare + JoinCode.LETTERS[letter_at.y * ACROSS + letter_at.x])
					Sounds.play(self, "ui_move", "click", -14.0)
			JOY_BUTTON_X:
				address_box.text = _in_fours(address_box.text.replace("-", "").left(-1))
				Sounds.play(self, "ui_back", "click", -14.0, 0.8)
			JOY_BUTTON_B, JOY_BUTTON_START:
				_shut_letters()
				if join_button != null:
					join_button.grab_focus()
				return
	elif event is InputEventKey and event.is_pressed():
		_shut_letters()                 # (a keyboard after all: it types straight into the field)
		address_box.grab_focus()
		return
	if step != Vector2i.ZERO:
		letter_at = Vector2i(posmod(letter_at.x + step.x, ACROSS), posmod(letter_at.y + step.y, JoinCode.LETTERS.length() / ACROSS))
		Sounds.play(self, "ui_move", "click", -18.0)
	letters.queue_redraw()


static func _in_fours(s: String) -> String:
	var out: Array = []
	for at in range(0, s.length(), 4):
		out.append(s.substr(at, 4))
	return "-".join(out)


func _input(event: InputEvent) -> void:
	if letters != null:
		_letters_input(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.is_pressed() and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A \
			and address_box != null and address_box.has_focus() and address_box.editable:
		# (What is there already is an old address or an old code: with a controller a new one starts empty.)
		address_box.text = ""
		_open_letters()
		get_viewport().set_input_as_handled()


## Esc or B steps back; A presses the button with the focus (the game's own accept action is keys only).
func _unhandled_input(event: InputEvent) -> void:
	if Pad.pad_accept(event, self):
		get_viewport().set_input_as_handled()
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE
	var b: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if esc or b:
		get_viewport().set_input_as_handled()
		if view == "let_in":
			_show("host")
		elif view == "choose":
			back.emit()
		else:
			_stop()


# --- Through Steam (28 December 2026) ------------------------------------------------------------

## The Steam link, when this copy has Steam built in. Steam is started only here, the first time this screen is shown.
func _link_steam() -> void:
	steam = SteamLink.get_link(get_tree(), "%d, Godot %s" % [Version.NUMBER, Engine.get_version_info()["string"]])
	if steam == null:
		return
	if not steam.changed.is_connected(_refresh):
		steam.changed.connect(_refresh)
		steam.hosted.connect(func(p): session.use_steam(p, true))
		steam.joining.connect(func(p): session.use_steam(p, false))


## The first view's two rows for Steam, or why there are none (a copy with Steam built in whose Steam is not running).
func _steam_rows() -> void:
	if steam == null:
		return
	if not SteamLink.usable():
		info.text += "\n\nThrough Steam: " + str(steam.why)
		return
	_button("Host through Steam", func():
		session.by_steam = true
		pick.emit("host"))
	_button("Join a Steam friend", func():
		session.by_steam = true
		pick.emit("join"))


## The two Steam views' rows. Returns the one to pick first.
func _steam_view(v: String) -> Control:
	info.text = _who_line()
	_steps_box()
	if v == "steam_host":
		start_buttons = [_button("Play the Highlands together", func(): session.start("highlands", session.world))]
		# (No "invite" row: Steam's own invite box only opens in a game Steam itself started, and this one is not yet.)
		if session.played:
			alone_button = _button("Play on alone", func(): alone.emit())
		start_buttons.append(_button("Play the tutorial cave", func(): session.start("cave")))
		start_buttons.append(_button("Play in the test arena", func(): session.start("arena")))
		return _button("Stop hosting", _stop)
	friend_box = VBoxContainer.new()
	friend_box.add_theme_constant_override("separation", 2)
	box.add_child(friend_box)
	return _button("Back", _stop)


## "steam_join": a row for each friend who hosts a game of ours, made again only when the list has changed.
func _list_friends() -> void:
	if friend_box == null:
		return
	var busy: bool = session.peer != null
	var want: Array = [] if busy else steam.friends.map(func(f): return [str(f["name"]), int(f["lobby"]), bool(f["same"]), str(f["version"])])
	if friend_box.get_meta("shown", []) == want:
		return
	friend_box.set_meta("shown", want)
	var had_focus := friend_box.is_ancestor_of(box.get_viewport().gui_get_focus_owner()) if box.get_viewport().gui_get_focus_owner() != null else false
	for c in friend_box.get_children():
		friend_box.remove_child(c)
		c.queue_free()
	if busy:
		return
	if want.is_empty():
		var none := Label.new()
		none.text = "None of your Steam friends is hosting yet. They pick \"Host through Steam\"."
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(_wide(), 0)
		_font(none, "text", Plain.DIM)
		friend_box.add_child(none)
		return
	for f in steam.friends:
		var friend: Dictionary = f
		var b := _button("Join %s" % str(friend["name"]) if friend["same"] else "%s (another version: %s)" % [str(friend["name"]), str(friend["version"])], func(): steam.join(friend), friend_box)
		b.disabled = not friend["same"]
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
	if had_focus:
		_keep_picked()
