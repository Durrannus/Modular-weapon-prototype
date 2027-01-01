extends CanvasLayer
## The forge for the swing path. Drawn at the 640x360 base size, over the world dimmed.
## Middle: the weapon, upright inside ONE carved ring, with nothing fitted on it: since the forge spirit (Darren, 16
## and 17 November) the runes are the spirit's, who sits lit in the coals along the foot. On the ring: a seat for every
## socket the fitted parts give and never one more, side by side in the order they are read (the grip's first, then the
## head's); a thread's arrow runs along the ring to the rune it changes.
## Left: the title and the way out, the tabs, and the leather tool roll whose pockets hold the parts (or the runes, a
## passive and an active group, or the threads); under it the tag of the part under the cursor: its name and one plain
## sentence.
## Right: the three loadout presets (A, B and C: whole saved weapons, one click to switch), then the tag that says what
## the chosen rune does and the weapon's numbers. Pointing at a part you could fit shows what it would change beside
## each number. "THE PAGE" further down says how it is laid out (the plates it had until version 137 left with version
## 167).
## Free to swap. Pauses the game while open.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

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
const PLATE := Color("#19142a")
const WELL := Color("#0f0b18")

const TABS := ["sword", "runes", "threads"]
const NOTICE_W := 170.0      # a note (the parts a preset left off): how wide its lines are, and the most of them
const NOTICE_LINES := 4
const PREVIEW := Rect2(260, 91, 184, 150)   # the picture shown while Alt is held
const SWORD_BOTTOM := 326.0  # where the weapon ends, until it has been drawn once
var sword_bottom := SWORD_BOTTOM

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
	Sounds.play(self, "ui_wear", "anvil", -6.0, randf_range(0.95, 1.08))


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
		elif mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and NL_ROLL.has_point(root.get_local_mouse_position()):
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
	Sounds.play(self, "ui_put", "click", -14.0)


func _click(key: String) -> void:
	var p := key.split(":")
	match p[0]:
		"slot":
			selected = int(p[1])
		"tab":
			_set_tab(int(p[1]))
		"card":
			card = int(p[1])
			_tray_card = card      # (it was in view to be clicked: the tray stays where it is)
			_use_card(card)
		"use":
			_use_card(card)
		"test":
			_load_test(p[1])
		"preset":
			_use_preset(int(p[1]))
		"rename":
			renaming = true
			rename_text = str(build.preset_names[build.preset])
		"back":
			Sounds.play(self, "ui_back", "click", -14.0)
			close()
			return
		"try":
			_try()
			return
	Sounds.play(self, "ui_choose", "click", -14.0)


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
const TRAY_SCROLL := NL_PITCH    # one turn of the mouse wheel: a row of cards


