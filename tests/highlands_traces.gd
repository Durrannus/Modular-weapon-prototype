extends SceneTree
## Checks for the ground that remembers (traces.gd, mix_art.gd, brew_shelf.gd, and what of it is in farm.gd, brews.gd and where each
## plant is felt): the table and its pictures, a bed's memory, touched heather, the brewing stand's two places, what each plant does
## in a potion, the pairs, and that all of it is saved and an older save opens without it.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_traces.gd [-- only=lists|bed|stand|bar|walk|loot|body|foes|pairs|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Traces := preload("res://scripts/highlands/traces.gd")
const MixArt := preload("res://scripts/highlands/mix_art.gd")
const Look := preload("res://scripts/highlands/farm_look.gd")
const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Brews := preload("res://scripts/highlands/brews.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const Heard := preload("res://scripts/highlands/noise.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Sparks := preload("res://scripts/highlands/forge_sparks.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const Sim := preload("res://scripts/sim.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const T := 32.0

var fails := 0
var checks := 0
var only := ""
var g
var p
var bag: Bag
var bed := Vector2i(-1, -1)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_traces_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	await _frames(2)
	if only in ["", "lists"]:
		_lists()
	for part in ["bed", "stand", "bar", "walk", "loot", "body", "foes", "pairs", "saved"]:
		if only in ["", part]:
			await call("_" + part)
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)


func _open(save := {}, who := []) -> void:
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = WORLD
	g.world_save = save
	g.characters = who
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(4)
	p = g.players[0]
	bag = g.tools.bag_of(0)
	if bed.x < 0:
		var c := Vector2i(p.global_position / T)
		for k in 6400:
			var t := c + Vector2i(k % 80 - 40, k / 80 - 40)
			if range(4).all(func(n): return g.farm.why_hoe(t + Vector2i(n % 2, n / 2)) == "") and (bed.x < 0 or t.distance_to(c) < bed.distance_to(c)):
				bed = t


func _shut() -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	g = null
	await _frames(2)


## Something of this kind has been drunk, with these plants in it.
func _drink(by: Array, id := "mending") -> void:
	for one in g.brews.left[0].keys():
		g.brews.left[0].erase(one)
	g.brews.mixed[0].clear()
	g.brews._add_up(0)
	_more(by, id)


func _more(by: Array, id := "mending") -> void:
	var whole := Traces.touched(id, by)
	bag.add(whole, 1)
	g.brews.drink(0, whole)


# --- The table ---------------------------------------------------------------------------------------------------------------------

