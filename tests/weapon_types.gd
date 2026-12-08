extends SceneTree
## Checks for version 101 (fix list items 15 and 16), run in the real arena with a scripted player: the head types set
## on 24 November (the recurve and the Hunter's bow, the spiked hammer and the sledge, the wand, rod and orb staff heads),
## the storm head kept for the lab only, the arrowheads and the crystals' cuts, and the small costs on the end parts.
## Every head type does what its weapon's first head does a second, within a tenth.
##   godot --headless --path . --fixed-fps 60 -s tests/weapon_types.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Player := preload("res://scripts/player.gd")
const Art := preload("res://scripts/art.gd")
const Forge := preload("res://scripts/ui/swing_forge.gd")
const Lab := preload("res://scripts/lab.gd")

var m
var p
var fails := 0


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _near(a: float, b: float, d := 0.001) -> bool:
	return absf(a - b) <= d


## A slime that stands where it's put and can't be killed.
func _slime(offset: Vector2):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 500000.0
	e.hp = 500000.0
	e.speed = 0.0
	e.contact_damage = 0.0
	e.knock_resist = 0.0
	return e


func _lost(e) -> float:
	return e.max_hp - e.hp


func _arrows() -> Array:
	var out: Array = []
	for a in get_nodes_in_group("arrows"):
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			out.append(a)
	return out


func _still() -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.stick_aim = Vector2.RIGHT
	p._reset_combo()
	await _frames(100)
	p._reset_combo()
	p.weapon["crit"] = 0.0


## Damage a second of a chain made with the chain's moves at the shape's numbers, the way the shapes were made:
## (each move's power, times its arrows) x damage x speed / (each move's time).
func _chain_rate(chain: Array, damage: float, speed: float) -> float:
	var power := 0.0
	var time := 0.0
	for mv in chain:
		var info: Dictionary = Player.MOVES[mv]
		power += float(info["power"]) * float(info.get("arrows", 1))
		time += float(info["time"])
	return power * damage * speed / time


## Presses attack once and lets go at once: one move of the chain.
func _tap() -> void:
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(1)
	p.input.attack_held = false


## Plays the chain up to step `upto` (0-based) with taps, then holds the attack for step `upto`, `held` frames past the
## start of that step. Waits until the step has ended.
func _chain_to(upto: int, held: int) -> void:
	p._reset_combo()
	for i in upto:
		await _tap()
		for f in 200:
			await _frames(1)
			if p.current_step < 0:
				break
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(held)
	p.input.attack_held = false
	for f in 300:
		await _frames(1)
		if p.current_step < 0:
			break
	await _frames(40)


