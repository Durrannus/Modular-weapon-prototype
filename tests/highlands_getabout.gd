extends SceneTree
## Checks for getting around (the version after 143): granite and the bronze pickaxe (granite.gd, granite_paint.gd), the
## keepers' waystones and the journeys between them (waystone_plan.gd, waystones.gd, scripts/ui/waystone_screen.gd), and
## what Pip sells besides (pips_wares.gd: the sewn pack and satchel, Wanderer's Boots, bottles).
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_getabout.gd [-- only=plans|granite|stones|landing|two|shop|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const GranitePaint := preload("res://scripts/highlands/granite_paint.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")
const LandPainter := preload("res://scripts/highlands/land_painter.gd")
const StonePlan := preload("res://scripts/highlands/waystone_plan.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Shop := preload("res://scripts/ui/shop.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Save := preload("res://scripts/save.gd")
const Art := preload("res://scripts/art.gd")
const Landing := preload("res://scripts/highlands/landing.gd")

const SEEDS := [101, 777, 424242, 900001, 5150, 3]
const WORLD := 424242
const T := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_getabout_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, save := {}, characters := [], foes := false):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.characters = characters
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO


func _prompt(g, text: String) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(0)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(0)) and (it["at"] as Vector2).distance_to(g.players[0].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return true
	return false


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
	if only in ["", "granite"]:
		await _granite()
	if only in ["", "stones"]:
		await _stones()
	if only in ["", "landing"]:
		await _landing()
	if only in ["", "two"]:
		await _two()
	if only in ["", "shop"]:
		await _shop()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  Getting around: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where it all is ---------------------------------------------------------------------------

func _plans() -> void:
	var placed := {}
	for s in SEEDS:
		var g = Highlands.new()
		g.world_seed = s
		g.lay_land()
		var map: LandMap = g.map
		var cave := Vector2(LandMap.MID, LandMap.MID)
		# Granite.
		# (The Deep Quarry's own is not counted: it stands round the Wyrm's chamber and fills the shaft in the Old Quarry's
		# wall, and the bit round its hoard is never dug at all: tests/highlands_deep.gd.)
		var deep: Dictionary = g.deep_plan.get("ring", {})
		var bad := 0
		var nearest := INF
		for k in map.granite:
			if deep.has(Vector2i(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE)):
				continue
			var x := int(k) % LandMap.SIZE
			var y := int(k) / LandMap.SIZE
			if not map.is_rock(x, y) or map.fixed(x, y):
				bad += 1
			nearest = minf(nearest, Vector2(x, y).distance_to(cave))
		_check(bad == 0 and map.granite.size() > 2000 and nearest >= Granite.NEAR, "land %d: %d tiles of granite, all in plain rock, none within %d tiles of the cave (%d)" % [s, map.granite.size(), Granite.NEAR, nearest])
		var rich: Array = g.chest_plan.filter(func(c): return c.has("granite"))
		var open := 0
		for c in rich:
			open += 1 if _reached(map, c["tile"]) else 0
		_check(rich.size() >= 5 and open == 0, "land %d: %d chests lie behind granite, and no lesser pickaxe digs to one" % [s, rich.size()])
		var named := 0
		for name in map.sites:
			var p: Dictionary = map.pockets[int(map.sites[name]["pocket"])]
			for k in map.granite:
				if deep.has(Vector2i(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE)):
					continue
				if Vector2(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE).distance_to(p["at"]) < minf(float(p["rx"]), float(p["ry"])) + 4.0:
					named += 1
		_check(named == 0, "land %d: none by a named place" % s)
		# The stones.
		var plan: Array = g.waystone_plan
		var ids: Array = plan.map(func(w): return w["id"])
		_check(ids.size() >= 5 and ids[0] == "quarry" and "scrapyard" in ids, "land %d: %d waystones besides the Watchpost's, the Old Quarry's first (%s)" % [s, ids.size(), ", ".join(ids)])
		var close := INF
		for a in plan.size():
			for b in a:
				close = minf(close, Vector2(plan[a]["tile"]).distance_to(Vector2(plan[b]["tile"])))
			if plan[a]["id"] != "quarry" and not (g.folk_plan["stone"] as Dictionary).is_empty():
				close = minf(close, Vector2(plan[a]["tile"]).distance_to(Vector2(g.folk_plan["stone"]["tile"])))
		_check(close >= StonePlan.APART, "land %d: none within %d tiles of another (%d), but for the Bible's own two" % [s, StonePlan.APART, close])
		var stand := true
		for w in plan:
			var t: Vector2i = w["tile"]
			if not map.walkable(t.x, t.y) or map.veil_of.has(t.y * LandMap.SIZE + t.x):
				stand = false
			for c in g.chest_plan:
				if (c["tile"] as Vector2i) == t:
					stand = false
		_check(stand, "land %d: every one stands on open ground, on nothing" % s)
		# The Fault's quest, and Cairn Field's: any pickaxe gets through, and nothing stands on their ground.
		if bool(g.fault_plan.get("ok", false)):
			var must := FaultPlan.ways(g.fault_plan).duplicate()
			must.merge(g.fault_plan["crack"])
			for t: Vector2i in g.fault_plan["fall"]:      # (the land's own fall in the middle of the stretch, and room to dig past its sides)
				for j in range(-4, 5):
					for i in range(-4, 5):
						must[t + Vector2i(i, j)] = true
			var hard := 0
			for t: Vector2i in must:
				hard += int(map.granite.has(t.y * LandMap.SIZE + t.x))
			_check(must.size() > 100 and hard == 0, "land %d: no granite on any of the %d tiles you dig or walk to the Fault's altar" % [s, must.size()])
			_check(_way_to(map, g.fault_plan["altar"], must), "land %d: and a tin pickaxe gets from the crack's mouth to the altar" % s)
		var body = g.pages_plan.get("body")
		var trod: Array = plan.filter(func(w): return FaultPlan.ways(g.fault_plan).has(w["tile"]) or body is Vector2i and Vector2(w["tile"]).distance_to(Vector2(body)) < 2.0)
		_check(trod.is_empty(), "land %d: no waystone on the Fault's way or on the keeper who sits dead on the moor" % s)
		for id in ["cairns", "fault"]:
			if map.sites.has(id) and int(map.sites[id].get("pocket", -1)) >= 0:
				print("      land %d: %s %s" % [s, StonePlan.NAMES[id], "has its waystone" if id in ids else "has none (no open ground 80 tiles from the others)"])
				placed[id] = int(placed.get(id, 0)) + int(id in ids)
		g.free()
	_check(int(placed.get("cairns", 0)) >= 3 and int(placed.get("fault", 0)) >= 3, "Cairn Field and the Fault have their waystones in most lands (%s of %d)" % [str(placed), SEEDS.size()])
	_check(StonePlan.cost("quarry", Vector2i(300, 384)) == {"stone": 10, "tin_bar": 2}, "the Old Quarry's takes 10 stone and 2 tin bars")
	_check(StonePlan.cost("watchpost", Vector2i(300, 384)).has("copper_bar") and StonePlan.cost("den", Vector2i(200, 384)).has("hound_fang")
		and StonePlan.cost("gorge", Vector2i(200, 384)).has("goat_horn") and StonePlan.cost("scrapyard", Vector2i(200, 384)).has("bronze_bar"), "and the farther out, the more")
	_check(GranitePaint.T == PaintedLand.T and GranitePaint.PX == PaintedLand.PX and GranitePaint.PL == PaintedLand.PL and GranitePaint.RW == PaintedLand.RW and GranitePaint.RH == PaintedLand.RH, "granite's painter and the land's agree on their numbers")
	_check(Art.texture("items/granite_icon.png") != null and ItemArt.size("item_bottle") == Vector2(16, 16) and ItemArt.size("drop_hound_fang") == Vector2(12, 12) and ItemArt.icon("wanderer_boots") != null, "every new thing has its pictures")


## From open ground outside, over `must`'s tiles alone, dug where they are rock, is the altar reached without granite?
func _way_to(map: LandMap, altar: Vector2i, must: Dictionary) -> bool:
	var seen := {altar: true}
	var stack: Array = [altar]
	while not stack.is_empty():
		var t: Vector2i = stack.pop_back()
		if not must.has(t) and map.walkable(t.x, t.y) and not map.veil_of.has(t.y * LandMap.SIZE + t.x):
			return true
		for s: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := t + s
			if seen.has(n) or map.granite.has(n.y * LandMap.SIZE + n.x) or map.fixed(n.x, n.y) or not must.has(n) and not map.walkable(n.x, n.y):
				continue
			seen[n] = true
			stack.append(n)
	return false


## Could a tin or copper pickaxe dig to this tile? (Out from it, through whatever is not granite and not kept for good,
## to open ground outside the place it lies in.)
func _reached(map: LandMap, from: Vector2i) -> bool:
	var own := int(map.veil_of.get(from.y * LandMap.SIZE + from.x, -1))
	var seen := {from: true}
	var stack: Array = [from]
	while not stack.is_empty():
		var t: Vector2i = stack.pop_back()
		var k := t.y * LandMap.SIZE + t.x
		if map.walkable(t.x, t.y) and int(map.veil_of.get(k, -1)) != own:
			return true
		if seen.size() > 1500:
			return true
		for s: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := t + s
			if seen.has(n) or map.granite.has(n.y * LandMap.SIZE + n.x) or map.fixed(n.x, n.y) and int(map.veil_of.get(n.y * LandMap.SIZE + n.x, -1)) != own:
				continue
			seen[n] = true
			stack.append(n)
	return false


# --- Granite and the pickaxe ---------------------------------------------------------------------

## A tile of granite with open ground under it (its foot is seen), nearest the cave.
func _foot_of(map: LandMap) -> Vector2i:
	var best := Vector2i(-1, -1)
	for k in map.granite:
		var t := Vector2i(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE)
		if map.kind(t.x, t.y) == LandMap.ROCK and map.walkable(t.x, t.y + 1) and map.walkable(t.x, t.y + 2) and map.walkable(t.x, t.y + 3) \
				and (best.x < 0 or Vector2(t).distance_to(Vector2(LandMap.MID, LandMap.MID)) < Vector2(best).distance_to(Vector2(LandMap.MID, LandMap.MID))):
			best = t
	return best


func _blow(tools) -> void:
	tools.hands[0].tool = 0
	tools.hands[0].dir = Vector2(0, -1)
	tools._strike(0)


func _granite() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var map: LandMap = g.map
	var p = g.player
	var tools = g.tools
	var t := _foot_of(map)
	_stand(p, (Vector2(t) + Vector2(0.5, 1.7)) * T)
	g.rig.snap()
	g.land.prime()
	await _frames(20)
	tools.hands[0].slot = tools.FIRST_TOOL
	for make in ["basic", "tin", "copper"]:
		tools.hands[0].belt["pickaxe"] = make
		g.loot.said = ""
		tools._granite_said = -99.0
		var target: Dictionary = tools.find(p, tools.hands[0], Vector2(0, -1))
		_check(target.get("tile", Vector2i.ZERO) == t and bool(target.get("granite", false)) and bool(target.get("fixed", false)), "a %s pickaxe finds the granite, and that it is too hard" % make)
		for n in 6:
			_blow(tools)
			await _frames(2)
		_check(map.is_granite(t.x, t.y) and g.loot.said == Granite.WORDS, "and six blows of it do nothing but say so (\"%s\")" % g.loot.said)
	tools.hands[0].belt["pickaxe"] = "bronze"
	var target: Dictionary = tools.find(p, tools.hands[0], Vector2(0, -1))
	_check(bool(target.get("granite", false)) and not bool(target.get("fixed", false)), "a bronze one can break it")
	_check(tools.blows_for(tools.hands[0], target) == 2, "in two blows (%d)" % tools.blows_for(tools.hands[0], target))
	var had: int = tools.bag_of(0).count("granite")
	for n in 2:
		_blow(tools)
		await _frames(4)
	_check(not map.is_rock(t.x, t.y) and not map.is_granite(t.x, t.y), "two blows of bronze, and it is gone")
	await _frames(90)
	_check(tools.bag_of(0).count("granite") == had + 1 and tools.bag_of(0).count("stone") == 0, "it gave one crushed granite, and no stone")
	# With no room for it, it is left lying: digging never stops for a full inventory.
	for i in 40:
		tools.bag_of(0).add("wood", 99)
	var again := _foot_of(map)
	_stand(p, (Vector2(again) + Vector2(0.5, 1.7)) * T)
	g.rig.snap()
	await _frames(10)
	for n in 2:
		_blow(tools)
		await _frames(4)
	_check(not map.is_rock(again.x, again.y), "and with a full inventory it still breaks")
	# The painter's copy has it, and a chunk with none is not touched.
	_check(map.frozen().granite.size() == map.granite.size(), "the painters see it")
	# The Fault's crack stays plain from end to end, whatever is built on it.
	var line: Array = map.sites["fault"]["line"]
	var near := 0
	for k in map.granite:
		var at := Vector2(int(k) % LandMap.SIZE + 0.5, int(k) / LandMap.SIZE + 0.5)
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[0], line[1])) < Granite.CRACK_ROOM - 6.0:
			near += 1
	_check(near == 0, "no granite by the Fault's crack, whose rockfalls any pickaxe digs (%d)" % near)
	_same_stone(map)
	await _end(g)


