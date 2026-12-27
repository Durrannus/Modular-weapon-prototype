## THE AI PLAYER (23 December 2026, Darren: "Test everything using Ai on a slimmer model", "I want everything well
## tested"). The fight is the bot's own (play.gd `_brawl`: the same start, gear, potions and report), but what to do
## is chosen by a language model outside the game. The game stops at each new moment (a wind-up starting near you,
## being hurt, a danger coming, a foe falling, or every few seconds), writes what a person would see as plain lines
## into AI_DIR/state_<n>.txt and waits for AI_DIR/orders_<n>.json. `tests/bot/ai_step.sh` is the model's side.
##
## Orders: {"move": "toward" | "away" | "left" | "right" | "hold" | "N" .. "NW", "target": <foe number>,
##          "attack": true/false, "rune": true/false, "dodge": "" | "away" | "left" | "right" | "N" .. "NW",
##          "drink": true/false, "note": "why, in a few words"}
## "left" and "right" circle the target; a compass way is a way on the screen (N up). The orders stand until the next
## moment. Nothing here plays for the model: no dodge, no step, no drink unless it says so.
extends RefCounted

const WAYS := {"N": Vector2(0, -1), "NE": Vector2(0.707, -0.707), "E": Vector2(1, 0), "SE": Vector2(0.707, 0.707),
	"S": Vector2(0, 1), "SW": Vector2(-0.707, 0.707), "W": Vector2(-1, 0), "NW": Vector2(-0.707, -0.707)}
const EVERY := 3.0                 # seconds between moments when nothing new happens
const NEAR := 260.0                # a foe this near starting a blow is a new moment
const WAIT_MOST := 900.0           # real seconds the game waits for orders before it gives up
const TILE := 32.0

var b                              # play.gd
var dir := ""
var n := 0
var orders := {"move": "toward", "attack": true}
var last_t := -99.0
var modes := {}                    # foe -> its mode last tick
var ids := {}                      # foe -> its number
var next_id := 1
var hp_at := 0.0                   # health at the last moment
var taken_since := 0.0
var dealt_since := 0.0
var hurt_by := {}
var fell_since: Array = []
var why: Array = []
var gone := false
var log_lines: Array = []
var dodge_left := 0                # ticks of A still held for a dodge ordered
var rune_hold := 0.0
var swing_t := 0
var way := PackedVector2Array()
var way_t := 0.0
var shots_seen := {}
var moments := 0
var was_at := Vector2.INF


func _init(bot) -> void:
	b = bot
	dir = OS.get_environment("AI_DIR")
	DirAccess.make_dir_recursive_absolute(dir)


func _id(e) -> int:
	if not ids.has(e):
		ids[e] = next_id
		next_id += 1
	return int(ids[e])


static func compass(v: Vector2) -> String:
	if v.length() < 0.01:
		return "here"
	var a := fposmod(rad_to_deg(atan2(v.x, -v.y)) + 22.5, 360.0)
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(a / 45.0) % 8]


func _name(e) -> String:
	var k := str(e.kind)
	if e == b._boss_node():
		return "Rattlecrown (boss)" if k != "wyrm" else "Shale Wyrm's head (boss)"
	if k == "wyrm" or str(e.get_script().resource_path).ends_with("wyrm_part.gd"):
		return "Shale Wyrm's body ring (above the floor: can be hit)"
	return k.replace("_", " ") + (" ELITE" if e.elite else "")


func _mode(e) -> String:
	var m = e.get("mode")
	if m == null:
		m = e.get("state")
	return str(m) if m != null else ""


