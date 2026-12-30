extends CanvasLayer
## On-screen info, drawn from the art in art/hud at the game's own 640x360.
## Each player gets a health bar and dodge pips in a top corner, their sword's
## active runes (with the button for each and how full it is) under those, and
## their swing path in the bottom corner. The test arena also shows kills, its
## switches (pause the enemies, invincible, the next weapon), the chain and the
## control hints.

var player = null          # player one
var players: Array = []
var kills := 0
var enemies_paused := false   # the arena's "Pause enemies" switch
var invincible := false       # the arena's "Invincible" switch
var mode := "arena"        # "arena" or "cave"
var panel: Control
var pause_button: Button
var invincible_button: Button
var swap_button: Button
var lab_button: Button
var has_lab := false          # the arena's lab is there (never online)
var spawning := true          # the arena: new enemies arrive by themselves (the lab's Spawn page switches it)
var show_weapon := false   # a small picture of the weapon beside each health bar (where weapons can be swapped)
var said := ""             # a line for everyone to read, for a few seconds (say())
var said_until := -9.0
var clock := 0.0
var trail: Array = []      # per player: the pale bar that trails behind lost health, 0..1
var under_bar := 0.0       # room kept right under every health bar for something drawn by somebody else (the Highlands' Memory bar)
var dim_rect: Control     # the new look's dimmer (version 135)
var bottom_fade := 1.0     # the new look: how much of the two bottom bars shows (tools.gd lowers it while a foe in a fight is under them)

## THE NEW LOOK (version 92). Darren, 1 December 2026, on the Art builder's mock-up
## (/mnt/project-files/art/hud-and-character-page-v2/): "I want a clean ability bar and equipment bar at the bottom
## next to each other", then "I like it add it in". The Highlands switch it on, and it is for ONE player ("for now we
## don't need same screen coop so leave that out"): with two, and in the arena and the cave, the HUD is as it was.
##   - Top left, one solid plate: the health bar, the Memory bar, the pips and the weapon mark where they were, the
##     number beside the bar ("62/100", the 62 bright), LEVEL with its badge (levels.gd) and the coins (loot.gd).
##   - Bottom centre, two plates of one height, side by side: the equipment bar (tools.gd draws it: the hotbar) and
##     the ability bar here, each fitted active rune as the forge's purple icon in a slot of 30 with its button under
##     it and its wait as a dark wedge that shrinks clockwise.
##   - The swing path's chain is not on the screen: its facts are on the inventory's Character page.
static var new_look := false
## A menu is open over the Highlands (the inventory, the Character page, a chest: version 135). The world is dimmed
## under the HUD (the dimmer, a layer of its own under it), the top left fades, the small map and the goal hide.
static var covered := false
var no_path := false       # the swing paths are not drawn now (the ship's crate is open over them)
static var belt_up := false        # (version 141) the inventory is open as a satchel: its belt is the equipment bar, so
                                   # the two bottom bars are not drawn, and the world is dimmed as the satchel kit says
const BELT_DIM := 150.0 / 255.0
static var belt_dark := 1.0         # how much of that dark there is (pack_screen.gd `_dark`: less while the land goes on)

signal pause_pressed
signal invincible_pressed
signal swap_pressed
signal lab_pressed

