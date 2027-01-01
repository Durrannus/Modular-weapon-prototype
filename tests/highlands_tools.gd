extends SceneTree
## The basic tools of the Highlands (version 40): the tool belt, the bar (since version 96 the weapon in slot 1 and the
## tools held in the hand, worked by the attack button), digging rock, mining ore, felling pines, and the materials
## bag. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_tools.gd
##
## With shots=/some/folder/ (needs a window, so leave out --headless) it saves 640x360 frames instead: the belt and
## the bag on the screen, mining into a vein blow by blow, and a pine coming down. "seed=123456" picks the world.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const ForgeSpirit := preload("res://scripts/fx/forge_spirit.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const BarWeapon := preload("res://scripts/weapon/bar_weapon.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Art := preload("res://scripts/art.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const TILE := 32.0


## A word floating up over player p now that begins with `start`.
func _word_over(p, start: String) -> bool:
	for c in p._fx_root().get_children():
		if c.get("kind") == "text" and str(c.get("text")).begins_with(start) and not c.is_queued_for_deletion():
			return true
	return false
const SWING_TICKS := 29          # one swing of a tool that lands, in physics ticks (the swing, and the moment it holds where it struck)

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 1
var dense := false            # dense=1: every one of the first frames of a dig is saved too, to look at a blow frame by frame


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
		elif a == "dense=1":
			dense = true
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	if shot_dir != "":
		await _shots()
		quit()
		return
	_bag()
	_buttons()
	await _belt()
	await _hotbar()
	await _fresh_bars()
	await _drawn()
	await _digging()
	await _dug_at_once()
	await _mining()
	await _felling()
	await _approved_felling()
	await _approved_moves()
	await _bronze()
	await _limits()
	await _two_players()
	print("%s  the Highlands' tools: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value: int, players := 1):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


# --- Finding things to work on -------------------------------------------------------------

## Nothing that stops you stands within a tile and a half of this place (world units)?
func _clear(m: LandMap, at: Vector2) -> bool:
	for t in m.things:
		if Painter.things.get(str(t["n"]), {}).has("solid") and (Vector2(float(t["x"]), float(t["y"])) * 2.0).distance_to(at) < 56.0:
			return false
	return true


## A tile of this kind with open ground beside it to stand on, away from the base: [the tile, the way to face it].
## `fixed` asks for rock that cannot be dug instead.
func _face(m: LandMap, kind: int, fixed := false, skip := 0) -> Array:
	for r in range(6 if not fixed else 0, 130):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := Vector2i(m.mouth.x + i, m.mouth.y + j)
				if m.kind(t.x, t.y) != kind or m.fixed(t.x, t.y) != fixed:
					continue
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
					var s := t + d
					if m.walkable(s.x, s.y) and m.kind(s.x, s.y) != LandMap.WATER and _clear(m, (Vector2(s) + Vector2(0.5, 0.5)) * TILE):
						if skip > 0:
							skip -= 1
							continue
						return [t, Vector2(-d)]
	return []


## A thing of this sort (its name begins so) with room to stand west of it: the thing.
func _thing(m: LandMap, prefix: String, skip := 0) -> Dictionary:
	for t in m.things:
		if not str(t["n"]).begins_with(prefix):
			continue
		var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
		var at := _beside(t)
		var ok := true
		for q in [at, at + Vector2(-16, 0), at + Vector2(0, 16), at + Vector2(0, -16), foot + Vector2(40, 0)]:
			if not m.walkable(floori(q.x / TILE), floori(q.y / TILE)):
				ok = false
		for other in m.things:
			if other != t and Painter.things.get(str(other["n"]), {}).has("solid") and (Vector2(float(other["x"]), float(other["y"])) * 2.0).distance_to(foot) < 90.0:
				ok = false
		if ok:
			if skip > 0:
				skip -= 1
				continue
			return t
	return {}


## Where to stand to work on a thing: just west of it.
func _beside(t: Dictionary) -> Vector2:
	var solid: Array = Painter.things[str(t["n"])]["solid"]
	return Vector2(float(t["x"]), float(t["y"])) * 2.0 + Vector2(-float(solid[0]) - 19.0, -5.0)


## Stands the player at a tile's neighbour, facing it.
func _stand(g, p, tile: Vector2i, dir: Vector2) -> void:
	p.global_position = (Vector2(tile) + Vector2(0.5, 0.5) - dir) * TILE
	p.input.stick_aim = dir
	p.input.move = Vector2.ZERO
	g.rig.snap()
	await _frames(4)
	g.land.settle()


## Holds the attack button down for the time so many QUICK blows took (the blows NEED and POWER count: `Tools.PACE`
## each, the swing until version 141), then lets go and lets the swing end. Since version 141 a swing is slower and
## stands for several of them, over the same time: so what took `swings` quick blows is still done in this time.
func _work(p, swings: int) -> void:
	p.input.attack_held = true
	await _frames((swings - 1) * SWING_TICKS + 19)      # (the last quick blow would have landed)
	p.input.attack_held = false
	await _frames(SWING_TICKS * 2 + 2)                  # (letting go does not cut a swing short: the longest is 0.89 s and its pause)


## Holds the attack button until so many blows of player 0's tool have landed, then lets go and lets the swing end.
func _blows(g, p, n: int) -> void:
	var h = g.tools.hands[g.players.find(p)]
	p.input.attack_held = true
	var landed := 0
	var was: bool = h.struck
	for k in 600:
		await physics_frame
		if h.struck and not was:
			landed += 1
		was = h.struck
		if landed >= n:
			break
	p.input.attack_held = false
	await _swing_end(h)


## Waits until the swing in this hand has ended.
func _swing_end(h) -> void:
	for k in 300:
		if h.swing < 0.0:
			break
		await physics_frame
	await _frames(2)


func _press(p, field: String) -> void:
	await physics_frame               # (so that the press lasts exactly one tick, wherever in a frame this is called)
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


# --- The bag -------------------------------------------------------------------------------

func _bag() -> void:
	var b := Bag.new()
	_check(Bag.SLOTS == 24 and Bag.STACK == 99 and b.cap() == 24, "the inventory has 24 slots of 99 (version 47; it was a bag of 20)")
	_check(b.add("stone", 250) == 250 and b.slots.size() == 3 and b.count("stone") == 250, "250 stone fills three places")
	_check(b.add("wood", 5) == 5 and b.slots.size() == 4 and b.count("wood") == 5, "another material starts its own place")
	_check(b.add("stone", 10) == 10 and b.slots.size() == 4 and b.count("stone") == 260, "more of the same tops its last place up first")
	_check(b.room("stone") == (Bag.SLOTS - 4) * 99 + (99 * 3 - 260), "room counts what is left in its places and every empty place (%d)" % b.room("stone"))
	_check(not b.take("wood", 6) and b.count("wood") == 5, "taking more than there is takes nothing")
	_check(b.take("wood", 5) and b.count("wood") == 0 and b.slots.size() == 3, "taking the last of a material frees its place")
	_check(b.take("stone", 200) and b.count("stone") == 60 and b.slots.size() == 1, "taking empties places from the last one back")
	var full := Bag.new()
	_check(full.add("stone", 5000) == Bag.SLOTS * 99 and full.slots.size() == Bag.SLOTS and full.room("stone") == 0 and full.room("wood") == 0, "a full bag takes no more (%d)" % full.count("stone"))
	_check(full.add("tin_ore", 1) == 0, "and nothing else either")
	var copy := Bag.new()
	copy.set_data(b.data())
	_check(str(copy.slots) == str(b.slots) and copy.slots != b.slots or str(copy.slots) == str(b.slots), "the bag comes back from its saved form")
	copy.set_data([["stone", 500], ["wood", -3], "rubbish", ["tin_ore", 2.0]])
	_check(copy.count("stone") == 99 and copy.count("wood") == 0 and copy.count("tin_ore") == 2, "and a bad save cannot overfill it")


# --- The buttons ---------------------------------------------------------------------------

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _buttons() -> void:
	var inp = PlayerInput.make("kbm")
	_check(inp._event_is(_key(KEY_F), "interact"), "away from the Highlands F is a use key")
	inp.tools = true
	_check(inp._event_is(_key(KEY_F), "interact") and inp._event_is(_key(KEY_E), "interact") and not ("work_held" in inp), "and in the Highlands too since version 96: there is no work button (the attack button works the tool in the hand)")
	_check(inp._event_is(_key(KEY_C), "tool_next"), "C picks the next slot")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_WHEEL_UP
	up.pressed = true
	_check(inp._event_is(wheel, "tool_next") and inp._event_is(up, "tool_prev") and not inp._event_is(wheel, "attack"), "the mouse wheel picks the next tool or the one before")
	var pad = PlayerInput.make("pad", 0)
	pad.tools = true
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	back.pressed = true
	_check(pad._event_is(back, "tool_next"), "Select picks the next slot on a controller")
	# The cross is the bar's in the Highlands (version 96, Claude's choice): left and right step along it, up is the
	# weapon, down what was held last.
	var cross := {}
	for b in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = true
		cross[b] = e
	_check(pad._event_is(cross[JOY_BUTTON_DPAD_RIGHT], "tool_next") and pad._event_is(cross[JOY_BUTTON_DPAD_LEFT], "tool_prev") and pad._event_is(cross[JOY_BUTTON_DPAD_UP], "bar_weapon")
		and pad._event_is(cross[JOY_BUTTON_DPAD_DOWN], "bar_back"), "the cross steps along the bar (left, right), takes up the weapon (up) and what was held last (down)")
	pad.feed(cross[JOY_BUTTON_DPAD_UP])
	pad.poll()
	var up_once: bool = pad.weapon_pressed
	pad.poll()
	pad.feed(cross[JOY_BUTTON_DPAD_DOWN])
	pad.poll()
	_check(up_once and not pad.weapon_pressed and pad.back_pressed, "(each for one tick a press)")
	pad.tools = false
	_check(not pad._event_is(back, "tool_next") and not pad._event_is(cross[JOY_BUTTON_DPAD_RIGHT], "tool_next") and not pad._event_is(cross[JOY_BUTTON_DPAD_UP], "bar_weapon"), "and does nothing of the sort elsewhere")
	# Where the cross is the bar's it does not walk: the walking actions without it (the left stick and the keys).
	var walks := true
	for dir in ["left", "right", "up", "down"]:
		var stick := false
		for e in InputMap.action_get_events("walk_" + dir):
			walks = walks and not (e is InputEventJoypadButton)
			stick = stick or e is InputEventJoypadMotion
		var crossed := false
		for e in InputMap.action_get_events("move_" + dir):
			crossed = crossed or e is InputEventJoypadButton
		walks = walks and stick and crossed
	_check(walks, "in the Highlands you walk with the left stick and the keys, not the cross (elsewhere the cross still walks)")
	var src := FileAccess.get_file_as_string("res://scripts/player_input.gd")
	_check(src.contains("Input.get_vector(\"walk_left\", \"walk_right\", \"walk_up\", \"walk_down\") if tools") and src.contains("if not tools:\n\t\t\t\tif Pad.pad_button(device, \"move_left\")"),
		"(read that way for one player on their own and for a controller of their own)")
	_check(InputMap.action_get_events("dash").any(func(e): return e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT) and src.contains("Pad.pad_down(device, name, TRIGGER_ON)"),
		"the left trigger is a dodge button again in the Highlands, as in the cave (it was the work button)")
	# The hotbar (version 70): keys 1 to 8 pick a slot straight away, for one tick, and only where there are tools.
	var keys = PlayerInput.make("kbm")
	keys.tools = true
	keys.feed(_key(KEY_4))
	keys.poll()
	var first: int = keys.slot_pick
	keys.poll()
	_check(first == 3 and keys.slot_pick == -1, "key 4 picks the fourth slot, once (%d, then %d)" % [first, keys.slot_pick])
	keys.feed(_key(KEY_9))
	keys.poll()
	_check(keys.slot_pick == -1, "(9 is not a slot)")
	keys.tools = false
	keys.feed(_key(KEY_2))
	keys.poll()
	_check(keys.slot_pick == -1, "and away from the Highlands the number keys pick nothing")
	for action in ["tool_next", "tool_prev", "bar_weapon", "bar_back", "walk_left", "walk_right", "walk_up", "walk_down"]:
		_check(InputMap.has_action(action), "the controls know \"%s\"" % action)
	_check(not InputMap.has_action("work"), "and have no work button")


# --- The belt ------------------------------------------------------------------------------

## The Art builder's cracks, bursts and falling pines (art/dig_fx): every picture the tools ask for is on the sheet.
func _drawn() -> void:
	var g = _game(77)
	await _frames(5)
	var tools = g.tools
	_check(tools.fx_sheet != null and not tools.fx.is_empty(), "the sheet of cracks, bursts and falling pines is read")
	_check(tools.crack_of(LandMap.ROCK, 0, 3) == "" and tools.crack_of(LandMap.ROCK, 1, 3) == "crack_rock_1" and tools.crack_of(LandMap.ROCK, 2, 3) == "crack_rock_3",
		"rock shows its first crack after one blow and its last after two (%s, %s)" % [tools.crack_of(LandMap.ROCK, 1, 3), tools.crack_of(LandMap.ROCK, 2, 3)])
	var ore: Array = []
	for kind in [LandMap.TIN, LandMap.COPPER]:
		for hits in [1, 2, 3]:
			ore.append(tools.crack_of(kind, hits, 4))
	_check(ore == ["crack_tin_1", "crack_tin_2", "crack_tin_3", "crack_copper_1", "crack_copper_2", "crack_copper_3"], "ore shows its three cracks after blows one, two and three (%s)" % str(ore))
	_check(tools.crack_of(LandMap.ROCK, 2, 6) == "crack_rock_1" and tools.crack_of(LandMap.ROCK, 5, 6) == "crack_rock_3" and tools.crack_of(LandMap.TIN, 3, 4) == tools.crack_of(LandMap.TIN, 9, 4),
		"harder rock or a stronger tool spreads the same cracks over the blows it takes")
	var missing: Array = []
	for name in ore + ["crack_rock_1", "crack_rock_3", "burst_rock", "burst_tin", "burst_copper", "burst_wood"]:
		if tools._fx_texture(name) == null:
			missing.append(name)
	var pines := 0
	for name in Painter.things:
		if Tools.thing_class({"n": name}) != "pine":
			continue
		pines += 1
		for part in ["shake_r", "shake_l"]:
			if tools._fx_texture("%s_%s" % [name, part]) == null:
				missing.append("%s_%s" % [name, part])
		for side in ["r", "l"]:
			for k in (tools.fx_rules["pines"]["fall_ms"] as Array).size():
				if tools._fx_texture("%s_fall_%s%d" % [name, side, k]) == null:
					missing.append("%s_fall_%s%d" % [name, side, k])
	_check(pines >= 6 and missing.is_empty(), "every crack, every burst, and the shake and fall of all %d pines are on the sheet (missing: %s)" % [pines, str(missing)])
	g.queue_free()
	await _frames(2)


func _belt() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var h = tools.hands[0]
	_check(p.input.tools, "the Highlands switch the bar's buttons on")
	# The card you arrive to is the first thing a new player reads: it named F and the left trigger until version 169,
	# which have not worked the tools since version 96.
	var own = p.input
	p.input = PlayerInput.make("kbm")
	_check(InputMap.action_get_events("attack").any(func(e): return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) and "builder's tool. The left mouse button uses the one you have picked" in g.welcome_text(), "the arrival card names the button that works a tool: the left mouse button")
	p.input = PlayerInput.make("pad", 0)
	_check(InputMap.action_get_events("attack").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X) and "builder's tool. X uses the one you have picked" in g.welcome_text(), "and X on a controller")
	p.input = own
	_check(tools.weapon_in_hand(0) and tools.slot_of(0, 0) == "weapon" and tools.tool_of(0) == "" and not p.stowed, "you start with the weapon in your hand, slot 1 of the bar (version 96)")
	var belt: Dictionary = h.belt
	_check(str(belt["pickaxe"]) == "basic" and str(belt["axe"]) == "basic" and str(belt["mallet"]) == "basic", "everyone starts with the basic three on the belt")
	var seen: Array = []
	for n in 4:
		await _press(p, "tool_next_pressed")
		seen.append(tools.slot_of(0, h.slot))
	_check(seen == ["pickaxe", "axe", "mallet", "weapon"], "the next button steps along the bar: pickaxe, axe, mallet and round to the weapon again (%s)" % str(seen))
	await _press(p, "tool_prev_pressed")
	_check(tools.tool_of(0) == "mallet", "the wheel the other way steps back")
	# What is in the hand: a tool picked puts the weapon on the bar, and the attack button is the tool's.
	_check(p.stowed and p._weapon_kind() == "" and p.weapon_hand() == p._hand_point(), "with a tool picked the weapon is out of the hand: not drawn, the bare fist at the side")
	await _press(p, "weapon_pressed")
	_check(tools.weapon_in_hand(0) and not p.stowed, "the cross's up puts the weapon back in the hand")
	await _press(p, "back_pressed")
	_check(tools.tool_of(0) == "mallet" and p.stowed, "and its down the tool held last (the mallet)")
	await _slot(p, 0)
	_check(tools.weapon_in_hand(0), "key 1 is the weapon")
	# The mallet has nothing to build yet: swinging it changes nothing.
	var before: PackedByteArray = g.map.kinds.duplicate()
	var things_before: int = g.map.things.size()
	var face := _face(g.map, LandMap.ROCK)
	await _stand(g, p, face[0], face[1])
	await _slot(p, 3)
	await _work(p, 4)
	_check(tools.tool_of(0) == "mallet" and g.map.kinds == before and g.map.things.size() == things_before and tools.bag_of(0).slots.is_empty(), "the mallet changes nothing yet")
	# A belt with a tool missing skips its place.
	belt["axe"] = ""
	await _slot(p, 1)
	await _press(p, "tool_next_pressed")
	_check(tools.tool_of(0) == "mallet", "a tool you do not have is stepped over (%s)" % tools.tool_of(0))
	belt["axe"] = "basic"
	g.queue_free()
	await _frames(3)
	_check(not p.input.tools if is_instance_valid(p) else true, "leaving the Highlands switches the bar's buttons off")