## One tick of the fight. Returns true when the fight should stop (the model gave up or went away).
func tick(p, g, living: Array, t: float, dt: float, keep: Array, took: float, dealt_now: float, hurt_name: String) -> bool:
	if gone:
		return true
	taken_since += took
	dealt_since += dealt_now
	if took > 0.0:
		hurt_by[hurt_name] = float(hurt_by.get(hurt_name, 0.0)) + took
	# Is this a new moment?
	var now: Array = []
	if n == 0:
		now.append("the fight begins")
	var at: Vector2 = p.global_position
	for e in modes.keys():
		if not is_instance_valid(e) or e.dead:
			if is_instance_valid(e) or true:
				fell_since.append(str(ids.get(e, "?")))
			modes.erase(e)
	for e in living:
		var m := _mode(e)
		var was := str(modes.get(e, ""))
		modes[e] = m
		if m != was and (m in b.WINDUPS or b.STRIKES.has(m) or m == "bash_windup") and at.distance_to(e.global_position) < NEAR:
			now.append("#%d %s starts %s" % [_id(e), _name(e), m])
	if p.hp < hp_at - 2.5 and t - last_t > 0.4:
		now.append("you were hurt")
	for sh in b.get_nodes_in_group("crown_shots"):
		if is_instance_valid(sh) and not shots_seen.has(sh):
			if sh.global_position.distance_to(at) < 220.0 or sh.has_method("in_gap"):
				shots_seen[sh] = true
				now.append("a danger appeared: " + _shot_name(sh))
	for pool in b.get_nodes_in_group("acid_gobs"):
		if is_instance_valid(pool) and not shots_seen.has(pool):
			shots_seen[pool] = true
			now.append("acid flying")
	if not fell_since.is_empty() and t - last_t > 0.3:
		now.append("a foe fell")
	if t - last_t >= EVERY:
		now.append("time")
	if not now.is_empty() and (t - last_t >= 0.25 or now.size() > 1 or str(now[0]).contains("starts")):
		why = now
		if not _ask(p, g, living, t):
			gone = true
			return true
	_act(p, g, living, keep, dt)
	return false


## What the role-tree perks are doing now, as a player would see it on screen (empty without perks).
func _perks_now(p, g) -> String:
	var lv = g.get("levels")
	if lv == null or not lv.has_method("awake"):
		return ""
	var ids: Array = lv.awake(0)
	if ids.is_empty():
		return ""
	var Perks = load("res://scripts/highlands/perks.gd")
	var bits := PackedStringArray()
	bits.append("PERKS " + ", ".join(ids.map(func(x): return Perks.name_of(str(x)))))
	var st = lv.get("striker")
	if st != null and lv.has(0, "hot_streak") and st.has_method("hot"):
		bits.append("Hot Streak +%d%%" % roundi(100.0 * float(st.hot(0))))
	var wd = lv.get("warden")
	if wd != null and lv.has(0, "challenge"):
		if not (wd.taunted[0] as Array).is_empty():
			bits.append("Challenge: %d foes taunted onto you" % (wd.taunted[0] as Array).size())
		elif float(wd.rest[0]) > 0.0:
			bits.append("Challenge: can taunt again in %.0fs" % float(wd.rest[0]))
		else:
			bits.append("Challenge: your next finisher taunts")
		if float(wd.rallied[0]) > 0.0:
			bits.append("Rally: 10%% less damage for %.0fs" % float(wd.rallied[0]))
	var md = lv.get("mender")
	if md != null and not (md.sparks as Array).is_empty():
		var near_s = null
		for sp in md.sparks:
			if near_s == null or p.global_position.distance_to(sp["at"]) < p.global_position.distance_to(near_s["at"]):
				near_s = sp
		var to: Vector2 = near_s["at"] - p.global_position
		bits.append("Sparks lying on the ground: %d, nearest %.1f tiles %s of you (walk over it to heal)" % [md.sparks.size(), to.length() / TILE, compass(to)])
	if md != null and float(md.shield[0]) > 0.0:
		bits.append("Banked Warmth shield %.0f" % float(md.shield[0]))
	var dv = g.get("delver")
	if dv != null and lv.has(0, "laden"):
		bits.append("Laden +%d%%" % roundi(100.0 * float(dv.laden(0))))
	return "; ".join(bits)


func _shot_name(sh) -> String:
	if sh.has_method("in_gap"):
		return "a ring of heaved-up floor rolling out (it has gaps)"
	if sh.get("fall") != null:
		return "scrap falling (its shadow on the floor)"
	return "something thrown"


