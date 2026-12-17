extends SceneTree
## THE TEST BOT (17 December 2026, Darren: "I want a way for you to test the game for me").
##
## It plays the game the way a player does: from the title screen, on a controller (tests/bot/pad.gd presses the
## buttons through Godot's own input, so the menus and the player read them exactly as they read a Steam Deck's).
## It makes a new character in a new world, walks about, mines rock and ore, fells a tree, goes back to the title
## through the pause menu, loads the same character and world again and checks that nothing was lost.
## All the while it watches for what a tester would hate: script errors (every one, with where it happened),
## getting stuck (the player not getting anywhere, a screen that never lets go), and slow frames (how long the
## computer took over each frame: the game's own work, not the drawing, which depends on the machine).
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- [seed=123456] [out=/tmp/bot] [shots]
##   tests/bot/run.sh [seed=...]             (the same, plus a quick look through the game's printed output)
##
## "shots" needs a window (leave out --headless; xvfb-run works): it saves pictures in the Highlands at set moments.
## The saves it makes go into a folder of their own (out/saves), never the player's.
## It writes out/report.txt (plain words) and out/report.json, and ends with "BOT PASSED" or "BOT FAILED".
## The bot is not part of the game: tests/ is not stamped.

const Pad := preload("res://tests/bot/pad.gd")
const Save := preload("res://scripts/save.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Title := preload("res://scripts/ui/title.gd")

const TILE := 32.0
const SLOW_MS := 16.7            # a frame that takes longer than this cannot keep 60 a second
const STEP_LIMIT := 90.0         # seconds of game time any one step may take before the bot calls it stuck

## Script errors, caught as they happen (the game's printed output is not needed for this).
class Catcher extends Logger:
	var lock := Mutex.new()
	var seen: Array = []         # [{what, where, kind, count, first_step, trace}]
	var step := ""

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
		var where := "%s:%d (%s)" % [file, line, function]
		var what := rationale if rationale != "" else code
		var trace := ""
		for bt in script_backtraces:
			if bt != null:
				trace += str(bt.format())
		var kind: String = ["error", "warning", "script error", "shader error"][clampi(error_type, 0, 3)]
		lock.lock()
		for s in seen:
			if s["where"] == where and s["what"] == what:
				s["count"] += 1
				lock.unlock()
				return
		seen.append({"what": what, "where": where, "kind": kind, "count": 1, "first_step": step, "trace": trace})
		lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var pad: Pad
var catcher := Catcher.new()
var boot: Node
var out := "/tmp/bot"
var seed_value := 0
var shots := false
var steps: Array = []            # [{name, ok, seconds, notes: [], frames: {n, slow, worst_ms, mean_ms}}]
var cur := {}
var stuck_events: Array = []
var _last_us := 0
var _frame_ms := PackedFloat32Array()
var _skip := 0                    # frames not to time (the one that was the loading screen's)
var expect := {}                  # what was done before saving, to compare after loading
var game_seconds := 0.0
var rng := RandomNumberGenerator.new()   # the bot's own dice (seeded by the world's number: a run repeats exactly)
var loading_s := []                      # [what, seconds of real time] for each world opened


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed_value = int(a.substr(5))
		elif a.begins_with("out="):
			out = a.substr(4).rstrip("/")
		elif a == "shots":
			shots = true
	if seed_value <= 0:
		randomize()
		seed_value = 100000 + randi() % 900000
	rng.seed = seed_value
	OS.add_logger(catcher)
	DirAccess.make_dir_recursive_absolute(out)
	# The bot's saves live with its report, never with the player's own.
	var saves := out + "/saves"
	_wipe(saves)
	Save.root = saves
	pad = Pad.new(self)
	process_frame.connect(_on_frame)
	_play.call_deferred()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + sub)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)


func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	if _skip > 0:
		_skip -= 1
	elif _last_us > 0 and not cur.is_empty():
		_frame_ms.append((now - _last_us) / 1000.0)
	_last_us = now
	game_seconds += 1.0 / 60.0