func _lists() -> void:
	var all: Array = Traces.PLANTS.keys()
	_check(all.size() == 18 and Plants.PLANTS.keys().all(func(q): return q == Traces.HEATHER or all.has(q)), "every plant that has a seed leaves something, but heather itself (%d)" % all.size())
	_check(all.all(func(q): return q == Traces.SURPRISE or Traces.MUCH.has(q)) and Traces.MUCH.keys().all(func(q): return all.has(q)), "each has its number, but the toadstool, which turns into another")
	_check(all.all(func(q): return Traces.PLANTS[q].size() == 2 and Traces.PLANTS[q].all(func(w): return w.length() < 60 and w.ends_with("."))), "each says in one short line what it does, once and twice over")
	_check(Traces.PAIRS.all(func(r): return r.size() == 3 and r[0] < r[1] and all.has(r[0]) and all.has(r[1])), "the pairs are of plants there are, by the alphabet")
	_check(Traces.touched("swiftfoot", ["sloe", "harebell"]) == "swiftfoot=harebell+sloe" and Traces.touched("mending", []) == "mending" and Traces.touched("mending", ["nonsense"]) == "mending", "a mix has one name whichever went in first")
	_check(Traces.base("swiftfoot=harebell+sloe") == "swiftfoot" and Traces.plants("swiftfoot=harebell+sloe") == ["harebell", "sloe"] and Traces.plants("heather") == [], "and tells what is in it")
	var part := "part:rapier~rare~bronze~5:0"
	_check(Traces.makes_sense(part) and Traces.base(part) == part and Traces.plants(part).is_empty(), "a weapon part's own name is left alone (%s)" % part)
	var good := ["heather", "stone", "heather=sloe", "mending=sloe", "mending=sloe+sloe", "mending=sloe+thistle"]
	var bad := ["heather=", "heather=nonsense", "heather=sloe+sloe", "mending=thistle+sloe", "mending=sloe+sloe+sloe", "stone=sloe", "mending=sloe+", "mending=sloe=sloe"]
	_check(good.all(Traces.makes_sense) and not bad.any(Traces.makes_sense), "what a save says of it is looked at (%s)" % str(bad.filter(Traces.makes_sense)))
	var seen := {}
	for k in 400:
		seen[Traces.surprise(float(k) / 400.0)] = true
	_check(seen.size() == 17 and not seen.has(Traces.SURPRISE), "a toadstool turns into any of the seventeen others")
	# In the bag.
	_check(Bag.name_of("heather=harebell") == "Harebell heather" and Bag.name_of("heather=bog_cotton") == "Bog cotton heather" and Bag.name_of("heather=reeds") == "Reed heather" and Bag.name_of("swiftfoot=harebell") == Bag.name_of("swiftfoot"), "touched heather is called by its plant, a potion keeps its name")
	_check(Bag.text_of("heather=sloe") == "In a potion: a little more health." and Bag.text_of("mending=sloe+thistle").ends_with("Whoever hits you is pricked. A little more health. Whoever hits you is pushed back."), "and says what it does (\"%s\")" % Bag.text_of("mending=sloe+thistle"))
	var b := Bag.new()
	b.add("heather", 60)
	b.add("heather=harebell", 60)
	b.add("heather=sloe", 1)
	b.add("mending=sloe", 1)
	b.add("mending", 1)
	_check(b.slots.size() == 5 and b.count("heather") == 60 and b.count("heather=harebell") == 60, "different ones never lie in one stack")
	b.add("heather=harebell", 60)
	_check(b.slots.size() == 6 and Bag.stack_of("heather=harebell") == Bag.STACK and Bag.stack_of("mending=sloe") == Bag.stack_of("mending"), "the same ones do, as many as of the plain")
	var back := Bag.new()
	back.set_data(JSON.parse_string(JSON.stringify(b.data())))
	_check(str(back.data()) == str(b.data()), "a save keeps them")
	back.set_data([["heather=nonsense", 3], ["mending=thistle+sloe", 2], ["heather=sloe", 1]])
	_check(back.slots == [["heather", 3], ["mending", 2], ["heather=sloe", 1]], "one that makes no sense becomes a plain one, never nothing (%s)" % str(back.slots))
	_pictures(all)


func _pictures(all: Array) -> void:
	var missing: Array = []
	for q in all:
		var id := Traces.touched(Traces.HEATHER, [q])
		if ItemArt.icon(id) == null or ItemArt.size("item_" + id) == Vector2.ZERO or ItemArt.size("drop_" + id) == Vector2.ZERO:
			missing.append(id)
		for n in ["heather_", "half_heather_"]:
			for s in ["", "_snow"]:
				if Look.piece(n + q + s).is_empty() or Look.piece(n + q + s)["low"].size() != 2:
					missing.append(n + q + s)
		for n in 4:
			if Look.piece("left_%s_%s_%d" % [q, ["dry", "wet"][n / 2], n % 2]).is_empty():
				missing.append("left_%s %d" % [q, n])
		if MixArt.petals(q).is_empty():
			missing.append("petals of " + q)
		for potion in Traces.POTIONS:
			for r in all:
				if MixArt.bottle(potion, Traces.key(Traces.touched(potion, [q, r])), 24) == null:
					missing.append("%s of %s and %s" % [potion, q, r])
	_check(missing.is_empty(), "every plant's petals, its heather growing, grown and carried, and every mix in every bottle are drawn %s" % str(missing.slice(0, 5)))
	for size in [24, 16, 12]:
		var looks := {}
		for potion in Traces.POTIONS:
			for by in [[], ["harebell"], ["harebell", "harebell"], ["foxglove"], ["sloe", "thistle"], ["yarrow"]]:
				looks[MixArt.bottle(potion, Traces.key(Traces.touched(potion, by)), size).get_image().get_data()] = true
		_check(looks.size() == 24, "bottles of different mixes look different, %d dots high (%d of 24)" % [size, looks.size()])


# --- The bed ---------------------------------------------------------------------------------------------------------------------------

func _grown(t: Vector2i, id: String) -> void:
	bag.add(id + "_seed", 1)
	_check(g.farm.sow(0, t, id + "_seed"), "(%s is sown)" % id)
	g.farm.beds[t]["g"] = g.farm.needs(g.farm.beds[t])
	g.farm._put(t, g.farm.beds[t])