## The moment written out, and the game held until the orders come.
func _ask(p, g, living: Array, t: float) -> bool:
	n += 1
	moments += 1
	last_t = t
	var s := PackedStringArray()
	var boss = b._boss_node()
	var phase := ""
	if g.get("crown") != null and g.crown.fighting():
		phase = "  PHASE %d of 4" % int(g.crown.phase())
	s.append("MOMENT %d  t=%.1fs%s  NEW: %s" % [n, t, phase, "; ".join(why)])
	var hd = g.tools.hands[0]
	var dodge := "READY" if p.dodge_charges > 0 else "back in %.1fs" % maxf(float(p.DODGE_REFILL) - float(p.dodge_refill), 0.0)
	var pots: int = hd.bag.count("potion")
	var drink := ("can drink now" if hd.drink_wait <= 0.0 else "wait %.0fs" % hd.drink_wait) if pots > 0 else "none"
	var rune := "READY" if p.ability_ready(0) else "not ready"
	s.append("YOU  health %.0f/%.0f  dodge %s  potions %d (%s)  rune %s  weapon %s" % [p.hp, p.max_hp, dodge, pots, drink, rune, str(b.weapon_label)])
	var perk_line := _perks_now(p, g)
	if perk_line != "":
		s.append(perk_line)
	var at: Vector2 = p.global_position
	var open := PackedStringArray()
	for w in ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]:
		var v: Vector2 = WAYS[w]
		var far := 0.0
		while far < 10.0 * TILE and g.foes.nav.clear(at, at + v * (far + 16.0)):
			far += 16.0
		open.append("%s %s" % [w, ("%.1f" % (far / TILE)) if far < 10.0 * TILE else "10+"])
	s.append("OPEN FLOOR around you (tiles before a wall or rock): " + ", ".join(open))
	if was_at != Vector2.INF:
		s.append("YOU MOVED %.1f tiles %s since the last moment" % [at.distance_to(was_at) / TILE, compass(at - was_at)])
	if b.has_method("ai_home"):
		var hm: Array = b.ai_home()
		s.append("THE PIT: its middle is %.1f tiles %s of you; past %.0f tiles from the middle you are out of the fight" % [at.distance_to(hm[0]) / TILE, compass(hm[0] - at), hm[1] / TILE - 1.0])
	was_at = at
	var near := living.duplicate()
	near.sort_custom(func(x, y): return at.distance_to(x.global_position) < at.distance_to(y.global_position))
	s.append("FOES (nearest first):")
	for e in near.slice(0, 7):
		var bits := PackedStringArray()
		var to: Vector2 = e.global_position - at
		bits.append("#%d %s" % [_id(e), _name(e)])
		if b.has_method("ai_hidden") and b.ai_hidden(e):
			bits.append("UNDER THE FLOOR, unseen (cannot be hit)")
			s.append("  " + ", ".join(bits))
			continue
		bits.append("%.1f tiles %s of you" % [to.length() / TILE, compass(to)])
		bits.append("health %d%%" % int(100.0 * float(e.hp) / maxf(float(e.max_hp), 1.0)))
		bits.append("doing: %s" % _mode(e))
		if e.get("immune") == true:
			bits.append("CANNOT BE HURT now")
		if float(e.get("open_left") if e.get("open_left") != null else 0.0) > 0.0:
			bits.append("OPEN (stunned)")
		if e.has_method("guarding") and e.guarding():
			var face: Vector2 = e.facing
			bits.append("shield up, facing %s (hits from that side are blocked)" % compass(face))
		s.append("  " + ", ".join(bits))
	if near.size() > 7:
		s.append("  ... and %d more further off" % (near.size() - 7))
	var danger := _dangers(p, g)
	if not danger.is_empty():
		s.append("DANGER:")
		for d in danger:
			s.append("  " + d)
	var hurt := PackedStringArray()
	for k in hurt_by:
		hurt.append("%.0f from %s" % [hurt_by[k], k])
	s.append("SINCE LAST MOMENT: you took %.0f%s; you dealt %.0f%s" % [taken_since, (" (" + ", ".join(hurt) + ")") if not hurt.is_empty() else "",
		dealt_since, ("; fell: #" + ", #".join(fell_since)) if not fell_since.is_empty() else ""])
	s.append("YOUR ORDERS NOW: " + JSON.stringify(orders))
	taken_since = 0.0
	dealt_since = 0.0
	hurt_by.clear()
	fell_since.clear()
	hp_at = p.hp
	var text := "\n".join(s) + "\n"
	log_lines.append(text)
	var path := dir.path_join("state_%d.txt" % n)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)
	# Wait for the orders (the game stands still meanwhile).
	var want := dir.path_join("orders_%d.json" % n)
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(want):
		OS.delay_msec(50)
		if Time.get_ticks_msec() - t0 > int(WAIT_MOST * 1000.0):
			log_lines.append("(no orders for %d s: the game gave up)\n" % int(WAIT_MOST))
			return false
	OS.delay_msec(20)
	var got = JSON.parse_string(FileAccess.get_file_as_string(want))
	if got is Dictionary:
		if got.get("quit", false) == true:
			return false
		orders = got
		log_lines.append("ORDERS: " + JSON.stringify(got) + "\n")
		if str(got.get("dodge", "")) != "":
			dodge_left = 4
		if got.get("rune", false) == true:
			rune_hold = 0.6
	else:
		log_lines.append("(orders could not be read; the old ones stand)\n")
	return true


