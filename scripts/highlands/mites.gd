extends Node
## THE ORE MITES' NESTS (23 December 2026; README "Ore Mites"). The Bible (Highlands doc, enemies): "small cave beetles
## that eat ore if left alone; kill them, then mine."
##
## A land has a handful of nests, each two to four mites (foes/ore_mite.gd) at one vein, worked out from the world's
## number like everything else on it (`make`), so an older world has them too. While a player is near enough for them
## to be on the land and nobody has stirred them, they eat: every EATS seconds one tile of the vein is gone, dug out as
## if by a pick, up to MOST tiles a nest. What they ate is in them: killed, they leave it. Once all of a nest are dead,
## no mites come back to that vein.
##
## Claude's (the Bible gives only the line above): how many, where (never within FROM tiles of the cave or ROOM of a
## named place, and not where somebody has built), how fast and how much they eat, that they leave what they ate, that
## a cleared vein stays clear. The world's save keeps what each nest ate and which are cleared ("mites").

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Sounds := preload("res://scripts/sounds.gd")

const TILE := 32.0
const NESTS := 9                 # on a land, at most
const FROM := 36.0               # tiles from the cave's mouth: no nest nearer
const FAR := 250.0
const ROOM := 24.0               # tiles from a named place
const APART := 34.0              # between two nests
const CLEAR := 8                 # tiles from ground that is spoken for (the Deep Quarry's)
const OTHERS := 11.0             # from where other enemies live
const VEIN := 4                  # tiles round the nest's own ore that are its vein
const BUILT := 14                # tiles: a nest this near something somebody built is empty
const GIVES := {LandMap.TIN: "tin_ore", LandMap.COPPER: "copper_ore"}

static var OFF := 0.0            # 1: none on the land (the lab)
static var EATS := 70.0          # seconds a nest takes to eat one tile of ore
static var MOST := 3.0           # tiles a nest eats at most

class Nest extends RefCounted:
	var ore := Vector2i.ZERO     # the tile of ore it is at, as planned
	var group := -1              # its number in the enemies' plan
	var many := 0
	var ate := 0                 # tiles
	var full := {}               # what of it is still in them: item -> how many
	var dead := {}               # who of them has died, this time the world is open
	var clear := false
	var eating := 0.0
	var places: Array = []       # [[where a mite stands (world units), the ore tile it faces]], the nearest first
	var looked := -9.0

var game
var map: LandMap
var land
var foes
var players: Array = []
var nests: Array = []
var clock := 0.0


# --- Where ----------------------------------------------------------------------------

## The nests of a land as it was made (before a save's digging): [{ore, home, many}]. `shut` is ground that is spoken
## for, {tile: anything} (the Deep Quarry's round, way and front: DeepPlan.grounds); no nest is within CLEAR tiles of it.
static func make(m: LandMap, groups: Array, shut := {}) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([m.seed_value, "ore mites"])
	var cave := Vector2(m.mouth)
	var keep: Array = []
	for name in m.sites:
		var site: Dictionary = m.sites[name]
		if site.get("at") is Vector2:
			keep.append([site["at"], ROOM + float(site.get("reach", 0.0))])
		if site.get("rect") is Rect2i:
			keep.append([Vector2((site["rect"] as Rect2i).get_center()), 66.0])
	for g in groups:
		if not str(g["what"]) in ["wildlife", "creatures"]:
			keep.append([g["home"], OTHERS])
	for tries in 900:
		if out.size() >= NESTS:
			break
		# A place on the land, and the first ore after it along its row.
		var at := cave + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(FROM * FROM, FAR * FAR))
		var many := rng.randi_range(2, 4)
		var y := floori(at.y)
		if y < LandMap.LOW + 4 or y >= LandMap.END - 4:
			continue
		var t := LandMap.NOWHERE
		for x in range(clampi(floori(at.x), LandMap.LOW + 4, LandMap.END - 5), clampi(floori(at.x) + 40, LandMap.LOW + 4, LandMap.END - 4)):
			if GIVES.has(m.kind(x, y)) and m.walkable(x, y + 1):
				t = Vector2i(x, y)
				break
		if t == LandMap.NOWHERE or m.veil_at(t.x, t.y) >= 0 or m.veil_at(t.x, t.y + 1) >= 0:
			continue
		var here := Vector2(t)
		if here.distance_to(cave) < FROM or keep.any(func(k): return here.distance_to(k[0]) < k[1]) or out.any(func(n): return here.distance_to(Vector2(n["ore"])) < APART):
			continue
		if _by_shut(t, shut):
			continue
		# A real vein, with ground enough before it for them to stand on.
		var ore := 0
		var ground := 0
		for dy in range(-VEIN, VEIN + 1):
			for dx in range(-VEIN, VEIN + 1):
				ore += 1 if GIVES.has(m.kind(t.x + dx, t.y + dy)) else 0
				ground += 1 if dy > 0 and m.walkable(t.x + dx, t.y + dy) else 0
		if ore < 5 or ground < 16:
			continue
		out.append({"ore": t, "home": here + Vector2(0.5, 1.5), "many": many})
	return out


