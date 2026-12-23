extends SceneTree
## Smoke check: opens the forge in the real scene with every fitting on the sword,
## draws a few frames and fires every rune on the player. Any script error shows in the log.
##   godot --headless --path . -s tests/smoke_forge.gd

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Art := preload("res://scripts/art.gd")

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var forge = null
	for n in main.find_children("*", "", true, false):
		if n.get_script() == preload("res://scripts/ui/swing_forge.gd"):
			forge = n
	if forge == null:
		print("FAIL: no forge found")
		quit(1)
		return
	# (Version 135: these checks are of the plates' places in the old look; the new look's are in _check_new_look.)
	preload("res://scripts/ui/swing_forge.gd").NEW_LOOK = false
	forge.open()
	var lines := [
		["twice", "shockwave", "relay", "leap"],
		["every_hit", "shockwave", "mirror", "saved_up"],
		["on_dodge", "leap", "mirror", "shards"],
		["relay", "mirror", "wider", ""],
	]
	forge.build.set_grip("gilded_grip")
	forge.build.set_blade("iron_broadsword")
	for l in lines:
		forge.build.line = l.duplicate()
		for t in forge.TABS.size():
			forge._set_tab(t)
			forge.root.queue_redraw()
			await process_frame
		for i in l.size():
			forge.selected = i
			forge.root.queue_redraw()
			await process_frame
	if not forge.buttons.has("tab:2") or forge.buttons.has("tab:3"):
		_fail("the forge should draw three tabs (the weapon, runes, threads)")
	forge._set_tab(2)
	var thread_tab: Array = []
	for c in forge._cards():
		thread_tab.append(str(c.get("id", "")))
	if thread_tab != ["twice", "wider", "split", "every_hit", "saved_up", "on_dodge", "relay"]:
		_fail("the threads tab should offer the six threads (Split since version 110) and then the rare Relay: %s" % [thread_tab])
	forge.selected = 0
	forge._put("mirror")
	forge.selected = 3
	forge._put("relay")
	print("one bender kept: ", forge.build.line)
	# Drag and drop: tray card onto seat 0, seat 0 onto seat 1 (swap), seat 1 off the ring.
	forge.build.line = ["", "leap", "", ""]
	forge._set_tab(1)
	forge.drag_id = forge._drag_source("card:0"); forge.drag_from = -1; forge.drag_key = "card:0"; forge.dragging = true
	forge._drop("slot:0")
	print("drag card->slot0: ", forge.build.line)
	forge.drag_id = forge._drag_source("slot:0"); forge.drag_from = 0; forge.drag_key = "slot:0"; forge.dragging = true
	forge._drop("slot:1")
	print("drag slot0->slot1 swap: ", forge.build.line)
	forge.drag_id = forge._drag_source("slot:1"); forge.drag_from = 1; forge.drag_key = "slot:1"; forge.dragging = true
	forge._drop("")
	print("drag slot1 off: ", forge.build.line)
	forge.drag_id = forge._drag_source("card:2"); forge.drag_from = -1; forge.drag_key = "card:2"; forge.dragging = false
	forge._drop("")
	print("press without drag = click, selected card: ", forge.card)
	await _check_ring(forge)
	await _check_ring_look(forge, main)
	await _check_words(forge)
	await _check_presets(forge)
	await _check_back(forge)
	await _check_bow(forge, main)
	await _check_other(forge, main, "hammer", [["iron_maul", "studded_haft"], ["wooden_maul", "wooden_haft"], ["iron_warhammer", "bound_haft"]],
		["momentum", "stagger", "aftershock", "quake", "bulwark", "hook"], [
			["quake", "bulwark", "hook", "aftershock", "momentum"],
			["quake", "bulwark", "hook", "stagger", "momentum"],
			["on_dodge", "bulwark", "every_hit", "quake", "hook"],
			["saved_up", "bulwark", "on_dodge", "quake", "aftershock"],
			["twice", "quake", "every_hit", "hook", "stagger"],
			["on_dodge", "wider", "momentum", "every_hit", "aftershock"],
			["saved_up", "momentum", "on_dodge", "stagger", "aftershock"],
			["every_hit", "saved_up", "aftershock", "on_dodge", "stagger"],
			["wider", "on_dodge", "bulwark", "every_hit", "quake"],
			["on_dodge", "quake", "on_dodge", "bulwark", "hook"],
			["every_hit", "saved_up", "on_dodge", "bulwark", "quake"],
			["twice", "wider", "saved_up", "on_dodge", "momentum"],
			["twice", "wider", "saved_up", "on_dodge", "stagger"],
			["twice", "wider", "saved_up", "on_dodge", "aftershock"],
			["twice", "wider", "saved_up", "on_dodge", "bulwark"],
			["twice", "wider", "saved_up", "on_dodge", "quake"],
			["wider", "saved_up", "on_dodge", "momentum", "quake"],
			["wider", "saved_up", "on_dodge", "stagger", "bulwark"],
			["twice", "wider", "every_hit", "on_dodge", "quake"],
			["quake", "twice", "wider", "every_hit", "saved_up"],
			["every_hit", "on_dodge", "bulwark", "quake", "twice"],
		])
	await _check_other(forge, main, "staff", [["iron_orb", "twisted_shaft"], ["wooden_apprentice", "wooden_shaft"], ["iron_apprentice", "carved_shaft"]],
		["orbit", "chain", "overflow", "nova", "lance", "spectre"], [
			["nova", "lance", "spectre", "chain", "orbit"],
			["nova", "lance", "spectre", "overflow", "orbit"],
			["on_dodge", "lance", "every_hit", "nova", "spectre"],
			["saved_up", "lance", "on_dodge", "nova", "chain"],
			["twice", "nova", "every_hit", "spectre", "overflow"],
			["on_dodge", "wider", "orbit", "every_hit", "chain"],
			["saved_up", "orbit", "on_dodge", "overflow", "chain"],
			["every_hit", "saved_up", "chain", "on_dodge", "overflow"],
			["wider", "on_dodge", "lance", "every_hit", "nova"],
			["on_dodge", "nova", "on_dodge", "lance", "spectre"],
			["every_hit", "saved_up", "on_dodge", "lance", "nova"],
			["twice", "wider", "saved_up", "on_dodge", "orbit"],
			["twice", "wider", "saved_up", "on_dodge", "chain"],
			["twice", "wider", "saved_up", "on_dodge", "overflow"],
			["twice", "every_hit", "saved_up", "on_dodge", "overflow"],
			["twice", "wider", "saved_up", "on_dodge", "lance"],
			["twice", "wider", "saved_up", "on_dodge", "nova"],
			["twice", "wider", "saved_up", "on_dodge", "spectre"],
			["wider", "saved_up", "on_dodge", "orbit", "nova"],
			["wider", "saved_up", "on_dodge", "overflow", "spectre"],
			["every_hit", "saved_up", "on_dodge", "lance", ""],
			["spectre", "twice", "wider", "saved_up", "on_dodge"],
			["every_hit", "on_dodge", "spectre", "lance", "twice"],
			["every_hit", "on_dodge", "spectre", "nova", "lance"],
		])
	await _check_new_look(forge, main)
	forge._set_tab(0)
	for i in forge._cards().size():
		forge._use_card(i)
	print("sword tab used: ", forge.build.blade, " ", forge.build.grip, " ", forge.build.pommel)
	forge.close()
	var player = main.find_children("*", "CharacterBody2D", true, false)[0]
	forge.build.line = ["every_hit", "shards", "on_dodge", "leap"]
	player.set_weapon(forge.build.compute())
	for k in 6:
		main._spawn_enemy()
	for e in player.get_tree().get_nodes_in_group("enemies"):
		e.global_position = player.global_position + Vector2(50, 0).rotated(randf() * TAU)
	for trig in ["dodge", "dodge_attack", "finisher", "finisher", "finisher", "hit", "kill"]:
		player._trigger(trig, [])
		for f in 12:
			await physics_frame
	forge.build.line = ["on_dodge", "whirlwind", "wider", "leap"]
	player.set_weapon(forge.build.compute())
	for e in player.get_tree().get_nodes_in_group("enemies"):
		e.global_position = player.global_position + Vector2(50, 0).rotated(randf() * TAU)
	for trig in ["dodge", "dodge_attack", "finisher", "finisher", "finisher", "hit", "kill"]:
		player._trigger(trig, [])
		for f in 12:
			await physics_frame
	if fails > 0:
		print("smoke FAILED: %d" % fails)
		quit(1)
		return
	print("smoke done")
	quit(0)


var fails := 0


func _fail(what: String) -> void:
	fails += 1
	print("FAIL: ", what)