# --- The hotbar (version 70) ---------------------------------------------------------------

func _slot(p, k: int) -> void:
	await physics_frame
	p.input.slot_pick = k
	await physics_frame
	p.input.slot_pick = -1
	await physics_frame


## The new look's two bars at the bottom of the screen (version 92, one player in the Highlands): the equipment bar
## and the ability bar side by side as the Art builder's mock-up has them, and the buttons under them.
func _fresh_bars() -> void:
	_check(Hud.BAR_H == 48.0 and Hud.BARS_END == 340.0 and Hud.EQ_W == 182.0 and Hud.EQ_SLOT == 20.0 and Hud.AB_SLOT == 30.0 and Hud.AB_STEP == 35.0 and Hud.BARS_GAP == 6.0, "the two bars' sizes are the mock-up's")
	var screen := Rect2(0, 0, 640, 360)
	for n in 4:
		var eq := Hud.equip_plate(n)
		var ab := Hud.ability_plate(n)
		var ok := screen.encloses(eq) and eq.size == Vector2(182, 48) and eq.end.y == 340.0
		if n == 0:
			ok = ok and ab.size.x == 0.0 and absf(eq.get_center().x - 320.0) <= 0.5
		else:
			ok = ok and screen.encloses(ab) and ab.position.x == eq.end.x + 6.0 and ab.position.y == eq.position.y and ab.size == Vector2(float(n) * 30.0 + float(n - 1) * 5.0 + 8.0, 48.0)
			ok = ok and absf((eq.position.x + ab.end.x) * 0.5 - 320.0) <= 0.5
		for k in 8:
			var slot := Hud.equip_slot(n, k)
			ok = ok and eq.encloses(slot) and slot.size == Vector2(20, 20) and slot.position == Vector2(eq.position.x + 4.0 + 22.0 * float(k), eq.position.y + 9.0)
		for k in n:
			var seat := Hud.ability_slot(n, k)
			ok = ok and ab.encloses(seat) and seat.size == Vector2(30, 30) and seat.position == Vector2(ab.position.x + 4.0 + 35.0 * float(k), ab.position.y + 4.0)
		_check(ok, "%d active rune%s: the equipment bar%s, of one height, in the middle of the screen (%s%s)" % [n, "" if n == 1 else "s", " alone" if n == 0 else " and the ability bar side by side", str(eq), "" if n == 0 else ", " + str(ab)])
	_check(Hud.equip_plate(2).position.x == 190.0, "(with two active runes the pair starts at x 190, where the mock-up has it)")
	var above := true
	for n in 4:
		var q := Hud.quiver_plate(n)
		var under := Hud.ability_plate(n) if n > 0 else Hud.equip_plate(0)
		above = above and screen.encloses(q) and q.end.y == under.position.y - 2.0 and q.position.x >= under.position.x and q.end.x <= under.end.x
		if n > 0:
			above = above and absf(q.get_center().x - under.get_center().x) <= 1.0
	_check(above, "a bow's arrow count is just above the ability bar, in its middle (above the equipment bar's right end with no active rune): Darren, version 121")
	for name in ["pad_x", "mouse_left", "pad_select", "c"]:
		var tex := Art.texture("cave/ui/prompt_%s.png" % name)
		_check(tex != null and tex.get_size() == Vector2(16, 16) and not Hud.prompt_piece(name).is_empty(), "the button picture for %s is in the game" % name)
	_check(Tools.use_button(true) == "pad_x" and Tools.use_button(false) == "mouse_left", "the button under the picked slot is the attack button, X or a click, as the cave shows it (version 96: it was LT or F)")
	# Clockwise from how far it has recharged round to the top: the part of an ability's icon still dark.
	var face := Rect2(100, 50, 24, 24)
	var shares := {0.0: 1.0, 0.25: 0.75, 0.5: 0.5, 0.62: 0.38, 0.75: 0.25}
	var wedges := true
	for charge in shares:
		var area := _area(Hud.wait_wedge(face, float(charge)))
		wedges = wedges and absf(area / (24.0 * 24.0) - float(shares[charge])) < 0.06
	var half := Hud.wait_wedge(face, 0.5)
	for pt in half:
		wedges = wedges and pt.x <= face.get_center().x + 0.01 and face.grow(0.01).has_point(pt)
	_check(wedges and Hud.wait_wedge(face, 1.0).is_empty(), "an ability's wait is a dark wedge that shrinks clockwise: all of the icon at the start, the left half at half, nothing when it is ready")
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var h = tools.hands[0]
	var n: int = Hud.actives(p)
	_check(Hud.new_look and Hud.fresh(1) and not Hud.fresh(2) and tools.fresh(), "one player in the Highlands has the new look (two players keep the old)")
	_check(n == (p.weapon.get("abilities", []) as Array).size() and n > 0, "(the start's sword has %d active runes)" % n)
	_check(tools.bar_plate(0) == Hud.equip_plate(n) and tools.bar_top(0) == Hud.equip_plate(n).position.y, "the hotbar is the equipment bar's plate")
	_check(p.quiver_on_hud, "with the new look the HUD draws a bow's arrow count, so the character does not (version 121)")
	await _frames(30)
	_check(p.spirit.on_hud and float(p.spirit.hud_look()["there"]) > 0.99, "and the forge spirit, beside the count: the character does not draw it (Darren, version 121)")
	Hud.covered = true
	_check(g.ui != null and Hud.spirit_there(p) == 0.0, "under a menu that lies over the bar the spirit is not drawn (version 165)")
	Hud.covered = false
	_check(Hud.spirit_there(p) > 0.99, "and it is back once the menu is shut")
	var sat := true
	for k in 4:
		var q2 := Hud.quiver_plate(k)
		var sp := Hud.spirit_at(k)
		var frame := Rect2(sp - ForgeSpirit.ORIGIN, ForgeSpirit.FRAME)
		sat = sat and screen.encloses(frame) and frame.end.x <= q2.position.x and frame.end.y <= (Hud.ability_plate(k) if k > 0 else Hud.equip_plate(0)).position.y
	_check(sat, "(the spirit is just left of the arrow count, clear of the bars)")
	var same := true
	for k in Tools.HOTBAR:
		same = same and tools.slot_rect(0, k) == Hud.equip_slot(n, k)
	_check(same, "(its eight slots are the plate's)")
	_check(tools.slot_of(0, 0) == "weapon" and tools.weapon_kind(0) == str(p.weapon.get("weapon", "sword")), "slot 1 shows the weapon")
	_very_weapon(g)
	var kinds_drawn := true
	for kind in ["sword", "bow", "hammer", "staff"]:
		var b := Art.texture("items/belt_weapon_%s.png" % kind)
		kinds_drawn = kinds_drawn and b != null and b.get_size() == Vector2(16, 16)
	_check(kinds_drawn, "(and each kind has the old bar icon, 16 by 16, to fall back on)")
	var tools_drawn := true
	for make in ["", "tin_", "copper_", "bronze_", "iron_"]:
		for what in ["pickaxe", "axe"]:
			tools_drawn = tools_drawn and Tools.painted_tool("belt_" + make + what) != ""
	_check(tools_drawn and Tools.painted_tool("belt_mallet") == "builders_tool", "(each tool of each metal has a painted icon)")
	var clear := true
	var under := true
	for k in Tools.HOTBAR:
		h.slot = k
		var use: Rect2 = tools.use_rect(0)
		var next: Rect2 = tools.next_rect(0)
		var plate: Rect2 = tools.bar_plate(0)
		clear = clear and plate.encloses(use) and plate.encloses(next) and not use.grow(1.0).intersects(next) and use.position.y >= tools.slot_rect(0, k).end.y + 1.0 and next.position.y >= tools.slot_rect(0, k).end.y + 1.0
		under = under and absf(use.get_center().x - tools.slot_rect(0, k).get_center().x) <= (1.0 if use.position.x > plate.position.x + 3.0 else use.size.x)
		if k < 6:
			clear = clear and next.end.x > plate.end.x - 14.0      # (at the bar's end, its arrow after it)
	h.slot = 0
	_check(clear, "the use button and the next-slot button are on the plate under the slots, and never on each other, whichever slot is picked")
	_check(under, "the use button stands under the picked slot, and moves with the pick")
	# The top left plate, and what stands on it.
	var top: Rect2 = g.hud.health_plate(p)
	_check(top.position == Vector2(5, 3) and top.size.x == Hud.PLATE_W and screen.encloses(top), "health, level and coins share one plate in the top left corner (%s)" % str(top))
	_check(top.encloses(g.loot.purse_rect(0)) and top.has_point(g.levels.level_at()), "(the coins and the level are on it)")
	_check(not top.intersects(g.charts.rect()) and not top.intersects(g.folk.aim_rect()) and not g.folk.aim_rect().intersects(tools.bar_plate(0)), "(clear of the small map, the goal and the bars)")
	# With no active rune the equipment bar stands alone; with empty hands too.
	g.builds[0].line = ["weak_point", "", "", ""]
	g.builds[0].changed.emit()
	await _frames(3)
	_check(Hud.actives(p) == 0 and absf(tools.bar_plate(0).get_center().x - 320.0) <= 0.5, "with no active rune fitted the equipment bar stands alone, in the middle")
	g.queue_free()
	await _frames(3)
	# Two players keep the bars as they were, on their own sides.
	g = _game(77, 2)
	await _frames(5)
	_check(not g.tools.fresh() and g.tools.belt_rect(0).position.x < 320.0 and g.tools.belt_rect(1).position.x > 320.0 and g.tools.belt_rect(0).position != Hud.equip_slot(Hud.actives(g.players[0]), 0).position,
		"two players: each has their own hotbar on their own side, as before (%s, %s)" % [str(g.tools.belt_rect(0)), str(g.tools.belt_rect(1))])
	_very_weapon(g)
	g.queue_free()
	await _frames(3)
	_check(not Hud.new_look and not Hud.fresh(1), "leaving the Highlands, the new look is off (the arena and the cave keep the HUD they had)")


## Slot 1 is the very weapon that player has (Darren, 31 December 2026: "No I want a small pic of the exact weapon they use").
func _very_weapon(g) -> void:
	var tools = g.tools
	var last: int = g.players.size() - 1
	var shown := func(i: int) -> Texture2D: return BarWeapon.of(tools.weapon_parts(i))
	var first: Texture2D = shown.call(0)
	_check(first != null and first.get_width() <= int(Tools.SLOT * 2.0) and first.get_height() <= int(Tools.SLOT * 2.0) and first == BarWeapon.of(g.players[0].weapon),
		"small, put together from the parts of the one in the hand, and inside the slot (version 177)")
	var b = g.builds[0]
	var was: String = b.pommel
	b.pommel = "heavy_pommel" if was != "heavy_pommel" else "keen_pommel"
	_check(shown.call(0) != first, "another end piece on it and the picture is another at once")
	if last > 0:
		_check(shown.call(1) == first, "and only on the slot of the player whose weapon it is")
	b.pommel = was
	g.set_hands_empty(0, true)
	_check(shown.call(0) == first, "taken off it is still shown, as it was")
	g.set_hands_empty(0, false)


## A shape's area (the shoelace sum).
func _area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		sum += a.x * b.y - b.x * a.y
	return absf(sum) * 0.5