func _bed() -> void:
	await _open()
	var f = g.farm
	var t := bed
	f.hoe(0, t)
	var b: Dictionary = f.beds[t]
	_check(f.remembers(b) == "", "fresh earth remembers nothing")
	_grown(t, "heather")
	_check(f.look.name_of(t) in ["heather_a", "heather_b"], "heather in it is plain (%s)" % f.look.name_of(t))
	bag.set_data([])
	f.harvest(0, t)
	_check(bag.count("heather") == 2 and f.remembers(b) == "", "and leaves nothing behind")
	_grown(t, "harebell")
	bag.set_data([])
	g.tools.chips.clear()
	f.harvest(0, t)
	_check(bag.count("harebell") == 2 and f.remembers(b) == "harebell", "a harebell picked: its petals stay on the earth")
	_check(g.tools.chips.filter(func(c): return c.get("px", 0.0) == Art.NEW_PX and c["col"] in MixArt.petals("harebell")).size() >= 6, "(and are seen to fall)")
	bag.add("heather_seed", 1)
	f.sow(0, t, "heather_seed")
	_check(f.remembers(b) == "harebell" and b["left"] == "" and f.look.name_of(t).begins_with("seed"), "heather sown there: they lie there still as it sprouts")
	b["g"] = f.needs(b) * 0.6
	_check(f.remembers(b) == "" and f.look.name_of(t) == "half_heather_harebell", "half grown it has taken them up, and its tips are blue (%s)" % f.look.name_of(t))
	b["g"] = f.needs(b)
	_check(f.look.name_of(t) == "heather_harebell", "and more so grown")
	bag.set_data([])
	f.harvest(0, t)
	_check(bag.count("heather=harebell") == 2 and bag.count("heather") == 0 and bag.count("heather_seed") >= 1, "picked, it is harebell heather, and its seeds are heather's")
	_check(f.remembers(b) == "" and b["touch"] == "", "and the bed is clear again")
	_grown(t, "sloe")
	f.harvest(0, t)
	_grown(t, "thistle")
	_check(b["left"] == "", "anything but heather sown there sweeps it away")
	f.harvest(0, t)
	_check(f.remembers(b) == "thistle", "and the last one picked is what it remembers")
	bag.add("heather_seed", 1)
	f.sow(0, t, "heather_seed")
	f.turn_back(0, t)
	_check(b["p"] == "" and f.remembers(b) == "thistle", "heather dug up before it is grown gives it back to the ground")
	f.pour(t)
	_check(f.remembers(b) == "thistle", "water does not wash it away")
	bag.add("pine_sapling", 1)
	if f.sow(0, t, "pine_sapling"):
		_check(f.remembers(b) == "", "a sapling sweeps it away too")
	# What grows wild is plain.
	bag.set_data([])
	g.tools.won(0, "heather", 1, p.global_position)
	_check(bag.count("heather") == 1, "(wild heather is plain)")
	await _shut()


# --- The brewing stand -------------------------------------------------------------------------------------------------------------------

