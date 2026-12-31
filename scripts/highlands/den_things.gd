extends RefCounted
## What stands and lies where in the Hound Den's maze (den_maze.gd cuts it; den.gd, den_rooms.gd and den_hunt.gd play it).
## Worked out from the land and the maze each time a world is opened, before a save's digging is done to the land again,
## so it is always the same for the same world: clear of whatever a player had built in there when the maze was cut
## (`Maze.theirs`, kept in the save), and never moved by what is built there later.
##
## A land with little rock round its Den has fewer places (den_maze.gd). Nothing there is to do goes missing for that:
## what has no place of its own is laid in one of the first tunnels' chambers (`HOMES`).
##
## This runs on the thread that lays the land: the map and plain values only, no nodes and no pictures.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")

## Where each thing goes: the first of these places that this land has.
const HOMES := {
	"meat": ["larder", "hall", "camp"],          # dried meat for the pup, and a few coins
	"knife": ["nest", "camp", "hall"],           # the adventurer's knife, where two hounds sleep among loose bones
	"page": ["wall", "larder", "hall", "camp"],          # the adventurer's last page, under the scratched wall
	"snow": ["store", "hall", "larder", "camp"],         # what the pack keeps behind packed snow
	"purse": ["grotto", "larder", "hall", "camp"],       # a dead miner's purse, among the glowing mushrooms
	"collar": ["pool", "hall", "larder", "camp"],         # the pup's collar, in the middle of the thin ice
}
const DRESS := {                     # what stands against the walls of each place: pieces, the first ones sooner
	"hall": ["stag", "ribs"],
	"larder": ["ribs", "stag", "ribs", "heap"],
	"lair": ["heap", "stag", "ribs", "heap"],
	"nest": ["heap"],
	"grotto": ["caps", "caps", "caps", "caps"],
	"store": ["hides"],
	"pool": ["icicles", "icicles", "icicles"],
	"camp": [], "wall": ["embers"], "hole": [],
}
const LIGHT := {"hall": 74, "larder": 62, "lair": 78, "nest": 62, "pool": 74, "grotto": 58, "store": 46, "wall": 50, "camp": 52, "hole": 40}     # how far each place's soft light reaches (art pixels on the map); the tunnels have none
const CAPS_LIGHT := 40
const ICE := Vector2(3.4, 2.5)       # about half as wide and high as the thin ice gets (tiles) ...
const GREAT := 120                   # a pool of so many tiles is the lake (den_maze.gd LAKE): `_lake` lays it out
const LAKE_CHEST := 9206             # the number of the chest that waits on its islet
const LAKE_LAMPS := [Vector2(0, 0), Vector2(-5.6, -2.2), Vector2(5.6, -2.2), Vector2(-5.2, 2.6), Vector2(5.2, 2.6)]
const LAKE_LIGHT := 104
const HOLES := 5                     # places in it where the water is open for good
const PUDDLE := 0.62                 # ... and how much of that where it has no place of its own
const LOOSE := 0.78                  # how thickly the nest's loose bones lie where they lie thickest (its middle), a share of the tiles
const SMALL := ["caps", "icicles"]   # what grows out of the foot of a wall and is in nobody's way
const SIGNS := 7                     # one tunnel tile in about so many shows that hounds go by: claw marks on the rock, shed fur