func _dangers(p, g) -> Array:
	var out: Array = []
	var feet: Vector2 = p.global_position + Vector2(0, 10)
	for ring in b.get_nodes_in_group("crown_shots"):
		if not is_instance_valid(ring):
			continue
		if ring.has_method("in_gap"):
			var dv: Vector2 = (feet - ring.global_position) / 0.8
			dv.y /= 1.0 / 1.15
			var far_px := dv.length() - float(ring.r)
			if far_px < -8.0:
				continue
			var arrive := maxf(far_px, 0.0) / maxf(float(ring.speed), 1.0)
			var ang := dv.angle()
			var rot_then: float = float(ring.rot) + float(ring.spin) * arrive
			var off := fposmod(ang - rot_then + PI * 0.25, PI * 0.5) - PI * 0.25
			var in_gap := absf(off) < float(ring.gap) * 0.4
			var tangent := Vector2(-sin(ang), cos(ang)) * (-signf(off))
			out.append("ring line %.1f tiles from you, reaches you in %.1fs; %s" % [far_px * 0.8 / TILE, arrive,
				"you are lined up with a gap" if in_gap else "nearest gap is a step %s" % compass(tangent)])
		elif ring.get("fall") != null and ring.get("landed") == false:
			var d: Vector2 = feet - ring.global_position
			out.append("falling scrap lands %.1fs from now, its shadow %.1f tiles %s of you" % [float(ring.fall) - float(ring.t), d.length() / TILE, compass(-d)])
	if g.get("crown") != null and g.crown.get("trap_at") != null:
		var tu: Vector2i = g.crown.tile_under(p)
		var tr = g.crown.trap_at.get(tu)
		if tr != null:
			out.append("you stand on a spike trap tile (now: %s)" % str(tr.state))
	if b.has_method("ai_dangers"):
		out.append_array(b.ai_dangers(p.global_position))
	for pool in b.get_nodes_in_group("acid_pools"):
		if is_instance_valid(pool) and pool.global_position.distance_to(feet) < 90.0:
			var d2: Vector2 = pool.global_position - feet
			out.append("acid pool %.1f tiles %s" % [d2.length() / TILE, compass(d2)])
	for gob in b.get_nodes_in_group("acid_gobs"):
		if is_instance_valid(gob):
			var d3: Vector2 = gob.global_position - feet
			out.append("acid in the air %.1f tiles %s" % [d3.length() / TILE, compass(d3)])
	return out