func _hotbar() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var h = tools.hands[0]
	var bag: Bag = tools.bag_of(0)
	var shown: Array = []
	for k in Tools.HOTBAR:
		shown.append(tools.slot_of(0, k))
	_check(Tools.HOTBAR == 8 and shown == ["weapon", "pickaxe", "axe", "mallet", "", "", "", ""], "the bar has eight slots: the weapon in the first, the three tools in the next three (version 96: %s)" % str(shown))
	var screen := Rect2(0, 0, 640, 360)
	var inside := true
	for k in Tools.HOTBAR:
		if not screen.encloses(tools.slot_rect(0, k)) or not tools.belt_rect(0).encloses(tools.slot_rect(0, k)):
			inside = false
	_check(inside, "every slot is drawn on the screen, in the hotbar's box (%s)" % str(tools.belt_rect(0)))
	# A potion that comes in goes on by itself.
	bag.add("potion", 3)
	await _frames(2)
	_check(tools.hotbar_slot(0, "potion") == 4 and tools.slot_of(0, 4) == "potion" and bag.count("potion") == 3, "healing potions that come into the inventory go on the bar by themselves, in slot 5")
	_check(bag.slots.size() == 1 and Bag.stack_of("potion") == Bag.POTIONS and Bag.name_of("potion") == "Healing potion", "(they lie in the inventory, stacked to %d)" % Bag.POTIONS)
	var seen: Array = []
	for n in 5:
		await _press(p, "tool_next_pressed")
		seen.append(tools.slot_of(0, h.slot))
	_check(seen == ["pickaxe", "axe", "mallet", "potion", "weapon"], "the next button steps over the empty slots, to the potions and round to the weapon again (%s)" % str(seen))
	await _press(p, "tool_prev_pressed")
	_check(h.slot == 4 and tools.tool_of(0) == "" and tools.slot_name(0) == "Healing potion", "and back (%s)" % tools.slot_name(0))
	await _slot(p, 6)
	_check(h.slot == 6 and tools.slot_name(0) == "Empty slot" and tools.tool_of(0) == "" and p.stowed, "a number key picks its slot even when it is empty (the hand is empty then)")
	await _slot(p, 2)
	_check(h.slot == 2 and tools.tool_of(0) == "axe", "key 3 is the axe")
	await _slot(p, 0)
	_check(h.slot == 0 and tools.slot_name(0) == tools.weapon_name(0) and tools.weapon_name(0) != "Weapon", "key 1 is the weapon, called by its name (%s)" % tools.slot_name(0))
	# Drinking: the potion in the hand, and the attack button.
	await _slot(p, 4)
	p.hp = p.max_hp * 0.3
	await _press(p, "attack_pressed")
	_check(bag.count("potion") == 2 and absf(p.hp - p.max_hp * (0.3 + Tools.POTION_HEAL)) < 0.01, "the attack button drinks one: %d%% of your health back (%.0f of %.0f)" % [roundi(Tools.POTION_HEAL * 100.0), p.hp, p.max_hp])
	_check(p.current_step < 0, "(and the weapon does not swing: it is on the bar)")
	_check(_word_over(p, "+"), "the potion's +health floats up over you (with every other word off in play: version 114)")
	await _press(p, "attack_pressed")
	_check(bag.count("potion") == 2, "another cannot be drunk straight after")
	await _frames(roundi(Tools.POTION_WAIT * 60.0) + 2)
	await _press(p, "attack_pressed")
	_check(bag.count("potion") == 1 and is_equal_approx(p.hp, p.max_hp), "%.1f seconds later it can, and never past your health" % Tools.POTION_WAIT)
	await _frames(roundi(Tools.POTION_WAIT * 60.0) + 2)
	await _press(p, "attack_pressed")
	_check(bag.count("potion") == 1, "at full health nothing is drunk")
	_check(_word_over(p, "AT FULL HEALTH"), "and AT FULL HEALTH floats up, a potion's words too")
	# Moved, taken off, put on again.
	_check(tools.put_on(0, "potion", 6) == 6 and tools.slot_of(0, 4) == "" and tools.slot_of(0, 6) == "potion", "a potion moved to slot 7 leaves slot 5")
	_check(tools.put_on(0, "potion", 0) == -1 and tools.put_on(0, "potion", 2) == -1 and tools.put_on(0, "wood", 5) == -1 and tools.slot_of(0, 2) == "axe" and tools.slot_of(0, 0) == "weapon", "the weapon's and the tools' slots, and stone, are not for the bar")
	_check(tools.take_off(0, "potion") and tools.hotbar_slot(0, "potion") == -1, "taken off, the slot is empty")
	await _frames(3)
	_check(tools.hotbar_slot(0, "potion") == -1 and bag.count("potion") == 1, "and it stays off (the potion is still in the inventory)")
	_check(tools.put_on(0, "potion") == 4, "put on again it goes in the first free slot")
	# None left: the slot empties by itself, the weapon comes back to the hand, and more of it goes back where it was
	# (version 172, Darren: "when your hotbar runs out of that resouce it should be removed not just say 0").
	tools.put_on(0, "potion", 6)
	await _slot(p, 6)
	p.hp = p.max_hp * 0.5
	p.input.attack_held = true
	await _press(p, "attack_pressed")
	await _frames(2)
	_check(bag.count("potion") == 0 and tools.slot_of(0, 6) == "" and tools.hotbar_slot(0, "potion") == -1, "the last one drunk, its slot is empty: no 0 is left standing there")
	_check(h.slot == 0 and not p.stowed and p.current_step < 0, "and the weapon is back in the hand, not swung by the button that drank it")
	p.input.attack_held = false
	await _frames(2)
	bag.add("potion", 1)
	await _frames(2)
	_check(tools.hotbar_slot(0, "potion") == 6, "the next one that comes in goes back to the slot it had")
	await _press(p, "tool_prev_pressed")
	_check(h.slot == 6, "(and the cycle finds it again)")
	bag.take("potion", 1)
	await _frames(2)
	tools.put_on(0, "chest", 6)
	bag.add("chest", 1)
	bag.add("potion", 1)
	await _frames(2)
	_check(tools.hotbar_slot(0, "potion") == 4 and tools.hotbar_slot(0, "chest") == 6, "unless something else has it by then: the first free slot")
	bag.take("chest", 1)
	# Stone goes on the bar only by hand; put there and all used up, the next that comes in goes back.
	bag.add("stone", 2)
	await _frames(2)
	_check(tools.hotbar_slot(0, "stone") == -1, "stone does not go on the bar by itself")
	tools.put_on(0, "stone", 5)
	bag.take("stone", 2)
	await _frames(2)
	bag.add("stone", 1)
	await _frames(2)
	_check(tools.hotbar_slot(0, "stone") == 5, "once somebody has put it there, it comes back to its slot after it ran out")
	tools.take_off(0, "stone")
	bag.take("stone", 1)
	await _slot(p, 3)
	# Saved with the character.
	var d: Dictionary = tools.hand_data(0)
	_check(d.get("hotbar") == ["potion", "", "", ""] and int(d.get("tool", -1)) == 3 and int(d.get("bar", 0)) == Tools.BAR_FORM, "the bar is saved with the character (%s, slot %d)" % [str(d.get("hotbar")), int(d.get("tool", -1))])
	d["hotbar"] = ["", "wood", "potion", 5]
	d["tool"] = 12
	tools.set_hand_data(0, d)
	_check(h.items == ["", "", "potion", ""] and h.slot == 7, "and comes back; what cannot go on the bar is left off (%s, slot %d)" % [str(h.items), h.slot])
	# A character saved before version 96 (the tools in slots 1 to 3, five things after them, and no "bar").
	tools.set_hand_data(0, {"tool": 1, "hotbar": ["", "", "", "", "potion"]})
	_check(h.items == ["potion", "", "", ""] and h.slot == 0 and not p.stowed, "a character saved before version 96 has the weapon in hand, and a thing in the fifth of its old slots finds a free one (%s, slot %d)" % [str(h.items), h.slot])
	tools.set_hand_data(0, {"tool": 4, "hotbar": ["", "potion", "", "", ""]})
	_check(h.items == ["", "potion", "", ""] and h.slot == 0, "(its things keep their order)")
	# The lab's potions.
	Tools.LAB_POTIONS = 2
	await _frames(2)
	_check(bag.count("potion") == 2, "the lab can give everybody potions")
	Tools.LAB_POTIONS = 0
	g.queue_free()
	await _frames(3)


# --- Digging rock --------------------------------------------------------------------------

func _digging() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	var face := _face(m, LandMap.ROCK)
	_check(not face.is_empty(), "there is rock with open ground beside it")
	var tile: Vector2i = face[0]
	var dir: Vector2 = face[1]
	await _stand(g, p, tile, dir)
	var stood: Vector2 = p.global_position
	# Walking at it does nothing: rock stops you.
	p.input.move = dir
	await _frames(20)
	p.input.move = Vector2.ZERO
	# (Since version 56 the player is smaller, so there is a little room before the rock.)
	_check(m.is_rock(tile.x, tile.y) and p.global_position.distance_to(stood) < 12.0 and Vector2i((p.global_position / TILE).floor()) != tile, "rock stops you until it is dug")
	await _stand(g, p, tile, dir)
	# With the weapon in the hand the attack button swings it, and no tool works (version 96).
	p.input.attack_held = true
	await _frames(20)
	_check(p.current_step >= 0 and p.tool_dir == Vector2.ZERO and tools.wear.is_empty(), "with the weapon in the hand the attack button swings the weapon, and the rock is not touched")
	p.input.attack_held = false
	await _frames(60)
	await _press(p, "tool_next_pressed")
	_check(tools.tool_of(0) == "pickaxe" and p.stowed, "(the pickaxe in the hand)")
	# A blow worth one quick blow (one struck between swings, as NEED counts them) marks the rock; it is not dug yet.
	var h = tools.hands[0]
	h.dir = dir
	tools._strike(0)
	_check(tools.wear.size() == 1 and m.is_rock(tile.x, tile.y), "one quick blow marks the rock but does not dig it")
	h.pause = 0.0
	# Left alone, the mark goes.
	await _frames(int(Tools.FORGET * 60.0) + 10)
	_check(tools.wear.is_empty(), "rock left alone is whole again")
	# THE SLOWER SWING (version 141): one swing, as long as the two quick blows rock took (Darren's "easier to mine",
	# version 58: it was three), digs it. While the tool swings you walk slowly.
	var chunk := LandMap.chunk_key(floori(tile.x / 16.0), floori(tile.y / 16.0))
	var before: Image = (g.land.chunks[chunk]["sprite"] as Sprite2D).texture.get_image()
	p.input.attack_held = true
	await _frames(8)
	_check(p.tool_dir.distance_to(dir) < 0.01 and p.tool_move < 0.5, "with the pickaxe in the hand the attack button swings it: you face the work and walk slowly")
	_check(p.current_step < 0, "and the weapon does not swing")
	var quick := float(Tools.PACE) + Tools.HIT_STOP
	_check(int(Tools.NEED["rock"]) == 2 and is_equal_approx(h.length, 2.0 * quick - Tools.HIT_STOP) and h.length > 0.8, "the swing at rock is %.2f s long: the two quick blows rock took, and their pauses, made one" % h.length)
	await _frames(11)
	p.input.attack_held = false
	_check(tools.wear.is_empty() and m.is_rock(tile.x, tile.y) and not h.struck, "where the quick blow landed (tick 19) this one is still coming down")
	var ticks := 19
	while not h.struck and ticks < 200:
		await physics_frame
		ticks += 1
	_check(absi(ticks - int(ceil(Tools.strike_at(h.length) * 60.0))) <= 2, "it lands %.2f s in, the art's own share of the swing (tick %d)" % [Tools.strike_at(h.length), ticks])
	_check(m.kind(tile.x, tile.y) == LandMap.FLOOR, "its one blow digs the rock tile out, though the button was let go: a swing is never cut short (it is %s)" % LandMap.NAMES[m.kind(tile.x, tile.y)])
	_check(tools.bag_of(0).count("stone") == 1, "and one stone goes in the bag (%d)" % tools.bag_of(0).count("stone"))
	await _swing_end(h)
	_check(h.length < 0.0 and p.tool_dir == Vector2.ZERO and p.tool_move == 1.0 and p.stowed and tools.tool_of(0) == "pickaxe", "when the swing ends you walk at your pace again, and the pickaxe stays in the hand")
	_check(m.dug.has(LandMap.key(tile.x, tile.y)) and m.dug.size() == 1, "the map remembers what was dug, for the world save")
	await _frames(3)
	g.land.settle()
	var after: Image = (g.land.chunks[chunk]["sprite"] as Sprite2D).texture.get_image()
	_check(before.get_data() != after.get_data(), "the land is painted again where it was dug")
	p.input.move = dir
	await _frames(24)
	p.input.move = Vector2.ZERO
	var in_tile := Vector2i(floori(p.global_position.x / TILE), floori(p.global_position.y / TILE))
	_check(in_tile == tile, "and you can walk in where the rock was, though the way is one tile wide (%s, not %s)" % [str(in_tile), str(tile)])
	# A tunnel one tile wide can be walked: dig two more and go to the end.
	for n in 2:
		p.global_position = (Vector2(tile) + Vector2(0.5, 0.5) + dir * float(n)) * TILE
		await _frames(2)
		await _work(p, 3)
	await _frames(3)
	g.land.settle()
	p.global_position = (Vector2(tile) + Vector2(0.5, 0.5) - dir + Vector2(dir.y, dir.x) * 0.2) * TILE     # (a little off its middle)
	p.input.move = dir
	await _frames(40)
	p.input.move = Vector2.ZERO
	var end := Vector2i(tile + Vector2i(dir) * 2)
	_check(Vector2i(floori(p.global_position.x / TILE), floori(p.global_position.y / TILE)) == end and m.kind(end.x, end.y) == LandMap.FLOOR, "a tunnel dug one tile wide can be walked to its end")
	# The axe does not dig, and the game never picks the pickaxe for you.
	var next := _face(m, LandMap.ROCK, false, 3)
	await _stand(g, p, next[0], next[1])
	await _press(p, "tool_next_pressed")
	await _work(p, 5)
	_check(tools.tool_of(0) == "axe" and m.is_rock(next[0].x, next[0].y), "the axe does not dig, and the game never picks the tool for you")
	# A rune's button while a tool swings: the weapon comes back to the hand and the rune goes off (Claude's choice).
	await _press(p, "tool_prev_pressed")
	p.input.attack_held = true
	await _frames(6)
	_check(p.tool_dir != Vector2.ZERO, "(the pickaxe is swinging)")
	var charge_before: float = float(p.ability_charge[0])
	await physics_frame
	p.input.ability_pressed = [true, false, false]
	await physics_frame
	p.input.ability_pressed = [false, false, false]
	await _frames(2)
	p.input.ability_held = [false, false, false]
	var fired: bool = float(p.ability_charge[0]) < charge_before or p.hold_button == 0 or p.snipe_button == 0 or float(p.ability_wait[0]) > 0.0
	_check(tools.weapon_in_hand(0) and not p.stowed and p.tool_dir == Vector2.ZERO and fired, "a rune's button with a tool swinging puts the weapon back in the hand, and the rune goes off")
	p.input.attack_held = false
	await _frames(90)
	g.queue_free()
	await _frames(3)


# --- A broken tile shows its real picture at once (version 140) -----------------------------

## Rock with open ground beside it and `deep` more tiles of plain, diggable rock behind it: [the tile, the way in].
func _deep_face(m: LandMap, deep: int, skip := 0) -> Array:
	for n in 60:
		var face := _face(m, LandMap.ROCK, false, n)
		if face.is_empty():
			return []
		var ok := true
		for k in range(1, deep + 1):
			var t: Vector2i = face[0] + Vector2i(face[1]) * k
			if m.kind(t.x, t.y) != LandMap.ROCK or m.fixed(t.x, t.y) or m.veil_at(t.x, t.y) >= 0:
				ok = false
		if ok:
			if skip == 0:
				return face
			skip -= 1
	return []


## Waits (in real time: the painting is on other threads) until every picture asked ahead for these tiles is done.
func _painted_ahead(g, tiles: Array) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		var done := true
		for t in tiles:
			var want: Dictionary = g.land._digs.get(t, {})
			if want.is_empty() or (g.land._dig_ready.get(t, {}) as Dictionary).size() != want.size():
				done = false
		if done:
			return true
		OS.delay_msec(3)
		await process_frame
	return false


## The tile breaks, exactly as a tool breaks it (tools.gd `_break`).
func _dig(g, t: Vector2i) -> void:
	g.map.dig(t.x, t.y)
	g.land.changed(t)
	g.land.dug_now(t)


## How many of the chunks a tile shows in do NOT show, now, exactly what painting them afresh gives. `only`: just
## these chunks (those painted ahead: a neighbouring chunk left out is painted the usual way, a moment later).
func _not_as_painted(g, tile: Vector2i, only: Array = []) -> int:
	var bad := 0
	var keys: Dictionary = LandView._chunks_of(tile)
	for key in keys:
		if not g.land.chunks.has(key) or g.land.chunks[key]["sprite"] == null or (not only.is_empty() and not only.has(key)):
			continue
		var at: Vector2i = keys[key]
		var f = g.map.frozen()
		f.hide_buried(at.x, at.y)
		var ore: Array = []
		var img: Image = Painter.paint(f, at.x, at.y, ore)
		if img.get_data() != (g.land.chunks[key]["sprite"] as Sprite2D).texture.get_image().get_data():
			bad += 1
	return bad


func _patches_on(g) -> int:
	var n := 0
	for key in g.land._patches:
		n += (g.land._patches[key] as Array).size()
	return n


func _key_of(t: Vector2i) -> int:
	return LandMap.chunk_key(floori(t.x / 16.0), floori(t.y / 16.0))


## Two tiles of plain rock side by side, within three tiles of a corner where four shown chunks meet: [a, b], or [].
func _corner_rock(g) -> Array:
	var m: LandMap = g.map
	for key in g.land.chunks:
		if g.land.chunks[key]["sprite"] == null:
			continue
		var at: Vector2i = g.land.chunks[key]["at"]
		var all := true
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var k := LandMap.chunk_key(at.x + d.x, at.y + d.y)
			if not g.land.chunks.has(k) or g.land.chunks[k]["sprite"] == null:
				all = false
		if not all:
			continue
		for dy in [14, 13, 15]:
			for dx in [13, 14]:
				var a := Vector2i(at.x * 16 + dx, at.y * 16 + dy)
				var b := a + Vector2i(1, 0)
				var ok := true
				for t in [a, b]:
					if m.kind(t.x, t.y) != LandMap.ROCK or m.fixed(t.x, t.y) or m.veil_at(t.x, t.y) >= 0:
						ok = false
				if ok:
					return [a, b]
	return []


## The Overseer's note on version 139: a broken tile left a hard-edged square of dug floor for about half a second,
## until the chunk was painted again. Now the chunk is painted with the tile dug while the tool still swings at it,
## and that picture goes up the moment the tile breaks.
func _dug_at_once() -> void:
	# (Version 142: these are the rules for a game without the land helper, whose painter is slow; with it, `_dug_quick`.)
	LandHelper.ON = false
	await _dug_slowly()
	LandHelper.ON = true
	await _dug_quick()


