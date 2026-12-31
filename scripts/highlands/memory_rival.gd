extends Node
## WHO TAKES THE MEMORY YOU DROPPED (31 December 2026; the Game Bible, Progression doc, "Memory rival"). Darren: "let's do the
## rival"; "Don't make it get stronger over time". What you drop as you fall (levels.gd `markers`) is safe until the next night. As the
## dark comes down a goblin of the nearest band that is no friend of yours smells it and walks to it: a line says so and the map shows
## him going. Reach it first and it is yours, as before. If he does, he has it: he is your RIVAL (scripts/foes/memory_goblin.gd), in
## your colour, with a name, an active rune of the weapon you fell with and the Memory's glow about him, and goes to stand by his camp
## until somebody beats him. That gives the Memory back to whoever it was taken from, and a quarter more, and what an elite leaves.
##
## Fair: only what lies on the open land, never in the hills by the cave (foe_plan.gd SAFE), in the Scrapyard or under the ground, and
## only where he can walk to (in Hollowoak nobody takes it until the wood elf who will is made: `open_at`); one rival for each player; the clock is the game's own. One thief, one fight, and then he is gone: he has
## no rank, learns nothing and remembers nobody (kept so on purpose).
##
## He walks the way there and back at his own pace wherever the players are (`way`, `at`), and is a goblin on the land while one of
## them is near (`_come`, `_go`). In the world's save as "rival".
##
## Claude's choices: every number and name; that he takes at least SOONEST to get there; that on his way there he minds nobody who does
## not hit him; that one beaten on his way leaves the Memory lying until the next night; that a weapon with no active rune teaches
## none; that a Memory whose owner is not playing is left on the ground where its thief fell, and that he wears plain cloth till they are.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Goblin := preload("res://scripts/foes/memory_goblin.gd")
const Runes := preload("res://scripts/foes/goblin_runes.gd")
const Net := preload("res://scripts/net/net.gd")
const Sim := preload("res://scripts/sim.gd")
const Sfx := preload("res://scripts/sfx.gd")

static var ON := 1                   # the lab: 0 never, 1 each night, 2 a goblin smells one as soon as it lies there
static var MORE := 0.25              # what comes back beside what he took
static var SOONEST := 90.0           # seconds from the smelling until he can be there
static var FARTHEST := 360           # tiles he walks for one, at most
static var BESIDE := 9               # tiles from his camp's middle he stands

const NAMES := ["Snig", "Grubbik", "Mogget", "Yark", "Nubbin", "Skelk", "Wort", "Pog", "Gritch", "Fenk", "Drubble", "Oddle", "Snarl", "Tik", "Blort", "Hask"]
const KEY := -400000                 # their groups' places among the land's, down from here by each one's number `n` (scene.gd's: from -200000)
const TILE := 32.0
const COMES := 1200.0                # he is on the land while somebody is this near ...
const GOES := 1500.0                 # ... and put away again beyond this
const UNSEEN := 950.0
const AFTER_DARK := 5.0              # the line comes this long after night.gd's own
const NEAR := 24.0                   # he has reached it
const GLOWS := 0.7                   # seconds that light takes to come and to go
const LIGHT := 44.0                  # how far the Memory shines about him by night (the map's pixels)

var game
var map
var foes
var levels
var players: Array = []
var out: Array = []                  # [{n, owner, who, name, rune, memory, step, state, at, marker, way, i, wait, pack, goblin}]
var _dark := false
var _due := -1.0
var _glows := {}                     # a Memory's light: whose it is -> where (world units) and how strong