## Nothing on the forge screen may overlap: every part's sentence fits its plate,
## "what it does" fits its plate for the fullest swords, and every number fits its
## column with the biggest change beside it.
func _check_words(forge) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	var parts: Array = []
	parts.append_array(SwingBuild.BLADES.keys())
	parts.append_array(SwingBuild.GRIPS.keys())
	parts.append_array(SwingBuild.POMMELS.keys())
	parts.append_array(SwingBuild.FITTINGS.keys())
	# Version 121: the anvil's parts of every weapon, and the found parts as they are rolled (each base common, rare
	# and epic with each effect it can have) and the four uniques. A found head says its type in a short line, and an
	# epic's long name takes two lines of the plate.
	for kind in SwingBuild.WEAPON_ORDER:
		for metal in SwingBuild.CRAFT_METALS:
			for id in SwingBuild.made_parts(kind, metal):
				if not (id in parts):
					parts.append(id)
	parts.append_array(SwingBuild.UNIQUE_PARTS)
	var long_names := 0
	var rolled: Array = []
	for base in SwingBuild.BASE_ORDER:
		rolled.append(SwingBuild.found_id(str(base), "common", "tin", -10))
		rolled.append(SwingBuild.found_id(str(base), "rare", "bronze", 10))
		for effect in SwingBuild.effects_for(str(base)):
			rolled.append(SwingBuild.found_id(str(base), "epic", "bronze", 10, str(effect)))
	for id in rolled:
		SwingBuild.know(str(id))
		parts.append(str(id))
		if (forge.info_name_lines(str(id)) as Array).size() > 1:
			long_names += 1
	for id in parts:
		_sentence_fits(forge, id)
	print("sentences fit: ", parts.size(), " parts (", long_names, " names on two lines)")
	if long_names == 0 or (forge.info_name_lines("heather_shaft~epic~bronze~10~restless") as Array) != ["Heather-Wrapped Shaft", "of Restlessness"]:
		_fail("an epic's long name should break before its \"of\": %s" % [forge.info_name_lines("heather_shaft~epic~bronze~10~restless")])
	# (The parts rolled for this are taken out of their tables again: the checks below try every part of a table
	# against every other, and two hundred more would make them many times as long.)
	for id in rolled:
		SwingBuild._base_table(str(SwingBuild.found_bits(str(id))["base"])).erase(str(id))
	# Every rune in the tray has its "hold Alt" picture.
	for id in SwingBuild.FITTING_ORDER:
		var fit: Dictionary = SwingBuild.FITTINGS[id]
		if fit["kind"] == "rune" and not fit.get("parked", false) and not FileAccess.file_exists("res://art/swing/previews/%s.png" % id):
			_fail("%s has no preview picture" % id)
	# Hook left the sword for the hammer (11 November): the tray no longer offers it.
	forge._set_tab(1)
	var tray_ids: Array = []
	for c in forge._cards():
		tray_ids.append(str(c.get("id", "")))
	if "hook" in tray_ids or not ("whirlwind" in tray_ids and "leap" in tray_ids and "ghostwield" in tray_ids):
		_fail("the rune tray should offer Whirlwind, Leap and Ghostwield, and not Hook: %s" % [tray_ids])
	# The fullest swords, with keyboard and with controller button names.
	var full := [
		["whirlwind", "leap", "shards", "weak_point"],
		["whirlwind", "twice", "leap", "saved_up"],
		["shockwave", "every_hit", "shards", "on_dodge"],
		["leap", "wider", "relay", "weak_point"],
		["every_hit", "whirlwind", "every_hit", "leap"],
		["twice", "wider", "saved_up", "every_hit"],
		["leap", "on_dodge", "whirlwind", "every_hit"],
		# Ghostwield has the longest sentences of all.
		["whirlwind", "leap", "ghostwield", "weak_point"],
		["every_hit", "ghostwield", "on_dodge", "ghostwield"],
		["on_dodge", "ghostwield", "every_hit", "leap"],
		["saved_up", "ghostwield", "every_hit", "whirlwind"],
		["twice", "wider", "every_hit", "ghostwield"],
		["leap", "every_hit", "on_dodge", "ghostwield"],
		# One long rune and threads with nothing after them.
		["leap", "twice", "wider", "saved_up"],
		["ghostwield", "every_hit", "on_dodge", "saved_up"],
	]
	forge.build.set_blade("iron_greatsword")
	forge._set_tab(1)
	var was_keys = forge.keys
	for keys in [SwingBuild.ABILITY_KEYS["kbm"], SwingBuild.ABILITY_KEYS["pad"]]:
		forge.keys = keys
		for grip in ["gilded_grip", "wrapped_grip", "ringed_grip"]:
			forge.build.set_grip(grip)
			for l in full:
				forge.build.line = l.duplicate()
				if not await _does_fits(forge):
					_fail("what it does runs off its plate: %s %s" % [grip, l])
	forge.keys = was_keys
	# The longest ring a sword has: five seats, on a long grip.
	forge.build.set_grip("long_grip")
	for l in [["whirlwind", "leap", "ghostwield", "weak_point", "shards"], ["twice", "every_hit", "saved_up", "on_dodge", "leap"],
			["leap", "twice", "wider", "saved_up", "on_dodge"], ["every_hit", "on_dodge", "ghostwield", "whirlwind", "leap"],
			["wider", "every_hit", "saved_up", "on_dodge", "whirlwind"], ["every_hit", "ghostwield", "twice", "", "wider"]]:
		forge.build.line = l.duplicate()
		if not await _does_fits(forge):
			_fail("what it does runs off its plate: long_grip %s" % [l])
	print("what it does fits: ", full.size() * 6 + 6, " swords, with each seat chosen in turn")
	# Compare on hover. The Game Bible's example: a sabre fitted, pointing at a
	# greatsword shows more reach and damage, less crit and speed.
	forge.build.set_grip("wrapped_grip")
	forge.build.set_pommel("plain_pommel")
	forge.build.set_blade("iron_sabre")
	var now: Dictionary = Forge.stat_values(forge.build.compute())
	var then: Dictionary = Forge.stat_values(forge.stats_with("iron_greatsword"))
	var ch: Dictionary = Forge.stat_changes(now, then)
	print("sabre -> greatsword: ", ch)
	for key in ["damage", "reach"]:
		if not str(ch.get(key, "")).begins_with("+"):
			_fail("sabre to greatsword should gain %s" % key)
	for key in ["crit", "speed", "move"]:
		if not str(ch.get(key, "")).begins_with("-"):
			_fail("sabre to greatsword should lose %s" % key)
	if ch.has("slots") or ch.has("crit_damage"):
		_fail("sabre to greatsword should leave slots and crit damage alone")
	ch = Forge.stat_changes(now, Forge.stat_values(forge.stats_with("long_grip")))
	if ch != {"slots": "+1"}:
		_fail("a long grip should only add a seat, got %s" % ch)
	# Every sword, pointing at every part: each number and its change fit the column.
	var widest := -999.0
	var tight := ""
	var pairs := 0
	for blade in SwingBuild.BLADES:
		for grip in SwingBuild.GRIPS:
			for pommel in SwingBuild.POMMELS:
				forge.build.set_blade(blade)
				forge.build.set_grip(grip)
				forge.build.set_pommel(pommel)
				now = Forge.stat_values(forge.build.compute())
				var others: Array = []
				others.append_array(SwingBuild.BLADES.keys())
				others.append_array(SwingBuild.GRIPS.keys())
				others.append_array(SwingBuild.POMMELS.keys())
				for id in others:
					then = Forge.stat_values(forge.stats_with(id))
					pairs += 1
					for row in Forge.STAT_ROWS:
						var key: String = row[0]
						var w: float = forge.stat_width(Forge.stat_text(key, now[key]), Forge.delta_text(key, float(then[key]) - float(now[key])))
						var room: float = Forge.stat_room()
						if w - room > widest:
							widest = w - room
							tight = "%s on a %s %s %s, pointing at %s (%d of %d px)" % [key, blade, grip, pommel, id, w, room]
						if w > room:
							_fail("%s on a %s %s %s, pointing at %s: %d px wide, %d fit" % [key, blade, grip, pommel, id, w, room])
							return
	print("numbers fit: %d comparisons, the tightest is %s" % [pairs, tight])


## Loadout presets on the forge screen: switching, naming, and help that fits.
func _check_presets(forge) -> void:
	forge.build.load_test("D")
	forge.build.preset_names = ["", "", ""]
	var first: Array = forge.build.get_data()
	forge.root.queue_redraw()
	await process_frame
	await process_frame
	for key in ["preset:0", "preset:1", "preset:2", "rename"]:
		if not forge.buttons.has(key):
			_fail("the forge has no %s button" % key)
	forge._click("preset:1")
	forge.build.set_blade("iron_greatsword")
	forge.build.set_slot(0, "shockwave")
	var second: Array = forge.build.get_data()
	forge._click("preset:0")
	if forge.build.get_data() != first:
		_fail("clicking preset A did not bring the first sword back")
	forge._click("preset:1")
	if forge.build.get_data() != second:
		_fail("clicking preset B did not bring the second sword back")
	# Naming it: the keys write the name and do nothing else (T would leave for the dummy).
	forge._click("rename")
	for ch in "Bossing!":
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = OS.find_keycode_from_string(ch.to_upper())
		ev.unicode = ch.unicode_at(0)
		forge._input(ev)
	# The same through the real input path: Tab leaves the forge and T tries the
	# sword at the dummy, but not while a name is being typed.
	for code in [KEY_TAB, KEY_T, KEY_BACKSPACE]:
		for down in [true, false]:
			var real := InputEventKey.new()
			real.pressed = down
			real.keycode = code
			real.physical_keycode = code
			real.unicode = 116 if code == KEY_T and down else 0
			Input.parse_input_event(real)
			await process_frame
			await process_frame
	if not forge.is_open or not forge.renaming or forge.finishing >= 0.0:
		_fail("typing a preset's name closed the forge or stopped the naming")
	if forge.rename_text != "Bossing!":
		_fail("typed Bossing!, then t and backspace, and got '%s'" % forge.rename_text)
	for l in forge.help_lines():
		_fits_help(forge, l[0])
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	Input.parse_input_event(enter)
	await process_frame
	await process_frame
	var card_was: Array = forge.build.get_data()
	if forge.build.preset_names[1] != "Bossing!" or forge.build.preset_title(1) != "Preset B: Bossing!":
		_fail("the preset's name was not kept: %s" % forge.build.preset_names)
	await process_frame
	await process_frame
	await process_frame
	if not forge.is_open or forge.finishing >= 0.0 or forge.build.get_data() != card_was:
		_fail("the Enter that ended the naming also did something else")
	enter = enter.duplicate()
	enter.pressed = false
	Input.parse_input_event(enter)
	await process_frame
	forge._click("rename")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(esc)
	await process_frame
	await process_frame
	await process_frame
	if not forge.is_open or forge.finishing >= 0.0 or forge.renaming or forge.build.preset_names[1] != "Bossing!":
		_fail("Esc while naming should only cancel the naming")
	esc = esc.duplicate()
	esc.pressed = false
	Input.parse_input_event(esc)
	await process_frame
	# A part that is no longer owned is left off, and the help plate says so.
	forge._click("preset:0")
	var was_owned = forge.owned
	forge.owned = ["iron_broadsword", "wrapped_grip", "plain_pommel", "whirlwind", "leap", "weak_point"]
	forge._click("preset:1")
	if forge.build.blade != "iron_broadsword" or "shockwave" in forge.build.line:
		_fail("a preset put on parts the player does not own: %s" % [forge.build.get_data()])
	if forge.note == "" or forge.help_lines().is_empty():
		_fail("nothing said which parts were left off")
	for l in forge.help_lines():
		_fits_help(forge, l[0])
	forge.root.queue_redraw()
	await process_frame
	forge.owned = was_owned
	forge.note_until = -9.0
	# Every set of help lines fits its plate: mouse, controller, pointing at the presets.
	var was_keys = forge.keys
	for keys in [SwingBuild.ABILITY_KEYS["kbm"], SwingBuild.ABILITY_KEYS["pad"]]:
		forge.keys = keys
		for h in ["", "preset:2", "rename"]:
			forge.hover = h
			for sandbox in [true, false]:
				forge.sandbox = sandbox
				var lines: Array = forge.help_lines()
				if lines.size() > forge.HELP_LINES:
					_fail("more lines of help than the plate holds")
				for l in lines:
					_fits_help(forge, l[0])
			forge.root.queue_redraw()
			await process_frame
	forge.keys = was_keys
	forge.hover = ""
	forge.sandbox = true
	forge._click("preset:0")
	print("presets: switched, named and loaded with a part missing")