## With the land helper (version 142; Darren, 22 December: "ground uder rock just mined takes too long to load, its just
## blocks for a while"): a tile that breaks is in its real picture on that very tick, painted ahead or not, and no
## square of dug floor is ever laid over it.
func _dug_quick() -> void:
	if not LandHelper.quick():
		print("      (no land helper on this machine: the quick dig is not checked)")
		return
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var land = g.land
	var face := _deep_face(g.map, 7)
	await _stand(g, p, face[0], face[1])
	var worst := 0
	var squares := 0
	var wrong := 0
	for k in 7:
		var t: Vector2i = face[0] + Vector2i(face[1]) * k
		if k % 3 == 2:
			land.dig_ahead(t)                 # (one of them asked for ahead, and broken before its picture is here)
		var at := Time.get_ticks_usec()
		_dig(g, t)
		worst = maxi(worst, Time.get_ticks_usec() - at)
		squares += _patches_on(g)
		wrong += _not_as_painted(g, t, [_key_of(t)])
		if k % 2 == 0:
			await _frames(3)
	_check(squares == 0 and wrong == 0, "with the land helper seven tiles broken one after another each show their real picture on that tick, with no square (%d squares, %d wrong)" % [squares, wrong])
	print("      a tile breaking, its picture painted there and then: %.0f ms at most" % (worst / 1000.0))
	land.settle()
	await _frames(2)
	var after := 0
	for k in 7:
		after += _not_as_painted(g, face[0] + Vector2i(face[1]) * k)
	_check(after == 0, "and the neighbouring chunks follow (%d wrong)" % after)
	g.queue_free()
	await _frames(3)


func _dug_slowly() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	var land = g.land
	var face := _deep_face(m, 7)
	_check(not face.is_empty(), "there is a rock face with seven tiles of plain rock behind it")
	if face.is_empty():
		g.queue_free()
		await _frames(3)
		return
	var dir := Vector2i(face[1])
	var T: Array = []
	for k in 8:
		T.append(face[0] + dir * k)
	await _stand(g, p, T[0], face[1])
	var own := LandMap.chunk_key(floori(T[0].x / 16.0), floori(T[0].y / 16.0))
	# 1. Painted ahead and done before the tile breaks: its picture is up at once, there is no square, and the chunk
	# is not painted a second time.
	land.dig_ahead(T[0])
	_check(land._digs.has(T[0]), "a tile of rock can be painted ahead, as it will be when dug")
	_check(await _painted_ahead(g, [T[0]]), "(its picture is done)")
	var before: PackedByteArray = (land.chunks[own]["sprite"] as Sprite2D).texture.get_image().get_data()
	_check(m.is_rock(T[0].x, T[0].y) and _not_as_painted(g, T[0]) == 0, "nothing of it shows while the tile stands")
	var keys: Array = (land._digs[T[0]] as Dictionary).keys()      # (its own chunk, and a neighbour where there was room)
	_check(keys.has(own), "its own chunk is always among them")
	_dig(g, T[0])
	var again := 0
	for key in keys:
		if land._dirty.has(key) or land._asked.has(key):
			again += 1
	_check(_patches_on(g) == 0, "the moment the tile breaks no square of dug floor is laid over it (%d)" % _patches_on(g))
	_check((land.chunks[own]["sprite"] as Sprite2D).texture.get_image().get_data() != before, "the chunk shows a new picture on that very tick")
	_check(_not_as_painted(g, T[0], keys) == 0, "and it is exactly the picture that painting the chunk afresh gives")
	_check(again == 0, "so the chunk is not painted a second time (%d asked)" % again)
	# What stops you is made again at once too: you can walk in on the next tick.
	p.input.move = face[1]
	await _frames(24)
	p.input.move = Vector2.ZERO
	_check(Vector2i((p.global_position / TILE).floor()) == T[0], "and the way in is open at once (at %s, the tile is %s)" % [str(Vector2i((p.global_position / TILE).floor())), str(T[0])])
	# An older picture never takes a newer one's place.
	var up: PackedByteArray = (land.chunks[own]["sprite"] as Sprite2D).texture.get_image().get_data()
	land._show(own, Image.create_from_data(640, 640, false, Image.FORMAT_RGBA8, before), land.chunks[own]["light"], 0)
	_check((land.chunks[own]["sprite"] as Sprite2D).texture.get_image().get_data() == up, "a picture asked for before the one that is up is never put up over it")
	# 2. The land changed there in another way first: the picture is not used. The square stands in, as in version
	# 137, until the chunk is painted again.
	land.dig_ahead(T[1])
	_check(await _painted_ahead(g, [T[1]]), "(the next tile's picture is done)")
	land.changed(T[2])                      # (something else changed beside it: ore seen, a plant gathered)
	_dig(g, T[1])
	_check(_patches_on(g) == 1, "if the land changed there in another way first, the picture painted ahead is not used: the square of dug floor stands in (%d)" % _patches_on(g))
	await _frames(2)
	land.settle()
	await _frames(2)
	_check(_patches_on(g) == 0 and _not_as_painted(g, T[1]) == 0, "until the chunk is painted again, as before (%d squares left)" % _patches_on(g))
	# 3. Two tiles ahead (a pickaxe that breaks rock in one blow): the second is painted with the first dug too, before
	# the first breaks.
	land.dig_ahead(T[2])
	land.dig_ahead(T[3], [T[2]])
	_check(await _painted_ahead(g, [T[2], T[3]]), "(two tiles' pictures are done, the second with both dug)")
	_dig(g, T[2])
	var first_ok := _patches_on(g) == 0 and _not_as_painted(g, T[2], [_key_of(T[2])]) == 0
	_dig(g, T[3])
	_check(first_ok and _patches_on(g) == 0 and _not_as_painted(g, T[3], [_key_of(T[3])]) == 0, "two tiles painted ahead, the second with both dug: each shows its real picture as it breaks, with no square")
	# 4. A wrong guess: the tile behind was painted with the one in front dug, but the one in front still stands.
	land.dig_ahead(T[5], [T[4]])
	_check(await _painted_ahead(g, [T[5]]), "(a picture with two tiles dug is done)")
	_dig(g, T[5])
	_check(m.is_rock(T[4].x, T[4].y) and _patches_on(g) == 1, "a picture that has a tile dug which still stands is never used (%d squares)" % _patches_on(g))
	await _frames(2)
	land.settle()
	await _frames(2)
	_check(_patches_on(g) == 0 and _not_as_painted(g, T[5]) == 0, "(painted again, the tile in front still rock)")
	# 5. The switch off: version 137's square alone.
	LandView.DIG_NOW = false
	land.dig_ahead(T[4])
	var asked_off: bool = land._digs.has(T[4])
	_dig(g, T[4])
	_check(not asked_off and _patches_on(g) == 1, "with the switch off nothing is painted ahead and the square stands in, as in version 137")
	LandView.DIG_NOW = true
	await _frames(2)
	land.settle()
	await _frames(2)
	_check(_patches_on(g) == 0, "(and goes with the repaint)")
	# 6. The pickaxe asks by itself: at a swing's start for the rock in front, and once the next blow will break
	# that, for the tile behind it too.
	var face2 := _deep_face(m, 3, 1)
	_check(not face2.is_empty(), "(a second rock face)")
	if not face2.is_empty():
		var a: Vector2i = face2[0]
		var b: Vector2i = a + Vector2i(face2[1])
		await _stand(g, p, a, face2[1])
		tools.hold_tool(0, "pickaxe")
		await _frames(2)
		# (Version 141: the basic pickaxe's one slow swing breaks rock, so the tile behind is asked for at once. A
		# tile that will stand after the blow, ore under a basic pickaxe, is asked for alone until its last swing.)
		p.input.attack_held = true
		await _frames(4)
		var rec: Dictionary = land._digs.get(b, {})
		var both := not rec.is_empty()
		for key in rec:
			both = both and rec[key][2] == [a, b]
		_check(land._digs.has(a) and m.is_rock(a.x, a.y) and both, "a swing of the pickaxe that will break the rock asks, from its start, for that tile's picture as it will be and for the tile behind it, painted with both dug")
		p.input.attack_held = false
		await _swing_end(tools.hands[0])
		land.settle()
		land._digs.clear()
		land._dig_ready.clear()
		land._dig_order.clear()
		var was_need: int = int(Tools.NEED["rock"])
		Tools.NEED["rock"] = 3          # (as ore: two swings)
		var a2: Vector2i = b
		var b2: Vector2i = a2 + Vector2i(face2[1])
		await _stand(g, p, a2, face2[1])
		tools.hold_tool(0, "pickaxe")
		await _frames(2)
		p.input.attack_held = true
		await _frames(4)
		_check(land._digs.has(a2) and not land._digs.has(b2), "a swing that will leave the tile standing asks for that tile alone")
		for k in 120:
			await physics_frame
			if tools.hands[0].struck:
				break
		p.input.attack_held = false
		rec = land._digs.get(b2, {})
		both = not rec.is_empty()
		for key in rec:
			both = both and rec[key][2] == [a2, b2]
		_check(m.is_rock(a2.x, a2.y) and both, "after the blow that leaves it one blow from breaking, the tile behind it is asked for too, painted with both dug")
		await _swing_end(tools.hands[0])
		Tools.NEED["rock"] = was_need
		# The axe asks for nothing.
		land.settle()
		land._digs.clear()
		land._dig_ready.clear()
		land._dig_order.clear()
		tools.hold_tool(0, "axe")
		await _frames(2)
		await _work(p, 1)
		_check(tools.tool_of(0) == "axe" and land._digs.is_empty(), "the axe asks for nothing (%s)" % str(land._digs.keys()))
	# 7. THE JOBS NEVER FILL THE POOL OF THREADS. The engine's own work each tick waits for the same pool: with every
	# thread painting ahead the game stood still 0.3 to 0.5 s as a tile broke near a chunk's corner (seen filming the
	# tunnel in a window at real speed, on four cores).
	land.settle()
	await _frames(2)
	var threads := LandView.pool_threads()
	var cap := LandView.dig_cap()
	var low := LandView.low_threads(threads)
	_check(cap + low <= maxi(threads - 1, 1), "painting ahead at high priority and every low-priority job together always leave the game a thread (%d and %d of %d)" % [cap, low, threads])
	var corner := _corner_rock(g)
	_check(not corner.is_empty(), "(two tiles of rock by a corner where four shown chunks meet)")
	if not corner.is_empty():
		var a: Vector2i = corner[0]
		var b: Vector2i = corner[1]
		land.dig_ahead(a)
		land.dig_ahead(b, [a])
		var high := 0
		for id in land._dig_tasks:
			if bool(land._dig_tasks[id]):
				high += 1
		var rec_a: Dictionary = land._digs.get(a, {})
		var rec_b: Dictionary = land._digs.get(b, {})
		_check(LandView._chunks_of(a).size() == 4 and rec_a.has(_key_of(a)) and rec_b.has(_key_of(b)), "a tile that shows in four chunks, and the tile behind it: each one's own chunk is always painted ahead")
		_check(high <= cap and high == land._dig_high and (cap == 0 or high >= 1), "never more than %d of those jobs at high priority (%d of %d jobs)" % [cap, high, land._dig_tasks.size()])
		var others := rec_a.size() + rec_b.size() - 2
		_check(others <= maxi(low - 1, 0), "and of the neighbouring chunks only as many as leave a low-priority thread free (%d of %d)" % [others, LandView._chunks_of(a).size() + LandView._chunks_of(b).size() - 2])
		# The usual repaints leave that thread too, while pictures are painted ahead.
		for key in LandView._chunks_of(a):
			land._dirty[key] = true
		land._renew()
		_check(land._asked.size() <= maxi(low - 1, 1) and land._dirty.size() >= 4 - maxi(low - 1, 1), "while pictures are painted ahead, the usual repaints leave one low-priority thread for them (%d asked, %d waiting)" % [land._asked.size(), land._dirty.size()])
		_check(await _painted_ahead(g, [a, b]), "(those pictures are done)")
		await _frames(3)
		_check(land._dig_tasks.is_empty() and land._dig_high == 0, "a job that is done gives its place back (%d jobs kept, %d high)" % [land._dig_tasks.size(), land._dig_high])
		land.settle()
		_check(land._dirty.is_empty() and land._asked.is_empty(), "(the chunks kept waiting are painted, once there is room)")
		land.dig_ahead(a)
		_check(await _painted_ahead(g, [a]), "(painted ahead again: the land was painted since)")
		var ahead: Array = (land._digs[a] as Dictionary).keys()
		_dig(g, a)
		_check(_patches_on(g) == 0 and _not_as_painted(g, a, ahead) == 0, "the corner tile breaks: its picture is up at once, with no square")
		await _frames(2)
		land.settle()
		await _frames(2)
		_check(_not_as_painted(g, a) == 0, "and a neighbouring chunk that was not painted ahead is painted the usual way, a moment later")
		# A ROCKSLIDE'S PICTURES KEEP TO THE SAME RULE (version 141). Its chunks are painted while its dust falls
		# (`paint_ahead`); until now every one went at high priority, and over a corner of four chunks that was the
		# whole pool on four cores (timed in a window at real speed: a dozen frames of 50 to 100 ms in a row).
		var four: Dictionary = LandView._chunks_of(a)
		land.paint_ahead([[a, LandMap.ROCK]])
		_check(land._ahead_jobs.size() == 4 and land._ahead_high == mini(cap, 4), "a rockslide over that corner has its four chunks painted ahead, only %d of them at high priority (%d)" % [cap, land._ahead_high])
		land.dig_ahead(b)
		high = 0
		for id in land._dig_tasks:
			if bool(land._dig_tasks[id]):
				high += 1
		_check(high + land._ahead_high <= cap and (land._digs.get(b, {}) as Dictionary).has(_key_of(b)), "a tile swung at meanwhile is still painted ahead, and does not take the count over it (%d and %d of %d)" % [high, land._ahead_high, cap])
		var asks := {}
		for key in four:
			asks[key] = int(land.chunks[key].get("ask", 0))
		land.show_ahead()
		var newer := true
		for key in four:
			if int(land.chunks[key].get("ask", 0)) <= int(asks[key]):
				newer = false
		_check(land._ahead_jobs.is_empty() and land._ahead_high == 0 and newer, "when the rock lands every one of the four pictures is up, whichever priority it was painted at")
		LandView.AHEAD_CAP = false
		land.paint_ahead([[a, LandMap.ROCK]])
		_check(land._ahead_high == 4, "(the switch for timing it the old way: all four at high priority)")
		LandView.AHEAD_CAP = true
		land.show_ahead()
		# (No rock fell: the land as it is, painted again.)
		for key in four:
			land._dirty[key] = true
		land.settle()
		await _frames(2)
		_check(_not_as_painted(g, a) == 0, "(the land as it is again)")
	# 8. A picture asked for the same tile with other tiles dug is never taken for the one waited for.
	var own7 := _key_of(T[7])
	land.dig_ahead(T[7], [T[6]])            # (painted with the tile in front dug too)
	var wrong := int(land._digs[T[7]][own7][3])
	land.dig_ahead(T[7])                    # (asked again with the tile in front standing: another job)
	var right := int(land._digs[T[7]][own7][3])
	_dig(g, T[7])                           # (at once: neither picture can be done)
	_check(wrong != right and land._dig_due.has(own7) and int(land._dig_due[own7][2]) == right, "a tile that breaks before its picture is done waits for that very job's picture")
	var shown: PackedByteArray = (land.chunks[own7]["sprite"] as Sprite2D).texture.get_image().get_data()
	var other := Image.create(640, 640, false, Image.FORMAT_RGBA8)
	other.fill(Color(1, 0, 1))
	land._mutex.lock()
	land._dig_done.append([T[7], own7, other, land.chunks[own7]["light"], wrong])
	land._mutex.unlock()
	land._dig_out += 1
	land._take_digs()
	_check((land.chunks[own7]["sprite"] as Sprite2D).texture.get_image().get_data() == shown and land._dig_due.has(own7), "the other job's picture, done first, is not put up in its place")
	land.settle()
	await _frames(2)
	_check(_patches_on(g) == 0 and _not_as_painted(g, T[7]) == 0, "(the right one comes, and is exactly a fresh paint)")
	land.settle()
	g.queue_free()
	await _frames(3)


# --- Mining ore ----------------------------------------------------------------------------

func _shown(m: LandMap, v: Dictionary) -> int:
	var n := 0
	for px: Vector2i in v["px"]:
		if m.vein_shows(v, px):
			n += 1
	return n


