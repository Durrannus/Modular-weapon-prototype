extends SceneTree
## Automatic checks for the sword rules (swing_build.gd). No game window needed.
## Run from the project folder:
##   godot --headless --path . -s tests/test_swing_build.gd
## Prints each failed check and exits with code 1 if any failed.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Player := preload("res://scripts/player.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const Art := preload("res://scripts/art.gd")

var failures := 0
var checks := 0


func _init() -> void:
	SwingBuild.METALS["iron"] = 7.0      # (the numbers here were worked out with the arena's iron of before 31 December 2026; what iron is now: tests/weapon_types.gd)
	test_band_boosts_rune_above()
	test_order_swap()
	test_band_with_no_rune_does_nothing()
	test_caps()
	test_refit_keeps_grip_and_blade_slots()
	test_ringed_grip()
	test_sentences()
	test_every_hit()
	test_saved_up()
	test_on_dodge()
	test_leap()
	test_weak_point()
	test_three_buttons()
	test_ghostwield()
	test_mirror()
	test_relay()
	test_one_bender_per_sword()
	test_gilded_ruby()
	test_whirlwind()
	test_active_runes()
	test_shards()
	test_pommels()
	test_blade_shapes()
	test_presets()
	test_thread_lines()
	test_plain_words()
	test_hand_pictures()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + what)


func eq(got, want, what: String) -> void:
	check(got == want, "%s (got %s, want %s)" % [what, str(got), str(want)])


func effect(r: Dictionary, id: String) -> Dictionary:
	for e in r["effects"]:
		if e["id"] == id:
			return e
	return {}


# --- The one rule -------------------------------------------------------------

func test_band_boosts_rune_above() -> void:
	var r := SwingBuild.resolve(["twice", "shockwave", "wider", "hook"])
	eq(r["effects"].size(), 2, "test sword A has two runes")
	eq(effect(r, "shockwave")["count"], 2, "A: Twice boosts Shockwave")
	eq(effect(r, "shockwave")["size"], 1.0, "A: Shockwave is normal size")
	eq(effect(r, "hook")["count"], 1, "A: Hook fires once")
	eq(effect(r, "hook")["size"], 1.6, "A: Wider boosts Hook")


func test_order_swap() -> void:
	var r := SwingBuild.resolve(["shockwave", "twice", "wider", "hook"])
	eq(effect(r, "shockwave")["count"], 1, "B: Shockwave is plain")
	eq(effect(r, "hook")["count"], 2, "B: both bands stack onto Hook (Twice)")
	eq(effect(r, "hook")["size"], 1.6, "B: both bands stack onto Hook (Wider)")
	eq(effect(r, "hook")["band_slots"], [1, 2], "B: Hook's bands are slots 1 and 2")


func test_band_with_no_rune_does_nothing() -> void:
	var r := SwingBuild.resolve(["hook", "twice"])
	eq(effect(r, "hook")["count"], 1, "a band below nothing does not boost the rune under it")
	check(r["slots"][1].get("unused", false), "a band with no rune above is marked unused")
	var empty := SwingBuild.resolve(["twice", "", "shards"])
	eq(effect(empty, "shards")["count"], 2, "an empty slot between band and rune is skipped")


func test_caps() -> void:
	var r := SwingBuild.resolve(["twice", "twice", "twice", "shockwave"])
	eq(effect(r, "shockwave")["count"], SwingBuild.MAX_COUNT, "Twice tops out at 3 fires")
	eq(SwingBuild.wider_size(1), 1.6, "one Wider is 1.6x")
	eq(SwingBuild.wider_size(2), 1.85, "two Wider is 1.85x")
	eq(SwingBuild.wider_size(3), 2.0, "three Wider is 2x")
	eq(SwingBuild.wider_size(5), 2.0, "Wider never passes 2x")


func test_refit_keeps_grip_and_blade_slots() -> void:
	var b = SwingBuild.new()
	b.set_grip("wrapped_grip")
	b.set_blade("iron_broadsword")
	b.line = ["twice", "shockwave", "wider", "hook"]
	b.set_grip("wooden_grip")
	eq(b.line, ["twice", "wider", "hook"], "a smaller grip drops its top grip slot, blade slots stay")
	b.set_blade("tin_blade")
	eq(b.line, ["twice", "wider"], "a smaller blade drops its top blade slot")
	eq(b.line.size(), b.slot_count(), "line length matches slot count")


func test_ringed_grip() -> void:
	var b = SwingBuild.new()
	b.set_grip("ringed_grip")
	b.set_blade("iron_broadsword")
	b.line = ["shockwave", "", "", ""]
	eq(b.compute()["effects"][0]["size"], 1.3, "Ringed grip makes runes 1.3x")
	b.line = ["wider", "wider", "wider", "shockwave"]
	eq(b.compute()["effects"][0]["size"], SwingBuild.MAX_SIZE, "Ringed grip stays under the 2x cap")


func test_sentences() -> void:
	var r := SwingBuild.resolve(["twice", "shockwave", "wider", "hook"])
	eq(SwingBuild.sentence(effect(r, "shockwave")), "Your finisher sends two shockwaves forward.", "Shockwave x2 sentence")
	eq(SwingBuild.sentence(effect(r, "hook")), "A chain drags the enemy nearest your aim to you from further away. Recharges in 8 seconds.", "wide Hook sentence")
	for id in SwingBuild.FITTING_ORDER:
		if SwingBuild.FITTINGS[id]["kind"] != "rune":
			continue
		var e := effect(SwingBuild.resolve([id]), id)
		check(SwingBuild.sentence(e) != "", "every rune has a sentence: " + id)


# --- New bands ------------------------------------------------------------------

func test_every_hit() -> void:
	var e := effect(SwingBuild.resolve(["every_hit", "shockwave"]), "shockwave")
	eq(e["trigger"], "hit", "Every Hit moves Shockwave to every hit")
	eq(e["power"], 0.5, "Every Hit halves the strength")
	eq(SwingBuild.sentence(e), "Every hit sends a shockwave forward, at half strength.", "Every Hit sentence")
	var r := SwingBuild.resolve(["every_hit", "shards"])
	check(r["slots"][0].has("band"), "Every Hit on Shards works: they splinter")
	check(effect(r, "shards").get("splinter", false), "Every Hit makes Shards splinter")
	eq(effect(r, "shards")["power"], 0.5, "splintered Shards are half strength")
	check(SwingBuild.resolve(["every_hit", "every_hit", "shards"])["slots"][1].get("unused", false), "a second Every Hit on Shards does nothing")
	eq(SwingBuild.sentence(effect(r, "shards")), "Every hit sends twice as many shards out of the enemy's back, into whoever stands behind it, at half strength.", "Splinter sentence")


