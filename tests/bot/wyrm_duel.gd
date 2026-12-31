extends SceneTree
## The computer fights the Shale Wyrm in its own round, with whole weapons of one metal and the best armour the anvil
## makes, and says how long each fight took and what it cost. (The Bible: "tuned around full bronze".) Not a check: it
## measures. A line for each fight, then a table: the middle of the fights of each weapon.
##   godot --headless --path . --fixed-fps 60 -s tests/bot/wyrm_duel.gd -- [kinds=sword,bow] [metal=bronze] [each=3] [fair] [seed=424242] [heads=all] [meters=off] [armour=copper] [why=1]
## (`why=1`: a hit by its head is counted by what the Wyrm was doing then.)
## It plays as somebody who knows the fight a little: it stays at its weapon's distance, steps out of the cracks, the
## gobs' shadows, the acid and the way of its moving rings, and away from the head (and not always at once: SLOW_TO), dodges now and then, and uses its rune when ready.
## Without `fair` its health is filled up whenever it falls under half, so that every fight runs to its end.

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const PerkWatch := preload("res://tests/bot/perk_watch.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const AiMind := preload("res://tests/bot/ai_mind.gd")
const WyrmFx := preload("res://scripts/foes/wyrm_fx.gd")

## For the AI player (ai_mind.gd asks these of whoever runs the fight).
const WINDUPS := ["crack", "tell", "to_spit", "rise", "to_weave"]
const STRIKES := {"burst": 0.0, "weave": 0.0, "follow": 0.0}
var weapon_label := ""
var ai_drunk := 0
var ai_fights := 0
var pad = null
var cur_w = null


func _boss_node():
	return cur_w


## The AI keeps inside the round: walking out of it ends the fight.
func ai_home() -> Array:
	return [g.deep.home, g.deep.IN * 32.0]


func ai_hidden(e) -> bool:
	return e == cur_w and is_instance_valid(e) and float(e._at(e.gone).z) <= -8.0


func ai_dangers(at: Vector2) -> Array:
	var out: Array = []
	if cur_w == null or not is_instance_valid(cur_w):
		return out
	for m in cur_w.marks:
		if not is_instance_valid(m):
			continue
		var d: Vector2 = m.global_position - at
		if "reach" in m:
			out.append("red ring on the floor %.1f tiles %s of you, %.1f tiles across (something lands there)" % [d.length() / 32.0, AiMind.compass(d), float(m.reach) * 2.0 / 32.0])
		else:
			out.append("the floor is cracking %.1f tiles %s of you (it bursts up there)" % [d.length() / 32.0, AiMind.compass(d)])
	return out


## The AI's controller in this fight: the same calls as tests/bot/pad.gd, put straight into the player's input.
class Keys:
	var p
	var held := {}
	func _init(player) -> void:
		p = player
	func step() -> void:
		p.input.attack_pressed = false
		p.input.dash_pressed = false
		p.input.ability_pressed[0] = false
	func walk(v: Vector2) -> void:
		p.input.move = v.limit_length(1.0)
	func aim(v: Vector2) -> void:
		if v.length() > 0.01:
			p.input.stick_aim = v.normalized()
	func hold(b) -> void:
		var first := not held.has(b)
		held[b] = true
		if b == JOY_BUTTON_X:
			p.input.attack_held = true
			if first:
				p.input.attack_pressed = true
		elif b == JOY_BUTTON_A:
			if first:
				p.input.dash_pressed = true
		elif b == JOY_BUTTON_RIGHT_SHOULDER:
			p.input.ability_held[0] = true
			if first:
				p.input.ability_pressed[0] = true
	func release(b) -> void:
		held.erase(b)
		if b == JOY_BUTTON_X:
			p.input.attack_held = false
		elif b == JOY_BUTTON_RIGHT_SHOULDER:
			p.input.ability_held[0] = false

const REACH := {"sword": [30.0, 56.0, 78.0], "hammer": [30.0, 58.0, 82.0], "bow": [120.0, 190.0, 300.0], "staff": [110.0, 170.0, 270.0]}
const SLOW_TO := 0.35                # seconds before it minds a warning
const LIMIT := 400.0

var opt := {"kinds": "sword,bow,hammer,staff", "metal": "bronze", "each": "3", "seed": "424242", "heads": "first", "armour": "bronze"}
var fair := false
var found: Array = []
var fell_n := 0
var g
var p
var minded := {}
var dodged := -99
var dodges := 0
var empty := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "fair":
			fair = true
		elif a.contains("="):
			opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	if opt.has("set"):          # lab numbers first: set=wyrm:HP=600,player:DODGE_REFILL=8
		var lab = load("res://scripts/lab.gd")
		lab.setup()
		for one in opt["set"].split(",", false):
			var at: String = one.get_slice("=", 0)
			if lab.by_id.has(at):
				lab.set_value(at, float(one.get_slice("=", 1)), false)
				print("set %s = %s" % [at, one.get_slice("=", 1)])
			else:
				print("THE LAB HAS NO NUMBER " + at)
	if opt.has("refill"):
		load("res://scripts/player.gd").DODGE_REFILL = float(opt["refill"])
	if opt.get("meters", "") == "off":
		Meters.FOCUS_PACE = 0.0
		Meters.FORCE_BLOW = 1.0
	Save.root = "user://scratch_wyrm_duel%d" % OS.get_process_id()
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
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(10)
	p = g.players[0]
	p.knocked_out.connect(func(_q): fell_n += 1)
	var dbg = Debug.new(g)
	var rows: Array = []
	for w in Debug.test_weapons():
		if opt.has("names"):
			if not opt["names"].split(";").has(w["name"]):
				continue
		elif not opt["kinds"].split(",").has(w["kind"]) or w["source"] != "made" or w["metal"] != opt["metal"]:
			continue
		if opt["heads"] == "first" and not opt.has("names") and rows.any(func(r): return r["kind"] == w["kind"]):
			continue
		var near: bool = w["kind"] in ["sword", "hammer"]
		var sets := {"bronze": ["bronze_%s_helm" % w["kind"], "bronze_cuirass", "bronze_legplates"],
			"iron": ["iron_%s_helm" % w["kind"], "iron_cuirass", "iron_legplates"],
			"copper": ["copper_helm", "copper_mail", "copper_boots"], "tin": ["tin_helm", "tin_mail", "tin_boots"],
			"scrap": ["scrap_helm", "scrap_jerkin", "scrap_boots"], "none": []}
		for slot in ["head", "body", "legs"]:
			g.gear.take_off(0, slot)
		for id in sets[opt["armour"]]:
			dbg.give(0, id)
			g.gear.put_on(0, id)
		print("in %s armour, defence %d" % [opt["armour"], int(g.gear.defence(0))])
		var all: Array = []
		for k in int(opt["each"]):
			seed(1000 + k * 77 + int(opt.get("seed_add", "0")))
			dbg.equip(0, w["data"])
			weapon_label = "%s (%s)" % [w["name"], {"sword": "close up, sword", "hammer": "close up, hammer", "bow": "from range, bow: shots", "staff": "from range, staff: bolts, uses mana"}.get(str(w["kind"]), str(w["kind"]))]
			await _frames(20)
			var r: Dictionary = await _duel(w["kind"])
			r["name"] = w["name"]
			r["kind"] = w["kind"]
			all.append(r)
			found.append(r)
			print("%-22s %s in %5.0f s, lost %4.0f health (%d hits) %s, the Wyrm had %d%% left, used its rune %d times, dodged %d, wanted a dodge with none %d" % [w["name"], r["end"], r["time"], r["lost"], r["hits"], r["by"], roundi(float(r["wyrm_left"]) * 100.0), r["runes"], r["dodges"], r["empty"]])
		rows.append({"kind": w["kind"], "name": w["name"], "all": all})
	if opt.has("out"):
		var f := FileAccess.open(opt["out"], FileAccess.WRITE)
		f.store_string(JSON.stringify(found, "\t"))
		f.close()
	print("")
	for r in rows:
		var t: Array = r["all"].map(func(x): return x["time"])
		var l: Array = r["all"].map(func(x): return x["lost"])
		t.sort()
		l.sort()
		print("MIDDLE  %-22s %4.0f s  %4.0f health of %.0f  won %d of %d" % [r["name"], t[t.size() / 2], l[l.size() / 2], p.max_hp, r["all"].filter(func(x): return x["end"] == "won").size(), r["all"].size()])
	quit()


func _duel(kind: String) -> Dictionary:
	var d = g.deep
	if d.fighting():
		g.end_boss("wyrm")
		await _frames(120)
	d.beaten = false
	d._go_to("asleep")
	p.unhurt = false
	g.start_boss("wyrm")
	while d.stage == "stirring":
		await _frames(1)
	var w = d.wyrm
	p.global_position += Vector2(randf_range(-110, 110), randf_range(-120, 20))     # (no two fights start the same)
	var lost := 0.0
	var hits := 0
	var runes := 0
	var last: float = p.hp
	var end := "ran out of time"
	var ticks := 0
	minded = {}
	dodged = -99
	dodges = 0
	empty = 0
	var seen_dodge: float = p.dodge_started
	var by := {}                         # what it lost its health to
	var potions := int(opt.get("potions", "-1"))
	var drunk := 0
	var hb = g.tools.hands[0]
	if potions >= 0:
		hb.bag.take("potion", hb.bag.count("potion"))
		if potions > 0:
			hb.bag.add("potion", potions)
		hb.drink_wait = 0.0
	var falls_at := fell_n
	var used: float = p.ability_used[0]
	cur_w = w
	var ai = null
	var ai_took := 0.0
	var ai_how := ""
	var ai_dealt := 0.0
	var w_hp: float = w.hp
	PerkWatch.give(g)
	var blows := PerkWatch.Blows.new(self, g)
	if OS.get_environment("BOT_STYLE") == "ai":
		ai_fights += 1
		var base := OS.get_environment("AI_DIR")
		OS.set_environment("AI_DIR", base.path_join("fight_%d" % ai_fights))
		ai = AiMind.new(self)
		OS.set_environment("AI_DIR", base)
		pad = Keys.new(p)
		ai_drunk = 0
		potions = -1 if potions < 0 else potions
	while ticks < int(LIMIT * 60.0):
		ticks += 1
		if opt.has("crit"):
			p.weapon["crit"] = float(opt["crit"])
		if ai != null:
			pad.step()
			var seen: Array = [w]
			var parts: Array = []
			for q in w.parts:
				if is_instance_valid(q) and not q.immune and q.is_in_group("enemies"):
					parts.append(q)
			parts.sort_custom(func(x, y): return x.global_position.distance_to(p.global_position) < y.global_position.distance_to(p.global_position))
			seen.append_array(parts.slice(0, 3))
			if is_instance_valid(w) and not w.dead:
				ai_dealt = maxf(w_hp - float(w.hp), 0.0)
				w_hp = float(w.hp)
			if ai.tick(p, g, seen, ticks / 60.0, 1.0 / 60.0, REACH[kind], ai_took, ai_dealt, ai_how):
				end = "ai_quit"
				break
			var off: Vector2 = p.global_position - g.deep.home
			if off.length() > (g.deep.IN - 2.0) * 32.0 and p.input.move.dot(off) > 0.0:
				# (the pit's edge: no step further out; the fight is lost past it)
				var o := off.normalized()
				p.input.move = p.input.move - o * p.input.move.dot(o) - o * 0.4
			ai_took = 0.0
		else:
			_play(w, kind, ticks)
		var landing := _gob_lands()
		await physics_frame
		if p.hp < last - 0.01:
			lost += last - p.hp
			hits += 1
			var how := _what_hit(w, landing)
			by[how] = roundi(float(by.get(how, 0)) + last - p.hp)
			ai_took += last - p.hp
			ai_how = {"gob": "a gob of acid landing on you", "pool": "acid on the floor", "breach": "its burst from under the floor",
				"head": "its head running into you", "ring": "its body running into you", "tail": "its tail running into you"}.get(how, how)
		if p.dodge_started != seen_dodge:
			seen_dodge = p.dodge_started
			dodges += 1
		if p.ability_used[0] != used:
			used = p.ability_used[0]
			runes += 1
		if p.is_down or fell_n > falls_at:
			end = "fell"
			break
		if ai == null and potions >= 0 and p.hp > 0.0 and p.hp < p.max_hp * float(opt.get("drink_at", "0.4")) and hb.drink_wait <= 0.0 and hb.bag.count("potion") > 0:
			hb.bag.take("potion", 1)
			hb.drink_wait = g.tools.POTION_WAIT
			p.hp = minf(p.hp + p.max_hp * clampf(g.tools.POTION_HEAL, 0.0, 1.0), p.max_hp)
			drunk += 1
		if not is_instance_valid(w) or w.dead:
			end = "won"
			break
		if not d.fighting():
			end = "left it (%.1f tiles from the middle, down %s, wyrm there %s, stage %s)" % [p.global_position.distance_to(d.home) / 32.0, p.is_down, is_instance_valid(w), d.stage]
			break
		if not fair and p.hp < p.max_hp * 0.5:
			p.hp = p.max_hp
		last = p.hp
	if ai != null:
		drunk += ai_drunk
		pad.release(JOY_BUTTON_X)
		pad.release(JOY_BUTTON_RIGHT_SHOULDER)
		ai.finish(end, "after %.0f s; you took %.0f in all; %d potions drunk" % [ticks / 60.0, lost, drunk])
	var left := 0.0
	if is_instance_valid(w) and not w.dead:
		left = float(w.hp) / maxf(float(w.max_hp), 1.0)
	_rest()
	await _frames(300)
	return {"end": end, "time": ticks / 60.0, "lost": lost, "hits": hits, "runes": runes, "by": by, "dodges": dodges, "empty": empty,
		"potions": drunk, "wyrm_left": left, "blows": blows.stop(), "perks": PerkWatch.Perks.clean(g.levels.perks[0]) if g.levels.perks.size() > 0 else []}


func _rest() -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.ability_pressed[0] = false
	p.input.ability_held[0] = false


## Is a gob about to land on the player this tick? (Asked before the tick: a gob is gone once it has landed.)
func _gob_lands() -> bool:
	for q in get_nodes_in_group("acid_gobs"):
		if q.to != Vector2.INF and q.t + 1.5 / 60.0 >= q.wait + q.fall and p.global_position.distance_to(q.to - Vector2(0, WyrmFx.SORT)) < WyrmFx.Blob.REACH + 2.0:
			return true
	return false


## What took the health it lost this tick: a gob, the burst, its head, a ring or its tail, or acid on the floor.
func _what_hit(w, landing: bool) -> String:
	if landing:
		return "gob"
	if w.mode == "burst":
		return "breach"
	var on = w._runs_into(p.global_position + Vector2(0, 8))
	if on == w:
		return "head" if opt.get("why", "") == "" else "head while " + str(w.mode)
	if on != null:
		return "tail" if on.look == "tail" else "ring"
	for q in get_nodes_in_group("acid_pools"):
		if q.global_position.distance_to(p.global_position + Vector2(0, 8)) < 46.0:
			return "pool"
	return "other"


## Has it had time to see this?
func _minds(what, now: int) -> bool:
	if not minded.has(what):
		minded[what] = now
	return now - int(minded[what]) >= int(SLOW_TO * 60.0)


func _play(w, kind: String, i: int) -> void:
	_rest()
	var me: Vector2 = p.global_position + Vector2(0, 8)
	var keep: Array = REACH[kind]
	var go := Vector2.ZERO
	var best = null
	for q in [w] + w.parts:
		if is_instance_valid(q) and not q.immune and (best == null or q.foot.distance_to(me) < best.foot.distance_to(me)):
			best = q
	if best != null:
		var to: Vector2 = best.global_position - p.global_position
		var far := to.length()
		p.input.stick_aim = to.normalized()
		if far > keep[1]:
			go = to.normalized()
		elif far < keep[0]:
			go = -to.normalized()
		else:
			go = to.normalized().orthogonal() * 0.3
		if far < keep[2]:
			p.input.attack_pressed = i % 8 == 0
			p.input.attack_held = i % 8 < 3
			if p.ability_ready(0):
				p.input.ability_pressed[0] = true
			p.input.ability_held[0] = true
	elif me.distance_to(w.home) > 120.0:
		go = (w.home - me).normalized() * 0.7            # (nothing to hit: back towards the middle)
	var danger := false
	if not w.immune and w.foot.distance_to(me) < (180.0 if w.dir.dot((me - w.foot).normalized()) > 0.8 else 95.0) and w.mode in ["weave", "burst", "off"] and w.dir.dot(me - w.foot) > -10.0:
		# (`sees=tells`: the head under the floor is seen only once it is up or a crack shows where it comes.)
		var hidden: bool = opt.get("sees", "") == "tells" and w.mode == "weave" and float(w._at(w.gone).z) <= -8.0
		if hidden:
			for m in w.marks:
				if is_instance_valid(m) and not ("reach" in m) and m.global_position.distance_to(me) < 120.0:
					hidden = false
		if not hidden and _minds("head%d.%d" % [w.step, w.hops], i):
			var side: Vector2 = w.dir.orthogonal()
			go = side if side.dot(me - w.foot) >= 0.0 else -side
			danger = w.foot.distance_to(me) < 80.0
	for m in w.marks:
		if is_instance_valid(m) and "reach" in m and m.global_position.distance_to(me) < m.reach + 22.0 and _minds(m.get_instance_id(), i):
			go += (me - m.global_position).normalized() * 1.6 if me.distance_to(m.global_position) > 2.0 else Vector2.RIGHT * 1.6
			danger = danger or m.reach > 40.0
	for q in get_nodes_in_group("acid_pools"):
		if q.global_position.distance_to(me) < 46.0 and _minds(q.get_instance_id(), i):
			go += (me - q.global_position).normalized() * 1.4
	# (A gob's shadow: it comes down where the player stood when the shadow showed, so stepping off is enough.)
	for q in get_nodes_in_group("acid_gobs"):
		if q.to == Vector2.INF:
			continue
		var c: Vector2 = q.to - Vector2(0, WyrmFx.SORT)
		var dd: float = c.distance_to(p.global_position)
		if dd < WyrmFx.Blob.REACH + 14.0 and _minds(q.get_instance_id(), i):
			go += ((p.global_position - c) / dd if dd > 1.0 else Vector2.RIGHT) * 1.8
	# (A ring of its body that is up and moving, about to run into the player: step back off its way.)
	if w.mode in ["to_weave", "weave", "burst", "off", "under", "rise", "to_spit", "follow"]:
		for q in w.parts:
			if not is_instance_valid(q) or q.z < -6.0 or q.z > 40.0:
				continue
			var dd: float = q.foot.distance_to(me)
			if dd < float(q.radius) + float(w.BODY_MORE) + 14.0 and _minds("ring%d.%d.%d" % [q.get_instance_id(), w.step, w.hops], i):
				go += ((me - q.foot) / dd if dd > 1.0 else Vector2.RIGHT) * 1.2
	p.input.move = go.limit_length(1.0)
	# (In real danger it lets go of everything and dodges, but not more often than about once a second.)
	if danger and opt.get("style", "") == "careful":
		# (The careful way: walk out; the dodge only when the head is all but on you.)
		danger = (w.foot.distance_to(me) < 45.0 and w.mode in ["weave", "burst", "off"])
		for m in w.marks:
			if is_instance_valid(m) and "reach" in m and m.global_position.distance_to(me) < m.reach * 0.6 and m.reach > 40.0:
				danger = true
	if danger:
		p.input.attack_held = false
		p.input.attack_pressed = false
		if i - dodged > 55:
			dodged = i
			if p.dodge_charges <= 0:
				empty += 1
			p.input.dash_pressed = true
