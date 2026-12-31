extends RefCounted
## BATCH 5 OF THE TEST BOT: EVERY RECIPE (Darren, 17 December 2026: "I want every recipe to be sort of checked. To
## make sure that they can be made, and that the items themselves are findable and you can get them and roughly like
## how difficult. Give me a scale of how difficult things are to make. And why.")
##
## Run by play.gd with the argument `recipes` (recipes.sh runs several worlds). Three parts:
##   census()   where every material comes from on THIS land: how many sources, the nearest one by the paths a player
##              walks (from the cave mouth), and which enemy groups live by it.
##   gather()   (first world only, `gather`) the bot really gets each material on the pretend controller and times it:
##              mines tin, copper and rock, fells a pine, gathers heather, hunts a hare, a ptarmigan and a goat. This
##              gives the seconds each unit takes.
##   make_all() every recipe the smelter, the workbench, the anvil, the forge (the Warhorn) and the waystone have is
##              made for real through the stations' own `make` (the debug mode puts exactly what it needs in the bag),
##              and the result is checked.
## The difficulty (1 to 10) is worked out by recipes.py from all three: how much raw material it takes, how long that
## takes to get, how far away it is, what guards it, and what must be done first (Pip's blueprint, three elites).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const TILE := 32.0
const NEAR_DANGER := 14          # tiles: an enemy group living this near a source guards it
const LOOK := 220                # tiles round the cave mouth searched for sources
const HUNT := {"rock_hare": ["hide_small", "gut"], "ptarmigan": ["feather"], "goat": ["hide_large", "goat_horn"]}

var b                            # play.gd
var sources := {}                # item -> {count, nearest (tiles walked), where (tile), guards: [what], note}
var timings := {}                # item -> {seconds, got, note}: what the bot really spent getting it
var stand := -1                  # the brewing stand put up for its later step
var made: Array = []             # one per recipe: {key, name, station, needs, gives, ok, why}
var walk_speed := 220.0


func _init(bot) -> void:
	b = bot


func _g():
	return b._game()


# --- Where things come from --------------------------------------------------------------------

func census() -> void:
	var g = _g()
	var m: LandMap = g.map
	var nav = g.foes.nav
	var home: Vector2 = g.players[0].spawn_point
	walk_speed = float(g.players[0].MOVE_SPEED)
	var c := Nav.tile_of(home)
	# Ore and bare rock: every tile with walkable ground beside it.
	var faces := {LandMap.TIN: [], LandMap.COPPER: [], LandMap.ROCK: []}
	var total := {LandMap.TIN: 0, LandMap.COPPER: 0}
	for y in range(c.y - LOOK, c.y + LOOK):
		for x in range(c.x - LOOK, c.x + LOOK):
			var k := m.kind(x, y)
			if not faces.has(k) or m.fixed(x, y):
				continue
			if total.has(k):
				total[k] += 1
			if k == LandMap.ROCK and maxi(absi(x - c.x), absi(y - c.y)) > 40:
				continue      # (bare rock is everywhere: only the faces near the cave mouth are looked at)
			for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				var s := Vector2i(x, y) + d
				if nav.is_free(s) and m.kind(s.x, s.y) != LandMap.WATER:
					(faces[k] as Array).append(s)
					break
	_put("tin_ore", faces[LandMap.TIN], "%d tiles of tin in the rock" % total[LandMap.TIN], home)
	_put("copper_ore", faces[LandMap.COPPER], "%d tiles of copper in the rock" % total[LandMap.COPPER], home)
	_put("stone", faces[LandMap.ROCK], "any rock face", home)
	# Trees and boulders.
	var pines: Array = []
	var boulders: Array = []
	for t in m.things:
		var cl := Tools.thing_class(t)
		var at := Nav.tile_of(Vector2(float(t["x"]), float(t["y"])) * 2.0)
		if cl == "pine":
			pines.append(at)
		elif cl == "boulder":
			boulders.append(at)
	_put("wood", pines, "%d pines" % pines.size(), home)
	# Heather you can gather (the heath plants of every chunk round the cave mouth).
	var heath: Array = []
	var cc := Vector2i(floori(float(c.x) / LandMap.CHUNK), floori(float(c.y) / LandMap.CHUNK))
	var r := LOOK / LandMap.CHUNK
	for cy in range(cc.y - r, cc.y + r + 1):
		for cx in range(cc.x - r, cc.x + r + 1):
			for pl in m.plants_in(cx, cy):
				if str(pl["n"]).begins_with("heath_"):
					heath.append(Nav.tile_of(Vector2(float(pl["x"]), float(pl["y"])) * 2.0))
	_put("heather", heath, "%d heather bushes" % heath.size(), home)
	# The wildlife: who leaves what.
	var dbg = b.dbg
	for kind in HUNT:
		var homes: Array = []
		var n := 0
		for gr in dbg.groups("wildlife"):
			if kind in gr["kinds"]:
				homes.append(Nav.tile_of(gr["home"]))
				n += (gr["kinds"] as Array).count(kind)
		for item in HUNT[kind]:
			_put(item, homes, "%d %s in %d groups" % [n, kind.replace("_", " "), homes.size()], home)
	# The Warhorn's three pieces: the three elites that carry them.
	var horn: Array = []
	for gr in dbg.groups("goblins") + dbg.groups("hounds"):
		if int(gr["elites"]) > 0 and not gr["room"]:
			horn.append(Nav.tile_of(gr["home"]))
	_put("horn_pieces", horn, "%d groups with an elite (three of them carry the pieces)" % horn.size(), home)
	# Coins: what the land's chests hold, for Pip's bars and blueprint.
	var coins := 0
	var chests := 0
	if g.loot != null:
		for ch in g.loot.chests:
			var plan: Dictionary = ch.get("plan", {})
			if plan.has("coins"):
				coins += int(plan["coins"])
				chests += 1
	sources["coins"] = {"count": coins, "note": "%d coins in %d chests (and %d to %d from each elite)" % [coins, chests, Loot.ELITE_COINS_MIN, Loot.ELITE_COINS_MAX]}