func test_saved_up() -> void:
	var e := effect(SwingBuild.resolve(["saved_up", "shockwave"]), "shockwave")
	eq(e["every"], 3, "Saved Up fires every third time")
	eq(e["power"], 3.0, "Saved Up is three times as strong")
	eq(SwingBuild.sentence(e), "Every third finisher sends a shockwave forward, three times as strong.", "Saved Up sentence")
	var r := SwingBuild.resolve(["saved_up", "saved_up", "hook"])
	eq(effect(r, "hook")["power"], 3.0, "a second Saved Up doesn't stack")
	check(r["slots"][1].get("unused", false), "the second Saved Up shows as doing nothing")
	var both := effect(SwingBuild.resolve(["every_hit", "saved_up", "shockwave"]), "shockwave")
	eq(both["power"], 1.5, "Every Hit then Saved Up: every third hit at 1.5x")
	eq(both["trigger"], "hit", "Every Hit then Saved Up still on hits")


func test_on_dodge() -> void:
	var e := effect(SwingBuild.resolve(["on_dodge", "shockwave"]), "shockwave")
	eq(e["also"], ["dodge"], "On Dodge adds the dodge trigger")
	eq(e["trigger"], "finisher", "On Dodge keeps the finisher trigger")
	eq(SwingBuild.sentence(e), "Your finisher sends a shockwave forward. Dodging does it too.", "On Dodge sentence")
	eq(effect(SwingBuild.resolve(["on_dodge", "shards"]), "shards")["also"], ["dodge"], "On Dodge works on Shards (they fly from you)")


# Leap is active since 11 November: a press, landing at the blade's reach.
func test_leap() -> void:
	var e := effect(SwingBuild.resolve(["leap"]), "leap")
	eq(e["trigger"], "active", "Leap waits for its button")
	eq(SwingBuild.FITTINGS["leap"]["use"], "press", "Leap is used with a press")
	eq(SwingBuild.sentence(e), "Leaps you to the nearest enemy and strikes it from your blade's reach. Recharges in 5 seconds.", "Leap sentence")
	var t := effect(SwingBuild.resolve(["twice", "wider", "leap"]), "leap")
	eq(SwingBuild.sentence(t), "Leaps you to the nearest enemy from further away and strikes it from your blade's reach, then the next one. Recharges in 5 seconds.", "Leap x2 wide sentence")
	eq(SwingBuild.abilities([effect(SwingBuild.resolve(["saved_up", "leap"]), "leap")])[0]["recharge"], 15.0, "Saved Up makes Leap three times as slow to recharge")
	# Every Hit on an active rune (11 November afternoon): it stays on its button,
	# and each hit you land takes half a second off its recharge.
	var auto := effect(SwingBuild.resolve(["every_hit", "leap"]), "leap")
	eq([auto["trigger"], auto["power"], auto.get("refund", 0.0)], ["active", 1.0, 0.5], "Every Hit leaves Leap on its button at full strength, with half a second back a hit")
	eq(SwingBuild.sentence(auto), "Leaps you to the nearest enemy and strikes it from your blade's reach. Recharges in 5 seconds. Each hit you land takes half a second off.", "Every Hit Leap sentence")
	check(not SwingBuild.WHEN.has("dodge_attack"), "nothing fires on an attack after a dodge any more")


# Weak Point, the new passive (11 November).
func test_weak_point() -> void:
	var e := effect(SwingBuild.resolve(["weak_point"]), "weak_point")
	eq(e["trigger"], "finisher", "Weak Point marks on the finisher")
	check(not e.has("button"), "and it is passive")
	eq(SwingBuild.sentence(e), "Your finisher marks the enemy it hits, and your next hit on a mark is a big crit.", "Weak Point sentence")
	var two := effect(SwingBuild.resolve(["twice", "wider", "weak_point"]), "weak_point")
	eq(two["count"], 2, "Twice: two marks")
	eq(SwingBuild.sentence(two), "Your finisher marks up to two enemies with bigger spots, and your next hit on a mark is a big crit.", "Weak Point x2 wide sentence")
	var every := effect(SwingBuild.resolve(["every_hit", "weak_point"]), "weak_point")
	eq([every["trigger"], every["power"]], ["hit", 0.5], "Every Hit: a mark on every hit, at half strength")
	eq(SwingBuild.sentence(every), "Every hit marks the enemy it hits, and your next hit on a mark is a smaller crit.", "Every Hit Weak Point sentence")
	var saved := effect(SwingBuild.resolve(["saved_up", "weak_point"]), "weak_point")
	eq([saved["every"], saved["power"]], [3, 3.0], "Saved Up: every third finisher, three times as strong")
	eq(SwingBuild.sentence(saved), "Every third finisher marks the enemy it hits, and your next hit on a mark is a huge crit.", "Saved Up Weak Point sentence")
	eq(effect(SwingBuild.resolve(["on_dodge", "weak_point"]), "weak_point")["also"], ["dodge"], "On Dodge: a dodge marks too")
	check(not SwingBuild.FITTINGS.has("second_wind"), "Second Wind is gone")
	# Three passive and three active sword runes (Hook waits for the hammer).
	for kind in ["sword", "bow"]:
		var passive := 0
		var active := 0
		for id in SwingBuild.FITTINGS:
			var f: Dictionary = SwingBuild.FITTINGS[id]
			if f["kind"] == "rune" and not f.get("parked", false) and f.get("weapon", "") == kind:
				if f["trigger"] == "active":
					active += 1
				else:
					passive += 1
		eq([passive, active], [3, 3], "three passive and three active %s runes" % kind)


