extends SceneTree
## The helpers' rooms (helpers.gd; Pip is the first helper, folk.gd). Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_rooms.gd
##
## Pip asks for his room and his shop is shut; the goal, his words and the list say what is missing; a room the players
## build becomes his the moment its last part stands: he moves in, his shop opens, his bed is his; a part taken away
## shuts the shop, his bed taken sends him back to the cave; the goat-hide rug laid in his room (or given in his shop)
## teaches bronze; all of it is saved, and in a world from before there were rooms his shop is still open.

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Helpers := preload("res://scripts/highlands/helpers.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Voice := preload("res://scripts/voice.gd")
const Save := preload("res://scripts/save.gd")
const TILE := 32.0
const ROOT := "user://test_rooms_saves"
const MOVED := 90                  # frames by which he has faded over (folk.gd MOVE_TIME is 1.2 s)

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	Build.TEST_STATIONS = 0        # (the land by the cave is free of the three test stations)
	await physics_frame
	Painter.load_kit()
	# "only=" runs one part, so that several can run side by side.
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for part in [["words", _words], ["moving", _moving_in], ["rug", _rug], ["saved", _saved]]:
		if only == "" or only == str(part[0]):
			await (part[1] as Callable).call()
	print("%s  the helpers' rooms: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- What the parts are called -------------------------------------------------------------------

func _words() -> void:
	for who in Helpers.HELPERS:
		var info: Dictionary = Helpers.HELPERS[who]
		_check((info["needs"] as Array).has(info["bed"]) and (info["special"] == "" or Pieces.has(str(info["special"]))), "%s's bed is one of the things the room needs, and the special piece can be laid" % who)
		for p in Helpers.parts(who):
			_check(Helpers.WORDS.has(p) and str(Helpers.WORDS[p][0]) != "" and str(Helpers.WORDS[p][1]) != "", "\"%s\" has its words" % p)
		for id in info["needs"]:
			_check(Pieces.has(str(id)), "%s is a piece the players can build" % id)
	_check(Helpers.missing("pip", {}).size() == 7 and Helpers.missing_words("pip", {"done": {"closed": true, "big": true, "door": true, "bedroll": true, "tin_lantern": true}}) == "a table and a chair",
		"what is missing reads as a sentence")
	_check(Folk.ROOM_LINE == Voice.text("pip_room") and Folk.MET_LINES.has(Folk.ROOM_LINE) and str(Folk.MET_VOICES[Folk.MET_LINES.find(Folk.ROOM_LINE)]) == "pip_room",
		"he asks for the room in his approved words, spoken")
	_check(Folk.ROOM_AIM == "The little one you freed needs a place to stay.", "the goal is the Bible's line")


# --- A game ---------------------------------------------------------------------------------------

func _game(characters: Array = [], world := {}):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.characters = characters
	g.world_save = world
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	if g.folk.shop.is_open:
		g.folk.shop.close()
	Voice.stop()
	paused = false
	g.queue_free()
	await _frames(3)


func _put(g, at: Vector2) -> void:
	g.player.global_position = at
	g.player.reset_physics_interpolation()
	g.rig.snap()


func _press(p) -> void:
	await _frames(2)
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await _frames(2)


## Listens to the end (or presses it all away).
func _hear_out(g, p) -> void:
	for i in 60:
		if not g.ui.busy():
			break
		await _press(p)
	await _frames(3)


## The top left tile of w by h open tiles near the cave that anything may be built on, its trees and boulders cleared.
func _site(g, w: int, h: int, not_near := Vector2i(-99, -99)) -> Vector2i:
	var b = g.homes
	var from: Vector2i = g.map.spawn
	for r in range(6, 70):
		for y in range(from.y - r, from.y + r + 1):
			for x in range(from.x - r, from.x + r + 1):
				if maxi(absi(x - from.x), absi(y - from.y)) != r or Vector2(Vector2i(x, y) - not_near).length() < 16.0:
					continue
				var ok := true
				for n in w * h:
					var t := Vector2i(x + n % w, y + n / w)
					if not g.map.walkable(t.x, t.y) or (b._free(t, false) != "" and not b._stands_on(t)) or b._zone(t) != "":
						ok = false
						break
				if not ok:
					continue
				for n in w * h:
					var t := Vector2i(x + n % w, y + n / w)
					for th in g.map.things_in(t.x / LandMap.CHUNK, t.y / LandMap.CHUNK).duplicate():
						if int(th["x"]) / LandMap.TILE_PX == t.x and int(th["y"]) / LandMap.TILE_PX == t.y:
							g.map.remove_thing(th)
							g.foes.nav.things_changed(Vector2(float(th["x"]), float(th["y"])))
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Wooden walls round 6 by 6 tiles inside, the top left wall on `s`, a gap where the door goes.
func _walls(g, s: Vector2i) -> Vector2i:
	for i in 8:
		for t in [s + Vector2i(i, 0), s + Vector2i(i, 7), s + Vector2i(0, i), s + Vector2i(7, i)]:
			if not g.homes.walls.has(Build.key(t)) and t != s + Vector2i(4, 7):
				g.homes.put("wall_wood", t, Vector2i(-1, -1), 0, -1, true)
	return s + Vector2i(4, 7)


func _down(g, tile: Vector2i, what := "thing") -> bool:
	var k := Build.key(tile)
	return g.homes.take_down({"what": what, "k": int(g.homes.taken.get(k, k)) if what == "thing" else k, "tile": tile})


func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


## Everything Pip wants in the room at `s` but what `without` names.
func _furnish(g, s: Vector2i, without: Array = []) -> void:
	for row in [["floor_plank", Vector2i(1, 1)], ["tin_lantern", Vector2i(1, 1)], ["table", Vector2i(3, 2)], ["chair", Vector2i(5, 2)], ["bedroll", Vector2i(6, 1)]]:
		if not without.has(row[0]):
			_check(g.homes.put(str(row[0]), s + (row[1] as Vector2i), Vector2i(-1, -1), 0, -1, true) == "", "(the %s goes in)" % row[0])


# --- He asks, the players build, he moves in ------------------------------------------------------

func _moving_in() -> void:
	var g = _game()
	await _frames(6)
	var folk = g.folk
	var b = g.homes
	var p = g.player
	folk.pip = 2
	folk._show()
	var camp: Vector2 = folk.pip_camp()
	_check(folk.pip_home() == camp and folk.aim() == "Meet Pip at the cave mouth.", "freed, he waits beside the cave mouth")
	_put(g, camp + Vector2(0, 28))
	await _press(p)
	_check(g.ui.talking() and g.ui.lines == Folk.MET_LINES, "met there, he tells of the horn, and asks for a room")
	await _hear_out(g, p)
	_check(folk.pip == 3 and not folk.shop_open() and folk.aim() == Folk.ROOM_AIM and folk.aim_lines().size() <= 3, "then the goal is his room (\"%s\")" % folk.aim())
	_check(str(folk.quests()[0]["id"]) == "room" and str(folk.quests()[0]["text"]).contains("a wooden door"), "(and the quest says what it takes: \"%s\")" % str(folk.quests()[0]["text"]))
	await _frames(20)
	await _press(p)
	_check(g.ui.talking() and g.ui.lines == [Folk.ROOM_NONE, Folk.ROOM_PARTS] and not folk.shop.is_open, "spoken to again, his shop is shut, and he says what the room must have")
	await _hear_out(g, p)
	# The list.
	_check(folk.room_lacks.is_empty() and folk.list_rect().size.y == 0.0, "no list on the screen while nobody builds")
	g.tools.bag_of(0).add("wall_wood", 40)
	g.tools._choose(0, g.tools.put_on(0, "wall_wood", Tools.FIRST_ITEM))
	await _frames(20)
	_check(folk.room_lacks.size() == 7 and folk.room_lacks.all(func(r): return not bool(r[1])), "with a wall in hand the list of its parts is shown, none of them there yet")
	var over: Rect2 = folk.aim_rect()
	var list: Rect2 = folk.list_rect()
	_check(list.position.y >= over.end.y and Rect2(0, 0, 640, 262).encloses(list), "(under the goal, on the screen, clear of the bars: %s)" % str(list))
	# The room.
	var s := _site(g, 9, 10)
	_check(s.x >= 0, "(a place for it near the cave: %s)" % str(s))
	if s.x < 0:
		await _leave(g)
		return
	var door := _walls(g, s)
	_put(g, _middle(s + Vector2i(3, 5)))
	_furnish(g, s, ["table", "chair"])
	await _frames(20)
	_check(folk.room_lacks.filter(func(r): return bool(r[1])).map(func(r): return r[0]) == ["Tin lantern", "Hare-hide bedroll"], "what is there already is ticked while the doorway is still open")
	_check(folk.room_bed < 0 and not folk.shop_open() and not (folk._rooms as Array).any(func(r): return bool(r["ok"])), "no door, no room")
	b.put("door_wood", door, Vector2i(-1, -1), 0, -1, true)
	await _frames(20)
	_check(folk.room_lacks.filter(func(r): return not bool(r[1])).map(func(r): return r[0]) == ["Table", "Chair"], "with a door on, the list wants the table and the chair (%s)" % str(folk.room_lacks))
	_check(folk.room_words() == [Folk.ROOM_LACKS % "a table and a chair"], "and so does he (\"%s\")" % str(folk.room_words()))
	_check(not folk.shop_open() and folk.pip_home() == camp, "he does not move in without them")
	b.put("table", s + Vector2i(3, 2), Vector2i(-1, -1), 0, -1, true)
	b.put("chair", s + Vector2i(5, 2), Vector2i(-1, -1), 0, -1, true)
	await _frames(20)
	_check(folk.room_bed == Build.key(s + Vector2i(6, 1)) and folk.room_ok and folk.shop_open(), "the last chair in, the room is his and his shop is open")
	_check(str(g.loot.said).begins_with("Pip's room is done") and folk._moving > 0.0 and folk.pip_actor.modulate.a < 1.0, "the screen says so, and he fades from the cave mouth (\"%s\")" % str(g.loot.said))
	_check(folk.aim() == "Find the horn's pieces (0 of 3)." and folk.room_lacks.is_empty(), "the goal goes on to the horn's pieces, and the list is put away")
	await _frames(MOVED)
	var stood: Vector2i = folk.room_tile
	_check(stood.x > s.x and stood.x < s.x + 7 and stood.y > s.y and stood.y < s.y + 7 and not b.stands(stood) and folk.pip_actor.modulate.a == 1.0, "then he stands in it, on a free tile (%s)" % str(stood - s))
	_check(folk.pip_actor.position.distance_to(folk.pip_home() - Vector2(0, Folk.SORT_BIAS)) < 0.5 and folk.pip_home() != camp and folk.pip_shape.position.distance_to(folk.pip_home()) < 8.0, "(his picture, and what stops you at his feet)")
	_check(Vector2(stood - (s + Vector2i(3, 2))).length() <= 2.0, "(in front of the table)")
	_check(b.why_not("chair", stood) == "Somebody is there", "nothing is built where he stands")
	# His bed.
	_check(b.sleep(0, folk.room_bed) == "That is Pip's bed", "nobody else sleeps in his bed")
	_put(g, _middle(s + Vector2i(6, 3)))
	await _frames(3)
	_check(b.uses[0].is_empty() or str(b.uses[0]["what"]) != "sleep", "(and the button does not offer it)")
	# His shop.
	_put(g, folk.pip_home() + Vector2(0, 28))
	await _press(p)
	_check(g.ui.talking() and g.ui.lines == [Folk.ROOM_THANKS], "the first time you call on him there he is pleased with it")
	await _hear_out(g, p)
	_check(folk.shop.is_open, "and his shop opens")
	folk.shop.close()
	await _frames(12)
	await _press(p)
	_check(folk.shop.is_open and not g.ui.talking(), "after that speaking to him opens it at once")
	folk.shop.close()
	await _frames(12)
	# A part taken away, and put back.
	_down(g, s + Vector2i(3, 2))
	await _frames(20)
	_check(not folk.shop_open() and folk.room_bed >= 0 and folk.room_tile == stood, "his table taken, the shop is shut and he stays where he is")
	_put(g, folk.pip_home() + Vector2(0, 28))
	await _press(p)
	_check(g.ui.lines == [Folk.ROOM_BROKEN % "a table"] and not folk.shop.is_open, "(he says what is gone: \"%s\")" % str(g.ui.lines))
	await _hear_out(g, p)
	_down(g, s + Vector2i(7, 3), "wall")
	await _frames(20)
	_check(folk.room_words()[0].contains("needs rock or joined walls all round and a table"), "a wall gone too, he wants it shut in (\"%s\")" % folk.room_words()[0])
	b.put("wall_wood", s + Vector2i(7, 3), Vector2i(-1, -1), 0, -1, true)
	b.put("table", s + Vector2i(3, 2), Vector2i(-1, -1), 0, -1, true)
	await _frames(20)
	_check(folk.shop_open() and folk.room_tile == stood and folk._moving == 0.0, "both back, the shop is open again")
	b.use_door(Build.key(door), -1)
	await _frames(20)
	_check(folk.shop_open(), "(an open door is still his door)")
	# His bed taken, and laid again.
	_down(g, s + Vector2i(6, 1))
	await _frames(MOVED + 20)
	_check(folk.room_bed < 0 and folk.pip_home() == camp and not folk.shop_open() and b.lived_in.is_empty() and b.standers.is_empty(), "his bed taken, he is back at the cave mouth, his shop shut")
	b.put("bedroll", s + Vector2i(1, 3), Vector2i(-1, -1), 0, -1, true)
	await _frames(MOVED + 20)
	_check(folk.room_bed == Build.key(s + Vector2i(1, 3)) and folk.shop_open() and folk.pip_home() != camp, "a bed laid there again, he comes back")
	# A player's own room, finished as his is, is not taken while there is one without a bed of theirs.
	var one := {"ok": true, "own": true, "bed": 1, "tiles": {1: true}}
	var two := {"ok": true, "own": false, "bed": 2, "tiles": {2: true}}
	_check(int(Helpers.home([one, two])["bed"]) == 2 and int(Helpers.home([one])["bed"]) == 1 and int(Helpers.home([one, two], 1)["bed"]) == 1, "of two finished rooms he takes the one without a player's bed, and he does not leave the one he has")
	await _leave(g)


# --- The goat-hide rug ----------------------------------------------------------------------------

func _rug() -> void:
	for way in ["laid", "given"]:
		var g = _game()
		await _frames(6)
		var folk = g.folk
		var b = g.homes
		folk.pip = 3
		folk.found["room_asked"] = true
		folk.found["rug_asked"] = true
		folk._show()
		var s := _site(g, 9, 10)
		b.put("door_wood", _walls(g, s), Vector2i(-1, -1), 0, -1, true)
		_furnish(g, s)
		await _frames(MOVED + 10)
		_check(folk.shop_open() and folk.room_tile.x > 0, "(he has his room)")
		_put(g, _middle(s + Vector2i(3, 5)))
		var bag = g.tools.bag_of(0)
		if way == "laid":
			# Laid somewhere else it is only a rug.
			b.put("goat_rug", s + Vector2i(2, 8), Vector2i(-1, -1), 0, -1, true)
			await _frames(10)
			_check(b.taken.has(Build.key(s + Vector2i(3, 8))) and not g.loot.knows(0, "bronze") and not folk.found.has("rug"), "the rug laid outside his room teaches nothing")
			_down(g, s + Vector2i(2, 8))
			bag.add("goat_rug", 1)
			g.tools._choose(0, g.tools.put_on(0, "goat_rug", Tools.FIRST_ITEM))
			b.aim_at[0] = s + Vector2i(3, 6)
			_check(g.tools.use(0) and bag.count("goat_rug") == 0, "it goes on the bar and is laid like any piece")
			await _frames(5)
			_check(g.loot.knows(0, "bronze") and folk.found.has("rug"), "laid in his room, he teaches bronze")
			_check(g.ui.talking() and g.ui.lines == [Folk.RUG_THANKS], "(and says so)")
			await _hear_out(g, g.player)
			_check(not folk.shop.items().has("blueprint_bronze"), "bronze has left his stock")
		else:
			bag.add("goat_rug", 1)
			_check(folk.buy(0, "blueprint_bronze") == "" and g.loot.knows(0, "bronze") and bag.count("goat_rug") == 0, "given to him in his shop, he teaches bronze")
			var rug: Array = b.things.values().filter(func(t): return str(t["id"]) == "goat_rug")
			_check(rug.size() == 1 and b.flat.get_child(0) == rug[0]["node"], "and he lays it on his floor himself, under everything")
			await _frames(20)
			_check(folk.room_ok and folk._moving == 0.0 and not g.ui.talking(), "(the room is as good as before)")
		await _leave(g)


# --- Saved -----------------------------------------------------------------------------------------

func _saved() -> void:
	var old_root := Save.root
	for kind in [Save.CHARACTERS, Save.WORLDS]:
		var dir := DirAccess.open(ROOT + "/" + kind)
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = ROOT
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var g = _game([who], where)
	await _frames(6)
	g.folk.pip = 3
	g.folk.found["room_asked"] = true
	g.folk._show()
	var s := _site(g, 9, 10)
	g.save_now()
	var none := Save.read(Save.WORLDS, str(where["id"]))
	_check(int(none["folk"]["room"]) == -1 and none["folk"]["kept_open"] == false, "a world where he has no room yet is saved so")
	g.homes.put("door_wood", _walls(g, s), Vector2i(-1, -1), 0, -1, true)
	_furnish(g, s)
	await _frames(MOVED + 10)
	var stood: Vector2i = g.folk.room_tile
	_check(stood.x > 0, "(he moved in)")
	var kept := Save.read(Save.WORLDS, str(where["id"]))
	_check(int(kept["folk"]["room"]) == Build.key(s + Vector2i(6, 1)), "his moving in saves the world")
	await _leave(g)
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	g = _game([me], kept.duplicate(true))
	await _frames(4)
	_check(g.folk.room_tile == stood and g.folk._moving == 0.0 and g.folk.pip_actor.modulate.a == 1.0 and g.folk.shop_open(), "opened again he is in his room at once, at the same place, his shop open")
	_check(g.homes.sleep(0, g.folk.room_bed) == "That is Pip's bed", "(his bed still his)")
	await _leave(g)
	# No room yet: still shut.
	g = _game([me], none)
	await _frames(4)
	_check(g.folk.pip == 3 and not g.folk.shop_open() and g.folk.aim() == Folk.ROOM_AIM, "the world without a room opens with his shop still shut")
	await _leave(g)
	# A world from before there were rooms, where his shop was open.
	var old := none.duplicate(true)
	(old["folk"] as Dictionary).erase("room")
	(old["folk"] as Dictionary).erase("kept_open")
	(old["folk"]["found"] as Array).erase("room_asked")
	g = _game([me], old)
	await _frames(4)
	var folk = g.folk
	_check(folk.shop_open() and folk.kept_open and folk.aim() == "Find the horn's pieces (0 of 3)." and folk.pip_home() == folk.pip_camp(), "in a world from before, his shop at the cave mouth stays open, and the goal is the horn's pieces")
	_put(g, folk.pip_home() + Vector2(0, 28))
	await _press(g.player)
	_check(g.ui.lines == [Folk.ROOM_LINE, Folk.ROOM_PARTS], "he asks for a room all the same, once")
	await _hear_out(g, g.player)
	_check(folk.shop.is_open, "and then sells")
	folk.shop.close()
	await _leave(g)
	# A land laid out again, where his room no longer stands.
	var gone := kept.duplicate(true)
	gone["built"] = {"v": 1}
	g = _game([me], gone)
	g.relaid = true
	await _frames(4)
	_check(g.folk.room_bed < 0 and g.folk.kept_open and g.folk.shop_open() and g.folk.pip_home() == g.folk.pip_camp(), "his room lost with a land laid out again, he is at the cave mouth and goes on selling")
	await _leave(g)
	# The same with only a part of it lost: his bed is still there, and so is he.
	var part := kept.duplicate(true)
	(part["built"]["things"] as Array).assign((part["built"]["things"] as Array).filter(func(t): return str(t[0]) != "chair"))
	g = _game([me], part)
	g.relaid = true
	await _frames(4)
	_check(g.folk.kept_open and g.folk.shop_open(), "a part of his room lost that way does not shut his shop either")
	await _leave(g)
	Save.root = old_root
