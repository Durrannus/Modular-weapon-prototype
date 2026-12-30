extends SceneTree
## Seats come late (point 12, version 172; Darren 29 December 2026: "seats are added more into the lategame and not
## really early"). The found parts' table (tin to bronze: common 1 + 1, rare 1 + 1, epic 2 + 1; heavy grips and "of
## Plenty" add one only from iron on), a rare or an epic never weaker than its metal made, and older saves: what no
## longer has a seat comes out (the last rune in, a passive before an active, the threads under it, never the first
## rune), stays the character's, and the forge says so once.
##   godot --headless --path . --fixed-fps 60 -s tests/seats_late.gd

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")

var fails := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		print("  FAIL ", what)
		fails += 1


func _slots(id: String) -> int:
	return int(SwingBuild.part_entry(id).get("slots", -1))


func _initialize() -> void:
	print("Seats come late (version 172):")
	_table()
	_rolls()
	_old_saves()
	_unseat_rule()
	print("seats_late: %d failed" % fails)
	quit(1 if fails > 0 else 0)


func _table() -> void:
	for metal in ["tin", "copper", "bronze"]:
		_check(_slots(SwingBuild.found_id("dagger", "common", metal)) == 1, "a common %s blade: one seat" % metal)
		_check(_slots(SwingBuild.found_id("dagger", "rare", metal)) == 1, "a rare %s blade: one seat (was two)" % metal)
		_check(_slots(SwingBuild.found_id("dagger", "epic", metal, 0, "damage")) == 2, "an epic %s blade: two seats" % metal)
		_check(_slots(SwingBuild.found_id("cliffbone_grip", "rare", metal)) == 1, "a rare %s grip: one seat" % metal)
		_check(_slots(SwingBuild.found_id("cliffbone_grip", "epic", metal, 0, "grit")) == 1, "an epic %s grip: one seat (was two)" % metal)
		_check(_slots(SwingBuild.found_id("quarrymans_grip", "common", metal)) == 1, "a heavy %s grip: one seat (was two)" % metal)
	# An "of Plenty" grip found before 172 keeps its seat more.
	_check(_slots(SwingBuild.found_id("cliffbone_grip", "epic", "bronze", 0, "seat")) == 2, "an old bronze grip of Plenty keeps its extra seat")
	# The most a Highlands weapon's parts give: an epic head and an epic grip.
	var most := 0
	for r in SwingBuild.RARITIES:
		for g in SwingBuild.RARITIES:
			most = maxi(most, int(SwingBuild.HEAD_SEATS[r]) + int(SwingBuild.GRIP_SEATS[g]))
	_check(most == 3, "found parts of the first biomes give at most 3 seats (was 4, 5 with Plenty)")
	_check(int(SwingBuild.HEAD_SEATS_LATE["rare"]) == 2 and int(SwingBuild.GRIP_SEATS_LATE["epic"]) == 2, "from iron on, rare heads and epic grips give two")


func _rolls() -> void:
	# No new early grip rolls "of Plenty"; the other effects are read from the same dice as before.
	var plenty := 0
	var same := true
	for n in 200:
		var x := float(n) / 200.0
		var got := SwingBuild.effect_rolled("cliffbone_grip", "bronze", x)
		plenty += 1 if got == "seat" else 0
		var was := str(SwingBuild.GRIP_EFFECTS[clampi(floori(x * SwingBuild.GRIP_EFFECTS.size()), 0, SwingBuild.GRIP_EFFECTS.size() - 1)])
		if was != "seat" and was != got:
			same = false
	_check(plenty == 0, "a grip found in tin to bronze never rolls an extra seat")
	_check(same, "every other effect comes from the same dice as before")
	_check(SwingBuild.effect_rolled("cliffbone_grip", "iron", 0.99) == "seat", "an iron one still can")
	var at := (float(SwingBuild.BASE_ORDER.find("cliffbone_grip")) + 0.5) / float(SwingBuild.BASE_ORDER.size())
	var id := LootPlan.roll_part("chest", [0.999, at, 0.0, 0.0, 0.99])
	_check(id.begins_with("cliffbone_grip~epic") and not id.ends_with("~seat"), "a chest's epic grip of the first biomes has no Plenty: " + id)
	# A rare or an epic is never weaker than its metal made: it rolls 0 to +10% (a common -10% to +10%).
	var low := LootPlan.roll_part("chest", [0.999, 0.0, 0.5, 0.0, 0.0])
	var high := LootPlan.roll_part("chest", [0.999, 0.0, 0.5, 1.0, 0.0])
	var plain := LootPlan.roll_part("chest", [0.0, 0.0, 0.5, 0.0, 0.0])
	_check(low.contains("~epic~") and float(SwingBuild.found_bits(low)["roll"]) == 0.0 and is_equal_approx(float(SwingBuild.found_bits(high)["roll"]), 0.1), "an epic's roll runs 0 to +10%: " + low + " " + high)
	_check(plain.contains("~common~") and is_equal_approx(float(SwingBuild.found_bits(plain)["roll"]), -0.1), "a common's still runs -10% to +10%: " + plain)
	var made := SwingBuild.power_of({"metal": "bronze"})
	var worst := SwingBuild.power_of(SwingBuild.part_entry(low))
	var best_common := SwingBuild.power_of(SwingBuild.part_entry(SwingBuild.found_id("dagger", "common", "copper", 10)))
	print("    power: made bronze %.2f, worst new epic %.2f, best copper common %.2f" % [made, worst, best_common])
	_check(worst >= made - 0.001 and worst > best_common, "the worst new rare or epic is as strong as made bronze, above the best common")