## The way out: a BACK button at the top left. It, the screen's name and "Player 2"
## share one row above the tray and must not touch; a click on it leaves.
func _check_back(forge) -> void:
	var was_keys = forge.keys
	for keys in [SwingBuild.ABILITY_KEYS["kbm"], SwingBuild.ABILITY_KEYS["pad"]]:
		forge.keys = keys
		for whose in ["", "Player 2", "Player 4"]:
			forge.whose = whose
			forge.root.queue_redraw()
			await process_frame
			var what := "BACK button (%s%s)" % ["controller" if forge._on_pad() else "keyboard", ", " + whose if whose != "" else ""]
			if not forge.buttons.has("back"):
				_fail("%s: not drawn" % what)
				continue
			var r: Rect2 = forge.buttons["back"]
			if forge._head_width(forge.back_label()) > r.size.x - 8.0:
				_fail("%s: its words don't fit it" % what)
			if r.end.y > forge.TRAY.position.y or r.position.x < 0.0 or r.position.y < 0.0:
				_fail("%s: it leaves its row %s" % [what, r])
			for k in forge.buttons:
				if k != "back" and r.intersects(forge.buttons[k]):
					_fail("%s: it covers the button %s" % [what, k])
			var title_x: float = forge.title_at().x
			var row_end: float = title_x + forge._head_width("The forge", 16)
			if title_x < r.end.x + 4.0:
				_fail("%s: the screen's name touches it" % what)
			if whose != "":
				if forge._head_width(whose) > forge.WHOSE_W:
					_fail("%s: '%s' is wider than its place over the ring" % [what, whose])
				var named := Rect2(forge.whose_at() - Vector2(0, 9), Vector2(forge.WHOSE_W, 11))
				if named.position.x < row_end + 4.0 or named.end.x > forge.PRESETS.position.x:
					_fail("%s: '%s' touches the screen's name or the presets" % [what, whose])
				for k in forge.buttons:
					if str(k).begins_with("slot:") and named.intersects(forge.buttons[k]):
						_fail("%s: '%s' covers a seat" % [what, whose])
			if row_end > forge.CENTRE_X - 20.0:
				_fail("%s: the row runs into the weapon (%d px, the weapon stands at %d)" % [what, row_end, forge.CENTRE_X])
	forge.keys = was_keys
	forge.whose = ""
	# A click with nothing changed leaves at once; after a change the "forged"
	# finish plays first, as it does for Esc and Tab.
	forge.dirty = false
	forge._click("back")
	if forge.is_open or paused:
		_fail("a click on BACK did not leave the forge")
	forge.open()
	forge.dirty = true
	forge._click("back")
	if not forge.is_open or forge.finishing < 0.0:
		_fail("BACK after a change should play the forged finish first")
	forge._really_close()
	if forge.is_open or paused:
		_fail("the forge did not close after the finish")
	forge.open()
	forge.root.queue_redraw()
	await process_frame
	print("back button: fits its row, and a click leaves")


## The bow on the anvil (14 November): every part has its pictures and a sentence
## that fits, the four rows of the BOW tab stay inside the tray, every number fits
## its column whatever is pointed at, and each tab draws.
func _check_bow(forge, main) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	main.swap_weapon(0)
	if forge.build.weapon() != "bow":
		_fail("swapping in the arena did not put a bow on the anvil")
		return
	var parts: Array = []
	for table in [SwingBuild.LIMBS, SwingBuild.BOW_GRIPS, SwingBuild.STRINGS, SwingBuild.ARROWS]:
		parts.append_array(table.keys())
	for id in parts:
		_sentence_fits(forge, id)
	for pair in [["limbs", SwingBuild.LIMBS], ["bow_grips", SwingBuild.BOW_GRIPS], ["strings", SwingBuild.STRINGS], ["arrows", SwingBuild.ARROWS]]:
		for id in pair[1]:
			for what in _unpictured(str(pair[0]), str(id)):
				_fail("%s has no %s picture" % [id, what])
	# Every tab draws with the tallest and the smallest bow; the BOW tab's cards
	# stay inside the tray and don't touch each other.
	for bow in [["iron_longbow", "horn_bow_grip"], ["wooden_shortbow", "wooden_bow_grip"], ["iron_shortbow", "wrapped_bow_grip"]]:
		forge.build.set_blade(bow[0])
		forge.build.set_grip(bow[1])
		for t in forge.TABS.size():
			forge._set_tab(t)
			forge.root.queue_redraw()
			await process_frame
			await process_frame
		_seats_in_place(forge, "%s on a %s" % [bow[0], bow[1]])
	forge._set_tab(0)
	var was_owned = forge.owned
	for owned in [null, parts]:      # the arena's tray, and the fullest a cave could ever show
		forge.owned = owned
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		var rects: Array = await _tray_rects(forge)
		if rects.size() != forge._cards().size() or rects.is_empty():
			_fail("the BOW tab drew %d cards for %d parts" % [rects.size(), forge._cards().size()])
		for a in rects.size():
			if not forge.TRAY.grow(-4).encloses(rects[a]):
				_fail("a BOW tab card leaves the tray: %s" % rects[a])
	forge.owned = was_owned
	# Threads with no rune to change: "what it does" says so for each, and still fits.
	forge.build.set_blade("iron_longbow")
	forge.build.set_grip("horn_bow_grip")
	forge.build.line = ["twice", "wider", "every_hit", "saved_up", "on_dodge"]
	forge._set_tab(2)
	if not await _does_fits(forge):
		_fail("what it does runs off its plate for a bow with five threads")
	# The fullest bows (five seats on the longbow with the horn grip, four on the
	# shortbow with the wrapped one), with keyboard and with controller button names.
	var full := [
		["volley", "snipe", "arrow_rain", "ricochet", "pierce"],
		["volley", "snipe", "arrow_rain", "steady_aim", "pierce"],
		["on_dodge", "snipe", "every_hit", "arrow_rain", "volley"],
		["saved_up", "arrow_rain", "on_dodge", "volley", "steady_aim"],
		["twice", "arrow_rain", "every_hit", "snipe", "ricochet"],
		["on_dodge", "wider", "steady_aim", "every_hit", "pierce"],
		["saved_up", "steady_aim", "on_dodge", "pierce", "ricochet"],
		["every_hit", "ricochet", "on_dodge", "ricochet", "pierce"],
		["wider", "on_dodge", "snipe", "every_hit", "volley"],
		["on_dodge", "arrow_rain", "on_dodge", "snipe", "volley"],
		["every_hit", "saved_up", "on_dodge", "arrow_rain", "snipe"],
		# The longest sentences there are, and one long rune with idle threads after it.
		["twice", "every_hit", "saved_up", "on_dodge", "arrow_rain"],
		["wider", "every_hit", "saved_up", "on_dodge", "snipe"],
		["arrow_rain", "twice", "wider", "every_hit", "saved_up"],
		["every_hit", "on_dodge", "snipe", "arrow_rain", "twice"],
	]
	var was_keys = forge.keys
	var bows := 0
	for keys in [SwingBuild.ABILITY_KEYS["kbm"], SwingBuild.ABILITY_KEYS["pad"]]:
		forge.keys = keys
		for kit in [["iron_longbow", "horn_bow_grip", 5], ["iron_shortbow", "wrapped_bow_grip", 4], ["iron_shortbow", "wooden_bow_grip", 3]]:
			forge.build.set_blade(kit[0])
			forge.build.set_grip(kit[1])
			for l in full:
				forge.build.line = l.slice(0, kit[2])
				bows += 1
				if not await _does_fits(forge):
					_fail("what it does runs off its plate: %s %s" % [kit, forge.build.line])
	forge.keys = was_keys
	print("what it does fits: ", bows, " bows")
	# The bow's tray of runes: its own six, and none of the sword's.
	forge._set_tab(1)
	var tray: Array = []
	for c in forge._cards():
		tray.append(str(c.get("id", "")))
	if tray != ["pierce", "ricochet", "steady_aim", "volley", "snipe", "arrow_rain"]:
		_fail("the bow's rune tray should offer its six runes: %s" % [tray])
	forge.build.set_blade("iron_longbow")
	forge.build.set_grip("horn_bow_grip")
	forge.build.line = ["", "", "", "", ""]
	# Every bow, pointing at every part: each number and its change fit the column.
	var widest := -999.0
	var tight := ""
	var pairs := 0
	for limbs in SwingBuild.LIMBS:
		for grip in SwingBuild.BOW_GRIPS:
			for string in SwingBuild.STRINGS:
				for arrows in SwingBuild.ARROWS:
					forge.build.set_data([limbs, grip, string, [], arrows])
					forge.build._refit(forge.build.grip_slots())
					var stats: Dictionary = forge.build.compute()
					var now: Dictionary = Forge.stat_values(stats)
					for id in parts:
						var then: Dictionary = Forge.stat_values(forge.stats_with(id))
						pairs += 1
						for row in Forge.stat_rows(stats):
							var key: String = row[0]
							var w: float = forge.stat_width(Forge.stat_text(key, now[key]), Forge.delta_text(key, float(then[key]) - float(now[key])))
							var room: float = Forge.stat_room()
							if w - room > widest:
								widest = w - room
								tight = "%s on a %s %s %s %s, pointing at %s (%d of %d px)" % [key, limbs, grip, string, arrows, id, w, room]
							if w > room:
								_fail("%s on a %s %s %s %s, pointing at %s: %d px wide, %d fit" % [key, limbs, grip, string, arrows, id, w, room])
								return
	print("bow numbers fit: %d comparisons, the tightest is %s" % [pairs, tight])
	forge.build.set_data(SwingBuild.TEST_BOW)
	forge.build.changed.emit()
	main.swap_weapon(0, "sword")
	if forge.build.weapon() != "sword":
		_fail("swapping back did not return the sword to the anvil")
	print("bow at the forge: parts, pictures, tabs and numbers")


