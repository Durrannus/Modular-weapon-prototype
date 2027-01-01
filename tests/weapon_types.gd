extends SceneTree
## Checks of the weapons' types, run in the real arena with a scripted player.
## Version 101 (fix list items 15 and 16): the storm head kept for the lab only, the arrowheads and the crystals' cuts
## (the arena's iron ones), the small costs on the end parts, the spiked hammer.
## Version 121 (the 9 December parts plan): six types of each weapon, three made at the anvil and three found; every
## type does what its weapon's first one does a second, within a tenth; no bow or hammer is held to charge any more;
## a found part is rolled (its rarity, a hidden metal, a roll, an epic's effect) and what was rolled is its id; seats
## by rarity; what a found grip and a found pommel-type part give; the anvil's one grip and one pommel-type part for
## each weapon; the four unique parts; what an older save's parts become; every part's pictures and icon; the weapon
## put together as one picture (the join rule).
##   godot --headless --path . --fixed-fps 60 -s tests/weapon_types.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Player := preload("res://scripts/player.gd")
const Art := preload("res://scripts/art.gd")
const Forge := preload("res://scripts/ui/swing_forge.gd")
const Lab := preload("res://scripts/lab.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Joined := preload("res://scripts/weapon/joined.gd")

var m
var p
var fails := 0


## An enemy that carries a shield, and one that flies (what "of Stone" and "of Wind" ask an enemy).
class Shielded extends EnemyScript:
	func carries_shield() -> bool:
		return true


class Flier extends EnemyScript:
	func flies() -> bool:
		return true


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


## A slime that stands where it's put and can't be killed (`script`: a kind of its own).
func _slime(offset: Vector2, script = EnemyScript):
	var e = script.new()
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


func _use(kind: String, data: Array) -> void:
	m.swap_weapon(0, kind)
	await _frames(2)
	m.build.set_data(data)
	m.build.changed.emit()
	await _frames(2)


func _chain_now() -> Array:
	var chain: Array = []
	for s in p.weapon["steps"]:
		chain.append(s["move"])
	return chain


## A weapon's numbers with these parts and nothing in its seats.
func _stats(data: Array) -> Dictionary:
	var b = SwingBuild.new()
	b.set_data(data)
	return b.compute()


## Every part there is to check: every one in the tables, and every found base at every rarity and with every effect.
func _every_part() -> Array:
	var ids: Array = []
	for table in [SwingBuild.BLADES, SwingBuild.LIMBS, SwingBuild.HEADS, SwingBuild.STAFF_HEADS, SwingBuild.GRIPS, SwingBuild.BOW_GRIPS,
			SwingBuild.HAFTS, SwingBuild.SHAFTS, SwingBuild.POMMELS, SwingBuild.STRINGS, SwingBuild.WEIGHTS, SwingBuild.CAPS,
			SwingBuild.ARROWS, SwingBuild.CRYSTALS]:
		for id in (table as Dictionary).keys():
			if not str(id).contains("~"):
				ids.append(str(id))
	for base in SwingBuild.BASE_ORDER:
		ids.append(SwingBuild.found_id(base, "common", "tin"))
		ids.append(SwingBuild.found_id(base, "common", "copper", -7))
		ids.append(SwingBuild.found_id(base, "rare", "bronze", 3))
		ids.append(SwingBuild.found_id(base, "epic", "bronze"))
		for e in SwingBuild.effects_for(base):
			ids.append(SwingBuild.found_id(base, "epic", "bronze", 5, str(e)))
	return ids


## Where a part goes on its weapon: [weapon, "head" / "grip" / "butt" / "shot"] ([] if nowhere).
func _place(id: String) -> Array:
	for w in SwingBuild.WEAPON_ORDER:
		if SwingBuild.heads_of(w).has(id):
			return [w, "head"]
		if SwingBuild.grips_of(w).has(id):
			return [w, "grip"]
		if SwingBuild.butts_of(w).has(id):
			return [w, "butt"]
		if SwingBuild.shots_of(w).has(id):
			return [w, "shot"]
	return []


## How many pixels of a picture are (nearly) one colour.
func _count(img: Image, rgb: Array) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.9 and absi(c.r8 - int(rgb[0])) + absi(c.g8 - int(rgb[1])) + absi(c.b8 - int(rgb[2])) < 6:
				n += 1
	return n


## A pixel that is none of the outline's colours (ink or a rarity's rim).
func _is_fill(c: Color) -> bool:
	for rgb in [Joined.INK] + Joined.RIM.values():
		if absi(c.r8 - int(rgb[0])) + absi(c.g8 - int(rgb[1])) + absi(c.b8 - int(rgb[2])) < 40:
			return false
	return true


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

	# --- Six types of each weapon: three made, three found -----------------------------------------
	for kind in SwingBuild.WEAPON_ORDER:
		var made: Array = SwingBuild.CRAFT_HEADS[kind]
		var found: Array = []
		for base in SwingBuild.BASE_ORDER:
			var bs: Dictionary = SwingBuild.BASES[base]
			if str(bs["kind"]) == kind and str(bs["part"]) == "head":
				found.append(str(bs["shape"]))
		var six := {}
		for s in made + found:
			six[s] = true
		var shapes: Dictionary = SwingBuild.shapes_of(kind)
		var there := true
		for s in six:
			there = there and shapes.has(s)
		_check(made.size() == 3 and found.size() == 3 and six.size() == 6 and there, "a %s has six types: %s made at the anvil, %s found" % [kind, made, found])
		var first: Dictionary = shapes[made[0] if kind != "sword" else "broadsword"]
		var first_rate := _chain_rate(first["chain"], float(first["damage"]), float(first["speed"]))
		for s in six:
			var sh: Dictionary = shapes[s]
			if s == "warhammer":
				continue      # (its three slams are behind a maul since Darren's lab made finishers 110%: tests/hammer.gd has its own measure)
			# (A sword's shapes are made to damage x speed: tests/blade_shapes.gd has their moves.)
			var r: float = float(sh["damage"]) * float(sh["speed"]) if kind == "sword" else _chain_rate(sh["chain"], float(sh["damage"]), float(sh["speed"])) / first_rate
			# (Version 130, the boss simulator: the Recurve and the Shard, the shortest reach of their kind, may do up to an
			# eighth more, paying for the risk of standing close.)
			var most := 0.125 if s in ["recurve", "wand"] else 0.1
			_check(absf(r - 1.0) <= most + 0.0001, "a %s does %.2f of a %s's a second (within %s)" % [sh["name"], r, first["name"], "an eighth" if most > 0.1 else "a tenth"])
	for s in ["shortbow", "flatbow", "warbow", "longbow", "recurve", "greatbow"]:
		_check(SwingBuild.BOW_SHAPES[s]["chain"] == ["quick_shot", "quick_shot", "quick_shot"], "a %s shoots three plain shots" % SwingBuild.BOW_SHAPES[s]["name"])
	for s in ["apprentice", "fork", "knot", "wand", "rod", "orb"]:
		_check(SwingBuild.STAFF_SHAPES[s]["chain"] == ["bolt", "bolt", "bolt"], "a %s casts three bolts" % SwingBuild.STAFF_SHAPES[s]["name"])
	var held: Array = []
	for table in [SwingBuild.SHAPES, SwingBuild.BOW_SHAPES, SwingBuild.HAMMER_SHAPES, SwingBuild.STAFF_SHAPES]:
		for shape in table:
			for mv in table[shape]["chain"]:
				_check(Player.MOVES.has(mv) and SwingBuild.MOVE_NAMES.has(mv), "%s: its %s is a move with a name (%s)" % [table[shape]["name"], mv, SwingBuild.MOVE_NAMES.get(mv, "?")])
				if Player.MOVES.has(mv) and bool(Player.MOVES[mv].get("hold", false)):
					held.append(shape)
	_check(held.is_empty(), "no type is held to charge any more (the plan dropped the drawn shot and the drawn slam) %s" % [held])
	_check(not SwingBuild.BOW_SHAPES.has("hunters"), "the Hunter's bow is gone (its place is the Greatbow's)")
	var st_s: Dictionary = SwingBuild.STAFF_SHAPES
	_check(float(st_s["wand"]["speed"]) > 1.3 and float(st_s["wand"]["range"]) < 1.0 and float(st_s["wand"]["size"]) < 1.0, "the Shard is fast, short and small")
	_check(float(st_s["rod"]["speed"]) < 1.0 and float(st_s["rod"]["range"]) > 1.3, "the Spire is slower and reaches far")
	_check(float(st_s["orb"]["speed"]) < 0.7 and float(st_s["orb"]["size"]) > 1.5, "the Orb is slow, with a big splash")
	var hm_s: Dictionary = SwingBuild.HAMMER_SHAPES
	_check(float(hm_s["mallet"]["speed"]) > float(hm_s["maul"]["speed"]) * 1.4 and float(hm_s["mallet"]["reach"]) < float(hm_s["maul"]["reach"]), "the Mallet is the fast, short hammer")
	_check(float(hm_s["greathaft"]["reach"]) > float(hm_s["maul"]["reach"]) * 1.4 and hm_s["greathaft"]["chain"] == ["spike_jab", "spike_jab", "maul_slam"], "the Greathaft reaches furthest: jab, jab, slam")
	_check(float(hm_s["sledge"]["damage"]) > float(hm_s["maul"]["damage"]) * 1.2 and float(hm_s["sledge"]["speed"]) < float(hm_s["maul"]["speed"]) and hm_s["sledge"]["chain"] == ["maul_swing", "maul_swing", "maul_slam"], "the Sledge is the slow, huge one: swing, swing, slam")
	var bw_s: Dictionary = SwingBuild.BOW_SHAPES
	_check(float(bw_s["longbow"]["range"]) >= 1.5 and float(bw_s["recurve"]["speed"]) > 1.5 and float(bw_s["recurve"]["range"]) < 1.0 and float(bw_s["greatbow"]["damage"]) > 1.5 and float(bw_s["greatbow"]["swing_move"]) < SwingBuild.BOW_MOVE,
		"the Longbow shoots furthest, the Recurve fastest and shortest, the Greatbow hardest and slows your feet")

	# --- The storm head: in the lab, not in the forge -------------------------------------------
	_check(SwingBuild.STAFF_HEADS.has("iron_storm") and not "iron_storm" in SwingBuild.STAFF_HEAD_ORDER and not "iron_storm" in Forge.ALL_STAFF_HEADS and not "iron_storm" in Forge.ARENA_STAFF_HEADS, "the storm head is still a part (an old save keeps it) but the forge never offers it")
	Lab.setup()
	_check(Lab.by_id.has("build:STAFF_SHAPES/storm/damage"), "its numbers are still in the lab")

	# --- The arrowheads and the crystals' cuts (the arena's iron ones) -----------------------------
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
	var sh_c: Dictionary = st.compute()
	_check(_near(float(sh_c["damage"]), float(point["damage"]) * 0.75) and _near(float(sh_c["speed"]), float(point["speed"]) * float(cut["shard"]["speed"])) and float(cut["shard"]["speed"]) > 1.3, "a shard crystal: a quarter less damage, casts about a third quicker")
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
	# The Highlands make only plain arrows and point crystals (the plan keeps them plain).
	var fancy: Array = []
	for metal in SwingBuild.CRAFT_METALS:
		for id in SwingBuild.ARROWS.keys() + SwingBuild.CRYSTALS.keys():
			var se: Dictionary = SwingBuild.part_entry(str(id))
			if metal != "iron" and str(se.get("metal", "")) == metal and not (str(se.get("type", "")) in ["plain", "point"]):
				fancy.append(id)
	_check(fancy.is_empty() and SwingBuild.CRAFT_SHOTS == {"bow": ["plain"], "staff": ["point"]}, "the anvil's arrows are plain and its crystals points: no tin, copper or bronze arrowhead or cut is left %s" % [fancy])

	# --- The end parts' small costs (the arena's test parts) ---------------------------------------
	var sw = SwingBuild.new()
	sw.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["", "", "", ""]])
	var bare: Dictionary = sw.compute()
	for kind in ["sword", "bow", "hammer", "staff"]:
		var butts: Dictionary = SwingBuild.butts_of(kind)
		for id in butts:
			var e: Dictionary = butts[id]
			if SwingBuild.rarity(id) != "" or e.has("made"):
				continue  # (a found one gives without a cost, an anvil-made one its metal's small bonus: below)
			var gives := float(e.get("crit", 0.0)) > 0.0 or float(e.get("crit_damage", 0.0)) > 0.0 or float(e.get("speed", 0.0)) > 0.0
			var costs := float(e.get("damage", 0.0)) < 0.0 or float(e.get("speed", 0.0)) < 0.0
			_check(gives == costs, "%s: %s" % [e["name"], e["desc"]])
	sw.set_pommel("light_pommel")
	var light: Dictionary = sw.compute()
	_check(_near(float(light["speed"]), float(bare["speed"]) * 1.1) and _near(float(light["damage"]), float(bare["damage"]) * 0.95), "a light pommel: 10% quicker swings, 5% less damage")
	sw.set_pommel("heavy_pommel")
	var heavy: Dictionary = sw.compute()
	_check(_near(float(heavy["speed"]), float(bare["speed"]) * 0.98) and float(heavy["crit_damage"]) > float(bare["crit_damage"]), "a heavy pommel: more crit damage, 2% slower swings")

	# --- The recurve: three quick shots, one arrow each, nothing held ------------------------------
	await _use("bow", ["iron_recurve", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	await _still()
	_check(_chain_now() == ["quick_shot", "quick_shot", "quick_shot"], "a recurve's chain in the hand: three quick shots")
	p._reset_combo()
	p.step_index = 2
	var before := _arrows().size()
	await _tap()
	var most := 0
	for f in 60:
		await _frames(1)
		most = maxi(most, _arrows().size() - before)
	_check(most == 1, "its last shot looses one arrow, not two (%d)" % most)
	await _still()
	var post = _slime(Vector2(120, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var went := -1
	for f in 120:
		await _frames(1)
		if _lost(post) > 0.0:
			went = f
			break
	p.input.attack_held = false
	var arrow_hit := float(SwingBuild.METALS["iron"]) * SwingBuild.BOW_DAMAGE
	_check(went >= 0 and went < 45 and p.hold_t <= 0.0 and _near(_lost(post), arrow_hit * float(SwingBuild.BOW_SHAPES["recurve"]["damage"]), 0.05),
		"with the button held down it still shoots at once, a plain shot: %.2f (%.2f after %d ticks)" % [arrow_hit * float(SwingBuild.BOW_SHAPES["recurve"]["damage"]), _lost(post), went])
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
	_check(_chain_now() == ["spike_jab", "spike_swing", "spin_sweep"], "a spiked head's chain: jab, swing, spinning sweep")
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

	# --- The sledge: swing, swing, slam; holding the button does not raise it ----------------------
	await _use("hammer", ["iron_sledge", "bound_haft", "plain_weight", ["", "", "", ""]])
	await _still()
	_check(_chain_now() == ["maul_swing", "maul_swing", "maul_slam"], "a sledge's chain in the hand: swing, swing, slam")
	post = _slime(Vector2(36, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	await _tap()
	await _frames(150)
	var tapped := _lost(post)
	post.queue_free()
	await _still()
	post = _slime(Vector2(36, 0))
	await _frames(2)
	p._reset_combo()
	p.step_index = 2
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var first_hit := 0.0
	var waited_hold := false
	for f in 150:
		await _frames(1)
		waited_hold = waited_hold or p.hold_t > 0.0
		if first_hit == 0.0 and _lost(post) > 0.0:
			first_hit = _lost(post)
			p.input.attack_held = false
	p.input.attack_held = false
	_check(tapped > 0.0 and _near(first_hit, tapped, 0.01) and not waited_hold, "held down, its slam lands just as a tapped one does: nothing is raised and waited on (%.2f, %.2f)" % [tapped, first_hit])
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

	# --- The arena's forge offers the test parts, each found base and the uniques --------------------
	m.open_forge(0)
	var forge = m.build_menu
	forge._set_tab(0)
	var rows := {}
	var names: Array = []
	for c in forge._cards():
		rows[c["kind"]] = int(rows.get(c["kind"], 0)) + 1
		names.append(str(c["name"]))
	_check(rows.get("staff_heads", 0) == 7 and rows.get("shafts", 0) == 6 and rows.get("caps", 0) == 7 and rows.get("crystals", 0) == 6,
		"the arena's forge offers seven staff heads (four iron, the three found ones), six shafts, seven caps and six crystals (five iron and the Geode): %s" % [rows])
	_check(names.has("Shard") and names.has("Spire") and names.has("Orb") and names.has("Geode Crystal") and names.has("Shalebone Shaft") and names.has("Old Keeper's Cap"), "the found ones under their own names")
	for t in 3:
		await process_frame
	var inside: bool = forge.buttons.size() > 0
	# (Version 135: the new look's tray is the left column under the tabs.)
	var tray: Rect2 = Rect2(Forge.NL_LEFT - 1.0, Forge.NL_TRAY_TOP - 1.0, Forge.NL_LEFT_W + 1.0, Forge.NL_TRAY_FLOOR - Forge.NL_TRAY_TOP + 2.0)
	for key in forge.buttons:
		if str(key).begins_with("card:"):
			inside = inside and tray.encloses(forge.buttons[key])
	_check(inside, "and every card that shows fits in the tray")
	forge.close()
	var offered := 0
	var unknown: Array = []
	for kind in Forge.PART_ROWS:
		for row in Forge.PART_ROWS[kind]:
			for id in (row[2] as Array) + (row[3] as Array):
				offered += 1
				if not SwingBuild.know(str(id)) or _place(str(id)).is_empty() or str(_place(str(id))[0]) != kind:
					unknown.append(id)
	_check(unknown.is_empty() and offered > 150, "every part the forge can list is a part of that weapon (%d listed) %s" % [offered, unknown])
	var missing: Array = []
	for base in SwingBuild.BASE_ORDER:
		var seen := false
		for row in Forge.PART_ROWS[str(SwingBuild.BASES[base]["kind"])]:
			seen = seen or (row[2] as Array).has(SwingBuild.found_id(base, "rare", "bronze"))
		if not seen:
			missing.append(base)
	for id in SwingBuild.UNIQUE_PARTS:
		var seen_u := false
		for kind in Forge.PART_ROWS:
			for row in Forge.PART_ROWS[kind]:
				seen_u = seen_u or (row[2] as Array).has(id)
		if not seen_u:
			missing.append(id)
	_check(missing.is_empty(), "the arena offers every found base (as a rare one at no roll) and the four uniques %s" % [missing])

	# --- Copper and bronze; what the anvil makes -----------------------------------------------------
	var mt: Dictionary = SwingBuild.METALS
	_check(mt["wood"] < mt["tin"] and mt["tin"] < mt["copper"] and mt["copper"] < mt["bronze"] and mt["iron"] >= mt["bronze"] * 1.2 and mt["iron"] <= mt["bronze"] * 1.25 and mt["steel"] >= mt["iron"] * 1.2 and mt["steel"] <= mt["iron"] * 1.25, "the metals in order: wood, tin, copper, bronze, iron 20 to 25%% over bronze and steel as much over iron %s" % [mt])
	_check(_near(SwingBuild.blade_info("copper_broadsword")["damage"], SwingBuild.blade_info("tin_blade")["damage"] * 1.2) and _near(SwingBuild.blade_info("bronze_broadsword")["damage"], SwingBuild.blade_info("tin_blade")["damage"] * 1.45), "a copper blade hits a fifth harder than the same tin one, a bronze one 45% harder")
	_check(SwingBuild.hammer_info("bronze_maul")["damage"] > SwingBuild.hammer_info("copper_maul")["damage"] and SwingBuild.hammer_info("copper_maul")["damage"] > SwingBuild.hammer_info("tin_maul")["damage"], "and a bronze one harder again")
	var parts_bad: Array = []
	var made_n := 0
	for metal in SwingBuild.CRAFT_METALS:
		for kind in SwingBuild.WEAPON_ORDER:
			for id in SwingBuild.made_parts(kind, metal):
				made_n += 1
				var e: Dictionary = SwingBuild.part_entry(id)
				var pl := _place(id)
				if e.is_empty() or pl.is_empty() or str(pl[0]) != kind or str(e.get("metal", "")) != metal or SwingBuild.rarity(id) != "" or str(e.get("name", "")) == "" or SwingBuild.part_desc(id) == "":
					parts_bad.append(id)
				elif str(pl[1]) in ["head", "grip"] and int(e.get("slots", 0)) != 1:
					parts_bad.append(id + " (seats)")
	# (Three heads, a grip and a pommel-type part for each weapon, less the bow's string, plus arrows and a crystal: 21 a metal.)
	_check(parts_bad.is_empty() and made_n == 105, "the anvil's parts: three heads, one grip and one pommel-type part of each weapon in tin, copper, bronze, iron and steel, plain arrows and a point crystal, each named, said and with one seat (%d) %s" % [made_n, parts_bad])
	_check(SwingBuild.STRINGS.has("gut_string") and SwingBuild.rarity("gut_string") == "" and float(SwingBuild.part_mods([SwingBuild.STRINGS["gut_string"]]).size()) == 0.0, "a bow's one crafted string is the workbench's gut string, with no bonus")
	var tin_sw := _stats(["tin_blade", "tin_grip", "tin_knob", [""]])
	var cop_sw := _stats(["tin_blade", "copper_grip", "copper_knob", [""]])
	var bro_sw := _stats(["tin_blade", "bronze_grip", "bronze_knob", [""]])
	_check(_near(float(cop_sw["speed"]), float(tin_sw["speed"]) * (1.0 + float(SwingBuild.FIT_SPEED["copper"]))) and _near(float(bro_sw["speed"]), float(tin_sw["speed"]) * (1.0 + float(SwingBuild.FIT_SPEED["bronze"]))) and float(SwingBuild.FIT_SPEED["bronze"]) > float(SwingBuild.FIT_SPEED["copper"]) and float(SwingBuild.FIT_SPEED["copper"]) > float(SwingBuild.FIT_SPEED["tin"]),
		"a crafted grip is a little quicker in a better metal (tin +0, copper +%d%%, bronze +%d%%)" % [roundi(float(SwingBuild.FIT_SPEED["copper"]) * 100.0), roundi(float(SwingBuild.FIT_SPEED["bronze"]) * 100.0)])
	_check(_near(float(cop_sw["crit"]), float(tin_sw["crit"]) + float(SwingBuild.FIT_CRIT["copper"])) and _near(float(bro_sw["crit"]), float(tin_sw["crit"]) + float(SwingBuild.FIT_CRIT["bronze"])) and float(SwingBuild.FIT_CRIT["bronze"]) > float(SwingBuild.FIT_CRIT["copper"]),
		"and a crafted pommel-type part gives a little crit chance (copper +%d%%, bronze +%d%%)" % [roundi(float(SwingBuild.FIT_CRIT["copper"]) * 100.0), roundi(float(SwingBuild.FIT_CRIT["bronze"]) * 100.0)])
	_check(SwingBuild.part_desc("tin_grip") == "One seat." and SwingBuild.part_desc("bronze_grip") == "One seat. +4% attack speed." and SwingBuild.part_desc("tin_knob") == "No bonus." and SwingBuild.part_desc("bronze_knob") == "+2% crit chance.",
		"they say so: \"%s\" / \"%s\" / \"%s\"" % [SwingBuild.part_desc("tin_grip"), SwingBuild.part_desc("bronze_grip"), SwingBuild.part_desc("bronze_knob")])
	var kit: Dictionary = SwingBuild.TIN_KIT
	var kit_ok := true
	var kit_made := true
	for kind in kit:
		kit_ok = kit_ok and SwingBuild.valid_data(kit[kind]) and SwingBuild.weapon_of(str(kit[kind][0])) == kind
		for i in [0, 1]:
			kit_made = kit_made and SwingBuild.made_parts(kind, "tin").has(str(kit[kind][i]))
	_check(kit_ok and kit.size() == 4 and kit_made, "the Highlands' tin start: a sword, a bow, a hammer and a staff, each a whole weapon of the anvil's own tin parts")
	var owned_kit: Array = SwingBuild.kit_owned(kit)
	_check(owned_kit.has("tin_blade") and owned_kit.has("tin_arrows") and owned_kit.has("tin_crystal") and owned_kit.has("whirlwind") and owned_kit.has("quake") and not owned_kit.has("iron_dagger") and not owned_kit.has(""), "and it owns just those parts and runes")

	# --- A bow's and a staff's metal is the average of two parts (version 105) ---------------------
	var bw = SwingBuild.new()
	bw.set_data(["tin_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "tin_arrows"])
	var tin_bow := float(bw.compute()["damage"])
	bw.set_arrows("copper_arrows")
	var half_bow := float(bw.compute()["damage"])
	bw.set_blade("copper_shortbow")
	var copper_bow := float(bw.compute()["damage"])
	_check(_near(copper_bow, tin_bow * 1.2) and _near(half_bow, tin_bow * 1.1), "a bow's damage is the average of its limbs' metal and its arrows': copper limbs and copper arrows +20%% over tin, tin limbs and copper arrows +10%% (%.3f, %.3f, %.3f)" % [tin_bow, half_bow, copper_bow])
	var sf = SwingBuild.new()
	sf.set_data(["tin_apprentice", "carved_shaft", "plain_cap", ["", "", "", ""], "tin_crystal"])
	var tin_staff := float(sf.compute()["damage"])
	sf.set_arrows("copper_crystal")
	var half_staff := float(sf.compute()["damage"])
	sf.set_blade("copper_apprentice")
	_check(_near(float(sf.compute()["damage"]), tin_staff * 1.2) and _near(half_staff, tin_staff * 1.1), "and a staff's of its head's and its crystal's")
	await _use("bow", ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_arrows"])
	m.open_forge(0)
	forge = m.build_menu
	var bow_now: Dictionary = Forge.stat_values(forge.build.compute())
	var to_tin: Dictionary = Forge.stat_changes(bow_now, Forge.stat_values(forge.stats_with("tin_arrows")))
	_check(to_tin == {"damage": "-1.8"}, "at the forge, tin arrows on an iron bow show half a step less damage: %s" % [to_tin])

	# --- Found parts: what was rolled is the part's id ---------------------------------------------
	var per := {}
	for base in SwingBuild.BASE_ORDER:
		var bs: Dictionary = SwingBuild.BASES[base]
		var k := "%s %s" % [bs["kind"], bs["part"]]
		per[k] = int(per.get(k, 0)) + 1
	var nine := per.size() == 12
	for k in per:
		nine = nine and int(per[k]) == 3
	_check(SwingBuild.BASES.size() == 36 and SwingBuild.BASE_ORDER.size() == 36 and nine, "36 found bases: for each weapon three main parts, three grips and three pommel-type parts %s" % [per])
	var rid := SwingBuild.found_id("rapier", "epic", "bronze", 4, "damage")
	var bits: Dictionary = SwingBuild.found_bits(rid)
	_check(rid == "rapier~epic~bronze~4~damage" and bits == {"base": "rapier", "rarity": "epic", "metal": "bronze", "roll": 0.04, "effect": "damage"}, "what was rolled is the id: %s reads back as %s" % [rid, bits])
	var wrong: Array = []
	for bad_id in ["rapier~epic~bronze", "rapier~mythic~bronze~0", "rapier~rare~mithril~0", "rapier~rare~bronze~x", "claymore~rare~bronze~0",
			"rapier~rare~bronze~0~damage", "rapier~epic~bronze~0~grit", "ochre_grip~epic~bronze~0~earth", "slingstone_pommel~epic~bronze~0~crit",
			"twisted_sinew~epic~bronze~0~arc", "rapier~epic~bronze~0~damage~more"]:
		if not SwingBuild.found_bits(bad_id).is_empty() or SwingBuild.know(bad_id) or not SwingBuild.part_entry(bad_id).is_empty():
			wrong.append(bad_id)
	_check(wrong.is_empty(), "an id that could not have been rolled is no part (an unknown base, rarity or metal, an effect on a rare one, another part's effect, a pommel's own stat twice) %s" % [wrong])
	_check(_near(float(SwingBuild.found_bits("rapier~rare~bronze~55")["roll"]), SwingBuild.ROLL) and _near(float(SwingBuild.found_bits("rapier~rare~bronze~-55")["roll"]), -SwingBuild.ROLL), "a roll is never read as more than a tenth either way")
	var fresh := "dagger~rare~bronze~-9"
	var was_there: bool = SwingBuild.BLADES.has(fresh)
	var known: bool = SwingBuild.know(fresh)
	_check(not was_there and known and SwingBuild.BLADES.has(fresh) and SwingBuild.weapon_of(fresh) == "sword" and SwingBuild.valid_data([fresh, "tin_grip", "tin_knob", ["", "", ""]]), "a found part's entry is made the first time its id is met, and a weapon with it is a whole weapon")
	var nameless: Array = []
	var all_ids := _every_part()
	for id in all_ids:
		var e: Dictionary = SwingBuild.part_entry(id)
		if e.is_empty() or str(e.get("name", "")) == "" or SwingBuild.part_desc(id) == "" or _place(id).is_empty():
			nameless.append(id)
	_check(nameless.is_empty() and all_ids.size() > 380, "every part there is has a name, words and a place on a weapon (%d parts: the tables', and every found base at each rarity and with each effect) %s" % [all_ids.size(), nameless])
	var no_shot := true
	for base in SwingBuild.BASES:
		no_shot = no_shot and str(SwingBuild.BASES[base]["part"]) in ["head", "grip", "butt"]
	_check(no_shot, "no arrows or crystals are found: they are only made (the Geode Crystal is a unique)")

	# Seats by rarity (version 172's table, point 12: seats come late; in tin to bronze a rare gives no more than a
	# common, an epic main part two).
	var seat_ok := true
	for base in ["rapier", "longbow", "mallet", "orb"]:
		seat_ok = seat_ok and int(SwingBuild.part_entry(SwingBuild.found_id(base, "common", "tin"))["slots"]) == 1 \
			and int(SwingBuild.part_entry(SwingBuild.found_id(base, "rare", "bronze"))["slots"]) == 1 \
			and int(SwingBuild.part_entry(SwingBuild.found_id(base, "epic", "bronze", 0, "wind"))["slots"]) == 2
	_check(seat_ok, "a found main part: one seat common, one rare, two epic")
	var g_seats: Array = []
	for row in [["ochre_grip", "common", "tin", "", 1], ["ochre_grip", "rare", "bronze", "", 1], ["ochre_grip", "epic", "bronze", "grit", 1], ["ochre_grip", "epic", "bronze", "seat", 2],
			["quarrymans_grip", "common", "tin", "", 1], ["quarrymans_grip", "rare", "bronze", "", 1], ["quarrymans_grip", "epic", "bronze", "anchor", 1], ["quarrymans_grip", "epic", "bronze", "seat", 2],
			["cliffhorn_grip", "rare", "bronze", "", 1], ["moor_oak_haft", "epic", "bronze", "seat", 2], ["shalebone_shaft", "common", "copper", "", 1]]:
		var gid := SwingBuild.found_id(row[0], row[1], row[2], 0, row[3])
		if int(SwingBuild.part_entry(gid)["slots"]) != int(row[4]):
			g_seats.append("%s has %d" % [gid, int(SwingBuild.part_entry(gid)["slots"])])
	_check(g_seats.is_empty(), "a found grip in tin to bronze: one seat, a heavy one too; an \"of Plenty\" found before version 172 one more %s" % [g_seats])
	var most_b = SwingBuild.new()
	most_b.set_data(["greatsword~epic~bronze~0~damage", "quarrymans_grip~epic~bronze~0~seat", "slingstone_pommel~epic~bronze~0~speed", ["", "", "", ""]])
	_check(most_b.slot_count() == 4 and most_b.slot_count() <= SwingBuild.SEAT_CAP, "the most seats two found parts of the first biomes give is four (with an old grip of Plenty), under the cap of %d" % SwingBuild.SEAT_CAP)

	# The hidden metal, the roll and Might.
	var tin_rap := _stats(["rapier~common~tin~0", "tin_grip", "tin_knob", [""]])
	var cop_rap := _stats(["rapier~common~copper~0", "tin_grip", "tin_knob", [""]])
	var bro_rap := _stats(["rapier~rare~bronze~0", "tin_grip", "tin_knob", ["", ""]])
	_check(_near(float(cop_rap["damage"]), float(tin_rap["damage"]) * mt["copper"] / mt["tin"]) and _near(float(bro_rap["damage"]), float(tin_rap["damage"]) * mt["bronze"] / mt["tin"]),
		"a found main part hits as its hidden metal does: a tin, a copper and a bronze Rapier %.2f, %.2f, %.2f" % [tin_rap["damage"], cop_rap["damage"], bro_rap["damage"]])
	var up_rap := _stats(["rapier~rare~bronze~6", "tin_grip", "tin_knob", ["", ""]])
	var down_rap := _stats(["rapier~rare~bronze~-10", "tin_grip", "tin_knob", ["", ""]])
	_check(_near(float(up_rap["damage"]), float(bro_rap["damage"]) * 1.06) and _near(float(down_rap["damage"]), float(bro_rap["damage"]) * 0.9), "rolled +6%% it hits 6%% harder, rolled -10%% a tenth lighter (%.2f, %.2f)" % [up_rap["damage"], down_rap["damage"]])
	var might := _stats(["rapier~epic~bronze~0~damage", "tin_grip", "tin_knob", ["", ""]])
	_check(_near(float(might["damage"]), float(bro_rap["damage"]) * (1.0 + SwingBuild.MIGHT)) and float(might["vs_shield"]) == 0.0 and float(might["vs_flying"]) == 0.0, "\"of Might\": %d%% more damage, to everything" % roundi(SwingBuild.MIGHT * 100.0))
	_check(_near(SwingBuild.power_of(SwingBuild.part_entry("rapier~epic~bronze~0~damage")), mt["bronze"] * (1.0 + SwingBuild.MIGHT)) and _near(SwingBuild.power_of(SwingBuild.part_entry("rapier~common~tin~0")), mt["tin"]) and SwingBuild.part_desc("rapier~rare~bronze~4").contains("Power 7.5."),
		"and its Power is one number to compare by, the metal's with the roll and Might counted in: \"%s\"" % SwingBuild.part_desc("rapier~rare~bronze~4"))
	var stone := _stats(["rapier~epic~bronze~0~earth", "tin_grip", "tin_knob", ["", ""]])
	var wind := _stats(["rapier~epic~bronze~0~wind", "tin_grip", "tin_knob", ["", ""]])
	_check(_near(float(stone["vs_shield"]), SwingBuild.ELEMENT_BONUS) and float(stone["vs_flying"]) == 0.0 and _near(float(wind["vs_flying"]), SwingBuild.ELEMENT_BONUS) and float(wind["vs_shield"]) == 0.0 and _near(float(stone["damage"]), float(bro_rap["damage"])) and _near(SwingBuild.ELEMENT_BONUS, 0.25),
		"\"of Stone\" is a quarter more to enemies with shields, \"of Wind\" to flying ones, and no more to the rest")
	_check(not SwingBuild.part_entry("rapier~rare~bronze~0").has("element") or str(SwingBuild.part_entry("rapier~rare~bronze~0")["element"]) == "", "(a rare one has no bonus: the plan's \"rare: no bonus\")")
	_check(str(SwingBuild.part_entry("rapier~epic~bronze~0~earth")["name"]) == "Rapier of Stone" and str(SwingBuild.part_entry("mallet~epic~bronze~0~wind")["name"]) == "Mallet of Wind" and str(SwingBuild.part_entry("orb~epic~bronze~0~damage")["name"]) == "Orb of Might" and str(SwingBuild.part_entry("orb~rare~bronze~0")["name"]) == "Orb",
		"an epic is named for its effect: Rapier of Stone, Mallet of Wind, Orb of Might")

	# In the hand: Stone against a shield, Wind against a flier.
	await _use("sword", ["rapier~epic~bronze~0~earth", "wrapped_grip", "plain_pommel", ["", "", "", ""]])
	await _still()
	var plain_e = _slime(Vector2(300, 200))
	var shield_e = _slime(Vector2(300, 240), Shielded)
	var flier_e = _slime(Vector2(300, 280), Flier)
	await _frames(2)
	p.weapon["crit"] = 0.0
	for e in [plain_e, shield_e, flier_e]:
		p._hit_enemy(e, 10.0, Vector2.RIGHT, 0.0)
	_check(_lost(plain_e) > 0.0 and _near(_lost(shield_e) / _lost(plain_e), 1.0 + SwingBuild.ELEMENT_BONUS, 0.001) and _near(_lost(flier_e), _lost(plain_e), 0.001), "in the hand a Rapier of Stone's hit lands a quarter harder on what carries a shield (%.2f against %.2f)" % [_lost(shield_e), _lost(plain_e)])
	await _use("sword", ["rapier~epic~bronze~0~wind", "wrapped_grip", "plain_pommel", ["", "", "", ""]])
	await _still()
	for e in [plain_e, shield_e, flier_e]:
		e.hp = e.max_hp
	p.weapon["crit"] = 0.0
	for e in [plain_e, shield_e, flier_e]:
		p._hit_enemy(e, 10.0, Vector2.RIGHT, 0.0)
	_check(_lost(plain_e) > 0.0 and _near(_lost(flier_e) / _lost(plain_e), 1.0 + SwingBuild.ELEMENT_BONUS, 0.001) and _near(_lost(shield_e), _lost(plain_e), 0.001), "and a Rapier of Wind's on what flies (%.2f against %.2f)" % [_lost(flier_e), _lost(plain_e)])
	for e in [plain_e, shield_e, flier_e]:
		e.queue_free()
	_check(load("res://scripts/foes/scrap_brute.gd").new().carries_shield() and load("res://scripts/foes/bat.gd").new().flies() and not EnemyScript.new().carries_shield() and not EnemyScript.new().flies(), "the Scrap Brute carries a shield and the bat flies; nothing else does")

	# A found grip's lean and a found pommel-type part's stat, grown by the hidden metal and the roll.
	var base_sw := _stats(["tin_blade", "tin_grip", "tin_knob", [""]])
	var lean: Dictionary = SwingBuild.LEANS
	var fast := _stats(["tin_blade", "cliffbone_grip~rare~bronze~0", "tin_knob", [""]])
	_check(_near(float(fast["speed"]), float(base_sw["speed"]) * (1.0 + float(lean["fast"]["speed"]))) and _near(float(fast["damage"]), float(base_sw["damage"]) * (1.0 + float(lean["fast"]["damage"]))),
		"a Cliffbone Grip (bronze, no roll): %s" % SwingBuild.mod_words(SwingBuild.found_mods(SwingBuild.part_entry("cliffbone_grip~rare~bronze~0"))))
	var fast_tin := _stats(["tin_blade", "cliffbone_grip~common~tin~0", "tin_knob", [""]])
	_check(_near(float(fast_tin["speed"]), float(base_sw["speed"]) * (1.0 + float(lean["fast"]["speed"]) * SwingBuild.FOUND_SHARE["tin"])) and _near(float(fast_tin["damage"]), float(fast["damage"])),
		"a tin one gives less (+%.1f%%) and costs the same" % (float(lean["fast"]["speed"]) * SwingBuild.FOUND_SHARE["tin"] * 100.0))
	var fast_up := _stats(["tin_blade", "cliffbone_grip~rare~bronze~10", "tin_knob", [""]])
	_check(_near(float(fast_up["speed"]), float(base_sw["speed"]) * (1.0 + float(lean["fast"]["speed"]) * 1.1)) and _near(float(fast_up["damage"]), float(fast["damage"])), "one rolled +10% gives a tenth more, at the same cost")
	var moving := _stats(["tin_blade", "ochre_grip~rare~bronze~0", "tin_knob", [""]])
	_check(_near(float(moving["swing_move"]), float(base_sw["swing_move"]) * (1.0 + float(lean["move"]["swing_move"]))) and _near(float(moving["damage"]), float(base_sw["damage"])) and _near(float(moving["speed"]), float(base_sw["speed"])), "an Ochre Grip: quicker feet while attacking, at no cost")
	var heavy_g := _stats(["tin_blade", "quarrymans_grip~rare~bronze~0", "tin_knob", ["", ""]])
	_check(_near(float(heavy_g["damage"]), float(base_sw["damage"]) * (1.0 + float(lean["heavy"]["damage"]))) and _near(float(heavy_g["speed"]), float(base_sw["speed"]) * (1.0 + float(lean["heavy"]["speed"]))) and int(heavy_g["grip_slots"]) == 1,
		"a Quarryman's Grip: harder hits, but slower (its seat more comes from iron on: version 172)")
	var same_lean := true
	for trio in [["cliffbone_grip", "ptarmigan_grip", "goathorn_haft", "goathorn_shaft"], ["ochre_grip", "harehide_grip", "houndleather_haft", "heather_shaft"], ["quarrymans_grip", "cliffhorn_grip", "moor_oak_haft", "shalebone_shaft"]]:
		for g in trio:
			same_lean = same_lean and str(SwingBuild.BASES[g]["lean"]) == str(SwingBuild.BASES[trio[0]]["lean"])
	_check(same_lean, "each weapon's three found grips are the same three: a quick one, a nimble one and a heavy two-seat one")
	var stat: Dictionary = SwingBuild.STAT
	var crit_p := _stats(["tin_blade", "tin_grip", "slingstone_pommel~rare~bronze~0", [""]])
	var crit_tin := _stats(["tin_blade", "tin_grip", "slingstone_pommel~common~tin~0", [""]])
	_check(_near(float(crit_p["crit"]), float(base_sw["crit"]) + float(stat["crit"])) and _near(float(crit_tin["crit"]), float(base_sw["crit"]) + float(stat["crit"]) * SwingBuild.FOUND_SHARE["tin"]) and _near(float(crit_p["damage"]), float(base_sw["damage"])),
		"a Slingstone Pommel gives crit chance and costs nothing (bronze +%d%%, tin +%d%%)" % [roundi(float(stat["crit"]) * 100.0), roundi(float(stat["crit"]) * SwingBuild.FOUND_SHARE["tin"] * 100.0)])
	var two := _stats(["tin_blade", "tin_grip", "slingstone_pommel~epic~bronze~0~speed", [""]])
	_check(_near(float(two["crit"]), float(crit_p["crit"])) and _near(float(two["speed"]), float(base_sw["speed"]) * (1.0 + float(stat["speed"]))) and str(SwingBuild.part_entry("slingstone_pommel~epic~bronze~0~speed")["name"]) == "Slingstone Pommel of Swiftness",
		"an epic one has a second stat out of its weapon's pool: a Slingstone Pommel of Swiftness is quicker too")
	var pools_ok: Array = []
	for base in SwingBuild.BASE_ORDER:
		var bs: Dictionary = SwingBuild.BASES[base]
		if str(bs["part"]) != "butt":
			continue
		var pool: Array = SwingBuild.POOLS[bs["kind"]]
		var fx: Array = SwingBuild.effects_for(base)
		if not pool.has(str(bs["stat"])) or fx.has(str(bs["stat"])) or fx.size() != pool.size() - 1:
			pools_ok.append(base)
		for s in fx:
			if not SwingBuild.STAT.has(str(s)) or not SwingBuild.EFFECT_NAMES.has(str(s)) or not SwingBuild.MOD_KEYS.has(str(s)) or not SwingBuild.STAT_WORDS.has(str(s)):
				pools_ok.append("%s: %s" % [base, s])
	_check(pools_ok.is_empty(), "every pommel-type part's own stat is in its weapon's pool, and every other stat of the pool is one it can roll, with a number, a name and words %s" % [pools_ok])
	# What each of the pool's stats does to the weapon's numbers.
	var bow0 := _stats(["tin_shortbow", "tin_bow_grip", "gut_string", [""], "tin_arrows"])
	var cord := _stats(["tin_shortbow", "tin_bow_grip", "ochre_cord~rare~bronze~0", [""], "tin_arrows"])
	var quiver := _stats(["tin_shortbow", "tin_bow_grip", "ochre_cord~epic~bronze~0~reload", [""], "tin_arrows"])
	var flight := _stats(["tin_shortbow", "tin_bow_grip", "ochre_cord~epic~bronze~0~flight", [""], "tin_arrows"])
	_check(_near(float(cord["range"]), float(bow0["range"]) * (1.0 + float(stat["range"])), 0.01) and _near(float(quiver["reload"]), float(stat["reload"])) and _near(float(flight["flight"]), float(bow0["flight"]) * (1.0 + float(stat["flight"])), 0.01),
		"an Ochre Cord's arrows fly further; \"of the Quiver\" reloads faster, \"of Flight\" flies faster")
	var staff0 := _stats(["tin_apprentice", "tin_shaft", "tin_cap", [""], "tin_crystal"])
	var keeper := _stats(["tin_apprentice", "tin_shaft", "old_keepers_cap~rare~bronze~0", [""], "tin_crystal"])
	var depth := _stats(["tin_apprentice", "tin_shaft", "old_keepers_cap~epic~bronze~0~max_mana", [""], "tin_crystal"])
	var bursting := _stats(["tin_apprentice", "tin_shaft", "old_keepers_cap~epic~bronze~0~size", [""], "tin_crystal"])
	_check(_near(float(keeper["mana_regen"]), float(stat["mana_regen"])) and float(staff0["mana_regen"]) == 0.0 and _near(float(depth["max_mana"]), float(stat["max_mana"])) and _near(float(bursting["size"]), float(staff0["size"]) * (1.0 + float(stat["size"]))),
		"an Old Keeper's Cap brings mana back faster; \"of Depth\" is a deeper bar, \"of Bursting\" a wider splash")
	var ham0 := _stats(["tin_maul", "tin_haft", "tin_weight", [""]])
	var slag := _stats(["tin_maul", "tin_haft", "slag_weight~rare~bronze~0", [""]])
	var impact := _stats(["tin_maul", "tin_haft", "slag_weight~epic~bronze~0~impact", [""]])
	var force := _stats(["tin_maul", "tin_haft", "slag_weight~epic~bronze~0~knock", [""]])
	_check(_near(float(slag["reach"]), float(ham0["reach"]) * (1.0 + float(stat["reach"]))) and _near(float(impact["impact"]), float(ham0["impact"]) * (1.0 + float(stat["impact"])), 0.01) and _near(float(force["knock"]), float(ham0["knock"]) + float(stat["knock"])),
		"a Slag Weight reaches further; \"of Impact\" is a bigger patch of floor, \"of Force\" a harder shove")
	var sweeping := _stats(["tin_blade", "tin_grip", "scrapweight_pommel~epic~bronze~0~arc", [""]])
	var fury := _stats(["tin_blade", "tin_grip", "scrapweight_pommel~epic~bronze~0~crit_damage", [""]])
	_check(_near(float(sweeping["area"]), float(stat["arc"])) and float(base_sw["area"]) == 0.0 and _near(float(fury["crit_damage"]), float(base_sw["crit_damage"]) + float(stat["crit_damage"])), "a sword's \"of Sweeping\" is a bigger swing, \"of Fury\" more crit damage")
	# In the hand: the reload and the deeper bar.
	await _use("bow", ["tin_shortbow", "tin_bow_grip", "gut_string", [""], "tin_arrows"])
	var reload0: float = p.reload_time()
	await _use("bow", ["tin_shortbow", "tin_bow_grip", "ochre_cord~epic~bronze~0~reload", [""], "tin_arrows"])
	_check(_near(p.reload_time(), reload0 / (1.0 + float(stat["reload"])), 0.001), "in the hand \"of the Quiver\" reloads in %.2f s where a plain string takes %.2f" % [p.reload_time(), reload0])
	await _use("staff", ["tin_apprentice", "tin_shaft", "old_keepers_cap~epic~bronze~0~max_mana", [""], "tin_crystal"])
	_check(_near(p.mana_cap(), SwingBuild.MANA * (1.0 + float(stat["max_mana"]))), "and \"of Depth\" holds %d mana where the bar is %d" % [roundi(p.mana_cap()), roundi(SwingBuild.MANA)])

	# An epic grip's quirk is on the first rune in the grip's own seats.
	var q = SwingBuild.new()
	q.set_data(["tin_blade", "ochre_grip~epic~bronze~0~quickened", "tin_knob", ["whirlwind", "ghostwield", ""]])
	var plain_q = SwingBuild.new()
	plain_q.set_data(["tin_blade", "ochre_grip~epic~bronze~0", "tin_knob", ["whirlwind", "ghostwield", ""]])
	var qs: Dictionary = q.compute()
	var ps: Dictionary = plain_q.compute()
	var marked: Array = []
	for e in qs["effects"]:
		if str(e.get("quirk", "")) != "":
			marked.append(str(e["id"]))
	var act := -1
	for i in qs["abilities"].size():
		if not qs["abilities"][i].is_empty() and str(qs["abilities"][i]["id"]) == "whirlwind":
			act = i
	_check(marked == ["whirlwind"] and act >= 0 and _near(float(qs["abilities"][act]["recharge"]), float(ps["abilities"][act]["recharge"]) * (1.0 - SwingBuild.QUIRK)),
		"\"of Haste\" is on the first rune in the grip's seats only, and that rune recharges %d%% faster (%.2f s for %.2f)" % [roundi(SwingBuild.QUIRK * 100.0), float(qs["abilities"][act]["recharge"]) if act >= 0 else -1.0, float(ps["abilities"][act]["recharge"]) if act >= 0 else -1.0])
	q.set_data(["dagger~rare~bronze~0", "tin_grip", "tin_knob", ["", "whirlwind", ""]])
	var none := true
	for e in q.compute()["effects"]:
		none = none and str(e.get("quirk", "")) == ""
	q.set_data(["dagger~rare~bronze~0", "ochre_grip~epic~bronze~0~anchor", "tin_knob", ["", "", "whirlwind", ""]])
	for e in q.compute()["effects"]:
		none = none and str(e.get("quirk", "")) == ""
	_check(none, "a rune in the head's seats gets no quirk, and a grip that is not epic gives none")
	await _use("sword", ["tin_blade", "ochre_grip~epic~bronze~0~anchor", "tin_knob", ["whirlwind", "", ""]])
	await _still()
	var eff: Dictionary = {}
	for e in p.weapon["effects"]:
		if str(e["id"]) == "whirlwind":
			eff = e
	p._update_quirk()
	var still_power := float(eff.get("power", 0.0))
	var base_power := float(eff.get("power_base", 0.0))
	p.velocity = Vector2(120, 0)
	p._update_quirk()
	var moving_power := float(eff.get("power", 0.0))
	p.velocity = Vector2.ZERO
	_check(base_power > 0.0 and _near(still_power, base_power * (1.0 + SwingBuild.QUIRK)) and _near(moving_power, base_power), "in the hand \"of the Anchor\" makes that rune %d%% stronger while you stand still, and not while you move" % roundi(SwingBuild.QUIRK * 100.0))
	await _use("sword", ["tin_blade", "ochre_grip~epic~bronze~0~restless", "tin_knob", ["whirlwind", "", ""]])
	await _still()
	for e in p.weapon["effects"]:
		if str(e["id"]) == "whirlwind":
			eff = e
	p._update_quirk()
	still_power = float(eff.get("power", 0.0))
	p.velocity = Vector2(120, 0)
	p._update_quirk()
	moving_power = float(eff.get("power", 0.0))
	p.velocity = Vector2.ZERO
	_check(_near(moving_power, float(eff["power_base"]) * (1.0 + SwingBuild.QUIRK)) and _near(still_power, float(eff["power_base"])), "\"of Restlessness\" while you move, and not while you stand")
	await _use("sword", ["tin_blade", "ochre_grip~epic~bronze~0~grit", "tin_knob", ["whirlwind", "", ""]])
	await _still()
	for e in p.weapon["effects"]:
		if str(e["id"]) == "whirlwind":
			eff = e
	p._update_quirk()
	var well := float(eff.get("power", 0.0))
	var hp_was: float = p.hp
	p.hp = p.max_hp * 0.4
	p._update_quirk()
	var hurt := float(eff.get("power", 0.0))
	p.hp = hp_was
	p._update_quirk()
	_check(_near(hurt, float(eff["power_base"]) * (1.0 + SwingBuild.QUIRK)) and _near(well, float(eff["power_base"])), "\"of Grit\" while you are below half health")
	for fx in SwingBuild.HEAD_EFFECTS + SwingBuild.GRIP_EFFECTS:
		_check(SwingBuild.effect_words(str(fx)) != "" and SwingBuild.EFFECT_NAMES.has(str(fx)), "%s: %s" % [SwingBuild.EFFECT_NAMES.get(fx, "?"), SwingBuild.effect_words(str(fx))])

	# What the forge says of a found part.
	_check(forge._desc("harehide_grip~rare~bronze~0").ends_with(" Rare.") and forge._desc("harehide_grip~common~tin~0").ends_with(" Common.") and forge._desc("greatbow~epic~bronze~0~wind").ends_with("Epic.") and forge._desc("cliffstone_limbs").ends_with("Legendary.") and not forge._desc("tin_bow_grip").contains("Common"),
		"at the forge a found part's words end with how rare it is: %s" % forge._desc("harehide_grip~rare~bronze~0"))
	_check(not forge._desc("greatbow~rare~bronze~7").contains("bronze") and not forge._desc("greatbow~rare~bronze~7").contains("7%"), "and never name its hidden metal or its roll (they show in its numbers)")
	forge.close()

	# --- The four unique parts ----------------------------------------------------------------------
	var uq: Array = []
	for id in SwingBuild.UNIQUE_PARTS:
		var e: Dictionary = SwingBuild.part_entry(id)
		if e.is_empty() or SwingBuild.rarity(id) != "legendary" or SwingBuild.art_of(id) != id + "@legendary" or str(e.get("desc", "")) == "" or (e.has("slots") and int(e["slots"]) != 2):
			uq.append(id)
	_check(uq.is_empty() and SwingBuild.UNIQUE_PARTS == ["faultline_blade", "cairn_head", "cliffstone_limbs", "geode_crystal"], "the Highlands' four unique parts are legendary, each with words, the three main parts with two seats (since version 172 the Cairn Head too) %s" % [uq])
	_check(str(SwingBuild.BLADES["faultline_blade"]["shape"]) == "falchion" and str(SwingBuild.HEADS["cairn_head"]["shape"]) == "maul" and str(SwingBuild.LIMBS["cliffstone_limbs"]["shape"]) == "recurve" and SwingBuild.CRYSTALS.has("geode_crystal"),
		"a falchion, a maul, a recurve and a crystal (what they do: tests/uniques.gd)")

	# --- What an older save's parts become ----------------------------------------------------------
	var renews := {"copper_dagger": "dagger~common~copper~0", "bronze_rapier": "rapier~rare~bronze~0", "tin_greatsword": "greatsword~common~tin~0",
		"bronze_hunters": "greatbow~rare~bronze~0", "copper_longbow": "longbow~common~copper~0", "tin_wand": "shard~common~tin~0",
		"bronze_rod": "spire~rare~bronze~0", "copper_orb": "orb~common~copper~0", "tin_sledge": "sledge~common~tin~0",
		"tin_bodkin": "tin_arrows", "bronze_barbed": "bronze_arrows", "copper_cluster": "copper_crystal", "bronze_ring": "bronze_crystal",
		"shale_limbs": "cliffstone_limbs", "brutes_slab": "greatsword~rare~bronze~0", "goblin_chopper": "tin_falchion", "rope_grip": "tin_grip",
		"harehide_grip": "harehide_grip~rare~bronze~0", "quarry_sledge": "sledge~rare~bronze~0", "iron_hunters": "iron_longbow"}
	var renew_bad: Array = []
	for old in renews:
		var now := SwingBuild.renew(old)
		if now != str(renews[old]) or not SwingBuild.know(now):
			renew_bad.append("%s -> %s" % [old, now])
	_check(renew_bad.is_empty(), "a part that is gone becomes the nearest one there is now: an anvil-made dagger a found Dagger of its metal, an arrowhead plain arrows, the Shale Limbs the Cliffstone Limbs %s" % [renew_bad])
	var stays := true
	for id in ["tin_blade", "iron_dagger", "copper_sabre", "wooden_grip", "plain_pommel", "rapier~rare~bronze~3", "geode_crystal", "iron_bodkin", "whirlwind"]:
		stays = stays and SwingBuild.renew(id) == id
	_check(stays, "a part that is still a part stays as it is (the arena's iron parts, the cave's wooden and plain ones, a found one)")
	_check(SwingBuild.renew("plain_pommel", true) == "tin_knob" and SwingBuild.renew("plain_string", true) == "gut_string" and SwingBuild.renew("wrapped_grip", true) == "tin_grip" and SwingBuild.renew("bound_haft", true) == "tin_haft" and SwingBuild.renew("plain_cap", true) == "tin_cap",
		"a Highlands character's plain end parts and workbench grips become the anvil's tin ones")
	var gone: Array = []
	for id in SwingBuild._renew_map():
		var now := str(SwingBuild._renew_map()[id])
		if not SwingBuild.know(now):
			gone.append("%s -> %s" % [id, now])
	for id in SwingBuild.RENEW_PLAIN:
		if not SwingBuild.know(str(SwingBuild.RENEW_PLAIN[id])):
			gone.append(id)
	_check(gone.is_empty() and SwingBuild._renew_map().size() > 60, "everything an old part becomes is a part (%d old ids) %s" % [SwingBuild._renew_map().size(), gone])
	# A saved weapon keeps what was in its seats where the new parts still have the seats.
	var old_weapon := ["brutes_slab", "quarrymans_grip", "plain_pommel", ["whirlwind", "wider", "ghostwield", "twice"]]
	var new_weapon: Array = SwingBuild.renew_data(old_weapon, true)
	_check(new_weapon[0] == "greatsword~rare~bronze~0" and new_weapon[1] == "quarrymans_grip~rare~bronze~0" and new_weapon[2] == "tin_knob" and new_weapon[3] == ["whirlwind", ""] and SwingBuild.valid_data(new_weapon),
		"a saved Brute's Slab on a Quarryman's Grip (two seats each) is a rare Greatsword on a rare Quarryman's Grip, one seat each since version 172: the first rune stays, the rest come out to be fitted again: %s" % [new_weapon])
	var old_bow := ["bronze_recurve", "horn_bow_grip", "plain_string", ["volley", "wider", "twice", "snipe"], "bronze_bodkin"]
	var new_bow: Array = SwingBuild.renew_data(old_bow, true)
	_check(new_bow[0] == "recurve~rare~bronze~0" and new_bow[1] == "tin_bow_grip" and new_bow[2] == "gut_string" and new_bow[4] == "bronze_arrows" and new_bow[3] == ["volley", ""] and SwingBuild.valid_data(new_bow),
		"a bronze recurve on a three-seat horn grip: two seats now; the first rune stays, Snipe comes out with the threads under it (%s)" % [new_bow[3]])
	var same := ["iron_broadsword", "wrapped_grip", "keen_pommel", ["whirlwind", "", "", ""]]
	_check(SwingBuild.renew_data(same) == same, "a weapon whose parts are all still parts is left alone")
	var save := {"hand": ["copper_dagger", "rope_grip", "plain_pommel", ["whirlwind", ""]], "stowed": {"bow": ["tin_hunters", "tin_bow_grip", "gut_string", ["volley", ""], "tin_fletched"]},
		"preset_data": [["bronze_greatsword", "rope_grip", "plain_pommel", ["", ""]]]}
	var renewed: Dictionary = SwingBuild.renew_save(save, true)
	_check(renewed["hand"][0] == "dagger~common~copper~0" and renewed["hand"][1] == "tin_grip" and renewed["stowed"]["bow"][0] == "greatbow~common~tin~0" and renewed["stowed"]["bow"][4] == "tin_arrows" and renewed["preset_data"][0][0] == "greatsword~rare~bronze~0" and save["hand"][0] == "copper_dagger",
		"a whole saved character: the weapon in hand, the ones put away and every preset are renewed (the save given is not changed)")
	var owned_now: Array = SwingBuild.renew_owned(["tin_blade", "copper_dagger", "copper_dagger", "bronze_bodkin", "bronze_barbed", "whirlwind", "plain_pommel"], true)
	_check(owned_now == ["tin_blade", "dagger~common~copper~0", "bronze_arrows", "whirlwind", "tin_knob"], "and what it owns, each thing once: %s" % [owned_now])

	# --- Every part's pictures and icon ------------------------------------------------------------
	var no_icon: Array = []
	var no_pic: Array = []
	var old_look: Array = []
	var no_lying: Array = []
	for id in all_ids:
		SwingBuild.know(id)
		var pl := _place(id)
		if pl.is_empty():
			continue
		var icon: Texture2D = SwordArt.icon(id)
		if icon == null:
			no_icon.append(id)
		var w := str(pl[0])
		var part := str(pl[1])
		if w == "bow":
			if part == "head" or part == "grip":
				var k := "limbs" if part == "head" else "grips"
				for what in ["hand", "forge"]:
					if BowArt._pic(k, id, what) == null:
						no_pic.append("%s %s" % [id, what])
				if not BowArt.is_new(k, id):
					old_look.append(id)
			elif part == "shot" and BowArt.arrow_texture(id) == null:
				no_pic.append(id)
		elif part == "shot":
			for what in ["hand", "forge"]:
				if SwordArt.crystal_texture(id, what) == null:
					no_pic.append("%s %s" % [id, what])
		else:
			var k: String = {"head": "blades", "grip": "grips", "butt": "pommels"}[part]
			for what in ["hand", "forge"]:
				if SwordArt.part_texture(k, id, what, "copper") == null:
					no_pic.append("%s %s" % [id, what])
			if not SwordArt.is_new(k, id):
				old_look.append(id)
		if SwordArt.lying(id) == null:
			no_lying.append(id)
	_check(no_icon.is_empty(), "every part has an icon %s" % [no_icon.slice(0, 8)])
	_check(no_pic.is_empty(), "every part has its pictures for the hand and the forge %s" % [no_pic.slice(0, 8)])
	_check(old_look.is_empty(), "and every one is in the new look (none falls back to the old pictures) %s" % [old_look.slice(0, 8)])
	_check(no_lying.is_empty(), "and a picture of it lying on the ground %s" % [no_lying.slice(0, 8)])
	var book: Dictionary = SwordArt.new_book()
	var approved := 0
	var stand_in := 0
	for gid in book.get("icons", {}):
		if str(book["icons"][gid]) == "approved":
			approved += 1
		else:
			stand_in += 1
	_check(approved == 209 and stand_in > 0, "the art thread's 209 approved icons are all in (and %d stand-ins of Claude's for parts it drew none for: the arena's test parts, the training parts, arrows)" % stand_in)
	var icon_sizes := true
	for id in ["tin_blade", "rapier~epic~bronze~0~wind", "ochre_grip~rare~bronze~0", "geode_crystal", "bronze_arrows"]:
		var tex: Texture2D = SwordArt.icon(id)
		icon_sizes = icon_sizes and tex != null and tex.get_size() == Vector2(20, 20) and tex.get_image().get_size() == Vector2i(40, 40)
	_check(icon_sizes, "an icon is the approved 40 by 40 picture, drawn in a slot at half that (one of its pixels to one of the window's)")
	var looks := SwordArt.icon("rapier~common~tin~0").get_image().get_data() != SwordArt.icon("rapier~rare~bronze~0").get_image().get_data() \
		and SwordArt.icon("rapier~rare~bronze~0").get_image().get_data() != SwordArt.icon("rapier~epic~bronze~0").get_image().get_data() \
		and SwordArt.icon("rapier~epic~bronze~0~earth").get_image().get_data() != SwordArt.icon("rapier~epic~bronze~0~wind").get_image().get_data() \
		and SwordArt.icon("rapier~epic~bronze~0~wind").get_image().get_data() != SwordArt.icon("rapier~epic~bronze~0~damage").get_image().get_data()
	_check(looks, "a found main part looks its rarity (worn, clean, shiny) and an epic one its effect (rock, curling air, ember)")
	_check(SwordArt.icon("rapier~rare~bronze~0") == SwordArt.icon("rapier~rare~bronze~8") and SwordArt.icon("rapier~common~tin~0") == SwordArt.icon("rapier~common~copper~-4"), "its hidden metal and its roll do not show: one look for each found part")
	_check(SwingBuild.art_of("rapier~epic~bronze~0~earth") == "rapier@epic_earth" and SwingBuild.art_of("ochre_grip~epic~bronze~0~grit") == "ochre_grip@epic" and SwingBuild.art_of("rapier~common~tin~0") == "rapier@common" and SwingBuild.art_of("tin_blade") == "tin_blade",
		"(which picture: the base's at its rarity; an epic main part's by its effect; a grip's and a pommel-type part's by rarity alone)")
	var glows := true
	for r in ["rare", "epic", "legendary"]:
		glows = glows and SwordArt.slot_glow(r) != null
	_check(glows and SwordArt.slot_glow("common") == null and SwordArt.slot_glow("") == null, "a rare, an epic and a unique part have a glow to draw behind their icon in a slot; a common or a made one none")

	# --- The weapon put together as one picture (the join rule) ------------------------------------
	var whole: Dictionary = SwordArt.joined("tin_blade", "tin_grip", "tin_knob")
	_check(not whole.is_empty() and whole["tex"] != null, "a sword's parts are put together as one picture for the forge")
	var tin_img: Image = (whole["tex"] as Texture2D).get_image()
	var rims := 0
	for r in Joined.RIM:
		rims += _count(tin_img, Joined.RIM[r])
	_check(rims == 0 and _count(tin_img, Joined.INK) > 40, "an anvil-made one has one plain ink outline and no rarity colour")
	var mixed: Dictionary = SwordArt.joined("greatsword~epic~bronze~0~wind", "cliffbone_grip~rare~bronze~0", "houndtooth_pommel~common~tin~0")
	var mix_img: Image = (mixed["tex"] as Texture2D).get_image()
	_check(_count(mix_img, Joined.RIM["epic"]) > 40 and _count(mix_img, Joined.RIM["rare"]) > 10 and _count(mix_img, Joined.RIM["legendary"]) == 0,
		"an epic blade on a rare grip with a common pommel: purple along the blade's stretch of the outline, blue along the grip's (%d purple, %d blue)" % [_count(mix_img, Joined.RIM["epic"]), _count(mix_img, Joined.RIM["rare"])])
	var soft := 0
	for y in mix_img.get_height():
		for x in mix_img.get_width():
			var c := mix_img.get_pixel(x, y)
			if c.a > 0.05 and c.a < 0.7:
				soft += 1
	_check(soft > 100, "with a soft glow round its rare and epic parts (%d half-clear pixels)" % soft)
	var uni: Dictionary = SwordArt.joined("faultline_blade", "bronze_grip", "bronze_knob")
	_check(_count((uni["tex"] as Texture2D).get_image(), Joined.RIM["legendary"]) > 40, "a unique blade's stretch is orange")
	_check(SwordArt.joined("tin_blade", "tin_grip", "tin_knob") == whole and SwordArt.joined("greatsword~epic~bronze~5~wind", "cliffbone_grip~rare~bronze~-3", "houndtooth_pommel~common~copper~2") == mixed,
		"a build is put together once and kept (and the same looks are the same picture whatever was rolled)")
	_check(not SwordArt.joined("tin_fork", "tin_shaft", "tin_cap", "geode_crystal").is_empty() and not SwordArt.joined("mallet~rare~bronze~0", "moor_oak_haft~epic~bronze~0~seat", "slag_weight~rare~bronze~0").is_empty(), "a staff with its crystal and a hammer too")
	var faded := false
	var plain_grip: Image = SwordArt.part_texture("grips", "cliffbone_grip~rare~bronze~0", "forge", "bronze").get_image()
	var grip_cols := {}
	for y in plain_grip.get_height():
		for x in plain_grip.get_width():
			var c := plain_grip.get_pixel(x, y)
			if c.a > 0.9:
				grip_cols[c.to_rgba32()] = true
	var blade_cols := {}
	var plain_blade: Image = SwordArt.part_texture("blades", "greatsword~epic~bronze~0~wind", "forge").get_image()
	for y in plain_blade.get_height():
		for x in plain_blade.get_width():
			var c := plain_blade.get_pixel(x, y)
			if c.a > 0.9:
				blade_cols[c.to_rgba32()] = true
	var blended := 0
	for y in mix_img.get_height():
		for x in mix_img.get_width():
			var c := mix_img.get_pixel(x, y)
			if c.a > 0.99 and not grip_cols.has(c.to_rgba32()) and not blade_cols.has(c.to_rgba32()) and _is_fill(c):
				blended += 1
	faded = blended > 60
	_check(faded, "near the join each part's colours take some of the other's (%d pixels in colours neither part has on its own)" % blended)

	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
