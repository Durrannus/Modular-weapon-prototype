extends SceneTree
## Checks for the Forge Sparks (spark_plan.gd, forge_sparks.gd, ui/sparks_page.gd) and the ember fall (ember_fall.gd):
## where the pockets are on a land and that nothing of anybody's is near them, the light through the rock, digging in,
## taking a Spark, handing it in and choosing a boost, what each boost does, two players, what the save keeps, a world
## from before there were any and one laid out again; and the embers: when they fall, where, their light, their Memory.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_sparks.gd [-- only=plans|pocket|forge|boosts|two|saved|older|embers|sight]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Critters := preload("res://scripts/highlands/critters.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const SparkPlan := preload("res://scripts/highlands/spark_plan.gd")
const ForgeSparks := preload("res://scripts/highlands/forge_sparks.gd")
const EmberFall := preload("res://scripts/highlands/ember_fall.gd")
const SparksPage := preload("res://scripts/ui/sparks_page.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Brews := preload("res://scripts/highlands/brews.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Night := preload("res://scripts/highlands/night.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Lab := preload("res://scripts/lab.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [1, 2, 3, 41, 52, 77, 4242, 424242]
const WORLD := 424242
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_sparks_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _game(seed_value: int, players := 1, save := {}, who: Array = [], night := 0.0):
	LandLight.fixed = night
	LandLight.night = night
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = false
	if not who.is_empty():
		g.characters = who
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	p.reset_physics_interpolation()


## Digs one tile as the pickaxe does when it breaks one (tools.gd `_break`).
func _dig(g, t: Vector2i) -> void:
	g.map.dig(t.x, t.y)
	g.land.changed(t)
	g.land.dug_now(t)
	g.foes.nav.tile_changed(t)
	g.dug_at(t)


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
	if only in ["", "pocket"]:
		await _pocket()
	if only in ["", "forge"]:
		await _forge()
	if only in ["", "boosts"]:
		await _boosts()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	if only in ["", "older"]:
		await _older()
	if only in ["", "embers"]:
		await _embers()
	if only in ["", "sight"]:
		await _in_sight()
	LandLight.reset()
	print("%s  Forge Sparks and the ember fall: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where the pockets are -----------------------------------------------------------------------------------

func _plans() -> void:
	var n := {"spots": 0, "rings": 0, "five": 0, "apart": 0, "rock": 0, "clear": 0, "veil": 0, "same": 0, "land": 0, "near": 0}
	var least := 999.0
	for seed_value in SEEDS:
		var g = Highlands.new()
		g.world_seed = seed_value
		g.lay_land()
		var m: LandMap = g.map
		var plan: Dictionary = g.spark_plan
		var spots: Array = plan["spots"]
		n["spots"] += 1 if spots.size() >= 10 and spots.size() <= 12 else 0
		var before := m.kinds.duplicate()
		var chests: Array = []
		for c in g.chest_plan:
			if c.get("tile") is Vector2i:
				chests.append(c["tile"])
		var again: Dictionary = SparkPlan.make(m, g._spark_clear(chests.filter(func(_c): return true)))
		n["land"] += 1 if before == m.kinds else 0
		n["same"] += 1 if again["spots"].size() == spots.size() and str(SparkPlan.make(m, g._spark_clear(chests))) == str(again) else 0
		var got: Array = SparkPlan.pick(m, plan)
		n["five"] += 1 if got.size() == SparkPlan.SPARKS else 0
		var rings := {}
		var rock := true
		var clear := true
		var veil := true
		var near := true
		for s in spots:
			var t: Vector2i = s["tile"]
			if t in got:
				rings[int(s["ring"])] = true
			for u in SparkPlan.room(t):
				rock = rock and m.kind(u.x, u.y) == LandMap.ROCK
				veil = veil and m.veil_at(u.x, u.y) < 0
			for c: Vector2i in chests:
				clear = clear and Vector2(c - t).length() >= SparkPlan.FROM_THING
			for u in g.deep_plan.get("ring", {}):
				clear = clear and Vector2((u as Vector2i) - t).length() >= 3.0
			for name in m.sites:
				var site: Dictionary = m.sites[name]
				var at: Vector2 = m.pockets[int(site["pocket"])]["at"] if site.has("pocket") else site.get("at", Vector2.INF)
				clear = clear and at.distance_to(Vector2(t)) >= SparkPlan.FROM_SITE
			# Its light can be seen from open ground: some lies nearer than SEEN.
			var open := false
			for j in range(-7, 8):
				for i in range(-7, 8):
					open = open or (Vector2(i, j).length() < ForgeSparks.SEEN - 0.5 and m.walkable(t.x + i, t.y + j))
			near = near and open
			for o in spots:
				if o != s:
					least = minf(least, Vector2((o["tile"] as Vector2i) - t).length())
		n["rings"] += 1 if rings.size() == 3 else 0
		n["rock"] += 1 if rock else 0
		n["veil"] += 1 if veil else 0
		n["clear"] += 1 if clear else 0
		n["near"] += 1 if near else 0
		g.free()
	var all := SEEDS.size()
	_check(n["spots"] == all, "every land has ten to twelve places for a Forge Spark (%d of %d)" % [n["spots"], all])
	_check(n["five"] == all, "and five of them have one (%d)" % n["five"])
	_check(n["rings"] == all, "at least one each in the inner, the middle and the outer ring (%d)" % n["rings"])
	_check(least >= SparkPlan.APART_LEAST, "no two places are near each other (the nearest two are %.0f tiles apart)" % least)
	_check(n["rock"] == all and n["veil"] == all, "each is buried in plain rock, under nobody's veil (%d, %d)" % [n["rock"], n["veil"]])
	_check(n["clear"] == all, "none is by a named place, a chest or a cache (%d)" % n["clear"])
	_check(n["near"] == all, "each is near enough to open ground for its light to be seen from there (%d)" % n["near"])
	_check(n["same"] == all, "the same land always has the same places (%d)" % n["same"])
	_check(n["land"] == all, "and finding them changes nothing on it (%d)" % n["land"])
	var sizes := {}
	for k in 40:
		var r: Array = SparkPlan.room(Vector2i(k * 3 + k % 5, k * 7))
		sizes[r.size()] = true
		if not (Vector2i(k * 3 + k % 5, k * 7) in r):
			sizes["bad"] = true
	_check(sizes.has(8) and sizes.has(7) and sizes.size() == 2, "a pocket is a small hollow of seven or eight tiles %s" % str(sizes.keys()))


# --- A pocket ------------------------------------------------------------------------------------------------

func _pocket() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var q = g.player
	var sp = g.sparks
	_check(sp != null and sp.spots.size() == SparkPlan.SPARKS and sp.left() == 5 and sp.given == 0, "a new world has five Forge Sparks to find, none handed in")
	var k := 0
	var s = sp.spots[k]
	var m: LandMap = g.map
	var hard := 0
	var crack: Dictionary = FaultPlan.ways(g.fault_plan)
	for o in g.spark_plan["spots"]:
		for j in range(-2, 3):
			for i in range(-2, 3):
				var t: Vector2i = o["tile"] + Vector2i(i, j)
				hard += 1 if m.is_granite(t.x, t.y) or crack.has(t) else 0
	_check(not m.granite.is_empty() and not crack.is_empty() and hard == 0, "none of its twelve places touches granite or the Fault's way")
	_check(not s.open and s.room.all(func(t): return LandMap.rocky(m.kind(t.x, t.y))), "its pocket is rock like any other until somebody digs there")
	_check(not LandLight.extra.any(func(l): return l.has("spark")), "and lights nothing outside the rock")
	_check(not sp.lies(k), "it cannot be taken through the rock")
	# The light through the rock: none from afar, more and more of it as you come near.
	_stand(q, s.at + Vector2(0, ForgeSparks.SEEN + 4.0) * TILE)
	await _frames(10)
	_check(not s.seep.visible, "from far off nothing shows on the rock")
	var seen: Array = []
	for d in [7.0, 5.5, 3.4]:
		_stand(q, s.at + Vector2(0, d) * TILE + Vector2(0, 14))
		await _frames(120)
		seen.append(s.glow)
	_check(s.seep.visible and seen[0] > 0.0 and seen[1] > seen[0] and seen[2] > 0.95, "near it a glow comes up on the rock, stronger as you get nearer %s" % str(seen))
	_stand(q, s.at + Vector2(0, 20) * TILE)
	await _frames(20)
	_check(s.seep.visible and s.glow > 0.3, "it fades as you leave, it is never cut off (%.2f)" % s.glow)
	await _frames(120)
	_check(not s.seep.visible, "until it is gone")
	# Dug into: the whole hollow is there at once.
	var edge: Vector2i = s.room.filter(func(t): return t != s.tile)[0]
	var out: Vector2i = edge + (edge - s.tile)
	_dig(g, out)
	_check(not s.open, "a tile dug beside it opens nothing yet")
	g.loot.said = ""
	_dig(g, edge)
	_check(s.open and s.room.all(func(t): return m.kind(t.x, t.y) == LandMap.FLOOR), "one tile of it dug and all of it is open")
	_check(s.room.all(func(t): return g.foes.nav.is_free(t)), "and can be walked")
	_check(g.loot.said == str(ForgeSparks.SAYS["pocket"]), "a line says so (%s)" % g.loot.said)
	_check(s.nest.visible and not s.seep.visible, "the Spark is seen in its ring of stones, and the glow on the rock is gone")
	_check(m.changes()["dug"].size() >= s.room.size(), "the world's save has the digging (%d tiles)" % m.changes()["dug"].size())
	var lit: Array = LandLight.extra.filter(func(l): return l.has("spark"))
	_check(lit.size() == 1 and Vector2(float(lit[0]["x"]), float(lit[0]["y"])).distance_to(s.at / 2.0) < 1.0 and not lit[0].has("night"), "it lights its pocket, by day too: it is under the hill")
	LandLight.fixed = 1.0
	LandLight.night = 1.0
	_stand(q, s.at + Vector2(0, 14))
	g.rig.snap()
	await _frames(20)
	g.land.settle()
	await _frames(3)
	var middle: Color = g.land.light_at(s.at)
	var rows: Array = []
	for d in 7:
		var c: Color = g.land.light_at(s.at + Vector2(float(d) * 16.0, 0))
		rows.append(snappedf(c.get_luminance(), 0.01))
	var steep := 0.0
	for d in 6:
		steep = maxf(steep, absf(rows[d + 1] - rows[d]))
	# (The step where the light sinks into the rock's top; the dark beyond it is deeper since the caves went dark in version 173.)
	_check(middle.get_luminance() > 0.8 and steep < 0.4, "bright in the middle and fading outwards %s" % str(rows))
	LandLight.fixed = 0.0
	_check(sp.holds(s.tile) and g.homes._of_places(s.tile), "nothing can be built on it")
	# Taken: into the inventory, the light fades out.
	_stand(q, s.at + Vector2(0, 14))
	await _frames(3)
	var words: Array = g.interactables.filter(func(it): return str(it.get("text", "")) == "Take the Forge Spark" and bool(it["can"].call(0)))
	_check(words.size() == 1, "stood by it, you are asked to take it")
	for n in 40:
		g.tools.bag_of(0).add("chest", 99)
	_check(g.tools.bag_of(0).add(ForgeSparks.ITEM, 1) == 0 and not sp.take(0, k) and not s.taken and g.loot.said == str(ForgeSparks.SAYS["full"]), "with a full inventory it stays, and a line says why (%s)" % g.loot.said)
	g.tools.bag_of(0).take("chest", 99)
	q.input.interact_pressed = true
	await _frames(2)
	if not s.taken:
		words[0]["use"].call(0)
	_check(s.taken and sp.carried(0) == 1 and sp.left() == 4, "taken, it is in the inventory")
	_check(ForgeSparks.ITEM in Bag.BOSS and Bag.name_of(ForgeSparks.ITEM) == "Forge Spark" and Bag.text_of(ForgeSparks.ITEM) != "", "as a thing of its own, one to a slot: %s" % Bag.text_of(ForgeSparks.ITEM))
	var was: Array = []
	for n in 5:
		var l: Array = LandLight.extra.filter(func(e): return e.has("spark"))
		was.append(0.0 if l.is_empty() else snappedf(float(l[0]["strength"]), 0.01))
		await _frames(20)
	_check(was[0] > 0.7 and was[1] < was[0] and was[2] < was[1] and was[4] < 0.2, "its light goes out softly %s" % str(was))
	await _frames(30)
	_check(not LandLight.extra.any(func(l): return l.has("spark")), "to nothing")
	_check(not sp.lies(k) and not sp.holds(s.tile) and s.nest.visible, "the cold ring of stones stays, and the floor is free")
	_check(g.forge_words(0).contains("Forge Spark"), "the cave mouth says what to do with it (%s)" % g.forge_words(0))
	await _end(g)
	_check(not LandLight.extra.any(func(l): return l.has("spark")), "leaving the Highlands leaves no light of theirs behind")


# --- At the forge --------------------------------------------------------------------------------------------

func _forge() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var sp = g.sparks
	var hall = g.hall
	hall.open(0)
	_check(not (SparksPage.ROW in hall.rows()), "with no Spark the forge has no row about them")
	hall.close()
	# (Version 146) One brought from another world: this land has given up none, so its forge takes none.
	g.tools.bag_of(0).add(ForgeSparks.ITEM, 1)
	_check(sp.owed() == 0 and sp.hand_in(0) == str(ForgeSparks.SAYS["elsewhere"]) and sp.given == 0 and sp.carried(0) == 1, "a Spark from another world is not taken, and stays with you (\"%s\")" % str(ForgeSparks.SAYS["elsewhere"]))
	_check(not sp.at_forge(0) and not g.forge_words(0).contains("Spark"), "nothing sends you to the forge with it (\"%s\")" % g.forge_words(0))
	hall.open(0)
	_check(SparksPage.ROW in hall.rows() and SparksPage.right(hall) == "Another world's", "the forge's row says whose it is (%s)" % SparksPage.right(hall))
	hall.row = hall.rows().find(SparksPage.ROW)
	hall.confirm()
	_check(hall.view == "sparks" and SparksPage.rows(hall).map(func(r): return r["do"]) == ["keep"] and SparksPage._tell(hall).contains("another world"), "its page says so too (\"%s\")" % SparksPage._tell(hall))
	hall.root.queue_redraw()
	await process_frame
	hall.confirm()
	_check(hall.view == "hall" and sp.carried(0) == 1, "and there is nothing to do there but go back")
	hall.close()
	sp.spots[0].taken = true
	sp.spots[1].taken = true
	g.tools.bag_of(0).add(ForgeSparks.ITEM, 1)
	_check(sp.carried(0) == 2 and sp.to_hand(0) == 2 and g.forge_words(0).contains("Forge Spark"), "two of this land's own have been taken: two to hand in")
	hall.open(0)
	_check(SparksPage.ROW in hall.rows() and SparksPage.right(hall) == "2 to hand in", "carrying some, there is one (%s)" % SparksPage.right(hall))
	_check(hall.rows()[hall.row] == SparksPage.ROW, "and the cursor starts on it when there is nothing before it to do")
	hall.confirm()
	_check(hall.view == "sparks" and SparksPage.rows(hall).size() == 1 and SparksPage.rows(hall)[0]["do"] == "hand_in", "its page has one thing to do: hand it in")
	hall.root.queue_redraw()
	await process_frame
	_check(sp.picks(0) == 0 and sp.choose(0, "health") != "", "(no boost without one)")
	hall.confirm()
	_check(sp.given == 1 and sp.carried(0) == 1 and sp.picks(0) == 1, "handed in, the forge has it and there is a boost to choose")
	var list: Array = SparksPage.rows(hall)
	_check(list.map(func(r): return r["what"]) == ["health", "mana", "arrows", "lasting", ""], "health, mana, arrows or potions that last longer, and the second Spark to hand in %s" % str(list.map(func(r): return r["text"])))
	var stand = g.brews
	g.brews = null
	_check(not ("lasting" in sp.offers()) and sp.choose(0, "lasting") != "", "(a game without potions does not offer to make them last longer)")
	g.brews = stand
	hall.move(0, 1)
	hall.move(0, 1)
	_check(hall.blank_row == 2, "up and down go through them")
	hall.move(0, -1)
	hall.move(0, -1)
	var before: float = g.player.max_hp
	hall.confirm()
	_check(sp.count(0, "health") == 1 and is_equal_approx(g.player.max_hp, before + 10.0), "chosen: %.0f more health (%.0f, was %.0f)" % [g.player.max_hp - before, g.player.max_hp, before])
	_check(sp.picks(0) == 0 and hall.view == "sparks", "one boost for one Spark, and the page stays while there is another to hand in")
	hall.confirm()
	hall.move(0, 1)
	hall.confirm()
	_check(sp.owed() == 0, "(that was all this land has given up so far)")
	_check(sp.count(0, "mana") == 1 and hall.view == "hall" and not (SparksPage.ROW in hall.rows()), "with nothing left to do it goes back to the forge's own rows")
	hall.close()
	# The most rows the hall can have still fit over the band with the buttons.
	for id in ["twice_thread", "horn_body", "active_blank"]:
		g.tools.bag_of(0).put_back(id)
	g.tools.bag_of(0).add(ForgeSparks.ITEM, 1)
	hall.open(0)
	hall.root.queue_redraw()
	await _frames(2)
	var low := 0.0
	for r in hall.rects:
		low = maxf(low, (r[0] as Rect2).end.y)
	_check(hall.rows().size() >= 7, "(rows: %s)" % str(hall.rows()))
	_check(low < 328.0, "every row there can be fits on the forge's plate (the last ends at %.0f)" % low)
	hall.close()
	var rows: Array = g.packs.stats_of(0)
	var row: Array = rows.filter(func(r): return str(r[0]) == "Forge Sparks")
	_check(not row.is_empty() and str(row[0][1]) == "2 here", "the Character page says how many the forge has had (%s)" % str(row))
	# (Version 146: its line pushed the last one down onto the bar and the forge spirit.)
	var page := Rect2(75, 61, 490, 228)
	var groups: Array = g.packs.stat_groups(0)
	for extra in [0, 1, 2]:
		var bottom: float = g.packs.numbers_top(page, groups) - 5.0
		for group in groups:
			bottom += 12.0 * float(1 + (group[1] as Array).size()) + 5.0
		_check(bottom <= page.position.y + 214.0, "the page's numbers end over the bar, with %d lines more (%d)" % [extra, int(bottom)])
		(groups[2][1] as Array).append(["One more", "1"])
	_check(rows.filter(func(r): return str(r[0]) == "Ember hearts").is_empty(), "and nothing of Ember hearts any more, to a character without one")
	await _end(g)


# --- What each boost does ------------------------------------------------------------------------------------

func _boosts() -> void:
	Lab.setup()
	for key in ["forge_sparks:HEALTH", "forge_sparks:MANA", "forge_sparks:ARROWS", "forge_sparks:LASTING", "ember_fall:EVERY", "ember_fall:MOST", "ember_fall:MEMORY"]:
		_check(Lab.by_id.has(key), "the lab has %s" % key)
	var g = _game(WORLD)
	await _frames(4)
	var q = g.player
	var sp = g.sparks
	sp.given = 20
	var full: float = q.mana_cap()
	_check(sp.choose(0, "mana") == "" and is_equal_approx(q.mana_cap(), full + SwingBuild.MANA * 0.1), "more mana: a tenth of a plain bar more (%.0f, was %.0f)" % [q.mana_cap(), full])
	sp.choose(0, "mana")
	_check(is_equal_approx(q.mana_cap(), full + SwingBuild.MANA * 0.2), "twice is two tenths")
	# Arrows: a tenth of the bow's own quiver, one at least.
	var said: Array = []
	var right := true
	var kept: Dictionary = q.weapon
	for shape in [["warbow", 5], ["", 12], ["", 26]]:
		for share in [0.1]:
			var bow: Dictionary = q.weapon.duplicate(true)
			bow["weapon"] = "bow"
			bow["quiver"] = float(shape[1]) / float(q.QUIVER)
			q.weapon = bow
			q.spark_arrows = 0
			var plain: int = q.quiver_most()
			q.spark_arrows = 1
			var one: int = q.quiver_most()
			q.spark_arrows = 3
			var three: int = q.quiver_most()
			said.append([plain, one, three])
			right = right and plain == int(shape[1]) and one == plain + maxi(roundi(float(plain) * share), 1) and three == plain + 3 * (one - plain)
	_check(right and said[0][1] == 6 and said[1][1] == 13 and said[2][1] == 29, "more arrows: a tenth of the quiver, one at least [plain, once, three times] %s" % str(said))
	q.weapon = kept
	q.spark_arrows = 0
	_check(is_equal_approx(sp.lasting(0), 1.0), "the number potions are multiplied by is 1 without a boost")
	sp.boosts[sp._name(0)]["lasting"] = 2
	_check(is_equal_approx(sp.lasting(0), 1.2), "and 1.2 with two (%.2f)" % sp.lasting(0))
	g.tools.bag_of(0).add("night_eye", 2)
	_check(is_equal_approx(sp._sight(0), ForgeSparks.SEEN), "a Spark's light shows through the rock from %d tiles" % int(ForgeSparks.SEEN))
	_check(g.brews.drink(0, "night_eye") and is_equal_approx(g.brews.time_left(0, "night_eye"), Brews.LASTS * 1.2), "a potion drunk then works a fifth longer (%.0f seconds)" % g.brews.time_left(0, "night_eye"))
	_check(not g.brews.drink(0, "night_eye"), "and a second one straight after is still refused, not wasted")
	_check(is_equal_approx(sp._sight(0), ForgeSparks.SEEN_BY_NIGHT_EYE), "with Night-eye in you a Spark's light shows from %d tiles" % int(ForgeSparks.SEEN_BY_NIGHT_EYE))
	var deep: int = range(sp.spots.size()).filter(func(n): return not sp.spots[n].open)[0]
	var stood: Vector2 = q.global_position
	_stand(q, sp.spots[deep].at + Vector2(0, 11) * TILE)
	await _frames(100)
	_check(sp.spots[deep].glow > 0.7, "and plainly from eleven tiles, where nothing shows without it (%.2f)" % sp.spots[deep].glow)
	_stand(q, stood)
	var kept_potions: Dictionary = g.brews.data(0)
	g.brews.set_data(0, kept_potions)
	_check(g.brews.time_left(0, "night_eye") > Brews.LASTS, "saved and read again, it still has its longer time (%.0f)" % g.brews.time_left(0, "night_eye"))
	# Health with everything else that changes it, and through a death.
	var plain_hp: float = q.max_hp
	sp.choose(0, "health")
	sp.choose(0, "health")
	_check(is_equal_approx(q.max_hp, plain_hp + 20.0) and is_equal_approx(q.hp, q.max_hp), "health twice is 20 more, and you have it at once (%.0f of %.0f)" % [q.hp, q.max_hp])
	g.gear.refresh(0)
	_check(is_equal_approx(q.max_hp, plain_hp + 20.0), "it stays when what you wear is worked out again")
	g.loot.purses[0].hearts = 1
	g.gear.refresh(0)
	_check(is_equal_approx(q.max_hp, plain_hp + 20.0 + EmberFall.HEART_HEALTH), "an Ember heart from an older version is still worth what it was")
	_check(not g.packs.stats_of(0).filter(func(r): return str(r[0]) == "Ember hearts").is_empty(), "and still shown to who has one")
	await _end(g)


# --- Two players ---------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, {}, [{"id": "ann", "name": "Ann"}, {"id": "bo", "name": "Bo"}])
	await _frames(4)
	var sp = g.sparks
	g.tools.bag_of(1).add(ForgeSparks.ITEM, 1)
	sp.spots[0].taken = true
	_check(sp.hand_in(1) == "" and sp.picks(0) == 1 and sp.picks(1) == 1, "one player hands a Spark in and both may choose")
	_check(sp.hand_in(0) != "", "(not one that nobody carries)")
	_check(sp.choose(0, "arrows") == "" and sp.choose(1, "health") == "" and sp.choose(1, "mana") != "", "each chooses their own, once")
	_check(g.players[0].spark_arrows == 1 and g.players[1].spark_arrows == 0 and is_equal_approx(g.players[1].max_hp, g.players[0].max_hp + 10.0), "and has it alone")
	g.hall.open(1)
	_check(SparksPage.of(g.hall) == sp and SparksPage.rows(g.hall).is_empty(), "the page is the player's who opened the forge")
	g.hall.close()
	await _end(g)


# --- What the save keeps -------------------------------------------------------------------------------------

func _saved() -> void:
	var world := {"id": "sparks_world", "seed": WORLD, "name": "Sparks"}
	var ann := {"id": "ann", "name": "Ann"}
	var g = _game(WORLD, 1, world, [ann])
	await _frames(4)
	var sp = g.sparks
	var s = sp.spots[1]
	_dig(g, s.tile)
	sp.take(0, 1)
	var other = sp.spots[2]
	_dig(g, other.tile)
	sp.hand_in(0)
	sp.choose(0, "health")
	g.tools.bag_of(0).add(ForgeSparks.ITEM, 1)
	var tiles: Array = sp.spots.map(func(o): return o.tile)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	var hands: Dictionary = JSON.parse_string(JSON.stringify(g._character_now(0)))
	await _end(g)
	g = _game(WORLD, 1, kept, [hands])
	await _frames(4)
	sp = g.sparks
	_check(sp.spots.map(func(o): return o.tile) == tiles, "the Sparks lie where they lay")
	_check(sp.spots[1].taken and sp.spots[1].open and sp.left() == 4, "the one taken is still gone")
	_check(sp.lies(2) and sp.spots[2].nest.visible and LandLight.extra.any(func(l): return l.has("spark") and int(l["spark"]) == 2), "the one dug out and left still lies there, lit")
	_check(not sp.spots[0].open, "and the others are still in the rock")
	_check(sp.given == 1 and sp.count(0, "health") == 1 and is_equal_approx(g.player.max_hp, 110.0) and is_equal_approx(g.player.hp, 110.0), "the forge kept what it was given, and the character its boost (%.0f of %.0f)" % [g.player.hp, g.player.max_hp])
	_check(sp.carried(0) == 1, "a Spark carried is carried still")
	await _end(g)
	# Another character in the same world, and the same character in another world.
	g = _game(WORLD, 1, kept, [{"id": "bo", "name": "Bo"}])
	await _frames(4)
	_check(g.sparks.picks(0) == 1 and g.sparks.count(0, "health") == 0 and is_equal_approx(g.player.max_hp, 100.0), "somebody new to this world may choose as many boosts as were handed in")
	_check(g.loot.said == str(ForgeSparks.SAYS["arrive"]) or g.loot.said != "", "and is told (%s)" % g.loot.said)
	await _end(g)
	g = _game(77, 1, {"id": "other", "seed": 77, "name": "Other"}, [hands])
	await _frames(4)
	_check(g.sparks.picks(0) == 0 and is_equal_approx(g.player.max_hp, 100.0), "a boost belongs to the forge that gave it: in another world it is not there")
	_check(g.sparks.carried(0) == 1 and g.sparks.hand_in(0) == str(ForgeSparks.SAYS["elsewhere"]) and g.sparks.carried(0) == 1, "and the Spark carried over from the first is not burned there")
	await _end(g)
	# Rubbish in a save is not believed.
	var bad: Dictionary = kept.duplicate(true)
	bad["sparks"] = {"spots": [[1], "x", [99999, 4, 0], [5, "a", 0]], "given": "lots", "boosts": {"ann": 4, "bo": {"health": -3, "luck": 9}}, "told": 3, "spent": []}
	g = _game(WORLD, 1, bad, [{"id": "bo", "name": "Bo"}])
	await _frames(4)
	_check(g.sparks.spots.size() == SparkPlan.SPARKS and g.sparks.given == 0 and g.sparks.count(0, "health") == 0, "a save with nonsense in it opens with Sparks as a new world has them")
	await _end(g)


# --- Older worlds --------------------------------------------------------------------------------------------

func _older() -> void:
	# A world from before there were Sparks, dug right through where one would lie.
	var g = _game(WORLD, 1, {"id": "old", "seed": WORLD, "name": "Old"}, [{"id": "ann", "name": "Ann", "hearts": 2, "embers": 3}])
	await _frames(4)
	var first: Vector2i = g.sparks.spots[0].tile
	_check(is_equal_approx(g.player.max_hp, 120.0), "two Ember hearts from before are still 20 health (%.0f)" % g.player.max_hp)
	for j in range(-2, 3):
		g.map.dig(first.x + 1, first.y + j)
	var old: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	old.erase("sparks")
	await _end(g)
	g = _game(WORLD, 1, old, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	var tiles: Array = g.sparks.spots.map(func(o): return o.tile)
	_check(tiles.size() == SparkPlan.SPARKS and not (first in tiles), "an older world gets its five when it is opened, none where somebody has dug already")
	_check(g.sparks.spots.all(func(o): return not o.open), "every one still in the rock")
	# Laid out again by a newer version: what is on the land is new, what the forge was given is not.
	g.sparks.spots[0].taken = true
	g.sparks.spots[1].taken = true
	g.sparks.given = 2
	g.sparks.choose(0, "mana")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	kept["land"] = 3
	await _end(g)
	g = _game(WORLD, 1, kept, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	_check(g.relaid and g.sparks.spots.size() == 3 and g.sparks.left() == 3 and g.sparks.given == 2 and g.sparks.count(0, "mana") == 1, "a world laid out again has the three nobody had taken in new places, and its forge remembers the two (%d, %d)" % [g.sparks.spots.size(), g.sparks.given])
	kept = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, kept, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	_check(not g.relaid and g.sparks.spots.size() == 3 and g.sparks.spent == 2, "and still has when it is opened again")
	await _end(g)
	# A world whose Spark lay where a later version puts a place of its own (the Deep Quarry, version 146).
	g = _game(WORLD, 1, {"id": "deep", "seed": WORLD, "name": "Deep"}, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	kept = JSON.parse_string(JSON.stringify(g._world_now()))
	var middle: Vector2i = g.deep_plan["middle"]
	tiles = g.sparks.spots.map(func(o): return o.tile)
	await _end(g)
	kept["sparks"]["spots"][1] = [middle.x, middle.y, 0]
	kept["sparks"]["spots"][3] = [middle.x + 2, middle.y, 1]
	g = _game(WORLD, 1, kept, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	var now: Array = g.sparks.spots.map(func(o): return o.tile)
	var moved: Vector2i = now[1]
	_check(g.sparks.spots.size() == SparkPlan.SPARKS and Vector2(moved - middle).length() > 14.0 and SparkPlan.untouched(g.map, moved) and not g.sparks._built_over(moved),
		"a Spark that lay buried where the Deep Quarry is now lies somewhere else, in plain rock (%s)" % str(moved))
	_check(now[0] == tiles[0] and now[2] == tiles[2] and now[4] == tiles[4] and g.sparks.spots[3].taken, "and the others lie where they lay")
	_check(now.all(func(u): return now.count(u) == 1), "no two in one place")
	await _end(g)


## The widest piece of open moor on the land, where most embers could lie.
func _wide(g) -> Vector2i:
	var best := Vector2i.ZERO
	var most := -1
	for p: Dictionary in g.map.pockets:
		var at := Vector2i((p["at"] as Vector2).round())
		if bool(p.get("sealed", false)) or not g.map.walkable(at.x, at.y):
			continue
		var n := 0
		for j in range(-14, 15, 2):
			for i in range(-14, 15, 2):
				n += 1 if g.ember_fall.lands(at + Vector2i(i, j)) and g.ember_fall.clear(at + Vector2i(i, j)) else 0
		if n > most and g.foes.nav.steps(Nav.middle_of(at), Vector2(g.map.mouth) * TILE) >= 0:
			most = n
			best = at
	return best


# --- The ember fall ------------------------------------------------------------------------------------------

## Darren, 26 December: "night embers land inside objects like rocks". Asked of the pictures themselves, whoever stood
## them there: no pixel of anything lies over an ember or its ash, or under it. In three lands, all round the squad.
func _in_sight() -> void:
	# (No little critters for this: they walk about, only to look at, and nothing may ask where they are.)
	Critters.ON = 0
	for seed_value in [WORLD, 7, 99]:
		var g = _game(seed_value, 1, {}, [], 1.0)
		await _frames(3)
		var ev = g.ember_fall
		var homes: Array = [Nav.tile_of(Vector2(g.map.mouth) * TILE), _wide(g)]
		for k in ["quarry", "watchpost", "den"]:
			if g.map.sites.has(k):
				homes.append(Vector2i((g.map.pockets[int(g.map.sites[k]["pocket"])]["at"] as Vector2).round()))
		var tried := 0
		var free := 0
		var hit := 0
		var bare := 0                    # what the tiles alone would have let through (the rule until 26 December)
		var names := {}
		for home: Vector2i in homes:
			_stand(g.player, Nav.middle_of(g.foes.nav.nearest_free(home, 8)) + Vector2(0, 14))
			g.rig.snap()
			await _wait(func(): return g.land._asked.is_empty() and not g.land.chunks.is_empty(), 1200)
			await _frames(10)
			var stood: Array = []
			_pictures(g.world, g.player, stood)
			for j in range(-10, 11):
				for i in range(-17, 18):
					var t: Vector2i = home + Vector2i(i, j)
					if not ev.lands(t):
						continue
					tried += 1
					var look := Rect2(Nav.middle_of(t) + EmberFall.LOOK.position * EmberFall.PX, EmberFall.LOOK.size * EmberFall.PX)
					var on := ""
					for s in stood:
						if (s[1] as Rect2).intersects(look) and _painted(s[0], s[1], look):
							on = str(s[0].get_meta("land", s[0].name))
							break
					bare += 1 if on != "" else 0
					if ev.clear(t):
						free += 1
						if on != "":
							hit += 1
							names[on] = int(names.get(on, 0)) + 1
		_check(tried > 200 and free > tried / 4, "land %d: %d of %d open tiles will do for an ember" % [seed_value, free, tried])
		_check(hit == 0, "in none of them does anything's picture touch it (%s; by the tiles alone %d would)" % [str(names), bare])
		await _end(g)
	Critters.ON = 1


## Every picture that stands on the land: [the Sprite2D, its box in world units].
func _pictures(n: Node, but: Node, out: Array) -> void:
	for c in n.get_children():
		if c == but or c is CanvasItem and not c.visible or c.name == "Ground":
			continue
		if c is Sprite2D and c.texture != null and str(c.name) != "Feet":
			var size: Vector2 = c.texture.get_size() / Vector2(c.hframes, c.vframes)
			if size.x < 400.0 and size.y < 400.0:
				out.append([c, c.global_transform * Rect2(c.offset - (size * 0.5 if c.centered else Vector2.ZERO), size)])
		_pictures(c, but, out)


## Is any pixel of sprite s painted inside `look`?
func _painted(s: Sprite2D, box: Rect2, look: Rect2) -> bool:
	if not _images.has(s.texture):
		_images[s.texture] = s.texture.get_image()
	var img: Image = _images[s.texture]
	if img == null:
		return true
	var part := box.intersection(look)
	var y := part.position.y + 0.5
	while y < part.end.y:
		var x := part.position.x + 0.5
		while x < part.end.x:
			var u := (Vector2(x, y) - box.position) / box.size
			if s.flip_h:
				u.x = 1.0 - u.x
			var px := Vector2i((u * s.texture.get_size() / Vector2(s.hframes, s.vframes)).floor())
			if img.get_pixelv(px.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)).a > 0.3:
				return true
			x += 1.5
		y += 1.5
	return false


var _images := {}


func _embers() -> void:
	var g = _game(WORLD, 2, {}, [], -1.0)
	LandLight.reset()
	await _frames(3)
	var q = g.player
	var ev = g.ember_fall
	var m: LandMap = g.map
	var day := LandLight.day_len()
	for p in g.players:
		p.unhurt = true
	_check(not ev.on, "(off for the checks)")
	ev.on = true
	LandLight.clock = day * 0.3
	await _frames(5)
	_check(not ev.dark and ev.embers.is_empty(), "by day no embers")
	# Night: a line after the night's own, then one now and then.
	var every := EmberFall.EVERY
	EmberFall.EVERY = 2.0
	LandLight.clock = day * 0.65 - 0.2
	var t := await _wait(func(): return LandLight.dark(), 6000)
	_check(t >= 0, "it gets dark")
	t = await _wait(func(): return g.loot.said == str(EmberFall.WORDS["fall"]), int(EmberFall.AFTER_NIGHT * 60.0) + 60)
	_check(t >= int(EmberFall.AFTER_NIGHT * 60.0) - 10, "a line says so, once the night's own has been read (%.1f s)" % (float(t) / 60.0))
	t = await _wait(func(): return ev.embers.size() >= 1, 600)
	_check(t >= 0, "and an ember comes down")
	var e = ev.embers[0]
	_check(ev.marks().is_empty() and not LandLight.extra.any(func(l): return bool(l.get("ember", false))), "while it is high up there is nothing on the maps and no light on the ground")
	var lit: Array = []
	for n in int(EmberFall.FALL * 6.0) + 6:
		await _frames(10)
		lit.append(snappedf(e.lit, 0.01) if is_instance_valid(e) else -1.0)
	var steep := 0.0
	for n in lit.size() - 1:
		steep = maxf(steep, absf(lit[n + 1] - lit[n]))
	_check(e.landed() and lit[-1] == 1.0 and steep < 0.25, "its light comes up on the ground softly as it lands (never more than %.2f in a sixth of a second)" % steep)
	_check(not ev.marks().is_empty() and str(ev.marks()[0][1]) == "ember", "once it lies there the maps mark it")
	_check(e.is_in_group("unlit"), "it glows in the dark")
	# Where they fall, on a wide piece of moor.
	LandLight.fixed = 1.0
	var wide := _wide(g)
	for i in 2:
		_stand(g.players[i], Nav.middle_of(wide + Vector2i(i * 2, 0)) + Vector2(0, 14))
	t = await _wait(func(): return ev.near() >= EmberFall.MOST, 6000)
	_check(t >= 0, "there are never more than %d near you, and there come to be that many" % EmberFall.MOST)
	await _frames(400)
	_check(ev.near() == EmberFall.MOST, "then no more come (%d)" % ev.near())
	var fine := true
	var why: Array = []
	for k in ev.embers.size():
		if ev.embers[k].at.distance_to(q.global_position) > EmberFall.ROUND * TILE:
			continue             # (the ones that fell by the cave mouth before)
		var u: Vector2i = ev.embers[k].tile
		if not m.walkable(u.x, u.y) or m.kind(u.x, u.y) == LandMap.FLOOR or Snow.depth(m, float(u.x) + 0.5, float(u.y) + 0.5) > 0.0:
			fine = false
			why.append("%s is not open moor" % str(u))
		var d := minf(Vector2(u - Nav.tile_of(g.players[0].global_position)).length(), Vector2(u - Nav.tile_of(g.players[1].global_position)).length())
		if d < EmberFall.NEAR - 1.0 or d > EmberFall.FAR + 1.5:
			fine = false
			why.append("%s is %.1f tiles away" % [str(u), d])
		for j in k:
			if Vector2(u - ev.embers[j].tile).length() < EmberFall.APART:
				fine = false
				why.append("%s is by %s" % [str(u), str(ev.embers[j].tile)])
	var far_off = ev.fall(Nav.tile_of(q.global_position) + Vector2i(60, 0))
	far_off.t = EmberFall.FALL
	_check(not ev.marks().is_empty() and ev.marks().all(func(o): return (o[0] as Vector2).distance_to(q.global_position / TILE) <= EmberFall.ROUND + 3.0), "the maps mark only those near you")
	ev._gone(far_off)
	_check(fine, "all on open moor, in sight but not on top of you, and apart %s" % str(why))
	_check(not ev.lands(m.mouth) or m.kind(m.mouth.x, m.mouth.y) != LandMap.FLOOR, "never on a dug floor")
	# A rockslide can come on the same night: the embers are no event any more.
	_check(g.events.running == "" and g.events.marks().is_empty(), "the land's events are free for a rockslide all the while")
	# Picked up: Memory for everybody, and nothing else.
	await _frames(int(EmberFall.FALL * 60.0) + 20)
	var had: Array = g.loot.purses.map(func(p): return int(p.memory))
	e = ev.embers[0]
	var many: int = ev.embers.size()
	EmberFall.EVERY = 0.0
	_stand(q, e.at)
	await _frames(4)
	_check(ev.embers.size() == many - 1 and not (e in ev.embers), "walk over one and it is picked up")
	_check(int(g.loot.purses[0].memory) == had[0] + EmberFall.MEMORY and int(g.loot.purses[1].memory) == had[1] + EmberFall.MEMORY, "it gives everybody %d Memory" % EmberFall.MEMORY)
	_check(g.loot.purses.all(func(p): return int(p.embers) == 0 and int(p.hearts) == 0), "and counts towards no heart any more")
	# What somebody builds out there: none lands in or against it, and one that is built over is picked up.
	var bed: Vector2i = ev.embers.back().tile
	had = g.loot.purses.map(func(p): return int(p.memory))
	many = ev.embers.size()
	_check(ev.clear(bed), "where an ember lies is a place for one")
	var why_not: String = g.homes.put("bedroll", bed, Vector2i(-1, -1), 0, -1, true)
	await _frames(2)
	_check(why_not == "" and ev.embers.size() == many - 1 and int(g.loot.purses[0].memory) == had[0] + EmberFall.MEMORY, "a bedroll put down on one picks it up, it never lies under it (%s)" % why_not)
	_check(not ev.clear(bed) and not ev.clear(bed + Vector2i(1, 0)) and not ev.clear(bed - Vector2i(0, 2)), "and none lands on it, beside it or behind it from then on")
	_check(g.net_state().has(ev.net_state()) and g.net_state().has(g.night.net_state()), "online, both computers compare the embers and the night's clock")
	# Dawn: the rest go out, softly.
	var left: Array = ev.embers.duplicate()
	LandLight.fixed = -1.0
	LandLight.clock = day * 0.9 - 0.1
	await _wait(func(): return LandLight.phase() == "dawn", 6000)
	lit = []
	for n in 30:
		await _frames(10)
		lit.append(-1.0 if left.is_empty() or not is_instance_valid(left[0]) else snappedf(left[0].lit, 0.01))
	var going: Array = lit.filter(func(v): return v >= 0.0)
	steep = 0.0
	for n in going.size() - 1:
		steep = maxf(steep, absf(going[n + 1] - going[n]))
	_check(ev.embers.is_empty() and going.size() > 15 and steep < 0.15, "at dawn the rest go out over some seconds, not at once %s" % str(going.slice(0, 26)))
	_check(not LandLight.extra.any(func(l): return bool(l.get("ember", false))), "and their light with them")
	_check(LandLight.night == 1.0 and ev.marks().is_empty(), "all before it is any lighter (Darren: \"embers at night need to dissappear when the sun comes up\")")
	t = await _wait(func(): return g.loot.said == str(EmberFall.WORDS["out"]), 600)
	_check(t >= 0, "a line says so")
	# A world opened again while dawn is breaking, or by day: none falls, however long you wait.
	EmberFall.EVERY = 0.2
	var had_fallen: int = ev.fallen
	ev.dark = false
	for at in [0.905, 0.955, 0.1]:
		LandLight.clock = day * float(at)
		LandLight.tick(0.0)
		await _frames(240)
	_check(ev.fallen == had_fallen and ev.embers.is_empty() and not ev.dark, "opened again at dawn or by day, there are none")
	EmberFall.EVERY = 0.0
	# Off (the lab's 0): none.
	LandLight.clock = day * 0.65 - 0.2
	await _wait(func(): return LandLight.dark(), 6000)
	await _frames(900)
	_check(ev.embers.is_empty(), "with none asked for, none fall")
	EmberFall.EVERY = every
	await _end(g)
	_check(not LandLight.extra.any(func(l): return bool(l.get("ember", false))), "leaving the Highlands leaves no ember light behind")