## The nearest of `tiles` by the way a player walks from `home`, how many there are, and which groups live by it.
func _put(item: String, tiles: Array, note: String, home: Vector2) -> void:
	var nav = _g().foes.nav
	var c := Nav.tile_of(home)
	var near: Array = tiles.duplicate()
	near.sort_custom(func(a, z): return (a - c).length_squared() < (z - c).length_squared())
	var best := -1
	var where := Vector2i(-1, -1)
	for t in near.slice(0, 12):
		var s: int = nav.steps(home, Nav.middle_of(t))
		if s >= 0 and (best < 0 or s < best):
			best = s
			where = t
	var guards: Array = []
	if best >= 0:
		for what in ["goblins", "hounds"]:
			for gr in b.dbg.groups(what):
				if gr["room"]:
					continue
				if (Nav.tile_of(gr["home"]) - where).length() <= NEAR_DANGER:
					guards.append("%s (%s)" % [what if what != "creatures" else "moor creatures", ", ".join(_uniq(gr["kinds"]))])
	sources[item] = {"count": tiles.size(), "nearest": best, "where": [where.x, where.y], "guards": guards, "note": note,
		"walk_s": float(best) * TILE / walk_speed * 1.15 if best >= 0 else -1.0}


func _uniq(a: Array) -> Array:
	var out: Array = []
	for x in a:
		if not (str(x) in out):
			out.append(str(x))
	return out


# --- Getting it for real (the first world) -----------------------------------------------------