func setup(saved) -> void:
	_dark = LandLight.dark()
	if not (saved is Dictionary):
		return
	for row in saved.get("marks", []):
		if row is Array and row.size() == 5:
			for m in levels.markers:
				if Vector2i((m["at"] as Vector2).round()) == Vector2i(int(row[0]), int(row[1])) and not m.has("of"):
					m.merge({"of": int(row[2]), "who": str(row[3]), "rune": str(row[4])})
					break
	for d in saved.get("out", []):
		if d is Dictionary and d.has("at") and d.has("camp"):
			var row := {"n": int(d.get("n", _number())), "owner": int(d.get("owner", 0)), "who": str(d.get("who", "")), "name": str(d.get("name", NAMES[0])), "rune": str(d.get("rune", "")),
				"memory": int(d.get("memory", 0)), "step": int(d.get("step", 0)), "state": str(d.get("state", "keep")), "at": _place(d["at"]), "camp": _place(d["camp"]),
				"marker": _place(d.get("marker", d["at"])), "wait": float(d.get("wait", 0.0)), "way": PackedVector2Array(), "i": 0, "pack": null, "goblin": null}
			if row["state"] != "keep":
				_way(row, row["marker"] if row["state"] in ["smells", "goes", "takes"] else row["camp"])
			out.append(row)


## A number of his own for one more: two characters who play the world in turn are both player 1, so whose he is cannot tell them apart.
func _number() -> int:
	return out.reduce(func(most, r): return maxi(most, int(r["n"])), 0) + 1


static func _place(v) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) if v is Array and v.size() == 2 else Vector2.ZERO


## Player i's Memory lies there from now on (levels.gd `fell`): whose it is, and what a goblin would learn from it.
func dropped(i: int, marker: Dictionary) -> void:
	var p = players[i]
	var known := Runes.of_weapon(p.weapon)
	marker["of"] = i
	marker["who"] = p.called
	marker["rune"] = str(known[mini(int(Sim.chance() * known.size()), known.size() - 1)]) if not known.is_empty() else ""


func tick(delta: float) -> void:
	var dark := LandLight.dark()
	if dark and not _dark:
		_due = AFTER_DARK
	_dark = dark
	if _due >= 0.0:
		_due -= delta
		if _due < 0.0:
			_smell()
	elif ON == 2 and levels.markers.any(func(m): return m.has("of") and float(m["age"]) > 3.0 and not m.has("left")):
		_smell()
	for row in out.duplicate():
		_go_on(row, delta)


# --- The night comes ---------------------------------------------------------------------------------------------------------

## For each player with no rival and none on his way: the most of what they have lying about is smelled.
func _smell() -> void:
	if ON <= 0:
		return
	for i in players.size():
		if not is_instance_valid(players[i]) or out.any(func(r): return owner_of(r) == i):
			continue
		var its: Array = levels.markers.filter(func(m): return m.has("of") and owner_of({"owner": m["of"], "who": m["who"]}) == i and open_at(m["at"]))
		its.sort_custom(func(a, b): return int(a["memory"]) > int(b["memory"]))
		for m in its:
			var way := _from_a_camp(m["at"])
			m["left"] = true           # (the lab's "at once" asks each only once)
			if not way.is_empty():
				_set_out(i, m, way)
				break


## Is this open land, where goblins go? (Not Hollowoak, once it is joined to it: a wood elf is to do it there, and until he is made
## nobody does.)
func open_at(at: Vector2) -> bool:
	var t := Nav.tile_of(at)
	return not (map.has_method("own_map") and map.own_map(t.x, t.y) != null) and Vector2(t).distance_to(Vector2(map.mouth)) >= FoePlan.SAFE and not foes.yard.has_point(at) and not foes.haven.has_point(at) \
		and foes.nav.is_free(t) and map.kind(t.x, t.y) != LandMap.FLOOR