# Up to three active runes, each on its own button (11 November; it was two).
func test_three_buttons() -> void:
	var r := SwingBuild.resolve(["whirlwind", "hook", "leap", "weak_point"])
	eq([effect(r, "whirlwind")["button"], effect(r, "hook")["button"], effect(r, "leap")["button"]], [0, 1, 2], "three active runes take buttons one, two and three")
	for i in 3:
		check(not r["slots"][i].has("unused"), "active rune %d works" % (i + 1))
	var a: Array = SwingBuild.abilities(r["effects"])
	eq(a.size(), 3, "three abilities")
	eq([a[2]["id"], a[2]["use"], a[2]["recharge"]], ["leap", "press", 5.0], "Leap: a press, 5 seconds (3 until point 39, 30 Dec 2026)")
	# (Version 90: the seat on the ring shows the rune's button, so its sentence no longer names one.)
	eq(SwingBuild.sentence(effect(r, "leap")), "Leaps you to the nearest enemy and strikes it from your blade's reach. Recharges in 5 seconds.", "the third active rune's sentence is the same as the first's: no button in it")
	for kind in ["kbm", "pad"]:
		eq([SwingBuild.ABILITY_KEYS[kind].size(), SwingBuild.ABILITY_PROMPTS[kind].size()], [3, 3], kind + " has three ability buttons")
	var s = SwingBuild.new()
	s.load_test("D")
	var d_ids: Array = []
	for ab in s.compute()["abilities"]:
		d_ids.append(ab["id"])
	eq(d_ids, ["whirlwind", "leap", "ghostwield"], "test sword D has the sword's three abilities, one on each button")
	for id in SwingBuild.TEST_SWORDS:
		check(not ("hook" in SwingBuild.TEST_SWORDS[id]["line"]), "test sword %s has no Hook (it left for the hammer)" % id)
	check(SwingBuild.fits("hook", "hammer") and not SwingBuild.fits("hook", "sword") and not SwingBuild.FITTINGS["hook"].get("parked", false), "Hook is the hammer's now: no sword can carry it")


# Ghostwield (11 November afternoon): the sword's third active rune.
func test_ghostwield() -> void:
	var f: Dictionary = SwingBuild.FITTINGS["ghostwield"]
	eq([f["trigger"], f["use"], f["recharge"], f["time"]], ["active", "press", 45.0, 8.0], "Ghostwield: press, 8 seconds, back in 45")
	check("ghostwield" in SwingBuild.FITTING_ORDER, "Ghostwield is in the forge")
	eq(SwingBuild.ghost_power(1.0), 0.35, "the ghost copies a swing at about a third of its strength")
	eq(snappedf(SwingBuild.ghost_time(1.0), 0.01), 8.0, "for 8 seconds")
	var r := SwingBuild.resolve(["whirlwind", "leap", "ghostwield", ""])
	var e := effect(r, "ghostwield")
	eq(e.get("button", -1), 2, "third on the sword, third button")
	eq(SwingBuild.sentence(e), "A ghost of your sword copies every swing for 8 seconds, at a third of its strength. Recharges in 45 seconds.", "Ghostwield sentence")
	eq(SwingBuild.abilities(r["effects"])[2]["recharge"], 45.0, "its button recharges in 45 seconds")
	# The bands, as the Game Bible lists them.
	var twice := effect(SwingBuild.resolve(["twice", "ghostwield"]), "ghostwield")
	eq(twice["count"], 2, "Twice: two copies of each swing")
	eq(SwingBuild.sentence(twice), "A ghost of your sword copies every swing twice for 8 seconds, at a third of its strength. Recharges in 45 seconds.", "Twice Ghostwield sentence")
	var wider := effect(SwingBuild.resolve(["wider", "ghostwield"]), "ghostwield")
	eq(snappedf(SwingBuild.ghost_time(float(wider["size"])), 0.01), 10.67, "Wider: a third longer, about 11 seconds instead of 8")
	eq(SwingBuild.sentence(wider), "A ghost of your sword copies every swing for 11 seconds, at a third of its strength. Recharges in 45 seconds.", "Wider Ghostwield sentence")
	check(SwingBuild.ghost_time(SwingBuild.MAX_SIZE) < 24.0, "however many Wider bands, under 24 seconds")
	var every := effect(SwingBuild.resolve(["every_hit", "ghostwield"]), "ghostwield")
	eq([every["trigger"], every.get("refund", 0.0)], ["active", 0.5], "Every Hit: the recharge rule, half a second a hit")
	var saved_r := SwingBuild.resolve(["saved_up", "ghostwield"])
	var saved := effect(saved_r, "ghostwield")
	eq(SwingBuild.ghost_power(float(saved["power"])), 1.0, "Saved Up: the ghost copies at full strength")
	eq(SwingBuild.abilities(saved_r["effects"])[0]["recharge"], 135.0, "and takes three times as long to come back")
	eq(SwingBuild.sentence(saved), "A ghost of your sword copies every swing for 8 seconds, at full strength. Recharges in 135 seconds.", "Saved Up Ghostwield sentence")
	var dodge := effect(SwingBuild.resolve(["on_dodge", "ghostwield"]), "ghostwield")
	eq(dodge["also"], ["dodge"], "On Dodge: the ghost cuts along the dodge")
	eq(SwingBuild.sentence(dodge), "A ghost of your sword copies every swing for 8 seconds, at a third of its strength. Recharges in 45 seconds. The ghost also cuts along every dodge.", "On Dodge Ghostwield sentence")
	# Two Ghostwield runes share one button; a fourth kind of active rune has none.
	var two := SwingBuild.resolve(["ghostwield", "ghostwield"])
	eq(SwingBuild.abilities(two["effects"]).size(), 1, "two Ghostwield runes share a button")
	check(SwingBuild.resolve(["whirlwind", "leap", "ghostwield", "hook"])["slots"][3].get("unused", false), "a fourth kind of active rune has no button")


# --- Rule-benders ----------------------------------------------------------------

func test_mirror() -> void:
	var r := SwingBuild.resolve(["twice", "shockwave", "mirror"])
	eq(r["effects"].size(), 2, "Mirror above a rune makes a second copy of it")
	eq(r["effects"][1]["id"], "shockwave", "the copy is the same rune")
	eq(r["effects"][1]["count"], 1, "the copy doesn't get the bands below the original")
	check(r["effects"][1]["mirror"], "the copy is marked as a Mirror")
	var b := SwingBuild.resolve(["wider", "mirror", "hook"])
	eq(effect(b, "hook")["size"], 1.85, "Mirror above a band counts as a second band")
	check(b["slots"][1].get("mirror", false) and b["slots"][1].has("band"), "a mirrored band is grouped with its rune")
	check(SwingBuild.resolve(["mirror", "hook"])["slots"][0].get("unused", false), "Mirror with nothing below does nothing")
	var gap := SwingBuild.resolve(["hook", "", "mirror"])
	eq(gap["effects"].size(), 2, "Mirror skips empty slots to find what to copy")