func gather() -> void:
	var g = _g()
	var bag = g.tools.bag_of(0)
	# Tin and rock: the bot's own mining (play.gd), three times each to average.
	for job in [[LandMap.TIN, "tin_ore", 3], [LandMap.COPPER, "copper_ore", 3], [LandMap.ROCK, "stone", 2]]:
		var item: String = job[1]
		b._begin("Get %s for real" % Bag.NAMES.get(item, item).to_lower(), "Crafting")
		var before: int = bag.count(item)
		var t0: float = b.game_seconds
		var walk := 0.0
		for k in int(job[2]):
			var face: Array = b._find_face(int(job[0]))
			if face.is_empty() and item == "copper_ore":
				# Copper starts at the Old Quarry: go there first (walking, as a player would).
				var q = sources.get("copper_ore", {})
				if int(q.get("nearest", -1)) >= 0:
					var at := Nav.middle_of(Vector2i(int(q["where"][0]), int(q["where"][1])))
					b._note("copper is not near the cave mouth: walking to the nearest (%d tiles by the path)" % int(q["nearest"]))
					var w0: float = b.game_seconds
					if not await b._walk_to(at, 12.0, "the nearest copper"):
						break
					walk += b.game_seconds - w0
			await b._mine(int(job[0]), item)
		var got: int = bag.count(item) - before
		var took: float = b.game_seconds - t0 - walk
		timings[item] = {"seconds": took, "got": got, "walk": walk, "note": "%d in %.0f s of play, walking from one face to the next included%s" % [got, took,
			(" (and %.0f s walking there first)" % walk) if walk > 0.0 else ""]}
		b._note(timings[item]["note"])
		if got < 1:
			b._fail("the bot could not get any %s" % Bag.NAMES.get(item, item).to_lower())
		b._end()
		b.dbg.teleport(0, g.players[0].spawn_point)
		await b.pad.frames(20)
	# Wood.
	b._begin("Get wood for real", "Crafting")
	var w_before: int = bag.count("wood")
	var w0: float = b.game_seconds
	for k in 2:
		await b._fell()
	var wood: int = bag.count("wood") - w_before
	timings["wood"] = {"seconds": b.game_seconds - w0, "got": wood, "note": "%d wood from 2 pines in %.0f s of play" % [wood, b.game_seconds - w0]}
	b._note(timings["wood"]["note"])
	if wood < 1:
		b._fail("the bot could not get any wood")
	b._end()
	# Heather, by hand.
	b._begin("Gather heather by hand", "Crafting")
	await _heather()
	b._end()
	# The wildlife.
	for kind in HUNT:
		b._begin("Hunt a %s for %s" % [kind.replace("_", " "), " and ".join(HUNT[kind].map(func(i): return Bag.NAMES.get(i, i).to_lower()))], "Crafting")
		await _hunt(kind)
		b._end()


func _heather() -> void:
	var g = _g()
	var bag = g.tools.bag_of(0)
	var nav = g.foes.nav
	var home: Vector2 = g.players[0].spawn_point
	var t0: float = b.game_seconds
	# The heather bushes nearest the cave mouth, tried in turn: stand on open ground beside one and gather.
	var c := Nav.tile_of(home)
	var bushes: Array = []
	var m: LandMap = g.map
	var cc := Vector2i(floori(float(c.x) / LandMap.CHUNK), floori(float(c.y) / LandMap.CHUNK))
	for cy in range(cc.y - 4, cc.y + 5):
		for cx in range(cc.x - 4, cc.x + 5):
			for pl in m.plants_in(cx, cy):
				if str(pl["n"]).begins_with("heath_"):
					bushes.append(Vector2(float(pl["x"]), float(pl["y"])) * 2.0)
	bushes.sort_custom(func(a, z): return a.distance_squared_to(home) < z.distance_squared_to(home))
	var before: int = bag.count("heather")
	for at: Vector2 in bushes.slice(0, 6):
		var stand := Vector2i(-1, -1)
		for d: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var t := Nav.tile_of(at) + d
			if nav.is_free(t) and nav.steps(home, Nav.middle_of(t)) >= 0:
				stand = t
				break
		if stand.x < 0:
			continue
		if not await b._walk_to(Nav.middle_of(stand), 8.0, "heather"):
			continue
		if not await b._take("pickaxe"):
			return
		await b._work_at(at, func(): return bag.count("heather") > before, 8.0)
		if bag.count("heather") > before:
			break
	var got: int = bag.count("heather") - before
	timings["heather"] = {"seconds": b.game_seconds - t0, "got": got, "note": "%d heather in %.0f s of play (walking to it included)" % [got, b.game_seconds - t0]}
	b._note(timings["heather"]["note"])
	if got < 1:
		b._fail("could not gather heather from any of the six bushes nearest the cave mouth")