# --- Steps -------------------------------------------------------------------------------------

func _begin(name: String, section: String) -> void:
	cur = {"name": name, "section": section, "ok": true, "notes": [], "t0": game_seconds}
	_frame_ms = PackedFloat32Array()
	catcher.step = name
	print("BOT  step: " + name)


func _note(text: String) -> void:
	cur["notes"].append(text)
	print("BOT    " + text)


func _fail(text: String) -> void:
	cur["ok"] = false
	_note("PROBLEM: " + text)


func _end() -> void:
	pad.let_go()
	var f := {"n": _frame_ms.size(), "slow": 0, "worst_ms": 0.0, "mean_ms": 0.0}
	var total := 0.0
	for ms in _frame_ms:
		total += ms
		if ms > SLOW_MS:
			f["slow"] += 1
		f["worst_ms"] = maxf(f["worst_ms"], ms)
	if _frame_ms.size() > 0:
		f["mean_ms"] = total / _frame_ms.size()
	cur["frames"] = f
	cur["seconds"] = game_seconds - float(cur["t0"])
	cur.erase("t0")
	steps.append(cur)
	print("BOT  %s %s (%.0f s of play, frames: mean %.1f ms, worst %.1f ms, %d slow)" % ["ok  " if cur["ok"] else "FAIL", cur["name"], cur["seconds"], f["mean_ms"], f["worst_ms"], f["slow"]])
	cur = {}


func _play() -> void:
	await physics_frame
	boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)

	_begin("Title screen to a new character in a new world", "Menus and controller")
	await _new_game()
	_end()
	if _game() == null:
		return _finish()
	await _shot("arrived")

	_begin("Walk round the cave mouth", "Moving about")
	await _wander(4)
	_end()

	_begin("Mine rock with the pickaxe", "Gathering")
	await _mine(LandMap.ROCK, "stone")
	_end()

	_begin("Mine tin ore", "Gathering")
	await _mine(LandMap.TIN, "tin_ore")
	_end()
	await _shot("mined")

	_begin("Fell a tree with the axe", "Gathering")
	await _fell()
	_end()
	await _shot("felled")

	_begin("Pause menu, back to the title", "Menus and controller")
	_remember()
	await _to_title()
	_end()

	_begin("Load the same character and world", "Saving and loading")
	await _load_game()
	_end()

	if _game() != null:
		_begin("Everything still there after loading", "Saving and loading")
		await _compare()
		_end()
		await _shot("loaded")
	_finish()


# --- The menus ---------------------------------------------------------------------------------

func _game():
	var g = boot.get("game")
	return g if is_instance_valid(g) and g.get("tools") != null else null


func _player():
	var g = _game()
	return g.players[0] if g != null and not g.players.is_empty() else null


## Waits until the condition holds, or `limit` seconds of play go by (false then).
func _until(cond: Callable, limit := 20.0) -> bool:
	var t := 0.0
	while not cond.call():
		await physics_frame
		t += 1.0 / 60.0
		if t > limit:
			return false
	return true


func _title_to_highlands() -> bool:
	if not await _until(func(): return is_instance_valid(boot.get("title")), 30.0):
		_fail("the title screen never came up")
		return false
	await pad.frames(50)                       # (it fades in)
	var title = boot.title
	if title.joined.is_empty():
		await pad.press(JOY_BUTTON_A)          # A joins
	elif not (["pad", Pad.DEVICE] in title.joined):
		# Back from a game: the title remembers who was playing. Does the controller still count as them?
		var was: Array = title.joined.duplicate()
		await pad.press(JOY_BUTTON_A)
		if title.joined.size() > was.size():
			_fail("GAME BUG: back on the title after playing on a controller, A joins the controller as a SECOND player (the title remembered the one player as keyboard and mouse). Pressing A again would start a two-player game")
			title.joined = [["pad", Pad.DEVICE]]
			_note("the bot put the title back to one player on the controller to carry on")
	var want := -1
	for i in Title.ITEMS.size():
		if Title.ITEMS[i][0] == "highlands":
			want = i
	var tries := 0
	while is_instance_valid(title) and title.cursor != want and tries < 10:
		await pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	if not is_instance_valid(title) or title.cursor != want:
		_fail("could not move the title's cursor to Highlands with the cross")
		return false
	await pad.press(JOY_BUTTON_A)
	if not await _until(func(): return is_instance_valid(boot.get("pick")), 10.0):
		_fail("A on Highlands did not open the character and world screen")
		return false
	await pad.frames(20)
	return true