## The way from the nearest band that would take it: goblins of the open land who are no friends of the players, still up if any are.
func _from_a_camp(to: Vector2) -> PackedVector2Array:
	var bands: Array = []
	for i in foes.plan.size():
		var g: Dictionary = foes.plan[i]
		if str(g["what"]) != "goblins" or g.has("room") or (g["members"] as Array).is_empty() or str(g.get("side", "")) == "trade" or str(g.get("mood", "hostile")) != "hostile" or foes.quiet.has(i):
			continue
		var down: bool = (foes.fallen.get(i, {}) as Dictionary).size() >= (g["members"] as Array).size()
		bands.append([(g["home"] as Vector2).distance_to(to / TILE) + (10000.0 if down else 0.0), (g["home"] as Vector2) * TILE])
	bands.sort_custom(func(a, b): return a[0] < b[0])
	for b in bands.slice(0, 4):
		var from: Vector2i = foes.nav.nearest_free(Nav.tile_of(b[1]), 6)
		var goal := Nav.tile_of(to)
		if from != LandMap.NOWHERE and foes.nav.joined(from, goal):
			var way: PackedVector2Array = foes.nav.path(Nav.middle_of(from), to)
			if way.size() > 1 and way.size() <= FARTHEST:
				return way
	return PackedVector2Array()


func _set_out(i: int, m: Dictionary, way: PackedVector2Array) -> void:
	var free: Array = NAMES.filter(func(n): return not out.any(func(r): return r["name"] == n))
	var row := {"n": _number(), "owner": i, "who": str(m["who"]), "name": str(free[mini(int(Sim.chance() * free.size()), free.size() - 1)]), "rune": str(m["rune"]), "memory": 0,
		"step": int(game.split.step()) if game.split != null and game.split.on else 0, "state": "smells", "at": way[0], "camp": way[0], "marker": m["at"],
		"wait": maxf(SOONEST - way.size() * TILE / float(Goblin.WALK), 2.0), "way": way, "i": 0, "pack": null, "goblin": null}
	out.append(row)
	game.loot.say("A goblin has smelled %s Memory" % whose(i))
	Sfx.play(game, "warn", -10.0, 0.7)


# --- There and back ----------------------------------------------------------------------------------------------------------

func _go_on(row: Dictionary, delta: float) -> void:
	var g = row["goblin"]
	if g != null and not is_instance_valid(g):
		row["goblin"] = null
		return
	if g != null:
		row["at"] = g.global_position
	var near := _nearest(row["at"])
	if g == null and near < COMES:
		_come(row)
	elif g != null and near > GOES and not row["pack"].alert:
		_put_away(row)
	if row["state"] in ["smells", "goes", "takes"] and not levels.markers.any(func(m): return (m["at"] as Vector2).distance_to(row["marker"]) < 1.0):
		_give_up(row)                  # (somebody was quicker)
	var fights: bool = row["pack"] != null and row["pack"].alert
	match row["state"]:
		"smells":
			row["wait"] -= delta
			if row["wait"] <= 0.0:
				row["state"] = "goes"
		"goes":
			if not fights and _walk(row, delta):
				row["state"] = "takes"
				row["wait"] = Goblin.TAKE
				if row["goblin"] != null:
					row["goblin"].taking = Goblin.TAKE
		"takes":
			if fights:
				row["state"] = "goes"
			else:
				row["wait"] -= delta
				if row["wait"] <= 0.0:
					_take(row)
		"home":
			if not fights and _walk(row, delta):
				row["state"] = "keep"
				if row["goblin"] != null:
					row["goblin"].goal = Vector2.INF
					row["goblin"].home = row["at"]
		"away":
			if row["goblin"] == null or _nearest(row["at"]) > UNSEEN and not fights or not fights and _walk(row, delta):
				_forget(row)
	if row["pack"] != null and not row["pack"].alert and row["state"] != "keep":
		row["pack"].home = row["at"]


func _nearest(at: Vector2) -> float:
	var near := INF
	for p in players:
		if is_instance_valid(p):
			near = minf(near, p.global_position.distance_to(at))
	return near


func _way(row: Dictionary, to: Vector2) -> void:
	row["way"] = foes.nav.path(row["at"], to)
	row["i"] = 0