## The hammer or the staff on the anvil (15 November), checked as the bow is: every
## part has its pictures and a sentence that fits, the rows of the first tab stay
## inside the tray, the seats stay in the spirit's niche, each tab draws, and every
## number fits its plate whatever is pointed at. `kits` are [head, grip] pairs to draw.
## `runes`: what its rune tray must offer.  `full`: the fullest lines of runes and
## threads to read out in "what it does" (cut to the seats each kit has).
func _check_other(forge, main, weapon: String, kits: Array, runes: Array = [], full: Array = []) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	main.swap_weapon(0, weapon)
	if forge.build.weapon() != weapon:
		_fail("swapping in the arena did not put a %s on the anvil" % weapon)
		return
	var rows: Array = Forge.PART_ROWS[weapon]
	var parts: Array = []
	for row in rows:
		for id in row[3]:
			parts.append(id)
			_sentence_fits(forge, id)
			if forge.info_lines(id).is_empty() or str(forge._name(id)) == "":
				_fail("%s has no name or no sentence" % id)
			for what in _unpictured(str(row[1]), str(id)):
				_fail("%s has no %s picture" % [id, what])
		for id in row[2]:
			# (Version 121: a found part is rolled, so it is in no list: a character sees the ones it owns. The
			# arena's are checked as the listed ones are, and are in the fullest tray below.)
			if str(id).contains("~"):
				parts.append(id)
				_sentence_fits(forge, id)
				if forge.info_lines(id).is_empty() or str(forge._name(id)) == "":
					_fail("%s has no name or no sentence" % id)
				for what in _unpictured(str(row[1]), str(id)):
					_fail("%s has no %s picture" % [id, what])
			elif not row[3].has(id):
				_fail("%s is offered in the arena but is not in the full list" % id)
	if forge.TABS[0] != "sword" or forge._tab_label(0).to_lower() != weapon:
		_fail("the first tab should be named after the %s: %s" % [weapon, forge._tab_label(0)])
	# Every tab draws with the tallest and the smallest; the seats stay in the niche.
	for kit in kits:
		forge.build.set_blade(kit[0])
		forge.build.set_grip(kit[1])
		for t in forge.TABS.size():
			forge._set_tab(t)
			forge.root.queue_redraw()
			await process_frame
			await process_frame
		_seats_in_place(forge, "%s on a %s" % [kit[0], kit[1]])
	# The first tab's cards stay inside the tray and don't touch each other.
	forge._set_tab(0)
	var was_owned = forge.owned
	for owned in [null, parts]:      # the arena's tray, and the fullest a cave could ever show
		forge.owned = owned
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		var rects: Array = await _tray_rects(forge)
		var want := 0
		for row in rows:
			# (The fullest tray: every listed part, and the found ones this character owns: the arena's.)
			want += (row[2] as Array).size() if owned == null else (row[3] as Array).size() + (row[2] as Array).filter(func(id): return str(id).contains("~")).size()
		if rects.size() != forge._cards().size() or rects.size() != want:
			_fail("the %s tab drew %d cards for %d parts" % [weapon, rects.size(), want])
		for a in rects.size():
			if not forge.TRAY.grow(-4).encloses(rects[a]):
				_fail("a %s tab card leaves the tray: %s" % [weapon, rects[a]])
	forge.owned = was_owned
	# Threads with no rune to change: "what it does" says so for each, and still fits.
	forge.build.set_blade(kits[0][0])
	forge.build.set_grip(kits[0][1])
	forge.build.line = ["twice", "wider", "every_hit", "saved_up", "on_dodge"].slice(0, forge.build.slot_count())
	forge._set_tab(2)
	if not await _does_fits(forge):
		_fail("what it does runs off its plate for a %s full of threads" % weapon)
	# Its fullest lines of runes, with keyboard and with controller button names.
	var was_keys = forge.keys
	var read := 0
	for keys in [SwingBuild.ABILITY_KEYS["kbm"], SwingBuild.ABILITY_KEYS["pad"]]:
		forge.keys = keys
		for kit in (kits if not full.is_empty() else []):
			forge.build.set_blade(kit[0])
			forge.build.set_grip(kit[1])
			for l in full:
				forge.build.line = l.slice(0, forge.build.slot_count())
				read += 1
				if not await _does_fits(forge):
					_fail("what it does runs off its plate: %s %s" % [kit, forge.build.line])
	forge.keys = was_keys
	if read > 0:
		print("what it does fits: ", read, " ", weapon, "s")
	# Its tray of runes: its own and none of another weapon's.
	forge._set_tab(1)
	var offered: Array = []
	for c in forge._cards():
		offered.append(str(c.get("id", "")))
	if offered != runes:
		_fail("the %s's rune tray should offer %s: %s" % [weapon, runes, offered])
	for id in runes:
		_sentence_fits(forge, id)
	forge.build.set_blade(kits[0][0])
	forge.build.set_grip(kits[0][1])
	forge.build.line = ["", "", "", "", ""].slice(0, forge.build.slot_count())
	# Every one of them, pointing at every part: each number and its change fit the column.
	var tables: Array = []
	for row in rows:
		tables.append(row[3])
	while tables.size() < 4:
		tables.append([""])
	var widest := -999.0
	var tight := ""
	var pairs := 0
	for head in tables[0]:
		for grip in tables[1]:
			for butt in tables[2]:
				for shot in tables[3]:
					var data: Array = [head, grip, butt, []]
					if shot != "":
						data.append(shot)
					forge.build.set_data(data)
					forge.build._refit(forge.build.grip_slots())
					var stats: Dictionary = forge.build.compute()
					var now: Dictionary = Forge.stat_values(stats)
					var table: Array = Forge.stat_rows(stats)
					for id in parts:
						var then: Dictionary = Forge.stat_values(forge.stats_with(id))
						pairs += 1
						for row in table:
							var key: String = row[0]
							if not now.has(key) or Forge.stat_text(key, now[key]) == "":
								_fail("the %s's stats plate has no words for %s" % [weapon, key])
								return
							var w: float = forge.stat_width(Forge.stat_text(key, now[key]), Forge.delta_text(key, float(then[key]) - float(now[key])))
							var room: float = Forge.stat_room()
							if w - room > widest:
								widest = w - room
								tight = "%s on a %s %s %s %s, pointing at %s (%d of %d px)" % [key, head, grip, butt, shot, id, w, room]
							if w > room:
								_fail("%s on a %s %s %s %s, pointing at %s: %d px wide, %d fit" % [key, head, grip, butt, shot, id, w, room])
								return
	# The last row of numbers stays on the plate.
	var last_stats: Dictionary = forge.build.compute()
	var last: Array = Forge.stat_rows(last_stats)[-1]
	if Forge.stat_at(last, Forge.stat_rows(last_stats)).y > Forge.stats_rect(last_stats).size.y - 4.0:
		_fail("the %s's last row of numbers hangs off the stats plate" % weapon)
	if Forge.does_rect(last_stats).size.y < 150.0 or Forge.does_rect(last_stats).intersects(Forge.stats_rect(last_stats)):
		_fail("the %s's numbers leave too little room for what it does" % weapon)
	print("%s numbers fit: %d comparisons, the tightest is %s" % [weapon, pairs, tight])
	# Fitting from the tray: the first card of each row goes onto the anvil.
	forge.build.set_data(SwingBuild.TEST_HAMMER if weapon == "hammer" else SwingBuild.TEST_STAFF)
	forge.build.changed.emit()
	forge._set_tab(0)
	var cards: Array = forge._cards()
	for i in cards.size():
		forge._use_card(i)
		if not forge._on_sword(cards[i]["id"]):
			_fail("clicking %s in the tray did not fit it" % cards[i]["id"])
	forge.build.set_data(SwingBuild.TEST_HAMMER if weapon == "hammer" else SwingBuild.TEST_STAFF)
	forge.build.changed.emit()
	main.swap_weapon(0, "sword")
	if forge.build.weapon() != "sword":
		_fail("swapping back did not return the sword to the anvil")
	print("%s at the forge: parts, pictures, tabs and numbers" % weapon)


## (A notice starts 7 px in from the plate's left; the help is set in the middle
## of the plate since version 90, and keeps 5 px each side.)
func _fits_help(forge, text: String) -> void:
	var w: float = preload("res://scripts/art.gd").font(preload("res://scripts/art.gd").TEXT).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, preload("res://scripts/art.gd").TEXT_SIZE).x
	if w > forge.HELP.size.x - (10.0 if forge.notice_lines().is_empty() else 14.0):
		_fail("help line too wide (%d px): %s" % [w, text])


## A part's name and sentence fit the info plate under the tray: five lines, or
## four for a rune (the last line is its "hold Alt to preview").
func _sentence_fits(forge, id: String) -> void:
	var n: int = forge.info_lines(id).size()
	var room: int = forge.INFO_LINES_RUNE if forge._is_rune(id) else forge.INFO_LINES
	if n == 0:
		_fail("%s has no sentence" % id)
	if n > room:
		_fail("%s: its sentence takes %d lines on the info plate (%d fit)" % [id, n, room])
	# Its name: one line in the bold font or the text's, or two lines in the text's font (version 121).
	var named: Array = forge.info_name_lines(id)
	if named.size() > 2:
		_fail("%s: its name takes %d lines on the info plate" % [id, named.size()])
	for line in named:
		var f: Font = forge.info_name_font(id) if named.size() == 1 else Art.font(Art.TEXT)
		var w: float = f.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1, forge.info_name_size(id) if named.size() == 1 else Art.TEXT_SIZE).x
		if w > forge.INFO_NAME_ROOM:
			_fail("%s: its name is too wide for the info plate (\"%s\", %d px)" % [id, line, w])


