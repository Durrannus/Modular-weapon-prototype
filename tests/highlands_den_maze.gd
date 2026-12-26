extends SceneTree
## The small maze inside the Hound Den and what there is to do in it (den_maze.gd, den_things.gd, den_rooms.gd, den_hunt.gd;
## version 167). The way in, Nib and the caches are highlands_den.gd's. Run it like the other checks (CLAUDE.md), or one
## part with `-- only=plans|apart|look|ice|sleepers|snow|things|hunt|near|one|left|two|saved`.

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const DenThings := preload("res://scripts/highlands/den_things.gd")
const Rooms := preload("res://scripts/highlands/den_rooms.gd")
const Hunt := preload("res://scripts/highlands/den_hunt.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Mites := preload("res://scripts/highlands/mites.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [3, 10, 20, 24, 31, 52, 4242, 424242, 100062]      # (24: hardly any rock round its Den; 100062: its camp right behind the mouth)
const APART_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 25, 26, 27, 28, 29, 30, 31, 32, 35, 36, 37, 38, 39, 40, 42, 43, 44, 45, 424242]
const APART := 10.0                  # tiles (den_maze.gd's own CLEAR is a little more)
const WORLD := 3                     # it has every place there is
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""
## Which form of land all of this is asked of: the one worlds had before version 168. highlands_den_small.gd asks the
## smaller one, that every new world gets, about its mazes and the hunt.
var form := WorldGen.FIRST
var lays := {}                       # (the smaller form) world -> which layout it was given


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_den_maze_checks" + only
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Until `done` says so, at most `most` ticks. How many it took, or -1.
func _until(done: Callable, most: int) -> int:
	for i in most:
		if done.call():
			return i
		await physics_frame
	return -1


func _game(seed_value: int, players := 1, foes := false, save := {}, who := {}):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = _said(seed_value, save)
	g.with_foes = foes
	if not who.is_empty():
		g.characters = [who]
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	lays[seed_value] = g.map_lay
	return g


