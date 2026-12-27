extends RefCounted
## BATCH 4 OF THE TEST BOT (Darren, 17 December 2026: menus on the controller, frame rate, loading times, pictures,
## and "look for visual errors also like when mining, does it look right").
## `play.gd -- look` plays these steps instead of batches 1 to 3. It is run twice by `look.sh`:
##   - with no window: the menus, the loading times and the frame rate round the land (the game's own work a frame);
##   - with a window (xvfb): the same steps again for the pictures, the contact sheets (a strip of frames of one action,
##     cut round the player, that Claude looks at) and the automatic picture checks (which pictures are on the screen
##     in each step: blank ones, old-look ones, a thing that changes look in the middle of an action).
## Drawing in software is slow, so the windowed run's frame times are not used.

const Pad := preload("res://tests/bot/pad.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Title := preload("res://scripts/ui/title.gd")
const Art := preload("res://scripts/art.gd")

const FILM_BOX := Vector2(100, 72)      # the part of the 640 x 360 screen a contact sheet's frame keeps, round its middle
const CENSUS_EVERY := 12                # frames between two looks at which pictures are on the screen
const AREAS := ["quarry", "watchpost", "roost", "den", "cairns", "gorge", "fault", "scrapyard"]
const AREA_NAMES := {"mouth": "The cave mouth", "quarry": "The Old Quarry", "watchpost": "The Watchpost",
	"roost": "The Slinger Roost", "den": "The Hound Den (snow)", "cairns": "The Cairns", "gorge": "The Gorge",
	"fault": "The Fault", "scrapyard": "Outside the Scrapyard", "night": "The cave mouth at night"}

var b                                   # the bot (play.gd)
var window := false
var menus: Array = []                   # [{screen, button, ok, open_ms, notes: []}]
var title_items: Array = []
var tour: Array = []                    # [{area, mean_ms, p95_ms, worst_ms, slow, n, nodes, memory_mb}]
var census := {}                        # picture file -> {n, steps: {step: n}}
var blank := {}                         # "parent/node" -> {n, steps}
var films: Array = []                   # [{name, title, frames, every}]
var _film := {}                         # the film being made now ({} none)
var _tick := 0
var real_speed := false                 # hold the game to 60 frames a second of real time (`_on_frame` sleeps the rest)
var _paced_us := 0
var _boss_film := false
var _pending := {}                      # a film to start when the tool first strikes (`start_pending`)
var _names := {}                        # a texture's id -> its picture file (from Art's cache)
var grey := {"on": false, "frames": 0, "run": 0, "longest": 0}   # frames with land in view not painted yet
var still_swaps: Array = []             # standing still: the frames on which a piece of the ground got a new picture


func _init(bot) -> void:
	b = bot
	window = DisplayServer.get_name() != "headless"
	b.process_frame.connect(_on_frame)


# --- Each frame: the contact sheet being filmed, and the census of pictures --------------------------------------

func _on_frame() -> void:
	_tick += 1
	if real_speed:
		var now := Time.get_ticks_usec()
		var due := _paced_us + 16667
		if _paced_us > 0 and now < due:
			OS.delay_usec(due - now)
			b._slept_us += due - now
			_paced_us = due
		else:
			_paced_us = now
	var g = b._game()
	if g != null and grey["on"]:
		if grey_now() > 0:
			grey["frames"] += 1
			grey["run"] += 1
			grey["longest"] = maxi(grey["longest"], grey["run"])
		else:
			grey["run"] = 0
	if g == null or not window:
		return
	if _boss_film and _film.is_empty() and g.crown != null and str(g.crown.stage) == "fight":
		# (once he is close: the bot and him trading blows)
		var boss = b._boss_node()
		var p = b._player()
		if boss != null and is_instance_valid(boss) and p != null and boss.global_position.distance_to(p.global_position) < 150.0:
			_boss_film = false
			film("rattlecrown", "Rattlecrown close up, the first exchange", 3, Callable(), 2.4, 100)
	if not _film.is_empty():
		_film_frame()
	if _tick % (2 if not _film.is_empty() else CENSUS_EVERY) == 0:
		_census(str(b.cur.get("name", "")))


## Starts a contact sheet: a frame every `every` frames, cut round `centre` (a Callable giving a world point; the player
## if empty), `zoom` times FILM_BOX. `most` frames at most; `ring` keeps only the last `ring` frames until `keep_after`
## is set (for "the moment a goblin dies").
func film(name: String, title: String, every := 3, centre := Callable(), zoom := 1.0, most := 60, ring := 0) -> void:
	if not window:
		return
	_film = {"name": name, "title": title, "every": every, "centre": centre, "zoom": zoom, "most": most, "ring": ring,
		"frames": [], "n": 0, "after": -1, "kills": _kills()}


## A film that starts the moment the tool first strikes (play.gd's `_work_at` asks `start_pending`).
func film_at_work(name: String, title: String, every := 3, zoom := 1.0, most := 60) -> void:
	_pending = {"name": name, "title": title, "every": every, "zoom": zoom, "most": most}


func start_pending() -> void:
	if _pending.is_empty():
		return
	var f := _pending
	_pending = {}
	film(f["name"], f["title"], f["every"], Callable(), f["zoom"], f["most"])


## Standing still on open ground for five seconds, the whole screen filmed: does anything flicker? Also counts the frames
## on which a piece of the ground got a new picture (land_view.gd paints a chunk again when something on it changes).
func still_watch() -> void:
	var g = b._game()
	b.pad.walk(Vector2.ZERO)
	b.pad.aim(Vector2.ZERO)
	await b.pad.frames(30)
	var seen := {}
	for key in g.land.chunks:
		var c: Dictionary = g.land.chunks[key]
		if c["sprite"] != null:
			seen[key] = (c["sprite"] as Sprite2D).texture
	if window:
		film("still", "Standing still for five seconds (the whole screen)", 2, func(): return g.rig.global_position if g.get("rig") != null else b._player().global_position, 5.0, 150)
	for k in 300:
		await b.process_frame
		var swapped := 0
		for key in g.land.chunks:
			var c: Dictionary = g.land.chunks[key]
			if c["sprite"] != null and seen.get(key) != (c["sprite"] as Sprite2D).texture:
				seen[key] = (c["sprite"] as Sprite2D).texture
				swapped += 1
		if swapped > 0:
			still_swaps.append([k, swapped])
	cut()
	b._note("standing still for 300 frames: the ground got a new picture on %d frame(s)%s" % [still_swaps.size(), (" (" + ", ".join(still_swaps.map(func(s): return str(s[0]))) + ")") if not still_swaps.is_empty() else ""])


func cut() -> void:
	if _film.is_empty():
		return
	var dir: String = b.out + "/film/" + str(_film["name"])
	DirAccess.make_dir_recursive_absolute(dir)
	var k := 0
	for im: Image in _film["frames"]:
		im.save_png("%s/%03d.png" % [dir, k])
		k += 1
	films.append({"name": _film["name"], "title": _film["title"], "frames": k, "every": _film["every"], "step": str(b.cur.get("name", ""))})
	b._note("contact sheet \"%s\": %d frames, one every %d" % [_film["title"], k, _film["every"]])
	_film = {}


func _film_frame() -> void:
	var f := _film
	f["n"] = int(f["n"]) + 1
	if int(f["n"]) % int(f["every"]) != 0:
		return
	var p = b._player()
	if p == null:
		return
	var at: Vector2 = (f["centre"] as Callable).call() if (f["centre"] as Callable).is_valid() else p.global_position
	var screen: Vector2 = b.root.get_visible_rect().size
	var img: Image = b.root.get_texture().get_image()
	var sc: float = float(img.get_width()) / screen.x
	var mid: Vector2 = (p.get_canvas_transform() * at) * sc
	var box: Vector2 = FILM_BOX * float(f["zoom"]) * sc
	var r := Rect2i(Vector2i(mid - box * 0.5), Vector2i(box))
	r.position = r.position.clamp(Vector2i.ZERO, Vector2i(img.get_width(), img.get_height()) - r.size)
	(f["frames"] as Array).append(img.get_region(r))
	var ring := int(f["ring"])
	if ring > 0 and int(f["after"]) < 0:
		if (f["frames"] as Array).size() > ring:
			(f["frames"] as Array).pop_front()
		if _kills() > int(f["kills"]):
			f["after"] = ring / 2
		return
	if int(f["after"]) > 0:
		f["after"] = int(f["after"]) - 1
		if int(f["after"]) == 0:
			cut()
		return
	if (f["frames"] as Array).size() >= int(f["most"]):
		cut()


func _kills() -> int:
	var g = b._game()
	var n := 0
	if g != null and g.foes != null:
		for i in g.foes.fallen:
			n += (g.foes.fallen[i] as Dictionary).size()
	return n


## Which picture files are on the screen now (every Sprite2D and AnimatedSprite2D in view), counted for the step.
func _census(step: String) -> void:
	var g = b._game()
	var view: Rect2 = b.root.get_visible_rect().grow(24.0)
	var stack: Array = [g]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		for c in n.get_children():
			stack.append(c)
		var tex: Texture2D = null
		if n is Sprite2D:
			tex = (n as Sprite2D).texture
		elif n is AnimatedSprite2D:
			var a := n as AnimatedSprite2D
			if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
				tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		else:
			continue
		var ci := n as CanvasItem
		if ci.modulate.a <= 0.01 or ci.self_modulate.a <= 0.01:
			continue
		if not view.has_point(ci.get_global_transform_with_canvas().origin):
			continue
		if tex == null:
			var key := "%s/%s" % [str(n.get_parent().name).rstrip("0123456789"), str(n.name).rstrip("0123456789")]
			_count(blank, key, step)
			continue
		_count(census, _path_of(tex), step)


func _count(d: Dictionary, key: String, step: String) -> void:
	if not d.has(key):
		d[key] = {"n": 0, "steps": {}}
	d[key]["n"] = int(d[key]["n"]) + 1
	d[key]["steps"][step] = int(d[key]["steps"].get(step, 0)) + 1


func _path_of(tex: Texture2D) -> String:
	if tex is AtlasTexture and (tex as AtlasTexture).atlas != null:
		tex = (tex as AtlasTexture).atlas
	if tex.resource_path != "":
		return tex.resource_path.get_slice("::", 0)
	var id := tex.get_instance_id()
	if not _names.has(id):
		# Pictures are loaded by Art.texture (an ImageTexture made from the file): find which file this one was.
		for k in Art._cache:
			var v = Art._cache[k]
			if v is Texture2D:
				_names[(v as Texture2D).get_instance_id()] = "res://art/" + str(k)
		if not _names.has(id):
			_names[id] = "(made in code)"
	return _names[id]


# --- The menus on the controller -----------------------------------------------------------------------------------

## The title's list on the cross: does every row come up, and does it go round?
func title_tour(title) -> void:
	var start: int = title.cursor
	var seen: Array = [start]
	for k in Title.ITEMS.size():
		await b.pad.press(JOY_BUTTON_DPAD_DOWN)
		seen.append(title.cursor)
	title_items = seen.map(func(c): return str(Title.ITEMS[c][1]))
	var all := true
	for k in Title.ITEMS.size():
		if not (k in seen):
			all = false
	var row := {"screen": "Title screen", "button": "the cross, down", "ok": all and title.cursor == start, "open_ms": -1.0,
		"notes": ["the cross went through %s" % " > ".join(title_items)]}
	if not all:
		row["notes"].append("PROBLEM: some rows of the title cannot be reached with the cross")
	elif title.cursor != start:
		row["notes"].append("the list does not go round from the bottom to the top")
	menus.append(row)
	# Back where it was.
	var tries := 0
	while title.cursor != start and tries < 8:
		await b.pad.press(JOY_BUTTON_DPAD_UP)
		tries += 1


## Opens a screen with `button`, checks it came up (`is_open`), runs `inside` (moves in it; returns notes), takes its
## picture, then backs out with `out` (pressed up to 4 times). One row of the menus' table.
func _screen(name: String, button: JoyButton, button_name: String, is_open: Callable, inside: Callable, out: JoyButton, out_name: String, shot: String) -> bool:
	var row := {"screen": name, "button": button_name, "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	var t0 := Time.get_ticks_usec()
	await b.pad.press(button, 4, 2)
	var opened: bool = await b._until(is_open, 1.5)
	if not opened:
		row["ok"] = false
		row["notes"].append("PROBLEM: %s did not open %s" % [button_name, name.to_lower()])
		b._fail("%s did not open %s" % [button_name, name.to_lower()])
		return false
	row["open_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	await b.pad.frames(12)
	if inside.is_valid():
		for n in await inside.call():
			row["notes"].append(n)
			if str(n).begins_with("PROBLEM: "):
				row["ok"] = false
				b._fail(str(n).substr(9))
			else:
				b._note(str(n))
	if shot != "":
		await b._shot(shot)
	var tries := 0
	while is_open.call() and tries < 4:
		await b.pad.press(out, 4, 14)
		tries += 1
	if is_open.call():
		row["ok"] = false
		row["notes"].append("PROBLEM: %s would not close with %s" % [name.to_lower(), out_name])
		b._fail("%s would not close with %s" % [name.to_lower(), out_name])
		return false
	row["notes"].append("closed with %s%s" % [out_name, "" if tries == 1 else " (%d presses)" % tries])
	await b.pad.frames(10)
	if b.paused:
		row["ok"] = false
		row["notes"].append("PROBLEM: the game stayed paused after %s closed" % name.to_lower())
		b._fail("the game stayed paused after %s closed" % name.to_lower())
		b.paused = false
	return true


func pause_menu() -> void:
	var g = b._game()
	var inside := func():
		var names: Array = [b._focused()]
		for k in 6:
			await b.pad.press(JOY_BUTTON_DPAD_DOWN)
			if b._focused() == names[-1]:
				break
			names.append(b._focused())
		var notes: Array = ["the cross went through %s" % " > ".join(names)]
		if names.size() < 5:
			notes.append("PROBLEM: only %d of the pause menu's 5 buttons could be reached with the cross" % names.size())
		var tries := 0
		while b._focused() != names[0] and tries < 8:
			await b.pad.press(JOY_BUTTON_DPAD_UP)
			tries += 1
		return notes
	await _screen("Pause menu", JOY_BUTTON_START, "Start", func(): return g.pause_menu.is_open(), inside, JOY_BUTTON_B, "B", "menu_pause")
	await _screen("Pause menu (closed with Start)", JOY_BUTTON_START, "Start", func(): return g.pause_menu.is_open(), Callable(), JOY_BUTTON_START, "Start", "")


func inventory() -> void:
	var g = b._game()
	var packs = g.packs
	var inside := func():
		var v = packs.views[0]
		var notes: Array = []
		var was: int = v.slot
		await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
		if v.slot == was and v.side == 0:
			notes.append("PROBLEM: the cross (right) did not move the inventory's cursor")
		else:
			notes.append("the cross moves the cursor (slot %d to %d)" % [was, v.slot])
		await b.pad.press(JOY_BUTTON_DPAD_LEFT)
		await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER)
		if v.page != 1:
			notes.append("PROBLEM: RB did not turn to the Character page")
		else:
			notes.append("RB turns to the Character page")
			await b.pad.frames(10)
			await b._shot("menu_character")
			await b.pad.press(JOY_BUTTON_LEFT_SHOULDER)
			if v.page != 0:
				notes.append("PROBLEM: LB did not turn back to the inventory")
		return notes
	await _screen("Inventory", JOY_BUTTON_LEFT_STICK, "the left stick's click", func(): return packs.is_open(0), inside, JOY_BUTTON_B, "B", "menu_inventory")
	await _screen("Inventory (closed with Start)", JOY_BUTTON_LEFT_STICK, "the left stick's click", func(): return packs.is_open(0), Callable(), JOY_BUTTON_START, "Start", "")


## The whole map: HOLD the right stick's click (version 138; M on keys). A tap of it swaps the weapon, as before.
## (Until version 138 a character on the starting kit could not open the map on a controller at all: the click was
## the weapon swap. The bot found that.)
func map(after_load := false) -> void:
	var g = b._game()
	var charts = g.charts
	var name := "Whole map" + (" (after loading)" if after_load else "")
	var weapon_was := str(g.builds[0].weapon())
	var row := {"screen": name, "button": "the right stick, held", "ok": true, "open_ms": -1.0, "notes": []}
	b.pad.hold(JOY_BUTTON_RIGHT_STICK)
	var opened: bool = await b._until(func(): return charts.is_open, 1.5)
	b.pad.release(JOY_BUTTON_RIGHT_STICK)
	await b.pad.frames(6)
	if opened:
		if str(g.builds[0].weapon()) != weapon_was:
			row["ok"] = false
			row["notes"].append("PROBLEM: holding the right stick opened the map AND swapped the %s for the %s" % [weapon_was, g.builds[0].weapon()])
			b._fail("holding the right stick opened the map and swapped the weapon too")
		if not charts.is_open:
			row["ok"] = false
			row["notes"].append("PROBLEM: the map shut again when the stick was let go")
			b._fail("the map shut when the held stick was let go")
			menus.append(row)
			return
		await b.pad.frames(20)
		await b._shot("menu_map")
		await b.pad.press(JOY_BUTTON_B, 4, 14)
		if charts.is_open:
			row["ok"] = false
			row["notes"].append("PROBLEM: the map would not close with B")
			b._fail("the map would not close with B")
			await b._close_screens()
		else:
			row["notes"].append("opens when the right stick is held (%.2f s), closes with B" % charts.MAP_HOLD)
		# And a tap still swaps the weapon (where there is one to swap to), without the map.
		if g.can_swap and not charts.is_open:
			await b.pad.press(JOY_BUTTON_RIGHT_STICK, 4, 10)
			if charts.is_open or str(g.builds[0].weapon()) == weapon_was:
				row["ok"] = false
				row["notes"].append("PROBLEM: a tap of the right stick did not swap the weapon (%s)" % ("the map opened" if charts.is_open else "nothing happened"))
				b._fail("a tap of the right stick did not swap the weapon")
				await b._close_screens()
			else:
				row["notes"].append("a tap still swaps the weapon")
			var tries := 0
			while str(g.builds[0].weapon()) != weapon_was and tries < 4:
				await b.pad.press(JOY_BUTTON_RIGHT_STICK, 4, 10)
				tries += 1
		menus.append(row)
		return
	row["ok"] = false
	if str(g.builds[0].weapon()) != weapon_was:
		var t := "GAME BUG: on a controller the whole map cannot be opened: holding the right stick swapped the %s for the %s instead" % [weapon_was, g.builds[0].weapon()]
		row["notes"].append("PROBLEM: " + t)
		b._fail(t)
		var tries := 0
		while str(g.builds[0].weapon()) != weapon_was and tries < 4:
			await b.pad.press(JOY_BUTTON_RIGHT_STICK, 4, 10)
			tries += 1
	else:
		row["notes"].append("PROBLEM: holding the right stick did nothing (no map, no swap)")
		b._fail("holding the right stick did not open the map")
	menus.append(row)


func _on_land(g, text: String) -> bool:
	return g.interactables.any(func(it): return str(it.get("text", "")).begins_with(text))


## Walks to the thing whose interactable says `text`, and stands in its reach. False if it could not.
func _walk_to_use(text: String) -> bool:
	var g = b._game()
	for it in g.interactables:
		if str(it.get("text", "")).begins_with(text):
			var at: Vector2 = it["at"]
			var nav = g.foes.nav
			var c := Nav.tile_of(at)
			var best := Vector2.INF
			for r in range(0, 4):
				for j in range(-r, r + 1):
					for i in range(-r, r + 1):
						var t := c + Vector2i(i, j)
						var m := Nav.middle_of(t)
						if nav.is_free(t) and m.distance_to(at) < float(it.get("radius", 40.0)) * 0.8 and nav.steps(b._player().global_position, m) >= 0:
							if best == Vector2.INF or m.distance_to(at) < best.distance_to(at):
								best = m
				if best != Vector2.INF:
					break
			if best == Vector2.INF:
				b._note("no open ground in reach of \"%s\"" % text)
				return false
			return await b._walk_to(best, 6.0, text.to_lower())
	b._note("nothing on the land says \"%s\"" % text)
	return false


func forge() -> void:
	var g = b._game()
	if not await _walk_to_use("Use the forge" if _on_land(g, "Use the forge") else "Go down to the forge"):      # (its words until version 162)
		menus.append({"screen": "Forge", "button": "Y", "ok": false, "open_ms": -1.0, "notes": ["PROBLEM: the bot could not get to the forge's door"]})
		return
	await b.pad.frames(10)
	if g.room != null and g.room.wanted() and not await _down_to_the_forge(g):
		return
	var inside := func():
		var notes: Array = []
		for d in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
			await b.pad.press(d)
		notes.append("the cross moves about in it")
		return notes
	await _screen("Forge", JOY_BUTTON_Y, "Y (use)", func(): return g.hall != null and g.hall.is_open, inside, JOY_BUTTON_B, "B", "menu_forge")
	await b._clear_cards()
	if g.room != null and g.room.holds(0):
		if await _walk_in_room(g, 3):
			await b.pad.press(JOY_BUTTON_Y)
			await b.pad.frames(40)
		if g.room.holds(0):
			b._fail("the stairs did not lead up out of the forge room")
			g.room.clear()


## With the forge room on (versions 150 to 162, and since then the lab's switch): the door leads down. Down with Y, then over to the forge, on the stick.
func _down_to_the_forge(g) -> bool:
	await b.pad.press(JOY_BUTTON_Y)
	await b.pad.frames(40)
	var ok: bool = g.room.holds(0)
	menus.append({"screen": "Forge room", "button": "Y", "ok": ok, "open_ms": -1.0, "notes": ["down the stairs" if ok else "PROBLEM: the door did not lead down into the forge's room"]})
	if not ok:
		b._fail("the door did not lead down into the forge's room")
		return false
	await b._shot("forge_room")
	if not await _walk_in_room(g, 0):
		menus.append({"screen": "Forge", "button": "Y", "ok": false, "open_ms": -1.0, "notes": ["PROBLEM: the bot could not walk to the forge in its room"]})
		b._fail("the bot could not walk to the forge in its room")
		g.room.clear()
		return false
	await b.pad.frames(10)
	return true


## Walks the double to one of the room's places (forge_room.gd `spots`: 0 the forge, 3 the stairs), round the anvil's south.
func _walk_in_room(g, k: int) -> bool:
	var d = g.room.doubles[0]
	var goal: Vector2 = g.room.spots[k]["at"]
	for at in [Vector2(d.global_position.x, 13.0 * 32.0), Vector2(goal.x, 13.0 * 32.0), goal]:
		for t in 300:
			var way: Vector2 = at - d.global_position
			if way.length() < 10.0 or (at == goal and g.room.spot_of(0) == k and way.length() < 40.0):
				break
			b.pad.walk(way.normalized())
			await b.pad.frames(1)
	b.pad.walk(Vector2.ZERO)
	await b.pad.frames(4)
	return g.room.spot_of(0) == k


func station(kind: String) -> void:
	var g = b._game()
	var nice: String = kind.capitalize()
	if not await _walk_to_use("Use the " + kind):
		menus.append({"screen": nice, "button": "Y", "ok": false, "open_ms": -1.0, "notes": ["PROBLEM: the bot could not get to the %s" % kind]})
		return
	await b.pad.frames(10)
	var scr = g.stations.screen
	var inside := func():
		var notes: Array = []
		var rows: int = scr.rows().size()
		await b.pad.press(JOY_BUTTON_DPAD_RIGHT)
		if rows > 1 and scr.row == 0:
			notes.append("PROBLEM: the cross (right) did not move along the %s's slips" % kind)
		else:
			notes.append("%d slips on its first page; the cross moves along them" % rows)
		var pages: int = scr.pages().size()
		if pages > 1:
			var seen := 1
			for k in pages - 1:
				var was: int = scr.page
				await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER)
				if scr.page != was:
					seen += 1
			notes.append("RB turned through %d of its %d pages" % [seen, pages])
			if seen < pages:
				notes.append("PROBLEM: RB did not reach every page of the %s" % kind)
			await b.pad.press(JOY_BUTTON_RIGHT_SHOULDER)
		return notes
	await _screen(nice, JOY_BUTTON_Y, "Y (use)", func(): return scr.is_open and scr.kind == kind, inside, JOY_BUTTON_B, "B", "menu_" + kind)


## The lab, from the pause menu (Start, then the cross to "Lab: change numbers", then A).
func lab() -> void:
	var g = b._game()
	var row := {"screen": "Lab (from the pause menu)", "button": "Start, then A on Lab", "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	await b.pad.press(JOY_BUTTON_START)
	if not await b._until(func(): return g.pause_menu.is_open(), 2.0):
		row["ok"] = false
		row["notes"].append("PROBLEM: Start did not open the pause menu")
		return
	var tries := 0
	while not b._focused().begins_with("LAB") and tries < 6:
		await b.pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	var t0 := Time.get_ticks_usec()
	await b.pad.press(JOY_BUTTON_A, 4, 2)
	if not await b._until(func(): return g.lab_screen != null and g.lab_screen.is_open, 1.5):
		row["ok"] = false
		row["notes"].append("PROBLEM: A on Lab did not open the lab")
		b._fail("A on Lab in the pause menu did not open the lab")
		await b._close_screens()
		return
	row["open_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	await b.pad.frames(12)
	var was: String = b._focused()
	await b.pad.press(JOY_BUTTON_DPAD_DOWN)
	row["notes"].append("the cross moves between its buttons" if b._focused() != was else "the cross did not move the lab's focus (it may start on a page with one button)")
	await b._shot("menu_lab")
	await b.pad.press(JOY_BUTTON_B, 4, 14)
	if g.lab_screen.is_open:
		row["ok"] = false
		row["notes"].append("PROBLEM: the lab would not close with B")
		b._fail("the lab would not close with B")
	else:
		row["notes"].append("closed with B" + (", back to the pause menu" if g.pause_menu.is_open() else ""))
	await b._close_screens()


# --- Frame rate round the land --------------------------------------------------------------------------------------

## Takes the player to `area` (a named place of the map, "mouth" or "night"), walks about it, and times the frames.
func area(name: String) -> void:
	var g = b._game()
	var nav = g.foes.nav
	var at: Vector2
	if name in ["mouth", "night"]:
		at = b._player().spawn_point
	else:
		var s = g.map.sites.get(name)
		if s == null:
			b._note("this world has no %s" % name)
			return
		var t := Vector2i((s["at"] as Vector2).round())
		at = Vector2.INF
		for r in range(0, 10):
			for k in 16:
				var a := float(k) * TAU / 16.0
				var tt := t + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
				if nav.is_free(tt):
					at = Nav.middle_of(tt)
					break
			if at != Vector2.INF:
				break
		if at == Vector2.INF:
			b._note("no open ground near the %s" % name)
			return
	LandLight.fixed = 1.0 if name == "night" else 0.0
	# Jumps there as a journey would, WITHOUT waiting for the land to be painted (the debug mode's teleport waits):
	# how long is the ground round you bare grey?
	var g2 = b._game()
	# (Played at the real speed of 60 frames a second here, not faster: the land is painted on threads in real time,
	# so a bot running ahead of the clock would walk off the painted land sooner than a player can.)
	real_speed = true
	var t0 := Time.get_ticks_usec()
	b._player().get_up(at, 0.0)
	if g2.rig != null:
		g2.rig.snap()
	b._skip = 2
	b._frame_ms = PackedFloat32Array()
	b._frame_at = PackedFloat32Array()
	var bare := 0
	await b.process_frame
	while grey_now() > 0 and Time.get_ticks_usec() - t0 < 30000000:
		await b.process_frame
		bare += 1
		if bare == 600 and OS.get_environment("BOT_TRACE") != "":
			var land = g2.land
			var view: Rect2 = land.rig.view_rect()
			var size: float = land.CHUNK
			for cy in range(floori(view.position.y / size), floori((view.end.y - 1.0) / size) + 1):
				for cx in range(floori(view.position.x / size), floori((view.end.x - 1.0) / size) + 1):
					var c = land.chunks.get(LandMap.chunk_key(cx, cy))
					print("BOT grey? ", cx, ",", cy, " ", "none" if c == null else ("no sprite" if c["sprite"] == null else "ok"), " asked ", land._asked.has(LandMap.chunk_key(cx, cy)), " view ", view)
	var took := (Time.get_ticks_usec() - t0) / 1000000.0
	b.loading_s.append(["Jumping to %s: until the ground round you is painted" % AREA_NAMES.get(name, name).to_lower().replace("the ", "", ), took])
	# Then the first two seconds there.
	await b.pad.frames(120)
	var settle := _numbers(b._frame_ms)
	b._frame_ms = PackedFloat32Array()
	b._frame_at = PackedFloat32Array()
	if window and name != "night":
		await b._shot("area_" + name)
	# Then walking about it.
	var home := at
	var walked := 0
	grey = {"on": true, "frames": 0, "run": 0, "longest": 0}
	for k in 80:
		if walked >= 3:
			break
		var tile := Nav.tile_of(home) + Vector2i(b.rng.randi_range(-10, 10), b.rng.randi_range(-10, 10))
		if not nav.is_free(tile):
			continue
		var steps_to: int = nav.steps(b._player().global_position, Nav.middle_of(tile))
		if steps_to < 3 or steps_to > 24:
			continue
		b.dbg.heal(0)
		if await b._walk_to(Nav.middle_of(tile), 12.0, "a spot at %s" % AREA_NAMES.get(name, name).to_lower()):
			walked += 1
		await b._clear_cards()
		await b._close_screens()
	if walked == 0:
		b._note("found nowhere to walk to round %s" % AREA_NAMES.get(name, name).to_lower())
	var f := _numbers(b._frame_ms)
	grey["on"] = false
	f["grey_frames"] = grey["frames"]
	f["grey_longest"] = grey["longest"]
	f["bare_frames"] = bare
	f["area"] = AREA_NAMES.get(name, name)
	f["settle"] = settle
	f["arrive_s"] = took
	f["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	f["memory_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	real_speed = false
	f["foes"] = (b.dbg.foes_near(b._player().global_position, 600.0, false) as Array).size()
	tour.append(f)
	b._note("%s: frames mean %.1f ms, 95%% under %.1f ms, worst %.1f ms (first 2 s there: worst %.1f ms); %d nodes; ground grey for %.1f s on arriving (%d frames), grey land in view on %d frames while walking" % [f["area"], f["mean_ms"], f["p95_ms"], f["worst_ms"], settle["worst_ms"], f["nodes"], took, bare, grey["frames"]])
	LandLight.fixed = 0.0


## How many pieces (chunks) of the land in view have no painting yet: they show as bare grey.
func grey_now() -> int:
	var land = b._game().land
	if land == null or land.rig == null:
		return 0
	var view: Rect2 = land.rig.view_rect()
	var size: float = land.CHUNK
	var n := 0
	for cy in range(floori(view.position.y / size), floori((view.end.y - 1.0) / size) + 1):
		for cx in range(floori(view.position.x / size), floori((view.end.x - 1.0) / size) + 1):
			var c = land.chunks.get(LandMap.chunk_key(cx, cy))
			if c == null or c["sprite"] == null:
				n += 1
	return n


func _numbers(ms: PackedFloat32Array) -> Dictionary:
	var a := Array(ms)
	a.sort()
	var n := a.size()
	if n == 0:
		return {"n": 0, "mean_ms": 0.0, "p95_ms": 0.0, "worst_ms": 0.0, "slow": 0}
	var total := 0.0
	var slow := 0
	for v in a:
		total += v
		if v > b.SLOW_MS:
			slow += 1
	return {"n": n, "mean_ms": total / n, "p95_ms": a[mini(n - 1, int(n * 0.95))], "worst_ms": a[n - 1], "slow": slow}


# --- Contact sheets of actions ------------------------------------------------------------------------------------

func walk_film() -> void:
	b.dbg.heal(0)
	film("walk", "Walking down, right, up and left", 5, Callable(), 1.0, 80)
	for d in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		b.pad.walk(d)
		await b.pad.frames(48)
	b.pad.walk(Vector2.ZERO)
	await b.pad.frames(20)
	cut()


func dodge_film() -> void:
	film("dodge", "Dodging (A) down, right, up and left", 2, Callable(), 1.2, 100)
	for d in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		b.pad.walk(d)
		await b.pad.frames(6)
		await b.pad.press(JOY_BUTTON_A, 4, 20)
		b.pad.walk(Vector2.ZERO)
		await b.pad.frames(10)
	cut()


## Strikes the air with a weapon: three blows to the right, three down, then its rune (RB, held a second).
func weapon_film(weapon: String) -> void:
	if not await b._arm(weapon):
		return
	b.dbg.heal(0)
	await b.pad.frames(20)
	film("weapon_" + weapon, "The %s: three blows right, three down, then its rune" % weapon, 3, Callable(), 1.3, 90)
	for d in [Vector2.RIGHT, Vector2.DOWN]:
		b.pad.aim(d)
		await b.pad.frames(4)
		for k in 3:
			await b.pad.press(JOY_BUTTON_X, 4, 14)
		await b.pad.frames(20)
	b.pad.aim(Vector2.RIGHT)
	b.pad.hold(JOY_BUTTON_RIGHT_SHOULDER)
	await b.pad.frames(60)
	b.pad.release(JOY_BUTTON_RIGHT_SHOULDER)
	await b.pad.frames(50)
	b.pad.aim(Vector2.ZERO)
	cut()


## Films round the player during the next fight, keeping the frames round the first enemy to fall.
func kill_film() -> void:
	film("kill", "A goblin falling to the hammer", 2, Callable(), 1.6, 400, 40)


func boss_film() -> void:
	_boss_film = window


func report() -> Dictionary:
	return {"still_swaps": still_swaps, "menus": menus, "title_items": title_items, "tour": tour, "census": census, "blank": blank, "films": films}


# --- Version 160's menus (the forge, the stations, the shop, the smith, the waystones redrawn) -------------------------

## Every page of a station's board: the cross walks the slips, and walking off the board's side turns to the next page
## (version 160); there is no "Leave" slip any more. A picture of each page.
func station_pages(kind: String) -> void:
	var g = b._game()
	var scr = g.stations.screen
	var row := {"screen": kind.capitalize() + " (every page)", "button": "opened by the bot", "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	scr.open(0, kind)
	await b.pad.frames(12)
	if not scr.is_open:
		row["ok"] = false
		row["notes"].append("PROBLEM: the %s's screen did not open" % kind)
		return
	var pages: int = scr.pages().size() if scr.pages().size() > 0 else 1
	for p in pages:
		var names: Array = scr.rows()
		if names.any(func(n): return str(n).to_lower().begins_with("leave")):
			row["ok"] = false
			row["notes"].append("PROBLEM: page %d of the %s still has a Leave slip" % [p + 1, kind])
		await b._shot("menu160_%s_p%d" % [kind, p + 1])
		var was_page: int = scr.page
		var steps := 0
		while scr.page == was_page and steps < 60:
			await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 3)
			steps += 1
		if p < pages - 1:
			if scr.page == was_page:
				row["ok"] = false
				row["notes"].append("PROBLEM: walking right off the %s's page %d did not turn to the next" % [kind, p + 1])
				break
			row["notes"].append("page %d (%d slips): %d presses right turned to page %d" % [p + 1, names.size(), steps, scr.page + 1])
		else:
			row["notes"].append("page %d (%d slips), the last: %s" % [p + 1, names.size(), "walking right went round to page %d" % (scr.page + 1) if scr.page != was_page else "walking right stays on it"])
	await b.pad.press(JOY_BUTTON_B, 4, 14)
	if scr.is_open:
		row["ok"] = false
		row["notes"].append("PROBLEM: B did not close the %s" % kind)
		scr.close()
	else:
		row["notes"].append("closed with B")
	for n in row["notes"]:
		if str(n).begins_with("PROBLEM: "):
			b._fail(str(n).substr(9))
		else:
			b._note(str(n))
	await b.pad.frames(10)


## A screen opened by the bot (its way there is another check's), looked round with the cross and LB/RB, pictured,
## closed with B.
func opened(name: String, opener: Callable, is_open: Callable, shot: String, turn := JOY_BUTTON_INVALID, turn_name := "") -> void:
	var row := {"screen": name, "button": "opened by the bot", "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	opener.call()
	await b.pad.frames(14)
	if not is_open.call():
		row["ok"] = false
		row["notes"].append("PROBLEM: %s did not open" % name)
		b._fail("%s did not open" % name)
		return
	await b._shot(shot)
	for d in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP]:
		await b.pad.press(d, 3, 4)
	if turn != JOY_BUTTON_INVALID:
		await b.pad.press(turn, 4, 10)
		await b._shot(shot + "_turned")
		row["notes"].append("%s pressed and pictured" % turn_name)
	var tries := 0
	while is_open.call() and tries < 4:
		await b.pad.press(JOY_BUTTON_B, 4, 14)
		tries += 1
	if is_open.call():
		row["ok"] = false
		row["notes"].append("PROBLEM: %s would not close with B" % name)
		b._fail("%s would not close with B" % name)
	else:
		row["notes"].append("closed with B" + ("" if tries == 1 else " (%d presses)" % tries))
	await b.pad.frames(10)
	if b.paused:
		row["ok"] = false
		row["notes"].append("PROBLEM: the game stayed paused after %s closed" % name)
		b._fail("the game stayed paused after %s closed" % name)
		b.paused = false
	for n in row["notes"]:
		b._note(str(n))


func menus160() -> void:
	var g = b._game()
	b.dbg.give(0, "tin_bar", 20)
	b.dbg.give(0, "copper_bar", 20)
	b.dbg.give(0, "wood", 20)
	for k in ["smelter", "workbench", "anvil"]:
		await station_pages(k)
	var folk = g.folk
	await opened("Pip's shop", func(): folk.kept_open = true; folk.shop.open(0), func(): return folk.shop.is_open, "menu160_shop", JOY_BUTTON_X, "X (to what he buys)")
	var smith = g.errands.smith if g.get("errands") != null else null
	if smith != null:
		await opened("The smith", func(): smith.open(0), func(): return smith.screen.is_open, "menu160_smith", JOY_BUTTON_RIGHT_SHOULDER, "RB")
	var ws = g.get("waystones")
	if ws != null and not ws.stones.is_empty():
		for s in ws.stones.slice(0, 3):
			folk.stones[s.id] = true
		await opened("The waystones' list", func(): ws.screen.open(0, ws.places("forge_test"), "forge_test"), func(): return ws.screen.is_open, "menu160_waystones")
	await opened("The forge's hall", func(): g.hall.open(0), func(): return g.hall.is_open, "menu160_hall", JOY_BUTTON_RIGHT_SHOULDER, "RB")


# --- The same screens on a keyboard (overnight 24 December 2026: "with controller and keyboard") -------------------

func _key(code: Key, after := 8) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await b.pad.frames(3)
	await b.pad.frames(after)


## One screen on the keys: opened by `open_key` (or by the bot when it is KEY_NONE), the keys in `keys` pressed, then
## `shut_key` until it closes. A row on the menus' table.
func keyed(name: String, open_key: Key, opener: Callable, is_open: Callable, keys: Array, shut_key: Key, shot: String) -> void:
	var row := {"screen": name + " (keyboard)", "button": OS.get_keycode_string(open_key) if open_key != KEY_NONE else "opened by the bot", "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	if open_key != KEY_NONE:
		await _key(open_key, 14)
	else:
		opener.call()
		await b.pad.frames(14)
	if not is_open.call():
		row["ok"] = false
		b._fail("%s did not open on the keyboard (%s)" % [name, row["button"]])
		return
	for k in keys:
		await _key(k, 5)
		if not is_open.call():
			row["ok"] = false
			b._fail("%s closed by itself when %s was pressed" % [name, OS.get_keycode_string(k)])
			return
	await b._shot(shot)
	var tries := 0
	while is_open.call() and tries < 3:
		await _key(shut_key, 12)
		tries += 1
	if is_open.call():
		row["ok"] = false
		b._fail("%s would not close with %s" % [name, OS.get_keycode_string(shut_key)])
	else:
		b._note("%s on the keyboard: %s moved about, %s closed it" % [name, " ".join(keys.map(func(k): return OS.get_keycode_string(k))), OS.get_keycode_string(shut_key)])
	await b.pad.frames(8)


func keys160() -> void:
	var g = b._game()
	var folk = g.folk
	var walk := [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP, KEY_D, KEY_S, KEY_A, KEY_W]
	await keyed("The pause menu", KEY_ESCAPE, Callable(), func(): return g.pause_menu.is_open(), [KEY_DOWN, KEY_UP], KEY_ESCAPE, "keys_pause")
	await keyed("The inventory", KEY_TAB, Callable(), func(): return g.packs.is_open(0), walk + [KEY_E, KEY_Q], KEY_TAB, "keys_inventory")
	await keyed("The whole map", KEY_M, Callable(), func(): return g.charts.is_open, [], KEY_M, "keys_map")
	for k in ["smelter", "workbench", "anvil"]:
		var scr = g.stations.screen
		await keyed("The " + k, KEY_NONE, func(): scr.open(0, k), func(): return scr.is_open, walk + [KEY_C, KEY_C], KEY_ESCAPE, "keys_" + k)
	folk.kept_open = true
	await keyed("Pip's shop", KEY_NONE, func(): folk.shop.open(0), func(): return folk.shop.is_open, walk + [KEY_TAB, KEY_TAB], KEY_ESCAPE, "keys_shop")
	var smith = g.errands.smith if g.get("errands") != null else null
	if smith != null:
		await keyed("The smith", KEY_NONE, func(): smith.open(0), func(): return smith.screen.is_open, walk + [KEY_C], KEY_BACKSPACE, "keys_smith")
	var ws = g.get("waystones")
	if ws != null and not ws.places("forge_test").is_empty():
		await keyed("The waystones' list", KEY_NONE, func(): ws.screen.open(0, ws.places("forge_test"), "forge_test"), func(): return ws.screen.is_open, [KEY_DOWN, KEY_S, KEY_UP, KEY_W], KEY_ESCAPE, "keys_waystones")
	await keyed("The forge's hall", KEY_NONE, func(): g.hall.open(0), func(): return g.hall.is_open, [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_S, KEY_W], KEY_ESCAPE, "keys_hall")


# --- The role trees on the forge's screen, on the controller (the redone trees, 24 December 2026) -----------------

## The cursor of the trees put on a tree's signature with the cross (it starts wherever it was). The trees grow upward
## since version 166: the signature at the foot of its stone, the capstone on top.
func _to_signature(hall, tree: int) -> void:
	for k in 6:
		await b.pad.press(JOY_BUTTON_DPAD_DOWN, 3, 4)
	var tries := 0
	while int(hall.tree) != tree and tries < 8:
		await b.pad.press(JOY_BUTTON_DPAD_RIGHT, 3, 5)
		tries += 1


## Learning on the trees' page with A: two signatures are taken, a third tree's is refused with its reason, a row 2 perk
## of a tree you follow is taken, the capstone without six points is refused. Each press is pictured.
func trees_tour() -> void:
	var g = b._game()
	var lv = g.levels
	if g.get("hall") == null or not lv.has_method("points"):
		return
	var Perks = load("res://scripts/highlands/perks.gd")
	var row := {"screen": "The role trees (learning)", "button": "A", "ok": true, "open_ms": -1.0, "notes": []}
	menus.append(row)
	lv.perks[0] = []
	lv.level = maxi(int(lv.level), 15)
	if g.get("watchpost") != null and g.watchpost.get("journal") != null:
		g.watchpost.journal = "given"          # (the trees wait for the smith's journal: trees_wait.gd)
	g.hall.open(0)
	await b.pad.frames(14)
	var tries := 0
	while g.hall.view != "trees" and tries < 8:
		var names: Array = g.hall.rows()
		if str(names[clampi(int(g.hall.row), 0, names.size() - 1)]) == "Role trees":
			await b.pad.press(JOY_BUTTON_A, 4, 12)
		else:
			await b.pad.press(JOY_BUTTON_DPAD_DOWN, 3, 6)
		tries += 1
	if g.hall.view != "trees":
		b._fail("the forge's Role trees row did not open the trees with A")
		row["ok"] = false
		return
	var want := [["striker", true], ["warden", true], ["mender", false]]
	for w in want:
		var t: int = Perks.TREES.find(w[0])
		await _to_signature(g.hall, t)
		var id: String = g.hall.perk_on()
		await b.pad.press(JOY_BUTTON_A, 4, 20)
		var has: bool = id in (lv.perks[0] as Array)
		var said := str(g.hall.note)
		await b._shot("trees_%s" % w[0])
		if has != bool(w[1]):
			row["ok"] = false
			b._fail("GAME BUG: on the trees' page A on %s's signature (%s) %s" % [w[0], id, "was refused: \"%s\"" % said if w[1] else "learnt it: a third tree"])
		else:
			b._note("%s's signature %s: %s" % [w[0], id, "learnt" if has else "refused, \"%s\"" % said])
	# A row 2 perk of the Striker, then its capstone with too few points in the tree.
	await _to_signature(g.hall, Perks.TREES.find("striker"))
	await b.pad.press(JOY_BUTTON_DPAD_UP, 3, 6)
	var r2: String = g.hall.perk_on()
	await b.pad.press(JOY_BUTTON_A, 4, 20)
	if not (r2 in (lv.perks[0] as Array)):
		row["ok"] = false
		b._fail("GAME BUG: the Striker's row 2 perk %s could not be learnt with its signature owned: \"%s\"" % [r2, str(g.hall.note)])
	else:
		b._note("the Striker's row 2 perk %s learnt" % r2)
	for k in 4:
		await b.pad.press(JOY_BUTTON_DPAD_UP, 3, 4)
	var cap: String = g.hall.perk_on()
	await b.pad.press(JOY_BUTTON_A, 4, 20)
	if cap in (lv.perks[0] as Array):
		row["ok"] = false
		b._fail("GAME BUG: the capstone %s was learnt with only %d points in its tree" % [cap, Perks.in_tree(lv.perks[0], "striker")])
	else:
		b._note("the capstone %s refused: \"%s\"" % [cap, str(g.hall.note)])
	await b._shot("trees_capstone")
	for k in 3:
		if not g.hall.is_open:
			break
		await b.pad.press(JOY_BUTTON_B, 4, 12)
	if g.hall.is_open:
		g.hall.close()
	lv.perks[0] = []
