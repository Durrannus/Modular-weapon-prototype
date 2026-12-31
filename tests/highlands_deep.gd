extends SceneTree
## Checks for the Deep Quarry (deep_quarry_plan.gd, deep_quarry.gd): where the shaft, the way and the round are put on a
## land, that only a bronze pickaxe gets in, that its light reaches the whole round, the Wyrm's waking, that it keeps to
## its round however wide the walls are dug, that nothing is built there, that it goes back under when everybody has
## left or is down, the light in its round (LIGHTS: dimmer toward the middle, never dark, shadows that turn), that nothing chases or hits what is under the floor, two players, the hoard, Pip's word, the lab's
## Bosses page and what the save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_deep.gd [-- only=plans|open|lights|fight|hurts|left|under|two|saved|older|lab]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const SaveCount := preload("res://scripts/highlands/save_count.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Plan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const LandDark := preload("res://scripts/highlands/land_dark.gd")
const LiveLight := preload("res://scripts/highlands/live_light.gd")
const Deep := preload("res://scripts/highlands/deep_quarry.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [3, 7, 41, 4242, 424242, 904186]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_deep_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = WORLD
	g.world_save = save
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _until(what: Callable, most := 900) -> bool:
	for i in most:
		if what.call():
			return true
		await physics_frame
	return false


## Digs the shaft open as a bronze pickaxe does.
func _dig_in(g) -> void:
	for t: Vector2i in (g.deep_plan["plug"] as Array) + [g.deep_plan["way"][0]]:
		if g.map.is_rock(t.x, t.y):
			g.map.dig(t.x, t.y)
			g.dug_at(t)
	await _frames(3)


## Somebody walks into the round, and it comes.
func _wake(g) -> void:
	_stand(g.players[0], g.deep.home + Vector2(0, 100))
	await _until(func(): return g.deep.stage == "fight", 300)
	await _frames(2)


func _run() -> void:
	await _frames(2)
	for part in ["plans", "open", "lights", "fight", "hurts", "left", "under", "two", "saved", "older", "lab"]:
		if only in ["", part]:
			await call("_" + part)
	LandLight.fixed = -1.0
	print("%s  The Deep Quarry: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where it all lies --------------------------------------------------------------------------------------

## The tiles that can be got to from `from`, digging. `bronze`: through granite too.
func _reach(m: LandMap, from: Vector2i, bronze: bool, most: int) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var u: Vector2i = t + d
			if seen.has(u) or maxi(absi(u.x - from.x), absi(u.y - from.y)) > most:
				continue
			if m.walkable(u.x, u.y) or (LandMap.rocky(m.kind(u.x, u.y)) and not m.fixed(u.x, u.y) and (bronze or not m.is_granite(u.x, u.y))):
				seen[u] = true
				todo.append(u)
	return seen


func _plans() -> void:
	var n := {"ok": 0, "same": 0, "shut": 0, "opens": 0, "veil": 0, "chest": 0, "clear": 0, "hoard": 0, "way": 0, "light": 0, "front": 0}
	var words := ""
	for seed_value in SEEDS:
		var g = Highlands.new()
		g.world_seed = seed_value
		g.begin()
		g.world_seed = seed_value
		g.lay_land()
		var m: LandMap = g.map
		var plan: Dictionary = g.deep_plan
		if not plan.get("ok", false):
			words += " %d has none" % seed_value
			g.free()
			continue
		n["ok"] += 1
		var again = Highlands.new()
		again.world_seed = seed_value
		again.begin()
		again.world_seed = seed_value
		again.lay_land()
		n["same"] += 1 if str(again.deep_plan) == str(plan) else 0
		again.free()
		var round_: Dictionary = plan["round"]
		var front: Vector2i = plan["front"]
		n["front"] += 1 if m.walkable(front.x, front.y) and (plan["plug"] as Array).all(func(t): return m.is_granite(t.x, t.y)) else 0
		n["veil"] += 1 if int(plan["veil"]) == m.veils.size() - 3 and int(plan["hoard"]["veil"]) == m.veils.size() - 2 else 0
		# (Every other place's ground is left alone.)
		var other := {}
		for v in m.veils.size():
			if v in [int(plan["veil"]), int(plan["hoard"]["veil"])]:
				continue
			for i in m.veils[v]["tiles"]:
				other[LandMap.tile(int(i))] = true
		var ring: Dictionary = plan["ring"]
		n["clear"] += 1 if not ring.keys().any(func(t): return other.has(t) and (m.is_granite(t.x, t.y) or round_.has(t) or t in plan["way"])) else 0
		var own: Array = g.chest_plan.filter(func(c): return int(c["id"]) == Plan.CHEST_ID)
		var room: Rect2i = plan["hoard"]["room"]
		n["chest"] += 1 if own.size() == 1 and room.has_point(own[0]["tile"]) and own[0].has("unique") and not ring.keys().any(func(t): return round_.has(t) and g.chest_plan.any(func(c): return c["tile"] == t)) else 0
		var mid: Vector2i = plan["middle"]
		var most := maxi(absi(front.x - mid.x), absi(front.y - mid.y)) + 16
		var tin := _reach(m, front, false, most)
		var bronze := _reach(m, front, true, most)
		n["shut"] += 1 if not tin.keys().any(func(t): return round_.has(t) or t in plan["way"]) else 0
		n["opens"] += 1 if bronze.has(mid) else 0
		n["hoard"] += 1 if not bronze.keys().any(func(t): return room.has_point(t)) else 0
		# Its light: a pool from each of its own lanterns and from nothing nobody sees, and shut, no glow of theirs.
		var at_wall: Array = plan["lamps"]
		var its: Array = (m.veils[int(plan["veil"])]["lamps"] as Array).filter(func(l): return round_.has(Vector2i(int(l["x"]) / 16, int(l["y"]) / 16)) or Vector2i(int(l["x"]) / 16, int(l["y"]) / 16) in at_wall)
		var lit := its.size() == at_wall.size() and its.all(func(l): return int(l["r"]) == LandDark.ROUND_REACH) and LandDark.round_glow(m).w == 0.0 and LandDark.round_dark(m, mid.x, mid.y) == 1.0
		m.unveil(int(plan["veil"]))
		for t: Vector2i in plan["plug"]:
			m.kinds[LandMap.key(t.x, t.y)] = LandMap.FLOOR
		var walk := {front: true}
		var todo: Array = [front]
		while not todo.is_empty():
			var t: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not walk.has(t + d) and (round_.has(t + d) or (t + d) in plan["way"] or (t + d) in plan["plug"]):
					walk[t + d] = true
					todo.append(t + d)
		n["way"] += 1 if round_.keys().all(func(t): return walk.has(t) and m.walkable(t.x, t.y)) else 0
		# Open, there is light on every tile of it, away from the lanterns too, and it ends with the round.
		var glow := LandDark.round_glow(m)
		for t: Vector2i in round_:
			var out_at := Vector2(t.x * 16 + 8, t.y * 16 + 8).distance_to(Vector2(glow.x, glow.y)) / glow.z
			lit = lit and out_at < 1.0 and LandDark.round_dark(m, t.x, t.y) < 0.6
		lit = lit and glow.w > 0.2 and LandDark.round_dark(m, mid.x + 13, mid.y) == 1.0
		n["light"] += 1 if lit else 0
		g.free()
	var all := SEEDS.size()
	_check(n["ok"] == all, "every land has its Deep Quarry%s" % words)
	_check(n["same"] == all, "the same every time")
	_check(n["front"] == all, "its shaft stands by open ground and is filled with granite (%d of %d)" % [n["front"], all])
	_check(n["shut"] == all, "no lesser pickaxe gets in anywhere (%d of %d)" % [n["shut"], all])
	_check(n["opens"] == all, "a bronze one does")
	_check(n["hoard"] == all, "but nobody digs to its hoard")
	_check(n["way"] == all, "inside, the way and the whole round can be walked (%d of %d)" % [n["way"], all])
	_check(n["light"] == all, "the round is lit by its own lanterns, and no tile of it is dark (%d of %d)" % [n["light"], all])
	_check(n["veil"] == all, "its two veils take the numbers after every other (but the Quarry's keg room, last of all)")
	_check(n["clear"] == all, "it takes nothing of any other place")
	_check(n["chest"] == all, "one chest, in the hoard, a place for a unique")


# --- Getting in ---------------------------------------------------------------------------------------------

func _open() -> void:
	var g = _game()
	await _frames(8)
	var d = g.deep
	var p = g.players[0]
	p.unhurt = true
	_check(d.ok() and not d.is_open() and d.boards.visible and d.frame.visible, "the shaft is boarded up")
	_check((d.plan["ring"] as Dictionary).keys().all(func(t): return g.homes._of_places(t)) and g.homes._of_places(d.plan["middle"]), "nothing is built there")
	_stand(p, d.mouth_at() - Vector2(d.plan["dir"]) * 30.0)
	await _frames(5)
	_check(d._seen and g.loot.said == Deep.SAYS["first"], "whoever comes by is told what it is")
	var it: Dictionary = g.interactables.filter(func(x): return str(x["text"]) == "Look at the boards")[0]
	_check(it["can"].call(0), "and can look at the boards")
	# Pip has a word about it, once.
	g.folk.pip = 3
	_check(g.folk._shaft_seen(), "Pip has something to say about it")
	g.folk.talk(0)
	await _frames(3)
	_check(g.ui.busy() and g.folk.found.has("shaft_warned"), "and says it")
	_check(not g.folk._shaft_seen(), "once")
	for k in 12:
		if not g.ui.busy():
			break
		p.input.interact_pressed = true
		await _frames(1)
		p.input.interact_pressed = false
		await _frames(30)
	_check(not g.ui.busy() and not g.folk.shop.is_open, "his words close again")
	await _dig_in(g)
	_check(d.is_open() and not d.boards.visible and not it["can"].call(0) and d.litter.all(func(n): return n.visible), "dug through, the boards are off and the round lies open")
	_check(d.stage == "asleep" and d.wyrm == null, "and nothing stirs yet")
	_stand(p, d.home + Vector2(0, 8.6 * 32.0))
	await _frames(60)
	_check(d.stage == "asleep", "nor at the round's edge")
	_stand(p, d.home + Vector2(0, 5.0 * 32.0))
	await _frames(4)
	_check(d.stage == "stirring" and d.wyrm == null and g.fight_near(0), "well inside, the floor moves first")
	await _frames(int(Deep.STIRS * 60.0) + 4)
	_check(d.stage == "fight" and is_instance_valid(d.wyrm) and g.ui.boss == d.wyrm and not d.wyrm.show_bar, "then it comes, its health on the bar at the top of the screen and none over its head")
	_check(g.tunes == null or g.tunes._where() == "wyrm", "with music of its own")
	await _end(g)


func _grey(c: Color) -> float:
	return c.get_luminance()


# --- Its light ----------------------------------------------------------------------------------------------

## Warm by the wall, dimmer in the middle and never dark (version 173); the Wyrm's head and rings take that light as
## everybody does; a shadow falls away from the nearest light, longer further off, and turns softly.
func _lights() -> void:
	var g = _game()
	await _frames(8)
	var d = g.deep
	g.players[0].unhurt = true
	await _dig_in(g)
	await _wake(g)
	_stand(g.players[0], d.home + Vector2(0, 4.0 * 32.0))
	g.rig.snap()
	g.land.prime()
	g.land.settle()
	await _frames(60)
	var lantern := (Vector2(d.plan["lamps"][0]) + Vector2(0.5, 0.5)) * 32.0
	var in_ := (d.home - lantern as Vector2).normalized()
	var by: Color = g.land.light_at(lantern + in_ * 40.0)
	var mid: Color = g.land.light_at(d.home)
	_check(_grey(mid) / _grey(by) > 0.35 and _grey(mid) / _grey(by) < 0.75, "its middle has %.0f in a hundred of the light beside a lantern" % (_grey(mid) / _grey(by) * 100.0))
	_check(by.r - by.b > mid.r - mid.b, "and it is warmer beside the lantern")
	var all: Array = [d.wyrm] + d.wyrm.parts
	await _frames(120)
	_check(not d.wyrm.is_in_group("unlit") and all.filter(func(q): return q.shown).all(func(q): return q.self_modulate.r >= LandLight.ACTOR_MIN - 0.001), "the Wyrm's head and rings are lit by it, and never too dark to see")
	# (A strip of a granite wall's foot, hung over a floor's tile, kept grey rock's paint and its grass, cut off along the tile.)
	var grass := 0
	var rock := 0
	for t: Vector2i in d.plan["round"]:
		if not g.map.is_granite(t.x, t.y - 1):
			continue
		var c: Dictionary = g.land.chunks.get(LandMap.chunk_key(t.x >> 4, t.y >> 4), {})
		if c.is_empty() or c["sprite"] == null:
			continue
		var img: Image = c["sprite"].texture.get_image()
		for k in 1600:
			var px := img.get_pixel((t.x & 15) * 40 + k % 40, (t.y & 15) * 40 + k / 40)
			if px.a8 > 0 and px.a8 < 200:
				rock += 1
				grass += int(px.g > px.b + 0.12 and px.g >= px.r - 0.02)
	_check(rock > 300 and grass == 0, "a granite wall is granite down to its foot (%d of %d with grass on them)" % [grass, rock])
	# The lab makes it brighter, there and then.
	LandDark.ROUND_LIGHT = 0.6
	LandDark.ROUND_GLOW = 0.5
	g.lab_changed()
	g.land.settle()
	await _frames(30)
	g.land.settle()
	await _frames(5)
	var brighter: Color = g.land.light_at(d.home)
	_check(_grey(brighter) > _grey(mid) + 0.03, "the lab's two numbers make it brighter while you stand in it (%.2f to %.2f)" % [_grey(mid), _grey(brighter)])
	LandDark.ROUND_LIGHT = 0.5
	LandDark.ROUND_GLOW = 0.35
	g.lab_changed()
	g.land.settle()
	await _frames(30)
	# Shadows, walked through the round between two lanterns.
	var near: Vector3 = LiveLight.falls(g.land, (lantern + in_ * 34.0) / 2.0)
	var far: Vector3 = LiveLight.falls(g.land, (lantern + in_ * 100.0) / 2.0)
	_check(near.z > 0.3 and Vector2(near.x, near.y).normalized().dot(in_) > 0.8 and Vector2(far.x, far.y).normalized().dot(in_) > 0.8, "a shadow falls away from the nearest lantern")
	_check(Vector2(far.x, far.y).length() > Vector2(near.x, near.y).length() + 4.0 and Vector2(far.x, far.y).length() <= LiveLight.LONG, "longer further off, and never long enough to hide the floor (%.0f, %.0f)" % [Vector2(near.x, near.y).length(), Vector2(far.x, far.y).length()])
	var was := Vector3.ZERO
	var jump := 0.0
	for k in 240:
		var at: Vector2 = d.home + Vector2.from_angle(TAU * k / 240.0) * 6.5 * 32.0
		var now: Vector3 = LiveLight.falls(g.land, at / 2.0)
		if k > 0:
			jump = maxf(jump, Vector2(now.x * now.z - was.x * was.z, now.y * now.z - was.y * was.z).length())
		was = now
	_check(jump < 9.0, "it turns softly all the way round (%.1f at most from one step to the next)" % jump)
	# Flames.
	var least := 1.0
	var apart := 0.0
	for k in 60:
		var one := LiveLight.flicker(Vector2(100, 100))
		least = minf(least, one)
		apart = maxf(apart, absf(one - LiveLight.flicker(Vector2(160, 100))))
		OS.delay_msec(10)
	_check(least >= 1.0 - LiveLight.FLICKER - 0.001 and apart > 0.01, "each flame flickers on its own time, by a few in a hundred at most")
	var t0 := Time.get_ticks_usec()
	for k in 100:
		g.land.get_node("LiveLight")._process(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 100000.0
	print("(all its shadows: %.2f ms a frame)" % ms)
	await _end(g)


# --- The fight ----------------------------------------------------------------------------------------------

## With its walls dug far back: it keeps to its round, its acid comes as far as there is floor. Then it falls.
func _fight() -> void:
	var g = _game()
	await _frames(8)
	var d = g.deep
	var p = g.players[0]
	p.unhurt = true
	await _dig_in(g)
	var mid: Vector2i = d.plan["middle"]
	var wide := 0
	for y in range(-4, 5):
		for x in range(int(Plan.ROUND) - 1, int(Plan.ROUND) + 5):
			var t := mid + Vector2i(x, y)
			if g.map.is_rock(t.x, t.y) and not g.map.fixed(t.x, t.y):
				g.map.dig(t.x, t.y)
				g.dug_at(t)
				wide += 1
	_check(wide > 20 and g.homes._of_places(mid + Vector2i(int(Plan.ROUND) + 2, 0)), "a bronze pickaxe digs the round wider (%d tiles), and nothing is built there either" % wide)
	await _wake(g)
	var w = d.wyrm
	var out := Vector2(mid.x + Plan.ROUND + 3.0, mid.y + 0.5) * 32.0
	_stand(p, out)
	var furthest := 0.0
	var pools := 0.0
	var on_rock := 0
	var breached := 0
	for k in 60 * 50:
		if k % 30 == 0:
			_stand(p, out)
		await physics_frame
		if not is_instance_valid(w):
			break
		for q in [w] + w.parts:
			if q.shown:
				furthest = maxf(furthest, q.foot.distance_to(d.home))
		if w.mode == "burst":
			breached += 1
		for q in get_nodes_in_group("acid_pools"):
			pools = maxf(pools, q.global_position.distance_to(d.home))
			if not g.map.walkable(floori(q.global_position.x / 32.0), floori(q.global_position.y / 32.0)):
				on_rock += 1
	_check(d.stage == "fight" and breached > 0, "somebody in what was dug out is still in the fight")
	_check(furthest <= Plan.ROUND * 32.0, "it keeps to its round (%.1f tiles from its middle at most)" % (furthest / 32.0))
	_check(pools > Plan.ROUND * 32.0 and on_rock == 0, "its acid comes out after them, onto floor only (%.1f tiles)" % (pools / 32.0))
	var had: int = g.loot.purses[0].memory
	_stand(p, d.home + Vector2(0, 100))
	w.hp = 1.0
	await _until(func():
		for q in [w] + w.parts:
			if is_instance_valid(q) and not q.immune:
				q.take_hit(50.0, Vector2.UP, 0.0, false, Color.WHITE)
				return true
		return false)
	_check(d.beaten and d.stage == "falling" and g.ui.boss == null and not d.hoard_open(), "it falls, and the bar goes")
	await _until(func(): return d.stage == "quiet", 600)
	_check(d.hoard_open() and g.map.walkable(d.plan["hoard"]["wall"].x, d.plan["hoard"]["wall"].y), "then the wall opens on its hoard")
	_check(g.loot.purses[0].memory == had + int(Deep.MEMORY), "and it pays its Memory (%d)" % (g.loot.purses[0].memory - had))
	var at := -1
	for i in g.loot.chests.size():
		if int(g.loot.chests[i]["plan"]["id"]) == Plan.CHEST_ID:
			at = i
	_check(at >= 0 and not g.loot.veiled(at), "the chest can be opened")
	_check(g.foes.nav == null or g.foes.nav.steps(d.home, (Vector2(d.plan["hoard"]["chest"]) + Vector2(0.5, 1.5)) * 32.0) > 0, "and walked to")
	await _frames(300)
	_check(d.stage == "quiet" and get_nodes_in_group("acid_pools").is_empty(), "nothing comes again")
	await _end(g)


## What its blows take in each whole set (version 158; Darren: "very hard in Tin, hard in copper and tricky in bronze"):
## none over half of a full-health player in tin, none over a third in bronze. Its head takes "a bit less"
## than its breach (the Bible).
## The same for each of two (version 165).
func _hurts(players := 1) -> void:
	var g = _game(players)
	await _frames(8)
	var who := players - 1
	var p = g.players[who]
	await _dig_in(g)
	await _wake(g)
	var w = g.deep.wyrm
	w.held = true
	var sets := {"tin": ["tin_helm", "tin_mail", "tin_boots"], "copper": ["copper_helm", "copper_mail", "copper_boots"],
		"bronze": ["bronze_sword_helm", "bronze_cuirass", "bronze_legplates"]}
	var breach := {}
	for named in sets:
		for id in sets[named]:
			g.tools.bag_of(who).add(id, 1)
			g.gear.put_on(who, id)
		var took: Array = []
		for much in [float(p.max_hp) * w.BREACH, float(p.max_hp) * w.TOUCH, float(w.BLOB_HURT), float(w.POOL_HURT)]:
			p.hp = p.max_hp
			p.invuln = 0.0
			p.unhurt = false
			p.take_damage(much, w.foot, w)
			took.append((p.max_hp - p.hp) / p.max_hp)
			await _frames(2)
		var most: float = 0.5 if named == "tin" else (1.0 / 3.0 if named == "bronze" else 0.4)
		_check(took.max() > 0.0 and took.max() < most, "%sin whole %s no blow of it takes over %d%% of your health (breach %.1f%%, head %.1f%%, a gob %.0f%%)" % ["" if players == 1 else "with two playing, the second: ", named, roundi(most * 100.0), took[0] * 100.0, took[1] * 100.0, took[2] * 100.0])
		_check(took[1] < took[0], "and its head a bit less than its breach")
		breach[named] = took[0]
	_check(breach["tin"] > breach["copper"] and breach["copper"] > breach["bronze"], "each better set takes more off it")
	await _end(g)
	if players == 1:
		await _hurts(2)


# --- Left alone ---------------------------------------------------------------------------------------------

func _acid() -> int:
	return get_nodes_in_group("acid_pools").size() + get_nodes_in_group("acid_gobs").size()


func _left() -> void:
	var g = _game()
	await _frames(8)
	var d = g.deep
	var p = g.players[0]
	p.unhurt = true
	await _dig_in(g)
	await _wake(g)
	var w = d.wyrm
	w.hp = 200.0
	w.step = 2
	await _until(func(): return get_nodes_in_group("acid_pools").size() >= 3, 1500)
	_check(_acid() >= 3, "its acid lies about")
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(int(Deep.GIVE_UP * 60.0) - 20)
	_check(d.stage == "fight", "gone for a moment only, it waits for them")
	await _frames(40)
	_check(d.stage == "asleep" and g.ui.boss == null, "everybody gone, the fight is over and its bar away")
	await _frames(100)
	_check(not is_instance_valid(w) and get_nodes_in_group("enemies").filter(func(e): return e.kind == "wyrm").is_empty(), "it has gone back under, every ring of it")
	_check(_acid() == 0, "its acid too")
	await _frames(300)
	_check(d.stage == "asleep" and not d.beaten, "and it waits")
	await _wake(g)
	_check(d.stage == "fight" and is_equal_approx(d.wyrm.hp, d.wyrm.max_hp), "come back, it is whole again")
	# Everybody down.
	p.unhurt = false
	w = d.wyrm
	w.hp = 100.0
	p.take_damage(9999.0, d.home, w)
	await _frames(5)
	_stand(p, p.global_position)
	await _until(func(): return d.stage == "asleep", int(Deep.GIVE_UP * 60.0) + 400)
	await _frames(100)
	_check(d.stage == "asleep" and not is_instance_valid(w) and _acid() == 0 and not d.beaten, "everybody down, it goes back under as well")
	await _end(g)


# --- What is under the floor --------------------------------------------------------------------------------

## Nothing the players have goes after a ring that is under the floor, or hurts it: shots, each weapon's rune, the hammer's
## Hook, the golem. It is held under for a while with somebody standing on it who lets everything go.
func _under() -> void:
	var g = _game()
	await _frames(8)
	var d = g.deep
	var p = g.players[0]
	p.unhurt = true
	await _dig_in(g)
	await _wake(g)
	var w = d.wyrm
	await _until(func(): return w.mode == "under" and w.parts.all(func(q): return q.immune), 1500)
	w.held = true
	for q in [w] + w.parts:
		q.place(d.home + Vector2(randf_range(-60, 60), randf_range(-60, 60)), -30.0, Vector2.RIGHT, 0.0)
	await _frames(3)
	_check([w] + w.parts == ([w] + w.parts).filter(func(q): return q.immune and not q.is_in_group("enemies") and not q.visible), "under the floor none of it is there to aim at")
	var had: float = w.hp
	for kind in SwingBuild.WEAPON_ORDER:
		var head := SwingBuild.made_head(kind, "bronze", SwingBuild.CRAFT_HEADS[kind][0])
		var runes: Array = SwingBuild.FITTINGS.keys().filter(func(id): return str(SwingBuild.FITTINGS[id].get("kind", "")) == "rune" and str(SwingBuild.FITTINGS[id].get("weapon", "")) == kind)
		var tried := 0
		var bad: Array = []
		for rune in runes:
			var data := _whole(kind, head, rune)
			if not SwingBuild.valid_data(data):
				continue
			g.builds[0].set_data(data)
			g.builds[0].changed.emit()
			g.tools.hold_weapon(0)
			_stand(p, d.home + Vector2(0, 30))
			await _frames(10)
			p.input.stick_aim = Vector2.UP
			for k in 100:
				p.input.attack_pressed = k % 8 == 0
				p.input.attack_held = k % 8 < 3
				p.input.ability_pressed[0] = k == 2
				p.input.ability_held[0] = k >= 2 and k < 40
				await physics_frame
			tried += 1
			if not is_equal_approx(w.hp, had):
				bad.append(rune)
			had = w.hp
		_check(tried >= 4 and bad.is_empty(), "%s: nothing lands on it, whichever of its %d runes is fitted %s" % [kind, tried, bad if not bad.is_empty() else ""])
	p.input.attack_held = false
	# Shots that were after a ring when it went under let it go.
	w.held = false
	await _frames(5)
	await _end(g)


func _whole(kind: String, head: String, rune: String) -> Array:
	var grip := {"sword": "bronze_grip", "bow": "bronze_bow_grip", "hammer": "bronze_haft", "staff": "bronze_shaft"}
	var butt := {"sword": "bronze_knob", "bow": "gut_string", "hammer": "bronze_weight", "staff": "bronze_cap"}
	var line: Array = [rune]
	for n in int(SwingBuild.grip_part(grip[kind])["slots"]) + int(SwingBuild.head_part(head)["slots"]) - 1:
		line.append("")
	var data: Array = [head, grip[kind], butt[kind], line]
	if SwingBuild.ranged(kind):
		data.append(SwingBuild.made_shot(kind, "bronze", "plain" if kind == "bow" else "point"))
	return data


# --- Two players --------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(2)
	await _frames(8)
	var d = g.deep
	for p in g.players:
		p.unhurt = true
	await _dig_in(g)
	await _wake(g)
	_stand(g.players[1], d.home + Vector2(60, 100))
	_check(is_equal_approx(d.wyrm.max_hp, d.wyrm.HP * (1.0 + d.wyrm.HP_MORE)), "with two it has more health")
	_stand(g.players[0], Vector2(g.map.spawn) * 32.0)
	await _frames(int(Deep.GIVE_UP * 60.0) + 60)
	_check(d.stage == "fight" and d.wyrm.target == g.players[1], "one of them gone, it goes on with the other")
	_stand(g.players[1], Vector2(g.map.spawn) * 32.0)
	await _frames(int(Deep.GIVE_UP * 60.0) + 10)
	_check(d.stage == "asleep", "both gone, it goes under")
	var had := [g.loot.purses[0].memory, g.loot.purses[1].memory]
	_stand(g.players[1], d.home + Vector2(60, 100))
	await _frames(150)
	await _wake(g)
	d.wyrm._die()
	await _until(func(): return d.stage == "quiet", 600)
	_check([0, 1].all(func(i): return g.loot.purses[i].memory == had[i] + int(Deep.MEMORY)), "both are paid its Memory")
	await _end(g)


# --- The save -----------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game()
	await _frames(8)
	_check(g._world_now().get("deep") == {"beaten": false, "seen": false}, "an untouched one saves as such")
	g.players[0].unhurt = true
	await _dig_in(g)
	await _wake(g)
	g.deep.wyrm.hp = 50.0
	var mid_fight: Dictionary = g._world_now().duplicate(true)
	await _end(g)
	g = _game(1, mid_fight)
	await _frames(20)
	g.players[0].unhurt = true
	_check(g.deep.is_open() and g.deep.stage == "asleep" and g.deep.wyrm == null and _acid() == 0 and not g.deep.beaten, "saved in the middle of the fight: it is asleep when the world is opened, and the shaft still open")
	await _wake(g)
	_check(g.deep.stage == "fight" and is_equal_approx(g.deep.wyrm.hp, g.deep.wyrm.max_hp), "and whole")
	g.deep.wyrm._die()
	await _frames(10)
	var just_fell: Dictionary = g._world_now().duplicate(true)
	_check(not g.deep.hoard_open(), "(saved as it falls, before its hoard is open)")
	await _end(g)
	g = _game(1, just_fell)
	await _frames(20)
	g.players[0].unhurt = true
	_check(g.deep.beaten and g.deep.stage == "quiet" and g.deep.hoard_open(), "a win is kept, and its hoard is open")
	_stand(g.players[0], g.deep.home)
	await _frames(200)
	_check(g.deep.stage == "quiet" and not g.deep.fighting() and not g.deep.warns(), "it does not come again")
	await _end(g)
	# An older world, from before there was a Deep Quarry.
	var old := mid_fight.duplicate(true)
	old.erase("deep")
	old["opened"] = []
	g = _game(1, old)
	await _frames(10)
	_check(g.deep.ok() and not g.deep.beaten and g.deep.stage == "asleep", "an older world has one too")
	await _end(g)


# --- An older world, lived in just where it would go ----------------------------------------------------------

## A world from before there was a Deep Quarry, with a tunnel dug right through where its round would lie, another through
## its hoard, and a wall, a bed and a chest standing in the round: it is found another place, clear of all of it.
func _older() -> void:
	var g = _game()
	await _frames(8)
	var was: Dictionary = g.deep_plan
	var mid: Vector2i = was["middle"]
	var room: Rect2i = was["hoard"]["room"]
	var old: Dictionary = g._world_now().duplicate(true)
	var land: LandMap = g.map
	await _end(g)
	old.erase("deep")
	var dug: Array = old.get("dug", [])
	var tunnel: Array = []
	for x in range(mid.x - 15, mid.x + 16):
		for y in [mid.y, mid.y + 1]:
			tunnel.append(Vector2i(x, y))
	for y in range(room.position.y - 3, mid.y):
		for x in [room.position.x, room.position.x + 1]:
			tunnel.append(Vector2i(x, y))
	tunnel = tunnel.filter(func(t): return not land.fixed(t.x, t.y))        # (a named place's own rock nobody can dig)
	for t: Vector2i in tunnel:
		dug.append(LandMap.key(t.x, t.y))
	old["dug"] = dug
	old["built"] = {"v": 1, "walls": [[mid.x + 4, mid.y, 1]], "floors": [], "covers": [], "doors": [], "torches": [], "things": [["bed", mid.x - 5, mid.y, 0]], "stations": []}
	old["stores"] = [{"x": mid.x + 1, "y": mid.y, "slots": [["tin_ore", 7]]}]
	# (as the file on the disk gives it back)
	old = JSON.parse_string(JSON.stringify(old))
	g = _game(1, old)
	await _frames(20)
	var p = g.players[0]
	p.unhurt = true
	var now: Dictionary = g.deep_plan
	_check(g.deep.ok() and now["middle"] != mid, "a world lived in where it would go is given one somewhere else (%s, not %s)" % [now.get("middle"), mid])
	var near := INF
	for t: Vector2i in tunnel:
		for r: Vector2i in [now["middle"]] + now["way"]:
			near = minf(near, Vector2(t).distance_to(Vector2(r)) - (Plan.ROUND if r == now["middle"] else 0.0))
	_check(near >= 2.0, "clear of every tunnel (%.1f tiles)" % near)
	_check(tunnel.all(func(t): return g.map.walkable(t.x, t.y) or g.homes.data()["walls"].any(func(w): return w[0] == t.x and w[1] == t.y) or g.homes.data()["things"].any(func(w): return absi(w[1] - t.x) <= 1 and absi(w[2] - t.y) <= 2) or t.y <= mid.y + 1 and absi(t.x - mid.x - 1) <= 1), "all of which are still open")
	_check(g.homes.data()["walls"].size() == 1 and g.homes.data()["things"].size() == 1 and g.homes.lost == 0, "the wall and the bed stand where they stood")
	var stores: Array = g.loot.stores_data()
	_check(stores.size() == 1 and stores[0]["x"] == mid.x + 1 and stores[0]["y"] == mid.y and str(stores[0]["slots"][0]) == str(["tin_ore", 7]), "and so does the chest, with what was in it (%s)" % str(stores).left(70))
	# Walked from end to end: nothing wakes, and nothing opens.
	for k in 15:
		_stand(p, (Vector2(mid) + Vector2(-14 + k * 2, 1.5)) * 32.0)
		await _frames(12)
	_check(g.deep.stage == "asleep" and not g.deep.is_open() and g.deep.wyrm == null, "walking the old tunnel wakes nothing")
	# Then it is dug to where it now is, and is in the same place whenever the world is opened again.
	await _dig_in(g)
	await _wake(g)
	_check(g.deep.stage == "fight", "it can be dug to and fought where it is now")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	_check(kept["deep"].get("at") is Dictionary and str(stores) == str(g.loot.stores_data()), "the world's save says where it was put")
	await _end(g)
	g = _game(1, kept)
	await _frames(20)
	_check(g.deep_plan["middle"] == now["middle"] and str(g.deep_plan["way"]) == str(now["way"]) and str(g.deep_plan["plug"]) == str(now["plug"]) and g.deep.is_open(), "opened again, it is where it was, and dug to")
	await _end(g)
	# What a save says that cannot be: there is none then, and nothing breaks.
	for bad in [{}, {"middle": [3, 4]}, {"middle": "x", "line": 4, "dir": [1, 0]}]:
		var odd: Dictionary = kept.duplicate(true)
		odd["deep"]["at"] = bad
		g = _game(1, odd)
		await _frames(6)
		_check(not g.deep.ok() and not g.deep.warns() and g._world_now()["deep"]["at"] == {}, "a save with %s for its place opens without one" % str(bad).left(40))
		await _end(g)
	# Other lands, the plan alone: how often there is room elsewhere.
	var found := 0
	var clear := 0
	for s in SEEDS:
		var a = Highlands.new()
		a.world_seed = s
		a.lay_land()
		var save := {"seed": s, "land": a.world_save.get("land", 0), "count": SaveCount.NOW, "dug": []}
		var m: Vector2i = a.deep_plan["middle"]
		for x in range(m.x - 12, m.x + 13):
			save["dug"].append(LandMap.key(x, m.y))
		a.free()
		a = Highlands.new()
		a.world_seed = s
		save["land"] = preload("res://scripts/highlands/world_gen.gd").GEN
		a.world_save = save
		a.lay_land()
		if a.deep_plan["ok"]:
			found += 1
			clear += 1 if Vector2(a.deep_plan["middle"]).distance_to(Vector2(m)) > 5.0 and range(-12, 13).all(func(x): return Vector2(m.x + x, m.y).distance_to(Vector2(a.deep_plan["middle"])) > Plan.ROUND + 2.0) else 0
		a.free()
	_check(found == SEEDS.size() and clear == found, "on every other land there is room elsewhere too (%d, %d of %d)" % [found, clear, SEEDS.size()])


# --- The lab ------------------------------------------------------------------------------------------------

func _lab() -> void:
	var g = _game()
	await _frames(8)
	g.players[0].unhurt = true
	var rows: Array = g.boss_fights().filter(func(r): return r["id"] == "wyrm")
	_check(rows.size() == 1 and rows[0]["can_start"] and not rows[0]["can_end"], "it is on the lab's Bosses page")
	var from: Vector2 = g.players[0].global_position
	_check(g.start_boss("wyrm") == "" and g.deep.fighting(), "Start takes everybody there and wakes it")
	await _frames(150)
	_check(g.deep.stage == "fight" and g.deep.inside() == 1, "and it comes")
	g.end_boss("wyrm")
	await _frames(90)
	_check(g.deep.stage == "asleep" and g.deep.wyrm == null and g.players[0].global_position.distance_to(from) < 60.0, "Stop sends it under and everybody back")
	_check(not g.boss_fights().is_empty() and g.start_boss("rattlecrown") == "", "Rattlecrown's row still works")
	g.end_boss("rattlecrown")
	await _end(g)
