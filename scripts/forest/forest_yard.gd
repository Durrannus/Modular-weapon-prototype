extends Node
## THE WORK YARD by the way into the lab's Hollowoak Forest (31 December 2026): everything iron is made of and made at, so
## that it can be tried without playing the Highlands to their end. It belongs to the forest as a TEST WORLD: nothing of it is
## ever saved, and it goes when the forest joins the real world (then you bring your own stations).
##
##   chest         what iron takes, filled up again as often as you like
##   smelter, anvil   the Highlands' own (stations.gd and its screen), as in a world whose forge has Rattlecrown's rings
##   two racks     bronze, or iron, from head to foot: all four weapons, the tools, the armour. To feel the step between them
##   workbench     your weapons, as at the forge
##
## There is no inventory screen in the forest yet, so armour made at this anvil is put on at once.

const Stations := preload("res://scripts/highlands/stations.gd")
const Gear := preload("res://scripts/highlands/gear.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Reforge := preload("res://scripts/highlands/reforge.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Net := preload("res://scripts/net/net.gd")
const Sfx := preload("res://scripts/sfx.gd")

const TILE := 32.0
const SIDES := [Vector2i(-10, -1), Vector2i(10, -1), Vector2i(-9, -7), Vector2i(9, -7)]     # where its middle may be, from where you come in (tiles)
const HALF := Vector2i(7, 5)         # how far it goes each way from there
const ROWS := [Vector2(-4, 1), Vector2(-4, -3), Vector2(0, -3), Vector2(4, -3), Vector2(1, 1), Vector2(5, 1)]      # where each of THINGS would stand in it
const APART := 2.9                   # tiles between two of its things, at least
const CLEAR := 1.2                   # and from anything else that stands there
const WALLS := 4                     # (the layer that stops people: land_solid.gd)
## What stands there: [its key, sheet, piece, how high its words are, what stops you (world units)].
const THINGS := [["chest", "sites/sites", "chest", 44.0, Vector2(30, 12)], ["smelter", "highlands/painted/painted", "smelter", 78.0, Vector2(32, 12)],
	["anvil", "highlands/painted/painted", "anvil", 58.0, Vector2(30, 12)], ["forge", "highlands/painted/painted", "workbench", 58.0, Vector2(52, 12)],
	["bronze", "sites/sites", "rack", 60.0, Vector2(30, 10)], ["iron", "sites/sites", "rack", 60.0, Vector2(30, 10)]]
const WORDS := {"chest": "Take what iron needs", "smelter": "Use the smelter", "anvil": "Use the anvil", "forge": "Change your weapons",
	"bronze": "Bronze, head to foot", "iron": "Iron, head to foot"}
const FILLS := {"iron_ore": 30, "wood": 30, "oak_wood": 30, "iron_bar": 40, "goat_horn": 8, "hide_large": 8, "feather": 20}

var game                             # scripts/forest/forest.gd
var map: ForestMap
var land
var tools
var players: Array = []
var stations: Yard
var gear: Gear
var at: Array = []                   # where each of THINGS stands, in tiles (`lay`)


## The Highlands' stations, but for this: what is worn goes on as it is made.
class Yard extends "res://scripts/highlands/stations.gd":
	func make(i: int, key: String, place := -1) -> String:
		var why := super(i, key, place)
		if why == "" and Armour.has(key):
			gear.put_on(i, key)
		return why


# --- Where it stands --------------------------------------------------------------------------------------------------------

## The way in is a narrow glade in the moor's last rock and trees, so those beside it are opened a little first (the forest's own
## generator knows nothing of it: every forest is as it was but for this). On the side with the least in the way. Gives a place for each of THINGS.
static func lay(m: ForestMap) -> Array:
	var best := Vector2i.ZERO
	var least := INF
	for off: Vector2i in SIDES:
		var mid := Vector2i(m.spawn) + off
		var hard := float(_ground(m, mid).filter(func(t): return not _soft(m, t)).size())
		if hard < least:
			least = hard
			best = mid
	for t: Vector2i in _ground(m, best):
		if not m.walkable(t.x, t.y) and _soft(m, t):
			m.set_kind(t.x, t.y, ForestMap.GRASS)
			m.thick[ForestMap.key(t.x, t.y)] = ForestMap.CLEAR
	var out: Array = []
	for off: Vector2 in ROWS:
		var want := Vector2(best) + off + Vector2(0.5, 0.8)
		for by: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
			if _fits(m, want + Vector2(by, 0), out):
				out.append(want + Vector2(by, 0))
				break
	return out


## The tiles of the yard round its middle, its corners off, and the way to it from where you come in.
static func _ground(m: ForestMap, mid: Vector2i) -> Array:
	var out: Array = []
	for y in range(-HALF.y, HALF.y + 1):
		for x in range(-HALF.x, HALF.x + 1):
			if pow(absf(x) / (HALF.x + 0.5), 4.0) + pow(absf(y) / (HALF.y + 0.5), 4.0) <= 1.0:
				out.append(mid + Vector2i(x, y))
	var from := Vector2i(m.spawn)
	for x in range(mini(from.x, mid.x), maxi(from.x, mid.x) + 1):
		for y in range(-2, 3):
			out.append(Vector2i(x, from.y + y))
	return out


## Open already, or trees, or the moor's rock? (Water, brambles and the edge of the land stay.)
static func _soft(m: ForestMap, t: Vector2i) -> bool:
	return m.owns(t.x, t.y) and (m.walkable(t.x, t.y) or m.thick[ForestMap.key(t.x, t.y)] == ForestMap.TREES or m.ground(t.x, t.y) == ForestMap.MOOR and ForestMap.rocky(m.kind(t.x, t.y)))


static func _fits(m: ForestMap, mid: Vector2, taken: Array) -> bool:
	var t := Vector2i(mid.floor())
	if taken.any(func(o): return mid.distance_to(o) < APART):
		return false
	for y in range(t.y - 1, t.y + 2):
		for x in range(t.x - 1, t.x + 2):
			if not m.walkable(x, y):
				return false
	var near := func(p: Vector2) -> bool: return p.distance_to(mid) < CLEAR
	if m.spots.any(func(s): return near.call(Vector2(s["at"]) + Vector2(0.5, 0.8))) or (m.stood + m.herbs).any(func(s): return near.call(s["at"])):
		return false
	var c := ForestMap.CHUNK
	for cy in range(floori((mid.y - CLEAR) / c), floori((mid.y + CLEAR) / c) + 1):
		for cx in range(floori((mid.x - CLEAR) / c), floori((mid.x + CLEAR) / c) + 1):
			if m.things_in(cx, cy).any(func(o): return near.call(Vector2(float(o["x"]), float(o["y"])) / ForestMap.TILE_PX)):
				return false
	return true


func setup(places: Array) -> void:
	at = places
	gear = Gear.new()
	gear.players = players
	gear.tools = tools
	gear.map = map
	add_child(gear)
	stations = Yard.new()
	stations.game = game
	stations.map = map
	stations.tools = tools
	stations.gear = gear
	stations.players = players
	add_child(stations)
	stations.screen.closed.connect(func(_i): game._swallow_presses())
	for k in at.size():
		var it: Array = THINGS[k]
		_stand(it, at[k])
		game.finds._offer(at[k] - Vector2(0, 0.2), WORDS[it[0]], it[3], func(): return Net.online() or not open(), _use.bind(str(it[0])))


## It is drawn as every other thing on the forest's ground is, and stops you as a wall does.
func _stand(it: Array, where: Vector2) -> void:
	var entry := {"book": it[1], "piece": it[2], "flip": false}
	land.things._put(where, entry)
	land.stand_new(entry)
	var body := StaticBody2D.new()
	body.collision_layer = WALLS
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = it[4]
	body.add_child(shape)
	body.position = where * TILE - Vector2(0, it[4].y * 0.5)
	game.world.add_child(body)


# --- What is done there -----------------------------------------------------------------------------------------------------

func open() -> bool:
	return stations.screen.is_open


func tick(delta: float) -> void:
	gear.tick(delta)


func _use(i: int, what: String) -> void:
	match what:
		"chest":
			fill(i)
		"smelter", "anvil":
			stations.open(i, what)
		"forge":
			if not Net.away(i):
				game.build_menu.owned = game.owned[i]
			game.open_forge(i)
		_:
			dress(i, what)


## Up to so many of each: whoever has them already gets no more.
func fill(i: int) -> void:
	var got := 0
	for id in FILLS:
		got += tools.won(i, id, maxi(int(FILLS[id]) - int(tools.bag_of(i).count(id)), 0), game.players[i].global_position)
	Sfx.play(game, "pickup" if got > 0 else "click", -8.0)


## Player i stands there in that metal from head to foot: all four weapons with its made parts (their shapes and runes stay), its
## pickaxe and axe, its cuirass, its legplates and the helm for the weapon in their hand.
func dress(i: int, metal: String) -> void:
	var b = game.builds[i]
	for kind in SwingBuild.WEAPON_ORDER:
		if kind != b.weapon() and not b.stowed.has(kind):
			b.stowed[kind] = SwingBuild.TIN_KIT[kind].duplicate(true)
	for data: Array in [b.get_data()] + b.stowed.values().duplicate(true):
		var new := in_metal(data, metal)
		for k in [0, 1, 2, 4]:
			if k < data.size():
				b.swap_part(str(data[k]), str(new[k]))
				if not new[k] in game.owned[i]:
					game.owned[i].append(new[k])
	b.changed.emit()
	for tool in ["pickaxe", "axe"]:
		tools.hands[i].belt[tool] = metal
	gear.kits[i].armour = {"head": "%s_%s_helm" % [metal, b.weapon()], "body": metal + "_cuirass", "legs": metal + "_legplates"}
	gear.refresh(i)
	Sfx.play(game, "anvil", -8.0)


## The made parts of that metal nearest to a weapon's own: its shape if the anvil makes it, else the anvil's first one.
static func in_metal(data: Array, metal: String) -> Array:
	var kind := SwingBuild.weapon_of(str(data[0]))
	var fits: Array = SwingBuild.CRAFT_FITS[kind].map(func(f): return "%s_%s" % [metal, f])
	var out := data.duplicate(true)
	out[0] = Reforge.made_in(str(data[0]), metal)
	if out[0] == "":
		out[0] = SwingBuild.made_head(kind, metal, SwingBuild.CRAFT_HEADS[kind][0])
	out[1] = fits[0]
	out[2] = fits[1] if fits.size() > 1 else "gut_string"
	if data.size() > 4:
		out[4] = SwingBuild.made_shot(kind, metal, SwingBuild.CRAFT_SHOTS[kind][0])
	return out


## What must be the same on two computers.
func net_state() -> Array:
	return [gear.kits.map(func(k): return k.armour.values()), range(players.size()).map(func(i): return [tools.bag_of(i).slots, tools.bag_of(i).seed_data(), tools.hands[i].belt.values()]),
		game.owned.map(func(o): return o.size())]