## "What it does" fits its plate with each seat chosen in turn. (On a crowded ring
## only the rune you point at is written out, so the longest sentence must be tried.)
func _does_fits(forge) -> bool:
	var was: int = forge.selected
	var ok := true
	for i in maxi(forge.build.line.size(), 1):
		forge.selected = i
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		if not forge.does_fits:
			ok = false
	forge.selected = clampi(was, 0, maxi(forge.build.line.size() - 1, 0))
	return ok


## Every seat on the ring is inside the spirit's niche (right of the weapon, left
## of the right-hand plates, above the help), and no two touch.
func _seats_in_place(forge, what: String) -> void:
	var n: int = forge.build.line.size()
	for i in n:
		var seat: Rect2 = forge._slot_screen(i)
		if seat.position.x < 258.0 or seat.end.x > forge.RIGHT.position.x - 8.0 or seat.position.y < 40.0 or seat.end.y > forge.HELP.position.y:
			_fail("%s: seat %d of %d is outside the niche %s" % [what, i + 1, n, seat])
		for j in i:
			if seat.grow(2).intersects(forge._slot_screen(j)):
				_fail("%s: seats %d and %d of %d touch" % [what, j + 1, i + 1, n])


## The spirit's ring (17 November): one seat for every socket the fitted parts
## give and never a locked one, in the old order from the start mark on the left
## (grip seats along the bottom, then up the right and back along the top).
func _check_ring(forge) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	# The art's rule (art/spirit/spirit.json): seat i of n at 180 - (i + 0.5) * 360 / n degrees.
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/spirit/spirit.json"))
	if rule == null or rule.is_empty():
		_fail("art/spirit/spirit.json is missing")
		return
	for n in range(1, 7):
		for i in n:
			var a := 180.0 - (i + 0.5) * 360.0 / n
			if absf(Forge.seat_angle(i, n) - a) > 0.001:
				_fail("seat %d of %d should be at %.1f degrees, not %.1f" % [i + 1, n, a, Forge.seat_angle(i, n)])
	var first: Vector2 = Forge.seat_at(0, 4)
	if not (first.x < Forge.RING_AT.x and first.y > Forge.RING_AT.y):
		_fail("the first of four seats should be at the lower left, after the start mark: %s" % first)
	var kits := [["wooden_blade", "wooden_grip", 1], ["tin_blade", "wooden_grip", 2], ["iron_broadsword", "wooden_grip", 3],
		["iron_broadsword", "wrapped_grip", 4], ["iron_greatsword", "long_grip", 5], ["iron_broadsword", "gilded_grip", 4]]
	for kit in kits:
		forge.build.set_blade(kit[0])
		forge.build.set_grip(kit[1])
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		var seats := 0
		for k in forge.buttons:
			if str(k).begins_with("slot:"):
				seats += 1
		if forge.build.line.size() != kit[2] or seats != kit[2]:
			_fail("%s on a %s should give the spirit %d seats and show no other: %d drawn" % [kit[0], kit[1], kit[2], seats])
		_seats_in_place(forge, "%s on a %s" % [kit[0], kit[1]])
		# The three tabs stay inside the tray.
		for t in forge.TABS.size():
			if not forge.TRAY.grow(-2).encloses(forge.buttons["tab:%d" % t]):
				_fail("tab %d leaves the tray: %s" % [t, forge.buttons["tab:%d" % t]])
	# A thread is lit only while it changes a rune: one with no rune after it is idle.
	forge.build.set_blade("iron_broadsword")
	forge.build.set_grip("wrapped_grip")
	forge.build.line = ["twice", "shockwave", "wider", ""]
	var live: Array = forge._live(forge.build.compute())
	if live != [true, true, false, false]:
		_fail("Twice before Shockwave is at work and Wider with nothing after it is not: %s" % [live])
	# Threads in the grip carry over to the first rune in the blade (Darren's question, 16 November).
	forge.build.line = ["twice", "wider", "leap", ""]
	live = forge._live(forge.build.compute())
	if live != [true, true, true, false]:
		_fail("two threads in the grip should both be at work on the blade's rune: %s" % [live])
	# A row of "what it does" is a button: clicking it chooses that rune's seat.
	forge.build.line = ["twice", "shockwave", "", "leap"]
	forge.selected = 0
	forge.root.queue_redraw()
	await process_frame
	await process_frame
	if not forge.buttons.has("does:1"):
		_fail("what it does has no row to click for the second rune")
	else:
		if not Forge.does_rect(forge.build.compute()).encloses(forge.buttons["does:1"]):
			_fail("a row of what it does leaves its plate: %s" % forge.buttons["does:1"])
		forge._click("does:1")
		if forge.selected != 3:
			_fail("clicking Leap's row should choose its seat (the fourth), got %d" % (forge.selected + 1))
	print("ring: 1 to 5 seats in place, threads lit only when at work, rows choose seats")


