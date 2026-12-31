extends SceneTree
## Checks for the staff (15 November), run in the real arena with a scripted
## player: its parts, swapping to it, the apprentice's three bolts and the very
## small area each hurts, mana (the basic attack costs none, it comes back slowly:
## 21 November), the storm head's sprays and orb, and that a staff does less
## damage a second than the sword it stands beside.
##   godot --headless --path . --fixed-fps 60 -s tests/staff.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Player := preload("res://scripts/player.gd")
const Art := preload("res://scripts/art.gd")

## The runes the forge offers a staff (tests/staff_runes.gd has what they do).
const RUNES := ["orbit", "chain", "overflow", "nova", "lance", "spectre"]
## The arena's staff comes with runes: the sums here are done with a bare one.
const BARE := ["iron_apprentice", "carved_shaft", "plain_cap", ["", "", "", ""], "iron_crystal"]

var m
var p
var fails := 0


func _init() -> void:
	SwingBuild.METALS["iron"] = 7.0      # (the numbers here were worked out with the arena's iron of before 31 December 2026; what iron is now: tests/weapon_types.gd)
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


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _has_art(rel: String) -> bool:
	return Art.texture(rel) != null


func _bolts() -> Array:
	var out: Array = []
	for a in get_nodes_in_group("arrows"):
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			out.append(a)
	return out


## Stands still with a full staff until every bolt has landed.
func _still() -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.stick_aim = Vector2.RIGHT
	p._reset_combo()
	await _frames(120)     # long enough for an orb to cross its whole range
	p._reset_combo()
	p.mana = SwingBuild.MANA
	p.weapon["crit"] = 0.0   # no luck in the sums


## Casts the first `count` moves of the chain and waits for the last to end and
## its bolt to land.
func _casts(count: int) -> void:
	p._reset_combo()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	for i in 600:
		await _frames(1)
		if p.current_step == count - 1:
			break
	p.input.attack_held = false
	for i in 300:
		await _frames(1)
		if p.current_step < 0:
			break
	await _frames(70)
	p._reset_combo()


## One press of the button, then waits for the first thing to leave the staff.
func _first_bolt():
	p._reset_combo()
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	for i in 80:
		await _frames(1)
		if not _bolts().is_empty():
			return _bolts()[0]
	return null


