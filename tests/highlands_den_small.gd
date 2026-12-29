extends "res://tests/highlands_den_hunt.gd"
## The Hound Den's maze and the hunt in it on the smaller land every new world gets (version 168): what
## highlands_den_maze.gd and highlands_den_hunt.gd ask of the first form, asked of this one where the land makes a difference.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_den_small.gd [-- only=small|one|fight|many]
## "many" is 240 lands, some twelve minutes, and only run when asked for (tests/run.sh highlands_den_small:only=many): after a change to the land or the maze.


func _parts() -> Array:
	if only == "many":
		return [["many", _many]]
	return [["small", _small], ["lake", _lake], ["one", _one], ["fight", _fight]]


func _what() -> String:
	return "the Hound Den's maze on the smaller land"


func _run() -> void:
	form = WorldGen.NEWEST
	await super()


## The lake (Darren, 29 December: "a lot bigger", "maybe with obstacles that you have to go round").
func _lake() -> void:
	var lakes := 0
	var least := 9999
	var bad: Array = []
	for s in range(1, 25):
		var g = _land(s)
		var plan: Dictionary = g.den_plan
		if not plan["rooms"].has("pool") or plan["rooms"]["pool"].size() < 120:
			g.free()
			continue
		lakes += 1
		least = mini(least, plan["ice"].size())
		var chest: Array = g.chest_plan.filter(func(c): return int(c["id"]) == DenThings.LAKE_CHEST)
		if chest.size() != 1 or plan["holes"].size() < 4 or not plan["ice"].has(plan["things"]["collar"]) or plan["holes"].has(plan["things"]["collar"]):
			bad.append(s)
		elif plan["ice"].has(chest[0]["tile"]) or g.map.kind(chest[0]["tile"].x, chest[0]["tile"].y) != LandMap.FLOOR:
			bad.append(-s)
		g.free()
	_check(lakes >= 23 and least >= 90 and bad.is_empty(), "%d of 24 lands have the lake, at least %d tiles of ice (13 before), with its open water, its islet's chest and the collar %s" % [lakes, least, bad])
	var g = _game(WORLD)
	await _frames(8)
	var p = g.players[0]
	var r = g.den.rooms
	var chest: Dictionary = g.chest_plan.filter(func(c): return int(c["id"]) == DenThings.LAKE_CHEST)[0]
	_check(g.foes.nav.steps(g.den.mouth_foot() + Vector2(0, 60), _middle(chest["tile"] + Vector2i(0, 1))) > 0, "the chest can be walked to")
	_check(r.holes.keys().all(func(t): return not g.foes.nav.is_free(t)), "the hounds go round the open water")
	_stand(p, _middle(r.holes.keys()[0]))
	await _frames(20)
	_check(r.cold.is_in(0), "whoever walks into it is in it")
	_stand(p, _middle(chest["tile"] + Vector2i(0, 1)))
	await _frames(120)
	_check(not r.cold.is_in(0) and p.sunk == 0.0, "and the islet is firm")
	await _end(g)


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
