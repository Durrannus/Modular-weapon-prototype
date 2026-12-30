extends SceneTree
## Measures what every rune is worth, the same way for each (point 39, Darren 29 December 2026: "whirlwind is way too
## much"): a plain iron weapon of the rune's kind, in the arena, against dummies that never die, move or shove, for
## WINDOW seconds of attacking without a pause, once with nothing fitted and once with the rune alone. An active
## rune is used whenever it is ready (a press, held to its end, or drawn and let go). What the rune is worth is the
## damage it adds in that time, counted in plain hits of the weapon, a minute. Once against one dummy close (the
## bow and staff: at mid range, 200), once against three side by side.
##   godot --headless --path . --fixed-fps 60 -s tools/rune_measure.gd -- [only=whirlwind,volley] [window=30] [out=/tmp/runes.json]
## Prints a table and writes it as json (rune: {kind, trigger, one, three, uses, hit}).

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const ArrowScript := preload("res://scripts/arrow.gd")

const BASE := {
	"sword": [["iron_broadsword", "wrapped_grip", "plain_pommel"], ""],
	"bow": [["iron_shortbow", "wrapped_bow_grip", "plain_string"], "iron_arrows"],
	"hammer": [["iron_maul", "bound_haft", "plain_weight"], ""],
	"staff": [["iron_apprentice", "carved_shaft", "plain_cap"], "iron_crystal"],
}
const HOME := Vector2(900, 560)
## Where the dummies stand, from the player: close, and at mid range. The first is the one aimed at; the crowd is five.
## Close, one stands behind the first and three round the player; at mid range they stand round the first. They
## stand still (a pack that walks in ends up all inside a sword's swing, and then no area rune adds anything).
## The sword and hammer are measured close; the bow and staff both ways, counted where the rune does best.
## Each enemy past the first counts a third (the Bible's rule): score = one + (crowd - one) / 3.
const NEAR := [Vector2(46, 0), Vector2(96, 8), Vector2(-30, 44), Vector2(-44, -20), Vector2(20, -50)]
const MID := [Vector2(200, 0), Vector2(250, 30), Vector2(180, 60), Vector2(230, -50), Vector2(160, -40)]

var m
var p
var made: Array = []
var window := 30.0
var only: Array = []
var out := "/tmp/runes.json"
var thread := ""        # thread=twice: every rune measured with that thread on it too (it stands in front of the rune)
var pack := false       # pack: the sword's runes as a player uses them in a pack (below, `_pack_bout`)
var also: Array = []    # also=shards: these runes are fitted too, after the one measured, and in the "nothing fitted" bout


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("window="):
			window = float(a.substr(7))
		elif a.begins_with("thread="):
			thread = a.substr(7)
		elif a.begins_with("out="):
			out = a.substr(4)
		elif a == "pack":
			pack = true
		elif a.begins_with("also="):
			also = Array(a.substr(5).split(","))
		elif a.begins_with("set="):
			# set=res://scripts/player.gd:WHIRLWIND_DAMAGE:0.9 (a static var tried at another number)
			var bits := a.substr(4).rsplit(":", true, 2)
			load(bits[0]).set(bits[1], float(bits[2]))
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


const CLOSE_IN := 45.0      # how fast the close crowd walks in

func _dummy(offset: Vector2, walks := false):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = HOME + offset
	m.world.add_child(e)
	e.max_hp = 5000000.0
	e.hp = 5000000.0
	e.speed = CLOSE_IN if walks else 0.0
	e.contact_damage = 0.0
	e.knock_resist = 0.0
	made.append(e)
	return e


func _clear() -> void:
	for e in made:
		if is_instance_valid(e):
			e.queue_free()
	made.clear()
	for c in p.get_parent().get_children():
		if c.get_script() == ArrowScript:
			c.queue_free()
	await _frames(2)


func _quiet() -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.ability_held = [false, false, false]
	p.input.ability_pressed = [false, false, false]
	p.input.stick_aim = Vector2.RIGHT


func _arm(kind: String, rune: String) -> void:
	await _clear()
	_quiet()
	var line := ([thread, rune, "", ""] if thread != "" else [rune, "", "", ""]) if rune != "" else ["", "", "", ""]
	for k in also.size():
		line[(2 if thread != "" else 1) + k] = also[k]
	var data: Array = (BASE[kind][0] as Array).duplicate()
	data.append(line)
	if BASE[kind][1] != "":
		data.append(BASE[kind][1])
	m.swap_weapon(0, kind)
	await _frames(3)
	m.builds[0].set_data(data)
	m.builds[0].changed.emit()
	await _frames(40)
	p._reset_combo()
	p.global_position = HOME
	p.reset_physics_interpolation()
	p.aim_dir = Vector2.RIGHT
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.hp = p.max_hp
	p.mana = SwingBuild.MANA
	await _frames(2)
	p.weapon["crit"] = 0.0