func _mining() -> void:
	for pair in [[LandMap.TIN, "tin_ore"], [LandMap.COPPER, "copper_ore"]]:
		var g = _game(77)
		await _frames(5)
		var p = g.players[0]
		var tools = g.tools
		var m: LandMap = g.map
		# The nearest tile of it with open ground beside it whose own part of the seam shows (a seam need not cross
		# every tile of its cluster: since version 94 the nearest copper is out at the Old Quarry, a different cluster).
		var face: Array = []
		var tile := Vector2i(-1, -1)
		var vein := {}
		var all := 0
		var mine := 0                # the pixels of the seam that belong to this tile
		for skip in 12:
			face = _face(m, int(pair[0]), false, skip)
			if face.is_empty():
				break
			tile = face[0]
			vein = {}
			for v in m.veins:
				if (v["set"] as Dictionary).has(tile):
					vein = v
			if vein.is_empty():
				continue
			all = (vein["px"] as Dictionary).size()
			mine = 0
			for px: Vector2i in vein["px"]:
				var t := Vector2i(px.x >> 4, px.y >> 4)
				if t == tile or (not (vein["set"] as Dictionary).has(t) and (vein["own"] as Dictionary).get(px, t) == tile):
					mine += 1
			if mine > 0:
				break
		_check(not face.is_empty(), "there is %s with open ground beside it" % LandMap.NAMES[int(pair[0])])
		if face.is_empty():
			g.queue_free()
			continue
		_check(_shown(m, vein) == all and mine > 0, "before mining the whole seam is there (%d pixels, %d of them this tile's)" % [all, mine])
		await _stand(g, p, tile, face[1])
		tools.hold_tool(0, "pickaxe")
		var chunk := LandMap.chunk_key(floori(tile.x / 16.0), floori(tile.y / 16.0))
		var before: Image = (g.land.chunks[chunk]["sprite"] as Sprite2D).texture.get_image()
		var need := int(Tools.NEED[Tools.TILE_NAME[int(pair[0])]])
		var swings := int(Tools.plan(need)[0])
		_check(need == 3 and swings == 2, "ore took three quick blows: it takes two swings now (%d), one more than rock" % swings)
		await _blows(g, p, swings - 1)
		_check(m.kind(tile.x, tile.y) == int(pair[0]) and tools.bag_of(0).count(str(pair[1])) == 0, "ore stands after the swing that digs rock")
		await _blows(g, p, 1)
		_check(m.kind(tile.x, tile.y) == LandMap.FLOOR, "%d swings mine a tile of %s" % [swings, LandMap.NAMES[int(pair[0])]])
		_check(tools.bag_of(0).count(str(pair[1])) == 1 and int(Tools.TILE_GIVES[int(pair[0])][1]) == 1 and tools.bag_of(0).count("stone") == 0, "and one %s goes in the bag, not stone (one for each piece of vein: version 93)" % str(pair[1]).replace("_", " "))
		_check(_shown(m, vein) == all - mine, "the mined tile's own part of the seam is gone and the rest stays (%d of %d left)" % [_shown(m, vein), all])
		_check((vein["px"] as Dictionary).size() == all, "and the seam is not worked out again")
		await _frames(3)
		g.land.settle()
		var after: Image = (g.land.chunks[chunk]["sprite"] as Sprite2D).texture.get_image()
		_check(before.get_data() != after.get_data(), "the land is painted again where the ore was")
		g.queue_free()
		await _frames(3)


# --- Felling pines, breaking boulders -------------------------------------------------------

func _felling() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	var pine := _thing(m, "pine_")
	_check(not pine.is_empty(), "there is a pine with room to stand beside it")
	p.global_position = _beside(pine)
	p.input.stick_aim = Vector2.RIGHT
	g.rig.snap()
	await _frames(4)
	g.land.settle()
	_check(p.global_position.distance_to(_beside(pine)) < 6.0, "you can stand beside it")
	var n_things := m.things.size()
	# The pickaxe does not fell.
	await _press(p, "tool_next_pressed")
	await _work(p, 6)
	_check(m.things.has(pine) and tools.bag_of(0).count("wood") == 0, "the pickaxe does not fell a pine")
	await _press(p, "tool_next_pressed")
	_check(tools.tool_of(0) == "axe", "the axe is picked by hand")
	var chops := int(Tools.plan(int(Tools.NEED["pine"]))[0])
	_check(int(Tools.NEED["pine"]) == 5 and chops == 3, "a pine took five quick blows: it takes three swings now (%d)" % chops)
	await _blows(g, p, chops - 1)
	_check(m.things.has(pine), "a pine stands until the last blow")
	p.input.attack_held = true
	for i in 90:
		if m.things.has(pine):
			await _frames(1)
	await _frames(100)                  # (and the button held on, a swing or two more)
	_check(not m.things.has(pine), "%d swings of the axe fell a pine" % chops)
	_check(tools.bag_of(0).count("wood") == 3, "and three wood go in the bag (%d)" % tools.bag_of(0).count("wood"))
	var stump := {}
	for t in m.things:
		if Tools.is_stump(str(t["n"])) and int(t["x"]) == int(pine["x"]) and int(t["y"]) == int(pine["y"]):
			stump = t
	_check(not stump.is_empty() and m.things.size() == n_things, "its stump is left where it stood")
	# Version 138: the stump is the felled tree's own (cut from that tree's trunk), turned the way the tree was.
	var own: String = Tools.stump_of(str(pine["n"]))
	_check(not stump.is_empty() and str(stump["n"]) == own and bool(stump.get("f", false)) == bool(pine.get("f", false)), "and it is that tree's own stump, turned the way the tree stood (%s for %s)" % [str(stump.get("n", "")), str(pine["n"])])
	_check(m.gone.has(LandMap.thing_key(pine)) and m.added.has(stump), "the map remembers the pine went and the stump came, for the world save")
	_check(Painter.things.has(own) and not stump.is_empty() and g.land.sprite_of(stump) != null, "the stump is drawn")
	_check(tools.hands[0].swing >= 0.0 and tools.wear.is_empty(), "whoever goes on holding the button does not strike its stump")
	for i in 60:                        # (let go as a swing begins, its blow still to come)
		if tools.hands[0].swing > 0.1:
			await _frames(1)
	p.input.attack_held = false
	await _frames(60)
	_check(tools.hands[0].swing < 0.0 and tools.wear.is_empty() and m.things.has(stump), "nor does the swing still going on when they let go")
	# A boulder breaks up under the pickaxe.
	var rock := _thing(m, "boulder_")
	_check(not rock.is_empty(), "there is a boulder with room to stand beside it")
	if not rock.is_empty():
		p.global_position = _beside(rock)
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		await _work(p, 5)
		_check(m.things.has(rock), "the axe does not break a boulder")
		await _press(p, "tool_prev_pressed")
		await _work(p, int(Tools.NEED["boulder"]))
		_check(not m.things.has(rock) and tools.bag_of(0).count("stone") == 2, "%d blows of the pickaxe break a boulder into two stone (%d)" % [int(Tools.NEED["boulder"]), tools.bag_of(0).count("stone")])
		p.input.move = Vector2.RIGHT
		await _frames(40)
		p.input.move = Vector2.ZERO
		_check(p.global_position.x > float(rock["x"]) * 2.0 - 4.0, "and you can walk where it was")
	await _regrow(g, pine, stump)
	await _dug_out(g, pine)
	g.queue_free()
	await _frames(3)


# --- The approved felling (version 138) ----------------------------------------------------

## A drawn pixel of a sprite at a place in the sprite's own pixels (clear where it has none): its picture's region of
## its sheet, mirrored as the sprite is.
func _pixel_of(s: Sprite2D, sheet: Image, at: Vector2i) -> Color:
	var tex := s.texture as AtlasTexture
	var r := Rect2i(tex.region)
	var q := at - Vector2i(s.offset)
	if q.x < 0 or q.y < 0 or q.x >= r.size.x or q.y >= r.size.y:
		return Color(0, 0, 0, 0)
	if s.flip_h:
		q.x = r.size.x - 1 - q.x
	return sheet.get_pixel(r.position.x + q.x, r.position.y + q.y)


## The trunk's drawn pixels, in the sprite's own pixels: the 20 rows above its foot, 20 pixels each way.
func _trunk(s: Sprite2D, sheet: Image, foot: Vector2i) -> Dictionary:
	var out := {}
	for dy in 20:
		for dx in range(-20, 21):
			var at := foot + Vector2i(dx, -dy)
			var c := _pixel_of(s, sheet, at)
			if c.a > 0.0:
				out[at] = c
	return out


## THE APPROVED FELLING (version 138, Darren 22 December: "Tree is fine"; the art thread's approved_felling): each
## painted tree shakes and falls in its own pictures, foot on its own foot, mirrored where it stands mirrored, in the
## snow too, and leaves its own stump.
func _approved_felling() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	var land = g.land
	var pieces: Dictionary = Painter.Painted.pieces
	_check(tools.fell_sheet != null and not tools.fell.is_empty(), "the approved felling pictures are loaded")
	var missing: Array = []
	for tree in ["pine", "pine_b", "rowan"]:
		for snow in ["", "_snow"]:
			for fr in ["shake_r", "shake_l"]:
				if tools._fell_texture("%s%s_%s" % [tree, snow, fr]) == null:
					missing.append("%s%s_%s" % [tree, snow, fr])
			for side in ["r", "l"]:
				for k in 6:
					if tools._fell_texture("%s%s_fall_%s%d" % [tree, snow, side, k]) == null:
						missing.append("%s%s_fall_%s%d" % [tree, snow, side, k])
	_check(missing.is_empty(), "every painted tree has its two shake and twelve fall pictures, in the snow too (%s)" % str(missing))
	var shake_ms: Array = (tools._fell_ms("shake_ms", Tools.FELL_SHAKE_MS) as Array).map(func(v): return int(v))
	var fall_ms: Array = (tools._fell_ms("fall_ms", Tools.FELL_FALL_MS) as Array).map(func(v): return int(v))
	_check(shake_ms == [50, 60] and fall_ms == [70, 70, 70, 60, 60, 110], "at the art thread's times: 50 and 60 ms a shake, 70, 70, 70, 60, 60, 110 ms the fall (%s, %s)" % [str(shake_ms), str(fall_ms)])
	# Each tree's own stump: a piece of the painted sheet, never wider than its tree, its snowy picture the same size.
	for tree in ["pine", "pine_b", "rowan"]:
		var st: String = "stump_" + str(tree)
		var ok: bool = pieces.has(st) and pieces.has(st + "_snow") and pieces.has(tree)
		_check(ok and int(pieces[st]["rect"][2]) <= int(pieces[tree]["rect"][2]) and (pieces[st]["rect"] as Array).slice(2) == (pieces[st + "_snow"]["rect"] as Array).slice(2) and pieces[st]["foot"] == pieces[st + "_snow"]["foot"],
				"the %s has its own stump, no wider than the tree, plain and snowy alike (%s)" % [tree, str(pieces.get(st, {}))])
		_check(Painter._piece_for(st) == st and Painter.things.has(st) and Painter.art.get(st, {}).get("piece", "") == st and st in LandMap.ADDABLE, "and the land can stand it and a world save can hold it")
	_check(Tools.stump_of("pine_0") == "stump_pine" and Tools.stump_of("pine_1") == "stump_pine_b" and Tools.stump_of("rowan_0") == "stump_rowan", "a felled pine, the other pine and a rowan each leave their own (%s, %s, %s)" % [Tools.stump_of("pine_0"), Tools.stump_of("pine_1"), Tools.stump_of("rowan_0")])
	Painter.Painted.ON = false
	_check(Tools.stump_of("pine_0") == "pine_stump", "in the old look a felled pine still leaves the old stump")
	Painter.Painted.ON = true
	# One standing tree of each sort, as it stands and mirrored: its shake and its fall.
	var sheet_trees: Image = Art.image("res://art/highlands/painted/objects.png")
	var sheet_fell: Image = Art.image("res://art/highlands/painted/felling.png")
	# (The land is made with every tree as drawn; a mirrored one is tried by turning one round where it stands.)
	var seen := {}
	var tries: Array = []
	for t in m.things:
		var pc0 := str(Painter.Painted.piece_of.get(str(t["n"]), ""))
		if pc0 in ["pine", "pine_b", "rowan"] and not tries.any(func(e): return e[1] == pc0):
			tries.append([t, pc0, false])
			tries.append([t, pc0, true])
	for e in tries:
		var t: Dictionary = e[0]
		var name := str(t["n"])
		var pc := str(e[1])
		var flip := bool(e[2])
		var id := "%s/%s" % [pc, "mirrored" if flip else "as drawn"]
		var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
		t["f"] = flip
		land.things_changed(Vector2(float(t["x"]), float(t["y"])))
		p.global_position = foot + Vector2(-40, 0)
		g.rig.snap()
		await _frames(4)
		land.settle()
		var s: Sprite2D = land.sprite_of(t)
		if s == null or bool(s.get_meta("snow", false)) or s.flip_h != flip:
			continue
		seen[id] = true
		var own := s.texture
		var own_off := s.offset
		# (Where the tree's foot is in the sprite's own pixels: under its origin, the sorting lift taken back.)
		var at := Vector2i(0, int(land.SORT_BIAS / land.UNIT))
		var trunk := _trunk(s, sheet_trees, at)
		_check(trunk.size() > 200, "%s: its trunk is drawn over its foot (%d pixels)" % [id, trunk.size()])
		# A blow from the left: it leans right first (a mirrored tree shows the other picture, mirrored), then left.
		for from_left in [true, false]:
			tools._shake(t, foot + Vector2(-30.0 if from_left else 30.0, 0))
			var first := "r" if from_left != flip else "l"
			var second := "l" if first == "r" else "r"
			var how := "from the left" if from_left else "from the right"
			_check(s.texture == tools._fell_texture("%s_shake_%s" % [pc, first]), "%s, struck %s: the approved shake_%s picture first" % [id, how, first])
			var same := 0
			for q in trunk:
				if _pixel_of(s, sheet_fell, q) == trunk[q]:
					same += 1
			_check(same == trunk.size(), "%s, struck %s: its trunk does not move a pixel in the shake (%d of %d)" % [id, how, same, trunk.size()])
			await _frames(4)
			_check(s.texture == tools._fell_texture("%s_shake_%s" % [pc, second]), "%s, struck %s: then shake_%s" % [id, how, second])
			same = 0
			for q in trunk:
				if _pixel_of(s, sheet_fell, q) == trunk[q]:
					same += 1
			_check(same == trunk.size(), "%s, struck %s: nor in the second picture (%d of %d)" % [id, how, same, trunk.size()])
			await _frames(8)
			_check(s.texture == own and s.offset == own_off and is_zero_approx(s.skew), "%s, struck %s: then the tree as it stood" % [id, how])
		# The fall: the six pictures on a copy of its own, away from the feller, on the stump the land puts down.
		var before: int = land.world.get_child_count()
		var out: Array = tools._fell(t, foot + Vector2(-30, 0))
		var side := "r" if not flip else "l"
		var copy: Sprite2D = land.world.get_child(land.world.get_child_count() - 1) if land.world.get_child_count() == before + 1 else null
		_check(copy != null and copy.texture == tools._fell_texture("%s_fall_%s0" % [pc, side]) and copy.flip_h == flip, "%s, felled from the left: the approved fall_%s pictures on a copy of its own" % [id, side])
		_check(out.size() == 2 and is_equal_approx(float(out[1]), 0.44) and float(out[0].x) > foot.x, "%s: it comes down to the right in 0.44 s (%s)" % [id, str(out)])
		if copy != null:
			# The cut end of the falling tree starts on the stump: the first fall picture's lowest drawn row is within
			# a few pixels of the stump's top, over the foot.
			var stump_name: String = Tools.stump_of(name)
			var cut_y := -int(pieces[stump_name]["foot"][1])       # the stump's top row, from the foot
			var low := -9999
			for dy in range(0, 60):
				for dx in range(-30, 31):
					if _pixel_of(copy, sheet_fell, at + Vector2i(dx, -dy)).a > 0.0 and low == -9999:
						low = -dy
			_check(low != -9999 and absi(low - cut_y) <= 8, "%s: the falling tree starts at the cut, on its stump (lowest row %d, the stump's top %d)" % [id, low, cut_y])
			var shown := {}
			for k in 30:
				shown[copy.texture] = true
				await _frames(1)
				if not is_instance_valid(copy):
					break
			_check(shown.size() == 6, "%s: all six fall pictures are shown (%d)" % [id, shown.size()])
			await _frames(12)
			_check(not is_instance_valid(copy), "%s: and the fallen crown is gone after its short fade" % id)
	_check(seen.size() == 6, "a pine, the other pine and a rowan were tried, as drawn and mirrored (%s)" % str(seen.keys()))
	g.queue_free()
	await _frames(3)


