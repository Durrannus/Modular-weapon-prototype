extends RefCounted
## BATCH 9, CO-OP: TWO BOTS PLAYING TOGETHER (Darren, 17 December 2026: "add all that"; 18 December: "build them all").
##
## Two pretend controllers (devices 0 and 1) play the Highlands on one screen, the way two players would on one
## Steam Deck with a second pad: both join on the title (A each), each picks "New character", one new world, then:
## both walk (and how far apart the game lets them go), player two takes the pickaxe and mines, both fight a goblin
## group together (player one fights as every other run does, player two walks in and strikes), each reads what it
## got, then back to the title, both join and pick their own characters again, the same world, and both bags are
## compared. Script errors, a stuck player, anything that breaks with two are reported as in every run.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- coop seed=424242 out=..
##   tests/bot/coop.sh

const Pad := preload("res://tests/bot/pad.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Title := preload("res://scripts/ui/title.gd")
const Debug := preload("res://tests/bot/debug.gd")

var b                            # the bot (play.gd)
var pad2: Pad
var facts := {}                  # what the page shows: {apart_most, mined, fight, bags_before, bags_after, ...}
var ids: Array = ["", ""]        # each player's character id


func _init(bot) -> void:
	b = bot
	pad2 = Pad.new(bot, 1)


func run() -> void:
	b._begin("Two controllers join on the title, two new characters, one new world", "Co-op")
	await _start(true)
	b._end()
	var g = b._game()
	if g == null:
		return
	b.dbg = Debug.new(g)
	b._player().knocked_out.connect(func(_p): b.falls += 1)

	b._begin("Both players walk; how far apart the game lets them go", "Co-op")
	await _walk_apart()
	b._end()

	if OS.get_environment("COOP_FIGHTS") != "":           # a measurement: several fights together and nothing else
		for k in int(OS.get_environment("COOP_FIGHTS")):
			b._begin("Both fight a group together (%d)" % (k + 1), "Co-op")
			await _fight_together()
			b._end()
		return

	b._begin("Player two takes the pickaxe on the cross and mines rock", "Co-op")
	await _p2_mines()
	b._end()

	b._begin("Both fight a goblin group together", "Co-op")
	await _fight_together()
	b._end()

	b._begin("The forge room with two: one goes down, the other plays on, falls, travels", "Co-op")
	await _forge_two()
	b._end()

	b._begin("Start, Back to title with two playing", "Co-op")
	_remember()
	await b._to_title()
	b._end()

	b._begin("Both join again and pick their own characters, the same world", "Co-op")
	await _start(false)
	b._end()

	if b._game() != null:
		b._begin("Both players' things still there after loading", "Co-op")
		_compare()
		b._end()


## Version 150's forge room with two players (the Overseer's list, 23 December): player one goes down the stairs
## while player two stays on the land; each half of the screen goes on by itself; player two falls on the land, then
## travels (the waystone's own journey), while player one is below; then player one goes down again with player two
## up, and both come up by the stairs.
func _forge_two() -> void:
	var g = b._game()
	if g.get("room") == null or g.room == null or not g.room.wanted():
		b._note("this game has its forge room switched off (version 163 on): the door opens the forge's menu")
		return
	var room = g.room
	var door := {}
	for it in g.interactables:
		if str(it["text"]).begins_with("Go down to the forge"):
			door = it
	if door.is_empty():
		b._fail("no \"Go down to the forge\" by the cave")
		return
	var p1 = g.players[0]
	var p2 = g.players[1]
	b.dbg.teleport(0, door["at"] + Vector2(0, 30))
	b.dbg.teleport(1, door["at"] + Vector2(120, 60))
	b._skip = 3
	await b.pad.frames(30)
	await b._clear_cards()
	# Player one goes down.
	var k := 0
	while not room.holds(0) and k < 60:
		var d: Vector2 = door["at"] - p1.global_position
		b.pad.walk(d.normalized() * 0.6 if d.length() > 20.0 else Vector2.ZERO)
		await b.pad.frames(1)
		k += 1
		if d.length() <= 20.0:
			break
	b.pad.walk(Vector2.ZERO)
	await b.pad.press(JOY_BUTTON_Y, 4, 10)
	await b._until(func(): return room.doubles.has(0), 3.0)
	if not room.doubles.has(0):
		b._fail("player one's Y at the door did not take them down into the forge room")
		return
	if room.holds(1):
		b._fail("player one's Y took player two down too")
	var pane: Rect2 = room.pane()
	b._note("player one is down in the forge room; the room has %s of the screen (%s)" % ["the left half" if pane.position.x == 0.0 and pane.size.x < 600.0 else "NOT the left half", str(pane)])
	facts["forge_pane"] = str(pane)
	# Each walks on their own half.
	var d1 = room.doubles[0]
	var at_d: Vector2 = d1.global_position
	var at2: Vector2 = p2.global_position
	b.pad.walk(Vector2.LEFT)
	pad2.walk(Vector2.LEFT)
	await b.pad.frames(45)
	b.pad.walk(Vector2.ZERO)
	pad2.walk(Vector2.ZERO)
	var m1: float = d1.global_position.distance_to(at_d) if is_instance_valid(d1) else 0.0
	var m2: float = p2.global_position.distance_to(at2)
	b._note("in 0.75 s player one's double walked %.1f tiles in the room, player two %.1f tiles on the land" % [m1 / 32.0, m2 / 32.0])
	if m1 < 12.0:
		b._fail("player one's double did not walk in the forge room on their stick")
	if m2 < 12.0:
		b._fail("player two did not walk on the land while player one was below")
	# Player two falls on the land.
	p2.invuln = 0.0
	p2.take_damage(p2.max_hp * 5.0, p2.global_position + Vector2(10, 0))
	await b.pad.frames(10)
	var fell: bool = p2.is_down or p2.knocked_out_timer > 0.0 or p2.hp >= p2.max_hp * 0.99
	await b._until(func(): return not p2.is_down and p2.knocked_out_timer <= 0.0, 20.0)
	b._note("player two fell on the land while player one was below (%s); player two is %s; player one %s" % [
		"knocked out" if fell else "NOT knocked out by the blow", "up again" if not p2.is_down else "STILL DOWN", "is still below" if room.holds(0) else "was brought up"])
	if p2.is_down:
		b._fail("GAME BUG: player two did not get up after falling while player one was in the forge room")
	at2 = p2.global_position
	pad2.walk(Vector2.RIGHT)
	await b.pad.frames(40)
	pad2.walk(Vector2.ZERO)
	if p2.global_position.distance_to(at2) < 12.0:
		b._fail("GAME BUG: player two cannot walk after falling while player one was in the forge room")
	# Player two travels (the waystone's own journey, to the forge's spot: the walk to a lit stone is skipped).
	if room.holds(0):
		var gone: bool = g.folk.go(g.folk.forge_spot(), 1)
		b._note("(helped: player two set off on the waystone's journey without walking to a lit stone)")
		await b._until(func(): return not g.folk.travelling(), 10.0)
		await b.pad.frames(30)
		b._note("player two travelled (%s) while player one was below: player one %s, at %s" % [
			"set off" if gone else "could NOT set off: %s" % g.folk.cannot_travel(), "is still below" if room.holds(0) else "was brought up with the squad", Nav.tile_of(p1.global_position)])
		facts["forge_travel"] = "below" if room.holds(0) else "up"
		if p1.global_position.distance_to(p2.global_position) > 640.0:
			b._fail("GAME BUG: after player two's journey the two are %.0f tiles apart (more than a screen)" % (p1.global_position.distance_to(p2.global_position) / 32.0))
	# Both up again by the stairs; then both down, and up.
	if not await b._up_from_forge(0):
		return
	if p1.frozen or not p1.visible:
		b._fail("GAME BUG: player one came up but is %s" % ("frozen" if p1.frozen else "not seen"))
	b._note("both on the land again: %.1f tiles apart" % (p1.global_position.distance_to(p2.global_position) / 32.0))


## Title (both join with A), Highlands, each player's own character (new, or the saved one), the world.
func _start(fresh: bool) -> void:
	if not await b._until(func(): return is_instance_valid(b.boot.get("title")), 30.0):
		b._fail("the title screen never came up")
		return
	await b.pad.frames(50)
	var title = b.boot.title
	if not fresh:
		title.joined = []            # (the title remembers who played; both join again as two players would)
	await b.pad.press(JOY_BUTTON_A)
	await pad2.press(JOY_BUTTON_A)
	b._note("joined on the title: %s" % str(title.joined))
	if title.joined.size() != 2:
		b._fail("two controllers pressed A on the title but %d player(s) joined" % title.joined.size())
		return
	var want := -1
	for i in Title.ITEMS.size():
		if Title.ITEMS[i][0] == "highlands":
			want = i
	var tries := 0
	while title.cursor != want and tries < 10:
		await b.pad.press(JOY_BUTTON_DPAD_DOWN)
		tries += 1
	await b.pad.press(JOY_BUTTON_A)
	if not await b._until(func(): return is_instance_valid(b.boot.get("pick")), 10.0):
		b._fail("A on Highlands did not open the character and world screen for two")
		return
	await b.pad.frames(20)
	var pick = b.boot.pick
	b._note("the pick screen has %d player column(s); saved characters %d, worlds %d" % [pick.count, pick.characters.size(), pick.worlds.size()])
	if pick.count != 2:
		b._fail("the pick screen is for %d player(s), not 2" % pick.count)
		return
	for who in 2:
		var pd: Pad = b.pad if who == 0 else pad2
		var row: int = pick.characters.size()
		if not fresh:
			row = -1
			for i in pick.characters.size():
				if str(pick.characters[i].get("id", "")) == ids[who]:
					row = i
			if row < 0:
				b._fail("player %d's character is not on the list" % (who + 1))
				return
		var n := 0
		while int(pick.cursor[who]) != row and n < 20:
			await pd.press(JOY_BUTTON_DPAD_DOWN)
			n += 1
		if int(pick.cursor[who]) != row:
			b._fail("player %d could not reach their row with their own cross" % (who + 1))
			return
		await pd.press(JOY_BUTTON_A)
		# (Version 152: A on New character opens the making screen; its owner's Start makes the character as it is.)
		if fresh and pick.get("maker") != null:
			await pd.frames(10)
			await pd.press(JOY_BUTTON_START)
			await b._until(func(): return pick.get("maker") == null, 3.0)
		if not pick.locked[who]:
			b._fail("player %d's A did not pick their row" % (who + 1))
			return
	if not await b._until(func(): return not is_instance_valid(pick) or pick.step == 1, 5.0):
		b._fail("both picked but the screen did not go on to the worlds")
		return
	var wrow: int = pick.worlds.size() if fresh else 0
	if fresh:
		pick.chosen.connect(func(_c: Array, w: Dictionary): w["seed"] = b.seed_value)
	else:
		for i in pick.worlds.size():
			if str(pick.worlds[i].get("id", "")) == str(facts.get("world", "?")):
				wrow = i
	if not await b._pick_row(func(): return pick.world_cursor, wrow, "the world"):
		return
	await b._arrive()
	var g = b._game()
	if g == null:
		return
	b._note("players in the game: %d" % g.players.size())
	if g.players.size() != 2:
		b._fail("two picked but %d player(s) are in the game" % g.players.size())
		return
	for who in 2:
		if who < g.characters.size():
			ids[who] = str(g.characters[who].get("id", ""))
	# Player two's own cards (a level, Pip) are put away with player two's A.
	var k := 0
	while g.ui.busy() and k < 8:
		await pad2.press(JOY_BUTTON_A, 4, 20)
		k += 1


## Player one stands; player two walks away down the left stick for 6 s. How far apart do they get, and does
## either get stuck at the edge of the screen?
func _walk_apart() -> void:
	var g = b._game()
	var p1 = g.players[0]
	var p2 = g.players[1]
	var a1: Vector2 = p1.global_position
	var a2: Vector2 = p2.global_position
	b.pad.walk(Vector2.RIGHT)
	pad2.walk(Vector2.LEFT)
	await b.pad.frames(60)
	b.pad.walk(Vector2.ZERO)
	pad2.walk(Vector2.ZERO)
	var m1: float = p1.global_position.distance_to(a1)
	var m2: float = p2.global_position.distance_to(a2)
	b._note("in 1 s player one walked %.1f tiles, player two %.1f tiles" % [m1 / 32.0, m2 / 32.0])
	if m1 < 16.0 or m2 < 16.0:
		b._fail("a player did not move on their own left stick (one %.0f, two %.0f world units)" % [m1, m2])
	# Apart: player two keeps walking one way along open ground, player one the other way.
	var most := 0.0
	var dir := Vector2.LEFT
	for t in 360:
		pad2.walk(dir)
		b.pad.walk(-dir)
		await b.pad.frames(1)
		most = maxf(most, p1.global_position.distance_to(p2.global_position))
		if t % 60 == 59:
			dir = dir.rotated(PI / 2.0)
	b.pad.walk(Vector2.ZERO)
	pad2.walk(Vector2.ZERO)
	facts["apart_most"] = most / 32.0
	b._note("walking apart for 6 s (5 tiles a second each, opposite ways), the most they were apart was %.1f tiles (the screen is %.0f tiles across)" % [most / 32.0, 1280.0 / 0.625 / 32.0 / 2.0])
	# Back together.
	b.dbg.teleport(1, p1.global_position + Vector2(48, 0))
	b._skip = 3
	await b.pad.frames(20)


## Player two steps along the bar with its own cross to the pickaxe and holds X at the nearest rock.
func _p2_mines() -> void:
	var g = b._game()
	var p2 = g.players[1]
	var tries := 0
	while g.tools.tool_of(1) != "pickaxe" and tries < 10:
		await pad2.press(JOY_BUTTON_DPAD_RIGHT)
		tries += 1
	if g.tools.tool_of(1) != "pickaxe":
		b._fail("player two could not get the pickaxe with their cross (in hand: '%s')" % g.tools.tool_of(1))
		return
	if g.tools.tool_of(0) == "pickaxe" and tries > 0:
		b._fail("player two's cross also changed player one's hand")
	var face := _face_near(p2.global_position, LandMap.ROCK)
	if face.is_empty():
		b._fail("no rock near for player two")
		return
	b.dbg.teleport(1, Nav.middle_of(face[1]))
	b._skip = 3                  # (the land painted all at once round the new spot: the debug mode's, not the game's)
	await b.pad.frames(10)
	var bag = g.tools.bag_of(1)
	var bag1 = g.tools.bag_of(0)
	var before: int = bag.count("stone")
	var before1: int = bag1.count("stone")
	var tile: Vector2i = face[0]
	pad2.aim((Nav.middle_of(tile) - p2.global_position).normalized())
	await b.pad.frames(4)
	pad2.hold(JOY_BUTTON_X)
	var ok: bool = await b._until(func(): return g.map.kind(tile.x, tile.y) != LandMap.ROCK, 20.0)
	pad2.release(JOY_BUTTON_X)
	pad2.aim(Vector2.ZERO)
	await b.pad.frames(30)
	if not ok:
		b._fail("player two held X at the rock for 20 s and it never broke")
		return
	var got: int = bag.count("stone") - before
	facts["mined"] = {"two": got, "one": bag1.count("stone") - before1}
	b._note("player two broke the rock: stone in player two's bag +%d, in player one's +%d" % [got, bag1.count("stone") - before1])
	if got < 1 and bag1.count("stone") - before1 < 1:
		b._fail("player two's mining gave nobody any stone")
	facts["dug"] = [tile.x, tile.y]
	b.dbg.teleport(1, g.players[0].global_position + Vector2(48, 0))
	b._skip = 3
	await b.pad.frames(10)
	while g.tools.tool_of(1) != "" and not g.tools.weapon_in_hand(1) and tries < 20:
		await pad2.press(JOY_BUTTON_DPAD_UP)
		tries += 1


## The nearest rock of this kind with open ground beside it, from `from`: [tile, stand].
func _face_near(from: Vector2, kind: int) -> Array:
	var g = b._game()
	var c := Nav.tile_of(from)
	for r in range(1, 50):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if g.map.kind(t.x, t.y) != kind or g.map.fixed(t.x, t.y):
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					if g.foes.nav.is_free(t + d) and g.foes.nav.steps(from, Nav.middle_of(t + d)) >= 0:
						return [t, t + d]
	return []


## Both near a goblin group: player one fights as in every run (play.gd `_brawl`), player two walks at the nearest
## enemy and taps X with its weapon, each tick (the brawl's own tick hook).
func _fight_together() -> void:
	var g = b._game()
	var gr: Dictionary = b._pick_group(Array(OS.get_environment("COOP_KINDS").split(",", false)) if OS.get_environment("COOP_KINDS") != "" else ["goblins"])
	if gr.is_empty():
		b._fail("no goblin group to fight")
		return
	var at: Vector2 = b._stand_near(gr["home"], 9)
	if at == Vector2.INF:
		b._fail("no open ground by the goblins")
		return
	b.dbg.heal(0)
	b.dbg.heal(1)
	b.dbg.teleport(0, at)
	b.dbg.teleport(1, at + Vector2(40, 0))
	b._skip = 3
	await b.pad.frames(10)
	if not await b._arm("sword"):
		return
	var p2 = g.players[1]
	if not g.tools.weapon_in_hand(1):
		await pad2.press(JOY_BUTTON_DPAD_UP)
	if not await b._until(func(): return g.foes.packs.has(gr["i"]), 6.0):
		b._fail("the goblins never came onto the land")
		return
	var pack = g.foes.packs[gr["i"]]
	var hp2 := [float(p2.hp), 0.0]
	var tick := [0]
	var aimed := [0, 0]          # (foe-ticks spent after player one, after player two: who the enemies go for)
	var p1 = g.players[0]
	var drive := func() -> bool:
		tick[0] += 1
		for e in pack.living():
			if e.get("target") == p1:
				aimed[0] += 1
			elif e.get("target") == p2:
				aimed[1] += 1
		if float(p2.hp) < float(hp2[0]):
			hp2[1] = float(hp2[1]) + float(hp2[0]) - float(p2.hp)
		hp2[0] = float(p2.hp)
		var living: Array = pack.living()
		if living.is_empty():
			pad2.walk(Vector2.ZERO)
			pad2.release(JOY_BUTTON_X)
			return true
		var near = null
		for e in living:
			if near == null or p2.global_position.distance_to(e.global_position) < p2.global_position.distance_to(near.global_position):
				near = e
		var to: Vector2 = near.global_position - p2.global_position
		pad2.walk(to.normalized() if to.length() > 34.0 else Vector2.ZERO)
		pad2.aim(to.normalized())
		if tick[0] % 8 == 0:
			pad2.hold(JOY_BUTTON_X)
		elif tick[0] % 8 == 3:
			pad2.release(JOY_BUTTON_X)
		return false
	var r: Dictionary = await b._brawl("sword", func(): return pack.living(), 150.0, false, drive)
	pad2.let_go()
	facts["fight"] = {"kind": gr.get("what", ""), "end": r["end"], "seconds": r["seconds"], "kills": r["kills"], "foes": r["foes"], "taken_one": r["taken"], "blows": r.get("blows", {}),
		"taken_two": hp2[1], "two_down": bool(p2.is_down), "aimed_one": aimed[0], "aimed_two": aimed[1]}
	var how := {"won": "won", "fell": "player one fell", "time": "ran out of time", "unreached": "could not reach them"}
	if not facts.has("fights"):
		facts["fights"] = []
	facts["fights"].append(facts["fight"].duplicate())
	b._note("the enemies went after player one %d%% of the time" % roundi(100.0 * aimed[0] / maxf(1.0, aimed[0] + aimed[1])))
	b._note("%s in %.0f s: %d of %d goblins beaten; player one lost %.0f health, player two %.0f%s" % [
		how.get(r["end"], r["end"]), r["seconds"], r["kills"], r["foes"], r["taken"], hp2[1], " (player two went down)" if p2.is_down else ""])
	if r["end"] == "time" or r["end"] == "unreached":
		var left := []
		for e in pack.living():
			left.append("%s%s %d of %d health, %.0f from player one" % ["elite " if e.get("elite") else "", e.get("kind"), int(e.hp), int(e.max_hp), e.global_position.distance_to(b._player().global_position)])
		b._note("still standing: %s" % ", ".join(left))
		b._fail("the two-player fight did not finish (%s)" % r["end"])
	b.dbg.heal(0)
	b.dbg.heal(1)
	await b.pad.frames(30)


func _remember() -> void:
	var g = b._game()
	if g == null:
		return
	facts["world"] = str(g.world_save.get("id", ""))
	facts["bags_before"] = _bags()
	for who in 2:
		if who < g.characters.size():
			ids[who] = str(g.characters[who].get("id", ""))
	b._note("each player's character: %s" % str(ids))


func _bags() -> Array:
	var g = b._game()
	var out: Array = []
	for who in 2:
		var bag = g.tools.bag_of(who)
		var held := {}
		for it in ["stone", "wood", "tin_ore", "copper_ore", "tin_bar", "copper_bar", "healing_potion"]:
			held[it] = bag.count(it)
		out.append(held)
	return out


func _compare() -> void:
	var g = b._game()
	var now := _bags()
	facts["bags_after"] = now
	var before: Array = facts.get("bags_before", [])
	for who in mini(before.size(), now.size()):
		for it in before[who]:
			if int(before[who][it]) != int(now[who][it]):
				b._fail("player %d's %s: %d before saving, %d after loading" % [who + 1, it, before[who][it], now[who][it]])
	b._note("both bags came back: one %s, two %s" % [str(now[0]), str(now[1])])
	var d: Array = facts.get("dug", [])
	if d.size() == 2 and g.map.is_rock(int(d[0]), int(d[1])):
		b._fail("the rock player two mined is rock again after loading")


func report() -> Dictionary:
	return facts
