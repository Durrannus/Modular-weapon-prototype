extends RefCounted
## BATCH 6 OF THE TEST BOT: THE OVERNIGHT LONG RUN (Darren, 17 December 2026: "Yeah, I'd like it overnight"; his "Go"
## on 18 December). One character in one world, played for hours (faster than real time, headless) in rounds that
## go on until the hours are up:
##   - a jump to another part of the land (the land is painted and dropped as you go: what a long trip does),
##   - a short walk about, mining rock and tin, felling a tree when one is near,
##   - a fight with the next weapon in turn against the nearest group,
##   - every SAVE_EVERY rounds: Start > Back to title, load the same character and world, and check nothing was lost.
## All along it samples (every SAMPLE_EVERY seconds of real time) what grows when something leaks or slows down:
## memory, objects and nodes (and nodes left outside the tree), the frame's own work, the game seconds played.
## The rundown (long.py) shows how each changed from the first hour to the last, and every round's trouble.
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- long hours=6 seed=.. out=..
## Not part of the game: tests/ is never in the pack.

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Debug := preload("res://tests/bot/debug.gd")

const SAMPLE_EVERY := 60.0          # seconds of real time between samples
const SAVE_EVERY := 5               # rounds between going back to the title and loading again
const WEAPONS := ["sword", "bow", "hammer", "staff"]
const KINDS := {"sword": ["goblins", "hounds"], "bow": ["hounds", "goblins"], "hammer": ["goblins", "hounds"], "staff": ["creatures", "hounds"]}

var bot                             # play.gd
var hours := 6.0
var t0_ms := 0
var samples: Array = []             # [{real_min, game_min, mem_mb, objects, nodes, orphans, frame_ms, rounds}]
var rounds := 0
var acts := {}                      # what was done: {name: {n, ok, problems: [first few], frames: {n, total_ms, worst_ms, slow}}}
var _next_sample := 0.0
var _frames_seen := 0               # (the bot's own frame list, read since the last sample)


func _init(b, h: float) -> void:
	bot = b
	hours = h


func real_min() -> float:
	return float(Time.get_ticks_msec() - t0_ms) / 60000.0


func run() -> void:
	t0_ms = Time.get_ticks_msec()
	_sample()
	while real_min() < hours * 60.0:
		rounds += 1
		print("LONG  round %d, %.0f min of real time" % [rounds, real_min()])
		await _round()
		if bot._game() == null:
			_act_fail("Game", "the game was gone after round %d" % rounds)
			break
		if real_min() >= _next_sample:
			_sample()
	_sample()


func _round() -> void:
	var g = bot._game()
	if bot.dbg == null or bot.dbg.g != g:
		bot.dbg = Debug.new(g)
	await bot._clear_cards()
	# A jump somewhere else on the land.
	var to := _somewhere(g)
	if to != Vector2.INF:
		bot.dbg.heal(0)
		bot.dbg.teleport(0, to)
		bot._skip = 3
		await bot.pad.frames(20)
	await _do("Walk about", func(): await bot._wander(2))
	await _keep_room(g)
	await _do("Mine rock", func(): await bot._mine(LandMap.ROCK, "stone"))
	await _do("Mine tin", func(): await bot._mine(LandMap.TIN, "tin_ore"))
	if rounds % 2 == 0:
		await _do("Fell a tree", func(): await bot._fell())
	var weapon: String = WEAPONS[(rounds - 1) % WEAPONS.size()]
	await _do("Fight with the " + weapon, func(): await bot._fight(weapon, KINDS[weapon]))
	if rounds % SAVE_EVERY == 0:
		bot._remember()
		await _do("Save, back to the title", func(): await bot._to_title())
		await _do("Load the same character and world", func(): await bot._load_game(), false)
		if bot._game() != null:
			bot.dbg = Debug.new(bot._game())
			await _do("Everything there after loading", func(): await bot._compare())
	bot.expect.erase("dug")
	bot.expect.erase("felled")