## Goes to the nearest group with this animal and hunts with the sword until one falls or a minute is up.
func _hunt(kind: String) -> void:
	var g = _g()
	var bag = g.tools.bag_of(0)
	var dbg = b.dbg
	var best := {}
	var best_d := INF
	for gr in dbg.groups("wildlife"):
		if not (kind in gr["kinds"]) or g.foes.packs.has(gr["i"]):
			continue
		var d: float = (gr["home"] as Vector2).distance_to(g.players[0].spawn_point)
		if d < best_d:
			best_d = d
			best = gr
	if best.is_empty():
		b._fail("no group of %s on this land" % kind)
		return
	var at: Vector2 = b._stand_near(best["home"], 6)
	if at == Vector2.INF:
		b._fail("no open ground near the %s at %s" % [kind, Nav.tile_of(best["home"])])
		return
	var before := {}
	for item in HUNT[kind]:
		before[item] = bag.count(item)
	dbg.heal(0)
	dbg.teleport(0, at)
	b._skip = 3
	await b.pad.frames(10)
	if not await b._arm("sword"):
		return
	if not await b._until(func(): return g.foes.packs.has(best["i"]), 6.0):
		b._fail("the %s never came onto the land" % kind)
		return
	var pack = g.foes.packs[best["i"]]
	var t0: float = b.game_seconds
	var targets := func():
		return pack.living().filter(func(e): return str(e.kind) == kind).slice(0, 1)
	var r: Dictionary = await b._brawl("sword", targets, 60.0, true)
	# What it left comes to the nearest player (or lies on the ground to walk over).
	await b.pad.frames(60)
	for d in g.loot.drops.lying.duplicate():
		if str(d.get("item", "")) in HUNT[kind] and d.get("at") != null:
			await b._walk_to(d["at"], 8.0, "what the %s left" % kind)
			break
	await b.pad.frames(30)
	var got := {}
	for item in HUNT[kind]:
		got[item] = bag.count(item) - int(before[item])
	var took: float = b.game_seconds - t0
	b._note("%s: %d of the group's %s down in %.0f s; got %s" % [r["end"], r["kills"], kind.replace("_", " "), took,
		", ".join(got.keys().map(func(i): return "%d %s" % [got[i], Bag.NAMES.get(i, i).to_lower()]))])
	for item in HUNT[kind]:
		timings[item] = {"seconds": took, "got": got[item], "kills": int(r["kills"]), "note": "%d from %d %s, %.0f s of hunting once beside them (%s)" % [got[item], int(r["kills"]), kind.replace("_", " "), took, r["end"]]}
	if r["kills"] < 1:
		b._fail("the bot could not catch a %s in a minute (they run)" % kind.replace("_", " "))
	elif got.values().max() < 1:
		b._fail("a %s fell but left nothing the bot could pick up" % kind.replace("_", " "))
	pack = null
	b.pad.let_go()
	dbg.heal(0)
	dbg.teleport(0, g.players[0].spawn_point)
	await b.pad.frames(20)


# --- Making every recipe ------------------------------------------------------------------------

## Every recipe the game has, with its station: [[station, key]].
static func every_recipe() -> Array:
	var out: Array = []
	for kind in Stations.RECIPES:
		for r in Stations.RECIPES[kind]:
			out.append([kind, str(r["key"])])
	for page in Stations.PAGES["anvil"]:
		if page != "":
			for key in Stations.made_keys(page):
				out.append(["anvil", key])
	return out


## Where a recipe of a later step is made: that station, made better. (-1: anywhere.)
func _better_place(st, key: String) -> int:
	var step := int(Stations.recipe(key).get("step", 1))
	if step < 2:
		return -1
	var kind := Stations._place_kind(key)
	var g = _g()
	for r in range(2, 14):          # (a brewing stand is only there once it is built)
		for dx in range(-r, r + 1):
			if kind == "brew" and st.spot_of(kind).is_empty() and stand < 0 and g.homes.put("brewing_stand", Nav.tile_of(g.players[0].global_position) + Vector2i(dx, r)) == "":
				stand = Stations.place_of(Nav.tile_of(g.players[0].global_position) + Vector2i(dx, r))
	var place: int = stand if kind == "brew" else Stations.place_of(st.spot_of(kind)["tile"])
	if st.step_at(kind, place) < step:
		st.better(place, Steps.id_at(kind, step))
	g.players[0].global_position = (Vector2(place % LandMap.SIZE, place / LandMap.SIZE) + Vector2(0.5, 1.4)) * TILE      # (it has to be in reach)
	return place


