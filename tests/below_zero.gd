extends SceneTree
## A LAND WHOLLY BELOW ZERO IS THE SAME LAND (joining the forest to the world, step two; docs/code-notes.md). The
## Highlands never reach a tile below zero, so nothing in the game shows a fault there until another biome is laid north
## or west of them: a "/ 16" that rounds toward zero, a "% 4" that comes out below zero, a "no such tile" written as
## (-1, -1), a number two tiles share. So this makes TWO copies of the game in a folder of its own (the scripts copied, all
## else linked) in which the Highlands lie elsewhere: one with every tile above zero, one MOVED tiles up and to the left
## of it, every tile below zero. Each lays the same worlds, paints them, plays in them, saves and opens them again
## (tests/below_zero_side.gd), and every number the two write down is held against the other: the same, or moved.
##
## "Random" numbers made from a PLACE would rightly come out otherwise in another place. In both copies they are made to
## repeat (FOLD), so that they come out the same; the two copies differ in nothing but where the land lies.
##
##   godot --headless --path . -s tests/below_zero.gd [-- seeds=1,2 keep=1 | plain=<a new folder>]
##
## Where they lie is chosen so that both have the same smallest step between two numbers (a Vector2's numbers are finer
## near zero): the cave at tile 1536 and at tile -1536. Else a tile or two of rock in a land would differ for that alone.
const ABOVE := 1536               # the tile of the cave mouth, above zero (x and y) ...
const MOVED := 3072               # ... and how far off the other one is: a whole number of chunks, thirds, halves and quarters
const FOLD := 63                  # places' dice repeat after this many (MOVED is a whole number of FOLD + 1 in every unit used)
const H := "scripts/highlands/"
const SEEDS := [424242]             # (seeds=424242,777,... by hand: about a minute more each)
const LEFT_OUT := ["scripts", ".git", ".claude"]
const SUITES := [["highlands_helper"], ["forest_dig"], ["forest_finds"], ["forest", "only=game"]]
const WAITS := 420.0              # seconds for all the sides together
var arg := {}
var failed := 0
var checks := 0
var told := 0
var slack := 0.02                # how far apart two numbers may be and still be the same: rounding


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var c := a.find("=")
		arg[a.left(c)] = a.substr(c + 1)
	_go.call_deferred()


func _go() -> void:
	if arg.has("plain"):         # (only the third copy, in this folder: to run any other suite in by hand)
		_copy(arg["plain"], true, false)
		quit(1 if failed > 0 else 0)
		return
	var seeds: Array = SEEDS if not arg.has("seeds") else Array(arg["seeds"].split(","))
	var top := OS.get_cache_dir().path_join("below_zero_%d" % OS.get_process_id())
	_wipe(top)
	for side in ["above", "below"]:
		_copy(top.path_join(side), side == "below")
	if failed == 0:
		var runs: Array = []
		for s in seeds:
			for side in ["above", "below"]:
				var to := top.path_join("%s_%s" % [side, s])
				runs.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", top.path_join(side), "--fixed-fps", "60",
					"--log-file", to + ".txt", "-s", "tests/below_zero_side.gd", "--", "seed=%s" % s, "to=" + to + ".bin"]))
		await _wait_for(runs)
		for s in seeds:
			_hold(top, str(s))
		await _suites(top)
	if not arg.has("keep"):
		_wipe(top)
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


func _wait_for(runs: Array) -> void:
	var until := Time.get_ticks_msec() + int(WAITS * 1000.0)
	while runs.any(func(p): return OS.is_process_running(p)) and Time.get_ticks_msec() < until:
		await create_timer(0.2).timeout
	for p in runs:
		if OS.is_process_running(p):
			OS.kill(p)


## The checks of the painter's C helper and of Hollowoak Forest, run in a third copy: below zero, places' dice as in the
## game (the helper's cannot be told to repeat, and it must agree with the script's all the same).
func _suites(top: String) -> void:
	var at := top.path_join("as_it_is")
	_copy(at, true, false)
	var runs: Array = []
	for one: Array in SUITES:
		runs.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", at, "--fixed-fps", "60", "--log-file", top.path_join(one[0] + ".txt"),
			"-s", "tests/%s.gd" % one[0], "--"] + one.slice(1)))
	await _wait_for(runs)
	for one: Array in SUITES:
		var said := FileAccess.get_file_as_string(top.path_join(one[0] + ".txt"))
		var bad := Array(said.split("\n")).filter(func(l): return l.contains("FAIL") or l.contains("SCRIPT ERROR"))
		_check(bad.is_empty() and said.contains("0 failed"), "tests/%s.gd, run below zero: %s" % [one[0], str(bad.slice(0, 4)) if not bad.is_empty() else said.right(200)])