## Lays everything out: plan["rooms"] = {name: [tiles]}, "lair", "nest" (names of the places those are), "things" = {thing:
## tile}, "ice", "loose", "snow" ([tiles] of the drift), "props", "beds", "lamps". Moves the Den's chest and the pack's
## home to the lair.
static func lay(map: LandMap, plan: Dictionary, chest_plan: Array) -> void:
	if not bool(plan.get("ok", false)) or not plan.has("maze"):
		return
	var cut: Dictionary = plan["maze"]["places"]
	var far := cut.has("lair")
	var old := {"hall" if far else "lair": _tiles_of(plan["deep"]), "camp": _tiles_of(plan["mid"]), "hole": _tiles_of(plan["hole"])}
	var rooms := {}
	for name: String in LIGHT:           # (always in the same order, whichever order a save gives them back in)
		if old.has(name) or cut.has(name):
			rooms[name] = (old[name] if old.has(name) else cut[name]).duplicate()
			rooms[name].sort()
	plan["rooms"] = rooms
	plan["props"] = []
	plan["things"] = {}
	plan["ice"] = []
	plan["holes"] = []
	plan["islets"] = []
	plan["loose"] = []
	plan["snow"] = []
	plan["nest"] = "nest" if rooms.has("nest") else "camp"
	var taken := {}
	for t: Vector2i in plan["maze"]["theirs"]:
		taken[t] = true
	for name: String in ["remains", "pup"]:
		for t in _tiles_of(Rect2i((plan[name] as Vector2i) - Vector2i.ONE, Vector2i(3, 2))):
			taken[t] = true
	_chest(map, plan, taken, chest_plan, far)
	for thing: String in HOMES:
		for home: String in HOMES[thing]:
			if rooms.has(home):
				_put(map, plan, taken, thing, home)
				break
	for name: String in rooms:
		_dress(map, plan, taken, name)
	if (plan["islets"] as Array).size() > 0:
		var on: Vector2i = plan["islets"][0]
		var c := {"id": LAKE_CHEST, "pocket": -1, "kind": "hidden", "tile": on, "foot": Vector2(on.x * 16 + 8, on.y * 16 + 12), "plain": true}
		c.merge(LootPlan._holds(map.seed_value, LAKE_CHEST, "hidden", true, 3, true))
		chest_plan.append(c)
	plan["marks"] = straight(map, rooms["wall"]) if rooms.has("wall") else []
	_signs(map, plan, taken)
	_light(plan)


static func _tiles_of(r: Rect2i) -> Array:
	var out: Array = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out


static func _floor(map: LandMap, t: Vector2i) -> bool:
	return map.kind(t.x, t.y) == LandMap.FLOOR


static func middle(tiles: Array) -> Vector2:
	var sum := Vector2.ZERO
	for t: Vector2i in tiles:
		sum += Vector2(t) + Vector2(0.5, 0.5)
	return sum / maxf(tiles.size(), 1.0)


static func _hash(t: Vector2i, salt: int) -> float:
	return Snow._h(t.x, t.y, salt)


## 0 to 1, the same for tiles near each other.
static func _lump(t: Vector2i) -> float:
	var at := Vector2(t) / 2.6
	var c := Vector2i(at.floor())
	var f := at - at.floor()
	return lerpf(lerpf(_hash(c, 36), _hash(c + Vector2i(1, 0), 36), f.x), lerpf(_hash(c + Vector2i(0, 1), 36), _hash(c + Vector2i(1, 1), 36), f.x), f.y)


## Can something solid stand on this tile without shutting anybody's way? Round it the open ground must be one piece,
## and no tile of it only a corner to pass at.
static func spare(map: LandMap, t: Vector2i, taken: Dictionary) -> bool:
	if not _floor(map, t) or taken.has(t):
		return false
	var ring := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var open: Array = ring.map(func(d): return _floor(map, t + d) and not taken.has(t + d))
	var runs := 0
	var many := 0
	for k in 8:
		many += 1 if open[k] else 0
		if open[k] and not open[(k + 7) % 8]:
			runs += 1
	return runs == 1 and many >= 5


## The tiles of a place against its back wall that something can stand on, the middle ones first.
static func _back(map: LandMap, tiles: Array, taken: Dictionary) -> Array:
	var mid := middle(tiles)
	var out := tiles.filter(func(t): return LandMap.rocky(map.kind(t.x, t.y - 1)) and LandMap.rocky(map.kind(t.x, t.y - 2)) and spare(map, t, taken))
	out.sort_custom(func(a, b):
		var da := absf(float(a.x) + 0.5 - mid.x)
		var db := absf(float(b.x) + 0.5 - mid.x)
		return da < db or (da == db and a < b))
	return out


## Where the back wall runs straight the longest: [the first tile before it, how many].
static func straight(map: LandMap, tiles: Array) -> Array:
	var best: Array = []
	for t: Vector2i in tiles:
		var n := 0
		while tiles.has(t + Vector2i(n, 0)) and LandMap.rocky(map.kind(t.x + n, t.y - 1)) and LandMap.rocky(map.kind(t.x + n, t.y - 2)):
			n += 1
		if n > 0 and (best.is_empty() or n > best[1] or (n == best[1] and t < best[0])):
			best = [t, n]
	return best


