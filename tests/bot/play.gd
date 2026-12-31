extends SceneTree
## THE TEST BOT (17 December 2026, Darren: "I want a way for you to test the game for me").
##
## It plays the game the way a player does: from the title screen, on a controller (tests/bot/pad.gd presses the
## buttons through Godot's own input, so the menus and the player read them exactly as they read a Steam Deck's).
## It makes a new character in a new world, walks about, mines rock and ore, fells a tree, goes back to the title
## through the pause menu, loads the same character and world again and checks that nothing was lost.
## Then (batch 2) it fights: each of the four weapons against a group of goblins, hounds or the moor's creatures,
## dodging wind-ups with A and firing the rune with RB, and Rattlecrown twice (played fair to the first fall, and with
## its health kept topped up to see all four phases, the win and the Twice thread). The debug mode (tests/bot/debug.gd)
## only sets the fights up and reads the numbers; "walk_only" leaves the fights out.
## All the while it watches for what a tester would hate: script errors (every one, with where it happened),
## getting stuck (the player not getting anywhere, a screen that never lets go), and slow frames (how long the
## computer took over each frame: the game's own work, not the drawing, which depends on the machine).
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- [seed=123456] [out=/tmp/bot] [shots] [walk_only]
##   tests/bot/run.sh [seed=...]             (the same, plus a quick look through the game's printed output)
##
## "shots" needs a window (leave out --headless; xvfb-run works): it saves pictures in the Highlands at set moments.
## The saves it makes go into a folder of their own (out/saves), never the player's.
## It writes out/report.txt (plain words) and out/report.json, and ends with "BOT PASSED" or "BOT FAILED".
## The bot is not part of the game: tests/ is not stamped.

const Pad := preload("res://tests/bot/pad.gd")
const PerkWatch := preload("res://tests/bot/perk_watch.gd")
const Save := preload("res://scripts/save.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Title := preload("res://scripts/ui/title.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Look := preload("res://tests/bot/look.gd")
const Recipes := preload("res://tests/bot/recipes.gd")
const Long := preload("res://tests/bot/long.gd")
const Pics := preload("res://tests/bot/pics.gd")
const JournalLook := preload("res://tests/bot/journal_look.gd")
const Duels := preload("res://tests/bot/duels.gd")
const AiMind := preload("res://tests/bot/ai_mind.gd")
const Coop := preload("res://tests/bot/coop.gd")
const Seeds := preload("res://tests/bot/seeds.gd")
const Goals := preload("res://tests/bot/goals.gd")
const Mash := preload("res://tests/bot/mash.gd")
const Rebind := preload("res://tests/bot/rebind.gd")
const Places := preload("res://tests/bot/places.gd")
const Looks := preload("res://tests/bot/looks.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Torches := preload("res://tests/bot/torches.gd")
const Lab := preload("res://scripts/lab.gd")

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
var only_walk := false            # batch 1's steps only (no fights)
var sim := false                  # THE BOSS SIMULATOR (batch 3): only Rattlecrown, again and again
var sim_weapons: PackedStringArray = ["sword", "bow", "hammer", "staff"]
var sim_kinds: PackedStringArray = []   # all_weapons only these kinds (kinds=hammer)
var sim_names: PackedStringArray = []   # ... only these weapons (names=Bronze Maul,Bronze Broadsword)
var sim_set: PackedStringArray = []     # numbers of the lab put to something else first (set=meters:FOCUS_PACE=0.3): "what would this change?"
var sim_fair := 5                 # fair runs (to the first fall) for each weapon
var sim_topped := 3               # runs with health topped up (to the win) for each weapon
var sim_all := false              # every weapon head a player can make or find (Debug.test_weapons), not just the start kit
var look_mode := false            # BATCH 4 (look.gd): menus, frame rate round the land, loading times, pictures
var lk: Look
var recipes_mode := false         # BATCH 5 (recipes.gd): every recipe, where its materials come from, how hard
var gather_too := false           # and (the first world) get each material for real, timed
var rc: Recipes
var long_hours := 0.0               # BATCH 6 (long.gd): the overnight long run, this many hours of real time
var lr: Long
var journal_mode := false         # version 164: the smith's journal and the role trees (journal_look.gd)
var pics_mode := false            # BATCH 7 (pics.gd): the same pictures in every version, to compare two
var weapon_label := ""            # the weapon in hand, in words (the AI player is told it)
var ai_drunk := 0                  # potions the AI player ordered drunk
var ai_fights := 0
var duels_mode := false           # BATCH 8 (duels.gd): one enemy against one weapon, every pairing: the balance numbers
var du: Duels
var co: Coop
var coop_mode := false            # BATCH 9 (coop.gd): two pretend controllers playing together
var sd: Seeds
var seeds_count := 0              # BATCH 10 (seeds.gd): this many random worlds made and checked fair (no title, no window)
var seeds_first := 0
var gl: Goals
var pl: Places
var places_mode := false
var places_only: Array = []
var looks_mode := ""              # BATCH 17 (looks.gd): making your own character ("looks", "looks2" for two, "lookperf")
var lks: Looks
var goals_mode := false           # BATCH 11 (goals.gd): the goals played in order, each timed
var ms: Mash
var rb: Rebind
var rebind_mode := false          # BATCH 13 (rebind.gd): every controller button, and after rebinding
var mash_mode := false            # BATCH 12 (mash.gd): button mashing and saving at awkward moments
var old_saves := ""                # OLDER SAVED WORLDS (batch 15): the saves an older version's bot left, opened in this one
var old_label := "?"
var focus := ""                   # a run that plays one thing only (batches 8 on): its name, so the page leaves out the rest
var duel_foes: PackedStringArray = []
var _boot_us := 0
var sim_part := [0, 1]            # [k, n]: this process plays every nth weapon from the kth (several run side by side)
var steps: Array = []            # [{name, ok, seconds, notes: [], frames: {n, slow, worst_ms, mean_ms}}]
var cur := {}
var stuck_events: Array = []
var _last_us := 0
var _slept_us := 0                 # time look.gd slept to hold the game to real speed (not the game's own work)
var _frame_ms := PackedFloat32Array()
var _frame_at := PackedFloat32Array()     # seconds into the step each timed frame ended
var _skip := 0                    # frames not to time (the one that was the loading screen's)
var expect := {}                  # what was done before saving, to compare after loading
var game_seconds := 0.0
var rng := RandomNumberGenerator.new()   # the bot's own dice (seeded by the world's number: a run repeats exactly)
var loading_s := []                      # [what, seconds of real time] for each world opened
var fights: Array = []                   # one entry per fight: what it was, how it went (for the rundown's numbers)
var boss_runs: Array = []                # one entry per Rattlecrown run
var dbg: Debug                           # the debug mode (tests/bot/debug.gd): reads the game and sets up tests
var _last_card := ""
var opened_in_fight := {}         # screens a fight opened by itself (each told once)
var falls := 0                           # times the player's health ran out (the player's own signal)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed_value = int(a.substr(5))
		elif a.begins_with("out="):
			out = a.substr(4).rstrip("/")
		elif a == "shots":
			shots = true
		elif a == "walk_only":
			only_walk = true
		elif a == "sim":
			sim = true
		elif a.begins_with("weapon="):
			sim_weapons = a.substr(7).split(",")
		elif a.begins_with("fair="):
			sim_fair = int(a.substr(5))
		elif a.begins_with("topped="):
			sim_topped = int(a.substr(7))
		elif a == "look":
			look_mode = true
			shots = true
		elif a == "recipes":
			recipes_mode = true
		elif a == "pics":
			pics_mode = true
			shots = true
		elif a == "journal":
			journal_mode = true
			shots = true
		elif a == "seeds":
			seeds_count = maxi(seeds_count, 100)
		elif a.begins_with("count="):
			seeds_count = int(a.substr(6))
		elif a.begins_with("first="):
			seeds_first = int(a.substr(6))
		elif a == "mash":
			mash_mode = true
		elif a == "places":
			places_mode = true
		elif a in ["looks", "looks2", "lookperf"]:
			looks_mode = a
		elif a.begins_with("only="):
			places_only = Array(a.substr(5).split(",", false))
		elif a == "rebind":
			rebind_mode = true
		elif a == "goals":
			goals_mode = true
		elif a == "coop":
			coop_mode = true
		elif a == "duels":
			duels_mode = true
		elif a.begins_with("foes="):
			duel_foes = a.substr(5).split(",")
		elif a == "gather":
			gather_too = true
		elif a == "long":
			long_hours = maxf(long_hours, 6.0)
		elif a.begins_with("hours="):
			long_hours = float(a.substr(6))
		elif a.begins_with("kinds="):
			sim_kinds = a.substr(6).split(",")
		elif a == "all_weapons":
			sim_all = true
		elif a.begins_with("names="):
			sim_names = a.substr(6).split(",")
		elif a.begins_with("set="):
			sim_set = a.substr(4).split(",", false)
		elif a.begins_with("oldsave="):
			old_saves = a.substr(8).rstrip("/")
		elif a.begins_with("oldname="):
			old_label = a.substr(8)
		elif a.begins_with("part="):
			var pp := a.substr(5).split("/")
			sim_part = [int(pp[0]), maxi(int(pp[1]), 1)]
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
	if old_saves != "":
		_copy_dir(old_saves, saves)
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


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for sub in DirAccess.get_directories_at(from):
		_copy_dir(from + "/" + sub, to + "/" + sub)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from + "/" + f, to + "/" + f)


var _frames_seen := 0

func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	if _skip > 0:
		_skip -= 1
	elif _last_us > 0 and not cur.is_empty():
		_frame_ms.append(maxf(0.0, (now - _last_us - _slept_us) / 1000.0))
		_frame_at.append(game_seconds - float(cur.get("t0", game_seconds)))
	_last_us = now
	_slept_us = 0
	game_seconds += 1.0 / 60.0
	_frames_seen += 1
	Torches.keep(_game() if boot != null else null, _frames_seen)


# --- Steps -------------------------------------------------------------------------------------

func _begin(name: String, section: String) -> void:
	cur = {"name": name, "section": section, "ok": true, "notes": [], "t0": game_seconds}
	_frame_ms = PackedFloat32Array()
	_frame_at = PackedFloat32Array()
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
	for n in _frame_ms.size():
		var ms := _frame_ms[n]
		total += ms
		if ms > SLOW_MS:
			f["slow"] += 1
		if ms > f["worst_ms"]:
			f["worst_ms"] = ms
			f["worst_at"] = _frame_at[n] if n < _frame_at.size() else 0.0
	if _frame_ms.size() > 0:
		f["mean_ms"] = total / _frame_ms.size()
	cur["frames"] = f
	cur["seconds"] = game_seconds - float(cur["t0"])
	cur.erase("t0")
	steps.append(cur)
	print("BOT  %s %s (%.0f s of play, frames: mean %.1f ms, worst %.1f ms, %d slow)" % ["ok  " if cur["ok"] else "FAIL", cur["name"], cur["seconds"], f["mean_ms"], f["worst_ms"], f["slow"]])
	cur = {}


func _play() -> void:
	if OS.has_environment("BOT_SET"):
		Lab.setup()
		for one in OS.get_environment("BOT_SET").split(",", false):
			var at: String = one.get_slice("=", 0)
			if Lab.by_id.has(at):
				Lab.set_value(at, float(one.get_slice("=", 1)), false)
				print("BOT    %s is %s" % [at, one.get_slice("=", 1)])
			else:
				print("BOT    THE LAB HAS NO NUMBER " + at)
	if OS.has_environment("BOT_REFILL"):
		load("res://scripts/player.gd").DODGE_REFILL = float(OS.get_environment("BOT_REFILL"))
		print("BOT    a dodge comes back in %s s" % OS.get_environment("BOT_REFILL"))
	await physics_frame
	_boot_us = Time.get_ticks_usec()
	if look_mode:
		lk = Look.new(self)
	boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)

	if seeds_count > 0:
		focus = "seeds"
		sd = Seeds.new(self, seeds_count, seeds_first, sim_part)
		await sd.run()
		return _finish()
	if looks_mode in ["looks", "looks2"]:
		focus = "looks"
		lks = Looks.new(self)
		if looks_mode == "looks":
			await lks.run()
		else:
			await lks.run_two()
		return _finish()
	if old_saves != "":
		focus = "oldworlds"
		await _old_world()
		return _finish()
	if coop_mode:
		focus = "coop"
		co = Coop.new(self)
		dbg = null
		await co.run()
		return _finish()
	_begin("Title screen to a new character in a new world", "Menus and controller")
	await _new_game()
	_end()
	if _game() == null:
		return _finish()
	await _shot("arrived")
	if sim:
		await _sim()
		return _finish()
	if looks_mode == "lookperf":
		focus = "looks"
		lks = Looks.new(self)
		await lks.run_perf()
		return _finish()
	if look_mode:
		await _look()
		return _finish()
	if recipes_mode:
		await _recipes()
		return _finish()
	if pics_mode:
		dbg = Debug.new(_game())
		await Pics.new(self).run()
		return _finish()
	if journal_mode:
		dbg = Debug.new(_game())
		await JournalLook.new(self).run()
		return _finish()
	if rebind_mode:
		focus = "rebind"
		dbg = Debug.new(_game())
		rb = Rebind.new(self)
		await rb.run()
		return _finish()
	if mash_mode:
		focus = "mash"
		dbg = Debug.new(_game())
		ms = Mash.new(self)
		await ms.run()
		return _finish()
	if places_mode:
		focus = "places"
		dbg = Debug.new(_game())
		_player().knocked_out.connect(func(_p): falls += 1)
		pl = Places.new(self, places_only)
		await pl.run()
		return _finish()
	if goals_mode:
		focus = "goals"
		dbg = Debug.new(_game())
		gl = Goals.new(self)
		await gl.run()
		return _finish()
	if duels_mode:
		focus = "duels"
		dbg = Debug.new(_game())
		du = Duels.new(self, sim_kinds, duel_foes, sim_part)
		await du.run()
		return _finish()
	if long_hours > 0.0:
		dbg = Debug.new(_game())
		_player().knocked_out.connect(func(_p): falls += 1)
		lr = Long.new(self, long_hours)
		await lr.run()
		return _finish()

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

	if _game() != null and not only_walk:
		dbg = Debug.new(_game())
		_player().knocked_out.connect(func(_p): falls += 1)
		for f in FIGHTS:
			_begin(f["name"], "Fighting")
			await _fight(f["weapon"], f["what"])
			_end()
		await _shot("fought")
		_begin("Rattlecrown, played fair (no help)", "Rattlecrown")
		await _boss(false)
		_end()
		_begin("Rattlecrown, every phase (health kept topped up)", "Rattlecrown")
		await _boss(true)
		_end()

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
	if _boot_us > 0:
		loading_s.append(["The game starting up, to the title screen", (Time.get_ticks_usec() - _boot_us) / 1000000.0])
		_boot_us = 0
	await pad.frames(50)                       # (it fades in)
	var title = boot.title
	if look_mode and lk.title_items.is_empty():
		await lk.title_tour(title)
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
	# (The making screen, 23 December: a look by chance with Y, Start for done. Older versions go on to the worlds.)
	if not await _until(func(): return not is_instance_valid(pick) or pick.get("maker") != null or pick.step == 1, 5.0):
		_fail("picking New character did not open the making screen")
		return
	if is_instance_valid(pick) and pick.get("maker") != null:
		await pad.frames(20)
		await pad.press(JOY_BUTTON_Y)
		await pad.frames(20)
		await pad.press(JOY_BUTTON_START)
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
	# (Version 141: the land is made on threads of its own while the loading screen plays, so frames go by meanwhile,
	# and without a window they go by far faster than real time. This wait is by the clock, two minutes at most.)
	while (_game() == null or _game().ui == null) and Time.get_ticks_msec() - t0 < 120000:
		await physics_frame
	if _game() == null or _game().ui == null:
		_fail("the Highlands never started after the pick screen")
		return
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	loading_s.append([cur.get("name", ""), took])
	_note("the world took %.1f s of real time to make and open (world number %d)" % [took, _game().world_seed])
	_frame_ms = PackedFloat32Array()
	_frame_at = PackedFloat32Array()          # (the loading screen's long frames are counted as loading, not as slow play)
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
	perks_on(g)           # (BOT_PERKS: a measurement, or a character with perks for the older saves' check)
	var opened := _open_screens()
	if not opened.is_empty():
		_fail("GAME BUG: putting the arrival card away with A also opened %s (A is the controller's dodge and use button, and the player arrives standing by it)" % ", ".join(opened))
		await _close_screens()
	await pad.frames(20)
	# (Version 170: in a new world the smith tells of the smoke a moment after the card. Older versions have no `smoke_word`.)
	var word = g.folk.get("smoke_word")
	var waited := 0
	while word != null and word.waits() and waited < 60:
		waited += 1
		if g.ui.busy():
			if not await _clear_cards():
				break
		else:
			await pad.frames(6)
	if word != null and word.waits():
		_fail("the smith never told of the smoke in a new world")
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
	var t0 := Time.get_ticks_usec()
	await pad.press(JOY_BUTTON_A, 4, 0)
	if not await _until(func(): return is_instance_valid(boot.get("title")), 10.0):
		_fail("A on Back to title did not go back to the title screen")
		return
	loading_s.append(["Saving and going back to the title", (Time.get_ticks_usec() - t0) / 1000000.0])
	_note("back on the title screen (the game wrote %d save file(s) while playing)" % saved)
	paused = false