## Every chunk with granite in it, its stone laid by the land helper and by the script: the same bytes. (Some were dug a
## moment ago, some lie in the snow.) What granite adds to a chunk's painting is printed.
func _same_stone(map: LandMap) -> void:
	if not Helper.quick():
		print("  (no land helper here: the script paints alone)")
		return
	var chunks := {}
	for k in map.granite:
		chunks[Vector2i(int(k) % LandMap.SIZE / GranitePaint.CH, int(k) / LandMap.SIZE / GranitePaint.CH)] = true
	var wrong: Array = []
	var took := [0, 0, 0]                       # by the helper, by the script, with no granite at all
	var all: Dictionary = map.granite
	for c: Vector2i in chunks:
		var got: Array = []
		for how in 3:
			GranitePaint.ON = how == 0
			map.granite = all if how < 2 else {}
			var t0 := Time.get_ticks_usec()
			var img: Image = PaintedLand.paint(map, c.x, c.y, LandPainter.art, LandPainter.sheets)["img"]
			took[how] += Time.get_ticks_usec() - t0
			got.append(img.get_data())
		if got[0] != got[1]:
			wrong.append(c)
	GranitePaint.ON = true
	map.granite = all
	_check(chunks.size() > 100 and wrong.is_empty(), "%d chunks with granite are painted the same by the land helper and by the script, to the byte (%s differ)" % [chunks.size(), str(wrong)])
	print("  granite adds %.1f ms a chunk with the helper, %.1f without" % [float(took[0] - took[2]) / 1000.0 / chunks.size(), float(took[1] - took[2]) / 1000.0 / chunks.size()])


