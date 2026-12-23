extends CanvasLayer
## The "Play online" screen. One player hosts and reads out their address; the
## other types it in and joins. When both are connected the host picks what to
## play. The work is done by the session (scripts/net/session.gd); this screen
## only shows what it says and passes on the button presses.

signal back   # leave for the title screen

## THE LOOK (version 141, the start screens kit's part 5: "Use the title's background, shade and logo. Put the online
## menu's items and the lobby text in the title's centred menu style", Claude's to lay out; all of it a STAND-IN
## until the proper art): the title's picture, shade and logo, and under the logo one centred column: the view's
## name, what the session says, then the buttons as the title's rows (plain words; the one with the focus bold, in
## the cursor's pale gold, a small diamond each side). The Buttons, the address field and what they do are as
## before. A on a controller presses the focused button since this version (before, only keys did).

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Title := preload("res://scripts/ui/title.gd")
const Pad := preload("res://scripts/input_setup.gd")

const SCREEN := Vector2(640, 360)
const BACK := "title/highlands.png"     # the title's picture
const INK := Color8(214, 204, 184)      # a row that is not picked (the title's)
const BAD := Color8(232, 110, 98)       # what went wrong: a red that reads on the dark picture
const SAVED := "user://online.cfg"
const WIDTH := 384.0
const TOP := 146.0                      # where the column starts, under the logo
const ROW_H := 18.0                     # a button's row
const FIELD_W := 220.0
const DARK := 0.45                      # how much darker the picture is behind the words
const GAP := 6.0                        # between the words and the buttons

var session            # the online session, made by boot.gd before this is shown
var view := ""         # "choose", "host" or "join"
var root: Control
var box: VBoxContainer
var info: Label        # the long text in the middle
var status: Label      # what the session says is going on
var problem: Label     # the last thing that went wrong
var address_box: LineEdit
var start_buttons: Array = []
var copy_button: Button
var join_button: Button
var art: Control        # the background, drawn under everything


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
	box.position = Vector2(floorf((SCREEN.x - WIDTH) * 0.5), TOP)
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 2)
	root.add_child(box)
	session.lobby_changed.connect(_refresh)
	# Coming back from a game that just ended, the two computers are still connected.
	if session.peer != null:
		_show("host" if session.hosting else "join")
	else:
		_show("choose")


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
	if logo != null:
		art.draw_texture(logo, Title.LOGO_AT)
	else:
		Plain.text(art, Vector2(0, Title.LOGO_AT.y + 12.0), Title.NAME, "big", Color8(246, 232, 200), HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	# (A band as wide as the screen that comes in over 40 dots, so it has no edge anywhere.)
	for y in range(int(TOP) - 44, int(SCREEN.y)):
		art.draw_rect(Rect2(0.0, float(y), SCREEN.x, 1.0), Color(Color8(6, 5, 8), DARK * clampf(float(y - (int(TOP) - 44)) / 40.0, 0.0, 1.0)))


# --- Building each view ---------------------------------------------------------------

func _show(v: String) -> void:
	view = v
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	start_buttons = []
	copy_button = null
	join_button = null
	address_box = null
	_heading({"choose": "PLAY ONLINE", "host": "HOSTING A GAME", "join": "JOINING A GAME"}[v])
	info = _text("", Plain.DIM)
	_gap(GAP)
	var first: Control = null
	match v:
		"choose":
			info.text = "Two players, one on each computer.\n\nOne of you hosts and tells the other the address the game shows. The other joins with that address.\n\nYou both need the same version of the game: the number in the bottom-left corner."
			first = _button("Host a game", _host)
			_button("Join a game", func(): _show("join"))
			_button("Back", func(): back.emit())
		"host":
			status = _text("", Plain.SEL)
			_gap(GAP)                # (version 142: "Waiting for your friend to join" stood right on the first button)
			start_buttons = [_button("Start: Tutorial cave", func(): session.start("cave")), _button("Start: Test arena", func(): session.start("arena"))]
			copy_button = _button("Copy the address", _copy)
			_button("Stop hosting", _stop)
			first = copy_button
		"join":
			info.text = "Type the address on your friend's screen, then press Join."
			address_box = LineEdit.new()
			address_box.placeholder_text = "for example 81.2.69.160"
			address_box.text = _saved_address()
			address_box.max_length = 80
			address_box.custom_minimum_size = Vector2(FIELD_W, 20)
			_style_field(address_box)
			address_box.text_submitted.connect(func(_t): _join())
			box.add_child(address_box)
			join_button = _button("Join", _join)
			status = _text("", Plain.SEL)
			_button("Back", _stop)
			first = address_box
	problem = _text("", BAD)
	_refresh()
	if first != null:
		first.grab_focus.call_deferred()


func _gap(tall: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, tall)
	box.add_child(gap)


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(WIDTH, 16)
	_font(l, "caps", Plain.HEAD)
	box.add_child(l)


func _text(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH, 0)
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
func _button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.set_meta("words", text)
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(WIDTH, ROW_H)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.draw.connect(_draw_row.bind(b))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(func():
		Sfx.play(self, "click", -10.0)
		pressed.call())
	box.add_child(b)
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
	if session.host():
		_show("host")
	else:
		_refresh()


func _join() -> void:
	if address_box == null or session.linked:
		return
	var address := address_box.text.strip_edges()
	if session.join(address):
		var cfg := ConfigFile.new()
		cfg.set_value("online", "address", address)
		cfg.save(SAVED)
	_refresh()


## Stop hosting or joining and go back to the first view.
func _stop() -> void:
	session.close()
	_show("choose")


func _saved_address() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVED) == OK:
		return str(cfg.get_value("online", "address", ""))
	return ""


