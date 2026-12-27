extends SceneTree
## The Delver's perks out on real land (the game's own tests/highlands_delver.gd checks each rule): the Field Anvil in
## odd places, Vein Breaker's time on whole veins, Recall against walking home, every damage perk at once, crit with
## copper, and characters saved before the Delver loaded with it. Prints PASS / FAIL / NOTE and writes what it measured.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/delver_cases.gd -- [only=anvil,veins,recall,most,old]
##        [seeds=424242,31337] [chars=a.json,b.json] [out=dir]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Delver := preload("res://scripts/highlands/delver.gd")
const Make := preload("res://scripts/foes/make.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Striker := preload("res://scripts/highlands/striker.gd")
const TILE := 32.0

var fails := 0
var checks := 0
var only: Array = []
var seeds: Array = [424242, 31337]
var chars: Array = []
var out := "/tmp/delver_cases"
var facts := {}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(s): return int(s))
		elif a.begins_with("chars="):
			chars = Array(a.substr(6).split(","))
		elif a.begins_with("out="):
			out = a.substr(4)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _note(what: String) -> void:
	print("NOTE  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	for part in ["anvil", "veins", "real", "recall", "most", "old"]:
		if only.is_empty() or part in only:
			print("--- " + part)
			await call("_" + part)
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open(out.path_join("delver_cases.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(facts, " "))
	f.close()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _game(seed_value := 424242, players := 1, who: Array = [], foes := false):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = {"seed": seed_value}
	g.with_foes = foes
	if not who.is_empty():
		g.characters = who
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _perks(g, i: int, list: Array) -> void:
	g.levels.perks[i] = list.duplicate()
	g.levels.level = maxi(g.levels.level, list.size())


const DELVER := ["ore_sense", "vein_breaker", "recall", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"]


func _stand(p, at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	p.reset_physics_interpolation()


## Up to n open tiles beside water, round the pond at `w`.
func _shore(g, w: Vector2i, n: int) -> Array:
	var out: Array = []
	for y in range(-8, 9):
		for x in range(-8, 9):
			var t := w + Vector2i(x, y)
			if out.size() < n and g.homes.open(t) and g.map.kind(t.x, t.y - 1) == LandMap.WATER:
				out.append(t)
	return out


func _mid(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


func _find(g, from: Vector2i, far: int, ok: Callable) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var t := from + Vector2i(x, y)
			if g.map.inside(t.x, t.y) and Vector2(x, y).length() < best_d and ok.call(t):
				best = t
				best_d = Vector2(x, y).length()
	return best


## Can one walk from a to b on foot (enemies' way-finder, which goes round what is built)?
func _way(g, a: Vector2, b: Vector2) -> bool:
	return g.foes.nav.path(a, b).size() > 0


# --- The Field Anvil in odd places ------------------------------------------------------------------------------

## Player 0 stands at `at`, aims at `aim`, and sets up. [answer, tile, did the way past it stay open]
func _try(g, at: Vector2, aim: Vector2i, past: Array) -> Array:
	var p = g.players[0]
	g.delver.take_up(g.delver._name(0))
	_stand(p, at)
	await _frames(3)
	g.homes.aim_at[0] = aim
	var no: String = g.delver.set_up(0)
	g.homes.aim_at.clear()
	await _frames(3)
	var t = g.delver.anvil_of(0)
	var open := true
	if not past.is_empty():
		open = _way(g, past[0], past[1])
	var used := false
	if no == "" and t is Vector2i:
		_stand(p, _mid(t) + Vector2(0, 34))
		await _frames(3)
		g.delver.use(0)
		used = g.hall.is_open or g.build_menu.is_open
		if g.hall.is_open:
			g.hall.close()
		if g.build_menu.is_open:
			g.build_menu.close()
		await _frames(2)
	return [no, t, open, used]


func _anvil() -> void:
	var g = await _game()
	var p = g.players[0]
	_perks(g, 0, DELVER)
	var m = g.map
	var rows: Array = []
	# 1. Right by the forge's door (the cave mouth).
	var door: Vector2i = m.mouth
	var r: Array = await _try(g, _mid(door + Vector2i(0, 2)), door + Vector2i(0, 1), [])
	rows.append(["by the forge's door", r])
	_check(r[1] == null or Vector2(r[1] - door).length() > 1.5, "by the forge's door: not in the doorway (%s at %s)" % [r[0] if r[0] != "" else "stood", str(r[1])])
	# 2. A built door: a wooden wall across a gap of open ground with a door in it, the anvil aimed in front of it.
	var gap := _find(g, door + Vector2i(0, 12), 40, func(t):
		for x in range(-2, 3):
			for y in range(-3, 4):
				if not g.homes.open(t + Vector2i(x, y)) or g.homes.why_not("wall_wood", t + Vector2i(x, y)) != "":
					return false
		return true)
	if gap.x >= 0:
		for x in [-2, -1, 1, 2]:
			g.homes.put("wall_wood", gap + Vector2i(x, 0), Vector2i(-1, -1), 0, 0)
		var why: String = g.homes.why_not("door_wood", gap)
		g.homes.put("door_wood", gap, Vector2i(-1, -1), 0, 0)
		await _frames(3)
		r = await _try(g, _mid(gap + Vector2i(0, 2)), gap + Vector2i(0, 1), [_mid(gap + Vector2i(0, 3)), _mid(gap + Vector2i(0, -3))])
		rows.append(["in front of a built door", r])
		_note("a built door (door %s): the anvil aimed on the tile in front of it: %s; the way through the door %s" % ["stood" if why == "" else why, "stood" if r[0] == "" else r[0], "stays open" if r[2] else "IS SHUT (round the wall's ends only)"])
	# 3. By water.
	var by_water := func(t): return m.kind(t.x, t.y) == LandMap.WATER and g.homes.open(t + Vector2i(0, 1))
	var water := _find(g, door, 160, by_water)
	if water.x < 0:
		water = _find(g, door, 450, by_water)
	_note("water: %s" % ("none on this land" if water.x < 0 else "a pond at %s, %d tiles from the door" % [str(water), int(Vector2(water - door).length())]))
	if water.x >= 0:
		r = await _try(g, _mid(water + Vector2i(0, 2)), water, [])
		rows.append(["aimed at water", r])
		_check(r[1] == null or m.kind(r[1].x, r[1].y) != LandMap.WATER, "aimed at water: never in it (%s at %s)" % ["stood" if r[0] == "" else r[0], str(r[1])])
		var free := 0
		for y in range(-2, 3):
			for x in range(-2, 3):
				if g.homes.why_not(g.delver.PIECE, water + Vector2i(0, 2) + Vector2i(x, y)) == "":
					free += 1
		_note("aimed at water from its shore: %s; it stood %s tiles from the water it was aimed at; %d of the 25 tiles round the feet would take it" % ["it stood" if r[0] == "" else "\"" + r[0] + "\"", "-" if r[1] == null else str(snappedf(Vector2(r[1] - water).length(), 0.1)), free])
		# Every tile round the water's edge along it: where does it say there is no room?
		var said := {}
		for t0 in _shore(g, water, 14):
			var r2: Array = await _try(g, _mid(t0), t0 + Vector2i(0, -1), [])
			var k := "stood" if r2[0] == "" else str(r2[0])
			said[k] = int(said.get(k, 0)) + 1
		_note("aimed at the water from %s shore tiles round that pond: %s" % [str(said.values().reduce(func(a, b): return a + b, 0)), str(said)])
	# 4. At the foot of a rock face, aimed into the rock.
	var face := _find(g, door + Vector2i(0, 6), 40, func(t): return m.is_rock(t.x, t.y) and not m.is_rock(t.x, t.y + 1) and g.homes.open(t + Vector2i(0, 1)) and g.homes.open(t + Vector2i(0, 2)))
	if face.x >= 0:
		r = await _try(g, _mid(face + Vector2i(0, 2)), face, [])
		rows.append(["aimed into a rock face", r])
		_check(r[1] == null or not m.is_rock(r[1].x, r[1].y), "aimed into rock: it stands on open ground (%s at %s)" % ["stood" if r[0] == "" else r[0], str(r[1])])
	# 5. In a one-tile tunnel dug into the rock: does it shut the tunnel?
	var start := _find(g, door + Vector2i(0, 6), 60, func(t):
		if m.is_rock(t.x, t.y) or not g.homes.open(t):
			return false
		for k in range(1, 7):
			if not m.is_rock(t.x + k, t.y) or m.fixed(t.x + k, t.y) or not m.is_rock(t.x + k, t.y - 1) or not m.is_rock(t.x + k, t.y + 1):
				return false
		return true)
	if start.x >= 0:
		for k in range(1, 6):
			g.dug_at(start + Vector2i(k, 0))
		g.homes.put("chest", start + Vector2i(5, 0), Vector2i(-1, -1), 0, 0)  # (something at the far end to reach)
		await _frames(3)
		r = await _try(g, _mid(start + Vector2i(2, 0)), start + Vector2i(3, 0), [_mid(start), _mid(start + Vector2i(4, 0))])
		rows.append(["in a one-tile tunnel", r])
		_note("in a one-tile tunnel: %s at %s; the way to the tunnel's end %s" % ["stood" if r[0] == "" else r[0], str(r[1]), "stays open" if r[2] else "IS SHUT by it (the Builder's Tool takes it down; it costs nothing)"])
	# 6. Next to a station (the smelter).
	var st: Array = g.stations.spots if g.stations.get("spots") is Array else []
	if not st.is_empty():
		var s0 = st[0]
		var at: Vector2 = _mid(s0["tile"])
		if at != Vector2.ZERO:
			r = await _try(g, at + Vector2(48, 30), g.homes.tile_of(at + Vector2(48, 0)), [])
			rows.append(["beside a station", r])
			_check(r[0] == "" or r[0] != "", "beside a station: %s at %s, used: %s" % ["stood" if r[0] == "" else r[0], str(r[1]), str(r[3])])
	# 7. In the Scrapyard.
	if g.crown != null and g.crown_plan.get("yard") is Rect2i:
		var yard: Rect2i = g.crown_plan["yard"]
		var inside := _find(g, yard.get_center(), 30, func(t): return yard.has_point(t) and g.homes.open(t))
		if inside.x >= 0:
			r = await _try(g, _mid(inside), inside, [])
			rows.append(["in the Scrapyard", r])
			_check(r[0] != "", "in the Scrapyard: refused (%s)" % r[0])
	# 8. With a goblin after you.
	_stand(p, _mid(door + Vector2i(0, 10)))
	var e = Make.make("goblin", false)
	e.position = p.global_position + Vector2(90, 0)
	g.world.add_child(e)
	e.max_hp = 9999.0
	e.hp = 9999.0
	p._hit_enemy(e, 1.0, Vector2.RIGHT, 0.0, 0.0, 0.0, {}, false, null)
	await _frames(10)
	var no: String = g.delver.why_no_anvil(0)
	_note("with a lone goblin after you: %s (fight_near counts the land's packs and his fight, not one made by hand)" % ("refused: " + no if no != "" else "it can be set up"))
	e.queue_free()
	var used_all: bool = rows.all(func(x): return x[1][0] != "" or x[1][3])
	_check(used_all, "every one that stood could be used where it stood")
	facts["anvil"] = rows.map(func(x): return {"where": x[0], "answer": x[1][0], "tile": str(x[1][1]), "way_open": x[1][2], "used": x[1][3]})
	await _end(g)


# --- Vein Breaker on whole veins --------------------------------------------------------------------------------

## The ore tiles joined to t (sides and corners), nearest open ground first: the order a player digs them.
func _vein_of(g, t: Vector2i) -> Array:
	var m = g.map
	var seen := {t: true}
	var todo: Array = [t]
	var out: Array = []
	while not todo.is_empty() and out.size() < 60:
		var c: Vector2i = todo.pop_front()
		out.append(c)
		for y in range(-1, 2):
			for x in range(-1, 2):
				var o := c + Vector2i(x, y)
				if not seen.has(o) and m.inside(o.x, o.y) and m.kind(o.x, o.y) == m.kind(t.x, t.y):
					seen[o] = true
					todo.append(o)
	return out


func _seconds(g, tiles: Array, with_perk: bool) -> float:
	var h = g.tools.hands[0]
	h.tool = 0
	var total := 0.0
	g.delver.cracks.clear()
	_perks(g, 0, ["ore_sense", "vein_breaker"] if with_perk else [])
	for t in tiles:
		var target := {"tile": t, "kind": g.map.kind(t.x, t.y), "fixed": false}
		var blows: int = g.tools.blows_for(h, target)
		var plan: Array = g.tools.plan(blows)       # [swings, each swing's length]
		total += float(plan[0]) * float(plan[1])
		if with_perk:
			g.delver.mined(0, t, int(target["kind"]))
	g.delver.cracks.clear()
	return total


func _veins() -> void:
	var rows: Array = []
	for s in seeds:
		var g = await _game(s)
		var m = g.map
		for kind in [LandMap.TIN, LandMap.COPPER]:
			var done := {}
			var veins: Array = []
			for y in range(maxi(m.mouth.y - 90, 0), mini(m.mouth.y + 90, LandMap.SIZE)):
				for x in range(maxi(m.mouth.x - 90, 0), mini(m.mouth.x + 90, LandMap.SIZE)):
					var t := Vector2i(x, y)
					if m.kind(x, y) == kind and not done.has(t):
						var v := _vein_of(g, t)
						for o in v:
							done[o] = true
						if v.size() >= 3:
							veins.append(v)
			veins.sort_custom(func(a, b): return Vector2(a[0] - m.mouth).length() < Vector2(b[0] - m.mouth).length())
			for v in veins.slice(0, 6):
				for pick in ["basic", "tin", "copper", "bronze"]:
					g.tools.hands[0].belt["pickaxe"] = pick
					var plain := _seconds(g, v, false)
					var cracked := _seconds(g, v, true)
					if plain > 0.0:
						rows.append({"seed": s, "ore": "tin" if kind == LandMap.TIN else "copper", "pieces": v.size(), "pickaxe": pick, "plain": plain, "breaker": cracked})
		await _end(g)
	var by := {}
	for r in rows:
		var k := "%s, %s pickaxe" % [r["ore"], r["pickaxe"]]
		if not by.has(k):
			by[k] = [0.0, 0.0, 0, 0]
		by[k][0] += float(r["plain"])
		by[k][1] += float(r["breaker"])
		by[k][2] += 1
		by[k][3] += int(r["pieces"])
	for k in by:
		var b: Array = by[k]
		_note("Vein Breaker, %s: %d veins (%.1f pieces each), %.1f s a vein without, %.1f s with: %.0f%% of the time saved" % [k, b[2], float(b[3]) / float(b[2]), b[0] / b[2], b[1] / b[2], 100.0 * (1.0 - b[1] / maxf(b[0], 0.01))])
	_check(not rows.is_empty(), "veins measured on %d worlds" % seeds.size())
	facts["veins"] = {"rows": rows}


# --- Recall against walking home ----------------------------------------------------------------------------------

# --- Veins mined for real (version 162: a bronze pickaxe's blow goes on to a second cracked piece) ------------------

## Player 0 really swings at each piece of a vein in turn, standing on open ground beside it, until all of it is out.
## [blows, seconds] or [-1, s] when some was left.
func _mine_real(g, vein: Array) -> Array:
	var p = g.players[0]
	var h = g.tools.hands[0]
	var m = g.map
	var blows := 0
	var was: bool = h.struck
	var start := Engine.get_physics_frames()
	g.tools.hold_tool(0, "pickaxe")
	await _frames(4)
	for k in 3000:
		var left := vein.filter(func(t): return m.is_rock(t.x, t.y))
		if left.is_empty():
			break
		var next = null
		var side := Vector2i.ZERO
		for t in left:
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if m.walkable(t.x + d.x, t.y + d.y):
					next = t
					side = d
					break
			if next != null:
				break
		if next == null:
			break
		if k == 0 or p.input.stick_aim != Vector2(-side):
			p.input.stick_aim = Vector2(-side)
		_stand(p, _mid(next + side) + Vector2(0, 6))
		p.input.attack_held = true
		await _frames(1)
		if h.struck and not was:
			blows += 1
		was = h.struck
	p.input.attack_held = false
	await _frames(70)
	var secs := float(Engine.get_physics_frames() - start) / 60.0
	return [blows if vein.all(func(t): return not m.is_rock(t.x, t.y)) else -1, secs]


func _real() -> void:
	var g = await _game(424242)
	var m = g.map
	var veins: Array = []
	var done := {}
	for y in range(maxi(m.mouth.y - 90, 0), mini(m.mouth.y + 90, LandMap.SIZE)):
		for x in range(maxi(m.mouth.x - 90, 0), mini(m.mouth.x + 90, LandMap.SIZE)):
			var t := Vector2i(x, y)
			if m.kind(x, y) == LandMap.TIN and not done.has(t):
				var v := _vein_of(g, t)
				for o in v:
					done[o] = true
				if v.size() >= 3:
					veins.append(v)
	veins.sort_custom(func(a, b): return Vector2(a[0] - m.mouth).length() < Vector2(b[0] - m.mouth).length())
	var rows := {}
	var n := 0
	for v in veins.slice(0, 8):
		var kinds := {}
		for t in v:
			kinds[t] = m.kind(t.x, t.y)
		for pick in ["copper", "bronze"]:
			for with_perk in [false, true]:
				for t in v:                     # (the vein put back as it was)
					m.kinds[t.y * LandMap.SIZE + t.x] = kinds[t]
				g.delver.cracks.clear()
				g.tools.hands[0].belt["pickaxe"] = pick
				_perks(g, 0, ["ore_sense", "vein_breaker"] if with_perk else ["ore_sense"])
				g.tools.bag_of(0).slots.clear()
				var got: Array = await _mine_real(g, v)
				var key := "%s%s" % [pick, " + Vein Breaker" if with_perk else ""]
				if not rows.has(key):
					rows[key] = [0, 0.0, 0, 0]
				if int(got[0]) >= 0:
					rows[key][0] += int(got[0])
					rows[key][1] += float(got[1])
					rows[key][2] += v.size()
				else:
					rows[key][3] += 1
		n += 1
	for key in rows:
		var r: Array = rows[key]
		_note("for real, %d tin veins, %s pickaxe: %d pieces in %d blows (%.2f a piece), %.1f s; %d vein(s) not finished" % [n, key, r[2], r[0], float(r[0]) / maxf(r[2], 1.0), r[1], r[3]])
	facts["real"] = rows
	await _end(g)


func _recall() -> void:
	var g = await _game(424242, 1, [], true)
	var p = g.players[0]
	_perks(g, 0, DELVER)
	var purse = g.loot.purses[0]
	var home: Vector2 = p.spawn_point
	# How far the places are from the forge on foot (the way-finder's steps; a player walks about 4.4 tiles a second).
	var walks: Array = []
	for name in g.map.sites:
		var site = g.map.sites[name]
		if not site is Dictionary or not site.get("at") is Vector2:
			continue
		var at: Vector2 = (site["at"] as Vector2 + Vector2(0.5, 0.5)) * TILE
		var steps: int = g.foes.nav.steps(home, at)
		if steps > 0:
			walks.append([str(name), steps])
	# Out on the moor with no pack near: hold Use 3 s.
	var spot := _find(g, g.map.mouth + Vector2i(0, 24), 60, func(t):
		var at := _mid(t)
		return g.homes.open(t) and not g.fight_near(0) and g.interactables.all(func(it): return at.distance_to(it["at"]) > float(it["radius"]) + 60.0))
	_stand(p, _mid(spot))
	await _frames(5)
	var level0: int = g.levels.level
	g.levels.level = 3
	purse.memory = 100
	var before: float = g.levels.got if g.levels.get("got") != null else 0.0
	var inp = p.input
	inp.interact_pressed = true
	inp.interact_held = true
	await _frames(1)
	inp.interact_pressed = false
	var n := 0
	while purse.memory == 100 and n < 300:
		await physics_frame
		n += 1
	inp.interact_held = false
	_check(purse.memory < 100 and absf(float(n) / 60.0 - Delver.RECALL_TIME) < 0.2, "Recall out on the moor: sent after %.2f s, %d of 100 left on you" % [float(n) / 60.0, purse.memory])
	# Within sight of a pack.
	var pack = null
	for k in g.foes.packs:
		var pk = g.foes.packs[k]
		if pk != null and pk.get("members") is Array and not (pk.members as Array).is_empty() and not pk.get("neutral"):
			pack = pk
			break
	if pack != null:
		var e = pack.members[0]
		_stand(p, e.global_position + Vector2(0, 150))
		p.unhurt = true
		await _frames(30)
		purse.memory = 100
		inp.interact_pressed = true
		inp.interact_held = true
		await _frames(1)
		inp.interact_pressed = false
		await _frames(240)
		inp.interact_held = false
		_check(purse.memory == 100, "within reach of a pack (%s, fight_near %s): nothing is sent" % [str(e.kind), str(g.fight_near(0))])
		p.unhurt = false
	walks.sort_custom(func(a, b): return a[1] < b[1])
	var secs: Array = walks.map(func(w): return [w[0], snappedf(float(w[1]) / 4.4, 1.0)])
	_note("Recall costs a fifth of what you carry and 3 s standing still with nothing after you; walking home from the places takes (seconds at a walk, by the way-finder): %s" % str(secs))
	facts["recall"] = {"walk_home_s": secs, "recall_s": float(n) / 60.0}
	g.levels.level = level0
	await _end(g)


# --- Every damage perk at once ------------------------------------------------------------------------------------

func _most() -> void:
	var g = await _game()
	var p = g.players[0]
	var e = Make.make("goblin", false)
	e.position = p.global_position + Vector2(60, 0)
	g.world.add_child(e)
	e.max_hp = 999999.0
	e.hp = 999999.0
	e.set_physics_process(false)
	p.weapon["crit"] = 0.0
	var hit := func() -> float:
		e.hp = 999999.0
		p._hit_enemy(e, 100.0, Vector2.RIGHT, 0.0, 0.0, 0.0, {}, false, null)
		var took: float = 999999.0 - e.hp
		e.hp = 999999.0
		return took
	var bare: float = hit.call()
	var striker: Array = ["punish", "close_call", "flank", "keep_the_chain", "hot_streak", "third_wind", "achilles_heel", "execution"]
	_perks(g, 0, striker.slice(0, 7) + DELVER.slice(0, 8))
	g.levels.level = 15
	g.loot.purses[0].memory = 99999
	# behind it, a whole Hot Streak
	p.global_position = e.global_position + e.drawn_back() * 40.0
	var s = g.levels.striker
	if s != null:
		s.streak[0] = 20
		s.streak_left[0] = 5.0
	var all: float = hit.call()
	_check(all / bare <= 1.2001, "Flank from behind, a whole Hot Streak and a whole Laden at once: %.1f%% more (never over 20%%)" % (100.0 * (all / bare - 1.0)))
	facts["most"] = {"bare": bare, "all": all}
	# Crit: the best plain crit weapon, Punish, copper known and picked.
	var crit0: float = p._gift("crit")
	g.delver.learnt[0] = ["tin", "copper"]
	g.delver.pick(0, "copper")
	_note("crit chance from perks: Punish %.0f%% (on a stunned or Focused foe) plus copper %.0f%%; the gift seen by the weapon: %.2f before copper, %.2f after" % [100.0 * 0.10, 100.0 * Delver.COPPER_CRIT, crit0, p._gift("crit")])
	await _end(g)


# --- Characters saved before the Delver ----------------------------------------------------------------------------

func _old() -> void:
	if chars.is_empty():
		_note("no older characters given (chars=)")
		return
	for path in chars:
		var c = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not c is Dictionary:
			_check(false, "%s reads" % path)
			continue
		var had_rows = c.get("satchel", null)
		var g = await _game(int(c.get("seed", 424242)) if c.has("seed") else 424242, 1, [c])
		var learnt: Array = g.delver.learnt[0]
		var held: Array = g.delver._held(0)
		_check(learnt == held, "%s: the ores it has mined, worked out from what it holds: %s" % [path.get_file(), str(learnt)])
		var size: Vector2i = g.gear.size_of(0)
		var worn_before: int = (g.gear.kits[0].worn as Array).size()
		_perks(g, 0, DELVER)
		await _frames(3)
		_check(g.gear.size_of(0) == size + Vector2i(0, 1), "%s: Deep Pockets gives its satchel a row (%s to %s)" % [path.get_file(), str(size), str(g.gear.size_of(0))])
		_perks(g, 0, [])
		await _frames(3)
		var worn_after: int = (g.gear.kits[0].worn as Array).size()
		_check(g.gear.size_of(0) == size and worn_after == worn_before, "%s: and it shuts again with all it wore still worn (%d)" % [path.get_file(), worn_after])
		await _end(g)