func test_relay() -> void:
	var r := SwingBuild.resolve(["twice", "shockwave", "relay", "hook"])
	eq(effect(r, "shockwave")["count"], 2, "Relay: the rune below keeps its bands")
	eq(effect(r, "hook")["count"], 2, "Relay: the next rune above gets them too")
	var s := SwingBuild.resolve(["twice", "shockwave", "relay", "wider", "hook"])
	eq(effect(s, "hook")["count"], 2, "Relay plus Hook's own band: Twice")
	eq(effect(s, "hook")["size"], 1.6, "Relay plus Hook's own band: Wider")
	check(SwingBuild.resolve(["relay", "hook"])["slots"][0].get("unused", false), "Relay with no rune below does nothing")
	check(SwingBuild.resolve(["hook", "relay"])["slots"][1].get("unused", false), "Relay with no rune above does nothing")
	check(SwingBuild.resolve(["hook", "twice", "relay", "shards"])["slots"][2].get("unused", false), "Relay needs the rune right below it")


func test_one_bender_per_sword() -> void:
	var r := SwingBuild.resolve(["hook", "mirror", "relay", "shards"])
	check(r["slots"][2].get("unused", false), "a second rule-bender does nothing")
	eq(r["effects"].size(), 3, "the first rule-bender (Mirror) still works")


# --- Gilded grip: the ruby slot doubles what's in it (Darren, 6 November) ----------

func test_gilded_ruby() -> void:
	var b = SwingBuild.new()
	b.set_grip("gilded_grip")
	b.set_blade("iron_broadsword")
	check(not SwingBuild.GRIPS["gilded_grip"].get("locked", false), "the Gilded grip is unlocked")
	b.line = ["", "shockwave", "", ""]
	eq(b.compute()["effects"][0]["count"], 2, "a rune in the ruby slot fires twice")
	b.line = ["twice", "shockwave", "", ""]
	eq(b.compute()["effects"][0]["count"], 3, "ruby plus Twice: three fires (the cap)")
	b.line = ["twice", "twice", "shockwave", ""]
	eq(b.compute()["effects"][0]["count"], SwingBuild.MAX_COUNT, "a band in the ruby slot still respects the Twice cap")
	b.line = ["", "wider", "hook", ""]
	eq(b.compute()["effects"][0]["size"], 1.85, "Wider in the ruby slot counts as two Widers")
	b.line = ["shockwave", "", "hook", ""]
	eq(b.compute()["effects"][0]["count"], 1, "a rune in the bottom (plain) slot is not doubled")
	eq(b.compute()["effects"][1]["count"], 1, "blade slots are not doubled")
	b.line = ["", "saved_up", "hook", ""]
	eq(b.compute()["effects"][0]["power"], 3.0, "Saved Up in the ruby slot doesn't go past its max")
	check(b.compute()["slot_info"][1].has("band"), "Saved Up in the ruby slot still works")
	# Version 96: the ruby seat has a line of its own in the summary, after the runes, saying what is in it and what
	# the ruby does to it; no rune's line names it.
	var ruby_of := func(line: Array) -> Array:
		b.line = line
		var s: Array = SwingBuild.summary(b.compute())
		return s[-1]["words"] if not s.is_empty() and s[-1]["mark"] == "ruby" else []
	eq(ruby_of.call(["", "", "", ""]), ["Ruby:", "doubles what is set in it"], "an empty ruby seat says what it would do")
	eq(ruby_of.call(["", "shockwave", "", ""]), ["Ruby:", "Shockwave once more"], "a rune in the ruby seat")
	eq(ruby_of.call(["", "wider", "hook", ""]), ["Ruby:", "Wider counts as two"], "a thread in the ruby seat")
	eq(ruby_of.call(["", "twice", "", ""]), ["Ruby:", "Twice does nothing yet"], "a thread with no rune to change")
	eq(ruby_of.call(["", "mirror", "hook", ""]).size(), 2, "a rule-bender in the ruby seat has a line")
	b.line = ["twice", "shockwave", "wider", "hook"]
	var said: Array = SwingBuild.summary(b.compute())
	eq(said.size(), 3, "two runes and the ruby seat")
	eq(said[0]["words"], ["Shockwave", "twice"], "the ruby's doubling is not a thread word on the rune's line")
	eq(said[2]["mark"], "ruby", "the ruby seat's line comes last")
	eq(SwingBuild.name_ink("ruby"), SwingBuild.RUBY_INK, "the seat's name in the ruby's ink")
	eq(SwingBuild.name_ink("active"), SwingBuild.RUNE_INK["active"], "a rune's name in its rune's")
	eq(SwingBuild.rest_ink("passive"), SwingBuild.THREAD_INK, "threads' words in bronze")
	b.set_grip("wrapped_grip")
	b.line = ["", "shockwave", "", ""]
	check(SwingBuild.summary(b.compute()).all(func(e): return e["mark"] != "ruby"), "no ruby line without a ruby seat")
	eq(SwingBuild.said_words({"mark": "ruby", "words": ["Ruby:", "Wider counts as two"]}), ["Ruby:", "Wider", "counts", "as", "two"], "the ruby's words break one by one")
	eq(SwingBuild.said_words({"mark": "active", "words": ["Leap", "twice", "wider"]}), ["Leap", "twice,", "wider"], "a rune's threads with commas")
	var gem: Texture2D = preload("res://scripts/art.gd").texture("swing/ui/mark_ruby.png")
	check(gem != null and gem.get_size() == Vector2(7, 8), "the ruby's picture (7 by 8, cut from the grip)")


# --- Whirlwind replaces Second Wind (Darren, 6 November) -----------------------------

func test_whirlwind() -> void:
	var e := effect(SwingBuild.resolve(["twice", "wider", "whirlwind"]), "whirlwind")
	eq(e["trigger"], "active", "Whirlwind waits for its button")
	eq(SwingBuild.sentence(e), "Spins for up to ten turns, cutting everything around you, in a bigger circle. Recharges in 7 seconds.", "Whirlwind x2 wide sentence")
	eq(SwingBuild.sentence(effect(SwingBuild.resolve(["on_dodge", "whirlwind"]), "whirlwind")), "Spins for up to six turns, cutting everything around you. Recharges in 7 seconds. Dodging does it too.", "Whirlwind on dodge")


