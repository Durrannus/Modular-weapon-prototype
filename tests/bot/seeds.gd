extends RefCounted
## BATCH 10, MANY RANDOM WORLDS (Darren, 17 December 2026: "add all that"; 18 December: "build them all").
##
## Makes many worlds from random numbers the way the game makes one (WorldGen, then the enemies', chests', Pip's and
## the finds' plans, the Scrapyard cut in, the snow, the stations; no save, no window, nothing drawn), and checks each
## is fair from the cave mouth, walking round the rock as the enemies' way-finder does:
##   - every named place, Pip's cage, Pip's spot at the base, the waystone, the Scrapyard gate and every keeper's find
##     can be walked to;
##   - the chests can be walked to (a hidden room's chest is behind its fake wall: dug to, so not counted);
##   - tin is near the base, copper is out in the middle ring and can be walked to;
##   - no hostile group lives in the safe hills round the cave;
##   - the three stations stood by the cave mouth; Rattlecrown's Scrapyard fitted;
##   - there is wood (pines) near the base.
## Numbers that are far off every other world's are pointed out too.
##
##   godot --headless --path . -s tests/bot/play.gd -- seeds count=100 [first=..] [part=k/n] out=..
##   tests/bot/seeds.sh [--count 100] [--jobs 4]

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const Finds := preload("res://scripts/highlands/finds.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Nav := preload("res://scripts/highlands/nav.gd")

const SAFE_TILES := 40.0         # foe_plan.gd SAFE: nothing hostile lives nearer the cave
const TIN_NEAR := 40             # tin within this many steps of walking from the cave mouth
const WOOD_NEAR := 30.0          # pines within this many tiles

var b
var count := 100
var first := 0                   # the first world's number (0: random, from the bot's dice)
var part := [0, 1]
var worlds: Array = []           # one entry per world


func _init(bot, count_: int, first_: int, part_: Array) -> void:
	b = bot
	count = count_
	first = first_
	part = part_


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = first if first > 0 else 20261218
	var seeds: Array = []
	for i in count:
		seeds.append(100000 + rng.randi() % 900000)
	for i in seeds.size():
		if i % int(part[1]) != int(part[0]):
			continue
		b._begin("World %d" % seeds[i], "Many worlds")
		await _check(int(seeds[i]))
		b._end()


func _check(seed_value: int) -> void:
	var t0 := Time.get_ticks_usec()
	var map := WorldGen.make(seed_value)
	var groups := FoePlan.make(map)
	var chests := LootPlan.make(map, groups)
	var folk := FolkPlan.make(map, groups, chests)
	var finds := Finds.plan(map, chests, folk)
	var crown := CrownPlan.make(map)
	if crown.get("ok", false):
		CrownPlan.stamp(map, crown)
		chests.append_array(crown["chests"])
	var chest_tiles: Array = []
	for c in chests:
		if c.get("tile") is Vector2i:
			chest_tiles.append(c["tile"])
	Snow.stamp(map, chest_tiles)
	var keep: Array = chest_tiles.duplicate()
	if (folk.get("pip", {}) as Dictionary).get("tile") is Vector2i:
		keep.append(folk["pip"]["tile"])
	var stations: Array = Stations.stamp(map, keep)
	var nav := Nav.new()
	nav.setup(map)
	var made_s := (Time.get_ticks_usec() - t0) / 1000000.0
	b._skip = 2                  # (making a world all at once is not a frame of play)
	await b.pad.frames(1)
	var home := map.spawn * 32.0
	var w := {"seed": seed_value, "made_s": made_s, "unreached": [], "places": {}}
	# Named places, Pip, the waystone, the gate, the finds.
	var want := {}
	for name in map.sites:
		var s: Dictionary = map.sites[name]
		if s.get("at") is Vector2:
			want[str(name)] = Vector2i(s["at"])
	for k in ["roost", "pip", "stone"]:
		var f: Dictionary = folk.get(k, {})
		if f.get("tile") is Vector2i:
			want[{"roost": "Pip's cage", "pip": "Pip's spot at the base", "stone": "the waystone"}[k]] = f["tile"]
	if map.sites.has("scrapyard") and map.sites["scrapyard"].get("gate") is Vector2i:
		want["the Scrapyard gate"] = map.sites["scrapyard"]["gate"] + Vector2i(0, 1)
	for f in finds:
		if f.get("tile") is Vector2i:
			want["find: " + str(f.get("name", f.get("id", "?")))] = f["tile"]
	for name in want:
		var n := _walk(nav, home, want[name])
		w["places"][name] = n
		if n < 0:
			w["unreached"].append(name)
	# Chests (a hidden room's is behind its fake wall, the Scrapyard's behind its rooms' gates: not walked to here).
	var ch := 0
	var ch_ok := 0
	var ch_far := 0
	for c in chests:
		if not (c.get("tile") is Vector2i) or str(c.get("kind", "")) == "hidden" or c.has("room"):
			continue
		ch += 1
		var n := _walk(nav, home, c["tile"])
		if n >= 0:
			ch_ok += 1
			ch_far = maxi(ch_far, n)
		else:
			w["unreached"].append("a chest at %s (%s)" % [c["tile"], c.get("kind", "")])
	w["chests"] = [ch_ok, ch]
	w["chest_far"] = ch_far
	# Ore: the nearest tin and copper faces, walking.
	w["tin_walk"] = _nearest_face(map, nav, home, LandMap.TIN, 60)
	w["copper_walk"] = _nearest_face(map, nav, home, LandMap.COPPER, 260)
	# The enemies: the nearest hostile group's home.
	var near_foe := INF
	var near_what := ""
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	for gr in groups:
		if str(gr["what"]) in ["creatures", "wildlife"] or gr.has("room"):
			continue
		var d: float = (gr["home"] as Vector2).distance_to(cave)
		if d < near_foe:
			near_foe = d
			near_what = str(gr["what"])
	w["nearest_foes"] = near_foe
	w["nearest_what"] = near_what
	w["groups"] = groups.size()
	w["stations"] = stations.size()
	w["crown"] = bool(crown.get("ok", false))
	var pines := 0
	for t in map.things:
		var tn := str(t["n"])
		if ((tn.begins_with("pine_") and tn != "pine_stump") or tn.begins_with("rowan_")) and Vector2(float(t["x"]) / 16.0, float(t["y"]) / 16.0).distance_to(map.spawn) < WOOD_NEAR:
			pines += 1
	w["pines_near"] = pines
	worlds.append(w)
	# What the bot says of it.
	b._note("made in %.1f s; %d groups, %d chests (%d walked to), %d stations; tin %s, copper %s steps away; nearest %s %.0f tiles out; %d trees to fell within 30 tiles" % [
		made_s, groups.size(), ch, ch_ok, stations.size(), _steps(w["tin_walk"]), _steps(w["copper_walk"]), near_what, near_foe, pines])
	for u in w["unreached"]:
		b._fail("GAME BUG: world %d: %s cannot be walked to from the cave mouth" % [seed_value, u])
	if w["tin_walk"] < 0 or w["tin_walk"] > TIN_NEAR:
		b._fail("world %d: the nearest tin is %s steps away (more than %d)" % [seed_value, _steps(w["tin_walk"]), TIN_NEAR])
	if w["copper_walk"] < 0:
		b._fail("GAME BUG: world %d: no copper can be walked to from the cave" % seed_value)
	if near_foe < SAFE_TILES:
		b._fail("GAME BUG: world %d: %s live %.0f tiles from the cave, inside the safe hills (%.0f)" % [seed_value, near_what, near_foe, SAFE_TILES])
	if stations.size() < 3:
		b._fail("world %d: only %d of the 3 stations found room by the cave mouth" % [seed_value, stations.size()])
	if not w["crown"]:
		b._fail("GAME BUG: world %d: Rattlecrown's Scrapyard did not fit" % seed_value)
	if pines < 3:
		b._fail("world %d: only %d trees to fell (pines, rowans) within %.0f tiles of the cave, for wood" % [seed_value, pines, WOOD_NEAR])


func _steps(n) -> String:
	return "none" if int(n) < 0 else str(n)


## Steps of walking from `home` to beside `tile` (-1: no way).
func _walk(nav, home: Vector2, tile: Vector2i) -> int:
	var t: Vector2i = nav.nearest_free(tile, 3)
	if t.x < 0:
		return -1
	return nav.steps(home, Nav.middle_of(t))


## The fewest steps to stand beside a face of this ore, looking out to `most` tiles (-1: none).
func _nearest_face(map: LandMap, nav, home: Vector2, kind: int, most: int) -> int:
	var c := Nav.tile_of(home)
	var cands: Array = []
	for r in range(1, most):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if map.kind(t.x, t.y) != kind:
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					if nav.is_free(t + d):
						cands.append(t + d)
						break
		if cands.size() >= 8:
			break
	var best := -1
	for s in cands:
		var n: int = nav.steps(home, Nav.middle_of(s))
		if n >= 0 and (best < 0 or n < best):
			best = n
	return best


func report() -> Dictionary:
	return {"worlds": worlds}