## On the pick screen: moves the cursor with the cross to `row`, then A. `cursor_of` reads where it is now.
func _pick_row(cursor_of: Callable, row: int, what: String) -> bool:
	var pick = boot.pick
	var tries := 0
	while is_instance_valid(pick) and int(cursor_of.call()) != row and tries < 20:
		await pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	if not is_instance_valid(pick) or int(cursor_of.call()) != row:
		_fail("could not reach %s with the cross" % what)
		return false
	await pad.press(JOY_BUTTON_A)
	return true


func _new_game() -> void:
	if not await _title_to_highlands():
		return
	var pick = boot.pick
	_note("saved characters on the list: %d, worlds: %d" % [pick.characters.size(), pick.worlds.size()])
	if not await _pick_row(func(): return pick.cursor[0], pick.characters.size(), "New character"):
		return
	if not await _until(func(): return not is_instance_valid(pick) or pick.step == 1, 5.0):
		_fail("picking New character did not go on to the worlds")
		return
	# The world's number is the bot's, so a run can be repeated exactly.
	pick.chosen.connect(func(_c: Array, w: Dictionary): w["seed"] = seed_value)
	if not await _pick_row(func(): return pick.world_cursor, pick.worlds.size(), "New world"):
		return
	await _arrive()


## The land is made ("Forging the land..."), then the arrival card: A puts it away.
func _arrive() -> void:
	var t0 := Time.get_ticks_msec()
	if not await _until(func(): return _game() != null and _game().ui != null, 60.0):
		_fail("the Highlands never started after the pick screen")
		return
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	loading_s.append([cur.get("name", ""), took])
	_note("the world took %.1f s of real time to make and open (world number %d)" % [took, _game().world_seed])
	_frame_ms = PackedFloat32Array()          # (the loading screen's long frames are counted as loading, not as slow play)
	_skip = 2
	await pad.frames(30)
	var g = _game()
	var presses := 0
	while g.ui.busy() and presses < 12:
		await pad.press(JOY_BUTTON_A, 4, 30)
		presses += 1
	if g.ui.busy():
		_fail("a card or talk on arrival would not go away with A (stuck in it)")
	else:
		_note("arrival card put away with %d press(es) of A" % presses)
	var opened := _open_screens()
	if not opened.is_empty():
		_fail("GAME BUG: putting the arrival card away with A also opened %s (A is the controller's dodge and use button, and the player arrives standing by it)" % ", ".join(opened))
		await _close_screens()
	await pad.frames(20)
	if _player().frozen:
		_fail("the player still cannot move after the card was put away")


func _to_title() -> void:
	var g = _game()
	if g == null:
		_fail("no game to leave")
		return
	await pad.press(JOY_BUTTON_START)
	if not await _until(func(): return g.pause_menu.is_open(), 3.0):
		_fail("Start did not open the pause menu")
		return
	var tries := 0
	while _focused() != "BACK TO TITLE" and tries < 8:
		await pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	if _focused() != "BACK TO TITLE":
		_fail("could not move to Back to title in the pause menu with the cross (on: '%s')" % _focused())
		return
	var saved: int = g.saves_written
	await pad.press(JOY_BUTTON_A)
	if not await _until(func(): return is_instance_valid(boot.get("title")), 10.0):
		_fail("A on Back to title did not go back to the title screen")
		return
	_note("back on the title screen (the game wrote %d save file(s) while playing)" % saved)
	paused = false