# --- Active and passive runes (Darren, 10 November) ----------------------------------

func test_active_runes() -> void:
	for id in ["shockwave", "shards", "weak_point"]:
		check(SwingBuild.FITTINGS[id]["trigger"] != "active", id + " is passive")
	eq(SwingBuild.FITTINGS["hook"]["use"], "press", "Hook is used with a press")
	eq(SwingBuild.FITTINGS["whirlwind"]["use"], "hold", "Whirlwind is used by holding")
	# Buttons go in the order the runes sit on the sword, grip to tip.
	var r := SwingBuild.resolve(["hook", "shockwave", "whirlwind"])
	eq(effect(r, "hook")["button"], 0, "the lowest active rune gets button one")
	eq(effect(r, "whirlwind")["button"], 1, "the next one up gets button two")
	check(not effect(r, "shockwave").has("button"), "a passive rune has no button")
	eq(effect(SwingBuild.resolve(["whirlwind", "hook"]), "whirlwind")["button"], 0, "swap them and the buttons swap")
	var a: Array = SwingBuild.abilities(r["effects"])
	eq(a.size(), 2, "two active runes, two abilities")
	eq([a[0]["id"], a[0]["use"], a[0]["recharge"]], ["hook", "press", 8.0], "Hook: a press, 8 seconds")
	eq([a[1]["id"], a[1]["use"], a[1]["recharge"], a[1]["turns"]], ["whirlwind", "hold", 7.0, 6], "Whirlwind: a hold, 7 seconds, six turns (6 until point 39, 30 Dec 2026)")
	# Only one of each rune works (21 November): a second copy does nothing, and
	# the forge marks it with a red X. The threads before it are left unused too.
	var two := SwingBuild.resolve(["hook", "wider", "hook"])
	eq(two["effects"].size(), 1, "a second Hook adds nothing")
	eq(SwingBuild.abilities(two["effects"])[0]["effects"], [0], "one press fires the one Hook")
	check(two["slots"][2].get("dup", false) and two["slots"][2].get("unused", false), "the second copy is marked as a duplicate that does nothing")
	eq(two["slots"][2].get("why", ""), "A second Hook does nothing: only one of each rune works.", "and says why")
	check(not two["slots"][0].get("dup", false), "the first copy is not marked")
	# Bands still change them.
	eq(SwingBuild.abilities(SwingBuild.resolve(["twice", "whirlwind"])["effects"])[0]["turns"], 10, "Twice gives Whirlwind ten turns, not twelve (WHIRL_TWICE, version 172)")
	eq(SwingBuild.abilities(SwingBuild.resolve(["twice", "twice", "twice", "whirlwind"])["effects"])[0]["turns"], 14, "capped at three times (6 + 2 x 0.65 x 6, version 172)")
	eq(effect(SwingBuild.resolve(["twice", "hook"]), "hook")["count"], 2, "Twice makes a press of Hook fire twice")
	eq(effect(SwingBuild.resolve(["wider", "whirlwind"]), "whirlwind")["size"], 1.6, "Wider makes Whirlwind bigger")
	var saved := effect(SwingBuild.resolve(["saved_up", "hook"]), "hook")
	eq([saved["power"], saved["every"]], [3.0, 3], "Saved Up is marked on Hook (in play it stuns what the chain drags in: see tests/combat_rules.gd)")
	eq(SwingBuild.abilities([saved])[0]["recharge"], 24.0, "and makes it three times as slow to recharge")
	eq(SwingBuild.sentence(saved), "A chain drags the enemy nearest your aim to you, stunned for 2 seconds. Recharges in 24 seconds.", "Saved Up Hook sentence")
	eq(SwingBuild.sentence(effect(SwingBuild.resolve(["twice", "hook"]), "hook")), "A chain drags the enemy nearest your aim to you, then another. Recharges in 8 seconds.", "Twice Hook sentence")
	eq(SwingBuild.sentence(effect(SwingBuild.resolve(["on_dodge", "hook"]), "hook")), "A chain drags the enemy nearest your aim to you. Recharges in 8 seconds. Dodging throws a quick one at the nearest enemy.", "On Dodge Hook sentence")
	var auto := effect(SwingBuild.resolve(["every_hit", "whirlwind"]), "whirlwind")
	eq([auto["trigger"], auto.get("button", -1)], ["active", 0], "Every Hit leaves Whirlwind on its button")
	eq(SwingBuild.sentence(auto), "Spins for up to six turns, cutting everything around you. Recharges in 7 seconds. Each hit you land takes half a second off.", "Every Hit Whirlwind sentence")
	eq(SwingBuild.abilities([auto])[0]["refund"], 0.5, "and its ability gets half a second back for each hit")
	eq(SwingBuild.abilities([effect(SwingBuild.resolve(["whirlwind"]), "whirlwind")])[0]["refund"], 0.0, "without the band there is nothing back")
	check(SwingBuild.resolve(["every_hit", "every_hit", "whirlwind"])["slots"][1].get("unused", false), "a second Every Hit on an active rune does nothing")
	var dodge := effect(SwingBuild.resolve(["on_dodge", "hook"]), "hook")
	eq([dodge["trigger"], dodge["also"]], ["active", ["dodge"]], "On Dodge keeps Hook on its button and adds the dodge")
	# The Gilded grip's ruby slot and the sentences' button names.
	var ruby := effect(SwingBuild.resolve(["", "whirlwind"], 1), "whirlwind")
	eq(SwingBuild.abilities([ruby])[0]["turns"], 10, "the ruby slot gives Whirlwind ten turns, as Twice does")
	var second := effect(SwingBuild.resolve(["whirlwind", "hook"]), "hook")
	eq([int(second["button"]), SwingBuild.sentence(second)], [1, "A chain drags the enemy nearest your aim to you. Recharges in 8 seconds."], "the second active rune is on the second button, and its sentence does not say so (the ring shows it)")
	# The whole sword.
	var s = SwingBuild.new()
	s.load_test("C")
	var stats: Dictionary = s.compute()
	eq(stats["abilities"].size(), 2, "test sword C has two abilities")
	eq(stats["abilities"][0]["id"], "whirlwind", "Whirlwind on button one")
	eq(effect({"effects": stats["effects"]}, "shockwave")["count"], 2, "and Shockwave twice, by itself")


