extends SceneTree

## THE CODE'S SHAPE: new code may not be harder to read than the limits below. A PROPOSAL from the code review of
## 26 December (not yet in run.sh: that waits for Darren's yes).
##
## Every function in scripts/ is measured: its length (lines that are not blank) and how deep its blocks go (tabs in
## from its own `func` line). A function that is over a limit today is written down in
## tests/code_shape_baseline.json with what it measured then; it may stay as it is or get better, never worse.
## Any other function must keep within the limits. So the check fails only on code written or grown from now on.
##
##   godot --headless --path . -s tests/code_shape.gd                 the check
##   godot --headless --path . -s tests/code_shape.gd -- baseline     write the baseline afresh (after a tidy-up that
##                                                                    made functions shorter, so they are held to it)

const LONGEST := 80        # lines in one function
const DEEPEST := 5         # blocks inside one another (the function's own body is 1)
const BASELINE := "res://tests/code_shape_baseline.json"
## Lists of data rather than steps: they grow by a line whenever a thing is added, and are read a row at a time.
const TABLES := ["scripts/lab.gd::_build_rows"]

var _func := RegEx.create_from_string("^(\\t*)(static\\s+)?func\\s+([A-Za-z_]\\w*)")


func _initialize() -> void:
	var measured := {}
	for path in _scripts("res://scripts"):
		_measure(path, measured)
	if OS.get_cmdline_user_args().has("baseline"):
		var over := {}
		for key in measured:
			var m: Array = measured[key]
			if m[0] > LONGEST or m[1] > DEEPEST:
				over[key] = m
		var keys := over.keys()
		keys.sort()
		var sorted := {}
		for k in keys:
			sorted[k] = over[k]
		var f := FileAccess.open(BASELINE, FileAccess.WRITE)
		f.store_string(JSON.stringify(sorted, "\t") + "\n")
		print("baseline written: %d functions over the limits, of %d" % [over.size(), measured.size()])
		quit(0)
		return
	var was := {}
	if FileAccess.file_exists(BASELINE):
		was = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	var failed := 0
	for key in measured:
		if key in TABLES:
			continue
		var m: Array = measured[key]
		var most_long := LONGEST
		var most_deep := DEEPEST
		if was.has(key):
			most_long = maxi(LONGEST, int(was[key][0]))
			most_deep = maxi(DEEPEST, int(was[key][1]))
		if m[0] > most_long:
			failed += 1
			print("FAIL  %s is %d lines long (at most %d)%s" % [key, m[0], most_long, _how(was.has(key))])
		if m[1] > most_deep:
			failed += 1
			print("FAIL  %s goes %d blocks deep (at most %d)%s" % [key, m[1], most_deep, _how(was.has(key))])
	var better := 0
	for key in was:
		if not measured.has(key) or (measured[key][0] <= LONGEST and measured[key][1] <= DEEPEST):
			better += 1
	print("%d functions measured, %d over the limits from before" % [measured.size(), was.size()])
	if better > 0:
		print("%d of those are now within the limits or gone: write the baseline afresh to hold them there" % better)
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func _how(old: bool) -> String:
	return ": it may not grow past what it was" if old else ": split it into smaller functions"


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_scripts(dir.path_join(sub)))
	return out


## Each function of one script: "<script>::<name>" (inner classes' functions too; a second of the same name gets #2)
## to [length, depth].
func _measure(path: String, into: Dictionary) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var rel := path.trim_prefix("res://")
	var i := 0
	while i < lines.size():
		var m := _func.search(lines[i])
		if m == null:
			i += 1
			continue
		var base := m.get_string(1).length()
		var key := "%s::%s" % [rel, m.get_string(3)]
		var n := 2
		while into.has(key):
			key = "%s::%s#%d" % [rel, m.get_string(3), n]
			n += 1
		var length := 0
		var depth := 0
		var j := i + 1
		while j < lines.size():
			var l: String = lines[j]
			var bare := l.strip_edges()
			if bare != "" and not bare.begins_with("#"):
				var tabs := l.length() - l.lstrip("\t").length()
				if tabs <= base:
					break
				length += 1
				depth = maxi(depth, tabs - base)
			j += 1
		into[key] = [length, depth]
		i = j