## The address a friend should type: the internet one if the router opened up,
## otherwise this computer's address on the home network or a VPN.
func _best_address() -> String:
	var a: Dictionary = session.addresses()
	if a["internet"] != "":
		return a["internet"]
	# A VPN address reaches further than a home network one, so offer it first.
	for ip in a["local"]:
		if session.describe(ip) in ["Tailscale", "Radmin VPN", "Hamachi"]:
			return ip
	return a["local"][0] if not a["local"].is_empty() else ""


func _copy() -> void:
	var address := _best_address()
	if address != "":
		DisplayServer.clipboard_set(address)
		copy_button.set_meta("words", "Copied: " + address)
		copy_button.queue_redraw()


# --- Showing what the session says --------------------------------------------------------

func _refresh() -> void:
	if not is_instance_valid(session) or info == null:
		return
	problem.text = session.error
	problem.visible = session.error != ""
	match view:
		"host":
			info.text = _host_text()
			for b in start_buttons:
				(b as Button).disabled = not session.linked
				(b as Button).queue_redraw()
			status.text = session.status + _ping_text()
			# Once a friend is in, the start buttons are what you want next.
			if session.linked and copy_button != null and copy_button.has_focus():
				(start_buttons[0] as Button).grab_focus.call_deferred()
		"join":
			status.text = session.status + _ping_text()
			var busy: bool = session.peer != null
			address_box.editable = not busy
			join_button.disabled = busy
			join_button.queue_redraw()


func _ping_text() -> String:
	if session.linked and session.ping_ms >= 0.0:
		return "  (ping %d ms)" % roundi(session.ping_ms)
	return ""


func _host_text() -> String:
	var a: Dictionary = session.addresses()
	var home: Array = []
	for ip in a["local"]:
		home.append("%s (%s)" % [ip, session.describe(ip)])
	var home_line := ", ".join(home) if not home.is_empty() else "none found"
	match str(a["router"]):
		"asking":
			return "Asking your router to let your friend in...\n\nOn the same Wi-Fi or a VPN, your friend can already use:\n%s" % home_line
		"open":
			return "Your friend should join this address:\n\n        %s\n\nOn the same Wi-Fi or a VPN they can use instead:\n%s" % [a["internet"], home_line]
		"shared":
			return "Your internet provider shares one address between several homes, so a friend can't reach this computer directly. Use a free VPN app (see \"If your friend can't connect\" in the README), then give them the address it shows here:\n%s" % home_line
	return "Your router didn't open the way in by itself. See \"If your friend can't connect\" in the README: it takes a few minutes to sort out.\n\nOn the same Wi-Fi or a VPN, your friend can use:\n%s" % home_line


## Esc or B steps back; A presses the button with the focus (the game's own accept action is keys only).
func _unhandled_input(event: InputEvent) -> void:
	if Pad.pad_accept(event, self):
		get_viewport().set_input_as_handled()
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE
	var b: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if esc or b:
		get_viewport().set_input_as_handled()
		if view == "choose":
			back.emit()
		else:
			_stop()