func test_shards() -> void:
	var e := effect(SwingBuild.resolve(["twice", "wider", "shards"]), "shards")
	eq(e["trigger"], "hit", "Shards fire on every hit")
	eq(SwingBuild.sentence(e), "Every hit sends two bursts of shards out of the enemy's back, into whoever stands behind it, from further away.", "Shards x2 wide sentence")
	eq(SwingBuild.sentence(effect(SwingBuild.resolve(["shards"]), "shards")), "Every hit sends shards out of the enemy's back, into whoever stands behind it.", "Shards sentence")
	check(not SwingBuild.FITTINGS.has("cleave"), "Cleave is gone")


func test_pommels() -> void:
	var b = SwingBuild.new()
	eq(b.pommel, "plain_pommel", "swords start with the plain pommel")
	var base: Dictionary = b.compute()
	var slots_before: int = b.slot_count()
	b.set_pommel("keen_pommel")
	eq(snappedf(b.compute()["crit"] - base["crit"], 0.001), 0.08, "Keen pommel: +8% crit chance")
	b.set_pommel("heavy_pommel")
	eq(snappedf(b.compute()["crit_damage"] - base["crit_damage"], 0.001), 0.4, "Heavy pommel: +40% crit damage")
	b.set_pommel("light_pommel")
	eq(snappedf(b.compute()["speed"] / base["speed"], 0.001), 1.1, "Light pommel: +10% swing speed")
	eq(b.slot_count(), slots_before, "pommels add no slots")


# --- The six blade shapes (Game Bible, 11 November) --------------------------------

func test_blade_shapes() -> void:
	eq(SwingBuild.SHAPE_ORDER.size(), 6, "there are six blade shapes")
	eq(SwingBuild.BLADE_ORDER.size(), 6, "and an iron blade of each")
	var broad := SwingBuild.blade_info("iron_broadsword")
	eq(broad["damage"], 7.0, "the iron broadsword does 7 damage (Darren's lab, version 57; 11 before)")
	var base_time := 0.0
	for id in SwingBuild.BLADE_ORDER:
		var b := SwingBuild.blade_info(id)
		eq(b["slots"], 2, id + ": every iron shape has two slots")
		eq((b["chain"] as Array).size(), 3, id + ": a three-hit chain")
		var power := 0.0
		var time := 0.0
		for m in b["chain"]:
			check(Player.MOVES.has(m), id + ": the move '%s' exists" % m)
			check(SwingBuild.MOVE_NAMES.has(m), id + ": the move '%s' has a name" % m)
			power += float(Player.MOVES[m]["power"])
			time += float(Player.MOVES[m]["time"])
		eq(snappedf(power, 0.001), 3.1, id + ": a chain is 1 + 1 + 1.1 hits (Darren's lab, version 57; 1.5 before)")
		if base_time == 0.0:
			base_time = time
		eq(snappedf(time, 0.001), snappedf(base_time, 0.001), id + ": every chain takes the same time at speed 1")
		# Shape is a way of playing, not more power: damage a second within a tenth of the broadsword's.
		var dps: float = float(b["damage"]) * float(b["speed"]) / (float(broad["damage"]) * float(broad["speed"]))
		check(dps >= 0.9 and dps <= 1.1, "%s: damage a second within 10%% of the broadsword (%.2f)" % [id, dps])
	check(is_equal_approx(SwingBuild.blade_info("iron_dagger")["damage"], 3.15), "dagger: 0.45 of the broadsword's damage")
	eq(SwingBuild.blade_info("iron_dagger")["speed"], 2.2, "dagger: 2.2x speed (Darren, 22 December 2026: bigger gaps between the types; 1.6 before)")
	eq(SwingBuild.blade_info("iron_dagger")["swing_move"], 1.0, "dagger: full speed while attacking")
	eq(SwingBuild.blade_info("iron_sabre")["crit"], 0.15, "sabre: +15% crit chance")
	eq(SwingBuild.blade_info("iron_rapier")["reach"], 1.4, "rapier: 1.4x reach (the longest thrust stays as long as before the weapons batch)")
	eq(int(Player.MOVES["thrust"]["max_hits"]), 2, "rapier: a thrust goes through to a second enemy")
	eq(str(Player.MOVES["thrust"]["shape"]), "line", "rapier: thrusts are a straight line")
	check(float(Player.MOVES["chop"]["knock"]) > float(Player.MOVES["slash"]["knock"]) * 1.5, "falchion: big knockback")
	check(float(Player.MOVES["cleave"]["stun"]) >= 0.6, "falchion: the finisher staggers")
	eq(SwingBuild.blade_info("iron_greatsword")["swing_move"], 0.5, "greatsword: 50% speed while swinging")
	check(is_equal_approx(SwingBuild.blade_info("iron_greatsword")["damage"], 15.75), "greatsword: 2.25 of the broadsword's damage")
	eq(float(Player.MOVES["great_sweep"]["arc"]), 180.0, "greatsword: sweeps half a circle")
	eq(float(Player.MOVES["dagger_slash"]["arc"]), 60.0, "dagger: a 60 degree slash")
	eq(float(Player.MOVES["sabre_slash"]["arc"]), 160.0, "sabre: 160 degree cuts")
	eq(float(Player.MOVES["slash"]["arc"]), 120.0, "broadsword: 120 degree slashes")
	eq(float(Player.MOVES["overhead"]["power"]), 1.1, "broadsword: the finisher is 1.1 hits (Darren's lab, version 57)")
	# The tutorial's blades are broadswords in softer stuff.
	eq(SwingBuild.blade_info("wooden_blade")["damage"], 3.0, "wooden blade: 3 damage (Darren's lab, version 57)")
	eq(SwingBuild.blade_info("tin_blade")["damage"], 5.0, "tin blade: 5 damage (Darren's lab, version 57)")
	eq(SwingBuild.blade_info("tin_blade")["chain"], broad["chain"], "tin blade: the broadsword's chain")
	# Slots never make a part weaker: a grip with more of them swings just as fast.
	var b = SwingBuild.new()
	b.set_blade("iron_broadsword")
	b.set_grip("wooden_grip")
	var one: float = b.compute()["speed"]
	b.set_grip("long_grip")
	eq(b.compute()["speed"], one, "a three-slot grip swings as fast as a one-slot grip")
	b.set_blade("iron_sabre")
	eq(snappedf(b.compute()["crit"], 0.001), snappedf(SwingBuild.BASE_CRIT + 0.15, 0.001), "a sabre's crit chance reaches the sword")
	eq(b.compute()["steps"][1]["name"], "backslash", "steps carry the move's name for the screen")