## Player i down in the forge room (version 150: the door by the cave leads down): walks their double to the stairs
## on the stick and presses Y to go up. True when they are up on the land again (or were never down).
func _up_from_forge(i := 0) -> bool:
	var g = _game()
	if g == null or g.get("room") == null or g.room == null or not g.room.holds(i):
		return true
	await _until(func(): return g.room.doubles.has(i) or not g.room.holds(i), 2.0)
	var stairs: Vector2 = g.room.STAIRS * g.room.TILE + Vector2(0, 14)
	var t := 0.0
	while g.room.holds(i) and t < 20.0:
		var d = g.room.doubles.get(i)
		if is_instance_valid(d):
			var to: Vector2 = stairs - d.global_position
			if to.length() > 20.0:
				pad.walk(to.normalized())
			else:
				pad.walk(Vector2.ZERO)
				if g.room.spot_of(i) == 3:
					await pad.press(JOY_BUTTON_Y, 4, 10)
		await physics_frame
		t += 1.0 / 60.0
	pad.walk(Vector2.ZERO)
	await pad.frames(20)
	if g.room.holds(i):
		_fail("GAME BUG: could not get back up the forge room's stairs in 20 s")
		return false
	_note("came back up the forge room's stairs on the stick and Y")
	return true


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
	if not expect.has("character") and not pick.characters.is_empty() and not pick.worlds.is_empty():
		# (An older version's saves: the one character and world it made.)
		expect["character"] = str(pick.characters[0].get("id", ""))
		expect["world"] = str(pick.worlds[0].get("id", ""))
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
		while k < way.size() - 1 and at.distance_to(way[k]) < 14.0:
			k += 1
		# (as the enemies do, foe.gd `_along_path`: cut the corner where the next turn can already be walked to)
		if k < way.size() - 1 and _game().foes.nav.clear(at, way[k + 1]):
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