func make_all() -> void:
	var g = _g()
	var st = g.stations
	var bag = g.tools.bag_of(0)
	var i := 0
	for what in ["bronze", "mossweave", "watering_can", "steel_tools"]:      # (Pip's blueprint, bought from him in a real game; the woodcutter's)
		g.loot.learn(0, what)
	g.loot.forge_twice = true
	for pair in every_recipe():
		var key: String = pair[1]
		var r := Stations.recipe(key)
		var needs := Stations.needs_of(key)
		var row := {"key": key, "name": st.name_of(key), "station": pair[0], "needs": needs, "gives": str(r.get("gives", "")),
			"page": str(r.get("page", "")), "metal": str(r.get("metal", "")), "learn": str(r.get("learn", "")), "n": int(r.get("n", 1)), "ok": false, "why": ""}
		# (A tool is only made when it is better than the one on the belt: the anvil lists tin, copper, bronze in turn.)
		for item in needs:
			b.dbg.give(0, str(item), int(needs[item]))
		# A part already owned (the tin kit a new character starts with) is made again here, to see that it can be.
		var had := false
		if str(r.get("gives", "")) == "part":
			had = (g.owned[0] as Array).has(str(r["id"]))
			(g.owned[0] as Array).erase(str(r["id"]))
		# (A recipe that needs a perk, the Delver's Field Anvil: the perk is given first, and the row says so.)
		var perk := str(r.get("perk", ""))
		if perk != "" and not (g.levels.perks[0] as Array).has(perk):
			g.levels.level = maxi(int(g.levels.level), (g.levels.perks[0] as Array).size() + 1)
			(g.levels.perks[0] as Array).append(perk)
			row["learn"] = "perk " + perk
		var before := _what_is(r)
		var why: String = st.make(0, key, _better_place(st, key))
		if had and not (g.owned[0] as Array).has(str(r["id"])):
			(g.owned[0] as Array).append(str(r["id"]))
		var after := _what_is(r)
		row["why"] = why
		row["ok"] = why == "" and after != before
		if why == "" and after == before:
			row["why"] = "it said yes but nothing came of it"
		made.append(row)
		# Leave the bag empty of what was made (armour, bars), so the next one has room.
		if str(r.get("gives", "")) == "item":
			bag.take(str(r["id"]), int(r.get("n", 1)))
		i += 1
	# The forge's Warhorn and the waystone's mending (their costs: crown.gd MEND_*, waystone_plan.gd).
	var crown = g.crown
	if crown != null:
		made.append({"key": "warhorn", "name": "Rusted Warhorn", "station": "forge", "needs": {"horn_body": 1, "horn_bell": 1, "horn_mouthpiece": 1, "tin_bar": int(crown.MEND_TIN), "copper_bar": int(crown.MEND_COPPER)},
			"gives": "item", "page": "", "metal": "", "learn": "elites", "ok": true, "why": "", "checked": "by tests/highlands_crown.gd, not here"})
	if g.folk != null:
		made.append({"key": "waystone", "name": "Mend the waystone", "station": "waystone", "needs": g.folk.stone_needs(),
			"gives": "", "page": "", "metal": "", "learn": "", "ok": true, "why": "", "checked": "by tests/highlands_folk.gd, not here"})
	var bad := made.filter(func(m): return not m["ok"])
	b._note("%d recipes made through the stations' own `make`, %d refused or gave nothing" % [made.size() - 2, bad.size()])
	for m in bad:
		b._fail("could not make %s (%s): %s" % [m["name"], m["key"], m["why"]])


## Something to compare before and after making `r`.
func _what_is(r: Dictionary) -> String:
	var g = _g()
	var bag = g.tools.bag_of(0)
	match str(r.get("gives", "")):
		"item":
			return str(bag.count(str(r["id"])))
		"part":
			return str((g.owned[0] as Array).count(str(r["id"])))
		"pack":
			return str(bag.pack)
		"satchel":
			return str(g.gear.kits[0].satchel)
		"tool":
			return str(g.tools.make_of(0, str(r["id"])))
		"field_anvil":   # (set up in front of the player at once: delver.gd)
			return str(g.delver.anvil_of(0))
		"boots":         # (the pair worn is made better where it is; else the new pair goes in the bag)
			return "%s/%d" % [g.gear.boots_of(0), bag.count(str(r["id"]))]
	return ""


func report() -> Dictionary:
	var items := {}
	for it in Bag.ORDER:
		items[it] = {"name": Bag.NAMES.get(it, it), "text": Bag.TEXTS.get(it, "")}
	var prices := {}
	var folk = _g().folk if _g() != null else null
	if folk != null:
		prices = {"tin_bar": int(folk.TIN_PRICE), "copper_bar": int(folk.COPPER_PRICE), "blueprint": int(folk.BLUEPRINT_PRICE)}
	return {"sources": sources, "timings": timings, "made": made, "items": items, "prices": prices,
		"walk_speed": walk_speed, "drops": Loot.DROPS, "thing_gives": Tools.THING_GIVES}