func _key(sc, code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	sc.t += 1.0
	sc._input(ev)


func _pad(sc, button: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	sc.t += 1.0
	sc._input(ev)


func _stand() -> void:
	Near.ALL = 1.0
	await _open()
	var st = g.stations
	var sc = st.screen
	bag.set_data([["water_bottle", 5], ["heather", 6], ["moor_moss", 12]])
	sc.open(0, "brew")
	_check(not sc.shelf.on() and sc.shelf.height() == 0.0 and sc.shelf.whole("mending") == "mending", "with plain heather alone the stand is as it always was")
	sc.row = 2
	_key(sc, KEY_ENTER)
	_check(bag.count("mending") == 1 and bag.count("heather") == 4, "and brews a plain potion")
	sc.close()
	bag.add("heather=harebell", 2)
	bag.add("heather=sloe", 1)
	bag.add("heather=thistle", 1)
	sc.open(0, "brew")
	await process_frame
	_check(sc.shelf.on() and sc.shelf.all.map(func(h): return h[0]) == ["heather", "heather=harebell", "heather=thistle", "heather=sloe"], "with touched heather it shows every kind you have")
	_check(sc.shelf.mix == ["heather=harebell", "heather=harebell"] and sc.shelf.whole("mending") == "mending=harebell+harebell", "the bottles are at once in its colour")
	_check(sc.shelf.says() == [Traces.PLANTS["harebell"][1]] and sc.card_of("mending")["about"].size() > 2, "and the card says what it does before you brew")
	_check(sc.card_of("mending")["needs"] == [["water_bottle", 1], ["heather=harebell", 2], ["moor_moss", 2]], "and what it takes")
	sc.row = 2
	_key(sc, KEY_DOWN)
	_check(sc.shelf.at >= 0 and sc.row == 2, "down from the potions is the heather")
	sc.shelf.at = 0
	_key(sc, KEY_D)
	_key(sc, KEY_D)
	_key(sc, KEY_ENTER)
	_check(sc.shelf.mix == ["heather=harebell", "heather=thistle"] and bag.count("mending") == 1, "a press puts one in, and the one longest in comes out")
	_pad(sc, JOY_BUTTON_DPAD_RIGHT)
	_pad(sc, JOY_BUTTON_A)
	_check(sc.shelf.mix == ["heather=thistle", "heather=sloe"] and sc.shelf.says().size() == 2 and sc.shelf.glints(), "on a controller too; two that go well together glint, and the card does not say why")
	_key(sc, KEY_ENTER)
	_check(sc.shelf.mix == ["heather=thistle", "heather=sloe"], "(the only sloe is in already: it stays)")
	_pad(sc, JOY_BUTTON_DPAD_UP)
	_check(sc.shelf.at < 0 and sc.row == 2, "up again are the potions")
	_pad(sc, JOY_BUTTON_A)
	_check(bag.count("mending=sloe+thistle") == 1 and bag.count("heather=sloe") == 0 and bag.count("heather=thistle") == 0 and bag.count("heather") == 4, "it is brewed of those two")
	_check(sc.note.contains(Traces.PAIRS[0][2]) and sc.note_until > sc.t, "and now it says what they do together (\"%s\")" % sc.note)
	_check(sc.shelf.mix == ["heather", "heather"], "used up, plain heather goes in, never another kind nobody chose")
	# The mouse.
	await process_frame
	await process_frame
	if not sc.shelf.rects.is_empty():
		_check(sc.shelf.point((sc.shelf.rects[1][0] as Rect2).get_center()) and sc.shelf.at == 1 and not sc.shelf.point(Vector2(-5, -5)), "the mouse points at one too")
	sc.close()
	# A toadstool.
	bag.set_data([["water_bottle", 9], ["moor_moss", 20], ["heather=toadstool", 8]])
	var got := {}
	for k in 4:
		_check(st.brew(0, "mending", ["heather=toadstool", "heather=toadstool"]) == "", "(a potion with toadstools in it)")
	for s in bag.slots:
		if Traces.base(s[0]) == "mending":
			got[s[0]] = true
	_check(got.size() >= 2 and not got.keys().any(func(id): return "toadstool" in id or Traces.plants(id).size() != 2), "what comes of it nobody knows before (%s)" % str(got.keys()))
	# What is not there, or makes no sense, is not brewed.
	bag.set_data([["water_bottle", 9], ["moor_moss", 20], ["heather=sloe", 1], ["heather", 1]])
	_check(st.brew(0, "mending", ["heather=sloe", "heather=sloe"]) == "You need 2 sloe heather.", "two where you have one: \"%s\"" % st.brew(0, "mending", ["heather=sloe", "heather=sloe"]))
	_check(st.brew(0, "mending", ["heather=sloe"]) != "" and st.brew(0, "mending", ["heather=nonsense", "heather"]) != "" and st.brew(0, "tin_bar", ["heather", "heather"]) != "" and st.brew(0, "mending", ["stone", 5]) != "" and bag.count("water_bottle") == 9, "nor anything odd")
	_check(st.brew(0, "mending", ["heather=sloe", "heather"]) == "" and bag.count("mending=sloe") == 1 and bag.count("heather") == 0, "one touched and one plain goes")
	# A bed and a rug are made of plain heather alone.
	bag.set_data([["wood", 10], ["hide_small", 4], ["heather=sloe", 20]])
	_check(st.make(0, "bed") != "" and bag.count("heather=sloe") == 20, "nothing else uses up touched heather")
	Near.ALL = 0.0
	await _shut()


## A mixed potion goes onto the bar by itself as a plain one does, beside a plain one of its kind, and the button drinks it.
func _bar() -> void:
	await _open()
	for it in ["iron_hoe", "watering_can", "heather_seed", "harebell_seed"]:
		bag.add(it, 1)
	await _frames(12)
	var h = g.tools.hands[0]
	h.items[3] = ""
	bag.add("mending=harebell+harebell", 1)
	await _frames(12)
	_check(h.items.has("mending=harebell+harebell"), "a mixed potion goes onto the bar by itself (%s)" % str(h.items))
	g.inputs[0].slot_pick = Tools.FIRST_ITEM + h.items.find("mending=harebell+harebell")
	await _frames(3)
	g.inputs[0].slot_pick = -1
	await _frames(40)
	for k in 30:
		g.inputs[0].attack_held = k < 6
		g.inputs[0].attack_pressed = k < 2
		await _frames(1)
	_check(g.brews.time_left(0, "mending") > 0.0 and g.brews.mixed[0].get("mending", []) == ["harebell", "harebell"], "and the button drinks it (%s)" % str(g.brews.mixed[0]))
	_check(not h.items.has("mending=harebell+harebell") and bag.count("mending=harebell+harebell") == 0, "drunk, it is off the bar")
	await _shut()


# --- What each does -----------------------------------------------------------------------------------------------------------------------

func _walk() -> void:
	await _open()
	var b = g.brews
	_drink(["harebell"])
	_check(is_equal_approx(g.gear.pace(p), 1.0 + Traces.MUCH["harebell"]), "harebell: %d%% quicker with nothing after you" % roundi(Traces.MUCH["harebell"] * 100.0))
	_drink(["harebell", "harebell"], "swiftfoot")
	_check(is_equal_approx(p.quicker(), 1.0 + p.FASTEST), "with Swiftfoot too, never past the fastest anybody goes (%.2f)" % p.quicker())
	_drink(["wood_sorrel", "wood_sorrel"])
	_check(absf(p.DODGE_REFILL / g.gear.dodge_speed(p) - (p.DODGE_REFILL - 2.0 * Traces.MUCH["wood_sorrel"])) < 0.01, "wood sorrel twice: your dodge comes back after %.1f s" % (p.DODGE_REFILL / g.gear.dodge_speed(p)))
	_drink(["fiddlehead"])
	_check(absf(b.time_left(0, "mending") - Brews.LASTS - Traces.MUCH["fiddlehead"]) < 0.1, "fiddlehead: it lasts %d s longer" % int(Traces.MUCH["fiddlehead"]))
	_drink(["reeds", "reeds"])
	_check(bag.count("bottle") == 1, "reeds twice: the bottle stays with you")
	_drink(["foxglove"], "ironhide")
	_check(is_equal_approx(g.gear.armoured(p, 20.0), 20.0 * (1.0 - Brews.IRON * 1.25)), "foxglove: Ironhide takes %.1f%% off" % (Brews.IRON * 125.0))
	_drink(["foxglove", "foxglove"], "swiftfoot")
	_check(is_equal_approx(b.pace(p), 1.0 + Brews.SWIFT * 1.5), "twice: Swiftfoot is half as strong again")
	_drink(["eyebright"])
	await _frames(2)
	_check(is_equal_approx(g.charts.sight, 1.0 + Traces.MUCH["eyebright"]), "eyebright: the map opens farther (%.2f)" % g.charts.sight)
	_drink([])
	await _frames(2)
	_check(is_equal_approx(g.charts.sight, 1.0) and is_equal_approx(g.gear.pace(p), 1.0) and b._sum[0].is_empty(), "a plain one does nothing besides")
	# One of another mix takes the place of the first; the same one is not wasted.
	_drink(["sloe"])
	bag.add("mending=sloe", 1)
	_check(not b.drink(0, "mending=sloe") and bag.count("mending=sloe") == 1, "the same one again at once is not wasted")
	_more(["thistle"])
	_check(b.mixed[0]["mending"] == ["thistle"] and b.much(0, "sloe") == 0.0 and b.much(0, "thistle") > 0.0, "one of another mix takes its place")
	_more(["thistle", "thistle"], "ironhide")
	_check(is_equal_approx(b.much(0, "thistle"), 2.0 * Traces.MUCH["thistle"]), "three of a plant do no more than two")
	b.left[0]["ironhide"] = 0.02
	await _frames(4)
	_check(is_equal_approx(b.much(0, "thistle"), Traces.MUCH["thistle"]), "and when one ends, what was in it does too")
	await _shut()


func _loot() -> void:
	await _open()
	var purse = g.loot.purses[0]
	var fell := func(kind: String) -> void:
		var e = Make.make(kind)
		g.world.add_child(e)
		e.global_position = p.global_position + Vector2(40, 0)
		g.loot.foe_died(e)
		e.queue_free()
	var coins := func() -> int: return int(purse.coins) + int(purse.get("coming") if purse.get("coming") != null else 0)
	Sim.seed_with(3)
	for many in [1, 2]:
		_drink(["thrift"] if many == 1 else ["thrift", "thrift"])
		var was: int = coins.call()
		for k in 30:
			fell.call("hound")
		await _frames(90)
		var got: int = coins.call() - was
		_check(got == 30 if many == 2 else got > 7 and got < 23, "thrift%s: a coin from %d of 30 ordinary enemies" % [["", "", " twice"][many], got])
	var had: int = coins.call()
	fell.call("goat")
	await _frames(90)
	_check(coins.call() == had, "but none from an animal")
	Sim.seed_with(5)
	_drink([])
	bag.set_data([])
	for k in 40:
		fell.call("goat")
	await _frames(90)
	_check(bag.count("hide_large") == 40, "(a goat leaves one hide)")
	_drink(["tormentil", "tormentil"])
	bag.set_data([])
	for k in 40:
		fell.call("goat")
	await _frames(90)
	_check(bag.count("hide_large") > 48 and bag.count("hide_large") < 74, "tormentil twice: often two (%d of 40 goats)" % bag.count("hide_large"))
	# Memory.
	purse.memory = 100
	_drink([])
	var plain: int = g.levels.fall_costs(0).x
	_drink(["scabious"])
	_check(plain > 0 and g.levels.fall_costs(0).x == floori(plain * 0.75), "scabious: fall, and you lose %d of 100 Memory, not %d" % [g.levels.fall_costs(0).x, plain])
	_drink(["scabious", "scabious"])
	_check(g.levels.fall_costs(0).x == plain / 2, "twice: %d, half" % g.levels.fall_costs(0).x)
	# Rock.
	_drink(["coltsfoot"])
	_check(is_equal_approx(g.tools._brewed(0, "coltsfoot"), Traces.MUCH["coltsfoot"]), "coltsfoot: blows at rock come quicker")
	await _shut()


func _body() -> void:
	await _open()
	var full: float = p.max_hp
	_drink(["sloe", "sloe"])
	await _frames(2)
	_check(is_equal_approx(p.max_hp, full + 2.0 * Traces.MUCH["sloe"]) and is_equal_approx(p.hp, p.max_hp), "sloe twice: %d health" % int(p.max_hp))
	_drink([])
	await _frames(2)
	_check(is_equal_approx(p.max_hp, full) and p.hp <= p.max_hp, "and back to %d after it" % int(p.max_hp))
	_drink(["moor_moss"], "swiftfoot")
	p.hp = full * 0.5
	g.gear.kits[0].calm = 0.0
	await _frames(60)
	_check(is_equal_approx(p.hp, full * 0.5), "moor moss: nothing yet, just out of a fight")
	g.gear.kits[0].calm = 10.0
	await _frames(60)
	_check(absf(p.hp - full * (0.5 + Traces.MUCH["moor_moss"])) < 0.2, "then %.1f a second" % (p.hp - full * 0.5))
	_drink(["yarrow"], "swiftfoot")
	p.hp = full * 0.2
	bag.add("potion", 1)
	g.tools._choose(0, g.tools.put_on(0, "potion", Tools.FIRST_ITEM))
	g.tools.hands[0].drink_wait = 0.0
	g.tools.use(0)
	_check(absf(p.hp - full * (0.2 + Tools.POTION_HEAL + Traces.MUCH["yarrow"])) < 0.5, "yarrow: a healing potion gives %d of 100" % int(p.hp - full * 0.2))
	var ill = Ills.of(p)
	_drink([])
	ill.poisoned(p)
	_check(is_equal_approx(ill.poison, Ills.POISON_FOR), "(poison lasts %.0f s)" % ill.poison)
	ill.poison = 0.0
	_drink(["bog_myrtle"])
	ill.poisoned(p)
	_check(is_equal_approx(ill.poison, Ills.POISON_FOR * (1.0 - Traces.MUCH["bog_myrtle"])), "bog myrtle: half as long")
	ill.poison = 0.0
	_drink(["bog_myrtle", "bog_myrtle"])
	ill.poisoned(p)
	_check(ill.poison <= 0.0, "twice: it can't take hold")
	await _shut()


func _foes() -> void:
	await _open()
	var e = Make.make("hound")
	g.world.add_child(e)
	e.global_position = p.global_position + Vector2(40, 0)
	await _frames(2)
	p.unhurt = false
	for row in [[[], 0.0], [["thistle"], Traces.MUCH["thistle"]], [["thistle", "thistle"], 2.0 * Traces.MUCH["thistle"]]]:
		_drink(row[0])
		e.hp = e.max_hp
		p.invuln = 0.0
		p.take_damage(1.0, e.global_position, e)
		_check(is_equal_approx(e.max_hp - e.hp, row[1]), "thistle %d times: whoever hits you takes %.0f" % [row[0].size(), e.max_hp - e.hp])
	p.unhurt = true
	e.queue_free()
	_drink(["bracken", "bracken"])
	_check(is_equal_approx(p.seen_foes, 1.0 - 2.0 * Traces.MUCH["bracken"]) and p.seen_wild == 1.0, "bracken: enemies see you from %.0f%% as far" % (p.seen_foes * 100.0))
	_drink(["bog_cotton"])
	_check(is_equal_approx(p.seen_wild, 1.0 - Traces.MUCH["bog_cotton"]) and p.seen_foes == 1.0 and not p.unheard, "bog cotton: an animal does from %.0f%%" % (p.seen_wild * 100.0))
	# A group of each, somebody walking up.
	for row in [["hound", Pack.SIGHT, "bracken", "hostile"], ["goat", 0.0, "bog_cotton", "hostile"], ["goblin", Pack.WARY_NEAR, "bracken", "wary"]]:
		for by in [[], [row[2], row[2]]]:
			var pack = Pack.new()
			var one = Make.make(row[0])
			g.world.add_child(one)
			one.global_position = p.global_position + Vector2(3000, 0)
			pack.members = [one]
			pack.neutral = row[1] <= 0.0
			pack.mood = row[3]
			await _frames(1)
			_drink(by)
			var sees: float = row[1] if row[1] > 0.0 else float(one.shy)
			var far := 0.0
			for k in range(40, 100):
				one.global_position = p.global_position + Vector2(sees * float(k) / 100.0, 0)
				one.held = false
				pack.alert = false
				pack._look = 0.0
				pack.tick(0.01, [p])
				if pack.alert:
					far = float(k) / 100.0
			_check(far > 0.95 if by.is_empty() else far < 0.75 and far > 0.0 if row[1] > 0.0 else far <= 0.5, "%s%s with %d of it in you: noticed from %.0f%% as far" % ["a wary " if row[3] == "wary" else "", row[0], by.size(), far * 100.0])
			one.queue_free()
	await _shut()


func _pairs() -> void:
	await _open()
	var b = g.brews
	_drink(["sloe", "thistle"])
	_check(b.pair(0, "sloe", "thistle"), "sloe and thistle in one potion go together")
	var e = Make.make("hound")
	g.world.add_child(e)
	p.unhurt = false
	var thrown: Array = []
	for by in [["thistle"], ["sloe", "thistle"]]:
		_drink(by)
		e.global_position = p.global_position + Vector2(40, 0)
		await _frames(2)
		e.global_position = p.global_position + Vector2(40, 0)
		e.set("knock", Vector2.ZERO)
		var from: float = e.global_position.x
		p.invuln = 0.0
		p.take_damage(1.0, e.global_position, e)
		await _frames(16)
		thrown.append(e.global_position.x - from)
	_check(thrown[1] > thrown[0] + 12.0, "whoever hits you is pushed back (%.0f, not %.0f)" % [thrown[1], thrown[0]])
	p.unhurt = true
	e.queue_free()
	_drink(["thistle"])
	_more(["sloe"], "ironhide")
	_check(not b.pair(0, "sloe", "thistle") and b.much(0, "sloe") > 0.0 and b.much(0, "thistle") > 0.0, "in two potions both work, but not together")
	_drink(["moor_moss", "yarrow"], "swiftfoot")
	_check(is_equal_approx(b.calm_heal(0, 0.0), Traces.MUCH["moor_moss"] * Traces.QUICK_HEAL), "moor moss and yarrow: you heal twice as fast out of a fight")
	_drink(["bog_cotton", "harebell"])
	_check(p.unheard, "bog cotton and harebell: animals can't hear you walk")
	_drink(["eyebright"])
	var near: float = g.sparks._sight(0)
	_drink(["eyebright", "foxglove"])
	_check(is_equal_approx(g.sparks._sight(0), near * Traces.SPARK_FAR), "eyebright and foxglove: Forge Sparks glow from %.0f, not %.0f" % [g.sparks._sight(0), near])
	Sim.seed_with(7)
	_drink(["scabious", "thrift"])
	var full := 0
	for k in 300:
		full += 1 if g.loot._brewed_coins(0, "hound") > 1 else 0
	_check(full > 4 and full < 30 and g.loot._brewed_coins(0, "goat") == 0, "scabious and thrift: %d enemies in 300 carry a full purse" % full)
	await _shut()


# --- Saved ------------------------------------------------------------------------------------------------------------------------------

func _saved() -> void:
	await _open({"seed": WORLD, "id": "traces", "name": "Traces", "unsaved": true}, [{"id": "drinker", "name": "Drinker"}])
	var f = g.farm
	for k in 3:
		f.hoe(0, bed + Vector2i(k % 2, k / 2))
	_grown(bed, "foxglove")
	f.harvest(0, bed)
	_grown(bed + Vector2i(1, 0), "sloe")
	f.harvest(0, bed + Vector2i(1, 0))
	bag.add("heather_seed", 1)
	f.sow(0, bed + Vector2i(1, 0), "heather_seed")
	bag.set_data([["heather=sloe", 4], ["swiftfoot=harebell+sloe", 1]])
	_more(["harebell", "sloe"])
	_more([], "ironhide")
	var at: Vector2 = p.global_position + Vector2(70, 10)
	g.loot.drops.drop("heather=thistle", 3, at, false, at)
	await _frames(2)
	var who: Dictionary = JSON.parse_string(JSON.stringify(g._character_now(0)))
	var world: Dictionary = g._world_now().duplicate(true)
	world.erase("unsaved")
	world = JSON.parse_string(JSON.stringify(world))
	var beds: String = str(f.data()["beds"])
	await _shut()
	await _open(world, [who])
	f = g.farm
	_check(str(f.data()["beds"]) == beds and f.remembers(f.beds[bed]) == "foxglove" and f.remembers(f.beds[bed + Vector2i(1, 0)]) == "sloe" and f.beds[bed + Vector2i(1, 0)]["touch"] == "sloe", "the beds remember after a save")
	_check(bag.count("heather=sloe") == 4 and bag.count("swiftfoot=harebell+sloe") == 1, "what you carry is as it was")
	_check(g.brews.mixed[0]["mending"] == ["harebell", "sloe"] and g.brews.mixed[0]["ironhide"] == [] and g.brews.much(0, "sloe") > 0.0, "and what works in you")
	_check(str(g.loot.drops.data()).contains("heather=thistle"), "and what lies on the ground")
	# From before.
	var old: Dictionary = world.duplicate(true)
	for r in old["farm"]["beds"]:
		r.resize(8)
	await _shut()
	who = JSON.parse_string(JSON.stringify(who))
	who.erase("mixed")
	await _open(old, [who])
	_check(g.farm.beds.size() == 3 and g.farm.beds.keys().all(func(t): return g.farm.remembers(g.farm.beds[t]) == ""), "a farm from before the ground remembered opens with all its beds")
	_check(g.brews.time_left(0, "mending") > 0.0 and g.brews.mixed[0]["mending"] == [], "and a potion drunk before it works on, plain")
	g.farm.beds.clear()
	g.farm.set_data({"beds": [[bed.x, bed.y, "", 0, 0, 0, 0, 0, "nonsense", 5], [bed.x + 1, bed.y, "heather", 0, 0, 0, 0, 0, "sloe", "sloe"]]})
	_check(g.farm.beds[bed]["left"] == "" and g.farm.beds[bed + Vector2i(1, 0)]["left"] == "" and g.farm.beds[bed + Vector2i(1, 0)]["touch"] == "sloe", "a save that says something odd is put right")
	await _shut()
