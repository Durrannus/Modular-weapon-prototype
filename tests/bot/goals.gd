extends RefCounted
## BATCH 11, GOAL TIMINGS (Darren, 17 December 2026: "add all that"; 18 December: "build them all").
##
## A new character plays the Highlands' goals in order, the way a player would, and every goal is timed in play time:
##   1. Free Pip: walk to the Slinger Roost, beat the goblins there, break his cage.
##   2. Meet Pip at the cave mouth: walk home, wait for him, talk to him.
##   3. The Rusted Warhorn's three pieces: walk to each of the three elites that carry one, beat its group, pick it up.
##   4. Light the Watch: mine 10 copper ore, make 5 copper bars at the smelter, walk to the Watchpost, mend the waystone.
##   5. Walk to the Scrapyard's gate (the rooms, levers and Rattlecrown are the boss simulator's).
## Walking is real walking on the pretend controller along the way round the rock; anything that attacks on the way is
## fought (play.gd `_brawl`); falling is real too: the player wakes at the cave mouth and walks back out, and the clock
## keeps running. Each goal's time is split into walking, fighting and the rest.
## The bot fights with the starting maul (the hammer did best in the boss simulator) and gets no help in a fight. It
## does not yet work the forge's and smelter's screens: the five bars are made by the smelter's own code once the bot
## stands at it with the ore (its time is the walk there), and nothing else is crafted on the way (no better weapon,
## no armour). A goal not done within GOAL_LIMIT is given up and the next one tried.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- goals seed=424242 out=..
##   tests/bot/goals.sh [--seeds "424242 7"]

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

const GOAL_LIMIT := 1200.0       # seconds of play a goal may take
const LOOK_EVERY := 12           # ticks between looks round for anything attacking
const THREAT := 230.0            # an alert enemy this near is fought before walking on
const WEAPON := "hammer"

var b
var goals: Array = []            # [{name, seconds, walking, fighting, falls, fights, done, notes}]
var cur := {}
var _limit_at := 0.0


func _init(bot) -> void:
	b = bot


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false          # (a rockslide or the ember fall would make two runs differ; the night stays)
	b._player().knocked_out.connect(func(_p): b.falls += 1)
	b._begin("The maul in hand", "Goals")
	await b._clear_cards()
	await b._close_screens()
	var armed: bool = await b._arm(WEAPON)
	b._end()
	if not armed:
		return
	await _goal("Free Pip", _free_pip)
	await _goal("Meet Pip at the cave mouth", _meet_pip)
	await _goal("The Warhorn's three pieces", _horn)
	await _goal("Light the Watch (mend the waystone)", _watch)
	await _goal("Walk to the Scrapyard's gate", _gate)


func _goal(name: String, what: Callable) -> void:
	b._begin("Goal: " + name, "Goals")
	cur = {"name": name, "seconds": 0.0, "walking": 0.0, "fighting": 0.0, "falls": 0, "fights": 0, "done": false, "helped": 0, "parts": []}
	var t0: float = b.game_seconds
	var f0: int = b.falls
	_limit_at = t0 + GOAL_LIMIT
	var ok: bool = await what.call()
	cur["seconds"] = b.game_seconds - t0
	cur["falls"] = b.falls - f0
	cur["done"] = ok
	b._note("%s in %.0f s of play (%.1f min): walking %.0f s, fighting %.0f s (%d fights), the rest %.0f s; fell %d time(s)%s" % [
		"done" if ok else "NOT DONE", cur["seconds"], cur["seconds"] / 60.0, cur["walking"], cur["fighting"], cur["fights"],
		cur["seconds"] - cur["walking"] - cur["fighting"], cur["falls"], "; the bot was put past a stuck spot %d time(s)" % cur["helped"] if cur["helped"] else ""])
	if not ok:
		b._fail("the goal \"%s\" was not done in %.0f min of play" % [name, GOAL_LIMIT / 60.0])
	goals.append(cur)
	b._end()


func _late() -> bool:
	return b.game_seconds > _limit_at


# --- Getting about ----------------------------------------------------------------------------