static func _take(taken: Dictionary, t: Vector2i, wide := 1) -> void:
	for x in range(-wide, wide + 1):
		taken[t + Vector2i(x, 0)] = true


# --- The chest and the lair ----------------------------------------------------------------------------------------

## The Den's own chest goes to the lair (it keeps its number, so a save still knows whether it was opened).
static func _chest(map: LandMap, plan: Dictionary, taken: Dictionary, chest_plan: Array, far: bool) -> void:
	if far:
		var spots := _back(map, plan["rooms"]["lair"], taken)
		if spots.is_empty():
			spots = (plan["rooms"]["lair"] as Array).filter(func(t): return spare(map, t, taken))
		if spots.is_empty():
			spots = [Vector2i(middle(plan["rooms"]["lair"]).floor())]
		plan["chest"] = spots[0]
		for c in chest_plan:
			if int(c.get("pocket", -1)) == int(map.sites["den"]["pocket"]) and str(c.get("kind", "")) == "site":
				c["tile"] = spots[0]
				c["foot"] = Vector2(spots[0].x * 16 + 8, spots[0].y * 16 + 12)
	_take(taken, plan["chest"], 1)
	taken[(plan["chest"] as Vector2i) + Vector2i(0, 1)] = true


# --- What there is to do ----------------------------------------------------------------------------------------------

static func _put(map: LandMap, plan: Dictionary, taken: Dictionary, thing: String, home: String) -> void:
	var tiles: Array = plan["rooms"][home]
	match thing:
		"collar" when tiles.size() >= GREAT:
			_lake(map, plan, taken, tiles)
		"collar":
			_ice(map, plan, taken, tiles, ICE if home == "pool" else ICE * PUDDLE)
		"knife":
			_bones(map, plan, taken, tiles)
		"snow":
			_drift(map, plan, taken, home)
		_:
			var spots := _back(map, tiles, taken)
			if spots.is_empty():
				spots = tiles.filter(func(t): return _floor(map, t) and not taken.has(t))
			if spots.is_empty():
				spots = tiles
			plan["things"][thing] = spots[0]
			_take(taken, spots[0], 1 if tiles.size() > 24 else 0)


## The thin ice: the middle of the place, with firm ground left all round it, and the collar farthest from the edge.
static func _ice(map: LandMap, plan: Dictionary, taken: Dictionary, tiles: Array, half: Vector2) -> void:
	var mid := middle(tiles)
	var ice := {}
	for t: Vector2i in tiles:
		var firm := false
		for y in range(-1, 2):
			for x in range(-1, 2):
				firm = firm or not _floor(map, t + Vector2i(x, y)) or taken.has(t + Vector2i(x, y))
		if not firm and ((Vector2(t) + Vector2(0.5, 0.5) - mid) / half).length() < 1.0:
			ice[t] = true
	var best := Vector2i(mid.floor())
	var best_d := -1.0
	for t: Vector2i in ice:
		var d := INF
		for y in range(-5, 6):
			for x in range(-5, 6):
				if not ice.has(t + Vector2i(x, y)):
					d = minf(d, Vector2(x, y).length())
		d -= 0.01 * (Vector2(t) + Vector2(0.5, 0.5)).distance_to(mid)
		if d > best_d:
			best_d = d
			best = t
	plan["ice"] = ice.keys()
	plan["things"]["collar"] = best
	for t in ice:
		taken[t] = true
	taken[best] = true


# --- The lake -----------------------------------------------------------------------------------------------------------

const ROUND := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