## A step of the round, timed like the bot's own, then folded into `acts` (hours of steps would make a page nobody reads).
func _do(name: String, what: Callable, needs_game := true) -> void:
	if needs_game and bot._game() == null:
		return
	bot._begin(name, "Long run")
	await what.call()
	bot._end()
	var s: Dictionary = bot.steps.pop_back()
	var a: Dictionary = acts.get(name, {"n": 0, "ok": 0, "problems": [], "frames": {"n": 0, "total_ms": 0.0, "worst_ms": 0.0, "slow": 0}, "seconds": 0.0})
	a["n"] += 1
	a["seconds"] += float(s.get("seconds", 0.0))
	if s["ok"]:
		a["ok"] += 1
	else:
		for n in s["notes"]:
			if str(n).begins_with("PROBLEM") and (a["problems"] as Array).size() < 8:
				a["problems"].append("round %d, %.0f min: %s" % [rounds, real_min(), str(n).substr(9)])
	var f: Dictionary = s["frames"]
	a["frames"]["n"] += int(f["n"])
	a["frames"]["total_ms"] += float(f["mean_ms"]) * float(f["n"])
	a["frames"]["worst_ms"] = maxf(float(a["frames"]["worst_ms"]), float(f["worst_ms"]))
	a["frames"]["slow"] += int(f["slow"])
	acts[name] = a


func _act_fail(name: String, text: String) -> void:
	var a: Dictionary = acts.get(name, {"n": 0, "ok": 0, "problems": [], "frames": {"n": 0, "total_ms": 0.0, "worst_ms": 0.0, "slow": 0}, "seconds": 0.0})
	a["n"] += 1
	a["problems"].append(text)
	acts[name] = a


## The bag kept from filling: what the bot gathers is put away, as a player would at a store.
func _keep_room(g) -> void:
	var bag = g.tools.bag_of(0)
	for it in ["stone", "tin_ore", "copper_ore", "wood", "heather", "feather", "hide_small", "gut", "hide_large", "goat_horn"]:
		var n: int = bag.count(it)
		if n > 0:
			bag.take(it, n)


## Open ground the player could walk to from the cave, somewhere new on the land (the bot's own dice).
func _somewhere(g) -> Vector2:
	var nav = g.foes.nav
	var home: Vector2 = bot._player().spawn_point
	for t in 200:
		var a: float = bot.rng.randf() * TAU
		var r: float = bot.rng.randf_range(10.0, 160.0)
		var tile := Nav.tile_of(home) + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
		if not nav.is_free(tile):
			continue
		if nav.steps(home, Nav.middle_of(tile)) < 0:
			continue
		return Nav.middle_of(tile)
	return Vector2.INF


func _sample() -> void:
	var ms: PackedFloat32Array = bot._frame_ms
	var mean := 0.0
	var count := 0
	var total := 0.0
	for st in acts.values():
		total += float(st["frames"]["total_ms"])
		count += int(st["frames"]["n"])
	# (The frames of the steps since the last sample: the running totals' difference.)
	var prev: Dictionary = samples.back() if not samples.is_empty() else {"_total": 0.0, "_count": 0}
	if count > int(prev["_count"]):
		mean = (total - float(prev["_total"])) / float(count - int(prev["_count"]))
	var s := {
		"real_min": snappedf(real_min(), 0.1),
		"game_min": snappedf(bot.game_seconds / 60.0, 0.1),
		"mem_mb": snappedf(float(OS.get_static_memory_usage()) / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"frame_ms": snappedf(mean, 0.01),
		"rounds": rounds,
		"_total": total, "_count": count,
	}
	samples.append(s)
	_next_sample = real_min() + SAMPLE_EVERY / 60.0
	print("LONG  sample: %.0f min real, %.0f min played, %.1f MB, %d objects, %d nodes (%d orphans), frame %.2f ms, %d rounds" % [
		s["real_min"], s["game_min"], s["mem_mb"], s["objects"], s["nodes"], s["orphans"], s["frame_ms"], rounds])
	if ms.size() > 0:
		pass


func report() -> Dictionary:
	var out: Array = []
	for s in samples:
		var c: Dictionary = s.duplicate()
		c.erase("_total")
		c.erase("_count")
		out.append(c)
	return {"hours": hours, "rounds": rounds, "samples": out, "acts": acts, "real_min": snappedf(real_min(), 0.1), "game_min": snappedf(bot.game_seconds / 60.0, 0.1)}
