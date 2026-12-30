extends SceneTree
## The Greystone Highlands map (version 35 on): the generator's rules, the painter,
## the ore veins (version 38) and walking about on it. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands.gd [-- seeds=30]
##
## With shots=/some/folder/ (needs a window, so leave out --headless) it also saves
## 640x360 screenshots of one world: the base, an ordinary screen, an open place, a
## dug tunnel, the two named places, tin and copper in a rock face. "seed=123456"
## picks the world.

const PlayerInput := preload("res://scripts/player_input.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const Veins := preload("res://scripts/highlands/veins.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Title := preload("res://scripts/ui/title.gd")
const Cuts := preload("res://tests/cut_finder.gd")
const TILE := 32.0

var fails := 0
var checks := 0
var n_seeds := 30
var shot_dir := ""
var shot_seed := 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			n_seeds = int(a.substr(6))
		elif a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Every ore cluster and every pixel of its seams, as one line of text.
func _seams(m: LandMap) -> String:
	var out := ""
	for v in m.veins:
		var sum := 0
		for p: Vector2i in v["px"]:
			sum += (p.x * 31 + p.y) * int(v["px"][p])
		out += "%d:%d:%d:%d;" % [int(v["kind"]), (v["cells"] as Array).size(), (v["px"] as Dictionary).size(), sum]
	return out


func _same(a: LandMap, b: LandMap) -> bool:
	return _seams(a) == _seams(b) and a.kinds == b.kinds and a.tones == b.tones and str(a.things) == str(b.things) and str(a.decals) == str(b.decals) and str(a.lamps) == str(b.lamps) and str(a.plants) == str(b.plants) and a.spawn == b.spawn


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	if shot_dir != "":
		await _shots()
		quit()
		return
	_rules()
	_split_worlds()
	_groves()
	# (Version 128: these are the old look's own checks; the snow still paints in it. The new look's are _painted_look.)
	Painted.ON = false
	_painting()
	_foliage()
	_veins()
	Painted.ON = true
	_painted_look()
	_rock_tops()
	_face_sides()
	_lamp_light()
	_buried_ore()
	_light()
	await _walking()
	await _light_in_game()
	await _from_the_cave()
	_title()
	print("%s  the Highlands: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Ore you have to dig to (version 133) --------------------------------------------

## Darren, 18 December: "we should have ore deep in the rock also so only visible if u dig in like terraria and also
## gives delver tree perk purpose". Ore with no open ground beside it is painted as rock until it is dug to.
func _buried_ore() -> void:
	var m := WorldGen.make(77)
	var shown := 0
	var hidden: Array = []
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			var k := m.kind(x, y)
			if k == LandMap.TIN or k == LandMap.COPPER:
				if m.ore_shows(x, y):
					shown += 1
				else:
					hidden.append(Vector2i(x, y))
	_check(hidden.size() > 300 and shown > 300, "the land has ore you can see (%d tiles) and ore buried deep in the rock (%d tiles)" % [shown, hidden.size()])
	# A cluster with nothing open near it: a whole chunk's picture with and without hiding.
	var deep := Vector2i(-1, -1)
	for t: Vector2i in hidden:
		var alone := true
		for j in range(-3, 4):
			for i in range(-3, 4):
				if not LandMap.rocky(m.kind(t.x + i, t.y + j)):
					alone = false
		if alone:
			deep = t
			break
	_check(deep.x >= 0, "some of it lies three tiles or more inside the rock")
	if deep.x < 0:
		return
	var c := Vector2i(deep.x / LandMap.CHUNK, deep.y / LandMap.CHUNK)
	var f: LandMap = m.frozen()
	f.hide_buried(c.x, c.y)
	_check(f.kind(deep.x, deep.y) == LandMap.ROCK and m.kind(deep.x, deep.y) != LandMap.ROCK, "a painter's copy has it as plain rock; the land itself still has the ore (for mining and Ore Sense)")
	var seen_kept := true
	for y in range(c.y * LandMap.CHUNK, (c.y + 1) * LandMap.CHUNK):
		for x in range(c.x * LandMap.CHUNK, (c.x + 1) * LandMap.CHUNK):
			if m.ore_shows(x, y) and f.kind(x, y) != m.kind(x, y):
				seen_kept = false
	_check(seen_kept, "ore with open ground beside it is painted as ore")
	# Ore just behind a face (two tiles from open ground) showed on the rock's top before: now it is rock there too.
	# (Deeper than that the rock's top was always black, so those never showed.)
	var near := Vector2i(-1, -1)
	for t: Vector2i in hidden:
		if not LandMap.rocky(m.kind(t.x, t.y + 2)) and m.veil_at(t.x, t.y) < 0:
			near = t
			break
	_check(near.x >= 0, "some buried ore lies just behind a face")
	if near.x >= 0:
		var nc := Vector2i(near.x / LandMap.CHUNK, near.y / LandMap.CHUNK)
		var nf: LandMap = m.frozen()
		nf.hide_buried(nc.x, nc.y)
		var plain: Image = Painter.paint(m.frozen(), nc.x, nc.y)
		var hid: Image = Painter.paint(nf, nc.x, nc.y)
		var differ := 0
		for y in range(0, plain.get_height(), 2):
			for x in range(0, plain.get_width(), 2):
				if plain.get_pixel(x, y) != hid.get_pixel(x, y):
					differ += 1
		_check(differ > 0, "so it is not painted on the rock's top (%d pixels differ)" % differ)
	# Stand near it: it shows from then on (Darren: "see it if ur standing next to it like terraria"), and the
	# world save keeps it.
	var far := m.see_ore(Vector2(deep) + Vector2(0.5, 0.5) + Vector2(Tools.SEE_ORE + 2.0, 0), Tools.SEE_ORE)
	_check(not far.has(deep) and not m.seen_ore.has(deep.y * LandMap.SIZE + deep.x), "a few tiles off it stays hidden")
	var near_seen := m.see_ore(Vector2(deep) + Vector2(0.5, 0.5) + Vector2(1.5, 0), Tools.SEE_ORE)
	var s1: LandMap = m.frozen()
	s1.hide_buried(c.x, c.y)
	_check(near_seen.has(deep) and s1.kind(deep.x, deep.y) == m.kind(deep.x, deep.y), "standing within %.1f tiles of it, it shows (%d tiles seen)" % [Tools.SEE_ORE, near_seen.size()])
	_check(not m.see_ore(Vector2(deep) + Vector2(0.5, 0.5), Tools.SEE_ORE).has(deep), "and it is seen once, not again")
	var back: LandMap = WorldGen.make(77)
	back.apply_changes(m.changes())
	_check(back.seen_ore == m.seen_ore, "the world save keeps what was seen")
	# Dig up to it: it shows.
	var next := deep + Vector2i(0, 1)
	m.dig(next.x, next.y)
	var g: LandMap = m.frozen()
	g.hide_buried(c.x, c.y)
	_check(m.ore_shows(deep.x, deep.y) and g.kind(deep.x, deep.y) == m.kind(deep.x, deep.y), "dug up to, it shows")
	# The Delver's Ore Sense finds it through the rock: it asks the land itself.
	var lv = Levels.new()
	var who := Node2D.new()
	root.add_child(who)
	who.global_position = (Vector2(deep) + Vector2(0.5, 0.5)) * TILE
	lv.map = m
	lv.players = [who]
	lv.perks = [["ore_sense"]]
	lv.level = 1
	lv._sense()
	var found := false
	for s in lv.sensed:
		if s[0] == deep:
			found = true
	_check(lv.has(0, "ore_sense") and found, "the Delver's Ore Sense shows buried ore through the rock")
	who.free()
	lv.free()


# --- The generator ------------------------------------------------------------------

## Version 109 (Darren, 2 December: "the whole of the hound den is connected"): two lands of a 48-world walk had the
## ground before the Scrapyard gate in two parts, as no way up to WorldGen.SECTION_WAY could join them. A longer way
## joins them now, marked "far"; a land with none is made as GEN 6 made it, so a world saved then keeps its digging.
func _split_worlds() -> void:
	for seed_value in [13, 25]:
		var m := WorldGen.make(seed_value, WorldGen.FIRST)       # (the lands it was about; the smaller form joins what is left over its own way)
		var far := 0
		for l in m.links:
			if l.get("far", false):
				far += 1
		_check(far >= 1 and not WorldGen.still_fits(m, 6) and not WorldGen.still_fits(m, 7) and WorldGen.still_fits(m, WorldGen.GEN), "seed %d: a longer way joins what was left over before the Scrapyard gate (%d), so a world saved before version 109 is laid out again" % [seed_value, far])
		_whole(m, "seed %d" % seed_value)
	var plain := WorldGen.make(77)
	# Version 130 (GEN 8): copper moved out to the middle ring, so every world saved before is laid out again.
	_check(WorldGen.still_fits(plain, WorldGen.GEN) and not WorldGen.still_fits(plain, 7) and not WorldGen.still_fits(plain, 6), "a world saved before version 130 (copper moved) is laid out again; one saved since keeps what was dug")


## Version 58. Darren, 25 November: "We need more trees also for wood because it seems a bit bare and they are a
## basic material". About twice the pines, in small groves, stood last with dice of their own: off the footpaths, the
## gaps and the ways through a place, clear of what stands there, and never in a named place.
func _groves() -> void:
	var was := WorldGen.GROVES
	_check(is_equal_approx(was, 2.5), "the lab's pine groves are at 2.5, about twice the pines there were (%s)" % str(was))
	var none := 0          # the inner ring's pines without the groves, and with them
	var with := 0
	var grove_pines := 0
	var in_company := 0
	var bad := {"spot": 0, "path": 0, "named": 0, "middle": 0, "way": 0, "crowd": 0, "moved": 0}
	for seed_value in [4242, 77, 1]:
		WorldGen.GROVES = 0.0
		var a := WorldGen.make(seed_value)
		WorldGen.GROVES = was
		var b := WorldGen.make(seed_value)
		# The groves move nothing else: the same rock, ore and ground, and every other thing where it was.
		if a.kinds != b.kinds or _seams(a) != _seams(b) or a.tones != b.tones or str(b.things.slice(0, a.things.size())) != str(a.things) or a.spawn != b.spawn:
			bad["moved"] += 1
		for pair in [[a, 0], [b, 1]]:
			for t in (pair[0] as LandMap).things:
				var n := str(t["n"])
				if n.begins_with("pine_") and Vector2(float(t["x"]) / 16.0 - LandMap.MID, float(t["y"]) / 16.0 - LandMap.MID).length() < WorldGen.RINGS[1]:
					if int(pair[1]) == 0:
						none += 1
					else:
						with += 1
		var joined := {}
		for link in b.links:
			for e in [[int(link["a"]), int(link["b"])], [int(link["b"]), int(link["a"])]]:
				if not joined.has(e[0]):
					joined[e[0]] = []
				joined[e[0]].append(b.pockets[e[1]]["at"])
		var added: Array = b.things.slice(a.things.size())
		for t in added:
			grove_pines += 1
			var foot := Vector2(float(t["x"]), float(t["y"])) / 16.0
			var tile := Vector2i(floori(foot.x), floori(foot.y))
			var here := Vector2(tile) + Vector2(0.5, 0.5)
			var gn := str(t["n"])
			if not (gn.begins_with("pine_") or gn.begins_with("rowan_") or gn.begins_with("juniper_")) or gn == "pine_stump":
				bad["spot"] += 1     # (a grove is pines, and since version 65 a rowan and junipers under them)
			var open := true
			for j in range(-1, 2):
				for i in range(-1, 2):
					var k := b.kind(tile.x + i, tile.y + j)
					if k != LandMap.GRASS and k != LandMap.SCRUB and k != LandMap.HEATH:
						open = false
			if not open:
				bad["spot"] += 1
			for j in range(-3, 2):
				for i in range(-1, 2):
					var k := b.kind(tile.x + i, tile.y + j)
					if k == LandMap.PATH or k == LandMap.YARD or k == LandMap.FLOOR or k == LandMap.WATER:
						open = false
			if not open:
				bad["path"] += 1
			# Its place: the one whose middle is nearest.
			var best := -1
			var best_d := INF
			for idx in b.pockets.size():
				var d := here.distance_to(b.pockets[idx]["at"])
				if d < best_d:
					best = idx
					best_d = d
			var p: Dictionary = b.pockets[best]
			if str(p["site"]) != "" or bool(p["gate"]):
				bad["named"] += 1
			if best_d < 2.0:
				bad["middle"] += 1
			for o: Vector2 in joined.get(best, []):
				if Geometry2D.get_closest_point_to_segment(here, p["at"], o).distance_to(here) < WorldGen.GROVE_WAY - 0.01:
					bad["way"] += 1
			for o in a.things:
				if here.distance_to(Vector2(float(o["x"]), float(o["y"])) / 16.0) < WorldGen.GROVE_ROOM - 0.01:
					bad["crowd"] += 1
			for o in added:
				if o != t and Vector2(o["x"], o["y"]).distance_to(Vector2(t["x"], t["y"])) / 16.0 <= WorldGen.GROVE_REACH + 1.5:
					in_company += 1
					break
	_check(bad["moved"] == 0, "the groves move nothing else on the land: rock, ore, ground and every other thing stay where they were")
	_check(float(with) >= float(none) * 1.7, "the inner ring has about twice the pines (%d, without the groves %d)" % [with, none])
	_check(grove_pines > 0 and in_company == grove_pines, "the new pines stand in groves, not one by one (%d of %d have another close by)" % [in_company, grove_pines])
	_check(bad["spot"] == 0, "every grove pine stands on grass with grass all round it (%d do not)" % bad["spot"])
	_check(bad["path"] == 0, "none stands on or right over a footpath, a track, a dug floor or water (%d do)" % bad["path"])
	_check(bad["named"] == 0, "none stands in a named place or in the ground before a pass (%d do)" % bad["named"])
	_check(bad["middle"] == 0, "none stands in the middle of its place, where a chest or a camp goes (%d do)" % bad["middle"])
	_check(bad["way"] == 0, "none stands in the way from its place's middle to a place it is joined to (%d do)" % bad["way"])
	_check(bad["crowd"] == 0, "none crowds what already stood there (%d do)" % bad["crowd"])
	WorldGen.GROVES = was

func _rules() -> void:
	var a := WorldGen.make(4242)
	var b := WorldGen.make(4242)
	var c := WorldGen.make(4243)
	_check(_same(a, b), "the same seed makes the same map")
	_check(not _same(a, c), "another seed makes another map")
	# The size Darren chose on 22 November: about 350 tiles from the cave to the edge, in rings.
	_check(WorldGen.RINGS == [24.0, 106.0, 204.0, 298.0], "the rings end 24, 106, 204 and 298 tiles from the cave (version 72: a little smaller; 125, 240 and 350 before)")
	_check(LandMap.MID >= int(WorldGen.RINGS[3]) + 16 and LandMap.SIZE - LandMap.MID >= int(WorldGen.RINGS[3]) + 16, "the map has room for the whole Highlands, 298 tiles out and its edge")
	var first := WorldGen.make(4242, WorldGen.FIRST)
	_check(WorldGen.REACH >= int(WorldGen.RINGS[3]) + 12 and first.region.size == Vector2i(WorldGen.REACH * 2, WorldGen.REACH * 2) and Array(first.rings) == WorldGen.RINGS, "a world begun before the small land lays out the base and all three rings (version 49)")
	# The small land (Darren, 26 December: "the highlands is too big it has to much boring empty space in the outer ring").
	_check(WorldGen.NEWEST == WorldGen.LATER and WorldGen.FORMS[WorldGen.LATER] == WorldGen.FORMS[WorldGen.SMALL] and a.form == WorldGen.LATER and Array(a.rings) == WorldGen.FORMS[WorldGen.SMALL]["ends"] and is_equal_approx(float(a.rings[3]), 218.0), "a new world has the small land, its edge 218 tiles from the cave")
	var slowest := 0
	var total_tries := 0
	var places := 0
	var lively := 0
	var far_places := 0
	var far_lively := 0
	var scree_worlds := 0
	for s in n_seeds + 1:
		# (The last one is laid out as a world begun before the small land: version 168.)
		var small := s < n_seeds
		var seed_value := 1000 + s * 7919
		var t0 := Time.get_ticks_msec()
		var m := WorldGen.make(seed_value, WorldGen.SMALL if small else WorldGen.FIRST)
		var rings: Array = m.rings
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		var who := "seed %d%s" % [seed_value, "" if small else " (the first land)"]
		_check(m.tries >= 1, "%s: a layout passed the generator's own checks" % who)
		total_tries += maxi(m.tries, 1)
		# The cave mouth and the ground in front of it.
		_check(m.is_rock(m.mouth.x, m.mouth.y) and m.is_rock(m.mouth.x, m.mouth.y - 1) and m.is_rock(m.mouth.x - 1, m.mouth.y) and m.is_rock(m.mouth.x + 1, m.mouth.y), "%s: the cave mouth is set in rock" % who)
		_check(m.walkable(m.mouth.x, m.mouth.y + 1) and m.walkable(floori(m.spawn.x), floori(m.spawn.y)), "%s: the ground outside the cave mouth is open" % who)
		# The base: a clearing that fits on one screen, two to four gaps through its hills.
		_check(m.base_r.x >= 10.0 and m.base_r.x <= 14.0 and m.base_r.x * 2.0 <= 40.0 and m.base_r.y * 2.0 <= 22.0, "%s: the clearing is 10 to 14 tiles out and fits on one screen" % who)
		var gates := 0
		var sealed := 0
		for p in m.pockets:
			if bool(p["gate"]):
				gates += 1
			if bool(p["sealed"]):
				sealed += 1
		_check(gates >= 2 and gates <= 4, "%s: two to four gaps lead out of the base (%d)" % [who, gates])
		# Everything that is not sealed can be walked to; what is sealed cannot. Things that stop you count as walls here.
		var blocked := m.kinds.duplicate()
		for t in m.things:
			if Painter.things.get(str(t["n"]), {}).has("solid"):
				blocked[(int(t["y"]) / 16) * LandMap.SIZE + int(t["x"]) / 16] = LandMap.ROCK
		var keep := m.kinds
		m.kinds = blocked
		var seen := m.reach(Vector2i(floori(m.spawn.x), floori(m.spawn.y)))
		m.kinds = keep
		var lost := 0
		var leaked := 0
		for p in m.pockets:
			var at := Vector2i(floori(p["at"].x), floori(p["at"].y))
			var got := false
			for j in range(-2, 3):
				for i in range(-2, 3):
					if m.reached(seen, at.x + i, at.y + j):
						got = true
			if bool(p["sealed"]) and got and not p.has("veil"):
				leaked += 1        # (a hidden room's own tunnel comes right up to it, but it is under its veil: version 72)
			elif not bool(p["sealed"]) and not got:
				lost += 1
		_check(lost == 0, "%s: every open place that is not sealed can be walked to (%d cannot)" % [who, lost])
		_check(leaked == 0, "%s: no sealed place can be walked into (%d can)" % [who, leaked])
		# Version 72: every sealed place but the Fault's cavern is veiled, rock until it is dug into, and so is all of
		# its ground; some are hidden rooms, with a tunnel that can be walked to right up to the wall.
		var unveiled := 0
		var open_under := 0
		var no_way := 0
		var hidden_n := 0
		for p in m.pockets:
			if bool(p["sealed"]) and not p.has("cavern") and not p.has("veil"):
				unveiled += 1
			if bool(p.get("hidden", false)):
				hidden_n += 1
				var w: Vector2i = p["wall"]
				var by := false
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
					if m.reached(seen, w.x + d.x, w.y + d.y) and m.kind(w.x + d.x, w.y + d.y) == LandMap.FLOOR:
						by = true
				if not by or m.veil_at(w.x, w.y) != int(p["veil"]):
					no_way += 1
		for v in m.veils.size():
			for i in (m.veils[v]["tiles"] as PackedInt32Array):
				if m.kinds[i] != LandMap.ROCK or m.veil_at(i % LandMap.SIZE, i / LandMap.SIZE) != v:
					open_under += 1
		_check(unveiled == 0 and open_under == 0 and m.opened.is_empty(), "%s: every place sealed in the rock but the Fault's cavern is under a veil, rock all through (%d veils)" % [who, m.veils.size()])
		_check(no_way == 0 and hidden_n >= 4, "%s: %d hidden rooms, each with a dug tunnel that can be walked to right up to its wall" % [who, hidden_n])
		_check(m.pockets.size() >= 60 and sealed >= 1 and sealed <= m.pockets.size() / 6, "%s: %d open places, %d of them sealed" % [who, m.pockets.size(), sealed])
		# Mostly rock: about two thirds, with the open land in small places.
		var share := m.open_share(28.0, WorldGen.RING_INNER - 4.0)
		_check(share >= 0.20 and share <= 0.42, "%s: open land is %d%% of the inner ring" % [who, int(share * 100.0)])
		# The land is the size Darren chose on 22 November (the Game Bible's "Highlands size": the inner ring ends about
		# 125 tiles from the cave, the outer about 350), made a little smaller on 28 November (version 72: about 106 and
		# 298), and it is used right out to there. The inner ring's own places
		# stop at its edge.
		var furthest := 0.0
		for y in range(m.region.position.y, m.region.end.y):
			for x in range(m.region.position.x, m.region.end.x):
				if not m.is_rock(x, y):
					furthest = maxf(furthest, Vector2(x - LandMap.MID, y - LandMap.MID).length())
		var inner_far := 0.0
		for p in m.pockets:
			if int(p.get("ring", 1)) == 1:
				inner_far = maxf(inner_far, (p["at"] as Vector2).distance_to(Vector2(LandMap.MID, LandMap.MID)) + float(p.get("reach", p["rx"])))
		_check(furthest >= rings[3] - 18.0 and furthest <= (rings[3] + WorldGen.RIM if small else float(WorldGen.REACH)) and inner_far <= rings[1] + 8.0, "%s: open land reaches about %d tiles from the cave (%d), the inner ring's places about 106 (%d)" % [who, int(rings[3]), int(furthest), int(inner_far)])
		# Three rings, each its own: a belt of rock between two, a few passes through it, and the named places
		# where the Game Bible puts them, far apart.
		var cave := Vector2(LandMap.MID, LandMap.MID)
		var per := {1: 0, 2: 0, 3: 0}
		var wrong_ring := 0
		for p in m.pockets:
			var r := int(p.get("ring", 0))
			per[r] = int(per.get(r, 0)) + 1
			var d := (p["at"] as Vector2).distance_to(cave)
			if r >= 2 and str(p["site"]) == "" and (d < rings[r - 1] - (1.0 if small else 0.0) or d > rings[r] + 6.0):
				wrong_ring += 1
		_check(per[1] >= 50 and per[2] >= (80 if small else 120) and per[3] >= (60 if small else 180) and wrong_ring == 0, "%s: open places in each ring (%d, %d, %d), each inside its own ring" % [who, per[1], per[2], per[3]])
		var cross := {}
		for l in m.links:
			var ra := int(m.pockets[int(l["a"])].get("ring", 0))
			var rb := int(m.pockets[int(l["b"])].get("ring", 0))
			if ra != rb and not l.has("section"):      # (a way cut to join a section is not one of the belt's passes: version 94)
				var key := mini(ra, rb) * 10 + maxi(ra, rb)
				cross[key] = int(cross.get(key, 0)) + 1
		if small:
			# (One belt only, eight passes, and at times one more that joins what was left over: past it the land runs on to the edge.)
			_check(cross.get(12, 0) - int(WorldGen.FORMS[WorldGen.SMALL]["passes"][1]) in [0, 1] and not cross.has(13), "%s: %d passes lead from the inner ring outward, and from there the land is one (%s)" % [who, cross.get(12, 0), str(cross)])
		else:
			_check(cross.get(12, 0) == WorldGen.PASSES[1] and cross.get(23, 0) == WorldGen.PASSES[2] and cross.size() == 2, "%s: %d passes from the inner ring to the middle, %d from the middle to the outer, none farther (%s)" % [who, WorldGen.PASSES[1], WorldGen.PASSES[2], str(cross)])
		var where := {"watchpost": 1, "quarry": 1, "roost": 2, "den": 2, "cairns": 2, "gorge": 2, "fault": 3, "scrapyard": 3}
		var placed := 0
		for name in where:
			if m.sites.has(name) and m.sites[name].get("at") != null:
				var d := Vector2(m.sites[name]["at"]).distance_to(cave)
				var r: int = where[name]
				# (The ground before the Scrapyard's gate can lie a little farther out: its block of rooms, 98 tiles deep,
				# must be in the outer ring too, and when the compass turns the land, it can stand right across it.)
				if d >= rings[r - 1] - 2.0 and d <= rings[r] + (16.0 if name == "scrapyard" else 8.0):
					placed += 1
		var closest := INF
		var names: Array = where.keys()
		for i in names.size():
			for j in range(i + 1, names.size()):
				if m.sites.has(names[i]) and m.sites.has(names[j]):
					closest = minf(closest, Vector2(m.sites[names[i]]["at"]).distance_to(Vector2(m.sites[names[j]]["at"])))
		_check(placed == where.size() and closest >= 40.0, "%s: the Watchpost and the Quarry in the inner ring, the Roost, the Den, the cairns and the gorge in the middle, the Fault and the Scrapyard in the outer, each at least 40 tiles from the next (%d)" % [who, int(closest)])
		# No wall one tile thick: rock is in lumps you can dig into.
		var thin := 0
		for y in range(m.region.position.y + 3, m.region.end.y - 3):
			for x in range(m.region.position.x + 3, m.region.end.x - 3):
				if m.is_rock(x, y) and ((not m.is_rock(x, y - 1) and not m.is_rock(x, y + 1)) or (not m.is_rock(x - 1, y) and not m.is_rock(x + 1, y))):
					thin += 1
		_check(thin == 0, "%s: no rock is one tile thick (%d tiles are)" % [who, thin])
		# The named places: in their bands, never on one screen together, and reachable.
		var mouth := Vector2(m.mouth) + Vector2(0.5, 0.5)
		var q: Vector2 = m.sites["quarry"]["at"]
		var w: Vector2 = m.sites["watchpost"]["at"]
		# The research's bands (40 to 85 and 55 to 85 of a ring 90 out), stretched to the ring Darren chose (125 out),
		# and since version 72 to the smaller ring (106 out).
		_check(q.distance_to(mouth) >= 48.0 and q.distance_to(mouth) <= 100.0, "%s: the Old Quarry is 48 to 100 tiles out (%d)" % [who, int(q.distance_to(mouth))])
		_check(w.distance_to(mouth) >= 65.0 and w.distance_to(mouth) <= 100.0, "%s: the Watchpost is 65 to 100 tiles out (%d)" % [who, int(w.distance_to(mouth))])
		_check(q.distance_to(w) >= 40.0, "%s: the two places are at least 40 tiles apart (%d)" % [who, int(q.distance_to(w))])
		var west := (q - mouth).angle() - (m.turn + PI)
		_check(absf(angle_difference(0.0, west)) < 0.6, "%s: the Quarry is in the sector the seed turned 'west' to" % who)
		# Ore: clusters of tin and copper tiles, with seams drawn through each. In the hills round the base, at least
		# two of them in rock whose lit face you look at; never two clusters run together; some hidden for the pickaxe.
		# Since version 94 the base's hills hold tin only: copper starts at the Old Quarry (see _copper below).
		var tin := 0
		var copper := 0
		for y in range(int(m.base.position.y) - 12, int(m.base.end.y) + 12):
			for x in range(int(m.base.position.x) - 12, int(m.base.end.x) + 12):
				if m.kind(x, y) == LandMap.TIN:
					tin += 1
				elif m.kind(x, y) == LandMap.COPPER:
					copper += 1
		_check(tin >= 8 and copper == 0, "%s: tin in the base's hills and no copper (%d and %d tiles)" % [who, tin, copper])
		_copper(m, who)
		_whole(m, who)
		var too_big := 0
		var run_together := 0
		var base_face := 0
		var hidden := 0
		for v in m.veins:
			var own := {}
			var lo := Vector2i(1 << 20, 1 << 20)
			var hi := Vector2i(-1, -1)
			for t: Vector2i in v["cells"]:
				own[t] = true
				lo = lo.min(t)
				hi = hi.max(t)
			if hi.x - lo.x + 1 > 6 or hi.y - lo.y + 1 > 4:
				too_big += 1
			var face := false
			var in_sight := false
			var other := false
			for t: Vector2i in v["cells"]:
				if m.walkable(t.x, t.y + 1):
					face = true
				if m.walkable(t.x, t.y + 1) or m.walkable(t.x, t.y - 1) or m.walkable(t.x - 1, t.y) or m.walkable(t.x + 1, t.y):
					in_sight = true
				for j in range(-2, 3):
					for i in range(-2, 3):
						var k := m.kind(t.x + i, t.y + j)
						if (k == LandMap.TIN or k == LandMap.COPPER) and not own.has(t + Vector2i(i, j)):
							other = true
			if other:
				run_together += 1
			if not in_sight:
				hidden += 1
			if face and m.base.grow(6.0).has_point(Vector2(lo + hi) / 2.0):
				base_face += 1
		_check(m.veins.size() >= 45, "%s: %d clusters of ore" % [who, m.veins.size()])
		_check(too_big == 0, "%s: no ore cluster is more than 6 tiles wide or 4 tall (%d are)" % [who, too_big])
		_check(run_together == 0, "%s: every ore cluster keeps clear of the next (%d do not)" % [who, run_together])
		_check(base_face >= 2, "%s: ore shows in a rock face of the base's hills (%d clusters)" % [who, base_face])
		_check(hidden >= 16, "%s: some ore lies hidden in the rock for the pickaxe (%d clusters)" % [who, hidden])
		# Not cluttered: a handful of things to an open place, and the clearing nearly empty.
		var in_base := 0
		for t in m.things:
			var at := Vector2(float(t["x"]), float(t["y"])) / 16.0
			if Vector2((at.x - m.base_at.x) / m.base_r.x, (at.y - m.base_at.y) / m.base_r.y).length() < 1.1:
				in_base += 1
		_check(in_base <= 12, "%s: the clearing holds few things (%d)" % [who, in_base])
		_check(float(m.things.size()) / float(m.pockets.size()) <= 6.0, "%s: about %.1f things to an open place" % [who, float(m.things.size()) / float(m.pockets.size())])
		# Everything named is in the kit.
		for t in m.things + m.decals:
			if not Painter.things.has(str(t["n"])):
				_check(false, "%s: the kit has no '%s'" % [who, str(t["n"])])
				break
		# Heather and scrub: packed in a patch's middle (overlapping, but never two on one foot), single plants with
		# ground round them at its edge, each on its own patch (version 66, after the Overseer's review).
		var by_tile := {}
		var touching := 0
		var stacked := 0
		var astray := 0
		var packed_n := 0
		for pl in m.plants:
			var box: Rect2i = Painter.boxes[str(pl["n"])]
			var foot := Vector2i(int(pl["x"]), int(pl["y"]))
			var r := Rect2i(foot.x + box.position.x, foot.y + box.position.y, box.size.x, box.size.y)
			var key := Vector2i(foot.x >> 4, foot.y >> 4)
			var k := m.kind(key.x, key.y)
			if k != LandMap.HEATH and k != LandMap.SCRUB:
				astray += 1
			var same := 0
			for j in range(-1, 2):
				for i in range(-1, 2):
					if m.kind(key.x + i, key.y + j) == k:
						same += 1
			var packed := same >= WorldGen.PACKED_AT
			if packed:
				packed_n += 1
			for j in range(-2, 3):
				for i in range(-2, 3):
					for other: Array in by_tile.get(key + Vector2i(i, j), []):
						if packed and bool(other[2]):
							if absi(foot.x - other[1].x) < WorldGen.PACKED_GAP.x and absi(foot.y - other[1].y) < WorldGen.PACKED_GAP.y:
								stacked += 1
						elif r.intersects(other[0]):
							touching += 1
			if not by_tile.has(key):
				by_tile[key] = []
			by_tile[key].append([r, foot, packed])
		_check(touching == 0 and stacked == 0 and astray == 0 and packed_n > 0, "%s: %d heather and scrub plants, %d packed in a patch's middle with none on another's foot (%d are), none touching at the edges (%d do), all on their own patch (%d are not)" % [who, m.plants.size(), packed_n, stacked, touching, astray])
		# Scree lies against the rock, never out in the open.
		var scree := 0
		var loose := 0
		for y in range(m.region.position.y + 3, m.region.end.y - 3):
			for x in range(m.region.position.x + 3, m.region.end.x - 3):
				if m.kind(x, y) != LandMap.SCREE:
					continue
				scree += 1
				var by_rock := false
				for j in range(-2, 3):
					for i in range(-2, 3):
						if m.is_rock(x + i, y + j) or m.kind(x + i, y + j) == LandMap.FLOOR:       # (or a tunnel cut there since)
							by_rock = true
				if not by_rock:
					loose += 1
		# (one tile of one land in 28 lay three from it, where a corner of the Fault's rock was cut away after)
		_check(loose <= 1, "%s: scree lies at the foot of the rock (%d tiles, %d of them out in the open)" % [who, scree, loose])
		if scree > 0:
			scree_worlds += 1
		# The map is not ruled: no way cuts straight across another, and the open places differ in size.
		var crossing := 0
		for i in m.links.size():
			for j in range(i + 1, m.links.size()):
				var la: Dictionary = m.links[i]
				var lb: Dictionary = m.links[j]
				if la["a"] == lb["a"] or la["a"] == lb["b"] or la["b"] == lb["a"] or la["b"] == lb["b"]:
					continue
				if Geometry2D.segment_intersects_segment(m.pockets[int(la["a"])]["at"], m.pockets[int(la["b"])]["at"], m.pockets[int(lb["a"])]["at"], m.pockets[int(lb["b"])]["at"]) != null:
					crossing += 1
		_check(crossing == 0, "%s: no two ways cross (%d do)" % [who, crossing])
		var little := 0
		var big := {1: 0, 2: 0, 3: 0}
		var over_big := 0
		for p in m.pockets:
			if str(p["site"]) != "" or bool(p["gate"]):
				continue
			var r := int(p.get("ring", 1))
			if float(p["rx"]) >= 8.0 or (bool(p["glen"]) and float(p["rx"]) > 3.4):
				big[r] += 1
			elif not bool(p["glen"]) and float(p["rx"]) < 4.3:
				little += 1
		for r in [1, 2, 3]:
			# (the smaller form's outermost part has half as many again: fewer places there, and more in each)
			if int(big[r]) > int(WorldGen.RING[r]["big"]) + (int(WorldGen.RING[3]["big"]) / 2 if small and r == 3 else 0):
				over_big += 1
		_check(little >= 6 and over_big == 0 and int(big[1]) <= WorldGen.BIG_MOST, "%s: the open places differ in size (%d small; big ones in each ring %s, at most %d, %d and %d)" % [who, little, str(big.values()), WorldGen.RING[1]["big"], WorldGen.RING[2]["big"], WorldGen.RING[3]["big"]])
		# Life: how many places have an animal in them (counted over every world, below). The inner ring has the
		# most; farther out there are no cows and fewer hares (version 49).
		for p in m.pockets:
			if bool(p["gate"]) or str(p["site"]) != "":
				continue
			var ring := int(p.get("ring", 1))
			if ring == 1:
				places += 1
			else:
				far_places += 1
			for an in m.animals:
				if (Vector2(float(an["x"]), float(an["y"])) / 16.0).distance_to(p["at"]) < float(p.get("reach", p["rx"])) + 3.0:
					if ring == 1:
						lively += 1
					else:
						far_lively += 1
					break
	var life := float(lively) / float(maxi(places, 1))
	var far_life := float(far_lively) / float(maxi(far_places, 1))
	_check(life >= 0.20 and life <= 0.50, "an animal or two in about one open place in three in the inner ring (%d of %d, %d%%)" % [lively, places, int(life * 100.0)])
	_check(far_life >= 0.08 and far_life < life, "and fewer farther out, but some (%d of %d, %d%%)" % [far_lively, far_places, int(far_life * 100.0)])
	_check(scree_worlds >= n_seeds * 3 / 4, "most worlds have some scree (%d of %d)" % [scree_worlds, n_seeds])
	print("      %d worlds made, the slowest in %d ms, %.2f layouts tried a world" % [n_seeds, slowest, float(total_tries) / float(n_seeds)])


## Version 94, then version 130 (Darren, 17 December: "copper is too easy to acquire, move it farther from base";
## "Keep the Quarry, copper beyond it"): no copper nearer the cave than the middle ring, none at the Old Quarry, and
## there is copper out there.
func _copper(m: LandMap, who: String) -> void:
	var q: Vector2 = m.sites["quarry"]["at"]
	_check(is_equal_approx(m.copper_from, WorldGen.COPPER_FROM) and WorldGen.COPPER_FROM >= WorldGen.RINGS[1] - 0.5, "%s: copper starts at the middle ring, %d tiles from the cave" % [who, int(m.copper_from)])
	var nearest := INF
	var near_tin := INF
	var at_quarry := 0
	var copper := 0
	var qp: Dictionary = m.pockets[int(m.sites["quarry"]["pocket"])]
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			var k := m.kind(x, y)
			if k == LandMap.COPPER:
				copper += 1
				nearest = minf(nearest, Vector2(x - LandMap.MID, y - LandMap.MID).length())
				if absf(x + 0.5 - q.x) <= float(qp["rx"]) + 9.0 and absf(y + 0.5 - q.y) <= float(qp["ry"]) + 9.0:
					at_quarry += 1
			elif k == LandMap.TIN:
				near_tin = minf(near_tin, Vector2(x - LandMap.MID, y - LandMap.MID).length())
	_check(nearest >= m.copper_from, "%s: no copper lies nearer the cave than that (the nearest is %d tiles out)" % [who, int(nearest)])
	_check(near_tin < 24.0, "%s: tin lies right by the base (%d tiles out)" % [who, int(near_tin)])
	_check(at_quarry == 0 and int(m.sites["quarry"].get("copper", 0)) == 0, "%s: the Old Quarry has no copper (%d tiles round it)" % [who, at_quarry])
	_check(copper >= 200 and nearest < m.rings[2], "%s: but there is copper out in the middle ring (%d tiles; the nearest %d out)" % [who, copper, int(nearest)])


## Version 94. Darren, 1 December 2026: "the whole of areas have to be connected, like the hound den isnt all connected
## in this world i have to dig through to reach the other side". Two things, on the land as it is made, with the things
## that stop you counted as walls:
##   - Every open place is one piece of ground: from its middle you can walk to all of it without leaving it.
##   - Every section (the snow round the Hound Den, the goblin ground before the Scrapyard's gate: WorldGen.SECTIONS)
##     is one piece too: from the named place you can walk to every open place in the section that is not sealed in
##     the rock, without leaving the section (by more than a way's bend).
func _whole(m: LandMap, who: String) -> void:
	var S := LandMap.SIZE
	var blocked := m.kinds.duplicate()
	for t in m.things:
		if Painter.things.get(str(t["n"]), {}).has("solid"):
			blocked[(int(t["y"]) / 16) * S + int(t["x"]) / 16] = LandMap.ROCK
	# Each place: walk from its middle, inside its own box, and look at its own ground.
	var broken := 0
	var looked := 0
	var first := ""
	for idx in m.pockets.size():
		var p: Dictionary = m.pockets[idx]
		if bool(p["sealed"]):
			continue
		var at: Vector2 = p["at"]
		var reach := float(p.get("reach", p["rx"])) + 5.0
		var box := Rect2i(floori(at.x - reach), floori(at.y - reach), ceili(reach * 2.0) + 1, ceili(reach * 2.0) + 1)
		# Its own ground: the tiles of its shape, a little in from the edge (the edge is ragged).
		var own: Array = []
		if bool(p["glen"]) or p.has("arms"):
			var d: Vector2 = p["glen_dir"] if bool(p["glen"]) else p["arms"]["dir"]
			var bend := float(p["glen_bend"]) if bool(p["glen"]) else float(p["arms"]["bend"])
			var across := Vector2(-d.y, d.x).normalized()
			var steps := int(d.length() * 2.0)
			for s in range(-steps, steps + 1):
				var t := float(s) / float(steps)
				var q := at + d * t + across * (bend * (t * t - 0.35) + sin(float(s) * 0.21) * 1.0)
				own.append(Vector2i(floori(q.x), floori(q.y)))
		if not bool(p["glen"]):
			var rx := float(p["rx"]) * 0.8
			var ry := float(p["ry"]) * 0.8
			for y in range(floori(at.y - ry), ceili(at.y + ry) + 1):
				for x in range(floori(at.x - rx), ceili(at.x + rx) + 1):
					var dx := (x + 0.5 - at.x) / rx
					var dy := (y + 0.5 - at.y) / ry
					if dx * dx + dy * dy <= 1.0:
						own.append(Vector2i(x, y))
		var start := Vector2i(-1, -1)
		for t: Vector2i in own:
			if _free(blocked, t.x, t.y) and (start.x < 0 or Vector2(t).distance_to(at) < Vector2(start).distance_to(at)):
				start = t
		if start.x < 0:
			continue
		looked += 1
		var seen := _walk(blocked, start, func(x: int, y: int) -> bool: return box.has_point(Vector2i(x, y)))
		var lost := 0
		for t: Vector2i in own:
			if _free(blocked, t.x, t.y) and not seen.has(t.y * S + t.x):
				lost += 1
		if lost > 0:
			broken += 1
			if first == "":
				first = "%s at %s, %d tiles" % [str(p["site"]) if str(p["site"]) != "" else "a place", str(Vector2i(at)), lost]
	_check(broken == 0 and looked >= 60, "%s: every open place is one piece of ground (%d looked at, %d are not: %s)" % [who, looked, broken, first])
	# Each section.
	for row in WorldGen.SECTIONS:
		var name := str(row[0])
		var c: Vector2 = m.sites[name]["at"]
		var far := float(row[1]) + 14.0
		var from := Vector2i(floori(c.x), floori(c.y))
		for d in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(3, 3), Vector2i(-3, 3)]:
			if _free(blocked, from.x + d.x, from.y + d.y):
				from += d
				break
		var seen := _walk(blocked, from, func(x: int, y: int) -> bool: return Vector2(x + 0.5, y + 0.5).distance_to(c) <= far)
		var places := 0
		var cut := 0
		for p in m.pockets:
			if bool(p["sealed"]) or not WorldGen.in_section(m, name, p["at"]):
				continue
			places += 1
			var at := Vector2i(floori(p["at"].x), floori(p["at"].y))
			var got := false
			for j in range(-2, 3):
				for i in range(-2, 3):
					if seen.has((at.y + j) * S + at.x + i):
						got = true
			if not got:
				cut += 1
		_check(cut == 0 and places >= 1, "%s: the section round the %s is one piece: all %d of its open places can be walked to from it without leaving the section (%d cannot)" % [who, name, places, cut])


func _free(kinds: PackedByteArray, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= LandMap.SIZE or y >= LandMap.SIZE:
		return false
	var k := kinds[y * LandMap.SIZE + x]
	return k != LandMap.ROCK and k != LandMap.TIN and k != LandMap.COPPER and k != LandMap.WATER


## Every tile that can be walked to from `from` over tiles that `inside` allows: tile index -> true.
func _walk(kinds: PackedByteArray, from: Vector2i, inside: Callable) -> Dictionary:
	var S := LandMap.SIZE
	var seen := {}
	if not _free(kinds, from.x, from.y):
		return seen
	seen[from.y * S + from.x] = true
	var stack: Array = [from]
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := at + d
			var qi := q.y * S + q.x
			if seen.has(qi) or not _free(kinds, q.x, q.y) or not inside.call(q.x, q.y):
				continue
			seen[qi] = true
			stack.append(q)
	return seen


# --- The painter ----------------------------------------------------------------------

func _painting() -> void:
	Painter.load_kit()
	var m := WorldGen.make(77)
	var cx := LandMap.MID / LandMap.CHUNK
	var cy := (LandMap.MID + 2) / LandMap.CHUNK
	var t0 := Time.get_ticks_msec()
	var a := Painter.paint(m, cx, cy)
	var ms := Time.get_ticks_msec() - t0
	var b := Painter.paint(m, cx, cy)
	_check(a.get_size() == Vector2i(Painter.PX, Painter.PX) and Painter.PX == 640, "a chunk's picture is 640 pixels a side (40 to a tile since version 115)")
	_check(a.get_data() == b.get_data(), "painting a chunk twice gives the same picture")
	# Only the kit's colours: nothing blended, nothing soft. (Lamplight is the one thing that makes new colours; this chunk has none.)
	var kit_cols := {}
	for ramp in Painter.kit.get("palette", {}).values():
		for h in ramp:
			kit_cols[Color(str(h)).to_rgba32()] = true
	var colours := {}
	var off := 0
	for y in 256:
		for x in 256:
			var v := a.get_pixel(x, y).to_rgba32()
			colours[v] = true
			if not kit_cols.has(v):
				off += 1
	_check(off == 0 and colours.size() <= 96, "the picture uses only the kit's palette (%d colours, %d pixels off it)" % [colours.size(), off])
	# Deep rock is the dark top; the ground outside the cave is the yard or grass.
	var deep := Painter.paint(m, m.region.position.x / LandMap.CHUNK, m.region.position.y / LandMap.CHUNK)
	var dark := 0
	for y in range(0, 256, 8):
		for x in range(0, 256, 8):
			if deep.get_pixel(x, y).get_luminance() < 0.12:
				dark += 1
	_check(dark > 1000, "the heart of a hill is the dark rock top (%d of 1024 samples)" % dark)
	# Ore is never drawn as dots on the rock (Darren turned that down on 21 November): the kit holds no such sheets.
	_check(not Painter.sheets.has("ore_tin_nat") and not Painter.sheets.has("ore_copper_nat"), "no ore dots are drawn on the rock")
	# The ground answering what grows in it (concept v4, version 65): turf, texture, flower beds, plants and marks.
	LandGrow.off = true
	var plain := Painter.paint(m, cx, cy)
	LandGrow.off = false
	_check(LandGrow.ready and plain.get_data() != a.get_data(), "the ground pass (land_grow.gd) is ready and changes the picture")
	var mats := {}
	for y in range(0, 256, 2):
		for x in range(0, 256, 2):
			var cd: int = LandGrow.code_of.get(LandGrow.c32(a.get_pixel(x, y)), -1)
			if cd >= 0:
				mats[str(LandGrow.names[cd >> 4])] = true
	_check(mats.has("grass") and mats.has("earth"), "the base's chunk shows moor grass and the earth of its paths (%s)" % str(mats.keys()))
	print("      one chunk painted in %d ms" % ms)


# --- The painted look (version 128) --------------------------------------------------------

## The world in the painted PixelLab look (Darren, 15 December; the art thread's hand-off): the grass paintings, the
## painted rock faces and tops fading into black, ore in its own wall, the crisp objects stood on the land.
## The rock's top has no straight step in it (version 139; the Overseer, 22 December, of the deep tunnel lantern's
## picture: a level line "dead straight and at exactly the same height in the rock on BOTH sides of the tunnel ...
## where two pieces of rock painting meet without matching"). The approved grey top is four 256 px pieces that do not
## meet along its middle row and column, and the snowy top does not meet itself at its edges; laid edge to edge each
## drew that step every 512 px. The game paints `tools/new_art/join_tops.py`'s joined pictures: the approved ones are
## not changed, and every pixel of a joined one is the approved painting's, from its own place or half a picture away.
func _rock_tops() -> void:
	Painter.load_kit()
	var n := 512
	var names := ["the grey top", "the copper top", "the tin top", "the snowy top"]
	var datas: Array = [Painted.tops[0], Painted.tops[1], Painted.tops[2], Painted.top_snow]
	for i in 4:
		var found := Cuts.seam(datas[i], n)
		_check(found["row_share"] < Cuts.SEAM and found["column_share"] < Cuts.SEAM,
				"%s, laid edge to edge, has no straight step along a row or a column (most: row %d %d%%, column %d %d%%)"
				% [names[i], found["row"], roundi(found["row_share"] * 100.0), found["column"], roundi(found["column_share"] * 100.0)])
	# The approved paintings as they came have it (so this check would find it), and the joined ones are made of
	# nothing but their pixels: each from its own place or from half a picture away, and none moved further than
	# 64 px from a bad line (the grey top's are its middle row and column, the snowy top's its edges).
	for pair in [["top_grey", 256, 0], ["top_snow", 0, 3]]:
		var name: String = pair[0]
		var line: int = pair[1]
		var was: Image = Painted.Art.image(Painted.DIR + name + ".png")
		was.convert(Image.FORMAT_RGBA8)
		var a := was.get_data()
		var b: PackedByteArray = datas[pair[2]]
		var found := Cuts.seam(a, n)
		_check(found["row_share"] > Cuts.SEAM and found["column_share"] > Cuts.SEAM and found["row"] == line and found["column"] == line,
				"the approved %s.png itself does not meet along its row and column %d (row %d %d%%, column %d %d%%): the check finds it"
				% [name, line, found["row"], roundi(found["row_share"] * 100.0), found["column"], roundi(found["column_share"] * 100.0)])
		var not_its := 0
		var far := 0
		var moved := 0
		for y in n:
			for x in n:
				var o := (y * n + x) * 4
				if a[o] == b[o] and a[o + 1] == b[o + 1] and a[o + 2] == b[o + 2]:
					continue
				moved += 1
				var dx: int = mini(posmod(x - line, n), posmod(line - x, n))
				var dy: int = mini(posmod(y - line, n), posmod(line - y, n))
				if dx > 64 and dy > 64:
					far += 1
				var its := false
				for q: int in [(y * n + (x ^ 256)) * 4, ((y ^ 256) * n + x) * 4, ((y ^ 256) * n + (x ^ 256)) * 4]:
					if a[q] == b[o] and a[q + 1] == b[o + 1] and a[q + 2] == b[o + 2]:
						its = true
				if not its:
					not_its += 1
		_check(moved > 0 and not_its == 0 and far == 0 and FileAccess.file_exists(Painted.DIR + name + "_joined.png"),
				"the joined %s is the approved painting's own pixels: %d moved, each from half a picture away (%d not), none further than 64 px from a bad line (%d)"
				% [name, moved, not_its, far])
	# The place the Overseer saw it: both walls of the tunnel by the deep lantern (world 424242), along the row where
	# the grey top's pieces met. Of the pairs of lit rim pixels across that row, 51 of 73 changed; now 6 do.
	var m := WorldGen.make(424242, WorldGen.FIRST)       # (the first form's land: it is that very spot)
	m.index()
	var pairs := 0
	var steps := 0
	for cx: int in [6, 7]:
		var img: Image = Painted.paint(m, cx, 20, Painter.art, Painter.sheets, null)["img"]
		var d := img.get_data()
		for y in range(1, 640):
			if ((20 * 640 + y + 133) & 511) != 256:
				continue
			for x in 640:
				var o := (y * 640 + x) * 4
				var u := o - 640 * 4
				var da := Painted.rim_depth(d[o + 3])
				var db := Painted.rim_depth(d[u + 3])
				if da < 3 or da > Painted.BAND or db < 3 or db > Painted.BAND:
					continue
				pairs += 1
				if absi(d[o] - d[u]) + absi(d[o + 1] - d[u + 1]) + absi(d[o + 2] - d[u + 2]) > 36:
					steps += 1
	_check(pairs >= 30 and steps * 4 < pairs, "beside the deep tunnel lantern the rock's lit rim has no level step where the top's pieces met (%d of %d pairs of pixels across that row change; 51 of 73 before)" % [steps, pairs])


## The Overseer's second note on version 139 (version 140): where a wall face ends at its side against ROCK, not
## open ground, it ended in a dead straight upright edge with the top's bright rim running down it, square to the
## face's top: a pale box in the rock (seen by the tunnel of the tool films, world 424242).
func _face_sides() -> void:
	Painter.load_kit()
	# The rule: the top's outermost pixels are a step brighter beside open ground and over a face, not down a
	# face's side.
	var w: int = Painted.RW
	var i := 3 * w + 10
	var said: Array = []
	for near: Array in [[[], []], [[1], []], [[-2], []], [[1, w], []], [[2], [-w]], [[-1, 2 * w], []], [[1], [w + 1]]]:
		var O := PackedByteArray()
		O.resize(w * 7)
		var F := PackedByteArray()
		F.resize(w * 7)
		for o: int in near[0]:
			F[i + o] = 1
		for o: int in near[1]:
			O[i + o] = 1
		said.append(Painted._rim_lit(O, F, i))
	_check(said == [true, false, false, true, true, true, true],
			"a top's edge is lit a step brighter by open ground and over a face, but not where only a face's side is beside it (%s)" % str(said))
	# The place it was seen: the tunnel dug east along row 402. Of the rows of a wall face that end at a side against
	# rock, how many stand as tall there as 8 px further in (square to the top), how many 5 px or more lower (the
	# corner rounded off). Version 139's painter: 68 square, 24 rounded.
	var m := WorldGen.make(424242, WorldGen.FIRST)       # (the first form's land: it is that very spot)
	m.index()
	for tx in range(365, 369):
		m.dig(tx, 402)
	var d: PackedByteArray = (Painted.paint(m, 22, 25, Painter.art, Painter.sheets, null)["img"] as Image).get_data()
	var square := 0
	var rounded := 0
	for y in range(14, 640):
		var x := 9
		while x < 631:
			if Painted.face_up(d[(y * 640 + x) * 4 + 3]) <= 0:
				x += 1
				continue
			var s := x
			while x < 631 and Painted.face_up(d[(y * 640 + x) * 4 + 3]) > 0:
				x += 1
			if x - s < 20 or s == 9 or x == 631:
				continue
			for side in 2:
				if not Painted.is_top(d[(y * 640 + (s - 1 if side == 0 else x)) * 4 + 3]):
					continue          # (open ground at that side, not rock)
				# (since version 167 the side itself is uneven: the corner is at the outermost column the face reaches
				# in the rows from here up to its top)
				var out := -1 if side == 0 else 1
				var x0 := s if side == 0 else x - 1
				var x8 := x0 - out * 8
				var h8 := 0
				while h8 <= y and Painted.face_up(d[((y - h8) * 640 + x8) * 4 + 3]) > 0:
					h8 += 1
				var h0 := 0
				for up in mini(h8, y + 1):
					while x0 + out > 8 and x0 + out < 631 and Painted.face_up(d[((y - up) * 640 + x0 + out) * 4 + 3]) > 0:
						x0 += out
				for up in mini(h8, y + 1):
					if Painted.face_up(d[((y - up) * 640 + x0) * 4 + 3]) > 0:
						h0 = up + 1
				if h8 < 12 or h8 > y:
					continue
				if h0 >= h8 - 2:
					square += 1
				elif h0 <= h8 - 5:
					rounded += 1
	_check(rounded >= 40 and square * 4 < rounded,
			"by the film's tunnel a wall face that ends against rock rounds into the top, not square to it (%d rows square, %d rounded; 68 and 24 before)" % [square, rounded])


func _painted_look() -> void:
	Painter.load_kit()
	_check(Painted.ready, "the painted look's pictures are loaded (art/highlands/painted/)")
	var m := WorldGen.make(77)
	var cx := LandMap.MID / LandMap.CHUNK
	var cy := (LandMap.MID + 2) / LandMap.CHUNK
	var t0 := Time.get_ticks_msec()
	var a := Painter.paint(m, cx, cy)
	var ms := Time.get_ticks_msec() - t0
	_check(a.has_meta("painted") and a.get_size() == Vector2i(640, 640), "a chunk by the base is painted in the new look, 640 pixels a side")
	_check(a.get_data() == Painter.paint(m, cx, cy).get_data(), "painting it twice gives the same picture")
	# Open ground well away from rock is ground (not dark, not marked as the rock's top); rock far from any open
	# ground is the black, marked for the light's shader.
	var open_n := 0
	var open_bad := 0
	var deep_n := 0
	var deep_bad := 0
	for ty in LandMap.CHUNK:
		for tx in LandMap.CHUNK:
			var x := cx * LandMap.CHUNK + tx
			var y := cy * LandMap.CHUNK + ty
			var rocky := 0
			for j in range(-3, 4):
				for i in range(-3, 4):
					if LandMap.rocky(m.kind(x + i, y + j)):
						rocky += 1
			var c := a.get_pixel(tx * 40 + 20, ty * 40 + 20)
			var a8 := c.a8
			if rocky == 0 and m.kind(x, y) != LandMap.WATER:
				open_n += 1
				if a8 != 255 or c.get_luminance() < 0.2:
					open_bad += 1
			elif rocky == 49:
				deep_n += 1
				if a8 != Painted.TOP_A or c.get_luminance() > 0.05:
					deep_bad += 1
	_check(open_n > 10 and open_bad == 0, "open ground is painted ground (%d tiles, %d not)" % [open_n, open_bad])
	_check(deep_n > 3 and deep_bad == 0, "rock far from open ground is the black, marked as the rock's top (%d tiles, %d not)" % [deep_n, deep_bad])
	var heart := Painter.paint(m, m.region.position.x / LandMap.CHUNK, m.region.position.y / LandMap.CHUNK)
	var hc := heart.get_pixel(320, 320)
	_check(hc.a8 == Painted.TOP_A and hc.get_luminance() < 0.05, "the heart of a hill is all black")
	# The crisp objects stand for the pines, rowans, boulders and the stations (version 129: and the batch's stump,
	# bracken, gorse and juniper, reeds, cotton grass and the cave mouth; batch 3: the cairns and standing stones too).
	var crisp := 0
	for n in Painter.art:
		var sh := str((Painter.art[n] as Dictionary).get("sheet", ""))
		var nm := str(n)
		if nm.begins_with("pine_") or nm.begins_with("boulder_") or nm == "anvil" or nm.begins_with("juniper_") or nm.begins_with("rowan_") \
				or nm in ["cairn_0", "cairn_1", "stone_0", "stone_1"]:
			if sh == "painted_objects":
				crisp += 1
	_check(crisp >= 9 and Painter.sheets.has("painted_objects"), "pines, rowans, junipers, boulders, cairns, standing stones and the anvil are the crisp pictures (%d)" % crisp)
	# Batch 3: the cairns and standing stones are the new pieces, the lit smelter has its fire, the lit waystone its own
	# picture, and every standing tree, stump, boulder, cairn and stone has a snowy picture of the same size and foot.
	_check(Painter._piece_for("cairn_0") == "cairn_a" and Painter._piece_for("stone_1") == "stone_b" and Painter._piece_for("smelter_lit") == "smelter_lit"
			and Painted.pieces.has("waystone_lit"), "the cairns and standing stones are the new pieces; the smelter and the waystone have lit pictures")
	var snow_ok := true
	for pn in ["pine", "pine_b", "rowan", "stump", "cave_mouth", "gorse", "heather_a", "bracken_b"] + Painted.BOULDERS + Painted.STONES:
		var sp: Dictionary = Painted.pieces.get(pn + Painted.SNOWY, {})
		snow_ok = snow_ok and not sp.is_empty() and sp["rect"][2] == Painted.pieces[pn]["rect"][2] and sp["rect"][3] == Painted.pieces[pn]["rect"][3] \
				and sp["foot"] == Painted.pieces[pn]["foot"]
	_check(snow_ok and Painter.painted_snow.has("pine_0") and Painter.painted_snow.has("boulder_3") and Painter.painted_snow.has("cairn_1"),
			"every tree, stump, boulder, cairn, standing stone and bush has a snowy picture of its own size and foot")
	# Version 129's pieces: two pines, the rowan its own, and a felled pine leaves the stump (version 128 drew the pine).
	_check(Painter._piece_for("pine_0") == "pine" and Painter._piece_for("pine_1") == "pine_b" and Painter._piece_for("rowan_0") == "rowan",
			"the pines take turns between the two pine pictures, and a rowan is the rowan")
	_check(Painter._piece_for("pine_stump") == "stump" and Painted.pieces.has("stump"), "a felled pine leaves the stump, not the pine")
	_check(Painted.pieces.has("cave_mouth") and Painted.pieces.has("waystone"), "the cave mouth and the waystone are in the painted objects")
	# Version 138 (Darren 21 December: "First lantern is good"): the lantern post, at the tunnels' and the quarry's lamps.
	var lp: Dictionary = Painted.pieces.get("lantern", {})
	_check(Painter._piece_for("lantern") == "lantern" and not lp.is_empty() and int(lp["rect"][2]) == 23 and int(lp["rect"][3]) == 54
			and str((Painter.art.get("lantern", {}) as Dictionary).get("piece", "")) == "lantern", "a lantern is the approved lantern post, 23 by 54 (%s)" % str(lp.get("rect", [])))
	_check("lantern" in Painted.SET_IN and not ("lantern" in Painted.FEET_OF) and Painted.feet_at.has("lantern"), "it stands on dug floor: the floor's dust is heaped at its foot, no grass")
	# (That overlay is dust in both of its rows, and never taller than three pixels.)
	if Painted.feet != null and Painted.feet_at.has("lantern"):
		var fa: Array = Painted.feet_at["lantern"]
		var dust_ok := true
		var drawn := 0
		for row in 2:
			for y in Painted.FEET_H:
				for x in range(int(fa[0]), int(fa[0]) + int(fa[1]) * Painted.FEET_N):
					var c: Color = Painted.feet.get_pixel(x, row * Painted.FEET_H + y)
					if c.a > 0.0:
						drawn += 1
						var rgb := [c.r8, c.g8, c.b8]
						if not (rgb in Painted.DUST) or y < Painted.FEET_UP - 2 or y > Painted.FEET_UP:
							dust_ok = false
		_check(drawn > 20 and dust_ok, "the dust is the lit floor's three colours, one to three pixels up the foot (%d pixels)" % drawn)
	# Grown in, not stuck on (version 129, Darren 16 December: "every object needs to join the world not look like it's
	# stuck ontop"). Every crisp piece on the land is stood (a picture of its own) or a low plant painted into the
	# ground: never a shadow with nothing over it (version 129's first build drew bracken, junipers, reeds and cotton
	# grass as a shadow only).
	var orphans := 0
	for n in Painted.piece_of:
		if not (Painter.things.get(n, {}) as Dictionary).has("rect") and not Painted.painted_in.has(n):
			orphans += 1
	_check(orphans == 0 and Painted.painted_in.has("bracken_0") and Painted.painted_in.has("juniper_0"),
			"every crisp piece on the land is stood or painted into the ground; bracken and juniper are painted in (%d with neither)" % orphans)
	var low_t := {}
	var mw := WorldGen.make(77)
	for j in range(mw.region.position.y / LandMap.CHUNK, mw.region.end.y / LandMap.CHUNK):
		for i in range(mw.region.position.x / LandMap.CHUNK, mw.region.end.x / LandMap.CHUNK):
			if not low_t.is_empty():
				break
			for t in mw.things_in(i, j):
				if str(t["n"]).begins_with("bracken_") and not Snow.snowy_px(mw, Vector2(float(t["x"]), float(t["y"]))):
					low_t = t
					break
	var shown := 0
	var drawn := 0
	if not low_t.is_empty():
		var lx := roundi(float(low_t["x"]) * 2.5)
		var ly := roundi(float(low_t["y"]) * 2.5)
		var lim := Painter.paint(mw, lx / Painter.PX, ly / Painter.PX)
		var pn := str(Painted.piece_of[str(low_t["n"])])
		var pc: Dictionary = Painted.pieces[pn]
		var r: Array = pc["rect"]
		var flip := bool(low_t.get("f", false))
		var sx := int(pc["stands_x"])
		for yy in int(r[3]) - 6:           # (the lowest rows are under the grass over its foot)
			for xx in int(r[2]):
				var src := Painted.objects.get_pixel(int(r[0]) + xx, int(r[1]) + yy)
				if src.a < 0.5:
					continue
				var x := posmod(lx, Painter.PX) + (sx - xx if flip else xx - sx)
				var y := posmod(ly, Painter.PX) - int(pc["foot"][1]) + yy
				if x < 0 or x >= Painter.PX or y < 0 or y >= Painter.PX:
					continue
				drawn += 1
				var c := lim.get_pixel(x, y)
				if c.r8 == src.r8 and c.g8 == src.g8 and c.b8 == src.b8:
					shown += 1
	_check(drawn > 100 and shown * 10 >= drawn * 6, "a bracken is painted into the ground where it stands (%d of %d of its pixels)" % [shown, drawn])
	# A standing piece's grass over its foot (land_view.gd `_feet`): for pines, rowans, the stump and boulders, grass
	# and snow, each overlay with something drawn in it.
	var feet_ok := Painted.feet != null and Painter.sheets.has("painted_feet")
	for pn in ["pine", "pine_b", "rowan", "stump"] + Painted.BOULDERS:
		if not Painted.feet_at.has(pn):
			feet_ok = false
			continue
		var at: Array = Painted.feet_at[pn]
		for v in Painted.FEET_N:
			for row in 2:
				var used := Painted.feet.get_region(Rect2i(int(at[0]) + v * int(at[1]), row * Painted.FEET_H, int(at[1]), Painted.FEET_H)).get_used_rect()
				feet_ok = feet_ok and used.size.x > 20
	_check(feet_ok, "pines, the rowan, the stump and boulders have grass over their feet (and snow in the snow), four of each")
	# The boulders' three types (Darren 17 December: "Need another type of boulder or two") take the map's six kinds of
	# boulder in turn, and nothing paints the fern he did not like.
	var types := {}
	for b in 6:
		types[Painter._piece_for("boulder_%d" % b)] = true
	var fern := false
	for kind in Painted.DRIFTS:
		fern = fern or "fern" in Painted.DRIFTS[kind]
	_check(types.size() == 3 and types.has("boulder_b") and types.has("boulder_c"), "three types of boulder in the world (%s)" % [types.keys()])
	_check(not fern, "no fern in the drifts of small plants")
	# Ore: a copper or tin face shines (its pixels go to the light as Vector3i), and is painted in its own stone.
	var ore_chunk := Vector2i(-1, -1)
	for y in range(m.region.position.y, m.region.end.y):
		for x in range(m.region.position.x, m.region.end.x):
			var k := m.kind(x, y)
			if (k == LandMap.COPPER or k == LandMap.TIN) and not LandMap.rocky(m.kind(x, y + 1)):
				ore_chunk = Vector2i(x / LandMap.CHUNK, y / LandMap.CHUNK)
				break
		if ore_chunk.x >= 0:
			break
	var glow: Array = []
	if ore_chunk.x >= 0:
		Painter.paint(m, ore_chunk.x, ore_chunk.y, glow)
	_check(not glow.is_empty() and glow[0] is Vector3i, "an ore face shines in the light (%d pixels)" % glow.size())
	# Digging: the dug tile is painted as the dug floor.
	var floor0 := _floor_px(m, cx, cy)
	var dug := Vector2i(-1, -1)
	for ty in range(2, LandMap.CHUNK - 2):
		for tx in range(2, LandMap.CHUNK - 2):
			var x := cx * LandMap.CHUNK + tx
			var y := cy * LandMap.CHUNK + ty
			if dug.x < 0 and m.kind(x, y) == LandMap.ROCK and not LandMap.rocky(m.kind(x, y + 1)) and m.dig(x, y) >= 0:
				dug = Vector2i(x, y)
	var floor1 := _floor_px(m, cx, cy)
	_check(dug.x >= 0 and floor1 > floor0 + 400, "a dug tile is painted as dug floor (%d floor pixels, then %d)" % [floor0, floor1])
	# The heather you can gather is painted where it grows, and gone once picked.
	var heath := {}
	for pl in m.plants:
		var px := int(pl["x"]) * 5 / 2
		var py := int(pl["y"]) * 5 / 2
		if str(pl["n"]).begins_with("heath_") and px / Painter.PX == cx and py / Painter.PX == cy:
			heath = pl
			break
	if heath.is_empty():
		for pl in m.plants:
			if str(pl["n"]).begins_with("heath_"):
				heath = pl
				break
	var hx := int(heath["x"]) * 5 / 2 / Painter.PX
	var hy := int(heath["y"]) * 5 / 2 / Painter.PX
	var before := Painter.paint(m, hx, hy)
	m.pick(int(heath["x"]), int(heath["y"]), 1000.0)
	_check(before.get_data() != Painter.paint(m, hx, hy).get_data(), "a heather bush is painted where it grows and is gone once picked")
	# The snow (version 129): every chunk is painted, snow too; under snow open ground is the snow painting.
	var snowy := Vector2i(-1, -1)
	var edge := Vector2i(-1, -1)
	for j in range(m.region.position.y / LandMap.CHUNK, m.region.end.y / LandMap.CHUNK):
		for i in range(m.region.position.x / LandMap.CHUNK, m.region.end.x / LandMap.CHUNK):
			var sn := Snow.chunk(m, i, j)
			if snowy.x < 0 and sn == 2:
				snowy = Vector2i(i, j)
			if edge.x < 0 and sn == 1:
				edge = Vector2i(i, j)
	var sp := Painter.paint(m, snowy.x, snowy.y) if snowy.x >= 0 else Image.new()
	_check(snowy.x >= 0 and sp.has_meta("painted"), "a chunk under snow is painted in the new look")
	_check(edge.x >= 0 and Painter.paint(m, edge.x, edge.y).has_meta("painted"), "a chunk at the snow's edge is painted in the new look")
	var white := 0
	var open_s := 0
	if snowy.x >= 0:
		for ty in range(1, LandMap.CHUNK - 1):
			for tx in range(1, LandMap.CHUNK - 1):
				var x := snowy.x * LandMap.CHUNK + tx
				var y := snowy.y * LandMap.CHUNK + ty
				var near_rock := false
				for j in range(-2, 3):
					for i in range(-2, 3):
						near_rock = near_rock or LandMap.rocky(m.kind(x + i, y + j))
				if near_rock or m.kind(x, y) != LandMap.GRASS or Snow.depth(m, x + 0.5, y + 0.5) < 0.5:
					continue
				open_s += 1
				var c := sp.get_pixel(tx * 40 + 20, ty * 40 + 20)
				if c.get_luminance() > 0.6 and c.b >= c.r:
					white += 1
	_check(open_s == 0 or white * 10 >= open_s * 9, "open ground deep in the snow is the snow painting (%d of %d tiles)" % [white, open_s])
	# The snow test for a pixel outside the chunk (a neighbour's dressing reaching in) is the chunk's own, pixel for
	# pixel, so nothing painted from a neighbour's tile lands on snow at a chunk's edge (version 129's seam).
	var same := 0
	var tried := 0
	if edge.x >= 0:
		var sn: PackedByteArray = Painted.paint(m, edge.x, edge.y, Painter.art, Painter.sheets)["snow"]
		for k in 2000:
			var px := (k * 37) % 640
			var py := (k * 91 + k / 7) % 640
			tried += 1
			if (sn[py * 640 + px] == 1) == Painted.snow_px(m, edge.x * 640 + px, edge.y * 640 + py):
				same += 1
	_check(tried > 0 and same == tried, "the snow test outside a chunk is the chunk's own (%d of %d pixels)" % [same, tried])
	# Water (version 129): a pond's tiles are painted as water (floor mark 3: no dressing on it).
	var wet := Vector2i(-1, -1)
	for j in range(m.region.position.y / LandMap.CHUNK, m.region.end.y / LandMap.CHUNK):
		for i in range(m.region.position.x / LandMap.CHUNK, m.region.end.x / LandMap.CHUNK):
			if wet.x >= 0:
				break
			var n := 0
			for ty in LandMap.CHUNK:
				for tx in LandMap.CHUNK:
					if m.kind(i * LandMap.CHUNK + tx, j * LandMap.CHUNK + ty) == LandMap.WATER:
						n += 1
			if n >= 4:
				wet = Vector2i(i, j)
	var water_px := 0
	if wet.x >= 0:
		water_px = (Painted.paint(m, wet.x, wet.y, Painter.art, Painter.sheets)["floor"] as PackedByteArray).count(3)
	_check(wet.x < 0 or water_px > 1000, "a pond is painted as water (%d pixels)" % water_px)
	_check(ms < 4000, "one chunk painted in %d ms" % ms)


## NO LIGHT IS CUT OFF (version 138; Darren, 22 December 2026: "we don't want it to be cut off like the lantern was.
## We want to keep that for all lighting"; the Overseer: "Add a check that would catch a square cut"). The lantern
## posts' light is painted into the ground's picture. Here it is laid over an even grey in place of the painting, so
## only the light is left, at the first lantern posts of a world, and looked through for a STRAIGHT CUT (a jump along
## one row or column, as it had on the tiles' lines: tests/cut_finder.gd). The same lamps laid by the tiles alone, the
## old way, must show such cuts, or the search could not see one. (Every other kind of light goes through the
## shader: tests/light_cuts.gd, which needs a window.)
func _lamp_light() -> void:
	Painter.load_kit()
	var m := WorldGen.make(77)
	m.index()
	var PX := Painter.PX
	var seen := {}
	var places := 0
	var marks_bad := 0
	var rims := 0
	var faces := 0
	var cut_now := 0
	var cut_tiles := 0
	var lit_px := 0
	var worst := ""
	for l in m.lamps:
		var cx := floori(float(l["x"]) / 16.0 / LandMap.CHUNK)
		var cy := floori(float(l["y"]) / 16.0 / LandMap.CHUNK)
		if seen.has(Vector2i(cx, cy)):
			continue
		seen[Vector2i(cx, cy)] = true
		places += 1
		if places > 6:
			break
		var got: Dictionary = Painted.paint(m, cx, cy, Painter.art, Painter.sheets, null)
		var src: PackedByteArray = (got["img"] as Image).get_data()
		var fl: PackedByteArray = got["floor"]
		# What each pixel is, by the picture's alpha (painted_land.gd): the rock's top, a face, or ground.
		var kd := PackedByteArray()
		kd.resize(PX * PX)
		var grey := PackedByteArray()
		grey.resize(PX * PX * 4)
		grey.fill(60)
		for i in PX * PX:
			var a8 := src[i * 4 + 3]
			var up := Painted.face_up(a8)
			if not (a8 == 255 or a8 == Painted.TOP_A or Painted.rim_depth(a8) > 0 or (up >= 1 and up <= Painted.FACE_MOST)):
				marks_bad += 1
			rims += 1 if Painted.rim_depth(a8) > 0 else 0
			faces += 1 if up > 0 else 0
			kd[i] = 0 if Painted.is_top(a8) else (128 if up > 0 else 255)
			grey[i * 4 + 3] = a8
		for by_tiles in [false, true]:
			var lit := Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, grey.duplicate())
			Painter.light_painted(m, cx, cy, lit, fl, by_tiles)
			var ld := lit.get_data()
			var most := 61
			for i in PX * PX:
				most = maxi(most, ld[i * 4 + 1])
			var d := PackedByteArray()
			d.resize(PX * PX)
			for i in PX * PX:
				d[i] = clampi((int(ld[i * 4 + 1]) - 60) * 255 / (most - 60), 0, 255)
				if not by_tiles and ld[i * 4 + 1] > 60:
					lit_px += 1
			var found := Cuts.cuts(d, kd, PX, PX, true)
			if by_tiles:
				cut_tiles += found.size()
			else:
				cut_now += found.size()
				if not found.is_empty() and worst == "":
					worst = " chunk (%d, %d)%s" % [cx, cy, Cuts.words(found, 4)]
	_check(places >= 6, "the world has lantern posts in six places or more")
	_check(marks_bad == 0 and rims > 1000 and faces > 1000,
			"every pixel of a painted chunk is marked ground, a face by its height, the top's rim by its depth, or deep top (%d rim, %d face, %d not)" % [rims, faces, marks_bad])
	_check(lit_px > 20000 and cut_now == 0, "the lanterns' painted light has no straight cut (%d lit pixels, %d cuts%s)" % [lit_px, cut_now, worst])
	_check(cut_tiles > 6, "laid by the tiles alone, as before, the same light is cut in straight lines, so the check can see one (%d)" % cut_tiles)


func _floor_px(m: LandMap, cx: int, cy: int) -> int:
	var fl: PackedByteArray = Painted.paint(m, cx, cy, Painter.art, Painter.sheets)["floor"]
	return fl.count(2)


# --- Foliage (version 66) ----------------------------------------------------------------

## Drifts of the Art builder's foliage drawn into the ground (step 2 of concept v4): on the moor's open ground round the
## base, against the wall of old tunnels (never on dug floor), the same every time, none with the lab's 0.
func _foliage() -> void:
	var m := WorldGen.make(1)
	var b := Vector2i(m.base_at / float(LandMap.CHUNK))
	LandGrow.note = true
	LandGrow.noted.clear()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			Painter.paint(m, b.x + dx, b.y + dy)
	var moor: Array = LandGrow.noted.duplicate()
	var off := 0
	var kinds := {}
	for p in moor:
		kinds[str(p[2]).get_slice("_", 1)] = true
		if not LandGrow._turf_ground(m.kind(floori(float(p[0]) / LandGrow.T), floori(float(p[1]) / LandGrow.T))):
			off += 1
	_check(moor.size() >= 8 and kinds.size() >= 2, "foliage grows in drifts round the base (%d plants, kinds %s)" % [moor.size(), str(kinds.keys())])
	_check(off == 0, "every foliage plant stands on the moor's open ground, never on a path, water or rock (%d not)" % off)
	# The lab's 0: none.
	var fc := b if moor.is_empty() else Vector2i(int(moor[0][0]) / LandGrow.PX, int(moor[0][1]) / LandGrow.PX)
	LandGrow.FOLIAGE = 0.0
	LandGrow.noted.clear()
	var none := Painter.paint(m, fc.x, fc.y)
	var none_n := LandGrow.noted.size()
	LandGrow.FOLIAGE = 1.0
	_check(none_n == 0 and none.get_data() != Painter.paint(m, fc.x, fc.y).get_data(), "the lab's \"Drifts of foliage\" at 0 grows none")
	# Glowing fungi against the wall of old tunnels, never where somebody has dug.
	var dark: Array = []
	var dark_chunk := Vector2i(-99, -99)
	for l in m.links:
		if not bool(l["tunnel"]):
			continue
		var at: Vector2 = (m.pockets[int(l["a"])]["at"] + m.pockets[int(l["b"])]["at"]) * 0.5
		var ch := Vector2i(at / float(LandMap.CHUNK))
		LandGrow.noted.clear()
		Painter.paint(m, ch.x, ch.y)
		for p in LandGrow.noted:
			if str(p[2]).begins_with("fol_glow"):
				dark.append(p)
		if not dark.is_empty():
			dark_chunk = ch
			break
	var dark_off := 0
	for p in dark:
		if m.kind(floori(float(p[0]) / LandGrow.T), floori(float(p[1]) / LandGrow.T)) != LandMap.FLOOR:
			dark_off += 1
	_check(not dark.is_empty() and dark_off == 0, "glowing fungi grow on an old tunnel's floor (%d, %d not on floor)" % [dark.size(), dark_off])
	if dark_chunk.x > -99:
		var dug: Array = []
		for p in dark:
			var key := floori(float(p[1]) / LandGrow.T) * LandMap.SIZE + floori(float(p[0]) / LandGrow.T)
			if not m.dug.has(key):
				m.dug[key] = true
				dug.append(key)
		LandGrow.noted.clear()
		Painter.paint(m, dark_chunk.x, dark_chunk.y)
		var left := 0
		for p in LandGrow.noted:
			if m.dug.has(floori(float(p[1]) / LandGrow.T) * LandMap.SIZE + floori(float(p[0]) / LandGrow.T)):
				left += 1
		for key in dug:
			m.dug.erase(key)
		_check(left == 0, "nothing grows yet on floor that has been dug")
	LandGrow.note = false
	LandGrow.noted.clear()


# --- Ore veins ------------------------------------------------------------------------

## Ore is seams of metal through the rock (Darren, 21 and 22 November). The rules are the art thread's; these checks
## hold the game's copy of them to the art thread's own numbers, and then look at a painted world.
func _veins() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/highlands_vein_ref.json"))
	var bad := 0
	for r in ref["vmix"]:
		if Veins.vmix(int(r[0]), int(r[1]), int(r[2]), int(r[3])) != int(r[4]):
			bad += 1
	for r in ref["rng"]:
		var dice := Veins.Rng.new(int(r["key"]))
		for v in r["next"]:
			if dice.next() != int(v):
				bad += 1
		dice = Veins.Rng.new(int(r["key"]))
		for v in r["below_100"]:
			if dice.below(100) != int(v):
				bad += 1
		dice = Veins.Rng.new(int(r["key"]))
		for v in r["between_5_8"]:
			if dice.between(5, 8) != int(v):
				bad += 1
	_check(bad == 0, "the veins' hash and dice give the art thread's numbers (%d wrong)" % bad)
	bad = 0
	var pixels := 0
	for c in ref["clusters"]:
		var cells: Array = []
		for t in c["cells"]:
			cells.append(Vector2i(int(t[0]), int(t[1])))
		var out := Veins.paths(cells, Veins.TIN if c["kind"] == "tin" else Veins.COPPER, int(c["seed"]))
		var px: Dictionary = out["px"]
		var want := {}
		for p in c["pixels"]:
			want[Vector2i(int(p[0]), int(p[1]))] = int(p[2])
		pixels += want.size()
		for p in want:
			if int(px.get(p, 0)) != int(want[p]):
				bad += 1
		for p in px:
			if not want.has(p):
				bad += 1
		var pockets: Array = []
		for p in c["pockets"]:
			pockets.append(Vector2i(int(p[0]), int(p[1])))
		if pockets != out["pockets"]:
			bad += 1
		var again := Veins.paths(cells, Veins.TIN if c["kind"] == "tin" else Veins.COPPER, int(c["seed"]))
		if again["px"] != px:
			bad += 1
	_check(bad == 0 and pixels > 500, "every seam pixel of the art thread's four test clusters comes out the same (%d pixels, %d wrong)" % [pixels, bad])
	bad = 0
	var names := {"tin": Veins.M_METAL, "copper": Veins.M_METAL, "verd": Veins.M_VERD, "face": Veins.M_FACE, "cap": Veins.M_CAP}
	for s in ref["steps"]:
		var got := Veins.step(int(s[0]), Veins.TIN if s[1] == "tin" else Veins.COPPER, int(s[2]) != 0, int(s[3]), int(s[4]), int(s[5]))
		var want := -1 if s[6] == null else int(names[s[6]]) * 8 + int(s[7])
		if got != want:
			bad += 1
	_check(bad == 0 and (ref["steps"] as Array).size() > 200, "a seam pixel takes the colour the art thread gives it (%d cases, %d wrong)" % [(ref["steps"] as Array).size(), bad])
	# How far in from the edge of the rock's top: the quick way gives what the art thread's way of wearing the top away gives.
	var side := 96
	var top := PackedByteArray()
	top.resize(side * side)
	for y in side:
		for x in side:
			var open := Vector2(x - 14, y - 10).length() < 9.0 or Vector2(x - 84, y - 80).length() < 13.0 or (absi(x - 26 - (y - 62) / 3) < 2 and y > 62 and y < 86) or (x == 70 and y == 9)
			top[y * side + x] = 0 if open else 1
	var worn := top.duplicate()
	var deep := PackedByteArray()
	deep.resize(side * side)
	for round in 21:
		var next := worn.duplicate()
		for y in range(1, side - 1):
			for x in range(1, side - 1):
				var i := y * side + x
				if worn[i] == 0:
					continue
				var stays := worn[i - 1] == 1 and worn[i + 1] == 1 and worn[i - side] == 1 and worn[i + side] == 1
				if stays and round % 2 == 1:
					stays = worn[i - side - 1] == 1 and worn[i - side + 1] == 1 and worn[i + side - 1] == 1 and worn[i + side + 1] == 1
				if not stays:
					next[i] = 0
		worn = next
		for i in side * side:
			deep[i] += worn[i]
	bad = 0
	var measured := 0
	var deepest := 0
	for y in range(23, side - 23):
		for x in range(23, side - 23):
			if top[y * side + x] == 0:
				continue
			measured += 1
			deepest = maxi(deepest, deep[y * side + x])
			if Veins.depth(top, side, side, x, y) != deep[y * side + x]:
				bad += 1
			if Veins.depth(top, side, side, x, y, 12) != mini(deep[y * side + x], 12):
				bad += 1
	_check(bad == 0 and measured > 300 and deepest >= 15, "how far a seam pixel lies in from the edge of the rock's top is measured as the art does (%d pixels, %d wrong)" % [measured, bad])
	# The colours are the art's own ramps, from the kit.
	_check(Painter.vein_cols.has("tin") and Painter.vein_cols.has("copper") and (Painter.vein_cols["tin"] as Array).size() >= 5 and (Painter.vein_cols["copper"] as Array).size() >= 6, "the kit holds the ore's colours")
	var ore_colours := {}
	for name in Painter.vein_cols:
		for c: Color in Painter.vein_cols[name]:
			ore_colours[c.to_rgba32()] = true
	# In a world: a cluster in a rock face shows as a seam, in rock only, in the ore's colours, and down the face.
	var m := WorldGen.make(77)
	var shown := 0
	var stray := 0
	var odd := 0
	var off_rock := 0
	var on_face := 0
	var on_top := 0
	var unsteady := 0
	var looked := 0
	for v in m.veins:
		var face := false
		for t: Vector2i in v["cells"]:
			if m.walkable(t.x, t.y + 1):
				face = true
		if not face or looked >= 3:
			continue
		looked += 1
		var box: Rect2i = v["box"]
		for cy in range(box.position.y / 256, (box.end.y - 1) / 256 + 1):
			for cx in range(box.position.x / 256, (box.end.x - 1) / 256 + 1):
				var with := Painter.paint(m, cx, cy)
				if with.get_data() != Painter.paint(m, cx, cy).get_data():
					unsteady += 1
				var keep: Dictionary = m._lumps_by_chunk
				m._lumps_by_chunk = {}
				var without := Painter.paint(m, cx, cy)
				m._lumps_by_chunk = keep
				var parts := Painter.rock_parts(m, cx * 16, cy * 16, 16, 16)
				var on_seam := {}
				for o in m.veins_in(cx, cy):
					for p: Vector2i in o["px"]:
						on_seam[p] = true
				# (Since version 115 the picture is 40 px a tile and a seam is drawn two of its pixels thick, joined along
				# the map's seam pixels: a drawn pixel is on the seam if one of the map's pixels at or beside it is.)
				var wd := with.get_data()
				var wo := without.get_data()
				for y in Painter.PX:
					for x in Painter.PX:
						var k := (y * Painter.PX + x) * 4
						if wd[k] == wo[k] and wd[k + 1] == wo[k + 1] and wd[k + 2] == wo[k + 2] and wd[k + 3] == wo[k + 3]:
							continue
						var c := with.get_pixel(x, y)
						shown += 1
						var mp := Vector2i(floori((cx * Painter.PX + x) / Painter.UP), floori((cy * Painter.PX + y) / Painter.UP))
						var near := false
						for j in range(-1, 2):
							for i in range(-1, 2):
								if on_seam.has(mp + Vector2i(i, j)):
									near = true
						if not near:
							stray += 1
						if not ore_colours.has(c.to_rgba32()):
							odd += 1
						var part := parts.get_pixel(x, y)
						if part.a < 0.5:
							off_rock += 1
						elif part.r > 0.5:
							on_face += 1
						else:
							on_top += 1
	_check(looked >= 1 and shown >= 30, "ore in a rock face shows as a seam (%d pixels of %d clusters)" % [shown, looked])
	_check(stray == 0 and off_rock == 0 and odd == 0, "a seam is drawn in rock only, on its own pixels, in the ore's own colours (%d astray, %d off the rock, %d in another colour)" % [stray, off_rock, odd])
	_check(on_face >= 8 and on_top >= 8, "a seam crosses the rock's top and runs down its lit face (%d and %d pixels)" % [on_top, on_face])
	_check(unsteady == 0, "painting a chunk with ore in it twice gives the same picture")
	# The heart of a hill is fog of war: ore with nothing but rock round it shows nothing at all.
	var buried := 0
	var seen := 0
	for v in m.veins:
		var sealed := true
		for t: Vector2i in v["cells"]:
			for j in range(-3, 5):
				for i in range(-3, 4):
					if not m.is_rock(t.x + i, t.y + j):
						sealed = false
		if not sealed or buried >= 3:
			continue
		buried += 1
		var box: Rect2i = v["box"]
		for cy in range(box.position.y / 256, (box.end.y - 1) / 256 + 1):
			for cx in range(box.position.x / 256, (box.end.x - 1) / 256 + 1):
				var with := Painter.paint(m, cx, cy)
				for p: Vector2i in v["px"]:
					var q := p - Vector2i(cx * 256, cy * 256)
					if q.x >= 0 and q.y >= 0 and q.x < 256 and q.y < 256 and with.get_pixel(Painter._vein_at(q.x), Painter._vein_at(q.y)).get_luminance() > 0.14:
						seen += 1
	_check(buried >= 1 and seen == 0, "ore deep in a hill shows nothing until somebody digs near (%d clusters, %d pixels seen)" % [buried, seen])
	# Whichever patch of rock is asked for, a pixel is the same part of the rock: so a seam never changes at a chunk's edge.
	var at: Vector2i = m.mouth - Vector2i(5, 4)
	var one := Painter.rock_parts(m, at.x, at.y, 8, 8)
	var two := Painter.rock_parts(m, at.x + 3, at.y + 2, 8, 8)
	var differ := 0
	var tt := Painter.T
	for y in range(0, 6 * tt):
		for x in range(0, 5 * tt):
			if one.get_pixel(x + 3 * tt, y + 2 * tt) != two.get_pixel(x, y):
				differ += 1
	_check(differ == 0, "the rock is the same rock whichever patch of it is asked for (%d pixels differ)" % differ)
	# Digging towards ore brings it out: open the ground under a buried cluster and its seam shows.
	for v in m.veins:
		var sealed := true
		var low := Vector2i(0, -1)
		for t: Vector2i in v["cells"]:
			if t.y > low.y:
				low = t
			for j in range(-3, 5):
				for i in range(-3, 4):
					if not m.is_rock(t.x + i, t.y + j):
						sealed = false
		if not sealed:
			continue
		var cx := (low.x * 16 + 8) / 256
		var cy := (low.y * 16 + 8) / 256
		var before := Painter.paint(m, cx, cy)
		for j in range(1, 3):
			for i in range(-1, 2):
				m.set_kind(low.x + i, low.y + j, LandMap.FLOOR)
		var after := Painter.paint(m, cx, cy)
		var lit := 0
		for p: Vector2i in v["px"]:
			var q := p - Vector2i(cx * 256, cy * 256)
			var qx := Painter._vein_at(q.x)
			var qy := Painter._vein_at(q.y)
			if q.x >= 0 and q.y >= 0 and q.x < 256 and q.y < 256 and ore_colours.has(after.get_pixel(qx, qy).to_rgba32()) and after.get_pixel(qx, qy) != before.get_pixel(qx, qy):
				lit += 1
		_check(lit >= 4, "digging in under hidden ore brings its seam out (%d pixels)" % lit)
		break


# --- The game -------------------------------------------------------------------------

func _game(seed_value: int, players := 1, carry := {}):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.with_foes = false
	g.carry = carry
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


# --- The light (version 68) -----------------------------------------------------------------

## Step 3 of the new look (the Art builder's light concept): daylight in the open, dark under the hill (in three
## steps then; fading in since version 138), lamps lighting pools (stopped by the rock's top then; dimmed by rock in the
## way since version 138), a lab switch for day and night.
func _light() -> void:
	var m := WorldGen.make(1)
	m.index()
	# A tunnel deep under the hill: its middle is dark, the open land round the base is not.
	var deep := Vector2i(-1, -1)
	for l in m.links:
		if not bool(l["tunnel"]):
			continue
		var a: Vector2 = m.pockets[int(l["a"])]["at"]
		var b: Vector2 = m.pockets[int(l["b"])]["at"]
		for k in range(1, 40):
			var t := Vector2i(a.lerp(b, float(k) / 40.0))
			if m.kind(t.x, t.y) != LandMap.FLOOR:
				continue
			var near_open := false
			for dj in range(-5, 6):
				for di in range(-5, 6):
					var kk := m.kind(t.x + di, t.y + dj)
					near_open = near_open or (not LandMap.rocky(kk) and kk != LandMap.FLOOR)
			if not near_open:
				deep = t
				break
		if deep.x >= 0:
			break
	_check(deep.x >= 0, "a tunnel runs more than five tiles from open ground somewhere")
	var d := LandLight.make(m, floori(float(deep.x) / LandMap.CHUNK), floori(float(deep.y) / LandMap.CHUNK), [])
	var o: Vector2 = d["origin"]
	var t0 := (deep.y - floori(o.y / 16.0) + LandLight.PADT) * LandLight.W + deep.x - floori(o.x / 16.0) + LandLight.PADT
	_check(float(d["dark"][t0]) > 0.99, "the middle of a tunnel far from open ground is as dark as it gets (%.2f)" % float(d["dark"][t0]))
	var base := Vector2i(m.base_at)
	var bd := LandLight.make(m, floori(float(base.x) / LandMap.CHUNK), floori(float(base.y) / LandMap.CHUNK), [])
	var bo: Vector2 = bd["origin"]
	var bt := (base.y - floori(bo.y / 16.0) + LandLight.PADT) * LandLight.W + base.x - floori(bo.x / 16.0) + LandLight.PADT
	_check(float(bd["dark"][bt]) == 0.0, "the base's clearing is open land, not dark")
	# The light there: dark away from lamps, but never black; full by a lamp; daylight in the open.
	LandLight.night = 0.0
	var at := Vector2(deep) * 16.0 + Vector2(8, 8)
	var lamps := LandLight.lamps_now(d)
	var c := LandLight.sample(d, lamps, at)
	var lit_by_lamp := false
	for l in lamps:
		if l.z > 0.0 and Vector2(l.x, l.y).distance_to(at - o) < l.z:
			lit_by_lamp = true
	if not lit_by_lamp:
		_check(c.r < 0.5 and c.r >= 0.2, "a tunnel's floor away from its lamps is dark, not black (%.2f)" % c.r)
	var by_lamp := Color.BLACK
	var lamp_at := Vector2.ZERO
	for l in m.lamps:
		var lp := Vector2(float(l["x"]), float(l["y"]))
		if m.kind(int(lp.x) / 16, int(lp.y) / 16) == LandMap.FLOOR:
			var ld := LandLight.make(m, int(lp.x) / 256, int(lp.y) / 256, [])
			by_lamp = LandLight.sample(ld, LandLight.lamps_now(ld), lp + Vector2(0, 4))
			lamp_at = lp
			break
	_check(by_lamp.r > 0.95, "beside a lantern the floor is in full light (%.2f)" % by_lamp.r)
	var open := LandLight.sample(bd, LandLight.lamps_now(bd), Vector2(base) * 16.0 + Vector2(8, 8))
	_check(open.r > 0.99 and open.b > 0.99, "out in the open it is daylight, and the land looks as it is painted")
	# The rock's top stops a lamp's light: a wall of rock between a lamp and a point leaves it dark.
	var rock := PackedByteArray()
	rock.resize(LandLight.W * LandLight.W)
	for j in LandLight.W:
		rock[j * LandLight.W + 18] = 2
	var flat := PackedFloat32Array()
	flat.resize(LandLight.W * LandLight.W)
	flat.fill(1.0)
	var fake := {"origin": Vector2.ZERO, "dark": flat, "snow": PackedFloat32Array(flat).duplicate(), "rock": rock}
	(fake["snow"] as PackedFloat32Array).fill(0.0)
	var one := PackedVector4Array([Vector4(150, 100, 60, 1.0)])
	var near_side := LandLight.sample(fake, one, Vector2(160, 100))
	var far_side := LandLight.sample(fake, one, Vector2(185, 100))
	_check(near_side.r > 0.9 and far_side.r < 0.5, "the rock's top stops a lamp's light (this side %.2f, behind the rock %.2f)" % [near_side.r, far_side.r])
	# Version 138 (Darren: "we don't want it to be cut off like the lantern was. We want to keep that for all
	# lighting"): somebody's tint dies away round a corner of rock as the ground's light does; it does not jump from
	# lit to dark between one step and the next. A wall's end, a lamp on this side, and a walk past the corner behind it.
	var corner := PackedByteArray()
	corner.resize(LandLight.W * LandLight.W)
	for j in LandLight.PADT + 6:
		corner[j * LandLight.W + 18] = 2
	fake["rock"] = corner
	var by_corner := PackedVector4Array([Vector4(150, 90, 100, 1.0)])
	var jump := 0.0
	var last := -1.0
	var least := 9.0
	var best := 0.0
	for y in range(60, 131):
		var v := LandLight.sample(fake, by_corner, Vector2(186, float(y))).r
		if last >= 0.0:
			jump = maxf(jump, absf(v - last))
		last = v
		least = minf(least, v)
		best = maxf(best, v)
	# (The old rule went from lit to dark in one pixel: a step of the whole range. A shallow ray leaves a tile's
	# rock quickly, so a step of up to about a sixth of the range is the fade itself.)
	_check(best - least > 0.3 and jump < (best - least) * 0.25, "a tint fades round a corner of rock, with no jump (dark %.2f, lit %.2f, the biggest step in one pixel %.3f)" % [least, best, jump])
	_check(is_equal_approx(LandLight.rock_between(corner, Vector2(150, 40), Vector2(190, 40)), 16.0) and LandLight.rock_between(corner, Vector2(150, 120), Vector2(190, 120)) == 0.0, "the rock on a light's way is measured tile by tile (a tile of wall is 16, past its end there is none)")
	fake["rock"] = rock
	# The dark under the hill comes on the same way (version 138): somebody walking into a tunnel grows dim a little at
	# a time, as the ground under them does, not in the three jumps of the old bands.
	var ramp := PackedFloat32Array()
	ramp.resize(LandLight.W * LandLight.W)
	for j in LandLight.W:
		for i in LandLight.W:
			ramp[j * LandLight.W + i] = clampf(float(i - LandLight.PADT - 2) / 4.0, 0.0, 1.0)
	var bare := PackedByteArray()
	bare.resize(LandLight.W * LandLight.W)
	var way_in := {"origin": Vector2.ZERO, "dark": ramp, "snow": fake["snow"], "rock": bare}
	var dim_jump := 0.0
	var dim_last := -1.0
	var dim_lo := 9.0
	var dim_hi := 0.0
	for x in range(16, 140):
		var v := LandLight.sample(way_in, PackedVector4Array(), Vector2(float(x), 100.0)).r
		if dim_last >= 0.0:
			dim_jump = maxf(dim_jump, absf(v - dim_last))
		dim_last = v
		dim_lo = minf(dim_lo, v)
		dim_hi = maxf(dim_hi, v)
	_check(dim_hi - dim_lo > 0.4 and dim_jump < 0.03, "a tint grows dim a little at a time going under the hill (open %.2f, deep %.2f, the biggest step in one pixel %.3f)" % [dim_hi, dim_lo, dim_jump])
	# Smooth pools (version 78, Darren: "can we smooth the rings? They look quite harsh"): full in the middle, nothing
	# past the rim, less and less between with no ring's jump, and the dither averaging out to the fade itself.
	var was_soft := LandLight.RING_SOFT
	var was_steps := LandLight.RING_STEPS
	LandLight.RING_SOFT = 1.0
	LandLight.RING_STEPS = 6
	var mids: Array = []
	var biggest_jump := 0.0
	var off_avg := 0.0
	for k in 22:
		var dd := float(k) * 0.05
		var avg := 0.0
		for j in 4:
			for i in 4:
				avg += LandLight.pool(dd, LandLight.LAMP_FULL, i, j) / 16.0
		off_avg = maxf(off_avg, absf(avg - LandLight.pool(dd, LandLight.LAMP_FULL, 0, 0, false)))
		if not mids.is_empty():
			biggest_jump = maxf(biggest_jump, float(mids[-1]) - avg)
		mids.append(avg)
	_check(is_equal_approx(float(mids[0]), 1.0) and is_equal_approx(float(mids[8]), 1.0) and float(mids[21]) == 0.0, "a smooth pool is full to its old inner ring and gone past its rim (%.2f, %.2f, %.2f)" % [mids[0], mids[8], mids[21]])
	var falls := true
	for k in range(1, mids.size()):
		falls = falls and float(mids[k]) <= float(mids[k - 1]) + 0.001
	_check(falls and biggest_jump < 0.2, "a smooth pool only ever fades, with no ring's jump (the biggest step %.2f; a hard ring's was 0.33)" % biggest_jump)
	_check(off_avg < 0.09, "its dither averages out to the fade an actor's tint takes (at most %.2f off)" % off_avg)
	var soft_mid := LandLight.sample(fake, one, Vector2(150, 100) - Vector2(60.0 * 0.85, 0))
	LandLight.RING_SOFT = 0.0
	var hard_mid := LandLight.sample(fake, one, Vector2(150, 100) - Vector2(60.0 * 0.85, 0))
	var hard_in := LandLight.sample(fake, one, Vector2(150, 100) - Vector2(60.0 * 0.6, 0))
	var hard_out := LandLight.sample(fake, one, Vector2(150, 100) - Vector2(60.0 * 1.02, 0))
	var rim_dark := hard_out.r   # (past the rim: the dark alone)
	_check(is_equal_approx(hard_in.r, lerpf(rim_dark, LandLight.LAMP_WARM.x, 2.0 / 3.0)) and is_equal_approx(hard_mid.r, lerpf(rim_dark, LandLight.LAMP_WARM.x, 1.0 / 3.0)), "the lab's smoothness at 0 brings the hard rings of version 68 back")
	_check(not is_equal_approx(soft_mid.r, hard_mid.r), "and smooth, the same spot takes the fade instead (%.2f, hard %.2f)" % [soft_mid.r, hard_mid.r])
	LandLight.RING_SOFT = was_soft
	LandLight.RING_STEPS = was_steps
	# Nobody is ever drawn darker than ACTOR_MIN, however dark it is.
	var t := LandLight.actor_tint(Color(0.0, 0.0, 0.0))
	_check(t.r >= LandLight.ACTOR_MIN and t.g >= LandLight.ACTOR_MIN and t.b >= LandLight.ACTOR_MIN, "nobody is drawn darker than %.2f in the dark" % LandLight.ACTOR_MIN)
	# Ore on a lit face shines, and fungi glow: what glows is in the chunk's light.
	var glows := 0
	for l in m.links:
		if glows > 0:
			break
		if not bool(l["tunnel"]):
			continue
		var a: Vector2 = m.pockets[int(l["a"])]["at"]
		var b: Vector2 = m.pockets[int(l["b"])]["at"]
		for k in range(0, 20):
			var q := Vector2i(a.lerp(b, float(k) / 20.0))
			if not LandGrow.glow_spots(m, q.x - 8, q.y - 8, q.x + 8, q.y + 8).is_empty():
				var gd := LandLight.make(m, q.x / 16, q.y / 16, [])
				glows += 1 if gd["glow"] != null else 0
				break
	_check(glows > 0, "the glowing fungi of the old tunnels glow")
	var ore: Array = []
	var od := {}
	var tried := {}
	for v in m.veins:
		if not ore.is_empty():
			break
		for cell: Vector2i in v["cells"]:
			var ck := Vector2i(cell.x / 16, cell.y / 16)
			if not m.walkable(cell.x, cell.y + 1) or tried.has(ck):
				continue
			tried[ck] = true
			Painter.paint(m, ck.x, ck.y, ore)
			if not ore.is_empty():
				LandLight.ORE_SHINES = true
				od = LandLight.make(m, ck.x, ck.y, ore.duplicate())
				LandLight.ORE_SHINES = false
				break
	var shine := 0
	if not od.is_empty() and od["glow"] != null:
		for e: Vector3i in ore:
			if (od["glow"] as Image).get_pixel(e.x, e.y).r > 0.99:
				shine += 1
	_check(not ore.is_empty() and shine == ore.size(), "with the old switch on, ore on a lit face of rock shines in its own colour (%d of %d)" % [shine, ore.size()])
	# Version 137 (Darren: "ore glows at night ... only with delver perk it should sparkle"): it shines no more.
	if not ore.is_empty():
		var ck2: Vector2i = od["at"]
		var dim := LandLight.make(m, ck2.x, ck2.y, ore.duplicate())
		var lit := 0
		var without := LandLight.make(m, ck2.x, ck2.y, [])       # (a fungus growing by it may light it)
		if dim["glow"] != null:
			for e: Vector3i in ore:
				var beside: float = (without["glow"] as Image).get_pixel(e.x, e.y).r if without["glow"] != null else 0.0
				if (dim["glow"] as Image).get_pixel(e.x, e.y).r > beside + 0.1:
					lit += 1
		_check(lit == 0, "ore does not shine in the dark any more: only Ore Sense shows it (%d pixels lit)" % lit)
	# The Scrapyard's rooms are no darker than one step: its fights must read.
	var yard: Rect2i = m.sites["scrapyard"]["rect"]
	var yc := yard.get_center()
	var yd := LandLight.make(m, yc.x / 16, yc.y / 16, [])
	var worst := 0.0
	var yo: Vector2 = yd["origin"]
	for j in LandLight.W:
		for i in LandLight.W:
			var tile := Vector2i(floori(yo.x / 16.0) + i - LandLight.PADT, floori(yo.y / 16.0) + j - LandLight.PADT)
			if yard.has_point(tile):
				worst = maxf(worst, float(yd["dark"][j * LandLight.W + i]))
	_check(worst <= LandLight.YARD_DIM + 0.001, "the Scrapyard's rooms grow no darker than one step (%.2f)" % worst)
	# Day and night: they go round unless the lab says always day (version 73; a lab switch before); six tenths day,
	# a tenth dusk, two night, a tenth dawn.
	_check(LandLight.ALWAYS_DAY == 0, "day and night go round unless the lab says always day (version 73)")
	_check(LandLight.night_at(0.3) == 0.0 and LandLight.night_at(0.8) == 1.0 and LandLight.night_at(0.65) == 0.5 and LandLight.night_at(0.95) == 0.5, "a day is day, dusk, night and dawn")
	LandLight.clock = 0.0
	LandLight.tick(LandLight.DAY_MINUTES * 60.0 * 0.8)
	_check(LandLight.night == 1.0 and LandLight.dark() and LandLight.phase() == "night", "night falls (%.2f, %s)" % [LandLight.night, LandLight.phase()])
	LandLight.clock = 0.0
	LandLight.tick(LandLight.DAY_MINUTES * 60.0 * 0.62)
	_check(LandLight.phase() == "dusk" and not LandLight.dark(), "dusk comes first, still light enough (%.2f)" % LandLight.night)
	LandLight.tick(LandLight.DAY_MINUTES * 60.0 * 0.3)
	_check(LandLight.phase() == "dawn", "then dawn")
	LandLight.tick(LandLight.DAY_MINUTES * 60.0 * 0.1)
	_check(LandLight.phase() == "day" and LandLight.night == 0.0 and LandLight.share() < 0.1, "and the next morning")
	LandLight.ALWAYS_DAY = 1
	LandLight.clock = 0.0
	LandLight.tick(LandLight.DAY_MINUTES * 60.0 * 0.8)
	_check(LandLight.night == 0.0 and LandLight.phase() == "day" and not LandLight.dark(), "with the lab's always day it stays day")
	LandLight.ALWAYS_DAY = 0
	LandLight.reset()


## In the game: the land is drawn through the light, things and everybody take it, and the boss and the HUD do not.
func _light_in_game() -> void:
	var g = _game(6, 1)              # (a land with a tunnel long enough to be dark in the middle)
	await _frames(20)
	var shaded := 0
	var all := 0
	for key in g.land.chunks:
		var c: Dictionary = g.land.chunks[key]
		if c["sprite"] != null:
			all += 1
			if c["sprite"].material is ShaderMaterial and c.has("light"):
				shaded += 1
	_check(all > 0 and shaded == all, "every painted chunk is drawn through the light (%d of %d)" % [shaded, all])
	# Down a dark tunnel, the player is tinted but never darker than ACTOR_MIN.
	var m: LandMap = g.map
	var dark_at := Vector2.ZERO
	for l in m.links:
		if dark_at != Vector2.ZERO:
			break
		if not bool(l["tunnel"]):
			continue
		var a: Vector2 = m.pockets[int(l["a"])]["at"]
		var b: Vector2 = m.pockets[int(l["b"])]["at"]
		for k in range(1, 40):
			var t := Vector2i(a.lerp(b, float(k) / 40.0))
			if m.kind(t.x, t.y) != LandMap.FLOOR:
				continue
			var near_open := false
			for dj in range(-5, 6):
				for di in range(-5, 6):
					var kk := m.kind(t.x + di, t.y + dj)
					near_open = near_open or (not LandMap.rocky(kk) and kk != LandMap.FLOOR)
			for lamp in m.lamps:
				near_open = near_open or Vector2(float(lamp["x"]), float(lamp["y"])).distance_to(Vector2(t) * 16.0 + Vector2(8, 8)) < float(lamp["r"]) + 24.0
			if not near_open:
				dark_at = (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
				break
	var p = g.players[0]
	p.global_position = dark_at
	g.rig.snap()
	await _frames(6)
	g.land.settle()
	await _frames(6)
	var sm: Color = p.self_modulate
	_check(sm.r < 0.999 and sm.r >= LandLight.ACTOR_MIN - 0.001 and sm.g >= LandLight.ACTOR_MIN - 0.001, "down a dark tunnel the player is a little darker, never under %.2f (%s)" % [LandLight.ACTOR_MIN, str(sm)])
	var lantern_ok := true
	for key in g.land.chunks:
		for s in g.land.chunks[key]["things"]:
			if str(s.get_meta("land", "")) == "lantern" and s.modulate.r < 0.999:
				lantern_ok = false
	_check(lantern_ok, "a lantern is a light itself and is never dimmed")
	# Version 138: each lantern here is the approved post, with the floor's dust at its foot.
	var posts := 0
	var posts_ok := 0
	for key in g.land.chunks:
		for s in g.land.chunks[key]["things"]:
			if str(s.get_meta("land", "")) == "lantern":
				posts += 1
				if s.texture is AtlasTexture and (s.texture as AtlasTexture).region.size == Vector2(23, 54) and s.get_node_or_null("Feet") != null:
					posts_ok += 1
	_check(posts > 0 and posts_ok == posts, "the lanterns down there are the approved posts, dust at their feet (%d of %d)" % [posts_ok, posts])
	var there: Color = g.land.light_at(dark_at + Vector2(0, 40))
	_check(there.r < 0.5, "what stands down there takes the dark (%.2f)" % there.r)
	# Version 142 (Darren: "player has some sort of glow on them too which shouldnt be there"): the player takes the very
	# light everybody else would there, held at ACTOR_MIN so they can be seen, and no light of their own on top.
	var want: Color = g.land.light_at(p.global_position)
	_check(sm.r <= maxf(want.r, LandLight.ACTOR_MIN) + 0.03 and sm.g <= maxf(want.g, LandLight.ACTOR_MIN) + 0.03 and sm.b <= maxf(want.b, LandLight.ACTOR_MIN) + 0.03, "the player has no glow of their own down there (%s where the light is %s)" % [str(sm), str(want)])
	await _who_takes_the_light(g, dark_at)
	var peak := 0.0
	p.hurt_flash = 0.0
	p.invuln = 1.0
	for k in 40:
		p.invuln = 1.0 - k * 0.02
		var ft: Color = p._flash_tint()
		peak = maxf(peak, maxf(ft.r, maxf(ft.g, ft.b)))
	p.invuln = 0.0
	_check(peak <= 1.0, "blinking after a hit they go darker by turns, never white (%.2f)" % peak)
	# Night (held, as the lab's day and night would bring it): the open land and its things go blue-violet.
	p.global_position = (m.spawn + Vector2(0, 3.5)) * 32.0
	g.rig.snap()
	await _frames(6)
	g.land.settle()
	var day: Color = p.self_modulate
	_check(day.r <= 1.001 and day.g <= 1.001 and day.b <= 1.001, "by day on the moor the player is drawn as they are, no brighter (%s)" % str(day))
	LandLight.fixed = 1.0
	await _frames(30)
	var bluish := 0
	var outdoors := 0
	for key in g.land.chunks:
		for s in g.land.chunks[key]["things"]:
			if str(s.get_meta("land", "")) != "lantern" and g.rig.view_rect().has_point(s.position):
				outdoors += 1
				if s.modulate.b > s.modulate.r + 0.1:
					bluish += 1
	_check(outdoors > 0 and bluish * 2 > outdoors, "at night the things on the open land take the night's blue-violet (%d of %d)" % [bluish, outdoors])
	var mat: ShaderMaterial = null
	for key in g.land.chunks:
		if g.land.chunks[key]["sprite"] != null:
			mat = g.land.chunks[key]["sprite"].material
			break
	_check(mat != null and float(mat.get_shader_parameter("night")) == 1.0, "the land's shader hears that it is night")
	_check(p.self_modulate.r >= LandLight.ACTOR_MIN - 0.001, "at night the player is still drawn at %.2f or brighter" % LandLight.ACTOR_MIN)
	LandLight.fixed = -1.0
	g.queue_free()
	await _frames(3)
	_check(LandLight.extra.is_empty() and LandLight.night == 0.0, "leaving the Highlands takes their lights with them")


## Version 167: who moves takes the light every frame, from the first one they are in the world; what stands takes it
## within RELIGHT_EVERY frames; what is "unlit" never does. And only so many of the world's things are looked at in a
## frame: until version 166 every one of them was, and each thing a far-off place stands there slowed every frame.
func _who_takes_the_light(g, at: Vector2) -> void:
	var made := []
	for k in 3:
		var n: Node2D = CharacterBody2D.new() if k == 0 else Node2D.new()
		n.position = at + Vector2(8.0 * k, 0)
		if k == 2:
			n.add_to_group("unlit")
		g.world.add_child(n)
		made.append(n)
	g.land._light(0.0)
	_check(made[0].self_modulate.r < 0.999, "whoever comes into the world down there takes the dark in the very same frame (%s)" % str(made[0].self_modulate))
	for f in g.land.RELIGHT_EVERY - 1:
		g.land._light(0.0)
	_check(made[1].self_modulate.r < 0.999 and made[2].self_modulate.is_equal_approx(Color.WHITE), "what stands there within %d frames, and an unlit thing never" % g.land.RELIGHT_EVERY)
	var movers: Array = g.world.get_children().filter(func(n): return n is CharacterBody2D)
	_check(g.land._movers.size() == movers.size() and movers.all(func(n): return g.land._movers.has(n)), "the land knows everybody who moves (%d of %d)" % [g.land._movers.size(), movers.size()])
	g.world.remove_child(made[0])
	_check(not g.land._movers.has(made[0]), "and lets go of who has left")
	for n in made:
		n.free()


func _walking() -> void:
	var g = _game(77, 2)
	await _frames(5)
	_check(g.players.size() == 2 and g.map != null and g.map.seed_value == 77, "the Highlands start with both players on the map asked for")
	_check(g.can_swap and g.players[0].armed(), "from the title screen everyone carries the arena's test weapons")
	var p = g.players[0]
	var start: Vector2 = p.global_position
	_check(g.map.walkable(floori(start.x / TILE), floori(start.y / TILE)), "players start on open ground")
	_check(g.land.chunks.size() >= 6, "the land round the camera is ready (%d chunks)" % g.land.chunks.size())
	var painted := 0
	for key in g.land.chunks:
		if g.land.chunks[key]["sprite"] != null:
			painted += 1
	_check(painted == g.land.chunks.size(), "every chunk in view has its picture before the first frame (%d of %d)" % [painted, g.land.chunks.size()])
	# Version 129: every painted tree, stump and boulder that stands here has the grass over its foot.
	var crisp := 0
	var seated := 0
	for key in g.land.chunks:
		for s in g.land.chunks[key]["things"]:
			var pc := str((Painter.art.get(str(s.get_meta("land", "")), {}) as Dictionary).get("piece", ""))
			if pc in Painted.FEET_OF:
				crisp += 1
				if s.get_node_or_null("Feet") != null:
					seated += 1
	_check(crisp > 0 and seated == crisp, "every painted tree, stump and boulder in view has grass over its foot (%d of %d)" % [seated, crisp])
	# North is the hill the cave mouth is set in: you cannot walk into it.
	for q in g.players:
		q.input.move = Vector2.UP
	await _frames(90)
	_check(p.global_position.y > float(g.map.mouth.y + 1) * TILE, "the rock stops you (walking north from the cave mouth)")
	# South is the clearing: you can walk.
	for q in g.players:
		q.input.move = Vector2.DOWN
	await _frames(60)
	_check(p.global_position.y > start.y + 100.0, "you can walk out across the clearing")
	for q in g.players:
		q.input.move = Vector2.ZERO
	# Nobody ever stands in rock or water, wherever they walk: a long wander.
	var bad := 0
	var dirs := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2(1, 1).normalized(), Vector2.UP, Vector2(-1, 1).normalized(), Vector2.DOWN, Vector2.RIGHT]
	for d in dirs:
		for q in g.players:
			q.input.move = d
		for f in 120:
			await physics_frame
			for q in g.players:
				if not g.map.walkable(floori(q.global_position.x / TILE), floori(q.global_position.y / TILE)):
					bad += 1
	_check(bad == 0, "nobody is ever inside rock or water (%d frames)" % bad)
	for q in g.players:
		q.input.move = Vector2.ZERO
	# The cave mouth is the way to the forge.
	# (everybody comes, or the one screen they share holds the first of them back)
	for q in g.players:
		q.global_position = Vector2(g.map.spawn.x * TILE, (float(g.map.mouth.y) + 1.8) * TILE)
	await _frames(3)
	_check(g.ui.prompts.size() == 1 and str(g.ui.prompts[0]["text"]).to_lower().contains("forge"), "standing at the cave mouth offers the forge")
	p.input.interact_pressed = true
	await _frames(2)
	p.input.interact_pressed = false
	await _frames(2)
	_check(g.hall.is_open and not g.build_menu.is_open and not g.room.anybody(), "using the cave mouth opens the forge's screen (version 45: levels and role trees; since version 163 at the door again)")
	g.hall.row = 2
	g.hall.confirm()
	_check(not g.hall.is_open and g.build_menu.is_open, "and WEAPONS AND RUNES there opens the weapon forge")
	g.build_menu.close()
	await _frames(3)
	_check(not paused, "(the game goes on after)")
	# Walking far brings new land in and lets the old go; pictures arrive without the game waiting.
	var far: Vector2 = g.map.pockets[g.map.pockets.size() - 1]["at"] * TILE
	for q in g.players:
		q.global_position = far
	g.rig.snap()
	await _frames(10)
	g.land.settle()
	var here := LandMap.chunk_key(floori(far.x / 512.0), floori(far.y / 512.0))
	_check(g.land.chunks.has(here) and g.land.chunks[here]["sprite"] != null, "the land is painted where you walk to")
	_check(g.land.chunks.size() <= 40, "land far behind is let go (%d chunks kept)" % g.land.chunks.size())
	# A dug tile repaints its chunk and stops stopping you (the map can change; digging itself comes later).
	var tile := Vector2i(floori(far.x / TILE), floori(far.y / TILE))
	var rock := tile
	for r in range(1, 20):
		if g.map.is_rock(tile.x + r, tile.y):
			rock = Vector2i(tile.x + r, tile.y)
			break
	var before: Image = (g.land.chunks[LandMap.chunk_key(floori(rock.x / 16.0), floori(rock.y / 16.0))]["sprite"] as Sprite2D).texture.get_image()
	g.map.set_kind(rock.x, rock.y, LandMap.FLOOR)
	g.land.changed(rock)
	await _frames(3)
	g.land.settle()
	var px := Vector2(rock.x, rock.y) * TILE + Vector2(16, 16)
	for q in g.players:
		q.global_position = px
	await _frames(3)
	_check(g.players[0].global_position.distance_to(px) < 4.0, "and no longer stops you")
	var after: Image = (g.land.chunks[LandMap.chunk_key(floori(rock.x / 16.0), floori(rock.y / 16.0))]["sprite"] as Sprite2D).texture.get_image()
	_check(before.get_data() != after.get_data(), "a tile that changes is painted again")
	g.queue_free()
	await _frames(3)


## The stairs at the end of the cave lead out here, with what you built.
func _from_the_cave() -> void:
	var cave = load("res://scripts/cave/cave.gd").new()
	cave.inputs = [PlayerInput.make("script")]
	cave.leads_outside = true
	root.add_child(cave)
	await _frames(3)
	var got: Array = []
	cave.go_outside.connect(func(what: Dictionary): got.append(what))
	cave._take_weapon(0, "bow") if cave.has_method("_take_weapon") and cave.can_take(0, "bow") else cave.builds[0].take("bow")
	cave.builds[0].changed.emit()
	cave.ui.cut = {}            # (not the opening pictures: straight to the end)
	cave.ui.card_title = ""
	cave.hud.visible = true
	cave._finish()
	for f in 400:
		await physics_frame
		if f > 140 and f % 20 == 0:
			cave.players[0].input.attack_pressed = true
		elif f > 140 and f % 20 == 2:
			cave.players[0].input.attack_pressed = false
		if not got.is_empty():
			break
	_check(got.size() == 1, "climbing the cave's stairs leads outside")
	cave.queue_free()
	await _frames(3)
	if got.is_empty():
		return
	var g = _game(5, 1, got[0])
	await _frames(5)
	_check(g.builds[0].weapon() == "bow" and g.players[0].armed() and not g.can_swap, "the weapon built in the cave comes out with you (%s)" % g.builds[0].weapon())
	g.queue_free()
	await _frames(3)


func _title() -> void:
	var rows: Array = Title.ITEMS.map(func(it): return it[0])
	_check(rows.has("highlands") and rows.find("highlands") > rows.find("arena"), "the title screen has a Highlands row, after the tutorial and the arena")


# --- Screenshots ----------------------------------------------------------------------

func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	# The card you arrive to.
	var first = _game(shot_seed, 1)
	first.welcome = true
	first.ui.card("The Greystone Highlands", first.welcome_text())
	await _frames(40)
	await RenderingServer.frame_post_draw
	var card: Image = root.get_texture().get_image()
	if card.get_width() != 640:
		card.resize(640, 360, Image.INTERPOLATE_NEAREST)
	card.save_png("%s/seed%d_arrival.png" % [shot_dir, shot_seed])
	first.queue_free()
	await _frames(3)
	var g = _game(shot_seed, 2)
	await _frames(10)
	var m: LandMap = g.map
	var views := {"base": m.spawn + Vector2(0, 3.5)}
	views["quarry"] = m.sites["quarry"]["at"]
	views["watchpost"] = m.sites["watchpost"]["at"]
	# The middle and outer rings' named places (version 49).
	for site in ["roost", "den", "cairns", "gorge", "fault", "scrapyard"]:
		if m.sites.has(site) and m.sites[site].get("at") != null:
			views[site] = Vector2(m.sites[site]["at"])
	if m.sites.has("fault") and m.sites["fault"].has("line"):
		var line: Array = m.sites["fault"]["line"]
		views["fault_crack"] = (Vector2(line[0]) + Vector2(line[1])) * 0.5
	var n := 0
	for p in m.pockets:
		if bool(p["gate"]) or bool(p["sealed"]) or str(p["site"]) != "":
			continue
		var ring := int(p.get("ring", 1))
		if ring == 2 and not views.has("middle_ring") and float(p["rx"]) >= 5.0:
			views["middle_ring"] = p["at"]
		if ring == 3 and not views.has("outer_ring") and float(p["rx"]) >= 5.0:
			views["outer_ring"] = p["at"]
		if ring != 1:
			continue
		n += 1
		if n == 3:
			views["open_place"] = p["at"]
		elif n == 9:
			views["open_place_2"] = p["at"]
		if p.has("tarn") and not views.has("tarn"):
			views["tarn"] = p["at"]
	for l in m.links:
		var mid: Vector2 = (m.pockets[int(l["a"])]["at"] + m.pockets[int(l["b"])]["at"]) * 0.5
		if bool(l["tunnel"]) and not views.has("tunnel"):
			views["tunnel"] = mid
		elif not bool(l["tunnel"]) and not views.has("ordinary"):
			views["ordinary"] = mid
	# Ore in a rock face, away from the base: one of tin and one of copper.
	for v in m.veins:
		var middle := Vector2((v["box"] as Rect2i).get_center()) / 16.0
		var face := false
		for t: Vector2i in v["cells"]:
			if m.walkable(t.x, t.y + 1):
				face = true
		var name := "tin" if int(v["kind"]) == Veins.TIN else "copper"
		if face and middle.distance_to(m.spawn) > 24.0 and not views.has(name):
			views[name] = middle + Vector2(-3.0, 5.0)
	# The light (version 68): a lantern-lit tunnel far from open ground, and ore on a face in the dark.
	for l in m.lamps:
		var lt := Vector2(float(l["x"]), float(l["y"])) / 16.0
		if lt.distance_to(m.spawn) > 30.0 and m.kind(int(lt.x), int(lt.y)) == LandMap.FLOOR:
			views["light_lantern_tunnel"] = lt + Vector2(0, 1)
			break
	for v in m.veins:
		if views.has("light_ore_in_the_dark"):
			break
		for t: Vector2i in v["cells"]:
			if m.kind(t.x, t.y + 1) != LandMap.FLOOR or Vector2(t).distance_to(m.spawn) < 24.0:
				continue
			var deep := true
			for dj in range(-3, 4):
				for di in range(-3, 4):
					var kk := m.kind(t.x + di, t.y + dj)
					deep = deep and (LandMap.rocky(kk) or kk == LandMap.FLOOR)
			if deep:
				views["light_ore_in_the_dark"] = Vector2(t) + Vector2(0.5, 2.5)
				break
	for name in views:
		await _shot(g, m, name, views[name])
	# And night, as the lab's day and night brings it.
	LandLight.fixed = 1.0
	for name in ["base", "roost", "den", "light_lantern_tunnel"]:
		if views.has(name):
			await _shot(g, m, "night_" + name, views[name])
	LandLight.fixed = -1.0


func _shot(g, m: LandMap, name: String, tile: Vector2) -> void:
	var at := _stand_near(m, tile)
	g.players[0].global_position = at
	g.players[1].global_position = _stand_near(m, at / TILE + Vector2(1.6, 0.4))
	for q in g.players:
		q.face_dir = Vector2.DOWN
	g.rig.snap()
	await _frames(8)
	g.land.settle()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/seed%d_%s.png" % [shot_dir, shot_seed, name])
	print("saved %s/seed%d_%s.png" % [shot_dir, shot_seed, name])


## The middle of the nearest tile to `tile` that somebody could stand on, in world units.
func _stand_near(m: LandMap, tile: Vector2) -> Vector2:
	for r in 12:
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var x := floori(tile.x) + i
				var y := floori(tile.y) + j
				if m.walkable(x, y) and m.walkable(x - 1, y) and m.walkable(x + 1, y) and m.walkable(x, y - 1) and m.walkable(x, y + 1):
					return Vector2(float(x) + 0.5, float(y) + 0.5) * TILE
	return tile * TILE