func _scroll_tray(by: float) -> void:
	tray_top = clampf(tray_top + by, 0.0, _tray_most)
	# (Once the cards lie in their new places, the one under the mouse is the one pointed at.)
	root.draw.connect(func(): hover = _button_at(root.get_local_mouse_position()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	root.queue_redraw()


## Every part id, in tray order (the cave and the Highlands show the owned ones from this list). Since version 103 the
## anvil's tin, copper, bronze and ("wrought") iron parts come between the wooden and the arena's iron ones; since version 121 (the 9 December
## plan) the anvil makes each weapon's three middle types and one grip and one pommel-type part, and a found part,
## whose id says what was rolled (SwingBuild.BASES), comes after its row's own (`_found_owned`).
const ALL_BLADES := ["wooden_blade", "tin_sabre", "tin_blade", "tin_falchion", "copper_sabre", "copper_broadsword",
	"copper_falchion", "bronze_sabre", "bronze_broadsword", "bronze_falchion", "wrought_sabre", "wrought_broadsword", "wrought_falchion", "steel_sabre", "steel_broadsword", "steel_falchion", "iron_dagger", "iron_sabre",
	"iron_broadsword", "iron_rapier", "iron_falchion", "iron_greatsword", "faultline_blade"]
const ALL_GRIPS := ["wooden_grip", "tin_grip", "copper_grip", "bronze_grip", "iron_grip", "steel_grip", "wrapped_grip", "long_grip", "ringed_grip", "gilded_grip"]
const ALL_LIMBS := ["wooden_shortbow", "tin_shortbow", "tin_flatbow", "tin_warbow", "copper_shortbow", "copper_flatbow",
	"copper_warbow", "bronze_shortbow", "bronze_flatbow", "bronze_warbow", "wrought_shortbow", "wrought_flatbow", "wrought_warbow", "steel_shortbow", "steel_flatbow", "steel_warbow", "iron_shortbow", "iron_longbow", "iron_recurve",
	"cliffstone_limbs"]
const ALL_BOW_GRIPS := ["wooden_bow_grip", "tin_bow_grip", "copper_bow_grip", "bronze_bow_grip", "iron_bow_grip", "steel_bow_grip", "wrapped_bow_grip", "horn_bow_grip"]
const ALL_HEADS := ["wooden_maul", "tin_maul", "tin_warhammer", "tin_spiked", "copper_maul", "copper_warhammer",
	"copper_spiked", "bronze_maul", "bronze_warhammer", "bronze_spiked", "wrought_maul", "wrought_warhammer", "wrought_spiked", "steel_maul", "steel_warhammer", "steel_spiked", "iron_maul", "iron_warhammer", "iron_spiked",
	"iron_sledge", "cairn_head"]
const ALL_HAFTS := ["wooden_haft", "tin_haft", "copper_haft", "bronze_haft", "iron_haft", "steel_haft", "bound_haft", "studded_haft"]
## (The storm head is in the lab only since version 101: an old save that has it keeps it, but the forge never shows it.)
const ALL_STAFF_HEADS := ["wooden_apprentice", "tin_apprentice", "tin_fork", "tin_knot", "copper_apprentice", "copper_fork",
	"copper_knot", "bronze_apprentice", "bronze_fork", "bronze_knot", "wrought_apprentice", "wrought_fork", "wrought_knot", "steel_apprentice", "steel_fork", "steel_knot", "iron_apprentice", "iron_wand", "iron_rod", "iron_orb"]
const ALL_SHAFTS := ["wooden_shaft", "tin_shaft", "copper_shaft", "bronze_shaft", "iron_shaft", "steel_shaft", "carved_shaft", "twisted_shaft"]
const ALL_STRINGS := ["plain_string", "gut_string", "keen_string", "heavy_string", "light_string"]
const ALL_POMMELS := ["plain_pommel", "tin_knob", "copper_knob", "bronze_knob", "iron_knob", "steel_knob", "keen_pommel", "heavy_pommel", "light_pommel"]
const ALL_WEIGHTS := ["plain_weight", "tin_weight", "copper_weight", "bronze_weight", "iron_weight", "steel_weight", "keen_weight", "heavy_weight", "light_weight"]
const ALL_CAPS := ["plain_cap", "tin_cap", "copper_cap", "bronze_cap", "iron_cap", "steel_cap", "keen_cap", "heavy_cap", "light_cap"]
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
const ALL_ARROWS := ["wooden_arrows", "tin_arrows", "copper_arrows", "bronze_arrows", "iron_arrows", "steel_arrows", "iron_broadhead",
	"iron_bodkin", "iron_fletched", "iron_barbed"]
const ALL_CRYSTALS := ["sea_glass", "tin_crystal", "copper_crystal", "bronze_crystal", "iron_crystal", "steel_crystal", "iron_cluster", "iron_shard",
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
			sb.texture_margin_left = m[0]
			sb.texture_margin_top = m[1]
			sb.texture_margin_right = m[2]
			sb.texture_margin_bottom = m[3]
			_styles[name] = sb
	if _styles[name] == null:
		ci.draw_rect(r, PLATE)
		ci.draw_rect(r, FAINT, false, 1.0)
	else:
		ci.draw_style_box(_styles[name], r)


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
	_draw_forge_new()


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


## The empty ruby seat under the mouse (version 96): the info plate says what the seat is and what it does, as it does
## for a part. Claude's words.
const RUBY_SEAT := "Ruby seat"
const RUBY_SEAT_TEXT := "The Gilded Grip's ruby. What is set in this seat counts double: a rune happens one more time, a thread counts as two."

func ruby_hover() -> bool:
	var special := int(SwingBuild.grip_part(build.grip).get("ruby_slot", -1))
	return special >= 0 and hover == "slot:%d" % special and special < build.line.size() and str(build.line[special]) == ""


func _text_width(text: String) -> float:
	return Art.font(Art.TEXT).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x


## The summary's words.
const SUMMARY_NONE := "No runes fitted yet."
const SUMMARY_GAP := "   "        # between two runes on one row
const MARK_W := 9.0               # a rune's mark (6 px) and the gap after it


## How far the words start after a mark: the ruby's (version 96) is a pixel wider than a rune's.
static func mark_w(mark: String) -> float:
	return MARK_W + (1.0 if mark == "ruby" else 0.0)


## What the weapon does, a piece for every working rune in ring order (SwingBuild.summary()).
func summary(stats: Dictionary, with_threads := true) -> Array:
	return SwingBuild.summary(stats, with_threads)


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
		for l in _wrap(note, NOTICE_W).slice(0, NOTICE_LINES):
			out.append([l, INK])
		return out
	if _preset_hover() >= 0:
		return [["A preset is a saved %s." % build.weapon(), DIM], ["Click A, B or C to switch to it.", DIM], ["Click its name to rename it.", DIM]]
	return []


## The preset the mouse is on (its tab, or the name beside the tabs), or the one
## being named. -1 = none.
func _preset_hover() -> int:
	if renaming or hover == "rename":
		return build.preset
	if hover.begins_with("preset:"):
		return int(hover.split(":")[1])
	return -1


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


# --- The spirit's ring ---------------------------------------------------------

## A seat's place on the screen. (Still "slot" in the code: a seat is the socket
## a part gives, and `build.line` holds what is in each, grip first.)
func _slot_screen(i: int) -> Rect2:
	return Rect2(nl_seat_at(i) - Vector2(NL_SOCKET, NL_SOCKET), Vector2(NL_SOCKET, NL_SOCKET) * 2.0)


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


## THE RUBY SEAT (version 96; Darren, 1 December 2026: "when a slot in a weapon has a specail slot like ruby, make it
## glow and clear which slot does that"). The Gilded Grip's own ruby in its gold mount (art/swing/ui/mark_ruby.png, cut
## from the grip's forge picture by tools/forge_ring/bake.py) sits on the middle of the seat's top edge, and a soft
## glow of the ruby's red lies round the seat: RUBY_GLOW steps of a pixel, each fainter, following the seat's cut
## corners, still like everything else in the forge. Claude's: where the ruby sits, and the glow's steps and strength.
const RUBY_MARK := "swing/ui/mark_ruby.png"
const RUBY_RED := Color("#c83c34")      # the ruby's own mid red (the grip's pixels)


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

func does_lines(e: Dictionary, width: float) -> Array:
	var out: Array = []
	for l in _wrap(SwingBuild.base_sentence(e), width):
		out.append([l, "", 0.0])
	for th in SwingBuild.thread_lines(e):
		var name := "%s:" % th["name"]
		var wrapped := _wrap("%s %s." % [name, th["text"]], width - THREAD_INDENT)
		for i in wrapped.size():
			out.append([wrapped[i], name if i == 0 else "", THREAD_INDENT])
	return out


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


## The numbers a part would change: {name: "+8.3"}.
static func stat_changes(now: Dictionary, then: Dictionary) -> Dictionary:
	var out := {}
	for key in now:
		var d := delta_text(key, float(then[key]) - float(now[key]))
		if d != "":
			out[key] = d
	return out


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


## Where the weapon stands: its middle across the screen (the hammer's blow and the banner come here).
func centre_x() -> float:
	return NL_RING.x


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
	return {"id": "", "dim": true, "title": "", "said": [["", "Pick a rune on the left, then a seat." if effects.is_empty() else DOES_HINT]]}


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