## The screens that are open over the game now, by name.
func _open_screens() -> Array:
	var g = _game()
	var out_: Array = []
	if g == null:
		return out_
	if g.pause_menu.is_open(): out_.append("the pause menu")
	if g.hall != null and g.hall.is_open: out_.append("the forge")
	if g.build_menu != null and g.build_menu.is_open: out_.append("the weapon forge")
	if g.packs != null and g.packs.is_open(0): out_.append("the inventory")
	if g.charts != null and g.charts.is_open: out_.append("the map")
	if g.lab_screen != null and g.lab_screen.get("is_open") == true: out_.append("the lab")
	if g.stations != null and g.stations.get("screen") != null and g.stations.screen.get("is_open") == true: out_.append("a station")
	return out_


## Backs out of whatever screen is open with B, as a player would. False if it would not close.
func _close_screens() -> bool:
	var tries := 0
	while not _open_screens().is_empty() and tries < 6:
		await pad.press(JOY_BUTTON_B, 4, 20)
		tries += 1
	if not _open_screens().is_empty():
		_fail("could not back out of %s with B" % ", ".join(_open_screens()))
		return false
	if paused:
		_fail("the game is still paused with no screen open")
		return false
	return true


func _focused() -> String:
	var f := root.gui_get_focus_owner()
	return str(f.get("text")) if f != null else ""


func _load_game() -> void:
	if not await _title_to_highlands():
		return
	var pick = boot.pick
	_note("saved characters on the list: %d, worlds: %d" % [pick.characters.size(), pick.worlds.size()])
	if pick.characters.size() != 1 or pick.worlds.size() != 1:
		_fail("expected exactly the one character and one world the bot made")
	var row := -1
	for i in pick.characters.size():
		if str(pick.characters[i].get("id", "")) == str(expect.get("character", "?")):
			row = i
	if row < 0:
		_fail("the bot's character is not on the list")
		return
	if not await _pick_row(func(): return pick.cursor[0], row, "the saved character"):
		return
	if not await _until(func(): return not is_instance_valid(pick) or pick.step == 1, 5.0):
		_fail("picking the character did not go on to the worlds")
		return
	var wrow := -1
	for i in pick.worlds.size():
		if str(pick.worlds[i].get("id", "")) == str(expect.get("world", "?")):
			wrow = i
	if wrow < 0:
		_fail("the bot's world is not on the list")
		return
	if pick.world_cursor != wrow:
		_note("the world list did not start on the character's own world")
	if not await _pick_row(func(): return pick.world_cursor, wrow, "the saved world"):
		return
	await _arrive()


# --- Walking -----------------------------------------------------------------------------------

## Walks the player to `to` along the way round the rock, pushing the left stick. False if it got stuck.
func _walk_to(to: Vector2, near := 10.0, label := "") -> bool:
	var g = _game()
	var p = _player()
	var nav = g.foes.nav
	var way: PackedVector2Array = nav.path(p.global_position, to)
	if way.is_empty():
		_note("no way to walk to %s" % label)
		return false
	way.append(to)
	var k := 1 if way.size() > 1 else 0
	var t := 0.0
	var best := INF
	var since_better := 0.0
	var wiggle := 0.0
	var wiggle_dir := Vector2.ZERO
	while true:
		await physics_frame
		t += 1.0 / 60.0
		if not is_instance_valid(p) or _game() == null:
			return false
		var at: Vector2 = p.global_position
		if at.distance_to(to) <= near:
			pad.walk(Vector2.ZERO)
			return true
		while k < way.size() - 1 and at.distance_to(way[k]) < 12.0:
			k += 1
		var left := at.distance_to(to)
		if left < best - 4.0:
			best = left
			since_better = 0.0
		else:
			since_better += 1.0 / 60.0
		if wiggle > 0.0:
			wiggle -= 1.0 / 60.0
			pad.walk(wiggle_dir)
			continue
		if (since_better > 2.0 and since_better < 2.1) or (since_better > 5.0 and since_better < 5.1):
			# Not getting closer: step sideways for a moment, as a player would, then look for the way again.
			wiggle = 0.4
			wiggle_dir = (way[k] - at).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
			var again: PackedVector2Array = nav.path(at, to)
			if not again.is_empty():
				way = again
				way.append(to)
				k = 1 if way.size() > 1 else 0
			continue
		if since_better > 8.0 or t > STEP_LIMIT:
			pad.walk(Vector2.ZERO)
			stuck_events.append({"step": cur.get("name", ""), "at": at, "tile": Nav.tile_of(at), "going_to": label, "for_s": since_better})
			_fail("stuck walking to %s at tile %s: no closer for %.0f s" % [label, Nav.tile_of(at), since_better])
			return false
		var d: Vector2 = way[k] - at
		pad.walk(d.normalized() if d.length() > 2.0 else Vector2.ZERO)
	return false


