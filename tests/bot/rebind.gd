extends RefCounted
## BATCH 13, EVERY CONTROLLER BUTTON, AND AFTER REBINDING (Darren, 17 December 2026: "every button after rebinding";
## 18 December: "build them all").
##
## EVERY BUTTON: each button and stick of the pretend controller pressed on its own, in the Highlands, and two things
## checked: what the game READ it as (the player's controls for that tick: walk, aim, attack, dodge, a rune's button,
## use, reload, pause, the bar's steps) and what HAPPENED (the player walked, the aim turned, a blow started, a dodge
## started, the rune went off, the pause menu, the inventory or a station came up, the bar's slot moved, the weapon
## changed). A button that does nothing, or something else than its binding says, is a problem.
##
## AFTER REBINDING: the game has no screen for changing buttons yet. So the bot changes them the way such a screen
## would, in Godot's own list of bindings (InputMap): attack from X to the Steam Deck's back grip (L4), dodge from A
## to R4, use from Y to L5, and the two shoulder buttons swapped (RB <-> LB). Then for each: does the NEW button do it,
## and does the OLD button still do it (it should not)? It is checked for one player alone (the controls read every
## device) and for a player on a controller of their own (as in a two-player game). The bindings are put back after.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- rebind seed=424242 out=..
##   tests/bot/rebind.sh

# What each check reads off the player's controls (PlayerInput) and the game.
const BUTTONS := [
	{"button": "Left stick (pushed right)", "how": ["axis", JOY_AXIS_LEFT_X, 1.0], "means": "walk", "read": "move", "did": "moved"},
	{"button": "Right stick (pushed up)", "how": ["axis", JOY_AXIS_RIGHT_Y, -1.0], "means": "aim", "read": "aim", "did": "aimed"},
	{"button": "X", "how": ["btn", JOY_BUTTON_X], "means": "attack", "read": "attack", "did": "swing"},
	{"button": "RT (right trigger)", "how": ["axis", JOY_AXIS_TRIGGER_RIGHT, 1.0], "means": "attack", "read": "attack", "did": "swing"},
	{"button": "A", "how": ["btn", JOY_BUTTON_A], "means": "dodge", "read": "dash", "did": "dodge"},
	{"button": "LT (left trigger)", "how": ["axis", JOY_AXIS_TRIGGER_LEFT, 1.0], "means": "dodge", "read": "dash", "did": "dodge"},
	{"button": "RB", "how": ["btn", JOY_BUTTON_RIGHT_SHOULDER], "means": "rune on button 1", "read": "ability0", "did": "rune0"},
	{"button": "LB", "how": ["btn", JOY_BUTTON_LEFT_SHOULDER], "means": "rune on button 2", "read": "ability1", "did": "rune1"},
	{"button": "B", "how": ["btn", JOY_BUTTON_B], "means": "rune on button 3", "read": "ability2", "did": "rune2"},
	{"button": "Y (beside the smelter)", "how": ["btn", JOY_BUTTON_Y], "means": "use", "read": "interact", "did": "station", "at": "smelter"},
	{"button": "Y (bow in hand, nothing near)", "how": ["btn", JOY_BUTTON_Y], "means": "reload the bow", "read": "reload", "did": "reload", "weapon": "bow"},
	{"button": "Start", "how": ["btn", JOY_BUTTON_START], "means": "pause menu", "read": "", "did": "pause"},   # (the pause menu reads Start itself, and the game stops at once)
	{"button": "Select (View)", "how": ["btn", JOY_BUTTON_BACK], "means": "next on the bar", "read": "tool_next", "did": "slot"},
	{"button": "D-pad right", "how": ["btn", JOY_BUTTON_DPAD_RIGHT], "means": "next on the bar", "read": "tool_next", "did": "slot"},
	{"button": "D-pad left", "how": ["btn", JOY_BUTTON_DPAD_LEFT], "means": "back along the bar", "read": "tool_prev", "did": "slot"},
	{"button": "D-pad up", "how": ["btn", JOY_BUTTON_DPAD_UP], "means": "weapon in hand", "read": "weapon", "did": "weapon", "from_tool": true},
	{"button": "D-pad down (weapon in hand)", "how": ["btn", JOY_BUTTON_DPAD_DOWN], "means": "the tool held last", "read": "back", "did": "slot"},
	{"button": "L3 (left stick click)", "how": ["btn", JOY_BUTTON_LEFT_STICK], "means": "inventory", "read": "", "did": "inventory"},
	{"button": "R3 (right stick click)", "how": ["btn", JOY_BUTTON_RIGHT_STICK], "means": "swap weapon", "read": "", "did": "swap"},
	{"button": "R3 held (right stick held down)", "how": ["btn", JOY_BUTTON_RIGHT_STICK], "hold": 36, "means": "whole map", "read": "", "did": "the map", "not": ["swap"]},   # (version 138: held MAP_HOLD seconds)
]