## Loadout presets (Game Bible, 11 November): three saved swords, one click to switch.
# --- What each thread adds, a line each (Darren, 21 November) --------------------------

func _threads(line: Array, id: String) -> Array:
	var out: Array = []
	for th in SwingBuild.thread_lines(effect(SwingBuild.resolve(line), id)):
		out.append("%s: %s" % [th["name"], th["text"]])
	return out


func test_thread_lines() -> void:
	var e := effect(SwingBuild.resolve(["twice", "wider", "whirlwind"]), "whirlwind")
	eq(SwingBuild.base_sentence(e), "Spins for up to six turns, cutting everything around you. Recharges in 7 seconds.", "the bare rune's sentence leaves the threads out")
	eq(SwingBuild.base_sentence(e), SwingBuild.sentence(effect(SwingBuild.resolve(["whirlwind"]), "whirlwind")), "it is the sentence of the rune alone")
	eq(_threads(["twice", "wider", "whirlwind"], "whirlwind"), ["Twice: up to ten turns", "Wider: a bigger circle"], "each thread on Whirlwind has its own line, in ring order")
	eq(_threads(["twice", "twice", "whirlwind"], "whirlwind"), ["Twice x2: up to fourteen turns"], "two of a thread are one line")
	eq(_threads(["whirlwind"], "whirlwind"), [], "a rune with no threads has none")
	eq(_threads(["every_hit", "leap"], "leap"), ["Every Hit: each hit takes half a second off"], "Every Hit on an active rune")
	eq(_threads(["every_hit", "shockwave"], "shockwave"), ["Every Hit: on every hit, at half strength"], "and on a passive one")
	eq(_threads(["saved_up", "on_dodge", "leap"], "leap"), ["Saved Up: three times as strong, but recharges in 15 seconds", "On Dodge: every third dodge does it too"], "Saved Up and On Dodge on Leap")
	eq(_threads(["wider", "ghostwield"], "ghostwield"), ["Wider: the ghost stays 11 seconds"], "Wider on Ghostwield says the seconds")
	eq(_threads(["every_hit", "every_hit", "whirlwind"], "whirlwind"), ["Every Hit: each hit takes half a second off"], "a thread that does nothing more has no second line")
	# A second active rune's bare sentence is the first's: no button in it.
	var second := effect(SwingBuild.resolve(["whirlwind", "twice", "leap"]), "leap")
	eq(SwingBuild.base_sentence(second), SwingBuild.sentence(effect(SwingBuild.resolve(["leap"]), "leap")), "the bare sentence is the rune's alone, whichever button it is on")
	# The gilded grip's ruby seat is a line too.
	var ruby := effect(SwingBuild.resolve(["", "shockwave"], 1), "shockwave")
	eq(SwingBuild.thread_lines(ruby).size(), 1, "the ruby seat has a line")
	eq(str(SwingBuild.thread_lines(ruby)[0]["name"]), "Ruby seat", "named for the seat")


## Darren, 1 December, when the ring began to show each active rune's button on
## its seat: "keep the descriptions simple. It shows the button now so no need to
## say "hold right click" etc. And state what the thread does but don't need to
## say what it doesn't like "not six"". Every rune of every weapon, alone and
## under each thread and each pair of threads.
func test_plain_words() -> void:
	var threads := ["twice", "wider", "every_hit", "saved_up", "on_dodge"]
	var tried := 0
	for id in SwingBuild.FITTINGS:
		if SwingBuild.FITTINGS[id]["kind"] != "rune":
			continue
		var lines: Array = [[id]]
		for a in threads:
			lines.append([a, id])
			for b in threads:
				lines.append([a, b, id])
		for line in lines:
			var e = null
			for x in SwingBuild.resolve(line)["effects"]:
				if str(x["id"]) == id:
					e = x
			if e == null:
				continue
			tried += 1
			for text in [SwingBuild.sentence(e), SwingBuild.base_sentence(e)]:
				var said := str(text)
				var bad: bool = said == "" or said.left(1) != said.left(1).to_upper()
				for word in ["Press ", "Hold ", "right mouse", "button", "let go", " RB", " LB"]:
					bad = bad or said.contains(word)
				for key in SwingBuild.ABILITY_KEYS["kbm"] + SwingBuild.ABILITY_KEYS["pad"]:
					bad = bad or said.begins_with(str(key) + ":") or said.contains(" %s:" % key)
				if bad:
					check(false, "a sentence names a button or does not start with a capital (%s): %s" % [line, said])
			for th in SwingBuild.thread_lines(e):
				if str(th["text"]).contains(", not ") or str(th["text"]).contains("instead of"):
					check(false, "a thread's line says what it replaces (%s): %s" % [line, th["text"]])
	check(tried > 400, "every rune was read alone and under one and two threads (%d sentences)" % tried)