func _wander(n: int) -> void:
	var g = _game()
	if g == null:
		return
	var nav = g.foes.nav
	var home: Vector2 = _player().global_position
	var done := 0
	var tries := 0
	while done < n and tries < 40:
		tries += 1
		var tile := Nav.tile_of(home) + Vector2i(rng.randi_range(-14, 14), rng.randi_range(-14, 14))
		if not nav.is_free(tile):
			continue
		var s: int = nav.steps(home, Nav.middle_of(tile))
		if s < 6 or s > 40:
			continue
		var t0 := game_seconds
		if await _walk_to(Nav.middle_of(tile), 12.0, "tile %s" % tile):
			done += 1
			_note("walked %d tiles to %s in %.1f s" % [s, tile, game_seconds - t0])
		else:
			return
	if done < n:
		_fail("found only %d places to walk to" % done)
	if not await _walk_to(home, 14.0, "the cave mouth"):
		return
	_note("back at the cave mouth")


# --- Tools -------------------------------------------------------------------------------------

## Steps along the bar with the cross until `tool` is in the hand.
func _take(tool: String) -> bool:
	var g = _game()
	var tries := 0
	while g.tools.tool_of(0) != tool and tries < 10:
		await pad.press(JOY_BUTTON_DPAD_RIGHT)
		tries += 1
	if g.tools.tool_of(0) != tool:
		_fail("could not get the %s into the hand with the cross (in hand: '%s')" % [tool, g.tools.tool_of(0)])
		return false
	_note("%s in hand after %d press(es) of the cross" % [tool, tries])
	return true


## Holds the attack button (X) aimed at `at` until `done` holds, or `limit` seconds. Returns whether it did.
func _work_at(at: Vector2, done: Callable, limit: float) -> bool:
	var p = _player()
	pad.walk(Vector2.ZERO)
	await pad.frames(4)
	pad.aim((at - p.global_position).normalized())
	await pad.frames(4)
	pad.hold(JOY_BUTTON_X)
	var ok := await _until(done, limit)
	pad.release(JOY_BUTTON_X)
	pad.aim(Vector2.ZERO)
	await pad.frames(40)
	return ok


## The nearest tile of this kind (rock that can be broken) with open ground beside it that the player can walk to:
## [tile, stand], or [].
func _find_face(kind: int) -> Array:
	var g = _game()
	var m: LandMap = g.map
	var nav = g.foes.nav
	var from: Vector2 = _player().global_position
	var c := Nav.tile_of(from)
	var found: Array = []
	for r in range(1, 60):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if m.kind(t.x, t.y) != kind or m.fixed(t.x, t.y):
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					var s := t + d
					if nav.is_free(s) and m.kind(s.x, s.y) != LandMap.WATER:
						found.append([t, s])
						break
		if found.size() >= 12:
			break
	var best: Array = []
	var best_steps := 1 << 30
	for f in found:
		var n: int = nav.steps(from, Nav.middle_of(f[1]))
		if n >= 0 and n < best_steps:
			best_steps = n
			best = f
	return best