## Damage a second of whole chains against a post at `offset`.
func _dps(offset: Vector2) -> float:
	var post = _slime(offset)
	await _frames(2)
	p._reset_combo()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var chains := 0
	var t0 := -1
	var d0 := 0.0
	var t1 := 0
	var d1 := 0.0
	var prev := 0
	for i in 60 * 40:
		await _frames(1)
		if prev == 2 and p.current_step != 2:
			if t0 < 0:
				t0 = i
				d0 = _lost(post)
			else:
				chains += 1
				t1 = i
				d1 = _lost(post)
				if chains >= 6:
					break
		prev = p.current_step
	p.input.attack_held = false
	post.queue_free()
	await _still()
	return (d1 - d0) / (float(t1 - t0) / 60.0)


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
	var home := Vector2(900, 560)      # the middle of the room, far from every wall
	p.global_position = home
	p.reset_physics_interpolation()
	await _frames(2)

	# --- The parts: what counts as a staff ---------------------------------------------
	var test_staff: Array = SwingBuild.TEST_STAFF
	_check(SwingBuild.valid_data(test_staff), "the arena's test staff is a whole weapon (head, shaft, cap, slots, crystal)")
	_check(SwingBuild.valid_data(SwingBuild.STARTERS["staff"]), "and so is the plain wooden staff everyone starts from")
	_check(not SwingBuild.valid_data(["iron_apprentice", "bound_haft", "plain_cap", ["", "", "", ""], "iron_crystal"]), "a staff can't take a hammer's haft")
	_check(not SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_weight", ["", "", "", ""], "iron_crystal"]), "nor a counterweight for a cap")
	_check(not SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_cap", ["", "", "", ""]]), "a staff with no crystal isn't one")
	_check(not SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_cap", ["", "", "", ""], "iron_arrows"]), "and arrows are no crystal")
	_check(not SwingBuild.valid_data(["iron_shortbow", "wrapped_bow_grip", "plain_string", ["", "", "", ""], "iron_crystal"]), "a bow doesn't shoot crystals either")
	_check(not SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_cap", ["", ""], "iron_crystal"]), "the slots must fit the head and shaft (iron apprentice 2 + carved shaft 2)")
	_check(SwingBuild.weapon_of("iron_apprentice") == "staff" and SwingBuild.weapon_of("iron_storm") == "staff" and SwingBuild.ranged("staff"), "an apprentice and a storm head are staffs, and a staff fights from range")
	# (A part's picture is the new look's where it has one, version 115 and 121, else the old one: SwordArt.part_texture.)
	for id in SwingBuild.STAFF_HEADS:
		_check(SwordArt.part_texture("blades", id, "hand") != null, "%s has its picture" % SwingBuild.STAFF_HEADS[id]["name"])
	for id in SwingBuild.SHAFTS:
		_check(SwordArt.part_texture("grips", id, "hand") != null, "%s has its picture" % SwingBuild.SHAFTS[id]["name"])
	for id in SwingBuild.CAPS:
		_check(SwordArt.part_texture("pommels", id, "hand") != null, "%s has its picture" % SwingBuild.CAPS[id]["name"])
	for id in SwingBuild.CRYSTALS:
		_check(SwordArt.crystal_texture(id, "hand") != null, "%s has its picture" % SwingBuild.CRYSTALS[id]["name"])
		_check(SwordArt.crystal_color(id) == SwingBuild.CRYSTALS[id]["color"], "and the game tints its bolts the colour the art gives it")
	for name in ["bolt_fly", "bolt_trail", "bolt_hit", "burst_fly", "burst_hit", "spark_fly", "orb_fly", "orb_hit", "cast_flash"]:
		_check(BowArt.fx_texture(name) != null and not BowArt.fx(name).is_empty(), "the %s effect has its picture and its numbers" % name)

	# --- Swapping to it -----------------------------------------------------------------
	var sword: Array = m.build.get_data()
	m.swap_weapon(0)
	m.swap_weapon(0)
	m.swap_weapon(0)
	await _frames(2)
	_check(m.build.weapon() == "staff" and m.build.get_data() == test_staff, "three swaps from the sword (past the bow and the hammer) put the iron staff in your hand")
	_check(p.weapon.get("weapon") == "staff" and p._is_staff() and p._ranged(), "and the player knows it is a staff")
	_check(m.build.stowed.get("sword") == sword and m.build.stowed.has("bow") and m.build.stowed.has("hammer"), "the other three wait")
	_check(m.hud.swap_button.text == "SWAP TO SWORD (B)", "the button now offers the sword again")
	_check(m.hud._holds(p, "staff"), "the mana bar belongs to whoever holds a staff")
	_check(_near(float(p.weapon["damage"]), 7.0 * SwingBuild.STAFF_DAMAGE) and _near(float(p.weapon["damage"]), 5.25), "a bolt from an iron crystal does 5.25: three quarters of an iron sword's 7, a little less than an arrow's 6.3 (version 168)")
	_check(_near(float(p.weapon["range"]), 400.0) and _near(float(p.weapon["flight"]), 520.0), "it flies 400 px at 520 a second (an arrow: 520 px at 800)")
	_check(p.weapon.get("hit_color") == Color("#ffec98"), "in the iron crystal's forge light (no more violet)")
	var chain: Array = []
	for st in p.weapon["steps"]:
		chain.append(st["move"])
	_check(chain == ["bolt", "bolt", "bolt"], "apprentice head: three bolts, no heavy last cast (that is for later parts)")
	_check(p.weapon.get("arrows") == "iron_crystal", "with the iron crystal")
	var fresh = SwingBuild.new()
	fresh.set_data(SwingBuild.STARTERS["sword"])
	fresh.take("staff")
	_check(fresh.get_data() == SwingBuild.STARTERS["staff"] and fresh.compute()["weapon"] == "staff", "someone who never had a staff gets the wooden one")
	_check(_near(float(fresh.compute()["damage"]), 2.25), "whose sea glass does 2.25: seven bolts for one crawler's 14 (version 168)")
	await _still()

	# --- The staff at the forge: its own parts, its own numbers, its own presets ----------
	var Forge := preload("res://scripts/ui/swing_forge.gd")
	var forge = m.build_menu
	m.open_forge(0)
	await _frames(2)
	_check(forge.is_open and forge.build.weapon() == "staff", "with the staff in your hand the forge opens on the staff")
	forge._set_tab(0)
	_check(forge._tab_label(0) == "staff", "its first tab is called STAFF")
	var rows := {}
	for c in forge._cards():
		rows[c["kind"]] = int(rows.get(c["kind"], 0)) + 1
	_check(rows == {"staff_heads": 7, "shafts": 6, "caps": 7, "crystals": 6}, "and offers seven heads (the iron crook, shard, spire and orb and the three found ones: version 121; the storm head is in the lab only), six shafts (three found), seven caps (three found) and six crystals (the iron point and four cuts, and the unique Geode): %s" % [rows])
	forge._set_tab(1)
	var offered: Array = []
	for c in forge._cards():
		offered.append(c["id"])
	_check(offered == RUNES, "the rune tray offers the staff's own runes and none of the sword's: %s" % [offered])
	_check(not SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_cap", ["volley", "", "", ""], "iron_crystal"]), "a bow's rune can't be fitted to a staff")
	_check(SwingBuild.valid_data(["iron_apprentice", "carved_shaft", "plain_cap", ["twice", "", "wider", ""], "iron_crystal"]), "bands can")
	# The numbers plate: range, blast and mana, and what a part would change.
	var now: Dictionary = Forge.stat_values(forge.build.compute())
	_check(now.has("range") and now.has("size") and now.has("mana") and now.has("cast_move") and not now.has("reach"), "a staff's numbers show range, blast, mana and walking while casting")
	_check(Forge.stat_text("damage", now["damage"]) == "Damage 5.3" and Forge.stat_text("range", now["range"]) == "Range 77%" and Forge.stat_text("size", now["size"]) == "Blast 100%",
		"an iron staff reads Damage 5.3, Range 77% (of a shortbow's), Blast 100%")
	_check(Forge.stat_text("mana", now["mana"]) == "Mana 100, +5 a second" and Forge.stat_text("cast_move", now["cast_move"]) == "Walk, casting 80%", "Mana 100, +5 a second (the bar the runes spend: %s), Walk, casting 80%%" % Forge.stat_text("mana", now["mana"]))
	_check(Forge.stat_rows(forge.build.compute()).size() == 9, "nine numbers, on five rows")
	var change: Dictionary = Forge.stat_changes(now, Forge.stat_values(forge.stats_with("iron_rod")))
	_check(str(change.get("damage", "")).begins_with("+") and str(change.get("range", "")).begins_with("+") and str(change.get("speed", "")).begins_with("-") and str(change.get("size", "")).begins_with("-"),
		"pointing at the rod head shows a harder hit, more range, slower casts, smaller spells: %s" % [change])
	change = Forge.stat_changes(now, Forge.stat_values(forge.stats_with("tin_crystal")))
	_check(change == {"damage": "-0.8"}, "a tin crystal only changes the damage, by half a step (the staff's metal is the average of its head's and its crystal's, version 105): %s" % [change])
	change = Forge.stat_changes(now, Forge.stat_values(forge.stats_with("twisted_shaft")))
	_check(change == {"slots": "+1"}, "a twisted shaft only adds a slot")
	change = Forge.stat_changes(now, Forge.stat_values(forge.stats_with("light_cap")))
	_check(change.size() == 2 and change.get("speed") == "+10%" and str(change.get("damage", "")).begins_with("-"), "a light cap casts faster, for a little damage: %s" % [change])
	_check(str(forge._desc("iron_rod")) != "" and forge._name("iron_rod") == "Iron Spire", "the tag names a part and says what it is (that it fits: tests/smoke_forge.gd)")
	# Fitting parts from the tray.
	forge._set_tab(0)
	var tray: Array = forge._cards()
	for i in tray.size():
		if tray[i]["id"] in ["iron_rod", "twisted_shaft", "heavy_cap", "iron_cluster"]:
			forge._use_card(i)
	_check(m.build.get_data() == ["iron_rod", "twisted_shaft", "heavy_cap", ["nova", "lance", "", "spectre", "chain"], "iron_cluster"], "clicking a head, a shaft, a cap and a crystal fits them, and the runes stay in their slots: %s" % [m.build.get_data()])
	_check(_near(float(p.weapon["damage"]), 7.0 * SwingBuild.STAFF_DAMAGE * 1.65 * float(SwingBuild.CRYSTAL_TYPES["cluster"]["damage"])) and _near(float(p.weapon["range"]), 680.0) and p.weapon["steps"][2]["move"] == "bolt", "and the staff in your hand is that rod staff with a cluster crystal: its 165% and the cluster's share, 680 px, three bolts")
	_check(p.weapon.get("hit_color") == Color("#ffec98"), "casting in the iron crystal's forge light")
	forge._load_test("A")
	_check(m.build.weapon() == "staff", "the test-sword keys do nothing while a staff is on the anvil")
	# Presets: a staff has three of its own.
	var staff_a: Array = m.build.get_data()
	forge._click("preset:1")
	m.build.set_blade("iron_apprentice")
	m.build.set_arrows("iron_crystal")
	var staff_b: Array = m.build.get_data()
	_check(m.build.preset == 1 and m.build.preset_sword(0) == staff_a, "preset B starts as a copy and is changed; A keeps the staff it had")
	forge._really_close()
	await _frames(2)
	m.swap_weapon(0, "sword")
	await _frames(2)
	_check(m.build.get_data() == sword and m.build.preset == 0 and m.build.preset_data == [null, null, null], "the sword's presets are its own: still on A, untouched by the staff's")
	m.swap_weapon(0, "staff")
	await _frames(2)
	_check(m.build.get_data() == staff_b and m.build.preset == 1 and m.build.preset_sword(0) == staff_a, "back on the staff: still on its preset B, with A waiting")
	m.build.use_preset(0)
	m.build.set_data(BARE)
	m.build.changed.emit()
	await _still()

	# --- A chain at one enemy: three bolts of 5.25 ------------------------------------------
	var post = _slime(Vector2(200, 0))
	await _frames(2)
	await _casts(1)
	_check(_near(_lost(post), 5.25), "a bolt hits an enemy 200 px away for 5.25 (%.3f)" % _lost(post))
	post.hp = post.max_hp
	await _casts(3)
	_check(_near(_lost(post), 5.25 * 3.0), "the whole chain: three bolts, 15.75 (%.3f)" % _lost(post))
	_check(_bolts().is_empty(), "a bolt that hits is gone")
	_check(is_equal_approx(p.global_position.x, home.x) and is_equal_approx(p.global_position.y, home.y), "casting doesn't move you")
	post.queue_free()
	await _still()

	# --- A bolt stops in the first enemy, and hurts what stands right against it ------------
	var near = _slime(Vector2(150, 0))
	var far = _slime(Vector2(300, 0))
	var beside = _slime(Vector2(200, 50))
	await _frames(2)
	await _casts(1)
	_check(_lost(near) > 0.0 and _lost(far) == 0.0, "a bolt stops in the first enemy it meets")
	_check(_lost(beside) == 0.0, "and it is narrow: one standing 50 px off its line is missed")
	for e in [near, far, beside]:
		e.queue_free()
	await _still()
	# (A very small area: Darren, 21 November. An arrow hits one enemy.)
	var target = _slime(Vector2(200, 0))
	var neighbour = _slime(Vector2(200, 30))
	var apart = _slime(Vector2(200, -45))
	await _frames(2)
	await _casts(1)
	_check(_near(_lost(target), 5.25), "the enemy a bolt lands on takes it once (%.2f)" % _lost(target))
	_check(_near(_lost(neighbour), 5.25), "one standing right against it (30 px off) is hurt too: 5.25 (%.2f)" % _lost(neighbour))
	_check(_lost(apart) == 0.0, "one 45 px away is not (the splash reaches 18 px past an enemy's edge)")
	await _casts(3)
	_check(_near(_lost(target), 5.25 * 4.0) and _near(_lost(neighbour), 5.25 * 4.0) and _lost(apart) == 0.0, "every bolt of the chain does the same (%.1f and %.1f)" % [_lost(target), _lost(neighbour)])
	for e in [target, neighbour, apart]:
		e.queue_free()
	await _still()

	# --- Range: 400 px, and a bolt is gone there ---------------------------------------------
	var edge: float = 400.0 + 14.0 + SwingBuild.BOLT_WIDTH
	var inside = _slime(Vector2(edge - 5.0, 0))
	await _frames(2)
	await _casts(1)
	_check(_lost(inside) > 0.0, "an enemy whose edge is just inside 400 px is hit")
	inside.global_position = p.global_position + Vector2(400.0 + SwingBuild.BOLT_SPLASH + 14.0 + 8.0, 0)
	inside.hp = inside.max_hp
	await _frames(2)
	var bolt = await _first_bolt()
	_check(bolt != null and bolt.bolt == "bolt", "a bolt leaves the staff")
	var last_x := 0.0
	for i in 80:
		if not is_instance_valid(bolt) or bolt.is_queued_for_deletion():
			break
		last_x = bolt.global_position.x
		await _frames(1)
	_check(_lost(inside) == 0.0, "one just past it is not")
	_check(_bolts().is_empty() and last_x <= home.x + 400.0 + 0.5, "and the bolt is gone 400 px out: nothing is left lying there")
	inside.queue_free()
	await _still()
	# A bolt that reaches the end of its flight pops there, as small as ever.
	var at_end = _slime(Vector2(400.0 + 28.0, 0))
	await _frames(2)
	await _casts(1)
	_check(_near(_lost(at_end), 5.25), "a bolt that hits nothing pops where it stops: an enemy whose edge is 14 px past that is caught (%.2f)" % _lost(at_end))
	at_end.queue_free()
	await _still()

	# --- A wall stops it -------------------------------------------------------------------
	var wall_x: float = m.ARENA.end.x
	p.global_position = Vector2(wall_x - 150.0, 560)
	p.reset_physics_interpolation()
	var behind_wall = _slime(Vector2(190, 0))      # outside the room
	await _frames(2)
	bolt = await _first_bolt()
	last_x = 0.0
	for i in 80:
		if not is_instance_valid(bolt) or bolt.is_queued_for_deletion():
			break
		last_x = bolt.global_position.x
		await _frames(1)
	_check(_bolts().is_empty() and last_x <= wall_x + 0.5, "a bolt stops at the wall it meets (150 px away)")
	_check(_lost(behind_wall) == 0.0, "and never reaches an enemy on the other side")
	behind_wall.queue_free()
	p.global_position = home
	p.reset_physics_interpolation()
	await _still()

	# --- You aim while you gather: the bolt goes where you point as it leaves ----------------
	var above = _slime(Vector2(0, -200))
	var right = _slime(Vector2(200, 0))
	await _frames(2)
	p.input.stick_aim = Vector2.RIGHT
	p._reset_combo()
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(3)
	_check(_bolts().is_empty() and p.current_step == 0, "the staff gathers first: nothing leaves for a moment")
	p.input.stick_aim = Vector2.UP
	await _frames(60)
	_check(_lost(above) > 0.0 and _lost(right) == 0.0, "turning while it gathers turns the bolt (began aiming right, cast up)")
	above.queue_free()
	right.queue_free()
	await _still()

	# --- You can walk while you cast, a little slower -------------------------------------
	p.input.move = Vector2.LEFT
	p.input.attack_held = true
	await _frames(40)
	var v_cast: float = p.walk_vel.length()
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	_check(absf(v_cast - Player.MOVE_SPEED * SwingBuild.STAFF_MOVE) < 1.0, "you walk at 80%% speed while casting (%d of %d)" % [roundi(v_cast), roundi(Player.MOVE_SPEED)])
	p.global_position = home
	p.reset_physics_interpolation()
	await _still()

	# --- Mana: the basic attack costs none (21 November) --------------------------------------
	_check(_near(p.mana, 100.0), "a rested staff has 100 mana")
	bolt = await _first_bolt()
	_check(_near(p.mana, 100.0), "a bolt costs no mana (%.1f left)" % p.mana)
	await _still()
	_check(m.net_state().has(p.mana) and m.net_state().has(p.cast_weak), "(mana is part of what two computers compare online)")
	await _casts(3)
	_check(_near(p.mana, 100.0), "nor does a whole chain (%.1f)" % p.mana)
	await _still()

	# --- ...how it comes back: slowly ------------------------------------------------------------
	p.mana = 20.0
	p.mana_rest = 0.0
	await _frames(30)
	_check(absf(p.mana - 22.5) < 0.2, "it comes back at 5 a second (20 to %.1f in half a second)" % p.mana)
	await _frames(60)
	_check(absf(p.mana - 27.5) < 0.2, "and no faster for resting (%.1f after a second and a half)" % p.mana)
	p.mana = 99.0
	await _frames(60)
	_check(_near(p.mana, 100.0), "to 100 and no further")

	# --- ...and the basic attack never needs it -----------------------------------------------
	post = _slime(Vector2(200, 0))
	await _frames(2)
	p.mana = 0.0
	p.mana_rest = 0.0
	bolt = await _first_bolt()
	_check(bolt != null and bolt.bolt == "bolt" and not p.cast_weak and _near(p._speed(), 1.0), "with no mana at all the staff still casts a whole bolt, as fast as ever")
	await _frames(60)
	_check(_near(_lost(post), 5.25), "which hits for all of its 5.25 (%.2f)" % _lost(post))
	post.queue_free()
	await _still()
	# Held down, it never runs dry: the mana is for the runes.
	post = _slime(Vector2(200, 0))
	await _frames(2)
	p._reset_combo()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var dry := -1
	for i in 60 * 10:
		await _frames(1)
		if p.cast_weak or p.mana < 100.0 - 0.001:
			dry = i
			break
	_check(dry < 0, "ten seconds of casting without a rest leaves the bar full")
	p.input.attack_held = false
	post.queue_free()
	await _still()
	# (The lab can still give a cast a cost. Then, with too little mana for it, it
	# is a weak, slow spark that costs nothing.)
	var free: Dictionary = SwingBuild.CAST_MANA.duplicate()
	SwingBuild.CAST_MANA["bolt"] = 6.0
	post = _slime(Vector2(200, 0))
	await _frames(2)
	bolt = await _first_bolt()
	_check(absf(p.mana - 94.0) < 0.5, "a bolt given a cost of 6 in the lab takes 6 (%.1f left)" % p.mana)
	await _frames(60)
	post.hp = post.max_hp
	p.mana = 2.0
	p.mana_rest = 0.0
	bolt = await _first_bolt()
	_check(bolt != null and bolt.bolt == "spark", "and with too little mana for it the staff casts a spark")
	_check(p.cast_weak and _near(p._speed(), 0.75), "three quarters as fast")
	_check(p.mana >= 2.0 and p.mana < 6.0, "which costs nothing (%.1f)" % p.mana)
	await _frames(60)
	_check(_near(_lost(post), 2.625), "and hits for half: 2.63 (%.2f)" % _lost(post))
	post.queue_free()
	SwingBuild.CAST_MANA = free
	await _still()
	_check(not p.cast_weak and _near(p._speed(), 1.0), "the staff is itself again once that is put back")

	# --- The storm head: spray, spray, orb ----------------------------------------------------
	m.build.set_blade("iron_storm")
	await _still()
	chain = []
	for st in p.weapon["steps"]:
		chain.append(st["move"])
	_check(chain == ["spray", "spray", "orb"], "storm head: spray, spray, orb")
	_check(_near(float(p.weapon["damage"]), 4.725) and _near(float(p.weapon["range"]), 280.0) and _near(float(p.weapon["size"]), 1.25), "its bolt is a tenth lighter (4.725), it reaches 280 px and its spells are a quarter bigger")
	var close = _slime(Vector2(50, 0))
	await _frames(2)
	await _casts(1)
	_check(_near(_lost(close), 3.0 * 0.4 * 4.725), "a spray is three sparks: from 50 px all three hit, 5.7 together (%.3f)" % _lost(close))
	close.global_position = p.global_position + Vector2(220, 0)
	close.hp = close.max_hp
	await _frames(2)
	await _casts(1)
	_check(_near(_lost(close), 0.4 * 4.725), "from 220 px only the middle one does: 1.9 (%.3f)" % _lost(close))
	close.queue_free()
	await _still()
	target = _slime(Vector2(150, 0))
	neighbour = _slime(Vector2(150, 80))
	apart = _slime(Vector2(150, 115))
	await _frames(2)
	p._reset_combo()
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	for i in 600:
		await _frames(1)
		if p.current_step == 2:
			break
	p.input.attack_held = false
	var orb = null
	for i in 60:
		await _frames(1)
		for b in _bolts():
			if b.bolt == "orb":
				orb = b
		if orb != null:
			break
	# (By now the sprays' slower sparks have all landed: count from here.)
	for e in [target, neighbour, apart]:
		e.hp = e.max_hp
	_check(orb != null and _near(orb.speed, 520.0 * 0.4), "the orb is slow: 208 px a second")
	await _frames(110)
	_check(_near(_lost(target), 5.1975) and _near(_lost(neighbour), 5.1975), "it bursts wide: the enemy it lands on and one 80 px from it take 5.2 each (an orb is a finisher, 110%% since Darren's lab) (%.2f, %.2f)" % [_lost(target), _lost(neighbour)])
	_check(_lost(apart) == 0.0, "one 115 px away does not (the orb's burst reaches 88)")
	for e in [target, neighbour, apart]:
		e.queue_free()
	await _still()
	var storm_dps: float = await _dps(Vector2(50, 0))
	m.build.set_blade("iron_apprentice")
	await _still()
	var staff_dps: float = await _dps(Vector2(200, 0))
	_check(absf(storm_dps / staff_dps - 1.0) < 0.1, "storm head up close %.1f damage a second, apprentice %.1f: within a tenth (%.2f)" % [storm_dps, staff_dps, storm_dps / staff_dps])

	# --- Ranged must not beat melee: the staff does less a second than the sword ---------------
	m.swap_weapon(0, "sword")
	await _frames(2)
	for i in m.build.line.size():
		m.build.line[i] = ""
	m.build.changed.emit()
	await _still()
	var sword_dps: float = await _dps(Vector2(34, 0))
	m.swap_weapon(0, "bow")
	await _frames(2)
	for i in m.build.line.size():
		m.build.line[i] = ""
	m.build.changed.emit()
	await _still()
	var bow_dps: float = await _dps(Vector2(200, 0))
	var ratio := staff_dps / sword_dps
	_check(ratio > 0.5 and ratio < 0.9, "the iron staff does %.1f a second at one enemy, the iron broadsword %.1f: less (%.2f)" % [staff_dps, sword_dps, ratio])
	var to_bow := staff_dps / bow_dps
	# (Up to 1.02 since version 117: the shot after the quiver's reload now shows the approved wind-up first, so a
	# bow's reload round is that much longer and it does about 1% less a second; it was 0.998 before.)
	_check(to_bow > 0.8 and to_bow < 1.02, "and a little less than the iron shortbow (%.1f, %.2f of it): an arrow hits one enemy slightly harder, a bolt hurts a very small area" % [bow_dps, to_bow])
	m.swap_weapon(0, "staff")
	await _frames(2)
	_check(m.build.get_data() == BARE, "back on the staff it is as it was")

	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