static func _by_shut(t: Vector2i, shut: Dictionary) -> bool:
	if shut.is_empty():
		return false
	for dy in range(-CLEAR, CLEAR + 1):
		for dx in range(-CLEAR, CLEAR + 1):
			if shut.has(t + Vector2i(dx, dy)):
				return true
	return false


func setup(plan: Array) -> void:
	for n in plan:
		var nest := Nest.new()
		nest.ore = n["ore"]
		nest.many = int(n["many"])
		nest.group = foes.plan.size()
		var members: Array = []
		for k in nest.many:
			members.append(["ore_mite", false])
		foes.plan.append({"id": nest.group, "pocket": -1, "home": n["home"], "r": 2.6, "members": members, "what": "mites", "site": ""})
		nests.append(nest)


## Once the world's save is in: those that have nothing left to eat, or had a base built beside them, are not there.
func settle() -> void:
	for nest: Nest in nests:
		if not nest.clear:
			_look(nest)
			nest.clear = nest.places.is_empty() or _built_by(nest.ore)
		if nest.clear or OFF > 0.5:
			foes.quiet[nest.group] = true


func _built_by(t: Vector2i) -> bool:
	if game.homes == null:
		return false
	for dy in range(-BUILT, BUILT + 1, 2):
		for dx in range(-BUILT, BUILT + 1, 2):
			for step in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				if game.homes.stands(t + Vector2i(dx, dy) + step):
					return true
	return false


## Where its mites can stand and gnaw now: ground beside ore of its vein, the nearest to its own ore first, each ore
## tile once while there is another.
func _look(nest: Nest) -> void:
	nest.places = []
	var found: Array = []
	for dy in range(-VEIN, VEIN + 1):
		for dx in range(-VEIN, VEIN + 1):
			var t := nest.ore + Vector2i(dx, dy)
			if not GIVES.has(map.kind(t.x, t.y)) or map.veil_at(t.x, t.y) >= 0:
				continue
			for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var g: Vector2i = t + d
				if map.walkable(g.x, g.y) and (foes.nav == null or foes.nav.is_free(g)):
					# (Close up to the rock: a third of a tile from its edge.)
					var at := (Vector2(g) + Vector2(0.5, 0.5) - Vector2(d) * 0.12) * TILE
					found.append([at, t, Vector2(t).distance_to(Vector2(nest.ore)) + (0.0 if d.y > 0 else 0.4)])
					break
	found.sort_custom(func(a, b): return a[2] < b[2] or a[2] == b[2] and (a[1].y * 1000 + a[1].x) < (b[1].y * 1000 + b[1].x))
	for f in found:
		if nest.places.all(func(p): return (p[0] as Vector2).distance_to(f[0]) > TILE * 0.8):
			nest.places.append([f[0], f[1]])


# --- As it goes -------------------------------------------------------------------------