## Walks to `to` round the rock, fighting whatever attacks on the way. Falling wakes the player at the cave mouth:
## it walks out again. False if it could not get there in the goal's time.
func _travel(to: Vector2, near := 24.0) -> bool:
	var g = b._game()
	var p = b._player()
	var stuck_t := 0.0
	var best := INF
	var tick := 0
	var way := PackedVector2Array()
	var t0: float = b.game_seconds
	var stucks := 0
	while not _late():
		if p.global_position.distance_to(to) <= near:
			break
		await b.physics_frame
		tick += 1
		cur["walking"] += 1.0 / 60.0
		if not b._open_screens().is_empty():
			b.pad.walk(Vector2.ZERO)
			await b._close_screens()
			continue
		if g.ui.busy():
			b.pad.walk(Vector2.ZERO)
			await b._clear_cards()
			continue
		if p.is_down:
			b.pad.walk(Vector2.ZERO)
			way = PackedVector2Array()
			continue
		if tick % LOOK_EVERY == 0 and _threats().size() > 0:
			b.pad.walk(Vector2.ZERO)
			await _fight_off()
			way = PackedVector2Array()
			best = INF
			continue
		if way.is_empty() or tick % 120 == 0:
			way = g.foes.nav.path(p.global_position, to)
			if way.is_empty():
				b._note("no way round the rock to %s" % Nav.tile_of(to))
				return false
			way.append(to)
		while way.size() > 1 and p.global_position.distance_to(way[0]) < 14.0:
			way.remove_at(0)
		var d: Vector2 = way[0] - p.global_position
		b.pad.walk(d.normalized())
		var left: float = p.global_position.distance_to(to)
		if left < best - 4.0:
			best = left
			stuck_t = 0.0
		else:
			stuck_t += 1.0 / 60.0
		if stuck_t > 8.0:
			stucks += 1
			stuck_t = 0.0
			best = INF
			# A player would back off and go round: the bot is put a few steps on along its way, and that is counted.
			var k := mini(3, way.size() - 1)
			b.dbg.teleport(0, way[k])
			b._skip = 3
			cur["helped"] += 1
			b.stuck_events.append({"step": b.cur.get("name", ""), "at": p.global_position, "tile": Nav.tile_of(p.global_position), "going_to": str(Nav.tile_of(to)), "for_s": 8.0})
			way = PackedVector2Array()
	b.pad.walk(Vector2.ZERO)
	return p.global_position.distance_to(to) <= near


## Alert enemies near the player, living.
func _threats() -> Array:
	var p = b._player()
	var out: Array = []
	for e in b._game().foes.all():
		if not is_instance_valid(e) or e.dead:
			continue
		var pk = e.get("pack")
		if pk == null or not pk.alert or (pk.neutral and e.get("timid") == true):
			continue
		if e.global_position.distance_to(p.global_position) < THREAT:
			out.append(e)
	return out


## Fights what is attacking until none is near (or the player falls).
func _fight_off(limit := 120.0) -> void:
	var p = b._player()
	var t0: float = b.game_seconds
	cur["fights"] += 1
	var near := func() -> Array:
		var out: Array = []
		for e in b._game().foes.all():
			if is_instance_valid(e) and not e.dead and e.get("pack") != null and e.pack.alert and e.global_position.distance_to(p.global_position) < THREAT * 1.6:
				out.append(e)
		return out
	await b._brawl(WEAPON, near, minf(limit, maxf(_limit_at - b.game_seconds, 5.0)), false)
	cur["fighting"] += b.game_seconds - t0
	b.pad.let_go()


## Beats a group of the land's (by its plan index): walks to it, fights it until its members are all down.
func _beat_group(i: int, which := "") -> bool:
	var g = b._game()
	var home: Vector2 = (g.foes.plan[i]["home"] as Vector2) * 32.0
	while not _late():
		if not await _travel(home, 160.0):
			return false
		if not await b._until(func(): return g.foes.packs.has(i), 6.0):
			b._note("the %s's group never came onto the land" % which)
			return false
		var pack = g.foes.packs[i]
		pack.wake()
		var t0: float = b.game_seconds
		cur["fights"] += 1
		var falls0: int = b.falls
		await b._brawl(WEAPON, func(): return pack.living(), minf(240.0, maxf(_limit_at - b.game_seconds, 5.0)), false)
		cur["fighting"] += b.game_seconds - t0
		b.pad.let_go()
		if pack.living().is_empty() or (g.foes.fallen.get(i, {}) as Dictionary).size() >= (g.foes.plan[i]["members"] as Array).size():
			return true
		if b.falls > falls0:
			b._note("fell to the %s's group: back from the cave mouth" % which)
			await b.pad.frames(120)
	return false


