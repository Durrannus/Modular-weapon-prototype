extends SceneTree
## Checks for bronze armour (23 December): nine pieces at the anvil, what each guards and gives, the Character
## page, and that a save keeps it.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_bronze.gd [-- only=pieces|anvil|helms|legs|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const ArmourGifts := preload("res://scripts/highlands/armour_gifts.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")

const HELMS := {"sword": "bronze_sword_helm", "hammer": "bronze_hammer_helm", "bow": "bronze_bow_helm", "staff": "bronze_staff_helm"}
const BRONZE := ["bronze_sword_helm", "bronze_hammer_helm", "bronze_bow_helm", "bronze_staff_helm", "bronze_guard_helm",
	"bronze_cuirass", "bronze_scale_coat", "bronze_legplates", "bronze_leggings"]

var fails := 0
var checks := 0
var only := ""
var g
var p
var dbg


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_bronze_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await _frames(2)
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	await _frames(6)
	p = g.players[0]
	dbg = Debug.new(g)
	for part in ["pieces", "anvil", "helms", "legs", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	print("%s  bronze armour: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _wear(ids: Array) -> void:
	for slot in Armour.SLOTS:
		g.gear.take_off(0, slot)
	for id in ids:
		if g.tools.bag_of(0).count(id) == 0:
			dbg.give(0, id)
		g.gear.put_on(0, id)


func _hold(kind: String) -> void:
	for w in Debug.test_weapons():
		if w["kind"] == kind and w["metal"] == "copper":
			dbg.equip(0, w["data"])
			break
	await _frames(3)


func _pieces() -> void:
	var by := {"head": 0, "body": 0, "legs": 0}
	for id in BRONZE:
		by[Armour.slot_of(id)] += 1
		_check(Armour.make_of(id) == "bronze" and Armour.MADE.has(id) and not Armour.ORDER.has(id) and ItemArt.icon(id) != null
			and ItemArt.size("item_" + id) == Vector2(16, 16) and ItemArt.size("drop_" + id) == Vector2(12, 12), "%s: made, not found, with its three pictures" % Armour.name_of(id))
	_check(by == {"head": 5, "body": 2, "legs": 2}, "five helms, two bodies, two for the legs")
	_check([Armour.defence_of("bronze_cuirass"), Armour.defence_of("bronze_legplates"), Armour.defence_of("bronze_scale_coat"), Armour.defence_of("bronze_leggings")] == [7, 4, 6, 3],
		"the bodies and legs guard 7 and 4 close up, 6 and 3 from afar")
	_check(Armour.defence_of("bronze_scale_coat") > Armour.defence_of("copper_mail"), "the dearer scale coat guards more than the copper breastplate")
	for id in HELMS.values():
		_check(Armour.defence_of(id) > Armour.defence_of("copper_helm") and Armour.defence_of(id) < Armour.defence_of("bronze_guard_helm"), "%s: more than copper's, less than the guard helm" % Armour.name_of(id))
	# (Version 158: a fight turns on what you wear, so the numbers grew. The limit on all of it together must stay out of
	# reach, or a better piece would do nothing.)
	var most := 0
	for head in Armour.PIECES:
		for body in Armour.PIECES:
			for legs in Armour.PIECES:
				if [Armour.slot_of(head), Armour.slot_of(body), Armour.slot_of(legs)] == ["head", "body", "legs"]:
					most = maxi(most, Armour.defence_of(head) + Armour.defence_of(body) + Armour.defence_of(legs))
	_check(most == 17 and float(most) * Armour.DEFENCE_SHARE < Armour.DEFENCE_MOST - 0.001, "the best of everything takes %d%% off a hit, still under the most armour can (%d%%)" % [Armour.less(most), roundi(Armour.DEFENCE_MOST * 100.0)])
	var copper: int = Armour.defence_of("copper_helm") + Armour.defence_of("copper_mail") + Armour.defence_of("copper_boots")
	for kind in HELMS:
		var near: bool = kind in ["sword", "hammer"]
		var whole: int = Armour.defence_of(HELMS[kind]) + Armour.defence_of("bronze_cuirass" if near else "bronze_scale_coat") + Armour.defence_of("bronze_legplates" if near else "bronze_leggings")
		_check(whole > copper, "a whole bronze set for the %s guards %d, copper's %d" % [kind, whole, copper])
	_check(ArmourGifts.row_of("bronze_sword_helm") == ["Sword crit", "+5%"] and ArmourGifts.row_of("bronze_legplates") == ["Dodge length", "+25%"]
		and ArmourGifts.row_of("bronze_leggings") == ["Dodges", "+1"] and ArmourGifts.row_of("bronze_cuirass").is_empty(), "each card says what it gives")


func _anvil() -> void:
	var st = g.stations
	var bag = g.tools.bag_of(0)
	Near.ALL = 1.0
	_check(BRONZE.all(func(id): return st.locked(0, id)), "nobody has taught bronze: all nine are locked")
	_check("Pip" in st.why_not(0, "bronze_cuirass"), "and it says who teaches it (%s)" % st.why_not(0, "bronze_cuirass"))
	g.loot.learn(0, "bronze")
	var total := {}
	for id in BRONZE:
		var needs: Dictionary = Stations.needs_of(id)
		var bars: int = {"head": 4, "body": 6, "legs": 4}[Armour.slot_of(id)]
		_check(int(needs["bronze_bar"]) == bars and needs.size() == 2 and (int(needs.get("goat_horn", 0)) == 1 or int(needs.get("hide_large", 0)) == 1), "%s takes %s" % [Armour.name_of(id), str(needs)])
		for item in needs:
			total[item] = int(total.get(item, 0)) + int(needs[item])
	for item in total:
		bag.add(item, total[item])
	for id in BRONZE:
		var why: String = st.make(0, id)
		_check(why == "" and bag.count(id) == 1, "made: %s %s" % [Armour.name_of(id), why])
	_check(total.keys().all(func(item): return bag.count(item) == 0), "and everything it takes is used up, horns too")
	_check(st.make(0, "break:bronze_cuirass") == "" and bag.count("bronze_bar") == 3 and bag.count("bronze_cuirass") == 0, "a cuirass breaks down into three bronze bars")
	Near.ALL = 0.0


func _helms() -> void:
	for kind in HELMS:
		await _hold(kind)
		_wear([])
		var bare := _numbers()
		var page: String = g.packs.stat(0, "Crit")
		_wear([HELMS[kind]])
		var worn := _numbers()
		var what: String = {"sword": "crit", "hammer": "knock", "bow": "reload", "staff": "mana"}[kind]
		for n in bare:
			if n == what:
				var share: float = worn[n] - bare[n] if n == "crit" else worn[n] / bare[n] - 1.0
				_check(is_equal_approx(share, 0.05) or (n == "reload" and absf(share + 0.0476) < 0.003), "%s with a %s: %s from %.3f to %.3f" % [Armour.name_of(HELMS[kind]), kind, n, bare[n], worn[n]])
			else:
				_check(is_equal_approx(worn[n], bare[n]), "  and its %s as before" % n)
		if kind == "sword":
			_check(g.packs.stat(0, "Crit") != page, "  the Character page says so (%s, was %s)" % [g.packs.stat(0, "Crit"), page])
		var other: String = "bow" if kind == "sword" else "sword"
		await _hold(other)
		_check(g.gear.gift(p, {"crit": "crit", "knock": "knock", "reload": "reload", "mana": "mana_regen"}[what]) == 0.0, "  with a %s in hand it only guards" % other)
	await _hold("sword")
	_wear(["bronze_guard_helm", "bronze_cuirass", "bronze_legplates"])
	_check(g.gear.defence(0) == 17, "the whole of it guards 17 (%d)" % g.gear.defence(0))


## What a player's numbers are now: crit, knock, a reload's length, mana a second.
func _numbers() -> Dictionary:
	p.mana = 1.0
	p.mana_rest = 0.0
	p._update_mana(0.1)
	return {"crit": float(p.weapon.get("crit", 0.05)) + p._gift("crit"), "knock": p._knock_of({"knock": 100.0}), "reload": p.reload_time(), "mana": (p.mana - 1.0) * 10.0}


## How far a dodge to the right goes, in pixels.
func _dodge() -> float:
	await _frames(120)
	p.dodge_charges = p.dodge_most()      # (it takes 8 seconds to come back since version 155)
	var from: Vector2 = p.global_position
	p.input.move = Vector2.RIGHT
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	var ticks := 0
	while p.dodge_timer > 0.0 and ticks < 60:
		ticks += 1
		await _frames(1)
	var far: float = p.global_position.distance_to(from)
	p.input.move = Vector2.ZERO
	await _frames(10)
	p.global_position = from
	return far


func _legs() -> void:
	await _hold("sword")
	_wear([])
	var plain: float = await _dodge()
	_wear(["bronze_legplates"])
	var far: float = await _dodge()
	_check(plain > 60.0 and absf(far / plain - 1.25) < 0.06, "a dodge in legplates goes a quarter further (%.0f px, %.0f without)" % [far, plain])
	_wear(["bronze_leggings"])
	await _frames(int(p.DODGE_REFILL * 130.0))
	_check(p.dodge_most() == p.DODGE_MAX_CHARGES + 1 and p.dodge_charges == p.dodge_most(), "in the leggings there are two dodges in a row (%d)" % p.dodge_charges)
	_check(g.packs.stat(0, "Dodges") == "2", "the Character page says two")
	_wear([])
	await _frames(2)
	_check(p.dodge_charges == p.DODGE_MAX_CHARGES, "taken off, there is one again")


func _saved() -> void:
	_wear(["bronze_staff_helm", "bronze_cuirass", "bronze_leggings"])
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g.gear.kit_data(0)))
	_wear([])
	g.gear.set_kit_data(0, kept)
	_check(g.gear.worn_in(0, "head") == "bronze_staff_helm" and g.gear.worn_in(0, "body") == "bronze_cuirass" and g.gear.worn_in(0, "legs") == "bronze_leggings", "a character keeps what they wear")
