extends CanvasLayer
## The forge for the swing path. Drawn at the 640x360 base size.
## Top left: the BACK button (the way out, with the key that does the same) and
## the screen's name.
## Left: the parts tray (the weapon's own parts; runes in a passive and an active
## group; threads and the rare rule-benders), then a plate with the name and one
## plain sentence for the part under the cursor.
## Then the weapon, upright over the anvil, with nothing fitted on it: since the
## forge spirit (Darren, 16 and 17 November) the runes are the spirit's.
## Centre: the spirit in its niche with ONE ring of seats round it, a seat for
## every socket the fitted parts give and never one more. The seats are the
## menu. They are read from the start mark on the left: along the bottom, up the
## right and back along the top (grip seats first, then the head's). Since
## version 90 the ring is read at a glance (Darren, 30 November and 1 December):
## a passive rune is a teal round, an active rune a purple square with its
## button on the corner of its seat, a thread a bronze ring, and an arrow runs
## along the ring from each thread to the rune it changes. Under the ring: what
## the weapon does in one plain line, then how to use the screen.
## Right: the three loadout presets (A, B and C: whole saved weapons, one click
## to switch), what the weapon does, a row per rune, and the weapon's numbers on
## a plate of their own. Pointing at a part you could fit shows what it would
## change beside each number.
## Nothing on this screen may overlap (Game Bible, 11 November): every kind of
## words has its own plate, and the words are made to fit it.
## Free to swap. Pauses the game while open.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")

signal try_at_dummy
signal closed
signal opened        # (version 135: the Highlands hides its HUD under the new look)

## Which parts show in the tray. null = everything (the test arena). In the cave
## it's the list of part ids this player owns.
var owned = null
var hotkey := true         # Tab / Y opens it anywhere (the test arena)
var sandbox := true        # test swords (1, 2, 3, 4) and "try at the dummy" (T)
var keys: Array = SwingBuild.ABILITY_KEYS["kbm"]   # what this player's ability buttons are called
var whose := ""            # "Player 2" when two players share the forge
var pauses := true         # false online: the game can't stop for one player's forge

const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const TEAL := Color("#86d4a4")
const FOCUS := Color("#fff0b4")
const PLATE := Color("#19142a")
const WELL := Color("#0f0b18")

const TABS := ["sword", "runes", "threads"]
const BACK_AT := Vector2(6, 9)              # the BACK button; the screen's name follows it on the same row
const BACK_H := 18.0
const TRAY := Rect2(6, 30, 158, 229)        # tabs and part cards
const INFO := Rect2(6, 262, 158, 92)        # the part under the cursor: its name and one sentence
const HELP := Rect2(264, 282, 184, 54)      # what the weapon does in a line, then how to use the screen: at the foot of the spirit's niche (clear of the anvil)
const HELP_LINES := 4                       # lines of words the plate holds
const SUMMARY_MOST := 3                     # the most of them the summary may take: the help always keeps one
const PRESETS := Rect2(464, 8, 170, 23)     # loadout presets A, B and C, and the chosen one's name
const RIGHT := Rect2(464, 34, 170, 320)     # "what it does" over the weapon's numbers (see does_rect, stats_rect)
const STAT_HEAD := 22.0                     # the numbers' plate: its title, then a line for each number
const STAT_LINE := 11.0
const STAT_FOOT := 6.0
const PREVIEW := Rect2(260, 91, 184, 150)   # the picture shown while Alt is held (over the spirit, inside the niche)
const GAIN := Color("#86d4a4")              # compare: this number would go up
const LOSS := Color("#ff6a4a")              # compare: it would go down
const SWORD_TOP := 4.0
const SWORD_SLACK := 7.0     # what a sword too tall for that may borrow (4 above, 3 below)
const CENTRE_X := 214.0      # the weapon stands here, between the tray and the niche
const WELL_W := 104.0        # the room there: a head wider than this at its size is drawn a size smaller (version 121)
const SWORD_BOTTOM := 326.0  # the pommel sits just above the anvil
var sword_bottom := SWORD_BOTTOM

# The spirit's ring (art/spirit/spirit.json has the art's numbers).
const RING_AT := Vector2(352, 166)   # the spirit's ember, the middle of the niche
const RING_R := 88.0                 # from the ember to the middle of each seat
const SEAT := 32.0                   # a seat's picture
const ARC_R := 102.0                 # the arc behind the seats' outer edge that says which part gives them
const ARC_PAD := 12.0                # degrees an arc runs on past its first and last seat
const START_GAP := 24.0              # degrees the ring's line is open at the start mark
const THREAD_SHORT := 19.0           # the spokes stop this far from the middle of a seat
const ARROW_IN := 11.0               # the little arrows sit this far inside the ring
const SPOKE_FROM := 52.0             # the dotted spoke from the spirit to each seat
const SPOKE_TO := RING_R - THREAD_SHORT
const RING_HALF := 116               # the ring's picture reaches this far each way from the ember
const RING_LINE := Color("#1a5654")
const ARC_LINE := Color("#12383e")
const THREAD_HOT := Color("#ffec98")     # a thread's name in "what it does"
const THREAD_WARM := Color("#ffc850")    # ... and the tick in front of it
# A thread's arrow to the rune it changes (version 90): a bronze line along the ring with a dark edge.
const LINK_CLEAR := 1.0              # it starts this far clear of the thread's seat, and its head stops this far short of the rune's
const LINK_HEAD := 7.0               # how long its head is
const LINK_HALF := 5.0               # half the width of the head
const LINK_LINE := Color("#f0c070")
const LINK_TIP := Color("#ffc850")
const LINK_EDGE := Color("#0f0b18")
const TAG_OUT := 18.0                # an active rune's button: its lower right corner is this far right of and below the seat's middle
const LIT_TIME := 0.35               # seconds the spirit stays lit when something is fitted

var build: SwingBuild
var root: Control
var is_open := false
var selected := 0          # slot index, 0 = bottom of the grip
var tab := 1               # runes
var card := 0              # keyboard cursor in the tray
var hover := ""
var keys_on_cards := false # the tray cursor was last moved with keys or a pad, not the mouse
var buttons := {}          # key -> Rect2, rebuilt every draw
var renaming := false      # typing a name for the chosen preset
var rename_text := ""
var _rename_guard := 0     # frames to ignore keys after typing ends (Enter and Esc mean other things too)
var note := ""             # a line the help plate shows for a few seconds
var note_until := -9.0
var _styles := {}

# Forge feel: heat, embers, sparks, the hammer strike and the finish.
var t := 0.0
var heat := 0.3            # 0..1, jumps to 1 on a hammer strike, cools back down
var strike_t := 9.0        # time since the last hammer strike
var strike_at := Vector2.ZERO
var embers: Array = []     # [pos, vel, life, max_life]
var sparks: Array = []
var steam: Array = []
var dirty := false         # changed since the forge opened
var finishing := -1.0      # >= 0 while the "forged" finish plays
const FINISH_TIME := 1.75
var playing: Array = []   # forge fx strips: [name, pos, start time, normal-blend?]
var sword_top := Vector2.ZERO
var zoom := 2.0
var drag_id := ""          # the fitting being dragged ("" = none)
var drag_from := -1        # the slot it came from, or -1 from the tray
var drag_key := ""         # the button the press started on
var drag_start := Vector2.ZERO
var dragging := false      # true once the mouse has moved far enough            # the sword is drawn this many times its forge size
var sword_size := Vector2.ZERO
var sword_drawn := Rect2()               # the new look: what of the weapon is really drawn, on the screen (version 137)
var heat_mask: Control     # draws the sword; its child is clipped to the sword's pixels
var heat_fill: Control
var fx_top: Control
var banner: Control
var preview: Control


func _ready() -> void:
	layer = 10
	add_to_group("covers_version")   # its plates fill the corner the version number sits in
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = Vector2(640, 360)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)
	root.draw.connect(_draw_forge)
	# Heat on the sword itself: a mask that draws the sword, with an additive
	# fill clipped to it (glowing metal, the shine sweep when it's done).
	heat_mask = Control.new()
	heat_mask.size = root.size
	heat_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	heat_mask.draw.connect(_draw_heat_mask)
	root.add_child(heat_mask)
	heat_fill = Control.new()
	heat_fill.size = root.size
	heat_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat_fill.material = _additive()
	heat_fill.draw.connect(_draw_heat_fill)
	heat_mask.add_child(heat_fill)
	# Embers, sparks and flashes on top, glowing.
	fx_top = Control.new()
	fx_top.size = root.size
	fx_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_top.material = _additive()
	fx_top.draw.connect(_draw_fx)
	root.add_child(fx_top)
	banner = Control.new()
	banner.size = root.size
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.draw.connect(_draw_banner)
	root.add_child(banner)
	# The "hold Alt" picture goes over everything.
	preview = Control.new()
	preview.size = root.size
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(_draw_preview)
	root.add_child(preview)


func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func setup(b: SwingBuild) -> void:
	set_build(b)


## Whose sword is on the anvil.
func set_build(b: SwingBuild) -> void:
	if build != null and build.changed.is_connected(_on_changed):
		build.changed.disconnect(_on_changed)
	build = b
	build.changed.connect(_on_changed)
	selected = clampi(selected, 0, build.slot_count() - 1)


## Every change is a hammer blow: the metal heats up, sparks fly, the anvil rings.
func _on_changed() -> void:
	if not is_open:
		return
	dirty = true
	heat = 1.0
	strike_t = 0.0
	var i := clampi(selected, 0, build.slot_count() - 1)
	strike_at = _slot_screen(i).get_center()
	playing.append(["sparks", strike_at, t])
	playing.append(["hammer_strike", Vector2(centre_x(), sword_bottom + 4), t])
	for n in 12:
		var a := randf_range(-PI, 0.0)
		sparks.append([strike_at, Vector2(cos(a), sin(a)) * randf_range(40.0, 150.0), 0.0, randf_range(0.3, 0.7)])
	Sfx.play(self, "anvil", -6.0, randf_range(0.95, 1.08))


func open() -> void:
	dirty = false
	finishing = -1.0
	heat = 0.3
	is_open = true
	root.visible = true
	selected = clampi(selected, 0, build.slot_count() - 1)
	opened_at = t
	_stat_last.clear()
	_stat_lit.clear()
	if owned != null:
		# In the cave start on the tab that has something new to fit.
		tab = 1 if _has_unfitted_rune() else 0
		card = 0
	if pauses:
		get_tree().paused = true
	opened.emit()


var opened_at := -9.0
var _stat_last := {}       # stat name -> the value last shown
var _stat_lit := {}        # stat name -> when it last changed (its icon lights for a moment)


func _has_unfitted_rune() -> bool:
	if owned == null:
		return false
	for id in owned:
		if SwingBuild.FITTINGS.has(id) and not (id in build.line):
			return true
	return false


## Leaving after changes plays the "forged" finish first (press again to skip).
func close() -> void:
	if dirty and finishing < 0.0:
		finishing = 0.0
		Sfx.play(self, "forged", -4.0)
		playing.append(["hammer_strike", Vector2(centre_x(), sword_bottom + 4), t])
		return
	_really_close()


func _really_close() -> void:
	finishing = -1.0
	dirty = false
	is_open = false
	renaming = false
	root.visible = false
	if pauses:
		get_tree().paused = false
	drag_id = ""
	dragging = false
	closed.emit()


