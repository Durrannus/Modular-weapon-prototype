extends SceneTree
## No red marks on the floor (Darren, 29 December 2026: "all red marks gone"): checks that every attack that had a red
## mark warns by what really happens instead, and that the lab's switch (warn:MARKS) brings the old marks back.
##   godot --headless --path . --fixed-fps 60 -s tests/fight_marks.gd
## Pictures of each warning, new and old: tools/warn_shots.gd (needs a window).

const Warn := preload("res://scripts/fx/warn.gd")
const Hazard := preload("res://scripts/cave/hazard.gd")
const Lab := preload("res://scripts/lab.gd")

var fails := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _source(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


## Every script under scripts/ (the Wyrm's own warnings are the Old Quarry builder's, and it reads the same switch).
func _scripts(dir: String, into: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			into.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), into)


func _run() -> void:
	await process_frame
	_check(Warn.MARKS == 0 and not Warn.marks(), "the red marks are off unless the lab turns them on (Warn.MARKS %d)" % Warn.MARKS)

	# With the marks off the old pictures draw nothing and say they drew, so no caller falls back on its own red.
	var n := Node2D.new()
	_check(Warn.circle(n, 92.0, 0.5) and Warn.lane(n, "thin", true, Vector2.ZERO, Vector2.RIGHT, 100.0, 0.0),
		"Warn.circle and Warn.lane draw nothing and return true while the marks are off")
	n.free()

	# Nothing in the game paints the danger red unless the switch is on: a script that names the red, the old ring's
	# picture or the old pictures asks Warn.marks() first.
	var all: Array = []
	_scripts("res://scripts", all)
	var loose: Array = []
	for path: String in all:
		if path.ends_with("fx/warn.gd") or path.ends_with("highlands/rarity.gd"):
			continue
		var src := _source(path)
		if src.contains("Warn.marks()"):
			continue
		# Or the red is only the stand-in under Warn.circle or Warn.lane, which now never falls back.
		var lines := src.split("\n")
		for i in lines.size():
			var l: String = lines[i]
			if l.contains("Warn.HOT") or l.contains("#e0362c") or l.contains("\"warn_ring\""):
				var above := "\n".join(lines.slice(maxi(i - 3, 0), i))
				if not (above.contains("Warn.circle(") or above.contains("Warn.lane(")):
					loose.append("%s:%d" % [path.get_file(), i + 1])
	_check(loose.is_empty(), "no script draws the danger red without asking Warn.marks() first %s" % str(loose))

	# Each warning that took the place of a mark is there.
	var hz := _source("res://scripts/cave/hazard.gd")
	_check(hz.contains("Warn.shadow(") and hz.contains("Warn.cracks(") and hz.contains("Warn.scuff("),
		"the forge guardian: a growing shadow where the hammer or a rock comes down, cracks for the quake, dust as he digs in to charge")
	_check(_source("res://scripts/enemy.gd").contains("Warn.scuff("), "the horned crab digs in and kicks up dust before its dash")
	_check(_source("res://scripts/cave/burrower.gd").contains("Warn.cracks("), "the burrower cracks the floor the way it will lunge")
	_check(_source("res://scripts/cave/crawler.gd").contains("Warn.puff("), "the cave crawler scrabbles up dust as it rears")
	var rc := _source("res://scripts/foes/rattlecrown.gd") + _source("res://scripts/foes/crown_fx.gd")
	_check(not rc.contains("Warn.") and not rc.contains("#e0362c"), "Rattlecrown has no mark on the floor (as since 9 December)")

	# A hazard still hurts the same with the marks off: a slam on a dummy spot lands at its time.
	var h := Hazard.new()
	h.delay = 0.2
	h.damage = 0.0
	root.add_child(h)
	for i in 20:
		await physics_frame
	_check(not is_instance_valid(h) or h.done, "a hazard still goes off at its time with the marks off")

	# The lab's switch.
	Lab.setup()
	_check(Lab.by_id.has("warn:MARKS") and float(Lab.defaults.get("warn:MARKS", -1.0)) == 0.0 and Lab.SCRIPTS.has("warn"), "the lab has the switch for the old marks (Enemies, \"Warnings before an attack\")")
	Warn.MARKS = 1
	_check(Warn.marks(), "with the switch on, the old marks are drawn")
	Warn.MARKS = 0

	print("")
	print("%d failed" % fails)
	quit(1 if fails > 0 else 0)
