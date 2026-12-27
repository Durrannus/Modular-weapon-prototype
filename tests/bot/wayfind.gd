extends SceneTree
## FINDING THE WAY WITH THE MAP HIDDEN (planning, 26 December 2026, for the smaller Highlands of 168: "walking to each
## named place with the map hidden, to see if paths and signs alone get a player there ... how often it takes a wrong
## turn, how long it goes with nothing new on screen, and whether it finds each place").
##
## The land is laid as the game lays it (Highlands begin + lay_land, no window), then a walker sets out from the cave
## mouth for each named place in turn, knowing only what has been on its screen (32 x 18 tiles round it, the game's
## 640 x 360 dots at 1.6 world units a dot) and the place's name, not where it is:
##   - it sees the place: it walks there (found);
##   - a sign it has seen points to the place (any map thing whose name has "sign" in it and a "to" {place: way}; none
##     on the land before 168): it keeps to that way at every fork;
##   - else it follows the paths (PATH tiles it has seen). Where the path ahead splits it picks a way it has not been
##     ("straight": the one that turns least; "random": any, by its own dice), and comes back to an untried way when a
##     path ends or runs only where it has been;
##   - with no path left untried it wanders off the paths to the nearest edge of what it has seen.
## A fork is a WRONG TURN when the way taken is more than SLACK steps longer to the place than the best way there. NOTHING
## NEW is the time since a new landmark (a lantern, cairn, standing stone, barrel, heap, bones, post, station, sign), a
## named place or a fork last came on screen. Time is walking time at the player's MOVE_SPEED.
##
##   godot --headless --path . -s tests/bot/wayfind.gd -- seeds=424242,3 [trials=5] [limit=600] [places=den,quarry] [out=DIR]
## Prints a table and writes DIR/wayfind.json.

const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")

const HALF_W := 16               # the screen round the walker, in tiles (640 x 360 dots x 1.6 / 32)
const HALF_H := 9
const TILE_S := 32.0 / 220.0     # seconds to walk a tile at player.gd MOVE_SPEED
const RING := 5                  # the way ahead is read this many tiles out
const SLACK := 4                 # a fork's way is wrong when it is more steps than this longer than the best
const COVER := 2                 # tiles round each step counted as been there
const COMMON := ["boulder", "pine", "bracken", "rowan", "juniper", "gorse", "reeds", "cotton", "stump"]
const NAMES := {"quarry": "Old Quarry", "watchpost": "Keeper's Watchpost", "roost": "Slinger Roost", "den": "Hound Den",
	"cairns": "Cairn Field", "gorge": "Echo Gorge", "fault": "The Fault", "scrapyard": "Rattlecrown's Scrapyard"}

var map: LandMap
var nav: Nav
var N := 0
var free := PackedByteArray()    # 1 where a body can stand
var on_path := PackedByteArray() # 1 on a path tile
var marks := {}                  # tile index -> what is there ("lantern", "sign", ...)
var signs := {}                  # tile index -> {place: Vector2 way}: the signposts (read only from beside them)
var themed := {}                 # tile -> the thing's name, for every thing that is one of some place's trail signs (168)
const READ := 2                  # tiles from a post at which its words can be read (waymarks.gd NEAR 62 units)
const POST_FOR := 16             # tiles a post's way is kept to after reading it
const SIGN_FOR := 25             # tiles the way from one trail sign to the next is kept to after it
var rng := RandomNumberGenerator.new()
var TRACE := false
var EXACT := false               # exact=1: a trail sign is taken only where it is this place's own (map.signs), not by its kind
## How each trial picks: "straight" (least turn), "random" (its dice), "compass" (told only which way the place lies, as
## a sign at the cave would: the yardstick for what a good sign does).
var HOWS: Array = ["straight", "random", "random", "random", "compass"]