# --- The waystones --------------------------------------------------------------------------------

func _stones() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var p = g.player
	var ways = g.waystones
	var folk = g.folk
	var bag = g.tools.bag_of(0)
	var q = ways.by_id("quarry")
	_check(q != null and not ways.any_lit() and not ("Travel by waystone" in g.hall.rows()), "nothing is lit at first, and the forge offers no journey")
	_stand(p, q.feet + Vector2(0, 26))
	g.rig.snap()
	await _frames(5)
	_check(_prompt(g, "Mend the waystone: 10 stone, 2 tin bars"), "the Old Quarry's stone says what it takes (%s)" % ways.words(q))
	ways.use(q, 0)
	_check(not folk.lit("quarry") and g.loot.said == "Not enough yet. You have 0 stone and 0 tin bars.", "without it, it says what is missing (\"%s\")" % g.loot.said)
	bag.add("stone", 12)
	bag.add("tin_bar", 3)
	var hidden: int = g.charts.seen_count()
	var far := Vector2i(q.tile.x - 35, q.tile.y)
	_check(not g.charts.seen(far.x, far.y), "(35 tiles off, the map is still fog)")
	ways.use(q, 0)
	_check(folk.lit("quarry") and bag.count("stone") == 2 and bag.count("tin_bar") == 1, "with it, one press mends it and takes it")
	_check(g.charts.seen(far.x, far.y) and g.charts.seen_count() > hidden + 3000, "and the map clears round it (%d tiles more)" % (g.charts.seen_count() - hidden))
	_check(q.actor.anim == "waystone_repair" and not _prompt(g, ways.words(q)), "it cannot be used while it is being mended")
	await _frames(70)
	_check(q.actor.anim == "waystone_lit" and _prompt(g, "Travel to the forge"), "then it is lit, and leads to the forge")
	await _frames(60)
	var shine := LandLight.extra.filter(func(l): return str(l.get("way", "")) == "quarry")
	_check(shine.size() == 1 and bool(shine[0]["night"]) and is_equal_approx(float(shine[0]["strength"]), ways.LIGHT_FULL), "and lights the ground round it in the dark (%s)" % str(shine))
	_check(not LandLight.extra.any(func(l): return l.has("way") and str(l["way"]) != "quarry"), "(a broken stone gives no light)")
	_check("Travel by waystone" in g.hall.rows(), "the forge offers the journey back")
	ways.use(q, 0)
	_check(folk.travelling() and not ways.screen.is_open, "with one place to go, you go at once")
	await _frames(90)
	_check(p.global_position.distance_to(folk.forge_spot()) < 60.0, "to the cave mouth")
	folk.go_to_stone(0)
	await _frames(90)
	_check(p.global_position.distance_to(ways.spot(q)) < 60.0, "and from the forge back to the stone")
	# Two more, and the list.
	var others: Array = ways.stones.filter(func(s): return s.id != "quarry")
	for s in others.slice(0, 2):
		var need: Dictionary = ways.need(s)
		for item in need:
			bag.add(item, int(need[item]))
		_check(ways.mend(s, 0), "%s's is mended with %s" % [s.name, StonePlan.words(need, Bag)])
	await _frames(70)
	_check(ways.words(q) == "Travel by waystone" and ways.places("quarry").size() == 3 and ways.places("forge").size() == 3, "a lit stone leads to all the others and to the forge")
	ways.use(q, 0)
	_check(ways.screen.is_open and paused and not folk.travelling() and str(ways.screen.places[0]["name"]) == "The forge", "now you choose, and the game stands still")
	_check(bool(g.ui.covered.call()), "and the words by the stone are not drawn under the list")
	_check(ways.screen.box().size.y <= 330.0 and ways.screen.far_words(ways.screen.places[0]).contains("tiles"), "each says how far it lies (%s)" % ways.screen.far_words(ways.screen.places[0]))
	ways.screen.stay()
	_check(not paused and not folk.travelling(), "B stays where you are")
	ways.use(q, 0)
	ways.screen.move(-1)
	var to: Dictionary = ways.screen.places[ways.screen.row]
	_check(ways.screen.row == 2, "up from the first is the last")
	ways.screen.confirm()
	await _frames(90)
	_check(not paused and p.global_position.distance_to(to["at"]) < 60.0, "A goes there (%s)" % to["name"])
	# The longest list there can be.
	var most: Array = []
	for i in 9:
		most.append({"id": "x", "name": "The Keeper's Watchpost", "at": Vector2.ZERO})
	ways.screen.places = most
	_check(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(ways.screen.box()), "the longest list still fits the screen")
	# Marks.
	var marks: Array = ways.marks(false)
	_check(marks.size() >= 3 and marks.any(func(m): return m[1]), "the maps mark the stones you know (%d)" % marks.size())
	# Nothing can be built on one.
	_check(g.homes.why_not("wall_wood", q.tile) == "Not here", "nothing can be built over a waystone")
	# A creature after you, and nobody travels.
	await _end(g)
	# The ground round a mended stone in an ordinary place is quiet.
	g = _game(WORLD, 1, {}, [], true)
	await _frames(4)
	var s = null
	for w in g.waystones.stones:
		if w.id != "quarry" and g.foes.plan.any(func(x): return int(x.get("pocket", -1)) == w.pocket):
			s = w
	if s != null:
		g.folk.stones[s.id] = true
		g.waystones.show_all()
		var quiet := true
		for k in g.foes.plan.size():
			if int(g.foes.plan[k].get("pocket", -1)) == s.pocket and not g.foes.quiet.has(k):
				quiet = false
		_check(quiet, "what lived by %s's stone does not come back" % s.name)
	g.folk.stones["quarry"] = true
	g.waystones.show_all()
	var brute := true
	for k in g.foes.plan.size():
		if int(g.foes.plan[k].get("pocket", -1)) == g.waystones.by_id("quarry").pocket and g.foes.quiet.has(k):
			brute = false
	_check(brute, "but the Old Quarry's brute does: every new horn needs him")
	await _end(g)