func test_presets() -> void:
	check(SwingBuild.valid_data(SwingBuild.new().get_data()), "a new sword (wooden blade, wooden grip) is a valid one")
	var b := SwingBuild.new()
	var emitted := [0]
	b.changed.connect(func(): emitted[0] += 1)
	b.load_test("D")
	var first: Array = b.get_data()
	eq(b.preset, 0, "a sword starts on preset A")
	eq(b.preset_sword(0), first, "the chosen preset is the sword in the hand")
	check(b.preset_sword(1) == null and b.preset_sword(2) == null, "B and C start empty")
	emitted[0] = 0
	eq(b.use_preset(1), [], "switching to an empty preset leaves nothing off")
	eq(emitted[0], 1, "switching presets announces the change once")
	eq(b.preset, 1, "now on preset B")
	eq(b.get_data(), first, "an empty preset starts as a copy of the sword in the hand")
	b.set_blade("iron_greatsword")
	b.set_grip("long_grip")
	b.line = ["shockwave", "twice", "wider", "weak_point", "leap"]
	b.set_pommel("heavy_pommel")
	var second: Array = b.get_data()
	eq(b.preset_sword(0), first, "preset A still holds the first sword")
	b.use_preset(0)
	eq(b.get_data(), first, "back on A: the whole first sword, in one go")
	eq(b.preset_sword(1), second, "and B kept the second one (blade, grip, pommel, runes and bands)")
	b.use_preset(1)
	eq(b.get_data(), second, "back on B: the whole second sword")
	check(SwingBuild.valid_data(b.get_data()), "a sword loaded from a preset is one the other computer accepts")
	eq(b.use_preset(1), [], "choosing the preset you are on does nothing")
	eq(b.use_preset(7), [], "there are only three")
	eq(b.preset, 1, "still on B")
	b.preset_names[1] = "Bossing"
	eq(b.preset_title(1), "Preset B: Bossing", "a named preset reads as the Bible writes it")
	eq(b.preset_title(2), "Preset C", "one with no name is just its letter")
	# A saved part the player no longer owns is left off, and the rest still loads.
	b.use_preset(0)
	var owned := ["iron_broadsword", "iron_greatsword", "wrapped_grip", "plain_pommel", "heavy_pommel",
		"shockwave", "twice", "weak_point", "whirlwind", "leap"]
	eq(SwingBuild.parts_missing(b.preset_sword(1), owned), ["long_grip", "wider"], "the parts of B that aren't owned any more")
	eq(SwingBuild.parts_missing(b.preset_sword(1), null), [], "owning everything, nothing is missing")
	eq(SwingBuild.parts_missing(null, owned), [], "an empty preset has nothing missing")
	eq(b.use_preset(1, owned), ["long_grip", "wider"], "loading B says what it left off")
	eq(b.blade, "iron_greatsword", "the blade it does own goes on")
	eq(b.grip, "wrapped_grip", "the grip it doesn't own stays as it was")
	eq(b.pommel, "heavy_pommel", "the pommel goes on")
	eq(b.line, ["shockwave", "twice", "weak_point", "leap"], "grip slots keep the grip's fittings, blade slots the blade's, the missing band is left off")
	check(SwingBuild.valid_data(b.get_data()), "and the sword is still a valid one")


## Version 80: every part's picture in the hand has a 1 px outline round it, so
## it is 2 px bigger than its numbers say and is drawn 1 px up and left. The part
## inside stays where the numbers put it (its pivot, slots and pommel seat).
func test_hand_pictures() -> void:
	# Version 115 (Darren 4 Dec: "Add these into game"): every part has the new art, cut by tools/new_art/cut_weapons.py,
	# each picture with its own offset ("at") in art/swing/new/parts.json; the old pictures' rule is kept for any other.
	if _new_hand_pictures():
		return
	for w in ["sword", "hammer", "staff"]:
		for id in SwingBuild.heads_of(w):
			var tex := SwordArt.part_texture("blades", id, "hand")
			check(tex != null and SwordArt.pad(tex, SwordArt.blade_size(id, "hand")) == Vector2.ONE, "%s: its outlined picture is drawn 1 px up and left" % id)
		for id in SwingBuild.grips_of(w):
			var tex := SwordArt.part_texture("grips", id, "hand")
			check(tex != null and SwordArt.pad(tex, SwordArt.grip_size(id, "hand")) == Vector2.ONE, "%s: its outlined picture is drawn 1 px up and left" % id)
		for id in SwingBuild.butts_of(w):
			var tex := SwordArt.part_texture("pommels", id, "hand")
			check(tex != null and SwordArt.pad(tex, SwordArt.pommel_size(id, "hand")) == Vector2.ONE, "%s: its outlined picture is drawn 1 px up and left" % id)
	# A picture without an outline is drawn where it always was.
	var plain := ImageTexture.create_from_image(Image.create(7, 19, false, Image.FORMAT_RGBA8))
	eq(SwordArt.pad(plain, Vector2(7, 19)), Vector2.ZERO, "a picture the size of its numbers has no pad")
	for id in SwingBuild.LIMBS:
		var tex := Art.texture("swing/bow/limbs/%s_hand.png" % id)
		var info: Dictionary = BowArt.data().get("limbs", {}).get(id, {}).get("hand", {})
		var fr: Array = info.get("frame", [0, 0])
		var fw := float(tex.get_width()) / maxi(int(info.get("frames", 3)), 1)
		check(fw == float(fr[0]) + 2.0 and float(tex.get_height()) == float(fr[1]) + 2.0, "%s: each frame has its 1 px outline" % id)
	# The small fist is an even size, so it is put on whole pixels.
	var fist := Art.texture("body/hand.png")
	check(fist != null and fist.get_size() == Vector2(5, 4), "the small fist is 5 by 4")

## The new art's hand pictures: each is drawn from its own offset, and the part inside reaches the size its numbers say.
func _new_hand_pictures() -> bool:
	var any := false
	for w in ["sword", "hammer", "staff"]:
		for pair in [["blades", SwingBuild.heads_of(w)], ["grips", SwingBuild.grips_of(w)], ["pommels", SwingBuild.butts_of(w)]]:
			for id in pair[1]:
				if not SwordArt.is_new(pair[0], id):
					continue
				any = true
				var tex := SwordArt.part_texture(pair[0], id, "hand")
				check(tex != null, "%s: the new art has its picture in the hand" % id)
				if tex == null:
					continue
				var size: Vector2 = SwordArt.blade_size(id, "hand") if pair[0] == "blades" else (SwordArt.grip_size(id, "hand") if pair[0] == "grips" else SwordArt.pommel_size(id, "hand"))
				var off := SwordArt.pic_off(pair[0], id, "hand", tex, size)
				check(off.x <= 0.0 and off.x + tex.get_width() >= 1.0, "%s: its new picture is drawn from its own offset, over its join" % id)
	for id in SwingBuild.LIMBS:
		if not BowArt.is_new("limbs", id):
			continue
		any = true
		var tex := BowArt._pic("limbs", id, "hand")
		var info := BowArt._part("limbs", id, "hand")
		var fr: Array = info.get("frame", [0, 0])
		check(tex != null and tex.get_width() == int(fr[0]) * maxi(int(info.get("frames", 3)), 1) and tex.get_height() == int(fr[1]),
			"%s: the new bow's strip is three frames of its own size" % id)
	return any