const Net := preload("res://scripts/net/net.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const MeterRow := preload("res://scripts/ui/meter_row.gd")
const PartnerPlates := preload("res://scripts/ui/partner_plates.gd")
const ShieldPiece := preload("res://scripts/ui/shield_piece.gd")
const Art := preload("res://scripts/art.gd")
const ForgeSpirit := preload("res://scripts/fx/forge_spirit.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const PLAYER_COLORS := Art.PLAYER_COLORS
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const TEAL := Color("#86d4a4")
const VIOLET := Color("#a878d0")
const EMBER := Color("#f06a40")
const GHOST := Color("#c8f0c4")   # Ghostwield's pale verdigris
const PLATE := Color("#19142a")
const SHADE := Color(0.098, 0.078, 0.165, 0.5)   # PLATE, half see-through
const SIZE := Vector2(640, 360)
const MARGIN := 10.0
const BAR := Vector2(92, 12)       # hp_frame.png
const FILL_AT := Vector2(6, 3)     # where the bar itself sits inside the frame
const FILL := Vector2(80, 6)
const CHIP_H := 14.0


func _ready() -> void:
	layer = 5
	panel = Control.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.draw.connect(_draw_hud)
	# The new look's dimmer: under every layer of the HUD, over the world (version 135).
	var dimmer := CanvasLayer.new()
	dimmer.layer = 4
	add_child(dimmer)
	dim_rect = Control.new()
	dim_rect.size = SIZE
	dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dimmer.add_child(dim_rect)
	dim_rect.draw.connect(func():
		if covered and fresh(players.size()) and mode == "highlands":
			Plain.dim(dim_rect, BELT_DIM * belt_dark if belt_up else Plain.WORLD_DIM.a))
	# The arena's two switches as buttons, top right (their keys do the same).
	pause_button = _switch(6.0)
	pause_button.pressed.connect(func(): pause_pressed.emit())
	invincible_button = _switch(27.0)
	invincible_button.pressed.connect(func(): invincible_pressed.emit())
	swap_button = _switch(48.0)
	swap_button.pressed.connect(func(): swap_pressed.emit())
	lab_button = _switch(69.0)
	lab_button.pressed.connect(func(): lab_pressed.emit())
	lab_button.text = "LAB: CHANGE NUMBERS (L)"


## Shows a line in the middle of the screen for a few seconds.
func say(text: String, seconds := 3.5) -> void:
	said = text
	said_until = clock + seconds


const SWITCH := Vector2(138, 18)

func _switch(y: float) -> Button:
	var b := Button.new()
	b.size = SWITCH
	b.position = Vector2(SIZE.x - MARGIN - SWITCH.x, y)
	b.focus_mode = Control.FOCUS_NONE
	var f := Art.font("Silkscreen-Regular")
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 8)
	var idle := Art.nine("swing/ui/button.png", 3)
	var hot := Art.nine("swing/ui/button_hot.png", 3)
	if idle != null and hot != null:
		b.add_theme_stylebox_override("normal", idle)
		b.add_theme_stylebox_override("hover", hot)
		b.add_theme_stylebox_override("pressed", hot)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", PLATE)
		b.add_theme_color_override("font_pressed_color", PLATE)
		b.add_theme_color_override("font_hover_pressed_color", PLATE)
	panel.add_child(b)
	return b


func _process(delta: float) -> void:
	pause_button.visible = mode == "arena" and players.size() <= 1
	pause_button.text = "RESUME ENEMIES (P)" if enemies_paused else "PAUSE ENEMIES (P)"
	invincible_button.visible = pause_button.visible
	invincible_button.text = "INVINCIBLE: ON (H)" if invincible else "INVINCIBLE: OFF (H)"
	swap_button.visible = pause_button.visible
	lab_button.visible = pause_button.visible and has_lab
	var order: Array = SwingBuild.WEAPON_ORDER
	var held_now := str(player.weapon.get("weapon", "sword")) if is_instance_valid(player) else "sword"
	swap_button.text = "SWAP TO %s (B)" % str(order[(order.find(held_now) + 1) % order.size()]).to_upper()
	clock += delta
	# Lost health lingers as a pale bar for a moment, then drains away.
	trail.resize(players.size())
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var frac := clampf(p.hp / p.max_hp, 0.0, 1.0)
		trail[i] = maxf(frac, (trail[i] if trail[i] != null else frac) - delta * 0.45)
	panel.queue_redraw()
	if dim_rect != null:
		dim_rect.queue_redraw()


func _holds(p, kind: String) -> bool:
	return is_instance_valid(p) and p.weapon.get("weapon", "sword") == kind


## The meter of the weapon in the hand, right under its holder's health (meter_row.gd).
func _draw_meter(p, at: Vector2, fade: float) -> void:
	if _holds(p, "staff"):
		_draw_mana(p, at)
	elif _holds(p, "bow"):
		MeterRow.draw_arrows(panel, p, at, fade)
	else:
		MeterRow.draw_built(panel, p, at, fade)


## A staff's mana: the frame, what is left, and a
## blink when a cast found too little.
const MANA_BLUE := Color("#50a8ff")

func _draw_mana(p, at: Vector2) -> void:
	var frac := clampf(p.mana / p.mana_cap(), 0.0, 1.0)
	var denied: bool = p.game_time - p.mana_denied < 0.22
	var frame := Art.texture("hud/mana_frame.png")
	var fill := Art.texture("hud/mana_fill.png")
	var inner: Array = Art.json("swing/staff/staff.json").get("hud", {}).get("mana_frame", {}).get("fill_at", [6, 2])
	var fill_at := at + Vector2(inner[0], inner[1])
	var fw := ceilf(FILL.x * frac)
	if frame != null and fill != null:
		panel.draw_texture(frame, at)
		var empty := Art.texture("hud/mana_empty.png")
		if denied and empty != null:
			panel.draw_texture(empty, fill_at)
		panel.draw_texture_rect_region(fill, Rect2(fill_at, Vector2(fw, fill.get_height())), Rect2(0, 0, fw, fill.get_height()))
		return
	panel.draw_rect(Rect2(fill_at - Vector2(1, 1), Vector2(FILL.x + 2, 5)), PLATE)
	if denied:
		panel.draw_rect(Rect2(fill_at, Vector2(FILL.x, 3)), Color(INK.r, INK.g, INK.b, 0.6))
	panel.draw_rect(Rect2(fill_at, Vector2(fw, 3)), MANA_BLUE)


func _head(text: String, pos: Vector2, col: Color, size := 8, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	panel.draw_string(Art.font("Silkscreen-Regular"), pos, text.to_upper(), align, width, size, col)


func _head_width(text: String) -> float:
	return ceilf(Art.font("Silkscreen-Regular").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)


## One cell of a row of chips. `look` is the chip image: "", "rune", "band", "empty" or "fired".
func _chip(text: String, x: float, y: float, w: float, look: String, col: Color, tint := Color.WHITE) -> void:
	var file := "hud/chip.png" if look == "" else "hud/chip_%s.png" % look
	if not Art.draw_nine(panel, file, Rect2(x, y, w, CHIP_H), 4, tint):
		panel.draw_rect(Rect2(x, y, w, CHIP_H), Color(PLATE.r, PLATE.g, PLATE.b, tint.a))
		panel.draw_rect(Rect2(x, y, w, CHIP_H), Color(col.r, col.g, col.b, tint.a), false, 1.0)
	if text != "":
		_head(text, Vector2(x + 5, y + 10), col)


func _draw_hud() -> void:
	if players.is_empty() and player != null:
		players = [player]
	if players.is_empty():
		return
	var on_hud := fresh(players.size()) and mode == "highlands"
	for q in players:
		if is_instance_valid(q):
			q.quiver_on_hud = true        # (the bow's count is drawn here, with every weapon's meter: 23 December)
			if is_instance_valid(q.spirit):
				q.spirit.on_hud = on_hud  # (and the forge spirit, beside it)
	if on_hud:
		var mine: int = mini(lead(), players.size() - 1)
		if is_instance_valid(players[mine]):
			_draw_fresh(players[mine])
		return
	var many := players.size() > 1

	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var right := i % 2 == 1
		var lead := 26.0 if many else 0.0     # room for the pennant and "P1"
		var x := SIZE.x - MARGIN - lead - BAR.x if right else MARGIN
		var y := 7.0
		var who: Color = PLAYER_COLORS[i % PLAYER_COLORS.size()]
		var side := "a" if i % 2 == 0 else "b"
		# The weapon's meter goes between the health bar and the row under it,
		# which moves down to make room.
		var meter_drop := MeterRow.room(p)
		var under := under_bar
		var drop := under + meter_drop
		# A soft dark backing, so the words and pips read over bright floor.
		panel.draw_rect(Rect2(x - 4, y - 3, lead + BAR.x + 8, 29 + drop), Art.shade(SHADE))
		if many:
			var tag := Art.texture("hud/tag_%s.png" % side)
			if tag != null:
				panel.draw_texture(tag, Vector2(x, y))
			else:
				panel.draw_rect(Rect2(x, y, 4, 12), who)
			_head("P%d" % (i + 1), Vector2(x + 9, y + 10), who)
			# Online each player has their own screen: say which bar is theirs.
			if Net.online() and i == Net.me():
				_head("YOU", Vector2(x, y + 22), who)
		var bar := Vector2(x + lead, y)
		# Health: the frame, the pale trail of what was just lost, then what's left.
		var frac := clampf(p.hp / p.max_hp, 0.0, 1.0)
		var frame := Art.texture("hud/hp_frame.png")
		if frame != null:
			panel.draw_texture(frame, bar)
		else:
			panel.draw_rect(Rect2(bar, BAR), Color(0, 0, 0, 0.6))
		var was: float = trail[i] if i < trail.size() and trail[i] != null else frac
		var lost := Art.texture("hud/hp_lost.png")
		if lost != null and was > frac:
			var lw := roundf(FILL.x * was)
			panel.draw_texture_rect_region(lost, Rect2(bar + FILL_AT, Vector2(lw, FILL.y)), Rect2(0, 0, lw, FILL.y))
		var fill := Art.texture("hud/hp_fill_%s.png" % side)
		var fw := ceilf(FILL.x * frac)
		if fill != null:
			panel.draw_texture_rect_region(fill, Rect2(bar + FILL_AT, Vector2(fw, FILL.y)), Rect2(0, 0, fw, FILL.y))
		else:
			panel.draw_rect(Rect2(bar + FILL_AT, Vector2(fw, FILL.y)), who)
		_old_shield(p, bar, fw, y + 13.0 + drop)
		if meter_drop > 0.0:
			_draw_meter(p, bar + Vector2(0, 11), 1.0)
		_head("%d" % roundi(p.hp), Vector2(bar.x + 40, y + 22 + drop), FAINT, 8, 50, HORIZONTAL_ALIGNMENT_RIGHT)
		# Dodge charges, or the bad news.
		if p.is_down:
			_head("Knocked out", Vector2(bar.x + 2, y + 22 + drop), EMBER)
		else:
			var full_pip := Art.texture("hud/pip_full.png")
			var empty_pip := Art.texture("hud/pip_empty.png")
			for d in maxi(p.dodge_most(), p.dodge_charges):
				var at := Vector2(bar.x + 2 + d * 10, y + 15 + drop)
				var have: bool = d < p.dodge_charges
				if full_pip == null or empty_pip == null:
					panel.draw_circle(at + Vector2(4, 4), 3.0, TEAL if have else FAINT)
					continue
				panel.draw_texture(full_pip if have else empty_pip, at)
				# The next charge fills in as it comes back.
				if d == p.dodge_charges and p.dodge_charges < p.dodge_most():
					var back: float = clampf(p.dodge_refill / p.DODGE_REFILL, 0.0, 1.0)
					# (From its foot up: at eight seconds a slow brightening could not be read.)
					var high := roundf(full_pip.get_height() * back)
					panel.draw_texture_rect_region(full_pip, Rect2(at + Vector2(0, full_pip.get_height() - high), Vector2(full_pip.get_width(), high)),
						Rect2(0, full_pip.get_height() - high, full_pip.get_width(), high), Color(1, 1, 1, 0.75))
		# Which weapon is in their hand, where they can swap (between the dodge pips and the number).
		if show_weapon and not p.is_down:
			var held := str(p.weapon.get("weapon", "sword"))
			var glyph := Art.texture("hud/weapon_%s.png" % held)
			if glyph != null:
				panel.draw_texture(glyph, Vector2(bar.x + 44, y + 13 + drop))
			else:
				# (Until its glyph is drawn: the weapon's first letter.)
				_head(held.left(1), Vector2(bar.x + 46, y + 22 + drop), DIM)
		_draw_abilities(p, right, x, y + 30.0 + drop, lead + BAR.x)
		if not no_path:
			_draw_path(p, i, right)

	if mode == "arena":
		# (Below player one's active runes, when their sword has any.)
		var down := 26.0 if not players[0].weapon.get("abilities", []).is_empty() else 0.0
		down += MeterRow.room(players[0])
		_head("Kills %d" % kills, Vector2(MARGIN, 46 + down), INK)
		for line in arena_lines():
			down += 12.0
			_head(line[0], Vector2(MARGIN, 46 + down), line[1])
		if players[mini(Net.me(), players.size() - 1)].knocked_out_timer > 0.0:
			_head("Knocked out! Back to the start.", Vector2(0, 84), EMBER, 16, SIZE.x, HORIZONTAL_ALIGNMENT_CENTER)
		if clock < said_until:
			var w := _head_width(said) + 12.0
			panel.draw_rect(Rect2((SIZE.x - w) * 0.5, 104, w, 14), SHADE)
			_head(said, Vector2(0, 114), AMBER, 8, SIZE.x, HORIZONTAL_ALIGNMENT_CENTER)
		if not many:
			_draw_chain(player)
			var hint := "Tab / Y: forge    %sClick / X: attack    Space / A: dodge" % ("L: lab    " if has_lab else "")
			panel.draw_string(Art.font(Art.TEXT), Vector2(0, SIZE.y - 16), hint, HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - MARGIN, Art.TEXT_SIZE, DIM)


## The arena's switches in words, under the kills, as [words, colour]. Two players
## have no room for the buttons, so these lines are how they see the switches.
func arena_lines() -> Array:
	var out: Array = []
	if invincible:
		out.append(["Invincible: you can't be hurt (H / Select)", TEAL])
	elif players.size() > 1:
		out.append(["Invincible is off (H / Select)", FAINT])
	if enemies_paused:
		out.append(["Enemies paused (P / Start)", AMBER])
	if not spawning:
		out.append(["No new enemies arrive (Lab > Spawn)", FAINT])
	if players.size() > 1:
		out.append(["Next weapon: B / right stick click", FAINT])
		if has_lab:
			out.append(["Lab: L / left stick click", FAINT])
	return out


## The sword's active runes, under the health bar: a slot for each with the rune's
## glyph, and beside it the button that uses it. The slot fills from the bottom as
## the rune recharges and gets an ember edge when it can be used. A press that
## came too early shakes the slot.
const SLOT := 20.0

func _draw_abilities(p, right: bool, x: float, y: float, block_w: float) -> void:
	var list: Array = p.weapon.get("abilities", [])
	if list.is_empty() or p.is_down:
		return
	var prompts: Array = SwingBuild.ABILITY_PROMPTS["pad" if p.input.on_pad() else "kbm"]
	var names: Array = SwingBuild.ABILITY_KEYS["pad" if p.input.on_pad() else "kbm"]
	# Measure, so the right-hand player's row ends under the end of their bar.
	var widths: Array = []
	var total := 0.0
	for b in list.size():
		var key := Art.texture("cave/ui/prompt_%s.png" % prompts[b])
		var w := SLOT + 2.0 + (float(key.get_width()) if key != null else _head_width(names[b]))
		widths.append(w)
		total += w + (6.0 if b < list.size() - 1 else 0.0)
	var at := x + block_w - total if right else x
	panel.draw_rect(Rect2(at - 4, y - 2, total + 8, SLOT + 4), Art.shade(SHADE))
	var cool := Art.texture("hud/ability_cool.png")
	for b in list.size():
		var a: Dictionary = list[b]
		var charge := clampf(float(p.ability_charge[b]), 0.0, 1.0)
		# (Ready: completely recharged, and with the mana for it. A hold rune that
		# is going stays lit while it runs down.)
		var ready: bool = p.ability_ready(b) or p.hold_button == b
		var going: bool = p.hold_button == b or p.snipe_button == b or p.game_time - float(p.ability_used[b]) < 0.12
		var since_no: float = p.game_time - float(p.ability_denied[b])
		var sx := at + (roundf(sin(since_no * 70.0) * 1.5) if since_no < 0.2 else 0.0)
		var frame := Art.texture("hud/ability_ready.png" if ready else "hud/ability_slot.png")
		if frame != null:
			panel.draw_texture(frame, Vector2(sx, y))
		else:
			panel.draw_rect(Rect2(sx, y, SLOT, SLOT), PLATE)
			panel.draw_rect(Rect2(sx + 0.5, y + 0.5, SLOT - 1, SLOT - 1), EMBER if ready else FAINT, false, 1.0)
		var glyph := Art.texture("hud/glyph_%s.png" % a["id"])
		# Ghostwield: while its ghost is out the glyph stays lit, and a bar runs down under it.
		var ghost_out: bool = a["id"] == "ghostwield" and p.ghost_button == b and p.ghost_left > 0.0
		# Bulwark the same, while its shield is up.
		var shield_out: bool = a["id"] == "bulwark" and p.bulwark_left > 0.0
		var out_col: Color = SwingBuild.FITTINGS["bulwark"]["color"] if shield_out else GHOST
		var out_left := clampf(float(p.bulwark_left) / maxf(float(p.bulwark_total), 0.1), 0.0, 1.0) if shield_out else 0.0
		if ghost_out:
			out_left = clampf(float(p.ghost_left) / maxf(float(p.ghost_total), 0.1), 0.0, 1.0)
		# Spectre the same, while the ghost you called is out (with you or a teammate).
		var spectre_left: float = p.spectre_out() if a["id"] == "spectre" else 0.0
		if spectre_left > 0.0:
			out_left = spectre_left
		ghost_out = ghost_out or shield_out or spectre_left > 0.0
		var dim := Color.WHITE if ready or ghost_out else Color(0.55, 0.55, 0.6)
		if glyph != null:
			panel.draw_texture(glyph, Vector2(sx + 4, y + 4), dim)
		else:
			_head(str(a["id"]).substr(0, 1), Vector2(sx + 7, y + 14), AMBER if ready else FAINT)
		if ghost_out:
			panel.draw_rect(Rect2(sx + 1, y + 1, SLOT - 2, SLOT - 2), Color(out_col.r, out_col.g, out_col.b, 0.9), false, 1.0)
			panel.draw_rect(Rect2(sx + 2, y + SLOT - 5, 16, 3), Color(0.06, 0.05, 0.1, 0.85))
			panel.draw_rect(Rect2(sx + 2, y + SLOT - 5, ceilf(16.0 * out_left), 3), out_col)
		elif charge < 1.0:
			# The art's eight frames: 0 just used, 7 nearly back.
			if cool != null:
				var f := clampi(int(charge * 8.0), 0, 7)
				panel.draw_texture_rect_region(cool, Rect2(sx + 2, y + 2, 16, 16), Rect2(f * 16.0, 0, 16, 16))
			else:
				panel.draw_rect(Rect2(sx + 2, y + 2, 16, 16.0 * (1.0 - charge)), Color(PLATE.r, PLATE.g, PLATE.b, 0.75))
		if going:
			panel.draw_rect(Rect2(sx + 2, y + 2, 16, 16), Color(1.0, 0.94, 0.7, 0.35))
		# Every Hit: a landed swing just took time off this one. A green blink, the bands' colour.
		var since_back: float = p.game_time - float(p.ability_refunded[b])
		if since_back < 0.14:
			panel.draw_rect(Rect2(sx + 2, y + 2, 16, 16), Color(0.53, 0.83, 0.64, 0.5 * (1.0 - since_back / 0.14)))
		var key := Art.texture("cave/ui/prompt_%s.png" % prompts[b])
		if key != null:
			panel.draw_texture(key, Vector2(at + SLOT + 2, y + 2), Color.WHITE if ready else Color(0.7, 0.7, 0.7))
		else:
			_head(names[b], Vector2(at + SLOT + 2, y + 13), INK if ready else FAINT)
		at += float(widths[b]) + 6.0


## The blade's chain above the swing path; the last hit is the finisher. (Arena, one player.)
func _draw_chain(p) -> void:
	var steps: Array = p.weapon.get("steps", [])
	var x := MARGIN
	var y := SIZE.y - 62.0
	_head("Chain", Vector2(x, y - 5), DIM)
	for i in steps.size():
		var label: String = steps[i].get("name", steps[i]["move"])
		if i == steps.size() - 1:
			label += " (finisher)"
		var w := _head_width(label) + 10.0
		var active: bool = p.current_step == i
		var next: bool = p.current_step < 0 and p.step_index == i and p.step_index > 0
		if active:
			_chip(label, x, y, w, "fired", PLATE)
		elif next:
			_chip(label, x, y, w, "", INK)
		else:
			_chip(label, x, y, w, "empty", DIM)
		x += w + 4.0


## The swing path, bottom of the grip to the tip; slots light up when they fire.
func _draw_path(p, i: int, right: bool) -> void:
	var line: Array = p.weapon.get("line", [])
	if line.is_empty() or not p.weapon.has("blade"):
		return
	var info: Dictionary = p.weapon.get("slot_info", {})
	# Measure first, so the right-hand player's line can end at the screen edge.
	var cells: Array = []
	var total := 0.0
	for s in line.size():
		var id: String = line[s]
		var label := "empty" if id == "" else str(SwingBuild.FITTINGS[id]["name"])
		var w := _head_width(label) + 10.0
		cells.append([label, w])
		total += w + (10.0 if s < line.size() - 1 else 0.0)
	var x := SIZE.x - MARGIN - total if right else MARGIN
	var y := SIZE.y - 28.0   # room below for the version number
	var title := "Swing path"
	if players.size() > 1:
		title = "P%d swing path" % (i + 1)
	var title_x := x
	if right:
		title_x = minf(x, SIZE.x - MARGIN - _head_width(title))
	panel.draw_rect(Rect2(title_x - 4, y - 14, _head_width(title) + 8, 12), Art.shade(SHADE))
	if Art.solid_backings:
		panel.draw_rect(Rect2(x - 2, y - 2, total + 4, CHIP_H + 4), PLATE)     # (the arrows between the chips too)
	_head(title, Vector2(title_x, y - 5), DIM)
	for s in line.size():
		var id: String = line[s]
		var label: String = cells[s][0]
		var w: float = cells[s][1]
		var look := "empty"
		var col := FAINT
		if id != "" and not info.get(s, {}).has("unused"):
			var kind: String = SwingBuild.FITTINGS[id]["kind"]
			look = "rune" if kind == "rune" else ("band" if kind == "band" else "")
			col = AMBER if kind == "rune" else (TEAL if kind == "band" else VIOLET)
		_chip(label, x, y, w, look, col)
		# It flashes ember, with dark words, as it fires.
		var since: float = p.game_time - float(p.slot_flash.get(s, -99.0))
		var glow := clampf(1.0 - since / 0.45, 0.0, 1.0)
		if glow > 0.0 and id != "":
			_chip("", x, y, w, "fired", PLATE, Color(1, 1, 1, glow))
			_head(label, Vector2(x + 5, y + 10), Color(PLATE.r, PLATE.g, PLATE.b, glow))
		x += w
		if s < line.size() - 1:
			_head(">", Vector2(x + 3, y + 10), FAINT)
			x += 10.0


# --- The new look (version 92) ----------------------------------------------------------------

const WELL := Color("#0f0b18")
const BAR_H := 48.0                # both bottom plates
const BARS_END := 340.0            # where they end (clear of the version label)
const EQ_W := 182.0                # the equipment bar's plate: eight slots of 20, 2 apart, 4 at each end
const EQ_SLOT := 20.0
const BARS_GAP := 6.0
const AB_SLOT := 30.0              # an ability's slot (its icon is the forge's, 26 by 26)
const AB_STEP := 35.0
const PLATE_W := 148.0             # the health plate
const PIP_R := 4.2                 # the dodge's pip: how big, how long it stays whole once the dodge is back, how
const PIP_STAY := 0.7              # long it then fades, and how long its edge is lit when there is none to use
const PIP_FADE := 0.4
const PIP_NONE := 0.3
const NUMBER_X := 96.0             # from the health bar's left end to the number, LEVEL and the coins


## Is the new look on, with this many players? It is the look for one player to a screen: alone, or online, where each
## computer's screen is its own player's (the others are named on small plates: partner_plates.gd).
static func fresh(n_players: int) -> bool:
	return new_look and (n_players == 1 or Net.online())


## The player this screen belongs to in the new look: the only one, or online this computer's own.
static func lead() -> int:
	return Net.me()


## How many active runes this player's weapon has now (none while they are down, or their hands are empty).
static func actives(p) -> int:
	if not is_instance_valid(p) or p.is_down:
		return 0
	return (p.weapon.get("abilities", []) as Array).size()


static func ability_w(n: int) -> float:
	return float(n) * AB_SLOT + float(n - 1) * (AB_STEP - AB_SLOT) + 8.0 if n > 0 else 0.0


## Where the pair of bars starts, so that it sits in the middle of the screen (the equipment bar alone when no
## active rune is fitted).
static func bars_x(n: int) -> float:
	var total := EQ_W + (BARS_GAP + ability_w(n) if n > 0 else 0.0)
	return SIZE.x * 0.5 - floorf(total * 0.5)


static func equip_plate(n: int) -> Rect2:
	return Rect2(bars_x(n), BARS_END - BAR_H, EQ_W, BAR_H)


## Slot k (0 to 7) of the equipment bar.
static func equip_slot(n: int, k: int) -> Rect2:
	return Rect2(bars_x(n) + 4.0 + float(k) * (EQ_SLOT + 2.0), BARS_END - BAR_H + 9.0, EQ_SLOT, EQ_SLOT)


static func ability_plate(n: int) -> Rect2:
	return Rect2(bars_x(n) + EQ_W + BARS_GAP, BARS_END - BAR_H, ability_w(n), BAR_H)


## Ability k's slot on the ability bar.
static func ability_slot(n: int, k: int) -> Rect2:
	return Rect2(ability_plate(n).position + Vector2(4.0 + float(k) * AB_STEP, 4.0), Vector2(AB_SLOT, AB_SLOT))


## How far the row under the bars (pips, coins) is moved down for this player beyond the Memory bar: the weapon's meter
## (meter_row.gd), and whatever `more` the Highlands' levels ask for (a Warden's Payback meter).
static func row_drop(p, more := 0.0) -> float:
	if not is_instance_valid(p) or p.is_down:
		return more
	return MeterRow.room(p) + more


## The dark that fades out of the top left corner in the new look: how far it goes before it starts to fade, how dark.
const CORNER_W := 126.0
const SHIELD_ROOM := 44.0          # (a shield's piece, its mark and its number make the row longer)
const CORNER_DARK := 0.62


## The health plate, top left.
func health_plate(p) -> Rect2:
	return Rect2(MARGIN - 5.0, 3.0, PLATE_W, 34.0 + under_bar + row_drop(p))


## A button's picture without the empty edge of its canvas: [texture, the part of it that is drawn], or [].
static var _used := {}

static func prompt_piece(name: String) -> Array:
	var tex := Art.texture("cave/ui/prompt_%s.png" % name)
	if tex == null:
		return []
	if not _used.has(name):
		_used[name] = Rect2(tex.get_image().get_used_rect())
	return [tex, _used[name]]


## Draws a button's picture with the middle of its foot at `foot` (so buttons of any size stand on one line).
## How wide it was.
static func draw_prompt(ci: CanvasItem, name: String, foot: Vector2, tint := Color.WHITE) -> float:
	var got := prompt_piece(name)
	if got.is_empty():
		return 0.0
	var box: Rect2 = got[1]
	ci.draw_texture_rect_region(got[0], Rect2(Vector2(foot.x - floorf(box.size.x * 0.5), foot.y - box.size.y), box.size), box, tint)
	return box.size.x


## How strongly the top left is drawn (health, the level, the coins): whole, faded under an open menu (version 135),
## or not at all under the open satchel (version 141: its tabs stand there, as the kit's picture; the game is paused).
static func top_fade() -> float:
	if belt_up:
		return 0.0
	return Plain.HUD_FADE if covered else 1.0


func _fa(c: Color) -> Color:
	return Color(c.r, c.g, c.b, c.a * bottom_fade)


func _draw_fresh(p) -> void:
	# THE NO-PLATES LOOK (version 135, Darren's "Build it"; the build kit's screens/hud.png): no plate behind the top
	# left, a rounded health bar with its number, the weapon's meter under it, the dodges under the number (the level
	# and the coins on the row under the meter: levels.gd, loot.gd); while a menu is open the
	# world is dimmed (the dimmer, a layer under this one) and this top left fades to Plain.HUD_FADE.
	# (Version 141: under the open satchel none of it is drawn. Its tabs stand in this corner, as the kit's picture, and
	# the game is paused meanwhile.)
	if belt_up:
		return
	var fade := top_fade()
	var x := MARGIN
	var y := 8.0
	var meter := row_drop(p) > 0.0
	# A soft dark fade out of the corner, so that the numbers read on snow (as the goal's words have one behind them).
	var plate := health_plate(p)
	var ward := warded(p)
	Plain.shade(panel, Rect2(-40.0, -40.0, 40.0 + CORNER_W + (SHIELD_ROOM if ward > 0.0 else 0.0), 40.0 + plate.end.y - 6.0), CORNER_DARK * fade, 20)
	# Health: the dark track, the pale trail of what was just lost, then what is left in the red ramp.
	var track := Rect2(x, y, 90.0, 8.0)
	var frac := clampf(p.hp / p.max_hp, 0.0, 1.0)
	var was: float = trail[lead()] if trail.size() > lead() and trail[lead()] != null else frac
	var over := _health_bar(track, frac, was, fade, ward)
	if meter:
		_draw_meter(p, Vector2(x, 18.0), fade)
	# The number, beside the bar: what is left, then what a full bar is.
	var left := "%d" % ceili(p.hp)
	var nx := x + NUMBER_X + over
	nx += Plain.text(panel, Vector2(nx, y - 3.0), left, "text", Color(Plain.CREAM, fade))
	nx += Plain.text(panel, Vector2(nx, y - 3.0), "/%d" % roundi(p.max_hp), "text", Color(Plain.DIM, fade))
	ShieldPiece.mark(panel, Vector2(nx + 6.0, y - 2.0), ward * p.max_hp, fade)
	# Dodge charges, or the bad news: under the number (since version 135, after the Overseer's look: the level and
	# the coins have the row under the meter, as the kit; a lone pip there read as a stray dot). A single dodge shows
	# its pip only while it comes back, as a stamina wheel does; more than one show all the time. Since version 155 a
	# dodge takes 8 seconds: the pip is bigger and fills round like a clock, stays whole a moment once it is back
	# (PIP_STAY, then fades), and its edge lights when the button is pressed with none left.
	var under := Vector2(x + NUMBER_X, y + 10.0)
	if p.is_down:
		Plain.text(panel, under, "Knocked out", "text", Color(EMBER, fade))
	elif p.dodge_most() > 1 or p.dodge_charges < p.dodge_most() or p.game_time - p.dodge_back_at < PIP_STAY + PIP_FADE:
		var shown := fade
		if p.dodge_most() <= 1 and p.dodge_charges >= p.dodge_most():
			shown = fade * clampf(1.0 - (p.game_time - p.dodge_back_at - PIP_STAY) / PIP_FADE, 0.0, 1.0)
		var none: float = clampf(1.0 - (p.game_time - p.dodge_none_at) / PIP_NONE, 0.0, 1.0)
		for d in maxi(p.dodge_most(), p.dodge_charges):
			var at := under + Vector2(5.0 + d * 12.0, 6.0)
			var have: bool = d < p.dodge_charges
			panel.draw_circle(at, PIP_R + 1.0, Color(0, 0, 0, 0.55 * shown), true, -1.0, true)
			panel.draw_circle(at, PIP_R, Color(Plain.CREAM, shown) if have else Color(0.30, 0.28, 0.26, 0.9 * shown), true, -1.0, true)
			if not have and d == p.dodge_charges:
				var pie := wait_pie(at, PIP_R, p.dodge_refill / p.DODGE_REFILL)
				if pie.size() >= 3:
					panel.draw_colored_polygon(pie, Color(Plain.CREAM, 0.85 * shown))
				if none > 0.0:
					panel.draw_arc(at, PIP_R + 1.0, 0.0, TAU, 24, Color(Plain.CREAM, none * shown), 1.0, true)
	_draw_ability_bar(p)
	_draw_spirit(p)
	if Net.online():
		var seen: Rect2 = p.rig.view_rect() if p.rig != null and is_instance_valid(p.rig) else Rect2()
		PartnerPlates.draw(panel, players, lead(), Vector2(x + 1.0, plate.end.y + 7.0), seen, fade)


## How much a banked Spark's shield holds for this player, as a share of their health (Banked Warmth).
static func warded(p) -> float:
	return p.roles.shield_share(p) if p.get("roles") != null else 0.0


## The two players' bars, whose frame is at `bar`: the shield's piece past the end of the health (`fw` dots of it), its
## mark and number in the row under it, after the dodges.
func _old_shield(p, bar: Vector2, fw: float, row: float) -> void:
	var ward := warded(p)
	ShieldPiece.draw(panel, Rect2(bar + FILL_AT, FILL), fw, ward)
	if not p.is_down:
		ShieldPiece.mark(panel, Vector2(bar.x + 6.0 + 10.0 * float(maxi(p.dodge_most(), p.dodge_charges)), row), ward * p.max_hp)


## The new look's health bar in `r`: a dark rounded track, the trail of what was just lost, and what is left in the red
## ramp (a light band along its top), with a faint pale edge. A shield's silver goes on from the end of it (shield_piece.gd).
## How far that goes past the bar.
func _health_bar(r: Rect2, frac: float, was: float, fade: float, ward := 0.0) -> float:
	Plain.box(panel, r, 8, Color(0, 0, 0, 140.0 / 255.0 * fade))
	if was > frac:
		Plain.box(panel, Rect2(r.position, Vector2(maxf(roundf(r.size.x * was), 4.0), r.size.y)), 8, Color(0.93, 0.85, 0.78, 0.45 * fade))
	if frac > 0.0:
		var w := maxf(roundf(r.size.x * frac), 4.0)
		var ramp: Array = Plain.HEALTH
		Plain.box(panel, Rect2(r.position, Vector2(w, r.size.y)), 8, Color(ramp[2], 235.0 / 255.0 * fade))
		Plain.box(panel, Rect2(r.position + Vector2(1.0, 1.0), Vector2(maxf(w - 2.0, 1.0), 2.0)), 3, Color(ramp[3], 0.9 * fade))
		Plain.box(panel, Rect2(r.position + Vector2(0.5, r.size.y - 2.0), Vector2(maxf(w - 1.0, 1.0), 1.5)), 2, Color(ramp[1], 0.9 * fade))
	Plain.box(panel, r, 8, Color(0, 0, 0, 0), Color(1.0, 0.96, 0.86, 60.0 / 255.0 * fade))
	return ShieldPiece.draw(panel, r, maxf(roundf(r.size.x * frac), 4.0), ward, fade)


## A bow's count of arrows left, just above the ability bar (Darren, 11 December: "take the ammo counter and put it
## just above the ability bar"); above the equipment bar's right end when no active rune is fitted. While the bow
## reloads, the bar filling in its place.
const QUIVER_W := 34.0
const QUIVER_H := 15.0

static func quiver_plate(n: int) -> Rect2:
	var under := ability_plate(n) if n > 0 else equip_plate(0)
	var x := under.position.x + floorf((under.size.x - QUIVER_W) * 0.5) if n > 0 else under.end.x - QUIVER_W
	return Rect2(x, under.position.y - QUIVER_H - 2.0, QUIVER_W, QUIVER_H)


## The forge spirit, just left of where the arrow count sits (Darren, 11 December: "The forge fire spirit is blocking
## some weapons can we remove it until I decide how I want it to show, just put it next to ammo for now"), whatever
## the weapon: one of its pixels to one of the HUD's, its loop and its flare when a rune goes off. No marks: the
## ability bar shows each rune's wait.
static func spirit_at(n: int) -> Vector2:
	var q := quiver_plate(n)
	return Vector2(q.position.x - 12.0, q.position.y + 8.0)


## How much of the spirit is seen by the bar: nothing under a menu that lies over the bar (version 165: on the Character
## page and by an open chest its small fire burned on over the page, and read as a campfire on the land behind).
static func spirit_there(p) -> float:
	return 0.0 if covered or not is_instance_valid(p.spirit) else float(p.spirit.hud_look()["there"])


func _draw_spirit(p) -> void:
	var there := spirit_there(p)
	if there <= 0.0:
		return
	var look: Dictionary = p.spirit.hud_look()
	var at := spirit_at(actives(p))
	var tex := Art.texture(ForgeSpirit.PLAY + "spirit.png")
	if tex != null:
		Art.draw_strip(panel, tex, ForgeSpirit.FRAMES, int(look["frame"]), at, ForgeSpirit.ORIGIN, false, _fa(Color(1, 1, 1, there)), 1.0)
		var glow := float(look["glow"])
		if glow > 0.0:
			Art.draw_strip(panel, tex, ForgeSpirit.FRAMES, int(look["frame"]), at, ForgeSpirit.ORIGIN, false, _fa(Color(1.4, 1.2, 0.8, 0.6 * glow * there)), 1.0)
	var cast := Art.texture(ForgeSpirit.PLAY + "cast.png")
	if cast != null and int(look["flare"]) >= 0:
		Art.draw_strip(panel, cast, ForgeSpirit.BURST_FRAMES, int(look["flare"]), at, Vector2(16, 16), false, _fa(Color(1, 1, 1, there)), 1.0)


## The ability bar, bottom centre, right of the equipment bar: a slot of 30 for each fitted active rune with the
## forge's own purple icon, its real button under it on the same plate, and its wait as a dark wedge over the icon
## that shrinks clockwise from the top. A rune that can be used has the lit frame; a press that came too early
## shakes its slot. (What the old slots showed carries over: a rune that is going flashes pale, Every Hit blinks
## green, and while Ghostwield's ghost, the Bulwark's shield or a Spectre is out the slot is edged in its colour
## with a bar running down under the icon.)
func _draw_ability_bar(p) -> void:
	var list: Array = p.weapon.get("abilities", [])
	var n := actives(p)
	if n <= 0:
		return
	var pad: bool = p.input.on_pad()
	var prompts: Array = SwingBuild.ABILITY_PROMPTS["pad" if pad else "kbm"]
	var names: Array = SwingBuild.ABILITY_KEYS["pad" if pad else "kbm"]
	for b in n:
		var a: Dictionary = list[b]
		var slot := ability_slot(n, b)
		var charge := clampf(float(p.ability_charge[b]), 0.0, 1.0)
		var ready: bool = p.ability_ready(b) or p.hold_button == b
		var going: bool = p.hold_button == b or p.snipe_button == b or p.game_time - float(p.ability_used[b]) < 0.12
		var since_no: float = p.game_time - float(p.ability_denied[b])
		var at := slot.position + Vector2(roundf(sin(since_no * 70.0) * 1.5) if since_no < 0.2 else 0.0, 0.0)
		# (Version 135: a soft slot, no plate; a rune that can be used has a brighter edge.)
		Plain.hud_slot(panel, Rect2(at, slot.size), _fa(Color.WHITE).a, (90.0 if ready else 30.0) / 255.0)
		var ghost_out: bool = a["id"] == "ghostwield" and p.ghost_button == b and p.ghost_left > 0.0
		var shield_out: bool = a["id"] == "bulwark" and p.bulwark_left > 0.0
		var out_col: Color = SwingBuild.FITTINGS["bulwark"]["color"] if shield_out else GHOST
		var out_left := clampf(float(p.bulwark_left) / maxf(float(p.bulwark_total), 0.1), 0.0, 1.0) if shield_out else 0.0
		if ghost_out:
			out_left = clampf(float(p.ghost_left) / maxf(float(p.ghost_total), 0.1), 0.0, 1.0)
		var spectre_left: float = p.spectre_out() if a["id"] == "spectre" else 0.0
		if spectre_left > 0.0:
			out_left = spectre_left
		ghost_out = ghost_out or shield_out or spectre_left > 0.0
		var mid := Rect2(at, slot.size).get_center()
		var face := Rect2(mid - Vector2(13, 13), Vector2(26, 26))     # the new icon's own square (52 window pixels)
		# (Recharged but without the mana for it: the whole icon is dim.)
		var dim := Color.WHITE if ready or ghost_out or charge < 1.0 else Color(0.55, 0.55, 0.6)
		Plain.draw_icon(panel, str(a["id"]), mid, 52, _fa(dim))
		if ghost_out:
			Plain.box(panel, Rect2(at, slot.size).grow(-0.5), 8, Color(0, 0, 0, 0), _fa(Color(out_col.r, out_col.g, out_col.b, 0.9)), 2)
			panel.draw_rect(Rect2(face.position.x + 2.0, face.end.y - 4.0, face.size.x - 4.0, 3), _fa(Color(0.06, 0.05, 0.1, 0.85)))
			panel.draw_rect(Rect2(face.position.x + 2.0, face.end.y - 4.0, ceilf((face.size.x - 4.0) * out_left), 3), _fa(out_col))
		elif charge < 1.0:
			var wedge := wait_wedge(face.grow(-1.0), charge)
			if wedge.size() >= 3:
				panel.draw_colored_polygon(wedge, _fa(Color(0.02, 0.02, 0.03, 0.66)))
		if going:
			Plain.box(panel, face, 12, _fa(Color(1.0, 0.94, 0.7, 0.35)))
		var since_back: float = p.game_time - float(p.ability_refunded[b])
		if since_back < 0.14:
			Plain.box(panel, face, 12, _fa(Color(0.53, 0.83, 0.64, 0.5 * (1.0 - since_back / 0.14))))
		# Its button, under it (it does not shake with the slot), in pale stone.
		var foot := Vector2(slot.position.x + 15.0, BARS_END - 3.0)
		var tint := Color.WHITE if ready else Color(0.72, 0.72, 0.72)
		if Plain.prompt(panel, str(prompts[b]), foot, _fa(tint)) <= 0.0:
			Plain.text(panel, Vector2(slot.position.x, foot.y - 9.0), names[b], "caps", _fa(Plain.CREAM if ready else Plain.DIM), HORIZONTAL_ALIGNMENT_CENTER, AB_SLOT)


## What of a dodge's pip is back, as a shape: clockwise from the top. Nothing yet: nothing; all of it: the whole circle.
static func wait_pie(mid: Vector2, radius: float, share: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var most := clampf(share, 0.0, 1.0) * TAU
	if most < 0.05:
		return out
	var steps := maxi(ceili(most / (TAU / 24.0)), 1)
	if most < TAU - 0.01:
		out.append(mid)
	for k in steps + (1 if most < TAU - 0.01 else 0):
		var a := most * k / steps
		out.append(mid + Vector2(sin(a), -cos(a)) * radius)
	return out


## The part of an ability's icon that is still to wait, as a shape: everything clockwise from `charge` of a turn
## (0 at the top) round to the top again, cut to the icon's square. Fully charged: nothing.
static func wait_wedge(face: Rect2, charge: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var from := clampf(charge, 0.0, 1.0) * TAU
	if TAU - from < 0.01:
		return out
	if from < 0.01:
		return PackedVector2Array([face.position, Vector2(face.end.x, face.position.y), face.end, Vector2(face.position.x, face.end.y)])
	var mid := face.get_center()
	var half := face.size * 0.5
	var angles: Array = [from]
	for corner in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		if corner > from:
			angles.append(corner)
	angles.append(TAU)
	out.append(mid)
	for a: float in angles:
		var dir := Vector2(sin(a), -cos(a))
		var reach := 1.0 / maxf(maxf(absf(dir.x) / half.x, absf(dir.y) / half.y), 0.0001)
		out.append(mid + dir * reach)
	return out
