extends SceneTree
## WHICH BLOWS CAN ONLY BE DODGED (the dodge on an 8 second timer, 23 December 2026). Rattlecrown is made to do one
## move at a time at a player standing a set distance off, and the player answers it without the dodge: standing,
## walking straight away, walking to the side, or (his rings) stepping round to a gap. Each answer starts a quarter
## of a second after the warning shows, as a person's would. A move no walk gets out of is one only a dodge beats.
## It also times how soon the red form's second grab comes after the first.
##   godot --headless --path . --fixed-fps 60 -s tests/bot/dodge_probe.gd -- [tries=6] [seed=424242]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")

const REACT := 0.25
var opt := {"tries": "6", "seed": "424242"}
var g
var p
var boss
var middle := Vector2.ZERO
var rows: Array = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Save.root = "user://scratch_dodge_probe%d" % OS.get_process_id()
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = int(opt["seed"])
	g.with_foes = opt.get("only", "") == "foes"
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(10)
	p = g.players[0]
	var dbg = Debug.new(g)
	dbg.equip(0, Debug.test_weapons().filter(func(w): return w["name"] == "Bronze Broadsword")[0]["data"])
	if opt.get("only", "") == "foes":
		await _foes(int(opt["tries"]))
		return
	print("start: ", dbg.start_boss())
	# His three champions first, then he stands up.
	var t := 0
	while str(g.crown.stage) != "fight" and t < 60 * 60:
		for f in dbg.foes_near(p.global_position, 1500.0):
			var e = f["node"]
			if e != g.crown.get("boss") and is_instance_valid(e) and not e.dead and e.elite:
				e.take_hit(99999.0, Vector2.DOWN, 0.0, false, Color.WHITE)
		await _frames(1)
		t += 1
	boss = g.crown.get("boss")
	await _frames(240)
	middle = boss.room.get_center()
	print("fight: stage %s, room %s" % [g.crown.stage, boss.room])
	var n := int(opt["tries"])
	if opt.get("only", "") == "foes":
		await _foes(n)
		return
	for form in ["g", "r"]:
		for move in ["grab", "spin", "smash", "pound"]:
			var dists: Array = {"grab": [110.0, 170.0], "spin": [90.0], "smash": [50.0], "pound": [120.0]}[move]
			for d in dists:
				var answers: Array = ["stand", "away", "side"] + (["gap"] if move == "pound" else []) + (["side_dive", "behind"] if move == "grab" else [])
				for how in answers:
					var hit := 0
					var lost := 0.0
					var caught := 0
					for k in n:
						var r: Dictionary = await _try(form, move, d, how, k)
						hit += 1 if r["lost"] > 0.0 or r["caught"] > 0 else 0
						lost += r["lost"]
						caught += r["caught"]
					var line := "%s  %-6s at %3.0f  %-10s hurt in %d of %d tries, %5.1f health lost on average%s" % [
						"RED " if form == "r" else "GREEN", move, d, how, hit, n, lost / n, ("  (caught %d)" % caught) if move == "grab" else ""]
					print("PROBE " + line)
					rows.append({"form": form, "move": move, "d": d, "how": how, "hurt": hit, "of": n, "lost": lost / n, "caught": caught})
	# The red form's two grabs: how long from one dive to the next, when the first is dodged and when it lands.
	for first in ["dodged", "thrown"]:
		var gaps: Array = []
		for k in n:
			gaps.append(await _two_grabs(first, k))
		print("PROBE RED two grabs, first %s: second dive %s s after the first" % [first, str(gaps)])
		rows.append({"two_grabs": first, "gaps": gaps})
	# The red form's second grab, the first one dodged: can a side step get out of the second?
	for how in ["stand", "side", "side_dive", "away"]:
		var caught := 0
		for k in n:
			caught += await _second_grab(how, k)
		print("PROBE RED second grab after a dodged first, answered %-9s caught %d of %d" % [how, caught, n])
		rows.append({"second_grab": how, "caught": caught, "of": n})
	var f := FileAccess.open(OS.get_environment("PROBE_OUT") if OS.has_environment("PROBE_OUT") else "/tmp/dodge_probe.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	quit()


func _ready_boss(form: String) -> void:
	boss.form = form
	boss.stage = 4 if form == "r" else 2
	boss.scrapping = false
	boss.immune = false
	boss.hp = boss.max_hp
	boss.plain_left = 0
	boss.next = ""
	boss._again = false
	boss._retry = false
	boss.goes = 1
	boss._set_mode("rest", 999.0)
	for s in get_nodes_in_group("crown_shots"):
		s.queue_free()


func _place(d: float, k: int) -> Vector2:
	var dir := Vector2.RIGHT.rotated(0.4 + float(k) * 1.1)
	if not boss.room.grow(-60.0).has_point(middle + dir * d):
		dir = -dir
	boss.global_position = middle
	p.get_up(middle + dir * d, 1.0)
	p.hp = p.max_hp
	p.invuln = 0.0
	p.dodge_charges = 0
	p.dodge_refill = -9999.0
	return dir


func _rest_input() -> void:
	p.input.move = Vector2.ZERO
	p.input.dash_pressed = false
	p.input.attack_pressed = false
	p.input.attack_held = false


## One move, one answer. {lost, caught}
func _try(form: String, move: String, d: float, how: String, k: int) -> Dictionary:
	_ready_boss(form)
	_place(d, k)
	await _frames(20)
	p.hp = p.max_hp
	p.invuln = 0.0
	var side_sign := 1.0 if k % 2 == 0 else -1.0
	boss.target = p
	boss._start(move)
	var start_mode := str(boss.mode)
	var lost := 0.0
	var caught := 0
	var was := ""
	var last: float = p.hp
	var age := 0.0
	var dive_at := -1.0
	var limit := 12.0 if move in ["spin", "pound"] and form == "r" else 8.0
	while age < limit:
		age += 1.0 / 60.0
		_rest_input()
		var me: Vector2 = p.global_position
		var away: Vector2 = (me - boss.global_position).normalized()
		if str(boss.mode) == "grab_lunge" and dive_at < 0.0:
			dive_at = age
		if age >= REACT and str(p.carried) == "":
			match how:
				"away":
					p.input.move = _in_room(me, away)
				"side":
					p.input.move = _in_room(me, away.orthogonal() * side_sign)
				"side_dive":
					if dive_at >= 0.0 and age >= dive_at + 0.1:
						p.input.move = _in_room(me, away.orthogonal() * side_sign)
				"gap":
					p.input.move = _to_gap(me)
				"behind":
					var past: Vector2 = boss.global_position + away.orthogonal() * side_sign * 50.0 - away * 70.0
					p.input.move = (past - me).normalized() if me.distance_to(past) > 10.0 else Vector2.ZERO
		await physics_frame
		if p.hp < last - 0.01:
			lost += last - p.hp
		last = p.hp
		if str(p.carried) == "grabbed" and was != "grabbed":
			caught += 1
		was = str(p.carried)
		if age > 1.0 and str(boss.mode) in ["rest", "idle"] and str(p.carried) == "" and start_mode != "":
			break
	_rest_input()
	boss._set_mode("rest", 999.0)
	await _frames(90)
	return {"lost": lost, "caught": caught}


## Walk that way, but along the wall when the wall is near (he fights inside his room only).
func _in_room(me: Vector2, v: Vector2) -> Vector2:
	var r: Rect2 = boss.room.grow(-36.0)
	var to := me + v * 40.0
	if not r.has_point(to):
		var t := v.orthogonal()
		if not r.has_point(me + t * 40.0):
			t = -t
		if (me + t * 40.0 - middle).length() > (me - middle).length() + 30.0:
			t = (middle - me).normalized()
		return t
	return v


## His rings: round to the middle of the nearest gap of the next ring on its way.
func _to_gap(me: Vector2) -> Vector2:
	var feet := me + Vector2(0, 10)
	var best = null
	var best_far := INF
	for ring in get_nodes_in_group("crown_shots"):
		if not is_instance_valid(ring) or not ring.has_method("in_gap"):
			continue
		var dv: Vector2 = (feet - ring.global_position) / 0.8
		dv.y *= 1.15
		var far := dv.length() - float(ring.r)
		if far > -8.0 and far < best_far:
			best_far = far
			best = [ring, dv]
	if best == null:
		return Vector2.ZERO
	var ring = best[0]
	var dv: Vector2 = best[1]
	var arrive := maxf(best_far, 0.0) / float(ring.speed)
	var ang := dv.angle()
	var off := fposmod(ang - (float(ring.rot) + float(ring.spin) * arrive) + PI * 0.25, PI * 0.5) - PI * 0.25
	if absf(off) < float(ring.gap) * 0.2:
		return Vector2.ZERO
	return Vector2(-sin(ang), cos(ang)) * (-signf(off))


## The red form's two grabs at a player 150 off. The first is dodged (a charge given just for it) or lands; the
## second dive's start is timed from the first's.
func _two_grabs(first: String, k: int) -> float:
	_ready_boss("r")
	_place(150.0, k)
	await _frames(20)
	p.hp = p.max_hp
	p.invuln = 0.0
	boss.target = p
	boss._begin("grab")
	var dives: Array = []
	var was := ""
	var age := 0.0
	while age < 14.0 and dives.size() < 2:
		age += 1.0 / 60.0
		_rest_input()
		var m := str(boss.mode)
		if m == "grab_lunge" and was != "grab_lunge":
			dives.append(age)
			if dives.size() == 1 and first == "dodged":
				p.dodge_charges = 1
				p.input.move = (p.global_position - boss.global_position).normalized().orthogonal()
				p.input.dash_pressed = true
		was = m
		await physics_frame
		if dives.size() == 1 and first == "dodged":
			p.dodge_charges = mini(p.dodge_charges, 0)
		p.hp = maxf(p.hp, p.max_hp * 0.5)
	_rest_input()
	boss._set_mode("rest", 999.0)
	await _frames(120)
	return snappedf(dives[1] - dives[0], 0.01) if dives.size() == 2 else -1.0


# --- The elites and the plain enemies: the same answers to their own blows -------------------------------------

const WINDS := ["windup", "bash_windup", "crouch", "cast"]

func _foes(n: int) -> void:
	g.foes.on = false
	for i in g.foes.packs.keys():
		g.foes._sleep(i)
	var anchor: Vector2 = p.global_position
	for f in ["hound_elite", "hound", "scrap_brute_elite", "scrap_brute", "goblin", "slinger_elite"]:
		for how in ["stand", "away", "side", "away0", "side0"]:
			var res: Dictionary = await _foe_try(f, how, n * 2, anchor)
			for m in res:
				var r: Dictionary = res[m]
				print("PROBE FOE %-18s %-12s %-6s hurt by %d of %d, %.1f health a blow, next blow after %s s" % [f, m, how, r["hurt"], r["n"], r["lost"] / maxf(r["n"], 1), str(r["gaps"].slice(0, 6))])
				rows.append({"foe": f, "move": m, "how": how, "hurt": r["hurt"], "of": r["n"], "lost": r["lost"] / maxf(r["n"], 1), "gaps": r["gaps"]})
	var fo := FileAccess.open(OS.get_environment("PROBE_OUT") if OS.has_environment("PROBE_OUT") else "/tmp/dodge_probe_foes.json", FileAccess.WRITE)
	fo.store_string(JSON.stringify(rows, " "))
	quit()


func _foe_try(f: String, how: String, attacks: int, anchor: Vector2) -> Dictionary:
	p.get_up(anchor, 1.0)
	p.dodge_charges = 0
	p.dodge_refill = -9999.0
	var pack := Pack.new()
	pack.id = -7700 - rows.size()
	pack.plan = {"what": "probe", "members": [[f.trim_suffix("_elite"), f.ends_with("_elite")]]}
	pack.nav = g.foes.nav
	pack.reach = 300.0
	var e = Make.make(f)
	var at: Vector2 = anchor + Vector2(110, 0)
	pack.home = at
	e.pack = pack
	e.nav = g.foes.nav
	e.home = at
	e.position = at
	g.foes.world.add_child(e)
	pack.members.append(e)
	g.foes.packs[pack.id] = pack
	await _frames(2)
	e.max_hp = 99999.0
	e.hp = 99999.0
	pack.wake()
	var out := {}
	var cur := ""
	var since := 0.0
	var last_start := -1.0
	var age := 0.0
	var count := 0
	var last: float = p.hp
	var side := 1.0
	while count < attacks and age < 120.0:
		age += 1.0 / 60.0
		since += 1.0 / 60.0
		_rest_input()
		var m := str(e.get("mode"))
		# A new blow begins when it goes into a wind-up after not being in one.
		if m in WINDS and str(out.get("_was", "")) not in WINDS:
			count += 1
			cur = m
			side = -side
			if not out.has(m):
				out[m] = {"n": 0, "hurt": 0, "lost": 0.0, "gaps": []}
			out[m]["n"] += 1
			if last_start >= 0.0:
				out[m]["gaps"].append(snappedf(age - last_start, 0.05))
			last_start = age
			since = 0.0
			out["_hurt_now"] = false
		out["_was"] = m
		var me: Vector2 = p.global_position
		var away: Vector2 = (me - e.global_position).normalized()
		var react := 0.0 if how.ends_with("0") else REACT
		if cur != "" and since >= react and since < 2.2:
			match how.trim_suffix("0"):
				"away":
					p.input.move = away
				"side":
					p.input.move = away.orthogonal() * side
		elif me.distance_to(anchor) > 200.0:
			p.get_up(anchor, 1.0)
		await physics_frame
		if p.hp < last - 0.01 and cur != "":
			out[cur]["lost"] += last - p.hp
			if not out["_hurt_now"]:
				out[cur]["hurt"] += 1
				out["_hurt_now"] = true
		p.hp = p.max_hp
		last = p.hp
		if str(p.get("is_down")) == "true":
			p.get_up(anchor, 1.0)
	e.queue_free()
	g.foes.packs.erase(pack.id)
	_rest_input()
	await _frames(30)
	for k in out.keys():
		if str(k).begins_with("_"):
			out.erase(k)
	return out


## The red double grab at 150 off: the first dodged (a charge given just for it), then the second answered by `how`
## (no dodge). 1 if the second caught the player.
func _second_grab(how: String, k: int) -> int:
	_ready_boss("r")
	var dir := _place(150.0, k)
	await _frames(20)
	p.hp = p.max_hp
	p.invuln = 0.0
	boss.target = p
	boss._begin("grab")
	var dives := 0
	var was := ""
	var age := 0.0
	var second_at := -1.0
	var dive_at := -1.0
	var caught := 0
	var side_sign := 1.0 if k % 2 == 0 else -1.0
	while age < 14.0:
		age += 1.0 / 60.0
		_rest_input()
		var m := str(boss.mode)
		if m == "grab_lunge" and was != "grab_lunge":
			dives += 1
			if dives == 1:
				p.dodge_charges = 1
				p.input.move = (p.global_position - boss.global_position).normalized().orthogonal()
				p.input.dash_pressed = true
			else:
				dive_at = age
		if m == "grab_windup" and was != "grab_windup" and dives == 1:
			second_at = age
		was = m
		var me: Vector2 = p.global_position
		var away: Vector2 = (me - boss.global_position).normalized()
		if second_at >= 0.0 and age >= second_at + REACT and str(p.carried) == "":
			match how:
				"side":
					p.input.move = _in_room(me, away.orthogonal() * side_sign)
				"side_dive":
					if dive_at >= 0.0 and age >= dive_at + 0.1:
						p.input.move = _in_room(me, away.orthogonal() * side_sign)
				"away":
					p.input.move = _in_room(me, away)
		await physics_frame
		if dives == 1:
			p.dodge_charges = mini(p.dodge_charges, 0)
		if dives >= 2 and str(p.carried) == "grabbed":
			caught = 1
		if dives >= 2 and str(boss.mode) in ["rest", "idle"] and str(p.carried) == "":
			break
		p.hp = maxf(p.hp, p.max_hp * 0.5)
	_rest_input()
	boss._set_mode("rest", 999.0)
	await _frames(120)
	return caught