func _mine(kind: int, gives: String) -> void:
	var g = _game()
	if g == null:
		return
	var face := _find_face(kind)
	if face.is_empty():
		_fail("no %s the player can walk up to" % LandMap.NAMES[kind])
		return
	var tile: Vector2i = face[0]
	var stand: Vector2i = face[1]
	if not await _walk_to(Nav.middle_of(stand), 6.0, "%s at %s" % [LandMap.NAMES[kind], tile]):
		return
	if not await _take("pickaxe"):
		return
	var bag = g.tools.bag_of(0)
	var before: int = bag.count(gives)
	var t0 := game_seconds
	var ok := await _work_at(Nav.middle_of(tile), func(): return g.map.kind(tile.x, tile.y) != kind, 20.0)
	if not ok:
		_fail("held X at the %s at %s for 20 s and it never broke" % [LandMap.NAMES[kind], tile])
		return
	var got: int = bag.count(gives) - before
	_note("mined %s at %s in %.1f s; %s in the bag: +%d" % [LandMap.NAMES[kind], tile, game_seconds - t0, gives, got])
	if got < 1:
		_fail("mining gave no %s" % gives)
	if not expect.has("dug"):
		expect["dug"] = []
	expect["dug"].append(tile)


func _fell() -> void:
	var g = _game()
	if g == null:
		return
	var m: LandMap = g.map
	var nav = g.foes.nav
	var from: Vector2 = _player().global_position
	var picks: Array = []
	for t in m.things:
		if Tools.thing_class(t) != "pine":
			continue
		var foot := Vector2(float(t["x"]), float(t["y"])) * 2.0
		if foot.distance_to(from) < 40.0 * TILE:
			picks.append([foot.distance_squared_to(from), t, foot])
	picks.sort_custom(func(a, b): return a[0] < b[0])
	for pk in picks.slice(0, 8):
		var t: Dictionary = pk[1]
		var foot: Vector2 = pk[2]
		var stand := Vector2i(-1, -1)
		for d: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, 1)]:
			var s := Nav.tile_of(foot) + d
			if nav.is_free(s) and nav.steps(from, Nav.middle_of(s)) >= 0:
				stand = s
				break
		if stand.x < 0:
			continue
		if not await _walk_to(Nav.middle_of(stand), 6.0, "a tree (%s)" % t["n"]):
			return
		if not await _take("axe"):
			return
		var bag = g.tools.bag_of(0)
		var before: int = bag.count("wood")
		var t0 := game_seconds
		var ok := await _work_at(foot - Vector2(0, 8), func(): return not m.things.has(t), 25.0)
		if not ok:
			_fail("held X at the tree %s for 25 s and it never came down" % t["n"])
			return
		_note("felled %s in %.1f s; wood in the bag: +%d" % [t["n"], game_seconds - t0, bag.count("wood") - before])
		if bag.count("wood") - before < 1:
			_fail("felling gave no wood")
		expect["felled"] = t.duplicate()
		return
	_fail("no tree the player can walk up to near the cave mouth")


# --- Saving and loading ------------------------------------------------------------------------

func _remember() -> void:
	var g = _game()
	if g == null:
		return
	var bag = g.tools.bag_of(0)
	expect["seed"] = g.world_seed
	expect["character"] = str(g.characters[0].get("id", "")) if not g.characters.is_empty() else ""
	expect["world"] = str(g.world_save.get("id", ""))
	expect["bag"] = {}
	for it in ["stone", "wood", "tin_ore", "copper_ore"]:
		expect["bag"][it] = bag.count(it)
	expect["level"] = g.levels.get("level") if g.levels != null else null