## A step along his way: true once he is at its end. On the land his own legs take him to a place a little further along it.
func _walk(row: Dictionary, delta: float) -> bool:
	var way: PackedVector2Array = row["way"]
	if way.is_empty():
		return true
	var last := way.size() - 1
	if row["at"].distance_to(way[last]) < NEAR:
		return true
	while row["i"] < last and row["at"].distance_to(way[row["i"]]) < 40.0:
		row["i"] += 1
	if row["goblin"] != null:
		row["goblin"].goal = way[mini(row["i"] + 3, last)]
	else:
		row["at"] = (row["at"] as Vector2).move_toward(way[row["i"]], float(Goblin.WALK) * delta)
	return false


## He is on the land: a group of his own, that fights by itself.
func _come(row: Dictionary) -> void:
	var at: Vector2 = Nav.middle_of(foes.nav.nearest_free(Nav.tile_of(row["at"]), 6))
	var pack := Pack.new()
	pack.id = KEY - int(row["n"])
	pack.plan = {"what": "goblins", "members": [], "home": at / TILE, "r": 3.0, "rival": true}
	pack.nav = foes.nav
	pack.home = at
	pack.reach = 160.0
	pack.haven = foes.haven
	pack.step = row["step"]
	pack.neutral = not has_it(row)
	foes.packs[pack.id] = pack
	var g = Goblin.new()
	g.pack = pack
	g.nav = foes.nav
	g.home = at
	g.position = at
	game.world.add_child(g)
	pack.members.append(g)
	g.died.connect(func(e): _beaten(row, e))
	if has_it(row):
		g.holds(row["rune"], owner_of(row))
	g.goal = Vector2.INF if row["state"] == "keep" else at
	row["pack"] = pack
	row["goblin"] = g


func has_it(row: Dictionary) -> bool:
	return row["memory"] > 0


func _put_away(row: Dictionary) -> void:
	if row["goblin"] != null and is_instance_valid(row["goblin"]):
		row["goblin"].queue_free()
	foes.packs.erase(KEY - int(row["n"]))
	row["pack"] = null
	row["goblin"] = null
	if row["state"] != "keep" and row["state"] != "smells":
		_way(row, row["marker"] if row["state"] in ["goes", "takes"] else row["camp"])


func _forget(row: Dictionary) -> void:
	_put_away(row)
	out.erase(row)


## Somebody took it before he came: he turns round.
func _give_up(row: Dictionary) -> void:
	if row["state"] == "smells" and row["goblin"] == null:
		_forget(row)
		return
	row["state"] = "away"
	_way(row, row["camp"])


## He has it.
func _take(row: Dictionary) -> void:
	for m in levels.markers.duplicate():
		if (m["at"] as Vector2).distance_to(row["marker"]) < 1.0:
			row["memory"] = int(m["memory"])
			levels.markers.erase(m)
			levels.takes.append({"at": m["at"], "t": 0.0})
			break
	row["state"] = "home"
	_way(row, row["camp"])
	var way: PackedVector2Array = row["way"]
	if way.size() > BESIDE * 2:
		row["way"] = way.slice(0, way.size() - BESIDE)
	row["camp"] = row["way"][-1] if not row["way"].is_empty() else row["at"]
	if row["goblin"] != null:
		row["pack"].neutral = false
		row["goblin"].holds(row["rune"], owner_of(row), true)
	game.loot.say("%s has %s Memory" % [row["name"], whose(owner_of(row), row["who"])])
	Sfx.play(game, "pickup", -8.0, 0.6)


## He is down. With no Memory yet he was a goblin like another, and it lies there for whoever comes.
func _beaten(row: Dictionary, e) -> void:
	out.erase(row)
	foes.packs.erase(KEY - int(row["n"]))
	if e.threat.hurt_by.is_empty() and e.last_hit_by == null and not has_it(row):
		return
	game.loot.foe_died(e)
	foes.credit(e)
	if not has_it(row):
		return
	var back := ceili(row["memory"] * (1.0 + MORE))
	var i := owner_of(row)
	if i >= 0:
		game.loot.give(i, "memory", back, e.global_position + Vector2(0, -8), 0.2)
	else:
		levels._marker(e.global_position, back)
	game.loot.say("%s is beaten: %s" % [row["name"], "%d Memory back" % back if i >= 0 and mine(i) else "%s %d Memory back" % [whose(i, row["who"]), back]])