# --- Input ------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_open:
		_update_fx(delta)
	if renaming or _rename_guard > 0:
		# The keyboard is writing a preset's name: its keys do nothing else.
		_rename_guard = maxi(_rename_guard - 1, 0)
		return
	if Input.is_action_just_pressed("build") and (hotkey or is_open) and t - opened_at > 0.2:
		if finishing >= 0.0:
			_really_close()
		elif is_open:
			close()
		else:
			open()
		return
	if not is_open:
		return
	if finishing >= 0.0:
		finishing += delta
		if finishing >= FINISH_TIME:
			_really_close()
			if _try_after:
				_try_after = false
				try_at_dummy.emit()
		return
	if Input.is_action_just_pressed("menu_back"):
		close()
		return
	if Input.is_action_just_pressed("move_up"):
		selected = mini(selected + 1, build.slot_count() - 1)
	if Input.is_action_just_pressed("move_down"):
		selected = maxi(selected - 1, 0)
	if Input.is_action_just_pressed("menu_next"):
		_set_tab(tab + 1)
	if Input.is_action_just_pressed("menu_prev"):
		_set_tab(tab - 1)
	if Input.is_action_just_pressed("move_right"):
		card = mini(card + 1, _cards().size() - 1)
		keys_on_cards = true
	if Input.is_action_just_pressed("move_left"):
		card = maxi(card - 1, 0)
		keys_on_cards = true
	if Input.is_action_just_pressed("menu_place"):
		_use_card(card)
	if Input.is_action_just_pressed("menu_rotate"):
		_put("")
	if Input.is_action_just_pressed("menu_preset"):
		_use_preset((build.preset + 1) % build.preset_data.size())
	root.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if finishing >= 0.0:
		if event is InputEventMouseButton and event.pressed:
			_really_close()
			get_viewport().set_input_as_handled()
		return
	if renaming:
		if event is InputEventKey:
			if event.pressed:
				_rename_key(event as InputEventKey)
			get_viewport().set_input_as_handled()
			root.queue_redraw()
			return
		if event is InputEventMouseButton and event.pressed:
			_end_rename(true)   # a click anywhere keeps the name, and still does what it would have
	if event is InputEventKey and event.pressed and not event.echo:
		if sandbox:
			match (event as InputEventKey).physical_keycode:
				KEY_1: _load_test("A")
				KEY_2: _load_test("B")
				KEY_3: _load_test("C")
				KEY_4: _load_test("D")
				KEY_T: _try()
	if event is InputEventMouseMotion:
		var m := root.get_local_mouse_position()
		hover = _button_at(m)
		keys_on_cards = false
		if drag_id != "" and not dragging and m.distance_to(drag_start) > 4.0:
			dragging = true
		root.queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_end_drag()
		get_viewport().set_input_as_handled()
		root.queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		var key := _button_at(root.get_local_mouse_position())
		if mb.button_index == MOUSE_BUTTON_LEFT and _drag_source(key) != "":
			# Runes and bands can be dragged from the tray, or from one slot to another.
			# A press without a drag still acts as a click when the button comes up.
			drag_id = _drag_source(key)
			drag_from = int(key.split(":")[1]) if key.begins_with("slot:") else -1
			drag_key = key
			drag_start = root.get_local_mouse_position()
			dragging = false
		elif mb.button_index == MOUSE_BUTTON_LEFT and key != "":
			_click(key)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and key.begins_with("slot:"):
			selected = int(key.split(":")[1])
			_put("")
		elif mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and TABS[tab] == "sword" and TRAY.has_point(root.get_local_mouse_position()):
			_scroll_tray(TRAY_SCROLL * (-1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		get_viewport().set_input_as_handled()
		root.queue_redraw()


## What a press on this button would pick up: a fitting from the tray or a slot, or "".
func _drag_source(key: String) -> String:
	if key.begins_with("card:") and TABS[tab] != "sword":
		var cards := _cards()
		var i := int(key.split(":")[1])
		if i < cards.size() and not cards[i]["locked"]:
			return cards[i]["id"]
	if key.begins_with("slot:"):
		var i := int(key.split(":")[1])
		if i < build.line.size():
			return build.line[i]
	return ""


func _end_drag() -> void:
	_drop(_button_at(root.get_local_mouse_position()))


## Let go of a dragged part over the button `over` ("" = nowhere).
func _drop(over: String) -> void:
	if drag_id == "":
		return
	var id := drag_id
	var key := drag_key
	var was_drag := dragging
	drag_id = ""
	dragging = false
	if not was_drag:
		_click(key)
		return
	if over.begins_with("slot:"):
		var to := int(over.split(":")[1])
		if drag_from >= 0:
			# Slot to slot: swap the two.
			var other: String = build.line[to] if to < build.line.size() else ""
			build.line[drag_from] = other
			selected = to
			_put(id)
		else:
			selected = to
			_put(id)
	elif drag_from >= 0:
		# Dragged off the sword: take it off.
		selected = drag_from
		_put("")
	Sfx.play(self, "click", -14.0)


func _click(key: String) -> void:
	var p := key.split(":")
	match p[0]:
		"slot":
			selected = int(p[1])
		"tab":
			_set_tab(int(p[1]))
		"card":
			card = int(p[1])
			_use_card(card)
		"use":
			_use_card(card)
		"test":
			_load_test(p[1])
		"does":
			var effects: Array = build.compute()["effects"]
			if int(p[1]) < effects.size():
				selected = int(effects[int(p[1])]["slot"])
		"preset":
			_use_preset(int(p[1]))
		"rename":
			renaming = true
			rename_text = str(build.preset_names[build.preset])
		"back":
			Sfx.play(self, "click", -14.0)
			close()
			return
		"try":
			_try()
			return
	Sfx.play(self, "click", -14.0)


## Switches to loadout preset i: the whole sword changes in one click.
func _use_preset(i: int) -> void:
	if i == build.preset:
		return
	var missing: Array = build.use_preset(i, owned)
	selected = clampi(selected, 0, build.slot_count() - 1)
	if not missing.is_empty():
		var names: Array = []
		for id in missing:
			names.append(_name(id))
		note = "Left off, you don't own it: " + ", ".join(names) + "."
		note_until = t + 6.0


## A key while a preset's name is being typed.
func _rename_key(k: InputEventKey) -> void:
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_end_rename(true)
		KEY_ESCAPE:
			_end_rename(false)
		KEY_BACKSPACE:
			rename_text = rename_text.left(-1) if rename_text != "" else ""
		_:
			var c := char(k.unicode) if k.unicode > 0 else ""
			if c != "" and c.to_upper() in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -'&!" and rename_text.length() < SwingBuild.PRESET_NAME_MAX:
				rename_text += c


func _end_rename(keep: bool) -> void:
	if not renaming:
		return
	renaming = false
	_rename_guard = 2
	if keep:
		build.preset_names[build.preset] = rename_text.strip_edges()


func _set_tab(t: int) -> void:
	tab = posmod(t, TABS.size())
	card = 0
	tray_top = 0.0
	_tray_card = -1


## The first tab scrolls (version 101) when its cards don't all fit in the tray: the picked card is always in view
## (the d-pad or the arrow keys walk through them), and the mouse wheel scrolls it over the tray.
var tray_top := 0.0          # how far its cards are scrolled up
var _tray_card := -1         # the card the scroll last brought into view
var _tray_most := 0.0        # how far it can scroll
const TRAY_SCROLL := 14.0    # one turn of the mouse wheel


## The lowest a card may reach in the tray.
static func tray_floor() -> float:
	return TRAY.end.y - 5.0


func _scroll_tray(by: float) -> void:
	tray_top = clampf(tray_top + by, 0.0, _tray_most)
	root.queue_redraw()


## What the arc of the spirit's own seat is called (version 55: Rattlecrown's first kill gives it).
const TROPHY_WORD := "Trophy"

## Every part id, in tray order (the cave and the Highlands show the owned ones from this list). Since version 103 the
## anvil's tin, copper and bronze parts come between the wooden and the iron ones; since version 121 (the 9 December
## plan) the anvil makes each weapon's three middle types and one grip and one pommel-type part, and a found part,
## whose id says what was rolled (SwingBuild.BASES), comes after its row's own (`_found_owned`).
const ALL_BLADES := ["wooden_blade", "tin_sabre", "tin_blade", "tin_falchion", "copper_sabre", "copper_broadsword",
	"copper_falchion", "bronze_sabre", "bronze_broadsword", "bronze_falchion", "iron_dagger", "iron_sabre",
	"iron_broadsword", "iron_rapier", "iron_falchion", "iron_greatsword", "faultline_blade"]
const ALL_GRIPS := ["wooden_grip", "tin_grip", "copper_grip", "bronze_grip", "wrapped_grip", "long_grip", "ringed_grip", "gilded_grip"]
const ALL_LIMBS := ["wooden_shortbow", "tin_shortbow", "tin_flatbow", "tin_warbow", "copper_shortbow", "copper_flatbow",
	"copper_warbow", "bronze_shortbow", "bronze_flatbow", "bronze_warbow", "iron_shortbow", "iron_longbow", "iron_recurve",
	"cliffstone_limbs"]
const ALL_BOW_GRIPS := ["wooden_bow_grip", "tin_bow_grip", "copper_bow_grip", "bronze_bow_grip", "wrapped_bow_grip", "horn_bow_grip"]
const ALL_HEADS := ["wooden_maul", "tin_maul", "tin_warhammer", "tin_spiked", "copper_maul", "copper_warhammer",
	"copper_spiked", "bronze_maul", "bronze_warhammer", "bronze_spiked", "iron_maul", "iron_warhammer", "iron_spiked",
	"iron_sledge", "cairn_head"]
const ALL_HAFTS := ["wooden_haft", "tin_haft", "copper_haft", "bronze_haft", "bound_haft", "studded_haft"]
## (The storm head is in the lab only since version 101: an old save that has it keeps it, but the forge never shows it.)
const ALL_STAFF_HEADS := ["wooden_apprentice", "tin_apprentice", "tin_fork", "tin_knot", "copper_apprentice", "copper_fork",
	"copper_knot", "bronze_apprentice", "bronze_fork", "bronze_knot", "iron_apprentice", "iron_wand", "iron_rod", "iron_orb"]
const ALL_SHAFTS := ["wooden_shaft", "tin_shaft", "copper_shaft", "bronze_shaft", "carved_shaft", "twisted_shaft"]
const ALL_STRINGS := ["plain_string", "gut_string", "keen_string", "heavy_string", "light_string"]
const ALL_POMMELS := ["plain_pommel", "tin_knob", "copper_knob", "bronze_knob", "keen_pommel", "heavy_pommel", "light_pommel"]
const ALL_WEIGHTS := ["plain_weight", "tin_weight", "copper_weight", "bronze_weight", "keen_weight", "heavy_weight", "light_weight"]
const ALL_CAPS := ["plain_cap", "tin_cap", "copper_cap", "bronze_cap", "keen_cap", "heavy_cap", "light_cap"]
## What the test arena's forge offers: the test parts, each found base as a rare one at no roll (version 121; it was
## version 105's found parts) and the Highlands' unique parts, to try them.
const ARENA_BLADES := ["iron_dagger", "iron_sabre", "iron_broadsword", "iron_rapier", "iron_falchion", "iron_greatsword",
	"dagger~rare~bronze~0", "rapier~rare~bronze~0", "greatsword~rare~bronze~0", "faultline_blade"]
const ARENA_GRIPS := ["wooden_grip", "wrapped_grip", "long_grip", "ringed_grip", "gilded_grip",
	"cliffbone_grip~rare~bronze~0", "ochre_grip~rare~bronze~0", "quarrymans_grip~rare~bronze~0"]
const ARENA_POMMELS := ["plain_pommel", "keen_pommel", "heavy_pommel", "light_pommel",
	"slingstone_pommel~rare~bronze~0", "houndtooth_pommel~rare~bronze~0", "scrapweight_pommel~rare~bronze~0"]
const ARENA_LIMBS := ["iron_shortbow", "iron_longbow", "iron_recurve",
	"longbow~rare~bronze~0", "recurve~rare~bronze~0", "greatbow~rare~bronze~0", "cliffstone_limbs"]
const ARENA_BOW_GRIPS := ["wooden_bow_grip", "wrapped_bow_grip", "horn_bow_grip",
	"ptarmigan_grip~rare~bronze~0", "harehide_grip~rare~bronze~0", "cliffhorn_grip~rare~bronze~0"]
const ARENA_STRINGS := ["plain_string", "keen_string", "heavy_string", "light_string",
	"twisted_sinew~rare~bronze~0", "goathair_string~rare~bronze~0", "ochre_cord~rare~bronze~0"]
const ARENA_HEADS := ["iron_maul", "iron_warhammer", "iron_spiked", "iron_sledge",
	"sledge~rare~bronze~0", "mallet~rare~bronze~0", "greathaft~rare~bronze~0", "cairn_head"]
const ARENA_HAFTS := ["wooden_haft", "bound_haft", "studded_haft",
	"goathorn_haft~rare~bronze~0", "houndleather_haft~rare~bronze~0", "moor_oak_haft~rare~bronze~0"]
const ARENA_WEIGHTS := ["plain_weight", "keen_weight", "heavy_weight", "light_weight",
	"boulder_weight~rare~bronze~0", "ochre_weight~rare~bronze~0", "slag_weight~rare~bronze~0"]
const ARENA_STAFF_HEADS := ["iron_apprentice", "iron_wand", "iron_rod", "iron_orb",
	"shard~rare~bronze~0", "spire~rare~bronze~0", "orb~rare~bronze~0"]
const ARENA_SHAFTS := ["wooden_shaft", "carved_shaft", "twisted_shaft",
	"goathorn_shaft~rare~bronze~0", "heather_shaft~rare~bronze~0", "shalebone_shaft~rare~bronze~0"]
const ARENA_CAPS := ["plain_cap", "keen_cap", "heavy_cap", "light_cap",
	"ptarmigan_cap~rare~bronze~0", "old_keepers_cap~rare~bronze~0", "cairnstone_cap~rare~bronze~0"]
const ARENA_CRYSTALS := ["iron_crystal", "iron_cluster", "iron_shard", "iron_spike", "iron_ring", "geode_crystal"]
const ALL_ARROWS := ["wooden_arrows", "tin_arrows", "copper_arrows", "bronze_arrows", "iron_arrows", "iron_broadhead",
	"iron_bodkin", "iron_fletched", "iron_barbed"]
const ALL_CRYSTALS := ["sea_glass", "tin_crystal", "copper_crystal", "bronze_crystal", "iron_crystal", "iron_cluster", "iron_shard",
	"iron_spike", "iron_ring", "geode_crystal"]

## The rows of the first tab for each weapon, top to bottom:
## [heading, card kind, the ids the arena offers, every id (the cave shows the owned ones)].
## A sword and a hammer have three rows; a bow and a staff a fourth, for what they shoot.
const PART_ROWS := {
	"sword": [["Blade", "blades", ARENA_BLADES, ALL_BLADES], ["Grip", "grips", ARENA_GRIPS, ALL_GRIPS],
		["Pommel", "pommels", ARENA_POMMELS, ALL_POMMELS]],
	"bow": [["Limbs", "limbs", ARENA_LIMBS, ALL_LIMBS], ["Grip", "bow_grips", ARENA_BOW_GRIPS, ALL_BOW_GRIPS],
		["String", "strings", ARENA_STRINGS, ALL_STRINGS], ["Arrows", "arrows", SwingBuild.ARROW_ORDER, ALL_ARROWS]],
	"hammer": [["Head", "heads", ARENA_HEADS, ALL_HEADS], ["Haft", "hafts", ARENA_HAFTS, ALL_HAFTS],
		["Counterweight", "weights", ARENA_WEIGHTS, ALL_WEIGHTS]],
	"staff": [["Head", "staff_heads", ARENA_STAFF_HEADS, ALL_STAFF_HEADS], ["Shaft", "shafts", ARENA_SHAFTS, ALL_SHAFTS],
		["Cap", "caps", ARENA_CAPS, ALL_CAPS], ["Crystal", "crystals", ARENA_CRYSTALS, ALL_CRYSTALS]],
}
## The widest a card may be in each row of a four-row tab.
const ROW_WIDTHS := {"bow": [64, 34, 34, 40], "staff": [40, 40, 34, 34]}
## Where a part's tray picture is: card kind -> folder under art/swing/.
const ICON_DIRS := {"limbs": "bow/limbs", "bow_grips": "bow/grips", "strings": "bow/strings", "arrows": "bow/arrows",
	"heads": "hammer/heads", "hafts": "hammer/hafts", "weights": "hammer/weights",
	"staff_heads": "staff/heads", "shafts": "staff/shafts", "caps": "staff/caps", "crystals": "staff/crystals"}


## True while the weapon on the anvil is a bow.
func _bow() -> bool:
	return build.weapon() == "bow"


## The table a part of the weapon on the anvil is in ({} if it isn't one of its parts).
func _part_table(id: String) -> Dictionary:
	var w := build.weapon()
	for table in [SwingBuild.heads_of(w), SwingBuild.grips_of(w), SwingBuild.butts_of(w), SwingBuild.shots_of(w)]:
		if table.has(id):
			return table
	return {}


## Which pictures a fitting uses: "runes", "threads" or "rare".
static func _fit_kind(id: String) -> String:
	match str(SwingBuild.FITTINGS[id]["kind"]):
		"rune": return "runes"
		"band": return "threads"
	return "rare"


## The first tab is the weapon's own parts, and is called after it.
func _tab_label(i: int) -> String:
	return build.weapon() if i == 0 else str(TABS[i])


func _has(id: String) -> bool:
	return owned == null or id in owned


## The found parts this player owns for one row of the first tab (0 the heads, 1 the grips, 2 the butts), in the
## bases' order, the better rarities first (version 121).
func _found_owned(kind: String, row: int) -> Array:
	var out: Array = []
	if owned == null or row > 2:
		return out
	var part: String = ["head", "grip", "butt"][row]
	for id in owned:
		var bits := SwingBuild.found_bits(str(id))
		if bits.is_empty():
			continue
		var b: Dictionary = SwingBuild.BASES[bits["base"]]
		if str(b["kind"]) == kind and str(b["part"]) == part:
			out.append(str(id))
	out.sort_custom(func(x: String, y: String) -> bool:
		var bx := SwingBuild.found_bits(x)
		var by := SwingBuild.found_bits(y)
		var ix := SwingBuild.BASE_ORDER.find(bx["base"])
		var iy := SwingBuild.BASE_ORDER.find(by["base"])
		if ix != iy:
			return ix < iy
		var rx := SwingBuild.RARITIES.find(bx["rarity"])
		var ry := SwingBuild.RARITIES.find(by["rarity"])
		return rx > ry if rx != ry else x < y)
	return out


## The cards on the current tab: [{id, name, locked}]
func _cards() -> Array:
	var out: Array = []
	match TABS[tab]:
		"sword":
			# The weapon's own parts, a row for each kind.
			var rows: Array = PART_ROWS[build.weapon()]
			for ri in rows.size():
				for id in ((rows[ri][2] as Array) if owned == null else (rows[ri][3] as Array) + _found_owned(build.weapon(), ri)):
					if _has(id) and SwingBuild.know(id):
						var part: Dictionary = _part_table(id)[id]
						out.append({"id": id, "name": part["name"], "locked": part.get("locked", false), "row": ri, "kind": rows[ri][1]})
		"runes":
			for id in SwingBuild.FITTING_ORDER:
				if SwingBuild.FITTINGS[id]["kind"] == "rune" and not SwingBuild.FITTINGS[id].get("parked", false) and _has(id) and SwingBuild.fits(id, build.weapon()):
					out.append({"id": id, "name": SwingBuild.FITTINGS[id]["name"], "locked": false,
						"group": "active" if SwingBuild.FITTINGS[id]["trigger"] == "active" else "passive"})
		"threads":
			# Threads, then the rare rule-benders (they change how threads count).
			for kind in ["band", "bender"]:
				for id in SwingBuild.FITTING_ORDER:
					if SwingBuild.FITTINGS[id]["kind"] == kind and not SwingBuild.FITTINGS[id].get("parked", false) and _has(id):
						out.append({"id": id, "name": SwingBuild.FITTINGS[id]["name"], "locked": false,
							"group": "thread" if kind == "band" else "rare", "kind": _fit_kind(id)})
	return out


func _use_card(i: int) -> void:
	var cards := _cards()
	if i < 0 or i >= cards.size() or cards[i]["locked"]:
		return
	var id: String = cards[i]["id"]
	if not _fit_part(build, id):
		_put(id)
	selected = clampi(selected, 0, build.slot_count() - 1)


func _put(id: String) -> void:
	# One rule-bender per sword: fitting a new one takes the old one off.
	if id != "" and SwingBuild.FITTINGS[id]["kind"] == "bender":
		for i in build.line.size():
			if i != selected and build.line[i] != "" and SwingBuild.FITTINGS[build.line[i]]["kind"] == "bender":
				build.line[i] = ""
	build.set_slot(selected, id)


## Fits a head, grip, butt or shot of b's own weapon to it. False if `id` isn't one.
static func _fit_part(b, id: String) -> bool:
	var w: String = b.weapon()
	if SwingBuild.heads_of(w).has(id):
		b.set_blade(id)
	elif SwingBuild.grips_of(w).has(id):
		b.set_grip(id)
	elif SwingBuild.butts_of(w).has(id):
		b.set_pommel(id)
	elif SwingBuild.shots_of(w).has(id):
		b.set_arrows(id)
	else:
		return false
	return true


func _load_test(k: String) -> void:
	if build.weapon() != "sword":
		return   # the test swords are swords
	build.load_test(k)
	selected = clampi(selected, 0, build.slot_count() - 1)


var _try_after := false

func _try() -> void:
	if dirty:
		_try_after = true
		close()
		return
	close()
	try_at_dummy.emit()


func _button_at(m: Vector2) -> String:
	for k in buttons:
		if (buttons[k] as Rect2).has_point(m):
			return k
	return ""


# --- Drawing helpers ----------------------------------------------------------

func _nine(name: String, r: Rect2, ci: CanvasItem = null) -> void:
	if ci == null:
		ci = root
	if not _styles.has(name):
		var tex := Art.texture("swing/ui/%s.png" % name)
		if tex == null:
			_styles[name] = null
		else:
			var sb := StyleBoxTexture.new()
			sb.texture = tex
			var m: Array = SwordArt.data().get("ui", {}).get(name + ".png", {}).get("nine_patch_margins", [4, 4, 4, 4])
			if name == "focus_corners":
				m = [4, 4, 4, 4]
			sb.texture_margin_left = m[0]
			sb.texture_margin_top = m[1]
			sb.texture_margin_right = m[2]
			sb.texture_margin_bottom = m[3]
			if name == "focus_corners":
				sb.draw_center = false
			_styles[name] = sb
	if _styles[name] == null:
		ci.draw_rect(r, PLATE)
		ci.draw_rect(r, FAINT, false, 1.0)
	else:
		ci.draw_style_box(_styles[name], r)


func _head(text: String, pos: Vector2, col := INK, size := 8, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(Art.font("Silkscreen-Regular"), pos, text.to_upper(), align, width, size, col)


func _body(text: String, pos: Vector2, col := INK, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	root.draw_string(Art.font(Art.TEXT), pos, text, align, width, Art.TEXT_SIZE, col)


## Word-wraps body text to a width; returns the lines.
func _wrap(text: String, width: float) -> Array:
	var f := Art.font(Art.TEXT)
	var lines: Array = []
	var cur := ""
	for w in text.split(" "):
		var tryline := w if cur == "" else cur + " " + w
		if f.get_string_size(tryline, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x > width and cur != "":
			lines.append(cur)
			cur = w
		else:
			cur = tryline
	if cur != "":
		lines.append(cur)
	return lines


## A part's picture for the tray (null if it has none).
func _icon_texture(kind: String, id: String) -> Texture2D:
	match kind:
		"threads":
			return Art.texture("spirit/threads/%s_icon.png" % id)
		"runes", "rare":
			return Art.texture("swing/%s/%s_icon.png" % [kind, id])
	return SwordArt.icon(id)          # (a part: the approved icon, else its old tray picture; version 121)


func _icon(kind: String, id: String, center: Vector2, part_scale := 2.0, tint := Color.WHITE) -> void:
	match kind:
		"runes", "threads", "rare":
			var tex := _icon_texture(kind, id)
			if tex != null:
				root.draw_texture(tex, (center - tex.get_size() * 0.5).round(), tint)
			elif SwingBuild.FITTINGS.has(id):
				# No art yet: a plain stone (rune), ring (band) or gem (rule-bender) in its colour.
				var f: Dictionary = SwingBuild.FITTINGS[id]
				var c: Color = f["color"]
				match f["kind"]:
					"rune":
						root.draw_circle(center, 7.0, c.darkened(0.5))
						root.draw_circle(center, 5.0, c)
					"band":
						root.draw_rect(Rect2(center - Vector2(9, 3), Vector2(18, 6)), c.darkened(0.4))
						root.draw_rect(Rect2(center - Vector2(9, 1), Vector2(18, 2)), c)
					_:
						root.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -8), center + Vector2(7, 0), center + Vector2(0, 8), center + Vector2(-7, 0)]), c)
		"pommels":
			if SwordArt.draw_icon(root, id, center, tint):
				return
			# No art: a round knob in the pommel's colour.
			var pc: Color = SwingBuild.POMMELS[id]["color"]
			root.draw_circle(center, 8.0, pc.darkened(0.55))
			root.draw_circle(center, 6.5, pc)
			root.draw_circle(center + Vector2(-2, -2), 2.0, pc.lightened(0.5))
		"limbs", "bow_grips", "strings", "arrows", "heads", "hafts", "weights", "staff_heads", "shafts", "caps", "crystals":
			if SwordArt.draw_icon(root, id, center, tint):
				pass
			elif kind == "strings":
				root.draw_rect(Rect2(center - Vector2(9, 1), Vector2(18, 2)), BowArt.string_color(id))
			else:
				root.draw_rect(Rect2(center - Vector2(10, 2), Vector2(20, 4)), Color("#8a6a48"))
		"blades", "grips":
			# Its own picture for the tray, lying down with the tip to the right.
			if SwordArt.draw_icon(root, id, center, tint):
				return
			# No picture: the in-hand sprite at 2x, turned on its side.
			var tex := Art.texture("swing/%s/%s_hand.png" % [kind, id])
			if tex != null:
				root.draw_set_transform(center, PI * 0.5, Vector2(part_scale, part_scale))
				root.draw_texture(tex, (-tex.get_size() * 0.5).round())
				root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- The screen ---------------------------------------------------------------

func _draw_forge() -> void:
	if NEW_LOOK:
		_draw_forge_new()
		return
	buttons.clear()
	# A still backdrop (the spirit's niche), then a plate behind every kind of words.
	var backdrop := Art.texture("spirit/forge/forge_backdrop_spirit.png")
	if backdrop != null:
		root.draw_texture(backdrop, Vector2.ZERO)
	else:
		root.draw_rect(Rect2(Vector2.ZERO, root.size), WELL)
	var stats := build.compute()
	_nine("panel", TRAY)
	_nine("panel_titled", INFO)
	_nine("well", HELP)
	_nine("well", PRESETS)
	_nine("panel", does_rect(stats))
	_nine("panel_titled", stats_rect(stats))
	_draw_back()
	_head("The forge", title_at(), AMBER, 16)
	if whose != "":
		_head(whose, whose_at(), INK, 8, WHOSE_W, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_tray()
	_draw_sword(stats)
	_draw_ring(stats)
	_draw_presets()
	_draw_does(stats)
	_draw_info()
	_draw_stats(stats)
	_draw_help(stats)
	if dragging:
		for i in build.line.size():
			var r := _slot_screen(i)
			var on := hover == "slot:%d" % i
			root.draw_rect(r.grow(3 if on else 1), FOCUS if on else Color(1, 1, 1, 0.35), false, 1.0)
		_icon(_fit_kind(drag_id), drag_id, root.get_local_mouse_position())


## The plate of numbers sits at the foot of the right-hand column, as tall as the
## weapon has numbers; "what it does" has the rest.
static func stats_rect(stats: Dictionary) -> Rect2:
	var h := STAT_HEAD + stat_rows(stats).size() * STAT_LINE + STAT_FOOT
	return Rect2(RIGHT.position.x, RIGHT.end.y - h, RIGHT.size.x, h)


static func does_rect(stats: Dictionary) -> Rect2:
	return Rect2(RIGHT.position, Vector2(RIGHT.size.x, RIGHT.size.y - stats_rect(stats).size.y - 3.0))


## The way out, top left: a button to click, saying the key that does the same.
## With two players on one screen the row also says whose sword this is, so the
## button keeps to the one word.
func back_label() -> String:
	if whose != "":
		return "Back"
	return "Back (B)" if _on_pad() else "Back (Esc)"


func back_rect() -> Rect2:
	return Rect2(BACK_AT, Vector2(_head_width(back_label()) + 14.0, BACK_H))


func title_at() -> Vector2:
	return Vector2(back_rect().end.x + 8.0, 24)


## Whose weapon this is, with two players at one forge: at the top of the niche,
## in the middle (the title's row has the weapon's tip beside it now).
const WHOSE_W := 90.0

func whose_at() -> Vector2:
	return Vector2(RING_AT.x - WHOSE_W * 0.5, 36)


func _head_width(text: String, size := 8) -> float:
	return ceilf(Art.font("Silkscreen-Regular").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


func _draw_back() -> void:
	var r := back_rect()
	buttons["back"] = r
	var hot := hover == "back"
	if not Art.draw_nine(root, "swing/ui/button_hot.png" if hot else "swing/ui/button.png", r, 3):
		root.draw_rect(r, FOCUS if hot else PLATE)
		root.draw_rect(r, FAINT, false, 1.0)
	_head(back_label(), Vector2(r.position.x + 1, r.position.y + 12), PLATE if hot else INK, 8, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## Left: tabs and icon-only cards.
func _draw_tray() -> void:
	var x := 13.0
	var f := Art.font("Silkscreen-Regular")
	for i in TABS.size():
		var w := f.get_string_size(_tab_label(i).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var r := Rect2(x - 4, 38, w + 9, 14)
		buttons["tab:%d" % i] = r
		# The chosen tab stands proud (its picture starts 2 px higher than the others').
		var drawn := Art.draw_nine(root, "swing/ui/tab_selected.png" if i == tab else "swing/ui/tab.png", r, 4)
		_head(_tab_label(i), Vector2(x, 48), INK if i == tab else (FOCUS if hover == "tab:%d" % i else DIM))
		if i == tab and not drawn:
			root.draw_rect(Rect2(x, 51, w, 1), AMBER)
		x += w + 11
	var cards := _cards()
	card = clampi(card, 0, maxi(cards.size() - 1, 0))
	if cards.is_empty():
		_body("Nothing here yet.", Vector2(14, 78), DIM)
	var rects := _place_cards(cards)
	for i in cards.size():
		var c: Dictionary = cards[i]
		var r: Rect2 = rects[i]
		if r.size == Vector2.ZERO:
			continue      # (scrolled out of the tray)
		buttons["card:%d" % i] = r
		_nine("well_selected" if i == card else "well", r)
		if hover == "card:%d" % i and i != card:
			root.draw_rect(r, FOCUS, false, 1.0)
		if c["locked"]:
			var lock := Art.texture("swing/ui/padlock.png")
			if lock != null:
				root.draw_texture(lock, (r.get_center() - lock.get_size() * 0.5).round())
			continue
		# (A rune in the tray has no button yet, so it shows none.)
		_icon(c.get("kind", TABS[tab]), c["id"], r.get_center())
		if _on_sword(c["id"]):
			var fitted := Art.texture("swing/ui/fitted_mark.png")
			if fitted != null:
				root.draw_texture(fitted, Vector2(r.end.x - 7, r.position.y + 2))
			else:
				root.draw_rect(Rect2(r.end.x - 6, r.position.y + 2, 4, 4), AMBER)


## A small amber arrow at the tray's edge: more cards above (way -1) or below (way 1).
func _tray_mark(at: Vector2, way: float) -> void:
	root.draw_colored_polygon(PackedVector2Array([at + Vector2(-2.5, 0), at + Vector2(2.5, 0), at + Vector2(0, 3.0 * way)]), AMBER)


## How big a part's card is: its picture and a little room. Every card in a row
## is as tall as the row's tallest picture.
const CARD_PAD := Vector2(4, 4)

func _card_size(c: Dictionary, row_h: float) -> Vector2:
	var tex := _icon_texture(str(c.get("kind", "")), str(c["id"]))
	var w := 26.0 if tex == null else float(tex.get_width())
	return Vector2(maxf(w + CARD_PAD.x, 20.0), row_h)


## Where each card on the current tab goes, in card order. Draws the headings of
## the rows and groups on the way.
func _place_cards(cards: Array) -> Array:
	var rects: Array = []
	rects.resize(cards.size())
	var left := TRAY.position.x + 8.0
	var right := TRAY.end.x - 8.0
	match TABS[tab]:
		"sword":
			# The weapon's own parts: a heading and a row of cards for each kind, each
			# card as wide as its picture. A row that is full carries on underneath.
			var part_rows: Array = PART_ROWS[build.weapon()]
			var y := 56.0
			var heads: Array = []
			for ri in part_rows.size():
				var row_h := 0.0
				for c in cards:
					if int(c["row"]) == ri:
						var tex := _icon_texture(str(c["kind"]), str(c["id"]))
						row_h = maxf(row_h, (20.0 if tex == null else float(tex.get_height())) + CARD_PAD.y)
				if row_h <= 0.0:
					continue
				heads.append([part_rows[ri][0], Vector2(left, y + 7)])
				y += 9.0
				var x := left
				for i in cards.size():
					if int(cards[i]["row"]) != ri:
						continue
					var size := _card_size(cards[i], row_h)
					if x > left and x + size.x > right:
						x = left
						y += row_h + 1.0
					rects[i] = Rect2(x, y, size.x, size.y)
					x += size.x + 1.0
				y += row_h + 3.0
			# Too many to fit (version 101): scrolled so the picked card shows, a mark at the edge saying there is more.
			var floor_y := tray_floor()
			_tray_most = maxf(y - 3.0 - floor_y, 0.0)
			if card != _tray_card and card >= 0 and card < rects.size() and rects[card] is Rect2:
				var cr: Rect2 = rects[card]
				if cr.position.y - 9.0 - tray_top < 56.0:
					tray_top = cr.position.y - 9.0 - 56.0
				if cr.end.y - tray_top > floor_y:
					tray_top = cr.end.y - floor_y
				_tray_card = card
			tray_top = clampf(tray_top, 0.0, _tray_most)
			for h in heads:
				var at: Vector2 = (h[1] as Vector2) - Vector2(0, tray_top)
				if at.y - 7.0 >= 53.0 and at.y <= floor_y:
					_head(h[0], at, DIM)
			for i in rects.size():
				if not rects[i] is Rect2:
					continue
				var r: Rect2 = rects[i]
				r.position.y -= tray_top
				rects[i] = r if r.position.y >= 54.0 and r.end.y <= floor_y + 0.5 else Rect2()
			if tray_top > 0.0:
				_tray_mark(Vector2(TRAY.end.x - 5.0, 58.0), -1.0)
			if tray_top < _tray_most:
				_tray_mark(Vector2(TRAY.end.x - 5.0, floor_y - 3.0), 1.0)
		"runes":
			# Two groups, so the two kinds can be told apart before reading anything:
			# passive runes (teal round stones), then active ones (purple square ones).
			var y := 58.0
			for group in ["passive", "active"]:
				var k := 0
				for i in cards.size():
					if cards[i]["group"] != group:
						continue
					if k == 0:
						var tag := Art.texture("swing/ui/tray_%s.png" % group)
						if tag != null:
							root.draw_texture(tag, Vector2(left, y))
						else:
							_head(group, Vector2(left, y + 8), DIM)
					rects[i] = Rect2(left + (k % 3) * 44, y + 12 + (k / 3) * 44, 38, 38)
					k += 1
				if k > 0:
					y += 12 + ((k + 2) / 3) * 44 + 4
		_:
			# Threads, then (under a heading of their own) the rare rule-benders.
			var y := 60.0
			for group in ["thread", "rare"]:
				var k := 0
				for i in cards.size():
					if cards[i].get("group", "thread") != group:
						continue
					if k == 0 and group == "rare":
						_head("Rare", Vector2(left, y + 7), DIM)
						y += 11.0
					rects[i] = Rect2(left + (k % 3) * 44, y + (k / 3) * 44, 38, 38)
					k += 1
				if k > 0:
					y += ((k + 2) / 3) * 44 + 2
	return rects


## An active rune's button, on the lower right corner of its seat: the very
## picture the HUD shows beside the ability (SwingBuild.ABILITY_PROMPTS: right
## mouse, Q and R, or RB, LB and B on a controller), cut to its own edge. The
## Bible's note said "its button number"; the Overseer asked for the real button
## (30 November), and Darren passed that (1 December). `center` is the middle of
## the seat. Returns where the picture goes (no size: this rune has no button).
var _tag_boxes := {}      # prompt name -> the part of its picture that is drawn

func tag_rect(center: Vector2, button: int) -> Rect2:
	var names: Array = SwingBuild.ABILITY_PROMPTS["pad" if _on_pad() else "kbm"]
	if button < 0 or button >= names.size():
		return Rect2()
	var name := str(names[button])
	if not _tag_boxes.has(name):
		var tex := Art.texture("cave/ui/prompt_%s.png" % name)
		_tag_boxes[name] = Rect2(tex.get_image().get_used_rect()) if tex != null else Rect2()
	var box: Rect2 = _tag_boxes[name]
	if box.size == Vector2.ZERO:
		return Rect2()
	return Rect2(center.round() + Vector2(TAG_OUT, TAG_OUT) - box.size, box.size)


func _tag(center: Vector2, button: int) -> void:
	var at := tag_rect(center, button)
	if at.size == Vector2.ZERO:
		return
	var name := str(SwingBuild.ABILITY_PROMPTS["pad" if _on_pad() else "kbm"][button])
	root.draw_texture_rect_region(Art.texture("cave/ui/prompt_%s.png" % name), at, _tag_boxes[name])


## The button (0, 1 or 2) of the active rune in seat `i`, or -1: the seat is
## empty, holds something else, or holds a rune that has no button.
func seat_button(i: int, stats: Dictionary) -> int:
	var si: Dictionary = (stats["slot_info"] as Dictionary).get(i, {})
	var effects: Array = stats["effects"]
	var ei := int(si.get("rune", -1))
	if si.has("unused") or ei < 0 or ei >= effects.size():
		return -1
	return int((effects[ei] as Dictionary).get("button", -1))


## The part the info plate is about: what the mouse is on (a card in the tray or
## a fitting on the sword), else the card the keys are on.
func _info_id() -> String:
	if _preset_hover() >= 0:
		return ""
	var cards := _cards()
	if hover.begins_with("card:"):
		var i := int(hover.split(":")[1])
		if i < cards.size():
			return cards[i]["id"]
	if hover.begins_with("slot:"):
		var i := int(hover.split(":")[1])
		if i < build.line.size() and build.line[i] != "":
			return build.line[i]
	if card < cards.size():
		return cards[card]["id"]
	return ""


func _name(id: String) -> String:
	SwingBuild.know(id)      # (a rolled found part is in its table from the first time its id is met: version 121)
	for w in SwingBuild.WEAPON_ORDER:
		for table in [SwingBuild.heads_of(w), SwingBuild.grips_of(w), SwingBuild.butts_of(w), SwingBuild.shots_of(w)]:
			if table.has(id):
				return table[id]["name"]
	return SwingBuild.FITTINGS[id]["name"]


func _is_rune(id: String) -> bool:
	return SwingBuild.FITTINGS.has(id) and SwingBuild.FITTINGS[id]["kind"] == "rune"


func _on_pad() -> bool:
	return keys == SwingBuild.ABILITY_KEYS["pad"]


## Under the tray: the part's name and one plain sentence, never more, on a plate
## of its own. A rune's picture shows while Alt (LT on a controller) is held.
func _draw_info() -> void:
	var at := INFO.position
	if _preset_hover() >= 0:
		_draw_preset_info(_preset_hover())
		return
	if ruby_hover():
		root.draw_string(Art.font(Art.TEXT_BOLD), at + Vector2(14, 16), RUBY_SEAT, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_BOLD_SIZE, SwingBuild.RUBY_INK)
		var ry := at.y + 33.0
		for l in ruby_lines():
			_body(l, Vector2(at.x + 9, ry))
			ry += 12
		return
	var id := _info_id()
	if id == "":
		_head("Parts", at + Vector2(14, 14), DIM)
		return
	var named := info_name_lines(id)
	var y := at.y + 33.0
	var step := 12.0
	if named.size() == 1:
		root.draw_string(info_name_font(id), at + Vector2(14, 16), _name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, info_name_size(id), AMBER)
	else:
		# (A found part's long name, "Heather-Wrapped Shaft of Restlessness", on two lines in the text's own font, and
		# its sentence a pixel closer so that five lines still fit: version 121.)
		for k in named.size():
			root.draw_string(Art.font(Art.TEXT), at + Vector2(14, 12 + 11 * k), str(named[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, AMBER)
		y = at.y + 37.0
		step = 11.0
	for l in info_lines(id):
		_body(l, Vector2(at.x + 9, y))
		y += step
	if _is_rune(id):
		_body("Hold %s to preview" % ("LT" if _on_pad() else "Alt"), Vector2(at.x + 9, INFO.end.y - 7), DIM)


## The empty ruby seat under the mouse (version 96): the info plate says what the seat is and what it does, as it does
## for a part. Claude's words.
const RUBY_SEAT := "Ruby seat"
const RUBY_SEAT_TEXT := "The Gilded Grip's ruby. What is set in this seat counts double: a rune happens one more time, a thread counts as two."

func ruby_hover() -> bool:
	var special := int(SwingBuild.grip_part(build.grip).get("ruby_slot", -1))
	return special >= 0 and hover == "slot:%d" % special and special < build.line.size() and str(build.line[special]) == ""


func ruby_lines() -> Array:
	return _wrap(RUBY_SEAT_TEXT, INFO.size.x - 18)


## A part's sentence, wrapped for the info plate. (Five lines fit, four above a
## rune's preview hint: tests/smoke_forge.gd checks every part.)
const INFO_LINES := 5
const INFO_LINES_RUNE := 4

func info_lines(id: String) -> Array:
	return _wrap(_desc(id), INFO.size.x - 18)


## How a part's name is written on the info plate: in the bold font, or in the
## text's own for the few names too long for that.
const INFO_NAME_ROOM := 136.0

func info_name_size(id: String) -> int:
	var w := Art.font(Art.TEXT_BOLD).get_string_size(_name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_BOLD_SIZE).x
	return Art.TEXT_BOLD_SIZE if w <= INFO_NAME_ROOM else Art.TEXT_SIZE


func info_name_font(id: String) -> Font:
	return Art.font(Art.TEXT_BOLD if info_name_size(id) == Art.TEXT_BOLD_SIZE else Art.TEXT)


## The name as the plate writes it: one line whenever it fits (bold, or the text's own font), else two lines in the
## text's font, broken before its "of ..." when both halves fit (an epic found part: "Hound-Leather Haft" / "of the
## Anchor"). Version 121.
func info_name_lines(id: String) -> Array:
	var name := _name(id)
	var f := Art.font(Art.TEXT)
	if info_name_size(id) == Art.TEXT_BOLD_SIZE or f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= INFO_NAME_ROOM:
		return [name]
	var cut := name.rfind(" of ")
	if cut > 0:
		var halves := [name.substr(0, cut), name.substr(cut + 1)]
		if f.get_string_size(str(halves[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= INFO_NAME_ROOM \
				and f.get_string_size(str(halves[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x <= INFO_NAME_ROOM:
			return halves
	return _wrap(name, INFO_NAME_ROOM)


## The plate under the spirit (version 90). First what the weapon does, in one
## plain line (Darren, 30 November: you should be able to look at the ring and
## know what the weapon does without hovering over anything): a mark and a name
## for every working rune in ring order, with its threads after it in small
## words. Then how to use the screen, in faint words at the foot. While a
## preset is being named or pointed at, or a note is up, the plate is that
## alone, as before.
func _draw_help(stats: Dictionary) -> void:
	var notice := notice_lines()
	if not notice.is_empty():
		var y := 13.0
		for l in notice:
			_body(l[0], HELP.position + Vector2(7, y), l[1])
			y += 12.0
		return
	var rows := summary_rows(stats)
	var y := HELP.position.y + 13.0
	# (Version 96: a weapon with a ruby seat and no runes says so above the seat's line.)
	var no_runes := rows.filter(func(row): return str(row[0]["kind"]) != "ruby").is_empty()
	if no_runes:
		_centred(SUMMARY_NONE, y, FAINT)
		y += 12.0
	for row in rows:
		var x := _centre_x(summary_width(row))
		for k in (row as Array).size():
			var piece: Dictionary = row[k]
			if k > 0:
				x += _text_width(SUMMARY_GAP)
			if str(piece["mark"]) != "":
				var mark := Art.texture("swing/ui/mark_%s.png" % piece["mark"])
				if mark != null:
					# (One pixel back: the words' own first pixel is their start, and the
					# mock-up left five clear pixels between a mark and its name. A mark's
					# foot sits a pixel over the words' foot: the ruby's, 8 tall, on it.)
					root.draw_texture(mark, Vector2(roundf(x) - 1.0, y - 1.0 - float(mark.get_height())))
				x += mark_w(str(piece["mark"]))
			# (Version 92: a rune's name in its rune's colour, a thread's word in the threads' bronze, as on the
			# inventory's Character page. Darren, 1 December: "colour the text "whirlwind" etc in the same colour
			# as the runes same with twice etc". Version 96: the ruby seat's name in the ruby's.)
			var name := str(piece.get("name", ""))
			var text := str(piece["text"])
			var kind := str(piece["kind"])
			if name != "" and text.begins_with(name):
				_body(name, Vector2(roundf(x), y), SwingBuild.name_ink(kind))
				_body(text.substr(name.length()), Vector2(roundf(x) + _text_width(name), y), SwingBuild.rest_ink(kind))
			else:
				_body(text, Vector2(roundf(x), y), SwingBuild.rest_ink(kind))
			x += _text_width(text)
		y += 12.0
	# The help keeps to the foot of the plate, so it does not move as runes are fitted.
	var help := help_lines(HELP_LINES - maxi(rows.size() + (1 if no_runes else 0), 1))
	y = HELP.position.y + 13.0 + 12.0 * float(HELP_LINES - help.size())
	for l in help:
		_centred(str(l[0]), y, l[1])
		y += 12.0


func _centred(text: String, y: float, col: Color) -> void:
	_body(text, Vector2(_centre_x(_text_width(text)), y), col)


## Where something `w` wide starts to sit in the middle of the plate.
func _centre_x(w: float) -> float:
	return roundf(HELP.position.x + (HELP.size.x - w) * 0.5)


func _text_width(text: String) -> float:
	return Art.font(Art.TEXT).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x


## The summary's words.
const SUMMARY_NONE := "No runes fitted yet."
const SUMMARY_GAP := "   "        # between two runes on one row
const MARK_W := 9.0               # a rune's mark (6 px) and the gap after it


## How far the words start after a mark: the ruby's (version 96) is a pixel wider than a rune's.
static func mark_w(mark: String) -> float:
	return MARK_W + (1.0 if mark == "ruby" else 0.0)
const SUMMARY_WORDS := SwingBuild.SUMMARY_WORDS


## What the weapon does, a piece for every working rune in ring order (SwingBuild.summary()).
func summary(stats: Dictionary, with_threads := true) -> Array:
	return SwingBuild.summary(stats, with_threads)


## The summary set out on the plate: rows of pieces, each {mark, text}. A rune
## and its threads keep together on a row when they fit one; a rune under so
## many threads that they do not carries on along the next row. It may take
## SUMMARY_MOST rows: a ring too full for that is said in names alone.
func summary_rows(stats: Dictionary) -> Array:
	var room := HELP.size.x - 14.0
	var rows := _wrap_summary(summary(stats), room)
	if rows.size() > SUMMARY_MOST:
		rows = _wrap_summary(summary(stats, false), room)
	# The ruby seat's line (version 96) is always said: the runes give way to it, and with no runes it is under
	# SUMMARY_NONE.
	var ruby := rows.filter(func(row): return str(row[0]["kind"]) == "ruby")
	var runes := rows.filter(func(row): return str(row[0]["kind"]) != "ruby")
	if runes.is_empty():
		return ruby.slice(0, SUMMARY_MOST - 1)
	return runes.slice(0, maxi(SUMMARY_MOST - ruby.size(), 1)) + ruby.slice(0, SUMMARY_MOST - 1)


func _wrap_summary(entries: Array, room: float) -> Array:
	var rows: Array = []
	var gap := _text_width(SUMMARY_GAP)
	for e in entries:
		var words: Array = e["words"]
		# (A comma after each thread but the last: "Whirlwind twice, wider". The ruby seat's words one by one.)
		var said: Array = SwingBuild.said_words(e)
		# ("kind" and "name": whose rune the words are and how it is called, for their colours. Version 92.)
		var whole := {"mark": str(e["mark"]), "text": " ".join(said), "kind": str(e["mark"]), "name": str(words[0])}
		# (The ruby seat's line has a row of its own, version 96.)
		if not rows.is_empty() and e["mark"] != "ruby" and summary_width(rows[-1]) + gap + summary_width([whole]) <= room:
			(rows[-1] as Array).append(whole)
			continue
		if summary_width([whole]) <= room:
			rows.append([whole])
			continue
		# Longer than a row: break it between its words.
		var piece := {"mark": str(e["mark"]), "text": "", "kind": str(e["mark"]), "name": str(words[0])}
		for word in said:
			var longer := piece.duplicate()
			longer["text"] = word if piece["text"] == "" else "%s %s" % [piece["text"], word]
			if piece["text"] != "" and summary_width([longer]) > room:
				rows.append([piece])
				piece = {"mark": "", "text": word, "kind": str(e["mark"]), "name": ""}
			else:
				piece = longer
		rows.append([piece])
	return rows


## How wide a row of the summary is.
func summary_width(row: Array) -> float:
	var w := 0.0
	for k in row.size():
		w += _text_width(SUMMARY_GAP) if k > 0 else 0.0
		w += (mark_w(str(row[k]["mark"])) if str(row[k]["mark"]) != "" else 0.0) + _text_width(str(row[k]["text"]))
	return w


## What the plate says in place of everything else, as [words, colour]: a preset
## being named, a note (a preset's parts that were left off), the presets under
## the mouse. [] most of the time.
func notice_lines() -> Array:
	if renaming:
		return [["Type a name for this preset.", INK], ["Enter: keep it   Esc: cancel", DIM]]
	if t < note_until:
		var out: Array = []
		for l in _wrap(note, HELP.size.x - 14).slice(0, HELP_LINES):
			out.append([l, INK])
		return out
	if _preset_hover() >= 0:
		return [["A preset is a saved %s." % build.weapon(), DIM], ["Click A, B or C to switch to it.", DIM], ["Click its name to rename it.", DIM]]
	return []


## The plate's words under the summary: how to use the screen, as [words,
## colour], on a controller in the controller's words. `room`: how many lines
## there are for it; with fewer than it has to say, what can be found nowhere
## else on the screen is kept first (trying the weapon at the dummy, and the way
## out when the BACK button has no room for its key). The way out is otherwise
## left to the BACK button, which says its key. (A notice is given whole.)
func help_lines(room := HELP_LINES) -> Array:
	var notice := notice_lines()
	if not notice.is_empty():
		return notice
	var lines: Array = []       # [words, how soon it is dropped: the highest first]
	if _on_pad():
		lines.append(["Stick: pick   A: fit   X: empty", 1])
		lines.append(["LB RB: tabs   Select: preset", 2])
		if whose != "":
			lines.append(["B or Y: back to the game", 0])
	else:
		lines.append(["Drag to fit.  Right-click to empty.", 2])
		if sandbox:
			lines.append(["T: try at dummy   Esc: back" if whose != "" else "T: try at dummy", 0])
		elif whose != "":
			lines.append(["Esc or Tab: back to the game", 0])
	while lines.size() > maxi(room, 1):
		var worst := 0
		for k in lines.size():
			if int(lines[k][1]) > int(lines[worst][1]):
				worst = k
		lines.remove_at(worst)
	var out: Array = []
	for l in lines:
		out.append([l[0], FAINT])
	return out


## The preset the mouse is on (its tab, or the name beside the tabs), or the one
## being named. -1 = none.
func _preset_hover() -> int:
	if renaming or hover == "rename":
		return build.preset
	if hover.begins_with("preset:"):
		return int(hover.split(":")[1])
	return -1


## Top right: the three loadout presets as tabs, then the chosen one's name.
## (While a name is being typed the box takes the whole plate, so all of it shows.)
func _draw_presets() -> void:
	var at := PRESETS.position
	if renaming:
		var box := Rect2(at.x + 4, at.y + 4, PRESETS.size.x - 8, 15)
		buttons["rename"] = box
		root.draw_rect(box, WELL)
		root.draw_rect(box, FOCUS, false, 1.0)
		_head(rename_text + ("_" if fmod(t, 0.8) < 0.5 else ""), Vector2(box.position.x + 4, at.y + 15), FOCUS)
		return
	_head("Preset", at + Vector2(7, 15), DIM)
	for i in build.preset_data.size():
		var r := Rect2(at.x + 44 + i * 20, at.y + 5, 18, 14)
		var key := "preset:%d" % i
		buttons[key] = r
		var on: bool = i == build.preset
		var drawn := Art.draw_nine(root, "swing/ui/tab_selected.png" if on else "swing/ui/tab.png", r, 4)
		# A preset that has never been used is fainter.
		var col := INK if on else (FOCUS if hover == key else (DIM if build.preset_data[i] != null else FAINT))
		_head(SwingBuild.PRESET_LETTERS[i], Vector2(r.position.x + 1, at.y + 15), col, 8, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if on and not drawn:
			root.draw_rect(Rect2(r.position.x + 3, r.end.y - 1, r.size.x - 6, 1), AMBER)
	var nr := Rect2(at.x + 106, at.y + 4, PRESETS.size.x - 110, 15)
	buttons["rename"] = nr
	var name := str(build.preset_names[build.preset])
	if name != "":
		_head(_cut_head(name, nr.size.x - 4), Vector2(nr.position.x + 3, at.y + 15), FOCUS if hover == "rename" else INK)
	else:
		_head("Name it", Vector2(nr.position.x + 3, at.y + 15), FOCUS if hover == "rename" else FAINT)


## A heading cut short to fit `width`, ending in two dots when something is left off.
func _cut_head(text: String, width: float) -> String:
	if _head_width(text) <= width:
		return text
	var cut := text
	while cut.length() > 1 and _head_width(cut + "..") > width:
		cut = cut.left(-1)
	return cut.strip_edges() + ".."


## The info plate while the mouse is on a preset: its name, and the sword it
## holds as pictures (blade, grip and pommel, then what is in the slots). A part
## the player no longer owns is greyed out under a padlock.
func _draw_preset_info(i: int) -> void:
	var at := INFO.position
	root.draw_string(Art.font(Art.TEXT_BOLD), at + Vector2(14, 16), build.preset_title(i), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_BOLD_SIZE, AMBER)
	var data = build.preset_sword(i)
	if data == null:
		var y := at.y + 35.0
		for l in _wrap("Empty. Click it to start it as a copy of this %s." % build.weapon(), INFO.size.x - 18):
			_body(l, Vector2(at.x + 9, y))
			y += 12
		return
	var missing := SwingBuild.parts_missing(data, owned)
	var kinds: Array = PART_ROWS[SwingBuild.weapon_of(data[0])]
	# Its parts side by side, each as wide as its picture, then what is in the seats.
	var part_ids: Array = [data[0], data[1], data[2]]
	if kinds.size() == 4 and data.size() > 4:
		part_ids.append(data[4])
	var x := at.x + 9.0
	for k in part_ids.size():
		var tex := _icon_texture(str(kinds[k][1]), str(part_ids[k]))
		var w := 26.0 if tex == null else float(tex.get_width())
		_part_icon(kinds[k][1], part_ids[k], Vector2(x + floorf(w * 0.5), at.y + 38), missing)
		x += w + 4.0
	x = at.x + 9.0
	for id in data[3]:
		if id == "":
			root.draw_rect(Rect2(x + 6, at.y + 63, 14, 14), WELL)
			root.draw_rect(Rect2(x + 6, at.y + 63, 14, 14), FAINT, false, 1.0)
		else:
			_part_icon(_fit_kind(id), id, Vector2(x + 13, at.y + 70), missing)
		x += 28.0


func _part_icon(kind: String, id: String, center: Vector2, missing: Array) -> void:
	if id in missing:
		_icon(kind, id, center, 2.0, Color(0.42, 0.44, 0.5, 0.55))
		var lock := Art.texture("swing/ui/padlock.png")
		if lock != null:
			root.draw_texture(lock, (center - lock.get_size() * 0.5).round())
		return
	_icon(kind, id, center)


func _preview_held() -> bool:
	if Input.is_key_pressed(KEY_ALT):
		return true
	for pad in Input.get_connected_joypads():
		if Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.5:
			return true
	return false


## While Alt is held on a rune: a still picture of it firing, over the sword.
func _draw_preview() -> void:
	if not is_open or finishing >= 0.0 or dragging:
		return
	var id := _info_id()
	if id == "" or not _is_rune(id) or not (_preview_held() or preview_always):
		return
	_nine("panel_titled", PREVIEW, preview)
	preview.draw_string(Art.font("Silkscreen-Regular"), PREVIEW.position + Vector2(14, 14), _name(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
	var frame := Rect2(PREVIEW.position + Vector2(4, 24), Vector2(176, 120))   # the pictures are 352 x 240
	var tex := Art.texture("swing/previews/%s.png" % id)
	if tex != null:
		preview.draw_texture_rect(tex, frame, false)
	else:
		preview.draw_rect(frame, WELL)
		preview.draw_string(Art.font(Art.TEXT), frame.position + Vector2(0, 64), "No picture yet", HORIZONTAL_ALIGNMENT_CENTER, frame.size.x, Art.TEXT_SIZE, DIM)


var preview_always := false   # for screenshots: show the picture without Alt


func _short(name: String) -> String:
	return name.replace("Iron ", "").replace(" Grip", "")


func _on_sword(id: String) -> bool:
	return id != "" and (id == build.blade or id == build.grip or id == build.pommel or id == build.arrows or id in build.line)


func _desc(id: String) -> String:
	var d := _desc_base(id)
	# A found part says how rare it is (its hidden metal and its roll show only in its numbers: version 121).
	var r := SwingBuild.rarity(id)
	if r != "":
		d += " %s." % SwingBuild.rarity_words(r)
	return d


func _desc_base(id: String) -> String:
	var entry := SwingBuild.part_entry(id)
	if entry.has("base") or entry.has("made"):
		return SwingBuild.part_desc(id)
	if SwingBuild.POMMELS.has(id):
		return SwingBuild.POMMELS[id]["desc"]
	if SwingBuild.BLADES.has(id):
		return SwingBuild.blade_info(id)["desc"]
	if SwingBuild.GRIPS.has(id):
		return SwingBuild.GRIPS[id]["desc"]
	if SwingBuild.LIMBS.has(id):
		return SwingBuild.limb_info(id, build.arrows)["desc"]
	if SwingBuild.HEADS.has(id):
		return SwingBuild.hammer_info(id)["desc"]
	if SwingBuild.STAFF_HEADS.has(id):
		return SwingBuild.staff_info(id, build.arrows)["desc"]
	# (Arrows and crystals: their own words, else their head's or their cut's, version 101.)
	if SwingBuild.ARROWS.has(id):
		return SwingBuild.shot_desc("bow", id)
	if SwingBuild.CRYSTALS.has(id):
		return SwingBuild.shot_desc("staff", id)
	for table in [SwingBuild.BOW_GRIPS, SwingBuild.STRINGS, SwingBuild.HAFTS, SwingBuild.WEIGHTS, SwingBuild.SHAFTS, SwingBuild.CAPS]:
		if table.has(id):
			return table[id]["desc"]
	return SwingBuild.FITTINGS[id]["desc"]


## The weapon's frame at the forge: a sword's from SwordArt (a hammer and a staff
## are drawn like swords), a bow's from BowArt.
func _frame_size() -> Vector2:
	if _bow():
		return BowArt.forge_size(build.blade, build.grip)
	return SwordArt.frame_size(build.blade, build.grip, "forge")


## The weapon itself, with nothing fitted on it: the spirit holds the runes and
## threads now, so the line that is passed on is an empty one.
func _draw_weapon(ci: CanvasItem) -> void:
	if _bow():
		BowArt.draw_forge(ci, build.blade, build.grip, build.pommel, build.arrows, [])
	else:
		SwordArt.draw(ci, build.blade, build.grip, [], "forge", {}, Vector2.ZERO, Color.WHITE, build.pommel, false,
			build.arrows if build.weapon() == "staff" else "")


## What of its frame the weapon's picture really fills, in the frame's own pixels: "top" (where it starts, its glow
## too), "bottom" (where its parts end: what stands on the anvil) and "wide" (how wide its parts are). A weapon put
## together by the join rule (version 121) is measured as drawn: a found pommel, weight or cap hangs further below
## its grip than the frame reckons, and a rare, epic or unique head has a glow above it. Any other fills its frame.
func _drawn_span(size: Vector2) -> Dictionary:
	var whole: Dictionary = BowArt.joined(build.blade, build.grip) if _bow() \
		else SwordArt.joined(build.blade, build.grip, build.pommel, build.arrows if build.weapon() == "staff" else "")
	if whole.is_empty():
		return {"top": 0.0, "bottom": size.y, "wide": size.x}
	var solid: Rect2 = whole["solid"]
	var used: Rect2 = whole["used"]
	return {"top": minf(used.position.y, 0.0), "bottom": maxf(solid.end.y, size.y), "wide": maxf(solid.size.x, size.x)}


## The weapon big over the anvil, between the tray and the niche.
func _draw_sword(_stats: Dictionary) -> void:
	var size := _frame_size()
	var span := _drawn_span(size)
	var tall := float(span["bottom"]) - float(span["top"])
	# Twice its size whenever that fits. A taller sword is drawn smaller, by a
	# whole number of screen pixels for each of its own, so they stay square.
	# The very tallest (a greatsword on a long grip) may use the few pixels above
	# SWORD_TOP and sit a little lower on the anvil, rather than drop a whole size.
	# (Version 121: by what is really drawn, and a head too wide for the room between
	# the tray and the spirit's seats is drawn smaller too.)
	var screen := maxf(roundf(float(get_window().size.y) / 360.0), 1.0)
	var fit := minf(minf((SWORD_BOTTOM - SWORD_TOP + SWORD_SLACK) / tall, WELL_W / float(span["wide"])), 2.0)
	zoom = maxf(floorf(fit * screen) / screen, 1.0 / screen)
	var roof := minf(SWORD_TOP, 0.0) if tall * zoom > SWORD_BOTTOM - SWORD_TOP else SWORD_TOP
	var top_y := maxf(SWORD_BOTTOM - float(span["bottom"]) * zoom, roof - float(span["top"]) * zoom)
	sword_bottom = top_y + float(span["bottom"]) * zoom
	var top := Vector2(CENTRE_X - size.x * zoom * 0.5, top_y).round()
	sword_top = top
	sword_size = size * zoom
	var anvil := Art.texture("swing/ui/anvil.png")
	if anvil != null:
		root.draw_texture(anvil, Vector2(CENTRE_X - anvil.get_width() * 0.5, SWORD_BOTTOM - 2).round())
	root.draw_set_transform(top, 0.0, Vector2(zoom, zoom))
	_draw_weapon(root)
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- The spirit's ring ---------------------------------------------------------

## Where seat `i` of `n` is on the ring, in degrees (0 = right, 90 = down). The
## order starts at the start mark on the left, runs along the bottom, up the
## right side and back along the top.
static func seat_angle(i: int, n: int) -> float:
	return 180.0 - (float(i) + 0.5) * 360.0 / float(maxi(n, 1))


static func seat_at(i: int, n: int) -> Vector2:
	var a := deg_to_rad(seat_angle(i, n))
	return (RING_AT + Vector2(cos(a), sin(a)) * RING_R).round()


## A seat's place on the screen. (Still "slot" in the code: a seat is the socket
## a part gives, and `build.line` holds what is in each, grip first.)
func _slot_screen(i: int) -> Rect2:
	if NEW_LOOK:
		return Rect2(nl_seat_at(i) - Vector2(NL_SOCKET, NL_SOCKET), Vector2(NL_SOCKET, NL_SOCKET) * 2.0)
	return Rect2(seat_at(i, build.line.size()) - Vector2(SEAT, SEAT) * 0.5, Vector2(SEAT, SEAT))


## Which seats hold something that is doing its job (a rune, or a thread or
## rule-bender that changes one). A thread with no rune after it is not.
func _live(stats: Dictionary) -> Array:
	var info: Dictionary = stats["slot_info"]
	var out: Array = []
	for i in build.line.size():
		out.append(build.line[i] != "" and not (info.get(i, {}) as Dictionary).has("unused"))
	return out


## The arrows on the ring, one for every thread that is changing a rune:
## [[the thread's seat, its rune's seat]]. (Version 90: an arrow from each thread
## to the rune it boosts, "so Twice is on Whirlwind is visible at once". Until
## then the thread's own pattern ran along the ring to the next seat.) A thread
## doing nothing has none. An empty seat on the way does not break it.
func links(stats: Dictionary) -> Array:
	var out: Array = []
	var info: Dictionary = stats["slot_info"]
	var effects: Array = stats["effects"]
	for i in build.line.size():
		var id: String = build.line[i]
		if id == "" or SwingBuild.FITTINGS[id]["kind"] != "band":
			continue
		var ei := int((info.get(i, {}) as Dictionary).get("band", -1))
		if ei >= 0 and ei < effects.size() and int(effects[ei]["slot"]) > i:
			out.append([i, int(effects[ei]["slot"])])
	return out


## Where an arrow's line runs, in degrees round the ring from the first seat the
## way it is read: [from, to]. Its head starts at `to`. (In the mock-up an arrow
## started 17 px from the middle of its thread's seat and its head ended 17 px
## from the middle of the rune's: right where the ring meets the middle of a
## seat's side, as it does at the foot of the ring, but under the seat's corner
## where it meets one slantwise. So it is measured to the seat's edge.)
static func link_span(pair: Array, n: int) -> Array:
	var step := 360.0 / float(maxi(n, 1))
	return [float(pair[0]) * step + rad_to_deg((seat_edge(int(pair[0]), n, true) + LINK_CLEAR) / RING_R),
		float(pair[1]) * step - rad_to_deg((seat_edge(int(pair[1]), n, false) + LINK_CLEAR + LINK_HEAD) / RING_R)]


## How far along the ring from the middle of seat `i` its edge is: on round the
## way the ring is read (`onward`), or back the way it came. (A seat is a square
## and the ring a curve that meets it slantwise at most places, so the two are
## not the same, and it is found by walking along the ring.)
static func seat_edge(i: int, n: int, onward: bool) -> float:
	var a := deg_to_rad(seat_angle(i, n))
	var seat := Rect2(seat_at(i, n) - Vector2(SEAT, SEAT) * 0.5 - Vector2(0.5, 0.5), Vector2(SEAT, SEAT))
	var along := 0.0
	while along < SEAT:
		var b := a + (-along if onward else along) / RING_R
		if not seat.has_point(RING_AT + Vector2(cos(b), sin(b)) * RING_R):
			break
		along += 0.25
	return along


var _ring_key := ""
var _ring_tex: ImageTexture
var _link_tex: ImageTexture      # the threads' arrows: drawn over the ring, under the seats

## The ring's still lines as one picture: the ring itself (open at the start
## mark), the dotted spokes, and the arcs that say which part gives which seats.
## The threads' arrows are a second picture the same size (`_link_tex`). Both
## are drawn again only when something on the ring changes.
func _ring_picture(live: Array, pairs: Array, labels: Array) -> Texture2D:
	var n := build.line.size()
	var gs := build.grip_slots()
	var hs := mini(build.head_slots(), maxi(n - gs, 0))
	var key := "%d/%d/%d" % [n, gs, hs]
	for i in n:
		key += "/%s%s" % [build.line[i], "+" if live[i] else ""]
	key += str(pairs)
	# The ring's line and the arrows stop for an arc's words where the words
	# cannot be clear of them (see arc_label).
	var size := RING_HALF * 2 + 1
	var mid := Vector2(RING_HALF, RING_HALF)
	var gaps: Array = []
	for label in labels:
		if not label[3]:
			continue
		var room: Rect2 = label[2]
		gaps.append(Rect2(room.position - (RING_AT - mid) - Vector2(2, 0), room.size + Vector2(4, 0)))
		key += str(gaps[-1])
	if key == _ring_key and _ring_tex != null:
		return _ring_tex
	_ring_key = key
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var over := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var step := 360.0 / float(maxi(n, 1))
	var first := seat_angle(0, n)
	# The arcs: the grip's seats, then the head's (none for a part that gives no seat).
	var arcs: Array = []
	if gs > 0 and n > 0:
		arcs.append([0, mini(gs, n) - 1])
	if hs > 0:
		arcs.append([gs, gs + hs - 1])
	if n > gs + hs:
		arcs.append([gs + hs, n - 1])
	# The arrows: each one's line, and where its head is and which way it points.
	var spans: Array = []
	var heads: Array = []
	for pair in pairs:
		var span := link_span(pair, n)
		spans.append(span)
		var a := deg_to_rad(first - float(span[1]))
		heads.append([mid + Vector2(cos(a), sin(a)) * RING_R, Vector2(sin(a), -cos(a)), Vector2(cos(a), sin(a))])
	var arc_in := (ARC_R - 0.5) * (ARC_R - 0.5)
	var arc_out := (ARC_R + 0.5) * (ARC_R + 0.5)
	var reach := LINK_HALF + 2.0      # how far off the ring an arrow can put a pixel
	for y in size:
		for x in size:
			var at := Vector2(x, y)
			var v := at - mid
			var rr := v.length_squared()
			if rr > arc_out:
				continue
			var deg := rad_to_deg(atan2(v.y, v.x))
			var turn := fposmod(first - deg, 360.0)      # degrees round from the first seat, the way it is read
			if rr >= arc_in:
				for a in arcs:
					if fposmod(turn - (float(a[0]) * step - ARC_PAD), 360.0) <= float(a[1] - a[0]) * step + ARC_PAD * 2.0:
						img.set_pixel(x, y, ARC_LINE)
				continue
			var d := sqrt(rr) - RING_R
			if absf(d) > reach:
				continue
			var under_words := false
			for gap in gaps:
				under_words = under_words or (gap as Rect2).has_point(at)
			if under_words:
				continue
			# The plain ring: one pixel wide, open at the start mark on the left.
			if absf(d) < 0.5 and absf(fposmod(deg, 360.0) - 180.0) > START_GAP * 0.5:
				img.set_pixel(x, y, RING_LINE)
			# An arrow: a bronze line a good two pixels wide with a dark pixel each side,
			# and its head. Bronze wins over another arrow's dark edge where two run
			# together. (The numbers are fitted to the mock-up's arrows: the same weight
			# of line and the same size of head, for every pair of seats.)
			var shade := 0      # 1: edge, 2: line, 3: head
			for k in spans.size():
				if turn >= float(spans[k][0]) and turn <= float(spans[k][1]) and d >= -2.2 and d < 1.95:
					shade = maxi(shade, 2 if d >= -1.2 and d < 0.95 else 1)
				var off: Vector2 = at - (heads[k][0] as Vector2)
				var along := off.dot(heads[k][1])
				var across := absf(off.dot(heads[k][2]))
				if along >= -0.5 and along <= LINK_HEAD + 0.5 and across <= LINK_HALF * (LINK_HEAD - along) / LINK_HEAD + 0.5:
					shade = maxi(shade, 1)
					# (The lit part of the head: the same shape drawn smaller inside it.)
					if along >= 0.3 and along <= 6.1 and across <= 3.6 * (5.6 - along) / 5.04 + 0.7:
						shade = 3
			if shade > 0:
				over.set_pixel(x, y, [LINK_EDGE, LINK_LINE, LINK_TIP][shade - 1])
	for i in n:
		var a := deg_to_rad(seat_angle(i, n))
		var dir := Vector2(cos(a), sin(a))
		for k in int(SPOKE_TO - SPOKE_FROM):
			if k % 4 < 2:
				img.set_pixelv(Vector2i((mid + dir * (SPOKE_FROM + k)).round()), RING_LINE)
	_ring_tex = ImageTexture.create_from_image(img)
	_link_tex = ImageTexture.create_from_image(over)
	return _ring_tex


## What the head and the grip are called for this weapon ("Blade", "Grip").
func _part_word(head: bool) -> String:
	return str(PART_ROWS[build.weapon()][0 if head else 1][0])


## How far the spirit's niche reaches each side of its middle at height y, to
## the inside of its line: it is an arch, narrower towards its top. (Measured off
## the backdrop: [y, px].)
const ARCH := [[8, 11], [20, 37], [32, 53], [44, 64], [56, 74], [68, 81], [80, 87], [92, 91], [104, 95], [128, 99]]

static func niche_half(y: float) -> float:
	if y <= float(ARCH[0][0]):
		return float(ARCH[0][1])
	for k in range(1, ARCH.size()):
		if y <= float(ARCH[k][0]):
			var u := (y - float(ARCH[k - 1][0])) / float(ARCH[k][0] - ARCH[k - 1][0])
			return lerpf(float(ARCH[k - 1][1]), float(ARCH[k][1]), u)
	return float(ARCH[-1][1])


## The words beside a part's arc: which part gives these seats, and how many.
## Under the arc when it is in the lower half of the ring, over it in the upper.
## Returns [words, where they are written, the room they take, true if the
## ring's line stops for them]. Where all the words cannot be written clear of
## the seats and of the ring (the trophy seat's, with five or six seats: its arc
## is up in the narrow of the arch), the part's name is written alone. (Version
## 90. Until then "Trophy: 1 seat" ran under the seat after it; in the mock-up it
## stood on the niche's line and across the ring, where an arrow to the trophy
## seat's rune would go through it.) Where not even the name is clear (one seat
## alone at the side of the ring, as on the first weapon), all the words are
## written where they always were, and the ring's line and any arrow stop for
## them (see _ring_picture). There they stand off an arrow's head by LINK_STUB,
## so the head keeps a little of its line and still reads as an arrow.
func arc_label(first: int, last: int, n: int, head: bool, word := "") -> Array:
	var count := last - first + 1
	var name := _part_word(head) if word == "" else word
	var full := "%s: %d %s" % [name, count, "seat" if count == 1 else "seats"]
	var place := _place_label(full, first, last, n)
	if label_clear(place, n):
		return [full, place.position + Vector2(0, 6), place, false]
	var short := _place_label(name, first, last, n)
	if label_clear(short, n):
		return [name, short.position + Vector2(0, 6), short, false]
	var away := 1.0 if place.get_center().y >= RING_AT.y else -1.0
	for k in 16:
		if label_off_heads(place, n):
			break
		place.position.y += away
	return [full, place.position + Vector2(0, 6), place, true]


## How much of its line an arrow's head keeps in front of words the line stops for.
const LINK_STUB := 3.0

## True if words in `place` leave every arrow's head, and LINK_STUB of the line
## behind it, alone.
static func label_off_heads(place: Rect2, n: int) -> bool:
	for i in range(1, n):
		var a := deg_to_rad(seat_angle(i, n)) + (seat_edge(i, n, false) + LINK_CLEAR + LINK_HEAD * 0.5) / RING_R
		var h := RING_AT + Vector2(cos(a), sin(a)) * RING_R
		var near := Vector2(clampf(h.x, place.position.x - 2.0, place.end.x + 2.0), clampf(h.y, place.position.y, place.end.y - 1.0))
		if near.distance_to(h) < LINK_HEAD * 0.5 + 2.0 + LINK_STUB:
			return false
	return true


## Where words go beside the arc of seats `first` to `last`: the room they take
## (their line is 6 px under its top).
func _place_label(text: String, first: int, last: int, n: int) -> Rect2:
	var from := seat_angle(first, n) + ARC_PAD     # the arc runs from here ...
	var to := seat_angle(last, n) - ARC_PAD        # ... round to here (angles go down)
	var middle := deg_to_rad((from + to) * 0.5)
	var w := _head_width(text)
	var y: float
	if sin(middle) >= 0.0:
		# The lowest point the arc reaches: straight down if it passes there.
		var low := 1.0 if (from >= 90.0 and to <= 90.0) else maxf(sin(deg_to_rad(from)), sin(deg_to_rad(to)))
		y = roundf(RING_AT.y + low * ARC_R + 11.0)
	else:
		var high := -1.0 if (from >= -90.0 and to <= -90.0) else minf(sin(deg_to_rad(from)), sin(deg_to_rad(to)))
		y = roundf(RING_AT.y + high * ARC_R - 5.0)
	# (The niche is an arch: there is less room across at the top than at the
	# bottom. The words keep inside its line, measured where they are highest.)
	var room := 94.0 if sin(middle) >= 0.0 else maxf(73.0, niche_half(y - 5.0))
	var lo := ceilf(RING_AT.x - room)
	var hi := floorf(RING_AT.x + room - w)
	var x := clampf(roundf(RING_AT.x + cos(middle) * ARC_R - w * 0.5), lo, hi)
	# They move along from under a seat, as far as the niche lets them.
	for i in n:
		var seat := Rect2(seat_at(i, n) - Vector2(SEAT, SEAT) * 0.5, Vector2(SEAT, SEAT))
		if not seat.grow(1).intersects(Rect2(x, y - 6.0, w, 7.0)):
			continue
		if seat.get_center().x >= x + w * 0.5:
			x = maxf(seat.position.x - 1.0 - w, lo)
		else:
			x = minf(seat.end.x + 1.0, hi)
	return Rect2(x, y - 6.0, w, 7.0)


## True if words in `place` are clear of every seat and of the ring's line, where
## the threads' arrows run (and of where an arrow's head would be, just before a
## seat).
static func label_clear(place: Rect2, n: int) -> bool:
	var heads: Array = []
	for i in n:
		if Rect2(seat_at(i, n) - Vector2(SEAT, SEAT) * 0.5, Vector2(SEAT, SEAT)).grow(1).intersects(place):
			return false
		if i > 0:
			var a := deg_to_rad(seat_angle(i, n)) + (seat_edge(i, n, false) + LINK_CLEAR + LINK_HEAD * 0.5) / RING_R
			heads.append(RING_AT + Vector2(cos(a), sin(a)) * RING_R)
	# (The words' own pixels are the five rows above their line.)
	for y in range(int(place.position.y) + 1, int(place.end.y) - 1):
		for x in range(int(place.position.x), int(place.end.x)):
			var at := Vector2(x, y)
			if absf(at.distance_to(RING_AT) - RING_R) < 3.5:
				return false
			for h in heads:
				if at.distance_to(h) < LINK_HALF + 2.0:
					return false
	return true


## The arcs' words for the ring as it is: [[words, where, room, gap]] (see arc_label).
func arc_labels() -> Array:
	var n := build.line.size()
	var gs := build.grip_slots()
	var hs := mini(build.head_slots(), maxi(n - gs, 0))
	var out: Array = []
	if gs > 0 and n > 0:
		out.append(arc_label(0, mini(gs, n) - 1, n, false))
	if hs > 0:
		out.append(arc_label(gs, gs + hs - 1, n, true))
	if n > gs + hs:
		out.append(arc_label(gs + hs, n - 1, n, true, TROPHY_WORD))      # Rattlecrown's trophy seat
	return out


## Centre: the spirit, and round it one seat for every socket the fitted parts
## give. The seats are the menu.
func _draw_ring(stats: Dictionary) -> void:
	var n := build.line.size()
	var live := _live(stats)
	var pairs := links(stats)
	var ring_at := RING_AT - Vector2(RING_HALF, RING_HALF)
	var labels := arc_labels()
	root.draw_texture(_ring_picture(live, pairs, labels), ring_at)
	for label in labels:
		_head(str(label[0]), label[1], FAINT)
	var start := Art.texture("spirit/forge/start_mark.png")
	if start != null:
		root.draw_texture(start, RING_AT + Vector2(-RING_R, 0) - Vector2(5, 5))
	# A little arrow between each pair of seats: the way the ring is read.
	var arrow := Art.texture("spirit/forge/ring_arrow.png")
	if arrow != null:
		for i in n - 1:
			var a := deg_to_rad(seat_angle(i, n) - 180.0 / float(n))
			root.draw_set_transform((RING_AT + Vector2(cos(a), sin(a)) * (RING_R - ARROW_IN)).round(), a - PI * 0.5, Vector2.ONE)
			root.draw_texture(arrow, Vector2(-3, -3))
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The spirit, twice its size like the weapon. It lights for a moment when
	# something is fitted. (It keeps still: nothing in the forge's backdrop moves.)
	var spirit := Art.texture("spirit/forge/spirit_forge_lit.png" if strike_t < LIT_TIME else "spirit/forge/spirit_forge.png")
	if spirit != null:
		root.draw_set_transform(RING_AT, 0.0, Vector2(2, 2))
		root.draw_texture(spirit, -Vector2(21, 28))
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The threads' arrows, under the seats: a seat with something in it hides the
	# stretch that passes it.
	if _link_tex != null and not pairs.is_empty():
		root.draw_texture(_link_tex, ring_at)
	# The seats: clickable, the chosen one marked. A rare part's own seat (the
	# Gilded Grip's ruby one) has its own picture, and since version 96 the grip's
	# ruby on its rim and a soft glow round it (ruby_glow).
	var special := int(SwingBuild.grip_part(build.grip).get("ruby_slot", -1))
	var row_seat := _does_seat(stats)
	var info: Dictionary = stats["slot_info"]
	for i in n:
		var r := _slot_screen(i)
		buttons["slot:%d" % i] = r
		if i == special:
			ruby_glow(root, r)
		var seat := Art.texture("spirit/forge/seat_special.png" if i == special else ("spirit/forge/seat_selected.png" if i == selected else "spirit/forge/seat.png"))
		if seat != null:
			root.draw_texture(seat, r.position)
		else:
			root.draw_rect(r, WELL)
			root.draw_rect(r, AMBER if i == selected else FAINT, false, 1.0)
		var id: String = build.line[i]
		var shown := id != "" and not (dragging and drag_from == i)
		if shown:
			# Something that is doing nothing here (a thread with no rune after it) is dimmed.
			_icon(_fit_kind(id), id, r.get_center(), 2.0, Color.WHITE if live[i] else Color(0.55, 0.6, 0.62, 0.8))
		elif id == "" and _carries(i, pairs) and _link_tex != null:
			# An empty seat an arrow passes through: the arrow shows in it.
			root.draw_texture_rect_region(_link_tex, r, Rect2(r.position - ring_at, r.size))
		if shown and (info.get(i, {}) as Dictionary).get("dup", false):
			_red_x(r.get_center() + Vector2(8, -8))
		if hover == "slot:%d" % i or row_seat == i:
			root.draw_rect(r.grow(1), Color(1, 1, 1, 0.5), false, 1.0)
		if i == special:
			var gem := Art.texture(RUBY_MARK)
			if gem != null:
				root.draw_texture(gem, ruby_at(r))
		if i == selected:
			_socket_focus(r.grow(2))
		if shown:
			# An active rune's button, last, so the chosen seat's corners do not cut it.
			_tag(r.get_center(), seat_button(i, stats))


## THE RUBY SEAT (version 96; Darren, 1 December 2026: "when a slot in a weapon has a specail slot like ruby, make it
## glow and clear which slot does that"). The Gilded Grip's own ruby in its gold mount (art/swing/ui/mark_ruby.png, cut
## from the grip's forge picture by tools/forge_ring/bake.py) sits on the middle of the seat's top edge, and a soft
## glow of the ruby's red lies round the seat: RUBY_GLOW steps of a pixel, each fainter, following the seat's cut
## corners, still like everything else in the forge. Claude's: where the ruby sits, and the glow's steps and strength.
const RUBY_MARK := "swing/ui/mark_ruby.png"
const RUBY_RED := Color("#c83c34")      # the ruby's own mid red (the grip's pixels)
const RUBY_GLOW := [0.55, 0.32, 0.15]      # how strong each step of the glow is, from the seat outwards
const SEAT_CUT := 3.0                   # how far a seat's corners are cut


## Where the ruby is drawn on a seat (its top left).
static func ruby_at(r: Rect2) -> Vector2:
	return Vector2(roundf(r.get_center().x) - 3.0, r.position.y - 4.0)


## The ruby seat's glow round seat `r`, drawn on `ci` before the seat (the Character page has none: its ruby line
## and the weapon's own ruby say it there).
static func ruby_glow(ci: CanvasItem, r: Rect2) -> void:
	for k in RUBY_GLOW.size():
		var d := float(k + 1)
		var col := Color(RUBY_RED.r, RUBY_RED.g, RUBY_RED.b, float(RUBY_GLOW[k]))
		var cut := SEAT_CUT + d
		var outer := r.grow(d)
		# A ring a pixel wide, d out from the seat: its four sides, then a pixel at each cut corner.
		ci.draw_rect(Rect2(outer.position.x + cut, outer.position.y, outer.size.x - cut * 2.0, 1.0), col)
		ci.draw_rect(Rect2(outer.position.x + cut, outer.end.y - 1.0, outer.size.x - cut * 2.0, 1.0), col)
		ci.draw_rect(Rect2(outer.position.x, outer.position.y + cut, 1.0, outer.size.y - cut * 2.0), col)
		ci.draw_rect(Rect2(outer.end.x - 1.0, outer.position.y + cut, 1.0, outer.size.y - cut * 2.0), col)
		for c in cut:
			var t := float(c)
			for pt in [Vector2(outer.position.x + cut - t - 1.0, outer.position.y + t), Vector2(outer.end.x - cut + t, outer.position.y + t),
					Vector2(outer.position.x + cut - t - 1.0, outer.end.y - 1.0 - t), Vector2(outer.end.x - cut + t, outer.end.y - 1.0 - t)]:
				ci.draw_rect(Rect2(pt, Vector2.ONE), col)


## True for an empty seat that a thread's arrow passes through on its way to the
## rune it changes.
func _carries(i: int, pairs: Array) -> bool:
	if build.line[i] != "":
		return false
	for pair in pairs:
		if int(pair[0]) < i and i < int(pair[1]):
			return true
	return false


## A little red X on a rune that is a second copy and so does nothing (Darren,
## 21 November, in his words: "a little red X on it to show its not usuable").
## Colour is kept for elements everywhere else; this red is his own ask, and the
## X is a shape too, so it reads without the colour.
const X_RED := Color("#e8402c")

func _red_x(c: Vector2) -> void:
	c = c.round()
	var dark := Color("#19142a")
	root.draw_rect(Rect2(c - Vector2(5, 5), Vector2(11, 11)), dark)
	for k in range(-3, 4):
		root.draw_rect(Rect2(c + Vector2(k, k) - Vector2(0.5, 0.5), Vector2(2, 2)), X_RED)
		root.draw_rect(Rect2(c + Vector2(k, -k) - Vector2(0.5, 0.5), Vector2(2, 2)), X_RED)


## The corners round the chosen seat: amber with a dark edge, so they read on the
## niche's dark and on a lit seat alike.
func _socket_focus(b: Rect2) -> void:
	var dark := Color("#19142a")
	var amber := Color("#ffc850")
	var arm := 6.0
	for corner in [[b.position, Vector2(1, 1)], [Vector2(b.end.x, b.position.y), Vector2(-1, 1)],
			[Vector2(b.position.x, b.end.y), Vector2(1, -1)], [b.end, Vector2(-1, -1)]]:
		var c: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		root.draw_rect(Rect2(c - d, Vector2(d.x * (arm + 2.0), d.y * 4.0)).abs(), dark)
		root.draw_rect(Rect2(c - d, Vector2(d.x * 4.0, d.y * (arm + 2.0))).abs(), dark)
		root.draw_rect(Rect2(c, Vector2(d.x * arm, d.y * 2.0)).abs(), amber)
		root.draw_rect(Rect2(c, Vector2(d.x * 2.0, d.y * arm)).abs(), amber)


# --- Forge effects -----------------------------------------------------------

func _update_fx(delta: float) -> void:
	t += delta
	strike_t += delta
	heat = move_toward(heat, 0.3, delta * 0.5)
	if finishing >= 0.0:
		heat = 0.0
	for list in [embers, sparks, steam]:
		var keep: Array = []
		for p in list:
			p[2] += delta
			if p[2] < p[3]:
				if list == sparks:
					p[1].y += 260.0 * delta  # sparks fall
				elif list == embers:
					p[1].x += sin(t * 3.0 + p[0].y) * 8.0 * delta
				p[0] += p[1] * delta
				keep.append(p)
		list.assign(keep)
	heat_mask.queue_redraw()
	heat_fill.queue_redraw()
	fx_top.queue_redraw()
	banner.queue_redraw()
	preview.queue_redraw()
	root.queue_redraw()


func _draw_heat_mask() -> void:
	if sword_size != Vector2.ZERO:
		heat_mask.draw_set_transform(sword_top, 0.0, Vector2(zoom, zoom))
		_draw_weapon(heat_mask)
		heat_mask.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Additive colour on the sword's own pixels: orange heat, hottest at the blade,
## and when it's finished, white-hot cooling to steel with a shine sweeping up.
func _draw_heat_fill() -> void:
	var r := Rect2(sword_top, sword_size)
	if finishing >= 0.0 and Art.texture("swing/forge-fx/heat_%s.png" % build.blade) != null:
		return  # the art's heat and shine strips take over (drawn on the banner layer)
	if finishing >= 0.0:
		var k := finishing / FINISH_TIME
		var white := clampf(1.0 - k * 2.5, 0.0, 1.0)
		heat_fill.draw_rect(r, Color(1.0, 0.75, 0.45, 0.8 * white))
		var sweep_y := lerpf(r.end.y, r.position.y - 20.0, clampf((k - 0.25) / 0.5, 0.0, 1.0))
		for i in 10:
			heat_fill.draw_rect(Rect2(r.position.x, sweep_y + i * 2.0 - 10.0, r.size.x, 2), Color(1, 1, 1, 0.08 * (5.0 - absf(i - 4.5))))
		return
	# No idle glow: the sword only flashes when a part goes on.
	var pulse := 0.0
	var steps := 0
	for i in steps:
		var y0 := r.position.y + r.size.y * i / steps
		var hotness := 1.0 - float(i) / steps  # the blade end is hottest
		var a := heat * pulse * (0.12 + 0.5 * hotness * hotness)
		heat_fill.draw_rect(Rect2(r.position.x, y0, r.size.x, r.size.y / steps + 1), Color(1.0, 0.42 + 0.3 * hotness, 0.12, a))
	if strike_t < 0.15:
		heat_fill.draw_rect(r, Color(1, 0.9, 0.7, 0.6 * (1.0 - strike_t / 0.15)))


## Draws one frame of a forge-fx strip, or nothing once it has finished.
func _fx_strip(ci: CanvasItem, name: String, pos: Vector2, start: float, hold := false, alpha := 1.0) -> void:
	var info: Dictionary = Art.json("swing/forge-fx/forge_fx.json").get("strips", {}).get(name, {})
	var tex := Art.texture("swing/forge-fx/%s.png" % name)
	if tex == null or info.is_empty() or t < start:
		return
	var frames := int(info["frames"])
	var frame := int((t - start) * float(info["fps"]))
	if frame >= frames:
		if not hold:
			return
		frame = frames - 1
	var o = info.get("origin")
	var origin := Vector2.ZERO if o == null else Vector2(o[0], o[1])
	Art.draw_strip(ci, tex, frames, frame, pos, origin, false, Color(1, 1, 1, alpha), 1.0)


func _draw_fx() -> void:
	for p in playing:
		if p[0] == "sparks":
			_fx_strip(fx_top, "sparks", p[1], p[2])
	for p in embers:
		var k: float = p[2] / p[3]
		var c := Color(1.0, 0.55 + 0.3 * (1.0 - k), 0.2, (1.0 - k) * 0.9)
		fx_top.draw_rect(Rect2((p[0] as Vector2).round(), Vector2(1, 1)), c)
	for p in sparks:
		var k: float = p[2] / p[3]
		var c := Color(1.0, 0.85 - 0.4 * k, 0.4 - 0.3 * k, 1.0 - k)
		var tail: Vector2 = p[1] * 0.02
		fx_top.draw_line(p[0], p[0] - tail, c, 1.0)
	if strike_t < 0.25:
		var k := strike_t / 0.25
		fx_top.draw_circle(strike_at, 4.0 + k * 22.0, Color(1.0, 0.8, 0.5, 0.5 * (1.0 - k)))
		fx_top.draw_arc(strike_at, 6.0 + k * 30.0, 0.0, TAU, 24, Color(1.0, 0.7, 0.3, 1.0 - k), 1.0)
	for p in steam:
		var k: float = p[2] / p[3]
		fx_top.draw_circle(p[0], 2.0 + k * 7.0, Color(0.6, 0.65, 0.7, 0.18 * (1.0 - k)))


func _draw_banner() -> void:
	# Hammer strikes and steam (normal blend).
	var keep: Array = []
	for p in playing:
		if t - float(p[2]) < 1.5:
			keep.append(p)
		if p[0] != "sparks":
			_fx_strip(banner, p[0], p[1], p[2])
	playing = keep
	if finishing < 0.0:
		return
	var heat_tex := Art.texture("swing/forge-fx/heat_%s.png" % build.blade)
	var banner_tex := Art.texture("swing/forge-fx/forged_banner.png")
	if banner_tex != null and (heat_tex != null or build.weapon() != "sword"):
		var start := t - finishing
		if heat_tex != null:
			var blade_pos := sword_top + Vector2(SwordArt.blade_x(build.blade, "forge"), 0) * zoom
			var bsrc := SwordArt.blade_size(build.blade, "forge")
			var bsize := bsrc * zoom
			# Heat cools from white-hot to steel, then a glint sweeps up the blade.
			var heat_k := (finishing - 0.1) * 10.0
			if finishing >= 0.1 and heat_k < 8.0:
				var hf := mini(int(heat_k), 7)
				banner.draw_texture_rect_region(heat_tex, Rect2(blade_pos, bsize), Rect2(hf * bsrc.x, 0, bsrc.x, bsrc.y))
			var shine_tex := Art.texture("swing/forge-fx/shine_%s.png" % build.blade)
			var shine_k := (finishing - 0.9) * 16.0
			if shine_tex != null and finishing >= 0.9 and shine_k < 8.0:
				banner.draw_texture_rect_region(shine_tex, Rect2(blade_pos, bsize), Rect2(mini(int(shine_k), 7) * bsrc.x, 0, bsrc.x, bsrc.y))
		# (A bow, a hammer and a staff have no heat pictures of their own: the glow
		# drawn in code, clipped to the weapon, does it; see _draw_heat_fill.)
		var fade := clampf((FINISH_TIME - finishing) / 0.3, 0.0, 1.0)
		_fx_strip(banner, "forged_banner", Vector2(centre_x() + 20.0, sword_top.y + 40), start + 0.2, true, fade)
		return
	var k := finishing / FINISH_TIME
	var a := clampf(k * 4.0, 0.0, 1.0) * clampf((1.0 - k) * 4.0, 0.0, 1.0)
	var y := 150.0 - 8.0 * (1.0 - clampf(k * 3.0, 0.0, 1.0))
	banner.draw_rect(Rect2(0, y - 22, 640, 34), Color(0, 0, 0, 0.55 * a))
	var f := Art.font("Silkscreen-Regular")
	banner.draw_string_outline(f, Vector2(0, y + 4), "FORGED!", HORIZONTAL_ALIGNMENT_CENTER, 640, 16, 4, Color(0.1, 0.05, 0.02, a))
	banner.draw_string(f, Vector2(0, y + 4), "FORGED!", HORIZONTAL_ALIGNMENT_CENTER, 640, 16, Color(1.0, 0.75, 0.3, a))
	var names: Array = []
	for e in build.compute()["effects"]:
		names.append(SwingBuild.FITTINGS[e["id"]]["name"])
	var sub := "%s + %s" % [_name(build.blade), _name(build.grip)]
	if not names.is_empty():
		sub += ":  " + ", ".join(names)
	banner.draw_string(Art.font(Art.TEXT), Vector2(0, y + 18), sub, HORIZONTAL_ALIGNMENT_CENTER, 640, Art.TEXT_SIZE, Color(0.9, 0.86, 0.8, a))


## How "what it does" is set out, roomiest first. The first one that fits is used.
## icon: the rune's 26 px picture beside its words. full: every rune's whole
## sentence; without it only the rune you point at (or the chosen seat's) is
## written out and the others keep to their names, so a full ring still fits.
## joined: the last resort for a rune under three or four threads on a full
## ring, where a line for each thread can't fit: one sentence with the threads
## worked into it, and their names under it.
const DOES_HINT := "Point at a seat to read it."
const DOES_PLANS := [
	{"icon": true, "text_x": 33.0, "line": 13.0, "gap": 7.0, "full": true},
	{"icon": false, "text_x": 8.0, "line": 12.0, "gap": 5.0, "full": true},
	{"icon": false, "text_x": 8.0, "line": 12.0, "gap": 4.0, "full": false},
	{"icon": false, "text_x": 8.0, "line": 11.0, "gap": 2.0, "full": false},
	{"icon": false, "text_x": 8.0, "line": 11.0, "gap": 2.0, "full": false, "joined": true},
]


## The seat "what it does" is about: the one the mouse is on, else the chosen one.
func _focus_seat() -> int:
	if hover.begins_with("slot:"):
		return int(hover.split(":")[1])
	return selected


## The rune (its number among the effects) that the mouse or the chosen seat
## points at: the rune in that seat, or the rune a thread there changes. A row
## of "what it does" under the mouse counts too. -1: none.
func _focus_effect(stats: Dictionary) -> int:
	if hover.begins_with("does:"):
		return int(hover.split(":")[1])
	var seat := _focus_seat()
	var effects: Array = stats["effects"]
	for ei in effects.size():
		if int(effects[ei]["slot"]) == seat:
			return ei
	var si: Dictionary = (stats["slot_info"] as Dictionary).get(seat, {})
	return int(si.get("band", -1))


## The seat of the rune whose row in "what it does" the mouse is on (-1: none),
## so the ring can show which seat the row is about.
func _does_seat(stats: Dictionary) -> int:
	if not hover.begins_with("does:"):
		return -1
	var ei := int(hover.split(":")[1])
	var effects: Array = stats["effects"]
	return int(effects[ei]["slot"]) if ei < effects.size() else -1


## A rune's name for its row. (Until version 90 an active rune's row said its
## button when its sentence was left out, "Leap: Q". Its seat on the ring shows
## the button now, so no words say it: Darren, 1 December, "It shows the button
## now so no need to say hold right click etc".)
func does_title(e: Dictionary) -> String:
	return str(SwingBuild.FITTINGS[e["id"]]["name"])


## A rune's words for "what it does": what the bare rune does, then one line for
## each thread that changes it, saying what that thread adds (Darren, 21
## November: "any threads affecting it to show then and what they increase.
## rather than just a big decription"). Each line is [text, the thread's name
## when the line starts one ("" otherwise), indent].
const THREAD_INDENT := 7.0

func does_lines(e: Dictionary, width: float, joined := false) -> Array:
	var out: Array = []
	if joined:
		for l in _wrap(SwingBuild.sentence(e), width):
			out.append([l, "", 0.0])
		return out
	for l in _wrap(SwingBuild.base_sentence(e), width):
		out.append([l, "", 0.0])
	for th in SwingBuild.thread_lines(e):
		var name := "%s:" % th["name"]
		var wrapped := _wrap("%s %s." % [name, th["text"]], width - THREAD_INDENT)
		for i in wrapped.size():
			out.append([wrapped[i], name if i == 0 else "", THREAD_INDENT])
	return out


## Sets out "what it does" for one plan: {rows: [{title, lines, h}], notes, hint, height}.
## idle: the fittings doing nothing, as {seat, name, why}. seat: the seat pointed
## at. room: the height there is (the hint is only added when it still fits).
func _plan_does(effects: Array, idle: Array, plan: Dictionary, focus: int, seat: int, width: float, room: float) -> Dictionary:
	var rows: Array = []
	var height := 0.0
	var line: float = plan["line"]
	var joined: bool = plan.get("joined", false)
	var named_threads := 0   # lines of thread names under a joined sentence
	for ei in effects.size():
		var e: Dictionary = effects[ei]
		var lines: Array = []
		if plan["full"] or ei == focus:
			lines = does_lines(e, width - float(plan["text_x"]), joined)
			if joined:
				var names := thread_names(e, width - float(plan["text_x"]))
				named_threads += names.size()
				lines.append_array(names)
		var h := line + lines.size() * line
		if plan["icon"]:
			h = maxf(h, 28.0)
		rows.append({"title": does_title(e), "lines": lines, "h": h})
		height += h + float(plan["gap"])
	# What does nothing, and why. On a crowded ring only the one pointed at says
	# why; the others are named in one line.
	var note_lines: Array = []
	var named: PackedStringArray = []
	for n in idle:
		if plan["full"] or int(n["seat"]) == seat:
			note_lines.append(_wrap("%s: %s" % [n["name"], n["why"]], width))
		else:
			named.append(str(n["name"]))
	if not named.is_empty():
		note_lines.append(_wrap("Doing nothing here: %s." % ", ".join(named), width))
	for l in note_lines:
		height += (l as Array).size() * line + 4.0
	# With only one written out, a last line says how to read the others.
	var hint: Array = []
	if not plan["full"] and effects.size() + idle.size() >= 2:
		var words := _wrap(DOES_HINT, width)
		if height + words.size() * line <= room:
			hint = words
			height += hint.size() * line
	# (Those names go first when there is no room for them: the sentence says it all.)
	if named_threads > 0 and height > room:
		for row in rows:
			var kept: Array = []
			for l in row["lines"]:
				if not str(l[1]).begins_with(THREADS_WORD):
					kept.append(l)
			var cut := float((row["lines"] as Array).size() - kept.size()) * line
			row["h"] = float(row["h"]) - cut
			row["lines"] = kept
			height -= cut
	return {"rows": rows, "notes": note_lines, "hint": hint, "height": height}


## The threads on a rune, named in a line or two for under its joined sentence:
## [text, THREADS_WORD (marks the line as this one), 0].
const THREADS_WORD := "Threads:"

func thread_names(e: Dictionary, width: float) -> Array:
	var names: PackedStringArray = []
	for th in SwingBuild.thread_lines(e):
		names.append(str(th["name"]))
	if names.is_empty():
		return []
	var out: Array = []
	for l in _wrap("%s %s." % [THREADS_WORD, ", ".join(names)], width):
		out.append([l, THREADS_WORD, 0.0])
	return out


## Right: a row per rune, its name and one sentence; then the fittings that do
## nothing (and why). It never runs off its plate: with more to say the rows
## close up, and with a full ring only the rune you point at is written out.
## Pointing at a row marks its seat on the ring; clicking it chooses that seat.
func _draw_does(stats: Dictionary) -> void:
	var plate := does_rect(stats)
	var x := plate.position.x + 8.0
	var width := plate.size.x - 16.0
	_head("What it does", Vector2(x, plate.position.y + 14), DIM)
	var effects: Array = stats["effects"]
	var info: Dictionary = stats["slot_info"]
	var top := plate.position.y + 22.0
	var bottom := plate.end.y - 7.0
	var idle: Array = []
	for i in build.line.size():
		var si: Dictionary = info.get(i, {})
		if build.line[i] != "" and si.has("unused"):
			idle.append({"seat": i, "name": str(SwingBuild.FITTINGS[build.line[i]]["name"]), "why": str(si.get("why", "does nothing here."))})
	if effects.is_empty() and idle.is_empty():
		# (With threads but no rune, the notes below say why nothing happens instead.)
		var ey := top + 10.0
		for l in _wrap("Nothing fitted yet. Pick a rune on the left, then click a seat.", width):
			_body(l, Vector2(x, ey), DIM)
			ey += 13
	var focus := _focus_effect(stats)
	var plan: Dictionary = DOES_PLANS[0]
	var set_out := {}
	for pl in DOES_PLANS:
		plan = pl
		set_out = _plan_does(effects, idle, pl, focus, _focus_seat(), width, bottom - top)
		if float(set_out["height"]) <= bottom - top:
			break
	does_fits = float(set_out["height"]) <= bottom - top
	does_plan = DOES_PLANS.find(plan)
	var y := top
	var line_h: float = plan["line"]
	var rows: Array = set_out["rows"]
	for ei in effects.size():
		var row: Dictionary = rows[ei]
		var h: float = row["h"]
		if y + h > bottom + 0.5:
			# (Only with more runes than any weapon in the prototype can hold.)
			_body("and %d more" % (effects.size() - ei), Vector2(x, bottom - 2), DIM)
			return
		var e: Dictionary = effects[ei]
		var key := "does:%d" % ei
		buttons[key] = Rect2(plate.position.x + 4.0, y - 1.0, plate.size.x - 8.0, h + 2.0)
		# Its bar is lit when this is the rune being pointed at (on the ring or here).
		var on := ei == focus
		root.draw_rect(Rect2(x, y, 2, h), FOCUS if on else FAINT)
		if plan["icon"]:
			_icon("runes", e["id"], Vector2(x + 18, y + 14))
		var ly := y + line_h - 2.0
		_body(row["title"], Vector2(x + float(plan["text_x"]), ly), AMBER if on or plan["full"] else INK)
		for l in row["lines"]:
			ly += line_h
			var lx := x + float(plan["text_x"]) + float(l[2])
			if str(l[1]) == THREADS_WORD:
				# (Under a joined sentence: the threads on it, named in their colour.)
				_body(str(l[0]), Vector2(lx, ly), THREAD_HOT)
				continue
			_body(str(l[0]), Vector2(lx, ly))
			if str(l[1]) != "":
				# A thread's line: a tick in the margin and its name lit, as on the ring.
				root.draw_rect(Rect2(lx - THREAD_INDENT + 1.0, ly - 5.0, 3, 1), THREAD_WARM)
				_body(str(l[1]), Vector2(lx, ly), THREAD_HOT)
		y += h + float(plan["gap"])
	for lines in set_out["notes"]:
		for l in lines:
			if y + line_h > bottom + 0.5:
				return
			_body(l, Vector2(x, y + line_h - 3.0), DIM)
			y += line_h
		y += 4.0
	for l in set_out["hint"]:
		if y + line_h > bottom + 0.5:
			return
		_body(l, Vector2(x, y + line_h - 3.0), FAINT)
		y += line_h


var does_plan := 0      # which of DOES_PLANS the last "what it does" used
var does_fits := true   # the last "what it does" fitted its plate (checked by tests/smoke_forge.gd)


## What each number is called, and where it sits on the stats plate (column, row).
## One column since the forge spirit took the middle of the screen: the plate is
## too narrow for two.
const STAT_ROWS := [
	["damage", 0, 0], ["speed", 0, 1], ["reach", 0, 2], ["crit", 0, 3], ["crit_damage", 0, 4], ["slots", 0, 5], ["move", 0, 6],
]
## A bow's: how far its arrows fly where a sword has its reach, and walking while
## shooting. (Range is a share of the shortbow's, as reach is of the broadsword's.)
const BOW_STAT_ROWS := [
	["damage", 0, 0], ["speed", 0, 1], ["range", 0, 2], ["crit", 0, 3], ["crit_damage", 0, 4], ["slots", 0, 5], ["shoot_move", 0, 6],
]
## A hammer's and a staff's have more: how big the patch of floor a slam hits is;
## a staff's spell size, written "Blast", and its bar of mana (what its runes spend).
const HAMMER_STAT_ROWS := [
	["damage", 0, 0], ["speed", 0, 1], ["reach", 0, 2], ["impact", 0, 3], ["crit", 0, 4], ["crit_damage", 0, 5], ["slots", 0, 6], ["move", 0, 7],
]
const STAFF_STAT_ROWS := [
	["damage", 0, 0], ["speed", 0, 1], ["range", 0, 2], ["size", 0, 3], ["crit", 0, 4], ["crit_damage", 0, 5], ["mana", 0, 6], ["slots", 0, 7],
	["cast_move", 0, 8],
]
## The picture beside a number, where it isn't called what the number is.
const STAT_ICONS := {"shoot_move": "move", "cast_move": "move"}


## Which numbers a weapon shows (`s` is its compute()).
static func stat_rows(s: Dictionary) -> Array:
	match s.get("weapon", "sword"):
		"bow": return BOW_STAT_ROWS
		"hammer": return HAMMER_STAT_ROWS
		"staff": return STAFF_STAT_ROWS
	return STAT_ROWS


## A weapon's numbers as the stats plate shows them.
static func stat_values(s: Dictionary) -> Dictionary:
	var out := {
		"damage": float(s["damage"]),
		"speed": roundf(float(s["speed"]) * 100.0),
		"crit": roundf(float(s["crit"]) * 100.0),
		"crit_damage": float(s["crit_damage"]),
		"slots": float((s["line"] as Array).size()),
	}
	var walk := roundf(float(s.get("swing_move", SwingBuild.SWING_MOVE)) * 100.0)
	match s.get("weapon", "sword"):
		"bow":
			out["range"] = roundf(float(s.get("range", SwingBuild.BOW_RANGE)) / SwingBuild.BOW_RANGE * 100.0)
			out["shoot_move"] = walk
		"staff":
			# (Range is a share of the shortbow's for a staff too, so the two can be compared.)
			out["range"] = roundf(float(s.get("range", SwingBuild.STAFF_RANGE)) / SwingBuild.BOW_RANGE * 100.0)
			out["size"] = roundf(float(s.get("size", 1.0)) * 100.0)
			# (Its basic attack is free since version 34: the number is the bar its runes spend.)
			out["mana"] = SwingBuild.MANA
			out["cast_move"] = walk
		"hammer":
			out["reach"] = roundf(float(s["reach"]) * 100.0)
			out["impact"] = roundf(float(s.get("impact", SwingBuild.HAMMER_IMPACT)) / SwingBuild.HAMMER_IMPACT * 100.0)
			out["move"] = walk
		_:
			out["reach"] = roundf(float(s["reach"]) * 100.0)
			out["move"] = walk
	return out


static func _plain(v: float) -> String:
	return ("%d" % roundi(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % (roundf(v * 10.0) / 10.0))


static func stat_text(key: String, v: float) -> String:
	match key:
		"damage": return "Damage %s" % _plain(v)
		"speed": return "Speed %d%%" % roundi(v)
		"reach": return "Reach %d%%" % roundi(v)
		"range": return "Range %d%%" % roundi(v)
		"shoot_move": return "Walk, shooting %d%%" % roundi(v)     # ("Walk while ..." is too wide with a change beside it)
		"cast_move": return "Walk, casting %d%%" % roundi(v)
		"impact": return "Impact %d%%" % roundi(v)
		"size": return "Blast %d%%" % roundi(v)     # ("Spell size" is too wide with a change beside it)
		"mana": return "Mana %s, +%s a second" % [_plain(v), _plain(SwingBuild.MANA_REGEN)]
		"crit": return "Crit %d%%" % roundi(v)
		"crit_damage": return "Crit hits x%s" % _plain(v)
		"slots": return "Seats %d" % roundi(v)
		"move": return "Walk, swinging %d%%" % roundi(v)
	return ""


## The change in a number, as it is written beside it: "+8.3", "-60%". Empty for no change.
static func delta_text(key: String, d: float) -> String:
	if absf(d) < 0.05:
		return ""
	var amount := _plain(absf(d))
	if key in ["speed", "reach", "crit", "move", "range", "shoot_move", "cast_move", "impact", "size"]:
		amount += "%"
	return ("+" if d > 0.0 else "-") + amount


## The part whose effect the stats plate should show: a blade, grip or pommel in
## the tray that isn't the one fitted, under the mouse (or the keys' cursor).
func _compare_id() -> String:
	if TABS[tab] != "sword":
		return ""
	var cards := _cards()
	var i := -1
	if hover.begins_with("card:"):
		i = int(hover.split(":")[1])
	elif keys_on_cards:
		i = card
	if i < 0 or i >= cards.size() or cards[i]["locked"]:
		return ""
	var id: String = cards[i]["id"]
	return "" if _on_sword(id) else id


## What the sword's numbers would be with this blade, grip or pommel fitted.
func stats_with(id: String) -> Dictionary:
	var b := SwingBuild.new()
	b.set_data(build.get_data())
	_fit_part(b, id)
	return b.compute()


## The weapon's numbers, on a bordered plate of their own. While the cursor is on
## a part you could fit, each number it would change shows the change beside it:
## green with a plus for a gain, red with a minus for a loss.
func _draw_stats(stats: Dictionary) -> void:
	var plate := stats_rect(stats)
	var at := plate.position
	var with_id := _compare_id()
	var now := stat_values(stats)
	var then := now if with_id == "" else stat_values(stats_with(with_id))
	if with_id == "":
		_head("Stats", at + Vector2(14, 14), INK)
		_head(_cut_head(_name(build.blade), plate.size.x - 60), at + Vector2(14, 14), DIM, 8, plate.size.x - 24, HORIZONTAL_ALIGNMENT_RIGHT)
	elif stat_changes(now, then).is_empty():
		_head("The same numbers", at + Vector2(14, 14), DIM)
	else:
		_head(_cut_head("With the " + _name(with_id), plate.size.x - 24), at + Vector2(14, 14), FOCUS)
	var rows := stat_rows(stats)
	for row in rows:
		var key: String = row[0]
		var d: float = float(then[key]) - float(now[key])
		_stat(key, stat_text(key, now[key]), at + stat_at(row, rows), delta_text(key, d), d > 0.0)


## Where a number sits on the stats plate (its text baseline), from the plate's corner.
static func stat_at(row: Array, _rows: Array = STAT_ROWS) -> Vector2:
	return Vector2(8, STAT_HEAD + 9.0 + int(row[2]) * STAT_LINE)


## How much room a number has across the plate, with its change beside it.
static func stat_room() -> float:
	return RIGHT.size.x - 8.0 - 6.0


## The numbers a part would change: {name: "+8.3"}.
static func stat_changes(now: Dictionary, then: Dictionary) -> Dictionary:
	var out := {}
	for key in now:
		var d := delta_text(key, float(then[key]) - float(now[key]))
		if d != "":
			out[key] = d
	return out


## How wide a number is on the plate with a change beside it (icon, words, change).
func stat_width(text: String, change: String) -> float:
	var f := Art.font(Art.TEXT)
	var w := 12.0 + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x
	if change != "":
		w += 4.0 + f.get_string_size(change, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x
	return w


## One number on the stats plate: its icon, the words, then the change a hovered
## part would make. pos is the text baseline. The icon lights for a moment when
## the number itself changes.
func _stat(name: String, text: String, pos: Vector2, change := "", gain := true) -> void:
	if _stat_last.has(name) and _stat_last[name] != text:
		_stat_lit[name] = t
	_stat_last[name] = text
	var lit: bool = t - float(_stat_lit.get(name, -9.0)) < 1.2
	var icon := Art.texture("swing/ui/stat_%s%s.png" % [STAT_ICONS.get(name, name), "_hot" if lit else ""])
	var x := pos.x
	if icon != null:
		root.draw_texture(icon, Vector2(x, pos.y - 8))
	x += 12.0
	_body(text, Vector2(x, pos.y), AMBER if lit else INK)
	if change != "":
		x += Art.font(Art.TEXT).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x + 4.0
		_body(change, Vector2(x, pos.y), GAIN if gain else LOSS)


# --- THE NEW LOOK (version 135, the menus build kit's forge.png) -----------------------------------------------------
## "No plates": the world dimmed to 240, the hearth's dithered light from below, the carved stone ring, the live coals
## along the foot with the lit spirit sitting in them, still sparks, a thin bronze border (art/ui/forge/, baked by
## tools/new_art/cut_menus.py from the menus thread's forge3.py: nothing in them moves). THE WEAPON IS THE CENTREPIECE
## (Darren, 18 December: "this is all about the weapon and it's just small on that screen"): built from its parts'
## forge pictures, upright in the middle of the ring, 3 window pixels to each of its own (smaller only when it would
## not fit). The seats are bronze sockets set into the ring: the blade's up top (-150 and -30 degrees for two), the
## grip's below (150, 90 and 30 for three), a trophy seat at the left; only the seats the weapon has. Left: the title,
## the tabs, the parts (or runes or threads) by kind, then the part under the cursor, what it says, and the weapon's
## runes and threads in their colours. Right: WHAT IT DOES (the rune at the picked seat) over the STATS. Top right:
## the presets. Every button and every press does what it did (only the look changed: the build kit's rule).
## Claude's: where seats go when a weapon has another number of them, the trophy seat, the tray's scrolling, how a
## long name or sentence gives way, and the prompts along the foot (the mock-up's, with Select's preset).
const Crafted := preload("res://scripts/ui/crafted.gd")
const Plain := preload("res://scripts/ui/plain.gd")
static var NEW_LOOK := true           # (a switch, not in the lab; the checks of the old plates' layout turn it off)
const NL_RING := Vector2(320, 191)     # the carved ring's middle (dots: the 1280 picture's 640, 382)
const NL_R := 113.0                    # its radius, to the middle of the band
const NL_SOCKET := 18.0                # a socket's bronze rim
const NL_FIT := 97.0                   # the biggest weapon stays within this of the ring's middle: clear of the band (version 137)
const NL_ZOOM := 1.0                   # ONE SIZE FOR EVERY WEAPON (22 December 2026): two window pixels to each of its own
const NL_SEAT_ICON := 52               # a seated rune's or thread's icon (window pixels; 60 before version 137)...
const NL_HOLE := NL_SOCKET - 4.0       # ... cut to a round this far across from its middle, inside the socket's hole
## The columns either side of the weapon (version 160, scripts/ui/crafted.gd: stand-ins): the parts lie in the pockets of
## a leather tool roll, what is picked is on a paper tag under it, what the weapon does on another at the right.
const NL_TITLE := Rect2(12, 10, 138, 26)
const NL_ROLL := Rect2(12, 58, 178, 172)       # (clear of the widest group of seats)
const NL_TAG := Rect2(12, 235, 198, 95)
const NL_DOES := Rect2(452, 46, 176, 236)      # (as tall as its words and numbers ask, down to NL_DOES_END)
const NL_DOES_END := 330.0
const NL_STATS_TOP := 163.0            # the numbers' heading, unless the words above it need the room
const NL_PRESETS := Rect2(462, 12, 166, 22)
const NL_LEFT := 22.0                  # the roll's pockets ...
const NL_LEFT_W := 160.0
const NL_TRAY_TOP := 63.0              # ... and their headings, from here
const NL_TRAY_FLOOR := 226.0           # ... to here
const NL_CARD := 28.0
const NL_PITCH := 32.0
const NL_PER_ROW := 5
const NL_HEAD := 11.0                  # a heading, over its first pockets
const NL_RIGHT := 462.0                # the right tag's words
const NL_RIGHT_W := 156.0
const NL_PAPER := {"active": Color8(104, 60, 150), "passive": Color8(28, 100, 90), "thread": Color8(136, 78, 22), "ruby": Color8(150, 40, 44)}
const NL_INK := {"active": Color("#a886c8"), "passive": Color("#6ab0a4"), "thread": Color("#cf8a48")}


## Where the weapon stands: its middle across the screen (the hammer's blow and the banner come here).
func centre_x() -> float:
	return NL_RING.x if NEW_LOOK else CENTRE_X


## Seat `i`'s angle on the carved ring, in degrees (0 right, 90 down). Every seat sits side by side in ONE group,
## however many the parts give (Darren, 19 December: "if a weapon parts give it two seats, just put two next to each
## other on the circle"; the head's no longer at the top and the grip's at the bottom): the group is centred at the
## ring's top, `NL_STEP` apart, read clockwise in the line's order (grip's seats first, then the head's, then a
## trophy seat), so the next seat along is the one a thread acts on. Six or more seats would reach down the left side
## over the picked part's words, so a long group starts at `NL_FROM` (just above the ring's left) and closes up to
## span `NL_SPAN` at most, running on down the right side.
func nl_seat_angle(i: int) -> float:
	return nl_angle_of(i, build.line.size())


const NL_STEP := 40.0
const NL_FROM := -170.0
const NL_SPAN := 200.0


## The same for seat i of `n` seats.
static func nl_angle_of(i: int, n: int) -> float:
	if n <= 1:
		return -90.0
	var step := minf(NL_STEP, NL_SPAN / float(n - 1))
	var start := maxf(-90.0 - step * float(n - 1) * 0.5, NL_FROM)
	return start + step * float(i)


func nl_seat_at(i: int) -> Vector2:
	var a := deg_to_rad(nl_seat_angle(i))
	return (NL_RING + Vector2(cos(a), sin(a)) * NL_R).round()


## Draws a whole-screen layer from art/ui/forge/ (1280 x 720, or 640 x 360 drawn twice its size).
func _nl_layer(name: String) -> void:
	var tex := Art.texture("ui/forge/%s.png" % name)
	if tex != null:
		root.draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(640, 360)), false)


func _draw_forge_new() -> void:
	buttons.clear()
	var stats := build.compute()
	Plain.dim(root, Plain.FORGE_DIM)
	_nl_layer("glow")
	_nl_layer("carved_ring")
	_nl_layer("coal_bed")
	_nl_layer("sparks")
	_nl_weapon()
	_nl_ways(stats)
	_nl_seats(stats)
	var spirit := Art.texture("spirit/forge/spirit_forge_lit.png")
	if spirit != null:
		root.draw_texture(spirit, (Vector2(320, 347) - spirit.get_size() * 0.5).round())
	_nl_layer("border")
	_nl_header()
	_nl_tray()
	_nl_part(stats)
	var set_out := nl_right(stats)
	Crafted.tag(root, set_out["tag"])
	_nl_does(set_out)
	_nl_stats(stats, set_out)
	_nl_presets()
	if dragging:
		for i in build.line.size():
			var r := _slot_screen(i)
			Plain.box(root, r.grow(3), 40, Color(0, 0, 0, 0), Color(Plain.SEL, 0.9) if hover == "slot:%d" % i else Color(1, 1, 1, 0.35), 2)
		_nl_icon(drag_id, root.get_local_mouse_position(), 52)


## A fitting's new icon (`px` 32 to 72), a part's approved icon (half its size), or the old picture.
func _nl_icon(id: String, mid: Vector2, px: int, tint := Color.WHITE) -> void:
	if SwingBuild.FITTINGS.has(id):
		Plain.draw_icon(root, id, mid, px, tint)
	else:
		_icon(_card_kind(id), id, mid, 2.0, tint)


func _card_kind(id: String) -> String:
	for c in _cards():
		if str(c["id"]) == id:
			return str(c.get("kind", TABS[tab]))
	return "blades"


## The weapon, the screen's hero: drawn by the join rule's new look (`Joined.hero`: a thin line in each part's rarity
## colour, a soft aura behind), INSIDE THE RING (version 137, Darren: "weapons like dagger arent centered in circle
## because they are different size they cover the top, make all weapons fit into the circle"; the kit had it hang from
## y=50 over the ring's top): what is really drawn is centred on the ring's middle.
## ONE SCALE (22 December 2026, Darren: "when changing hammer parts it makes the hammer look bigger or smaller ... check
## all weapons dont do this unless the part is actually a bit bigger"): until then each build took the biggest of four
## sizes that fitted the ring, so a counterweight two pixels longer shrank the whole hammer by a third. Now every
## weapon, whatever its parts, is drawn at NL_ZOOM, the size at which the longest build of all still fits (`NL_FIT`),
## so only a part that is drawn bigger looks bigger.
func _nl_weapon() -> void:
	SwordArt.Joined.hero = true
	var size := _frame_size()
	var drawn := _drawn_rect(size)
	zoom = NL_ZOOM
	var top := ((NL_RING - drawn.get_center() * zoom) * 2.0).round() * 0.5
	sword_top = top
	sword_size = size * zoom
	sword_bottom = top.y + drawn.end.y * zoom
	sword_drawn = Rect2(top + drawn.position * zoom, drawn.size * zoom)
	root.draw_set_transform(top, 0.0, Vector2(zoom, zoom))
	_draw_weapon(root)
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	SwordArt.Joined.hero = false


## What of its frame the weapon's pictures really fill, with the hero look's line (its frame when there is no joined
## picture).
func _drawn_rect(size: Vector2) -> Rect2:
	var whole: Dictionary = BowArt.joined(build.blade, build.grip) if _bow() \
		else SwordArt.joined(build.blade, build.grip, build.pommel, build.arrows if build.weapon() == "staff" else "")
	if whole.is_empty():
		return Rect2(Vector2.ZERO, size)
	return (whole["solid"] as Rect2).merge(whole["used"] as Rect2)


## A fitted rune or thread in a seat (version 137, Darren: "icons for runes they overlap seat circles"): the
## `NL_SEAT_ICON` icon cut to a round `NL_HOLE` across, inside the socket's dark hole, so no corner or glow reaches the
## bronze rim.
func _nl_seat_icon(id: String, mid: Vector2, tint: Color) -> void:
	var tex: Texture2D = Plain.icon(id, NL_SEAT_ICON) if SwingBuild.FITTINGS.has(id) else null
	var size := Vector2.ZERO
	if tex != null:
		size = tex.get_size()
	elif SwingBuild.FITTINGS.has(id):
		tex = Plain.old_icon(id)
		size = Vector2.ONE * float(NL_SEAT_ICON) * 0.5
	if tex == null:
		_nl_icon(id, mid, NL_SEAT_ICON, tint)
		return
	var at := (mid - size * 0.5).floor()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for k in 48:
		var p := mid + Vector2.from_angle(TAU * float(k) / 48.0) * NL_HOLE
		pts.append(p)
		uvs.append((p - at) / size)
	root.draw_colored_polygon(pts, tint, uvs, tex)


## WHICH WAY IT WORKS (22 December 2026, Darren: "need a clearer way to show which way threads and runes affect ...
## maybe a little arrow as part of the circle"). Every seat's circle has a small arrow growing out of its rim towards the
## next seat, the way the ring is read. It is dull bronze while nothing passes that way. A thread at work has it bright, with a
## lit line along the ring's band to the rune it changes and a second arrowhead coming in at that rune's circle, so
## the pair is one picture whatever stands between them. An arrow is a triangle NL_ARROW_W wide on the rim, its tip NL_ARROW off it, shorter
## where the seats stand close. The last seat has none (nothing comes after it).
const NL_ARROW := 12.0
const NL_ARROW_W := 9.0           # (half its width)
const NL_WAY_DULL := Color8(150, 104, 62)
const NL_WAY_LIT := Color8(255, 206, 110)
const NL_WAY_EDGE := Color8(12, 7, 6)


## [the arrow out of seat `i`'s circle, or into it (`into`)] as three points: the tip, then the two on the wider side.
func nl_arrow(i: int, into := false) -> PackedVector2Array:
	var n := build.line.size()
	var j := i - 1 if into else i + 1
	if i < 0 or i >= n or j < 0 or j >= n:
		return PackedVector2Array()
	var rim := NL_SOCKET + 1.5
	var a := deg_to_rad(nl_seat_angle(i))
	var gap := deg_to_rad(absf(nl_seat_angle(j) - nl_seat_angle(i))) * NL_R - rim * 2.0     # (the band free between the two)
	var tall := clampf(gap * 0.5 - 1.0, 4.0, NL_ARROW)
	var near := rim - 2.5                       # (its foot goes in under the rim, so it is one shape with the circle)
	var at := func(along: float, off: float) -> Vector2:
		var b := a + (-along if into else along) / NL_R
		return NL_RING + Vector2(cos(b), sin(b)) * (NL_R + off)
	if into:
		return PackedVector2Array([at.call(rim + 0.5, 0.0), at.call(rim + tall, NL_ARROW_W), at.call(rim + tall, -NL_ARROW_W)])
	return PackedVector2Array([at.call(rim + tall, 0.0), at.call(near, NL_ARROW_W), at.call(near, -NL_ARROW_W)])


func _nl_ways(stats: Dictionary) -> void:
	var n := build.line.size()
	var from := {}      # the seats of the threads at work
	var to := {}
	for pair in links(stats):
		from[int(pair[0])] = true
		to[int(pair[1])] = true
		var a := deg_to_rad(nl_seat_angle(int(pair[0]))) + (NL_SOCKET + 2.0) / NL_R
		var b := deg_to_rad(nl_seat_angle(int(pair[1]))) - (NL_SOCKET + 8.0) / NL_R
		if b > a:
			root.draw_arc(NL_RING, NL_R, a, b, 48, NL_WAY_EDGE, 5.0)
			root.draw_arc(NL_RING, NL_R, a, b, 48, NL_WAY_LIT, 2.5)
	for i in n:
		_nl_arrow(nl_arrow(i), NL_WAY_LIT if from.has(i) else NL_WAY_DULL)
		if to.has(i):
			_nl_arrow(nl_arrow(i, true), NL_WAY_LIT)


func _nl_arrow(pts: PackedVector2Array, col: Color) -> void:
	if pts.is_empty():
		return
	var mid := (pts[0] + pts[1] + pts[2]) / 3.0
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - mid).normalized() * 2.5)
	root.draw_colored_polygon(out, NL_WAY_EDGE)
	root.draw_colored_polygon(pts, col)


## The sockets in the ring: a bronze rim, a dark hole with its shadow, the fitted icon (clipped to the hole), an active
## rune's button at its lower right, the picked seat in a pale gold ring. No BLADE or GRIP words since version 137: the
## seats are one group (`nl_seat_angle`).
func _nl_seats(stats: Dictionary) -> void:
	var n := build.line.size()
	var live := _live(stats)
	var info: Dictionary = stats["slot_info"]
	var special := int(SwingBuild.grip_part(build.grip).get("ruby_slot", -1))
	var focus_seat := _focus_seat()
	for i in n:
		var c := nl_seat_at(i)
		var r := _slot_screen(i)
		buttons["slot:%d" % i] = r
		if i == special:
			for k in 3:
				root.draw_circle(c, NL_SOCKET + 4.0 - k, Color(RUBY_RED, 0.18 + 0.12 * k))
		root.draw_circle(c, NL_SOCKET + 1.0, Color8(10, 6, 6))
		root.draw_circle(c, NL_SOCKET, Color8(207, 150, 92))
		root.draw_arc(c, NL_SOCKET - 0.5, 0.0, TAU, 48, Color8(255, 222, 170, 150), 0.5)
		root.draw_circle(c, NL_SOCKET - 2.5, Color8(70, 38, 20))
		root.draw_circle(c, NL_SOCKET - 3.0, Color8(12, 8, 8))
		root.draw_circle(c + Vector2(0, -1.5), NL_SOCKET - 5.0, Color8(30, 16, 11, 160))
		root.draw_circle(c + Vector2(0, 1.0), NL_SOCKET - 6.0, Color8(12, 8, 8))
		var id: String = build.line[i]
		var shown := id != "" and not (dragging and drag_from == i)
		if shown:
			_nl_seat_icon(id, c, Color.WHITE if live[i] else Color(0.55, 0.6, 0.62, 0.8))
			if (info.get(i, {}) as Dictionary).get("dup", false):
				_red_x(c + Vector2(11, -11))
		if i == special:
			var gem := Art.texture(RUBY_MARK)
			if gem != null:
				root.draw_texture(gem, (c + Vector2(-3, -NL_SOCKET - 5.0)).round())
		if i == selected:
			root.draw_arc(c, NL_SOCKET + 3.0, 0.0, TAU, 64, Color(Plain.SEL, 0.92), 1.0)
		elif hover == "slot:%d" % i or (focus_seat == i and hover.begins_with("slot:")):
			root.draw_arc(c, NL_SOCKET + 3.0, 0.0, TAU, 64, Color(1, 1, 1, 0.45), 1.0)
		if shown:
			var b := seat_button(i, stats)
			var names: Array = SwingBuild.ABILITY_PROMPTS["pad" if _on_pad() else "kbm"]
			if b >= 0 and b < names.size():
				Plain.prompt_mid(root, str(names[b]), c + Vector2(14, 17))


## THE FORGE on a brass plate with the button that goes back; whose weapon it is when two share the forge.
func _nl_header() -> void:
	Crafted.piece(root, "plate", NL_TITLE)
	Crafted.ink(root, NL_TITLE.position + Vector2(24, 7), "THE FORGE", "bold", Crafted.PLATE_INK, HORIZONTAL_ALIGNMENT_CENTER, NL_TITLE.size.x - 32.0)
	Plain.prompt_mid(root, "pad_b" if _on_pad() else "esc", NL_TITLE.position + Vector2(18, 13))
	buttons["back"] = NL_TITLE
	if hover == "back":
		Crafted.cursor(root, NL_TITLE)
	if whose != "":
		Plain.text(root, Vector2(NL_TITLE.end.x + 8.0, 18), whose.to_upper(), "caps", Plain.CREAM)


## The presets on their plate: A, B and C on dark keys, the one in use in the pale gold frame, and NAME; its name under it.
func _nl_presets() -> void:
	Crafted.piece(root, "plate", NL_PRESETS)
	var y := NL_PRESETS.position.y
	Crafted.ink(root, Vector2(NL_PRESETS.position.x + 9.0, y + 5.0), "PRESET", "caps", Crafted.PLATE_INK)
	for i in build.preset_data.size():
		var r := Rect2(NL_PRESETS.position.x + 54.0 + i * 20, y + 3.0, 16, 16)
		var key := "preset:%d" % i
		buttons[key] = r
		var on: bool = i == build.preset
		Plain.box(root, r, 6, Color8(46, 28, 20), Color8(24, 14, 10))
		if on:
			Plain.cursor(root, r)
		var col := Plain.CREAM if on or hover == key else (Color8(200, 178, 140) if build.preset_data[i] != null else Color8(140, 118, 92))
		var letter := str(SwingBuild.PRESET_LETTERS[i])
		Plain.text(root, Vector2(r.get_center().x - Plain.width(letter) * 0.5, y + 5.0), letter, "text", col)
	var nr := Rect2(NL_PRESETS.position.x + 118.0, y + 2.0, 42, 18)
	buttons["rename"] = nr
	if hover == "rename":
		Crafted.cursor(root, nr.grow(-2.0))
	Crafted.ink(root, Vector2(nr.position.x, y + 5.0), "NAME", "caps", Crafted.PLATE_INK, HORIZONTAL_ALIGNMENT_CENTER, nr.size.x)
	var name := str(build.preset_names[build.preset])
	if renaming:
		var box := Rect2(NL_PRESETS.position.x + 20.0, y + 24.0, 142, 15)
		buttons["rename"] = box
		Plain.box(root, box, 6, Color(0.05, 0.03, 0.05, 0.95), Color(Plain.SEL, 0.8))
		Plain.text(root, box.position + Vector2(4, 2), rename_text + ("_" if fmod(t, 0.8) < 0.5 else ""), "text", Plain.CREAM)
	elif name != "":
		Plain.text(root, Vector2(NL_PRESETS.end.x - Plain.width(name, "small"), y + 23.0), name, "small", Plain.DIM)


## The tray: leather tabs over the tool roll, then the cards by kind in its pockets under their headings, five to a row;
## scrolled so the picked card shows when there are more than fit.
func _nl_tray() -> void:
	var names: Array = []
	for i in TABS.size():
		names.append(_tab_label(i).to_upper())
	var tab_rects: Array = Crafted.tabs(root, NL_LEFT + (8.0 if _on_pad() else 2.0), NL_ROLL.position.y + 4.0, names, tab, _on_pad())
	Crafted.piece(root, "roll", NL_ROLL)
	for i in tab_rects.size():
		buttons["tab:%d" % i] = tab_rects[i]
	var cards := _cards()
	card = clampi(card, 0, maxi(cards.size() - 1, 0))
	if cards.is_empty():
		Plain.text(root, Vector2(NL_LEFT, NL_TRAY_TOP + 4), "Nothing here yet.", "text", Crafted.ROLL)
		return
	var placed := nl_place_cards(cards)
	var rects: Array = placed[0]
	for h in placed[1]:
		var at: Vector2 = h[1]
		if at.y >= NL_TRAY_TOP - 1.0 and at.y + 8.0 <= NL_TRAY_FLOOR:
			Plain.text(root, at - Vector2(0, 2), str(h[0]), "caps", Crafted.ROLL)      # (clear of the cursor's frame)
	for i in cards.size():
		var r: Rect2 = rects[i]
		if r.size == Vector2.ZERO:
			continue
		var c: Dictionary = cards[i]
		buttons["card:%d" % i] = r
		Crafted.piece(root, "pocket", r)
		if c["locked"]:
			var lock := Art.texture("swing/ui/padlock.png")
			if lock != null:
				root.draw_texture(lock, (r.get_center() - lock.get_size() * 0.5).round())
		else:
			_nl_icon(str(c["id"]), r.get_center(), 52)
			if _on_sword(c["id"]):
				Plain.diamond(root, Vector2(r.end.x - 4, r.position.y + 4), 2.0, Plain.SEL)
		if i == card:
			Crafted.cursor(root, r)
		elif hover == "card:%d" % i:
			Plain.box(root, r.grow(1), 10, Color(0, 0, 0, 0), Color(Plain.SEL, 0.5))
	if tray_top > 0.0:
		Crafted.mark(root, "more_above", Vector2(NL_LEFT + NL_LEFT_W - 3.0, NL_TRAY_TOP + 1.0))
	if tray_top < _tray_most:
		Crafted.mark(root, "more_below", Vector2(NL_LEFT + NL_LEFT_W - 3.0, NL_TRAY_FLOOR - 8.0))


## Where each card goes ([rects, headings [[words, at]]]): a heading, then rows of five, for each kind of card.
func nl_place_cards(cards: Array) -> Array:
	var groups: Array = []      # [[heading, [card indices]]]
	match TABS[tab]:
		"sword":
			var rows: Array = PART_ROWS[build.weapon()]
			for ri in rows.size():
				groups.append([rows[ri][0], range(cards.size()).filter(func(k): return int(cards[k]["row"]) == ri)])
		"runes":
			for g in ["passive", "active"]:
				groups.append([g.capitalize(), range(cards.size()).filter(func(k): return cards[k]["group"] == g)])
		_:
			for g in [["thread", "Threads"], ["rare", "Rare"]]:
				groups.append([g[1], range(cards.size()).filter(func(k): return cards[k].get("group", "thread") == g[0])])
	var rects: Array = []
	rects.resize(cards.size())
	var heads: Array = []
	var y := NL_TRAY_TOP
	for g in groups:
		var ks: Array = g[1]
		if ks.is_empty():
			continue
		heads.append([g[0], Vector2(NL_LEFT, y)])
		y += NL_HEAD
		for n in ks.size():
			rects[ks[n]] = Rect2(NL_LEFT + (n % NL_PER_ROW) * NL_PITCH, y + (n / NL_PER_ROW) * NL_PITCH, NL_CARD, NL_CARD)
		y += ceilf(ks.size() / float(NL_PER_ROW)) * NL_PITCH - 1.0
	# More than fit: scrolled so the picked card shows.
	_tray_most = maxf(y - 3.0 - NL_TRAY_FLOOR, 0.0)
	if card != _tray_card and card >= 0 and card < rects.size() and rects[card] is Rect2:
		var cr: Rect2 = rects[card]
		if cr.position.y - NL_HEAD - tray_top < NL_TRAY_TOP:
			tray_top = cr.position.y - NL_HEAD - NL_TRAY_TOP
		if cr.end.y - tray_top > NL_TRAY_FLOOR:
			tray_top = cr.end.y - NL_TRAY_FLOOR
		_tray_card = card
	tray_top = clampf(tray_top, 0.0, _tray_most)
	for k in rects.size():
		if not rects[k] is Rect2:
			rects[k] = Rect2()
			continue
		var r: Rect2 = rects[k]
		r.position.y -= tray_top
		rects[k] = r if r.position.y >= NL_TRAY_TOP - 0.5 and r.end.y <= NL_TRAY_FLOOR + 0.5 else Rect2()
	for h in heads:
		h[1] = (h[1] as Vector2) - Vector2(0, tray_top)
	return [rects, heads]


## The letters and the line's step that let `said` be read whole in `high` dots on the left tag, the biggest that do, and
## the lines: ["text" or "small", step, lines]. (A line that starts with "~" is a faint one.)
static func nl_part_way(said: Array, room: float, high: float) -> Array:
	var out := []
	for way in [["text", 12.0], ["text", 11.0], ["small", 10.0], ["small", 9.0]]:
		var lines: Array = []
		for words in said:
			lines.append_array(Plain.lines(str(words), way[0], room))
		out = [way[0], way[1], lines]
		if float(way[1]) * float(lines.size()) <= high:
			break
	return out


## Under the tray, on its paper tag: the part (or rune) under the cursor in its rarity's colour, what it says, then the
## weapon's runes and threads in their colours; the buttons along the foot.
func _nl_part(stats: Dictionary) -> void:
	Crafted.piece(root, "tag", NL_TAG)
	Crafted.mark(root, "eyelet", NL_TAG.position + Vector2(floorf(NL_TAG.size.x * 0.5) - 7.0, 1))
	var x := NL_TAG.position.x + 8.0
	var y := NL_TAG.position.y + 15.0
	var room := NL_TAG.size.x - 16.0
	var notice := notice_lines()
	var id := _info_id()
	var name := ""
	var ink := Crafted.INK
	var said: Array = []
	if ruby_hover():
		name = RUBY_SEAT
		ink = NL_PAPER["ruby"]
		said = [RUBY_SEAT_TEXT]
	elif id != "":
		name = _name(id)
		ink = _nl_ink(id)
		said = [_desc(id)]
		if _is_rune(id):
			said.append("~Hold %s to preview" % ("LT" if _on_pad() else "Alt"))
	if not notice.is_empty():
		said = notice.map(func(l): return str(l[0]))
	if name != "":
		for l in Crafted.name_lines(name, "bold", room, 2):
			Crafted.ink(root, Vector2(x, y), str(l), "bold", ink, HORIZONTAL_ALIGNMENT_CENTER, room)
			y += 13.0
		y += 1.0
	var floor_y := NL_TAG.end.y - 4.0
	var way := nl_part_way(said, room, floor_y - y)
	for l in way[2]:
		var faint := str(l).begins_with("~")
		Crafted.ink(root, Vector2(x, y), str(l).trim_prefix("~"), way[0], Crafted.INK2 if faint else Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, room)
		y += float(way[1])
	# What is fitted, as many of its lines as the part's own words leave room for (two at most).
	var free := floori((floor_y - y - 1.0) / 12.0)
	var rows := _wrap_summary(summary(stats), room)
	if rows.size() > mini(free, 2):
		rows = _wrap_summary(summary(stats, false), room)
	rows = rows.slice(0, clampi(free, 0, 2))
	y = floor_y - 12.0 * float(maxi(rows.size(), 1))
	if free > 0 and (rows.is_empty() or rows.filter(func(row): return str(row[0]["kind"]) != "ruby").is_empty()):
		Crafted.ink(root, Vector2(x, y - (12.0 if not rows.is_empty() and free > 1 else 0.0)), SUMMARY_NONE, "text", Crafted.INK2, HORIZONTAL_ALIGNMENT_CENTER, room)
	for row in rows:
		var wide := 0.0
		for k in (row as Array).size():
			wide += Plain.width(str(row[k]["text"])) + (_text_width(SUMMARY_GAP) if k > 0 else 0.0)
		var rx := x + floorf((room - wide) * 0.5)
		for k in (row as Array).size():
			var piece: Dictionary = row[k]
			if k > 0:
				rx += _text_width(SUMMARY_GAP)
			var text := str(piece["text"])
			var pname := str(piece.get("name", ""))
			var kind := str(piece["kind"])
			var rest: Color = NL_PAPER["ruby"] if kind == "ruby" else NL_PAPER["thread"]
			if pname != "" and text.begins_with(pname):
				rx += Crafted.ink(root, Vector2(rx, y), pname, "text", NL_PAPER.get(kind, NL_PAPER["ruby"]))
				rx += Crafted.ink(root, Vector2(rx, y), text.substr(pname.length()), "text", rest)
			else:
				rx += Crafted.ink(root, Vector2(rx, y), text, "text", rest)
		y += 12.0
	var items: Array = []
	if _on_pad():
		items = [["pad_a", "fit"], ["pad_x", "empty"]]
		if sandbox:
			items.append(["pad_y", "try"])
		items.append(["pad_select", "preset"])
	else:
		items = [["mouse_left", "drag to fit"], ["mouse_right", "empty"]]
		if sandbox:
			items.append(["", "T: try"])
	Plain.prompts(root, Vector2(17, 334), items)


## A part's or a fitting's name colour on paper: its rarity's for a part, the rune's or the thread's for a fitting.
func _nl_ink(id: String) -> Color:
	if SwingBuild.FITTINGS.has(id):
		var f: Dictionary = SwingBuild.FITTINGS[id]
		if str(f["kind"]) == "band":
			return NL_PAPER["thread"]
		if str(f["kind"]) == "rune":
			return NL_PAPER["active"] if str(f.get("trigger", "")) == "active" else NL_PAPER["passive"]
		return Crafted.INK
	return Crafted.PAPER.get(SwingBuild.rarity(id), Crafted.INK)


## The ways the right tag can be set out, the roomiest first: the words' letters, how far apart their lines and the numbers'
## are, and whether the icon stands by the name. The first that shows EVERYTHING is used (version 166: until then the words
## stopped after four lines, so what a thread adds was cut off under most runes that had one).
const NL_WAYS := [
	{"kind": "text", "line": 12.0, "stat": 13.0, "icon": true}, {"kind": "text", "line": 11.0, "stat": 12.0, "icon": true},
	{"kind": "text", "line": 11.0, "stat": 11.0, "icon": false}, {"kind": "small", "line": 10.0, "stat": 11.0, "icon": false},
	{"kind": "small", "line": 9.0, "stat": 10.0, "icon": false}, {"kind": "small", "line": 8.0, "stat": 9.0, "icon": false},
]


## What the right tag says and where: {id, dim, title, lines: [[words, the thread's name they start with, indent], ...],
## way: the one of NL_WAYS, words_at, stats_at, tag, fits}.
func nl_right(stats: Dictionary) -> Dictionary:
	var out := _nl_words(stats)
	var rows := stat_rows(stats).size()
	for way in NL_WAYS:
		out["way"] = way
		out["lines"] = []
		for part in out["said"]:
			var indent := 0.0 if str(part[0]) == "" else THREAD_INDENT
			var wrapped := Plain.lines(str(part[0]) + str(part[1]), way["kind"], NL_RIGHT_W - indent)
			for n in wrapped.size():
				out["lines"].append([wrapped[n], str(part[0]) if n == 0 else "", indent])
		var named: bool = out["title"] != ""
		out["words_at"] = 80.0 if not named else (110.0 if way["icon"] else 93.0)
		var words_end: float = out["words_at"] + float(way["line"]) * float((out["lines"] as Array).size())
		out["stats_at"] = maxf(NL_STATS_TOP, words_end + 5.0)
		var end: float = out["stats_at"] + 13.0 + float(way["stat"]) * float(rows) + 6.0
		out["tag"] = Rect2(NL_DOES.position, Vector2(NL_DOES.size.x, clampf(end, NL_DOES.end.y, NL_DOES_END) - NL_DOES.position.y))
		out["fits"] = end <= NL_DOES_END
		if out["fits"]:
			break
	return out


## WHAT IT DOES, in words: the rune at the picked seat (or the one a thread there changes), its name, what it does and what
## each of its threads adds; what a fitting there that does nothing says why. `said`: [[the thread's name, words], ...].
func _nl_words(stats: Dictionary) -> Dictionary:
	var effects: Array = stats["effects"]
	var focus := _focus_effect(stats)
	var seat := _focus_seat()
	if focus >= 0 and focus < effects.size():
		var e: Dictionary = effects[focus]
		var said := [["", SwingBuild.base_sentence(e)]]
		for th in SwingBuild.thread_lines(e):
			said.append(["%s:" % th["name"], " %s." % th["text"]])
		return {"id": str(e["id"]), "dim": false, "title": does_title(e), "said": said}
	var id_there := str(build.line[seat]) if seat >= 0 and seat < build.line.size() else ""
	if id_there != "":
		var why := "%s %s" % [_name(id_there), str((stats["slot_info"] as Dictionary).get(seat, {}).get("why", "does nothing here."))]
		return {"id": id_there, "dim": true, "title": _name(id_there), "said": [["", why]]}
	return {"id": "", "dim": true, "title": "", "said": [["", "Nothing fitted yet. Pick a rune on the left, then a seat." if effects.is_empty() else DOES_HINT]]}


func _nl_does(set_out: Dictionary) -> void:
	Crafted.ink(root, Vector2(NL_RIGHT, 66), "WHAT IT DOES", "caps", Crafted.INK2)
	var way: Dictionary = set_out["way"]
	var id := str(set_out["id"])
	if id != "" and way["icon"]:
		Plain.draw_icon(root, id, Vector2(NL_RIGHT + 14.0, 93), 52, Color(1, 1, 1, 0.6) if set_out["dim"] else Color.WHITE)
		var title := Plain.lines(str(set_out["title"]), "bold", NL_RIGHT_W - 32.0)
		for n in title.size():
			Crafted.ink(root, Vector2(NL_RIGHT + 32.0, 86.0 - 6.0 * float(title.size() - 1) + 13.0 * float(n)), str(title[n]), "bold", _nl_ink(id))
	elif id != "":
		Crafted.ink(root, Vector2(NL_RIGHT, 77), str(set_out["title"]), "bold", _nl_ink(id))
	var y: float = set_out["words_at"]
	for l in set_out["lines"]:
		var x := NL_RIGHT + float(l[2])
		var words := str(l[0])
		if str(l[1]) != "" and words.begins_with(str(l[1])):
			x += Crafted.ink(root, Vector2(x, y), str(l[1]), way["kind"], NL_PAPER["thread"])
			words = words.trim_prefix(str(l[1]))
		Crafted.ink(root, Vector2(x, y), words, way["kind"], Crafted.INK2 if set_out["dim"] else Crafted.INK)
		y += float(way["line"])


const NL_STAT_NAMES := {"damage": "Damage", "speed": "Speed", "reach": "Reach", "range": "Range", "shoot_move": "Walk, shooting",
	"cast_move": "Walk, casting", "impact": "Impact", "size": "Blast", "mana": "Mana", "crit": "Crit", "crit_damage": "Crit hits",
	"slots": "Seats", "move": "Walk, swinging"}


## STATS: a row for each number, its name on the left and the number at the right (the change a pointed-at part would
## make before the number, green or red).
func _nl_stats(stats: Dictionary, set_out: Dictionary) -> void:
	var with_id := _compare_id()
	var now := stat_values(stats)
	var then := now if with_id == "" else stat_values(stats_with(with_id))
	var head := "STATS"
	if with_id != "":
		head = "THE SAME NUMBERS" if stat_changes(now, then).is_empty() else "WITH THIS PART"
	Crafted.ink(root, Vector2(NL_RIGHT, set_out["stats_at"]), head, "caps", Crafted.INK2)
	var y: float = set_out["stats_at"] + 13.0
	for row in stat_rows(stats):
		var key: String = row[0]
		var label: String = NL_STAT_NAMES.get(key, key)
		var text := stat_text(key, now[key])
		var value := text.substr(label.length() + 1) if text.begins_with(label) else text
		var d: float = float(then[key]) - float(now[key])
		if _stat_last.has(key) and _stat_last[key] != text:
			_stat_lit[key] = t
		_stat_last[key] = text
		var lit: bool = t - float(_stat_lit.get(key, -9.0)) < 1.2
		Crafted.ink(root, Vector2(NL_RIGHT, y), label, "text", Crafted.INK)
		var w := Plain.width(value)
		Crafted.ink(root, Vector2(NL_RIGHT + NL_RIGHT_W - w, y), value, "text", Crafted.TO_DO if lit else Crafted.INK)
		var change := delta_text(key, d)
		if change != "":
			Crafted.ink(root, Vector2(NL_RIGHT + NL_RIGHT_W - w - 4.0 - Plain.width(change), y), change, "text", Crafted.GOOD if d > 0.0 else Crafted.BAD)
		y += float(set_out["way"]["stat"])