## Version 142 (Darren, 22 December: "tools dont show in hand untill swinging"): a tool picked on the bar is in the hands
## all the time, standing and walking, and gone with the weapon. Version 172 (the art thread's carried tools): low at the
## side in whole pictures, a row a facing standing, and three more of the walk's own steps; and the shovel like the rest.
func _held_tools(g, p, tools) -> void:
	tools.bag_of(0).add("shovel", 1)
	await _frames(2)
	var start: Vector2 = p.global_position
	for tool in ["pickaxe", "axe", "mallet", "shovel"]:
		if tool == "shovel":
			await _slot(p, tools.hotbar_slot(0, "shovel"))
		else:
			tools.hold_tool(0, tool)
		p.input.move = Vector2.ZERO
		await _frames(4)
		var tex: Texture2D = Art.texture("body/tools/man_basic_%s_carry.png" % tool)
		var good := tex != null
		var rows: Array = []
		for way in [[Vector2.DOWN, 0], [Vector2.RIGHT, 1], [Vector2.UP, 2], [Vector2.LEFT, 1]]:
			p.input.stick_aim = way[0]
			await _frames(4)
			var b: Dictionary = p._body_now()
			rows.append(int((b.get("src", Rect2()) as Rect2).position.y) / 122)
			good = good and str(b.get("anim", "")) == "tool" and b.get("tex") == tex and not b.has("layers") and rows[-1] == way[1]
		_check(good and bool(p.tool_look.get("rest", false)), "standing with the %s picked, it is in the hand, whichever way you face (rows %s)" % [tool, str(rows)])
		var stood := await _columns(p, Vector2.ZERO, 70, 1 if p.facing in ["left", "right"] else 0)
		_check(stood.size() == 8, "%s: standing, all eight pictures are shown (%d)" % [tool, stood.size()])
		var steps := await _columns(p, Vector2.RIGHT, 40, 4)
		steps.merge(await _columns(p, Vector2.LEFT, 40, 4))
		p.input.move = Vector2.ZERO
		_check(steps.size() == 8, "%s: walking, it goes along with the walk's 8 steps (%d)" % [tool, steps.size()])
	tools.hold_weapon(0)
	await _frames(3)
	_check(p.tool_look.is_empty() and str(p._body_now().get("anim", "")) != "tool", "with the weapon picked again no tool shows")
	_no_loose_hand()
	p.global_position = start
	p.reset_physics_interpolation()
	await _shovel_digs(p, tools)


## No loose hand beside anybody (Darren, 30 December 2026: "that little hand dot is still there randomly on some fix
## it"): the bodies have their own two, so the game draws no fist of its own, whatever is in the hand; and the walking
## legs under a swing are the ones without what was left of a hand by the hip.
func _no_loose_hand() -> void:
	var fists: Array = []
	for f in ["res://scripts/player.gd", "res://scripts/highlands/tools.gd"]:
		for word in ["new_fist", "body/hand.png"]:
			if FileAccess.get_file_as_string(f).contains(word):
				fists.append("%s: %s" % [f.get_file(), word])
	_check(fists.is_empty(), "no loose fist is drawn beside a body (%s)" % ", ".join(fists))
	var was := Art.texture("body/hand/man_legs.png").get_image()
	var now := Art.texture("body/hand/man_legs_clean.png").get_image()
	var out := 0
	var wrong := 0
	for y in was.get_height():
		for x in was.get_width():
			var a := was.get_pixel(x, y)
			var b := now.get_pixel(x, y)
			if a.a > 0.0 and b.a == 0.0:
				out += 1
				wrong += 0 if y < 62 and x % 96 < 46 else 1
			elif a.a != b.a or (a.a > 0.0 and a != b):
				wrong += 1
	var books: Array = ["body/tools/stride.json", "body/hand/stride.json"].map(func(f): return str(Art.json(f)["bodies"]["man"]["legs"]["file"]).get_file())
	_check(out == 17 and wrong == 0 and books == ["man_legs_clean.png", "man_legs_clean.png"], "the walking legs are without the %d loose pixels by the hip, and no other pixel changed (%d)" % [out, wrong])
	# Walking down with a tool, the far arm is behind the body on these steps: no scrap of its hand by the hip. (A handle
	# may lie across that spot, so it is his own skin's colours that are looked for.)
	var steps := {"man": [2, 3, 6], "woman": [2, 6]}
	var skin := {"man": ["b98767", "8c6750", "785745"], "woman": ["d8a078", "b07850", "7f5a46"]}
	var scraps: Array = []
	var sheets := 0
	for who in steps:
		for tool in Art.json("body/tools/carry.json")["tools"]:
			var img := Art.texture("body/tools/%s_%s_carry.png" % [who, tool]).get_image()
			sheets += 1
			for step in steps[who]:
				for k in 5 * 11:
					var px := img.get_pixel(step * 128 + 71 + k % 5, 3 * 122 + 73 + k / 5)
					if px.a > 0.0 and px.to_html(false) in skin[who]:
						scraps.append("%s %s step %d" % [who, tool, step])
						break
	_check(sheets == 32 and scraps.is_empty(), "walking down with a tool, no scrap of a hand beside the hip on any step (%d sheets; %s)" % [sheets, ", ".join(scraps)])


## Which of a sheet's columns are shown in so many ticks with the stick this way, all of them in this row.
func _columns(p, way: Vector2, ticks: int, row: int) -> Dictionary:
	p.input.move = way
	await _frames(6)
	var out := {}
	for k in ticks:
		await physics_frame
		var src: Rect2 = p._body_now().get("src", Rect2())
		if roundi(src.position.y / 122.0) == row:
			out[int(src.position.x / 128.0)] = true
	return out


## The shovel digs with the attack button, standing still (version 172, Darren: "cant ad shovel to hotbar").
func _shovel_digs(p, tools) -> void:
	await _slot(p, tools.hotbar_slot(0, "shovel"))
	p.input.stick_aim = Vector2.RIGHT
	await _frames(4)
	var from: Vector2 = p.global_position
	p.input.attack_held = true
	p.input.move = Vector2.RIGHT
	var cols := {}
	var chips := 0
	for k in 46:
		await physics_frame
		if p.tool_look.get("tex") == Art.texture("body/tools/man_basic_shovel.png"):
			cols[int((p._body_now()["src"] as Rect2).position.x / 128.0)] = true
		chips = maxi(chips, tools.chips.size())
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	_check(cols.size() == 8 and chips >= 5 and p.current_step < 0, "the attack button digs with it: the whole move, earth flying, no weapon swung (%d pictures)" % cols.size())
	_check(p.global_position.distance_to(from) < 14.0, "standing still while you dig (%.0f)" % p.global_position.distance_to(from))
	await _frames(60)
	_check(tools.hands[0].shovel.t < 0.0 and p.tool_look.has("carry"), "let go, it is carried again")
	tools.hold_weapon(0)
	tools.bag_of(0).take("shovel", 1)
	await _frames(3)