## Something solid at this point (a pine's narrow trunk stands in a tile the way-finder counts as free: world 31337's
## tile (385, 395), a tree put near the cave in version 149).
func _solid_at(at: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	return not _player().get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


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
		if not nav.is_free(tile) or _solid_at(Nav.middle_of(tile)):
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
var work_from := ""

func _work_at(at: Vector2, done: Callable, limit: float) -> bool:
	var p = _player()
	pad.walk(Vector2.ZERO)
	await pad.frames(4)
	work_from = "began at tile %s (%s), aim %s" % [str(Nav.tile_of(p.global_position)), str(p.global_position.round()), str((at - p.global_position).round())]
	pad.aim((at - p.global_position).normalized())
	await pad.frames(4)
	if lk != null:
		lk.start_pending()
	pad.hold(JOY_BUTTON_X)
	# (Each frame: where the player is. The first time they move more than a few pixels it is put in `work_from`, with
	# their health and what else was going on: the long run found players far from where they began.)
	var ok := false
	var tt := 0.0
	var was: Vector2 = p.global_position
	var start: Vector2 = p.global_position
	var g = _game()
	var told := false
	while true:
		if done.call():
			ok = true
			break
		await physics_frame
		tt += 1.0 / 60.0
		if tt > limit or not is_instance_valid(p):
			break
		var now: Vector2 = p.global_position
		if not told and now.distance_to(start) > 12.0:
			told = true
			var foes_near := 0
			for e in get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e.global_position.distance_to(now) < 400.0:
					foes_near += 1
			work_from += "; after %.2f s it had moved %d px to tile %s (input move %s, aim %s, health %.0f/%.0f, down %s, dodging %s, carried '%s', velocity %s, enemies within 400: %d, screen open %s, in the dark %s, falls so far %d)" % [
				tt, int(now.distance_to(start)), str(Nav.tile_of(now)), str(p.input.move), str(p.input.get("aim")), float(p.hp), float(p.max_hp), str(p.is_down),
				str(p.dodging()) if p.has_method("dodging") else "?", str(p.get("carried")), str(p.velocity.round()), foes_near,
				str(g.screen_open()) if g != null and g.has_method("screen_open") else "?",
				str(g.in_the_dark()) if g != null and g.has_method("in_the_dark") else "?", falls]
		was = now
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


## What the tool in hand is striking instead, for a PROBLEM line: the hand's target and swing, the tile's kind,
## whether it is granite, where the player stands and the bag's room.
func _why_not_struck(tile: Vector2i) -> String:
	var g = _game()
	var p = _player()
	var h = g.tools.hands[0]
	var tg: Dictionary = h.target
	var what := "nothing"
	if not tg.is_empty():
		what = str(tg.get("kind", "")) + " " + str(tg.get("tile", tg.get("name", tg.get("n", ""))))
	var gran: bool = g.map.is_granite(tile.x, tile.y) if g.map.has_method("is_granite") else false
	return work_from + "; the hand strikes %s, swing %.2f, tool %s, tile kind %s%s, standing at tile %s facing %s, bag full: %s, hands_full %s, frozen %s" % [
		what, float(h.swing), str(h.tool), str(g.map.kind(tile.x, tile.y)), " granite" if gran else "",
		str(Nav.tile_of(p.global_position)), str(p.face_dir.round()), str(h.bag.is_full() if h.bag.has_method("is_full") else "?"),
		str(p.get("hands_full")), str(p.get("frozen"))]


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
		_fail("held X at the %s at %s for 20 s and it never broke (%s)" % [LandMap.NAMES[kind], tile, _why_not_struck(tile)])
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
			_fail("held X at the tree %s for 25 s and it never came down (%s)" % [t["n"], _why_not_struck(Nav.tile_of(foot))])
			return
		_note("felled %s in %.1f s; wood in the bag: +%d" % [t["n"], game_seconds - t0, bag.count("wood") - before])
		if bag.count("wood") - before < 1:
			_fail("felling gave no wood")
		expect["felled"] = t.duplicate()
		return
	_fail("no tree the player can walk up to near the cave mouth")


# --- Fighting (batch 2) ------------------------------------------------------------------------
# The bot fights the way a player does, on the pretend controller: the left stick keeps it at its weapon's distance,
# the right stick aims, X strikes, RB fires the rune when it is ready, A dodges when an enemy close by winds up.
# The debug mode only sets each fight up (takes the player near a group, fills health between fights) and reads the
# numbers. Each fight is one weapon against one kind of group.

const FIGHTS := [
	{"name": "Sword against goblins", "weapon": "sword", "what": ["goblins"]},
	{"name": "Bow against hounds", "weapon": "bow", "what": ["hounds"]},
	{"name": "Hammer against goblins", "weapon": "hammer", "what": ["goblins", "hounds"]},
	{"name": "Staff against the moor's creatures", "weapon": "staff", "what": ["creatures", "hounds"]},
]
const FIGHT_LIMIT := 150.0       # seconds of play a fight may take
const NO_HIT_LIMIT := 30.0       # seconds with no blow landing before the bot calls the enemies out of its reach
## How far from its target the bot tries to stand with each weapon: [nearest, furthest] in world units.
const KEEP := {"sword": [22.0, 40.0], "hammer": [22.0, 42.0], "bow": [120.0, 190.0], "staff": [100.0, 170.0]}
## An enemy in one of these is about to strike: a player near it dodges.
const WINDUPS := ["windup", "crouch", "lunge", "swing", "throw", "cast", "pound_windup", "smash_windup", "spin_windup",
	"grab_windup", "spin", "grab_lunge", "smash", "pound", "charge"]
const DODGE_NEAR := 70.0
## The careful way: the blows already coming down, and how far past an enemy's body each still reaches.
const STRIKES := {"lunge": 30.0, "swing": 40.0, "smash": 60.0, "grab_lunge": 70.0, "spin": 50.0, "chop": 30.0,
	"charge": 40.0, "throw": 0.0, "pound": 0.0, "bash": 30.0}


## A card or a talk over the game (a new level, Pip, a find): read it as a player would, then put it away with A.
## Notes what it said, once per card. False if it would not go.
func _clear_cards() -> bool:
	var g = _game()
	if g == null or not g.ui.busy():
		return true
	var tries := 0
	while g.ui.busy() and tries < 16:
		var said := str(g.ui.card_title) if str(g.ui.card_title) != "" else (str(g.ui.lines[g.ui.line_i]) if g.ui.talking() else "a cutscene")
		if said != _last_card:
			_last_card = said
			_note("a card came up over the game: \"%s\" (put away with A)" % said.strip_edges().replace("\n", " "))
		await pad.press(JOY_BUTTON_A, 4, 24)
		tries += 1
	if g.ui.busy():
		_fail("a card over the game would not go away with A")
		return false
	await pad.frames(10)
	return true


## Swaps (right stick click) until `weapon` is the one carried, and puts it in the hand (the cross up).
func _arm(weapon: String) -> bool:
	var g = _game()
	if not await _clear_cards():
		return false
	var tries := 0
	while str(g.builds[0].weapon()) != weapon and tries < 5:
		await pad.press(JOY_BUTTON_RIGHT_STICK, 4, 10)
		tries += 1
	if str(g.builds[0].weapon()) != weapon:
		_fail("could not swap to the %s with the right stick (carrying: %s)" % [weapon, g.builds[0].weapon()])
		return false
	if not g.tools.weapon_in_hand(0):
		await pad.press(JOY_BUTTON_DPAD_UP)
	if not g.tools.weapon_in_hand(0):
		_fail("the %s is carried but the cross (up) did not put it in the hand" % weapon)
		return false
	var runes: Array = (_player().weapon.get("abilities", []) as Array).map(func(a): return str(a.get("id", "?")))
	_note("%s in hand after %d swap(s); its rune(s): %s" % [weapon, tries, ", ".join(runes) if not runes.is_empty() else "none"])
	return true


## A group of one of these kinds to fight, nearest the cave mouth first, not one walled in the Scrapyard.
func _pick_group(kinds: Array) -> Dictionary:
	var g = _game()
	var from: Vector2 = g.players[0].spawn_point
	var best := {}
	var best_d := INF
	for what in kinds:
		for gr in dbg.groups(what):
			if gr["room"] or g.foes.quiet.has(gr["i"]) or g.foes.packs.has(gr["i"]):
				continue
			if (g.foes.fallen.get(gr["i"], {}) as Dictionary).size() >= int(gr["members"]):
				continue
			var d: float = (gr["home"] as Vector2).distance_to(from)
			if d < best_d:
				best_d = d
				best = gr
		if not best.is_empty():
			return best
	return best


## Open ground about `tiles` tiles from `home`, that walks to it.
func _stand_near(home: Vector2, tiles: int) -> Vector2:
	var nav = _game().foes.nav
	var c := Nav.tile_of(home)
	for r in range(tiles, tiles + 6):
		for k in 16:
			var a := float(k) * TAU / 16.0 + rng.randf() * 0.2
			var t := c + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			if not nav.is_free(t):
				continue
			var s: int = nav.steps(Nav.middle_of(t), home)
			if s >= 0 and s <= r * 2:
				return Nav.middle_of(t)
	return Vector2.INF


func _fight(weapon: String, kinds: Array) -> void:
	var g = _game()
	if g == null:
		return
	var gr := _pick_group(kinds)
	if gr.is_empty():
		_fail("no group of %s left on this land to fight" % " or ".join(kinds))
		return
	var at := _stand_near(gr["home"], 9)
	if at == Vector2.INF:
		_fail("no open ground near the %s at %s" % [gr["what"], Nav.tile_of(gr["home"])])
		return
	dbg.heal(0)
	dbg.teleport(0, at)
	_skip = 3                  # (the land is painted all at once round the new spot: the debug mode's, not the game's)
	await pad.frames(10)
	if not await _arm(weapon):
		return
	if not await _until(func(): return g.foes.packs.has(gr["i"]), 6.0):
		_fail("the %s at %s never came onto the land" % [gr["what"], Nav.tile_of(gr["home"])])
		return
	var pack = g.foes.packs[gr["i"]]
	var kinds_now := {}
	for e in pack.living():
		var k := str(e.kind) + (" (elite)" if e.elite else "")
		kinds_now[k] = int(kinds_now.get(k, 0)) + 1
	_note("fighting a group of %s: %s" % [gr["what"], ", ".join(kinds_now.keys().map(func(k): return "%d %s" % [kinds_now[k], k]))])
	var r: Dictionary = await _brawl(weapon, func(): return pack.living(), FIGHT_LIMIT, false)
	r["what"] = gr["what"]
	r["weapon"] = weapon
	r["enemies"] = kinds_now
	fights.append(r)
	var how := {"won": "won", "fell": "the player fell", "time": "ran out of time", "unreached": "could not reach them"}
	var left := "" if r["end"] == "fell" else " (health %.0f of %.0f at the end)" % [r["hp_left"], r["max_hp"]]
	_note("%s in %.0f s: %d of %d enemies beaten, %.0f damage taken%s, %d dodge(s), rune used %d time(s)" % [
		how.get(r["end"], r["end"]), r["seconds"], r["kills"], r["foes"], r["taken"], left, r["dodges"], r["runes"]])
	if r["end"] == "unreached":
		_fail("for %.0f s no blow landed: the %s kept out of the bot's reach (or the blows do not land)" % [NO_HIT_LIMIT, gr["what"]])
	elif r["end"] == "time":
		_fail("the fight was not over after %.0f s" % FIGHT_LIMIT)
	elif r["end"] == "fell":
		_note("(falling is not a fault of the game: it is the fight's outcome)")
	if r["runes"] == 0:
		_fail("RB never fired the %s's rune in the whole fight" % weapon)
	pad.let_go()
	dbg.heal(0)
	await pad.frames(30)


## Fights whoever `foes_of` gives until they are all down, the player falls, or `limit` seconds go by.
## `topped`: the player's health is filled again whenever it gets low (the boss's every-phase run).
## Returns {end: won/fell/time/unreached, seconds, kills, foes, taken, hp_left, max_hp, dodges, runes, hits}.
func _brawl(weapon: String, foes_of: Callable, limit: float, topped: bool, on_tick := Callable(), on_hurt := Callable()) -> Dictionary:
	var g = _game()
	var p = _player()
	perks_on(g)
	var blows := PerkWatch.Blows.new(self, g)
	var keep: Array = KEEP.get(weapon, [30.0, 50.0])
	var t := 0.0
	var seen := {}                 # every enemy met: node -> its health when last seen
	var taken := 0.0
	var last_hp: float = p.hp
	var falls_at := falls
	var dodges := 0
	var runes := 0
	var dodge_cd := 0.0
	var last_dodge := -9.0
	var press_in := 0.0            # seconds left of going right up to the target (see below)
	var press_ins := 0
	var swing_t := 0
	var rune_cd := 2.0
	var since_hit := 0.0
	var dealt := 0.0
	# BOT_POTIONS=n (a measurement): the fight starts with n healing potions in the bag, and one is drunk as the game's
	# own rule drinks it (tools.gd `use`: 40% back, then 30 s to wait) whenever health is under BOT_DRINK_AT of full.
	var potions := int(OS.get_environment("BOT_POTIONS")) if OS.has_environment("BOT_POTIONS") else -1
	var drunk := 0
	var drink_at := float(OS.get_environment("BOT_DRINK_AT")) if OS.has_environment("BOT_DRINK_AT") else 0.4
	if potions >= 0:
		var hb = g.tools.hands[0]
		hb.bag.take("potion", hb.bag.count("potion"))
		if potions > 0:
			hb.bag.add("potion", potions)
		hb.drink_wait = 0.0
	var way := PackedVector2Array()
	var way_t := 0.0
	var holding := 0.0
	var rune_check := -1.0           # a moment after RB goes down: did the rune go off?
	var used_before := 0.0
	var end := "time"
	var careful := OS.get_environment("BOT_STYLE") == "careful" or OS.get_environment("BOT_STYLE") == "smart"
	# THE SMART WAY (23 Dec, the planning thread: a better stand-in for a person): careful, and also walks right out
	# of his spin, keeps the dodge for the blows that cannot be walked from (his grab, a ring with no time, a hound's
	# lunge), goes round a brute's shield, steps off a spike trap that wakes and out from under falling scrap.
	var smart := OS.get_environment("BOT_STYLE") == "smart"
	var ai = null
	if OS.get_environment("BOT_STYLE") == "ai":
		ai_fights += 1
		var base_dir := OS.get_environment("AI_DIR")
		OS.set_environment("AI_DIR", base_dir.path_join("fight_%d" % ai_fights))
		ai = AiMind.new(self)
		OS.set_environment("AI_DIR", base_dir)
		drink_at = -1.0                # (the AI drinks when it says so)
		ai_drunk = 0
	var ai_took := 0.0
	var ai_dealt := 0.0
	var flee := Vector2.ZERO
	var flee_t := 0.0
	var round_dir := 1.0
	var evade := Vector2.ZERO
	var evade_t := 0.0
	var seen_dodge: float = float(p.dodge_started)
	var real_dodges := 0
	var empty_a := 0               # A wanted with no dodge to give
	var empty_by := {}
	var dodged_by := {}
	var forced_crit := float(OS.get_environment("BOT_CRIT")) if OS.has_environment("BOT_CRIT") else -1.0
	var dodge_always := OS.get_environment("BOT_DODGE_ALWAYS") == "1"     # (a measurement: dodge whenever a charge is there)
	var kill_rush := int(OS.get_environment("BOT_KILLRUSH")) if OS.has_environment("BOT_KILLRUSH") else 0   # (a dodge back every n-th finisher that hits)
	var fin_hits := 0
	var fin_last := -9.0
	var hp_was := -1.0
	var always_n := 0
	while t < limit:
		await physics_frame
		if forced_crit >= 0.0 and is_instance_valid(p):
			p.weapon["crit"] = forced_crit      # (a measurement: every blow a crit, set by the bot, not by any part)
		var dt := 1.0 / 60.0
		t += dt
		if _game() == null or not is_instance_valid(p):
			end = "gone"
			break
		if on_tick.is_valid() and on_tick.call() == true:
			end = "won"
			break
		var screens := _open_screens()
		if not screens.is_empty():
			pad.release(JOY_BUTTON_X)
			pad.release(JOY_BUTTON_RIGHT_SHOULDER)
			holding = 0.0
			var what := ", ".join(screens)
			if not opened_in_fight.has(what):
				opened_in_fight[what] = true
				if t - last_dodge < 0.8:
					_fail("GAME BUG: in the middle of a fight a dodge (A) opened %s and stopped the game. On a controller A is both dodge and use, so dodging beside a chest opens its lid, and its inventory comes up a moment later with enemies all round" % what)
				else:
					_fail("GAME BUG: in the middle of a fight %s opened by itself and stopped the game (the bot pressed only X, A, RB and the sticks)" % what)
			await _close_screens()
			continue
		if g.ui.busy():
			pad.release(JOY_BUTTON_X)
			pad.release(JOY_BUTTON_RIGHT_SHOULDER)
			holding = 0.0
			var f0 := game_seconds
			await _clear_cards()
			t += game_seconds - f0
			last_hp = p.hp
			continue
		# What it has taken and dealt.
		if p.hp < last_hp:
			taken += last_hp - p.hp
			if on_hurt.is_valid():
				on_hurt.call(last_hp - p.hp)
		if falls > falls_at:
			end = "fell"
			# Falling wakes the player at the cave mouth: how long did the game take over that?
			var f0 := Time.get_ticks_usec()
			await physics_frame
			await physics_frame
			var ms := (Time.get_ticks_usec() - f0) / 1000.0
			if ms > 250.0:
				_fail("SLOW: after falling, the game froze for %.1f s while the player woke at the cave mouth (%.0f tiles away) on the bot's computer" % [ms / 1000.0, p.fell_at.distance_to(p.global_position) / TILE])
			break
		if topped and p.hp < p.max_hp * 0.5:
			dbg.heal(0)
		if potions >= 0 and p.hp > 0.0 and p.hp < p.max_hp * drink_at:
			var hd = g.tools.hands[0]
			if hd.drink_wait <= 0.0 and hd.bag.count("potion") > 0:
				hd.bag.take("potion", 1)
				hd.drink_wait = g.tools.POTION_WAIT
				p.hp = minf(p.hp + p.max_hp * clampf(g.tools.POTION_HEAL, 0.0, 1.0), p.max_hp)
				drunk += 1
		last_hp = p.hp
		var living: Array = foes_of.call()
		for e in living:
			if not seen.has(e):
				seen[e] = float(e.hp)
			elif float(e.hp) < float(seen[e]):
				dealt += float(seen[e]) - float(e.hp)
				seen[e] = float(e.hp)
				since_hit = 0.0
		for e in seen.keys():
			if not is_instance_valid(e) or e.dead:
				if float(seen[e]) > 0.0:
					dealt += float(seen[e])
					since_hit = 0.0
				seen[e] = 0.0
		since_hit += dt
		if living.is_empty():
			if not on_tick.is_valid():
				end = "won"
				break
			pad.walk(Vector2.ZERO)
			continue
		if since_hit > NO_HIT_LIMIT and not topped and press_ins > 6:
			end = "unreached"
			var near_e = null
			for e in living:
				if near_e == null or p.global_position.distance_to(e.global_position) < p.global_position.distance_to(near_e.global_position):
					near_e = e
			if near_e != null:
				_note("at the end the nearest was a %s%s, %.0f tiles away (doing: %s)" % [near_e.kind, " (elite)" if near_e.elite else "",
					p.global_position.distance_to(near_e.global_position) / TILE, str(near_e.get("mode"))])
			break
		# Who to go for: the nearest one that can be hurt.
		var at: Vector2 = p.global_position
		var target = null
		var best := INF
		for e in living:
			var d: float = at.distance_to(e.global_position) + (400.0 if e.immune else 0.0)
			if e == _boss_node():
				d -= 120.0             # (the boss first, when he can be hurt: his adds only when they are closer by far)
			if d < best:
				best = d
				target = e
		var to: Vector2 = target.global_position - at
		var dist := to.length()
		if OS.has_environment("BOT_TRACE") and int(t * 60.0) % 600 == 0:
			print("BOT TRACE t=%.0f living=%d target=%s%s d=%.0f hp=%.0f/%.0f mode=%s me=%s" % [t, living.size(), target.kind, " (elite)" if target.elite else "", dist, target.hp, target.max_hp, str(target.get("mode")), Nav.tile_of(at)])
		if ai != null:
			var took := taken - ai_took
			ai_took = taken
			var dn := dealt - ai_dealt
			ai_dealt = dealt
			if ai.tick(p, g, living, t, dt, keep, took, dn, _hurt_by() if took > 0.0 else ""):
				end = "ai_quit"
				break
			continue
		# Danger first: something near winding up its blow.
		dodge_cd -= dt
		evade_t -= dt
		if float(p.dodge_started) != seen_dodge:
			seen_dodge = float(p.dodge_started)
			real_dodges += 1
		if careful:
			# THE CAREFUL WAY (the dodge on a long timer): walk out of a wind-up, and press A only when a blow is
			# already coming down on you and walking has not got you out.
			for e in living:
				var m = e.get("mode")
				if m == null:
					m = e.get("state")
				var d: float = at.distance_to(e.global_position)
				var r: float = float(e.radius)
				if (str(m) in WINDUPS or str(m) == "bash_windup") and d < DODGE_NEAR + 40.0 + r * 2.0:
					evade = (at - e.global_position).normalized()
					evade_t = 0.3
				if smart and e == _boss_node() and str(m) in ["spin_windup", "spin"]:
					var away_s: Vector2 = (at - e.global_position).normalized()
					flee = (away_s * 0.55 + away_s.orthogonal() * 0.85 * round_dir).normalized()
					flee_t = 0.25
					continue
				if smart and e == _boss_node() and str(m) in ["smash_windup", "smash"] and e.has_method("smash_at"):
					var hit_at: Vector2 = e.smash_at()
					if at.distance_to(hit_at) < float(e.SMASH_REACH) + 24.0:
						var off_s: Vector2 = at - hit_at
						flee = off_s.normalized() if off_s.length() > 1.0 else (at - e.global_position).normalized().orthogonal()
						flee_t = 0.2
					continue
				if smart and str(m) in STRIKES and not (str(m) in ["grab_lunge", "lunge", "charge"]):
					continue
				if str(m) in STRIKES and d < r + float(STRIKES[str(m)]) and dodge_cd <= 0.0 and evade_t > -0.2:
					if p.dodge_charges <= 0:
						empty_a += 1
						empty_by[str(m)] = int(empty_by.get(str(m), 0)) + 1
						dodge_cd = 0.5
						continue
					pad.walk((at - e.global_position).normalized())
					pad.hold(JOY_BUTTON_A)
					await pad.frames(3)
					pad.release(JOY_BUTTON_A)
					dodges += 1
					dodged_by[str(m)] = int(dodged_by.get(str(m), 0)) + 1
					last_dodge = t
					dodge_cd = 0.9
					t += 3.0 / 60.0
					break
			if smart:
				# Falling scrap: out from under its shadow. A spike trap that wakes under you: off it.
				for sh in get_nodes_in_group("crown_shots"):
					if is_instance_valid(sh) and sh.get("landed") == false and sh.get("fall") != null:
						var dd: Vector2 = p.global_position + Vector2(0, 10) - sh.global_position
						if dd.length() < 46.0:
							flee = dd.normalized() if dd.length() > 1.0 else Vector2.RIGHT
							flee_t = 0.2
				if g.crown != null and g.crown.get("trap_at") != null:
					var tu: Vector2i = g.crown.tile_under(p)
					var tr = g.crown.trap_at.get(tu)
					if tr != null and str(tr.state) in ["warn", "rise", "up"]:
						var best_d := INF
						for dt2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							if g.crown.trap_at.has(tu + dt2):
								continue
							var c2: Vector2 = (Vector2(tu + dt2) + Vector2(0.5, 0.5)) * TILE - Vector2(0, 8)
							if c2.distance_to(p.global_position) < best_d and g.foes.nav.clear(p.global_position, c2):
								best_d = c2.distance_to(p.global_position)
								flee = (c2 - p.global_position).normalized()
								flee_t = 0.2
			# His rings: step round to a gap before the line reaches you; dodge through it only when there is no time.
			for ring in get_nodes_in_group("crown_shots"):
				if not is_instance_valid(ring) or not ring.has_method("in_gap"):
					continue
				var feet: Vector2 = p.global_position + Vector2(0, 10)
				var dv: Vector2 = (feet - ring.global_position) / 0.8
				dv.y /= 1.0 / 1.15
				var far_px := dv.length() - float(ring.r)
				if far_px < -8.0 or far_px > float(ring.speed) * 0.9:
					continue
				var arrive := maxf(far_px, 0.0) / float(ring.speed)
				var ang := dv.angle()
				var rot_then: float = float(ring.rot) + float(ring.spin) * arrive
				var off := fposmod(ang - rot_then + PI * 0.25, PI * 0.5) - PI * 0.25     # from the nearest gap's middle
				if absf(off) < float(ring.gap) * 0.35:
					continue
				var tangent := Vector2(-sin(ang), cos(ang)) * (-signf(off))
				evade = tangent
				evade_t = 0.15
				if far_px < 10.0 and absf(off) > float(ring.gap) * 0.5 and dodge_cd <= 0.0:
					if p.dodge_charges <= 0:
						empty_a += 1
						empty_by["ring"] = int(empty_by.get("ring", 0)) + 1
						dodge_cd = 0.5
					else:
						pad.walk((feet - ring.global_position).normalized())
						pad.hold(JOY_BUTTON_A)
						await pad.frames(3)
						pad.release(JOY_BUTTON_A)
						dodges += 1
						dodged_by["ring"] = int(dodged_by.get("ring", 0)) + 1
						dodge_cd = 0.9
						t += 3.0 / 60.0
				break
		elif dodge_cd <= 0.0:
			for e in living:
				var m = e.get("mode")
				if m == null:
					m = e.get("state")
				if str(m) in WINDUPS and at.distance_to(e.global_position) < DODGE_NEAR + float(e.radius) * 2.0:
					if p.dodge_charges <= 0:
						empty_a += 1
						empty_by[str(m)] = int(empty_by.get(str(m), 0)) + 1
					else:
						dodged_by[str(m)] = int(dodged_by.get(str(m), 0)) + 1
					var away: Vector2 = (at - e.global_position).normalized()
					pad.walk(away.rotated(0.6 if rng.randf() < 0.5 else -0.6))
					pad.hold(JOY_BUTTON_A)
					await pad.frames(3)
					pad.release(JOY_BUTTON_A)
					dodges += 1
					last_dodge = t
					dodge_cd = 0.9
					t += 3.0 / 60.0
					break
		if kill_rush > 0 and is_instance_valid(p):
			var hp_now := 0.0
			for e in living:
				if is_instance_valid(e):
					hp_now += float(e.hp)
			if hp_was >= 0.0 and hp_now < hp_was - 0.01 and p._on_finisher() and t - fin_last > 0.3:
				fin_last = t
				fin_hits += 1
				if fin_hits % kill_rush == 0:
					p.dodge_back()
			hp_was = hp_now
		if dodge_always and p.dodge_charges > 0 and dodge_cd <= 0.0 and not living.is_empty():
			var near_e = null
			for e in living:
				if is_instance_valid(e) and (near_e == null or at.distance_to(e.global_position) < at.distance_to(near_e.global_position)):
					near_e = e
			if near_e != null and at.distance_to(near_e.global_position) < 200.0:
				var side: Vector2 = (near_e.global_position - at).normalized().orthogonal() * (1.0 if always_n % 2 == 0 else -1.0)
				always_n += 1
				pad.walk(side)
				pad.hold(JOY_BUTTON_A)
				await pad.frames(3)
				pad.release(JOY_BUTTON_A)
				dodges += 1
				dodge_cd = 0.9
				t += 3.0 / 60.0
		# Keep the weapon's distance: walk in (round the rock when far), back off, or circle a little.
		var move := Vector2.ZERO
		# Nothing landing for a while (a pillar in the way of the shots, or the enemy stuck behind something):
		# go right up to it for a few seconds, round the rock, as a player would.
		if since_hit > 5.0 and press_in <= 0.0:
			press_in = 3.0
			since_hit = 2.0
			press_ins += 1
		press_in -= dt
		if press_in > 0.0 and dist > 26.0:
			way_t -= dt
			if way_t <= 0.0 or way.is_empty():
				way = g.foes.nav.path(at, target.global_position)
				way_t = 0.5
			while way.size() > 1 and at.distance_to(way[0]) < 14.0:
				way.remove_at(0)
			move = ((way[0] if not way.is_empty() else target.global_position) - at).normalized()
		elif dist > keep[1]:
			if dist > 70.0:
				way_t -= dt
				if way_t <= 0.0 or way.is_empty():
					way = g.foes.nav.path(at, target.global_position)
					way_t = 0.5
				while way.size() > 1 and at.distance_to(way[0]) < 14.0:
					way.remove_at(0)
				move = ((way[0] if not way.is_empty() else target.global_position) - at).normalized()
			else:
				move = to.normalized()
		elif dist < keep[0]:
			move = -to.normalized() * 0.8
		else:
			move = to.normalized().orthogonal() * 0.35
		if smart and target.has_method("guarding") and target.guarding() and press_in <= 0.0 and dist < 140.0:
			# Round the shield: walk a circle about it to its back before striking.
			var face: Vector2 = target.facing.normalized() if target.facing.length() > 0.1 else Vector2.RIGHT
			var from_t: Vector2 = (at - target.global_position).normalized()
			if from_t.dot(face) > -0.5:
				var behind: Vector2 = target.global_position - face * 40.0
				round_dir = 1.0 if from_t.orthogonal().dot(behind - at) >= 0.0 else -1.0
				move = (from_t.orthogonal() * round_dir * 1.0 + (to.normalized() if dist > keep[1] + 20.0 else -to.normalized() * 0.3)).normalized()
		if evade_t > 0.0:
			move = (evade + move * 0.25).normalized()
		flee_t -= dt
		if flee_t > 0.0:
			move = flee
		pad.walk(move)
		pad.aim(to.normalized())
		# Strike: X tapped (down 3 ticks, up 5), as a player taps through the combo.
		swing_t = (swing_t + 1) % 8
		if dist < keep[1] + 40.0 and not (smart and flee_t > 0.0):
			if swing_t == 0:
				pad.hold(JOY_BUTTON_X)
			elif swing_t == 3:
				pad.release(JOY_BUTTON_X)
		else:
			pad.release(JOY_BUTTON_X)
		# The rune (RB) whenever it is ready and an enemy is in reach. A hold rune (Whirlwind, Lance) is held.
		rune_cd -= dt
		if rune_check > 0.0:
			rune_check -= dt
			if rune_check <= 0.0:
				if float(p.ability_used[0]) != used_before or (p.hold_button == 0 and not p._is_bow()):
					runes += 1
				else:
					rune_cd = 0.3          # (a bow's drawn rune shot that a dodge cut short: the meter is kept, try again)
		if holding > 0.0:
			holding -= dt
			if holding <= 0.0:
				pad.release(JOY_BUTTON_RIGHT_SHOULDER)
		elif rune_cd <= 0.0 and dist < keep[1] + 60.0 and p.ability_ready(0) and not (smart and flee_t > 0.0):
			used_before = float(p.ability_used[0])
			pad.hold(JOY_BUTTON_RIGHT_SHOULDER)
			holding = 1.2
			rune_check = 0.25 + (float(p.get_script().RUNE_DRAW) + 0.1 if p._is_bow() else 0.0)   # (a bow's rune leaves RUNE_DRAW after the press)
			rune_cd = 3.0
	pad.release(JOY_BUTTON_X)
	pad.release(JOY_BUTTON_RIGHT_SHOULDER)
	pad.release(JOY_BUTTON_A)
	pad.walk(Vector2.ZERO)
	pad.aim(Vector2.ZERO)
	if ai != null:
		drunk += ai_drunk
		ai.finish(end, "after %.0f s; you took %.0f in all, dealt %.0f; %d potions drunk" % [t, taken, dealt, drunk])
	var kills := 0
	for e in seen.keys():
		if float(seen[e]) <= 0.0:
			kills += 1
	return {"end": end, "seconds": t, "press_ins": press_ins, "kills": kills, "foes": seen.size(), "taken": taken, "dealt": dealt,
		"hp_left": float(p.hp), "max_hp": float(p.max_hp), "dodges": dodges, "runes": runes, "real_dodges": real_dodges,
		"empty_a": empty_a, "empty_by": empty_by, "dodged_by": dodged_by, "style": ("ai" if ai != null else ("smart" if smart else ("careful" if careful else "quick"))),
		"refill": float(p.get_script().DODGE_REFILL), "potions": drunk, "moments": ai.moments if ai != null else 0,
		"blows": blows.stop(), "perks": perks_given.duplicate()}


# --- Perks (a measurement: the role trees): tests/bot/perk_watch.gd ------------------------------------------------

var perks_given: Array = []
func perks_on(g) -> void:
	var got: Array = PerkWatch.give(g)
	if not got.is_empty():
		perks_given = got


func _boss_node():
	var g = _game()
	if g == null or g.crown == null:
		return null
	var b = g.crown.get("boss")
	return b if b != null and is_instance_valid(b) and not b.immune else null


## What most likely hurt the player just now: the game does not say, so the bot reads who was near and what they
## were doing (his move by name, a champion or wave goblin by kind, else the room: rings, falling scrap, spikes).
const HIS_MOVES := {"spin_windup": "his spin", "spin": "his spin", "dizzy": "his spin",
	"grab_windup": "his grab and throw", "grab_lunge": "his grab and throw", "grab_throw": "his grab and throw",
	"pound_windup": "his ground pound rings", "pound": "his ground pound rings",
	"smash_windup": "his plain blow", "smash": "his plain blow"}

func _hurt_by() -> String:
	var p = _player()
	var g = _game()
	if str(p.carried) != "":
		return "his grab and throw"
	var b = g.crown.get("boss")
	var boss_here: bool = b != null and is_instance_valid(b) and not b.dead
	if boss_here and str(b.mode) in ["pound_windup", "pound"]:
		return "his ground pound rings"
	if boss_here and b.global_position.distance_to(p.global_position) < 130.0 and HIS_MOVES.has(str(b.mode)):
		return HIS_MOVES[str(b.mode)]
	var near = null
	var best := 110.0
	for f in dbg.foes_near(p.global_position, 110.0):
		if f["node"] != b and f["d"] < best:
			best = f["d"]
			near = f["node"]
	if near != null:
		var who := str(near.kind).replace("scrap_", "").replace("_", " ")
		return ("a champion: the " if near.elite else "a goblin wave: ") + who if g.crown.phase() <= 1 or near.elite else "a goblin wave: " + who
	if boss_here and bool(b.scrapping):
		return "falling scrap"
	if boss_here and HIS_MOVES.has(str(b.mode)):
		return HIS_MOVES[str(b.mode)]
	return "rings, falling scrap or spikes (nothing in reach)"


## THE BOSS SIMULATOR (batch 3, Darren: "the boss fight simulator thing where it would run the boss ... over and
## over"). For each weapon: `sim_fair` fair runs (to the first fall: how far a player gets) and `sim_topped` runs with
## health topped up (to the win: how long he takes to kill and how much health that costs). Each run is the lab's
## start: straight into his room, health full.
func _sim() -> void:
	dbg = Debug.new(_game())
	_put_lab()
	_player().knocked_out.connect(func(_p): falls += 1)
	await _clear_cards()
	await _close_screens()
	await _sim_on()


## The lab numbers of `set=` put in force (the boss simulator and the duels).
func _put_lab() -> void:
	for one in sim_set:
		var at: String = one.get_slice("=", 0)
		Lab.setup()
		if Lab.by_id.has(at):
			Lab.set_value(at, float(one.get_slice("=", 1)), false)
			print("BOT    %s is %s" % [at, one.get_slice("=", 1)])
		else:
			print("BOT    THE LAB HAS NO NUMBER " + at)


func _sim_on() -> void:
	if sim_all:
		var all: Array = Debug.test_weapons()
		if not sim_kinds.is_empty():
			all = all.filter(func(w): return sim_kinds.has(str(w["kind"])))
		if not sim_names.is_empty():
			all = all.filter(func(w): return sim_names.has(str(w["name"])))
		for n in all.size():
			if n % int(sim_part[1]) != int(sim_part[0]):
				continue
			var w: Dictionary = all[n]
			for k in sim_fair + sim_topped:
				var topped := k >= sim_fair
				_begin("Rattlecrown sim: %s, %s run" % [w["name"], "topped-up" if topped else "fair"], "Rattlecrown")
				if not dbg.equip(0, lined(w["data"])):
					_fail("the game would not take the weapon %s" % str(lined(w["data"])))
					_end()
					break
				_dress(str(w["kind"]))
				_note("weapon: %s (damage %s)" % [w["name"], str(_player().weapon.get("damage", "?"))])
				weapon_label = "%s (%s)" % [w["name"], {"sword": "close up, sword", "hammer": "close up, hammer", "bow": "from range, bow: shots", "staff": "from range, staff: bolts, uses mana"}.get(str(w.get("kind", "")), str(w.get("kind", "")))]
				await _boss(topped, w["kind"], w)
				_end()
		return
	for w in sim_weapons:
		for k in sim_fair:
			_begin("Rattlecrown sim, %s, fair run %d" % [w, k + 1], "Rattlecrown")
			await _boss(false, w)
			_end()
		for k in sim_topped:
			_begin("Rattlecrown sim, %s, topped-up run %d" % [w, k + 1], "Rattlecrown")
			await _boss(true, w)
			_end()


## BOT_ARMOUR (a measurement): a whole set put on, scrap, tin, copper or bronze (the bronze helm of the weapon's kind, the
## cuirass and legplates for a sword or hammer, else the scale coat and leggings), or none.
func _dress(kind: String, set := "") -> void:
	if set == "" and not OS.has_environment("BOT_ARMOUR"):
		return
	var g = _game()
	if set == "":
		set = OS.get_environment("BOT_ARMOUR")
	for slot in ["head", "body", "legs"]:
		g.gear.take_off(0, slot)
	var near: bool = kind in ["sword", "hammer"]
	var ids: Array = {"scrap": ["scrap_helm", "scrap_jerkin", "scrap_boots"], "tin": ["tin_helm", "tin_mail", "tin_boots"],
		"copper": ["copper_helm", "copper_mail", "copper_boots"],
		"bronze": ["bronze_%s_helm" % kind, "bronze_cuirass", "bronze_legplates"],
		"iron": ["iron_%s_helm" % kind, "iron_cuirass", "iron_legplates"]}.get(set, [])
	for id in ids:
		dbg.give(0, id)
		g.gear.put_on(0, id)
	_note("armour: %s, defence %d" % [set, int(g.gear.defence(0))])


## A weapon's runes and threads put to BOT_LINE ("saved_up,on_dodge,quake"), the rest of its seats left empty (a measurement).
static func lined(data: Array) -> Array:
	if not OS.has_environment("BOT_LINE"):
		return data
	var d := data.duplicate(true)
	var want := OS.get_environment("BOT_LINE").split(",", false)
	var line: Array = []
	for k in maxi((d[3] as Array).size(), want.size()):
		line.append(want[k] if k < want.size() else "")
	d[3] = line
	return d


## Rattlecrown (the lab's start: everybody into his Throne Room). `topped`: the player's health is filled whenever it
## gets low, so every phase is reached and checked; otherwise played fair, to the first fall.
func _boss(topped: bool, weapon := "sword", build := {}) -> void:
	var g = _game()
	if g == null:
		return
	if g.crown == null or not g.crown.ok():
		_fail("this world has no Rattlecrown to fight")
		return
	if not await _arm(weapon):
		return
	dbg.heal(0)
	var twice_before: bool = g.crown.twice_out
	var t_in := Time.get_ticks_usec()
	var why := dbg.start_boss()
	if look_mode:
		loading_s.append(["Into Rattlecrown's Throne Room (the lab's start)", (Time.get_ticks_usec() - t_in) / 1000000.0])
	if why != "":
		_fail("his fight would not start: " + why)
		return
	_skip = 3
	await pad.frames(20)
	var phases := {}               # phase -> seconds it began
	var t0 := game_seconds
	var bd := {"hp": -1.0, "dealt": 0.0}   # the damage that landed on HIM (not his champions or waves)
	# His dizzy after a spin (planning, 26 Dec: does the bot walk in and hit then?): how many, seconds, what landed in them,
	# how many had a blow land, and how near the player came in each (px, from his feet to the player's).
	var dz := {"times": 0, "seconds": 0.0, "dealt": 0.0, "hit_in": 0, "near": [], "was": false, "this": 0.0, "close": INF}
	var tick := func() -> bool:
		var bb = g.crown.get("boss")
		if bb != null and is_instance_valid(bb):
			var dizzy: bool = str(bb.get("mode")) == "dizzy"
			var landed := 0.0
			if float(bd["hp"]) >= 0.0 and float(bb.hp) < float(bd["hp"]):
				landed = float(bd["hp"]) - float(bb.hp)
				bd["dealt"] = float(bd["dealt"]) + landed
			bd["hp"] = float(bb.hp)
			if dizzy:
				if not dz["was"]:
					dz["times"] = int(dz["times"]) + 1
					dz["this"] = 0.0
					dz["close"] = INF
				dz["seconds"] = float(dz["seconds"]) + 1.0 / 60.0
				dz["dealt"] = float(dz["dealt"]) + landed
				dz["this"] = float(dz["this"]) + landed
				dz["close"] = minf(float(dz["close"]), _player().global_position.distance_to(bb.global_position))
			elif dz["was"]:
				if float(dz["this"]) > 0.0:
					dz["hit_in"] = int(dz["hit_in"]) + 1
				dz["near"].append(snappedf(float(dz["close"]), 1.0))
			dz["was"] = dizzy
		var st: Dictionary = dbg.boss_state()
		var ph := int(st.get("phase", 0))
		if ph > 0 and not phases.has(ph):
			phases[ph] = game_seconds - t0
			print("BOT    phase %d at %.0f s" % [ph, game_seconds - t0])
		return str(st.get("stage", "")) == "won"
	# (Only who is in his Throne Room: since version 143 the yard's own rooms keep their groups on the land just past
	# its walls, where nobody can reach them from in here.)
	var in_room: Rect2 = g.crown.room_rect().grow(32.0)
	var who := func() -> Array:
		return dbg.foes_near(_player().global_position, 900.0).filter(func(f): return in_room.has_point(f["at"])).map(func(f): return f["node"])
	var limit := 900.0 if topped else (float(OS.get_environment("BOT_BOSS_LIMIT")) if OS.has_environment("BOT_BOSS_LIMIT") else 360.0)
	var hurt := {}                 # what hurt the player (best guess from who was near): name -> damage
	var by_phase := {}             # phase -> damage taken in it
	var on_hurt := func(amount: float) -> void:
		var what := _hurt_by()
		hurt[what] = float(hurt.get(what, 0.0)) + amount
		var ph := int(g.crown.phase())
		by_phase[ph] = float(by_phase.get(ph, 0.0)) + amount
	var r: Dictionary = await _brawl(weapon, who, limit, topped, tick, on_hurt)
	r["hurt"] = hurt
	r["by_phase"] = by_phase
	r["weapon"] = weapon
	r["boss_dealt"] = bd["dealt"]
	dz.erase("was")
	dz.erase("this")
	dz.erase("close")
	r["dizzy"] = dz
	_note("his dizzy: %d time(s), %.1f s in all, %.0f of his health taken then, a blow landed in %d of them; nearest the player came in each: %s" % [dz["times"], dz["seconds"], dz["dealt"], dz["hit_in"], str(dz["near"])])
	r["damage"] = float(_player().weapon.get("damage", 0.0))
	if not build.is_empty():
		r["build"] = build["name"]
		r["source"] = build["source"]
		r["metal"] = build["metal"]
	if topped:
		await _shot("boss")
	var st: Dictionary = dbg.boss_state()
	r["phases"] = phases
	r["topped"] = topped
	r["phase_end"] = int(st.get("phase", 0)) if r["end"] != "won" else 5
	r["boss_hp"] = st.get("boss_hp", 0.0)
	r["boss_max"] = st.get("boss_max", 0.0)
	var parts: Array = []
	for ph in [1, 2, 3, 4]:
		if phases.has(ph):
			parts.append("phase %d at %.0f s" % [ph, phases[ph]])
	_note("reached: %s" % (", ".join(parts) if not parts.is_empty() else "no phase"))
	if r["end"] == "won":
		_note("WON in %.0f s, %.0f damage taken, %d dodge(s), rune used %d time(s)" % [r["seconds"], r["taken"], r["real_dodges"], r["runes"]])
		# The Twice thread falls from him a moment after (crown.gd counts it down).
		if twice_before:
			r["twice"] = true                # (this world's one thread fell in an earlier run)
		else:
			await _until(func(): return g.crown.twice_out, 8.0)
			r["twice"] = bool(g.crown.twice_out)
			if g.crown.twice_out:
				_note("the Twice thread dropped")
			else:
				_fail("he was beaten but the Twice thread never dropped")
	else:
		var how := {"fell": "the player fell", "time": "ran out of time"}
		var his := "fighting his three champions, before he got up" if r["phase_end"] <= 1 else "his health %.0f of %.0f" % [r["boss_hp"], r["boss_max"]]
		_note("%s in phase %d after %.0f s (%s), %.0f damage taken, %d dodge(s), rune used %d time(s)" % [
			how.get(r["end"], r["end"]), r["phase_end"], r["seconds"], his, r["taken"], r["real_dodges"], r["runes"]])
		if topped:
			_fail("with health kept topped up the bot still did not beat him in %.0f s (stopped in phase %d)" % [limit, r["phase_end"]])
		if g.crown.fighting():
			dbg.end_boss()
			_skip = 3                  # (the debug mode took everybody back: the land is painted all at once there)
	boss_runs.append(r)
	# Back where the lab took everybody from, healed, for whatever comes next.
	await pad.frames(30)
	if g.crown.fighting():
		dbg.end_boss()
		_skip = 3                  # (the debug mode took everybody back: the land is painted all at once there)
	g.back_boss("rattlecrown")
	_skip = 3
	dbg.heal(0)
	await pad.frames(30)
	if g.crown.stage == "won":
		g.crown.stage = "wait"         # (so the next run can start him again; the lab does the same)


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


# --- Batch 15: older saved worlds -------------------------------------------------------------

## An older version's bot made a character and a world, mined, felled and saved (oldworlds.sh). Can this version open
## them, play on in them, save them and open them again?
## OLD_COAT=1 (version 159): a save from 158 with the Bronze scale coat and the Bronze-studded leggings worn, in the bag,
## in the chest by the cave and on the ground. Each should now be the cuirass or the legplates, one in each place.
func _old_coat(g) -> void:
	var old := ["bronze_scale_coat", "bronze_leggings"]
	var now := {"bronze_scale_coat": "bronze_cuirass", "bronze_leggings": "bronze_legplates"}
	var bag = g.tools.bag_of(0)
	var worn := [str(g.gear.worn_in(0, "body")), str(g.gear.worn_in(0, "legs")), str(g.gear.worn_in(0, "head"))]
	_note("worn: %s" % ", ".join(worn))
	var stores_text := JSON.stringify(g.loot.stores_data())
	var drops_text := JSON.stringify(g.loot.drops.data())
	for o in old:
		var n: String = now[o]
		var slot := "body" if n == "bronze_cuirass" else "legs"
		var checks := {
			"worn": str(g.gear.worn_in(0, slot)) == n,
			"in the bag": int(bag.count(n)) == 1 and int(bag.count(o)) == 0,
			"in the chest by the cave": stores_text.contains("\"%s\"" % n) and not stores_text.contains("\"%s\"" % o),
			"on the ground": drops_text.contains("\"%s\"" % n) and not drops_text.contains("\"%s\"" % o),
		}
		for where in checks:
			if checks[where]:
				_note("%s came across as %s %s" % [o, n, where])
			else:
				_fail("GAME BUG: the old %s is not a %s %s (bag %d/%d)" % [o, n, where, int(bag.count(n)), int(bag.count(o))])
	_note("chest by the cave: %s" % stores_text.left(300))


## OLD_PERKS=<n>: the older version's character had n perks of the old role trees (BOT_PERKS when it was made). Since
## the redone trees (24 December 2026) such a character has none and every point back, and is told so once.
func _old_perks(g) -> void:
	var lv = g.levels
	var had := int(OS.get_environment("OLD_PERKS"))
	var said := ""
	for k in 400:
		if str(g.loot.said) != "":
			said = str(g.loot.said)
			if said.to_lower().contains("tree") or said.to_lower().contains("point"):
				break
		await physics_frame
	_note("perks now %s, level %d, points to spend %d; said: \"%s\"" % [str(lv.perks[0]), int(lv.level), int(lv.points(0)), said])
	if not (lv.perks[0] as Array).is_empty():
		_fail("GAME BUG: the older character still has perks of the old trees: %s" % str(lv.perks[0]))
	if int(lv.points(0)) < mini(had, int(lv.level)):
		_fail("GAME BUG: the older character's %d point(s) did not all come back (%d to spend at level %d)" % [had, int(lv.points(0)), int(lv.level)])
	if not (said.to_lower().contains("tree") or said.to_lower().contains("point")):
		_fail("GAME BUG: nothing was said of the points given back")


func _old_world() -> void:
	_begin("Open a character and world saved by version %s" % old_label, "Older saved worlds")
	await _load_game()
	var g = _game()
	if g != null:
		var bag = g.tools.bag_of(0)
		var had := {}
		for it in ["stone", "wood", "tin_ore"]:
			had[it] = bag.count(it)
		_note("in the bag on opening: %s (version %s's bot mined rock and tin and felled a tree before saving)" % [str(had), old_label])
		if OS.get_environment("OLD_COAT") == "1":
			_old_coat(g)
		if OS.get_environment("OLD_PERKS") != "":
			await _old_perks(g)
		elif int(had["stone"]) + int(had["wood"]) + int(had["tin_ore"]) == 0:
			_fail("the bag came back empty: what version %s's bot gathered is gone" % old_label)
		if (g.map.dug as Dictionary).is_empty() and OS.get_environment("OLD_COAT") != "1":
			_fail("no dug tiles in the world after opening it (version %s's bot mined some)" % old_label)
		else:
			_note("%d dug tile(s) in the world" % (g.map.dug as Dictionary).size())
	_end()
	if _game() == null:
		return
	dbg = Debug.new(_game())
	_begin("Play on in the older world: walk, mine, fell", "Older saved worlds")
	await _wander(2)
	await _mine(LandMap.ROCK, "stone")
	await _fell()
	_end()
	_begin("Save it in version %s and open it again" % _version(), "Older saved worlds")
	_remember()
	await _to_title()
	await _load_game()
	if _game() != null:
		await _compare()
	_end()


# --- Batch 4 (look.gd) ------------------------------------------------------------------------

func _look() -> void:
	dbg = Debug.new(_game())
	_player().knocked_out.connect(func(_p): falls += 1)
	LandLight.fixed = 0.0          # (pictures in daylight; the night is its own step)

	if OS.get_environment("BOT_STOP") == "area":
		_begin("probe", "Speed round the land")
		await lk.area("quarry")
		_end()
		return
	_begin("Menus on the controller", "Menus and controller")
	await _clear_cards()
	await lk.pause_menu()
	await lk.inventory()
	await lk.map()
	await lk.lab()
	await lk.forge()
	for k in ["smelter", "workbench", "anvil"]:
		await lk.station(k)
	await pad.frames(30)
	_why_still()
	_end()
	_begin("Version 160's menus: every station page, Pip's shop, the smith, the waystones, the forge's hall", "Menus and controller")
	await lk.menus160()
	await _close_screens()
	_end()
	_begin("The same screens on a keyboard", "Menus and controller")
	await lk.keys160()
	await _close_screens()
	_end()
	_begin("The role trees: learning on the controller", "Menus and controller")
	await lk.trees_tour()
	await _close_screens()
	_end()
	if OS.get_environment("BOT_STOP") == "menus":
		return

	_begin("Walking and dodging", "Moving about")
	await _walk_to(_open_ground(), 14.0, "open ground near the cave mouth")
	await lk.still_watch()
	await lk.walk_film()
	await lk.dodge_film()
	if not _open_screens().is_empty():
		_fail("GAME BUG: dodging (A) opened %s: A is the controller's dodge and its use button too" % ", ".join(_open_screens()))
		await _close_screens()
	_end()

	_begin("Mine rock with the pickaxe", "Gathering")
	lk.film_at_work("pickaxe_rock", "The pickaxe on rock", 2, 1.2, 90)
	await _mine(LandMap.ROCK, "stone")
	lk.cut()
	_end()
	_begin("Mine tin ore", "Gathering")
	lk.film_at_work("pickaxe_tin", "The pickaxe on tin ore", 2, 1.2, 90)
	await _mine(LandMap.TIN, "tin_ore")
	lk.cut()
	_end()
	_begin("Fell a tree with the axe", "Gathering")
	lk.film_at_work("axe_pine", "The axe on a pine, to its fall", 2, 1.8, 150)
	await _fell()
	await pad.frames(60)
	lk.cut()
	_end()

	_begin("Each weapon in the air", "Fighting")
	await _walk_to(_open_ground(), 14.0, "open ground near the cave mouth")
	for w in ["sword", "bow", "hammer", "staff"]:
		await lk.weapon_film(w)
	_end()
	_begin("Hammer against goblins (filmed)", "Fighting")
	lk.kill_film()
	await _fight("hammer", ["goblins"])
	lk.cut()
	_end()

	for a in ["mouth"] + Array(Look.AREAS) + ["night"]:
		_begin("Frame rate: %s" % Look.AREA_NAMES.get(a, a), "Speed round the land")
		await lk.area(a)
		_end()
		if OS.get_environment("BOT_STOP") == "area":
			return
	LandLight.fixed = 0.0

	_begin("Rattlecrown, every phase (health kept topped up)", "Rattlecrown")
	lk.boss_film()
	await _boss(true)
	lk.cut()
	_end()

	_begin("Pause menu, back to the title", "Menus and controller")
	dbg.teleport(0, _player().spawn_point)
	_skip = 3
	await pad.frames(30)
	_remember()
	await _to_title()
	_end()
	_begin("Load the same character and world", "Saving and loading")
	await _load_game()
	_end()
	if _game() != null:
		dbg = Debug.new(_game())
		_begin("Everything still there after loading", "Saving and loading")
		await _compare()
		_end()
		_begin("The map after loading", "Menus and controller")
		await _clear_cards()
		await lk.map(true)
		_end()
		await _shot("loaded")
	LandLight.fixed = -1.0


## Open ground near the cave mouth, well away from anything A would use (the forge's door, stations, chests).
func _open_ground() -> Vector2:
	var g = _game()
	var nav = g.foes.nav
	var home: Vector2 = _player().spawn_point
	var c := Nav.tile_of(home)
	for r in range(3, 30):
		for k in 24:
			var a := float(k) * TAU / 24.0
			var t := c + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			var m := Nav.middle_of(t)
			if not nav.is_free(t) or nav.steps(home, m) < 0:
				continue
			var clear := true
			for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-2, -2), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2)]:
				if not nav.is_free(t + d):
					clear = false
			for it in g.interactables:
				if (it["at"] as Vector2).distance_to(m) < float(it.get("radius", 40.0)) + 48.0:
					clear = false
			if clear:
				return m
	_note("found no open ground clear of the things A uses near the cave mouth")
	return home