func _init() -> void:
	var args := {"seeds": "424242", "trials": "5", "limit": "600", "places": "", "out": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var report := {"worlds": []}
	TRACE = args.has("trace")
	EXACT = str(args.get("exact", "0")) == "1"
	if args.has("hows"):
		HOWS = Array(str(args["hows"]).split(","))
	for s in str(args["seeds"]).split(","):
		report["worlds"].append(_world(int(s), int(args["trials"]), float(args["limit"]), str(args["places"])))
	if str(args["out"]) != "":
		DirAccess.make_dir_recursive_absolute(str(args["out"]))
		var f := FileAccess.open(str(args["out"]).path_join("wayfind.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(report, " "))
	quit()


func _world(seed_value: int, trials: int, limit: float, only: String) -> Dictionary:
	var g = Highlands.new()
	g.world_seed = seed_value
	g.world_save = {}
	g.begin()
	g.lay_land()
	map = g.map
	nav = Nav.new()
	nav.setup(map)
	N = int(sqrt(float(map.kinds.size())))
	free.resize(N * N)
	on_path.resize(N * N)
	for y in N:
		for x in N:
			free[y * N + x] = 1 if nav.is_free(Vector2i(x, y)) else 0
			on_path[y * N + x] = 1 if map.kind(x, y) in [LandMap.PATH, LandMap.YARD] and free[y * N + x] == 1 else 0
	marks.clear()
	signs.clear()
	themed.clear()
	var theme := {}
	for k in WorldGen.SIGNS:
		for n in _kinds(k):
			theme[n] = true
	for t in map.things:
		if theme.has(str(t["n"])):
			themed[Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)] = str(t["n"])
	for t in map.things:
		var n := str(t["n"]).rstrip("0123456789_")
		if n in COMMON:
			continue
		var tile := Vector2i(int(t["x"]) / 16, int(t["y"]) / 16)
		marks[tile.y * N + tile.x] = n
		if n.contains("sign") and t.get("to") is Dictionary:
			signs[tile.y * N + tile.x] = t["to"]
	var home: Vector2i = nav.nearest_free(map.mouth + Vector2i(0, 1), 4)
	var out := {"seed": seed_value, "paths": on_path.count(1), "signs": signs.size(), "places": []}
	print("WORLD %d: %d path tiles, %d signs; from the cave mouth %s" % [seed_value, on_path.count(1), signs.size(), str(home)])
	for name in NAMES:
		if not map.sites.has(name) or (only != "" and not only.split(",").has(name)):
			continue
		var at: Vector2 = map.sites[name]["at"]
		var goal: Vector2i = nav.nearest_free(Vector2i(floori(at.x), floori(at.y)), 6)
		var dist := _dist_from(goal)
		var best: int = dist[home.y * N + home.x]
		var row := {"place": name, "shortest_s": snappedf(best * TILE_S, 0.1), "trials": []}
		if best < 0:
			row["unreachable"] = true
			out["places"].append(row)
			print("  %-26s cannot be walked to from the cave" % NAMES[name])
			continue
		var hows: Array = HOWS
		for k in trials:
			rng.seed = hash([seed_value, name, k])
			row["trials"].append(_walk(home, Vector2i(floori(at.x), floori(at.y)), goal, name, dist, hows[k % hows.size()], limit))
		var found: Array = row["trials"].filter(func(r): return r["found"])
		var line := "  %-26s shortest %4.0f s | found %d of %d" % [NAMES[name], best * TILE_S, found.size(), trials]
		if not found.is_empty():
			var times: Array = found.map(func(r): return r["time"])
			times.sort()
			line += " in %.0f s (middle), %.0f-%.0f s" % [times[times.size() / 2], times[0], times[-1]]
		var wrong: Array = row["trials"].map(func(r): return "%d/%d" % [r["wrong"], r["forks"]])
		var quiet: Array = row["trials"].map(func(r): return "%.0f" % r["quiet_most"])
		line += " | wrong turns %s | longest with nothing new %s s | off the paths %s s" % [", ".join(wrong), ", ".join(quiet), ", ".join(row["trials"].map(func(r): return "%.0f" % r["off_path"]))]
		line += " | posts read/naming it %s | trail signs followed (another's) %s" % [", ".join(row["trials"].map(func(r): return "%d/%d" % [r["posts"], r["post_said"]])), ", ".join(row["trials"].map(func(r): return "%d (%d)" % [r["trail"], r["misled"]]))]
		print(line)
		out["places"].append(row)
	g.free()
	return out


## Steps to the goal from every tile (-1: no way).
func _dist_from(goal: Vector2i) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(N * N)
	d.fill(-1)
	var q := PackedInt32Array([goal.y * N + goal.x])
	d[q[0]] = 0
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		var cx := c % N
		var cy := c / N
		for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = cx + o[0]
			var ny: int = cy + o[1]
			if nx < 0 or ny < 0 or nx >= N or ny >= N:
				continue
			var n := ny * N + nx
			if d[n] < 0 and free[n] == 1:
				d[n] = d[c] + 1
				q.append(n)
	return d


## One walk. Returns {found, time, walked, forks, wrong, quiet_most, off_path, backs}.
func _walk(home: Vector2i, place: Vector2i, goal: Vector2i, name: String, dist: PackedInt32Array, how: String, limit: float) -> Dictionary:
	var w := {"seen": PackedByteArray(), "been": PackedByteArray(), "at": home, "time": 0.0, "last_new": 0.0, "quiet_most": 0.0,
		"off_path": 0.0, "forks": 0, "wrong": 0, "backs": 0, "walked": 0, "untried": [], "heading": Vector2.ZERO, "found": false,
		"tried": {}, "came": Vector2.ZERO, "wrong_at": [], "read": {}, "passed": {}, "posts": 0, "post_said": 0,
		"post_until": -1, "post_way": Vector2.ZERO, "post_aim": Vector2i(-1, -1), "trail": 0, "misled": 0, "last_sign": home, "aim_sign": Vector2i(-1, -1)}
	w["seen"].resize(N * N)
	w["been"].resize(N * N)
	if how == "compass":
		w["heading"] = Vector2(place - home).normalized()
	_look(w, place)
	var said := 0.0
	while w["time"] < limit and not w["found"]:
		if TRACE and w["time"] >= said:
			said += 30.0
			print("    %.0f s at %s, %d steps from it, on path %s, forks %d, untried %d" % [w["time"], str(w["at"]), dist[w["at"].y * N + w["at"].x], on_path[w["at"].y * N + w["at"].x], w["forks"], w["untried"].size()])
		if _sees(w, place):
			var way := _route(w, w["at"], goal, true)
			if way.is_empty():
				way = _route(w, w["at"], goal, false)
			for t: Vector2i in way:
				w["at"] = t
				w["time"] += TILE_S
				w["walked"] += 1
			w["found"] = dist[w["at"].y * N + w["at"].x] <= 3
			if TRACE:
				print("    sees it at %.0f s; found %s" % [w["time"], w["found"]])
			break
		if how == "compass":
			w["heading"] = Vector2(place - w["at"]).normalized()
			if absf(angle_difference(w["heading"].angle(), w.get("explore", w["heading"]).angle())) > PI / 4:
				w["explore"] = Vector2.ZERO
		if how != "compass":
			var post := _post_seen(w)
			if post >= 0:                     # a signpost on screen not yet read: walk up to it and read it
				w["read"][post] = true
				w["posts"] += 1
				var by: Vector2i = nav.nearest_free(Vector2i(post % N, post / N) + Vector2i(0, 1), READ)
				var to_post := _route(w, w["at"], by, true)
				if to_post.is_empty() and w["at"] != by:
					to_post = _route(w, w["at"], by, false)     # (beyond what has been seen yet: still walked up to)
				_go(w, to_post, place, false)
				var there: bool = Vector2(w["at"] - by).length() <= READ
				if TRACE:
					print("    reads the post at %s (stands at %s%s): %s" % [str(Vector2i(post % N, post / N)), str(w["at"]), "" if there else ", too far: unread", str(signs[post])])
				if there and (signs[post] as Dictionary).has(name):
					w["post_said"] += 1
					w["post_way"] = (signs[post][name] as Vector2).normalized()
					w["post_until"] = int(w["walked"]) + POST_FOR
					# (the arrow points at where its way is POST_LOOKS tiles on: that spot is walked to, then the path kept)
					var aim: Vector2i = Vector2i(post % N, post / N) + Vector2i((w["post_way"] as Vector2) * WorldGen.POST_LOOKS)
					w["post_aim"] = _path_near(aim)
				continue
			var mark := _trail_sign(w, name)
			if mark.x >= 0:                   # one of the place's own trail signs on screen, ahead: the path toward it is kept to
				if mark != w["aim_sign"]:
					if (w["aim_sign"] as Vector2i).x >= 0:
						w["passed"][w["aim_sign"]] = true     # (the one headed for before is behind now, reached or not)
					w["aim_sign"] = mark
					w["trail"] += 1
					if map.signs.get(mark, "") != name:
						w["misled"] += 1
					if TRACE:
						print("    heads for the sign at %s (%s, its own: %s) from %s" % [str(mark), themed[mark], map.signs.get(mark, "") == name, str(w["at"])])
				w["heading"] = Vector2(mark - w["at"]).normalized()
			else:
				w["heading"] = w["post_way"] if int(w["walked"]) < int(w["post_until"]) else Vector2.ZERO
		var opts := _ahead(w)
		if w["heading"] != Vector2.ZERO:      # told the way: a path that leads off it is left
			opts = opts.filter(func(o): return absf(angle_difference(o["angle"], (w["heading"] as Vector2).angle())) < PI * 0.5)
		if opts.size() >= 2:
			w["forks"] += 1
			w["last_new"] = w["time"]
			var pick: Dictionary = _choose(w, opts, how)
			var best := 1 << 30
			for o in opts:
				best = mini(best, dist[o["tile"].y * N + o["tile"].x])
			if dist[pick["tile"].y * N + pick["tile"].x] > best + SLACK:
				w["wrong"] += 1
				w["wrong_at"].append([w["at"].x, w["at"].y])
			for o in opts:
				if o != pick:
					w["untried"].append(o["tile"])
			_go(w, _route(w, w["at"], pick["tile"], true), place, false)
		elif opts.size() == 1:
			w["explore"] = Vector2.ZERO
			_go(w, _route(w, w["at"], opts[0]["tile"], true), place, false)
		else:
			if w["heading"] != Vector2.ZERO:      # told the way and the path ends: on that way over open ground first
				var on := _far_along(w, w["heading"])
				if on.size() >= 4:
					_go(w, on, place, true)
					continue
			var back := _untried(w)
			if back != Vector2i(-1, -1):
				w["backs"] += 1
				_go(w, _route(w, w["at"], back, false), place, false)
				continue
			var way := _explore(w, how)
			if way.is_empty():
				break
			_go(w, way, place, true)
	return {"found": w["found"], "how": how, "time": snappedf(w["time"], 0.1), "walked": w["walked"], "forks": w["forks"],
		"wrong": w["wrong"], "wrong_at": w["wrong_at"], "quiet_most": snappedf(maxf(w["quiet_most"], w["time"] - w["last_new"]), 0.1),
		"off_path": snappedf(w["off_path"], 0.1), "backs": w["backs"], "posts": w["posts"], "post_said": w["post_said"],
		"trail": w["trail"], "misled": w["misled"]}


## Walk a route tile by tile, looking about at each step; stops early when the place comes into view.
func _go(w: Dictionary, way: Array, place: Vector2i, off: bool) -> void:
	if way.is_empty():
		w["time"] += 1.0      # nowhere to go from here: stands a moment (the loop's time limit ends it)
		return
	for t: Vector2i in way:
		var step: float = TILE_S * (1.41 if t.x != w["at"].x and t.y != w["at"].y else 1.0)
		w["came"] = Vector2(t - w["at"])
		w["at"] = t
		w["time"] += step
		w["walked"] += 1
		if off or on_path[t.y * N + t.x] == 0:
			w["off_path"] += step
		for dy in range(-COVER, COVER + 1):
			for dx in range(-COVER, COVER + 1):
				var x := t.x + dx
				var y := t.y + dy
				if x >= 0 and y >= 0 and x < N and y < N:
					w["been"][y * N + x] = 1
		_look(w, place)
		if _sees(w, place):
			return


## What comes on screen at this step; counts what is new.
func _look(w: Dictionary, place: Vector2i) -> void:
	var at: Vector2i = w["at"]
	var seen: PackedByteArray = w["seen"]
	var fresh := false
	for y in range(maxi(at.y - HALF_H, 0), mini(at.y + HALF_H + 1, N)):
		for x in range(maxi(at.x - HALF_W, 0), mini(at.x + HALF_W + 1, N)):
			var i := y * N + x
			if seen[i] == 0:
				seen[i] = 1
				if marks.has(i):
					fresh = true
	for s in map.sites:
		var a: Vector2 = map.sites[s]["at"]
		if absf(a.x - at.x) <= HALF_W and absf(a.y - at.y) <= HALF_H and not w["tried"].has("site_" + s):
			w["tried"]["site_" + s] = true
			fresh = true
	if fresh:
		w["quiet_most"] = maxf(w["quiet_most"], w["time"] - w["last_new"])
		w["last_new"] = w["time"]


func _sees(w: Dictionary, place: Vector2i) -> bool:
	return absi(place.x - w["at"].x) <= HALF_W and absi(place.y - w["at"].y) <= HALF_H


## A signpost on screen, not read yet (the nearest).
func _post_seen(w: Dictionary) -> int:
	var best := -1
	var far := 1e9
	for i: int in signs:
		if w["read"].has(i):
			continue
		var d := Vector2(i % N - w["at"].x, i / N - w["at"].y)
		if absf(d.x) <= HALF_W and absf(d.y) <= HALF_H and d.length() < far:
			far = d.length()
			best = i
	return best


## A thing on screen of the kind this place's trail is marked with (WorldGen.SIGNS: a player who has learnt that bones lead
## to the Den), not passed, and on the far side from the last one passed: the farthest such. A thing of the same kind that
## marks another place's way (rubble for the Quarry and the Fault, barrels for three) is taken all the same: "misled".
func _trail_sign(w: Dictionary, name: String) -> Vector2i:
	var kinds: Array = _kinds(name)
	var at: Vector2i = w["at"]
	var last: Vector2i = w["last_sign"]
	for t: Vector2i in themed:
		if absi(t.x - at.x) <= 5 and absi(t.y - at.y) <= 5 and not w["passed"].has(t):
			w["passed"][t] = true
			if kinds.has(themed[t]):
				w["last_sign"] = t
				last = t
	var best := Vector2i(-1, -1)
	var near := 1e9
	for t: Vector2i in themed:
		if w["passed"].has(t) or absi(t.x - at.x) > HALF_W or absi(t.y - at.y) > HALF_H or not kinds.has(themed[t]):
			continue
		if EXACT and map.signs.get(t, "") != name:
			continue
		if (w["came"] as Vector2) != Vector2.ZERO and Vector2(t - at).normalized().dot((w["came"] as Vector2).normalized()) < -0.3:
			continue          # (behind: one passed on the far side of the way, or by a post read from beside it)
		if int(w["walked"]) < int(w["post_until"]) and Vector2(t - at).normalized().dot(w["post_way"]) < 0.5:
			continue          # a post's arrow is kept to: a sign well off its way is left
		var on := Vector2(t - last).length() - Vector2(at - last).length()     # how much further on than here
		if on > 3.0 and Vector2(t - at).length() < near:      # the next one on
			near = Vector2(t - at).length()
			best = t
	return best


## The nearest path tile to this one (within 4), or (-1, -1).
func _path_near(t: Vector2i) -> Vector2i:
	for r in 5:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := t + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and c.x > 0 and c.y > 0 and c.x < N and c.y < N and on_path[c.y * N + c.x] == 1:
					return c
	return Vector2i(-1, -1)


## What a place's trail signs look like: WorldGen.SIGNS, and the Fault's small crystals too (shard_0/1 grow beside its
## way where there is no room for a tall one, and nowhere else: world_gen.gd _shards).
func _kinds(name: String) -> Array:
	var kinds: Array = WorldGen.SIGNS.get(name, []).duplicate()
	if name == "fault" and kinds.has("shard_2"):
		kinds.append_array(["shard_0", "shard_1"])
	return kinds


## A sign on screen that names the place: its way.
func _sign_for(w: Dictionary, name: String) -> Vector2:
	for i in signs:
		if w["seen"][i] == 1 and (signs[i] as Dictionary).has(name):
			var v = signs[i][name]
			return (v as Vector2).normalized() if v is Vector2 else Vector2.ZERO
	return Vector2.ZERO


## The ways ahead along seen path: path tiles RING out, joined to here by path, not where it has been; one per way.
func _ahead(w: Dictionary) -> Array:
	var at: Vector2i = w["at"]
	var seen: PackedByteArray = w["seen"]
	var start := at
	if on_path[at.y * N + at.x] == 0:
		var near := _route(w, at, Vector2i(-1, -1), true, true)
		if near.is_empty():
			return []
		start = near[-1]
		if Vector2(start).distance_to(Vector2(at)) > RING:
			return [{"tile": start, "angle": Vector2(start - at).angle()}]
	# path tiles within RING of start, joined to it along the path
	var box := RING + 1
	var reach := {start: true}
	var q: Array = [start]
	var ring: Array = []
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := c + d
			if reach.has(n) or absi(n.x - start.x) > box or absi(n.y - start.y) > box or n.x < 0 or n.y < 0 or n.x >= N or n.y >= N:
				continue
			var i := n.y * N + n.x
			if on_path[i] == 1 and seen[i] == 1:
				reach[n] = true
				if maxi(absi(n.x - start.x), absi(n.y - start.y)) >= RING:
					ring.append(n)
				else:
					q.append(n)
	# the ring's tiles in runs by angle; each run not where it has been is a way
	ring.sort_custom(func(a, b): return Vector2(a - start).angle() < Vector2(b - start).angle())
	var runs: Array = []
	for t: Vector2i in ring:
		if not runs.is_empty() and (runs[-1][-1] as Vector2i).distance_to(t) <= 1.5:
			runs[-1].append(t)
		else:
			runs.append([t])
	if runs.size() >= 2 and (runs[0][0] as Vector2i).distance_to(runs[-1][-1]) <= 1.5:
		runs[0] = runs[-1] + runs[0]
		runs.pop_back()
	var out: Array = []
	for r in runs:
		var mid: Vector2i = r[r.size() / 2]
		if w["been"][mid.y * N + mid.x] == 1:
			continue
		out.append({"tile": mid, "angle": Vector2(mid - start).angle()})
	return out


func _choose(w: Dictionary, opts: Array, how: String) -> Dictionary:
	var heading: Vector2 = w["heading"] if w["heading"] != Vector2.ZERO else w["came"]
	if w["heading"] != Vector2.ZERO or (how == "straight" and heading != Vector2.ZERO):
		var best: Dictionary = opts[0]
		for o in opts:
			if absf(angle_difference(o["angle"], heading.angle())) < absf(angle_difference(best["angle"], heading.angle())):
				best = o
		return best
	return opts[rng.randi() % opts.size()]


## The last way not taken that is still somewhere it has not been.
func _untried(w: Dictionary) -> Vector2i:
	while not w["untried"].is_empty():
		var t: Vector2i = w["untried"].pop_back()
		if w["been"][t.y * N + t.x] == 0:
			return t
	return Vector2i(-1, -1)


## Off the paths: on the way it is going (the way it came, or a new one by its dice when that leads nowhere), as far as
## the seen land goes, somewhere it has not been.
func _explore(w: Dictionary, how: String) -> Array:
	var ways := [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1)]
	var dir: Vector2 = w.get("explore", Vector2.ZERO)
	if w["heading"] != Vector2.ZERO and dir == Vector2.ZERO:
		dir = w["heading"]
	if dir == Vector2.ZERO:
		dir = (w["came"] as Vector2).normalized() if how == "straight" and w["came"] != Vector2.ZERO else ways[rng.randi() % 8].normalized()
	for attempt in 9:
		var way := _far_along(w, dir)
		if way.size() >= 4:
			w["explore"] = dir
			return way
		dir = ways[rng.randi() % 8].normalized()
	w["explore"] = Vector2.ZERO
	return _route(w, w["at"], Vector2i(-1, -1), true, false, true)     # everything near is been: the nearest unseen land


func _far_along(w: Dictionary, dir: Vector2) -> Array:
	var from: Vector2i = w["at"]
	var seen: PackedByteArray = w["seen"]
	var came := {from: from}
	var q: Array = [from]
	var best := from
	var best_v := 0.0
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		var v := Vector2(c - from).dot(dir)
		if v > best_v and w["been"][c.y * N + c.x] == 0:
			best_v = v
			best = c
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if came.has(n) or n.x < 1 or n.y < 1 or n.x >= N - 1 or n.y >= N - 1 or absi(n.x - from.x) > HALF_W or absi(n.y - from.y) > HALF_H:
				continue
			var i := n.y * N + n.x
			if free[i] == 0 or seen[i] == 0:
				continue
			came[n] = c
			q.append(n)
	if best == from:
		return []
	return _route(w, from, best, true)


## The nearest seen open tile beside unseen land, somewhere it has not been.
func _edge(w: Dictionary) -> Vector2i:
	var r := _route(w, w["at"], Vector2i(-1, -1), false, false, true)
	return r[-1] if not r.is_empty() else Vector2i(-1, -1)


## A way over seen open tiles (BFS, 8 ways, no cutting corners). to (-1, -1) with path_only: to the nearest seen path tile;
## with edge: to the nearest seen tile next to unseen land that it has not been at.
func _route(w: Dictionary, from: Vector2i, to: Vector2i, prefer_seen := true, find_path := false, edge := false) -> Array:
	var seen: PackedByteArray = w["seen"]
	var came := {from: from}
	var q: Array = [from]
	var end := Vector2i(-1, -1)
	var far := 300
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == to or (find_path and on_path[c.y * N + c.x] == 1 and w["been"][c.y * N + c.x] == 0) or (edge and c != from and _by_unseen(seen, c)):
			end = c
			break
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := c + d
			if came.has(n) or n.x < 1 or n.y < 1 or n.x >= N - 1 or n.y >= N - 1 or absi(n.x - from.x) > far or absi(n.y - from.y) > far:
				continue
			var i := n.y * N + n.x
			if free[i] == 0 or (prefer_seen and seen[i] == 0):
				continue
			if d.x != 0 and d.y != 0 and (free[c.y * N + n.x] == 0 or free[n.y * N + c.x] == 0):
				continue
			came[n] = c
			q.append(n)
	if end == Vector2i(-1, -1):
		return []
	var way: Array = []
	var t := end
	while t != from:
		way.push_front(t)
		t = came[t]
	return way


func _by_unseen(seen: PackedByteArray, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := c + d
		if seen[n.y * N + n.x] == 0 and free[n.y * N + n.x] == 1:
			return true
	return false