## The frozen lake: ice from wall to wall but for a tile of firm shore, with the rock that stands in it (den_maze.gd
## `_pillars`), what froze in it and water that never closes to go round. A chest waits on an islet as far from the
## shore as there is one, and the pup's collar lies in the ice as far from both.
static func _lake(map: LandMap, plan: Dictionary, taken: Dictionary, tiles: Array) -> void:
	var here := {}
	for t: Vector2i in tiles:
		here[t] = true
	var rock := _standing(map, tiles)
	var ice := {}
	for t: Vector2i in tiles:
		if _floor(map, t) and not taken.has(t) and ROUND.all(func(d): return here.has(t + d) or rock.has(t + d)):
			ice[t] = true
	var off := _from_shore(ice, rock)
	var mid := middle(tiles)
	var islet := _best(ice, func(t): return _whole(ice, t, Vector2i(3, 2)), func(t): return float(off[t]) + minf(float(off[t + Vector2i(2, 1)]), float(off[t + Vector2i(1, 0)])))
	if islet.x > -9999:
		plan["islets"] = [islet + Vector2i(1, 0)]
		for k in 6:
			ice.erase(islet + Vector2i(k % 3, k / 3))
			taken[islet + Vector2i(k % 3, k / 3)] = true
	var far := func(t: Vector2i) -> float: return minf(float(off[t]), 4.0) + 0.35 * minf(Vector2(t).distance_to(Vector2(islet) if islet.x > -9999 else mid), 9.0)
	var collar := _best(ice, func(t): return _whole(ice, t - Vector2i.ONE, Vector2i(3, 3)), far)
	if collar.x <= -9999:
		collar = ice.keys()[0] if not ice.is_empty() else Vector2i(mid.floor())
	plan["things"]["collar"] = collar
	var kept := {collar: 2.6}
	if islet.x > -9999:
		kept[islet + Vector2i(1, 0)] = 3.2
	_frozen_in(map, plan, ice, kept, off)
	_open_water(plan, ice, kept, off)
	plan["ice"] = ice.keys()
	for t in ice:
		taken[t] = true


## The rock that stands free in a place: every lump of it that does not reach out of there.
static func _standing(map: LandMap, tiles: Array) -> Dictionary:
	var out := {}
	var seen := {}
	for t: Vector2i in tiles:
		for d: Vector2i in ROUND:
			if seen.has(t + d) or _floor(map, t + d):
				continue
			var lump := _lump_of(map, t + d)
			seen.merge(lump)
			if lump.size() <= 16:
				out.merge(lump)
	return out


## The rock that hangs together with this tile, or the first 17 tiles or so of it.
static func _lump_of(map: LandMap, from: Vector2i) -> Dictionary:
	var lump := {from: true}
	var todo := [from]
	while not todo.is_empty() and lump.size() <= 16:
		var at: Vector2i = todo.pop_back()
		for e: Vector2i in ROUND:
			if not lump.has(at + e) and not _floor(map, at + e):
				lump[at + e] = true
				todo.append(at + e)
	return lump


## How many steps each piece of ice is from the shore (rock standing in it is no shore).
static func _from_shore(ice: Dictionary, rock: Dictionary) -> Dictionary:
	var out := {}
	var todo: Array = []
	for t: Vector2i in ice:
		if ROUND.any(func(d): return not ice.has(t + d) and not rock.has(t + d)):
			out[t] = 1
			todo.append(t)
	while not todo.is_empty():
		var t: Vector2i = todo.pop_front()
		for d: Vector2i in ROUND:
			if ice.has(t + d) and not out.has(t + d):
				out[t + d] = int(out[t]) + 1
				todo.append(t + d)
	for t in ice:
		if not out.has(t):
			out[t] = 1
	return out


static func _whole(ice: Dictionary, from: Vector2i, size: Vector2i) -> bool:
	for k in size.x * size.y:
		if not ice.has(from + Vector2i(k % size.x, k / size.x)):
			return false
	return true


## The tile that fits with the most to it, or (-9999, 0).
static func _best(ice: Dictionary, fits: Callable, worth: Callable) -> Vector2i:
	var out := Vector2i(-9999, 0)
	var most := -INF
	for t: Vector2i in ice:
		if fits.call(t):
			var w: float = worth.call(t) + 0.02 * _hash(t, 91)
			if w > most:
				most = w
				out = t
	return out


static func _clear_of(t: Vector2i, kept: Dictionary) -> bool:
	return kept.keys().all(func(k): return Vector2(k).distance_to(Vector2(t)) >= float(kept[k]))