## The standing orders played on the pretend controller.
func _act(p, g, living: Array, keep: Array, dt: float) -> void:
	var pad = b.pad
	var at: Vector2 = p.global_position
	var target = null
	var want := int(orders.get("target", 0))
	for e in living:
		if ids.get(e, -1) == want:
			target = e
	if target == null:
		var best := INF
		for e in living:
			var d: float = at.distance_to(e.global_position)
			if d < best:
				best = d
				target = e
	var to: Vector2 = (target.global_position - at) if target != null else Vector2.ZERO
	var dist := to.length()
	var mv := str(orders.get("move", "hold"))
	var move := Vector2.ZERO
	match mv:
		"toward":
			if dist > keep[1]:
				if dist > 70.0:
					way_t -= dt
					if way_t <= 0.0 or way.is_empty():
						way = g.foes.nav.path(at, target.global_position)
						way_t = 0.5
					while way.size() > 1 and at.distance_to(way[0]) < 14.0:
						way.remove_at(0)
					move = ((way[0] if not way.is_empty() else target.global_position) - at).normalized()
				else:
					move = to.normalized()
			elif dist < keep[0]:
				move = -to.normalized() * 0.6
		"away":
			move = -to.normalized() if dist < keep[1] + 140.0 else Vector2.ZERO
		"left", "right":
			var side := 1.0 if mv == "left" else -1.0
			move = (to.normalized().orthogonal() * side + to.normalized() * clampf((dist - keep[1]) / 40.0, -0.6, 0.6)).normalized()
		"hold":
			move = Vector2.ZERO
		_:
			move = WAYS.get(mv, Vector2.ZERO)
	if dodge_left > 0:
		var dd := str(orders.get("dodge", ""))
		var dv := Vector2.ZERO
		match dd:
			"away":
				dv = -to.normalized()
			"left":
				dv = to.normalized().orthogonal()
			"right":
				dv = -to.normalized().orthogonal()
			_:
				dv = WAYS.get(dd, -to.normalized())
		move = dv
		pad.hold(JOY_BUTTON_A)
		dodge_left -= 1
		if dodge_left == 0:
			pad.release(JOY_BUTTON_A)
			orders["dodge"] = ""
	if b.has_method("ai_home") and move != Vector2.ZERO:
		# a pit the fight is lost by walking out of: no step takes you past its edge
		var h: Array = b.ai_home()
		var out: Vector2 = at - h[0]
		if out.length() > h[1] - 64.0 and move.dot(out) > 0.0:
			if OS.get_environment("AI_DEBUG") != "":
				print("AI clamp at ", out.length() / TILE)
			move = (move - out.normalized() * move.dot(out.normalized())).limit_length(1.0)
			if move.length() < 0.2:
				move = -out.normalized() * 0.5
	pad.walk(move)
	if target != null:
		pad.aim(to.normalized())
	swing_t = (swing_t + 1) % 8
	if orders.get("attack", false) == true:
		if swing_t == 0:
			pad.hold(JOY_BUTTON_X)
		elif swing_t == 3:
			pad.release(JOY_BUTTON_X)
	else:
		pad.release(JOY_BUTTON_X)
	if rune_hold > 0.0:
		pad.hold(JOY_BUTTON_RIGHT_SHOULDER)
		rune_hold -= dt
		if rune_hold <= 0.0:
			pad.release(JOY_BUTTON_RIGHT_SHOULDER)
			orders["rune"] = false
	if orders.get("drink", false) == true:
		orders["drink"] = false
		var hd = g.tools.hands[0]
		if hd.drink_wait <= 0.0 and hd.bag.count("potion") > 0:
			hd.bag.take("potion", 1)
			hd.drink_wait = g.tools.POTION_WAIT
			p.hp = minf(p.hp + p.max_hp * clampf(g.tools.POTION_HEAL, 0.0, 1.0), p.max_hp)
			b.ai_drunk += 1


## The end, told to the model, and the whole log kept.
func finish(end: String, summary: String) -> void:
	var f := FileAccess.open(dir.path_join("end.txt"), FileAccess.WRITE)
	f.store_string("END: %s\n%s\n" % [end, summary])
	f.close()
	var l := FileAccess.open(dir.path_join("log.txt"), FileAccess.WRITE)
	l.store_string("".join(log_lines))
	l.close()