# The rebinding: action, old button, new button, what to read and see. (Steam Deck back grips: L4, R4, L5, R5 are
# SDL's paddles 1 to 4.)
const REBINDS := [
	{"action": "attack", "means": "attack", "old": JOY_BUTTON_X, "old_name": "X", "new": JOY_BUTTON_PADDLE1, "new_name": "L4 (back grip)", "read": "attack", "did": "swing"},
	{"action": "dash", "means": "dodge", "old": JOY_BUTTON_A, "old_name": "A", "new": JOY_BUTTON_PADDLE2, "new_name": "R4 (back grip)", "read": "dash", "did": "dodge"},
	{"action": "interact", "means": "use (beside the smelter)", "old": JOY_BUTTON_Y, "old_name": "Y", "new": JOY_BUTTON_PADDLE3, "new_name": "L5 (back grip)", "read": "interact", "did": "station", "at": "smelter"},
	{"action": "ability1", "means": "rune on button 1", "old": JOY_BUTTON_RIGHT_SHOULDER, "old_name": "RB", "new": JOY_BUTTON_LEFT_SHOULDER, "new_name": "LB", "read": "ability0", "did": "rune0", "swap_with": "ability2"},
]

const WATCH_TICKS := 24

var b
var buttons: Array = []     # [{button, means, read_as: [..], wanted_read, happened, ok, note}]
var rebinds: Array = []     # [{who, action, means, new_name, new_works, old_name, old_works, ok}]
var has_screen := false     # is there a button-changing screen in the game?


func _init(bot) -> void:
	b = bot


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false
	g.foes.on = false
	b._begin("Every controller button does what it says", "Controller buttons")
	for c in BUTTONS:
		await _check(c)
	_say_buttons()
	b._end()

	b._begin("Is there a screen to change the buttons?", "Controller buttons")
	has_screen = _find_rebind_screen()
	if has_screen:
		b._note("a screen for changing buttons was found in the game's scripts")
	else:
		b._note("no screen for changing buttons in the game yet (pause menu: Resume, Fullscreen, Back to title, Quit game). The bot changes them in Godot's own binding list, the way such a screen would")
	b._end()

	for who in ["one player alone", "a player on their own controller (two-player)"]:
		b._begin("After rebinding: %s" % who, "Controller buttons")
		var inp = b._player().input
		var kind_was: String = inp.kind
		inp.kind = "any" if who.begins_with("one") else "pad"
		inp.device = 0
		for r in REBINDS:
			await _rebind_check(r, who)
		inp.kind = kind_was
		inp.clear()
		b._end()


# --- One button ---------------------------------------------------------------------------------

func _ready_for(c: Dictionary) -> void:
	var g = b._game()
	b.pad.let_go()
	await b._clear_cards()
	await b._close_screens()
	b.dbg.heal(0)
	var p = b._player()
	p.mana = p.get("max_mana") if p.get("max_mana") != null else p.mana
	p.dodge_charges = p.DODGE_MAX_CHARGES
	for k in 3:
		if k < p.ability_charge.size():
			p.ability_charge[k] = 1.0
	if c.has("weapon"):
		await b._arm(str(c["weapon"]))
		if str(c["weapon"]) == "bow":
			p.quiver = 1    # a reload only starts with arrows gone
	if str(c.get("at", "")) == "smelter":
		var at := _beside_station("smelter")
		if at == Vector2.INF:
			b._fail("no smelter on this land to stand beside")
		else:
			b.dbg.teleport(0, at)
			b._skip = 3
	else:
		b.dbg.teleport(0, _open)
		b._skip = 3
	await b.pad.frames(12)
	p.aim_dir = Vector2.RIGHT
	if c.get("from_tool", false):
		if g.tools.weapon_in_hand(0):
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 4, 10)
	elif not g.tools.weapon_in_hand(0):
		await b.pad.press(JOY_BUTTON_DPAD_UP, 4, 10)
	await b.pad.frames(30)


var _open := Vector2.INF