## Everybody lands on open ground beside the stone, seen whole (version 146; the Overseer: Cairn Field's put you behind a
## cairn). Asked of what really stands on the land and is drawn, not of landing.gd's own sums.
func _landing() -> void:
	var moved := 0
	# (The first form's Cairn Field is where it was seen, so world WORLD is asked in both.)
	for one in [[WORLD, {"seed": WORLD, "land": Highlands.WorldGen.GEN}], [WORLD, {}], [101, {}], [777, {}]]:
		var s: int = one[0]
		var g = _game(s, 3, one[1])
		await _frames(4)
		var folk = g.folk
		var ends: Array = [["the forge", folk.forge_spot()]]
		if folk.has_stone():
			ends.append(["the Watchpost", folk.stone_spot()])
		for w in g.waystones.stones:
			folk.stones[w.id] = true
			ends.append([w.name, g.waystones.spot(w)])
		g.waystones.show_all()
		for e in ends:
			var to: Vector2 = e[1]
			await _look_at(g, to)
			var old := _hiding(g, to)
			for n in [1, 3]:
				var at: Array = Landing.places(g, to, n)
				var bad: Array = []
				var far := 0.0
				var apart := INF
				for k in n:
					bad += _hiding(g, at[k])
					far = maxf(far, (at[k] as Vector2).distance_to(to))
					if _stuck(g, at[k]):
						bad.append("stuck")
					for j in k:
						apart = minf(apart, (at[k] as Vector2).distance_to(at[j]))
				_check(bad.is_empty() and far <= Landing.REACH and apart >= Landing.APART - 0.2, "land %d, %s: %d land%s in the open beside it, %.1f tiles off at most%s" % [s, e[0], n, "s" if n == 1 else "", far / T, "" if bad.is_empty() else " (%s)" % str(bad)])
			if not old.is_empty():
				moved += 1
		if not one[1].is_empty():
			# The journey itself, and the words by the stone not drawn while the land is still dark.
			var cairns = g.waystones.by_id("cairns")
			if cairns != null:
				await _look_at(g, g.waystones.spot(cairns))
			_check(cairns != null and not _hiding(g, g.waystones.spot(cairns)).is_empty() or cairns == null, "(what these checks look for is there: straight in front of Cairn Field's stone a cairn hides you)")
			await _look_at(g, folk.forge_spot())
			if cairns != null:
				_check(folk.go(g.waystones.spot(cairns), 0), "off to Cairn Field")
				var dark := 0
				var shown := 0
				var lit := false
				for n in 400:
					await physics_frame
					var c: float = maxf(g.ui.fade, g.land.cover())
					if c > g.DARK_FROM and not g.ui.prompts.is_empty():
						dark += 1
						shown += 0 if bool(g.ui.covered.call()) else 1
					if not folk.travelling() and c <= 0.0 and not g.ui.prompts.is_empty():
						lit = not bool(g.ui.covered.call())
						if n > 60:
							break
				_check(dark > 0 and shown == 0, "while the screen is dark the words by a stone are not drawn (%d ticks)" % dark)
				_check(lit, "and once the land is there they are")
				_check(g.players.all(func(p): return _hiding(g, p.global_position).is_empty() and p.global_position.distance_to(cairns.feet) < 5.0 * T), "and everybody stands in the open by Cairn Field's stone")
		await _end(g)
	_check(moved > 0, "of all those, %d would have ended behind something as it was" % moved)