## Attacks for `window` seconds against `n` dummies; uses `rune` (an active) whenever it is ready. The damage done.
func _bout(kind: String, rune: String, n: int, far: bool) -> Dictionary:
	await _arm(kind, rune)
	var spots: Array = MID if far else NEAR
	var foes: Array = []
	for i in n:
		foes.append(_dummy(spots[i]))
	await _frames(5)
	var f: Dictionary = SwingBuild.FITTINGS.get(rune, {})
	var active := str(f.get("trigger", "")) == "active"
	var use := str(f.get("use", "press"))
	var uses := 0
	var frames := int(window * 60.0)
	var holding := 0       # frames left of a held or drawn rune
	var loose := 0         # frames the player is let be after a use (a leap or a pull carries them)
	var waiting := 0       # frames the attack has been let go to use the rune
	var was := float(p.ability_charge[0])
	for t in frames:
		if loose > 0:
			loose -= 1
		else:
			p.global_position = HOME
			p.velocity = Vector2.ZERO
		p.aim_dir = (foes[0].global_position - p.global_position).normalized()
		p.input.stick_aim = p.aim_dir
		p.hp = p.max_hp
		var attack := true
		p.input.ability_pressed = [false, false, false]
		if active:
			if holding > 0:
				holding -= 1
				attack = false
				if holding == 0:
					p.input.ability_held = [false, false, false]
					loose = 30
			elif float(p.ability_charge[0]) >= 1.0 and loose == 0:
				# Ready: let go of the attack (a player does: a drawn bow or a swing under way would take the press
				# for nothing) and press the rune until it goes, a second at most.
				attack = false
				waiting += 1
				p.input.ability_pressed = [waiting % 2 == 1, false, false]
				p.input.ability_held = [true, false, false]
				if use in ["hold", "charge"] and waiting == 1:
					# Held to its end, or drawn to the full and let go: once.
					uses += 1
					waiting = 0
					holding = int(((float(f.get("turns", 6)) * float(f.get("turn", 0.3)) + 0.2) if use == "hold" else SwingBuild.SNIPE_CHARGE + 0.05) * 60.0)
				elif waiting > 60:
					waiting = 0
		p.input.attack_held = attack
		p.input.attack_pressed = attack and t % 2 == 0
		await _frames(1)
		var now := float(p.ability_charge[0])
		if active and use == "press" and was >= 1.0 and now < 1.0:
			uses += 1
			waiting = 0
			loose = 90
			p.input.ability_held = [false, false, false]
		was = now
	_quiet()
	await _frames(90)     # what is still in flight lands
	var done := 0.0
	var each: Array = []
	for e in foes:
		done += e.max_hp - e.hp
		each.append(roundi(e.max_hp - e.hp))
	if OS.get_environment("MEASURE_EACH") != "":
		print("    %s %s %d: %s" % [kind, rune, n, str(each)])
	return {"done": done, "uses": uses, "hit": float(p.weapon.get("damage", 1.0))}


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	m.invincible = true
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(5)
	if pack:
		await _pack_table()
		quit(0)
		return
	var base := {}
	var table := {}
	for kind in BASE:
		var runes: Array = []
		for id in SwingBuild.FITTINGS:
			var f: Dictionary = SwingBuild.FITTINGS[id]
			if str(f.get("kind", "")) == "rune" and str(f.get("weapon", "")) == kind and (only.is_empty() or id in only):
				runes.append(id)
		if runes.is_empty():
			continue
		base[kind] = {}
		var ways: Array = [false] if kind in ["sword", "hammer"] else [false, true]
		for far in ways:
			base[kind][far] = {1: await _bout(kind, "", 1, far), 5: await _bout(kind, "", 5, far)}
		var hit: float = base[kind][false][1]["hit"]
		print("%s: a plain hit %.1f; with nothing fitted, close %.1f hits a minute on one" % [kind, hit,
			base[kind][false][1]["done"] / hit * 60.0 / window])
		for id in runes:
			var best := {}
			for far in ways:
				var one: Dictionary = await _bout(kind, id, 1, far)
				var three: Dictionary = await _bout(kind, id, 5, far)
				var row := {"kind": kind, "trigger": str(SwingBuild.FITTINGS[id].get("trigger", "")), "hit": hit,
					"one": (one["done"] - base[kind][far][1]["done"]) / hit * 60.0 / window,
					"three": (three["done"] - base[kind][far][5]["done"]) / hit * 60.0 / window,
					"uses": one["uses"], "far": far}
				row["score"] = float(row["one"]) + (float(row["three"]) - float(row["one"])) / 3.0
				print("  %-12s %-8s %-5s adds %6.1f hits a minute on one, %6.1f on five (%d uses): %6.1f" % [id, row["trigger"],
					"mid" if far else "close", row["one"], row["three"], row["uses"], row["score"]])
				if best.is_empty() or float(row["score"]) > float(best["score"]):
					best = row
			table[id] = best
	print("")
	print("score = on one + a third of what more enemies add: (one + (five - one) / 3), plain hits a minute")
	for id in table:
		var r: Dictionary = table[id]
		print("  %-12s %-7s %-8s %-5s %6.1f" % [id, r["kind"], r["trigger"], "mid" if r["far"] else "close", r["score"]])
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify({"window": window, "base": base, "runes": table}, "\t"))
	quit(0)