func tick(delta: float) -> void:
	clock += delta
	for nest: Nest in nests:
		if nest.clear:
			continue
		if OFF > 0.5:
			foes.quiet[nest.group] = true
			if foes.packs.has(nest.group):
				foes._sleep(nest.group)
			continue
		foes.quiet.erase(nest.group)
		if not foes.packs.has(nest.group):
			nest.eating = 0.0
			continue
		var pack = foes.packs[nest.group]
		if clock - nest.looked > 1.0:
			nest.looked = clock
			_look(nest)
			_send(nest, pack)
		if pack.alert or nest.ate >= int(MOST) or nest.places.is_empty():
			continue
		if pack.members.any(func(e): return is_instance_valid(e) and e.has_method("gnawing") and e.gnawing()):
			nest.eating += delta
			if nest.eating >= EATS:
				nest.eating = 0.0
				eat(nest)


## Each of them to its own place at the vein.
func _send(nest: Nest, pack) -> void:
	for e in pack.members:
		if not is_instance_valid(e) or e.dead or e.kind != "ore_mite":
			continue
		if not e.has_meta("nest"):
			e.set_meta("nest", true)
			e.died.connect(_on_died.bind(nest))
		var k := int(e.get_meta("member", 0))
		if k < nest.places.size():
			e.spot = nest.places[k][0]
			e.bite_at = (Vector2(nest.places[k][1]) + Vector2(0.5, 0.5)) * TILE
		else:
			e.spot = Vector2.INF


## The ore they are at goes: its tile is dug floor, as if a pick had opened it, and what it held is in them.
func eat(nest: Nest) -> bool:
	if nest.places.is_empty():
		return false
	var t: Vector2i = nest.places[0][1]
	var was := map.dig(t.x, t.y)
	if was < 0:
		return false
	nest.ate += 1
	if GIVES.has(was):
		nest.full[GIVES[was]] = int(nest.full.get(GIVES[was], 0)) + 1
	land.changed(t)
	if land.has_method("dug_now"):
		land.dug_now(t)
	game.tools._tell_nav(t, Vector2.INF)
	game.dug_at(t)
	var at := (Vector2(t) + Vector2(0.5, 0.7)) * TILE
	if players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(at) < 620.0):
		Sounds.say(game, "mite_gnaw", 1.0, 0.0, at)
		game.tools._dust(at)
	nest.looked = -9.0
	return true


## One of them killed: it leaves its share of what the nest ate. The last one leaves the rest, and the vein is clear.
func _on_died(e, nest: Nest) -> void:
	var k := int(e.get_meta("member", 0))
	nest.dead[k] = true
	if foes.fallen.has(nest.group):
		foes.fallen[nest.group][k] = INF      # (it does not come back while its nest is fought)
	var left := nest.many - nest.dead.size()
	var who: int = game.loot.nearest(e.global_position)
	for item in nest.full.keys():
		var n := ceili(float(nest.full[item]) / float(left + 1))
		nest.full[item] = int(nest.full[item]) - n
		if who >= 0:
			game.loot.give(who, str(item), n, e.global_position + Vector2(0, -8), 0.12)
	if left <= 0:
		nest.clear = true
		nest.full = {}
		foes.quiet[nest.group] = true
		foes.fallen.erase(nest.group)
		game.save_now()


# --- What is saved ----------------------------------------------------------------------

func world_data() -> Dictionary:
	var out := {}
	for nest: Nest in nests:
		if nest.ate > 0 or nest.clear:
			out["%d,%d" % [nest.ore.x, nest.ore.y]] = {"ate": nest.ate, "full": nest.full.duplicate(), "clear": nest.clear}
	return {"mites": out}


func set_world_data(d: Dictionary) -> void:
	var all = d.get("mites")
	for nest: Nest in nests:
		var s = all.get("%d,%d" % [nest.ore.x, nest.ore.y]) if all is Dictionary else null
		if not s is Dictionary:
			continue
		nest.ate = int(s.get("ate", 0))
		nest.clear = bool(s.get("clear", false))
		nest.full = {}
		if s.get("full") is Dictionary:
			for item in s["full"]:
				if str(item) in GIVES.values():
					nest.full[str(item)] = clampi(int(s["full"][item]), 0, 99)
	settle()