## Presses A by `at` until `done` holds (at most `tries` presses).
func _use_at(at: Vector2, done: Callable, tries := 8) -> bool:
	var p = b._player()
	for k in tries:
		if done.call():
			return true
		if p.global_position.distance_to(at) > 40.0:
			await _travel(at, 30.0)
		b.pad.aim((at - p.global_position).normalized())
		await b.pad.press(JOY_BUTTON_A, 4, 20)
		await b._clear_cards()
		if not b._open_screens().is_empty():
			await b._close_screens()
	return done.call()


# --- The goals -------------------------------------------------------------------------------

func _free_pip() -> bool:
	var g = b._game()
	var folk = g.folk
	if folk.pip > 0:
		b._note("Pip is not caged in this world (pip %d)" % folk.pip)
		return true
	var roost: Dictionary = folk.plan.get("roost", {})
	var gi := int(roost.get("group", -1))
	var cage: Vector2 = folk.cage_middle()
	b._note("the cage is %.0f tiles from the cave mouth; the roost's group is %s" % [cage.distance_to(b._player().spawn_point) / 32.0, str(g.foes.plan[gi]["members"].map(func(m): return str(m[0]) + ("*" if m[1] else ""))) if gi >= 0 else "none"])
	if gi >= 0:
		var t0: float = b.game_seconds
		if not await _beat_group(gi, "roost"):
			return false
		cur["parts"].append(["the roost cleared", b.game_seconds - t0])
	if not folk.roost_clear():
		b._note("the roost is not clear yet: fighting whoever is left")
		await _fight_off()
	var stand: Vector2 = cage + Vector2(0, 36)
	var ok := await _use_at(stand, func(): return folk.pip >= 1, 10)
	if not ok:
		b._note("pressed A at the cage and it did not break (cage blows %d, roost clear: %s)" % [folk.cage_hits, folk.roost_clear()])
	return ok


func _meet_pip() -> bool:
	var g = b._game()
	var folk = g.folk
	var home: Vector2 = b._player().spawn_point
	if not await _travel(home, 60.0):
		return false
	var t0: float = b.game_seconds
	if not await b._until(func(): return folk.pip >= 2, 120.0):
		b._note("Pip did not come to the cave mouth within 2 min (pip %d)" % folk.pip)
		return false
	cur["parts"].append(["waiting for Pip", b.game_seconds - t0])
	return await _use_at(folk.pip_at() + Vector2(0, 30), func(): return folk.pip >= 3, 8)


func _horn() -> bool:
	var g = b._game()
	var folk = g.folk
	var horn: Array = []
	for i in g.foes.plan.size():
		if bool(g.foes.plan[i].get("horn", false)):
			horn.append(i)
	var from: Vector2 = b._player().global_position
	horn.sort_custom(func(a, c): return ((g.foes.plan[a]["home"] as Vector2) * 32.0).distance_to(from) < ((g.foes.plan[c]["home"] as Vector2) * 32.0).distance_to(from))
	b._note("the three elites with a piece: %s" % ", ".join(horn.map(func(i): return "%s %.0f tiles out" % [str(g.foes.plan[i]["members"][0][0]), (g.foes.plan[i]["home"] as Vector2).distance_to(b._player().spawn_point / 32.0)])))
	for i in horn:
		if _late():
			return false
		var t0: float = b.game_seconds
		var had: int = folk.pieces()
		if not await _beat_group(i, "elite"):
			return false
		# The piece lies where the elite fell: walk to it and take it (A), as any ground loot.
		var piece = null
		for d in g.loot.drops.lying:
			if str(d["item"]) in g.loot.KEPT:
				piece = d
		if piece == null:
			b._note("no piece lay on the ground after the elite fell")
			continue
		await _use_at(piece["at"], func(): return folk.pieces() > had, 8)
		cur["parts"].append(["piece %d" % (had + 1), b.game_seconds - t0])
		b._note("piece %d of 3 in %.0f s" % [folk.pieces(), b.game_seconds - t0])
	return folk.pieces() >= 3