func _compare() -> void:
	var g = _game()
	if int(expect.get("seed", -1)) != g.world_seed:
		_fail("the world's number changed: %s before, %d after" % [expect.get("seed"), g.world_seed])
	var bag = g.tools.bag_of(0)
	for it in expect.get("bag", {}):
		var was := int(expect["bag"][it])
		var now: int = bag.count(it)
		if was != now:
			_fail("%s in the bag: %d before saving, %d after loading" % [it, was, now])
	_note("the bag came back the same: %s" % str(expect.get("bag", {})))
	for tile: Vector2i in expect.get("dug", []):
		if g.map.is_rock(tile.x, tile.y):
			_fail("the tile mined at %s is rock again after loading" % tile)
	if expect.has("dug"):
		_note("the %d mined tile(s) are still dug" % (expect["dug"] as Array).size())
	if expect.has("felled"):
		var t: Dictionary = expect["felled"]
		for o in g.map.things:
			if str(o["n"]) == str(t["n"]) and int(o["x"]) == int(t["x"]) and int(o["y"]) == int(t["y"]):
				_fail("the felled tree %s is standing again after loading" % t["n"])
				break
		_note("the felled tree is still gone")
	if expect.get("level") != null and g.levels.get("level") != expect["level"]:
		_fail("the squad's level changed: %s before, %s after" % [expect["level"], g.levels.get("level")])
	# A little play after loading, to see the loaded world works.
	await _wander(1)


# --- Pictures and the report -------------------------------------------------------------------

func _shot(name: String) -> void:
	if not shots or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _finish() -> void:
	pad.let_go()
	var errors: Array = []
	catcher.lock.lock()
	errors = catcher.seen.duplicate(true)
	catcher.lock.unlock()
	var failed := 0
	for s in steps:
		if not s["ok"]:
			failed += 1
	var script_errors := errors.filter(func(e): return e["kind"] != "warning")
	var passed := failed == 0 and script_errors.is_empty()
	var lines: Array = []
	lines.append("TEST BOT REPORT  version %s  world number %d" % [_version(), seed_value])
	lines.append("%s: %d of %d steps went fine, %d error(s), %d time(s) stuck." % ["PASSED" if passed else "FAILED", steps.size() - failed, steps.size(), script_errors.size(), stuck_events.size()])
	lines.append("")
	for s in steps:
		var f: Dictionary = s["frames"]
		lines.append("%s  %s  (%.0f s of play; frames mean %.1f ms, worst %.1f ms, %d over %.1f ms)" % ["ok  " if s["ok"] else "FAIL", s["name"], s["seconds"], f["mean_ms"], f["worst_ms"], f["slow"], SLOW_MS])
		for n in s["notes"]:
			lines.append("        " + n)
	if not errors.is_empty():
		lines.append("")
		lines.append("ERRORS AND WARNINGS (each once, with how often it came):")
		for e in errors:
			lines.append("  [%s] x%d in step \"%s\": %s\n      at %s" % [e["kind"], e["count"], e["first_step"], e["what"], e["where"]])
			if e["trace"] != "":
				lines.append("      " + str(e["trace"]).strip_edges().replace("\n", "\n      "))
	var text := "\n".join(lines)
	var f := FileAccess.open(out + "/report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
	var j := FileAccess.open(out + "/report.json", FileAccess.WRITE)
	if j != null:
		var st: Array = []
		for s in steps:
			st.append(s)
		var stuck: Array = []
		for e in stuck_events:
			stuck.append({"step": e["step"], "tile": [e["tile"].x, e["tile"].y], "going_to": e["going_to"], "for_s": e["for_s"]})
		j.store_string(JSON.stringify({"passed": passed, "version": _version(), "seed": seed_value, "steps": st, "errors": errors, "stuck": stuck, "loading": loading_s, "window": DisplayServer.get_name() != "headless"}, "\t"))
	print("")
	print(text)
	print("")
	print("BOT PASSED" if passed else "BOT FAILED")
	quit(0 if passed else 1)


func _version() -> String:
	var v = load("res://scripts/version.gd")
	if v != null and v.get("NUMBER") != null:
		return str(v.NUMBER)
	return "?"