## What froze in the lake long ago and still stands out of it: a stag, ribs. In nobody's only way.
static func _frozen_in(map: LandMap, plan: Dictionary, ice: Dictionary, kept: Dictionary, off: Dictionary) -> void:
	for piece: String in ["stag", "ribs", "stag"]:
		var t := _best(ice, func(t): return _clear_of(t, kept) and _whole(ice, t - Vector2i.ONE, Vector2i(3, 3)) and spare(map, t, {}), func(t): return float(off[t]) * 0.4 + 3.0 * _hash(t, 92 + piece.length()))
		if t.x <= -9999:
			return
		plan["props"].append([t, piece])
		ice.erase(t)
		kept[t] = 4.2


## Where the water never freezes over: a few pools of two to four tiles, none beside another, so there is always ice round
## them.
static func _open_water(plan: Dictionary, ice: Dictionary, kept: Dictionary, off: Dictionary) -> void:
	for k in HOLES:
		var t := _best(ice, func(t): return _clear_of(t, kept) and int(off[t]) >= 2 and _whole(ice, t - Vector2i.ONE, Vector2i(4, 3)), func(t): return 4.0 * _hash(t, 95 + k))
		if t.x <= -9999:
			return
		var pool := [t, t + Vector2i(1, 0)]
		for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 1)]:
			if ice.has(t + d + Vector2i(0, 1)) and ice.has(t + d + Vector2i(0, 1) + Vector2i(1 if d.x > 0 else -1, 0)) and _hash(t + d, 96) < 0.6:
				pool.append(t + d)
		plan["holes"].append_array(pool)
		kept[t] = 4.6


## Where the two hounds sleep: loose bones all over it, but for a winding way from each way in to the knife.
static func _bones(map: LandMap, plan: Dictionary, taken: Dictionary, tiles: Array) -> void:
	var here := {}
	var doors: Array = []
	for t: Vector2i in tiles:
		here[t] = true
	for t: Vector2i in tiles:
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if _floor(map, t + d) and not here.has(t + d):
				doors.append(t)
				break
	var free := tiles.filter(func(t): return _floor(map, t) and not taken.has(t))
	if free.is_empty():
		free = tiles
	# (As far from every way in as it goes.)
	var knife: Vector2i = free[0]
	var best := -1.0
	for t: Vector2i in free:
		var d := INF
		for o: Vector2i in doors:
			d = minf(d, Vector2(o).distance_to(Vector2(t)))
		d += 0.01 * _hash(t, 31)
		if d > best:
			best = d
			knife = t
	plan["things"]["knife"] = knife
	# (The ways round are the cheapest over tiles with prices by lot, so they wind.)
	var clear := {knife: true}
	var cost := {knife: 0.0}
	var back := {}
	var todo: Array = [knife]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_front()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := t + d
			if not here.has(n) or (taken.has(n) and not n in doors):
				continue
			var c := float(cost[t]) + 1.0 + 3.0 * _hash(n, 32)
			if c < float(cost.get(n, INF)) - 0.001:
				cost[n] = c
				back[n] = t
				todo.append(n)
	for o: Vector2i in doors:
		var t := o
		clear[t] = true
		while back.has(t):
			t = back[t]
			clear[t] = true
	# (In drifts: lumps of about three tiles by lot, and thickest where the two of them lie.)
	var mid := middle(tiles)
	for t: Vector2i in tiles:
		var near := clampf(1.3 - (Vector2(t) + Vector2(0.5, 0.5)).distance_to(mid) / 4.5, 0.25, 1.0)
		if not clear.has(t) and not taken.has(t) and 0.55 * _lump(t) + 0.45 * _hash(t, 33) < LOOSE * near:
			plan["loose"].append(t)
	taken[knife] = true