# --- Whose -------------------------------------------------------------------------------------------------------------------

## Which player it was taken from: by the character's name, or by their place where nobody has one. -1: they are not playing.
func owner_of(row: Dictionary) -> int:
	for i in players.size():
		if is_instance_valid(players[i]) and players[i].called == str(row["who"]) and (players[i].called != "" or i == int(row["owner"])):
			return i
	return -1


func mine(i: int) -> bool:
	return players.size() == 1 or Net.online() and i == Net.me()


## "your", or the name of whoever it is with an s.
func whose(i: int, who := "") -> String:
	if i >= 0 and mine(i):
		return "your"
	who = str(players[i].called) if i >= 0 and str(players[i].called) != "" else who
	return who + "'s" if who != "" else "player %d's" % (i + 1) if i >= 0 else "somebody's"


# --- What the map shows, his light, and what is kept -------------------------------------------------------------------------

## For the map (map_marks.gd): [[what, where (tiles), the words, that player's place (-1: they are not playing)], ...]: what lies about, and the goblins.
func marks() -> Array:
	var all: Array = []
	for m in levels.markers:
		var i := owner_of({"owner": m["of"], "who": m["who"]}) if m.has("of") else -1
		all.append(["memory", (m["at"] as Vector2) / TILE, "%s Memory" % whose(i, str(m.get("who", ""))).capitalize() if m.has("of") else "Memory", i])
	for r in out:
		var i := owner_of(r)
		var of := whose(i, r["who"])
		if has_it(r):
			all.append(["rival", r["at"] / TILE, "%s, who has %s Memory" % [r["name"], of], i])
		elif r["state"] != "away":
			all.append(["smeller", r["at"] / TILE, "A goblin after %s Memory" % of, i])
	return all


## The Memory shines, on the ground and on him who has it: whoever comes for it is seen there, and it is that glow he takes away.
func _process(delta: float) -> void:
	var where := {}
	for m in levels.markers:
		if m.has("of"):
			where[m["at"]] = m["at"]
	for r in out:
		if has_it(r) and is_instance_valid(r["goblin"]):
			where[r["name"]] = r["goblin"].global_position
			r["goblin"].wears(owner_of(r))      # (they may come to play, or leave)
	for k in where:
		_glows[k] = Vector3(where[k].x, where[k].y, _glows[k].z if _glows.has(k) else 0.0)
	var now := PackedVector4Array()
	for k in _glows.keys():
		_glows[k].z = move_toward(_glows[k].z, 1.0 if where.has(k) else 0.0, delta / GLOWS)
		if _glows[k].z <= 0.0:
			_glows.erase(k)
		elif LandLight.on and LandLight.night > 0.0:
			now.append(Vector4(_glows[k].x / 2.0, _glows[k].y / 2.0, LIGHT, 0.55 * LandLight.night * _glows[k].z))
	LandLight.walking = now


func _exit_tree() -> void:
	LandLight.walking = PackedVector4Array()


func world_data() -> Dictionary:
	var pair := func(v: Vector2): return [roundi(v.x), roundi(v.y)]
	return {"rival": {
		"marks": levels.markers.filter(func(m): return m.has("of")).map(func(m): return pair.call(m["at"]) + [m["of"], m["who"], m["rune"]]),
		"out": out.filter(func(r): return r["state"] != "away").map(func(r): return {"n": r["n"], "owner": r["owner"], "who": r["who"], "name": r["name"], "rune": r["rune"], "memory": r["memory"],
			"step": r["step"], "state": r["state"], "at": pair.call(r["at"]), "camp": pair.call(r["camp"]), "marker": pair.call(r["marker"]), "wait": snappedf(r["wait"], 0.1)})}}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return out.map(func(r): return [r["n"], r["owner"], r["name"], r["rune"], r["memory"], r["state"], (r["at"] as Vector2).round(), snappedf(r["wait"], 0.01)])