## Felled trees grow back (version 133, Darren: "allow trees to regrow after 3 night cycles but when player is off
## screen"): after TREE_NIGHTS days and nights of play, only where nobody can see, as they stood; saved with the world.
## THE APPROVED TOOL MOVES (version 139; Darren, 19 December 2026: "all tools have no animation"; 22 December, of the
## art thread's frames: "that's great for the axe and pick"): while a tool swings the man and the woman are drawn from
## the approved sheets, the frames by the swing's own clock, the blow on the hit's frame; and, Claude's, on walking legs
## while the body really moves.
func _approved_moves() -> void:
	var book: Dictionary = Tools.moves()
	var ms: Array = book.get("ms", [])
	_check(int(book.get("frames", 0)) == 8 and int(book.get("hit", 0)) == 5 and ms.size() == 8 and book.get("bodies", []) == ["man", "woman"] and book.get("cell", []) == [128.0, 122.0],
		"the approved moves' book is read: 8 frames, the hit on frame 5, the man and the woman (%s frames, hit %s, %s)" % [str(book.get("frames")), str(book.get("hit")), str(book.get("bodies"))])
	# Every sheet, and the same frames without their legs beside it.
	var missing: Array = []
	for body in book.get("bodies", []):
		for tool in book.get("tools", []):
			for end in ["", "_up"]:
				var tex: Texture2D = Art.texture("body/tools/%s_%s%s.png" % [body, tool, end])
				if tex == null or tex.get_size() != Vector2(8 * 128, 3 * 122):
					missing.append("%s_%s%s" % [body, tool, end])
	_check((book.get("tools", []) as Array).size() == 9 and missing.is_empty(), "each of the 18 approved sheets and its legless twin is there, 8 frames by 3 rows of 128 x 122 (missing: %s)" % str(missing))
	_check(Tools.move_sheet("man", "pickaxe", "tin") == "body/tools/man_tin_pickaxe" and Tools.move_sheet("woman", "axe", "bronze") == "body/tools/woman_bronze_axe"
		and Tools.move_sheet("man", "mallet", "bronze") == "body/tools/man_basic_mallet" and Tools.move_sheet("nobody", "pickaxe", "basic") == "",
		"a tool's sheet is its body's and its make's, the basic one where the make has none (the mallet), and a body the book does not know has none (%s, %s, '%s')" % [
			Tools.move_sheet("man", "pickaxe", "tin"), Tools.move_sheet("man", "mallet", "bronze"), Tools.move_sheet("nobody", "pickaxe", "basic")])
	# The legless twin is the approved frame with pixels taken out below the waist, and nothing else.
	var stride: Dictionary = Art.json(Tools.MOVE_STRIDE)
	for pair in [["man", "basic_pickaxe"], ["woman", "bronze_axe"]]:
		var whole: Image = Art.image(Art.ART_DIR + "body/tools/%s_%s.png" % pair)
		var up: Image = Art.image(Art.ART_DIR + "body/tools/%s_%s_up.png" % pair)
		whole.convert(Image.FORMAT_RGBA8)
		up.convert(Image.FORMAT_RGBA8)
		var a := whole.get_data()
		var b := up.get_data()
		var changed := 0
		var wrong := 0
		var high := 0
		var least := 1000000
		var waists: Array = stride.get("bodies", {}).get(pair[0], {}).get("at", [])
		for row in 3:
			for f in 8:
				var gone := 0
				var waist := int(waists[row][f][1]) if waists.size() == 3 else 0
				for y in 122:
					var at := ((row * 122 + y) * 1024 + f * 128) * 4
					for x in 128:
						var i := at + x * 4
						if a[i + 3] == b[i + 3] and a[i] == b[i] and a[i + 1] == b[i + 1] and a[i + 2] == b[i + 2]:
							continue
						gone += 1
						if b[i + 3] != 0:
							wrong += 1
						if y < waist:
							high += 1
				changed += gone
				least = mini(least, gone)
		_check(wrong == 0 and high == 0 and least >= 100, "%s's %s without legs is the approved sheet with only leg pixels taken out: %d in all, at least %d a frame, none above the waist (%d), none changed to something else (%d)" % [
			pair[0], pair[1], changed, least, high, wrong])
	# The frames by the swing's own clock: every frame shows, in order, the hit's frame from the tick the blow lands.
	var at_strike := Tools.strike_at()
	var seen: Array = []
	var back := false
	for k in int(ceil(Tools.SWING * 60.0)):
		var f := Tools.move_frame(float(k) / 60.0, false)
		if not seen.is_empty() and f < int(seen[-1]):
			back = true
		if seen.is_empty() or f != int(seen[-1]):
			seen.append(f)
	_check(seen == [0, 1, 2, 3, 4, 5, 6, 7] and not back, "from rest a swing shows all 8 frames in order at 60 ticks a second (%s)" % str(seen))
	_check(Tools.move_frame(at_strike - 0.001, false) == 4 and Tools.move_frame(at_strike, false) == 5 and Tools.move_frame(Tools.SWING - 0.001, false) == 7 and Tools.move_frame(Tools.SWING + 1.0, false) == 7,
		"the frame before the hit shows until the blow lands, the hit's frame from that moment, and the last frame to the swing's end")
	var chain: Array = []
	for k in int(ceil(Tools.SWING * 60.0)):
		var f := Tools.move_frame(float(k) / 60.0, true)
		if chain.is_empty() or f != int(chain[-1]):
			chain.append(f)
	_check(chain == [1, 2, 3, 4, 5, 6, 7], "a swing that follows on at once leaves out the readying frame (%s)" % str(chain))
	# At the art's own pace (the lab can set it) each frame shows for its own time.
	var was := [Tools.SWING, Tools.STRIKE]
	Tools.SWING = float(book.get("length_ms", 800)) / 1000.0
	Tools.STRIKE = float(book.get("hit_at_ms", 450)) / 1000.0
	var own := true
	var start := 0.0
	for k in ms.size():
		var end := start + float(ms[k]) / 1000.0
		if Tools.move_frame(start + 0.001, false) != k or Tools.move_frame(end - 0.001, false) != k:
			own = false
		start = end
	_check(own, "with the lab's swing at the art's 0.8 s and its blow at 0.45 s, each frame shows for its own time")
	Tools.STRIKE = 5.0
	_check(Tools.strike_at() < Tools.SWING and Tools.move_frame(Tools.SWING - 0.001, false) == 7, "a blow the lab sets later than the swing is long still lands inside it (%.2f of %.2f s)" % [Tools.strike_at(), Tools.SWING])
	Tools.SWING = was[0]
	Tools.STRIKE = was[1]

	# THE SLOWER SWING (version 141, Darren: "Same time"): a swing stands for the quick blows that fit in it, over
	# exactly the time they took. Every tool make and thing: no time gets longer or shorter.
	var quick := float(Tools.PACE) + Tools.HIT_STOP
	_check(is_equal_approx(Tools.SWING, 0.8) and is_equal_approx(Tools.STRIKE, 0.45) and is_equal_approx(Tools.PACE, 0.42),
		"a swing aims at the approved moves' own 0.8 s with the blow 0.45 s in; a quick blow, what the blows needed are counted in, is the old 0.42 s (%.2f, %.2f, %.2f)" % [Tools.SWING, Tools.STRIKE, Tools.PACE])
	var plans := {}
	var same_time := true
	for n in range(1, 9):
		var pl: Array = Tools.plan(n)
		plans[n] = int(pl[0])
		if not is_equal_approx(float(int(pl[0])) * (float(pl[1]) + Tools.HIT_STOP), float(n) * quick) or int(pl[0]) > n:
			same_time = false
		if not is_equal_approx(Tools.worth(float(pl[1])) * float(int(pl[0])), float(n)):
			same_time = false
	_check(same_time, "whatever the blows needed, the swings that replace them take exactly their time, pauses and all, are never more than they were, and together count for as many blows")
	_check(plans[1] == 1 and plans[2] == 1 and plans[3] == 2 and plans[4] == 2 and plans[5] == 3,
		"one blow stays one quick swing, two become one, three and four become two, five become three (%s)" % str(plans))
	_check(is_equal_approx(float(Tools.plan(1)[1]), float(Tools.PACE)) and float(Tools.plan(2)[1]) > float(Tools.plan(3)[1]) and float(Tools.plan(3)[1]) > float(Tools.PACE),
		"what broke in one blow keeps the quick swing: it cannot take fewer, so it is not slowed (%.2f s; two blows made one %.2f s, three made two %.2f s)" % [float(Tools.plan(1)[1]), float(Tools.plan(2)[1]), float(Tools.plan(3)[1])])
	var widest := 0.0
	for n in range(2, 9):
		widest = maxf(widest, absf(float(Tools.plan(n)[1]) - Tools.SWING) / Tools.SWING)
	_check(widest <= 0.19, "a slowed swing is never more than a fifth off the approved moves' 0.8 s (%.0f%% at most)" % (widest * 100.0))
	_check(is_equal_approx(Tools.worth(-1.0), 1.0) and is_equal_approx(Tools.worth(float(Tools.PACE)), 1.0), "a blow between swings, and a quick swing's, counts for one")
	# The makes: each tool and thing in the swings and the time the rule gives.
	# (Version 162: a copper pickaxe's rock and a bronze one's ore in one quick blow, a pine in two of a bronze axe.)
	var table := [["rock", "basic", 1, 0.94], ["rock", "tin", 1, 0.94], ["rock", "copper", 1, 0.47], ["rock", "bronze", 1, 0.47],
		["tin", "basic", 2, 1.41], ["tin", "tin", 1, 0.94], ["tin", "copper", 1, 0.94], ["tin", "bronze", 1, 0.47],
		["copper", "basic", 2, 1.41], ["copper", "copper", 1, 0.94], ["copper", "bronze", 1, 0.47],
		["boulder", "basic", 1, 0.94], ["boulder", "copper", 1, 0.47], ["boulder", "bronze", 1, 0.47], ["granite", "bronze", 1, 0.94],
		["pine", "basic", 3, 2.35], ["pine", "tin", 2, 1.88], ["pine", "copper", 2, 1.41], ["pine", "bronze", 1, 0.94]]
	var off: Array = []
	for row in table:
		var blows := maxi(ceili(float(Tools.NEED[row[0]]) / float(Tools.POWER[row[1]]) - 0.001), 1)
		var pl: Array = Tools.plan(blows)
		var took := float(int(pl[0])) * (float(pl[1]) + Tools.HIT_STOP)
		if int(pl[0]) != int(row[2]) or absf(took - float(row[3])) > 0.006 or not is_equal_approx(took, float(blows) * quick):
			off.append([row[0], row[1], pl[0], snappedf(took, 0.01)])
	_check(off.is_empty(), "each tool make breaks rock, ore, a boulder and a pine in the swings and the time listed for version 162 (%s)" % str(off))
	# The frames and the blow on a swing of another length keep the art's own shares.
	var long := float(Tools.plan(2)[1])
	_check(is_equal_approx(Tools.strike_at(long), Tools.STRIKE * long / Tools.SWING) and Tools.move_frame(Tools.strike_at(long) - 0.001, false, long) == 4
		and Tools.move_frame(Tools.strike_at(long), false, long) == 5 and Tools.move_frame(long - 0.001, false, long) == 7,
		"on a longer or shorter swing the blow lands at the same share of it, and the hit's frame shows from that moment (%.2f of %.2f s)" % [Tools.strike_at(long), long])
	var each := true
	for len_ in [float(Tools.PACE), float(Tools.plan(3)[1]), float(Tools.plan(5)[1]), long]:
		var got: Array = []
		for k in int(ceil(len_ * 60.0)):
			var f := Tools.move_frame(float(k) / 60.0, false, len_)
			if got.is_empty() or f != int(got[-1]):
				got.append(f)
		if got != [0, 1, 2, 3, 4, 5, 6, 7]:
			each = false
	_check(each, "a swing of every length the rule gives shows all 8 frames in order at 60 ticks a second")
	# The lab can have the quick swing back: a swing no longer than a quick blow is the old way.
	Tools.SWING = Tools.PACE
	var old := true
	for n in range(1, 9):
		if int(Tools.plan(n)[0]) != n or not is_equal_approx(float(Tools.plan(n)[1]), float(Tools.PACE)):
			old = false
	_check(old, "with the lab's swing set to a quick blow's time every blow is its own quick swing again, as before version 141")
	Tools.SWING = was[0]
	_check(Tools.jolt_piece(Vector2i(17, 35), 640.0) == Rect2(40, 120, 40, 40) and Tools.jolt_piece(Vector2i(-1, 16), 640.0) == Rect2(600, 0, 40, 40),
		"a struck tile's piece of its chunk's picture is cut by the picture's own size (%s)" % str(Tools.jolt_piece(Vector2i(17, 35), 640.0)))

	# In the game: the mallet (it needs nothing to strike) each way.
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var h = tools.hands[0]
	_check(str(p.character) == "man", "(the first player is the man)")
	tools.hold_tool(0, "mallet")
	await _frames(4)
	var ways: Array = []
	for way in [[Vector2.DOWN, 0, false], [Vector2.RIGHT, 1, false], [Vector2.UP, 2, false], [Vector2.LEFT, 1, true]]:
		p.input.stick_aim = way[0]
		await _frames(4)
		p.input.attack_held = true
		await _frames(6)
		var b: Dictionary = p._body_now()
		var good: bool = str(b.get("anim", "")) == "tool" and b.get("tex") == Art.texture("body/tools/man_basic_mallet.png") and not b.has("layers") \
			and int((b["src"] as Rect2).position.y) == int(way[1]) * 122 and (b["src"] as Rect2).size == Vector2(128, 122) and ((b["scale"] as Vector2).x < 0.0) == bool(way[2]) and b["origin"] == Vector2(64, 103)
		ways.append(good)
		p.input.attack_held = false
		await _swing_end(h)
	_check(ways == [true, true, true, true], "the mallet's swing is drawn from its approved sheet: the row for the way you face (south, east, north), west the east row mirrored, the feet on the body's feet (%s)" % str(ways))
	await _held_tools(g, p, tools)
	tools.hold_tool(0, "mallet")
	await _frames(2)

	# Walking: on walking legs while the body really moves, whole when it stands.
	p.input.stick_aim = Vector2.RIGHT
	p.input.move = Vector2.ZERO
	await _frames(4)
	var open := true
	for k in range(1, 4):
		var t := Vector2i((p.global_position / TILE).floor()) + Vector2i(k, 0)
		open = open and g.map.walkable(t.x, t.y)
	p.input.attack_held = true
	p.input.move = Vector2.RIGHT if open else Vector2.LEFT
	await _frames(14)
	var wb: Dictionary = p._body_now()
	var layers: Array = wb.get("layers", [])
	_check(str(wb.get("anim", "")) == "tool" and layers.size() == 2 and p.get_real_velocity().length() > 30.0 and layers[0][0] == Art.texture("body/hand/man_legs_clean.png") and layers[1][0] == Art.texture("body/tools/man_basic_mallet_up.png")
		and (layers[0][1] as Rect2).size == Vector2(96, 96) and layers[1][1] == wb["src"],
		"walking while it swings, the frame without its legs is drawn on the walking legs (%d layers at %.0f units a second)" % [layers.size(), p.get_real_velocity().length()])
	var steps := {}
	for k in 40:
		await physics_frame
		var lb: Array = p._body_now().get("layers", [])
		if lb.size() == 2:
			steps[int((lb[0][1] as Rect2).position.x / 96.0)] = true
	_check(steps.size() >= 4, "and the legs go on striding (%d of the walk's 8 steps in 40 ticks)" % steps.size())
	p.input.move = Vector2.ZERO
	await _frames(20)
	_check(not p._body_now().has("layers") and str(p._body_now().get("anim", "")) == "tool", "standing still again, the approved frame is drawn whole")
	p.input.attack_held = false
	await _swing_end(h)

	# The pickaxe at rock: from rest, then following on; the blow on the hit's frame; pushing at the rock, the frame whole.
	var face := _face(g.map, LandMap.ROCK, true)      # (rock that cannot be dug: it takes every blow and stays)
	if face.is_empty():
		face = _face(g.map, LandMap.ROCK)
	var tile: Vector2i = face[0]
	var dir: Vector2 = face[1]
	await _stand(g, p, tile, dir)
	tools.hold_tool(0, "pickaxe")
	p.input.move = dir
	await _frames(24)
	p.input.attack_held = true
	var frames: Array = []
	var hit_frames: Array = []
	var before_hit: Array = []
	var paused_other := 0
	var slid := 0
	var first := -1
	var second: Array = []
	var struck_was := false
	var last := -1
	for k in int(ceil((float(Tools.SWING) + Tools.HIT_STOP) * 60.0)) * 2 + 8:      # (two swings at rock too hard to dig, each `SWING` long)
		await physics_frame
		if h.swing < 0.0:
			continue
		var b: Dictionary = p._body_now()
		var f := int(b.get("frame", -1)) if str(b.get("anim", "")) == "tool" else -1
		if first < 0:
			first = f
		if b.has("layers"):
			slid += 1
		if h.struck and not struck_was:
			hit_frames.append(f)
			before_hit.append(last)
		if h.pause > 0.0 and f != 5:
			paused_other += 1
		if h.chained and (second.is_empty() or f != int(second[-1])):
			second.append(f)
		struck_was = h.struck
		last = f
		frames.append(f)
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	_check(first == 0 and hit_frames.size() >= 2 and hit_frames.all(func(f): return f == 5) and before_hit.all(func(f): return f == 4) and paused_other == 0,
		"at the rock the pickaxe starts on the readying frame, each blow lands on the tick the hit's frame first shows, and that frame holds through the blow's pause (first %d, hits on %s after %s)" % [first, str(hit_frames), str(before_hit)])
	_check(second.size() >= 7 and second.slice(0, 7) == [1, 2, 3, 4, 5, 6, 7], "with the button held the next swing follows from the lift, not the readying (%s)" % str(second))
	_check(slid == 0 and not frames.has(-1), "pushing at the rock you dig, you are not moving: every frame is the approved one, whole (%d on walking legs)" % slid)
	await _swing_end(h)

	# Where the chips fly from: the tool's working end on the hit's frame.
	p.input.stick_aim = Vector2.RIGHT
	await _frames(3)
	p.input.attack_held = true
	await _frames(5)
	var pt: Array = book.get("strike", {}).get("man", {}).get("pickaxe", {}).get("east", [])
	var tip: Vector2 = tools._tip(p, h, {})
	_check(pt.size() == 2 and tip.distance_to(p.tool_point(Vector2(float(pt[0]), float(pt[1])))) < 0.01 and tip.x > p.global_position.x + 16.0 and tip.distance_to(p.global_position) < 60.0,
		"the chips fly from the picture's own pick head at the hit (%s from the feet in its pixels: %s in the world, the player at %s)" % [str(pt), str(tip.round()), str(p.global_position.round())])
	var boxed: Vector2 = tools._tip(p, h, {"tile": Vector2i((p.global_position / TILE).floor()) + Vector2i(1, 0), "kind": LandMap.ROCK})
	_check(Rect2(Vector2(Vector2i((p.global_position / TILE).floor()) + Vector2i(1, 0)) * TILE, Vector2(TILE, TILE)).has_point(boxed), "and on a tile, from inside that tile")
	# A better make has its own sheet.
	tools.give_tool(0, "pickaxe", "tin")
	await _frames(2)
	_check(p._body_now().get("tex") == Art.texture("body/tools/man_tin_pickaxe.png"), "a tin pickaxe swings the tin pickaxe's sheet")
	# The woman has hers.
	p.character = "woman"
	await _frames(2)
	_check(p.tool_look.get("tex") == Art.texture("body/tools/woman_tin_pickaxe.png"), "the woman swings her own sheet")
	p.character = "man"
	p.input.attack_held = false
	await _frames(SWING_TICKS + 4)
	g.queue_free()
	await _frames(2)


## A couple more blows take a stump out for good (Darren, 30 December 2026): the tree never stands there again, and the
## spot is free. The world's save holds it, with no line in it that an older game would not know.
func _dug_out(g, pine: Dictionary) -> void:
	var m: LandMap = g.map
	var tools = g.tools
	var p = g.players[0]
	var key := LandMap.thing_key(pine)
	if m.things.has(pine):
		m.remove_thing(pine)
	m.regrow_at(pine, m.age + Tools.tree_wait())
	var stump := {"n": Tools.stump_of(str(pine["n"])), "x": int(pine["x"]), "y": int(pine["y"]), "f": false}
	m.add_thing(stump)
	g.land.things_changed(Vector2(float(pine["x"]), float(pine["y"])))
	for id in ["wood", "tin_ore", "copper_ore", "stone"]:
		tools.bag_of(0).take(id, tools.bag_of(0).count(id))
	tools.hold_tool(0, "axe")
	p.global_position = _beside(pine)
	p.input.stick_aim = Vector2.RIGHT
	g.rig.snap()
	await _frames(20)
	var swings := int(Tools.plan(ceili(float(Tools.NEED["stump"]) / float(Tools.POWER[tools.make_of(0, "axe")])))[0])
	_check(swings >= 1 and swings <= 2, "a stump takes a couple of swings (%d)" % swings)
	await _blows(g, p, swings)
	_check(not m.things.has(stump) and not m.added.has(stump) and tools.bag_of(0).count("wood") == 1, "they take the stump out, for one more wood (%d)" % tools.bag_of(0).count("wood"))
	_check(m.gone.has(key) and float(m.regrow.get(key, 0.0)) >= LandMap.NEVER, "and that tree will never stand there again")
	p.input.move = Vector2.RIGHT
	await _frames(40)
	p.input.move = Vector2.ZERO
	_check(p.global_position.x > float(pine["x"]) * 2.0 - 4.0, "you can walk where it was")
	p.global_position += Vector2(1024 * 2, 0)
	g.rig.snap()
	m.age += Tools.tree_wait() * 50.0
	await _frames(3)
	tools.regrow_trees()
	_check(not m.things.has(pine) and m.regrow.has(key), "a hundred days later it has not grown back")
	var changes: Dictionary = JSON.parse_string(JSON.stringify(m.changes()))
	var again := WorldGen.make(m.seed_value)
	again.age = m.age
	again.apply_changes(changes)
	Tools.date_felled_on(again)
	_check(float(again.regrow.get(key, 0.0)) >= LandMap.NEVER and not again.regrow_due().has(key) and not again.things.any(func(t): return LandMap.thing_key(t) == key), "nor does it when the world is opened again")


func _regrow(g, pine: Dictionary, stump: Dictionary) -> void:
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	var key := LandMap.thing_key(pine)
	_check(is_equal_approx(Tools.tree_wait(), 3.0 * 12.0 * 60.0), "a felled tree waits three whole days and nights of play (%.0f s)" % Tools.tree_wait())
	_check(m.regrow.has(key) and absf(float(m.regrow[key]) - (m.age + Tools.tree_wait())) < 30.0, "the felled pine waits to grow back (at %.0f s, the world is at %.0f s)" % [float(m.regrow.get(key, -1.0)), m.age])
	var saved: Dictionary = m.changes()
	_check(saved["regrow"] == [[key, float(m.regrow.get(key, -1.0))]], "the world save holds the wait (%s)" % str(saved["regrow"]))
	# Saved and opened again: the wait is the same. A save from before this version has none: the wait starts on opening.
	var again: LandMap = WholeLand.make(77)["map"]
	again.apply_changes(saved)
	_check(again.regrow == m.regrow and not again.taken(key).is_empty(), "opened again, the land still waits for it")
	var older := saved.duplicate()
	older.erase("regrow")
	var old: LandMap = WholeLand.make(77)["map"]
	_check(old.apply_changes(older) == 0 and old.regrow.is_empty(), "a save from before version 133 has no waits")
	var t2 = Tools.new()
	t2.map = old
	t2.date_felled()
	_check(old.regrow.has(key) and is_equal_approx(float(old.regrow[key]), snappedf(old.age + Tools.tree_wait(), 0.1)), "and its felled pines start waiting when it is opened")
	t2.free()
	# Not yet.
	m.age = float(m.regrow[key]) - 5.0
	_check(tools.regrow_trees() == 0 and not m.things.has(pine), "it does not grow back before its time")
	# Its time has come, but somebody stands right by it.
	m.age = float(m.regrow[key]) + 1.0
	p.global_position = _beside(pine) + Vector2(200, 0)
	g.rig.snap()
	await _frames(3)
	_check(tools.seen(Vector2(float(pine["x"]), float(pine["y"]))) and tools.regrow_trees() == 0 and not m.things.has(pine), "its time has come, but it does not grow back while anybody can see the spot")
	# Half a screen further than a screen away: still seen by the margin? A screen and a half away it is out of sight.
	p.global_position = _beside(pine) + Vector2(1024 * 1.5, 0)
	g.rig.snap()
	await _frames(3)
	_check(not tools.seen(Vector2(float(pine["x"]), float(pine["y"]))), "a screen and a half away nobody can see it")
	_check(tools.regrow_trees() == 1 and m.things.has(pine) and not m.things.has(stump), "then it grows back as it stood, and its stump goes")
	_check(not m.gone.has(key) and not m.regrow.has(key) and not m.added.has(stump) and m.changes()["regrow"] == [], "the world save has it standing again, with nothing waiting")
	# And the game does it by itself, every two seconds of play: fell it again (by the map), wait, walk away.
	m.remove_thing(pine)
	m.add_thing({"n": "pine_stump", "x": int(pine["x"]), "y": int(pine["y"]), "f": false})
	# A world felled in before version 138 holds the old stump: on opening it becomes the tree's own.
	var own: String = Tools.stump_of(str(pine["n"]))
	var turned: int = tools.own_stumps()
	var now_own := m.things.filter(func(t): return Tools.is_stump(str(t["n"])) and LandMap.thing_key(t) == key)
	_check(turned == 1 and now_own.size() == 1 and str(now_own[0]["n"]) == own and bool(now_own[0].get("f", false)) == bool(pine.get("f", false)), "an older world's stump becomes its tree's own, turned as the tree was (%d changed, %s)" % [turned, str(now_own)])
	_check(tools.own_stumps() == 0, "and only once")
	m.regrow_at(pine, m.age + 3.0)
	await _frames(int(60 * 6))
	_check(m.things.has(pine) and m.regrow.is_empty(), "the game puts it back by itself once its time comes, out of sight")
	# Seen from the camera: back beside it, fell it once more, and it waits however long nobody looks away.
	p.global_position = _beside(pine)
	g.rig.snap()
	await _frames(3)
	m.remove_thing(pine)
	m.regrow_at(pine, m.age)
	await _frames(int(60 * 5))
	_check(not m.things.has(pine) and m.regrow.has(key), "while somebody is by it, it waits")
	# Buried ore shows once you stand near it (version 133): the game looks four times a second.
	var ore := Vector2i(-1, -1)
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			if ore.x < 0 and (m.kind(x, y) == LandMap.TIN or m.kind(x, y) == LandMap.COPPER) and not m.ore_shows(x, y) and m.walkable(x, y + 2):
				ore = Vector2i(x, y)
	_check(ore.x >= 0, "there is buried ore just behind a face")
	if ore.x >= 0:
		var idx := LandMap.key(ore.x, ore.y)
		_check(not m.seen_ore.has(idx), "nobody has seen it yet")
		p.global_position = (Vector2(ore) + Vector2(0.5, 2.5)) * 32.0
		g.rig.snap()
		await _frames(20)
		_check(m.seen_ore.has(idx), "standing by it, it shows")