func _beside_station(kind: String) -> Vector2:
	var g = b._game()
	for s in g.station_spots:
		if str(s.get("kind", "")) == kind:
			var foot: Vector2 = Vector2(s["foot"]) * 2.0
			var nav = g.foes.nav
			for d in [Vector2(0, 40), Vector2(40, 20), Vector2(-40, 20), Vector2(0, 56), Vector2(56, 0), Vector2(-56, 0)]:
				if nav.is_free(foot + d):
					return foot + d
			return foot + Vector2(0, 40)
	return Vector2.INF


## What the game made of the press, and what came of it.
func _watch(how: Array, hold := 10) -> Dictionary:
	var g = b._game()
	var p = b._player()
	var inp = p.input
	var before := {"aim": p.aim_dir, "pos": p.global_position, "dodge": p.dodge_started, "step": p.current_step, "steps": p.step_index,
		"slot": g.tools.hands[0].slot, "weapon": str(g.builds[0].weapon()), "charge": p.ability_charge.duplicate(),
		"quiver": p.quiver}
	var read := {}
	var seen := {"swing": false, "aim": Vector2.ZERO, "reload": false}
	_push(how, true)
	for t in maxi(WATCH_TICKS, hold + 14):
		await b.pad.frames(1)
		_read_into(inp, read)
		if p.current_step >= 0 or p.step_index != before["steps"]:
			seen["swing"] = true
		if float(p.get("reload_t")) > 0.0:
			seen["reload"] = true
		if t == hold:
			seen["aim"] = p.aim_dir
			_push(how, false)
	await b.pad.frames(4)
	_read_into(inp, read)
	var happened := []
	if p.global_position.distance_to(before["pos"]) > 8.0: happened.append("moved")
	if (seen["aim"] as Vector2).y < -0.7 and (before["aim"] as Vector2).y > -0.7: happened.append("aimed")
	if seen["swing"]: happened.append("swing")
	if p.dodge_started != before["dodge"]: happened.append("dodge")
	for k in mini(3, p.ability_charge.size()):
		if float(p.ability_charge[k]) < float(before["charge"][k]) - 0.01:
			happened.append("rune%d" % k)
	if seen["reload"]: happened.append("reload")
	var screens: Array = b._open_screens()
	if screens.has("the pause menu"): happened.append("pause")
	if screens.has("the inventory"): happened.append("inventory")
	if screens.has("a station"): happened.append("station")
	for s in screens:
		if not ["the pause menu", "the inventory", "a station"].has(s):
			happened.append(str(s))
	if g.tools.hands[0].slot != before["slot"]:
		happened.append("slot")
	if g.tools.weapon_in_hand(0) and before["slot"] != 0:
		happened.append("weapon")
	if str(g.builds[0].weapon()) != before["weapon"]: happened.append("swap")
	return {"read": read.keys(), "happened": happened}


func _push(how: Array, down: bool) -> void:
	if how[0] == "btn":
		if down: b.pad.hold(how[1])
		else: b.pad.release(how[1])
	else:
		b.pad._axis(how[1], float(how[2]) if down else 0.0)


func _read_into(inp, read: Dictionary) -> void:
	if inp.move.x > 0.5: read["move"] = true
	if inp.stick_aim.length() > 0.5: read["aim"] = true
	if inp.attack_pressed or inp.attack_held: read["attack"] = true
	if inp.dash_pressed: read["dash"] = true
	if inp.interact_pressed: read["interact"] = true
	if inp.reload_pressed: read["reload"] = true
	if inp.pause_pressed: read["pause"] = true
	for k in 3:
		if inp.ability_pressed[k] or inp.ability_held[k]: read["ability%d" % k] = true
	if inp.tool_next_pressed: read["tool_next"] = true
	if inp.tool_prev_pressed: read["tool_prev"] = true
	if inp.weapon_pressed: read["weapon"] = true
	if inp.back_pressed: read["back"] = true