func _look_at(g, at: Vector2) -> void:
	for k in g.players.size():
		g.players[k].global_position = at + Vector2(0, 24 * k)
		g.players[k].velocity = Vector2.ZERO
	g.rig.snap()
	await _frames(2)
	g.land.settle()
	await _frames(2)


## What stands on the land and is drawn over somebody whose middle is at `at`: a picture sorted after theirs that has
## more than a few of its pixels over them.
func _hiding(g, at: Vector2) -> Array:
	var out: Array = []
	var body := Rect2(at + Vector2(-9, 14 - 36), Vector2(18, 36))
	for n in g.world.get_children():
		if not (n is Sprite2D) or not n.visible or n.texture == null or n.position.y <= at.y or n.z_index != 0:
			continue
		var r: Rect2 = n.get_transform() * n.get_rect()
		if not r.intersects(body):
			continue
		var img: Image = n.texture.get_image()
		if img.is_compressed():
			img.decompress()
		var over := 0
		for y in range(0, 36, 2):
			for x in range(0, 18, 2):
				var q: Vector2 = (n.get_transform().affine_inverse() * (body.position + Vector2(x, y))) - n.get_rect().position
				if n.flip_h:
					q.x = n.get_rect().size.x - q.x
				if q.x >= 0.0 and q.y >= 0.0 and q.x < float(img.get_width()) and q.y < float(img.get_height()) and img.get_pixel(int(q.x), int(q.y)).a > 0.5:
					over += 1
		if over > 8:
			out.append("%s over %d%%" % [str(n.get_meta("land", n.name)), roundi(float(over) * 100.0 / 162.0)])
	return out