## The packed snow: it shuts the store's way in, or lies as one heap against a wall where there is no store.
static func _drift(map: LandMap, plan: Dictionary, taken: Dictionary, home: String) -> void:
	var tiles: Array = plan["rooms"][home]
	if home == "store":
		var shut := {}
		for t: Vector2i in tiles:
			for k in 9:
				var n := t + Vector2i(k % 3 - 1, k / 3 - 1)
				if _floor(map, n) and not tiles.has(n):
					shut[n] = true
		plan["snow"] = shut.keys()
		for t in shut:
			taken[t] = true
		var spots := _back(map, tiles, taken)
		plan["things"]["snow"] = spots[0] if not spots.is_empty() else tiles[tiles.size() / 2]
		taken[plan["things"]["snow"]] = true
		return
	var spots := _back(map, tiles, taken)
	if spots.is_empty():
		spots = tiles.filter(func(t): return spare(map, t, taken))
	if spots.is_empty():
		return
	plan["snow"] = [spots[-1]]
	plan["things"]["snow"] = spots[-1]
	_take(taken, spots[-1])


# --- How each place looks ---------------------------------------------------------------------------------------------

static func _dress(map: LandMap, plan: Dictionary, taken: Dictionary, name: String) -> void:
	for piece: String in DRESS[name]:
		if piece in SMALL:
			_grow(map, plan, taken, name, piece)
			continue
		# (With open ground to both sides, so that what stands there is against the wall and not half in the next one.)
		var spots := _back(map, plan["rooms"][name], taken).filter(func(t): return _floor(map, t + Vector2i.LEFT) and _floor(map, t + Vector2i.RIGHT))
		if spots.is_empty():
			return
		var t: Vector2i = spots[int(_hash(spots[0], 41 + piece.length()) * minf(spots.size(), 5.0) * 0.99)]
		plan["props"].append([t, piece])
		_take(taken, t)


## What grows out of the foot of a wall, above it or to a side, as far from the last of them as it goes: [tile, piece, the
## side its wall is on].
static func _grow(map: LandMap, plan: Dictionary, taken: Dictionary, name: String, piece: String) -> void:
	var best := []
	var best_d := 1.5
	for t: Vector2i in plan["rooms"][name]:
		if taken.has(t):
			continue
		for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if not LandMap.rocky(map.kind(t.x + side.x, t.y + side.y)):
				continue
			var d := 6.0 + 3.0 * _hash(t, 45 + side.x)
			for row: Array in plan["props"]:
				if row.size() > 2:
					d = minf(d, Vector2(row[0]).distance_to(Vector2(t)) + _hash(t, 45 + side.x))
			if d > best_d:
				best_d = d
				best = [t, piece, side]
	if not best.is_empty():
		plan["props"].append(best)
		taken[best[0]] = true


## In the tunnels between: plan["signs"] = [[tile, "claw" (on the rock above it) or "tuft"]].
static func _signs(map: LandMap, plan: Dictionary, taken: Dictionary) -> void:
	plan["signs"] = []
	var ways: Array = (plan["maze"]["ways"] as Dictionary).keys()
	ways.sort()
	for way: String in ways:
		var gone := SIGNS / 2
		for t: Vector2i in plan["maze"]["ways"][way]:
			gone += 1
			if gone < SIGNS or taken.has(t) or _hash(t, 47) < 0.5:
				continue
			var face := LandMap.rocky(map.kind(t.x, t.y - 1)) and LandMap.rocky(map.kind(t.x, t.y - 2))
			plan["signs"].append([t, "claw" if face else "tuft"])
			gone = 0


## A soft light in each place, dark in the tunnels between: where they all are shows from a way off. In the grotto it is
## the caps that give it.
static func _light(plan: Dictionary) -> void:
	plan["lamps"] = []
	for name: String in plan["rooms"]:
		var from: Array = [middle(plan["rooms"][name])]
		var r := int(LIGHT[name])
		if name == "grotto":
			var caps := (plan["props"] as Array).filter(func(row): return row[1] == "caps").map(func(row): return Vector2(row[0]) + Vector2(0.5, 0.5))
			if not caps.is_empty():
				from = caps
				r = CAPS_LIGHT
		if name == "pool" and (plan["rooms"][name] as Array).size() >= GREAT:
			var mid: Vector2 = from[0]
			from = LAKE_LAMPS.map(func(d): return mid + d)
			r = LAKE_LIGHT
		for m: Vector2 in from:
			plan["lamps"].append({"x": floori(m.x * 16.0), "y": floori(m.y * 16.0), "r": r, "place": name})