## What a world's save says, with the form of its land.
func _said(seed_value: int, save: Dictionary) -> Dictionary:
	if form == WorldGen.FIRST:
		return {"seed": seed_value, "land": WorldGen.GEN} if save.is_empty() else save
	return save if save.is_empty() or save.has("form") else save.merged({"form": form, "lay": lays.get(seed_value, 0)})


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _prompt(g, text: String, i := 0) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(i)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(i)) and (it["at"] as Vector2).distance_to(g.players[i].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return true
	return false


func _run() -> void:
	await _frames(2)
	for part in [["plans", _plans], ["apart", _apart], ["look", _look], ["ice", _ice], ["sleepers", _sleepers], ["snow", _snow], ["things", _things], ["hunt", _hunt], ["near", _near_her], ["one", _one], ["fight", _fight], ["where", _where_on_lands], ["left", _left], ["two", _two], ["saved", _saved]]:
		if only in ["", part[0]]:
			await part[1].call()
	print("%s  the Hound Den's maze: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where everything is -------------------------------------------------------------------------------------------------

func _land(seed_value: int, save := {}):
	var g = Highlands.new()
	g.world_seed = seed_value
	g.world_save = _said(seed_value, save)
	g.begin()
	g.lay_land()
	lays[seed_value] = g.map_lay
	return g


## Every tile that can be walked to from the mouth, with these tiles shut.
func _reach(m: LandMap, from: Vector2i, shut := {}) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	var box := Rect2i(from - Vector2i(60, 60), Vector2i(120, 120))
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := t + d
			if not shut.has(n) and not seen.has(n) and box.has_point(n) and m.walkable(n.x, n.y):
				seen[n] = true
				todo.append(n)
	return seen


func _plans() -> void:
	var bad := {"clear": "", "reach": "", "sealed": "", "chest": "", "things": "", "saved": "", "deep": "", "round": "", "loops": ""}
	var many := {}
	for seed_value in SEEDS:
		var g = _land(seed_value)
		var plan: Dictionary = g.den_plan
		var maze: Dictionary = plan["maze"]
		many[seed_value] = (maze["places"] as Dictionary).size()
		var solid := {}
		for row in plan["props"]:
			if row.size() == 2 and row[1] != "embers":
				solid[row[0]] = true
		solid[plan["chest"]] = true
		var shut := solid.duplicate()
		for t in plan["snow"]:
			shut[t] = true
		var all := _reach(g.map, plan["mouth"], solid)
		var before := _reach(g.map, plan["mouth"], shut)
		var store: Array = maze["places"].get("store", [])
		if not DenPlan.tiles(plan).all(func(t): return all.has(t) or solid.has(t)):
			bad["reach"] += " %d" % seed_value
		if not DenPlan.tiles(plan).all(func(t): return before.has(t) or shut.has(t) or store.has(t)) or store.any(func(t): return before.has(t)):
			bad["sealed"] += " %d" % seed_value
		var near := _nearest_other(g)
		if near != "":
			bad["clear"] += near
		var own: Array = g.chest_plan.filter(func(c): return int(c.get("pocket", -1)) == int(g.map.sites["den"]["pocket"]) and str(c.get("kind", "")) == "site")
		if own.size() != 1 or own[0]["tile"] != plan["chest"] or not (plan["rooms"]["lair"] as Array).has(plan["chest"]):
			bad["chest"] += " %d" % seed_value
		var things: Array = (plan["things"] as Dictionary).values()
		if things.size() != DenThings.HOMES.size() or not things.all(func(t): return all.has(t)) or things.any(func(t): return things.count(t) > 1):
			bad["things"] += " %d" % seed_value
		# (stepping round every loose bone, whoever is after the knife can still get to it)
		var bones := shut.duplicate()
		for t in plan["loose"]:
			bones[t] = true
		if not _reach(g.map, plan["mouth"], bones).has(plan["things"]["knife"]):
			bad["round"] += " %d" % seed_value
		if seed_value == 100062:
			var steps: Dictionary = maze["steps"]
			_check(not steps.has("early") and int(steps["camp"]) <= 4 and ["late", "side", "hole", "deep", "lair", "larder", "wall"].all(func(k): return steps.has(k)),
				"where the camp lies right behind the mouth it is walked straight into, and everything else from there (%d steps to the camp, %d to the leader)" % [steps["camp"], steps.get("lair", -1)])
		if (maze["places"] as Dictionary).has("lair"):
			if int(maze["steps"]["lair"]) < 28:
				bad["deep"] += " %d" % seed_value
			if (maze["ways"] as Dictionary).keys().filter(func(k): return str(k).begins_with("on_")).is_empty():
				bad["loops"] += " %d" % seed_value
		# The same again from what its save keeps.
		var kinds: PackedByteArray = g.map.kinds.duplicate()
		var kept: Dictionary = JSON.parse_string(JSON.stringify({"seed": seed_value, "land": WorldGen.GEN, "den_mouth": DenPlan.data(plan), "den_maze": DenPlan.Maze.data(maze)}))
		var words := str(plan["things"]) + str(plan["props"])
		g.free()
		g = _land(seed_value, kept)
		if g.map.kinds != kinds or str(g.den_plan["things"]) + str(g.den_plan["props"]) != words:
			bad["saved"] += " %d" % seed_value
		g.free()
	print("      places on each land: ", many)
	_check(SEEDS.all(func(s): return s == 24 or many[s] >= 3), "all but the most cramped land have three new places at least")
	_check(bad["reach"] == "", "every tile of the maze can be walked to round what stands there%s" % bad["reach"])
	_check(bad["sealed"] == "", "only the store is shut by the packed snow, and all of it%s" % bad["sealed"])
	_check(bad["clear"] == "", "the maze stays clear of every Forge Spark, mites' nest and stash%s" % bad["clear"])
	_check(bad["chest"] == "", "the Den's chest stands in the lair%s" % bad["chest"])
	_check(bad["things"] == "", "everything there is to find lies on every land, each on its own tile, and can be walked to%s" % bad["things"])
	_check(bad["round"] == "", "there is always a way to the knife that treads on no bone%s" % bad["round"])
	_check(bad["deep"] == "", "the lair is a good walk in%s" % bad["deep"])
	_check(bad["loops"] == "", "and the tunnels run round in a loop somewhere%s" % bad["loops"])
	_check(bad["saved"] == "", "a world's save gives the very same maze again, and everything in its place%s" % bad["saved"])
	_built()
	_built_since()


## In a world whose own Forge Spark lies, and whose player built, where the maze would have been cut, it goes round them.
func _built() -> void:
	var g = _land(WORLD)
	var spot: Vector2i = g.den_plan["maze"]["places"]["larder"][0]
	g.free()
	g = _land(WORLD, {"seed": WORLD, "land": WorldGen.GEN, "sparks": {"spots": [[spot.x, spot.y, 0]]}})
	var cut: Array = g.den_plan["maze"]["tiles"]
	_check(not cut.is_empty() and cut.all(func(t): return maxi(absi(t.x - spot.x), absi(t.y - spot.y)) > 4), "it is cut round what an older world has lying in that rock")
	g.free()


## What a player builds, puts down or has fall in there later moves nothing: a wall, a storage chest or a slide's rock
## beside each thing.
func _built_since() -> void:
	var bad := ""
	for seed_value: int in SEEDS.slice(0, 4):
		var g = _land(seed_value)
		var words := _laid(g.den_plan)
		var kept := {"seed": seed_value, "land": WorldGen.GEN, "den_mouth": DenPlan.data(g.den_plan), "den_maze": DenPlan.Maze.data(g.den_plan["maze"])}
		var by: Array = [g.den_plan["chest"]] + (g.den_plan["things"] as Dictionary).values() + (g.den_plan["props"] as Array).map(func(row): return row[0])
		g.free()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var spots: Array = by.map(func(t): return t + d)
			var save := kept.duplicate(true)
			save["built"] = {"pieces": spots.map(func(t): return [t.x, t.y, "wood_wall"])}
			save["stores"] = spots.map(func(t): return {"at": [t.x * TILE + 16.0, t.y * TILE + 16.0], "x": t.x, "y": t.y})
			save["filled"] = spots.map(func(t): return [t.y * LandMap.SIZE + t.x, LandMap.ROCK])
			g = _land(seed_value, JSON.parse_string(JSON.stringify(save)))
			if _laid(g.den_plan) != words:
				bad += " %d" % seed_value
			g.free()
	_check(bad == "", "and nothing in there moves for what is built or falls beside it later%s" % bad)
	# An older world, somebody's hut in the camp: everything is laid clear of it, and stays so when the hut has gone.
	var g = _land(WORLD, {"seed": WORLD, "land": WorldGen.GEN})
	var mid: Rect2i = g.den_plan["mid"]
	var hut := mid.position + mid.size / 2
	g.free()
	g = _land(WORLD, {"seed": WORLD, "land": WorldGen.GEN, "built": {"pieces": [[hut.x, hut.y, "wood_wall"]]}})
	var words := _laid(g.den_plan)
	var clear: bool = not str(g.den_plan["things"]).contains(str(hut)) and (g.den_plan["maze"]["theirs"] as Array).has(hut)
	var kept := {"seed": WORLD, "land": WorldGen.GEN, "den_mouth": DenPlan.data(g.den_plan), "den_maze": DenPlan.Maze.data(g.den_plan["maze"])}
	g.free()
	g = _land(WORLD, JSON.parse_string(JSON.stringify(kept)))
	_check(clear and _laid(g.den_plan) == words, "what stood there before the maze was cut keeps its room, and taking it down moves nothing either")
	g.free()


## Everything that is laid out in the Den, in words.
func _laid(plan: Dictionary) -> String:
	return str(["chest", "things", "ice", "loose", "snow", "props", "marks", "signs", "lamps", "nest"].map(func(k): return plan[k]))


## What else lies nearer to a tile of the maze than it may, in words, or "".
func _nearest_other(g) -> String:
	var others: Array = []               # [what, tile, how far each way must stay rock]
	for s in g.spark_plan["spots"]:
		others.append(["a Spark", s["tile"], 4])
	for n in g.mite_plan:
		others.append(["a nest", n["ore"], Mites.VEIN + 3])
	for s in g.stash_plan:
		others.append(["a stash", s["tile"], 3])
	for t: Vector2i in g.den_plan["wide"]:
		for o in others:
			if maxi(absi(t.x - o[1].x), absi(t.y - o[1].y)) <= int(o[2]):
				return "; %s at %s on %d" % [o[0], o[1], g.world_seed]
	return ""


## Over many lands: whoever digs, searches or is struck at in one of the other places is well away from the leader's lair and
## its pack: nothing nearer than APART to the lair's middle, none of it in the pack's sight, and a way there that keeps as
## far off (the bot, 26 December: in 10 worlds of 10 one lay too near, and the hunt could be gone round unmeant). A land
## with little rock round its Den may keep one of them near, and the hunt goes on there all the same (`_near_her`).
func _apart() -> void:
	var near := {}
	var strikes := {}
	var n := 0
	for seed_value in APART_SEEDS:
		var g = _land(seed_value)
		var plan: Dictionary = g.den_plan
		if (plan["maze"]["places"] as Dictionary).has("lair"):
			n += 1
			var bad := _by_the_lair(g.map, plan)
			if not bad.is_empty():
				near[seed_value] = bad
			var hers := Hunt.places(plan).filter(func(k): return bad.has(k))
			if not hers.is_empty():
				strikes[seed_value] = hers
		g.free()
	print("      of %d lands with a lair, too near it: %s" % [n, str(near)])
	_check(n >= 40, "forty lands and more have a lair to be hunted from (%d)" % n)
	_check(near.size() <= n / 4 and near.values().filter(func(l): return l.size() > 1).size() <= 1, "no place lies too near her lair, but for one on a land with little rock (%d of %d)" % [near.size(), n])
	_check(strikes.size() <= n / 12, "and the places she strikes in hardly ever (%s)" % str(strikes))


func _by_the_lair(m: LandMap, plan: Dictionary) -> Array:
	var lair: Array = plan["rooms"]["lair"]
	var mid := DenThings.middle(lair)
	var off := func(t) -> float: return (Vector2(t) + Vector2(0.5, 0.5)).distance_to(mid)
	var shut := {}
	for t in DenPlan.tiles(plan):
		if off.call(t) < APART:
			shut[t] = true
	var got := _reach(m, plan["mouth"], shut)
	var out: Array = []
	for name in plan["rooms"]:
		var tiles: Array = plan["rooms"][name]
		if name != "lair" and (tiles.any(func(t): return off.call(t) < APART) or not tiles.any(func(t): return got.has(t)) or _seen(m, tiles, lair)):
			out.append(name)
	return out


## Does a hound anywhere in the lair see the middle of any of these tiles?
func _seen(m: LandMap, tiles: Array, lair: Array) -> bool:
	for a: Vector2i in tiles:
		for b: Vector2i in lair:
			if Vector2(a).distance_to(Vector2(b)) * TILE < Pack.SIGHT and range(1, 30).all(func(k):
					var c := Vector2i((Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(k) / 30.0).floor())
					return not LandMap.rocky(m.kind(c.x, c.y))):
				return true
	return false


# --- How it looks --------------------------------------------------------------------------------------------------------

func _look() -> void:
	var book: Dictionary = Art.json("den/rooms.json")["pieces"]
	var older: Dictionary = Art.json("den/den.json")["pieces"]
	var names: Array = ["embers", "scratches", "scratches_few", "beam", "glow", "spill", "collar", "knife", "page", "meat", "purse", "crack_1", "crack_2"]
	for k in 3:
		names.append_array(["caps_%d" % k, "icicles_%d" % k, "broken_%d" % k, "pack_%d" % k, "hole_%d" % k, "rim_%d" % k, "drops_%d" % k, "claw_%d" % k, "tuft_%d" % k])
	for k in 6:
		names.append("loose_%d" % k)
	for k in 8:
		names.append("paw_%d" % k)
	for row in DenThings.DRESS.values():
		for name in row:
			if not name in DenThings.SMALL:
				names.append(name)
	_check(names.all(func(n): return book.has(n) or older.has(n)), "every piece has its picture %s" % str(names.filter(func(n): return not book.has(n) and not older.has(n))))
	_check((DenThings.LIGHT.keys() + ["ice"]).all(func(n): return Art.texture("den/floor_%s.png" % n) != null), "and every place its own floor")
	var g = _game(WORLD)
	await _frames(20)
	var r = g.den.rooms
	_check(r.floors.size() == 10 and r.ice_floor != null, "all ten places of land %d are floored, and the ice" % WORLD)
	_check(LandLight.extra.filter(func(e): return e.get("den") == true).size() == g.den_plan["lamps"].size(), "each with a light of its own")
	var solid: int = r.body.get_child_count()
	_check(solid == g.den_plan["props"].filter(func(row): return row[1] != "embers" and row.size() == 2).size() + g.den_plan["snow"].size(), "what stands there stops you, but for what grows out of a wall (%d)" % solid)
	_check(g.den_plan["props"].all(func(row): return row.size() > 2 or row[1] == "embers" or not g.foes.nav.is_free(row[0])), "and the way-finding goes round it")
	await _floors_lit(g)
	await _end(g)


## Carried into each place at once from far off: no floor shows before its land does, nor in any other light than the
## land's (it lay in full daylight until its corners had been looked at, a few each frame).
func _floors_lit(g) -> void:
	var bare := 0
	var bright := 0
	var shown := 0
	for name: String in ["hall", "pool", "lair"]:
		for at: Vector2 in [_middle(g.den_plan["gap"] + Vector2i(0, 150)), DenThings.middle(g.den_plan["rooms"][name]) * TILE]:
			_stand(g.players[0], at)
			g.land.jumped()
			for n in 90:
				await process_frame
				for f in g.den.rooms.floors.values():
					for part in f.parts:
						if not part.visible:
							continue
						shown += 1
						if g.land.chunks.get(part.key, {}).get("sprite") == null:
							bare += 1
						elif n % 6 == 0 and _too_bright(g, f, part):
							bright += 1
	_check(shown > 0 and bare == 0 and bright == 0, "no floor shows before its land, or in daylight (%d, %d of %d)" % [bare, bright, shown])


func _too_bright(g, f, part) -> bool:
	var chunk := Rect2(Vector2(g.land.chunks[part.key]["at"]) * LandMap.CHUNK * TILE, Vector2.ONE * LandMap.CHUNK * TILE).grow(-1.0)
	for i: int in part.corners:
		var at: Vector2 = f.position + f._points[i]
		if chunk.has_point(at) and f._light[i].get_luminance() > g.land.light_at(at).get_luminance() + 0.15:
			return true
	return false


# --- The thin ice ---------------------------------------------------------------------------------------------------------

func _ice() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var r = g.den.rooms
	var p = g.players[0]
	var t: Vector2i = g.den_plan["things"]["collar"]
	_check(r.ice.has(t), "the collar lies on the ice")
	# Walked over without stopping, nobody falls in.
	var row: Array = r.ice.keys().filter(func(o): return o.y == t.y)
	row.sort()
	_stand(p, _middle(row[0]) - Vector2(40, 0))
	await _frames(4)
	p.input.move = Vector2.RIGHT
	var hp: float = p.hp
	var got := await _until(func(): return p.global_position.x > _middle(row[-1]).x + 20.0, 240)
	p.input.move = Vector2.ZERO
	_check(got >= 0 and p.hp == hp, "straight across in one go, it holds")
	_check(row.any(func(o): return float(r.ice[o]) > 0.0), "but it has cracked behind you")
	await _until(func(): return row.all(func(o): return float(r.ice[o]) == 0.0), 900)
	_stand(p, _middle(t) - Vector2(0, 6))
	var words: Array = g.interactables.filter(func(it): return it["text"] == "Take the collar")
	_check(words.size() == 1 and (_middle(t).y - float(words[0]["lift_for"].call(0))) < p.global_position.y - 30.0, "the words over the collar are clear of whoever stands behind it")
	# Stood on, it gives way.
	_stand(p, _middle(t))
	got = await _until(func(): return p.hp < hp, 120)
	_check(got >= int(Rooms.BREAK * 60.0) - 3 and p.hp < hp - 1.0 and p.hp >= hp - Rooms.COLD, "stood on it gives way (after %d ticks, for %.0f)" % [got, hp - p.hp])
	var at: Vector2i = r._tile(p.global_position + Vector2(0, 14))
	_check(not r.ice.has(at) and g.map.kind(at.x, at.y) == LandMap.FLOOR and g.foes.nav.is_free(at), "and you are out on firm ground at its edge")
	_check(float(r.ice[t]) >= Rooms.BREAK and not r.found.has("collar"), "the hole is there, and the collar beside it still")
	await _frames(20)
	p.hp = 3.0
	_stand(p, _middle(t))
	await _frames(20)
	_check(p.hp > 0.5 and not p.is_down, "it never knocks anybody out (%.0f left)" % p.hp)
	got = await _until(func(): return float(r.ice[t]) == 0.0, 900)
	_check(got >= 0, "and freezes over again")
	await _end(g)


# --- The sleepers ----------------------------------------------------------------------------------------------------------

func _sleepers() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var d = g.den
	var p = g.players[0]
	p.unhurt = true
	d.hunt.done = true
	var mid := int(d.groups["mid"])
	_check(d.plan["nest"] == "nest" and not d.rooms.loose.is_empty(), "the sleepers' place is the nest, with %d tiles of loose bones" % d.rooms.loose.size())
	_stand(p, _middle(d.plan["maze"]["places"]["nest"][0]) + Vector2(-400, 0))
	await _until(func(): return g.foes.packs.has(mid), 200)
	var pack = g.foes.packs[mid]
	await _frames(10)
	_check(pack.members.size() == 2 and pack.members.all(func(e): return e.life == "sleep" and e.wary() < 0.2), "two sleep there, deeper than others do")
	# To the knife, round every bone.
	var bones := {}
	for t in d.rooms.loose:
		bones[t] = true
	var knife: Vector2i = d.plan["things"]["knife"]
	var here := {}
	for t in d.plan["rooms"]["nest"]:
		here[t] = true
	var back := {knife: knife}
	var todo: Array = [knife]
	var door := knife
	while not todo.is_empty():
		var t: Vector2i = todo.pop_front()
		if not here.has(t):
			door = t
			break
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not back.has(t + o) and not bones.has(t + o) and g.foes.nav.is_free(t + o):
				back[t + o] = t
				todo.append(t + o)
	_stand(p, _middle(door))
	await _frames(20)
	var t := door
	while t != knife:
		t = back[t]
		for i in 40:
			var to: Vector2 = _middle(t) - (p.global_position + Vector2(0, 14))
			if to.length() < 5.0:
				break
			p.input.move = to.normalized()
			await physics_frame
	p.input.move = Vector2.ZERO
	await _frames(20)
	_check(not pack.alert, "whoever steps round the bones gets to the knife, and they sleep on")
	_check(_prompt(g, "Take the knife"), "and can take it")
	# A bone.
	var b: Dictionary = d.rooms.loose.values()[0][0]
	_stand(p, b["at"] + Vector2(-20, 0))
	await _frames(3)
	_check(not pack.alert, "standing by a bone wakes nobody")
	p.input.move = Vector2.RIGHT
	await _until(func(): return b["broken"], 30)
	p.input.move = Vector2.ZERO
	await _frames(2)
	_check(b["broken"] and pack.alert, "one underfoot breaks, and they are up")
	await _end(g)


# --- The packed snow --------------------------------------------------------------------------------------------------------

func _snow() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var d = g.den
	var r = d.rooms
	var p = g.players[0]
	var behind: Vector2 = _middle(d.plan["things"]["snow"])
	_check(not r.snow_open and not g.foes.nav.joined(r._tile(behind), d.plan["mouth"]), "the store is shut")
	var front: Vector2 = r.snow_front(_middle(d.plan["mouth"]))
	_check(front != Vector2.INF, "and can be stood before")
	_stand(p, front)
	await _frames(20)
	var way: Vector2 = r.snow_way(front)
	p.input.move = way
	await _frames(40)
	p.input.move = Vector2.ZERO
	_check(not r._snow.has(r._tile(p.global_position + Vector2(0, 14))), "it stops you")
	var x: Dictionary = g.tools.extras.filter(func(e): return e.get("tool") == "pickaxe" and (e["box"] as Rect2).has_point(_middle(d.plan["snow"][0])))[0]
	_check(x["can"].call() and int(x["blows"].call()) == Rooms.SNOW_BLOWS, "a pickaxe can work at it")
	x["strike"].call(0, front, 4.0)
	_check(not r.snow_open and r.snow_hits == 4.0, "not in one blow")
	x["strike"].call(0, front, 4.0)
	_check(r.snow_open and g.foes.nav.joined(r._tile(behind), d.plan["mouth"]) and not x["can"].call(), "but then it is open, for good")
	_stand(p, behind + Vector2(0, 24))
	await _frames(8)
	_check(_prompt(g, "Take what is worth taking"), "what the pack kept can be taken")
	r._take_store(0)
	_check(r.found.has("store") and not _prompt(g, "Take what is worth taking"), "once")
	await _end(g)
	# Nib does it too, for whoever he follows.
	g = _game(WORLD)
	await _frames(8)
	r = g.den.rooms
	var nib = g.den.nib
	for c in nib.caches:
		c["state"] = "dug"
	nib.won = true
	nib.owner_i = 0
	nib.mode = "follow"
	front = r.snow_front(_middle(g.den_plan["mouth"]))
	nib.at = front - r.snow_way(front) * 40.0
	_stand(g.players[0], nib.at)
	var got := await _until(func(): return r.snow_open, 600)
	_check(got > 0, "Nib digs it out by himself (%.1f seconds)" % (got / 60.0))
	await _frames(5)
	_check(nib.mode == "follow", "and comes back to you")
	await _end(g)
	# A land with no store: one heap with it all in it.
	g = _game(38)
	await _frames(8)
	r = g.den.rooms
	_check(not g.den_plan["rooms"].has("store") and r._snow.size() == 1, "with no store it is one heap")
	var coins: int = int(g.loot.purses[0].coins) if "purses" in g.loot else 0
	r.strike_snow(9.0)
	await _frames(90)
	_check(r.found.has("store"), "which gives up what is in it as it falls (%d coins before)" % coins)
	await _end(g)


# --- The adventurer's things ------------------------------------------------------------------------------------------------

func _things() -> void:
	var g = _game(WORLD)
	await _frames(8)
	var d = g.den
	var r = d.rooms
	var p = g.players[0]
	_check(not d.can_lay() and not d.lay_down(0), "nothing to lay beside him yet")
	for row in [["meat", "Take the wrapped meat"], ["purse", "Take the purse"], ["collar", "Take the collar"], ["knife", "Take the knife"], ["page", "Take the page"]]:
		_stand(p, r.at_of(row[0]) + Vector2(0, 6))
		await _frames(6)
		_check(_prompt(g, row[1]) and r._marks[row[0]].visible, "%s: there" % row[1])
		for it in g.interactables:
			if str(it.get("text", "")) == row[1]:
				it["use"].call(0)
		_check(r.found.has(row[0]) and not _prompt(g, row[1]) and not r._marks[row[0]].visible, "and taken once")
	_check(g.tools.bag_of(0).count("meat") == 1 and d.nib.food_of(0) == "meat", "the meat is the pup's kind")
	_check(r.has_all() and not d.can_lay(), "all three found, his remains still have to be searched")
	d.search(0)
	_stand(p, d.remains_at() + Vector2(6, 26))
	await _frames(6)
	_check(_prompt(g, "Lay his things beside him"), "then they can be laid beside him")
	var lay: int = g.loot.drops.lying.size()
	_check(d.lay_down(0) and r.given and g.loot.drops.lying.size() == lay + 1 and Rarity.part_of(str(g.loot.drops.lying[-1]["item"])) != "", "for one more found part")
	_check(not d.lay_down(0) and not _prompt(g, "Lay his things beside him"), "once")
	await _end(g)


# --- The hunt ----------------------------------------------------------------------------------------------------------------

## Whoever is in the place she strikes in next: she comes.
func _come(g, name: String, i := 0) -> bool:
	var feet: Vector2 = g.den.hunt.middle(name) + Vector2(0, 40)
	if not (g.den_plan["rooms"][name] as Array).has(Vector2i((feet / TILE).floor())):
		feet.y -= 40.0                   # (a low one: the camp)
	if Hunt._on_screen(feet, g.den.hunt.middle("lair")):
		return await _come_unseen(g, name, i)
	_stand(g.players[i], feet)
	return await _until(func(): return g.den.hunt.she != null, 240) >= 0


func _hunt() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var h = g.den.hunt
	var p = g.players[0]
	p.unhurt = true
	_check(h.at == ["hall", "larder"] and h._trails.size() == 2 and h._trails.all(func(t): return t.size() > 12), "she strikes in the hall, then in the larder")
	_check(h._trails[0].all(func(n): return not n.visible), "and has left no trail yet")
	_check(await _come(g, "hall"), "whoever comes into the hall is struck at")
	var she = h.she
	_check(she.elite and not she.has_meta("horn") and she.max_hp > 60.0 and is_equal_approx(she.hp, she.max_hp), "by the pack's leader, with all her health")
	_check(g.foes.packs[Hunt.KEY].hunting() and g.fight_near(0), "it is a fight like any other")
	_check(not she._may_howl(), "but she calls nobody")
	# Every way to hurt her stops where she slips off.
	she.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	_check(not she.dead and is_equal_approx(she.hp, she.max_hp * 0.75) and h.stage == 1, "no blow is hard enough to kill her out here: at three quarters she slips off")
	_check(she.fleeing and she.immune, "and nothing touches her any more")
	she.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	she._apply_damage(9999.0, false, Color.WHITE)
	she.apply_burn(500.0, 3.0)
	she._die()
	await _frames(6)
	_check(is_instance_valid(she) and not she.dead and is_equal_approx(she.hp, she.max_hp * 0.75), "no second blow, no fire and no Execution")
	_check(not g.loot.drops.has(Hunt.PIECE), "she leaves nothing behind but blood")
	_check(h._trails[0].all(func(n): return n.visible) and h._trails[1].all(func(n): return not n.visible), "which leads to where she waits next")
	var got := await _until(func(): return h.she == null, 400)
	_check(got >= 0 and not g.foes.packs.has(Hunt.KEY), "and is gone (%.1f seconds)" % (got / 60.0))
	_check(not await _come(g, "hall"), "she does not strike in the same place again")
	_check(await _come(g, "larder"), "but in the larder")
	she = h.she
	_check(is_equal_approx(she.hp, she.max_hp * 0.75), "with the health she got away with")
	she.apply_burn(500.0, 3.0)
	await _until(func(): return h.stage == 2, 60)
	_check(h.stage == 2 and is_equal_approx(she.hp, she.max_hp * 0.5), "burning, she slips off at a half")
	await _until(func(): return h.she == null, 400)
	# Her lair.
	_stand(p, h.middle("lair") + Vector2(0, 70))
	await _until(func(): return h._lair_pack() != null, 200)
	await _frames(5)
	var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
	_check(real.size() == 1 and real[0].hp <= real[0].max_hp * 0.5 + 1.0 and h._lair_pack().members.size() == 4, "in her lair she has that half left, and her three (%s, %d)" % [real.map(func(e): return e.hp), h._lair_pack().members.size()])
	real[0].take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	await _frames(5)
	_check(h.done and g.loot.drops.has(Hunt.PIECE), "there she dies, and leaves the horn's mouthpiece")
	_check(h._trails.all(func(t): return t.all(func(n): return not n.visible)) and h.health_left() == 1.0, "and the hunt is over in this world for good")
	h.stage = 0
	_check(not await _come(g, "hall"), "whoever comes back is not hunted")
	await _end(g)


## Lands where something lies near her lair: nothing done in any other place wakes her pack, both strikes come and last
## until she slips off, whatever her pack hears, and then she is in her lair with the half that is left.
func _near_her() -> void:
	for s: int in [10, 424242, 20, 27, 33, 46]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		var words := "land %d (%s): " % [s, str(h.at)]
		var woke := ""
		h.rest = INF                      # (she waits, so that every place can be stood in first)
		for name in g.den_plan["rooms"]:
			if name != "lair" and name != g.den_plan["nest"]:
				_stand(p, _middle(_nearest_to(g.den_plan["rooms"][name], h.middle("lair") / TILE)))
				await _until(func(): return h._lair_pack() != null, 120)
				await _frames(60)
				if h._lair_pack() != null and h._lair_pack().alert:
					woke += " " + name
		_check(h._lair_pack() != null and woke == "", words + "her pack hears nobody who works in another place%s" % woke)
		h.rest = 0.0
		for k in h.at.size():
			_check(await _come(g, h.at[k]), words + "she comes at whoever is in the %s" % h.at[k])
			_check(is_equal_approx(h.she.hp, 75.0 * Hunt.MORE * (1.0 - 0.25 * k)), "with so much health (%.0f)" % h.she.hp)
			if h._lair_pack() != null:   # (hers may be too far off to be on the land)
				h._lair_pack().wake(h._lair_pack().members[0])
			for blow in 40:
				if h.stage > k or h.she == null:
					break
				h.she.take_hit(9.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
				await _frames(10)
			_check(h.stage == k + 1, "and stays until she has had enough, her pack awake or not")
			await _until(func(): return h.she == null and (h._lair_pack() == null or not h._lair_pack().alert), 500)
		_stand(p, h.middle("lair"))
		await _until(func(): return h._lair_pack() != null and h._lair_pack().alert, 120)
		var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
		_check(h._lair_pack().alert and h._lair_pack().inside.size.x == 0.0 and real.size() == 1 and real[0].hp <= real[0].max_hp * (1.0 - 0.25 * h.at.size()) + 0.1 and is_equal_approx(real[0].max_hp, 75.0), "then she is in her lair, with what they left her of what she always had there")
		await _end(g)


func _nearest_to(tiles: Array, at: Vector2) -> Vector2i:
	var best: Vector2i = tiles[0]
	for t: Vector2i in tiles:
		if Vector2(t).distance_to(at) < Vector2(best).distance_to(at):
			best = t
	return best


## Every white leader there is on the land: the one that hunts, and the one in the lair.
func _leaders(g) -> Array:
	var out := get_nodes_in_group("enemies").filter(func(e): return e.has_meta("horn") and not e.dead and not e.is_queued_for_deletion() and e.pack == g.den.hunt._lair_pack())
	if is_instance_valid(g.den.hunt.she) and not g.den.hunt.she.is_queued_for_deletion():
		out.append(g.den.hunt.she)
	return out


## Walks somebody at a player's pace, or stands them still (`way` empty), until `done` or for so many ticks. What was
## wrong on the way, in words: two leaders at once, or one that was suddenly on somebody's screen, or off it (but faded away).
func _watch_her(g, i: int, way: PackedVector2Array, done: Callable, most: int) -> String:
	var bad := ""
	var last = null                      # where the one on the screen was, if there was one
	var there := 1.0                     # and how much of her was to be seen
	var k := 1                           # (the first is where they stand)
	for tick in most:
		if done.call():
			break
		if k < way.size():
			var p = g.players[i]
			var feet: Vector2 = p.global_position + Vector2(0, 14)
			p.input.move = (way[k] - feet).normalized()
			k += int(feet.distance_to(way[k]) < 14.0)
		await physics_frame
		var all := _leaders(g)
		if all.size() > 1 and not bad.contains("two"):
			bad += " two of her %.0f and %.0f away;" % [all[0].global_position.distance_to(g.players[i].global_position), all[1].global_position.distance_to(g.players[i].global_position)]
		var seen := all.filter(func(e): return Rect2(-Hunt.VIEW * 0.5, Hunt.VIEW).has_point(e.global_position - g.players[i].global_position))
		var at = seen[0].global_position if not seen.is_empty() else null
		var inner := Rect2(-Hunt.VIEW * 0.5, Hunt.VIEW).grow(-40.0)
		if at != null and last != null and at.distance_to(last) > 48.0:
			bad += " a leap of %.0f;" % at.distance_to(last)
		elif at == null and last != null and inner.has_point(last - g.players[i].global_position) and there > 0.1:
			bad += " gone from sight;"
		elif at != null and last == null and tick > 0 and inner.has_point(at - g.players[i].global_position) and g.den.hunt.she == null:
			bad += " there from nowhere;"
		last = at
		there = seen[0].modulate.a if not seen.is_empty() else 1.0
	g.players[i].input.move = Vector2.ZERO
	return bad


func _walk(g, i: int, to: Vector2) -> PackedVector2Array:
	return g.foes.nav.path(g.players[i].global_position + Vector2(0, 14), to)


## In her lair, alone, with what she carries and the health the strikes have left her.
func _back_in_bed(g, share: float) -> bool:
	var all := _leaders(g)
	return g.den.hunt.she == null and all.size() == 1 and all[0].has_meta("horn") and g.den.hunt._lair_pack().members.size() == 4 and absf(all[0].hp - all[0].max_hp * share) < 1.0


## Never two of her (the bot, 26 December: on these two lands both could be on one screen).
func _one() -> void:
	for s: int in [20, 46, 2, 7]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		var words := "land %d (%s): " % [s, str(h.at)]
		_check(h.at.size() == (1 if s == 20 and form == WorldGen.FIRST else 2) and h.at.all(func(n): return Hunt._seen_from(g.den_plan["rooms"][n], h.middle("lair") / TILE) <= Hunt.HARDLY), words + "her bed is out of sight from wherever she strikes, and a few steps round it")
		var bed: Vector2 = h.middle("lair")
		# Chased from the first place into her lair, with a wound that is no strike yet.
		_check(await _come_unseen(g, h.at[0]), "she comes")
		h.she.take_hit(22.5, Vector2.RIGHT, 0.0, false, Color.WHITE)
		var bad := await _watch_her(g, 0, _walk(g, 0, bed + Vector2(0, 30)), func(): return h.she == null and h._in_lair(), 2400)
		_check(bad == "" and h.stage == 0, words + "chased into her lair, nobody ever sees two of her or sees her vanish%s" % bad)
		bad = await _watch_her(g, 0, [], func(): return false, 60)
		_check(bad == "" and _back_in_bed(g, 0.9) and h._lair_pack().alert, "and it is the leader who has run in, hurt as she was, and fights there%s" % bad)
		# Away again, and both strikes, each followed to her bed.
		_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
		await _until(func(): return h._lair_pack() == null or not h._lair_pack().alert, 900)
		_check(h.health_left() == 1.0, "once nobody is in the Den she is whole again")
		for k in h.at.size():
			h.rest = 0.0
			_check(await _come_unseen(g, h.at[k]), "she comes at whoever is in the %s" % h.at[k])
			_check(_leaders(g) == [h.she], "and is nowhere else")
			h.she.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
			_check(h.stage == k + 1, "she slips off")
			h.rest = INF
			var last: bool = k == h.at.size() - 1
			var after: Vector2 = bed + Vector2(0, 30) if last else h.middle(h.at[k + 1])
			bad = await _watch_her(g, 0, _walk(g, 0, after), func(): return h.she == null and (not last or h._in_lair()), 2400)
			_check(bad == "", words + "followed after strike %d there is only ever one of her%s" % [k + 1, bad])
			await _frames(2)
			_check(h._lair_pack() == null or _back_in_bed(g, 1.0 - 0.25 * (k + 1)), "and she is in her bed again, with what health she has left (%s, her pack %d)" % [str(_leaders(g).map(func(e): return [e.hp, e.get_meta("horn")])), h._lair_pack().members.size() if h._lair_pack() != null else -1])
		await _end(g)
	await _always_back()


## A strike fought to its end by somebody who steps about, from the side of the place that is nearest her bed: 13 blows,
## one a second. After it the player stands where they are, or goes after her as fast as they can.
func _fight() -> void:
	for s: int in [20, 46, 2, 7]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		for k in h.at.size():
			var words := "land %d, the %s: " % [s, h.at[k]]
			var tiles: Array = (g.den_plan["rooms"][h.at[k]] as Array).filter(func(t): return g.foes.nav.is_free(t))
			var from := _middle(_nearest_to(tiles, h.middle("lair") / TILE))
			_stand(p, from)
			h.rest = 0.0
			await _until(func(): return h.she != null, 240)
			var home := h.she == null
			for tick in 900:
				if home or h.stage > k or h.she == null:
					break
				home = h.she.homing
				var to := from + Vector2.from_angle(float(tick) / 40.0) * 100.0      # (round and round, three tiles off)
				p.input.move = (to - p.global_position).limit_length(1.0)
				if tick % 60 == 59:
					h.she.take_hit(h.she.max_hp * 0.25 / 12.5, Vector2.RIGHT, 0.0, false, Color.WHITE)
				await physics_frame
			p.input.move = Vector2.ZERO
			_check(not home and h.stage == k + 1, words + "fought to its end, whoever steps about")
			var bad: String = await _watch_her(g, 0, PackedVector2Array(), func(): return h.she == null, 600)
			_check(bad == "" and h.she == null, words + "and whoever stands and looks after her sees her run out of sight%s" % bad)
		await _end(g)


## Which places she strikes in on many lands.
func _where_on_lands() -> void:
	var got := {0: 0, 1: 0, 2: 0}
	var poor: Array = []
	for s in range(1, 47):
		var g = _land(s)
		var at: Array = Hunt.places(g.den_plan) if g.den_plan.get("ok", false) == true else []
		got[at.size()] += 1
		if not at.is_empty():
			var lair: Vector2 = Hunt.DenThings.middle(g.den_plan["rooms"]["lair"])
			if at.any(func(n): return Hunt._seen_from(g.den_plan["rooms"][n], lair) > Hunt.HARDLY):
				poor.append(s)
			print("    land %d: %s" % [s, ", ".join(at)])
		g.free()
	_check(int(got[2]) >= 36 and poor.size() <= 2 and int(got[0]) <= 4, "of 46 lands %d have two strikes, %d one and %d none; her bed is near on %s" % [got[2], got[1], got[0], str(poor)])


## Whoever stands in a place so that her bed is not in sight: she comes.
func _come_unseen(g, name: String, i := 0) -> bool:
	for t: Vector2i in g.den_plan["rooms"][name]:
		if not Hunt._on_screen(_middle(t), g.den.hunt.middle("lair")) and g.foes.nav.is_free(t):
			_stand(g.players[i], _middle(t))
			g.den.hunt.rest = 0.0
			if await _until(func(): return g.den.hunt.she != null, 240) >= 0:
				return true
	return false


## Whatever becomes of the hunt, she is in her lair afterwards with the horn's mouthpiece.
func _always_back() -> void:
	var g = _game(WORLD, 2, true)
	await _frames(8)
	var h = g.den.hunt
	for p in g.players:
		p.unhurt = true
	var see_her := func() -> bool:       # (whoever goes and looks finds her)
		for p in g.players:
			p.is_down = false
			_stand(p, h.middle("lair") + Vector2(0, 40))
		await _until(func(): return h.she == null and h._lair_pack() != null and h._lair_pack().members.size() == 4, 900)
		await _frames(3)
		var there := _back_in_bed(g, h.health_left())
		for p in g.players:
			_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
		await _until(func(): return h._lair_pack() == null or not h._lair_pack().alert, 900)
		h.rest = 0.0
		return there
	for way in ["left", "fell", "saved", "alone", "off", "asleep"]:
		_stand(g.players[1], h.middle("hall") + Vector2(20, 40))
		_check(await _come_unseen(g, "hall"), "(%s) she comes" % way)
		h.she.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		match way:
			"left":
				for p in g.players:
					_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
				await _until(func(): return h.she == null, 900)
			"fell":
				for p in g.players:
					p.is_down = true
				await _until(func(): return h.she == null, 900)
			"saved":
				var data: Dictionary = JSON.parse_string(JSON.stringify(g.den.world_data()))
				g.den.set_world_data(data)
				await _frames(30)
			"alone":                     # (a friend who drops leaves the game's list)
				g.players[1].is_down = true
				_stand(g.players[1], g.den.mouth_foot() + Vector2(0, 2500))
				await _frames(60)
			"off":                       # (everything of hers taken off the land under the hunt)
				h.she.queue_free()
				await _frames(3)
			"asleep":
				if h._lair_pack() != null:
					g.foes._sleep(int(g.den.groups["deep"]))
				await _frames(3)
		_check(await see_her.call(), "(%s) and is in her lair again, whole, with the mouthpiece" % way)
	# She is out hunting when the world is saved and opened again.
	await _come_unseen(g, "hall")
	var kept: Dictionary = {"seed": WORLD, "land": WorldGen.GEN, "den_maze": DenPlan.Maze.data(g.den_plan["maze"]), "den_mouth": DenPlan.data(g.den_plan)}
	kept.merge(JSON.parse_string(JSON.stringify(g.den.world_data())))
	await _end(g)
	g = _game(WORLD, 1, true, kept)
	await _frames(8)
	h = g.den.hunt
	g.players[0].unhurt = true
	_stand(g.players[0], h.middle("lair") + Vector2(0, 40))
	await _until(func(): return h._lair_pack() != null and h._lair_pack().members.size() == 4, 300)
	_check(_back_in_bed(g, 1.0), "a world left while she hunted has her in her lair")
	var her = _leaders(g)[0]
	her.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	await _frames(5)
	_check(g.loot.drops.has(Hunt.PIECE) and _leaders(g).is_empty(), "and killed there she leaves it, and is not put back")
	await _end(g)


## Leaving her, falling, and going round her.
func _left() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var h = g.den.hunt
	var p = g.players[0]
	p.unhurt = true
	await _come(g, "hall")
	h.she.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
	var got := await _until(func(): return h.she == null, 900)
	_check(got >= 0 and h.stage == 0 and h.rest > 0.0, "whoever gets clean away from her has the whole of it before them still")
	h.rest = 0.0
	_check(await _come(g, "hall"), "she tries again")
	p.is_down = true
	got = await _until(func(): return h.she == null, 900)
	_check(got >= 0 and h.stage == 0, "and again after everybody fell")
	p.is_down = false
	h.rest = 0.0
	_stand(p, h.middle("lair") + Vector2(0, 70))
	await _until(func(): return h._lair_pack() != null, 200)
	await _frames(20)
	var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
	_check(real.size() == 1 and is_equal_approx(real[0].hp, real[0].max_hp), "straight into her lair, she is there with all her health")
	h._lair_pack().wake()
	_check(not await _come(g, "hall") or not h._lair_pack().alert, "and never in two places")
	await _end(g)
	# A land where she keeps to the first tunnels: nobody is hunted.
	g = _game(24, 1, true)
	await _frames(8)
	_check(g.den.ok() and g.den.hunt.at.is_empty() and g.den.hunt.over(), "where there is no room for a maze there is no hunt")
	await _end(g)
	for s in [10, 20]:
		g = _game(s, 1, true)
		await _frames(8)
		g.players[0].unhurt = true
		var ok: bool = await _come(g, g.den.hunt.at[0])
		_check(ok and not g.den.hunt.she.fleeing, "land %d, with less room, has its hunt too (%s)" % [s, str(g.den.hunt.at)])
		await _end(g)


# --- Two players --------------------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, true)
	await _frames(8)
	var h = g.den.hunt
	var r = g.den.rooms
	for p in g.players:
		p.unhurt = true
	_stand(g.players[0], g.den.mouth_foot() + Vector2(0, 60))
	_check(await _come(g, "hall", 1), "player two alone in the hall is struck at")
	_stand(g.players[0], h.middle("hall"))
	g.players[1].is_down = true
	await _frames(30)
	_check(h.she != null and h.she.target == g.players[0], "with one of them down she turns to the other")
	g.players[1].is_down = false
	h.she.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(h.stage == 1, "and slips off from both")
	r.take("collar", 0)
	r.take("knife", 1)
	r.take("page", 1)
	g.den.search(1)
	_check(g.den.can_lay() and g.den.lay_down(0) and not g.den.lay_down(1), "what either found counts for both, once")
	var t: Vector2i = g.den_plan["things"]["collar"]
	g.players[0].unhurt = false
	g.players[1].unhurt = false
	var hp: float = g.players[1].hp
	r.ice[t] = Rooms.BREAK + 0.1
	_stand(g.players[1], _middle(t))
	await _frames(3)
	_check(g.players[1].hp < hp and g.players[0].hp == g.players[0].max_hp, "a hole one of them made is a hole for the other")
	var state: Array = g.den.net_state()
	_check(not str(state).contains("Object") and state.all(func(v): return not v is Dictionary), "what is compared online is plain values (%d)" % state.size())
	await _end(g)


# --- The save -----------------------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var h = g.den.hunt
	g.den.rooms.take("collar", 0)
	g.den.rooms.take("purse", 0)
	g.den.rooms.open_snow()
	h.stage = 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	_check(data["den"]["rooms"] == {"found": ["collar", "purse"], "given": false, "snow": true} and int(data["den"]["hunt"]["stage"]) == 1, "the save says what was found, dug out and fought")
	var hands: Dictionary = g.tools.hand_data(0).duplicate(true)
	await _end(g)
	g = _game(WORLD, 1, true, data, hands)
	await _frames(8)
	h = g.den.hunt
	var r = g.den.rooms
	_check(r.found.keys() == ["collar", "purse"] and not r._marks["collar"].visible and r._marks["knife"].visible, "opened again, what was taken is gone and the rest lies there")
	_check(r.snow_open and g.foes.nav.joined(r._tile(_middle(g.den_plan["things"]["snow"])), g.den_plan["mouth"]), "the store is open")
	_check(h.stage == 1 and h._trails[0].all(func(n): return n.visible) and h.health_left() == 0.75, "and the leader is where she was, with her blood on the ground")
	await _end(g)
	# Worlds from before.
	g = _game(WORLD, 1, true, {"seed": WORLD, "land": WorldGen.GEN, "den": {"searched": true, "nib": {"won": true, "caches": []}}})
	await _frames(8)
	_check(g.den.searched and g.den.hunt.stage == 0 and not g.den.hunt.done and g.den.rooms.found.is_empty(), "a world from before the maze has all of it to do")
	_check(g._world_now().get("den_maze") is Dictionary, "and keeps its maze from now on")
	g.tools.bag_of(0).put_back(Hunt.PIECE)
	g.den.arrive()
	_check(g.den.hunt.done and g.den.hunt.over(), "but nobody is hunted who has the mouthpiece already")
	await _end(g)
	g = _game(WORLD, 1, false, {"seed": WORLD, "land": WorldGen.GEN, "den_maze": {"places": 4, "ways": [], "steps": "x"}, "den": {"rooms": {"found": 7, "given": "yes", "snow": 1}, "hunt": {"stage": 99, "done": "no"}}})
	await _frames(8)
	_check(g.den.ok() and g.den.rooms.found.is_empty() and not g.den.rooms.given and not g.den.hunt.done and g.den.hunt.stage <= 2, "a damaged save breaks nothing")
	await _end(g)