func _use(kind: String, data: Array) -> void:
	m.swap_weapon(0, kind)
	await _frames(2)
	m.build.set_data(data)
	m.build.changed.emit()
	await _frames(2)


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	m.min_hp = 100.0
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(5)
	p.auto_respawn = true
	var home := Vector2(900, 560)
	p.global_position = home
	p.reset_physics_interpolation()
	await _frames(2)

	# --- The head types: their chains, their moves, their numbers ------------------------------
	var shortbow := _chain_rate(SwingBuild.BOW_SHAPES["shortbow"]["chain"], 1.0, 1.0)
	for shape in ["recurve", "hunters"]:
		var s: Dictionary = SwingBuild.BOW_SHAPES[shape]
		var r := _chain_rate(s["chain"], float(s["damage"]), float(s["speed"]))
		_check(absf(r / shortbow - 1.0) < 0.1, "a %s bow does %.2f of a shortbow's a second, let go at once (within a tenth)" % [s["name"], r / shortbow])
	var maul: Dictionary = SwingBuild.HAMMER_SHAPES["maul"]
	var maul_rate := _chain_rate(maul["chain"], float(maul["damage"]), float(maul["speed"]))
	for shape in ["spiked", "sledge"]:
		var s: Dictionary = SwingBuild.HAMMER_SHAPES[shape]
		var r := _chain_rate(s["chain"], float(s["damage"]), float(s["speed"]))
		_check(absf(r / maul_rate - 1.0) < 0.1, "a %s head does %.2f of a maul's a second, let go at once (within a tenth)" % [s["name"], r / maul_rate])
	var appr: Dictionary = SwingBuild.STAFF_SHAPES["apprentice"]
	var appr_rate := _chain_rate(appr["chain"], 1.0, 1.0)
	for shape in ["wand", "rod", "orb"]:
		var s: Dictionary = SwingBuild.STAFF_SHAPES[shape]
		var r := _chain_rate(s["chain"], float(s["damage"]), float(s["speed"]))
		_check(s["chain"] == ["bolt", "bolt", "bolt"] and absf(r / appr_rate - 1.0) < 0.1, "a %s head casts three bolts and does %.2f of an apprentice head's a second" % [s["name"], r / appr_rate])
	_check(float(SwingBuild.STAFF_SHAPES["wand"]["speed"]) > 1.3 and float(SwingBuild.STAFF_SHAPES["wand"]["range"]) < 1.0 and float(SwingBuild.STAFF_SHAPES["wand"]["size"]) < 1.0, "the wand is fast, short and small")
	_check(float(SwingBuild.STAFF_SHAPES["rod"]["speed"]) < 1.0 and float(SwingBuild.STAFF_SHAPES["rod"]["range"]) > 1.3, "the rod is slower and reaches far")
	_check(float(SwingBuild.STAFF_SHAPES["orb"]["speed"]) < 0.7 and float(SwingBuild.STAFF_SHAPES["orb"]["size"]) > 1.5, "the orb is slow, with a big splash")
	for table in [SwingBuild.BOW_SHAPES, SwingBuild.HAMMER_SHAPES, SwingBuild.STAFF_SHAPES]:
		for shape in table:
			for mv in table[shape]["chain"]:
				_check(Player.MOVES.has(mv) and SwingBuild.MOVE_NAMES.has(mv), "%s: its %s is a move with a name (%s)" % [table[shape]["name"], mv, SwingBuild.MOVE_NAMES.get(mv, "?")])

	# --- The storm head: in the lab, not in the forge -------------------------------------------
	_check(SwingBuild.STAFF_HEADS.has("iron_storm") and not "iron_storm" in SwingBuild.STAFF_HEAD_ORDER and not "iron_storm" in Forge.ALL_STAFF_HEADS, "the storm head is still a part (an old save keeps it) but the forge never offers it")
	Lab.setup()
	_check(Lab.by_id.has("build:STAFF_SHAPES/storm/damage"), "its numbers are still in the lab")

	# --- Every new part has a picture, its own or a stand-in's ----------------------------------
	var lent := {"swing/bow/limbs": ["iron_recurve", "iron_hunters"], "swing/hammer/heads": ["iron_spiked", "iron_sledge"],
		"swing/staff/heads": ["iron_wand", "iron_rod", "iron_orb"], "swing/staff/crystals": ["iron_cluster", "iron_shard", "iron_spike", "iron_ring"],
		"swing/bow/arrows": ["iron_broadhead", "iron_bodkin", "iron_fletched", "iron_barbed"]}
	for dir in lent:
		for id in lent[dir]:
			var whats: Array = ["hand", "icon"]
			if dir.ends_with("arrows"):
				whats = ["fly", "stuck", "icon", "forge"]
			var all := true
			for what in whats:
				all = all and Art.texture("%s/%s_%s.png" % [dir, id, what]) != null
			_check(all, "%s has its pictures (%s)" % [id, ", ".join(whats)])
	_check(Art.json("swing/bow/bow.json")["limbs"].has("iron_recurve") and Art.json("swing/hammer/hammer.json")["heads"].has("iron_sledge") and Art.json("swing/staff/staff.json")["crystals"].has("iron_ring"),
		"and the art books know where on it things go (lent from the part it stands in for)")
	_check(Art.stand_in("swing/bow/limbs/iron_shortbow_hand.png") == "" and Art.stand_in("swing/bow/limbs/iron_recurve_hand.png") == "" and Art.stand_in("swing/bow/limbs/goatsinew_limbs_hand.png") == "", "(a part with its own pictures borrows none: since version 107 every part has its own)")

	# --- The arrowheads and the crystals' cuts --------------------------------------------------
	var b = SwingBuild.new()
	b.set_data(["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	var plain: Dictionary = b.compute()
	b.set_arrows("iron_broadhead")
	var broad: Dictionary = b.compute()
	_check(_near(float(broad["damage"]), float(plain["damage"]) * 1.1) and _near(float(broad["range"]), float(plain["range"]) * 0.7), "broadhead arrows: 10%% more damage, 30%% shorter (%.2f, %d px)" % [broad["damage"], roundi(broad["range"])])
	b.set_arrows("iron_bodkin")
	var bod: Dictionary = b.compute()
	_check(int(bod["pierce"]) == 1 and _near(float(bod["damage"]), float(plain["damage"]) * 0.9), "bodkin arrows go through one enemy, 10% less damage")
	b.set_arrows("iron_fletched")
	var fl: Dictionary = b.compute()
	_check(_near(float(fl["range"]), float(plain["range"]) * 1.3) and _near(float(fl["flight"]), float(plain["flight"]) * 1.25) and _near(float(fl["damage"]), float(plain["damage"]) * 0.9), "fletched arrows fly further and faster, 10% less damage")
	b.set_arrows("iron_barbed")
	var barb: Dictionary = b.compute()
	_check(float(barb["slow"]) > 0.0 and float(barb["slow_time"]) > 0.0 and _near(float(barb["damage"]), float(plain["damage"]) * 0.9), "barbed arrows slow what they hit, 10% less damage")
	for t in SwingBuild.ARROW_TYPES:
		var ty: Dictionary = SwingBuild.ARROW_TYPES[t]
		var ds := float(ty.get("damage", 1.0)) * float(ty.get("speed", 1.0))
		_check(absf(ds - 1.0) <= 0.1 + 0.0001, "%s arrowheads: damage x speed %.2f of plain (within a tenth)" % [ty["name"], ds])
	var st = SwingBuild.new()
	st.set_data(["iron_apprentice", "carved_shaft", "plain_cap", ["nova", "lance", "spectre", "chain"], "iron_crystal"])
	var point: Dictionary = st.compute()
	st.set_arrows("iron_cluster")
	var cl: Dictionary = st.compute()
	var cut: Dictionary = SwingBuild.CRYSTAL_TYPES
	_check(_near(float(cl["damage"]), float(point["damage"]) * float(cut["cluster"]["damage"])) and float(cut["cluster"]["damage"]) > 1.3 and _near(float(cl["speed"]), float(point["speed"]) * 0.75) and float(cl["flight"]) < float(point["flight"]), "a cluster crystal: about a third more damage, slower casts and bolts")
	st.set_arrows("iron_shard")
	var sh: Dictionary = st.compute()
	_check(_near(float(sh["damage"]), float(point["damage"]) * 0.75) and _near(float(sh["speed"]), float(point["speed"]) * float(cut["shard"]["speed"])) and float(cut["shard"]["speed"]) > 1.3, "a shard crystal: a quarter less damage, casts about a third quicker")
	st.set_arrows("iron_spike")
	_check(int(st.compute()["pierce"]) == 1, "a spike crystal's bolts go through one enemy")
	st.set_arrows("iron_ring")
	var ring: Dictionary = st.compute()
	var cheaper := true
	for i in ring["abilities"].size():
		if ring["abilities"][i].is_empty():
			continue
		cheaper = cheaper and _near(float(ring["abilities"][i]["mana"]), float(point["abilities"][i]["mana"]) * float(cut["ring"]["rune_mana"]))
	_check(cheaper and float(ring["rune_mana"]) < 0.7 and _near(float(ring["damage"]), float(point["damage"]) * 0.9), "a ring crystal: the runes cost a third less, 10% less damage")
	for t in SwingBuild.CRYSTAL_TYPES:
		var ty: Dictionary = SwingBuild.CRYSTAL_TYPES[t]
		var ds := float(ty.get("damage", 1.0)) * float(ty.get("speed", 1.0))
		_check(absf(ds - 1.0) <= 0.1 + 0.0001, "%s crystals: damage x speed %.2f of a point (within a tenth)" % [ty["name"], ds])
	for id in SwingBuild.CRYSTALS:
		_check(SwingBuild.shot_desc("staff", id) != "", "%s says what it does" % SwingBuild.CRYSTALS[id]["name"])
	for id in SwingBuild.ARROWS:
		_check(SwingBuild.shot_desc("bow", id) != "", "%s say what they do" % SwingBuild.ARROWS[id]["name"])

	# --- The end parts' small costs ---------------------------------------------------------------
	var sw = SwingBuild.new()
	sw.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["", "", "", ""]])
	var bare: Dictionary = sw.compute()
	for kind in ["sword", "bow", "hammer", "staff"]:
		var butts: Dictionary = SwingBuild.butts_of(kind)
		for id in butts:
			var e: Dictionary = butts[id]
			if SwingBuild.rarity(id) != "":
				continue  # a found part keeps the Weapon Parts doc's own good and bad (version 105)
			var gives := float(e.get("crit", 0.0)) > 0.0 or float(e.get("crit_damage", 0.0)) > 0.0 or float(e.get("speed", 0.0)) > 0.0
			var costs := float(e.get("damage", 0.0)) < 0.0 or float(e.get("speed", 0.0)) < 0.0
			_check(gives == costs, "%s: %s" % [e["name"], e["desc"]])
	sw.set_pommel("light_pommel")
	var light: Dictionary = sw.compute()
	_check(_near(float(light["speed"]), float(bare["speed"]) * 1.1) and _near(float(light["damage"]), float(bare["damage"]) * 0.95), "a light pommel: 10% quicker swings, 5% less damage")
	sw.set_pommel("heavy_pommel")
	var heavy: Dictionary = sw.compute()
	_check(_near(float(heavy["speed"]), float(bare["speed"]) * 0.98) and float(heavy["crit_damage"]) > float(bare["crit_damage"]), "a heavy pommel: more crit damage, 2% slower swings")

	# --- The recurve: two arrows at once ----------------------------------------------------------
	await _use("bow", ["iron_recurve", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	await _still()
	var chain: Array = []
	for s in p.weapon["steps"]:
		chain.append(s["move"])
	_check(chain == ["quick_shot", "quick_shot", "double_shot"], "a recurve's chain: shot, shot, double shot")
	p._reset_combo()
	p.step_index = 2
	var before := _arrows().size()
	await _tap()
	var most := 0
	for f in 60:
		await _frames(1)
		most = maxi(most, _arrows().size() - before)
	_check(most == 2, "the double shot looses two arrows at once (%d)" % most)
	await _still()
	var post = _slime(Vector2(60, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	await _tap()
	await _frames(80)
	var arrow_hit := 7.0 * SwingBuild.BOW_DAMAGE
	_check(_near(_lost(post), arrow_hit * 2.0 * float(Player.MOVES["double_shot"]["power"]), 0.01), "close up both land: 2 x %.2f (%.2f)" % [arrow_hit * float(Player.MOVES["double_shot"]["power"]), _lost(post)])
	post.queue_free()
	await _still()

	# --- The Hunter's bow: hold to draw the last arrow ---------------------------------------------
	await _use("bow", ["iron_hunters", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	await _still()
	chain = []
	for s in p.weapon["steps"]:
		chain.append(s["move"])
	_check(chain == ["quick_shot", "heavy_shot", "held_shot"], "a Hunter's chain: shot, heavy shot, drawn shot")
	post = _slime(Vector2(120, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	# (Plus the new look's lead-in, the approved wind-up shown first: version 117.)
	var wind: float = float(Player.MOVES["held_shot"]["windup"]) / float(p.weapon["speed"]) + p.step_lead
	await _frames(int(wind * 60.0) + 15)
	_check(p.hit_time >= 0.0 and _arrows().is_empty() and p.hold_t > 0.0, "held, the arrow waits on the string past its wind-up")
	var waited := 15
	for f in int(SwingBuild.HOLD_TIME * 60.0) + 30:
		await _frames(1)
		if p.hit_time < 0.0:
			break
		waited += 1
	p.input.attack_held = false
	_check(p.hit_time < 0.0 and absf(float(waited) / 60.0 - SwingBuild.HOLD_TIME) < 0.1, "and goes by itself once it has been held %.1f s (%.2f s)" % [SwingBuild.HOLD_TIME, float(waited) / 60.0])
	await _frames(80)
	var full := arrow_hit * 1.05 * float(Player.MOVES["held_shot"]["power"]) * (1.0 + float(Player.MOVES["held_shot"]["hold_power"]))
	_check(_near(_lost(post), full, 0.05), "drawn all the way it lands %.1f times as hard: %.2f (%.2f)" % [1.0 + float(Player.MOVES["held_shot"]["hold_power"]), full, _lost(post)])
	post.queue_free()
	await _still()
	post = _slime(Vector2(120, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	await _tap()
	await _frames(80)
	var quick := arrow_hit * 1.05 * float(Player.MOVES["held_shot"]["power"])
	_check(_near(_lost(post), quick, 0.05), "let go at once it is a heavy shot: %.2f (%.2f)" % [quick, _lost(post)])
	post.queue_free()
	await _still()

	# --- Arrowheads in flight: bodkin goes through, barbed slows ------------------------------------
	await _use("bow", ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_bodkin"])
	await _still()
	var front = _slime(Vector2(80, 0))
	var back = _slime(Vector2(140, 0))
	var third = _slime(Vector2(200, 0))
	await _frames(2)
	p._reset_combo()
	await _tap()
	await _frames(80)
	_check(_lost(front) > 0.0 and _lost(back) > 0.0 and _lost(third) == 0.0, "a bodkin arrow goes through the first enemy into the second, and stops there")
	for e in [front, back, third]:
		e.queue_free()
	await _still()
	await _use("bow", ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_barbed"])
	await _still()
	post = _slime(Vector2(100, 0))
	await _frames(2)
	p._reset_combo()
	await _tap()
	await _frames(40)
	_check(post.slow_time > 0.0 and _near(post.slow_amount, float(SwingBuild.ARROW_TYPES["barbed"]["slow"])), "a barbed arrow slows what it hits (%.2f for %.1f s)" % [post.slow_amount, post.slow_time])
	post.queue_free()
	await _still()

	# --- The spiked hammer: jab, swing, spinning sweep ---------------------------------------------
	await _use("hammer", ["iron_spiked", "bound_haft", "plain_weight", ["", "", "", ""]])
	await _still()
	chain = []
	for s in p.weapon["steps"]:
		chain.append(s["move"])
	_check(chain == ["spike_jab", "spike_swing", "spin_sweep"], "a spiked head's chain: jab, swing, spinning sweep")
	var behind = _slime(Vector2(-40, 0))
	var ahead = _slime(Vector2(40, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	await _tap()
	await _frames(90)
	_check(_lost(behind) > 0.0 and _lost(ahead) > 0.0, "the spinning sweep hits what is behind you as well as in front")
	behind.queue_free()
	ahead.queue_free()
	await _still()
	var near = _slime(Vector2(40, 0))
	var past = _slime(Vector2(48, 30))
	await _frames(2)
	p._reset_combo()
	await _tap()
	await _frames(70)
	_check(_lost(near) > 0.0 and _lost(past) == 0.0, "the jab goes into one enemy only")
	near.queue_free()
	past.queue_free()
	await _still()

	# --- The sledge: hold to raise it, let go to slam -----------------------------------------------
	await _use("hammer", ["iron_sledge", "bound_haft", "plain_weight", ["", "", "", ""]])
	await _still()
	post = _slime(Vector2(36, 0))
	await _frames(2)
	p._reset_combo()
	await _tap()
	await _frames(120)
	var light_slam := _lost(post)
	post.queue_free()
	await _still()
	post = _slime(Vector2(36, 0))
	await _frames(2)
	p._reset_combo()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(int((float(Player.MOVES["sledge_slam"]["windup"]) / float(p.weapon["speed"]) + p.step_lead) * 60.0) + 10)
	var waiting: bool = p.hit_time >= 0.0 and p.hold_t > 0.0
	# (Version 102: held up there, the sledge is still in the hands, wound up over the head, and no swing has begun.)
	var top_a := -PI * 0.5 - 0.3
	_check(waiting and p._held_now() and not p._attack_pose()[2] and absf(wrapf(p.pose_angle - top_a, -PI, PI)) < 0.2 and p.smear_t0 < 0.0,
		"while it is held the sledge stays up over the head and nothing is swung yet (angle %.2f, smear %.2f)" % [p.pose_angle, p.smear_t0])
	# (Let go 6 ticks after it would have gone by itself: since version 117 the time after the hit is shorter, the
	# wind-up shown first, so 20 ticks would already chain into the next blow.)
	await _frames(int(SwingBuild.HOLD_TIME * 60.0) + 6)
	p.input.attack_held = false
	await _frames(4)
	_check(p.smear_t0 >= 0.0, "let go, the slam comes down with its swing")
	await _frames(116)
	var want := 1.0 + float(Player.MOVES["sledge_slam"]["hold_power"])
	_check(waiting and light_slam > 0.0 and _near(_lost(post) / light_slam, want, 0.02), "held, the slam waits at the top and lands %.1f times as hard (%.2f then %.2f)" % [want, light_slam, _lost(post)])
	p.held_share = 1.0
	_check(p._impact_size(Player.MOVES["sledge_slam"]) > float(p.weapon["impact"]) * 1.3, "and on a bigger patch of floor")
	p.held_share = 0.0
	post.queue_free()
	await _still()

	# --- A spike crystal's bolt goes through ---------------------------------------------------------
	await _use("staff", ["iron_rod", "carved_shaft", "plain_cap", ["", "", "", "", ""], "iron_spike"])
	await _still()
	front = _slime(Vector2(90, 0))
	back = _slime(Vector2(170, 0))
	await _frames(2)
	p._reset_combo()
	await _tap()
	await _frames(90)
	_check(_lost(front) > 0.0 and _lost(back) > 0.0, "a spike crystal's bolt goes through the first enemy into the second")
	front.queue_free()
	back.queue_free()
	await _still()

	# --- The forge offers them all -----------------------------------------------------------------
	m.open_forge(0)
	var forge = m.build_menu
	forge._set_tab(0)
	var rows := {}
	for c in forge._cards():
		rows[c["kind"]] = int(rows.get(c["kind"], 0)) + 1
	_check(rows.get("staff_heads", 0) == 5 and rows.get("crystals", 0) == 5, "the arena's forge offers five staff heads (apprentice, wand, rod, orb and the found Geode) and five iron crystals: %s" % [rows])
	for t in 3:
		await process_frame
	var inside: bool = forge.buttons.size() > 0
	for key in forge.buttons:
		if str(key).begins_with("card:"):
			inside = inside and Forge.TRAY.encloses(forge.buttons[key])
	_check(inside, "and every card fits in the tray")
	forge.close()

	# --- Copper and bronze; every type in tin, copper and bronze (version 103) ------------------
	var mt: Dictionary = SwingBuild.METALS
	_check(mt["wood"] < mt["tin"] and mt["tin"] < mt["copper"] and mt["copper"] < mt["bronze"] and mt["bronze"] < mt["iron"], "the metals in order: wood, tin, copper, bronze, then the test kit's iron %s" % [mt])
	_check(_near(SwingBuild.blade_info("copper_broadsword")["damage"], SwingBuild.blade_info("tin_blade")["damage"] * 1.1), "a copper blade hits 10% harder than the same tin one")
	_check(SwingBuild.hammer_info("bronze_maul")["damage"] > SwingBuild.hammer_info("copper_maul")["damage"] and SwingBuild.hammer_info("copper_maul")["damage"] > SwingBuild.hammer_info("tin_maul")["damage"], "and a bronze one harder again")
	var parts_ok: Array = []
	var art_ok: Array = []
	for metal in SwingBuild.CRAFT_METALS:
		for kind in SwingBuild.WEAPON_ORDER:
			for id in SwingBuild.made_parts(kind, metal):
				if SwingBuild.metal_of(id) != metal or not (SwingBuild.heads_of(kind).has(id) or SwingBuild.ARROWS.has(id) or SwingBuild.CRYSTALS.has(id)):
					parts_ok.append(id)
	_check(parts_ok.is_empty(), "every head, arrow and crystal is there in every metal %s" % [parts_ok])
	for pic in ["swing/blades/copper_dagger_hand.png", "swing/blades/bronze_greatsword_icon.png", "swing/bow/limbs/copper_recurve_hand.png",
			"swing/hammer/heads/bronze_sledge_hand.png", "swing/staff/heads/tin_orb_icon.png", "swing/bow/arrows/copper_barbed_icon.png",
			"swing/staff/crystals/bronze_ring_hand.png"]:
		if Art.texture(pic) == null:
			art_ok.append(pic)
	_check(art_ok.is_empty(), "until they are drawn, each borrows the iron picture of its type %s" % [art_ok])
	var iron_img: Image = Art.texture("swing/blades/iron_dagger_hand.png").get_image()
	var copper_img: Image = Art.texture("swing/blades/copper_dagger_hand.png").get_image()
	var bronze_img: Image = Art.texture("swing/blades/bronze_dagger_hand.png").get_image()
	var warm := 0
	var steel := 0
	for y in copper_img.get_height():
		for x in copper_img.get_width():
			var c := copper_img.get_pixel(x, y)
			if c.a > 0.5 and c.r > c.b + 0.15:
				warm += 1
			var ic := iron_img.get_pixel(x, y)
			if ic.a > 0.5 and absf(ic.r - ic.b) < 0.06 and ic.v > 0.4:
				steel += 1
	_check(copper_img.get_size() == iron_img.get_size() and copper_img.get_data() != iron_img.get_data() and bronze_img.get_data() != copper_img.get_data() and warm > 10 and steel > 10, "and is tinted its metal's colour: the copper dagger is warm where the iron one is grey (%d warm pixels)" % warm)
	var kit: Dictionary = SwingBuild.TIN_KIT
	var kit_ok := true
	for kind in kit:
		kit_ok = kit_ok and SwingBuild.valid_data(kit[kind]) and SwingBuild.weapon_of(str(kit[kind][0])) == kind
	_check(kit_ok and kit.size() == 4, "the Highlands' tin start: a sword, a bow, a hammer and a staff, each a whole weapon")
	var owned_kit: Array = SwingBuild.kit_owned(kit)
	_check(owned_kit.has("tin_blade") and owned_kit.has("tin_arrows") and owned_kit.has("tin_crystal") and owned_kit.has("whirlwind") and owned_kit.has("quake") and not owned_kit.has("iron_dagger") and not owned_kit.has(""), "and it owns just those parts and runes")

	# --- Version 105: a bow's and a staff's metal is the average of two parts; found parts ------------
	var bw = SwingBuild.new()
	bw.set_data(["tin_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "tin_arrows"])
	var tin_bow := float(bw.compute()["damage"])
	bw.set_arrows("copper_arrows")
	var half_bow := float(bw.compute()["damage"])
	bw.set_blade("copper_shortbow")
	var copper_bow := float(bw.compute()["damage"])
	_check(_near(copper_bow, tin_bow * 1.1) and _near(half_bow, tin_bow * 1.05), "a bow's damage is the average of its limbs' metal and its arrows': copper limbs and copper arrows +10%% over tin, tin limbs and copper arrows +5%% (%.3f, %.3f, %.3f)" % [tin_bow, half_bow, copper_bow])
	var sf = SwingBuild.new()
	sf.set_data(["tin_apprentice", "carved_shaft", "plain_cap", ["", "", "", ""], "tin_crystal"])
	var tin_staff := float(sf.compute()["damage"])
	sf.set_arrows("copper_crystal")
	var half_staff := float(sf.compute()["damage"])
	sf.set_blade("copper_apprentice")
	_check(_near(float(sf.compute()["damage"]), tin_staff * 1.1) and _near(half_staff, tin_staff * 1.05), "and a staff's of its head's and its crystal's")
	var found_ok: Array = []
	for id in SwingBuild.FOUND_PARTS:
		var e: Dictionary = SwingBuild.part_entry(id)
		if e.is_empty() or str(e.get("name", "")) == "" or str(e.get("desc", "")) == "" or not (SwingBuild.rarity(id) in ["common", "found", "purple"]) or SwingBuild.ARROWS.has(id) or SwingBuild.CRYSTALS.has(id):
			found_ok.append(id)
	_check(found_ok.is_empty() and SwingBuild.FOUND_PARTS.size() == 29, "29 found parts, each named, said and common, found or purple; no arrows or crystals (they are only made) %s" % [found_ok])
	var dirs := {"BLADES": "swing/blades", "GRIPS": "swing/grips", "POMMELS": "swing/pommels", "LIMBS": "swing/bow/limbs", "BOW_GRIPS": "swing/bow/grips",
		"STRINGS": "swing/bow/strings", "HEADS": "swing/hammer/heads", "HAFTS": "swing/hammer/hafts", "WEIGHTS": "swing/hammer/weights",
		"STAFF_HEADS": "swing/staff/heads", "SHAFTS": "swing/staff/shafts", "CAPS": "swing/staff/caps"}
	var tables := {"BLADES": SwingBuild.BLADES, "GRIPS": SwingBuild.GRIPS, "POMMELS": SwingBuild.POMMELS, "LIMBS": SwingBuild.LIMBS, "BOW_GRIPS": SwingBuild.BOW_GRIPS,
		"STRINGS": SwingBuild.STRINGS, "HEADS": SwingBuild.HEADS, "HAFTS": SwingBuild.HAFTS, "WEIGHTS": SwingBuild.WEIGHTS,
		"STAFF_HEADS": SwingBuild.STAFF_HEADS, "SHAFTS": SwingBuild.SHAFTS, "CAPS": SwingBuild.CAPS}
	var no_pic: Array = []
	for id in SwingBuild.FOUND_PARTS:
		for t in tables:
			if (tables[t] as Dictionary).has(id):
				for what in (["icon"] if t == "STRINGS" else ["icon", "hand"]):
					if Art.texture("%s/%s_%s.png" % [dirs[t], id, what]) == null:
						no_pic.append("%s_%s" % [id, what])
	_check(no_pic.is_empty(), "each has its own pictures (Art builder 2's, version 107) %s" % [no_pic])
	# ...and its own entry in its book (the lender's numbers, which the pictures were drawn to; the Quarry Sledge its own,
	# a sledge's), so stand_ins.json lends nothing now.
	var lent_n := 0
	var books: Dictionary = Art.json("swing/stand_ins.json").get("books", {})
	for bk in books:
		for sec in books[bk]:
			for from in books[bk][sec]:
				if not (str(from) in SwingBuild.UNIQUE_PARTS):     # (the Shale Limbs borrow the Tin Recurve's pictures: version 110)
					lent_n += 1
	var no_entry: Array = []
	for id in SwingBuild.FOUND_PARTS:
		var has := false
		for bk in ["swing/swing_path.json", "swing/bow/bow.json", "swing/hammer/hammer.json", "swing/staff/staff.json"]:
			for sec in Art.json(bk):
				if Art.json(bk)[sec] is Dictionary and (Art.json(bk)[sec] as Dictionary).has(id):
					has = true
		if not has:
			no_entry.append(id)
	_check(lent_n == 0 and no_entry.is_empty(), "and its own entry in its book: nothing found is lent now but a unique part's (%d lent, %s without)" % [lent_n, no_entry])
	var sledge: Dictionary = Art.json("swing/hammer/hammer.json")["heads"]["quarry_sledge"]
	_check(sledge.has("hand") and Art.texture("swing/hammer/heads/quarry_sledge_hand_q.png") != null and Art.texture("swing/hammer/heads/quarry_sledge_hand_end.png") != null,
		"the Quarry Sledge is drawn as a sledge, with a sledge's entry and its three views in the hand")
	var sw2 = SwingBuild.new()
	sw2.set_data(["copper_greatsword", "rope_grip", "plain_pommel", ["", "", "", ""]])
	var plain_slab: Dictionary = sw2.compute()
	sw2.set_blade("brutes_slab")
	var slab: Dictionary = sw2.compute()
	_check(_near(float(slab["damage"]), float(plain_slab["damage"]) * 1.1), "the Brute's Slab hits 10%% harder than a copper greatsword (%.2f, %.2f)" % [slab["damage"], plain_slab["damage"]])
	sw2.rolls = {"brutes_slab": 0.06}
	_check(_near(float(sw2.compute()["damage"]), float(slab["damage"]) * 1.06), "and rolled +6%, 6% harder again")
	sw2.rolls = {}
	sw2.set_blade("copper_greatsword")
	sw2.set_grip("houndhide_grip")
	var hide: Dictionary = sw2.compute()
	_check(_near(float(hide["speed"]), float(plain_slab["speed"]) * 1.08) and _near(float(hide["damage"]), float(plain_slab["damage"]) * 0.97), "a Houndhide Grip: 8% quicker swings, 3% less damage")
	sw2.set_data(["tin_falchion", "rope_grip", "plain_pommel", ["", "", "", ""]])
	var falchion: Dictionary = sw2.compute()
	sw2.set_blade("goblin_chopper")
	var chopper: Dictionary = sw2.compute()
	_check(_near(float(chopper["knock"]), float(falchion["knock"]) * 1.3) and _near(float(chopper["finisher_stun"]), 0.5) and _near(float(chopper["speed"]), float(falchion["speed"]) * 0.95),
		"the Goblin Chopper: shoves 30% harder, its finisher stuns half as long again, 5% slower than a tin falchion")
	await _use("sword", ["goblin_chopper", "rope_grip", "plain_pommel", ["", "", "", ""]])
	_check(_near(p._knock_of({"knock": 100.0}), 130.0) and _near(float(p.weapon.get("finisher_stun", 0.0)), 0.5), "in the hand: a step that shoves 100 shoves 130 (%.1f)" % p._knock_of({"knock": 100.0}))
	await _use("bow", ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	m.open_forge(0)
	forge = m.build_menu
	var bow_now: Dictionary = Forge.stat_values(forge.build.compute())
	var to_tin: Dictionary = Forge.stat_changes(bow_now, Forge.stat_values(forge.stats_with("tin_arrows")))
	_check(to_tin == {"damage": "-0.7"}, "at the forge, tin arrows on an iron bow show half a step less damage: %s" % [to_tin])
	forge.build.rolls = {"harehide_grip": 0.06}
	_check(forge._desc("harehide_grip").ends_with("An uncommon find: +6% damage.") and forge._desc("rope_grip").ends_with("A common find: no roll.") and forge._desc("brutes_slab").contains("A rare find"), "and a found part says how rare it is and its roll: %s" % forge._desc("harehide_grip"))
	forge.build.rolls = {}
	forge.close()

	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