# --- Darren's numbers (version 58), and bronze ---------------------------------------------

## Darren, 25 November: "Think we make the stone easier to mine seeing as it's the starter biome also", "Then even
## easier when we upgrade tools to bronze". The blows are his ask made into numbers (Claude's: rock 2, ore 3, a boulder
## 2, a pine still 5), and a bronze tool's blow is worth two basic ones. Nothing gives a bronze tool yet.
func _bronze() -> void:
	_check(Tools.NEED == {"rock": 2, "tin": 3, "copper": 3, "boulder": 2, "pine": 5, "granite": 4, "stump": 4, "oak": 12, "thin": 2, "iron": 4, "coal": 3}, "a basic tool digs rock in 2 blows, mines tin and copper in 3, breaks a boulder in 2 and fells a pine in 5; granite takes 4, of a bronze pickaxe alone (%s)" % str(Tools.NEED))
	_check(is_equal_approx(float(Tools.POWER["basic"]), 1.0) and Tools.POWER == {"basic": 1.0, "tin": 1.5, "copper": 2.0, "bronze": 3.0, "iron": 4.0, "steel": 5.0}, "a tin tool's blow is worth one and a half of a basic one's, a copper one's two, a bronze one's three, an iron one's four (%s)" % str(Tools.POWER))
	var each_better := true
	for pair in [["tin", "copper"], ["copper", "bronze"]]:
		for tool in [["rock", "tin", "copper", "boulder"], ["pine"]]:
			var blows := func(make): return (tool as Array).reduce(func(sum, name): return sum + ceili(float(Tools.NEED[name]) / float(Tools.POWER[make]) - 0.001), 0)
			if blows.call(pair[1]) >= blows.call(pair[0]):
				each_better = false
	_check(each_better, "and a better pickaxe or axe is quicker at something than the one before it (version 162: a copper pickaxe was no quicker than a tin one)")
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	_check(tools.hand_data(0)["belt"] == {"pickaxe": "basic", "axe": "basic", "mallet": "basic"}, "everyone still starts with the basic three, and nothing gives bronze (%s)" % str(tools.hand_data(0)["belt"]))
	# A character saved with a bronze pickaxe (as one will be, once the anvil makes them) keeps it.
	tools.set_hand_data(0, {"belt": {"pickaxe": "bronze"}, "tool": 1, "bar": Tools.BAR_FORM})
	_check(tools.tool_of(0) == "pickaxe" and str(tools.hand_data(0)["belt"]["pickaxe"]) == "bronze", "a bronze pickaxe on the belt stays bronze")
	var face := _face(m, LandMap.ROCK, false, 3)
	_check(not face.is_empty(), "there is rock to try a bronze pickaxe on")
	if not face.is_empty():
		await _stand(g, p, face[0], face[1])
		p.input.attack_held = true
		await _frames(6)
		var fast: float = tools.hands[0].length
		p.input.attack_held = false
		await _swing_end(tools.hands[0])
		_check(m.kind(face[0].x, face[0].y) == LandMap.FLOOR and is_equal_approx(fast, float(Tools.PACE)), "one blow of a bronze pickaxe digs rock, and it is still the quick one (%.2f s): what took one blow cannot take fewer" % fast)
	for kind in [LandMap.TIN, LandMap.COPPER]:
		face = _face(m, kind)
		_check(not face.is_empty(), "there is %s to try it on" % LandMap.NAMES[kind])
		if face.is_empty():
			continue
		await _stand(g, p, face[0], face[1])
		p.input.attack_held = true
		await _frames(6)
		var quick: float = tools.hands[0].length
		p.input.attack_held = false
		await _swing_end(tools.hands[0])
		_check(is_equal_approx(quick, float(Tools.PACE)) and m.kind(face[0].x, face[0].y) == LandMap.FLOOR, "a bronze pickaxe mines %s in one quick blow too (%.2f s; version 162)" % [LandMap.NAMES[kind], quick])
	# A copper one: rock in one quick blow, ore still in one slow swing.
	tools.hands[0].belt["pickaxe"] = "copper"
	for row in [[LandMap.ROCK, float(Tools.PACE), 9], [LandMap.TIN, float(Tools.plan(2)[1]), 1]]:
		face = _face(m, row[0], false, row[2])
		await _stand(g, p, face[0], face[1])
		p.input.attack_held = true
		await _frames(6)
		var long: float = tools.hands[0].length
		p.input.attack_held = false
		await _swing_end(tools.hands[0])
		_check(is_equal_approx(long, float(row[1])) and m.kind(face[0].x, face[0].y) == LandMap.FLOOR, "a copper pickaxe breaks %s in one swing of %.2f s" % [LandMap.NAMES[row[0]], long])
	tools.hands[0].belt["pickaxe"] = "bronze"
	var rock := _thing(m, "boulder_", 1)
	_check(not rock.is_empty(), "there is a boulder to try it on")
	if not rock.is_empty():
		p.global_position = _beside(rock)
		p.input.stick_aim = Vector2.RIGHT
		g.rig.snap()
		await _frames(4)
		await _work(p, 1)
		_check(not m.things.has(rock), "and breaks a boulder in one")
	# A make this game does not know becomes basic again.
	tools.set_hand_data(0, {"belt": {"pickaxe": "mithril"}})
	_check(str(tools.hand_data(0)["belt"]["pickaxe"]) == "basic", "a make the game does not have is the basic one")
	g.queue_free()
	await _frames(3)


# --- What cannot be dug, and a full bag -----------------------------------------------------

func _limits() -> void:
	var g = _game(77)
	await _frames(5)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	# The hill the cave mouth is in can never be dug.
	var hill := _face(m, LandMap.ROCK, true)
	_check(not hill.is_empty() and m.fixed(m.mouth.x, m.mouth.y) and m.fixed(m.mouth.x - 4, m.mouth.y - 6) and not m.fixed(m.mouth.x - 5, m.mouth.y), "the hill round the cave mouth is fixed rock")
	_check(m.fixed(m.region.position.x + 2, m.mouth.y) and not m.fixed(m.region.position.x + 3, m.mouth.y) and m.fixed(m.mouth.x, m.region.end.y - 3), "and so is the rim of the land laid out so far")
	tools.hold_tool(0, "pickaxe")
	if not hill.is_empty():
		await _stand(g, p, hill[0], hill[1])
		await _work(p, 5)
		_check(m.is_rock(hill[0].x, hill[0].y) and tools.wear.is_empty() and tools.bag_of(0).slots.is_empty(), "fixed rock takes no mark and gives nothing")
	# A full bag: ore and rock still break, and what does not fit lies there (version 172).
	tools.bag_of(0).add("stone", 99 * Bag.SLOTS)
	var ore := _face(m, LandMap.TIN)
	await _stand(g, p, ore[0], ore[1])
	await _work(p, 6)
	var there := func(id: String) -> int: return g.loot.drops.lying.reduce(func(n, d): return n + (int(d["n"]) if str(d["item"]) == id else 0), 0)
	_check(m.kind(ore[0].x, ore[0].y) == LandMap.FLOOR and tools.bag_of(0).count("tin_ore") == 0 and there.call("tin_ore") == 1, "with a full bag the ore breaks all the same, and lies there")
	_check(str(g.loot.said).begins_with("Your inventory is full"), "and the screen says why (\"%s\")" % g.loot.said)
	var rock := _face(m, LandMap.ROCK)
	await _stand(g, p, rock[0], rock[1])
	await _work(p, 3)
	_check(m.kind(rock[0].x, rock[0].y) == LandMap.FLOOR and tools.bag_of(0).count("stone") == 99 * Bag.SLOTS, "rock too")
	_check(tools.bag_of(0).take("stone", 99) and tools.bag_of(0).room("tin_ore") > 0, "taking a stack out makes room again")
	await _stand(g, p, ore[0], ore[1])
	await _work(p, 1)
	_check(tools.bag_of(0).count("tin_ore") == 1 and there.call("tin_ore") == 0, "and what lay there comes to you")
	g.queue_free()
	await _frames(3)


# --- Two players ---------------------------------------------------------------------------

func _two_players() -> void:
	var g = _game(77, 2)
	await _frames(5)
	var tools = g.tools
	var m: LandMap = g.map
	var a = g.players[0]
	var b = g.players[1]
	var face := _face(m, LandMap.ROCK)
	a.global_position = (Vector2(face[0]) + Vector2(0.5, 0.5) - (face[1] as Vector2) * 3.0) * TILE
	await _press(a, "tool_next_pressed")
	await _press(a, "tool_next_pressed")
	await _press(b, "tool_next_pressed")
	await _stand(g, b, face[0], face[1])
	await _work(b, 3)
	_check(tools.tool_of(0) == "axe" and tools.tool_of(1) == "pickaxe", "each player picks their own tool")
	_check(tools.bag_of(1).count("stone") == 1 and tools.bag_of(0).slots.is_empty(), "and what you dig goes in your own bag")
	_check(tools.belt_rect(0).position.x < 320.0 and tools.belt_rect(1).position.x > 320.0, "the second player's belt is on their side of the screen")
	_check(not tools.belt_rect(0).grow(40.0).intersects(tools.belt_rect(1).grow(40.0)), "the two hotbars of eight are well apart (%s, %s)" % [str(tools.belt_rect(0)), str(tools.belt_rect(1))])
	g.queue_free()
	await _frames(3)


# --- Pictures ------------------------------------------------------------------------------

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var g = _game(shot_seed)
	await _frames(10)
	var p = g.players[0]
	var tools = g.tools
	var m: LandMap = g.map
	# Mining into a vein: a tile of ore with a rock face to the south, away from the base.
	for pair in [[LandMap.COPPER, "copper"], [LandMap.TIN, "tin"]]:
		var tile := Vector2i(-1, -1)
		for v in m.veins:
			if tile.x >= 0:
				break
			for t: Vector2i in v["cells"]:
				if m.kind(t.x, t.y) == int(pair[0]) and m.walkable(t.x, t.y + 1) and m.walkable(t.x, t.y + 2) and (v["cells"] as Array).size() >= 4 \
						and Vector2(t).distance_to(m.spawn) > 20.0 and _clear(m, (Vector2(t) + Vector2(0.5, 1.5)) * TILE):
					tile = t
					break
		if tile.x < 0:
			continue
		await _stand(g, p, tile, Vector2.UP)
		tools.hold_tool(0, "pickaxe")
		await _frames(30)
		await _snap("%s_0_before" % pair[1])
		p.input.attack_held = true
		var marks := {4: "1_raised", 13: "2_blow_1", 15: "2a_chips", 18: "2b_chips", 26: "2c_after_blow_1", 42: "3_blow_2", 44: "3a_chips", 54: "3c_after_blow_2", 71: "4_blow_3", 73: "4a_chips", 83: "4c_after_blow_3",
			100: "5_blow_4", 102: "5a_burst", 105: "5b_burst", 110: "6_hop", 119: "6a_lying", 131: "6b_flying", 137: "6c_flying", 146: "7_bag"}
		for f in 150:
			await physics_frame
			if marks.has(f):
				await _snap("%s_%s" % [pair[1], marks[f]])
			elif dense and f < 64:
				await _snap("%s_f%03d" % [pair[1], f])
		p.input.attack_held = false
		await _frames(40)
		g.land.settle()
		await _frames(10)
		await _snap("%s_8_first_tile_out" % pair[1])
		# Walk in and go on: three tiles deeper, whatever is there.
		for n in 3:
			p.global_position = (Vector2(tile) + Vector2(0.5, 0.5) + Vector2.UP * float(n)) * TILE
			await _frames(3)
			await _work(p, 4)
		await _frames(20)
		g.land.settle()
		await _frames(10)
		await _snap("%s_9_dug_in" % pair[1])
		# And sideways, from inside the tunnel: the cracks on the rock's dark top, and the burst out in the open.
		p.input.stick_aim = Vector2.RIGHT
		await _frames(4)
		p.input.attack_held = true
		var side := {20: "1_cracked", 50: "2_cracked", 72: "3_blow", 74: "3a_burst", 77: "3b_burst", 81: "3c_burst", 86: "3d_burst", 92: "4_lying", 101: "5_blow", 105: "5a_burst", 110: "5b_burst"}
		for f in 112:
			await physics_frame
			if side.has(f):
				await _snap("%s_side_%s" % [pair[1], side[f]])
		p.input.attack_held = false
		await _frames(50)
		g.land.settle()
		await _frames(10)
		await _snap("%s_side_6_out" % pair[1])
	# Felling a pine.
	var pine := _thing(m, "pine_", 2)
	if not pine.is_empty():
		p.global_position = _beside(pine)
		p.input.stick_aim = Vector2.RIGHT
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		await _press(p, "tool_next_pressed")
		await _frames(30)
		await _snap("pine_0_before")
		p.input.attack_held = true
		var marks := {4: "1_raised", 13: "2_blow_1", 14: "2a_leans", 17: "2b_leans_back", 21: "2c_still", 71: "3_blow_3", 73: "3a_leans", 129: "4_blow_5", 131: "5_fall_0", 135: "5_fall_1", 139: "5_fall_2",
			143: "5_fall_3", 147: "5_fall_4", 152: "5_fall_5", 157: "6_down", 161: "6a_down", 168: "7_wood_lying", 185: "7a_wood_flying", 196: "7b_wood_flying", 208: "7c_bag"}
		for f in 212:
			await physics_frame
			if f == 131:
				p.input.attack_held = false
			if marks.has(f):
				await _snap("pine_%s" % marks[f])
		p.input.attack_held = false
		await _frames(60)
		g.land.settle()
		await _frames(10)
		await _snap("pine_8_stump")
	# The mallet picked, and "nothing to build yet".
	await _press(p, "tool_next_pressed")
	p.input.attack_held = true
	await _frames(16)
	await _snap("mallet")
	p.input.attack_held = false
	await _frames(30)
	# Breaking a boulder (the pickaxe again).
	tools.hold_tool(0, "pickaxe")
	var boulder := _thing(m, "boulder_", 1)
	if not boulder.is_empty():
		p.global_position = _beside(boulder)
		p.input.stick_aim = Vector2.RIGHT
		g.rig.snap()
		await _frames(4)
		g.land.settle()
		await _frames(30)
		await _snap("boulder_0_before")
		p.input.attack_held = true
		var marks := {13: "1_blow_1", 15: "1a_chips", 22: "1b_after", 80: "2_after_blow_3", 100: "3_blow_4", 102: "3a_burst", 105: "3b_burst", 109: "3c_burst", 114: "3d_burst", 122: "4_lying", 138: "5_flying"}
		for f in 150:
			await physics_frame
			if f == 102:
				p.input.attack_held = false
			if marks.has(f):
				await _snap("boulder_%s" % marks[f])
		await _frames(40)
		g.land.settle()
		await _frames(10)
		await _snap("boulder_6_gone")