## The ring's look since version 90 (Art builder 2's mock-up; Darren, 1 December:
## "Very good I like it"): a passive rune is a teal round and an active one a
## purple square with its real button on the seat's corner, a thread is a bronze
## ring, an arrow runs along the ring from each thread to the rune it changes,
## and the plate under the spirit says the weapon in a line.
func _check_ring_look(forge, main) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	var Art := preload("res://scripts/art.gd")
	var was: Array = forge.build.get_data()
	var was_trophy: int = forge.build.trophy
	var was_keys = forge.keys
	var was_whose: String = forge.whose
	var threads := ["twice", "wider", "every_hit", "saved_up", "on_dodge"]
	# The pictures. Every rune's icon is in its kind's colours and no other.
	var faces := {"teal": "6ab0a4", "purple": "a886c8", "amber": "ffc850"}
	var icons := 0
	for id in SwingBuild.FITTINGS:
		var fit: Dictionary = SwingBuild.FITTINGS[id]
		if fit["kind"] != "rune":
			continue
		var tex: Texture2D = Art.texture("swing/runes/%s_icon.png" % id)
		if tex == null:
			if not fit.get("parked", false):
				_fail("%s has no icon" % id)
			continue
		icons += 1
		var found := _colours(tex.get_image())
		var want := "purple" if str(fit.get("trigger", "")) == "active" else "teal"
		for name in faces:
			if found.has(faces[name]) != (name == want):
				_fail("%s is %s rune, so its icon should be %s and nothing else: %s is %s" % [id, "an active" if want == "purple" else "a passive", want, name, "there" if found.has(faces[name]) else "missing"])
	if icons < 24:
		_fail("only %d rune icons were looked at" % icons)
	# A thread is a hollow bronze ring, each with its own line, so two can be told
	# apart without colour.
	var shapes := {}
	for id in threads:
		var tex: Texture2D = Art.texture("spirit/threads/%s_icon.png" % id)
		if tex == null or tex.get_size() != Vector2(26, 26):
			_fail("the %s thread's ring should be a picture of 26 by 26" % id)
			continue
		var img := tex.get_image()
		var shape := ""
		for y in 26:
			for x in 26:
				shape += "1" if img.get_pixel(x, y).a > 0.5 else "0"
		if shapes.has(shape):
			_fail("the %s thread looks the same as the %s thread" % [id, shapes[shape]])
		shapes[shape] = id
		var found := _colours(img)
		if not found.has("f0c070") or found.has(faces["teal"]) or found.has(faces["purple"]):
			_fail("the %s thread's ring should be bronze" % id)
		if img.get_pixel(13, 13).a > 0.5 and id != "twice":
			_fail("the %s thread's ring should be hollow" % id)
	for mark in ["mark_active", "mark_passive"]:
		var tex: Texture2D = Art.texture("swing/ui/%s.png" % mark)
		if tex == null or tex.get_size() != Vector2(6, 6):
			_fail("the summary's %s picture is missing" % mark)
	# The button on the seat: the mock-up's own sword (long grip, iron broadsword, the trophy seat).
	forge.build.set_blade("iron_broadsword")
	forge.build.set_grip("long_grip")
	forge.build.trophy = 1
	forge.build._refit(forge.build.grip_slots())
	forge._set_tab(1)
	var mock := ["twice", "whirlwind", "wider", "shards", "weak_point", "leap"]
	for pair in [[mock, [-1, 0, -1, -1, -1, 1]],
			[["whirlwind", "leap", "ghostwield", "", "shards", "twice"], [0, 1, 2, -1, -1, -1]],
			[["leap", "leap", "whirlwind", "", "", ""], [0, -1, 1, -1, -1, -1]]]:
		forge.build.line = (pair[0] as Array).duplicate()
		var stats: Dictionary = forge.build.compute()
		var got: Array = []
		for i in 6:
			got.append(forge.seat_button(i, stats))
		if got != pair[1]:
			_fail("%s: the seats' buttons should be %s (first active rune first, none for a second copy): %s" % [pair[0], pair[1], got])
	for kind in ["kbm", "pad"]:
		forge.keys = SwingBuild.ABILITY_KEYS[kind]
		var names: Array = SwingBuild.ABILITY_PROMPTS[kind]
		for n in range(1, 7):
			for i in n:
				var c: Vector2 = Forge.seat_at(i, n)
				for b in 3:
					var r: Rect2 = forge.tag_rect(c, b)
					if r.size.x < 5.0 or r.size.y < 5.0 or r.size.x > Forge.SEAT or r.size.y > Forge.SEAT:
						_fail("%s button %d has no picture to put on a seat (%s)" % [kind, b + 1, names[b]])
					elif r.end != c + Vector2(Forge.TAG_OUT, Forge.TAG_OUT):
						_fail("the button should sit on the seat's lower right corner: %s for a seat at %s" % [r, c])
					elif r.end.x > forge.RIGHT.position.x - 4.0 or r.end.y > forge.HELP.position.y:
						_fail("%s button %d on seat %d of %d leaves the niche: %s" % [kind, b + 1, i + 1, n, r])
		if forge.tag_rect(Forge.seat_at(0, 6), -1).size != Vector2.ZERO or forge.tag_rect(Forge.seat_at(0, 6), 3).size != Vector2.ZERO:
			_fail("a seat with no button should have no button picture")
		if names.size() != 3 or names[0] == names[1] or names[1] == names[2] or names[0] == names[2]:
			_fail("%s: the three buttons should have three pictures: %s" % [kind, names])
	forge.keys = SwingBuild.ABILITY_KEYS["kbm"]
	# The arrows: one from every thread at work to its rune, none from an idle one,
	# and an empty seat on the way does not break one.
	for pair in [[mock, [[0, 1], [2, 3]]],
			[["twice", "", "whirlwind", "wider", "on_dodge", "shards"], [[0, 2], [3, 5], [4, 5]]],
			[["every_hit", "saved_up", "on_dodge", "whirlwind", "leap", "ghostwield"], [[0, 3], [1, 3], [2, 3]]],
			[["shards", "leap", "twice", "wider", "", ""], []],
			[["shockwave", "shards", "weak_point", "whirlwind", "leap", "ghostwield"], []],
			[["", "", "", "", "", ""], []]]:
		forge.build.line = (pair[0] as Array).duplicate()
		var stats: Dictionary = forge.build.compute()
		var got: Array = forge.links(stats)
		if got != pair[1]:
			_fail("%s: the arrows should be %s, got %s" % [pair[0], pair[1], got])
		var live: Array = forge._live(stats)
		for link in got:
			if not live[link[0]] or not live[link[1]]:
				_fail("%s: an arrow joins a seat that is doing nothing: %s" % [pair[0], link])
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		var bronze := 0
		var tips := 0
		if forge._link_tex != null:
			var over: Image = forge._link_tex.get_image()
			for y in over.get_height():
				for x in over.get_width():
					var px := over.get_pixel(x, y)
					if px.a > 0.5 and px.is_equal_approx(Forge.LINK_LINE):
						bronze += 1
					elif px.a > 0.5 and px.is_equal_approx(Forge.LINK_TIP):
						tips += 1
		if got.is_empty() and bronze + tips > 0:
			_fail("%s: no thread is at work, but an arrow is drawn" % [pair[0]])
		if not got.is_empty() and (bronze < 40 * got.size() / 2 or tips < 12):
			_fail("%s: the arrows are not drawn (%d px of line, %d of head)" % [pair[0], bronze, tips])
	forge.build.line = ["twice", "", "whirlwind", "wider", "on_dodge", ""]
	var carried: Array = forge.links(forge.build.compute())
	if not forge._carries(1, carried) or forge._carries(5, carried) or forge._carries(2, carried):
		_fail("only the empty seat between a thread and its rune shows the arrow passing: %s" % [carried])
	# Every arrow starts just clear of its thread's seat and its head ends just
	# short of its rune's, whatever the two seats and however many there are.
	for n in range(2, 7):
		var first: float = Forge.seat_angle(0, n)
		for i in n - 1:
			for j in range(i + 1, n):
				var span: Array = Forge.link_span([i, j], n)
				if float(span[1]) - float(span[0]) < 4.0:
					_fail("the arrow from seat %d to %d of %d has no line: %s" % [i + 1, j + 1, n, span])
				var a0 := deg_to_rad(first - float(span[0]))
				var a1 := deg_to_rad(first - float(span[1]) - rad_to_deg(Forge.LINK_HEAD / Forge.RING_R))
				var from: Vector2 = Forge.RING_AT + Vector2(cos(a0), sin(a0)) * Forge.RING_R
				var tip: Vector2 = Forge.RING_AT + Vector2(cos(a1), sin(a1)) * Forge.RING_R
				# (A seat's picture covers the pixels whose middles are in this box.)
				var half := Vector2(Forge.SEAT, Forge.SEAT) * 0.5 + Vector2(0.5, 0.5)
				var gap_from := _away(from, Rect2(Forge.seat_at(i, n) - half, Vector2(Forge.SEAT, Forge.SEAT)))
				var gap_tip := _away(tip, Rect2(Forge.seat_at(j, n) - half, Vector2(Forge.SEAT, Forge.SEAT)))
				if gap_from < 0.2 or gap_from > 2.0 or gap_tip < 0.2 or gap_tip > 2.0:
					_fail("the arrow from seat %d to %d of %d should start and end just clear of the seats: %.1f and %.1f px" % [i + 1, j + 1, n, gap_from, gap_tip])
	# The words beside each part's arc, for every weapon and every number of seats a
	# grip, a head and the trophy can give: clear of the seats, of each other and of
	# the ring's line where the arrows run. Only one seat alone at the side of the
	# ring (the first weapon's, and one seat each from grip, head and trophy) has its
	# words across the line, and there the line stops for them.
	for weapon in ["sword", "bow", "hammer", "staff"]:
		main.swap_weapon(0, weapon)
		for f in 3:
			await process_frame
		for gs in range(1, 4):
			for hs in range(0, 3):
				for tr in range(0, 2):
					var n := gs + hs + tr
					var what := "%s, %d + %d + %d seats" % [weapon, gs, hs, tr]
					var labels: Array = [forge.arc_label(0, gs - 1, n, false)]
					if hs > 0:
						labels.append(forge.arc_label(gs, gs + hs - 1, n, true))
					if tr > 0:
						labels.append(forge.arc_label(gs + hs, n - 1, n, true, Forge.TROPHY_WORD))
					for k in labels.size():
						var label: Array = labels[k]
						var room: Rect2 = label[2]
						var is_trophy: bool = tr > 0 and k == labels.size() - 1
						var whole: bool = str(label[0]).contains(": ") and (str(label[0]).ends_with(" seat") or str(label[0]).ends_with(" seats"))
						if not whole and not (is_trophy and n >= 5 and str(label[0]) == Forge.TROPHY_WORD):
							_fail("%s: only the trophy's words on a ring of five or six are cut to the name: \"%s\"" % [what, label[0]])
						if is_trophy and n >= 5 and whole:
							_fail("%s: \"%s\" has no room clear of the next seat" % [what, label[0]])
						if room.position.x < 258.0 or room.end.x > forge.RIGHT.position.x - 8.0 or room.position.y < 36.0 or room.end.y > forge.HELP.position.y:
							_fail("%s: \"%s\" leaves the niche: %s" % [what, label[0], room])
						if label[1] != room.position + Vector2(0, 6):
							_fail("%s: \"%s\" is not written in its room" % [what, label[0]])
						for i in n:
							if Rect2(Forge.seat_at(i, n) - Vector2(Forge.SEAT, Forge.SEAT) * 0.5, Vector2(Forge.SEAT, Forge.SEAT)).grow(1).intersects(room):
								_fail("%s: \"%s\" is under seat %d" % [what, label[0], i + 1])
						for j in k:
							if (labels[j][2] as Rect2).grow(2).intersects(room):
								_fail("%s: \"%s\" and \"%s\" touch" % [what, labels[j][0], label[0]])
						if label[3]:
							if not ([gs, hs, tr] in [[1, 0, 0], [1, 1, 1]]) or not Forge.label_off_heads(room, n):
								_fail("%s: the ring's line stops for \"%s\" (it should only for one seat alone at the side, clear of an arrow's head)" % [what, label[0]])
						elif not Forge.label_clear(room, n):
							_fail("%s: \"%s\" is on the ring's line or where an arrow's head goes" % [what, label[0]])
	main.swap_weapon(0, "sword")
	for f in 3:
		await process_frame
	# The plate: the weapon in a line. The mock-up's own sword first.
	forge.build.set_blade("iron_broadsword")
	forge.build.set_grip("long_grip")
	forge.build.trophy = 1
	forge.build._refit(forge.build.grip_slots())
	forge.build.line = mock.duplicate()
	var said := _summary(forge)
	if said != [["active:Whirlwind twice", "passive:Shards wider"], ["passive:Weak Point", "active:Leap"]]:
		_fail("the mock-up's sword should read \"Whirlwind twice, Shards wider / Weak Point, Leap\": %s" % [said])
	forge.build.line = ["twice", "twice", "whirlwind", "", "", ""]
	if _summary(forge) != [["active:Whirlwind twice x2"]]:
		_fail("two Twice threads on Whirlwind should read \"Whirlwind twice x2\": %s" % [_summary(forge)])
	forge.build.line = ["twice", "wider", "", "", "", ""]
	if not _summary(forge).is_empty() or forge.help_lines(forge.HELP_LINES - 1).is_empty():
		_fail("threads with no rune are not a line of the summary")
	# The fullest rings of every weapon: never more than three rows, each inside the
	# plate, every rune named, and always a line of help under them.
	var all := {"sword": ["shockwave", "shards", "weak_point", "whirlwind", "leap", "ghostwield"], "bow": ["pierce", "ricochet", "steady_aim", "volley", "snipe", "arrow_rain"],
		"hammer": ["momentum", "stagger", "aftershock", "quake", "bulwark", "hook"], "staff": ["orbit", "chain", "overflow", "nova", "lance", "spectre"]}
	var tried := 0
	var most := 0
	for weapon in all:
		var runes: Array = all[weapon]
		var lines: Array = [runes.duplicate()]
		for a in runes:
			lines.append(threads + [a])
			lines.append(["twice", "twice", "wider", "wider", "saved_up", a])
			for b in runes:
				if a == b:
					continue
				for k in range(1, 4):
					lines.append(["saved_up", "on_dodge", "every_hit", "wider"].slice(0, k) + [a] + ["saved_up", "on_dodge", "every_hit", "wider"].slice(k, 4) + [b])
				for c in runes:
					if c != a and c != b:
						lines.append(["saved_up", a, "on_dodge", b, "every_hit", c])
						lines.append(["every_hit", a, b, "saved_up", "on_dodge", c])
		for line in lines:
			forge.build.line = (line as Array).duplicate()
			var stats: Dictionary = forge.build.compute()
			var rows: Array = forge.summary_rows(stats)
			tried += 1
			most = maxi(most, rows.size())
			if rows.is_empty() or rows.size() > forge.SUMMARY_MOST:
				_fail("%s: the summary takes %d rows" % [line, rows.size()])
				continue
			var text := ""
			for row in rows:
				if forge.summary_width(row) > forge.HELP.size.x - 14.0:
					_fail("%s: a row of the summary is too wide (%d px)" % [line, forge.summary_width(row)])
				for piece in row:
					text += " " + str(piece["text"])
			var at := 0
			for e in stats["effects"]:
				at = text.find(str(SwingBuild.FITTINGS[e["id"]]["name"]), at)
				if at < 0:
					_fail("%s: the summary leaves out %s: %s" % [line, e["id"], text])
					break
			var help: Array = forge.help_lines(forge.HELP_LINES - rows.size())
			if help.is_empty() or rows.size() + help.size() > forge.HELP_LINES:
				_fail("%s: %d rows of summary and %d lines of help on a plate of %d" % [line, rows.size(), help.size(), forge.HELP_LINES])
	if tried < 1300 or most != forge.SUMMARY_MOST:
		_fail("the fullest rings were not tried (%d, the longest %d rows)" % [tried, most])
	# THE RUBY SEAT (version 96): its line is always on the plate, on a row of its own after the runes, the runes
	# giving way to it; with no runes it is under "No runes fitted yet."; the empty seat under the mouse says what it
	# is on the info plate.
	forge.build.set_blade("iron_broadsword")
	forge.build.set_grip("gilded_grip")
	forge.build.trophy = 0
	forge.build._refit(forge.build.grip_slots())
	var gilded: Array = [["", "", "", ""], ["", "whirlwind", "", ""], ["wider", "twice", "whirlwind", "leap"], ["whirlwind", "shards", "weak_point", "leap"],
		["saved_up", "on_dodge", "whirlwind", "every_hit"], ["twice", "leap", "wider", "whirlwind"], ["", "mirror", "whirlwind", "leap"]]
	for line in gilded:
		forge.build.line = (line as Array).duplicate()
		var stats: Dictionary = forge.build.compute()
		var rows: Array = forge.summary_rows(stats)
		var no_runes: bool = (stats["effects"] as Array).is_empty()
		var first := rows.size() - 1
		while first > 0 and str(rows[first - 1][0]["kind"]) == "ruby" and str(rows[first][0]["mark"]) == "":
			first -= 1
		if rows.is_empty() or str(rows[first][0]["mark"]) != "ruby" or rows[first].size() != 1 or rows.size() - first > 2:
			_fail("%s: the ruby seat's line should end the summary, on a row of its own (two at most): %s" % [line, _summary(forge)])
			continue
		var used: int = rows.size() + (1 if no_runes else 0)
		if used > forge.SUMMARY_MOST or forge.help_lines(forge.HELP_LINES - used).is_empty():
			_fail("%s: the ruby seat's line leaves no room for the help (%d lines)" % [line, used])
		for row in rows:
			if forge.summary_width(row) > forge.HELP.size.x - 14.0:
				_fail("%s: a row of the summary is too wide with the ruby seat (%d px)" % [line, forge.summary_width(row)])
		if not str(rows[first][0]["text"]).begins_with("Ruby:") or str(rows[first][0]["name"]) != "Ruby:":
			_fail("%s: the ruby seat's line should start with its name: %s" % [line, rows[first][0]])
		if rows.size() - first > 1:
			_fail("%s: the ruby seat's line should fit one row: %s" % [line, _summary(forge)])
		if not no_runes and first < 1:
			_fail("%s: the runes should be said above the ruby seat" % [line])
	forge.build.line = ["", "", "", ""]
	if _summary(forge) != [["ruby:Ruby: doubles what is set in it"]]:
		_fail("an empty ruby seat should say what it would do: %s" % [_summary(forge)])
	if forge.mark_w("ruby") != forge.MARK_W + 1.0 or forge.mark_w("active") != forge.MARK_W:
		_fail("the ruby's mark is a pixel wider than a rune's")
	var gem: Texture2D = Art.texture(forge.RUBY_MARK)
	if gem == null or gem.get_size() != Vector2(7, 8):
		_fail("the ruby's picture should be 7 by 8")
	var special := int(SwingBuild.grip_part("gilded_grip")["ruby_slot"])
	forge.hover = "slot:%d" % special
	if not forge.ruby_hover() or forge.ruby_lines().is_empty() or forge.ruby_lines().size() > forge.INFO_LINES:
		_fail("the empty ruby seat under the mouse should say what it is in %d lines: %s" % [forge.INFO_LINES, forge.ruby_lines()])
	forge.build.line[special] = "whirlwind"
	if forge.ruby_hover():
		_fail("a filled ruby seat under the mouse shows what is in it")
	forge.hover = "slot:0"
	forge.build.line = ["", "", "", ""]
	if forge.ruby_hover():
		_fail("only the ruby seat says it is the ruby seat")
	forge.hover = ""
	var at: Vector2 = Forge.ruby_at(Rect2(100, 100, 20, 20))
	if at.y >= 100.0 or at.x < 100.0 or at.x + 7.0 > 120.0:
		_fail("the ruby sits on the seat's rim, over its top: %s" % at)
	forge.build.set_grip("long_grip")
	forge.build.trophy = 1
	forge.build._refit(forge.build.grip_slots())
	# A row of "what it does" is the rune's name and no button, with mouse and
	# keys and on a controller (version 91: it said "Leap: Q" on the rows that
	# show only a name).
	for kind in ["kbm", "pad"]:
		forge.keys = SwingBuild.ABILITY_KEYS[kind]
		for line in [mock, ["whirlwind", "leap", "ghostwield", "shards", "weak_point", "shockwave"]]:
			forge.build.line = (line as Array).duplicate()
			for e in forge.build.compute()["effects"]:
				if forge.does_title(e) != str(SwingBuild.FITTINGS[e["id"]]["name"]):
					_fail("a row of what it does should be the rune's name alone: \"%s\"" % forge.does_title(e))
	forge.keys = SwingBuild.ABILITY_KEYS["kbm"]
	# The help under it: in the controller's words on a controller, and what is
	# said nowhere else is kept when there is one line for it.
	forge.build.line = mock.duplicate()
	forge.sandbox = true
	forge.whose = ""
	if _words(forge.help_lines()) != ["Drag to fit.  Right-click to empty.", "T: try at dummy"] or _words(forge.help_lines(1)) != ["T: try at dummy"]:
		_fail("the help should keep \"T: try at dummy\": %s, and with one line %s" % [_words(forge.help_lines()), _words(forge.help_lines(1))])
	forge.whose = "Player 2"
	if _words(forge.help_lines(1)) != ["T: try at dummy   Esc: back"]:
		_fail("with two players the BACK button has no room for its key, so the help says it: %s" % [_words(forge.help_lines(1))])
	forge.keys = SwingBuild.ABILITY_KEYS["pad"]
	for whose in ["", "Player 2"]:
		forge.whose = whose
		for room in range(1, forge.HELP_LINES + 1):
			var lines: Array = _words(forge.help_lines(room))
			if lines.is_empty() or lines.size() > room:
				_fail("on a controller, %d lines of help in room for %d" % [lines.size(), room])
			for l in lines:
				_fits_help(forge, l)
				for word in ["click", "Click", "Drag", "Esc", "Tab", "mouse"]:
					if str(l).contains(word):
						_fail("on a controller the help should be in the controller's words: %s" % l)
	if _words(forge.help_lines(1)) != ["B or Y: back to the game"]:
		_fail("on a controller with two players the way out is kept first: %s" % [_words(forge.help_lines(1))])
	forge.keys = was_keys
	forge.whose = was_whose
	forge.build.trophy = was_trophy
	forge.build.set_data(was)
	forge.build.changed.emit()
	forge.root.queue_redraw()
	await process_frame
	print("ring look: %d rune icons in their colours, buttons on seats, arrows, labels for every layout, %d summaries (up to %d rows)" % [icons, tried, most])


