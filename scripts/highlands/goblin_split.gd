extends Node2D
## THE GOBLINS SPLIT (31 December 2026; the Game Bible, Highlands doc, "After he falls: the goblins split"). The first time
## Rattlecrown falls in a world his goblins fall out over who comes after him. A big brute takes one side of the map and an old
## shaman the other, each with a gang in his own colour; above and below the safe hills two outposts trade with everybody.
## Darren: "each faction goes on the right and left and they periodically fight in the middle which you will see when exploring";
## "Maybe have the two traders outposts favour a faction like if you kill more red faction than blue it makes them friendly".
##
## Who goes where is goblin_deal.gd's, how a camp looks goblin_camp.gd's, what a trader sells goblin_trade.gd's, the two gangs'
## fights scenes/gangs.gd's. HERE: that it happened; whose each camp is (`side_of`, the one place that says so); how far each
## outpost leans; the two kings. All of it once a world, for everybody; a world he fell in before this was made has it as it opens.
##
## A camp moves only while nobody could see it. Nothing players built, dropped or stored is touched.
##
## Claude's choices: LEAD more of one gang beaten than of the other makes the outpost that leans to the other glad of you
## (better prices, its best things), and beating the wrong ones takes it back; the count goes no farther than twice LEAD either
## way, so it can always turn. A king beaten makes the outpost that was against him glad for good, and his whole side turns
## trader. REFUSE is the share of his camps that would not: none.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Goods := preload("res://scripts/highlands/goblin_trade.gd")
const Yard := preload("res://scripts/highlands/goblin_yard.gd")
const Stall := preload("res://scripts/ui/stall.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Settle := preload("res://scripts/highlands/settle.gd")

static var ON := 1                   # the lab: 0 never, 1 once he has fallen, 2 as a world opens
static var LEAD := 6
static var REFUSE := 0.0

const NET_NAME := "split"
const NET_ACTS := ["buy", "sell"]
const TILE := 32.0
const UNSEEN := 950.0                # nobody this near an old or a new place as a camp moves (world units)
const PEACE := ["gatehouse", "side_a", "crane"]     # the Scrapyard's rooms that make peace; from the Furnace on the old guard fights on
const KINGS := {"brute": "brute_king", "shaman": "shaman_king"}
const CHECK := 0.5

var game
var map: LandMap
var world: Node2D
var players: Array = []
var foes
var crown
var on := false
var camps: Array = []                # {pocket, side, king, leans, band (its place in foes.plan, -1 until it has one), home (tiles), rags, stall, there}
var kings := {}                      # "brute", "shaman" -> true once he is beaten
var lean := 0                        # red goblins beaten less blue ones since he fell, no more than twice LEAD either way
var sold := {}                       # a trader's best things sold today: which camp's -> the day
var stall: Stall
var market: Yard                     # the Crane Yard as a market
var _waiting: Array = []             # camps that have still to move
var _creatures: Array = []           # and groups of the moor's creatures: [its place in foes.plan, its new pocket]
var _yard_waits := false
var _t := 0.0


func setup(saved, relaid := false) -> void:
	stall = Stall.new()
	stall.split = self
	add_child(stall)
	var told: Dictionary = saved if saved is Dictionary else {}
	for side in told.get("kings", []) if told.get("kings") is Array else []:
		if KINGS.has(str(side)):
			kings[str(side)] = true
	lean = clampi(int(told.get("lean", 0)), -2 * LEAD, 2 * LEAD)
	for row in told.get("sold", []) if told.get("sold") is Array else []:
		if row is Array and row.size() == 2:
			sold[str(row[0])] = int(row[1])
	if ON == 2 or ON == 1 and crown != null and int(crown.beaten) > 0:
		begin(told.get("camps") if not relaid else null)
		while not _waiting.is_empty():       # (nobody is looking yet)
			_arrive(_waiting.pop_front())
		for row in _creatures:
			_shift(row)
		_creatures.clear()
		_make_peace()
		_dress(true)


# --- Who lives where -------------------------------------------------------------------------

func begin(saved = null) -> void:
	on = true
	camps = _read(saved)
	var plan: Array = foes.plan
	if camps.is_empty():
		var clear := _built()
		camps = Deal.deal(map, plan, func(at: Vector2, r: float): return _is_clear(clear, at, r))["camps"]
		for c in camps:
			var home := _middle(c)
			c.merge(Camp.room_for(home, minf(float(map.pockets[c["pocket"]]["rx"]), float(map.pockets[c["pocket"]]["ry"])), _free))
	else:
		Deal.settle(map, plan, camps, Deal.bands(plan))
	for c in camps:
		c["home"] = Vector2(map.pockets[c["pocket"]]["at"])
	_creatures = Deal.moved(map, plan, camps)
	_waiting = camps.duplicate()
	_yard_waits = true


## The open tile a camp is round.
func _middle(c: Dictionary) -> Vector2i:
	return foes.nav.nearest_free(Vector2i((map.pockets[c["pocket"]]["at"] as Vector2).floor()), 6)


func _free(t: Vector2i) -> bool:
	return foes.nav.is_free(t) and map.kind(t.x, t.y) != LandMap.FLOOR and not _held(t)


## Is this tile some place's own ground?
func _held(t: Vector2i) -> bool:
	for name in ["cairns", "fault", "pages", "stashes", "sparks", "deep", "sites", "streams", "errands", "beacons", "cracks"]:
		var place = game.get(name)
		if place != null and place.holds(t):
			return true
	return false


## The camps as the world kept them, or none.
func _read(saved) -> Array:
	var out: Array = []
	for row in saved if saved is Array else []:
		if not (row is Array) or row.size() < 6 or int(row[0]) < 0 or int(row[0]) >= map.pockets.size() or not str(row[1]) in ["trade", "brute", "shaman"]:
			return []
		var tiles: Array = (row[5] as Array).map(func(v): return Vector2i(int(v[0]), int(v[1])))
		out.append({"band": -1, "pocket": int(row[0]), "side": str(row[1]), "king": bool(row[2]), "leans": str(row[3]),
			"stall": Vector2i(int(row[4][0]), int(row[4][1])), "rags": tiles})
	return out


## Where players have built, laid, stored or dropped something, and what else is somebody's: {a square of eight tiles: true}.
func _built() -> Dictionary:
	var out := {}
	var add := func(x: int, y: int): out[Vector2i(x >> 3, y >> 3)] = true
	var by_key := func(k: int): add.call(k % LandMap.SIZE, k / LandMap.SIZE)
	var homes = game.homes
	if homes != null:
		for built: Dictionary in [homes.walls, homes.clads, homes.doors, homes.things, homes.benches, homes.tops]:
			for k in built:
				by_key.call(int(k))
		for k in homes.torches:              # (a torch's number is its wall's times four, and its side)
			by_key.call(int(k) / 4)
	for k in map.laid:
		by_key.call(int(k))
	for c in game.loot.chests:
		if c.get("tile") is Vector2i:
			add.call(c["tile"].x, c["tile"].y)
	for d in game.loot.drops.data():
		add.call(int(d["x"] / TILE), int(d["y"] / TILE))
	for t in game._stood_on():
		add.call(t.x, t.y)
	return out


static func _is_clear(built: Dictionary, at: Vector2, r: float) -> bool:
	var a := Vector2i(at - Vector2(r, r)) - Vector2i(2, 2)
	var b := Vector2i(at + Vector2(r, r)) + Vector2i(2, 2)
	for y in range(a.y >> 3, (b.y >> 3) + 1):
		for x in range(a.x >> 3, (b.x >> 3) + 1):
			if built.has(Vector2i(x, y)):
				return false
	return true


## A camp is where it is to be: its band's line in the plan of who lives where says so from now on.
func _arrive(c: Dictionary) -> void:
	var p: Dictionary = map.pockets[c["pocket"]]
	if c["band"] < 0:
		c["band"] = foes.plan.size()
		foes.plan.append({"id": foes.plan.size(), "what": "goblins", "site": "", "members": Deal.NEW_CAMP.get(c["side"], []).duplicate(true)})
	var g: Dictionary = foes.plan[c["band"]]
	_off(c["band"])
	g.merge({"pocket": c["pocket"], "home": p["at"], "r": maxf(float(p["rx"]), float(p["ry"]))}, true)
	if c["king"]:
		g["members"] = (Deal.BRUTE_CAMP if c["side"] == "brute" else Deal.SHAMAN_CAMP).duplicate(true)
		if kings.has(c["side"]):
			g["members"][0] = ["goblin", false]      # (he is gone for good)
	elif c["side"] == "trade":
		g["members"] = Deal.OUTPOST.duplicate(true)
	g["side"] = side_of(c)
	var place := Camp.new()
	place.name = "Camp%d" % camps.find(c)
	for k in ["game", "map", "world", "players"]:
		place.set(k, get(k))
	place.split = self
	place.camp = c
	add_child(place)
	place.begin()
	c["there"] = place
	_marks()


func _shift(row: Array) -> void:
	var p: Dictionary = map.pockets[row[1]]
	_off(row[0])
	foes.plan[row[0]].merge({"pocket": row[1], "home": p["at"], "r": maxf(float(p["rx"]), float(p["ry"]))}, true)


## A group is taken off the land and begins afresh.
func _off(i: int) -> void:
	if foes.packs.has(i):
		foes._sleep(i)
	foes.fallen.erase(i)
	foes.quiet.erase(i)


## Could a group move to that place now: is nobody near where it is or where it goes, and is it in no fight?
func _may_move(i: int, to: Vector2) -> bool:
	if foes.packs.has(i) and foes.packs[i].alert:
		return false
	return _unseen(to) and (i < 0 or _unseen(foes.plan[i]["home"]))


func _unseen(at: Vector2) -> bool:
	return players.all(func(p): return not is_instance_valid(p) or p.global_position.distance_to(at * TILE) > UNSEEN)


# --- Whose they are ---------------------------------------------------------------------------

## Whose a camp is now: "trade", "brute" or "shaman". The one place that says so.
func side_of(c: Dictionary) -> String:
	return "trade" if c["side"] == "trade" or kings.has(c["side"]) and not _refuses(c) else str(c["side"])


## Would this camp not make peace though its king is beaten?
func _refuses(c: Dictionary) -> bool:
	return absi(hash([map.seed_value, c["pocket"]])) % 1000 < roundi(REFUSE * 1000.0)


static func other(side: String) -> String:
	return "shaman" if side == "brute" else "brute"


## How many of the gang an outpost is against you are ahead by, of how many it wants: [n, LEAD]. (The market: the kings beaten.)
func goal(c: Dictionary) -> Array:
	if str(c["leans"]) == "":
		return [kings.size(), KINGS.size()]
	if kings.has(other(c["leans"])):
		return [LEAD, LEAD]
	return [clampi(lean if c["leans"] == "shaman" else -lean, 0, LEAD), LEAD]


func friendly(c: Dictionary) -> bool:
	var g := goal(c)
	return g[0] >= g[1]


## Nobody of the camp is fighting, and not all of them are dead.
func minding(c: Dictionary) -> bool:
	var i: int = c["band"]
	return i >= 0 and not (foes.packs.has(i) and foes.packs[i].alert) and (foes.fallen.get(i, {}) as Dictionary).size() < (foes.plan[i]["members"] as Array).size()


## One of the land's enemies was beaten by a player (foes.gd, `credit`).
func fell(e) -> void:
	var side: String = e.pack.side if on and e.pack != null else ""
	if not KINGS.has(side):
		return
	lean = clampi(lean + (1 if side == "brute" else -1), -2 * LEAD, 2 * LEAD)
	if e.get("king") == true and not kings.has(side):
		_king_fell(side, e)
	_dress(false)


## His whole side lays its weapons down.
func _king_fell(side: String, e) -> void:
	kings[side] = true
	game.loot.drop_part(game.loot.roll_part("hidden"), e.global_position)
	for c in camps:
		if c["side"] != side or c["band"] < 0 or not c.has("there"):
			continue
		var g: Dictionary = foes.plan[c["band"]]
		if c["king"]:
			g["members"][0] = ["goblin", false]
		g["side"] = side_of(c)
		_turn(c["band"])
	_marks()
	game.save_now()


## A group that is on the land is its new side's from this moment, in a puff of dust.
func _turn(i: int) -> void:
	if not foes.packs.has(i):
		return
	var pack: Pack = foes.packs[i]
	pack.turn(str(foes.plan[i]["side"]))
	for e in pack.living():
		Settle.puff(game.tools, e.global_position + Vector2(0, 12), "")


## The Scrapyard's watch, its Gatehouse, one side room and the Crane Yard make peace.
func _make_peace() -> void:
	_yard_waits = false
	for i in foes.plan.size():
		var g: Dictionary = foes.plan[i]
		if str(g.get("site", "")) == "scrapyard" and not g.has("room") or str(g.get("room", "")) in PEACE:
			g["side"] = "trade"
			_turn(i)
	if crown != null and crown.ok():
		market = Yard.new()
		market.name = "Market"
		for k in ["game", "map", "world", "players", "foes", "crown"]:
			market.set(k, get(k))
		market.split = self
		add_child(market)
		market.begin()


func _marks() -> void:
	if game.charts != null:
		game.charts.marks.afresh()


# --- Trading ------------------------------------------------------------------------------------

func trade(c: Dictionary, i: int, buys := false) -> void:
	stall.open_at(Goods.at(self, c), i, buys)


## Player i buys one of the things a camp's trader has: "" it is theirs, else why not.
func buy(i: int, which: int, item: String) -> String:
	var c := counter(which)
	return "He's gone." if c.is_empty() else Goods.at(self, c).buy(i, item)


func sell(i: int, which: int, item: String) -> String:
	var c := counter(which)
	return "He's gone." if c.is_empty() else Goods.at(self, c).sell(i, item)


## The camp with that number: its place in `camps`; the market is -1.
func counter(which: int) -> Dictionary:
	if which < 0:
		return market.camp if market != null else {}
	return camps[which] if which < camps.size() else {}


func day() -> int:
	return floori(map.age / LandLight.day_len())


# --- The game's ticks ----------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK
	if not on:
		if ON > 0 and crown != null and int(crown.beaten) > 0:
			begin()
			game.save_now()
		return
	if _yard_waits:
		_make_peace()
	for c in _waiting.duplicate():
		if _may_move(c["band"], c["home"]):
			_waiting.erase(c)
			_arrive(c)
	for row in _creatures.duplicate():
		var taken := _waiting.any(func(c): return c["band"] >= 0 and foes.plan[c["band"]]["pocket"] == row[1])
		if not taken and _may_move(row[0], map.pockets[row[1]]["at"]):
			_creatures.erase(row)
			_shift(row)
	_dress(false)


## Every camp's rags, and stalls where there is trade by now.
func _dress(first: bool) -> void:
	for c in camps:
		if c.has("there"):
			c["there"].dress(first or _unseen(c["home"]))
			if foes.packs.has(c["band"]):
				foes.packs[c["band"]].waves = Pack.WAVES * (1.5 if side_of(c) == "trade" and friendly(c) else 1.0)
	if market != null:
		market.dress()


## Is this tile one of theirs (nothing is built there)?
func holds(t: Vector2i) -> bool:
	return camps.any(func(c): return c.has("there") and c["there"].holds(t)) or market != null and market.holds(t)


## Both gangs still hold land of their own: they meet in the middle (scenes/gangs.gd).
func at_war() -> bool:
	return on and kings.is_empty()


## What the map calls a camp of theirs (map_marks.gd): "" for a band that is nobody's.
func mark_of(i: int) -> String:
	for c in camps:
		if c["band"] == i and c.has("there"):
			var side := side_of(c)
			if side == "trade":
				return "outpost" if str(c["leans"]) != "" else "traders"
			return ("red" if side == "brute" else "blue") + ("_king" if c["king"] else "")
	return ""


func world_data() -> Dictionary:
	if not on:
		return {}
	return {"split": {"camps": camps.map(func(c): return [c["pocket"], c["side"], c["king"], c["leans"], [c["stall"].x, c["stall"].y], (c["rags"] as Array).map(func(t): return [t.x, t.y])]),
		"kings": kings.keys(), "lean": lean, "sold": sold.keys().map(func(k): return [k, sold[k]])}}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return [on, lean, kings.keys(), sold, _waiting.size(), _creatures.size(), camps.map(func(c): return [c["pocket"], c["band"], c.has("there")])]