func _check(c: Dictionary) -> void:
	if _open == Vector2.INF:
		_open = b._open_ground()
	await _ready_for(c)
	var p = b._player()
	var r := {"button": c["button"], "means": c["means"], "read_as": [], "happened": [], "ok": true, "note": ""}
	# A rune button with no rune on it for this weapon: what it is read as is all there is to check.
	var did: String = c["did"]
	var rune_k := -1
	if did.begins_with("rune"):
		rune_k = int(did.substr(4))
		if not p.ability_ready(rune_k):
			did = ""
			r["note"] = "no rune on this button for the %s in hand, so only the press is checked" % b._game().builds[0].weapon()
	var w := await _watch(c["how"], int(c.get("hold", 10)))
	r["read_as"] = w["read"]
	r["happened"] = w["happened"]
	var problems := []
	if str(c["read"]) != "" and not (w["read"] as Array).has(c["read"]):
		problems.append("the game did not read it as %s" % c["means"])
	if did != "" and not (w["happened"] as Array).has(did):
		problems.append("nothing came of it (wanted: %s)" % _did_words(did))
	for unwanted in c.get("not", []):
		if (w["happened"] as Array).has(unwanted):
			problems.append("it also did what it should not: %s" % _did_words(str(unwanted)))
	if not problems.is_empty():
		r["ok"] = false
		r["note"] = ("; ".join(problems) + ("; " + r["note"] if r["note"] != "" else "")).strip_edges()
		b._fail("%s (%s): %s; read as: %s; happened: %s" % [c["button"], c["means"], "; ".join(problems), ", ".join(w["read"]) if not (w["read"] as Array).is_empty() else "nothing", ", ".join(w["happened"]) if not (w["happened"] as Array).is_empty() else "nothing"])
	buttons.append(r)
	b.pad.let_go()


func _did_words(did: String) -> String:
	return {"moved": "the player walks", "aimed": "the aim turns", "swing": "a blow starts", "dodge": "a dodge starts",
		"rune0": "the rune goes off", "rune1": "the rune goes off", "rune2": "the rune goes off", "station": "the smelter's screen opens",
		"reload": "the bow reloads", "pause": "the pause menu opens", "slot": "the bar's slot moves", "weapon": "the weapon comes to the hand",
		"inventory": "the inventory opens", "swap": "the next weapon is carried", "the map": "the whole map opens"}.get(did, did)


func _say_buttons() -> void:
	var good := 0
	for r in buttons:
		if r["ok"]:
			good += 1
	b._note("%d of %d buttons and sticks did what their binding says" % [good, buttons.size()])


func _find_rebind_screen() -> bool:
	for dir in ["res://scripts/ui", "res://scripts"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if not f.ends_with(".gd"):
				continue
			var txt := FileAccess.get_file_as_string(dir + "/" + f)
			if txt.contains("action_erase_event") or txt.contains("rebind") or txt.contains("Rebind"):
				return true
	return false


# --- Rebinding ---------------------------------------------------------------------------------

func _rebind_check(r: Dictionary, who: String) -> void:
	var saved := {}
	for a in [r["action"], str(r.get("swap_with", ""))]:
		if a != "":
			saved[a] = InputMap.action_get_events(a).duplicate()
	# Changed as a settings screen would: the old button out, the new one in (a swap moves both).
	_move_button(r["action"], r["old"], r["new"])
	if r.has("swap_with"):
		_move_button(r["swap_with"], r["new"], r["old"])
	var c := {"how": ["btn", r["new"]], "did": r["did"], "at": r.get("at", "")}
	await _ready_for(c)
	var with_new := await _watch(["btn", r["new"]])
	await _ready_for(c)
	var with_old := await _watch(["btn", r["old"]])
	var new_works: bool = (with_new["read"] as Array).has(r["read"]) or (with_new["happened"] as Array).has(r["did"])
	var old_works: bool = (with_old["read"] as Array).has(r["read"]) or (with_old["happened"] as Array).has(r["did"])
	var row := {"who": who, "action": r["action"], "means": r["means"], "old_name": r["old_name"], "new_name": r["new_name"],
		"new_works": new_works, "old_works": old_works, "ok": new_works and not old_works}
	rebinds.append(row)
	var words := "%s moved from %s to %s: the new button %s, the old button %s" % [r["means"], r["old_name"], r["new_name"],
		"works" if new_works else "does NOTHING", "STILL does it" if old_works else "no longer does it"]
	if row["ok"]:
		b._note(words)
	else:
		b._fail(words)
	# Put back.
	for a in saved:
		InputMap.action_erase_events(a)
		for e in saved[a]:
			InputMap.action_add_event(a, e)
	b.pad.let_go()
	b._player().input.clear()


func _move_button(action: String, from: int, to: int) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == from:
			InputMap.action_erase_event(action, e)
	var n := InputEventJoypadButton.new()
	n.button_index = to
	n.device = -1
	InputMap.action_add_event(action, n)


func report() -> Dictionary:
	return {"buttons": buttons, "rebinds": rebinds, "screen": has_screen}