## Says why the player cannot move, if it cannot.
func _why_still() -> void:
	var p = _player()
	var g = _game()
	var why: Array = []
	if paused: why.append("the game is paused")
	if p.frozen: why.append("the player is frozen")
	if g.ui.busy(): why.append("a card is up")
	if p.get("need_release") == true: why.append("the player waits for the buttons to be let go")
	if not _open_screens().is_empty(): why.append(", ".join(_open_screens()) + " open")
	if g.packs != null and not g.packs.allowed: why.append("the inventory is not allowed")
	print("BOT  still? ", why, " in hand: ", g.tools.tool_of(0), " weapon ", g.builds[0].weapon())


# --- Pictures and the report -------------------------------------------------------------------

func _shot(name: String) -> void:
	if not shots or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


## BATCH 5: every recipe (recipes.gd).
func _recipes() -> void:
	var g = _game()
	dbg = Debug.new(g)
	rc = Recipes.new(self)
	await _clear_cards()
	_begin("Where every material comes from on this land", "Crafting")
	rc.census()
	for item in rc.sources:
		var s: Dictionary = rc.sources[item]
		if s.has("nearest"):
			_note("%s: %s; the nearest %s" % [item, s["note"], ("%d tiles' walk from the cave mouth" % int(s["nearest"])) if int(s["nearest"]) >= 0 else "CANNOT BE WALKED TO"])
			if int(s["nearest"]) < 0 and int(s["count"]) > 0:
				_fail("no %s the player can walk to from the cave mouth" % item)
			elif int(s["count"]) == 0:
				_fail("there is no %s on this land" % item)
		else:
			_note("%s: %s" % [item, s["note"]])
	_end()
	if gather_too:
		await rc.gather()
	_begin("Make every recipe at its station", "Crafting")
	rc.make_all()
	_end()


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
	if Torches.put > 0:
		lines.append("%d torch(es) put down to see by under the hill, %d of them given." % [Torches.put, Torches.given])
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
		j.store_string(JSON.stringify({"passed": passed, "version": _version(), "seed": seed_value, "steps": st, "errors": errors, "stuck": stuck, "loading": loading_s, "fights": _plain(fights), "boss": _plain(boss_runs), "sim": sim, "look": lk.report() if lk != null else {}, "recipes": rc.report() if rc != null else {}, "long": lr.report() if lr != null else {}, "duels": du.report() if du != null else {}, "focus": focus, "coop": co.report() if co != null else {}, "seeds": sd.report() if sd != null else {}, "goals": gl.report() if gl != null else {}, "mash": ms.report() if ms != null else {}, "rebind": rb.report() if rb != null else {}, "places": _plain([pl.report()])[0] if pl != null else {}, "looks": _plain([lks.report()])[0] if lks != null else {}, "falls": falls, "window": DisplayServer.get_name() != "headless"}, "\t"))
	print("")
	print(text)
	print("")
	print("BOT PASSED" if passed else "BOT FAILED")
	quit(0 if passed else 1)


## Numbers and words only, for the json (no nodes as keys).
func _plain(runs: Array) -> Array:
	var out_: Array = []
	for r in runs:
		var c := {}
		for k in r:
			c[k] = r[k]
		out_.append(c)
	return out_


func _version() -> String:
	var v = load("res://scripts/version.gd")
	if v != null and v.get("NUMBER") != null:
		return str(v.NUMBER)
	return "?"