## Would a body there be inside something that stops it?
func _stuck(g, at: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = 15.0
	q.shape = c
	q.transform = Transform2D(0.0, at)
	q.collision_mask = g.players[0].collision_mask
	q.exclude = g.players.map(func(p): return p.get_rid())
	return not g.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _two() -> void:
	var g = _game(WORLD, 2)
	await _frames(4)
	var ways = g.waystones
	var q = ways.by_id("quarry")
	g.tools.bag_of(0).add("stone", 4)
	g.tools.bag_of(1).add("stone", 8)
	g.tools.bag_of(1).add("tin_bar", 2)
	_check(ways.mend(q, 0) and g.tools.bag_of(0).count("stone") == 0 and g.tools.bag_of(1).count("stone") == 2 and g.tools.bag_of(1).count("tin_bar") == 0, "two players: it takes from both, whoever uses it first")
	await _frames(70)
	ways.use(q, 1)
	await _frames(90)
	_check(g.players.all(func(p): return p.global_position.distance_to(g.folk.forge_spot()) < 80.0), "and takes both home")
	await _end(g)


# --- Pip's shop ------------------------------------------------------------------------------------

func _open_shop(g) -> void:
	g.folk.pip = 3
	g.folk.kept_open = true
	g.folk.found["room_asked"] = true
	g.folk._show()


func _shop() -> void:
	var g = _game(WORLD)
	await _frames(4)
	var folk = g.folk
	var shop = folk.shop
	var bag = g.tools.bag_of(0)
	var p = g.player
	g.errands.told = {"shiny": true, "hide": true}     # (his side quests' words have checks of their own)
	_check(not folk.shop_open(), "(his shop is shut at first)")
	_open_shop(g)
	shop.open(0)
	var sold: Array = shop.items()
	_check(["pack_hide", "satchel_hide", "wanderer_boots", "bottle"].all(func(x): return x in sold), "he sells the Hide Pack, the Hide Satchel, Wanderer's Boots and bottles (%s)" % ", ".join(sold))
	_check(shop.line == folk.SHOP_LINE, "the first time, his usual words")
	shop.close()
	shop.open(0)
	_check(shop.line == folk.STONE_TIP and folk.found.has("stone_tip"), "the next time he tells of the stone by the quarry")
	_check(g.waystones.marks(true).size() == 1 and g.waystones.marks(false).is_empty(), "and it is marked on the whole map")
	shop.close()
	shop.open(0)
	_check(shop.line == folk.SHOP_LINE, "once only")
	_check(Shop.CLOTH.encloses(Shop.ware_rect(7)) and Shop.top_for(11, 12, 0) == 1, "of a stock of twelve, eight lie on his cloth at a time, and it scrolls")
	_check(shop.price_words("pack_hide") == "6 small hides, 2 gut" and shop.price_words("satchel_hide") == "3 large hides, 2 gut", "hides are the price of what he sews (%s)" % shop.price_words("pack_hide"))
	_check(folk.buy(0, "pack_hide") == "Bring him 6 more small hides and 2 more gut." and int(bag.pack) == 0, "without them he says what he needs (%s)" % folk.buy(0, "pack_hide"))
	bag.add("hide_small", 7)
	bag.add("hide_large", 3)
	bag.add("gut", 4)
	var cap: int = bag.cap()
	_check(folk.buy(0, "pack_hide") == "" and int(bag.pack) == 1 and bag.cap() == cap + Bag.COLS and bag.count("hide_small") == 1 and bag.count("gut") == 2, "with them the pack is yours: %d slots" % bag.cap())
	_check(folk.buy(0, "satchel_hide") == "" and g.gear.size_of(0) == Vector2i(3, 4) and bag.count("hide_large") == 0, "and the satchel: 3 by 4")
	_check(not ("pack_hide" in shop.items()) and not ("satchel_hide" in shop.items()) and folk.buy(0, "pack_hide") != "", "what you have leaves his stock")
	_check(folk.buy(0, "wanderer_boots") != "" and folk.buy(0, "bottle") != "", "no coins, no boots and no bottle")
	g.loot.purses[0].coins = 50
	_check(folk.buy(0, "wanderer_boots") == "" and bag.count("wanderer_boots") == 1 and int(g.loot.purses[0].coins) == 50 - Wares.BOOTS_PRICE, "the boots cost %d coins" % Wares.BOOTS_PRICE)
	_check(folk.buy(0, "bottle") == "" and folk.buy(0, "bottle") == "" and bag.count("bottle") == 2, "bottles %d each, as many as you like" % Wares.BOTTLE_PRICE)
	_check(not ("wanderer_boots" in shop.items()) and "bottle" in shop.items(), "one pair is enough")
	shop.close()
	# On and off, on the Character page.
	var packs = g.packs
	_check(is_equal_approx(g.gear.pace(p), 1.0), "carried, they do nothing")
	_check(g.gear.boots_on(0, "wanderer_boots") and bag.count("wanderer_boots") == 0 and is_equal_approx(g.gear.pace(p), 1.03), "worn, you walk 3% faster")
	var body: Array = packs.stat_groups(0)[0][1]
	_check(body.any(func(r): return r[0] == "Move speed" and r[1] == "103%"), "and the Character page says so")
	packs.open(0)
	packs.flip(0, 1)
	packs.views[0].eq = packs.BOOTS_SPOT
	_check(str(packs.foot_of(0)["name"]) == "Wanderer's Boots", "the boots' place shows them (%s)" % packs.foot_of(0))
	packs._equip(0)
	_check(g.gear.boots_of(0) == "" and bag.count("wanderer_boots") == 1, "a press there takes them off")
	packs._wear(0, "wanderer_boots")
	_check(g.gear.boots_of(0) == "wanderer_boots", "and one on them in the bag puts them on")
	packs.close(0)
	# How fast they really are: two seconds' walk with and without.
	var ran: Array = []
	for worn in [true, false]:
		if not worn:
			g.gear.boots_off(0)
		_stand(p, folk.forge_spot() + Vector2(0, 30))
		p.input.move = Vector2(1, 0)
		await _frames(10)
		var from: float = p.global_position.x
		await _frames(20)
		ran.append(p.global_position.x - from)
		p.input.move = Vector2.ZERO
		await _frames(20)
	_check(ran[0] > ran[1] * 1.015 and ran[0] < ran[1] * 1.05, "over the ground too (%.1f against %.1f)" % ran)
	await _end(g)


# --- The saves ---------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD, 1, {"seed": WORLD, "id": "getabout", "name": "Getabout", "unsaved": true})
	await _frames(4)
	var q = g.waystones.by_id("quarry")
	g.tools.bag_of(0).add("stone", 10)
	g.tools.bag_of(0).add("tin_bar", 2)
	g.waystones.mend(q, 0)
	g.tools.bag_of(0).add("wanderer_boots", 1)
	g.gear.boots_on(0, "wanderer_boots")
	var t := _foot_of(g.map)
	var world: Dictionary = g._world_now().duplicate(true)
	var kit: Dictionary = g.gear.kit_data(0)
	await _end(g)
	world.erase("unsaved")
	g = _game(WORLD, 1, world)
	await _frames(4)
	q = g.waystones.by_id("quarry")
	_check(g.folk.lit("quarry") and q.actor.anim == "waystone_lit", "a mended stone is still lit when the world is opened again")
	_check(g.charts.seen(q.tile.x - 35, q.tile.y), "and the map still clear round it")
	_check(g.map.is_granite(t.x, t.y), "the granite is where it was")
	g.gear.set_kit_data(0, kit)
	_check(g.gear.boots_of(0) == "wanderer_boots", "the boots are in the character's save")
	g.gear.set_kit_data(0, {"satchel": 0, "worn": [], "armour": {}, "boots": "nonsense"})
	_check(g.gear.boots_of(0) == "", "boots the game does not know are left out")
	await _end(g)
	# A world from before any of this: no "stones" but the Watchpost's, which stays lit.
	var old := world.duplicate(true)
	old["folk"] = {"pip": 3, "stones": ["watchpost"], "found": ["roost", "watch"]}
	g = _game(WORLD, 1, old)
	await _frames(4)
	_check(g.folk.lit("watchpost") and not g.folk.lit("quarry") and g.waystones.any_lit() and g.folk.kept_open, "an older world keeps the Watchpost's stone lit, and Pip's shop open")
	await _end(g)
