extends "res://tests/highlands_den_maze.gd"
## The Hound Den's maze and the hunt in it on the smaller land every new world gets (version 168): what
## highlands_den_maze.gd asks of the first form, asked of this one where the land makes a difference.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_den_small.gd [-- only=small|one|fight|many]
## "many" is 240 lands, some twelve minutes, and only run when asked for: after a change to the land or the maze.


func _run() -> void:
	form = WorldGen.NEWEST
	await _frames(2)
	for part in [["small", _small], ["one", _one], ["fight", _fight]]:
		if only in ["", part[0]]:
			await part[1].call()
	if only == "many":
		_many()
	print("%s  the Hound Den's maze on the smaller land: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Its hill is kept for it (WorldGen.DEN_HILL), so the maze is as good as whole everywhere, and she hunts on nearly every land.
func _small() -> void:
	var whole := 0
	var strikes := {0: 0, 1: 0, 2: 0}
	for s in range(1, 25):
		var g = _land(s)
		var rooms: Dictionary = g.den_plan.get("rooms", {})
		whole += int(rooms.size() >= 9 and rooms.has("lair"))
		strikes[Hunt.places(g.den_plan).size()] += 1
		g.free()
	_check(whole >= 23, "on %d of 24 smaller lands the maze has nine places or more, the lair among them" % whole)
	_check(int(strikes[2]) >= 22 and int(strikes[0]) == 0, "she strikes twice on %d of them, once on %d" % [strikes[2], strikes[1]])


## Every new world's Den has its lair and at least one place where she strikes (the Overseer, 26 December).
func _many() -> void:
	var without: Array = []
	for s: int in range(1, 121) + range(100001, 100121):
		var g = _land(s)
		var rooms: Dictionary = g.den_plan.get("rooms", {})
		if not rooms.has("lair") or Hunt.places(g.den_plan).is_empty():
			without.append(s)
		g.free()
	_check(without.is_empty(), "all of 240 new worlds have a lair to find and a hunt (not: %s)" % str(without))