func _watch() -> bool:
	var g = b._game()
	var folk = g.folk
	if not folk.has_stone():
		b._note("this world has no waystone")
		return true
	var bag = g.tools.bag_of(0)
	var need_ore := int(folk.REPAIR_COPPER) * 2
	var t0: float = b.game_seconds
	# Copper ore: the nearest copper faces, one piece at a time.
	var tries := 0
	while bag.count("copper_ore") < need_ore and not _late() and tries < 40:
		tries += 1
		var face: Array = _copper_face()
		if face.is_empty():
			b._note("no copper face to walk to")
			return false
		if not await _travel(Nav.middle_of(face[1]), 10.0):
			return false
		if not await b._take("pickaxe"):
			return false
		var tile: Vector2i = face[0]
		await b._work_at(Nav.middle_of(tile), func(): return g.map.kind(tile.x, tile.y) != LandMap.COPPER, 20.0)
		await b.pad.press(JOY_BUTTON_DPAD_UP)       # (the weapon back in hand for the way)
	cur["parts"].append(["%d copper ore mined" % bag.count("copper_ore"), b.game_seconds - t0])
	if bag.count("copper_ore") < need_ore:
		return false
	# The smelter by the cave mouth.
	var t1: float = b.game_seconds
	var smelter := _station("smelter")
	if smelter == Vector2.INF or not await _travel(smelter + Vector2(0, 40), 40.0):
		return false
	for k in int(folk.REPAIR_COPPER):
		var why: String = g.stations.make(0, "copper_bar")
		if why != "":
			b._note("the smelter would not make a copper bar: %s" % why)
			break
	cur["parts"].append(["%d copper bars made" % bag.count("copper_bar"), b.game_seconds - t1])
	# The waystone.
	var t2: float = b.game_seconds
	var st: Vector2i = folk.plan["stone"]["tile"]
	var at := Vector2(st.x * 32 + 16, st.y * 32 + 16)
	var ok := await _use_at(at + Vector2(0, 30), func(): return folk.lit(str(folk.plan["stone"]["id"])), 8)
	cur["parts"].append(["to the Watchpost and mended", b.game_seconds - t2])
	return ok


func _copper_face() -> Array:
	var g = b._game()
	var from: Vector2 = b._player().global_position
	var c := Nav.tile_of(from)
	for r in range(1, 240):
		var hits: Array = []
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if g.map.kind(t.x, t.y) != LandMap.COPPER:
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					if g.foes.nav.is_free(t + d) and g.foes.nav.steps(from, Nav.middle_of(t + d)) >= 0:
						hits.append([t, t + d])
						break
		if not hits.is_empty():
			return hits[0]
	return []


## Where a station stands (world units), from the land's stamp (stations.gd: its foot in map pixels).
func _station(kind: String) -> Vector2:
	for s in b._game().station_spots:
		if str(s.get("kind", "")) == kind:
			return (s["foot"] as Vector2) * 2.0
	return Vector2.INF


func _gate() -> bool:
	var g = b._game()
	if not g.map.sites.has("scrapyard"):
		return false
	var gate: Vector2i = g.map.sites["scrapyard"]["gate"]
	var at := Vector2(gate.x * 32 + 16, (gate.y + 2) * 32 + 16)
	var there: bool = await _travel(at, 80.0)
	_at_gate(g)
	return there


## What the squad would be at his gate: the Memory carried and lying where it fell, poured at the forge (168's check:
## "about level 5"); and what the bag holds of each metal (this bot makes nothing but the five copper bars).
func _at_gate(g) -> void:
	var lv = g.get("levels")
	if lv == null:
		return
	var carried: int = lv.carried(0)
	var lying := 0
	for mk in lv.markers:
		lying += int(mk.get("memory", 0))
	var was: int = lv.level
	g.loot.purses[0].memory = carried + lying
	lv.pour(0)
	var bag := {}
	for k in ["tin_ore", "copper_ore", "tin_bar", "copper_bar", "bronze_bar"]:
		bag[k] = g.tools.bag_of(0).count(k)
	var line := "GATE: level %d before, %d with all its Memory poured (carried %d, lying %d); falls %d; bag %s; the maul's metal %s" % [was, lv.level, carried, lying, b.falls, str(bag), str(g.weapon_stats(0).get("metal", "?")) if g.has_method("weapon_stats") else "?"]
	print(line)
	cur["parts"].append(line)


func report() -> Dictionary:
	return {"goals": goals, "weapon": WEAPON}