## The colours in a picture, as html without the hash.
func _colours(img: Image) -> Dictionary:
	var out := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				out[c.to_html(false)] = true
	return out


## How far a point is outside a box (below 0: inside it).
func _away(p: Vector2, box: Rect2) -> float:
	var dx := maxf(box.position.x - p.x, p.x - box.end.x)
	var dy := maxf(box.position.y - p.y, p.y - box.end.y)
	if dx < 0.0 and dy < 0.0:
		return maxf(dx, dy)
	return Vector2(maxf(dx, 0.0), maxf(dy, 0.0)).length()


## The summary as it is set out: rows of "mark:words".
func _summary(forge) -> Array:
	var out: Array = []
	for row in forge.summary_rows(forge.build.compute()):
		var said: Array = []
		for piece in row:
			said.append("%s:%s" % [piece["mark"], piece["text"]])
		out.append(said)
	return out


func _words(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		out.append(str(l[0]))
	return out


## What of a part's pictures is missing: in the hand, at the forge, its icon. `row`: the card kind of its row in the
## forge (Forge.PART_ROWS). (Version 121: a part of the new look keeps its pictures in art/swing/new/, a found one
## under its look's name, so the art scripts that draw them are asked, not a folder.)
func _unpictured(row: String, id: String) -> Array:
	var missing: Array = []
	match row:
		"limbs":
			for what in (["hand", "forge"] if BowArt.is_new("limbs", id) else ["hand", "forge_upper", "forge_lower"]):
				if BowArt._pic("limbs", id, what) == null:
					missing.append(what)
		"bow_grips":
			for what in ["hand", "forge"]:
				if BowArt._pic("grips", id, what) == null:
					missing.append(what)
		"strings":
			pass                        # (a string is drawn in code: it has only its icon)
		"arrows":
			for what in ["fly", "stuck", "forge"]:
				if BowArt._pic("arrows", id, what) == null:
					missing.append(what)
		"crystals":
			for what in ["hand", "forge"]:
				if SwordArt.crystal_texture(id, what) == null:
					missing.append(what)
		_:
			var kind := "blades" if row in ["blades", "heads", "staff_heads"] else ("grips" if row in ["grips", "hafts", "shafts"] else "pommels")
			for what in ["hand", "forge"]:
				if SwordArt.part_texture(kind, id, what) == null:
					missing.append(what)
	if SwordArt.icon(id) == null:
		missing.append("icon")
	return missing


## Every card of the first tab where it is drawn when it is the picked one (version 101: a tray with more cards than fit
## scrolls to show the picked card, so each must be reachable, and in the tray when it shows). Two cards drawn at once
## must not overlap: checked at each scroll.
func _tray_rects(forge) -> Array:
	var out: Array = []
	var was: int = forge.card
	for c in forge._cards().size():
		forge.card = c
		forge.root.queue_redraw()
		await process_frame
		await process_frame
		var shown: Array = []
		for k in forge.buttons:
			if str(k).begins_with("card:"):
				shown.append(forge.buttons[k])
				if not forge.TRAY.grow(-4).encloses(forge.buttons[k]):
					_fail("a tray card leaves the tray, scrolled %d: %s" % [roundi(forge.tray_top), forge.buttons[k]])
		for a in shown.size():
			for b in a:
				if (shown[a] as Rect2).intersects(shown[b]):
					_fail("two tray cards overlap: %s %s" % [shown[a], shown[b]])
		if forge.buttons.has("card:%d" % c):
			out.append(forge.buttons["card:%d" % c])
		else:
			_fail("card %d (%s) can't be brought into view" % [c, forge._cards()[c]["id"]])
	forge.card = was
	return out


## THE FORGE'S NEW LOOK (version 135, the menus kit's forge.png; Darren: "Build it"): the seats are sockets on the
## carved ring, inside the screen, clear of the left and right columns and of each other, for every number of seats a
## weapon can have; every seat, tab, preset and the back button is a button where it is drawn; the tray's cards stay
## in the left column; the weapon stands in the ring's middle; and every weapon's screen draws with every tab.
func _check_new_look(forge, main) -> void:
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	Forge.NEW_LOOK = true
	var b = forge.build
	var tried := 0
	# Grips give up to 4 seats (a found one: 2, heavy, an effect), heads up to 3, and there is one trophy seat: up to 8.
	# Since version 137 they are ONE group side by side (Darren: "just put two next to each other on the circle"),
	# centred at the ring's top and read left to right in the line's order.
	for n in range(1, 9):
		var seats: Array = []
		for i in n:
			var a := deg_to_rad(Forge.nl_angle_of(i, n))
			var c: Vector2 = (Forge.NL_RING + Vector2(cos(a), sin(a)) * Forge.NL_R).round()
			seats.append(Rect2(c - Vector2(Forge.NL_SOCKET, Forge.NL_SOCKET), Vector2(Forge.NL_SOCKET, Forge.NL_SOCKET) * 2.0))
		var what := "%d seats" % n
		var mid := Vector2.ZERO
		for i in n:
			var r: Rect2 = seats[i]
			mid += r.get_center() / float(n)
			if not Rect2(0, 0, 640, 345).encloses(r):
				_fail("new forge, %s: seat %d leaves the screen above the spirit %s" % [what, i + 1, r])
			# (The left column: the tray's cards, and the picked part's words from y 210; the right: what it does.)
			var cards := Rect2(Forge.NL_LEFT, Forge.NL_TRAY_TOP, Forge.NL_PITCH * Forge.NL_PER_ROW, Forge.NL_TRAY_FLOOR - Forge.NL_TRAY_TOP)
			var words := Rect2(Forge.NL_LEFT, 210.0, Forge.NL_LEFT_W + 10.0, 120.0)
			if r.intersects(cards) or r.intersects(words) or r.end.x > Forge.NL_RIGHT:
				_fail("new forge, %s: seat %d is over a column %s" % [what, i + 1, r])
			for j in i:
				if r.intersects(seats[j]):
					_fail("new forge, %s: seats %d and %d overlap" % [what, j + 1, i + 1])
			if i > 0:
				var gap: float = (seats[i] as Rect2).get_center().distance_to((seats[i - 1] as Rect2).get_center())
				if absf(gap - (seats[1] as Rect2).get_center().distance_to((seats[0] as Rect2).get_center())) > 2.0:
					_fail("new forge, %s: seats %d and %d are not the same step apart as the rest" % [what, i, i + 1])
				var was: Vector2 = (seats[i - 1] as Rect2).get_center() - Forge.NL_RING
				var now: Vector2 = r.get_center() - Forge.NL_RING
				if was.cross(now) <= 0.0:
					_fail("new forge, %s: seat %d does not follow seat %d clockwise" % [what, i + 1, i])
		# Up to five sit centred at the ring's top; more start at its upper left and run on down the right.
		if n <= 5 and (absf(mid.x - Forge.NL_RING.x) > 1.0 or mid.y > Forge.NL_RING.y):
			_fail("new forge, %s: the group is not centred at the ring's top (middle %s)" % [what, mid])
		tried += 1
	# The real screen: kits from one seat to five, every tab drawn.
	var kits := [["wooden_blade", "wooden_grip", 1], ["tin_blade", "wooden_grip", 2], ["iron_broadsword", "wooden_grip", 3],
		["iron_broadsword", "wrapped_grip", 4], ["iron_greatsword", "long_grip", 5], ["iron_broadsword", "gilded_grip", 4]]
	var trophy: int = b.trophy
	b.trophy = 0
	for kit in kits:
		b.set_blade(kit[0])
		b.set_grip(kit[1])
		b._refit(b.grip_slots())
		for t in forge.TABS.size():
			forge._set_tab(t)
			forge.root.queue_redraw()
			await process_frame
			await process_frame
			var drawn := 0
			for k in forge.buttons:
				if str(k).begins_with("slot:"):
					drawn += 1
					if not (forge.buttons[k] as Rect2).has_point(forge.nl_seat_at(int(str(k).split(":")[1]))):
						_fail("new forge, %s on a %s: %s's button is not where it is drawn" % [kit[0], kit[1], k])
				elif str(k).begins_with("card:"):
					var r: Rect2 = forge.buttons[k]
					if r.position.x < Forge.NL_LEFT - 1.0 or r.end.x > Forge.NL_LEFT + Forge.NL_LEFT_W or r.position.y < Forge.NL_TRAY_TOP - 1.0 or r.end.y > Forge.NL_TRAY_FLOOR + 1.0:
						_fail("new forge, tab %d: %s leaves the tray %s" % [t, k, r])
			if drawn != kit[2]:
				_fail("new forge, %s on a %s: %d seats drawn, %d wanted (never a locked one)" % [kit[0], kit[1], drawn, kit[2]])
			for k in ["back", "preset:0", "preset:1", "preset:2", "rename", "tab:0", "tab:1", "tab:2"]:
				if not forge.buttons.has(k):
					_fail("new forge: no %s button" % k)
			# (Version 137, Darren: "make all weapons fit into the circle": what is drawn is centred on the ring's middle
			# and stays inside it.)
			var dr: Rect2 = forge.sword_drawn
			if dr.get_center().distance_to(Forge.NL_RING) > 1.0:
				_fail("new forge, %s: the weapon is not in the ring's middle (%s)" % [kit[0], dr])
			if (dr.size * 0.5).length() > Forge.NL_FIT + 0.01:
				_fail("new forge, %s: the weapon reaches past the ring's inside (%s)" % [kit[0], dr])
	# The kit's own example (HANDOFF.md "Forge"): an epic greatsword on a rare grip with an epic pommel, with a soft
	# aura. Version 137: inside the ring (two window pixels to each of its own), not at the kit's 3x over its top. Since
	# 22 December 2026 every weapon is drawn at that one size, a small dagger too.
	b.set_blade("greatsword~epic~copper~0~damage")
	b.set_grip("cliffbone_grip~rare~bronze~0")
	b.set_pommel("houndtooth_pommel~epic~copper~0")
	b._refit(b.grip_slots())
	forge.root.queue_redraw()
	await process_frame
	await process_frame
	var great_zoom: float = forge.zoom
	if (forge.sword_drawn.size * 0.5).length() > Forge.NL_FIT + 0.01 or forge.sword_drawn.get_center().distance_to(Forge.NL_RING) > 1.0:
		_fail("new forge: the kit's greatsword is not inside the ring's middle (%s)" % forge.sword_drawn)
	if forge.sword_drawn.position.y < Forge.NL_RING.y - Forge.NL_R:
		_fail("new forge: the greatsword reaches over the ring's top (%s)" % forge.sword_drawn)
	var keep_blade: String = b.blade
	b.set_blade("dagger~rare~bronze~0")
	forge.root.queue_redraw()
	await process_frame
	await process_frame
	if forge.zoom != great_zoom:
		_fail("new forge: a dagger should be drawn at the greatsword's own scale (%s, %s)" % [forge.zoom, great_zoom])
	if forge.sword_drawn.get_center().distance_to(Forge.NL_RING) > 1.0 or (forge.sword_drawn.size * 0.5).length() > Forge.NL_FIT + 0.01:
		_fail("new forge: the dagger is not inside the ring's middle (%s)" % forge.sword_drawn)
	b.set_blade(keep_blade)
	forge.root.queue_redraw()
	await process_frame
	SwordArt.Joined.hero = true
	var hero: Dictionary = SwordArt.joined(b.blade, b.grip, b.pommel)
	SwordArt.Joined.hero = false
	var plain: Dictionary = SwordArt.joined(b.blade, b.grip, b.pommel)
	if not hero.has("aura") or hero.get("tex") == plain.get("tex"):
		_fail("new forge: the hero look should be its own picture with an aura")
	elif (hero["used"] as Rect2).size.y > (hero["solid"] as Rect2).size.y + 2.5:
		_fail("new forge: the hero picture should be its parts and a one-pixel line, no glow (%s, %s)" % [hero["used"], hero["solid"]])
	b.trophy = trophy
	b._refit(b.grip_slots())
	# A click on a seat chooses it.
	forge._set_tab(1)
	forge.root.queue_redraw()
	await process_frame
	forge._click("slot:1")
	if forge.selected != 1:
		_fail("new forge: clicking the second seat should choose it, got %d" % (forge.selected + 1))
	# Every weapon's screen, every tab.
	for w in ["bow", "hammer", "staff", "sword"]:
		main.swap_weapon(0, w)
		for t in forge.TABS.size():
			forge._set_tab(t)
			forge.root.queue_redraw()
			await process_frame
		if forge.sword_drawn.get_center().distance_to(Forge.NL_RING) > 1.0 or (forge.sword_drawn.size * 0.5).length() > Forge.NL_FIT + 0.01:
			_fail("new forge: the %s is not inside the ring's middle (%s)" % [w, forge.sword_drawn])
	Forge.NEW_LOOK = false
	print("new forge: %d seat counts in place, seats and cards are buttons where drawn, every weapon drawn" % tried)
