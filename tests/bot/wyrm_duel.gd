extends SceneTree
## The computer fights the Shale Wyrm in its own round, with whole weapons of one metal and the best armour the anvil
## makes, and says how long each fight took and what it cost. (The Bible: "tuned around full bronze".) Not a check: it
## measures. A line for each fight, then a table: the middle of the fights of each weapon.
##   godot --headless --path . --fixed-fps 60 -s tests/bot/wyrm_duel.gd -- [kinds=sword,bow] [metal=bronze] [each=3] [fair] [seed=424242] [heads=all] [meters=off] [armour=copper]
## It plays as somebody who knows the fight a little: it stays at its weapon's distance, steps out of the red rings and
## the acid and away from the head (and not always at once: SLOW_TO), dodges now and then, and uses its rune when ready.
## Without `fair` its health is filled up whenever it falls under half, so that every fight runs to its end.

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")
const Meters := preload("res://scripts/weapon/meters.gd")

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
		var sets := {"bronze": ["bronze_%s_helm" % w["kind"], "bronze_cuirass" if near else "bronze_scale_coat", "bronze_legplates" if near else "bronze_leggings"],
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
			await _frames(20)
			var r: Dictionary = await _duel(w["kind"])
			r["name"] = w["name"]
			r["kind"] = w["kind"]
			all.append(r)
			found.append(r)
			print("%-22s %s in %5.0f s, lost %4.0f health (%d hits) %s, used its rune %d times, dodged %d, wanted a dodge with none %d" % [w["name"], r["end"], r["time"], r["lost"], r["hits"], r["by"], r["runes"], r["dodges"], r["empty"]])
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
	while ticks < int(LIMIT * 60.0):
		ticks += 1
		if opt.has("crit"):
			p.weapon["crit"] = float(opt["crit"])
		_play(w, kind, ticks)
		await physics_frame
		if p.hp < last - 0.01:
			lost += last - p.hp
			hits += 1
			var how := "acid" if last - p.hp < 8.0 else ("breach" if w.mode == "burst" else "head")
			by[how] = roundi(float(by.get(how, 0)) + last - p.hp)
		if p.dodge_started != seen_dodge:
			seen_dodge = p.dodge_started
			dodges += 1
		if p.ability_used[0] != used:
			used = p.ability_used[0]
			runes += 1
		if p.is_down or fell_n > falls_at:
			end = "fell"
			break
		if potions >= 0 and p.hp > 0.0 and p.hp < p.max_hp * float(opt.get("drink_at", "0.4")) and hb.drink_wait <= 0.0 and hb.bag.count("potion") > 0:
			hb.bag.take("potion", 1)
			hb.drink_wait = g.tools.POTION_WAIT
			p.hp = minf(p.hp + p.max_hp * clampf(g.tools.POTION_HEAL, 0.0, 1.0), p.max_hp)
			drunk += 1
		if not is_instance_valid(w) or w.dead:
			end = "won"
			break
		if not d.fighting():
			end = "left it"
			break
		if not fair and p.hp < p.max_hp * 0.5:
			p.hp = p.max_hp
		last = p.hp
	_rest()
	await _frames(300)
	var left := 0.0
	if is_instance_valid(w) and not w.dead:
		left = float(w.hp) / maxf(float(w.max_hp), 1.0)
	return {"end": end, "time": ticks / 60.0, "lost": lost, "hits": hits, "runes": runes, "by": by, "dodges": dodges, "empty": empty,
		"potions": drunk, "wyrm_left": left}


func _rest() -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.ability_pressed[0] = false
	p.input.ability_held[0] = false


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