func _old_saves() -> void:
	# A rare blade of before 172 gave two seats: grip 1 + head 2 + the trophy seat.
	var rare := SwingBuild.found_id("dagger", "rare", "bronze", 0)
	var save := {"hand": [rare, "tin_grip", "tin_knob", ["leap", "twice", "shockwave", "weak_point"]], "trophy": 1}
	var b := SwingBuild.new()
	var problems: Array = b.from_save(save, true)
	_check(problems.is_empty(), "an old save with a rare blade still opens: " + str(problems))
	_check(b.blade == rare and b.line.size() == 3, "its line fits the seats now (grip 1, blade 1, trophy 1): " + str(b.line))
	_check(b.line[0] == "leap" and b.line[2] == "weak_point", "the first rune and the trophy seat's stay: " + str(b.line))
	_check("shockwave" in b.unseated and "twice" in b.unseated, "the passive came out with the thread under it: " + str(b.unseated))
	var again := SwingBuild.new()
	again.from_save(b.to_save(), true)
	_check(again.unseated == b.unseated, "what came out is kept with the character until the forge tells it")
	b.unseated = []
	_check(not b.to_save().has("unseated"), "and is gone once told")
	# The other weapons and presets are fitted the same way, and none is dropped.
	var bow := ["longbow~epic~bronze~0~wind", "harehide_grip~epic~copper~0~quickened", "gut_string", ["volley", "snipe", "ricochet", "steady_aim"], "tin_arrows"]
	var two := SwingBuild.new()
	var p2: Array = two.from_save({"hand": save["hand"], "stowed": {"bow": bow}, "trophy": 0}, true)
	_check(p2.is_empty(), "an old bow put away opens too: " + str(p2))
	var put: Array = two.stowed.get("bow", [])
	_check(put.size() == 5 and (put[3] as Array).size() == 3, "the bow's line is cut to 3 seats: " + str(put))
	_check(put[3][0] == "volley", "and keeps its first rune")
	# A weapon that still has its seats is left alone.
	var same := ["tin_sabre", "tin_grip", "tin_knob", ["leap", "shockwave"]]
	_check(SwingBuild.renew_data(same, true) == same, "a weapon whose seats are all still there is left alone")


func _unseat_rule() -> void:
	var out: Array = []
	var cut := SwingBuild._unseat(["leap", "", "whirlwind", "weak_point"], 3, out)
	_check(cut == ["leap", "whirlwind", "weak_point"] and out.is_empty(), "an empty seat goes before any rune: " + str(cut))
	out = []
	cut = SwingBuild._unseat(["weak_point", "leap", "shockwave", "whirlwind"], 2, out)
	_check(cut == ["weak_point", "leap"] and out == ["shockwave", "whirlwind"], "passives go before actives, never the first rune: " + str(cut) + " " + str(out))
	out = []
	cut = SwingBuild._unseat(["leap", "whirlwind", "twice"], 2, out)
	_check(cut == ["leap", "whirlwind"] and out == ["twice"], "a thread with no rune above it goes first: " + str(cut))