func _check(ok: bool, words: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL  ", words)


# --- The two copies ----------------------------------------------------------------------------------

func _wipe(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	var dir := DirAccess.open(d)
	for f in DirAccess.get_files_at(d):
		dir.remove(f)
	for n in DirAccess.get_directories_at(d):
		if dir.is_link(n):
			dir.remove(n)
		else:
			_wipe(d.path_join(n))
	DirAccess.remove_absolute(d)


func _copy(to: String, below: bool, repeats := true) -> void:
	var from := ProjectSettings.globalize_path("res://").trim_suffix("/")
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	dir.include_hidden = true
	for n in Array(dir.get_directories()) + Array(dir.get_files()):
		if n not in LEFT_OUT:
			dir.create_link(from.path_join(n), to.path_join(n))
	_copy_scripts(from + "/scripts", to + "/scripts")
	var fold := "\n\tx &= %d\n\ty &= %d" % [FOLD, FOLD]
	var mid := ABOVE - (MOVED if below else 0)
	# (The forest beside them has dice of its own that do not repeat, and reaches to the sheet's end: its own suites lay it above
	# and below zero, tests/biomes.gd.)
	_change(to, H + "biomes.gd", [["static var ON := ", "static var ON := false and "]])
	_change(to, H + "land_map.gd", [["const LOW := -384 ", "const LOW := %d " % (mid - 768)], ["const MID := 384 ", "const MID := %d " % mid]])
	_change(to, H + "world_gen.gd", [
		# (the Highlands' own ground ends at 0 and at SIZE: there the two would not be alike)
		["if x < first + 1 or y < first + 1 or x >= past - 1 or y >= past - 1:", "if not LandMap.WHOLE.grow(-1).has_point(Vector2i(x, y)):"],
		["if x < first or y < first or x >= past or y >= past:", "if not LandMap.WHOLE.has_point(Vector2i(x, y)):"],
		["if at.x < first + 2 or at.y < first + 2 or at.x >= past - 2 or at.y >= past - 2:", "if not LandMap.WHOLE.grow(-2).has_point(at):"],
		["maxi(floori(at.x - ex), first + 4)", "floori(at.x - ex)"], ["maxi(floori(at.y - ey), first + 4)", "floori(at.y - ey)"],
		["mini(ceili(at.x + ex), past - 5)", "ceili(at.x + ex)"], ["mini(ceili(at.y + ey), past - 5)", "ceili(at.y + ey)"]])
	if not repeats:
		_change(to, "scripts/forest/forest_map.gd", [["const AREA := Rect2i(239, 200,", "const AREA := Rect2i(%d, %d," % [239 - 384 + mid, 200 - 384 + mid]]])
		return
	_change(to, H + "world_gen.gd", [
		["func _mix(x: int, y: int, s: int) -> int:", "func _mix(x: int, y: int, s: int) -> int:" + fold],
		["static func mix(x: int, y: int, salt: int) -> int:", "static func mix(x: int, y: int, salt: int) -> int:" + fold.replace("\t", "\t\t")],
		["func _noise(x: float, y: float, scale: float, salt: int) -> float:", "func _noise(x: float, y: float, scale: float, salt: int) -> float:" + _wrap(1)],
		["var fy := float(y) / scale", "var fy := fposmod(float(y), %d.0) / scale" % MOVED], ["var fx := float(x) / scale", "var fx := fposmod(float(x), %d.0) / scale" % MOVED],
		["const CELL := 40 ", "const CELL := 48 "],         # (squares MOVED is a whole number of: their order counts)
		["a.bezier_interpolate(c1, c2, b, t)", "a + Vector2.ZERO.bezier_interpolate(c1 - a, c2 - a, b - a, t)"]])       # (the same curve, rounded alike)
	_change(to, H + "snow.gd", [
		["func _h(x: int, y: int, s: int) -> float:", "func _h(x: int, y: int, s: int) -> float:" + fold],
		["func _noise(x: float, y: float, period: float, salt: int) -> float:", "func _noise(x: float, y: float, period: float, salt: int) -> float:" + _wrap(1)]])
	_change(to, H + "granite.gd", [["t.y * 768 + t.x, 7)", "(t.y & 63) * 768 + (t.x & 63), 7)"],
		["const POCKET_EACH := 44\n", "const POCKET_EACH := 48\n"], ["var id := cy * 1000 + cx", "var id := (cy & 63) * 1000 + (cx & 63)"]])
	_change(to, H + "land_painter.gd", [
		["static func hsh(x: int, y: int, salt: int) -> int:", "static func hsh(x: int, y: int, salt: int) -> int:" + fold],
		["static func _mix(x: int, y: int, s: int) -> int:", "static func _mix(x: int, y: int, s: int) -> int:" + fold],
		["static func _field(x: int, y: int, period: int, salt: int) -> float:", "static func _field(x: int, y: int, period: int, salt: int) -> float:\n\tx = posmod(x, %d)\n\ty = posmod(y, %d)" % [MOVED, MOVED]]])
	_change(to, H + "land_grow.gd", [
		["static func _h(x: int, y: int, s: int) -> int:", "static func _h(x: int, y: int, s: int) -> int:" + fold],
		["static func _smooth(x: float, y: float, period: float, salt: int) -> float:", "static func _smooth(x: float, y: float, period: float, salt: int) -> float:" + _wrap(16)],
		["static func _noise(period: float, salt: int, ox: int, oy: int) -> LNoise:", "static func _noise(period: float, salt: int, ox: int, oy: int) -> LNoise:\n\tox = posmod(ox, %d)\n\toy = posmod(oy, %d)" % [MOVED * 40, MOVED * 40]],
		["func at(x: float, y: float) -> float:", "func at(x: float, y: float) -> float:" + _wrap(40).replace("\t", "\t\t")]])
	_change(to, H + "painted_land.gd", [["static func _h(a: int, b: int, c: int) -> int:", "static func _h(a: int, b: int, c: int) -> int:" + _ab()]])
	_change(to, H + "build_pieces.gd", [["static func hash3(a: int, b: int, c: int) -> int:", "static func hash3(a: int, b: int, c: int) -> int:" + _ab()]])
	var whole := "\n\twx = posmod(wx, %d)\n\twy = posmod(wy, %d)" % [MOVED * 40, MOVED * 40]
	_change(to, H + "build_front.gd", [["static func _chip(wx: int, wy: int) -> int:", "static func _chip(wx: int, wy: int) -> int:" + whole],
		["static func _sway(wx: int, wy: int, down: bool) -> float:", "static func _sway(wx: int, wy: int, down: bool) -> float:" + whole]])
	_change(to, H + "foes.gd", [["static func _mix(at: Vector2i, salt: int) -> int:", "static func _mix(at: Vector2i, salt: int) -> int:\n\tat = Vector2i(at.x & %d, at.y & %d)" % [FOLD, FOLD]]])
	_change(to, "scripts/foes/foe.gd", [["_own = absi(int(round(position.x)) * 7 + int(round(position.y)) * 13)", "_own = (int(round(position.x)) & 1023) * 7 + (int(round(position.y)) & 1023) * 13"]])
	_change(to, H + "land_helper.gd", [["static var ON := true", "static var ON := false"]])       # (its C has the same dice, and cannot be told to repeat)
	_change(to, H + "veins.gd", [["vmix(seed_value, kind, first.x, first.y)", "vmix(seed_value, kind, first.x & 63, first.y & 63)"]])
	_change(to, H + "den_things.gd", [["var at := Vector2(t) / 2.6", "var at := Vector2(posmod(t.x, %d), posmod(t.y, %d)) / 2.6" % [MOVED, MOVED]]])
	_change(to, H + "fault_plan.gd", [["posmod(t.x * 7349 + t.y * 9151, 97)", "posmod((t.x & 63) * 7349 + (t.y & 63) * 9151, 97)"],
		["* 3.0 + at.x)", "* 3.0 + fposmod(at.x, 64.0))"], ["* 5.0 + at.y)", "* 5.0 + fposmod(at.y, 64.0))"]])
	_change(to, H + "cracks.gd", [["\"a grotto\", s.plan[\"tile\"]]", "\"a grotto\", (s.plan[\"tile\"] as Vector2i) & 63]".replace("(s.plan[\"tile\"] as Vector2i) & 63", "Vector2i(s.plan[\"tile\"].x & 63, s.plan[\"tile\"].y & 63)")]])
	_change(to, H + "critters.gd", [["int(t[\"x\"]), int(t[\"y\"]), \"crow\"", "int(t[\"x\"]) & 63, int(t[\"y\"]) & 63, \"crow\""]])
	_change(to, H + "errands.gd", [["\"tongs\", t]", "\"tongs\", Vector2i(t.x & 63, t.y & 63)]"]])


func _wrap(unit: int) -> String:
	return "\n\tx = fposmod(x, %d.0)\n\ty = fposmod(y, %d.0)" % [MOVED * unit, MOVED * unit]


func _ab() -> String:
	return "\n\ta &= %d\n\tb &= %d" % [FOLD, FOLD]


func _copy_scripts(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d in DirAccess.get_directories_at(from):
		_copy_scripts(from.path_join(d), to.path_join(d))


func _change(top: String, file: String, pairs: Array) -> void:
	var s := FileAccess.get_file_as_string(top.path_join(file))
	for p in pairs:
		_check(s.contains(p[0]), "%s no longer holds \"%s\": bring this check's list up to it" % [file, p[0]])
		s = s.replace(p[0], p[1])
	var f := FileAccess.open(top.path_join(file), FileAccess.WRITE)
	f.store_string(s)
	f.close()


# --- Held against each other -----------------------------------------------------------------------

func _hold(top: String, s: String) -> void:
	var got: Array = []
	for side in ["above", "below"]:
		var to := top.path_join("%s_%s" % [side, s])
		var log_ := FileAccess.get_file_as_string(to + ".txt")
		_check(not log_.contains("SCRIPT ERROR"), "world %s, %s: an error: %s" % [s, side, log_.substr(maxi(log_.find("SCRIPT ERROR"), 0), 300)])
		var f := FileAccess.open(to + ".bin", FileAccess.READ)
		_check(f != null, "world %s, %s: wrote nothing (%s)" % [s, side, log_.right(300)])
		if f == null:
			return
		got.append(f.get_var())
	for k: String in got[0]:
		for part in got[0][k]:
			told = 0
			slack = 8.0 if part is String and part == "enemies" else 0.02      # (a fight is some thousand steps, each rounded in its place)
			var n := _differ("", got[0][k][part], got[1][k].get(part)) if k != "painted" else _differ("", got[0][k][part], got[1][k].get(part - Vector2i.ONE * (MOVED / 16)))
			_check(n == 0, "world %s: %s, %s: %d numbers differ (above against below)" % [s, k, part, n])
	print("world %s: %d parts held against each other, %d chunks painted" % [s, got[0].size(), got[0]["painted"].size()])


## How many numbers differ, and are not the same place MOVED tiles apart (in tiles, map pixels, picture pixels, world units, chunks).
func _differ(where: String, a, b) -> int:
	if typeof(a) != typeof(b):
		return _tell(where, a, b)
	if a is Dictionary or a is Array:
		if a.size() != b.size():
			return _tell(where + " size", a.size(), b.size())
		var n := 0
		if a is Array:
			for i in a.size():
				n += _differ(where + "[%d]" % i, a[i], b[i])
			return n
		var ka: Array = a.keys()
		var kb: Array = b.keys()
		for i in ka.size():
			var d := _differ(where + " key", ka[i], kb[i])
			n += d
			if d == 0:
				n += _differ(where + "." + str(ka[i]), a[ka[i]], b[kb[i]])
		return n
	match typeof(a):
		TYPE_INT, TYPE_FLOAT:
			return 0 if _moved(a - b) else _tell(where, a, b)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return 0 if a == b or _moved(a.x - b.x) and _moved(a.y - b.y) and absf(a.x - b.x - a.y + b.y) < slack * 5.0 else _tell(where, a, b)
		TYPE_RECT2, TYPE_RECT2I:
			return _differ(where, a.position, b.position) + _differ(where, a.size, b.size)
		TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			return 0 if a == b else _differ(where, Array(a), Array(b))
	return 0 if a == b else _tell(where, a, b)


func _moved(d: float) -> bool:
	if absf(d) < slack or is_nan(d):
		return true
	for unit in [1.0, 16.0, 32.0, 40.0, 1.0 / 16.0, 1025.0 / 16.0]:       # (the last two: chunks, and their numbers)
		if absf(d - MOVED * unit) < slack:
			return true
	return false


func _tell(where: String, a, b) -> int:
	told += 1
	if told <= 4:
		print("   %s: %s against %s" % [where.left(120), str(a).left(80), str(b).left(80)])
	return 1