# --- IN A PACK (the Overseer, 30 December: measure Whirlwind as it is played) ---------------------------------------
## PACK dummies come from all sides and follow the player, who walks through them (a new way every PACK_TURN
## seconds), swings at the nearest without a pause and uses the rune whenever it is ready, walking on while it
## lasts. Scored by the same rule as the rest: the enemy hit hardest counts whole, every other a third.
const PACK := 8
const PACK_RING := 170.0
const PACK_TURN := 2.0
const PACK_WAYS := [Vector2(1, 0.3), Vector2(-0.4, 1), Vector2(-1, -0.2), Vector2(0.3, -1)]
const PACK_STEP := 0.6        # of each PACK_TURN the player walks this long (and all through a held rune)
const PACK_SPEED := 85.0      # the pack walks as the arena's slimes do


func _pack_bout(rune: String) -> float:
	await _arm("sword", rune)
	var foes: Array = []
	for i in PACK:
		var e = _dummy(Vector2.from_angle(TAU * i / PACK) * PACK_RING, true)
		e.speed = PACK_SPEED
		e.knock_resist = 0.5
		foes.append(e)
	await _frames(5)
	var holding := 0
	var uses := 0
	var was := float(p.ability_charge[0])
	for t in int(window * 60.0):
		p.hp = p.max_hp
		var way: Vector2 = PACK_WAYS[int(t / (PACK_TURN * 60.0)) % PACK_WAYS.size()]
		var stepping := fmod(float(t) / 60.0, PACK_TURN) < PACK_STEP
		p.input.move = way.normalized() if stepping else Vector2.ZERO
		if holding > 0:
			# Spinning, the player steers into the thick of the pack, as one does.
			var mid := Vector2.ZERO
			for e in foes:
				mid += e.global_position / float(foes.size())
			p.input.move = (mid - p.global_position).normalized() if mid.distance_to(p.global_position) > 20.0 else Vector2.ZERO
		var near = foes[0]
		for e in foes:
			if e.global_position.distance_to(p.global_position) < near.global_position.distance_to(p.global_position):
				near = e
		p.aim_dir = (near.global_position - p.global_position).normalized()
		p.input.stick_aim = p.aim_dir
		p.input.ability_pressed = [false, false, false]
		var attack := true
		if rune != "" and holding > 0:
			holding -= 1
			attack = false
			if holding == 0:
				p.input.ability_held = [false, false, false]
		elif rune != "" and float(p.ability_charge[0]) >= 1.0:
			attack = false
			p.input.ability_pressed = [true, false, false]
			p.input.ability_held = [true, false, false]
			var f: Dictionary = SwingBuild.FITTINGS[rune]
			var turns := float(p._abilities()[0].get("turns", f.get("turns", 6))) if not p._abilities().is_empty() else float(f.get("turns", 6))
			holding = int((turns * float(f.get("turn", 0.3)) + 0.2) * 60.0) if str(f.get("use", "")) == "hold" else 30
		p.input.attack_held = attack
		p.input.attack_pressed = attack and t % 2 == 0
		await _frames(1)
		if was >= 1.0 and float(p.ability_charge[0]) < 1.0:
			uses += 1
		was = float(p.ability_charge[0])
	_quiet()
	await _frames(60)
	var each: Array = []
	for e in foes:
		each.append(e.max_hp - e.hp)
	if OS.get_environment("MEASURE_EACH") != "":
		print("    pack %s: %d uses, %s" % [rune, uses, str(each.map(func(x): return roundi(x)))])
	each.sort()
	each.reverse()
	var score := 0.0
	for k in each.size():
		score += float(each[k]) * (1.0 if k == 0 else 1.0 / 3.0)
	return score


func _pack_table() -> void:
	var runes: Array = only if not only.is_empty() else ["whirlwind"]
	var base := await _pack_bout("")
	var hit := float(p.weapon.get("damage", 1.0))
	print("in a pack of %d (thread %s, also %s): a plain hit %.1f; with nothing fitted %.1f hits a minute by the rule" % [PACK, thread if thread != "" else "none", str(also), hit, base / hit * 60.0 / window])
	var table := {}
	for id in runes:
		var got := await _pack_bout(str(id))
		table[id] = (got - base) / hit * 60.0 / window
		print("  %-12s in a pack adds %6.1f" % [id, table[id]])
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify({"window": window, "pack": PACK, "thread": thread, "runes": table}, "\t"))
